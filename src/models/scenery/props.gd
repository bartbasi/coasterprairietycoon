# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Rocks, fences, benches, bins, lamps, fountains and other general props.
## Path items and fences are edge pieces: origin on the edge middle, long side
## along X, the front (where a guest sits) toward +Z. params "kind" picks the
## shape. Walls are 3.0 tall and roofs sit on y = 3.0, so they line up.
##
## params "broken" true gives a bench, bin, lamp or queue screen that a guest
## broke: snapped or tipped over, switched off, with a yellow warning sign
## floating over it, so it reads from any camera turn.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const ShadowKit = preload("res://src/models/kit/shadow_kit.gd")
## Path items that have a broken look.
const BROKEN_KINDS: Array[String] = ["bench", "bin", "lamp", "screen"]


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	# params "shadow" true: the path view's shadow only copy (ShadowKit).
	var kit: MeshKit = ShadowKit.new() if bool(params.get("shadow", false)) else MeshKit.new()
	var kind: String = str(params.get("kind", "rock_small"))
	if bool(params.get("broken", false)) and BROKEN_KINDS.has(kind):
		_broken(kit, kind)
		return ContentUtil.finish(result, kit)
	match kind:
		"rock_small":
			_rock(kit, Vector3(0.0, 0.3, 0.0), 0.62, Vector3(1.25, 0.8, 1.0), 61, "stone")
			_rock(kit, Vector3(0.55, 0.15, 0.4), 0.3, Vector3(1.0, 0.8, 1.0), 62, "stone_warm")
			K.blob(kit, Vector3(-0.1, 0.62, -0.05), 0.3, K.mt("stone_moss"), 63, Vector3(1.4, 0.4, 1.2), 7, 4, 0.1, -0.15, 0.1)
		"rock_large":
			_rock(kit, Vector3(0.0, 0.8, 0.0), 1.45, Vector3(1.2, 0.8, 1.0), 71, "stone")
			_rock(kit, Vector3(1.1, 0.4, 0.8), 0.8, Vector3(1.0, 0.8, 1.0), 72, "stone_warm")
			_rock(kit, Vector3(-1.0, 0.3, 0.9), 0.5, Vector3(1.0, 0.8, 1.0), 73, "stone_dark")
			K.blob(kit, Vector3(0.1, 1.75, 0.1), 0.7, K.mt("stone_moss"), 74, Vector3(1.5, 0.4, 1.3), 8, 4, 0.1, -0.15, 0.12)
			for p: Vector3 in [Vector3(0.7, 1.7, 0.5), Vector3(-0.4, 1.65, 0.6)]:
				kit.sphere(p, 0.14, K.mt("pink"), 5, 2, true)
		"fence_plain":
			for x: float in [-1.9, 0.0, 1.9]:
				kit.block(Vector3(x - 0.08, 0.0, -0.08), Vector3(x + 0.08, 1.05, 0.08), K.mt("trunk"), 0.0)
				kit.sphere(Vector3(x, 1.08, 0.0), 0.1, K.me("gold"), 5, 3, true)
			for y: float in [0.35, 0.75]:
				kit.block(Vector3(-1.95, y, -0.04), Vector3(1.95, y + 0.12, 0.04), K.mt("trunk_dark"), 0.0)
		"fence_picket":
			for k: int in 10:
				var x2: float = -1.8 + 0.4 * float(k)
				var c: Color = K.gl("white") if k % 2 == 0 else K.gl("warm_white")
				kit.block(Vector3(x2 - 0.11, 0.0, -0.03), Vector3(x2 + 0.11, 0.85, 0.03), c, 0.0)
				kit.tri_flat(Vector3(x2 - 0.11, 0.85, 0.0), Vector3(x2 + 0.11, 0.85, 0.0), Vector3(x2, 1.05, 0.0), c, Vector3.BACK)
				kit.tri_flat(Vector3(x2 - 0.11, 0.85, 0.0), Vector3(x2 + 0.11, 0.85, 0.0), Vector3(x2, 1.05, 0.0), c, Vector3.FORWARD)
			for y2: float in [0.25, 0.6]:
				kit.block(Vector3(-2.0, y2, 0.03), Vector3(2.0, y2 + 0.1, 0.1), K.gl("sky"), 0.0)
			for sx: float in [-2.0, 2.0]:
				kit.block(Vector3(sx - 0.06, 0.0, 0.03), Vector3(sx + 0.06, 1.0, 0.12), K.gl("sky"), 0.0)
		"bench":
			var wood: Color = K.gl("coral")
			var frame: Color = K.me("navy")
			for zz: float in [-0.2, -0.05, 0.1]:
				kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.48, zz)), Vector3(0.9, 0.035, 0.06), wood, 0.0)
			for yy: float in [0.7, 0.88]:
				kit.box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, yy, -0.3)), Vector3(0.9, 0.06, 0.03), wood, 0.0)
			for x3: float in [-0.82, 0.82]:
				kit.box(Transform3D(Basis.IDENTITY, Vector3(x3, 0.24, -0.04)), Vector3(0.04, 0.24, 0.24), frame, 0.0)
				kit.box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(x3, 0.7, -0.3)), Vector3(0.04, 0.3, 0.03), frame, 0.0)
				kit.box(Transform3D(Basis.IDENTITY, Vector3(x3, 0.62, -0.05)), Vector3(0.05, 0.03, 0.26), K.gl("white"), 0.0)
			for sx2: float in [-0.35, 0.35]:
				ContentUtil.add_seat(result, -1, Transform3D(Basis(Vector3.UP, PI), Vector3(sx2, 0.5, 0.0)))
		"bin":
			var st: int = kit.size()
			kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.34, 0.8), Vector2(0.0, 0.8)]), 6, K.gl("teal"), true)
			kit.shade_base_from(st, 0.0, 0.5, 0.8)
			kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(0.325, 0.0), Vector2(0.335, 0.0), Vector2(0.335, 0.13), Vector2(0.325, 0.13)]), 6, K.gl("white"), true)
			var fill: int = clampi(int(params.get("fill", 0)), 0, 2)
			var lid: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.0))
			if fill > 0:
				lid = _bin_rubbish(kit, fill)
			kit.lathe(lid, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0.0), Vector2(0.34, 0.1), Vector2(0.2, 0.2), Vector2(0.0, 0.24)]), 6, K.me("navy"), true)
			kit.block(Vector3(-0.14, 0.52, 0.29), Vector3(0.14, 0.66, 0.34), K.mt("navy"))
		"lamp":
			var post: Color = K.me("navy")
			kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.28, 0.0), Vector2(0.22, 0.12), Vector2(0.12, 0.3), Vector2(0.09, 0.6), Vector2(0.06, 2.9), Vector2(0.0, 2.9)]), 6, post, true)
			K.torus(kit, Vector3(0.0, 0.62, 0.0), 0.1, 0.035, K.me("gold"), Vector3.UP, 6, 3)
			K.torus(kit, Vector3(0.0, 2.5, 0.0), 0.08, 0.03, K.me("gold"), Vector3.UP, 6, 3)
			kit.cylinder(Vector3(0.0, 2.9, 0.0), Vector3(0.0, 3.1, 0.0), 0.2, 0.1, 6, post, true, true)
			kit.sphere(Vector3(0.0, 3.4, 0.0), 0.3, K.gw("warm_white"), 6, 4, true)
			kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.62, 0.0)), PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.34, -0.02), Vector2(0.28, 0.1), Vector2(0.1, 0.24), Vector2(0.0, 0.3)]), 6, K.gl("coral"), true)
			result.lights = [Vector3(0.0, 3.3, 0.0)]
		"mister":
			# A water pipe on two posts over the queue, with five nozzles and
			# a puff of mist under each. The pipe runs along local x at 2.3 m.
			for sx4: float in [-1.25, 1.25]:
				kit.cylinder(Vector3(sx4, 0.0, 0.0), Vector3(sx4, 2.3, 0.0), 0.06, 0.05, 5, K.me("navy"), true, true)
			kit.cylinder(Vector3(-1.25, 2.3, 0.0), Vector3(1.25, 2.3, 0.0), 0.05, 0.05, 5, K.me("#C9D1DC"), true, true)
			for k4: int in 5:
				var nx: float = -1.0 + 0.5 * float(k4)
				kit.cylinder(Vector3(nx, 2.3, 0.0), Vector3(nx, 2.18, 0.0), 0.03, 0.02, 4, K.me("gold"), false, true)
				kit.sphere(Vector3(nx, 1.9 - 0.08 * float(k4 % 2), 0.0), 0.2, K.gs("sky"), 5, 3, true, Vector3(1.2, 1.0, 1.2))
		"table":
			_table(kit, result, bool(params.get("parasol", false)))
		"drink_fountain":
			_drink_fountain(kit)
		"text_sign":
			# The posts only. The board with the player's words is drawn by the
			# view between them (3.2 by 1.1 m, bottom at 1.5 m).
			for sx3: float in [-1.5, 1.5]:
				kit.cylinder(Vector3(sx3, 0.0, 0.0), Vector3(sx3, 2.75, 0.0), 0.09, 0.08, 6, K.mt("trunk"), true, true)
				kit.sphere(Vector3(sx3, 2.8, 0.0), 0.12, K.me("gold"), 5, 3, true)
			kit.block(Vector3(-1.6, 1.4, -0.08), Vector3(1.6, 1.5, 0.08), K.mt("trunk_dark"), 0.0)
			kit.block(Vector3(-1.6, 2.6, -0.08), Vector3(1.6, 2.7, 0.08), K.mt("trunk_dark"), 0.0)
		"statue":
			var stone: Color = K.mt("stone_warm")
			kit.block(Vector3(-0.8, 0.0, -0.8), Vector3(0.8, 0.28, 0.8), K.mt("stone"), 0.05, 2)
			kit.block(Vector3(-0.6, 0.28, -0.6), Vector3(0.6, 0.62, 0.6), stone, 0.05, 2)
			kit.block(Vector3(-0.3, 0.4, 0.6), Vector3(0.3, 0.52, 0.63), K.me("gold"))
			kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.42, 0.0), Vector2(0.3, 0.5), Vector2(0.2, 1.0), Vector2(0.24, 1.25), Vector2(0.0, 1.3)]), 8, stone, true)
			kit.sphere(Vector3(0.0, 2.15, 0.0), 0.24, K.sh(stone, 0.1), 8, 6, true)
			kit.cylinder(Vector3(0.18, 1.75, 0.0), Vector3(0.5, 2.5, 0.0), 0.08, 0.07, 5, K.sh(stone, 0.05), false, true)
			K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.5, 2.78, -0.05)), 0.26, 0.1, K.me("gold"))
		"wall_brick":
			kit.block(Vector3(-2.0, 0.0, -0.2), Vector3(2.0, 2.8, 0.2), K.mt("joint"))
			var reds: Array[Color] = [K.mt("coral"), K.mt("#E8694A"), K.mt("#F07C58"), K.mt("#E25A44")]
			K.bricks(kit, -2.0, 2.0, 0.25, 2.8, 0.205, true, 0.5, 0.2125, 0.04, reds)
			K.bricks(kit, -2.0, 2.0, 0.25, 2.8, -0.205, false, 0.5, 0.2125, 0.04, reds)
			kit.block(Vector3(-2.0, 0.0, -0.24), Vector3(2.0, 0.25, 0.24), K.mt("stone_warm"))
			kit.block(Vector3(-2.0, 2.8, -0.26), Vector3(2.0, 3.0, 0.26), K.gl("warm_white"))
		"roof_flat":
			K.roof_posts(kit, K.gl("warm_white"), K.gl("red"))
			kit.block(Vector3(-2.1, 3.0, -2.1), Vector3(2.1, 3.3, 2.1), K.mt("warm_white"), 0.04, 1)
			kit.block(Vector3(-1.85, 3.3, -1.85), Vector3(1.85, 3.38, 1.85), K.mt("red"))
			kit.block(Vector3(-1.2, 3.38, -1.2), Vector3(1.2, 3.42, 1.2), K.mt("coral"))
			for i: int in 7:
				K.bulb(kit, Vector3(-1.8 + 0.6 * float(i), 3.15, 2.13), 0.07, K.gw("yellow"))
		"fountain":
			_fountain(kit, 3.2 if str(params.get("size", "F")) == "2x2" else 1.6, str(params.get("size", "F")) == "2x2")
		"jets":
			_jets_fountain(kit)
		"planter":
			var st2: int = kit.size()
			kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.72, 0.8), Vector2(0.78, 0.95), Vector2(0.0, 0.95)]), 6, K.gl("sky"), true)
			kit.shade_base_from(st2, 0.0, 0.6, 0.75)
			kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.88, 0.0)), PackedVector2Array([Vector2(0.7, 0.0), Vector2(0.84, 0.0), Vector2(0.84, 0.14), Vector2(0.7, 0.14)]), 6, K.gl("white"), false)
			K.blob(kit, Vector3(0.0, 1.2, 0.0), 0.7, K.mt("leaf"), 81, Vector3(1.05, 0.8, 1.05), 6, 4)
			var hues: Array[String] = ["pink", "yellow", "coral", "violet", "hot_pink", "white", "sun"]
			for i2: int in 6:
				var a: float = float(i2) * 2.4
				var rr: float = 0.15 + 0.12 * float(i2 % 4)
				kit.sphere(Vector3(cos(a) * rr * 1.5, 1.55 + 0.12 * float(i2 % 3), sin(a) * rr * 1.5), 0.2, K.mt(hues[i2 % hues.size()]), 4, 2, true)
		"lily":
			for p2: Vector3 in [Vector3(-0.55, 0.0, 0.2), Vector3(0.45, 0.0, -0.4), Vector3(0.3, 0.0, 0.6), Vector3(-0.3, 0.0, -0.6)]:
				kit.lathe(Transform3D(Basis.IDENTITY, p2), PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.45, 0.02), Vector2(0.48, 0.0), Vector2(0.0, 0.0)]), 8, K.gl("leaf_mid"), true)
			for fp: Vector3 in [Vector3(0.4, 0.05, -0.4), Vector3(-0.5, 0.05, 0.25)]:
				for k2: int in 6:
					var ang: float = TAU * float(k2) / 6.0
					kit.cylinder(fp + Vector3(0.0, 0.0, 0.0), fp + Vector3(cos(ang) * 0.2, 0.2, sin(ang) * 0.2), 0.02, 0.1, 4, K.mt("pink"), false, true)
				kit.sphere(fp + Vector3(0.0, 0.1, 0.0), 0.07, K.gw("yellow"), 5, 3, true)
		"pier":
			for p3: Vector3 in [Vector3(-0.5, 1.4, -0.4), Vector3(0.5, 1.8, 0.2), Vector3(-0.1, 1.2, 0.6)]:
				kit.cylinder(Vector3(p3.x, -0.4, p3.z), Vector3(p3.x, p3.y, p3.z), 0.17, 0.15, 6, K.mt("trunk"), true, true)
				kit.sphere(Vector3(p3.x, p3.y, p3.z), 0.15, K.mt("trunk_dark"), 6, 3, true, Vector3(1.0, 0.5, 1.0))
				K.torus(kit, Vector3(p3.x, p3.y - 0.25, p3.z), 0.16, 0.035, K.mt("stone_warm"), Vector3.UP, 8, 4)
				K.torus(kit, Vector3(p3.x, p3.y - 0.4, p3.z), 0.16, 0.035, K.mt("stone_warm"), Vector3.UP, 8, 4)
			kit.sphere(Vector3(0.5, 2.0, 0.2), 0.12, K.gw("warm_white"), 6, 4, true)
		"screen":
			for x4: float in [-1.7, 1.7]:
				kit.cylinder(Vector3(x4, 0.0, 0.0), Vector3(x4, 2.3, 0.0), 0.08, 0.06, 6, K.me("navy"), true, true)
				kit.sphere(Vector3(x4, 2.35, 0.0), 0.1, K.me("gold"), 5, 3, true)
			kit.block(Vector3(-1.95, 1.2, -0.1), Vector3(1.95, 2.3, 0.1), K.gl("navy"), 0.05, 1)
			kit.block(Vector3(-1.8, 1.3, 0.1), Vector3(1.8, 2.2, 0.13), K.gw("sky"))
			kit.block(Vector3(-1.4, 1.95, 0.13), Vector3(1.4, 2.05, 0.16), K.gw("white"))
			kit.block(Vector3(-1.4, 1.65, 0.13), Vector3(0.4, 1.75, 0.16), K.gw("mint"))
			kit.block(Vector3(-1.4, 1.45, 0.13), Vector3(-0.1, 1.55, 0.16), K.gw("yellow"))
			K.bulb_string(kit, Vector3(-1.9, 2.35, 0.14), Vector3(1.9, 2.35, 0.14), 0.12, 9, [K.gw("yellow"), K.gw("coral"), K.gw("mint")] as Array[Color], 0.05)
			result.lights = [Vector3(0.0, 1.75, 0.3)]
		"launch":
			kit.block(Vector3(-0.85, 0.0, -0.85), Vector3(0.85, 0.22, 0.85), K.gl("navy"), 0.04, 1)
			for i3: int in 8:
				var sx3: float = -0.8 + 0.2 * float(i3)
				kit.block(Vector3(sx3, 0.22, 0.8), Vector3(sx3 + 0.1, 0.25, 0.86), K.gl("yellow"))
			for t: Array in [[Vector3(-0.35, 0.22, -0.2), Vector3(-0.2, 1.1, -0.25), "red"], [Vector3(0.3, 0.22, -0.15), Vector3(0.45, 1.0, -0.2), "yellow"], [Vector3(0.0, 0.22, 0.3), Vector3(0.0, 1.2, 0.25), "sky"]]:
				var a1: Vector3 = t[0]
				var b1: Vector3 = t[1]
				kit.cylinder(a1, b1, 0.14, 0.12, 6, K.gl(str(t[2])), true, true)
				kit.cylinder(b1, b1 + Vector3(0.0, 0.08, 0.0), 0.15, 0.15, 6, K.me("gold"), true, true)
				kit.sphere(b1 + Vector3(0.0, 0.14, 0.0), 0.05, K.gw("orange"), 4, 3, true)
		_:
			return null
	return ContentUtil.finish(result, kit)


