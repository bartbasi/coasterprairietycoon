# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The first time a park with a gate fee opens it says so in one news line, with a
## tap that opens the entrance fee. A park with ride tickets only says nothing.

var defs: DefLibrary
var nodes: Array[Node] = []


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	defs = DefLoader.new().load_all()


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiParkScreen.saving_enabled = true
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


func _screen(id: String) -> UiParkScreen:
	var screen: UiParkScreen = UiParkScreen.new()
	nodes.append(screen)
	assert_eq(screen.start_new(defs, defs.scenario(id), null), "")
	return screen


func test_a_gate_park_tells_it_once_with_a_tap_to_the_fee() -> void:
	var screen: UiParkScreen = _screen("s04_harbor_lights_pier")
	assert_eq(screen.park.finance.admission, "entrance")
	assert_true(screen._news.has(UiEntranceFee.news_words(screen.park)), "the news line is there")
	var at: int = screen._news.find(UiEntranceFee.news_words(screen.park))
	assert_true(at >= 0 and (screen._news_taps[at] as Callable).is_valid(), "with a tap")
	# Told once: the same screen does not tell it again, and the park remembers it
	# where its hint list has the id (Park.HINTS).
	screen._tell_gate_fee()
	var count: int = 0
	for line: String in screen._news:
		if line == UiEntranceFee.news_words(screen.park):
			count += 1
	assert_eq(count, 1, "once")
	if Park.HINTS.has(UiEntranceFee.HINT_ID):
		screen.park.tick()
		assert_true(screen.park.hints_told.has(UiEntranceFee.HINT_ID), "saved with the park")
		var again: UiParkScreen = UiParkScreen.new()
		nodes.append(again)
		again._begin(screen.park, null, 0)
		assert_false(again._news.has(UiEntranceFee.news_words(screen.park)), "a park that told it does not tell it again")


func test_a_park_with_ride_tickets_says_nothing() -> void:
	var screen: UiParkScreen = _screen("s02_brookside_commons")
	assert_eq(screen.park.finance.admission, "rides")
	assert_false(screen._news.has(UiEntranceFee.news_words(screen.park)))
	assert_false(UiEntranceFee.news_due(screen.park))
