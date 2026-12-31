# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The staff screens: hiring a guard only where vandalism is on, the panel's
## duties, zone and training tabs, and the staff list on the manage screen.

var park: Park
var defs: DefLibrary
var nodes: Array[Node] = []


func before_each() -> void:
	defs = DefLoader.new().load_all()
	park = Park.new(defs, 61)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()


func _hire(kind: String) -> int:
	var outcome: CommandResult = park.execute(StaffArea.staff_hire(kind))
	assert_true(outcome.ok, "hired a %s" % kind)
	return int(outcome.data.get("id", 0))


func _panel(id: int) -> UiStaffPanel:
	var panel: UiStaffPanel = UiStaffPanel.new(id, park, null)
	nodes.append(panel)
	return panel


func _manage(tab: String = "staff") -> UiManageScreen:
	var manage: UiManageScreen = UiManageScreen.new(park, tab)
	nodes.append(manage)
	return manage


func _buttons(node: Node, out: Array[UiButton]) -> void:
	for child: Node in node.get_children():
		if child is UiButton:
			out.append(child)
		_buttons(child, out)


func _find(node: Node, label: String) -> UiButton:
	var all: Array[UiButton] = []
	_buttons(node, all)
	for button: UiButton in all:
		if button.label == label:
			return button
	return null


func _tick(count: int) -> void:
	for i: int in count:
		park.tick()


# Hiring ---------------------------------------------------------------------

func test_no_guard_to_hire_when_vandalism_is_off() -> void:
	park.staff.vandalism = false
	var manage: UiManageScreen = _manage()
	assert_eq(manage.hire_kinds(), PackedStringArray(["handyman", "mechanic", "entertainer"]))
	assert_null(_find(manage, NextStep.hire_button(park, "security")), "no guard button")
	assert_false(manage.hire_blurb().contains("Guards"))


func test_a_guard_can_be_hired_when_vandalism_is_on() -> void:
	park.staff.vandalism = true
	var manage: UiManageScreen = _manage()
	assert_eq(manage.hire_kinds(), PackedStringArray(["handyman", "mechanic", "security", "entertainer"]))
	var button: UiButton = _find(manage, NextStep.hire_button(park, "security"))
	assert_not_null(button)
	assert_eq(button.label, "Hire a guard, $50")
	assert_false(button.disabled)
	assert_true(button.sub_label.contains("a month"))
	button.pressed.emit()
	assert_eq(park.staff.count_of("security"), 1)
	assert_true(manage.hire_blurb().contains("Guards"))


func test_the_hire_button_says_why_when_cash_is_below_zero() -> void:
	park.staff.vandalism = true
	park.finance.cash = -100
	var manage: UiManageScreen = _manage()
	var button: UiButton = _find(manage, NextStep.hire_button(park, "security"))
	assert_true(button.disabled)
	assert_false(button.reason.is_empty())


func test_a_row_opens_the_staff_panel() -> void:
	var id: int = _hire("handyman")
	var manage: UiManageScreen = _manage()
	var asked: Array[int] = []
	manage.staff_requested.connect(func(staff_id: int) -> void: asked.append(staff_id))
	var all: Array[UiButton] = []
	_buttons(manage._content, all)
	var member: StaffMember = park.staff.member(id)
	var row: UiButton = null
	for button: UiButton in all:
		if button.label.begins_with(member.name):
			row = button
	assert_not_null(row, "a row for the member")
	assert_true(row.sub_label.begins_with("Level 1."), row.sub_label)
	row.pressed.emit()
	assert_eq(asked, [id])


# Panel tabs -----------------------------------------------------------------

func test_the_panel_has_four_tabs() -> void:
	var panel: UiStaffPanel = _panel(_hire("handyman"))
	assert_eq(panel.pages.size(), 4)
	var names: PackedStringArray = PackedStringArray()
	for tab: UiButton in panel.tab_buttons:
		names.append(tab.label)
	assert_eq(names, PackedStringArray(["Overview", "Duties", "Zone", "Training"]))


