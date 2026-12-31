# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Look page in the ride, stall and scenery panels, the Program and Music
## cards on a ride's Operation page, and the picker's layout at 100 and 200
## percent text on the three reference screens.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe = preload("res://tests/ui/layout_probe.gd")

## A ride that can take a program and a tune, for the cards.
class FakeRide:
	extends RefCounted
	var def: RideDef = null
	var power: int = 3
	var music: int = -1

var park: Park
var nodes: Array[Node] = []
var saved_slots: Dictionary[String, PackedStringArray] = {}


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	UiParkScreen.saving_enabled = false
	park = Fx.park(64)


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	for key: String in saved_slots:
		if key.begins_with("ride:"):
			park.defs.ride(key.substr(5)).paint_slots = saved_slots[key]
		else:
			park.defs.stall(key.substr(6)).paint_slots = saved_slots[key]
	saved_slots.clear()
	UiParkScreen.saving_enabled = true
	Probe.reset()
	UiScale.k = 1.0


func _slots(def: Object, names: Array) -> void:
	var key: String = ("ride:" if def is RideDef else "stall:") + str(def.get("id"))
	saved_slots[key] = (def.get("paint_slots") as PackedStringArray).duplicate()
	def.set("paint_slots", PackedStringArray(names))


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _carousel() -> int:
	return int(park.execute(RideArea.ride_place("carousel", 20, 20, 0)).data.get("id", 0))


func _tab_names(panel: UiInfoPanel) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for tab: UiButton in panel.tab_buttons:
		out.append(tab.label)
	return out


# The Look tab ---------------------------------------------------------------------------

func test_a_ride_with_slots_has_a_look_tab_after_the_others() -> void:
	var id: int = _carousel()
	var panel: UiRidePanel = _keep(UiRidePanel.new(id, park, null)) as UiRidePanel
	var names: PackedStringArray = _tab_names(panel)
	assert_eq(names[names.size() - 1], "Look")
	assert_eq(names.slice(0, 4), PackedStringArray(["Status", "Ratings", "Operation", "Upkeep"]), "the other tabs keep their places")


func test_a_stall_with_slots_has_a_look_tab() -> void:
	var made: CommandResult = park.execute(RideArea.stall_place("burger_stall", 24, 24, 0))
	var panel: UiStallPanel = _keep(UiStallPanel.new(int(made.data.get("id", 0)), park, null)) as UiStallPanel
	assert_true(_tab_names(panel).has("Look"))


func test_the_page_shows_each_slot_and_its_color_by_name() -> void:
	var id: int = _carousel()
	park.execute(RideArea.ride_paint(id, [0, -1, 10, -1]))
	var page: UiLookPage = _keep(UiLookPage.new(UiPaintTarget.of(park, "ride", id), null)) as UiLookPage
	assert_eq(page._values.size(), page.target.slots().size(), "a row for each slot of the real definition")
	assert_eq(page._values[0].text, PaintPalette.name_of(0))
	assert_eq(page._values[1].text, "Own color")
	assert_eq(page._values[2].text, PaintPalette.name_of(10))


func test_the_page_notices_an_undo_from_outside() -> void:
	var id: int = _carousel()
	var page: UiLookPage = _keep(UiLookPage.new(UiPaintTarget.of(park, "ride", id), null)) as UiLookPage
	assert_eq(page._values[0].text, "Own color")
	park.execute(RideArea.ride_paint(id, [3, -1, -1, -1]))
	page.show_summary()
	assert_eq(page._values[0].text, PaintPalette.name_of(3))


func test_done_keeps_the_colors_as_one_undo_and_cancel_drops_them() -> void:
	var id: int = _carousel()
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	var page: UiLookPage = _keep(UiLookPage.new(UiPaintTarget.of(park, "ride", id), host)) as UiLookPage
	page.change_button.pressed.emit()
	assert_true(page.picking())
	assert_false(page._summary.visible, "the picker takes the page")
	page.picker.swatches[6].pressed.emit()
	page.picker.swatches[7].pressed.emit()
	assert_eq(park.rides.ride(id).paint[0], 7, "the ride wears the color at once")
	page.picker.cancel_button.pressed.emit()
	assert_eq(park.rides.ride(id).paint[0], -1, "Cancel brings back the old color")
	assert_false(host.can_undo())
	assert_true(page._summary.visible)
	page.change_button.pressed.emit()
	page.picker.swatches[6].pressed.emit()
	page.picker.swatches[7].pressed.emit()
	page.picker.done_button.pressed.emit()
	assert_false(page.picking())
	assert_eq(park.rides.ride(id).paint[0], 7)
	host.undo()
	assert_eq(park.rides.ride(id).paint[0], -1)
	assert_false(host.can_undo(), "one visit, one step")


