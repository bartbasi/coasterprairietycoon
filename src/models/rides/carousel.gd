# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Carousel, 3 by 3 tiles. Magenta, sky and sun yellow with white and gold.
## A two tier scalloped canopy over a mirror drum, gold poles, 20 painted
## horses in different colors that rise and fall, and 5 swan chariots of 2.
## Seat order: the 10 chariot seats, 12 outer horses, then 8 middle horses.

const DECK_Y: float = 0.36
const CY: float = 4.0
const DECK_R: float = 5.3
const OUTER_R: float = 4.7
const MID_R: float = 3.45
const CHARIOT_R: float = 2.35
const HORSE_SCALE: float = 1.05


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	var lights: Array[Vector3] = []
	_base(base)
	var sp: MeshKit = MeshKit.new()
	_deck(sp)
	_drum(sp)
	_canopy(sp, lights)
	# Horse and chariot places. Poles are drawn here so they stand in the deck part.
	var places: Array[Dictionary] = []
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		places.append({"a": a, "r": OUTER_R, "y": 1.55, "ring": 0, "i": i})
	for i: int in 8:
		var a2: float = TAU * float(i) / 8.0 + 0.2
		places.append({"a": a2, "r": MID_R, "y": 1.65, "ring": 1, "i": i})
	var chariot_seats: Array[Transform3D] = []
	var chariot_tones: Array[String] = ["yellow", "sky", "yellow", "sky", "magenta"]
	for i: int in 5:
		var a3: float = TAU * (float(i) + 0.5) / 5.0 + 0.3
		var pos: Vector3 = Vector3(cos(a3), 0.0, sin(a3)) * CHARIOT_R
		var yaw: Basis = GentleUtil.yaw_to(GentleUtil.tangent(a3))
		_chariot(sp, Transform3D(yaw, pos + Vector3(0.0, 0.14, 0.0)), chariot_tones[i])
		_pole(sp, pos + yaw * Vector3(0.0, 0.0, 0.0))
		for sx: float in [-0.28, 0.28]:
			chariot_seats.append(Transform3D(yaw, pos + Vector3(0.0, 0.14, 0.0) + yaw * Vector3(sx, 0.5, 0.2)))
	for p: Dictionary in places:
		var pp: Vector3 = Vector3(cos(float(p["a"])), 0.0, sin(float(p["a"]))) * float(p["r"])
		_pole(sp, pp)
	var spin_i: int = ContentUtil.add_part(result, sp, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y, 0.0)), -1, "spin", Vector3.UP, 0.9, 0.0, 0.0)
	for s: Transform3D in chariot_seats:
		ContentUtil.add_seat(result, spin_i, s)
	# Six coats. One mesh per coat, shared by the horses that wear it.
	var coats: Array[Dictionary] = [
		{"coat": "warm", "mane": "magenta", "blanket": "sky"},
		{"coat": "sky", "mane": "warm", "blanket": "yellow"},
		{"coat": "yellow", "mane": "magenta", "blanket": "magenta"},
		{"coat": "pink", "mane": "warm", "blanket": "sky"},
		{"coat": "mint", "mane": "yellow", "blanket": "magenta"},
		{"coat": "warm", "mane": "sky", "blanket": "yellow"},
	]
	var meshes: Array[ArrayMesh] = []
	var counts: Array[int] = []
	for cd: Dictionary in coats:
		var hk: MeshKit = MeshKit.new()
		_horse(hk, GentleUtil.gl(str(cd["coat"])), GentleUtil.gl(str(cd["mane"])), GentleUtil.gl(str(cd["blanket"])))
		meshes.append(hk.build())
		counts.append(hk.tri_count())
	for k: int in places.size():
		var p2: Dictionary = places[k]
		var a4: float = float(p2["a"])
		var hpos: Vector3 = Vector3(cos(a4), float(p2["y"]), sin(a4)) * Vector3(float(p2["r"]), 1.0, float(p2["r"]))
		var yaw2: Basis = GentleUtil.yaw_to(GentleUtil.tangent(a4))
		var ci: int = (k * 5 + int(p2["ring"]) * 2) % coats.size()
		var part: int = GentleUtil.add_shared_part(result, meshes[ci], counts[ci], Transform3D(yaw2, hpos), spin_i, "bob", Vector3.UP, 0.5, 0.28, 0.5 * float(k % 2))
		ContentUtil.add_seat(result, part, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, 0.0)))
	result.lights = lights
	return ContentUtil.finish(result, base)


