# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Lantern wheel, 7 by 4 tiles. Lacquer red, gold and jade with warm white and
## pink. A great wheel with two rims, inner rails and ten paper lanterns that
## slide round the rails and stay upright as it turns. Two golden dragons
## rise from coils on the terrace and hold the hub in their jaws. A star
## medallion turns against the wheel. A raised loading pavilion, a gate,
## guardian lions and two lotus ponds with koi stand at the foot.
## Seat order: lantern by lantern, 4 seats each: two facing +Z, then two
## facing -Z, left to right.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const E: GDScript = preload("res://src/models/rides/new_util_e.gd")

const R_RIM: float = 13.6
const HUB_Y: float = 19.4
const RZ: float = 2.8
const N: int = 10
const SPEED: float = 0.12
const DECK_Y: float = 1.7


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var cols: Array[Color] = [U.glow(U.RED), U.metal(U.GOLD), U.gloss(U.MINT), U.gloss(U.WARM)]
	_terrace(kit, result)
	_pavilion(kit)
	_garden(kit)
	_dragon(kit, 1.0)
	_dragon(kit, -1.0)
	E.paint(kit, cols, 1)
	var wheel: MeshKit = MeshKit.new()
	_wheel(wheel)
	E.paint(wheel, cols, 1)
	var wheel_i: int = ContentUtil.add_part(result, wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3(0.0, 0.0, 1.0), SPEED, 0.0, 0.0)
	var star: MeshKit = MeshKit.new()
	_star(star)
	E.paint(star, cols, 1)
	ContentUtil.add_part(result, star, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3(0.0, 0.0, 1.0), -0.35, 0.0, 0.0)
	# Five paper colors, two lanterns of each, built once.
	var papers: Array[Color] = [U.glow(U.RED), U.glow(U.ORANGE), U.glow(U.PINK), U.glow(U.SUN), U.glow(U.MAGENTA)]
	var meshes: Array[ArrayMesh] = []
	var tris: Array[int] = []
	for c: int in 5:
		var lk: MeshKit = MeshKit.new()
		_lantern(lk, papers[c])
		E.paint(lk, cols, 1)
		meshes.append(lk.build())
		tris.append(lk.tri_count())
	for i: int in N:
		var a: float = TAU * (float(i) + 0.5) / float(N)
		var pivot: Vector3 = Vector3(cos(a) * R_RIM, sin(a) * R_RIM, 0.0)
		var part: int = _add_lantern(result, meshes[i % 5], tris[i % 5], Transform3D(Basis.IDENTITY, pivot), wheel_i)
		for k: int in 4:
			var x: float = -0.5 if k % 2 == 0 else 0.5
			var front: bool = k < 2
			var dir: Vector3 = Vector3(0.0, 0.0, 1.0 if front else -1.0)
			ContentUtil.add_seat(result, part, Transform3D(ContentUtil.yaw_forward(dir), Vector3(x, -2.78, 0.55 * dir.z)))
	# Two koi swim to and fro in the ponds.
	for s: int in 2:
		var koi: MeshKit = MeshKit.new()
		_koi(koi, s)
		var sx: float = -1.0 if s == 0 else 1.0
		ContentUtil.add_part(result, koi, Transform3D(Basis.IDENTITY, Vector3(sx * 8.0, 0.5, 5.2)), -1, "slide", Vector3(1.0, 0.0, 0.0), 0.12 + 0.03 * float(s), 2.2, 0.5 * float(s))
	result.lights = [Vector3(0.0, HUB_Y, 0.0), Vector3(-7.5, 3.4, 0.0), Vector3(7.5, 3.4, 0.0), Vector3(0.0, 4.6, 6.4)]
	return ContentUtil.finish(result, kit)


static func _add_lantern(result: ModelResult, mesh: ArrayMesh, tri: int, pivot: Transform3D, parent: int) -> int:
	result.parts.append({"mesh": mesh, "pivot": pivot, "parent": parent, "anim": "spin", "axis": Vector3(0.0, 0.0, 1.0), "speed": -SPEED, "amount": 0.0, "phase": 0.0})
	result.triangles += tri
	return result.parts.size() - 1