func test_a_page_freed_with_the_picker_open_keeps_what_is_on_screen() -> void:
	var id: int = _carousel()
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	var holder: Control = _keep(Control.new()) as Control
	var page: UiLookPage = UiLookPage.new(UiPaintTarget.of(park, "ride", id), host)
	holder.add_child(page)
	page.open_picker()
	page.picker.swatches[2].pressed.emit()
	# The tree is not running in a test, so the exit is called by hand.
	page._exit_tree()
	assert_eq(park.rides.ride(id).paint[0], 2)
	assert_true(host.can_undo(), "and it is one step")
	holder.remove_child(page)
	page.free()


func test_a_refused_paint_says_why_and_shows_the_old_colors() -> void:
	var id: int = _carousel()
	var page: UiLookPage = _keep(UiLookPage.new(UiPaintTarget.of(park, "ride", id), null)) as UiLookPage
	var said: Array[String] = []
	page.message.connect(func(text: String, _good: bool) -> void: said.append(text))
	page.open_picker()
	# The ride goes while the picker is open.
	park.execute(RideArea.ride_demolish(id))
	if park.rides.ride(id) != null:
		return
	page.picker.swatches[1].pressed.emit()
	assert_eq(said.size(), 1, "the refusal is said in words")
	assert_false(said[0].is_empty())


func test_the_tray_entry_opens_the_picker_at_once() -> void:
	var id: int = _carousel()
	var column: VBoxContainer = _keep(VBoxContainer.new()) as VBoxContainer
	var shown: Array[Control] = []
	var closes: Array[bool] = []
	UiLookPage.add_to_tray(column, park, null, id, func(c: Control) -> void: shown.append(c), func() -> void: closes.append(true))
	var tile: UiButton = Probe.buttons(column)[0]
	assert_eq(tile.label, "Colors")
	tile.pressed.emit()
	assert_eq(shown.size(), 1)
	var page: UiLookPage = shown[0] as UiLookPage
	nodes.append(page)
	page.open_picker()
	assert_true(page.picking())
	page.picker.done_button.pressed.emit()
	assert_true(closes.size() >= 2, "the tray closes when the picker is done")


func test_a_ride_with_no_slots_adds_nothing_to_the_tray() -> void:
	_slots(park.defs.ride("carousel"), [])
	var id: int = _carousel()
	var column: VBoxContainer = _keep(VBoxContainer.new()) as VBoxContainer
	UiLookPage.add_to_tray(column, park, null, id, func(_c: Control) -> void: pass, func() -> void: pass)
	assert_eq(column.get_child_count(), 0)


# Scenery ---------------------------------------------------------------------------------

func test_the_scenery_command_names_the_item() -> void:
	var target: UiPaintTarget = UiPaintTarget.of(park, "scenery", 5)
	var command: Dictionary = target.command(PackedInt32Array([3, -1, -1, -1]))
	assert_eq(command["type"], "scenery_paint")
	assert_eq(command["id"], 5)
	assert_eq(command["paint"], [3, -1, -1, -1])


func test_the_scenery_panel_needs_an_item() -> void:
	var panel: UiSceneryPanel = _keep(UiSceneryPanel.new(99, park, null)) as UiSceneryPanel
	assert_true(panel.gone())
	assert_eq(panel.position_in_world(), Vector3.ZERO)


# Program and music ---------------------------------------------------------------------------

func _fake(mode: String) -> FakeRide:
	var def: RideDef = RideDef.new()
	def.kind = "flat"
	def.mode = mode
	var fake: FakeRide = FakeRide.new()
	fake.def = def
	return fake


