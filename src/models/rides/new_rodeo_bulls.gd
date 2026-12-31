# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Rodeo Bulls, 4 by 4 tiles. Eight round bucking bulls run nose to tail on
## barrels round a barber pole, under a roof of ribs and bunting that ends in
## a sheriff star. A sand ring with a fence, a saloon, a scoreboard, a water
## tower and a windmill stand in the four corners, so every side has a front.
## Palette: wood brown, cream, red, orange, sun yellow, teal and gold.
## Seats: 8 bulls with 2 riders each. Parts: 0 the turning hub, 1 to 8 the
## bulls (pitch), 9 and 10 the saloon doors, 11 the windmill, 12 the weather
## vane.

const U: GDScript = preload("res://src/models/rides/new_util_d.gd")
const HUB_Y: float = 0.3
const PED_H: float = 0.72
const ARM_R: float = 5.1
const POST_R: float = 6.1
const RIM_Y: float = 3.9
const TOP_Y: float = 6.2
const SAND_R: float = 7.3
const BULLS: int = 8
const SALOON_A: float = PI * 1.25
const SALOON_GAP: float = 0.5
const SALOON_R: float = 8.1


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	var lights: Array[Vector3] = []
	_sand(base)
	_fence(base)
	_saloon(base, result, lights)
	_scoreboard(base, Vector3(6.3, 0.0, -6.3), lights)
	_water_tower(base, Vector3(0.0, 0.0, -7.4))
	_windmill(base, result, Vector3(6.4, 0.0, 6.4))
	_yard_props(base)
	# The turning hub.
	var hub: MeshKit = MeshKit.new()
	_hub(hub)
	var hub_i: int = ContentUtil.add_part(result, hub, Transform3D(Basis.IDENTITY, Vector3(0.0, HUB_Y, 0.0)), -1, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	# Eight bulls. Coat, horn, blanket, patch.
	var looks: Array[Array] = [
		["red", "warm", "yellow", "warm"], ["royal", "warm", "yellow", "warm"], ["orange", "warm", "navy", "warm"], ["teal", "warm", "yellow", "warm"],
		["magenta", "warm", "yellow", "warm"], ["violet", "warm", "yellow", "warm"], ["leaf2", "warm", "navy", "warm"], ["sky", "warm", "navy", "warm"],
	]
	for i: int in BULLS:
		var a: float = TAU * float(i) / float(BULLS)
		var look: Array = looks[i]
		var bk: MeshKit = MeshKit.new()
		_bull(bk, GentleUtil.gl(str(look[0])), GentleUtil.gl(str(look[1])), GentleUtil.gl(str(look[2])), GentleUtil.gl(str(look[3])))
		var pos: Vector3 = Vector3(cos(a) * ARM_R, PED_H + 0.12, sin(a) * ARM_R)
		bk.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.55, 1.55, 1.05)), Vector3.ZERO))
		var part: int = ContentUtil.add_part(result, bk, Transform3D(U.forward_tangent(a), pos), hub_i, "swing", Vector3.RIGHT, 0.85 + 0.07 * float(i % 3), 0.42, 0.5 * float(i % 2) + 0.04 * float(i))
		ContentUtil.add_seat(result, part, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.95, 0.65)))
		ContentUtil.add_seat(result, part, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.95, 0.0)))
	for idle_i: int in range(BULLS + 1, result.parts.size()):
		ContentUtil.set_idle(result, idle_i, 0.6)
	lights.resize(mini(4, lights.size()))
	result.lights = lights
	return ContentUtil.finish(result, base)


# The sand ring: golden sand, raked rings, a plank skirt and a wooden step.
static func _sand(kit: MeshKit) -> void:
	var sand: Color = GentleUtil.tone(GentleUtil.gl("paving"), -0.05)
	var sand2: Color = GentleUtil.tone(sand, -0.05)
	var wood: Color = GentleUtil.gl("wood")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(SAND_R + 0.35, 0.0), Vector2(SAND_R + 0.35, 0.22), Vector2(SAND_R + 0.15, 0.28)]), 28, wood, false, 0.0, PackedColorArray([wood, GentleUtil.tone(wood, -0.12)]))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.28, 0.0)), PackedVector2Array([Vector2(SAND_R + 0.15, 0.0), Vector2(0.0, 0.0)]), 28, sand, false, 0.0, PackedColorArray([sand, sand2]))


