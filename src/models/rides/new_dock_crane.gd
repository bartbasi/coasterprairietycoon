# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Dock crane, 6 by 5 tiles. Red, teal and sun yellow with white, on a wooden
## quay round a harbor basin. A red lattice mast carries a turning cab and
## counter weights. The jib rises and falls, the trolley runs out along it, a
## hook block hangs plumb and an open container with 24 riders turns under it.
## Movement layers: slew, luff (jib tilts, the hanger tilts back so the load
## hangs straight), trolley, container spin.
## Seat order: 12 on the +Z bench, then 12 on the -Z bench, left to right.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const E: GDScript = preload("res://src/models/rides/new_util_e.gd")

const QUAY_Y: float = 1.0
const MAST_Z: float = -4.0
const SLEW_Y: float = 12.2
const JIB_LEN: float = 10.6
const LUFF: float = 0.55
const BASIN: Rect2 = Rect2(-8.4, -1.0, 16.8, 10.4)


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_quay(kit)
	_mast(kit)
	_yard(kit)
	_pier(kit)
	var cols: Array[Color] = [U.gloss(U.RED), U.gloss(U.TEAL), U.gloss(U.WHITE), U.matte(E.WOOD)]
	# Slewing top.
	var slew: MeshKit = MeshKit.new()
	_slew(slew)
	E.paint(slew, cols)
	var slew_i: int = ContentUtil.add_part(result, slew, Transform3D(Basis.IDENTITY, Vector3(0.0, SLEW_Y, MAST_Z)), -1, "swing", Vector3.UP, 0.09, 0.9, 0.0)
	var dish: MeshKit = MeshKit.new()
	_dish(dish)
	E.paint(dish, cols)
	ContentUtil.add_part(result, dish, Transform3D(Basis.IDENTITY, Vector3(1.9, 2.5, 1.2)), slew_i, "spin", Vector3.UP, 1.6, 0.0, 0.0)
	var jib: MeshKit = MeshKit.new()
	_jib(jib)
	E.paint(jib, cols)
	var jib_i: int = ContentUtil.add_part(result, jib, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.9)), slew_i, "tilt", Vector3.RIGHT, 0.22, -LUFF, 0.0)
	var trolley: MeshKit = MeshKit.new()
	_trolley(trolley)
	E.paint(trolley, cols)
	var trolley_i: int = ContentUtil.add_part(result, trolley, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 7.7)), jib_i, "bob", Vector3(0.0, 0.0, 1.0), 0.07, 1.8, 0.0)
	var hanger: MeshKit = MeshKit.new()
	_hanger(hanger)
	E.paint(hanger, cols)
	var hang_i: int = ContentUtil.add_part(result, hanger, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.45, 0.0)), trolley_i, "tilt", Vector3.RIGHT, 0.22, LUFF, 0.0)
	var box: MeshKit = MeshKit.new()
	_container(box)
	E.paint(box, cols)
	var box_i: int = ContentUtil.add_part(result, box, Transform3D(Basis.IDENTITY, Vector3(0.0, -7.15, 0.0)), hang_i, "spin", Vector3.UP, 0.6, 0.0, 0.0)
	for side: int in 2:
		var dir: float = 1.0 if side == 0 else -1.0
		for i: int in 12:
			var x: float = (float(i) - 5.5) * 0.56
			var xf: Transform3D = Transform3D(ContentUtil.yaw_forward(Vector3(0.0, 0.0, dir)), Vector3(x, -2.38, 0.95 * dir))
			ContentUtil.add_seat(result, box_i, xf)
	# A buoy that bobs in the basin and a tug fender that rocks.
	var buoy: MeshKit = MeshKit.new()
	_buoy(buoy)
	E.paint(buoy, cols)
	ContentUtil.add_part(result, buoy, Transform3D(Basis.IDENTITY, Vector3(-7.4, 0.62, 1.4)), -1, "bob", Vector3.UP, 0.35, 0.12, 0.0)
	var buoy2: MeshKit = MeshKit.new()
	_buoy(buoy2)
	E.paint(buoy2, cols)
	ContentUtil.add_part(result, buoy2, Transform3D(Basis.IDENTITY, Vector3(-5.8, 0.62, 6.4)), -1, "bob", Vector3.UP, 0.3, 0.12, 0.4)
	result.parts[result.parts.size() - 1]["idle"] = 0.7
	var tug: MeshKit = MeshKit.new()
	_tug(tug)
	E.paint(tug, cols)
	ContentUtil.add_part(result, tug, Transform3D(Basis(Vector3.UP, 0.0), Vector3(6.0, 0.62, 4.4)), -1, "bob", Vector3.UP, 0.22, 0.1, 0.2)
	result.parts[result.parts.size() - 1]["idle"] = 0.8
	result.lights = [Vector3(0.0, 3.4, 4.7), Vector3(-9.4, 6.4, 7.4), Vector3(8.0, 3.0, -6.8), Vector3(0.0, 13.2, MAST_Z)]
	return _finish(result, kit, cols)


