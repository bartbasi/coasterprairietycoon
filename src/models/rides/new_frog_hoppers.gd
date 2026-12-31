# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Lily Pad Leap, 2 by 2 tiles. A lily stalk tower in a round pond. A ring of
## eight grinning frogs hops up the stalk and bounces, each frog nodding. A
## leaf hat with a pink lotus on top, two dragonflies round it, a fish that
## jumps, a turtle on a pad and a frog prince on a rock by the bridge.
## Main green, pink and sun yellow on pond blue. 8 seats.

const U: GDScript = preload("res://src/models/rides/new_util_a.gd")
const DECK_Y: float = 0.5
## How far a lily pad shoots up from its low point.
const HOP_M: float = 2.2
## The giant frog sits on a stalk this high.
const PERCH: float = 2.4
const RING_R: float = 1.95
const FROGS: int = 8


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	_pond(base)
	_stalk(base)
	_bridge(base)
	_scenery(base)
	U.paint_all(base, params, _pal(GentleUtil.gl("leaf2")))
	# The ring of lily pad that hops up the stalk.
	var ring: MeshKit = MeshKit.new()
	_ring(ring)
	U.paint_all(ring, params, _pal(GentleUtil.gl("leaf2")))
	base.append_kit(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y, 0.0)))
	var hues: Array[String] = ["lime", "yellow", "mint", "orange", "lime", "sky", "mint", "yellow"]
	for i: int in FROGS:
		var a: float = TAU * float(i) / float(FROGS) + 0.2
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var fk: MeshKit = MeshKit.new()
		_frog(fk, GentleUtil.gl(hues[i]), GentleUtil.gl("warm"), GentleUtil.gl("leaf"), 1.35)
		_pad_under(fk, GentleUtil.gl("leaf" if i % 2 == 0 else "leaf2"))
		U.paint_all(fk, params, _pal(GentleUtil.gl(hues[i])))
		var pivot: Transform3D = Transform3D(GentleUtil.yaw_to(out), Vector3(out.x * RING_R, DECK_Y + 0.5 + HOP_M * 0.5, out.z * RING_R))
		var fi: int = ContentUtil.add_part(result, fk, pivot, -1, "bob", Vector3.UP, 0.45, HOP_M * 0.5, float(i * 3 % FROGS) / float(FROGS))
		ContentUtil.add_seat(result, fi, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.58, 0.16)))
	# Two dragonflies round the leaf hat.
	var dk: MeshKit = MeshKit.new()
	for k: int in 2:
		var da: float = PI * float(k)
		U.dragonfly(dk, Vector3(cos(da) * 3.3, 0.0, sin(da) * 3.3), GentleUtil.tangent(da), GentleUtil.gl("sky" if k == 0 else "magenta"), GentleUtil.gs("sky"), GentleUtil.gw("yellow"))
	U.idle(result, ContentUtil.add_part(result, dk, Transform3D(Basis.IDENTITY, Vector3(0.0, 8.6, 0.0)), -1, "spin", Vector3.UP, 0.8, 0.0, 0.0), 0.6)
	# A fish leaps from the pond on the left.
	var fish: MeshKit = MeshKit.new()
	_fish(fish)
	U.idle(result, ContentUtil.add_part(result, fish, Transform3D(Basis.IDENTITY, Vector3(-2.7, 0.85, -1.4)), -1, "swing", Vector3.RIGHT, 0.35, 1.0, 0.0), 0.5)
	# A butterfly flutters on the sunflowers of the bank.
	result.lights = [Vector3(0.0, 7.8, 1.5), Vector3(-1.2, 1.9, 3.7), Vector3(1.2, 1.9, 3.7), Vector3(0.0, 3.6, 0.0)]
	return ContentUtil.finish(result, base)


