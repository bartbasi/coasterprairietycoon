# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Connect for me joins a ride however far the next path is (QA tenth round,
## hype.json and mine.json): no limit to the way's length, the price is the
## brake. A long way lays at most RideLink.QUEUE_TILES of queue, then
## ordinary path that the exit path may share. Gates stay on land; a way may
## cross water on a footbridge. Every case is built in code on the sandbox
## meadow: its park gate at (32, 61), one path north to (32, 52), at height
## 12, and a pond from (37, 2) to (58, 19).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## The tester's first coaster (hype.json): a family coaster whose station
## runs east from (42, 20) on the pond's south shore, its loop over the pond.
const COMET: Array = [
	["slope_0_1", "lift"], ["slope_1_1", "lift"], ["slope_1_1", "lift"], ["slope_1_1", "lift"], ["slope_1_1", "lift"], ["slope_1_0", "lift"],
	["bank_0_l1", ""], ["curve_medium_l_b1", ""], ["bank_l1_0", ""], ["curve_medium_l", ""], ["slope_0_m1", ""], ["slope_m1_m1", ""],
	["slope_m1_m1", ""], ["slope_m1_m1", ""], ["slope_m1_0", ""], ["bank_0_l1", ""], ["helix_large_l_up_b1", ""], ["bank_l1_0", ""],
	["curve_small_r", ""], ["curve_small_r", ""], ["slope_0_m1", ""], ["slope_m1_0", ""], ["straight", "brake"], ["slope_0_m1", ""],
	["slope_m1_0", ""], ["curve_medium_r", ""], ["straight", "brake"], ["curve_medium_r", ""], ["straight", ""], ["straight", ""], ["straight", ""],
]
## The tester's second coaster (mine.json): its station runs south from
## (56, 18) on the pond's east shore, 58 steps from the path.
const HURRY: Array = [
	["slope_0_1", "lift"], ["slope_1_1", "lift"], ["slope_1_1", "lift"], ["slope_1_0", "lift"], ["bank_0_r1", ""], ["curve_medium_r_b1", ""],
	["curve_small_r_b1", ""], ["bank_r1_0", ""], ["straight", ""], ["straight", ""], ["curve_medium_r", ""], ["straight", ""],
	["straight", ""], ["straight", ""], ["curve_small_l", ""], ["slope_0_m1", ""], ["slope_m1_m1", ""], ["slope_m1_m1", ""],
	["slope_m1_0", ""], ["straight", "brake"], ["lean_curve_small_l_b1", ""], ["lean_curve_small_l_b1", ""],
]


## Slices by work, not by the clock (RideLink.pause_every): the same slices on
## a busy machine. The time a slice takes is the bench's to measure.
## Every pause ends a slice here: the most slices a plan can take.
const PAUSE_EVERY: int = 1


func before_each() -> void:
	RideLink.pause_every = PAUSE_EVERY


func after_each() -> void:
	RideLink.pause_every = 0
	RideLink.forget()


func _meadow() -> Park:
	var lib: DefLibrary = Fx.library()
	var p: Park = Park.new(lib, 1)
	p.scenario.start(p, lib.scenario("sandbox_meadow"))
	RideLink.forget()
	return p


## A coaster built piece by piece, closed, with no gates; null after failing.
func _coaster(p: Park, at: Vector2i, dir: int, pieces: Array) -> Ride:
	var res: CommandResult = p.execute(TrackArea.track_start("dragon_family", at.x, at.y, p.world.tile_top(at), dir, 6))
	if not res.ok:
		fail("station: %s" % res.error)
		return null
	var r: Ride = p.rides.ride(int(res.data["id"]))
	for piece: Array in pieces:
		var brake: bool = str(piece[1]) == "brake"
		var b: CommandResult = p.execute(TrackArea.track_build(r.id, true, str(piece[0]), str(piece[1]), 60 if brake else 0))
		if not b.ok:
			fail("piece %s: %s" % [piece[0], b.error])
			return null
	if not r.track.is_circuit_complete():
		fail("not closed")
		return null
	return r


## The new pieces a plan lays, as [queue, path]. A piece laid by one stroke
## and joined by the next is counted once.
static func _laid(p: Park, plan: Dictionary) -> Array[int]:
	var seen: Dictionary[Vector3i, bool] = {}
	var out: Array[int] = [0, 0]
	for c: Dictionary in plan["commands"]:
		if str(c.get("type", "")) != "path_place":
			continue
		var tiles: Array = c["tiles"]
		for i: int in tiles.size():
			var piece: Array = tiles[i]
			var key: Vector3i = Vector3i(int(piece[0]), int(piece[1]), int(piece[2]))
			if RideLink._laid(p, piece) or seen.has(key):
				continue
			if i == tiles.size() - 1:
				# The piece a stroke ends on is laid by another stroke.
				continue
			seen[key] = true
			out[0 if int(c["kind"]) == PathNode.KIND_QUEUE else 1] += 1
	return out


