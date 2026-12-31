# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Tracked rides: track, supports, station and trains, in the look the ride's
## def picks (src/models/trains/registry.gd). A ride's track is rebuilt when
## TrackRide.version or its look changes; unchanged segments reuse their
## cached triangles. Trains read the simulation and never change it.

const ModelCache = preload("res://src/render/model_cache.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const Station = preload("res://src/models/trains/station_house.gd")
const Facade = preload("res://src/models/trains/station_facade.gd")
const Styles = preload("res://src/models/trains/station_styles.gd")
const TrackFar = preload("res://src/models/trains/track_far.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")
const RideView = preload("res://src/render/ride_view.gd")
const RideCars = preload("res://src/models/trains/ride_cars.gd")
const RideTracks = preload("res://src/models/trains/ride_tracks.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const StoryScenes = preload("res://src/models/trains/story_scenes.gd")
const TrackPaint = preload("res://src/models/trains/track_paint.gd")
const TrackExtras = preload("res://src/render/track_extras.gd")
const LeanKit = preload("res://src/models/trains/lean_kit.gd")
const STORY_SHADER: Shader = preload("res://shaders/story_scene.gdshader")

const STEP: float = TrackLooks.STEP
const GAUGE: float = TrackLooks.GAUGE
## Drawn track sits this far above the sim's rail line, along the rail's up,
## so track at ground level shows its ties and spine. Cars ride the same lift.
const LIFT: float = TrackLooks.LIFT
const CAR_LENGTH: float = TrackRide.CAR_LENGTH
## Swinging cars hang from this height in the car.
const SWING_PIVOT: float = TrainCars.HANG - 0.3
## Meters of track a hanging car reads the turn over, in so many steps, so
## it swings out smoothly where a curve starts.
const SWING_SPAN: float = 18.0
const SWING_STEPS: int = 6
## Below this zoom (the camera rig's dp per tile) coaster track draws bold
## and simple (src/models/trains/track_far.gd).
const MID_ZOOM: float = 28.0
## Below this zoom the track draws as one bold band and stations as a simple
## house.
const FAR_ZOOM: float = 12.0
## Little vehicles are drawn wider and taller than life when the camera is
## out, the way guests are, so karts and trains show in the overview. Full
## size from BOOST_FROM dp up (and in the ride camera), BOOST_MAX at FAR_ZOOM
## and below. Not longer, so the cars of a train never meet.
const BOOST_FROM: float = 34.0
const BOOST_MAX: float = 1.45
const BOOSTED: Array[String] = ["kart", "vintage_car", "story_car", "steam_train", "monorail", "log", "raft", "splash_boat"]
## A splash lasts while a boat runs this far past the foot of a drop, plus
## the train's length.
const SPLASH_RUN: float = 7.0
## At most this many splash points are drawn per ride.
const SPLASH_MAX: int = 10
## Steam puffs per engine, and where they leave the stack in the engine's
## frame (TrackRide.engine_transform).
const PUFFS: int = 3
const STACK: Vector3 = Vector3(0.0, 2.05, -3.15 - RideCars.ENGINE_MID)

var park: Park
var style: ModelStyle
var models: ModelCache
## ride id -> view state.
var _rides: Dictionary[int, _TrackRideView] = {}
## Segment cache: key -> [main MeshKit, small parts MeshKit].
var _seg_cache: Dictionary[String, Array] = {}
## Lean shadow copies of segments (TrackLooks.build_segment(lean)), by the
## same keys as _seg_cache: only the corners, three a triangle. The shadow
## map needs nothing else, and a mesh of corners alone is made several
## times faster than one with normals.
var _lean_cache: Dictionary[String, PackedVector3Array] = {}
## Rides whose shadow copy is out of date, oldest first. One is worked on at
## a time, a few segments a frame, so building track and opening a park cost
## no more than before; meanwhile the shown track casts its own shadow.
var _shade_queue: PackedInt32Array = PackedInt32Array()
## Time a frame may spend building lean segments, microseconds. At least
## one is built a frame; joining them and making the mesh take a frame each.
const SHADE_BUDGET_US: int = 1000
## Frames a changed track waits before its shadow copy is made again.
const SHADE_QUIET: int = 20
## False keeps every track casting its full shadow (for the bench's before).
static var lean_shadows: bool = true
## Track effects, tipping pieces and turning seats (src/render/track_extras.gd).
var _extras: TrackExtras
## Car meshes: look key|part|seats -> ArrayMesh.
var _car_cache: Dictionary[String, ArrayMesh] = {}
var _splash_mesh: ArrayMesh
var _puff_mesh: ArrayMesh
var _cone_mesh: ArrayMesh
## Seconds the crash smoke rises at full strength, then how long it thins out.
const SMOKE_S: float = 30.0
const SMOKE_FADE_S: float = 12.0
## 0 near, 1 middle, 2 far (TrackFar.MID, TrackFar.FAR).
var _level: int = 0


## The zoom level the built track shows now: 0 near, TrackFar.MID or
## TrackFar.FAR.
func level() -> int:
	return _level

## How much bigger than life the little vehicles draw now (1 near).
var _boost: float = 1.0
## What the camera sees this frame. Trains off screen are not moved and give
## no riders.
var _planes: Array[Plane] = []
## False draws the full track and stations at every zoom (for comparing
## pictures).
var zoom_levels: bool = true
## Train cars: one MultiMesh per car mesh for the whole park, so a busy park
## draws its cars in a few calls. Each frame only the cars on screen go in,
## packed at the front (_flush_pools()), so cars out of view cost nothing.
var _pools: Dictionary[ArrayMesh, _CarPool] = {}
## Steam from every engine in the park: one MultiMesh, refilled each frame.
var _steam: MultiMeshInstance3D
var _steam_xfs: Array[Transform3D] = []
## The lamps of every running train at night: one MultiMesh of glows and
## cones (shaders/headlight.gdshader), refilled each frame (_headlights()).
var _lamps: MultiMeshInstance3D
var _lamp_xfs: Array[Transform3D] = []
var _lamp_cols: PackedColorArray = PackedColorArray()


## Track segment meshes built on a worker thread while the park view sets up.
## One task builds them all in turn: TrackLooks keeps the lift of the segment
## being built in a static, so two must never build at once.
class _SegJob:
	extends RefCounted
	var segs: Array[TrackSegment] = []
	var looks: Array[Dictionary] = []
	var keys: PackedStringArray = PackedStringArray()
	var world: World
	var build: Callable
	## The rough middle and far copies too, for looks TrackFar handles.
	var bold: Array[bool] = []
	var far: Callable
	var out: Array = []
	var task: int = -1

	func run() -> void:
		for i: int in segs.size():
			var parts: Array = build.call(segs[i], looks[i], world)
			if bold[i]:
				parts.append(far.call(segs[i], looks[i], world, TrackFar.MID))
				parts.append(far.call(segs[i], looks[i], world, TrackFar.FAR))
			# Marked for the player's colors here, once (see _mark_parts()).
			for kit: Variant in parts:
				if kit is MeshKit:
					TrackPaint.mark_track(kit as MeshKit, looks[i])
			out.append(parts)


var _seg_job: _SegJob


## What the track builders read of the ground, copied on the main thread for
## a worker: every corner height, and what stands on the tiles round the
## segments being built.
class _Ground:
	extends World
	var els: Dictionary[Vector2i, Array] = {}

	func elements_at(tile: Vector2i) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		out.assign(els.get(tile, []))
		return out


## A changed track built on a worker (_work()): its new segments (and their
## lean shadow corners), then each changed chunk joined into its two meshes,
## and the bold copies. Reads only its own fields: the segments, the look, a
## copy of the ground and cached parts, which are never changed once made.
class _BuildJob:
	extends RefCounted
	var look: Dictionary = {}
	var bold: bool = false
	var lean: bool = false
	var world: World
	var segs: Array[TrackSegment] = []
	var keys: PackedStringArray = PackedStringArray()
	var stations: Array[bool] = []
	## Each changed chunk: [index, key, the keys of its segments that are
	## drawn in it, its lift drive as [[segment, upto], ...] (last chunk)].
	var chunks: Array = []
	var cached: Dictionary[String, Array] = {}
	## The keys of every drawn segment in order, for the bold copies; empty
	## when they need no new build.
	var bold_keys: PackedStringArray = PackedStringArray()
	var bold_key: int = 0
	## What the track should be when the job is done (_ask()).
	var want: int = 0
	var version: int = -1
	var parts: Dictionary[String, Array] = {}
	var leans: Dictionary[String, PackedVector3Array] = {}
	var meshes: Dictionary[int, Array] = {}
	var mid: ArrayMesh
	var far: ArrayMesh
	## The stations, when they changed: their runs (copies), each station
	## segment's key, the line's wheels (made on the main thread), and what
	## comes back: three meshes and the idle parts as [mesh, pivot, kind].
	var station_key: String = ""
	var st_runs: Array[Array] = []
	var st_segs: Array[TrackSegment] = []
	var st_keys: PackedStringArray = PackedStringArray()
	var wheels: MeshKit
	var st_meshes: Array[ArrayMesh] = []
	var st_idles: Array = []
	## Set when each part is made whole; a part an error stopped is not shown.
	var bold_done: bool = false
	var stations_done: bool = false
	## Set as the last thing run() does.
	var finished: bool = false
	## How long run() took, for benches.
	var ms: float = 0.0
	var task: int = -1

	func run() -> void:
		var t0: int = Time.get_ticks_usec()
		for i: int in segs.size():
			var built: Array = TrackLooks.build_segment(segs[i], look, world)
			if bold and not stations[i]:
				built.append(TrackFar.build(segs[i], look, world, TrackFar.MID))
				built.append(TrackFar.build(segs[i], look, world, TrackFar.FAR))
			for kit: Variant in built:
				if kit is MeshKit:
					TrackPaint.mark_track(kit as MeshKit, look)
			parts[keys[i]] = built
			if lean:
				var thin: Array = TrackLooks.build_segment(segs[i], look, world, false, true)
				var corners: PackedVector3Array = (thin[0] as MeshKit).verts
				corners.append_array((thin[1] as MeshKit).verts)
				leans[keys[i]] = corners
		for chunk: Array in chunks:
			var solid: MeshKit = MeshKit.new()
			var plain: MeshKit = MeshKit.new()
			for key: String in chunk[2]:
				var got: Array = _parts_of(key)
				solid.append_kit(got[0] as MeshKit)
				plain.append_kit(got[1] as MeshKit)
			var drive: Array = chunk[3]
			if not drive.is_empty():
				var marked: int = plain.cols.size()
				for d: Array in drive:
					TrackLooks.drive(plain, d[0] as TrackSegment, look, float(d[1]))
				TrackPaint.mark_track(plain, look, marked)
			meshes[int(chunk[0])] = [solid.build() if solid.tri_count() > 0 else null, plain.build(false) if plain.tri_count() > 0 else null]
		if not bold_keys.is_empty():
			var m: MeshKit = MeshKit.new()
			var f: MeshKit = MeshKit.new()
			for key: String in bold_keys:
				var got: Array = _parts_of(key)
				if got.size() >= 4:
					m.append_kit(got[2] as MeshKit)
					f.append_kit(got[3] as MeshKit)
			mid = m.build() if m.tri_count() > 0 else null
			far = f.build() if f.tri_count() > 0 else null
			bold_done = true
		if station_key != "":
			_stations()
			stations_done = true
		ms = (Time.get_ticks_usec() - t0) / 1000.0
		finished = true

	## As TrackView._build_stations(), on the copies.
	func _stations() -> void:
		var st_solid: MeshKit = MeshKit.new()
		var st_plain: MeshKit = MeshKit.new()
		var st_far: MeshKit = MeshKit.new()
		for i: int in st_segs.size():
			var got: Array = _parts_of(st_keys[i])
			st_solid.append_kit(got[0] as MeshKit)
			st_plain.append_kit(got[1] as MeshKit)
			Station.build_far(st_far, st_segs[i], look, world)
		var marked: int = st_solid.cols.size()
		var marked_plain: int = st_plain.cols.size()
		for run: Array[TrackSegment] in st_runs:
			var idle_defs: Array = []
			Station.build_once(st_solid, st_plain, run, look, world, idle_defs)
			for d: Dictionary in idle_defs:
				var ik: MeshKit = d["kit"] as MeshKit
				TrackPaint.mark_track(ik, look)
				st_idles.append([ik.build(), d["pivot"], str(d["kind"])])
			Station.build_far_sign(st_far, run, look, world)
		if wheels != null:
			st_solid.append_kit(wheels)
		TrackPaint.mark_track(st_solid, look, marked)
		TrackPaint.mark_track(st_plain, look, marked_plain)
		TrackPaint.mark_track(st_far, look)
		st_meshes = [st_solid.build() if st_solid.tri_count() > 0 else null, st_plain.build(false) if st_plain.tri_count() > 0 else null, st_far.build() if st_far.tri_count() > 0 else null]

	func _parts_of(key: String) -> Array:
		return parts[key] if parts.has(key) else cached[key]

## Segments in one chunk of a track's mesh: about four chunks on the long
## coasters of today, so a change joins a quarter of the track.
const CHUNK: int = 24
## How long the last build taken from a worker ran, for benches.
var last_job_ms: float = 0.0
## The most segments _patch() builds in one change.
const PATCH_MOST: int = 8
## False until the first update_view() of a park: the rides it opens with
## are built at once (_first_on_worker()).
var _opened: bool = false
## Track builds running on workers (_BuildJob), waited for when the view
## goes.
var _jobs: Array[_BuildJob] = []
## Builds of rides taken away meanwhile, let go once done (_drop_orphans()).
var _orphans: Array[_BuildJob] = []
## What stands on each tile, while _keys() runs (_tile_els()).
var _tiles: Dictionary[Vector2i, PackedInt32Array] = {}
var _tiles_on: bool = false
## The world's shape version a frame ago: a coaster looks under its track
## the frame after a change, not in the frame of the change itself.
var _shape_before: int = -1
## Game seconds at the last frame, for the coasters' light easing; -1
## before the first.
## The frame time in seconds, set by the park view before update_view():
## the bulbs and own light ease on it, so they move while paused too.
var frame_dt: float = 0.0
## The coaster drawn faint while the move tool has its ghost out, or 0.
var faint_ride: int = 0


class _CarPool:
	var mmi: MultiMeshInstance3D
	## Every slot's transform this frame; HIDDEN for a car not drawn.
	var xfs: Array[Transform3D] = []
	## Every slot's paint code this frame (ModelStyle.paint_code()), and the
	## code last written to each drawn instance.
	var codes: PackedFloat32Array = PackedFloat32Array()
	var written: PackedFloat32Array = PackedFloat32Array()
	## Every slot's own light this frame (0 to 1, the ride's light_now), and
	## the light last written to each drawn instance (custom data red).
	var lights: PackedFloat32Array = PackedFloat32Array()
	var written_light: PackedFloat32Array = PackedFloat32Array()
	## Every slot's role for its lamps (custom data green: 1 the train's
	## first car, 2 its last, 3 both, 0 neither), and the role last written.
	var roles: PackedFloat32Array = PackedFloat32Array()
	var written_role: PackedFloat32Array = PackedFloat32Array()
	## The car's lamps in car space (CarLamps): {"head": [...], "tail": [...]}.
	var lamps: Dictionary = {}
	var free: PackedInt32Array = PackedInt32Array()
	var used: int = 0


class _TrackRideView:
	var node: Node3D
	var id: int = 0
	## The coaster's own light by night (0 to 1, _track_light()), -1 before;
	## and whether its meshes still need it written (a mesh came).
	var light_now: float = -1.0
	var light_dirty: bool = true
	## The player's colors as drawn (ModelStyle.paint_code()), -1 before.
	var paint_code: float = -1.0
	var solid: MeshInstance3D
	var plain: MeshInstance3D
	## The track and supports again, lean, drawn only into the sun's shadow
	## map at near zoom (_shade_step()). Until it is built for the track as
	## it is, solid and plain cast their own shadows.
	var shade: MeshInstance3D
	## The stations' lean copy, a mesh of its own like the stations, so it
	## drops out of the shadow map with them.
	var shade_station: MeshInstance3D
	var shade_ready: bool = false
	## At the middle zoom the far mesh again, casting the shadow in place of
	## the middle one (a quarter of its triangles; the shape is the same
	## from that far out).
	var far_shade: MeshInstance3D
	## Frames to wait before building it, so a player placing piece after
	## piece pays for one copy, not one per piece.
	var shade_wait: int = 0
	## The joined lean segments' corners, made into shade's mesh the frame
	## after, and whether they are joined.
	var shade_verts: PackedVector3Array = PackedVector3Array()
	var shade_station_verts: PackedVector3Array = PackedVector3Array()
	var shade_joined: bool = false
	## The corners of the tipping pieces' standing frames (towers, braces),
	## for the copy: they are in no segment.
	var tip_frames: PackedVector3Array = PackedVector3Array()
	var version: int = -1
	## World shape version the supports were last checked against.
	var shape: int = -1
	var def: RideDef
	var look: Dictionary = {}
	## Each car's [pool, slot].
	var cars: Array[Array] = []
	## Each train's engine [pool, slot], for a look with one.
	var engines: Array[Array] = []
	## A race ride's place numbers over the karts, made when first needed.
	var places: Array[Label3D] = []
	## A race ride's start grid painted on the track, one box per kart.
	var grid: MeshInstance3D
	var train_shape: Vector2i = Vector2i(-1, -1)
	var seats: Array[Transform3D] = []
	var seg_keys: PackedStringArray = PackedStringArray()
	## The track in chunks of CHUNK segments, each [solid, plain] mesh
	## instances (chunk 0 is solid and plain), so a change joins only the
	## chunks it touches; and what each chunk was made of (_chunk_key()).
	var chunks: Array[Array] = []
	var chunk_keys: PackedStringArray = PackedStringArray()
	## What _work() is building toward (_ask()): the segment keys and the
	## track version, and whether it has more to do.
	var want_keys: PackedStringArray = PackedStringArray()
	var want_version: int = -1
	var pending: bool = false
	## The worker build running for it, or null.
	var job: _BuildJob
	## Every key this ride put in the segment store, so none is left there
	## when an ask is overtaken (_work_now(), the ride going).
	var cached: Dictionary[String, bool] = {}
	## Ids of the segments the shown chunks draw, and the patch: the new
	## segments drawn at once, in the frame they are laid, until the build
	## that has them is shown (_patch()).
	var shown: Dictionary[int, bool] = {}
	var patch_solid: MeshInstance3D
	var patch_plain: MeshInstance3D
	## What the stations, the bold copies and the story scenes were last made
	## of.
	var station_key: String = ""
	var bold_key: int = 0
	var scenes_version: int = -1
	## Stations apart from the track, so far zoom can swap them for a
	## simple house.
	var station: MeshInstance3D
	var station_plain: MeshInstance3D
	var station_far: MeshInstance3D
	## One small moving thing per station run (a lantern, a beacon): each is
	## [MeshInstance3D, pivot Transform3D, kind, center Vector3]. Moved by
	## _idles(), never by the simulation.
	var idles: Array[Array] = []
	## The themed station front (FEATURES F27), one mesh; redrawn when its key
	## (theme, extras, track version, world shape) changes.
	var front: MeshInstance3D
	var front_key: String = ""
	## Bold track for middle and far zoom; no mesh when the look has none.
	var mid: MeshInstance3D
	var far: MeshInstance3D
	## Distances along the track where drops end in water.
	var splash_at: PackedFloat32Array = PackedFloat32Array()
	var splashes: Array[MeshInstance3D] = []
	## A crashed ride's smoke and cones; null when it is not crashed.
	var crash: Node3D
	## Game seconds when this view first saw the crash.
	var crash_since: float = 0.0
	## The story ride's scenes inside its building, shown only while riding;
	## null for other rides. Each mover is [MeshInstance3D, pivot, kind].
	var scenes: Node3D
	var scene_movers: Array[Array] = []


## Starts building the segment meshes of every track ride on a worker
## thread. ParkView calls it early in show_park() and finish_prepared() at its
## end, before the simulation moves again, so the thread reads a park that
## stands still.
func prepare(shown: Park) -> void:
	_drop_seg_job()
	park = shown
	var job: _SegJob = _SegJob.new()
	job.world = shown.world
	job.build = Callable(TrackLooks, "build_segment")
	job.far = Callable(TrackFar, "build")
	var seen: Dictionary[String, bool] = {}
	for id: int in shown.rides.ids:
		var ride: Ride = shown.rides.ride(id)
		if ride == null or ride.track == null:
			continue
		var def: RideDef = ride.track.def if ride.track.def != null else ride.def
		var look: Dictionary = Looks.resolve_ride(def, ride.train_look)
		var look_key: String = str(look["key"])
		var bold: bool = TrackFar.handles(look)
		for seg: TrackSegment in ride.track.segments:
			var key: String = look_key + "|" + _seg_key(seg)
			if _seg_cache.has(key) or seen.has(key):
				continue
			seen[key] = true
			job.segs.append(seg)
			job.looks.append(look)
			job.bold.append(bold and (seg.flags & TrackSegment.FLAG_STATION) == 0)
			job.keys.append(key)
	if job.segs.is_empty():
		return
	# High priority: the park waits for it, not behind the ride models.
	job.task = WorkerThreadPool.add_task(job.run, true, "Track meshes")
	_seg_job = job


## Waits for the segment meshes prepare() started and keeps them.
func finish_prepared() -> void:
	if _seg_job == null:
		return
	var t: int = Time.get_ticks_usec()
	ModelCache.wait_task(_seg_job.task)
	for i: int in _seg_job.keys.size():
		_seg_cache[_seg_job.keys[i]] = _seg_job.out[i]
	_seg_job = null
	OpenProfile.lap("track meshes, waited for", t)


func _drop_seg_job() -> void:
	for job: _BuildJob in _jobs:
		ModelCache.wait_task(job.task)
	_jobs.clear()
	_orphans.clear()
	# A track still waiting asks again when it is next drawn.
	for v: _TrackRideView in _rides.values():
		v.job = null
	if _seg_job == null:
		return
	ModelCache.wait_task(_seg_job.task)
	_seg_job = null


func _exit_tree() -> void:
	_drop_seg_job()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_drop_seg_job()


func setup(shown: Park, used_style: ModelStyle, cache: ModelCache) -> void:
	# Builds of the park before are waited for and dropped first.
	_drop_seg_job()
	park = shown
	style = used_style
	models = cache
	for child: Node in get_children():
		child.queue_free()
	_rides.clear()
	_pools.clear()
	_steam = null
	_seg_cache.clear()
	_lean_cache.clear()
	_shade_queue = PackedInt32Array()
	_car_cache.clear()
	_opened = false
	_extras = TrackExtras.new()
	add_child(_extras)
	_extras.setup(park, style)


## Per frame: rebuild changed tracks, move trains, and add riders to the list.
func update_view(fraction: float, rider_xfs: Array[Transform3D], rider_looks: PackedInt32Array) -> void:
	if park == null:
		return
	_planes = CameraRig.view_planes(self)
	_steam_xfs.clear()
	_lamp_xfs.clear()
	_lamp_cols.resize(0)
	_lamps_on = ModelStyle.night() > 0.02
	# The car in front of the ride camera's eye shows only while drawn below.
	if _near_car != null:
		_near_car.visible = false
	var level: int = _zoom_level()
	var level_changed: bool = level != _level
	_level = level
	_boost = _boost_for(_zoom_dp())
	var seen: Dictionary[int, bool] = {}
	_drop_orphans()
	var shape_turn: int = _shape_turn() if park.world.shape_version == _shape_before else -1
	_shape_before = park.world.shape_version

	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		if ride == null or ride.track == null:
			continue
		seen[id] = true
		var v: _TrackRideView = _rides.get(id)
		if v == null:
			v = _TrackRideView.new()
			v.node = Node3D.new()
			v.node.name = "Track_%d" % id
			v.id = id
			add_child(v.node)
			# A mesh added later (a chunk, a patch, a scene) takes the light too.
			v.node.child_entered_tree.connect(_light_dirty.bind(v))
			v.solid = MeshInstance3D.new()
			v.solid.material_override = style.material()
			v.node.add_child(v.solid)
			v.plain = MeshInstance3D.new()
			v.plain.material_override = style.material_plain()
			v.node.add_child(v.plain)
			v.chunks.append([v.solid, v.plain])
			v.shade = MeshInstance3D.new()
			v.shade.name = "CastingShadow"
			v.shade.material_override = style.material_plain()
			v.shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			v.shade.visible = false
			v.node.add_child(v.shade)
			v.shade_station = MeshInstance3D.new()
			v.shade_station.name = "CastingShadowStation"
			v.shade_station.material_override = style.material_plain()
			v.shade_station.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			v.shade_station.visible = false
			v.node.add_child(v.shade_station)
			v.far_shade = MeshInstance3D.new()
			v.far_shade.name = "CastingShadowFar"
			v.far_shade.material_override = style.material()
			v.far_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			v.far_shade.visible = false
			v.node.add_child(v.far_shade)
			v.station = MeshInstance3D.new()
			v.station.material_override = style.material()
			v.node.add_child(v.station)
			v.station_plain = MeshInstance3D.new()
			v.station_plain.material_override = style.material_plain()
			v.node.add_child(v.station_plain)
			v.station_far = MeshInstance3D.new()
			v.station_far.material_override = style.material()
			v.node.add_child(v.station_far)
			v.front = MeshInstance3D.new()
			v.front.material_override = style.material()
			v.node.add_child(v.front)
			v.mid = MeshInstance3D.new()
			v.mid.material_override = style.material()
			v.node.add_child(v.mid)
			v.far = MeshInstance3D.new()
			v.far.material_override = style.material()
			v.node.add_child(v.far)
			_rides[id] = v
			level_changed = true
		var def: RideDef = ride.track.def if ride.track.def != null else ride.def
		if v.look.is_empty() or v.def != def or str(v.look.get("asked", "")) != ride.train_look:
			var look: Dictionary = Looks.resolve_ride(def, ride.train_look)
			if str(look["key"]) != str(v.look.get("key", "")):
				v.version = -1
				v.scenes_version = -1
				v.train_shape = Vector2i(-1, -1)
			v.look = look
			v.def = def
		if v.version != ride.track.version:
			var t: int = Time.get_ticks_usec()
			if v.version == -1 and _first_on_worker(v, ride.track):
				# A coaster just placed in one tap: a worker builds it (on a
				# phone it took up to a second here), a rough copy on show
				# until then.
				_ask(v, ride.track)
				_work(v, ride.track, false)
				if v.pending:
					_rough(v, ride.track)
			elif v.version == -1:
				# Its first meshes, or a new look: all now.
				_rebuild(v, ride.track)
			elif _rough_shown(v):
				# Edited while its first build runs (Place and edit): the
				# band again for the track as it is now, not a patch of a
				# few pieces; the build after this one has the edit.
				_ask(v, ride.track)
				_rough(v, ride.track)
			elif _moved(v, ride.track):
				# The whole ride moved (or its move was undone): nothing
				# stays at the old place, and the band stands at the new
				# one until a worker has built it.
				_drop_shown(v)
				_ask(v, ride.track)
				if TrackFar.handles(v.look) and not _has_tips(ride.track):
					_work(v, ride.track, false)
					if v.pending:
						_rough(v, ride.track)
				else:
					_work(v, ride.track, true)
			else:
				# A piece laid or taken: built over the next frames, the old
				# track on show until each chunk is whole, and a new piece
				# drawn at once by the patch.
				_ask(v, ride.track)
				_patch(v, ride.track)
			OpenProfile.lap("track meshes", t)
			v.version = ride.track.version
			v.shape = park.world.shape_version
		elif v.shape != park.world.shape_version and id == shape_turn:
			# Something was built or removed somewhere: supports move off
			# anything new under the track. Only changed segments rebuild,
			# over the next frames. One coaster looks per frame (see
			# _shape_turn()).
			v.shape = park.world.shape_version
			var keys: PackedStringArray = _keys(v, ride.track)
			if keys != (v.want_keys if v.pending else v.seg_keys):
				_ask(v, ride.track, keys)
		if v.pending:
			_work(v, ride.track, false)
		if level_changed:
			_show_level(v)
		_paint(v, ride)
		_track_light(v, ride)
		_trains(v, ride, fraction, rider_xfs, rider_looks)
		if _extras != null:
			_extras.update_ride(id, ride, v.look, _level == TrackFar.FAR, _now(fraction), fraction, v.node)
		_splashes(v, ride.track, fraction)
		_story_scenes(v, fraction)
		_idles(v, fraction)
		_front(v, ride)
		_crash_marks(v, ride, (float(park.clock.tick) + fraction) / float(SimClock.TICKS_PER_SECOND))
		_places(v, ride.track)
	_opened = true
	_show_steam()
	_show_lamps()
	if _extras != null:
		_extras.end_frame(_now(fraction))
	_shade_step()
	for id: int in _rides.keys():
		if not seen.has(id):
			_free_cars(_rides[id])
			if _extras != null:
				_extras.drop(id)
			for key: String in (_rides[id] as _TrackRideView).seg_keys:
				_lean_cache.erase(key)
				_seg_cache.erase(key)
			for key: String in (_rides[id] as _TrackRideView).want_keys:
				_lean_cache.erase(key)
				_seg_cache.erase(key)
			for key: String in (_rides[id] as _TrackRideView).cached:
				_lean_cache.erase(key)
				_seg_cache.erase(key)
			var job: _BuildJob = (_rides[id] as _TrackRideView).job
			if job != null:
				# Its build finishes on its own and is let go then (it reads
				# only its copies); the main thread does not wait for it.
				_orphans.append(job)
			_rides[id].node.queue_free()
			_rides.erase(id)
	_flush_pools()
	if faint_ride != 0 and _rides.has(faint_ride):
		ModelStyle.sync_faint()
		RideView.fade_tree(_rides[faint_ride].node, true, true)


## Draws a coaster's track faint, or 0 for none (ParkView.set_ride_faint()).
## Its cars stay as they are: they share copies with every other coaster.
func set_faint(ride_id: int) -> void:
	if ride_id == faint_ride:
		return
	if faint_ride != 0 and _rides.has(faint_ride):
		RideView.fade_tree(_rides[faint_ride].node, false, true)
	faint_ride = ride_id
	if ride_id != 0 and _rides.has(ride_id):
		ModelStyle.sync_faint()
		RideView.fade_tree(_rides[ride_id].node, true, true)


## Game seconds now, for the effects.
func _now(fraction: float) -> float:
	return (float(park.clock.tick) + fraction) / float(SimClock.TICKS_PER_SECOND)


## The player's colors (FEATURES F1, TrackPaint): an instance value on each
## of the ride's track meshes, so nothing is built again; the cars take it
## per instance (see _flush_pools()).
func _paint(v: _TrackRideView, ride: Ride) -> void:
	var code: float = ModelStyle.paint_code(ride.paint)
	if code == v.paint_code:
		return
	v.paint_code = code
	var lums: Vector4 = TrackPaint.lum_of(v.look)
	var painted: Array[MeshInstance3D] = [v.station, v.station_plain, v.station_far, v.mid, v.far]
	for pair: Array in v.chunks:
		painted.append(pair[0] as MeshInstance3D)
		painted.append(pair[1] as MeshInstance3D)
	for idle: Array in v.idles:
		painted.append(idle[0] as MeshInstance3D)
	if v.patch_solid != null:
		painted.append(v.patch_solid)
		painted.append(v.patch_plain)
	for mi: MeshInstance3D in painted:
		mi.set_instance_shader_parameter("paint_code", code)
		mi.set_instance_shader_parameter("paint_lum", lums)


## The warm light a running coaster throws on its track and supports by
## night, and on its cars (linear, full strength).
const TRACK_LIGHT: Color = Color(0.5, 0.36, 0.22)
const TRAIN_LIGHT: Color = Color(0.7, 0.5, 0.3)


## A coaster's own light by night (the shader's ride_light): while it is
## open or testing, its track reads from the station to the top of the lift,
## full low down and half at its top, and its cars carry a warm light of
## their own and their lamps (_place()). None while closed or broken, and
## its bulbs go out too. Eases over about a
## second. Written on the ride's meshes only when it changes or a mesh is
## added (child_entered_tree on the ride's node).
func _track_light(v: _TrackRideView, ride: Ride) -> void:
	var want: float = 0.0
	if ride.state == Ride.State.OPEN or ride.state == Ride.State.TESTING:
		want = 1.0
	# Eased on the frame time, not the park's clock: a coaster opened or
	# closed while the game is paused lights up or goes dark all the same.
	var now: float = want if v.light_now < 0.0 else move_toward(v.light_now, want, clampf(frame_dt, 0.0, 0.25) * 1.2)
	if now == v.light_now and not v.light_dirty:
		return
	v.light_now = now
	v.light_dirty = false
	var value: Vector4 = Vector4.ZERO
	if not ride.track.segments.is_empty():
		var low: float = INF
		var high: float = -INF
		for seg: TrackSegment in ride.track.segments:
			low = minf(low, seg.bottom)
			high = maxf(high, seg.top)
		# Kept at 0 m or over: a negative a means a car copy to the shader.
		var foot: float = clampf(floorf(low), 0.0, 63.0)
		var tall: float = clampf(ceilf(high - foot + 2.0), 2.0, 255.0)
		# The fraction says how far its bulbs are out (0.75 all out).
		value = Vector4(TRACK_LIGHT.r * now, TRACK_LIGHT.g * now, TRACK_LIGHT.b * now, foot * 256.0 + tall + 0.75 * (1.0 - now))
	_set_light(v.node, value)


## Where the sign over a broken coaster stands (its foot): over the middle
## of its first station, above its station building. INF for none.
func sign_point(ride_id: int) -> Vector3:
	var ride: Ride = park.rides.ride(ride_id) if park != null else null
	if ride == null or ride.track == null or ride.track.segments.is_empty() or ride.track.station_count() == 0:
		return Vector3.INF
	var tiles: Array = ride.track.station_tiles(0)
	if tiles.is_empty():
		return Vector3.INF
	var mid: Vector2 = Vector2.ZERO
	for t: Vector2i in tiles:
		mid += Vector2(t) + Vector2(0.5, 0.5)
	mid = mid / float(tiles.size()) * World.TILE
	return Vector3(mid.x, ride.track.segments[0].top + 6.0, mid.y)


func _light_dirty(_child: Node, v: _TrackRideView) -> void:
	v.light_dirty = true


static func _set_light(n: Node, value: Vector4) -> void:
	var g: GeometryInstance3D = n as GeometryInstance3D
	if g != null:
		g.set_instance_shader_parameter("ride_light", value)
	for c: Node in n.get_children():
		_set_light(c, value)


## The coaster that looks under its track this frame, or -1: the one that
## has gone longest since something was built. Looking costs milliseconds per
## coaster, so after a build they take turns, one a frame, instead of all in
## the frame of the build.
func _shape_turn() -> int:
	var turn: int = -1
	var oldest: int = park.world.shape_version
	for id: int in park.rides.ids:
		var v: _TrackRideView = _rides.get(id)
		var ride: Ride = park.rides.ride(id)
		if v == null or ride == null or ride.track == null or v.version != ride.track.version:
			continue
		if v.shape < oldest:
			oldest = v.shape
			turn = id
	return turn


## The built parts of a segment of a shown ride ([main kit, small parts
## kit]), when the track view has them cached; else empty. The Cut out
## overlay reuses them instead of building the pieces again.
func cached_parts(seg: TrackSegment, look: Dictionary) -> Array:
	if park == null:
		return []
	return _seg_cache.get(str(look.get("key", "")) + "|" + _seg_key(seg), [])


## The track mesh of a list of segments, for ghosts. def picks the look;
## null draws the default look.
## level: a zoom level (level()) for the bold track of that level where the
## look has one, as the built track shows it; 0 for the full track.
func build_segments_kits(segments: Array[TrackSegment], def: RideDef = null, level: int = 0) -> Array[MeshKit]:
	var look: Dictionary = Looks.resolve(def)
	var solid: MeshKit = MeshKit.new()
	var plain: MeshKit = MeshKit.new()
	var w: World = park.world if park != null else null
	var bold: bool = level != 0 and TrackFar.handles(look)
	for seg: TrackSegment in segments:
		if bold and seg.flags & TrackSegment.FLAG_STATION == 0:
			solid.append_kit(TrackFar.build(seg, look, w, level))
			continue
		var parts: Array = TrackLooks.build_segment(seg, look, w)
		solid.append_kit(parts[0] as MeshKit)
		plain.append_kit(parts[1] as MeshKit)
	return [solid, plain]


## The themed station front: on the guests' side of the station's middle tile
## (the entrance side), its foot 0.3 m outside the platform edge, facing away
## from the track. One tile along when a gate stands by the middle tile, and
## flat inside the station's own tile when the next tile is taken. Redrawn
## when the extras (the "ride.extra" event), the track or the world change.
func _front(v: _TrackRideView, ride: Ride) -> void:
	var tile: Vector2i = RideStore.station_front_tile(ride)
	var key: String = "none"
	if tile.x >= 0:
		key = "%s|%d|%d|%d|%s" % [ride.front_theme, ride.extras, ride.track.version, park.world.shape_version, str(v.look.get("key", ""))]
	if key != v.front_key:
		v.front_key = key
		v.front.mesh = null
		if tile.x >= 0:
			v.front.mesh = _front_mesh(v, ride)
	if v.front.mesh != null:
		v.front.visible = _level != TrackFar.FAR


func _front_mesh(v: _TrackRideView, ride: Ride) -> ArrayMesh:
	var theme: String = ride.front_theme if Facade.THEMES.has(ride.front_theme) else "fairground"
	var run: Array[TrackSegment] = []
	for r: Array[TrackSegment] in _station_runs(ride.track):
		if r.has(ride.track.segments[0]):
			run = r
			break
	if run.is_empty():
		return null
	var idx: int = run.size() / 2
	# The side with the entrance gate, else the exit gate, else the left.
	var dir_i: int = -1
	if ride.entrance.x >= 0:
		dir_i = ride.entrance_dir
	elif ride.exit.x >= 0:
		dir_i = ride.exit_dir
	var fr: Dictionary = Station._frame(run[idx], v.look, park.world)
	if fr.is_empty():
		return null
	var xf: Transform3D = fr["xf"]
	var side_w: Vector3 = xf.basis.x
	if dir_i >= 0:
		var dv: Vector2i = World.DIRS[dir_i]
		side_w = Vector3(float(dv.x), 0.0, float(dv.y))
	var s: float = 1.0 if side_w.dot(xf.basis.x) >= 0.0 else -1.0
	var dtile: Vector2i = Vector2i(int(roundf(xf.basis.x.x * s)), int(roundf(xf.basis.x.z * s)))
	# A gate by the middle tile moves the front one tile along the station.
	var here: Vector2i = run[idx].tile_in
	for gate: Vector2i in [ride.entrance, ride.exit]:
		if gate.x >= 0 and (gate == here + dtile or gate == here - dtile) and run.size() > 1:
			idx = idx + 1 if idx + 1 < run.size() else idx - 1
			fr = Station._frame(run[idx], v.look, park.world)
			if fr.is_empty():
				return null
			xf = fr["xf"]
			here = run[idx].tile_in
			break
	var outer: float = float(fr["outer"])
	# Flush against the hall wall, the wings reaching the eave and covering
	# the roof edge. About three tiles wide, less for a short station.
	var foot: float = outer + 0.1
	var squash: float = 1.0
	var tang: Vector2i = Vector2i(int(roundf(xf.basis.z.x)), int(roundf(xf.basis.z.z)))
	var tight: bool = false
	var slide_m: float = 0.0
	var base_tile: Vector2i = here
	var tr: TrackRide = ride.track
	if run.size() == 1 and tr.station_length >= 3:
		# Gates on the guests' side, as tile indexes along the station.
		var sd: Vector2i = World.DIRS[tr.station_dir]
		var gates: Array[int] = []
		for gate: Vector2i in [ride.entrance, ride.exit]:
			if gate.x < 0:
				continue
			var rel: Vector2i = gate - tr.station_tile
			var along: int = rel.x * sd.x + rel.y * sd.y
			var across: int = rel.x * dtile.x + rel.y * dtile.y
			if across == 1:
				gates.append(along)
		var sl: Dictionary = Facade.slide(tr.station_length, gates)
		slide_m = (float(sl["c"]) - float(tr.station_length - 1) * 0.5) * World.TILE
		tight = not bool(sl["free"])
		tang = sd
		base_tile = tr.station_tile + sd * int(sl["c"])
	for k: int in range(-1, 2):
		if park.world.has_elements(base_tile + dtile + tang * k):
			tight = true
	if tight:
		foot = minf(foot, World.TILE * 0.5 - 0.15)
		squash = 0.35
	var half_w: float = minf(6.0, float(fr["half_len"]) + 0.5)
	var origin: Vector3 = xf * Vector3(s * foot, float(fr["bottom"]), 0.0) + Vector3(float(tang.x), 0.0, float(tang.y)) * slide_m
	var za: Vector3 = xf.basis.x * s
	var ya: Vector3 = Vector3.UP
	var xa: Vector3 = ya.cross(za).normalized()
	var fxf: Transform3D = Transform3D(Basis(xa, ya, za * squash), origin)
	var solid: MeshKit = MeshKit.new()
	var plain: MeshKit = MeshKit.new()
	Facade.build(solid, plain, theme, fxf, v.look, {"hw": half_w, "eave": 4.2, "ridge": 5.0})
	solid.append_kit(plain)
	return solid.build() if solid.tri_count() > 0 else null


## Marks a segment's built kits for the player's colors (TrackPaint), once,
## when they are built: marking the whole ride after every edit cost most of
## a rebuild.
static func _mark_parts(parts: Array, look: Dictionary) -> void:
	for kit: Variant in parts:
		if kit is MeshKit:
			TrackPaint.mark_track(kit as MeshKit, look)


func _keys(v: _TrackRideView, track: TrackRide) -> PackedStringArray:
	var keys: PackedStringArray = PackedStringArray()
	var look_key: String = str(v.look["key"])
	_tiles.clear()
	_tiles_on = true
	for seg: TrackSegment in track.segments:
		keys.append(look_key + "|" + _seg_key(seg))
	_tiles_on = false
	_tiles.clear()
	return keys


## Builds a track's meshes now, all at once: its first time, a new look, and
## finish_now().
func _rebuild(v: _TrackRideView, track: TrackRide) -> void:
	_ask(v, track)
	_work(v, track, true)


## True for a track never shown before with more pieces to build than the
## patch takes: a ready made coaster placed in one tap. The rides a park opens
## with are built at once in its first frame (most by prepare() already).
func _first_on_worker(v: _TrackRideView, track: TrackRide) -> bool:
	if not _opened or not v.seg_keys.is_empty() or not v.chunk_keys.is_empty() or v.job != null or _has_tips(track):
		return false
	# Never an empty spot: a look with no rough band is built here, as before.
	if not TrackFar.handles(v.look):
		return false
	var look_key: String = str(v.look["key"])
	var fresh: int = 0
	for seg: TrackSegment in track.segments:
		if not _seg_cache.has(look_key + "|" + _seg_key(seg)):
			fresh += 1
			if fresh > PATCH_MOST:
				return true
	return false


## True when a track has more pieces than the patch takes and none of them is
## one the shown meshes have: the ride moved or turned, or its move was undone
## (a move makes the track again, every segment new). Stops at the first
## segment on show, so a piece laid costs nothing here.
func _moved(v: _TrackRideView, track: TrackRide) -> bool:
	if track.segments.size() <= PATCH_MOST or v.shown.is_empty():
		return false
	for seg: TrackSegment in track.segments:
		if v.shown.has(seg.get_instance_id()):
			return false
	return true


## Takes everything a track shows off the screen at once, as if it was never
## built: its chunks, stations, bold copies, shadows and patch. The segment
## store keeps the old parts until the next build sorts them out (v.cached).
func _drop_shown(v: _TrackRideView) -> void:
	for pair: Array in v.chunks:
		(pair[0] as MeshInstance3D).mesh = null
		(pair[1] as MeshInstance3D).mesh = null
	v.chunk_keys = PackedStringArray()
	v.seg_keys = PackedStringArray()
	v.shown.clear()
	v.station.mesh = null
	v.station_plain.mesh = null
	v.station_far.mesh = null
	v.station_key = ""
	v.mid.mesh = null
	v.far.mesh = null
	v.bold_key = 0
	v.shade.mesh = null
	v.shade_station.mesh = null
	v.far_shade.mesh = null
	if v.patch_solid != null:
		v.patch_solid.mesh = null
		v.patch_plain.mesh = null
	_shade_reset(v)


## True while the rough band stands in for a track not built yet: nothing of
## it is in the chunks, and a first build was started on a worker.
func _rough_shown(v: _TrackRideView) -> bool:
	return v.seg_keys.is_empty() and v.chunk_keys.is_empty() and v.pending and v.patch_solid != null and TrackFar.handles(v.look)


## A rough band along the track (TrackFar.rough()), in the patch, while a
## worker builds the real one; the stations come with the build. Only for
## looks with a bold copy (_first_on_worker()).
func _rough(v: _TrackRideView, track: TrackRide) -> void:
	var t: int = Time.get_ticks_usec()
	var kit: MeshKit = TrackFar.rough(track.segments, v.look)
	_mark_parts([kit], v.look)
	if v.patch_solid == null:
		v.patch_solid = MeshInstance3D.new()
		v.patch_solid.material_override = style.material()
		v.node.add_child(v.patch_solid)
		v.patch_plain = MeshInstance3D.new()
		v.patch_plain.material_override = style.material_plain()
		v.node.add_child(v.patch_plain)
	v.paint_code = -1.0
	v.patch_solid.mesh = kit.build() if kit.tri_count() > 0 else null
	v.patch_plain.mesh = null
	OpenProfile.lap("track rough copy", t)


## Asks for the track's meshes as they should be now (keys: the segment keys,
## when made already). _work() builds them on a worker, and the old meshes
## stay on show until the new ones are whole.
func _ask(v: _TrackRideView, track: TrackRide, keys: PackedStringArray = PackedStringArray()) -> void:
	v.want_keys = keys if keys.size() == track.segments.size() else _keys(v, track)
	v.want_version = track.version
	v.pending = true


## Builds every track that is waiting, now (a picture that needs the track
## whole, a test).
func finish_now() -> void:
	if park == null:
		return
	for id: int in _rides:
		var v: _TrackRideView = _rides[id]
		var ride: Ride = park.rides.ride(id)
		if ride == null or ride.track == null:
			continue
		if v.shape != park.world.shape_version and v.version == ride.track.version:
			# Something was built that the coaster has not looked under yet.
			v.shape = park.world.shape_version
			var keys: PackedStringArray = _keys(v, ride.track)
			if keys != (v.want_keys if v.pending else v.seg_keys):
				_ask(v, ride.track, keys)
		if v.pending:
			if v.want_version != ride.track.version:
				_ask(v, ride.track)
			_work(v, ride.track, true)


## True while some track is waiting for its meshes.
func pending() -> bool:
	for v: _TrackRideView in _rides.values():
		if v.pending:
			return true
	return false


## The chunk a segment's triangles go in.
static func _chunk_of(i: int) -> int:
	@warning_ignore("integer_division")
	return i / CHUNK


## Chunks of a track.
static func _chunk_count(track: TrackRide) -> int:
	return maxi(1, _chunk_of(maxi(track.segments.size() - 1, 0)) + 1)


## Works toward the meshes _ask() wanted. now: all of it at once, on this
## thread. Else a worker builds the new segments, joins the changed chunks
## and the bold copies (_BuildJob), and they go on show together in the
## frame it is done; the stations and what goes with the whole track follow
## in that frame. A track with tipping pieces is built at once (they make
## nodes of their own).
func _work(v: _TrackRideView, track: TrackRide, now: bool) -> void:
	if v.job != null:
		var job: _BuildJob = v.job
		if not now and not WorkerThreadPool.is_task_completed(job.task):
			return
		ModelCache.wait_task(job.task)
		v.job = null
		_jobs.erase(job)
		last_job_ms = job.ms
		# Only what the track wants now is kept (an older ask's parts would
		# stay in the store for good).
		var wanted: Dictionary[String, bool] = {}
		for k: String in v.want_keys:
			wanted[k] = true
		for k: String in job.parts:
			if wanted.has(k):
				_seg_cache[k] = job.parts[k]
				v.cached[k] = true
		for k: String in job.leans:
			if wanted.has(k):
				_lean_cache[k] = job.leans[k]
		if not now and job.version == track.version:
			# Shown even when the ground moved again meanwhile (the land tool
			# dragged under a coaster), so the track keeps up; each part is
			# keyed by what it was made from, so the next build makes only
			# what is still out of date.
			for c: int in job.meshes:
				var pair: Array = _chunk(v, c)
				(pair[0] as MeshInstance3D).mesh = job.meshes[c][0]
				(pair[1] as MeshInstance3D).mesh = job.meshes[c][1]
			for chunk: Array in job.chunks:
				if not job.meshes.has(int(chunk[0])):
					continue
				while v.chunk_keys.size() <= int(chunk[0]):
					v.chunk_keys.append("")
				v.chunk_keys[int(chunk[0])] = str(chunk[1])
			if job.bold_done:
				v.mid.mesh = job.mid
				v.far.mesh = job.far
				v.bold_key = job.bold_key
			if job.stations_done:
				_install_stations(v, job)
			v.tip_frames = PackedVector3Array()
			if job.want == hash(v.want_keys):
				_work_now(v, track, true)
				return
			# What it drew is on show now, so the patch drops those pieces.
			for c: int in job.meshes:
				for i: int in range(c * CHUNK, mini((c + 1) * CHUNK, track.segments.size())):
					var seg: TrackSegment = track.segments[i]
					if seg.flags & TrackSegment.FLAG_STATION == 0 or job.stations_done:
						v.shown[seg.get_instance_id()] = true
			_patch(v, track)
			_shade_reset(v)
			_show_level(v)
	if now or _has_tips(track):
		_work_now(v, track, false)
		return
	_start_job(v, track)


## The shadow copy is out of date: the track casts its own until a new one
## is built.
func _shade_reset(v: _TrackRideView) -> void:
	v.shade_ready = false
	v.shade_verts = PackedVector3Array()
	v.shade_station_verts = PackedVector3Array()
	v.shade_joined = false
	v.shade_wait = SHADE_QUIET


## Draws the segments no shown chunk has yet (pieces just laid), built here
## and now, until the build that has them is shown. A piece laid shows in its
## own frame, even when the worker takes a while (a phone, a long coaster).
## Up to PATCH_MOST segments are built for it a change; more (a big undo)
## wait for the build. Pieces laid one after another, faster than a build,
## all stay in the patch until a build has them. A track with tipping pieces is built at once anyway.
func _patch(v: _TrackRideView, track: TrackRide) -> void:
	if _has_tips(track):
		return
	var fresh: Array[int] = []
	for i: int in track.segments.size():
		if not v.shown.has(track.segments[i].get_instance_id()):
			fresh.append(i)
	var solid: MeshKit = MeshKit.new()
	var plain: MeshKit = MeshKit.new()
	var made: int = 0
	for i: int in fresh:
		var key: String = v.want_keys[i]
		if not _seg_cache.has(key):
			if made >= PATCH_MOST:
				continue
			made += 1
			var t: int = Time.get_ticks_usec()
			var parts: Array = TrackLooks.build_segment(track.segments[i], v.look, park.world)
			if TrackFar.handles(v.look) and track.segments[i].flags & TrackSegment.FLAG_STATION == 0:
				parts.append(TrackFar.build(track.segments[i], v.look, park.world, TrackFar.MID))
				parts.append(TrackFar.build(track.segments[i], v.look, park.world, TrackFar.FAR))
			_mark_parts(parts, v.look)
			_seg_cache[key] = parts
			v.cached[key] = true
			OpenProfile.lap("track patch", t)
		var got: Array = _seg_cache[key]
		solid.append_kit(got[0] as MeshKit)
		plain.append_kit(got[1] as MeshKit)
	if v.patch_solid == null:
		if fresh.is_empty():
			return
		v.patch_solid = MeshInstance3D.new()
		v.patch_solid.material_override = style.material()
		v.node.add_child(v.patch_solid)
		v.patch_plain = MeshInstance3D.new()
		v.patch_plain.material_override = style.material_plain()
		v.node.add_child(v.patch_plain)
		v.paint_code = -1.0
	v.patch_solid.mesh = solid.build() if solid.tri_count() > 0 else null
	v.patch_plain.mesh = plain.build(false) if plain.tri_count() > 0 else null


## Lets go of the finished builds of rides taken away.
func _drop_orphans() -> void:
	for i: int in range(_orphans.size() - 1, -1, -1):
		var job: _BuildJob = _orphans[i]
		if WorkerThreadPool.is_task_completed(job.task):
			ModelCache.wait_task(job.task)
			_jobs.erase(job)
			_orphans.remove_at(i)


## True when the track has a tipping piece.
static func _has_tips(track: TrackRide) -> bool:
	for seg: TrackSegment in track.segments:
		if TrackExtras.tips(seg):
			return true
	return false


## Starts a worker build of what changed, or finishes at once when only the
## stations or the whole track's parts are left.
func _start_job(v: _TrackRideView, track: TrackRide) -> void:
	var keys: PackedStringArray = v.want_keys
	var job: _BuildJob = _BuildJob.new()
	job.look = v.look
	job.bold = TrackFar.handles(v.look)
	job.lean = lean_shadows
	job.want = hash(keys)
	job.version = track.version
	var area: Rect2i = Rect2i()
	for i: int in track.segments.size():
		var seg: TrackSegment = track.segments[i]
		if _seg_cache.has(keys[i]):
			continue
		# Copies: the worker never reads what the park may change.
		job.segs.append(seg.copy())
		job.keys.append(keys[i])
		job.stations.append(seg.flags & TrackSegment.FLAG_STATION != 0)
		if seg.box_rect.size != Vector2i.ZERO:
			area = seg.box_rect if area.size == Vector2i.ZERO else area.merge(seg.box_rect)
	var drive: Array = []
	for d: Array in _drive_list(track):
		drive.append([(d[0] as TrackSegment).copy(), d[1]])
	for c: int in _chunk_count(track):
		var ck: String = _chunk_key(v, track, c)
		if c < v.chunk_keys.size() and v.chunk_keys[c] == ck:
			continue
		var a: int = c * CHUNK
		var b: int = mini(a + CHUNK, track.segments.size())
		var drawn: PackedStringArray = PackedStringArray()
		for i: int in range(a, b):
			if track.segments[i].flags & TrackSegment.FLAG_STATION == 0:
				drawn.append(keys[i])
				if _seg_cache.has(keys[i]):
					job.cached[keys[i]] = _seg_cache[keys[i]]
		job.chunks.append([c, ck, drawn, drive if b >= track.segments.size() else []])
	var bk: int = hash(keys)
	if bk != v.bold_key:
		job.bold_key = bk
		for i: int in track.segments.size():
			if track.segments[i].flags & TrackSegment.FLAG_STATION == 0:
				job.bold_keys.append(keys[i])
				if _seg_cache.has(keys[i]):
					job.cached[keys[i]] = _seg_cache[keys[i]]
		if job.bold_keys.is_empty():
			# No track but stations: an empty copy, made at once.
			v.mid.mesh = null
			v.far.mesh = null
			v.bold_key = bk
	var sk: String = _station_key(v, track)
	if sk != v.station_key:
		job.station_key = sk
		var copies: Dictionary[TrackSegment, TrackSegment] = {}
		for i: int in track.segments.size():
			var seg: TrackSegment = track.segments[i]
			if seg.flags & TrackSegment.FLAG_STATION == 0:
				continue
			copies[seg] = seg.copy()
			job.st_segs.append(copies[seg])
			job.st_keys.append(keys[i])
			if _seg_cache.has(keys[i]):
				job.cached[keys[i]] = _seg_cache[keys[i]]
		for run: Array[TrackSegment] in _station_runs(track):
			var copied: Array[TrackSegment] = []
			for seg: TrackSegment in run:
				copied.append(copies[seg])
			job.st_runs.append(copied)
		if track.line and track.is_circuit_complete() and not track.segments.is_empty():
			job.wheels = MeshKit.new()
			_line_wheels(job.wheels, track, v.look)
	if job.segs.is_empty() and job.chunks.is_empty() and job.bold_keys.is_empty() and job.station_key == "":
		_work_now(v, track, true)
		return
	job.world = _ground_for(area.grow(3))
	job.task = WorkerThreadPool.add_task(job.run, false, "Track changes")
	v.job = job
	_jobs.append(job)


## A copy of the ground for a worker: all corner heights, and what stands on
## the tiles of area.
func _ground_for(area: Rect2i) -> World:
	var w: World = park.world
	var copy: _Ground = _Ground.new()
	copy.width = w.width
	copy.height = w.height
	copy.corners = w.corners.duplicate()
	var r: Rect2i = area.intersection(Rect2i(0, 0, w.width, w.height))
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var t: Vector2i = Vector2i(x, y)
			if w.has_elements(t):
				copy.els[t] = w.elements_at(t)
	return copy


## The lift's drive past the chain (TrackRide.lift_driven()) as [[segment,
## upto], ...]: the chain on where the pieces climb, drive tyres on level
## track and curves, so the player sees why the train keeps moving. On the
## last piece it ends at the top when the track goes down after it.
static func _drive_list(track: TrackRide) -> Array:
	var out: Array = []
	var driven: PackedInt32Array = track.lift_driven()
	for n: int in driven.size():
		var i: int = driven[n]
		if i < 0 or i >= track.segments.size():
			continue
		var seg: TrackSegment = track.segments[i]
		if TrackExtras.tips(seg) or seg.flags & TrackSegment.FLAG_STATION:
			continue
		var last: bool = n + 1 >= driven.size() or driven[n + 1] != i + 1
		out.append([seg, TrackLooks.crest(seg) if last and seg.slope_out < 0 else seg.length])
	return out


## The meshes _ask() wanted, built here and now: the missing segments, each
## chunk whose segments changed, the stations, the bold copies, and what goes
## with the whole track. changed: a worker build just went on show.
func _work_now(v: _TrackRideView, track: TrackRide, changed: bool) -> void:
	var keys: PackedStringArray = v.want_keys
	var w: World = park.world
	var bold: bool = TrackFar.handles(v.look)
	var made: bool = changed
	for i: int in track.segments.size():
		var seg: TrackSegment = track.segments[i]
		if TrackExtras.tips(seg) or _seg_cache.has(keys[i]):
			continue
		var t: int = Time.get_ticks_usec()
		var parts: Array = TrackLooks.build_segment(seg, v.look, w)
		if bold and seg.flags & TrackSegment.FLAG_STATION == 0:
			parts.append(TrackFar.build(seg, v.look, w, TrackFar.MID))
			parts.append(TrackFar.build(seg, v.look, w, TrackFar.FAR))
		_mark_parts(parts, v.look)
		_seg_cache[keys[i]] = parts
		v.cached[keys[i]] = true
		OpenProfile.lap("track segments", t)
	var count: int = _chunk_count(track)
	for c: int in count:
		var ck: String = _chunk_key(v, track, c)
		if c < v.chunk_keys.size() and v.chunk_keys[c] == ck:
			continue
		_merge_chunk(v, track, c)
		while v.chunk_keys.size() <= c:
			v.chunk_keys.append("")
		v.chunk_keys[c] = ck
		made = true
	# Chunks past the end of a shorter track.
	while v.chunks.size() > count:
		var gone: Array = v.chunks.pop_back()
		(gone[0] as Node).queue_free()
		(gone[1] as Node).queue_free()
		made = true
	v.chunk_keys.resize(count)
	var sk: String = _station_key(v, track)
	if sk != v.station_key:
		_build_stations(v, track)
		v.station_key = sk
		made = true
	var bk: int = hash(keys)
	if bk != v.bold_key:
		var t2: int = Time.get_ticks_usec()
		var mid: MeshKit = MeshKit.new()
		var far: MeshKit = MeshKit.new()
		if bold:
			for i: int in track.segments.size():
				var seg: TrackSegment = track.segments[i]
				if TrackExtras.tips(seg) or seg.flags & TrackSegment.FLAG_STATION:
					continue
				var parts: Array = _seg_cache[keys[i]]
				if parts.size() >= 4:
					mid.append_kit(parts[2] as MeshKit)
					far.append_kit(parts[3] as MeshKit)
		v.mid.mesh = mid.build() if mid.tri_count() > 0 else null
		v.far.mesh = far.build() if far.tri_count() > 0 else null
		v.bold_key = bk
		made = true
		OpenProfile.lap("track bold copies", t2)
	# What goes with the whole track.
	_grid_marks(v, track)
	v.splash_at = _splash_points(track, v.look)
	# Forget cached segments this ride no longer uses: the last list, and
	# every key it put in the store (an ask overtaken leaves some).
	var now_keys: Dictionary[String, bool] = {}
	for k: String in keys:
		now_keys[k] = true
	for old: String in v.seg_keys:
		if not now_keys.has(old):
			_seg_cache.erase(old)
	for old: String in v.cached.keys():
		if not now_keys.has(old):
			_seg_cache.erase(old)
			_lean_cache.erase(old)
	v.cached = now_keys
	v.seg_keys = keys
	# Every segment is in the chunks now: the patch goes.
	v.shown.clear()
	for seg: TrackSegment in track.segments:
		v.shown[seg.get_instance_id()] = true
	if v.patch_solid != null:
		v.patch_solid.mesh = null
		v.patch_plain.mesh = null
	v.pending = false
	if made:
		for old: String in _lean_cache.keys():
			if not _seg_cache.has(old):
				_lean_cache.erase(old)
		_shade_reset(v)
		var any: bool = v.station.mesh != null
		for pair: Array in v.chunks:
			any = any or (pair[0] as MeshInstance3D).mesh != null or (pair[1] as MeshInstance3D).mesh != null
		if lean_shadows and any and not _shade_queue.has(v.id):
			_shade_queue.append(v.id)
	if v.scenes_version != track.version:
		v.scenes_version = track.version
		_build_scenes(v, track)
	_show_level(v)


## What a chunk is made of: its segments' keys, and on the last chunk the
## track's version, for the lift's drive and the tipping pieces' frames.
func _chunk_key(v: _TrackRideView, track: TrackRide, c: int) -> String:
	var a: int = c * CHUNK
	var b: int = mini(a + CHUNK, track.segments.size())
	var key: String = "\n".join(v.want_keys.slice(a, b))
	if b >= track.segments.size():
		key += "\nv%d" % track.version
	return key


## The chunk's mesh instances, made when first needed (chunk 0 is solid and
## plain).
func _chunk(v: _TrackRideView, c: int) -> Array:
	while v.chunks.size() <= c:
		var s: MeshInstance3D = MeshInstance3D.new()
		s.material_override = style.material()
		v.node.add_child(s)
		var p: MeshInstance3D = MeshInstance3D.new()
		p.material_override = style.material_plain()
		v.node.add_child(p)
		v.chunks.append([s, p])
		# The paint of the ride goes on the new meshes too.
		v.paint_code = -1.0
	return v.chunks[c]


## Joins one chunk's segments (stations apart) into its two meshes. The last
## chunk also holds the lift's drive and the tipping pieces' frames.
func _merge_chunk(v: _TrackRideView, track: TrackRide, c: int) -> void:
	var t: int = Time.get_ticks_usec()
	var pair: Array = _chunk(v, c)
	var solid: MeshKit = MeshKit.new()
	var plain: MeshKit = MeshKit.new()
	var a: int = c * CHUNK
	var b: int = mini(a + CHUNK, track.segments.size())
	for i: int in range(a, b):
		var seg: TrackSegment = track.segments[i]
		if TrackExtras.tips(seg) or seg.flags & TrackSegment.FLAG_STATION:
			continue
		var parts: Array = _seg_cache[v.want_keys[i]]
		solid.append_kit(parts[0] as MeshKit)
		plain.append_kit(parts[1] as MeshKit)
	if b >= track.segments.size():
		# The cached segments are marked for the player's colors already
		# (_mark_parts()); only what is added after them is looked at here.
		var solid_marked: int = solid.cols.size()
		var plain_marked: int = plain.cols.size()
		_drive_parts(plain, track, v.look)
		var tipping: Array = []
		for i: int in track.segments.size():
			var seg: TrackSegment = track.segments[i]
			if TrackExtras.tips(seg):
				# Drawn by itself, turned by the ride (TrackExtras.build_tips()).
				var bare: Array = TrackLooks.build_segment(seg, v.look, park.world, true)
				tipping.append([i, bare[0], bare[1]])
		v.tip_frames = PackedVector3Array()
		if _extras != null:
			var frames_from: int = solid.verts.size()
			_extras.build_tips(v.id, track, tipping, solid, v.node, v.look)
			v.tip_frames = solid.verts.slice(frames_from)
		TrackPaint.mark_track(solid, v.look, solid_marked)
		TrackPaint.mark_track(plain, v.look, plain_marked)
	(pair[0] as MeshInstance3D).mesh = solid.build() if solid.tri_count() > 0 else null
	(pair[1] as MeshInstance3D).mesh = plain.build(false) if plain.tri_count() > 0 else null
	OpenProfile.lap("track chunks", t)


## What the stations are made of: their segments' keys in their runs (a run
## that wraps round the start is one), and the line's wheels. A piece laid
## or taken away elsewhere leaves it as it is.
func _station_key(v: _TrackRideView, track: TrackRide) -> String:
	var at: Dictionary[TrackSegment, int] = {}
	for i: int in track.segments.size():
		if track.segments[i].flags & TrackSegment.FLAG_STATION:
			at[track.segments[i]] = i
	var parts: PackedStringArray = PackedStringArray()
	for run: Array[TrackSegment] in _station_runs(track):
		parts.append("run")
		for seg: TrackSegment in run:
			parts.append(v.want_keys[at[seg]])
	parts.append(str(track.line and track.is_circuit_complete() and not track.segments.is_empty()))
	return "\n".join(parts)


## Puts up the stations a worker built (_BuildJob._stations()).
func _install_stations(v: _TrackRideView, job: _BuildJob) -> void:
	for old_idle: Array in v.idles:
		(old_idle[0] as MeshInstance3D).queue_free()
	v.idles.clear()
	for d: Array in job.st_idles:
		var imi: MeshInstance3D = MeshInstance3D.new()
		imi.mesh = d[0] as ArrayMesh
		imi.material_override = style.material()
		imi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		imi.transform = d[1] as Transform3D
		v.node.add_child(imi)
		v.idles.append([imi, d[1], str(d[2]), (d[1] as Transform3D).origin])
		# The paint of the ride goes on the new mesh too.
		v.paint_code = -1.0
	v.station.mesh = job.st_meshes[0]
	v.station_plain.mesh = job.st_meshes[1]
	v.station_far.mesh = job.st_meshes[2]
	v.station_key = job.station_key


## The stations: their pieces, what each station has once (booth, sign,
## stairs, small moving things) and the simple far house.
func _build_stations(v: _TrackRideView, track: TrackRide) -> void:
	var t: int = Time.get_ticks_usec()
	var st_solid: MeshKit = MeshKit.new()
	var st_plain: MeshKit = MeshKit.new()
	var st_far: MeshKit = MeshKit.new()
	var w: World = park.world
	for i: int in track.segments.size():
		var seg: TrackSegment = track.segments[i]
		if seg.flags & TrackSegment.FLAG_STATION == 0 or TrackExtras.tips(seg):
			continue
		var parts: Array = _seg_cache[v.want_keys[i]]
		st_solid.append_kit(parts[0] as MeshKit)
		st_plain.append_kit(parts[1] as MeshKit)
		Station.build_far(st_far, seg, v.look, w)
	var marked: int = st_solid.cols.size()
	var marked_plain: int = st_plain.cols.size()
	for old_idle: Array in v.idles:
		(old_idle[0] as MeshInstance3D).queue_free()
	v.idles.clear()
	for run: Array[TrackSegment] in _station_runs(track):
		var idle_defs: Array = []
		Station.build_once(st_solid, st_plain, run, v.look, w, idle_defs)
		for d: Dictionary in idle_defs:
			var imi: MeshInstance3D = MeshInstance3D.new()
			var ik: MeshKit = d["kit"] as MeshKit
			TrackPaint.mark_track(ik, v.look)
			imi.mesh = ik.build()
			imi.material_override = style.material()
			imi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			imi.transform = d["pivot"] as Transform3D
			v.node.add_child(imi)
			v.idles.append([imi, d["pivot"], str(d["kind"]), (d["pivot"] as Transform3D).origin])
			# The paint of the ride goes on the new mesh too.
			v.paint_code = -1.0
		Station.build_far_sign(st_far, run, v.look, w)
	if track.line and track.is_circuit_complete() and not track.segments.is_empty():
		_line_wheels(st_solid, track, v.look)
	TrackPaint.mark_track(st_solid, v.look, marked)
	TrackPaint.mark_track(st_plain, v.look, marked_plain)
	TrackPaint.mark_track(st_far, v.look)
	v.station.mesh = st_solid.build() if st_solid.tri_count() > 0 else null
	v.station_plain.mesh = st_plain.build(false) if st_plain.tri_count() > 0 else null
	v.station_far.mesh = st_far.build() if st_far.tri_count() > 0 else null
	OpenProfile.lap("track stations", t)


## The story ride's scenes (src/models/trains/story_scenes.gd): one mesh for
## everything that stands still, one per mover, and one material with the
## scenes' lamps. Hidden until someone rides.
func _build_scenes(v: _TrackRideView, track: TrackRide) -> void:
	if v.scenes != null:
		v.scenes.queue_free()
		v.scenes = null
	v.scene_movers.clear()
	if str(v.look.get("track", "")) != "show_tunnel":
		return
	var placed: Array[Array] = StoryScenes.places(track, float(v.look.get("lift", LIFT)))
	if placed.is_empty():
		return
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = STORY_SHADER
	v.scenes = Node3D.new()
	v.scenes.name = "StoryScenes"
	v.scenes.visible = false
	v.node.add_child(v.scenes)
	var still: MeshKit = MeshKit.new()
	var lamps: PackedVector4Array = PackedVector4Array()
	var lamp_cols: PackedVector4Array = PackedVector4Array()
	for p: Array in placed:
		var xf: Transform3D = p[1]
		var parts: Dictionary = StoryScenes.build(str(p[0]))
		still.append_kit(parts["still"] as MeshKit, xf)
		for m: Dictionary in parts["movers"]:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = (m["kit"] as MeshKit).build(false)
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			v.scenes.add_child(mi)
			var pivot: Transform3D = xf * (m["at"] as Transform3D)
			mi.transform = pivot
			v.scene_movers.append([mi, pivot, str(m["kind"])])
		var l: Vector4 = parts["lamp"]
		var at: Vector3 = xf * Vector3(l.x, l.y, l.z)
		var c: Color = parts["lamp_col"]
		if lamps.size() < 5:
			lamps.append(Vector4(at.x, at.y, at.z, l.w))
			lamp_cols.append(Vector4(c.r, c.g, c.b, c.a))
	while lamps.size() < 5:
		lamps.append(Vector4.ZERO)
		lamp_cols.append(Vector4.ZERO)
	mat.set_shader_parameter("lamp_at", lamps)
	mat.set_shader_parameter("lamp_col", lamp_cols)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = still.build(false)
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.scenes.add_child(body)


## Shows the story scenes while the ride camera is on (they are inside the
## building, so the overview never sees them) and moves their movers.
func _story_scenes(v: _TrackRideView, fraction: float) -> void:
	if v.scenes == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var riding: bool = cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE
	v.scenes.visible = riding
	if not riding:
		return
	var t: float = (float(park.clock.tick) + fraction) / float(SimClock.TICKS_PER_SECOND)
	for m: Array in v.scene_movers:
		(m[0] as MeshInstance3D).transform = (m[1] as Transform3D) * StoryScenes.motion(str(m[2]), t, ModelStyle.motion())


## Moves the small things on stations (a swinging lantern, a turning beacon,
## a clock hand) by the view's own time. They stand still with reduced
## motion, are hidden when the camera is far, and sleep while off the screen.
func _idles(v: _TrackRideView, fraction: float) -> void:
	if v.idles.is_empty():
		return
	var near: bool = _level != TrackFar.FAR
	var t: float = _now(fraction)
	for idle: Array in v.idles:
		var mi: MeshInstance3D = idle[0] as MeshInstance3D
		mi.visible = near
		if not near:
			continue
		if not _planes.is_empty() and not CameraRig.sees(_planes, idle[3] as Vector3, 6.0):
			continue
		mi.transform = (idle[1] as Transform3D) * Styles.motion(str(idle[2]), t, ModelStyle.motion())


## The station pieces of a track in runs of pieces next to each other, in
## track order. A run that wraps past the end of a full loop is one run (a
## line's two ends are two stations).
static func _station_runs(track: TrackRide) -> Array[Array]:
	var runs: Array[Array] = []
	var run: Array[TrackSegment] = []
	for seg: TrackSegment in track.segments:
		if seg.flags & TrackSegment.FLAG_STATION:
			run.append(seg)
		elif not run.is_empty():
			runs.append(run)
			run = []
	if not run.is_empty():
		var first: Array[TrackSegment] = []
		if not runs.is_empty():
			first.assign(runs[0])
		var wraps: bool = not track.line and track.is_circuit_complete() and not first.is_empty() and first[0] == track.segments[0]
		if wraps and run[0] != first[0]:
			run.append_array(first)
			runs[0] = run
		else:
			runs.append(run)
	return runs


## Shows the meshes for the zoom level: full track near, bold track at
## middle and far zoom (where the look has one), simple stations far out.
func _show_level(v: _TrackRideView) -> void:
	var bold: bool = v.mid.mesh != null and _level > 0
	for pair: Array in v.chunks:
		(pair[0] as MeshInstance3D).visible = not bold
		(pair[1] as MeshInstance3D).visible = not bold
	# Near: the lean copy casts the track's shadow when it is ready, and
	# the stations' (shown at the middle zoom too) unless far out.
	var lean_st: bool = v.shade_ready and lean_shadows and _level != TrackFar.FAR
	var lean: bool = lean_st and not bold
	v.shade.visible = lean
	v.shade_station.visible = lean_st
	var off: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var on: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for pair: Array in v.chunks:
		(pair[0] as MeshInstance3D).cast_shadow = off if lean else on
		(pair[1] as MeshInstance3D).cast_shadow = off if lean else on
	v.station.cast_shadow = off if lean_st else on
	v.station_plain.cast_shadow = off if lean_st else on
	v.mid.visible = bold and _level == TrackFar.MID
	v.far.visible = bold and _level == TrackFar.FAR
	var far_cast: bool = v.mid.visible and v.far.mesh != null and lean_shadows and TrackFar.casts_far(v.look)
	v.far_shade.mesh = v.far.mesh
	v.far_shade.visible = far_cast
	v.mid.cast_shadow = off if far_cast else on
	var simple: bool = _level == TrackFar.FAR
	v.station.visible = not simple
	v.station_plain.visible = not simple
	v.station_far.visible = simple
	# Far out a car's shadow is a pixel or two.
	for pool: _CarPool in _pools.values():
		pool.mmi.cast_shadow = _car_shadow()


## Works on the oldest out of date shadow copy: after SHADE_QUIET frames,
## builds its missing lean segments for up to SHADE_BUDGET_US a frame (at
## least one), then joins them in one frame and makes the mesh in the next.
## Until then the shown track casts its own shadow, so there is never a gap.
func _shade_step() -> void:
	var t0: int = Time.get_ticks_usec()
	while not _shade_queue.is_empty():
		var id: int = _shade_queue[0]
		var v: _TrackRideView = _rides.get(id)
		var ride: Ride = park.rides.ride(id) if park != null else null
		if v == null or ride == null or ride.track == null or v.version != ride.track.version or v.seg_keys.size() != ride.track.segments.size() or not lean_shadows:
			_shade_queue.remove_at(0)
			continue
		if v.pending:
			# The track is still being built: its copy waits for it.
			return
		if v.shade_wait > 0:
			v.shade_wait -= 1
			return
		var track: TrackRide = ride.track
		if v.shade_joined:
			var tb: int = Time.get_ticks_usec()
			v.shade.mesh = _corners_mesh(v.shade_verts)
			v.shade_station.mesh = _corners_mesh(v.shade_station_verts)
			OpenProfile.lap("shadow copy, built", tb)
			v.shade_verts = PackedVector3Array()
			v.shade_station_verts = PackedVector3Array()
			v.shade_joined = false
			v.shade_ready = v.shade.mesh != null or v.shade_station.mesh != null
			_shade_queue.remove_at(0)
			_show_level(v)
			return
		var built: bool = false
		for i: int in track.segments.size():
			var key: String = v.seg_keys[i]
			var seg: TrackSegment = track.segments[i]
			if _lean_cache.has(key) or TrackExtras.tips(seg):
				continue
			if built and Time.get_ticks_usec() - t0 > SHADE_BUDGET_US:
				return
			var parts: Array = TrackLooks.build_segment(seg, v.look, park.world, false, true)
			var corners: PackedVector3Array = (parts[0] as MeshKit).verts
			corners.append_array((parts[1] as MeshKit).verts)
			_lean_cache[key] = corners
			built = true
		if built:
			return
		var tj: int = Time.get_ticks_usec()
		var all: PackedVector3Array = PackedVector3Array()
		var st: PackedVector3Array = PackedVector3Array()
		for i: int in track.segments.size():
			var corners: PackedVector3Array = _lean_cache.get(v.seg_keys[i], PackedVector3Array())
			if track.segments[i].flags & TrackSegment.FLAG_STATION:
				st.append_array(corners)
			else:
				all.append_array(corners)
		# The lift's drive and what each station has once (booth, sign,
		# stairs, line wheels), lean too.
		var drive: MeshKit = LeanKit.new()
		_drive_parts(drive, track, v.look)
		all.append_array(drive.verts)
		all.append_array(v.tip_frames)
		var once: MeshKit = LeanKit.new()
		for run: Array[TrackSegment] in _station_runs(track):
			Station.build_once(once, once, run, v.look, park.world, [])
		if track.line and track.is_circuit_complete() and not track.segments.is_empty():
			_line_wheels(once, track, v.look)
		st.append_array(once.verts)
		v.shade_verts = all
		v.shade_station_verts = st
		v.shade_joined = true
		OpenProfile.lap("shadow copy, joined", tj)
		return


## A mesh of triangle corners alone, or null when there are none.
static func _corners_mesh(corners: PackedVector3Array) -> ArrayMesh:
	if corners.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	var mesh: ArrayMesh = MeshKit.serial_mesh([[Mesh.PRIMITIVE_TRIANGLES, arrays]])
	return mesh


## The mesh that casts a ride's shadow now when it is the lean copy, else
## null (for tests and the bench).
func lean_shadow_of(id: int) -> ArrayMesh:
	var v: _TrackRideView = _rides.get(id)
	return v.shade.mesh as ArrayMesh if v != null and v.shade.visible else null


## The lift's drive past the chain (TrackRide.lift_driven()): the chain on
## where the pieces climb, drive tyres on level track and curves, so the
## player sees why the train keeps moving. On the last piece it ends at the
## top when the track goes down after it.
func _drive_parts(kit: MeshKit, track: TrackRide, look: Dictionary) -> void:
	for d: Array in _drive_list(track):
		TrackLooks.drive(kit, d[0] as TrackSegment, look, float(d[1]))


func _car_shadow() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _level == TrackFar.FAR else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _seg_key(seg: TrackSegment) -> String:
	var a: Transform3D = seg.frame_at(0.0)
	var b: Transform3D = seg.frame_at(seg.length)
	return "%d|%s|%d|%.3f|%s|%s|%s|%s" % [seg.get_instance_id(), seg.piece, seg.flags, seg.length, str(a.origin), str(b.origin), str(b.basis.y), _below(seg)]


## What stands under a segment's tiles, lower than its rail, the paths
## round them that splayed feet, pads and side posts could reach (one tile
## round, two where the rail is more than RING_HIGH over the ground), and the
## ground there and one tile round it: the supports step around things and
## stand on the ground, so the segment is rebuilt when any of them changes.
## A rail this far over its tile's ground (m) has splayed feet that reach
## two tiles out (timber bents about 0.95 + 0.09 h m to a side).
const RING_HIGH: int = 24


func _below(seg: TrackSegment) -> String:
	var w: World = park.world if park != null else null
	if w == null or w.width <= 0:
		return ""
	# Numbers, not text: this runs for every segment of a coaster after any
	# build, and formatting text was most of its cost. The elements under
	# the rail stay readable in the key; the ground goes in as a hash, as
	# before. What stands on a tile is read once per _keys() (_tile_els()).
	var under: PackedInt32Array = PackedInt32Array()
	var ground: PackedInt32Array = PackedInt32Array()
	var ring: PackedInt32Array = PackedInt32Array()
	var own: Dictionary[Vector2i, bool] = {}
	for b: Variant in seg.boxes:
		if b is Array and (b as Array).size() >= 5:
			own[Vector2i(int(b[0]), int(b[1]))] = true
	var seen: Dictionary[Vector2i, bool] = {}
	var cw: int = w.width + 1
	var cs: PackedInt32Array = w.corners
	var station: bool = seg.flags & TrackSegment.FLAG_STATION != 0
	for b: Variant in seg.boxes:
		if not b is Array or (b as Array).size() < 5:
			continue
		var box: Array = b
		var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
		var top: int = int(box[4])
		var els: PackedInt32Array = _tile_els(w, tile)
		for k: int in range(0, els.size(), 2):
			if els[k + 1] <= top:
				under.append_array([tile.x, tile.y, els[k], els[k + 1]])
		for cy: int in range(maxi(tile.y - 1, 0), mini(tile.y + 3, w.height + 1)):
			var row: int = cy * cw
			for cx: int in range(maxi(tile.x - 1, 0), mini(tile.x + 3, cw)):
				ground.append(cs[row + cx])
		# Stations have no supports to step aside.
		if station:
			continue
		var r: int = 2 if top - w.tile_low(tile) > RING_HIGH else 1
		for ry: int in range(tile.y - r, tile.y + r + 1):
			for rx: int in range(tile.x - r, tile.x + r + 1):
				var t: Vector2i = Vector2i(rx, ry)
				if own.has(t) or seen.has(t):
					continue
				seen[t] = true
				var near: PackedInt32Array = _tile_els(w, t)
				for k: int in range(0, near.size(), 2):
					if near[k] == World.EL_PATH:
						ring.append_array([rx, ry, near[k + 1]])
	return "%s;%d;%d" % [str(under), hash(ground), hash(ring)]


## What stands on a tile as [kind, top, ...], read once per _keys() call
## (_tiles holds it meanwhile; kept nowhere outside one).
func _tile_els(w: World, t: Vector2i) -> PackedInt32Array:
	var got: Variant = _tiles.get(t)
	if got != null:
		return got
	var out: PackedInt32Array = PackedInt32Array()
	if w.has_elements(t):
		for e: Dictionary in w.elements_at(t):
			out.append(int(e["kind"]))
			out.append(int(e["to"]))
	if _tiles_on:
		_tiles[t] = out
	return out


## The car in front of the ride camera's eye, with its seats built fine.
func _fine_car_mesh(look: Dictionary, part: int, per_car: int) -> ArrayMesh:
	var key: String = "%s|%d|%d|fine" % [str(look["key"]), part, per_car]
	if not _car_cache.has(key):
		_car_cache[key] = TrackPaint.mark_car(TrainCars.build(look, part, per_car, true)["mesh"] as ArrayMesh, look)
	return _car_cache[key]


## variant picks the color of a go-kart (the kart's number in the race).
func _car_mesh(look: Dictionary, part: int, per_car: int, variant: int = 0) -> ArrayMesh:
	var key: String = "%s|%d|%d|%d" % [str(look["key"]), part, per_car, variant]
	if not _car_cache.has(key):
		var t: int = Time.get_ticks_usec()
		var made: Dictionary = look
		if variant > 0:
			made = look.duplicate()
			made["variant"] = variant
		_car_cache[key] = TrackPaint.mark_car(TrainCars.build(made, part, per_car)["mesh"] as ArrayMesh, look)
		OpenProfile.lap("train car meshes", t)
	return _car_cache[key]


func _trains(v: _TrackRideView, ride: Ride, fraction: float, rider_xfs: Array[Transform3D], rider_looks: PackedInt32Array) -> void:
	var track: TrackRide = ride.track
	var shape: Vector2i = Vector2i(track.train_count, track.cars)
	var seats_per_train: int = track.seats_per_train()
	@warning_ignore("integer_division")
	var seats_per_car: int = seats_per_train / maxi(1, shape.y) if seats_per_train > 0 else 0
	var train_look: String = str(v.look["train"])
	var engine: bool = track.engine_length > 0.0 and TrainCars.has_engine(train_look)
	if shape != v.train_shape or engine != (v.engines.size() > 0):
		_free_cars(v)
		if engine:
			var pool_e: _CarPool = _pool(_car_mesh(v.look, TrainCars.ENGINE, 0), TrackPaint.lum_of(v.look))
			for t: int in shape.x:
				v.engines.append([pool_e, _take(pool_e)])
		var front: ArrayMesh = _car_mesh(v.look, TrainCars.FRONT, seats_per_car)
		var karts: bool = train_look == "kart"
		var middle: ArrayMesh = _car_mesh(v.look, TrainCars.MIDDLE, seats_per_car)
		var rear: ArrayMesh = _car_mesh(v.look, TrainCars.REAR, seats_per_car) if TrainCars.has_rear(train_look) else middle
		for i: int in shape.x * shape.y:
			var c: int = i % maxi(1, shape.y)
			var mesh: ArrayMesh = middle
			if c == 0 or TrainCars.all_front(train_look):
				mesh = front
				if karts:
					@warning_ignore("integer_division")
					mesh = _car_mesh(v.look, TrainCars.FRONT, seats_per_car, (i / maxi(1, shape.y)) % 6)
			elif c == shape.y - 1:
				mesh = rear
			var pool: _CarPool = _pool(mesh, TrackPaint.lum_of(v.look))
			v.cars.append([pool, _take(pool)])
		v.seats = TrainCars.seat_list(train_look, seats_per_car)
		v.train_shape = shape
		_grid_marks(v, track)
	var show: bool = track.segments.size() > 0
	var reach: float = track.train_length() + 6.0
	var now: float = (float(park.clock.tick) + fraction) / float(SimClock.TICKS_PER_SECOND)
	for t: int in shape.x:
		var head: Transform3D = track.car_transform(t, 0, fraction) if show else Transform3D.IDENTITY
		if not _planes.is_empty() and head.origin != Vector3.ZERO and not CameraRig.sees(_planes, head.origin, reach):
			for c: int in shape.y:
				_place(v.cars[t * shape.y + c], HIDDEN)
			if t < v.engines.size():
				_place(v.engines[t], HIDDEN)
			continue
		if t < v.engines.size():
			_engine(v, ride, t, fraction, now)
		for c: int in shape.y:
			var car: Array = v.cars[t * shape.y + c]
			var xf: Transform3D = head if c == 0 else (track.car_transform(t, c, fraction) if show else Transform3D.IDENTITY)
			if not show or xf.origin == Vector3.ZERO:
				_place(car, HIDDEN)
				continue
			xf = car_frame(xf, train_look)
			xf = car_motion(xf, track, train_look, t, c, fraction)
			xf = TrackExtras.seat_turn(xf, track, t, c, fraction)
			var plain: Transform3D = xf
			xf = boosted(xf, train_look, _boost)
			if ride.state == Ride.State.CRASHED and t < track.trains.size() and track.trains[t].frozen:
				xf = derailed(xf, c)
			if _eye.x == ride.id and _eye.y == t and _eye.z == c:
				_place(car, HIDDEN)
				_eye_car.transform = xf * _eye_squash
				_eye_car.visible = true
				# From the seat only the cone on the track ahead: the lamps'
				# own halos would sit in the rider's face.
				var eye_role: int = _role(c, shape.y, train_look, engine) & ROLE_HEAD
				if eye_role != 0 and v.light_now > 0.0 and _lamps_on:
					_car_lamps(car[0], xf, eye_role, v.light_now, false)
				_eye_car.set_instance_shader_parameter("paint_code", maxf(v.paint_code, 0.0))
				_eye_car.set_instance_shader_parameter("paint_lum", TrackPaint.lum_of(v.look))
				_eye_dash.set_instance_shader_parameter("paint_code", maxf(v.paint_code, 0.0))
				_eye_dash.set_instance_shader_parameter("paint_lum", TrackPaint.lum_of(v.look))
			elif _eye.x == ride.id and _eye.y == t and _eye.z > 0 and c == _eye.z - 1 and _near_car != null and train_look != "kart":
				# The car right in front of the eye: its seats as the rider sees
				# them from behind (TrainCars.build(fine)).
				_place(car, HIDDEN)
				var near_part: int = TrainCars.MIDDLE
				if c == 0 or TrainCars.all_front(train_look):
					near_part = TrainCars.FRONT
				elif c == shape.y - 1 and TrainCars.has_rear(train_look):
					near_part = TrainCars.REAR
				_near_car.mesh = _fine_car_mesh(v.look, near_part, seats_per_car)
				_near_car.transform = xf
				_near_car.visible = true
				_near_car.set_instance_shader_parameter("paint_code", maxf(v.paint_code, 0.0))
				_near_car.set_instance_shader_parameter("paint_lum", TrackPaint.lum_of(v.look))
				var near_role: int = _role(c, shape.y, train_look, engine)
				if near_role != 0 and v.light_now > 0.0 and _lamps_on:
					_car_lamps(car[0], xf, near_role, v.light_now)
			else:
				_place(car, xf, v.paint_code, maxf(v.light_now, 0.0), _role(c, shape.y, train_look, engine))
			if seats_per_car <= 0:
				continue
			var arms: float = _arms(xf)
			# Riders in the car right in front of the eye are drawn finer.
			var near_flag: int = CrowdView.RIDER_NEAR if _eye.x == ride.id and _eye.y == t and _eye.z > 0 and c == _eye.z - 1 else 0
			for s: int in mini(seats_per_car, v.seats.size()):
				var idx: int = t * seats_per_train + c * seats_per_car + s
				if idx >= ride.riders.size() or ride.riders[idx] == 0:
					continue
				var g: Guest = park.guests.guest(ride.riders[idx])
				if g == null:
					continue
				rider_xfs.append(plain * v.seats[s] if _boost <= 1.0 else Transform3D(plain.basis * v.seats[s].basis, xf * v.seats[s].origin))
				rider_looks.append(CrowdView.rider_code(g, arms) | near_flag)


## A car slot that draws nothing.
const HIDDEN: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


## The pool for a car mesh, made when first needed. lums: the look's own
## luminance per paint slot (one car mesh is one look). Each car carries its
## ride's paint code in its custom data's w.
func _pool(mesh: ArrayMesh, lums: Vector4 = Vector4.ONE) -> _CarPool:
	if _pools.has(mesh):
		return _pools[mesh]
	var pool: _CarPool = _CarPool.new()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	# A box over the whole park. Left to itself the engine measures the box a frame
	# late, so cars that just jumped (a new train, a loaded park) are not drawn.
	mm.custom_aabb = AABB(Vector3(-32.0, -32.0, -32.0),
			Vector3(float(park.world.width) * World.TILE + 64.0, 320.0, float(park.world.height) * World.TILE + 64.0))
	pool.mmi = MultiMeshInstance3D.new()
	pool.mmi.name = "Cars_%d" % _pools.size()
	pool.mmi.multimesh = mm
	pool.mmi.material_override = style.material()
	pool.mmi.set_instance_shader_parameter("paint_custom", 1.0)
	pool.mmi.set_instance_shader_parameter("paint_lum", lums)
	if mesh.has_meta("lamps"):
		pool.lamps = mesh.get_meta("lamps") as Dictionary
	# Each car's own light by night: the color here, the strength per car in
	# its custom data's red (the shader's ride_light, a below 0).
	pool.mmi.set_instance_shader_parameter("ride_light", Vector4(TRAIN_LIGHT.r, TRAIN_LIGHT.g, TRAIN_LIGHT.b, -1.0))
	pool.mmi.cast_shadow = _car_shadow()
	add_child(pool.mmi)
	_pools[mesh] = pool
	return pool


## A free slot in a pool, hidden until placed.
func _take(pool: _CarPool) -> int:
	var slot: int
	if not pool.free.is_empty():
		slot = pool.free[pool.free.size() - 1]
		pool.free.resize(pool.free.size() - 1)
	else:
		slot = pool.used
		pool.used += 1
		pool.xfs.append(HIDDEN)
		pool.codes.append(0.0)
		pool.lights.append(0.0)
		pool.roles.append(0.0)
		var mm: MultiMesh = pool.mmi.multimesh
		if mm.instance_count < pool.used:
			# Growing clears the MultiMesh; the next flush writes it again.
			mm.instance_count = maxi(16, mm.instance_count * 2)
	_place([pool, slot], HIDDEN)
	return slot


func _place(car: Array, xf: Transform3D, code: float = 0.0, light: float = 0.0, role: int = 0) -> void:
	var pool: _CarPool = car[0]
	pool.xfs[int(car[1])] = xf
	pool.codes[int(car[1])] = maxf(code, 0.0)
	pool.lights[int(car[1])] = light
	pool.roles[int(car[1])] = float(role)
	if role != 0 and light > 0.0 and _lamps_on and xf.basis.x != Vector3.ZERO:
		_car_lamps(pool, xf, role, light)


## A car's role for its lamps: the first car of a train shows its head
## lamps (not behind an engine, which has its own), the last its tail lamps,
## a car that is both shows both. Every car of a single car look is both.
const ROLE_HEAD: int = 1
const ROLE_TAIL: int = 2


static func _role(c: int, cars: int, train_look: String, engine: bool) -> int:
	if TrainCars.all_front(train_look):
		return ROLE_HEAD | ROLE_TAIL
	var role: int = 0
	if c == 0 and not engine:
		role |= ROLE_HEAD
	if c == cars - 1:
		role |= ROLE_TAIL
	return role


## Lamp glows by night: head lamps warm white and a clear point at zoom 34,
## tail lamps small and red, and a short soft cone of light ahead of a
## train's first car. Meters and linear light.
const HEAD_GLOW: float = 1.5
const TAIL_GLOW: float = 0.75
const HEAD_LIGHT: Color = Color(1.6, 1.35, 0.95)
const TAIL_LIGHT: Color = Color(1.5, 0.1, 0.05)
const CONE_LIGHT: Color = Color(0.8, 0.66, 0.45)
const CONE_LONG: float = 2.6
const CONE_WIDE: float = 1.3
## Whether lamp glows are gathered this frame (night, set in update_view()).
var _lamps_on: bool = false
## The car the ride camera sits in (set_eye_car()): ride id (0 for none),
## train and car, and its two meshes drawn in place of its copy.
var _eye: Vector3i = Vector3i.ZERO
## The car right in front of the eye's car, drawn from _fine_car_mesh().
var _near_car: MeshInstance3D
var _eye_car: MeshInstance3D
var _eye_dash: MeshInstance3D
var _eye_sink: float = 0.0
## Squeezes the car up or down about the eye's height (set_eye_car()), so a
## short wide screen still shows the cockpit in its lower part.
var _eye_squash: Transform3D = Transform3D.IDENTITY
## A soft warm light of its own at night for the cockpit, as if from its
## lamps (the shader's ride_light: foot 0, 255 m tall, bulbs on).
const EYE_LIGHT: Vector4 = Vector4(0.26, 0.19, 0.12, 255.0)


## The ride camera's own car: drawn from car and dash (RideCockpit) instead
## of its copy, the dash sunk by sink meters. ride_id 0 (or a null car)
## gives the copy back. squash below 1 brings the car's heights that much
## closer to eye_y (the eye's height in the car), so it shows higher up in
## a view that is short for its width.
func set_eye_car(ride_id: int, train: int, car_index: int, car: ArrayMesh, dash: ArrayMesh, sink: float, squash: float = 1.0, eye_y: float = 0.0) -> void:
	if ride_id == 0 or car == null:
		_eye = Vector3i.ZERO
		if _eye_car != null:
			_eye_car.visible = false
			_near_car.visible = false
		return
	_eye = Vector3i(ride_id, train, car_index)
	_eye_sink = sink
	_eye_squash = Transform3D(Basis.from_scale(Vector3(1.0, squash, 1.0)), Vector3(0.0, eye_y * (1.0 - squash), 0.0))
	if _eye_car == null:
		_eye_car = MeshInstance3D.new()
		_eye_car.name = "EyeCar"
		_eye_car.material_override = style.material()
		_eye_car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_eye_car.set_instance_shader_parameter("ride_light", EYE_LIGHT)
		add_child(_eye_car)
		_eye_dash = MeshInstance3D.new()
		_eye_dash.name = "EyeDash"
		_eye_dash.material_override = style.material()
		_eye_dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_eye_dash.set_instance_shader_parameter("ride_light", EYE_LIGHT)
		_eye_car.add_child(_eye_dash)
		_near_car = MeshInstance3D.new()
		_near_car.name = "NearCar"
		_near_car.material_override = style.material()
		_near_car.set_instance_shader_parameter("ride_light", EYE_LIGHT)
		_near_car.visible = false
		add_child(_near_car)
	_eye_car.mesh = car
	_eye_dash.mesh = dash
	_eye_dash.visible = dash != null
	_eye_dash.position = Vector3(0.0, -sink, 0.0)


## The ride whose station thins out near the ride camera's eye (0 none):
## its station meshes take ModelStyle.near_fade() while it is ridden. Call
## it every frame; a station made again takes it too.
func set_near_station(ride_id: int) -> void:
	if ride_id != _near_ride and _rides.has(_near_ride):
		_station_material(_rides[_near_ride], false)
	_near_ride = ride_id
	if _rides.has(ride_id):
		_station_material(_rides[ride_id], true)


var _near_ride: int = 0


func _station_material(v: _TrackRideView, near: bool) -> void:
	var nodes: Array[MeshInstance3D] = [v.station, v.station_plain]
	for idle: Array in v.idles:
		nodes.append(idle[0] as MeshInstance3D)
	for i: int in nodes.size():
		var mi: MeshInstance3D = nodes[i]
		if mi == null or not is_instance_valid(mi):
			continue
		var want: Material = ModelStyle.near_fade() if near else (style.material_plain() if i == 1 else style.material())
		if mi.material_override != want:
			mi.material_override = want


## True while the ride camera's car is drawn from its own meshes.
func eye_car_shown() -> bool:
	return _eye_car != null and _eye_car.visible and _eye != Vector3i.ZERO


## The glows of one placed car's shown lamps, and its cone ahead. glows
## false gives the cone alone.
func _car_lamps(pool: _CarPool, xf: Transform3D, role: int, light: float, glows: bool = true) -> void:
	if pool.lamps.is_empty():
		return
	# A glow's basis turns with the car, its -Z the way the lamp shines: the
	# ride camera does not see a lamp's glow from behind it (headlight.gdshader).
	var facing: Basis = xf.basis.orthonormalized()
	if role & ROLE_HEAD:
		var head: PackedVector3Array = pool.lamps.get("head", PackedVector3Array())
		for p: Vector3 in head if glows else PackedVector3Array():
			_lamp_xfs.append(Transform3D(facing * HEAD_GLOW, xf * p))
			_lamp_cols.append(Color(HEAD_LIGHT.r * light, HEAD_LIGHT.g * light, HEAD_LIGHT.b * light, 0.0))
		if head.size() == 2:
			var nose: Vector3 = (head[0] + head[1]) * 0.5
			var at: Vector3 = nose + Vector3(0.0, 0.0, -CONE_LONG)
			var b: Basis = Basis(xf.basis.x.normalized() * CONE_WIDE, -xf.basis.z.normalized() * CONE_LONG, xf.basis.y.normalized())
			_lamp_xfs.append(Transform3D(b, xf * at))
			_lamp_cols.append(Color(CONE_LIGHT.r * light, CONE_LIGHT.g * light, CONE_LIGHT.b * light, 1.0))
	if role & ROLE_TAIL:
		for p: Vector3 in (pool.lamps.get("tail", PackedVector3Array()) as PackedVector3Array):
			_lamp_xfs.append(Transform3D(facing.rotated(facing.y, PI) * TAIL_GLOW, xf * p))
			_lamp_cols.append(Color(TAIL_LIGHT.r * light, TAIL_LIGHT.g * light, TAIL_LIGHT.b * light, 0.0))


## Writes this frame's lamp glows to their MultiMesh (made when first needed).
func _show_lamps() -> void:
	if _lamps == null:
		if _lamp_xfs.is_empty():
			return
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = quad
		mm.custom_aabb = AABB(Vector3(-32.0, -32.0, -32.0),
				Vector3(float(park.world.width) * World.TILE + 64.0, 320.0, float(park.world.height) * World.TILE + 64.0))
		_lamps = MultiMeshInstance3D.new()
		_lamps.name = "TrainLamps"
		_lamps.multimesh = mm
		_lamps.material_override = ModelStyle.shared("headlight")
		_lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_lamps)
	var mm2: MultiMesh = _lamps.multimesh
	if mm2.instance_count < _lamp_xfs.size():
		mm2.instance_count = maxi(16, nearest_po2(_lamp_xfs.size()))
	for i: int in _lamp_xfs.size():
		mm2.set_instance_transform(i, _lamp_xfs[i])
		mm2.set_instance_custom_data(i, _lamp_cols[i])
	mm2.visible_instance_count = _lamp_xfs.size()


## Writes each pool's shown cars to its MultiMesh, packed at the front, and
## draws only those.
func _flush_pools() -> void:
	for pool: _CarPool in _pools.values():
		var mm: MultiMesh = pool.mmi.multimesh
		if pool.written.size() != mm.instance_count:
			# Growing clears the MultiMesh: write every code again.
			pool.written.resize(mm.instance_count)
			pool.written.fill(-1.0)
			pool.written_light.resize(mm.instance_count)
			pool.written_light.fill(-1.0)
			pool.written_role.resize(mm.instance_count)
			pool.written_role.fill(-1.0)
		var n: int = 0
		for k: int in pool.xfs.size():
			var xf: Transform3D = pool.xfs[k]
			if xf.basis.x == Vector3.ZERO:
				continue
			mm.set_instance_transform(n, xf)
			if pool.written[n] != pool.codes[k] or pool.written_light[n] != pool.lights[k] or pool.written_role[n] != pool.roles[k]:
				pool.written[n] = pool.codes[k]
				pool.written_light[n] = pool.lights[k]
				pool.written_role[n] = pool.roles[k]
				mm.set_instance_custom_data(n, Color(pool.lights[k], pool.roles[k], 0.0, pool.codes[k]))
			n += 1
		mm.visible_instance_count = n


## Gives a ride's car and engine slots back.
func _free_cars(v: _TrackRideView) -> void:
	for car: Array in v.cars + v.engines:
		_place(car, HIDDEN)
		(car[0] as _CarPool).free.append(int(car[1]))
	v.cars.clear()
	v.engines.clear()


## A train's engine at TrackRide.engine_transform, and its steam: a few puffs
## that leave the stack, swell and drift back over the train as it goes.
## Standing still it puffs slowly straight up.
func _engine(v: _TrackRideView, ride: Ride, t: int, fraction: float, now: float) -> void:
	var track: TrackRide = ride.track
	var xf: Transform3D = car_frame(track.engine_transform(t, fraction), "steam_train")
	if xf.origin == Vector3.ZERO:
		_place(v.engines[t], HIDDEN)
		return
	if ride.state == Ride.State.CRASHED and t < track.trains.size() and track.trains[t].frozen:
		xf = derailed(xf, -1)
	var body: Transform3D = boosted(xf, "steam_train", _boost) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -RideCars.ENGINE_MID))
	_place(v.engines[t], body, v.paint_code, maxf(v.light_now, 0.0), ROLE_HEAD)
	if _level == TrackFar.FAR or ride.state == Ride.State.CRASHED:
		return
	var speed: float = absf(track.speed(t)) if t < track.trains.size() else 0.0
	var rate: float = (0.5 + minf(speed, 6.0) * 0.12) * (0.4 + 0.6 * ModelStyle.motion())
	var stack: Vector3 = xf * STACK
	var back: Vector3 = xf.basis.z.normalized()
	for k: int in PUFFS:
		var p: float = fposmod(now * rate + float(k) / float(PUFFS) + float(t) * 0.37, 1.0)
		var at: Vector3 = stack + Vector3(0.0, p * 1.8, 0.0) + back * (p * minf(speed, 6.0) * 0.5)
		var s: float = (0.22 + p * 0.5) * (1.0 - p * p * p)
		_steam_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), at))