static func _finish(result: ModelResult, kit: MeshKit, cols: Array[Color]) -> ModelResult:
	E.paint(kit, cols)
	return ContentUtil.finish(result, kit)


# ----------------------------------------------------------------- quay

static func _quay(kit: MeshKit) -> void:
	var wood: Color = U.matte(E.WOOD)
	var wood_l: Color = U.matte(E.WOOD_L)
	var stone: Color = U.gloss(E.STONE)
	var hx: float = 11.6
	var z0: float = -9.6
	var z1: float = 9.6
	var b: Rect2 = BASIN
	# Stone body of the quay and the basin floor.
	kit.block(Vector3(-hx, 0.0, z0), Vector3(hx, QUAY_Y - 0.12, b.position.y), stone, 0.08, 1)
	kit.block(Vector3(-hx, 0.0, b.position.y), Vector3(b.position.x, QUAY_Y - 0.12, z1), stone, 0.08, 1)
	kit.block(Vector3(b.end.x, 0.0, b.position.y), Vector3(hx, QUAY_Y - 0.12, z1), stone, 0.08, 1)
	kit.block(Vector3(b.position.x, 0.0, b.end.y), Vector3(b.end.x, QUAY_Y - 0.12, z1), stone, 0.08, 1)
	kit.block(Vector3(b.position.x, 0.0, b.position.y), Vector3(b.end.x, 0.3, b.end.y), U.gloss(U.NAVY), 0.0)
	# Water, with a white foam line along the stone.
	var w: Color = E.water("#2B9FE6")
	var y: float = 0.66
	kit.quad_flat(Vector3(b.position.x, y, b.position.y), Vector3(b.end.x, y, b.position.y), Vector3(b.end.x, y, b.end.y), Vector3(b.position.x, y, b.end.y), w, Vector3.UP)
	# Planks along the three dry strips.
	var n: int = 0
	var zz: float = z0 + 0.4
	while zz < b.position.y - 0.2:
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, QUAY_Y - 0.06, zz)), Vector3(hx - 0.05, 0.06, 0.57), wood if n % 2 == 0 else wood_l)
		zz += 1.2
		n += 1
	for sx: float in [-1.0, 1.0]:
		var x0: float = b.end.x + 0.4 if sx > 0.0 else -hx + 0.4
		var count: int = int(floor((hx - b.end.x) / 1.2))
		for i: int in count:
			var cz: float = (b.position.y + b.end.y + 1.0) * 0.5
			U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x0 + 1.2 * float(i), QUAY_Y - 0.06, cz)), Vector3(0.57, 0.06, (z1 - b.position.y) * 0.5 - 0.05), wood if i % 2 == 0 else wood_l)
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, QUAY_Y - 0.06, (b.end.y + z1) * 0.5)), Vector3(b.size.x * 0.5, 0.06, (z1 - b.end.y) * 0.5 - 0.05), wood_l)
	# Stone coping and a white curb with red bulbs.
	var bulbs: Array[Color] = [U.glow(U.RED), U.glow(U.SUN)]
	U.bulb_row(kit, Vector3(-hx + 0.1, 0.45, z1 + 0.04), Vector3(hx - 0.1, 0.45, z1 + 0.04), 8, 0.09, bulbs)
	U.bulb_row(kit, Vector3(-hx + 0.1, 0.45, z0 - 0.04), Vector3(hx - 0.1, 0.45, z0 - 0.04), 8, 0.09, bulbs)
	U.bulb_row(kit, Vector3(-hx - 0.04, 0.45, z0 + 0.1), Vector3(-hx - 0.04, 0.45, z1 - 0.1), 6, 0.09, bulbs)
	U.bulb_row(kit, Vector3(hx + 0.04, 0.45, z0 + 0.1), Vector3(hx + 0.04, 0.45, z1 - 0.1), 6, 0.09, bulbs)
	# Fenders: old tires along the basin edge, bollards between them.
	var tire: Color = U.matte(U.NAVY)
	for sx2: float in [-1.0, 1.0]:
		for i2: int in 1:
			var tz: float = 4.6 + float(i2) * 4.4
			kit.torus(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx2 * (b.end.x - 0.02) , 0.9, tz)), 0.28, 0.1, tire, 10, 5)
	for p: Vector3 in [Vector3(-9.6, 0.0, 1.0), Vector3(-9.6, 0.0, 7.6), Vector3(9.6, 0.0, 1.0), Vector3(9.6, 0.0, 7.6), Vector3(-3.2, 0.0, -1.4), Vector3(3.2, 0.0, -1.4)]:
		_bollard(kit, Vector3(p.x, QUAY_Y, p.z))
	# Life rings on posts.
	for sx3: float in [-1.0, 1.0]:
		var base: Vector3 = Vector3(sx3 * 9.9, QUAY_Y, 8.5)
		U.tube(kit, base, base + Vector3(0.0, 1.5, 0.0), 0.06, 0.06, U.gloss(U.WHITE), 6, true)
		kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), base + Vector3(0.0, 1.2, 0.0)), 0.34, 0.1, U.gloss(U.RED), 8, 4, PackedColorArray([U.gloss(U.RED), U.gloss(U.WHITE)]))


