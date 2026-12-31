# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The advice on the result card does not name what the ride already has, and
## offers a taller drop only while there is room under the height limit.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

static var _lib: DefLibrary


func _def(id: String) -> RideDef:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib.rides[id]


## A ride with a track of one piece of the given id and this height.
func _ride(def_id: String, piece_ids: Array[String], top: float, flags: int = 0) -> Ride:
	var ride: Ride = Ride.new()
	ride.def = _def(def_id)
	ride.track = TrackRide.new()
	for piece_id: String in piece_ids:
		var seg: TrackSegment = TrackSegment.new()
		seg.piece = piece_id
		seg.flags = flags
		ride.track.segments.append(seg)
	ride.track._top = top
	ride.track._bottom = 0.0
	return ride


func test_a_splash_pool_is_not_advised_when_the_ride_has_one() -> void:
	var def: RideDef = _def("splash_boats")
	assert_true(UiRideAdvice.ideas(def, 5).has("a splash pool"), "none built: offered")
	var plain: Ride = _ride("splash_boats", ["straight"] as Array[String], 5.0)
	assert_true(UiRideAdvice.ideas(def, 5, plain).has("a splash pool"))
	var pooled: Ride = _ride("splash_boats", ["straight", "splash_pool"] as Array[String], 5.0)
	assert_false(UiRideAdvice.ideas(def, 5, pooled).has("a splash pool"), "built: left out")
	assert_false(UiRideAdvice.calm(def, pooled).contains("splash pool"))
	assert_true(UiRideAdvice.calm(def, plain).contains("splash pool"))


func test_a_taller_drop_needs_room_to_the_height_limit() -> void:
	var def: RideDef = _def("log_flume")
	var low: Ride = _ride("log_flume", ["straight"] as Array[String], 8.0)
	assert_true(UiRideAdvice.ideas(def, 5, low).has("a taller drop"), "room: offered")
	var high: Ride = _ride("log_flume", ["straight"] as Array[String], 15.0)
	assert_false(UiRideAdvice.ideas(def, 5, high).has("a taller drop"), "1 m to the limit: not offered")
	assert_false(UiRideAdvice.ideas(def, 5, high).has("a taller hill"))


func test_built_loops_helixes_and_launches_are_left_out() -> void:
	var looping: RideDef = _def("looping_coaster")
	var none: Ride = _ride("looping_coaster", ["straight"] as Array[String], 5.0)
	assert_true(UiRideAdvice.ideas(looping, 6, none).has("a loop"))
	var with_loop: Ride = none
	# The id of a loop piece depends on the catalog: find one of the family.
	for id: String in TrackCatalog.ids():
		if TrackCatalog.piece(id).family == "vertical_loop":
			with_loop = _ride("looping_coaster", [id] as Array[String], 5.0)
			break
	assert_false(UiRideAdvice.ideas(looping, 6, with_loop).has("a loop"), "a loop is built")
	var launched: RideDef = _def("launched_coaster")
	assert_true(UiRideAdvice.ideas(launched, 6, none).has("a launch"))
	var with_launch: Ride = _ride("launched_coaster", ["straight"] as Array[String], 5.0, TrackSegment.FLAG_LAUNCH)
	assert_false(UiRideAdvice.ideas(launched, 6, with_launch).has("a launch"))
	assert_true(UiRideAdvice.ideas(launched, 6, with_launch).has("a faster launch"))


func test_a_boat_that_takes_a_turn_too_fast_is_told_the_cure() -> void:
	var line: String = "Lateral forces too high (3.0 g)"
	var def: RideDef = _def("splash_boats")
	var plain: Ride = _ride("splash_boats", ["straight"] as Array[String], 5.0)
	var said: String = UiTestCard.fix_for(line, def, plain)
	assert_eq(said, "Let the boat run level for a bit before the turn, or add a splash pool.")
	var pooled: Ride = _ride("splash_boats", ["straight", "splash_pool"] as Array[String], 5.0)
	var again: String = UiTestCard.fix_for(line, def, pooled)
	assert_true(again.contains("run level for a bit"))
	assert_false(again.contains("splash pool"), again)
	# A coaster keeps its own advice.
	assert_true(UiTestCard.fix_for(line, _def("looping_coaster")).contains("Lean the curves"))
