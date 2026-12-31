# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## ToolHost: who owns each gesture, selection by tap, undo, keys.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Ev: GDScript = preload("res://tests/tools/fakes/events.gd")

var rig: Variant
var host: ToolHost


func before_each() -> void:
	rig = Rig.new()
	host = rig.host


func after_each() -> void:
	rig.free_all()


func test_tap_with_no_tool_picks_what_is_there() -> void:
	rig.view.things[Vector2i(3, 3)] = {"kind": "stall", "id": 12}
	rig.view.things[Vector2i(5, 5)] = {"kind": "track", "id": 40, "segment": 3}
	rig.tap(Vector2i(3, 3))
	rig.tap(Vector2i(5, 5))
	rig.tap(Vector2i(7, 7))
	assert_eq(rig.picks, [["stall", 12], ["ride", 40], ["", 0]], "track picks its ride; empty ground closes the panel")


func test_one_finger_drag_pans_with_no_tool() -> void:
	host.follow = true
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)], false)
	assert_near(rig.cam.panned.x, 80.0, 0.01, "the ground under the finger stays under it")
	assert_false(host.follow, "a pan turns follow off")
	assert_eq(rig.picks.size(), 0, "a pan never selects")


func test_fast_release_flings_and_stops_in_400_ms() -> void:
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)])
	var after_release: float = rig.cam.panned.x
	rig.advance(16)
	rig.advance(16)
	assert_true(rig.cam.panned.x > after_release, "keeps gliding")
	for i: int in 40:
		rig.advance(16)
	var stopped: float = rig.cam.panned.x
	rig.advance(16)
	assert_eq(rig.cam.panned.x, stopped, "stopped")


func test_reduce_motion_has_no_fling() -> void:
	host.reduce_motion = true
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)])
	var after_release: float = rig.cam.panned.x
	rig.advance(16)
	assert_eq(rig.cam.panned.x, after_release)


func test_pinch_zooms_and_keeps_follow() -> void:
	host.follow = true
	host.handle_input(Ev.touch(0, Vector2(100, 300), true))
	host.handle_input(Ev.touch(1, Vector2(200, 300), true))
	host.handle_input(Ev.drag(1, Vector2(300, 300)))
	assert_near(rig.cam.zoom, 2.0, 0.001)


func test_twist_turns_the_view() -> void:
	host.handle_input(Ev.touch(0, Vector2(300, 300), true))
	host.handle_input(Ev.touch(1, Vector2(400, 300), true))
	for deg: int in range(5, 50, 5):
		var a: float = deg_to_rad(deg)
		host.handle_input(Ev.drag(1, Vector2(300, 300) + Vector2(cos(a), sin(a)) * 100.0))
	assert_eq(rig.cam.quarter, 1)


func test_wheel_zooms_about_the_cursor() -> void:
	host.handle_input(Ev.button(MOUSE_BUTTON_WHEEL_UP, Vector2(33, 44), true))
	assert_near(rig.cam.zoom, 1.2, 0.0001)
	assert_eq(rig.cam.zoom_anchor, Vector2(33, 44))


func test_paint_tool_takes_one_finger_and_two_fingers_pan() -> void:
	host.start_path(false, "paved")
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)], false)
	assert_eq(rig.cam.pan_calls, 0, "one finger paints in a paint tool")
	# A second finger: the stroke is dropped and the fingers move the view.
	host.handle_input(Ev.touch(1, Vector2(400, 400), true))
	host.handle_input(Ev.drag(1, Vector2(440, 400)))
	host.handle_input(Ev.drag(0, rig.at(Vector2i(4, 2)) + Vector2(40, 0)))
	host.handle_input(Ev.touch(1, Vector2(440, 400), false))
	host.handle_input(Ev.touch(0, rig.at(Vector2i(4, 2)), false))
	assert_true(rig.cam.pan_calls > 0)
	assert_eq(rig.park.commands_of("path_place").size(), 0, "a dropped stroke builds nothing")


func test_undo_runs_the_inverse_and_says_so() -> void:
	host.start_path(false, "paved")
	rig.drag([Vector2i(2, 2), Vector2i(3, 2)])
	assert_true(host.can_undo())
	assert_eq(host.undo_text(), "Undo: Path, 2 tiles (refund $1)")
	host.undo()
	assert_eq(rig.park.commands_of("undo").size(), 1)
	assert_false(host.can_undo())
	assert_eq(rig.notices[rig.notices.size() - 1], "Undone: Path, 2 tiles. Refunded $1.")
	host.undo()
	assert_eq(rig.notices[rig.notices.size() - 1], "Nothing to undo.")


