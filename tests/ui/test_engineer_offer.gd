# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The park engineer's two choices after a failed test (UiEngineerOffer, on the
## test card and in the ride panel), the pass card that says who fixed it, and
## the park screen's handling. The real search is still a stand in (TrackEngineer
## says "no plan"), so a fake with the same shape (plan, why, finished, step)
## stands in through UiEngineerDesk.factory.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const FIRST: Array = ["straight", "straight", "bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0",
	"slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0",
	"straight", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "curve_small_r", "curve_large_l", "curve_medium_r",
	"curve_large_r", "straight", "curve_small_l"]

var park: Park
var ride: Ride
var nodes: Array[Node] = []
## What the fake engineer ends with.
var found: bool = true
## What the fake plan says the ride will rate after the change ({} says nothing).
var fake_after: Dictionary = {}
## How many changes the fake plan has: 4, or more to cut the list.
var fake_changes: int = 5
var fake_steps: int = 50000000


class Fake:
	extends TrackEngineer
	var left: int = 3
	var wanted: Dictionary = {}
	var failure: String = ""

	func _init(park_in: Park, id_in: int, plan_in: Dictionary, steps_in: int, why_in: String) -> void:
		super(park_in, id_in)
		wanted = plan_in
		left = steps_in
		failure = why_in

	func step(budget: int = TrackEngineer.STEP) -> void:
		if finished:
			return
		left -= budget
		if left > 0:
			return
		plan = wanted
		why = failure if wanted.is_empty() else ""
		finished = true


func before_each() -> void:
	UiEngineerDesk.reset()
	UiTestCard.engineered.clear()
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	UiScale.touch_override = 1
	UiScale.k = 2.0
	park = Fx.park(64)
	ride = Fx.layout(park, 30, 30, 0, FIRST.duplicate(), false)
	assert_not_null(ride, "the first coaster builds")
	if ride != null:
		Fx.run_test(park, ride.id)
	UiEngineerDesk.factory = _make_fake


func after_each() -> void:
	UiEngineerDesk.reset()
	UiTestCard.engineered.clear()
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiScale.touch_override = -1
	UiScale.k = 1.0


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _make_fake(park_in: Park, id: int) -> TrackEngineer:
	var plan: Dictionary = {}
	if found:
		var fix: Dictionary = TrackArea.repair(park_in, id)
		plan = {"command": fix["command"], "cost": 42000, "fee": 10000, "changes": [
			{"segment": 3, "what": "lift", "words": "Carry the lift over the top.", "done": "Carried the lift over the top."},
			{"segment": 9, "what": "brake", "words": "Add brakes before the station.", "done": "Added brakes before the station."},
			{"segment": 12, "what": "bank", "words": "Lean the curve."},
			{"segment": 14, "what": "x", "words": "A fourth change.", "done": "A fourth change."}]}
		if fake_changes > 4:
			for i: int in fake_changes - 4:
				(plan["changes"] as Array).append({"segment": 15 + i, "what": "x", "words": "Another change %d." % i, "done": "Did another change %d." % i})
		if not fake_after.is_empty():
			plan["after"] = fake_after
	return Fake.new(park_in, id, plan, fake_steps, "There is no room to change the track.")


## Gives the fake one more step: the desk allows one a frame.
func _frame() -> void:
	var job: UiEngineerDesk.Job = UiEngineerDesk._jobs.get(ride.id) as UiEngineerDesk.Job
	if job != null:
		job.frame = -1
	UiEngineerDesk.work(park, ride.id)


func _offer(stacked: bool = false) -> UiEngineerOffer:
	return _keep(UiEngineerOffer.new(park, ride.id, 330.0 if stacked else 620.0, stacked)) as UiEngineerOffer


func test_the_engineer_looks_a_slice_a_frame_then_shows_the_price() -> void:
	var offer: UiEngineerOffer = _offer()
	assert_true(offer.visible, "a failed coaster gets the offer")
	assert_eq(offer.engineer_button.label, "Park engineer")
	assert_true(offer.engineer_button.disabled, "nothing to press while it looks")
	assert_eq(offer.engineer_note.text, UiEngineerWords.LOOKING)
	_frame()
	offer.refresh()
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.LOOKING, "one frame's slice is not enough")
	assert_true(offer.engineer_button.disabled)
	UiEngineerDesk.work(park, ride.id, true)
	offer.refresh()
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.READY)
	assert_eq(offer.engineer_button.label, "Have the engineer fix it, $420")
	assert_false(offer.engineer_button.disabled)
	assert_eq(offer.changes_box.get_child_count(), 5, "a lead line, three lines of what will change and the rest counted")
	assert_eq((offer.changes_box.get_child(4) as Label).text, "And 2 more.", "five changes: three and 'And 2 more.'")
	var lead: Label = offer.changes_box.get_child(0) as Label
	assert_eq(lead.text, "The engineer will:")
	assert_eq((offer.changes_box.get_child(1) as Label).text, "Carry the lift over the top.", "before paying the lines say what will be done")
	var asked: Array[int] = []
	offer.engineer_requested.connect(func(id: int) -> void: asked.append(id))
	offer.engineer_button.pressed.emit()
	assert_eq(asked, [ride.id])