# Static base: stepped platform, railing, steps, lamps, ticket booth and flags.
static func _base(kit: MeshKit) -> void:
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("magenta"), GentleUtil.gl("warm")])
	GentleUtil.round_base(kit, 5.55, 24, stripes, GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	GentleUtil.stairs(kit, Transform3D.IDENTITY, 5.95, 1.3, 2, 0.18, 0.3, GentleUtil.gl("sky"), GentleUtil.mt("gold"))
	var h: float = DECK_Y
	GentleUtil.ring_railing(kit, Vector3(0.0, h, 0.0), 5.5, 0.6, 32, PI * 0.5 - 0.32, PI * 0.5 + 0.32, GentleUtil.mt("gold"), GentleUtil.gl("warm"))
	var tops: Array[Vector3] = []
	for sx: float in [-1.7, 1.7]:
		tops.append(GentleUtil.lamp(kit, Vector3(sx, 0.0, 5.75), 1.5, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	GentleUtil.bunting(kit, tops[0] + Vector3(0.0, -0.1, 0.0), tops[1] + Vector3(0.0, -0.1, 0.0), 8, 0.35, 0.28, [GentleUtil.c("magenta"), GentleUtil.c("yellow"), GentleUtil.c("sky"), GentleUtil.c("white")])
	GentleUtil.booth(kit, Transform3D(Basis(Vector3.UP, 0.25), Vector3(-4.7, 0.0, 4.5)), GentleUtil.gl("sky"), GentleUtil.gl("magenta"), GentleUtil.gl("magenta"), GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(4.9, 0.0, 4.4), 2.6, Vector3(-0.7, 0.0, -0.7).normalized(), GentleUtil.c("yellow"), GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, Vector3(-5.3, 0.0, -3.0), 2.6, Vector3(0.7, 0.0, 0.7).normalized(), GentleUtil.c("magenta"), GentleUtil.mt("gold"))


# The deck that turns: a sunburst top, a gold band and inlaid rings.
static func _deck(kit: MeshKit) -> void:
	var burst: PackedColorArray = PackedColorArray([GentleUtil.gl("sky"), GentleUtil.gl("warm")])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(DECK_R, 0.0), Vector2(DECK_R, 0.14)]), 32, GentleUtil.mt("gold"), false)
	GentleUtil.flat_ring(kit, 0.14, 1.4, DECK_R, 32, GentleUtil.gl("sky"), burst)
	GentleUtil.flat_ring(kit, 0.16, 1.75, 1.95, 32, GentleUtil.mt("gold"))
	GentleUtil.flat_ring(kit, 0.16, 5.0, 5.2, 32, GentleUtil.gl("magenta"))
	GentleUtil.flat_ring(kit, 0.16, 4.0, 4.1, 32, GentleUtil.mt("gold"))
	GentleUtil.flat_ring(kit, 0.16, 2.8, 2.9, 32, GentleUtil.gl("yellow"))


# The mirror drum in the middle.
static func _drum(kit: MeshKit) -> void:
	var drum: PackedVector2Array = PackedVector2Array([Vector2(1.5, 0.14), Vector2(1.5, 0.55), Vector2(1.2, 0.75), Vector2(1.2, CY - 0.35), Vector2(1.45, CY - 0.1), Vector2(1.45, CY + 0.05), Vector2(0.0, CY + 0.05)])
	kit.lathe(Transform3D.IDENTITY, drum, 16, GentleUtil.gl("magenta"), false)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var yaw: Basis = Basis(Vector3.UP, atan2(out.x, out.z))
		var mid_y: float = (0.85 + CY - 0.45) * 0.5
		var hh: float = (CY - 0.45 - 0.85) * 0.5
		GentleUtil.bx(kit, Transform3D(yaw, out * 1.19 + Vector3(0.0, mid_y, 0.0)), Vector3(0.36, hh, 0.04), GentleUtil.mt("gold"))
		GentleUtil.bx(kit, Transform3D(yaw, out * 1.225 + Vector3(0.0, mid_y, 0.0)), Vector3(0.3, hh - 0.07, 0.03), GentleUtil.mt("silver"))
		var b: float = a + TAU / 16.0
		var edge: Vector3 = Vector3(cos(b), 0.0, sin(b))
		GentleUtil.rod(kit, edge * 1.3 + Vector3(0.0, 0.7, 0.0), edge * 1.3 + Vector3(0.0, CY - 0.3, 0.0), 0.06, GentleUtil.mt("gold"), 5)
	GentleUtil.bulbs_ring(kit, Vector3(0.0, 0.62, 0.0), 1.55, 16, 0.08, [GentleUtil.gw("yellow")])


