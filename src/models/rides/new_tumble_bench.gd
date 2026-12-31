# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Tumble Bench, 5 by 3 tiles, 14 m. A long bench with 28 seats, back to back,
## hangs between two carved totem arms on an axle held by two tall totem
## towers. It turns over and over, while fountains shoot up in the pools
## below. The arms are carved too, so faces wheel past as it turns. Red, blue,
## sun yellow and teal, with white and orange.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_f.gd")

const HUB_Y: float = 7.4
const ARM: float = 4.8
const TOWER_X: float = 8.0
const ARM_X: float = 5.6
const DOCK_H: float = 1.1


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var red: Color = U.gloss(U.RED)
	var royal: Color = U.gloss(U.ROYAL)
	var sun: Color = U.gloss(U.SUN)
	var teal: Color = U.gloss(U.TEAL)
	var white: Color = U.gloss(U.WHITE)
	var orange: Color = U.gloss(U.ORANGE)
	var navy: Color = U.matte(U.NAVY)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	var deck: float = _court(kit, U.matte(U.WARM), teal, red, gold, bulbs)
	var cols: Array[Color] = [red, royal, sun, teal, white, orange]
	for sx: float in [-1.0, 1.0]:
		_tower(kit, deck, sx, cols, navy, gold, steel, bulbs, white, orange, sun)
	_dock(kit, deck, sun, white, royal, steel, gold, bulbs)
	# The bench and its two totem arms turn about the X axis.
	var spin: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = _bench(spin, deck, cols, navy, gold, steel, sun, white, royal, orange, bulbs)
	var b_i: int = ContentUtil.add_part(result, spin, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3.RIGHT, 0.75, 0.0, 0.0)
	for xf: Transform3D in seats:
		ContentUtil.add_seat(result, b_i, xf)
	# Fountains: a pool each, a jet that rises and falls.
	var jets: Array[Vector3] = [Vector3(-5.2, 0.0, 4.3), Vector3(5.2, 0.0, 4.3), Vector3(-5.2, 0.0, -4.8), Vector3(5.2, 0.0, -4.8), Vector3(0.0, 0.0, -4.8)]
	var water: Color = Color(U.lin(U.SKY).r, U.lin(U.SKY).g, U.lin(U.SKY).b, 0.0)
	for k: int in jets.size():
		_pool(kit, deck, jets[k], teal, white, water)
		var jet: MeshKit = MeshKit.new()
		jet.cylinder(Vector3.ZERO, Vector3(0.0, 1.8, 0.0), 0.14, 0.06, 6, water, false, true)
		jet.cylinder(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 2.1, 0.0), 0.3, 0.0, 6, water, false, true)
		for j: int in 4:
			var a: float = TAU * float(j) / 4.0 + float(k)
			jet.sphere(Vector3(cos(a) * 0.35, 1.2 + 0.2 * float(j % 2), sin(a) * 0.35), 0.1, water, 5, 3, true)
		jet.transform_from(0, Transform3D(Basis.from_scale(Vector3(2.0, 1.3, 2.0)), Vector3.ZERO))
		ContentUtil.add_part(result, jet, Transform3D(Basis.IDENTITY, jets[k] + Vector3(0.0, deck + 0.35, 0.0)), -1, "bob", Vector3.UP, 0.8 + 0.13 * float(k), 0.5, 0.2 * float(k))
	# The thunderbird's wings flap on the left tower.
	for s2: float in [-1.0, 1.0]:
		var wing: MeshKit = MeshKit.new()
		_wing(wing, s2, red, orange, sun, navy)
		ContentUtil.add_part(result, wing, Transform3D(Basis.IDENTITY, Vector3(-TOWER_X, deck + 16.7, 0.0)), -1, "swing", Vector3(-s2, 0.0, 0.0), 0.6, 0.3, 0.0)
	result.lights = [Vector3(-TOWER_X, deck + 18.0, 0.0), Vector3(TOWER_X, deck + 18.0, 0.0), Vector3(0.0, HUB_Y + 1.0, 0.0)]
	var own: Array[Color] = [red, royal, sun, teal]
	N.paint(kit, own)
	N.paint(spin, own)
	return ContentUtil.finish(result, kit)