func test_no_money_in_the_park_no_price() -> void:
	park.finance.enabled = false
	var offer: UiEngineerOffer = _offer()
	UiEngineerDesk.work(park, ride.id, true)
	offer.refresh()
	assert_eq(offer.engineer_button.label, "Have the engineer fix it")


func test_too_little_cash_greys_the_button_and_says_why_under_it() -> void:
	var offer: UiEngineerOffer = _offer()
	UiEngineerDesk.work(park, ride.id, true)
	park.finance.cash = 12000
	offer.refresh()
	assert_true(offer.engineer_button.disabled)
	assert_eq(offer.engineer_note.text, "It costs $420. You need $300 more.")
	assert_true(offer.engineer_button.label.ends_with("$420"), "the price stays on the grey button")
	assert_eq(offer.engineer_button.reason, offer.engineer_note.text, "the same words on the button and under it")
	assert_false(offer.myself_button.disabled, "Fix it myself is always there")


func test_no_plan_says_why_and_leaves_fix_it_myself() -> void:
	found = false
	var offer: UiEngineerOffer = _offer()
	UiEngineerDesk.work(park, ride.id, true)
	offer.refresh()
	assert_true(offer.engineer_button.disabled)
	assert_eq(offer.engineer_note.text, "There is no room to change the track.")
	assert_eq(offer.changes_box.get_child_count(), 0)
	assert_false(offer.myself_button.disabled)
	var heard: Array = []
	offer.myself_requested.connect(func(id: int, segment: int) -> void: heard.append([id, segment]))
	offer.myself_button.pressed.emit()
	assert_eq(heard.size(), 1)
	assert_eq(heard[0][0], ride.id)


func test_a_changed_track_makes_the_engineer_look_again() -> void:
	var offer: UiEngineerOffer = _offer()
	UiEngineerDesk.work(park, ride.id, true)
	offer.refresh()
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.READY)
	assert_false(UiEngineerDesk.plan(park, ride.id).is_empty())
	# The player touches the track: the test no longer counts, nothing is offered.
	ride.track.version += 1
	assert_true(UiEngineerDesk.plan(park, ride.id).is_empty(), "a stale plan is not handed out")
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.NONE)
	ride.track.version -= 1
	UiEngineerDesk.state(park, ride.id)
	UiEngineerDesk.work(park, ride.id, true)
	# A plan made for another version of the track is dropped and worked out again.
	var job: UiEngineerDesk.Job = UiEngineerDesk._jobs[ride.id] as UiEngineerDesk.Job
	job.key = "an older track"
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.LOOKING, "a new search began")
	assert_true(UiEngineerDesk.plan(park, ride.id).is_empty())


func test_a_ride_that_cannot_be_helped_shows_nothing() -> void:
	ride.state = Ride.State.OPEN
	var offer: UiEngineerOffer = _offer()
	assert_false(offer.visible)
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.NONE)


func test_both_buttons_are_the_same_size_and_big_enough() -> void:
	var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP)
	for stacked: bool in [false, true]:
		var offer: UiEngineerOffer = _offer(stacked)
		UiEngineerDesk.work(park, ride.id, true)
		offer.refresh()
		for button: UiButton in [offer.engineer_button, offer.myself_button]:
			assert_true(button.get_combined_minimum_size().y >= minimum, "%s is at least 48 dp tall" % button.label)
			assert_true(button.get_combined_minimum_size().x >= minimum)
		if not stacked:
			assert_eq(offer.engineer_button.custom_minimum_size.y, offer.myself_button.custom_minimum_size.y, "side by side they match")
		UiEngineerDesk.reset()
		UiEngineerDesk.factory = _make_fake


func _labels(root: Node) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for node: Node in root.find_children("*", "Control", true, false):
		if node is UiButton:
			out.append((node as UiButton).label)
	return out


func test_the_failed_card_has_the_two_choices_and_the_repair_as_a_small_third() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_not_null(card.offer, "the offer is on the card")
	var fix: UiButton = card.find_child("FixButton", true, false) as UiButton
	assert_not_null(fix, "the one tap repair stays")
	assert_eq(fix.look, UiButton.Look.NORMAL, "as a suggestion, not the main button")
	assert_null(card.find_child("Show piece", true, false))
	var texts: PackedStringArray = _labels(card)
	assert_false(texts.has("Show piece"), "Fix it myself does what Show piece did")
	assert_true(texts.has("Fix it myself"), str(texts))
	assert_true(texts.has("Park engineer"), str(texts))
	var heard: Array = []
	card.myself_requested.connect(func(id: int, segment: int) -> void: heard.append([id, segment]))
	card.offer.myself_button.pressed.emit()
	assert_eq(heard, [[ride.id, UiTestCard.piece_to_show(park, ride)]])


func test_the_engineer_button_on_the_card_asks_and_closes_the_card() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	UiEngineerDesk.work(park, ride.id, true)
	card.offer.refresh()
	var asked: Array[int] = []
	card.engineer_requested.connect(func(id: int) -> void: asked.append(id))
	var closed: Array[bool] = []
	card.closed.connect(func() -> void: closed.append(true))
	card.offer.engineer_button.pressed.emit()
	assert_eq(asked, [ride.id])
	assert_eq(closed.size(), 1)


