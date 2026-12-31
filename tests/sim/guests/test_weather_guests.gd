# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Weather on guests and what counts as covered (DESIGN 16.4, 7.6, 7.12),
## the scenery happiness row (7.6, 18.4) and T38, T40 to T43.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Track: GDScript = preload("res://tests/track/track_fixtures.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND


func _steady(g: Guest, happiness: int = 800000) -> void:
	g.hunger = 0
	g.thirst = 0
	g.restroom = 0
	g.nausea = 0
	g.energy = 1000000
	g.happiness = happiness
	g.state = Guest.State.WANDERING


## The guest's next once-a-second update on its beat, when happiness
## changes by two seconds' worth (GuestStore.BEAT). Returns the change.
func _second(park: Park, g: Guest) -> int:
	var before: int = g.happiness
	park.clock.tick += SECOND
	if not GuestStore.on_beat(g, park.clock.tick):
		park.clock.tick += SECOND
	park.guests._second(park, g, park.clock.tick)
	return g.happiness - before


func _count(g: Guest, id: String) -> int:
	var n: int = 0
	for t: Dictionary in g.thoughts:
		if t["id"] == id:
			n += 1
	return n


## Sets the ground at the four corners of a tile.
func _raise(park: Park, tile: Vector2i, h: int) -> void:
	for c: Vector2i in [tile, tile + Vector2i(1, 0), tile + Vector2i(0, 1), tile + Vector2i(1, 1)]:
		park.world.set_corner(c.x, c.y, h)


func test_a_tunnel_or_a_roof_covers_a_path_piece() -> void:
	var park: Park = Fixture.make_park()
	var under: int = Fixture.node_at(park, Vector2i(12, 12))
	var open: int = Fixture.node_at(park, Vector2i(12, 10))
	park.services.refresh(park)
	assert_false(park.services.covered_node(under))
	_raise(park, Vector2i(12, 12), 6)
	park.services.mark_dirty()
	park.services.refresh(park)
	assert_true(park.services.covered_node(under), "the terrain pokes through: a tunnel")
	assert_true(park.services.tunnel_node(under))
	assert_false(park.services.covered_node(open))
	# A roof above the deck, put straight into the world: placing scenery by
	# command keeps it on the ground today.
	park.world.add_scenery("fair_roof_canopy", Vector2i(12, 10), 1, 0, 3, 5, 3, 0, 0, false)
	park.services.mark_dirty()
	park.services.refresh(park)
	assert_true(park.services.covered_node(open), "under a roof")
	assert_false(park.services.tunnel_node(open), "a roof is not a tunnel")


func test_rain_soaks_guests_outdoors_and_not_under_cover() -> void:
	var park: Park = Fixture.make_park()
	park.weather.kind = Weather.Kind.HEAVY_RAIN
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	park.services.refresh(park)
	_steady(g)
	var change: int = _second(park, g)
	assert_true(change == -1200 or change == -1200 - 5000, "heavy rain outdoors: %d" % change)
	_raise(park, Vector2i(12, 12), 6)
	park.services.mark_dirty()
	park.services.refresh(park)
	_steady(g)
	assert_eq(_second(park, g), 0, "in a tunnel the rain does not reach")


func test_an_umbrella_opens_when_the_rain_finds_the_guest() -> void:
	var park: Park = Fixture.make_park()
	park.services.refresh(park)
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	g.items.append(GuestStore.ITEM_UMBRELLA)
	park.weather.kind = Weather.Kind.LIGHT_RAIN
	_steady(g)
	assert_eq(_second(park, g), 5000, "T41 is +5 and the rain costs nothing")
	assert_true(g.umbrella_open)
	_steady(g)
	assert_eq(_second(park, g), 0, "T41 once while it stays open")
	park.weather.kind = Weather.Kind.SUNNY
	_steady(g)
	_second(park, g)
	assert_false(g.umbrella_open, "closed when the rain stops")
	assert_eq(_count(g, "T41"), 1)
	assert_eq(_count(g, "T40"), 0)


