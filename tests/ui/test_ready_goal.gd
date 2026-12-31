# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The excitement on a ready made card and the mark for the park's coaster goal:
## the number is cut to one decimal and never rounded up, the cards that count
## come first and the cheapest first, a type the park has already is left out, and
## the mark is a picture over the card's picture, so the card is not taller.

static var _lib: DefLibrary
var nodes: Array[Node] = []


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiSettings.persist = true
	UiParkScreen.saving_enabled = true


func _screen(park_id: String) -> UiParkScreen:
	var screen: UiParkScreen = UiParkScreen.new()
	assert_eq(screen.start_new(_defs(), _defs().scenario(park_id), null), "")
	screen.hud.rebuild(UiScale.Form.COMPACT, false)
	screen.set_speed(0)
	nodes.append(screen)
	return screen


func _texts(node: Node) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		out.append_array(_texts(child))
	return out


func test_the_excitement_is_cut_not_rounded_up() -> void:
	var design: TrackDesign = _defs().designs.values()[0]
	var kept: int = design.excitement
	design.excitement = 399
	assert_eq(UiDesignWords.excitement_short(design), "Excitement 3.9", "3.99 does not say 4.0")
	design.excitement = 400
	assert_eq(UiDesignWords.excitement_short(design), "Excitement 4.0")
	design.excitement = 677
	assert_eq(UiDesignWords.excitement_short(design), "Excitement 6.7")
	design.excitement = 5
	assert_eq(UiDesignWords.excitement_short(design), "Excitement 0.0")
	design.excitement = -1
	assert_eq(UiDesignWords.excitement_short(design), "", "not tested: nothing")
	design.excitement = kept
	assert_eq(UiDesignWords.excitement_short(null), "")


func test_every_built_in_design_has_its_excitement_to_show() -> void:
	var count: int = 0
	for design: TrackDesign in _defs().designs.values():
		assert_false(UiDesignWords.excitement_short(design).is_empty(), "%s has a stored excitement" % design.id)
		count += 1
	assert_true(count >= 78, "the built-in designs: %d" % count)


func test_a_card_shows_the_excitement_and_the_mark_only_when_it_counts() -> void:
	var screen: UiParkScreen = _screen("s03_pinecone_hollow")
	var rows: Array[Dictionary] = UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, _defs()))
	var counting: Dictionary = {}
	var plain: Dictionary = {}
	for row: Dictionary in rows:
		if bool(row["goal"]) and counting.is_empty():
			counting = row
		if not bool(row["goal"]) and plain.is_empty():
			plain = row
	assert_false(counting.is_empty(), "Pinecone Hollow has ready made coasters that count")
	assert_false(plain.is_empty(), "and some that do not")
	var card: Control = UiReadyCards.card(counting, Callable(), false)
	nodes.append(card)
	assert_not_null(card.find_child("GoalTag", true, false), "the mark is on the card that counts")
	assert_true(" ".join(_texts(card)).contains("Counts for your goal"))
	assert_true(" ".join(_texts(card)).contains(UiDesignWords.excitement_short(counting["design"])))
	var other: Control = UiReadyCards.card(plain, Callable(), false)
	nodes.append(other)
	assert_null(other.find_child("GoalTag", true, false), "no mark on the others")
	assert_true(" ".join(_texts(other)).contains("Excitement"), "but the number is there")


func test_the_ones_that_count_come_first_and_the_cheapest_first() -> void:
	var screen: UiParkScreen = _screen("s03_pinecone_hollow")
	var rows: Array[Dictionary] = UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, _defs())))
	var seen_plain: bool = false
	var last_cost: int = -1
	var counting: int = 0
	for row: Dictionary in rows:
		var cost: int = (row["design"] as TrackDesign).flat_cost
		if bool(row["goal"]):
			counting += 1
			assert_false(seen_plain, "a counting one after one that does not")
			assert_true(cost >= last_cost, "cheapest first: $%d after $%d" % [cost / 100, last_cost / 100])
			last_cost = cost
			assert_true((row["design"] as TrackDesign).excitement >= 400, "excitement 4.00 or more")
		else:
			seen_plain = true
	assert_true(counting >= 1, "some count")
	# The strip leads with them.
	var picks: Array[Dictionary] = UiReadyCards.strip_picks(rows)
	assert_true(bool(picks[0]["goal"]), "the strip starts with one that counts")


func test_a_type_the_park_has_for_the_goal_is_left_out() -> void:
	var some: TrackDesign = null
	for design: TrackDesign in _defs().designs.values():
		some = design
		break
	var fit: Dictionary = {"length": 0, "types": PackedStringArray([some.ride])}
	assert_false(UiText.design_fits_goal(fit, some), "a type that counts already")
	assert_true(UiText.design_fits_goal({"length": 0, "types": PackedStringArray()}, some), "another type")
	assert_true(UiText.design_fits_goal({}, some), "no goal: nothing to fit")
	var long_one: int = int(some.stats.get("length", 0)) / 100
	assert_true(UiText.design_fits_goal({"length": maxi(1, long_one)}, some), "just long enough")
	assert_false(UiText.design_fits_goal({"length": long_one + 1}, some), "a meter too short")


func test_a_park_with_no_coaster_goal_marks_nothing() -> void:
	var screen: UiParkScreen = _screen("sandbox_meadow")
	for row: Dictionary in UiDesignWords.rows(screen.park, _defs()):
		assert_false(bool(row["goal"]), "no goal in the sandbox")