# The bench, around the axle: axle, two totem arms, the deck, back to back
# rows of seats and a chest bar. Returns the seat anchors.
static func _bench(kit: MeshKit, deck: float, cols: Array[Color], navy: Color, gold: Color, steel: Color, sun: Color, white: Color, royal: Color, orange: Color, bulbs: Array[Color]) -> Array[Transform3D]:
	U.tube(kit, Vector3(-TOWER_X + 0.9, 0.0, 0.0), Vector3(TOWER_X - 0.9, 0.0, 0.0), 0.34, 0.34, steel, 10, true)
	for s: float in [-1.0, 1.0]:
		var ax: float = s * ARM_X
		# The arm: four carved blocks down from the axle.
		var y: float = -0.35
		for i: int in 3:
			var c: Color = cols[(i * 2 + (0 if s < 0.0 else 1)) % cols.size()]
			kit.block(Vector3(ax - 0.5, y - 1.5, -0.5), Vector3(ax + 0.5, y, 0.5), c, 0.08, 1)
			for dirv: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
				_face(kit, Vector3(ax, y - 0.78, 0.0) + dirv * 0.5, dirv, 0.42, i, cols[(i * 2 + 3) % cols.size()], navy, white, orange)
			y -= 1.5
		U.ball(kit, Vector3(ax, 0.0, 0.0), 0.6, gold, 10, 6)
		U.tube(kit, Vector3(ax + s * 0.4, 0.0, 0.0), Vector3(s * (TOWER_X - 0.9), 0.0, 0.0), 0.36, 0.36, steel, 10, true)
		U.tube(kit, Vector3(s * (ARM_X + 0.55), 0.0, 0.0), Vector3(s * (ARM_X + 0.7), 0.0, 0.0), 0.62, 0.62, gold, 12, true)
	# The deck.
	var dy: float = -ARM
	kit.block(Vector3(-ARM_X + 0.5, dy - 0.35, -2.4), Vector3(ARM_X - 0.5, dy + 0.05, 2.4), royal, 0.1, 1)
	kit.block(Vector3(-ARM_X + 0.55, dy + 0.05, -2.3), Vector3(ARM_X - 0.55, dy + 0.1, 2.3), U.tone(royal, 0.35), 0.0)
	kit.block(Vector3(-ARM_X + 0.5, dy - 0.55, -2.55), Vector3(ARM_X - 0.5, dy - 0.3, 2.55), sun, 0.08, 1)
	U.bulb_row(kit, Vector3(-ARM_X + 0.7, dy - 0.45, 2.6), Vector3(ARM_X - 0.7, dy - 0.45, 2.6), 11, 0.13, bulbs)
	U.bulb_row(kit, Vector3(-ARM_X + 0.7, dy - 0.45, -2.6), Vector3(ARM_X - 0.7, dy - 0.45, -2.6), 11, 0.13, bulbs)
	# Spine between the two rows, with a stripe.
	kit.block(Vector3(-ARM_X + 0.5, dy + 0.1, -0.2), Vector3(ARM_X - 0.5, dy + 1.45, 0.2), white, 0.05, 1)
	kit.block(Vector3(-ARM_X + 0.5, dy + 1.45, -0.28), Vector3(ARM_X - 0.5, dy + 1.62, 0.28), orange, 0.04, 1)
	var out: Array[Transform3D] = []
	for dirz: float in [1.0, -1.0]:
		for k: int in 14:
			var x: float = (float(k) - 6.5) * 0.72
			var xf: Transform3D = N.seat_at(Vector3(x, dy + 0.1 + 0.62, dirz * 0.72), Vector3(0.0, 0.0, dirz))
			N.stool(kit, xf, sun if k % 2 == 0 else white, steel, steel, 0.62, 0.44)
			out.append(xf)
		# A chest bar along each row, on posts.
		var bz: float = dirz * 1.28
		U.tube(kit, Vector3(-ARM_X + 0.6, dy + 1.0, bz), Vector3(ARM_X - 0.6, dy + 1.0, bz), 0.07, 0.07, gold, 6, true)
		for px: float in [-ARM_X + 0.6, -1.2, 1.2, ARM_X - 0.6]:
			U.tube(kit, Vector3(px, dy + 0.1, bz), Vector3(px, dy + 1.0, bz), 0.06, 0.06, steel, 5, false)
	return out