# Two tier canopy with scalloped edges, a sky band, bulbs, pennants and a star.
static func _canopy(kit: MeshKit, lights: Array[Vector3]) -> void:
	var low: PackedColorArray = PackedColorArray([GentleUtil.gl("magenta"), GentleUtil.gl("warm")])
	var high: PackedColorArray = PackedColorArray([GentleUtil.gl("sky"), GentleUtil.gl("warm")])
	# Underside, then the lower sloped tier.
	GentleUtil.flat_ring(kit, CY, 1.4, 5.45, 24, GentleUtil.gl("sky"), PackedColorArray([GentleUtil.gl("sky"), GentleUtil.gl("yellow")]), false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, CY, 0.0)), PackedVector2Array([Vector2(5.45, 0.0), Vector2(5.2, 0.12), Vector2(3.85, 0.75)]), 24, GentleUtil.gl("magenta"), false, 0.0, low)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, CY, 0.0)), 5.45, 0.09, 24, 5, GentleUtil.mt("gold"))
	GentleUtil.scallops(kit, CY, 5.45, 24, 0.55, [GentleUtil.gl("yellow"), GentleUtil.gl("sky")], 0.08)
	for i: int in 24:
		var a: float = TAU * (float(i) + 0.5) / 24.0
		GentleUtil.bulb(kit, Vector3(cos(a) * 5.56, CY - 0.47, sin(a) * 5.56), 0.1, GentleUtil.gw("yellow"))
	for i: int in 12:
		var a2: float = TAU * float(i) / 12.0
		lights.append(Vector3(cos(a2) * 5.6, DECK_Y + CY - 0.45, sin(a2) * 5.6))
	# The sky band between the tiers, with gold ribs.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, CY + 0.75, 0.0)), PackedVector2Array([Vector2(3.85, 0.0), Vector2(3.85, 0.45)]), 24, GentleUtil.gs("sky"), false)
	for i: int in 12:
		var a3: float = TAU * float(i) / 12.0
		var out: Vector3 = Vector3(cos(a3), 0.0, sin(a3))
		GentleUtil.rod(kit, out * 3.88 + Vector3(0.0, CY + 0.75, 0.0), out * 3.88 + Vector3(0.0, CY + 1.2, 0.0), 0.06, GentleUtil.mt("gold"), 4)
		var ang: float = a3 + TAU / 24.0
		var oo: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var medal: Color = GentleUtil.gl("yellow") if i % 2 == 0 else GentleUtil.gl("magenta")
		kit.cylinder(oo * 3.84 + Vector3(0.0, CY + 0.97, 0.0), oo * 3.95 + Vector3(0.0, CY + 0.97, 0.0), 0.17, 0.17, 8, medal, true, false)
		GentleUtil.bulb(kit, out * 3.95 + Vector3(0.0, CY + 0.97, 0.0), 0.07, GentleUtil.gw("white"))
		# A gold rib down the lower roof.
		GentleUtil.rod(kit, out * 5.25 + Vector3(0.0, CY + 0.13, 0.0), out * 3.9 + Vector3(0.0, CY + 0.78, 0.0), 0.05, GentleUtil.mt("gold"), 4)
	for yy: float in [CY + 0.75, CY + 1.2]:
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, yy, 0.0)), 3.88, 0.08, 24, 5, GentleUtil.mt("gold"))
	# Upper dome.
	GentleUtil.dome(kit, Vector3(0.0, CY + 1.2, 0.0), 3.9, 1.5, 24, 6, GentleUtil.gl("sky"), high)
	# Pennants on the lower roof.
	var pcols: Array[String] = ["yellow", "magenta", "sky"]
	for i: int in 12:
		var a4: float = TAU * (float(i) + 0.5) / 12.0
		var roof_r: float = 4.6
		var roof_y: float = CY + 0.4
		var base: Vector3 = Vector3(cos(a4) * roof_r, roof_y, sin(a4) * roof_r)
		GentleUtil.flag_pole(kit, base, 0.9, GentleUtil.tangent(a4), GentleUtil.c(pcols[i % 3]), GentleUtil.mt("gold"))
	# Finial: gold ball, spire and two crossed stars.
	var top_y: float = CY + 2.65
	kit.sphere(Vector3(0.0, top_y + 0.1, 0.0), 0.32, GentleUtil.mt("gold"), 8, 5, true)
	GentleUtil.rod(kit, Vector3(0.0, top_y + 0.3, 0.0), Vector3(0.0, top_y + 1.2, 0.0), 0.05, GentleUtil.mt("gold"), 4)
	GentleUtil.star(kit, Vector3(0.0, top_y + 1.0, -0.04), Vector3(0.0, 0.0, 1.0), 0.55, 0.08, GentleUtil.gw("yellow"))
	GentleUtil.star(kit, Vector3(-0.04, top_y + 1.0, 0.0), Vector3(1.0, 0.0, 0.0), 0.55, 0.08, GentleUtil.gw("yellow"))
	lights.append(Vector3(0.0, DECK_Y + top_y + 1.0, 0.0))


