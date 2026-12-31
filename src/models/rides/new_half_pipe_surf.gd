# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Half pipe surf, 7 by 4 tiles. Coral, sun yellow and sea blue with white and
## palm green. A giant surfboard on spars swings up and down a curling glass
## wave (a pendulum about an axle held by two arches of palm trees) and three
## turntables on its deck turn, with eight riders on each. A palm hut, a
## shark's fin in a pool, a crab on the boardwalk and a rack of boards stand on
## the sand. Seat order: the three turntables left to right, 8 each, round
## the ring starting at the front.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const E: GDScript = preload("res://src/models/rides/new_util_e.gd")

const R: float = 9.0
const RG: float = 9.15
const SAND_Y: float = 0.45
const AY: float = 9.7
const HALF_Z: float = 6.0
const SWING: float = 0.5
const TURN_S: Array[float] = [-3.9, 0.0, 3.9]
const PAD_R: float = 1.75
const RC: float = 2.2
const CURL: float = 1.9
const THETA_MAX: float = 1.3


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var cols: Array[Color] = [U.gloss(U.CORAL), U.gloss(U.ROYAL), U.gloss(U.WHITE), U.gloss(E.SAND)]
	_sand(kit)
	_wave(kit)
	_palms(kit)
	_beach(kit)
	# The board and its spars.
	var board: MeshKit = MeshKit.new()
	_board(board)
	E.paint(board, cols)
	var board_i: int = ContentUtil.add_part(result, board, Transform3D(Basis.IDENTITY, Vector3(0.0, AY, 0.0)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.13, SWING, 0.0)
	var speeds: Array[float] = [0.9, -1.1, 0.8]
	for t: int in 3:
		var pad: MeshKit = MeshKit.new()
		_pad(pad, t)
		E.paint(pad, cols)
		var phi: float = TURN_S[t] / (R - 0.5)
		var rt: float = R - 0.5 - 0.3
		var pivot: Transform3D = Transform3D(Basis(Vector3(0.0, 0.0, 1.0), phi), Vector3(rt * sin(phi), -rt * cos(phi), 0.0))
		var pad_i: int = ContentUtil.add_part(result, pad, pivot, board_i, "spin", Vector3.UP, speeds[t], 0.0, 0.0)
		for k: int in 8:
			var a: float = TAU * float(k) / 8.0 + PI * 0.5
			var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
			ContentUtil.add_seat(result, pad_i, Transform3D(ContentUtil.yaw_forward(out), out * 1.15 + Vector3(0.0, 0.66, 0.0)))
	# Shark fin, crab and a beach ball.
	var fin: MeshKit = MeshKit.new()
	_fin(fin)
	ContentUtil.add_part(result, fin, Transform3D(Basis.IDENTITY, Vector3(10.0, 0.52, 3.5)), -1, "slide", Vector3(1.0, 0.0, 0.0), 0.12, 1.3, 0.0)
	var crab: MeshKit = MeshKit.new()
	_crab(crab)
	ContentUtil.add_part(result, crab, Transform3D(Basis.IDENTITY, Vector3(8.5, SAND_Y + 0.02, 7.2)), -1, "slide", Vector3(1.0, 0.0, 0.0), 0.2, 1.8, 0.0)
	var ball: MeshKit = MeshKit.new()
	ball.sphere(Vector3.ZERO, 0.4, U.gloss(U.SUN), 10, 6, true)
	ball.torus(Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3.ZERO), 0.4, 0.03, U.gloss(U.CORAL), 14, 4)
	ball.torus(Transform3D(Basis(Vector3.FORWARD, 0.7), Vector3.ZERO), 0.4, 0.03, U.gloss(U.SKY), 14, 4)
	ContentUtil.add_part(result, ball, Transform3D(Basis.IDENTITY, Vector3(-8.2, SAND_Y + 0.4, 7.0)), -1, "bob", Vector3.UP, 0.4, 0.12, 0.0)
	result.lights = [Vector3(0.0, 2.2, 0.0), Vector3(-10.8, 2.6, 3.5), Vector3(10.0, 1.4, 3.5), Vector3(0.0, 9.8, 7.0)]
	E.paint(kit, cols)
	return ContentUtil.finish(result, kit)


# ----------------------------------------------------------------- the wave

