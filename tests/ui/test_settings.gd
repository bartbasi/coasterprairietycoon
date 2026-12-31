# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Settings take only values of the right type and range.


func before_each() -> void:
	UiSettings.persist = false
	UiSettings.music = UiSettings.MUSIC_DEFAULT
	UiSettings.effects = 0.8
	UiSettings.crowd = 0.7
	UiSettings.text_percent = 100
	UiSettings.mirror = false
	UiSettings.reduce_motion = false


func after_each() -> void:
	UiSettings.text_percent = 100
	UiSettings.reduce_motion = false
	UiSettings.apply_scale()
	UiSettings.persist = true


func test_good_values_are_taken() -> void:
	UiSettings.apply({"music": 0.5, "effects": 1, "crowd": 0.0, "text_size": 150.0, "mirror": true, "reduce_motion": true})
	assert_near(UiSettings.music, 0.5, 0.0001)
	assert_near(UiSettings.effects, 1.0, 0.0001)
	assert_near(UiSettings.crowd, 0.0, 0.0001)
	assert_eq(UiSettings.text_percent, 150)
	assert_true(UiSettings.mirror)
	assert_true(UiSettings.reduce_motion)
	assert_near(UiScale.text_scale, 1.5, 0.0001)


func test_bad_values_keep_the_defaults() -> void:
	UiSettings.apply({"music": "loud", "effects": NAN, "crowd": [1], "text_size": 133, "mirror": 1, "reduce_motion": "yes"})
	assert_near(UiSettings.music, 0.55, 0.0001)
	assert_near(UiSettings.effects, 0.8, 0.0001)
	assert_near(UiSettings.crowd, 0.7, 0.0001)
	assert_eq(UiSettings.text_percent, 100)
	assert_false(UiSettings.mirror)
	assert_false(UiSettings.reduce_motion)


func test_the_old_default_music_moves_up_and_a_chosen_level_stays() -> void:
	# A file from before the new mix, with the old default: never chosen.
	UiSettings.apply({"music": 0.25, "effects": 0.8})
	assert_near(UiSettings.music, 0.55, 0.0001)
	# Chosen by the player before the new mix.
	for level: float in [0.0, 0.2, 0.3, 1.0]:
		UiSettings.apply({"music": level})
		assert_near(UiSettings.music, level, 0.0001)
	# The same number, chosen since the new mix.
	UiSettings.apply({"music": 0.25, "mix": 2})
	assert_near(UiSettings.music, 0.25, 0.0001)


func test_the_music_default_is_the_directors() -> void:
	assert_near(UiSettings.MUSIC_DEFAULT, float(AudioDirector.DEFAULT_LEVELS["music"]), 0.0001)


func test_levels_are_clamped() -> void:
	UiSettings.apply({"music": 7.0, "effects": -3.0})
	assert_near(UiSettings.music, 1.0, 0.0001)
	assert_near(UiSettings.effects, 0.0, 0.0001)


func test_text_size_must_be_a_whole_number() -> void:
	UiSettings.apply({"text_size": 125.5})
	assert_eq(UiSettings.text_percent, 100)


func test_graphics_takes_a_whole_level_and_nothing_else() -> void:
	UiSettings.graphics = UiSettings.GRAPHICS_AUTO
	UiSettings.apply({"graphics": 2.0})
	assert_eq(UiSettings.graphics, UiSettings.GRAPHICS_LOW)
	UiSettings.apply({"graphics": 1})
	assert_eq(UiSettings.graphics, UiSettings.GRAPHICS_HIGH)
	for bad: Variant in [3, -1, 1.5, "low", NAN, [1], null]:
		UiSettings.apply({"graphics": bad})
		assert_eq(UiSettings.graphics, UiSettings.GRAPHICS_HIGH, "ignored: %s" % str(bad))
	UiSettings.graphics = UiSettings.GRAPHICS_AUTO


func test_the_graphics_row_picks_a_level_and_says_what_it_does() -> void:
	UiSettings.graphics = UiSettings.GRAPHICS_AUTO
	var panel: UiSettingsPanel = UiSettingsPanel.new(null)
	var words: Label = panel.find_child("graphics_words", true, false) as Label
	assert_not_null(words)
	assert_true(words.text.contains("Starts at High"), words.text)
	var chips: Dictionary = {}
	for node: Node in panel.find_children("*", "Control", true, false):
		if node is UiButton and UiSettings.GRAPHICS_NAMES.has((node as UiButton).label):
			chips[(node as UiButton).label] = node
	assert_eq(chips.size(), 3)
	assert_true((chips["Auto"] as UiButton).active)
	(chips["Low"] as UiButton).pressed.emit()
	assert_eq(UiSettings.graphics, UiSettings.GRAPHICS_LOW)
	panel.free()
	UiSettings.graphics = UiSettings.GRAPHICS_AUTO