func test_a_ride_the_engineer_cannot_help_keeps_the_old_card() -> void:
	ride.state = Ride.State.OPEN
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_null(card.offer)
	var fix: UiButton = card.find_child("FixButton", true, false) as UiButton
	if fix != null:
		assert_eq(fix.look, UiButton.Look.PRIMARY)


func test_the_pass_card_says_who_fixed_it_and_opens_the_ride_first() -> void:
	ride.track.test_state = TrackRide.TestState.PASSED
	ride.excitement = 500
	ride.intensity = 400
	ride.nausea = 200
	ride.why = PackedStringArray()
	ride.state = Ride.State.CLOSED
	UiTestCard.note_engineered(null, ride.id, PackedStringArray(["Carried the lift over the top.", "Added brakes before the station."]))
	# The card is judged by its gates alone when it has no park.
	ride.entrance = Vector2i(5, 5)
	ride.exit = Vector2i(6, 5)
	var card: UiTestCard = _keep(UiTestCard.new(null, ride, false)) as UiTestCard
	assert_true(card.fixed_by_engineer)
	assert_false(UiTestCard.engineered.has(ride.id), "read once")
	var changes: Node = card.find_child("EngineerChanges", true, false)
	assert_not_null(changes)
	var said: PackedStringArray = PackedStringArray()
	for label: Label in card.find_children("*", "Label", true, false):
		said.append(label.text)
	assert_true(" ".join(said).contains("Fixed by the park engineer"), str(said))
	assert_true(said.has("Carried the lift over the top."))
	# The same two choices as after a pass that needed no engineer.
	var ride_it: UiButton = card.find_child("RideItButton", true, false) as UiButton
	assert_not_null(ride_it, "Open and ride is the main button")
	assert_eq(ride_it.label, "Open and ride")
	assert_eq(ride_it.look, UiButton.Look.PRIMARY)
	var open: UiButton = card.find_child("open_button", true, false) as UiButton
	assert_not_null(open, "and Just open is the other")
	assert_eq(open.label, "Just open")
	assert_eq(open.look, UiButton.Look.NORMAL)
	var main: int = 0
	for button: Node in card.find_children("*", "Control", true, false):
		if button is UiButton and (button as UiButton).look == UiButton.Look.PRIMARY:
			main += 1
	assert_eq(main, 1, "one orange button only")
	assert_eq((card.find_child("KeepButton", true, false) as UiButton).look, UiButton.Look.NORMAL, "Keep building is a normal one")
	var opened: Array[int] = []
	card.open_requested.connect(func(id: int) -> void: opened.append(id))
	open.pressed.emit()
	assert_eq(opened, [ride.id])
	# A second card for the same ride does not say it again.
	var again: UiTestCard = _keep(UiTestCard.new(null, ride, false)) as UiTestCard
	assert_false(again.fixed_by_engineer)


func test_the_ride_panel_offers_the_engineer_and_asks_the_screen() -> void:
	var panel: UiRidePanel = _keep(UiRidePanel.new(ride.id, park, null)) as UiRidePanel
	panel.refresh()
	assert_not_null(panel.engineer_offer)
	assert_true(panel.engineer_offer.visible)
	assert_eq(panel._fix.look, UiButton.Look.NORMAL, "the repair is a suggestion beside the choices")
	var asked: Array = []
	panel.request.connect(func(what: String, id: int) -> void: asked.append([what, id]))
	UiEngineerDesk.work(park, ride.id, true)
	panel.refresh()
	panel.engineer_offer.engineer_button.pressed.emit()
	panel.engineer_offer.myself_button.pressed.emit()
	assert_eq(asked, [["engineer", ride.id], ["fix_myself", ride.id]])


func _screen() -> UiParkScreen:
	var screen: UiParkScreen = _keep(UiParkScreen.new()) as UiParkScreen
	assert_eq(screen.start_test(park.defs, null, park), "")
	screen.set_speed(0)
	return screen


func test_one_tap_on_the_engineer_fixes_tests_and_says_what_it_cost() -> void:
	var screen: UiParkScreen = _screen()
	UiEngineerDesk.work(park, ride.id, true)
	assert_false(ride.track.has_lift())
	var lines: PackedStringArray = UiEngineerDesk.lines(UiEngineerDesk.plan(park, ride.id), true)
	assert_eq(lines[0], "Carried the lift over the top.", "afterwards they say what was done")
	assert_eq(lines[2], "Lean the curve.", "no done: the words stand in")
	screen.engineer_fix(ride.id)
	assert_eq(UiTestCard.engineered[ride.id], lines, "the pass card gets the done lines")
	assert_true(ride.track.has_lift(), "the plan's command ran")
	assert_eq(ride.state, Ride.State.TESTING, "a new test started at once")
	assert_true(screen.runner.speed > 0, "and the game runs")
	assert_true(screen.tools.can_undo(), "one undo step")
	assert_true(UiTestCard.engineered.has(ride.id), "the pass card will say so")
	assert_true(screen._engineered_rides.has(ride.id))
	var said: String = UiEngineerWords.done(park, lines, 42000)
	assert_true(said.contains("Carried the lift over the top."), said)
	assert_true(said.contains("And 4 more."), said + " (the five changes, one named)")
	assert_true(said.contains("It cost $420."), said)
	assert_true(said.ends_with("Testing again."), said)
	var line: Dictionary = screen._testing_line()
	assert_true(str(line.get("text", "")).begins_with("Testing %s." % ride.name), str(line))
	assert_true(str(line.get("text", "")).contains("pieces"), str(line))
	assert_eq(str(line.get("button", "x")), "", "a line with no button")