# A carved face on a block side. center is on the block surface, out is the
# way the face looks. kind picks bear, eagle or frog features.
static func _face(kit: MeshKit, center: Vector3, out: Vector3, size: float, kind: int, accent: Color, navy: Color, white: Color, orange: Color) -> void:
	var right: Vector3 = Vector3.UP.cross(out).normalized()
	var xf: Transform3D = Transform3D(Basis(right, Vector3.UP, out), center)
	var s: float = size
	for e: float in [-1.0, 1.0]:
		U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(e * s * 0.55, s * 0.22, s * 0.03)), Vector3(s * 0.26, s * 0.2, s * 0.04), white)
		U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(e * s * 0.55, s * 0.2, s * 0.08)), Vector3(s * 0.11, s * 0.13, s * 0.03), navy)
	match kind:
		0:
			# Bear: a round muzzle, a dark nose, ears.
			kit.sphere(xf * Vector3(0.0, -s * 0.12, s * 0.12), s * 0.3, accent, 7, 4, true, Vector3(1.2, 0.8, 0.7))
			U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -s * 0.0, s * 0.25)), Vector3(s * 0.12, s * 0.07, s * 0.05), navy)
			for e2: float in [-1.0, 1.0]:
				kit.sphere(xf * Vector3(e2 * s * 0.8, s * 0.82, 0.0), s * 0.2, accent, 6, 4, true)
		1:
			# Eagle: a hooked beak pointing down.
			N.fang(kit, xf * Vector3(0.0, s * 0.02, s * 0.06), xf.basis * Vector3(0.0, -0.9, 0.55), s * 0.24, s * 0.62, orange, 5)
			U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -s * 0.5, s * 0.04)), Vector3(s * 0.5, s * 0.05, s * 0.04), accent)
		_:
			# Frog: a wide grin of teeth.
			U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -s * 0.28, s * 0.04)), Vector3(s * 0.62, s * 0.12, s * 0.04), navy)
			for q: int in 4:
				U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3((float(q) - 1.5) * s * 0.28, -s * 0.2, s * 0.08)), Vector3(s * 0.06, s * 0.07, s * 0.03), white)


