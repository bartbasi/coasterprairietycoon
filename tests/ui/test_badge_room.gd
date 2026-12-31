# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A grey button's no-entry sign keeps clear of its words, and the button keeps its
## width when it turns grey.

var nodes: Array[Node] = []


func after_each() -> void:
	for n: Node in nodes:
		if is_instance_valid(n):
			n.free()
	nodes.clear()


func _button(text: String, w: float, h: float) -> UiButton:
	var b: UiButton = UiKit.button(text, UiButton.Look.PRIMARY, &"", 120.0, 56.0)
	nodes.append(b)
	b.size = Vector2(w, h)
	return b


func _parts(b: UiButton) -> Array:
	var font: Font = UiFont.bold()
	var fsize: int = UiScale.sp(b.font_sp)
	var pad: float = UiScale.dp(4.0)
	var inner: Rect2 = Rect2(Vector2(pad, pad), b.size - Vector2(pad, pad) * 2.0)
	return [font, fsize, inner]


func test_the_words_keep_clear_of_the_sign_within_the_same_width() -> void:
	for text: String in ["Connect for me", "Place entrance", "Connect what I can", "Place entrance and exit, connect, open"]:
		var b: UiButton = _button(text, 0.0, 0.0)
		var width_on: float = b.get_combined_minimum_size().x
		b.disabled = true
		b.reason = "Still looking for a way."
		assert_eq(b.get_combined_minimum_size().x, width_on, "%s: the same width grey" % text)
		var parts: Array = _parts(b)
		var font: Font = parts[0]
		var fsize: int = parts[1]
		# The width the layout gives it: its words and a little room, as on the card.
		b.size = Vector2(maxf(width_on, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + UiScale.dp(60.0)), UiScale.dp(56.0))
		parts = _parts(b)
		var room: Array = b.badge_room(parts[2], font, fsize, text)
		var area: Rect2 = room[0]
		var sign_x: float = b.size.x - minf(b.size.x, b.size.y) * b.badge_scale - UiScale.dp(3.0)
		assert_true(area.end.x <= sign_x, "%s: the words end before the sign (%.0f, %.0f)" % [text, area.end.x, sign_x])
		assert_true(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(room[1])).x <= area.size.x + 0.5, "%s: and fit there whole" % text)
		assert_true(int(room[1]) >= roundi(fsize * 0.82), "no smaller than 82%")


func test_a_button_that_is_on_keeps_its_words_where_they_were() -> void:
	var b: UiButton = _button("Connect for me", 400.0, 120.0)
	var parts: Array = _parts(b)
	var room: Array = b.badge_room(parts[2], parts[0], parts[1], "Connect for me")
	assert_eq(room[0], parts[2])
	assert_eq(int(room[1]), int(parts[1]))
