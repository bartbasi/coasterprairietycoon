# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Lightning works (model id tesla_coils), 8 by 8 tiles, 40 m. A mad
## inventor's hall in the middle, with a mast and a hub that turns four
## copper arms. The arms rise as it runs and each carries a saucer of ten
## riders (40 seats) that spins and swings past three coil towers by a
## meter. The towers wear crowns of sparks and throw arcs of light to each
## other and to the mast. Palette: copper, patina green, brick, royal blue,
## gold, with white and sky blue light.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const J: GDScript = preload("res://src/models/rides/new_util_j.gd")
const H2: GDScript = preload("res://src/models/rides/new_util_h2.gd")

const DECK_R: float = 15.3
const TOWER_R: float = 13.0
const HUB_Y: float = 13.0
const ARM_L: float = 7.4
const POD_DROP: float = 2.4
const TOWER_TOP: float = 34.6
const COPPER: String = "#D9783A"
const COPPER_DK: String = "#9C4A25"
const PATINA: String = "#3FB59A"
const BRICK: String = "#B8483A"


static func tower_pos(k: int) -> Vector3:
	var a: float = PI * 0.5 + TAU * float(k) / 3.0
	return Vector3(cos(a) * TOWER_R, 0.0, sin(a) * TOWER_R)


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_deck(kit)
	_hall(kit)
	for k: int in 3:
		_tower(kit, tower_pos(k))
	_arcs(kit)
	# The hub that turns, with four arms and a saucer at the end of each.
	var hub: MeshKit = MeshKit.new()
	_hub(hub)
	var hub_i: int = ContentUtil.add_part(result, hub, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3.UP, 0.8, 0.0, 0.0)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		var arm: MeshKit = MeshKit.new()
		_arm(arm, k)
		var base: Vector3 = Vector3(cos(a) * 1.7, 0.0, sin(a) * 1.7)
		var arm_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis(Vector3.UP, -a), base), hub_i, "tilt", Vector3(0.0, 0.0, 1.0), 0.28, 0.5, 0.33 * float(k))
		var pod: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = _saucer(pod, k)
		J.paint(pod, U.metal(U.GOLD), U.gloss(U.ROYAL), U.metal(COPPER), U.matte(U.NAVY))
		var pod_i: int = ContentUtil.add_part(result, pod, Transform3D(Basis.IDENTITY, Vector3(ARM_L, -POD_DROP, 0.0)), arm_i, "spin", Vector3.UP, 1.5 if k % 2 == 0 else -1.5, 0.0, 0.0)
		for s: Transform3D in seats:
			ContentUtil.add_seat(result, pod_i, s)
	# Each tower wears a crown of sparks that sweeps round its top.
	for k: int in 3:
		var crown: MeshKit = MeshKit.new()
		_crown(crown, k)
		var p: Vector3 = tower_pos(k)
		ContentUtil.add_part(result, crown, Transform3D(Basis.IDENTITY, Vector3(p.x, TOWER_TOP, p.z)), -1, "spin", Vector3.UP, 1.4 if k % 2 == 0 else -1.2, 0.0, 0.0)
	# A catcher ring on each tower, with bolts that hang down toward the path of the
	# saucers, so every pass reads as a catch. It turns slowly and glows at night.
	var cr: MeshKit = MeshKit.new()
	for k: int in 3:
		var pc: Vector3 = tower_pos(k)
		U.torus(cr, Transform3D(Basis.IDENTITY, pc), 2.7, 0.14, U.glow(U.SKY), 14, 4)
		U.torus(cr, Transform3D(Basis.IDENTITY, pc + Vector3(0.0, 0.3, 0.0)), 2.55, 0.07, U.glow(U.WHITE), 14, 4)
		for b: int in 5:
			var ba: float = TAU * float(b) / 5.0
			var zz: PackedVector2Array = H2.zig_outline(3.4, 0.55, 4, 0.35, 11 * k + b)
			U.plate(cr, zz, 0.16, Transform3D(Basis(Vector3.UP, -ba + PI * 0.5), pc + Vector3(cos(ba) * 2.7, -1.9, sin(ba) * 2.7)), U.glow(U.SKY) if b % 2 == 0 else U.glow(U.WHITE))
	ContentUtil.set_idle(result, ContentUtil.add_part(result, cr, Transform3D(Basis.IDENTITY, Vector3(0.0, 19.0, 0.0)), -1, "bob", Vector3.UP, 0.7, 0.25, 0.0), 0.8)
	# Steam from the chimney.
	var steam: MeshKit = MeshKit.new()
	J.puff(steam, Vector3.ZERO, 0.9, U.matte(U.WHITE), 4)
	ContentUtil.add_part(result, steam, Transform3D(Basis.IDENTITY, Vector3(3.2, 10.2, 3.4)), -1, "bob", Vector3.UP, 0.4, 0.8, 0.0)
	result.lights = [Vector3(0.0, 3.0, 0.0), Vector3(0.0, 24.6, 0.0), tower_pos(0) + Vector3(0.0, TOWER_TOP, 0.0), tower_pos(1) + Vector3(0.0, TOWER_TOP, 0.0)]
	J.paint(kit, U.metal(COPPER), U.gloss(PATINA), U.metal(U.GOLD), U.matte("#232C57"))
	J.floor_from(kit, 0, 0.0)
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- ground and hall

