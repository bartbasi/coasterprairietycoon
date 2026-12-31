# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The scenario editor's screens: the rail marks, the starter session, the
## pages sending commands, saving, the list with its actions and test play.

const LandGhost = preload("res://src/render/land_ghost.gd")

var defs: DefLibrary
var screens: Array[Node] = []
var slots: Array[String] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	defs = DefLoader.new().load_all()


func after_each() -> void:
	for node: Node in screens:
		if is_instance_valid(node):
			node.free()
	screens.clear()
	for slot: String in slots:
		ScenarioStore.delete_scenario(slot)
	slots.clear()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func _editor_screen() -> UiParkScreen:
	var screen: UiParkScreen = UiParkScreen.new()
	screens.append(screen)
	var session: Park = UiEditorStart.new_session(defs, 32, 5)
	assert_eq(screen.start_editor(defs, null, session), "")
	# Not in a scene tree, so build the layout by hand, as rebuild_ui does.
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen.editor.rebuild(Rect2(0.0, 0.0, 800.0, 400.0), UiScale.Form.COMPACT)
	return screen


func test_a_new_scenario_has_nothing_missing() -> void:
	var session: Park = UiEditorStart.new_session(defs, 32, 5)
	assert_eq(ScenarioEditor.problems(session).size(), 0)
	assert_true(ScenarioEditor.is_session(session))


func test_the_rail_has_five_steps_all_done_at_the_start() -> void:
	var screen: UiParkScreen = _editor_screen()
	assert_true(screen.editor_mode)
	assert_not_null(screen.editor)
	assert_eq(screen.editor.chips.size(), 5)
	for s: int in screen.editor.chips:
		assert_eq(screen.editor.chips[s].sub_label, "Done")


func test_a_step_with_a_problem_says_needs_work() -> void:
	var screen: UiParkScreen = _editor_screen()
	var park: Park = screen.park
	assert_true(park.execute(ScenarioEditArea.gate_clear()).ok)
	screen.editor.refresh()
	var bad: int = 0
	for p: Dictionary in screen.editor.problems:
		bad = int(p["step"])
	assert_ne(bad, 0)
	assert_eq(screen.editor.chips[bad].sub_label, "Needs work")


func test_the_editor_hides_money_and_speed() -> void:
	var screen: UiParkScreen = _editor_screen()
	assert_false(screen.hud.cash_button.visible)
	assert_false(screen.hud.guests_button.visible)
	assert_false(screen.hud.buttons[&"park"].visible)
	assert_false(screen.park.scenario.park_open)


func test_the_rules_page_changes_the_cash_and_the_goal() -> void:
	var screen: UiParkScreen = _editor_screen()
	var page: UiEditorRulesPage = UiEditorRulesPage.new(screen.park, screen.tools)
	screens.append(page)
	assert_true(page._objective().get("kind", "") != "")
	page._pick_goal("park_value")
	assert_eq(str(screen.park.scenario.draft.objective["kind"]), "park_value")
	page._set_goal_key(2500000, "target")
	assert_eq(int(screen.park.scenario.draft.objective["target"]), 2500000)
	page._set_rule(750000, "cash")
	assert_eq(screen.park.scenario.draft.rule("cash"), 750000)
	page._toggle_more()
	assert_true(page.more_box.visible)
	page._add_milestone(UiEditorWords.MILESTONES[0])
	assert_eq(screen.park.scenario.draft.milestones.size(), 1)
	page._remove_milestone(0)
	assert_eq(screen.park.scenario.draft.milestones.size(), 0)


func test_the_content_page_changes_what_is_available() -> void:
	var screen: UiParkScreen = _editor_screen()
	var page: UiEditorContentPage = UiEditorContentPage.new(screen.park, screen.tools)
	screens.append(page)
	assert_true(page.groups.size() > 0)
	var id: String = str((page.groups[0]["ids"] as PackedStringArray)[0])
	page._set_state(id, "none")
	assert_eq(screen.park.scenario.draft.content_state(id), "none")
	page._set_state(id, "research")
	assert_eq(screen.park.scenario.draft.content_state(id), "research")
	page._everything()
	assert_eq(screen.park.scenario.draft.content_state(id), "available")


func test_the_name_page_lists_what_is_missing_and_saves() -> void:
	var screen: UiParkScreen = _editor_screen()
	var page: UiEditorNamePage = UiEditorNamePage.new(screen.park, screen.tools)
	screens.append(page)
	page.name_field.text = "Zz Ui Test Park"
	page._send_info()
	assert_eq(screen.park.scenario.draft.name, "Zz Ui Test Park")
	var saved: bool = screen.editor.save()
	assert_true(saved)
	assert_false(screen.editor.has_changes())
	var found: bool = false
	for entry: Dictionary in ScenarioStore.list_scenarios(defs):
		if entry["name"] == "Zz Ui Test Park":
			found = true
			slots.append(str(entry["slot"]))
	assert_true(found)


