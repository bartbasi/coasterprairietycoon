# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Music Box, 3 by 3 tiles. A giant open jewel box in violet and gold, its
## mirror lid standing up at the back. Inside, a turning velvet floor carries
## eight tufted cushions with two riders each, and the cushions rise and fall
## in a wave. A tall gold stem rises from the music drum and a dancer turns on
## top. A wind up key turns on the side, notes float up, bulbs swag down to the
## corner posts. 16 seats. Violet, magenta velvet, gold and pearl.

const U: GDScript = preload("res://src/models/rides/new_util_a.gd")
const HALF_X: float = 4.7
const HALF_Z: float = 5.4
const WALL_H: float = 1.6
const FLOOR_Y: float = 0.5
const DECK_Y: float = 0.62
const RING_R: float = 2.8
const CUSHIONS: int = 8
const TOP_Y: float = 6.3


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	_box(base)
	_lid(base)
	_hardware(base)
	U.paint_all(base, params, _paint())
	var deck: MeshKit = MeshKit.new()
	_deck(deck)
	U.paint_all(deck, params, _paint())
	var deck_i: int = ContentUtil.add_part(result, deck, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y, 0.0)), -1, "spin", Vector3.UP, 0.35, 0.0, 0.0)
	var hues: Array[String] = ["magenta", "pink", "magenta", "pink", "magenta", "pink", "magenta", "pink"]
	for i: int in CUSHIONS:
		var a: float = TAU * float(i) / float(CUSHIONS)
		var ck: MeshKit = MeshKit.new()
		_cushion(ck, GentleUtil.gl(hues[i]))
		U.paint_all(ck, params, _paint())
		var pivot: Transform3D = Transform3D(GentleUtil.yaw_to(GentleUtil.tangent(a)), Vector3(cos(a) * RING_R, DECK_Y - FLOOR_Y + 0.4, sin(a) * RING_R))
		var ci: int = ContentUtil.add_part(result, ck, pivot, deck_i, "bob", Vector3.UP, 0.5, 0.4, float(i) / float(CUSHIONS))
		ContentUtil.add_seat(result, ci, Transform3D(Basis.IDENTITY, Vector3(-0.38, 0.8, 0.0)))
		ContentUtil.add_seat(result, ci, Transform3D(Basis.IDENTITY, Vector3(0.38, 0.8, 0.0)))
	# The dancer turns on the top of the stem.
	var dancer: MeshKit = MeshKit.new()
	_dancer(dancer)
	dancer.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.9, 1.9, 1.9)), Vector3.ZERO))
	U.idle(result, ContentUtil.add_part(result, dancer, Transform3D(Basis.IDENTITY, Vector3(0.0, TOP_Y, 0.0)), -1, "spin", Vector3.UP, 1.1, 0.0, 0.0), 0.7)
	# The key on the right side turns about the way it points.
	var key: MeshKit = MeshKit.new()
	_key(key)
	U.idle(result, ContentUtil.add_part(result, key, Transform3D(Basis.IDENTITY, Vector3(HALF_X - 0.2, 2.3, 0.0)), -1, "spin", Vector3.RIGHT, 1.0, 0.0, 0.0), 0.6)
	# Two notes drift up and down beside the dancer.
	for k: int in 2:
		var nk: MeshKit = MeshKit.new()
		_note(nk, k == 1)
		var sx: float = -1.0 if k == 0 else 1.0
		U.idle(result, ContentUtil.add_part(result, nk, Transform3D(Basis(Vector3.UP, 0.4 * sx), Vector3(sx * 3.0, TOP_Y + 4.0 + 0.9 * float(k), 0.4 * sx)), -1, "bob", Vector3.UP, 0.4 + 0.1 * float(k), 0.35, 0.5 * float(k)), 0.6)
	result.lights = [Vector3(0.0, TOP_Y + 2.0, 0.0), Vector3(0.0, 4.5, -5.0), Vector3(-4.4, 2.4, 5.0), Vector3(4.4, 2.4, 5.0)]
	return ContentUtil.finish(result, base)


## The four colors the player can change: box, velvet, gold, pearl.
static func _paint() -> Array[Color]:
	return [GentleUtil.gl("violet"), GentleUtil.gl("magenta"), GentleUtil.mt("gold"), GentleUtil.gl("warm")]