## Points of the wave's face from the left lip over the bottom to the right
## lip, as (x, y) in model space. d is the distance outward from the glass.
static func profile(d: float, steps: int, curl_steps: int) -> PackedVector2Array:
	var right: PackedVector2Array = PackedVector2Array()
	var rg: float = RG + d
	for i: int in steps + 1:
		var th: float = THETA_MAX * float(i) / float(steps)
		right.append(Vector2(rg * sin(th), AY - rg * cos(th)))
	var p: Vector2 = Vector2(RG * sin(THETA_MAX), AY - RG * cos(THETA_MAX))
	var n_in: Vector2 = Vector2(-sin(THETA_MAX), cos(THETA_MAX))
	var c2: Vector2 = p + n_in * RC
	var v0: Vector2 = -n_in * (RC + d)
	for j: int in range(1, curl_steps + 1):
		var ph: float = CURL * float(j) / float(curl_steps)
		var v: Vector2 = Vector2(v0.x * cos(ph) - v0.y * sin(ph), v0.x * sin(ph) + v0.y * cos(ph))
		right.append(c2 + v)
	var full: PackedVector2Array = PackedVector2Array()
	for i2: int in range(right.size() - 1, 0, -1):
		full.append(Vector2(-right[i2].x, right[i2].y))
	for i3: int in right.size():
		full.append(right[i3])
	return full


static func _wave(kit: MeshKit) -> void:
	var glass: Color = U.glass(U.SKY)
	var deep: Color = U.gloss(U.ROYAL)
	var foam: Color = U.gloss(U.WHITE)
	var inner: PackedVector2Array = profile(0.0, 22, 8)
	var outer: PackedVector2Array = profile(0.45, 22, 8)
	var rings_in: Array[PackedVector3Array] = []
	var rings_out: Array[PackedVector3Array] = []
	for z: float in [-HALF_Z, HALF_Z]:
		var a: PackedVector3Array = PackedVector3Array()
		var b: PackedVector3Array = PackedVector3Array()
		for p: Vector2 in inner:
			a.append(Vector3(p.x, p.y, z))
		for q: Vector2 in outer:
			b.append(Vector3(q.x, q.y, z))
		rings_in.append(a)
		rings_out.append(b)
	var stripe_in: PackedColorArray = PackedColorArray()
	var stripe_out: PackedColorArray = PackedColorArray()
	for j: int in inner.size() - 1:
		stripe_in.append(glass if (j / 3) % 2 == 0 else U.glass(U.TEAL))
		var u: float = absf(float(j) + 0.5 - float(inner.size() - 1) * 0.5) / (float(inner.size() - 1) * 0.5)
		var band: Color = U.tone(deep, -0.2) if u < 0.35 else (deep if u < 0.6 else (U.gloss(U.SKY) if u < 0.8 else U.gloss(U.TEAL)))
		if u > 0.86 and j % 2 == 0:
			band = foam
		stripe_out.append(band)
	U.loft(kit, rings_in, stripe_in, Vector3.ZERO, true, true, false)
	U.loft(kit, rings_out, stripe_out, Vector3.ZERO, false, false, false)
	# End plates: the cut through the wave, in pale sea green with a foam edge.
	for sz: float in [-1.0, 1.0]:
		var outline: PackedVector2Array = PackedVector2Array()
		for p2: Vector2 in inner:
			outline.append(p2)
		for k: int in range(outer.size() - 1, -1, -1):
			outline.append(outer[k])
		U.plate(kit, outline, 0.4, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, sz * (HALF_Z + 0.2))), U.gloss(U.MINT))
	# Foam on both lips and a curling white band along the ends.
	for sx: float in [-1.0, 1.0]:
		var tip: Vector2 = inner[inner.size() - 1] if sx > 0.0 else inner[0]
		var tip2: Vector2 = inner[inner.size() - 4] if sx > 0.0 else inner[3]
		for k2: int in 8:
			var z: float = -HALF_Z + 0.9 + 1.6 * float(k2)
			var f: Vector2 = tip.lerp(tip2, 0.5)
			U.ball(kit, Vector3(f.x, f.y, z), 0.5 + 0.08 * float(k2 % 3), foam, 8, 4, Vector3(1.0, 0.8, 1.3))
		U.tube(kit, Vector3(tip2.x, tip2.y, -HALF_Z), Vector3(tip2.x, tip2.y, HALF_Z), 0.3, 0.3, foam, 8, true)
	# Foam streaks down the outside of the wave, thick at the lip and thin below.
	var streaks: Array[Vector3] = [Vector3(-4.6, 0.58, 0.97), Vector3(-2.2, 0.5, 0.9), Vector3(0.4, 0.62, 0.98), Vector3(2.8, 0.52, 0.92), Vector3(5.0, 0.6, 0.96)]
	for st: Vector3 in streaks:
		var n_out: int = outer.size()
		var j0: int = int(float(n_out) * st.y)
		var j1: int = int(float(n_out - 1) * st.z)
		var prev_s: Vector3 = Vector3.ZERO
		for j: int in range(j0, j1 + 1):
			var o: Vector2 = outer[j]
			var dir: Vector2 = (o - Vector2(0.0, AY)).normalized() * 0.12
			var cur: Vector3 = Vector3(o.x + dir.x, o.y + dir.y, st.x + 0.35 * sin(float(j) * 0.7))
			if j > j0:
				var t: float = float(j - j0) / float(maxi(1, j1 - j0))
				U.tube(kit, prev_s, cur, 0.16 - 0.1 * t, 0.15 - 0.1 * t, foam, 4, false)
			prev_s = cur
	# A shallow cap of white along the bottom of the wave, so the board skims foam.
	for k3: int in 7:
		var zf: float = -HALF_Z + 0.9 + 2.0 * float(k3)
		U.ball(kit, Vector3(-0.6 + 1.2 * float(k3 % 2), AY - RG + 0.12, zf), 0.4, foam, 8, 4, Vector3(2.2, 0.35, 1.0))
	# Spray drops over the ends of the wave.
	for sz2: float in [-1.0, 1.0]:
		for k4: int in 6:
			var a2: float = TAU * float(k4) / 6.0
			U.ball(kit, Vector3(cos(a2) * 3.0, 0.9 + 0.35 * float(k4 % 3), sz2 * (HALF_Z + 0.6)), 0.14, U.gloss(U.WHITE), 6, 3)


