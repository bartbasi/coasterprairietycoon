# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Red Planet: a centrifuge drum on a Mars base. 32 riders stand against the
## wall of the drum, it spins, tips up on its edge facing the front, and the
## floor drops away. Domes, a rover and a turning radar dish on rusty dust.
## 5 by 5 tiles. Palette: rust, orange, white, teal glass, sun yellow, navy.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const G: GDScript = preload("res://src/models/rides/new_util_g.gd")

const HUB_Y: float = 6.2
const MAST_X: float = -7.0


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var rust: Color = U.gloss(G.RUST)
	var clay: Color = U.gloss(G.CLAY)
	var orange: Color = U.gloss(U.ORANGE)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var sun: Color = U.gloss(U.SUN)
	var teal: Color = U.gloss(U.TEAL)
	var steel: Color = U.metal(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.TEAL)
	var pal: Dictionary = {"a": clay, "b": rust, "c": orange, "bulb": bulb_a, "gold": bulb_b}
	var deck: float = _regolith(kit, pal)
	# --- The stair tower and the arm that carries the drum -------------------
	kit.block(Vector3(MAST_X - 1.5, deck, -1.6), Vector3(MAST_X + 1.5, 7.3, 1.6), white, 0.12, 1)
	for k: int in 4:
		kit.block(Vector3(MAST_X - 1.55, 1.4 + float(k) * 1.8, -1.65), Vector3(MAST_X + 1.55, 1.9 + float(k) * 1.8, 1.65), orange, 0.04, 1)
	kit.block(Vector3(MAST_X - 1.7, 7.3, -1.8), Vector3(MAST_X + 1.7, 7.5, 1.8), navy, 0.05, 1)
	U.railing(kit, Vector3(MAST_X - 1.7, 7.5, 1.8), Vector3(MAST_X + 1.7, 7.5, 1.8), 0.9, white, orange, 0.8)
	U.railing(kit, Vector3(MAST_X - 1.7, 7.5, -1.8), Vector3(MAST_X - 1.7, 7.5, 1.8), 0.9, white, orange, 0.8)
	U.railing(kit, Vector3(MAST_X - 1.7, 7.5, -1.8), Vector3(MAST_X + 1.7, 7.5, -1.8), 0.9, white, orange, 0.8)
	kit.block(Vector3(MAST_X + 1.6, 7.3, -0.7), Vector3(-4.3, 7.5, 0.7), sun, 0.03, 1)
	U.stairs(kit, Vector3(MAST_X, deck, 9.2), 0.0, 1.7, 26, 0.26, 0.29, rust, white)
	kit.block(Vector3(MAST_X - 0.9, 5.6, 1.6), Vector3(MAST_X + 0.9, 7.3, 1.7), U.glass(U.SKY), 0.0)
	U.tube(kit, Vector3(MAST_X + 1.5, HUB_Y, 0.0), Vector3(-1.2, HUB_Y, 0.0), 0.5, 0.5, steel, 10, true)
	U.bulb_row(kit, Vector3(MAST_X + 1.7, HUB_Y + 0.55, 0.0), Vector3(-1.4, HUB_Y + 0.55, 0.0), 9, 0.1, [bulb_a, bulb_b] as Array[Color])
	U.tube(kit, Vector3(MAST_X + 1.5, HUB_Y - 0.9, 0.0), Vector3(-4.4, HUB_Y - 0.1, 0.0), 0.12, 0.12, white, 5, false)
	# Antenna mast with a red beacon at the top.
	U.tube(kit, Vector3(MAST_X - 1.0, 7.5, -1.2), Vector3(MAST_X - 1.0, 14.0, -1.2), 0.12, 0.07, white, 6, true)
	for k2: int in 5:
		U.tube(kit, Vector3(MAST_X - 1.0, 8.0 + float(k2) * 1.2, -1.2), Vector3(MAST_X - 1.0, 8.55 + float(k2) * 1.2, -1.2), 0.15, 0.15, orange, 6, true)
	U.ball(kit, Vector3(MAST_X - 1.0, 14.1, -1.2), 0.25, U.glow(U.RED), 8, 5)
	# --- The base camp --------------------------------------------------------
	for p: Vector3 in [Vector3(4.6, deck, -6.2), Vector3(-1.2, deck, -7.2)]:
		var big: bool = p.x > 0.0
		var r: float = 2.9 if big else 2.2
		U.dome(kit, p, r, white, 16, 6)
		kit.lathe(Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(r + 0.02, 0.0), Vector2(r * 0.92, r * 0.55)]), 16, U.glass(U.TEAL), false)
		U.torus(kit, Transform3D(Basis.IDENTITY, p), r, 0.14, orange, 16, 5)
		U.bulb_circle(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.2, 0.0)), r + 0.1, 12, 0.1, [bulb_a, bulb_b] as Array[Color], 0.2)
		U.ball(kit, p + Vector3(0.0, r + 0.1, 0.0), 0.18, gold, 6, 4)
		U.tube(kit, p + Vector3(0.0, r + 0.1, 0.0), p + Vector3(0.0, r + 1.4, 0.0), 0.04, 0.04, steel, 4, false)
		U.ball(kit, p + Vector3(0.0, r + 1.5, 0.0), 0.12, U.glow(U.RED), 5, 3)
	# A white tunnel between the domes, with a lit window every meter.
	kit.cylinder(Vector3(1.0, deck + 0.9, -6.5), Vector3(3.0, deck + 0.9, -6.2), 0.8, 0.8, 10, white, false, true)
	kit.cylinder(Vector3(-2.5, deck + 0.9, -7.0), Vector3(-0.6, deck + 0.9, -6.9), 0.8, 0.8, 10, white, false, true)
	for k3: int in 3:
		U.ball(kit, Vector3(1.4 + float(k3) * 0.6, deck + 1.1, -5.7), 0.16, U.glow(U.SUN), 6, 3)
	# Landing pad marking and crates.
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(6.4, deck + 0.02, 5.6)), 2.1, 0.07, white, 18, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(6.4, deck + 0.02, 5.6)), 1.2, 0.07, white, 14, 4)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(6.4, deck + 0.1, 5.6)), 2.1, 8, 0.1, [bulb_b] as Array[Color])
	for c: Vector3 in [Vector3(-4.0, 0.0, 6.4), Vector3(-5.2, 0.0, 6.2), Vector3(-4.5, 0.9, 6.3)]:
		kit.block(Vector3(c.x - 0.45, deck + c.y, c.z - 0.45), Vector3(c.x + 0.45, deck + c.y + 0.85, c.z + 0.45), teal if c.y < 0.5 else sun, 0.06, 1)
	# A few rocks and a small crater rim.
	for q: int in 5:
		var a: float = 0.6 + float(q) * 1.25
		var rr: float = 7.6 + 1.3 * float(q % 2)
		G.rock(kit, Vector3(cos(a) * rr * 0.9, deck, 2.5 + sin(a) * rr * 0.6 + 2.0), 0.55 + 0.15 * float(q % 3), 0.15, 0.0, 0.7, 6, 2, tone_of(rust, -0.1), tone_of(clay, 0.2), 40 + q, 0.12)
	# Flag and sign with the red planet on top.
	U.flag_pole(kit, Vector3(8.0, deck, 2.8), 4.2, steel, orange, sun, Vector3.BACK, 1.6)
	U.sign_board(kit, Vector3(1.0, deck, 8.6), 0.0, 3.4, 0.8, navy, gold, bulb_a, steel)
	U.ball(kit, Vector3(1.0, deck + 3.4, 8.6), 0.7, rust, 12, 7)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(1.0, deck + 3.4, 8.6)), 1.15, 0.07, bulb_a, 18, 4)
	U.tube(kit, Vector3(1.0, deck + 1.8, 8.6), Vector3(1.0, deck + 2.8, 8.6), 0.06, 0.06, steel, 5, false)
	_rocket(kit, Vector3(7.4, deck, -2.4), white, orange, navy, steel, gold, U.gloss(U.RED), bulb_a)
	kit.paint_color(1, white)
	kit.paint_color(2, orange)
	kit.paint_color(3, clay)
	result.lights = [Vector3(4.6, 4.0, -6.2), Vector3(MAST_X, 8.5, 0.0), Vector3(0.0, HUB_Y + 1.0, 0.0), Vector3(6.4, 2.0, 5.6)]
	# --- The tilting yoke ---------------------------------------------------------
	var yoke: MeshKit = MeshKit.new()
	U.tube(yoke, Vector3(-1.5, 0.0, 0.0), Vector3(1.5, 0.0, 0.0), 0.62, 0.62, orange, 10, true)
	var yoke_i: int = ContentUtil.add_part(result, yoke, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "tilt", Vector3.RIGHT, 0.25, 1.3, 0.0)
	# --- The drum ----------------------------------------------------------------------
	var drum: MeshKit = MeshKit.new()
	var wall_cols: PackedColorArray = PackedColorArray([orange, white, orange, white, rust, white])
	drum.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.9, -0.9), Vector2(1.5, -0.35), Vector2(4.7, -0.2), Vector2(4.75, 1.4), Vector2(4.7, 3.3)]), 24, orange, false, 0.0, wall_cols)
	drum.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.7, 3.3), Vector2(4.25, 3.3), Vector2(4.25, -0.2)]), 24, white, false)
	drum.cylinder(Vector3(0.0, -0.9, 0.0), Vector3(0.0, 1.0, 0.0), 0.9, 0.9, 12, steel, true, true)
	U.dome(drum, Vector3(0.0, 1.0, 0.0), 0.9, gold, 12, 5)
	U.torus(drum, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.3, 0.0)), 4.5, 0.15, gold, 24, 6)
	U.torus(drum, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), 4.75, 0.12, navy, 24, 5)
	# Portholes round the outside, lit at night.
	for k4: int in 12:
		var a2: float = TAU * float(k4) / 12.0 + 0.13
		var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		drum.cylinder(out * 4.72 + Vector3(0.0, 1.9, 0.0), out * 4.9 + Vector3(0.0, 1.9, 0.0), 0.34, 0.34, 8, U.glass(U.SKY) if k4 % 3 != 0 else U.glow(U.SUN), true, true)
	U.bulb_circle(drum, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.4, 0.0)), 4.72, 24, 0.12, [bulb_a, bulb_b] as Array[Color])
	U.bulb_circle(drum, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 4.78, 24, 0.12, [bulb_b, bulb_a] as Array[Color])
	U.bulb_circle(drum, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0)), 4.8, 12, 0.14, [U.glow(U.CORAL)] as Array[Color], 0.26)
	var seats: Array[Transform3D] = []
	for i: int in 32:
		var a3: float = TAU * float(i) / 32.0
		var out2: Vector3 = Vector3(cos(a3), 0.0, sin(a3))
		var inward: Basis = ContentUtil.yaw_forward(-out2)
		drum.box(Transform3D(inward, out2 * 4.17 + Vector3(0.0, 2.25, 0.0)), Vector3(0.28, 0.75, 0.05), teal if i % 2 == 0 else sun, 0.0)
		var at: Vector3 = out2 * 3.85 + Vector3(0.0, 1.65, 0.0)
		U.seat(drum, Transform3D(inward, at), teal if i % 2 == 0 else sun, steel, 0.46, true)
		seats.append(Transform3D(inward, at))
	drum.paint_color(0, orange)
	drum.paint_color(1, teal)
	var drum_i: int = ContentUtil.add_part(result, drum, Transform3D.IDENTITY, yoke_i, "spin", Vector3.UP, 2.4, 0.0, 0.0)
	for s: Transform3D in seats:
		ContentUtil.add_seat(result, drum_i, s)
	# The floor, in a pinwheel of rust and sand, drops away inside the wall.
	var floor_kit: MeshKit = MeshKit.new()
	floor_kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(4.2, 0.0), Vector2(4.2, -0.15), Vector2(0.0, -0.15)]), 24, rust, false, 0.0, PackedColorArray([rust, U.gloss(U.SUN)]))
	U.annulus(floor_kit, 0.0, 3.2, 3.5, U.glow(U.TEAL), 24)
	U.annulus(floor_kit, 0.0, 1.4, 1.6, U.glow(U.SUN), 24)
	floor_kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.12, 0.0), 0.95, 0.95, 12, steel, true, true)
	ContentUtil.add_part(result, floor_kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)), drum_i, "lift", Vector3(0.0, -1.0, 0.0), 1.0, 1.35, 0.0)
	# The radar dish.
	var dish: MeshKit = MeshKit.new()
	U.tube(dish, Vector3.ZERO, Vector3(0.0, 1.2, 0.0), 0.12, 0.1, steel, 6, true)
	dish.dome(Vector3(0.0, 1.6, 0.0), 1.1, white, 12, 5, 0.35)
	U.tube(dish, Vector3(0.0, 1.7, 0.0), Vector3(0.0, 2.5, 0.0), 0.04, 0.04, steel, 4, false)
	U.ball(dish, Vector3(0.0, 2.55, 0.0), 0.12, U.glow(U.RED), 5, 3)
	ContentUtil.add_part(result, dish, Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(7.5, deck + 1.4, -7.0)), -1, "spin", Vector3.UP, 1.2, 0.0, 0.0)
	# The rover rolls to and fro on the front of the base.
	var rover: MeshKit = MeshKit.new()
	rover.block(Vector3(-0.9, 0.55, -0.55), Vector3(0.9, 1.1, 0.55), sun, 0.08, 1)
	rover.block(Vector3(-0.5, 1.1, -0.35), Vector3(0.4, 1.4, 0.35), U.glass(U.SKY), 0.05, 1)
	for sx: float in [-0.7, 0.0, 0.7]:
		for sz: float in [-1.0, 1.0]:
			rover.cylinder(Vector3(sx, 0.38, sz * 0.7), Vector3(sx, 0.38, sz * 0.9), 0.36, 0.36, 8, navy, true, true)
	U.tube(rover, Vector3(0.6, 1.1, 0.0), Vector3(0.6, 2.0, 0.0), 0.04, 0.04, steel, 4, false)
	rover.dome(Vector3(0.6, 2.0, 0.0), 0.35, white, 8, 3, 0.5)
	rover.block(Vector3(-1.1, 1.4, -0.9), Vector3(-0.2, 1.46, 0.9), teal, 0.0)
	U.ball(rover, Vector3(0.95, 0.85, 0.0), 0.13, bulb_a, 6, 3)
	U.bulb_row(rover, Vector3(-0.8, 1.15, -0.56), Vector3(0.8, 1.15, -0.56), 5, 0.07, [bulb_b, bulb_a] as Array[Color])
	U.bulb_row(rover, Vector3(-0.8, 1.15, 0.56), Vector3(0.8, 1.15, 0.56), 5, 0.07, [bulb_b, bulb_a] as Array[Color])
	rover.transform_from(0, Transform3D(Basis.from_scale(Vector3(2.0, 2.0, 2.0)), Vector3.ZERO))
	ContentUtil.add_part(result, rover, Transform3D(Basis.IDENTITY, Vector3(-3.0, deck, 7.4)), -1, "bob", Vector3.RIGHT, 0.03, 2.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 0.5
	return ContentUtil.finish(result, kit)


static func tone_of(c: Color, f: float) -> Color:
	return U.tone(c, f)


## Mars dust: a terraced disc of rusty regolith with shallow craters, tire
## tracks, a ring of landing lights and boulders. Returns the deck height.
static func _regolith(kit: MeshKit, pal: Dictionary) -> float:
	var deck: float = 0.45
	var dust: Color = U.matte("#C8664A")
	var dust_dark: Color = U.matte("#8E4136")
	var dust_light: Color = U.matte("#E39A6C")
	var s0: int = kit.size()
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(9.9, 0.0), Vector2(9.8, 0.25), Vector2(9.4, 0.4), Vector2(8.6, 0.45), Vector2(0.0, deck)]), 22, dust_dark, false)
	kit.jitter_from(s0, 0.07, 8)
	kit.grade_from(s0, 0.0, deck, dust_dark, dust)
	kit.paint_color(3, dust)
	# Shallow craters: a raised ridge and a darker floor.
	for c: Vector3 in [Vector3(2.6, 0.0, 1.8), Vector3(-1.0, 0.0, -3.6), Vector3(6.6, 0.0, -1.6), Vector3(-5.6, 0.0, 3.0)]:
		var r: float = 1.9 if c.x == 2.6 else 1.2
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(c.x, deck + 0.01, c.z)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0)]), 12, dust_dark, false)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(c.x, deck, c.z)), r + 0.1, 0.2, dust_light, 14, 5)
	# Tire tracks across the front, from the rover.
	for z: float in [6.55, 7.45]:
		G.ribbon(kit, [Vector3(-7.0, deck + 0.02, z), Vector3(-2.0, deck + 0.02, z + 0.2), Vector3(3.0, deck + 0.02, z - 0.1), Vector3(7.0, deck + 0.02, z + 0.1)] as Array[Vector3], [0.3, 0.3, 0.3, 0.3] as Array[float], Vector3.BACK, dust_dark, Vector3.UP)
	# A ring of lights at the edge and a few boulders.
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), 9.75, 30, 0.1, [pal["bulb"], pal["gold"]] as Array[Color])
	for i: int in 6:
		var a: float = 0.4 + float(i) * 1.0
		G.rock(kit, Vector3(cos(a) * 8.9, 0.1, sin(a) * 8.9), 0.7 + 0.3 * float(i % 3), 0.15, 0.0, 0.9 + 0.3 * float(i % 2), 6, 2, dust_dark, dust_light, 10 + i, 0.12)
	return deck