## A faceted boulder, darker at its foot, lighter on top.
static func _rock(kit: MeshKit, c: Vector3, r: float, sc: Vector3, seed_value: int, key: String) -> void:
	var st: int = kit.size()
	var base: Color = K.mt(key)
	kit.sphere(c, r, base, 7, 5, false, sc)
	kit.jitter_from(st, r * 0.16, seed_value)
	kit.grade_from(st, c.y - r * sc.y, c.y + r * sc.y, K.sh(base, -0.3), K.sh(base, 0.12))


## Moving water: the solid shader runs streaks down falling water and rings
## across still water (ModelStyle.flow()).
static func flow(key: String) -> Color:
	return ModelStyle.flow(K.col(key))


## A stone basin with water, a stack of bowls and spray. All the water moves:
## it runs down the jets and arcs and rings across the bowls.
static func _fountain(kit: MeshKit, basin: float, large: bool) -> void:
	var stone: Color = K.mt("stone_warm")
	var trim: Color = K.gl("warm_white")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(basin, 0.0), Vector2(basin + 0.05, 0.5), Vector2(basin + 0.08, 0.62), Vector2(basin - 0.3, 0.62), Vector2(basin - 0.3, 0.42), Vector2(0.0, 0.42)]), 12, stone, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), PackedVector2Array([Vector2(basin + 0.08, 0.62), Vector2(basin - 0.3, 0.62), Vector2(basin - 0.3, 0.66), Vector2(basin + 0.08, 0.66)]), 12, trim, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.46, 0.0)), PackedVector2Array([Vector2(basin - 0.3, 0.0), Vector2(0.0, 0.0)]), 12, flow("water"), false)
	K.torus(kit, Vector3(0.0, 0.5, 0.0), basin * 0.55, 0.045, flow("white"), Vector3.UP, 14, 4)
	var top: float = 0.4
	var tiers: Array[Vector2] = [Vector2(basin * 0.42, 1.15), Vector2(basin * 0.24, 2.0)]
	if large:
		tiers = [Vector2(basin * 0.42, 1.4), Vector2(basin * 0.27, 2.5), Vector2(basin * 0.15, 3.4)]
	var y: float = top
	for t: Vector2 in tiers:
		kit.cylinder(Vector3(0.0, y, 0.0), Vector3(0.0, t.y, 0.0), 0.28, 0.2, 7, stone, true, true)
		var st: int = kit.size()
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, t.y, 0.0)), PackedVector2Array([Vector2(0.0, -0.1), Vector2(0.25, -0.1), Vector2(t.x, 0.15), Vector2(t.x + 0.08, 0.3), Vector2(t.x - 0.12, 0.3), Vector2(t.x - 0.14, 0.2), Vector2(0.0, 0.2)]), 10, trim, true)
		kit.shade_base_from(st, t.y - 0.1, t.y + 0.2, 0.85)
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, t.y + 0.22, 0.0)), PackedVector2Array([Vector2(t.x - 0.13, 0.0), Vector2(0.0, 0.03)]), 10, flow("water"), false)
		# Water spilling over the lip as a few droplet pearls.
		for k: int in 4:
			var ang: float = float(k) * PI * 0.5 + 0.4
			kit.sphere(Vector3(cos(ang) * (t.x + 0.12), t.y + 0.05, sin(ang) * (t.x + 0.12)), 0.07, flow("water"), 4, 3, true)
		y = t.y + 0.25
	# Spray: a tall central jet and falling droplets.
	var tip: float = y + (1.0 if not large else 1.3)
	kit.cylinder(Vector3(0.0, y, 0.0), Vector3(0.0, tip, 0.0), 0.09, 0.03, 5, flow("white"), false, true)
	kit.sphere(Vector3(0.0, tip + 0.05, 0.0), 0.16, flow("water"), 6, 4, true)
	var jets: int = 6 if not large else 8
	for k2: int in jets:
		var a2: float = TAU * float(k2) / float(jets)
		var from: Vector3 = Vector3(cos(a2) * 0.25, y, sin(a2) * 0.25)
		var to: Vector3 = Vector3(cos(a2) * basin * 0.5, 0.55, sin(a2) * basin * 0.5)
		K.arc(kit, from, to, 0.6, 0.04, flow("water"), 3)
	if large:
		for k3: int in 4:
			var a3: float = TAU * float(k3) / 4.0 + PI * 0.25
			var px: float = cos(a3) * (basin + 0.15)
			var pz: float = sin(a3) * (basin + 0.15)
			kit.cylinder(Vector3(px, 0.0, pz), Vector3(px, 1.0, pz), 0.22, 0.17, 6, stone, true, true)
			kit.sphere(Vector3(px, 1.15, pz), 0.2, K.me("gold"), 6, 4, true)


