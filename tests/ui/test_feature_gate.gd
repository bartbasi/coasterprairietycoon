# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## When each new feature shows (FEATURES 8): by the park's age in months or by
## a fact about a ride. The sandbox and the editors show everything. News
## names a feature once, at the start of its own month.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## A ride that can take a program and a tune, for the cards.
class FakeRide:
	extends RefCounted
	var def: RideDef = null
	var power: int = 3
	var music: int = -1

var park: Park


func before_each() -> void:
	park = Fx.park(64)
	park.scenario.def = ScenarioDef.new()
	park.scenario.def.id = "test_park"
	park.scenario.def.climate = "temperate"


func _at_month(month: int) -> void:
	park.clock.tick = (month - 1) * SimClock.TICKS_PER_MONTH


func _carousel() -> Ride:
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 20, 20, 0))
	return park.rides.ride(int(made.data.get("id", 0)))


func test_music_waits_for_month_three() -> void:
	_at_month(1)
	assert_false(UiFeatureGate.shows(park, "music"))
	_at_month(2)
	assert_false(UiFeatureGate.shows(park, "music"))
	assert_true(UiFeatureGate.shows(park, "program"), "programs come in month 2")
	_at_month(3)
	assert_true(UiFeatureGate.shows(park, "music"))


func test_look_shows_from_the_start() -> void:
	_at_month(1)
	assert_true(UiFeatureGate.shows(park, "look"))
	assert_true(UiFeatureGate.shows(park, "text_sign"))


func test_a_sandbox_and_the_editors_show_everything_at_once() -> void:
	_at_month(1)
	park.scenario.def.sandbox = true
	assert_true(UiFeatureGate.shows(park, "music"))
	assert_true(UiFeatureGate.shows(park, "second_counter"))
	assert_true(UiFeatureGate.shows(park, "records"))
	assert_eq(UiFeatureGate.news_lines(park, 2).size(), 0, "no news for what is already there")
	park.scenario.def.sandbox = false
	park.scenario.def.id = ScenarioDef.DESIGNER_ID
	assert_true(UiFeatureGate.shows(park, "music"))
	park.scenario.def.id = "test_park"
	assert_false(UiFeatureGate.shows(park, "music"))


func test_a_flat_ride_shows_extras_after_a_full_month_open() -> void:
	var ride: Ride = _carousel()
	ride.opened_tick = 0
	park.clock.tick = 7 * SimClock.TICKS_PER_DAY
	assert_false(UiFeatureGate.shows(park, "extras", ride), "7 days is not a month")
	park.clock.tick = 8 * SimClock.TICKS_PER_DAY
	assert_true(UiFeatureGate.shows(park, "extras", ride), "8 days is a month")
	ride.opened_tick = -1
	assert_false(UiFeatureGate.shows(park, "extras", ride), "a ride never opened has none")
	assert_false(UiFeatureGate.shows(park, "extras"), "no ride, no extras")


func test_the_other_ride_facts() -> void:
	var ride: Ride = _carousel()
	ride.opened_tick = 0
	park.clock.tick = 24 * SimClock.TICKS_PER_MONTH
	assert_true(UiFeatureGate.shows(park, "overhaul", ride), "24 months old")
	park.clock.tick = 23 * SimClock.TICKS_PER_MONTH
	assert_false(UiFeatureGate.shows(park, "overhaul", ride), "23 months is too young")
	assert_false(UiFeatureGate.shows(park, "coaster_extras", ride), "a flat ride has no coaster extras")
	assert_false(UiFeatureGate.shows(park, "track_effects", ride))


func test_news_names_a_feature_once_at_the_start_of_its_month() -> void:
	var seen: Dictionary[String, int] = {}
	for month: int in range(1, 40):
		for line: String in UiFeatureGate.news_lines(park, month):
			seen[line] = seen.get(line, 0) + 1
	for line: String in seen:
		assert_eq(seen[line], 1, "%s is said once" % line)
		assert_true(line.begins_with("New to try: "))
		assert_false(line.contains("—") or line.contains("--"))
	assert_eq(UiFeatureGate.news_lines(park, 1).size(), 0)
	assert_eq(UiFeatureGate.news_lines(park, 2).size(), 4, "programs, recipes, tables, awnings")
	assert_eq(UiFeatureGate.news_lines(park, 3).size(), 4)
	assert_eq(UiFeatureGate.news_lines(park, 5).size(), 0)
	assert_true(UiFeatureGate.news_lines(park, 4)[0].begins_with("New to try: "))


func test_a_park_older_than_every_limit_sees_everything_with_no_flood() -> void:
	_at_month(40)
	for id: String in UiFeatureGate.FEATURES:
		if str(UiFeatureGate.FEATURES[id]["when"]) == "month" or str(UiFeatureGate.FEATURES[id]["when"]) == "start":
			assert_true(UiFeatureGate.shows(park, id), "%s shows" % id)
	assert_eq(UiFeatureGate.news_lines(park, UiFeatureGate.month_number(park)).size(), 0)


func test_the_mister_shows_at_once_in_a_warm_or_dry_climate() -> void:
	_at_month(1)
	assert_false(UiFeatureGate.shows(park, "misters"))
	park.scenario.def.climate = "dry_heat"
	assert_true(UiFeatureGate.shows(park, "misters"))
	park.scenario.def.climate = "warm_coast"
	assert_true(UiFeatureGate.shows(park, "misters"))
	for month: int in range(1, 6):
		for line: String in UiFeatureGate.news_lines(park, month):
			assert_false(line.contains("misters"), "not announced when it was there already")
	park.scenario.def.climate = "temperate"
	var said: int = 0
	for line: String in UiFeatureGate.news_lines(park, 4):
		said += 1 if line.contains("misters") else 0
	assert_eq(said, 1, "announced in its own month in a mild climate")


func test_records_show_once_a_coaster_has_passed_its_test() -> void:
	_at_month(1)
	assert_false(UiFeatureGate.shows(park, "records"))


func test_the_ride_cards_follow_the_gate() -> void:
	var fake: FakeRide = FakeRide.new()
	fake.def = RideDef.new()
	fake.def.kind = "flat"
	fake.def.mode = "power"
	_at_month(1)
	var early: UiRideStyle = UiRideStyle.new(fake, fake.def, Callable(), park)
	assert_eq(early.sections.size(), 0, "month 1: no program, no music")
	early.free()
	_at_month(2)
	var second: UiRideStyle = UiRideStyle.new(fake, fake.def, Callable(), park)
	assert_eq(second.sections.size(), 1, "month 2: the program")
	second.free()
	_at_month(3)
	var third: UiRideStyle = UiRideStyle.new(fake, fake.def, Callable(), park)
	assert_eq(third.sections.size(), 2, "month 3: the tune too")
	third.free()


func test_a_tune_can_be_heard_before_it_is_chosen() -> void:
	var fake: FakeRide = FakeRide.new()
	fake.def = RideDef.new()
	fake.def.kind = "flat"
	fake.def.mode = "power"
	_at_month(3)
	var style: UiRideStyle = UiRideStyle.new(fake, fake.def, Callable(), park)
	var listens: int = 0
	for section: Dictionary in style.sections:
		for row: Dictionary in section["options"]:
			if row.has("listen"):
				listens += 1
				var button: UiButton = row["listen"]
				assert_true(button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "a 48 dp target")
	assert_eq(listens, 6, "one for each tune, none for None")
	style.listen_to(1)
	style.stop_listening()
	assert_eq(fake.music, -1, "listening does not choose")
	style.free()
