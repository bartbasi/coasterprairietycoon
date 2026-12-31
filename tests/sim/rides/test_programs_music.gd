# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Flat ride programs (FEATURES F2: power 2, 3, 4 on timed rides too, and
## the wear factor) and ride and stall music (FEATURES F3: the setting, the
## running cost, save and load).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _carousel(p: Park) -> Ride:
	var result: CommandResult = p.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(result.ok, result.error)
	return p.rides.ride(int(result.data.get("id", 0)))


func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), p.defs)
	assert_not_null(q, SaveStore.last_error)
	return q


# Programs ----------------------------------------------------------------------

func test_a_timed_ride_takes_the_three_programs() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _carousel(p)
	assert_eq(r.power, 3)
	assert_eq(r.program(), 1, "Normal")
	var normal: Array = [r.excitement, r.intensity, r.nausea]
	assert_eq(normal, [160, 40, 20], "Normal leaves the ratings as before")
	assert_true(p.execute(RideArea.ride_set(r.id, "power", 4)).ok)
	assert_eq(r.program(), 2, "Wild")
	# E 1.60 × 1.08 = 1.728, I 0.40 × 1.12 = 0.448, N 0.20 × 1.12 = 0.224.
	assert_eq([r.excitement, r.intensity, r.nausea], [173, 45, 22], "shown at once")
	assert_true(p.execute(RideArea.ride_set(r.id, "power", 2)).ok)
	assert_eq(r.program(), 0, "Mild")
	# E 1.60 × 0.92 = 1.472, I 0.40 × 0.88 = 0.352, N 0.20 × 0.88 = 0.176.
	assert_eq([r.excitement, r.intensity, r.nausea], [147, 35, 18])
	assert_eq(p.check(RideArea.ride_set(r.id, "power", 5)).error, "bad_value", "5 is for Power rides")
	assert_eq(p.check(RideArea.ride_set(r.id, "power", 1)).error, "bad_value")
	assert_true(p.execute(RideArea.ride_set(r.id, "power", 3)).ok)
	assert_eq([r.excitement, r.intensity, r.nausea], normal, "back to Normal is exactly as before")


func test_power_rides_keep_their_slider() -> void:
	var p: Park = Fakes.park()
	var id: int = int(p.execute(RideArea.ride_place("spinning_cups", 10, 10, 0)).data["id"])
	var r: Ride = p.rides.ride(id)
	for v: int in [1, 2, 3, 4, 5]:
		assert_true(p.execute(RideArea.ride_set(id, "power", v)).ok, "power %d" % v)
	assert_eq(r.program(), -1, "strength 5 is no program")
	assert_eq(p.check(RideArea.ride_set(id, "power", 6)).error, "bad_value")
	assert_eq(p.check(RideArea.ride_set(id, "power", 0)).error, "bad_value")


func test_other_rides_have_no_programs() -> void:
	var p: Park = Fakes.park()
	p.defs.rides["maze"] = Fakes.flat_def("maze", "gentle", 100, 10, 0, 20, 100, "walkthrough", 0, 0, 0, 100000, 1000, Vector2i(3, 3))
	var id: int = int(p.execute(RideArea.ride_place("maze", 10, 10, 0)).data["id"])
	assert_eq(p.check(RideArea.ride_set(id, "power", 3)).error, "bad_key")
	assert_eq(p.rides.ride(id).program(), -1)


func test_wear_follows_the_program() -> void:
	assert_eq(RideMath.flat_wear(4, 3), 4, "Normal is the definition's wear")
	assert_eq(RideMath.flat_wear(10, 4), 11, "Wild × 1.15")
	assert_eq(RideMath.flat_wear(10, 2), 8, "Mild × 0.85, rounded down")
	assert_eq(RideMath.flat_wear(10, 5), 13, "power 5 × 1.30")
	assert_eq(RideMath.flat_wear(10, 1), 7, "power 1 × 0.70")
	assert_eq(RideMath.flat_wear(0, 4, 7), 0, "a ride that wears nothing still does not")
	assert_eq(RideMath.flat_wear(4, 3, 9), 4, "Normal is the same on every run")


func test_wild_and_mild_wear_is_spread_exactly_over_the_runs() -> void:
	var wild: int = 0
	var mild: int = 0
	var normal: int = 0
	for n: int in 20:
		wild += RideMath.flat_wear(2, 4, n)
		mild += RideMath.flat_wear(1, 2, n)
		normal += RideMath.flat_wear(2, 3, n)
	assert_eq(wild, 46, "Wild at wear 2: 20 runs lose 46, not 40")
	assert_eq(mild, 17, "Mild at wear 1: 20 runs lose 17")
	assert_eq(normal, 40, "Normal stays exactly the wear")
	var total: int = 0
	for n: int in 7:
		total += RideMath.flat_wear(10, 4, n)
	assert_eq(total, 7 * 1150 / 100, "the total after n runs is n × w × 1.15 rounded down")


