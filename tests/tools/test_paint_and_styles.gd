# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Painting scenery by dragging (BRIEF, UX 5.3) and picking path and queue
## looks (UX 5.2), through the calls the UI uses on ToolHost.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Ev: GDScript = preload("res://tests/tools/fakes/events.gd")

static var _defs: DefLibrary
var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()
	park = Park.new(_defs, 7)
	park.world.setup(32, 32, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 32, 32), true)
	park.finance.cash = 50_000_000
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


func _row(y: int, from: int, to: int) -> Array:
	var out: Array = []
	for x: int in range(from, to + 1):
		out.append(Vector2i(x, y))
	return out


func _count(def_id: String) -> int:
	var n: int = 0
	for id: int in park.world.scenery_ids:
		if str(park.world.scenery_item(id).get("def", "")) == def_id:
			n += 1
	return n


func test_rows_and_fields_can_be_painted_showpieces_cannot() -> void:
	for id: String in ["tree_oak", "bush_round", "flower_bed"]:
		host.start_place("scenery", id)
		assert_true(host.can_paint(), "%s can be painted" % id)
	# Walls and fences stand on tile edges and every drag draws a row: no switch.
	for id: String in ["fence_picket", "wall_brick"]:
		host.start_place("scenery", id)
		assert_false(host.can_paint(), "%s has no Paint switch" % id)
		assert_true(host.painting(), "%s is always drawn in rows" % id)
	for id: String in ["lamp", "bench", "litter_bin"]:
		host.start_place("item", id)
		assert_true(host.can_paint(), "%s can be painted" % id)
	for id: String in ["statue_plain", "fountain_small", "roof_flat", "clock_tower"]:
		host.start_place("scenery", id)
		assert_false(host.can_paint(), "%s is placed one by one" % id)
	host.start_place("stall", "burger_stall")
	assert_false(host.can_paint(), "a stall is placed one by one")


func test_a_drag_paints_a_tree_on_every_tile_with_its_price_and_one_undo() -> void:
	host.start_place("scenery", "tree_oak")
	host.set_painting(true)
	assert_true(host.painting())
	var tiles: Array = _row(10, 4, 9)
	rig.drag(tiles, false)
	var text: String = str(host.info().get("text", ""))
	assert_true(text.begins_with("Oak, 6 items, $"), "the price so far while dragging: %s" % text)
	assert_eq(_count("tree_oak"), 0, "nothing is built before the finger lifts")
	host.handle_input(Ev.touch(0, rig.at(tiles[tiles.size() - 1]), false))
	assert_eq(_count("tree_oak"), 6)
	host.undo()
	assert_eq(_count("tree_oak"), 0, "one undo takes the whole stroke")


func test_fences_run_along_the_stroke() -> void:
	host.start_place("scenery", "fence_picket")
	host.set_painting(true)
	rig.drag(_row(12, 4, 8))
	assert_eq(_count("fence_picket"), 5)
	for id: int in park.world.scenery_ids:
		var item: Dictionary = park.world.scenery_item(id)
		assert_true(int(item.get("edge", item.get("rot", 0))) % 2 == 0, "an east west stroke takes north or south edges: %s" % str(item))


func test_benches_go_on_one_side_of_a_path() -> void:
	var line: Array = []
	for x: int in range(4, 10):
		line.append([x, 15, 4, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok)
	host.start_place("item", "bench")
	host.set_painting(true)
	rig.drag(_row(15, 4, 9))
	var sides: Dictionary[int, int] = {}
	var placed: int = 0
	for x: int in range(4, 10):
		var n: PathNode = park.world.paths.nodes_at(Vector2i(x, 15))[0]
		for e: int in 4:
			if n.items[e] == "bench":
				placed += 1
				sides[e] = sides.get(e, 0) + 1
	assert_eq(placed, 6, "a bench on every path tile")
	assert_eq(sides.size(), 1, "all on one side: %s" % str(sides))


func test_a_second_finger_drops_the_stroke_and_paints_nothing() -> void:
	host.start_place("scenery", "tree_oak")
	host.set_painting(true)
	rig.drag(_row(10, 4, 8), false)
	host.handle_input(Ev.touch(1, rig.at(Vector2i(12, 12)), true))
	host.handle_input(Ev.touch(1, rig.at(Vector2i(12, 12)), false))
	host.handle_input(Ev.touch(0, rig.at(Vector2i(8, 10)), false))
	assert_eq(_count("tree_oak"), 0)


func test_the_paint_switch_is_kept_for_the_session_and_only_where_it_fits() -> void:
	host.start_place("scenery", "tree_oak")
	host.set_painting(true)
	host.start_place("scenery", "statue_plain")
	assert_false(host.painting(), "a showpiece is placed one by one")
	host.start_place("scenery", "hedge")
	assert_true(host.painting(), "the switch is still on for the next row item")
	host.set_painting(false)
	host.start_place("scenery", "tree_pine")
	assert_false(host.painting())


func test_path_and_queue_looks_are_offered_picked_and_kept() -> void:
	var looks: Array[Dictionary] = host.path_styles()
	assert_eq(looks.size(), 12)
	var ids: PackedStringArray = PackedStringArray()
	for look: Dictionary in looks:
		ids.append(str(look["id"]))
		assert_false(str(look["name"]).is_empty())
		assert_true(int(look["price"]) > 0, "a price in a park with money")
	assert_true(ids.has("brick") and ids.has("candy"))
	assert_eq(host.queue_styles().size(), 12)
	host.start_path(false, "")
	host.set_path_style("brick")
	assert_eq(host.path.style, "brick")
	rig.drag(_row(20, 4, 6))
	assert_eq(park.world.paths.nodes_at(Vector2i(5, 20))[0].style, "brick")
	host.close_tool()
	host.start_path(true, "")
	assert_eq(host.path.style, "paved", "queues keep their own look")
	host.set_queue_style("candy")
	host.start_path(false, "")
	assert_eq(host.path_style(), "brick", "the path look is kept for the session")
	host.start_path(true, "")
	assert_eq(host.queue_style(), "candy")
	host.set_path_style("no_such_look")
	assert_eq(host.path_style(), "brick", "an unknown look is ignored")
	park.finance.enabled = false
	assert_eq(int(host.path_styles()[0]["price"]), -1, "no price in a park without money")
