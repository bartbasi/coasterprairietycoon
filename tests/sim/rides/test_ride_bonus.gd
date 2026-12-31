# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ride excitement bonuses from scenery, tunnels, water and theme
## (DESIGN 18.5, RATINGS 9).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Track: GDScript = preload("res://tests/track/track_fixtures.gd")


## A carousel at (4, 3) with its gates, on the guest fixture's map.
func _flat(park: Park) -> Ride:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 4, 3, 0))
	assert_true(placed.ok, "carousel: %s" % placed.error)
	return park.rides.ride(int(placed.data.get("id", 0)))


func _add(park: Park, def_id: String, tile: Vector2i, value: int) -> int:
	return park.world.add_scenery(def_id, tile, 1, 0, 0, 1, value, 0, 0, false)


func _expected_scenery(s_hundredths: int, n_ride: int) -> int:
	return 120 * s_hundredths / (s_hundredths + 800 * n_ride)


func test_no_scenery_no_bonus() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _flat(park)
	var res: Dictionary = RideBonus.compute(park, r)
	assert_eq(int(res["total"]), 0)
	assert_eq(res["theme"], "")


func test_scenery_near_a_flat_ride_raises_its_excitement() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _flat(park)
	var plain: int = r.excitement
	var n: int = RideBonus.ride_tiles(park, r).size()
	_add(park, "fair_booth", Vector2i(2, 2), 10)
	_add(park, "fountain_large", Vector2i(2, 3), 12)
	_add(park, "fountain_large", Vector2i(20, 20), 12)
	var res: Dictionary = RideBonus.compute(park, r)
	var parts: PackedInt32Array = res["parts"]
	assert_eq(parts[0], _expected_scenery(2200, n), "far scenery does not count")
	park.rides.set_bonus(r, int(res["total"]))
	assert_eq(r.bonus, parts[0])
	assert_eq(r.excitement, plain + r.bonus, "flat ratings take the bonus")


func test_the_tile_cap_and_the_identical_item_rule() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _flat(park)
	var n: int = RideBonus.ride_tiles(park, r).size()
	# Two items on one tile: capped at 12.
	_add(park, "fair_booth", Vector2i(1, 1), 10)
	_add(park, "fair_organ", Vector2i(1, 1), 10)
	var capped: PackedInt32Array = RideBonus.compute(park, r)["parts"]
	assert_eq(capped[0], _expected_scenery(1200, n))
	# Eight more fair booths, one per tile: the first 6 booths (the one above
	# included) count in full, the rest at 25%.
	for x: int in range(2, 10):
		_add(park, "fair_booth", Vector2i(x, 1), 1)
	var parts: PackedInt32Array = RideBonus.compute(park, r)["parts"]
	var s: int = 1200 + 5 * 100 + 3 * 25
	assert_eq(parts[0], _expected_scenery(s, n))


func test_a_wilted_bed_counts_a_quarter() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _flat(park)
	var n: int = RideBonus.ride_tiles(park, r).size()
	var id: int = _add(park, "flower_bed", Vector2i(2, 2), 8)
	park.world.set_wilted(id, true)
	assert_eq((RideBonus.compute(park, r)["parts"] as PackedInt32Array)[0], _expected_scenery(200, n))


func test_a_themed_region_and_the_flat_cap() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _flat(park)
	var x: int = 0
	for y: int in range(0, 10):
		for dx: int in range(0, 2):
			var def_id: String = ["fair_booth", "fair_organ", "fair_light_arch"][(y + dx) % 3]
			_add(park, def_id, Vector2i(dx, y), 12)
			x += 1
	var res: Dictionary = RideBonus.compute(park, r)
	var parts: PackedInt32Array = res["parts"]
	assert_eq(res["theme"], "fairground", "all one theme and S of 100 or more")
	assert_eq(parts[3], 30)
	assert_eq(int(res["total"]), mini(80, parts[0] + parts[1] + parts[2] + parts[3]), "flat rides cap at 0.8")


func test_water_beside_a_ride() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _flat(park)
	var dry: int = (RideBonus.compute(park, r)["parts"] as PackedInt32Array)[2]
	assert_eq(dry, 0)
	var top: int = 99
	for t: Vector2i in r.tiles:
		top = mini(top, t.y)
	for x: int in range(0, 12):
		park.world.set_water(Vector2i(x, top - 1), 2)
	assert_true(park.world.is_water(Vector2i(4, top - 1)))
	var n_water: int = RideBonus.water_tiles(park, r, RideBonus.ride_tiles(park, r))
	assert_true(n_water > 0, "tiles within 1 of the water")
	assert_eq((RideBonus.compute(park, r)["parts"] as PackedInt32Array)[2], 40 * n_water / (n_water + 10))