static func _bollard(kit: MeshKit, p: Vector3) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.22, 0.3), Vector2(0.2, 0.5), Vector2(0.34, 0.62), Vector2(0.0, 0.66)]), 8, U.gloss(U.NAVY), true)
	U.ball(kit, p + Vector3(0.0, 0.66, 0.0), 0.12, U.glow(U.RED), 6, 3)


static func _mast(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var base: Vector3 = Vector3(0.0, QUAY_Y, MAST_Z)
	# Plinth with fins.
	kit.block(Vector3(-1.9, QUAY_Y, MAST_Z - 1.9), Vector3(1.9, QUAY_Y + 0.7, MAST_Z + 1.9), white, 0.1, 1)
	kit.block(Vector3(-1.6, QUAY_Y + 0.7, MAST_Z - 1.6), Vector3(1.6, QUAY_Y + 0.85, MAST_Z + 1.6), U.gloss(U.SUN), 0.05, 1)
	E.lattice(kit, base + Vector3(0.0, 0.85, 0.0), Vector3(0.0, SLEW_Y - 0.2, MAST_Z), 1.3, 0.85, 6, red, white, 0.13, 0.06)
	# Rings at three heights, yellow and white stripes.
	for i: int in 4:
		var y: float = 3.4 + float(i) * 2.4
		var half: float = lerpf(1.3, 0.85, (y - 1.85) / 10.0) + 0.08
		kit.block(Vector3(-half, y, MAST_Z - half), Vector3(half, y + 0.3, MAST_Z + half), U.gloss(U.SUN) if i % 2 == 0 else white, 0.05, 1)
	U.ball(kit, Vector3(0.0, SLEW_Y - 0.1, MAST_Z), 0.5, gold, 8, 4)
	# A ladder up the front.
	for k: int in 14:
		var y2: float = QUAY_Y + 1.2 + float(k) * 0.7
		var half2: float = lerpf(1.3, 0.85, (y2 - 1.85) / 10.0)
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y2, MAST_Z + half2 + 0.08)), Vector3(0.28, 0.025, 0.025), U.metal(U.WARM))