## Builds a plan's commands; the cash it took.
func _build(p: Park, plan: Dictionary) -> int:
	var cash: int = p.finance.cash
	for c: Dictionary in plan["commands"]:
		var r: CommandResult = p.execute(c)
		assert_true(r.ok, "%s: %s" % [c.get("type"), r.error])
	return cash - p.finance.cash


func test_the_tester_coaster_by_the_pond_joins_with_one_tap() -> void:
	var p: Park = _meadow()
	var r: Ride = _coaster(p, Vector2i(42, 20), 1, COMET)
	if r == null:
		return
	var plan: Dictionary = RideLink.plan_ride(p, r.id, true)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	var tiles: Array[int] = _laid(p, plan)
	assert_eq(tiles[0], RideLink.QUEUE_TILES, "a queue of twelve tiles")
	assert_true(tiles[0] + tiles[1] > RideLink.MAX_WAY, "longer than the first try's limit")
	assert_eq(str(plan["note"]), "Places the entrance and the exit. Lays %d queue tiles and %d path tiles." % [tiles[0], tiles[1]])
	assert_eq(_build(p, plan), int(plan["cost"]), "the price shown is the price paid")
	assert_eq(RideLink.problem(p, r, 0), "", "joined")
	assert_true(p.rides.leads_to_gate(p, int(p.rides.find_links(p, r, 0)["exit"])), "the exit leads to the park gate")


func test_the_long_queue_turns_to_path_the_exit_shares() -> void:
	var p: Park = _meadow()
	var r: Ride = _coaster(p, Vector2i(42, 20), 1, COMET)
	if r == null:
		return
	var plan: Dictionary = RideLink.plan_ride(p, r.id, true)
	var queue: Array = []
	var shared: Vector2i = Vector2i(-1, -1)
	var path_tiles: Dictionary[Vector2i, bool] = {}
	for c: Dictionary in plan["commands"]:
		if str(c.get("type", "")) != "path_place":
			continue
		if int(c["kind"]) == PathNode.KIND_QUEUE:
			queue = c["tiles"]
		else:
			for piece: Array in c["tiles"]:
				var t: Vector2i = Vector2i(int(piece[0]), int(piece[1]))
				if path_tiles.has(t):
					shared = t
				path_tiles[t] = true
	assert_eq(queue.size(), RideLink.QUEUE_TILES + 1, "twelve queue pieces and the path piece it ends on")
	var end: Array = queue.back()
	assert_true(path_tiles.has(Vector2i(int(end[0]), int(end[1]))), "the queue ends on the path")
	assert_ne(shared, Vector2i(-1, -1), "the exit path ends on the queue's path")


func test_a_way_of_over_60_tiles_joins() -> void:
	var p: Park = _meadow()
	var r: Ride = _coaster(p, Vector2i(56, 18), 2, HURRY)
	if r == null:
		return
	var plan: Dictionary = RideLink.plan_ride(p, r.id, true)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	var tiles: Array[int] = _laid(p, plan)
	assert_true(tiles[0] + tiles[1] > 60, "%d tiles" % (tiles[0] + tiles[1]))
	assert_eq(tiles[0], RideLink.QUEUE_TILES)
	assert_true(str(plan["note"]).contains("Lays %d queue tiles and %d path tiles." % [tiles[0], tiles[1]]), str(plan["note"]))
	assert_eq(_build(p, plan), int(plan["cost"]))
	assert_eq(RideLink.problem(p, r, 0), "")


func test_the_long_plan_in_slices_ends_as_the_whole() -> void:
	var p: Park = _meadow()
	var r: Ride = _coaster(p, Vector2i(56, 18), 2, HURRY)
	if r == null:
		return
	var whole: Dictionary = RideLink.plan_ride(p, r.id, true)
	RideLink.forget()
	var plan: Dictionary = RideLink.plan_ride(p, r.id, false)
	var n: int = 1
	while bool(plan.get("looking", false)) and n < 5000:
		plan = RideLink.plan_ride(p, r.id, false)
		n += 1
	assert_true(n > 1, "it takes more than one slice")
	assert_eq(JSON.stringify(plan["commands"]), JSON.stringify(whole["commands"]))
	assert_eq(int(plan["cost"]), int(whole["cost"]))
	assert_eq(str(plan["note"]), str(whole["note"]))


