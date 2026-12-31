# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Trees (src/models/scenery/plants.gd): three shapes per kind inside the tree
## budget, maples green in leaf, and blossom trees pink only while in flower.

const TREE_BUDGET: int = 700
const KINDS: Array[String] = ["tree_oak", "tree_maple", "tree_birch", "tree_blossom", "tree_pine"]


func _pink_share(r: ModelResult) -> float:
	var cols: PackedColorArray = r.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var pink: int = 0
	for c: Color in cols:
		if c.r > c.g + 0.1 and c.b > c.g * 0.8:
			pink += 1
	return float(pink) / float(maxi(cols.size(), 1))


func test_every_tree_has_three_shapes_inside_the_budget() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in KINDS:
		var sizes: Array[int] = []
		var tops: Array[float] = []
		for v: int in 3:
			var r: ModelResult = SceneryModels.build(id, {"piece": "tree", "v": v}, style)
			assert_not_null(r, "%s shape %d builds" % [id, v])
			if r == null:
				continue
			assert_true(r.triangles > 100 and r.triangles <= TREE_BUDGET, "%s shape %d: %d triangles" % [id, v, r.triangles])
			sizes.append(r.triangles)
			var top: float = 0.0
			for p: Vector3 in r.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				top = maxf(top, p.y)
			tops.append(snappedf(top, 0.01))
			assert_true(top > 3.5 and top < 7.5, "%s shape %d stands %.1f m tall" % [id, v, top])
		var a: ModelResult = SceneryModels.build(id, {"piece": "tree", "v": 0}, style)
		var b: ModelResult = SceneryModels.build(id, {"piece": "tree", "v": 1}, style)
		var va: PackedVector3Array = a.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var vb: PackedVector3Array = b.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		assert_true(va != vb, id + ": the shapes differ")


func test_maples_are_green_in_leaf() -> void:
	var r: ModelResult = SceneryModels.build("tree_maple", {"piece": "tree"}, ModelStyle.new())
	var cols: PackedColorArray = r.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var green: int = 0
	var red: int = 0
	for c: Color in cols:
		if c.g > c.r and c.g > c.b:
			green += 1
		elif c.r > c.g * 1.3:
			red += 1
	# The trunk is brown; the crown is green, autumn colors it on the GPU.
	assert_true(green > red * 3, "a maple in leaf is mostly green (%d green, %d red)" % [green, red])


func test_blossom_is_pink_only_in_flower() -> void:
	var style: ModelStyle = ModelStyle.new()
	var flower: ModelResult = SceneryModels.build("tree_blossom", {"piece": "tree"}, style)
	var leaf: ModelResult = SceneryModels.build("tree_blossom", {"piece": "tree", "bloom": false}, style)
	assert_true(_pink_share(flower) > 0.4, "in flower the crown is pink")
	assert_true(_pink_share(leaf) < 0.02, "after the spring it is plain leaf")
	assert_true(leaf.triangles <= TREE_BUDGET)



func test_copper_and_gold_maples_are_warm_and_not_pink() -> void:
	var style: ModelStyle = ModelStyle.new()
	for tone: String in ["copper", "gold", "amber"]:
		var r: ModelResult = SceneryModels.build("tree_maple", {"piece": "tree", "tone": tone}, style)
		var cols: PackedColorArray = r.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var warm: int = 0
		for c: Color in cols:
			# Copper: red over green and blue, no green the season grade
			# would take. Gold: a lime gold, red and green both well over blue.
			if (tone != "gold" and c.r > c.g and c.r > c.b) or (tone == "gold" and c.r > c.b * 2.0 and c.g > c.b * 2.0 and c.r > c.g * 0.7):
				warm += 1
		assert_true(float(warm) > cols.size() / 2.0, "%s: mostly warm (%d of %d)" % [tone, warm, cols.size()])
		assert_true(_pink_share(r) < 0.05, tone + ": not pink")
		assert_true(r.triangles <= TREE_BUDGET)


func test_a_copper_maple_in_spring_is_blossom() -> void:
	var style: ModelStyle = ModelStyle.new()
	var r: ModelResult = SceneryModels.build("tree_maple", {"piece": "tree", "tone": "blossom"}, style)
	assert_true(_pink_share(r) > 0.4, "rose and white blossom")
	assert_true(r.triangles <= TREE_BUDGET)


func test_a_bush_flowers_in_its_own_color() -> void:
	var style: ModelStyle = ModelStyle.new()
	var plain: ModelResult = SceneryModels.build("bush_round", {"piece": "plant"}, style)
	var looks: Array[PackedColorArray] = []
	for fc: int in 4:
		var r: ModelResult = SceneryModels.build("bush_round", {"piece": "plant", "blossom": true, "fc": fc}, style)
		assert_true(r.triangles > plain.triangles, "flower heads added")
		looks.append(r.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR])
	assert_true(looks[0] != looks[2], "colors differ by fc")
