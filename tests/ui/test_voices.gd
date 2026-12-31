# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The voice of the park (docs/design/VOICE.md): the extra thought wordings,
## the news wordings, the new first names and the coaster names. None of them
## may reach the simulation.

var defs: DefLibrary
var park: Park


func before_each() -> void:
	defs = DefLoader.new().load_all()
	park = Park.new(defs, 78)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	Thoughts.wordings_on = true


func after_each() -> void:
	Thoughts.wordings_on = true


static func _tokens(text: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for token: String in ["{ride}", "{price}", "{item}", "{object}"]:
		if text.contains(token):
			out.append(token)
	return out


# Thoughts ---------------------------------------------------------------------

func test_the_first_wording_of_every_row_is_todays_text() -> void:
	for id: Variant in Thoughts.WORDINGS:
		assert_true(Thoughts.TABLE.has(id), str(id))
		assert_eq(Thoughts.wording_count(str(id)), 1 + (Thoughts.WORDINGS[id] as Array).size())
		assert_eq(Thoughts.wording_for(str(id), 0, 0), 0, "guest 0 at tick 0 says today's words")


func test_a_new_wording_keeps_the_placeholders_and_the_length() -> void:
	var longest: int = 53
	for id: Variant in Thoughts.WORDINGS:
		var today: PackedStringArray = _tokens(str(Thoughts.TABLE[id][0]))
		for wording: Variant in Thoughts.WORDINGS[id]:
			assert_eq(_tokens(str(wording)), today, "%s: %s" % [id, wording])
			assert_true(str(wording).length() <= longest, "%s is %d characters" % [wording, str(wording).length()])
			assert_false(str(wording).contains("--") or str(wording).contains("\u2014"), str(wording))


func test_the_wording_comes_from_the_guest_and_the_tick_and_nothing_random() -> void:
	assert_eq(Thoughts.wording_for("T01", 5, 7), (5 + 7) % 4)
	assert_eq(Thoughts.wording_for("T01", 5, 7), Thoughts.wording_for("T01", 5, 7))
	assert_eq(Thoughts.wording_for("T04", 5, 7), 0, "a thought with one wording")
	var seen: Dictionary = {}
	for guest: int in 1:
		for tick: int in range(0, 4):
			seen[Thoughts.wording_for("T01", 1 + guest, tick)] = true
	assert_eq(seen.size(), 4, "four wordings are all used")


func test_a_ride_keeps_its_capitals_and_an_item_is_small_mid_sentence() -> void:
	var ride: Ride = Ride.new()
	ride.id = 3
	ride.name = "Merry Spin"
	ride.price = 500
	park.rides.by_id[3] = ride
	park.rides.ids.append(3)
	assert_eq(Thoughts.text(park, "T01", 3, 3), "Best ride of the day: Merry Spin.")
	var placed: bool = false
	for y: int in range(10, 50, 3):
		for x: int in range(5, 50, 3):
			if not placed:
				placed = park.execute(RideArea.stall_place("burger_stall", x, y, 0)).ok
	assert_true(placed)
	var stall: Stall = park.stalls.stall(park.stalls.ids[0])
	var item: String = stall.def.item_name
	var low: String = item.substr(0, 1).to_lower() + item.substr(1)
	assert_eq(Thoughts.text(park, "T33", stall.id, 1), "Look at my new %s!" % low)
	assert_eq(Thoughts.text(park, "T33", stall.id, 2), "Best thing I bought today: my %s." % low)
	assert_eq(Thoughts.text(park, "T32", stall.id, 1), "%s: delicious!" % item, "at the start it keeps its capital")
	assert_eq(Thoughts.text(park, "T32", stall.id, 0), "That %s was delicious." % low, "today's wording lost its stray capital")


func test_the_counts_use_one_wording_so_a_thought_is_one_row() -> void:
	var g: Guest = Guest.new()
	g.id = 9
	park.guests.by_id[9] = g
	var thought: Dictionary = {"id": "T17", "subject": 0, "tick": 1}
	var words: Dictionary = {}
	for guest_id: int in range(1, 9):
		words[park.guests.thought_text(park, thought, guest_id)] = true
	assert_true(words.size() > 1, "guests say it in more than one way")
	assert_eq(park.guests.thought_text(park, thought), "I'm hungry.", "no guest named: today's words")
	assert_eq(Thoughts.text(park, "T17", 0), "I'm hungry.", "the summary rows use today's words")


func test_the_wordings_change_nothing_in_a_park() -> void:
	var hashes: Array[String] = []
	for on: bool in [false, true]:
		Thoughts.wordings_on = on
		var p: Park = Park.new(defs, 78)
		p.scenario.start(p, defs.scenario("clover_meadow_slice"))
		p.execute(ParkArea.park_open(true))
		var placed: int = 0
		for y: int in range(20, 44, 5):
			for x: int in range(8, 40, 6):
				if placed < 2 and p.execute(RideArea.ride_place("carousel", x, y, 0)).ok:
					placed += 1
		for i: int in 1500:
			p.tick()
			if i % 100 == 0:
				for g: Guest in p.guests.in_order():
					for t: Dictionary in g.thoughts:
						p.guests.thought_text(p, t, g.id)
		hashes.append(SaveStore.state_hash(p))
	assert_eq(hashes[0], hashes[1], "the same park with and without the extra wordings")


# Names ------------------------------------------------------------------------

func test_there_are_120_first_names_all_different_and_the_old_ones_stay_first() -> void:
	assert_eq(GuestNames.FIRST.size(), 120)
	var seen: Dictionary = {}
	for name: String in GuestNames.FIRST:
		assert_false(seen.has(name), name)
		seen[name] = true
	assert_eq(GuestNames.FIRST[0], "Ada")
	assert_eq(GuestNames.FIRST[69], "Yusuf")
	assert_eq(GuestNames.FIRST[70], "Abel")


func test_a_name_still_takes_two_draws() -> void:
	var a: RandomNumberGenerator = RandomNumberGenerator.new()
	a.seed = 5
	var b: RandomNumberGenerator = RandomNumberGenerator.new()
	b.seed = 5
	GuestNames.make(a)
	b.randi_range(0, 10)
	b.randi_range(0, 10)
	assert_eq(a.randi(), b.randi())


func test_forty_coaster_names_all_different() -> void:
	assert_eq(RideStore.COASTER_NAMES.size(), 40)
	var seen: Dictionary = {}
	for name: String in RideStore.COASTER_NAMES:
		assert_false(seen.has(name), name)
		seen[name] = true


func test_a_new_coaster_gets_a_name_by_its_id_and_skips_one_in_use() -> void:
	var def: RideDef = defs.ride("looping_coaster")
	var first: Ride = park.rides._new_ride(park, def)
	assert_eq(first.name, RideStore.COASTER_NAMES[first.id % 40])
	# Another ride already uses the next name, so it is skipped.
	var next_name: String = RideStore.COASTER_NAMES[(first.id + 1) % 40]
	var squatter: Ride = park.rides._new_ride(park, defs.ride("carousel"))
	squatter.name = next_name
	var second: Ride = park.rides._new_ride(park, def)
	assert_ne(second.name, next_name)
	assert_true(RideStore.COASTER_NAMES.has(second.name))
	var flat: Ride = park.rides._new_ride(park, defs.ride("carousel"))
	assert_true(flat.name.begins_with("Carousel"), "a flat ride keeps its kind and number")


# News -------------------------------------------------------------------------

func test_news_wording_follows_the_tick() -> void:
	assert_eq(UiNewsWords.pick(3, 0), 0)
	assert_eq(UiNewsWords.pick(3, 59), 0)
	assert_eq(UiNewsWords.pick(3, 60), 1)
	assert_eq(UiNewsWords.pick(3, 180), 0)
	assert_eq(UiNewsWords.broke("Big Loop", 60), "Big Loop has stopped with a fault.")
	assert_eq(UiNewsWords.broke("Big Loop", 0), "Big Loop broke down.")
	assert_eq(UiNewsWords.opened("Big Loop", 120), "The gates of Big Loop are open.")
	assert_eq(UiNewsWords.research_done("Wild Mouse", 60), "New to build: Wild Mouse.")


func test_the_month_line_names_the_month_and_a_loss() -> void:
	assert_eq(UiNewsWords.month_closed(2, 123400), "March closed with a profit of $1,234.")
	assert_eq(UiNewsWords.month_closed(2, -123450), "March closed with a loss of %s." % UiKit.money(123450))
	assert_true(UiNewsWords.month_closed(2, -123450).begins_with("March closed with a loss of $1,234"))


func test_an_award_line_says_the_rule() -> void:
	assert_eq(UiNewsWords.award("award", "Tidy Paths", "The paths stayed very clean all year."), "Award: Tidy Paths. The paths stayed very clean all year.")
	assert_eq(UiNewsWords.award("warning", "Dirty Paths", ""), "Warning: Dirty Paths.")
	assert_eq(UiNewsWords.test_failed("Big Loop"), "Big Loop failed its test. Tap to see why.")