## Writes this frame's puffs to the steam MultiMesh.
func _show_steam() -> void:
	if _steam == null:
		if _steam_xfs.is_empty():
			return
		var kit: MeshKit = MeshKit.new()
		kit.sphere(Vector3.ZERO, 1.0, ModelStyle.matte(Color(0.96, 0.97, 1.0)), 8, 5)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kit.build()
		_steam = MultiMeshInstance3D.new()
		_steam.name = "Steam"
		_steam.multimesh = mm
		_steam.material_override = style.material()
		_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_steam)
	var mm2: MultiMesh = _steam.multimesh
	if mm2.instance_count < _steam_xfs.size():
		mm2.instance_count = maxi(16, nearest_po2(_steam_xfs.size()))
	for i: int in _steam_xfs.size():
		mm2.set_instance_transform(i, _steam_xfs[i])
	mm2.visible_instance_count = _steam_xfs.size()


## The big wheels at both ends of a line ride (the chairlift), where the
## chairs go round to the other cable.
func _line_wheels(kit: MeshKit, track: TrackRide, look: Dictionary) -> void:
	var col: Color = ModelStyle.gloss(look["support"] as Color)
	var lift: float = float(look.get("lift", LIFT))
	var last: TrackSegment = track.segments[track.segments.size() - 1]
	var ends: Array[Transform3D] = [track.segments[0].frame_at(0.0), last.frame_at(last.length)]
	for k: int in 2:
		var f: Transform3D = ends[k].orthonormalized()
		var s: int = 0 if k == 0 else track.station_count() - 1
		RideTracks.cable_wheel(kit, f.origin + f.basis.y * lift, col, float(track.station_ground(s)))


