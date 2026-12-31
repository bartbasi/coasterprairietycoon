# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Undo buttons tell the truth. When a press would only be refused, the
## button looks quiet (disabled) and a press says in one short sentence what to
## do. When the cause is gone it is a normal button again. The answer is worked
## out again only when the undo stack, the builder's ride or a ride's state
## changed.

const Cases: GDScript = preload("res://tests/ui/engineer_cases.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var nodes: Array[Node] = []
var park: Park
var ride: Ride
var screen: UiParkScreen
var said: Array[String] = []


func before_each() -> void:
	UiEngineerDesk.reset()
	UiTestCard.forget_engineered()
	UiParkScreen.saving_enabled = false
	UiScale.touch_override = 1
	UiScale.k = 2.0
	said.clear()
	UiButton.hint_sink = func(text: String) -> void: said.append(text)


func after_each() -> void:
	UiButton.hint_sink = Callable()
	UiEngineerDesk.reset()
	UiTestCard.forget_engineered()
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiScale.touch_override = -1
	UiScale.k = 1.0


func _open() -> void:
	var case: Array = Cases.curve_case()
	park = case[0]
	ride = case[1]
	screen = UiParkScreen.new()
	nodes.append(screen)
	assert_eq(screen.start_test(park.defs, null, park), "")
	screen.set_speed(0)
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen.track_panel.rebuild(UiScale.Form.COMPACT, false, Rect2(0.0, 0.0, 960.0, 540.0))
	# The screen sets its own hint line: listen after it.
	UiButton.hint_sink = func(text: String) -> void: said.append(text)


func _hud_undo() -> UiButton:
	screen._refresh()
	return screen.hud.buttons[&"undo"] as UiButton


## A finger down and up on the button, as a tap.
func _press(button: UiButton) -> void:
	button.size = Vector2(96.0, 96.0)
	button._down = true
	button._release(Vector2(10.0, 10.0))


func _finish_test() -> void:
	var guard: int = 0
	while ride.state == Ride.State.TESTING and guard < 20 * 900:
		park.tick()
		guard += 1


func test_nothing_to_undo_is_quiet_and_says_so() -> void:
	_open()
	var undo: UiButton = _hud_undo()
	assert_true(undo.disabled)
	assert_eq(undo.reason, "Nothing to undo.")
	_press(undo)
	assert_eq(said, ["Nothing to undo."])


func test_a_running_test_makes_undo_quiet_and_a_press_says_what_to_do() -> void:
	_open()
	UiEngineerDesk.work(park, ride.id, true)
	screen.engineer_fix(ride.id)
	assert_eq(ride.state, Ride.State.TESTING)
	var undo: UiButton = _hud_undo()
	assert_true(undo.disabled, "it would only be refused")
	assert_eq(undo.reason, "Stop the test first, then undo.")
	_press(undo)
	assert_eq(said, ["Stop the test first, then undo."], "a press still reacts")
	# The test ends: a normal button again.
	_finish_test()
	assert_ne(ride.state, Ride.State.TESTING)
	undo = _hud_undo()
	assert_false(undo.disabled, "back to life")
	var with_job: Dictionary = ride.track.to_dict()
	_press(undo)
	assert_ne(ride.track.to_dict(), with_job, "the press undoes the job")


func test_an_open_ride_asks_to_be_closed() -> void:
	_open()
	UiEngineerDesk.work(park, ride.id, true)
	screen.engineer_fix(ride.id)
	_finish_test()
	ride.state = Ride.State.OPEN
	var undo: UiButton = _hud_undo()
	assert_true(undo.disabled)
	assert_eq(undo.reason, "Close the ride first, then undo.")
	ride.state = Ride.State.CLOSED
	assert_false(_hud_undo().disabled, "closed again")


func test_a_change_on_another_ride_makes_the_builders_undo_quiet() -> void:
	_open()
	UiEngineerDesk.work(park, ride.id, true)
	screen.engineer_fix(ride.id)
	_finish_test()
	# Something elsewhere in the park is now the newest change.
	assert_true(screen.tools.run(WorldArea.path_place([[3, 3, 0, -1]], PathNode.KIND_PATH, "paved"), "Path", 0).ok)
	screen.tools.edit_track(ride.id)
	var panel: UiTrackPanel = screen.track_panel
	panel.refresh()
	var undo: UiButton = panel.controls[&"undo"] as UiButton
	assert_true(undo.disabled)
	assert_eq(undo.reason, UiUndoState.OTHER_RIDE)
	_press(undo)
	assert_eq(said, [UiUndoState.OTHER_RIDE])
	# Closing the builder frees it again.
	screen.tools.close_tool()
	assert_false(_hud_undo().disabled)


func test_the_builders_undo_is_quiet_while_a_test_runs_too() -> void:
	_open()
	UiEngineerDesk.work(park, ride.id, true)
	screen.engineer_fix(ride.id)
	assert_eq(ride.state, Ride.State.TESTING)
	screen.tools.edit_track(ride.id)
	var panel: UiTrackPanel = screen.track_panel
	panel.refresh()
	var undo: UiButton = panel.controls[&"undo"] as UiButton
	assert_true(undo.disabled)
	assert_eq(undo.reason, UiUndoState.STOP_TEST)
	_finish_test()
	panel.refresh()
	assert_false(undo.disabled)


func test_the_answer_is_worked_out_only_when_something_changed() -> void:
	_open()
	var state: UiUndoState = UiUndoState.new()
	state.state(screen.tools, park)
	var first: int = state.looked
	for i: int in 20:
		state.state(screen.tools, park)
	assert_eq(state.looked, first, "nothing changed")
	UiEngineerDesk.work(park, ride.id, true)
	screen.engineer_fix(ride.id)
	state.state(screen.tools, park)
	var after_job: int = state.looked
	assert_true(after_job > first, "the stack and the ride state changed")
	for i: int in 20:
		state.state(screen.tools, park)
	assert_eq(state.looked, after_job)
	_finish_test()
	state.state(screen.tools, park)
	assert_true(state.looked > after_job, "the ride's state changed")


func test_undo_wakes_up_when_the_money_is_there_again() -> void:
	_open()
	assert_true(screen.tools.run(WorldArea.path_place([[3, 3, 0, -1]], PathNode.KIND_PATH, "paved"), "Path", 0).ok)
	var node: int = park.world.paths.nodes_at(Vector2i(3, 3))[0].id
	assert_true(screen.tools.run(WorldArea.path_remove([node]), "Path removed", 0).ok)
	var need: int = screen.tools._undo_need(screen.tools._undo[screen.tools._undo.size() - 1])
	assert_true(park.finance.enabled and need > 0, "undoing this costs its refund again")
	assert_false(_hud_undo().disabled, "enough cash")
	# Spent on something that can't be undone, then a ride changes state.
	var all: int = park.finance.cash
	park.finance.cash = need - 1
	ride.state = Ride.State.OPEN
	assert_true(_hud_undo().disabled, "not enough")
	assert_true(_hud_undo().reason.contains("costs"), _hud_undo().reason)
	# Money comes in and nothing else happens.
	park.finance.cash = all
	assert_false(_hud_undo().disabled, "enough again, and the button knows")
	var looked: int = screen._undo_state.looked
	_hud_undo()
	assert_eq(screen._undo_state.looked, looked, "no new work while nothing changes")