static func _pond(kit: MeshKit) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.9, 0.0), Vector2(3.9, 0.3), Vector2(3.4, 0.3), Vector2(3.4, 0.2)]), 20, GentleUtil.gl("grass"), true, 0.0, PackedColorArray([GentleUtil.gl("grass"), GentleUtil.gl("grass2")]), 20.0)
	# Pond water: the moving water finish.
	var water: Color = Color(GentleUtil.c("water").r, GentleUtil.c("water").g, GentleUtil.c("water").b, 0.0)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.42, 0.2), Vector2(0.0, 0.2)]), 20, water, false)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), 3.4, 0.13, 20, 4, GentleUtil.gl("stone"))
	# The deck round the stalk.
	var planks: PackedColorArray = PackedColorArray([GentleUtil.gl("wood"), GentleUtil.tone(GentleUtil.gl("wood"), 0.2)])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.75, 0.18), Vector2(1.75, DECK_Y), Vector2(0.0, DECK_Y)]), 14, GentleUtil.gl("wood"), false, 0.0, planks)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y, 0.0)), 1.75, 0.07, 14, 4, GentleUtil.gl("wood_dark"))


static func _pad_under(kit: MeshKit, col: Color) -> void:
	# A lily pad under the seat, on a stem that goes down into the deck.
	U.lily_pad(kit, Vector3(0.0, -0.5, 0.0), 0.95, 0.4, col, GentleUtil.gl("lime"))
	kit.cylinder(Vector3(0.0, -0.9, 0.0), Vector3(0.0, -0.5, 0.0), 0.07, 0.07, 5, GentleUtil.gl("leaf"), false, false)


## The tower: one giant, friendly frog sitting on the deck, facing the bridge
## (+Z). Big bulging eyes, a wide grin, a lit tongue and a lotus on its head.
static func _stalk(kit: MeshKit) -> void:
	var start: int = kit.size()
	var skin: Color = GentleUtil.gl("lime")
	var belly: Color = GentleUtil.gl("warm")
	var spot: Color = GentleUtil.gl("leaf2")
	# Body and belly.
	kit.sphere(Vector3(0.0, 1.9, -0.1), 1.0, skin, 12, 7, true, Vector3(1.0, 1.25, 1.0))
	kit.sphere(Vector3(0.0, 1.6, 0.55), 0.75, belly, 10, 5, true, Vector3(0.95, 1.1, 0.7))
	# Head: wide and low, with a big mouth.
	kit.sphere(Vector3(0.0, 3.55, 0.25), 1.0, skin, 12, 6, true, Vector3(1.2, 0.72, 1.05))
	for s: float in [-1.0, 1.0]:
		# Eyes on top of the head, white with lit pupils.
		kit.sphere(Vector3(s * 0.72, 4.15, 0.15), 0.55, skin, 8, 5, true)
		# The white of the eye glows at night; the pupil is big, dark and looks
		# a little down at the guests, with a small bright spark.
		var ec: Vector3 = Vector3(s * 0.72, 4.2, 0.55)
		var look: Vector3 = Vector3(-s * 0.1, -0.4, 1.0).normalized()
		kit.sphere(ec, 0.5, GentleUtil.gw("white"), 10, 6, true)
		kit.sphere(ec + look * 0.3, 0.34, GentleUtil.gl("navy"), 8, 5, true)
		kit.sphere(ec + look * 0.3 + Vector3(-0.1, 0.13, 0.0) + look * 0.2, 0.08, GentleUtil.gw("white"), 5, 3, true)
		kit.sphere(Vector3(s * 0.88, 3.45, 1.12), 0.12, GentleUtil.gl("blush"), 5, 3, true)
		# Front arm folded, back thigh at the side.
		GentleUtil.rod(kit, Vector3(s * 0.85, 2.4, 0.45), Vector3(s * 0.6, 0.75, 1.25), 0.2, skin, 6)
		kit.block(Vector3(s * 0.6 - 0.3, 0.5, 1.0), Vector3(s * 0.6 + 0.3, 0.68, 1.6), spot, 0.05, 1)
		kit.sphere(Vector3(s * 0.95, 1.1, -0.45), 0.5, skin, 8, 4, true, Vector3(0.6, 1.0, 1.3))
		kit.block(Vector3(s * 0.95 - 0.3, 0.5, -0.1), Vector3(s * 0.95 + 0.3, 0.64, 0.7), spot, 0.05, 1)
	# The grin, thick enough to read.
	var prev: Vector3 = Vector3.ZERO
	for i: int in 9:
		var x: float = -0.95 + 1.9 * float(i) / 8.0
		var q: float = 1.0 - pow(x / 0.95, 2.0)
		var p: Vector3 = Vector3(x, 3.4 - 0.38 * q, 0.25 + 1.0 * sqrt(maxf(1.0 - pow(x / 1.2, 2.0), 0.0)) * 0.9)
		if i > 0:
			GentleUtil.rod(kit, prev, p, 0.07, GentleUtil.gl("red"), 5)
		prev = p
	# A lit tongue hanging out of the grin and curling up.
	GentleUtil.rod(kit, Vector3(0.1, 3.05, 1.2), Vector3(0.2, 2.55, 1.75), 0.14, GentleUtil.gw("pink"), 6)
	GentleUtil.rod(kit, Vector3(0.2, 2.55, 1.75), Vector3(0.55, 2.3, 2.0), 0.14, GentleUtil.gw("pink"), 6)
	kit.sphere(Vector3(0.58, 2.3, 2.02), 0.2, GentleUtil.gw("pink"), 6, 4, true)
	# Spots on the back and a belt of lights round the middle.
	for d: Vector3 in [Vector3(0.3, 2.9, -0.8), Vector3(-0.4, 2.5, -0.85), Vector3(0.1, 2.0, -1.0), Vector3(-0.5, 1.6, -0.9), Vector3(0.55, 1.5, -0.85)]:
		kit.sphere(d, 0.18, spot, 6, 3, true, Vector3(1.0, 1.0, 0.5))
	GentleUtil.bulbs_ring(kit, Vector3(0.0, 2.7, 0.0), 1.02, 12, 0.09, [GentleUtil.gw("yellow"), GentleUtil.gw("mint")])
	# A lotus for a hat, between the eyes.
	U.lotus(kit, Vector3(0.0, 4.15, -0.55), 0.8, 8, GentleUtil.gl("pink"), GentleUtil.gl("magenta"), GentleUtil.gw("yellow"))
	kit.transform_from(start, Transform3D(Basis.IDENTITY, Vector3(0.0, PERCH, 0.0)))
	# The stalk and the big pad the frog sits on.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.1, DECK_Y), Vector2(0.75, 0.9), Vector2(0.6, 1.6), Vector2(0.65, PERCH - 0.1)]), 8, GentleUtil.gl("leaf"), true, 0.0, PackedColorArray([GentleUtil.gl("leaf"), GentleUtil.gl("leaf2")]), 30.0)
	U.lily_pad(kit, Vector3(0.0, PERCH - 0.05, 0.0), 1.35, 0.0, GentleUtil.gl("leaf"), GentleUtil.gl("lime"))


