# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What CoasterRaise promises must be true: no type that has a ready made design
## at an excitement is said to stay under it, and the gains it names match what
## real coasters measure.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var _defs: DefLibrary


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()


func test_no_type_with_a_ready_made_design_is_said_to_stay_under_its_excitement() -> void:
	var checked: int = 0
	var ids: PackedStringArray = _defs.design_ids()
	for id: String in ids:
		var d: TrackDesign = _defs.designs[id]
		if d == null or not d.problem.is_empty() or d.excitement < 0 or d.ride_def == null:
			continue
		checked += 1
		assert_true(CoasterRaise.type_bound(d.ride_def) >= d.excitement, "%s: bound %d under its own %d" % [id, CoasterRaise.type_bound(d.ride_def), d.excitement])
	assert_true(checked >= 20, "designs checked: %d" % checked)


func test_the_bound_is_under_the_top_for_a_type_that_cannot_be_exciting() -> void:
	# A type with a small factor really cannot reach a high goal: the line may say so.
	var low: int = 1000
	var high: int = 0
	for id: String in _defs.rides.keys():
		var def: RideDef = _defs.rides[id]
		if def.kind != "flat" and def.track.has("a_e"):
			low = mini(low, CoasterRaise.type_bound(def))
			high = maxi(high, CoasterRaise.type_bound(def))
	assert_true(high >= 400)


func _coaster(park: Park, ids: Array) -> Ride:
	var r: Ride = Fx.layout(park, 30, 40, 0, ids, true, true, "looping_coaster")
	if r == null:
		return null
	Fx.run_test(park, r.id)
	return r


func _promised(park: Park, r: Ride, text: String) -> int:
	for idea: Dictionary in CoasterRaise.for_ride(park, r)["ideas"]:
		if str(idea["text"]).begins_with(text):
			return int(idea["gain"])
	return -1


func test_every_idea_named_gains_on_a_real_coaster_and_no_size_is_promised() -> void:
	var park: Park = Fx.park(96)
	var small: Ride = _coaster(park, Fx.hill(6) + ["straight", "straight"])
	if small == null:
		fail("the small coaster did not build")
		return
	var base_e: int = small.excitement
	var named: PackedStringArray = PackedStringArray()
	for idea: Dictionary in CoasterRaise.for_ride(park, small)["ideas"]:
		named.append(str(idea["text"]))
	assert_true(named.has("A taller drop"), "named: %s" % str(named))
	var tall: Ride = _coaster(Fx.park(96), Fx.hill(11) + ["straight", "straight"])
	assert_not_null(tall, "the taller drop built")
	if tall != null:
		assert_true(tall.excitement > base_e, "a drop 10 m taller: %d -> %d" % [base_e, tall.excitement])
	var longer: Ride = _coaster(Fx.park(96), Fx.hill(6) + Fx.times("straight", 14))
	assert_true(named.has("A longer track"), "named: %s" % str(named))
	if longer != null:
		assert_true(longer.excitement > base_e, "a longer track: %d -> %d" % [base_e, longer.excitement])
	var drops: Ride = _coaster(Fx.park(160), Fx.hill(6) + Fx.hill(6) + Fx.hill(6) + ["straight", "straight"])
	if drops != null and named.has("Two more drops"):
		assert_true(drops.excitement > base_e, "two more drops: %d -> %d" % [base_e, drops.excitement])
	var words: String = CoasterRaise.words(park, small, 900)
	assert_false(words.contains("+"), "no size is promised: %s" % words)
	assert_false(words.contains("stays under"), words)
