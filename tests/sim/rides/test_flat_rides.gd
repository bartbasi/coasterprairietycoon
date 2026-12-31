# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Flat ride lifecycle, operation and numbers (DESIGN 9, ECONOMY 3 and 4,
## RATINGS 11 to 13).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _ledger_ok(p: Park) -> void:
	assert_eq(p.finance.ledger_sum(), p.finance.cash, "the ledger sums to cash")


func test_place_pays_books_and_sets_the_suggested_price() -> void:
	var p: Park = Fakes.park()
	var result: CommandResult = p.execute(RideArea.ride_place("carousel", 4, 4, 0))
	assert_true(result.ok, result.error)
	var r: Ride = p.rides.ride(int(result.data["id"]))
	assert_eq(p.finance.cash, 5000000 - 450000)
	assert_eq(p.finance.source_total("L20", r.id, 0), -450000)
	assert_eq(r.state, Ride.State.CLOSED)
	assert_eq(r.tiles.size(), 9)
	# E 1.60, new: E_app 1.76, F_ride $3.26, suggested $2.90 (ECONOMY 4.2, 4.5).
	assert_eq(p.rides.appeal(p, r), 176)
	assert_eq(p.rides.fair_price(p, r), 326)
	assert_eq(r.price, 290)
	assert_eq(r.name, "Carousel 1")
	assert_eq(result.inverse.size(), 1)
	_ledger_ok(p)


func test_rotation_swaps_the_footprint() -> void:
	var p: Park = Fakes.park()
	var r: Ride = p.rides.ride(int(p.execute(RideArea.ride_place("swinging_ship", 2, 2, 1)).data["id"]))
	assert_true(r.tiles.has(Vector2i(4, 8)), "3 wide and 7 deep when turned")
	assert_false(r.tiles.has(Vector2i(5, 2)))


func test_place_refusals() -> void:
	var p: Park = Fakes.park()
	p.world.set_owned_rect(Rect2i(20, 20, 12, 12), false)
	assert_eq(p.check(RideArea.ride_place("nope", 4, 4, 0)).error, "unknown_id")
	assert_eq(p.check(RideArea.ride_place("carousel", 4, 4, 7)).error, "bad_value")
	assert_eq(p.check(RideArea.ride_place("carousel", 30, 4, 0)).error, "off_map")
	assert_eq(p.check(RideArea.ride_place("carousel", 19, 19, 0)).error, "not_owned")
	p.world.set_corner(5, 5, 11)
	var uneven: CommandResult = p.check(RideArea.ride_place("carousel", 4, 4, 0))
	assert_eq(uneven.error, "not_level")
	assert_eq(uneven.data["tile"], [4, 4])
	p.world.set_corner(5, 5, 10)
	assert_true(p.execute(RideArea.ride_place("carousel", 4, 4, 0)).ok)
	var blocked: CommandResult = p.check(RideArea.ride_place("spinning_cups", 6, 6, 0))
	assert_eq(blocked.error, "blocked")
	assert_eq(int(blocked.data["blocker"]["kind"]), World.EL_RIDE)
	p.finance.add(p, "L33", -p.finance.cash + 1000)
	var poor: CommandResult = p.check(RideArea.ride_place("spinning_cups", 10, 4, 0))
	assert_eq(poor.error, "no_cash")
	assert_eq(poor.cost, 400000)
	_ledger_ok(p)


func test_check_changes_nothing() -> void:
	var p: Park = Fakes.park()
	var before: int = p.finance.cash
	assert_true(p.check(RideArea.ride_place("carousel", 4, 4, 0)).ok)
	assert_eq(p.finance.cash, before)
	assert_eq(p.rides.ids.size(), 0)


func test_scenario_list_limits_what_can_be_built() -> void:
	var p: Park = Fakes.park()
	p.scenario.def = ScenarioDef.new()
	p.scenario.def.available = PackedStringArray(["carousel"])
	assert_eq(p.check(RideArea.ride_place("spinning_cups", 4, 4, 0)).error, "not_available")
	assert_true(p.check(RideArea.ride_place("carousel", 4, 4, 0)).ok)


