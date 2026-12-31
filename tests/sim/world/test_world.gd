# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Tile elements, blockers, terrain helpers, counters and dirty chunks
## (ARCHITECTURE 6, DESIGN 5, 7.13, 7.22).

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")


func test_blocker_reasons_in_order() -> void:
	var p: Park = F.park()
	var w: World = p.world
	assert_eq(w.blocker(Vector2i(-1, 0), 10, 12)["reason"], "off_map")
	w.owned[1] = 0
	assert_eq(w.blocker(Vector2i(1, 0), 10, 12)["reason"], "not_owned")
	assert_eq(w.blocker(Vector2i(2, 0), 9, 12)["reason"], "terrain")
	w.water[3] = 11
	assert_eq(w.blocker(Vector2i(3, 0), 11, 14)["reason"], "water")
	assert_true(w.is_clear(Vector2i(3, 0), 12, 14), "1 m over the water is clear")
	assert_true(w.is_clear(Vector2i(4, 0), 10, 14))


func test_elements_stack_and_block_by_overlap() -> void:
	var w: World = F.park().world
	var t: Vector2i = Vector2i(5, 5)
	w.add_element(t, World.EL_RIDE, 3, 10, 16)
	w.add_element(t, World.EL_TRACK, 9, 20, 24)
	assert_eq(w.blocker(t, 16, 20), {}, "the gap between them is free")
	assert_eq(w.blocker(t, 15, 17), {"kind": World.EL_RIDE, "id": 3, "from": 10, "to": 16})
	assert_eq(w.blocker(t, 15, 21)["kind"], World.EL_RIDE, "the lowest blocker is reported")
	assert_eq(w.blocker(t, 15, 17, World.EL_RIDE, 3), {}, "a caller can skip its own elements")
	assert_eq(w.elements_at(t).size(), 2)
	assert_eq(w.elements_at(t)[0]["kind"], World.EL_RIDE, "lowest first")
	w.add_element(Vector2i(6, 5), World.EL_RIDE, 3, 10, 16)
	w.remove_elements(World.EL_RIDE, 3)
	assert_eq(w.elements_at(t).size(), 1)
	assert_true(w.elements_at(Vector2i(6, 5)).is_empty(), "removed from every tile")


func test_ground_piece_and_terrain_tests() -> void:
	var w: World = F.park().world
	assert_eq(w.ground_piece(Vector2i(1, 1)), Vector2i(10, -1))
	w.set_corner(2, 1, 12)
	w.set_corner(3, 1, 12)
	assert_eq(w.ground_piece(Vector2i(2, 1)), Vector2i(10, 0), "rises toward the north")
	assert_eq(w.ground_piece(Vector2i(2, 0)), Vector2i(10, 2), "the tile north of it rises south")
	w.set_corner(6, 6, 11)
	assert_eq(w.ground_piece(Vector2i(6, 6)), Vector2i(-1, -1), "one raised corner is not a path slope")
	assert_false(w.deck_clears_terrain(Vector2i(6, 6), 10, -1))
	assert_true(w.deck_clears_terrain(Vector2i(6, 6), 11, -1))
	assert_eq(w.deck_elevation(Vector2i(6, 6), 11, -1), 0)
	assert_eq(w.deck_elevation(Vector2i(10, 10), 14, -1), 4)


func test_litter_fills_to_ten_then_spills_to_the_nearest_piece() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(5, 3, 9)), PathNode.KIND_PATH, "paved"))
	var w: World = p.world
	var mid: PathNode = F.node_at(p, Vector2i(6, 5))
	w.add_litter(mid.id, 14)
	assert_eq(mid.litter, 10)
	assert_eq(F.node_at(p, Vector2i(5, 5)).litter, 4, "ring 1, lower y then lower x: the west neighbor")
	assert_eq(w.litter_near(mid.id), 14)
	assert_eq(w.litter_near(F.node_at(p, Vector2i(4, 5)).id), 14, "within 2 tiles of both")
	assert_eq(w.litter_near(F.node_at(p, Vector2i(8, 5)).id), 10, "the spill is 3 tiles away")
	assert_eq(w.litter_near(F.node_at(p, Vector2i(3, 5)).id), 4, "the full piece is 3 tiles away")
	assert_eq(w.litter_near(F.node_at(p, Vector2i(9, 5)).id), 0)
	w.add_litter(mid.id, -3)
	assert_eq(mid.litter, 7)
	assert_eq(w.litter_near(mid.id), 11)
	w.add_litter(mid.id, -50)
	assert_eq(mid.litter, 0, "sweeping never goes below zero")
	w.add_vomit(mid.id, 2)
	assert_eq(w.vomit_near(F.node_at(p, Vector2i(4, 5)).id), 2)
	p.execute(WorldArea.path_remove([mid.id]))
	assert_eq(w.vomit_near(F.node_at(p, Vector2i(4, 5)).id), 0, "removing a piece removes its dirt")