# A post and rail fence with a gate arch and a star at the front (+Z).
static func _fence(kit: MeshKit) -> void:
	var wood: Color = GentleUtil.gl("wood_dark")
	var rail: Color = GentleUtil.gl("wood")
	var posts: int = 14
	var gap: float = 0.34
	for i: int in posts:
		var a: float = TAU * float(i) / float(posts)
		if absf(a - PI * 0.5) < gap or absf(angle_difference(a, SALOON_A)) < SALOON_GAP:
			continue
		var p: Vector3 = Vector3(cos(a) * (SAND_R + 0.0), 0.28, sin(a) * (SAND_R + 0.0))
		kit.cylinder(p, p + Vector3(0.0, 1.0, 0.0), 0.09, 0.075, 4, wood, false, true)
	GentleUtil.arc_tube(kit, Vector3(0.0, 0.95, 0.0), SAND_R, PI * 0.5 + gap, SALOON_A - SALOON_GAP, 10, 0.06, rail, 4)
	GentleUtil.arc_tube(kit, Vector3(0.0, 0.95, 0.0), SAND_R, SALOON_A + SALOON_GAP, PI * 0.5 + TAU - gap, 10, 0.06, rail, 4)
	# Gate: two tall posts, a beam and a star.
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (SAND_R * sin(gap) + 0.2)
		var z: float = sqrt(SAND_R * SAND_R - x * x)
		kit.cylinder(Vector3(x, 0.28, z), Vector3(x, 3.0, z), 0.16, 0.13, 5, wood, false, true)
		kit.sphere(Vector3(x, 3.05, z), 0.2, GentleUtil.mt("gold"), 5, 3, true)
		U.dot(kit, Vector3(x, 0.9, z + 0.18), 0.08, GentleUtil.gw("yellow"))
	var gz: float = sqrt(SAND_R * SAND_R - pow(SAND_R * sin(gap) + 0.2, 2.0))
	var gx: float = SAND_R * sin(gap) + 0.2
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.75, gz)), Vector3(gx + 0.1, 0.14, 0.12), wood)
	U.badge(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.35, gz)), 0.55, 0.12, GentleUtil.gw("yellow"))
	for i: int in 5:
		var x2: float = -gx + (2.0 * gx) * (float(i) + 0.5) / 5.0
		U.dot(kit, Vector3(x2, 2.52, gz + 0.1), 0.07, GentleUtil.gw("orange") if i % 2 == 0 else GentleUtil.gw("yellow"))