## A ground level plaza fountain: a shallow basin with many jets in a ring.
static func _jets_fountain(kit: MeshKit) -> void:
	var stone: Color = K.mt("stone_warm")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.8, 0.0), Vector2(1.84, 0.35), Vector2(1.55, 0.35), Vector2(1.55, 0.2), Vector2(0.0, 0.2)]), 12, stone, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.0)), PackedVector2Array([Vector2(1.55, 0.0), Vector2(0.0, 0.0)]), 12, flow("teal"), false)
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		var c: Color = K.gl("mint") if i % 2 == 0 else K.gl("sky")
		kit.block(Vector3(cos(a) * 1.7 - 0.12, 0.35, sin(a) * 1.7 - 0.12), Vector3(cos(a) * 1.7 + 0.12, 0.4, sin(a) * 1.7 + 0.12), c)
	for ring: int in 2:
		var n: int = 6 if ring == 0 else 4
		var rr: float = 1.15 if ring == 0 else 0.55
		var h: float = 1.3 if ring == 0 else 2.2
		for i2: int in n:
			var a2: float = TAU * float(i2) / float(n) + float(ring) * 0.3
			var bx: float = cos(a2) * rr
			var bz: float = sin(a2) * rr
			kit.cylinder(Vector3(bx, 0.24, bz), Vector3(bx * 0.8, h, bz * 0.8), 0.07, 0.03, 5, flow("white"), false, true)
			kit.sphere(Vector3(bx * 0.8, h + 0.05, bz * 0.8), 0.1, flow("water"), 5, 3, true)
			if ring == 0:
				K.arc(kit, Vector3(bx * 0.8, h, bz * 0.8), Vector3(bx * 1.0, 0.3, bz * 1.0), 0.15, 0.035, flow("water"), 2)
	kit.cylinder(Vector3(0.0, 0.24, 0.0), Vector3(0.0, 3.0, 0.0), 0.09, 0.03, 5, flow("white"), false, true)
	kit.sphere(Vector3(0.0, 3.08, 0.0), 0.16, flow("sky"), 6, 4, true)


