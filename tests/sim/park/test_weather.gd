# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Weather, temperature and their effects (DESIGN 16, RATINGS 13, ECONOMY 4.4).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

var _lib: DefLibrary


func before_each() -> void:
	_lib = DefLoader.new().load_all()


## The slice with a climate set, as a full systems scenario would have.
func _park(climate: String, seed_value: int = 5) -> Park:
	var def: ScenarioDef = _lib.scenarios["clover_meadow_slice"]
	def.climate = climate
	var p: Park = Park.new(_lib, seed_value)
	p.scenario.start(p, def)
	return p


func _end_day(p: Park) -> void:
	p.clock.tick = (p.clock.day_count() + 1) * SimClock.TICKS_PER_DAY - 1
	p.weather.end_day(p)
	p.clock.tick += 1


func test_no_climate_keeps_the_plain_day_and_draws_nothing() -> void:
	var p: Park = _park("")
	var state: String = str(p.rng.stream(RngStreams.WEATHER).state)
	assert_false(p.weather.is_on())
	for i: int in 20:
		_end_day(p)
	assert_eq(p.weather.kind, Weather.Kind.PARTLY_CLOUDY)
	assert_eq(p.weather.temperature, 20)
	assert_eq(p.weather.f_season(p), 1000)
	assert_eq(p.weather.f_weather(), 1000)
	assert_eq(p.weather.item_weight("cold"), 1000)
	assert_eq(p.weather.appeal_factor(false, true), 1000)
	assert_eq(str(p.rng.stream(RngStreams.WEATHER).state), state, "no draw")
	assert_true(p.events.drain().is_empty(), "no weather news")


func test_tomorrow_becomes_today_and_temperatures_stay_in_range() -> void:
	var p: Park = _park("temperate")
	assert_eq(p.weather.climate, "temperate")
	var seen: Dictionary = {}
	for i: int in 96 * 2:
		var expect_kind: int = p.weather.next_kind
		var expect_temp: int = p.weather.next_temperature
		_end_day(p)
		assert_eq(p.weather.kind, expect_kind, "the forecast comes true")
		assert_eq(p.weather.temperature, expect_temp)
		var mean: int = Weather.mean_of("temperate", p.clock.month())
		var t: int = p.weather.temperature
		assert_true(t >= mean - 4 - 3 and t <= mean + 4 + 2, "temperature %d near mean %d" % [t, mean])
		seen[p.weather.kind] = true
	assert_true(seen.has(Weather.Kind.SUNNY) and seen.has(Weather.Kind.LIGHT_RAIN), "a mix of days over two years")
	var news: Array[Dictionary] = p.events.drain()
	assert_eq(str(news[0]["kind"]), "park.weather_changed")
	assert_true((news[0]["data"] as Dictionary).has("temperature"))


func test_same_seed_same_weather() -> void:
	var a: Park = _park("warm_coast", 9)
	var b: Park = _park("warm_coast", 9)
	for i: int in 50:
		_end_day(a)
		_end_day(b)
		assert_eq(a.weather.kind, b.weather.kind)
		assert_eq(a.weather.temperature, b.weather.temperature)


func test_season_factor_numbers() -> void:
	var p: Park = _park("temperate")
	p.clock.start_month = 2
	p.clock.tick = 0
	assert_eq(p.weather.f_season(p), 590, "March, 8 C")
	p.clock.tick = SimClock.TICKS_PER_MONTH * 4
	assert_eq(p.weather.f_season(p), 1144, "July, 23 C, summer holidays")
	p.weather.climate = "dry_heat"
	p.clock.tick = SimClock.TICKS_PER_MONTH * 3
	assert_eq(p.weather.f_season(p), 820, "June, 35 C")
	p.weather.climate = "highland"
	p.clock.tick = SimClock.TICKS_PER_MONTH * 10
	assert_eq(p.weather.f_season(p), 300, "January, -4 C, clamped")