## A race ride's start grid: a white box on the track for each kart, where
## it waits for the start (TrackRide.grid_point), front line first.
func _grid_marks(v: _TrackRideView, track: TrackRide) -> void:
	if not track.race or not track.is_circuit_complete() or track.trains.is_empty():
		if v.grid != null:
			v.grid.mesh = null
		return
	if v.grid == null:
		v.grid = MeshInstance3D.new()
		v.grid.material_override = style.material()
		v.grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.node.add_child(v.grid)
	var kit: MeshKit = MeshKit.new()
	var white: Color = ModelStyle.matte(Palette.color("white"))
	var lift: float = float(v.look.get("lift", LIFT)) + 0.02
	var gap: float = track.train_length() + track.spacing
	for k: int in track.trains.size():
		var front: float = track.grid_point() - float(k) * gap
		var f: Transform3D = track.frame_at_distance(front + 0.3).orthonormalized()
		var b: Transform3D = track.frame_at_distance(front - CAR_LENGTH * 0.8).orthonormalized()
		f.origin += f.basis.y * lift
		b.origin += b.basis.y * lift
		# The front line and the two sides of the box.
		kit.box(f, Vector3(0.75, 0.01, 0.08), white, 0.0)
		for s: float in [-1.0, 1.0]:
			var a: Vector3 = f.origin + f.basis.x * s * 0.72
			var e: Vector3 = b.origin + b.basis.x * s * 0.72
			var mid: Transform3D = Transform3D(f.basis, (a + e) * 0.5)
			kit.box(mid, Vector3(0.05, 0.01, a.distance_to(e) * 0.5), white, 0.0)
	v.grid.mesh = kit.build()