# ----------------------------------------------------------------- sand, palms, beach

static func _sand(kit: MeshKit) -> void:
	var sand: Color = U.matte(E.SAND)
	var white: Color = U.gloss(U.WHITE)
	kit.block(Vector3(-13.4, 0.0, -7.6), Vector3(13.4, SAND_Y, 7.6), sand, 0.08, 1)
	kit.block(Vector3(-13.4, 0.0, -7.6), Vector3(13.4, 0.2, 7.6), U.gloss(U.SUN), 0.0)
	# A boardwalk along the front.
	for i: int in 17:
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-12.8 + 1.6 * float(i), SAND_Y + 0.02, 7.1)), Vector3(0.75, 0.03, 0.42), U.matte(E.WOOD) if i % 2 == 0 else U.matte(E.WOOD_L))
	var cols: Array[Color] = [U.glow(U.CORAL), U.glow(U.SUN), U.glow(U.SKY)]
	U.bulb_row(kit, Vector3(-13.2, 0.3, 7.65), Vector3(13.2, 0.3, 7.65), 26, 0.09, cols)
	U.bulb_row(kit, Vector3(-13.2, 0.3, -7.65), Vector3(13.2, 0.3, -7.65), 26, 0.09, cols)
	U.bulb_row(kit, Vector3(-13.45, 0.3, -7.4), Vector3(-13.45, 0.3, 7.4), 14, 0.09, cols)
	U.bulb_row(kit, Vector3(13.45, 0.3, -7.4), Vector3(13.45, 0.3, 7.4), 14, 0.09, cols)
	# Footprints of small stones and shells.
	for k: int in 7:
		var p: Vector3 = Vector3(-11.0 + 3.7 * float(k), SAND_Y, -5.6 + float((k * 5) % 3))
		U.ball(kit, p + Vector3(0.0, 0.08, 0.0), 0.22, U.gloss(U.PINK) if k % 2 == 0 else white, 7, 3, Vector3(1.0, 0.45, 1.0))


