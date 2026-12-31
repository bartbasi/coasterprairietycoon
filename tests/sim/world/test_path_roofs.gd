# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Roofs on posts over paths and queues (DESIGN 18.2, SceneryDef.over_path).

const Z: int = 12

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _park() -> Park:
	var p: Park = Park.new(_defs(), 6)
	p.world.setup(32, 32, Z)
	p.world.set_owned_rect(Rect2i(0, 0, 32, 32), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	return p


func _path(p: Park, tiles: Array[Vector2i], kind: int = PathNode.KIND_PATH) -> void:
	var pieces: Array = []
	for t: Vector2i in tiles:
		pieces.append([t.x, t.y, Z, -1])
	var r: CommandResult = p.execute(WorldArea.path_place(pieces, kind, "paved"))
	assert_true(r.ok, "%s %s" % [r.error, r.data])


func test_the_three_path_roofs_are_on_posts() -> void:
	for id: String in ["roof_path_shelter", "roof_path_pergola", "roof_path_glass"]:
		var def: SceneryDef = _defs().scenery_item(id)
		assert_not_null(def, id)
		if def != null:
			assert_true(def.over_path, id)


func test_a_roof_over_a_path_and_a_queue_keeps_them_dry() -> void:
	var p: Park = _park()
	_path(p, [Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5)])
	_path(p, [Vector2i(5, 8), Vector2i(6, 8)], PathNode.KIND_QUEUE)
	var over: CommandResult = p.execute(WorldArea.scenery_place("roof_path_shelter", 6, 5, 0))
	assert_true(over.ok, "%s %s" % [over.error, over.data])
	var item: Dictionary = p.world.scenery_item(int(over.data["id"]))
	assert_eq(int(item["z"]), Z + PathNode.CLEARANCE, "free below 3 m")
	assert_eq(int(item["to"]), Z + 5, "up to its clearance")
	var queue_roof: CommandResult = p.execute(WorldArea.scenery_place("roof_path_glass", 5, 8, 0))
	assert_true(queue_roof.ok, queue_roof.error)
	var tree: CommandResult = p.execute(WorldArea.scenery_place("candy_floss_tree", 7, 5, 0))
	assert_false(tree.ok, "a tree is in the way of the path")
	p.services.refresh(p)
	var under: PathNode = p.world.paths.nodes_at(Vector2i(6, 5))[0]
	var open: PathNode = p.world.paths.nodes_at(Vector2i(7, 5))[0]
	var queue: PathNode = p.world.paths.nodes_at(Vector2i(5, 8))[0]
	assert_true(p.services.covered_node(under.id), "under the roof: covered for the rain (16.4)")
	assert_true(p.services.covered_node(queue.id), "the queue too")
	assert_false(p.services.covered_node(open.id))
	assert_false(p.services.tunnel_node(under.id), "covered, not a tunnel")


func test_path_goes_under_a_roof_later_and_each_stays_when_the_other_goes() -> void:
	var p: Park = _park()
	var roof: CommandResult = p.execute(WorldArea.scenery_place("roof_path_pergola", 10, 10, 0))
	assert_true(roof.ok, roof.error)
	_path(p, [Vector2i(9, 10), Vector2i(10, 10), Vector2i(11, 10)])
	var node: PathNode = p.world.paths.nodes_at(Vector2i(10, 10))[0]
	var gone: CommandResult = p.execute(WorldArea.path_remove([node.id]))
	assert_true(gone.ok, gone.error)
	assert_false(p.world.scenery_item(int(roof.data["id"])).is_empty(), "the roof stays")
	_path(p, [Vector2i(10, 10)])
	var off: CommandResult = p.execute(WorldArea.scenery_remove(int(roof.data["id"])))
	assert_true(off.ok, off.error)
	assert_eq(p.world.paths.nodes_at(Vector2i(10, 10)).size(), 1, "the path stays")


func test_low_scenery_shares_the_tile_and_tall_scenery_does_not() -> void:
	var p: Park = _park()
	assert_true(p.execute(WorldArea.scenery_place("roof_path_shelter", 14, 14, 0)).ok)
	var low: CommandResult = p.execute(WorldArea.scenery_place("driftwood", 14, 14, 0))
	assert_true(low.ok, "fits below: %s" % low.error)
	var tall: CommandResult = p.execute(WorldArea.scenery_place("candy_floss_tree", 15, 15, 0))
	assert_true(tall.ok, tall.error)
	var roof_on_tree: CommandResult = p.execute(WorldArea.scenery_place("roof_path_shelter", 15, 15, 0))
	assert_false(roof_on_tree.ok, "a tall tree is in the way")
	var two: CommandResult = p.execute(WorldArea.scenery_place("roof_path_glass", 14, 14, 0))
	assert_false(two.ok, "one roof per tile")