func test_undo_of_placing_refunds_everything_in_the_same_category() -> void:
	var p: Park = Fakes.park()
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 4, 4, 0))
	var undo: CommandResult = p.execute(placed.inverse[0])
	assert_true(undo.ok, undo.error)
	assert_eq(p.finance.cash, 5000000)
	assert_eq(int(p.finance.month_totals(0).get("L20", -1)), 0)
	assert_false(p.finance.month_totals(0).has("L16"), "an undo is not a demolition refund")
	assert_eq(p.rides.ids.size(), 0)
	assert_true(p.world.elements_at(Vector2i(5, 5)).is_empty(), "the tiles are free again")
	_ledger_ok(p)


func test_gates_cost_once_and_undo_back() -> void:
	var p: Park = Fakes.park()
	var id: int = int(p.execute(RideArea.ride_place("carousel", 4, 4, 0)).data["id"])
	assert_eq(p.check(RideArea.ride_gate(id, "entrance", 5, 8, 0)).error, "not_beside", "dir must point away")
	assert_eq(p.check(RideArea.ride_gate(id, "entrance", 5, 9, 2)).error, "not_beside", "must touch the ride")
	assert_eq(p.check(RideArea.ride_gate(id, "entrance", 5, 5, 2)).error, "blocked", "not on the ride")
	var placed: CommandResult = p.execute(RideArea.ride_gate(id, "entrance", 5, 7, 2))
	assert_true(placed.ok, placed.error)
	assert_eq(placed.cost, 15000)
	var moved: CommandResult = p.execute(RideArea.ride_gate(id, "entrance", 7, 5, 1))
	assert_eq(moved.cost, 0, "moving is free")
	assert_eq(moved.inverse[0]["x"], 5)
	assert_eq(p.check(RideArea.ride_gate(id, "exit", 7, 5, 1)).error, "blocked", "not on the entrance")
	p.execute(moved.inverse[0])
	assert_eq(p.rides.ride(id).entrance, Vector2i(5, 7))
	p.execute(placed.inverse[0])
	assert_eq(p.rides.ride(id).entrance, Vector2i(-1, -1))
	assert_eq(p.finance.cash, 5000000 - 450000)
	_ledger_ok(p)


func test_queue_line_is_found_from_the_entrance_outward() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var links: Dictionary = p.rides.find_links(p, r)
	var line: PackedInt32Array = links["queue"]
	assert_eq(line.size(), 3)
	assert_eq(p.world.paths.node(line[0]).tile, Vector2i(11, 14))
	assert_eq(p.world.paths.node(int(links["join"])).tile, Vector2i(11, 16))
	assert_eq(p.world.paths.node(int(links["exit"])).tile, Vector2i(14, 11))
	assert_eq(p.rides.queue_capacity(r), 18)
	# A path edit refreshes the stored links on the next tick.
	var extra: PackedInt32Array = Fakes.lay(p, [Vector2i(10, 16)], PathNode.KIND_QUEUE)
	p.tick()
	assert_eq(r.queue_nodes.size(), 3, "a queue piece off the side of the end piece is not in line")
	assert_true(extra.size() == 1)


func test_entrance_straight_onto_a_path_is_a_queue_of_length_zero() -> void:
	var p: Park = Fakes.park()
	var id: int = int(p.execute(RideArea.ride_place("carousel", 4, 4, 0)).data["id"])
	Fakes.lay(p, [Vector2i(5, 8), Vector2i(6, 8), Vector2i(7, 8), Vector2i(8, 8), Vector2i(8, 7)], PathNode.KIND_PATH)
	p.execute(RideArea.ride_gate(id, "entrance", 5, 7, 2))
	p.execute(RideArea.ride_gate(id, "exit", 6, 7, 2))
	var r: Ride = p.rides.ride(id)
	assert_eq(p.check(RideArea.ride_open(id)).error, "", "opens")
	p.execute(RideArea.ride_open(id))
	assert_true(r.queue_nodes.is_empty())
	assert_eq(p.world.paths.node(r.join_node).tile, Vector2i(5, 8))
	assert_eq(p.rides.queue_capacity(r), 6)


