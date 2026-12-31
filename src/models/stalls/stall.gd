# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## A food, drink or shop stall, or a small facility, on one tile (4 by 4 m).
## Front faces +Z. Each id has its own giant "big idea" on the roof (a burger,
## a donut, a balloon) over a shared kiosk with a counter, awning and bulbs.
## The builders live in the stall_*.gd files next to this one.

const FOOD_A: GDScript = preload("res://src/models/stalls/stall_food_a.gd")
const FOOD_B: GDScript = preload("res://src/models/stalls/stall_food_b.gd")
const DRINKS: GDScript = preload("res://src/models/stalls/stall_drinks.gd")
const SHOPS: GDScript = preload("res://src/models/stalls/stall_shops.gd")
const FAC: GDScript = preload("res://src/models/stalls/stall_facilities.gd")
const SPECIAL: GDScript = preload("res://src/models/stalls/special_board.gd")


## params carries "id", the model id. Returns null for an id with no builder.
const HERO_SCALE: float = 1.3
const STALL_BUDGET: int = 5000


static func build(params: Dictionary, style: ModelStyle) -> ModelResult:
	var id: String = str(params.get("id", ""))
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var look: Dictionary = StallLooks.look(id)
	if not look.is_empty():
		kit.set_meta("look", look)
	# An optional whole number that makes copies of one model differ a little.
	kit.set_meta("variant", int(params.get("variant", 0)))
	match id:
		"burger_stall":
			FOOD_A.burger(kit, result)
		"pizza_stall":
			FOOD_A.pizza(kit, result)
		"hotdog_stall":
			FOOD_A.hotdog(kit, result)
		"fries_stall":
			FOOD_A.fries(kit, result)
		"chicken_stall":
			FOOD_A.chicken(kit, result)
		"noodle_stall":
			FOOD_A.noodle(kit, result)
		"taco_stall":
			FOOD_A.taco(kit, result)
		"popcorn_stall":
			FOOD_B.popcorn(kit, result)
		"cotton_candy_stall":
			FOOD_B.cotton(kit, result)
		"ice_cream_stall":
			FOOD_B.ice_cream(kit, result)
		"donut_stall":
			FOOD_B.donut(kit, result)
		"pretzel_stall":
			FOOD_B.pretzel(kit, result)
		"candy_apple_stall":
			FOOD_B.candy_apple(kit, result)
		"soft_drink_stall":
			DRINKS.soft_drink(kit, result)
		"lemonade_stall":
			DRINKS.lemonade(kit, result)
		"coffee_stall":
			DRINKS.coffee(kit, result)
		"hot_chocolate_stall":
			DRINKS.hot_chocolate(kit, result)
		"balloon_shop":
			SHOPS.balloon(kit, result)
		"hat_shop":
			SHOPS.hat(kit, result)
		"tshirt_shop":
			SHOPS.tshirt(kit, result)
		"plush_shop":
			SHOPS.plush(kit, result)
		"sunglasses_shop":
			SHOPS.sunglasses(kit, result)
		"info_kiosk":
			FAC.info(kit, result)
		"photo_booth":
			FAC.photo(kit, result)
		"restroom":
			FAC.restroom(kit, result)
		"first_aid":
			FAC.first_aid(kit, result)
		"cash_machine":
			FAC.cash(kit, result)
		_:
			var _top: float = StallBooth.build(kit, {})
	result.lights = [Vector3(0.0, 2.0, 2.0)]
	# The hero as drawn, before the roof changes it, for the chalkboard of
	# today's special (special_board.gd; registry.gd adds the board). Only
	# when the board is asked for: a stall that is not the special pays
	# nothing.
	if params.has("special_board") and not bool(params.get("low", false)) and SPECIAL.IDS.has(id):
		result.set_meta("special_hero", SPECIAL.hero(kit))
	if not look.is_empty() and kit.has_meta("booth_verts") and not bool(params.get("low", false)):
		_hero_life(kit, result, look)
	# The low model: the booth and its roof without the hero on top, for a
	# stall with a path or track built over it. The hero is built after the
	# booth, so it is the end of the arrays. Facilities without a hero (no
	# mark) stay whole. The parts that move (signs, steam) go as well.
	if bool(params.get("low", false)) and kit.has_meta("booth_verts"):
		var keep: int = int(kit.get_meta("booth_verts"))
		kit.verts.resize(keep)
		kit.norms.resize(keep)
		kit.cols.resize(keep)
		result.parts.clear()
	return ContentUtil.finish(result, kit)