# The turning hub: barrel drum, spokes, plank ring, posts, ribs, bunting, pole and star.
static func _hub(kit: MeshKit) -> void:
	var red: Color = GentleUtil.gl("red")
	var cream: Color = GentleUtil.gl("warm")
	var gold: Color = GentleUtil.mt("gold")
	var wood: Color = GentleUtil.gl("wood")
	var stripes: PackedColorArray = PackedColorArray([red, cream])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.7, 0.0), Vector2(1.7, 0.45), Vector2(1.35, 0.8), Vector2(0.45, 0.85)]), 16, red, false, 0.0, stripes)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0)), 1.72, 0.07, 16, 4, gold)
	# Plank ring under the bulls and the spokes to it.
	var planks: PackedColorArray = PackedColorArray([wood, GentleUtil.tone(wood, 0.05)])
	GentleUtil.flat_ring(kit, 0.2, 3.95, 5.65, 28, wood, planks)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(5.65, 0.0), Vector2(5.65, 0.2)]), 28, gold, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.95, 0.2), Vector2(3.95, 0.0)]), 28, gold, false)
	for i: int in BULLS:
		var a: float = TAU * float(i) / float(BULLS)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var yaw: Basis = Basis(Vector3.UP, atan2(out.x, out.z))
		GentleUtil.bx(kit, Transform3D(yaw, out * 2.85 + Vector3(0.0, 0.17, 0.0)), Vector3(0.3, 0.1, 1.1), wood)
		# A barrel for the bull.
		kit.lathe(Transform3D(Basis.IDENTITY, out * ARM_R + Vector3(0.0, 0.0, 0.0)), PackedVector2Array([Vector2(0.0, 0.2), Vector2(0.5, 0.2), Vector2(0.62, 0.45), Vector2(0.5, PED_H), Vector2(0.0, PED_H)]), 6, GentleUtil.gl("wood_dark"), true)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, out * ARM_R + Vector3(0.0, 0.45, 0.0)), 0.62, 0.05, 6, 3, gold)
		kit.sphere(out * ARM_R + Vector3(0.0, PED_H + 0.04, 0.0), 0.2, gold, 5, 3, true)
		# A post between this bull and the next, a bulb ring on the rim, a rib to the pole.
		var b: float = a + TAU / float(BULLS) * 0.5
		var pd: Vector3 = Vector3(cos(b) * POST_R, 0.0, sin(b) * POST_R)
		kit.cylinder(pd + Vector3(0.0, 0.2, 0.0), pd + Vector3(0.0, RIM_Y, 0.0), 0.07, 0.06, 4, gold, false, true)
		kit.sphere(pd + Vector3(0.0, RIM_Y + 0.05, 0.0), 0.16, gold, 5, 3, true)
		GentleUtil.rod(kit, pd + Vector3(0.0, RIM_Y + 0.05, 0.0), Vector3(0.0, TOP_Y - 0.4, 0.0), 0.045, cream if i % 2 == 0 else red, 4)
		GentleUtil.flag_pole(kit, pd + Vector3(0.0, RIM_Y + 0.1, 0.0), 0.9, GentleUtil.tangent(b), GentleUtil.c("yellow") if i % 2 == 0 else GentleUtil.c("red"), gold)
		# Bunting along the rim to the next post.
		var nb: float = b + TAU / float(BULLS)
		var pn: Vector3 = Vector3(cos(nb) * POST_R, RIM_Y, sin(nb) * POST_R)
		GentleUtil.bunting(kit, pd + Vector3(0.0, RIM_Y, 0.0), pn, 4, 0.35, 0.3, [GentleUtil.c("red"), GentleUtil.c("yellow"), GentleUtil.c("teal"), GentleUtil.c("warm")])
	GentleUtil.arc_tube(kit, Vector3(0.0, RIM_Y, 0.0), POST_R, 0.0, TAU, 24, 0.07, gold, 3)
	var bulbs: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("orange")]
	U.dots_ring(kit, RIM_Y - 0.1, POST_R, 16, 0.09, bulbs)
	U.dots_ring(kit, 0.32, 5.55, 16, 0.08, bulbs)
	# The barber pole and its crown.
	var bands: int = 6
	for k: int in bands:
		var y0: float = 0.8 + (TOP_Y - 1.6) * float(k) / float(bands)
		var y1: float = 0.8 + (TOP_Y - 1.6) * float(k + 1) / float(bands)
		kit.cylinder(Vector3(0.0, y0, 0.0), Vector3(0.0, y1, 0.0), 0.34, 0.32 if k < bands - 1 else 0.3, 6, red if k % 2 == 0 else cream, false, true)
	kit.sphere(Vector3(0.0, TOP_Y - 0.7, 0.0), 0.5, gold, 7, 4, true)
	kit.cylinder(Vector3(0.0, TOP_Y - 0.6, 0.0), Vector3(0.0, TOP_Y + 0.4, 0.0), 0.12, 0.08, 5, gold, false, true)
	var star_y: float = TOP_Y + 1.1
	U.badge(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, star_y, 0.0)), 0.85, 0.14, GentleUtil.gw("yellow"))
	U.badge(kit, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, star_y, 0.0)), 0.85, 0.14, GentleUtil.gw("yellow"))
	for i2: int in 4:
		var aa: float = TAU * float(i2) / 4.0
		U.dot(kit, Vector3(cos(aa) * 0.5, TOP_Y - 0.55, sin(aa) * 0.5), 0.08, GentleUtil.gw("white"))


