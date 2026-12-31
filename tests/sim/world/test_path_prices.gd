# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Path prices come from data/balance/economy.json by the names written there
## (ECONOMY 2.2, DESIGN 7.16): the prices are the same as the constants today,
## a changed value changes the price, and every path key in the file is read.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")
const ECONOMY: String = "res://data/balance/economy.json"


## The economy file's keys and values, read as the game reads JSON.
func _economy() -> Dictionary:
	var text: String = FileAccess.get_file_as_string(ECONOMY)
	var data: Variant = JSON.parse_string(text)
	assert_true(data is Dictionary, "the economy file parses")
	return data if data is Dictionary else {}


## The small world park with the economy file as its balance.
func _park() -> Park:
	var p: Park = F.park()
	p.defs.balance = _economy()
	return p


## What a key prices, in cents, on the park as its balance is now.
func _price(p: Park, key: String) -> int:
	var flat: Vector2i = Vector2i(5, 5)
	var z: int = F.GROUND
	match key:
		"queue_cost":
			return WorldArea.style_cost(p, PathNode.KIND_QUEUE, "paved")
		"path_themed_cost":
			return WorldArea.style_cost(p, PathNode.KIND_PATH, "candy")
		"path_slope_extra":
			# A ramp on flat ground, its low end on the ground: 1 m raised
			# at its middle is priced too, so take the flat piece's share off.
			return WorldArea.piece_cost(p, flat, z, 1, PathNode.KIND_PATH, "paved") - WorldArea.piece_cost(p, flat, z + 1, -1, PathNode.KIND_PATH, "paved")
		"path_elevated_extra_per_m":
			# 3 m over the ground.
			return WorldArea.piece_cost(p, flat, z + 3, -1, PathNode.KIND_PATH, "paved") - WorldArea.piece_cost(p, flat, z, -1, PathNode.KIND_PATH, "paved")
		"path_tunnel_extra":
			p.world.underground = true
			var cost: int = WorldArea.piece_cost(p, flat, z - 6, -1, PathNode.KIND_PATH, "paved")
			p.world.underground = false
			return cost
		"path_item_repair_pct":
			return StaffStore.repair_cost(p.defs.scenery_item("bench"), p)
	for style: String in WorldArea.PATH_COSTS.keys():
		if key == "path_%s_cost" % style:
			return WorldArea.style_cost(p, PathNode.KIND_PATH, style)
	return -1


func test_the_prices_are_the_same_as_before() -> void:
	var p: Park = _park()
	assert_eq(WorldArea.style_cost(p, PathNode.KIND_PATH, "gravel"), 800)
	assert_eq(WorldArea.style_cost(p, PathNode.KIND_PATH, "paved"), 1200)
	assert_eq(WorldArea.style_cost(p, PathNode.KIND_PATH, "brick"), 1500)
	assert_eq(WorldArea.style_cost(p, PathNode.KIND_PATH, "boardwalk"), 1800)
	assert_eq(WorldArea.style_cost(p, PathNode.KIND_PATH, "candy"), 1600)
	assert_eq(WorldArea.style_cost(p, PathNode.KIND_QUEUE, "paved"), 1000)
	assert_eq(_price(p, "path_elevated_extra_per_m"), 3 * 200)
	assert_eq(_price(p, "path_item_repair_pct"), 3000, "half the bench's $60")
	# The same with no balance at all: the constants.
	var bare: Park = F.park()
	for key: String in ["queue_cost", "path_themed_cost", "path_gravel_cost", "path_paved_cost", "path_brick_cost", "path_boardwalk_cost", "path_slope_extra", "path_elevated_extra_per_m", "path_tunnel_extra", "path_item_repair_pct"]:
		assert_eq(_price(bare, key), _price(p, key), key)


func test_a_changed_balance_value_changes_the_price() -> void:
	var p: Park = _park()
	var economy: Dictionary = _economy()
	for key: String in economy.keys():
		if not (key.begins_with("path_") or key.begins_with("queue_")):
			continue
		var before: int = _price(p, key)
		assert_true(before >= 0, "%s prices something" % key)
		p.defs.balance[key] = int(economy[key]) + 10
		var after: int = _price(p, key)
		p.defs.balance[key] = economy[key]
		assert_true(after > before, "%s: %d, then %d" % [key, before, after])
		assert_eq(_price(p, key), before, "%s back" % key)


func test_every_path_key_in_the_economy_file_is_read() -> void:
	# A key a price doesn't read is a number a designer can change for
	# nothing. _price knows every key that is read; one it doesn't know fails.
	var p: Park = _park()
	var seen: int = 0
	for key: String in _economy().keys():
		if key.begins_with("path_") or key.begins_with("queue_"):
			seen += 1
			assert_true(_price(p, key) >= 0, "nobody reads %s" % key)
	assert_true(seen >= 10, "%d path keys" % seen)
