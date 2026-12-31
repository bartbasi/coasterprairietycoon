# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The scenery sheet with theme and kind chips and the items used lately, and
## the set row over the tool strip (UX 5.3): the sheet chip, Look inside and
## the pieces of the open item's set.

var shell: UiAppShell
var nodes: Array[Node] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	UiCatalog.recent = PackedStringArray()
	UiBuildSheet._last.clear()


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	if shell != null and is_instance_valid(shell):
		shell.free()
	UiCatalog.recent = PackedStringArray()
	UiBuildSheet._last.clear()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true


func _screen() -> UiParkScreen:
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = DefLoader.new().load_all()
	shell._setup(false)
	shell._begin_new("sandbox_meadow")
	shell.park_screen._rebuild_height_chips()
	shell.park_screen.tool_bar.rebuild(UiScale.Form.COMPACT, false)
	shell.park_screen._rebuild_set_row()
	return shell.park_screen


func _entries() -> Array[Dictionary]:
	var screen: UiParkScreen = _screen()
	return UiCatalog.scenery_entries(screen.park, screen.park.defs)


func _sheet(entries: Array[Dictionary]) -> UiBuildSheet:
	var sheet: UiBuildSheet = UiBuildSheet.new("Scenery", entries, UiCatalog.SCENERY_GROUPS)
	nodes.append(sheet)
	# Not in a tree, so _ready never ran: lay the cards out by hand.
	sheet._fill_cards()
	return sheet


func _chip_words(box: Container) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for chip: Node in box.get_children():
		if chip is UiButton:
			out.append((chip as UiButton).label)
	return out


func _card_ids(sheet: UiBuildSheet) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for card: Node in sheet._flow.get_children():
		if card.has_meta(&"def_id"):
			out.append(str(card.get_meta(&"def_id")))
	return out


func test_every_item_has_a_theme_and_one_kind_chip() -> void:
	var entries: Array[Dictionary] = _entries()
	assert_true(entries.size() > 100)
	for entry: Dictionary in entries:
		assert_true(entry.has("theme"), str(entry["id"]))
		assert_true(UiCatalog.SCENERY_KINDS.has(str(entry["kind_label"])), "%s has kind %s" % [entry["id"], entry["kind_label"]])


func test_the_sheet_has_kind_and_theme_chips_and_walls_sit_one_pick_away() -> void:
	var sheet: UiBuildSheet = _sheet(_entries())
	var kinds: PackedStringArray = _chip_words(sheet._chips)
	assert_true(kinds.has("Walls and fences"), str(kinds))
	assert_true(kinds.has("Trees and plants"))
	assert_false(kinds.has(UiCatalog.RECENT), "nothing used yet")
	var themes: PackedStringArray = _chip_words(sheet._theme_chips)
	assert_eq(themes[0], "General")
	assert_true(themes.has("Fairground") and themes.has("Western"))
	sheet._pick_theme("fairground")
	sheet._pick_group("Walls and fences")
	var ids: PackedStringArray = _card_ids(sheet)
	assert_true(ids.size() > 0 and ids.size() <= 8, "a short list, not one long one: %d" % ids.size())
	for id: String in ids:
		var entry: Dictionary = {}
		for e: Dictionary in sheet._entries:
			if str(e["id"]) == id:
				entry = e
		assert_eq(str(entry["theme"]), "fairground")
		assert_eq(str(entry["kind_label"]), "Walls and fences")


func test_a_theme_without_the_chosen_kind_moves_to_a_kind_it_has() -> void:
	var sheet: UiBuildSheet = _sheet(_entries())
	sheet._pick_group("Path items")
	sheet._pick_theme("castle")
	assert_ne(sheet._group, "Path items", "path items are General only")
	assert_true(sheet._groups.has(sheet._group))
	assert_true(_card_ids(sheet).size() > 0)


func test_used_lately_comes_first_newest_first_at_most_eight() -> void:
	var entries: Array[Dictionary] = _entries()
	for i: int in 11:
		UiCatalog.note_recent(str(entries[i]["id"]))
	UiCatalog.note_recent(str(entries[3]["id"]))
	assert_eq(UiCatalog.recent.size(), UiCatalog.RECENT_MAX)
	assert_eq(UiCatalog.recent[0], str(entries[3]["id"]), "picked again, so first")
	var sheet: UiBuildSheet = _sheet(entries)
	assert_eq(_chip_words(sheet._chips)[0], UiCatalog.RECENT)
	assert_eq(sheet._group, UiCatalog.RECENT)
	sheet.build_all()
	assert_eq(_card_ids(sheet).size(), UiCatalog.RECENT_MAX)
	assert_eq(_card_ids(sheet)[0], str(entries[3]["id"]))
	assert_false(sheet._theme_scroll.visible, "the themes do not apply to the used list")


