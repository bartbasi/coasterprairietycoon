# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Twin Hammers, 5 by 3 tiles, 20 m. Two forge hammers swing against each
## other over an anvil, each going right over the top in full circles. A red
## hammer on the back pylon and a blue one on the front pylon swing in planes
## 3.6 m apart, so their heads pass with a hand's width between. Each head is
## a gondola under a big hammer cap with four seats on each side, a gear on
## the handle and a hot iron counterweight. Anvil with sparks, forge hut.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_f.gd")

const H: float = 12.0
const L: float = 7.5
const PX: float = 4.0
const PZ: float = 1.8


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var red: Color = U.gloss(U.RED)
	var coral: Color = U.gloss(U.CORAL)
	var royal: Color = U.gloss(U.ROYAL)
	var sky: Color = U.gloss(U.SKY)
	var navy: Color = U.gloss(U.NAVY)
	var orange: Color = U.gloss(U.ORANGE)
	var sun: Color = U.gloss(U.SUN)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var iron: Color = U.metal(U.NAVY)
	var steel: Color = U.metal(U.WARM)
	var hot: Color = U.glow(U.ORANGE)
	var spark: Color = U.glow(U.SUN)
	var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	var deck: float = _yard(kit, gold, steel, navy, orange, bulbs)
	_pylon(kit, deck, -1.0, red, coral, white, gold, steel, bulbs)
	_pylon(kit, deck, 1.0, royal, sky, white, gold, steel, bulbs)
	_anvil(kit, deck, iron, steel, hot, spark, gold)
	var sparks: Array[Vector3] = []
	for k: int in 3:
		var a: float = float(k) * 2.1
		sparks.append(Vector3(cos(a) * 0.55, deck + 2.55, sin(a) * 0.45))
	# The hammers: part 0 and 1, loops about the Z axis.
	var seats_all: Array[Array] = []
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var arm: MeshKit = MeshKit.new()
		var team: Color = U.gloss(U.RED) if i == 0 else U.gloss(U.SUN)
		var hiron: Color = steel
		var team_b: Color = sun if i == 0 else royal
		var seats: Array[Transform3D] = _hammer(arm, s, team, team_b, white, hiron, steel, gold, hot, sun, bulbs)
		N.paint(arm, [team, team_b, gold, navy] as Array[Color])
		var part: int = ContentUtil.add_part(result, arm, Transform3D(Basis.IDENTITY, Vector3(s * PX, H, s * PZ)), -1, "loop", Vector3(0.0, 0.0, 1.0), 0.2, 3.0 * -s, 0.0)
		for xf: Transform3D in seats:
			ContentUtil.add_seat(result, part, xf)
		seats_all.append(seats)
	for k2: int in 3:
		var sp: MeshKit = MeshKit.new()
		N.flame(sp, Vector3.ZERO, 0.3, 0.12, spark, U.glow(U.WARM))
		ContentUtil.add_part(result, sp, Transform3D(Basis.IDENTITY, sparks[k2]), -1, "bob", Vector3.UP, 1.6 + 0.3 * float(k2), 0.2, 0.31 * float(k2))
	result.lights = [Vector3(0.0, deck + 2.3, 0.0), Vector3(-PX, H + 1.6, -4.8), Vector3(PX, H + 1.6, 4.8)]
	N.paint(kit, [red, royal, gold, navy] as Array[Color])
	return ContentUtil.finish(result, kit)


# One pylon: a stepped base in the hammer's color and two thick legs that meet
# at a big gold hub. side -1 is the back one (red, at -Z), 1 the front (blue).
static func _pylon(kit: MeshKit, deck: float, side: float, main: Color, second: Color, white: Color, gold: Color, steel: Color, bulbs: Array[Color]) -> void:
	var x0: float = side * PX
	var z: float = side * 4.4
	var hub: Vector3 = Vector3(x0, H, side * 4.2)
	for k: int in 3:
		var w: float = 3.1 - 0.35 * float(k)
		kit.block(Vector3(x0 - w, deck + 0.8 * float(k), z - 1.5 + 0.2 * float(k)), Vector3(x0 + w, deck + 0.8 * float(k + 1), z + 1.5 - 0.2 * float(k)), main if k % 2 == 0 else second, 0.1, 1)
	var top: float = deck + 2.4
	for sx: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(x0 + sx * 2.1, top, z)
		U.tube(kit, foot, hub, 0.55, 0.4, main, 10, true)
		U.tube(kit, foot.lerp(hub, 0.5) + Vector3(0.0, 0.0, side * 0.1), foot.lerp(hub, 0.5) + Vector3(-sx * 0.001, 0.0, side * 0.1), 0.62, 0.62, second, 10, true)
	U.tube(kit, Vector3(x0 - 1.5, deck + 6.0, z - side * 0.1), Vector3(x0 + 1.5, deck + 6.0, z - side * 0.1), 0.22, 0.22, steel, 8, true)
	U.tube(kit, Vector3(x0, H, side * 3.6), Vector3(x0, H, side * 3.9), 1.0, 1.0, gold, 14, true)
	U.dome(kit, Vector3(x0, H, side * 3.9), 0.8, second, 12, 5)
	U.bulb_row(kit, Vector3(x0 - 2.7, deck + 2.5, z - side * 1.55), Vector3(x0 + 2.7, deck + 2.5, z - side * 1.55), 9, 0.12, bulbs)


