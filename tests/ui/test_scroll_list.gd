# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every list scrolls the same way, from wherever the finger lands. The events
## are given to the list as the engine does: the touch, and the same touch as a
## mouse (device -1), which a button reads. The list watches the pointer itself.
## The rows are placed by hand and the scroll range is set by hand, because a
## test runs before the window shows anything. The longer test over every real
## menu is tests/ui/scroll_robot.gd.

const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")
const ROW_PX: float = 120.0
const WIDTH: float = 500.0
const SHOWN: float = 600.0

## The app is window, Main (a plain node), shell: a plain node sits above everything here too.
var _plain: Node
var _holder: Control
var _list: UiScrollList
var _content: Control
var _taps: int = 0
## Every list the finger could be on, inner ones first.
var _lists: Array[UiScrollList] = []


func before_each() -> void:
	Probe.use(["test", Vector2i(1280, 720), 2.0, 1])
	UiScrollList.glide_stopped_frame = -1
	_plain = Node.new()
	_holder = Control.new()
	_holder.size = Vector2(900, 900)
	_plain.add_child(_holder)
	_list = UiKit.scroll() as UiScrollList
	_list.position = Vector2(100, 100)
	_list.size = Vector2(WIDTH, SHOWN)
	_holder.add_child(_list)
	_content = Control.new()
	_list.add_child(_content)
	_taps = 0
	_lists = [_list]


func after_each() -> void:
	_plain.free()
	Probe.reset()


## Rows of every kind a list holds, one under the other: a button, a card with a
## label, a bare gap (a control with the default mouse filter), a plain label and
## an engine button. The list's range is set to fit them.
func _fill(count: int) -> void:
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.free()
	for i: int in count:
		var row: Control = null
		match i % 5:
			0:
				var b: UiButton = UiKit.button("Row %d" % i, UiButton.Look.NORMAL, &"", 100.0, 40.0)
				b.pressed.connect(func() -> void: _taps += 1)
				row = b
			1:
				var card: PanelContainer = UiKit.card(UiPal.PAPER, 6.0)
				card.add_child(UiKit.label("Card %d" % i, 14.0))
				row = card
			2:
				row = Control.new()
			3:
				row = UiKit.label("Label %d" % i, 14.0)
			_:
				row = Button.new()
		row.position = Vector2(0.0, ROW_PX * float(i))
		row.size = Vector2(WIDTH, ROW_PX)
		_content.add_child(row)
	_content.size = Vector2(WIDTH, ROW_PX * float(count))
	_range(_list, true, ROW_PX * float(count), SHOWN)


func _range(list: UiScrollList, vertical: bool, total: float, shown: float) -> void:
	var bar: ScrollBar = list.get_v_scroll_bar() if vertical else list.get_h_scroll_bar()
	bar.max_value = total
	bar.page = shown


func _row(index: int) -> Control:
	return _content.get_child(index) as Control


func _center(index: int) -> Vector2:
	return _row(index).get_global_rect().get_center()


func _touch(at: Vector2, pressed: bool, id: int = 0) -> void:
	var t: InputEventScreenTouch = InputEventScreenTouch.new()
	t.index = id
	t.position = at
	t.pressed = pressed
	var m: InputEventMouseButton = InputEventMouseButton.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = pressed
	# The engine gives the mouse twin first. A button reads it.
	var under: Control = UiScrollList.top_at(_plain, at)
	if under is UiButton:
		m.position = at - under.get_global_rect().position
		under._gui_input(m)
	_feed(t)


func _move(from: Vector2, to: Vector2, id: int = 0) -> void:
	var d: InputEventScreenDrag = InputEventScreenDrag.new()
	d.index = id
	d.position = to
	d.relative = to - from
	_feed(d)


func _feed(event: InputEvent) -> void:
	for list: UiScrollList in _lists:
		list._input(event)


## A finger goes down at a point and moves by delta in steps, and lifts or not.
func _drag(from: Vector2, delta: Vector2, lift: bool = true) -> Vector2:
	_touch(from, true)
	var last: Vector2 = from
	for i: int in 8:
		var next: Vector2 = from + delta * float(i + 1) / 8.0
		_move(last, next)
		last = next
	if lift:
		_touch(last, false)
	return last