# A gold pole with a collar at the deck.
static func _pole(kit: MeshKit, pos: Vector3) -> void:
	kit.cylinder(pos + Vector3(0.0, 0.14, 0.0), pos + Vector3(0.0, CY, 0.0), 0.055, 0.055, 5, GentleUtil.mt("gold"), false, true)
	kit.sphere(pos + Vector3(0.0, 0.2, 0.0), 0.12, GentleUtil.mt("gold"), 6, 3, true)


# A swan chariot. xf puts its floor at the origin, front toward local -Z.
static func _chariot(kit: MeshKit, xf: Transform3D, tone_key: String) -> void:
	var body: Color = GentleUtil.gl(tone_key)
	var white: Color = GentleUtil.gl("warm")
	var gold: Color = GentleUtil.mt("gold")
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.0)), Vector3(0.52, 0.06, 0.82), gold)
	for sx: float in [-1.0, 1.0]:
		GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(sx * 0.52, 0.5, 0.05)), Vector3(0.06, 0.26, 0.7), body)
		GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(sx * 0.52, 0.78, 0.05)), Vector3(0.08, 0.03, 0.72), gold)
		kit.sphere(xf * Vector3(sx * 0.5, 0.55, -0.1), 0.34, white, 6, 4, true, Vector3(0.18, 1.0, 1.5))
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.78)), Vector3(0.52, 0.4, 0.06), body)
	kit.sphere(xf * Vector3(0.0, 1.15, 0.78), 0.14, gold, 6, 4, true)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.32, 0.15)), Vector3(0.4, 0.05, 0.5), GentleUtil.gl("navy"))
	# The swan: neck, head, beak.
	GentleUtil.rod(kit, xf * Vector3(0.0, 0.4, -0.72), xf * Vector3(0.0, 0.9, -0.95), 0.1, white, 6)
	GentleUtil.rod(kit, xf * Vector3(0.0, 0.9, -0.95), xf * Vector3(0.0, 1.2, -0.85), 0.085, white, 6)
	kit.sphere(xf * Vector3(0.0, 1.27, -0.88), 0.14, white, 6, 4, true)
	kit.cylinder(xf * Vector3(0.0, 1.25, -1.0), xf * Vector3(0.0, 1.22, -1.22), 0.06, 0.0, 5, GentleUtil.gl("orange"), false, true)
	for sx2: float in [-1.0, 1.0]:
		kit.sphere(xf * Vector3(sx2 * 0.1, 1.31, -0.95), 0.03, GentleUtil.gl("navy"), 4, 3, true)