func test_the_last_choice_is_kept_for_the_session() -> void:
	var entries: Array[Dictionary] = _entries()
	var first: UiBuildSheet = _sheet(entries)
	first._pick_theme("pirate")
	first._pick_group("Roofs")
	var second: UiBuildSheet = _sheet(entries)
	assert_eq(second._theme, "pirate")
	assert_eq(second._group, "Roofs")


func test_chips_are_48_dp_tall() -> void:
	var sheet: UiBuildSheet = _sheet(_entries())
	for box: Container in [sheet._chips, sheet._theme_chips]:
		for chip: Node in box.get_children():
			assert_true((chip as Control).custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)


func _wall_id(screen: UiParkScreen) -> String:
	var ids: Array = screen.park.defs.scenery.keys()
	ids.sort()
	for id: Variant in ids:
		var def: SceneryDef = screen.park.defs.scenery_item(str(id))
		if def.theme == "fairground" and WorldArea.is_edge_def(def) and not def.cap and def.role != "gate" and not screen.tools.set_pieces().is_empty():
			return def.id
	return ""


func _first_set_id(screen: UiParkScreen) -> String:
	var ids: Array = screen.park.defs.scenery.keys()
	ids.sort()
	for id: Variant in ids:
		var def: SceneryDef = screen.park.defs.scenery_item(str(id))
		if def.theme == "fairground" and WorldArea.is_edge_def(def) and not def.cap and def.role != "gate":
			screen.tools.start_place("scenery", def.id)
			if not screen.tools.set_pieces().is_empty():
				return def.id
	return ""


