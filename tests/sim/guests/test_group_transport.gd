# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guest groups on a transport ride with three stations (DESIGN 7.18, 9.5):
## a group boards one train, a group split over two trains and two stations
## meets again, and a station cut off or the ride closed or demolished while
## part of the group is under way ends every wait.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const SECOND: int = SimClock.TICKS_PER_SECOND

## Out from the first station, a U turn, then two platform runs of three
## pieces with a straight between: three stations in all.
const RAILWAY: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform",
	"straight", "platform", "platform", "platform"]

var park: Park
var ride: Ride


## The slice park with the three station railway, gates and lines at every
## station, tested and open. Leaves ride null after a fail.
func before_each() -> void:
	park = ParkSetup.new_park(1)
	ride = null
	var bot: RefCounted = Autopilot.new()
	bot._setup(park)
	var x: int = Autopilot.COASTER_X
	var y: int = Autopilot.COASTER_Y
	var area: Array = []
	for dx: int in range(-8, 34):
		for dy: int in range(-1, 14):
			area.append(Vector2i(x + dx, y + dy))
	bot._clear_tiles(park, area, 30)
	park.research.done.append("mini_railway")
	var started: CommandResult = park.execute(TrackArea.track_start("mini_railway", x, y, park.world.tile_low(Vector2i(x, y)), 1, 6))
	if not started.ok:
		fail("station refused: " + started.error)
		return
	var id: int = int(started.data["id"])
	var r: Ride = park.rides.ride(id)
	for piece: String in RAILWAY:
		var built: CommandResult = park.execute(TrackArea.track_build(id, true, piece))
		if not built.ok:
			fail("%s refused: %s %s" % [piece, built.error, built.data])
			return
	var close: Dictionary = TrackBuilder.close_circuit(park, id)
	if close.is_empty() or not park.execute(close).ok:
		fail("no way to close from %s" % r.track.end_state(true))
		return
	if r.track.station_count() != 3:
		fail("three stations, got %d" % r.track.station_count())
		return
	for s: int in 3:
		if not _gates(bot, r, s):
			return
	ParkSetup.run_ticks(park, 1)
	if not park.execute(RideArea.ride_test(id, true)).ok:
		fail("test refused")
		return
	var ticks: int = 0
	while r.state == Ride.State.TESTING and ticks < 12000:
		ParkSetup.run_ticks(park, 20)
		ticks += 20
	if r.state != Ride.State.OPEN:
		fail("not open after its test ('%s')" % r.test_fail)
		return
	# No other guests, so the trains carry only the group.
	park.scenario.park_open = false
	for gid: int in park.guests.ids.duplicate():
		var other: Guest = park.guests.guest(gid)
		if other.state == Guest.State.QUEUING:
			park.rides.leave_queue(park, r, gid)
	ride = r
	var dests: Array = [park.world.gate_node]
	for s: int in 3:
		dests.append(park.rides.station_join(r, s))
		dests.append(_exit_node(s))
	Fixture.build_fields(park, dests)


func _exit_node(s: int) -> int:
	return ride.exit_node if s == 0 else ride.platforms[s - 1].exit_node


## A group of teens standing at station s's line, leader first.
func _group(count: int, s: int) -> Array[Guest]:
	var join: int = park.rides.station_join(ride, s)
	var tile: Vector2i = park.world.paths.node(join).tile
	var out: Array[Guest] = []
	var list: PackedInt32Array = PackedInt32Array()
	for i: int in count:
		var g: Guest = Fixture.guest_on(park, tile)
		g.node = join
		g.from_node = join
		g.age_band = GuestGroups.AGE_TEEN
		g.cash = 50000
		g.intensity_low = 0
		g.intensity_high = 900
		g.nausea_class = 3
		g.max_visit_s = 100000
		g.patience_s = 400
		g.price_tolerance = 1000
		g.hunger = 0
		g.thirst = 0
		g.restroom = 0
		out.append(g)
		list.append(g.id)
	for g: Guest in out:
		g.group_id = list[0]
		if g != out[0]:
			g.follow = list[0]
			g.wake_tick = -1
	park.guests.groups.members[list[0]] = list
	var leader: Guest = out[0]
	leader.goal = Guest.Goal.RIDE
	leader.goal_id = ride.id
	leader.goal_node = join
	park.guests.groups.sync(park.guests, park, leader, park.clock.tick)
	return out


