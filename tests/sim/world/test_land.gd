# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Terrain, water and land commands (DESIGN 5.2 to 5.5, ECONOMY 2.3, 21.2).

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")
const Boats: GDScript = preload("res://tests/sim/rides/test_boat_hire.gd")
const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

const G: int = F.GROUND


func _legal(w: World) -> bool:
	for y: int in w.height:
		for x: int in w.width:
			var t: Vector2i = Vector2i(x, y)
			if w.tile_top(t) - w.tile_low(t) > LandArea.TILE_RULE:
				return false
	return true


func _undo(p: Park, result: CommandResult) -> CommandResult:
	assert_eq(result.inverse.size(), 1, "one undo command")
	return p.execute(result.inverse[0])


func test_raise_moves_every_corner_of_the_selection_at_3_dollars_a_meter() -> void:
	var p: Park = F.park()
	var cash: int = p.finance.cash
	var r: CommandResult = p.execute(LandArea.raise(Rect2i(5, 5, 3, 3), 1))
	assert_true(r.ok, r.error)
	assert_eq((r.data["corners"] as Array).size(), 16, "a 3 by 3 selection has 16 corners")
	assert_eq(r.cost, 16 * 300, "UX 5.4: up 1 m on 16 corners")
	assert_eq(p.finance.cash, cash - 16 * 300)
	assert_eq(int(r.data["pushed"]), 0)
	assert_eq(p.world.corner(5, 5), G + 1)
	assert_eq(p.world.corner(8, 8), G + 1)
	assert_eq(p.world.corner(4, 5), G, "outside the selection")
	assert_eq(p.finance.life_total("L23"), -16 * 300, "landscaping in the ledger")
	assert_true(p.finance.ledger_matches())


func test_the_4_m_rule_pushes_the_next_ring_by_the_least_amount() -> void:
	var p: Park = F.park()
	var r: CommandResult = p.execute(LandArea.raise(Rect2i(8, 8, 1, 1), 6))
	assert_true(r.ok, r.error)
	for c: Vector2i in [Vector2i(8, 8), Vector2i(9, 8), Vector2i(8, 9), Vector2i(9, 9)]:
		assert_eq(p.world.corner(c.x, c.y), G + 6)
	assert_eq(p.world.corner(7, 7), G + 2, "ring 1 comes up to 4 m below")
	assert_eq(p.world.corner(10, 8), G + 2)
	assert_eq(p.world.corner(6, 8), G, "ring 2 is within 4 m of ring 1 already")
	assert_eq(int(r.data["pushed"]), 12)
	assert_eq(r.cost, (4 * 6 + 12 * 2) * 300, "pushed corners cost too")
	assert_true(_legal(p.world))


func test_a_tall_raise_spreads_ring_after_ring() -> void:
	var p: Park = F.park()
	var r: CommandResult = p.execute(LandArea.raise(Rect2i(9, 9, 1, 1), 20))
	assert_true(r.ok, r.error)
	assert_eq(p.world.corner(9, 9), G + 20)
	assert_eq(p.world.corner(8, 8), G + 16)
	assert_eq(p.world.corner(7, 7), G + 12)
	assert_eq(p.world.corner(6, 6), G + 8)
	assert_eq(p.world.corner(5, 5), G + 4)
	assert_eq(p.world.corner(4, 4), G)
	assert_true(_legal(p.world))


func test_a_ring_settles_in_order_lower_y_then_lower_x() -> void:
	# A ridge at x 12, 4 m above the land on both sides. Lowering the tile
	# west of it by 4 m pulls ring 1 down: (12, 9) first, then (12, 10) sees
	# both the lowered corners and (12, 9), which came first.
	var p: Park = F.park()
	var w: World = p.world
	for y: int in range(0, 21):
		w.set_corner(12, y, G + 4)
	assert_true(_legal(w))
	var r: CommandResult = p.execute(LandArea.raise(Rect2i(10, 10, 1, 1), -4))
	assert_true(r.ok, r.error)
	assert_eq(w.corner(12, 9), G, "ring 1 comes down to 4 m above the hole")
	assert_eq(w.corner(12, 10), G)
	assert_eq(w.corner(12, 8), G + 4, "ring 2 is within 4 m already")
	assert_true(_legal(w))


