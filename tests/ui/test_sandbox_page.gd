# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The sandbox setup page (UX 10.2a): defaults that make a good park, every
## choice the simulation accepts and no other, the picture that follows the
## choices, the dice, money off hiding what money does, Start and the
## ready-made meadow.

const Probe = preload("res://tests/ui/layout_probe.gd")

var defs: DefLibrary


func before_each() -> void:
	defs = DefLoader.new().load_all()


func after_each() -> void:
	Probe.reset()
	UiScale.k = 1.0


func _page(options: Dictionary = {}, saved: int = 0) -> UiSandboxPage:
	return UiSandboxPage.new(defs.scenario("sandbox_meadow"), options, saved)


func _active(page: UiSandboxPage, key: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for chip: Node in page.chips[key].get_children():
		if (chip as UiButton).active:
			out.append((chip as UiButton).label)
	return out


func test_every_word_table_covers_every_choice_the_simulation_takes() -> void:
	for n: int in ScenarioDef.SANDBOX_SIZES:
		assert_true(UiSandboxWords.SIZE_WORDS.has(n), "size %d has a word" % n)
	for id: String in ScenarioDef.SANDBOX_TERRAINS:
		assert_true(UiSandboxWords.LAND_WORDS.has(id), "land %s has words" % id)
	for id: String in ScenarioDef.SANDBOX_CLIMATES:
		assert_true(UiSandboxWords.CLIMATE_WORDS.has(id), "climate %s has words" % id)
	for id: String in ScenarioDef.SANDBOX_ADMISSIONS:
		assert_true(UiSandboxWords.ADMISSION_WORDS.has(id), "admission %s has words" % id)
	for id: String in ScenarioDef.SANDBOX_RESEARCH:
		assert_true(UiSandboxWords.RESEARCH_WORDS.has(id), "research %s has words" % id)
	assert_true(UiSandboxWords.CASH_STEPS.has(int(ScenarioDef.SANDBOX_DEFAULTS["cash"])), "the default cash is on the ladder")
	assert_true(UiSandboxWords.LOAN_STEPS.has(int(ScenarioDef.SANDBOX_DEFAULTS["max_loan"])), "the default loan is on the ladder")
	for cents: int in UiSandboxWords.CASH_STEPS:
		assert_eq(int(ScenarioDef.sandbox_choices({"cash": cents})["cash"]), cents, "cash %d is accepted as it is" % cents)
	for cents: int in UiSandboxWords.LOAN_STEPS:
		assert_eq(int(ScenarioDef.sandbox_choices({"max_loan": cents})["max_loan"]), cents, "loan %d is accepted as it is" % cents)


func test_the_defaults_start_a_good_park_at_once() -> void:
	var page: UiSandboxPage = _page()
	var got: Array = []
	page.start_pressed.connect(func(options: Dictionary) -> void: got.append(options))
	page.start_button.pressed.emit()
	assert_eq(got.size(), 1, "Start sends the choices")
	var options: Dictionary = got[0]
	assert_eq(ScenarioDef.sandbox_choices(options), options, "they are already checked")
	assert_eq(int(options["size"]), 64)
	assert_eq(str(options["terrain"]), "hills")
	assert_true(bool(options["money"]))
	assert_true(int(options["seed"]) >= 100000 and int(options["seed"]) <= 999999, "a six digit map number")
	var scenario: ScenarioDef = ScenarioDef.make_sandbox(options)
	assert_eq(scenario.map_size, Vector2i(64, 64))
	assert_true(scenario.sandbox)
	page.free()


func test_one_chip_is_lit_for_each_choice() -> void:
	var page: UiSandboxPage = _page({"size": 96, "terrain": "island", "climate": "dry_heat", "admission": "both", "research": "scratch", "money": false})
	for key: String in ["size", "terrain", "climate", "admission", "research", "money"]:
		assert_eq(_active(page, key).size(), 1, "%s has one lit chip: %s" % [key, str(_active(page, key))])
	assert_eq(_active(page, "size")[0], "Big 96")
	assert_eq(_active(page, "terrain")[0], "Island")
	assert_eq(_active(page, "money")[0], "Money off")
	page.free()


func test_a_chip_changes_the_choice_and_its_line() -> void:
	var page: UiSandboxPage = _page()
	var seen: Array = []
	page.choices_changed.connect(func(options: Dictionary) -> void: seen.append(options))
	var lake: UiButton = page.chips["terrain"].get_child(2) as UiButton
	assert_eq(lake.label, "Lake")
	lake.pressed.emit()
	assert_eq(str(page.choices["terrain"]), "lake")
	assert_eq(page.notes["terrain"].text, UiSandboxWords.line_of(UiSandboxWords.LAND_WORDS, "lake"))
	assert_eq(_active(page, "terrain")[0], "Lake")
	assert_eq(seen.size(), 1, "the shell hears about it")
	var huge: UiButton = page.chips["size"].get_child(5) as UiButton
	huge.pressed.emit()
	assert_eq(int(page.choices["size"]), 128)
	assert_eq(page.notes["size"].text, "128 by 128 tiles, about 512 m across.")
	page.free()


func test_money_off_hides_what_money_does() -> void:
	var page: UiSandboxPage = _page()
	assert_true(page._money_more.visible and page._admission_card.visible)
	page.pick("money", false)
	assert_false(page._money_more.visible, "no cash or loan steppers")
	assert_false(page._admission_card.visible, "nobody pays, so there is no admission choice")
	var scenario: ScenarioDef = ScenarioDef.make_sandbox(page.choices)
	assert_false(scenario.money)
	assert_eq(scenario.cash, 0)
	page.pick("money", true)
	assert_true(page._money_more.visible and page._admission_card.visible)
	page.free()


func test_the_steppers_set_cash_and_the_loan() -> void:
	var page: UiSandboxPage = _page()
	var loan: int = int(page.choices["max_loan"])
	page.loan_stepper._nudge(1)
	assert_true(int(page.choices["max_loan"]) > loan, "the next step up")
	page.cash_stepper._nudge(-1)
	assert_true(int(page.choices["cash"]) < int(ScenarioDef.SANDBOX_DEFAULTS["cash"]))
	page.free()


func test_the_dice_rolls_a_new_map_and_keeps_the_choices() -> void:
	var page: UiSandboxPage = _page({"terrain": "valley", "size": 80, "seed": 424242})
	assert_eq(int(page.choices["seed"]), 424242, "a given seed is kept")
	var moved: bool = false
	for i: int in 3:
		page.dice_button.pressed.emit()
		if int(page.choices["seed"]) != 424242:
			moved = true
			break
	assert_true(moved, "the seed changed")
	assert_eq(str(page.choices["terrain"]), "valley")
	assert_eq(int(page.choices["size"]), 80)
	assert_true(page.caption_label.text.contains(str(page.choices["seed"])), "the number is on screen: %s" % page.caption_label.text)
	page.free()


func test_the_picture_follows_the_choices() -> void:
	var page: UiSandboxPage = _page({"seed": 7})
	var picture: UiSandboxPicture = page.picture
	picture.finish_now()
	assert_true(picture.is_ready())
	var first: String = picture.key
	assert_eq(first, "64|hills|7")
	page.pick("terrain", "mountain")
	assert_true(picture.is_busy(), "a new picture is on its way")
	assert_false(picture.is_ready(), "the old one is not called ready")
	picture.finish_now()
	assert_true(picture.is_ready())
	assert_eq(picture.key, "64|mountain|7")
	# Climate and money change nothing about the land: no new picture.
	page.pick("climate", "dry_heat")
	page.pick("money", false)
	assert_false(picture.is_busy(), "the land did not change")
	page.free()


func test_the_picture_paints_in_slices_and_ends_with_the_right_land() -> void:
	var picture: UiSandboxPicture = UiSandboxPicture.new(100.0)
	picture.show_choices({"size": 128, "terrain": "lake", "seed": 3}, true)
	var frames: int = 0
	# The ground is read on a worker task, so a frame can find it not done yet.
	while picture.is_busy() and frames < 2000:
		picture._process(0.02)
		OS.delay_msec(2)
		frames += 1
	assert_false(picture.is_busy(), "finished in %d frames" % frames)
	assert_true(picture.is_ready())
	assert_eq(picture.key, "128|lake|3")
	# A change in the middle of a picture starts over from the new choices.
	var again: UiSandboxPicture = UiSandboxPicture.new(100.0)
	again.show_choices({"size": 96, "terrain": "hills", "seed": 1}, true)
	again._process(0.02)
	again.show_choices({"size": 32, "terrain": "flat", "seed": 2}, true)
	for i: int in 1000:
		again._process(0.02)
		OS.delay_msec(2)
		if again.is_ready():
			break
	assert_eq(again.key, "32|flat|2", "the old job was dropped")
	assert_true(again.is_ready())
	picture.free()
	again.free()


func test_the_picture_waits_for_the_choices_to_settle() -> void:
	var picture: UiSandboxPicture = UiSandboxPicture.new(100.0)
	picture.show_choices({"size": 48, "terrain": "hills", "seed": 1}, true)
	picture.finish_now()
	picture.show_choices({"size": 48, "terrain": "lake", "seed": 1})
	picture._process(0.01)
	assert_eq(picture.key, "48|hills|1", "not started yet: the finger may still be moving")
	picture._process(0.2)
	assert_eq(picture.key, "48|lake|1", "started after the pause")
	picture.free()


func test_different_land_gives_a_different_picture() -> void:
	var seen: Dictionary[int, String] = {}
	for terrain: String in ScenarioDef.SANDBOX_TERRAINS:
		var art: UiMapArt = UiMapArt.new(ScenarioDef.make_sandbox({"size": 64, "terrain": terrain, "seed": 11}))
		var hash_value: int = art.finish().get_data().hex_encode().hash()
		assert_false(seen.has(hash_value), "%s looks like %s" % [terrain, seen.get(hash_value, "")])
		seen[hash_value] = terrain


func test_the_ready_made_meadow_is_one_tap_and_may_be_missing() -> void:
	var page: UiSandboxPage = _page()
	var count: Array = [0]
	page.meadow_pressed.connect(func() -> void: count[0] += 1)
	assert_not_null(page.meadow_button)
	assert_true(page.meadow_button.label.contains("Wide Meadow"), page.meadow_button.label)
	page.meadow_button.pressed.emit()
	assert_eq(count[0], 1)
	page.free()
	var bare: UiSandboxPage = UiSandboxPage.new(null)
	assert_null(bare.meadow_button, "no meadow definition, no card")
	bare.free()


func test_the_saved_parks_card_shows_only_when_there_are_some() -> void:
	var none: UiSandboxPage = _page()
	assert_null(none.saves_button)
	none.free()
	var some: UiSandboxPage = _page({}, 2)
	assert_not_null(some.saves_button)
	var asked: Array = [0]
	some.saves_pressed.connect(func() -> void: asked[0] += 1)
	some.saves_button.pressed.emit()
	assert_eq(asked[0], 1)
	some.free()


func test_every_button_is_big_enough_on_every_device() -> void:
	var minimum_dp: float = UiScale.MIN_TOUCH_DP - 0.5
	for device: Array in Probe.DEVICES:
		Probe.use(device)
		for text_scale: float in [1.0, 2.0]:
			UiScale.text_scale = text_scale
			var page: UiSandboxPage = _page({}, 1)
			var count: int = 0
			for button: UiButton in Probe.buttons(page):
				count += 1
				var need: Vector2 = button.custom_minimum_size
				var name_text: String = button.label if not button.label.is_empty() else str(button.icon)
				assert_true(need.x >= UiScale.dp(minimum_dp) and need.y >= UiScale.dp(minimum_dp), "%s x%.1f: '%s' asks for %s" % [device[0], text_scale, name_text, str(need)])
			assert_true(count >= 25, "%s x%.1f: %d buttons" % [device[0], text_scale, count])
			page.free()