# ----------------------------------------------------------------- the wheel

static func _wheel(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	var gold: Color = U.metal(U.GOLD)
	var jade: Color = U.gloss(U.MINT)
	var warm: Color = U.gloss(U.WARM)
	var xf_front: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	for z: float in [-RZ, RZ]:
		var xf: Transform3D = Transform3D(xf_front.basis, Vector3(0.0, 0.0, z))
		U.torus(kit, xf, R_RIM, 0.3, red, 40, 5)
		U.torus(kit, xf, R_RIM + 0.3, 0.09, U.glow(U.SUN), 40, 3)
		U.torus(kit, xf, R_RIM - 1.2, 0.14, gold, 32, 4)
		U.torus(kit, xf, 7.4, 0.1, jade, 18, 4)
		for k: int in 8:
			var b: float = TAU * float(k) / 8.0
			var d: Vector3 = Vector3(cos(b), sin(b), 0.0)
			var col: Color = red if k % 2 == 0 else gold
			U.tube(kit, d * 2.2 + Vector3(0.0, 0.0, z), d * (R_RIM - 0.3) + Vector3(0.0, 0.0, z), 0.1, 0.08, col, 5, false)
	# Rails: the cabin shafts, and cross braces between the rims.
	for i: int in N:
		var a: float = TAU * (float(i) + 0.5) / float(N)
		var d2: Vector3 = Vector3(cos(a), sin(a), 0.0)
		U.tube(kit, d2 * R_RIM + Vector3(0.0, 0.0, -RZ - 0.4), d2 * R_RIM + Vector3(0.0, 0.0, RZ + 0.4), 0.13, 0.13, gold, 6, true)
		for z2: float in [-RZ - 0.45, RZ + 0.45]:
			U.bx(kit, Transform3D(Basis.IDENTITY, d2 * R_RIM + Vector3(0.0, 0.0, z2)), Vector3(0.2, 0.2, 0.12), red)
	# The hub: a drum with red and gold faces and eight bolts.
	kit.cylinder(Vector3(0.0, 0.0, -3.0), Vector3(0.0, 0.0, 3.0), 2.2, 2.2, 10, gold, true, true)
	for z3: float in [-3.0, 3.0]:
		var f: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * signf(z3)), Vector3(0.0, 0.0, z3 + 0.01 * signf(z3)))
		U.sectors(kit, 0.0, 0.5, 2.15, red, warm, 12, 0.0, f)
		U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, z3)), 2.2, 0.16, red, 16, 5)
	# Light bulbs along the outer rim, one at each pair of braces.
	var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK), U.glow(U.WHITE)]
	for j: int in 20:
		var aj: float = TAU * float(j) / 20.0
		var zj: float = RZ if j % 2 == 0 else -RZ
		U.bulb(kit, Vector3(cos(aj), sin(aj), 0.0) * (R_RIM + 0.5) + Vector3(0.0, 0.0, zj), 0.12, bulbs[j % 3])
	# Four dark jade pennants at the quarter points.
	for q: int in 4:
		var aq: float = TAU * float(q) / 4.0
		var dq: Vector3 = Vector3(cos(aq), sin(aq), 0.0)
		U.tube(kit, dq * (R_RIM + 0.4), dq * (R_RIM + 1.6), 0.06, 0.04, gold, 5, true)
		U.ball(kit, dq * (R_RIM + 1.7), 0.18, U.glow(U.RED), 7, 4)


static func _star(kit: MeshKit) -> void:
	for z: float in [-3.35, 3.35]:
		var yaw: float = 0.0 if z > 0.0 else PI
		U.star(kit, Vector3(0.0, 0.0, z), 2.4, 1.3, 0.16, U.glow(U.SUN), yaw, 12)
		U.star(kit, Vector3(0.0, 0.0, z + signf(z) * 0.1), 1.3, 0.75, 0.14, U.metal(U.GOLD), yaw + 0.26, 8)
		U.ball(kit, Vector3(0.0, 0.0, z + signf(z) * 0.2), 0.45, U.glow(U.RED), 8, 5)