# A totem tower on one side: carved blocks, then a bird (left) or a sun
# (right) on top. The inside face holds the axle.
static func _tower(kit: MeshKit, deck: float, sx: float, cols: Array[Color], navy: Color, gold: Color, steel: Color, bulbs: Array[Color], white: Color, orange: Color, sun: Color) -> void:
	var x0: float = sx * TOWER_X
	kit.block(Vector3(x0 - 1.7, deck, -1.7), Vector3(x0 + 1.7, deck + 1.0, 1.7), U.gloss(U.NAVY), 0.1, 1)
	U.bulb_row(kit, Vector3(x0 - 1.5, deck + 0.8, 1.76), Vector3(x0 + 1.5, deck + 0.8, 1.76), 5, 0.07, bulbs)
	var y: float = deck + 1.0
	for i: int in 8:
		var c: Color = cols[(i + (0 if sx < 0.0 else 2)) % cols.size()]
		var accent: Color = cols[(i + 3) % cols.size()]
		kit.block(Vector3(x0 - 1.1, y, -1.1), Vector3(x0 + 1.1, y + 1.9, 1.1), c, 0.1, 1)
		U.tube(kit, Vector3(x0, y + 1.82, 0.0), Vector3(x0, y + 1.98, 0.0), 1.32, 1.28, gold, 4, true)
		if i % 2 == 1:
			for dirv: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
				_face(kit, Vector3(x0, y + 0.95, 0.0) + dirv * 1.1, dirv, 1.3, (i + (0 if sx < 0.0 else 1)) % 3, accent, navy, white, orange)
		else:
			for dirv2: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
				var sd: Vector3 = Vector3.UP.cross(dirv2)
				U.bx(kit, Transform3D(Basis(sd, Vector3.UP, dirv2), Vector3(x0, y + 0.95, 0.0) + dirv2 * 1.1), Vector3(0.85, 0.16, 0.05), accent)
				U.bx(kit, Transform3D(Basis(sd, Vector3.UP, dirv2), Vector3(x0, y + 0.55, 0.0) + dirv2 * 1.1), Vector3(0.55, 0.1, 0.05), white)
		y += 1.9
	# The axle housing on the inside face.
	U.tube(kit, Vector3(x0 - sx * 1.1, HUB_Y, 0.0), Vector3(x0 - sx * 1.35, HUB_Y, 0.0), 0.95, 0.95, gold, 14, true)
	if sx < 0.0:
		# Thunderbird: body, head and beak on top (the wings are parts).
		var top: float = y + 0.0
		U.ball(kit, Vector3(x0, top + 0.55, 0.0), 0.95, U.gloss(U.RED), 10, 6, Vector3(1.0, 0.9, 1.1))
		U.ball(kit, Vector3(x0, top + 1.45, 0.45), 0.65, U.gloss(U.WHITE), 10, 6)
		N.fang(kit, Vector3(x0, top + 1.38, 0.9), Vector3(0.0, -0.35, 1.0), 0.28, 0.85, orange, 5)
		for e: float in [-1.0, 1.0]:
			U.ball(kit, Vector3(x0 + e * 0.3, top + 1.62, 0.95), 0.12, U.glow(U.SUN), 5, 4)
		kit.tri_flat(Vector3(x0, top + 1.0, -0.7), Vector3(x0, top + 0.3, -0.9), Vector3(x0, top + 0.1, -2.1), cols[2], Vector3.RIGHT)
		kit.tri_flat(Vector3(x0, top + 1.0, -0.7), Vector3(x0, top + 0.3, -0.9), Vector3(x0, top + 0.1, -2.1), cols[2], Vector3.LEFT)
	else:
		# A sun: a glowing ball with rays in every direction.
		var c2: Vector3 = Vector3(x0, y + 0.95, 0.0)
		U.ball(kit, c2, 0.95, U.glow(U.SUN), 12, 8)
		for i2: int in 12:
			var a: float = TAU * float(i2) / 12.0
			N.fang(kit, c2 + Vector3(cos(a), 0.0, sin(a)) * 0.9, Vector3(cos(a), 0.0, sin(a)), 0.28, 0.9, U.gloss(U.ORANGE), 5)
		for i3: int in 6:
			var a2: float = TAU * float(i3) / 6.0 + 0.3
			var d: Vector3 = Vector3(cos(a2) * 0.6, 0.8, sin(a2) * 0.6).normalized()
			N.fang(kit, c2 + d * 0.85, d, 0.22, 0.75, U.gloss(U.GOLD), 5)


# A wing of the thunderbird, reaching out along X (side) and a little up.
static func _wing(kit: MeshKit, side: float, red: Color, orange: Color, sun: Color, navy: Color) -> void:
	var base: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.2, 1.0), Vector2(2.6, 2.2), Vector2(3.8, 2.4), Vector2(3.2, 1.5), Vector2(4.4, 1.2), Vector2(3.4, 0.4), Vector2(4.0, -0.4), Vector2(2.4, -0.6), Vector2(0.0, -0.5)])
	var pts: PackedVector2Array = PackedVector2Array()
	for p0: Vector2 in base:
		pts.append(Vector2(p0.x * side * 1.25, p0.y * 1.25))
	U.plate(kit, pts, 0.14, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), red)
	var inner: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		inner.append(Vector2(p.x * 0.62, p.y * 0.55 + 0.08))
	U.plate(kit, inner, 0.2, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), sun)
	U.plate(kit, pts, 0.09, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), orange)


static func _pool(kit: MeshKit, deck: float, p: Vector3, teal: Color, white: Color, water: Color) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(p.x, deck, p.z)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.15, 0.0), Vector2(1.15, 0.42), Vector2(0.95, 0.42), Vector2(0.95, 0.3), Vector2(0.0, 0.3)]), 12, teal, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(p.x, deck + 0.42, p.z)), 1.05, 0.08, white, 12, 4)


