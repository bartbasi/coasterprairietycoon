# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ride menu for a long list of rides: search, the Calm, Medium and Wild
## filter, sort, cards built a few a frame, and pictures that wait until they
## scroll into view. Also times opening the menu with 150 made up rides.

var nodes: Array[Node] = []
var park: Park


func before_each() -> void:
	UiBuildSheet._last.clear()
	UiSettings.persist = false
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new()
	park.defs = defs


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiBuildSheet._last.clear()
	UiSettings.persist = true


func _real() -> Array[Dictionary]:
	return UiCatalog.build_entries(null, park.defs)


func _made_up(count: int) -> Array[Dictionary]:
	var base: Array[Dictionary] = []
	for entry: Dictionary in _real():
		if str(entry["kind"]) == "ride" and not bool(entry["tracked"]):
			base.append(entry)
	var out: Array[Dictionary] = []
	for i: int in count:
		var copy: Dictionary = (base[i % base.size()] as Dictionary).duplicate()
		copy["id"] = "made_up_%d" % i
		copy["name"] = "%s %d" % [copy["name"], i]
		copy["cost"] = 1000 + (i * 37) % 900
		copy["group"] = "Thrill"
		out.append(copy)
	return out


func _sheet(entries: Array[Dictionary], in_tree: bool = false) -> UiBuildSheet:
	var sheet: UiBuildSheet = UiBuildSheet.new("Build", entries, UiCatalog.BUILD_GROUPS)
	nodes.append(sheet)
	if in_tree:
		(Engine.get_main_loop() as SceneTree).root.add_child(sheet)
	else:
		sheet._fill_cards()
	return sheet


func _names(sheet: UiBuildSheet) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for card: Node in sheet._flow.get_children():
		if card.has_meta(&"def_id"):
			out.append(str(card.get_meta(&"def_id")))
	return out


func _entry(sheet: UiBuildSheet, id: String) -> Dictionary:
	for e: Dictionary in sheet._entries:
		if str(e["id"]) == id:
			return e
	return {}


func test_the_tools_show_only_for_a_long_menu() -> void:
	var small: UiBuildSheet = _sheet(_real().slice(0, 10))
	assert_false(small._tools)
	var long_list: UiBuildSheet = _sheet(_made_up(60))
	assert_true(long_list._tools)
	assert_not_null(long_list._search)


func test_search_finds_rides_in_every_group_by_name() -> void:
	var sheet: UiBuildSheet = _sheet(_real())
	sheet._pick_group("Gentle")
	sheet._on_query("carousel")
	sheet._query_done()
	sheet.build_all()
	var ids: PackedStringArray = _names(sheet)
	assert_true(ids.has("carousel"), str(ids))
	for id: String in ids:
		var e: Dictionary = _entry(sheet, id)
		assert_true(str(e["name"]).to_lower().contains("carousel") or str(e["blurb"]).to_lower().contains("carousel"))
	sheet._on_query("zzzz nothing")
	sheet._query_done()
	assert_eq(_names(sheet).size(), 0)
	sheet._on_query("")
	sheet._query_done()
	sheet.build_all()
	assert_true(_names(sheet).size() > 0, "an empty box is the group again")


func test_the_heat_filter_keeps_only_that_heat() -> void:
	var sheet: UiBuildSheet = _sheet(_real())
	sheet._pick_group("Thrill")
	sheet.build_all()
	var all: int = _names(sheet).size()
	sheet._pick_heat("Wild")
	sheet.build_all()
	var wild: PackedStringArray = _names(sheet)
	assert_true(wild.size() > 0 and wild.size() < all, "wild is some of the thrill rides")
	for id: String in wild:
		assert_eq(str(_entry(sheet, id)["heat"]), "Wild")
	sheet._pick_heat("")
	sheet.build_all()
	assert_eq(_names(sheet).size(), all)


func test_sort_by_price_thrill_and_size_changes_the_order() -> void:
	var sheet: UiBuildSheet = _sheet(_made_up(40))
	sheet._pick_group("Thrill")
	sheet.build_all()
	sheet._next_sort()
	assert_eq(sheet._sort, "New")
	sheet._next_sort()
	assert_eq(sheet._sort, "Price")
	sheet.build_all()
	var prices: Array[int] = []
	for id: String in _names(sheet):
		prices.append(int(_entry(sheet, id)["cost"]))
	for i: int in range(1, prices.size()):
		assert_true(prices[i - 1] <= prices[i], "cheapest first")
	sheet._next_sort()
	assert_eq(sheet._sort, "Thrill")
	sheet.build_all()
	var thrills: Array[int] = []
	for id2: String in _names(sheet):
		thrills.append(int(_entry(sheet, id2)["thrill"]))
	for j: int in range(1, thrills.size()):
		assert_true(thrills[j - 1] >= thrills[j], "most thrilling first")
	sheet._next_sort()
	sheet._next_sort()
	assert_eq(sheet._sort, "Default")
	assert_eq(sheet._sort_chip.label, "Sort: Default")