static func _trunk(kit: MeshKit, base: Vector3, top: Vector3, bow: Vector3) -> void:
	var n: int = 9
	var prev: Vector3 = base
	for i: int in range(1, n + 1):
		var t: float = float(i) / float(n)
		var p: Vector3 = base.lerp(top, t) + bow * sin(PI * t)
		var r0: float = lerpf(0.42, 0.28, float(i - 1) / float(n))
		var r1: float = lerpf(0.42, 0.28, t)
		U.tube(kit, prev, p, r0, r1, U.matte(E.WOOD) if i % 2 == 0 else U.matte(E.WOOD_L), 8, false)
		prev = p


static func _palms(kit: MeshKit) -> void:
	for sz: float in [-1.0, 1.0]:
		var top: Vector3 = Vector3(0.0, AY + 0.1, sz * 7.0)
		for sx: float in [-1.0, 1.0]:
			_trunk(kit, Vector3(sx * 3.6, SAND_Y, sz * 7.0), top, Vector3(sx * 0.5, 0.0, 0.0))
			# Roots and a few shells at the foot.
			U.ball(kit, Vector3(sx * 3.6, SAND_Y + 0.2, sz * 7.0), 0.6, U.matte(E.WOOD), 8, 4, Vector3(1.0, 0.6, 1.0))
		# The axle and its golden caps.
		U.tube(kit, Vector3(0.0, AY, sz * 5.9), Vector3(0.0, AY, sz * 7.4), 0.32, 0.32, U.metal(U.GOLD), 8, true)
		U.ball(kit, Vector3(0.0, AY, sz * 7.45), 0.5, U.metal(U.GOLD), 8, 5)
		U.ball(kit, Vector3(0.0, AY, sz * 7.0), 0.62, U.gloss(U.CORAL), 8, 5)
		# Fronds, nine of them, and three coconuts.
		var greens: Array[Color] = [U.gloss(E.LEAF), U.gloss(E.LEAF_L), U.gloss(E.LEAF_D)]
		for f: int in 9:
			var yaw: float = TAU * float(f) / 9.0
			var dir: Vector3 = Vector3(cos(yaw), 0.0, sin(yaw))
			var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
			var prev: Vector3 = top + Vector3(0.0, 0.3, 0.0)
			for k: int in 5:
				var t: float = float(k + 1) / 5.0
				var p: Vector3 = top + Vector3(0.0, 0.3, 0.0) + dir * 2.1 * t + Vector3(0.0, 1.0 * sin(t * 2.6) - 0.6 * t * t, 0.0)
				var w0: float = 0.5 * (1.0 - float(k) / 5.0)
				var w1: float = 0.5 * (1.0 - t)
				var col: Color = greens[(f + k) % 3]
				kit.quad_flat(prev - side * w0, prev + side * w0, p + side * w1, p - side * w1, col, Vector3.UP)
				kit.quad_flat(prev - side * w0, prev + side * w0, p + side * w1, p - side * w1, col, Vector3.DOWN)
				prev = p
		for c: int in 3:
			var a: float = TAU * float(c) / 3.0
			U.ball(kit, top + Vector3(cos(a) * 0.38, -0.25, sin(a) * 0.38), 0.2, U.matte("#7A4A2A"), 7, 4)


