# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Storm king, 11 by 11 tiles, 64 m. A crowned giant of cloud and iron sits
## on a throne of rock. His four faces blow the wind to the four sides. His
## shoulders, a ball of cloud on the iron pillar, rise, tip and turn four
## long arms, and each fist holds a hanging crown of 16 riders (64 seats)
## that turns on its own. Rain falls in curtains beside the arms, lightning
## plays round his crown. Palette: iron blue, cloud white and grey, gold,
## storm sky blue, with violet and coral touches.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const J: GDScript = preload("res://src/models/rides/new_util_j.gd")

const HUB_Y: float = 30.0
const ARM_L: float = 16.0
const ARM_RISE: float = 0.12
const HANG: float = 5.0
const HEAD_Y: float = 47.0
const HEAD_G: float = 1.35
const HS: float = 1.25
const IRON: String = "#3B4466"
const IRON_HI: String = "#5E6B9C"
const CLOUD: String = "#EAF1FF"
const CLOUD_DK: String = "#7683AE"
const ROCK: String = "#8F8AA3"
const ROCK_HI: String = "#B9B2C8"


static func arm_dir(k: int) -> Vector3:
	var a: float = TAU * float(k) / 4.0
	return Vector3(cos(a), 0.0, sin(a))


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_dais(kit)
	_crags(kit)
	_pillar(kit)
	_head(kit)
	# The shoulders: lift, then tip, then turn, with four crowns on the arms.
	var collar: MeshKit = MeshKit.new()
	U.tube(collar, Vector3(0.0, -0.9, 0.0), Vector3(0.0, 0.9, 0.0), 3.35, 3.35, U.metal(U.GOLD), 14, true)
	var lift: int = ContentUtil.add_part(result, collar, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "lift", Vector3.UP, 1.0, 8.0, 0.0)
	var gimbal: MeshKit = MeshKit.new()
	U.torus(gimbal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 3.7, 0.28, U.metal(U.WARM), 14, 5)
	var tilt: int = ContentUtil.add_part(result, gimbal, Transform3D.IDENTITY, lift, "tilt", Vector3.RIGHT, 0.4, 0.3, 0.0)
	var rotor: MeshKit = MeshKit.new()
	_rotor(rotor)
	J.paint(rotor, U.gloss(CLOUD), U.gloss(IRON), U.metal(U.GOLD), U.gloss(CLOUD_DK))
	var spin: int = ContentUtil.add_part(result, rotor, Transform3D.IDENTITY, tilt, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	for k: int in 4:
		var crown: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = _crown(crown, k)
		J.paint(crown, U.metal(U.GOLD), U.gloss(U.CORAL if k % 2 == 0 else U.SKY), U.gloss(U.VIOLET), U.gloss(IRON))
		var at: Vector3 = arm_dir(k) * ARM_L * cos(ARM_RISE) + Vector3(0.0, arm_rise_y(), 0.0)
		var part: int = ContentUtil.add_part(result, crown, Transform3D(Basis.IDENTITY, at), spin, "spin", Vector3.UP, 1.2 if k % 2 == 0 else -1.2, 0.0, 0.0)
		for s: Transform3D in seats:
			ContentUtil.add_seat(result, part, s)
	# Lightning plays round the crown on his head.
	var bolts: MeshKit = MeshKit.new()
	_head_bolts(bolts)
	ContentUtil.add_part(result, bolts, Transform3D(Basis.IDENTITY, Vector3(0.0, 60.0, 0.0)), -1, "spin", Vector3.UP, 1.1, 0.0, 0.0)
	result.lights = [Vector3(0.0, HEAD_Y + 0.8, 0.0), Vector3(7.0, HEAD_Y - 4.0, 7.0), Vector3(-7.0, HEAD_Y - 4.0, -7.0), Vector3(-14.5, 7.0, -14.5)]
	J.paint(kit, U.gloss(CLOUD), U.gloss(IRON), U.metal(U.GOLD), U.matte(ROCK))
	return ContentUtil.finish(result, kit)


static func arm_rise_y() -> float:
	return ARM_L * sin(ARM_RISE)


# ---------------------------------------------------------------- the throne

static func _dais(kit: MeshKit) -> void:
	var rock: Color = U.matte(ROCK)
	var rock_hi: Color = U.matte(ROCK_HI)
	var warm: Color = U.matte("#B4A38C")
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var start: int = kit.size()
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(20.9, 0.0), Vector2(20.6, 0.7), Vector2(20.0, 1.2)]), 14, rock, false, 0.0, PackedColorArray([rock, rock_hi, warm]))
	kit.jitter_from(start, 0.18, 7)
	J.floor_from(kit, start, 0.0)
	var s2: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(16.8, 0.0), Vector2(16.4, 0.7), Vector2(15.8, 1.3)]), 12, rock_hi, false, 0.0, PackedColorArray([rock_hi, rock, warm]))
	kit.jitter_from(s2, 0.15, 11)
	var s3: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.5, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(11.6, 0.0), Vector2(11.2, 0.6), Vector2(10.6, 1.2)]), 12, rock, false, 0.0, PackedColorArray([rock, warm, rock_hi]))
	kit.jitter_from(s3, 0.12, 13)
	# A flat top with a gold ring and a bulb for every crag.
	U.annulus(kit, 3.72, 6.0, 10.4, U.matte("#6C6785"), 12)
	U.annulus(kit, 3.74, 8.0, 8.3, gold, 24)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.8, 0.0)), 9.4, 14, 0.13, cols)
	# Wide stairs up to the throne, at the front, with lamps.
	for i: int in 5:
		var h: float = 0.74 * float(i + 1)
		kit.block(Vector3(-2.6, 0.0, 20.9 - 2.0 * float(i + 1)), Vector3(2.6, h, 20.9 - 2.0 * float(i)), rock_hi if i % 2 == 0 else warm, 0.06)
	for sx: float in [-3.4, 3.4]:
		U.lamp(kit, Vector3(sx, 0.0, 20.5), 4.4, gold, U.glow(U.WARM))
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)), 20.9, 18, 0.12, cols)
	J.gull(kit, Vector3(-3.4, 4.4, 20.5), 0.4, white, U.matte("#7B8294"))