# Bins that fill up ------------------------------------------------------------

## What sticks out of a bin that is filling up, and where its lid goes.
## fill 1, nearly full: the lid rides up on the rubbish, and a ring of
## paper, cups and wrappers shows all round under it, from any side. fill 2,
## full: a tied grey bag swells high out of the top with cups on it, the lid
## has slid off to one side, and a second bag and a squashed cup lie on the
## ground beside it. The shapes change, not only the colors, so it reads
## when small.
static func _bin_rubbish(kit: MeshKit, fill: int) -> Transform3D:
	var bag: Color = K.gl("#9097B0")
	var bits: Array[String] = ["white", "red", "yellow", "white", "sky", "coral", "white", "yellow"]
	if fill == 1:
		K.blob(kit, Vector3(0.0, 0.86, 0.0), 0.34, K.mt("warm_white"), 41, Vector3(1.0, 0.55, 1.0), 8, 4, 0.12)
		for i: int in bits.size():
			var a: float = TAU * float(i) / float(bits.size()) + 0.3
			var out: Vector3 = Vector3(sin(a), 0.0, cos(a))
			var at: Vector3 = out * 0.36 + Vector3(0.0, 0.92 + 0.04 * float(i % 3), 0.0)
			if i % 2 == 0:
				kit.sphere(at, 0.11, K.mt(bits[i]), 5, 3, false, Vector3(1.0, 0.8, 1.0))
			else:
				kit.box(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.5), at), Vector3(0.1, 0.035, 0.08), K.gl(bits[i]))
		# A cup and a straw stick up past the lid.
		kit.cylinder(Vector3(0.16, 0.9, 0.14), Vector3(0.3, 1.3, 0.24), 0.055, 0.08, 6, K.gl("red"), true, false)
		kit.cylinder(Vector3(0.29, 1.28, 0.23), Vector3(0.33, 1.46, 0.25), 0.014, 0.014, 3, K.mt("white"), false, false)
		# Lifted on the heap and sitting crooked.
		return Transform3D(Basis(Vector3.RIGHT, -0.22) * Basis(Vector3.BACK, -0.18), Vector3(-0.04, 1.06, 0.0))
	# The bag in the bin, swelling well over the rim, with its knot on top.
	kit.sphere(Vector3(0.0, 1.0, 0.0), 0.4, bag, 8, 5, true, Vector3(1.0, 0.85, 1.0))
	kit.cylinder(Vector3(0.0, 1.3, 0.0), Vector3(0.06, 1.52, 0.04), 0.09, 0.02, 5, bag, true, false)
	# Cups and a carton on the heap.
	kit.cylinder(Vector3(-0.2, 1.12, 0.15), Vector3(-0.26, 1.4, 0.24), 0.06, 0.09, 6, K.gl("red"), true, false)
	kit.cylinder(Vector3(-0.25, 1.39, 0.23), Vector3(-0.22, 1.58, 0.22), 0.014, 0.014, 3, K.mt("white"), false, false)
	kit.cylinder(Vector3(0.22, 1.1, 0.16), Vector3(0.36, 1.3, 0.28), 0.06, 0.085, 6, K.gl("white"), true, false)
	kit.box(Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, 0.3), Vector3(0.04, 1.3, -0.24)), Vector3(0.1, 0.07, 0.06), K.gl("yellow"))
	# The second bag on the ground beside the bin, and a squashed cup.
	kit.sphere(Vector3(0.66, 0.28, 0.06), 0.3, bag, 8, 5, true, Vector3(1.0, 0.92, 0.95))
	kit.cylinder(Vector3(0.66, 0.52, 0.06), Vector3(0.7, 0.72, 0.08), 0.08, 0.02, 5, bag, true, false)
	kit.cylinder(Vector3(-0.48, 0.05, 0.3), Vector3(-0.68, 0.07, 0.42), 0.07, 0.09, 6, K.gl("red"), true, false)
	# The lid has slid off the heap and leans on the bin's side.
	return Transform3D(Basis(Vector3.BACK, 1.15) * Basis(Vector3.RIGHT, 0.2), Vector3(-0.48, 0.42, 0.04))