# ----------------------------------------------------------------- one lantern

## Origin at the pin on the rail. Floor at y = -3.4, seat hips at y = -2.78.
static func _lantern(kit: MeshKit, paper: Color) -> void:
	var gold: Color = U.metal(U.GOLD)
	var red: Color = U.gloss(U.RED)
	var warm: Color = U.gloss(U.WARM)
	var f: float = 1.45
	# Hanger bar and top cap.
	U.tube(kit, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.75, 0.0), 0.15, 0.15, gold, 6, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.75, 0.0)), PackedVector2Array([Vector2(0.55 * f, 0.0), Vector2(0.4 * f, -0.22), Vector2(0.0, -0.22)]), 8, gold, true)
	# Upper dome of paper, a ribbed middle, lower dome of paper.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.45 * f, -0.95), Vector2(0.95 * f, -1.05), Vector2(1.3 * f, -1.25), Vector2(1.42 * f, -1.55)]), 8, paper, true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.42 * f, -3.15), Vector2(1.3 * f, -3.4), Vector2(0.9 * f, -3.65), Vector2(0.35 * f, -3.82)]), 8, paper, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.55, 0.0)), 1.42 * f, 0.09, gold, 8, 3)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -3.15, 0.0)), 1.42 * f, 0.09, gold, 8, 3)
	# Paper bands at the top and bottom of the open middle, so the shape closes and glows.
	kit.cylinder(Vector3(0.0, -1.55, 0.0), Vector3(0.0, -2.1, 0.0), 1.42 * f, 1.46 * f, 8, paper, false, false)
	kit.cylinder(Vector3(0.0, -2.9, 0.0), Vector3(0.0, -3.15, 0.0), 1.46 * f, 1.42 * f, 8, paper, false, false)
	# The floor and a warm partition between the benches.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.4 * f, -3.4), Vector2(0.0, -3.4)]), 8, warm, false)
	kit.block(Vector3(-0.8, -3.4, -0.1), Vector3(0.8, -1.6, 0.1), warm, 0.0)
	U.ball(kit, Vector3(0.0, -1.5, 0.0), 0.2, U.glow(U.WARM), 6, 3)
	# Benches and seats.
	for k: int in 4:
		var x: float = -0.5 if k % 2 == 0 else 0.5
		var dir: float = 1.0 if k < 2 else -1.0
		U.seat(kit, Transform3D(ContentUtil.yaw_forward(Vector3(0.0, 0.0, dir)), Vector3(x, -2.78, 0.55 * dir)), U.gloss(U.RED) if k % 2 == 0 else gold, U.metal(U.WARM), 0.5, false)
	# Tassel: a gold cap, then a fan of long red strands.
	U.ball(kit, Vector3(0.0, -3.98, 0.0), 0.22, gold, 6, 3)
	for s: int in 3:
		var sa: float = TAU * float(s) / 3.0
		U.tube(kit, Vector3(0.0, -4.1, 0.0), Vector3(cos(sa) * 0.3, -5.5, sin(sa) * 0.3), 0.1, 0.04, red, 4, false)


