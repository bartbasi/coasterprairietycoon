# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Draws the app icons in code, in the look of the game (docs/art/DIRECTION.md,
# Bright day at the fair): a glossy red coaster hill on white legs over a
# mown lawn, a candy train with its riders' arms up on the drop, under a blue
# sky with the sun and a round cloud. Nothing is read from outside the repo.
# Run from the repo root:
#   godot --headless --path . --script res://tools/icon/make_icons.gd
# It writes to icons/: icon_192.png, icon_foreground_432.png,
# icon_background_432.png, icon_monochrome_432.png and icon_512.png.
extends SceneTree

const SS: int = 3                  # supersampling factor, shrunk with Lanczos
const SIZE: int = 432              # adaptive icon layer size, in pixels
const SKY_TOP: Color = Color("2f9fe6")
const SKY_LOW: Color = Color("c9eeff")
const SUN: Color = Color("ffd02e")
const SUN_RIM: Color = Color("fff3a8")
const RED: Color = Color("f0353f")
const RED_DARK: Color = Color("a81f2b")
const RED_LIGHT: Color = Color("ff8f94")
const WHITE: Color = Color("ffffff")
const STEEL: Color = Color("cfe0f2")
const GRASS: Color = Color("7fcb4f")
const GRASS_DARK: Color = Color("6dbd45")
const GRASS_EDGE: Color = Color("5aa83e")
const NAVY: Color = Color("22305c")
const CARS: Array[Color] = [Color("ff9326"), Color("ffd02e"), Color("4edba6")]
const SKIN: Array[Color] = [Color("f6d2b0"), Color("b07a4f"), Color("e0ac7e")]
const GROUND_Y: float = 322.0

var _track: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_make_track()
	var fg: Image = _foreground(false)
	var mono: Image = _foreground(true)
	var bg: Image = _background()
	_save(_shrink(fg, SIZE), "res://icons/icon_foreground_432.png")
	_save(_shrink(mono, SIZE), "res://icons/icon_monochrome_432.png")
	_save(_shrink(bg, SIZE), "res://icons/icon_background_432.png")
	# Legacy icon: the part of the layers an adaptive mask shows (the middle 288 of 432),
	# with rounded corners.
	var full: Image = _shrink(bg, SIZE)
	full.blend_rect(_shrink(fg, SIZE), Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	var crop: Image = full.get_region(Rect2i(72, 72, 288, 288))
	var big: Image = crop.duplicate() as Image
	big.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	_round_corners(big, 96.0)
	_save(big, "res://icons/icon_512.png")
	var small: Image = crop.duplicate() as Image
	small.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	_round_corners(small, 36.0)
	_save(small, "res://icons/icon_192.png")
	print("Icons written to icons/.")
	quit(0)


## The track's center line in 432 space: in from the left, up a tall hill,
## down a steep drop, over a small hill and out on the right.
func _make_track() -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(10.0, 296.0), Vector2(70.0, 290.0), Vector2(120.0, 222.0), Vector2(162.0, 150.0), Vector2(196.0, 126.0),
		Vector2(232.0, 136.0), Vector2(262.0, 196.0), Vector2(290.0, 272.0), Vector2(318.0, 290.0), Vector2(346.0, 262.0),
		Vector2(372.0, 240.0), Vector2(400.0, 252.0), Vector2(440.0, 282.0),
	])
	# Drawn a little smaller and lower, so the train and its riders stay well
	# inside the round mask of an adaptive icon.
	for i: int in pts.size():
		pts[i] = Vector2(216.0, 216.0) + (pts[i] - Vector2(216.0, 216.0)) * 0.82 + Vector2(0.0, 24.0)
	var n: int = pts.size()
	for i: int in n - 1:
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[i + 1]
		var d: Vector2 = pts[mini(i + 2, n - 1)]
		for k: int in range(0 if i == 0 else 1, 13):
			var t: float = float(k) / 12.0
			var t2: float = t * t
			var t3: float = t2 * t
			_track.append(0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (3.0 * b - a - 3.0 * c + d) * t3))