static func _box(kit: MeshKit) -> void:
	var violet: Color = GentleUtil.gl("violet")
	var gold: Color = GentleUtil.mt("gold")
	# Feet: four gold balls on short stems.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.sphere(Vector3(sx * (HALF_X - 0.6), 0.36, sz * (HALF_Z - 0.6)), 0.42, gold, 8, 4, true, Vector3(1.0, 0.8, 1.0))
	# The velvet floor inside, and a wall all round with a gap in the front for the steps.
	kit.block(Vector3(-HALF_X + 0.4, 0.2, -HALF_Z + 0.4), Vector3(HALF_X - 0.4, FLOOR_Y, HALF_Z - 0.4), GentleUtil.gl("magenta"), 0.0)
	_velvet_corners(kit)
	kit.block(Vector3(-HALF_X, 0.3, -HALF_Z), Vector3(HALF_X, WALL_H, -HALF_Z + 0.4), violet, 0.08, 1)
	kit.block(Vector3(-HALF_X, 0.3, -HALF_Z), Vector3(-HALF_X + 0.4, WALL_H, HALF_Z), violet, 0.08, 1)
	kit.block(Vector3(HALF_X - 0.4, 0.3, -HALF_Z), Vector3(HALF_X, WALL_H, HALF_Z), violet, 0.08, 1)
	kit.block(Vector3(-HALF_X, 0.3, HALF_Z - 0.4), Vector3(-1.5, WALL_H, HALF_Z), violet, 0.08, 1)
	kit.block(Vector3(1.5, 0.3, HALF_Z - 0.4), Vector3(HALF_X, WALL_H, HALF_Z), violet, 0.08, 1)
	# Gold rims along the top and the foot, with a gold post at each end of the gap.
	var rim_y: float = WALL_H
	kit.block(Vector3(-HALF_X - 0.1, rim_y, -HALF_Z - 0.1), Vector3(HALF_X + 0.1, rim_y + 0.14, -HALF_Z + 1.2), gold, 0.03, 1)
	kit.block(Vector3(-HALF_X - 0.1, rim_y, -HALF_Z - 0.1), Vector3(-HALF_X + 0.5, rim_y + 0.14, HALF_Z + 0.1), gold, 0.03, 1)
	kit.block(Vector3(HALF_X - 0.5, rim_y, -HALF_Z - 0.1), Vector3(HALF_X + 0.1, rim_y + 0.14, HALF_Z + 0.1), gold, 0.03, 1)
	kit.block(Vector3(-HALF_X - 0.1, rim_y, HALF_Z - 0.5), Vector3(-1.4, rim_y + 0.14, HALF_Z + 0.1), gold, 0.03, 1)
	kit.block(Vector3(1.4, rim_y, HALF_Z - 0.5), Vector3(HALF_X + 0.1, rim_y + 0.14, HALF_Z + 0.1), gold, 0.03, 1)
	kit.block(Vector3(-HALF_X - 0.08, 0.28, -HALF_Z - 0.08), Vector3(HALF_X + 0.08, 0.5, HALF_Z + 0.08), gold, 0.03, 1)
	# A bulb on the rim, every so often, in jewel colors.
	var jewels: Array[Color] = [GentleUtil.gw("red"), GentleUtil.gw("sky"), GentleUtil.gw("mint"), GentleUtil.gw("yellow"), GentleUtil.gw("pink")]
	var k: int = 0
	for i: int in 8:
		var x: float = -HALF_X + 0.9 + (2.0 * HALF_X - 1.8) * float(i) / 7.0
		GentleUtil.bulb(kit, Vector3(x, rim_y + 0.2, HALF_Z + 0.02), 0.1, jewels[k % 5])
		GentleUtil.bulb(kit, Vector3(x, rim_y + 0.2, -HALF_Z + 0.0), 0.1, jewels[(k + 2) % 5])
		k += 1
	for i2: int in 7:
		var z: float = -HALF_Z + 0.9 + (2.0 * HALF_Z - 1.8) * float(i2) / 6.0
		GentleUtil.bulb(kit, Vector3(HALF_X + 0.02, rim_y + 0.2, z), 0.1, jewels[(k + i2) % 5])
		GentleUtil.bulb(kit, Vector3(-HALF_X - 0.02, rim_y + 0.2, z), 0.1, jewels[(k + i2 + 1) % 5])
	# A diamond inlay on the front and the sides: a gold plate with a pale gem.
	for face: Array in [[Vector3(-3.4, 0.95, HALF_Z + 0.02), 0.0], [Vector3(3.4, 0.95, HALF_Z + 0.02), 0.0], [Vector3(HALF_X + 0.02, 0.95, -2.4), PI * 0.5], [Vector3(HALF_X + 0.02, 0.95, 2.4), PI * 0.5], [Vector3(-HALF_X - 0.02, 0.95, -2.4), -PI * 0.5], [Vector3(-HALF_X - 0.02, 0.95, 2.4), -PI * 0.5]]:
		var fx: Transform3D = Transform3D(Basis(Vector3.UP, float(face[1])), face[0] as Vector3)
		kit.plate(fx, PackedVector2Array([Vector2(0.0, 0.55), Vector2(0.9, 0.0), Vector2(0.0, -0.55), Vector2(-0.9, 0.0)]), 0.1, gold)
		kit.plate(fx * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.05)), PackedVector2Array([Vector2(0.0, 0.34), Vector2(0.56, 0.0), Vector2(0.0, -0.34), Vector2(-0.56, 0.0)]), 0.08, GentleUtil.gl("pink"))
	# Steps up through the gap, velvet red with a gold nose.
	GentleUtil.stairs(kit, Transform3D.IDENTITY, 6.0, 1.4, 2, 0.25, 0.3, GentleUtil.gl("magenta"), gold)
	# The clasp lock under the gap, a keyhole and a small gold key lying on the step.
	kit.cylinder(Vector3(-HALF_X + 0.9, 0.9, HALF_Z + 0.05), Vector3(-HALF_X + 0.9, 0.9, HALF_Z + 0.2), 0.3, 0.3, 10, gold, true, false)
	kit.cylinder(Vector3(-HALF_X + 0.9, 0.95, HALF_Z + 0.2), Vector3(-HALF_X + 0.9, 0.95, HALF_Z + 0.26), 0.06, 0.06, 6, GentleUtil.gl("navy"), true, false)
	kit.block(Vector3(-HALF_X + 0.88, 0.7, HALF_Z + 0.2), Vector3(-HALF_X + 0.92, 0.95, HALF_Z + 0.26), GentleUtil.gl("navy"), 0.0)
	# A string of pearls draped on the front rim to the left of the gap.
	var pts: PackedVector3Array = MeshKit.sag_points(Vector3(-HALF_X + 0.3, rim_y + 0.28, HALF_Z), Vector3(-1.7, rim_y + 0.28, HALF_Z), 0.7, 9)
	for p: Vector3 in pts:
		kit.sphere(p + Vector3(0.0, 0.04, 0.18), 0.11, GentleUtil.gl("white"), 6, 3, true)
	# A giant ring leaning on the right front corner.
	kit.torus(Transform3D(Basis(Vector3.RIGHT, 1.35) * Basis(Vector3.UP, 0.4), Vector3(4.2, 1.9, HALF_Z + 0.05)), 0.65, 0.12, gold, 12, 4)
	kit.sphere(Vector3(4.2, 2.8, HALF_Z + 0.3), 0.25, GentleUtil.gs("sky"), 6, 3, true, Vector3(1.0, 1.2, 1.0))