func test_refused_whole_when_the_push_reaches_land_not_owned() -> void:
	var p: Park = F.park()
	p.world.set_owned_rect(Rect2i(0, 0, 3, 20), false)
	var hash: String = SaveStore.state_hash(p)
	var r: CommandResult = p.check(LandArea.raise(Rect2i(4, 8, 1, 1), 8))
	assert_false(r.ok)
	assert_eq(r.error, "not_owned")
	assert_true(bool(r.data["pushed"]), "only the push reached it")
	assert_true(r.data["bad"] is Array and not (r.data["bad"] as Array).is_empty())
	assert_eq(p.execute(LandArea.raise(Rect2i(4, 8, 1, 1), 8)).error, "not_owned")
	assert_eq(SaveStore.state_hash(p), hash, "nothing moved")
	var own: CommandResult = p.check(LandArea.raise(Rect2i(2, 8, 1, 1), 1))
	assert_eq(own.error, "not_owned")
	assert_false(bool(own.data["pushed"]))
	assert_eq(ToolText.reason(p, own), "Not your land. Buy it with the Land tool.")


func test_a_path_on_the_ground_blocks_and_is_named() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(5, 3, 6)), PathNode.KIND_PATH, "paved"))
	var r: CommandResult = p.check(LandArea.raise(Rect2i(7, 5, 1, 1), 1))
	assert_eq(r.error, "ground", "the corner it shares with the path end moves")
	assert_eq(int((r.data["blocker"] as Dictionary)["kind"]), World.EL_PATH)
	assert_true(ToolText.reason(p, r).contains("path"), ToolText.reason(p, r))
	assert_true(p.check(LandArea.raise(Rect2i(8, 5, 1, 1), 1)).ok, "one tile away is fine")


func test_an_elevated_path_lets_the_ground_rise_up_to_its_deck() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(5, 5, 5), G + 3), PathNode.KIND_PATH, "paved"))
	assert_true(p.check(LandArea.raise(Rect2i(5, 5, 1, 1), 3)).ok, "up to the deck")
	var r: CommandResult = p.check(LandArea.raise(Rect2i(5, 5, 1, 1), 4))
	assert_eq(r.error, "cuts")
	assert_true(ToolText.reason(p, r).contains("path"))
	assert_true(p.check(LandArea.raise(Rect2i(5, 5, 1, 1), -2)).ok, "digging under it is fine")


func test_ground_raised_up_to_a_deck_comes_back_down_with_undo() -> void:
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(5, 5, 5), G + 3), PathNode.KIND_PATH, "paved"))
	var r: CommandResult = p.execute(LandArea.raise(Rect2i(5, 5, 1, 1), 3))
	assert_true(r.ok, r.error)
	assert_eq(str(r.data.get("touched", [])), str([[World.EL_PATH, F.node_at(p, Vector2i(5, 5)).id]]), "the change lists the path")
	assert_eq(p.check(LandArea.raise(Rect2i(5, 5, 1, 1), -1)).error, "ground", "a new change finds it resting on the ground")
	var cmd: Dictionary = (r.inverse[0] as Dictionary).duplicate(true)
	for bad: Variant in ["x", [[0]], [[9, 1]], [[0, -1]], [["0", 1]]]:
		cmd["touched"] = bad
		assert_eq(p.check(cmd).error, "bad_value", str(bad))
	var back: CommandResult = _undo(p, r)
	assert_true(back.ok, back.error)
	assert_eq(p.world.corner(5, 5), G)
	assert_eq(p.world.corner(6, 6), G)
	var again: CommandResult = _undo(p, back)
	assert_true(again.ok, again.error)
	assert_eq(p.world.corner(5, 5), G + 3, "the undo of the undo brings it up again")
	assert_true(_undo(p, again).ok, "and down again")
	assert_eq(p.world.corner(5, 5), G)


func test_leveling_beside_a_raised_path_can_be_undone() -> void:
	# Found by the fuzzer: the 4 m rule pushed the corners next to the path up
	# to its deck, and then the undo was refused with "ground".
	var p: Park = F.park()
	p.execute(WorldArea.path_place(F.stroke(F.row(5, 7, 9), G + 4), PathNode.KIND_PATH, "paved"))
	var r: CommandResult = p.execute(LandArea.level(Rect2i(5, 5, 1, 1), G + 8))
	assert_true(r.ok, r.error)
	assert_eq(p.world.corner(7, 5), G + 4, "pushed up to the deck")
	assert_true(r.data.has("touched"))
	var back: CommandResult = _undo(p, r)
	assert_true(back.ok, back.error)
	assert_eq(p.world.corner(7, 5), G)
	assert_eq(p.world.corner(5, 5), G)