static func _bridge(kit: MeshKit) -> void:
	for k: int in 7:
		var z: float = 3.8 - 0.31 * float(k)
		var col: Color = GentleUtil.gl("wood") if k % 2 == 0 else GentleUtil.tone(GentleUtil.gl("wood"), 0.18)
		kit.block(Vector3(-0.75, 0.3, z - 0.15), Vector3(0.75, 0.42, z + 0.15), col, 0.02, 1)
	GentleUtil.railing(kit, Vector3(-0.78, 0.42, 3.8), Vector3(-0.78, 0.42, 1.8), 0.7, GentleUtil.gl("wood_dark"), GentleUtil.gl("warm"), 0.7)
	GentleUtil.railing(kit, Vector3(0.78, 0.42, 3.8), Vector3(0.78, 0.42, 1.8), 0.7, GentleUtil.gl("wood_dark"), GentleUtil.gl("warm"), 0.7)
	# A wooden arch with a frog face over the way in.
	kit.arch(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 3.5)), 2.5, 2.4, 0.22, 0.3, GentleUtil.gl("wood"), 8)
	var face: Vector3 = Vector3(0.0, 2.95, 3.5)
	kit.cylinder(face + Vector3(0.0, 0.0, -0.1), face + Vector3(0.0, 0.0, 0.1), 0.5, 0.5, 12, GentleUtil.gl("leaf2"), true, false)
	for s: float in [-1.0, 1.0]:
		kit.sphere(face + Vector3(s * 0.28, 0.38, 0.1), 0.2, GentleUtil.gl("leaf2"), 7, 4, true)
		U.eye(kit, face + Vector3(s * 0.28, 0.4, 0.2), 0.15, Vector3(0.0, 0.0, 1.0), GentleUtil.gl("white"), GentleUtil.gl("navy"))
	var smile: PackedVector3Array = PackedVector3Array()
	for i: int in 7:
		var x: float = -0.32 + 0.64 * float(i) / 6.0
		smile.append(face + Vector3(x, -0.1 - 0.12 * (1.0 - pow(x / 0.32, 2.0)), 0.12))
	for i: int in 6:
		GentleUtil.rod(kit, smile[i], smile[i + 1], 0.03, GentleUtil.gl("red"), 4)
	# Lamps at the foot of the bridge.
	for s2: float in [-1.0, 1.0]:
		GentleUtil.lamp(kit, Vector3(s2 * 1.25, 0.3, 3.75), 1.5, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))