static func _garden(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	var stone: Color = U.gloss(E.STONE)
	var pink: Color = U.gloss(U.PINK)
	# A red arched bridge over the right pond, seven planks rising and falling.
	for i: int in 7:
		var x: float = 4.9 + float(i) * 1.0
		var y: float = 0.5 + 0.55 * sin(PI * float(i) / 6.0)
		U.bx(kit, Transform3D(Basis(Vector3.FORWARD, 0.0), Vector3(x, y, 5.2)), Vector3(0.55, 0.07, 0.8), red)
		if i > 0 and i % 2 == 0:
			for sz: float in [-0.8, 0.8]:
				var py: float = 0.5 + 0.55 * sin(PI * float(i - 2) / 6.0)
				U.tube(kit, Vector3(x - 2.0, py + 0.7, 5.2 + sz), Vector3(x, y + 0.7, 5.2 + sz), 0.05, 0.05, U.metal(U.GOLD), 4, false)
		if i % 3 == 0:
			for sz2: float in [-0.8, 0.8]:
				U.tube(kit, Vector3(x, y, 5.2 + sz2), Vector3(x, y + 0.7, 5.2 + sz2), 0.07, 0.07, red, 4, true)
	# Stone lanterns, four, with a lit window each.
	for p: Vector3 in [Vector3(-12.8, 0.4, 1.0), Vector3(12.8, 0.4, 1.0), Vector3(-12.8, 0.4, -6.0), Vector3(12.8, 0.4, -6.0)]:
		kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.4, 0.2), Vector2(0.14, 0.3), Vector2(0.14, 1.0), Vector2(0.4, 1.05), Vector2(0.4, 1.35), Vector2(0.0, 1.4)]), 6, stone, true)
		U.bx(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.2, 0.0)), Vector3(0.28, 0.16, 0.28), U.glow(U.SUN))
		kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.35, 0.0)), PackedVector2Array([Vector2(0.0, 0.5), Vector2(0.15, 0.4), Vector2(0.62, 0.0), Vector2(0.0, 0.0)]), 6, U.gloss(E.STONE_D), true)
	# A cherry tree at the back, bent a little, in full bloom.
	var t: Vector3 = Vector3(-11.0, 0.4, -4.0)
	U.tube(kit, t, t + Vector3(0.3, 2.2, 0.0), 0.35, 0.22, U.matte(E.WOOD), 6, true)
	U.tube(kit, t + Vector3(0.3, 2.0, 0.0), t + Vector3(1.8, 3.4, 0.4), 0.18, 0.1, U.matte(E.WOOD), 5, false)
	U.tube(kit, t + Vector3(0.3, 2.0, 0.0), t + Vector3(-1.4, 3.3, -0.3), 0.18, 0.1, U.matte(E.WOOD), 5, false)
	for b: Vector3 in [Vector3(0.3, 3.9, 0.0), Vector3(2.0, 3.8, 0.4), Vector3(-1.6, 3.7, -0.3), Vector3(0.8, 4.6, 0.6), Vector3(-0.6, 4.4, -0.8)]:
		U.ball(kit, t + b, 1.25, pink if int(b.x * 3.0) % 2 == 0 else U.gloss("#FFC3D8"), 7, 4, Vector3(1.0, 0.75, 1.0))
	U.ball(kit, t + Vector3(1.5, 0.1, 1.2), 0.5, pink, 6, 3, Vector3(1.0, 0.25, 1.0))


# ----------------------------------------------------------------- terrace, pavilion, dragons