## Sends the group's leader into the line: everyone queues.
func _queue(members: Array[Guest]) -> void:
	park.guests._at_ride(park, members[0], park.clock.tick)
	for m: Guest in members:
		assert_eq(m.state, Guest.State.QUEUING, "member %d queues" % m.id)


func _together(members: Array[Guest]) -> bool:
	for i: int in range(1, members.size()):
		if members[i].follow != members[0].id:
			return false
	return members[0].group_wait == GuestGroups.WITH


func _run_until(ticks: int, check: Callable) -> bool:
	for i: int in ticks:
		park.tick()
		if check.call():
			return true
	return false


## The seat of each member aboard, or -1.
func _seat(g: Guest) -> int:
	return ride.riders.find(g.id)


func test_a_group_boards_one_train_and_comes_back_together() -> void:
	if ride == null:
		return
	var members: Array[Guest] = _group(4, 1)
	_queue(members)
	assert_true(_run_until(3000, func() -> bool: return members[0].state == Guest.State.RIDING), "the leader boards")
	park.tick()
	var trains: Dictionary[int, bool] = {}
	for m: Guest in members:
		assert_eq(m.state, Guest.State.RIDING, "everyone boards with it")
		trains[_seat(m) / maxi(1, ride.track.seats_per_train())] = true
	assert_eq(trains.size(), 1, "one train")
	# Round past the other two stations and off where they got on.
	var stops: Dictionary[int, bool] = {}
	assert_true(_run_until(6000, func() -> bool:
		stops[ride.track.train_station(0)] = true
		return members[3].state != Guest.State.RIDING), "the ride ends")
	assert_true(stops.size() >= 3, "the train stopped at all three stations: %s" % str(stops.keys()))
	assert_true(_run_until(600, func() -> bool: return _together(members)), "together again")
	for m: Guest in members:
		assert_eq(m.rides_ridden.get(ride.id, 0), 1, "everyone rode once")
	assert_eq(park.guests.groups.meet.size(), 0, "no meeting point left")


func test_a_group_split_over_two_trains_and_two_stations_meets_again() -> void:
	if ride == null:
		return
	var members: Array[Guest] = _group(3, 1)
	_queue(members)
	# The third member steps out of line and takes the next train from the
	# first station instead.
	var late: Guest = members[2]
	park.rides.leave_queue(park, ride, late.id)
	late.goal_node = park.rides.station_join(ride, 0)
	late.node = late.goal_node
	late.from_node = late.node
	late.seg_a = park.world.paths.node(late.node).center()
	late.seg_b = late.seg_a
	assert_true(_run_until(3000, func() -> bool: return members[0].state == Guest.State.RIDING), "the first two board")
	assert_true(_run_until(3000, func() -> bool: return members[0].state != Guest.State.RIDING), "and get off")
	assert_true(park.rides.join_queue(park, ride, late.id, 0), "the late one joins the first station's line")
	park.guests._queue_up(park, late, ride, 0, park.clock.tick)
	assert_true(_run_until(1200, func() -> bool: return members[1].group_wait == GuestGroups.WAITING), "the others wait for it")
	assert_eq(members[1].node, _exit_node(1), "at the exit they came out of")
	var info: Dictionary = park.guests.group_info(members[1].id)
	assert_true((info["waiting_for"] as PackedInt32Array).has(late.id), "waiting for the late one")
	assert_true(_run_until(12000, func() -> bool: return _together(members)), "together again")
	assert_eq(late.group_id, members[0].group_id, "still one group: the others waited for the long walk round")
	assert_eq(late.rides_ridden.get(ride.id, 0), 1, "it rode the next train")
	assert_eq(members[0].node, _exit_node(1), "they met where the first ones got off")


func test_a_station_cut_off_while_part_of_the_group_queues_there() -> void:
	if ride == null:
		return
	var members: Array[Guest] = _group(3, 1)
	_queue(members)
	var late: Guest = members[2]
	park.rides.leave_queue(park, ride, late.id)
	assert_true(_run_until(3000, func() -> bool: return members[0].state == Guest.State.RIDING), "the first two board")
	# The late one waits in station 2's line, which is then cut off.
	assert_true(park.rides.join_queue(park, ride, late.id, 2), "station 2's line")
	late.goal_node = park.rides.station_join(ride, 2)
	park.guests._queue_up(park, late, ride, 2, park.clock.tick)
	var line_end: int = ride.platforms[1].queue_nodes[ride.platforms[1].queue_nodes.size() - 1]
	assert_true(park.execute(WorldArea.path_remove([line_end])).ok, "station 2 cut off")
	var limit: int = (GuestGroups.WAIT_LIMIT_S + late.patience_s * 2 + 60) * SECOND
	assert_true(_run_until(limit, func() -> bool:
		for m: Guest in members:
			if m.group_wait != GuestGroups.WITH:
				return false
		return true), "every wait ended")
	assert_ne(late.state, Guest.State.QUEUING, "nobody is left in the dead line")


