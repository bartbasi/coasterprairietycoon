# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Free fall tower: a striped lighthouse on a rocky islet. A ring of 16 seats
## climbs the lighthouse between three guide columns, waits under the lamp
## room, then drops. A beam turns in the lantern. Paint slots: Tower violet,
## Seats magenta, Trim gold, Base pale lavender. 3 by 3 tiles.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_i.gd")
const H: float = 28.0
const R0: float = 2.2
const R1: float = 1.75


static func _radius(y: float) -> float:
	return lerpf(R0, R1, clampf((y - 1.2) / H, 0.0, 1.0))


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var deck: float = _islet(kit)
	_tower(kit, deck)
	var top: float = _lantern(kit, deck)
	_guides(kit, deck, top)
	_shore(kit, deck)
	result.lights = [Vector3(0.0, top + 2.0, 0.0), Vector3(0.0, 1.5, 4.5)]
	# The seat ring.
	var violet: Color = U.gloss(U.VIOLET)
	var magenta: Color = U.gloss(U.MAGENTA)
	var white: Color = U.gloss(U.WHITE)
	var steel: Color = U.metal(U.WARM)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	var car: MeshKit = MeshKit.new()
	U.annulus(car, 0.0, 2.35, 4.0, U.gloss(U.MINT), 20)
	U.annulus(car, -0.14, 2.35, 4.0, white, 20)
	U.wall(car, -0.14, 0.0, 4.0, white, 20)
	U.wall(car, -0.14, 0.0, 2.35, white, 20)
	U.torus(car, Transform3D(Basis.IDENTITY, Vector3.ZERO), 4.0, 0.14, magenta, 20, 6)
	U.torus(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.1, 0.0)), 3.0, 0.08, steel, 20, 5)
	U.bulb_circle(car, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 4.16, 18, 0.08, cols)
	var seat_xf: Array[Transform3D] = []
	for i: int in 16:
		var a2: float = TAU * float(i) / 16.0
		var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var yaw: Basis = ContentUtil.yaw_forward(out)
		var at: Vector3 = out * 3.3 + Vector3(0.0, 0.62, 0.0)
		U.seat(car, Transform3D(yaw, at), violet if i % 2 == 0 else magenta, steel, 0.5)
		U.tube(car, out * 3.0, out * 3.0 + Vector3(0.0, 2.1, 0.0), 0.04, 0.04, steel, 4, false)
		seat_xf.append(Transform3D(yaw, at))
	var part: int = ContentUtil.add_part(result, car, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0, 0.0)), -1, "drop", Vector3.UP, 0.25, H - 8.0, 0.0)
	for s: Transform3D in seat_xf:
		ContentUtil.add_seat(result, part, s)
	# The beam in the lantern: two wedges of light that turn.
	var bm: MeshKit = MeshKit.new()
	for sgn: float in [-1.0, 1.0]:
		var wedge: PackedVector2Array = PackedVector2Array([Vector2(sgn * 0.5, -0.25), Vector2(sgn * 5.6, -1.0), Vector2(sgn * 5.6, 1.0), Vector2(sgn * 0.5, 0.3)])
		bm.extrude(wedge, -0.12, 0.12, U.glow(U.SUN), Transform3D.IDENTITY, true)
	U.ball(bm, Vector3.ZERO, 0.55, U.glow(U.WHITE), 9, 6)
	ContentUtil.add_part(result, bm, Transform3D(Basis.IDENTITY, Vector3(0.0, top - 1.4, 0.0)), -1, "spin", Vector3.UP, 0.7, 0.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 1.0
	# Buoys, a small boat and gulls.
	var by: MeshKit = MeshKit.new()
	for q: int in 3:
		var bp: Vector3 = Vector3(cos(0.6 + 1.1 * float(q)) * 6.0, 0.0, sin(0.6 + 1.1 * float(q)) * 6.0)
		U.tube(by, bp + Vector3(0.0, 0.0, 0.0), bp + Vector3(0.0, 0.6, 0.0), 0.3, 0.2, U.gloss(U.RED) if q % 2 == 0 else white, 8, true)
		U.ball(by, bp + Vector3(0.0, 0.9, 0.0), 0.2, U.glow(U.SUN), 7, 4)
	ContentUtil.add_part(result, by, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), -1, "bob", Vector3.UP, 0.35, 0.18, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 1.0
	var bt: MeshKit = MeshKit.new()
	_boat(bt)
	ContentUtil.add_part(result, bt, Transform3D(Basis.IDENTITY, Vector3(-4.2, 0.3, 4.2)), -1, "swing", Vector3.BACK, 0.22, 0.06, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 1.0
	var gk: MeshKit = MeshKit.new()
	for q2: int in 3:
		var ga: float = TAU * float(q2) / 3.0
		var gp: Vector3 = Vector3(cos(ga) * 6.4, 18.0 + 3.0 * sin(float(q2) * 2.1), sin(ga) * 6.4)
		var tang: Vector3 = Vector3(-sin(ga), 0.0, cos(ga))
		for sw: float in [-1.0, 1.0]:
			gk.tri_flat(gp, gp + tang * 0.3 + Vector3(0.0, 0.25, 0.0) + Vector3(cos(ga), 0.0, sin(ga)) * sw * 0.9, gp - tang * 0.3 + Vector3(cos(ga), 0.0, sin(ga)) * sw * 0.9, white, Vector3.UP)
			gk.tri_flat(gp, gp - tang * 0.3 + Vector3(cos(ga), 0.0, sin(ga)) * sw * 0.9, gp + tang * 0.3 + Vector3(0.0, 0.25, 0.0) + Vector3(cos(ga), 0.0, sin(ga)) * sw * 0.9, white, Vector3.DOWN)
		U.ball(gk, gp, 0.2, white, 6, 4, Vector3(1.0, 0.8, 1.6))
	ContentUtil.add_part(result, gk, Transform3D.IDENTITY, -1, "spin", Vector3.UP, 0.12, 0.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 1.0
	return ContentUtil.finish(result, kit)


static func _boat(kit: MeshKit) -> void:
	var hull: PackedVector2Array = PackedVector2Array([Vector2(-1.4, 0.0), Vector2(-0.9, -0.55), Vector2(0.9, -0.55), Vector2(1.5, 0.0), Vector2(0.9, 0.5), Vector2(-0.9, 0.5)])
	kit.extrude(hull, 0.0, 0.5, U.gloss(U.MAGENTA), Transform3D.IDENTITY, true)
	kit.extrude(hull, 0.5, 0.58, U.gloss(U.GOLD), Transform3D.IDENTITY, true)
	U.tube(kit, Vector3(0.0, 0.5, 0.0), Vector3(0.0, 3.0, 0.0), 0.06, 0.05, U.metal(U.WARM), 5, true)
	kit.tri_flat(Vector3(0.1, 0.8, 0.0), Vector3(0.1, 2.8, 0.0), Vector3(1.3, 0.8, 0.0), U.gloss(U.WHITE), Vector3(0.0, 0.0, 1.0))
	kit.tri_flat(Vector3(0.1, 0.8, 0.0), Vector3(0.1, 2.8, 0.0), Vector3(1.3, 0.8, 0.0), U.gloss(U.WHITE), Vector3(0.0, 0.0, -1.0))
	U.ball(kit, Vector3(0.0, 3.05, 0.0), 0.12, U.glow(U.SUN), 6, 4)
	U.ball(kit, Vector3(-1.3, 0.7, 0.0), 0.12, U.glow(U.RED), 6, 4)


# The islet: sea, a pale rock plate, a ring of boulders and a dock at the front.
static func _islet(kit: MeshKit) -> float:
	var rock: Color = U.gloss("#D8D0F5")
	var sea: Color = ModelStyle.flow(U.lin("#1AA9D6"))
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.22), Vector2(6.7, 0.22), Vector2(6.7, 0.0), Vector2(0.0, 0.0)]), 24, sea, false)
	for k: int in 3:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.26, 0.0)), 5.7 + 0.45 * float(k), 0.05, U.gloss(U.WHITE), 24, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.0)), 6.7, 0.18, U.gloss("#3FB2E8"), 24, 4)
	# The rock plate under the lighthouse, with steps cut into it.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 1.35), Vector2(2.9, 1.35), Vector2(3.5, 1.0), Vector2(4.1, 0.55), Vector2(4.5, 0.2), Vector2(0.0, 0.2)]), 14, rock, true, 0.0, PackedColorArray(), 40.0)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.35, 0.0)), 2.85, 0.1, U.metal(U.GOLD), 14, 4)
	# Boulders round the back and the sides, leaving the front free.
	var ang: float = 0.0
	for i: int in 13:
		ang = PI * 0.5 + 0.7 + (TAU - 1.4) * float(i) / 12.0
		var r: float = 5.5 + 0.35 * sin(float(i) * 2.7)
		var big: float = 0.8 + 0.28 * sin(float(i) * 1.9 + 1.0)
		N.rock(kit, Vector3(cos(ang) * r, 0.35 + big * 0.35, sin(ang) * r), big, Vector3(1.1, 0.85, 1.0), rock if i % 3 != 1 else U.tone(rock, -0.12), 17 + i, 0.2)
	return 1.35