static func _lid(kit: MeshKit) -> void:
	# The lid stands open at the back, tilted well back. Origin at the hinge.
	var lean: float = -0.42
	var hinge: Vector3 = Vector3(0.0, WALL_H + 0.1, -HALF_Z + 1.0)
	var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, lean), hinge)
	var w: float = HALF_X
	var h: float = 5.8
	var violet: Color = GentleUtil.gl("violet")
	var gold: Color = GentleUtil.mt("gold")
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, 0.0)), Vector3(w, h * 0.5, 0.2), violet, 0.08, 1)
	# A pale quilted panel on the inside face, with a gold edge all round.
	var front: Transform3D = xf * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, 0.22))
	kit.box(front, Vector3(w - 0.3, h * 0.5 - 0.3, 0.05), GentleUtil.gl("pink"), 0.0)
	var frame_y: float = h * 0.5 - 0.3
	for s: float in [-1.0, 1.0]:
		kit.box(front * Transform3D(Basis.IDENTITY, Vector3(s * (w - 0.3), 0.0, 0.03)), Vector3(0.09, frame_y + 0.09, 0.06), gold, 0.0)
		kit.box(front * Transform3D(Basis.IDENTITY, Vector3(0.0, s * frame_y, 0.03)), Vector3(w - 0.2, 0.09, 0.06), gold, 0.0)
	# The mirror: a tall oval of polished silver in a thick gold frame, with bright
	# streaks across it and a glint in the corner.
	var mirror: PackedVector2Array = PackedVector2Array()
	for i: int in 28:
		var a: float = TAU * float(i) / 28.0
		mirror.append(Vector2(cos(a) * 3.3, sin(a) * 2.45))
	kit.plate(front * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.08)), _scaled(mirror, 1.12), 0.12, gold)
	kit.plate(front * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.16)), mirror, 0.1, GentleUtil.mt("silver"))
	for sk: Array in [[-1.5, 0.55, 0.5], [-0.3, 0.3, 0.9], [1.3, 0.25, 0.7]]:
		var cx: float = float(sk[0])
		var lenk: float = float(sk[2]) * 2.2
		var wid: float = float(sk[1]) * 0.5
		kit.plate(front * Transform3D(Basis.IDENTITY, Vector3(cx, 0.0, 0.23)), PackedVector2Array([Vector2(-wid + lenk * 0.28, lenk), Vector2(wid + lenk * 0.28, lenk), Vector2(wid - lenk * 0.28, -lenk), Vector2(-wid - lenk * 0.28, -lenk)]), 0.04, GentleUtil.gl("white"))
	kit.pictogram(front * Transform3D(Basis.IDENTITY, Vector3(-2.4, 1.5, 0.28)), 0.3, GentleUtil.gl("white"), GentleUtil.gl("sky"), "star")
	var jewels: Array[Color] = [GentleUtil.gw("red"), GentleUtil.gw("sky"), GentleUtil.gw("mint"), GentleUtil.gw("yellow")]
	for i2: int in 14:
		var a2: float = TAU * float(i2) / 14.0
		kit.sphere(front * Vector3(cos(a2) * 3.75, sin(a2) * 2.78, 0.16), 0.16, jewels[i2 % 4], 6, 3, true)
	# Quilting buttons on the pink panel corners.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			kit.sphere(front * Vector3(sx * 3.7, sy * 2.4, 0.08), 0.13, gold, 5, 3, true)
	# A crown of gold flowers along the top edge.
	for i3: int in 9:
		var x: float = -w + 0.8 + (2.0 * w - 1.6) * float(i3) / 8.0
		var big: bool = i3 % 2 == 0
		var s2: float = 0.6 if big else 0.42
		kit.plate(xf * Transform3D(Basis.IDENTITY, Vector3(x, h + s2 * 0.7, 0.0)), PackedVector2Array([Vector2(0.0, s2), Vector2(s2 * 0.45, 0.0), Vector2(0.0, -s2 * 0.8), Vector2(-s2 * 0.45, 0.0)]), 0.18, gold)
		kit.sphere(xf * Vector3(x, h + s2 * 1.55, 0.0), 0.13, jewels[i3 % 4], 5, 3, true)
	# Two hinges, and a star badge on the back of the lid.
	for sx2: float in [-1.0, 1.0]:
		kit.cylinder(xf * Vector3(sx2 * (w - 0.9) - 0.4, 0.0, 0.0), xf * Vector3(sx2 * (w - 0.9) + 0.4, 0.0, 0.0), 0.17, 0.17, 8, gold, true, false)
	kit.pictogram(xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, h * 0.5, -0.21)), 1.2, gold, violet, "star", GentleUtil.gl("pink"))
	kit.block(xf * Vector3(-w, 0.0, -0.1), xf * Vector3(w, 0.2, 0.25), gold, 0.0)
	# Two gold stays hold the lid up.
	for sx3: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx3 * (w - 0.5), WALL_H + 0.14, -HALF_Z + 2.6), xf * Vector3(sx3 * (w - 0.5), h * 0.45, 0.0), 0.06, 0.06, 5, GentleUtil.mt("silver"), true, true)