static func _yard(kit: MeshKit) -> void:
	# Stack of containers at the back right, an orange one, a teal one on top.
	_stack_box(kit, Vector3(8.0, QUAY_Y + 1.3, -7.6), U.gloss(U.ORANGE), 0.0)
	_stack_box(kit, Vector3(8.0, QUAY_Y + 3.95, -7.6), U.gloss(U.TEAL), 0.05)
	# Crates and a sleeping cat on top of them.
	for p: Vector3 in [Vector3(-9.0, 0.0, -7.4), Vector3(-7.4, 0.0, -7.9), Vector3(-8.4, 1.0, -7.6)]:
		kit.box(Transform3D(Basis(Vector3.UP, p.x * 0.4), Vector3(p.x, QUAY_Y + p.y + 0.55, p.z)), Vector3(0.55, 0.55, 0.55), U.matte(E.WOOD_L), 0.05)
	# A small lighthouse with a glowing lamp and a gull.
	var lh: Vector3 = Vector3(-10.2, QUAY_Y, 7.8)
	U.striped(kit, Transform3D(Basis.IDENTITY, lh), PackedVector2Array([Vector2(1.0, 0.0), Vector2(1.0, 0.4), Vector2(0.7, 4.6), Vector2(0.78, 5.0)]), U.gloss(U.RED), U.gloss(U.WHITE), 8)
	kit.lathe(Transform3D(Basis.IDENTITY, lh), PackedVector2Array([Vector2(0.95, 5.0), Vector2(0.95, 5.2), Vector2(0.55, 5.2)]), 12, U.metal(U.GOLD), false)
	kit.cylinder(lh + Vector3(0.0, 5.2, 0.0), lh + Vector3(0.0, 6.2, 0.0), 0.5, 0.5, 10, U.glow(U.SUN), false, true)
	U.dome(kit, lh + Vector3(0.0, 6.2, 0.0), 0.62, U.gloss(U.RED), 10, 4)
	U.ball(kit, lh + Vector3(0.0, 6.9, 0.0), 0.12, U.metal(U.GOLD), 6, 3)
	E.gull(kit, lh + Vector3(0.62, 5.2, 0.0), 1.2, 1.1)
	# A sign with an anchor.
	var sb: Vector3 = Vector3(10.1, QUAY_Y, 8.3)
	U.sign_board(kit, sb, 0.0, 2.6, 0.7, U.matte(U.NAVY), U.metal(U.GOLD), U.glow(U.SUN), U.metal(U.WARM))
	var ay: float = QUAY_Y + 0.7 + 0.38
	var wh: Color = U.gloss(U.WHITE)
	U.tube(kit, Vector3(sb.x, ay - 0.3, sb.z + 0.1), Vector3(sb.x, ay + 0.25, sb.z + 0.1), 0.04, 0.04, wh, 5, true)
	U.tube(kit, Vector3(sb.x - 0.2, ay + 0.12, sb.z + 0.1), Vector3(sb.x + 0.2, ay + 0.12, sb.z + 0.1), 0.035, 0.035, wh, 5, true)
	kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sb.x, ay - 0.12, sb.z + 0.1)), 0.24, 0.035, wh, 12, 4)
	# A gull on a bollard.


static func _stack_box(kit: MeshKit, c: Vector3, col: Color, yaw: float) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	kit.box(Transform3D(b, c), Vector3(2.8, 1.3, 1.2), col, 0.05)
	var dark: Color = U.tone(col, -0.22)
	for i: int in 3:
		var x: float = -2.0 + 2.0 * float(i)
		for sz: float in [-1.0, 1.0]:
			U.bx(kit, Transform3D(b, c + b * Vector3(x, 0.0, sz * 1.22)), Vector3(0.07, 1.2, 0.03), dark)
	for sx: float in [-1.0, 1.0]:
		for k: int in 2:
			U.bx(kit, Transform3D(b, c + b * Vector3(sx * 2.84, 0.0, (float(k) - 0.5) * 0.7)), Vector3(0.04, 1.2, 0.05), U.metal(U.WARM))
	U.bx(kit, Transform3D(b, c + b * Vector3(0.0, 1.32, 0.0)), Vector3(2.6, 0.04, 1.0), U.tone(col, 0.2))


