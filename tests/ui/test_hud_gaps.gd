# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The park rating chip, the light phase sign and date popover, and the Follow
## switch of a person's panel (UX 7.1, 3.2, 8.3, 8.4).

var shell: UiAppShell
var nodes: Array[Node] = []


class FakePerson extends UiInfoPanel:
	var gone_now: bool = false
	var at: Vector3 = Vector3(4.0, 0.0, 4.0)

	func gone() -> bool:
		return gone_now

	func position_in_world() -> Vector3:
		return at


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	if shell != null and is_instance_valid(shell):
		shell.free()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func _screen() -> UiParkScreen:
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = DefLoader.new().load_all()
	shell._setup(false)
	shell._begin_new("clover_meadow_slice")
	return shell.park_screen


func _hud() -> UiHud:
	var hud: UiHud = UiHud.new()
	hud.rebuild(UiScale.Form.COMPACT, false)
	nodes.append(hud)
	return hud


func _numbers(extra: Dictionary) -> Dictionary:
	var data: Dictionary = {"cash": 1000, "guests": 5, "date": "Jan 1 Y1", "goal": "", "goal_sub": "", "weather": {}, "speed": 1, "can_undo": false, "unread": 0}
	data.merge(extra, true)
	return data


func test_the_rating_chip_shows_once_the_rating_is_live_and_opens_the_page() -> void:
	var hud: UiHud = _hud()
	hud.show_numbers(_numbers({"rating": -1}))
	assert_false(hud.rating_button.visible)
	hud.show_numbers(_numbers({"rating": 712}))
	assert_true(hud.rating_button.visible)
	assert_eq(hud.rating_button.label, "712")
	assert_true(hud.rating_button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	var asked: Array[StringName] = []
	hud.action.connect(func(id: StringName) -> void: asked.append(id))
	hud.rating_button.pressed.emit()
	assert_eq(asked, [&"rating"] as Array[StringName])
	hud.show_numbers(_numbers({"rating": 640}))
	assert_eq(hud.rating_button.label, "640", "a new value is shown")


func test_the_four_phases_have_four_different_shapes_and_words() -> void:
	var seen: Dictionary = {}
	for phase: String in ["dawn", "day", "dusk", "night"]:
		seen[UiHud.phase_icon_name(phase)] = true
	assert_eq(seen.size(), 4, "four shapes, not four colors")
	assert_eq(UiHud.phase_word("dawn"), "Morning")
	assert_eq(UiHud.phase_word("day"), "Day")
	assert_eq(UiHud.phase_word("dusk"), "Evening")
	assert_eq(UiHud.phase_word("night"), "Night")
	var hud: UiHud = _hud()
	hud.show_numbers(_numbers({"phase": ""}))
	assert_false(hud.phase_icon.visible, "a park without a night shows no sign")
	hud.show_numbers(_numbers({"phase": "night"}))
	assert_true(hud.phase_icon.visible)
	assert_eq(hud.phase_icon.icon, &"moon")
	hud.show_numbers(_numbers({"phase": "dawn"}))
	assert_eq(hud.phase_icon.icon, &"dawn")


func test_a_tap_on_the_date_chip_asks_for_the_popover_and_is_big_enough() -> void:
	var hud: UiHud = _hud()
	var asked: Array[StringName] = []
	hud.action.connect(func(id: StringName) -> void: asked.append(id))
	var tap: Button = hud.date_card.get_node("DateTap") as Button
	tap.pressed.emit()
	assert_eq(asked, [&"date"] as Array[StringName])
	assert_true(hud.date_card.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)


func test_the_date_popover_says_the_full_date_and_the_phase() -> void:
	var screen: UiParkScreen = _screen()
	screen._open_date()
	var words: String = ""
	for popover: Node in screen.find_children("*", "UiPopover", true, false):
		for button: Node in popover.find_children("*", "UiButton", true, false):
			words += (button as UiButton).label + "|"
	assert_true(words.contains(UiKit.long_date(screen.park.clock)), words)
	assert_true(words.contains("Objective"), words)
	assert_eq(screen._phase_id(), "" if not screen.park.day_night.enabled else DayNight.phase_id(DayNight.phase_at(screen.park.clock.tick)))


## Late in a day the weather card says what tomorrow brings. At large text it
## would grow to three lines and push into the tools below, so there the words
## are in the date card only.
func test_tomorrows_weather_is_in_the_date_card_and_never_a_third_line_at_large_text() -> void:
	var screen: UiParkScreen = _screen()
	var park: Park = screen.park
	park.weather.start(park, "temperate")
	park.clock.tick = SimClock.TICKS_PER_DAY - 10
	var tomorrow: String = str(UiHud.weather_data(park)["next"])
	assert_true(tomorrow.begins_with("Tomorrow: "), tomorrow)
	screen._open_date()
	var words: PackedStringArray = PackedStringArray()
	for popover: Node in screen.find_children("*", "UiPopover", true, false):
		for label: Node in popover.find_children("*", "Label", true, false):
			words.append((label as Label).text)
	assert_true(words.has(tomorrow), str(words))
	var before: float = UiScale.text_scale
	for scale: float in [1.0, 1.3, 1.5, 2.0]:
		UiScale.text_scale = scale
		var hud: UiHud = _hud()
		hud._show_weather(UiHud.weather_data(park))
		assert_eq(hud.weather_sub.visible, scale <= 1.3, "text at %d%%" % roundi(scale * 100.0))
	UiScale.text_scale = before


func _person() -> FakePerson:
	var screen: UiParkScreen = _screen()
	var person: FakePerson = FakePerson.new("guest", 1, screen.park, screen.tools)
	nodes.append(person)
	var page: VBoxContainer = person.add_tab("Overview")
	person.add_follow(page)
	return person


func test_follow_is_off_until_asked_and_then_the_camera_keeps_the_person() -> void:
	var person: FakePerson = _person()
	assert_false(person.is_following())
	assert_eq(person.follow_button.label, "Follow: off")
	assert_true(person.follow_button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	person.follow_button.pressed.emit()
	assert_true(person.is_following())
	assert_true(person.tools.follow)
	assert_eq(person.follow_button.label, "Follow: on")
	assert_true(person.follow_button.active and person.follow_button.tick)
	person._process(0.016)
	assert_true(person.is_following(), "still on while nothing stops it")


func test_a_pan_ends_follow_by_itself() -> void:
	var person: FakePerson = _person()
	person.follow_button.pressed.emit()
	person.tools.follow = false
	person._process(0.016)
	assert_false(person.is_following())
	assert_eq(person.follow_button.label, "Follow: off")


func test_follow_ends_when_the_person_leaves_and_when_pressed_again() -> void:
	var person: FakePerson = _person()
	person.follow_button.pressed.emit()
	person.gone_now = true
	person._process(0.016)
	assert_false(person.is_following())
	var again: FakePerson = _person()
	again.follow_button.pressed.emit()
	again.follow_button.pressed.emit()
	assert_false(again.is_following())
	assert_false(again.tools.follow)


func test_a_celebration_outside_the_tree_does_not_block_later_ones() -> void:
	var hud: UiHud = _hud()
	hud.celebrate("First")
	assert_false(hud._celebrating, "no timer can end it outside the tree")
	hud.celebrate("Second")
	assert_true(hud._celebrate_waiting.is_empty(), "nothing waits for a timer that never runs")
	assert_eq(hud.toast_label.text, "Second")


func test_back_during_the_win_moment_goes_on_and_opens_no_menu() -> void:
	var screen: UiParkScreen = _screen()
	screen._win_active = true
	var layers_before: int = screen.layers.size()
	assert_true(screen.handle_back())
	assert_true(screen._win_skipped)
	assert_eq(screen.layers.size(), layers_before, "the pause menu did not open")
	screen._win_active = false
	assert_true(screen.handle_back(), "after the moment Back works as before")
	assert_true(screen.layers.size() > layers_before, "the pause menu opens now")


func test_a_tap_on_scenery_pokes_it_and_opens_its_panel() -> void:
	var screen: UiParkScreen = _screen()
	var poked: Array[int] = []
	if screen.view != null:
		screen.view.scenery_poked.connect(func(id: int, _what: String, _at: Vector3) -> void: poked.append(id))
	var panels_before: int = screen.panels.size()
	screen._on_picked("scenery", 12345)
	assert_eq(screen.panels.size(), panels_before, "no panel for an item that is not there")
	var mid: Vector2i = Vector2i(screen.park.world.width / 2, screen.park.world.height / 2)
	var made: CommandResult = screen.park.execute(WorldArea.scenery_place("tree_birch", mid.x + 3, mid.y + 3, 0))
	assert_true(made.ok, "a tree is placed")
	var id: int = int(made.data.get("id", 0))
	screen._on_picked("scenery", id)
	assert_eq(screen.panels.size(), panels_before + 1, "the item's panel opens")
	assert_true(screen.panels.back() is UiSceneryPanel)
	screen._on_picked("", 0)
	assert_eq(screen.panels.size(), 0)
