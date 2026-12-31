# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A design's train count is counted with the design's own cars: longer
## trains may leave room for fewer of them (TrackRide.max_trains_with). A
## design that asks for many long trains is cut to what fits, and placing
## it is not refused by the trains step.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## The design file with these cars and as many trains as a file may ask.
func _asking(id: String, cars: int) -> Dictionary:
	var d: Dictionary = Fx.library().designs[id].to_dict()
	d["cars"] = cars
	d["trains"] = 64
	return d


func _cars_range(design: TrackDesign) -> Vector2i:
	var low: int = maxi(1, int(design.ride_def.track.get("cars_min", 1)))
	return Vector2i(low, maxi(low, int(design.ride_def.track.get("cars_max", 8))))


## A built-in design whose longest trains fit fewer times than its shortest.
func _pick() -> String:
	var ids: Array = Fx.library().designs.keys()
	ids.sort()
	for id: Variant in ids:
		var base: TrackDesign = Fx.library().designs[id]
		if base.ride_def == null or base.problem != "":
			continue
		var r: Vector2i = _cars_range(base)
		var short: TrackDesign = TrackDesign.from_dict(_asking(id, r.x), Fx.library())
		var long: TrackDesign = TrackDesign.from_dict(_asking(id, r.y), Fx.library())
		if short.problem == "" and long.problem == "" and long.trains < short.trains:
			return id
	return ""


func test_long_trains_are_counted_with_their_own_cars() -> void:
	var id: String = _pick()
	assert_ne(id, "", "a built-in design where longer trains fit fewer times")
	if id == "":
		return
	var r: Vector2i = _cars_range(Fx.library().designs[id])
	var long: TrackDesign = TrackDesign.from_dict(_asking(id, r.y), Fx.library())
	var short: TrackDesign = TrackDesign.from_dict(_asking(id, r.x), Fx.library())
	assert_eq(long.cars, r.y)
	assert_true(long.trains >= 1 and long.trains < short.trains, "%s: %d long, %d short" % [id, long.trains, short.trains])
	var p: Park = Fx.park(128, 0)
	var command: Dictionary = DesignArea.design_place(_asking(id, r.y), 30, 30, 0, 0)
	var checked: CommandResult = p.check(command)
	assert_true(checked.ok, "check: %s %s" % [checked.error, str(checked.data.get("text", ""))])
	if not checked.ok:
		return
	assert_eq(int(checked.data["trains"]), long.trains, "the check counts with the design's cars")
	var res: CommandResult = p.execute(command)
	assert_true(res.ok, "placed: %s %s" % [res.error, str(res.data.get("text", ""))])
	if not res.ok:
		return
	var ride: Ride = p.rides.ride(int(res.data["id"]))
	assert_eq(ride.track.cars, r.y, "the design's cars")
	assert_eq(ride.track.train_count, long.trains, "the trains that fit")
	assert_true(ride.track.train_count <= ride.track.max_trains(), "within what the track allows")
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_a_design_with_the_default_cars_keeps_its_count() -> void:
	var id: String = _pick()
	if id == "":
		fail("no design to test with")
		return
	var base: TrackDesign = Fx.library().designs[id]
	var same: TrackDesign = TrackDesign.from_dict(base.to_dict(), Fx.library())
	assert_eq(same.problem, "")
	assert_eq(same.trains, base.trains, "a built-in design reads back the same")
	assert_eq(same.cars, base.cars)