func test_a_drag_scrolls_the_list_from_a_button_a_card_a_gap_a_label_and_an_engine_button() -> void:
	_fill(12)
	assert_true(_list.span(true) > 300.0, "the list has room to scroll (%.0f)" % _list.span(true))
	var dist: float = 150.0
	for index: int in range(0, 5):
		_list.scroll_vertical = 0
		_list._glide = Vector2.ZERO
		_drag(_center(index), Vector2(0.0, -dist))
		assert_eq(_list.scroll_vertical, roundi(dist), "a drag from row %d (kind %d) moves the list by the finger's way" % [index, index % 5])
	assert_eq(_taps, 0, "no drag was a tap")


func test_the_press_of_a_button_is_dropped_when_the_list_follows_the_finger() -> void:
	_fill(12)
	_drag(_center(0), Vector2(0.0, -40.0))
	assert_eq(_taps, 0, "the button did not fire")
	assert_false((_row(0) as UiButton).is_held(), "the button let go")


func test_a_tap_still_presses_a_button() -> void:
	_fill(12)
	var at: Vector2 = _center(0)
	_touch(at, true)
	_touch(at, false)
	assert_eq(_taps, 1, "a tap on a button presses it")
	assert_eq(_list.scroll_vertical, 0, "a tap moves nothing")
	assert_false(_list.is_dragged(), "a tap is no drag")


func test_the_list_goes_where_the_finger_is_after_the_end_and_back() -> void:
	_fill(12)
	var from: Vector2 = _center(3)
	_touch(from, true)
	# Pull up for much longer than the list is long.
	var last: Vector2 = from
	var far: float = _list.span(true) + 400.0
	for i: int in 10:
		var next: Vector2 = from + Vector2(0.0, -far * float(i + 1) / 10.0)
		_move(last, next)
		last = next
	assert_eq(_list.scroll_vertical, roundi(_list.span(true)), "the list is at its end")
	# The finger turns back by a little. The list follows at once.
	_move(last, last + Vector2(0.0, 40.0))
	assert_eq(_list.scroll_vertical, roundi(_list.span(true)) - 40, "40 px back moves the list 40 px back")
	_touch(last, false)


func test_the_page_growing_or_the_rows_made_again_do_not_stop_the_drag() -> void:
	_fill(12)
	var from: Vector2 = _center(2)
	_touch(from, true)
	_move(from, from + Vector2(0.0, -100.0))
	assert_eq(_list.scroll_vertical, 100)
	# Every row is taken away and made again, as a panel does when it refreshes.
	# For a moment the list is short and its place is lost.
	_fill(0)
	_list.scroll_vertical = 0
	_fill(12)
	_move(from + Vector2(0.0, -100.0), from + Vector2(0.0, -160.0))
	assert_eq(_list.scroll_vertical, 160, "the drag went on from where the finger is")
	# The page grows while the finger is down.
	_fill(16)
	_move(from + Vector2(0.0, -160.0), from + Vector2(0.0, -200.0))
	assert_eq(_list.scroll_vertical, 200, "the drag went on after the page grew")
	_touch(from + Vector2(0.0, -200.0), false)


func test_a_flick_glides_and_a_touch_stops_it_without_a_tap() -> void:
	_fill(12)
	_drag(_center(2), Vector2(0.0, -200.0))
	assert_true(_list.is_gliding(), "a quick drag leaves a glide")
	var before: int = _list.scroll_vertical
	# The test sends its events all at once, so the finger was very fast: a short step.
	_list._process(0.02)
	assert_true(_list.scroll_vertical > before, "the list glides on")
	assert_true(_list.is_gliding(), "and is still gliding")
	# A touch on a button stops it. The same touch is no tap.
	var at: Vector2 = _center(0)
	_touch(at, true)
	assert_false(_list.is_gliding(), "a touch stops the glide")
	_touch(at, false)
	assert_eq(_taps, 0, "the touch that stopped it was no tap")
	# The next touch is a tap again (the stop belongs to one frame).
	UiScrollList.glide_stopped_frame = -1
	_touch(at, true)
	_touch(at, false)
	assert_eq(_taps, 1, "a tap after that is a tap")


