# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The park engineer for a coaster that passed its test but that few guests
## would ride (TrackEngineer.can_calm): the test card, the ride page, the plan
## and no plan, never twice for the same track, and the next step line.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var nodes: Array[Node] = []
var park: Park
var ride: Ride


class Silent:
	extends TrackEngineer
	var failure: String = ""

	func _init(park_in: Park, id_in: int, why_in: String) -> void:
		super(park_in, id_in)
		failure = why_in

	func step(_budget: int = TrackEngineer.STEP) -> void:
		plan = {}
		why = failure
		finished = true


func before_each() -> void:
	UiEngineerDesk.reset()
	UiTestCard.forget_engineered()
	UiScale.touch_override = 1
	UiScale.k = 2.0
	park = Fx.park(96)
	park.finance.add(park, "L01", 100000000)
	# A flat medium curve at the foot of an 11 m drop: the train passes, and the
	# curve throws riders so hard that the ride suits nobody.
	var ids: Array = ["straight"] + Fx.hill(3) + ["straight", "straight", "curve_medium_r", "straight", "straight", "straight"]
	ride = Fx.layout(park, 30, 40, 0, ids, true, true, "looping_coaster")
	if ride != null:
		Fx.run_test(park, ride.id)


func after_each() -> void:
	UiEngineerDesk.reset()
	UiTestCard.forget_engineered()
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiScale.touch_override = -1
	UiScale.k = 1.0


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _button(root: Node, label: String) -> UiButton:
	for b: UiButton in Probe.buttons(root):
		if b.label == label:
			return b
	return null


func _labels(node: Node) -> Array[Label]:
	var out: Array[Label] = []
	if node is Label and (node as Label).visible:
		out.append(node as Label)
	for child: Node in node.get_children():
		out.append_array(_labels(child))
	return out


func _primaries(root: Node) -> int:
	var count: int = 0
	for b: UiButton in Probe.buttons(root):
		if b.look == UiButton.Look.PRIMARY and not b.label.is_empty() and b.visible:
			count += 1
	return count


func test_the_fixture_passes_and_few_guests_would_ride_it() -> void:
	assert_not_null(ride, "built and closed")
	assert_eq(ride.track.test_state, TrackRide.TestState.PASSED, ride.test_fail)
	assert_true(park.rides.suits_percent(ride) < UiTestCard.NOBODY_PERCENT, "suits %d" % park.rides.suits_percent(ride))
	assert_true(NextStep.can_calm(park, ride.id), "the engineer may calm it")
	assert_false(TrackEngineer.can_help(park, ride.id), "and nothing failed")


func test_the_card_of_a_passed_ride_offers_the_same_two_choices_in_calm_words() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_not_null(card.offer, "an offer on the card")
	UiEngineerDesk.work(park, ride.id, true)
	card.offer.refresh()
	assert_true(card.offer.intro.visible)
	assert_eq(card.offer.intro.text, "It runs safely, but it is too wild for most guests.")
	assert_true(card.offer.engineer_button.label.begins_with("Have the engineer fix it, $"), card.offer.engineer_button.label)
	assert_eq(card.offer.myself_button.label, "Fix it myself")
	assert_eq(card.offer.engineer_note.text, "Calms it so more guests ride it.")
	assert_eq(card.offer.myself_note.text, "Opens the builder at the roughest piece.")
	for label: Label in _labels(card):
		assert_false(label.text.to_lower().contains("failed"), "nothing says failed: " + label.text)
	assert_eq(_primaries(card), 1, "one orange button")
	assert_eq(card.offer.engineer_button.look, UiButton.Look.PRIMARY, "the engineer's")
	assert_eq(_button(card, "Keep building").look, UiButton.Look.NORMAL)
	assert_eq(card.offer.get_index(), 1, "straight under the title")


func test_open_ride_stays_reachable_and_quiet() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	var open: UiButton = card.find_child("open_button", true, false) as UiButton
	var connect: UiButton = card.find_child("ConnectButton", true, false) as UiButton
	var way_on: UiButton = open if open != null else connect
	assert_not_null(way_on, "a way to open or connect it")
	if way_on != null:
		assert_ne(way_on.look, UiButton.Look.PRIMARY, "the player may keep it wild")
	if open != null:
		var asked: Array[int] = []
		card.open_requested.connect(func(id: int) -> void: asked.append(id))
		open.pressed.emit()
		assert_eq(asked, [ride.id])