# A painted horse. Forward is -Z. The rider sits at about y 0.4, the pole at the origin.
static func _horse(kit: MeshKit, coat: Color, mane: Color, blanket: Color) -> void:
	var start: int = kit.size()
	var gold: Color = GentleUtil.mt("gold")
	var dark: Color = GentleUtil.gl("navy")
	kit.sphere(Vector3(0.0, 0.0, 0.0), 1.0, coat, 7, 4, true, Vector3(0.3, 0.32, 0.62))
	kit.sphere(Vector3(0.0, 0.04, -0.42), 1.0, coat, 6, 4, true, Vector3(0.28, 0.33, 0.3))
	kit.sphere(Vector3(0.0, 0.02, 0.45), 1.0, coat, 6, 4, true, Vector3(0.29, 0.33, 0.3))
	kit.sphere(Vector3(0.0, 0.48, -0.64), 1.0, coat, 6, 4, true, Vector3(0.17, 0.42, 0.17), Basis(Vector3.RIGHT, -0.6))
	kit.sphere(Vector3(0.0, 0.86, -1.02), 1.0, coat, 6, 4, true, Vector3(0.15, 0.15, 0.32), Basis(Vector3.RIGHT, -0.45))
	kit.sphere(Vector3(0.0, 0.71, -1.29), 1.0, tone_coat(coat), 5, 3, true, Vector3(0.12, 0.1, 0.13))
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 0.07, 0.98, -0.9), Vector3(sx * 0.08, 1.16, -0.88), 0.05, 0.0, 4, coat, false, true)
		kit.quad_flat(Vector3(sx * 0.15, 0.93, -1.08), Vector3(sx * 0.15, 0.93, -1.0), Vector3(sx * 0.15, 0.87, -1.0), Vector3(sx * 0.15, 0.87, -1.08), dark, Vector3(sx, 0.0, 0.0))
		# Legs: front reaching, back kicked out. Hooves are gold.
		kit.cylinder(Vector3(sx * 0.15, -0.15, -0.42), Vector3(sx * 0.15, -0.4, -0.72), 0.085, 0.06, 4, coat, false, true)
		kit.cylinder(Vector3(sx * 0.15, -0.4, -0.72), Vector3(sx * 0.15, -0.68, -0.58), 0.06, 0.045, 4, coat, false, true)
		kit.cylinder(Vector3(sx * 0.15, -0.68, -0.58), Vector3(sx * 0.15, -0.76, -0.55), 0.06, 0.07, 4, gold, false, true)
		kit.cylinder(Vector3(sx * 0.15, -0.12, 0.45), Vector3(sx * 0.15, -0.45, 0.65), 0.1, 0.065, 4, coat, false, true)
		kit.cylinder(Vector3(sx * 0.15, -0.45, 0.65), Vector3(sx * 0.15, -0.72, 0.5), 0.065, 0.045, 4, coat, false, true)
		kit.cylinder(Vector3(sx * 0.15, -0.72, 0.5), Vector3(sx * 0.15, -0.8, 0.47), 0.06, 0.07, 4, gold, false, true)
	# Mane down the back of the neck, a forelock and the tail.
	var bottom: Vector3 = Vector3(0.0, 0.13, -0.4)
	var top: Vector3 = Vector3(0.0, 0.83, -0.88)
	var perp: Vector3 = Vector3(0.0, 0.565, 0.825)
	for t: float in [0.2, 0.45, 0.7, 0.95]:
		var p: Vector3 = bottom.lerp(top, t) + perp * 0.15
		GentleUtil.bx(kit, Transform3D(Basis(Vector3.RIGHT, -0.6), p), Vector3(0.05, 0.12, 0.09), mane)
	GentleUtil.bx(kit, Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0.0, 1.0, -0.99)), Vector3(0.04, 0.1, 0.07), mane)
	kit.cylinder(Vector3(0.0, 0.22, 0.7), Vector3(0.0, -0.05, 1.02), 0.11, 0.07, 5, mane, false, true)
	kit.cylinder(Vector3(0.0, -0.05, 1.02), Vector3(0.0, -0.5, 1.0), 0.07, 0.0, 5, mane, false, true)
	# Saddle blanket, saddle and a gold chest strap.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.04)), Vector3(0.32, 0.03, 0.28), blanket)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.37, 0.1)), Vector3(0.2, 0.05, 0.2), GentleUtil.gl("red"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.44, 0.3)), Vector3(0.18, 0.07, 0.04), GentleUtil.gl("red"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, -0.52)), Vector3(0.31, 0.03, 0.05), gold)
	kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(HORSE_SCALE, HORSE_SCALE, HORSE_SCALE)), Vector3.ZERO))


static func tone_coat(c: Color) -> Color:
	return GentleUtil.tone(c, -0.08)