static func _terrace(kit: MeshKit, result: ModelResult) -> void:
	var red: Color = U.gloss(U.RED)
	var cream: Color = U.gloss(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var jade: Color = U.gloss(U.MINT)
	kit.block(Vector3(-14.0, 0.0, -7.7), Vector3(14.0, 0.4, 7.7), U.gloss(E.STONE_D), 0.08, 1)
	kit.block(Vector3(-14.0, 0.0, -7.7), Vector3(14.0, 0.22, 7.7), red, 0.0)
	# Stone paving in two tones.
	for i: int in 14:
		for j: int in 1:
			var px: float = -13.0 + 2.0 * float(i)
			kit.block(Vector3(px - 0.95, 0.4, -7.2 + 1.2 * float(j) + (0.0 if i % 2 == 0 else 0.3)), Vector3(px + 0.95, 0.42, -6.3 + 1.2 * float(j) + (0.0 if i % 2 == 0 else 0.3)), U.gloss(E.STONE) if (i + j) % 2 == 0 else U.gloss("#C9B79A"), 0.0)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.RED)]
	U.bulb_row(kit, Vector3(-13.9, 0.3, 7.74), Vector3(13.9, 0.3, 7.74), 12, 0.09, cols)
	U.bulb_row(kit, Vector3(-13.9, 0.3, -7.74), Vector3(13.9, 0.3, -7.74), 12, 0.09, cols)
	# Two lotus ponds either side of the stairs, with pads, flowers and a stone rim.
	for s: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(s * 8.0, 0.4, 5.2)
		kit.block(c + Vector3(-4.2, 0.0, -2.2), c + Vector3(4.2, 0.35, 2.2), jade, 0.05, 1)
		var w: Color = E.water("#38B6FF")
		kit.quad_flat(c + Vector3(-3.9, 0.3, -1.9), c + Vector3(3.9, 0.3, -1.9), c + Vector3(3.9, 0.3, 1.9), c + Vector3(-3.9, 0.3, 1.9), w, Vector3.UP)
		for k: int in 4:
			var p: Vector3 = c + Vector3(-3.0 + 1.8 * float(k) + 0.3 * sin(float(k) * 2.0), 0.33, -1.2 + 0.8 * float((k * 7) % 4) - 0.2)
			kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0.45, 0.0), Vector2(0.45, 0.02), Vector2(0.0, 0.02)]), 8, U.gloss(E.LEAF), false)
			if k % 2 == 0:
				U.ball(kit, p + Vector3(0.0, 0.14, 0.0), 0.2, U.gloss(U.PINK), 6, 3, Vector3(1.0, 1.0, 1.0))
				U.ball(kit, p + Vector3(0.0, 0.1, 0.0), 0.1, U.glow(U.SUN), 5, 3)
		# A lamp post by each pond with a hanging lantern.
		U.lamp(kit, c + Vector3(s * 3.6, 0.35, -2.0), 2.6, gold, U.glow(U.RED))
		E.gull(kit, c + Vector3(s * 3.6, 0.35 + 2.6 + 0.35, -2.0), 0.4, 0.9)
	# Guardian lions on pedestals beside the stairs.
	for s2: float in [-1.0, 1.0]:
		_lion(kit, Vector3(s2 * 2.6, 0.4, 6.7), s2)
	# The gate: two red pillars, a gold roof with upturned ends, and three lanterns.
	for s3: float in [-1.0, 1.0]:
		for off: float in [3.5, 5.5]:
			U.tube(kit, Vector3(s3 * off, 0.4, 7.0), Vector3(s3 * off, 5.0, 7.0), 0.28, 0.25, red, 8, true)
			kit.block(Vector3(s3 * off - 0.4, 0.4, 6.6), Vector3(s3 * off + 0.4, 0.8, 7.4), gold, 0.05, 1)
	kit.block(Vector3(-6.0, 4.9, 6.75), Vector3(6.0, 5.4, 7.25), red, 0.06, 1)
	kit.block(Vector3(-6.3, 5.4, 6.6), Vector3(6.3, 5.55, 7.4), gold, 0.04, 1)
	for s4: float in [-1.0, 1.0]:
		kit.tri_flat(Vector3(s4 * 6.3, 5.4, 6.6), Vector3(s4 * 6.3, 5.4, 7.4), Vector3(s4 * 7.2, 6.2, 7.0), gold, Vector3.UP)
		kit.tri_flat(Vector3(s4 * 6.3, 5.4, 6.6), Vector3(s4 * 6.3, 5.4, 7.4), Vector3(s4 * 7.2, 6.2, 7.0), gold, Vector3.DOWN)
	kit.block(Vector3(-1.2, 5.55, 6.8), Vector3(1.2, 6.35, 7.2), jade, 0.05, 1)
	kit.block(Vector3(-1.5, 6.35, 6.7), Vector3(1.5, 6.5, 7.3), gold, 0.04, 1)
	U.ball(kit, Vector3(0.0, 6.6, 7.0), 0.22, U.glow(U.SUN), 7, 4)
	for k2: int in 3:
		var lx: float = -3.2 + 3.2 * float(k2)
		U.tube(kit, Vector3(lx, 4.9, 7.0), Vector3(lx, 4.3, 7.0), 0.03, 0.03, gold, 4, false)
		U.ball(kit, Vector3(lx, 3.85, 7.0), 0.45, U.glow(U.RED) if k2 != 1 else U.glow(U.ORANGE), 9, 6, Vector3(1.0, 1.1, 1.0))
		U.tube(kit, Vector3(lx, 3.4, 7.0), Vector3(lx, 3.0, 7.0), 0.05, 0.03, U.gloss(U.SUN), 4, false)