func test_weather_factor_and_item_weights() -> void:
	var w: Weather = Weather.new()
	w.climate = "temperate"
	w.kind = Weather.Kind.LIGHT_RAIN
	w.temperature = 12
	assert_eq(w.f_weather(), 600)
	w.temperature = 5
	assert_eq(w.f_weather(), 480, "cold day × 0.8")
	w.kind = Weather.Kind.STORM
	w.temperature = 36
	assert_eq(w.f_weather(), 170, "hot day × 0.85")
	w.temperature = 30
	assert_eq(w.item_weight("cold"), 2000)
	assert_eq(w.item_weight("hot"), 300)
	assert_eq(w.thirst_factor(), 1400)
	w.temperature = 8
	assert_eq(w.item_weight("cold"), 400)
	assert_eq(w.item_weight("hot"), 2000)
	assert_eq(w.item_weight("neutral"), 1000)
	w.temperature = -1
	assert_true(w.snow())
	assert_eq(w.kind_name(), "Snowstorm")


func test_appeal_moves_with_rain_and_heat() -> void:
	var w: Weather = Weather.new()
	w.climate = "temperate"
	w.kind = Weather.Kind.LIGHT_RAIN
	assert_eq(w.appeal_factor(false, false), 800)
	assert_eq(w.appeal_factor(true, false), 1100)
	w.kind = Weather.Kind.HEAVY_RAIN
	assert_eq(w.appeal_factor(false, false), 600)
	w.kind = Weather.Kind.SUNNY
	w.temperature = 28
	assert_eq(w.appeal_factor(false, true), 1200, "water ride on a hot day")
	assert_eq(RideMath.appeal(600, 30, 1000), RideMath.appeal(600, 30), "no change at 1.00")
	assert_eq(RideMath.appeal(500, 5, 800), 400)


func test_fair_food_price_follows_the_weather() -> void:
	var p: Park = Fixture.make_park()
	var placed: CommandResult = p.execute(RideArea.stall_place("soft_drink_stall", 13, 12, 3))
	assert_true(placed.ok, placed.error)
	var s: Stall = p.stalls.stall(int(placed.data["id"]))
	var base: int = s.def.base_price
	assert_eq(p.stalls.fair_price(p, s), base, "1.0 at 20 C")
	s.def.weather = "cold"
	p.weather.climate = "temperate"
	p.weather.temperature = 30
	assert_eq(p.stalls.fair_price(p, s), base * 12 / 10, "soft drink at 30 C")
	p.weather.temperature = 5
	assert_eq(p.stalls.fair_price(p, s), base * 88 / 100, "soft drink at 5 C")


func test_arrivals_follow_season_and_weather() -> void:
	var p: Park = _park("temperate")
	p.weather.kind = Weather.Kind.SUNNY
	p.weather.temperature = 10
	p.guests.tick_arrivals(p)
	var sunny: int = p.guests.arrival_rate
	p.weather.kind = Weather.Kind.HEAVY_RAIN
	p.guests.tick_arrivals(p)
	var rainy: int = p.guests.arrival_rate
	assert_eq(sunny, 50 * 1000 * 700 / 1000 * 590 / 1000 / 25, "G_cap 50, rating 500, March")
	assert_eq(rainy, 50 * 1000 * 700 / 1000 * 590 / 1000 * 350 / 1000 / 25)


func test_rain_keeps_guests_off_open_air_rides_and_soaks_them() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, placed.error)
	var id: int = int(placed.data["id"])
	assert_true(park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2)).ok)
	assert_true(park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2)).ok)
	assert_true(park.execute(RideArea.ride_open(id)).ok)
	var ride: Ride = park.rides.ride(id)
	Fixture.build_fields(park, [ride.join_node, park.world.gate_node])
	park.weather.climate = "temperate"
	park.weather.kind = Weather.Kind.HEAVY_RAIN
	park.weather.temperature = 12
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.intensity_high = 600
	g.max_visit_s = 100000
	park.guests._decide(park, g, park.clock.tick)
	assert_ne(g.goal, Guest.Goal.RIDE, "an open-air ride is skipped in heavy rain")
	var before: int = g.happiness
	if not GuestStore.on_beat(g, park.clock.tick):
		park.clock.tick += SimClock.TICKS_PER_SECOND
	park.guests._second(park, g, park.clock.tick)
	assert_true(g.happiness < before, "soaked")
	# T40 has a 2% chance a second (DESIGN 7.21).
	var thought: bool = false
	for i: int in 400:
		for t: Dictionary in g.thoughts:
			thought = thought or t["id"] == "T40"
		if thought:
			break
		g.happiness = 800000
		park.clock.tick += SimClock.TICKS_PER_SECOND
		park.guests._second(park, g, park.clock.tick)
	assert_true(thought, "T40")
	park.weather.kind = Weather.Kind.SUNNY
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	park.guests._decide(park, g, park.clock.tick)
	assert_eq(g.goal, Guest.Goal.RIDE, "chosen again when the sun is out")