# A pier from the quay to the loading dock, with rails and lamps.
static func _pier(kit: MeshKit) -> void:
	var wood: Color = U.matte(E.WOOD)
	var wood_l: Color = U.matte(E.WOOD_L)
	var white: Color = U.gloss(U.WHITE)
	var top: float = 1.2
	# Dock platform under the container, and a gangway to the quay.
	kit.block(Vector3(-4.6, 0.3, 2.0), Vector3(4.6, top - 0.1, 7.4), wood, 0.06, 1)
	kit.block(Vector3(-1.1, 0.3, -1.2), Vector3(1.1, top - 0.1, 2.0), wood, 0.06, 1)
	for i: int in 6:
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-4.0 + 1.6 * float(i), top - 0.06, 4.7)), Vector3(0.77, 0.07, 2.65), wood_l if i % 2 == 0 else wood)
	for i2: int in 4:
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, top - 0.06, -0.1 + 0.55 * float(i2) + 0.2)), Vector3(1.05, 0.07, 0.24), wood_l if i2 % 2 == 0 else wood)
	# Piles with white caps and red bands.
	for p: Vector2 in [Vector2(-4.4, 2.2), Vector2(4.4, 2.2), Vector2(-4.4, 7.2), Vector2(4.4, 7.2), Vector2(-1.0, 0.0), Vector2(1.0, 0.0)]:
		U.tube(kit, Vector3(p.x, 0.0, p.y), Vector3(p.x, top + 0.9, p.y), 0.2, 0.2, wood, 8, true)
		U.tube(kit, Vector3(p.x, top + 0.5, p.y), Vector3(p.x, top + 0.9, p.y), 0.24, 0.24, U.gloss(U.RED), 8, true)
		U.ball(kit, Vector3(p.x, top + 0.95, p.y), 0.14, U.glow(U.SUN), 6, 3)
	# Rails along the gangway and the dock sides (open at the container).
	U.railing(kit, Vector3(-1.1, top, -0.4), Vector3(-1.1, top, 2.0), 0.9, white, U.gloss(U.RED))
	U.railing(kit, Vector3(1.1, top, -0.4), Vector3(1.1, top, 2.0), 0.9, white, U.gloss(U.RED))
	U.railing(kit, Vector3(-4.6, top, 2.0), Vector3(-4.6, top, 7.4), 0.9, white, U.gloss(U.RED))
	U.railing(kit, Vector3(4.6, top, 2.0), Vector3(4.6, top, 7.4), 0.9, white, U.gloss(U.RED))
	U.railing(kit, Vector3(-4.6, top, 7.4), Vector3(4.6, top, 7.4), 0.9, white, U.gloss(U.RED))
	# Two lamps on the dock.
	for sx: float in [-1.0, 1.0]:
		U.lamp(kit, Vector3(sx * 4.2, top, 7.0), 2.2, U.metal(U.NAVY), U.glow(U.SUN))


# ----------------------------------------------------------------- slew top

static func _slew(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.7, 0.0), Vector2(1.7, 0.3), Vector2(1.5, 0.4), Vector2(0.0, 0.4)]), 14, gold, true)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), 1.74, 10, 0.08, E.cl([U.glow(U.SUN), U.glow(U.RED)]))
	kit.block(Vector3(-1.2, 0.4, -3.4), Vector3(1.2, 0.6, 1.4), U.gloss(U.NAVY), 0.05, 1)
	# Cab with lit windows and a white roof.
	kit.block(Vector3(1.0, 0.6, 0.2), Vector3(2.9, 2.2, 2.3), red, 0.1, 1)
	kit.block(Vector3(1.0, 1.0, 2.2), Vector3(2.9, 1.9, 2.34), U.glass(U.SKY), 0.0)
	kit.block(Vector3(2.8, 1.0, 0.3), Vector3(2.94, 1.9, 2.1), U.glass(U.SKY), 0.0)
	kit.block(Vector3(0.9, 2.2, 0.1), Vector3(3.0, 2.38, 2.4), white, 0.05, 1)
	U.ball(kit, Vector3(1.95, 2.4, 1.2), 0.18, U.glow(U.RED), 6, 3)
	# Counter jib with four concrete blocks.
	E.lattice(kit, Vector3(0.0, 0.8, -1.0), Vector3(0.0, 0.8, -6.0), 0.7, 0.4, 4, red, white, 0.1, 0.05)
	for i: int in 4:
		var bz: float = -4.0 - 0.62 * float(i)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.55, bz)), Vector3(0.95, 0.6, 0.28), U.matte(U.WARM) if i % 2 == 0 else U.matte("#D8D2C4"), 0.04)
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.55, bz + 0.29)), Vector3(0.9, 0.5, 0.01), red)
	E.gull(kit, Vector3(0.3, 2.15, -4.4), 0.8, 1.1)
	# A frame, with a lamp on top, and the back stays.
	var apex: Vector3 = Vector3(0.0, 5.2, -0.6)
	for sx: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sx * 1.1, 0.5, 0.2), apex, 0.15, 0.1, red, 6, true)
		U.tube(kit, Vector3(sx * 1.1, 0.5, -1.4), apex, 0.12, 0.1, red, 6, true)
		U.tube(kit, Vector3(sx * 0.1, 5.2, -0.6), Vector3(sx * 0.1, 0.9, -6.0), 0.05, 0.05, steel, 4, true)
	U.tube(kit, Vector3(-0.7, 1.6, -0.3), Vector3(0.7, 1.6, -0.3), 0.08, 0.08, white, 5, true)
	U.tube(kit, Vector3(-0.45, 3.4, -0.4), Vector3(0.45, 3.4, -0.4), 0.08, 0.08, white, 5, true)
	kit.cylinder(apex + Vector3(-0.3, 0.0, 0.0), apex + Vector3(0.3, 0.0, 0.0), 0.34, 0.34, 10, gold, true, true)
	U.ball(kit, apex + Vector3(0.0, 0.55, 0.0), 0.2, U.glow(U.RED), 7, 4)
	# Lugs where the jib hinges.
	for sx2: float in [-1.0, 1.0]:
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx2 * 0.85, 0.7, 0.9)), Vector3(0.08, 0.5, 0.45), gold)