func test_no_plan_no_command_and_a_word_on_screen() -> void:
	found = false
	var screen: UiParkScreen = _screen()
	UiEngineerDesk.work(park, ride.id, true)
	var cash: int = park.finance.cash
	screen.engineer_fix(ride.id)
	assert_eq(park.finance.cash, cash)
	assert_false(ride.track.has_lift())
	assert_true(UiEngineerDesk.why(park, ride.id).contains("no room"))


func test_the_screen_shows_the_result_card_when_the_builder_is_not_open() -> void:
	var screen: UiParkScreen = _screen()
	UiEngineerDesk.work(park, ride.id, true)
	screen.engineer_fix(ride.id)
	for i: int in 200 * 60:
		park.tick()
		if ride.state != Ride.State.TESTING:
			break
	screen._watch_engineered()
	var card: UiTestCard = null
	for layer: Control in screen.layers:
		if layer is UiTestCard:
			card = layer as UiTestCard
	assert_not_null(card, "a result card on the screen")
	assert_true(screen._engineered_rides.is_empty())


func test_fix_it_myself_from_the_ride_panel_opens_the_builder_at_the_piece() -> void:
	var screen: UiParkScreen = _screen()
	screen.fix_myself(ride.id)
	assert_not_null(screen.tools.track, "the builder is open")
	assert_eq(screen.tools.track.ride_id, ride.id)
	var piece: int = UiTestCard.piece_to_show(park, ride)
	if piece >= 0:
		assert_eq(screen.track_panel.track.selected_segment, piece, "the piece is marked")


func test_the_search_starts_when_the_test_fails_not_when_the_card_opens() -> void:
	var screen: UiParkScreen = _screen()
	var job: UiEngineerDesk.Job = UiEngineerDesk._jobs.get(ride.id) as UiEngineerDesk.Job
	assert_null(job, "nothing looks yet: no card, no panel")
	screen._take_events([{"kind": "ride.test_failed", "data": {"ride": ride.id}}] as Array[Dictionary])
	assert_true(screen._engineer_looking.has(ride.id))
	screen._work_engineer()
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.LOOKING, "a slice is not the whole search")
	# The fake needs a great many units: finish it as many frames would.
	UiEngineerDesk.work(park, ride.id, true)
	screen._work_engineer()
	assert_true(screen._engineer_looking.is_empty(), "done looking: dropped from the list")
	# The card that opens later shows the finished plan at once.
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_eq(card.offer.engineer_button.label, "Have the engineer fix it, $420")
	assert_false(card.offer.dots.visible)


func test_the_failed_card_gets_twelve_milliseconds_and_the_panel_six() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_eq(card.offer.slice_us, 12000)
	var panel: UiRidePanel = _keep(UiRidePanel.new(ride.id, park, null)) as UiRidePanel
	assert_eq(panel.engineer_offer.slice_us, 6000)
	var screen: UiParkScreen = _screen()
	assert_false(screen._failed_card_open())
	screen.layers.append(card)
	assert_true(screen._failed_card_open(), "a failed card with the offer is open")
	screen.layers.clear()


func test_the_dots_move_in_turn_and_stand_still_with_reduced_motion() -> void:
	var dots: UiLookingDots = _keep(UiLookingDots.new()) as UiLookingDots
	assert_true(dots.is_processing())
	dots._process(0.4)
	var first: int = dots.lit()
	dots._process(0.4)
	assert_ne(dots.lit(), first, "the next dot lights")
	UiSettings.reduce_motion = true
	var still: UiLookingDots = _keep(UiLookingDots.new()) as UiLookingDots
	assert_false(still.is_processing(), "no movement")
	assert_eq(still.lit(), -1, "all three lit")
	UiSettings.reduce_motion = false


func test_leaving_the_screen_lets_go_of_the_engineer_work() -> void:
	var screen: UiParkScreen = _screen()
	UiEngineerDesk.work(park, ride.id, true)
	UiTestCard.note_engineered(park, ride.id, PackedStringArray(["Carried the lift over the top."]))
	assert_true(UiEngineerDesk._jobs.has(ride.id))
	screen._exit_tree()
	assert_true(UiEngineerDesk._jobs.is_empty(), "no job keeps the park alive")
	assert_true(UiTestCard.engineered.is_empty(), "no note is left for the next park")