static func _deck(kit: MeshKit) -> void:
	var navy: Color = U.matte("#232C57")
	var slate: Color = U.matte("#35417A")
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(DECK_R, 0.0), Vector2(DECK_R, 0.3), Vector2(DECK_R - 0.3, 0.5)]), 24, white, true, 0.0, PackedColorArray(), 20.0)
	U.sectors(kit, 0.5, 0.0, DECK_R - 0.3, U.matte("#6E5D52"), U.matte("#8A7868"), 12)
	# Capacitor drums stand between the towers, bound in gold and glowing on top.
	for d: int in 6:
		var da: float = TAU * float(d) / 6.0 + 0.52
		var dc: Vector3 = Vector3(cos(da) * 9.4, 0.5, sin(da) * 9.4)
		kit.cylinder(dc, dc + Vector3(0.0, 1.5 + 0.3 * float(d % 2), 0.0), 0.75, 0.75, 8, U.metal(COPPER), true)
		U.tube(kit, dc + Vector3(0.0, 0.7, 0.0), dc + Vector3(0.0, 0.95, 0.0), 0.8, 0.8, gold, 8, false)
		U.ball(kit, dc + Vector3(0.0, 1.75 + 0.3 * float(d % 2), 0.0), 0.4, U.glow(U.SKY), 6, 4)
	U.annulus(kit, 0.51, 6.4, 6.7, gold, 24)
	U.annulus(kit, 0.51, 10.0, 10.2, U.glow(U.SKY), 24)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), DECK_R + 0.02, 32, 0.1, cols)
	# Copper conduits from the hall to each tower, with a bulb every few meters.
	for k: int in 3:
		var a: Vector3 = tower_pos(k).normalized()
		var p0: Vector3 = a * 6.2 + Vector3(0.0, 0.85, 0.0)
		var p1: Vector3 = a * (TOWER_R - 2.2) + Vector3(0.0, 0.85, 0.0)
		U.tube(kit, p0, p1, 0.32, 0.32, U.metal(COPPER), 8, true)
		for j: int in 4:
			var t: float = (float(j) + 0.5) / 4.0
			var q: Vector3 = p0.lerp(p1, t)
			U.tube(kit, q + Vector3(0.0, -0.1, 0.0), q + Vector3(0.0, 0.12, 0.0), 0.4, 0.4, gold, 8, false)
		U.bulb_row(kit, p0.lerp(p1, 0.12) + Vector3(0.0, 0.4, 0.0), p0.lerp(p1, 0.9) + Vector3(0.0, 0.4, 0.0), 5, 0.1, cols)
	# Front steps, rails and lamps.
	U.stairs(kit, Vector3(0.0, 0.0, DECK_R + 0.5), 0.0, 2.4, 3, 0.17, 0.5, slate, white)
	for sx: float in [-2.4, 2.4]:
		U.lamp(kit, Vector3(sx, 0.5, DECK_R - 0.8), 2.8, gold, U.glow(U.WARM))
	U.sign_board(kit, Vector3(-6.5, 0.5, 10.8), 0.5, 3.8, 0.9, U.matte(U.NAVY), gold, U.glow(U.SUN), U.metal(U.WARM))
	kit.pictogram(Transform3D(Basis(Vector3.UP, 0.5), Vector3(-6.5, 2.6, 10.8) + Basis(Vector3.UP, 0.5) * Vector3(0.0, 0.0, 0.13)), 0.65, U.matte(U.ROYAL), U.glow(U.SUN), "bolt", gold)