func test_the_ground_under_the_posts_stays_put() -> void:
	var p: Park = _park()
	assert_true(p.execute(WorldArea.scenery_place("roof_path_shelter", 20, 20, 0)).ok)
	var dig: CommandResult = p.execute(LandArea.level(Rect2i(20, 20, 1, 1), Z - 1))
	assert_false(dig.ok)
	assert_eq(dig.error, "ground")
	var raise: CommandResult = p.execute(LandArea.level(Rect2i(20, 20, 1, 1), Z + 1))
	assert_false(raise.ok)


func test_saved_and_loaded_it_matches() -> void:
	var p: Park = _park()
	_path(p, [Vector2i(5, 5), Vector2i(6, 5)])
	assert_true(p.execute(WorldArea.scenery_place("roof_path_shelter", 6, 5, 0)).ok, "over the path")
	assert_true(p.execute(WorldArea.scenery_place("roof_path_shelter", 8, 5, 0)).ok, "on its own")
	assert_true(p.execute(WorldArea.scenery_place("driftwood", 8, 5, 0)).ok, "and something below it")
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), _defs())
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	assert_false(q.execute(WorldArea.scenery_place("roof_flat", 6, 5, 0)).ok, "the boxes came back: one roof per tile")
	q.services.refresh(q)
	assert_true(q.services.covered_node(q.world.paths.nodes_at(Vector2i(6, 5))[0].id))


# The older roofs --------------------------------------------------------------

func test_every_roof_is_on_posts() -> void:
	var ids: Array = _defs().scenery.keys()
	ids.sort()
	var roofs: int = 0
	for id: Variant in ids:
		var def: SceneryDef = _defs().scenery[id]
		if str(def.model_params.get("piece", "")) == "roof":
			roofs += 1
			assert_true(def.over_path, "%s is on posts" % id)
	assert_eq(roofs, 20, "the 3 path roofs, the flat roof and 16 theme roofs")


func test_a_wall_and_a_roof_share_a_tile_in_either_order() -> void:
	var p: Park = _park()
	var wall_first: CommandResult = p.execute(WorldArea.scenery_place("west_wall_plank", 4, 20, 0))
	assert_true(wall_first.ok, wall_first.error)
	var roof_on: CommandResult = p.execute(WorldArea.scenery_place("west_roof_tin", 4, 20, 0))
	assert_true(roof_on.ok, "a roof on the wall: %s" % roof_on.error)
	var roof_first: CommandResult = p.execute(WorldArea.scenery_place("castle_roof_tile", 6, 20, 0))
	assert_true(roof_first.ok, roof_first.error)
	var wall_under: CommandResult = p.execute(WorldArea.scenery_place("west_wall_adobe", 6, 20, 1))
	assert_true(wall_under.ok, "a wall under the roof: %s" % wall_under.error)
	assert_true(p.execute(WorldArea.scenery_remove(int(roof_first.data["id"]))).ok)
	assert_false(p.world.scenery_item(int(wall_under.data["id"])).is_empty(), "the wall stays")


## A park saved before roofs stood on posts holds roofs whose box starts at
## the ground. They load with that box: nothing moves, nothing is lost, and
## a coaster beside them keeps its scenery and tunnel bonus.
func test_roofs_saved_the_old_way_load_as_they_were() -> void:
	var p: Park = _park()
	var start: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 4, 26, Z, 1, 4))
	assert_true(start.ok, start.error)
	var r: Ride = p.rides.ride(int(start.data.get("id", 0)))
	for i: int in 4:
		p.execute(TrackArea.track_build(r.id, true, "straight"))
	# Old roofs: boxes from the ground, beside the track and under a path on
	# supports, as the old rule placed them.
	var old_ids: Array[int] = []
	for x: int in [8, 10, 12]:
		old_ids.append(p.world.add_scenery("roof_flat", Vector2i(x, 25), 1, 0, Z, Z + 4, 1, 2500, 0, false))
	old_ids.append(p.world.add_scenery("west_roof_tin", Vector2i(20, 6), 1, 0, Z, Z + 4, 3, 3000, 0, false))
	var high: CommandResult = p.execute(WorldArea.path_place([[20, 6, Z + 5, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(high.ok, "a path above the old roof: %s" % high.error)
	RideBonus.refresh(p)
	var bonus: Dictionary = RideBonus.compute(p, r)
	assert_true(int(bonus["total"]) > 0, "the roofs count for the coaster")
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), _defs())
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	for id: int in old_ids:
		var item: Dictionary = q.world.scenery_item(id)
		assert_false(item.is_empty(), "roof %d kept" % id)
		assert_eq(int(item.get("z", -1)), Z, "its old box")
	assert_eq(q.world.paths.nodes_at(Vector2i(20, 6)).size(), 1, "the path above kept")
	RideBonus.refresh(q)
	assert_eq(JSON.stringify(RideBonus.compute(q, q.rides.ride(r.id))), JSON.stringify(bonus), "the coaster keeps its bonus")
	# A new roof beside the track stands on posts.
	var new_roof: CommandResult = q.execute(WorldArea.scenery_place("roof_flat", 14, 25, 0))
	assert_true(new_roof.ok, new_roof.error)
	assert_eq(int(q.world.scenery_item(int(new_roof.data["id"]))["z"]), Z + PathNode.CLEARANCE)
