# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The slice with every park system on: weather, a loan, research, a
## campaign and the live rating, with real guests. The ledger holds every
## day, the same seed and commands give the same park, and a park saved
## half way plays on exactly like the one that was never saved.


func _full_park(lib: DefLibrary) -> Park:
	var def: ScenarioDef = lib.scenarios["clover_meadow_slice"]
	def.climate = "temperate"
	def.start_month = 5
	def.loan = 1000000
	def.max_loan = 2500000
	def.loan_rate = 600
	def.research = PackedStringArray(["bumper_cars", "pizza_stall", "carousel"])
	def.live_rating = true
	var p: Park = Park.new(lib, 23)
	p.scenario.start(p, def)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 20, 26, 0))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_true(p.execute(RideArea.ride_gate(id, "entrance", 20, 29, 2)).ok)
	assert_true(p.execute(RideArea.ride_gate(id, "exit", 22, 29, 2)).ok)
	assert_true(p.execute(RideArea.ride_open(id)).ok)
	assert_true(p.execute(RideArea.stall_place("burger_stall", 23, 31, 0)).ok)
	assert_true(p.execute(RideArea.stall_place("soft_drink_stall", 25, 31, 0)).ok)
	assert_true(p.execute(ParkArea.take_loan(500000)).ok)
	assert_true(p.execute(ParkArea.start_campaign("park_ads", 2)).ok)
	assert_true(p.execute(ParkArea.start_campaign("ride_ads", 1, id)).ok)
	assert_true(p.execute(ParkArea.set_research(3)).ok)
	return p


func _days(p: Park, days: int) -> bool:
	for day: int in days:
		for i: int in SimClock.TICKS_PER_DAY:
			p.tick()
		if not p.finance.ledger_matches():
			fail("ledger and cash apart on day %d" % p.clock.day_count())
			return false
	return true


func test_every_system_runs_together() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = _full_park(lib)
	if not _days(p, 8):
		return
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p), "", true, true)), lib)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	var kinds: Dictionary = {}
	for e: Dictionary in p.events.drain():
		kinds[str(e["kind"])] = true
	assert_true(kinds.has("park.weather_changed"), "weather news")
	assert_true(kinds.has("park.research_done"), "40 points a day finish a 200 point item in 5 days")
	assert_true(p.finance.source_total("L32", 0, 1) < 0, "loan interest at the month end")
	assert_true(p.finance.source_total("L31", 0, 1) == -55000, "High research funding")
	assert_ne(p.rating.value, 500, "the rating moves")
	if not _days(p, 8) or not _days(q, 8):
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p), "the loaded park plays on the same")
	var r: Park = _full_park(lib)
	_days(r, 16)
	assert_eq(SaveStore.state_hash(r), SaveStore.state_hash(p), "same seed, same commands, same park")
	print("  full systems: guests %d, rating %d, weather %s %d C, cash %d, loan %d" % [p.guests.in_park,
		p.rating.value, p.weather.kind_name(), p.weather.temperature, p.finance.cash, p.finance.loan])