static func _beach(kit: MeshKit) -> void:
	var wood: Color = U.matte(E.WOOD)
	var wood_l: Color = U.matte(E.WOOD_L)
	var thatch: Color = U.matte("#E2B25C")
	# The palm hut: four posts, a counter, a round thatched roof with a coral band.
	var hut: Vector3 = Vector3(-10.6, SAND_Y, 3.4)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			U.tube(kit, hut + Vector3(sx * 1.3, 0.0, sz * 1.3), hut + Vector3(sx * 1.3, 2.4, sz * 1.3), 0.12, 0.1, wood, 6, true)
	kit.block(hut + Vector3(-1.4, 0.0, -1.4), hut + Vector3(1.4, 0.15, 1.4), wood_l, 0.04, 1)
	kit.block(hut + Vector3(-1.3, 0.8, 0.9), hut + Vector3(1.3, 1.0, 1.4), U.gloss(U.CORAL), 0.04, 1)
	kit.block(hut + Vector3(-1.3, 0.15, 0.9), hut + Vector3(1.3, 0.8, 1.35), U.gloss(U.SUN), 0.04, 1)
	kit.lathe(Transform3D(Basis.IDENTITY, hut + Vector3(0.0, 2.3, 0.0)), PackedVector2Array([Vector2(2.1, 0.0), Vector2(2.0, 0.2), Vector2(1.2, 0.8), Vector2(0.0, 1.5)]), 12, thatch, false, 0.0, PackedColorArray([thatch, U.tone(thatch, -0.12)]))
	kit.torus(Transform3D(Basis.IDENTITY, hut + Vector3(0.0, 2.35, 0.0)), 2.05, 0.1, U.gloss(U.CORAL), 14, 4)
	U.ball(kit, hut + Vector3(0.0, 3.85, 0.0), 0.18, U.glow(U.SUN), 7, 4)
	for k: int in 5:
		U.bulb(kit, hut + Vector3(cos(float(k) * 1.26) * 2.0, 2.2, sin(float(k) * 1.26) * 2.0), 0.09, U.glow(U.PINK))
	# A coconut drink on the counter, with a pink umbrella.
	U.ball(kit, hut + Vector3(0.6, 1.2, 1.15), 0.18, U.matte("#7A4A2A"), 7, 4)
	U.tube(kit, hut + Vector3(0.6, 1.3, 1.15), hut + Vector3(0.7, 1.7, 1.15), 0.015, 0.015, U.gloss(U.WHITE), 4, false)
	U.dome(kit, hut + Vector3(0.7, 1.7, 1.15), 0.2, U.gloss(U.PINK), 7, 3)
	E.gull(kit, hut + Vector3(-1.3, 2.4, -1.3), 0.7, 1.0)
	# Surf boards on a rack, with beach umbrellas.
	var rack: Vector3 = Vector3(-10.6, SAND_Y, -4.4)
	for sz2: float in [-1.0, 1.0]:
		U.tube(kit, rack + Vector3(-1.2, 0.0, sz2 * 0.5), rack + Vector3(-1.2, 1.6, sz2 * 0.5), 0.07, 0.07, wood, 5, true)
		U.tube(kit, rack + Vector3(1.2, 0.0, sz2 * 0.5), rack + Vector3(1.2, 1.6, sz2 * 0.5), 0.07, 0.07, wood, 5, true)
	U.tube(kit, rack + Vector3(-1.2, 1.6, 0.0), rack + Vector3(1.2, 1.6, 0.0), 0.07, 0.07, wood, 5, true)
	var board_cols: Array[Color] = [U.gloss(U.CORAL), U.gloss(U.SUN), U.gloss(U.SKY), U.gloss(U.MINT)]
	for b: int in 4:
		var ol: PackedVector2Array = U.ellipse(0.28, 1.5, 14)
		U.plate(kit, ol, 0.06, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -0.12 + 0.07 * float(b)) * Basis(Vector3.UP, 0.0), rack + Vector3(-0.9 + 0.6 * float(b), 1.65, 0.0)), board_cols[b])
		U.plate(kit, U.ellipse(0.06, 1.2, 8), 0.07, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -0.12 + 0.07 * float(b)), rack + Vector3(-0.9 + 0.6 * float(b), 1.65, 0.0)), U.gloss(U.WHITE))
	for u: int in 2:
		var up: Vector3 = Vector3(10.6, SAND_Y, -5.0 + 3.0 * float(u))
		U.tube(kit, up, up + Vector3(0.0, 2.6, 0.0), 0.05, 0.04, U.metal(U.WARM), 6, true)
		U.striped(kit, Transform3D(Basis.IDENTITY, up + Vector3(0.0, 2.4, 0.0)), PackedVector2Array([Vector2(1.6, 0.0), Vector2(1.0, 0.5), Vector2(0.0, 0.85)]), U.gloss(U.CORAL) if u == 0 else U.gloss(U.SKY), U.gloss(U.WHITE), 10)
		U.ball(kit, up + Vector3(0.0, 3.3, 0.0), 0.08, U.metal(U.GOLD), 6, 3)
		# A towel on the sand.
		kit.block(up + Vector3(-1.0, 0.0, 0.8), up + Vector3(0.4, 0.04, 2.0), U.gloss(U.SUN), 0.0)
		kit.block(up + Vector3(-1.0, 0.04, 1.1), up + Vector3(0.4, 0.05, 1.3), U.gloss(U.WHITE), 0.0)
		_sunbather(kit, up + Vector3(-0.3, 0.05, 1.45), 0.0, U.gloss(U.CORAL) if u == 0 else U.gloss(U.MINT))
	kit.block(Vector3(6.6, SAND_Y, -3.3), Vector3(8.0, SAND_Y + 0.04, -1.9), U.gloss(U.SKY), 0.0)
	_sunbather(kit, Vector3(7.3, SAND_Y + 0.05, -2.6), PI * 0.5, U.gloss(U.SUN))
	# The shark pool: a stone rim, water, and the fin part moves in it.
	var pool: Vector3 = Vector3(10.0, SAND_Y, 3.5)
	kit.block(pool + Vector3(-3.0, 0.0, -1.8), pool + Vector3(3.0, 0.1, 1.8), U.gloss(U.WHITE), 0.04, 1)
	kit.block(pool + Vector3(-2.8, 0.1, -1.6), pool + Vector3(2.8, 0.14, 1.6), U.gloss(U.NAVY), 0.0)
	var w: Color = E.water("#2B9FE6")
	kit.quad_flat(pool + Vector3(-2.8, 0.1, -1.6), pool + Vector3(2.8, 0.1, -1.6), pool + Vector3(2.8, 0.1, 1.6), pool + Vector3(-2.8, 0.1, 1.6), w, Vector3.UP)
	kit.block(pool + Vector3(-2.9, 0.1, -1.7), pool + Vector3(2.9, 0.6, -1.5), U.gloss(U.WHITE), 0.03, 1)
	kit.block(pool + Vector3(-2.9, 0.1, 1.5), pool + Vector3(2.9, 0.6, 1.7), U.gloss(U.WHITE), 0.03, 1)
	kit.block(pool + Vector3(-2.9, 0.1, -1.5), pool + Vector3(-2.7, 0.6, 1.5), U.gloss(U.WHITE), 0.03, 1)
	kit.block(pool + Vector3(2.7, 0.1, -1.5), pool + Vector3(2.9, 0.6, 1.5), U.gloss(U.WHITE), 0.03, 1)
	# A sign: beware of the shark, a red and white pole with a fin on top.
	U.tube(kit, pool + Vector3(-3.4, 0.0, 1.6), pool + Vector3(-3.4, 2.0, 1.6), 0.06, 0.06, U.gloss(U.WHITE), 5, true)
	U.plate(kit, PackedVector2Array([Vector2(-0.35, 0.0), Vector2(0.35, 0.0), Vector2(-0.1, 0.8)]), 0.05, Transform3D(Basis.IDENTITY, pool + Vector3(-3.4, 2.0, 1.6)), U.gloss(U.RED))
	# Starfish and sandcastle.
	U.star(kit, Vector3(3.0, SAND_Y + 0.03, -5.8), 0.5, 0.22, 0.05, U.gloss(U.CORAL), 0.0, 5, 0.0)
	var cs: Vector3 = Vector3(5.0, SAND_Y, -5.6)
	kit.cylinder(cs, cs + Vector3(0.0, 0.7, 0.0), 0.7, 0.55, 10, U.matte("#EBC57D"), true, true)
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + 0.7
		kit.cylinder(cs + Vector3(cos(a) * 0.7, 0.0, sin(a) * 0.7), cs + Vector3(cos(a) * 0.7, 1.1, sin(a) * 0.7), 0.2, 0.17, 7, U.matte("#EBC57D"), true, true)
	U.flag_pole(kit, cs + Vector3(0.0, 0.7, 0.0), 1.0, U.matte(E.WOOD), U.gloss(U.RED), U.gloss(U.SUN), Vector3.RIGHT, 0.5)