func test_a_sideways_row_takes_sideways_and_the_page_takes_up_and_down() -> void:
	_fill(12)
	var row: UiScrollList = UiKit.scroll(true) as UiScrollList
	row.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.position = Vector2(0.0, 240.0)
	row.size = Vector2(WIDTH, ROW_PX)
	_content.add_child(row)
	var chips: Control = Control.new()
	row.add_child(chips)
	for i: int in 8:
		var chip: UiButton = UiKit.button("Chip %d" % i, UiButton.Look.CHIP, &"", 90.0, 40.0)
		chip.position = Vector2(180.0 * float(i), 0.0)
		chip.size = Vector2(170.0, ROW_PX)
		chips.add_child(chip)
	_range(row, false, 1440.0, WIDTH)
	_lists = [row, _list]
	assert_true(row.span(false) > 100.0, "the row scrolls sideways (%.0f)" % row.span(false))
	var on_chip: Vector2 = Vector2(row.get_global_rect().position.x + 85.0, row.get_global_rect().get_center().y)
	# Up and down from a chip: the page moves, the row does not.
	_drag(on_chip, Vector2(0.0, -180.0))
	assert_eq(row.scroll_horizontal, 0, "the row did not move")
	assert_eq(_list.scroll_vertical, 180, "the page moved with the finger")
	# Sideways from the same chip: the row moves, the page does not.
	_list.scroll_vertical = 0
	_drag(on_chip, Vector2(-150.0, 0.0))
	assert_eq(row.scroll_horizontal, 150, "the row moved with the finger")
	assert_eq(_list.scroll_vertical, 0, "the page did not move")
	assert_eq(_taps, 0, "none of it was a tap")


func test_a_second_finger_does_not_take_the_drag_and_a_palm_that_came_first_gives_way() -> void:
	_fill(12)
	# One finger follows. A second one moves too: the list follows only the first.
	var a: Vector2 = _center(2)
	_touch(a, true, 0)
	_move(a, a + Vector2(0.0, -100.0), 0)
	var b: Vector2 = _center(4)
	_touch(b, true, 1)
	_move(b, b + Vector2(0.0, -300.0), 1)
	assert_eq(_list.scroll_vertical, 100, "the second finger did not move the list")
	_touch(a + Vector2(0.0, -100.0), false, 0)
	_list.scroll_vertical = 0
	# A palm rests on the list first and does not move. A finger comes second and drags.
	var palm: Vector2 = _center(1)
	_touch(palm, true, 5)
	var finger: Vector2 = _center(3)
	_touch(finger, true, 6)
	_move(finger, finger + Vector2(0.0, -120.0), 6)
	assert_eq(_list.scroll_vertical, 120, "the finger that came second scrolls")


func test_a_glide_gives_way_when_something_else_moves_the_list() -> void:
	_fill(12)
	_drag(_center(2), Vector2(0.0, -200.0))
	assert_true(_list.is_gliding())
	# A page that scrolls itself to a row, as a panel does when it opens.
	_list.scroll_vertical = 40
	_list._process(0.05)
	assert_eq(_list.scroll_vertical, 40, "the glide did not pull the list back")
	assert_false(_list.is_gliding(), "and it stopped")


func test_a_drag_that_starts_on_something_over_the_list_does_not_scroll_it() -> void:
	_fill(12)
	var cover: ColorRect = ColorRect.new()
	cover.position = Vector2(100, 100)
	cover.size = Vector2(WIDTH, 150)
	_holder.add_child(cover)
	_drag(Vector2(300, 150), Vector2(0.0, -100.0))
	assert_eq(_list.scroll_vertical, 0, "a control above the list keeps its touches")
	_drag(Vector2(300, 400), Vector2(0.0, -100.0))
	assert_eq(_list.scroll_vertical, 100, "the free part of the list scrolls")


func test_a_slider_keeps_sideways_drags_and_lets_the_page_have_the_up_and_down_ones() -> void:
	_fill(12)
	var slider: UiSlider = UiSlider.new(0.5)
	slider.position = Vector2(0.0, 480.0)
	slider.size = Vector2(WIDTH, 96.0)
	_content.add_child(slider)
	var at: Vector2 = slider.get_global_rect().get_center()
	_drag(at, Vector2(0.0, -120.0))
	assert_eq(_list.scroll_vertical, 120, "up and down from the slider scrolls the page")
	_list.scroll_vertical = 0
	_drag(at, Vector2(80.0, 0.0))
	assert_eq(_list.scroll_vertical, 0, "sideways from the slider does not")