static func _lion(kit: MeshKit, p: Vector3, s: float) -> void:
	var stone: Color = U.gloss("#E9DCCB")
	var gold: Color = U.metal(U.GOLD)
	kit.block(p + Vector3(-0.6, 0.0, -0.6), p + Vector3(0.6, 0.7, 0.6), stone, 0.06, 1)
	U.ball(kit, p + Vector3(0.0, 1.3, 0.05), 0.55, stone, 10, 6, Vector3(0.9, 1.0, 1.1))
	U.ball(kit, p + Vector3(0.0, 1.95, -0.1), 0.45, stone, 10, 6)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p + Vector3(0.0, 1.95, -0.25)), 0.5, 0.14, gold, 10, 5)
	for sx: float in [-1.0, 1.0]:
		U.ball(kit, p + Vector3(sx * 0.2, 2.05, -0.5), 0.09, U.matte(U.NAVY), 6, 3)
		U.ball(kit, p + Vector3(sx * 0.35, 2.35, 0.0), 0.12, stone, 6, 3)
		U.tube(kit, p + Vector3(sx * 0.3, 0.7, -0.2), p + Vector3(sx * 0.3, 1.1, -0.45), 0.1, 0.09, stone, 5, false)
	U.ball(kit, p + Vector3(s * 0.55, 0.85, -0.2), 0.22, gold, 8, 5)
	U.ball(kit, p + Vector3(0.0, 1.8, -0.55), 0.14, gold, 6, 3)