static func _crags(kit: MeshKit) -> void:
	var rock: Color = U.matte(ROCK)
	var rock_hi: Color = U.matte(ROCK_HI)
	var warm: Color = U.matte("#B4A38C")
	var gold: Color = U.metal(U.GOLD)
	var iron: Color = U.metal(IRON_HI)
	# Four tall crags on the diagonals with a lightning rod each, and smaller
	# rocks about their feet and along the back.
	for k: int in 4:
		var a: float = PI * 0.25 + TAU * float(k) / 4.0
		var c: Vector3 = Vector3(cos(a), 0.0, sin(a)) * 16.2
		J.rock(kit, c + Vector3(0.0, 3.4, 0.0), Vector3(3.6, 4.4, 3.6), rock if k % 2 == 0 else warm, 3 + k)
		J.rock(kit, c + Vector3(0.0, 6.4, 0.0), Vector3(2.4, 3.0, 2.4), rock_hi, 9 + k)
		var side: Vector3 = Vector3(-sin(a), 0.0, cos(a))
		for j: int in 3:
			var ca: float = a + 0.9 * float(j) - 0.9
			var cb: Vector3 = c + Vector3(cos(ca) * 2.6, 2.2 + 0.3 * float(j), sin(ca) * 2.6)
			kit.cylinder(cb, cb + Vector3(0.3 * float(j - 1), 2.6 + 0.6 * float(j % 2), 0.0), 0.42, 0.0, 5, U.glow(U.SKY if j != 1 else U.VIOLET), false)
		var top: Vector3 = c + Vector3(0.0, 8.6, 0.0)
		U.tube(kit, top, top + Vector3(0.0, 6.0, 0.0), 0.28, 0.06, iron, 6, false)
		U.ball(kit, top + Vector3(0.0, 6.2, 0.0), 0.55, U.glow(U.WHITE), 8, 5)
		U.torus(kit, Transform3D(Basis.IDENTITY, top + Vector3(0.0, 4.2, 0.0)), 0.7, 0.1, gold, 10, 4)
		U.flag_pole(kit, top + Vector3(side.x * 1.3, -0.4, side.z * 1.3), 2.6, iron, U.gloss(U.CORAL if k % 2 == 0 else U.SKY), U.matte(U.WHITE), side, 1.5)
	# The glowing arcs between neighbours, kept low, under the crowns.
	for k2: int in 4:
		var a0: float = PI * 0.25 + TAU * float(k2) / 4.0
		var a1: float = a0 + TAU / 4.0
		var p0: Vector3 = Vector3(cos(a0), 0.0, sin(a0)) * 16.2 + Vector3(0.0, 14.6, 0.0)
		var p1: Vector3 = Vector3(cos(a1), 0.0, sin(a1)) * 16.2 + Vector3(0.0, 14.6, 0.0)
		J.bolt(kit, p0.lerp(p1, 0.08), p0.lerp(p1, 0.92), U.glow(U.WHITE), 0.1, 8, 0.9, 71 + k2)
	# Rocks round the back of the throne so all four sides are crowded.
	for i: int in 5:
		var b: float = float(i) * 1.3 + 0.3
		var d: Vector3 = Vector3(cos(b), 0.0, sin(b)) * (8.6 + 0.5 * float(i % 3))
		if absf(wrapf(b - PI * 0.5, -PI, PI)) < 0.5:
			continue
		J.rock(kit, d + Vector3(0.0, 4.2, 0.0), Vector3(1.5 + 0.2 * float(i % 3), 1.4 + 0.5 * float(i % 2), 1.5), rock_hi if i % 2 == 0 else rock, 41 + i)