# One bull. Pivot at the middle of the pedestal top. Forward is -Z. Body bottom 0.15.
static func _bull(kit: MeshKit, coat: Color, horn: Color, blanket: Color, patch: Color) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var nose: Color = GentleUtil.gl("blush")
	var s0: int = kit.size()
	kit.sphere(Vector3(0.0, 0.7, 0.1), 1.0, coat, 7, 4, true, Vector3(0.64, 0.56, 1.1))
	kit.sphere(Vector3(0.0, 0.8, 0.72), 1.0, coat, 6, 4, true, Vector3(0.6, 0.56, 0.6))
	kit.sphere(Vector3(0.0, 1.02, -0.78), 1.0, coat, 6, 3, true, Vector3(0.58, 0.5, 0.5))
	kit.sphere(Vector3(0.0, 0.84, -1.5), 1.0, coat, 6, 4, true, Vector3(0.38, 0.4, 0.46))
	kit.sphere(Vector3(0.0, 0.5, 0.0), 1.0, patch, 5, 2, true, Vector3(0.67, 0.2, 0.5))
	kit.paint_from(s0, 0, coat)
	var s1: int = kit.size()
	# Face: snout, nose ring, horns, ears, eyes.
	kit.sphere(Vector3(0.0, 0.66, -1.9), 1.0, nose, 5, 3, true, Vector3(0.27, 0.22, 0.24))
	kit.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.56, -2.1)), 0.1, 0.025, gold, 6, 3)
	for sx2: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx2 * 0.3, 1.1, -1.42), Vector3(sx2 * 0.78, 1.38, -1.46), 0.08, 0.02, 5, horn, false, true)
		kit.cylinder(Vector3(sx2 * 0.78, 1.38, -1.46), Vector3(sx2 * 0.9, 1.62, -1.52), 0.04, 0.01, 3, horn, false, true)
		kit.sphere(Vector3(sx2 * 0.42, 1.02, -1.3), 1.0, coat, 4, 2, true, Vector3(0.17, 0.09, 0.12))
	U.eyes(kit, Vector3(0.0, 0.98, -1.78), 0.2, 0.075)
	# Tail with a tuft.
	kit.cylinder(Vector3(0.0, 0.95, 1.25), Vector3(0.0, 0.5, 1.5), 0.05, 0.035, 3, coat, false, true)
	kit.sphere(Vector3(0.0, 0.4, 1.52), 1.0, patch, 4, 3, true, Vector3(0.09, 0.17, 0.09))
	kit.paint_from(s1, 2, horn)
	var s2: int = kit.size()
	# Blanket, saddles and hand bars.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.22, 0.3)), Vector3(0.7, 0.05, 0.55), blanket)
	for sz: float in [0.62, 0.0]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.28, sz + 0.04)), Vector3(0.3, 0.05, 0.26), GentleUtil.gl("wood_dark"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.4, sz + 0.28)), Vector3(0.3, 0.1, 0.03), GentleUtil.gl("wood_dark"))
		GentleUtil.rod(kit, Vector3(-0.34, 1.3, sz - 0.28), Vector3(-0.34, 1.62, sz - 0.28), 0.03, gold, 3)
		GentleUtil.rod(kit, Vector3(0.34, 1.3, sz - 0.28), Vector3(0.34, 1.62, sz - 0.28), 0.03, gold, 3)
		GentleUtil.rod(kit, Vector3(-0.34, 1.62, sz - 0.28), Vector3(0.34, 1.62, sz - 0.28), 0.035, gold, 4)
	kit.paint_from(s2, 1, blanket)