func test_open_refusals() -> void:
	var p: Park = Fakes.park()
	var id: int = int(p.execute(RideArea.ride_place("carousel", 10, 10, 0)).data["id"])
	assert_eq(p.check(RideArea.ride_open(id)).error, "no_entrance")
	p.execute(RideArea.ride_gate(id, "entrance", 11, 13, 2))
	assert_eq(p.check(RideArea.ride_open(id)).error, "no_exit")
	p.execute(RideArea.ride_gate(id, "exit", 13, 11, 1))
	assert_eq(p.check(RideArea.ride_open(id)).error, "entrance_not_connected")
	Fakes.lay(p, [Vector2i(11, 14), Vector2i(11, 15)], PathNode.KIND_QUEUE)
	assert_eq(p.check(RideArea.ride_open(id)).error, "entrance_not_connected", "a dead end queue")
	Fakes.lay(p, [Vector2i(11, 16)], PathNode.KIND_PATH)
	assert_eq(p.check(RideArea.ride_open(id)).error, "exit_not_connected")
	Fakes.lay(p, [Vector2i(14, 11)], PathNode.KIND_PATH)
	assert_true(p.check(RideArea.ride_open(id)).ok)
	p.execute(RideArea.ride_open(id))
	assert_eq(p.check(RideArea.ride_open(id)).error, "already_open")
	assert_true(bool(p.check(RideArea.ride_demolish(id)).data["waits"]), "an open ride closes and waits (DESIGN 9.13)")
	assert_eq(p.check(RideArea.ride_demolish(id, true)).error, "not_closed", "undo never waits")
	assert_eq(p.check(RideArea.ride_gate(id, "exit", 13, 12, 1)).error, "not_closed")


func test_capacity_matches_the_roster() -> void:
	var p: Park = Fakes.park()
	var carousel: Ride = p.rides.ride(int(p.execute(RideArea.ride_place("carousel", 2, 2, 0)).data["id"]))
	var cups: Ride = p.rides.ride(int(p.execute(RideArea.ride_place("spinning_cups", 6, 2, 0)).data["id"]))
	var ship: Ride = p.rides.ride(int(p.execute(RideArea.ride_place("swinging_ship", 10, 2, 0)).data["id"]))
	# DESIGN 9.6 and ROSTER 3, 4: 480 x seats / cycle.
	assert_eq(p.rides.capacity_per_month(p, carousel), 144)
	assert_eq(p.rides.capacity_per_month(p, cups), 115)
	assert_eq(p.rides.capacity_per_month(p, ship), 128)
	# A longer run makes a longer cycle: 100 s - 60 + 120 = 160 s.
	p.execute(RideArea.ride_set(carousel.id, "duration_s", 120))
	assert_eq(p.rides.capacity_per_month(p, carousel), 90)
	# Wait: ceil((queue + 1) / seats) x interval.
	assert_eq(p.rides.expected_wait(p, cups), 100)
	carousel.queue = PackedInt32Array(range(1, 31))
	assert_eq(p.rides.expected_wait(p, carousel), 320)


func test_guest_slots_follow_the_table_and_three_quarters_capacity() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	assert_eq(p.rides.guest_slots(p, r), 0, "closed rides add nothing")
	p.execute(RideArea.ride_open(r.id))
	# min(40 + 8 x 1.60 = 52, 144 x 3 / 4) = 52, x 1.3 while under 3 months.
	assert_eq(p.rides.guest_slots(p, r), 67)
	p.clock.tick = r.opened_tick + 3 * SimClock.TICKS_PER_MONTH
	assert_eq(p.rides.guest_slots(p, r), 52)
	# Three quarters of the capacity since the tuning of 2026-12-24 (7.4):
	# 46 riders a month give 34 (was 23 at half).
	assert_eq(RideMath.slots("coaster", 350, 46, false), 34)
	# E 5.50, 115 a month: 86 (was 57).
	assert_eq(RideMath.slots("coaster", 550, 115, false), 86)
	# 128 a month: 96, so the table's 82 holds.
	assert_eq(RideMath.slots("thrill", 400, 128, false), 82)


