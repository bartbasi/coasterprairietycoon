# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Two candidate app icons on a prairie theme, drawn in code, full square (the
# store and the launcher put their own mask on it), for the lead to choose
# from. Nothing is read from outside the repo.
#   A "loop": a red loop framing a low sun over tall grass and wildflowers.
#   B "hill": a wooden coaster hill against a sunset, a red train on the top.
# Run from the repo root:
#   godot --headless --path . --script res://tools/icon/icon_candidates.gd -- out=<folder>
# It writes icon_a_512.png and icon_b_512.png to the folder, plus each at 48
# and 96 pixels to judge them small.
extends SceneTree

const SS: int = 3
const S: int = 512
const NAVY: Color = Color("22305c")
const SKIN: Array[Color] = [Color("f6d2b0"), Color("b07a4f"), Color("e0ac7e")]


func _init() -> void:
	var out: String = "res://icons/"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.substr(4)
	if not out.ends_with("/"):
		out += "/"
	var path: String = ProjectSettings.globalize_path(out) if out.begins_with("res://") else out
	DirAccess.make_dir_recursive_absolute(path)
	_write(_loop_icon(), path + "icon_a")
	_write(_hill_icon(), path + "icon_b")
	quit(0)


func _write(big: Image, base: String) -> void:
	var img: Image = big.duplicate() as Image
	img.resize(S, S, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	img.save_png(base + "_512.png")
	for size: int in [96, 48]:
		var small: Image = img.duplicate() as Image
		small.resize(size, size, Image.INTERPOLATE_LANCZOS)
		small.save_png(base + "_%d.png" % size)
	print("wrote ", base)


func _canvas() -> Image:
	return Image.create(S * SS, S * SS, false, Image.FORMAT_RGBA8)


func _sky(img: Image, stops: Array[Color], horizon: float) -> void:
	var h: int = S * SS
	for y: int in h:
		var t: float = clampf(float(y) / (horizon * SS), 0.0, 1.0) * float(stops.size() - 1)
		var k: int = mini(int(t), stops.size() - 2)
		img.fill_rect(Rect2i(0, y, h, 1), stops[k].lerp(stops[k + 1], t - float(k)))


func _glow(img: Image, at: Vector2, r: float, core: Color, rim: Color, halo: Color) -> void:
	for i: int in 9:
		_disc(img, at, r * 2.3 - float(i) * r * 0.14, halo)
	_disc(img, at, r * 1.1, rim)
	_disc(img, at, r, core)


## Rolling land along y, from x -10 to S + 10.
func _land(img: Image, y: float, amp: float, freq: float, phase: float, c: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 33:
		var x: float = -10.0 + (S + 20.0) * float(i) / 32.0
		pts.append(Vector2(x, y - amp * sin(x * freq + phase) - amp * 0.4 * sin(x * freq * 2.7 + phase * 1.7)))
	pts.append(Vector2(S + 10.0, S + 10.0))
	pts.append(Vector2(-10.0, S + 10.0))
	_poly(img, pts, c)


## Tall grass blades rising from the bottom edge to about top, and flowers.
func _prairie(img: Image, top: float, rng: RandomNumberGenerator, greens: Array[Color], flowers: Array[Color]) -> void:
	_land(img, top + 40.0, 6.0, 0.02, 0.4, greens[0])
	for i: int in 260:
		var x: float = rng.randf_range(-10.0, S + 10.0)
		var base_y: float = S + 6.0
		var tall: float = rng.randf_range(0.55, 1.0) * (S - top)
		var lean: float = rng.randf_range(-26.0, 26.0)
		var w: float = rng.randf_range(3.5, 7.0)
		var c: Color = greens[rng.randi_range(0, greens.size() - 1)]
		var tip: Vector2 = Vector2(x + lean, base_y - tall)
		var mid: Vector2 = Vector2(x + lean * 0.35, base_y - tall * 0.55)
		_poly(img, PackedVector2Array([Vector2(x - w, base_y), mid + Vector2(-w * 0.6, 0.0), tip, mid + Vector2(w * 0.6, 0.0), Vector2(x + w, base_y)]), c)
	for i: int in 46:
		var p: Vector2 = Vector2(rng.randf_range(0.0, S), rng.randf_range(top + 30.0, S - 10.0))
		var c2: Color = flowers[i % flowers.size()]
		var r: float = rng.randf_range(4.0, 8.0) * (0.6 + 0.6 * (p.y - top) / (S - top))
		_capsule(img, p, p + Vector2(0.0, 30.0), 1.4, Color("3f8a3a"))
		for k: int in 5:
			var a: float = TAU * float(k) / 5.0
			_disc(img, p + Vector2(cos(a), sin(a)) * r * 0.7, r * 0.55, c2)
		_disc(img, p, r * 0.4, Color("ffe066"))


## A: a red loop framing a low sun over tall grass and wildflowers.
func _loop_icon() -> Image:
	var img: Image = _canvas()
	var horizon: float = 372.0
	_sky(img, [Color("1f6fcf"), Color("57a8ef"), Color("ffd98c")], horizon)
	var c: Vector2 = Vector2(256.0, 232.0)
	_glow(img, c + Vector2(0.0, 18.0), 58.0, Color("ffcf3a"), Color("fff0a0"), Color(1.0, 0.92, 0.6, 0.07))
	_land(img, horizon, 10.0, 0.011, 1.0, Color("9fd36f"))
	_land(img, horizon + 12.0, 8.0, 0.017, 3.0, Color("7fbf55"))
	# The loop, a little taller than wide, and the track in and out of it.
	var ring: PackedVector2Array = PackedVector2Array()
	for i: int in 97:
		var a: float = TAU * float(i) / 96.0
		ring.append(c + Vector2(sin(a) * 122.0, -cos(a) * 138.0))
	var bottom: float = c.y + 138.0
	# Legs under the low track and two under the loop's sides.
	for x: float in [40.0, 110.0, 400.0, 470.0]:
		_capsule(img, Vector2(x, bottom + 4.0), Vector2(x, S + 4.0), 6.0, Color("e8f0f8"))
	for x2: float in [150.0, 362.0]:
		_capsule(img, Vector2(x2, c.y + 70.0), Vector2(x2, S + 4.0), 7.0, Color("e8f0f8"))
		_capsule(img, Vector2(x2 - 2.0, c.y + 70.0), Vector2(x2 - 2.0, S + 4.0), 3.0, Color("ffffff"))
	var low: PackedVector2Array = PackedVector2Array([Vector2(-20.0, bottom), Vector2(S + 20.0, bottom)])
	_polyline(img, low, 15.0, Color("8c1a26"), Vector2(0.0, 4.0))
	_polyline(img, low, 12.0, Color("ef3340"), Vector2.ZERO)
	_polyline(img, low, 3.5, Color("ff9aa0"), Vector2(0.0, -6.0))
	_polyline(img, ring, 19.0, Color("8c1a26"), Vector2(0.0, 0.0))
	_polyline(img, ring, 15.0, Color("ef3340"), Vector2.ZERO)
	var shine: PackedVector2Array = PackedVector2Array()
	for i: int in 49:
		var a: float = PI * 1.15 + PI * 0.9 * float(i) / 48.0
		shine.append(c + Vector2(sin(a) * 128.0, -cos(a) * 144.0))
	_polyline(img, shine, 3.5, Color("ff9aa0"), Vector2.ZERO)
	# The train climbing the right side, riders' heads toward the middle.
	var cars: Array[Color] = [Color("ffd02e"), Color("4edba6"), Color("ff9326")]
	for k: int in 3:
		var a: float = PI * 0.78 - float(k) * 0.36
		var p: Vector2 = c + Vector2(sin(a) * 122.0, -cos(a) * 138.0)
		var inward: Vector2 = (c - p).normalized()
		var dir: Vector2 = Vector2(-inward.y, inward.x)
		var center: Vector2 = p + inward * 22.0
		var head: Vector2 = center + inward * 16.0
		_capsule(img, head - dir * 5.0, head - dir * 9.0 + inward * 18.0, 2.6, SKIN[k])
		_capsule(img, head + dir * 5.0, head + dir * 9.0 + inward * 18.0, 2.6, SKIN[k])
		_disc(img, head, 7.5, SKIN[k])
		_box(img, center, dir, Vector2(22.0, 13.0), 7.0, cars[k])
		_box(img, center + inward * 2.0, dir, Vector2(22.0, 3.0), 1.5, cars[k].lightened(0.5))
		_disc(img, center - dir * 13.0 - inward * 12.0, 4.5, NAVY)
		_disc(img, center + dir * 13.0 - inward * 12.0, 4.5, NAVY)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	_prairie(img, 420.0, rng, [Color("5fae3e"), Color("79c24a"), Color("a7c94a"), Color("d9c25a"), Color("4e9a38")],
			[Color("b36be0"), Color("ff5a7a"), Color("ffffff"), Color("ffb020")])
	return img


## B: a wooden coaster hill against a sunset, a red train over the top.
func _hill_icon() -> Image:
	var img: Image = _canvas()
	var horizon: float = 388.0
	_sky(img, [Color("2c3d8f"), Color("8a4fa8"), Color("f0607a"), Color("ffb052")], horizon)
	_glow(img, Vector2(392.0, horizon - 6.0), 64.0, Color("ffe07a"), Color("fff2c0"), Color(1.0, 0.8, 0.5, 0.07))
	_land(img, horizon, 9.0, 0.012, 0.3, Color("6a7f3a"))
	# The track's line: in low from the left, up to a crest, a steep drop out.
	var key: PackedVector2Array = PackedVector2Array([Vector2(-30.0, 360.0), Vector2(40.0, 350.0), Vector2(150.0, 200.0), Vector2(236.0, 112.0), Vector2(300.0, 104.0), Vector2(352.0, 150.0), Vector2(410.0, 300.0), Vector2(450.0, 372.0), Vector2(540.0, 390.0)])
	var track: PackedVector2Array = _spline(key)
	var ground: float = 452.0
	var wood: Color = Color("f2cf96")
	var wood_dark: Color = Color("9a6232")
	# The lattice: posts every 30 px and crossed braces between them.
	var posts: Array[Vector2] = []
	var last: float = -100.0
	for p: Vector2 in track:
		if p.x - last >= 30.0 and p.x > -10.0 and p.x < S + 10.0:
			posts.append(p)
			last = p.x
	for i: int in posts.size():
		var p: Vector2 = posts[i]
		_capsule(img, p + Vector2(2.5, 8.0), Vector2(p.x + 2.5, ground), 4.0, wood_dark)
		_capsule(img, p + Vector2(0.0, 8.0), Vector2(p.x, ground), 4.0, wood)
		if i > 0:
			var q: Vector2 = posts[i - 1]
			var levels: int = int((ground - minf(p.y, q.y)) / 44.0)
			for k: int in levels:
				var ya: float = maxf(q.y + 10.0, ground - float(k + 1) * 44.0)
				var yb: float = maxf(p.y + 10.0, ground - float(k + 1) * 44.0)
				var yc: float = ground - float(k) * 44.0
				_capsule(img, Vector2(q.x, ya), Vector2(p.x, yc), 2.4, wood)
				_capsule(img, Vector2(q.x, yc), Vector2(p.x, yb), 2.4, wood)
	_polyline(img, track, 14.0, Color("5a3418"), Vector2(0.0, 4.0))
	_polyline(img, track, 11.0, Color("c8402f"), Vector2.ZERO)
	_polyline(img, track, 3.2, Color("ff9a7a"), Vector2(0.0, -6.0))
	# The train over the crest, riders' arms up.
	var cars: Array[Color] = [Color("ffd02e"), Color("ef3340"), Color("4edba6")]
	var start: int = 0
	for i: int in track.size():
		if track[i].x >= 330.0:
			start = i
			break
	var at: float = _dist_along(track, start)
	for k: int in 3:
		var i2: int = _index_along(track, at - float(k) * 46.0)
		var p2: Vector2 = track[i2]
		var dir: Vector2 = (track[mini(i2 + 1, track.size() - 1)] - track[maxi(i2 - 1, 0)]).normalized()
		var up: Vector2 = Vector2(dir.y, -dir.x)
		var center: Vector2 = p2 + up * 20.0
		var head: Vector2 = center + up * 15.0 + Vector2(0.0, -4.0)
		_capsule(img, head + Vector2(-6.0, 10.0), head + Vector2(-13.0, -13.0), 2.6, SKIN[k])
		_capsule(img, head + Vector2(6.0, 10.0), head + Vector2(13.0, -13.0), 2.6, SKIN[k])
		_disc(img, head, 8.0, SKIN[k])
		_box(img, center, dir, Vector2(22.0, 13.0), 7.0, cars[k])
		_box(img, center - up * 1.0, dir, Vector2(22.0, 3.0), 1.5, cars[k].lightened(0.5))
		_disc(img, center - dir * 13.0 - up * 12.0, 4.5, NAVY)
		_disc(img, center + dir * 13.0 - up * 12.0, 4.5, NAVY)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	_prairie(img, 410.0, rng, [Color("3f6b2f"), Color("587f34"), Color("8a8a3a"), Color("c49a4a"), Color("2f5a28")],
			[Color("ffd23a"), Color("ff7a9a"), Color("ffffff"), Color("c88cff")])
	return img


func _spline(pts: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = pts.size()
	for i: int in n - 1:
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[i + 1]
		var d: Vector2 = pts[mini(i + 2, n - 1)]
		for k: int in range(0 if i == 0 else 1, 17):
			var t: float = float(k) / 16.0
			var t2: float = t * t
			var t3: float = t2 * t
			out.append(0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (3.0 * b - a - 3.0 * c + d) * t3))
	return out


func _dist_along(pts: PackedVector2Array, i: int) -> float:
	var d: float = 0.0
	for k: int in range(1, i + 1):
		d += pts[k].distance_to(pts[k - 1])
	return d


func _index_along(pts: PackedVector2Array, d: float) -> int:
	var acc: float = 0.0
	for k: int in range(1, pts.size()):
		acc += pts[k].distance_to(pts[k - 1])
		if acc >= d:
			return k
	return pts.size() - 1


# Drawing, in 512 space, scaled by SS here. Colors with alpha blend over.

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
	for py: int in range(maxi(0, int(cy - r)), mini(w - 1, int(cy + r)) + 1):
		for px: int in range(maxi(0, int(cx - r)), mini(w - 1, int(cx + r)) + 1):
			var dx: float = float(px) + 0.5 - cx
			var dy: float = float(py) + 0.5 - cy
			if dx * dx + dy * dy <= r * r:
				_put(img, px, py, c)


func _capsule(img: Image, a: Vector2, b: Vector2, radius: float, c: Color) -> void:
	var pa: Vector2 = a * SS
	var pb: Vector2 = b * SS
	var r: float = radius * SS
	var w: int = img.get_width()
	var ab: Vector2 = pb - pa
	var len2: float = maxf(ab.length_squared(), 0.0001)
	for py: int in range(maxi(0, int(minf(pa.y, pb.y) - r)), mini(w - 1, int(maxf(pa.y, pb.y) + r)) + 1):
		for px: int in range(maxi(0, int(minf(pa.x, pb.x) - r)), mini(w - 1, int(maxf(pa.x, pb.x) + r)) + 1):
			var p: Vector2 = Vector2(float(px) + 0.5, float(py) + 0.5)
			var t: float = clampf((p - pa).dot(ab) / len2, 0.0, 1.0)
			if p.distance_squared_to(pa + ab * t) <= r * r:
				_put(img, px, py, c)


func _polyline(img: Image, pts: PackedVector2Array, radius: float, c: Color, offset: Vector2) -> void:
	for i: int in range(1, pts.size()):
		_capsule(img, pts[i - 1] + offset, pts[i] + offset, radius, c)


func _poly(img: Image, pts: PackedVector2Array, c: Color) -> void:
	var w: int = img.get_width()
	var n: int = pts.size()
	var lo: float = INF
	var hi: float = -INF
	for p: Vector2 in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	for py: int in range(clampi(int(lo * SS), 0, w), clampi(int(hi * SS) + 1, 0, w)):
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