func test_a_note_for_another_track_or_park_is_never_shown() -> void:
	ride.track.test_state = TrackRide.TestState.PASSED
	ride.state = Ride.State.CLOSED
	ride.entrance = Vector2i(5, 5)
	ride.exit = Vector2i(6, 5)
	var lines: PackedStringArray = PackedStringArray(["Carried the lift over the top."])
	# The track changed after the note was written.
	UiTestCard.note_engineered(park, ride.id, lines)
	ride.track.version += 1
	var changed: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_false(changed.fixed_by_engineer, "the track changed since")
	assert_false(UiTestCard.engineered.has(ride.id), "the stale note is gone")
	# The same note, track as it was: shown.
	UiTestCard.note_engineered(park, ride.id, lines)
	var same: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_true(same.fixed_by_engineer)
	# Another park with a ride of the same number: not shown.
	UiTestCard.note_engineered(park, ride.id, lines)
	var other: Park = Park.new(park.defs, 7)
	var twin: Ride = ride
	var elsewhere: UiTestCard = _keep(UiTestCard.new(other, twin, false)) as UiTestCard
	assert_false(elsewhere.fixed_by_engineer, "a note of another park")
	# A ride taken down: the watcher drops its note.
	var screen: UiParkScreen = _screen()
	UiTestCard.note_engineered(park, 999, lines)
	screen._engineered_rides.append(999)
	screen._watch_engineered()
	assert_false(UiTestCard.engineered.has(999), "no ride, no note")


func test_four_changes_are_all_shown_and_more_are_counted() -> void:
	var four: Dictionary = {"changes": [
		{"words": "One.", "done": "Did one."}, {"words": "Two.", "done": "Did two."},
		{"words": "Three.", "done": "Did three."}, {"words": "Four.", "done": "Did four."}]}
	assert_eq(UiEngineerDesk.lines(four), PackedStringArray(["One.", "Two.", "Three.", "Four."]))
	var seven: Dictionary = {"changes": four["changes"] + [{"words": "Five."}, {"words": "Six."}, {"words": "Seven."}]}
	assert_eq(UiEngineerDesk.lines(seven), PackedStringArray(["One.", "Two.", "Three.", "And 4 more."]))
	assert_eq(UiEngineerDesk.lines(seven, true), PackedStringArray(["Did one.", "Did two.", "Did three.", "And 4 more."]))
	assert_eq(UiEngineerWords.more_in("And 4 more."), 4)
	assert_eq(UiEngineerWords.more_in("Add brakes."), 0)
	var toast: String = UiEngineerWords.done(null, UiEngineerDesk.lines(seven, true), 0)
	assert_true(toast.contains("Did one. And 6 more."), toast)


func test_a_plan_with_no_after_shows_no_line() -> void:
	var offer: UiEngineerOffer = _offer()
	UiEngineerDesk.work(park, ride.id, true)
	offer.refresh()
	assert_false(offer.after_row.visible)


func test_the_plan_says_how_the_ride_will_rate_before_the_player_pays() -> void:
	fake_after = {"excitement": 760, "intensity": 600, "nausea": 300, "suits": 32}
	var offer: UiEngineerOffer = _offer()
	UiEngineerDesk.work(park, ride.id, true)
	offer.refresh()
	assert_true(offer.after_row.visible)
	assert_eq(offer.after_label.text, "Then: Excitement 7.6. Suits about 32% of guests.")
	assert_false(offer.after_icon.visible, "no warning for a ride that suits guests")


func test_a_ride_that_suits_few_guests_says_so_with_the_warning_icon() -> void:
	var cases: Array = [
		[{"excitement": 500, "intensity": 800, "nausea": 300, "suits": 4}, "It will pass, but it is too wild for most guests. Suits about 4% of guests."],
		[{"excitement": 500, "intensity": 900, "nausea": 300, "suits": 2}, "It will pass, but it is only for daredevils. Suits about 2% of guests."],
		[{"excitement": 224, "intensity": 1000, "nausea": 300, "suits": 0}, "It will pass, but it is too intense for any guest. Suits about 0% of guests."]]
	for case: Array in cases:
		fake_after = case[0]
		UiEngineerDesk.reset()
		UiEngineerDesk.factory = _make_fake
		var offer: UiEngineerOffer = _offer()
		UiEngineerDesk.work(park, ride.id, true)
		offer.refresh()
		assert_true(offer.after_row.visible)
		assert_eq(offer.after_label.text, case[1])
		assert_true(offer.after_icon.visible, "the warning icon goes with the words")
		assert_false(offer.engineer_button.disabled, "the player may still choose it")


## Runs the desk until the plan is ready (the fake needs a few steps).
func _ready_plan() -> void:
	UiEngineerDesk.work(park, ride.id, true)


func test_when_the_engineer_does_the_same_as_the_one_tap_repair_there_is_one_paid_button() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	_ready_plan()
	var fix: Dictionary = TrackArea.repair(park, ride.id)
	assert_true(UiEngineerDesk.same_change(park, ride.id, fix), "the fake plan is the repair")
	card._process(0.016)
	var box: Control = card._fix_box
	assert_not_null(box, "the repair has its place on the card")
	assert_false(box.visible, "the second paid button is gone")
	card.offer.refresh()
	assert_true(card.offer.engineer_button.visible)
	assert_true(card.offer.engineer_button.label.begins_with("Have the engineer fix it"), card.offer.engineer_button.label)
	assert_true(_labels(card).has("Fix it myself"), "Fix it myself stays")