static func _hall(kit: MeshKit) -> void:
	var brick: Color = U.matte(BRICK)
	var brick_hi: Color = ModelStyle.matte(U.tone(U.lin(BRICK), 0.15))
	var patina: Color = U.gloss(PATINA)
	var gold: Color = U.metal(U.GOLD)
	var white: Color = U.gloss(U.WHITE)
	# Round brick hall with stripes and a patina dome.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(6.4, 0.0), Vector2(6.2, 0.4), Vector2(6.0, 0.4), Vector2(6.0, 4.0), Vector2(6.35, 4.0), Vector2(6.35, 4.5)]), 16, brick, false, 0.0, PackedColorArray([brick, brick_hi]))
	kit.dome(Vector3(0.0, 5.0, 0.0), 6.35, patina, 16, 5, 0.55, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.0, 0.0)), 6.35, 0.2, gold, 16, 4)
	# Windows, lit warm, and a door with an arch at the front.
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0 + 0.26
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.45:
			continue
		var p: Vector3 = Vector3(cos(a) * 6.02, 2.9, sin(a) * 6.02)
		var n: Vector3 = Vector3(cos(a), 0.0, sin(a))
		kit.box(Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z) + PI), p + Vector3(0.0, 0.0, 0.0)), Vector3(0.45, 0.85, 0.07), U.glass(U.SUN), 0.0)
		kit.box(Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z) + PI), p + n * 0.02), Vector3(0.55, 0.95, 0.05), gold, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, 6.02)), Vector3(1.2, 1.7, 0.1), gold)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.1, 6.1)), Vector3(0.95, 1.55, 0.08), U.glass(U.SKY), 0.0)
	# Lightning rod mast, the hub turns round its middle.
	U.tube(kit, Vector3(0.0, 7.0, 0.0), Vector3(0.0, 24.0, 0.0), 0.62, 0.12, U.metal(COPPER), 8, true)
	U.ball(kit, Vector3(0.0, 24.3, 0.0), 0.5, U.metal(U.WARM), 10, 6)
	U.ball(kit, Vector3(0.0, 24.3, 0.0), 0.34, U.glow(U.WHITE), 8, 5)
	for y: float in [9.0, 17.0, 20.0]:
		U.tube(kit, Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.35, 0.0), 0.7 - (y - 9.0) * 0.02, 0.7 - (y - 9.0) * 0.02, gold, 8, true)
	# Chimney.
	U.tube(kit, Vector3(3.2, 5.0, 3.4), Vector3(3.2, 9.4, 3.4), 0.7, 0.55, brick, 8, true)
	U.tube(kit, Vector3(3.2, 9.2, 3.4), Vector3(3.2, 9.6, 3.4), 0.8, 0.8, U.matte(U.NAVY), 8, true)
	# Two Jacob's ladders at the front, each with a spark climbing.
	for sx: float in [-1.0, 1.0]:
		var base: Vector3 = Vector3(sx * 5.4, 5.6, 2.8)
		U.tube(kit, base, base + Vector3(sx * -0.3, 2.8, 0.0), 0.06, 0.06, U.metal(U.WARM), 4, false)
		U.tube(kit, base + Vector3(sx * 0.5, 0.0, 0.0), base + Vector3(sx * 0.9, 2.8, 0.0), 0.06, 0.06, U.metal(U.WARM), 4, false)
		J.bolt(kit, base + Vector3(sx * 0.1, 1.2, 0.0), base + Vector3(sx * 0.2, 2.6, 0.0), U.glow(U.WHITE), 0.05, 2, 0.1, 5 + int(sx))
	J.gull(kit, Vector3(-3.0, 8.3, 4.2), 0.9, white, U.matte("#7B8294"))


# ---------------------------------------------------------------- the three towers

