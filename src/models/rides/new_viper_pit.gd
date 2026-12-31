# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Viper Pit: a ruined jungle temple ring with five thick vipers on a turning
## crown. Each snake rears up out of the pit with its hood spread, six riders
## on the hood in front. Three rear high while two stay low, so they do not
## tangle. A carved snake head is the gate. Steam hisses from the vents.
## 6 by 6 tiles. Palette: broken sandstone, moss and vines, five snake colors.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const G: GDScript = preload("res://src/models/rides/new_util_g.gd")

const HUB_Y: float = 1.6
const WALK: float = 2.9
const SOCKET: float = 2.5
const HEAD_AT: Vector3 = Vector3(1.8, 2.45, 0.0)


static func _h(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + 4.1) * 43758.5453, 1.0)


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var sand: Color = U.gloss(G.SAND)
	var sand_dark: Color = U.gloss(G.SAND_DARK)
	var stone: Color = U.gloss("#D8C9A8")
	var moss: Color = U.gloss(G.LEAF)
	var vine: Color = U.gloss(G.DEEP)
	var lime: Color = U.gloss(G.LIME)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var sun: Color = U.gloss(U.SUN)
	var cream: Color = U.gloss(U.WARM)
	var steel: Color = U.metal(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var eye_g: Color = U.glow(U.MINT)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.MINT)
	var snake_cols: Array[Color] = [U.gloss(G.LEAF), U.gloss(U.RED), U.gloss(U.SUN), U.gloss(G.LEAF), U.gloss(U.RED)]
	var snake_dark: Array[Color] = [U.gloss(G.DEEP), U.gloss("#B3262F"), U.gloss(U.ORANGE), U.gloss(G.DEEP), U.gloss("#B3262F")]
	# --- The temple floor and the pit ---------------------------------------------
	for c: int in 3:
		var y0: float = float(c) * 0.97
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(11.6 - 0.05 * float(c), y0), Vector2(11.7 - 0.05 * float(c), y0 + 0.1), Vector2(11.7 - 0.05 * float(c), y0 + 0.95)]), 20, sand if c % 2 == 0 else sand_dark, false)
	U.annulus(kit, WALK, 8.2, 11.7, stone, 24)
	# Cracks and a few flagstones on the walkway.
	for i: int in 14:
		var a: float = TAU * (float(i) + _h(i)) / 14.0
		var rr: float = 8.9 + 2.2 * _h(i + 40)
		kit.box(Transform3D(Basis(Vector3.UP, -a + 0.4 * _h(i + 9)), Vector3(cos(a) * rr, WALK + 0.03, sin(a) * rr)), Vector3(0.5 + 0.4 * _h(i + 3), 0.03, 0.06), sand_dark, 0.0)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, WALK, 0.0)), 8.2, 0.16, sand_dark, 18, 5)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(8.2, WALK), Vector2(8.0, 1.6), Vector2(7.6, 0.4)]), 24, sand_dark, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.4), Vector2(7.6, 0.4)]), 20, U.gloss("#4B3F6B"), false)
	for r: float in [4.4, 6.0, 7.2]:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0)), r, 0.08, eye_g, 20, 4)
	# --- Broken wall: blocks of different heights, gaps, moss and vines -----------------
	for i2: int in 24:
		var a2: float = TAU * float(i2) / 24.0
		if absf(a2 - PI * 0.5) < 0.45 or i2 == 5 or i2 == 17:
			continue
		var hgt: float = 0.7 + 1.9 * _h(i2 + 100)
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, -a2 + PI * 0.5), Vector3(cos(a2) * 11.3, WALK + hgt * 0.5, sin(a2) * 11.3))
		kit.box(xf, Vector3(1.15, hgt * 0.5, 0.3), stone if i2 % 2 == 0 else sand, 0.0)
		if i2 % 3 == 0:
			U.ball(kit, Vector3(cos(a2) * 11.3, WALK + hgt, sin(a2) * 11.3), 0.6, moss, 6, 3, Vector3(1.4, 0.4, 0.7))
		if i2 % 4 == 1:
			var top: Vector3 = Vector3(cos(a2) * 11.65, WALK + hgt, sin(a2) * 11.65)
			U.tube(kit, top, top + Vector3(0.0, -hgt - 2.0, 0.0), 0.08, 0.05, vine, 4, false)
			U.ball(kit, top + Vector3(0.0, -0.9, 0.0), 0.28, lime, 5, 3, Vector3(1.0, 1.4, 1.0))
			U.ball(kit, top + Vector3(0.0, -1.8, 0.0), 0.24, lime, 5, 3, Vector3(1.0, 1.4, 1.0))
	# Corner columns, two whole and two broken, wrapped in vines. A drum lies fallen.
	var heights: Array[float] = [4.8, 2.6, 3.4, 4.8]
	var ci: int = 0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p: Vector3 = Vector3(sx * 10.2, 0.0, sz * 10.2)
			var hc: float = heights[ci]
			kit.cylinder(p, p + Vector3(0.0, hc, 0.0), 0.95, 0.8, 8, stone, true, false)
			for b: int in 2:
				kit.cylinder(p + Vector3(0.0, 0.5 + float(b) * 1.6, 0.0), p + Vector3(0.0, 0.8 + float(b) * 1.6, 0.0), 1.05, 1.05, 8, sand_dark, true, false)
			if ci == 0 or ci == 3:
				U.ball(kit, p + Vector3(0.0, hc + 0.55, 0.0), 0.95, stone, 8, 5, Vector3(1.0, 0.8, 1.2))
				var face: Vector3 = Vector3(-sx, 0.0, -sz).normalized()
				var side: Vector3 = Vector3(-face.z, 0.0, face.x)
				for e: float in [-1.0, 1.0]:
					U.ball(kit, p + Vector3(0.0, hc + 0.75, 0.0) + face * 0.75 + side * e * 0.38, 0.2, eye_g, 6, 4)
			else:
				kit.box(Transform3D(Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, 0.7), p + Vector3(0.0, hc + 0.1, 0.0)), Vector3(0.7, 0.3, 0.5), stone, 0.05)
			# A vine winding up the column.
			var prev: Vector3 = p + Vector3(0.9, 0.2, 0.0)
			for k: int in 6:
				var ang: float = 1.1 * float(k + 1)
				var q: Vector3 = p + Vector3(cos(ang) * 0.95, 0.2 + hc * float(k + 1) / 6.2, sin(ang) * 0.95)
				U.tube(kit, prev, q, 0.1, 0.1, vine, 4, false)
				if k % 2 == 1:
					U.ball(kit, q, 0.26, lime, 5, 3, Vector3(1.0, 0.6, 1.0))
				prev = q
			U.ball(kit, p + Vector3(sx * -1.3, 0.35, sz * 0.2), 0.7, moss, 8, 4, Vector3(1.0, 0.6, 1.0))
			for l: int in 3:
				G.spike(kit, p + Vector3(sx * 1.3, 0.1, sz * (0.3 + 0.4 * float(l))), Vector3(sx * 0.5, 1.0, sz * 0.2 * float(l - 1)), 1.4, 0.14, lime, 4)
			ci += 1
	kit.cylinder(Vector3(-7.6, 0.45, 11.3 - 1.0), Vector3(-5.9, 0.45, 11.3 - 1.0), 0.8, 0.8, 8, stone, true, false)
	# --- The gate: two posts and a carved snake head over the stairs -----------------
	U.stairs(kit, Vector3(0.0, 0.0, 12.0), 0.0, 3.2, 12, 0.242, 0.3, stone, sand_dark)
	for gx: float in [-2.4, 2.4]:
		kit.cylinder(Vector3(gx, WALK, 10.4), Vector3(gx, WALK + 3.8, 10.4), 0.5, 0.42, 8, stone, true, false)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(gx, WALK + 1.4, 10.4)), 0.5, 0.1, gold, 10, 4)
		U.ball(kit, Vector3(gx + signf(gx) * 0.2, WALK + 0.6, 10.9), 0.6, moss, 6, 3, Vector3(1.0, 0.6, 1.0))
	var gy: float = WALK + 4.6
	kit.sphere(Vector3(0.0, gy, 10.4), 1.0, stone, 14, 7, true, Vector3(3.4, 1.0, 1.4))
	kit.sphere(Vector3(0.0, gy - 0.65, 10.9), 1.0, sand_dark, 12, 5, true, Vector3(2.6, 0.45, 1.0))
	for e2: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(e2 * 1.3, gy + 0.55, 11.4), 0.45, eye_g, 8, 5)
		U.ball(kit, Vector3(e2 * 1.3, gy + 0.55, 11.8), 0.16, navy, 5, 3)
		G.spike(kit, Vector3(e2 * 1.5, gy - 0.5, 11.3), Vector3(0.0, -1.0, 0.0), 1.3, 0.2, white, 5)
		U.ball(kit, Vector3(e2 * 0.5, gy + 0.2, 11.7), 0.14, navy, 4, 3)
	var tg0: Vector3 = Vector3(0.0, gy - 0.9, 11.6)
	kit.tri_flat(tg0 + Vector3(-0.2, 0.0, 0.0), tg0 + Vector3(0.2, 0.0, 0.0), tg0 + Vector3(0.0, -1.4, 0.35), U.matte(U.RED), Vector3.BACK)
	kit.tri_flat(tg0 + Vector3(-0.2, 0.0, 0.0), tg0 + Vector3(0.0, -1.4, 0.35), tg0 + Vector3(0.2, 0.0, 0.0), U.matte(U.RED), Vector3.FORWARD)
	U.bulb_row(kit, Vector3(-3.0, gy + 1.02, 10.0), Vector3(3.0, gy + 1.02, 10.0), 7, 0.1, [bulb_a, bulb_b] as Array[Color])
	U.sign_board(kit, Vector3(-5.6, WALK, 9.6), 0.0, 3.2, 0.8, navy, gold, bulb_a, steel)
	U.star(kit, Vector3(-5.6, WALK + 1.47, 9.72), 0.34, 0.14, 0.06, eye_g, 0.0)
	# --- The mound in the middle, with five dark holes round it ------------------------
	var s0: int = kit.size()
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.4, 0.4), Vector2(3.8, 1.1), Vector2(3.0, 1.45), Vector2(0.0, 1.45)]), 12, sand_dark, false)
	kit.jitter_from(s0, 0.08, 3)
	for k2: int in 5:
		var a3: float = TAU * float(k2) / 5.0
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(cos(a3) * SOCKET, 1.38, sin(a3) * SOCKET)), PackedVector2Array([Vector2(0.0, 0.1), Vector2(1.2, 0.1)]), 10, navy, false)
	# Vent holes with steam clouds (the two near the stairs stand still).
	for v: Vector3 in [Vector3(-8.8, 0.0, 6.0), Vector3(8.8, 0.0, 6.0)]:
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(v.x, WALK, v.z)), PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.55, 0.03)]), 8, navy, false)
		G.cloud(kit, Vector3(v.x, WALK + 1.2, v.z), 0.5, U.matte(G.SMOKE))
	kit.paint_color(0, sand)
	kit.paint_color(1, moss)
	kit.paint_color(2, sun)
	kit.paint_color(3, sand_dark)
	result.lights = [Vector3(0.0, 1.2, 0.0), Vector3(-10.2, 5.0, -10.2), Vector3(10.2, 5.0, -10.2), Vector3(0.0, 8.0, 10.6)]
	# --- The crown --------------------------------------------------------------------
	var crown: MeshKit = MeshKit.new()
	crown.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(4.0, 0.0), Vector2(4.0, 0.4), Vector2(3.6, 0.55), Vector2(0.0, 0.55)]), 16, gold, true)
	U.torus(crown, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), 3.7, 0.12, navy, 16, 5)
	crown.cylinder(Vector3(0.0, 0.5, 0.0), Vector3(0.0, 2.2, 0.0), 0.75, 0.55, 10, stone, true, true)
	U.ball(crown, Vector3(0.0, 2.55, 0.0), 0.5, eye_g, 8, 5)
	for k3: int in 5:
		var a4: float = TAU * float(k3) / 5.0
		U.ball(crown, Vector3(cos(a4) * SOCKET, 0.62, sin(a4) * SOCKET), 0.9, snake_dark[k3], 8, 4, Vector3(1.0, 0.5, 1.0))
	var hub_i: int = ContentUtil.add_part(result, crown, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3.UP, 0.55, 0.0, 0.0)
	# --- The five snakes: each one S curve from the pit, head facing out ---------------
	# Snakes 0, 2 and 4 rear high, 1 and 3 stay low.
	var tilt_amt: Array[float] = [1.3, 0.5, 1.2, 0.45, 1.3]
	var low_pts: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.0, 0.1), Vector2(2.0, 0.6), Vector2(2.9, 1.6), Vector2(3.4, 2.8), Vector2(3.55, 3.8), Vector2(3.5, 4.6)]
	var neck_pts: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.05, 0.9), Vector2(0.4, 1.7), Vector2(1.1, 2.3), Vector2(1.8, 2.5)]
	for k4: int in 5:
		var a5: float = TAU * float(k4) / 5.0
		var col: Color = snake_cols[k4]
		var dark: Color = snake_dark[k4]
		var low: MeshKit = MeshKit.new()
		_curve(low, low_pts, 1.15, 0.9, col, dark, k4 % 3)
		low.paint_color(0, col)
		var piv: Transform3D = Transform3D(Basis(Vector3.UP, -a5), Vector3(cos(a5) * SOCKET, 1.45, sin(a5) * SOCKET))
		var low_i: int = ContentUtil.add_part(result, low, piv, hub_i, "swing", Vector3.BACK, 0.2 + 0.03 * float(k4), 0.1, float(k4) * 0.37)
		var up: MeshKit = MeshKit.new()
		_curve(up, neck_pts, 0.9, 0.75, col, dark, k4 % 3)
		var hs: int = up.size()
		_head(up, col, dark, steel, white, navy, eye_g)
		var seats: Array[Transform3D] = []
		var face2: Basis = ContentUtil.yaw_forward(Vector3.RIGHT)
		for row: int in 2:
			for c2: int in 3:
				var at: Vector3 = Vector3(0.8 + float(row) * 1.1, 0.68, (float(c2) - 1.0) * 0.85)
				U.seat(up, Transform3D(face2, at), white if (row + c2) % 2 == 0 else col, steel, 0.5, true)
				seats.append(Transform3D(face2, at + HEAD_AT))
		up.transform_from(hs, Transform3D(Basis.IDENTITY, HEAD_AT))
		up.paint_color(0, col)
		var up_i: int = ContentUtil.add_part(result, up, Transform3D(Basis.IDENTITY, Vector3(low_pts[6].x, low_pts[6].y, 0.0)), low_i, "tilt", Vector3.BACK, 0.28, tilt_amt[k4], 0.0)
		for s2: Transform3D in seats:
			ContentUtil.add_seat(result, up_i, s2)
	# --- Steam rising from two vents (the back corners of the walkway) -------------------
	for k5: int in 2:
		var st: MeshKit = MeshKit.new()
		G.cloud(st, Vector3.ZERO, 0.8, U.matte(G.SMOKE))
		G.cloud(st, Vector3(0.0, 1.4, 0.0), 0.6, U.matte(G.SMOKE_DARK))
		var si: int = ContentUtil.add_part(result, st, Transform3D(Basis.IDENTITY, Vector3(-8.8 + 17.6 * float(k5), WALK + 1.2, -6.0)), -1, "bob", Vector3.UP, 0.2, 1.0, 0.5 * float(k5))
		result.parts[si]["idle"] = 0.7
	return ContentUtil.finish(result, kit)