## The hero on the roof, a third bigger than the builders drew it, and one
## small movement: the hero turns slowly, or puffs of steam rise from it.
static func _hero_life(kit: MeshKit, result: ModelResult, look: Dictionary) -> void:
	var keep: int = int(kit.get_meta("booth_verts"))
	var top: float = float(kit.get_meta("booth_top"))
	var about: Vector3 = Vector3(0.0, top, -0.5)
	var k: float = HERO_SCALE
	# A wide hero grows less, so the stall stays inside its tile.
	var reach: float = 0.1
	for i: int in range(keep, kit.verts.size()):
		var v0: Vector3 = kit.verts[i]
		if v0.y >= top - 0.02:
			reach = maxf(reach, maxf(absf(v0.x - about.x), absf(v0.z - about.z)))
	k = clampf(2.0 / reach, 1.0, k)
	# Only what stands on the roof grows. The props and the counter goods
	# below it stay as they are.
	var from: int = keep
	for i: int in range(from, kit.verts.size()):
		var v: Vector3 = kit.verts[i]
		if v.y >= top - 0.02:
			kit.verts[i] = about + (v - about) * k
	for part: Dictionary in result.parts:
		var pv: Transform3D = part["pivot"]
		if pv.origin.y < top - 0.2:
			continue
		part["pivot"] = Transform3D(Basis.from_scale(Vector3(k, k, k)) * pv.basis, about + (pv.origin - about) * k)
	# A stall whose body is the thing itself has no hero: drop the triangles
	# above the roof and the parts that go with them.
	if bool(look.get("no_hero", false)):
		var nv: PackedVector3Array = kit.verts.slice(0, keep)
		var nn: PackedVector3Array = kit.norms.slice(0, keep)
		var nc: PackedColorArray = kit.cols.slice(0, keep)
		for i: int in range(keep, kit.verts.size(), 3):
			if maxf(kit.verts[i].y, maxf(kit.verts[i + 1].y, kit.verts[i + 2].y)) < top - 0.02:
				for j: int in 3:
					nv.append(kit.verts[i + j])
					nn.append(kit.norms[i + j])
					nc.append(kit.cols[i + j])
		kit.verts = nv
		kit.norms = nn
		kit.cols = nc
		var kept: Array[Dictionary] = []
		for part: Dictionary in result.parts:
			var pp: Transform3D = part["pivot"]
			if pp.origin.y < top - 0.2:
				kept.append(part)
			else:
				var gone: ArrayMesh = part["mesh"]
				if gone.get_surface_count() > 0:
					result.triangles -= int(MeshKit.verts_of(gone).size() / 3.0)
		result.parts = kept
	else:
		_back_pictures(kit, result, look, top, about, keep)
	if bool(look.get("spin", false)):
		# The hero becomes a part that turns about its own middle.
		var hero: MeshKit = MeshKit.new()
		hero.verts = kit.verts.slice(keep)
		hero.norms = kit.norms.slice(keep)
		hero.cols = kit.cols.slice(keep)
		kit.verts.resize(keep)
		kit.norms.resize(keep)
		kit.cols.resize(keep)
		hero.transform_from(0, Transform3D(Basis.IDENTITY, -about))
		ContentUtil.add_part(result, hero, Transform3D(Basis.IDENTITY, about), -1, "spin", Vector3.UP, 0.45, 0.0, 0.0)
	if bool(look.get("steam", false)):
		for i: int in 3:
			var puff: MeshKit = MeshKit.new()
			puff.sphere(Vector3.ZERO, 0.2 + 0.07 * float(i), StallKit.c(StallKit.P_WHITE), 6, 4, true)
			ContentUtil.add_part(result, puff, Transform3D(Basis.IDENTITY, about + Vector3(0.5 - 0.5 * float(i % 2), (0.3 if bool(look.get("no_hero", false)) else 2.6) + 0.5 * float(i), 0.0)), -1, "bob", Vector3.UP, 0.6 + 0.12 * float(i), 0.3, 0.33 * float(i))


