# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A save and load of every stored design, at every car count its type
## allows, leaves the trains where they were (review 2026-12-30 R24-M1).
## The track loads its pieces with the saved car count, so a launch is a
## place to wait for the same trains it was before. Kept apart from
## test_track_block_room.gd because it builds every design: some minutes.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## Every stored design at every car count its type allows, with as many
## trains as fit: a save and load leaves the hold points, the places, the
## most trains and where the trains stand as they were.
func test_every_design_loads_its_trains_as_they_were() -> void:
	var lib: DefLibrary = Fx.library()
	var ids: Array = lib.designs.keys()
	ids.sort()
	var cases: int = 0
	for id: Variant in ids:
		var d: TrackDesign = lib.designs[id]
		if d.problem != "":
			continue
		var p: Park = Fx.park(128, 12)
		var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 64, 64, 12, 0))
		assert_true(placed.ok, "%s places: %s %s" % [id, placed.error, placed.data])
		if not placed.ok:
			continue
		var r: Ride = p.rides.ride(int(placed.data["id"]))
		var t: TrackRide = r.track
		var low: int = maxi(1, int(r.def.track.get("cars_min", 1)))
		var high: int = maxi(low, int(r.def.track.get("cars_max", 8)))
		for n: int in range(low, high + 1):
			var res: CommandResult = p.execute(TrackArea.track_trains(r.id, t.max_trains_with(n), n))
			assert_true(res.ok, "%s, %d cars: %s" % [id, n, res.error])
			if not res.ok:
				continue
			var copy: TrackRide = TrackRide.new()
			copy.def = t.def
			assert_true(copy.from_dict(p, JSON.parse_string(JSON.stringify(t.to_dict()))), "%s, %d cars: loads" % [id, n])
			_same(t, copy, "%s, %d cars" % [id, n])
			cases += 1
	print("    %d designs, %d car counts" % [ids.size(), cases])
	assert_true(cases >= 300, "every design at each of its car counts")


## The two tracks hold their trains in the same places.
func _same(a: TrackRide, b: TrackRide, what: String) -> void:
	assert_eq(b._hold_at, a._hold_at, what + ": the hold points")
	assert_eq(b._hold_kind, a._hold_kind, what + ": their kinds")
	assert_eq(b.clear_holds(), a.clear_holds(), what + ": the places")
	assert_eq(b.max_trains(), a.max_trains(), what + ": the most trains")
	assert_eq(b.train_count, a.train_count, what + ": the trains")
	assert_eq(b.trains_cut, 0, what + ": none cut")
	var fronts_a: PackedFloat64Array = PackedFloat64Array()
	var fronts_b: PackedFloat64Array = PackedFloat64Array()
	for tr: TrackTrain in a.trains:
		fronts_a.append(tr.front)
	for tr: TrackTrain in b.trains:
		fronts_b.append(tr.front)
	assert_eq(fronts_b, fronts_a, what + ": where the trains stand")
