# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What the build cards say about a thing besides its name: who it is for, and
## a "New" tag on one the park just finished researching, which goes once the
## player picks it.

var defs: DefLibrary
var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	UiSettings.persist = false
	UiSettings.tips_seen.clear()
	defs = DefLoader.new().load_all()
	park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiSettings.tips_seen.clear()
	UiSettings.persist = true


func _entry(id: String) -> Dictionary:
	for entry: Dictionary in UiCatalog.build_entries(park, defs):
		if str(entry["id"]) == id:
			return entry
	return {}


func test_cards_say_who_the_ride_is_for() -> void:
	var entries: Array[Dictionary] = UiCatalog.build_entries(park, defs)
	var said: int = 0
	for entry: Dictionary in entries:
		if str(entry["kind"]) == "ride" and not bool(entry["tracked"]) or str(entry["kind"]) == "stall":
			assert_false(str(entry["who"]).is_empty(), "%s has a line on who it is for" % str(entry["id"]))
			said += 1
	assert_true(said > 3)
	assert_eq(_entry("carousel")["who"], "Gentle. Good for little ones.")
	assert_eq(_entry("carousel")["sign"], "Families")
	assert_eq(_entry("big_wheel")["sign"], "Everyone")
	assert_eq(_entry("burger_stall")["sign"], "Hungry guests")
	assert_eq(_entry("big_wheel")["who"], "Gentle. Carries a crowd.")


func test_a_just_researched_item_is_new_until_picked() -> void:
	park.research.done = PackedStringArray(["old_one", "carousel"])
	assert_true(UiCatalog.is_new(park, "carousel"))
	assert_false(UiCatalog.is_new(park, "burger_stall"))
	var sheet: UiBuildSheet = UiBuildSheet.new("Build")
	nodes.append(sheet)
	var card: PanelContainer = sheet._make_card(_entry("carousel"))
	nodes.append(card)
	assert_not_null(card.find_child("NewTag", true, false), "the tag is on the card")
	UiCatalog.mark_seen("carousel")
	assert_false(UiCatalog.is_new(park, "carousel"))
	var again: PanelContainer = sheet._make_card(_entry("carousel"))
	nodes.append(again)
	assert_null(again.find_child("NewTag", true, false))


func test_only_the_last_few_count_as_new() -> void:
	park.research.done = PackedStringArray(["a", "b", "c", "d", "e"])
	assert_false(UiCatalog.is_new(park, "a"))
	assert_false(UiCatalog.is_new(park, "b"))
	assert_true(UiCatalog.is_new(park, "c"))
	assert_true(UiCatalog.is_new(park, "e"))


func test_scenery_cards_no_longer_all_say_the_same() -> void:
	var lines: Dictionary = {}
	for entry: Dictionary in UiCatalog.scenery_entries(park, defs):
		lines[str(entry["stat"])] = true
	assert_false(lines.has("Makes the park look better."))


func test_the_card_shows_the_rides_own_sentence_and_a_sign() -> void:
	var sheet: UiBuildSheet = UiBuildSheet.new("Build")
	nodes.append(sheet)
	var card: PanelContainer = sheet._make_card(_entry("carousel"))
	nodes.append(card)
	var blurb: Label = card.find_child("Blurb", true, false) as Label
	assert_not_null(blurb, "the card has the ride's sentence")
	assert_eq(blurb.text, defs.ride("carousel").blurb)
	assert_not_null(card.find_child("WhoSign", true, false), "the sign says who it is for")
	var texts: String = ""
	for node: Node in card.find_children("*", "Label", true, false):
		texts += (node as Label).text + "|"
	assert_true(texts.contains("Families"), texts)


func test_every_ride_and_stall_has_a_sign_with_a_word() -> void:
	for entry: Dictionary in UiCatalog.build_entries(park, defs):
		if bool(entry["tracked"]):
			continue
		assert_false(str(entry["sign"]).is_empty(), str(entry["id"]))
		assert_ne(str(entry["sign_icon"]), "", str(entry["id"]))


func _lone_coaster_sheet(rows: Array[Dictionary]) -> UiBuildSheet:
	var one: Array[Dictionary] = []
	for entry: Dictionary in UiCatalog.build_entries(park, defs):
		if str(entry["id"]) == "looping_coaster":
			entry["locked"] = false
			one.append(entry)
	assert_eq(one.size(), 1, "one coaster in the list")
	var sheet: UiBuildSheet = UiBuildSheet.new("Build", one, PackedStringArray(["Coasters"]), func() -> Array[Dictionary]: return rows)
	nodes.append(sheet)
	sheet._card = UiKit.card(UiPal.PAPER, 10.0, Color(0, 0, 0, 0), 22.0)
	sheet.add_child(sheet._card)
	sheet._scroller = ScrollContainer.new()
	sheet._card.add_child(sheet._scroller)
	sheet._group = "Coasters"
	sheet._fill_cards()
	return sheet


func _ready_rows(buildable: bool) -> Array[Dictionary]:
	var design: TrackDesign = defs.designs.values()[0]
	var row: Dictionary = {"why": "" if buildable else "Needs research.", "slot": "a", "type": "Looping Coaster", "built_in": true, "design": design, "heat": UiDesignWords.heat(design), "suits": UiDesignWords.suits(design)}
	var rows: Array[Dictionary] = [row]
	return rows


func test_a_lone_coaster_gets_the_ready_made_coasters_above_it() -> void:
	var sheet: UiBuildSheet = _lone_coaster_sheet(_ready_rows(true))
	var strip: Node = sheet.find_child("ReadyStrip", true, false)
	assert_not_null(strip, "the ready made coasters this park can build")
	assert_null(sheet.find_child("DesignsCard", true, false), "the old card for saved designs is gone")
	var words: String = ""
	for node: Node in strip.find_children("*", "Label", true, false):
		words += (node as Label).text + "|"
	assert_true(words.contains("Ready to ride"), words)


func test_no_buildable_designs_means_no_ready_strip_above_a_lone_coaster() -> void:
	var sheet: UiBuildSheet = _lone_coaster_sheet(_ready_rows(false))
	assert_null(sheet.find_child("ReadyStrip", true, false), "no empty promise")


func test_at_large_text_the_place_button_is_above_the_sentence() -> void:
	UiScale.text_scale = 2.0
	var sheet: UiBuildSheet = UiBuildSheet.new("Build")
	nodes.append(sheet)
	var card: PanelContainer = sheet._make_card(_entry("carousel"))
	nodes.append(card)
	var box: Node = card.get_child(0)
	var button_at: int = -1
	var blurb_at: int = -1
	for i: int in box.get_child_count():
		var child: Node = box.get_child(i)
		if child is UiButton:
			button_at = i
		elif child.name == &"Blurb":
			blurb_at = i
	UiScale.text_scale = 1.0
	assert_true(button_at > 0 and blurb_at > 0)
	assert_true(button_at < blurb_at, "the button comes before the sentence")
