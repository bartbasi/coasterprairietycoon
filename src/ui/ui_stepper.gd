# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiStepper
extends HBoxContainer
## Minus, value, plus (UX 1.3). Each end is 48 by 48 dp and repeats while held.

signal changed(value: int)

var value: int = 0
var minimum: int = 0
var maximum: int = 100
var step: int = 1
## Turns the number into text. Takes the value, returns a String.
var format: Callable = Callable()
## Why an end is off for a reason other than the range (no room for another
## train, say). Empty means the range alone decides.
var plus_block: String = ""
var minus_block: String = ""
var _minus: UiButton
var _plus: UiButton
var _shown: Label


func _init() -> void:
	add_theme_constant_override(&"separation", roundi(UiScale.dp(4.0)))
	_minus = UiButton.new("", &"minus", 48.0, 48.0)
	_minus.hold_repeat = true
	_minus.first_on_lift = true
	_minus.pressed.connect(func() -> void: _nudge(-1))
	add_child(_minus)
	_shown = Label.new()
	_shown.custom_minimum_size = Vector2(UiScale.dp(72.0), UiScale.dp(48.0))
	_shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shown.add_theme_font_override(&"font", UiFont.bold())
	_shown.add_theme_font_size_override(&"font_size", UiScale.sp(16.0))
	_shown.add_theme_color_override(&"font_color", UiPal.INK)
	add_child(_shown)
	_plus = UiButton.new("", &"plus", 48.0, 48.0)
	_plus.hold_repeat = true
	_plus.first_on_lift = true
	_plus.pressed.connect(func() -> void: _nudge(1))
	add_child(_plus)


func setup(low: int, high: int, by: int, start: int, formatter: Callable = Callable()) -> void:
	minimum = low
	maximum = high
	step = by
	format = formatter
	set_value(start)


## Sets the value without sending `changed`.
func set_value(v: int) -> void:
	value = clampi(v, minimum, maximum)
	_shown.text = str(format.call(value)) if format.is_valid() else str(value)
	_minus.disabled = value <= minimum or not minus_block.is_empty()
	_plus.disabled = value >= maximum or not plus_block.is_empty()
	_minus.reason = minus_block
	_plus.reason = plus_block


## Greys one end with the reason in words (shown on a tap), or frees it when
## words is empty. The value stays.
func block(plus: bool, words: String) -> void:
	if plus:
		plus_block = words
	else:
		minus_block = words
	set_value(value)


func set_enabled(on: bool) -> void:
	if not on:
		_minus.disabled = true
		_plus.disabled = true
	else:
		set_value(value)


func _nudge(direction: int) -> void:
	var before: int = value
	set_value(value + direction * step)
	if value != before:
		changed.emit(value)