## A person lying on a towel: head, body, two arms, two legs, a sun hat.
static func _sunbather(kit: MeshKit, p: Vector3, yaw: float, suit: Color) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	var skin: Color = U.gloss("#E8B58C")
	kit.sphere(p + b * Vector3(0.0, 0.15, 0.0), 0.28, suit, 7, 4, true, Vector3(1.5, 0.55, 0.9), b)
	U.ball(kit, p + b * Vector3(0.62, 0.17, 0.0), 0.19, skin, 7, 4)
	U.dome(kit, p + b * Vector3(0.62, 0.3, 0.0), 0.3, U.gloss(U.SUN), 7, 3, 0.5)
	for sz: float in [-1.0, 1.0]:
		U.tube(kit, p + b * Vector3(-0.35, 0.12, sz * 0.12), p + b * Vector3(-0.95, 0.1, sz * 0.2), 0.08, 0.06, skin, 4, true)
		U.tube(kit, p + b * Vector3(0.3, 0.14, sz * 0.25), p + b * Vector3(0.1, 0.12, sz * 0.5), 0.06, 0.05, skin, 4, true)


# ----------------------------------------------------------------- board

static func _board(kit: MeshKit) -> void:
	var rows: Array[PackedVector3Array] = []
	var n: int = 15
	var length: float = 6.4
	for i: int in n:
		var s: float = -length + 2.0 * length * float(i) / float(n - 1)
		var phi: float = s / R
		var w: float = 0.2 + 1.95 * sqrt(maxf(0.0, 1.0 - pow(absf(s) / length, 2.6)))
		var ring: PackedVector3Array = PackedVector3Array()
		var sp: Vector2 = Vector2(sin(phi), -cos(phi))
		var rb: float = R
		var rt: float = R - 0.5
		var rm: float = R - 0.25
		var kw: float = 0.92
		ring.append(Vector3(rt * sp.x, rt * sp.y, -w * kw))
		ring.append(Vector3(rm * sp.x, rm * sp.y, -w))
		ring.append(Vector3(rb * sp.x, rb * sp.y, -w * kw))
		ring.append(Vector3(rb * sp.x, rb * sp.y, w * kw))
		ring.append(Vector3(rm * sp.x, rm * sp.y, w))
		ring.append(Vector3(rt * sp.x, rt * sp.y, w * kw))
		rows.append(ring)
	var cols: PackedColorArray = PackedColorArray([U.gloss(U.CORAL), U.gloss(U.CORAL), U.gloss(U.WHITE), U.gloss(U.CORAL), U.gloss(U.CORAL), U.gloss(U.SUN)])
	U.loft(kit, rows, cols, Vector3.ZERO, false, false, true)
	# A white stripe and bumper tubes along both edges, bulbs on the nose.
	for sz: float in [-1.0, 1.0]:
		var prev: Vector3 = Vector3.ZERO
		for i2: int in n:
			var s2: float = -length + 2.0 * length * float(i2) / float(n - 1)
			var phi2: float = s2 / R
			var w2: float = 0.2 + 1.95 * sqrt(maxf(0.0, 1.0 - pow(absf(s2) / length, 2.6)))
			var p: Vector3 = Vector3((R - 0.5) * sin(phi2), -(R - 0.5) * cos(phi2) + 0.06, sz * w2 * 0.96)
			if i2 > 0:
				U.tube(kit, prev, p, 0.11, 0.11, U.gloss(U.SUN), 6, false)
			prev = p
	# Pedestals under the three turntables.
	for t: int in 3:
		var phi3: float = TURN_S[t] / (R - 0.5)
		var rp: float = R - 0.5
		var xf: Transform3D = Transform3D(Basis(Vector3(0.0, 0.0, 1.0), phi3), Vector3(rp * sin(phi3), -rp * cos(phi3), 0.0))
		kit.lathe(xf, PackedVector2Array([Vector2(0.0, -0.1), Vector2(1.6, -0.1), Vector2(1.5, 0.0), Vector2(1.5, 0.2), Vector2(0.0, 0.2)]), 14, U.metal(U.GOLD), true)
	# Spars up to the axle: two pairs of tubes with a golden hub at each end.
	for sz2: float in [-1.0, 1.0]:
		var zc: float = sz2 * 2.2
		for s3: float in [-1.8, 1.8]:
			var ph: float = s3 / (R - 0.5)
			var foot: Vector3 = Vector3((R - 0.5) * sin(ph), -(R - 0.5) * cos(ph) + 0.15, zc)
			U.tube(kit, Vector3(0.0, 0.0, zc), foot, 0.1, 0.12, U.metal(U.GOLD), 6, true)
			U.ball(kit, foot, 0.17, U.gloss(U.SUN), 7, 4)
		U.tube(kit, Vector3(0.0, 0.0, zc), Vector3(0.0, 0.0, zc + sz2 * 0.35), 0.45, 0.45, U.gloss(U.CORAL), 10, true)
		U.ball(kit, Vector3(0.0, 0.0, zc + sz2 * 0.36), 0.38, U.metal(U.GOLD), 8, 4)
		# A cross brace between the spars, partway up.
		var a0: Vector3 = Vector3(0.0, -R * 0.55, zc)
		U.tube(kit, a0 + Vector3(-1.0, 0.05, 0.0), a0 + Vector3(1.0, -0.05, 0.0), 0.06, 0.06, U.gloss(U.WHITE), 5, false)
	# The bulbs along the nose and tail.
	var bulbs: Array[Color] = [U.glow(U.PINK), U.glow(U.SUN)]
	for e: float in [-1.0, 1.0]:
		var phe: float = e * (length - 0.4) / R
		for k: int in 5:
			var zk: float = (float(k) - 2.0) * 0.18
			U.bulb(kit, Vector3((R - 0.55) * sin(phe), -(R - 0.55) * cos(phe) + 0.1, zk), 0.08, bulbs[k % 2])


