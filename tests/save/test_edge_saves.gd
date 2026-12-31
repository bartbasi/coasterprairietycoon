# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Walls and fences on tile edges in saves (DESIGN 18.1). Format 5 still:
## the "edge" and "level" fields are optional. A park saved with edge pieces
## loads with them, and the phone park's old whole tile fences stay whole
## tile items.

const SLOT: String = "test_edge_saves"

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func after_each() -> void:
	SaveStore.delete_park(SLOT)


func _load_fixture(file_name: String) -> Park:
	var text: String = FileAccess.get_file_as_string("res://tests/save/fixtures/" + file_name)
	assert_true(text.length() > 100, "fixture is there")
	SaveStore.make_dirs()
	var f: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join(SLOT + ".json"), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	return SaveStore.load_park(SLOT, _defs())


func test_the_edge_fixture_loads_its_walls_and_its_old_fence() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/save/fixtures/format_5_edges.json"))
	assert_eq(int(raw["format"]), 5, "edge pieces need no new format")
	var p: Park = _load_fixture("format_5_edges.json")
	assert_not_null(p, SaveStore.last_error)
	if p == null:
		return
	var stack: PackedInt32Array = p.world.edge_pieces(Vector2i(6, 6), 0)
	assert_true(stack[0] != 0 and stack[1] != 0 and stack[2] != 0 and stack[3] == 0, "a stack of three on the north edge")
	assert_eq(p.world.next_edge_level(Vector2i(6, 6), 0), 3)
	assert_ne(p.world.edge_piece(Vector2i(6, 6), 1, 0), 0, "the fence on the east edge")
	assert_eq(p.world.edge_piece(Vector2i(7, 6), 3, 0), p.world.edge_piece(Vector2i(6, 6), 1, 0), "seen from the next tile")
	assert_ne(p.world.edge_piece(Vector2i(7, 6), 2, 0), 0, "the hedge")
	assert_ne(p.world.edge_piece(Vector2i(9, 8), 3, 0), 0, "the canvas wall")
	var edges: int = 0
	var whole: int = 0
	for id: int in p.world.scenery_ids:
		var item: Dictionary = p.world.scenery_item(id)
		if str(item["def"]) == "fence_plain":
			whole += 1
			assert_false(p.world.is_edge_item(id), "the old fence is not converted")
			assert_false(p.world.elements_at(item["tile"]).is_empty(), "and takes its tile")
		elif p.world.is_edge_item(id):
			edges += 1
	assert_eq(edges, 6)
	assert_eq(whole, 1)
	# Saved again, the same.
	var again: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	var q: Park = SaveStore.park_from_dict(again, _defs())
	assert_not_null(q, SaveStore.last_error)
	if q != null:
		assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))


func test_the_phone_park_keeps_its_whole_tile_fences() -> void:
	var p: Park = _load_fixture("format_5_busy.json")
	assert_not_null(p, SaveStore.last_error)
	if p == null:
		return
	var fences: int = 0
	for id: int in p.world.scenery_ids:
		var item: Dictionary = p.world.scenery_item(id)
		if str(item["def"]) == "fence_picket":
			fences += 1
			assert_false(p.world.is_edge_item(id))
			assert_false(p.world.elements_at(item["tile"]).is_empty(), "a whole tile, as it was")
	assert_eq(fences, 7)
	assert_false(p.world.has_edge_pieces())
	# Its first new fence is an edge piece, and the park saves and loads.
	var free: Vector2i = Vector2i(-1, -1)
	for y: int in p.world.height:
		for x: int in p.world.width:
			var t: Vector2i = Vector2i(x, y)
			if free.x < 0 and p.world.is_owned(t) and not p.world.is_water(t) and p.world.elements_at(t).is_empty() \
					and p.world.paths.nodes_at(t).is_empty() and p.world.paths.nodes_at(t + World.DIRS[0]).is_empty():
				free = t
	assert_true(free.x >= 0)
	var placed: CommandResult = p.execute(WorldArea.scenery_place_edge("fence_picket", free.x, free.y, 0))
	assert_true(placed.ok, placed.error)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), _defs())
	assert_not_null(q, SaveStore.last_error)
	if q != null:
		assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
		assert_eq(q.world.edge_piece(free, 0, 0), int(placed.data["id"]))