# The saloon in the back left corner, its front toward the ring.
static func _saloon(kit: MeshKit, result: ModelResult, lights: Array[Vector3]) -> void:
	var a: float = SALOON_A
	var at: Vector3 = Vector3(cos(a) * SALOON_R, 0.0, sin(a) * SALOON_R)
	var xf: Transform3D = Transform3D(U.face_center(a), at)
	var wood: Color = GentleUtil.gl("wood")
	var dark: Color = GentleUtil.gl("wood_dark")
	var cream: Color = GentleUtil.gl("warm")
	var teal: Color = GentleUtil.gl("teal")
	var red: Color = GentleUtil.gl("red")
	var gold: Color = GentleUtil.mt("gold")
	GentleUtil.bv(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.4)), Vector3(2.6, 0.1, 2.2), dark)
	GentleUtil.bv(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.7, -0.3)), Vector3(2.2, 1.5, 1.3), wood)
	GentleUtil.bv(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.1, -0.5)), Vector3(2.0, 1.0, 1.1), GentleUtil.tone(wood, 0.12))
	# Plank lines on the front and the false front above them.
	for k: int in 3:
		GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8 + float(k) * 0.9, 1.02)), Vector3(2.2, 0.03, 0.03), dark)
	var front: PackedVector2Array = PackedVector2Array([Vector2(-2.2, 0.0), Vector2(2.2, 0.0), Vector2(2.2, 1.9), Vector2(1.5, 2.3), Vector2(0.9, 2.3), Vector2(0.9, 2.7), Vector2(0.0, 3.3), Vector2(-0.9, 2.7), Vector2(-0.9, 2.3), Vector2(-1.5, 2.3), Vector2(-2.2, 1.9)])
	kit.plate(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.35, 0.85)), front, 0.24, cream)
	U.badge_round(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.0, 1.0)), 0.55, teal, GentleUtil.gw("yellow"))
	U.board(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.35, 1.04)), Vector2(2.2, 0.55), red, gold)
	# Windows upstairs, a balcony, a porch with an awning and steps.
	for sx: float in [-1.2, 1.2]:
		U.win(kit, xf * Transform3D(Basis.IDENTITY, Vector3(sx, 3.2, 1.06)), Vector2(0.6, 0.9), cream, GentleUtil.gw("yellow"))
		U.win(kit, xf * Transform3D(Basis.IDENTITY, Vector3(sx, 1.9, 1.05)), Vector2(0.7, 0.8), teal, GentleUtil.gw("orange"))
	kit.awning(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.55, 1.0)), 4.4, 1.5, 0.45, 8, red, cream)
	for sx2: float in [-2.1, 2.1]:
		GentleUtil.rod(kit, xf * Vector3(sx2, 0.2, 2.4), xf * Vector3(sx2, 2.2, 2.4), 0.07, dark, 4)
	kit.stairs(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 2.3)), 1.5, 0.2, 0.5, 2, dark)
	GentleUtil.railing(kit, xf * Vector3(-2.1, 0.2, 2.35), xf * Vector3(-0.9, 0.2, 2.35), 0.7, gold, dark)
	GentleUtil.railing(kit, xf * Vector3(0.9, 0.2, 2.35), xf * Vector3(2.1, 0.2, 2.35), 0.7, gold, dark)
	# The back wall: planks, a door, two windows, a lantern and a stack of crates.
	var back: Basis = Basis(Vector3.UP, PI)
	for k2: int in 5:
		GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5 + float(k2) * 0.65, -1.62)), Vector3(2.2, 0.03, 0.03), dark)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, -1.63)), Vector3(0.55, 0.95, 0.03), dark)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, -1.66)), Vector3(0.42, 0.82, 0.02), teal)
	kit.sphere(xf * Vector3(0.3, 1.0, -1.7), 0.05, gold, 4, 2, true)
	for sx3: float in [-1.4, 1.4]:
		U.win(kit, xf * Transform3D(back, Vector3(sx3, 1.9, -1.64)), Vector2(0.6, 0.7), cream, GentleUtil.gw("orange"))
	for sx4: float in [-0.9, 0.9]:
		U.win(kit, xf * Transform3D(back, Vector3(sx4, 4.1, -1.62)), Vector2(0.5, 0.6), teal, GentleUtil.gw("yellow"))
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.15, -1.65)), Vector3(2.3, 0.1, 0.12), gold)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(1.8, 0.45, -1.95)), Vector3(0.45, 0.45, 0.3), GentleUtil.gl("wood"))
	GentleUtil.bx(kit, xf * Transform3D(Basis(Vector3.UP, 0.3), Vector3(1.6, 1.3, -1.95)), Vector3(0.38, 0.38, 0.3), GentleUtil.gl("wood_dark"))
	lights.append(xf * Vector3(0.0, 2.6, -1.8))
	# Swing doors (parts) and a chimney, a lantern, a barrel and a hitching rail.
	var door_a: MeshKit = MeshKit.new()
	GentleUtil.bx(door_a, Transform3D(Basis.IDENTITY, Vector3(0.38, 0.0, 0.0)), Vector3(0.36, 0.38, 0.03), teal)
	GentleUtil.bx(door_a, Transform3D(Basis.IDENTITY, Vector3(0.38, 0.0, 0.035)), Vector3(0.28, 0.3, 0.012), GentleUtil.tone(teal, 0.25))
	var door_b: MeshKit = MeshKit.new()
	GentleUtil.bx(door_b, Transform3D(Basis.IDENTITY, Vector3(-0.38, 0.0, 0.0)), Vector3(0.36, 0.38, 0.03), teal)
	GentleUtil.bx(door_b, Transform3D(Basis.IDENTITY, Vector3(-0.38, 0.0, 0.035)), Vector3(0.28, 0.3, 0.012), GentleUtil.tone(teal, 0.25))
	ContentUtil.add_part(result, door_a, xf * Transform3D(Basis.IDENTITY, Vector3(-0.78, 0.95, 1.06)), -1, "swing", Vector3.UP, 0.55, 0.6, 0.0)
	ContentUtil.add_part(result, door_b, xf * Transform3D(Basis.IDENTITY, Vector3(0.78, 0.95, 1.06)), -1, "swing", Vector3.UP, 0.55, 0.6, 0.5)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.95, 1.02)), Vector3(0.8, 0.5, 0.02), GentleUtil.gl("navy"))
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(1.4, 5.4, -1.2)), Vector3(0.28, 0.6, 0.28), GentleUtil.gl("coral"), 0.0)
	var lamp_top: Vector3 = GentleUtil.lamp(kit, xf * Vector3(2.3, 0.2, 2.2), 1.9, gold, GentleUtil.gw("yellow"))
	lights.append(lamp_top)
	lights.append(xf * Vector3(0.0, 3.2, 1.3))
	kit.lathe(Transform3D(Basis.IDENTITY, xf * Vector3(-1.7, 0.2, 2.9)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0.0), Vector2(0.46, 0.4), Vector2(0.38, 0.8), Vector2(0.0, 0.8)]), 7, GentleUtil.gl("orange"), true)
	GentleUtil.rod(kit, xf * Vector3(-1.2, 0.2, 3.1), xf * Vector3(-1.2, 1.0, 3.1), 0.05, dark, 4)
	GentleUtil.rod(kit, xf * Vector3(1.2, 0.2, 3.1), xf * Vector3(1.2, 1.0, 3.1), 0.05, dark, 4)
	GentleUtil.rod(kit, xf * Vector3(-1.2, 0.95, 3.1), xf * Vector3(1.2, 0.95, 3.1), 0.05, dark, 4)
	# The weather vane: a gold bull on the false front.
	var vane: MeshKit = MeshKit.new()
	vane.cylinder(Vector3.ZERO, Vector3(0.0, 0.5, 0.0), 0.03, 0.03, 4, gold, false, true)
	vane.sphere(Vector3(0.0, 0.8, 0.0), 1.0, gold, 5, 3, true, Vector3(0.12, 0.22, 0.5))
	vane.sphere(Vector3(0.0, 0.95, -0.55), 1.0, gold, 5, 3, true, Vector3(0.1, 0.12, 0.16))
	vane.cylinder(Vector3(-0.12, 1.0, -0.6), Vector3(-0.3, 1.18, -0.6), 0.03, 0.01, 4, gold, false, true)
	vane.cylinder(Vector3(0.12, 1.0, -0.6), Vector3(0.3, 1.18, -0.6), 0.03, 0.01, 4, gold, false, true)
	ContentUtil.add_part(result, vane, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 6.65, 0.85)), -1, "swing", Vector3.UP, 0.12, 0.8, 0.0)