func test_blocked_undo_keeps_the_entry_and_gives_the_reason() -> void:
	host.start_path(false, "paved")
	rig.tap(Vector2i(2, 2))
	rig.park.block_undo = true
	host.undo()
	assert_true(host.can_undo(), "still there")
	assert_eq(rig.notices[rig.notices.size() - 1], "Can't undo: Guests have used it since, so it stays.")


func test_undo_stack_holds_30() -> void:
	host.start_path(false, "paved")
	for i: int in 35:
		rig.tap(Vector2i(i % 30, int(i / 30.0) + 1))
	var undone: int = 0
	while host.can_undo() and undone < 40:
		host.undo()
		undone += 1
	assert_eq(undone, 30)


func test_right_click_cancels_then_closes_the_tool() -> void:
	host.start_demolish()
	rig.view.things[Vector2i(3, 3)] = {"kind": "path", "id": 9}
	rig.tap(Vector2i(3, 3))
	assert_eq(host.demolisher.marks.size(), 1)
	host.handle_input(Ev.button(MOUSE_BUTTON_RIGHT, Vector2(5, 5), true))
	host.handle_input(Ev.button(MOUSE_BUTTON_RIGHT, Vector2(5, 5), false))
	assert_eq(host.tool_name(), "demolish", "first right click drops the marks")
	assert_eq(host.demolisher.marks.size(), 0)
	host.handle_input(Ev.button(MOUSE_BUTTON_RIGHT, Vector2(5, 5), true))
	host.handle_input(Ev.button(MOUSE_BUTTON_RIGHT, Vector2(5, 5), false))
	assert_eq(host.tool_name(), "", "second one closes the tool")


func test_ctrl_z_undoes_and_arrows_pan() -> void:
	host.start_path(false, "paved")
	rig.tap(Vector2i(2, 2))
	rig.key(KEY_Z, true, true)
	assert_eq(rig.park.commands_of("undo").size(), 1)
	rig.key(KEY_UP)
	rig.advance(100)
	rig.advance(100)
	rig.key(KEY_UP, false)
	assert_true(rig.cam.panned.y > 0.0, "up shows more of what is above")
	var held: float = rig.cam.panned.y
	rig.advance(100)
	assert_eq(rig.cam.panned.y, held, "stops on release")


func test_other_keys_go_to_the_ui() -> void:
	var actions: PackedStringArray = PackedStringArray()
	host.action_key.connect(func(a: String) -> void: actions.append(a))
	rig.key(KEY_P)
	rig.key(KEY_F3)
	rig.key(KEY_ESCAPE)
	assert_eq(actions, PackedStringArray(["pause", "paths", "back"]))


func test_window_resize_cancels_a_stroke() -> void:
	host.start_path(false, "paved")
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)], false)
	host._on_resized()
	host.handle_input(Ev.touch(0, rig.at(Vector2i(4, 2)), false))
	assert_eq(rig.park.commands_of("path_place").size(), 0)


func test_edge_push_pans_during_a_paint_drag() -> void:
	host.start_path(false, "paved")
	rig.drag([Vector2i(10, 5), Vector2i(12, 5), Vector2i(15, 5)], false)
	# Tile 15 is at x 620, within 48 dp of the free view's right edge at 640.
	var before: float = rig.cam.panned.x
	rig.advance(100)
	assert_true(rig.cam.panned.x < before, "the view slides toward the right edge")


## A queue begun right by the edge (an entrance at the screen's side) must
## not slide the view while the finger rests there: the stroke would run on
## by itself. Once the finger has left the edge and comes back, it pushes.
func test_a_stroke_begun_by_the_edge_does_not_push_until_it_leaves_it() -> void:
	host.start_path(false, "paved")
	rig.drag([Vector2i(15, 5), Vector2i(15, 6), Vector2i(15, 7)], false)
	var before: float = rig.cam.panned.x
	rig.advance(300)
	assert_eq(rig.cam.panned.x, before, "no push while it never left the edge")
	host.handle_input(Ev.drag(0, rig.at(Vector2i(10, 7))))
	rig.advance(30)
	host.handle_input(Ev.drag(0, rig.at(Vector2i(15, 7))))
	rig.advance(100)
	assert_true(rig.cam.panned.x < before, "back at the edge, it pushes")