static func _tower(kit: MeshKit, deck: float) -> void:
	var violet: Color = U.gloss(U.VIOLET)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	# A footing ring, then the striped body.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, deck - 0.1, 0.0)), PackedVector2Array([Vector2(2.7, 0.0), Vector2(2.7, 0.3), Vector2(2.3, 0.6), Vector2(2.25, 1.0)]), 14, U.tone(violet, -0.15), true)
	U.spiral_column(kit, deck + 0.6, deck + H, R0, R1, violet, white, 12, 1.4, 0.35)
	for yy: float in [6.0, 12.0, 18.0, 24.0]:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + yy, 0.0)), _radius(deck + yy) + 0.05, 0.1, gold, 14, 4)
	# Door and arched windows climbing the body on the +Z side; a glow strip under each.
	var door: Vector3 = Vector3(0.0, deck + 1.0, R0 - 0.1)
	kit.box(Transform3D(Basis.IDENTITY, door + Vector3(0.0, 0.7, 0.0)), Vector3(0.6, 0.9, 0.1), U.matte("#5B3320"), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, door + Vector3(0.0, 1.7, 0.0)), Vector3(0.75, 0.1, 0.15), gold, 0.0)
	U.ball(kit, door + Vector3(0.45, 0.7, 0.12), 0.08, U.glow(U.SUN), 5, 3)
	for k: int in 6:
		var wy: float = deck + 5.0 + 4.0 * float(k)
		var a: float = PI * 0.5 + 0.9 * sin(float(k) * 1.4)
		var rr: float = _radius(wy) - 0.02
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var c: Vector3 = Vector3(dir.x * rr, wy, dir.z * rr)
		var yaw: Basis = ContentUtil.yaw_forward(dir)
		kit.box(Transform3D(yaw, c), Vector3(0.34, 0.55, 0.08), gold, 0.0)
		kit.box(Transform3D(yaw, c + dir * 0.04), Vector3(0.26, 0.47, 0.06), U.glow(U.SUN), 0.0)
		U.ball(kit, c + Vector3(0.0, 0.55, 0.0) + dir * 0.02, 0.26, gold, 6, 3, Vector3(1.0, 0.7, 0.4))


