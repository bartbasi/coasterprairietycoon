# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ride panel has a place for why guests ride a ride or skip it. It shows
## nothing until a source of reasons is set, then shows each reason with a
## picture and words.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	UiRideReasons.source = Callable()
	park = Fx.park(64)


func after_each() -> void:
	UiRideReasons.source = Callable()
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()


func _panel() -> UiRidePanel:
	var ids: Array = park.rides.ids
	var ride: Ride = park.rides.ride(int(ids[0]))
	var panel: UiRidePanel = UiRidePanel.new(ride.id, park, null)
	nodes.append(panel)
	panel.refresh()
	return panel


func _first_ride() -> void:
	var ride: Ride = Fx.layout(park, 30, 30, 0, ["straight", "straight"], false)
	assert_not_null(ride)


func test_a_source_with_nothing_to_say_shows_nothing() -> void:
	_first_ride()
	UiRideReasons.source = func(_p: Park, _r: Ride) -> Array:
		return []
	var panel: UiRidePanel = _panel()
	assert_false(panel._reasons_box.visible)
	assert_eq(panel._reasons_box.get_child_count(), 0)
	assert_true(UiRideReasons.lines(park, park.rides.ride(int(park.rides.ids[0]))).is_empty())


func test_with_no_source_the_guests_answer_is_used() -> void:
	_first_ride()
	UiRideReasons._kept.clear()
	var panel: UiRidePanel = _panel()
	# The ride is still closed, so the plain answer is that nobody rides it.
	assert_true(panel._reasons_box.visible)
	var words: String = ""
	for node: Node in panel._reasons_box.find_children("*", "Label", true, false):
		words += (node as Label).text + "|"
	assert_true(words.contains("closed"), words)


func test_reasons_from_a_source_show_with_a_heading_and_a_picture() -> void:
	_first_ride()
	UiRideReasons.source = func(_p: Park, _r: Ride) -> Array:
		return [{"text": "Guests like the big drop.", "good": true}, {"text": "The queue is long.", "good": false}, {"text": "", "good": true}]
	var panel: UiRidePanel = _panel()
	assert_true(panel._reasons_box.visible)
	# A heading and two rows: the empty line is dropped.
	assert_eq(panel._reasons_box.get_child_count(), 3)
	var words: String = ""
	for node: Node in panel._reasons_box.find_children("*", "Label", true, false):
		words += (node as Label).text + "|"
	assert_true(words.contains("Guests like the big drop."), words)
	assert_true(words.contains("The queue is long."), words)
	UiRideReasons.source = Callable()
	panel.refresh()
	assert_true(panel._reasons_box.visible, "the guests' own answer takes over")
	assert_false(panel._reasons_box.find_children("*", "Label", true, false).any(func(n: Node) -> bool: return (n as Label).text.contains("big drop")))


func _ride() -> Ride:
	_first_ride()
	return park.rides.ride(int(park.rides.ids[0]))


func test_the_guests_answer_becomes_at_most_three_plain_lines() -> void:
	var ride: Ride = _ride()
	var why: Dictionary = {"total": 100, "open": true, "tested": true, "too_dear": 40, "too_intense": 20, "too_sickening": 10,
		"no_way": 5, "unknown": 0, "afraid": 0, "rain": 0, "fits": 25}
	var lines: Array[Dictionary] = UiRideReasons.words(park, ride, why)
	assert_eq(lines.size(), 3)
	assert_true(str(lines[0]["text"]).begins_with("Too expensive for 4 in 10."), str(lines[0]["text"]))
	assert_true(str(lines[1]["text"]).begins_with("Too intense for 2 in 10."))
	assert_true(bool(lines[2]["good"]), "the good news comes last")
	assert_eq(str(lines[2]["text"]), "3 in 10 would happily ride it.")


func test_too_dear_names_the_fair_price_only_when_the_ride_costs_more() -> void:
	var ride: Ride = _ride()
	# A ride with ratings has a fair price.
	ride.excitement = 600
	ride.intensity = 300
	ride.nausea = 200
	var fair: int = park.rides.fair_price(park, ride)
	var why: Dictionary = {"total": 10, "open": true, "tested": true, "too_dear": 4, "fits": 0}
	park.finance.enabled = true
	ride.price = fair + 500
	var dear: Array[Dictionary] = UiRideReasons.words(park, ride, why)
	# The price it names is the fair price rounded down to a step of the price buttons.
	var cure: int = UiRideReasons.cure_price(park, ride)
	assert_true(cure > 0 and cure <= fair, "a cure price")
	assert_true(str(dear[0]["text"]).ends_with("Try %s." % UiKit.price(cure)), str(dear[0]["text"]))
	ride.price = maxi(0, fair - 100)
	var cheap: Array[Dictionary] = UiRideReasons.words(park, ride, why)
	assert_false(str(cheap[0]["text"]).contains("Try"), "no cure when it is not dear")


func test_a_closed_ride_or_an_empty_park_say_the_simple_thing() -> void:
	var ride: Ride = _ride()
	var closed: Array[Dictionary] = UiRideReasons.words(park, ride, {"total": 50, "open": false})
	assert_eq(closed.size(), 1)
	assert_true(str(closed[0]["text"]).contains("closed"))
	assert_true(UiRideReasons.words(park, ride, {"total": 0, "open": true, "tested": true}).is_empty())


func test_the_costly_question_is_asked_once_in_two_seconds() -> void:
	var ride: Ride = _ride()
	# A closed ride has a plain answer and is not counted: this one is open and tested.
	ride.state = Ride.State.OPEN
	ride.intensity = 300
	UiRideReasons._kept.clear()
	var first: Array[Dictionary] = UiRideReasons.lines(park, ride)
	var key: String = "%d:%d" % [park.get_instance_id(), ride.id]
	assert_true(UiRideReasons._kept.has(key))
	var at: int = int(UiRideReasons._kept[key]["at"])
	UiRideReasons.lines(park, ride)
	assert_eq(int(UiRideReasons._kept[key]["at"]), at, "kept, not asked again")
	assert_eq(first.size(), UiRideReasons.lines(park, ride).size())
	UiRideReasons._kept.clear()


func test_the_count_comes_in_slices_and_shows_asking_until_the_first_is_done() -> void:
	if not park.guests.has_method("why_not_add"):
		return
	var ride: Ride = _ride()
	ride.state = Ride.State.OPEN
	ride.intensity = 300
	for i: int in 130:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.inside = true
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
	UiRideReasons._kept.clear()
	var first: Array[Dictionary] = UiRideReasons.lines(park, ride)
	assert_eq(first.size(), 1)
	assert_eq(str(first[0]["text"]), "Asking the guests")
	assert_true(bool(first[0].get("quiet", false)))
	assert_true(UiRideReasons.counting(park, ride))
	# 130 guests are 4 slices of 40: the first call did one of them.
	UiRideReasons.lines(park, ride)
	UiRideReasons.lines(park, ride)
	assert_true(UiRideReasons.counting(park, ride), "still counting after three slices")
	var done: Array[Dictionary] = UiRideReasons.lines(park, ride)
	assert_false(UiRideReasons.counting(park, ride), "the fourth slice finishes it")
	for line: Dictionary in done:
		assert_ne(str(line["text"]), "Asking the guests")
	UiRideReasons._kept.clear()