func test_sort_new_brings_rides_not_seen_yet_to_the_top_in_their_order() -> void:
	var made: Array[Dictionary] = _made_up(40)
	for entry: Dictionary in made:
		entry["new"] = false
	made[31]["new"] = true
	made[37]["new"] = true
	var sheet: UiBuildSheet = _sheet(made)
	sheet._pick_group("Thrill")
	sheet._next_sort()
	assert_eq(sheet._sort, "New")
	sheet.build_all()
	var names: PackedStringArray = _names(sheet)
	assert_eq(names[0], "made_up_31")
	assert_eq(names[1], "made_up_37")
	assert_eq(names[2], "made_up_0", "the rest keep their order")


func test_a_long_list_comes_a_few_cards_at_a_time() -> void:
	var sheet: UiBuildSheet = _sheet(_made_up(150))
	assert_eq(_names(sheet).size(), UiBuildSheet.CARDS_FIRST, "only the first cards at once")
	# The frame a list was made in is left for its layout: the cards come the next one.
	sheet._process(0.016)
	assert_eq(_names(sheet).size(), UiBuildSheet.CARDS_FIRST, "not in the frame it was made in")
	sheet._made_frame = -1
	sheet._process(0.016)
	var after_one: int = _names(sheet).size()
	assert_true(after_one > UiBuildSheet.CARDS_FIRST and after_one <= UiBuildSheet.CARDS_FIRST + UiBuildSheet.CARDS_NEXT, "a few more: %d" % after_one)
	sheet.build_all()
	assert_eq(_names(sheet).size(), 150)


func test_cards_ask_for_their_picture_only_when_in_view() -> void:
	var sheet: UiBuildSheet = _sheet(_made_up(30))
	var thumbs: Array[Node] = sheet._flow.find_children("*", "UiThumbView", true, false)
	assert_true(thumbs.size() > 0)
	for thumb: Node in thumbs:
		assert_true((thumb as UiThumbView).lazy)
		assert_false((thumb as UiThumbView).requested(), "nothing is asked for until it is seen")


func test_the_coasters_list_has_no_filter_row_until_a_search_starts() -> void:
	var sheet: UiBuildSheet = _sheet(_real())
	sheet._pick_group("Coasters")
	assert_false(sheet._tools_scroll.visible)
	sheet._on_query("wild")
	sheet._query_done()
	assert_true(sheet._tools_scroll.visible, "the search box stays while searching")