func test_a_path_laid_on_raised_ground_still_blocks_the_undo() -> void:
	var p: Park = F.park()
	var r: CommandResult = p.execute(LandArea.raise(Rect2i(5, 5, 1, 1), 2))
	assert_true(r.ok, r.error)
	assert_false(r.data.has("touched"), "nothing stood there")
	var laid: CommandResult = p.execute(WorldArea.path_place(F.stroke(F.row(5, 5, 5), G + 2), PathNode.KIND_PATH, "paved"))
	assert_true(laid.ok, laid.error)
	assert_eq(p.check(r.inverse[0]).error, "ground", "the path rests on the ground")


func test_scenario_trees_block_and_say_demolish_is_free() -> void:
	var p: Park = F.park()
	p.world.add_scenery("tree_oak", Vector2i(6, 6), 1, 0, G, G + 8, 4, 0, 0, true)
	var r: CommandResult = p.check(LandArea.raise(Rect2i(5, 5, 3, 3), 1))
	assert_eq(r.error, "ground")
	var text: String = ToolText.reason(p, r)
	assert_true(text.contains("Oak"), text)
	assert_true(text.contains("free"), text)


func test_height_limits() -> void:
	var p: Park = F.park()
	assert_eq(p.check(LandArea.raise(Rect2i(5, 5, 1, 1), World.MAX_HEIGHT)).error, "too_high")
	assert_eq(p.check(LandArea.raise(Rect2i(5, 5, 1, 1), -G - 1)).error, "too_low")
	assert_true(p.check(LandArea.raise(Rect2i(5, 5, 1, 1), -G)).ok, "down to bedrock")


func test_bad_commands_are_refused_cleanly() -> void:
	var p: Park = F.park()
	assert_eq(p.check(LandArea.raise(Rect2i(5, 5, 1, 1), 0)).error, "bad_value")
	assert_eq(p.check(LandArea.raise(Rect2i(19, 19, 2, 2), 1)).error, "off_map")
	assert_eq(p.check({"type": "land_raise", "x": 1.5, "y": 1, "w": 1, "h": 1, "steps": 1}).error, "bad_value")
	assert_eq(p.check({"type": "land_level", "x": 1, "y": 1, "w": 1, "h": 1, "height": 65}).error, "bad_value")
	assert_eq(p.check({"type": "land_restore", "corners": [[1, 1, 10, 30]]}).error, "bad_value", "not without undo")
	assert_eq(p.check({"type": "land_restore", "corners": [[1, 1, 10, 11], [1, 1, 10, 11]], "undo": true}).error, "bad_value")
	assert_eq(p.check({"type": "land_buy", "tiles": [["a", 1]]}).error, "bad_value")
	assert_eq(p.check({"type": "land_unbuy", "tiles": [[1, 1]]}).error, "cannot_sell", "land is never sold")


func test_level_sets_one_height_and_smooth_steps_toward_the_neighbors() -> void:
	var p: Park = F.park()
	var w: World = p.world
	p.execute(LandArea.raise(Rect2i(5, 5, 1, 1), 3))
	var lv: CommandResult = p.execute(LandArea.level(Rect2i(4, 4, 3, 3), G + 2))
	assert_true(lv.ok, lv.error)
	for y: int in range(4, 8):
		for x: int in range(4, 8):
			assert_eq(w.corner(x, y), G + 2)
	assert_eq(p.check(LandArea.level(Rect2i(4, 4, 3, 3), G + 2)).error, "no_change")
	var sm: CommandResult = p.execute(LandArea.smooth(Rect2i(4, 4, 3, 3)))
	assert_true(sm.ok, sm.error)
	assert_eq(w.corner(5, 5), G + 2, "all four neighbors are at 12: it stays")
	assert_eq(w.corner(4, 4), G + 1, "the rim steps down toward the land around it")
	var flat: Park = F.park()
	assert_eq(flat.check(LandArea.smooth(Rect2i(4, 4, 3, 3))).error, "no_change")