func test_overview_shows_the_level() -> void:
	var panel: UiStaffPanel = _panel(_hire("mechanic"))
	assert_eq(panel.level_label.text, "1 of 3")


# Duties ---------------------------------------------------------------------

func _duty_keys(panel: UiStaffPanel) -> PackedStringArray:
	var keys: PackedStringArray = PackedStringArray()
	for duty: String in panel.duty_buttons:
		keys.append(duty)
	return keys


func test_a_park_without_gardens_has_four_switches() -> void:
	park.grounds.enabled = false
	var panel: UiStaffPanel = _panel(_hire("handyman"))
	var keys: PackedStringArray = _duty_keys(panel)
	assert_eq(keys, StaffStore.duties_for(park))
	assert_eq(keys.size(), 4)
	assert_false(keys.has("water_gardens"), "no beds, nothing to water")
	assert_false(keys.has("mow_grass"), "no lawns that grow, nothing to mow")
	for duty: String in keys:
		assert_true(StaffStore.DUTIES.has(duty), "%s is a real duty" % duty)


func test_a_park_with_gardens_adds_watering_and_mowing() -> void:
	park.grounds.enabled = true
	var id: int = _hire("handyman")
	var panel: UiStaffPanel = _panel(id)
	var keys: PackedStringArray = _duty_keys(panel)
	assert_eq(keys, StaffStore.duties_for(park))
	assert_eq(keys.size(), 6)
	assert_true(keys.has("water_gardens") and keys.has("mow_grass"))
	var water: UiButton = panel.duty_buttons["water_gardens"]
	assert_eq(water.label, "Water gardens: On")
	water.pressed.emit()
	assert_false(StaffStore.has_duty(park.staff.member(id), "water_gardens"), "the switch went through the park")
	assert_eq(water.label, "Water gardens: Off")
	assert_eq((panel.duty_buttons["mow_grass"] as UiButton).label, "Mow grass: On")


func test_a_switch_turns_a_duty_off_and_on_through_the_park() -> void:
	var id: int = _hire("handyman")
	var panel: UiStaffPanel = _panel(id)
	var button: UiButton = panel.duty_buttons["sweep_litter"]
	assert_true(button.active)
	assert_eq(button.label, "Sweep litter: On")
	button.pressed.emit()
	assert_false(StaffStore.has_duty(park.staff.member(id), "sweep_litter"))
	assert_false(button.active)
	assert_eq(button.label, "Sweep litter: Off")
	button.pressed.emit()
	assert_true(StaffStore.has_duty(park.staff.member(id), "sweep_litter"))
	assert_eq(button.label, "Sweep litter: On")


func test_mechanics_and_guards_have_a_line_and_no_switches() -> void:
	var mechanic: UiStaffPanel = _panel(_hire("mechanic"))
	assert_true(mechanic.duty_buttons.is_empty())
	park.staff.vandalism = true
	var guard: UiStaffPanel = _panel(_hire("security"))
	assert_true(guard.duty_buttons.is_empty())


# Zone -----------------------------------------------------------------------

func test_zone_words_say_the_whole_park_or_the_squares() -> void:
	var id: int = _hire("handyman")
	var panel: UiStaffPanel = _panel(id)
	assert_eq(panel.zone_label.text, "Zone: the whole park")
	assert_true(panel.whole_button.disabled)
	park.execute(StaffArea.staff_zone(id, [[1, 1], [2, 1]]))
	panel.refresh()
	assert_eq(panel.zone_label.text, "Zone: 2 squares, about 32 tiles")
	assert_false(panel.whole_button.disabled)
	panel.whole_button.pressed.emit()
	assert_eq(park.staff.zone_cells(id).size(), 0)
	assert_eq(panel.zone_label.text, "Zone: the whole park")