# The gallery, the glass lantern room, the dome and the rod. Returns the lantern's top height.
static func _lantern(kit: MeshKit, deck: float) -> float:
	var violet: Color = U.gloss(U.VIOLET)
	var magenta: Color = U.gloss(U.MAGENTA)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var ty: float = deck + H + 0.4
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, ty - 0.6, 0.0)), PackedVector2Array([Vector2(R1, 0.0), Vector2(3.1, 0.35), Vector2(3.5, 0.5), Vector2(3.5, 0.8), Vector2(0.0, 0.8)]), 20, magenta, false, 0.0, PackedColorArray([magenta, white]))
	U.railing_ring(kit, ty + 0.2, 3.3, 1.0, 16, white, gold)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, ty - 0.1, 0.0)), 3.55, 20, 0.1, cols)
	# The lantern room: eight gold posts around a glass drum, a lit floor and a cap.
	var ry: float = ty + 0.2
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, ry, 0.0)), PackedVector2Array([Vector2(1.4, 0.0), Vector2(1.4, 3.2)]), 16, U.glass(U.SKY), false)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		var p: Vector3 = Vector3(cos(a) * 1.45, ry, sin(a) * 1.45)
		U.tube(kit, p, p + Vector3(0.0, 3.3, 0.0), 0.1, 0.1, gold, 5, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, ry + 3.25, 0.0)), 1.5, 0.14, gold, 16, 4)
	U.annulus(kit, ry + 0.1, 0.0, 1.4, U.glow(U.SUN), 16)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, ry + 3.3, 0.0)), PackedVector2Array([Vector2(2.1, 0.0), Vector2(1.9, 0.3), Vector2(1.2, 0.9), Vector2(0.5, 1.4), Vector2(0.0, 1.6)]), 16, violet, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, ry + 3.3, 0.0)), 2.05, 0.12, gold, 16, 4)
	U.tube(kit, Vector3(0.0, ry + 4.9, 0.0), Vector3(0.0, ry + 7.0, 0.0), 0.08, 0.04, gold, 5, true)
	U.ball(kit, Vector3(0.0, ry + 7.1, 0.0), 0.3, U.glow(U.RED), 8, 5)
	U.flag_pole(kit, Vector3(0.0, ry + 6.0, 0.0), 1.0, gold, magenta, U.matte(U.SUN), Vector3.RIGHT, 1.2)
	return ry + 3.0


