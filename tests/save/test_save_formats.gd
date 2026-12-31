# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every older save format in tests/save/fixtures/ keeps loading
## (ARCHITECTURE 11), with the systems it did not have off or at defaults.

const SLOT: String = "test_format_old"


func after_each() -> void:
	SaveStore.delete_park(SLOT)


func _load_fixture(file_name: String) -> Park:
	var text: String = FileAccess.get_file_as_string("res://tests/save/fixtures/" + file_name)
	assert_true(text.length() > 100, "fixture is there")
	SaveStore.make_dirs()
	var f: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join(SLOT + ".json"), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	return SaveStore.load_park(SLOT, DefLoader.new().load_all())


func test_format_1_loads_with_the_new_systems_off() -> void:
	var p: Park = _load_fixture("format_1_slice.json")
	assert_not_null(p, SaveStore.last_error)
	if p == null:
		return
	assert_eq(p.clock.tick, 3000)
	assert_eq(p.scenario.def.id, "clover_meadow_slice")
	assert_false(p.weather.is_on(), "no weather in a format 1 park")
	assert_eq(p.weather.temperature, 20)
	assert_eq(p.finance.loan, 0)
	assert_true(p.finance.ledger_matches())
	for i: int in SimClock.TICKS_PER_MONTH:
		p.tick()
	assert_true(p.finance.ledger_matches(), "plays on")
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(SLOT + ".json")))
	assert_eq(int(meta["format"]), SaveStore.FORMAT, "saved again in the new format")


func test_migrate_refuses_unknown_formats() -> void:
	assert_true(SaveStore.migrate({"format": 0}, 0).is_empty())
	assert_true(SaveStore.migrate({"format": 99}, 99).is_empty())
	assert_eq(int(SaveStore.migrate({"format": 1}, 1)["format"]), SaveStore.FORMAT)


func test_format_2_loads_with_every_item_working_and_no_vandalism() -> void:
	var p: Park = _load_fixture("format_2_slice.json")
	assert_not_null(p, SaveStore.last_error)
	if p == null:
		return
	assert_eq(p.clock.tick, 6000)
	assert_eq(p.scenario.def.id, "clover_meadow_slice")
	assert_true(p.weather.is_on(), "format 2 kept its weather")
	assert_false(p.staff.vandalism, "no vandalism in a format 2 park")
	assert_eq(p.world.broken_count(), 0)
	assert_eq(p.staff.ids.size(), 2)
	var items: int = 0
	for id: int in p.world.paths.ids:
		for edge: int in 4:
			if p.world.paths.node(id).items[edge] != "":
				items += 1
				assert_true(p.world.item_works(id, edge))
	assert_eq(items, 2, "the bench and the bin")
	assert_eq(p.check(StaffArea.staff_hire("security")).error, "not_available")
	assert_true(p.finance.ledger_matches())
	for i: int in SimClock.TICKS_PER_MONTH:
		p.tick()
	assert_true(p.finance.ledger_matches(), "plays on")
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(SLOT + ".json")))
	assert_eq(int(meta["format"]), SaveStore.FORMAT, "saved again in the new format")
	assert_eq(int(SaveStore.migrate({"format": 2}, 2)["format"]), SaveStore.FORMAT)


func test_format_3_loads_with_no_zones_every_duty_and_empty_history() -> void:
	var p: Park = _load_fixture("format_3_slice.json")
	assert_not_null(p, SaveStore.last_error)
	if p == null:
		return
	assert_eq(p.clock.tick, 6000)
	assert_true(p.staff.vandalism, "kept its vandalism switch")
	assert_true(p.world.item_broken(13, 3), "kept its broken bin")
	assert_eq(p.staff.ids.size(), 3)
	for id: int in p.staff.ids:
		var m: StaffMember = p.staff.member(id)
		assert_true(m.zone.is_empty(), "the whole park")
		assert_eq(m.duties, StaffStore.ALL_DUTIES)
		assert_eq(m.level, 1)
	assert_true(p.staff.deterred(p.staff.member(3).cover), "the guard's square came back")
	for id: int in p.stalls.ids:
		assert_eq(p.stalls.stall(id).built_tick, 0)
	assert_eq(p.history.month_count(), 0)
	assert_eq(p.history.day_count(), 0)
	for i: int in SimClock.TICKS_PER_MONTH:
		p.tick()
	assert_true(p.finance.ledger_matches(), "plays on")
	assert_eq(p.history.day_count(), SimClock.TICKS_PER_MONTH / SimClock.TICKS_PER_DAY, "history fills from the load on")
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(SLOT + ".json")))
	assert_eq(int(meta["format"]), SaveStore.FORMAT, "saved again in the new format")
	assert_eq(int(SaveStore.migrate({"format": 3}, 3)["format"]), SaveStore.FORMAT)


