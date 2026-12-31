# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The next step watch spreads its reading over frames: in a park of 30 rides
## one update makes at most one ride's step besides the step on show, and at
## most one guest count (or one slice of one), where reading the whole park
## makes 30 steps and a count per quiet ride. Once the parts have come round
## it lists exactly what NextStep.all() lists. Calls are counted, not timed.

static var _defs: DefLibrary = null

var park: Park


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()
	park = Park.new(_defs, 11)
	park.scenario.start(park, _defs.scenarios.get("sandbox_meadow"))


## 30 small rides wherever they fit, open for a month with no riders, and 40
## guests, so every ride is one the few riders line looks at.
func _busy_park() -> void:
	var w: World = park.world
	for y: int in range(2, w.height - 4, 4):
		for x: int in range(2, w.width - 4, 4):
			if park.rides.ids.size() >= 30:
				break
			var cmd: Dictionary = RideArea.ride_place("carousel", x, y, 0)
			if park.check(cmd).ok:
				park.execute(cmd)
	assert_true(park.rides.ids.size() >= 30, "30 rides placed (%d)" % park.rides.ids.size())
	park.clock.tick = SimClock.TICKS_PER_MONTH * 2
	for i: int in 40:
		park.guests._spawn(park, park.clock.tick)
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		r.state = Ride.State.OPEN
		r.opened_tick = 0
		r.riders_this_month = 0
		r.riders_last_month = 0


func test_one_update_does_one_small_part_in_a_park_of_30_rides() -> void:
	_busy_park()
	var guests: int = park.guests.ids.size()
	assert_true(guests >= NextStep.GUESTS_FOR_FEW_RIDERS, "enough guests for the few riders line (%d)" % guests)
	NextStep.counted_ride_steps = 0
	NextStep.counted_why_not = 0
	NextStep.all(park)
	assert_true(NextStep.counted_ride_steps >= 30, "a whole read makes every ride's step")
	assert_true(NextStep.counted_why_not >= 1, "and counts guests")
	var watch: NextStepWatch = NextStepWatch.new()
	watch.update(park, 0, false)
	var most_steps: int = 0
	var most_counts: int = 0
	var counts: int = 0
	for f: int in 900:
		NextStep.counted_ride_steps = 0
		NextStep.counted_why_not = 0
		watch.update(park, 16 * (f + 1), false)
		most_steps = maxi(most_steps, NextStep.counted_ride_steps)
		most_counts = maxi(most_counts, NextStep.counted_why_not)
		counts += NextStep.counted_why_not
	assert_true(most_steps <= 2, "at most one ride's step plus the one on show per update (%d)" % most_steps)
	assert_true(most_counts <= 1, "at most one guest count or slice per update (%d)" % most_counts)
	assert_true(counts >= 1, "the few riders line still counts")


func test_the_kept_parts_list_what_a_whole_read_lists() -> void:
	_busy_park()
	var watch: NextStepWatch = NextStepWatch.new()
	var now: int = 0
	# Long steps of time, so every ride's count comes round.
	for f: int in 400:
		now += NextStepWatch.WHOLE_COUNT_MS + 10
		watch.update(park, now, false)
	var kept: Array = watch._list(park).map(func(s: Dictionary) -> String: return str(s["id"]))
	var whole: Array = NextStep.all(park).map(func(s: Dictionary) -> String: return str(s["id"]))
	assert_eq(kept, whole)
