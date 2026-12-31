# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Sky Hook: a 48 m red and white lattice crane. Six riders in a yellow
## harness hang on a cable from the tip of the jib and swing out over the
## park. Gulls and two small clouds circle the shaft so the height can be
## read. 4 by 4 tiles. Palette: red, white, sun yellow, navy, sky, orange.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const G: GDScript = preload("res://src/models/rides/new_util_g.gd")

const MAST_X: float = -5.4
const PIVOT_X: float = 5.2
const JIB_Y: float = 41.6
const CABLE: float = 33.0
const HOIST: float = 21.0


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var sun: Color = U.gloss(U.SUN)
	var sky: Color = U.gloss(U.SKY)
	var orange: Color = U.gloss(U.ORANGE)
	var steel: Color = U.metal(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.SKY)
	var pal: Dictionary = {"a": navy, "b": sky, "c": sun, "bulb": bulb_a, "gold": bulb_b}
	var deck: float = _yard(kit, pal)
	# The mast: red and white panels, 40 m, with a ladder cage up the front.
	kit.block(Vector3(MAST_X - 2.4, deck, -2.4), Vector3(MAST_X + 2.4, deck + 0.9, 2.4), white, 0.12, 1)
	G.lattice(kit, Vector3(MAST_X, deck + 0.9, 0.0), 40.0 - deck - 0.9, 1.5, 0.85, 8, red, white, steel, navy, 0.22)
	# A solid striped core inside the lattice, so the mast reads as one bold column from far.
	for cs: int in 10:
		var y0: float = deck + 0.9 + float(cs) * (39.1 - deck) / 10.0
		var y1: float = deck + 0.9 + float(cs + 1) * (39.1 - deck) / 10.0
		var r0: float = lerpf(1.3, 0.72, (y0 - deck) / 40.0)
		var r1: float = lerpf(1.3, 0.72, (y1 - deck) / 40.0)
		kit.cylinder(Vector3(MAST_X, y0, 0.0), Vector3(MAST_X, y1, 0.0), r0, r1, 8, red if cs % 2 == 0 else white, true, false)
	kit.paint_color(0, red)
	# Height lamps at the front corner, one for every ten meters.
	for k: int in 4:
		var y: float = 10.0 + 10.0 * float(k)
		var hh: float = lerpf(1.5, 0.85, (y - deck) / 40.0)
		U.ball(kit, Vector3(MAST_X + hh + 0.15, y, hh + 0.15), 0.3, U.glow(U.SUN) if k % 2 == 0 else U.glow(U.SKY), 8, 5)
		U.ball(kit, Vector3(MAST_X - hh - 0.15, y, hh + 0.15), 0.3, U.glow(U.SUN) if k % 2 == 0 else U.glow(U.SKY), 8, 5)
	# Ladder and its small landings every 10 m.
	U.tube(kit, Vector3(MAST_X + 0.5, deck + 1.0, 2.0), Vector3(MAST_X + 0.5, 39.0, 0.95), 0.06, 0.06, navy, 4, false)
	U.tube(kit, Vector3(MAST_X - 0.5, deck + 1.0, 2.0), Vector3(MAST_X - 0.5, 39.0, 0.95), 0.06, 0.06, navy, 4, false)
	for k2: int in 3:
		var py: float = 12.0 + 10.0 * float(k2)
		var ph: float = lerpf(1.5, 0.85, (py - deck) / 40.0)
		kit.block(Vector3(MAST_X - 1.0, py, ph - 0.1), Vector3(MAST_X + 1.0, py + 0.12, ph + 0.8), gold, 0.0)
		U.railing(kit, Vector3(MAST_X - 1.0, py + 0.12, ph + 0.8), Vector3(MAST_X + 1.0, py + 0.12, ph + 0.8), 0.7, white, red, 0.5)
	# Slewing ring, operator cab with a lit window, A frame, ties.
	var top: float = 40.0
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(MAST_X, top, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.9, 0.0), Vector2(1.9, 0.5), Vector2(1.3, 0.8), Vector2(0.0, 0.8)]), 12, navy, true)
	kit.block(Vector3(MAST_X - 3.0, top + 0.8, -1.0), Vector3(MAST_X - 0.9, top + 3.0, 1.0), sun, 0.15, 1)
	kit.block(Vector3(MAST_X - 3.05, top + 1.5, -0.7), Vector3(MAST_X - 0.85, top + 2.6, 0.7), U.glass(U.SKY), 0.0)
	kit.block(Vector3(MAST_X - 3.2, top + 3.0, -1.2), Vector3(MAST_X - 0.7, top + 3.25, 1.2), red, 0.05, 1)
	var apex: Vector3 = Vector3(MAST_X, 47.0, 0.0)
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			U.tube(kit, Vector3(MAST_X + sx * 1.1, top + 0.8, sz * 1.1), apex, 0.17, 0.12, white, 5, false)
	U.ball(kit, apex + Vector3(0.0, 0.2, 0.0), 0.32, gold, 8, 5)
	# The jib: a triangular truss, with a tie from the apex to its tip.
	var tip_x: float = 6.6
	var back_x: float = -9.2
	for sz2: float in [-0.65, 0.65]:
		U.tube(kit, Vector3(back_x, JIB_Y, sz2), Vector3(tip_x, JIB_Y, sz2), 0.14, 0.12, red, 5, true)
	U.tube(kit, Vector3(back_x, JIB_Y + 1.25, 0.0), Vector3(tip_x, JIB_Y + 1.25, 0.0), 0.16, 0.12, white, 5, true)
	var n_truss: int = 13
	for i: int in n_truss:
		var x0: float = lerpf(back_x, tip_x, float(i) / float(n_truss))
		var x1: float = lerpf(back_x, tip_x, float(i + 1) / float(n_truss))
		for sz3: float in [-0.65, 0.65]:
			var from_low: bool = i % 2 == 0
			U.tube(kit, Vector3(x0, JIB_Y if from_low else JIB_Y + 1.25, sz3 if from_low else 0.0), Vector3(x1, JIB_Y + 1.25 if from_low else JIB_Y, 0.0 if from_low else sz3), 0.05, 0.05, steel, 4, false)
		U.tube(kit, Vector3(x0, JIB_Y, -0.65), Vector3(x0, JIB_Y, 0.65), 0.05, 0.05, steel, 4, false)
	U.cable(kit, apex + Vector3(0.0, 0.1, 0.0), Vector3(tip_x, JIB_Y + 1.25, 0.0), 0.0, navy, 2, 0.06)
	U.cable(kit, apex + Vector3(0.0, 0.1, 0.0), Vector3(back_x, JIB_Y + 1.25, 0.0), 0.0, navy, 2, 0.06)
	# A solid beam inside the jib truss.
	kit.block(Vector3(back_x, JIB_Y + 0.2, -0.45), Vector3(tip_x, JIB_Y + 1.05, 0.45), red, 0.0, 1)
	kit.block(Vector3(back_x, JIB_Y + 0.9, -0.5), Vector3(tip_x, JIB_Y + 1.05, 0.5), white, 0.0, 1)
	# Counterweights in orange and white layers on the back of the jib.
	for k4: int in 4:
		var cx: float = back_x + 0.2 + float(k4) * 0.6
		kit.block(Vector3(cx, JIB_Y - 1.6, -1.0), Vector3(cx + 0.55, JIB_Y - 0.1, 1.0), orange if k4 % 2 == 0 else white, 0.05, 1)
	# The hook block under the jib tip: a sheave wheel on its side, a gold hub.
	kit.block(Vector3(PIVOT_X - 0.9, JIB_Y - 0.55, -0.8), Vector3(PIVOT_X + 0.9, JIB_Y, 0.8), navy, 0.1, 1)
	kit.cylinder(Vector3(PIVOT_X, JIB_Y - 1.0, -0.95), Vector3(PIVOT_X, JIB_Y - 1.0, 0.95), 0.7, 0.7, 12, red, true, true)
	kit.cylinder(Vector3(PIVOT_X, JIB_Y - 1.0, -1.05), Vector3(PIVOT_X, JIB_Y - 1.0, 1.05), 0.28, 0.28, 8, gold, true, true)
	# Warning lights on the three high points.
	for p: Vector3 in [Vector3(tip_x + 0.1, JIB_Y + 1.25, 0.0), Vector3(back_x - 0.1, JIB_Y + 1.25, 0.0)]:
		U.ball(kit, p + Vector3(0.0, 0.25, 0.0), 0.3, U.glow(U.RED), 8, 5)
	U.flag_pole(kit, Vector3(tip_x - 0.4, JIB_Y + 1.4, 0.0), 1.2, steel, orange, sun, Vector3.BACK, 1.3)
	# Winch house at the foot of the mast, its drum turning.
	kit.block(Vector3(MAST_X + 2.9, deck, -1.6), Vector3(MAST_X + 5.5, deck + 1.9, 1.6), sun, 0.12, 1)
	kit.block(Vector3(MAST_X + 2.8, deck + 1.9, -1.8), Vector3(MAST_X + 5.6, deck + 2.15, 1.8), red, 0.05, 1)
	kit.block(Vector3(MAST_X + 5.5, deck + 0.6, -0.9), Vector3(MAST_X + 5.62, deck + 1.5, 0.9), U.glass(U.SKY), 0.0)
	# The control booth, sign and fence.
	U.booth(kit, Vector3(5.0, deck, 5.6), 0.0, white, red, sun, U.glass(U.SKY), bulb_a)
	U.sign_board(kit, Vector3(-3.4, deck, 6.4), 0.0, 4.2, 0.9, navy, gold, bulb_a, steel)
	U.star(kit, Vector3(-3.4, deck + 1.55, 6.55), 0.42, 0.2, 0.08, U.glow(U.SUN), 0.0)
	U.railing(kit, Vector3(-7.2, deck, 7.2), Vector3(0.2, deck, 7.2), 0.9, white, red, 1.2)
	U.railing(kit, Vector3(-7.2, deck, 7.2), Vector3(-7.2, deck, 2.6), 0.9, white, red, 1.2)
	kit.paint_color(1, white)
	kit.paint_color(2, sun)
	kit.paint_color(3, navy)
	# Result lights: the cab and the two lamps on the mast.
	result.lights = [Vector3(MAST_X - 2.0, top + 2.0, 0.0), Vector3(MAST_X, 30.0, 1.5), Vector3(PIVOT_X, JIB_Y - 1.0, 0.0), Vector3(2.0, 1.6, 5.6)]
	# --- Parts -------------------------------------------------------------
	# The winch drum.
	var drum: MeshKit = MeshKit.new()
	drum.cylinder(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 1.0), 0.8, 0.8, 12, red, true, true)
	for k5: int in 3:
		var a: float = float(k5) * TAU / 3.0
		drum.box(Transform3D(Basis(Vector3.BACK, a), Vector3(0.0, 0.0, 0.0)), Vector3(0.78, 0.1, 1.02), white, 0.0)
	drum.cylinder(Vector3(0.0, 0.0, -1.2), Vector3(0.0, 0.0, 1.2), 0.2, 0.2, 6, gold, true, true)
	result.parts[ContentUtil.add_part(result, drum, Transform3D(Basis.IDENTITY, Vector3(MAST_X + 4.3, deck + 1.0, 1.75)), -1, "spin", Vector3.BACK, 1.6, 0.0, 0.0)]["idle"] = 0.5
	# The cable: a steel rope with a chain of lamps down its length.
	var arm: MeshKit = MeshKit.new()
	var cab: Color = U.metal(U.WARM)
	U.tube(arm, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -CABLE + 5.6, 0.0), 0.2, 0.2, cab, 6, true)
	for sz4: float in [-0.55, 0.55]:
		U.tube(arm, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -CABLE + 5.6, sz4), 0.07, 0.07, navy, 4, false)
	for k6: int in 18:
		var my: float = -1.6 - float(k6) * 1.5
		U.ball(arm, Vector3(0.0, my, 0.0), 0.34, U.glow(U.SUN) if k6 % 2 == 0 else U.glow(U.WHITE), 6, 4)
	U.ball(arm, Vector3.ZERO, 0.6, gold, 8, 5)
	var arm_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis.IDENTITY, Vector3(PIVOT_X, JIB_Y - 1.0, 0.0)), -1, "release", Vector3.RIGHT, 3.0, 0.5, 0.0)
	# The harness: a big yellow hook, a spreader beam and six riders hung below it.
	var har: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = []
	var yel: Color = U.gloss(U.SUN)
	U.torus(har, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 6.2, 0.0)), 0.8, 0.22, gold, 14, 6)
	har.block(Vector3(-0.9, 5.4, -0.5), Vector3(0.9, 6.0, 0.5), red, 0.08, 1)
	# The hook: shank down the left, a deep arc under, a tip coming up on the right.
	var prev: Vector3 = Vector3(-1.9, 4.2, 0.0)
	for hk: int in 11:
		var ang: float = PI + float(hk) * (PI * 1.28) / 10.0
		var q: Vector3 = Vector3(cos(ang) * 1.9, 2.4 + sin(ang) * 1.9 + 0.0, 0.0)
		U.tube(har, prev, q, 0.5, 0.5, yel, 6, true)
		if hk % 2 == 1:
			U.ball(har, q + Vector3(0.0, 0.0, 0.5), 0.2, U.glow(U.SUN), 5, 3)
			U.ball(har, q - Vector3(0.0, 0.0, 0.5), 0.2, U.glow(U.SUN), 5, 3)
		prev = q
	U.tube(har, Vector3(-1.9, 5.0, 0.0), Vector3(-1.9, 4.2, 0.0), 0.5, 0.5, yel, 6, true)
	U.tube(har, Vector3(-1.9, 5.0, 0.0), Vector3(0.0, 5.7, 0.0), 0.5, 0.5, yel, 6, true)
	U.ball(har, prev, 0.4, red, 7, 4)
	var ring_xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 3.0, 0.0))
	U.torus(har, ring_xf, 3.0, 0.08, U.glow(U.SUN), 20, 4)
	U.bulb_circle(har, ring_xf, 3.0, 20, 0.2, [bulb_a, bulb_b] as Array[Color])
	U.tube(har, Vector3(0.0, 0.5, 0.0), Vector3(0.0, -0.4, 0.0), 0.3, 0.3, steel, 6, true)
	U.tube(har, Vector3(-5.0, -0.5, 0.0), Vector3(5.0, -0.5, 0.0), 0.36, 0.36, yel, 8, true)
	U.tube(har, Vector3(0.0, -0.5, -2.4), Vector3(0.0, -0.5, 2.4), 0.26, 0.26, yel, 6, true)
	for ex: float in [-5.0, 5.0]:
		U.ball(har, Vector3(ex, -0.5, 0.0), 0.55, red, 8, 5)
	for k7: int in 6:
		var x: float = (float(k7) - 2.5) * 1.8
		var lean: Basis = Basis(Vector3.RIGHT, 1.0)
		var at: Vector3 = Vector3(x, -2.3, 0.45)
		U.tube(har, Vector3(x, -0.5, 0.0), Vector3(x, -1.6, 0.35), 0.07, 0.07, navy, 4, false)
		U.seat(har, Transform3D(lean, at), red if k7 % 2 == 0 else white, navy, 0.56, true)
		seats.append(Transform3D(lean, at))
	U.bulb_row(har, Vector3(-4.8, -0.1, 0.0), Vector3(4.8, -0.1, 0.0), 11, 0.22, [bulb_a, bulb_b] as Array[Color])
	har.paint_color(0, red)
	# The hoist: the harness is reeled up the cable to near the jib, then let go.
	var reel: MeshKit = MeshKit.new()
	reel.box(Transform3D.IDENTITY, Vector3(0.05, 0.05, 0.05), gold, 0.0)
	var reel_i: int = ContentUtil.add_part(result, reel, Transform3D(Basis.IDENTITY, Vector3(0.0, -CABLE, 0.0)), arm_i, "lift", Vector3.UP, 0.0, HOIST, 0.0)
	var har_i: int = ContentUtil.add_part(result, har, Transform3D.IDENTITY, reel_i, "spin", Vector3.UP, 0.35, 0.0, 0.0)
	for s: Transform3D in seats:
		ContentUtil.add_seat(result, har_i, s)
	# Gulls circle the shaft high up.
	var birds: MeshKit = MeshKit.new()
	G.gull(birds, Vector3(5.2, 0.0, 0.0), 0.0, 1.0, U.matte(U.WHITE), U.matte(U.NAVY))
	G.gull(birds, Vector3(-5.6, 2.2, 0.0), PI, 0.9, U.matte(U.WHITE), U.matte(U.NAVY))
	G.gull(birds, Vector3(0.0, 1.1, 6.0), -PI * 0.5, 0.8, U.matte(U.WARM), U.matte(U.NAVY))
	result.parts[ContentUtil.add_part(result, birds, Transform3D(Basis.IDENTITY, Vector3(MAST_X, 34.0, 0.0)), -1, "spin", Vector3.UP, 0.45, 0.0, 0.0)]["idle"] = 0.8
	# Two small clouds drift round the shaft lower down.
	var clouds: MeshKit = MeshKit.new()
	G.cloud(clouds, Vector3(3.9, 0.0, 0.0), 1.1, U.matte(U.WHITE))
	G.cloud(clouds, Vector3(-4.2, 1.5, 1.0), 0.9, U.matte(U.WARM))
	result.parts[ContentUtil.add_part(result, clouds, Transform3D(Basis.IDENTITY, Vector3(MAST_X, 22.0, 0.0)), -1, "spin", Vector3.UP, -0.12, 0.0, 0.0)]["idle"] = 0.8
	# A beacon turning on the apex.
	var bea: MeshKit = MeshKit.new()
	U.ball(bea, Vector3.ZERO, 0.28, U.glow(U.RED), 8, 5)
	bea.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), Vector3(0.7, 0.06, 0.06), U.glow(U.CORAL), 0.0)
	result.parts[ContentUtil.add_part(result, bea, Transform3D(Basis.IDENTITY, Vector3(MAST_X, 47.55, 0.0)), -1, "spin", Vector3.UP, 4.0, 0.0, 0.0)]["idle"] = 1.0
	return ContentUtil.finish(result, kit)


