# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Park records (FEATURES F7).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _park() -> Park:
	var p: Park = Fakes.park()
	p.clock.tick = 5 * SimClock.TICKS_PER_DAY
	return p


## A placed ride made to look tested, with these measurements.
func _tested(p: Park, x: int, speed: float, drop: float = 0.0, height: float = 0.0, length: float = 0.0, inversions: int = 0) -> Ride:
	var result: CommandResult = p.execute(RideArea.ride_place("carousel", x, 2, 0))
	assert_true(result.ok, result.error)
	var r: Ride = p.rides.ride(int(result.data["id"]))
	r.track = TrackRide.new()
	var m: RideMeasurements = RideMeasurements.new()
	m.top_speed = speed
	m.biggest_drop = drop
	m.max_height = height
	m.length = length
	m.inversions = inversions
	r.track.measurements = m
	return r


func _records(p: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in p.events.drain():
		if str(e["kind"]) == "park.record":
			out.append(e["data"])
	return out


func test_a_faster_ride_sets_the_record_once() -> void:
	var p: Park = _park()
	var a: Ride = _tested(p, 2, 20.0)
	p.records.ride_tested(p, a)
	var e: Dictionary = p.records.entry("fastest")
	assert_eq(int(e["value"]), 2000)
	assert_eq(int(e["ride"]), a.id)
	assert_eq(str(e["name"]), a.name)
	assert_eq(int(e["month"]), 0)
	var news: Array[Dictionary] = _records(p)
	assert_eq(news.size(), 1)
	assert_eq(str(news[0]["text"]), "New park record: %s is the fastest ride in the park at 20.0 m/s, 72 km/h." % a.name)
	# A retest within the margin changes nothing and says nothing.
	a.track.measurements.top_speed = 20.4
	p.records.ride_tested(p, a)
	assert_eq(int(p.records.entry("fastest")["value"]), 2000)
	assert_eq(_records(p).size(), 0)
	assert_eq(p.records.held_by(a.id), PackedStringArray(["fastest"]))


func test_one_news_line_per_kind_a_month() -> void:
	var p: Park = _park()
	var a: Ride = _tested(p, 2, 20.0)
	var b: Ride = _tested(p, 6, 21.0)
	p.records.ride_tested(p, a)
	p.records.ride_tested(p, b)
	assert_eq(int(p.records.entry("fastest")["ride"]), b.id, "the record moves")
	assert_eq(_records(p).size(), 1, "but the news says it once this month")
	p.clock.tick += SimClock.TICKS_PER_MONTH
	b.track.measurements.top_speed = 22.0
	p.records.ride_tested(p, b)
	assert_eq(_records(p).size(), 1, "a new month, a new line")


func test_every_test_record_and_its_margin() -> void:
	var p: Park = _park()
	var a: Ride = _tested(p, 2, 10.0, 20.0, 30.0, 400.0, 2)
	p.records.ride_tested(p, a)
	assert_eq(int(p.records.entry("biggest_drop")["value"]), 2000)
	assert_eq(int(p.records.entry("tallest")["value"]), 3000)
	assert_eq(int(p.records.entry("longest")["value"]), 40000)
	assert_eq(int(p.records.entry("most_inversions")["value"]), 2)
	# Just under each margin: nothing moves.
	var b: Ride = _tested(p, 6, 10.49, 20.99, 30.99, 409.9, 2)
	p.records.ride_tested(p, b)
	for kind: String in ["fastest", "biggest_drop", "tallest", "longest", "most_inversions"]:
		assert_eq(int(p.records.entry(kind)["ride"]), a.id, kind)
	# At each margin: all move.
	var c: Ride = _tested(p, 10, 10.5, 21.0, 31.0, 410.0, 3)
	p.records.ride_tested(p, c)
	for kind: String in ["fastest", "biggest_drop", "tallest", "longest", "most_inversions"]:
		assert_eq(int(p.records.entry(kind)["ride"]), c.id, kind)


func test_no_inversions_sets_no_record() -> void:
	var p: Park = _park()
	var a: Ride = _tested(p, 2, 10.0)
	p.records.ride_tested(p, a)
	assert_true(p.records.entry("most_inversions").is_empty())
	assert_true(p.records.entry("biggest_drop").is_empty())


func test_starting_park_and_editor_set_none() -> void:
	var p: Park = _park()
	var a: Ride = _tested(p, 2, 20.0)
	p.clock.tick = 0
	p.records.ride_tested(p, a)
	assert_true(p.records.is_empty(), "rides tested before the first tick were there already")


func test_busiest_month_and_most_exciting_at_month_end() -> void:
	var p: Park = _park()
	var a: Ride = _tested(p, 2, 10.0)
	var b: Ride = _tested(p, 6, 10.0)
	a.riders_this_month = 5
	b.riders_this_month = 9
	a.excitement = 420
	b.excitement = 380
	p.rides.end_month(p)
	p.records.end_month(p)
	assert_eq(int(p.records.entry("busiest_month")["ride"]), b.id)
	assert_eq(int(p.records.entry("busiest_month")["value"]), 9)
	assert_eq(int(p.records.entry("most_exciting")["ride"]), a.id)
	assert_eq(int(p.records.entry("most_exciting")["value"]), 420)
	# A tie keeps the old holder.
	a.riders_this_month = 9
	b.riders_this_month = 0
	p.rides.end_month(p)
	p.records.end_month(p)
	assert_eq(int(p.records.entry("busiest_month")["ride"]), b.id)


func test_the_tick_checks_at_the_month_end() -> void:
	var p: Park = _park()
	var a: Ride = _tested(p, 2, 10.0)
	a.riders_this_month = 4
	p.clock.tick = SimClock.TICKS_PER_MONTH - 1
	p.tick()
	assert_eq(int(p.records.entry("busiest_month")["value"]), 4)
	assert_eq(int(p.records.entry("busiest_month")["month"]), 0, "the month that ended")


func test_a_demolished_ride_keeps_its_record() -> void:
	var p: Park = _park()
	var a: Ride = _tested(p, 2, 20.0)
	p.records.ride_tested(p, a)
	assert_false(ParkRecords.is_gone(p, p.records.entry("fastest")))
	var result: CommandResult = p.execute(RideArea.ride_demolish(a.id))
	assert_true(result.ok, result.error)
	assert_null(p.rides.ride(a.id))
	assert_eq(int(p.records.entry("fastest")["value"]), 2000)
	assert_true(ParkRecords.is_gone(p, p.records.entry("fastest")))


func test_save_round_trip_and_none_saves_as_before() -> void:
	var p: Park = _park()
	var before: Dictionary = SaveStore.park_to_dict(p)
	assert_false(before.has("records"), "a park without records saves no field")
	var a: Ride = _tested(p, 2, 20.0, 0.0, 0.0, 0.0, 3)
	p.records.ride_tested(p, a)
	var data: Dictionary = SaveStore.park_to_dict(p)
	var text: String = JSON.stringify(data)
	var back: Park = SaveStore.park_from_dict(JSON.parse_string(text), p.defs)
	assert_not_null(back, SaveStore.last_error)
	if back == null:
		return
	assert_eq(back.records.to_list(), p.records.to_list())
	# The fake ride carries a track only in memory, so compare the records
	# part of the saves, not the whole hash.
	assert_eq(JSON.stringify(SaveStore.park_to_dict(back)["records"]), JSON.stringify(data["records"]))


func test_an_old_save_has_no_records() -> void:
	var p: Park = _park()
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	data.erase("records")
	var back: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(back, SaveStore.last_error)
	if back != null:
		assert_true(back.records.is_empty())


func test_hostile_lists_load_only_good_entries() -> void:
	var r: ParkRecords = ParkRecords.new()
	r.from_list([
		"text", 5, null, [],
		{"kind": "fastest", "value": 2000.5, "ride": 1, "name": "A", "month": 0, "news": 0},
		{"kind": "unknown", "value": 10, "ride": 1, "name": "A", "month": 0, "news": 0},
		{"kind": "tallest", "value": 1.0e30, "ride": 1, "name": "A", "month": 0, "news": 0},
		{"kind": "longest", "value": 500, "ride": -3, "name": "A", "month": 0, "news": 0},
		{"kind": "most_inversions", "value": 2, "ride": 4, "name": "Loop\u202e\nRide " + "x".repeat(300), "month": 3, "news": 3},
		{"kind": "most_inversions", "value": 9, "ride": 5, "name": "Second", "month": 3, "news": 3},
		{"kind": "biggest_drop", "value": 700, "ride": 2, "name": 7, "month": "x", "news": -9},
	])
	assert_eq(r.entries.size(), 2)
	var inv: Dictionary = r.entry("most_inversions")
	assert_eq(int(inv["ride"]), 4, "the first of a kind wins")
	assert_true(str(inv["name"]).length() <= ParkRecords.MAX_NAME)
	assert_false(str(inv["name"]).contains("\n"))
	var drop: Dictionary = r.entry("biggest_drop")
	assert_eq(str(drop["name"]), "")
	assert_eq(int(drop["month"]), 0)
	assert_eq(int(drop["news"]), -1)


func test_a_save_with_bad_records_is_refused() -> void:
	var p: Park = _park()
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	data["records"] = "lots"
	assert_null(SaveStore.park_from_dict(data, p.defs))


func test_value_words() -> void:
	assert_eq(ParkRecords.value_text("fastest", 2550), "25.5 m/s, 92 km/h")
	assert_eq(ParkRecords.value_text("tallest", 3240), "32 m")
	assert_eq(ParkRecords.value_text("most_inversions", 4), "4 upside down")
	assert_eq(ParkRecords.value_text("most_exciting", 712), "excitement 7.12")
	assert_eq(ParkRecords.value_text("busiest_month", 812), "812 riders in a month")
	assert_eq(ParkRecords.NAMES.size(), ParkRecords.KINDS.size())