## Each kart's place in the race it last finished, as a number over it: gold
## for the winner. Not far out.
func _places(v: _TrackRideView, track: TrackRide) -> void:
	if not track.race:
		return
	var n: int = track.trains.size()
	while v.places.size() < n:
		var l: Label3D = Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.pixel_size = 0.02
		l.font_size = 64
		l.outline_size = 16
		l.outline_modulate = UiTheme.INK
		l.no_depth_test = false
		l.visible = false
		v.node.add_child(l)
		v.places.append(l)
	for k: int in v.places.size():
		var l: Label3D = v.places[k]
		var place: int = track.place(k) if k < n else 0
		var car: Array = v.cars[k * maxi(1, track.cars)] if k * maxi(1, track.cars) < v.cars.size() else []
		var xf: Transform3D = (car[0] as _CarPool).xfs[int(car[1])] if not car.is_empty() else HIDDEN
		l.visible = place > 0 and _level < TrackFar.FAR and xf.basis != Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		if not l.visible:
			continue
		l.text = str(place)
		l.modulate = UiTheme.MUSTARD if place == 1 else UiTheme.CREAM
		l.position = xf.origin + Vector3(0.0, 2.4, 0.0)


## A crashed car, cartoon style: tipped on its side a little, turned a
## little off the rail and sat down, each car its own way. Pure.
static func derailed(xf: Transform3D, car: int) -> Transform3D:
	var side: float = 1.0 if car % 2 == 0 else -1.0
	var roll: float = side * (0.32 + 0.08 * float(car % 3))
	var yaw: float = -side * (0.14 + 0.05 * float(car % 2))
	return xf * Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), roll), Vector3(side * 0.25, -0.12, 0.0))