func test_flat_ratings_and_why_lines() -> void:
	var p: Park = Fakes.park()
	var ship: Ride = p.rides.ride(int(p.execute(RideArea.ride_place("swinging_ship", 2, 2, 0)).data["id"]))
	assert_eq([ship.excitement, ship.intensity, ship.nausea], [400, 460, 360])
	# RATINGS 15: power 5, E_def 4.00 at the default duration gives 4.64.
	p.execute(RideArea.ride_set(ship.id, "power", 5))
	assert_eq(ship.excitement, 464)
	assert_eq(ship.intensity, 570)
	# Twice the default duration: m_dur = 0.85 + 0.15 x min(2, 2) = 1.15.
	p.execute(RideArea.ride_set(ship.id, "power", 3))
	p.execute(RideArea.ride_set(ship.id, "duration_s", 150))
	assert_eq(ship.excitement, RideMath.round_half_up(400.0 * (0.85 + 0.15 * 150.0 / 90.0)))
	assert_eq(RideMath.warning_lines(1000, 800), PackedStringArray(["Too intense for any guest", "Most guests would feel sick"]))
	assert_eq(RideMath.warning_lines(900, 600), PackedStringArray(["Only daredevils will ride this", "Many guests would feel sick"]))
	# RATINGS 11 and 14.1.
	assert_eq(RideMath.suits_percent(681, 341), 53)
	assert_eq(RideMath.suits_percent(319, 143), 95)
	assert_eq(RideMath.suits_percent(1500, 903), 0)


func test_appeal_and_fair_prices() -> void:
	# RATINGS 15: E 6.00 at 30 months is 5.40 before weather.
	assert_eq(RideMath.appeal(600, 30), 540)
	assert_eq(RideMath.appeal(-1, 0), -1)
	# ECONOMY 4.2 table.
	assert_eq(RideMath.fair_ride_price(150, "rides"), 290)
	assert_eq(RideMath.fair_ride_price(500, "rides"), 780)
	assert_eq(RideMath.fair_ride_price(900, "both"), 670)
	# ECONOMY 4.5: the new carousel in a "Both" park starts at $1.40.
	var p: Park = Fakes.park()
	p.finance.admission = "both"
	var r: Ride = p.rides.ride(int(p.execute(RideArea.ride_place("carousel", 2, 2, 0)).data["id"]))
	assert_eq(p.rides.fair_price(p, r), 163)
	assert_eq(r.price, 140)
	# ECONOMY 4.3: an empty "Both" park is worth $5.00, fee $4.50.
	p.rides.entry_value = p.rides.compute_entry_value(p)
	assert_eq(p.rides.entry_value, 500)
	assert_eq(ParkArea.suggested_fee(p), 450)


func test_a_full_cycle_boards_runs_and_unloads() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	var opened: int = p.clock.tick
	assert_eq(r.state, Ride.State.OPEN)
	var people: PackedInt32Array = fake.make(20)
	for id: int in people:
		p.rides.join_queue(p, r, id)
	assert_eq(r.queue.size(), 18, "fills the 18 places of three queue tiles")
	assert_false(p.rides.join_queue(p, r, people[19]))
	p.tick()
	assert_eq(r.rider_count(), 18)
	assert_eq(p.finance.source_total("L11", r.id, 0), 18 * 290)
	# Half full, so it leaves when the 10 s minimum wait is over.
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.RUNNING, 2000)
	assert_eq(r.phase_start - opened, 200)
	assert_eq(r.phase_end - r.phase_start, 80 + 60 * 20, "4 s of restraints and a 60 s run")
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.UNLOADING, 3000)
	assert_eq(r.condition, 98)
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.LOADING, 200)
	assert_eq((fake.alighted as PackedInt32Array).size(), 18)
	assert_eq(r.riders_total, 18)
	assert_eq(r.riders_this_month, 18)
	assert_eq(r.rider_count(), 0)
	_ledger_ok(p)