func _foreground(mono: bool) -> Image:
	var img: Image = Image.create(SIZE * SS, SIZE * SS, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var white: Color = WHITE
	# The lawn: a gentle rise with mowing stripes and a darker lip.
	if not mono:
		var lawn: PackedVector2Array = PackedVector2Array()
		for i: int in 25:
			var x: float = -10.0 + 452.0 * i / 24.0
			lawn.append(Vector2(x, GROUND_Y + 10.0 - 14.0 * sin(x / 432.0 * PI)))
		lawn.append(Vector2(442.0, 442.0))
		lawn.append(Vector2(-10.0, 442.0))
		_poly(img, lawn, GRASS_EDGE)
		var top: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in lawn:
			top.append(p + Vector2(0.0, 6.0) if p.y < 440.0 else p)
		_poly(img, top, GRASS)
		for k: int in 6:
			var x0: float = -40.0 + k * 90.0
			_poly(img, PackedVector2Array([Vector2(x0 + 20.0, 330.0), Vector2(x0 + 55.0, 330.0), Vector2(x0 + 30.0, 442.0), Vector2(x0 - 20.0, 442.0)]), GRASS_DARK)
	# The legs: white posts from the track to the lawn, with braces.
	var leg: Color = white if mono else STEEL
	var last: float = -100.0
	var prev: Vector2 = Vector2.INF
	for p: Vector2 in _track:
		if p.x - last < 24.0 or GROUND_Y - p.y < 10.0:
			continue
		last = p.x
		_capsule(img, p + Vector2(0.0, 6.0), Vector2(p.x, GROUND_Y + 8.0), 4.2, leg)
		if not mono:
			_capsule(img, p + Vector2(-1.5, 6.0), Vector2(p.x - 1.5, GROUND_Y + 8.0), 2.4, white)
		if prev.is_finite() and int(p.x / 24.0) % 2 == 0:
			var hi: float = maxf(prev.y, p.y) + 8.0
			_capsule(img, Vector2(prev.x, hi + (GROUND_Y - hi) * 0.35), Vector2(p.x, GROUND_Y + 2.0), 2.2, leg)
		prev = p
	# The track: a dark spine, the red rail and a bright top edge.
	_polyline(img, _track, 13.0, white if mono else RED_DARK, Vector2(0.0, 3.0))
	_polyline(img, _track, 10.0, white if mono else RED, Vector2.ZERO)
	if not mono:
		_polyline(img, _track, 3.2, RED_LIGHT, Vector2(0.0, -5.0))
	# The train, just over the top, riders' arms up.
	var start: int = 0
	for i: int in _track.size():
		if _track[i].x >= 240.0:
			start = i
			break
	var at: float = _dist_at(start)
	for k: int in 3:
		var d: float = at - k * 38.0
		var i: int = _index_at(d)
		var p: Vector2 = _track[i]
		var dir: Vector2 = (_track[mini(i + 1, _track.size() - 1)] - _track[maxi(i - 1, 0)]).normalized()
		var up: Vector2 = Vector2(dir.y, -dir.x)
		var col: Color = white if mono else CARS[k]
		var center: Vector2 = p + up * 16.0
		# Riders sit up out of the car, the world's up, arms high.
		var head: Vector2 = center + up * 13.0 + Vector2(0.0, -4.0)
		if not mono:
			var skin: Color = SKIN[k]
			_capsule(img, head + Vector2(-5.0, 9.0), head + Vector2(-11.0, -10.0), 2.0, skin)
			_capsule(img, head + Vector2(5.0, 9.0), head + Vector2(11.0, -10.0), 2.0, skin)
			_disc(img, head, 6.5, skin)
		else:
			_disc(img, head, 6.5, col)
		_box(img, center, dir, Vector2(18.0, 11.0), 6.0, col)
		if not mono:
			_box(img, center - up * 1.0, dir, Vector2(18.0, 2.5), 1.5, col.lightened(0.45))
			_disc(img, center - dir * 11.0 - up * 10.0, 3.8, NAVY)
			_disc(img, center + dir * 11.0 - up * 10.0, 3.8, NAVY)
	return img


func _background() -> Image:
	var img: Image = Image.create(SIZE * SS, SIZE * SS, false, Image.FORMAT_RGBA8)
	var h: int = SIZE * SS
	for y: int in h:
		var t: float = clampf(float(y) / (GROUND_Y * SS), 0.0, 1.0)
		img.fill_rect(Rect2i(0, y, h, 1), SKY_TOP.lerp(SKY_LOW, t * t))
	# The sun with a soft glow, up right.
	var sun: Vector2 = Vector2(318.0, 128.0)
	for i: int in 7:
		_disc(img, sun, 72.0 - i * 6.0, Color(1.0, 0.96, 0.7, 0.08))
	_disc(img, sun, 36.0, SUN_RIM)
	_disc(img, sun, 30.0, SUN)
	# A round cloud on the left, with a shaded belly.
	var cloud: Array[Vector3] = [Vector3(96.0, 176.0, 22.0), Vector3(122.0, 160.0, 28.0), Vector3(152.0, 170.0, 22.0), Vector3(124.0, 184.0, 20.0)]
	for c: Vector3 in cloud:
		_disc(img, Vector2(c.x, c.y + 5.0), c.z, Color("d6e9f8"))
	for c: Vector3 in cloud:
		_disc(img, Vector2(c.x, c.y), c.z * 0.93, WHITE)
	# Far hills under the horizon so the lawn sits in a valley.
	var hills: PackedVector2Array = PackedVector2Array()
	for i: int in 25:
		var x: float = -10.0 + 452.0 * i / 24.0
		hills.append(Vector2(x, GROUND_Y - 22.0 - 16.0 * sin(x / 70.0 + 1.0) - 8.0 * sin(x / 31.0)))
	hills.append(Vector2(442.0, 442.0))
	hills.append(Vector2(-10.0, 442.0))
	_poly(img, hills, Color("a6dd86"))
	return img


func _dist_at(i: int) -> float:
	var d: float = 0.0
	for k: int in range(1, i + 1):
		d += _track[k].distance_to(_track[k - 1])
	return d


func _index_at(d: float) -> int:
	var acc: float = 0.0
	for k: int in range(1, _track.size()):
		acc += _track[k].distance_to(_track[k - 1])
		if acc >= d:
			return k
	return _track.size() - 1


# Drawing, in 432 space, scaled by SS here. Colors with alpha blend over.

func _put(img: Image, x: int, y: int, c: Color) -> void:
	if c.a >= 0.999:
		img.set_pixel(x, y, c)
	else:
		img.set_pixel(x, y, img.get_pixel(x, y).blend(c))


func _disc(img: Image, center: Vector2, radius: float, c: Color) -> void:
	var cx: float = center.x * SS
	var cy: float = center.y * SS
	var r: float = radius * SS
	var w: int = img.get_width()
	var y0: int = maxi(0, int(cy - r))
	var y1: int = mini(w - 1, int(cy + r))
	var x0: int = maxi(0, int(cx - r))
	var x1: int = mini(w - 1, int(cx + r))
	for py: int in range(y0, y1 + 1):
		for px: int in range(x0, x1 + 1):
			var dx: float = float(px) + 0.5 - cx
			var dy: float = float(py) + 0.5 - cy
			if dx * dx + dy * dy <= r * r:
				_put(img, px, py, c)


## A thick line with round ends.
func _capsule(img: Image, a: Vector2, b: Vector2, radius: float, c: Color) -> void:
	var pa: Vector2 = a * SS
	var pb: Vector2 = b * SS
	var r: float = radius * SS
	var w: int = img.get_width()
	var x0: int = maxi(0, int(minf(pa.x, pb.x) - r))
	var x1: int = mini(w - 1, int(maxf(pa.x, pb.x) + r))
	var y0: int = maxi(0, int(minf(pa.y, pb.y) - r))
	var y1: int = mini(w - 1, int(maxf(pa.y, pb.y) + r))
	var ab: Vector2 = pb - pa
	var len2: float = maxf(ab.length_squared(), 0.0001)
	for py: int in range(y0, y1 + 1):
		for px: int in range(x0, x1 + 1):
			var p: Vector2 = Vector2(float(px) + 0.5, float(py) + 0.5)
			var t: float = clampf((p - pa).dot(ab) / len2, 0.0, 1.0)
			if p.distance_squared_to(pa + ab * t) <= r * r:
				_put(img, px, py, c)


func _polyline(img: Image, pts: PackedVector2Array, radius: float, c: Color, offset: Vector2) -> void:
	for i: int in range(1, pts.size()):
		_capsule(img, pts[i - 1] + offset, pts[i] + offset, radius, c)


## A filled polygon (even-odd), row by row.
func _poly(img: Image, pts: PackedVector2Array, c: Color) -> void:
	var w: int = img.get_width()
	var n: int = pts.size()
	for py: int in w:
		var y: float = (float(py) + 0.5) / SS
		var xs: Array[float] = []
		for i: int in n:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % n]
			if (a.y <= y and b.y > y) or (b.y <= y and a.y > y):
				xs.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k: int in range(0, xs.size() - 1, 2):
			var x0: int = clampi(int(roundf(xs[k] * SS)), 0, w)
			var x1: int = clampi(int(roundf(xs[k + 1] * SS)), 0, w)
			if x1 <= x0:
				continue
			if c.a >= 0.999:
				img.fill_rect(Rect2i(x0, py, x1 - x0, 1), c)
			else:
				for px: int in range(x0, x1):
					_put(img, px, py, c)


