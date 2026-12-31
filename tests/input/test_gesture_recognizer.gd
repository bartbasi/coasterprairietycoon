# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Gesture thresholds and conflicts from UX 2.2 to 2.4.

const Ev: GDScript = preload("res://tests/tools/fakes/events.gd")

var rec: GestureRecognizer


func before_each() -> void:
	rec = GestureRecognizer.new()


func _kinds(list: Array[Gesture]) -> Array[int]:
	var out: Array[int] = []
	for g: Gesture in list:
		out.append(g.kind)
	return out


func test_short_press_is_a_tap() -> void:
	assert_eq(rec.feed(Ev.touch(0, Vector2(100, 100), true), 0).size(), 0)
	assert_eq(rec.feed(Ev.drag(0, Vector2(105, 102)), 50).size(), 0, "under 8 dp is not a drag")
	var out: Array[Gesture] = rec.feed(Ev.touch(0, Vector2(105, 102), false), 120)
	assert_eq(_kinds(out), [Gesture.Kind.TAP])
	assert_eq(out[0].pos, Vector2(100, 100), "a tap reports where it landed")


func test_long_press_fires_while_held_and_no_tap_follows() -> void:
	rec.feed(Ev.touch(0, Vector2(50, 50), true), 1000)
	assert_eq(rec.poll(1449).size(), 0)
	var out: Array[Gesture] = rec.poll(1450)
	assert_eq(_kinds(out), [Gesture.Kind.LONG_PRESS])
	assert_eq(rec.poll(1600).size(), 0, "fires once")
	assert_eq(rec.feed(Ev.touch(0, Vector2(50, 50), false), 1700).size(), 0, "release after a long press is not a tap")


func test_drag_starts_after_8_dp_and_keeps_the_first_8() -> void:
	rec.feed(Ev.touch(0, Vector2(100, 100), true), 0)
	assert_eq(rec.feed(Ev.drag(0, Vector2(107, 100)), 10).size(), 0)
	var out: Array[Gesture] = rec.feed(Ev.drag(0, Vector2(110, 100)), 20)
	assert_eq(_kinds(out), [Gesture.Kind.DRAG_START, Gesture.Kind.DRAG_MOVE])
	assert_eq(out[0].start_pos, Vector2(100, 100))
	assert_eq(out[1].delta, Vector2(10, 0), "no jump: the first move carries the whole distance")
	out = rec.feed(Ev.drag(0, Vector2(130, 100)), 30)
	assert_eq(out[0].delta, Vector2(20, 0))
	out = rec.feed(Ev.touch(0, Vector2(130, 100), false), 40)
	assert_eq(_kinds(out), [Gesture.Kind.DRAG_END])
	assert_true(out[0].velocity.x > 0.0)


func test_thresholds_scale_with_dp() -> void:
	rec.px_per_dp = 3.0
	rec.feed(Ev.touch(0, Vector2(100, 100), true), 0)
	assert_eq(rec.feed(Ev.drag(0, Vector2(120, 100)), 10).size(), 0, "20 px is under 8 dp at 3 px per dp")
	assert_eq(_kinds(rec.feed(Ev.touch(0, Vector2(120, 100), false), 20)), [Gesture.Kind.TAP])


func test_second_finger_cancels_the_drag() -> void:
	rec.feed(Ev.touch(0, Vector2(100, 100), true), 0)
	rec.feed(Ev.drag(0, Vector2(140, 100)), 10)
	var out: Array[Gesture] = rec.feed(Ev.touch(1, Vector2(300, 100), true), 400)
	assert_eq(_kinds(out), [Gesture.Kind.DRAG_CANCEL])
	# Lifting both never ends the cancelled stroke.
	assert_eq(rec.feed(Ev.touch(1, Vector2(300, 100), false), 500).size(), 0)
	assert_eq(rec.feed(Ev.touch(0, Vector2(140, 100), false), 510).size(), 0)


func test_second_finger_before_any_move_is_a_camera_gesture() -> void:
	rec.feed(Ev.touch(0, Vector2(100, 100), true), 0)
	assert_eq(rec.feed(Ev.touch(1, Vector2(200, 100), true), 50).size(), 0, "nothing was painted, so nothing to cancel")
	assert_eq(rec.feed(Ev.touch(0, Vector2(100, 100), false), 100).size(), 0, "no tap after a two finger gesture")


