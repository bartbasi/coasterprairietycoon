# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Tables and drinking fountains, the sim part outside the guests (FEATURES
## F23, F25): the per tile list of working tables within 3 tiles, the list of
## working fountains, and the fountain's running cost on the stalls line.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## The fixture park with a table, a parasol table and a fountain added to its
## definitions, as data/scenery will hold them.
func _park() -> Park:
	var park: Park = Fixture.make_park()
	_add_def(park, "t_table", "table", 12000, 0, false)
	_add_def(park, "t_parasol", "table", 18000, 0, true)
	_add_def(park, "t_fountain", "fountain", 25000, 500, false)
	return park


func _add_def(park: Park, id: String, role: String, cost: int, run: int, parasol: bool) -> void:
	var def: SceneryDef = SceneryDef.new()
	def.id = id
	def.name = id
	def.kind = "path_item"
	def.role = role
	def.build_cost = cost
	def.run_cost = run
	def.parasol = parasol
	def.value = 1
	park.defs.scenery[id] = def


func _place(park: Park, tile: Vector2i, edge: int, def_id: String) -> int:
	var node: int = Fixture.node_at(park, tile)
	var r: CommandResult = park.execute(WorldArea.item_place(node, edge, def_id))
	assert_true(r.ok, "%s at %s: %s" % [def_id, tile, r.error])
	park.services.refresh(park)
	return node


func test_a_table_is_listed_on_tiles_within_three() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(12, 14), 0, "t_table")
	var key: int = node * 4
	for x: int in range(9, 16):
		var near: PackedInt32Array = park.services.tables_near(park, Fixture.node_at(park, Vector2i(x, 14)))
		assert_eq(near, PackedInt32Array([key]), "listed at x %d" % x)
	assert_eq(park.services.tables_near(park, Fixture.node_at(park, Vector2i(8, 14))).size(), 0, "four tiles away")
	assert_eq(park.services.tables_near(park, Fixture.node_at(park, Vector2i(12, 18))).size(), 0, "four tiles down")
	assert_eq(park.services.tables_near(park, Fixture.node_at(park, Vector2i(12, 17))), PackedInt32Array([key]), "three down")


func test_tables_are_listed_in_ascending_order() -> void:
	var park: Park = _park()
	var b: int = _place(park, Vector2i(13, 14), 2, "t_parasol")
	var a: int = _place(park, Vector2i(11, 14), 1, "t_table")
	var want: PackedInt32Array = PackedInt32Array([a * 4 + 1, b * 4 + 2])
	want.sort()
	assert_eq(park.services.tables_near(park, Fixture.node_at(park, Vector2i(12, 14))), want)


func test_a_broken_or_removed_table_is_not_listed() -> void:
	var park: Park = _park()
	var node: int = _place(park, Vector2i(12, 14), 0, "t_table")
	assert_true(park.world.break_item(node, 0))
	park.services.refresh(park)
	assert_eq(park.services.tables_near(park, node).size(), 0, "broken")
	assert_true(park.world.repair_item(node, 0, false))
	park.services.refresh(park)
	assert_eq(park.services.tables_near(park, node).size(), 1, "repaired")
	assert_true(park.execute(WorldArea.item_remove(node, 0)).ok)
	park.services.refresh(park)
	assert_eq(park.services.tables_near(park, node).size(), 0, "removed")


func test_a_bench_or_fountain_is_not_a_table() -> void:
	var park: Park = _park()
	_place(park, Vector2i(12, 14), 0, "bench")
	_place(park, Vector2i(13, 14), 0, "t_fountain")
	assert_eq(park.services.tables_near(park, Fixture.node_at(park, Vector2i(12, 14))).size(), 0)


func test_working_fountains_are_listed() -> void:
	var park: Park = _park()
	assert_false(park.services.has_fountains())
	var b: int = _place(park, Vector2i(16, 14), 3, "t_fountain")
	var a: int = _place(park, Vector2i(12, 10), 1, "t_fountain")
	var want: PackedInt32Array = PackedInt32Array([a * 4 + 1, b * 4 + 3])
	want.sort()
	assert_eq(park.services.fountains(), want)
	assert_true(park.world.break_item(a, 1))
	park.services.refresh(park)
	assert_eq(park.services.fountains(), PackedInt32Array([b * 4 + 3]), "a broken one is left out")


func test_a_table_or_fountain_is_refused_on_a_queue() -> void:
	var park: Park = _park()
	var tiles: Array = [[13, 13, 0, -1]]
	assert_true(park.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved")).ok)
	var node: int = Fixture.node_at(park, Vector2i(13, 13))
	assert_eq(park.execute(WorldArea.item_place(node, 0, "t_table")).error, "queue_item")
	assert_eq(park.execute(WorldArea.item_place(node, 0, "t_fountain")).error, "queue_item")


func test_a_fountain_costs_five_dollars_a_month_on_the_stalls_line() -> void:
	var park: Park = _park()
	_place(park, Vector2i(12, 10), 1, "t_fountain")
	var node: int = _place(park, Vector2i(16, 14), 3, "t_fountain")
	assert_true(park.world.break_item(node, 3))
	park.services.refresh(park)
	assert_eq(park.services.item_run_cost(), 1000, "a broken fountain still stands and still costs")
	var month: int = park.clock.month_count()
	for i: int in SimClock.TICKS_PER_MONTH:
		park.tick()
	assert_eq(park.clock.month_count(), month + 1, "a whole month went by")
	# Eight daily parts make the whole month: 2 × $5.
	assert_eq(_l26(park, month), -1000, "two fountains, $10 on L26")


func test_a_park_without_run_cost_items_books_nothing_new() -> void:
	var park: Park = _park()
	_place(park, Vector2i(12, 14), 0, "t_table")
	var month: int = park.clock.month_count()
	for i: int in SimClock.TICKS_PER_DAY:
		park.tick()
	assert_eq(park.services.item_run_cost(), 0)
	assert_eq(_l26(park, month), 0, "no stalls and no fountains, nothing on L26")


func test_the_loader_reads_run_cost_and_the_new_roles() -> void:
	var loader: DefLoader = DefLoader.new()
	var library: DefLibrary = DefLibrary.new()
	var data: Dictionary = {"id": "f_test", "name": "F", "kind": "path_item", "role": "fountain", "build_cost": 25000.0, "run_cost": 500.0}
	loader._add(library, "scenery", "scenery", "f_test.json", data)
	var def: SceneryDef = library.scenery_item("f_test")
	assert_not_null(def)
	assert_eq(def.role, "fountain")
	assert_eq(def.run_cost, 500)
	var table: Dictionary = {"id": "t_test", "name": "T", "kind": "path_item", "role": "table", "parasol": true}
	loader._add(library, "scenery", "scenery", "t_test.json", table)
	assert_true(library.scenery_item("t_test").parasol)
	assert_eq(loader.errors.size(), 0, "no errors: %s" % [loader.errors])
	var bad: Dictionary = {"id": "b_test", "name": "B", "kind": "path_item", "run_cost": -5.0}
	loader._add(library, "scenery", "scenery", "b_test.json", bad)
	assert_eq(library.scenery_item("b_test").run_cost, 0, "a negative cost keeps the default")
	assert_true(loader.errors.size() > 0, "and says so")


## The L26 total booked in a month, by its index since the park began.
func _l26(park: Park, month: int) -> int:
	return int(park.finance.totals_of(month).get("L26", 0))
