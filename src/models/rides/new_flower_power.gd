# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Petal Spin, 5 by 5 tiles. A huge flower on a green stem. The head turns
## while eight pink petals, three riders on each, close up and open out again.
## The middle is a dome of sunflower seeds, two leaves sway on the stem, three
## bees circle the flower and a garden grows round it.
## Palette: magenta and pink, sun yellow, orange, leaf green and sky blue.
## Seats: 8 petals with 3 riders. Parts: 0 the head, 1 to 8 the petals (swing),
## 9 and 10 the leaves (swing), 11 the bees (spin), 12 the windmill flower.

const U: GDScript = preload("res://src/models/rides/new_util_d.gd")
const HEAD_Y: float = 6.4
const HINGE_R: float = 2.1
const PETAL_L: float = 5.3
const REST: float = 0.38
const PETALS: int = 8


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	_garden(base)
	_stem(base)
	_corners(base)
	var head: MeshKit = MeshKit.new()
	_head(head)
	var head_i: int = ContentUtil.add_part(result, head, Transform3D(Basis.IDENTITY, Vector3(0.0, HEAD_Y, 0.0)), -1, "spin", Vector3.UP, 0.6, 0.0, 0.0)
	var petal_mesh: Array[ArrayMesh] = []
	var petal_tris: Array[int] = []
	var tones: Array[Array] = [["magenta", "pink"], ["pink", "blush"]]
	for t: int in tones.size():
		var pk: MeshKit = MeshKit.new()
		_petal(pk, GentleUtil.gl(str(tones[t][0])), GentleUtil.gl(str(tones[t][1])))
		petal_mesh.append(pk.build())
		petal_tris.append(pk.tri_count())
	for i: int in PETALS:
		var a: float = TAU * float(i) / float(PETALS)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var yaw: Basis = Basis(Vector3.UP, atan2(out.x, out.z))
		var piv: Transform3D = Transform3D(yaw * Basis(Vector3.RIGHT, -REST), out * HINGE_R + Vector3(0.0, -0.1, 0.0))
		var part: int = GentleUtil.add_shared_part(result, petal_mesh[i % 2], petal_tris[i % 2], piv, head_i, "swing", Vector3.RIGHT, 0.3, 0.38, 0.125 * float(i))
		var facing: Basis = Basis(Vector3.UP, PI)
		for sx: float in [-0.62, 0.0, 0.62]:
			ContentUtil.add_seat(result, part, Transform3D(facing, Vector3(sx, 0.3, 3.2)))
	# Leaves sway on the stem.
	var leaf: MeshKit = MeshKit.new()
	_leaf(leaf)
	var lp: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, 0.8), Vector3(0.0, 2.3, 0.0)), Transform3D(Basis(Vector3.UP, 0.8 + PI), Vector3(0.0, 3.4, 0.0))]
	for k: int in 2:
		ContentUtil.add_part(result, leaf, lp[k], -1, "swing", Vector3.RIGHT, 0.35, 0.18, 0.5 * float(k))
	# Bees circle the flower.
	var bees: MeshKit = MeshKit.new()
	_bees(bees)
	ContentUtil.add_part(result, bees, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), -1, "spin", Vector3.UP, -0.45, 0.0, 0.0)
	# A pinwheel flower in the garden.
	var pin: MeshKit = MeshKit.new()
	_pinflower(pin)
	ContentUtil.add_part(result, pin, Transform3D(Basis(Vector3.UP, -0.7), Vector3(-7.4, 1.7, 7.4)), -1, "spin", Vector3(0.0, 0.0, 1.0), 1.6, 0.0, 0.0)
	for idle_i: int in range(9, result.parts.size()):
		ContentUtil.set_idle(result, idle_i, 0.8)
	result.lights = [Vector3(0.0, HEAD_Y + 1.8, 0.0), Vector3(6.2, 3.0, 6.2), Vector3(-6.2, 3.0, -6.2), Vector3(6.2, 3.0, -6.2)]
	return ContentUtil.finish(result, base)