func test_when_they_differ_both_show_and_the_repair_says_what_it_does() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	_ready_plan()
	var job: UiEngineerDesk.Job = UiEngineerDesk._jobs.get(ride.id) as UiEngineerDesk.Job
	assert_not_null(job)
	var other: Dictionary = (job.engineer.plan["command"] as Dictionary).duplicate(true)
	other["steps"] = [{"type": "track_modify", "ride": ride.id, "segment": 1, "modifier": "brake", "brake_speed": 20}]
	other.erase("commands")
	job.engineer.plan["command"] = other
	var fix: Dictionary = TrackArea.repair(park, ride.id)
	assert_false(UiEngineerDesk.same_change(park, ride.id, fix))
	card._fix_signature = ""
	card._process(0.016)
	assert_true(card._fix_box.visible, "both choices show")
	var note: Label = card.find_child("FixNote", true, false) as Label
	assert_not_null(note)
	assert_eq(note.text, UiEngineerWords.repair_note(str(fix.get("label", ""))))
	assert_false(note.text.is_empty())
	assert_true(card.offer.engineer_button.visible)


func test_a_dearer_repair_is_not_offered_beside_the_engineer() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_false(card._fix_box.visible, "nothing to compare with while the engineer looks")
	_ready_plan()
	var job: UiEngineerDesk.Job = UiEngineerDesk._jobs.get(ride.id) as UiEngineerDesk.Job
	var other: Dictionary = (job.engineer.plan["command"] as Dictionary).duplicate(true)
	other["steps"] = [{"type": "track_modify", "ride": ride.id, "segment": 1, "modifier": "brake", "brake_speed": 20}]
	job.engineer.plan["command"] = other
	var fix: Dictionary = TrackArea.repair(park, ride.id)
	var price: int = int(park.check(fix["command"]).cost)
	# The engineer asks less than the repair: the repair is not offered.
	job.engineer.plan["cost"] = price - 100
	assert_false(UiEngineerDesk.repair_stands(park, ride.id, fix))
	card._fix_signature = ""
	card._process(0.016)
	assert_false(card._fix_box.visible, "the engineer is cheaper")
	# The same price is not cheaper either.
	job.engineer.plan["cost"] = price
	assert_false(UiEngineerDesk.repair_stands(park, ride.id, fix))
	# The engineer asks more: the repair is the cheaper choice and is offered.
	job.engineer.plan["cost"] = price + 100
	assert_true(UiEngineerDesk.repair_stands(park, ride.id, fix))
	card._fix_signature = ""
	card._process(0.016)
	assert_true(card._fix_box.visible, "the repair is cheaper")


## Cash between the two prices: the engineer's plan cannot be paid and the repair can.
func _poor_cash() -> int:
	var fix: Dictionary = TrackArea.repair(park, ride.id)
	return int(park.check(fix["command"]).cost) + 1000


func test_the_repair_shows_when_only_it_can_be_paid_also_for_the_same_change() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	_ready_plan()
	var fix: Dictionary = TrackArea.repair(park, ride.id)
	assert_true(UiEngineerDesk.same_change(park, ride.id, fix), "the fake plan is the repair")
	var asked: int = int(UiEngineerDesk.plan(park, ride.id).get("cost", 0))
	assert_true(_poor_cash() < asked, "the fixture has the repair cheaper than the engineer")
	park.finance.cash = 100000000
	assert_false(UiEngineerDesk.repair_stands(park, ride.id, fix), "rich: one paid button, the engineer's")
	park.finance.cash = _poor_cash()
	assert_true(UiEngineerDesk.repair_stands(park, ride.id, fix), "between the prices: the repair is the one that fits")
	# Not when neither can be paid.
	park.finance.cash = 100
	assert_false(UiEngineerDesk.repair_stands(park, ride.id, fix))
	# A repair that is another change and dearer still shows when only it can be paid.
	var job: UiEngineerDesk.Job = UiEngineerDesk._jobs.get(ride.id) as UiEngineerDesk.Job
	var other: Dictionary = (job.engineer.plan["command"] as Dictionary).duplicate(true)
	other["steps"] = [{"type": "track_modify", "ride": ride.id, "segment": 1, "modifier": "brake", "brake_speed": 20}]
	job.engineer.plan["command"] = other
	park.finance.cash = _poor_cash()
	assert_true(UiEngineerDesk.repair_stands(park, ride.id, fix))
	assert_not_null(card)


func test_the_card_follows_the_cash_while_it_is_open() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	_ready_plan()
	park.finance.cash = 100000000
	card._process(0.016)
	assert_false(card._fix_box.visible, "rich: the engineer's button alone")
	park.finance.cash = _poor_cash()
	card._process(0.016)
	assert_true(card._fix_box.visible, "the cash fell below the engineer's price: the repair comes")
	park.finance.cash = 100000000
	card._process(0.016)
	assert_false(card._fix_box.visible, "the cash is back: it goes")


func test_the_panel_follows_the_cash_too() -> void:
	var panel: UiRidePanel = _keep(UiRidePanel.new(ride.id, park, null)) as UiRidePanel
	panel.refresh()
	_ready_plan()
	park.finance.cash = 100000000
	panel._process(0.016)
	assert_false(panel._fix.visible, "rich: the engineer's button alone")
	park.finance.cash = _poor_cash()
	panel._process(0.016)
	assert_true(panel._fix.visible, "between the prices: the repair shows")
	park.finance.cash = 100000000
	panel._process(0.016)
	assert_false(panel._fix.visible)