static func _pillar(kit: MeshKit) -> void:
	var iron: Color = U.gloss(IRON)
	var iron_hi: Color = U.gloss(IRON_HI)
	var gold: Color = U.metal(U.GOLD)
	var cloud: Color = U.matte(CLOUD)
	var cloud_dk: Color = U.matte(CLOUD_DK)
	# A skirt of iron plates, a waist, then the long pillar.
	var base_y: float = 3.7
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, base_y, 0.0)), PackedVector2Array([Vector2(6.0, 0.0), Vector2(5.6, 1.0), Vector2(4.4, 4.0), Vector2(3.4, 8.0), Vector2(3.05, 12.0)]), 12, iron, false, 0.0, PackedColorArray([iron, U.gloss(U.VIOLET)]))
	U.spiral_column(kit, base_y + 12.0, 44.0, 3.05, 2.9, iron, U.glow('#5C6CFF'), 12, 3.2, 0.3)
	for y: float in [6.4, 11.0, 16.0, 21.0, 36.0]:
		var r: float = clampf(lerpf(5.0, 2.9, (y - base_y) / 8.0), 2.9, 5.0) + 0.14
		U.tube(kit, Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.4, 0.0), r, r, gold, 12, true)
	# Rivets round the skirt, glowing vents up the chest.
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 6.2, 0.0)), 4.9, 10, 0.14, cols)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0 + PI / 8.0
		var r2: float = 2.95
		kit.box(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * r2, 17.4, sin(a) * r2)), Vector3(0.18, 2.6, 0.1), U.glow(U.SKY), 0.0)
	# A gold shield with a bolt on each of the four sides of the skirt.
	for k2: int in 4:
		var a2: float = TAU * float(k2) / 4.0 + PI * 0.5
		var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var b: Basis = Basis(Vector3.UP, atan2(out.x, out.z))
		kit.pictogram(Transform3D(b, out * 5.1 + Vector3(0.0, 7.4, 0.0)), 1.35, U.metal(U.GOLD), U.glow(U.WHITE), "bolt", U.gloss(IRON))
	# Cloud skirt puffs round the foot.
	for k3: int in 6:
		var a3: float = TAU * float(k3) / 6.0 + 0.2
		kit.sphere(Vector3(cos(a3) * 6.6, 4.8, sin(a3) * 6.6), 1.5 + 0.2 * float(k3 % 2), cloud if k3 % 2 == 0 else cloud_dk, 8, 4)
	# The neck.
	U.tube(kit, Vector3(0.0, 40.0, 0.0), Vector3(0.0, 46.6, 0.0), 2.9, 2.3, iron, 12, true)
	U.tube(kit, Vector3(0.0, 44.0, 0.0), Vector3(0.0, 44.5, 0.0), 2.6, 2.6, gold, 12, true)