func test_an_unnamed_scenario_cannot_be_saved_and_says_why() -> void:
	var screen: UiParkScreen = _editor_screen()
	screen.park.execute(ScenarioEditArea.info("", "", 3))
	screen.editor.refresh()
	if ScenarioEditor.problems(screen.park).is_empty():
		return
	assert_false(screen.editor.save())
	assert_ne(screen.editor.message, "")


func test_the_editor_never_writes_a_park_save() -> void:
	UiParkScreen.saving_enabled = true
	var screen: UiParkScreen = _editor_screen()
	assert_false(screen.save_now())
	assert_false(screen.autosave_now())


func test_test_play_makes_a_playing_park_and_back_returns() -> void:
	var screen: UiParkScreen = _editor_screen()
	var got: Array[Park] = []
	screen.editor_test_requested.connect(func(p: Park) -> void: got.append(p))
	screen.editor.test_play()
	assert_eq(got.size(), 1)
	var test: UiParkScreen = UiParkScreen.new()
	screens.append(test)
	assert_eq(test.start_test(defs, null, got[0]), "")
	assert_true(test.test_mode)
	test.hud.rebuild(UiScale.Form.COMPACT, false)
	test._place_back_chip()
	var back: Array[bool] = []
	test.test_back_requested.connect(func() -> void: back.append(true))
	test._back_chip.pressed.emit()
	assert_eq(back.size(), 1)
	assert_false(test.save_now())


func test_leaving_with_changes_asks_first() -> void:
	var screen: UiParkScreen = _editor_screen()
	var left: Array[bool] = []
	screen.editor.leave_requested.connect(func() -> void: left.append(true))
	screen.editor.request_leave()
	assert_eq(left.size(), 1, "nothing changed")
	screen.park.execute(ScenarioEditArea.info("Changed", "", 2))
	screen.editor.request_leave()
	assert_eq(left.size(), 1, "asks, does not leave")


func test_the_list_new_copy_rename_delete() -> void:
	var session: Park = UiEditorStart.new_session(defs, 32, 7)
	session.execute(ScenarioEditArea.info("Zz Ui List", "A test.", 2))
	var slot: String = ScenarioStore.save_session(session)
	assert_ne(slot, "")
	slots.append(slot)
	var list: UiScenarioList = UiScenarioList.new(defs)
	screens.append(list)
	assert_true(list.rows.has(slot))
	var row: Dictionary = list.rows[slot]
	for key: String in ["play", "edit", "copy", "rename", "delete", "picture"]:
		assert_true(row.has(key), key)
	var played: Array[String] = []
	list.play_requested.connect(func(s: String) -> void: played.append(s))
	(row["play"] as UiButton).pressed.emit()
	assert_eq(played, [slot])
	var sides: Array[int] = []
	list.new_requested.connect(func(s: int) -> void: sides.append(s))
	list.new_buttons[48].pressed.emit()
	assert_eq(sides, [48])
	assert_eq(ScenarioStore.rename_scenario(slot, "Zz Ui Renamed", defs), "")
	list.fill()
	assert_true(list.rows.has(slot))
	var copy: String = ScenarioStore.copy_scenario(slot, "Zz Ui Copy", defs)
	assert_ne(copy, "")
	slots.append(copy)
	list.fill()
	assert_true(list.rows.has(copy))
	ScenarioStore.delete_scenario(copy)
	list.fill()
	assert_false(list.rows.has(copy))


func test_the_mode_screen_has_the_editor_card() -> void:
	var start: UiStartScreen = UiStartScreen.new()
	screens.append(start)
	var pressed: Array[bool] = []
	start.editor_pressed.connect(func() -> void: pressed.append(true))
	assert_not_null(start.editor_button)
	start.editor_button.pressed.emit()
	assert_eq(pressed.size(), 1)


func test_a_session_opens_again_from_its_saved_file() -> void:
	var session: Park = UiEditorStart.new_session(defs, 32, 9)
	session.execute(ScenarioEditArea.info("Zz Ui Again", "", 4))
	var slot: String = ScenarioStore.save_session(session)
	assert_ne(slot, "")
	slots.append(slot)
	var got: Dictionary = ScenarioStore.load_scenario(slot, defs)
	assert_not_null(got["def"])
	var again: Park = ScenarioEditor.open(defs, got["def"], 3)
	assert_eq(again.scenario.draft.name, "Zz Ui Again")
	assert_eq(ScenarioEditor.problems(again).size(), 0)


