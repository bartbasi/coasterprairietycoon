# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guests at the start in the scenario editor's Park start sheet: a count and the
## share that start lost, each change one editor_guests command.

var defs: DefLibrary
var park: Park
var box: VBoxContainer
var sent: Array[Dictionary] = []


func before_each() -> void:
	defs = DefLoader.new().load_all()
	park = UiEditorStart.new_session(defs, 32, 5)
	box = VBoxContainer.new()
	sent.clear()
	UiEditorStartTab.build_guests(box, park, func(command: Dictionary) -> bool:
		sent.append(command)
		return park.execute(command).ok)


func after_each() -> void:
	box.free()


func _steppers() -> Array[UiStepper]:
	var out: Array[UiStepper] = []
	for child: Node in box.get_children():
		if child is UiStepper:
			out.append(child as UiStepper)
	return out


func test_a_new_scenario_starts_with_no_guests_and_the_share_is_off() -> void:
	var steppers: Array[UiStepper] = _steppers()
	assert_eq(steppers.size(), 2, "a count and a share")
	assert_eq(park.scenario.draft.guest_count, 0)
	assert_eq(steppers[0]._shown.text, "No guests")
	assert_true(steppers[1]._minus.disabled and steppers[1]._plus.disabled, "the share means nothing without guests")


func test_the_count_sends_the_guests_command_and_wakes_the_share() -> void:
	var steppers: Array[UiStepper] = _steppers()
	steppers[0]._nudge(1)
	assert_eq(sent.size(), 1)
	assert_eq(sent[0], ScenarioEditArea.guests(10, 0, park.scenario.draft.guest_seed))
	assert_eq(park.scenario.draft.guest_count, 10)
	assert_eq(steppers[0]._shown.text, "10 guests")
	assert_false(steppers[1]._plus.disabled, "the share can move now")
	steppers[1]._nudge(2)
	assert_eq(park.scenario.draft.guest_lost, 25)
	assert_eq(park.scenario.draft.guest_count, 10, "the count is kept")
	assert_eq(steppers[1]._shown.text, "25% start lost")


func test_the_count_stops_at_the_most_the_game_takes() -> void:
	var steppers: Array[UiStepper] = _steppers()
	for i: int in 30:
		steppers[0]._nudge(1)
	assert_eq(park.scenario.draft.guest_count, StartingPark.MAX_START_GUESTS)
	assert_true(steppers[0]._plus.disabled)
	for i: int in 30:
		steppers[0]._nudge(-1)
	assert_eq(park.scenario.draft.guest_count, 0)
	assert_eq(park.scenario.draft.guest_lost, 0)


func test_the_sheet_shows_what_the_scenario_already_has() -> void:
	park.execute(ScenarioEditArea.guests(200, 50, 9))
	box.free()
	box = VBoxContainer.new()
	UiEditorStartTab.build_guests(box, park, func(_command: Dictionary) -> bool: return true)
	var steppers: Array[UiStepper] = _steppers()
	assert_eq(steppers[0]._shown.text, "200 guests")
	assert_eq(steppers[1]._shown.text, "50% start lost")
	assert_false(steppers[1]._plus.disabled)
