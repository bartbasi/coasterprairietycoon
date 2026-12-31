# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What counts for a goal of coasters of different types, in words made from
## Objectives.coaster_rows, and two small texts of the ride panel and the builder.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park


func before_each() -> void:
	park = Fx.park(96)


## A station of this type with the flags of a tested ride that has been open.
func _coaster(type_id: String, x: int, y: int, excitement: int, length: float) -> Ride:
	var id: int = Fx.start(park, x, y, 0, 1, 6, type_id)
	assert_true(id > 0, "a %s at %d, %d" % [type_id, x, y])
	var ride: Ride = park.rides.ride(id)
	ride.needs_test = false
	ride.goal_counted = true
	ride.excitement = excitement
	ride.track.measurements = RideMeasurements.new()
	ride.track.measurements.length = length
	return ride


func _goal(different: bool, length: int = 0) -> Dictionary:
	return {"kind": "coasters", "target": 3, "excitement": 400, "length": length, "different": different}


func test_the_goal_line_says_how_many_types_count_and_which() -> void:
	var a: Ride = _coaster("looping_coaster", 10, 10, 450, 600.0)
	var b: Ride = _coaster("wooden_coaster", 10, 30, 450, 600.0)
	_coaster("looping_coaster", 10, 50, 450, 600.0)
	var line: String = UiText.coaster_goal_line(park, _goal(true))
	assert_eq(line, "2 of 3 types: %s, %s" % [a.def.name, b.def.name])
	assert_eq(UiText.coaster_goal_line(park, _goal(true), false), "2 of 3 types")
	assert_eq(UiText.coaster_goal_line(park, _goal(false)), "3 of 3 coasters: %s, %s, %s" % [a.name, b.name, park.rides.ride(park.rides.ids[2]).name])


func test_the_line_with_nothing_counting_has_no_names() -> void:
	assert_eq(UiText.coaster_goal_line(park, _goal(true)), "0 of 3 types")


func test_each_coaster_that_does_not_count_says_why_with_numbers() -> void:
	var a: Ride = _coaster("looping_coaster", 10, 10, 450, 320.0)
	var twin: Ride = _coaster("looping_coaster", 10, 30, 450, 320.0)
	var dull: Ride = _coaster("wooden_coaster", 10, 50, 380, 320.0)
	var goal: Dictionary = _goal(true)
	var rows: Array[Dictionary] = Objectives.coaster_rows(park, 400, 0, true)
	assert_eq(rows.size(), 3)
	assert_eq(UiText.coaster_row_words(park, rows[0], rows, goal), "Counts")
	assert_eq(UiText.coaster_row_words(park, rows[1], rows, goal), "Same type as %s" % a.name)
	assert_eq(UiText.coaster_row_words(park, rows[2], rows, goal), "Excitement 3.8, needs 4.0")
	var long_goal: Dictionary = _goal(true, 500)
	rows = Objectives.coaster_rows(park, 400, 500, true)
	assert_eq(UiText.coaster_row_words(park, rows[0], rows, long_goal), "Too short: 320 m, needs 500 m")
	twin.needs_test = true
	rows = Objectives.coaster_rows(park, 400, 0, true)
	assert_eq(UiText.coaster_row_words(park, rows[1], rows, goal), "Needs a test run")
	assert_eq(dull.excitement, 380)


func test_the_scenario_goal_is_found_in_its_objective() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	assert_false(UiText.coaster_goal_of(lib.scenario("s03_pinecone_hollow")).is_empty())
	assert_true(UiText.coaster_goal_of(lib.scenario("clover_meadow_slice")).is_empty())
	assert_true(UiText.coaster_goal_of(null).is_empty())


func test_a_gap_in_the_track_has_its_own_words() -> void:
	assert_eq(UiText.problem("track_gap"), "There is a gap in the track. Close it in the builder.")
	assert_eq(UiText.problem("not_complete"), "The track is not finished yet.")
