# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The long try's guide (RideLink._guide_co): for every tile the least a way
## from there to a path that leads home can cost. It must never say more than
## a real way costs, or the long try would miss the cheapest way; it is kept
## on the world until the paths, the ground or the land change, and goes with
## the park. The words say too far only when the long try gave up for length.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## Slices by work, not by the clock (RideLink.pause_every): the same slices on
## a busy machine. The time a slice takes is the bench's to measure.
const PAUSE_EVERY: int = 20


func before_each() -> void:
	RideLink.pause_every = PAUSE_EVERY


func after_each() -> void:
	RideLink.pause_every = 0
	RideLink.forget()


func _start(id: String) -> Park:
	var lib: DefLibrary = Fx.library()
	var p: Park = Park.new(lib, 1)
	p.scenario.start(p, lib.scenario(id))
	p.finance.add(p, "L01", 50000000)
	RideLink.forget()
	return p


## A carousel on the first spot that takes it, from (x, y) east; 0 for none.
func _carousel(p: Park, x: int, y: int) -> int:
	for k: int in 12:
		var placed: CommandResult = p.execute(RideArea.ride_place("carousel", x + k, y, 0))
		if placed.ok:
			return int(placed.data["id"])
	return 0


## The way a plan lays from the entrance to a path that leads home: its queue
## stroke, then the path stroke that goes on from the queue's last piece.
func _entrance_way(plan: Dictionary) -> Array:
	var way: Array = []
	for c: Dictionary in plan.get("commands", []):
		if str(c.get("type", "")) == "path_place" and int(c.get("kind", 0)) == PathNode.KIND_QUEUE:
			way = (c["tiles"] as Array).duplicate()
	if way.is_empty():
		return []
	for c: Dictionary in plan.get("commands", []):
		var tiles: Array = c.get("tiles", [])
		if str(c.get("type", "")) == "path_place" and int(c.get("kind", 0)) == PathNode.KIND_PATH and not tiles.is_empty() and tiles[0] == way[-1]:
			way.append_array(tiles.slice(1))
			break
	return way


## The least each tile can cost, worked out the slow way: every shape at
## every height a piece may take there.
func _slow_floor(p: Park, t: Vector2i) -> int:
	var w: World = p.world
	var loose: Dictionary[int, bool] = {}
	var best: int = -1
	for z: int in range(0, w.tile_top(t) + RideLink.MAX_LIFT + 4):
		for slope: int in [-1, 0, 1, 2, 3]:
			var c: int = RideLink._shape_cost(p, t, z, slope, loose)
			if c < 0:
				continue
			c += RideLink.RAMP_COST if slope >= 0 else 0
			if best < 0 or c < best:
				best = c
	return -1 if best < 0 else RideLink.STEP_COST + best


func test_each_tile_is_priced_at_the_least_any_piece_on_it_costs() -> void:
	# A crater with slopes, lakes and trees, tunnels allowed: the quick price
	# of each tile with nothing on it is the slow one, so the guide is as
	# close as it can be; where things stand it is never more.
	var p: Park = _start("s16_cinderpeak_caldera")
	var w: World = p.world
	var loose: Dictionary[int, bool] = {}
	var kinds: Dictionary[String, int] = {"bare": 0, "sloped": 0, "wet": 0, "things": 0}
	assert_true(w.underground, "tunnels allowed")
	for y: int in range(0, w.height, 4):
		for x: int in range(0, w.width, 4):
			var t: Vector2i = Vector2i(x, y)
			if w.owned[y * w.width + x] != 1 or not w.paths.ids_at(t).is_empty():
				continue
			var quick: int = RideLink._tile_floor(p, t, loose)
			var slow: int = _slow_floor(p, t)
			if not w.has_elements(t):
				assert_eq(quick, slow, "tile %s" % str(t))
			else:
				assert_true(slow < 0 or quick <= slow, "tile %s: %d over %d" % [str(t), quick, slow])
			if w.has_elements(t):
				kinds["things"] += 1
			elif w.is_water(t):
				kinds["wet"] += 1
			elif w.tile_top(t) > w.tile_low(t):
				kinds["sloped"] += 1
			else:
				kinds["bare"] += 1
	for k: String in ["bare", "sloped", "wet", "things"]:
		assert_true(kinds[k] > 0, "some %s tiles: %s" % [k, str(kinds)])