# Three guide columns on the rock, with chasing bulbs, joined to the gallery by arches.
static func _guides(kit: MeshKit, deck: float, top: float) -> void:
	var gold: Color = U.metal(U.GOLD)
	var white: Color = U.gloss(U.WHITE)
	var mint: Color = U.gloss(U.MINT)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	var ty: float = deck + H + 0.4
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + PI * 0.5 + PI / 3.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var base: Vector3 = dir * 4.6 + Vector3(0.0, 0.3, 0.0)
		var tp: Vector3 = Vector3(dir.x * 4.6, ty + 1.2, dir.z * 4.6)
		U.tube(kit, base, base + Vector3(0.0, 1.5, 0.0), 0.5, 0.4, U.gloss("#D8D0F5"), 8, true)
		U.tube(kit, base + Vector3(0.0, 1.0, 0.0), tp, 0.17, 0.14, mint, 8, true)
		for q: int in 3:
			var cy: float = deck + 5.0 + 9.0 * float(q)
			U.tube(kit, Vector3(dir.x * 4.6, cy, dir.z * 4.6), Vector3(dir.x * 4.6, cy + 0.35, dir.z * 4.6), 0.24, 0.24, white, 8, true)
		for j: int in 11:
			U.bulb(kit, dir * 4.38 + Vector3(0.0, deck + 1.8 + 2.4 * float(j), 0.0), 0.08, cols[j % 2])
		U.ball(kit, tp + Vector3(0.0, 0.1, 0.0), 0.3, gold, 8, 5)
		# An arm from the gallery rim out to the top of the column.
		U.tube(kit, Vector3(dir.x * 3.3, ty + 0.4, dir.z * 3.3), tp, 0.14, 0.12, gold, 6, true)
		U.flag_pole(kit, tp + Vector3(0.0, 0.2, 0.0), 1.4, gold, U.gloss(U.MAGENTA), U.matte(U.SUN), dir, 1.1)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, deck + H + 0.4, 0.0)), 3.5, 0.08, gold, 20, 4)
	# Keep the unused height from warning.
	if top < 0.0:
		return


# A dock with a rail, lamps, a sign and a keeper's booth on the front of the islet.
static func _shore(kit: MeshKit, deck: float) -> void:
	var gold: Color = U.metal(U.GOLD)
	var wood: Color = U.matte("#B5733C")
	N.planks(kit, 0.0, 4.2, 6.5, 0.5, 1.5, wood, U.gloss(U.WHITE), 0.8)
	U.lamp(kit, Vector3(-1.0, 0.45, 6.3), 2.0, gold, U.glow(U.SUN))
	U.lamp(kit, Vector3(1.0, 0.45, 6.3), 2.0, gold, U.glow(U.SUN))
	U.sign_board(kit, Vector3(-2.6, deck - 0.1, 3.6), 0.4, 2.6, 0.7, U.matte(U.NAVY), gold, U.glow(U.SUN), U.metal(U.WARM))
	U.star(kit, Vector3(-2.6 + sin(0.4) * 0.1, deck + 0.97, 3.7), 0.36, 0.16, 0.08, U.glow(U.SUN), 0.4)
	U.booth(kit, Vector3(3.0, deck - 0.2, 3.2), -0.5, U.gloss(U.MINT), U.gloss(U.MAGENTA), U.gloss(U.WHITE), U.glass(U.SKY), U.glow(U.SUN))
