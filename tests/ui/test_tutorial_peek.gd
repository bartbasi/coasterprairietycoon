# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A tap on the short tutorial card opens the words; a second tap closes them.


func test_toggle_peek_opens_and_closes_the_words() -> void:
	var tutorial: UiTutorial = UiTutorial.new()
	tutorial._short = true
	tutorial._details.visible = false
	tutorial.toggle_peek()
	assert_true(tutorial._peek, "the first tap opens the words")
	assert_true(tutorial._details.visible, "the words show")
	assert_false(tutorial._short, "the card is no longer short")
	tutorial.toggle_peek()
	assert_false(tutorial._peek, "the second tap closes them")
	assert_false(tutorial._details.visible, "the words hide again")
	assert_true(tutorial._short, "the card is short again")
	tutorial.free()


func test_toggle_peek_does_nothing_on_a_full_card() -> void:
	var tutorial: UiTutorial = UiTutorial.new()
	tutorial._short = false
	tutorial._peek = false
	tutorial._details.visible = true
	tutorial.toggle_peek()
	assert_false(tutorial._peek, "a full card stays full")
	assert_true(tutorial._details.visible, "the words stay")
	tutorial.free()


## At large text a chip in a sideways list sits half outside the list. The
## finger must point at the part that shows, not at the middle of the chip,
## which would be outside the card.
func test_the_finger_points_at_the_part_of_a_control_that_shows() -> void:
	var tutorial: UiTutorial = UiTutorial.new()
	var holder: Control = Control.new()
	holder.size = Vector2(1000.0, 400.0)
	var scroll: ScrollContainer = UiKit.scroll(true)
	scroll.position = Vector2(100.0, 50.0)
	scroll.size = Vector2(300.0, 100.0)
	holder.add_child(scroll)
	var row: Control = Control.new()
	row.custom_minimum_size = Vector2(900.0, 100.0)
	scroll.add_child(row)
	var chip: Control = Control.new()
	chip.position = Vector2(250.0, 0.0)
	chip.size = Vector2(400.0, 100.0)
	row.add_child(chip)
	var shown: Rect2 = tutorial._visible_part(chip)
	assert_true(shown.size.x > 2.0, "some of it shows")
	assert_true(scroll.get_global_rect().encloses(shown), "the part is inside the list: %s" % str(shown))
	assert_true(chip.get_global_rect().encloses(shown), "and on the chip")
	assert_near(shown.size.x, 50.0, 0.01)
	holder.free()
	tutorial.free()