# Broken path items -----------------------------------------------------------

## A broken bench, bin, lamp or queue screen, plus the warning sign.
static func _broken(kit: MeshKit, kind: String) -> void:
	match kind:
		"bench":
			# Snapped in the middle: the left half stands, the right half has
			# dropped to the ground, and a slat lies in front.
			var wood: Color = K.gl("coral")
			var frame: Color = K.me("navy")
			for zz: float in [-0.2, -0.05, 0.1]:
				kit.box(Transform3D(Basis.IDENTITY, Vector3(-0.45, 0.48, zz)), Vector3(0.45, 0.035, 0.06), wood)
			for yy: float in [0.7, 0.88]:
				kit.box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(-0.45, yy, -0.3)), Vector3(0.45, 0.06, 0.03), wood)
			kit.box(Transform3D(Basis.IDENTITY, Vector3(-0.82, 0.24, -0.04)), Vector3(0.04, 0.24, 0.24), frame)
			kit.box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(-0.82, 0.7, -0.3)), Vector3(0.04, 0.3, 0.03), frame)
			var st: int = kit.size()
			for zz2: float in [-0.2, 0.1]:
				kit.box(Transform3D(Basis.IDENTITY, Vector3(0.45, 0.48, zz2)), Vector3(0.43, 0.035, 0.06), wood)
			kit.box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.45, 0.79, -0.3)), Vector3(0.43, 0.06, 0.03), wood)
			kit.box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.82, 0.7, -0.3)), Vector3(0.04, 0.3, 0.03), frame)
			var pivot: Vector3 = Vector3(0.0, 0.48, 0.0)
			kit.transform_from(st, Transform3D(Basis.IDENTITY, pivot) * Transform3D(Basis(Vector3.BACK, -0.5), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot))
			# The right leg lies flat; a loose slat and splinters at the snap.
			kit.box(Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.95, 0.05, 0.25)), Vector3(0.04, 0.04, 0.24), frame)
			kit.box(Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.25, 0.04, 0.5)), Vector3(0.42, 0.035, 0.06), wood)
			for sp: Vector3 in [Vector3(0.03, 0.5, -0.05), Vector3(0.0, 0.47, 0.1)]:
				kit.box(Transform3D(Basis(Vector3.BACK, 0.6), sp), Vector3(0.06, 0.015, 0.02), K.mt("trunk_dark"))
			_warn(kit, Vector3(0.0, 1.9, 0.0))
		"bin":
			# Knocked over on its side, the lid rolled off, litter spilling out.
			var st2: int = kit.size()
			kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.34, 0.8), Vector2(0.0, 0.8)]), 8, K.gl("teal"), true)
			kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(0.325, 0.0), Vector2(0.335, 0.0), Vector2(0.335, 0.13), Vector2(0.325, 0.13)]), 8, K.gl("white"), true)
			kit.transform_from(st2, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.45, 0.33, 0.0)))
			kit.lathe(Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(-0.1, 0.05, 0.5)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0.0), Vector2(0.34, 0.1), Vector2(0.2, 0.2), Vector2(0.0, 0.24)]), 8, K.me("navy"), true)
			var bits: Array[String] = ["white", "yellow", "coral", "sky", "white", "mint"]
			for i: int in bits.size():
				var a: float = float(i) * 1.1
				var at: Vector3 = Vector3(-0.5 - 0.08 * float(i), 0.04, sin(a) * 0.35)
				kit.box(Transform3D(Basis(Vector3.UP, a), at), Vector3(0.07, 0.035, 0.05), K.mt(bits[i]))
			_warn(kit, Vector3(0.0, 1.8, 0.0))
		"lamp":
			# The post is bent over at waist height and the lamp is out.
			var post: Color = K.me("navy")
			kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.28, 0.0), Vector2(0.22, 0.12), Vector2(0.12, 0.3), Vector2(0.09, 0.6), Vector2(0.075, 1.25), Vector2(0.0, 1.25)]), 7, post, true)
			K.torus(kit, Vector3(0.0, 0.62, 0.0), 0.1, 0.035, K.me("gold"), Vector3.UP, 8, 4)
			var kink: Vector3 = Vector3(0.0, 1.25, 0.0)
			var tip: Vector3 = Vector3(1.45, 0.32, 0.2)
			kit.sphere(kink, 0.085, post, 6, 4, true)
			kit.cylinder(kink, tip, 0.065, 0.06, 7, post, false, true)
			var dir: Vector3 = (tip - kink).normalized()
			kit.sphere(tip + dir * 0.28, 0.3, K.mt("#8C93A8"), 8, 6, true)
			kit.cylinder(tip + dir * 0.5, tip + dir * 0.68, 0.3, 0.08, 8, K.gl("coral"), true, true)
			_warn(kit, Vector3(0.0, 2.3, 0.0))
		"screen":
			# One post snapped, the panel hangs crooked and the screen is dark
			# with a crack across it.
			kit.cylinder(Vector3(-1.7, 0.0, 0.0), Vector3(-1.7, 2.3, 0.0), 0.08, 0.06, 6, K.me("navy"), true, true)
			kit.sphere(Vector3(-1.7, 2.35, 0.0), 0.1, K.me("gold"), 5, 3, true)
			kit.cylinder(Vector3(1.7, 0.0, 0.0), Vector3(1.7, 1.0, 0.0), 0.08, 0.07, 6, K.me("navy"), true, true)
			kit.cylinder(Vector3(1.9, 0.06, 0.3), Vector3(1.3, 0.06, 0.75), 0.06, 0.06, 6, K.me("navy"), true, true)
			var st3: int = kit.size()
			kit.block(Vector3(-1.95, 1.2, -0.1), Vector3(1.95, 2.3, 0.1), K.gl("navy"), 0.05, 1)
			kit.block(Vector3(-1.8, 1.3, 0.1), Vector3(1.8, 2.2, 0.13), K.mt("#1A2036"))
			var crack: Array[Vector2] = [Vector2(-0.9, 2.15), Vector2(-0.5, 1.8), Vector2(-0.1, 1.95), Vector2(0.3, 1.55), Vector2(0.7, 1.7)]
			for i: int in crack.size() - 1:
				var a: Vector2 = crack[i]
				var b: Vector2 = crack[i + 1]
				var mid: Vector2 = (a + b) * 0.5
				var ang: float = atan2(b.y - a.y, b.x - a.x)
				kit.box(Transform3D(Basis(Vector3.BACK, ang), Vector3(mid.x, mid.y, 0.14)), Vector3((b - a).length() * 0.5, 0.02, 0.01), K.mt("white"))
			var hinge: Vector3 = Vector3(-1.7, 2.3, 0.0)
			kit.transform_from(st3, Transform3D(Basis.IDENTITY, hinge) * Transform3D(Basis(Vector3.BACK, -0.28), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hinge))
			_warn(kit, Vector3(0.0, 3.3, 0.0))