func test_too_little_money_says_the_price_and_what_is_missing() -> void:
	var p: Park = _meadow()
	var r: Ride = _coaster(p, Vector2i(42, 20), 1, COMET)
	if r == null:
		return
	var price: int = int(RideLink.plan_ride(p, r.id, true)["cost"])
	RideLink.forget()
	p.finance.cash = price - 37400
	var plan: Dictionary = RideLink.plan_ride(p, r.id, true)
	assert_false(bool(plan["ok"]))
	assert_eq(int(plan["cost"]), price, "the price stays the same")
	assert_eq(str(plan["text"]), "Costs %s. You have %s, $374 short." % [ToolText.money(price), ToolText.money(price - 37400)])


func test_a_way_crosses_the_pond_on_a_footbridge() -> void:
	var p: Park = _meadow()
	var w: World = p.world
	# Only the land north of the pond and the strip south of it are the
	# park's, so the only way from the north shore to the path is over water.
	for y: int in w.height:
		for x: int in w.width:
			if (x < 37 or x > 58) and y < 22:
				w.owned[y * w.width + x] = 0
	# The first level spot on the north shore.
	var placed: CommandResult = null
	for x: int in range(38, 56):
		placed = p.execute(RideArea.ride_place("carousel", x, 0, 0))
		if placed.ok:
			break
	assert_true(placed.ok, placed.error)
	if not placed.ok:
		return
	var id: int = int(placed.data["id"])
	var plan: Dictionary = RideLink.plan_ride(p, id, true)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	var wet: int = 0
	for c: Dictionary in plan["commands"]:
		if str(c.get("type", "")) == "path_place":
			for piece: Array in c["tiles"]:
				var t: Vector2i = Vector2i(int(piece[0]), int(piece[1]))
				if w.is_water(t):
					wet += 1
					assert_true(int(piece[2]) >= w.water[t.y * w.width + t.x] + 1, "above the water")
		elif str(c.get("type", "")) == "ride_gate":
			assert_false(w.is_water(Vector2i(int(c["x"]), int(c["y"]))), "gates stand on land")
	assert_true(wet > 0, "the way crosses the pond")
	assert_eq(_build(p, plan), int(plan["cost"]))
	assert_eq(RideLink.problem(p, p.rides.ride(id), 0), "")


func test_a_station_with_no_land_beside_it_says_so() -> void:
	var p: Park = _meadow()
	var first: Ride = _coaster(p, Vector2i(42, 20), 1, COMET)
	if first == null:
		return
	# The second station stands over the pond beside the first: water on one
	# side, the first station on the other.
	var res: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 42, 19, 12, 1, 6))
	assert_true(res.ok, res.error)
	if not res.ok:
		return
	var r: Ride = p.rides.ride(int(res.data["id"]))
	var f: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.SIMPLE)
	while not f.step(1000000):
		pass
	assert_true(not f.route.is_empty() and p.execute(f.command()).ok and r.track.is_circuit_complete(), "closed")
	var plan: Dictionary = RideLink.plan_ride(p, r.id, true)
	assert_false(bool(plan["ok"]))
	assert_eq(str(plan["text"]), "Water lies beside %s wherever a gate could go, and a gate needs land. Move it so one side of its station is on land." % r.name)


func test_one_free_tile_for_two_gates_says_so() -> void:
	var p: Park = _meadow()
	var w: World = p.world
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 30, 40, 0))
	assert_true(placed.ok, placed.error)
	if not placed.ok:
		return
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	var body: Array[Vector2i] = r.body_tiles()
	# Every tile round the ride is someone else's but one, and the one in
	# front of it.
	var keep: Vector2i = Vector2i(-1, -1)
	for b: Vector2i in body:
		var t: Vector2i = b + World.DIRS[2]
		if not body.has(t):
			keep = t
			break
	for b: Vector2i in body:
		for d: int in 4:
			var t: Vector2i = b + World.DIRS[d]
			if not body.has(t) and t != keep and t != keep + World.DIRS[2]:
				w.owned[t.y * w.width + t.x] = 0
	var plan: Dictionary = RideLink.plan_ride(p, r.id, true)
	assert_false(bool(plan["ok"]))
	assert_eq(str(plan["text"]), "Only one tile beside %s is free for a gate, and it needs two: one for the entrance and one for the exit. Clear another tile next to it." % r.name)


func test_a_flat_ride_far_from_a_path_joins() -> void:
	var p: Park = _meadow()
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 58, 28, 0))
	assert_true(placed.ok, placed.error)
	if not placed.ok:
		return
	var id: int = int(placed.data["id"])
	var plan: Dictionary = RideLink.plan_ride(p, id, true)
	assert_true(bool(plan["ok"]), str(plan["text"]))
	var tiles: Array[int] = _laid(p, plan)
	assert_true(tiles[0] + tiles[1] > RideLink.MAX_WAY, "%d tiles" % (tiles[0] + tiles[1]))
	assert_true(tiles[0] <= RideLink.QUEUE_TILES)
	assert_eq(_build(p, plan), int(plan["cost"]))
	assert_eq(RideLink.problem(p, p.rides.ride(id), 0), "")