static func _head(kit: MeshKit) -> void:
	var raw: MeshKit = MeshKit.new()
	_head_raw(raw)
	kit.append_kit(raw, Transform3D(Basis.from_scale(Vector3(HEAD_G, HEAD_G, HEAD_G)), Vector3(0.0, HEAD_Y * (1.0 - HEAD_G), 0.0)))
	_shoulders(kit)


## A wide iron yoke under the head with four round pauldrons and glowing seams.
static func _shoulders(kit: MeshKit) -> void:
	var iron: Color = U.gloss(IRON)
	var iron_hi: Color = U.gloss(IRON_HI)
	var gold: Color = U.metal(U.GOLD)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 41.4, 0.0)), PackedVector2Array([Vector2(3.0, 0.0), Vector2(5.8, 0.5), Vector2(6.6, 1.5), Vector2(6.2, 2.6), Vector2(4.6, 3.1)]), 12, iron, false, 0.0, PackedColorArray([iron, iron_hi]))
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 43.0, 0.0)), 6.45, 0.18, U.glow(U.SKY), 16, 4)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		var c: Vector3 = Vector3(cos(a) * 5.6, 43.6, sin(a) * 5.6)
		kit.sphere(c, 2.0, iron_hi if k % 2 == 0 else iron, 8, 4, true, Vector3(1.0, 0.8, 1.0))
		U.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 1.2, 0.0)), 1.1, 0.14, gold, 8, 4)
		kit.cylinder(c + Vector3(0.0, 1.5, 0.0), c + Vector3(0.0, 3.4, 0.0), 0.5, 0.0, 5, U.glow(U.VIOLET), false)