func test_the_card_keeps_its_top_when_it_grows_down_and_is_centered_when_it_would_touch_the_edge() -> void:
	var safe: Rect2 = Rect2(0.0, 40.0, 900.0, 700.0)
	# It grew from 300 to 420 high: the top stays, the card grows down.
	assert_eq(UiTestCard.top_kept(220.0, safe, 420.0), 220.0)
	# It would run to the bottom edge: centered, the margin UiModal gives a card of that height.
	assert_eq(UiTestCard.top_kept(500.0, safe, 420.0), 180.0)
	assert_eq(UiTestCard.top_kept(300.0, safe, 700.0 - UiScale.dp(4.0)), 40.0 + UiScale.dp(2.0))
	# Taller than the room: the top of the safe area.
	assert_eq(UiTestCard.top_kept(300.0, safe, 800.0), 40.0)
	# Never above the top of the safe area.
	assert_eq(UiTestCard.top_kept(10.0, safe, 200.0), 290.0)


func test_the_repair_button_goes_grey_and_live_with_the_cash_while_the_card_is_open() -> void:
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	_ready_plan()
	# The engineer's plan is another change, so the cheaper repair shows beside it.
	var job: UiEngineerDesk.Job = UiEngineerDesk._jobs.get(ride.id) as UiEngineerDesk.Job
	var other: Dictionary = (job.engineer.plan["command"] as Dictionary).duplicate(true)
	other["steps"] = [{"type": "track_modify", "ride": ride.id, "segment": 1, "modifier": "brake", "brake_speed": 20}]
	job.engineer.plan["command"] = other
	park.finance.cash = 100000000
	card._fix_signature = ""
	card._fix_base = ""
	card._process(0.016)
	assert_true(card._fix_box.visible)
	assert_false(card._fix_button.disabled, "the park can pay it")
	park.finance.cash = 100
	card._process(0.016)
	assert_true(card._fix_box.visible, "the repair is still the cheaper one")
	assert_true(card._fix_button.disabled, "the cash went out: grey")
	assert_false(card._fix_button.reason.is_empty(), "with its reason")
	park.finance.cash = 100000000
	card._process(0.016)
	assert_false(card._fix_button.disabled, "the cash came back: live")
	assert_true(card._fix_button.reason.is_empty())


func test_on_a_short_wide_screen_the_failed_card_spends_width_to_save_height() -> void:
	UiScale.k = 2.6
	_ready_plan()
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_true(card.compact_for(Vector2(2316.0, 904.0) / UiScale.k), "a short wide screen is compact")
	# The engineer's lines and what comes of them share one row.
	var details: Node = card.find_child("Details", true, false)
	assert_not_null(details, "the engineer's lines sit side by side")
	assert_eq(card.offer.changes_box.get_parent(), details)
	assert_eq(card.offer.after_row.get_parent(), details)
	# The title is above the reason, in the one row with the close button.
	var head: Node = card.body.get_child(0)
	assert_true(head.get_child(0) is VBoxContainer, "title and reason share the head")
	assert_eq(head.get_child(0).get_child_count(), 2)
	assert_true(head.get_child(head.get_child_count() - 1) is UiButton, "the close button ends the row")
	assert_false((_keep(UiTestCard.new(park, ride, false)) as UiTestCard).compact, "a card is not compact until it knows the screen")


func test_the_open_fold_and_large_text_are_not_compact() -> void:
	UiScale.k = 2.4
	var fold: UiTestCard = _keep(UiTestCard.new(park, ride, true)) as UiTestCard
	assert_false(fold.compact_for(Vector2(2176.0, 1812.0) / UiScale.k), "the open Fold has room")
	UiScale.k = 2.6
	UiScale.text_scale = 1.5
	var large: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_false(large.compact_for(Vector2(2316.0, 904.0) / UiScale.k), "larger text keeps one column that scrolls")
	UiScale.text_scale = 1.0


func test_on_a_short_wide_screen_the_main_button_of_the_card_after_a_fix_sits_in_the_head() -> void:
	UiScale.k = 2.6
	ride.track.test_state = TrackRide.TestState.PASSED
	ride.excitement = 286
	ride.intensity = 248
	ride.nausea = 152
	ride.why = PackedStringArray()
	ride.state = Ride.State.CLOSED
	UiEngineerDesk.factory = Callable()
	UiTestCard.note_engineered(park, ride.id, PackedStringArray(["Put the chain lift on this climb."]))
	UiEngineerDesk.note_fix(park, ride.id, 15300, 4000, 4000)
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_not_null(card.find_child("UndoFixButton", true, false), "Undo the fix is on the card")
	assert_true(card.compact_for(Vector2(2316.0, 904.0) / UiScale.k))
	var head: Node = card.body.get_child(0)
	var main: Node = null
	for child: Node in head.get_children():
		if child is UiButton and (child as UiButton).look == UiButton.Look.PRIMARY:
			main = child
	assert_not_null(main, "the main button sits in the head, beside the close button")