func test_a_new_item_updates_the_bonus_at_the_next_second() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _flat(park)
	for i: int in 2 * SimClock.TICKS_PER_SECOND:
		park.tick()
	while not park.clock.is_second():
		park.tick()
	park.tick()
	assert_eq(r.bonus, 0)
	assert_false(r.bonus_dirty)
	assert_true(park.execute(WorldArea.scenery_place("fountain_large", 2, 2, 0)).ok)
	for i: int in SimClock.TICKS_PER_SECOND - 1:
		park.tick()
	# Found dirty at the second boundary, worked out on the ride's own tick
	# of the second after it (ride id mod 20).
	for i: int in r.id % SimClock.TICKS_PER_SECOND:
		park.tick()
	assert_eq(r.bonus, 0, "not before its tick")
	park.tick()
	assert_true(r.bonus > 0, "worked out on its tick")
	assert_eq(r.excitement, RideMath.flat_ratings(r.def, r.duration_s, r.power, r.bonus)[0])


func test_a_tracked_ride_gets_the_bonus_on_top_of_its_test() -> void:
	var park: Park = Track.park()
	var r: Ride = Track.layout(park, 10, 10, 0, Track.hill(2))
	assert_not_null(r)
	if r == null:
		return
	Track.run_test(park, r.id)
	assert_false(r.needs_test)
	var tested: int = r.excitement
	park.rides.set_bonus(r, 60)
	assert_eq(r.excitement, tested + 60)
	park.rides.set_bonus(r, 20)
	assert_eq(r.excitement, tested + 20)
	park.rides.set_bonus(r, 0)
	assert_eq(r.excitement, tested)


func test_track_under_the_ground_counts_as_tunnel() -> void:
	var park: Park = Track.park()
	var r: Ride = Track.layout(park, 10, 10, 0, Track.hill(2))
	assert_not_null(r)
	if r == null:
		return
	assert_eq(RideBonus.tunnel_tiles(park, r), 0)
	for i: int in park.world.corners.size():
		park.world.corners[i] = 60
	var n: int = RideBonus.tunnel_tiles(park, r)
	assert_eq(n, RideBonus.ride_tiles(park, r).size(), "every track tile (no gates yet)")
	var parts: PackedInt32Array = RideBonus.compute(park, r)["parts"]
	assert_eq(parts[1], 50 * n / (n + 8))
	assert_true(int(RideBonus.compute(park, r)["total"]) <= RideBonus.CAP_TRACKED)


func test_the_bonus_survives_a_load() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _flat(park)
	_add(park, "fountain_large", Vector2i(2, 2), 12)
	for i: int in SimClock.TICKS_PER_SECOND + 1:
		park.tick()
	assert_true(r.bonus > 0)
	var text: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), park.defs)
	assert_not_null(q, SaveStore.last_error)
	if q == null:
		return
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park))
	for i: int in SimClock.TICKS_PER_SECOND:
		park.tick()
		q.tick()
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(park), "worked out again after the load, same result")
	assert_eq(q.rides.ride(r.id).bonus, r.bonus)


# The story ride's scenes (RATINGS 9.2) ------------------------------------

const StoryScenes = preload("res://src/models/trains/story_scenes.gd")
## The layout the story scene art is checked on (tests/render/test_story_scenes.gd).
const STORY_CARS: Array = ["straight", "straight", "curve_tight_r", "curve_tight_l", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1",
	"slope_m1_0", "straight", "curve_small_r", "straight", "straight", "curve_small_r", "straight", "straight", "straight"]


func _story(def_id: String = "story_ride", pieces: Array = STORY_CARS) -> Array:
	var park: Park = Track.park(96, 2)
	var r: Ride = Track.layout(park, 40, 40, 2, pieces, true, true, def_id)
	return [park, r]


func test_story_ride_scenes_count_double_as_scenery_inside() -> void:
	var made: Array = _story()
	var park: Park = made[0]
	var r: Ride = made[1]
	assert_not_null(r, "the layout builds")
	if r == null:
		return
	var tiles: PackedInt32Array = RideBonus.scene_tiles(park, r)
	assert_eq(tiles.size(), RideBonus.SCENE_COUNT, "this layout has room for every scene")
	var n: int = RideBonus.ride_tiles(park, r).size()
	var s: int = tiles.size() * RideBonus.SCENE_VALUE * 100 * RideBonus.INSIDE_FACTOR
	var res: Dictionary = RideBonus.compute(park, r)
	assert_eq((res["parts"] as PackedInt32Array)[0], _expected_scenery(s, n), "five scenes worth 3, counted twice")
	assert_true(int(res["total"]) > 0)
	assert_eq(res["theme"], "", "scenes carry no theme")


