# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Broken path items: one grouped notice instead of a flood, a panel that says
## which item is broken and why nothing is fixing it, and a toast that can be
## tapped to go there.

var park: Park
var defs: DefLibrary
var nodes: Array[Node] = []
var path_nodes: Array[int] = []


func before_each() -> void:
	defs = DefLoader.new().load_all()
	park = Park.new(defs, 71)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))
	path_nodes.clear()
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n.kind == PathNode.KIND_PATH and path_nodes.size() < 6:
			path_nodes.append(id)
	assert_true(path_nodes.size() >= 3, "the start park has path pieces")


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()


func _break_bench(node_id: int, edge: int = 0) -> int:
	park.world.set_item(node_id, edge, "bench", false, 0, 0)
	assert_true(park.world.break_item(node_id, edge))
	return node_id * 4 + edge


# The notice -----------------------------------------------------------------

func test_a_bad_day_is_one_notice_not_five() -> void:
	var notes: UiBrokenNotes = UiBrokenNotes.new()
	var tick: int = 1000
	for i: int in 5:
		notes.add(_break_bench(path_nodes[i]), tick + i * 20)
	assert_false(notes.due(tick + 100), "it waits a few seconds to see what else breaks")
	assert_true(notes.due(tick + UiBrokenNotes.WINDOW_TICKS))
	var note: Dictionary = notes.make(park, tick + UiBrokenNotes.WINDOW_TICKS)
	assert_eq(int(note["count"]), 5)
	assert_true(str(note["text"]).begins_with("5 path items are broken"), str(note["text"]))
	assert_eq(int(note["node"]), path_nodes[0], "a tap goes to the first one")
	assert_eq(notes.pending_count(), 0)


func test_one_broken_item_is_named() -> void:
	var notes: UiBrokenNotes = UiBrokenNotes.new()
	notes.add(_break_bench(path_nodes[0]), 0)
	var note: Dictionary = notes.make(park, 0)
	assert_true(str(note["text"]).ends_with("is broken. No handyman is on duty to fix it."), str(note["text"]))
	assert_true(str(note["text"]).begins_with(defs.scenery_item("bench").name))


func test_it_stops_saying_no_handyman_once_one_is_hired() -> void:
	park.execute(StaffArea.staff_hire("handyman"))
	var notes: UiBrokenNotes = UiBrokenNotes.new()
	notes.add(_break_bench(path_nodes[0]), 0)
	assert_false(str(notes.make(park, 0)["text"]).contains("No handyman"))


func test_a_handyman_with_repairs_off_does_not_count() -> void:
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	park.execute(StaffArea.staff_duty(int(hired.data["id"]), "repair_items", false))
	assert_false(UiBrokenNotes.has_fixer(park))


func test_notices_are_spaced_out() -> void:
	var notes: UiBrokenNotes = UiBrokenNotes.new()
	notes.add(_break_bench(path_nodes[0]), 0)
	assert_false(notes.make(park, UiBrokenNotes.WINDOW_TICKS).is_empty())
	notes.add(_break_bench(path_nodes[1]), UiBrokenNotes.WINDOW_TICKS + 10)
	assert_false(notes.due(UiBrokenNotes.WINDOW_TICKS * 2 + 10), "too soon after the last notice")
	assert_true(notes.due(UiBrokenNotes.QUIET_TICKS + UiBrokenNotes.WINDOW_TICKS + 10))
	assert_eq(notes.pending_count(), 1, "the item waits, it is not lost")


func test_an_item_fixed_before_the_notice_is_left_out() -> void:
	var notes: UiBrokenNotes = UiBrokenNotes.new()
	notes.add(_break_bench(path_nodes[0]), 0)
	notes.add(_break_bench(path_nodes[1]), 0)
	park.world.repair_item(path_nodes[0], 0, false)
	var note: Dictionary = notes.make(park, 500)
	assert_eq(int(note["count"]), 1)
	assert_eq(int(note["node"]), path_nodes[1])
	notes.add(_break_bench(path_nodes[2]), 600)
	park.world.repair_item(path_nodes[2], 0, false)
	assert_true(notes.make(park, 600 + UiBrokenNotes.QUIET_TICKS + 500).is_empty(), "nothing broken, nothing said")