func test_an_umbrella_stops_the_soaking_and_sells_in_rain() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.stall_place("info_kiosk", 13, 12, 3))
	assert_true(placed.ok, placed.error)
	var s: Stall = park.stalls.stall(int(placed.data["id"]))
	s.def.umbrella_price = 1200
	s.def.umbrella_stock_cost = 400
	park.weather.climate = "temperate"
	park.weather.kind = Weather.Kind.LIGHT_RAIN
	var sold: int = 0
	for i: int in 40:
		var g: Guest = Fixture.guest_on(park, Vector2i(12, 12))
		park.guests._refresh_caches(park)
		park.guests._impulse(park, g, park.clock.tick)
		if g.items.has(GuestStore.ITEM_UMBRELLA):
			sold += 1
			var before: int = g.happiness
			park.guests._second(park, g, park.clock.tick)
			assert_true(g.happiness >= before, "no rain penalty under an umbrella")
		park.guests._crowd_clear(g)
		g.inside = false
	assert_true(sold > 5 and sold < 30, "about 40%% buy one: %d of 40" % sold)
	assert_eq(park.finance.source_total("L14", s.id, 0), sold * 1200)
	assert_eq(park.finance.source_total("L27", s.id, 0), -sold * 400)


func test_save_round_trip_and_bad_fields() -> void:
	var p: Park = _park("highland")
	for i: int in 5:
		_end_day(p)
	var q: Weather = Weather.new()
	assert_true(q.from_dict(p, p.weather.to_dict()))
	assert_eq(q.to_dict(), p.weather.to_dict())
	var r: Weather = Weather.new()
	assert_true(r.from_dict(p, {"climate": "moon", "kind": 99, "temperature": "hot"}))
	assert_false(r.is_on(), "an unknown climate turns weather off")
	assert_eq(r.kind, Weather.Kind.PARTLY_CLOUDY)
	var s: Weather = Weather.new()
	assert_true(s.from_dict(p, {"climate": "temperate", "kind": 4.5, "temperature": 1e9}))
	assert_eq(s.kind, Weather.Kind.PARTLY_CLOUDY)
	assert_eq(s.temperature, 20)


func test_a_loaded_park_with_weather_plays_on_the_same() -> void:
	var p: Park = _park("temperate", 31)
	for i: int in SimClock.TICKS_PER_DAY * 3:
		p.tick()
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p), "", true, true)), _lib)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	for park: Park in [p, q]:
		for i: int in SimClock.TICKS_PER_DAY * 3:
			park.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	assert_eq(q.weather.to_dict(), p.weather.to_dict())


## The static rule is the one f_season uses, for every climate and month.
func test_season_factor_static_is_f_season() -> void:
	for climate: String in Weather.CLIMATES:
		var p: Park = _park(climate)
		p.clock.start_month = 0
		for month: int in 12:
			p.clock.tick = SimClock.TICKS_PER_MONTH * month
			assert_eq(Weather.season_factor(climate, p.clock.month()), p.weather.f_season(p), "%s month %d" % [climate, month])
	assert_eq(Weather.season_factor("", 6), 1000, "no climate")
	assert_eq(Weather.season_factor("nowhere", 6), 1000, "an unknown climate")
	assert_eq(Weather.season_factor("temperate", 2), 590, "March, 8 C")