# The garden bed: grass, a stone ring, a picket fence with a gate, a path.
static func _garden(kit: MeshKit) -> void:
	var grass: Color = GentleUtil.gl("grass")
	var grass2: Color = GentleUtil.gl("grass2")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(10.2, 0.0), Vector2(10.2, 0.2), Vector2(10.0, 0.26), Vector2(0.0, 0.26)]), 28, grass, false, 0.0, PackedColorArray([grass, grass2]))
	var stone: Color = GentleUtil.gl("stone")
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)), 2.9, 0.22, 20, 5, stone)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.26, 0.0)), PackedVector2Array([Vector2(2.9, 0.0), Vector2(1.6, 0.3), Vector2(0.9, 0.35), Vector2(0.0, 0.35)]), 14, GentleUtil.gl("wood_dark"), true)
	# Flowers in the bed.
	var petals: Array[String] = ["yellow", "white", "sky", "coral", "orange", "violet"]
	for i: int in 14:
		var a: float = TAU * float(i) / 14.0 + 0.2
		var p: Vector3 = Vector3(cos(a) * 2.2, 0.5, sin(a) * 2.2)
		kit.cylinder(p, p + Vector3(0.0, 0.5, 0.0), 0.03, 0.03, 3, GentleUtil.gl("leaf"), false, true)
		kit.sphere(p + Vector3(0.0, 0.56, 0.0), 0.16, GentleUtil.gl(petals[i % 6]), 5, 3, true, Vector3(1.0, 0.6, 1.0))
	# Picket fence. Open at the front, +Z.
	var posts: int = 52
	var white: Color = GentleUtil.gl("white")
	var tops: Array[String] = ["yellow", "pink", "sky", "mint"]
	for i2: int in posts:
		var a2: float = TAU * float(i2) / float(posts)
		if absf(a2 - PI * 0.5) < 0.28:
			continue
		var r: float = 9.4
		var p2: Vector3 = Vector3(cos(a2) * r, 0.26, sin(a2) * r)
		var yaw: Basis = Basis(Vector3.UP, -a2 + PI * 0.5)
		GentleUtil.bx(kit, Transform3D(yaw, p2 + Vector3(0.0, 0.5, 0.0)), Vector3(0.09, 0.5, 0.03), white)
		kit.cylinder(p2 + Vector3(0.0, 1.0, 0.0), p2 + Vector3(0.0, 1.16, 0.0), 0.09, 0.0, 4, GentleUtil.gl(tops[i2 % 4]), false, false)
	GentleUtil.arc_tube(kit, Vector3(0.0, 0.56, 0.0), 9.4, PI * 0.5 + 0.28, PI * 0.5 + TAU - 0.28, 44, 0.04, white, 4)
	GentleUtil.arc_tube(kit, Vector3(0.0, 0.9, 0.0), 9.4, PI * 0.5 + 0.28, PI * 0.5 + TAU - 0.28, 44, 0.04, white, 4)
	# Gate arch of leaves and flowers at the front.
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * 2.0
		var z: float = 9.2
		kit.cylinder(Vector3(x, 0.26, z), Vector3(x, 3.2, z), 0.13, 0.11, 5, GentleUtil.gl("wood"), false, true)
		for k: int in 5:
			kit.sphere(Vector3(x + sx * 0.05, 0.9 + 0.55 * float(k), z + 0.1), 0.28, GentleUtil.gl("leaf2"), 5, 3, true, Vector3(1.0, 0.8, 1.0))
		kit.sphere(Vector3(x, 3.3, z), 0.3, GentleUtil.gl(["pink", "yellow"][int(sx > 0.0)]), 6, 4, true)
	GentleUtil.arc_xy(kit, Vector3(0.0, 3.0, 9.2), 2.0, 0.0, 180.0, 12, 0.14, GentleUtil.gl("leaf"))
	for k2: int in 7:
		var an: float = PI * (float(k2) + 0.5) / 7.0
		var pp: Vector3 = Vector3(cos(an) * 2.0, 3.0 + sin(an) * 2.0, 9.3)
		kit.sphere(pp, 0.2, GentleUtil.gl(["pink", "yellow", "white", "coral"][k2 % 4]), 5, 3, true)
		U.dot(kit, pp + Vector3(0.0, 0.0, 0.14), 0.08, GentleUtil.gw("yellow"))
	# Stepping stones from the gate to the bed.
	for i3: int in 5:
		GentleUtil.bx(kit, Transform3D(Basis(Vector3.UP, 0.4 * float(i3)), Vector3(0.4 * sin(float(i3) * 1.7), 0.28, 8.2 - 1.0 * float(i3))), Vector3(0.45, 0.025, 0.32), stone)


