# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiFrontArt
extends Control
## The picture behind the front door: a fair drawn in code in layers that
## drift a little against each other. Far rides in the haze, green hills, a
## big wheel, a coaster with a train that climbs, drops and loops, a carousel
## or a big top, a path with guests, lamps and flags, clouds, birds and
## balloons. Morning, noon, sunset and a lit-up night pass slowly, with
## fireworks at night. It never reads the clock.
##
## No image files and no other scripts, so it is there on the first frame.
## Every shape is a small textured quad on one of a few canvas items, so the
## GPU gets a few dozen draw calls, not hundreds. What does not move is built
## once per light mood and kept; only the moving parts are drawn again, about
## 30 times a second. Bulbs that chase are three kept layers whose brightness
## changes. It stops when hidden or when the app is in the background, and
## stands still at noon when reduce motion is on. The big rides keep out of
## keep_clear (the buttons), and the sky behind calm (the name) stays clear.

const FRAME_S: float = 1.0 / 30.0
## One whole day, in seconds.
const CYCLE_S: float = 240.0
## Where the day starts: a bright late morning.
const START_U: float = 0.14
const CANDY: Array[Color] = [
	Color("ff9326"), Color("ffd02e"), Color("4edba6"), Color("38b6ff"), Color("8450e6"), Color("ff8fc4"), Color("f0353f"),
]
const SKIN: Array[Color] = [Color("f6d2b0"), Color("e0ac7e"), Color("b07a4f"), Color("7a4e2f"), Color("ffe0c4")]
const NAVY: Color = Color("22305c")
const WHITE: Color = Color("ffffff")
const RED: Color = Color("f0353f")
const GOLD: Color = Color("ffd02e")
const BULB: Color = Color("fff1b8")
const WARM: Color = Color("ffc870")

# The day in key frames: when, sky top, horizon, the light on things, the rim
# light (alpha is its strength), and how much the lamps glow.
const KEY_U: Array[float] = [0.0, 0.1, 0.42, 0.53, 0.6, 0.68, 0.92, 1.0]
const KEY_TOP: Array[Color] = [
	Color("7cc8f2"), Color("4db7f5"), Color("4db7f5"), Color("4a78cf"), Color("2c2f7c"), Color("0d1240"), Color("0d1240"), Color("7cc8f2"),
]
const KEY_LOW: Array[Color] = [
	Color("ffe1c6"), Color("d9f3ff"), Color("d9f3ff"), Color("ffa062"), Color("d0628f"), Color("43307e"), Color("43307e"), Color("ffe1c6"),
]
const KEY_TINT: Array[Color] = [
	Color(1.0, 0.95, 0.9), Color(1, 1, 1), Color(1, 1, 1), Color(0.86, 0.85, 0.98), Color(0.56, 0.52, 0.8), Color(0.3, 0.33, 0.56), Color(0.3, 0.33, 0.56), Color(1.0, 0.95, 0.9),
]
const KEY_RIM: Array[Color] = [
	Color(1.0, 0.85, 0.7, 0.5), Color(1.0, 1.0, 0.9, 0.3), Color(1.0, 1.0, 0.9, 0.3), Color(1.0, 0.62, 0.3, 0.9), Color(1.0, 0.5, 0.55, 0.45), Color(0.62, 0.72, 1.0, 0.28), Color(0.62, 0.72, 1.0, 0.28), Color(1.0, 0.85, 0.7, 0.5),
]
const KEY_LAMP: Array[float] = [0.15, 0.0, 0.0, 0.25, 0.75, 1.0, 1.0, 0.15]

# The canvas items, in drawing order.
enum { SKY, STARS_A, STARS_B, CLOUD_0, CLOUD_1, CLOUD_2, CLOUD_3, CLOUD_4, CLOUD_5, FAR_RIDES, FAR, FIRE, NEAR, SHADOW, MID, TB_0, TB_1, TB_2, TRAIN, WHEEL, WB_0, WB_1, WB_2, RIDES, TREES, FRONT, PEOPLE, GLOW, TH_0, TH_1, TH_2, WH_0, WH_1, WH_2, STRING_GLOW, ITEM_COUNT }
const CLOUDS: Array[Vector3] = [
	Vector3(0.1, 0.16, 0.5), Vector3(0.46, 0.08, 0.4), Vector3(0.72, 0.22, 0.35), Vector3(0.94, 0.12, 0.55), Vector3(0.3, 0.27, 0.93), Vector3(0.82, 0.34, 0.8),
]
const UV_SOLID: PackedVector2Array = [Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5)]
const UV_SOLID3: PackedVector2Array = [Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5)]
const UV_FULL: PackedVector2Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]

## Rects in this control's space that the buttons cover.
var keep_clear: Array[Rect2] = []:
	set(value):
		keep_clear = value
		_dirty = true
		queue_redraw()
## The rect of the name, in this control's space: the sky behind it stays calm.
var calm: Rect2 = Rect2():
	set(value):
		calm = value
		_dirty = true
		queue_redraw()
## The time of day, 0 to 1 (0.1 to 0.42 is full day, 0.68 to 0.92 night).
var day_u: float = START_U
## Seconds of motion so far. Tests and pictures may set it.
var time_s: float = 0.0

var _since: float = 0.0
var _dirty: bool = true
var _laid_for: Vector2 = Vector2.ZERO

# Drawing: one texture with a round dot (its middle is plain white, so flat
# shapes use it too), one soft glow, and an additive material for light.
var _dot: GradientTexture2D
var _soft: GradientTexture2D
var _add: CanvasItemMaterial
var _rids: Array[RID] = []
var _par: PackedFloat32Array = PackedFloat32Array()
var _ci: RID
var _tex: RID
var _xf: Transform2D = Transform2D.IDENTITY
var _px: float = 1.0
# Kept layers: the mood each was built for, and which to build next.
var _built: PackedFloat32Array = PackedFloat32Array()
var _next_mood: int = 0

# The look of the moment, set at the top of each draw.
var _top: Color
var _low: Color
var _tint: Color
var _rim: Color
var _lamp: float = 0.0
var _day: float = 1.0
var _night: float = 0.0
var _arc: float = 0.0
var _drift: float = 0.0
var _mood: float = 0.0
var _shade_dx: float = 0.0
var _shade_dy: float = 0.1
var _shade_a: float = 0.0

# Layout, in pixels, made again when the size, keep_clear or calm changes.
var _s: float = 1.0
var _ground: float = 0.0
var _path_y: float = 0.0
var _wheel_c: Vector2 = Vector2.ZERO
var _wheel_r: float = 0.0
var _carousel: Vector2 = Vector2.ZERO
var _carousel_r: float = 0.0
var _tent: Vector2 = Vector2.ZERO
var _tent_s: float = 0.0
var _track: PackedVector2Array = PackedVector2Array()
var _track_len: PackedFloat32Array = PackedFloat32Array()
var _crest: int = 0
var _station: Rect2 = Rect2()
var _tunnel: Vector2 = Vector2.ZERO
var _loop_c: Vector2 = Vector2.ZERO
var _loop_r: float = 0.0
## The sun's way across the sky, kept out from behind the name and buttons.
var _sun_a: float = 0.0
var _sun_b: float = 0.0
## The highest the sun goes: under the name where its way passes below it.
var _sun_top: float = 0.0
var _moon: Vector2 = Vector2.ZERO
var _calm_big: Rect2 = Rect2()
var _trees: Array[Vector3] = []
var _lamps: PackedFloat32Array = PackedFloat32Array()
var _train_d: float = 0.0
var _train_v: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_dot = _radial(256, PackedFloat32Array([0.0, 0.97, 1.0]), PackedColorArray([WHITE, WHITE, Color(1, 1, 1, 0)]))
	_soft = _radial(64, PackedFloat32Array([0.0, 0.18, 0.5, 1.0]), PackedColorArray([WHITE, Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)]))
	_add = CanvasItemMaterial.new()
	_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var item: RID = get_canvas_item()
	_par.resize(ITEM_COUNT)
	_built.resize(ITEM_COUNT)
	for i: int in ITEM_COUNT:
		var rid: RID = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(rid, item)
		RenderingServer.canvas_item_set_draw_index(rid, i)
		if i >= GLOW:
			RenderingServer.canvas_item_set_material(rid, _add.get_rid())
		_rids.append(rid)
		_built[i] = -1.0
	for i: int in ITEM_COUNT:
		_par[i] = 0.6
	_par[SKY] = 0.0
	_par[STARS_A] = 0.05
	_par[STARS_B] = 0.05
	_par[FAR_RIDES] = 0.15
	_par[FAR] = 0.15
	_par[FIRE] = 0.15
	_par[NEAR] = 0.35
	_par[FRONT] = 1.0
	_par[PEOPLE] = 1.0
	_par[STRING_GLOW] = 1.0
	set_process(true)


func _radial(px: int, offsets: PackedFloat32Array, colors: PackedColorArray) -> GradientTexture2D:
	var g: Gradient = Gradient.new()
	g.offsets = offsets
	g.colors = colors
	var t: GradientTexture2D = GradientTexture2D.new()
	t.gradient = g
	t.width = px
	t.height = px
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


func _process(delta: float) -> void:
	if UiScale.reduce_motion or not is_visible_in_tree():
		return
	var step: float = minf(delta, 0.1)
	advance(step)
	_since += step
	if _since >= FRAME_S:
		_since = 0.0
		queue_redraw()