## A landmark rocket on its pad beside the drum, with a service gantry.
static func _rocket(kit: MeshKit, at: Vector3, white: Color, orange: Color, navy: Color, steel: Color, gold: Color, red: Color, glow: Color) -> void:
	var y0: float = at.y + 0.9
	kit.lathe(Transform3D(Basis.IDENTITY, at), PackedVector2Array([Vector2(0.0, 0.0), Vector2(2.1, 0.0), Vector2(2.1, 0.35), Vector2(0.0, 0.35)]), 12, navy, false)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		U.tube(kit, at + Vector3(cos(a) * 1.7, 0.35, sin(a) * 1.7), at + Vector3(cos(a) * 0.9, 1.4, sin(a) * 0.9), 0.1, 0.07, steel, 4, false)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.8, y0), Vector2(1.05, y0 + 0.6), Vector2(1.2, y0 + 2.5), Vector2(1.2, y0 + 7.0), Vector2(1.05, y0 + 8.4), Vector2(0.7, y0 + 9.6), Vector2(0.3, y0 + 10.6), Vector2(0.0, y0 + 11.2)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.z)), prof, 16, white, true, 0.0, PackedColorArray([white, white]))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.z)), PackedVector2Array([Vector2(1.06, y0 + 8.35), Vector2(0.7, y0 + 9.6), Vector2(0.3, y0 + 10.6), Vector2(0.0, y0 + 11.2)]), 16, red, true)
	for b: int in 2:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(at.x, y0 + 3.2 + 2.6 * float(b), at.z)), 1.21, 0.12, orange, 16, 4)
	for k2: int in 3:
		var a2: float = TAU * float(k2) / 3.0 + 0.5
		var d: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var p0: Vector3 = Vector3(at.x, y0 + 0.6, at.z) + d * 1.1
		var side: Vector3 = Vector3(-d.z, 0.0, d.x)
		kit.tri_flat(p0 + side * 0.06, p0 + d * 1.6 - Vector3(0.0, 0.5, 0.0) + side * 0.06, p0 + Vector3(0.0, 3.2, 0.0) + side * 0.06, red, side)
		kit.tri_flat(p0 - side * 0.06, p0 + Vector3(0.0, 3.2, 0.0) - side * 0.06, p0 + d * 1.6 - Vector3(0.0, 0.5, 0.0) - side * 0.06, red, -side)
		U.ball(kit, Vector3(at.x, y0 + 6.2, at.z) + d * 1.2, 0.3, glow if k2 != 0 else U.glass(U.SKY), 6, 4)
	U.ball(kit, Vector3(at.x, y0 - 0.15, at.z), 0.55, glow, 8, 4, Vector3(1.0, 0.5, 1.0))
	# The gantry: a navy tower beside the rocket, with a bridge and lamps.
	var gx: float = at.x + 2.1
	for sz: float in [-0.5, 0.5]:
		U.tube(kit, Vector3(gx, at.y + 0.35, at.z + sz), Vector3(gx, y0 + 9.0, at.z + sz), 0.1, 0.1, navy, 4, false)
	for k3: int in 5:
		var gy: float = at.y + 0.6 + 2.1 * float(k3)
		U.tube(kit, Vector3(gx, gy, at.z - 0.5), Vector3(gx, gy + 2.1, at.z + 0.5), 0.05, 0.05, steel, 4, false)
	kit.block(Vector3(at.x + 1.1, y0 + 6.0, at.z - 0.3), Vector3(gx, y0 + 6.15, at.z + 0.3), orange, 0.02, 1)
	U.ball(kit, Vector3(gx, y0 + 9.2, at.z), 0.25, U.glow(U.RED), 6, 4)
	U.ball(kit, Vector3(at.x, y0 + 11.45, at.z), 0.2, gold, 6, 4)
