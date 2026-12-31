# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guests on the way to an open ride whose line is drawn again while they
## walk: longer, shorter, to the other side, at a second station. They go on
## to where the line starts now (RideStore.refresh_links,
## GuestStore.follow_line, GuestStore._at_ride).

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## Out from the first station, a U turn, a platform: two stations.
const TWO: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]
## The first three stand near the line and are in it before it changes.
const WALKERS: Array = [Vector2i(14, 13), Vector2i(14, 12), Vector2i(14, 11), Vector2i(4, 14), Vector2i(6, 14), Vector2i(8, 14), Vector2i(10, 14), Vector2i(12, 18),
	Vector2i(12, 16), Vector2i(18, 14), Vector2i(20, 14)]


## A carousel north of the cross path: its line runs south from the entrance
## at (14, 6) over (14, 7) to (14, 9), then a path to the cross path; the exit
## path runs down x = 16.
func _ride(p: Park) -> Ride:
	_lay(p, [Vector2i(14, 10), Vector2i(14, 11), Vector2i(14, 12), Vector2i(14, 13)], PathNode.KIND_PATH)
	_lay(p, [Vector2i(16, 7), Vector2i(16, 8), Vector2i(16, 9), Vector2i(16, 10), Vector2i(16, 11), Vector2i(16, 12), Vector2i(16, 13)], PathNode.KIND_PATH)
	_lay(p, [Vector2i(14, 7), Vector2i(14, 8), Vector2i(14, 9)], PathNode.KIND_QUEUE)
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 14, 3, 0))
	if not placed.ok:
		fail("setup: %s" % placed.error)
		return null
	var id: int = int(placed.data["id"])
	assert_true(p.execute(RideArea.ride_gate(id, "entrance", 14, 6, 2)).ok, "entrance")
	assert_true(p.execute(RideArea.ride_gate(id, "exit", 16, 6, 2)).ok, "exit")
	var opened: CommandResult = p.execute(RideArea.ride_open(id))
	assert_true(opened.ok, "open: %s" % opened.error)
	var r: Ride = p.rides.ride(id)
	assert_eq(r.join_node, Fixture.node_at(p, Vector2i(14, 9)), "the line starts at (14, 9)")
	return r


func _lay(p: Park, tiles: Array, kind: int) -> void:
	var pieces: Array = []
	for t: Vector2i in tiles:
		pieces.append([t.x, t.y, 0, -1])
	var res: CommandResult = p.execute(WorldArea.path_place(pieces, kind, "paved"))
	assert_true(res.ok, "lay %s: %s %s" % [tiles, res.error, res.data])


func _take_up(p: Park, tiles: Array) -> void:
	var ids: Array = []
	for t: Vector2i in tiles:
		ids.append(Fixture.node_at(p, t))
	var res: CommandResult = p.execute(WorldArea.path_remove(ids))
	assert_true(res.ok, "take up %s: %s" % [tiles, res.error])


## Guests that like the ride, each walking to its line from WALKERS.
func _walkers(p: Park, r: Ride) -> Array[Guest]:
	Fixture.build_fields(p, [r.join_node, p.world.gate_node])
	var out: Array[Guest] = []
	for t: Vector2i in WALKERS:
		var g: Guest = Fixture.guest_on(p, t)
		g.intensity_low = 0
		g.intensity_high = 1000
		g.max_visit_s = 100000
		g.hunger = 0
		g.thirst = 0
		g.restroom = 0
		g.patience_s = 100000
		p.guests._set_goal(g, Guest.Goal.RIDE, r.id, r.join_node, maxi(0, p.world.paths.distance(g.node, r.join_node)), p.clock.tick)
		out.append(g)
	return out


## How many reached the line: in it now, or rode.
func _reached(r: Ride, list: Array[Guest]) -> int:
	var n: int = 0
	for g: Guest in list:
		if r.queue.has(g.id) or r.riders.has(g.id) or int(g.rides_ridden.get(r.id, 0)) > 0:
			n += 1
	return n


## Walks the guests a little, changes the line, walks on. Returns how many
## reached it and checks every one did.
func _run(name: String, change: Callable) -> void:
	var p: Park = Fixture.make_park()
	var r: Ride = _ride(p)
	if r == null:
		return
	var list: Array[Guest] = _walkers(p, r)
	# A busy ride: four already in its line.
	for k: int in 4:
		var q: Guest = Fixture.guest_on(p, Vector2i(14, 9))
		q.patience_s = 100000
		q.intensity_high = 1000
		p.guests._set_goal(q, Guest.Goal.RIDE, r.id, r.join_node, 0, p.clock.tick)
		p.guests._at_ride(p, q, p.clock.tick)
	assert_true(r.queue.size() >= 4, "%s: a busy line" % name)
	Fixture.run(p, 240)
	var before: int = _reached(r, list)
	var old_join: int = r.join_node
	change.call(p)
	Fixture.run(p, 1)
	assert_ne(r.join_node, old_join, "%s: the line starts somewhere else" % name)
	assert_true(r.join_node != 0, "%s: and still meets a path" % name)
	var reached: int = 0
	for k: int in 3000:
		p.tick()
		reached = _reached(r, list)
		if reached == list.size():
			break
	print("    %s: %d of %d reached the line (%d before the change)" % [name, reached, list.size(), before])
	assert_eq(reached, list.size(), "%s: every guest on the way reached the line" % name)