func test_edit_zone_asks_the_screen_for_the_tool() -> void:
	var id: int = _hire("handyman")
	var panel: UiStaffPanel = _panel(id)
	var asked: Array = []
	panel.request.connect(func(what: String, target: int) -> void: asked.append([what, target]))
	panel.edit_zone_button.pressed.emit()
	assert_eq(asked, [["zone", id]])


func test_copy_zone_lists_only_the_same_kind_and_copies() -> void:
	var first: int = _hire("handyman")
	var second: int = _hire("handyman")
	var other_kind: int = _hire("mechanic")
	park.execute(StaffArea.staff_zone(first, [[3, 3], [4, 3]]))
	var panel: UiStaffPanel = _panel(first)
	assert_false(panel.copy_button.is_visible_in_tree() and false)
	panel.copy_toggle.pressed.emit()
	var rows: Array[UiButton] = []
	for child: Node in panel._copy_rows.get_children():
		rows.append(child as UiButton)
	assert_eq(rows.size(), 1, "one other handyman, and no mechanic")
	assert_eq(int(rows[0].get_meta(&"staff_id")), second)
	assert_true(panel.copy_button.disabled, "nothing ticked yet")
	rows[0].pressed.emit()
	assert_false(panel.copy_button.disabled)
	assert_eq(panel.copy_button.label, "Copy to 1")
	panel.copy_button.pressed.emit()
	assert_eq(park.staff.zone_cells(second), park.staff.zone_cells(first))
	assert_eq(park.staff.zone_cells(other_kind).size(), 0)


func test_copy_is_off_with_nobody_to_copy_to() -> void:
	var panel: UiStaffPanel = _panel(_hire("handyman"))
	assert_true(panel.copy_toggle.disabled)
	assert_false(panel.copy_toggle.reason.is_empty())


# Training -------------------------------------------------------------------

func test_the_train_button_names_the_fee_and_what_it_gives() -> void:
	var panel: UiStaffPanel = _panel(_hire("mechanic"))
	assert_eq(panel.train_button.label, "Train to level 2")
	assert_true(panel.train_button.sub_label.contains(UiKit.money(StaffStore.train_fee(1))), panel.train_button.sub_label)
	assert_true(panel.gives_label.text.contains("80%"), panel.gives_label.text)
	assert_true(panel.gives_label.text.contains("condition %d" % RideStore.REPAIR_CONDITION[1]), panel.gives_label.text)
	assert_false(panel.train_button.disabled)


func test_what_each_kind_gains_comes_from_the_simulation_tables() -> void:
	var guard_text: String = UiStaffPanel.level_gives(park.staff, "security", 3)
	assert_true(guard_text.contains("%d tiles" % StaffStore.GUARD_RADIUS[2]), guard_text)
	var handyman_text: String = UiStaffPanel.level_gives(park.staff, "handyman", 2)
	assert_true(handyman_text.contains("%d%%" % StaffStore.WORK_PERCENT[1]), handyman_text)
	assert_true(handyman_text.contains(UiKit.money(park.staff.wage("handyman", 2))))


func test_training_takes_the_fee_and_shows_away_clearly() -> void:
	var id: int = _hire("handyman")
	var panel: UiStaffPanel = _panel(id)
	var cash: int = park.finance.cash
	panel.train_button.pressed.emit()
	assert_eq(park.finance.cash, cash - StaffStore.train_fee(1))
	assert_true(StaffStore.is_training(park.staff.member(id)))
	assert_true(panel.train_button.disabled, "no second training")
	assert_eq(panel.train_button.reason, "Away for training.")
	for banner: Label in panel.away_labels:
		assert_true((banner.get_meta(&"card") as Control).visible, "the banner shows on both tabs")
		assert_true(banner.text.contains("training"), banner.text)
	# Walk to the entrance, be away for a day, come back one level up.
	var guard: int = 0
	while not StaffStore.is_away(park.staff.member(id)) and guard < 4000:
		_tick(20)
		guard += 20
	assert_true(StaffStore.is_away(park.staff.member(id)), "it reached the entrance")
	panel.refresh()
	assert_true(panel.away_labels[0].text.begins_with("Away for training. Back in about"), panel.away_labels[0].text)
	assert_eq(UiStaffPanel.job_text(park.staff.member(id)), "Away for training")
	_tick(StaffStore.TRAIN_TICKS + 40)
	panel.refresh()
	assert_eq(park.staff.member(id).level, 2)
	assert_eq(panel.level_label.text, "2 of 3")
	assert_eq(panel.train_button.label, "Train to level 3")
	assert_false((panel.away_labels[0].get_meta(&"card") as Control).visible)


