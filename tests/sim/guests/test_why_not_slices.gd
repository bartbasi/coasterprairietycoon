# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The count of why guests skip a ride, spread over slices of the guests
## (why_not_start and why_not_add, for the next step hint): any slicing adds
## up to the same as the whole count, and none of it changes the park.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


func _carousel(park: Park) -> Ride:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, "placed: %s" % placed.error)
	if not placed.ok:
		return null
	var id: int = int(placed.data["id"])
	assert_true(park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2)).ok, "exit")
	assert_true(park.execute(RideArea.ride_open(id)).ok, "opened")
	return park.rides.ride(id)


## Guests of every kind: fits, too intense, too sickening, too poor, afraid,
## out of sight, no way there, outside the park.
func _crowd(park: Park, ride: Ride, rng: RandomNumberGenerator) -> void:
	park.world.add_path(Vector2i(2, 2), 0, -1, PathNode.KIND_PATH, "paved")
	var tiles: Array[Vector2i] = [Vector2i(12, 14), Vector2i(12, 16), Vector2i(8, 14), Vector2i(18, 14), Vector2i(12, 9), Vector2i(2, 2)]
	for i: int in 60:
		var g: Guest = Fixture.guest_on(park, tiles[rng.randi_range(0, tiles.size() - 1)])
		g.intensity_low = 0
		g.intensity_high = 600
		g.max_visit_s = 100000
		g.nausea_class = 3
		# Came after the crash below, so not afraid of it.
		g.arrived_tick = 1000 + RideStore.CRASH_FEAR_TICKS + 1
		match rng.randi_range(0, 7):
			0:
				g.intensity_high = 10
			1:
				g.nausea_class = 0
			2:
				g.cash = 0
			3:
				g.arrived_tick = 0
			4:
				g.items.append(GuestStore.ITEM_MAP)
			5:
				g.inside = false
			6:
				g.rides_ridden[ride.id] = 1
	ride.last_crash_tick = 1000
	ride.nausea = 400


func test_any_slicing_adds_up_to_the_whole_count() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	_crowd(park, ride, rng)
	var before: String = SaveStore.state_hash(park)
	var whole: Dictionary = park.guests.why_not(park, ride.id)
	var reasons: int = 0
	for key: String in GuestStore.WHY_REASONS:
		if int(whole[key]) > 0:
			reasons += 1
	assert_true(reasons >= 4, "the crowd has many reasons: %s" % str(whole))
	assert_eq(int(whole["total"]), park.guests.in_order().filter(func(g: Guest) -> bool: return g.inside).size())
	var n: int = park.guests.ids.size()
	for size: int in [1, 3, 7, 40, n, n + 5]:
		var out: Dictionary = park.guests.why_not_start(park, ride.id)
		var at: int = 0
		while at < n:
			park.guests.why_not_add(park, ride.id, out, at, at + size)
			at += size
		assert_eq(out, whole, "slices of %d" % size)
	# Odd bounds: below 0, past the end, empty and backwards are fine.
	var odd: Dictionary = park.guests.why_not_start(park, ride.id)
	park.guests.why_not_add(park, ride.id, odd, -5, 10)
	park.guests.why_not_add(park, ride.id, odd, 10, 10)
	park.guests.why_not_add(park, ride.id, odd, 30, 20)
	park.guests.why_not_add(park, ride.id, odd, 10, n + 100)
	assert_eq(odd, whole, "odd bounds")
	assert_eq(SaveStore.state_hash(park), before, "a pure read")


func test_a_ride_that_is_gone_counts_nobody() -> void:
	var park: Park = Fixture.make_park()
	var out: Dictionary = park.guests.why_not_start(park, 9999)
	park.guests.why_not_add(park, 9999, out, 0, 100)
	assert_eq(int(out["total"]), 0)
	assert_false(bool(out["open"]))