## Moves the day, the clouds and the train on by seconds (pictures and tests
## use it to show a moment).
func advance(seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		var step: float = minf(left, FRAME_S)
		left -= step
		time_s += step
		day_u = fposmod(day_u + step / CYCLE_S, 1.0)
		if _dirty or _laid_for != size:
			_layout()
		_move_train(step)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		set_process(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		set_process(true)
	elif what == NOTIFICATION_RESIZED:
		_dirty = true
		queue_redraw()
	elif what == NOTIFICATION_PREDELETE:
		for rid: RID in _rids:
			RenderingServer.free_rid(rid)
		_rids.clear()


# The day -----------------------------------------------------------------------

func _set_light() -> void:
	var u: float = START_U + 0.06 if UiScale.reduce_motion else day_u
	var i: int = 0
	while i < KEY_U.size() - 2 and u > KEY_U[i + 1]:
		i += 1
	var f: float = smoothstep(0.0, 1.0, clampf((u - KEY_U[i]) / maxf(KEY_U[i + 1] - KEY_U[i], 0.0001), 0.0, 1.0))
	_top = KEY_TOP[i].lerp(KEY_TOP[i + 1], f)
	_low = KEY_LOW[i].lerp(KEY_LOW[i + 1], f)
	_tint = KEY_TINT[i].lerp(KEY_TINT[i + 1], f)
	_rim = KEY_RIM[i].lerp(KEY_RIM[i + 1], f)
	_lamp = lerpf(KEY_LAMP[i], KEY_LAMP[i + 1], f)
	_day = clampf(1.0 - _lamp * 1.4, 0.0, 1.0)
	_night = clampf((_lamp - 0.5) * 2.0, 0.0, 1.0)
	_arc = clampf(u / 0.62, 0.0, 1.0)
	_drift = 0.0 if UiScale.reduce_motion else sin(time_s * 0.06) * 14.0 * _s
	# Shadows fall away from the sun: long when it is low, short at noon.
	var high: float = sin(_arc * PI)
	_shade_dx = (0.5 - _arc) * (0.6 + 2.6 * (1.0 - high))
	_shade_dy = 0.06 + 0.1 * (1.0 - high)
	_shade_a = 0.26 * _day
	# The kept layers are built again when the light has changed this much.
	_mood = _tint.r * 3.0 + _tint.g * 5.0 + _tint.b * 7.0 + _lamp * 11.0 + _rim.a * 4.0 + _top.b * 2.0 + _low.r * 2.0 + (0.5 if _shade_dx > 0.0 else 0.0)


## The mood a kept layer is built for: shadows also follow the sun.
func _sig(i: int) -> float:
	return _mood + (snappedf(_arc, 1.0 / 90.0) * 6.0 if i == SHADOW else 0.0)


## A surface color in the light of the moment, hazed toward the horizon with
## distance (0 near, 1 far).
func _c(col: Color, far: float = 0.0) -> Color:
	var lit: Color = Color(col.r * _tint.r, col.g * _tint.g, col.b * _tint.b, col.a)
	var haze: Color = _low.lerp(_top, 0.25)
	return Color(lit.lerp(haze, far * 0.7), col.a)


## Paint that lights up at night: the color by day, glowing after dark.
func _e(col: Color, k: float = 1.0) -> Color:
	return _c(col).lerp(col.lerp(WARM, 0.15).lightened(0.15), _lamp * k)


## The side of a thing that faces the sun (or the moon), in the rim light.
func _lit(col: Color, k: float = 1.0) -> Color:
	return _c(col).lerp(Color(_rim, col.a), _rim.a * k)


func _sun_pos() -> Vector2:
	var h: float = size.y
	return Vector2(lerpf(_sun_a, _sun_b, _arc), maxf(_ground - 0.34 * h - sin(_arc * PI) * h * 0.26 + h * 0.04, _sun_top))


## Where the shadow of a point at height above foot falls on the lawn.
func _shade(p: Vector2, foot: float) -> Vector2:
	var up: float = maxf(foot - p.y, 0.0)
	return Vector2(p.x + up * _shade_dx, foot + up * _shade_dy)


# Layout ------------------------------------------------------------------------

func _layout() -> void:
	_dirty = false
	_laid_for = size
	var w: float = size.x
	var h: float = size.y
	if w < 2.0 or h < 2.0:
		return
	_s = h / 900.0
	_ground = h * 0.79
	_path_y = _ground + h * 0.095
	if is_inside_tree():
		var scale_x: float = absf(get_global_transform_with_canvas().get_scale().x)
		_px = clampf(1.0 / maxf(scale_x, 0.01), 0.3, 3.0)
	# The widest stretch of ground the buttons leave free, left of them, and
	# what is left on the right.
	var lo: float = w
	var hi: float = 0.0
	for r: Rect2 in keep_clear:
		if r.end.y > h * 0.3 and r.size.x < w * 0.8:
			lo = minf(lo, r.position.x)
			hi = maxf(hi, r.end.x)
	if hi <= lo:
		lo = w * 0.62
		hi = w * 0.9
	var left_w: float = lo - 8.0 * _s
	var right_x: float = hi + 8.0 * _s
	var right_w: float = w - right_x
	_calm_big = calm.grow(24.0 * _s) if calm.has_area() else Rect2()
	_trees.clear()
	_lamps = PackedFloat32Array()
	if right_w >= w * 0.22:
		# Buttons in the middle: the wheel on the left, the coaster on the right.
		var roof_l: float = _roof(0.0, left_w)
		_wheel_r = minf(minf(h * 0.25, left_w * 0.3), maxf((_ground - roof_l) / 2.45, h * 0.13))
		_wheel_c = Vector2(maxf(left_w * 0.36, _wheel_r * 1.2), _ground - _wheel_r * 1.33)
		_carousel_r = minf(h * 0.08, left_w * 0.085)
		_carousel = Vector2(left_w * 0.8, _ground + 6.0 * _s)
		var roof_r: float = _roof(right_x, w)
		_make_track(right_x + right_w * 0.03, right_w * 0.84, minf(minf(h * 0.42, right_w * 0.46), (_ground - roof_r) * 0.92))
		_sun_range(maxf(right_x + right_w * 0.2, _calm_big.end.x + 60.0 * _s), w - right_w * 0.1, right_x, w)
		_tent_s = 0.0
		_trees.append(Vector3(left_w * 0.02, _ground + 10.0 * _s, 150.0 * _s))
		_trees.append(Vector3(lo + 6.0 * _s, _ground + 14.0 * _s, 130.0 * _s))
		_trees.append(Vector3(w - 4.0 * _s, _ground + 10.0 * _s, 170.0 * _s))
	else:
		# Buttons on the right: the wheel and the coaster share the left under
		# the name, a big top and trees stand right of the buttons.
		var roof: float = _roof(0.0, left_w)
		var room: float = _ground - roof
		_wheel_r = minf(minf(h * 0.27, left_w * 0.2), maxf(room / 2.45, h * 0.13))
		_wheel_c = Vector2(_wheel_r * 1.25, _ground - _wheel_r * 1.33)
		var cx: float = _wheel_c.x + _wheel_r * 1.45
		_make_track(cx, left_w - cx, minf(minf(h * 0.42, (left_w - cx) * 0.5), maxf(room * 0.92, h * 0.2)))
		_sun_range(_calm_big.end.x + 70.0 * _s if _calm_big.has_area() else left_w * 0.62, left_w - 50.0 * _s, right_x, w)
		_carousel_r = 0.0
		_tent_s = clampf(right_w / (230.0 * _s), 0.0, 1.0) * _s
		_tent = Vector2(right_x + right_w * 0.55, _ground + 4.0 * _s)
		_trees.append(Vector3(_wheel_c.x - _wheel_r * 1.1, _ground + 12.0 * _s, 150.0 * _s))
		_trees.append(Vector3(cx - 6.0 * _s, _ground + 16.0 * _s, 110.0 * _s))
		_trees.append(Vector3(w + 20.0 * _s, _ground + 10.0 * _s, 190.0 * _s))
	var n: int = maxi(2, int(w / (330.0 * _s)))
	for i: int in n + 1:
		_lamps.append((float(i) + 0.5) * w / float(n + 1))
	for i: int in ITEM_COUNT:
		_built[i] = -1.0
	_build_kept()


## The lowest edge of the name over the span x0 to x1, or the top of the
## screen when the name is not over it.
func _roof(x0: float, x1: float) -> float:
	if not _calm_big.has_area() or _calm_big.end.x < x0 or _calm_big.position.x > x1:
		return 0.0
	return _calm_big.end.y


## Picks the sun's way across the sky, from a to b, or across the spare span
## right of the buttons when that is too narrow. The moon sits where the
## evening sun would, clear of the name.
func _sun_range(a: float, b: float, spare_a: float, spare_b: float) -> void:
	if b - a < 120.0 * _s:
		a = spare_a + (spare_b - spare_a) * 0.25
		b = spare_b - (spare_b - spare_a) * 0.15
	_sun_a = a
	_sun_b = maxf(b, a + 1.0)
	_sun_top = 0.0
	if _calm_big.has_area() and _sun_a < _calm_big.end.x + 60.0 * _s and _sun_b > _calm_big.position.x - 60.0 * _s:
		_sun_top = _calm_big.end.y + 56.0 * _s
	_moon = Vector2(lerpf(_sun_a, _sun_b, 0.7), size.y * 0.2)
	if _calm_big.has_area() and _calm_big.grow(60.0 * _s).has_point(_moon):
		_moon.y = minf(_calm_big.position.y - 70.0 * _s, size.y * 0.2)
		if _moon.y < 60.0 * _s:
			_moon = Vector2(_sun_b, _calm_big.end.y + 80.0 * _s)


## The coaster's track: a station, a lift hill, a drop, a loop, an airtime
## hill, and a tunnel into a mound at the end, so it never ends in the air.
func _make_track(x0: float, cw: float, ch: float) -> void:
	_track = PackedVector2Array()
	_track_len = PackedFloat32Array()
	if cw < 60.0 * _s:
		return
	var g: float = _ground - 4.0 * _s
	var p: Callable = func(x: float, y: float) -> Vector2: return Vector2(x0 + x * cw, g - y * ch)
	_loop_r = minf(0.2 * ch, 0.1 * cw)
	var lb: Vector2 = p.call(0.64, 0.0)
	_loop_c = Vector2(lb.x, g - 0.05 * ch - _loop_r)
	var foot: float = _loop_c.y + _loop_r
	var head: PackedVector2Array = PackedVector2Array([
		p.call(0.0, 0.05), p.call(0.12, 0.05), p.call(0.19, 0.22), p.call(0.28, 0.8), p.call(0.34, 0.96),
		p.call(0.4, 0.92), p.call(0.48, 0.42), p.call(0.54, 0.08), Vector2(_loop_c.x - _loop_r * 0.3, foot),
	])
	_add_curve(head)
	_crest = 0
	for i: int in _track.size():
		if _track[i].y < _track[_crest].y:
			_crest = i
	var steps: int = 36
	for i: int in range(1, steps + 1):
		var k: float = float(i) / float(steps)
		var a: float = PI * 0.5 - TAU * k
		_track.append(_loop_c + Vector2(cos(a) * _loop_r + lerpf(-0.3, 0.3, k) * _loop_r, sin(a) * _loop_r))
	var tail: PackedVector2Array = PackedVector2Array([
		Vector2(_loop_c.x + _loop_r * 0.3, foot), p.call(0.79, 0.12), p.call(0.85, 0.4), p.call(0.9, 0.38), p.call(0.95, 0.1), p.call(1.0, 0.05),
	])
	var from: int = _track.size()
	_add_curve(tail)
	if from < _track.size():
		_track.remove_at(from)
	_tunnel = p.call(1.0, 0.0)
	_station = Rect2(p.call(0.0, 0.05) + Vector2(-6.0 * _s, -46.0 * _s), Vector2(0.13 * cw + 12.0 * _s, 46.0 * _s))
	var total: float = 0.0
	_track_len.append(0.0)
	for i: int in range(1, _track.size()):
		total += _track[i].distance_to(_track[i - 1])
		_track_len.append(total)
	_train_d = fposmod(_train_d, maxf(total, 1.0))


## Adds a smooth curve through pts (Catmull-Rom), without repeating its start
## when the track already has points.
func _add_curve(pts: PackedVector2Array) -> void:
	var n: int = pts.size()
	for i: int in n - 1:
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[i + 1]
		var d: Vector2 = pts[mini(i + 2, n - 1)]
		var k0: int = 0 if i == 0 and _track.is_empty() else 1
		for k: int in range(k0, 11):
			var t: float = float(k) / 10.0
			var t2: float = t * t
			var t3: float = t2 * t
			_track.append(0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (3.0 * b - a - 3.0 * c + d) * t3))


func _move_train(delta: float) -> void:
	if _track_len.size() < 2:
		return
	var total: float = _track_len[_track_len.size() - 1]
	var i: int = _index_at(_train_d)
	var lift: float = 80.0 * _s
	if i <= _crest:
		_train_v = lift
	else:
		var drop: float = maxf(0.0, _track[i].y - _track[_crest].y)
		_train_v = sqrt(lift * lift + 2.0 * 1400.0 * _s * drop)
	_train_d += _train_v * delta
	if _train_d > total + 160.0 * _s:
		_train_d = 0.0


func _index_at(d: float) -> int:
	var lo: int = 0
	var hi: int = _track_len.size() - 1
	while hi - lo > 1:
		var mid: int = (lo + hi) >> 1
		if _track_len[mid] <= d:
			lo = mid
		else:
			hi = mid
	return lo


func _track_at(d: float) -> Transform2D:
	var i: int = _index_at(clampf(d, 0.0, _track_len[_track_len.size() - 1]))
	var j: int = mini(i + 1, _track.size() - 1)
	var span: float = maxf(_track_len[j] - _track_len[i], 0.001)
	var at: Vector2 = _track[i].lerp(_track[j], clampf((d - _track_len[i]) / span, 0.0, 1.0))
	var dir: Vector2 = (_track[j] - _track[i]).normalized() if j != i else Vector2.RIGHT
	return Transform2D(dir.angle(), at)


# Shapes ------------------------------------------------------------------------
# Every shape is one or a few quads or triangles with the dot texture, so the
# renderer joins them into one draw call per canvas item.

func _begin(item: int) -> void:
	_ci = _rids[item]
	_tex = (_soft if item >= GLOW else _dot).get_rid()
	_xf = Transform2D.IDENTITY
	RenderingServer.canvas_item_clear(_ci)


func _q(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	RenderingServer.canvas_item_add_primitive(_ci, PackedVector2Array([_xf * a, _xf * b, _xf * c, _xf * d]), PackedColorArray([ca, cb, cc, cd]), UV_SOLID, _tex)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	_q(a, b, c, d, col, col, col, col)


func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	RenderingServer.canvas_item_add_primitive(_ci, PackedVector2Array([_xf * a, _xf * b, _xf * c]), PackedColorArray([col, col, col]), UV_SOLID3, _tex)


func _rect(r: Rect2, col: Color) -> void:
	_quad(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), col)


## A round dot, or an ellipse when ry is given. On a light layer it is soft.
func _dotc(c: Vector2, r: float, col: Color, ry: float = -1.0) -> void:
	var v: float = r if ry < 0.0 else ry
	var p: Vector2 = _xf * c
	RenderingServer.canvas_item_add_primitive(_ci, PackedVector2Array([p + Vector2(-r, -v), p + Vector2(r, -v), p + Vector2(r, v), p + Vector2(-r, v)]), PackedColorArray([col, col, col, col]), UV_FULL, _tex)


## A line with a one pixel soft edge on each side.
func _ln(a: Vector2, b: Vector2, col: Color, w: float, soft: bool = true) -> void:
	var d: Vector2 = b - a
	var l: float = d.length()
	if l < 0.001:
		return
	var n: Vector2 = Vector2(-d.y, d.x) / l
	if not soft:
		var hw0: float = w * 0.5
		_quad(a + n * hw0, b + n * hw0, b - n * hw0, a - n * hw0, col)
		return
	var hw: float = maxf(w * 0.5 - _px * 0.5, 0.0)
	var fw: float = hw + _px
	var clear: Color = Color(col, 0.0)
	if hw > 0.0:
		_quad(a + n * hw, b + n * hw, b - n * hw, a - n * hw, col)
	_q(a + n * fw, b + n * fw, b + n * hw, a + n * hw, clear, clear, col, col)
	_q(a - n * hw, b - n * hw, b - n * fw, a - n * fw, col, col, clear, clear)


func _pl(pts: PackedVector2Array, col: Color, w: float, soft: bool = true, joints: bool = false) -> void:
	for i: int in range(1, pts.size()):
		_ln(pts[i - 1], pts[i], col, w, soft)
		if joints and i + 1 < pts.size():
			_dotc(pts[i], w * 0.5, col)


func _curve(c: Vector2, r: float, a0: float, a1: float, segs: int, col: Color, w: float) -> void:
	var prev: Vector2 = c + Vector2(cos(a0), sin(a0)) * r
	for k: int in range(1, segs + 1):
		var a: float = lerpf(a0, a1, float(k) / float(segs))
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * r
		_ln(prev, p, col, w)
		prev = p


## A rectangle with round corners (opaque colors only: the parts overlap).
func _rrect(r: Rect2, radius: float, col: Color) -> void:
	var rad: float = minf(radius, minf(r.size.x, r.size.y) * 0.5)
	_rect(Rect2(r.position.x, r.position.y + rad, r.size.x, r.size.y - rad * 2.0), col)
	_rect(Rect2(r.position.x + rad, r.position.y, r.size.x - rad * 2.0, r.size.y), col)
	for p: Vector2 in [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]:
		_dotc(p, rad, col)


## A filled shape around a middle point (convex, or star shaped from there).
func _fan(c: Vector2, pts: PackedVector2Array, col: Color) -> void:
	for i: int in pts.size() - 1:
		_tri(c, pts[i], pts[i + 1], col)


func _set_items() -> void:
	var lamp_on: bool = _lamp > 0.02
	for i: int in ITEM_COUNT:
		var off: Vector2 = Vector2(_drift * _par[i], 0.0)
		if i == WHEEL or i == WB_0 or i == WB_1 or i == WB_2 or i == WH_0 or i == WH_1 or i == WH_2:
			var spin: float = 0.0 if UiScale.reduce_motion else time_s * 0.16
			RenderingServer.canvas_item_set_transform(_rids[i], Transform2D(spin, _wheel_c + off))
		elif i >= CLOUD_0 and i <= CLOUD_5:
			RenderingServer.canvas_item_set_transform(_rids[i], Transform2D(0.0, _cloud_at(i - CLOUD_0) + Vector2(_drift * 0.15, 0.0)))
		else:
			RenderingServer.canvas_item_set_transform(_rids[i], Transform2D(0.0, off))
	# Bulbs that chase: three layers take turns being brightest.
	for k: int in 3:
		var on: float = 0.0 if UiScale.reduce_motion else 0.5 + 0.5 * sin(time_s * 6.0 - k * TAU / 3.0)
		var b: float = _lamp * (0.45 + 0.55 * on)
		for item: int in [TB_0 + k, WB_0 + k]:
			RenderingServer.canvas_item_set_visible(_rids[item], lamp_on)
			RenderingServer.canvas_item_set_modulate(_rids[item], Color(1, 1, 1, b))
		for item: int in [TH_0 + k, WH_0 + k]:
			RenderingServer.canvas_item_set_visible(_rids[item], lamp_on)
			RenderingServer.canvas_item_set_modulate(_rids[item], Color(1, 1, 1, b * 0.9))
	RenderingServer.canvas_item_set_visible(_rids[STRING_GLOW], lamp_on)
	RenderingServer.canvas_item_set_modulate(_rids[STRING_GLOW], Color(1, 1, 1, _lamp))
	for k: int in 2:
		var twinkle: float = 0.0 if UiScale.reduce_motion else sin(time_s * 1.7 + k * PI)
		RenderingServer.canvas_item_set_visible(_rids[STARS_A + k], _night > 0.0)
		RenderingServer.canvas_item_set_modulate(_rids[STARS_A + k], Color(1, 1, 1, _night * (0.7 + 0.3 * twinkle)))
	for i: int in 6:
		RenderingServer.canvas_item_set_modulate(_rids[CLOUD_0 + i], Color(1, 1, 1, _cloud_alpha(i)))


# Drawing -----------------------------------------------------------------------

func _draw() -> void:
	if _dirty or _laid_for != size:
		_layout()
	if _rids.is_empty() or size.x < 2.0:
		return
	_set_light()
	_set_items()
	# One kept layer whose light is out of date is built again each frame. A
	# jump in the time of day (a picture, a test) builds them all at once.
	var jump: bool = false
	for i: int in ITEM_COUNT:
		jump = jump or (_is_mood(i) and absf(_built[i] - _sig(i)) > 1.0)
	if jump:
		_build_kept()
	for tries: int in ITEM_COUNT:
		var i: int = _next_mood
		_next_mood = (_next_mood + 1) % ITEM_COUNT
		if _is_mood(i) and absf(_built[i] - _sig(i)) > 0.02:
			_build(i)
			break
	_paint_sky()
	_paint_far_rides()
	_paint_fireworks()
	_paint_train()
	_paint_rides()
	_paint_people()
	_paint_glow()


func _is_mood(i: int) -> bool:
	return (i >= CLOUD_0 and i <= CLOUD_5) or i == FAR or i == NEAR or i == SHADOW or i == MID or i == WHEEL or i == TREES or i == FRONT


## Builds every kept layer: on a new layout, everything at once.
func _build_kept() -> void:
	if _rids.is_empty():
		return
	_set_light()
	for i: int in ITEM_COUNT:
		if _is_mood(i):
			_build(i)
	_build_stars()
	_build_bulbs()


func _build(i: int) -> void:
	_built[i] = _sig(i)
	_begin(i)
	if i >= CLOUD_0 and i <= CLOUD_5:
		_cloud(CLOUDS[i - CLOUD_0].z * 100.0 * _s, 0.6 if i < CLOUD_4 else 0.25)
	match i:
		FAR:
			_hills(_ground - size.y * 0.2, 0.55, Color("8fcf7a"), 1.3, 0.6)
		NEAR:
			_hills(_ground - size.y * 0.09, 0.2, Color("7cc95e"), 2.1, 2.4)
			_lawn()
		SHADOW:
			_shadows()
		MID:
			if _tent_s > 0.0:
				_big_top(_tent, _tent_s)
			_coaster()
			_wheel_stand()
		WHEEL:
			_wheel()
		TREES:
			for k: int in _trees.size():
				var t: Vector3 = _trees[k]
				_tree(Vector2(t.x, t.y), t.z)
		FRONT:
			_front()


func _paint_sky() -> void:
	_begin(SKY)
	var w: float = size.x
	var h: float = size.y
	var mid: Color = _top.lerp(_low, 0.55)
	var y_mid: float = _ground * 0.55
	_q(Vector2(-40.0 * _s, -10.0), Vector2(w + 40.0 * _s, -10.0), Vector2(w + 40.0 * _s, y_mid), Vector2(-40.0 * _s, y_mid), _top, _top, mid, mid)
	_q(Vector2(-40.0 * _s, y_mid), Vector2(w + 40.0 * _s, y_mid), Vector2(w + 40.0 * _s, _ground + 2.0), Vector2(-40.0 * _s, _ground + 2.0), mid, mid, _low, _low)
	_rect(Rect2(-40.0 * _s, _ground, w + 80.0 * _s, h - _ground + 10.0), _c(Color("7fcb4f")))
	# The sun goes over in the day, the moon comes out at night.
	var sun: Vector2 = _sun_pos()
	_birds()
	if _day > 0.0:
		var low_sun: float = smoothstep(0.7, 0.95, _arc)
		_dotc(sun, 56.0 * _s, Color(Color(1.0, 0.97, 0.75).lerp(Color(1.0, 0.78, 0.55), low_sun), _day))
		_dotc(sun, 46.0 * _s, Color(Color(1.0, 0.84, 0.25).lerp(Color(1.0, 0.5, 0.25), low_sun), _day))
	if _night > 0.0:
		_crescent(_moon, 36.0 * _s, Color(1.0, 0.97, 0.86, _night))


## A crescent moon: the part of a disc outside a second, offset disc.
func _crescent(c: Vector2, r: float, col: Color) -> void:
	var o: Vector2 = Vector2(0.42, -0.22) * r
	var r2: float = r * 0.86
	var pts: PackedVector2Array = PackedVector2Array()
	# Where the two circles cross, found by walking the outer one.
	var a_top: float = -PI * 0.5
	var a_bot: float = PI * 0.5
	var inside: Callable = func(a: float) -> bool: return (Vector2(cos(a), sin(a)) * r).distance_to(o) < r2
	for k: int in 64:
		var a: float = -PI * 0.5 + PI * float(k) / 63.0
		if inside.call(a):
			a_top = a
			break
	for k: int in 64:
		var a: float = PI * 0.5 - PI * float(k) / 63.0
		if inside.call(a):
			a_bot = a
			break
	var p_top: Vector2 = Vector2(cos(a_top), sin(a_top)) * r
	var p_bot: Vector2 = Vector2(cos(a_bot), sin(a_bot)) * r
	var b_top: float = (p_top - o).angle()
	var b_bot: float = (p_bot - o).angle()
	if b_bot < b_top:
		b_bot += TAU
	# The outer edge the long way round, then the inner edge back.
	var a0: float = a_bot
	var a1: float = a_top + TAU
	for k: int in 25:
		var a: float = lerpf(a0, a1, float(k) / 24.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	for k: int in 25:
		var b: float = lerpf(b_top, b_bot, float(k) / 24.0)
		pts.append(c + o + Vector2(cos(b), sin(b)) * r2)
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	for t: int in range(0, idx.size(), 3):
		_tri(pts[idx[t]], pts[idx[t + 1]], pts[idx[t + 2]], col)


func _build_stars() -> void:
	var w: float = size.x
	var sky_h: float = _ground - 0.3 * size.y
	for k: int in 2:
		_begin(STARS_A + k)
		for i: int in range(k, 90, 2):
			var p: Vector2 = Vector2(fposmod(float(i) * 0.6180339 * w, w), fposmod(float(i) * 0.4142135 * 977.0 * _s, sky_h))
			if _calm_big.has_point(p):
				continue
			var r: float = (1.2 + fposmod(i * 0.37, 1.0) * 1.6) * _s
			_dotc(p, r * 2.4, Color(0.8, 0.85, 1.0, 0.18))
			_dotc(p, r, Color(1, 1, 0.92))


func _cloud_at(i: int) -> Vector2:
	var sp: Vector3 = CLOUDS[i]
	var far: bool = i < 4
	var speed: float = 4.0 if far else 9.0
	var span: float = size.x + 500.0 * _s
	var x: float = fposmod(sp.x * size.x + time_s * speed * _s * (1.0 + 0.2 * i) + 250.0 * _s, span) - 250.0 * _s
	return Vector2(x, size.y * sp.y)


## Clouds fade while they pass behind the name, so it always has calm sky.
func _cloud_alpha(i: int) -> float:
	if not _calm_big.has_area():
		return 1.0
	var r: float = CLOUDS[i].z * 100.0 * _s
	var at: Vector2 = _cloud_at(i) + Vector2(_drift * 0.15, 0.0)
	var box: Rect2 = Rect2(at + Vector2(-1.3 * r, -0.95 * r), Vector2(2.6 * r, 1.8 * r))
	var cut: Rect2 = box.intersection(_calm_big.grow(30.0 * _s))
	if not cut.has_area():
		return 1.0
	return 1.0 - clampf(cut.get_area() / maxf(box.get_area(), 1.0) * 5.0, 0.0, 1.0)


## A round cloud with a soft shaded belly, around its own middle. At night it
## stays light, lit by the moon.
func _cloud(r: float, far: float) -> void:
	var lit: Color = _c(WHITE, far * 0.3).lerp(_low, 0.15).lerp(_top.lerp(Color("b8b4e8"), 0.3), _night * 0.85)
	var shade: Color = _c(Color("cfe3f5"), far * 0.3).lerp(_low, 0.3).lerp(_top.lerp(Color("b8b4e8"), 0.12), _night * 0.85)
	var edge: Color = lit.lerp(Color(_rim, 1.0), _rim.a * 0.5)
	var puffs: Array[Vector3] = [Vector3(-0.75, 0.15, 0.48), Vector3(-0.3, -0.18, 0.62), Vector3(0.25, -0.3, 0.72), Vector3(0.78, 0.05, 0.5), Vector3(0.0, 0.2, 0.55)]
	for p: Vector3 in puffs:
		_dotc(Vector2(p.x, p.y + 0.12) * r, p.z * r, shade)
	for p: Vector3 in puffs:
		_dotc(Vector2(p.x, p.y - 0.03) * r, p.z * r * 0.9, edge)
	for p: Vector3 in puffs:
		_dotc(Vector2(p.x - 0.02, p.y + 0.01) * r, p.z * r * 0.86, lit)


## Far rides in the haze along the horizon: a drop tower, a swing tower and a
## second coaster, with dots of light at night.
func _paint_far_rides() -> void:
	_begin(FAR_RIDES)
	var w: float = size.x
	var base: float = _ground - size.y * 0.16
	var col: Color = _c(Color("9fb8d8"), 0.85)
	var spots: Array[float] = [0.08, 0.3, 0.55, 0.78, 0.97]
	for i: int in spots.size():
		var x: float = spots[i] * w
		match i % 3:
			0:
				var top: float = base - size.y * 0.3
				_rect(Rect2(x - 6.0 * _s, top, 12.0 * _s, base - top), col)
				_dotc(Vector2(x, top), 12.0 * _s, col)
				var ring: float = base - (0.5 + 0.45 * sin(time_s * 0.5 + i)) * (base - top) * 0.8 - 20.0 * _s
				_rect(Rect2(x - 22.0 * _s, ring, 44.0 * _s, 12.0 * _s), col.darkened(0.08))
			1:
				var top2: float = base - size.y * 0.2
				_rect(Rect2(x - 5.0 * _s, top2, 10.0 * _s, base - top2), col)
				var spin: float = time_s * 1.2
				_tri(Vector2(x, top2 - 22.0 * _s), Vector2(x + 40.0 * _s, top2 + 6.0 * _s), Vector2(x - 40.0 * _s, top2 + 6.0 * _s), col)
				for k: int in 6:
					var a: float = spin + TAU * k / 6.0
					var tip: Vector2 = Vector2(x + cos(a) * 48.0 * _s, top2 + 30.0 * _s + sin(a) * 6.0 * _s)
					_ln(Vector2(x + cos(a) * 34.0 * _s, top2 + 6.0 * _s), tip, col, 2.0 * _s)
					_dotc(tip, 4.0 * _s, col)
			2:
				var pts: PackedVector2Array = PackedVector2Array()
				for k: int in 19:
					var u: float = float(k) / 18.0
					pts.append(Vector2(x - 90.0 * _s + u * 180.0 * _s, base - (0.5 + 0.5 * sin(u * 9.0 - 1.4)) * size.y * 0.12 * (1.0 - u * 0.4)))
				for k: int in range(0, pts.size(), 2):
					_ln(pts[k], Vector2(pts[k].x, base), col, 2.0 * _s)
				_pl(pts, col, 4.0 * _s)
		if _lamp > 0.3:
			for k: int in 4:
				_dotc(Vector2(x + (k - 1.5) * 9.0 * _s, base - size.y * (0.05 + 0.04 * k)), 2.4 * _s, Color(BULB, (_lamp - 0.3) * (0.6 + 0.4 * sin(time_s * 3.0 + k + i))))


func _hills(top: float, far: float, col: Color, waves: float, phase: float) -> void:
	var w: float = size.x
	var amp: float = size.y * (0.05 if far > 0.3 else 0.035)
	var n: int = 40
	var body: Color = _c(col, far)
	var low: Color = _c(col.darkened(0.12), far)
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in n + 1:
		var x: float = -60.0 * _s + (w + 120.0 * _s) * float(i) / float(n)
		var u: float = x / maxf(w, 1.0)
		pts.append(Vector2(x, top - amp * (sin(u * TAU * waves * 0.5 + phase) + 0.4 * sin(u * TAU * waves * 1.3 + phase * 2.0))))
	for i: int in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		_q(a, b, Vector2(b.x, _ground + 2.0), Vector2(a.x, _ground + 2.0), body, body, low, low)
	# A lighter rim where the light catches the ridge.
	var rim: Color = _lit(col.lightened(0.15), 0.8)
	rim = Color(rim.lerp(_c(col, far), far * 0.6), 1.0)
	var lit: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		lit.append(p + Vector2(0.0, 2.5 * _s))
	_pl(lit, rim, 5.0 * _s)
	# Small trees along the far ridge.
	if far > 0.3:
		for i: int in range(2, n - 1, 3):
			var p: Vector2 = pts[i] + Vector2(0.0, 6.0 * _s)
			_dotc(p + Vector2(0.0, -10.0 * _s), 9.0 * _s, _c(Color("4fae55"), far))
			_dotc(p + Vector2(-6.0, -6.0) * _s, 6.0 * _s, _c(Color("5fbf5f"), far))


## The lawn in front of the hills: mowing stripes that run toward the hills.
func _lawn() -> void:
	var w: float = size.x
	var h: float = size.y
	_q(Vector2(-60.0 * _s, _ground), Vector2(w + 60.0 * _s, _ground), Vector2(w + 60.0 * _s, h + 10.0), Vector2(-60.0 * _s, h + 10.0), _c(Color("86cf55")), _c(Color("86cf55")), _c(Color("6cbf45")), _c(Color("6cbf45")))
	var n: int = 14
	var cx: float = w * 0.5
	var stripe: Color = Color(_c(Color("5fb43c")), 0.45)
	for i: int in range(0, n, 2):
		var x0: float = (float(i) / n) * (w + 400.0 * _s) - 200.0 * _s
		var x1: float = (float(i + 1) / n) * (w + 400.0 * _s) - 200.0 * _s
		_quad(Vector2(cx + (x0 - cx) * 0.55, _ground), Vector2(cx + (x1 - cx) * 0.55, _ground), Vector2(cx + (x1 - cx) * 1.6, h + 10.0), Vector2(cx + (x0 - cx) * 1.6, h + 10.0), stripe)


## The shadows on the lawn, long and cool when the sun is low, short at noon.
func _shadows() -> void:
	if _shade_a <= 0.01:
		return
	var col: Color = Color(0.1, 0.16, 0.4, _shade_a)
	var g: float = _ground + 2.0 * _s
	if _wheel_r > 0.0:
		var ring: PackedVector2Array = PackedVector2Array()
		for k: int in 41:
			var a: float = TAU * k / 40.0
			ring.append(_shade(_wheel_c + Vector2(cos(a), sin(a)) * _wheel_r, g))
		_pl(ring, col, 6.0 * _s)
		var spread: float = _wheel_r * 0.62
		_ln(_shade(_wheel_c, g), Vector2(_wheel_c.x - spread, g), col, 9.0 * _s)
		_ln(_shade(_wheel_c, g), Vector2(_wheel_c.x + spread, g), col, 9.0 * _s)
	if _track.size() > 2:
		var line: PackedVector2Array = PackedVector2Array()
		for i: int in range(0, _track.size(), 3):
			line.append(_shade(_track[i], g))
		_pl(line, col, 6.0 * _s)
	for t: Vector3 in _trees:
		var crown: Vector2 = _shade(Vector2(t.x, t.y - t.z * 0.62), t.y)
		_ln(Vector2(t.x, t.y), crown, col, t.z * 0.1)
		_dotc(crown, t.z * 0.34, col, t.z * 0.34 * (0.25 + _shade_dy * 2.0))
	if _carousel_r > 0.0:
		var top: Vector2 = _shade(_carousel + Vector2(0.0, -_carousel_r * 2.4), _carousel.y)
		_quad(_carousel + Vector2(-_carousel_r * 1.1, 0.0), _carousel + Vector2(_carousel_r * 1.1, 0.0), top + Vector2(_carousel_r * 0.6, 0.0), top + Vector2(-_carousel_r * 0.6, 0.0), col)
	if _tent_s > 0.0:
		var apex: Vector2 = _shade(_tent + Vector2(0.0, -235.0 * _tent_s), _tent.y)
		_quad(_tent + Vector2(-100.0 * _tent_s, 0.0), _tent + Vector2(100.0 * _tent_s, 0.0), apex + Vector2(30.0 * _tent_s, 0.0), apex + Vector2(-30.0 * _tent_s, 0.0), col)
	for x: float in _lamps:
		var foot: Vector2 = Vector2(x, _path_y - size.y * 0.035)
		_ln(foot, _shade(foot + Vector2(0.0, -size.y * 0.17), foot.y), col, 4.0 * _s)


func _wheel_stand() -> void:
	var c: Vector2 = _wheel_c
	var r: float = _wheel_r
	if r <= 0.0:
		return
	var steel: Color = _c(Color("c9d9ec"))
	var spread: float = r * 0.62
	var foot: float = _ground + 4.0 * _s
	_ln(c, Vector2(c.x - spread * 0.8, foot - 4.0 * _s), steel, 9.0 * _s)
	_ln(c, Vector2(c.x + spread * 0.8, foot - 4.0 * _s), steel, 9.0 * _s)
	_rrect(Rect2(c.x - spread * 1.15, foot - 14.0 * _s, spread * 2.3, 16.0 * _s), 6.0 * _s, _c(Color("38b6ff")))
	_rect(Rect2(c.x - spread * 1.15 + 4.0 * _s, foot - 14.0 * _s, spread * 2.3 - 8.0 * _s, 4.0 * _s), _lit(Color("9fdcff")))


## The turning part of the wheel, around its own middle (the item turns).
func _wheel() -> void:
	var r: float = _wheel_r
	if r <= 0.0:
		return
	var white: Color = _c(WHITE)
	var steel: Color = _c(Color("d5e3f2"))
	var count: int = 14
	# The back rim, a little offset, gives the wheel its depth.
	_curve(Vector2(6.0, -4.0) * _s, r, 0.0, TAU, 56, steel, 5.0 * _s)
	for i: int in count:
		var a: float = TAU * i / count
		var tip: Vector2 = Vector2(cos(a), sin(a)) * r
		_ln(Vector2.ZERO, tip, _c(Color(1, 1, 1, 0.9)), 3.0 * _s)
		_ln(tip, Vector2(cos(a + TAU / count), sin(a + TAU / count)) * r * 0.55, _c(Color(1, 1, 1, 0.55)), 2.0 * _s)
	_curve(Vector2.ZERO, r, 0.0, TAU, 64, white, 9.0 * _s)
	_curve(Vector2.ZERO, r * 0.55, 0.0, TAU, 40, white, 5.0 * _s)


## The bulbs that chase, kept in three layers each: on the coaster's rail and
## on the wheel's rim and spokes, with their glow on the light layers.
func _build_bulbs() -> void:
	var rail: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	if _track_len.size() > 1:
		var total: float = _track_len[_track_len.size() - 1]
		var gap: float = 13.0 * _s
		var n: int = int(total / gap)
		for i: int in n:
			var xf: Transform2D = _track_at(float(i) * gap)
			rail[i % 3].append(xf.origin + xf.x.orthogonal() * -0.5 * _s)
	var spin: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	if _wheel_r > 0.0:
		for i: int in 60:
			var a: float = TAU * i / 60.0
			spin[i % 3].append(Vector2(cos(a), sin(a)) * _wheel_r)
		for i: int in 14:
			var a2: float = TAU * i / 14.0
			for k: int in 4:
				spin[k % 3].append(Vector2(cos(a2), sin(a2)) * _wheel_r * (0.2 + 0.2 * k))
	for k: int in 3:
		_begin(TB_0 + k)
		for i: int in rail[k].size():
			_dotc(rail[k][i], 3.0 * _s, CANDY[(i * 3 + k) % CANDY.size()].lightened(0.55))
		_begin(TH_0 + k)
		for i: int in rail[k].size():
			_dotc(rail[k][i], 13.0 * _s, Color(CANDY[(i * 3 + k) % CANDY.size()].lightened(0.3), 0.5))
		_begin(WB_0 + k)
		for i: int in spin[k].size():
			_dotc(spin[k][i], 4.6 * _s, CANDY[(i + k) % CANDY.size()].lightened(0.55))
		_begin(WH_0 + k)
		for i: int in spin[k].size():
			_dotc(spin[k][i], 17.0 * _s, Color(CANDY[(i + k) % CANDY.size()].lightened(0.3), 0.45))
	_begin(STRING_GLOW)
	for i: int in _lamps.size() - 1:
		for k: int in 13:
			_dotc(_string_bulb(i, k), 10.0 * _s, Color(CANDY[(k + i) % CANDY.size()].lightened(0.3), 0.6))


func _string_bulb(i: int, k: int) -> Vector2:
	var u: float = float(k) / 12.0
	var y0: float = _path_y - size.y * 0.035
	return Vector2(lerpf(_lamps[i], _lamps[i + 1], u), y0 - size.y * 0.17 + sin(u * PI) * size.y * 0.035)


## The wheel's legs, hub and cabins: drawn each frame, in front of the rim.
func _paint_rides() -> void:
	_begin(RIDES)
	var c: Vector2 = _wheel_c
	var r: float = _wheel_r
	if r > 0.0:
		var spin: float = 0.0 if UiScale.reduce_motion else time_s * 0.16
		for i: int in 14:
			var a: float = spin + TAU * i / 14.0
			_gondola(c + Vector2(cos(a), sin(a)) * r, r * 0.13, CANDY[i % CANDY.size()], 0.0 if UiScale.reduce_motion else sin(time_s * 1.3 + i) * 0.06)
		_xf = Transform2D.IDENTITY
		var white: Color = _c(WHITE)
		var spread: float = r * 0.62
		var foot: float = _ground + 4.0 * _s
		_ln(c, Vector2(c.x - spread, foot - 12.0 * _s), white, 11.0 * _s)
		_ln(c, Vector2(c.x + spread, foot - 12.0 * _s), white, 11.0 * _s)
		_ln(Vector2(c.x - spread * 0.5, c.y + r * 0.66), Vector2(c.x + spread * 0.5, c.y + r * 0.66), white, 6.0 * _s)
		# The rim catches the light on the sun's side.
		var side: float = PI if _shade_dx > 0.0 else 0.0
		_curve(c, r + 3.0 * _s, side - 0.9, side + 0.9, 14, Color(_rim, _rim.a * 0.8), 3.0 * _s)
		_dotc(c, r * 0.12, _c(GOLD))
		_dotc(c, r * 0.06, _c(Color("f2b134")))
		_dotc(c + Vector2(-0.03, -0.03) * r, r * 0.03, _c(Color("fff3b0")))
	if _carousel_r > 0.0:
		_merry(_carousel, _carousel_r)


## A cabin hanging from the rim, swinging a little and staying upright, with a
## warm window at night.
func _gondola(pivot: Vector2, s: float, col: Color, swing: float) -> void:
	_xf = Transform2D(swing, pivot)
	_ln(Vector2.ZERO, Vector2(0.0, s * 0.6), _c(WHITE), 2.0 * _s, false)
	var body: Rect2 = Rect2(-s * 0.75, s * 0.55, s * 1.5, s * 1.25)
	_rect(Rect2(body.position, Vector2(body.size.x, body.size.y - s * 0.3)), _e(col, 0.35))
	_rrect(Rect2(body.position.x, body.end.y - s * 0.7, body.size.x, s * 0.7), s * 0.3, _c(col.darkened(0.18)))
	_rect(Rect2(body.position + Vector2(s * 0.18, s * 0.28), Vector2(s * 1.14, s * 0.42)), _c(Color("d9f3ff")).lerp(Color("ffe9a8"), _lamp))
	_rrect(Rect2(-s * 0.85, s * 0.45, s * 1.7, s * 0.28), s * 0.12, _lit(col.lightened(0.35), 0.5))


## The track, its legs, the station and the tunnel mound (kept).
func _coaster() -> void:
	if _track.size() < 2:
		return
	var steel: Color = _c(WHITE)
	var steel_back: Color = _c(Color("c4d6ea"))
	var g: float = _ground + 2.0 * _s
	# Legs from the track down to the lawn, with cross braces, and one stout
	# leg under the loop.
	var last_x: float = -1000.0
	var prev_leg: Vector2 = Vector2.INF
	for i: int in range(0, _track.size()):
		var p: Vector2 = _track[i]
		if p.x - last_x < 22.0 * _s or g - p.y < 14.0 * _s:
			continue
		if absf(p.x - _loop_c.x) < _loop_r * 1.25 and p.y < _loop_c.y + _loop_r * 0.9:
			continue
		last_x = p.x
		_ln(p, Vector2(p.x, g), steel_back, 4.0 * _s)
		if prev_leg.is_finite() and absf(prev_leg.x - p.x) < 40.0 * _s:
			var hmin: float = maxf(prev_leg.y, p.y)
			_ln(Vector2(prev_leg.x, hmin + (g - hmin) * 0.3), Vector2(p.x, g - 2.0 * _s), steel_back, 2.0 * _s)
		prev_leg = p
	_ln(Vector2(_loop_c.x, _loop_c.y + _loop_r), Vector2(_loop_c.x, g), steel_back, 7.0 * _s)
	_ln(_loop_c + Vector2(-_loop_r * 0.9, _loop_r * 0.4), Vector2(_loop_c.x - _loop_r * 0.5, g), steel_back, 4.0 * _s)
	_ln(_loop_c + Vector2(_loop_r * 0.9, _loop_r * 0.4), Vector2(_loop_c.x + _loop_r * 0.5, g), steel_back, 4.0 * _s)
	# The station: a striped roof over the platform, lit underneath at night.
	var st: Rect2 = _station
	_rect(Rect2(st.position.x, st.end.y - 8.0 * _s, st.size.x, 10.0 * _s), _e(Color("f4e3c3"), 0.5))
	for k: int in 3:
		var x: float = st.position.x + 6.0 * _s + k * (st.size.x - 12.0 * _s) * 0.5
		_ln(Vector2(x, st.position.y + 10.0 * _s), Vector2(x, st.end.y), steel, 4.0 * _s)
	var stripes: int = 6
	for k: int in stripes:
		var x0: float = st.position.x - 8.0 * _s + k * (st.size.x + 16.0 * _s) / stripes
		_rect(Rect2(x0, st.position.y, (st.size.x + 16.0 * _s) / stripes + 0.5, 14.0 * _s), _e(Color("ff9326") if k % 2 == 0 else WHITE, 0.6))
	_rect(Rect2(st.position.x - 8.0 * _s, st.position.y + 14.0 * _s, st.size.x + 16.0 * _s, 3.0 * _s), _c(Color("e07a14")))
	# The tunnel mound at the far end.
	var t: Vector2 = Vector2(_tunnel.x, _ground + 2.0 * _s)
	var mound: PackedVector2Array = PackedVector2Array()
	var mound_lit: PackedVector2Array = PackedVector2Array()
	for k: int in 17:
		var a: float = PI + PI * k / 16.0
		mound.append(t + Vector2(30.0 * _s + cos(a) * 64.0 * _s, sin(a) * 52.0 * _s))
		mound_lit.append(t + Vector2(24.0 * _s + cos(a) * 52.0 * _s, sin(a) * 46.0 * _s))
	_fan(t + Vector2(30.0 * _s, 0.0), mound, _c(Color("4fa84a")))
	_fan(t + Vector2(24.0 * _s, 0.0), mound_lit, _c(Color("66bf55")))
	# The track: a dark spine under a red rail, with a top edge in the light.
	_pl(_track, _c(Color("9d1d27")), 12.0 * _s, true, true)
	_pl(_track, _c(RED), 8.0 * _s, false)
	var top: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in _track:
		top.append(p + Vector2(0.0, -2.5 * _s))
	_pl(top, _lit(Color("ff8a8f"), 0.6), 2.0 * _s, false)


## The train, and the tunnel mouth it goes into.
func _paint_train() -> void:
	_begin(TRAIN)
	if _track.size() < 2:
		return
	var car: float = 26.0 * _s
	var total: float = _track_len[_track_len.size() - 1]
	var fast: float = clampf((_train_v - 120.0 * _s) / (300.0 * _s), 0.0, 1.0)
	for k: int in 4:
		var d: float = _train_d - k * (car + 4.0 * _s)
		if d < 0.0 or d > total:
			continue
		_xf = _track_at(d)
		var col: Color = CANDY[(k * 2 + 1) % CANDY.size()]
		var skin_a: Color = _c(SKIN[(k + 1) % SKIN.size()])
		_rrect(Rect2(-car * 0.5, -car * 0.5, car, car * 0.42), 5.0 * _s, _e(col, 0.3))
		_rect(Rect2(-car * 0.5, -car * 0.14, car, car * 0.08), _lit(col.lightened(0.4)))
		_dotc(Vector2(-car * 0.15, -car * 0.62), car * 0.15, skin_a)
		if fast > 0.3:
			_ln(Vector2(-car * 0.22, -car * 0.68), Vector2(-car * 0.38, -car * 1.05), skin_a, 3.0 * _s, false)
			_ln(Vector2(-car * 0.08, -car * 0.68), Vector2(car * 0.08, -car * 1.05), skin_a, 3.0 * _s, false)
		_dotc(Vector2(car * 0.22, -car * 0.6), car * 0.14, _c(SKIN[(k + 3) % SKIN.size()]))
		_dotc(Vector2(-car * 0.3, 0.0), car * 0.09, _c(NAVY))
		_dotc(Vector2(car * 0.3, 0.0), car * 0.09, _c(NAVY))
	_xf = Transform2D.IDENTITY
	# The tunnel mouth: a stone arch with a dark inside, where the track ends.
	var mouth: Vector2 = Vector2(_tunnel.x, _ground + 2.0 * _s) + Vector2(4.0 * _s, -12.0 * _s)
	var dark: Color = Color(0.1, 0.08, 0.16)
	var stone: Color = _c(Color("e9e2d4"))
	_rect(Rect2(mouth + Vector2(-26.0 * _s, 0.0), Vector2(52.0 * _s, 14.0 * _s)), stone)
	_dotc(mouth, 26.0 * _s, stone)
	_dotc(mouth + Vector2(1.5, -1.5) * _s, 22.0 * _s, _lit(Color("e9e2d4"), 0.4))
	_dotc(mouth, 18.0 * _s, dark)
	_rect(Rect2(mouth + Vector2(-18.0 * _s, 0.0), Vector2(36.0 * _s, 14.0 * _s)), dark)
	_rect(Rect2(mouth + Vector2(-5.0 * _s, -27.0 * _s), Vector2(10.0 * _s, 8.0 * _s)), _c(GOLD))
	_dotc(mouth + Vector2(-34.0 * _s, -12.0 * _s), 3.5 * _s, _e(GOLD))


## A carousel: a striped round canopy on a post, horses going up and down,
## lit from inside at night.
func _merry(base: Vector2, r: float) -> void:
	var top: float = base.y - r * 2.0
	_rrect(Rect2(base.x - r * 1.1, base.y - r * 0.22, r * 2.2, r * 0.26), r * 0.1, _c(Color("8450e6")))
	_rect(Rect2(base.x - r * 1.0, top + r * 0.4, r * 2.0, r * 1.38), Color(_e(Color("ffe2a8"), 0.9), 0.25 + 0.6 * _lamp))
	_rect(Rect2(base.x - r * 0.06, top, r * 0.12, r * 2.0), _e(GOLD, 0.6))
	for k: int in 5:
		var x: float = base.x + (k - 2) * r * 0.42
		var bob: float = 0.0 if UiScale.reduce_motion else sin(time_s * 2.4 + k * 1.3) * r * 0.12
		var horse: Color = _e(WHITE if k % 2 == 0 else Color("ff8fc4"), 0.6)
		_ln(Vector2(x, top + r * 0.4), Vector2(x, base.y - r * 0.22), _e(Color("f2b134"), 0.6), 2.0 * _s, false)
		_rrect(Rect2(x - r * 0.17, base.y - r * 0.85 + bob, r * 0.34, r * 0.22), r * 0.08, horse)
		_dotc(Vector2(x + r * 0.16, base.y - r * 0.9 + bob), r * 0.08, horse)
	var stripes: int = 8
	for k: int in stripes:
		var x0: float = base.x - r * 1.2 + k * r * 2.4 / stripes
		var face: float = 1.0 - float(k) / stripes
		var col: Color = _e(RED if k % 2 == 0 else WHITE, 0.55)
		_tri(Vector2(base.x, top - r * 0.75), Vector2(x0 + r * 2.4 / stripes, top + r * 0.4), Vector2(x0, top + r * 0.4), col.lerp(Color(_rim, 1.0), _rim.a * 0.35 * face if _shade_dx > 0.0 else _rim.a * 0.35 * (1.0 - face)))
	for k: int in stripes:
		var x1: float = base.x - r * 1.2 + (k + 0.5) * r * 2.4 / stripes
		_dotc(Vector2(x1, top + r * 0.42), r * 0.16, _c(Color("ffd02e") if k % 2 == 0 else Color("38b6ff")))
		if _lamp > 0.05:
			_dotc(Vector2(x1, top + r * 0.42), r * 0.08, Color(BULB, _lamp))
	_dotc(Vector2(base.x, top - r * 0.8), r * 0.12, _e(GOLD))


## A big top, glowing from inside at night.
func _big_top(base: Vector2, s: float) -> void:
	var body: Rect2 = Rect2(base + Vector2(-95.0, -110.0) * s, Vector2(190.0, 110.0) * s)
	for i: int in 6:
		var stripe: Rect2 = Rect2(body.position + Vector2(i * body.size.x / 6.0, 0.0), Vector2(body.size.x / 6.0 + 1.0, body.size.y))
		_rect(stripe, _e(WHITE if i % 2 == 0 else Color("38b6ff"), 0.75))
	var apex: Vector2 = base + Vector2(0.0, -235.0) * s
	for i: int in 8:
		var x0: float = body.position.x - 12.0 * s + i * (body.size.x + 24.0 * s) / 8.0
		var col: Color = _e(RED if i % 2 == 0 else WHITE, 0.5)
		var sunny: float = (float(i) / 7.0) if _shade_dx < 0.0 else (1.0 - float(i) / 7.0)
		_tri(apex, Vector2(x0 + (body.size.x + 24.0 * s) / 8.0, body.position.y + 6.0 * s), Vector2(x0, body.position.y + 6.0 * s), col.lerp(Color(_rim, 1.0), _rim.a * 0.4 * sunny))
	_rrect(Rect2(base + Vector2(-26.0, -72.0) * s, Vector2(52.0, 74.0) * s), 24.0 * s, _c(Color("8450e6")).lerp(Color("ffd890"), _lamp))
	_ln(apex, apex + Vector2(0.0, -44.0) * s, _c(NAVY), 4.0 * s)
	_tri(apex + Vector2(0.0, -44.0) * s, apex + Vector2(42.0 * s, -36.0 * s), apex + Vector2(0.0, -24.0) * s, _c(GOLD))
	if _lamp > 0.05:
		for i: int in 9:
			_dotc(body.position + Vector2(i * body.size.x / 8.0, 6.0 * s), 3.0 * s, Color(BULB, _lamp))


## A round tree in three greens, lit on the sun's side.
func _tree(base: Vector2, h: float) -> void:
	_rect(Rect2(base.x - h * 0.05, base.y - h * 0.42, h * 0.1, h * 0.42), _c(Color("9a6233")))
	var c: Vector2 = base + Vector2(0.0, -h * 0.62)
	var side: float = -1.0 if _shade_dx > 0.0 else 1.0
	_dotc(c + Vector2(h * 0.02, h * 0.06), h * 0.34, _c(Color("2e8b57")))
	_dotc(c + Vector2(-h * 0.17, h * 0.05), h * 0.22, _c(Color("3fa34d")))
	_dotc(c + Vector2(h * 0.17, h * 0.08), h * 0.2, _c(Color("3fa34d")))
	_dotc(c + Vector2(-h * 0.06, -h * 0.08), h * 0.24, _c(Color("3fa34d")))
	_dotc(c + Vector2(h * 0.1 * side, -h * 0.12), h * 0.14, _lit(Color("63bf4b"), 0.7))
	_dotc(c + Vector2(h * 0.16 * side, -h * 0.02), h * 0.08, _lit(Color("a4d65e"), 0.7))


## The path in front (kept): paving, lamp posts, strings of bulbs and flowers.
func _front() -> void:
	var w: float = size.x
	var h: float = size.y
	var y0: float = _path_y - h * 0.035
	var y1: float = _path_y + h * 0.035
	_rect(Rect2(-60.0 * _s, y0 - 3.0 * _s, w + 120.0 * _s, y1 - y0 + 9.0 * _s), _c(Color("dcc49a")))
	_q(Vector2(-60.0 * _s, y0), Vector2(w + 60.0 * _s, y0), Vector2(w + 60.0 * _s, y1), Vector2(-60.0 * _s, y1), _c(Color("efdcb8")), _c(Color("efdcb8")), _c(Color("f7e9cc")), _c(Color("f7e9cc")))
	var joint: Color = _c(Color("e2cba0"))
	var step: float = 46.0 * _s
	var x: float = -60.0 * _s
	while x < w + 60.0 * _s:
		_ln(Vector2(x, y0), Vector2(x - 12.0 * _s, y1), joint, 2.0 * _s)
		x += step
	_ln(Vector2(-60.0 * _s, (y0 + y1) * 0.5), Vector2(w + 60.0 * _s, (y0 + y1) * 0.5), joint, 1.5 * _s)
	# Flowers and tufts in the grass in front.
	var fy: float = y1 + 8.0 * _s
	var flowers: int = maxi(8, int(w / (90.0 * _s)))
	for i: int in flowers:
		var f: Vector2 = Vector2(fposmod(i * 0.618 * w + 37.0, w), fy + fposmod(i * 0.414, 1.0) * maxf(h - fy - 10.0 * _s, 4.0))
		_dotc(f + Vector2(0.0, 3.0 * _s), 8.0 * _s, _c(Color("4f9e3a")), 4.0 * _s)
		_dotc(f, 7.0 * _s, _c(CANDY[(i * 2 + 1) % CANDY.size()]))
		_dotc(f, 3.0 * _s, _c(WHITE))
	# Strings of bulbs between the lamps (their glow is a light layer).
	var lamp_h: float = h * 0.17
	for i: int in _lamps.size() - 1:
		var prev: Vector2 = Vector2(_lamps[i], y0 - lamp_h)
		for k: int in 13:
			var p: Vector2 = _string_bulb(i, k)
			_ln(prev, p, _c(NAVY), 1.5 * _s)
			prev = p
		for k: int in 13:
			var col: Color = CANDY[(k + i) % CANDY.size()]
			_dotc(_string_bulb(i, k), 3.2 * _s, _c(col).lerp(col.lightened(0.5), _lamp))
	for i: int in _lamps.size():
		var foot: Vector2 = Vector2(_lamps[i], y0 - 2.0 * _s)
		var post: Color = _c(NAVY)
		_ln(foot, foot + Vector2(0.0, -lamp_h), post, 4.0 * _s)
		_rect(Rect2(foot + Vector2(-6.0, -4.0) * _s, Vector2(12.0, 6.0) * _s), post)
		_rect(Rect2(foot + Vector2(-8.0, -lamp_h - 19.0 * _s), Vector2(16.0, 4.0) * _s), post)


## Guests on the path, lamp heads, balloons and the flags along the top.
func _paint_people() -> void:
	_begin(PEOPLE)
	var w: float = size.x
	var h: float = size.y
	var y0: float = _path_y - h * 0.035
	var y1: float = _path_y + h * 0.035
	var count: int = maxi(6, int(w / (110.0 * _s)))
	for i: int in count:
		var dir: float = 1.0 if i % 2 == 0 else -1.0
		var speed: float = (18.0 + fposmod(i * 7.3, 12.0)) * _s
		var span: float = w + 120.0 * _s
		var gx: float = fposmod(float(i) / count * span + dir * time_s * speed, span) - 60.0 * _s
		var lane: float = y0 + (y1 - y0) * (0.35 + 0.45 * fposmod(i * 0.37, 1.0))
		_guest(Vector2(gx, lane), h * 0.06, i, dir)
	var lamp_h: float = h * 0.17
	for x: float in _lamps:
		_dotc(Vector2(x, y0 - 2.0 * _s - lamp_h - 8.0 * _s), 7.0 * _s, _e(Color("fff3c4")))
	_balloons()
	_bunting()


## A small guest: a candy top, a round head, legs that step, a shadow, and
## sometimes a balloon on a string.
func _guest(foot: Vector2, h: float, i: int, dir: float) -> void:
	var step: float = 0.0 if UiScale.reduce_motion else sin(time_s * 7.0 + i * 1.7)
	var bob: float = absf(step) * h * 0.04
	var gh: float = h * (0.72 if i % 4 == 3 else 1.0)
	if _shade_a > 0.01:
		var tip: Vector2 = _shade(foot + Vector2(0.0, -gh), foot.y)
		_ln(foot, tip, Color(0.1, 0.16, 0.4, _shade_a), gh * 0.28, false)
	_dotc(foot + Vector2(0.0, gh * 0.02), gh * 0.24, Color(0.1, 0.12, 0.3, 0.25), gh * 0.07)
	var shirt: Color = CANDY[(i * 3 + 2) % CANDY.size()]
	var legs: Color = _c([NAVY, Color("2b5be3"), Color("12b5b0")][i % 3])
	_ln(foot + Vector2(-gh * 0.08, -gh * 0.38), foot + Vector2(-gh * 0.08 + step * gh * 0.1, 0.0), legs, gh * 0.09, false)
	_ln(foot + Vector2(gh * 0.08, -gh * 0.38), foot + Vector2(gh * 0.08 - step * gh * 0.1, 0.0), legs, gh * 0.09, false)
	_rrect(Rect2(foot + Vector2(-gh * 0.17, -gh * 0.78 - bob), Vector2(gh * 0.34, gh * 0.44)), gh * 0.12, _c(shirt))
	var head: Vector2 = foot + Vector2(dir * gh * 0.02, -gh * 0.92 - bob)
	_dotc(head, gh * 0.15, _c(SKIN[i % SKIN.size()]))
	if i % 3 == 0:
		_rect(Rect2(head + Vector2(-gh * 0.17, -gh * 0.17), Vector2(gh * 0.34, gh * 0.1)), _c(CANDY[(i + 4) % CANDY.size()]))
	if i % 5 == 1:
		var hand: Vector2 = foot + Vector2(dir * gh * 0.2, -gh * 0.55 - bob)
		var b: Vector2 = hand + Vector2(-dir * gh * 0.15, -gh * 0.75)
		_ln(hand, b, _c(Color(1, 1, 1, 0.8)), 1.5 * _s, false)
		var col: Color = CANDY[(i + 1) % CANDY.size()]
		_dotc(b, gh * 0.16, _c(col))
		_dotc(b + Vector2(-gh * 0.05, -gh * 0.05), gh * 0.05, _c(col.lightened(0.5)))


## Birds by day, a few at a time, flapping across the sky.
func _birds() -> void:
	if _lamp > 0.6 or UiScale.reduce_motion:
		return
	var w: float = size.x
	var phase: float = fposmod(time_s, 26.0) / 26.0
	var col: Color = Color(_c(NAVY), (1.0 - _lamp) * 0.8)
	for k: int in 3:
		var x: float = lerpf(-60.0 * _s, w + 60.0 * _s, phase) - k * 34.0 * _s
		var y: float = size.y * 0.24 + k * 14.0 * _s + sin(time_s * 0.8 + k) * 8.0 * _s
		var p: Vector2 = Vector2(x, y)
		if _calm_big.has_point(p):
			continue
		var flap: float = sin(time_s * 9.0 + k * 1.1) * 7.0 * _s
		var span: float = 11.0 * _s
		_ln(p + Vector2(-span, -flap), p, col, 2.5 * _s)
		_ln(p, p + Vector2(span, -flap), col, 2.5 * _s)


## Fireworks at night: a rising spark, then a ring of sparks with trails that
## falls and fades, and a flash that lights the sky and clouds (on the light
## layer). Bursts keep away from the name and the buttons.
func _fireworks_at(slot: int) -> Array:
	var period: float = 3.0
	var tt: float = time_s + slot * period / 3.0
	var n: int = int(tt / period)
	var age: float = fposmod(tt, period)
	var seed_f: float = fposmod(float(n) * 0.7548777 + slot * 0.31, 1.0)
	var top: float = size.y * (0.1 + 0.16 * fposmod(seed_f * 7.0, 1.0))
	var x: float = -1.0
	for attempt: int in 4:
		var cand: float = size.x * (0.08 + 0.84 * fposmod(seed_f + attempt * 0.381966, 1.0))
		var box: Rect2 = Rect2(cand - 110.0 * _s, top - 110.0 * _s, 220.0 * _s, 220.0 * _s)
		var bad: bool = _calm_big.has_area() and box.intersects(_calm_big)
		for r: Rect2 in keep_clear:
			bad = bad or box.intersects(r)
		if not bad:
			x = cand
			break
	return [x, top, age, n, seed_f]


func _paint_fireworks() -> void:
	_begin(FIRE)
	if _lamp < 0.8 or UiScale.reduce_motion:
		return
	for slot: int in 3:
		var f: Array = _fireworks_at(slot)
		var x: float = f[0]
		if x < 0.0:
			continue
		var top: float = f[1]
		var age: float = f[2]
		var n: int = f[3]
		var seed_f: float = f[4]
		var col: Color = CANDY[(n + slot * 3) % CANDY.size()].lightened(0.25)
		var col2: Color = CANDY[(n + slot * 3 + 2) % CANDY.size()].lightened(0.35)
		var rise: float = 0.8
		if age < rise:
			var p: Vector2 = Vector2(x, lerpf(_ground - size.y * 0.15, top, sqrt(age / rise)))
			_dotc(p, 2.6 * _s, Color(BULB, 0.95))
			_ln(p, p + Vector2(0.0, 18.0 * _s), Color(BULB, 0.35), 2.0 * _s)
			continue
		var a: float = age - rise
		var life: float = 1.9
		if a > life:
			continue
		var fade: float = 1.0 - a / life
		var grow: float = 1.0 - pow(1.0 - minf(a / 0.55, 1.0), 2.0)
		var r: float = grow * (90.0 + 40.0 * seed_f) * _s
		var c: Vector2 = Vector2(x, top)
		var sparks: int = 36
		for k: int in sparks:
			var ang: float = TAU * k / sparks + seed_f
			var dir: Vector2 = Vector2(cos(ang), sin(ang))
			var p2: Vector2 = c + dir * r + Vector2(0.0, a * a * 24.0 * _s)
			var tail: Vector2 = c + dir * r * 0.62 + Vector2(0.0, a * a * 12.0 * _s)
			var spark: Color = col if k % 2 == 0 else col.lerp(WHITE, 0.4)
			_ln(tail, p2, Color(spark, 0.85 * fade), 2.6 * _s, false)
			_dotc(p2, 3.6 * _s * fade + 1.4 * _s, Color(spark.lightened(0.45), minf(1.0, fade * 1.4)))
			# Glitter that hangs behind and twinkles.
			if k % 3 == 0 and a > 0.5:
				var g: Vector2 = c + dir * r * 0.8 + Vector2(0.0, a * a * 30.0 * _s)
				_dotc(g, 2.0 * _s, Color(BULB, fade * (0.5 + 0.5 * sin(time_s * 30.0 + k))))
		# A smaller inner ring in a second color.
		for k: int in 14:
			var ang2: float = TAU * k / 14.0 - seed_f
			var p3: Vector2 = c + Vector2(cos(ang2), sin(ang2)) * r * 0.45 + Vector2(0.0, a * a * 18.0 * _s)
			_dotc(p3, 2.6 * _s * fade + 0.8 * _s, Color(col2, fade))


## The light layer: halos, pools of lamp light on the path, lit windows and
## tents, firework flashes, and the sun's glow by day.
func _paint_glow() -> void:
	_begin(GLOW)
	var h: float = size.y
	if _day > 0.0:
		var sun: Vector2 = _sun_pos() + _dx(0.0)
		_dotc(sun, 170.0 * _s, Color(1.0, 0.9, 0.6, 0.32 * _day))
	if _night > 0.0:
		_dotc(_moon + _dx(0.0), 90.0 * _s, Color(0.6, 0.65, 0.9, 0.22 * _night))
	if _lamp <= 0.02:
		return
	var y0: float = _path_y - h * 0.035
	var lamp_h: float = h * 0.17
	for x: float in _lamps:
		var head: Vector2 = Vector2(x, y0 - 2.0 * _s - lamp_h - 8.0 * _s) + _dx(1.0)
		_dotc(head, 34.0 * _s, Color(1.0, 0.85, 0.55, 0.7 * _lamp))
		_dotc(Vector2(x, _path_y) + _dx(1.0), 130.0 * _s, Color(1.0, 0.78, 0.45, 0.8 * _lamp), 38.0 * _s)
	# The cabins glow from inside.
	if _wheel_r > 0.0:
		var spin: float = 0.0 if UiScale.reduce_motion else time_s * 0.16
		for i: int in 14:
			var a: float = spin + TAU * i / 14.0
			var cab: Vector2 = _wheel_c + Vector2(cos(a), sin(a)) * _wheel_r + Vector2(0.0, _wheel_r * 0.13 * 1.1)
			_dotc(cab, _wheel_r * 0.16, Color(1.0, 0.8, 0.5, 0.5 * _lamp))
		_dotc(_wheel_c, _wheel_r * 0.3, Color(1.0, 0.85, 0.5, 0.35 * _lamp))
	if _carousel_r > 0.0:
		_dotc(_carousel + Vector2(0.0, -_carousel_r), _carousel_r * 1.7, Color(1.0, 0.75, 0.45, 0.5 * _lamp), _carousel_r * 1.2)
	if _tent_s > 0.0:
		_dotc(_tent + Vector2(0.0, -70.0 * _tent_s), 150.0 * _tent_s, Color(1.0, 0.72, 0.4, 0.45 * _lamp), 90.0 * _tent_s)
		_dotc(_tent + Vector2(0.0, -36.0 * _tent_s), 40.0 * _tent_s, Color(1.0, 0.85, 0.55, 0.7 * _lamp))
	if _station.has_area():
		_dotc(_station.get_center() + Vector2(0.0, 10.0 * _s), _station.size.x * 0.7, Color(1.0, 0.8, 0.5, 0.4 * _lamp), _station.size.y * 0.7)
	var mouth: Vector2 = Vector2(_tunnel.x, _ground + 2.0 * _s) + Vector2(-30.0 * _s, -24.0 * _s)
	_dotc(mouth, 16.0 * _s, Color(1.0, 0.85, 0.5, 0.6 * _lamp))
	if _lamp < 0.8 or UiScale.reduce_motion:
		return
	for slot: int in 3:
		var f: Array = _fireworks_at(slot)
		var x: float = f[0]
		var age: float = f[2]
		if x < 0.0 or age < 0.8:
			continue
		var a: float = age - 0.8
		var flash: float = exp(-a * 2.2)
		var col: Color = CANDY[(int(f[3]) + slot * 3) % CANDY.size()].lightened(0.3)
		var c: Vector2 = Vector2(x, float(f[1])) + _dx(0.15)
		_dotc(c, 320.0 * _s, Color(col, 0.4 * flash))
		_dotc(c, 110.0 * _s, Color(col.lerp(WHITE, 0.3), 0.55 * flash))
		# Each spark glows too.
		var fade: float = clampf(1.0 - a / 1.9, 0.0, 1.0)
		if fade > 0.0:
			var seed_f: float = f[4]
			var grow: float = 1.0 - pow(1.0 - minf(a / 0.55, 1.0), 2.0)
			var r: float = grow * (90.0 + 40.0 * seed_f) * _s
			for k: int in range(0, 36, 2):
				var ang: float = TAU * k / 36.0 + seed_f
				_dotc(c + Vector2(cos(ang), sin(ang)) * r + Vector2(0.0, a * a * 24.0 * _s), 12.0 * _s, Color(col, 0.55 * fade))


## Moves a point on the light layer as if it were on a layer with parallax.
func _dx(parallax: float) -> Vector2:
	return Vector2(_drift * (parallax - _par[GLOW]), 0.0)


func _balloons() -> void:
	if UiScale.reduce_motion:
		return
	var w: float = size.x
	var xs: Array[float] = [0.08, 0.5, 0.93]
	for i: int in xs.size():
		var travel: float = _ground
		var rise: float = fposmod(time_s * 16.0 * _s + i * travel * 0.37, travel + 200.0 * _s)
		var at: Vector2 = Vector2(xs[i] * w + sin(time_s * 0.9 + i * 2.0) * 22.0 * _s, _ground - rise)
		if _calm_big.has_point(at):
			continue
		var col: Color = CANDY[(i * 3) % CANDY.size()]
		var r: float = 20.0 * _s
		_ln(at + Vector2(0.0, r), at + Vector2(sin(time_s + i) * 6.0 * _s, r * 2.8), _c(Color(1, 1, 1, 0.8)), 1.5 * _s)
		_tri(at + Vector2(-0.2, 0.95) * r, at + Vector2(0.2, 0.95) * r, at + Vector2(0.0, 1.25) * r, _c(col))
		_dotc(at, r, _c(col), r * 1.08)
		_dotc(at + Vector2(-0.35, -0.35) * r, r * 0.28, _lit(col.lightened(0.5), 0.3))


## A string of flags across the top of the screen (screen space: the layer
## drifts, so the flags undo it).
func _bunting() -> void:
	var y0: float = UiScale.dp(10.0)
	var sag: float = UiScale.dp(22.0)
	var count: int = maxi(6, int(size.x / UiScale.dp(46.0)))
	var off: Vector2 = Vector2(-_drift, 0.0)
	var prev: Vector2 = Vector2(0.0, y0) + off
	for i: int in range(1, count + 1):
		var u: float = float(i) / float(count)
		var p: Vector2 = Vector2(size.x * u, y0 + sag * (0.5 + 0.5 * sin(u * PI * 3.0 + 0.4))) + off
		_ln(prev, p, _c(NAVY), maxf(1.5, UiScale.dp(1.4)))
		var mid: Vector2 = (prev + p) * 0.5
		var sway: float = 0.0 if UiScale.reduce_motion else sin(time_s * 2.2 + i * 0.7) * UiScale.dp(2.5)
		var half: float = UiScale.dp(10.0)
		var col: Color = CANDY[i % CANDY.size()]
		_tri(mid + Vector2(-half, 0.0), mid + Vector2(half, 0.0), mid + Vector2(sway, half * 2.0), _e(col, 0.3))
		prev = p
