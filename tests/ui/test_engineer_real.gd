# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The real park engineer (TrackEngineer, no stand in) through the cards: five
## broken coasters. Each shows what the search found on the offer, the plan runs
## as the button would run it, and the test passes (or there is no plan and the
## words say what to do).

const Cases: GDScript = preload("res://tests/ui/engineer_cases.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var nodes: Array[Node] = []


func before_each() -> void:
	UiEngineerDesk.reset()
	UiTestCard.engineered.clear()
	UiScale.touch_override = 1
	UiScale.k = 2.0


func after_each() -> void:
	UiEngineerDesk.reset()
	UiTestCard.engineered.clear()
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiScale.touch_override = -1
	UiScale.k = 1.0


## The offer for the case, with the real search run to its end.
func _offer(case: Array) -> UiEngineerOffer:
	var park: Park = case[0]
	var ride: Ride = case[1]
	var card: UiTestCard = UiTestCard.new(park, ride, false)
	nodes.append(card)
	assert_not_null(card.offer, "the engineer can look at %s" % case[2])
	UiEngineerDesk.work(park, ride.id, true)
	card.offer.refresh()
	return card.offer


## The plan the offer shows is run as the screen would (one command) and the
## test passes. Returns the cash change.
func _runs_and_passes(case: Array, offer: UiEngineerOffer) -> void:
	var park: Park = case[0]
	var ride: Ride = case[1]
	assert_false(offer.engineer_button.disabled, "the button is on: %s" % offer.engineer_note.text)
	var plan: Dictionary = UiEngineerDesk.plan(park, ride.id)
	assert_false(plan.is_empty())
	assert_true(UiEngineerDesk.lines(plan).size() >= 1, "it says what it will do")
	assert_true(UiEngineerDesk.lines(plan, true).size() >= 1, "and afterwards what it did")
	for line: String in UiEngineerDesk.lines(plan):
		assert_false(line.contains("\u2014") or line.contains("--"), line)
	var cash: int = park.finance.cash
	var done: CommandResult = park.execute(plan["command"])
	assert_true(done.ok, "the plan runs: %s" % done.error)
	assert_eq(cash - park.finance.cash, int(plan["cost"]), "it costs what it said")
	Fx.run_test(park, ride.id)
	assert_eq(ride.track.test_state, TrackRide.TestState.PASSED, "the test passes: %s" % ride.test_fail)
	# The card said what the real test finds, in words and numbers.
	var after: Dictionary = plan.get("after", {}) as Dictionary
	if not after.is_empty():
		assert_eq({"excitement": ride.excitement, "intensity": ride.intensity, "nausea": ride.nausea, "suits": park.rides.suits_percent(ride)}, after, "the numbers on the card are the test's")


func test_a_lift_with_no_chain() -> void:
	var case: Array = Cases.design_case("no_chain", "chain lift")
	assert_false(case.is_empty(), "a design that fails with no chain")
	if case.is_empty():
		return
	var offer: UiEngineerOffer = _offer(case)
	assert_true(offer.engineer_button.label.begins_with("Have the engineer fix it, $"), offer.engineer_button.label)
	assert_eq(offer.changes_box.get_child(0).text, "The engineer will:")
	_runs_and_passes(case, offer)


func test_a_train_too_fast_into_the_station() -> void:
	var case: Array = Cases.design_case("no_trims", "too fast")
	assert_false(case.is_empty(), "a design that comes in too fast with no trims")
	if case.is_empty():
		return
	var offer: UiEngineerOffer = _offer(case)
	_runs_and_passes(case, offer)


func test_trims_that_are_too_slow() -> void:
	var case: Array = Cases.design_case("slow_trims")
	assert_false(case.is_empty(), "a design that fails with slow trims")
	if case.is_empty():
		return
	var offer: UiEngineerOffer = _offer(case)
	_runs_and_passes(case, offer)


## What the offer says under the button before paying: the ratings after, in
## one line, with the warning icon only for a ride that suits hardly anyone.
func _after_line(offer: UiEngineerOffer, case: Array) -> void:
	var plan: Dictionary = UiEngineerDesk.plan(case[0], case[1].id)
	assert_true(plan.has("after"), "the real plan says how the ride will rate")
	assert_true(offer.after_row.visible)
	var suits: int = int(plan["after"]["suits"])
	var text: String = offer.after_label.text
	assert_true(text.contains("Suits about %d%% of guests." % suits), text)
	assert_eq(offer.after_icon.visible, suits < UiTestCard.NOBODY_PERCENT, "the icon for a ride few guests ride: " + text)
	assert_eq(text.begins_with("It will pass, but"), suits < UiTestCard.NOBODY_PERCENT, text)


func test_the_real_plans_say_what_the_ride_will_be_like_after() -> void:
	var cases: Array = [Cases.design_case("no_chain", "chain lift"), Cases.design_case("no_trims", "too fast"), Cases.loop_case(false), Cases.curve_case(), Cases.mouse_case()]
	for case: Array in cases:
		assert_false(case.is_empty(), "a case")
		if case.is_empty():
			continue
		var offer: UiEngineerOffer = _offer(case)
		if offer.engineer_button.disabled:
			continue
		_after_line(offer, case)


func test_a_curve_that_throws_riders_is_leaned_and_the_numbers_are_the_tests() -> void:
	var case: Array = Cases.curve_case()
	assert_false(case.is_empty(), "the looping coaster with the chain off")
	if case.is_empty():
		return
	var offer: UiEngineerOffer = _offer(case)
	var plan: Dictionary = UiEngineerDesk.plan(case[0], case[1].id)
	assert_false(plan.is_empty())
	var lean_words: bool = false
	for line: String in UiEngineerDesk.lines(plan):
		lean_words = lean_words or line.to_lower().contains("lean")
	assert_true(lean_words, str(UiEngineerDesk.lines(plan)))
	_runs_and_passes(case, offer)


func test_a_wild_mouse_gets_trims_before_the_curve_and_the_chain_after() -> void:
	var case: Array = Cases.mouse_case()
	assert_false(case.is_empty(), "the wild mouse with the chain off")
	if case.is_empty():
		return
	var offer: UiEngineerOffer = _offer(case)
	assert_false(offer.engineer_button.disabled, offer.engineer_note.text)
	_runs_and_passes(case, offer)


func test_a_large_loop_after_a_small_hill_becomes_plain_track() -> void:
	var case: Array = Cases.loop_case(false)
	assert_false(case.is_empty(), "the train cannot get over the loop")
	if case.is_empty():
		return
	var offer: UiEngineerOffer = _offer(case)
	var plan: Dictionary = UiEngineerDesk.plan(case[0], case[1].id)
	var words: PackedStringArray = UiEngineerDesk.lines(plan)
	assert_true(words[words.size() - 1].contains("plain track"), str(words))
	# A swap that costs less than it was built shows no minus sign.
	var cost: int = int(plan["cost"])
	assert_false(offer.engineer_button.label.contains("-"), offer.engineer_button.label)
	assert_false(offer.engineer_note.text.contains("-"), offer.engineer_note.text)
	if cost < 0:
		assert_eq(offer.engineer_button.label, "Have the engineer fix it")
		assert_true(offer.engineer_note.text.begins_with("You get $"), offer.engineer_note.text)
		assert_true(offer.engineer_note.text.ends_with("back."), offer.engineer_note.text)
	_runs_and_passes(case, offer)


func test_a_half_loop_after_a_small_hill_has_no_plan_and_says_why() -> void:
	var case: Array = Cases.loop_case(true)
	assert_false(case.is_empty(), "the train cannot get over the half loop")
	if case.is_empty():
		return
	var offer: UiEngineerOffer = _offer(case)
	assert_true(offer.engineer_button.disabled)
	assert_true(offer.engineer_note.text.contains("half loop"), offer.engineer_note.text)
	assert_eq(offer.changes_box.get_child_count(), 0)
	assert_false(offer.myself_button.disabled, "Fix it myself stays")
	assert_false(offer.dots.visible, "the search is over")


func test_a_plan_for_another_track_is_refused_and_looked_at_again() -> void:
	var case: Array = Cases.design_case("no_chain", "chain lift")
	if case.is_empty():
		return
	var offer: UiEngineerOffer = _offer(case)
	var park: Park = case[0]
	var ride: Ride = case[1]
	var plan: Dictionary = UiEngineerDesk.plan(park, ride.id)
	assert_false(plan.is_empty())
	# The fee no longer matches: the command is refused as stale.
	var command: Dictionary = plan["command"]
	command["fee"] = int(command["fee"]) + 100
	assert_eq(park.check(command).error, "engineer_stale")
	offer.refresh()
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.LOOKING, "it looks again")
	assert_true(offer.dots.visible)