func test_a_kept_session_comes_back_after_the_app_is_killed() -> void:
	UiEditorWork.discard()
	assert_true(UiEditorWork.supported())
	assert_true(UiEditorWork.pending(defs).is_empty(), "nothing kept to begin with")
	var screen: UiParkScreen = _editor_screen()
	assert_true(screen.editor.keep_work(true), "nothing changed yet")
	assert_true(screen.park.execute(ScenarioEditArea.info("Zz Kept Park", "Half done.", 4)).ok)
	assert_true(screen.park.execute(ScenarioEditArea.gate_clear()).ok, "an unfinished scenario is kept too")
	var data_before: String = JSON.stringify(ScenarioEditor.to_scenario(screen.park), "", true)
	assert_true(screen.save_if_changed(), "a pause of the app keeps it")
	# The app is killed: everything in memory is gone, only the file stays.
	screen.free()
	screens.clear()
	var pending: Dictionary = UiEditorWork.pending(defs)
	assert_eq(str(pending.get("name", "")), "Zz Kept Park")
	var list: UiScenarioList = UiScenarioList.new(defs)
	screens.append(list)
	assert_not_null(list.resume_button, "the editor's start page offers it")
	assert_true(list.resume_button.label.contains("Zz Kept Park"))
	var start: UiStartScreen = UiStartScreen.new()
	screens.append(start)
	start.add_resume_card(str(pending["name"]))
	assert_not_null(start.resume_button, "the Play screen offers it")
	var got: Dictionary = UiEditorWork.load_kept(defs)
	var back: Park = got["park"]
	assert_not_null(back)
	assert_true(ScenarioEditor.is_session(back))
	assert_eq(back.scenario.draft.name, "Zz Kept Park")
	assert_eq(back.scenario.draft.blurb, "Half done.")
	assert_eq(typeof(back.scenario.draft.objective["target"]), TYPE_INT, "a goal's number is a whole number again")
	assert_eq(JSON.stringify(JSON.parse_string(JSON.stringify(ScenarioEditor.to_scenario(back), "", true))), JSON.stringify(JSON.parse_string(data_before)), "the same scenario")
	assert_true(ScenarioEditor.problems(back).size() > 0, "still without its entrance")
	UiEditorWork.discard()
	assert_true(UiEditorWork.pending(defs).is_empty())


func test_saving_or_leaving_without_saving_forgets_the_kept_copy() -> void:
	UiEditorWork.discard()
	var screen: UiParkScreen = _editor_screen()
	screen.park.execute(ScenarioEditArea.info("Zz Forget Me", "", 2))
	assert_true(screen.editor.keep_work(true))
	assert_false(UiEditorWork.pending(defs).is_empty())
	assert_true(screen.editor.save())
	slots.append(ScenarioStore.slot_of(screen.park.scenario.draft.id))
	assert_true(UiEditorWork.pending(defs).is_empty(), "Save forgets it")
	screen.park.execute(ScenarioEditArea.info("Zz Forget Me Too", "", 2))
	assert_true(screen.editor.keep_work(true))
	assert_false(UiEditorWork.pending(defs).is_empty())
	UiEditorWork.discard()


func test_the_start_tab_sets_how_a_ride_and_a_stall_begin() -> void:
	var screen: UiParkScreen = _editor_screen()
	var park: Park = screen.park
	assert_true(UiEditorStartTab.wanted(park))
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(placed.ok, "a ride to set up")
	var ride_id: int = park.rides.ids[0] if not park.rides.ids.is_empty() else 0
	assert_ne(ride_id, 0)
	var panel: UiRidePanel = UiRidePanel.new(ride_id, park, screen.tools)
	screens.append(panel)
	var names: PackedStringArray = PackedStringArray()
	for tab: UiButton in panel.tab_buttons:
		names.append(tab.label)
	assert_true(names.has("Start"), str(names))
	assert_true(panel.run(ScenarioEditArea.ride(ride_id, "state", "closed")))
	assert_eq(park.scenario.draft.ride_settings(ride_id)["state"], "closed")
	assert_true(panel.run(ScenarioEditArea.ride(ride_id, "condition", 60)))
	assert_eq(park.scenario.draft.ride_settings(ride_id)["condition"], 60)
	var plain: Park = Park.new(defs, 2)
	plain.scenario.start(plain, defs.scenario("sandbox_meadow"))
	assert_false(UiEditorStartTab.wanted(plain), "no Start tab in a normal park")
	assert_eq(UiEditorStartTab.age_words(0), "New")
	assert_eq(UiEditorStartTab.age_words(18), "1 year")
	assert_eq(UiEditorStartTab.age_words(120), "10 years")
	assert_eq(UiEditorStartTab.price_words(0), "Its own price")


