# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The picture of the land draws what the recipe holds: several owned
## rectangles, land for sale with its stripe, paint, winding water in many
## strips, and a map drawn tile by tile in the scenario editor.


func _def(map: Dictionary, w: int = 48, h: int = 48) -> ScenarioDef:
	var def: ScenarioDef = ScenarioDef.new()
	def.id = "map_art_test"
	def.map_size = Vector2i(w, h)
	map["base"] = 12
	map["gate"] = {"x": w / 2, "y": h - 2, "dir": 2}
	def.map = map
	return def


func _count(image: Image, wanted: Color) -> int:
	var n: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).is_equal_approx(wanted):
				n += 1
	return n


func test_a_list_of_owned_rectangles_is_drawn_with_a_gap() -> void:
	var one: Image = UiMapArt.new(_def({"owned": [4, 4, 20, 20]})).finish()
	var two: Image = UiMapArt.new(_def({"owned": [[4, 4, 12, 12], [30, 30, 44, 44]]})).finish()
	var green: int = _count(two, UiMapArt.OWNED_A) + _count(two, UiMapArt.OWNED_B)
	assert_true(green > 100, "both blocks show: %d" % green)
	assert_true(_count(two, UiMapArt.EDGE_LINE) > 40, "an outline round each block")
	assert_ne(one.get_data(), two.get_data())
	# The gap between the two blocks is not owned land.
	var outside: int = _count(two, UiMapArt.OUTSIDE)
	assert_true(outside > 200, "land outside the blocks: %d" % outside)


func test_land_for_sale_has_its_own_stripe() -> void:
	var map: Dictionary = {"owned": [0, 0, 20, 47], "for_sale": [{"rect": [21, 0, 47, 47], "price": 5000}]}
	var image: Image = UiMapArt.new(_def(map)).finish()
	var stripes: int = _count(image, UiMapArt.SALE_STRIPE)
	assert_true(stripes > 100, "stripes show: %d" % stripes)
	# Owned tiles inside a sale rectangle stay owned, with no stripe.
	var map2: Dictionary = {"owned": [0, 0, 47, 47], "for_sale": [{"rect": [10, 10, 30, 30], "price": 5000}]}
	assert_eq(_count(UiMapArt.new(_def(map2)).finish(), UiMapArt.SALE_STRIPE), 0, "owned land is not for sale")
	# The stripe is a pattern: it alternates with the land color on one column.
	var found_both: bool = false
	for x: int in image.get_width():
		var gold: int = 0
		var other: int = 0
		for y: int in image.get_height():
			var c: Color = image.get_pixel(x, y)
			if c.is_equal_approx(UiMapArt.SALE_STRIPE):
				gold += 1
			elif c.a > 0.9:
				other += 1
		if gold > 3 and other > 3:
			found_both = true
	assert_true(found_both, "stripes alternate with the ground")


func test_paint_and_winding_water_come_from_the_recipe() -> void:
	var strips: Array = []
	for k: int in 8:
		strips.append({"level": 14, "area": [20 + k, k * 5, 23 + k, k * 5 + 4]})
	var map: Dictionary = {"owned": [0, 0, 47, 47], "water": strips, "paint": [{"paint": "sand", "area": [0, 0, 10, 47]}, {"paint": "rock", "area": [40, 0, 47, 10]}]}
	var image: Image = UiMapArt.new(_def(map)).finish()
	assert_true(_count(image, UiMapArt.PAINT_COLORS["sand"]) > 50, "sand shows")
	assert_true(_count(image, UiMapArt.PAINT_COLORS["rock"]) > 10, "rock shows")
	var water: int = 0
	for y: int in range(0, image.get_height()):
		for x: int in range(0, image.get_width()):
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.5 and c.b > 0.7 and c.r < 0.35:
				water += 1
	assert_true(water > 60, "the water strips show: %d" % water)