func test_a_stale_plan_is_refused_by_the_screen_and_looked_at_again() -> void:
	var case: Array = Cases.design_case("no_chain", "chain lift")
	if case.is_empty():
		return
	var park: Park = case[0]
	var ride: Ride = case[1]
	var screen: UiParkScreen = UiParkScreen.new()
	nodes.append(screen)
	UiParkScreen.saving_enabled = false
	assert_eq(screen.start_test(park.defs, null, park), "")
	screen.set_speed(0)
	UiEngineerDesk.work(park, ride.id, true)
	assert_false(UiEngineerDesk.plan(park, ride.id).is_empty())
	var version: int = ride.track.version
	# The fee is part of what the plan was proven for: when it no longer matches
	# (the ride's cost changed) the command is refused as stale.
	var command: Dictionary = UiEngineerDesk.plan(park, ride.id)["command"]
	command["fee"] = int(command["fee"]) + 100
	assert_eq(park.check(command).error, "engineer_stale")
	var cash: int = park.finance.cash
	screen.engineer_fix(ride.id)
	assert_eq(park.finance.cash, cash, "nothing was paid")
	assert_eq(ride.track.version, version, "the track is as it was")
	assert_eq(UiEngineerDesk.state(park, ride.id), UiEngineerDesk.State.LOOKING, "the engineer looks again")
	assert_true(screen._engineer_looking.has(ride.id))
	UiParkScreen.saving_enabled = true