static func _scaled(pts: PackedVector2Array, k: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		out.append(p * k)
	return out


## The music drum in the middle, the stem and the swags of bulbs.
static func _hardware(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	# The drum: a gold barrel with rows of pins, as in a real music box.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y, 0.0)), PackedVector2Array([Vector2(0.9, 0.0), Vector2(0.9, 0.15), Vector2(0.65, 0.35), Vector2(0.62, 1.3), Vector2(0.45, 1.5)]), 12, gold, true)
	for r: int in 3:
		for i: int in 10:
			var a: float = TAU * float(i) / 10.0 + 0.3 * float(r)
			kit.sphere(Vector3(cos(a) * 0.64, FLOOR_Y + 0.6 + 0.25 * float(r), sin(a) * 0.64), 0.045, GentleUtil.gl("white"), 4, 2, true)
	# The stem to the dancer: a twisted pole, gold and cream.
	var stripes: PackedColorArray = PackedColorArray([gold, GentleUtil.gl("warm")])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.28, FLOOR_Y + 1.5), Vector2(0.2, 4.5), Vector2(0.17, TOP_Y - 0.1)]), 8, gold, false, 0.0, stripes)
	for y: float in [3.0, 5.2]:
		kit.torus(Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), 0.26 - 0.03 * (y - 3.0) / 2.2, 0.06, gold, 8, 3)
	# Four corner posts with a glowing ball, and bulbs swagged from the stem top.
	var tops: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var base: Vector3 = Vector3(sx * (HALF_X - 0.3), WALL_H + 0.14, sz * (HALF_Z - 0.3))
			if sz < 0.0:
				base.z += 0.4
			var top: Vector3 = base + Vector3(0.0, 3.2, 0.0)
			kit.cylinder(base, top, 0.14, 0.1, 6, gold, true, true)
			kit.sphere(top + Vector3(0.0, 0.15, 0.0), 0.22, GentleUtil.gw("yellow"), 7, 4, true)
			tops.append(top)
	var jewels: PackedColorArray = PackedColorArray([GentleUtil.c("pink"), GentleUtil.c("yellow"), GentleUtil.c("sky"), GentleUtil.c("mint")])
	var apex: Vector3 = Vector3(0.0, TOP_Y - 0.3, 0.0)
	for t: Vector3 in tops:
		kit.bulb_string(MeshKit.sag_points(apex, t, 0.5, 8), 0.75, jewels, 0.08)