## A crashed ride: soft puffs of smoke rise from the stopped train for a while
## and a few traffic cones stand around it, until the ride is cleared.
## Nothing scary: light grey puffs and orange cones.
func _crash_marks(v: _TrackRideView, ride: Ride, t: float) -> void:
	var crashed: bool = ride.state == Ride.State.CRASHED
	if not crashed:
		if v.crash != null:
			v.crash.queue_free()
			v.crash = null
		return
	var track: TrackRide = ride.track
	var at: Vector3 = Vector3.INF
	for k: int in track.trains.size():
		if track.trains[k].frozen:
			at = track.car_transform(k, track.cars / 2, 0.0).origin
			break
	if at == Vector3.INF:
		if ride.crash_tile.x < 0:
			return
		var c: Vector2 = (Vector2(ride.crash_tile) + Vector2(0.5, 0.5)) * World.TILE
		at = Vector3(c.x, park.world.ground_at(c.x, c.y) + 1.0, c.y)
	if v.crash == null:
		v.crash = _make_crash(at)
		v.node.add_child(v.crash)
		v.crash_since = t
	var age: float = maxf(t - v.crash_since, 0.0)
	var strength: float = clampf(1.0 - (age - SMOKE_S) / SMOKE_FADE_S, 0.0, 1.0)
	var motion: float = ModelStyle.motion()
	var puffs: Node3D = v.crash.get_child(0) as Node3D
	puffs.visible = strength > 0.0
	if not puffs.visible:
		return
	for k: int in puffs.get_child_count():
		var puff: Node3D = puffs.get_child(k) as Node3D
		var p: float = fposmod(t * (0.12 + 0.1 * motion) + float(k) / float(puffs.get_child_count()), 1.0)
		puff.position = Vector3(sin(float(k) * 2.3 + p * 2.0) * (0.6 + p), p * 6.0, cos(float(k) * 1.9) * 0.7)
		var s: float = (0.5 + p * 1.6) * (1.0 - p * p) * strength
		puff.scale = Vector3(s, s, s)