func test_the_scenes_stand_where_the_art_draws_them() -> void:
	var made: Array = _story()
	var park: Park = made[0]
	var r: Ride = made[1]
	if r == null:
		fail("the layout builds")
		return
	var tiles: PackedInt32Array = RideBonus.scene_tiles(park, r)
	var placed: Array[Array] = StoryScenes.places(r.track, 0.0)
	assert_eq(tiles.size(), placed.size(), "one counted scene per drawn scene")
	for k: int in mini(tiles.size(), placed.size()):
		var o: Vector3 = (placed[k][1] as Transform3D).origin
		var drawn: Vector2i = Vector2i(floori(o.x / World.TILE), floori(o.z / World.TILE))
		assert_eq(Vector2i(tiles[k] % park.world.width, tiles[k] / park.world.width), drawn, "scene %d" % k)


func test_more_straights_than_scenes_spread_them_first_to_last() -> void:
	var made: Array = _story()
	var r: Ride = made[1]
	if r == null:
		fail("the layout builds")
		return
	var picked: PackedInt32Array = RideBonus.scene_pieces(r.track)
	var spots: PackedInt32Array = PackedInt32Array()
	for i: int in r.track.segments.size():
		var seg: TrackSegment = r.track.segments[i]
		if seg.flags & TrackSegment.FLAG_STATION == 0 and seg.slope_in == 0 and seg.slope_out == 0 and seg.dir_in == seg.dir_out and seg.length >= RideBonus.SCENE_NEED_M:
			spots.append(i)
	assert_true(spots.size() > RideBonus.SCENE_COUNT, "more straights than scenes: %d" % spots.size())
	assert_eq(picked.size(), RideBonus.SCENE_COUNT)
	assert_eq(picked[0], spots[0], "the first straight")
	assert_eq(picked[picked.size() - 1], spots[spots.size() - 1], "and the last")
	for k: int in range(1, picked.size()):
		assert_true(picked[k] > picked[k - 1], "in track order")
	for i: int in picked:
		assert_eq(r.track.segments[i].flags & TrackSegment.FLAG_STATION, 0, "never the station")
	assert_true(RideBonus.scene_pieces(null).is_empty())


func test_only_the_story_ride_has_scenes() -> void:
	var made: Array = _story("car_ride")
	var park: Park = made[0]
	var r: Ride = made[1]
	assert_not_null(r, "a car ride on the same layout")
	if r == null:
		return
	assert_eq((RideBonus.compute(park, r)["parts"] as PackedInt32Array)[0], 0, "a car ride with no scenery around")


func test_a_scene_tile_caps_at_24_and_the_theme_stays() -> void:
	var park: Park = Fixture.make_park()
	var r: Ride = _flat(park)
	for y: int in range(0, 10):
		for dx: int in range(0, 2):
			var def_id: String = ["fair_booth", "fair_organ", "fair_light_arch"][(y + dx) % 3]
			_add(park, def_id, Vector2i(dx, y), 12)
	var tiles: PackedInt32Array = RideBonus.ride_tiles(park, r)
	var region: PackedByteArray = RideBonus.region_mask(park, tiles)
	var rect: Rect2i = RideBonus.compute(park, r)["rect"]
	var plain: Dictionary = RideBonus.scenery_sum(park, region, rect)
	assert_eq(plain["theme"], "fairground")
	var w: int = park.world.width
	# Thirty scenes on open tiles would be most of S. The theme is judged on
	# the player's scenery, so it stays.
	var inside: PackedInt32Array = PackedInt32Array()
	for k: int in 30:
		inside.append((10 + k / 10) * w + 2 + k % 10)
	var with: Dictionary = RideBonus.scenery_sum(park, region, rect, inside)
	assert_eq(int(with["total"]), int(plain["total"]) + 30 * 600)
	assert_eq(with["theme"], "fairground", "unthemed scenes never take the theme away")
	# Five scenes on one empty tile: 30, capped at 24.
	var one: PackedInt32Array = PackedInt32Array([20 * w + 20, 20 * w + 20, 20 * w + 20, 20 * w + 20, 20 * w + 20])
	assert_eq(int(RideBonus.scenery_sum(park, region, rect, one)["total"]), int(plain["total"]) + 2400)
	# A scene on a tile already holding 12: 18, under the inside cap of 24.
	var other: Park = Fixture.make_park()
	var r2: Ride = _flat(other)
	_add(other, "fountain_large", Vector2i(2, 2), 12)
	var tiles2: PackedInt32Array = RideBonus.ride_tiles(other, r2)
	var rect2: Rect2i = RideBonus.compute(other, r2)["rect"]
	var region2: PackedByteArray = RideBonus.region_mask(other, tiles2)
	assert_eq(int(RideBonus.scenery_sum(other, region2, rect2)["total"]), 1200)
	var full: PackedInt32Array = PackedInt32Array([2 * other.world.width + 2])
	assert_eq(int(RideBonus.scenery_sum(other, region2, rect2, full)["total"]), 1800)
	var twice: PackedInt32Array = PackedInt32Array([2 * other.world.width + 2, 2 * other.world.width + 2, 2 * other.world.width + 2])
	assert_eq(int(RideBonus.scenery_sum(other, region2, rect2, twice)["total"]), 2400, "12 and three scenes: 30, capped at 24")