func test_follow_moves_the_camera_to_the_free_view_middle() -> void:
	host.set_free_view(Rect2(200, 0, 400, 400))
	host.follow = true
	host.follow_to(Vector3(40, 0, 40))
	var got: Vector3 = rig.cam.focused[rig.cam.focused.size() - 1]
	# Screen middle (960, 540) against free view middle (400, 200), 40 px a tile.
	assert_near(got.x, 40.0 + (960.0 - 400.0) / 10.0, 0.001)
	assert_near(got.z, 40.0 + (540.0 - 200.0) / 10.0, 0.001)


## Review M3: release events may never come after the window loses focus.
func test_losing_focus_drops_a_stroke_and_a_held_pan_key() -> void:
	host.start_path(false, "paved")
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)], false)
	rig.key(KEY_UP)
	rig.advance(100)
	host.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var held: float = rig.cam.panned.y
	rig.advance(100)
	rig.advance(100)
	assert_eq(rig.cam.panned.y, held, "the pan stops without a key release")
	host.handle_input(Ev.touch(0, rig.at(Vector2i(4, 2)), false))
	assert_eq(rig.park.commands_of("path_place").size(), 0, "the stroke was dropped, not built")
	# A new touch works at once: the recognizer is not waiting for old fingers.
	rig.tap(Vector2i(6, 6))
	assert_eq(rig.park.commands_of("path_place").size(), 1)


func test_pausing_the_app_stops_a_fling() -> void:
	host.handle_input(Ev.touch(0, Vector2(100, 100), true))
	rig.advance(16)
	host.handle_input(Ev.drag(0, Vector2(200, 100)))
	rig.advance(16)
	host.handle_input(Ev.drag(0, Vector2(300, 100)))
	host.handle_input(Ev.touch(0, Vector2(300, 100), false))
	assert_true(host._fling_ms > 0.0, "a fling started")
	host.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var after: float = rig.cam.panned.x
	rig.advance(100)
	assert_eq(rig.cam.panned.x, after)


## Review L1: a thing removed since can't block every older undo.
func test_an_undo_whose_thing_is_gone_is_skipped() -> void:
	host.start_path(false, "paved")
	rig.tap(Vector2i(2, 2))
	rig.tap(Vector2i(5, 5))
	var newest: Array[Dictionary] = rig.park.commands_of("path_place")
	rig.park.gone_ids.append(rig.park.next_id - 2)
	assert_true(host.undo_text().ends_with("Undo skips it."), host.undo_text())
	host.undo()
	assert_true(rig.notices[rig.notices.size() - 1].ends_with("Undo now goes to the change before it."))
	assert_eq(rig.park.commands_of("undo").size(), 0, "nothing ran")
	assert_true(host.can_undo(), "the older change is next")
	host.undo()
	assert_eq(rig.park.commands_of("undo").size(), 1)
	assert_eq(newest.size(), 2)


## Review L1: a batch is undone as a whole or not at all.
func test_a_batch_undo_checks_every_command_first() -> void:
	var list: Array[Dictionary] = [WorldArea.scenery_remove(1), WorldArea.scenery_remove(2), WorldArea.scenery_remove(3)]
	host.run_many(list, "Three trees")
	var first_id: int = rig.park.next_id - 3
	rig.park.refused_types.append("undo")
	host.undo()
	assert_eq(rig.park.commands_of("undo").size(), 0, "a refusal anywhere runs none")
	assert_true(host.can_undo())
	rig.park.refused_types.clear()
	# The second one passes its check but fails when run: the first is put back.
	rig.park.fail_run_ids.append(first_id + 1)
	host.undo()
	assert_eq(rig.park.commands_of("undo").size(), 1)
	assert_eq(rig.park.commands_of("redo").size(), 1, "rolled back")
	assert_true(host.can_undo(), "kept, since nothing changed")
	rig.park.fail_run_ids.clear()
	host.undo()
	assert_eq(rig.park.commands_of("undo").size(), 4)
	assert_false(host.can_undo())