func test_the_guide_never_says_more_than_the_way_found_costs() -> void:
	for spot: Array in [["s20_starlight_exposition", 88, 16], ["s19_driftwood_delta", 76, 4]]:
		var p: Park = _start(str(spot[0]))
		var id: int = _carousel(p, int(spot[1]), int(spot[2]))
		assert_true(id != 0, "a carousel stands on %s" % spot[0])
		if id == 0:
			continue
		var plan: Dictionary = RideLink.plan_ride(p, id, true)
		assert_true(bool(plan["ok"]), str(plan["text"]))
		var guide: PackedInt32Array = RideLink._guide_now(p)
		assert_eq(guide.size(), p.world.width * p.world.height, "the guide is there")
		var way: Array = _entrance_way(plan)
		assert_true(way.size() > RideLink.MAX_WAY, "a long way: %d" % way.size())
		if guide.is_empty() or way.is_empty():
			continue
		# What each piece costs in the search's terms, walls left out (they
		# only add), then what is left after each piece.
		var loose: Dictionary[int, bool] = {}
		var costs: PackedInt32Array = PackedInt32Array()
		var total: int = 0
		for k: int in way.size() - 1:
			var piece: Array = way[k]
			var t: Vector2i = Vector2i(int(piece[0]), int(piece[1]))
			var c: int = RideLink.STEP_COST + (RideLink.RAMP_COST if int(piece[3]) >= 0 else 0) + maxi(0, RideLink._shape_cost(p, t, int(piece[2]), int(piece[3]), loose))
			costs.append(c)
			total += c
		var left: int = total
		for k: int in way.size() - 1:
			left -= costs[k]
			var piece: Array = way[k]
			var g: int = guide[int(piece[1]) * p.world.width + int(piece[0])]
			assert_true(g <= left, "%s piece %d %s: the guide says %d, %d is left" % [spot[0], k, str(piece), g, left])


func test_the_guide_is_kept_until_the_paths_the_ground_or_the_land_change() -> void:
	var p: Park = _start("s20_starlight_exposition")
	var w: World = p.world
	var id: int = _carousel(p, 88, 16)
	var plan: Dictionary = RideLink.plan_ride(p, id, true)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	assert_false(RideLink._guide_now(p).is_empty(), "worked out for the long try")
	# Reading it changes nothing, and nothing else made it go stale.
	RideLink.problem(p, p.rides.ride(id), 0)
	assert_false(RideLink._guide_now(p).is_empty(), "kept")
	# A path piece laid.
	var t: Vector2i = Vector2i(20, 20)
	assert_true(p.execute(WorldArea.path_place([[t.x, t.y, w.tile_top(t), -1]], PathNode.KIND_PATH, "paved")).ok)
	assert_true(RideLink._guide_now(p).is_empty(), "stale after a path")
	RideLink.plan_ride(p, id, true)
	assert_false(RideLink._guide_now(p).is_empty())
	# A corner raised, straight in the arrays as a load would.
	w.corners[30 * (w.width + 1) + 30] += 1
	assert_true(RideLink._guide_now(p).is_empty(), "stale after the ground")
	w.corners[30 * (w.width + 1) + 30] -= 1
	assert_false(RideLink._guide_now(p).is_empty(), "the same ground again")
	# Land given up.
	w.owned[40 * w.width + 40] = 0
	assert_true(RideLink._guide_now(p).is_empty(), "stale after the land")


func test_the_guide_is_small_and_goes_with_the_park() -> void:
	var wr: WeakRef = _planned_and_dropped()
	assert_null(wr.get_ref(), "the park is freed with its guide")


func _planned_and_dropped() -> WeakRef:
	var p: Park = _start("s20_starlight_exposition")
	var id: int = _carousel(p, 88, 16)
	var plan: Dictionary = RideLink.plan_ride(p, id, true)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	var w: World = p.world
	assert_eq(w.width * w.height, 128 * 128)
	assert_eq(w.link_guide.size(), w.width * w.height)
	# One whole number a tile, kept on the world: 64 KB.
	assert_true(w.link_guide.size() * 4 <= 2 * 1024 * 1024, "%d bytes" % (w.link_guide.size() * 4))
	RideLink.forget()
	return weakref(p)


func test_a_long_plan_dropped_while_its_guide_is_worked_out_lets_go() -> void:
	for at: int in [1, 3, 8, 20]:
		var wr: WeakRef = _dropped_after(at)
		assert_null(wr.get_ref(), "the park is freed after a drop at slice %d" % at)


func _dropped_after(slices: int) -> WeakRef:
	var p: Park = _start("s20_starlight_exposition")
	var id: int = _carousel(p, 88, 16)
	var plan: Dictionary = RideLink.plan_ride(p, id, false)
	for k: int in slices - 1:
		if not bool(plan.get("looking", false)):
			break
		plan = RideLink.plan_ride(p, id, false)
	assert_true(bool(plan.get("looking", false)), "still looking after %d slices" % slices)
	RideLink.forget()
	assert_false(RideLink.looking(p, id))
	return weakref(p)