static func _deck(kit: MeshKit) -> void:
	# A round velvet floor with a gold rim and a ring of bulbs, a hole in the middle for the drum.
	var vel: PackedColorArray = PackedColorArray([GentleUtil.gl("magenta"), GentleUtil.tone(GentleUtil.gl("magenta"), 0.18)])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(4.3, 0.0), Vector2(4.3, 0.1), Vector2(4.2, 0.12), Vector2(0.95, 0.12)]), 24, GentleUtil.gl("magenta"), false, 0.0, vel)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), 4.3, 0.09, 24, 4, GentleUtil.mt("gold"))
	GentleUtil.flat_ring(kit, 0.125, 3.6, 3.75, 24, GentleUtil.mt("gold"))
	GentleUtil.flat_ring(kit, 0.125, 1.0, 1.1, 24, GentleUtil.mt("gold"))
	var cols: Array[Color] = [GentleUtil.gw("pink"), GentleUtil.gw("yellow")]
	GentleUtil.bulbs_ring(kit, Vector3(0.0, 0.2, 0.0), 4.3, 24, 0.07, cols)


## A round tufted cushion, built about its own origin on the floor, riders on top.
static func _cushion(kit: MeshKit, velvet: Color) -> void:
	var gold: Color = GentleUtil.mt("gold")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.78, 0.0), Vector2(1.0, 0.2), Vector2(1.02, 0.5), Vector2(0.85, 0.68), Vector2(0.4, 0.74), Vector2(0.0, 0.7)]), 12, velvet, true, 0.0, PackedColorArray(), 40.0)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.52, 0.0)), 1.02, 0.045, 12, 3, gold)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.16, 0.0)), 0.9, 0.04, 12, 3, gold)
	kit.sphere(Vector3(0.0, 0.7, 0.0), 0.1, gold, 6, 3, true)
	# A tassel at the front and at the back.
	for z: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(0.0, 0.25, z * 1.05), Vector3(0.0, -0.1, z * 1.1), 0.0, 0.09, 5, gold, false, false)
		kit.sphere(Vector3(0.0, 0.3, z * 1.04), 0.07, gold, 5, 3, true)
	# A post below, so the cushion looks lifted on a spring.
	kit.cylinder(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.0, 0.0), 0.12, 0.12, 5, gold, true, false)


