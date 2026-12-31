# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Tall rides are seen from further away (DESIGN 7.8, the lead's rule of
## 2026-12-24), and the read that tells the screens why guests skip a ride.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## A carousel east of the main path, open, entrance on the cross path.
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


func _rider(park: Park, tile: Vector2i) -> Guest:
	var g: Guest = Fixture.guest_on(park, tile)
	g.intensity_low = 0
	g.intensity_high = 600
	g.max_visit_s = 100000
	g.hunger = 0
	g.thirst = 0
	g.restroom = 0
	return g


func test_flat_ride_sight_is_32_plus_its_height() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	assert_eq(ride.def.clearance, 7, "carousel height in the roster")
	assert_eq(GuestStore.sight_tiles(park, ride), 39)
	ride.def.clearance = 62
	assert_eq(GuestStore.sight_tiles(park, ride), 94, "a tall tower")


## A guest 39 tiles from the carousel's entrance knows it (32 + 7 m); at 40
## it does not. The first rule (24 for all) refused both.
func test_guest_without_map_knows_a_ride_by_its_height() -> void:
	for case: int in 2:
		var park: Park = Fixture.make_park()
		var ride: Ride = _carousel(park)
		if ride == null:
			return
		Fixture.build_fields(park, [ride.join_node, park.world.gate_node])
		var g: Guest = _rider(park, Vector2i(12, 14))
		# Only the straight line counts, so the test moves the entrance mark.
		ride.entrance = Vector2i(12 + 39 + case, 14)
		park.guests._decide(park, g, park.clock.tick)
		if case == 0:
			assert_eq(g.goal, Guest.Goal.RIDE, "39 tiles: seen")
			assert_eq(g.goal_id, ride.id)
		else:
			assert_ne(g.goal, Guest.Goal.RIDE, "40 tiles: not seen")


func test_stalls_stay_at_24_tiles() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	assert_true(park.guests._knows(g, Vector2i(0, 0), Vector2i(24, 0)))
	assert_false(park.guests._knows(g, Vector2i(0, 0), Vector2i(25, 0)))


func test_tracked_ride_sight_follows_its_built_track() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append_array(Fx.times("straight", 8))
	var r: Ride = Fx.layout(p, 16, 6, p.world.tile_low(Vector2i(16, 6)), ids, true, true, "wooden_coaster")
	assert_not_null(r, "layout")
	if r == null:
		return
	r.entrance = Vector2i(16, 5)
	var top: int = floori(r.track.top())
	assert_true(top >= 6, "the hill is at least 6 m up, got %d" % top)
	assert_eq(GuestStore.sight_tiles(p, r), 32 + top, "flat ground at 0")
	# Ground raised at the entrance: the height counts from there.
	for cx: int in 2:
		for cy: int in 2:
			p.world.set_corner(16 + cx, 5 + cy, 3)
	assert_eq(p.world.tile_low(Vector2i(16, 5)), 3)
	assert_eq(GuestStore.sight_tiles(p, r), 32 + top - 3)
	# Nothing above the ground: 32.
	r.track.segments.clear()
	assert_eq(GuestStore.sight_tiles(p, r), 32)


func test_why_not_counts_each_guest_once_and_changes_nothing() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	# An island path no one can walk to from the rest.
	park.world.add_path(Vector2i(2, 2), 0, -1, PathNode.KIND_PATH, "paved")
	var fits: Guest = _rider(park, Vector2i(12, 14))
	var timid: Guest = _rider(park, Vector2i(12, 15))
	timid.intensity_high = 10
	var broke: Guest = _rider(park, Vector2i(12, 16))
	broke.cash = 0
	var stuck: Guest = _rider(park, Vector2i(2, 2))
	stuck.items.append(GuestStore.ITEM_MAP)
	var outside: Guest = _rider(park, Vector2i(12, 17))
	outside.inside = false
	var before: String = SaveStore.state_hash(park)
	var why: Dictionary = park.guests.why_not(park, ride.id)
	assert_eq(SaveStore.state_hash(park), before, "a pure read")
	assert_eq(int(why["total"]), 4)
	assert_eq(int(why["fits"]), 1)
	assert_eq(int(why["too_intense"]), 1)
	assert_eq(int(why["too_dear"]), 1)
	assert_eq(int(why["no_way"]), 1)
	assert_eq(int(why["unknown"]), 0)
	assert_true(bool(why["open"]))
	# Out of sight for the three without a map; the one with a map still has
	# no way there.
	ride.entrance = Vector2i(12 + 48, 14)
	why = park.guests.why_not(park, ride.id)
	assert_eq(int(why["unknown"]), 3)
	assert_eq(int(why["no_way"]), 1)
	var sum: int = 0
	for key: String in ["unknown", "no_way", "too_intense", "too_sickening", "afraid", "too_dear", "rain", "fits"]:
		sum += int(why[key])
	assert_eq(sum, int(why["total"]), "every guest under one reason")
	assert_eq(int(park.guests.why_not(park, 9999)["total"]), 0, "no such ride")
