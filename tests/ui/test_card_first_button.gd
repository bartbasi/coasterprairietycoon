# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What the big orange button of a passed test card is. A ride the paths do
## not reach gets Connect first. A ride nobody would ride gets the way to make
## it better (Keep building) and opening stays a quiet button. A good ride
## keeps "Open and ride".

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var nodes: Array[Node] = []


func after_each() -> void:
	UiScale.text_scale = 1.0
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()


func _ride(excitement: int, intensity: int, nausea: int, gates: bool) -> Ride:
	var ride: Ride = Ride.new()
	ride.id = 1
	ride.track = TrackRide.new()
	ride.track.measurements = RideMeasurements.new()
	ride.track.test_state = TrackRide.TestState.PASSED
	ride.excitement = excitement
	ride.intensity = intensity
	ride.nausea = nausea
	if gates:
		ride.entrance = Vector2i(2, 2)
		ride.exit = Vector2i(3, 3)
	return ride


func _button(card: Node, label: String) -> UiButton:
	for button: UiButton in Probe.buttons(card):
		if button.label == label:
			return button
	return null


func test_a_ride_nobody_would_ride_leads_with_keep_building() -> void:
	var park: Park = Fx.park(32)
	var card: UiTestCard = UiTestCard.new(park, _ride(600, 990, 300, true), false)
	nodes.append(card)
	assert_true(UiTestCard.nobody_rides(park, _ride(600, 990, 300, true)))
	assert_null(_button(card, "Open and ride"), "the big button is not Open and ride")
	assert_null(_button(card, "Just open"))
	var keep: UiButton = _button(card, "Keep building")
	assert_not_null(keep)
	assert_eq(keep.look, UiButton.Look.PRIMARY, "Keep building is the main button")
	var open: UiButton = _button(card, "Open anyway")
	assert_not_null(open, "opening stays possible")
	assert_ne(open.look, UiButton.Look.PRIMARY, "as a quiet button")
	var asked: Array[int] = []
	card.open_requested.connect(func(id: int) -> void: asked.append(id))
	open.pressed.emit()
	assert_eq(asked, [1])


## The one orange button of a card with no guest for the ride is Keep building,
## also when the paths do not reach it yet and also after the engineer's work.
func test_a_ride_nobody_would_ride_that_needs_connecting_leads_with_keep_building() -> void:
	var park: Park = Fx.park(32)
	for by_engineer: bool in [false, true]:
		var ride: Ride = _ride(224, 1000, 1000, false)
		if by_engineer:
			UiTestCard.note_engineered(park, ride.id, PackedStringArray(["Added brakes before the station."]))
		var card: UiTestCard = UiTestCard.new(park, ride, false)
		nodes.append(card)
		assert_true(UiTestCard.needs_connecting(park, ride))
		assert_eq(card.fixed_by_engineer, by_engineer)
		var keep: UiButton = _button(card, "Keep building")
		assert_eq(keep.look, UiButton.Look.PRIMARY, "Keep building is the main button")
		var connect: UiButton = card.find_child("ConnectButton", true, false) as UiButton
		assert_not_null(connect, "connecting stays possible")
		assert_ne(connect.look, UiButton.Look.PRIMARY, "as a quiet button")
		var primaries: int = 0
		for button: UiButton in Probe.buttons(card):
			if button.look == UiButton.Look.PRIMARY and not button.label.is_empty():
				primaries += 1
		assert_eq(primaries, 1, "one orange button")
		var asked: Array[int] = []
		card.connect_requested.connect(func(id: int) -> void: asked.append(id))
		connect.pressed.emit()
		assert_eq(asked, [1])
	UiTestCard.forget_engineered()


func test_a_good_ride_keeps_open_and_ride() -> void:
	var park: Park = Fx.park(32)
	var card: UiTestCard = UiTestCard.new(park, _ride(700, 500, 300, true), false)
	nodes.append(card)
	assert_false(UiTestCard.nobody_rides(park, _ride(700, 500, 300, true)))
	assert_not_null(_button(card, "Open and ride"))
	assert_null(_button(card, "Open anyway"))
	assert_eq(_button(card, "Keep building").look, UiButton.Look.NORMAL)


func test_a_ride_the_paths_do_not_reach_gets_connect_before_open() -> void:
	var park: Park = Fx.park(64)
	var id: int = Fx.start(park, 10, 30, 0, 1, 6, "looping_coaster")
	var ride: Ride = park.rides.ride(id)
	ride.track.test_state = TrackRide.TestState.PASSED
	ride.excitement = 700
	ride.intensity = 500
	ride.nausea = 300
	var card: UiTestCard = UiTestCard.new(park, ride, false)
	nodes.append(card)
	var connect: UiButton = card.find_child("ConnectButton", true, false) as UiButton
	assert_not_null(connect, "Connect first")
	assert_eq(connect.label, ToolText.connect_label(park, ride))
	assert_eq(connect.look, UiButton.Look.PRIMARY)
	assert_null(_button(card, "Open and ride"), "no Open before it is connected")
	assert_null(_button(card, "Just open"))
	var asked: Array[int] = []
	card.connect_requested.connect(func(ride_id: int) -> void: asked.append(ride_id))
	connect.pressed.emit()
	assert_eq(asked, [id])


func _row_of(card: Node, button: UiButton) -> bool:
	return button.get_parent() is HFlowContainer


func test_at_large_text_the_main_button_is_up_under_the_title() -> void:
	var park: Park = Fx.park(32)
	for scale: float in [1.0, 2.0]:
		UiScale.text_scale = scale
		var good: UiTestCard = UiTestCard.new(park, _ride(700, 500, 300, true), false)
		nodes.append(good)
		var ride_it: UiButton = _button(good, "Open and ride")
		assert_not_null(ride_it)
		assert_eq(ride_it.get_parent(), good.body, "main button is a child of the card body, not of the bottom row")
		assert_true(ride_it.get_index() <= 2, "and one of the first things in it")
		assert_false(_row_of(good, ride_it), "at any text size")
		var nobody: UiTestCard = UiTestCard.new(park, _ride(600, 990, 300, true), false)
		nodes.append(nobody)
		var keep: UiButton = _button(nobody, "Keep building")
		assert_eq(keep.get_parent(), nobody.body)
		assert_true(keep.get_index() <= 2)
	UiScale.text_scale = 1.0