static func _tower(kit: MeshKit, p: Vector3) -> void:
	var cop: Color = U.metal(COPPER)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var dark: Color = U.matte("#2A2D4A")
	var dark_hi: Color = U.gloss("#434A78")
	# A dark stone foot with a gold band and a ring of lamps.
	kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(3.1, 0.0), Vector2(3.1, 1.2), Vector2(2.75, 2.0), Vector2(2.5, 3.0)]), 12, dark, false, 0.0, PackedColorArray([dark, dark_hi]))
	U.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.5, 0.0)), 3.12, 0.14, gold, 12, 4)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.0, 0.0)), 3.2, 10, 0.12, cols)
	# The coil: one solid copper column wound in rounded bands, copper and glowing copper.
	var y0: float = 3.5
	var y1: float = 31.0
	var n: int = 27
	var warm_glow: Color = U.glow("#C25A1E")
	for i: int in n:
		var ya: float = y0 + (y1 - y0) * float(i) / float(n)
		var yb: float = y0 + (y1 - y0) * float(i + 1) / float(n)
		var ra: float = lerpf(2.4, 1.5, float(i) / float(n))
		var rb: float = lerpf(2.4, 1.5, float(i + 1) / float(n))
		var rm: float = (ra + rb) * 0.5 + (0.16 if i % 2 == 0 else 0.0)
		kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(ra, ya), Vector2(rm, (ya + yb) * 0.5), Vector2(rb, yb)]), 10, cop if i % 2 == 0 else warm_glow, false)
	# Four steel straps up the column.
	for j: int in 4:
		var sa: float = TAU * float(j) / 4.0 + 0.4
		var d: Vector3 = Vector3(cos(sa), 0.0, sin(sa))
		U.tube(kit, p + d * 2.55 + Vector3(0.0, 3.4, 0.0), p + d * 1.68 + Vector3(0.0, 30.4, 0.0), 0.12, 0.1, steel, 4, false)
	# The white ring round the head of the coil, a copper dome and the terminal.
	U.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 31.2, 0.0)), 2.3, 0.75, U.gloss(U.WHITE), 16, 7)
	U.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 31.2, 0.0)), 2.3, 0.35, U.glow(U.SKY), 16, 4)
	kit.sphere(p + Vector3(0.0, 31.6, 0.0), 1.7, cop, 10, 5)
	U.ball(kit, p + Vector3(0.0, 33.0, 0.0), 0.8, gold, 10, 6)
	U.tube(kit, p + Vector3(0.0, 33.6, 0.0), p + Vector3(0.0, 39.2, 0.0), 0.24, 0.05, steel, 5, false)
	U.ball(kit, p + Vector3(0.0, 39.4, 0.0), 0.34, U.glow(U.WHITE), 8, 5)


static func _crown(kit: MeshKit, k: int) -> void:
	# Four bolts that reach out from the ring, turning with the part.
	var sparks: Color = U.glow(U.WHITE)
	var blue: Color = U.glow(U.SKY)
	for j: int in 3:
		var a: float = TAU * float(j) / 3.0 + 0.4 * float(k)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var tip: Vector3 = out * 5.2 + Vector3(0.0, 0.7 + 0.5 * float(j % 2), 0.0)
		J.bolt(kit, out * 2.8 + Vector3(0.0, -0.3, 0.0), tip, sparks, 0.17, 3, 0.45, 11 + j + k)
		U.ball(kit, tip, 0.2, blue, 6, 4)
	U.torus(kit, Transform3D.IDENTITY, 3.5, 0.08, blue, 20, 4)
	for j2: int in 8:
		var a2: float = TAU * float(j2) / 8.0
		U.bulb(kit, Vector3(cos(a2) * 3.5, 0.0, sin(a2) * 3.5), 0.15, sparks if j2 % 2 == 0 else blue)


static func _arcs(kit: MeshKit) -> void:
	var white: Color = U.glow(U.WHITE)
	var blue: Color = U.glow(U.SKY)
	# Arcs between the tops of the towers.
	for k: int in 3:
		var a: Vector3 = tower_pos(k) + Vector3(0.0, 35.2, 0.0)
		var b: Vector3 = tower_pos((k + 1) % 3) + Vector3(0.0, 35.2, 0.0)
		J.bolt(kit, a.lerp(b, 0.12), a.lerp(b, 0.88), white, 0.24, 6, 1.5, 21 + k)
			# And from each toward the mast, which never reaches it, stopping short.
	for k2: int in 3:
		var a2: Vector3 = tower_pos(k2) + Vector3(0.0, 34.0, 0.0)
		J.bolt(kit, a2 * Vector3(0.82, 1.0, 0.82), Vector3(0.0, 25.6, 0.0) + (a2 * Vector3(1.0, 0.0, 1.0)).normalized() * 3.0, blue, 0.16, 4, 0.9, 61 + k2)