## The head, built around its own origin (x forward) and moved to HEAD_AT by
## the caller. A small tray in the snake color carries the riders, a curved
## thin hood of slats stands behind them, then the snout, eyes, fangs, tongue.
static func _head(up: MeshKit, col: Color, dark: Color, steel: Color, white: Color, navy: Color, eye_g: Color) -> void:
	up.block(Vector3(-0.2, -0.15, -1.2), Vector3(2.9, 0.2, 1.2), col, 0.06, 1)
	up.block(Vector3(-0.2, 0.2, -1.2), Vector3(2.9, 0.5, -1.05), col, 0.03, 1)
	up.block(Vector3(-0.2, 0.2, 1.05), Vector3(2.9, 0.5, 1.2), col, 0.03, 1)
	# The hood: nine slats on an arc, edges bent forward, glowing top rim.
	for i: int in 9:
		var ph: float = -1.0 + 0.25 * float(i)
		var hh: float = 2.7 * (1.0 - 0.55 * ph * ph)
		var zx: float = ph * 2.6
		var xx: float = -0.8 + 0.7 * ph * ph
		var yaw: Basis = Basis(Vector3.UP, atan(0.54 * ph))
		up.box(Transform3D(yaw, Vector3(xx, 0.3 + hh * 0.5, zx)), Vector3(0.06, hh * 0.5, 0.36), col if i % 2 == 0 else dark, 0.0)
		U.ball(up, Vector3(xx, 0.3 + hh + 0.05, zx), 0.17, U.glow(U.SUN) if i % 2 == 0 else U.glow(U.MINT), 4, 3)
		if absi(i - 4) <= 2:
			up.box(Transform3D(yaw, Vector3(xx - 0.07, 1.4, zx)), Vector3(0.02, 0.45, 0.28), dark if i % 2 == 0 else col, 0.0)
			U.ball(up, Vector3(xx - 0.1, 1.4, zx), 0.1, U.glow(U.MINT), 4, 3)
	# Snout, eyes, fangs and a forked tongue.
	up.sphere(Vector3(3.4, 0.55, 0.0), 0.9, col, 10, 5, true, Vector3(1.4, 0.85, 1.2))
	for e: float in [-1.0, 1.0]:
		U.ball(up, Vector3(2.8, 1.2, e * 0.6), 0.4, eye_g, 6, 4)
		U.ball(up, Vector3(3.1, 1.25, e * 0.66), 0.14, navy, 5, 3)
		G.spike(up, Vector3(3.3, 0.3, e * 0.6), Vector3(0.0, -1.0, 0.0), 0.95, 0.17, white, 5)
		var tip: Vector3 = Vector3(6.4, 0.15, e * 0.55)
		var mid: Vector3 = Vector3(5.4, 0.3, 0.0)
		up.tri_flat(Vector3(4.4, 0.3, -0.18), Vector3(4.4, 0.3, 0.18), mid, U.matte(U.RED), Vector3.UP)
		up.tri_flat(Vector3(4.4, 0.3, -0.18), mid, Vector3(4.4, 0.3, 0.18), U.matte(U.RED), Vector3.DOWN)
		up.tri_flat(mid + Vector3(0.0, 0.0, e * 0.12), mid - Vector3(0.0, 0.0, e * 0.12), tip, U.matte(U.RED), Vector3.UP)
		up.tri_flat(mid + Vector3(0.0, 0.0, e * 0.12), tip, mid - Vector3(0.0, 0.0, e * 0.12), U.matte(U.RED), Vector3.DOWN)
	U.bulb_row(up, Vector3(-0.1, 0.05, -1.24), Vector3(2.8, 0.05, -1.24), 3, 0.1, [U.glow(U.MINT), U.glow(U.SUN)] as Array[Color])
	U.bulb_row(up, Vector3(-0.1, 0.05, 1.24), Vector3(2.8, 0.05, 1.24), 3, 0.1, [U.glow(U.MINT), U.glow(U.SUN)] as Array[Color])