func test_the_same_item_is_not_counted_twice() -> void:
	var notes: UiBrokenNotes = UiBrokenNotes.new()
	var key: int = _break_bench(path_nodes[0])
	notes.add(key, 0)
	notes.add(key, 5)
	assert_eq(notes.pending_count(), 1)


# The panel ------------------------------------------------------------------

func _panel(node_id: int) -> UiPathPanel:
	var panel: UiPathPanel = UiPathPanel.new(node_id, park, null)
	nodes.append(panel)
	return panel


func test_the_panel_says_working_or_broken_in_words() -> void:
	var node_id: int = path_nodes[0]
	park.world.set_item(node_id, 0, "bench", false, 0, 0)
	var panel: UiPathPanel = _panel(node_id)
	assert_false(panel.gone())
	assert_true(panel.slots[0].card.visible)
	assert_false(panel.slots[1].card.visible, "no item on that edge")
	assert_eq(panel.slots[0].state_label.text, "Working")
	assert_eq(panel.slots[0].icon.icon, &"bench")
	park.world.break_item(node_id, 0)
	panel.refresh()
	assert_true(panel.slots[0].state_label.text.begins_with("Broken"), panel.slots[0].state_label.text)
	assert_eq(panel.slots[0].icon.icon, &"warn", "a broken item has a different shape too")
	assert_true(panel.slots[0].hint_label.text.contains("No handyman is on duty"), panel.slots[0].hint_label.text)
	assert_true(panel.slots[0].hint_label.text.contains(UiKit.money(StaffStore.repair_cost(defs.scenery_item("bench")))))
	park.execute(StaffArea.staff_hire("handyman"))
	panel.refresh()
	assert_true(panel.slots[0].hint_label.text.begins_with("A handyman will fix it."))


func test_a_bin_shows_how_full_it_is() -> void:
	var node_id: int = path_nodes[0]
	park.world.set_item(node_id, 1, "litter_bin", true, 0, 0)
	park.world.paths.node(node_id).item_fill[1] = StaffStore.BIN_SIZE / 2
	var panel: UiPathPanel = _panel(node_id)
	assert_true(panel.slots[1].bar_row.visible)
	assert_eq(panel.slots[1].bar_text.text, "50% full")
	assert_false(panel.slots[0].card.visible, "no item on edge 0")


func test_a_path_with_no_item_has_no_panel() -> void:
	var panel: UiPathPanel = _panel(path_nodes[2])
	assert_true(panel.gone(), "so tapping bare path does nothing")


func test_the_panel_closes_when_its_last_item_goes() -> void:
	var node_id: int = path_nodes[0]
	park.world.set_item(node_id, 0, "bench", false, 0, 0)
	var panel: UiPathPanel = _panel(node_id)
	assert_false(panel.gone())
	park.execute(WorldArea.item_remove(node_id, 0))
	assert_true(panel.gone())


# The tap --------------------------------------------------------------------

func test_a_toast_with_an_action_takes_a_tap_and_a_plain_one_does_not() -> void:
	var hud: UiHud = UiHud.new()
	nodes.append(hud)
	hud.rebuild(UiScale.Form.WIDE, false)
	var hits: Array[int] = []
	hud.show_toast("Bench is broken. Tap to see.", 8.0, func() -> void: hits.append(1))
	assert_eq(hud.toast_panel.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_true(hud.toast_panel.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "a target of at least 48 dp")
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	hud.toast_panel.gui_input.emit(press)
	assert_eq(hits.size(), 1)
	assert_false(hud.toast_panel.visible, "a tap ends the line")
	hud.show_toast("Saved.")
	assert_eq(hud.toast_panel.mouse_filter, Control.MOUSE_FILTER_IGNORE, "an ordinary toast never takes touches")
	hud.toast_panel.gui_input.emit(press)
	assert_eq(hits.size(), 1)
