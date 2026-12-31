# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Flat rides and stalls from the model registry, animated from the ride's
## phase and phase ticks, with riders in their seats and a broken sign with
## smoke. A missing model draws as a plain labeled box.
##
## Part animators (ModelResult.parts), with t in game seconds and e the run
## strength (0 at rest, eases to 1 while running):
##   spin:  turn about axis, speed radians per second, scaled by e
##   swing: turn about axis by amount radians * sin(TAU * (speed * t + phase)) * e,
##          speed in cycles per second, phase in cycles
##   bob:   move along axis by amount * sin(TAU * (speed * t + phase)) * e
##   lift:  move along axis by amount * e
##   slide: as bob
## A part's mesh is in its own frame; pivot places that frame in the parent
## part (or the model, for parent -1). Seats are in their part's frame and
## the rider looks along the seat's -Z (src/models/rides/content_util.gd).

const ModelCache = preload("res://src/render/model_cache.gd")
const SceneryView = preload("res://src/render/scenery_view.gd")
const GateMesh = preload("res://src/render/gate_mesh.gd")
const TrainLooks = preload("res://src/models/trains/registry.gd")
const StationStyles = preload("res://src/models/trains/station_styles.gd")
## A coaster's name sign over its entrance (FEATURES F6): board size and
## where it stands in the gate's frame, above the arch and its ornament.
const SIGN_W: float = 3.3
const SIGN_H: float = 1.1
const SIGN_Y: float = 4.8
const SIGN_POST_Y: float = 3.37
const SIGN_POST_X: float = 1.45
## Mazes and other models whose layout comes from a seed: each ride gets one
## of this many layouts, by its id.
const SEEDED_MODELS: Array[String] = ["hedge_maze"]
const SEED_LAYOUTS: int = 16
const CrowdView = preload("res://src/render/crowd_view.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const MeshFar = preload("res://src/render/mesh_far.gd")
## Corner merge size of the far out copies (mesh_far.gd tiny), meters.
const FAR_CELL: float = 0.3
## Near and middle zoom a ride casts its shadow from a rough copy of its
## meshes (corners within this many meters merged): the sun's shadow map
## is coarser than that, so the shadow looks the same and costs far fewer
## triangles. shadow_proxies false casts from the full meshes (for the
## bench).
const SHADOW_CELL: float = 0.2
static var shadow_proxies: bool = true
## Shadow folds: a moving part with no moving part below it whose own motion
## moves it at most FOLD_REACH[k] meters casts its shadow from where it rests,
## inside the shadow of what carries it (the part above, or the base), so a
## ride is a few shadow draws instead of one per horse or steam puff. Fold k
## is used while FOLD_REACH[k] is at most FOLD_PX pixels on screen; at closer
## zoom, and in the ride camera, every part casts from where it is (fold 0).
const FOLD_REACH: PackedFloat32Array = [0.0, 0.15, 0.35]
const FOLD_PX: float = 8.0
## Turning parts are looked at from this many sides round their axis, in
## bands this tall along it, to see how round they are (_spin_wobble()).
const WOBBLE_SLICES: int = 24
const WOBBLE_BAND: float = 0.5
const WOBBLE_MAX_CORNERS: int = 6000
## The fold drawn now (an index into FOLD_REACH).
var _fold: int = 0
## False keeps fold 0 at every zoom (for the bench).
static var fold_shadows: bool = true

const RAMP: float = 0.15
const ANIM_NONE: int = 0
const ANIM_SPIN: int = 1
const ANIM_SWING: int = 2
const ANIM_MOVE: int = 3
const ANIM_LIFT: int = 4
const ANIM_DROP: int = 5
const ANIM_LAUNCH: int = 6
const ANIM_TILT: int = 7
const ANIM_LOOP: int = 8
const ANIM_RELEASE: int = 9
const ANIM_OPEN: int = 10
const ANIM_BURST: int = 11
## Seconds an idling ride takes to ease to rest when it closes, or back up
## when it opens.
const IDLE_EASE_S: float = 1.5
## "tilt": the share of the run it takes to rise when the part gives no
## "speed", and where in the run it starts and is back down (before "phase").
const TILT_RISE: float = 0.25
const TILT_FROM: float = 0.04
const TILT_TO: float = 0.86
## "loop": the shares of the run where the swing has grown to the top, where
## the full turns end, and where it has calmed down to rest.
const LOOP_OVER_AT: float = 0.3
const LOOP_TURNS_END: float = 0.7
const LOOP_REST_AT: float = 0.95
## Drop and launch towers keep time with their sounds (audio_director.gd
## TOWER_HOLD_AT, TOWER_DROP_AT): the motor runs until TOWER_TOP_AT of the
## run, it is quiet until TOWER_DROP_AT, and the drop starts with the shot.
## seat_view_blocked() also looks along lines this far to either side.
const FACE_LINES_X: float = 0.12
## seat_head_ahead(): a rider's head this near the line of sight is in it
## (the same as RideCamera.NEAR_SIGHT_M, not named here as that file reads
## this one).
const HEAD_R: float = 0.5
const TOWER_TOP_AT: float = 0.5
const TOWER_DROP_AT: float = 0.6
## Drop: share of the height fallen freely, the rest is braking.
const DROP_FREE: float = 0.7
## Launch: seconds to the top, then a spring that settles at SPRING_REST of
## the height (period and fade in seconds). The drop falls freely to
## BOUNCE_AT of the height and bounces there on a stiffer spring.
const LAUNCH_S: float = 3.0
const SPRING_REST: float = 0.75
const SPRING_PERIOD_S: float = 3.0
const SPRING_FADE_S: float = 2.5
const BOUNCE_AT: float = 0.3
const BOUNCE_PERIOD_S: float = 2.0
const BOUNCE_FADE_S: float = 1.5
const STALL_SIZE: Vector3 = Vector3(3.4, 3.2, 3.4)
## Stall models that look a little different from tile to tile (model params
## "variant", 0 to 7). Only these get it, so the model cache keeps one mesh
## per variant for them and one mesh for every other stall.
const STALL_VARIANT_MODELS: Array[String] = ["restroom"]

var park: Park
var style: ModelStyle
var models: ModelCache
## Light points of every ride and stall, for the night glow.
var lamp_points: PackedVector3Array = PackedVector3Array()
## The frame time in seconds, set by the park view before update_view().
var frame_dt: float = 0.0
## The ride each of lamp_points belongs to, or 0 for a stall's (the park
## view puts out the lamps of a closed ride, ParkView._ride_lights()).
var lamp_ride: PackedInt32Array = PackedInt32Array()
## Where a stall's counter glow sits, in stall space (front is +z).
const STALL_COUNTER_GLOW: Vector3 = Vector3(0.0, 1.3, 1.3)
var _rides: Dictionary[int, _ModelView] = {}
## seat_view_blocked(): its answers per model and reach (the ModelResult's
## instance id and the reach in centimeters), one byte a seat: 0 not asked
## yet, 1 clear, 2 blocked; and the triangles of the meshes of the last model
## asked about.
var _seat_block: Dictionary[String, PackedByteArray] = {}
var _faces_of: int = 0
var _faces: Dictionary[int, PackedVector3Array] = {}
var _stalls: Dictionary[int, _ModelView] = {}
## ride id -> [key, Node3D] for its entrance and exit.
var _gates: Dictionary[int, Array] = {}
## Name signs of tracked rides: id -> [key, node].
var _signs: Dictionary[int, Array] = {}
var _gate_meshes: Array[ArrayMesh] = []
## Each gate mesh's shadow caster as [corners, normals] (rough, like the
## rides'): a ride's gates cast one shadow together.
var _gate_casters: Array[Array] = []
## Far out every entrance and every exit is one MultiMesh (two draws in all),
## rebuilt when a gate changes.
var _gate_far: Array[MultiMeshInstance3D] = []
## Which _gate_meshes entry each _gate_far item draws.
var _gate_far_ix: PackedInt32Array = PackedInt32Array()
var _gates_dirty: bool = true
## The world's shape_version when the stalls were last checked for cover.
var _cover_version: int = -1
## A stall's hero can reach this high (meters above its base), the tallest
## one is 9.5. Something built over the stall below that hides the hero.
const HERO_REACH: int = 10
var _smoke_mesh: ArrayMesh
var _last_time: float = -1.0
var _lamps_dirty: bool = true
## What the camera sees this frame. Rides and stalls off screen are not
## animated and give no riders, which saves the most in a busy park.
var _planes: Array[Plane] = []
## 0 near, 1 middle, 2 far out (set_level()). Everything of a model that
## never moves is merged into one mesh (one draw). Far out that mesh and the
## moving parts are rough copies, the moving parts cast no shadow, and riders
## are not drawn.
var _level: int = 0
## The ride the ride camera sits on (ParkView sets it), or 0. It moves every
## frame, seen or not.
var ridden_id: int = 0
## Frames drawn, for taking turns (far out) and the riders' looks.
var _frame_no: int = 0
## A rider's look (sick, hat) is read again at least this often, in frames.
const RIDER_LOOK_FRAMES: int = 12
## Model -> [[base mesh, part meshes (null for parts merged into the base)]
## near, the same far out]. Kept for the session like the models themselves
## (ModelCache), so a park opened again does not merge them again; never
## changed once made, beyond filling in the far pair.
static var _merged: Dictionary[ModelResult, Array] = {}
## Most merged models kept beyond those the park shows (each holds its near,
## far and shadow meshes, a few megabytes for a big ride).
const MERGED_MAX: int = 64
## Far out every stall (moving bits at rest) is in one mesh: a draw and a
## shadow draw for all of them. Rebuilt when a stall comes or goes.
var _far_static: MeshInstance3D
var _far_static_dirty: bool = true
## A gate this far over the ground stands on legs.
const GATE_RAISED: float = 0.7
## A gate up to this far over the ground stands on a masonry plinth instead
## (_gate_plinth()); higher ones keep their legs.
const GATE_PLINTH: float = 2.05


## A model built on a worker thread while the park view sets up, with its
## near merged meshes. Reads only its own fields and the style.
class _ModelJob:
	extends RefCounted
	var key: String
	var model_id: String
	var params: Dictionary
	var style: ModelStyle
	var build: Callable
	var merge: Callable
	var result: ModelResult
	var merged: Array = []
	var task: int = -1

	func run() -> void:
		result = build.call(model_id, params, style) as ModelResult
		if result != null:
			merged = merge.call(result, false) as Array


## While a park opens behind the card (ParkView.settle_step()), no new ride
## or stall view is made past this time (Time.get_ticks_usec()), so the
## making spreads over frames. 0: no limit.
var make_until_usec: int = 0
## True when the last update left rides or stalls unmade for that limit.
var makes_left: bool = false
## Model ids a ride or stall waited for (_model_ready()), so it pops in.
var _waited: Dictionary[String, bool] = {}
## The ride drawn faint while the move tool has its ghost out, or 0
## (ParkView.set_ride_faint()). Its model and gates; far gate copies stay.
var faint_ride: int = 0
## Models still building for the park being opened (prepare()).
var _jobs: Array[_ModelJob] = []


## A merge on a worker thread (_merge()): the near meshes of a model just
## placed, or the far ones of every model in the park, so neither placing a
## ride nor zooming out stops the game for a fraction of a second.
class _MergeJob:
	extends RefCounted
	var model: ModelResult
	var level: int
	var merge: Callable
	## The model's meshes as triangle lists, read on the main thread.
	var input: Array = []
	var result: Array = []
	var task: int = -1

	func run() -> void:
		result = merge.call(model, input, level) as Array


## Merges under way, by "near" or "far" and model. At most MERGES_AT_ONCE
## run together, so the workers stay free for the other layers.
var _merge_jobs: Dictionary[String, Dictionary] = {"near": {}, "far": {}}
## Merges waiting their turn, near ones first: [model, far].
var _merge_queue: Array[Array] = []
const MERGES_AT_ONCE: int = 2


class _ModelView:
	var node: Node3D
	var model: ModelResult
	var parts: Array[Node3D] = []
	var angles: PackedFloat32Array = PackedFloat32Array()
	var key: int = 0
	var def: RefCounted
	## A stall drawn without its hero because something is built over it.
	var low: bool = false
	var sign: Node3D
	var label: Label3D
	var energy: float = -1.0
	## Seconds into the run and the run's length, for drop and launch parts.
	var run_s: float = 0.0
	var run_len_s: float = 0.0
	## The whole model at rest, parts included, in model space.
	var bounds: AABB = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	var pivots: Array[Transform3D] = []
	var axes: PackedVector3Array = PackedVector3Array()
	var kinds: PackedInt32Array = PackedInt32Array()
	var speeds: PackedFloat32Array = PackedFloat32Array()
	var amounts: PackedFloat32Array = PackedFloat32Array()
	var phases: PackedFloat32Array = PackedFloat32Array()
	## Each seat's part and transform, read once from model.seats.
	var seat_parts: PackedInt32Array = PackedInt32Array()
	var seat_xfs: Array[Transform3D] = []
	var base_mi: MeshInstance3D
	var part_mis: Array[MeshInstance3D] = []
	## Shadow casters (rough copies, shadows only), base first, then each
	## part; null where none is made.
	var shadow_mis: Array[MeshInstance3D] = []
	## The player's colors as drawn (ModelStyle.paint_code()), and as four
	## indices for the far mesh.
	var paint_code: float = 0.0
	var paint: PackedInt32Array = PackedInt32Array()
	## What the extras and colors were last worked out from (Ride.extras or
	## Stall.counters, and the paint), so an unchanged ride costs nothing.
	var extras_in: int = -1
	var paint_in: PackedInt32Array = PackedInt32Array()
	## The extras drawn (ModelResult.extras), as "name,name", and their nodes.
	var extras_key: String = ""
	var extra_nodes: Array[Node3D] = []
	var extra_mis: Array[MeshInstance3D] = []
	## The ride's own light now (0 to 1, _ride_light()), -1 before it is
	## set; and its foot and height as the shader takes them.
	var light_now: float = -1.0
	var light_a: float = 0.0
	## True when _animate() or _place_boats() moved a part this frame.
	var posed: bool = true
	## Each part's "idle" share (ModelResult.parts), empty when no part has
	## one; how far the idling is on now (eases over IDLE_EASE_S), and as
	## last drawn.
	var idles: PackedFloat32Array = PackedFloat32Array()
	var idle_level: float = 0.0
	var idle_drawn: float = 0.0
	## Game seconds owed to spinning parts by frames skipped far out.
	var owed_dt: float = 0.0
	## The riders as last drawn: who sat where, from where, their transforms
	## and their looks, and the frame the looks were made.
	var rider_ids: PackedInt32Array = PackedInt32Array()
	var rider_base: Transform3D = Transform3D()
	var rider_codes: PackedInt32Array = PackedInt32Array()
	var codes_frame: int = -1000
	## What goes to the crowd: the seated riders only, in seat order.
	var rider_xfs: Array[Transform3D] = []
	var rider_looks: PackedInt32Array = PackedInt32Array()


## Starts building every ride and stall model of a park on worker threads,
## each distinct one once, so they are ready by the first frame. ParkView
## calls it early in show_park() and finish_prepared() at its end.
func prepare(shown: Park, used_style: ModelStyle, cache: ModelCache) -> void:
	_drop_jobs()
	var wanted: Array = []
	for id: int in shown.rides.ids:
		var ride: Ride = shown.rides.ride(id)
		if ride != null and ride.track == null and ride.def != null:
			wanted.append([ride.def.model, ride_params(ride), ride_size(ride.def)])
	for id: int in shown.stalls.by_id:
		var stall: Stall = shown.stalls.by_id[id]
		if stall != null and stall.def != null:
			wanted.append([stall.def.model, stall_params(stall), STALL_SIZE])
	# The ride packs these models need start loading now, in the background,
	# so the model jobs below find them loaded or on the way.
	var ids: Array = []
	for w: Array in wanted:
		ids.append(w[0])
	RideModels.warm(ids)
	var keys: Dictionary[String, bool] = {}
	for w: Array in wanted:
		var key: String = cache.key_of(str(w[0]), w[1] as Dictionary, w[2] as Vector3)
		if keys.has(key):
			continue
		if cache.has_model(key):
			keys[key] = true
			_take_warm(cache.get_model(str(w[0]), w[1] as Dictionary, w[2] as Vector3), w[1] as Dictionary)
			continue
		if cache.is_building(str(w[0]), w[1] as Dictionary):
			# On its way from the opening (ModelWarm) or the ghost: the ride
			# shows when it is ready (_model_ready()).
			keys[key] = true
			continue
		keys[key] = true
		var job: _ModelJob = _ModelJob.new()
		job.key = key
		job.model_id = str(w[0])
		job.params = (w[1] as Dictionary).duplicate(true)
		job.style = used_style
		job.build = Callable(ModelCache, "build_off_thread")
		job.merge = _merge
		job.task = WorkerThreadPool.add_task(job.run, false, "Ride model")
		_jobs.append(job)


## A model built while the save was read (ModelWarm) brings its near merge,
## made on the worker: kept as finish_prepared() keeps a prepared one.
func _take_warm(model: ModelResult, params: Dictionary) -> void:
	if model == null or not model.has_meta("warm_merged"):
		return
	var merged: Array = model.get_meta("warm_merged")
	model.remove_meta("warm_merged")
	if not _merged.has(model):
		_keep_merged(model, [merged])
	_far_cell_of(model, params)
	_start_merge(model, 2)


## Waits for the models prepare() started and keeps them, with their merged
## meshes. A model no builder knows is left to get_model() (the box).
func finish_prepared(cache: ModelCache) -> void:
	var t: int = Time.get_ticks_usec()
	for job: _ModelJob in _jobs:
		ModelCache.wait_task(job.task)
		if job.result != null:
			cache.put(job.key, job.result)
			_keep_merged(job.result, [job.merged])
			_far_cell_of(job.result, job.params)
			_start_merge(job.result, 2)
	_jobs.clear()
	OpenProfile.lap("ride and stall models, waited for", t)


## Waits for every model job and throws the work away, so no task outlives
## the view.
func _drop_jobs() -> void:
	for job: _ModelJob in _jobs:
		ModelCache.wait_task(job.task)
	_jobs.clear()
	for kind: String in _merge_jobs:
		for m: ModelResult in _merge_jobs[kind]:
			var job: _MergeJob = _merge_jobs[kind][m]
			if job.task >= 0:
				ModelCache.wait_task(job.task)
		_merge_jobs[kind].clear()
	_merge_queue.clear()


func _exit_tree() -> void:
	_drop_jobs()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_drop_jobs()


## The size a placed ride's model is built for.
static func ride_size(def: RideDef) -> Vector3:
	var fp: Vector2i = def.footprint
	return Vector3(fp.x * World.TILE - 0.6, maxf(2.0, float(def.clearance) * 0.6), fp.y * World.TILE - 0.6)


func setup(shown: Park, used_style: ModelStyle, cache: ModelCache) -> void:
	park = shown
	style = used_style
	models = cache
	for child: Node in get_children():
		child.queue_free()
	_rides.clear()
	_stalls.clear()
	_gates.clear()
	# One entrance and one exit mesh per gate look (GateMesh.LOOKS), at
	# index look * 2 + 0 or 1. A look nobody uses has an empty MultiMesh,
	# which draws nothing.
	_gate_meshes = []
	_gate_casters = []
	for look: String in GateMesh.LOOKS.keys():
		for is_exit: bool in [false, true]:
			var kit: MeshKit = GateMesh.build(style, is_exit, look)
			_gate_meshes.append(kit.build())
			_gate_casters.append(_caster_lists(kit, MeshFar.cluster_lists(kit.verts, kit.norms, SHADOW_CELL)))
	for old: MultiMeshInstance3D in _gate_far:
		old.queue_free()
	_gate_far.clear()
	_gate_far_ix.clear()
	_gates_dirty = true
	_smoke_mesh = _make_smoke_mesh()
	_last_time = -1.0
	_lamps_dirty = true
	_far_static = MeshInstance3D.new()
	_far_static.name = "FarStatic"
	_far_static.material_override = style.material()
	_far_static.visible = false
	add_child(_far_static)
	_far_static_dirty = true


func update_view(fraction: float, rider_xfs: Array[Transform3D], rider_looks: PackedInt32Array) -> void:
	if park == null:
		return
	var tick: int = park.clock.tick
	var t: float = (float(tick) + fraction) / float(SimClock.TICKS_PER_SECOND)
	var dt: float = 0.0 if _last_time < 0.0 else clampf(t - _last_time, 0.0, 1.0)
	_last_time = t
	_planes = CameraRig.view_planes(self)
	_frame_no += 1
	makes_left = false
	var lap: int = Time.get_ticks_usec()
	_take_merges()
	lap = OpenProfile.lap("frame: rides, merges taken", lap)
	_sync_rides(tick, fraction, t, dt, rider_xfs, rider_looks)
	lap = OpenProfile.lap("frame: rides, posed", lap)
	_sync_stalls(t, dt)
	_sync_gates()
	_sync_signs()
	lap = OpenProfile.lap("frame: rides, stalls gates signs", lap)
	if _lamps_dirty:
		_far_static_dirty = true
		_collect_lamps()
		OpenProfile.lap("frame: rides, lamps collected", lap)
	if _level == 2 and _far_static_dirty:
		_build_far_static()
	if faint_ride != 0:
		ModelStyle.sync_faint()
		_fade_ride(faint_ride, true)


func _sync_rides(tick: int, fraction: float, t: float, dt: float, rider_xfs: Array[Transform3D], rider_looks: PackedInt32Array) -> void:
	var seen: Dictionary[int, bool] = {}
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		if ride == null or ride.track != null or ride.def == null:
			continue
		seen[id] = true
		var key: int = _place_key(ride.tile, ride.base_z, ride.rot)
		var v: _ModelView = _rides.get(id)
		if v == null or v.key != key or v.def != ride.def:
			# A model still building on a worker (started by the ghost when
			# the ride was picked) is not waited for: the ride shows when it
			# is ready.
			if not _model_ready(ride.def.model, ride_params(ride), ride_size(ride.def)):
				if v == null:
					continue
			elif v == null and _out_of_time():
				continue
			else:
				var late: bool = v == null and _waited.has(ride.def.model)
				if v != null:
					v.node.queue_free()
				var made: int = Time.get_ticks_usec()
				v = _make_ride(ride)
				OpenProfile.lap("frame: rides, a ride made", made)
				v.key = key
				v.def = ride.def
				_rides[id] = v
				_lamps_dirty = true
				if late:
					_pop_in(v.node)
		if ride.extras != v.extras_in:
			v.extras_in = ride.extras
			_extras(v, ride_extras(v.model, ride.extras))
			v.light_now = -1.0
		if ride.paint != v.paint_in:
			v.paint_in = ride.paint.duplicate()
			_paint(v, ride.paint)
		_sign(v, ride.state == Ride.State.BROKEN or ride.state == Ride.State.CRASHED, t)
		# On the frame time: it moves while paused too (look only).
		_ride_light(v, ride, clampf(frame_dt, 0.0, 0.25))
		# Out of view nothing moves; it catches up when seen (spins carry
		# their owed time, the rest follow game time).
		v.owed_dt = minf(v.owed_dt + dt, 1.0)
		# Boats roam past the dock's bounds, and the ride being ridden moves
		# the eye: those always move.
		var always: bool = ride.boats != null or id == ridden_id
		if not always and not _seen(v):
			continue
		# Far out, where rides are small and riders are not drawn, each ride
		# moves every other frame, half of them on each.
		if _level == 2 and not always and (_frame_no + id) % 2 == 1:
			v.posed = false
			continue
		v.posed = true
		if ride.boats != null:
			_place_boats(v, ride, fraction, t)
		else:
			_animate(v, ride, tick, fraction, t, v.owed_dt)
		v.owed_dt = 0.0
		if _level < 2:
			_riders(v, ride, rider_xfs, rider_looks)
	for id: int in _rides.keys():
		if not seen.has(id):
			_rides[id].node.queue_free()
			_rides.erase(id)
			_lamps_dirty = true


## False while the model is building on a worker thread (ModelCache.request(),
## started by the ghost), so placing a ride never waits for its build. A model
## nobody is building is built now, as before.
func _model_ready(model_id: String, params: Dictionary, size: Vector3) -> bool:
	if not models.is_building(model_id, params):
		if models.has_model(models.key_of(model_id, params, size)):
			_take_warm(models.get_model(model_id, params, size), params)
		return true
	var ready: ModelResult = models.request(model_id, params, size)
	if ready != null:
		_take_warm(ready, params)
		return true
	_waited[model_id] = true
	return false


## True when this frame's time for making ride and stall views is up
## (make_until_usec); notes that some are left.
func _out_of_time() -> bool:
	if make_until_usec <= 0 or Time.get_ticks_usec() < make_until_usec:
		return false
	makes_left = true
	return true


## A ride or stall that waited for its model grows into place.
func _pop_in(node: Node3D) -> void:
	if ModelStyle.motion() <= 0.0 or not is_inside_tree():
		return
	var full: Vector3 = node.scale
	node.scale = full * 0.8
	var tw: Tween = create_tween()
	tw.tween_property(node, "scale", full, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## True when a path, track, ride part or gate is built over this stall, above
## its own roof (4 m clearance) and low enough to meet its hero.
func _stall_covered(stall: Stall) -> bool:
	var base: int = stall.base_z
	for e: Dictionary in park.world.elements_at(stall.tile):
		var kind: int = int(e["kind"])
		if kind == World.EL_STALL or kind == World.EL_SCENERY:
			continue
		var from: int = int(e["from"])
		if from >= base + 4 and from < base + HERO_REACH:
			return true
	return false


## The model params of a stall: its def's, plus "variant" from its tile for
## the models in STALL_VARIANT_MODELS. A fixed hash of the tile, so a stall
## looks the same after a load. The def's own dictionary is returned as is
## for every other model.
static func stall_params(stall: Stall) -> Dictionary:
	if not STALL_VARIANT_MODELS.has(stall.def.model):
		return stall.def.model_params
	var params: Dictionary = stall.def.model_params.duplicate()
	params["variant"] = stall_variant(stall.tile)
	return params


## A whole number 0 to 7 from a tile, the same every time.
static func stall_variant(tile: Vector2i) -> int:
	return (((tile.x * 73856093) ^ (tile.y * 19349663)) >> 4) & 7


func _sync_stalls(t: float, dt: float) -> void:
	# Cover is looked at only when the world has changed.
	var changed: bool = park.world.shape_version != _cover_version
	_cover_version = park.world.shape_version
	var seen: Dictionary[int, bool] = {}
	for id: int in park.stalls.by_id:
		var stall: Stall = park.stalls.by_id[id]
		if stall == null or stall.def == null:
			continue
		seen[id] = true
		var key: int = _place_key(stall.tile, stall.base_z, stall.rot)
		var v: _ModelView = _stalls.get(id)
		var low: bool = _stall_covered(stall) if (v == null or changed) else v.low
		var params: Dictionary = stall_params(stall)
		if low:
			params = params.duplicate()
			params["low"] = true
		if (v == null or v.key != key or v.def != stall.def or v.low != low) and not _model_ready(stall.def.model, params, STALL_SIZE) and v == null:
			continue
		if v == null and _out_of_time():
			continue
		if v == null or v.key != key or v.def != stall.def or v.low != low:
			var late: bool = v == null and _waited.has(stall.def.model)
			if v != null:
				v.node.queue_free()
			v = _make_model(stall.def.model, params, STALL_SIZE, stall.def.name)
			if late:
				_pop_in(v.node)
			v.low = low
			v.key = key
			v.def = stall.def
			var c: Vector3 = Vector3(stall.tile.x * World.TILE + 2.0, float(stall.base_z), stall.tile.y * World.TILE + 2.0)
			v.node.transform = Transform3D(Basis(Vector3.UP, facing_yaw(stall.rot)), c)
			v.node.name = "Stall_%d" % id
			_stalls[id] = v
			# Now it is known to be a stall: far out its parts join the far mesh.
			_show_level(v)
			_lamps_dirty = true
		if stall.counters != v.extras_in:
			v.extras_in = stall.counters
			_extras(v, stall_extras(v.model, stall.counters))
		if stall.paint != v.paint_in:
			v.paint_in = stall.paint.duplicate()
			_paint(v, stall.paint)
		# Signs turn and steam rises all day. They follow game time, so they
		# stop while the game is paused.
		if _seen(v):
			_pose(v, 1.0, t, dt)
	for id: int in _stalls.keys():
		if not seen.has(id):
			_stalls[id].node.queue_free()
			_stalls.erase(id)
			_lamps_dirty = true


## Gives a ride or stall the player's colors: an instance value on each of
## its meshes, so the meshes are shared and nothing is built again.
func _paint(v: _ModelView, paint: PackedInt32Array) -> void:
	if not v.model.painted():
		return
	var code: float = ModelStyle.paint_code(paint)
	if code == v.paint_code:
		return
	v.paint_code = code
	v.paint = paint.duplicate()
	var mis: Array[MeshInstance3D] = v.part_mis.duplicate()
	mis.append_array(v.extra_mis)
	if v.base_mi != null:
		mis.append(v.base_mi)
	for mi: MeshInstance3D in mis:
		mi.set_instance_shader_parameter("paint_code", code)
		mi.set_instance_shader_parameter("paint_lum", v.model.paint_lum)
	# Far out the colors are baked into the far mesh (update_view() makes it
	# again at the end of the frame).
	_far_static_dirty = true


## The extras of a flat ride's model that its fitted extras call for
## (FEATURES F4, Ride.extras bits in the order of RideStore.EXTRA_IDS):
## lights "bulbs", effects every "show_<kind>", seats "padded", splash
## "jets". Only the ones the model has.
static func ride_extras(model: ModelResult, bits: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if bits == 0 or model.extras.is_empty():
		return out
	for name: String in model.extras:
		var i: int = -1
		if name == "bulbs":
			i = 0
		elif name.begins_with("show_"):
			i = 1
		elif name == "padded":
			i = 2
		elif name == "jets":
			i = 3
		if i >= 0 and bits & (1 << i) != 0:
			out.append(name)
	out.sort()
	return out


## A stall's extras: "hatch2" with a second counter (FEATURES F8).
static func stall_extras(model: ModelResult, counters: int) -> PackedStringArray:
	if counters >= 2 and model.extras.has("hatch2"):
		return PackedStringArray(["hatch2"])
	return PackedStringArray()


## Draws the extras named, built only when the set changes. An extra's mesh
## sits in model space; each of its parts hangs on the main model's part
## "parent" (-1 for the model itself) at "pivot" in that part's space, so it
## moves with that part. Extras' parts have no animators of their own. Far
## out they are left out. Paint reaches them like the rest.
func _extras(v: _ModelView, names: PackedStringArray) -> void:
	var key: String = ",".join(names)
	if key == v.extras_key:
		return
	v.extras_key = key
	for n: Node3D in v.extra_nodes:
		n.queue_free()
	v.extra_nodes.clear()
	v.extra_mis.clear()
	for name: String in names:
		var e: Dictionary = v.model.extras[name]
		if e.get("mesh") is ArrayMesh:
			var mi: MeshInstance3D = _extra_mi(e["mesh"] as ArrayMesh)
			mi.name = "Extra_" + name
			v.node.add_child(mi)
			v.extra_nodes.append(mi)
			v.extra_mis.append(mi)
		for part: Variant in e.get("parts", []):
			if not part is Dictionary or not (part as Dictionary).get("mesh") is ArrayMesh:
				continue
			var pd: Dictionary = part
			var holder: Node3D = Node3D.new()
			holder.name = "Extra_" + name
			holder.transform = pd.get("pivot", Transform3D.IDENTITY)
			var pmi: MeshInstance3D = _extra_mi(pd["mesh"] as ArrayMesh)
			holder.add_child(pmi)
			var parent: int = int(pd.get("parent", -1))
			if parent >= 0 and parent < v.parts.size():
				v.parts[parent].add_child(holder)
			else:
				v.node.add_child(holder)
			v.extra_nodes.append(holder)
			v.extra_mis.append(pmi)
	for n: Node3D in v.extra_nodes:
		n.visible = _level < 2
	# The new meshes take the paint already given (and the far mesh is made
	# again, in case it shows extras one day).
	if v.paint_code != 0.0:
		for mi: MeshInstance3D in v.extra_mis:
			mi.set_instance_shader_parameter("paint_code", v.paint_code)
			mi.set_instance_shader_parameter("paint_lum", v.model.paint_lum)
	_lamps_dirty = true


func _extra_mi(mesh: ArrayMesh) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = style.material()
	return mi


## The built model drawn for a ride or stall ("ride" or "stall"), or null.
## The warm light a running ride throws on itself by night, at full
## strength (linear).
const RIDE_LIGHT: Color = Color(0.62, 0.45, 0.28)


## A ride's own light by night (the shader's ride_light): full while it
## runs, a little less while open and loading, none while closed or broken,
## so a dark ride tells something. Eases over about a second. Set on the
## ride's own meshes only when it changes.
func _ride_light(v: _ModelView, ride: Ride, dt: float) -> void:
	var want: float = 0.0
	if ride.state == Ride.State.OPEN or ride.state == Ride.State.TESTING:
		want = 1.0 if ride.phase == Ride.Phase.RUNNING else 0.75
	var first: bool = v.light_now < 0.0
	var now: float = want if first else move_toward(v.light_now, want, dt * 1.2)
	if not first and now == v.light_now:
		return
	if first:
		var box: AABB = _world_aabb(v)
		# Kept at 0 m or over: a negative a means a car copy to the shader.
		var foot: float = clampf(floorf(box.position.y), 0.0, 63.0)
		var tall: float = clampf(ceilf(maxf(box.end.y - foot, float((ride.def as RideDef).clearance))), 2.0, 255.0)
		v.light_a = foot * 256.0 + tall
	v.light_now = now
	# Its bulbs are all on while it is open (0.75 and up) and go out with
	# its light as it closes: the fraction of a says how far (0.75 all out).
	var out: float = 0.75 * (1.0 - clampf(now / 0.75, 0.0, 1.0))
	var value: Vector4 = Vector4(RIDE_LIGHT.r * now, RIDE_LIGHT.g * now, RIDE_LIGHT.b * now, v.light_a + out)
	if v.base_mi != null:
		v.base_mi.set_instance_shader_parameter("ride_light", value)
	for mi: MeshInstance3D in v.part_mis:
		mi.set_instance_shader_parameter("ride_light", value)
	for mi: MeshInstance3D in v.extra_mis:
		mi.set_instance_shader_parameter("ride_light", value)


## Draws a ride faint, or 0 for none. The old one is drawn whole again.
func set_faint(ride_id: int) -> void:
	if ride_id == faint_ride:
		return
	if faint_ride != 0:
		_fade_ride(faint_ride, false)
	faint_ride = ride_id
	if ride_id != 0:
		ModelStyle.sync_faint()
		_fade_ride(ride_id, true)


func _fade_ride(id: int, on: bool) -> void:
	if _rides.has(id):
		fade_tree(_rides[id].node, on)
	if _gates.has(id):
		fade_tree(_gates[id][1] as Node3D, on)


## Puts a faint material (ModelStyle.faint(), or faint(true) for a coaster's
## track) on every drawn thing under n that wears the model material, or (on
## false) gives it back. The model material is the "plain" one too. Things
## with a material of their own (bulbs, water) keep it.
## (GeometryInstance3D.transparency does nothing on these shaders in the
## Mobile renderer: tried 2026-12-30.)
static func fade_tree(n: Node, on: bool, track: bool = false) -> void:
	if n == null:
		return
	var g: GeometryInstance3D = n as GeometryInstance3D
	if g != null:
		var faint: ShaderMaterial = ModelStyle.faint(track)
		if on and g.material_override == ModelStyle.shared("solid"):
			g.material_override = faint
		elif not on and g.material_override == faint:
			g.material_override = ModelStyle.shared("solid")
	for c: Node in n.get_children():
		fade_tree(c, on, track)


func model_of(kind: String, id: int) -> ModelResult:
	var v: _ModelView = (_rides if kind == "ride" else _stalls).get(id)
	return v.model if v != null else null


## The node of an extra drawn on a ride or stall ("ride" or "stall"), or
## null when it is not drawn. For tests and the tools.
func extra_of(kind: String, id: int, name: String) -> Node3D:
	var v: _ModelView = (_rides if kind == "ride" else _stalls).get(id)
	if v == null:
		return null
	for n: Node3D in v.extra_nodes:
		if n.name == "Extra_" + name or n.name.begins_with("Extra_" + name):
			return n
	return null


## The name sign over each tracked ride's entrance: made when the ride, its
## name, its entrance or its train color changes. Far out there are none.
func _sync_signs() -> void:
	var seen: Dictionary[int, bool] = {}
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		if ride == null or ride.track == null or ride.def == null or ride.entrance.x < 0:
			continue
		seen[id] = true
		var train: int = ride.paint[3] if ride.paint.size() > 3 else -1
		var key: Array = [ride.name, train, ride.def.id, ride.entrance, ride.entrance_dir, ride.base_z]
		var held: Array = _signs.get(id, [])
		if not held.is_empty() and held[0] == key:
			continue
		if not held.is_empty():
			(held[1] as Node3D).queue_free()
		_signs[id] = [key, _make_sign(ride, train)]
	for id: int in _signs.keys():
		if not seen.has(id):
			(_signs[id][1] as Node3D).queue_free()
			_signs.erase(id)


## A board in the train's color with the ride's name, on two posts that
## stand on the entrance arch's pillars.
func _make_sign(ride: Ride, train: int) -> Node3D:
	var color: Color = PaintPalette.color_of(train).srgb_to_linear() if train >= 0 else TrainLooks.resolve(ride.def)["train_color"] as Color
	var node: Node3D = Node3D.new()
	node.name = "Sign_%d" % ride.id
	var c: Vector3 = Vector3(ride.entrance.x * World.TILE + 2.0, float(ride.base_z), ride.entrance.y * World.TILE + 2.0)
	node.transform = Transform3D(Basis(Vector3.UP, facing_yaw(ride.entrance_dir)), c)
	var kit: MeshKit = MeshKit.new()
	var gold: Color = ModelStyle.metal(ModelStyle.hex_lin("#F2B134"))
	for sx: float in [-SIGN_POST_X, SIGN_POST_X]:
		kit.cylinder(Vector3(sx, SIGN_POST_Y, 0.2), Vector3(sx, SIGN_Y + 0.1, 0.2), 0.06, 0.06, 6, gold, false, false)
	var posts: MeshInstance3D = MeshInstance3D.new()
	posts.mesh = kit.build(false)
	posts.material_override = style.material()
	node.add_child(posts)
	var board: WordBoard = WordBoard.make(ride.name, SIGN_W, SIGN_H, color)
	board.position = Vector3(0.0, SIGN_Y, 0.2)
	node.add_child(board)
	node.visible = _level != 2
	add_child(node)
	return node


## The name sign of a ride, or null (for checks).
func sign_of(ride_id: int) -> WordBoard:
	var held: Array = _signs.get(ride_id, [])
	if held.is_empty():
		return null
	for c: Node in (held[1] as Node3D).get_children():
		if c is WordBoard:
			return c as WordBoard
	return null


## Yaw that turns a model's +Z front to face a direction (0 north to 3 west).
static func facing_yaw(dir: int) -> float:
	var d: Vector2i = World.DIRS[posmod(dir, 4)]
	return atan2(float(d.x), float(d.y))


## Center of a flat ride's footprint on the ground, in world space.
static func ride_center(ride: Ride) -> Vector3:
	var fp: Vector2i = ride.def.footprint if ride.def != null else Vector2i(1, 1)
	if posmod(ride.rot, 2) == 1:
		fp = Vector2i(fp.y, fp.x)
	return Vector3((ride.tile.x + fp.x * 0.5) * World.TILE, float(ride.base_z), (ride.tile.y + fp.y * 0.5) * World.TILE)


## A ride's model params: the definition's, with a seed from the ride's id
## for models whose layout comes from one (a hedge maze), so two mazes in a
## park differ.
static func ride_params(ride: Ride) -> Dictionary:
	return params_of(ride.def, ride.id)


## The model params of a ride of this def with this id (some models take a
## layout seeded by the id).
static func params_of(def: RideDef, ride_id: int) -> Dictionary:
	if not SEEDED_MODELS.has(def.model):
		return def.model_params
	var params: Dictionary = def.model_params.duplicate()
	params["seed"] = 1 + posmod(ride_id, SEED_LAYOUTS)
	return params


func _make_ride(ride: Ride) -> _ModelView:
	var v: _ModelView = _make_model(ride.def.model, ride_params(ride), ride_size(ride.def), ride.def.name)
	v.node.name = "Ride_%d" % ride.id
	v.node.transform = Transform3D(Basis(Vector3.UP, SceneryView.rot_yaw(ride.rot)), ride_center(ride))
	return v


func _make_model(model_id: String, params: Dictionary, size: Vector3, label: String) -> _ModelView:
	var t: int = Time.get_ticks_usec()
	var model: ModelResult = models.get_model(model_id, params, size)
	OpenProfile.lap("ride and stall models", t)
	_far_cell_of(model, params)
	# A model not merged yet (a ride just placed) is drawn from its raw parts
	# for the few frames the worker needs.
	if not _has_merged(model, 0) and model.parts.size() > 0:
		_start_merge(model, 0)
	return _view_of(model, model_id, size, label)


## Notes a model's "far_cell" (model params, meters, 0.1 to 2) for its far
## copy; FAR_CELL when it has none.
static func _far_cell_of(model: ModelResult, params: Dictionary) -> void:
	var v: Variant = params.get("far_cell")
	if (v is float or v is int) and not model.has_meta("far_cell"):
		model.set_meta("far_cell", clampf(float(v), 0.1, 2.0))


## A model drawn as built, every part its own mesh, while its merge runs.
## It looks the same; it only takes more draws.
func _show_raw(v: _ModelView) -> void:
	if v.base_mi != null:
		v.base_mi.mesh = v.model.mesh
		v.base_mi.visible = true
	for n: Node3D in v.extra_nodes:
		n.visible = true
	for i: int in v.part_mis.size():
		v.part_mis[i].mesh = v.model.parts[i].get("mesh") as ArrayMesh
		v.part_mis[i].visible = v.part_mis[i].mesh != null
		v.part_mis[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for proxy: MeshInstance3D in v.shadow_mis:
		if proxy != null:
			proxy.visible = false
	if v.base_mi != null:
		v.base_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## The drawn model, its moving parts and seats, from a built model.
func _view_of(model: ModelResult, model_id: String, size: Vector3, label: String) -> _ModelView:
	var v: _ModelView = _ModelView.new()
	v.node = Node3D.new()
	add_child(v.node)
	v.model = model
	var base: MeshInstance3D = MeshInstance3D.new()
	base.mesh = v.model.mesh
	base.material_override = style.material()
	v.node.add_child(base)
	v.base_mi = base
	for i: int in v.model.parts.size():
		var part: Dictionary = v.model.parts[i]
		var holder: Node3D = Node3D.new()
		holder.transform = part.get("pivot", Transform3D.IDENTITY)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = part.get("mesh") as ArrayMesh
		mi.material_override = style.material()
		holder.add_child(mi)
		v.parts.append(holder)
		v.part_mis.append(mi)
	for i: int in v.parts.size():
		var parent: int = int(v.model.parts[i].get("parent", -1))
		if parent >= 0 and parent < v.parts.size() and parent != i:
			v.parts[parent].add_child(v.parts[i])
		else:
			v.node.add_child(v.parts[i])
	for part: Dictionary in v.model.parts:
		v.pivots.append(part.get("pivot", Transform3D.IDENTITY) as Transform3D)
		var axis: Vector3 = part.get("axis", Vector3.UP)
		v.axes.append(axis.normalized() if axis.length_squared() > 1e-6 else Vector3.UP)
		var anim_name: String = str(part.get("anim", ""))
		v.speeds.append(float(part.get("speed", TILT_RISE if anim_name == "tilt" else 1.0)))
		v.amounts.append(float(part.get("amount", 1.0)))
		v.phases.append(float(part.get("phase", 0.0)))
		var kind: int = ANIM_NONE
		match str(part.get("anim", "")):
			"spin":
				kind = ANIM_SPIN
			"swing":
				kind = ANIM_SWING
			"bob", "slide":
				kind = ANIM_MOVE
			"lift":
				kind = ANIM_LIFT
			"drop":
				kind = ANIM_DROP
			"launch":
				kind = ANIM_LAUNCH
			"tilt":
				kind = ANIM_TILT
			"loop":
				kind = ANIM_LOOP
			"release":
				kind = ANIM_RELEASE
			"burst":
				kind = ANIM_BURST
			"open":
				kind = ANIM_OPEN
		v.kinds.append(kind)
	v.angles.resize(v.parts.size())
	v.idles = idle_shares(v.model)
	v.bounds = _bounds(v.model)
	for seat: Dictionary in v.model.seats:
		v.seat_parts.append(int(seat.get("part", -1)))
		v.seat_xfs.append(seat.get("xf", Transform3D.IDENTITY) as Transform3D)
	v.angles.fill(0.0)
	if models.is_missing(model_id):
		v.label = Label3D.new()
		v.label.text = label if not label.is_empty() else model_id
		v.label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		v.label.position = Vector3(0, size.y + 1.0, 0)
		v.label.pixel_size = 0.02
		v.label.font_size = 48
		v.label.outline_size = 12
		v.label.modulate = UiTheme.INK
		v.label.outline_modulate = UiTheme.CREAM
		v.label.no_depth_test = false
		v.node.add_child(v.label)
	_show_level(v)
	return v


## Picks the shadow fold for the zoom: px_per_m is screen pixels per meter
## (INF in the ride camera, where nothing folds).
func set_shadow_scale(px_per_m: float) -> void:
	var fold: int = 0
	for k: int in FOLD_REACH.size():
		if fold_shadows and FOLD_REACH[k] * px_per_m <= FOLD_PX:
			fold = k
	if fold == _fold:
		return
	_fold = fold
	if _level == 2:
		return
	for v: _ModelView in _rides.values() + _stalls.values():
		_show_level(v)


## The shadow fold drawn now (an index into FOLD_REACH).
func shadow_fold() -> int:
	return _fold


## 0 near, 1 middle zoom, 2 far out.
func set_level(level: int) -> void:
	if level == _level:
		return
	var was_far: bool = _level == 2
	_level = level
	if was_far == (level == 2):
		return
	for v: _ModelView in _rides.values() + _stalls.values():
		_show_level(v)
	_show_gates()
	for id: int in _signs:
		(_signs[id][1] as Node3D).visible = level != 2
	_far_static.visible = level == 2
	if level == 2 and _far_static_dirty:
		_build_far_static()


## The far out mesh of every stall, where they stand (rides draw their own).
func _build_far_static() -> void:
	_far_static_dirty = false
	var kit: MeshKit = MeshKit.new()
	for v: _ModelView in _rides.values() + _stalls.values():
		if not v.def is StallDef:
			continue
		var f: Array = _merged_of(v.model, 2)
		var start: int = kit.size()
		if f[0] != null:
			_append_mesh(kit, f[0] as ArrayMesh, v.node.transform)
		for i: int in v.part_mis.size():
			var pm: Variant = (f[1] as Array)[i]
			if pm == null:
				continue
			# The part where it stands now, up its chain of holders.
			var xf: Transform3D = Transform3D.IDENTITY
			var n: Node = v.part_mis[i]
			while n != null and n != v.node:
				xf = (n as Node3D).transform * xf
				n = n.get_parent()
			_append_mesh(kit, pm as ArrayMesh, v.node.transform * xf)
		if v.paint_code > 0.0:
			kit.bake_paint_from(start, v.paint, v.model.paint_lum)
	# The legs under high gates (the gates themselves are far gate copies).
	for id: int in _gates:
		for c: Node in (_gates[id][1] as Node3D).get_children():
			var mi: MeshInstance3D = c as MeshInstance3D
			if mi != null and mi.mesh != null and not _gate_meshes.has(mi.mesh) and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				_append_mesh(kit, mi.mesh as ArrayMesh, mi.transform)
	_far_static.mesh = kit.build() if kit.tri_count() > 0 else null
	_far_static.visible = _level == 2


## Near: each ride's own gates (culled one by one). Far out: the two
## MultiMeshes, one per gate look and kind.
func _show_gates() -> void:
	var far: bool = _level == 2
	for id: int in _gates:
		(_gates[id][1] as Node3D).visible = not far
	for mmi: MultiMeshInstance3D in _gate_far:
		mmi.visible = far
	if far and _gates_dirty:
		_gates_dirty = false
		# Only the looks some gate uses get a MultiMesh (entrances and exits
		# of one look each), in the order of _gate_meshes.
		var used: Dictionary[int, Array] = {}
		for which: int in _gate_meshes.size():
			var xfs: Array[Transform3D] = []
			for id: int in _gates:
				for c: Node in (_gates[id][1] as Node3D).get_children():
					var mi: MeshInstance3D = c as MeshInstance3D
					if mi != null and mi.mesh == _gate_meshes[which]:
						xfs.append(mi.transform)
			if not xfs.is_empty():
				used[which] = xfs
		var keep: Array[MultiMeshInstance3D] = []
		var keep_ix: PackedInt32Array = PackedInt32Array()
		for which: int in used.keys():
			var at: int = _gate_far_ix.find(which)
			var mmi: MultiMeshInstance3D = _gate_far[at] if at >= 0 else _make_far_gates(which)
			var xs: Array = used[which]
			var mm: MultiMesh = mmi.multimesh
			mm.instance_count = xs.size()
			for i: int in xs.size():
				mm.set_instance_transform(i, xs[i] as Transform3D)
			keep.append(mmi)
			keep_ix.append(which)
		for mmi: MultiMeshInstance3D in _gate_far:
			if not keep.has(mmi):
				mmi.queue_free()
		_gate_far = keep
		_gate_far_ix = keep_ix


## The far MultiMesh for gate mesh number which.
func _make_far_gates(which: int) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = MeshFar.tiny(_gate_meshes[which], FAR_CELL)
	# A box over the whole park, for the reason written in TrackView._pool.
	mm.custom_aabb = AABB(Vector3(-32.0, -32.0, -32.0),
			Vector3(float(park.world.width) * World.TILE + 64.0, 320.0, float(park.world.height) * World.TILE + 64.0))
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "FarGates%d" % which if which % 2 == 0 else "FarExits%d" % which
	mmi.multimesh = mm
	mmi.material_override = style.material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


## A gate standing more than GATE_PLINTH over the ground stands on a deck the
## size of its tile held up by four braced posts, like a raised path's. Null
## when it stands lower (on its plinth or the ground). c is the middle of the gate's tile at the gate's height.
func _gate_legs(c: Vector3) -> ArrayMesh:
	var w: World = park.world
	if w == null or w.width <= 0:
		return null
	if c.y - w.ground_at(c.x, c.z) <= maxf(GATE_RAISED, GATE_PLINTH):
		return null
	var kit: MeshKit = MeshKit.new()
	var col: Color = ModelStyle.gloss(style.color("support"))
	var foot: Color = ModelStyle.gloss(style.color("support_foot"))
	var deck: Color = ModelStyle.matte(style.color("paving"))
	kit.block(Vector3(c.x - 1.9, c.y - 0.3, c.z - 1.9), Vector3(c.x + 1.9, c.y - 0.02, c.z + 1.9), deck)
	var corners: Array[Vector2] = [Vector2(-1.5, -1.5), Vector2(1.5, -1.5), Vector2(1.5, 1.5), Vector2(-1.5, 1.5)]
	var lows: Array[float] = []
	for k: Vector2 in corners:
		var g: float = w.ground_at(c.x + k.x, c.z + k.y)
		lows.append(g)
		var p: Vector3 = c + Vector3(k.x, 0.0, k.y)
		kit.block(Vector3(p.x - 0.14, g, p.z - 0.14), Vector3(p.x + 0.14, c.y - 0.3, p.z + 0.14), col)
		kit.block(Vector3(p.x - 0.26, g - 0.2, p.z - 0.26), Vector3(p.x + 0.26, g + 0.3, p.z + 0.26), foot)
	# An X brace on each side.
	for i: int in 4:
		var j: int = (i + 1) % 4
		var a: Vector3 = c + Vector3(corners[i].x, 0.0, corners[i].y)
		var b: Vector3 = c + Vector3(corners[j].x, 0.0, corners[j].y)
		var lo: float = maxf(lows[i], lows[j]) + 0.3
		var hi: float = c.y - 0.4
		if hi - lo < 0.6:
			continue
		kit.cylinder(Vector3(a.x, lo, a.z), Vector3(b.x, hi, b.z), 0.05, 0.05, 4, col, false)
		kit.cylinder(Vector3(a.x, hi, a.z), Vector3(b.x, lo, b.z), 0.05, 0.05, 4, col, false)
	return kit.build()


## The station style of a ride ("" the striped hall, also for flat rides).
func _station_style(ride: Ride) -> String:
	if ride.def == null or ride.track == null:
		return ""
	return StationStyles.of(TrainLooks.resolve_ride(ride.def, ride.train_look))


## A masonry plinth under a gate over lower ground (up to GATE_PLINTH), in
## world space into kit: a cap slab under the gate's deck, faces that run down
## into the ground along the tile's own corners (sunk, so a slope shows no
## gap), course lines and corner stones. What lies under higher ground is
## hidden by it. Nothing when the gate sits on its ground.
func _gate_plinth(kit: MeshKit, tile: Vector2i, c: Vector3, cols: Array[Color]) -> void:
	var w: World = park.world
	if w == null or w.width <= 0:
		return
	var g: Array[float] = [float(w.corner(tile.x, tile.y)), float(w.corner(tile.x + 1, tile.y)), float(w.corner(tile.x + 1, tile.y + 1)), float(w.corner(tile.x, tile.y + 1))]
	var low: float = minf(minf(g[0], g[1]), minf(g[2], g[3]))
	if c.y - low < 0.04 or c.y - w.ground_at(c.x, c.z) > GATE_PLINTH:
		return
	const SINK: float = 0.35
	const H: float = 1.9
	const CAP: float = 0.16
	var top: float = c.y - 0.01
	var x0: float = c.x - H
	var x1: float = c.x + H
	var z0: float = c.z - H
	var z1: float = c.z + H
	# Corners in order nw, ne, se, sw, matching g.
	var pts: Array[Vector2] = [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	var outs: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	var face_top: float = top - CAP
	for i: int in 4:
		var j: int = (i + 1) % 4
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[j]
		var ga: float = minf(g[i], face_top) - SINK
		var gb: float = minf(g[j], face_top) - SINK
		var n: Vector3 = outs[i]
		kit.quad_flat(Vector3(a.x, face_top, a.y), Vector3(b.x, face_top, b.y), Vector3(b.x, gb, b.y), Vector3(a.x, ga, a.y), cols[0], n)
		# Courses 0.42 m high down to the lower end, each with its joints
		# set off by half a block from the one above; under the ground they
		# are hidden.
		var lo: Vector3 = n * 0.012
		var along: Vector3 = Vector3(b.x - a.x, 0.0, b.y - a.y).normalized()
		var y: float = face_top
		var bottom: float = minf(ga, gb)
		var row: int = 0
		while y > bottom and row < 8:
			var y1: float = y - 0.42
			var base: Vector3 = Vector3(a.x, 0.0, a.y) + lo
			kit.quad_flat(base + Vector3(0, y1 + 0.035, 0), base + along * H * 2.0 + Vector3(0, y1 + 0.035, 0), base + along * H * 2.0 + Vector3(0, y1 - 0.035, 0), base + Vector3(0, y1 - 0.035, 0), cols[1], n)
			var s0: float = 0.6 if row % 2 == 0 else 1.1
			var s: float = s0
			while s < H * 2.0 - 0.3:
				var p: Vector3 = base + along * s
				kit.quad_flat(p + along * -0.03 + Vector3(0, y - 0.01, 0), p + along * 0.03 + Vector3(0, y - 0.01, 0), p + along * 0.03 + Vector3(0, y1, 0), p + along * -0.03 + Vector3(0, y1, 0), cols[1], n)
				s += 1.0
			y = y1
			row += 1
	# Corner stones, long and short in turn on each face, from the cap down,
	# standing a little proud of the faces.
	for i: int in 4:
		var p: Vector2 = pts[i]
		var sx: float = signf(p.x - c.x)
		var sz: float = signf(p.y - c.z)
		var gi: float = minf(g[i], face_top) - SINK
		var y2: float = face_top
		var k: int = 0
		while y2 - 0.36 > gi and k < 6:
			var lx: float = 0.44 if k % 2 == 0 else 0.24
			var lz: float = 0.68 - lx
			var ax: float = p.x - sx * lx
			var bx: float = p.x + sx * 0.03
			var az: float = p.y - sz * lz
			var bz: float = p.y + sz * 0.03
			kit.block(Vector3(minf(ax, bx), y2 - 0.38, minf(az, bz)), Vector3(maxf(ax, bx), y2 - 0.04, maxf(az, bz)), cols[3])
			y2 -= 0.42
			k += 1
	# The cap under the gate's deck, a little wider than the faces.
	kit.block(Vector3(c.x - H - 0.06, face_top, c.z - H - 0.06), Vector3(c.x + H + 0.06, top, c.z + H + 0.06), cols[2])


## Puts a model's near or far out meshes up.
func _show_level(v: _ModelView) -> void:
	var far: bool = _level == 2
	if not far and not _has_merged(v.model, 0) and _merge_jobs["near"].has(v.model):
		_show_raw(v)
		return
	# Middle zoom draws the near meshes: light copies saved about a tenth of
	# the triangles there and lost colors and thin discs on some rides.
	var level: int = 2 if far else 0
	var f: Array = _merged_of(v.model, level)
	var stall: bool = v.def is StallDef
	if v.base_mi != null:
		v.base_mi.mesh = f[0]
		# Far out a stall's base is in the one far mesh (_build_far_static());
		# a ride keeps its own (one draw each, and no big mesh to make again
		# when the zoom changes).
		v.base_mi.visible = not (far and stall)
		if far:
			v.base_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if far:
		_far_static_dirty = true
	for n: Node3D in v.extra_nodes:
		n.visible = not far
	for i: int in v.part_mis.size():
		var mi: MeshInstance3D = v.part_mis[i]
		var pm: Variant = (f[1] as Array)[i]
		mi.visible = pm != null and not (far and stall)
		if pm != null:
			mi.mesh = pm as ArrayMesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var sh: Array = f[2] if not far and shadow_proxies and f.size() > 2 else []
	var folded: PackedByteArray = PackedByteArray()
	if not sh.is_empty() and _fold > 0 and f.size() > 3 and (f[3] as Array)[_fold - 1] != null:
		sh = (f[3] as Array)[_fold - 1]
		folded = sh[2]
	_shadow(v, 0, v.base_mi, sh[0] if not sh.is_empty() else null)
	for i: int in v.part_mis.size():
		_shadow(v, i + 1, v.part_mis[i], (sh[1] as Array)[i] if not sh.is_empty() else null, not folded.is_empty() and folded[i] == 1)


## Lets mi cast its shadow from the rough copy rough (a shadows only child),
## or from itself when rough is null, or not at all when folded (its shadow
## is in the caster of what carries it). Far out nothing changes here.
func _shadow(v: _ModelView, slot: int, mi: MeshInstance3D, rough: Variant, folded: bool = false) -> void:
	while v.shadow_mis.size() <= slot:
		v.shadow_mis.append(null)
	var proxy: MeshInstance3D = v.shadow_mis[slot]
	if folded and mi != null:
		if proxy != null:
			proxy.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	if rough == null or mi == null:
		if proxy != null:
			proxy.visible = false
			if mi != null and _level != 2:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		return
	if proxy == null:
		proxy = MeshInstance3D.new()
		proxy.name = "Shadow"
		proxy.material_override = style.material()
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.add_child(proxy)
		v.shadow_mis[slot] = proxy
	proxy.mesh = rough as ArrayMesh
	proxy.visible = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Empties the store of merged meshes kept for the whole session (see
## ModelCache.clear_shared()).
static func clear_merged() -> void:
	_merged.clear()


## A model's meshes as drawn, made once: the base with every part that never
## moves (nor does anything it hangs on) merged in, and the moving parts. Far
## out they are rough copies. Kept as [near, far]; near is always there.
func _keep_merged(model: ModelResult, pair: Array) -> void:
	if _merged.size() >= MERGED_MAX:
		# Full: keep only what this park shows, so memory stays bounded and no
		# ride on screen has to merge again.
		var keep: Dictionary[ModelResult, Array] = {}
		for v: _ModelView in _rides.values() + _stalls.values():
			if _merged.has(v.model):
				keep[v.model] = _merged[v.model]
		_merged = keep
	while pair.size() < 2:
		pair.append(null)
	_merged[model] = pair


## Where each level (0 near, 2 far) sits in a _merged entry, and its job
## kind.
const LEVEL_SLOT: PackedInt32Array = [0, 0, 1]
const LEVEL_KIND: PackedStringArray = ["near", "near", "far"]


## The merged meshes of a level, waiting for the worker or merging here
## when not done yet.
func _merged_of(model: ModelResult, level: int) -> Array:
	var t: int = Time.get_ticks_usec()
	if not _merged.has(model):
		_keep_merged(model, [_finish_merge(model, 0)])
	var pair: Array = _merged[model]
	var slot: int = LEVEL_SLOT[level]
	if pair[slot] == null:
		pair[slot] = _finish_merge(model, level)
	OpenProfile.lap("ride and stall merges", t)
	return pair[slot]


## True when the model's meshes for a level are merged already.
static func _has_merged(model: ModelResult, level: int) -> bool:
	return _merged.has(model) and (_merged[model] as Array)[LEVEL_SLOT[level]] != null


## Starts merging a model's meshes for a level on a worker thread, unless
## they are done or under way. Near ones go first in line.
func _start_merge(model: ModelResult, level: int) -> void:
	var kind: String = LEVEL_KIND[level]
	if _has_merged(model, level) or _merge_jobs[kind].has(model):
		return
	var job: _MergeJob = _MergeJob.new()
	job.model = model
	job.level = level
	job.merge = _merge_level
	_merge_jobs[kind][model] = job
	if level == 0:
		_merge_queue.push_front([model, level])
	else:
		_merge_queue.append([model, level])
	_run_next_merge()


## Merges running or waiting their turn (for tests and the bench).
func merges_pending() -> int:
	var n: int = 0
	for kind: String in _merge_jobs:
		n += _merge_jobs[kind].size()
	return n


## Starts the next merges in line while fewer than MERGES_AT_ONCE run.
func _run_next_merge() -> void:
	var running: int = 0
	for kind: String in _merge_jobs:
		for m: ModelResult in _merge_jobs[kind]:
			if (_merge_jobs[kind][m] as _MergeJob).task >= 0:
				running += 1
	while running < MERGES_AT_ONCE and not _merge_queue.is_empty():
		var next: Array = _merge_queue.pop_front()
		var job: _MergeJob = _merge_jobs[LEVEL_KIND[int(next[1])]].get(next[0])
		if job != null and job.task < 0:
			job.input = merge_input(job.model)
			if job.level == 2:
				drop_lists(job.model)
			job.task = WorkerThreadPool.add_task(job.run, false, "Ride merge")
			running += 1


## The merged meshes, from the worker when one is on it (waiting for it if
## it is not done), else merged here and now.
func _finish_merge(model: ModelResult, level: int) -> Array:
	var kind: String = LEVEL_KIND[level]
	var job: _MergeJob = _merge_jobs[kind].get(model)
	if job == null:
		return _merge_level(model, merge_input(model), level)
	_merge_jobs[kind].erase(model)
	if job.task < 0:
		# Still in line: merged here.
		return _merge_level(model, merge_input(model), level)
	ModelCache.wait_task(job.task)
	_run_next_merge()
	return job.result


## Keeps the merges the workers finished. Rides drawn from their raw parts
## while they waited get their merged meshes now.
func _take_merges() -> void:
	var done: Array[_MergeJob] = []
	for kind: String in _merge_jobs:
		for m: ModelResult in _merge_jobs[kind]:
			var job: _MergeJob = _merge_jobs[kind][m]
			if job.task >= 0 and WorkerThreadPool.is_task_completed(job.task):
				done.append(job)
	if done.is_empty():
		return
	var redraw: Array[ModelResult] = []
	for job: _MergeJob in done:
		WorkerThreadPool.wait_for_task_completion(job.task)
		_merge_jobs[LEVEL_KIND[job.level]].erase(job.model)
		if job.level == 0:
			if not _merged.has(job.model):
				_keep_merged(job.model, [job.result])
			_start_merge(job.model, 2)
		elif _merged.has(job.model) and (_merged[job.model] as Array)[LEVEL_SLOT[job.level]] == null:
			(_merged[job.model] as Array)[LEVEL_SLOT[job.level]] = job.result
		if job.level == 0:
			redraw.append(job.model)
	_run_next_merge()
	if redraw.is_empty():
		return
	for v: _ModelView in _rides.values() + _stalls.values():
		if redraw.has(v.model):
			_show_level(v)


static func _merge(model: ModelResult, far: bool) -> Array:
	return _merge_level(model, merge_input(model), 2 if far else 0)


## Lets go of the triangle lists kept on a model's meshes once its last merge
## has read them (memory: a big ride's lists are a few megabytes).
static func drop_lists(model: ModelResult) -> void:
	MeshKit.drop_lists(model.mesh)
	for part: Dictionary in model.parts:
		MeshKit.drop_lists(part.get("mesh") as Mesh)


## A model's meshes as triangle lists ([corners, normals, colors], or [] for
## no mesh): the model's own mesh first, then each part's. Kept lists when
## the model was built on a worker, else read back, which waits on the main
## thread's rendering server, so a worker gets these ready made.
static func merge_input(model: ModelResult) -> Array:
	var out: Array = [_tri_lists(model.mesh)]
	for part: Dictionary in model.parts:
		out.append(_tri_lists(part.get("mesh") as ArrayMesh))
	return out


static func _tri_lists(mesh: ArrayMesh) -> Array:
	if mesh == null or mesh.get_surface_count() == 0:
		return []
	# Kept when it was built on a worker (MeshKit.keep_lists()): no reading
	# back from the graphics card.
	var kept: Array = MeshKit.kept_lists(mesh)
	if not kept.is_empty():
		return kept
	if mesh.get_surface_count() == 1:
		# A kit's mesh: one triangle list, read back and checked.
		var lists: Array = MeshKit.lists_of(mesh)
		if not lists.is_empty():
			return lists
	var other: MeshKit = MeshKit.new()
	for s: int in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		# The server can give nothing usable back (MeshKit.lists_of()).
		if arr.size() != Mesh.ARRAY_MAX or not (arr[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count: int = idx.size() if not idx.is_empty() else v.size()
		for k: int in count:
			var j: int = idx[k] if not idx.is_empty() else k
			other.verts.append(v[j])
			other.norms.append(nn[j] if j < nn.size() else Vector3.UP)
			other.cols.append(c[j] if j < c.size() else Color.WHITE)
	return [other.verts, other.norms, other.cols]


## Adds triangle lists (_tri_lists()) to a kit, moved by xf.
static func _append_lists(kit: MeshKit, lists: Array, xf: Transform3D) -> void:
	if lists.is_empty():
		return
	var other: MeshKit = MeshKit.new()
	other.verts = lists[0]
	other.norms = lists[1]
	other.cols = lists[2]
	kit.append_kit(other, xf)


## _merge() from triangle lists already read (merge_input()): reads no
## mesh, so it runs on a worker thread without waiting for the main one.
static func _merge_from(model: ModelResult, input: Array, far: bool) -> Array:
	return _merge_level(model, input, 2 if far else 0)


## The merge for a level: 0 near (with rough shadow casters), 2 far (moving
## parts ride along with the outermost one, rough copies).
static func _merge_level(model: ModelResult, input: Array, level: int) -> Array:
	var far: bool = level == 2
	var n: int = model.parts.size()
	var cell: float = float(model.get_meta("far_cell", FAR_CELL))
	var rest: Array[Transform3D] = []
	var up: PackedInt32Array = PackedInt32Array()
	var moves: Array[bool] = []
	for i: int in n:
		rest.append(model.parts[i].get("pivot", Transform3D.IDENTITY) as Transform3D)
		var p: int = int(model.parts[i].get("parent", -1))
		up.append(p if p >= 0 and p < n and p != i else -1)
		# Boats move by the ride (_place_boats), with or without an anim.
		moves.append(str(model.parts[i].get("anim", "")) != "" or model.parts[i].has("boat"))
	# Each part's owner: itself if it moves, else the nearest moving part it
	# hangs on, else -1 (the base). A part that does not move goes into its
	# owner's mesh, so a spinning arm with eight cars is one draw. Far out the
	# owner is the outermost moving part: seats ride along at rest with the
	# arm that carries them, so each ride is a few draws.
	var kits: Array[MeshKit] = []
	for i: int in n + 1:
		kits.append(MeshKit.new())
	_append_lists(kits[n], input[0] as Array, Transform3D.IDENTITY)
	var owner: PackedInt32Array = PackedInt32Array()
	owner.resize(n)
	for i: int in n:
		var chain: PackedInt32Array = PackedInt32Array()
		var c: int = i
		while c >= 0 and chain.size() <= n:
			chain.append(c)
			c = up[c]
		var m: int = -1
		for j: int in chain.size():
			if moves[chain[j]]:
				m = j
				if not far:
					break
		var k: int = chain[m] if m >= 0 else -1
		var xf: Transform3D = Transform3D.IDENTITY
		for j: int in (m if m >= 0 else chain.size()):
			xf = rest[chain[j]] * xf
		owner[i] = k
		_append_lists(kits[n if k < 0 else k], input[i + 1] as Array, xf)
	var parts: Array = []
	# Near: a rough shadow caster for the base and each part (null where it
	# saves nothing), made from the kits in memory.
	var shadows: Array = [null, []]
	var rough: Array = []
	rough.resize(n + 1)
	for i: int in n:
		if owner[i] != i or kits[i].tri_count() == 0:
			parts.append(null)
			(shadows[1] as Array).append(null)
			continue
		parts.append(_built(kits[i], level, cell))
		if level == 0:
			rough[i] = MeshFar.cluster_lists(kits[i].verts, kits[i].norms, SHADOW_CELL)
		(shadows[1] as Array).append(MeshFar.lists_mesh(rough[i][0], rough[i][1]) if level == 0 and not (rough[i] as Array).is_empty() else null)
	var base_mesh: ArrayMesh = model.mesh
	if kits[n].tri_count() > 0:
		base_mesh = _built(kits[n], level, cell)
		if level == 0:
			rough[n] = MeshFar.cluster_lists(kits[n].verts, kits[n].norms, SHADOW_CELL)
			if not (rough[n] as Array).is_empty():
				shadows[0] = MeshFar.lists_mesh(rough[n][0], rough[n][1])
	if level != 0:
		return [base_mesh, parts, shadows]
	return [base_mesh, parts, shadows, _folds(model, kits, rough, owner, up, rest, shadows)]


## The shadow folds of a near merge (FOLD_REACH), one per fold past 0:
## [base caster, part casters, folded], where folded[i] is 1 for a part that
## casts no shadow of its own (it is in the caster of what carries it), or
## null when nothing folds. A caster is null where the part casts from its
## own mesh. kits, rough (cluster_lists() of each kit, null for none), owner,
## up and rest are _merge_level()'s.
static func _folds(model: ModelResult, kits: Array[MeshKit], rough: Array, owner: PackedInt32Array, up: PackedInt32Array, rest: Array[Transform3D], shadows: Array) -> Array:
	var n: int = owner.size()
	# The parts that may fold: moving, drawn, nothing moving below them.
	var carries: PackedByteArray = PackedByteArray()
	carries.resize(n)
	for i: int in n:
		if owner[i] == i and up[i] >= 0:
			var k: int = owner[up[i]]
			if k >= 0:
				carries[k] = 1
	var reach: PackedFloat32Array = PackedFloat32Array()
	reach.resize(n)
	reach.fill(INF)
	for i: int in n:
		if owner[i] == i and carries[i] == 0 and kits[i].tri_count() > 0:
			var corners: PackedVector3Array = kits[i].verts
			if rough[i] != null and not (rough[i] as Array).is_empty():
				corners = rough[i][0]
			reach[i] = reach_of(model.parts[i], corners)
	var out: Array = []
	for f: int in range(1, FOLD_REACH.size()):
		var folded: PackedByteArray = PackedByteArray()
		folded.resize(n)
		# Into: the base (index n) or the moving part that carries it.
		var into: Dictionary[int, Array] = {}
		for i: int in n:
			if reach[i] > FOLD_REACH[f]:
				continue
			folded[i] = 1
			var k: int = owner[up[i]] if up[i] >= 0 else -1
			var target: int = n if k < 0 else k
			if not into.has(target):
				into[target] = []
			into[target].append(i)
		if into.is_empty():
			out.append(null)
			continue
		var base_caster: Variant = shadows[0]
		var part_casters: Array = (shadows[1] as Array).duplicate()
		for target: int in into:
			var lists: Array = _caster_lists(kits[target], rough[target])
			var v: PackedVector3Array = lists[0]
			var nn: PackedVector3Array = lists[1]
			for i: int in into[target]:
				# From the part's own space to its target's, at rest.
				var xf: Transform3D = Transform3D.IDENTITY
				var c: int = i
				var stop: int = -1 if target == n else target
				while c >= 0 and c != stop:
					xf = rest[c] * xf
					c = up[c]
				var add: Array = _caster_lists(kits[i], rough[i])
				v.append_array(xf * (add[0] as PackedVector3Array))
				nn.append_array(Transform3D(xf.basis, Vector3.ZERO) * (add[1] as PackedVector3Array))
			var mesh: ArrayMesh = MeshFar.lists_mesh(v, nn)
			if target == n:
				base_caster = mesh
			else:
				part_casters[target] = mesh
		out.append([base_caster, part_casters, folded])
	return out


## A kit's shadow caster as [corners, normals]: its rough copy, or the kit
## itself where the rough copy saves nothing. Copies, safe to add to.
static func _caster_lists(kit: MeshKit, rough_lists: Variant) -> Array:
	if rough_lists != null and not (rough_lists as Array).is_empty():
		return [(rough_lists[0] as PackedVector3Array).duplicate(), (rough_lists[1] as PackedVector3Array).duplicate()]
	return [kit.verts.duplicate(), kit.norms.duplicate()]


## A kit's mesh: as it is near, the rough copy far out.
static func _built(kit: MeshKit, level: int, cell: float) -> ArrayMesh:
	if level == 2:
		var small: ArrayMesh = MeshFar.tiny_arrays(kit.verts, kit.norms, kit.cols, cell)
		if small != null:
			return small
	return kit.build(false)


## Adds a mesh's triangles to a kit, moved by xf.
static func _append_mesh(kit: MeshKit, mesh: ArrayMesh, xf: Transform3D) -> void:
	_append_lists(kit, _tri_lists(mesh), xf)


## Run strength from the ride's phase: eases in and out over the run.
static func run_energy(ride: Ride, tick: int, fraction: float) -> float:
	if ride.phase != Ride.Phase.RUNNING or ride.state == Ride.State.BROKEN or ride.state == Ride.State.CRASHED:
		return 0.0
	var span: float = maxf(1.0, float(ride.phase_end - ride.phase_start))
	var p: float = clampf((float(tick - ride.phase_start) + fraction) / span, 0.0, 1.0)
	var e: float = minf(p / RAMP, (1.0 - p) / RAMP)
	e = clampf(e, 0.0, 1.0)
	return e * e * (3.0 - 2.0 * e)


## A "tilt" part's share of its angle, 0 to 1, at p of the run (0 to 1): it
## eases up over rise of the run from TILT_FROM, holds, and eases back down
## to rest by TILT_TO. phase (0 to 1) starts both a little later, by up to a
## tenth of the run.
static func tilt_share(p: float, rise: float, phase: float) -> float:
	var r: float = clampf(absf(rise), 0.02, (TILT_TO - TILT_FROM) * 0.5)
	var shift: float = clampf(phase, 0.0, 1.0) * 0.1
	var up: float = smoothstep(TILT_FROM + shift, TILT_FROM + shift + r, p)
	var down: float = smoothstep(TILT_TO + shift - r, TILT_TO + shift, p)
	return up * (1.0 - down)


## A "loop" part's angle in radians at s seconds into a run of run_s: a
## swing at speed cycles a second that grows until it stops at the top at
## LOOP_OVER_AT of the run, then turns full circles (turns of them, its sign
## the way round) easing in and out until it stops at the top again at
## LOOP_TURNS_END, then a swing that calms down to rest at LOOP_REST_AT. Where
## the stretches meet it stands still at the top, so it never jumps, and it
## ends a whole number of turns round: at rest exactly.
static func loop_angle(s: float, run_s: float, speed: float, turns: float) -> float:
	var n: float = roundf(absf(turns))
	var way: float = -1.0 if turns < 0.0 else 1.0
	var over: float = run_s * LOOP_OVER_AT
	var turned: float = run_s * LOOP_TURNS_END
	var rest: float = run_s * LOOP_REST_AT
	var w: float = TAU * absf(speed)
	if s <= 0.0 or s >= rest:
		return 0.0
	if s < over:
		# The swing peaks at the top (+PI) exactly when it gets there.
		return way * PI * smoothstep(0.0, over, s) * sin(w * (s - over) + PI * 0.5)
	if s < turned:
		var x: float = (s - over) / maxf(turned - over, 0.001)
		return way * (PI + TAU * n * x * x * (3.0 - 2.0 * x))
	return way * (TAU * n + PI * (1.0 - smoothstep(turned, rest, s)) * cos(w * (s - turned)))


## An "open" part's scale (about local Y): w 0 is the shape as built, w 1
## is closed: the width shrinks by amount and the height grows by 0.9 of it,
## like an umbrella folding up. Used by Umbrella Whirl.
static func open_basis(amount: float, w: float) -> Basis:
	var narrow: float = clampf(1.0 - amount * w, 0.05, 1.0)
	return Basis.from_scale(Vector3(narrow, 1.0 + 0.9 * amount * w, narrow))


## A "burst" part's scale, 0 to 1, from a release curve share (see release_share):
## it grows while the curve is on the far side from the pull, at the hard
## stroke and each smaller return, and is gone otherwise.
static func burst_size(share: float) -> float:
	return smoothstep(0.3, 0.8, -share)


## A "release" part's share of its angle, -1 to 1, at p of the run (0 to 1):
## it is drawn aside to the full angle over the first quarter, holds a
## breath, then swings back and forth cycles times over the run, less with
## each pass, and is still again by 93 percent. Used by the hook of Sky Hook.
static func release_share(p: float, cycles: float) -> float:
	var pull: float = smoothstep(0.06, 0.26, p)
	if p < 0.34:
		return pull
	var decay: float = 1.0 - smoothstep(0.34, 0.93, p)
	return decay * cos(TAU * cycles * (p - 0.34))


## A drop tower's height, 0 to 1, at s seconds into a run of length run_s:
## a slow climb until TOWER_TOP_AT of the run, a wait at the top, then from
## TOWER_DROP_AT a free fall (DROP_FREE of the height) and a hard brake, and
## a rest at the bottom. amount_m is the full height in meters.
static func drop_height(s: float, run_s: float, amount_m: float) -> float:
	var fall_at: float = run_s * TOWER_DROP_AT
	if s < fall_at:
		var up: float = clampf(s / maxf(run_s * TOWER_TOP_AT, 0.1), 0.0, 1.0)
		return up * up * (3.0 - 2.0 * up)
	var fall_s: float = sqrt(2.0 * DROP_FREE * maxf(amount_m, 1.0) / 9.81)
	var brake_s: float = fall_s * (1.0 - DROP_FREE) / DROP_FREE
	var f: float = s - fall_at
	if f < fall_s:
		var u: float = f / fall_s
		return 1.0 - DROP_FREE * u * u
	var b: float = clampf((f - fall_s) / brake_s, 0.0, 1.0)
	return (1.0 - DROP_FREE) * (1.0 - b) * (1.0 - b)


## drop_height() for a tower that starts later by phase (0 to 1) of one
## lift and fall (TOWER_DROP_AT of the run): it waits down at the platform,
## then climbs, waits and falls over what is left of the run, so it is still
## at rest when the run ends. Phase 0 is drop_height() itself. Two towers
## with phases 0 and 0.5 are not up at the same time.
static func phased_drop(s: float, run_s: float, amount_m: float, phase: float) -> float:
	var delay: float = clampf(phase, 0.0, 1.0) * run_s * TOWER_DROP_AT
	if delay <= 0.0:
		return drop_height(s, run_s, amount_m)
	return drop_height(s - delay, run_s - delay, amount_m) if s > delay else 0.0


## launch_height() started later by phase, as phased_drop().
static func phased_launch(s: float, run_s: float, amount_m: float, phase: float) -> float:
	var delay: float = clampf(phase, 0.0, 1.0) * run_s * TOWER_DROP_AT
	if delay <= 0.0:
		return launch_height(s, run_s, amount_m)
	return launch_height(s - delay, run_s - delay, amount_m) if s > delay else 0.0


## A launch tower's height, 0 to 1: fired to the top in LAUNCH_S, bouncing
## on a spring round SPRING_REST that dies away by TOWER_TOP_AT, held, then
## from TOWER_DROP_AT dropped freely to BOUNCE_AT, bounced there, and
## lowered gently over the last part of the run.
static func launch_height(s: float, run_s: float, amount_m: float) -> float:
	var start: float = minf(1.0, run_s * 0.05)
	if s < start:
		return 0.0
	var drop_at: float = run_s * TOWER_DROP_AT
	var a: float = minf(s, drop_at) - start
	var h: float
	if a < LAUNCH_S:
		var u: float = a / LAUNCH_S
		h = u * u * (3.0 - 2.0 * u)
	else:
		var b: float = a - LAUNCH_S
		h = SPRING_REST + (1.0 - SPRING_REST) * cos(TAU * b / SPRING_PERIOD_S) * exp(-b / SPRING_FADE_S)
	if s > drop_at:
		var m: float = maxf(amount_m, 1.0)
		var fall_s: float = sqrt(2.0 * maxf(h - BOUNCE_AT, 0.0) * m / 9.81)
		var f: float = s - drop_at
		if f < fall_s:
			var u2: float = f / maxf(fall_s, 0.01)
			h = h - (h - BOUNCE_AT) * u2 * u2
		else:
			var w: float = TAU / BOUNCE_PERIOD_S
			var speed: float = 9.81 * fall_s / m
			var g: float = f - fall_s
			h = BOUNCE_AT - speed / w * exp(-g / BOUNCE_FADE_S) * sin(w * g)
	return h * (1.0 - smoothstep(run_s * 0.8, run_s, s))


## How far, in meters, any of verts (in the part's own space) can get from
## where it rests by the part's own animation (its parents' left out): a
## turn of the part by its largest angle, or a slide by its amount. A part
## that turns all the way round and is not round, grows, or roams (a boat's
## hull) counts as far. A boat's oar or neck swings on its hull
## (_place_boats()).
static func reach_of(part: Dictionary, verts: PackedVector3Array) -> float:
	if part.has("boat") and int(part.get("parent", -1)) < 0:
		return INF
	var anim: String = str(part.get("anim", ""))
	if anim == "":
		return 0.0
	var amount: float = absf(float(part.get("amount", 1.0)))
	match anim:
		"bob", "slide", "lift", "drop", "launch":
			return amount
		"swing", "tilt", "release":
			if amount >= PI:
				amount = PI
		"spin":
			# A spin goes all the way round: only a round part looks the same.
			var spin_axis: Vector3 = part.get("axis", Vector3.UP)
			return _spin_wobble(spin_axis.normalized() if spin_axis.length_squared() > 1e-6 else Vector3.UP, verts)
		_:
			# Loop, open and burst: count them as moving far.
			return INF
	var axis: Vector3 = part.get("axis", Vector3.UP)
	axis = axis.normalized() if axis.length_squared() > 1e-6 else Vector3.UP
	var r2: float = 0.0
	for p: Vector3 in verts:
		r2 = maxf(r2, (p - axis * p.dot(axis)).length_squared())
	return 2.0 * sqrt(r2) * sin(amount * 0.5)


## How far from round verts are about axis (through the origin): in each band
## along the axis, how much the outline's reach (the farthest corner in a
## direction) changes over WOBBLE_SLICES directions round the axis. Turning
## the part changes its outline by about this much: 0 for a round part, its
## whole width for one that sits off the axis. INF for a part too big to
## look at quickly.
static func _spin_wobble(axis: Vector3, verts: PackedVector3Array) -> float:
	if verts.is_empty():
		return 0.0
	if verts.size() > WOBBLE_MAX_CORNERS:
		return INF
	var a: Vector3 = axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var b: Vector3 = axis.cross(a)
	var dirs: PackedVector3Array = PackedVector3Array()
	for k: int in WOBBLE_SLICES:
		var ang: float = TAU * float(k) / float(WOBBLE_SLICES)
		dirs.append(a * cos(ang) + b * sin(ang))
	var bands: Dictionary[int, PackedFloat32Array] = {}
	for p: Vector3 in verts:
		var band: int = floori(p.dot(axis) / WOBBLE_BAND)
		if not bands.has(band):
			var row0: PackedFloat32Array = PackedFloat32Array()
			row0.resize(WOBBLE_SLICES)
			row0.fill(-INF)
			bands[band] = row0
		var row: PackedFloat32Array = bands[band]
		for k: int in WOBBLE_SLICES:
			row[k] = maxf(row[k], p.dot(dirs[k]))
		bands[band] = row
	var worst: float = 0.0
	for band: int in bands:
		var row: PackedFloat32Array = bands[band]
		var lo: float = INF
		var hi: float = -INF
		for r: float in row:
			lo = minf(lo, r)
			hi = maxf(hi, r)
		worst = maxf(worst, hi - lo)
	return worst


## reach_of() for a part's mesh as drawn (a bench reads this).
static func part_reach(model: ModelResult, i: int, mesh: Mesh) -> float:
	return reach_of(model.parts[i], mesh.get_faces() if mesh != null else PackedVector3Array())


## Each part's "idle" share, 0 to 1, for _pose(): 0 for a part that carries
## a seat, itself or through a child, and for kinds that do not idle (only
## spin, swing, bob and slide do). Empty when no part idles, so a model
## without the key costs nothing.
static func idle_shares(model: ModelResult) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var any: bool = false
	out.resize(model.parts.size())
	for i: int in model.parts.size():
		var part: Dictionary = model.parts[i]
		var given: Variant = part.get("idle", 0.0)
		var share: float = clampf(float(given), 0.0, 1.0) if given is float or given is int else 0.0
		if not ["spin", "swing", "bob", "slide"].has(str(part.get("anim", ""))):
			share = 0.0
		out[i] = share
		any = any or share > 0.0
	if not any:
		return PackedFloat32Array()
	# A seat's part and every part above it carry riders: they wait still.
	for seat: Dictionary in model.seats:
		var k: int = int(seat.get("part", -1))
		var guard: int = 0
		while k >= 0 and k < out.size() and guard <= out.size():
			out[k] = 0.0
			var up: int = int(model.parts[k].get("parent", -1))
			k = up if up < k else -1
			guard += 1
	for share: float in out:
		if share > 0.0:
			return out
	return PackedFloat32Array()


func _animate(v: _ModelView, ride: Ride, tick: int, fraction: float, t: float, dt: float) -> void:
	if ride.state == Ride.State.BROKEN or ride.state == Ride.State.CRASHED:
		# Broken down: everything stands still where it is, riders and all.
		# Once mended the ride comes to rest.
		v.posed = false
		return
	var e: float = run_energy(ride, tick, fraction)
	# Parts with an "idle" share keep going a little while the ride is open
	# and between runs; on closing they ease to rest.
	var idle: float = 0.0
	if not v.idles.is_empty():
		v.idle_level = move_toward(v.idle_level, 1.0 if ride.state == Ride.State.OPEN else 0.0, dt / IDLE_EASE_S)
		idle = v.idle_level
	if e == 0.0 and v.energy == 0.0 and idle == 0.0 and v.idle_drawn == 0.0:
		v.posed = false
		return
	v.idle_drawn = idle
	v.energy = e
	v.run_len_s = 0.0
	if e > 0.0:
		v.run_s = (float(tick - ride.phase_start) + fraction) / float(SimClock.TICKS_PER_SECOND)
		v.run_len_s = maxf(1.0, float(ride.phase_end - ride.phase_start)) / float(SimClock.TICKS_PER_SECOND)
	_pose(v, e, t, dt, idle)


## Boat hire (src/models/rides/gentle_boat_hire.gd): each hull, a part with a
## "boat" index, goes where the simulation has that boat, with a small bob.
## Hulls past the ride's fleet are hidden. Oars and necks swing only while
## their boat moves.
func _place_boats(v: _ModelView, ride: Ride, fraction: float, t: float) -> void:
	var inv: Transform3D = v.node.transform.affine_inverse()
	var count: int = park.rides.boat_count(ride)
	for i: int in v.parts.size():
		var part: Dictionary = v.model.parts[i]
		if not part.has("boat"):
			continue
		var b: int = int(part["boat"])
		var wave: float = sin(TAU * (v.speeds[i] * t + v.phases[i]))
		if int(part.get("parent", -1)) < 0:
			v.parts[i].visible = b < count
			if b < count:
				var bob: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, v.amounts[i] * wave, 0.0))
				v.parts[i].transform = inv * park.rides.boat_transform(park, ride, b, fraction) * bob
		elif v.kinds[i] == ANIM_SWING:
			var e: float = 1.0 if park.rides.boat_moving(ride, b) else 0.0
			v.parts[i].transform = v.pivots[i] * Transform3D(Basis(v.axes[i], v.amounts[i] * wave * e), Vector3.ZERO)


## Moves a model's parts for a run strength from 0 (rest) to 1. idle (0 to
## 1): how far the idling is on; a part with an "idle" share then runs from
## that share up to 1 with e, so a run starts and ends without a jump.
##
## Swing, move and open parts beat on two clocks. During a run (run_len_s
## over 0) the run's own seconds drive them at strength e, so every run starts
## from the same pose at rest and two copies side by side are not in step.
## The idle share beats on the park clock t at (1 - e) of its strength, so
## flags and lights between runs go on where they were. Both strengths come
## from the envelope, which is 0 at both ends of a run, so nothing jumps.
## Stalls and other models with no run (run_len_s 0) use t alone.
func _pose(v: _ModelView, e: float, t: float, dt: float, idle: float = 0.0) -> void:
	var running: bool = v.run_len_s > 0.0
	var rt: float = v.run_s if running else t
	for i: int in v.parts.size():
		var axis: Vector3 = v.axes[i]
		var anim: Transform3D = Transform3D.IDENTITY
		var s: float = e if idle == 0.0 else lerpf(v.idles[i] * idle, 1.0, e)
		# The strengths of the two clocks: run (rt) and park (t).
		var on_run: float = e if running else s
		var on_park: float = (v.idles[i] * idle * (1.0 - e) if idle != 0.0 else 0.0) if running else 0.0
		match v.kinds[i]:
			ANIM_SPIN:
				v.angles[i] = fposmod(v.angles[i] + v.speeds[i] * s * dt, TAU)
				anim.basis = Basis(axis, v.angles[i])
			ANIM_SWING:
				anim.basis = Basis(axis, v.amounts[i] * _beat(v.speeds[i], v.phases[i], rt, on_run, t, on_park))
			ANIM_MOVE:
				anim.origin = axis * v.amounts[i] * _beat(v.speeds[i], v.phases[i], rt, on_run, t, on_park)
			ANIM_LIFT:
				anim.origin = axis * v.amounts[i] * e
			ANIM_DROP:
				anim.origin = axis * v.amounts[i] * (phased_drop(v.run_s, v.run_len_s, v.amounts[i], v.phases[i]) if v.run_len_s > 0.0 else e)
			ANIM_LAUNCH:
				anim.origin = axis * v.amounts[i] * (phased_launch(v.run_s, v.run_len_s, v.amounts[i], v.phases[i]) if v.run_len_s > 0.0 else e)
			ANIM_TILT:
				var share: float = tilt_share(v.run_s / v.run_len_s, v.speeds[i], v.phases[i]) if v.run_len_s > 0.0 else 0.0
				anim.basis = Basis(axis, v.amounts[i] * share)
			ANIM_LOOP:
				anim.basis = Basis(axis, loop_angle(v.run_s, v.run_len_s, v.speeds[i], v.amounts[i]) if v.run_len_s > 0.0 else 0.0)
			ANIM_RELEASE:
				anim.basis = Basis(axis, v.amounts[i] * (release_share(v.run_s / v.run_len_s, v.speeds[i]) if v.run_len_s > 0.0 else 0.0))
			ANIM_BURST:
				anim.basis = Basis.from_scale(Vector3.ONE * maxf(0.001, v.amounts[i] * (burst_size(release_share(v.run_s / v.run_len_s, v.speeds[i])) if v.run_len_s > 0.0 else 0.0)))
			ANIM_OPEN:
				var shut_run: float = (0.5 - 0.5 * cos(TAU * (v.speeds[i] * rt + v.phases[i]))) * on_run
				var shut_park: float = (0.5 - 0.5 * cos(TAU * (v.speeds[i] * t + v.phases[i]))) * on_park if on_park != 0.0 else 0.0
				anim.basis = open_basis(v.amounts[i], shut_run + shut_park)
			_:
				continue
		# A part that has not moved is not set again: setting it moves every
		# node below it in the engine.
		var xf: Transform3D = v.pivots[i] * anim
		if xf != v.parts[i].transform:
			v.parts[i].transform = xf


## A swing or move part's share of its amount: a sine at speed cycles a
## second on the run's clock rt at strength on_run, plus one on the park
## clock t at strength on_park (_pose()).
static func _beat(speed: float, phase: float, rt: float, on_run: float, t: float, on_park: float) -> float:
	var out: float = sin(TAU * (speed * rt + phase)) * on_run
	if on_park != 0.0:
		out += sin(TAU * (speed * t + phase)) * on_park
	return out


func _riders(v: _ModelView, ride: Ride, rider_xfs: Array[Transform3D], rider_looks: PackedInt32Array) -> void:
	if v.seat_xfs.is_empty() or ride.riders.is_empty():
		return
	# Each part's frame in world space, walked by hand from the local
	# transforms. Asking the nodes for global_transform after moving them
	# costs far more with a busy park.
	var base: Transform3D = (global_transform if is_inside_tree() else transform) * v.node.transform
	var same_riders: bool = v.rider_ids == ride.riders
	# The looks (sick, hat) change slowly: made again when the riders
	# change, else every RIDER_LOOK_FRAMES frames.
	if not same_riders or _frame_no - v.codes_frame >= RIDER_LOOK_FRAMES or _frame_no < v.codes_frame:
		v.codes_frame = _frame_no
		v.rider_codes = PackedInt32Array()
		v.rider_xfs.clear()
		v.posed = true
		var by_id: Dictionary[int, Guest] = park.guests.by_id
		for s: int in mini(v.seat_xfs.size(), ride.riders.size()):
			var g: Guest = by_id.get(ride.riders[s]) if ride.riders[s] != 0 else null
			v.rider_codes.append(CrowdView.rider_code(g, -1.0) if g != null else -1)
		v.rider_ids = ride.riders.duplicate()
	# A ride standing still with the same riders: the same transforms as
	# last frame.
	if v.posed or base != v.rider_base:
		v.rider_base = base
		v.rider_xfs.clear()
		v.rider_looks = PackedInt32Array()
		var frames: Array[Transform3D] = []
		frames.resize(v.parts.size())
		var done: PackedByteArray = PackedByteArray()
		done.resize(v.parts.size())
		for s: int in v.rider_codes.size():
			if v.rider_codes[s] < 0:
				continue
			var frame: Transform3D = base
			var part: int = v.seat_parts[s]
			if part >= 0 and part < v.parts.size():
				frame = _part_frame(v, part, base, frames, done)
			v.rider_xfs.append(frame * v.seat_xfs[s])
			v.rider_looks.append(v.rider_codes[s])
	rider_xfs.append_array(v.rider_xfs)
	rider_looks.append_array(v.rider_looks)


## True when a ride or stall is at least partly on screen this frame.
func _seen(v: _ModelView) -> bool:
	if _planes.is_empty():
		return true
	var xf: Transform3D = v.node.transform
	return CameraRig.sees(_planes, xf * v.bounds.get_center(), v.bounds.size.length() * 0.5 + 1.0)


## A part's frame in world space: base times the chain of part transforms,
## kept in frames so each part is worked out once a frame.
func _part_frame(v: _ModelView, part: int, base: Transform3D, frames: Array[Transform3D], done: PackedByteArray) -> Transform3D:
	if done[part] == 1:
		return frames[part]
	var parent: int = int(v.model.parts[part].get("parent", -1))
	var above: Transform3D = base
	if parent >= 0 and parent < v.parts.size() and parent != part and done[parent] != 2:
		done[part] = 2
		above = _part_frame(v, parent, base, frames, done)
	frames[part] = above * v.parts[part].transform
	done[part] = 1
	return frames[part]


## Every seat of a flat ride in world space as it is drawn now (after this
## frame's update), the rider's hips at the origin looking along -Z. Empty
## when the ride has no model here or its model has no seats. The ride camera
## reads this.
func seat_transforms(ride_id: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var v: _ModelView = _rides.get(ride_id)
	if v == null or v.model == null:
		return out
	for seat: Dictionary in v.model.seats:
		var part: int = int(seat.get("part", -1))
		var local: Transform3D = seat.get("xf", Transform3D.IDENTITY)
		var frame: Transform3D = v.node.transform
		# Walk the part chain by hand, so this works outside the tree too.
		var k: int = part
		var chain: Transform3D = Transform3D.IDENTITY
		var guard: int = 0
		while k >= 0 and k < v.parts.size() and guard < 16:
			chain = v.parts[k].transform * chain
			k = int(v.model.parts[k].get("parent", -1))
			guard += 1
		out.append(frame * chain * local)
	return out


## True when something of the ride stands right in front of a rider's
## eyes, the whole model at rest: anything on the line from the eye (eye_up
## over the seat, ahead by fwd) reach meters along the seat's -Z. The ride
## camera then takes another seat. Riders are left out: the camera hides the
## ones that close (RideCamera.HIDE_RADIUS_FLAT). Read once per ride start.
##
## shift moves the eye in the seat's own space (x right, y up); answers with
## no shift are kept per model and reach.
## A seat's own lean in its part, pitch and roll as Euler angles: a harness
## seat tipped back on purpose. The ride camera takes it off, so the rider
## looks at the park and not at the bar overhead.
func seat_lean(ride_id: int, seat: int) -> Vector2:
	var v: _ModelView = _rides.get(ride_id)
	if v == null or v.model == null or seat < 0 or seat >= v.model.seats.size():
		return Vector2.ZERO
	var e: Vector3 = (v.model.seats[seat].get("xf", Transform3D.IDENTITY) as Transform3D).basis.get_euler()
	return Vector2(e.x, e.z)


func seat_view_blocked(ride_id: int, seat: int, eye_up: float, fwd: float, reach: float, shift: Vector3 = Vector3.ZERO) -> bool:
	var v: _ModelView = _rides.get(ride_id)
	if v == null or v.model == null or seat < 0 or seat >= v.model.seats.size():
		return false
	if shift != Vector3.ZERO:
		return _seat_blocked_now(v, seat, eye_up, fwd, reach, shift)
	var id: String = "%d|%d" % [v.model.get_instance_id(), roundi(reach * 100.0)]
	if not _seat_block.has(id):
		var fresh: PackedByteArray = PackedByteArray()
		fresh.resize(v.model.seats.size())
		_seat_block[id] = fresh
	if _seat_block[id][seat] != 0:
		return _seat_block[id][seat] == 2
	var blocked: bool = _seat_blocked_now(v, seat, eye_up, fwd, reach)
	_seat_block[id][seat] = 2 if blocked else 1
	return blocked


## True when the head of the rider in another seat (one farther than skip
## from this seat; nearer ones the camera hides) is on the line of sight
## within reach, the model at rest. Heads are eye_up over their seats and
## count within HEAD_R of the line.
func seat_head_ahead(ride_id: int, seat: int, eye_up: float, fwd: float, reach: float, skip: float) -> bool:
	var v: _ModelView = _rides.get(ride_id)
	if v == null or v.model == null or seat < 0 or seat >= v.model.seats.size():
		return false
	var mine: Dictionary = v.model.seats[seat]
	var xf: Transform3D = _rest_of(v, int(mine.get("part", -1))) * (mine.get("xf", Transform3D.IDENTITY) as Transform3D)
	var from: Vector3 = xf * Vector3(0.0, eye_up, -fwd)
	var dir: Vector3 = (xf.basis * Vector3.FORWARD).normalized()
	for j: int in v.model.seats.size():
		if j == seat:
			continue
		var o: Dictionary = v.model.seats[j]
		var other: Transform3D = _rest_of(v, int(o.get("part", -1))) * (o.get("xf", Transform3D.IDENTITY) as Transform3D)
		if other.origin.distance_to(xf.origin) < skip:
			continue
		var to_head: Vector3 = other * Vector3(0.0, eye_up, 0.0) - from
		var along: float = to_head.dot(dir)
		if along > 0.0 and along < reach and (to_head - dir * along).length() < HEAD_R:
			return true
	return false


func _seat_blocked_now(v: _ModelView, seat: int, eye_up: float, fwd: float, reach: float, shift: Vector3 = Vector3.ZERO) -> bool:
	if _faces_of != v.model.get_instance_id():
		_faces_of = v.model.get_instance_id()
		_faces.clear()
	var s: Dictionary = v.model.seats[seat]
	var part: int = int(s.get("part", -1))
	var xf: Transform3D = _rest_of(v, part) * (s.get("xf", Transform3D.IDENTITY) as Transform3D)
	# The seat's own part first, then the body and every other part.
	var order: Array[int] = [part]
	for k: int in range(-1, v.model.parts.size()):
		if k != part:
			order.append(k)
	# Three lines, the eye's and one either side: a post a hand's width off
	# the middle of the picture is in the face too. They run the way the
	# camera looks: the seat's own lean taken off (seat_lean()).
	var lean: Vector3 = (s.get("xf", Transform3D.IDENTITY) as Transform3D).basis.get_euler()
	var look: Basis = xf.basis * Basis.from_euler(Vector3(lean.x, 0.0, lean.z)).inverse()
	var eye: Vector3 = xf * (Vector3(0.0, eye_up, -fwd) + shift)
	for side: float in [0.0, -FACE_LINES_X, FACE_LINES_X]:
		var from: Vector3 = eye + look * Vector3(side, 0.0, 0.0)
		var to: Vector3 = from + look * Vector3(0.0, 0.0, -reach)
		for k: int in order:
			var mesh: Mesh = v.model.mesh if k < 0 else v.model.parts[k].get("mesh") as Mesh
			if mesh == null:
				continue
			var inv: Transform3D = _rest_of(v, k).affine_inverse()
			if _segment_hits(mesh, inv * from, inv * to):
				return true
	return false


## The triangles of a mesh, kept while the same model is asked about.
func _faces_for(mesh: Mesh) -> PackedVector3Array:
	var key: int = mesh.get_instance_id()
	if not _faces.has(key):
		_faces[key] = mesh.get_faces()
	return _faces[key]


## A part's place in model space at rest: its pivots up the parent chain.
## The body (-1) is the identity.
static func _rest_of(v: _ModelView, part: int) -> Transform3D:
	var chain: Transform3D = Transform3D.IDENTITY
	var k: int = part
	var guard: int = 0
	while k >= 0 and k < v.model.parts.size() and guard < 16:
		chain = (v.model.parts[k].get("pivot", Transform3D.IDENTITY) as Transform3D) * chain
		k = int(v.model.parts[k].get("parent", -1))
		guard += 1
	return chain


## True when the segment (in the mesh's space) meets one of its triangles.
func _segment_hits(mesh: Mesh, from: Vector3, to: Vector3) -> bool:
	var lo: Vector3 = from.min(to)
	var hi: Vector3 = from.max(to)
	var box: AABB = mesh.get_aabb().grow(0.01)
	if not box.intersects(AABB(lo, hi - lo).grow(0.01)):
		return false
	var f: PackedVector3Array = _faces_for(mesh)
	for t: int in range(0, f.size() - 2, 3):
		var a: Vector3 = f[t]
		var b: Vector3 = f[t + 1]
		var c: Vector3 = f[t + 2]
		if (a.x > hi.x and b.x > hi.x and c.x > hi.x) or (a.x < lo.x and b.x < lo.x and c.x < lo.x):
			continue
		if (a.z > hi.z and b.z > hi.z and c.z > hi.z) or (a.z < lo.z and b.z < lo.z and c.z < lo.z):
			continue
		if (a.y > hi.y and b.y > hi.y and c.y > hi.y) or (a.y < lo.y and b.y < lo.y and c.y < lo.y):
			continue
		if Geometry3D.segment_intersects_triangle(from, to, a, b, c) != null:
			return true
	return false


## For each seat of seat_transforms(), the boat it sits in on a boat hire
## ride (the "boat" index of its part or a part above it), or -1. Empty when
## the ride has no model here.
func seat_boats(ride_id: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var v: _ModelView = _rides.get(ride_id)
	if v == null or v.model == null:
		return out
	for seat: Dictionary in v.model.seats:
		var k: int = int(seat.get("part", -1))
		var boat: int = -1
		var guard: int = 0
		while k >= 0 and k < v.model.parts.size() and guard < 16:
			if v.model.parts[k].has("boat"):
				boat = int(v.model.parts[k]["boat"])
				break
			k = int(v.model.parts[k].get("parent", -1))
			guard += 1
		out.append(boat)
	return out


## Smoke over a broken ride. Its sign is drawn by BrokenSigns, at
## sign_point().
func _sign(v: _ModelView, broken: bool, t: float) -> void:
	if not broken:
		if v.sign != null:
			v.sign.visible = false
		return
	if v.sign == null:
		v.sign = Node3D.new()
		var aabb: AABB = v.bounds
		v.sign.position = Vector3(0, aabb.end.y + 2.0, 0)
		for k: int in 4:
			var puff: MeshInstance3D = MeshInstance3D.new()
			puff.mesh = _smoke_mesh
			puff.material_override = style.material_plain()
			puff.name = "Puff%d" % k
			v.sign.add_child(puff)
		v.node.add_child(v.sign)
	v.sign.visible = true
	for k: int in 4:
		var puff: Node3D = v.sign.get_child(k) as Node3D
		var p: float = fposmod(t * 0.5 + float(k) * 0.25, 1.0)
		puff.position = Vector3(sin(float(k) * 2.1) * 1.2, -2.4 + p * 3.5, cos(float(k) * 1.7) * 0.9)
		var s: float = (0.4 + p * 0.9) * 1.5
		puff.scale = Vector3(s, s, s) * (1.0 - p * 0.6)


## Where the sign over a broken ride stands (its foot), in the world: a
## little over the top of the model. INF for a ride not shown.
func sign_point(ride_id: int) -> Vector3:
	var v: _ModelView = _rides.get(ride_id)
	if v == null:
		return Vector3.INF
	return v.node.transform * Vector3(0.0, v.bounds.end.y + 1.5, 0.0)


func _make_smoke_mesh() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	kit.sphere(Vector3.ZERO, 0.5, style.color("slate"), 6, 4)
	return kit.build(false)


func _collect_lamps() -> void:
	_lamps_dirty = false
	lamp_points = PackedVector3Array()
	lamp_ride = PackedInt32Array()
	for list: Dictionary in [_rides, _stalls]:
		for id: int in list:
			var v: _ModelView = list[id]
			for p: Vector3 in v.model.lights:
				lamp_points.append(v.node.transform * p)
				lamp_ride.append(id if list == _rides else 0)
	# Stalls have one lamp each, so at night they looked dark next to rides
	# ringed with bulbs. A warm glow at the counter lights their fronts.
	for id: int in _stalls:
		var v: _ModelView = _stalls[id]
		lamp_points.append(v.node.transform * STALL_COUNTER_GLOW)
		lamp_ride.append(0)
		# A second counter is lit like the first.
		if v.extras_key == "hatch2":
			var xf: Variant = v.model.extras["hatch2"].get("server_xf")
			if xf is Transform3D:
				lamp_points.append(v.node.transform * ((xf as Transform3D) * Vector3(0.0, 1.3, 0.8)))
				lamp_ride.append(0)


## Ride or stall id under a world point, for picking: [kind, id] or [].
func find_at(p: Vector3) -> Array:
	for id: int in _rides:
		var v: _ModelView = _rides[id]
		var aabb: AABB = _world_aabb(v)
		if aabb.grow(0.3).has_point(p):
			return ["ride", id]
	for id: int in _stalls:
		var v: _ModelView = _stalls[id]
		if _world_aabb(v).grow(0.3).has_point(p):
			return ["stall", id]
	return []


## Each ride and stall box in world space: [kind, id, AABB].
func boxes() -> Array:
	var out: Array = []
	for id: int in _rides:
		out.append(["ride", id, _world_aabb(_rides[id])])
	for id: int in _stalls:
		out.append(["stall", id, _world_aabb(_stalls[id])])
	return out


## The ride's box in the park, its model at rest. Empty when not built.
func ride_box(ride_id: int) -> AABB:
	var v: _ModelView = _rides.get(ride_id)
	if v == null or v.model == null:
		return AABB()
	return _world_aabb(v)


func _world_aabb(v: _ModelView) -> AABB:
	var local: AABB = v.bounds
	return v.node.transform * local


static func _place_key(tile: Vector2i, z: int, rot: int) -> int:
	return ((tile.x * 1024 + tile.y) * 256 + z) * 4 + posmod(rot, 4)


## The model's box at rest with every part placed by its pivot chain.
static func _bounds(m: ModelResult) -> AABB:
	var box: AABB = m.mesh.get_aabb() if m.mesh != null else AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	for i: int in m.parts.size():
		var pm: Mesh = m.parts[i].get("mesh") as Mesh
		if pm == null:
			continue
		var xf: Transform3D = Transform3D.IDENTITY
		var k: int = i
		var guard: int = 0
		while k >= 0 and k < m.parts.size() and guard < 16:
			xf = (m.parts[k].get("pivot", Transform3D.IDENTITY) as Transform3D) * xf
			k = int(m.parts[k].get("parent", -1))
			guard += 1
		box = box.merge(xf * pm.get_aabb())
	return box


## Entrances and exits of every ride, flat or tracked.
func _sync_gates() -> void:
	var seen: Dictionary[int, bool] = {}
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		if ride == null:
			continue
		seen[id] = true
		# A ride with one station whose gates have not moved: nothing to do
		# (the full key below is only made when something may have changed).
		var held0: Array = _gates.get(id, [])
		if ride.platforms.is_empty() and held0.size() > 2 and held0[2] == [ride.entrance, ride.entrance_dir, ride.exit, ride.exit_dir, ride.base_z, park.world.ground_version, ride.train_look]:
			continue
		# Every station's gates: station 0's on the ride, the others' in
		# ride.platforms, at the height of their own platform.
		var stations: Array = [[ride.entrance, ride.entrance_dir, ride.exit, ride.exit_dir, ride.base_z]]
		for i: int in ride.platforms.size():
			var st: TrackStation = ride.platforms[i]
			var z: int = ride.track.station_ground(i + 1) if ride.track != null else ride.base_z
			stations.append([st.entrance, st.entrance_dir, st.exit, st.exit_dir, z])
		# The plinths' masonry follows the station style, which follows the
		# train look.
		var key: PackedInt32Array = PackedInt32Array([_station_style(ride).hash()])
		for g: Array in stations:
			key.append_array([(g[0] as Vector2i).x, (g[0] as Vector2i).y, int(g[1]), (g[2] as Vector2i).x, (g[2] as Vector2i).y, int(g[3]), int(g[4])])
			# The ground under each gate: its plinth follows it.
			for t: Vector2i in [g[0] as Vector2i, g[2] as Vector2i]:
				if t.x >= 0:
					key.append_array([park.world.corner(t.x, t.y), park.world.corner(t.x + 1, t.y), park.world.corner(t.x, t.y + 1), park.world.corner(t.x + 1, t.y + 1)])
		var held: Array = _gates.get(id, [])
		if not held.is_empty() and held[0] == key:
			# Nothing under this ride's gates changed: the quick key catches
			# up, so the full key is not made again every frame.
			held[2] = [ride.entrance, ride.entrance_dir, ride.exit, ride.exit_dir, ride.base_z, park.world.ground_version, ride.train_look]
			continue
		if not held.is_empty():
			(held[1] as Node3D).queue_free()
		var node: Node3D = Node3D.new()
		node.name = "Gates_%d" % id
		add_child(node)
		var cast_v: PackedVector3Array = PackedVector3Array()
		var cast_n: PackedVector3Array = PackedVector3Array()
		# All of a ride's plinths in one mesh, in the masonry of its station.
		var plinths: MeshKit = MeshKit.new()
		var plinth_cols: Array[Color] = StationStyles.plinth_colors(_station_style(ride))
		for g: Array in stations:
			for which: int in 2:
				var tile: Vector2i = g[0 if which == 0 else 2]
				if tile.x < 0:
					continue
				var dir: int = g[1 if which == 0 else 3]
				var mi: MeshInstance3D = MeshInstance3D.new()
				var mesh_ix: int = GateMesh.look_index(str(ride.def.model_params.get("gate_look", ""))) * 2 + which if ride.def != null else which
				mi.mesh = _gate_meshes[mesh_ix]
				mi.material_override = style.material()
				var c: Vector3 = Vector3(tile.x * World.TILE + 2.0, float(g[4]), tile.y * World.TILE + 2.0)
				mi.transform = Transform3D(Basis(Vector3.UP, facing_yaw(dir)), c)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(mi)
				cast_v.append_array(mi.transform * (_gate_casters[mesh_ix][0] as PackedVector3Array))
				cast_n.append_array(Transform3D(mi.transform.basis, Vector3.ZERO) * (_gate_casters[mesh_ix][1] as PackedVector3Array))
				_gate_plinth(plinths, tile, c, plinth_cols)
				var legs: ArrayMesh = _gate_legs(c)
				if legs != null:
					var lmi: MeshInstance3D = MeshInstance3D.new()
					lmi.mesh = legs
					lmi.material_override = style.material()
					node.add_child(lmi)
		if plinths.size() > 0:
			var pmi: MeshInstance3D = MeshInstance3D.new()
			pmi.name = "Plinths"
			pmi.mesh = plinths.build()
			pmi.material_override = style.material()
			node.add_child(pmi)
		if not cast_v.is_empty():
			# Under the first gate, undoing its place, so the node holds
			# only the gates.
			var first: MeshInstance3D = node.get_child(0) as MeshInstance3D
			var caster: MeshInstance3D = MeshInstance3D.new()
			caster.name = "Shadow"
			caster.mesh = MeshFar.lists_mesh(cast_v, cast_n)
			caster.material_override = style.material()
			caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			caster.transform = first.transform.affine_inverse()
			first.add_child(caster)
		_gates[id] = [key, node, [ride.entrance, ride.entrance_dir, ride.exit, ride.exit_dir, ride.base_z, park.world.ground_version, ride.train_look]]
		_far_static_dirty = true
		node.visible = _level != 2
		_gates_dirty = true
	for id: int in _gates.keys():
		if not seen.has(id):
			(_gates[id][1] as Node3D).queue_free()
			_gates.erase(id)
			_far_static_dirty = true
			_gates_dirty = true
	if _gates_dirty and _level == 2:
		_show_gates()