func test_the_card_follows_the_screen_when_the_phone_folds_and_opens() -> void:
	UiScale.k = 2.4
	var fold: Vector2 = Vector2(2176.0, 1812.0) / UiScale.k
	var cover: Vector2 = Vector2(2316.0, 904.0) / 2.6
	_ready_plan()
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, true)) as UiTestCard
	card.add_rough(func() -> Dictionary: return {"count": 2, "pending": false})
	assert_false(card.compact_for(fold))
	var plan_cost: int = int(UiEngineerDesk.plan(park, ride.id).get("cost", 0))
	assert_true(card.offer.engineer_button.label.contains(UiKit.money(plan_cost)), "the open card shows the engineer's price")
	# Folded: short and wide.
	UiScale.k = 2.6
	assert_true(card.compact_for(cover), "folded, the card turns compact")
	assert_not_null(card.find_child("Details", true, false), "the lines share a row")
	assert_true(card.offer.engineer_button.label.contains(UiKit.money(plan_cost)), "with the engineer's price still shown")
	# Opened again: the tall layout comes back with the same plan, and the parts the park screen added.
	UiScale.k = 2.4
	assert_false(card.compact_for(fold), "opened, the card is tall again")
	assert_null(card.find_child("Details", true, false))
	assert_true(card.body.get_child(0).get_child(0) is Label, "the title is a row of its own again")
	assert_true(card.offer.engineer_button.label.contains(UiKit.money(plan_cost)), "the engineer's price is still shown")
	assert_not_null(card.find_child("RoughButton", true, false), "the rough spots button is back")
	assert_eq(card.offer.get_parent(), card.body)
	# And folded once more.
	UiScale.k = 2.6
	assert_true(card.compact_for(cover))


func test_the_card_is_built_again_when_the_scale_changes() -> void:
	UiScale.k = 2.4
	var tall: Vector2 = Vector2(1080.0, 2000.0) / 2.4
	_ready_plan()
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, true)) as UiTestCard
	var first: UiEngineerOffer = card.offer
	assert_false(card.compact_for(tall))
	assert_eq(card.offer, first, "the same screen keeps the same content")
	# The same layout on a screen of another density: every length in it is stale.
	UiScale.k = 3.1
	assert_false(card.compact_for(Vector2(1080.0, 2000.0) / 3.1))
	assert_ne(card.offer, first, "built again at the new scale")
	assert_not_null(card.offer.engineer_button)
	# The short layout takes the whole safe width.
	var short: Vector2 = Vector2(1088.0, 425.0) / 3.1
	assert_true(card.compact_for(short))
	assert_not_null(card.find_child("Details", true, false))


func test_the_passed_card_says_whether_the_coaster_counts_for_the_goal() -> void:
	# A park with a coaster goal: the note stands on the passed card, one line.
	var lib: DefLibrary = DefLoader.new().load_all()
	var def: ScenarioDef = lib.scenario("s03_pinecone_hollow")
	park.scenario.def = def
	ride.track.test_state = TrackRide.TestState.PASSED
	ride.test_fail = ""
	ride.needs_test = false
	ride.goal_counted = true
	ride.excitement = 100
	var note: String = UiText.coaster_goal_note(park, ride)
	assert_false(note.is_empty(), "this park has a coaster goal")
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	var label: Label = card.find_child("GoalNote", true, false) as Label
	assert_not_null(label, "the passed card shows the goal note")
	if label != null:
		assert_eq(label.text, note)
	# A park with no such goal says nothing.
	park.scenario.def = lib.scenario("clover_meadow_slice")
	var plain: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_null(plain.find_child("GoalNote", true, false))


func test_two_choices_side_by_side_get_their_gap_over_the_whole_row() -> void:
	UiScale.text_scale = 1.0
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_not_null(card.offer, "the offer is on the card")
	assert_false(card.offer.stacked, "side by side at 100% text")
	var engineer_row: Control = UiTestCard.pad_row(card.offer.engineer_button, card)
	var myself_row: Control = UiTestCard.pad_row(card.offer.myself_button, card)
	assert_not_null(engineer_row)
	assert_eq(engineer_row, myself_row, "one stretch moves both buttons")
	assert_eq(engineer_row.get_parent(), card.offer, "above the whole row, in the offer's own column")
	# A second look leaves the stretch above the row. It used to jump below it, so the
	# buttons went down, up and down again.
	var pad: Control = Control.new()
	for look: int in 3:
		UiTestCard.place_pad(pad, engineer_row)
		assert_eq(pad.get_index(), engineer_row.get_index() - 1, "right above the row at look %d" % (look + 1))


func test_one_column_puts_the_plan_under_the_engineers_button() -> void:
	UiScale.text_scale = 1.5
	var card: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	UiScale.text_scale = 1.0
	assert_true(card.offer.stacked, "one column at 150% text")
	var column: Node = card.offer.engineer_button.get_parent()
	assert_eq(card.offer.after_row.get_parent(), column, "the 'Then' line is under the engineer's button")
	assert_eq(card.offer.changes_box.get_parent(), column, "so is what the engineer will do")
	assert_ne(card.offer.myself_button.get_parent(), column)
	# Side by side they run under both.
	var wide: UiTestCard = _keep(UiTestCard.new(park, ride, false)) as UiTestCard
	assert_eq(wide.offer.after_row.get_parent(), wide.offer)