func test_the_ride_closed_while_part_of_the_group_rides() -> void:
	if ride == null:
		return
	var members: Array[Guest] = _group(3, 1)
	_queue(members)
	var late: Guest = members[2]
	park.rides.leave_queue(park, ride, late.id)
	park.guests._decide(park, late, park.clock.tick)
	assert_true(_run_until(3000, func() -> bool: return members[0].state == Guest.State.RIDING), "two board")
	assert_eq(late.group_wait, GuestGroups.WAITING, "the third waits")
	park.execute(RideArea.ride_close(ride.id))
	assert_true(_run_until(8000, func() -> bool: return _together(members)), "together again after the close")
	for m: Guest in members:
		assert_ne(m.state, Guest.State.RIDING)


func test_the_ride_demolished_while_part_of_the_group_rides() -> void:
	if ride == null:
		return
	var members: Array[Guest] = _group(3, 1)
	_queue(members)
	var late: Guest = members[2]
	park.rides.leave_queue(park, ride, late.id)
	park.guests._decide(park, late, park.clock.tick)
	assert_true(_run_until(3000, func() -> bool: return members[0].state == Guest.State.RIDING), "two board")
	park.execute(RideArea.ride_close(ride.id))
	park.execute(RideArea.ride_demolish(ride.id))
	assert_true(_run_until((GuestGroups.WAIT_LIMIT_S + 60) * SECOND, func() -> bool:
		for m: Guest in members:
			if m.group_wait != GuestGroups.WITH or m.state == Guest.State.RIDING:
				return false
		return true), "every wait ended")


## Gates for station s on its outer side, a line and an exit path of two
## tiles each, and walks from them to the park's paths. False after a fail.
func _gates(bot: RefCounted, r: Ride, s: int) -> bool:
	var tiles: Array[Vector2i] = r.track.station_tiles(s)
	var side: Vector2i = _outside(r, tiles) if s > 0 else Vector2i(0, -1)
	if s == 0:
		for t: Vector2i in [tiles[0] + side, tiles[0] + side * 3, tiles[tiles.size() - 1] + side, tiles[tiles.size() - 1] + side * 3]:
			if not bot._free_tile(park, t):
				side = Vector2i(0, 1)
	var dir: int = World.DIRS.find(side)
	var at: Vector2i = tiles[0] + side
	var out: Vector2i = tiles[tiles.size() - 1] + side
	var g1: CommandResult = park.execute(RideArea.ride_gate(r.id, "entrance", at.x, at.y, dir, s))
	var g2: CommandResult = park.execute(RideArea.ride_gate(r.id, "exit", out.x, out.y, dir, s))
	if not g1.ok or not g2.ok:
		fail("station %d: gates refused (%s %s, %s %s)" % [s, g1.error, g1.data, g2.error, g2.data])
		return false
	var queue_tiles: Array = [at + side * 2, at + side]
	var exit_tiles: Array = [out + side, out + side * 2]
	bot._lay_path(park, exit_tiles, PathNode.KIND_PATH)
	bot._lay_path(park, queue_tiles, PathNode.KIND_QUEUE)
	var avoid: Array = exit_tiles + queue_tiles
	for start: Vector2i in [exit_tiles[1], queue_tiles[0]]:
		var route: Array = bot._route(park, start, avoid)
		if route.is_empty() and not bot._touches_network(park, start, avoid):
			fail("station %d: no walk from %s to the park's paths" % [s, start])
			return false
		bot._lay_path(park, route, PathNode.KIND_PATH)
	return true


## The side of a straight run of tiles away from the rest of the ride.
func _outside(r: Ride, tiles: Array[Vector2i]) -> Vector2i:
	var along: Vector2i = tiles[tiles.size() - 1] - tiles[0]
	along = Vector2i(signi(along.x), signi(along.y))
	var left: Vector2i = Vector2i(along.y, -along.x)
	var middle: Vector2 = Vector2.ZERO
	for t: Vector2i in r.track.station_tiles(0):
		middle += Vector2(t)
	middle /= float(r.track.station_length)
	return left if Vector2(left).dot(middle - Vector2(tiles[0])) < 0.0 else -left