func test_the_set_row_shows_the_pieces_and_a_tap_switches_the_piece() -> void:
	var screen: UiParkScreen = _screen()
	var id: String = _first_set_id(screen)
	assert_ne(id, "", "a fairground wall that has a set")
	screen._refresh_set_row()
	var row: UiSetRow = screen._set_row
	assert_true(row.visible)
	var pieces: Array[Dictionary] = screen.tools.set_pieces()
	assert_eq(row.piece_chips.size(), pieces.size())
	var chosen: int = 0
	for chip: UiPieceChip in row.piece_chips:
		assert_true(chip.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
		if chip.chosen:
			chosen += 1
			assert_eq(chip.line_label.text, "Chosen")
			assert_eq(chip.piece_id, id)
	assert_eq(chosen, 1)
	var other: UiPieceChip = null
	for chip2: UiPieceChip in row.piece_chips:
		if not chip2.chosen:
			other = chip2
			break
	assert_not_null(other)
	other.pressed.emit()
	assert_eq(screen.tools.placer.def_id, other.piece_id, "one tap, the piece changed")
	screen._refresh_set_row()
	assert_eq(row.piece_chips.size(), pieces.size(), "the same set")
	for chip3: UiPieceChip in row.piece_chips:
		assert_eq(chip3.chosen, chip3.piece_id == other.piece_id)


func test_an_item_of_no_set_has_no_piece_chips_but_keeps_the_sheet_chip() -> void:
	var screen: UiParkScreen = _screen()
	screen.tools.start_place("scenery", "bush_round")
	screen._refresh_set_row()
	var row: UiSetRow = screen._set_row
	assert_true(row.visible)
	assert_eq(row.piece_chips.size(), 0)
	assert_true(row.sheet_chip.visible)
	var asked: Array[bool] = [false]
	row.sheet_requested.connect(func() -> void: asked[0] = true)
	row.sheet_chip.pressed.emit()
	assert_true(asked[0])
	assert_not_null(screen.tools.placer, "the tool stays open")
	screen.tools.cancel()
	screen._refresh_set_row()
	assert_false(row.visible, "no scenery tool, no row")


func test_look_inside_reads_and_sets_the_tools_and_says_on_in_words() -> void:
	var screen: UiParkScreen = _screen()
	screen.tools.start_place("scenery", "bush_round")
	screen._refresh_set_row()
	var row: UiSetRow = screen._set_row
	assert_true(row.look_button.visible)
	assert_true(row.look_button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	assert_eq(row.look_button.label, "Look inside: off")
	assert_false(row.look_button.active)
	row.look_button.pressed.emit()
	assert_true(screen.tools.see_inside(), "the press went to the tools")
	screen._refresh_set_row()
	assert_eq(row.look_button.label, "Look inside: on")
	assert_true(row.look_button.active)
	assert_true(row.look_button.tick, "a check mark too")
	row.look_button.pressed.emit()
	assert_false(screen.tools.see_inside())


func test_a_path_item_gets_the_sheet_chip_but_no_look_inside() -> void:
	var screen: UiParkScreen = _screen()
	var bench: String = ""
	for entry: Dictionary in UiCatalog.scenery_entries(screen.park, screen.park.defs):
		if str(entry["kind"]) == "item":
			bench = str(entry["id"])
			break
	assert_ne(bench, "")
	screen.tools.start_place("item", bench)
	screen._refresh_set_row()
	assert_true(screen._set_row.visible)
	assert_false(screen._set_row.look_button.visible)


func test_views_has_a_look_inside_row_that_says_its_state() -> void:
	var screen: UiParkScreen = _screen()
	screen._open_views()
	var found: Array[String] = []
	for popover: Node in screen.find_children("*", "UiPopover", true, false):
		for button: Node in popover.find_children("*", "UiButton", true, false):
			if (button as UiButton).label.begins_with("Look inside"):
				found.append((button as UiButton).label)
	assert_eq(found, ["Look inside: off"] as Array[String])


func test_a_compact_set_row_keeps_its_two_buttons_and_hides_the_pieces() -> void:
	var screen: UiParkScreen = _screen()
	_first_set_id(screen)
	screen._refresh_set_row()
	var row: UiSetRow = screen._set_row
	assert_true(row.piece_chips.size() > 0)
	row.set_compact(true)
	for chip: UiPieceChip in row.piece_chips:
		assert_false(chip.visible, "pieces hidden on a short screen")
	assert_true(row.sheet_chip.visible, "the sheet chip stays")
	row.set_compact(false)
	for chip2: UiPieceChip in row.piece_chips:
		assert_true(chip2.visible)


func test_on_walls_lists_the_wall_items_of_every_theme_in_groups_and_they_stay_under_their_theme() -> void:
	var entries: Array[Dictionary] = _entries()
	var sheet: UiBuildSheet = _sheet(entries)
	var wall_ids: PackedStringArray = PackedStringArray()
	var wall_themes: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		if bool(entry.get("face", false)):
			wall_ids.append(str(entry["id"]))
			if not wall_themes.has(str(entry["theme"])):
				wall_themes.append(str(entry["theme"]))
	assert_true(wall_ids.size() > 3 and wall_themes.size() > 1, "wall items in several themes")
	# With a theme picked, the chip is there and shows the items of all themes.
	sheet._pick_theme("fairground")
	assert_true(_chip_words(sheet._chips).has(UiCatalog.ON_WALLS), str(_chip_words(sheet._chips)))
	sheet._pick_group(UiCatalog.ON_WALLS)
	sheet.build_all()
	var ids: PackedStringArray = _card_ids(sheet)
	ids.sort()
	wall_ids.sort()
	assert_eq(ids, wall_ids, "every wall item, not one theme's")
	var headings: PackedStringArray = PackedStringArray()
	for node: Node in sheet._flow.get_children():
		if node.has_meta(&"theme_heading"):
			headings.append((node as Label).text)
	assert_eq(headings.size(), wall_themes.size(), "a heading for each theme: %s" % str(headings))
	assert_false(sheet._theme_scroll.visible, "the theme row has nothing to do here")
	# Each stays under its own theme and kind.
	sheet._pick_theme("fairground")
	var by_id: Dictionary = {}
	for entry: Dictionary in entries:
		by_id[str(entry["id"])] = entry
	for id: String in wall_ids:
		var entry: Dictionary = by_id[id]
		sheet._pick_theme(str(entry["theme"]))
		sheet._pick_group(str(entry["kind_label"]))
		sheet.build_all()
		assert_true(_card_ids(sheet).has(id), "%s stays under %s" % [id, entry["kind_label"]])
