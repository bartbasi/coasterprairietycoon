# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The guest update runs once every BEAT seconds (GuestStore.UPDATE_TICKS)
## and counts BEAT seconds: each guest on its own tick, never skipped or run
## twice whatever the guest does, the needs at the same rates as once a
## second, the odd counters still met, and a save between two updates loads
## to the same park.

const BusyPark: GDScript = preload("res://tests/sim/busy_park.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
## The month end run: 48 s from 12 s before the month ends. In the busy park
## a fireworks show holds its watchers still until tick 9900 (DESIGN 19.4),
## so the run goes on past the show to see them walk again.
const RUN_TICKS: int = 960


## Counts the ticks of every guest's update. Only adds a record.
class CountingGuests extends GuestStore:
	var ticks_of: Dictionary = {}

	func _second(park: Park, g: Guest, now: int) -> void:
		var list: PackedInt32Array = ticks_of.get(g.id, PackedInt32Array())
		list.append(now)
		ticks_of[g.id] = list
		super(park, g, now)


## The busy park's guests moved into a counting store, as a load would.
func _counting(park: Park) -> CountingGuests:
	var store: CountingGuests = CountingGuests.new()
	assert_true(store.from_dict(park, park.guests.to_dict()), "guests moved")
	park.guests = store
	store.after_load(park)
	return store


func test_every_guest_updates_once_each_window_through_a_month_end() -> void:
	var made: Dictionary = BusyPark.make(1, SimClock.TICKS_PER_MONTH - 240, true)
	var park: Park = made["park"]
	var store: CountingGuests = _counting(park)
	# Each guest's node and goal at the start, and whether either changed at
	# some tick of the run.
	var at_start: Dictionary[int, Vector2i] = {}
	for id: int in store.ids:
		var g0: Guest = store.by_id[id]
		at_start[id] = Vector2i(g0.node, int(g0.goal))
	var moved: Dictionary[int, bool] = {}
	var start: int = park.clock.tick
	var month: int = park.clock.month()
	for i: int in RUN_TICKS:
		park.tick()
		park.events.drain()
		for id: int in store.ids:
			if moved.has(id) or not at_start.has(id):
				continue
			var g1: Guest = store.by_id[id]
			if Vector2i(g1.node, int(g1.goal)) != at_start[id]:
				moved[id] = true
	assert_ne(park.clock.month(), month, "the run crossed a month end")
	var checked: int = 0
	var changed: int = 0
	for id: int in store.ticks_of.keys():
		var list: PackedInt32Array = store.ticks_of[id]
		for k: int in list.size():
			assert_eq(list[k] % GuestStore.UPDATE_TICKS, id % GuestStore.UPDATE_TICKS, "guest %d on its own tick" % id)
			if k > 0:
				assert_eq(list[k] - list[k - 1], GuestStore.UPDATE_TICKS, "guest %d: one update a window" % id)
		var g: Guest = store.by_id.get(id)
		# A guest inside the whole run had all of its updates.
		if g != null and g.inside and g.arrived_tick < start - GuestStore.UPDATE_TICKS:
			assert_eq(list.size(), RUN_TICKS / GuestStore.UPDATE_TICKS, "guest %d: none lost" % id)
			checked += 1
			if moved.has(id):
				changed += 1
	assert_true(checked > 20, "many guests checked: %d" % checked)
	# Guards that the park was really alive through the run, so the update
	# counts above prove something: at least half of the guests inside the
	# whole time walked to another node or took up another goal.
	assert_true(changed * 2 >= checked, "guests that moved or changed goal: %d of %d" % [changed, checked])


func test_a_guest_added_in_the_middle_updates_on_its_own_tick() -> void:
	var park: Park = Fixture.make_park()
	var store: CountingGuests = CountingGuests.new()
	park.guests = store
	for i: int in 17:
		park.tick()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	for i: int in 3 * GuestStore.UPDATE_TICKS:
		park.tick()
	var list: PackedInt32Array = store.ticks_of.get(g.id, PackedInt32Array())
	assert_eq(list.size(), 3)
	assert_true(list[0] - 17 <= GuestStore.UPDATE_TICKS, "first update within a window: %d" % list[0])
	assert_eq(list[0] % GuestStore.UPDATE_TICKS, g.id % GuestStore.UPDATE_TICKS)


## The needs move BEAT seconds at a time, so over whole windows they come out
## as at once a second: hunger 800 a second, restroom 300, a walker's energy
## 400 down.
func test_needs_keep_their_rates_per_second() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.state = Guest.State.WALKING
	g.hunger = 100000
	g.restroom = 100000
	g.energy = 900000
	g.nausea = 0
	park.weather.temperature = 20
	# Ten updates, on the guest's own ticks.
	for i: int in 10 * GuestStore.UPDATE_TICKS:
		park.clock.tick += 1
		if park.clock.tick % GuestStore.UPDATE_TICKS == g.id % GuestStore.UPDATE_TICKS:
			park.guests._second(park, g, park.clock.tick)
	var done_s: int = 10 * GuestStore.BEAT
	assert_eq(g.hunger, 100000 + 800 * done_s, "hunger")
	assert_eq(g.restroom, 100000 + 300 * done_s, "restroom")
	assert_eq(g.energy, 900000 - 400 * done_s, "energy")


## Queue patience counts in seconds and may be odd: the guest gives up at its
## first update after 1.5 times its patience, never later than one update.
func test_an_odd_patience_is_met_within_one_update() -> void:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, placed.error)
	if not placed.ok:
		return
	var ride: Ride = park.rides.ride(int(placed.data["id"]))
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.max_visit_s = 100000
	g.state = Guest.State.QUEUING
	g.goal = Guest.Goal.RIDE
	g.goal_id = ride.id
	# 1.5 x 101 = 151.5: out at the first update past 151 s.
	g.patience_s = 101
	g.queue_start_tick = 0
	ride.queue.append(g.id)
	var gave_up: int = -1
	var tick: int = g.id % GuestStore.UPDATE_TICKS
	while tick < 200 * SimClock.TICKS_PER_SECOND:
		park.clock.tick = tick
		park.guests._second(park, g, tick)
		if g.state != Guest.State.QUEUING:
			gave_up = tick
			break
		tick += GuestStore.UPDATE_TICKS
	assert_true(gave_up > 0, "gave up")
	var first_over: int = 152 * SimClock.TICKS_PER_SECOND
	assert_true(gave_up >= first_over and gave_up < first_over + GuestStore.UPDATE_TICKS, "gave up at tick %d" % gave_up)
	assert_false(ride.queue.has(g.id))


## A save on a tick between two updates loads to the same park, and both go
## on the same.
func test_a_save_between_two_updates_plays_the_same() -> void:
	var made: Dictionary = BusyPark.make(2, SimClock.TICKS_PER_DAY * 2 + 17, true)
	var park: Park = made["park"]
	assert_ne(park.clock.tick % GuestStore.UPDATE_TICKS, 0, "between updates")
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var loaded: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(loaded, SaveStore.last_error)
	if loaded == null:
		return
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(park), "the same on load")
	for p: Park in [park, loaded]:
		for i: int in 3 * GuestStore.UPDATE_TICKS + 7:
			p.tick()
			p.events.drain()
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(park), "the same after")