static func _head_raw(kit: MeshKit) -> void:
	var cloud: Color = U.gloss(CLOUD)
	var cloud_dk: Color = U.matte(CLOUD_DK)
	var iron: Color = U.gloss(IRON)
	var gold: Color = U.metal(U.GOLD)
	var coral: Color = U.gloss(U.CORAL)
	var dark: Color = U.matte("#1B1F3E")
	# The head block, wider at the brow, and its iron cap and spiked crown.
	kit.block(Vector3(-3.44, HEAD_Y - 3.75, -3.44), Vector3(3.44, HEAD_Y + 3.25, 3.44), cloud, 0.55, 1)
	kit.block(Vector3(-3.75, HEAD_Y + 2.6, -3.75), Vector3(3.75, HEAD_Y + 3.7, 3.75), iron, 0.25, 1)
	kit.torus(Transform3D(Basis.IDENTITY, Vector3(0.0, HEAD_Y + 3.75, 0.0)), 3.8, 0.25, gold, 8, 4)
	# A thin glowing line along the edge of the crown cap.
	var edge: float = 3.78
	var ey: float = HEAD_Y + 3.72
	for e: int in 4:
		var ea: Vector3 = Vector3(edge, ey, edge)
		var eb: Vector3 = Vector3(-edge, ey, edge)
		var rot: Basis = Basis(Vector3.UP, PI * 0.5 * float(e))
		U.tube(kit, rot * ea, rot * eb, 0.11, 0.11, U.glow(U.SKY), 4, true)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0 + PI * 0.25
		var r: float = 3.7 if k % 2 == 0 else 2.7
		var h: float = 3.9 if k % 2 == 0 else 2.5
		var p: Vector3 = Vector3(cos(a) * r, HEAD_Y + 3.7, sin(a) * r)
		kit.cylinder(p, p + Vector3(0.0, h, 0.0), 0.62, 0.0, 5, iron if k % 2 == 0 else U.gloss(IRON_HI), false)
		if k % 2 == 0:
			U.ball(kit, p + Vector3(0.0, h + 0.1, 0.0), 0.28, U.glow(U.SKY), 6, 4)
	U.tube(kit, Vector3(0.0, HEAD_Y + 3.7, 0.0), Vector3(0.0, HEAD_Y + 9.2, 0.0), 0.5, 0.12, U.glow(U.WHITE), 6, true)
	U.ball(kit, Vector3(0.0, HEAD_Y + 9.4, 0.0), 0.55, U.glow(U.SKY), 8, 5)
	J.gull(kit, Vector3(2.5, HEAD_Y + 4.3, 2.6), 0.8, U.gloss(U.WHITE), U.matte("#7B8294"))
	# A face on each side, each blowing its own wind.
	var face: MeshKit = MeshKit.new()
	for s: float in [-1.0, 1.0]:
		face.sphere(Vector3(s * 1.05, 0.7, 2.7), 0.55, U.glow(U.SKY), 7, 4)
		face.sphere(Vector3(s * 1.05, 0.62, 3.1), 0.25, dark, 5, 3)
		face.box(Transform3D(Basis(Vector3.BACK, -s * 0.38), Vector3(s * 1.1, 1.55, 2.8)), Vector3(0.75, 0.16, 0.2), iron)
		face.sphere(Vector3(s * 1.85, -0.9, 2.45), 1.0, cloud, 8, 4, true, Vector3(1.0, 0.9, 0.8))
		# A wind curl from each cheek.
		for j: int in 2:
			var q0: Vector3 = Vector3(s * (2.7 + 0.5 * float(j)), -0.9 - 0.25 * float(j), 3.0 + 0.5 * float(j))
			var q1: Vector3 = q0 + Vector3(s * 1.1, 0.45, 0.9)
			U.tube(face, q0, q1, 0.09, 0.05, U.glow(U.WHITE), 4, false)
	face.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 3.0)), Vector3(0.38, 0.75, 0.4), cloud_dk)
	face.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, -1.75, 2.85)), 0.55, 0.22, dark, 10, 5)
	face.sphere(Vector3(0.0, -1.75, 2.9), 0.36, U.glow(U.SKY), 6, 3, true, Vector3(1.0, 1.0, 0.4))
	face.sphere(Vector3(0.0, -2.9, 2.2), 1.3, cloud, 8, 4, true, Vector3(1.4, 1.0, 1.0))
	face.sphere(Vector3(0.0, -2.2, 2.9), 0.55, coral, 6, 3, true, Vector3(2.2, 0.5, 0.6))
	for k2: int in 4:
		kit.append_kit(face, Transform3D(Basis(Vector3.UP, TAU * float(k2) / 4.0) * Basis.from_scale(Vector3(HS, HS, HS)), Vector3(0.0, HEAD_Y, 0.0)))


static func _head_bolts(kit: MeshKit) -> void:
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		J.bolt(kit, Vector3(0.0, -1.2 + 0.2 * float(k), 0.0) + out * 0.5, Vector3(0.0, 0.6, 0.0) + out * 3.2, U.glow(U.WHITE), 0.1, 3, 0.4, 81 + k)
		U.ball(kit, Vector3(0.0, 0.6, 0.0) + out * 3.2, 0.2, U.glow(U.SKY), 6, 4)


# ---------------------------------------------------------------- the shoulders and arms

