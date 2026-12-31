# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A ride whose exit path does not lead to the park gate (qa-2026-12-23
## findings 2 and 6). It cannot open; an open one closes by itself when its
## exit or entrance is cut, and its riders come out on a path that leads to
## the gate; a guest shut in on a loose piece of path is led out (DESIGN 7.15);
## a mechanic still reaches a broken ride whose exit was cut.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const SLOT: String = "ride_cut_off_test"
## The carousel's exit path, on the cross path at y = 14.
const EXIT_PATH: Vector2i = Vector2i(15, 14)
## A railway with a second station (as in the transport tests).
const RAILWAY: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]


## A carousel east of the main path, entrance and exit onto the cross path.
func _carousel(park: Park, open: bool = true) -> Ride:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, "placed: %s" % placed.error)
	if not placed.ok:
		return null
	var id: int = int(placed.data["id"])
	assert_true(park.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(id, "exit", 15, 13, 2)).ok, "exit")
	if open:
		var opened: CommandResult = park.execute(RideArea.ride_open(id))
		assert_true(opened.ok, "opened: %s" % opened.error)
	return park.rides.ride(id)


## Takes away the cross path either side of the exit path: the exit path
## stays, as a loose piece that leads nowhere.
func _cut_exit(park: Park) -> void:
	var ids: Array = [Fixture.node_at(park, Vector2i(14, 14)), Fixture.node_at(park, Vector2i(16, 14))]
	var removed: CommandResult = park.execute(WorldArea.path_remove(ids))
	assert_true(removed.ok, "path removed: %s" % removed.error)