func test_water_fills_a_pit_at_8_dollars_a_tile_meter_and_drains() -> void:
	var p: Park = F.park()
	var w: World = p.world
	p.execute(LandArea.raise(Rect2i(5, 5, 3, 3), -2))
	assert_eq(LandArea.water_base(w, Rect2i(6, 6, 1, 1)), G - 2, "dry land starts from its lowest corner")
	var r: CommandResult = p.execute(LandArea.water(Rect2i(5, 5, 3, 3), G - 1))
	assert_true(r.ok, r.error)
	assert_true(w.is_water(Vector2i(6, 6)))
	assert_true(w.is_water(Vector2i(5, 5)), "the rim tile dips to 8 at one corner")
	assert_eq(r.cost, 9 * 800, "9 tiles, 1 m each")
	assert_eq(LandArea.water_base(w, Rect2i(5, 5, 3, 3)), G - 1)
	var dry: CommandResult = p.execute(LandArea.water(Rect2i(5, 5, 3, 3), 0))
	assert_true(dry.ok, dry.error)
	assert_false(w.is_water(Vector2i(6, 6)))
	assert_eq(w.water_level(Vector2i(6, 6)), 0, "a drained tile has no level")
	assert_eq(p.check(LandArea.water(Rect2i(5, 5, 3, 3), 0)).error, "no_change")


func test_water_keeps_off_ground_things_and_needs_1_m_under_a_bridge() -> void:
	var p: Park = F.park()
	p.execute(LandArea.raise(Rect2i(4, 4, 5, 5), -3))
	p.execute(WorldArea.path_place(F.stroke(F.row(6, 6, 6), G - 3), PathNode.KIND_PATH, "paved"))
	var r: CommandResult = p.check(LandArea.water(Rect2i(4, 4, 5, 5), G - 2))
	assert_eq(r.error, "water", "a path on the ground of the pit")
	assert_eq(ToolText.reason(p, r), "The water would reach a path. Paths and rides need 1 m above the water.")
	p.execute(WorldArea.path_remove([F.node_at(p, Vector2i(6, 6)).id]))
	p.execute(WorldArea.path_place(F.stroke(F.row(6, 6, 6), G - 1), PathNode.KIND_PATH, "paved"))
	assert_true(p.check(LandArea.water(Rect2i(4, 4, 5, 5), G - 2)).ok, "the deck is 1 m over the water")
	assert_eq(p.check(LandArea.water(Rect2i(4, 4, 5, 5), G - 1)).error, "water")


func test_water_plants_need_water() -> void:
	var p: Park = F.park()
	p.execute(LandArea.raise(Rect2i(4, 4, 3, 3), -2))
	p.execute(LandArea.water(Rect2i(4, 4, 3, 3), G - 1))
	var placed: CommandResult = p.execute(WorldArea.scenery_place("lily_pads", 5, 5, 0))
	assert_true(placed.ok, placed.error)
	var r: CommandResult = p.check(LandArea.water(Rect2i(4, 4, 3, 3), 0))
	assert_eq(r.error, "needs_water")
	assert_true(ToolText.reason(p, r).contains("Lily Pads"))