static func _scenery(kit: MeshKit) -> void:
	var pads: Array = [[-2.5, 1.5, 0.85, 0.5], [-2.9, -0.6, 0.6, 2.0], [-1.7, -2.5, 0.9, 3.5], [1.9, -2.6, 0.7, 1.0], [2.8, -0.4, 0.85, 4.0], [2.5, 1.9, 0.6, 2.5], [-2.2, 2.7, 0.5, 5.0], [0.3, -3.0, 0.55, 0.2]]
	for i: int in pads.size():
		var p: Array = pads[i]
		U.lily_pad(kit, Vector3(float(p[0]), 0.22, float(p[1])), float(p[2]), float(p[3]), GentleUtil.gl("leaf" if i % 2 == 0 else "leaf2"), GentleUtil.gl("lime"))
	# Lotus flowers on two pads.
	U.lotus(kit, Vector3(-2.9, 0.26, -0.6), 0.34, 7, GentleUtil.gl("white"), GentleUtil.gl("pink"), GentleUtil.gw("yellow"))
	U.lotus(kit, Vector3(2.8, 0.26, -0.4), 0.4, 7, GentleUtil.gl("pink"), GentleUtil.gl("magenta"), GentleUtil.gw("yellow"))
	U.lotus(kit, Vector3(-1.7, 0.26, -2.5), 0.3, 6, GentleUtil.gl("blush"), GentleUtil.gl("pink"), GentleUtil.gw("yellow"))
	# A turtle on the front left pad.
	var tp: Vector3 = Vector3(-2.2, 0.28, 2.7)
	kit.dome(tp, 0.32, GentleUtil.gl("emerald"), 8, 3, 0.7, true)
	kit.dome(tp + Vector3(0.0, 0.18, 0.0), 0.2, GentleUtil.gl("yellow"), 6, 2, 0.5, false)
	kit.sphere(tp + Vector3(0.3, 0.1, 0.12), 0.11, GentleUtil.gl("lime"), 6, 3, true)
	U.eye(kit, tp + Vector3(0.38, 0.18, 0.18), 0.045, Vector3(1.0, 0.0, 0.5), GentleUtil.gl("white"), GentleUtil.gl("navy"))
	for fx: float in [-0.2, 0.2]:
		for fz: float in [-0.25, 0.25]:
			kit.sphere(tp + Vector3(fx, 0.02, fz), 0.08, GentleUtil.gl("lime"), 5, 3, true, Vector3(1.0, 0.5, 1.2))
	# A frog prince on a rock by the bridge, with a gold crown.
	var rp: Vector3 = Vector3(2.7, 0.3, 3.0)
	U.rock(kit, rp, 0.45, GentleUtil.gl("stone"), GentleUtil.tone(GentleUtil.gl("stone"), 0.4))
	var start: int = kit.size()
	_frog(kit, GentleUtil.gl("lime"), GentleUtil.gl("warm"), GentleUtil.gl("leaf"), 1.0)
	kit.transform_from(start, Transform3D(Basis(Vector3.UP, 2.6) * Basis.from_scale(Vector3(0.42, 0.42, 0.42)), rp + Vector3(0.0, 0.45, 0.0)))
	kit.cylinder(rp + Vector3(-0.13, 0.9, -0.14), rp + Vector3(-0.13, 0.98, -0.14), 0.09, 0.09, 6, GentleUtil.mt("gold"), true, true)
	for k: int in 3:
		var ca: float = TAU * float(k) / 3.0
		kit.cylinder(rp + Vector3(-0.13 + cos(ca) * 0.06, 0.98, -0.14 + sin(ca) * 0.06), rp + Vector3(-0.13 + cos(ca) * 0.06, 1.08, -0.14 + sin(ca) * 0.06), 0.03, 0.0, 4, GentleUtil.mt("gold"), false, false)
	# Cattails along the back of the bank, rocks and tufts round the rim.
	for i: int in 7:
		var a: float = PI + 0.35 + (PI - 0.7) * float(i) / 6.0
		var p: Vector3 = Vector3(cos(a), 0.0, sin(a)) * 3.65 + Vector3(0.0, 0.3, 0.0)
		var h: float = 1.5 + 0.35 * float(i % 3)
		kit.cylinder(p, p + Vector3(0.0, h, 0.0), 0.035, 0.025, 4, GentleUtil.gl("leaf"), false, false)
		kit.capsule(p + Vector3(0.0, h - 0.1, 0.0), p + Vector3(0.0, h + 0.3, 0.0), 0.075, GentleUtil.gl("wood_dark"), 5, 2)
		U.tuft(kit, p + Vector3(0.1, 0.0, 0.0), 0.8, GentleUtil.gl("leaf2"), GentleUtil.gl("leaf"))
	for i: int in 6:
		var a2: float = 0.5 + TAU * float(i) / 6.0
		U.rock(kit, Vector3(cos(a2) * 3.62, 0.32, sin(a2) * 3.62), 0.26 + 0.07 * float(i % 3), GentleUtil.gl("stone"), GentleUtil.tone(GentleUtil.gl("stone"), 0.4))
	# Sunflowers by the lamps.
	for s: float in [-1.0, 1.0]:
		U.sunflower(kit, Vector3(s * 2.25, 0.3, 3.4), 1.3, 0.42, GentleUtil.gl("yellow"), GentleUtil.gl("wood_dark"), GentleUtil.gl("leaf"), 0.45)


