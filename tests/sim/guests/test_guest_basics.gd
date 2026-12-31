# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guest generation, needs, happiness, thoughts and arrivals (DESIGN 7.3 to
## 7.6, 8).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func test_generation_draws_inside_the_design_ranges() -> void:
	var park: Park = Fixture.make_park(11)
	var timid: int = 0
	var daredevil: int = 0
	for i: int in 400:
		park.guests._spawn(park, 0)
	for id: int in park.guests.ids:
		var g: Guest = park.guests.guest(id)
		assert_true(g.cash >= 6000 and g.cash <= 14000 and g.cash % 100 == 0, "cash in whole dollars")
		assert_eq(g.price_tolerance, 90 + 50 * (g.cash - 6000) / 8000, "tolerance formula")
		assert_true(g.patience_s >= 150 and g.patience_s <= 400)
		assert_true(g.max_visit_s >= 1080 and g.max_visit_s <= 2160)
		assert_true(g.hunger >= 100000 and g.hunger <= 400000)
		assert_true(g.restroom <= 300000)
		assert_true(g.energy >= 800000 and g.happiness >= 600000 and g.happiness <= 750000)
		assert_eq(g.nausea, 0)
		assert_true(g.intensity_high >= GuestStore.THRILL_HI_MIN[g.thrill_class] and g.intensity_high <= GuestStore.THRILL_HI_MAX[g.thrill_class])
		assert_eq(g.intensity_low, GuestStore.THRILL_LO[g.thrill_class])
		assert_true(g.name.length() > 3)
		assert_eq(g.state, Guest.State.ARRIVING)
		if g.thrill_class == 0:
			timid += 1
		if g.thrill_class == 3:
			daredevil += 1
	assert_true(timid > 30 and timid < 100, "about 15%% timid, got %d of 400" % timid)
	assert_true(daredevil > 30 and daredevil < 100, "about 15%% daredevils, got %d" % daredevil)


## One update counts BEAT seconds of the per second rates.
func test_needs_change_by_the_second() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.hunger = 100000
	g.thirst = 100000
	g.restroom = 0
	g.energy = 900000
	g.nausea = 10000
	park.guests._second(park, g, 0)
	var s: int = GuestStore.BEAT
	assert_eq(g.hunger, 100000 + 800 * s)
	assert_eq(g.thirst, 100000 + 1000 * s)
	assert_eq(g.restroom, 300 * s)
	assert_eq(g.energy, 900000 - 400 * s, "walking costs 0.4 a second")
	assert_eq(g.nausea, 10000 - 600 * s)


func test_happiness_falls_with_urgent_needs_and_rises_when_fine() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.happiness = 500000
	# Happiness changes at each update by BEAT seconds' worth.
	var now: int = g.id % GuestStore.UPDATE_TICKS
	assert_true(GuestStore.on_beat(g, now))
	park.guests._second(park, g, now)
	assert_eq(g.happiness, 500200, "all needs fine and under 750: +0.1 a second")
	g.hunger = 950000
	g.thirst = 750000
	var before: int = g.happiness
	park.guests._second(park, g, now + GuestStore.UPDATE_TICKS)
	assert_eq(g.happiness, before - 3000, "starving -1.0 and thirsty -0.5 a second")


func test_thought_repeat_rule_and_last_five() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.happiness = 500000
	park.guests.think(park, g, "T18", 0)
	park.guests.think(park, g, "T18", 0)
	assert_eq(g.thoughts.size(), 1, "same thought within 120 s fires once")
	assert_eq(g.happiness, 490000, "T18 costs 10")
	park.clock.tick = 121 * 20
	park.guests.think(park, g, "T18", 0)
	assert_eq(g.thoughts.size(), 2, "fires again after 120 s")
	for id: String in ["T17", "T19", "T21", "T23", "T25"]:
		park.guests.think(park, g, id, 0)
	assert_eq(g.thoughts.size(), 5, "keeps the last five")
	assert_eq(g.thoughts[0]["id"], "T25", "newest first")
	park.guests.think(park, g, "T99", 0)
	assert_eq(g.thoughts[0]["id"], "T25", "unknown ids are ignored")


func test_thought_text_and_money() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = Ride.new()
	ride.id = 3
	ride.name = "Merry Spin"
	ride.price = 123450
	park.rides.by_id[3] = ride
	park.rides.ids.append(3)
	assert_eq(park.guests.thought_text(park, {"id": "T07", "subject": 3}), "I'm not paying $1,234.50 for Merry Spin.")
	assert_eq(park.guests.thought_text(park, {"id": "T17", "subject": 0}), "I'm hungry.")
	assert_eq(Thoughts.money(5), "$0.05")
	assert_eq(Thoughts.mood("T08"), 1)
	assert_eq(Thoughts.mood("T05"), -1, "T05 is always bad")
	assert_eq(Thoughts.mood("T17"), 0)


func test_summary_after_a_day_lists_most_common_first() -> void:
	var park: Park = Fixture.make_park()
	var a: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	var b: Guest = Fixture.guest_on(park, Vector2i(12, 13))
	park.guests.think(park, a, "T19", 0)
	park.guests.think(park, b, "T19", 0)
	park.guests.think(park, a, "T17", 0)
	assert_eq(park.guests.thought_summary(park).size(), 0, "rebuilt at the end of a day")
	park.clock.tick = SimClock.TICKS_PER_DAY - 1
	park.guests.end_day(park)
	var rows: Array[Dictionary] = park.guests.thought_summary(park)
	assert_eq(rows.size(), 2)
	assert_eq(rows[0]["id"], "T19")
	assert_eq(rows[0]["count"], 2)
	assert_eq(rows[0]["text"], "I'm thirsty.")
	assert_eq(rows[1]["id"], "T17")


func test_arrivals_follow_the_integer_accumulator() -> void:
	var park: Park = Fixture.make_park()
	# No rides: G_cap = 50, f_rating 0.7. Rate = 50,000 x 700 / 1,000 / 25 =
	# 1,400 thousandths per tick, so 5 days of ticks spawn exactly 7 guests.
	assert_eq(park.guests.park_capacity(park), 50)
	park.guests.tick_arrivals(park)
	assert_eq(park.guests.arrival_rate, 1400)
	for i: int in 5 * SimClock.TICKS_PER_DAY - 1:
		park.clock.tick += 1
		park.guests.tick_arrivals(park)
	assert_eq(park.guests.next_id - 1, 7)


func test_closed_park_gets_no_arrivals() -> void:
	var park: Park = Fixture.make_park()
	park.scenario.park_open = false
	Fixture.run(park, 3 * SimClock.TICKS_PER_DAY)
	assert_eq(park.guests.ids.size(), 0)


func test_crowding_counts_guests_around_a_tile() -> void:
	var park: Park = Fixture.make_park()
	for i: int in 12:
		Fixture.guest_on(park, Vector2i(12, 14))
	assert_eq(park.guests.crowd_at(Vector2i(12, 14)), 12)
	assert_eq(park.guests.crowd_at(Vector2i(13, 15)), 12, "3 by 3 window")
	assert_eq(park.guests.crowd_at(Vector2i(14, 14)), 0)