# ---------------------------------------------------------------- the rotor

static func _hub(kit: MeshKit) -> void:
	var cop: Color = U.metal(COPPER)
	var gold: Color = U.metal(U.GOLD)
	var royal: Color = U.gloss(U.ROYAL)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.8, -1.5), Vector2(1.9, -1.2), Vector2(2.1, -0.4), Vector2(2.1, 0.5), Vector2(1.8, 1.2), Vector2(0.8, 1.5)]), 12, royal, true, 0.0, PackedColorArray([royal, U.gloss("#3F6FF0")]), 30.0)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 2.12, 0.14, gold, 12, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0)), 1.9, 0.12, cop, 12, 4)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.SUN)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.0, 0.0)), 2.1, 12, 0.11, cols)
	U.ball(kit, Vector3(0.0, 1.55, 0.0), 0.55, gold, 8, 5)


static func _arm(kit: MeshKit, k: int) -> void:
	var cop: Color = U.metal(COPPER)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	U.ball(kit, Vector3.ZERO, 0.62, gold, 10, 6)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(ARM_L * 0.5, 0.0, 0.0)), Vector3(ARM_L * 0.5, 0.42, 0.5), cop)
	for z: float in [-0.56, 0.56]:
		U.tube(kit, Vector3(0.4, 0.0, z), Vector3(ARM_L - 0.3, 0.0, z), 0.07, 0.07, steel, 4, false)
	for i: int in 5:
		var x: float = 1.2 + float(i) * 1.3
		U.tube(kit, Vector3(x, 0.42, 0.0), Vector3(x + 0.3, 1.0 - 0.08 * float(i), 0.0), 0.05, 0.05, gold, 4, false)
	# The yoke down to the saucer.
	U.tube(kit, Vector3(ARM_L, 0.0, 0.0), Vector3(ARM_L, -POD_DROP + 0.05, 0.0), 0.34, 0.5, gold, 8, true)
	U.ball(kit, Vector3(ARM_L, 0.0, 0.0), 0.5, gold, 8, 5)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	U.bulb_row(kit, Vector3(1.4, -0.34, 0.0), Vector3(ARM_L - 0.8, -0.34, 0.0), 6, 0.1, cols)


## One saucer of ten, turning about its middle. Returns the seats.
static func _saucer(kit: MeshKit, k: int) -> Array[Transform3D]:
	var gold: Color = U.metal(U.GOLD)
	var cop: Color = U.metal(COPPER)
	var royal: Color = U.gloss(U.ROYAL)
	var sun: Color = U.gloss(U.SUN)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.95), Vector2(1.2, -0.85), Vector2(2.2, -0.45), Vector2(2.55, -0.05), Vector2(2.45, 0.08), Vector2(0.4, 0.08)]), 20, cop, true, 0.0, PackedColorArray([cop, U.metal(COPPER_DK)]), 40.0)
	U.sectors(kit, 0.09, 0.4, 2.42, royal if k % 2 == 0 else sun, U.tone(royal if k % 2 == 0 else sun, 0.5), 20)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), 2.5, 0.1, gold, 20, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.55, 0.0)), 1.9, 0.09, U.glow(U.SKY), 20, 4)
	U.tube(kit, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.9, 0.0), 0.45, 0.35, gold, 8, true)
	kit.dome(Vector3(0.0, 0.9, 0.0), 0.5, U.glow(U.WHITE), 8, 3, 0.8, false)
	var seats: Array[Transform3D] = []
	for i: int in 10:
		var a: float = TAU * float(i) / 10.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var frame: Transform3D = Transform3D(ContentUtil.yaw_forward(out), out * 1.5 + Vector3(0.0, 0.85, 0.0))
		J.seat(kit, frame, sun if i % 2 == 0 else royal, gold, 0.5)
		seats.append(frame)
	return seats
