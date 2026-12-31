# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiNextLine
extends PanelContainer
## The next step line (UX 7.7): an arrow, one short sentence, the button that
## does it and a close button. It only draws a step the watch hands it. The
## park screen runs the button through NextStep.act. The chip is named
## NextStepLine and its button NextStepButton, so the finger scripts find them.

## The button was tapped.
signal acted
## The close button was tapped.
signal closed
## The text was tapped: the camera should go to the ride the step names.
signal located

var step: Dictionary = {}
var button: UiButton
var close_button: UiButton
var label: Label
var _arrow: UiIconView
## The screen found no room for the button under the text (large text on a
## short screen), so it sits beside it. Reset for each new step.
var squeezed: bool = false
var _top: HBoxContainer
var _below: HBoxContainer

## A button this wide or less (in dp, with its text at the current size) sits
## beside the text. A longer one goes under it, as wide as the line, so the
## text never gets squeezed into a narrow column.
const INLINE_MAX_DP: float = 150.0
## The text is never narrower than about this many letters.
const MIN_LETTERS: float = 20.0


func _init() -> void:
	name = &"NextStepLine"
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.PAPER, 8.0, UiPal.EDGE, 20.0))
	var column: VBoxContainer = UiKit.vbox(6.0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var row: HBoxContainer = UiKit.hbox(8.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	_top = row
	_below = UiKit.hbox(0.0)
	_below.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_below.visible = false
	column.add_child(_below)
	_arrow = UiIconView.new(&"play", 24.0)
	_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_arrow)
	label = UiKit.label("", 14.0, UiPal.INK, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.gui_input.connect(_on_text_input)
	row.add_child(label)
	button = UiKit.button("", UiButton.Look.PRIMARY, &"", 72.0, 48.0)
	button.name = &"NextStepButton"
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: acted.emit())
	row.add_child(button)
	_set_inline(true)
	close_button = UiKit.button("", UiButton.Look.QUIET, &"close", 48.0, 48.0)
	close_button.name = &"NextStepClose"
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.tooltip_text = "Close"
	close_button.pressed.connect(func() -> void: closed.emit())
	row.add_child(close_button)
	visible = false


## Shows a step, or hides the line for an empty one.
func show_step(next: Dictionary) -> void:
	step = next
	if next.is_empty():
		visible = false
		return
	if label.text != str(next["text"]):
		squeezed = false
	if label.text != str(next["text"]):
		label.text = str(next["text"])
	if button.label != str(next["button"]):
		button.label = str(next["button"])
	# A step with only words (it passes with time) has no button.
	button.visible = not button.label.is_empty()
	label.custom_minimum_size.x = UiScale.sp(14.0) * MIN_LETTERS * 0.5
	_set_inline(squeezed or button_width() <= UiScale.dp(INLINE_MAX_DP))
	visible = true


## Gives the line the size its words need now, not a frame later. The rows are
## laid out down the tree at the width the line has, so the wrapped text knows
## its height, then the line takes that height.
func fit_now() -> void:
	# A wrapped label asks for its height at the width it has, and only then at the
	# width the row gives it: go round until the size holds still (three times at most).
	reset_size()
	_sort_down(self)
	for i: int in 3:
		var before: Vector2 = size
		reset_size()
		_sort_down(self)
		if size == before:
			break


static func _sort_down(node: Node) -> void:
	if node is Container:
		(node as Container).notification(Container.NOTIFICATION_SORT_CHILDREN)
	for child: Node in node.get_children():
		_sort_down(child)
	# A wrapped label asks again at the width it now has.
	if node is Label:
		(node as Label).update_minimum_size()


## The width the button's own text needs, with its padding.
func button_width() -> float:
	var font: Font = UiFont.bold()
	return maxf(UiScale.dp(56.0), font.get_string_size(button.label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(button.font_sp)).x + UiScale.dp(32.0))


## Puts the button beside the text, whatever its width: the line is shorter.
func squeeze() -> void:
	if squeezed:
		return
	squeezed = true
	_set_inline(true)


## True when the button sits beside the text, false when it is under it.
func is_inline() -> bool:
	return button.get_parent() == _top


func _set_inline(inline: bool) -> void:
	var want: Node = _top if inline else _below
	if button.get_parent() != want:
		if button.get_parent() != null:
			button.reparent(want, false)
		else:
			want.add_child(button)
		if inline:
			_top.move_child(button, _top.get_child_count() - 2 if close_button != null and close_button.get_parent() == _top else _top.get_child_count() - 1)
	_below.visible = not inline
	button.size_flags_horizontal = Control.SIZE_FILL if inline else Control.SIZE_EXPAND_FILL
	button.fit_text = inline
	# The row gives a button only the width it asks for, so ask for the whole text.
	button.custom_minimum_size.y = UiScale.dp(48.0)
	if inline and squeezed:
		# No room under the text: the button takes about a third of the line and
		# wraps its words, so the line stays short. A button whose text needs less than
		# that is only as wide as its text needs.
		var room: float = minf(maxf(UiScale.dp(120.0), custom_minimum_size.x * 0.34), button_width())
		button.custom_minimum_size.x = room
		UiKit.fit_wrapped(button, room)
	else:
		button.custom_minimum_size.x = button_width() if inline else 0.0
	reset_size()


## True when the line has the text of this step (it may be hidden for a moment).
func shows(next: Dictionary) -> bool:
	return not next.is_empty() and label.text == str(next["text"])


func _on_text_input(event: InputEvent) -> void:
	var press: InputEventMouseButton = event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT:
		return
	label.accept_event()
	if int(step.get("target", 0)) != 0:
		located.emit()