func test_one_queue_piece_added() -> void:
	_run("one piece added", func(p: Park) -> void:
		_take_up(p, [Vector2i(14, 10)])
		_lay(p, [Vector2i(14, 10)], PathNode.KIND_QUEUE))


func test_three_queue_pieces_added() -> void:
	_run("three pieces added", func(p: Park) -> void:
		_take_up(p, [Vector2i(14, 10), Vector2i(14, 11), Vector2i(14, 12)])
		_lay(p, [Vector2i(14, 10), Vector2i(14, 11), Vector2i(14, 12)], PathNode.KIND_QUEUE))


func test_one_queue_piece_taken_off() -> void:
	_run("one piece taken off", func(p: Park) -> void:
		_take_up(p, [Vector2i(14, 9)])
		_lay(p, [Vector2i(14, 9)], PathNode.KIND_PATH))


func test_the_line_laid_again_to_the_other_side() -> void:
	_run("laid again to the other side", func(p: Park) -> void:
		_take_up(p, [Vector2i(14, 8), Vector2i(14, 9), Vector2i(14, 10), Vector2i(14, 11), Vector2i(14, 12), Vector2i(14, 13)])
		_lay(p, [Vector2i(13, 7)], PathNode.KIND_QUEUE)
		_lay(p, [Vector2i(13, 8), Vector2i(13, 9), Vector2i(13, 10), Vector2i(13, 11), Vector2i(13, 12), Vector2i(13, 13)], PathNode.KIND_PATH))


func test_a_ride_that_moved_away_is_chosen_again() -> void:
	var p: Park = Fixture.make_park()
	var r: Ride = _ride(p)
	if r == null:
		return
	var list: Array[Guest] = _walkers(p, r)
	var old_join: int = r.join_node
	var old_line: PackedInt32Array = r.queue_nodes.duplicate()
	assert_true(p.execute(RideArea.ride_close(r.id)).ok)
	assert_true(p.execute(RideMove.ride_move(r.id, 4, 3, -1, 0)).ok, "moved")
	for g: Guest in list:
		if g.goal == Guest.Goal.RIDE:
			assert_eq(g.goal_node, old_join, "a move does not lead the guests on")
	# Paths to the new place, and open again before the guests get there.
	_lay(p, [Vector2i(4, 7), Vector2i(4, 8), Vector2i(4, 9), Vector2i(4, 10), Vector2i(4, 11), Vector2i(4, 12), Vector2i(4, 13)], PathNode.KIND_PATH)
	_lay(p, [Vector2i(6, 7), Vector2i(6, 8), Vector2i(6, 9), Vector2i(6, 10), Vector2i(6, 11), Vector2i(6, 12), Vector2i(6, 13)], PathNode.KIND_PATH)
	assert_true(p.execute(RideArea.ride_open(r.id)).ok, "open at the new place")
	assert_true(r.join_node != 0 and r.join_node != old_join, "joined at the new place")
	var at_old: int = 0
	var joined: Dictionary[int, bool] = {}
	for k: int in 3000:
		p.tick()
		for g: Guest in list:
			if g.node == old_join and g.goal == Guest.Goal.RIDE and g.goal_node == old_join:
				at_old += 1
			if r.queue.has(g.id) and not joined.has(g.id):
				joined[g.id] = true
				assert_false(old_line.has(g.node), "guest %d joined from the old line" % g.id)
	print("    moved away: %d guest ticks at the old start, %d joined at the new place" % [at_old, joined.size()])
	for g: Guest in list:
		assert_false(g.goal == Guest.Goal.RIDE and g.goal_node == old_join, "guest %d gave up the old start" % g.id)
		assert_false(r.queue.has(g.id) and old_line.has(g.node), "guest %d never stands in the old line as if in the new" % g.id)