func test_max_wait_sends_a_lone_rider() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	var opened: int = p.clock.tick
	p.rides.join_queue(p, r, (fake.make(1) as PackedInt32Array)[0])
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.RUNNING, 2000)
	assert_eq(r.phase_start - opened, 40 * 20, "the 40 s maximum wait")


func test_closing_sends_the_line_away_and_riders_finish() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	var people: PackedInt32Array = fake.make(18)
	for id: int in people:
		p.rides.join_queue(p, r, id)
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.RUNNING, 2000)
	r.queue = PackedInt32Array([people[0]])
	p.execute(RideArea.ride_close(r.id))
	assert_eq(r.state, Ride.State.CLOSED)
	assert_eq((fake.dismissed as PackedInt32Array).size(), 1)
	assert_false(p.rides.join_queue(p, r, people[1]))
	Fakes.run_until(p, func() -> bool: return r.phase == Ride.Phase.IDLE, 3000)
	assert_eq(r.rider_count(), 0)
	assert_eq((fake.alighted as PackedInt32Array).size(), 18)


func test_breakdown_repair_and_inspection() -> void:
	var p: Park = Fakes.park()
	# No first month without breakdowns here (DESIGN 9.9).
	p.defs.balance["breakdown_grace_days"] = 0
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	r.def.reliability = 0
	r.def.breakdowns = PackedStringArray(["B2"])
	p.execute(RideArea.ride_open(r.id))
	p.rides.join_queue(p, r, (fake.make(1) as PackedInt32Array)[0])
	p.events.drain()
	Fakes.run_until(p, func() -> bool: return r.state == Ride.State.BROKEN, 3000)
	assert_eq(r.breakdown, "B2")
	assert_eq(r.breakdowns_this_year, 1)
	assert_eq(p.rides.rides_needing_repair(), PackedInt32Array([r.id]))
	assert_eq(p.rides.repair_seconds(r), 15)
	var kinds: PackedStringArray = PackedStringArray()
	for e: Dictionary in p.events.drain():
		kinds.append(str(e["kind"]))
	assert_true(kinds.has("ride.broke"))
	assert_eq(p.rides.guest_slots(p, r), 67, "still counts while broken")
	assert_false(p.rides.join_queue(p, r, (fake.make(1) as PackedInt32Array)[0]), "no new guests while broken")
	p.rides.finish_repair(p, r)
	assert_eq(r.state, Ride.State.OPEN)
	assert_eq(r.condition, 85, "no mechanic on record counts as level 1")
	assert_eq(r.breakdown, "")
	# Inspections fall due after the interval and put the condition back.
	assert_false(p.rides.is_inspection_due(p, r))
	p.clock.tick += 4 * SimClock.TICKS_PER_DAY
	assert_true(p.rides.is_inspection_due(p, r))
	assert_eq(p.rides.rides_due_inspection(p), PackedInt32Array([r.id]))
	p.rides.finish_inspection(p, r)
	assert_eq(r.condition, 100)
	assert_false(p.rides.is_inspection_due(p, r))


func test_breakdown_chance_and_reliability() -> void:
	# DESIGN 9.9: R 95, C 100: 5% x 0.3 = 1.5% per cycle.
	assert_eq(RideMath.breakdown_chance(95, 100, 1), 15000)
	assert_eq(RideMath.breakdown_chance(95, 50, 1), 50000)
	assert_eq(RideMath.breakdown_chance(95, 50, 2), 25000)
	assert_eq(RideMath.reliability(97, 1), 96)
	assert_eq(RideMath.reliability(97, 200), 89)


func test_demolish_refunds() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	assert_eq(r.paid, 450000 + 15000 + 10000)
	var never: CommandResult = p.check(RideArea.ride_demolish(r.id))
	assert_eq(never.refund, 475000, "never opened: everything back")
	p.execute(RideArea.ride_open(r.id))
	p.execute(RideArea.ride_close(r.id))
	assert_eq(p.check(RideArea.ride_demolish(r.id)).refund, 237500, "opened once: half back")
	var cash: int = p.finance.cash
	assert_true(p.execute(RideArea.ride_demolish(r.id)).ok)
	assert_eq(p.finance.cash, cash + 237500)
	assert_eq(p.finance.source_total("L16", r.id, 0), 237500)
	assert_eq(p.rides.ride(r.id), null)
	_ledger_ok(p)