static func _dish(kit: MeshKit) -> void:
	U.tube(kit, Vector3.ZERO, Vector3(0.0, 0.35, 0.0), 0.05, 0.05, U.metal(U.WARM), 5, true)
	kit.lathe(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(0.0, -0.1), Vector2(0.3, 0.0), Vector2(0.5, 0.14), Vector2(0.46, 0.14), Vector2(0.28, 0.04), Vector2(0.0, -0.02)]), 10, U.gloss(U.WHITE), true)
	U.ball(kit, Vector3(0.0, 0.62, -0.1), 0.07, U.glow(U.RED), 5, 3)


# ----------------------------------------------------------------- jib and hook

static func _jib(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	E.lattice(kit, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, JIB_LEN), 0.85, 0.32, 7, red, white, 0.12, 0.055)
	# Yellow track under the jib for the trolley and a walkway on top.
	U.tube(kit, Vector3(0.0, -0.9, 1.5), Vector3(0.0, -0.3, JIB_LEN), 0.08, 0.06, U.matte(U.SUN), 5, false)
	kit.block(Vector3(-0.3, 0.84, 0.8), Vector3(0.3, 0.9, JIB_LEN - 2.0), U.matte(U.SUN), 0.0)
	# Tip: a sheave wheel in a red cap with a lamp and a pennant.
	kit.block(Vector3(-0.38, -0.4, JIB_LEN - 0.1), Vector3(0.38, 0.4, JIB_LEN + 0.55), red, 0.08, 1)
	kit.cylinder(Vector3(-0.42, -0.1, JIB_LEN + 0.2), Vector3(0.42, -0.1, JIB_LEN + 0.2), 0.34, 0.34, 10, U.metal(U.GOLD), true, true)
	U.ball(kit, Vector3(0.0, 0.5, JIB_LEN + 0.3), 0.17, U.glow(U.RED), 6, 3)
	U.flag_pole(kit, Vector3(0.0, 0.85, JIB_LEN - 1.4), 1.5, U.metal(U.WARM), U.gloss(U.SUN), U.gloss(U.TEAL), Vector3(0.0, 0.0, -1.0), 1.1)
	# Bulbs along the two top legs.
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.WHITE)]
	for sx: float in [-1.0, 1.0]:
		U.bulb_row(kit, Vector3(sx * 0.82, 0.82, 0.6), Vector3(sx * 0.32, 0.32, JIB_LEN - 0.2), 10, 0.14, cols)
	E.gull(kit, Vector3(0.0, 0.35, JIB_LEN - 0.6), 0.3, 1.1)


static func _trolley(kit: MeshKit) -> void:
	kit.block(Vector3(-0.55, -0.5, -0.6), Vector3(0.55, 0.12, 0.6), U.gloss(U.SUN), 0.08, 1)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.cylinder(Vector3(sx * 0.62, 0.15, sz * 0.4), Vector3(sx * 0.7, 0.15, sz * 0.4), 0.2, 0.2, 8, U.metal(U.WARM), true, true)
	kit.cylinder(Vector3(-0.4, -0.25, 0.0), Vector3(0.4, -0.25, 0.0), 0.28, 0.28, 10, U.metal(U.GOLD), true, true)
	U.ball(kit, Vector3(0.0, -0.45, -0.5), 0.1, U.glow(U.SUN), 6, 3)


static func _hanger(kit: MeshKit) -> void:
	var rope: Color = U.matte(U.NAVY)
	for sx: float in [-0.22, 0.22]:
		U.tube(kit, Vector3(sx, 0.0, 0.0), Vector3(sx, -4.4, 0.0), 0.05, 0.05, rope, 5, false)
	kit.block(Vector3(-0.5, -5.2, -0.38), Vector3(0.5, -4.4, 0.38), U.gloss(U.SUN), 0.08, 1)
	for sx2: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx2 * 0.2, -4.6, -0.44), Vector3(sx2 * 0.2, -4.6, 0.44), 0.26, 0.26, 10, U.metal(U.WARM), true, true)
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -4.8, -0.39)), Vector3(0.3, 0.12, 0.01), U.matte(U.RED))
	U.ball(kit, Vector3(0.0, -5.3, 0.0), 0.2, U.metal(U.GOLD), 8, 4)