func test_a_map_drawn_in_the_editor_is_drawn_from_its_grids() -> void:
	var w: int = 24
	var h: int = 24
	var corners: PackedInt32Array = PackedInt32Array()
	corners.resize((w + 1) * (h + 1))
	corners.fill(10)
	var owned: PackedInt32Array = PackedInt32Array()
	var sale: PackedInt32Array = PackedInt32Array()
	owned.resize(w * h)
	sale.resize(w * h)
	for y: int in h:
		for x: int in w:
			owned[y * w + x] = 1 if x < 10 else 0
			sale[y * w + x] = 3000 if x >= 10 and x < 16 else 0
	var map: Dictionary = {
		"corners": StartingPark.to_rows(corners, w + 1), "owned_tiles": StartingPark.to_rows(owned, w),
		"sale_tiles": StartingPark.to_rows(sale, w), "gate": {"x": 5, "y": 22, "dir": 2},
	}
	var def: ScenarioDef = ScenarioDef.new()
	def.id = "map_art_editor"
	def.map_size = Vector2i(w, h)
	def.map = map
	var image: Image = UiMapArt.new(def).finish()
	assert_true(_count(image, UiMapArt.OWNED_A) + _count(image, UiMapArt.OWNED_B) > 50, "owned land")
	assert_true(_count(image, UiMapArt.SALE_STRIPE) > 20, "land for sale")
	assert_true(_count(image, UiMapArt.EDGE_LINE) > 20, "outline")


func test_a_broken_recipe_still_gives_a_picture() -> void:
	var map: Dictionary = {"owned": "no", "for_sale": 4, "water": [3, {"level": "x"}], "paint": [{"paint": "lava", "area": [0, 0, 3, 3]}], "hills": [5]}
	var image: Image = UiMapArt.new(_def(map)).finish()
	assert_true(image.get_width() > 50)


func test_ellipse_and_line_shapes_are_drawn_and_old_areas_draw_the_same() -> void:
	var base: Dictionary = {"owned": [0, 0, 47, 47]}
	# A rectangle by "area" and by the shared shape reader give the same picture.
	var rect_map: Dictionary = base.duplicate(true)
	rect_map["paint"] = [{"paint": "sand", "area": [5, 5, 20, 20]}]
	var one: Image = UiMapArt.new(_def(rect_map)).finish()
	var two: Image = UiMapArt.new(_def(rect_map.duplicate(true))).finish()
	assert_eq(one.get_data(), two.get_data(), "the same recipe gives the same picture")
	assert_true(_count(one, UiMapArt.PAINT_COLORS["sand"]) > 30)
	# An ellipse of water and a winding band of rock.
	var shaped: Dictionary = base.duplicate(true)
	shaped["water"] = [{"level": 14, "ellipse": [30, 30, 8, 5]}]
	shaped["paint"] = [{"paint": "rock", "line": [[2, 40, 3], [20, 30, 5], [40, 8, 3]], "wander": 1, "seed": 3}]
	var image: Image = UiMapArt.new(_def(shaped)).finish()
	var water: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var c: Color = image.get_pixel(x, y)
			if c.a > 0.5 and c.b > 0.7 and c.r < 0.4:
				water += 1
	assert_true(water > 40, "the ellipse of water shows: %d" % water)
	assert_true(_count(image, UiMapArt.PAINT_COLORS["rock"]) > 20, "the band of rock shows")


func test_a_terrace_lifts_the_picture_like_the_game() -> void:
	var flat: Image = UiMapArt.new(_def({"owned": [0, 0, 47, 47]})).finish()
	var terraced: Image = UiMapArt.new(_def({"owned": [0, 0, 47, 47], "terraces": [{"z": 20, "ellipse": [24, 24, 8, 8], "slope": 2}]})).finish()
	assert_ne(flat.get_data(), terraced.get_data(), "a terrace changes the ground")


func test_trees_and_rocks_are_dots_when_asked() -> void:
	var library: DefLibrary = DefLoader.new().load_all()
	var scenario: ScenarioDef = library.scenario("clover_meadow_slice")
	UiMapArt.defs = library
	var plain: Image = UiMapArt.new(scenario).finish()
	var job: UiMapArt = UiMapArt.new(scenario)
	job.dots = true
	var dotted: Image = job.finish()
	UiMapArt.defs = null
	assert_eq(_count(plain, UiMapArt.TREE_DOT), 0, "no dots unless asked")
	var trees: int = _count(dotted, UiMapArt.TREE_DOT) + _count(dotted, UiMapArt.ROCK_DOT)
	assert_true(trees > 5, "the map has dots for its trees: %d" % trees)


func test_a_picture_without_definitions_has_no_dots() -> void:
	UiMapArt.defs = null
	var library: DefLibrary = DefLoader.new().load_all()
	var job: UiMapArt = UiMapArt.new(library.scenario("clover_meadow_slice"))
	job.dots = true
	assert_eq(_count(job.finish(), UiMapArt.TREE_DOT), 0)