# A scoreboard on two posts with five score stars and a ring of bulbs.
static func _scoreboard(kit: MeshKit, at: Vector3, lights: Array[Vector3]) -> void:
	var a: float = atan2(at.z, at.x)
	var xf: Transform3D = Transform3D(U.face_center(a), at)
	var navy: Color = GentleUtil.gl("navy")
	var gold: Color = GentleUtil.mt("gold")
	for sx: float in [-1.5, 1.5]:
		kit.cylinder(xf * Vector3(sx, 0.0, 0.0), xf * Vector3(sx, 3.4, 0.0), 0.14, 0.11, 5, GentleUtil.gl("wood_dark"), true, true)
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.9, 0.0)), Vector3(2.0, 0.85, 0.14), navy, 0.0)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.88, 0.0)), Vector3(2.1, 0.12, 0.2), gold)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.92, 0.0)), Vector3(2.1, 0.12, 0.2), gold)
	for i: int in 5:
		var x: float = -1.4 + 0.7 * float(i)
		var lit: bool = i < 4
		kit.star(xf * Transform3D(Basis.IDENTITY, Vector3(x, 3.9, 0.0)), 0.3, 0.4, GentleUtil.gw("yellow") if lit else GentleUtil.gl("silver"), 5, 0.5)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.25, 0.0)), Vector3(1.9, 0.05, 0.16), GentleUtil.gw("orange"))
	lights.append(xf * Vector3(0.0, 3.9, 0.5))