# The stem: a gently swelling green column with nodes and thorns, and a cup of sepals.
static func _stem(kit: MeshKit) -> void:
	var s0: int = kit.size()
	var g: Color = GentleUtil.gl("leaf")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.3, 0.3), Vector2(0.75, 1.0), Vector2(0.52, 2.0), Vector2(0.5, 4.0), Vector2(0.6, HEAD_Y - 1.2), Vector2(0.9, HEAD_Y - 0.3)]), 10, g, true, 0.0, PackedColorArray([g, GentleUtil.gl("leaf2")]))
	for y: float in [2.3, 3.4]:
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), 0.55, 0.1, 10, 4, GentleUtil.gl("emerald"))
	kit.paint_from(s0, 2, g)
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0 + 0.3
		var p: Vector3 = Vector3(cos(a) * 0.55, 1.4 + float(i) * 0.7, sin(a) * 0.55)
		kit.cylinder(p, p + Vector3(cos(a) * 0.3, 0.1, sin(a) * 0.3), 0.07, 0.0, 4, GentleUtil.gl("yellow"), false, false)
	# A ring of lamp bulbs round the foot of the stem.
	var ring_cols: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("pink")]
	U.dots_ring(kit, 0.45, 1.25, 10, 0.1, ring_cols)


# The head: a dome of seeds, a ring of sepals, hinges, and a gold star.
static func _head(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var s0: int = kit.size()
	GentleUtil.dome(kit, Vector3(0.0, -0.05, 0.0), 2.35, 1.1, 14, 5, GentleUtil.gl("orange"))
	kit.paint_from(s0, 1, GentleUtil.gl("orange"))
	# Seeds in a spiral, like a sunflower.
	for i: int in 34:
		var t: float = float(i) / 34.0
		var a: float = float(i) * 2.39996
		var rad: float = 2.15 * sqrt(t)
		var h: float = 1.1 * sqrt(maxf(0.0, 1.0 - pow(rad / 2.35, 2.0)))
		var col: Color = GentleUtil.gw("yellow") if i % 3 != 0 else GentleUtil.gl("wood_dark")
		kit.sphere(Vector3(cos(a) * rad, h - 0.02, sin(a) * rad), 0.2, col, 4, 2, true, Vector3(1.0, 0.7, 1.0))
	# Sepals under the disc.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -1.0, 0.0)), PackedVector2Array([Vector2(0.9, 0.0), Vector2(1.9, 0.45), Vector2(2.25, 0.9)]), 8, GentleUtil.gl("leaf"), false)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), 2.3, 0.14, 14, 4, gold)
	for i2: int in PETALS:
		var a2: float = TAU * float(i2) / float(PETALS)
		var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		kit.sphere(out * (HINGE_R + 0.05) + Vector3(0.0, -0.12, 0.0), 0.3, gold, 6, 4, true)
		GentleUtil.bx(kit, Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), out * (HINGE_R - 0.2) + Vector3(0.0, -0.12, 0.0)), Vector3(0.45, 0.1, 0.4), gold)
	kit.star(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.55, 0.0)), 0.5, 0.1, GentleUtil.gw("white"), 5, 0.45)
	kit.star(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 1.55, 0.0)), 0.5, 0.1, GentleUtil.gw("white"), 5, 0.45)