func test_hot_and_cold_days_make_guests_say_so() -> void:
	var park: Park = Fixture.make_park()
	park.services.refresh(park)
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	park.weather.temperature = 30
	# Each call is one beat, two seconds: 200 calls are 400 seconds.
	for i: int in 200:
		_steady(g)
		_second(park, g)
	assert_eq(_count(g, "T42"), 1, "once per 600 s at 1% a second")
	assert_eq(_count(g, "T43"), 0)
	park.weather.temperature = 5
	for i: int in 200:
		_steady(g)
		_second(park, g)
	assert_eq(_count(g, "T43"), 1)
	park.weather.temperature = 18
	var shared: int = g.thoughts.size()
	for i: int in 350:
		_steady(g)
		_second(park, g)
	assert_eq(g.thoughts.size(), shared, "a mild day: nothing to say")


func test_beautiful_scenery_cheers_guests_and_t38() -> void:
	var park: Park = Fixture.make_park()
	park.services.refresh(park)
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 12))
	_steady(g)
	assert_eq(_second(park, g), 0, "no scenery yet")
	for t: Vector2i in [Vector2i(13, 11), Vector2i(13, 12), Vector2i(13, 13)]:
		park.world.add_scenery("fair_roof_canopy", t, 1, 0, 0, 4, 12, 0, 0, false)
	assert_true(park.world.scenery_near(Vector2i(12, 12)) >= 30)
	var gains: Dictionary[int, int] = {}
	# 140 beats are 280 seconds, inside the 300 s wait of a thought.
	for i: int in 140:
		_steady(g)
		var change: int = _second(park, g)
		gains[change] = gains.get(change, 0) + 1
	assert_true(gains.has(400), "+0.2 a second")
	assert_true(gains.has(400 + 10000), "T38 once in a while (+10)")
	assert_eq(_count(g, "T38"), 1, "once per 300 s")
	_steady(g, 900000)
	assert_eq(_second(park, g), 0, "not at 900 or more")


func test_a_tracked_ride_deep_underground_is_covered() -> void:
	var park: Park = Track.park()
	var r: Ride = Track.layout(park, 10, 10, 0, Track.hill(2))
	assert_not_null(r)
	if r == null:
		return
	park.services.mark_dirty()
	park.services.refresh(park)
	assert_false(park.services.ride_covered(r), "open to the sky")
	for y: int in park.world.height + 1:
		for x: int in park.world.width + 1:
			park.world.set_corner(x, y, 60)
	park.services.mark_dirty()
	park.services.refresh(park)
	assert_true(park.services.ride_covered(r), "every piece under the ground")
	var flat: Ride = Ride.new()
	flat.def = RideDef.new()
	flat.def.covered = true
	assert_true(park.services.ride_covered(flat), "a flat ride whose definition says so")


## Review L5: the cover is judged again only for what changed, and always
## agrees with a cache built from scratch.
func test_the_cover_cache_agrees_with_a_fresh_one_after_changes() -> void:
	var park: Park = Track.park()
	var r: Ride = Track.layout(park, 10, 10, 0, Track.hill(2))
	assert_not_null(r)
	if r == null:
		return
	var z: int = park.world.corner(2, 6)
	var undo: Array = []
	var steps: Array[Callable] = [
		func() -> void: park.world.add_scenery("fair_tree_ball", Vector2i(2, 2), 1, 0, 0, 4, 3, 0, 0, false),
		func() -> void: assert_true(park.execute(WorldArea.path_place([[2, 6, z, -1], [3, 6, z, -1]], PathNode.KIND_PATH, "paved")).ok),
		func() -> void:
			var removed: CommandResult = park.execute(WorldArea.path_remove([park.world.paths.ids[park.world.paths.ids.size() - 1]]))
			assert_true(removed.ok)
			undo.append_array(removed.inverse),
		func() -> void:
			for command: Variant in undo:
				assert_true(park.execute(command).ok, "undo"),
		func() -> void:
			for y: int in park.world.height + 1:
				for x: int in park.world.width + 1:
					park.world.set_corner(x, y, 60),
		func() -> void: park.world.add_scenery("fair_roof_canopy", Vector2i(3, 3), 1, 0, 3, 5, 3, 0, 0, false),
	]
	park.services.refresh(park)
	for step: Callable in steps:
		step.call()
		park.services.mark_dirty()
		park.services.refresh(park)
		var fresh: ServiceCache = ServiceCache.new()
		fresh.refresh(park)
		assert_eq(park.services.ride_covered(r), fresh.ride_covered(r))
		assert_eq(park.services._covered, fresh._covered)
	assert_true(park.services.ride_covered(r), "deep under the ground in the end")
