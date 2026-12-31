# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiScale
extends RefCounted
## Turns dp and sp into logical pixels, and says which layout to use (UX 1.1).
##
## The project stretches a 1920 by 1080 base ("canvas_items", "expand"), so a
## logical pixel is not a device pixel. One dp is `k` logical pixels:
## k = density / (window pixels per logical pixel). The window code reads the
## real numbers. Tests and the screenshot tool set the overrides instead.

enum Form { COMPACT, TALL, WIDE }

## Size class limit (UX 1.1): a short side under this is Compact.
const COMPACT_BELOW_DP: float = 480.0
## The system owns this much of the bottom edge (UX 2.5).
const GESTURE_DP: float = 16.0
const MIN_TOUCH_DP: float = 48.0

## Logical pixels per dp.
static var k: float = 1.0
## Text size setting, 1.0 to 2.0.
static var text_scale: float = 1.0
## Set by tests and the screenshot tool. 0 means read the device.
static var density_override: float = 0.0
## -1 reads the device, 0 mouse, 1 touch.
static var touch_override: int = -1
## Safe area insets in dp (left, top, right, bottom) when has_inset_override.
static var inset_override: Vector4 = Vector4.ZERO
static var has_inset_override: bool = false
static var reduce_motion: bool = false


## Logical pixels for a length in dp.
static func dp(value: float) -> float:
	return value * k


## Font size in logical pixels for a size in sp, with the text size setting.
static func sp(value: float) -> int:
	return maxi(8, roundi(value * k * text_scale))


## The vector form of dp().
static func dpv(x: float, y: float) -> Vector2:
	return Vector2(x * k, y * k)


## Reads the viewport and sets k. Call it when the size changes.
static func measure(viewport: Viewport) -> void:
	forget_safe_area()
	var density: float = density_override if density_override > 0.0 else device_density()
	var ratio: float = 1.0
	var window: Window = viewport as Window
	if window != null and density_override <= 0.0:
		var logical: Vector2 = window.get_visible_rect().size
		if logical.x > 0.0 and window.size.x > 0:
			ratio = float(window.size.x) / logical.x
	k = clampf(density / maxf(ratio, 0.01), 0.25, 8.0)


## Physical pixels per dp on this device.
static func device_density() -> float:
	if OS.has_feature("android"):
		return maxf(0.75, float(DisplayServer.screen_get_dpi()) / 160.0)
	return maxf(0.75, DisplayServer.screen_get_scale())


## The viewport size in dp.
static func size_dp(viewport: Viewport) -> Vector2:
	return viewport.get_visible_rect().size / k


static func is_touch() -> bool:
	if touch_override >= 0:
		return touch_override == 1
	return OS.has_feature("android") or OS.has_feature("ios")


## Compact under 480 dp short side. Tall on a touch device above that. Wide on
## a desktop above that.
static func form_of(viewport_dp: Vector2) -> int:
	if minf(viewport_dp.x, viewport_dp.y) < COMPACT_BELOW_DP:
		return Form.COMPACT
	return Form.TALL if is_touch() else Form.WIDE


static func form(viewport: Viewport) -> int:
	return form_of(size_dp(viewport))


## On a Tall screen close to square the hinge crosses the middle (UX 2.6).
static func has_hinge_band(viewport_dp: Vector2) -> bool:
	return form_of(viewport_dp) == Form.TALL and minf(viewport_dp.x, viewport_dp.y) >= 0.75 * maxf(viewport_dp.x, viewport_dp.y)


## The hinge band in dp, y from and to, for a screen of this height.
static func hinge_band(height_dp: float) -> Vector2:
	return Vector2(height_dp * 0.5 - 24.0, height_dp * 0.5 + 24.0)


## The display's safe area, asked of the system only when it may have
## changed: the window's size or position moved (a turn, the Fold
## opening or closing), measure() ran (every resize and rebuild), or
## forget_safe_area() was called (coming back from the background). Asking
## every frame cost 7 to 22 ms on Windows in a busy park.
static var _safe_area: Rect2i = Rect2i()
static var _safe_key: Array = []


static func _display_safe_area(window: Window) -> Rect2:
	var key: Array = [window.size, window.position]
	if key != _safe_key:
		_safe_area = DisplayServer.get_display_safe_area()
		_safe_key = key
	return Rect2(_safe_area)


## Asks the system again on the next safe_rect() (after a resume, say).
static func forget_safe_area() -> void:
	_safe_key = []


## The safe area in viewport (logical) coordinates.
static func safe_rect(viewport: Viewport) -> Rect2:
	var full: Vector2 = viewport.get_visible_rect().size
	if has_inset_override:
		var l: float = inset_override.x * k
		var t: float = inset_override.y * k
		var r: float = inset_override.z * k
		var b: float = inset_override.w * k
		return Rect2(l, t, maxf(0.0, full.x - l - r), maxf(0.0, full.y - t - b))
	var window: Window = viewport as Window
	if window == null:
		return Rect2(Vector2.ZERO, full)
	var area: Rect2 = _display_safe_area(window)
	var window_px: Vector2 = Vector2(window.size)
	var out: Rect2 = Rect2(Vector2.ZERO, full)
	if window_px.x > 0.0 and window_px.y > 0.0 and area.size.x > 0.0 and area.size.y > 0.0:
		var scale_xy: Vector2 = Vector2(full.x / window_px.x, full.y / window_px.y)
		var local: Rect2 = Rect2((area.position - Vector2(window.position)) * scale_xy, area.size * scale_xy)
		var clipped: Rect2 = out.intersection(local)
		if clipped.size.x > 0.0 and clipped.size.y > 0.0:
			out = clipped
	if OS.has_feature("android"):
		var gesture: float = GESTURE_DP * k
		if out.end.y > full.y - gesture and out.size.y > gesture * 4.0:
			out.size.y -= out.end.y - (full.y - gesture)
	return out