# One petal in its own frame: the hinge at the origin, the petal along +Z, flat.
static func _petal(kit: MeshKit, body: Color, inner: Color) -> void:
	var s0: int = kit.size()
	var gold: Color = GentleUtil.mt("gold")
	var outline: PackedVector2Array = _petal_outline(1.0)
	kit.extrude(outline, -0.2, 0.0, body, Transform3D.IDENTITY, true)
	kit.paint_from(s0, 0, body)
	var s1: int = kit.size()
	kit.extrude(_petal_outline(0.82), 0.0, 0.05, inner, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.15)), true)
	kit.paint_from(s1, 0, inner)
	# A yellow spot at the root and two ribs.
	kit.extrude(_petal_outline(0.3), 0.05, 0.09, GentleUtil.gl("yellow"), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.3)), true)
	# Lap bar and the three benches.
	for sx: float in [-0.62, 0.0, 0.62]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx, 0.18, 3.2)), Vector3(0.26, 0.05, 0.3), GentleUtil.gl("yellow"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx, 0.58, 2.88)), Vector3(0.25, 0.3, 0.04), GentleUtil.gl("orange"))
	for sx2: float in [-1.0, 1.0]:
		GentleUtil.rod(kit, Vector3(sx2, 0.0, 3.8), Vector3(sx2, 0.78, 3.8), 0.04, gold, 4)
	GentleUtil.rod(kit, Vector3(-1.0, 0.78, 3.8), Vector3(1.0, 0.78, 3.8), 0.05, gold, 5)
	# Bulbs along the edge near the tip.
	for k: int in 7:
		var z: float = 1.2 + 0.62 * float(k)
		var hw: float = _half_width(z) * 0.97
		U.dot(kit, Vector3(hw, 0.03, z), 0.07, GentleUtil.gw("white"))
		U.dot(kit, Vector3(-hw, 0.03, z), 0.07, GentleUtil.gw("white"))
	U.dot(kit, Vector3(0.0, 0.05, PETAL_L - 0.1), 0.12, GentleUtil.gw("yellow"))


static func _half_width(z: float) -> float:
	var u: float = clampf(z / PETAL_L, 0.0, 1.0)
	return maxf(0.3, 1.65 * sin(PI * pow(u, 0.72)))


static func _petal_outline(s: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = 7
	for k: int in n + 1:
		var z: float = PETAL_L * s * float(k) / float(n)
		pts.append(Vector2(_half_width(z / s) * s, z))
	for k2: int in range(n, -1, -1):
		var z2: float = PETAL_L * s * float(k2) / float(n)
		pts.append(Vector2(-_half_width(z2 / s) * s, z2))
	# Drop the repeated tip point.
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.02:
			out.append(p)
	return out


# A leaf in its own frame, hinge at the origin, reaching along +Z, a little drooped.
static func _leaf(kit: MeshKit) -> void:
	var s0: int = kit.size()
	var g: Color = GentleUtil.gl("leaf2")
	var outline: PackedVector2Array = PackedVector2Array()
	for k: int in 8:
		var z: float = 0.4 + 3.0 * float(k) / 7.0
		outline.append(Vector2(0.7 * sin(PI * float(k) / 7.0) + 0.05, z))
	for k2: int in range(7, -1, -1):
		var z2: float = 0.4 + 3.0 * float(k2) / 7.0
		outline.append(Vector2(-(0.7 * sin(PI * float(k2) / 7.0) + 0.05), z2))
	var clean: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in outline:
		if clean.is_empty() or clean[clean.size() - 1].distance_to(p) > 0.03:
			clean.append(p)
	kit.extrude(clean, -0.05, 0.05, g, Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.0, 0.0, 0.5)), true)
	kit.cylinder(Vector3(0.0, 0.0, 0.3), Vector3(0.0, -0.6, 3.6), 0.07, 0.03, 4, GentleUtil.gl("emerald"), false, true)
	kit.paint_from(s0, 2, g)
	kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.6), 0.14, 0.12, 5, GentleUtil.gl("leaf"), false, true)