func test_a_list_inside_a_list_goes_first_and_hands_the_drag_on_at_its_end() -> void:
	_fill(12)
	var inner: UiScrollList = UiKit.scroll() as UiScrollList
	inner.position = Vector2.ZERO
	inner.size = Vector2(WIDTH, 360.0)
	_content.add_child(inner)
	var rows: Control = Control.new()
	rows.size = Vector2(WIDTH, 900.0)
	inner.add_child(rows)
	_range(inner, true, 900.0, 360.0)
	_lists = [inner, _list]
	UiScrollList._all = [inner, _list]
	var on_inner: Vector2 = Vector2(350.0, 250.0)
	_drag(on_inner, Vector2(0.0, -100.0))
	assert_eq(inner.scroll_vertical, 100, "the inner list takes the drag")
	assert_eq(_list.scroll_vertical, 0, "the page waits")
	# At its end the inner list has nothing more to give in that way: the page has the drag.
	inner.scroll_vertical = 540
	_drag(on_inner, Vector2(0.0, -100.0))
	assert_eq(inner.scroll_vertical, 540, "the inner list stays at its end")
	assert_eq(_list.scroll_vertical, 100, "and the page moved")
	# The other way the inner list still has room.
	_list.scroll_vertical = 0
	_drag(on_inner, Vector2(0.0, 100.0))
	assert_eq(inner.scroll_vertical, 440, "back goes in the inner list")
	assert_eq(_list.scroll_vertical, 0)
	UiScrollList._all = []


func test_every_list_in_the_app_is_made_by_the_kit() -> void:
	assert_true(UiKit.scroll() is UiScrollList, "the kit makes scroll lists")
	var literal: String = "ScrollContainer" + ".new("
	var seen: int = 0
	for file: String in DirAccess.get_files_at("res://src/ui"):
		if file.ends_with(".gd"):
			seen += 1
			var text: String = FileAccess.get_file_as_string("res://src/ui/" + file)
			assert_false(text.contains(literal), "%s makes a list with the engine's own class" % file)
	assert_true(seen > 50, "the source files were read")


func _stepper_button() -> UiButton:
	var stepper: UiStepper = UiStepper.new()
	stepper.setup(0, 100, 1, 50)
	var plus: UiButton = stepper.find_children("*", "UiButton", true, false)[1] as UiButton
	plus.pressed.connect(func() -> void: _taps += 1)
	return plus


func _press_on(button: UiButton, pressed: bool) -> void:
	var m: InputEventMouseButton = InputEventMouseButton.new()
	m.device = InputEvent.DEVICE_ID_EMULATION
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = pressed
	m.position = Vector2(4.0, 4.0)
	button._gui_input(m)


func test_a_stepper_gives_one_step_for_a_tap_on_lift_and_none_at_the_touch() -> void:
	var plus: UiButton = _stepper_button()
	plus.size = Vector2(96.0, 96.0)
	_press_on(plus, true)
	assert_eq(_taps, 0, "nothing at the touch")
	_press_on(plus, false)
	assert_eq(_taps, 1, "one step when the finger lifts")


func test_a_stepper_held_gives_the_first_step_at_the_delay_and_then_repeats() -> void:
	var plus: UiButton = _stepper_button()
	plus.size = Vector2(96.0, 96.0)
	_press_on(plus, true)
	plus._process(0.3)
	assert_eq(_taps, 0, "not yet")
	plus._process(0.15)
	assert_eq(_taps, 1, "the first step at the delay (%.2f s)" % UiButton.REPEAT_FIRST_S)
	plus._process(UiButton.REPEAT_EVERY_S)
	assert_eq(_taps, 2, "then it repeats")
	_press_on(plus, false)
	assert_eq(_taps, 2, "lifting after a hold adds nothing")


func test_a_page_drag_that_starts_on_a_stepper_changes_nothing() -> void:
	_fill(12)
	var plus: UiButton = _stepper_button()
	plus.get_parent().remove_child(plus)
	plus.position = Vector2(0.0, 480.0)
	plus.size = Vector2(WIDTH, 96.0)
	_content.add_child(plus)
	_drag(plus.get_global_rect().get_center(), Vector2(0.0, -150.0))
	assert_eq(_taps, 0, "no step")
	assert_eq(_list.scroll_vertical, 150, "the page followed")
	# A held button that the list took stops repeating.
	_press_on(plus, true)
	plus._process(0.5)
	assert_eq(_taps, 1)
	UiButton.drop_held()
	plus._process(0.5)
	assert_eq(_taps, 1, "a dropped press does not go on")


func test_a_hidden_canvas_layer_does_not_keep_the_touch_and_a_shown_one_does() -> void:
	_fill(12)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 20
	_plain.add_child(layer)
	var cover: ColorRect = ColorRect.new()
	cover.position = Vector2(100, 100)
	cover.size = Vector2(WIDTH, SHOWN)
	layer.add_child(cover)
	_drag(Vector2(300, 400), Vector2(0.0, -100.0))
	assert_eq(_list.scroll_vertical, 0, "a shown layer above keeps its touches")
	# The tutorial hides its layer at its end. What its card holds does not count then.
	layer.visible = false
	assert_true(cover.visible, "the card itself is still marked shown")
	_drag(Vector2(300, 400), Vector2(0.0, -100.0))
	assert_eq(_list.scroll_vertical, 100, "a hidden layer lets the list have the touch")


