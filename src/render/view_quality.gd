# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node
## How much the park view draws: the sun's shadow range fitted to the view,
## and the Graphics setting (Auto, High, Low). View state only: nothing here
## reads or changes the simulation beyond looking at the land's height.
##
## High draws everything. Low halves the shadow map, uses the cheapest shadow
## filter, turns off anti-aliasing, draws half the firework sparks, half the
## grass tufts and a plainer ground (ModelStyle.set_lite()), leaves out the
## night glow pass and draws the 3D view at LOW_SCALE of the screen's pixels.
## Auto starts at High on a desktop or a phone with eight or more cores, else
## Low, and steps down once when frames stay slow for SLOW_S seconds. It never
## steps back up by itself, so it cannot flip back and forth.
##
## Auto's step down makes only the parts in STEP_PARTS, one a frame. The
## others (shadow map, shadow filter, anti-aliasing, scale) make the renderer
## build its shader pipelines again: on the Fold5 that stopped the game for
## a second (docs/bench/2026-12-25-phone.md). A level the player picks makes
## every part at once, from the settings.

enum Level { AUTO, HIGH, LOW }

## Frames slower than this, on average over a window, count as slow.
const SLOW_MS: float = 1000.0 / 45.0
## Seconds of slow frames before Auto steps down.
const SLOW_S: float = 6.0
## Seconds after a level change or a long frame (a load, a pause) that are
## not counted.
const SETTLE_S: float = 3.0
## Shadow map sizes, High and Low.
const SHADOW_HIGH: int = 4096
const SHADOW_LOW: int = 2048
## How much of the screen's pixels the 3D view draws on Low.
const LOW_SCALE: float = 0.8
## How often the tallest point of the park is looked up again, in seconds.
const TOP_EVERY_S: float = 3.0
## Room above the highest land while fireworks or a party are in the air:
## the highest shells burst 60 m up and spread about 30 m.
const SKY_ROOM: float = 110.0
## The parts of a change of level, in order. Auto makes one part a frame, so
## its step down never stops the game for long (apply_part()).
const PARTS: PackedStringArray = ["shadow map", "shadow filter", "ground", "sparks and glow", "grass", "anti-aliasing", "scale"]
## The parts Auto's step down makes (indexes in PARTS): none of them compiles
## pipelines.
const STEP_PARTS: PackedInt32Array = [2, 3, 4]
## Zoom levels (dp per tile edge): lighter meshes under MID_ZOOM, the far
## out ones under FAR_ZOOM.
const MID_ZOOM: float = 28.0
const FAR_ZOOM: float = 13.0

## What the player picked.
## The shadow atlas size and soft filter quality the engine has now, so an
## unchanged one is not sent again: a new filter makes the engine throw its
## shadow pipelines away and build them again (on the phone it also logs
## "Invalid Task ID"), in every opening. -1 is the project's setting, which
## the engine starts with. Set them through set_atlas() and set_filter().
static var atlas_now: int = -1
static var filter_now: int = -1
const ATLAS_SETTING: String = "rendering/lights_and_shadows/directional_shadow/size"
const FILTER_SETTING: String = "rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"

var level: int = Level.AUTO
## What is drawn now: true for Low (after Auto's step, the parts in
## STEP_PARTS only).
var low: bool = false
## Set when Auto stepped down; it stays down until the player picks again.
var stepped_down: bool = false

var _view: Node3D
## The next entry of STEP_PARTS still to make, or -1.
var _pending: int = -1
var _slow_s: float = 0.0
var _settle_s: float = SETTLE_S
var _window_ms: float = 0.0
var _window_n: int = 0
var _top_s: float = 0.0
## From the last look: the top of the tallest ride or track, and the land's
## lowest and highest corners.
var _top_m: float = 100.0
var _land: Vector2 = Vector2.ZERO


## view is the park view: it has camera(), lighting, terrain, scenery and the
## other layers.
func setup(view: Node3D) -> void:
	_view = view
	_top_s = 0.0
	set_level(level)


## Picks a level. Auto starts from the device and may step down later.
func set_level(value: int) -> void:
	level = clampi(value, Level.AUTO, Level.LOW)
	stepped_down = false
	_slow_s = 0.0
	_settle_s = SETTLE_S
	match level:
		Level.HIGH:
			_apply(false)
		Level.LOW:
			_apply(true)
		_:
			_apply(not device_is_strong())


## A desktop, or a phone with eight or more processor cores.
static func device_is_strong() -> bool:
	if not OS.has_feature("mobile"):
		return true
	return OS.get_processor_count() >= 8


## Per frame, with the real frame time. ride_cam is true while the ride
## camera owns the sun.
func update(delta: float, ride_cam: bool) -> void:
	if _view == null:
		return
	var rig: CameraRig = _view.call("camera") as CameraRig
	_top_s -= delta
	if _top_s <= 0.0:
		_top_s = TOP_EVERY_S
		_fit_heights()
	var top: float = _top_m
	if _sky_busy():
		top = maxf(top, _land.y + SKY_ROOM)
	rig.set_heights(top, _land.x)
	var sun: DirectionalLight3D = _sun()
	if sun != null and not ride_cam:
		sun.directional_shadow_max_distance = rig.shadow_reach
		sun.directional_shadow_fade_start = 0.97
	var lod: int = 0 if ride_cam or rig.zoom_dp >= MID_ZOOM else (1 if rig.zoom_dp >= FAR_ZOOM else 2)
	for layer: String in ["paths", "rides", "night_lights", "gardens", "terrain", "specials"]:
		var node: Node = _view.get(layer) as Node
		if node != null and node.has_method("set_level"):
			node.call("set_level", lod)
	# Small moving parts share a shadow when they are small on screen.
	var rides: Node = _view.get("rides") as Node
	if rides != null and rides.has_method("set_shadow_scale"):
		rides.call("set_shadow_scale", INF if ride_cam else rig.px_per_meter())
	if _pending >= 0:
		apply_part(STEP_PARTS[_pending])
		_pending = _pending + 1 if _pending + 1 < STEP_PARTS.size() else -1
		_settle_s = SETTLE_S
	_watch_speed(delta)