# Three bees on a ring, round bodies with stripes, wings and a smile.
static func _bees(kit: MeshKit) -> void:
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + 0.6
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var fwd: Vector3 = GentleUtil.tangent(a)
		var c: Vector3 = d * 8.0 + Vector3(0.0, 4.6 + 0.9 * float(i), 0.0)
		var bee0: int = kit.size()
		var yaw: Basis = GentleUtil.yaw_to(fwd)
		var xf: Transform3D = Transform3D(yaw, c)
		kit.sphere(c, 1.0, GentleUtil.gl("yellow"), 7, 4, true, Vector3(0.38, 0.38, 0.55), yaw)
		for k: int in 2:
			kit.sphere(xf * Vector3(0.0, 0.0, 0.12 + 0.28 * float(k)), 1.0, GentleUtil.gl("navy"), 6, 3, true, Vector3(0.4, 0.4, 0.07), yaw)
		kit.sphere(xf * Vector3(0.0, 0.05, -0.5), 0.28, GentleUtil.gl("yellow"), 6, 3, true)
		kit.sphere(xf * Vector3(-0.12, 0.12, -0.7), 0.07, GentleUtil.gl("white"), 4, 2, true)
		kit.sphere(xf * Vector3(0.12, 0.12, -0.7), 0.07, GentleUtil.gl("white"), 4, 2, true)
		kit.cylinder(xf * Vector3(0.0, 0.0, 0.5), xf * Vector3(0.0, -0.05, 0.75), 0.05, 0.0, 4, GentleUtil.gl("navy"), false, false)
		for sd: float in [-1.0, 1.0]:
			var w0: Vector3 = xf * Vector3(sd * 0.1, 0.3, -0.1)
			var w1: Vector3 = xf * Vector3(sd * 0.7, 0.55, -0.2)
			var w2: Vector3 = xf * Vector3(sd * 0.55, 0.45, 0.3)
			kit.tri_flat(w0, w1, w2, GentleUtil.gl("white"), Vector3.UP)
			kit.tri_flat(w0, w1, w2, GentleUtil.gl("white"), Vector3.DOWN)
		U.dot(kit, xf * Vector3(0.0, 0.0, 0.62), 0.1, GentleUtil.gw("yellow"))
		# A bee as big as a person.
		kit.transform_from(bee0, Transform3D(Basis.from_scale(Vector3.ONE * 3.0), c * -2.0))


# A pinwheel flower on a stick in the front left of the garden, facing the corner.
static func _pinflower(kit: MeshKit) -> void:
	var cols: Array[Color] = [GentleUtil.gl("sky"), GentleUtil.gl("yellow"), GentleUtil.gl("coral"), GentleUtil.gl("mint"), GentleUtil.gl("violet"), GentleUtil.gl("orange")]
	kit.sphere(Vector3.ZERO, 0.14, GentleUtil.mt("gold"), 5, 3, true)
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		var d: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var side: Vector3 = Vector3(-d.y, d.x, 0.0)
		kit.tri_flat(d * 0.05, d * 0.8, d * 0.8 + side * 0.4 + Vector3(0.0, 0.0, 0.05), cols[i], Vector3(0.0, 0.0, 1.0))
		kit.tri_flat(d * 0.05, d * 0.8, d * 0.8 + side * 0.4 + Vector3(0.0, 0.0, 0.05), cols[i], Vector3(0.0, 0.0, -1.0))


