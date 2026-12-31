# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Graph points (DESIGN 13.8) and park value (13.7).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _ok(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = park.execute(command)
	assert_true(result.ok, "%s: %s" % [command["type"], result.error])
	return result


func test_park_value_follows_the_design() -> void:
	var park: Park = Fixture.make_park()
	assert_eq(ParkHistory.park_value(park), 0, "hand-built test paths were never paid for")
	var stall: CommandResult = _ok(park, RideArea.stall_place("burger_stall", 13, 18, 1))
	var node: int = Fixture.node_at(park, Vector2i(12, 16))
	_ok(park, WorldArea.item_place(node, 1, "bench"))
	var paid: int = park.stalls.stall(int(stall.data["id"])).paid
	assert_eq(ParkHistory.park_value(park), paid + 3000, "a new stall at full price, a bench at half")
	# 70 months old: the 40% floor.
	park.clock.tick += 70 * SimClock.TICKS_PER_MONTH
	assert_eq(ParkHistory.park_value(park), paid * 40 / 100 + 3000)
	# A scenario path counts at half its list cost.
	var n: PathNode = park.world.paths.node(node)
	n.by_scenario = true
	var list: int = WorldArea.piece_cost(park, n.tile, n.z, n.slope, n.kind, n.style)
	var want: int = paid * 40 / 100 + 3000 + list / 2
	assert_eq(ParkHistory.park_value(park), (want + 50) / 100 * 100, "rounded to whole dollars")
	assert_eq(ParkHistory.company_value(park), ParkHistory.park_value(park) + park.finance.cash - park.finance.loan)


func test_ride_value_ages_from_opening() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = _ok(park, RideArea.ride_place("carousel", 13, 10, 0))
	var ride: Ride = park.rides.ride(int(placed.data["id"]))
	assert_eq(ParkHistory.park_value(park), (ride.paid + 50) / 100 * 100, "never opened: full price")
	ride.opened_tick = 0
	park.clock.tick = 10 * SimClock.TICKS_PER_MONTH
	assert_eq(ParkHistory.park_value(park), (ride.paid * 90 / 100 + 50) / 100 * 100, "10 months: 90%")


func test_daily_and_monthly_points() -> void:
	var lib: DefLibrary = Fixture.library()
	var p: Park = Park.new(lib, 5)
	p.scenario.start(p, lib.scenarios["clover_meadow_slice"])
	var placed: CommandResult = _ok(p, RideArea.ride_place("carousel", 20, 26, 0))
	var id: int = int(placed.data["id"])
	_ok(p, RideArea.ride_gate(id, "entrance", 20, 29, 2))
	_ok(p, RideArea.ride_gate(id, "exit", 22, 29, 2))
	_ok(p, RideArea.ride_open(id))
	var guests: int = 0
	var cash_at_month_end: int = 0
	for day: int in SimClock.DAYS_PER_MONTH:
		for i: int in SimClock.TICKS_PER_DAY:
			p.tick()
		guests += p.guests.in_park
		if day == SimClock.DAYS_PER_MONTH - 1:
			cash_at_month_end = p.finance.cash
	var h: ParkHistory = p.history
	assert_eq(h.day_count(), 8)
	assert_eq(h.daily("day"), PackedInt64Array([0, 1, 2, 3, 4, 5, 6, 7]))
	assert_eq(int(h.daily("guests")[7]), p.guests.in_park)
	assert_eq(int(h.daily("rating")[7]), p.rating.value)
	assert_eq(h.month_count(), 1)
	assert_eq(int(h.monthly("month")[0]), 0)
	assert_eq(int(h.monthly("cash")[0]), cash_at_month_end)
	assert_eq(int(h.monthly("guests")[0]), guests / 8, "the month's average of daily samples")
	assert_eq(int(h.monthly("profit")[0]), p.finance.profit_of(0))
	assert_true(h.monthly("ride_income")[0] > 0, "the carousel sold tickets")
	assert_eq(int(h.monthly("company_value")[0]), h.monthly("park_value")[0] + h.monthly("cash")[0] - h.monthly("loan")[0])
	assert_true(h.monthly("nope").is_empty())
	assert_eq(h.month_guest_days, 0, "reset for the next month")


func test_points_are_capped() -> void:
	var park: Park = Fixture.make_park()
	for i: int in 250:
		park.clock.tick = i * SimClock.TICKS_PER_MONTH
		park.history.end_month(park)
	for i: int in 100:
		park.clock.tick = i * SimClock.TICKS_PER_DAY
		park.history.end_day(park)
	assert_eq(park.history.month_count(), 240)
	assert_eq(int(park.history.monthly("month")[0]), 10, "the oldest dropped")
	assert_eq(park.history.day_count(), 96)
	assert_eq(int(park.history.daily("day")[0]), 4)