# A hammer in its own frame: the pivot is the origin, rest is hanging down.
static func _hammer(kit: MeshKit, side: float, team: Color, team_b: Color, white: Color, iron: Color, steel: Color, gold: Color, hot: Color, sun: Color, bulbs: Array[Color]) -> Array[Transform3D]:
	var wood: Color = U.tone(U.gloss(U.WARM), 0.1)
	var floor_y: float = -L - 0.9
	var cap_y: float = floor_y + 2.6
	var hy0: float = cap_y - 0.6
	var hy1: float = cap_y + 2.1
	var face: Color = U.gloss(U.CORAL)
	# The handle: a long thick wooden shaft with straps and a heavy back end.
	U.tube(kit, Vector3(0.0, 2.8, 0.0), Vector3(0.0, hy1 + 0.5, 0.0), 0.5, 0.5, wood, 12, true)
	U.tube(kit, Vector3(0.0, 1.1, 0.0), Vector3(0.0, 1.5, 0.0), 0.62, 0.62, iron, 10, true)
	U.ball(kit, Vector3(0.0, 3.0, 0.0), 0.95, iron, 12, 7)
	U.ball(kit, Vector3(0.0, 3.0, 0.0), 0.6, face, 8, 5)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 3.0, 0.0)), 0.98, 0.07, gold, 14, 4)
	# The axle and the gear.
	U.tube(kit, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, side * 3.3), 0.4, 0.4, steel, 12, true)
	U.tube(kit, Vector3(0.0, 0.0, side * 0.3), Vector3(0.0, 0.0, side * 0.55), 0.75, 0.75, gold, 14, true)
	U.plate(kit, N.gear_outline(14, 1.6, 1.28), 0.28, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, side * 0.9)), iron)
	U.plate(kit, N.gear_outline(14, 1.05, 0.85), 0.34, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, side * 0.9)), team_b)
	U.ball(kit, Vector3(0.0, 0.0, side * 1.1), 0.3, gold, 8, 5)
	# The head: a big block in the hammer's colors, a coral striking face at
	# each end in a frame, gold bands, and a floor under it with two rows of
	# four seats, back to back.
	kit.block(Vector3(-3.6, floor_y, -1.55), Vector3(3.6, floor_y + 0.32, 1.55), team_b, 0.1, 1)
	kit.block(Vector3(-3.5, floor_y + 0.32, -1.45), Vector3(3.5, floor_y + 0.38, 1.45), U.tone(team_b, 0.35), 0.0)
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			U.tube(kit, Vector3(sx * 3.4, floor_y + 0.3, sz * 1.3), Vector3(sx * 3.4, hy0, sz * 1.3), 0.14, 0.14, steel, 6, true)
	# Sledgehammer outline: a thick steel block in the middle with the handle
	# end and its wedge on top, a roof over the seats and a wide eight sided
	# striking face at each end, polished steel with a gold ring and a hot face.
	var polish: Color = U.tone(iron, 0.3)
	var ymid: float = (hy0 + hy1) * 0.5
	kit.block(Vector3(-1.5, hy0 - 0.05, -1.7), Vector3(1.5, hy1 + 0.05, 1.7), iron, 0.2, 2)
	for sx3: float in [-1.0, 1.0]:
		kit.block(Vector3(sx3 * 1.5 - 0.15, hy0 - 0.1, -1.76), Vector3(sx3 * 1.5 + 0.15, hy1 + 0.1, 1.76), gold, 0.05, 1)
	kit.block(Vector3(-3.3, hy1 - 0.45, -1.65), Vector3(3.3, hy1, 1.65), team, 0.12, 1)
	for sz4: float in [-1.0, 1.0]:
		for sx4: float in [-1.0, 1.0]:
			U.tube(kit, Vector3(sx4 * 2.95, hy0 - 0.1, sz4 * 1.5), Vector3(sx4 * 2.95, hy1 - 0.4, sz4 * 1.5), 0.13, 0.13, steel, 6, true)
	kit.block(Vector3(-3.1, hy1 - 0.5, -1.4), Vector3(3.1, hy1 - 0.45, 1.4), U.glow(U.SUN), 0.0)
	for sx2: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx2 * 3.1, ymid, 0.0), Vector3(sx2 * 4.2, ymid, 0.0), 1.32, 1.32, 8, polish, true, true)
		kit.cylinder(Vector3(sx2 * 4.2, ymid, 0.0), Vector3(sx2 * 4.5, ymid, 0.0), 1.1, 1.1, 8, U.glow(U.ORANGE), true, true)
		U.torus(kit, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5), Vector3(sx2 * 4.2, ymid, 0.0)), 1.3, 0.1, gold, 8, 4)
		U.torus(kit, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5), Vector3(sx2 * 3.3, ymid, 0.0)), 1.34, 0.08, gold, 8, 4)
	kit.block(Vector3(-0.7, hy1 + 0.05, -0.7), Vector3(0.7, hy1 + 0.3, 0.7), gold, 0.05, 1)
	kit.block(Vector3(-0.12, hy1 + 0.3, -0.6), Vector3(0.12, hy1 + 0.75, 0.6), U.glow(U.SUN), 0.02, 1)
	var out: Array[Transform3D] = []
	var anchor_y: float = floor_y + 0.38 + 0.62
	for k: int in 8:
		var x: float = (float(k) - 3.5) * 0.82
		var xf: Transform3D = N.seat_at(Vector3(x, anchor_y, side * 0.95), Vector3(0.0, 0.0, side))
		N.stool(kit, xf, sun if k % 2 == 0 else U.gloss(U.CORAL), steel, steel, 0.62)
		out.append(xf)
	kit.block(Vector3(-3.0, floor_y + 0.38, -0.12), Vector3(3.0, anchor_y + 0.9, 0.12), team_b, 0.04, 1)
	return out