# Corners: a beehive, a bird bath, a gnome with a toadstool and a watering can.
static func _corners(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	# Beehive (back, -x -z): stacked golden rings with a door and bees.
	var b: Vector3 = Vector3(-7.4, 0.26, -7.4)
	kit.lathe(Transform3D(Basis.IDENTITY, b), PackedVector2Array([Vector2(1.1, 0.0), Vector2(1.15, 0.4), Vector2(0.95, 0.7), Vector2(1.05, 1.0), Vector2(0.8, 1.3), Vector2(0.85, 1.6), Vector2(0.5, 1.9), Vector2(0.0, 2.1)]), 10, GentleUtil.gl("yellow"), true, 0.0, PackedColorArray([GentleUtil.gl("yellow"), GentleUtil.gl("gold")]))
	kit.box(Transform3D(Basis(Vector3.UP, PI * 0.25), b + Vector3(0.75, 0.3, 0.75)), Vector3(0.22, 0.28, 0.06), GentleUtil.gl("navy"), 0.0)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, b + Vector3(0.0, -0.1, 0.0)), Vector3(1.4, 0.12, 1.4), GentleUtil.gl("wood"))
	U.dot(kit, b + Vector3(0.0, 2.2, 0.0), 0.12, GentleUtil.gw("yellow"))
	# Bird bath (back right): a bowl on a stem with a little blue bird.
	var p: Vector3 = Vector3(7.4, 0.26, -7.4)
	kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0.7, 0.0), Vector2(0.4, 0.2), Vector2(0.25, 1.0), Vector2(0.9, 1.3), Vector2(1.2, 1.6), Vector2(1.0, 1.7), Vector2(0.0, 1.5)]), 10, GentleUtil.gl("stone"), true)
	kit.pool(p + Vector3(0.0, 1.62, 0.0), 0.95, GentleUtil.gs("water"), 10)
	kit.sphere(p + Vector3(0.3, 1.9, 0.0), 1.0, GentleUtil.gl("sky"), 6, 4, true, Vector3(0.2, 0.2, 0.28))
	kit.sphere(p + Vector3(0.3, 2.1, -0.25), 0.13, GentleUtil.gl("sky"), 5, 3, true)
	kit.cylinder(p + Vector3(0.3, 2.1, -0.36), p + Vector3(0.3, 2.07, -0.5), 0.04, 0.0, 4, GentleUtil.gl("orange"), false, false)
	# Gnome with a red cap on a toadstool (front right).
	var g: Vector3 = Vector3(7.4, 0.26, 6.9)
	kit.cylinder(g, g + Vector3(0.0, 0.8, 0.0), 0.28, 0.22, 6, GentleUtil.gl("warm"), true, true)
	GentleUtil.dome(kit, g + Vector3(0.0, 0.75, 0.0), 0.95, 0.5, 8, 3, GentleUtil.gl("red"))
	kit.sphere(g + Vector3(0.25, 1.1, 0.0), 1.0, GentleUtil.gl("white"), 4, 2, true, Vector3(0.18, 0.06, 0.18))
	kit.sphere(g + Vector3(0.0, 1.0, 0.0), 1.0, GentleUtil.gl("sky"), 7, 4, true, Vector3(0.28, 0.32, 0.26))
	kit.sphere(g + Vector3(0.0, 1.42, 0.0), 0.2, GentleUtil.gl("blush"), 6, 3, true)
	kit.cylinder(g + Vector3(0.0, 1.55, 0.0), g + Vector3(0.0, 2.15, 0.0), 0.2, 0.0, 6, GentleUtil.gl("red"), false, true)
	kit.cylinder(g + Vector3(0.0, 1.32, 0.15), g + Vector3(0.0, 1.0, 0.2), 0.16, 0.08, 5, GentleUtil.gl("white"), false, true)
	# Watering can (front left): a blue barrel with a long spout.
	var w: Vector3 = Vector3(-7.4, 0.26, 7.2)
	kit.lathe(Transform3D(Basis.IDENTITY, w), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.7, 0.0), Vector2(0.75, 0.8), Vector2(0.65, 1.2), Vector2(0.0, 1.2)]), 9, GentleUtil.gl("sky"), true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, w + Vector3(0.0, 0.5, 0.0)), 0.73, 0.04, 9, 4, gold)
	kit.cylinder(w + Vector3(0.5, 0.3, 0.0), w + Vector3(1.4, 1.4, 0.0), 0.12, 0.08, 5, GentleUtil.gl("sky"), false, true)
	kit.cylinder(w + Vector3(1.4, 1.4, 0.0), w + Vector3(1.55, 1.55, 0.0), 0.2, 0.2, 6, gold, true, true)
	GentleUtil.arc_xy(kit, w + Vector3(-0.2, 1.2, 0.0), 0.5, 0.0, 180.0, 8, 0.06, GentleUtil.gl("sky"))
	# Sunflowers along the sides.
	for k: int in 4:
		var q: Vector3 = Vector3(-9.0 if k % 2 == 0 else 9.0, 0.26, -3.0 + 4.0 * float(k / 2) + 0.7 * float(k))
		kit.cylinder(q, q + Vector3(0.0, 2.8 + 0.3 * float(k), 0.0), 0.08, 0.06, 4, GentleUtil.gl("leaf"), false, true)
		var top: Vector3 = q + Vector3(0.0, 2.9 + 0.3 * float(k), 0.0)
		kit.sphere(top, 0.55, GentleUtil.gl("yellow"), 8, 3, true, Vector3(1.0, 1.0, 0.3), Basis(Vector3.UP, PI * 0.25 * float(k)))
		kit.sphere(top + Vector3(0.0, 0.0, 0.0), 0.28, GentleUtil.gl("wood_dark"), 6, 3, true, Vector3(1.0, 1.0, 0.6), Basis(Vector3.UP, PI * 0.25 * float(k)))