func test_the_highest_canvas_layer_wins_whatever_the_tree_order() -> void:
	_fill(12)
	var above: CanvasLayer = CanvasLayer.new()
	above.layer = 5
	_plain.add_child(above)
	var low: CanvasLayer = CanvasLayer.new()
	low.layer = -1
	_plain.add_child(low)
	var cover_above: ColorRect = ColorRect.new()
	cover_above.size = Vector2(900, 900)
	above.add_child(cover_above)
	var behind: ColorRect = ColorRect.new()
	behind.size = Vector2(900, 900)
	low.add_child(behind)
	assert_eq(UiScrollList.top_at(_plain, Vector2(300, 400)), cover_above, "the layer with the high number is on top, though it came first")
	above.layer = -5
	assert_ne(UiScrollList.top_at(_plain, Vector2(300, 400)), cover_above, "and it is not when its number is low")


func _mouse_button(at: Vector2, pressed: bool, finger: bool) -> void:
	var m: InputEventMouseButton = InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = pressed
	m.position = at
	if finger:
		m.device = InputEvent.DEVICE_ID_EMULATION
	_list._input(m)


func test_a_mouse_press_on_the_scroll_bar_stays_the_bars_and_a_finger_does_not() -> void:
	_fill(12)
	var bar: VScrollBar = _list.get_v_scroll_bar()
	bar.visible = true
	bar.position = Vector2(WIDTH - 20.0, 0.0)
	bar.size = Vector2(20.0, SHOWN)
	var at: Vector2 = bar.get_global_rect().get_center()
	# The mouse presses on the bar and drags: the list does not follow, the bar does.
	_mouse_button(at, true, false)
	assert_eq(bar.mouse_filter, Control.MOUSE_FILTER_STOP, "the bar takes the mouse")
	var mouse_move: InputEventMouseMotion = InputEventMouseMotion.new()
	mouse_move.position = at + Vector2(0.0, -100.0)
	mouse_move.button_mask = MOUSE_BUTTON_MASK_LEFT
	_list._input(mouse_move)
	assert_false(_list.is_dragged(), "the list did not take a drag that began on its bar")
	_mouse_button(at, false, false)
	# A finger on the same strip: the mouse twin comes first and the bar lets it go by.
	_mouse_button(at, true, true)
	assert_eq(bar.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the bar gives a finger's touch away")
	_mouse_button(at, false, true)
	_drag(at, Vector2(0.0, -100.0))
	assert_eq(_list.scroll_vertical, 100, "a finger that starts on the bar strip scrolls the list")


func test_a_list_the_hit_test_cannot_find_gives_the_engine_its_own_scrolling() -> void:
	_fill(12)
	var space: Node3D = Node3D.new()
	_plain.remove_child(_holder)
	space.add_child(_holder)
	_plain.add_child(space)
	assert_eq(_list.scroll_deadzone, UiScrollList.OFF_DEADZONE, "the engine's drag is off at first")
	_touch(_center(2), true)
	assert_true(_list.is_native(), "nothing was found, so the engine scrolls this touch")
	assert_eq(_list.scroll_deadzone, UiScrollList.NATIVE_DEADZONE)
	_touch(_center(2), false)
	assert_false(_list.is_native())
	assert_eq(_list.scroll_deadzone, UiScrollList.OFF_DEADZONE, "and the engine's drag is off again")


func test_an_inner_list_waiting_for_another_finger_does_not_hold_the_page() -> void:
	_fill(12)
	var inner: UiScrollList = UiKit.scroll() as UiScrollList
	inner.size = Vector2(WIDTH, 360.0)
	_content.add_child(inner)
	_range(inner, true, 900.0, 360.0)
	UiScrollList._all = [inner, _list]
	# The inner list waits for finger 7 (its lift was lost). The page has finger 0.
	inner._pending = true
	inner._id = 7
	_list._id = 0
	assert_false(_list._inner_takes(true, 1), "a list that waits for another finger is no rival")
	inner._id = 0
	assert_true(_list._inner_takes(true, 1), "one that waits for the same finger is")
	UiScrollList._all = []


func test_a_touch_on_something_over_a_gliding_list_does_not_stop_it_and_is_a_tap() -> void:
	_fill(12)
	_drag(_center(2), Vector2(0.0, -200.0))
	assert_true(_list.is_gliding())
	var cover: UiButton = UiKit.button("Over", UiButton.Look.NORMAL, &"", 100.0, 40.0)
	cover.pressed.connect(func() -> void: _taps += 1)
	cover.position = Vector2(100, 100)
	cover.size = Vector2(WIDTH, 150)
	_holder.add_child(cover)
	var at: Vector2 = Vector2(300, 150)
	_touch(at, true)
	_touch(at, false)
	assert_true(_list.is_gliding(), "the list under the button goes on")
	assert_eq(_taps, 1, "the tap on the button counts")


func test_the_glide_speed_has_a_cap() -> void:
	_fill(12)
	_drag(_center(2), Vector2(0.0, -400.0))
	assert_true(absf(_list._glide.y) <= UiScale.dp(UiScrollList.GLIDE_MAX_DP_S) + 0.01, "no glide is faster than the cap (%.0f)" % absf(_list._glide.y))


func test_a_slider_lift_after_a_mouse_drag_that_the_page_took_changes_nothing() -> void:
	_fill(12)
	var slider: UiSlider = UiSlider.new(0.5)
	slider.position = Vector2(0.0, 480.0)
	slider.size = Vector2(WIDTH, 96.0)
	_content.add_child(slider)
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(100.0, 48.0)
	slider._gui_input(press)
	# The page took the drag, so the slider got no moves. The mouse comes up far below.
	var lift: InputEventMouseButton = InputEventMouseButton.new()
	lift.button_index = MOUSE_BUTTON_LEFT
	lift.pressed = false
	lift.position = Vector2(400.0, 300.0)
	slider._gui_input(lift)
	assert_near(slider.value, 0.5, 0.0001, "the knob stayed")
	# In a real drag the slider moves with the page, so the lift comes at the same
	# place of the slider as the press.
	press.position = Vector2(300.0, 48.0)
	slider._gui_input(press)
	_drag(slider.get_global_rect().get_center(), Vector2(0.0, -120.0))
	assert_eq(_list.scroll_vertical, 120, "the page took the drag")
	lift.position = Vector2(300.0, 48.0)
	slider._gui_input(lift)
	assert_near(slider.value, 0.5, 0.0001, "the knob stayed after a page drag that carried the slider along")
	# A tap in place still sets it.
	press.position = Vector2(300.0, 48.0)
	slider._gui_input(press)
	lift.position = Vector2(300.0, 48.0)
	slider._gui_input(lift)
	assert_true(absf(slider.value - 0.5) > 0.05, "a tap sets the knob")


func test_the_tutorial_leaves_no_card_for_the_hit_test_when_it_ends() -> void:
	var tutorial: UiTutorial = UiTutorial.new()
	tutorial.tutorial = Tutorial.new()
	assert_true(tutorial.card.visible, "the card shows while the tutorial runs")
	tutorial.end_tutorial()
	assert_false(tutorial.visible, "the layer is hidden")
	assert_false(tutorial.card.visible, "and the card in it is hidden too")
	tutorial.free()


func test_a_second_finger_elsewhere_does_not_cancel_the_first_fingers_drag() -> void:
	_fill(12)
	var from: Vector2 = _center(2)
	_touch(from, true, 0)
	# Another finger lands outside the list (the HUD) before the first has moved.
	_touch(Vector2(2000.0, 2000.0), true, 1)
	_touch(Vector2(2000.0, 2000.0), false, 1)
	_move(from, from + Vector2(0.0, -120.0), 0)
	assert_eq(_list.scroll_vertical, 120, "the first finger still scrolls the list")


func test_only_a_panel_with_the_finger_waits_with_its_rebuild() -> void:
	_fill(12)
	var other: Control = Control.new()
	var row: Control = _content.get_child(0) as Control
	assert_false(UiScrollList.touched(_content), "nothing waits without a finger")
	UiScrollList._all = [_list]
	_list._down(0, Vector2(350.0, 250.0))
	assert_true(UiScrollList.touched(_list.get_parent()), "the panel the list is in waits")
	assert_true(UiScrollList.touched(row), "a box in the list waits")
	assert_false(UiScrollList.touched(other), "a panel elsewhere does not")
	_list.notification(Node.NOTIFICATION_DISABLED)
	assert_false(UiScrollList.touched(row), "a list that is switched off lets go")
	UiScrollList._all = []
	other.free()
