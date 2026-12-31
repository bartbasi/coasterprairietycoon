# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name CameraRig
extends Node3D
## The fixed angle camera: pan, zoom, four quarter turns, follow (UX 3).
## Zoom is the on-screen length of one tile edge in dp, 6 to 96, 24 to start.

## Fixed view angle: 33 degrees down, 45 degrees across the grid.
const PITCH_DEG: float = 33.0
const YAW_DEG: float = 45.0
const ZOOM_MIN: float = 6.0
## The pinch never goes below ZOOM_MIN. A tool that frames a whole finish may
## go down to ZOOM_FLOOR with set_zoom(dp, ZOOM_FLOOR), the lowest that is
## still readable.
const ZOOM_FLOOR: float = 3.0
const ZOOM_MAX: float = 96.0
const ZOOM_START: float = 24.0
const TURN_S: float = 0.25
const FOLLOW_EASE_S: float = 0.25
## The camera sits this far back from the focus along its view line: far
## enough that the near plane never cuts the land at the bottom of the screen
## at the farthest zoom.
const DISTANCE: float = 900.0
## The depth kept in front of and behind the focus. Sets the near and far
## planes, and the sun's shadow range.
const DEPTH_NEAR: float = 450.0
const DEPTH_FAR: float = 700.0
## Ground beyond the top edge of the screen that still gets shadows, meters
## of depth.
const SHADOW_MARGIN: float = 40.0
## Map margin the focus may go past, in tiles (UX 3.1).
const PAN_MARGIN_TILES: float = 8.0

## Ground point at the middle of the screen.
var focus: Vector3 = Vector3.ZERO
## 0 to 3 quarter turns.
var quarter: int = 0
## Tile edge length on screen in dp.
var zoom_dp: float = ZOOM_START
## Screen pixels per dp. Set by the shell from the display density.
var px_per_dp: float = 1.0
## Cuts instead of animating (the reduce motion setting).
var reduce_motion: bool = false
## The highest and lowest points anything in the park reaches, in meters.
## The near and far planes and the shadow range hug the ground on screen plus
## room for these, so the sun's shadow map covers little more than the view.
var top_y: float = 100.0
var bottom_y: float = 0.0
## Depth from the camera at which the sun's shadows may end.
var shadow_reach: float = DISTANCE + 380.0
## Where the focus may go, in world X and Z.
var bounds: Rect2 = Rect2(-1000.0, -1000.0, 2000.0, 2000.0)
## Follow mode keeps follow_point near the middle of the free view (UX 3.2).
var following: bool = false
var follow_point: Vector3 = Vector3.ZERO

var _cam: Camera3D
var _yaw: float = deg_to_rad(YAW_DEG)
var _yaw_from: float = 0.0
var _yaw_to: float = 0.0
var _turn_t: float = 1.0
var _ease_from: Vector3 = Vector3.ZERO
var _ease_to: Vector3 = Vector3.ZERO
var _ease_t: float = 1.0


func _init() -> void:
	_cam = Camera3D.new()
	_cam.name = "Camera"
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = DISTANCE - DEPTH_NEAR
	_cam.far = DISTANCE + DEPTH_FAR
	_cam.current = true
	add_child(_cam)
	px_per_dp = _default_px_per_dp()
	_apply()


func _ready() -> void:
	_cam.make_current()
	_apply()


func camera() -> Camera3D:
	return _cam


## Map size in tiles, so pan stays inside the map plus a margin.
func set_map_size(tiles: Vector2i) -> void:
	var m: float = PAN_MARGIN_TILES * World.TILE
	bounds = Rect2(-m, -m, tiles.x * World.TILE + 2.0 * m, tiles.y * World.TILE + 2.0 * m)
	_clamp_focus()
	_apply()


## Moves the view so the ground under a finger follows it.
func pan_pixels(by: Vector2) -> void:
	if by == Vector2.ZERO:
		return
	following = false
	_ease_t = 1.0
	var mid: Vector2 = _viewport_size() * 0.5
	var a: Vector3 = ground_point(mid, focus.y)
	var b: Vector3 = ground_point(mid + by, focus.y)
	focus += a - b
	_clamp_focus()
	_apply()


