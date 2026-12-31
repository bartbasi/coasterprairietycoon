# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Twisting arm: a windmill. The turning arm is the shaft with its sails, a
## round mill tower holds one end of the axle and a wooden post the other, and
## a seat pod rides at each end of the arm. The mill stands on a farm terrace
## with wheat, sacks and a cottage. 16 seats (two pods of 8), 5 by 3 tiles.
## Paint: Arm violet, Seats pink, Trim gold, Base pale pink plaster.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const E: GDScript = preload("res://src/models/rides/new_util_e.gd")

const HUB_Y: float = 8.3
const TOWER_Z: float = -4.5


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var violet: Color = U.gloss(U.VIOLET)
	var sun: Color = U.gloss(U.SUN)
	var pink: Color = U.gloss(U.PINK)
	var white: Color = U.gloss(U.WHITE)
	var plaster: Color = U.gloss("ffdbea")
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var wood: Color = U.matte(E.WOOD)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	var deck: float = _farm(kit)
	_tower(kit, deck, plaster, violet)
	# The front post: two leaning wooden legs meeting at a bearing block.
	for x: float in [-3.0, 3.0]:
		var foot: Vector3 = Vector3(x, deck, 3.6)
		var top: Vector3 = Vector3(0.0, HUB_Y, 3.6)
		U.tube(kit, foot, top, 0.5, 0.34, wood, 10, true)
		U.tube(kit, foot.lerp(top, 0.18), foot.lerp(top, 0.24), 0.52, 0.5, gold, 10, true)
		U.tube(kit, foot.lerp(top, 0.5), foot.lerp(top, 0.56), 0.43, 0.42, gold, 10, true)
		for k: int in 8:
			U.bulb(kit, foot.lerp(top, 0.1 + 0.8 * float(k) / 7.0) + Vector3(0.0, 0.0, 0.45), 0.12, cols[k % 2])
		U.ball(kit, foot + Vector3(0.0, 0.1, 0.0), 0.7, U.matte(E.STONE), 8, 4, Vector3(1.0, 0.5, 1.0))
	kit.block(Vector3(-0.8, HUB_Y - 0.7, 3.1), Vector3(0.8, HUB_Y + 0.6, 4.1), plaster, 0.12, 1)
	U.dome(kit, Vector3(0.0, HUB_Y + 0.6, 3.6), 0.7, gold, 12, 5)
	U.flag_pole(kit, Vector3(0.0, HUB_Y + 1.2, 3.6), 1.8, steel, pink, sun, Vector3.RIGHT, 1.4)
	U.tube(kit, Vector3(0.0, HUB_Y, TOWER_Z + 1.5), Vector3(0.0, HUB_Y, 3.9), 0.34, 0.34, steel, 12, true)
	# The arm: stripes, hub discs, sails.
	var arm: MeshKit = MeshKit.new()
	var reach: float = 5.0
	var seg: int = 6
	for i: int in seg * 2:
		var x0: float = -reach + 2.0 * reach * float(i) / float(seg * 2)
		var x1: float = x0 + 2.0 * reach / float(seg * 2)
		U.tube(arm, Vector3(x0, 0.0, 0.0), Vector3(x1, 0.0, 0.0), 0.55, 0.55, violet if i % 2 == 0 else sun, 14, false)
	for zz: float in [-1.0, 1.0]:
		var face: Basis = Basis(Vector3.RIGHT, PI * 0.5 * zz)
		U.sectors(arm, 0.0, 0.0, 1.5, pink, violet, 12, 0.0, Transform3D(face, Vector3(0.0, 0.0, zz * 0.9)))
		U.torus(arm, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, zz * 0.9)), 1.5, 0.12, gold, 20, 6)
		U.ball(arm, Vector3(0.0, 0.0, zz * 1.05), 0.3, gold, 10, 7)
	U.tube(arm, Vector3(0.0, 0.0, -0.9), Vector3(0.0, 0.0, 0.9), 1.4, 1.4, white, 16, false)
	for sx0: float in [-reach, reach]:
		U.tube(arm, Vector3(sx0 - signf(sx0) * 0.9, 0.0, 0.0), Vector3(sx0, 0.0, 0.0), 0.5, 0.5, steel, 10, true)
	# Sails: a lattice frame each side of the hub, with glowing slats.
	for sgn: float in [-1.0, 1.0]:
		var x_in: float = sgn * 1.9
		var x_out: float = sgn * 3.9
		for yy: float in [-1.05, 1.05]:
			U.tube(arm, Vector3(x_in, yy, 0.0), Vector3(x_out, yy, 0.0), 0.1, 0.1, gold, 6, true)
		for k2: int in 4:
			var xs: float = lerpf(x_in, x_out, float(k2) / 3.0)
			U.tube(arm, Vector3(xs, -1.05, 0.0), Vector3(xs, 1.05, 0.0), 0.08, 0.08, gold, 5, true)
		for k3: int in 3:
			var xc: float = lerpf(x_in, x_out, (float(k3) + 0.5) / 3.0)
			arm.box(Transform3D(Basis.IDENTITY, Vector3(xc, 0.0, 0.0)), Vector3(0.28, 0.9, 0.06), U.glow(U.PINK) if k3 % 2 == 0 else U.glow(U.SUN), 0.0, 1)
	var arm_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3(0.0, 0.0, 1.0), 0.6, 0.0, 0.0)
	for sx: float in [-reach, reach]:
		var pod: MeshKit = MeshKit.new()
		var pod_basis: Basis = Basis(Vector3(0.0, 0.0, 1.0), -PI * 0.5)
		var lay: Transform3D = Transform3D(pod_basis, Vector3.ZERO)
		U.sectors(pod, 0.0, 0.0, 2.05, sun, pink, 16, 0.0, lay)
		pod.lathe(lay, PackedVector2Array([Vector2(0.0, -0.6), Vector2(1.0, -0.45), Vector2(1.8, -0.15), Vector2(2.05, 0.0)]), 16, violet, true)
		U.wall(pod, 0.0, 0.8, 2.05, violet, 16, lay)
		U.torus(pod, Transform3D(pod_basis, Vector3(0.8, 0.0, 0.0)), 2.05, 0.12, gold, 20, 5)
		pod.lathe(Transform3D(pod_basis, Vector3(0.0, 0.0, 0.0)), PackedVector2Array([Vector2(0.7, 0.0), Vector2(0.55, 0.45), Vector2(0.0, 0.7)]), 12, gold, true)
		# Sail-cloth fins round the pod rim, and a ring of lamps.
		for pk: int in 8:
			var a: float = TAU * float(pk) / 8.0
			var dir: Vector3 = Vector3(0.0, cos(a), sin(a))
			var side: Vector3 = Vector3(0.0, -dir.z, dir.y)
			var fin: PackedVector2Array = PackedVector2Array([Vector2(-0.4, 0.0), Vector2(0.4, 0.0), Vector2(0.0, 0.5)])
			U.plate(pod, fin, 0.1, Transform3D(Basis(side, dir, side.cross(dir)), dir * 2.05 + Vector3(0.8, 0.0, 0.0)), white if pk % 2 == 0 else pink)
		for bk: int in 16:
			var ba: float = TAU * float(bk) / 16.0
			U.bulb(pod, Vector3(0.8, cos(ba) * 2.15, sin(ba) * 2.15), 0.1, cols[bk % 2])
		var seats: Array[Transform3D] = []
		for i2: int in 8:
			var a2: float = TAU * float(i2) / 8.0
			var dir2: Vector3 = Vector3(0.0, cos(a2), sin(a2))
			var b: Basis = Basis.looking_at(-dir2, Vector3.RIGHT)
			var at: Vector3 = dir2 * 1.5 + Vector3(0.2, 0.0, 0.0)
			U.seat(pod, Transform3D(b, at), pink if i2 % 2 == 0 else white, steel, 0.5, true)
			seats.append(Transform3D(b, at))
		var pod_i: int = ContentUtil.add_part(result, pod, Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, 0.0)), arm_i, "spin", Vector3.RIGHT, 1.2, 0.0, 0.0)
		for s: Transform3D in seats:
			ContentUtil.add_seat(result, pod_i, s)
	# A weather vane on the roof turns while the ride waits.
	var vane: MeshKit = MeshKit.new()
	U.tube(vane, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), 0.08, 0.08, steel, 5, true)
	U.plate(vane, PackedVector2Array([Vector2(-0.9, 0.9), Vector2(0.9, 0.9), Vector2(0.5, 1.5), Vector2(-0.9, 1.5)]), 0.08, Transform3D.IDENTITY, gold)
	U.ball(vane, Vector3(0.0, 1.0, 0.0), 0.14, U.glow(U.SUN), 5, 3)
	ContentUtil.add_part(result, vane, Transform3D(Basis.IDENTITY, Vector3(0.0, 13.6, TOWER_Z)), -1, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	U.sign_board(kit, Vector3(-6.8, deck, 4.6), 0.3, 3.2, 0.8, U.matte(U.NAVY), gold, cols[0], steel)
	U.star(kit, Vector3(-6.8 + sin(0.3) * 0.12, deck + 1.47, 4.6 + cos(0.3) * 0.12), 0.38, 0.17, 0.08, U.glow(U.SUN), 0.3, 8)
	result.lights = [Vector3(0.0, HUB_Y + 1.0, 0.0), Vector3(0.0, 9.0, TOWER_Z + 1.8), Vector3(6.0, 2.0, 3.0)]
	E.idle_all(result)
	return ContentUtil.finish(result, kit)


## The farm terrace: stone edge, grass, wheat rows, a sack cart and a cottage.
## Returns the deck height.
static func _farm(kit: MeshKit) -> float:
	var stone: Color = U.matte(E.STONE)
	var stone_d: Color = U.matte(E.STONE_D)
	var grass: Color = U.matte(E.LEAF)
	var wheat: Color = U.matte(U.SUN)
	var gold: Color = U.metal(U.GOLD)
	var wood: Color = U.matte(E.WOOD)
	kit.block(Vector3(-10.0, 0.0, -6.1), Vector3(10.0, 0.5, 5.6), stone, 0.12, 1)
	kit.block(Vector3(-9.7, 0.5, -5.8), Vector3(9.7, 0.7, 5.3), grass, 0.08, 1)
	for i: int in 6:
		var x0: float = -9.4 + 3.2 * float(i)
		kit.block(Vector3(x0, 0.7, 1.0), Vector3(x0 + 0.2, 0.8, 5.4), stone_d, 0.0)
	# Wheat patches: golden stalks in rows on the left and right sides.
	for side: float in [-1.0, 1.0]:
		for row: int in 5:
			var x: float = side * (6.4 + 0.7 * float(row))
			for k: int in 6:
				var z: float = -4.8 + 1.1 * float(k) + 0.3 * float(row % 2)
				if side > 0.0 and z > 2.6 and row < 2:
					continue
				U.ball(kit, Vector3(x, 1.0, z), 0.34, wheat if (row + k) % 3 else U.matte(U.GOLD), 5, 3, Vector3(0.7, 1.4, 0.7))
	# Cart with sacks.
	kit.block(Vector3(-8.6, 0.9, 0.2), Vector3(-6.6, 1.1, 2.2), wood, 0.05, 1)
	for k2: int in 4:
		U.ball(kit, Vector3(-8.0 + 0.8 * float(k2 % 2), 1.5, 0.8 + 0.9 * float(k2 / 2)), 0.5, U.matte(U.WARM), 6, 4, Vector3(1.0, 1.1, 0.8))
	for wz: float in [0.2, 2.2]:
		U.tube(kit, Vector3(-8.8, 1.0, wz), Vector3(-6.4, 1.0, wz), 0.5, 0.5, wood, 10, true)
	# Cottage at the back right, with a lit window and a chimney.
	kit.block(Vector3(5.0, 0.7, -5.4), Vector3(8.8, 3.0, -2.4), U.gloss("ffdbea"), 0.1, 1)
	for k3: int in 5:
		var f: float = float(k3) / 4.0
		kit.block(Vector3(4.7, 3.0 + f * 0.9, -5.6), Vector3(9.1, 3.3 + f * 0.9, -2.2 - f * 1.4 - 0.0 + 0.0), U.matte(U.CORAL), 0.0)
	kit.block(Vector3(7.8, 3.6, -5.0), Vector3(8.4, 5.2, -4.4), stone_d, 0.03, 1)
	kit.block(Vector3(5.5, 1.3, -2.38), Vector3(6.6, 2.4, -2.3), U.glow(U.SUN), 0.0, 1)
	kit.block(Vector3(7.2, 0.7, -2.38), Vector3(8.0, 2.2, -2.3), wood, 0.0, 1)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, 0.0)), 0.1, 0.05, gold, 6, 3)
	U.stairs(kit, Vector3(0.0, 0.0, 5.9), 0.0, 3.4, 2, 0.25, 0.6, stone, gold)
	return 0.7