func test_a_wild_cycle_wears_more() -> void:
	var worn: Array[int] = []
	for power: int in [3, 4]:
		var p: Park = Fakes.park()
		p.defs.rides["carousel"].wear = 10
		p.defs.rides["carousel"].reliability = 100
		var r: Ride = Fakes.connected_carousel(p)
		assert_true(p.execute(RideArea.ride_set(r.id, "power", power)).ok)
		assert_true(p.execute(RideArea.ride_open(r.id)).ok)
		var fake: Variant = p.guests
		for g: int in fake.make(5):
			p.rides.join_queue(p, r, g)
		Fakes.run_until(p, func() -> bool: return r.cycles_total >= 1, 20000)
		assert_eq(r.cycles_total, 1)
		worn.append(100 - r.condition)
	assert_eq(worn, [10, 11])


func test_a_saved_timed_ride_keeps_its_program_and_a_bad_one_is_normal() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _carousel(p)
	assert_true(p.execute(RideArea.ride_set(r.id, "power", 4)).ok)
	var q: Park = _reload(p)
	assert_eq(q.rides.ride(r.id).power, 4)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	data["rides"]["rides"][0]["power"] = 5
	q = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(q.rides.ride(r.id).power, 3, "power 5 on a timed ride loads as Normal")


# Music -------------------------------------------------------------------------

func test_ride_music_setting_and_cost() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _carousel(p)
	assert_eq(r.music, -1, "none by default")
	var cost: int = p.rides.monthly_cost(r)
	assert_true(p.execute(RideArea.ride_set(r.id, "music", 0)).ok)
	assert_eq(r.music, 0)
	assert_eq(p.rides.monthly_cost(r), cost + 500, "$5 a month while a tune plays")
	assert_true(p.execute(RideArea.ride_set(r.id, "music", RideStore.MUSIC_TUNES - 1)).ok)
	assert_eq(p.check(RideArea.ride_set(r.id, "music", RideStore.MUSIC_TUNES)).error, "bad_value")
	assert_eq(p.check(RideArea.ride_set(r.id, "music", -2)).error, "bad_value")
	assert_eq(p.check({"type": "ride_set", "ride": r.id, "key": "music", "value": "loud"}).error, "bad_value")
	assert_true(p.execute(RideArea.ride_set(r.id, "music", -1)).ok)
	assert_eq(p.rides.monthly_cost(r), cost, "no cost without a tune")
	assert_eq(RideStore.MUSIC_NAMES.size(), RideStore.MUSIC_TUNES)


func test_a_tracked_ride_takes_music_too() -> void:
	var p: Park = Fakes.park()
	var t: TrackRide = TrackRide.new()
	t.def = p.defs.ride("looping_coaster")
	var r: Ride = p.rides.add_tracked(p, t.def, t)
	assert_true(p.execute(RideArea.ride_set(r.id, "music", 3)).ok)
	assert_eq(r.music, 3)


func test_music_is_charged_by_the_day() -> void:
	var cost: Array[int] = []
	for tune: int in [-1, 2]:
		var p: Park = Fakes.park()
		var r: Ride = Fakes.connected_carousel(p)
		assert_true(p.execute(RideArea.ride_set(r.id, "music", tune)).ok)
		assert_true(p.execute(RideArea.ride_open(r.id)).ok)
		for i: int in SimClock.TICKS_PER_MONTH:
			p.tick()
		cost.append(-p.finance.source_total("L25", r.id, 1) - p.finance.source_total("L25", r.id, 0))
		assert_eq(p.finance.ledger_sum(), p.finance.cash)
	assert_eq(cost[1] - cost[0], 500, "one month of music costs $5")


func test_music_saves_and_old_saves_have_none() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _carousel(p)
	var data: Dictionary = SaveStore.park_to_dict(p)
	assert_false((data["rides"]["rides"][0] as Dictionary).has("music"), "no key without a tune")
	assert_true(p.execute(RideArea.ride_set(r.id, "music", 4)).ok)
	var q: Park = _reload(p)
	assert_eq(q.rides.ride(r.id).music, 4)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	data = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	for bad: Variant in [99, -5, 2.5, "x", null]:
		data["rides"]["rides"][0]["music"] = bad
		q = SaveStore.park_from_dict(data, p.defs)
		assert_not_null(q, SaveStore.last_error)
		assert_eq(q.rides.ride(r.id).music, -1, "bad %s loads as none" % str(bad))