## A building yard: a concrete slab with a hazard border, two shipping
## containers, cable drums, gravel piles and cones.
static func _yard(kit: MeshKit, pal: Dictionary) -> float:
	var deck: float = 0.3
	var slab: Color = U.gloss("#E4DECF")
	var sun: Color = U.gloss(U.SUN)
	var navy: Color = U.gloss(U.NAVY)
	var red: Color = U.gloss(U.RED)
	var sky: Color = U.gloss(U.SKY)
	var white: Color = U.gloss(U.WHITE)
	var steel: Color = U.metal(U.WARM)
	var dark: Color = U.metal("#4B5A86")
	kit.block(Vector3(-7.9, 0.0, -7.9), Vector3(7.9, deck, 7.9), slab, 0.06, 1)
	for i: int in 16:
		var a: float = -7.6 + float(i) * 0.95
		var col: Color = sun if i % 2 == 0 else navy
		kit.block(Vector3(a, deck, 7.1), Vector3(a + 0.95, deck + 0.03, 7.6), col, 0.0)
		kit.block(Vector3(a, deck, -7.6), Vector3(a + 0.95, deck + 0.03, -7.1), col, 0.0)
		kit.block(Vector3(7.1, deck, a), Vector3(7.6, deck + 0.03, a + 0.95), col, 0.0)
		kit.block(Vector3(-7.6, deck, a), Vector3(-7.1, deck + 0.03, a + 0.95), col, 0.0)
	var bulbs: Array[Color] = [pal["bulb"], pal["gold"]]
	U.bulb_row(kit, Vector3(-7.8, 0.15, 7.92), Vector3(7.8, 0.15, 7.92), 14, 0.08, bulbs)
	U.bulb_row(kit, Vector3(-7.8, 0.15, -7.92), Vector3(7.8, 0.15, -7.92), 14, 0.08, bulbs)
	U.bulb_row(kit, Vector3(7.92, 0.15, -7.8), Vector3(7.92, 0.15, 7.8), 14, 0.08, bulbs)
	U.bulb_row(kit, Vector3(-7.92, 0.15, -7.8), Vector3(-7.92, 0.15, 7.8), 14, 0.08, bulbs)
	# Two shipping containers, one red and one sky blue, with ribs and doors.
	for c: Array in [[Vector3(3.2, deck, -5.4), 0.0, red], [Vector3(-1.2, deck, -5.6), 0.12, sky]]:
		var at: Vector3 = c[0]
		var b: Basis = Basis(Vector3.UP, float(c[1]))
		var col2: Color = c[2]
		kit.box(Transform3D(b, at + b * Vector3(0.0, 1.25, 0.0)), Vector3(2.9, 1.25, 1.15), col2, 0.05)
		for r: int in 12:
			var rx: float = -2.6 + float(r) * 0.47
			kit.box(Transform3D(b, at + b * Vector3(rx, 1.25, 1.17)), Vector3(0.05, 1.15, 0.03), U.tone(col2, -0.25), 0.0)
			kit.box(Transform3D(b, at + b * Vector3(rx, 1.25, -1.17)), Vector3(0.05, 1.15, 0.03), U.tone(col2, -0.25), 0.0)
		kit.box(Transform3D(b, at + b * Vector3(2.93, 1.25, 0.0)), Vector3(0.04, 1.1, 1.0), white, 0.0)
		kit.box(Transform3D(b, at + b * Vector3(2.96, 1.25, 0.0)), Vector3(0.03, 1.1, 0.03), navy, 0.0)
		kit.box(Transform3D(b, at + b * Vector3(0.0, 2.55, 0.0)), Vector3(2.9, 0.05, 1.0), U.tone(col2, 0.3), 0.0)
	# Cable drums on their sides.
	for d: Vector3 in [Vector3(6.0, 0.0, -2.2), Vector3(6.0, 0.0, -0.5)]:
		kit.cylinder(Vector3(d.x, deck + 1.0, d.z - 0.45), Vector3(d.x, deck + 1.0, d.z + 0.45), 1.0, 1.0, 12, dark, true, true)
		kit.cylinder(Vector3(d.x, deck + 1.0, d.z - 0.3), Vector3(d.x, deck + 1.0, d.z + 0.3), 0.7, 0.7, 10, sun, true, true)
		kit.cylinder(Vector3(d.x, deck + 1.0, d.z - 0.6), Vector3(d.x, deck + 1.0, d.z + 0.6), 0.2, 0.2, 6, steel, true, true)
	# Gravel piles and cones.
	G.rock(kit, Vector3(-1.5, deck, 5.0), 1.5, 0.3, 0.0, 0.9, 7, 2, U.matte("#B8A98C"), U.matte("#E1D3B0"), 31, 0.1)
	G.rock(kit, Vector3(1.2, deck, 4.4), 1.0, 0.2, 0.0, 0.6, 7, 2, U.matte("#C2B496"), U.matte("#E8DBB9"), 32, 0.08)
	for i2: int in 7:
		var cp: Vector3 = Vector3(-6.6 + float(i2) * 0.9, deck, 6.2)
		kit.lathe(Transform3D(Basis.IDENTITY, cp), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.3, 0.08), Vector2(0.18, 0.08), Vector2(0.04, 0.75), Vector2(0.0, 0.78)]), 8, U.gloss(U.ORANGE), true)
		kit.cylinder(cp + Vector3(0.0, 0.3, 0.0), cp + Vector3(0.0, 0.4, 0.0), 0.15, 0.13, 8, white, false, true)
	return deck
