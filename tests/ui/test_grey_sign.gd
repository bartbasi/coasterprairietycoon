# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A grey button that has a reason to tell on tap wears the no-entry sign, so it never
## looks dead. A grey button with no reason has nothing to say and wears none.


func test_a_grey_button_with_a_reason_wears_the_sign() -> void:
	var button: UiButton = UiButton.new()
	button.label = "Move"
	button.disabled = true
	assert_eq(button.shown_badge(), &"", "no reason, no sign")
	button.reason = "It is broken. Wait for the mechanic."
	assert_eq(button.shown_badge(), &"no")
	button.disabled = false
	assert_eq(button.shown_badge(), &"", "an enabled button wears none")
	button.disabled = true
	button.badge = &"lock"
	assert_eq(button.shown_badge(), &"lock", "a badge of its own stays")
	button.free()