static func _rotor(kit: MeshKit) -> void:
	var cloud: Color = U.matte(CLOUD)
	var cloud_dk: Color = U.matte(CLOUD_DK)
	var gold: Color = U.metal(U.GOLD)
	var iron: Color = U.gloss(IRON)
	# The ball of cloud the arms grow from: nine heaps round a core.
	kit.sphere(Vector3.ZERO, 3.9, cloud, 10, 5)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		var y: float = 1.2 * sin(float(k) * 2.4)
		kit.sphere(Vector3(cos(a) * 3.2, y, sin(a) * 3.2), 1.7, cloud if k % 3 != 0 else cloud_dk, 8, 4)
	U.torus(kit, Transform3D.IDENTITY, 4.2, 0.22, gold, 18, 5)
	for k2: int in 4:
		var d: Vector3 = arm_dir(k2)
		var armk: MeshKit = MeshKit.new()
		_arm(armk, k2)
		kit.append_kit(armk, Transform3D(Basis(Vector3.UP, -TAU * float(k2) / 4.0), Vector3.ZERO))
		# A dark cloud on the arm with rain in curtains hanging beside it.
		var side: Vector3 = Vector3(-d.z, 0.0, d.x)
		var mid: Vector3 = d * 8.2 + Vector3(0.0, 1.55 + 8.2 * ARM_RISE, 0.0)
		J.puff(kit, mid + Vector3(0.0, 1.4, 0.0), 2.9, cloud_dk if k2 % 2 == 0 else cloud, 4)
		for j: int in 10:
			var t: float = 5.6 + float(j) * 0.62
			var lat: float = (1.45 + 0.4 * float(j % 3)) * (1.0 if j % 2 == 0 else -1.0)
			var top: Vector3 = d * t + side * lat + Vector3(0.0, 1.1 + t * ARM_RISE, 0.0)
			var len: float = 4.0 + 1.3 * float((j * 5) % 4)
			var w: Vector3 = d * 0.07
			var rain: Color = U.glow(U.SKY)
			kit.tri_flat(top - w, top + w, top + Vector3(0.0, -len, 0.0), rain, side)
			kit.tri_flat(top - w, top + w, top + Vector3(0.0, -len, 0.0), rain, -side)
		U.bulb(kit, d * 3.6 + Vector3(0.0, 0.9, 0.0), 0.2, U.glow(U.WHITE))


static func _arm(kit: MeshKit, k: int) -> void:
	# Built along local +X rising at ARM_RISE, then turned into place.
	var iron: Color = U.gloss(IRON)
	var iron_hi: Color = U.gloss(IRON_HI)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var up: Vector3 = Vector3(-sin(ARM_RISE), cos(ARM_RISE), 0.0)
	var fwd: Vector3 = Vector3(cos(ARM_RISE), sin(ARM_RISE), 0.0)
	var b: Basis = Basis(Vector3.BACK, ARM_RISE)
	kit.box(Transform3D(b, fwd * 5.2), Vector3(3.4, 0.62, 0.78), iron)
	kit.box(Transform3D(b, fwd * 11.2), Vector3(4.8, 0.5, 0.62), iron_hi)
	for t: float in [3.6, 8.2, 12.6]:
		U.tube(kit, fwd * (t - 0.18), fwd * (t + 0.18), 0.95, 0.95, gold, 8, true)
	# A lower chord and diagonals, so the arm is a girder.
	var lo: float = -1.25
	U.tube(kit, fwd * 4.4 + up * lo, fwd * 13.4 + up * (lo * 0.7), 0.09, 0.09, steel, 4, false)
	for i: int in 6:
		var t0: float = 4.4 + float(i) * 1.5
		var t1: float = t0 + 1.5
		var y0: float = lo if i % 2 == 0 else -0.5
		var y1: float = -0.5 if i % 2 == 0 else lo
		U.tube(kit, fwd * t0 + up * y0, fwd * t1 + up * y1, 0.06, 0.06, steel, 4, false)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_row(kit, fwd * 4.6 + up * -0.7, fwd * 14.0 + up * -0.6, 5, 0.13, cols)
	# The fist: a gold ball with four knuckles.
	var tip: Vector3 = fwd * ARM_L
	kit.sphere(tip, 1.1, gold, 8, 4)
	for j: int in 4:
		var a: float = TAU * float(j) / 4.0
		kit.sphere(tip + Vector3(0.5 + 0.3 * cos(a), 0.55 * sin(a), 0.0), 0.34, gold, 5, 3)


