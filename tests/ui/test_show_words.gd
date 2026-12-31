# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The words and marks of the show editor and the VIP page: contrast, plain
## words for every effect, color, height and wish, and a shape plus a word for
## every wish state.

const Fixture = preload("res://tests/ui/show_fixture.gd")


func test_swatch_text_meets_contrast() -> void:
	for pair: Array in UiShowWords.pairs():
		var ratio: float = UiPal.contrast(pair[0], pair[1])
		assert_true(ratio >= 4.5, "%s on %s is %.2f" % [str(pair[0]), str(pair[1]), ratio])


func test_every_effect_color_height_has_a_name() -> void:
	for effect: String in Fireworks.EFFECTS:
		assert_false(UiShowWords.effect_name(effect).is_empty())
		assert_true(UiShowIcons.has(UiShowIcons.of_effect(effect)), "%s has an icon" % effect)
		assert_true(UiShowWords.EFFECT_BLURBS.has(effect), "%s has a blurb" % effect)
	for color: String in Fireworks.COLORS:
		assert_false(UiShowWords.color_name(color).is_empty())
		assert_true(UiShowIcons.MARKS.has(color))
		assert_true(UiShowIcons.has(StringName("sw_" + color)), "%s has a swatch icon" % color)
	for height: String in Fireworks.HEIGHTS:
		assert_false(UiShowWords.height_name(height).is_empty())


func test_every_color_has_its_own_mark() -> void:
	var seen: Dictionary[String, bool] = {}
	for color: String in Fireworks.COLORS:
		var mark: String = UiShowIcons.MARKS[color]
		assert_false(seen.has(mark), "marks are unique: %s" % mark)
		seen[mark] = true


func test_every_effect_icon_is_in_the_icon_list() -> void:
	for name: String in UiShowIcons.NAMES:
		assert_true(UiIcons.NAMES.has(name), "%s is in UiIcons.NAMES" % name)


func test_fit_height_picks_an_allowed_height() -> void:
	for effect: String in Fireworks.EFFECTS:
		for height: String in Fireworks.HEIGHTS:
			var fit: String = UiShowWords.fit_height(effect, height)
			assert_true(Fireworks.effect_allows(effect, fit), "%s at %s fits to %s" % [effect, height, fit])
			if Fireworks.effect_allows(effect, height):
				assert_eq(fit, height)


func test_clock_text() -> void:
	assert_eq(UiShowWords.clock_text(0), "0:00")
	assert_eq(UiShowWords.clock_text(61500), "1:01.5")


func test_wish_marks_have_shape_and_word() -> void:
	var icons: Dictionary[StringName, bool] = {}
	var words: Dictionary[String, bool] = {}
	for state: String in ["open", "met", "failed"]:
		var mark: Dictionary = UiShowWords.wish_state(state)
		assert_false(str(mark["word"]).is_empty())
		assert_true(UiIcons.NAMES.has(str(mark["icon"])), "%s has a drawn icon" % state)
		assert_false(icons.has(mark["icon"]), "each state has its own shape")
		assert_false(words.has(str(mark["word"])), "each state has its own word")
		icons[mark["icon"]] = true
		words[str(mark["word"])] = true


func test_wish_sentences() -> void:
	var park: Park = Fixture.park(1)
	for d: Dictionary in [
		{"kind": "ride", "category": "thrill", "excitement": 450, "state": "open"},
		{"kind": "ride", "category": "gentle", "excitement": 0, "state": "open"},
		{"kind": "eat", "item": "", "state": "open"},
		{"kind": "clean", "state": "met"},
		{"kind": "queue", "state": "failed"},
	]:
		var text: String = UiShowWords.wish_text(park, d)
		assert_false(text.is_empty())
		assert_false(text.contains("--") or text.contains("\u2014"), "plain words: %s" % text)
		assert_ne(text, "A wish we could not read.", str(d))


func test_results_in_words() -> void:
	assert_true(UiShowWords.result_text("praise", 3, 3).contains("loved"))
	assert_true(UiShowWords.result_text("snub", 0, 3).contains("unhappy"))
	assert_true(UiShowWords.result_text("nothing", 1, 3).contains("1 of 3"))
	assert_eq(UiShowWords.result_text("", 0, 0), "")


func test_usable_follows_the_park() -> void:
	var park: Park = Fixture.park(0)
	assert_true(UiShowWords.usable(park), "the sandbox offers launch pads")
	assert_true(UiShowWords.can_place_pad(park))
	var defs: DefLibrary = DefLoader.new().load_all()
	var plain: Park = Park.new(defs, 3)
	plain.scenario.start(plain, defs.scenario("clover_meadow_slice"))
	assert_false(UiShowWords.usable(plain), "a park that cannot build pads and has no show")


func test_cash_limit() -> void:
	var park: Park = Fixture.park(0)
	assert_eq(UiShowWords.cash_limit(park), park.finance.cash if park.finance.enabled else -1)
