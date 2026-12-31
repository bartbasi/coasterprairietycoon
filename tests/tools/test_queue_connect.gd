# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Connecting a ride to a path the ways a finger really does it (Bart, 2026-12-23:
## "I cannot connect the queues to the paths"). Real park, fake touches.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

var park: Park
var rig: Variant
var host: ToolHost
var ride: Ride


## A path along y = 12 and a 3 by 3 ride at (6, 4). Entrance on its south side
## at (6, 7), exit at (8, 7), both facing the path.
func before_each() -> void:
	park = Park.new(DefLibrary.new(), 3)
	park.world.setup(32, 32, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 32, 32), true)
	park.finance.cash = 5_000_000
	var def: RideDef = RideDef.new()
	def.id = "spinner"
	def.name = "Spinner"
	def.kind = "flat"
	def.footprint = Vector2i(3, 3)
	def.clearance = 8
	def.build_cost = 300_000
	park.defs.rides["spinner"] = def
	var line: Array = []
	for x: int in range(2, 14):
		line.append([x, 12, 4, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok, "main path")
	assert_true(park.execute(RideArea.ride_place("spinner", 6, 4, 0)).ok, "ride")
	ride = park.rides.ride(park.rides.ids[0])
	assert_true(park.execute(RideArea.ride_gate(ride.id, "entrance", 6, 7, 2)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(ride.id, "exit", 8, 7, 2)).ok, "exit")
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


func _joined() -> bool:
	return int(park.rides.find_links(park, ride)["join"]) != 0


func _down(x: int, from: int, to: int) -> Array:
	var out: Array = []
	for y: int in range(from, to + 1):
		out.append(Vector2i(x, y))
	return out


func test_drag_from_the_tile_in_front_to_the_path() -> void:
	host.start_queue(ride.id)
	rig.drag(_down(6, 8, 12))
	assert_true(_joined(), str(rig.notices))


func test_drag_from_the_entrance_itself() -> void:
	host.start_queue(ride.id)
	rig.drag(_down(6, 7, 12))
	assert_true(_joined(), "%s %s" % [rig.notices, host.info()["label"]])


func test_drag_from_the_ride_body() -> void:
	host.start_queue(ride.id)
	rig.drag(_down(6, 6, 12))
	assert_true(_joined(), "%s %s" % [rig.notices, host.info()["label"]])


func test_drag_from_the_path_to_the_entrance() -> void:
	host.start_queue(ride.id)
	var way: Array = _down(6, 7, 12)
	way.reverse()
	rig.drag(way)
	assert_true(_joined(), "%s %s" % [rig.notices, host.info()["label"]])


## Bart's own way: from the path to the ride, at a slant, with the ride close
## beside the path. The finger crosses a second path tile before the entrance.
func test_drag_from_the_path_at_a_slant_past_another_path_tile() -> void:
	var beside: Array = []
	for y: int in range(8, 12):
		beside.append([5, y, 4, -1])
	assert_true(park.execute(WorldArea.path_place(beside, PathNode.KIND_PATH, "paved")).ok, "a path beside the queue")
	assert_true(park.execute(WorldArea.path_place([[6, 9, 4, -1]], PathNode.KIND_PATH, "paved")).ok, "and one below the front step")
	host.start_queue(ride.id)
	rig.drag([Vector2i(6, 9), Vector2i(5, 8), Vector2i(6, 7)])
	assert_true(_joined(), "%s %s" % [rig.notices, host.info()["label"]])


## Every straight drag between the entrance and a path tile near it, both
## ways, for every side of the ride and for paths close by and further off.
func test_every_straight_drag_between_path_and_entrance_joins() -> void:
	var tried: int = 0
	var failed: PackedStringArray = PackedStringArray()
	for dir: int in 4:
		for along: int in 3:
			for gap: int in [1, 2, 3]:
				for bend: int in 3:
					before_each()
					var n: Array = _slant_case(dir, along, gap, bend)
					tried += int(n[0])
					failed.append_array(n[1])
					rig.free_all()
	before_each()
	assert_true(tried > 1500, "%d drags tried" % tried)
	assert_true(failed.is_empty(), "%d of %d drags did not join: %s" % [failed.size(), tried, ", ".join(failed.slice(0, 12))])


## One ride with its entrance on side dir, a path gap tiles in front of the
## front step, and with bend 1 or 2 a branch of it that runs up beside the
## queue's spot on one side or the other. Returns [drags tried, failures].
func _slant_case(dir: int, along: int, gap: int, bend: int) -> Array:
	var out: PackedStringArray = PackedStringArray()
	var tried: int = 0
	var d: Vector2i = World.DIRS[dir]
	var side: Vector2i = Vector2i(absi(d.y), absi(d.x))
	assert_true(park.execute(RideArea.ride_place("spinner", 18, 18, 0)).ok, "ride")
	var r: Ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	var middle: Vector2i = Vector2i(19, 19)
	var gate: Vector2i = middle + d * 2 + side * (along - 1)
	var out_dir: int = (dir + 2) % 4
	var exit_at: Vector2i = middle + World.DIRS[out_dir] * 2
	assert_true(park.execute(RideArea.ride_gate(r.id, "entrance", gate.x, gate.y, dir)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(r.id, "exit", exit_at.x, exit_at.y, out_dir)).ok, "exit")
	var front: Vector2i = gate + d
	var tiles: Array[Vector2i] = []
	for i: int in range(-5, 6):
		tiles.append(front + d * gap + side * i)
	if bend > 0:
		var s: Vector2i = side * (1 if bend == 1 else -1)
		for i: int in range(-1, gap):
			tiles.append(front + d * i + s)
	var line: Array = []
	for t: Vector2i in tiles:
		if park.check(WorldArea.path_place([[t.x, t.y, 4, -1]], PathNode.KIND_PATH, "paved")).ok:
			line.append([t.x, t.y, 4, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok, "path")
	for piece: Array in line:
		var t: Vector2i = Vector2i(int(piece[0]), int(piece[1]))
		for back: bool in [false, true]:
			tried += 1
			host.start_queue(r.id)
			rig.drag(_straight(gate, t) if back else _straight(t, gate))
			if int(park.rides.find_links(park, r)["join"]) == 0:
				out.append("dir %d along %d gap %d bend %d %s %s" % [dir, along, gap, bend, t - gate, "from the entrance" if back else "from the path"])
			host.cancel()
			while host.can_undo():
				host.undo()
	return [tried, out]


## The tiles under a finger that moves straight from one to the other, seen
## 16 times on its way.
func _straight(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = [a]
	for i: int in 16:
		var at: Vector2 = (Vector2(a) + Vector2(0.5, 0.5)).lerp(Vector2(b) + Vector2(0.5, 0.5), float(i + 1) / 16.0)
		var t: Vector2i = Vector2i(floori(at.x), floori(at.y))
		if t != out[out.size() - 1]:
			out.append(t)
	return out


func test_drag_that_stops_one_tile_short_of_the_path() -> void:
	host.start_queue(ride.id)
	rig.drag(_down(6, 8, 10))
	assert_true(_joined(), str(rig.notices))


func test_drag_that_starts_one_tile_beside_the_front() -> void:
	host.start_queue(ride.id)
	rig.drag(_down(5, 8, 12))
	assert_true(_joined(), str(rig.notices))


func test_queue_painted_over_a_path_already_there() -> void:
	host.start_path(false, "paved")
	rig.drag(_down(6, 8, 12))
	host.start_queue(ride.id)
	rig.drag(_down(6, 8, 12))
	var node: PathNode = park.world.paths.nodes_at(Vector2i(6, 9))[0]
	assert_eq(node.kind, PathNode.KIND_QUEUE, "the path became a queue: %s" % [rig.notices])
	assert_true(_joined())


func test_queue_built_with_taps_from_the_path_end() -> void:
	host.start_queue(ride.id)
	for y: int in [11, 10, 9, 8]:
		rig.tap(Vector2i(6, y))
	assert_true(_joined(), str(rig.notices))


func test_queue_beside_another_rides_queue_still_reaches_its_path() -> void:
	# A second line runs down x = 5, right beside this one.
	assert_true(park.execute(WorldArea.path_place([[5, 8, 4, -1], [5, 9, 4, -1], [5, 10, 4, -1]], PathNode.KIND_QUEUE, "paved")).ok)
	host.start_queue(ride.id)
	rig.drag(_down(6, 8, 12))
	assert_true(_joined(), str(rig.notices))


func test_queue_extended_after_its_end_touched_the_path() -> void:
	# The first try goes along the path with one tile between, then is extended.
	host.start_queue(ride.id)
	rig.drag([Vector2i(6, 8), Vector2i(6, 9)])
	rig.drag([Vector2i(6, 9), Vector2i(6, 10), Vector2i(6, 11), Vector2i(6, 12)])
	assert_true(_joined(), str(rig.notices))


func test_the_tool_offers_the_whole_connection_and_one_tap_builds_it() -> void:
	host.start_queue(ride.id)
	var info: Dictionary = host.info()
	assert_true(info["can_confirm"], str(info["text"]))
	assert_true(str(info["label"]).begins_with("Connect"), str(info["label"]))
	var cash: int = park.finance.cash
	host.confirm()
	assert_eq(RideLink.problem(park, ride), "", str(rig.notices))
	assert_eq(park.rides.open_problem(park, ride), "", "it can open now")
	assert_eq(cash - park.finance.cash, int(info["cost"]), "it costs what the button said")
	host.undo()
	assert_eq(park.finance.cash, cash, "one undo takes it all back")
	assert_false(_joined())


func test_connect_finishes_a_queue_that_stops_short() -> void:
	assert_true(park.execute(WorldArea.path_place([[6, 8, 4, -1], [6, 9, 4, -1]], PathNode.KIND_QUEUE, "paved")).ok)
	assert_eq(host.connect_ride(ride.id), "")
	assert_eq(RideLink.problem(park, ride), "")


func test_connect_goes_around_things_in_the_way() -> void:
	# A second ride stands between this one and the path.
	assert_true(park.execute(RideArea.ride_place("spinner", 5, 9, 0)).ok, "the ride in the way")
	assert_eq(host.connect_ride(ride.id), "")
	assert_eq(RideLink.problem(park, ride), "")


func test_connect_climbs_uneven_ground() -> void:
	# The path sits on ground 4 m higher than the ride: a step no single slope takes.
	setup_hill(4)
	assert_eq(host.connect_ride(ride.id), "")
	assert_eq(RideLink.problem(park, ride), "")


func test_a_finger_stroke_up_a_hill_joins() -> void:
	setup_hill(2)
	host.start_queue(ride.id)
	rig.drag(_down(6, 7, 12))
	assert_true(_joined(), str(rig.notices))


## Lifts everything from y = 11 on and lays the main path up there again.
func setup_hill(by: int) -> void:
	for n: PathNode in _main():
		assert_true(park.execute(WorldArea.path_remove([n.id])).ok)
	for y: int in range(11, 33):
		for x: int in 33:
			park.world.set_corner(x, y, 4 + by)
	var line: Array = []
	for x: int in range(2, 14):
		line.append([x, 12, 4 + by, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok, "path on the hill")


func _main() -> Array[PathNode]:
	var out: Array[PathNode] = []
	for x: int in range(2, 14):
		out.append_array(park.world.paths.nodes_at(Vector2i(x, 12)))
	return out


func test_two_rides_side_by_side_keep_their_own_lines() -> void:
	assert_true(park.execute(RideArea.ride_place("spinner", 2, 4, 0)).ok, "second ride")
	var other: Ride = park.rides.ride(park.rides.ids[1])
	assert_true(park.execute(RideArea.ride_gate(other.id, "entrance", 4, 7, 2)).ok)
	assert_true(park.execute(RideArea.ride_gate(other.id, "exit", 2, 7, 2)).ok)
	assert_eq(host.connect_ride(ride.id), "")
	host.start_queue(other.id)
	# Down x = 5, right along the first ride's queue on x = 6.
	rig.drag([Vector2i(4, 8), Vector2i(5, 8), Vector2i(5, 9), Vector2i(5, 10), Vector2i(5, 11)])
	var a: PackedInt32Array = park.rides.find_links(park, ride)["queue"]
	var b: PackedInt32Array = park.rides.find_links(park, other)["queue"]
	assert_ne(int(park.rides.find_links(park, other)["join"]), 0, str(rig.notices))
	assert_true(_joined(), "the first ride is still joined")
	for id: int in a:
		assert_false(b.has(id), "no tile in both lines")


func test_overshooting_never_turns_the_main_path_into_queue() -> void:
	host.start_queue(ride.id)
	var way: Array = _down(6, 7, 12)
	way.append_array([Vector2i(7, 12), Vector2i(8, 12), Vector2i(9, 12)])
	rig.drag(way)
	for n: PathNode in _main():
		assert_eq(n.kind, PathNode.KIND_PATH, "still a path at %s" % n.tile)
	assert_eq(_main().size(), 12)
	assert_true(_joined())


func test_undo_turns_the_queue_back_into_the_path_that_was_there() -> void:
	host.start_path(false, "brick")
	rig.drag(_down(6, 8, 12))
	var cash: int = park.finance.cash
	var ids: Array = [park.world.paths.nodes_at(Vector2i(6, 9))[0].id]
	host.start_queue(ride.id)
	rig.drag(_down(6, 7, 12))
	assert_eq(park.world.paths.nodes_at(Vector2i(6, 9))[0].kind, PathNode.KIND_QUEUE)
	host.undo()
	var n: PathNode = park.world.paths.nodes_at(Vector2i(6, 9))[0]
	assert_eq(n.kind, PathNode.KIND_PATH)
	assert_eq(n.style, "brick")
	assert_eq(n.id, ids[0], "the same piece, so guests on it never notice")
	assert_eq(n.link_count(), 2, "linked again")
	assert_eq(park.finance.cash, cash)


func test_a_revert_from_outside_cannot_make_money() -> void:
	assert_eq(host.connect_ride(ride.id), "")
	var q: PathNode = park.world.paths.nodes_at(Vector2i(6, 9))[0]
	var bad: Dictionary = WorldArea.path_revert([{"id": q.id, "kind": 0, "style": "paved", "paid": 5, "day": 0}], 99999999)
	assert_false(park.check(bad).ok)
	bad = WorldArea.path_revert([{"id": 5555, "kind": 0, "style": "paved", "paid": 5, "day": 0}], 0)
	assert_eq(park.check(bad).error, "unknown_id")


func test_no_room_says_so_and_changes_nothing() -> void:
	park.world.set_owned_rect(Rect2i(0, 9, 32, 2), false)
	var cash: int = park.finance.cash
	assert_true(host.connect_ride(ride.id).begins_with("No clear way"), host.connect_ride(ride.id))
	assert_eq(park.finance.cash, cash)


func test_the_real_park_fills_a_ride_connected_with_one_tap() -> void:
	const Setup: GDScript = preload("res://tools/bot/park_setup.gd")
	var real: Park = Setup.new_park(5)
	var r2: Variant = Rig.new(real)
	var h: ToolHost = r2.host
	var gate: PathNode = real.world.paths.node(real.world.gate_node)
	# The first spot near the gate where a carousel fits and gates have room.
	var placed: Ride = null
	for y: int in range(gate.tile.y - 24, gate.tile.y):
		for x: int in range(gate.tile.x - 12, gate.tile.x + 12):
			if placed == null and real.check(RideArea.ride_place("carousel", x, y, 0)).ok:
				real.execute(RideArea.ride_place("carousel", x, y, 0))
				placed = real.rides.ride(real.rides.ids[0])
	assert_not_null(placed)
	h.start_gates(placed.id)
	h.confirm()
	h.confirm()
	assert_eq(h.connect_ride(placed.id), "", str(r2.notices))
	assert_true(real.execute(RideArea.ride_open(placed.id)).ok, "opens")
	real.execute(ParkArea.park_open(true))
	var most: int = 0
	for i: int in 9600:
		real.tick()
		most = maxi(most, placed.riders_total if "riders_total" in placed else placed.riders_this_month + placed.riders_last_month)
	print("    riders in the first month: %d" % most)
	assert_true(most > 0, "guests got on")
	r2.free_all()


## A second connected ride at (12, 4): entrance (12, 7), queue down to (12, 11).
func _neighbor() -> Ride:
	assert_true(park.execute(RideArea.ride_place("spinner", 11, 4, 0)).ok, "second ride")
	var c: Ride = park.rides.ride(park.rides.ids[1])
	assert_true(park.execute(RideArea.ride_gate(c.id, "entrance", 12, 7, 2)).ok)
	assert_true(park.execute(RideArea.ride_gate(c.id, "exit", 13, 7, 2)).ok)
	assert_eq(host.connect_ride(c.id), "")
	return c


func test_drawing_across_another_rides_queue_never_cuts_it_off() -> void:
	# Review H1.
	var c: Ride = _neighbor()
	host.start_queue(ride.id)
	var way: Array = _down(6, 8, 10)
	for x: int in range(7, 15):
		way.append(Vector2i(x, 11))
	rig.drag(way)
	host.confirm()
	assert_eq(RideLink.problem(park, c), "", "the neighbor stays connected")
	for id: int in park.rides.find_links(park, ride)["queue"]:
		assert_false((park.rides.find_links(park, c)["queue"] as PackedInt32Array).has(id))


func test_a_stroke_over_two_finished_lines_changes_neither() -> void:
	var c: Ride = _neighbor()
	assert_eq(host.connect_ride(ride.id), "")
	var version: int = park.world.paths.version
	var tiles: Array = []
	for x: int in range(6, 13):
		tiles.append([x, 11, 4, -1])
	var r: CommandResult = park.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved"))
	assert_false(r.ok)
	assert_eq(park.world.paths.version, version)
	assert_eq(RideLink.problem(park, c), "")
	assert_eq(RideLink.problem(park, ride), "")


func test_a_path_that_serves_another_entrance_stays_a_path() -> void:
	# Review H2: one spur leads past both doors.
	assert_true(park.execute(RideArea.ride_place("spinner", 2, 9, 0)).ok, "second ride")
	var b: Ride = park.rides.ride(park.rides.ids[1])
	assert_true(park.execute(RideArea.ride_gate(b.id, "entrance", 5, 10, 1)).ok, "its door opens on (6, 10)")
	host.start_path(false, "paved")
	rig.drag(_down(6, 8, 12))
	assert_ne(int(park.rides.find_links(park, b)["join"]), 0, "joined by the plain path")
	host.start_queue(ride.id)
	rig.drag(_down(6, 7, 12))
	assert_ne(int(park.rides.find_links(park, b)["join"]), 0, "and still joined")
	assert_true(_joined())
	assert_eq(park.world.paths.nodes_at(Vector2i(6, 10))[0].kind, PathNode.KIND_PATH)
	assert_eq(park.world.paths.nodes_at(Vector2i(6, 9))[0].kind, PathNode.KIND_QUEUE)


func test_a_path_another_queue_joins_stays_a_path() -> void:
	assert_true(park.execute(WorldArea.path_place([[6, 8, 4, -1], [6, 9, 4, -1], [6, 10, 4, -1], [6, 11, 4, -1]], PathNode.KIND_PATH, "paved")).ok)
	assert_true(park.execute(WorldArea.path_place([[8, 10, 4, -1], [7, 10, 4, -1], [6, 10, 4, -1]], PathNode.KIND_QUEUE, "paved")).ok)
	host.start_queue(ride.id)
	rig.drag(_down(6, 7, 12))
	assert_eq(park.world.paths.nodes_at(Vector2i(6, 10))[0].kind, PathNode.KIND_PATH)
	assert_ne(park.world.paths.nodes_at(Vector2i(7, 10))[0].links[3], 0, "still linked")
	assert_true(_joined())


func test_a_queue_passes_under_a_raised_path() -> void:
	var deck: Array = []
	for x: int in range(2, 12):
		deck.append([x, 10, 8, -1])
	assert_true(park.execute(WorldArea.path_place(deck, PathNode.KIND_PATH, "paved")).ok, "a bridge at 8 m")
	host.start_queue(ride.id)
	rig.drag(_down(6, 7, 12))
	assert_true(_joined(), str(rig.notices))
	assert_eq(park.world.paths.nodes_at(Vector2i(6, 10)).size(), 2, "one under the other")


func test_reverting_and_then_demolishing_makes_no_money() -> void:
	# Review M1.
	assert_eq(host.connect_ride(ride.id), "")
	var ids: Array = Array(park.rides.find_links(park, ride)["queue"])
	for i: int in SimClock.TICKS_PER_DAY * 5:
		park.clock.tick += 1
	var paid: int = 0
	var pieces: Array = []
	for id: int in ids:
		paid += park.world.paths.node(id).paid
		pieces.append({"id": id, "kind": 0, "style": "boardwalk", "paid": 1800, "day": 999})
	var cash: int = park.finance.cash
	for refund: int in [paid, paid / 2, 0]:
		if park.execute(WorldArea.path_revert(pieces, refund)).ok:
			break
	assert_true(park.execute(WorldArea.path_remove(ids)).ok)
	assert_true(park.finance.cash - cash <= paid, "got %d for pieces that cost %d" % [park.finance.cash - cash, paid])


func test_a_long_way_over_open_ground_is_found() -> void:
	# A search that spreads evenly runs out of tries long before this.
	var r: Ride = _far_ride(Vector2i(63, 95))
	var made: Dictionary = RideLink.plan(park, r.id)
	assert_true(made["ok"], str(made["text"]))
	assert_true((made["queue"] as Array).size() + (made.get("queue_path", []) as Array).size() >= 30, "a long way")


func test_planning_with_no_way_out_gives_up_soon() -> void:
	# The path is near, but land the park does not own lies all around it.
	var goal: Vector2i = Vector2i(63, 78)
	var r: Ride = _far_ride(goal)
	park.world.set_owned_rect(Rect2i(goal.x - 2, goal.y - 2, 5, 5), false)
	var t0: int = Time.get_ticks_usec()
	var made: Dictionary = RideLink.plan(park, r.id)
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	assert_false(made["ok"])
	print("    a plan with no way out on a 128 map: %.0f ms" % ms)
	assert_true(ms < 1000.0, "took %.0f ms" % ms)


## The ride alone in a 128 by 128 park, with one path at goal.
func _far_ride(goal: Vector2i) -> Ride:
	park.world.setup(128, 128, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 128, 128), true)
	park.world.gate_node = 0
	assert_true(park.execute(WorldArea.path_place([[goal.x, goal.y, 4, -1]], PathNode.KIND_PATH, "paved")).ok)
	var r: Ride = park.rides.ride(ride.id)
	r.tile = Vector2i(60, 60)
	r.entrance = Vector2i(60, 63)
	r.entrance_dir = 2
	r.exit = Vector2i(62, 63)
	r.exit_dir = 2
	return r
