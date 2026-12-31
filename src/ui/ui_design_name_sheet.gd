# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiDesignNameSheet
extends UiModal
## Asks for a design's name: Save design, Rename and Copy use it (UX 11.1). A
## text field and two buttons. The caller does the saving and says if it
## failed with show_problem(), which keeps the sheet open.

signal chosen(text: String)

## Tests set this to a keyboard height in viewport pixels. A negative number
## asks the system.
static var keyboard_override: int = -1

var field: LineEdit
var accept_button: UiButton
var cancel_button: UiButton
var _problem: Label
## The parts that go while the on-screen keyboard is up, so the field and the
## buttons stay above it.
var _extras: Array[Control] = []
var _kb_last: float = 0.0
var _kb_dismissed: bool = false


func _init(title_text: String = "Save design", start_name: String = "", accept_text: String = "Save", hint_text: String = "") -> void:
	super(480.0)
	add_title(title_text)
	_extras.append(body.get_child(0) as Control)
	if not hint_text.is_empty():
		var hint: Label = UiKit.label(hint_text, 14.0, UiPal.SOFT)
		body.add_child(hint)
		_extras.append(hint)
	var name_label: Label = UiKit.label("Name", 14.0, UiPal.SOFT)
	body.add_child(name_label)
	_extras.append(name_label)
	field = LineEdit.new()
	field.text = TrackDesign.clean_name(start_name)
	field.max_length = TrackDesign.MAX_NAME
	field.placeholder_text = "Name this design"
	field.custom_minimum_size = Vector2(0.0, UiScale.dp(56.0))
	field.add_theme_font_size_override(&"font_size", UiScale.sp(18.0))
	field.add_theme_font_override(&"font", UiFont.regular())
	field.add_theme_color_override(&"font_color", UiPal.INK)
	field.add_theme_color_override(&"font_placeholder_color", UiPal.SOFT)
	field.add_theme_color_override(&"caret_color", UiPal.INK)
	field.add_theme_stylebox_override(&"normal", UiKit.panel_box(Color.WHITE, 10.0, UiPal.EDGE, 12.0, false))
	field.add_theme_stylebox_override(&"focus", UiKit.panel_box(Color.WHITE, 10.0, UiPal.INK, 12.0, false))
	field.text_changed.connect(_on_text)
	field.text_submitted.connect(func(_text: String) -> void: _accept())
	field.focus_entered.connect(func() -> void: _kb_dismissed = false)
	body.add_child(field)
	_problem = UiKit.label("", 14.0, UiPal.RED)
	_problem.visible = false
	body.add_child(_problem)
	var row: HBoxContainer = UiKit.hbox(8.0)
	row.alignment = BoxContainer.ALIGNMENT_END
	cancel_button = UiKit.button("Cancel", UiButton.Look.NORMAL, &"", 120.0, 56.0)
	cancel_button.pressed.connect(_close_now)
	row.add_child(cancel_button)
	accept_button = UiKit.button(accept_text, UiButton.Look.PRIMARY, &"check", 120.0, 56.0)
	accept_button.font_sp = 16.0
	accept_button.pressed.connect(_accept)
	row.add_child(accept_button)
	body.add_child(row)
	_on_text(field.text)


func _ready() -> void:
	super._ready()
	field.grab_focus.call_deferred()
	field.select_all.call_deferred()


func _process(_delta: float) -> void:
	var now: float = keyboard_px()
	if is_equal_approx(now, _kb_last):
		return
	apply_keyboard(now)
	_fit()
	_settle()


## The title, the hint and the label go while the keyboard is up, so the field
## and the buttons are all that is left to keep above it.
func apply_keyboard(lift: float) -> void:
	_kb_last = lift
	for extra: Control in _extras:
		if is_instance_valid(extra):
			extra.visible = lift <= 0.0


## How tall the on-screen keyboard is, in pixels of this viewport. Zero when
## there is none (Windows) or after Back put it away.
func keyboard_px() -> float:
	if _kb_dismissed:
		return 0.0
	if keyboard_override >= 0:
		return float(keyboard_override)
	# Asking a display server with no on-screen keyboard prints a warning.
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	var high: int = DisplayServer.virtual_keyboard_get_height()
	if high <= 0:
		return 0.0
	var window: Vector2 = Vector2(DisplayServer.window_get_size())
	var view: Vector2 = get_viewport().get_visible_rect().size
	return float(high) * view.y / maxf(window.y, 1.0)


## Keeps the card above the keyboard.
func _fit() -> void:
	super._fit()
	var lift: float = keyboard_px()
	if lift <= 0.0 or not is_inside_tree():
		return
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	card.position.y = top_above_keyboard(safe, get_viewport().get_visible_rect().size.y, lift, card.size.y, UiScale.dp(8.0))


## Where the card's top goes so its bottom stays a gap above the keyboard, and
## its top stays on the screen.
static func top_above_keyboard(safe: Rect2, view_height: float, lift: float, card_height: float, gap: float) -> float:
	var floor_y: float = minf(safe.end.y, view_height - lift) - gap
	return maxf(safe.position.y + gap * 0.5, floor_y - card_height)


## Back puts the keyboard away first. A second Back closes the sheet.
func close() -> void:
	if keyboard_px() > 0.0:
		_kb_dismissed = true
		if field.is_inside_tree():
			field.release_focus()
		if keyboard_override < 0 and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
			DisplayServer.virtual_keyboard_hide()
		return
	super.close()


## Cancel closes at once, keyboard or not.
func _close_now() -> void:
	_kb_dismissed = true
	super.close()


## The name as it will be saved.
func clean() -> String:
	return TrackDesign.clean_name(field.text)


func _on_text(_text: String) -> void:
	_problem.visible = false
	var empty: bool = clean().is_empty()
	accept_button.disabled = empty
	accept_button.reason = "Type a name first."


func _accept() -> void:
	if clean().is_empty():
		return
	chosen.emit(clean())


## The save failed: say why and stay open.
func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = true
