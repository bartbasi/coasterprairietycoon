# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The park rating and the yearly awards (DESIGN 17).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

var _lib: DefLibrary


func before_each() -> void:
	_lib = DefLoader.new().load_all()


func _park(live: bool, seed_value: int = 4) -> Park:
	var def: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	def.live_rating = live
	var p: Park = Park.new(_lib, seed_value)
	p.guests = Fakes.FakeGuests.new()
	p.scenario.start(p, def)
	return p


func _end_day(p: Park) -> void:
	p.clock.tick = (p.clock.day_count() + 1) * SimClock.TICKS_PER_DAY - 1
	p.rating.end_day(p)
	p.clock.tick += 1


func test_the_slice_rule_keeps_the_rating_fixed() -> void:
	var p: Park = _park(false)
	for i: int in 20:
		_end_day(p)
	assert_eq(p.rating.value, 500)
	assert_eq(p.rating.f_rating(), 700)
	assert_eq(p.rating.year_days, 0, "no samples")
	p.rating.end_year(p)
	assert_true(p.rating.awards.is_empty())


func test_parts_of_an_empty_park() -> void:
	var p: Park = _park(true)
	var parts: PackedInt32Array = p.rating.compute_parts(p)
	assert_eq(parts[0], 150, "no guests: 150")
	assert_eq(parts[1], 0, "no rides")
	assert_eq(parts[2], 0)
	assert_eq(parts[3], 150, "clean paths")
	assert_eq(parts[4], 100)
	assert_eq(parts[5], 100)
	assert_eq(parts[6], 50)


func test_the_rating_moves_a_quarter_of_the_way_toward_the_target() -> void:
	var p: Park = _park(true)
	_end_day(p)
	var target: int = 0
	for v: int in p.rating.parts:
		target += v
	assert_eq(target, 550)
	assert_eq(p.rating.value, 513, "500 + ceil(50 / 4)")
	for i: int in 60:
		_end_day(p)
	assert_eq(p.rating.value, 550, "reaches the target, rounding toward it")


func test_cleanliness_reaches_zero_at_one_dirt_per_tile() -> void:
	var park: Park = Fixture.make_park()
	var nodes: Array[int] = []
	for id: int in park.world.paths.ids:
		if park.world.paths.node(id).kind != PathNode.KIND_ROAD:
			nodes.append(id)
	# Litter on a quarter of the tiles.
	var quarter: int = nodes.size() / 4
	for i: int in quarter:
		park.world.add_litter(nodes[i], 1)
	var tiles: int = nodes.size()
	assert_eq(park.rating.compute_parts(park)[3], (150 * tiles - 150 * quarter) / tiles, "a quarter dirt per tile costs about 37")
	# Litter on every tile up to half a dirt per tile.
	for i: int in range(quarter, tiles / 2):
		park.world.add_litter(nodes[i], 1)
	assert_eq(park.rating.compute_parts(park)[3], (150 * tiles - 150 * (tiles / 2)) / tiles, "half a dirt per tile keeps about half")
	# And on every tile: one dirt per tile.
	for i: int in range(tiles / 2, tiles):
		park.world.add_litter(nodes[i], 1)
	assert_eq(park.rating.compute_parts(park)[3], 0, "one dirt per tile is zero")
	park.world.add_vomit(nodes[0], 1)
	assert_eq(park.rating.compute_parts(park)[3], 0, "never below zero")


func test_cleanliness_and_guest_parts() -> void:
	var park: Park = Fixture.make_park()
	park.rating.live = true
	var tiles: int = 0
	for id: int in park.world.paths.ids:
		if park.world.paths.node(id).kind != PathNode.KIND_ROAD:
			tiles += 1
	var node: int = Fixture.node_at(park, Vector2i(12, 14))
	park.world.add_litter(node, 2)
	park.world.add_vomit(node, 1)
	var parts: PackedInt32Array = park.rating.compute_parts(park)
	assert_eq(parts[3], maxi(0, (150 * tiles - 150 * 5) / tiles), "dirt is litter + 3 × vomit")
	var a: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	var b: Guest = Fixture.guest_on(park, Vector2i(12, 10))
	a.happiness = 800000
	b.happiness = 600000
	b.lost_s = 10
	parts = park.rating.compute_parts(park)
	assert_eq(parts[0], 210, "0.3 × 700")
	assert_eq(parts[6], 0, "one of two guests lost")


func test_breakdowns_and_crashes_count_against_the_rating() -> void:
	var p: Park = _park(true)
	p.rating.note_crash(p)
	assert_eq(p.rating.compute_parts(p)[5], 0)
	assert_eq(p.rating.f_crash(p), 850)
	p.clock.tick += SimClock.TICKS_PER_MONTH * 2
	assert_eq(p.rating.f_crash(p), 1000)
	p.clock.tick += SimClock.TICKS_PER_MONTH * 10
	assert_eq(p.rating.compute_parts(p)[5], 100, "after 12 months")
	p.rating.daily_breakdowns = PackedInt32Array([1, 2])
	assert_eq(p.rating.compute_parts(p)[4], 85, "under 5 rides counts as 5")


