# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The entertainer's costume chooser: one chip per costume, only for
## entertainers, a tap changes the costume and nothing is paid.

var park: Park
var defs: DefLibrary
var nodes: Array[Node] = []


func before_each() -> void:
	defs = DefLoader.new().load_all()
	park = Park.new(defs, 62)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()


func _panel(kind: String) -> UiStaffPanel:
	var outcome: CommandResult = park.execute(StaffArea.staff_hire(kind))
	assert_true(outcome.ok, "hired a %s" % kind)
	var panel: UiStaffPanel = UiStaffPanel.new(int(outcome.data.get("id", 0)), park, null)
	nodes.append(panel)
	return panel


func test_only_entertainers_get_the_chooser() -> void:
	assert_eq(_panel("handyman").costume_buttons.size(), 0)
	assert_eq(_panel("mechanic").costume_buttons.size(), 0)
	assert_eq(_panel("entertainer").costume_buttons.size(), StaffStore.COSTUMES.size())


func test_a_tap_changes_the_costume_for_free() -> void:
	var panel: UiStaffPanel = _panel("entertainer")
	var member: StaffMember = park.staff.member(panel.object_id)
	var cash: int = park.finance.cash
	var pick: String = "costume_robot" if member.costume != "costume_robot" else "costume_pirate"
	panel.costume_buttons[pick].pressed.emit()
	assert_eq(member.costume, pick)
	assert_eq(park.finance.cash, cash)
	assert_true(panel.costume_buttons[pick].active, "the chip of the worn costume is marked")
	var others: int = 0
	for id: String in panel.costume_buttons:
		if panel.costume_buttons[id].active:
			others += 1
	assert_eq(others, 1)


func test_every_costume_chip_has_a_name_and_a_big_enough_target() -> void:
	var panel: UiStaffPanel = _panel("entertainer")
	for id: String in panel.costume_buttons:
		var button: UiButton = panel.costume_buttons[id]
		assert_false(button.label.is_empty(), "%s has a name" % id)
		assert_false(button.label.begins_with("costume"), "%s reads as a word" % id)
		assert_true(button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "%s is 48 dp tall" % id)