## A round body along a curve in the x and y plane: tubes joined by balls, bands
## of two tones, a glowing belly scale on the outer side of each piece and, on
## the back, diamonds (pattern 1) or a stripe (pattern 2).
static func _curve(kit: MeshKit, pts: Array[Vector2], r0: float, r1: float, col: Color, dark: Color, pattern: int) -> void:
	var n: int = pts.size() - 1
	for i: int in n:
		var t0: float = float(i) / float(n)
		var t1: float = float(i + 1) / float(n)
		var ra: float = lerpf(r0, r1, t0)
		var rb: float = lerpf(r0, r1, t1)
		var a: Vector3 = Vector3(pts[i].x, pts[i].y, 0.0)
		var b: Vector3 = Vector3(pts[i + 1].x, pts[i + 1].y, 0.0)
		var c: Color = dark if i % 2 == 1 else col
		U.tube(kit, a, b, ra, rb, c, 6, false)
		U.ball(kit, b, rb, c, 6, 3)
		var tan: Vector3 = (b - a).normalized()
		var left: Vector3 = Vector3(-tan.y, tan.x, 0.0)
		var mid: Vector3 = (a + b) * 0.5
		var rm: float = (ra + rb) * 0.5
		var basis: Basis = Basis(Vector3.BACK, atan2(tan.y, tan.x))
		var len: float = a.distance_to(b)
		kit.box(Transform3D(basis, mid - left * rm * 0.97), Vector3(len * 0.42, 0.05, rm * 0.5), U.glow(U.SUN) if i % 2 == 0 else U.glow(U.MINT), 0.0)
		if pattern == 1:
			kit.box(Transform3D(basis * Basis(Vector3.UP, PI * 0.25), mid + left * rm * 0.97), Vector3(rm * 0.55, 0.05, rm * 0.55), dark if i % 2 == 0 else col, 0.0)
		elif pattern == 2:
			kit.box(Transform3D(basis, mid + left * rm * 0.98), Vector3(len * 0.45, 0.05, rm * 0.25), dark if i % 2 == 0 else col, 0.0)