# A water tower: a barrel tank with a red roof on four legs.
static func _water_tower(kit: MeshKit, at: Vector3) -> void:
	var wood: Color = GentleUtil.gl("wood")
	var dark: Color = GentleUtil.gl("wood_dark")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.cylinder(at + Vector3(sx * 1.1, 0.0, sz * 1.1), at + Vector3(sx * 0.7, 3.6, sz * 0.7), 0.13, 0.1, 5, dark, true, true)
	for y: float in [1.4, 2.7]:
		var f: float = 1.1 - 0.4 * (y / 3.6)
		for k: int in 4:
			var a0: float = PI * 0.25 + PI * 0.5 * float(k)
			var a1: float = a0 + PI * 0.5
			GentleUtil.rod(kit, at + Vector3(cos(a0), y, sin(a0)) * f * 1.414, at + Vector3(cos(a1), y, sin(a1)) * f * 1.414, 0.05, dark, 4)
	kit.lathe(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 3.6, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.18, 0.5), Vector2(1.18, 1.3), Vector2(1.0, 1.8), Vector2(0.0, 1.8)]), 10, wood, true)
	for y2: float in [0.35, 1.3]:
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 3.6 + y2, 0.0)), 1.15, 0.05, 10, 4, GentleUtil.mt("gold"))
	kit.cylinder(at + Vector3(0.0, 5.4, 0.0), at + Vector3(0.0, 6.5, 0.0), 1.35, 0.0, 10, GentleUtil.gl("red"), true, false)
	GentleUtil.bulb(kit, at + Vector3(0.0, 6.55, 0.0), 0.12, GentleUtil.gw("yellow"))
	# A ladder up the side and a spout.
	GentleUtil.rod(kit, at + Vector3(1.2, 0.0, 0.0), at + Vector3(1.1, 4.4, 0.0), 0.04, dark, 4)
	GentleUtil.rod(kit, at + Vector3(1.4, 0.0, 0.0), at + Vector3(1.3, 4.4, 0.0), 0.04, dark, 4)