func _make_crash(at: Vector3) -> Node3D:
	if _puff_mesh == null:
		var kit: MeshKit = MeshKit.new()
		kit.sphere(Vector3.ZERO, 0.9, ModelStyle.matte(Palette.color("concrete")), 8, 5)
		_puff_mesh = kit.build()
		var cone: MeshKit = MeshKit.new()
		cone.block(Vector3(-0.28, 0.0, -0.28), Vector3(0.28, 0.06, 0.28), ModelStyle.matte(Palette.color("orange")))
		cone.cylinder(Vector3(0, 0.06, 0), Vector3(0, 0.36, 0), 0.2, 0.12, 8, ModelStyle.gloss(Palette.color("orange")))
		cone.cylinder(Vector3(0, 0.36, 0), Vector3(0, 0.48, 0), 0.12, 0.08, 8, ModelStyle.gloss(Palette.color("white")))
		cone.cylinder(Vector3(0, 0.48, 0), Vector3(0, 0.72, 0), 0.08, 0.02, 8, ModelStyle.gloss(Palette.color("orange")))
		_cone_mesh = cone.build()
	var root: Node3D = Node3D.new()
	root.name = "Crash"
	var puffs: Node3D = Node3D.new()
	puffs.position = at + Vector3(0.0, 0.8, 0.0)
	root.add_child(puffs)
	for k: int in 7:
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.mesh = _puff_mesh
		puff.material_override = style.material()
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puffs.add_child(puff)
	# Cones on the ground in a ring under the train.
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0 + 0.3
		var p: Vector3 = at + Vector3(cos(a), 0.0, sin(a)) * 3.2
		p.y = park.world.ground_at(p.x, p.z) if park != null else 0.0
		var cone: MeshInstance3D = MeshInstance3D.new()
		cone.mesh = _cone_mesh
		cone.material_override = style.material()
		cone.position = p
		cone.rotation = Vector3(0.0, a, 0.0)
		cone.scale = Vector3.ONE * 1.5
		root.add_child(cone)
	return root