static func _pad(kit: MeshKit, index: int) -> void:
	var tones: Array[Color] = [U.gloss(U.SKY), U.gloss(U.MINT), U.gloss(U.PINK)]
	var tone_a: Color = tones[index]
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.08), Vector2(PAD_R, -0.08), Vector2(PAD_R + 0.06, 0.0), Vector2(PAD_R, 0.1)]), 18, gold, true)
	U.sectors(kit, 0.1, 0.4, PAD_R, tone_a, white, 16)
	U.annulus(kit, 0.11, PAD_R - 0.3, PAD_R - 0.18, U.gloss(U.CORAL), 18)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), PAD_R, 0.08, U.gloss(U.CORAL), 18, 5)
	kit.cylinder(Vector3(0.0, 0.1, 0.0), Vector3(0.0, 0.9, 0.0), 0.5, 0.36, 10, U.gloss(U.SUN), true, true)
	U.ball(kit, Vector3(0.0, 1.05, 0.0), 0.3, U.glow(U.SUN), 8, 5)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, 0.0)), PAD_R - 0.05, 12, 0.07, E.cl([U.glow(U.PINK), U.glow(U.SUN)]))
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0 + PI * 0.5
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		U.seat(kit, Transform3D(ContentUtil.yaw_forward(out), out * 1.15 + Vector3(0.0, 0.66, 0.0)), U.gloss(U.CORAL) if k % 2 == 0 else U.gloss(U.SUN), U.metal(U.WARM), 0.5)