func test_undo_refused_after_taking_money() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	r.riders_total = 1
	assert_eq(p.check(RideArea.ride_demolish(r.id, true)).error, "undo_blocked")


func test_settings_refusals() -> void:
	var p: Park = Fakes.park()
	var id: int = int(p.execute(RideArea.ride_place("carousel", 2, 2, 0)).data["id"])
	assert_eq(p.check(RideArea.ride_set(id, "speed", 3)).error, "bad_key")
	assert_eq(p.check(RideArea.ride_set(id, "price", 45)).error, "bad_value")
	assert_eq(p.check(RideArea.ride_set(id, "price", 4010)).error, "bad_value")
	assert_eq(p.check(RideArea.ride_set(id, "duration_s", 30)).error, "bad_value")
	# A timed ride takes power 2 to 4 as its program (FEATURES F2), not 5.
	assert_eq(p.check(RideArea.ride_set(id, "power", 5)).error, "bad_value", "the carousel has no power mode")
	assert_eq(p.check(RideArea.ride_set(id, "inspect_days", 3)).error, "bad_value")
	assert_eq(p.check(RideArea.ride_set(id, "max_wait_s", 5)).error, "bad_value")
	assert_eq(p.check(RideArea.ride_set(id, "laps", 2)).error, "bad_key")
	assert_eq(p.check({"type": "ride_set", "ride": id, "key": "price", "value": 2.5}).error, "bad_value")
	assert_true(p.execute(RideArea.ride_set(id, "price", 350)).ok)
	assert_true(p.rides.ride(id).price_set_by_player)
	assert_true(p.execute(RideArea.ride_set(id, "max_wait_s", 0)).ok)
	assert_eq(p.check(RideArea.ride_rename(id, "   ")).error, "bad_name")
	assert_true(p.execute(RideArea.ride_rename(id, " Horses ")).ok)
	assert_eq(p.rides.ride(id).name, "Horses")
	p.finance.admission = "entrance"
	assert_eq(p.check(RideArea.ride_set(id, "price", 100)).error, "price_fixed")
	assert_eq(p.check(RideArea.ride_open(999)).error, "unknown_id")
	assert_eq(p.check({"type": "ride_open", "ride": "1"}).error, "unknown_id")


func test_running_costs_total_the_monthly_amount() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	p.execute(RideArea.ride_open(r.id))
	for day: int in SimClock.DAYS_PER_MONTH:
		p.clock.tick = (day + 1) * SimClock.TICKS_PER_DAY - 1
		p.rides.end_day(p)
	assert_eq(p.finance.source_total("L25", r.id, 0), -3000)
	_ledger_ok(p)


func test_save_round_trip() -> void:
	var p: Park = Fakes.park()
	var r: Ride = Fakes.connected_carousel(p)
	var fake: Variant = p.guests
	p.execute(RideArea.ride_open(r.id))
	for id: int in fake.make(5):
		p.rides.join_queue(p, r, id)
	for i: int in 300:
		p.tick()
	var saved: Dictionary = p.rides.to_dict()
	var text: String = JSON.stringify(saved, "", true, true)
	var copy: RideStore = RideStore.new()
	var parsed: Variant = JSON.parse_string(text)
	assert_true(copy.from_dict(p, parsed))
	# As the park loader does once every part is read (SaveStore).
	copy.relink(p)
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text)
	assert_eq(copy.ride(r.id).riders, r.riders)
	# Tampered values fall back, are skipped or refuse.
	var bad: Dictionary = parsed
	(bad["rides"][0] as Dictionary)["queue"] = [1.5]
	assert_true(copy.from_dict(p, bad))
	assert_eq(copy.ids.size(), 1, "a ride with a broken queue entry is kept")
	assert_eq(copy.ride(r.id).queue.size(), 0, "the bad entry is skipped")
	assert_false(copy.from_dict(p, {"rides": ["x"]}))
