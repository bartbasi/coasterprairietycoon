# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ParkView
extends Node3D
## Draws one park. Reads the simulation and never changes it (ARCHITECTURE 10).
## Sub views: terrain (with water, map edge and land fence), paths, scenery,
## track, rides and stalls, crowd, ghosts, lighting, weather, the camera rig, and
## floating money text. The node must stay at the world origin: the crowd
## shader works in world space.

const ModelCache = preload("res://src/render/model_cache.gd")
const ModelWarm = preload("res://src/render/model_warm.gd")
## Milliseconds of a frame the opening gives the model builds
## (warm_step()); the card still moves every frame.
const WARM_SLICE_MS: float = 15.0
const WARM_SHORT_MS: float = 3.0
## Milliseconds of a frame the opening gives settle_step(). One setup may run
## over it; the steps are cut so none is much more.
const SETTLE_MS: float = 12.0
const TerrainView = preload("res://src/render/terrain_view.gd")
const PathView = preload("res://src/render/path_view.gd")
const SceneryView = preload("res://src/render/scenery_view.gd")
const TrackView = preload("res://src/render/track_view.gd")
const RideView = preload("res://src/render/ride_view.gd")
const SpecialBoardView = preload("res://src/render/special_board_view.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")
const GhostView = preload("res://src/render/ghost_view.gd")
const TrackSpan = preload("res://src/render/track_span.gd")
const PieceMark = preload("res://src/render/piece_mark.gd")
const LightingView = preload("res://src/render/lighting_view.gd")
const WeatherView = preload("res://src/render/weather_view.gd")
const RideCamera = preload("res://src/render/ride_camera.gd")
const NightLights = preload("res://src/render/night_lights.gd")
const FireworksView = preload("res://src/render/fireworks_view.gd")
const CelebrateView = preload("res://src/render/celebrate_view.gd")
const ViewQuality = preload("res://src/render/view_quality.gd")
const GardenView = preload("res://src/render/garden_view.gd")
const UndergroundView = preload("res://src/render/underground_view.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const OverlayView = preload("res://src/render/overlay_view.gd")
## The six cue colors of DESIGN 19.2 (Fireworks.COLORS), in sRGB.
const FIREWORK_COLORS: Dictionary = {
	"red": Color("ff2438"), "gold": Color("ffb21a"), "green": Color("22f060"),
	"blue": Color("2a8cff"), "violet": Color("a24cff"), "white": Color("fff4e0"),
}

## The ride view ended by itself: "gone", "closed", "broken" or "train"
## (see RideCamera.update). Not sent for stop_ride_view().
signal ride_view_ended(reason: String)
## A scenery item reacted to a tap (FEATURES F11): its id, the reaction
## (SceneryView.reaction_of()) and where it stands, for the sound.
signal scenery_poked(id: int, reaction: String, at: Vector3)

## The lamp front at dusk (_update_lamp_front()): ticks after dusk begins
## before the first lamps come on, and ticks the front takes to cross the
## park.
const LAMP_FRONT_DELAY: float = 150.0
const LAMP_FRONT_TICKS: float = 300.0

## The crowd draws its close up figures while riding.
const RIDE_CROWD_ZOOM: float = 64.0

const MONEY_LABELS: int = 16
## Real seconds a money pop up lasts.
const MONEY_S: float = 1.4
## A floating money word fades in over this long, in seconds.
const MONEY_IN_S: float = 0.1
## Pop up text height (em) in dp, a little above the HUD text size.
const MONEY_EM_DP: float = 22.0
const MONEY_FONT: int = 64
## Guests and staff are picked within this many dp of the touch, which makes
## a 48 dp target. Closer than PICK_FIGURE_SURE_DP they win over a ride or
## stall under the finger. Farther out the ride or stall wins.
const PICK_FIGURE_DP: float = 24.0
const PICK_FIGURE_SURE_DP: float = 9.0

var park: Park
var style: ModelStyle = ModelStyle.new()

var terrain: TerrainView
var paths: PathView
var scenery: SceneryView
var tracks: TrackView
var rides: RideView
var crowd: CrowdView
var ghosts: GhostView
## The pieces chosen for Cut out, drawn over the track (show_track_span()).
var track_span: TrackSpan
## The piece the track builder has selected, drawn over everything
## (show_piece()).
var piece_mark: PieceMark
## True while models the opening started (ModelWarm) still build for this
## park: update_view() takes them in.
var _took_warm: bool = false
## True: the next show_park() leaves its setups for settle_step(), which the
## opening calls behind its card a slice of each frame. Set by the opening,
## used once.
static var stage_next: bool = false
## False: show_park() always sets up at once (benches comparing the two).
static var allow_stage: bool = true
## Setups show_park() left for settle_step(), in order.
var _steps: Array[Callable] = []
## True until settle_step() has made every ride and stall view.
var _settling: bool = false
## A quality level asked for while the setups wait, put in place after them.
var _quality_wanted: int = -1
## ModelWarm.built when settle_step() last made rides.
var _warm_seen: int = -1
var lighting: LightingView
var weather: WeatherView
## Birds, butterflies and a balloon by day.
var life: LifeView
var night_lights: NightLights
## Draws fireworks; the show calls fireworks.launch() (see fireworks_view.gd).
var fireworks: FireworksView
## The win moment; celebrate() starts it.
var celebration: CelebrateView
## Grass length, garden bed looks and handymen's garden tools.
var gardens: GardenView
## The spray of misters on hot days (FEATURES F10).
var mist: MistView
## The chalkboard of today's special.
var specials: SpecialBoardView
## The signs over broken rides and coasters (_show_broken()).
var broken_signs: BrokenSigns
const BrokenSigns = preload("res://src/render/broken_signs.gd")
## Tunnel mouths, tunnels and the underground view (DESIGN 5.9 and 22.1).
var underground: UndergroundView
## Shadow range and the Graphics setting; set_quality() picks the level.
var quality: ViewQuality
## The views overlays and ride heights (set_overlay(), set_heights_view()).
var overlays: OverlayView
## False loads everything on the main thread, as before the worker threads.
## For tests/render/map_capture.gd, to prove both give the same picture.
static var load_on_threads: bool = true
var _rig: CameraRig
var _models: ModelCache
var _fraction: float = 0.0
var _money: Array[Label3D] = []
var _money_age: PackedFloat32Array = PackedFloat32Array()
var _money_next: int = 0
## Floating money words shown, and skipped because every slot was busy (for tests).
var money_started: int = 0
var money_skipped: int = 0
var _rider_xfs: Array[Transform3D] = []
var _rider_looks: PackedInt32Array = PackedInt32Array()
var _money_clock: int = 0
var _ride_cam: RideCamera
## Seeing inside: the button's switch, the build point of the ghost a tool
## shows (Vector3.INF when none) and when the ghost was last cleared (msec).
var _see_inside: bool = false
var _tool_point: Vector3 = Vector3.INF
var _tool_cleared: int = -100000
## Seeing inside near a tool's build point: meters round it.
const SEE_INSIDE_RADIUS: float = 24.0
## A tool clears its ghost and shows the next one: the cut holds this long
## in between, so it never blinks.
const SEE_INSIDE_HOLD_MS: int = 150


func _init() -> void:
	_rig = CameraRig.new()
	_rig.name = "CameraRig"
	add_child(_rig)
	_ride_cam = RideCamera.new()
	_ride_cam.name = "RideCamera"
	add_child(_ride_cam)
	lighting = LightingView.new()
	lighting.name = "Lighting"
	add_child(lighting)
	lighting.setup()
	quality = ViewQuality.new()
	quality.name = "Quality"
	add_child(quality)
	overlays = OverlayView.new()
	overlays.name = "Overlays"
	add_child(overlays)


## Builds every sub view for a park.
## No model build started for the ghost runs on after the park view goes
## (also when it was never in the tree, as in tests).
func _exit_tree() -> void:
	_finish_builds()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_finish_builds()


## Ends the builds started for this view: the ghost's, and the opening's
## (ModelWarm) once this park took them over. A warm for a park still being
## read is not this view's and runs on.
func _finish_builds() -> void:
	ModelCache.finish_all()
	if _took_warm and ModelWarm.handed():
		ModelWarm.finish()


## The models of a saved park build while its save is read (ModelWarm):
## the opening hands each report of LoadJob.take_early() here.
static func warm_models(early: Array, defs: DefLibrary) -> void:
	ModelWarm.start(early, defs)


## Once a frame while a saved park opens: takes in finished models and starts
## more, for a slice of the frame (WARM_SLICE_MS, or a short one while the
## park's setups need the frame), fewer at once while the save is still being
## read, so the reading keeps its share. True when all are built.
static func warm_step(reading: bool, short: bool = false) -> bool:
	var slice: float = WARM_SHORT_MS if short else WARM_SLICE_MS
	if reading or short:
		return ModelWarm.pump(ModelWarm.most_while_reading(), slice)
	return ModelWarm.pump(ModelWarm.most_after(), slice)


## What the models of an opening wait for, for its log line: 1 a ride pack,
## 2 their building, 0 nothing.
static func warm_waits() -> int:
	if ModelWarm.waiting_for_packs():
		return 1
	return 2 if ModelWarm.busy() else 0


## The ride packs of the park behind Continue load first on the menus.
static func packs_first(model_ids: Array) -> void:
	ModelWarm.packs_first(model_ids)


## The save did not load: the models built for it go.
static func warm_drop() -> void:
	ModelWarm.drop()


## Runs the opening's work behind the card, about budget_ms of it per call
## (once a frame): first the setups show_park() left (stage_next), one or
## more a call, then the first frames, making the ride and stall views a
## few at a time. True when what the camera sees is complete: the card may
## go. Far and shadow copies of scenery and the ground cover go on after,
## over later frames, as they always did.
func settle_step(budget_ms: float) -> bool:
	if park == null:
		return true
	var until: int = Time.get_ticks_usec() + int(budget_ms * 1000.0)
	while not _steps.is_empty():
		var step: Callable = _steps.pop_front()
		step.call()
		if Time.get_ticks_usec() >= until:
			return false
	# Models still coming from the opening (ModelWarm) are waited for too:
	# each frame takes in the finished ones and makes their rides.
	if not _settling and not _took_warm:
		visible = true
		return true
	# A frame makes rides when a model came in since the last one, or when
	# rides were left over: rides whose models still build wait (ride_view).
	if not _settling and ModelWarm.built == _warm_seen:
		return false
	_warm_seen = ModelWarm.built
	rides.make_until_usec = maxi(until, Time.get_ticks_usec() + 1000)
	update_view(_fraction, [] as Array[Dictionary], 0.0)
	rides.make_until_usec = 0
	_settling = rides.makes_left
	if _settling or _took_warm:
		return false
	_track_rides = park.rides.ids.size()
	_refresh_lamps()
	visible = true
	return true


## True while setups show_park() left still wait for settle_step().
func has_setups() -> bool:
	return not _steps.is_empty()


## True while show_park()'s setups or the first frames still wait for
## settle_step().
func settling() -> bool:
	return not _steps.is_empty() or _settling


## Runs every setup still waiting at once (a frame that comes before the
## opening is done, or a caller that needs the whole park now).
func _settle_now() -> void:
	while not _steps.is_empty():
		var step: Callable = _steps.pop_front()
		step.call()
	_settling = false
	visible = true


func show_park(shown: Park) -> void:
	var t0: int = Time.get_ticks_usec()
	stop_ride_view(false)
	park = shown
	_light_steps.clear()
	_track_shown.clear()
	for v: Node in [terrain, paths, scenery, tracks, rides, crowd, ghosts, track_span, piece_mark, weather, night_lights, fireworks, gardens, underground, mist, specials, broken_signs]:
		if v != null:
			v.queue_free()
	_models = ModelCache.new(style)
	terrain = TerrainView.new()
	terrain.name = "Terrain"
	add_child(terrain)
	paths = PathView.new()
	paths.name = "Paths"
	add_child(paths)
	scenery = SceneryView.new()
	scenery.name = "Scenery"
	add_child(scenery)
	tracks = TrackView.new()
	tracks.name = "Tracks"
	add_child(tracks)
	rides = RideView.new()
	rides.name = "Rides"
	add_child(rides)
	crowd = CrowdView.new()
	crowd.name = "Crowd"
	add_child(crowd)
	ghosts = GhostView.new()
	ghosts.name = "Ghosts"
	add_child(ghosts)
	track_span = TrackSpan.new()
	track_span.style = style
	add_child(track_span)
	piece_mark = PieceMark.new()
	add_child(piece_mark)
	weather = WeatherView.new()
	weather.name = "Weather"
	add_child(weather)
	night_lights = NightLights.new()
	night_lights.name = "NightLights"
	add_child(night_lights)
	if life != null:
		life.queue_free()
	life = LifeView.new()
	life.name = "Life"
	add_child(life)
	fireworks = FireworksView.new()
	fireworks.name = "Fireworks"
	add_child(fireworks)
	gardens = GardenView.new()
	gardens.name = "Gardens"
	add_child(gardens)
	mist = MistView.new()
	add_child(mist)
	specials = SpecialBoardView.new()
	specials.name = "Specials"
	add_child(specials)
	broken_signs = BrokenSigns.new()
	add_child(broken_signs)
	underground = UndergroundView.new()
	underground.name = "Underground"
	add_child(underground)
	if celebration != null:
		celebration.queue_free()
	celebration = CelebrateView.new()
	celebration.name = "Celebration"
	add_child(celebration)
	celebration.setup(style)
	celebration.launch = func(kind: String, col: Color, pos: Vector3, size: float, seed_value: int, tick: int) -> void: fireworks.launch(kind, col, Color.WHITE, pos, size, seed_value, tick)
	var w: World = park.world
	# The views build everything now, so drop the marks made while loading.
	for layer: int in World.LAYER_COUNT:
		w.take_dirty_chunks(layer)
	t0 = OpenProfile.lap("make the views", t0)
	var sd: ScenarioDef = park.scenario.def if park.scenario != null else null
	terrain.set_land(sd.climate if sd != null else "", sd.id if sd != null else "")
	OpenProfile.lap("land look", t0)
	# Ride, stall and track models build on worker threads while the views
	# below set up; they are waited for at the end, before the park moves on.
	var t: int = Time.get_ticks_usec()
	if load_on_threads:
		rides.prepare(park, style, _models)
		tracks.prepare(park)
	paths.threaded = load_on_threads
	t = OpenProfile.lap("models started", t)
	# Models still building from the opening (ModelWarm) are this park's now:
	# the ride view shows each when it is ready.
	_took_warm = ModelWarm.busy()
	ModelWarm.handed_over()
	# Each setup is timed for tests/render/open_bench.gd (costs nothing else).
	var steps: Array[Callable] = [_setup_terrain, _setup_paths, _setup_scenery, _setup_tracks_rides, _setup_crowd, _setup_others, _setup_gardens, _finish_terrain, _finish_paths, _finish_models, _setup_rest]
	_steps.clear()
	_quality_wanted = -1
	if stage_next and allow_stage:
		# Opened behind the card: the setups run over the next frames
		# (settle_step()). Overlays first, so the screen may set them now.
		stage_next = false
		overlays.setup(park, _rig)
		_steps = steps
		_settling = true
		# Not drawn until it is whole: the frames go to the setups, and the
		# card covers the screen meanwhile.
		visible = false
		return
	stage_next = false
	_settling = false
	for step: Callable in steps:
		step.call()


func _setup_terrain() -> void:
	var t: int = Time.get_ticks_usec()
	terrain.setup(park.world, style)
	# Before the figures, which take the underground textures with the night.
	underground.setup(park, style)
	OpenProfile.lap("setup terrain", t)


func _setup_paths() -> void:
	var t: int = Time.get_ticks_usec()
	paths.setup(park, style, _models)
	OpenProfile.lap("setup paths", t)


func _setup_scenery() -> void:
	var t: int = Time.get_ticks_usec()
	# The season first, so blossom trees are built as they look today and the
	# first frame does not draw them again.
	terrain.update_season(park.clock)
	scenery.bloom = terrain.in_bloom
	scenery.flowers = terrain.in_flower
	scenery.setup(park, style, _models)
	OpenProfile.lap("setup scenery", t)


func _setup_tracks_rides() -> void:
	var t: int = Time.get_ticks_usec()
	tracks.setup(park, style, _models)
	rides.setup(park, style, _models)
	OpenProfile.lap("setup tracks and rides", t)


func _setup_crowd() -> void:
	var t: int = Time.get_ticks_usec()
	crowd.setup(park, style)
	OpenProfile.lap("setup crowd", t)


func _setup_others() -> void:
	var t: int = Time.get_ticks_usec()
	ghosts.setup(park, style, _models, tracks, paths)
	weather.setup(park, lighting)
	night_lights.setup(park)
	life.setup(park, style)
	fireworks.setup()
	OpenProfile.lap("setup ghosts, weather, lights, fireworks", t)


func _setup_gardens() -> void:
	var t: int = Time.get_ticks_usec()
	gardens.setup(park, style, terrain.cover_root())
	specials.setup(park, style)
	OpenProfile.lap("setup gardens", t)


# The land and the models built on worker threads while the views above set
# up.
func _finish_terrain() -> void:
	var t: int = Time.get_ticks_usec()
	terrain.finish_chunks()
	OpenProfile.lap("finish: terrain chunks", t)


func _finish_paths() -> void:
	var t: int = Time.get_ticks_usec()
	paths.finish_prepared()
	OpenProfile.lap("finish: paths", t)


func _finish_models() -> void:
	var t: int = Time.get_ticks_usec()
	rides.finish_prepared(_models)
	t = OpenProfile.lap("finish: rides and stalls", t)
	tracks.finish_prepared()
	OpenProfile.lap("finish: tracks", t)


func _setup_rest() -> void:
	var t: int = Time.get_ticks_usec()
	var w: World = park.world
	fireworks.ground = func(x: float, z: float) -> float: return w.ground_at(x, z)
	# Loaded in the middle of a show: put the last few seconds of bursts back.
	var fw: Fireworks = park.day_night.fireworks
	if fw.is_running(park.clock.tick):
		for launch: Dictionary in fw.launches(park, fw.run_slot, fw.run_start, park.clock.tick - 6 * SimClock.TICKS_PER_SECOND, park.clock.tick):
			_launch_firework(launch)
	_rig.set_map_size(Vector2i(w.width, w.height))
	if _rig.focus == Vector3.ZERO:
		var gate: Vector3 = Vector3(w.gate_tile.x * World.TILE + 2.0, 0.0, w.gate_tile.y * World.TILE + 2.0)
		if not w.in_map(w.gate_tile):
			gate = Vector3(w.width * World.TILE * 0.5, 0.0, w.height * World.TILE * 0.5)
		gate.y = w.ground_at(gate.x, gate.z)
		_rig.focus_on(gate, true)
	_make_money_labels()
	_refresh_lamps()
	quality.setup(self)
	if _quality_wanted >= 0:
		quality.set_level(_quality_wanted)
		_quality_wanted = -1
	overlays.setup(park, _rig)
	OpenProfile.lap("setup the rest", t)


## The light cycle's darkness last given to the lighting (DESIGN 16.6). A
## capture that calls set_night() by hand keeps its value while the cycle
## stands still, as it does all through the day.
var _cycle_dark: float = 0.0
## Track light points: meters apart and the most per ride.
## Where in the day cycle (ticks) the light starts to turn golden, and how
## long the pink morning light lingers after the dawn.
const GOLD_FROM: float = 5700.0
const GOLD_AFTER_DAWN: float = 400.0
const TRACK_LIGHT_STEP: float = 8.0
const TRACK_LIGHT_MAX: int = 48
## What the track lights were built for: a sum of track versions, and the
## ride count.
var _track_sig: int = 0
## Each ride's track light step (_track_lights()).
var _light_steps: Dictionary[int, float] = {}
## How many of each coaster's track lights are in the light map now. They
## go out a few at a time when it closes or breaks and come back the same
## way when it opens or starts a test, so the light map is only ever made
## again in small parts (LightingView.set_lamps()).
var _track_shown: Dictionary[int, int] = {}
## What is left of TRACK_LIGHTS_A_STEP in this gathering (_refresh_lamps()).
var _lights_budget: int = 0
## How close to the ride camera's eye its own station thins out to nothing
## (it starts at 40 percent of this).
const STATION_NEAR_M: float = 3.2
## Most track lights that come or go in one gathering, over all coasters
## (under LightingView.LIGHTS_PARTIAL_MOST).
const TRACK_LIGHTS_A_STEP: int = 20
## Which coasters were lit when the track lights were gathered, and whether
## some still have lights to put out or back.
var _track_lit_sig: int = 0
var _track_easing: bool = false
## The land version the park map on the ground was made for.
var _land_for: int = -1
var _track_rides: int = 0
## True while the show editor's preview holds the sky clock (hold_sky).
var _sky_held: bool = false


## Called by the shell each frame after the ticks. fraction is how far the
## clock is into the next tick, 0 to 1. paused views still draw.
func update_view(fraction: float, events: Array[Dictionary], delta: float) -> void:
	if park == null:
		return
	if not _steps.is_empty():
		_settle_now()
	if rides.make_until_usec == 0:
		_settling = false
	_fraction = fraction
	# Each step timed when a bench turns OpenProfile on ("frame: ...").
	var t: int = Time.get_ticks_usec()
	if _took_warm:
		_took_warm = not ModelWarm.step(ModelWarm.most_after())
		t = OpenProfile.lap("frame: models from the opening", t)
	# Day and night follow the tick. Uniforms change only when the cycle has
	# moved by 1/256 or reached full day or night, so day and night cost
	# nothing. The camera rig's reduce motion stretches dusk and dawn.
	var dark: float = DayNight.darkness(park.clock.tick, fraction, _rig.reduce_motion)
	var gold: float = golden_at(park.clock.tick, fraction)
	var gold_moved: bool = absf(gold - ModelStyle.golden()) >= 1.0 / 128.0 or (gold != ModelStyle.golden() and (gold == 0.0 or gold == 1.0))
	if gold_moved:
		ModelStyle.set_golden(gold)
	if gold_moved or absf(dark - _cycle_dark) >= 1.0 / 256.0 or (dark != _cycle_dark and (dark == 0.0 or dark == 1.0)):
		_cycle_dark = dark
		set_night(dark)
	_update_lamp_front(fraction)
	if track_span != null and track_span.visible and _rig != null:
		track_span.set_px_per_m(_rig.px_per_meter())
	if piece_mark != null and piece_mark.visible and _rig != null:
		piece_mark.update_frame(_rig.px_per_dp / maxf(_rig.px_per_meter(), 0.001), _rig.camera(), delta)
	t = OpenProfile.lap("frame: day and night", t)
	var w: World = park.world
	var lamps_changed: bool = false
	var dirty_terrain: Array[Vector2i] = w.take_dirty_chunks(World.LAYER_TERRAIN)
	if not dirty_terrain.is_empty():
		terrain.rebuild_world_chunks(dirty_terrain)
	var dirty_paths: Array[Vector2i] = w.take_dirty_chunks(World.LAYER_PATHS)
	# Terrain under a raised path changes its supports.
	dirty_paths.append_array(dirty_terrain)
	if not dirty_paths.is_empty():
		# Litter alone marks a path chunk; the light map is rebuilt only when
		# the lamps themselves moved (it costs tens of milliseconds).
		var path_lamps: Vector4 = _lamp_sum(paths.lamp_points)
		paths.rebuild_world_chunks(dirty_paths)
		lamps_changed = _lamps_moved(_lamp_sum(paths.lamp_points), path_lamps)
		# The crowd's bin boxes and the tunnels look only at these chunks.
		var tw: int = Time.get_ticks_usec()
		crowd.world_changed(dirty_paths)
		tw = OpenProfile.lap("edit: crowd boxes", tw)
		underground.world_changed(dirty_paths)
		OpenProfile.lap("edit: underground keys", tw)
	var dirty_scenery: Array[Vector2i] = w.take_dirty_chunks(World.LAYER_SCENERY)
	var ts: int = Time.get_ticks_usec()
	gardens.update_view(fraction)
	for c: Vector2i in gardens.take_changed_chunks():
		if not dirty_scenery.has(c):
			dirty_scenery.append(c)
	ts = OpenProfile.lap("edit: gardens", ts)
	if not dirty_scenery.is_empty():
		var scenery_lamps: Vector4 = _lamp_sum(scenery.lamp_points)
		scenery.rebuild_world_chunks(dirty_scenery)
		lamps_changed = lamps_changed or _lamps_moved(_lamp_sum(scenery.lamp_points), scenery_lamps)
	ts = OpenProfile.lap("edit: scenery", ts)
	if not dirty_paths.is_empty() or not dirty_scenery.is_empty():
		weather.refresh_mask(dirty_paths + dirty_scenery)
	OpenProfile.lap("edit: weather mask", ts)
	t = OpenProfile.lap("frame: world changes and gardens", t)
	paths.update_litter()
	t = OpenProfile.lap("frame: litter", t)
	mist.update_view(paths.mist_points, paths.mist_version, park.weather.temperature)
	terrain.update_season(park.clock)
	scenery.set_bloom(terrain.in_bloom, terrain.in_flower)
	t = OpenProfile.lap("frame: mist and season", t)
	_rider_xfs.clear()
	_rider_looks.resize(0)
	tracks.frame_dt = delta
	rides.frame_dt = delta
	tracks.update_view(fraction, _rider_xfs, _rider_looks)
	t = OpenProfile.lap("frame: tracks", t)
	var ride_lamps: int = rides.lamp_points.size()
	rides.update_view(fraction, _rider_xfs, _rider_looks)
	specials.update_view()
	_show_broken()
	if rides.lamp_points.size() != ride_lamps:
		lamps_changed = true
	t = OpenProfile.lap("frame: rides and stalls", t)
	if _ride_cam.active:
		_update_ride_view(fraction, delta)
	elif _ride_cam.leaving and _ride_cam.update_leave(delta, _rig.camera(), _rig.focus):
		_rig.camera().current = true
	crowd.update_view(fraction, RIDE_CROWD_ZOOM if _ride_cam.active else _rig.zoom_dp)
	crowd.set_riders(_rider_xfs, _rider_looks)
	t = OpenProfile.lap("frame: crowd", t)
	if not lamps_changed and park.rides.ids.size() != _track_rides:
		lamps_changed = true
	if not lamps_changed and Engine.get_process_frames() % 30 == 0 and _track_sig_now() != _track_sig:
		lamps_changed = true
	if not lamps_changed and (_track_easing or _track_lit_now() != _track_lit_sig):
		lamps_changed = true
	if park.world.land_version != _land_for:
		_refresh_land_map()
	# While the opening makes ride views a few a frame (settle_step()), the
	# lamps are gathered once at its end.
	if lamps_changed and rides.make_until_usec == 0:
		_track_rides = park.rides.ids.size()
		_refresh_lamps()
	t = OpenProfile.lap("frame: lamps changed and land map", t)
	# The first lamps (coaster bulbs, string lights) come on in the golden
	# hour before dusk.
	night_lights.update_view(maxf(lighting.night(), (0.0 if ModelStyle.dawn() else ModelStyle.golden() * 0.3)), ModelStyle.motion())
	t = OpenProfile.lap("frame: night lights", t)
	life.update_view(delta, _rig.focus, lighting.night(), maxf(weather.rain, weather.snowfall), ModelStyle.motion())
	t = OpenProfile.lap("frame: life", t)
	if not _sky_held:
		fireworks.update_view(park.clock.tick, fraction, ModelStyle.motion())
	for e: Dictionary in events:
		if str(e.get("kind", "")) == "fireworks.cue":
			_launch_firework(e.get("data", {}) as Dictionary)
	t = OpenProfile.lap("frame: fireworks", t)
	_events(events)
	_age_money(delta)
	celebration.update(delta, park.clock.tick)
	quality.update(delta, _ride_cam.active)
	t = OpenProfile.lap("frame: events, money, party, quality", t)
	_update_see_inside()
	t = OpenProfile.lap("frame: see inside", t)
	overlays.update_view(fraction, delta, lighting.night(), _ride_cam.active)
	t = OpenProfile.lap("frame: overlays", t)
	var game_s: float = (float(park.clock.tick) + fraction) / float(SimClock.TICKS_PER_SECOND)
	var eye: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var riding: bool = eye != null and eye.projection == Camera3D.PROJECTION_PERSPECTIVE
	var below: bool = underground.update_view(_rig.focus, riding, eye.global_position if riding else Vector3.INF, quality.low)
	# No rain, snow or wind streaks in front of the eye under the ground or
	# under its own station's roof.
	weather.sheltered = below or _eye_under_station()
	_ride_cam.fx.sheltered = weather.sheltered
	if underground.take_shader_change():
		crowd.refresh_night()
	t = OpenProfile.lap("frame: underground", t)
	if eye != null and eye.projection == Camera3D.PROJECTION_PERSPECTIVE:
		# Riding: the weather falls around the rider's eye, at a fixed size.
		weather.update_view(delta, game_s, eye.global_position, 24.0, 60.0)
	else:
		var cam: Camera3D = _rig.camera()
		weather.update_view(delta, game_s, _rig.focus, cam.size if cam != null else 40.0, _rig.px_per_meter())
	OpenProfile.lap("frame: weather", t)


## The sum and count of lamp points, which does not care about their
## order: a rebuilt chunk puts the same lamps back in another order. A lamp
## added, taken away or moved changes it.
static func _lamp_sum(points: PackedVector3Array) -> Vector4:
	# Summed in 64 bit floats, so the order of the points hardly matters.
	var x: float = 0.0
	var y: float = 0.0
	var z: float = 0.0
	for p: Vector3 in points:
		x += p.x
		y += p.y
		z += p.z
	return Vector4(x, y, z, float(points.size()))


## True when two lamp sums differ by more than a rounding error. The margin
## is fixed, not a share of the sum: the sum grows with the park, and a
## share of it missed a lamp moved a tile in a big park.
static func _lamps_moved(a: Vector4, b: Vector4) -> bool:
	var d: Vector4 = (a - b).abs()
	return maxf(maxf(d.x, d.y), maxf(d.z, d.w)) > 0.5


func camera() -> CameraRig:
	return _rig


## The Graphics setting: ViewQuality.Level AUTO, HIGH or LOW.
func set_quality(level: int) -> void:
	if not _steps.is_empty():
		_quality_wanted = level
		return
	quality.set_level(level)


## The win moment over what the camera sees: confetti, balloons from the
## gate, a gleam over the gate and a few small bursts. It ends by itself
## after a few seconds and plays even while the game is paused.
func celebrate() -> void:
	if park == null:
		return
	var w: World = park.world
	var gate: Vector3 = Vector3(w.gate_tile.x * World.TILE + 2.0, 0.0, w.gate_tile.y * World.TILE + 2.0)
	if not w.in_map(w.gate_tile):
		gate = _rig.focus
	gate.y = w.ground_at(gate.x, gate.z)
	var cam: Camera3D = _rig.camera()
	celebration.start(_rig.focus, cam.size if cam != null else 40.0, gate, ModelStyle.motion())


# Ride camera ------------------------------------------------------------------

## True when a ride can be ridden now (open or testing, with a train or seats).
func can_ride(ride_id: int) -> bool:
	return RideCamera.can_ride(park, rides, ride_id)


## Switches to the perspective ride camera in a rider's seat. seat 0 is the
## front seat of the first train; on a tracked ride seat n is car n % cars of
## train n / cars. The park camera is left exactly as it was. Set
## ride_camera().reduce_motion from the setting first. Returns false when
## the ride cannot be ridden.
func start_ride_view(ride_id: int, seat: int = 0) -> bool:
	if park == null:
		return false
	_ride_cam.set_lights(park, paths.lamp_points + scenery.lamp_points + rides.lamp_points)
	_ride_cam.set_ground(park.world, terrain)
	rides.ridden_id = ride_id
	if not _ride_cam.start(park, rides, lighting, ride_id, seat, _rig.camera(), _rig.focus):
		rides.ridden_id = 0
		return false
	_rig.camera().current = false
	_hide_money()
	return true


## Back to the park camera, at the zoom, turn and place it had before. With
## soft the view swoops back up to it over the next frames (or comes up from
## dark with reduce motion); is_riding() is false at once either way.
func stop_ride_view(soft: bool = true) -> void:
	_end_ride(soft, true)


func _end_ride(soft: bool, swoop: bool) -> void:
	if not soft and _ride_cam.leaving:
		_ride_cam.finish_leave()
		_rig.camera().current = true
	if not _ride_cam.active:
		return
	_ride_cam.stop(_rig.camera() if soft else null, swoop)
	tracks.set_eye_car(0, 0, 0, null, null, 0.0)
	tracks.set_near_station(0)
	rides.ridden_id = 0
	crowd.set_wave(Vector3.ZERO, 0.0)
	if not _ride_cam.leaving:
		_rig.camera().current = true


func is_riding() -> bool:
	return _ride_cam.active


## The next seat: the next car, then the next train, round again.
func next_seat() -> void:
	_ride_cam.next_seat(park, rides)


## How many seats next_seat() goes through.
func seat_count() -> int:
	return RideCamera.seat_count(park, rides, _ride_cam.ride_id) if _ride_cam.active else 0


## Look around while riding, by a drag in screen pixels.
func ride_look(drag_px: Vector2) -> void:
	_ride_cam.look_drag(drag_px / maxf(_rig.px_per_dp, 0.01))


## The finger lifted: the view turns back to forward.
func ride_look_release() -> void:
	_ride_cam.look_release()


func ride_camera() -> RideCamera:
	return _ride_cam


func _update_ride_view(fraction: float, delta: float) -> void:
	var why: String = _ride_cam.update(park, rides, fraction, delta)
	if not why.is_empty():
		# The ride went away under the rider: up from dark, no swoop.
		_end_ride(true, false)
		ride_view_ended.emit(why)
		return
	# The rider's own car, with its cockpit, once the eye is in the seat.
	var ck: Dictionary = _ride_cam.cockpit
	if ck.is_empty() or not _ride_cam.seated():
		tracks.set_eye_car(0, 0, 0, null, null, 0.0)
	else:
		tracks.set_eye_car(_ride_cam.ride_id, _ride_cam.eye_train(), _ride_cam.eye_car(), ck["car"] as ArrayMesh, ck["dash"] as ArrayMesh, _ride_cam.cockpit_sink, _ride_cam.cockpit_squash(), _ride_cam.eye_local().y)
	# Its own station thins out close to the eye, so a platform edge or a
	# gate right by the rider never fills the picture.
	if _ride_cam.seated():
		tracks.set_near_station(_ride_cam.ride_id)
		ModelStyle.set_near_eye(_ride_cam.eye().origin, STATION_NEAR_M)
	else:
		tracks.set_near_station(0)
	# Guests near the train wave at it as it goes by.
	crowd.set_wave(_ride_cam.eye().origin, smoothstep(2.0, 6.0, _ride_cam.speed_mps))
	# The eye is this rider's head: do not draw them, nor a neighbor in the
	# way of the view.
	var kept: int = 0
	for i: int in _rider_xfs.size():
		if _ride_cam.hides_rider(_rider_xfs[i]):
			continue
		_rider_xfs[kept] = _rider_xfs[i]
		_rider_looks[kept] = _rider_looks[i]
		kept += 1
	_rider_xfs.resize(kept)
	_rider_looks.resize(kept)


## True while the seated rider's car stands on a station piece of its own
## track, under the station's roof. Reads the track only.
func _eye_under_station() -> bool:
	if park == null or not _ride_cam.seated():
		return false
	var r: Ride = park.rides.ride(_ride_cam.ride_id)
	if r == null or r.track == null:
		return false
	var t: TrackRide = r.track
	var tr: int = _ride_cam.eye_train()
	if tr < 0 or tr >= t.trains.size() or t.segments.is_empty():
		return false
	var d: float = t.trains[tr].front - t.engine_length - (float(_ride_cam.eye_car()) + 0.5) * TrackRide.CAR_LENGTH
	var i: int = t.segment_at(d)
	return i >= 0 and i < t.segments.size() and t.segments[i].flags & TrackSegment.FLAG_STATION != 0


func _hide_money() -> void:
	for i: int in _money.size():
		_money[i].visible = false
		_money_age[i] = MONEY_S


## Day (0) to night (1). at_dawn: 1 for dawn colors, 0 for dusk, -1 to
## read it from the clock (dawn, or the soft dawn that runs into the day).
func set_night(amount: float, at_dawn: int = -1) -> void:
	var dawn: bool = at_dawn == 1
	if at_dawn < 0 and park != null:
		var ph: DayNight.Phase = DayNight.phase_at(park.clock.tick)
		dawn = ph == DayNight.Phase.DAWN or (ph == DayNight.Phase.DAY and DayNight.position_at(park.clock.tick) * 2 < DayNight.DUSK_START)
	lighting.set_night(amount, dawn)
	if crowd != null:
		crowd.refresh_night()


func _refresh_lamps() -> void:
	if park == null:
		return
	var t0: int = Time.get_ticks_usec()
	var pts: PackedVector3Array = PackedVector3Array()
	# Lamps on paths in a tunnel light only the tunnel, not the ground above.
	var path_lamps: PackedVector3Array = paths.lamp_points
	if underground.active:
		path_lamps = PackedVector3Array()
		for p: Vector3 in paths.lamp_points:
			if not underground.is_below_ground(p):
				path_lamps.append(p)
	pts.append_array(path_lamps)
	pts.append_array(_above_ground(scenery.lamp_points))
	var ride_from: int = pts.size()
	_lights_budget = TRACK_LIGHTS_A_STEP
	_track_lit_sig = _track_lit_now()
	_track_easing = false
	pts.append_array(_above_ground(_ride_lights()))
	var tg: int = OpenProfile.lap("lamps: gather lamps", t0)
	# Coaster track lights the ground below it, so a lit track is a glowing
	# line with light under it.
	var tl: PackedVector3Array = _track_lights()
	# Rides sold or gone keep no entry.
	for id: int in _track_shown.keys():
		if park.rides.ride(id) == null:
			_track_shown.erase(id)
	tg = OpenProfile.lap("lamps: gather track", tg)
	pts.append_array(_above_ground(tl))
	OpenProfile.lap("lamps: gather track above", tg)
	var w: World = park.world
	var t: int = OpenProfile.lap("lamps: gather", t0)
	lighting.map_size = Vector2(w.width, w.height) * World.TILE
	lighting.set_lamps(pts, func(x: float, z: float) -> float: return w.ground_at(x, z), ride_from)
	t = OpenProfile.lap("lamps: light map", t)
	night_lights.set_path_lamps(path_lamps)
	OpenProfile.lap("lamps: strings", t)


## Points along every tracked ride's lap for the light map, one every
## TRACK_LIGHT_STEP meters from the start, or a whole number of meters more
## on a lap too long for TRACK_LIGHT_MAX. A ride keeps its step while the lap
## needs between 80 and 115 percent of TRACK_LIGHT_MAX lights with it, so a
## piece laid or taken at the end moves only the lights there, and the light
## map is made again only round them.
func _track_lights() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	_track_sig = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.track == null:
			continue
		_track_sig += r.track.version * 31 + id
		var from: int = out.size()
		var lap: float = r.track.length()
		# Track inside a show building gets no lights along it (its station does).
		var step: float = float(_light_steps.get(id, 0.0))
		var fits: bool = step > 0.0 and lap / step <= TRACK_LIGHT_MAX * 1.15 and (step == TRACK_LIGHT_STEP or lap / step >= TRACK_LIGHT_MAX * 0.8)
		if not fits:
			step = maxf(TRACK_LIGHT_STEP, ceilf(lap / float(TRACK_LIGHT_MAX)))
			_light_steps[id] = step
		var count: int = 0 if NightLights.indoor(r) else mini(int(lap / step), ceili(TRACK_LIGHT_MAX * 1.15))
		for i: int in count:
			out.append(r.track.frame_at_distance((float(i) + 0.5) * step).origin)
		# The station shines brightest: two lights on every platform tile.
		for st: int in r.track.station_count():
			for t: Vector2i in r.track.station_tiles(st):
				var x: float = (float(t.x) + 0.5) * World.TILE
				var z: float = (float(t.y) + 0.5) * World.TILE
				var at: Vector3 = Vector3(x, park.world.ground_at(x, z) + 2.0, z)
				out.append(at)
				out.append(at)
		# Closed, broken or building: its lights go out, a few at a time.
		var all: int = out.size() - from
		var want: int = all if _track_lit(r) else 0
		var shown: int = mini(_track_shown.get(id, want), all)
		if shown != want:
			var moved: int = mini(absi(want - shown), _lights_budget)
			_lights_budget -= moved
			shown += moved if want > shown else -moved
		_track_shown[id] = shown
		_track_easing = _track_easing or shown != want
		out.resize(from + shown)
	return out


## The lamps of rides and stalls (RideView.lamp_points). A closed or broken
## flat ride's go out, and come back, a few at a time like a coaster's
## (_track_lights(), sharing its budget of a gathering).
func _ride_lights() -> PackedVector3Array:
	var all: PackedVector3Array = rides.lamp_points
	var owners: PackedInt32Array = rides.lamp_ride
	if owners.size() != all.size():
		return all
	var out: PackedVector3Array = PackedVector3Array()
	var i: int = 0
	while i < all.size():
		var id: int = owners[i]
		var end: int = i
		while end < all.size() and owners[end] == id:
			end += 1
		var count: int = end - i
		var shown: int = count
		if id != 0:
			var r: Ride = park.rides.ride(id)
			var want: int = count if r != null and _track_lit(r) else 0
			shown = mini(_track_shown.get(id, want), count)
			if shown != want:
				var moved: int = mini(absi(want - shown), _lights_budget)
				_lights_budget -= moved
				shown += moved if want > shown else -moved
			_track_shown[id] = shown
			_track_easing = _track_easing or shown != want
		for k: int in shown:
			out.append(all[i + k])
		i = end
	return out


## A sign over every broken or crashed ride and coaster, about the same
## size on the screen at every zoom (BrokenSigns). None in the ride camera.
func _show_broken() -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	for id: int in park.rides.ids if not _ride_cam.active else PackedInt32Array():
		var r: Ride = park.rides.ride(id)
		if r == null or (r.state != Ride.State.BROKEN and r.state != Ride.State.CRASHED):
			continue
		var p: Vector3 = tracks.sign_point(id) if r.track != null else rides.sign_point(id)
		if p != Vector3.INF:
			pts.append(p)
	var half: float = BrokenSigns.sign_dp(_rig.zoom_dp) * _rig.px_per_dp / maxf(_rig.px_per_meter(), 0.001) * 0.5
	var t: float = float(park.clock.tick) / float(SimClock.TICKS_PER_SECOND)
	broken_signs.show_signs(pts, half, t, ModelStyle.motion())


## Whether a ride's bulbs and lights are on: open or under test.
static func _track_lit(r: Ride) -> bool:
	return r.state == Ride.State.OPEN or r.state == Ride.State.TESTING


## Which rides are lit now, as one number (_track_lights(), _ride_lights()).
func _track_lit_now() -> int:
	var sig: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and _track_lit(r):
			sig += id * 7919 + 1
	return sig


## The lamps that are not under the ground (a stall dug into a hill keeps
## its light inside). All of them in a park without underground building.
func _above_ground(lamps: PackedVector3Array) -> PackedVector3Array:
	if not underground.active:
		return lamps
	var out: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in lamps:
		if not underground.is_below_ground(p):
			out.append(p)
	return out


## What is under a screen point: {"ground": Vector3, "tile": Vector2i,
## "kind": "" | "ride" | "stall" | "guest" | "staff" | "path" | "scenery" |
## "track", "id": int, "segment": int}
func pick(screen: Vector2) -> Dictionary:
	var out: Dictionary = {"ground": Vector3.ZERO, "tile": Vector2i(-1, -1), "kind": "", "id": 0, "segment": -1}
	if park == null:
		return out
	var r: Array[Vector3] = _rig.ray(screen)
	var origin: Vector3 = r[0]
	var dir: Vector3 = r[1]
	var ground: Vector3 = _ray_ground(origin, dir)
	out["ground"] = ground
	var tile: Vector2i = Vector2i(floori(ground.x / World.TILE), floori(ground.z / World.TILE))
	out["tile"] = tile
	# Guests and staff first: small, so they win when the touch is close.
	var best_px: float = PICK_FIGURE_DP * _rig.px_per_dp
	var figure: String = ""
	var figure_id: int = 0
	for id: int in park.guests.ids:
		var g: Guest = park.guests.by_id.get(id)
		if g == null or not g.is_on_path():
			continue
		var p: Vector3 = g.position_at(park.clock.tick, _fraction) + Vector3(0, 0.9, 0)
		var d: float = _rig.to_screen(p).distance_to(screen)
		if d < best_px:
			best_px = d
			figure = "guest"
			figure_id = id
	for id: int in park.staff.ids:
		var s: StaffMember = park.staff.by_id.get(id)
		if s == null:
			continue
		var p: Vector3 = s.position_at(park.clock.tick, _fraction) + Vector3(0, 0.9, 0)
		var d: float = _rig.to_screen(p).distance_to(screen)
		if d < best_px:
			best_px = d
			figure = "staff"
			figure_id = id
	if figure != "" and best_px < PICK_FIGURE_SURE_DP * _rig.px_per_dp:
		out["kind"] = figure
		out["id"] = figure_id
		return out
	# Rides, stalls and track: the nearest hit along the ray.
	var best_t: float = origin.distance_to(ground) + 0.5
	for box: Array in rides.boxes():
		var aabb: AABB = box[2]
		var hit: Variant = aabb.intersects_ray(origin, dir)
		if hit != null:
			var t: float = origin.distance_to(hit as Vector3)
			if t < best_t:
				best_t = t
				out["kind"] = box[0]
				out["id"] = box[1]
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		if ride == null or ride.track == null:
			continue
		for si: int in ride.track.segments.size():
			var seg: TrackSegment = ride.track.segments[si]
			var steps: int = maxi(2, int(seg.length / 1.5))
			for k: int in steps + 1:
				var p: Vector3 = seg.frame_at(seg.length * float(k) / float(steps)).origin
				var t: float = (p - origin).dot(dir)
				if t <= 0.0 or t >= best_t:
					continue
				if (origin + dir * t).distance_to(p) < 1.2:
					best_t = t
					out["kind"] = "track"
					out["id"] = id
					out["segment"] = si
	if out["kind"] != "":
		return out
	if figure != "":
		out["kind"] = figure
		out["id"] = figure_id
		return out
	# Scenery near the ground point.
	var best_d: float = 1.6
	for id: int in scenery.placed:
		var pos: Vector3 = scenery.placed[id][0]
		var d: float = Vector2(pos.x - ground.x, pos.z - ground.z).length()
		if d < best_d:
			best_d = d
			out["kind"] = "scenery"
			out["id"] = id
	if out["kind"] != "":
		return out
	for n: PathNode in park.world.paths.nodes_at(tile):
		out["kind"] = "path"
		out["id"] = n.id
		break
	return out


## Where a ray meets the terrain (or the water surface), by marching.
func _ray_ground(origin: Vector3, dir: Vector3) -> Vector3:
	var w: World = park.world
	if dir.y >= -1e-4 or w.width == 0:
		return Vector3(origin.x, 0.0, origin.z)
	# Start where the ray is at the top of the world and step down.
	var t: float = maxf(0.0, (70.0 - origin.y) / dir.y)
	var prev: Vector3 = origin + dir * t
	var step: float = 1.0
	for i: int in 2000:
		var p: Vector3 = prev + dir * step
		var g: float = _surface_at(p.x, p.z)
		if p.y <= g:
			# Refine between prev and p.
			var lo: Vector3 = prev
			var hi: Vector3 = p
			for k: int in 10:
				var mid: Vector3 = (lo + hi) * 0.5
				if mid.y <= _surface_at(mid.x, mid.z):
					hi = mid
				else:
					lo = mid
			return hi
		prev = p
		if p.y < -20.0:
			break
	var t0: float = -origin.y / dir.y
	return origin + dir * t0


func _surface_at(x: float, z: float) -> float:
	var w: World = park.world
	var g: float = w.ground_at(x, z)
	var tile: Vector2i = Vector2i(floori(x / World.TILE), floori(z / World.TILE))
	if w.in_map(tile):
		var lvl: int = w.water[tile.y * w.width + tile.x]
		if lvl > 0:
			g = maxf(g, float(lvl))
	return g


## Ghost previews for tools. ok false tints it as refused and adds a cross mark.
## Ghosts layer: every show call adds to what is shown, and only clear_ghost()
## clears. Repeating the same call reuses the built mesh.
## At dusk the lamps come on one after another, in a front that spreads
## from the park gate over LAMP_FRONT_TICKS (the park's own clock, so it
## stops when the game is paused). The rest of the time they are all on
## (they are dark by day anyway).
func _update_lamp_front(fraction: float) -> void:
	var w: World = park.world
	var gate: Vector2 = (Vector2(w.gate_tile) + Vector2(0.5, 0.5)) * World.TILE
	var pos: float = float(DayNight.position_at(park.clock.tick)) + fraction
	var start: float = float(DayNight.DUSK_START) + LAMP_FRONT_DELAY
	var radius: float = 1.0e6
	if pos >= float(DayNight.DUSK_START) and pos < start + LAMP_FRONT_TICKS:
		var reach: float = Vector2(w.width, w.height).length() * World.TILE + 8.0
		radius = clampf((pos - start) / LAMP_FRONT_TICKS, 0.0, 1.0) * reach
		# Steps of half a meter, so the materials change a few times a second.
		radius = snappedf(radius, 0.5)
	ModelStyle.set_lamp_front(gate, radius)


## A tap on a scenery item with no tool active (FEATURES F11): it reacts,
## a fountain bursts, a tree drops leaves, a statue hops. Looks only, the
## park is not changed. Returns the reaction, "" when it has none (walls,
## roofs) or is reacting already.
func poke_scenery(id: int) -> String:
	if scenery == null:
		return ""
	var reaction: String = scenery.poke(id)
	if not reaction.is_empty():
		var at: Vector3 = (scenery.placed[id] as Array)[0] if scenery.placed.has(id) else Vector3.ZERO
		scenery_poked.emit(id, reaction, at)
	return reaction


## paint: the player's colors (four PaintPalette indices, -1 the model's
## own color); leave it out for the own colors.
func show_ghost_model(model_id: String, params: Dictionary, xf: Transform3D, ok: bool, paint: PackedInt32Array = PackedInt32Array()) -> void:
	_tool_point = xf.origin
	if ghosts != null:
		ghosts.show_model(model_id, params, xf, ok, paint)


func show_ghost_track(segments: Array[TrackSegment], ok: bool, def: RideDef = null) -> void:
	if ghosts != null:
		ghosts.show_track(segments, ok, def)


## Draws the track ghost faint (on) or normal: for an old answer kept up
## while the builder looks for another. Cheap, builds nothing; the next
## show_ghost_track() draws normal again.
## Draws a ride faint where it stands, or 0 for none: the move tool's ride
## while its ghost is out, so the ghost is the one that reads as the ride.
## The far gate copies and a coaster's cars keep their look.
func set_ride_faint(ride_id: int) -> void:
	if tracks != null:
		tracks.set_faint(ride_id)
	if rides != null:
		rides.set_faint(ride_id)


## The ride drawn faint now, or 0.
func faint_ride() -> int:
	return rides.faint_ride if rides != null else 0


func set_ghost_faint(on: bool) -> void:
	if ghosts != null:
		ghosts.set_faint(on)


## tiles: [x, y, z, slope] per piece.
func show_ghost_path(tiles: Array, queue: bool, ok: bool) -> void:
	if not tiles.is_empty() and tiles[0] is Array and (tiles[0] as Array).size() >= 3:
		var t: Array = tiles[0]
		_tool_point = Vector3((float(t[0]) + 0.5) * World.TILE, float(t[2]), (float(t[1]) + 0.5) * World.TILE)
	if ghosts != null:
		ghosts.show_path(tiles, queue, ok)


func show_tiles(tiles: Array[Vector2i], ok: bool) -> void:
	if ghosts != null:
		ghosts.show_tiles(tiles, ok)


## Marks the tiles of trees and plants that will go when something is built:
## an amber hatched frame and a cross chip, apart from the good and refused
## marks of show_tiles.
func show_clears(tiles: Array[Vector2i]) -> void:
	if ghosts != null:
		ghosts.show_clears(tiles)


## A ride entrance or exit ghost. pos is the middle of the gate tile on its
## deck; dir points away from the ride, toward the path. look is the ride's
## model_params "gate_look" ("" is the circus look).
func show_ghost_gate(pos: Vector3, dir: int, is_exit: bool, ok: bool, look: String = "") -> void:
	if ghosts != null:
		ghosts.show_gate(pos, dir, is_exit, ok, look)


# Underground (DESIGN 5.9 and 22.1, UX 4.8 and 7.6) -------------------------------

## The underground view on or off. On, the ground is cut away in a circle
## with a radius of 8 tiles round center, so paths, track, trains, guests and gates
## under the ground show, and what stands on the surface there fades.
## center is the build point or the selection; Vector3.INF follows the
## middle of the screen. Call it again as the point moves and the cut
## follows. In a park without underground building it does nothing.
func set_underground_view(on: bool, center: Vector3 = Vector3.INF) -> void:
	if underground != null:
		underground.set_view(on, center)
		if underground.take_shader_change() and crowd != null:
			crowd.refresh_night()


## One overlay at a time (UX 7.6): &"happiness", &"litter", &"queues",
## &"zones", &"scenery", &"land" or &"lit". &"" or an unknown kind turns
## it off. It only reads the park.
func set_overlay(kind: StringName) -> void:
	overlays.set_kind(kind)


func overlay() -> StringName:
	return overlays.kind()


## Height labels on built track and raised paths (UX 7.6).
func set_heights_view(on: bool) -> void:
	overlays.set_heights(on)


func heights_view_on() -> bool:
	return overlays.heights_on()


## The high contrast overlay palette (UX 10.5, 15.1). It swaps colors only.
func set_high_contrast(on: bool) -> void:
	overlays.set_high_contrast(on)


func underground_view_on() -> bool:
	return underground != null and underground.view_on()


## True when underground building is allowed in the park shown.
func underground_allowed() -> bool:
	return underground != null and underground.active


## True when a world point is under the ground (not in a tunnel mouth): the
## tools turn the underground view on while the build point is (UX 4.8).
func is_below_ground(pos: Vector3) -> bool:
	return underground != null and underground.is_below_ground(pos)


## The build point marker, with a cross when blocked.
## A dragged row of walls, fences or hedges on tile edges, every piece at
## once, each on its edge's slope: see GhostView.show_edges() for the
## pieces. Cheap enough for every finger move.
func show_ghost_edges(pieces: Array, ok: bool, paint: PackedInt32Array = PackedInt32Array()) -> void:
	if ghosts != null:
		ghosts.show_edges(pieces, ok, paint)


## A dragged rectangle of roofs, every roof at once: see
## GhostView.show_roofs() for the pieces.
func show_ghost_roofs(pieces: Array, ok: bool, paint: PackedInt32Array = PackedInt32Array()) -> void:
	if ghosts != null:
		ghosts.show_roofs(pieces, ok, paint)


func show_build_ring(pos: Vector3, blocked: bool) -> void:
	_tool_point = pos
	if ghosts != null:
		ghosts.show_build_ring(pos, blocked)


## Cut out (UX 4.18): the rails and supports of pieces from to to of a
## ride's track drawn over everything in red and cream stripes, with a frame
## and a bracket mark at both ends. Shown until clear_track_span() or
## clear_ghost(). Only those pieces are built, and a repeat of the same
## span on the same track reuses them.
func show_track_span(ride_id: int, from: int, to: int) -> void:
	if track_span != null and park != null:
		track_span.show_span(park, ride_id, from, to, tracks)
		track_span.set_px_per_m(_rig.px_per_meter() if _rig != null else 0.0)


## The piece the track builder has selected (TrackTool.selected_segment):
## a bright sleeve with an outline over everything and a pin over it, at
## every zoom. Ride 0 or segment -1 shows nothing. Cheap to call every
## frame; it builds only when the piece or the track changed.
func show_piece(ride_id: int, segment: int) -> void:
	if piece_mark == null:
		return
	piece_mark.show_piece(park, ride_id, segment)
	if piece_mark.visible and _rig != null:
		piece_mark.update_frame(_rig.px_per_dp / maxf(_rig.px_per_meter(), 0.001), _rig.camera(), 0.0)


## Marks the piece where the test found something wrong: while it is the
## piece shown, it has the warning look (yellow and ink bands, a "!" on the
## pin). Lasts until the ride's track changes, or set_piece_trouble(0, -1).
func set_piece_trouble(ride_id: int, segment: int) -> void:
	if piece_mark != null:
		piece_mark.set_trouble(park, ride_id, segment)


func clear_track_span() -> void:
	if track_span != null:
		track_span.clear()


func clear_ghost() -> void:
	clear_track_span()
	if _tool_point != Vector3.INF:
		_tool_cleared = Time.get_ticks_msec()
	_tool_point = Vector3.INF
	if ghosts != null:
		ghosts.clear()


## Seeing inside, for a button: on, walls toward the camera drop to a stub
## and roofs hide everywhere on screen, so guests inside buildings show.
## Without it the same happens near the build point while a tool shows a
## model, path or build ring ghost there and the point lies inside a room
## (SceneryView.in_room()); not for rows of walls or roofs, whose builder
## wants to see the walls standing.
func set_see_inside(on: bool) -> void:
	_see_inside = on


func see_inside_on() -> bool:
	return _see_inside


## Sends what seeing inside wants now to the scenery view.
func _update_see_inside() -> void:
	if scenery == null:
		return
	if _see_inside:
		scenery.set_cut(true, _rig.focus if _rig != null else Vector3.ZERO, 1.0e6)
		return
	if _tool_point != Vector3.INF and park != null and SceneryView.in_room(park, Vector2i(floori(_tool_point.x / World.TILE), floori(_tool_point.z / World.TILE))):
		scenery.set_cut(true, _tool_point, SEE_INSIDE_RADIUS)
	elif Time.get_ticks_msec() - _tool_cleared > SEE_INSIDE_HOLD_MS:
		scenery.set_cut(false, Vector3.ZERO, 0.0)


func _make_money_labels() -> void:
	for l: Label3D in _money:
		l.queue_free()
	_money.clear()
	_money_age.resize(MONEY_LABELS)
	var font: FontVariation = UiTheme.font(700)
	for i: int in MONEY_LABELS:
		var l: Label3D = Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.font = font
		l.font_size = MONEY_FONT
		l.pixel_size = 0.014
		l.outline_size = 26
		l.fixed_size = false
		l.render_priority = 3
		l.outline_render_priority = 2
		l.outline_modulate = UiTheme.INK
		l.visible = false
		add_child(l)
		_money.append(l)
		_money_age[i] = MONEY_S


## The show editor's preview: one cue of a show, drawn exactly like a cue of
## the running show (Fireworks.cue_launch gives the launch).
func preview_launch(launch: Dictionary) -> void:
	_launch_firework(launch)


## Holds the sky clock at now_s game seconds, so a preview that starts from
## its own base tick draws in step (call it every frame while it runs), or
## lets the park's clock have the sky again (held false), clearing what the
## preview left in it.
func hold_sky(held: bool, now_s: float = 0.0) -> void:
	if held:
		_sky_held = true
		fireworks.set_time(now_s, ModelStyle.motion())
		return
	if _sky_held:
		_sky_held = false
		fireworks.setup()


## Puts the light back to what the park's clock says, after a preview or a
## capture set the night by hand.
func restore_night() -> void:
	if park == null:
		return
	_cycle_dark = DayNight.darkness(park.clock.tick, _fraction, _rig.reduce_motion)
	set_night(_cycle_dark)


## One cue of a fireworks show (Fireworks.cue_launch), drawn by the view.
func _launch_firework(launch: Dictionary) -> void:
	if not (launch.get("pos") is Vector3):
		return
	var a: Color = FIREWORK_COLORS.get(str(launch.get("color", "")), Color.WHITE)
	fireworks.launch(str(launch.get("effect", "peony")), a, a, launch["pos"], float(launch.get("size", 12.0)), int(launch.get("seed", 0)), int(launch.get("tick", park.clock.tick)))


func _events(events: Array[Dictionary]) -> void:
	for e: Dictionary in events:
		var kind: String = str(e.get("kind", ""))
		if kind == "land.painted":
			# The ground paint changed: redraw the chunks it touched.
			terrain.repaint_changed()
			continue
		var data: Dictionary = e.get("data", {}) as Dictionary
		if not data.has("pos"):
			continue
		var amount: int = 0
		var sign_text: String = ""
		var col: Color = UiTheme.CREAM
		match kind:
			"money.spent":
				amount = int(data.get("amount", 0))
				sign_text = "-"
				col = UiTheme.MUSTARD_LIGHT
				# Light text on a dark outline reads over any canopy.
			"money.earned", "money.income":
				amount = int(data.get("amount", 0))
				sign_text = "+"
				col = UiTheme.CREAM
			_:
				continue
		if amount == 0:
			continue
		var pos: Variant = data.get("pos")
		if not (pos is Vector3):
			continue
		_float_text(pos as Vector3, "%s$%s" % [sign_text, _money_text(absi(amount))], col)


static func _money_text(cents: int) -> String:
	@warning_ignore("integer_division")
	var whole: int = cents / 100
	var s: String = str(whole)
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func _float_text(at: Vector3, text: String, col: Color) -> void:
	if _money.is_empty() or _ride_cam.active:
		return
	# A pop up that is still on show is never taken away or moved: the new one
	# takes a free slot, and when all are busy it is skipped (the money is in the
	# books anyway). At 4x in a busy park this used to restart a live pop up at
	# full strength in a new place.
	var i: int = -1
	for k: int in _money.size():
		var j: int = (_money_next + k) % _money.size()
		if _money_age[j] >= MONEY_S:
			i = j
			break
	if i < 0:
		money_skipped += 1
		return
	money_started += 1
	_money_next = (i + 1) % _money.size()
	var l: Label3D = _money[i]
	l.text = text
	l.modulate = col
	l.position = at + Vector3(0, 3.0, 0)
	# It fades in over MONEY_IN_S (at once with reduce motion).
	var start: float = 1.0 if _rig.reduce_motion else 0.0
	l.modulate.a = start
	l.outline_modulate.a = start
	l.visible = true
	_money_age[i] = 0.0


## Ages the pop ups on real time, so they fade at the same pace at any game
## speed and also while the game is paused. They keep a fixed size on screen,
## about as large as the HUD text, at every zoom.
func _age_money(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var dt: float = clampf(float(now - _money_clock) / 1000000.0, 0.0, 0.25) if _money_clock > 0 else 0.0
	_money_clock = now
	var ppm: float = maxf(_rig.px_per_meter(), 0.001)
	var em_px: float = MONEY_EM_DP * _rig.px_per_dp
	var pixel: float = em_px / (float(MONEY_FONT) * ppm)
	for i: int in _money.size():
		if _money_age[i] >= MONEY_S:
			continue
		_money_age[i] += dt
		var l: Label3D = _money[i]
		l.pixel_size = pixel
		# Rise about 28 dp over the pop up's life (it stands still with reduce motion).
		if not _rig.reduce_motion:
			l.position.y += dt * (28.0 * _rig.px_per_dp / ppm) / MONEY_S
		# In over MONEY_IN_S, out over the last 40 percent. With reduce motion it is
		# there at full strength until it is gone.
		var a: float = 1.0
		if not _rig.reduce_motion:
			a = minf(clampf(_money_age[i] / MONEY_IN_S, 0.0, 1.0), clampf(1.0 - (_money_age[i] - MONEY_S * 0.6) / (MONEY_S * 0.4), 0.0, 1.0))
		l.modulate.a = a
		l.outline_modulate.a = a
		if _money_age[i] >= MONEY_S:
			l.visible = false


## The sum _track_lights() keeps, worked out again to see if a track changed.
func _track_sig_now() -> int:
	var sig: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.track != null:
			sig += r.track.version * 31 + id
	return sig


## The park's own land as a small map on the ground material: mowing stripes
## inside the fence, meadow outside.
func _refresh_land_map() -> void:
	var w: World = park.world
	_land_for = w.land_version
	if w.width <= 0 or w.height <= 0:
		return
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(w.width * w.height)
	for i: int in w.width * w.height:
		bytes[i] = 255 if w.owned[i] == 1 else 0
	var img: Image = Image.create_from_data(w.width, w.height, false, Image.FORMAT_L8, bytes)
	var m: ShaderMaterial = ModelStyle.shared("ground")
	m.set_shader_parameter("park_map", ImageTexture.create_from_image(img))
	m.set_shader_parameter("park_on", 1.0)


## The golden hour at a tick, 0 to 1 (view only; the sim keeps its phases).
## Before dusk the light turns gold from GOLD_FROM of the cycle and stays
## warm into the dusk; after the dawn it lingers pink a little while.
static func golden_at(tick: int, fraction: float = 0.0) -> float:
	var p: float = float(DayNight.position_at(tick)) + clampf(fraction, 0.0, 1.0)
	if p >= GOLD_FROM and p < float(DayNight.DAWN_START):
		return smoothstep(GOLD_FROM, float(DayNight.DUSK_START) - 150.0, p)
	if p >= float(DayNight.DAWN_START):
		return 1.0
	# A new park opens in clear bright day: no pink before the first dawn.
	if tick < DayNight.CYCLE_TICKS:
		return 0.0
	return 1.0 - smoothstep(0.0, GOLD_AFTER_DAWN, p)
