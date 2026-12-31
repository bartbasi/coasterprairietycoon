# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The one tap plan stays quick on the biggest maps (review M2), and its
## shortcuts give the same answers as the rules they stand for.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

const MS_AVERAGE: float = 50.0
## A plan that needs the long try (no limit to the way's length, RideLink
## MAX_WAY) on these maps: measured 0.4 s at the median and 0.7 s on average
## on the dev machine, for ways of 60 to 200 tiles. It runs in slices, so
## this is time spent looking, not a frozen frame.
const MS_AVERAGE_LONG: float = 2000.0


## The quick sum from the four corners in RideLink._shape_cost against the
## world's own rules, on rough ground with water and land not owned.
func test_the_quick_ground_check_follows_the_rules() -> void:
	var p: Park = Park.new(Fixture.library(), 5)
	var w: World = p.world
	w.setup(16, 16, 4)
	w.set_owned_rect(Rect2i(0, 0, 16, 16), true)
	w.set_owned_rect(Rect2i(12, 0, 4, 4), false)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	for y: int in 17:
		for x: int in 17:
			w.set_corner(x, y, rng.randi_range(2, 10))
	for k: int in 12:
		var t: Vector2i = Vector2i(rng.randi_range(0, 15), rng.randi_range(0, 15))
		w.set_water(t, w.tile_low(t) + rng.randi_range(0, 2))
	w.add_scenery("tree_test", Vector2i(3, 3), 1, 0, w.tile_top(Vector2i(3, 3)), w.tile_top(Vector2i(3, 3)) + 6, 0, 0, 0, false)
	var checked: int = 0
	var bad: PackedStringArray = PackedStringArray()
	for dig: bool in [false, true]:
		w.underground = dig
		for y: int in 16:
			for x: int in 16:
				var t: Vector2i = Vector2i(x, y)
				for z: int in range(0, 22):
					for slope: int in range(-1, 4):
						var want: int = -1
						var top: int = z + (PathNode.SLOPE_RISE if slope >= 0 else 0) + PathNode.CLEARANCE
						if WorldArea.ground_error(w, t, z, slope) == "" and w.element_blocker(t, z, top).is_empty():
							var lift: int = w.deck_elevation(t, z, slope)
							if lift <= RideLink.MAX_LIFT:
								want = lift * RideLink.LIFT_COST + (RideLink.TUNNEL_COST if dig and Underground.is_tunnel(w, t, z, slope) else 0)
						var got: int = RideLink._shape_cost(p, t, z, slope, {})
						checked += 1
						if got != want and bad.size() < 10:
							bad.append("%s z %d slope %d dig %s: %d, rules say %d" % [t, z, slope, dig, got, want])
	assert_eq(checked, 2 * 16 * 16 * 22 * 5)
	assert_eq(bad.size(), 0, " | ".join(bad))


## Carousels with no gates over a grid on the three biggest maps: a plan the
## first try makes (no "Lays" in its words) takes under MS_AVERAGE on
## average, and every plan under MS_AVERAGE_LONG. The slowest are printed.
func test_plans_stay_quick_on_the_biggest_maps() -> void:
	var lib: DefLibrary = Fixture.library()
	var total: float = 0.0
	var count: int = 0
	var short_total: float = 0.0
	var short_count: int = 0
	var slow: Array = []
	for id: String in ["s19_driftwood_delta", "s20_starlight_exposition", "s16_cinderpeak_caldera"]:
		var park: Park = Park.new(lib, 1)
		park.scenario.start(park, lib.scenarios.get(id))
		park.finance.add(park, "L01", 50000000)
		var w: World = park.world
		assert_true(w.width >= 128, "%s is a big map" % id)
		# A grid over the whole map, and a closer one round the park gate,
		# where the first try joins most rides.
		var spots: Array[Vector2i] = []
		for y: int in range(4, w.height - 4, 24):
			for x: int in range(4, w.width - 4, 24):
				spots.append(Vector2i(x, y))
		for y: int in range(w.gate_tile.y - 30, w.gate_tile.y + 31, 10):
			for x: int in range(w.gate_tile.x - 30, w.gate_tile.x + 31, 10):
				if w.in_map(Vector2i(x, y)):
					spots.append(Vector2i(x, y))
		for at: Vector2i in spots:
			var x: int = at.x
			var y: int = at.y
			var placed: CommandResult = park.execute(RideArea.ride_place("carousel", x, y, 0))
			if not placed.ok:
				continue
			var t0: int = Time.get_ticks_usec()
			var made: Dictionary = RideLink.plan(park, int(placed.data["id"]))
			var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
			total += ms
			count += 1
			if not str(made["note"]).contains("Lays"):
				short_total += ms
				short_count += 1
			slow.append([snappedf(ms, 0.1), id.left(3), Vector2i(x, y)])
			for c: Dictionary in placed.inverse:
				park.execute(c)
	slow.sort()
	slow.reverse()
	print("    %d plans, %.1f ms on average, %d of the first try %.1f ms, slowest %s" % [count, total / maxf(1.0, count), short_count, short_total / maxf(1.0, short_count), str(slow.slice(0, 4))])
	assert_true(count >= 15, "enough rides placed: %d" % count)
	assert_true(short_count >= 5, "enough plans of the first try: %d" % short_count)
	assert_true(short_total / maxf(1.0, short_count) < MS_AVERAGE, "under %.0f ms a plan of the first try on average" % MS_AVERAGE)
	assert_true(total / maxf(1.0, count) < MS_AVERAGE_LONG, "under %.0f ms a plan on average" % MS_AVERAGE_LONG)


## The steps to the nearest path, as the crow walks, on a map that is not
## square: the two sweeps in RideLink._distances against a plain count.
func test_steps_to_the_nearest_path() -> void:
	var p: Park = Park.new(Fixture.library(), 6)
	var w: World = p.world
	w.setup(23, 17, 4)
	w.set_owned_rect(Rect2i(0, 0, 23, 17), true)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	var at: Array[Vector2i] = []
	for k: int in 5:
		var t: Vector2i = Vector2i(rng.randi_range(0, 22), rng.randi_range(0, 16))
		if not at.has(t):
			at.append(t)
			w.add_path(t, 4, -1, PathNode.KIND_PATH, "paved")
	var far: PackedInt32Array = RideLink._distances(p, {}, null)
	assert_eq(far.size(), 23 * 17)
	var bad: int = 0
	for y: int in 17:
		for x: int in 23:
			var want: int = 999
			for t: Vector2i in at:
				want = mini(want, absi(t.x - x) + absi(t.y - y))
			if far[y * 23 + x] != want:
				bad += 1
	assert_eq(bad, 0, "every tile counts its steps right")