## The mill tower: a round plaster body with a gallery, a thatched cone roof,
## glowing windows and a door.
static func _tower(kit: MeshKit, deck: float, plaster: Color, violet: Color) -> void:
	var gold: Color = U.metal(U.GOLD)
	var roof: Color = U.matte(E.WOOD_L)
	var cz: float = TOWER_Z
	var base: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, deck, cz))
	kit.lathe(base, PackedVector2Array([Vector2(1.65, 0.0), Vector2(1.6, 1.0), Vector2(1.5, 9.6)]), 16, plaster, true)
	kit.lathe(base, PackedVector2Array([Vector2(1.7, 0.0), Vector2(1.7, 0.5), Vector2(1.6, 0.5)]), 16, U.matte(E.STONE), false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 9.6, cz)), 1.5, 0.2, violet, 16, 5)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 4.0, cz)), 1.58, 0.12, gold, 16, 4)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, deck + 9.6, cz)), PackedVector2Array([Vector2(1.55, 0.0), Vector2(1.5, 0.3), Vector2(0.2, 2.5), Vector2(0.0, 2.9)]), 16, roof, true)
	U.ball(kit, Vector3(0.0, deck + 12.6, cz), 0.3, gold, 6, 4)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		U.bulb(kit, Vector3(cos(a) * 1.68, deck + 9.4, cz + sin(a) * 1.68), 0.12, U.glow(U.SUN) if k % 2 == 0 else U.glow(U.PINK))
	for wy: float in [3.0, 5.6, 8.0]:
		var r: float = 1.6 - wy * 0.01
		for ang: float in [PI * 0.3, PI * 0.7]:
			var p: Vector3 = Vector3(cos(ang) * r, deck + wy, cz + sin(ang) * r)
			kit.box(Transform3D(Basis(Vector3.UP, -ang + PI * 0.5), p), Vector3(0.28, 0.4, 0.12), U.glow(U.SUN), 0.0, 1)
	kit.box(Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.0, deck + 0.9, cz + 1.62)), Vector3(0.45, 0.9, 0.12), U.matte(E.WOOD), 0.0, 1)