# The boarding dock under the bench, with steps and rails.
static func _dock(kit: MeshKit, deck: float, sun: Color, white: Color, royal: Color, steel: Color, gold: Color, bulbs: Array[Color]) -> void:
	var top: float = deck + DOCK_H
	kit.block(Vector3(-6.1, deck, -3.1), Vector3(6.1, top, 3.1), white, 0.1, 1)
	for i: int in 8:
		var x0: float = -5.9 + float(i) * 1.475
		kit.block(Vector3(x0, top, -2.9), Vector3(x0 + 1.475, top + 0.02, 2.9), sun if i % 2 == 0 else U.tone(sun, 0.55), 0.0)
	U.bulb_row(kit, Vector3(-6.0, deck + 0.8, 3.14), Vector3(6.0, deck + 0.8, 3.14), 11, 0.08, bulbs)
	U.stairs(kit, Vector3(0.0, deck, 5.7), 0.0, 3.0, 4, 0.275, 0.65, sun, white)
	U.railing(kit, Vector3(-5.9, top, -2.9), Vector3(-5.9, top, 2.9), 0.9, white, royal, 1.2)
	U.railing(kit, Vector3(5.9, top, -2.9), Vector3(5.9, top, 2.9), 0.9, white, royal, 1.2)
	U.railing(kit, Vector3(-5.9, top, -2.9), Vector3(5.9, top, -2.9), 0.9, white, royal, 1.2)
	U.sign_board(kit, Vector3(0.0, 1.1, -5.25), 0.0, 3.2, 0.8, U.matte(U.NAVY), gold, bulbs[0], steel)


# A stone temple court: a dark base slab, tiles in two sandstone tones, a lower
# wall along three sides with a corner pillar and a lamp on each, and low
# steps at the front.
static func _court(kit: MeshKit, sand: Color, teal: Color, red: Color, gold: Color, bulbs: Array[Color]) -> float:
	var hx: float = 9.7
	var hz: float = 5.7
	var s1: Color = U.tone(sand, -0.35)
	var s2: Color = U.tone(sand, -0.2)
	kit.block(Vector3(-hx, 0.0, -hz), Vector3(hx, 0.3, hz), U.tone(sand, -0.55), 0.12, 1)
	var nx: int = 10
	var nz: int = 6
	for i: int in nx:
		for j: int in nz:
			var x0: float = -hx + 0.3 + (hx * 2.0 - 0.6) * float(i) / float(nx)
			var z0: float = -hz + 0.3 + (hz * 2.0 - 0.6) * float(j) / float(nz)
			kit.block(Vector3(x0 + 0.04, 0.3, z0 + 0.04), Vector3(x0 + (hx * 2.0 - 0.6) / float(nx) - 0.04, 0.42, z0 + (hz * 2.0 - 0.6) / float(nz) - 0.04), s1 if (i + j) % 2 == 0 else s2, 0.0)
	# A band of teal and red through the middle, in a zigzag of small blocks.
	for k: int in 18:
		var xk: float = -hx + 0.9 + 1.0 * float(k)
		kit.block(Vector3(xk, 0.42, -0.2), Vector3(xk + 0.8, 0.46, 0.2), teal if k % 2 == 0 else red, 0.0)
	# Wall along the back and the two sides, with a gap for the sides near the front.
	var wall: Color = U.tone(sand, -0.1)
	kit.block(Vector3(-hx + 0.1, 0.42, -hz + 0.1), Vector3(hx - 0.1, 1.1, -hz + 0.55), wall, 0.05, 1)
	for sx: float in [-1.0, 1.0]:
		kit.block(Vector3(sx * (hx - 0.55) - 0.0, 0.42, -hz + 0.1), Vector3(sx * (hx - 0.1), 1.1, 1.6), wall, 0.05, 1)
		kit.block(Vector3(sx * (hx - 0.9) - 0.5, 0.42, hz - 1.2), Vector3(sx * (hx - 0.9) + 0.5, 2.2, hz - 0.2), wall, 0.06, 1)
		U.bulb(kit, Vector3(sx * (hx - 0.9), 2.45, hz - 0.7), 0.28, U.glow(U.ORANGE))
		U.ball(kit, Vector3(sx * (hx - 0.9), 2.45, hz - 0.7), 0.4, gold, 8, 5, Vector3(1.0, 0.5, 1.0))
	for q: int in 14:
		var bx: float = -hx + 0.6 + (hx * 2.0 - 1.2) * float(q) / 13.0
		U.bulb(kit, Vector3(bx, 1.15, -hz + 0.3), 0.1, bulbs[q % 2])
	U.bulb_row(kit, Vector3(-hx + 0.3, 0.2, hz + 0.02), Vector3(hx - 0.3, 0.2, hz + 0.02), 16, 0.09, bulbs)
	return 0.42