static func _dancer(kit: MeshKit) -> void:
	var start: int = kit.size()
	var gold: Color = GentleUtil.mt("gold")
	var skin: Color = GentleUtil.gl("warm")
	var pink: Color = GentleUtil.gl("pink")
	# Pedestal.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.58, 0.12), Vector2(0.3, 0.28), Vector2(0.0, 0.28)]), 12, gold, true)
	# Legs on points, a little apart, with pointed slippers.
	for s: float in [-1.0, 1.0]:
		kit.capsule(Vector3(s * 0.1, 0.42, 0.0), Vector3(s * 0.11, 1.0, 0.0), 0.065, skin, 5, 2)
		kit.cylinder(Vector3(s * 0.1, 0.28, 0.0), Vector3(s * 0.1, 0.5, 0.0), 0.0, 0.08, 5, pink, false, false)
	# The tutu: two layers of frills with scalloped edges.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), PackedVector2Array([Vector2(0.18, 0.98), Vector2(0.55, 0.92), Vector2(0.85, 0.95), Vector2(0.84, 1.0), Vector2(0.4, 1.12), Vector2(0.15, 1.15)]), 14, GentleUtil.gl("white"), true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), PackedVector2Array([Vector2(0.14, 1.1), Vector2(0.5, 1.02), Vector2(0.7, 1.07), Vector2(0.69, 1.12), Vector2(0.3, 1.22), Vector2(0.12, 1.25)]), 14, pink, true)
	var fr: Array[Color] = [GentleUtil.gl("white"), pink]
	GentleUtil.scallops(kit, 0.95, 0.84, 14, 0.14, fr, 0.0)
	# Bodice, neck, head, bun and a tiny crown.
	kit.sphere(Vector3(0.0, 1.5, 0.0), 0.24, GentleUtil.gl("magenta"), 8, 4, true, Vector3(0.85, 1.4, 0.7))
	kit.sphere(Vector3(0.0, 1.9, 0.0), 0.19, skin, 8, 4, true)
	kit.sphere(Vector3(0.0, 2.1, 0.05), 0.12, GentleUtil.gl("wood_dark"), 6, 3, true)
	kit.sphere(Vector3(0.0, 2.0, 0.04), 0.18, GentleUtil.gl("wood_dark"), 6, 3, true, Vector3(1.0, 0.6, 1.0))
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.06, 0.0)), 0.17, 0.025, 8, 3, gold)
	for s2: float in [-1.0, 1.0]:
		kit.sphere(Vector3(s2 * 0.07, 1.93, -0.17), 0.03, GentleUtil.gl("navy"), 4, 2, true)
		kit.sphere(Vector3(s2 * 0.12, 1.86, -0.15), 0.035, GentleUtil.gl("blush"), 4, 2, true)
	# Arms: a graceful oval over the head.
	for s3: float in [-1.0, 1.0]:
		var p0: Vector3 = Vector3(s3 * 0.2, 1.62, 0.0)
		var p1: Vector3 = Vector3(s3 * 0.55, 1.95, 0.0)
		var p2: Vector3 = Vector3(s3 * 0.45, 2.4, 0.0)
		var p3: Vector3 = Vector3(s3 * 0.05, 2.62, 0.0)
		GentleUtil.rod(kit, p0, p1, 0.04, skin, 4)
		GentleUtil.rod(kit, p1, p2, 0.04, skin, 4)
		GentleUtil.rod(kit, p2, p3, 0.035, skin, 4)
	kit.sphere(Vector3(0.0, 2.64, 0.0), 0.06, skin, 4, 2, true)
	kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(1.9, 1.9, 1.9)), Vector3.ZERO))