static func _pavilion(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	var gold: Color = U.metal(U.GOLD)
	var warm: Color = U.gloss(U.WARM)
	var jade: Color = U.gloss(U.MINT)
	# The deck on red pillars, with a jade rail on three sides, stairs at the front.
	kit.block(Vector3(-8.5, DECK_Y - 0.25, -3.4), Vector3(8.5, DECK_Y, 3.4), red, 0.06, 1)
	kit.block(Vector3(-8.3, DECK_Y, -3.2), Vector3(8.3, DECK_Y + 0.06, 3.2), warm, 0.02, 1)
	for i: int in 9:
		var px: float = -7.2 + 1.8 * float(i)
		kit.block(Vector3(px - 0.45, DECK_Y + 0.06, -2.9), Vector3(px + 0.45, DECK_Y + 0.08, 2.9), jade if i % 2 == 0 else U.gloss("#FFE9B0"), 0.0)
	for sx: float in [-8.0, -4.0, 4.0, 8.0]:
		for sz: float in [-3.0, 3.0]:
			U.tube(kit, Vector3(sx, 0.4, sz), Vector3(sx, DECK_Y - 0.2, sz), 0.28, 0.28, red, 8, true)
	U.railing(kit, Vector3(-8.3, DECK_Y, -3.2), Vector3(8.3, DECK_Y, -3.2), 0.95, gold, jade)
	U.railing(kit, Vector3(-8.3, DECK_Y, -3.2), Vector3(-8.3, DECK_Y, 3.2), 0.95, gold, jade)
	U.railing(kit, Vector3(8.3, DECK_Y, -3.2), Vector3(8.3, DECK_Y, 3.2), 0.95, gold, jade)
	U.railing(kit, Vector3(-8.3, DECK_Y, 3.2), Vector3(-1.4, DECK_Y, 3.2), 0.95, gold, jade)
	U.railing(kit, Vector3(1.4, DECK_Y, 3.2), Vector3(8.3, DECK_Y, 3.2), 0.95, gold, jade)
	U.stairs(kit, Vector3(0.0, 0.4, 6.2), 0.0, 2.6, 7, 0.186, 0.4, warm, red)
	# Lantern posts on the deck corners, with swags of bulbs between them.
	var tops: Array[Vector3] = []
	for sx2: float in [-8.0, 8.0]:
		for sz2: float in [-3.0, 3.0]:
			var base: Vector3 = Vector3(sx2, DECK_Y, sz2)
			U.tube(kit, base, base + Vector3(0.0, 3.2, 0.0), 0.08, 0.07, gold, 6, true)
			U.ball(kit, base + Vector3(0.0, 3.45, 0.0), 0.34, U.glow(U.RED), 8, 5, Vector3(1.0, 1.15, 1.0))
			tops.append(base + Vector3(0.0, 3.1, 0.0))
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	U.bulb_swag(kit, tops[0], tops[2], 0.5, 10, 0.09, cols)
	U.bulb_swag(kit, tops[1], tops[3], 0.5, 10, 0.09, cols)
	U.bulb_swag(kit, tops[0], tops[1], 0.3, 6, 0.09, cols)
	U.bulb_swag(kit, tops[2], tops[3], 0.3, 6, 0.09, cols)
	# A ticket booth in lacquer red at the left of the deck.
	U.booth(kit, Vector3(-6.0, DECK_Y, 2.0), 0.0, red, gold, warm, U.glass(U.SKY), U.glow(U.SUN))


## A dragon's coils on the terrace and a neck that rises to hold the hub in its jaws.
static func _dragon(kit: MeshKit, side: float) -> void:
	var gold: Color = U.metal(U.GOLD)
	var red: Color = U.gloss(U.RED)
	var jade: Color = U.gloss(U.MINT)
	var scale: Color = U.gloss(U.GOLD)
	var base: Vector3 = Vector3(0.0, 0.4, side * 6.2)
	# Coils on the ground: three humps beside the neck.
	for k: int in 3:
		var cx: float = (float(k) - 1.0) * 3.0 + (side * 1.0)
		var cp: Vector3 = Vector3(cx, 0.4, side * (5.6 + 0.4 * float(k % 2)))
		U.ball(kit, cp + Vector3(0.0, 0.5, 0.0), 1.05 - 0.1 * float(k), scale, 10, 6, Vector3(1.4, 0.9, 1.0))
		for f: int in 3:
			kit.tri_flat(cp + Vector3(-0.3 + 0.3 * float(f), 1.0, 0.0), cp + Vector3(0.3 + 0.3 * float(f), 1.0, 0.0), cp + Vector3(0.0 + 0.3 * float(f), 1.7, 0.0), red, Vector3(0.0, 0.0, 1.0))
			kit.tri_flat(cp + Vector3(-0.3 + 0.3 * float(f), 1.0, 0.0), cp + Vector3(0.3 + 0.3 * float(f), 1.0, 0.0), cp + Vector3(0.0 + 0.3 * float(f), 1.7, 0.0), red, Vector3(0.0, 0.0, -1.0))
	# The neck rises and leans toward the wheel (-side direction), links get thinner.
	var count: int = 9
	var prev: Vector3 = base + Vector3(0.0, 0.3, 0.0)
	var reach: float = 2.7
	var height: float = HUB_Y - 0.4
	var points: Array[Vector3] = []
	for i: int in count + 1:
		var t: float = float(i) / float(count)
		var out: float = reach * (sin(t * 1.9) / sin(1.9)) * 0.8 + reach * 0.2 * t
		points.append(base + Vector3(0.0, 0.0, -side * out) + Vector3(0.0, height * pow(t, 0.9), 0.0))
	for i2: int in count:
		var r0: float = lerpf(1.2, 0.7, float(i2) / float(count))
		var r1: float = lerpf(1.2, 0.7, float(i2 + 1) / float(count))
		U.tube(kit, points[i2], points[i2 + 1], r0, r1, scale, 8, false)
		U.ball(kit, points[i2 + 1], r1 * 1.02, scale, 6, 3)
		# A red fin on the back of every second link and a jade belly band.
		if i2 % 2 == 1:
			var mid: Vector3 = (points[i2] + points[i2 + 1]) * 0.5
			var back: Vector3 = Vector3(0.0, 0.5, side * 1.0).normalized()
			var tip: Vector3 = mid + back * (r1 + 0.8)
			kit.tri_flat(mid + Vector3(1.0, 0.0, 0.0) * 0.4, mid - Vector3(1.0, 0.0, 0.0) * 0.4, tip, red, Vector3(0.0, 0.0, -side))
			kit.tri_flat(mid + Vector3(1.0, 0.0, 0.0) * 0.4, mid - Vector3(1.0, 0.0, 0.0) * 0.4, tip, red, Vector3(0.0, 0.0, side))
	# The head: it looks along -side (toward the hub), mouth open on a glowing pearl.
	var h: Vector3 = points[count]
	var f: Vector3 = Vector3(0.0, 0.0, -side)
	U.ball(kit, h + f * 0.3, 1.0, scale, 12, 8, Vector3(1.0, 0.85, 1.25))
	U.ball(kit, h + f * 1.3 + Vector3(0.0, -0.1, 0.0), 0.62, scale, 10, 6, Vector3(1.0, 0.8, 1.3))
	kit.box(Transform3D(Basis.looking_at(-f, Vector3.UP), h + f * 1.2 + Vector3(0.0, -0.62, 0.0)), Vector3(0.45, 0.14, 0.7), red, 0.03)
	U.ball(kit, h + f * 2.1 + Vector3(0.0, -0.05, 0.0), 0.4, jade, 8, 5, Vector3(1.0, 0.8, 0.9))
	U.ball(kit, h + f * 1.9 + Vector3(0.0, -0.45, 0.0), 0.45, U.glow(U.SUN), 8, 5)
	for sx: float in [-1.0, 1.0]:
		# Eyes, horns, whiskers.
		U.ball(kit, h + f * 0.8 + Vector3(sx * 0.62, 0.35, 0.0), 0.2, U.matte(U.WHITE), 7, 4)
		U.ball(kit, h + f * 0.95 + Vector3(sx * 0.66, 0.35, 0.0), 0.11, U.matte(U.NAVY), 6, 3)
		U.tube(kit, h + Vector3(sx * 0.4, 0.8, 0.0), h + Vector3(sx * 0.8, 2.0, -f.z * 0.5), 0.16, 0.03, jade, 6, false)
		var w0: Vector3 = h + f * 1.9 + Vector3(sx * 0.3, -0.05, 0.0)
		var prevw: Vector3 = w0
		for k: int in 5:
			var tw: float = float(k + 1) / 5.0
			var wp: Vector3 = w0 + Vector3(sx * (0.3 + 1.2 * tw), -0.4 * sin(tw * 3.0), -f.z * 0.0 + f.z * 0.4 * tw * -1.0)
			U.tube(kit, prevw, wp, 0.04, 0.03, gold, 4, false)
			prevw = wp
		# A tuft of mane behind the head.
		kit.tri_flat(h + Vector3(sx * 0.5, 0.2, -f.z * 0.5), h + Vector3(sx * 1.4, 0.0, -f.z * 1.6), h + Vector3(sx * 0.6, -0.6, -f.z * 0.6), red, Vector3(0.0, 1.0, 0.0))
		kit.tri_flat(h + Vector3(sx * 0.5, 0.2, -f.z * 0.5), h + Vector3(sx * 1.4, 0.0, -f.z * 1.6), h + Vector3(sx * 0.6, -0.6, -f.z * 0.6), red, Vector3(0.0, -1.0, 0.0))
	var _prev: Vector3 = prev


static func _koi(kit: MeshKit, index: int) -> void:
	var body: Color = U.gloss(U.ORANGE) if index == 0 else U.gloss(U.WHITE)
	var patch: Color = U.gloss(U.RED) if index == 0 else U.gloss(U.CORAL)
	U.ball(kit, Vector3.ZERO, 0.28, body, 8, 4, Vector3(2.0, 0.5, 0.8))
	U.ball(kit, Vector3(0.1, 0.1, 0.0), 0.16, patch, 6, 3, Vector3(1.5, 0.5, 0.9))
	kit.tri_flat(Vector3(-0.5, 0.0, 0.0), Vector3(-0.85, 0.0, 0.25), Vector3(-0.85, 0.0, -0.25), patch, Vector3.UP)
	kit.tri_flat(Vector3(-0.5, 0.0, 0.0), Vector3(-0.85, 0.0, 0.25), Vector3(-0.85, 0.0, -0.25), patch, Vector3.DOWN)
	kit.torus(Transform3D.IDENTITY, 0.65, 0.025, U.gloss(U.WHITE), 12, 4)