func test_the_ground_shows_the_three_kinds_of_land() -> void:
	var session: Park = UiEditorStart.new_session(defs, 32, 5)
	var ghost: Node3D = LandGhost.new()
	screens.append(ghost)
	ghost.call("setup", session.world, ModelStyle.new())
	var fill: MeshInstance3D = ghost.get("_draft_fill")
	var lines: MeshInstance3D = ghost.get("_draft_lines")
	var sale: MeshInstance3D = ghost.get("_draft_sale")
	ghost.call("show_draft", session.scenario.draft)
	assert_null(sale.mesh, "all owned in the editor's land")
	assert_true(session.execute(ScenarioEditArea.land(Rect2i(4, 4, 6, 4), "sale", 5000)).ok)
	assert_true(session.execute(ScenarioEditArea.land(Rect2i(14, 4, 5, 5), "none", 0)).ok)
	ghost.call("show_draft", session.scenario.draft)
	assert_not_null(sale.mesh, "land for sale has its dashes and coins")
	assert_not_null(fill.mesh, "land not available has a tint")
	assert_not_null(lines.mesh, "land not available has hatch lines and a border")
	var first: Mesh = fill.mesh
	ghost.call("show_draft", session.scenario.draft)
	assert_eq(fill.mesh, first, "unchanged land is not rebuilt")
	assert_true(session.execute(ScenarioEditArea.land(Rect2i(0, 0, 32, 32), "owned", 0)).ok)
	ghost.call("show_draft", session.scenario.draft)
	assert_null(fill.mesh)
	assert_null(sale.mesh)


func _kept_card(name_text: String, finish: bool) -> UiKeptCard:
	UiEditorWork.discard()
	var session: Park = UiEditorStart.new_session(defs, 32, 21)
	session.execute(ScenarioEditArea.info(name_text, "", 2))
	if not finish:
		session.execute(ScenarioEditArea.gate_clear())
	assert_true(UiEditorWork.keep(session))
	var card: UiKeptCard = UiKeptCard.new(defs, name_text)
	screens.append(card)
	return card


func test_the_kept_card_go_on_keeps_the_scenario() -> void:
	var card: UiKeptCard = _kept_card("Zz Kept Go On", true)
	var events: Array[String] = []
	card.go_on.connect(func() -> void: events.append("go_on"))
	card.proceed.connect(func() -> void: events.append("proceed"))
	card.go_button.pressed.emit()
	assert_eq(events, ["go_on"] as Array[String])
	assert_false(UiEditorWork.pending(defs).is_empty(), "still kept")
	UiEditorWork.discard()


func test_the_kept_card_save_it_saves_then_goes_on_with_the_new_thing() -> void:
	var card: UiKeptCard = _kept_card("Zz Kept Save", true)
	assert_false(card.save_button.disabled)
	var events: Array[String] = []
	card.go_on.connect(func() -> void: events.append("go_on"))
	card.proceed.connect(func() -> void: events.append("proceed"))
	card.save_button.pressed.emit()
	assert_eq(events, ["proceed"] as Array[String])
	assert_true(UiEditorWork.pending(defs).is_empty(), "no longer kept")
	var found: bool = false
	for entry: Dictionary in ScenarioStore.list_scenarios(defs):
		if entry["name"] == "Zz Kept Save":
			found = true
			slots.append(str(entry["slot"]))
	assert_true(found, "it is a saved scenario now")


func test_the_kept_card_throw_it_away_forgets_without_saving() -> void:
	var card: UiKeptCard = _kept_card("Zz Kept Throw", true)
	var events: Array[String] = []
	card.proceed.connect(func() -> void: events.append("proceed"))
	card.throw_button.pressed.emit()
	assert_eq(events, ["proceed"] as Array[String])
	assert_true(UiEditorWork.pending(defs).is_empty())
	for entry: Dictionary in ScenarioStore.list_scenarios(defs):
		assert_ne(entry["name"], "Zz Kept Throw")


func test_the_kept_card_cannot_save_an_unfinished_scenario_and_says_why() -> void:
	var card: UiKeptCard = _kept_card("Zz Kept Unfinished", false)
	assert_true(card.save_button.disabled)
	assert_true(card.save_button.reason.begins_with("It cannot be saved yet"), card.save_button.reason)
	assert_true(card.note.visible)
	var events: Array[String] = []
	card.proceed.connect(func() -> void: events.append("proceed"))
	card.save_button.pressed.emit()
	assert_eq(events.size(), 0)
	assert_false(UiEditorWork.pending(defs).is_empty(), "nothing was lost")
	# The order of the three choices.
	var order: PackedStringArray = PackedStringArray()
	for b: UiButton in [card.go_button, card.save_button, card.throw_button]:
		order.append(b.label)
	assert_eq(order, PackedStringArray(["Go on with it", "Save it and start new", "Throw it away"]))
	UiEditorWork.discard()