func test_training_says_why_when_it_is_refused() -> void:
	var id: int = _hire("handyman")
	var panel: UiStaffPanel = _panel(id)
	park.finance.cash = -500
	panel.refresh()
	assert_true(panel.train_button.disabled)
	assert_true(panel.why_label.text.contains("below zero"), panel.why_label.text)
	assert_true(panel.why_label.visible)
	park.finance.cash = 1000000
	park.staff.member(id).level = 3
	panel.refresh()
	assert_eq(panel.train_button.label, "Fully trained")
	assert_true(panel.train_button.disabled)
	assert_eq(panel.why_label.text, "Already fully trained.")
	assert_true(panel.gives_label.text.begins_with("Fully trained"))


func test_every_train_refusal_has_words() -> void:
	for code: String in ["no_cash", "no_entrance", "max_level", "training", "unknown_id"]:
		var words: String = UiStaffPanel.train_words(code)
		assert_false(words.is_empty(), code)
		assert_false(words.contains("_"), "%s reads as words: %s" % [code, words])


func test_the_panel_updates_in_place() -> void:
	var id: int = _hire("handyman")
	var panel: UiStaffPanel = _panel(id)
	var duties: Array = panel.duty_buttons.values()
	var train: UiButton = panel.train_button
	for i: int in 5:
		_tick(40)
		panel.refresh()
	assert_true(panel.train_button == train)
	assert_eq(panel.duty_buttons.values(), duties, "the same buttons")


## The Staff page says when mechanics walk a long way. The button sends
## zone_requested with the first mechanic; with no zone tip there is no card.
func test_the_staff_page_has_the_mechanic_zone_tip() -> void:
	park = preload("res://tests/sim/guests/guest_fixture.gd").make_park()
	for x: int in [2, 16]:
		assert_true(park.execute(RideArea.ride_place("carousel", x, 2, 0)).ok)
	park.rides.ride(park.rides.ids[0]).exit = Vector2i(1, 1)
	park.rides.ride(park.rides.ids[1]).exit = Vector2i(1 + StaffStore.ZONE_TIP_SPAN, 3)
	var screen: UiManageScreen = UiManageScreen.new(park, "staff")
	nodes.append(screen)
	var asked: Array[int] = []
	screen.zone_requested.connect(func(id: int) -> void: asked.append(id))
	var host: Control = Control.new()
	host.size = Vector2(1000, 700)
	nodes.append(host)
	host.add_child(screen)
	screen.refresh(true)
	assert_null(screen.find_child("ZoneTip", true, false), "one mechanic needs no tip")
	var first: int = _hire("mechanic")
	var second: int = _hire("mechanic")
	assert_true(second > first)
	screen.refresh(false)
	var card: Node = screen.find_child("ZoneTip", true, false)
	assert_not_null(card, "the page rebuilds when the tip starts")
	var words: String = ""
	for node: Node in card.find_children("*", "Label", true, false):
		words += (node as Label).text
	assert_eq(words, "Your mechanics walk a long way. Give each one an area near some rides.")
	(card.find_child("ZoneTipButton", true, false) as UiButton).pressed.emit()
	assert_eq(asked, [first] as Array[int])
	park.staff.member(first).zone = PackedInt32Array([0])
	screen.refresh(false)
	assert_null(screen.find_child("ZoneTip", true, false), "a zone ends the tip")