func test_awards_change_arrivals() -> void:
	var p: Park = _park(true)
	p.rating.awards = [{"id": "smiles", "year": 1}, {"id": "feast", "year": 1}, {"id": "litter_warning", "year": 1}]
	assert_eq(p.rating.f_awards(), 1100)
	var real: GuestStore = GuestStore.new()
	var with_awards: int = real._compute_rate(p)
	p.rating.awards = []
	assert_eq(with_awards, real._compute_rate(p) * 1100 / 1000)


func test_yearly_judging_needs_six_open_months() -> void:
	var p: Park = _park(true)
	p.rating.year_days = 90
	p.rating.year_happy_days = 90
	p.rating.year_happiness = 90 * 800
	p.rating.year_rating = 90 * 650
	p.rating.year_ticket_paid = 700
	p.rating.year_ticket_fair = 1000
	p.rating.open_months = 5
	p.rating.end_year(p)
	assert_true(p.rating.awards.is_empty(), "open only 5 months")
	p.rating.year_days = 90
	p.rating.year_happy_days = 90
	p.rating.year_happiness = 90 * 800
	p.rating.year_rating = 90 * 650
	p.rating.year_ticket_paid = 700
	p.rating.year_ticket_fair = 1000
	p.rating.open_months = 10
	p.events.drain()
	p.rating.end_year(p)
	var ids: PackedStringArray = PackedStringArray()
	for a: Dictionary in p.rating.held():
		ids.append(str(a["id"]))
	assert_true(ids.has("smiles"), "happiness 800 over the year")
	assert_true(ids.has("fair_prices"), "paid 70% of fair at rating 650")
	assert_false(ids.has("rip_off_warning"))
	assert_false(ids.has("steady_hands"), "fewer than 10 rides")
	var news: Array[Dictionary] = p.events.drain()
	assert_true(news.size() >= 2)
	assert_eq(str(news[0]["kind"]), "park.award")
	assert_eq(p.rating.year_days, 0, "a new year starts")
	assert_eq(p.rating.open_months, 0)


func test_rip_off_and_rising_star() -> void:
	var p: Park = _park(true)
	p.rating.year_ticket_paid = 1200
	p.rating.year_ticket_fair = 1000
	p.rating.year_start_rating = 300
	p.rating.value = 460
	var ids: PackedStringArray = p.rating.judge(p)
	assert_true(ids.has("rip_off_warning"))
	assert_true(ids.has("rising_star"))
	assert_true(ParkRating.is_warning("rip_off_warning"))
	assert_false(ParkRating.is_warning("rising_star"))


func test_tickets_are_noted_at_boarding() -> void:
	var p: Park = _park(true)
	p.rating.note_ticket(300, 500)
	p.rating.note_ticket(-5, 100)
	assert_eq(p.rating.year_ticket_paid, 300)
	assert_eq(p.rating.year_ticket_fair, 600)


func test_save_round_trip_and_bad_fields() -> void:
	var p: Park = _park(true)
	for i: int in 5:
		_end_day(p)
	p.rating.awards = [{"id": "smiles", "year": 1}]
	var q: ParkRating = ParkRating.new()
	assert_true(q.from_dict(p, p.rating.to_dict()))
	assert_eq(q.to_dict(), p.rating.to_dict())
	var r: ParkRating = ParkRating.new()
	assert_true(r.from_dict(p, {"value": 4000, "live": "yes", "awards": [{"id": "best_park"}, 7], "parts": [1, 2]}))
	assert_eq(r.value, 500)
	assert_false(r.live)
	assert_true(r.awards.is_empty())
	assert_eq(r.parts.size(), 7)
	# Review L4: a switch or a crash after the park's own date is refused.
	var later: int = p.clock.tick + 1
	var f: ParkRating = ParkRating.new()
	assert_true(f.from_dict(p, {"live": true, "switch_tick": later, "switch_from": 700, "last_crash_tick": later}))
	assert_eq(f.switch_tick, -1, "no switch in the future")
	assert_eq(f.last_crash_tick, -1, "no crash in the future")
	var g: ParkRating = ParkRating.new()
	assert_true(g.from_dict(p, {"live": true, "switch_tick": p.clock.tick, "switch_from": 700, "last_crash_tick": p.clock.tick}))
	assert_eq(g.switch_tick, p.clock.tick, "up to now is kept")
	assert_eq(g.last_crash_tick, p.clock.tick)


func test_a_loaded_park_rates_on_the_same() -> void:
	var def: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	def.live_rating = true
	def.climate = "temperate"
	var p: Park = Park.new(_lib, 17)
	p.scenario.start(p, def)
	for i: int in SimClock.TICKS_PER_DAY * 4:
		p.tick()
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p), "", true, true)), _lib)
	assert_not_null(q, SaveStore.last_error)
	for park: Park in [p, q]:
		for i: int in SimClock.TICKS_PER_DAY * 4:
			park.tick()
	assert_eq(q.rating.to_dict(), p.rating.to_dict())
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))


