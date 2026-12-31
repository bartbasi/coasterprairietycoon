# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What the guest panel says about drinking fountains and picnic tables, and the
## monthly cost on the card of a path item.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

var park: Park
var guest: Guest
var node: PathNode
var panel: UiGuestPanel


func before_each() -> void:
	park = Fixture.make_park()
	var tile: Vector2i = Vector2i(12, 10)
	guest = Fixture.guest_on(park, tile)
	node = park.world.paths.node(Fixture.node_at(park, tile))
	panel = UiGuestPanel.new(guest.id, park, null)


func after_each() -> void:
	panel.free()


func test_a_guest_on_the_way_to_a_fountain_and_at_one() -> void:
	node.items[0] = "drinking_fountain"
	guest.state = Guest.State.WALKING
	guest.goal = Guest.Goal.FOUNTAIN
	guest.goal_id = node.id * 4
	var far: PathNode = park.world.paths.node(Fixture.node_at(park, Vector2i(12, 14)))
	guest.node = far.id
	guest.route = PackedInt32Array([node.id])
	assert_eq(panel._doing_text(guest), "Heading for a drink of water")
	guest.node = node.id
	guest.route = PackedInt32Array()
	assert_eq(panel._doing_text(guest), "Having a drink of water")


func test_a_guest_at_a_table_eats_with_food_and_sits_without() -> void:
	node.items[0] = "picnic_table"
	guest.state = Guest.State.SITTING
	guest.goal = Guest.Goal.BENCH
	guest.goal_id = node.id * 4
	guest.holding = "burger"
	assert_eq(panel._doing_text(guest), "Eating at a table")
	guest.holding = ""
	assert_eq(panel._doing_text(guest), "Sitting at a table")


func test_a_guest_on_a_bench_still_rests() -> void:
	node.items[0] = "bench"
	guest.state = Guest.State.SITTING
	guest.goal = Guest.Goal.BENCH
	guest.goal_id = node.id * 4
	assert_eq(panel._doing_text(guest), "Resting on a bench")


func test_the_card_of_a_path_item_shows_its_monthly_cost() -> void:
	var entries: Array[Dictionary] = UiCatalog.scenery_entries(park, park.defs)
	var seen: bool = false
	for entry: Dictionary in entries:
		var def: SceneryDef = park.defs.scenery_item(str(entry["id"]))
		if def == null:
			continue
		if def.run_cost > 0:
			seen = true
			assert_true(str(entry["stat"]).ends_with("%s a month." % UiKit.money_whole(def.run_cost)), "%s: %s" % [def.id, entry["stat"]])
		else:
			assert_false(str(entry["stat"]).contains("a month"), "%s: %s" % [def.id, entry["stat"]])
	assert_true(seen, "the drinking fountain has a running cost")