func test_dirty_chunks_are_reported_once() -> void:
	var p: Park = F.park()
	var w: World = p.world
	for layer: int in World.LAYER_COUNT:
		w.take_dirty_chunks(layer)
	p.execute(WorldArea.path_place(F.stroke([Vector2i(17, 3)]), PathNode.KIND_PATH, "paved"))
	assert_eq(w.take_dirty_chunks(World.LAYER_PATHS), [Vector2i(1, 0)])
	assert_eq(w.take_dirty_chunks(World.LAYER_PATHS), [])
	p.execute(WorldArea.scenery_place("tree_oak", 2, 18, 0))
	assert_eq(w.take_dirty_chunks(World.LAYER_SCENERY), [Vector2i(0, 1)])


## Dropping or sweeping litter happens all the time in a full park. It must
## not have a path chunk built again: that was a stutter of up to 50 ms. The
## view reads litter by itself.
func test_litter_never_has_a_path_chunk_built_again() -> void:
	var p: Park = F.park()
	var w: World = p.world
	p.execute(WorldArea.path_place(F.stroke([Vector2i(17, 3)]), PathNode.KIND_PATH, "paved"))
	w.take_dirty_chunks(World.LAYER_PATHS)
	var n: PathNode = F.node_at(p, Vector2i(17, 3))
	w.add_litter(n.id, 3)
	w.add_vomit(n.id, 1)
	w.add_litter(n.id, -3)
	assert_eq(w.take_dirty_chunks(World.LAYER_PATHS), [])


func test_world_to_dict_and_back_keeps_everything() -> void:
	var p: Park = F.park()
	p.world.set_corner(15, 15, 12)
	p.world.water[50] = 4
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 6)), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.item_place(F.node_at(p, Vector2i(2, 2)).id, 0, "litter_bin"))
	p.execute(WorldArea.scenery_place("tree_oak", 9, 9, 2))
	p.world.add_element(Vector2i(12, 12), World.EL_STALL, 4, 10, 14)
	p.world.add_litter(F.node_at(p, Vector2i(3, 2)).id, 5)
	var data: Dictionary = p.world.to_dict()
	var q: Park = Park.new(F.library(), 7)
	assert_true(q.world.from_dict(q, JSON.parse_string(JSON.stringify(data))))
	assert_eq(JSON.stringify(q.world.to_dict(), "", true), JSON.stringify(data, "", true))
	assert_eq(q.world.blocker(Vector2i(12, 12), 10, 11)["kind"], World.EL_STALL)
	assert_eq(q.world.litter_near(F.node_at(q, Vector2i(4, 2)).id), 5, "counters are rebuilt")
	assert_eq(q.world.scenery_near(Vector2i(9, 9)), 4)
	assert_eq(q.world.bins_near(F.node_at(q, Vector2i(4, 2)).id).size(), 1)


func test_world_from_dict_refuses_or_repairs_bad_data() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 4)), PathNode.KIND_PATH, "paved"))
	var data: Dictionary = JSON.parse_string(JSON.stringify(p.world.to_dict()))
	var q: Park = Park.new(F.library(), 7)
	var bad: Dictionary = data.duplicate(true)
	bad["w"] = 1e300
	assert_false(q.world.from_dict(q, bad))
	bad = data.duplicate(true)
	bad["corners"] = [10, 5]
	assert_false(q.world.from_dict(q, bad), "a terrain array of the wrong length")
	bad = data.duplicate(true)
	bad["paths"]["nodes"][0]["x"] = "west"
	bad["paths"]["nodes"][1]["links"] = [999, 999, 999, 999]
	bad["scenery"] = [{"id": 1, "def": "no_such_tree", "x": 1, "y": 1, "size": 1, "z": 10, "to": 18}]
	assert_true(q.world.from_dict(q, bad))
	assert_eq(q.world.paths.ids.size(), 2, "the bad node is dropped")
	var second: PathNode = q.world.paths.node(int(data["paths"]["nodes"][1]["id"]))
	assert_eq(second.link_count(), 0, "links that do not match are dropped")
	assert_eq(q.world.scenery_ids.size(), 0, "an item the game does not have is removed")
	var told: bool = false
	for e: Dictionary in q.events.drain():
		told = told or e["kind"] == "save.removed"
	assert_true(told, "and the player is told")


func test_a_save_with_its_gate_path_gone_is_repaired_on_load() -> void:
	var p: Park = F.park()
	var gate: int = F.add_gate(p)
	p.world.remove_path(gate)
	var data: Dictionary = JSON.parse_string(JSON.stringify(p.world.to_dict()))
	var q: Park = Park.new(F.library(), 7)
	assert_true(q.world.from_dict(q, data))
	var n: PathNode = q.world.paths.node(q.world.gate_node)
	assert_not_null(n, "the gate path is back")
	assert_eq(n.tile, Vector2i(10, 18))
	assert_eq(n.z, 10)
	assert_eq(n.links[2], F.node_at(q, Vector2i(10, 19)).id, "joined to the road")
	assert_eq(n.links[0], F.node_at(q, Vector2i(10, 17)).id, "and to the park path")
	var told: bool = false
	for e: Dictionary in q.events.drain():
		told = told or e["kind"] == "save.repaired"
	assert_true(told)


func test_a_path_list_over_the_ceiling_refuses_the_map() -> void:
	var p: Park = F.park()
	var data: Dictionary = p.world.to_dict()
	var nodes: Array = []
	nodes.resize(PathGraph.MAX_NODES + 1)
	data["paths"]["nodes"] = nodes
	assert_false(Park.new(F.library(), 7).world.from_dict(null, data))
