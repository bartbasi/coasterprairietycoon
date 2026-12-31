# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The pages for many rides (RIDES_80): a long coaster list has a search and the
## Calm, Medium and Wild filter, a card for a type with no table row still looks
## decent, and a ready type has a row and a picture of its own.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func after_each() -> void:
	UiScale.k = 1.0


func _entries(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in count:
		out.append({
			"id": "type_%d" % i, "kind": "ride", "name": "Type %d" % i, "blurb": "Rides on a rail %d." % i,
			"character": "Rides on a rail %d." % i, "cost": 1000, "cgroup": i % 5,
			"heat": ["Calm", "Medium", "Wild"][i % 3],
			"facts": "$5.00 a meter. Up to 30 m high.", "ratings": "", "locked": i % 7 == 6, "unlock": "Needs research.",
		})
	return out


func _cards(root: Node) -> int:
	var n: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is PanelContainer and node.has_meta(&"coaster_id"):
			n += 1
		stack.append_array(node.get_children())
	return n


func test_a_short_list_has_no_search_and_a_long_one_has() -> void:
	var short: VBoxContainer = UiCoasterCards.build(_entries(8), 900.0, Callable())
	assert_null(short.find_child("Search", true, false))
	var long_list: VBoxContainer = UiCoasterCards.build(_entries(38), 900.0, Callable())
	assert_not_null(long_list.find_child("Search", true, false))
	assert_eq(_cards(long_list), 38)
	short.free()
	long_list.free()


func test_the_heat_filter_and_the_search_narrow_the_list() -> void:
	var entries: Array[Dictionary] = _entries(38)
	assert_eq(UiCoasterCards.filtered(entries, "", "").size(), 38)
	var calm: Array[Dictionary] = UiCoasterCards.filtered(entries, "", "Calm")
	assert_eq(calm.size(), 13)
	for entry: Dictionary in calm:
		assert_eq(str(entry["heat"]), "Calm")
	assert_eq(UiCoasterCards.filtered(entries, "type 12", "").size(), 1)
	assert_eq(UiCoasterCards.filtered(entries, "type 12", "Wild").size(), 0, "type 12 is not wild")
	assert_eq(UiCoasterCards.filtered(entries, "xyz", "").size(), 0)


func test_the_chips_and_the_box_change_what_is_shown() -> void:
	var column: VBoxContainer = UiCoasterCards.build(_entries(38), 900.0, Callable())
	var search: LineEdit = column.find_child("Search", true, false) as LineEdit
	search.text = "type 3"
	search.text_changed.emit("type 3")
	assert_eq(_cards(column), 9, "Type 3 and Type 30 to Type 37 are named like it")
	search.text = "zzz"
	search.text_changed.emit("zzz")
	assert_eq(_cards(column), 0)
	var found: bool = false
	for node: Node in column.find_children("*", "Label", true, false):
		found = found or (node as Label).text == "Nothing matches that."
	assert_true(found, "an empty search says so")
	column.free()


func test_a_card_shows_its_heat_in_a_word_and_a_picture() -> void:
	var entry: Dictionary = _entries(3)[2]
	var card: PanelContainer = UiCoasterCards.card(entry, func(_e: Dictionary) -> void: pass)
	var mark: Node = card.find_child("HeatMark", true, false)
	assert_not_null(mark)
	var words: String = ""
	for node: Node in mark.get_children():
		if node is Label:
			words = (node as Label).text
	assert_eq(words, "Wild")
	card.free()


func test_a_type_with_no_row_gets_a_fair_card_and_a_stable_look() -> void:
	assert_eq(UiCoasterInfo.group_of("unknown_type"), UiCoasterInfo.GROUPS.size())
	assert_eq(UiCoasterInfo.line_of("unknown_type", "Its own words."), "Its own words.")
	assert_eq(UiCoasterInfo.ratings_text("unknown_type"), "")
	assert_eq(UiCoasterInfo.heat_of("unknown_type", "Medium"), "Medium")
	var a: Dictionary = UiCoasterArt.look_of("unknown_type")
	var b: Dictionary = UiCoasterArt.look_of("unknown_type")
	assert_eq(a["color"], b["color"])
	assert_ne(UiCoasterArt.look_of("unknown_type")["color"], UiCoasterArt.look_of("another_one")["color"])
	assert_true(float(a["hills"]) >= 2.0)


func test_every_pack_l_type_has_a_row_a_look_and_a_heat() -> void:
	for id: String in ["floorless_coaster", "blade_coaster", "superbike_coaster", "pipeline_coaster", "twin_spike", "trapdoor_coaster", "somersault_coaster", "storm_launch", "backwards_coaster", "giga_coaster", "super_hybrid", "cloud_coaster", "toboggan_run", "treetop_cycles", "steeple_chase", "soapbox_derby", "dragon_family", "sidecar_coaster", "swing_boats", "bamboo_rapids"]:
		assert_true(UiCoasterInfo.TABLE.has(id), id)
		assert_true(UiCoasterArt.LOOKS.has(id), id)
		assert_true(UiCatalog.HEATS.has(UiCoasterInfo.heat_of(id, "")), id)
		assert_true(UiCoasterInfo.GROUPS.size() > UiCoasterInfo.group_of(id), id)