func test_stall_music_is_free_and_undoes() -> void:
	var p: Park = Fakes.park()
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var s: Stall = p.stalls.stall(int(p.execute(RideArea.stall_place("burger_stall", 5, 5, 2)).data["id"]))
	var cash: int = p.finance.cash
	var result: CommandResult = p.execute(RideArea.stall_music(s.id, 1))
	assert_true(result.ok, result.error)
	assert_eq(s.music, 1)
	assert_eq(p.finance.cash, cash)
	assert_eq(p.check(RideArea.stall_music(s.id, 6)).error, "bad_value")
	assert_eq(p.check(RideArea.stall_music(99, 1)).error, "unknown_id")
	var q: Park = _reload(p)
	assert_eq(q.stalls.stall(s.id).music, 1)
	assert_true(p.execute(result.inverse[0]).ok)
	assert_eq(s.music, -1)
	assert_false((SaveStore.park_to_dict(p)["stalls"]["stalls"][0] as Dictionary).has("music"))


# Names (review 2026-12-24 L8) -----------------------------------------------------

func test_ride_and_stall_names_are_cleaned() -> void:
	var p: Park = Fakes.park()
	var r: Ride = _carousel(p)
	var typed: String = "Big\nTop" + String.chr(0x202E) + " Spin" + String.chr(0x200B) + "ner\t "
	assert_true(p.execute(RideArea.ride_rename(r.id, typed)).ok)
	assert_eq(r.name, "Big Top Spinner", "a line break is a space, the marks are gone")
	assert_eq(p.check(RideArea.ride_rename(r.id, String.chr(0x202E) + String.chr(0x200B))).error, "bad_name", "nothing left")
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var s: Stall = p.stalls.stall(int(p.execute(RideArea.stall_place("burger_stall", 5, 5, 2)).data["id"]))
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	data["rides"]["rides"][0]["name"] = "Night" + String.chr(10) + "Owl" + String.chr(0x2066) + "!"
	data["stalls"]["stalls"][0]["name"] = String.chr(0x202D) + "Snack\r\nShack"
	var q: Park = SaveStore.park_from_dict(data, p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(q.rides.ride(r.id).name, "Night Owl!")
	assert_eq(q.stalls.stall(s.id).name, "Snack Shack")
	data["rides"]["rides"][0]["name"] = String.chr(0x200B)
	data["stalls"]["stalls"][0]["name"] = "x".repeat(300)
	q = SaveStore.park_from_dict(data, p.defs)
	assert_eq(q.rides.ride(r.id).name, "Carousel", "nothing left: the type's name")
	assert_eq(q.stalls.stall(s.id).name.length(), RideArea.NAME_MAX, "cut to 40")


# Music and patience (FEATURES F3: times 1.1 in the line, inside the cap) --------

const GuestFixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func test_a_tune_makes_the_line_more_patient_inside_the_cap() -> void:
	var park: Park = GuestFixture.make_park()
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 14, 3, 0))
	assert_true(placed.ok, "carousel: %s" % placed.error)
	var ride: int = int(placed.data.get("id", 0))
	assert_true(park.execute(RideArea.ride_gate(ride, "entrance", 17, 4, 1)).ok, "entrance")
	var line: Array = [[18, 4, 0, -1], [19, 4, 0, -1], [20, 4, 0, -1], [20, 5, 0, -1], [20, 6, 0, -1],
		[20, 7, 0, -1], [20, 8, 0, -1], [19, 8, 0, -1], [18, 8, 0, -1], [17, 8, 0, -1], [16, 8, 0, -1],
		[15, 8, 0, -1], [14, 8, 0, -1], [13, 8, 0, -1]]
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_QUEUE, "paved")).ok, "queue")
	park.rides.refresh_links(park, park.rides.ride(ride))
	var g: Guest = GuestFixture.guest_on(park, Vector2i(12, 8))
	g.state = Guest.State.QUEUING
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride
	g.seg_a = park.world.paths.node(GuestFixture.node_at(park, Vector2i(20, 5))).center()
	g.seg_b = g.seg_a
	g.queue_start_tick = park.clock.tick
	g.patience_s = 200
	assert_eq(park.guests.queue_patience(park, g), 200, "no music")
	assert_true(park.execute(RideArea.ride_set(ride, "music", 2)).ok)
	assert_eq(park.guests.queue_patience(park, g), 220, "times 1.1 with a tune")
	var screen: CommandResult = park.execute(WorldArea.item_place(GuestFixture.node_at(park, Vector2i(20, 6)), 0, "queue_screen"))
	assert_true(screen.ok, "screen: %s" % screen.error)
	park.services.refresh(park)
	assert_eq(park.guests.queue_patience(park, g), 308, "1.4 times 1.1")
	var hired: CommandResult = park.execute(StaffArea.staff_hire("entertainer"))
	park.staff._set_cover(park, park.staff.member(int(hired.data["id"])), Vector2i(20, 5))
	assert_eq(park.guests.queue_patience(park, g), 360, "1.4 times 1.3 times 1.1 is still capped at 1.8")
	g.state = Guest.State.WANDERING
	assert_eq(park.guests.queue_patience(park, g), 200, "out of the line the tune and the screen do not count")
