# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The bright look: icons, tones, the build menu pictures, and the HUD motion.


func after_each() -> void:
	UiScale.reduce_motion = false
	UiThumbs.cache.clear()


func test_every_icon_has_two_colors() -> void:
	for icon_name: String in UiIcons.NAMES:
		var pair: Array[Color] = UiIcons.native(StringName(icon_name))
		assert_eq(pair.size(), 2, "%s has a main and an accent color" % icon_name)
	# One without an entry still gets a pair.
	assert_eq(UiIcons.native(&"nothing").size(), 2)


func test_signal_icons_show_on_white() -> void:
	# Icons that carry a state need enough contrast against the face.
	for icon_name: StringName in [&"check", &"no", &"warn", &"lock", &"close"]:
		var main: Color = UiIcons.native(icon_name)[0]
		assert_true(UiTheme.contrast(main, UiPal.PAPER) >= 3.0, "%s on white is %.2f" % [icon_name, UiTheme.contrast(main, UiPal.PAPER)])


func test_every_tone_keeps_text_readable() -> void:
	for tone_name: StringName in [&"build", &"path", &"scenery", &"money", &"danger", &"violet", &"mint", &"white", &""]:
		var colors: Array[Color] = UiPal.tone(tone_name)
		assert_true(UiPal.contrast(colors[2], colors[0]) >= 4.5, "tone %s text on face is %.2f" % [tone_name, UiPal.contrast(colors[2], colors[0])])


func test_button_with_a_tone_is_still_a_target() -> void:
	var button: UiButton = UiKit.button("Build", UiButton.Look.NORMAL, &"build", 56.0, 56.0)
	button.tone = &"build"
	assert_true(button.custom_minimum_size.y >= UiScale.dp(48.0))
	assert_true(button.custom_minimum_size.x >= UiScale.dp(48.0))
	button.free()


func test_picture_cache_has_a_limit_and_drops_the_oldest() -> void:
	var image: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
	for i: int in UiThumbs.MAX_CACHE + 5:
		UiThumbs.remember("k%d" % i, ImageTexture.create_from_image(image))
	assert_eq(UiThumbs.cache.size(), UiThumbs.MAX_CACHE)
	assert_false(UiThumbs.cache.has("k0"), "the oldest is gone")
	assert_true(UiThumbs.cache.has("k%d" % (UiThumbs.MAX_CACHE + 4)), "the newest stays")


func test_no_picture_is_asked_for_when_nothing_can_draw() -> void:
	# Headless runs draw nothing, so a screen keeps its icon.
	assert_false(UiThumbs.available())
	var holder: Node = Node.new()
	assert_null(UiThumbs.texture(holder, "carousel", {}, Vector3.ONE))
	holder.free()


func test_catalog_entries_say_which_model_to_draw() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var entries: Array[Dictionary] = UiCatalog.build_entries(null, defs)
	assert_true(entries.size() > 10, "there are things to build")
	for entry: Dictionary in entries:
		assert_true(entry.has("stat") and entry.has("model") and entry.has("params") and entry.has("size"), "%s has the picture keys" % entry["id"])
		if bool(entry["tracked"]):
			assert_eq(str(entry["model"]), "", "a tracked coaster has a painted picture")
		else:
			assert_false(str(entry["model"]).is_empty(), "%s names a model" % entry["id"])
		assert_false(str(entry["stat"]).is_empty(), "%s has a stat line" % entry["id"])


func test_build_tabs_have_icons() -> void:
	for group: String in UiCatalog.BUILD_GROUPS + UiCatalog.SCENERY_GROUPS:
		assert_ne(UiCatalog.group_icon(group), &"star", "%s has its own icon" % group)


func test_cash_counts_up_unless_motion_is_off() -> void:
	var hud: UiHud = UiHud.new()
	hud.rebuild(UiScale.Form.COMPACT, false)
	hud.show_numbers({"cash": 100000})
	assert_eq(hud.cash_button.label, "$1,000", "the first number shows at once")
	hud.show_numbers({"cash": 500000})
	assert_eq(hud.cash_button.label, "$1,000", "the new number is not there yet")
	hud._process(5.0)
	assert_eq(hud.cash_button.label, "$5,000", "it arrives")
	UiScale.reduce_motion = true
	hud.show_numbers({"cash": 900000})
	assert_eq(hud.cash_button.label, "$9,000", "reduce motion shows it at once")
	hud.free()


func test_toast_shows_a_check_for_a_done_line() -> void:
	var hud: UiHud = UiHud.new()
	hud.rebuild(UiScale.Form.COMPACT, false)
	hud.show_toast("Done: Open a food stall.")
	assert_eq(hud.toast_icon.icon, &"check")
	hud.show_toast("Saved.")
	assert_eq(hud.toast_icon.icon, &"info")
	hud.free()


func test_a_day_card_looks_the_same_at_midnight_and_at_noon() -> void:
	ModelStyle.set_night(0.0)
	var noon: ShaderMaterial = UiThumbs.day_material()
	var noon_grade: Variant = noon.get_shader_parameter("night_grade")
	var noon_shade: Variant = noon.get_shader_parameter("shade_color")
	ModelStyle.set_night(1.0)
	var midnight: ShaderMaterial = UiThumbs.day_material()
	assert_eq(float(midnight.get_shader_parameter("night")), 0.0, "no night in a day card")
	assert_eq(midnight.get_shader_parameter("night_grade"), noon_grade, "same grade")
	assert_eq(midnight.get_shader_parameter("shade_color"), noon_shade, "same shade")
	assert_true(midnight == noon, "one material, the clock does not rebuild it")
	assert_true(midnight != ModelStyle.shared("solid"), "not the park's own material")
	ModelStyle.set_night(0.0)