static func _fin(kit: MeshKit) -> void:
	var grey: Color = U.gloss("#7F93B8")
	U.plate(kit, PackedVector2Array([Vector2(-0.5, 0.0), Vector2(0.55, 0.0), Vector2(0.2, 0.75), Vector2(-0.1, 1.05), Vector2(-0.3, 0.6)]), 0.08, Transform3D(Basis.IDENTITY, Vector3.ZERO), grey)
	# A white ripple ring round the fin.
	kit.torus(Transform3D.IDENTITY, 0.8, 0.04, U.gloss(U.WHITE), 14, 4)
	U.ball(kit, Vector3(0.0, 0.0, 0.0), 0.3, grey, 7, 3, Vector3(1.8, 0.3, 0.8))


static func _crab(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	U.ball(kit, Vector3(0.0, 0.15, 0.0), 0.2, red, 8, 4, Vector3(1.3, 0.7, 1.0))
	for sx: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(sx * 0.32, 0.3, -0.14), 0.1, red, 6, 3)
		U.ball(kit, Vector3(sx * 0.08, 0.34, -0.14), 0.045, U.matte(U.NAVY), 5, 3)
		for k: int in 3:
			U.tube(kit, Vector3(sx * 0.2, 0.1, -0.05 + 0.1 * float(k)), Vector3(sx * 0.4, 0.0, -0.05 + 0.12 * float(k)), 0.015, 0.015, red, 4, false)