# The pad ring that climbs the stalk, with a rim of pink bulbs.
static func _ring(kit: MeshKit) -> void:
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("leaf"), GentleUtil.gl("leaf2")])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.55, 0.0), Vector2(2.65, 0.0), Vector2(2.75, 0.1), Vector2(2.65, 0.2), Vector2(0.55, 0.2)]), 16, GentleUtil.gl("leaf"), true, 0.0, stripes, 30.0)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), 2.73, 0.07, 16, 4, GentleUtil.gl("pink"))
	var cols: Array[Color] = [GentleUtil.gw("pink"), GentleUtil.gw("yellow")]
	GentleUtil.bulbs_ring(kit, Vector3(0.0, 0.2, 0.0), 2.73, 18, 0.07, cols)
	# A collar round the stalk.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.55, 0.45), Vector2(0.5, 0.5)]), 8, GentleUtil.mt("gold"), true)


## One grinning frog sitting facing local -Z, saddle origin at the middle of its back.
static func _frog(kit: MeshKit, body: Color, belly: Color, spot: Color, scale: float) -> void:
	var start: int = kit.size()
	kit.sphere(Vector3(0.0, 0.0, 0.1), 0.45, body, 8, 4, true, Vector3(0.95, 0.7, 1.05))
	# Head and bulging eyes.
	kit.sphere(Vector3(0.0, 0.1, -0.5), 0.34, body, 8, 4, true, Vector3(1.15, 0.8, 0.95))
	for s: float in [-1.0, 1.0]:
		U.eye(kit, Vector3(s * 0.21, 0.4, -0.52), 0.115, Vector3(0.0, 0.1, -1.0), GentleUtil.gl("white"), GentleUtil.gl("navy"))
		# Pink cheeks.
		kit.sphere(Vector3(s * 0.3, 0.02, -0.7), 0.06, GentleUtil.gl("blush"), 5, 2, true)
	# The grin.
	var prev: Vector3 = Vector3.ZERO
	for i: int in 7:
		var x: float = -0.3 + 0.6 * float(i) / 6.0
		var q: float = 1.0 - pow(x / 0.3, 2.0)
		var p: Vector3 = Vector3(x, 0.0 - 0.1 * q, -0.5 - 0.35 * sqrt(maxf(1.0 - pow(x / 0.4, 2.0), 0.0)) - 0.02)
		if i > 0:
			GentleUtil.rod(kit, prev, p, 0.022, GentleUtil.gl("red"), 4)
		prev = p
	# Back legs folded beside the body, front arms on the ground.
	for s2: float in [-1.0, 1.0]:
		kit.sphere(Vector3(s2 * 0.42, -0.08, 0.3), 0.2, body, 5, 3, true, Vector3(0.6, 0.9, 1.2))
		kit.block(Vector3(s2 * 0.42 - 0.1, -0.33, -0.1), Vector3(s2 * 0.42 + 0.1, -0.27, 0.15), spot, 0.0)
		GentleUtil.rod(kit, Vector3(s2 * 0.26, 0.0, -0.3), Vector3(s2 * 0.28, -0.3, -0.45), 0.06, body, 4)
		kit.block(Vector3(s2 * 0.28 - 0.1, -0.33, -0.62), Vector3(s2 * 0.28 + 0.1, -0.28, -0.4), spot, 0.0)
	# Spots on the back.
	for d: Vector3 in [Vector3(0.14, 0.31, 0.2), Vector3(-0.17, 0.3, 0.12), Vector3(0.0, 0.28, 0.4), Vector3(-0.2, 0.2, 0.38)]:
		kit.sphere(d, 0.07, spot, 5, 2, true, Vector3(1.0, 0.4, 1.0))
	if scale != 1.0:
		kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(scale, scale, scale)), Vector3.ZERO))