## A rounded box centered at center, its long side along dir.
func _box(img: Image, center: Vector2, dir: Vector2, half: Vector2, round_r: float, c: Color) -> void:
	var up: Vector2 = Vector2(dir.y, -dir.x)
	var reach: float = (half.length() + 1.0) * SS
	var pc: Vector2 = center * SS
	var w: int = img.get_width()
	for py: int in range(maxi(0, int(pc.y - reach)), mini(w - 1, int(pc.y + reach)) + 1):
		for px: int in range(maxi(0, int(pc.x - reach)), mini(w - 1, int(pc.x + reach)) + 1):
			var q: Vector2 = Vector2(float(px) + 0.5, float(py) + 0.5) / SS - center
			var local: Vector2 = Vector2(absf(q.dot(dir)), absf(q.dot(up)))
			var inner: Vector2 = half - Vector2(round_r, round_r)
			var d: Vector2 = (local - inner).max(Vector2.ZERO)
			if d.length() <= round_r and local.x <= half.x and local.y <= half.y:
				_put(img, px, py, c)


func _shrink(img: Image, size: int) -> Image:
	var out: Image = img.duplicate() as Image
	out.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return out


# Clears the corners outside a rounded square, with a one pixel soft edge.
func _round_corners(img: Image, radius: float) -> void:
	var s: int = img.get_width()
	var r: float = radius
	for py: int in range(s):
		for px: int in range(s):
			var cx: float = clampf(float(px) + 0.5, r, float(s) - r)
			var cy: float = clampf(float(py) + 0.5, r, float(s) - r)
			var d: float = Vector2(float(px) + 0.5 - cx, float(py) + 0.5 - cy).length()
			if d > r - 0.5:
				var c: Color = img.get_pixel(px, py)
				c.a = clampf(r + 0.5 - d, 0.0, 1.0)
				img.set_pixel(px, py, c)


func _save(img: Image, path: String) -> void:
	var err: Error = img.save_png(path)
	if err != OK:
		push_error("Could not write %s (error %d)." % [path, err])
		quit(1)