## factor above 1 zooms in, keeping the ground under the anchor in place.
func zoom_by(factor: float, anchor: Vector2) -> void:
	if factor <= 0.0:
		return
	var before: Vector3 = ground_point(anchor, focus.y)
	# Below ZOOM_MIN (a framed finish) a pinch out stays put and a pinch in goes
	# up from where it is: it never jumps.
	zoom_dp = clampf(zoom_dp * factor, minf(ZOOM_MIN, zoom_dp), ZOOM_MAX)
	_apply()
	if following:
		return
	var after: Vector3 = ground_point(anchor, focus.y)
	focus += before - after
	_clamp_focus()
	_apply()


## Sets the zoom directly, in dp per tile edge. The lowest it goes is the
## floor (ZOOM_MIN, or the zoom now when that is lower, so a call never lifts a
## zoom that is below ZOOM_MIN). A caller may give a lower floor, not below
## ZOOM_FLOOR.
func set_zoom(dp: float, floor_dp: float = ZOOM_MIN) -> void:
	var lowest: float = clampf(floor_dp, ZOOM_FLOOR, ZOOM_MIN)
	zoom_dp = clampf(dp, minf(lowest, zoom_dp), ZOOM_MAX)
	_apply()


## +1 turns the scene clockwise as seen on screen (the camera goes the other
## way round the focus). The focus stays in the middle.
func rotate_quarter(steps: int) -> void:
	if steps == 0:
		return
	quarter = posmod(quarter + steps, 4)
	_yaw_from = _yaw
	_yaw_to = _yaw + deg_to_rad(90.0) * float(steps)
	if reduce_motion:
		_yaw = _yaw_to
		_turn_t = 1.0
	else:
		_turn_t = 0.0
	_apply()


func focus_on(point: Vector3, instant: bool = false) -> void:
	if instant or reduce_motion:
		focus = point
		_ease_t = 1.0
		_clamp_focus()
		_apply()
		return
	_ease_from = focus
	_ease_to = point
	_ease_t = 0.0


## Turns follow on for a point the caller updates each frame.
func follow(point: Vector3) -> void:
	following = true
	follow_point = point


func stop_follow() -> void:
	following = false


## True while a turn or an ease is still moving the camera.
func is_moving() -> bool:
	return _turn_t < 1.0 or _ease_t < 1.0


func _process(delta: float) -> void:
	var changed: bool = false
	if _turn_t < 1.0:
		_turn_t = minf(1.0, _turn_t + delta / TURN_S)
		_yaw = lerpf(_yaw_from, _yaw_to, _smooth(_turn_t))
		changed = true
	if following and _ease_t >= 1.0:
		var s: Vector2 = to_screen(follow_point)
		var size: Vector2 = _viewport_size()
		var box: Rect2 = Rect2(size * 0.25, size * 0.5)
		if not box.has_point(s):
			focus_on(follow_point)
	if _ease_t < 1.0:
		_ease_t = minf(1.0, _ease_t + delta / FOLLOW_EASE_S)
		focus = _ease_from.lerp(_ease_to, _smooth(_ease_t))
		if following and _ease_t >= 1.0:
			focus = follow_point
		_clamp_focus()
		changed = true
	if changed:
		_apply()


## The ground point (at a height) under a screen position.
func ground_point(screen: Vector2, height: float = 0.0) -> Vector3:
	var r: Array[Vector3] = ray(screen)
	var origin: Vector3 = r[0]
	var dir: Vector3 = r[1]
	if absf(dir.y) < 1e-5:
		return Vector3(origin.x, height, origin.z)
	var t: float = (height - origin.y) / dir.y
	return origin + dir * t