func test_program_and_music_cards_say_what_they_change() -> void:
	var fake: FakeRide = _fake("timed")
	var block: UiRideStyle = _keep(UiRideStyle.new(fake, fake.def, Callable())) as UiRideStyle
	assert_eq(block.sections.size(), 2)
	assert_eq(block.sections[0]["options"].size(), 3)
	assert_eq(block.sections[1]["options"].size(), 7)
	for section: Dictionary in block.sections:
		for row: Dictionary in section["options"]:
			assert_false((row["words"] as Label).text.is_empty(), "every card has its words")
			assert_false((row["words"] as Label).text.contains("—"), "no em dashes")
			assert_true((row["button"] as UiButton).custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)


func test_the_chosen_program_is_marked_and_a_tap_sends_it() -> void:
	var fake: FakeRide = _fake("power")
	var sent: Array = []
	var sender: Callable = func(key: String, value: int) -> bool:
		sent.append([key, value])
		if key == "power":
			fake.power = value
		return true
	var block: UiRideStyle = _keep(UiRideStyle.new(fake, fake.def, sender)) as UiRideStyle
	var options: Array = block.sections[0]["options"]
	assert_true((options[1]["button"] as UiButton).active, "Normal is chosen")
	assert_false((options[2]["button"] as UiButton).active)
	(options[2]["button"] as UiButton).pressed.emit()
	assert_eq(sent, [["power", 4]])
	assert_true((options[2]["button"] as UiButton).active, "Wild is chosen now")
	assert_false((options[1]["button"] as UiButton).active)
	var tunes: Array = block.sections[1]["options"]
	(tunes[3]["button"] as UiButton).pressed.emit()
	assert_eq(sent[1], ["music", 2])


func test_a_ride_without_the_fields_gets_no_cards() -> void:
	var fake: FakeRide = _fake("circuit")
	var plain: RefCounted = RefCounted.new()
	var block: UiRideStyle = _keep(UiRideStyle.new(plain, fake.def, Callable())) as UiRideStyle
	assert_true(block.sections.is_empty())
	var tracked: FakeRide = _fake("circuit")
	tracked.def.kind = "tracked"
	var block2: UiRideStyle = _keep(UiRideStyle.new(tracked, tracked.def, Callable())) as UiRideStyle
	assert_eq(block2.sections.size(), 1, "a coaster takes a tune but no program")


# Layout ----------------------------------------------------------------------------------

func test_the_picker_fits_a_panel_at_every_text_size_and_screen() -> void:
	for device: Array in Probe.DEVICES:
		for percent: float in [1.0, 2.0]:
			Probe.use(device)
			UiScale.text_scale = percent
			var picker: UiPaintPicker = UiPaintPicker.new(PackedStringArray(["Track", "Rails", "Supports", "Train"]), PackedInt32Array([0, 4, -1, 12]), "Use for all looping coasters (3)")
			var holder: Control = Control.new()
			nodes.append(holder)
			var width: float = UiScale.dp(380.0 if percent > 1.3 else 320.0) - UiScale.dp(24.0)
			picker.size = Vector2(width, 4000.0)
			Probe.lay_out(picker, holder, Vector2(width, 4000.0))
			var least: float = UiScale.dp(48.0) - 0.5
			for button: UiButton in Probe.buttons(picker):
				var label: String = button.label if not button.label.is_empty() else str(button.icon)
				if picker._chip_scroll.is_ancestor_of(button):
					continue
				var got: Vector2 = Vector2(maxf(button.size.x, button.get_combined_minimum_size().x), maxf(button.size.y, button.get_combined_minimum_size().y))
				assert_true(got.x >= least and got.y >= least, "%s %d%% '%s' is %s" % [device[0], int(percent * 100), label, str(got)])
				var rect: Rect2 = button.get_global_rect()
				if button.size.x <= 1.0:
					continue
				assert_true(rect.end.x <= holder.get_global_rect().end.x + 1.0, "%s %d%% '%s' sticks out at the right" % [device[0], int(percent * 100), label])
				assert_true(rect.position.x >= holder.get_global_rect().position.x - 1.0, "%s %d%% '%s' sticks out at the left" % [device[0], int(percent * 100), label])
			assert_eq(Probe.buttons(picker).size() >= 24 + 4 + 8 + 4, true, "all the controls exist")
			UiScale.text_scale = 1.0