func test_undo_restores_the_heights_and_the_money_exactly() -> void:
	var p: Park = F.park()
	var hash: String = SaveStore.state_hash(p)
	var cash: int = p.finance.cash
	var r: CommandResult = p.execute(LandArea.raise(Rect2i(8, 8, 2, 2), 7))
	assert_true(r.ok)
	var back: CommandResult = p.check(r.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(back.refund, r.cost, "100% back")
	assert_true(_undo(p, r).ok)
	assert_eq(p.finance.cash, cash)
	assert_true(p.finance.ledger_matches())
	assert_eq(p.world.corner(8, 8), G)
	# The ledger keeps both entries, so compare the land and the cash.
	assert_eq(SaveStore.state_hash(p) == hash, false, "the ledger remembers")
	assert_eq(p.finance.life_total("L23"), 0)


func test_undo_is_refused_once_the_land_changed_or_something_was_built() -> void:
	var p: Park = F.park()
	var r: CommandResult = p.execute(LandArea.raise(Rect2i(8, 8, 1, 1), 2))
	p.execute(WorldArea.path_place([[8, 8, G + 2, -1]], PathNode.KIND_PATH, "paved"))
	var built: CommandResult = p.check(r.inverse[0])
	assert_eq(built.error, "ground", "a path stands on it now")
	assert_false(built.error in ToolHost.LASTING_REFUSALS, "removing the path lets it pass")
	var p2: Park = F.park()
	var r2: CommandResult = p2.execute(LandArea.raise(Rect2i(8, 8, 1, 1), 2))
	p2.execute(LandArea.raise(Rect2i(8, 8, 1, 1), 1))
	var changed: CommandResult = p2.check(r2.inverse[0])
	assert_eq(changed.error, "changed")
	assert_true(changed.error in ToolHost.LASTING_REFUSALS)


func test_a_made_up_restore_never_pays_more_than_was_spent() -> void:
	var p: Park = F.park()
	var cash: int = p.finance.cash
	var fake: CommandResult = p.execute({"type": "land_restore", "corners": [[5, 5, G, G - 3]], "undo": true})
	assert_true(fake.ok, fake.error)
	assert_eq(fake.refund, 0, "nothing was spent on landscaping")
	assert_eq(p.finance.cash, cash)


func test_buying_land_for_sale() -> void:
	var p: Park = F.park()
	var w: World = p.world
	w.set_owned_rect(Rect2i(15, 0, 5, 20), false)
	w.set_sale_rect(Rect2i(15, 0, 3, 20), 5000)
	assert_true(w.is_for_sale(Vector2i(15, 3)))
	assert_false(w.is_for_sale(Vector2i(18, 3)), "not available")
	assert_false(w.is_for_sale(Vector2i(3, 3)), "owned")
	var cash: int = p.finance.cash
	var tiles: Array[Vector2i] = [Vector2i(15, 3), Vector2i(16, 3), Vector2i(16, 3)]
	var r: CommandResult = p.execute(LandArea.buy(tiles))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 10000, "each tile once at $50")
	assert_eq(p.finance.cash, cash - 10000)
	assert_eq(p.finance.life_total("L24"), -10000)
	assert_true(w.is_owned(Vector2i(16, 3)))
	assert_false(w.is_for_sale(Vector2i(16, 3)))
	assert_eq(p.check(LandArea.buy([Vector2i(16, 3)] as Array[Vector2i])).error, "not_for_sale")
	assert_true(bool(p.check(LandArea.buy([Vector2i(16, 3)] as Array[Vector2i])).data["owned"]))
	assert_eq(p.check(LandArea.buy([Vector2i(18, 3)] as Array[Vector2i])).error, "not_for_sale")
	assert_true(p.check(WorldArea.path_place([[16, 3, G, -1]], PathNode.KIND_PATH, "paved")).ok, "bought land can be built on")
	assert_true(_undo(p, r).ok)
	assert_eq(p.finance.cash, cash)
	assert_true(w.is_for_sale(Vector2i(16, 3)), "for sale again")


func test_undo_of_a_purchase_waits_while_something_stands_there() -> void:
	var p: Park = F.park()
	var w: World = p.world
	w.set_owned_rect(Rect2i(15, 0, 5, 20), false)
	w.set_sale_rect(Rect2i(15, 0, 5, 20), 5000)
	w.add_scenery("tree_oak", Vector2i(17, 5), 1, 0, G, G + 8, 4, 0, 0, true)
	var r: CommandResult = p.execute(LandArea.buy([Vector2i(16, 5), Vector2i(17, 5)] as Array[Vector2i]))
	assert_true(p.check(r.inverse[0]).ok, "the scenario's own tree does not count")
	var path: CommandResult = p.execute(WorldArea.path_place([[16, 5, G, -1]], PathNode.KIND_PATH, "paved"))
	var refused: CommandResult = p.check(r.inverse[0])
	assert_eq(refused.error, "blocked")
	assert_false(refused.error in ToolHost.LASTING_REFUSALS)
	p.execute(path.inverse[0])
	assert_true(p.check(r.inverse[0]).ok)


func test_no_cash() -> void:
	var p: Park = F.park()
	p.finance.add(p, "L20", -p.finance.cash + 1000)
	var r: CommandResult = p.check(LandArea.raise(Rect2i(5, 5, 3, 3), 1))
	assert_eq(r.error, "no_cash")
	assert_eq(r.cost, 4800)
	assert_true(ToolText.reason(p, r).begins_with("Costs $48."))