## One crown that hangs below a fist: the middle of its top is the origin.
static func _crown(kit: MeshKit, k: int) -> Array[Transform3D]:
	var gold: Color = U.metal(U.GOLD)
	var iron: Color = U.gloss(IRON)
	var cora: Color = U.gloss(U.CORAL if k % 2 == 0 else U.SKY)
	var white: Color = U.gloss(U.WHITE)
	var vio: Color = U.gloss(U.VIOLET)
	# The hanger and the base plate with sectors.
	U.tube(kit, Vector3.ZERO, Vector3(0.0, -HANG + 0.5, 0.0), 0.5, 0.42, gold, 8, true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -HANG - 0.55), Vector2(2.3, -HANG - 0.45), Vector2(4.2, -HANG - 0.1), Vector2(4.8, -HANG + 0.25), Vector2(4.55, -HANG + 0.3), Vector2(0.4, -HANG + 0.3)]), 12, iron, true, 0.0, PackedColorArray([iron, U.gloss(IRON_HI)]), 40.0)
	U.sectors(kit, -HANG + 0.31, 0.8, 4.5, cora, U.tone(cora, 0.5), 12)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -HANG + 0.25, 0.0)), 4.75, 0.13, gold, 16, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -HANG - 0.2, 0.0)), 3.75, 0.1, U.glow(U.SKY), 16, 4)
	# The crown itself over the riders' heads: a ring with ten spikes and five
	# arches that meet on the hanger.
	var ring_y: float = -2.3
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, ring_y, 0.0)), 4.2, 0.3, gold, 14, 4)
	var rim: Array[Color] = [U.glow(U.WHITE), U.glow(U.SKY if k % 2 == 0 else U.PINK)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, ring_y + 0.35, 0.0)), 4.2, 10, 0.14, rim)
	for j: int in 10:
		var a: float = TAU * float(j) / 10.0 + 0.15
		var p: Vector3 = Vector3(cos(a) * 4.2, ring_y + 0.1, sin(a) * 4.2)
		kit.cylinder(p, p + Vector3(0.0, 1.4 if j % 2 == 0 else 1.0, 0.0), 0.3, 0.0, 5, gold, false)
		if j % 2 == 0:
			U.ball(kit, p + Vector3(0.0, 1.55, 0.0), 0.2, U.glow(U.WHITE if k % 2 == 0 else U.PINK), 6, 4)
	for j2: int in 4:
		var a2: float = TAU * float(j2) / 4.0 + 0.5
		var prev: Vector3 = Vector3(cos(a2) * 4.2, ring_y, sin(a2) * 4.2)
		for i: int in range(1, 4):
			var t: float = float(i) / 3.0
			var r: float = 4.2 * cos(t * PI * 0.5)
			var h: float = ring_y + (-0.5 - ring_y) * sin(t * PI * 0.5)
			var q: Vector3 = Vector3(cos(a2) * r, h, sin(a2) * r)
			U.tube(kit, prev, q, 0.12, 0.12, gold, 4, false)
			prev = q
	U.ball(kit, Vector3(0.0, -0.55, 0.0), 0.5, U.glow(U.WHITE), 8, 5)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -HANG - 0.1, 0.0)), 4.8, 8, 0.12, cols)
	# Sixteen seats facing out.
	var seats: Array[Transform3D] = []
	for i2: int in 16:
		var a3: float = TAU * float(i2) / 16.0
		var out: Vector3 = Vector3(cos(a3), 0.0, sin(a3))
		var frame: Transform3D = Transform3D(ContentUtil.yaw_forward(out), out * 3.55 + Vector3(0.0, -HANG + 1.15, 0.0))
		J.seat(kit, frame, white if i2 % 2 == 0 else vio, gold, 0.5)
		seats.append(frame)
	return seats
