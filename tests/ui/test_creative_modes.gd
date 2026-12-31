# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The three creative modes as a player meets them: the saved design list with
## words for its ratings and a sort, the empty states that invite, and the
## scenario editor offering the park's own tools.

static var _lib: DefLibrary
var nodes: Array[Node] = []
var shell: UiAppShell


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	UiDesignSort.remembered = "type"


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	if shell != null and is_instance_valid(shell):
		shell.free()
	UiDesignSort.remembered = "type"
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _design(excitement: int, cost: int, name_text: String) -> TrackDesign:
	var design: TrackDesign = TrackDesign.from_dict((_defs().designs["junior_coaster_meadow_hopper"] as TrackDesign).to_dict(), _defs())
	design.excitement = excitement
	design.intensity = 450
	design.nausea = 120
	design.flat_cost = cost
	design.name = name_text
	return design


func _rows(designs: Array[TrackDesign]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for design: TrackDesign in designs:
		out.append({"design": design, "type": "Junior Coaster", "built_in": false, "slot": design.name, "why": ""})
	return out


# Words ------------------------------------------------------------------------------

func test_ratings_have_words_and_numbers() -> void:
	var design: TrackDesign = _design(640, 1000000, "A")
	var parts: PackedStringArray = UiDesignWords.rating_parts(design)
	assert_eq(parts.size(), 3)
	assert_eq(parts[0], "Excitement High 6.40")
	assert_eq(parts[1], "Intensity Medium 4.50")
	assert_eq(parts[2], "Nausea Low 1.20")
	assert_eq(UiDesignWords.ratings(design), "Excitement High 6.40, intensity medium 4.50, nausea low 1.20")
	design.excitement = -1
	assert_eq(UiDesignWords.rating_parts(design).size(), 0)
	assert_eq(UiDesignWords.ratings(design), "Not tested yet")


# Sort -------------------------------------------------------------------------------

func test_sorting_by_excitement_and_by_cost() -> void:
	var a: TrackDesign = _design(300, 900000, "Aa")
	var b: TrackDesign = _design(700, 500000, "Bb")
	var c: TrackDesign = _design(-1, 100000, "Cc")
	var rows: Array[Dictionary] = _rows([a, b, c])
	var by_fun: Array[Dictionary] = UiDesignWords.sorted(rows, "excitement")
	assert_eq((by_fun[0]["design"] as TrackDesign).name, "Bb")
	assert_eq((by_fun[1]["design"] as TrackDesign).name, "Aa")
	assert_eq((by_fun[2]["design"] as TrackDesign).name, "Cc", "an untested design goes last")
	var by_cost: Array[Dictionary] = UiDesignWords.sorted(rows, "cost")
	assert_eq((by_cost[0]["design"] as TrackDesign).name, "Cc")
	assert_eq((by_cost[2]["design"] as TrackDesign).name, "Aa")
	assert_eq((rows[0]["design"] as TrackDesign).name, "Aa", "the input is not changed")


func test_the_page_sorts_and_keeps_the_choice() -> void:
	var page: UiDesignerPage = _keep(UiDesignerPage.new(_defs())) as UiDesignerPage
	assert_eq(page.sort.chips.size(), UiDesignWords.SORTS.size())
	for id: String in page.sort.chips:
		assert_true(page.sort.chips[id].custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "a 48 dp chip")
	page.sort.chips["cost"].pressed.emit()
	assert_eq(page.sort_mode, "cost")
	assert_true(page.sort.chips["cost"].active)
	var last: int = -1
	for entry: Dictionary in page._entries:
		if not bool(entry["built_in"]):
			continue
		var cost: int = (entry["design"] as TrackDesign).flat_cost
		assert_true(cost >= last, "built-in designs run from cheap to dear")
		last = cost
	var again: UiDesignerPage = _keep(UiDesignerPage.new(_defs())) as UiDesignerPage
	assert_eq(again.sort_mode, "cost", "the choice is kept while the app runs")


func test_the_build_list_follows_the_same_sort() -> void:
	UiDesignSort.remembered = "excitement"
	var rows: Array[Dictionary] = _rows([_design(300, 1, "Aa"), _design(700, 2, "Bb")])
	var sheet: UiBuildSheet = _keep(UiBuildSheet.new("Build", [] as Array[Dictionary], PackedStringArray(), func() -> Array[Dictionary]: return rows)) as UiBuildSheet
	sheet._pick_group(UiBuildSheet.DESIGNS)
	var names: PackedStringArray = PackedStringArray()
	var stack: Array[Node] = [sheet]
	while not stack.is_empty():
		var at: Node = stack.pop_back()
		if at is PanelContainer and at.has_meta(&"slot"):
			names.append(str(at.get_meta(&"slot")))
		for child: Node in at.get_children():
			stack.append(child)
	names.sort()
	assert_eq(names, PackedStringArray(["Aa", "Bb"]))


# Empty states -------------------------------------------------------------------------

func test_a_page_with_no_designs_of_your_own_invites() -> void:
	var page: UiDesignerPage = _keep(UiDesignerPage.new(_defs())) as UiDesignerPage
	var mine: int = 0
	for entry: Dictionary in page._entries:
		if not bool(entry["built_in"]):
			mine += 1
	if mine == 0:
		assert_not_null(page.empty_card, "no design of your own: the invitation is there")
		assert_eq(page.empty_card.title_label.text, "Draw your first coaster")
		assert_not_null(page.new_button, "the button that starts it is above")
	else:
		assert_null(page.empty_card)


func test_the_scenario_list_invites_when_empty() -> void:
	var list: UiScenarioList = _keep(UiScenarioList.new(null)) as UiScenarioList
	assert_not_null(list.empty_card)
	assert_eq(list.empty_card.title_label.text, "Make your first park")
	assert_eq(list.new_buttons.size(), UiEditorStart.SIZES.size(), "the size buttons are above")


# The editor offers the park's tools ------------------------------------------------------

func _editor_screen() -> UiParkScreen:
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = _defs()
	shell._setup(false)
	var screen: UiParkScreen = UiParkScreen.new()
	shell.add_child(screen)
	var session: Park = UiEditorStart.new_session(_defs(), 32, 5)
	assert_eq(screen.start_editor(_defs(), null, session), "")
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen.editor.rebuild(Rect2(0.0, 0.0, 800.0, 400.0), UiScale.Form.COMPACT)
	screen._rebuild_height_chips()
	screen.tool_bar.rebuild(UiScale.Form.COMPACT, false)
	return screen


func _edge_id() -> String:
	var ids: Array = _defs().scenery.keys()
	ids.sort()
	for id: String in ids:
		var def: SceneryDef = _defs().scenery_item(id)
		if WorldArea.is_edge_def(def) and not def.theme.is_empty():
			return id
	return ""


func test_the_editor_has_the_build_buttons_of_the_park() -> void:
	var screen: UiParkScreen = _editor_screen()
	for id: StringName in [&"build", &"paths", &"scenery", &"demolish"]:
		assert_true(screen.hud.buttons.has(id), "the park has %s" % id)
		assert_true(screen.hud.buttons[id].visible, "so does the editor: %s" % id)


func test_the_editor_builds_walls_with_the_edge_tool_and_the_set_row() -> void:
	var screen: UiParkScreen = _editor_screen()
	var wall: String = _edge_id()
	assert_ne(wall, "", "the roster has a themed edge piece")
	screen.tools.start_place("scenery", wall)
	assert_true(screen.tools.placer is EdgeTool, "walls are drawn in rows, as in the park")
	assert_true(screen.tools.set_pieces().size() > 0, "the set of the wall is offered")


func test_the_editor_paints_trees_with_the_same_switch() -> void:
	var screen: UiParkScreen = _editor_screen()
	screen.tools.start_place("scenery", "bush_round")
	assert_true(screen.tools.can_paint())
	assert_true(screen.tool_bar.paint_button.visible, "and the switch shows")
	screen.tool_bar.paint_toggled.emit(true)
	assert_true(screen.tools.painting())
	screen.tool_bar.paint_toggled.emit(false)
	assert_false(screen.tools.painting())


func test_the_editor_shows_the_path_looks_for_paths_and_not_queues() -> void:
	var screen: UiParkScreen = _editor_screen()
	screen.tools.start_path(false, "")
	assert_true(screen._path_looks.visible)
	assert_eq(screen._path_looks.swatches.size(), screen.tools.path_styles().size())
	screen.tools.start_path(true, "")
	assert_false(screen._path_looks.visible)


# The empty designer field ----------------------------------------------------------------

func _designer_screen() -> UiParkScreen:
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = _defs()
	shell._setup(false)
	shell._begin_designer("")
	return shell.park_screen


func test_the_empty_designer_field_says_where_to_begin() -> void:
	var screen: UiParkScreen = _designer_screen()
	assert_not_null(screen.extras.hint, "the designer has the first-steps card")
	assert_eq(screen.extras.hint.title_label.text, "Draw your first coaster")
	assert_true(screen.extras.hint.wanted(), "nothing built and no tool open")
	screen.tools.start_place("ride", "junior_coaster")
	assert_false(screen.extras.hint.wanted(), "a tool is open: the card steps aside")
	screen.tools.close_tool()
	assert_true(screen.extras.hint.wanted())


func test_other_modes_have_no_first_steps_card() -> void:
	var screen: UiParkScreen = _editor_screen()
	assert_null(screen.extras.hint)