## Where a car is drawn, from the simulation rail frame of that car: lifted a
## little, so the track at ground level shows its ties, and for a hanging
## train look, hung below the rail. The ride camera uses it too.
static func car_frame(rail_xf: Transform3D, train_look: String) -> Transform3D:
	var xf: Transform3D = rail_xf.orthonormalized()
	xf.origin += xf.basis.y * Looks.train_lift(train_look)
	if train_look == "chair":
		# A chair hangs plumb from its grip on the cable, on slopes too.
		var fwd: Vector3 = Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z)
		if fwd.length_squared() > 0.0001:
			xf.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
		return Transform3D(xf.basis, xf.origin - Vector3.UP * TrainCars.HANG)
	if Looks.HANGING.has(train_look):
		xf.origin -= xf.basis.y * TrainCars.HANG
	return xf


## Extra motion some cars have on top of the track: spinning cars turn, and
## swinging cars swing out in turns. Both come only from where the train is
## and how fast it goes, so they repeat exactly. The ride camera uses it too,
## so the eye stays in the seat that is drawn.
static func car_motion(xf: Transform3D, track: TrackRide, train_look: String, t: int, c: int, fraction: float) -> Transform3D:
	if t >= track.trains.size():
		return xf
	# Between ticks the front moves on, the way TrackRide.car_transform does.
	var train: TrackTrain = track.trains[t]
	var front: float = train.front
	if not train.frozen and train.phase != TrackTrain.Phase.STATION:
		front += train.speed * TrackRide.TICK * clampf(fraction, 0.0, 1.0)
	if train_look == "spinning":
		# About one turn every 14 m and a slow sway on top, both a whole
		# number of times a lap, so nothing snaps where the lap starts over.
		var lap: float = maxf(1.0, track.length())
		var a: float = front / lap * TAU
		var spin: float = a * maxf(1.0, roundf(lap * 0.45 / TAU)) + sin(a * maxf(1.0, roundf(lap * 0.11 / TAU)) + float(t)) * 1.6 + float(t) * 2.1 + float(c) * 1.3
		return xf * Transform3D(Basis(Vector3.UP, spin), Vector3.ZERO)
	if train_look == "raft":
		return xf * Transform3D(Basis(Vector3.UP, raft_turn(track, t, front, false)), Vector3.ZERO)
	if train_look == "suspended":
		var d: float = front - (float(c) + 0.5) * CAR_LENGTH
		var speed: float = track.speed(t)
		# The swing the turn asks for, worked out over SWING_STEPS stretches
		# of track round the car and averaged: the car swings out over that
		# length where a curve starts, and from side to side in an S bend,
		# never in one frame.
		var step: float = SWING_SPAN / float(SWING_STEPS)
		var back: Vector3 = Vector3.ZERO
		var roll: float = 0.0
		var count: int = 0
		for k: int in SWING_STEPS + 1:
			var ahead: Vector3 = -track.frame_at_distance(d + (float(k) - float(SWING_STEPS) * 0.5) * step).basis.z
			ahead.y = 0.0
			if k > 0 and back.length_squared() > 0.01 and ahead.length_squared() > 0.01:
				var turn: float = atan2(back.cross(ahead).y, back.dot(ahead)) / step
				roll += clampf(atan(speed * speed * turn / 9.81), -1.0, 1.0)
				count += 1
			back = ahead
		if count == 0:
			return xf
		roll /= float(count)
		var pivot: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, SWING_PIVOT, 0.0))
		return xf * pivot * Transform3D(Basis(Vector3.BACK, -roll), Vector3.ZERO) * pivot.affine_inverse()
	return xf