## The beta builds (format 4, commit 3776e7d): a busy Clover Meadow made by
## that build, four light cycles in, with seven rides open, the looping
## coaster, boats, six staff, a loan, the VIP in the park and the fireworks
## show running. What a player would look for must be there, and it must
## play on for a month.
func test_format_4_beta_park_keeps_everything_a_player_would_miss() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/save/fixtures/format_4_busy.json"))
	assert_eq(int(raw["format"]), 4)
	var p: Park = _load_fixture("format_4_busy.json")
	assert_not_null(p, SaveStore.last_error)
	if p == null:
		return
	assert_eq(p.clock.tick, 55600)
	assert_eq(p.scenario.def.id, "clover_meadow_slice")
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "still playing")
	assert_eq(str(p.scenario.def.objective.get("kind", "")), "guests", "the goal is there")
	# Money.
	assert_eq(p.finance.cash, int(raw["finance"]["cash"]))
	assert_eq(p.finance.loan, 1000000, "the loan")
	assert_true(p.finance.ledger_matches())
	# Rides, the coaster and its train.
	assert_eq(p.rides.ids.size(), 7)
	var coaster: Ride = null
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		assert_eq(r.state, Ride.State.OPEN, "%s open" % r.name)
		if r.is_tracked():
			coaster = r
	assert_not_null(coaster, "the coaster")
	if coaster != null:
		assert_eq(coaster.track.trains.size(), 1, "its train")
		assert_true(coaster.track.is_circuit_complete())
		assert_true(coaster.excitement > 0, "its ratings")
	# Guests, staff, research, the VIP and the show.
	assert_eq(p.guests.in_park, 267)
	assert_eq(p.guests.ids.size(), (raw["guests"]["guests"] as Array).size())
	for id: int in p.guests.ids:
		assert_eq(p.guests.guest(id).group_id, 0, "format 4 guests came alone")
	assert_eq(p.staff.ids.size(), 6)
	assert_eq(p.research.funding, int(raw["research"]["funding"]))
	assert_eq(p.research.points, int(raw["research"]["points"]))
	assert_eq(p.vip.phase, VipVisit.Phase.VISITING, "the VIP is still in the park")
	assert_eq(p.day_night.fireworks.run_slot, 1, "the show goes on")
	assert_eq(Underground.first_below(p), Vector2i(-1, -1), "nothing underground")
	# A month of play.
	var cash_before: int = p.finance.cash
	for i: int in SimClock.TICKS_PER_MONTH:
		p.tick()
		p.events.drain()
	assert_true(p.finance.ledger_matches(), "plays on")
	assert_true(p.guests.in_park > 100, "guests stay: %d" % p.guests.in_park)
	assert_ne(p.finance.cash, cash_before, "money moves")
	var open: int = 0
	for id: int in p.rides.ids:
		open += 1 if p.rides.ride(id).state == Ride.State.OPEN else 0
	assert_true(open >= 5, "rides keep running: %d open" % open)
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var again: Park = SaveStore.load_park(SLOT, p.defs)
	assert_not_null(again, SaveStore.last_error)
	if again != null:
		assert_eq(SaveStore.state_hash(again), SaveStore.state_hash(p), "saved again in format 5 and loaded")
	assert_eq(int(SaveStore.migrate({"format": 4}, 4)["format"]), SaveStore.FORMAT)