static func _fish(kit: MeshKit) -> void:
	# A fat orange fish with a tail, held out at the end of the swing arm.
	var c: Vector3 = Vector3(0.0, 0.0, -0.62)
	kit.sphere(c, 0.22, GentleUtil.gl("orange"), 7, 4, true, Vector3(0.7, 0.8, 1.5))
	kit.sphere(c + Vector3(0.0, 0.0, -0.22), 0.12, GentleUtil.gl("orange"), 6, 3, true)
	for s: float in [-1.0, 1.0]:
		U.eye(kit, c + Vector3(s * 0.1, 0.07, -0.3), 0.045, Vector3(s, 0.0, -1.0), GentleUtil.gl("white"), GentleUtil.gl("navy"))
	kit.tri_flat(c + Vector3(0.0, 0.0, 0.25), c + Vector3(0.0, 0.25, 0.5), c + Vector3(0.0, -0.25, 0.5), GentleUtil.gl("coral"), Vector3.RIGHT)
	kit.tri_flat(c + Vector3(0.0, 0.0, 0.25), c + Vector3(0.0, 0.25, 0.5), c + Vector3(0.0, -0.25, 0.5), GentleUtil.gl("coral"), Vector3.LEFT)
	kit.tri_flat(c + Vector3(0.0, 0.17, -0.05), c + Vector3(0.0, 0.34, 0.12), c + Vector3(0.0, 0.17, 0.2), GentleUtil.gl("coral"), Vector3.RIGHT)
	kit.tri_flat(c + Vector3(0.0, 0.17, -0.05), c + Vector3(0.0, 0.34, 0.12), c + Vector3(0.0, 0.17, 0.2), GentleUtil.gl("coral"), Vector3.LEFT)


## Frogs, pads, trim, base: the first is the frog's own color.
static func _pal(first: Color) -> Array[Color]:
	return [first, GentleUtil.gl("leaf"), GentleUtil.gl("pink"), GentleUtil.gl("wood")]