## The closed sides of an open or tall stall show a small copy of the hero,
## flattened like a painted sign: on the back wall, and on both side walls of
## a tall booth. The serving side is not touched. The pictures are above the
## "booth_verts" mark, so the low model leaves them out.
static func _back_pictures(kit: MeshKit, result: ModelResult, look: Dictionary, top: float, about: Vector3, keep: int) -> void:
	var kind: String = str(look.get("body_kind", "house"))
	if kind != "open" and kind != "tower":
		return
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	for i: int in range(keep, kit.verts.size()):
		var v: Vector3 = kit.verts[i]
		if v.y >= top - 0.02:
			lo = lo.min(v)
			hi = hi.max(v)
	if lo.x > hi.x:
		return
	var width: float = maxf(hi.x - lo.x, hi.z - lo.z)
	var height: float = maxf(hi.y - top, 0.1)
	var faces: Array[Dictionary] = []
	if kind == "open":
		faces.append({"side": 0, "wall": -1.84, "y": 1.28, "max_h": 1.35, "max_w": 3.0})
	else:
		faces.append({"side": 0, "wall": -1.81, "y": 1.75, "max_h": 1.9, "max_w": 2.0})
		faces.append({"side": 1, "wall": 1.41, "y": 1.75, "max_h": 1.9, "max_w": 1.8})
		faces.append({"side": 2, "wall": -1.41, "y": 1.75, "max_h": 1.9, "max_w": 1.8})
	var hero_n: int = kit.verts.size()
	# Each picture costs as many triangles as the hero. Stay inside the budget.
	var hero_tris: int = int((hero_n - keep) / 3.0)
	var room: int = STALL_BUDGET - 150 - result.triangles - int(hero_n / 3.0)
	while not faces.is_empty() and hero_tris * faces.size() > room:
		faces.pop_back()
	if faces.is_empty():
		return
	var cx: float = (lo.x + hi.x) * 0.5
	var zc: float = about.z
	for face: Dictionary in faces:
		var s: float = minf(0.75, minf(float(face["max_h"]) / height, float(face["max_w"]) / width))
		var y_low: float = float(face["y"]) - height * s * 0.5
		var wall: float = float(face["wall"])
		var side: int = int(face["side"])
		for i: int in range(keep, hero_n):
			var tri0: int = i - (i - keep) % 3
			if minf(kit.verts[tri0].y, minf(kit.verts[tri0 + 1].y, kit.verts[tri0 + 2].y)) < top - 0.02:
				continue
			var v: Vector3 = kit.verts[i]
			var n: Vector3 = kit.norms[i]
			var dx: float = v.x - cx
			var dy: float = v.y - top
			var dz: float = v.z - zc
			var p: Vector3
			var nn: Vector3
			match side:
				0:
					p = Vector3(-dx * s, y_low + dy * s, wall - dz * s * 0.3)
					nn = Vector3(-n.x, n.y, -n.z * 3.3)
				1:
					p = Vector3(wall + dz * s * 0.3, y_low + dy * s, zc - dx * s)
					nn = Vector3(n.z * 3.3, n.y, -n.x)
				_:
					p = Vector3(wall - dz * s * 0.3, y_low + dy * s, zc + dx * s)
					nn = Vector3(-n.z * 3.3, n.y, n.x)
			kit.verts.append(p)
			kit.norms.append(nn.normalized())
			kit.cols.append(kit.cols[i])