func test_pinch_locks_and_never_twists() -> void:
	rec.feed(Ev.touch(0, Vector2(100, 100), true), 0)
	rec.feed(Ev.touch(1, Vector2(200, 100), true), 10)
	assert_false(_kinds(rec.feed(Ev.drag(1, Vector2(220, 100)), 20)).has(Gesture.Kind.ZOOM), "under the 24 dp lock")
	var zoom: float = 1.0
	for g: Gesture in rec.feed(Ev.drag(1, Vector2(250, 100)), 30):
		assert_ne(g.kind, Gesture.Kind.TWIST)
		if g.kind == Gesture.Kind.ZOOM:
			zoom *= g.factor
	assert_near(zoom, 1.5, 0.001, "the zoom catches up with the whole spread")
	# Now turn the fingers a lot: still only zoom.
	for g: Gesture in rec.feed(Ev.drag(1, Vector2(100, 250)), 40):
		assert_ne(g.kind, Gesture.Kind.TWIST)


func test_twist_locks_and_steps_at_30_then_every_90() -> void:
	rec.feed(Ev.touch(0, Vector2(0, 0), true), 0)
	rec.feed(Ev.touch(1, Vector2(100, 0), true), 10)
	var steps: int = 0
	var zooms: int = 0
	for deg: int in range(5, 220, 5):
		var a: float = deg_to_rad(deg)
		for g: Gesture in rec.feed(Ev.drag(1, Vector2(cos(a), sin(a)) * 100.0), 20 + deg):
			if g.kind == Gesture.Kind.TWIST:
				steps += g.steps
				if deg < 30:
					fail("a step before 30 degrees at %d" % deg)
			elif g.kind == Gesture.Kind.ZOOM:
				zooms += 1
		if deg == 115:
			assert_eq(steps, 1, "one step between 30 and 120 degrees")
	assert_eq(steps, 3, "steps at 30, 120 and 210 degrees")
	assert_eq(zooms, 0, "a twist never zooms")


func test_twist_the_other_way_gives_negative_steps() -> void:
	rec.feed(Ev.touch(0, Vector2(0, 0), true), 0)
	rec.feed(Ev.touch(1, Vector2(100, 0), true), 10)
	var steps: int = 0
	for deg: int in range(5, 45, 5):
		var a: float = deg_to_rad(-deg)
		for g: Gesture in rec.feed(Ev.drag(1, Vector2(cos(a), sin(a)) * 100.0), 20 + deg):
			steps += g.steps
	assert_eq(steps, -1)


func test_two_finger_pan_moves_by_the_midpoint() -> void:
	rec.feed(Ev.touch(0, Vector2(100, 100), true), 0)
	rec.feed(Ev.touch(1, Vector2(200, 100), true), 10)
	var pan: Vector2 = Vector2.ZERO
	for x: int in range(4, 44, 4):
		for g: Gesture in rec.feed(Ev.drag(0, Vector2(100 + x, 100)), 20 + x):
			if g.kind == Gesture.Kind.PAN:
				pan += g.delta
		for g: Gesture in rec.feed(Ev.drag(1, Vector2(200 + x, 100)), 21 + x):
			if g.kind == Gesture.Kind.PAN:
				pan += g.delta
	assert_near(pan.x, 40.0, 0.01, "the whole midpoint move is panned")
	assert_near(pan.y, 0.0, 0.01)


func test_mouse_left_click_and_drag() -> void:
	var out: Array[Gesture] = rec.feed(Ev.button(MOUSE_BUTTON_LEFT, Vector2(10, 10), true), 0)
	out.append_array(rec.feed(Ev.button(MOUSE_BUTTON_LEFT, Vector2(10, 10), false), 50))
	assert_eq(_kinds(out), [Gesture.Kind.TAP])
	assert_true(out[0].mouse)
	rec.feed(Ev.button(MOUSE_BUTTON_LEFT, Vector2(10, 10), true), 100)
	out = rec.feed(Ev.motion(Vector2(40, 10), MOUSE_BUTTON_MASK_LEFT), 110)
	assert_eq(_kinds(out), [Gesture.Kind.DRAG_START, Gesture.Kind.DRAG_MOVE])