func test_check_is_pure_even_with_a_dock_to_ask() -> void:
	var p: Park = Boats.lake_park(5)
	var r: Ride = Boats.connected_dock(p)
	assert_true(r.boats.dock_ok(p, r))
	var hash: String = SaveStore.state_hash(p)
	var version: int = p.world.shape_version
	var lake: Rect2i = Boats.LAKE
	var drain: CommandResult = p.check(LandArea.water(Rect2i(lake.position.x, lake.position.y, lake.size.x, 5), 0))
	assert_true(drain.ok, drain.error)
	var warnings: Array = drain.data["warnings"]
	assert_eq(warnings.size(), 1, "the dock would lose its lake")
	assert_eq(int((warnings[0] as Dictionary)["ride"]), r.id)
	assert_eq(SaveStore.state_hash(p), hash, "check changed nothing")
	assert_eq(p.world.shape_version, version)
	var small: CommandResult = p.check(LandArea.water(Rect2i(lake.end.x - 2, lake.position.y, 2, 2), 0))
	assert_true(small.ok, small.error)
	assert_true((small.data["warnings"] as Array).is_empty(), "a corner of the lake far from the dock")


func test_a_park_plays_on_after_its_land_changed_and_saves() -> void:
	var p: Park = Boats.lake_park(9)
	var dock: Ride = Boats.connected_dock(p)
	p.execute(RideArea.ride_open(dock.id))
	assert_true(p.execute(LandArea.raise(Rect2i(15, 12, 3, 3), 4)).ok)
	assert_true(p.execute(LandArea.raise(Rect2i(1, 14, 2, 2), -3)).ok)
	assert_true(p.execute(LandArea.water(Rect2i(1, 14, 2, 2), F.GROUND - 1)).ok)
	for i: int in 2400:
		p.tick()
	assert_true(_legal(p.world))
	assert_true(p.finance.ledger_matches())
	var data: Dictionary = SaveStore.park_to_dict(p)
	var back: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(back)
	assert_eq(SaveStore.state_hash(back), SaveStore.state_hash(p))
	for i: int in 600:
		p.tick()
		back.tick()
	assert_eq(SaveStore.state_hash(back), SaveStore.state_hash(p), "the loaded park plays on the same")


func test_land_prices_save_and_old_saves_have_none() -> void:
	var p: Park = F.park()
	var plain: Dictionary = p.world.to_dict()
	assert_false(plain.has("sale"), "no land for sale saves as before")
	p.world.set_owned_rect(Rect2i(15, 0, 5, 20), false)
	p.world.set_sale_rect(Rect2i(15, 0, 2, 20), 7500)
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.world.to_dict()))
	var w2: World = World.new()
	assert_true(w2.from_dict(p, d))
	assert_eq(w2.sale_price(Vector2i(16, 4)), 7500)
	assert_true(w2.is_for_sale(Vector2i(16, 4)))
	d.erase("sale")
	var w3: World = World.new()
	assert_true(w3.from_dict(p, d))
	assert_false(w3.is_for_sale(Vector2i(16, 4)), "an old save: nothing for sale")
	d["sale"] = [5, 3, -1, 2]
	var w4: World = World.new()
	assert_true(w4.from_dict(p, d), "a damaged list loads the map anyway")
	assert_eq(w4.sale_price(Vector2i(16, 4)), 0)
	d["sale"] = [World.MAX_LAND_PRICE + 1, 400]
	var w5: World = World.new()
	assert_true(w5.from_dict(p, d))
	assert_eq(w5.sale_price(Vector2i(16, 4)), 0, "a tampered price is refused")


func test_scenarios_can_put_land_up_for_sale() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var sc: ScenarioDef = defs.scenario("clover_meadow_slice")
	var copy: ScenarioDef = ScenarioDef.new()
	copy.id = sc.id
	copy.map_size = sc.map_size
	copy.map = sc.map.duplicate(true)
	copy.map["for_sale"] = [{"rect": [0, 0, 63, 1], "price": 6000}, {"rect": "bad"}, {"rect": [0, 0, 3, 3], "price": -5}]
	var p: Park = Park.new(defs, 3)
	p.scenario.start(p, copy)
	assert_true(p.world.is_for_sale(Vector2i(10, 0)))
	assert_eq(p.world.sale_price(Vector2i(10, 0)), 6000)
	assert_false(p.world.is_for_sale(Vector2i(10, 2)), "owned land stays owned")
	var q: Park = Park.new(defs, 3)
	q.scenario.start(q, sc)
	for y: int in q.world.height:
		for x: int in q.world.width:
			assert_false(q.world.is_for_sale(Vector2i(x, y)))