func test_history_saves_and_bad_data_falls_back() -> void:
	var park: Park = Fixture.make_park()
	for i: int in 3:
		park.clock.tick = i * SimClock.TICKS_PER_DAY
		park.history.end_day(park)
	park.history.end_month(park)
	var data: Dictionary = JSON.parse_string(JSON.stringify(park.history.to_dict(), "", true, true))
	var copy: ParkHistory = ParkHistory.new()
	assert_true(copy.from_dict(park, data))
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), JSON.stringify(park.history.to_dict(), "", true, true))
	data["daily"]["cash"] = [1, 2]
	data["monthly"]["rating"] = ["x"]
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.day_count(), 0, "uneven series empty the table")
	assert_eq(copy.month_count(), 0)
	assert_true(copy.from_dict(park, {}))
	assert_eq(copy.daily("guests").size(), 0)


## "arrived": the guests through the gate in each month, recorded at the
## month end, the same in two runs of the same park.
func test_arrived_counts_the_gate_each_month() -> void:
	var lib: DefLibrary = Fixture.library()
	var runs: Array[Park] = []
	for k: int in 2:
		var p: Park = Park.new(lib, 5)
		p.scenario.start(p, lib.scenarios["clover_meadow_slice"])
		var placed: CommandResult = _ok(p, RideArea.ride_place("carousel", 20, 26, 0))
		var id: int = int(placed.data["id"])
		_ok(p, RideArea.ride_gate(id, "entrance", 20, 29, 2))
		_ok(p, RideArea.ride_gate(id, "exit", 22, 29, 2))
		_ok(p, RideArea.ride_open(id))
		var counted: Array[int] = []
		for month: int in 2:
			var came: int = 0
			for i: int in SimClock.TICKS_PER_MONTH:
				var before: int = p.guests.arrivals_this_month
				p.tick()
				if p.guests.arrivals_this_month >= before:
					came += p.guests.arrivals_this_month - before
				else:
					came += p.guests.arrivals_last_month - before
			counted.append(came)
		var h: ParkHistory = p.history
		assert_eq(h.month_count(), 2)
		assert_eq(h.monthly("arrived").size(), 2, "as many points as the others")
		assert_eq(int(h.monthly("arrived")[0]), counted[0], "the first month's gate")
		assert_eq(int(h.monthly("arrived")[1]), counted[1], "the second month's gate")
		assert_true(counted[0] > 0, "guests came")
		runs.append(p)
	assert_eq(runs[0].history.monthly("arrived"), runs[1].history.monthly("arrived"), "the same park, the same counts")
	assert_eq(SaveStore.state_hash(runs[0]), SaveStore.state_hash(runs[1]))


## A history saved before "arrived" loads with it empty, the others kept;
## it then fills and lines up with them from the end. Kept through a save.
func test_arrived_from_an_older_save_starts_empty() -> void:
	var park: Park = Fixture.make_park()
	for i: int in 3:
		park.clock.tick = i * SimClock.TICKS_PER_MONTH
		park.history.end_month(park)
	var data: Dictionary = JSON.parse_string(JSON.stringify(park.history.to_dict(), "", true, true))
	(data["monthly"] as Dictionary).erase("arrived")
	data["version"] = 1
	var copy: ParkHistory = ParkHistory.new()
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.month_count(), 3, "the other series kept")
	assert_eq(copy.monthly("cash"), park.history.monthly("cash"))
	assert_true(copy.monthly("arrived").is_empty(), "empty, not zeros")
	park.guests.arrivals_last_month = 17
	park.clock.tick = 3 * SimClock.TICKS_PER_MONTH
	copy.end_month(park)
	assert_eq(copy.month_count(), 4)
	assert_eq(copy.monthly("arrived"), PackedInt64Array([17]), "the latest month")
	var again: ParkHistory = ParkHistory.new()
	assert_true(again.from_dict(park, JSON.parse_string(JSON.stringify(copy.to_dict(), "", true, true))))
	assert_eq(again.monthly("arrived"), PackedInt64Array([17]), "a shorter list saves and loads")
	assert_eq(again.month_count(), 4)


## A bad "arrived" empties alone; the other series keep their points.
func test_bad_arrived_empties_alone() -> void:
	var park: Park = Fixture.make_park()
	park.guests.arrivals_last_month = 5
	for i: int in 2:
		park.clock.tick = i * SimClock.TICKS_PER_MONTH
		park.history.end_month(park)
	var good: Dictionary = JSON.parse_string(JSON.stringify(park.history.to_dict(), "", true, true))
	assert_eq(good["monthly"]["arrived"], [5.0, 5.0])
	for bad: Variant in [[5, 5, 5], [5, -1], [5, 1.5], [5, "x"], "5", {}, [5, 1e300]]:
		var data: Dictionary = good.duplicate(true)
		data["monthly"]["arrived"] = bad
		var copy: ParkHistory = ParkHistory.new()
		assert_true(copy.from_dict(park, data))
		assert_true(copy.monthly("arrived").is_empty(), "refused: %s" % str(bad))
		assert_eq(copy.month_count(), 2, "the others kept: %s" % str(bad))
	# A bad early series still empties the whole table, "arrived" with it.
	var data: Dictionary = good.duplicate(true)
	data["monthly"]["rating"] = ["x"]
	var copy: ParkHistory = ParkHistory.new()
	assert_true(copy.from_dict(park, data))
	assert_eq(copy.month_count(), 0)
	assert_true(copy.monthly("arrived").is_empty())