## How far a raft has turned at a front distance. Rafts turn slowly as the
## water carries them, a whole number of times a lap, with a sway on top.
## gentle gives only a small part of the sway, for the ride camera, so the
## rider faces down the river and does not get sick.
static func raft_turn(track: TrackRide, t: int, front: float, gentle: bool) -> float:
	var lap: float = maxf(1.0, track.length())
	var a: float = front / lap * TAU
	var sway: float = sin(a * maxf(1.0, roundf(lap * 0.05 / TAU)) + float(t))
	if gentle:
		return sway * 0.3
	return a * maxf(1.0, roundf(lap * 0.12 / TAU)) + sway * 0.9 + float(t) * 1.7


## A train's front between ticks, the way TrackRide.car_transform moves it.
static func front_at(track: TrackRide, t: int, fraction: float) -> float:
	if t >= track.trains.size():
		return 0.0
	var train: TrackTrain = track.trains[t]
	var front: float = train.front
	if not train.frozen and train.phase != TrackTrain.Phase.STATION:
		front += train.speed * TrackRide.TICK * clampf(fraction, 0.0, 1.0)
	return front


## The camera rig's dp per tile, or a large number when the camera is not the
## fixed overview (the ride camera).
func _zoom_dp() -> float:
	var pv: Node = get_parent()
	if pv == null or not pv.has_method("camera"):
		return 1000.0
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and cam.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return 1000.0
	var rig: Variant = pv.call("camera")
	return (rig as CameraRig).zoom_dp if rig is CameraRig else 1000.0


## Size factor for little vehicles at a zoom. Pure.
static func _boost_for(zoom_dp: float) -> float:
	var t: float = clampf((BOOST_FROM - zoom_dp) / (BOOST_FROM - FAR_ZOOM), 0.0, 1.0)
	return lerpf(1.0, BOOST_MAX, t)


## A car drawn wider and taller by boost around its own origin, which sits
## on the track line, so it keeps its place and its length. Pure.
static func boosted(xf: Transform3D, train_look: String, boost: float) -> Transform3D:
	if boost <= 1.0 or not BOOSTED.has(train_look):
		return xf
	# Karts are the smallest, so they grow the most, a little longer too.
	if train_look == "kart":
		var k: float = 1.0 + (boost - 1.0) * 1.9
		return Transform3D(xf.basis * Basis.from_scale(Vector3(k, k, 1.0 + (k - 1.0) * 0.3)), xf.origin)
	return Transform3D(xf.basis * Basis.from_scale(Vector3(boost, boost, 1.0)), xf.origin)


## How far out the main camera is: 0 near (or riding), 1 middle, 2 far.
func _zoom_level() -> int:
	var pv: Node = get_parent()
	if pv == null or not pv.has_method("camera"):
		return 0
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and cam.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return 0
	var rig: Variant = pv.call("camera")
	if not zoom_levels or not rig is CameraRig:
		return 0
	var zoom: float = (rig as CameraRig).zoom_dp
	if zoom < FAR_ZOOM:
		return TrackFar.FAR
	if zoom < MID_ZOOM:
		return TrackFar.MID
	return 0


## Where drops end in water: the track there turns from steeply down to
## nearly level. Only for looks that float.
static func _splash_points(track: TrackRide, look: Dictionary) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	if not Looks.WATER_TRAINS.has(str(look.get("train", ""))):
		return out
	var lap: float = track.length()
	var steep: bool = false
	var d: float = 0.0
	while d < lap and out.size() < SPLASH_MAX:
		var fwd_y: float = -track.frame_at_distance(d).basis.z.normalized().y
		if fwd_y < -0.3:
			steep = true
		elif steep and fwd_y > -0.1:
			out.append(d)
			steep = false
		d += 1.0
	# And the middle of every splash pool piece.
	var at: float = 0.0
	for seg: TrackSegment in track.segments:
		var piece: TrackPiece = TrackCatalog.piece(seg.piece)
		if piece != null and piece.family == "splash_pool" and out.size() < SPLASH_MAX:
			out.append(at + seg.length * 0.5)
		at += seg.length
	return out


## Splashes where boats hit the water at the foot of a drop: a crown of
## spray that rises and falls as the boat runs through.
func _splashes(v: _TrackRideView, track: TrackRide, fraction: float) -> void:
	if v.splash_at.is_empty() and v.splashes.is_empty():
		return
	while v.splashes.size() < v.splash_at.size():
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _splash()
		mi.material_override = style.material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.node.add_child(mi)
		v.splashes.append(mi)
	var lap: float = maxf(1.0, track.length())
	var run: float = SPLASH_RUN + track.train_length()
	for i: int in v.splashes.size():
		var mi: MeshInstance3D = v.splashes[i]
		if i >= v.splash_at.size():
			mi.visible = false
			continue
		var p: float = v.splash_at[i]
		var k: float = 0.0
		for t: int in track.trains.size():
			var tr: TrackTrain = track.trains[t]
			var front: float = tr.front
			if not tr.frozen and tr.phase != TrackTrain.Phase.STATION:
				front += tr.speed * TrackRide.TICK * clampf(fraction, 0.0, 1.0)
			var e: float = fposmod(front - p, lap)
			if e < run and tr.speed > 2.0:
				k = maxf(k, sin(PI * e / run))
		mi.visible = k > 0.03
		if not mi.visible:
			continue
		var f: Transform3D = car_frame(track.frame_at_distance(p), str(v.look["train"]))
		var fwd: Vector3 = -f.basis.z
		fwd.y = 0.0
		var b: Basis = Basis.looking_at(fwd.normalized(), Vector3.UP) if fwd.length_squared() > 0.01 else Basis.IDENTITY
		mi.transform = Transform3D(b.scaled(Vector3(0.6 + 0.6 * k, 0.15 + 1.1 * k, 0.6 + 0.6 * k)), f.origin)


## The splash mesh: a crown of spray, two side sheets, drops and foam.
func _splash() -> ArrayMesh:
	if _splash_mesh != null:
		return _splash_mesh
	var kit: MeshKit = MeshKit.new()
	var white: Color = ModelStyle.gloss(Color(0.97, 0.99, 1.0))
	var pale: Color = ModelStyle.gloss(Color(0.75, 0.9, 1.0))
	# A crown of fine drops: sixteen arcs out and up, five drops on each, the
	# biggest at the foot and the smallest at the top, plus loose ones. Each
	# drop is 30 triangles, the same cost as before for twice the drops.
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0 + 0.15 * float(i % 3)
		var d: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var reach: float = 1.2 + 0.5 * float(i % 3)
		for k: int in 5:
			var u: float = float(k + 1) / 5.0
			var up: float = 4.0 * u * (1.0 - 0.55 * u) * (0.9 + 0.25 * float(i % 4))
			var at: Vector3 = d * (0.7 + reach * u) + Vector3(0.0, 0.2 + up * 0.7, 0.0)
			var r: float = 0.11 - 0.012 * float(k) - 0.008 * float(i % 3)
			kit.sphere(at, maxf(r, 0.04), white if (i + k) % 2 == 0 else pale, 5, 3)
	for i: int in 22:
		var a: float = TAU * float(i) / 22.0 + 0.4
		var r: float = 0.6 + 1.7 * fposmod(float(i) * 0.37, 1.0)
		var at: Vector3 = Vector3(sin(a) * r, 0.5 + 1.8 * fposmod(float(i) * 0.61, 1.0), cos(a) * r)
		kit.sphere(at, 0.04 + 0.035 * fposmod(float(i) * 0.29, 1.0), white, 5, 3)
	kit.cylinder(Vector3(0.0, 0.02, 0.0), Vector3(0.0, 0.06, 0.0), 1.9, 1.7, 12, pale, true, false)
	_splash_mesh = kit.build(false)
	return _splash_mesh


## How far riders put their arms up: on drops, from the car's pitch.
static func _arms(xf: Transform3D) -> float:
	var fwd: Vector3 = -xf.basis.z
	return clampf((-fwd.y - 0.15) / 0.35, 0.0, 1.0)


## Seat s of a car in the default look, for callers that only know the seat
## count. Riders face forward (-Z), the way the rider mesh faces.
static func seat_xf(s: int, per_car: int) -> Transform3D:
	var list: Array[Transform3D] = TrainCars.seat_list("sleek", per_car)
	if s < 0 or s >= list.size():
		return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, 0.0))
	return list[s]