static func _anvil(kit: MeshKit, deck: float, iron: Color, steel: Color, hot: Color, spark: Color, gold: Color) -> void:
	kit.block(Vector3(-1.4, deck, -1.1), Vector3(1.4, deck + 0.7, 1.1), U.gloss(U.NAVY), 0.1, 1)
	kit.block(Vector3(-0.9, deck + 0.7, -0.7), Vector3(0.9, deck + 1.4, 0.7), iron, 0.1, 1)
	kit.block(Vector3(-1.9, deck + 1.4, -1.0), Vector3(1.9, deck + 2.0, 1.0), iron, 0.1, 1)
	kit.cylinder(Vector3(1.9, deck + 1.7, 0.0), Vector3(3.2, deck + 1.7, 0.0), 0.6, 0.06, 8, iron, false, true)
	kit.block(Vector3(-1.5, deck + 2.0, -0.45), Vector3(1.0, deck + 2.15, 0.45), hot, 0.0)


# The forge yard: one dark slab with a bright glowing ring round the anvil, a
# low curb with lamps, and the entrance sign.
static func _yard(kit: MeshKit, gold: Color, steel: Color, navy: Color, orange: Color, bulbs: Array[Color]) -> float:
	var hx: float = 9.6
	var hz: float = 5.9
	var stone: Color = U.tone(U.matte(U.WARM), -0.05)
	kit.block(Vector3(-hx, 0.0, -hz), Vector3(hx, 0.38, hz), U.tone(U.matte(U.WARM), -0.3), 0.12, 1)
	kit.block(Vector3(-hx + 0.5, 0.38, -hz + 0.5), Vector3(hx - 0.5, 0.42, hz - 0.5), stone, 0.0)
	U.annulus(kit, 0.43, 2.9, 3.6, U.glow(U.ORANGE), 24)
	U.annulus(kit, 0.43, 3.6, 3.9, U.glow(U.SUN), 24)
	U.annulus(kit, 0.43, 0.0, 2.8, U.tone(U.matte(U.WARM), 0.1), 24)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0 + 0.2
		U.bulb(kit, Vector3(cos(a) * 4.4, 0.6, sin(a) * 4.4), 0.14, bulbs[k % 2])
	U.bulb_row(kit, Vector3(-hx + 0.2, 0.2, hz + 0.02), Vector3(hx - 0.2, 0.2, hz + 0.02), 18, 0.1, bulbs)
	U.sign_board(kit, Vector3(-1.2, 0.42, 4.7), 0.0, 3.2, 0.8, U.matte(U.NAVY), gold, U.glow(U.SUN), steel)
	return 0.42
