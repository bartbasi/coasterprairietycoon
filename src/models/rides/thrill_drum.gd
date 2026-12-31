# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Spin drum: a giant open drum. The whole body turns, wrapped in loud stripes
## with gold lacing, glowing bands and a ring of pennants on the rim. The top
## is open so you see the 24 riders pinned to the inside wall, and the floor
## drops away under them. Two crossed drumsticks stand over the gate. 3 by 3 tiles. Palette: orange, royal blue, sky
## blue, with white and gold.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


static func kit_lug(k: MeshKit, p: Vector3, col: Color) -> void:
	U.bulb(k, p, 0.16, col)


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var orange: Color = U.gloss(U.ORANGE)
	var royal: Color = U.gloss(U.ROYAL)
	var sky: Color = U.gloss(U.SKY)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.WARM)
	var cols: Array[Color] = [bulb_a, bulb_b]
	var pal: Dictionary = {"a": royal, "b": sky, "c": orange, "bulb": bulb_a, "gold": bulb_b}
	var deck: float = U.round_base(kit, 5.7, pal, 2, 28, 0.9, 0, false, 0.0, false, false)
	# Lamp posts instead of bunting poles.
	for k: int in 4:
		var a: float = PI * 0.25 + PI * 0.5 * float(k)
		U.lamp(kit, Vector3(cos(a), 0.0, sin(a)) * 5.25 + Vector3(0.0, deck, 0.0), 2.6, white, bulb_a)
	# A gate at the front.
	var gz: float = 5.0
	for sx: float in [-1.4, 1.4]:
		U.tube(kit, Vector3(sx, deck, gz), Vector3(sx, deck + 2.6, gz), 0.12, 0.12, white, 8, true)
		U.ball(kit, Vector3(sx, deck + 2.7, gz), 0.2, gold, 8, 6)
	kit.block(Vector3(-1.5, deck + 2.5, gz - 0.12), Vector3(1.5, deck + 3.0, gz + 0.12), royal, 0.05, 1)
	U.star(kit, Vector3(0.0, deck + 2.75, gz + 0.16), 0.25, 0.11, 0.06, U.glow(U.SUN), 0.0)
	U.sign_board(kit, Vector3(-3.6, deck, 4.0), 0.55, 2.6, 0.7, U.matte(U.NAVY), gold, bulb_a, steel)
	U.star(kit, Vector3(-3.6 + sin(0.55) * 0.1, deck + 1.07, 4.0 + cos(0.55) * 0.1), 0.36, 0.16, 0.08, U.glow(U.SUN), 0.55)
	# Two big crossed drumsticks over the front gate.
	for sg: float in [-1.0, 1.0]:
		var sa: Vector3 = Vector3(-sg * 1.9, deck + 3.1, gz)
		var sb: Vector3 = Vector3(sg * 1.9, deck + 6.6, gz + 0.1 * sg)
		U.tube(kit, sa, sb, 0.12, 0.2, U.gloss(U.SUN), 8, true)
		U.ball(kit, sb + (sb - sa).normalized() * 0.15, 0.4, orange if sg > 0.0 else U.gloss(U.RED), 10, 7)
	# A rear gate with a lit star, a sign and two more lamps, so the back is not bare.
	for sx: float in [-1.4, 1.4]:
		U.tube(kit, Vector3(sx, deck, -gz), Vector3(sx, deck + 2.6, -gz), 0.12, 0.12, white, 8, true)
		U.ball(kit, Vector3(sx, deck + 2.7, -gz), 0.2, gold, 8, 6)
	kit.block(Vector3(-1.5, deck + 2.5, -gz - 0.12), Vector3(1.5, deck + 3.0, -gz + 0.12), orange, 0.05, 1)
	U.star(kit, Vector3(0.0, deck + 2.75, -gz - 0.16), 0.25, 0.11, 0.06, U.glow(U.SUN), PI)
	U.sign_board(kit, Vector3(3.6, deck, -4.0), PI + 0.55, 2.6, 0.7, U.matte(U.NAVY), gold, bulb_a, steel)
	# The turning body: an open drum. Loud vertical stripes outside, a pale
	# padded wall inside where the riders are pinned, lacing between two hoops,
	# two glowing bands and a ring of pennants on the rim.
	var top: MeshKit = MeshKit.new()
	var h: float = 5.0
	var rb: float = 4.9
	var outside: PackedColorArray = PackedColorArray([royal, white, orange, white])
	top.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(rb, 0.0), Vector2(rb, h)]), 32, royal, false, 0.0, outside)
	var inside: PackedColorArray = PackedColorArray([U.tone(sky, 0.35), U.tone(orange, 0.45)])
	top.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.1, h), Vector2(4.1, 0.0)]), 32, sky, false, 0.0, inside)
	top.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.1, h), Vector2(rb, h)]), 32, white, false)
	top.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.4, 0.0), Vector2(rb, 0.0)]), 32, sky, false)
	for yy: float in [0.2, h]:
		U.torus(top, Transform3D(Basis.IDENTITY, Vector3(0.0, yy, 0.0)), rb + 0.05, 0.22, white, 32, 6)
	U.torus(top, Transform3D(Basis.IDENTITY, Vector3(0.0, h - 0.02, 0.0)), 4.25, 0.1, gold, 32, 5)
	# Two glowing bands round the drum.
	U.torus(top, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 0.0)), rb + 0.1, 0.14, bulb_a, 32, 5)
	U.torus(top, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.7, 0.0)), rb + 0.1, 0.14, U.glow(U.PINK), 32, 5)
	# Zigzag lacing and lugs.
	var lugs: int = 24
	for k2: int in lugs:
		var a2: float = TAU * float(k2) / float(lugs)
		var a3: float = TAU * float(k2 + 1) / float(lugs)
		var p0: Vector3 = Vector3(cos(a2), 0.0, sin(a2)) * (rb + 0.12)
		var p1: Vector3 = Vector3(cos(a3), 0.0, sin(a3)) * (rb + 0.12)
		var lo: Vector3 = Vector3(0.0, 1.6, 0.0)
		var hi: Vector3 = Vector3(0.0, 3.4, 0.0)
		U.tube(top, p0 + hi, p1 + lo, 0.07, 0.07, gold, 4, false)
		U.tube(top, p0 + lo, p1 + hi, 0.07, 0.07, gold, 4, false)
		kit_lug(top, p0 + hi, gold)
		kit_lug(top, p0 + lo, gold)
		# A bulb on the rim, and a pennant on a pole every other one.
		U.bulb(top, Vector3(cos(a2), 0.0, sin(a2)) * (rb - 0.05) + Vector3(0.0, h + 0.25, 0.0), 0.13, cols[k2 % 2])
		if k2 % 2 == 0:
			var q: Vector3 = Vector3(cos(a2), 0.0, sin(a2)) * (rb - 0.05)
			U.tube(top, q + Vector3(0.0, h, 0.0), q + Vector3(0.0, h + 1.5, 0.0), 0.04, 0.04, gold, 4, true)
			U.pennant(top, q + Vector3(0.0, h + 1.5, 0.0), Vector3(-sin(a2), 0.0, cos(a2)), 1.0, orange if (k2 / 2) % 2 == 0 else U.gloss(U.PINK))
	var part: int = ContentUtil.add_part(result, top, Transform3D(Basis.IDENTITY, Vector3(0.0, deck, 0.0)), -1, "spin", Vector3.UP, 1.5, 0.0, 0.0)
	for i: int in 24:
		var a4: float = TAU * float(i) / 24.0
		var out: Vector3 = Vector3(cos(a4), 0.0, sin(a4))
		ContentUtil.add_seat(result, part, Transform3D(ContentUtil.yaw_forward(-out), out * 3.9 + Vector3(0.0, 2.4, 0.0)))
	# The floor: a disc that sinks away under the pinned riders, into the deck.
	var floor_k: MeshKit = MeshKit.new()
	floor_k.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.1, -0.3), Vector2(4.1, 0.0), Vector2(0.0, 0.0)]), 24, sky, false, 0.0, PackedColorArray([sky, white]))
	U.torus(floor_k, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0)), 2.0, 0.08, orange, 24, 5)
	U.star(floor_k, Vector3(0.0, 0.06, 0.0), 1.4, 0.62, 0.08, orange, 0.0, 5, 0.0)
	ContentUtil.add_part(result, floor_k, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 2.1, 0.0)), -1, "lift", Vector3(0.0, -1.0, 0.0), 0.4, 1.9, 0.0)
	result.lights = [Vector3(0.0, deck + 7.5, 0.0)]
	return ContentUtil.finish(result, kit)
