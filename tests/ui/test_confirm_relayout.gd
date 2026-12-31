# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A question card made again for a new screen keeps its two button objects, so
## code that listens to their presses (cancel_button.pressed) still hears them.


func after_each() -> void:
	UiScale.k = 1.0


func test_the_buttons_are_the_same_after_a_change_of_scale() -> void:
	UiScale.k = 2.316
	var card: UiConfirm = UiConfirm.new("Open Ride?", "It is ready.", "Open it", "Not yet")
	var cancel: UiButton = card.cancel_button
	var accept: UiButton = card.accept_button
	var heard: Array[int] = [0, 0]
	cancel.pressed.connect(func() -> void: heard[0] += 1)
	card.accepted.connect(func() -> void: heard[1] += 1)
	var width_before: float = cancel.custom_minimum_size.x
	UiScale.k = 3.136
	card.relayout()
	assert_eq(card.cancel_button, cancel, "the same Not yet button")
	assert_eq(card.accept_button, accept, "the same Open it button")
	assert_true(cancel.custom_minimum_size.x > width_before, "refitted to the new scale")
	assert_eq(cancel.get_parent(), accept.get_parent(), "both stand in the new row")
	assert_not_null(cancel.get_parent())
	cancel.pressed.emit()
	assert_eq(heard[0], 1, "a listener of the old button hears the new press")
	card.free()