# 17.1 since 2026-12-24: reliability per 5 rides, over the last 8 days.
func _rides(p: Park, count: int) -> Array[Ride]:
	var out: Array[Ride] = []
	for i: int in count:
		var placed: CommandResult = p.execute(RideArea.ride_place("carousel", [0, 4, 8, 14, 18][i % 5], 0 if i < 5 else 4, 0))
		assert_true(placed.ok, "ride %d: %s" % [i, placed.error])
		if placed.ok:
			out.append(p.rides.ride(int(placed.data["id"])))
	return out


func test_reliability_counts_per_five_rides() -> void:
	var p: Park = Fixture.make_park()
	p.rating.live = true
	var rides: Array[Ride] = _rides(p, 10)
	if rides.size() != 10:
		return
	p.rating.daily_breakdowns = PackedInt32Array([2, 0, 0, 0, 0, 0, 0, 2])
	# (5 × 4) × 5 / 10 = 10.
	assert_eq(p.rating.compute_parts(p)[4], 90, "4 breakdowns in 10 rides")
	rides[0].state = Ride.State.BROKEN
	rides[1].state = Ride.State.BROKEN
	# (25 × 2 + 5 × 4) × 5 / 10 = 35.
	assert_eq(p.rating.compute_parts(p)[4], 65, "2 broken of 10, closed rides count too")
	rides[2].state = Ride.State.CLOSED
	assert_eq(p.rating.compute_parts(p)[4], 65, "a closed ride is still a ride")


func test_breakdowns_count_eight_days() -> void:
	var p: Park = _park(true)
	for i: int in 12:
		p.rating.end_day(p)
	assert_eq(p.rating.daily_breakdowns.size(), ParkRating.BREAKDOWN_DAYS)
	assert_eq(ParkRating.BREAKDOWN_DAYS, 8)


func test_an_old_save_with_30_days_keeps_the_last_8() -> void:
	var p: Park = _park(true)
	var days: Array = []
	for i: int in 30:
		days.append(float(1 if i >= 22 else 9))
	var data: Dictionary = p.rating.to_dict()
	data["daily_breakdowns"] = days
	var q: Park = _park(true)
	assert_true(q.rating.from_dict(q, data))
	assert_eq(q.rating.daily_breakdowns.size(), 8)
	for n: int in q.rating.daily_breakdowns:
		assert_eq(n, 1, "only the newest 8 days")
	# 8 breakdowns, no rides: 5 × 8 × 5 / 5 = 40.
	assert_eq(q.rating.compute_parts(q)[4], 60)


## A ride put straight into the park, as the objective tests do.
func _ride(p: Park, def_id: String, state: Ride.State) -> Ride:
	var r: Ride = Ride.new()
	r.id = p.rides.next_id
	p.rides.next_id += 1
	r.def = _lib.ride(def_id)
	r.state = state
	if r.def.kind == "tracked":
		r.track = TrackRide.new()
		r.track.measurements = RideMeasurements.new()
	p.rides.by_id[r.id] = r
	p.rides.ids.append(r.id)
	return r


## Story World (17.3): 3 or more rides with a theme bonus (RATINGS 9.5),
## using 2 or more themes.
func test_story_world_needs_three_themed_rides_in_two_themes() -> void:
	var p: Park = _park(true)
	for theme: String in ["pirate", "pirate", "jungle"]:
		_ride(p, "carousel", Ride.State.OPEN).bonus_theme = theme
	_ride(p, "spinning_cups", Ride.State.OPEN)
	assert_true(p.rating.judge(p).has("story_world"), "3 themed rides, 2 themes")
	assert_eq(ParkRating.award_name("story_world"), "Story World")
	var plain: Park = _park(true)
	for theme: String in ["pirate", "pirate", "pirate", "", ""]:
		_ride(plain, "carousel", Ride.State.OPEN).bonus_theme = theme
	assert_false(plain.rating.judge(plain).has("story_world"), "one theme only")
	var few: Park = _park(true)
	for theme: String in ["pirate", "jungle"]:
		_ride(few, "carousel", Ride.State.OPEN).bonus_theme = theme
	assert_false(few.rating.judge(few).has("story_world"), "only 2 themed rides")


## Smooth Journey (17.3): 2 or more open transport rides with 2 or more
## stations each.
func test_smooth_journey_needs_two_open_lines_of_two_stations() -> void:
	var p: Park = _park(true)
	for def_id: String in ["mini_railway", "monorail"]:
		_ride(p, def_id, Ride.State.OPEN).platforms.append(TrackStation.new())
	assert_true(p.rating.judge(p).has("smooth_journey"), "2 open lines of 2 stations")
	assert_eq(ParkRating.award_name("smooth_journey"), "Smooth Journey")
	# An ordinary park: one line with two stations, one loop with one, and a
	# closed line with two.
	var plain: Park = _park(true)
	_ride(plain, "mini_railway", Ride.State.OPEN).platforms.append(TrackStation.new())
	_ride(plain, "monorail", Ride.State.OPEN)
	_ride(plain, "monorail", Ride.State.CLOSED).platforms.append(TrackStation.new())
	_ride(plain, "carousel", Ride.State.OPEN)
	assert_false(plain.rating.judge(plain).has("smooth_journey"), "only one open line with 2 stations")
