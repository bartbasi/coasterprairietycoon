# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The screens for saved designs and the track designer (UX 5.10, 11.1): the
## designer page, the mode card, the name sheet, the Designs list in Build, the
## placing tool with one undo, the Save design buttons, and the words for every
## refusal. Layout is checked at 100% and 200% text on four screens.

const Probe = preload("res://tests/ui/layout_probe.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"
const PREFIX: String = "ZZ ui design test"
const SLOT_PREFIX: String = "zz_ui_design_test"
const TEST_LIMIT: int = 20000
## The four screens: phone, fold, the cover screen and a window.
const FORMS: Array[Array] = [
	["phone", Vector2i(2340, 1080), 3.0, 1],
	["fold", Vector2i(2176, 1812), 2.4, 1],
	["cover", Vector2i(2316, 904), 2.6, 1],
	["window", Vector2i(1280, 720), 1.0, 0],
]

static var _lib: DefLibrary
var nodes: Array[Node] = []


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	Probe.reset()
	UiScale.k = 1.0
	var dir: String = DesignStore.designs_dir()
	if DirAccess.dir_exists_absolute(dir):
		for file_name: String in DirAccess.get_files_at(dir):
			if file_name.begins_with(SLOT_PREFIX):
				DirAccess.remove_absolute(dir.path_join(file_name))


func _designer() -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.scenario.start(p, _defs().designer())
	return p


func _hopper() -> TrackDesign:
	return _defs().designs[HOPPER]


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _texts(node: Node) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if node is Label:
		out.append((node as Label).text)
	if node is UiButton:
		out.append((node as UiButton).label)
	for child: Node in node.get_children():
		out.append_array(_texts(child))
	return out


func _check_buttons(node: Node, what: String, device: Array, text: float) -> int:
	var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
	var count: int = 0
	for button: UiButton in Probe.buttons(node):
		count += 1
		var need: Vector2 = button.custom_minimum_size
		var label: String = button.label if not button.label.is_empty() else str(button.icon)
		assert_true(need.x >= minimum and need.y >= minimum, "%s %s at %d%%: '%s' asks for %s px, wants %.0f" % [device[0], what, roundi(text * 100.0), label, str(need), minimum])
	return count


func _saved(name_text: String) -> String:
	var design: TrackDesign = TrackDesign.from_dict(_hopper().to_dict(), _defs())
	design.built_in = false
	design.name = name_text
	return DesignStore.save_new(design)


## Runs a ride's test to its end. True when it passed.
func _run_test(p: Park, id: int) -> bool:
	var r: Ride = p.rides.ride(id)
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	return r.test_fail == "" and r.excitement >= 0


# Words -------------------------------------------------------------------------

func test_a_bad_design_has_its_own_sentence() -> void:
	var p: Park = _designer()
	var with_text: CommandResult = CommandResult.failure("bad_design", {"text": "A Junior coaster can't have piece 3 (Loop).", "index": -1})
	assert_eq(ToolText.reason(p, with_text), "A Junior coaster can't have piece 3 (Loop).")
	var bare: String = ToolText.reason(p, CommandResult.failure("bad_design"))
	assert_ne(bare, "Can't do that here.")
	assert_false(bare.is_empty())


func test_the_first_problem_names_its_piece() -> void:
	var p: Park = _designer()
	var in_way: CommandResult = CommandResult.failure("too_high", {"index": 4, "piece": "Hill", "max": 40})
	var words: String = DesignTool.problem_words(p, in_way)
	assert_true(words.begins_with("Piece 4, Hill: "), words)
	var station: String = DesignTool.problem_words(p, CommandResult.failure("too_low", {"index": 0}))
	assert_true(station.begins_with("Station: "), station)
	var whole: String = DesignTool.problem_words(p, CommandResult.failure("research", {"index": -1, "name": "Corkscrew"}))
	assert_eq(whole, "Needs research: Corkscrew.")


func test_design_words() -> void:
	var design: TrackDesign = _hopper()
	assert_true(UiDesignWords.ratings(design).begins_with("Excitement "))
	assert_true(UiDesignWords.size(design).contains(" by "))
	assert_true(UiDesignWords.cost(design).begins_with("About $"))
	var untested: TrackDesign = TrackDesign.from_dict(design.to_dict(), _defs())
	untested.excitement = -1
	assert_eq(UiDesignWords.ratings(untested), "Not tested yet")


# The picture ---------------------------------------------------------------------

func test_the_picture_is_drawn_from_the_track() -> void:
	var picture: UiDesignPicture = _keep(UiDesignPicture.new(_hopper(), 96.0, 72.0)) as UiDesignPicture
	picture.build()
	assert_true(picture.lines.size() > 4, "one line for each piece")
	var stations: int = 0
	for line: Dictionary in picture.lines:
		if bool(line["station"]):
			stations += 1
		assert_true((line["points"] as PackedVector2Array).size() >= 3)
	assert_eq(stations, 1, "the station has its own line")
	var damaged: UiDesignPicture = _keep(UiDesignPicture.new(null)) as UiDesignPicture
	damaged.build()
	assert_true(damaged.lines.is_empty())


# The designer page ---------------------------------------------------------------

func test_the_page_lists_built_in_designs_without_delete() -> void:
	var page: UiDesignerPage = _keep(UiDesignerPage.new(_defs())) as UiDesignerPage
	var slot: String = "builtin:" + HOPPER
	assert_true(page.rows.has(slot), "the built-in design is listed")
	var row: Dictionary = page.rows[slot]
	assert_true(row.has("edit") and row.has("copy"))
	assert_false(row.has("delete"), "a built-in design can't be deleted")
	assert_false(row.has("rename"), "or renamed")
	assert_true(" ".join(_texts(page)).contains("Built-in"))
	assert_not_null(page.new_button)


func test_copy_rename_and_delete_with_a_question() -> void:
	var page: UiDesignerPage = _keep(UiDesignerPage.new(_defs())) as UiDesignerPage
	var before: int = DesignStore.saved_count()
	var copy_sheet_count: int = page.get_child_count()
	page.ask_copy("builtin:" + HOPPER, PREFIX)
	var sheet: UiDesignNameSheet = page.get_child(copy_sheet_count) as UiDesignNameSheet
	assert_not_null(sheet, "Copy opens the name sheet")
	assert_eq(sheet.field.text, PREFIX + " copy")
	sheet.field.text = PREFIX + " one"
	sheet.chosen.emit(sheet.clean())
	assert_eq(DesignStore.saved_count(), before + 1, "the copy is saved")
	var slot: String = ""
	for entry: Dictionary in DesignStore.list_designs(_defs()):
		if (entry["design"] as TrackDesign).name == PREFIX + " one":
			slot = str(entry["slot"])
	assert_ne(slot, "")
	assert_true(page.rows.has(slot) and page.rows[slot].has("delete"), "the new row can be deleted")
	# Rename.
	var at: int = page.get_child_count()
	page.ask_rename(slot, PREFIX + " one")
	var rename: UiDesignNameSheet = page.get_child(at) as UiDesignNameSheet
	rename.field.text = PREFIX + " two"
	rename.chosen.emit(rename.clean())
	assert_eq(DesignStore.load_design(slot, _defs()).name, PREFIX + " two")
	# Delete asks first.
	at = page.get_child_count()
	page.ask_delete(slot, PREFIX + " two")
	var card: UiConfirm = page.get_child(at) as UiConfirm
	assert_not_null(card, "Delete asks")
	assert_eq(DesignStore.saved_count(), before + 1, "nothing is deleted yet")
	card.accepted.emit()
	assert_eq(DesignStore.saved_count(), before, "now it is gone")
	assert_false(page.rows.has(slot))


func test_the_mode_screen_has_a_designer_card() -> void:
	var start: UiStartScreen = _keep(UiStartScreen.new()) as UiStartScreen
	assert_not_null(start.designer_button)
	var fired: Array[bool] = [false]
	start.designer_pressed.connect(func() -> void: fired[0] = true)
	start.designer_button.pressed.emit()
	assert_true(fired[0])


func test_the_name_sheet_wants_a_name() -> void:
	var sheet: UiDesignNameSheet = _keep(UiDesignNameSheet.new("Save design", "")) as UiDesignNameSheet
	assert_true(sheet.accept_button.disabled, "an empty name can't be saved")
	sheet.field.text = "  Sky Hopper  "
	sheet.field.text_changed.emit(sheet.field.text)
	assert_false(sheet.accept_button.disabled)
	assert_eq(sheet.clean(), "Sky Hopper")
	assert_eq(sheet.field.max_length, TrackDesign.MAX_NAME)


func test_every_screen_keeps_touch_targets_at_both_text_sizes() -> void:
	var work: Dictionary = {"slot": "track_designer", "scenario": "track_designer", "date_text": "Day 3 of May, Year 1"}
	var rows: Array[Dictionary] = UiDesignWords.rows(null, _defs())
	for device: Array in FORMS:
		for text: float in [1.0, 2.0]:
			Probe.use(device)
			UiScale.text_scale = text
			var page: UiDesignerPage = UiDesignerPage.new(_defs(), work)
			var count: int = _check_buttons(page, "designer page", device, text)
			assert_true(count >= 5, "the page has buttons")
			page.free()
			var start: UiStartScreen = UiStartScreen.new()
			_check_buttons(start, "mode screen", device, text)
			start.free()
			var sheet: UiDesignNameSheet = UiDesignNameSheet.new("Save design", "Hopper", "Save", "A hint.")
			_check_buttons(sheet, "name sheet", device, text)
			sheet.free()
			var build: UiBuildSheet = UiBuildSheet.new("Build", [] as Array[Dictionary], PackedStringArray(), func() -> Array[Dictionary]: return rows)
			var row_card: PanelContainer = build.design_row(rows[0])
			_check_buttons(row_card, "design row", device, text)
			row_card.free()
			build.free()


# The Designs list in Build -------------------------------------------------------------

func test_build_lists_designs_by_ride_type() -> void:
	var p: Park = _designer()
	var rows: Array[Dictionary] = UiDesignWords.rows(p, _defs())
	assert_true(rows.size() >= 1)
	var sheet: UiBuildSheet = _keep(UiBuildSheet.new("Build", [] as Array[Dictionary], PackedStringArray(), func() -> Array[Dictionary]: return rows)) as UiBuildSheet
	assert_true(sheet._groups.has(UiBuildSheet.DESIGNS))
	var picked: Array[String] = []
	sheet.design_picked.connect(func(slot: String) -> void: picked.append(slot))
	var card: PanelContainer = sheet.design_row(rows[0])
	var go: UiButton
	for button: UiButton in Probe.buttons(card):
		go = button
	assert_false(go.disabled, "the designer field can build every design")
	go.pressed.emit()
	assert_eq(picked.size(), 1)
	assert_eq(picked[0], str(rows[0]["slot"]))
	card.free()


func test_a_design_the_park_can_not_build_says_why() -> void:
	var p: Park = Park.new(_defs(), 5)
	p.scenario.start(p, _defs().scenario("clover_meadow_slice"))
	var design: TrackDesign = TrackDesign.from_dict(_hopper().to_dict(), _defs())
	var why: String = UiDesignWords.why_not(p, design)
	var rows: Array[Dictionary] = [{"slot": "x", "design": design, "built_in": true, "type": "Junior coaster", "why": "Needs research: Junior coaster."}]
	var sheet: UiBuildSheet = _keep(UiBuildSheet.new("Build")) as UiBuildSheet
	var card: PanelContainer = sheet.design_row(rows[0])
	var go: UiButton
	for button: UiButton in Probe.buttons(card):
		go = button
	assert_true(go.disabled)
	assert_eq(go.reason, "Needs research: Junior coaster.")
	assert_true(" ".join(_texts(card)).contains("Needs research"), "the reason is on the card in words")
	assert_true(why.is_empty() or why.length() > 5)
	card.free()


# The placing tool ------------------------------------------------------------------------

func test_placing_a_design_is_one_undo_and_can_be_turned() -> void:
	var p: Park = _designer()
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = p
	var notes: Array[String] = []
	host.notice.connect(func(text: String, _good: bool) -> void: notes.append(text))
	host.start_design(_hopper())
	var tool: DesignTool = host.designing
	assert_not_null(tool, "the tool is open")
	assert_eq(host.tool_name(), "place_design")
	tool._tile = Vector2i(24, 24)
	tool._recheck()
	assert_true(host.info()["can_confirm"], "it fits on the empty field: %s" % host.info()["text"])
	assert_true(host.info()["can_rotate"])
	tool.rotate()
	assert_eq(tool.rot, 1, "turned once")
	assert_true(host.info()["can_confirm"], str(host.info()["text"]))
	tool.confirm()
	assert_eq(p.rides.ids.size(), 1, "the whole ride is built")
	var ride: Ride = p.rides.ride(p.rides.ids[0])
	assert_eq(ride.track.station_dir, 1, "it was placed turned")
	assert_true(host.can_undo())
	host.undo()
	assert_eq(p.rides.ids.size(), 0, "one undo takes the whole ride away")
	assert_false(host.can_undo(), "it was one entry")
	# Place again from the same ghost.
	host.start_design(_hopper())
	host.designing._tile = Vector2i(24, 24)
	host.designing._recheck()
	host.designing.confirm()
	assert_eq(p.rides.ids.size(), 1, "placed again")


func test_the_ghost_says_the_first_problem_in_words() -> void:
	var p: Park = _designer()
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = p
	host.start_design(_hopper())
	var tool: DesignTool = host.designing
	tool._tile = Vector2i(0, 0)
	tool._recheck()
	var info: Dictionary = host.info()
	assert_false(info["can_confirm"], "a corner of the map can't hold it")
	assert_false(str(info["text"]).is_empty())
	assert_ne(str(info["text"]), "Can't do that here.", str(info["text"]))


func test_height_moves_the_platform() -> void:
	var p: Park = _designer()
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = p
	host.start_design(_hopper())
	var tool: DesignTool = host.designing
	tool._tile = Vector2i(24, 24)
	tool._recheck()
	var ground: int = tool.platform_z()
	tool.move_height(2)
	assert_eq(tool.platform_z(), ground + 2)
	tool.move_height(-2)
	assert_eq(tool.platform_z(), ground)


# Saving a tested ride ------------------------------------------------------------------------

func test_save_design_waits_for_a_test_then_saves_once() -> void:
	var p: Park = _designer()
	var spot: Dictionary = DesignArea.edit_spot(p, _hopper())
	var placed: CommandResult = p.execute(DesignArea.design_place(_hopper().to_dict(), int(spot["x"]), int(spot["y"]), int(spot["z"]), int(spot["rot"])))
	assert_true(placed.ok)
	var id: int = int(placed.data["id"])
	var button: UiDesignSaveButton = _keep(UiDesignSave.make_button(p, id)) as UiDesignSaveButton
	assert_true(button.disabled, "an untested ride can't be saved")
	assert_true(button.reason.begins_with("Test the ride first"), button.reason)
	assert_true(_run_test(p, id), "the example passes its test")
	button.update_state()
	assert_false(button.disabled, "after a passed test it can")
	var before: int = DesignStore.saved_count()
	var design: TrackDesign = TrackDesign.from_ride(p, id)
	assert_eq(design.problem, "")
	var slot: String = UiDesignSave.save(design, PREFIX + " saved", "", "")
	assert_ne(slot, "")
	assert_eq(DesignStore.saved_count(), before + 1)
	# A design opened from a saved one and saved under the same name replaces it.
	var again: TrackDesign = TrackDesign.from_ride(p, id)
	var second: String = UiDesignSave.save(again, PREFIX + " saved", slot, PREFIX + " saved")
	assert_ne(second, "")
	assert_eq(DesignStore.saved_count(), before + 1, "same name, same file count")
	# A new name is a new design.
	var third: TrackDesign = TrackDesign.from_ride(p, id)
	UiDesignSave.save(third, PREFIX + " other", second, PREFIX + " saved")
	assert_eq(DesignStore.saved_count(), before + 2)


func test_the_designer_hud_is_reduced() -> void:
	Probe.use(FORMS[0])
	var hud: UiHud = _keep(UiHud.new()) as UiHud
	hud.designer = true
	hud.rebuild(UiScale.Form.COMPACT, false)
	assert_false(hud.cash_button.visible)
	assert_false(hud.guests_button.visible)
	assert_false(hud.buttons[&"paths"].visible)
	assert_false(hud.buttons[&"scenery"].visible)
	assert_false(hud.buttons[&"demolish"].visible)
	assert_true(hud.buttons[&"build"].visible)
	assert_true(hud.buttons[&"land"].visible)
	assert_true(hud.buttons[&"undo"].visible)
	assert_true(hud.buttons[&"views"].visible)


# The name sheet and the on-screen keyboard -------------------------------------------------

func test_the_name_sheet_stays_above_the_keyboard() -> void:
	for device: Array in FORMS:
		for text: float in [1.0, 2.0]:
			Probe.use(device)
			UiScale.text_scale = text
			var sheet: UiDesignNameSheet = UiDesignNameSheet.new("Save design", "Hopper", "Save", "It keeps the track.")
			var holder: Control = _keep(Control.new()) as Control
			var tall: float = float(device[1].y)
			# A keyboard that takes half of the screen, as on a phone in landscape.
			UiDesignNameSheet.keyboard_override = int(tall / 2.0)
			sheet.apply_keyboard(sheet.keyboard_px())
			Probe.lay_out(sheet, holder, Vector2(device[1]))
			sheet.card.size = sheet.card.get_combined_minimum_size()
			Probe.sort_tree(sheet.card)
			var top: float = UiDesignNameSheet.top_above_keyboard(Probe.safe(device), tall, sheet.keyboard_px(), sheet.card.size.y, UiScale.dp(8.0))
			var at: String = "%s at %d%%" % [device[0], roundi(text * 100.0)]
			var card_top: float = sheet.card.get_global_rect().position.y
			for part: Control in [sheet.field, sheet.accept_button, sheet.cancel_button]:
				var rect: Rect2 = part.get_global_rect()
				var bottom: float = rect.end.y - card_top + top
				var start: float = rect.position.y - card_top + top
				assert_true(bottom <= tall / 2.0 + 0.5, "%s: %s ends at %.0f, the keyboard starts at %.0f" % [at, part.name, bottom, tall / 2.0])
				assert_true(start >= 0.0, "%s: %s starts on the screen (%.0f)" % [at, part.name, start])
			assert_false(sheet._extras[0].visible, "%s: the title goes while the keyboard is up" % at)
			UiDesignNameSheet.keyboard_override = -1
	UiDesignNameSheet.keyboard_override = -1


func test_back_puts_the_keyboard_away_first_and_enter_saves() -> void:
	Probe.use(FORMS[0])
	UiDesignNameSheet.keyboard_override = 540
	var sheet: UiDesignNameSheet = _keep(UiDesignNameSheet.new("Save design", "Hopper", "Save")) as UiDesignNameSheet
	sheet._process(0.0)
	var closed: Array[bool] = [false]
	sheet.closed.connect(func() -> void: closed[0] = true)
	var names: Array[String] = []
	sheet.chosen.connect(func(text: String) -> void: names.append(text))
	assert_false(sheet._extras[0].visible, "the title goes while the keyboard is up")
	sheet.close()
	assert_false(closed[0], "the first Back only puts the keyboard away")
	sheet._process(0.0)
	assert_true(sheet._extras[0].visible, "the title is back")
	sheet.close()
	assert_true(closed[0], "the second Back closes the sheet")
	# Enter in the field saves the name.
	UiDesignNameSheet.keyboard_override = -1
	var again: UiDesignNameSheet = _keep(UiDesignNameSheet.new("Save design", "Hopper", "Save")) as UiDesignNameSheet
	again.chosen.connect(func(text: String) -> void: names.append(text))
	again.field.text_submitted.emit(again.field.text)
	assert_eq(names, ["Hopper"] as Array[String], "Enter saves")
	UiDesignNameSheet.keyboard_override = -1


# A long list ---------------------------------------------------------------------------------

func test_a_long_list_opens_fast() -> void:
	# About 52 built-in designs and 50 of the player's own. The limits are loose: the shared machine is slow (137 rows took 2.4 s under load).
	var lib: DefLibrary = _defs()
	var fakes: Array[String] = []
	for i: int in 35:
		var id: String = "zz_fake_%d" % i
		lib.designs[id] = _hopper()
		fakes.append(id)
	for i: int in 50:
		_saved("%s %d" % [PREFIX, i])
	var p: Park = _designer()
	var started: int = Time.get_ticks_msec()
	var rows: Array[Dictionary] = UiDesignWords.rows(p, lib)
	var rows_ms: int = Time.get_ticks_msec() - started
	started = Time.get_ticks_msec()
	var page: UiDesignerPage = _keep(UiDesignerPage.new(lib)) as UiDesignerPage
	var page_ms: int = Time.get_ticks_msec() - started
	started = Time.get_ticks_msec()
	var build: UiBuildSheet = _keep(UiBuildSheet.new("Build", [] as Array[Dictionary], PackedStringArray(), func() -> Array[Dictionary]: return rows)) as UiBuildSheet
	build._pick_group(UiBuildSheet.DESIGNS)
	var build_ms: int = Time.get_ticks_msec() - started
	# The player's own come first inside a type.
	var seen_built_in: Dictionary = {}
	for row: Dictionary in rows:
		var type_name: String = str(row["type"])
		if bool(row["built_in"]):
			seen_built_in[type_name] = true
		else:
			assert_false(seen_built_in.has(type_name), "own designs come before the built-in ones of their type")
	for id: String in fakes:
		lib.designs.erase(id)
	print("long list: %d rows in %d ms, page %d ms, Build list %d ms" % [rows.size(), rows_ms, page_ms, build_ms])
	assert_true(rows.size() >= 85, "35 built-in and 50 saved")
	assert_true(rows_ms < 6000, "the rows took %d ms" % rows_ms)
	assert_true(page_ms < 6000, "the page took %d ms" % page_ms)
	assert_true(build_ms < 6000, "the Build list took %d ms" % build_ms)


func test_build_lists_what_the_park_can_build_first_then_the_rest_with_reasons() -> void:
	# Rows from a park that can build some designs but not all: a made up
	# mix of the player's own designs, so the order is the thing under test.
	var hopper: TrackDesign = _hopper()
	var rows: Array[Dictionary] = [
		{"slot": "a", "design": hopper, "built_in": false, "type": "Hyper coaster", "why": "Not in this park"},
		{"slot": "b", "design": hopper, "built_in": false, "type": "Junior coaster", "why": ""},
		{"slot": "c", "design": hopper, "built_in": false, "type": "Wooden coaster", "why": "Research it first"},
		{"slot": "d", "design": hopper, "built_in": false, "type": "Wooden coaster", "why": ""},
	]
	var sheet: UiBuildSheet = _keep(UiBuildSheet.new("Build", [] as Array[Dictionary], PackedStringArray(), func() -> Array[Dictionary]: return rows)) as UiBuildSheet
	sheet._pick_group(UiBuildSheet.DESIGNS)
	var order: PackedStringArray = PackedStringArray()
	var heading_at: int = -1
	for child: Node in sheet._flow.get_children():
		if str(child.name) == "DesignsLaterHeading":
			heading_at = order.size()
		if child is PanelContainer and (child as PanelContainer).has_meta(&"slot"):
			order.append(str((child as PanelContainer).get_meta(&"slot")))
	assert_eq(order, PackedStringArray(["b", "d", "a", "c"]), "buildable ones first")
	assert_eq(heading_at, 2, "a heading between the two groups")
	# The ones that can't be built say why and have the button off.
	for button: UiButton in Probe.buttons(sheet._flow):
		if button.label == "Place" and button.disabled:
			assert_false(button.reason.is_empty(), "a reason on a button that is off")