## A yellow warning sign with a dark rim and a "!" on both faces, floating
## at "at". About 1.9 m wide, big for its item, so it still reads at the
## starting zoom, and in the glow finish, so it shows at night.
static func _warn(kit: MeshKit, at: Vector3) -> void:
	const S: float = 1.4
	var xf: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3(S, S, 1.0)), at)
	var rim: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.84), Vector2(-0.76, -0.48), Vector2(0.76, -0.48)])
	var face: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.7), Vector2(-0.63, -0.4), Vector2(0.63, -0.4)])
	kit.plate(xf, rim, 0.08, K.mt("navy"))
	kit.plate(xf, face, 0.12, K.gw("yellow"))
	for side: float in [1.0, -1.0]:
		var z0: float = 0.06 * side
		var z1: float = 0.085 * side
		kit.block(at + Vector3(-0.055 * S, -0.05 * S, minf(z0, z1)), at + Vector3(0.055 * S, 0.42 * S, maxf(z0, z1)), K.mt("navy"))
		kit.block(at + Vector3(-0.06 * S, -0.3 * S, minf(z0, z1)), at + Vector3(0.06 * S, -0.17 * S, maxf(z0, z1)), K.mt("navy"))


## A picnic table with a bench each side: four seats facing the table. With a
## parasol (paint slot 0 of its model) and a small lamp under it for the night.
static func _table(kit: MeshKit, result: ModelResult, parasol: bool) -> void:
	var wood: Color = K.mt("trunk")
	var wood2: Color = K.mt("trunk_dark")
	for zz: float in [-0.27, 0.0, 0.27]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.76, zz)), Vector3(0.95, 0.035, 0.12), wood, 0.0)
	for sz: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.46, sz * 0.72)), Vector3(0.95, 0.04, 0.17), wood, 0.0)
		for lx: float in [-0.7, 0.7]:
			kit.box(Transform3D(Basis(Vector3.RIGHT, sz * 0.32), Vector3(lx, 0.38, sz * 0.5)), Vector3(0.04, 0.4, 0.04), wood2, 0.0)
			kit.box(Transform3D(Basis.IDENTITY, Vector3(lx, 0.62, sz * 0.36)), Vector3(0.04, 0.03, 0.4), wood2, 0.0)
	# The small details: a checked runner and a ketchup bottle.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(-0.2, 0.797, 0.0)), Vector3(0.45, 0.006, 0.3), K.gl("sky"), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(-0.2, 0.801, 0.0)), Vector3(0.45, 0.006, 0.08), K.gl("white"), 0.0)
	kit.cylinder(Vector3(0.55, 0.8, 0.05), Vector3(0.55, 1.0, 0.05), 0.045, 0.045, 6, K.gl("red"), true, false)
	kit.cylinder(Vector3(0.55, 1.0, 0.05), Vector3(0.55, 1.07, 0.05), 0.045, 0.012, 6, K.gl("red"), true, false)
	for sz2: float in [-1.0, 1.0]:
		for sx: float in [-0.4, 0.4]:
			var yaw: float = PI if sz2 < 0.0 else 0.0
			ContentUtil.add_seat(result, -1, Transform3D(Basis(Vector3.UP, yaw), Vector3(sx, 0.48, sz2 * 0.72)))
	if not parasol:
		return
	kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.76, 0.0), 0.05, 0.05, 6, K.me("navy"), true, false)
	kit.cylinder(Vector3(0.0, 0.76, 0.0), Vector3(0.0, 2.45, 0.0), 0.035, 0.03, 6, K.me("navy"), true, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.4, 2.0), Vector2(1.2, 2.12), Vector2(0.25, 2.56), Vector2(0.0, 2.62)]), 8, K.gl("coral"), true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.2, 2.05), Vector2(1.3, 1.9), Vector2(1.42, 1.9), Vector2(1.4, 2.0)]), 8, K.gl("white"), true)
	kit.sphere(Vector3(0.0, 2.68, 0.0), 0.07, K.me("gold"), 5, 3, true)
	kit.sphere(Vector3(0.0, 2.3, 0.0), 0.1, K.gw("warm_white"), 5, 3, true)
	result.lights = [Vector3(0.0, 2.25, 0.0)]