## The view ray through a screen point: [origin, direction]. Worked out from
## the orthographic camera directly, so it also works outside the scene tree.
func ray(screen: Vector2) -> Array[Vector3]:
	var size: Vector2 = _viewport_size()
	var ppm: float = size.y / maxf(_cam.size, 0.001)
	var b: Basis = _cam.transform.basis
	var off: Vector2 = (screen - size * 0.5) / ppm
	var origin: Vector3 = _cam.transform.origin + b.x * off.x - b.y * off.y
	return [origin, -b.z.normalized()]


## Where a world point lands on the screen.
func to_screen(p: Vector3) -> Vector2:
	var size: Vector2 = _viewport_size()
	var ppm: float = size.y / maxf(_cam.size, 0.001)
	var b: Basis = _cam.transform.basis
	var d: Vector3 = p - _cam.transform.origin
	return size * 0.5 + Vector2(d.dot(b.x), -d.dot(b.y)) * ppm


## Screen pixels per world meter at the current zoom.
func px_per_meter() -> float:
	return _viewport_size().y / maxf(_cam.size, 0.001)


## The yaw in radians (45 degrees plus the quarter turns, animated).
func yaw() -> float:
	return _yaw


func _apply() -> void:
	if _cam == null:
		return
	var pitch: float = deg_to_rad(PITCH_DEG)
	var back: Vector3 = Vector3(cos(pitch) * sin(_yaw), sin(pitch), cos(pitch) * cos(_yaw))
	var eye: Vector3 = focus + back * DISTANCE
	_cam.transform = Transform3D(Basis.IDENTITY, eye).looking_at(focus, Vector3.UP)
	# A tile edge seen at 45 degrees across and PITCH down is this many meters
	# long on the picture plane.
	var edge_m: float = World.TILE * sqrt(0.5 + 0.5 * sin(pitch) * sin(pitch))
	var px_per_m: float = zoom_dp * px_per_dp / edge_m
	_cam.size = maxf(_viewport_size().y / px_per_m, 1.0)
	# The ground on screen lies within this depth of the focus. A point h
	# meters above the focus height sits up to h / sin(pitch) nearer, counting
	# the room it needs to reach in from below the screen.
	var reach: float = _cam.size * 0.5 / tan(pitch)
	var above: float = maxf(top_y - focus.y, 10.0) / sin(pitch)
	var below: float = maxf(focus.y - bottom_y, 0.0) / sin(pitch)
	_cam.near = clampf(DISTANCE - reach - above - 20.0, 1.0, DISTANCE - 20.0)
	_cam.far = DISTANCE + reach + below + 60.0
	shadow_reach = DISTANCE + reach + below + SHADOW_MARGIN


## Sets top_y and bottom_y and refits the planes and the shadow range.
func set_heights(top: float, bottom: float) -> void:
	if is_equal_approx(top, top_y) and is_equal_approx(bottom, bottom_y):
		return
	top_y = top
	bottom_y = bottom
	_apply()


func _clamp_focus() -> void:
	focus.x = clampf(focus.x, bounds.position.x, bounds.end.x)
	focus.z = clampf(focus.z, bounds.position.y, bounds.end.y)


func _viewport_size() -> Vector2:
	if is_inside_tree():
		return get_viewport().get_visible_rect().size
	return Vector2(1280.0, 720.0)


static func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


static func _default_px_per_dp() -> float:
	var dpi: int = DisplayServer.screen_get_dpi()
	if OS.has_feature("mobile") and dpi > 0:
		return maxf(1.0, float(dpi) / 160.0)
	return maxf(1.0, DisplayServer.screen_get_scale())


## The planes of what the current camera sees, for views that skip work on
## things off screen. Empty outside the tree or without a camera: then
## everything counts as seen.
static func view_planes(node: Node) -> Array[Plane]:
	if node == null or not node.is_inside_tree():
		return []
	var cam: Camera3D = node.get_viewport().get_camera_3d()
	if cam == null:
		return []
	return cam.get_frustum()


## True when a sphere at c with radius r is at least partly inside the planes.
## Godot's frustum planes face outward.
static func sees(planes: Array[Plane], c: Vector3, r: float) -> bool:
	for p: Plane in planes:
		if p.distance_to(c) > r:
			return false
	return true