# ----------------------------------------------------------------- container

# Origin at the middle of the roof. Floor at y = -3.0, 7.4 long (X), 3.0 wide.
static func _container(kit: MeshKit) -> void:
	var body: Color = U.gloss(U.TEAL)
	var dark: Color = U.tone(body, -0.25)
	var light: Color = U.tone(body, 0.3)
	var steel: Color = U.metal(U.WARM)
	var yellow: Color = U.gloss(U.SUN)
	var white: Color = U.gloss(U.WHITE)
	# Floor and roof.
	kit.block(Vector3(-3.7, -3.1, -1.5), Vector3(3.7, -2.95, 1.5), U.matte(E.WOOD_L), 0.04, 1)
	kit.block(Vector3(-3.7, -3.18, -1.5), Vector3(3.7, -3.1, 1.5), dark, 0.0)
	kit.block(Vector3(-3.7, -0.2, -1.5), Vector3(3.7, 0.0, 1.5), body, 0.06, 1)
	for i: int in 5:
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-3.2 + 1.6 * float(i), 0.03, 0.0)), Vector3(0.07, 0.04, 1.4), light)
	# Corner posts and mid posts.
	for sx: float in [-3.65, -1.2, 1.2, 3.65]:
		for sz: float in [-1.45, 1.45]:
			U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx, -1.5, sz)), Vector3(0.1, 1.5, 0.1), yellow if absf(sx) > 3.0 else dark)
	# Top rails.
	for sz2: float in [-1.45, 1.45]:
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.35, sz2)), Vector3(3.7, 0.12, 0.08), body)
		# Waist wall with ribs, and a stripe of lamps on its top.
		kit.block(Vector3(-3.6, -3.0, sz2 - 0.06), Vector3(3.6, -2.05, sz2 + 0.06), body, 0.03, 1)
		for k: int in 2:
			U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -2.85 + 0.5 * float(k), sz2 + signf(sz2) * 0.07)), Vector3(3.55, 0.04, 0.025), light if k % 2 == 0 else dark)
		var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.RED)]
		U.bulb_row(kit, Vector3(-3.4, -2.0, sz2 + signf(sz2) * 0.08), Vector3(3.4, -2.0, sz2 + signf(sz2) * 0.08), 7, 0.07, cols)
	# End walls with door bars and a lit number plate.
	for sx2: float in [-1.0, 1.0]:
		kit.block(Vector3(sx2 * 3.7 - 0.06, -3.0, -1.5), Vector3(sx2 * 3.7 + 0.06, 0.0, 1.5), body, 0.04, 1)
		for k2: int in 2:
			U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx2 * 3.8, -1.5, -0.55 + 1.1 * float(k2))), Vector3(0.04, 1.35, 0.05), steel)
			U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx2 * 3.84, -1.5, -0.2 + 0.4 * float(k2))), Vector3(0.03, 0.12, 0.05), yellow)
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx2 * 3.78, -0.6, 0.0)), Vector3(0.03, 0.2, 0.7), U.glow(U.SUN))
	# Partition with a row of bulbs and a fender strip each side.
	kit.block(Vector3(-3.4, -3.0, -0.4), Vector3(3.4, -1.35, 0.4), light, 0.05, 1)
	U.bulb_row(kit, Vector3(-3.3, -1.28, 0.0), Vector3(3.3, -1.28, 0.0), 9, 0.08, E.cl([U.glow(U.PINK), U.glow(U.SUN)]))
	for sz3: float in [-1.0, 1.0]:
		kit.block(Vector3(-3.5, -3.0, 0.5 * sz3 - 0.0 if sz3 > 0.0 else -1.45), Vector3(3.5, -2.54, 1.45 if sz3 > 0.0 else -0.5), U.gloss(U.NAVY), 0.03, 1)
	# Bench seats.
	for side: int in 2:
		var dir: float = 1.0 if side == 0 else -1.0
		for i2: int in 12:
			var x: float = (float(i2) - 5.5) * 0.56
			U.seat(kit, Transform3D(ContentUtil.yaw_forward(Vector3(0.0, 0.0, dir)), Vector3(x, -2.38, 0.95 * dir)), yellow if i2 % 2 == 0 else white, steel, 0.5, false)
	# Spreader frame and four chains to the hook block above.
	var top: Vector3 = Vector3(0.0, 2.4, 0.0)
	for sx3: float in [-1.0, 1.0]:
		for sz4: float in [-1.0, 1.0]:
			var corner: Vector3 = Vector3(sx3 * 3.4, 0.5, sz4 * 1.25)
			U.tube(kit, top, corner, 0.05, 0.05, U.matte(U.NAVY), 5, false)
			U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(corner.x, 0.25, corner.z)), Vector3(0.12, 0.25, 0.12), yellow)
	U.tube(kit, Vector3(-3.4, 0.5, -1.25), Vector3(3.4, 0.5, -1.25), 0.07, 0.07, yellow, 5, true)
	U.tube(kit, Vector3(-3.4, 0.5, 1.25), Vector3(3.4, 0.5, 1.25), 0.07, 0.07, yellow, 5, true)
	U.tube(kit, Vector3(-3.4, 0.5, -1.25), Vector3(-3.4, 0.5, 1.25), 0.07, 0.07, yellow, 5, true)
	U.tube(kit, Vector3(3.4, 0.5, -1.25), Vector3(3.4, 0.5, 1.25), 0.07, 0.07, yellow, 5, true)