func _cut_events(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in park.events.drain():
		if str(e["kind"]) == "ride.cut_off":
			out.append(e["data"])
	return out


func _rider(park: Park, ride: Ride) -> Guest:
	var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
	g.intensity_low = 0
	g.intensity_high = 600
	g.max_visit_s = 100000
	g.hunger = 0
	g.thirst = 0
	g.restroom = 0
	park.guests._set_goal(g, Guest.Goal.RIDE, ride.id, ride.join_node, 2, park.clock.tick)
	return g


func test_the_gate_paths_are_one_area_and_a_loose_piece_is_not() -> void:
	var park: Park = Fixture.make_park()
	var graph: PathGraph = park.world.paths
	var gate: int = park.world.gate_node
	var exit_path: int = Fixture.node_at(park, EXIT_PATH)
	assert_true(graph.same_area(exit_path, gate), "joined at first")
	_cut_exit(park)
	assert_false(graph.same_area(exit_path, gate), "a loose piece after the cut")
	assert_true(graph.same_area(Fixture.node_at(park, Vector2i(13, 14)), gate), "the rest still joined")
	assert_false(graph.same_area(exit_path, 999999), "no such node")


func test_open_is_refused_when_the_exit_leads_nowhere() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park, false)
	if ride == null:
		return
	_cut_exit(park)
	var refused: CommandResult = park.check(RideArea.ride_open(ride.id))
	assert_eq(refused.error, "exit_cut_off", "its own code")
	assert_eq(park.rides.exit_problem(park, ride), {"problem": "exit_cut_off", "station": 0}, "the panel's read says the same")
	assert_true(ToolText.reason(park, refused).contains("park gate"), "a plain sentence: " + ToolText.reason(park, refused))
	assert_false(park.execute(RideArea.ride_open(ride.id)).ok, "not opened")
	assert_eq(int(ride.state), int(Ride.State.CLOSED))
	# Join the exit path again and it opens.
	var joined: CommandResult = park.execute(WorldArea.path_place([[14, 14, 0, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(joined.ok, "joined: %s" % joined.error)
	assert_eq(park.rides.exit_problem(park, ride), {}, "nothing wrong now")
	assert_true(park.execute(RideArea.ride_open(ride.id)).ok, "opens")


func test_an_open_ride_closes_by_itself_when_its_exit_is_cut() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	park.tick()
	park.events.drain()
	_cut_exit(park)
	park.tick()
	assert_eq(int(ride.state), int(Ride.State.CLOSED), "closed by itself")
	var cuts: Array[Dictionary] = _cut_events(park)
	assert_eq(cuts.size(), 1, "one news event")
	if cuts.size() == 1:
		assert_eq(int(cuts[0]["ride"]), ride.id)
		assert_eq(str(cuts[0]["problem"]), "exit_cut_off")
		var line: String = ToolText.ride_cut_off_news(ride.name, str(cuts[0]["problem"]), int(cuts[0]["station"]))
		assert_true(line.begins_with(ride.name) and line.contains("park gate"), "names the ride and the cause: " + line)
	park.tick()
	assert_eq(_cut_events(park).size(), 0, "said once")


func test_cutting_the_exit_or_the_entrance_path_away_closes_it() -> void:
	var cases: Array = [[EXIT_PATH, "exit_not_connected"], [Vector2i(13, 14), "entrance_not_connected"]]
	for c: Array in cases:
		var park: Park = Fixture.make_park()
		var ride: Ride = _carousel(park)
		if ride == null:
			return
		park.tick()
		park.events.drain()
		assert_true(park.execute(WorldArea.path_remove([Fixture.node_at(park, c[0])])).ok, "removed")
		park.tick()
		assert_eq(int(ride.state), int(Ride.State.CLOSED), "closed: " + str(c[1]))
		var cuts: Array[Dictionary] = _cut_events(park)
		assert_eq(cuts.size(), 1)
		if cuts.size() == 1:
			assert_eq(str(cuts[0]["problem"]), str(c[1]))


func test_riders_step_out_on_a_path_that_leads_to_the_gate() -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	Fixture.build_fields(park, [ride.join_node, park.world.gate_node])
	var g: Guest = _rider(park, ride)
	var n: int = 0
	while g.state != Guest.State.RIDING and n < 6000:
		park.tick()
		n += 1
	assert_eq(int(g.state), int(Guest.State.RIDING), "aboard")
	var loose: int = Fixture.node_at(park, EXIT_PATH)
	_cut_exit(park)
	n = 0
	while g.state == Guest.State.RIDING and n < 6000:
		park.tick()
		n += 1
	assert_ne(int(g.state), int(Guest.State.RIDING), "off the ride")
	assert_eq(int(ride.state), int(Ride.State.CLOSED), "the ride closed")
	assert_ne(g.node, loose, "not on the loose exit path")
	assert_true(park.rides.leads_to_gate(park, g.node), "on a path that leads to the gate")
	# The nearest such path to the exit (15, 13) is 3 tiles across.
	var tile: Vector2i = park.world.paths.node(g.node).tile
	assert_eq(absi(tile.x - 15) + absi(tile.y - 13), 3, "the nearest one, not the gate: %s" % tile)


## A park saved before exits were checked can hold a guest on a loose piece
## of path that it already trusted. After loading it is led out in time.
func test_a_guest_shut_in_from_an_old_save_is_led_out() -> void:
	var park: Park = Fixture.make_park()
	var g: Guest = Fixture.guest_on(park, Vector2i(18, 14))
	assert_true(park.execute(WorldArea.path_remove([Fixture.node_at(park, Vector2i(17, 14))])).ok, "cut off")
	Fixture.build_fields(park, [park.world.gate_node])
	assert_eq(park.world.paths.distance(g.node, park.world.gate_node), PathGraph.UNREACHABLE, "shut in")
	# What such a save holds: the guest trusted these paths already.
	g.path_version = park.world.paths.version
	g.stranded_s = 0
	assert_eq(SaveStore.save_park(park, SLOT), "", "saved")
	var b: Park = SaveStore.load_park(SLOT, Fixture.library())
	SaveStore.delete_park(SLOT)
	assert_not_null(b, "loads: " + SaveStore.last_error)
	if b == null:
		return
	var h: Guest = b.guests.guest(g.id)
	Fixture.run(b, 100 * SimClock.TICKS_PER_SECOND)
	assert_true(b.rides.leads_to_gate(b, h.node), "led out within 100 s")


func _mechanic_repairs(cut_away: bool) -> void:
	var park: Park = Fixture.make_park()
	var ride: Ride = _carousel(park)
	if ride == null:
		return
	assert_true(park.execute(StaffArea.staff_hire("mechanic")).ok, "hired")
	Fixture.run(park, 20)
	assert_true(park.rides.break_now(park, ride), "broken")
	if cut_away:
		assert_true(park.execute(WorldArea.path_remove([Fixture.node_at(park, EXIT_PATH)])).ok, "exit path removed")
	else:
		_cut_exit(park)
	park.tick()
	assert_true(ride.close_after_repair, "closes once repaired")
	var n: int = 0
	while ride.breakdown != "" and n < 3 * SimClock.TICKS_PER_DAY:
		park.tick()
		n += 1
	assert_eq(ride.breakdown, "", "repaired (exit %s)" % ("gone" if cut_away else "loose"))
	assert_eq(int(ride.state), int(Ride.State.CLOSED), "closed after the repair")


func test_a_mechanic_repairs_a_ride_whose_exit_path_was_removed() -> void:
	_mechanic_repairs(true)


func test_a_mechanic_repairs_a_ride_whose_exit_path_leads_nowhere() -> void:
	_mechanic_repairs(false)


## A transport ride's other station: its exit path must lead to the gate too.
func test_a_platform_exit_that_leads_nowhere_is_refused() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 20, 40, 0, RAILWAY, true, true, "mini_railway")
	if r == null:
		fail("built")
		return
	var first: Array[Vector2i] = r.track.station_tiles(0)
	var second: Array[Vector2i] = r.track.station_tiles(1)
	# Station 0: both gates straight onto one row of path, with the gate on it.
	var side0: Vector2i = _away(first, second)
	var dir0: int = World.DIRS.find(side0)
	var row: Array = []
	for t: Vector2i in first:
		row.append([t.x + side0.x * 2, t.y + side0.y * 2, 0, -1])
	assert_true(p.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved")).ok, "row")
	var a: Vector2i = first[0] + side0
	var b: Vector2i = first[first.size() - 1] + side0
	assert_true(p.execute(RideArea.ride_gate(r.id, "entrance", a.x, a.y, dir0)).ok, "entrance 0")
	assert_true(p.execute(RideArea.ride_gate(r.id, "exit", b.x, b.y, dir0)).ok, "exit 0")
	p.world.gate_node = Fixture.node_at(p, a + side0)
	# Station 1: its exit onto a loose piece of path.
	var side1: Vector2i = _away(second, first)
	var dir1: int = World.DIRS.find(side1)
	var c: Vector2i = second[0] + side1
	var d: Vector2i = second[second.size() - 1] + side1
	assert_true(p.execute(RideArea.ride_gate(r.id, "entrance", c.x, c.y, dir1, 1)).ok, "entrance 1")
	assert_true(p.execute(RideArea.ride_gate(r.id, "exit", d.x, d.y, dir1, 1)).ok, "exit 1")
	assert_true(p.execute(WorldArea.path_place([[d.x + side1.x, d.y + side1.y, 0, -1]], PathNode.KIND_PATH, "paved")).ok, "loose piece")
	p.tick()
	# As if tested: only the gates are in question.
	r.needs_test = false
	r.excitement = 300
	assert_eq(p.rides.open_problem(p, r), "exit_cut_off", "refused for its exit")
	assert_eq(p.rides.exit_problem(p, r), {"problem": "exit_cut_off", "station": 1})
	var refused: CommandResult = p.check(RideArea.ride_open(r.id))
	assert_eq(refused.error, "exit_cut_off")
	assert_eq(int(refused.data.get("station", -1)), 1, "names the station")
	assert_true(ToolText.reason(p, refused).contains("station 2"), ToolText.reason(p, refused))
	assert_eq(p.rides.cut_problem(p, r), {"problem": "exit_cut_off", "station": 1}, "an open one would close")


## The side of a run of station tiles away from another run.
func _away(tiles: Array[Vector2i], other: Array[Vector2i]) -> Vector2i:
	var along: Vector2i = tiles[tiles.size() - 1] - tiles[0]
	along = Vector2i(signi(along.x), signi(along.y))
	var left: Vector2i = Vector2i(along.y, -along.x)
	var middle: Vector2 = Vector2.ZERO
	for t: Vector2i in other:
		middle += Vector2(t)
	middle /= float(other.size())
	return left if Vector2(left).dot(middle - Vector2(tiles[0])) < 0.0 else -left


## Same seed, same park: two runs with the cut in the middle end the same, and
## a save taken after the cut loads and runs on the same.
func test_same_seed_same_park_with_a_cut() -> void:
	var hashes: PackedStringArray = PackedStringArray()
	var kept: Park = null
	for run: int in 2:
		var park: Park = Fixture.make_park(21)
		var ride: Ride = _carousel(park)
		if ride == null:
			return
		Fixture.build_fields(park, [ride.join_node, park.world.gate_node])
		for i: int in 6:
			_rider(park, ride)
		Fixture.run(park, 1500)
		_cut_exit(park)
		Fixture.run(park, 3000)
		hashes.append(SaveStore.state_hash(park))
		kept = park
	assert_eq(hashes[0], hashes[1], "the same both times")
	assert_eq(SaveStore.save_park(kept, SLOT), "", "saved")
	var b: Park = SaveStore.load_park(SLOT, Fixture.library())
	SaveStore.delete_park(SLOT)
	assert_not_null(b, "loads: " + SaveStore.last_error)
	if b == null:
		return
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(kept), "the same right after loading")
	Fixture.run(kept, 2400)
	Fixture.run(b, 2400)
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(kept), "the same 2 minutes on")