func test_a_path_beside_the_middle_of_the_line_does_not_join_it() -> void:
	var p: Park = Fixture.make_park()
	var r: Ride = _ride(p)
	if r == null:
		return
	_lay(p, [Vector2i(13, 8)], PathNode.KIND_PATH)
	p.tick()
	assert_eq(r.join_node, Fixture.node_at(p, Vector2i(14, 9)), "the line still starts at (14, 9)")
	assert_eq(p.rides.station_near(p, r, r.join_node), 0, "its start")
	assert_eq(p.rides.station_near(p, r, Fixture.node_at(p, Vector2i(14, 8))), 0, "a piece of it")
	assert_eq(p.rides.station_near(p, r, Fixture.node_at(p, Vector2i(14, 10))), 0, "the path at its start")
	assert_eq(p.rides.station_near(p, r, Fixture.node_at(p, Vector2i(13, 8))), -1, "not a path beside its middle")


func test_a_save_between_a_path_change_and_the_next_tick() -> void:
	var p: Park = Fixture.make_park()
	var r: Ride = _ride(p)
	if r == null:
		return
	var list: Array[Guest] = _walkers(p, r)
	Fixture.run(p, 100)
	var old_join: int = r.join_node
	_take_up(p, [Vector2i(14, 10)])
	_lay(p, [Vector2i(14, 10)], PathNode.KIND_QUEUE)
	assert_eq(r.join_node, old_join, "the links are found at the next tick")
	var loaded: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(p), p.defs)
	for k: int in 600:
		p.tick()
		loaded.tick()
	assert_ne(r.join_node, old_join)
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(p), "the loaded park follows the same guests")
	var lr: Ride = loaded.rides.ride(r.id)
	var led: int = 0
	for g: Guest in list:
		var lg: Guest = loaded.guests.by_id[g.id]
		assert_eq(lg.goal_node, g.goal_node)
		if lr.queue.has(g.id) or lr.riders.has(g.id) or int(lg.rides_ridden.get(r.id, 0)) > 0:
			led += 1
	assert_eq(led, _reached(r, list), "as many in line after the load")


func test_the_second_station_of_a_railway() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 30, 40, 0, TWO, true, true, "mini_railway")
	if r == null or r.track.station_count() != 2:
		fail("setup: no railway with two stations")
		return
	# Both gates of each station on a tile beside it, the first that takes one.
	for s: int in 2:
		for which: String in ["entrance", "exit"]:
			var placed: bool = false
			for tile: Vector2i in r.track.station_tiles(s):
				for dir: int in 4:
					if not placed and p.execute(RideArea.ride_gate(r.id, which, tile.x + World.DIRS[dir].x, tile.y + World.DIRS[dir].y, dir, s)).ok:
						placed = true
			assert_true(placed, "a %s for station %d" % [which, s])
	var st: TrackStation = r.platforms[0]
	var d: Vector2i = World.DIRS[st.entrance_dir]
	var front: Vector2i = st.entrance + d
	_lay_at(p, [front], PathNode.KIND_QUEUE)
	_lay_at(p, [front + d, front + d * 2, front + d * 3], PathNode.KIND_PATH)
	_lay_at(p, [st.exit + World.DIRS[st.exit_dir]], PathNode.KIND_PATH)
	p.rides.refresh_links(p, r)
	assert_true(st.boarding(), "the second station takes riders")
	var old_join: int = st.join_node
	assert_eq(old_join, Fixture.node_at(p, front), "its line starts in front of the entrance")
	var g: Guest = Fixture.guest_on(p, front + d * 3)
	p.guests._set_goal(g, Guest.Goal.RIDE, r.id, old_join, 2, p.clock.tick)
	# One more piece of line, laid over the path.
	_take_up(p, [front + d])
	_lay_at(p, [front + d], PathNode.KIND_QUEUE)
	p.rides.refresh_links(p, r)
	assert_eq(st.join_node, Fixture.node_at(p, front + d), "the line starts one further out")
	assert_eq(g.goal_node, st.join_node, "the guest on the way goes on to it")
	# One that walked to the old start anyway joins station 2's line there.
	var late: Guest = Fixture.guest_on(p, front + d * 2)
	p.guests._set_goal(late, Guest.Goal.RIDE, r.id, old_join, 2, p.clock.tick)
	late.patience_s = 100000
	late.intensity_high = 1000
	r.state = Ride.State.OPEN
	p.guests._at_ride(p, late, p.clock.tick)
	assert_true(st.queue.has(late.id), "in the second station's line")
	assert_false(r.queue.has(late.id), "not the first one's")


func _lay_at(p: Park, tiles: Array, kind: int) -> void:
	var pieces: Array = []
	for t: Vector2i in tiles:
		pieces.append([t.x, t.y, 0, -1])
	var res: CommandResult = p.execute(WorldArea.path_place(pieces, kind, "paved"))
	assert_true(res.ok, "lay %s: %s %s" % [tiles, res.error, res.data])