func test_land_that_joins_no_path_says_so_at_once_and_not_too_far() -> void:
	# Only a square of land round the ride is the park's: no way of any
	# length leaves it. The words say why, and come soon.
	var p: Park = _start("s20_starlight_exposition")
	var w: World = p.world
	var id: int = _carousel(p, 88, 16)
	var ride: Ride = p.rides.ride(id)
	var lo: Vector2i = ride.body_tiles()[0]
	for t: Vector2i in ride.body_tiles():
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
	for y: int in w.height:
		for x: int in w.width:
			if x < lo.x - 4 or x > lo.x + 7 or y < lo.y - 4 or y > lo.y + 7:
				w.owned[y * w.width + x] = 0
	RideLink.forget()
	var t0: int = Time.get_ticks_usec()
	var plan: Dictionary = RideLink.plan_ride(p, id, true)
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	assert_false(bool(plan["ok"]))
	assert_eq(str(plan["text"]), "The park's own land doesn't join %s to a path that leads to the park gate. Move it, or buy the land between them." % ride.name)
	# The goal is 1 s (the bench says 40 to 60 ms); a far ceiling here.
	assert_true(ms < 5000.0, "said in %.0f ms" % ms)


func test_a_way_cut_by_water_too_wide_to_bridge_is_not_too_far() -> void:
	# The land goes on, but the ride stands on an island of the park's own
	# land in a lake too deep to stand a footbridge in: no way, of any length.
	var p: Park = _start("sandbox_meadow")
	var w: World = p.world
	var id: int = _carousel(p, 20, 20)
	assert_true(id != 0)
	var ride: Ride = p.rides.ride(id)
	var lo: Vector2i = ride.body_tiles()[0]
	var hi: Vector2i = lo
	for t: Vector2i in ride.body_tiles():
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	var cw: int = w.width + 1
	# A moat 3 tiles wide round an island of 2 tiles beyond the ride, its bed
	# far below and its water far above what a deck may rise.
	for y: int in range(lo.y - 5, hi.y + 6):
		for x: int in range(lo.x - 5, hi.x + 6):
			var inner: bool = x >= lo.x - 2 and x <= hi.x + 2 and y >= lo.y - 2 and y <= hi.y + 2
			if inner:
				continue
			for c: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x, y + 1), Vector2i(x + 1, y + 1)]:
				var ci: Vector2i = c
				var on_island: bool = ci.x >= lo.x - 2 and ci.x <= hi.x + 3 and ci.y >= lo.y - 2 and ci.y <= hi.y + 3
				if not on_island:
					w.corners[ci.y * cw + ci.x] = 0
			w.water[y * w.width + x] = w.tile_top(lo) + RideLink.MAX_LIFT + 4
	RideLink.forget()
	var plan: Dictionary = RideLink.plan_ride(p, id, true)
	assert_false(bool(plan["ok"]))
	assert_ne(str(plan["text"]), "The next path is too far away. Bring a path closer to %s." % ride.name)
	assert_true(str(plan["text"]).length() > 0)
	var guide: PackedInt32Array = RideLink._guide_now(p)
	assert_false(guide.is_empty())
	if not guide.is_empty():
		assert_eq(guide[(lo.y - 1) * w.width + lo.x], RideLink.GUIDE_NONE, "no way off the island")


func test_the_land_steps_see_a_tile_gained_and_another_lost() -> void:
	# The count of owned tiles stays the same; the steps over the park's land
	# (RideLink._land) are worked out again all the same (review round 52).
	var p: Park = _start("s20_starlight_exposition")
	var w: World = p.world
	var id: int = _carousel(p, 88, 16)
	var plan: Dictionary = RideLink.plan_ride(p, id, true)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	assert_eq(RideLink._land_key, RideLink._land_key_now(p), "kept for the land as it is")
	var lost: int = 40 * w.width + 40
	var gained: int = -1
	for i: int in w.owned.size():
		if w.owned[i] != 1:
			gained = i
			break
	assert_true(w.owned[lost] == 1 and gained >= 0)
	var count: int = w.owned.count(1)
	w.owned[lost] = 0
	w.owned[gained] = 1
	assert_eq(w.owned.count(1), count, "the same count")
	assert_ne(RideLink._land_key, RideLink._land_key_now(p), "stale after the swap")
	# The next plan works them out again: the tile lost leads nowhere.
	RideLink.forget()
	RideLink.plan_ride(p, id, true)
	assert_eq(RideLink._land_key, RideLink._land_key_now(p))
	assert_eq(RideLink._land[lost], w.width + w.height)