## Format 5 as an earlier build wrote it on 2026-12-23 (commit 22f2f30). The
## fixture is the busy park (tests/sim/busy_park.gd) with guest groups, made
## by that build: a hill with a path tunnel into it, a burger stall and a
## restroom dug in beside the tunnel, an entertainer, the coaster, boats and
## the fireworks show, played to tick 40800, with the rules block that build
## writes. What a player would look for must be there, and it must play on
## for a month.
func test_format_5_phone_park_keeps_everything_a_player_would_miss() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/save/fixtures/format_5_busy.json"))
	assert_eq(int(raw["format"]), 5)
	assert_true((raw["scenario"] as Dictionary).get("rules") is Dictionary, "that build writes the rules block")
	var p: Park = _load_fixture("format_5_busy.json")
	assert_not_null(p, SaveStore.last_error)
	if p == null:
		return
	assert_eq(p.clock.tick, 40800)
	assert_eq(p.scenario.def.id, "clover_meadow_slice")
	assert_eq(p.scenario.outcome, ScenarioState.Outcome.PLAYING, "still playing")
	assert_eq(JSON.stringify(SaveCodec.whole_numbers(p.scenario.def.objective)),
		JSON.stringify(SaveCodec.whole_numbers(raw["scenario"]["rules"]["objective"])), "the goal it started with")
	assert_true(p.scenario.def.groups, "groups stay on")
	assert_true(p.world.underground, "underground building stays on")
	# Money.
	assert_eq(p.finance.cash, int(raw["finance"]["cash"]))
	assert_eq(p.finance.loan, int(raw["finance"]["loan"]))
	assert_true(p.finance.ledger_matches())
	# Rides, the coaster and its train.
	assert_eq(p.rides.ids.size(), 6)
	var coaster: Ride = null
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		assert_eq(r.state, Ride.State.OPEN, "%s open" % r.name)
		if r.is_tracked():
			coaster = r
	assert_not_null(coaster, "the coaster")
	if coaster != null:
		assert_eq(coaster.track.trains.size(), 1, "its train")
		assert_true(coaster.track.is_circuit_complete())
		assert_true(coaster.excitement > 0, "its ratings")
	# Guests in groups, staff, the tunnel and the stalls dug in beside it.
	assert_eq(p.guests.in_park, 194)
	assert_eq(p.guests.ids.size(), (raw["guests"]["guests"] as Array).size())
	var grouped: int = 0
	for id: int in p.guests.ids:
		grouped += 1 if p.guests.guest(id).group_id != 0 else 0
	assert_eq(grouped, 158, "the groups are kept")
	assert_eq(p.staff.ids.size(), 8)
	var entertainers: int = 0
	for id: int in p.staff.ids:
		var m: StaffMember = p.staff.member(id)
		if m.kind == "entertainer":
			entertainers += 1
			assert_eq(m.costume, StaffStore.PLAIN_COSTUME, "no costume saved yet: the plain bear")
	assert_eq(entertainers, 1)
	assert_eq(p.stalls.ids.size(), 6)
	var dug: int = 0
	for id: int in p.stalls.ids:
		var s: Stall = p.stalls.stall(id)
		assert_ne(s.node, 0, "%s reaches its path" % s.name)
		if Underground.stall_below(p.world, s):
			dug += 1
	assert_eq(dug, 2, "the burger stall and the restroom stay below ground")
	var tunnel: Array[PathNode] = p.world.paths.nodes_at(Vector2i(31, 36))
	assert_eq(tunnel.size(), 1)
	if tunnel.size() == 1:
		assert_true(p.services.tunnel_node(tunnel[0].id), "the tunnel is a tunnel")
	assert_eq(p.research.funding, int(raw["research"]["funding"]))
	assert_eq(p.research.points, int(raw["research"]["points"]))
	# A month of play.
	var cash_before: int = p.finance.cash
	for i: int in SimClock.TICKS_PER_MONTH:
		p.tick()
		p.events.drain()
	assert_true(p.finance.ledger_matches(), "plays on")
	assert_true(p.guests.in_park > 100, "guests stay: %d" % p.guests.in_park)
	assert_ne(p.finance.cash, cash_before, "money moves")
	var open: int = 0
	for id: int in p.rides.ids:
		open += 1 if p.rides.ride(id).state == Ride.State.OPEN else 0
	assert_true(open >= 4, "rides keep running: %d open" % open)
	assert_true(p.world.underground)
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var again: Park = SaveStore.load_park(SLOT, p.defs)
	assert_not_null(again, SaveStore.last_error)
	if again != null:
		assert_eq(SaveStore.state_hash(again), SaveStore.state_hash(p), "saved again and loaded")


## Saves from before the monthly gate count ("arrived") keep their graphs and
## start that one series empty; it fills from the next month end on.
func test_saves_before_arrived_keep_their_months_and_start_it_empty() -> void:
	for file_name: String in ["format_4_busy.json", "format_5_busy.json"]:
		var p: Park = _load_fixture(file_name)
		assert_not_null(p, "%s: %s" % [file_name, SaveStore.last_error])
		if p == null:
			continue
		var months: int = p.history.month_count()
		assert_true(months > 0, "%s: its months kept" % file_name)
		assert_true(p.history.monthly("arrived").is_empty(), "%s: no made up counts" % file_name)
		while not p.clock.ends_month():
			p.tick()
		p.tick()
		assert_eq(p.history.month_count(), months + 1, file_name)
		assert_eq(p.history.monthly("arrived"), PackedInt64Array([p.guests.arrivals_last_month]), "%s: the first count" % file_name)
		var again: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(p), p.defs)
		assert_not_null(again, SaveStore.last_error)
		if again != null:
			assert_eq(again.history.monthly("arrived"), p.history.monthly("arrived"), "%s: kept through a save" % file_name)
			assert_eq(SaveStore.state_hash(again), SaveStore.state_hash(p), file_name)