# A windmill with a spinning wheel of eight blades facing the middle.
static func _windmill(kit: MeshKit, result: ModelResult, at: Vector3) -> void:
	var a: float = atan2(at.z, at.x)
	var xf: Transform3D = Transform3D(U.face_center(a), at)
	var dark: Color = GentleUtil.gl("wood_dark")
	var teal: Color = GentleUtil.gl("teal")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.cylinder(xf * Vector3(sx * 0.8, 0.0, sz * 0.8), xf * Vector3(sx * 0.3, 5.6, sz * 0.3), 0.1, 0.07, 4, dark, true, true)
	for y: float in [1.5, 3.0, 4.5]:
		var f: float = 0.8 - 0.5 * (y / 5.6)
		GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), Vector3(f, 0.03, f), GentleUtil.tone(dark, 0.1))
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.8, 0.0)), Vector3(0.45, 0.3, 0.5), GentleUtil.gl("red"), 0.0)
	# Tail vane behind the head.
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.85, -1.1)), Vector3(0.03, 0.3, 0.7), teal)
	var wheel: MeshKit = MeshKit.new()
	wheel.sphere(Vector3.ZERO, 0.22, GentleUtil.mt("gold"), 6, 4, true)
	for i: int in 8:
		var an: float = TAU * float(i) / 8.0
		var dir: Vector3 = Vector3(cos(an), sin(an), 0.0)
		GentleUtil.rod(wheel, dir * 0.2, dir * 1.45, 0.025, GentleUtil.mt("silver"), 3)
		var side: Vector3 = Vector3(-dir.y, dir.x, 0.0)
		var blade: Color = GentleUtil.gl("yellow") if i % 2 == 0 else GentleUtil.gl("coral")
		wheel.quad_flat(dir * 0.5 + side * 0.0, dir * 1.45, dir * 1.45 + side * 0.4, dir * 0.5 + side * 0.4, blade, Vector3(0.0, 0.0, 1.0))
		wheel.quad_flat(dir * 0.5, dir * 0.5 + side * 0.4, dir * 1.45 + side * 0.4, dir * 1.45, blade, Vector3(0.0, 0.0, -1.0))
	GentleUtil.torus(wheel, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 1.45, 0.03, 14, 4, GentleUtil.mt("gold"))
	ContentUtil.add_part(result, wheel, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.85, 0.75)), -1, "spin", Vector3(0.0, 0.0, 1.0), 1.1, 0.0, 0.0)


# Hay, barrels, cacti and a wagon wheel in the yard.
static func _yard_props(kit: MeshKit) -> void:
	var hay: Color = GentleUtil.gl("yellow")
	var strap: Color = GentleUtil.gl("wood_dark")
	for p: Array in [[7.6, 1.6, 1.7], [7.5, 2.9, 1.3], [7.6, -0.6, 1.5]]:
		var at: Vector3 = Vector3(float(p[0]), 0.0, float(p[1]))
		var yaw: Basis = Basis(Vector3.UP, float(p[2]))
		GentleUtil.bv(kit, Transform3D(yaw, at + Vector3(0.0, 0.5, 0.0)), Vector3(0.75, 0.5, 0.5), hay)
		GentleUtil.bx(kit, Transform3D(yaw, at + Vector3(0.0, 0.5, 0.0)), Vector3(0.1, 0.52, 0.52), strap)
		GentleUtil.bx(kit, Transform3D(yaw, at + Vector3(0.45, 0.5, 0.0)), Vector3(0.05, 0.52, 0.52), strap)
	for p2: Array in [[7.9, -3.0], [-3.7, -7.6], [4.2, -7.6]]:
		var q: Vector3 = Vector3(float(p2[0]), 0.0, float(p2[1]))
		kit.cylinder(q, q + Vector3(0.0, 1.5, 0.0), 0.2, 0.17, 6, GentleUtil.gl("leaf2"), true, true)
		kit.cylinder(q + Vector3(0.0, 0.6, 0.0), q + Vector3(0.45, 0.6, 0.0), 0.1, 0.1, 5, GentleUtil.gl("leaf2"), false, true)
		kit.cylinder(q + Vector3(0.45, 0.6, 0.0), q + Vector3(0.45, 1.15, 0.0), 0.1, 0.09, 5, GentleUtil.gl("leaf2"), true, true)
		kit.sphere(q + Vector3(0.0, 1.55, 0.0), 0.12, GentleUtil.gl("pink"), 5, 3, true)
	# A wagon wheel leaning on the fence near the gate.
	var wx: Transform3D = Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, PI * 0.5 - 0.15), Vector3(-7.9, 0.75, 3.4))
	kit.torus(wx, 0.7, 0.06, GentleUtil.gl("wood_dark"), 10, 4)
	for i: int in 4:
		var an: float = PI * float(i) / 4.0
		kit.cylinder(wx * Vector3(cos(an) * 0.7, 0.0, sin(an) * 0.7), wx * Vector3(-cos(an) * 0.7, 0.0, -sin(an) * 0.7), 0.04, 0.04, 4, GentleUtil.gl("wood"), false, true)
	kit.sphere(wx * Vector3.ZERO, 0.1, GentleUtil.mt("gold"), 5, 3, true)