func test_a_ride_the_engineer_just_fixed_gets_no_second_offer() -> void:
	UiTestCard.note_engineered(park, ride.id, PackedStringArray(["Leaned the curve."]))
	var fixed: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_true(fixed.fixed_by_engineer)
	assert_null(fixed.offer, "no offer on a card for a ride he has just fixed")
	# And not on the ride page, nor on a later card, for the same track.
	UiEngineerDesk.note_calmed(park, ride.id)
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.NONE)
	var later: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_null(later.offer, "not for the same track")
	# A changed track is another matter.
	ride.track.version += 1
	assert_true(UiEngineerDesk.can_look(park, ride.id) or not NextStep.can_calm(park, ride.id), "a new track can be looked at again if it still needs it")


func test_the_ride_page_has_a_quiet_offer_below_the_rest_that_goes_when_the_ride_opens() -> void:
	var panel: UiRidePanel = _keep(UiRidePanel.new(ride.id, park, null)) as UiRidePanel
	panel.refresh()
	var offer: UiEngineerOffer = panel.engineer_offer
	assert_not_null(offer)
	UiEngineerDesk.work(park, ride.id, true)
	panel.refresh()
	assert_true(offer.visible, "offered on the ride page")
	assert_true(offer.calm)
	assert_eq(offer.engineer_button.look, UiButton.Look.NORMAL, "quieter than for a failed test")
	assert_eq(offer.get_index(), offer.get_parent().get_child_count() - 1, "below what is there")
	ride.state = Ride.State.OPEN
	panel.refresh()
	assert_false(offer.visible, "gone when the ride opens")


func test_the_plan_says_how_many_guests_it_suits_now_and_after_with_the_price() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	UiEngineerDesk.work(park, ride.id, true)
	card.offer.refresh()
	var plan: Dictionary = UiEngineerDesk.plan(park, ride.id)
	assert_false(plan.is_empty(), UiEngineerDesk.why(park, ride.id))
	if plan.is_empty():
		return
	var now: int = park.rides.suits_percent(ride)
	var after: int = int(plan["after"]["suits"])
	assert_true(card.offer.after_row.visible)
	assert_eq(card.offer.after_label.text, "Suits %d%% of guests now, about %d%% after." % [now, after])
	assert_false(card.offer.after_icon.visible)
	assert_true(after >= now + 10 and after >= 10, "the engineer only offers a plan that helps")
	assert_true(card.offer.engineer_button.label.ends_with(UiKit.money(int(plan["cost"]))), card.offer.engineer_button.label)
	# Paying runs the command, as for a failed test.
	var cash: int = park.finance.cash
	var done: CommandResult = park.execute(plan["command"])
	assert_true(done.ok, done.error)
	assert_eq(cash - park.finance.cash, int(plan["cost"]))


func test_with_no_plan_the_card_says_why_and_the_one_way_on_is_back_to_building() -> void:
	UiEngineerDesk.factory = func(park_in: Park, id: int) -> TrackEngineer:
		return Silent.new(park_in, id, "No change would suit 10 points more guests.")
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	UiEngineerDesk.work(park, ride.id, true)
	card.offer.refresh()
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.NO_PLAN)
	assert_true(card.offer.intro.text.contains("No change would suit 10 points more guests."), card.offer.intro.text)
	assert_false(card.offer._left.visible, "no engineer button to press")
	assert_eq(card.offer.myself_button.look, UiButton.Look.PRIMARY, "the one way on")
	assert_eq(_primaries(card), 1)
	assert_false(card.offer.after_row.visible)
	var asked: Array = []
	card.myself_requested.connect(func(id: int, segment: int) -> void: asked.append([id, segment]))
	card.offer.myself_button.pressed.emit()
	assert_eq(asked.size(), 1)
	assert_eq(asked[0][1], UiTestCard.roughest_piece(park, ride), "at the roughest piece, when the card knows it")


func test_the_next_step_line_names_the_engineer_for_a_ride_few_would_ride() -> void:
	var step: Dictionary = NextStep.ride_step(park, ride)
	assert_eq(str(step.get("button", "")), "Park engineer", str(step))
	assert_eq(str(step.get("action", "")), "panel")
	assert_true(str(step.get("text", "")).contains("almost no guest would ride it"), str(step))
	# An open ride gets no such line: the engineer is for closed rides.
	ride.state = Ride.State.OPEN
	assert_ne(str(NextStep.ride_step(park, ride).get("button", "")), "Park engineer")