static func _key(kit: MeshKit) -> void:
	# Built along +X from the wall: a shaft with collars, and a big ornate bow with
	# a heart in the middle. All gold, the heart pink.
	var gold: Color = GentleUtil.mt("gold")
	var dark: Color = GentleUtil.tone(GentleUtil.mt("gold"), -0.25)
	kit.cylinder(Vector3(-0.1, 0.0, 0.0), Vector3(0.95, 0.0, 0.0), 0.2, 0.2, 8, dark, true, true)
	for x: float in [0.0, 0.4]:
		kit.cylinder(Vector3(x, 0.0, 0.0), Vector3(x + 0.12, 0.0, 0.0), 0.34, 0.34, 8, gold, true, true)
	var tilt: Basis = Basis(Vector3(0, 0, 1), PI * 0.5)
	kit.torus(Transform3D(tilt, Vector3(1.05, 0.0, 0.0)), 1.25, 0.2, gold, 14, 5)
	# Six lobes round the bow, like a clover.
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		kit.sphere(Vector3(1.05, sin(a) * 1.5, cos(a) * 1.5), 0.33, gold, 6, 3, true)
	for i2: int in 6:
		var a2: float = TAU * float(i2) / 6.0
		kit.sphere(Vector3(1.28, sin(a2) * 1.5, cos(a2) * 1.5), 0.13, GentleUtil.gw("pink"), 5, 3, true)
	kit.pictogram(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.0, 0.0, 0.0)), 0.9, gold, GentleUtil.gl("pink"), "heart", gold)


static func _note(kit: MeshKit, double: bool) -> void:
	var col: Color = GentleUtil.gw("yellow")
	kit.sphere(Vector3(0.0, 0.0, 0.0), 0.24, col, 6, 3, true, Vector3(1.2, 0.8, 0.8), Basis(Vector3(0, 0, 1), 0.4))
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.26, 0.55, 0.0)), Vector3(0.04, 0.55, 0.04), col, 0.0)
	kit.tri_flat(Vector3(0.3, 1.1, 0.0), Vector3(0.75, 0.7, 0.0), Vector3(0.3, 0.8, 0.0), col, Vector3.BACK)
	kit.tri_flat(Vector3(0.3, 1.1, 0.0), Vector3(0.75, 0.7, 0.0), Vector3(0.3, 0.8, 0.0), col, Vector3.FORWARD)
	if double:
		kit.sphere(Vector3(0.6, -0.15, 0.0), 0.24, col, 6, 3, true, Vector3(1.2, 0.8, 0.8), Basis(Vector3(0, 0, 1), 0.4))
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.86, 0.4, 0.0)), Vector3(0.04, 0.55, 0.04), col, 0.0)
		kit.box(Transform3D(Basis(Vector3(0, 0, 1), -0.12), Vector3(0.58, 0.95, 0.0)), Vector3(0.32, 0.07, 0.04), col, 0.0)


## Tufted velvet in the corners round the turning floor: diamonds in two pinks
## with a gold button in each, and a gold pipe along the edge of the floor.
static func _velvet_corners(kit: MeshKit) -> void:
	var diamond: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.46), Vector2(0.46, 0.0), Vector2(0.0, -0.46), Vector2(-0.46, 0.0)])
	var flat: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	var n: int = 0
	for ix: int in 10:
		for iz: int in 11:
			var x: float = -4.05 + 0.9 * float(ix)
			var z: float = -4.7 + 0.9 * float(iz)
			if x * x + z * z < 4.55 * 4.55 or absf(x) > HALF_X - 0.6 or absf(z) > HALF_Z - 0.6:
				continue
			var col: Color = GentleUtil.gl("pink") if n % 2 == 0 else GentleUtil.gl("magenta")
			kit.plate(Transform3D(flat, Vector3(x, FLOOR_Y + 0.02, z)), diamond, 0.05, col)
			kit.sphere(Vector3(x, FLOOR_Y + 0.07, z), 0.07, GentleUtil.mt("gold"), 5, 3, true)
			n += 1