## A drinking fountain: a stone post with a basin, and a green frog on top that
## spouts a visible arc of water into the basin.
static func _drink_fountain(kit: MeshKit) -> void:
	var stone: Color = K.mt("stone_warm")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.62, 0.0), Vector2(0.6, 0.1), Vector2(0.3, 0.12), Vector2(0.26, 0.8), Vector2(0.0, 0.8)]), 8, stone, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.02), Vector2(0.62, 0.16), Vector2(0.66, 0.2), Vector2(0.56, 0.2), Vector2(0.0, 0.08)]), 8, K.mt("stone"), true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.0)), PackedVector2Array([Vector2(0.0, 0.09), Vector2(0.55, 0.19), Vector2(0.0, 0.17)]), 8, K.gs("sky"), false)
	# The frog, sitting at the back of the basin, facing front (+z).
	var g: Color = K.gl("leaf")
	var gc: Vector3 = Vector3(0.0, 1.2, -0.28)
	kit.sphere(gc, 0.3, g, 8, 5, true, Vector3(1.0, 0.9, 1.0))
	kit.sphere(gc + Vector3(0.0, 0.2, 0.2), 0.22, g, 8, 5, true)
	for ex: float in [-0.14, 0.14]:
		kit.sphere(gc + Vector3(ex, 0.42, 0.2), 0.1, K.gl("white"), 6, 4, true)
		kit.sphere(gc + Vector3(ex, 0.43, 0.29), 0.045, K.gl("navy"), 4, 3, true)
	for fx: float in [-0.26, 0.26]:
		kit.sphere(gc + Vector3(fx, -0.2, 0.22), 0.11, g, 5, 3, true, Vector3(1.0, 0.5, 1.4))
	kit.sphere(gc + Vector3(0.0, 0.14, 0.4), 0.06, K.gl("pink"), 5, 3, true)
	# The arc of water from the mouth to the basin.
	for k: int in 9:
		var u: float = float(k) / 8.0
		var pt: Vector3 = Vector3(0.0, 1.32 + 0.3 * sin(PI * u) - 0.5 * u, 0.5 + 0.48 * u)
		kit.sphere(pt, 0.07 + 0.02 * sin(PI * u), K.gw("sky"), 5, 3, true)
	kit.sphere(Vector3(0.0, 0.98, 0.98), 0.12, K.gw("white"), 5, 3, true, Vector3(1.6, 0.4, 1.6))