## A small tug, bow toward +Z, origin at the waterline.
static func _tug(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	# Hull: a box with a pointed bow, black rubbing strake, red deck.
	kit.block(Vector3(-0.85, -0.25, -2.0), Vector3(0.85, 0.65, 1.5), red, 0.12, 1)
	kit.tri_flat(Vector3(-0.85, 0.65, 1.5), Vector3(0.85, 0.65, 1.5), Vector3(0.0, 0.65, 2.5), U.gloss(U.WARM), Vector3.UP)
	kit.tri_flat(Vector3(-0.85, -0.25, 1.5), Vector3(0.0, -0.25, 2.5), Vector3(0.0, 0.65, 2.5), red, Vector3(-1.0, 0.0, 1.0))
	kit.tri_flat(Vector3(0.85, -0.25, 1.5), Vector3(0.0, 0.65, 2.5), Vector3(0.0, -0.25, 2.5), red, Vector3(1.0, 0.0, 1.0))
	kit.tri_flat(Vector3(-0.85, -0.25, 1.5), Vector3(0.0, 0.65, 2.5), Vector3(-0.85, 0.65, 1.5), red, Vector3(-1.0, 0.0, 1.0))
	kit.tri_flat(Vector3(0.85, -0.25, 1.5), Vector3(0.85, 0.65, 1.5), Vector3(0.0, 0.65, 2.5), red, Vector3(1.0, 0.0, 1.0))
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), Vector3(0.88, 0.05, 1.7), navy)
	# Wheelhouse with lit windows, a funnel and a mast lamp.
	kit.block(Vector3(-0.65, 0.65, -1.2), Vector3(0.65, 1.55, 0.3), white, 0.08, 1)
	U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.32)), Vector3(0.5, 0.2, 0.02), U.glow(U.SUN))
	kit.block(Vector3(-0.75, 1.55, -1.3), Vector3(0.75, 1.65, 0.4), navy, 0.02, 1)
	U.tube(kit, Vector3(0.0, 1.65, -0.8), Vector3(0.0, 2.6, -0.8), 0.28, 0.22, red, 8, true)
	U.tube(kit, Vector3(0.0, 2.45, -0.8), Vector3(0.0, 2.65, -0.8), 0.3, 0.3, navy, 8, true)
	U.tube(kit, Vector3(0.0, 1.65, 0.0), Vector3(0.0, 2.9, 0.0), 0.05, 0.04, U.metal(U.WARM), 4, false)
	U.ball(kit, Vector3(0.0, 2.95, 0.0), 0.12, U.glow(U.SUN), 6, 3)
	# Fenders along the side.
	for z: float in [-1.2, 0.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			U.ball(kit, Vector3(sx * 0.88, 0.1, z), 0.16, navy, 5, 3)


static func _buoy(kit: MeshKit) -> void:
	U.striped(kit, Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.3), Vector2(0.4, -0.2), Vector2(0.44, 0.1), Vector2(0.25, 0.5), Vector2(0.2, 0.8)]), U.gloss(U.RED), U.gloss(U.WHITE), 8)
	U.tube(kit, Vector3(0.0, 0.8, 0.0), Vector3(0.0, 1.3, 0.0), 0.04, 0.04, U.metal(U.WARM), 5, true)
	U.ball(kit, Vector3(0.0, 1.38, 0.0), 0.14, U.glow(U.SUN), 7, 4)