func test_right_drag_pans_and_right_click_cancels() -> void:
	rec.feed(Ev.button(MOUSE_BUTTON_RIGHT, Vector2(10, 10), true), 0)
	var out: Array[Gesture] = rec.feed(Ev.motion(Vector2(40, 10), MOUSE_BUTTON_MASK_RIGHT), 10)
	assert_eq(_kinds(out), [Gesture.Kind.PAN])
	assert_eq(out[0].delta, Vector2(30, 0))
	assert_eq(rec.feed(Ev.button(MOUSE_BUTTON_RIGHT, Vector2(40, 10), false), 20).size(), 0, "a drag is not a click")
	rec.feed(Ev.button(MOUSE_BUTTON_RIGHT, Vector2(10, 10), true), 30)
	assert_eq(_kinds(rec.feed(Ev.button(MOUSE_BUTTON_RIGHT, Vector2(11, 10), false), 40)), [Gesture.Kind.SECONDARY_CLICK])


func test_middle_drag_pans() -> void:
	rec.feed(Ev.button(MOUSE_BUTTON_MIDDLE, Vector2(10, 10), true), 0)
	var out: Array[Gesture] = rec.feed(Ev.motion(Vector2(10, 50), MOUSE_BUTTON_MASK_MIDDLE), 10)
	assert_eq(_kinds(out), [Gesture.Kind.PAN])
	assert_eq(rec.feed(Ev.button(MOUSE_BUTTON_MIDDLE, Vector2(10, 50), false), 20).size(), 0)


func test_wheel_zooms_by_1_2_per_notch() -> void:
	var out: Array[Gesture] = rec.feed(Ev.button(MOUSE_BUTTON_WHEEL_UP, Vector2(5, 6), true), 0)
	assert_eq(_kinds(out), [Gesture.Kind.ZOOM])
	assert_near(out[0].factor, 1.2, 0.0001)
	assert_eq(out[0].pos, Vector2(5, 6), "about the cursor")
	out = rec.feed(Ev.button(MOUSE_BUTTON_WHEEL_DOWN, Vector2(5, 6), true), 0)
	assert_near(out[0].factor, 1.0 / 1.2, 0.0001)


func test_mouse_events_made_from_touch_are_ignored() -> void:
	var e: InputEventMouseButton = Ev.button(MOUSE_BUTTON_LEFT, Vector2(10, 10), true)
	e.device = InputEvent.DEVICE_ID_EMULATION
	assert_eq(rec.feed(e, 0).size(), 0)
	assert_false(rec.is_busy())


func test_cancel_drops_the_drag_until_all_fingers_lift() -> void:
	rec.feed(Ev.touch(0, Vector2(100, 100), true), 0)
	rec.feed(Ev.drag(0, Vector2(140, 100)), 10)
	assert_eq(_kinds(rec.cancel()), [Gesture.Kind.DRAG_CANCEL])
	assert_eq(rec.feed(Ev.drag(0, Vector2(200, 100)), 20).size(), 0)
	assert_eq(rec.feed(Ev.touch(0, Vector2(200, 100), false), 30).size(), 0)
	assert_false(rec.is_busy())


func test_os_cancelled_touch_ends_without_a_tap() -> void:
	rec.feed(Ev.touch(0, Vector2(100, 100), true), 0)
	var up: InputEventScreenTouch = Ev.touch(0, Vector2(100, 100), false)
	up.canceled = true
	assert_eq(rec.feed(up, 20).size(), 0)


func test_keys_pass_through_and_echo_is_dropped() -> void:
	var out: Array[Gesture] = rec.feed(Ev.key(KEY_Q, true), 0)
	assert_eq(_kinds(out), [Gesture.Kind.KEY])
	var echo: InputEventKey = Ev.key(KEY_Q, true)
	echo.echo = true
	assert_eq(rec.feed(echo, 10).size(), 0)


func test_key_map_builder_keys_win_while_building() -> void:
	assert_eq(KeyMap.action(Ev.key(KEY_S, true), false), "staff")
	assert_eq(KeyMap.action(Ev.key(KEY_S, true), true), "level")
	assert_eq(KeyMap.action(Ev.key(KEY_Q, true), true), "turn_left")
	assert_eq(KeyMap.action(Ev.key(KEY_Z, true, true), true), "undo")
	assert_eq(KeyMap.action(Ev.key(KEY_SPACE, true), false), "", "Space does nothing on the park screen")
	assert_eq(KeyMap.action(Ev.key(KEY_SPACE, true), true), "build")
	assert_eq(KeyMap.action(Ev.key(KEY_UP, true), true), "pan_up", "arrows still pan in the builder")
	assert_eq(KeyMap.action(Ev.key(KEY_U, true), false), "underground")
	assert_eq(KeyMap.action(Ev.key(KEY_U, true), true), "underground", "U works in the builder too")