func _sun() -> DirectionalLight3D:
	var lighting: Node = _view.get("lighting") as Node
	return lighting.get("sun") as DirectionalLight3D if lighting != null else null


## True while fireworks or the win party fill the sky.
func _sky_busy() -> bool:
	var fireworks: Node = _view.get("fireworks") as Node
	if fireworks != null and fireworks.has_method("in_air") and bool(fireworks.call("in_air")):
		return true
	var party: Node = _view.get("celebration") as Node
	return party != null and party.has_method("is_running") and bool(party.call("is_running"))


## The rig's near and far planes and the shadow range hug the land: the
## highest corner of the terrain and the tops of the tallest rides.
func _fit_heights() -> void:
	var park: Park = _view.get("park") as Park
	if park == null:
		return
	var land: Vector2 = _land_range(park)
	var top: float = land.y
	for layer: String in ["tracks", "rides"]:
		var node: Node3D = _view.get(layer) as Node3D
		if node == null:
			continue
		for child: Node in node.get_children():
			var n3: Node3D = child as Node3D
			if n3 == null:
				continue
			for g: Node in n3.get_children():
				var vi: VisualInstance3D = g as VisualInstance3D
				if vi != null and vi.visible:
					var box: AABB = n3.transform * vi.transform * vi.get_aabb()
					top = maxf(top, box.end.y)
	_top_m = maxf(top, land.y + 40.0) + 12.0
	_land = Vector2(minf(land.x, 0.0) - 4.0, land.y)


## Lowest and highest terrain corner, in meters.
static func _land_range(park: Park) -> Vector2:
	var corners: PackedInt32Array = park.world.corners
	var lo: int = World.MAX_HEIGHT
	var hi: int = 0
	for c: int in corners:
		lo = mini(lo, c)
		hi = maxi(hi, c)
	return Vector2(float(lo), float(hi))


## Auto steps down once when frames stay slow.
func _watch_speed(delta: float) -> void:
	if level != Level.AUTO or low:
		return
	if delta > 0.25:
		# A load or a pause: start over.
		_settle_s = SETTLE_S
		_slow_s = 0.0
		return
	if _settle_s > 0.0:
		_settle_s -= delta
		return
	_window_ms += delta * 1000.0
	_window_n += 1
	if _window_ms < 1000.0:
		return
	var avg: float = _window_ms / float(_window_n)
	_window_ms = 0.0
	_window_n = 0
	_slow_s = _slow_s + 1.0 if avg > SLOW_MS else 0.0
	if _slow_s >= SLOW_S:
		stepped_down = true
		low = true
		_settle_s = SETTLE_S
		_slow_s = 0.0
		_pending = 0


## A level the player picked: every part at once.
func _apply(to_low: bool) -> void:
	low = to_low
	_settle_s = SETTLE_S
	_slow_s = 0.0
	_pending = -1
	for i: int in PARTS.size():
		apply_part(i)


## The directional shadow atlas at size (16 bits), unless it already is.
static func set_atlas(size: int) -> void:
	var now: int = atlas_now if atlas_now >= 0 else int(ProjectSettings.get_setting_with_override(ATLAS_SETTING))
	if now == size:
		return
	atlas_now = size
	RenderingServer.directional_shadow_atlas_set_size(size, true)


## The soft shadow filter quality (RenderingServer.ShadowQuality), unless it
## already is.
static func set_filter(quality: int) -> void:
	var now: int = filter_now if filter_now >= 0 else int(ProjectSettings.get_setting_with_override(FILTER_SETTING))
	if now == quality:
		return
	filter_now = quality
	RenderingServer.directional_soft_shadow_filter_set_quality(quality as RenderingServer.ShadowQuality)


## Makes part i of the level in low (see PARTS).
func apply_part(i: int) -> void:
	match i:
		0:
			set_atlas(SHADOW_LOW if low else SHADOW_HIGH)
		1:
			var filter: int = int(ProjectSettings.get_setting_with_override(FILTER_SETTING))
			# Low reads the map once: the cheapest, and clean (a single soft read
			# scatters dots over every shadow edge).
			set_filter(RenderingServer.SHADOW_QUALITY_HARD if low else filter)
		2:
			ModelStyle.set_lite(low)
		3:
			_set_low_on(["fireworks", "lighting"])
		4:
			_set_low_on(["terrain"])
		5:
			if _view != null and _view.is_inside_tree():
				var msaa: int = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0))
				var want: Viewport.MSAA = Viewport.MSAA_DISABLED if low else msaa as Viewport.MSAA
				if _view.get_viewport().msaa_3d != want:
					_view.get_viewport().msaa_3d = want
		6:
			if _view != null and _view.is_inside_tree():
				# The 3D view draws at LOW_SCALE of the screen's pixels and is
				# scaled up; flat colored low poly shapes lose little, and every
				# pixel of ground, light and rain costs less. The menus stay
				# sharp (2D).
				var vp: Viewport = _view.get_viewport()
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = LOW_SCALE if low else 1.0


func _set_low_on(layers: Array[String]) -> void:
	if _view == null:
		return
	for layer: String in layers:
		var node: Node = _view.get(layer) as Node
		if node != null and node.has_method("set_low"):
			node.call("set_low", low)