func test_tool_chips_are_48_dp_tall() -> void:
	var sheet: UiBuildSheet = _sheet(_real())
	for chip: UiButton in sheet._heat_chips:
		assert_true(chip.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	assert_true(sheet._sort_chip.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	assert_true(sheet._search.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)


func test_opening_the_menu_with_150_made_up_rides_is_quick_and_light() -> void:
	var entries: Array[Dictionary] = _made_up(150)
	# One small menu first, so the fonts and the theme are already loaded.
	var warm: UiBuildSheet = _sheet(_real().slice(0, 8), true)
	nodes.erase(warm)
	warm.free()
	var mem_before: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	var start: int = Time.get_ticks_usec()
	var sheet: UiBuildSheet = _sheet(entries, true)
	sheet._pick_group("Thrill")
	var open_us: int = Time.get_ticks_usec() - start
	var first_cards: int = _names(sheet).size()
	var rest_start: int = Time.get_ticks_usec()
	sheet.build_all()
	var rest_us: int = Time.get_ticks_usec() - rest_start
	var node_count: int = sheet.find_children("*", "", true, false).size()
	var mem_after: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	print("MENU150 first %d cards in %.1f ms, the other %d in %.1f ms, %d nodes in all, static memory +%.0f KB" % [
		first_cards, float(open_us) / 1000.0, _names(sheet).size() - first_cards, float(rest_us) / 1000.0,
		node_count, (mem_after - mem_before) / 1024.0])
	assert_eq(_names(sheet).size(), 150)
	assert_true(open_us < 400_000, "opening took %d us" % open_us)


func test_the_price_button_is_up_under_the_name_on_a_short_screen_and_last_on_a_tall_one() -> void:
	var sheet: UiBuildSheet = _sheet(_made_up(30))
	var entry: Dictionary = _entry(sheet, "made_up_3")
	sheet._sheet_mode = false
	var short_box: Node = sheet._make_card(entry).get_child(0)
	var at: int = -1
	for i: int in short_box.get_child_count():
		if short_box.get_child(i) is UiButton:
			at = i
	assert_true(at >= 2 and at <= 3, "up under the name and the sign: %d" % at)
	sheet._sheet_mode = true
	var tall_box: Node = sheet._make_card(entry).get_child(0)
	assert_true(tall_box.get_child(tall_box.get_child_count() - 1) is UiButton, "last on a tall sheet")
	assert_true(UiBuildSheet.SHEET_SHARE > 0.6 and UiBuildSheet.SHEET_SHARE < 0.9)


func test_a_column_taken_off_is_freed_a_few_nodes_a_frame_and_nothing_is_left() -> void:
	var sheet: UiBuildSheet = _sheet(_made_up(40))
	sheet.build_all()
	var old: Node = sheet._flow
	var held: Array[Node] = [old]
	sheet._retire()
	assert_true(is_instance_valid(old), "the old column waits to be freed, off the screen")
	assert_null(old.get_parent(), "it is off the screen at once")
	assert_eq(sheet._graveyard.size(), 1)
	var guard: int = 0
	while not sheet._graveyard.is_empty() and guard < 2000:
		sheet._sweep(Time.get_ticks_usec())
		guard += 1
	assert_true(sheet._graveyard.is_empty(), "every column is freed in the end")
	assert_false(is_instance_valid(held[0]), "and nothing is left of it")


func test_a_sheet_that_closes_frees_the_columns_still_waiting() -> void:
	var sheet: UiBuildSheet = _sheet(_made_up(20), true)
	sheet.build_all()
	var old: Node = sheet._flow
	sheet._retire()
	# Tests run one step at a time and wait for nothing: free() runs the exit now.
	nodes.erase(sheet)
	sheet.free()
	assert_false(is_instance_valid(old), "no column is left behind")


func test_the_design_listing_is_kept_until_a_design_changes() -> void:
	var defs: DefLibrary = park.defs
	UiDesignWords.forget_listing()
	var first: Array[Dictionary] = UiDesignWords.listed(defs)
	assert_true(UiDesignWords.listed(defs) == first, "the same listing while the files are as they were")
	defs.designs["zz_listing_probe"] = TrackDesign.from_dict((defs.designs.values()[0] as TrackDesign).to_dict(), defs)
	var more: Array[Dictionary] = UiDesignWords.listed(defs)
	defs.designs.erase("zz_listing_probe")
	UiDesignWords.forget_listing()
	assert_eq(more.size(), first.size() + 1, "a design that came in shows")


## Nothing a coaster list made for cards that never came is left behind: the
## headings and grids of the groups still waiting are made by their own job, so
## dropping the jobs (another chip, a search word, the sheet closed) leaves
## nothing. Counted in all objects, orphans too, which needs no frame to pass.
func test_dropped_jobs_leave_no_heading_or_grid_behind() -> void:
	var plan: UiCoasterCards.Plan = UiCoasterCards.Plan.new()
	var coasters: Array[Dictionary] = []
	for entry: Dictionary in _real():
		if entry.has("cgroup"):
			coasters.append(entry)
	var groups: Dictionary = {}
	for entry2: Dictionary in coasters:
		groups[int(entry2["cgroup"])] = true
	assert_true(groups.size() >= 3, "the coaster types are in several groups")
	var warm: VBoxContainer = VBoxContainer.new()
	UiCoasterCards.fill(warm, coasters, 900.0, Callable(), null, false, {}, Callable(), plan)
	plan.drop()
	warm.free()
	var before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for i: int in 10:
		var body: VBoxContainer = VBoxContainer.new()
		UiCoasterCards.fill(body, coasters, 900.0, Callable(), null, false, {}, Callable(), plan)
		assert_true(plan.waiting(), "cards still wait")
		plan.drop()
		body.free()
	var after: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	assert_eq(int(after), int(before), "objects left behind by dropped jobs")
