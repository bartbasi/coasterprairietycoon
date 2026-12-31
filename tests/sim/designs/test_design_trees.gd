# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Placing a design clears the map's own trees and small plants in its way,
## in the same action, and undo puts them back. Anything else still refuses.

const HOPPER: String = "junior_coaster_meadow_hopper"
const AT: Vector2i = Vector2i(22, 24)
const Z: int = 12

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _park() -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, Z)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	return p


func _command() -> Dictionary:
	return DesignArea.design_place(_defs().designs[HOPPER].to_dict(), AT.x, AT.y, Z, 0)


## Two station tiles of the placed design (track at ground level), and one
## far from it.
func _tiles() -> Array[Vector2i]:
	var p: Park = _park()
	var placed: CommandResult = p.execute(_command())
	assert_true(placed.ok, placed.error)
	var covered: Dictionary = {}
	for b: Array in p.rides.ride(int(placed.data["id"])).track.segments[0].boxes:
		covered[Vector2i(int(b[0]), int(b[1]))] = true
	var list: Array = covered.keys()
	list.sort()
	var free: Vector2i = Vector2i(2, 2)
	return [list[0], list[list.size() - 1], free]


func _tree(p: Park, def_id: String, tile: Vector2i, by_scenario: bool) -> int:
	var def: SceneryDef = _defs().scenery_item(def_id)
	return p.world.add_scenery(def_id, tile, 1, 0, Z, Z + def.clearance, def.value, def.build_cost, 0, by_scenario)


func test_the_maps_own_trees_are_cleared_and_come_back_on_undo() -> void:
	var tiles: Array[Vector2i] = _tiles()
	var p: Park = _park()
	var a: int = _tree(p, "tree_oak", tiles[0], true)
	var b: int = _tree(p, "tree_pine", tiles[1], true)
	var keep: int = _tree(p, "tree_oak", tiles[2], true)
	var seen: CommandResult = p.check(_command())
	assert_true(seen.ok, seen.error + " " + str(seen.data))
	assert_eq(int(seen.data["trees"]), 2, "two in the way")
	assert_true(int(seen.data["trees_refund"]) >= 0)
	assert_false(p.world.scenery_item(a).is_empty(), "the check cuts nothing")
	assert_true(p.world.ghost_clear.is_empty())
	var cash: int = p.finance.cash
	var placed: CommandResult = p.execute(_command())
	assert_true(placed.ok, placed.error)
	assert_true(p.world.scenery_item(a).is_empty() and p.world.scenery_item(b).is_empty(), "cleared")
	assert_false(p.world.scenery_item(keep).is_empty(), "a tree out of the way stays")
	assert_eq(placed.inverse.size(), 3, "the ride, then two trees")
	for command: Dictionary in placed.inverse:
		var r: CommandResult = p.execute(command)
		assert_true(r.ok, r.error)
	assert_eq(p.rides.ids.size(), 0)
	assert_false(p.world.scenery_item(a).is_empty(), "planted again")
	assert_false(p.world.scenery_item(b).is_empty())
	assert_eq(p.finance.cash, cash, "all the money back where it was")


func test_player_trees_and_other_scenery_still_refuse() -> void:
	var tiles: Array[Vector2i] = _tiles()
	var p: Park = _park()
	_tree(p, "tree_oak", tiles[0], false)
	var r: CommandResult = p.check(_command())
	assert_eq(r.error, "blocked", "a tree the player planted")
	var q: Park = _park()
	_tree(q, "balloon_arch", tiles[0], true)
	assert_false(q.check(_command()).ok, "a prop of the map is not a plant")
	assert_true(q.world.ghost_clear.is_empty())
