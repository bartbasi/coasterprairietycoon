# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The undo of a ride move against made up fields, a save between a move and
## its undo, and what else follows the ride: its mechanic, guests on the way
## to it, the ghost of a check (RideMove, DESIGN 9.3).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"
const Z: int = 12
const AT: Vector2i = Vector2i(40, 40)


func _coaster(p: Park, tile: Vector2i = AT, z: int = Z) -> Ride:
	var d: TrackDesign = p.defs.designs[HOPPER]
	var res: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), tile.x, tile.y, z, 1))
	if not res.ok:
		fail("setup: %s %s" % [res.error, res.data])
		return null
	return p.rides.ride(int(res.data["id"]))


## An undo move made up from what anyone can read in the park: it passes
## every staleness check. costs: one value for every piece.
func _made_up(p: Park, r: Ride, tile: Vector2i, cost: int) -> Dictionary:
	var c: Dictionary = RideMove.ride_move(r.id, tile.x, tile.y, Z, 1)
	c["undo"] = true
	c["from"] = RideMove.place_of(r)
	c["shape"] = RideMove.shape_key(r.track)
	c["riders"] = r.riders_total
	var costs: Array = []
	for seg: TrackSegment in r.track.segments:
		costs.append(cost)
	c["costs"] = costs
	c["off"] = []
	c["back"] = []
	# The field an undo used to carry its money in: now read by nobody.
	c["pay"] = -1000000000
	return c


## As test_ride_move: the state hash without the track version counts.
func _same(p: Park) -> String:
	var d: Dictionary = SaveStore.park_to_dict(p)
	d.erase("finance")
	for item: Variant in (d["rides"] as Dictionary)["rides"]:
		var rd: Dictionary = item
		rd.erase("track_version")
		if rd.get("track") is Dictionary:
			(rd["track"] as Dictionary).erase("version")
	return JSON.stringify(d, "", true, true).sha256_text()


func _cost_sum(r: Ride) -> int:
	var total: int = 0
	for seg: TrackSegment in r.track.segments:
		total += seg.cost
	return total


func test_a_made_up_undo_with_every_cost_0_pays_nothing() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	r.opened_tick = 5
	var cash: int = p.finance.cash
	var paid: int = r.paid
	assert_true(_cost_sum(r) > 0)
	var res: CommandResult = p.execute(_made_up(p, r, AT + Vector2i(-20, 0), 0))
	assert_true(res.ok, "a legal move: %s %s" % [res.error, res.data])
	assert_eq(p.finance.cash, cash, "no move took anything, so nothing is given")
	assert_eq(_cost_sum(r), 0, "the pieces count at what the command said")
	assert_true(r.paid < paid, "and the ride is worth less")
	assert_eq(r.move_credit, 0)


func test_a_made_up_undo_with_huge_costs_counts_them_at_their_price() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	r.opened_tick = 5
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var res: CommandResult = p.execute(_made_up(p, r, AT + Vector2i(-20, 0), TrackArea.MAX_CENTS))
	assert_true(res.ok, "a legal move: %s %s" % [res.error, res.data])
	for i: int in r.track.segments.size():
		var seg: TrackSegment = r.track.segments[i]
		assert_eq(seg.cost, RideMove.piece_cost_at(p, r.def, r.track, i, seg), "piece %d counts at what it costs there" % i)
	assert_true(p.finance.cash <= cash, "never a gain")
	assert_eq(r.paid, paid, "flat ground, the same supports: worth the same")


func test_a_made_up_undo_after_a_real_move_gives_back_no_more_than_it_took() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	r.opened_tick = 5
	var cash: int = p.finance.cash
	var went: CommandResult = p.execute(RideMove.ride_move(r.id, AT.x - 20, AT.y, Z + 2, 1))
	assert_true(went.ok, "moved up: %s %s" % [went.error, went.data])
	assert_true(went.cost > 0, "the fee and the taller supports")
	assert_eq(r.move_credit, went.cost, "what the move took")
	# Not its own undo: somewhere else, every piece claimed free.
	var res: CommandResult = p.execute(_made_up(p, r, AT + Vector2i(-20, 10), 0))
	assert_true(res.ok, "%s %s" % [res.error, res.data])
	assert_true(p.finance.cash <= cash, "the player is never better off: %d" % (p.finance.cash - cash))
	assert_eq(r.move_credit, 0, "all of it given back once")
	var again: CommandResult = p.execute(_made_up(p, r, AT + Vector2i(-20, 20), 0))
	assert_true(again.ok)
	assert_true(p.finance.cash <= cash, "and not again")


func test_a_gate_named_twice_is_refused() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var to: Vector2i = AT + Vector2i(-20, 0)
	p.world.add_path(to + (r.entrance - AT), Z, -1, PathNode.KIND_PATH, "paved")
	var moved: CommandResult = p.execute(RideMove.ride_move(r.id, to.x, to.y, Z, 1))
	assert_true(moved.ok and r.entrance.x < 0, "the entrance came off")
	var undo: Dictionary = moved.inverse[0]
	var back: Array = undo["back"]
	assert_eq(back.size(), 1)
	var twice: Dictionary = undo.duplicate(true)
	twice["back"] = [back[0], back[0]]
	var res: CommandResult = p.check(twice)
	assert_eq(res.error, "bad_value", "the same gate back twice")
	assert_eq(str(res.data.get("field", "")), "back")
	var off_twice: Dictionary = undo.duplicate(true)
	off_twice["off"] = [["exit", 0], ["exit", 0]]
	var res_off: CommandResult = p.check(off_twice)
	assert_eq(res_off.error, "bad_value", "the same gate off twice")
	assert_eq(str(res_off.data.get("field", "")), "off")
	assert_true(p.execute(undo).ok, "the real undo still goes")


func test_a_save_between_a_move_and_its_queued_undo() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	r.opened_tick = 5
	p.tick()
	var start: String = _same(p)
	var cash: int = p.finance.cash
	var went: CommandResult = p.execute(RideMove.ride_move(r.id, AT.x - 20, AT.y, Z + 2, 1))
	assert_true(went.ok and went.cost > 0, "a move that costs: %s" % went.error)
	p.submit(went.inverse[0])
	var loaded: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(p), p.defs)
	assert_eq(loaded.pending().size(), 1, "the undo is saved in the queue")
	var results: Array[CommandResult] = loaded.apply_pending()
	assert_true(results.size() == 1 and results[0].ok, "the undo runs after the load")
	assert_eq(loaded.finance.cash, cash, "every cent back after the load")
	assert_eq(_same(loaded), start, "the park as before the move")
	assert_true(p.apply_pending()[0].ok)
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(p), "the same as without the save")


func test_a_failed_check_leaves_no_ghost() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	# As if a check had stopped half way with the ride looked through.
	p.world.ghost_on = true
	p.world.ghost_ride = r.id
	var d: TrackDesign = p.defs.designs[HOPPER]
	var res: CommandResult = p.check(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 1))
	assert_eq(res.error, "blocked", "the ride is in the way again")
	assert_false(p.world.ghost_on)
	assert_eq(p.world.ghost_ride, 0)
	p.world.ghost_on = true
	p.world.ghost_ride = r.id
	p.tick()
	assert_false(p.world.ghost_on, "a tick puts it back too")
	assert_eq(p.world.ghost_ride, 0)


# ---------------------------------------------------------------- tree clearing


## One of the map's own trees on tile, as a scenario places it.
func _map_tree(p: Park, tile: Vector2i) -> int:
	var def: SceneryDef = p.defs.scenery_item("tree_oak")
	return p.world.add_scenery("tree_oak", tile, 1, 0, Z, Z + def.clearance, def.value, def.build_cost, 0, true)


func test_a_move_with_no_tree_in_the_way_is_planned_once() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var made: int = RideMove.plans_made
	var res: CommandResult = p.execute(RideMove.ride_move(r.id, AT.x - 20, AT.y, Z, 1))
	assert_true(res.ok, "%s %s" % [res.error, res.data])
	assert_eq(int(res.data["trees"]), 0)
	assert_eq(RideMove.plans_made - made, 1, "the apply took the plan the check made")


func test_a_map_tree_in_the_way_is_cut_and_comes_back_on_undo() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var to: Vector2i = AT + Vector2i(-20, 0)
	var tree: int = _map_tree(p, to)
	p.tick()
	var start: String = _same(p)
	var cash: int = p.finance.cash
	assert_eq(p.check(RideMove.ride_move(r.id, to.x, to.y, Z, 1)).data.get("trees", -1), 1, "the check sees the tree")
	var res: CommandResult = p.execute(RideMove.ride_move(r.id, to.x, to.y, Z, 1))
	assert_true(res.ok, "%s %s" % [res.error, res.data])
	assert_eq(int(res.data["trees"]), 1, "one tree cut")
	assert_true(p.world.scenery_item(tree).is_empty(), "it is gone")
	assert_eq(RideMove.place_of(r)[0], to.x, "and the ride stands there")
	for c: Dictionary in res.inverse:
		var back: CommandResult = p.execute(c)
		assert_true(back.ok, "undo step %s: %s %s" % [c.get("type"), back.error, back.data])
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(_same(p), start, "the ride and the tree as they were")
	var standing: int = 0
	for e: Dictionary in p.world.elements_at(to):
		if int(e["kind"]) == World.EL_SCENERY:
			standing += 1
	assert_eq(standing, 1, "the tree stands again")


func test_after_trees_are_cut_the_move_is_planned_again() -> void:
	var p: Park = Fx.park(96, Z)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var to: Vector2i = AT + Vector2i(-20, 0)
	_map_tree(p, to)
	var made: int = RideMove.plans_made
	var res: CommandResult = p.execute(RideMove.ride_move(r.id, to.x, to.y, Z, 1))
	assert_true(res.ok and int(res.data["trees"]) == 1, "%s %s" % [res.error, res.data])
	assert_eq(RideMove.plans_made - made, 2, "the plan made before the cut is not used")

# ---------------------------------------------------------------- what follows the ride


## A carousel on the guest fixture's cross path, open, with a mechanic hired.
func _carousel(p: Park) -> Ride:
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 13, 10, 0))
	if not placed.ok:
		fail("setup: %s" % placed.error)
		return null
	var id: int = int(placed.data["id"])
	assert_true(p.execute(RideArea.ride_gate(id, "entrance", 13, 13, 2)).ok, "entrance")
	assert_true(p.execute(RideArea.ride_gate(id, "exit", 15, 13, 2)).ok, "exit")
	assert_true(p.execute(RideArea.ride_open(id)).ok, "open")
	return p.rides.ride(id)


func _mechanic_on(p: Park, r: Ride, working: bool) -> StaffMember:
	var hired: CommandResult = p.execute(StaffArea.staff_hire("mechanic"))
	if not hired.ok:
		fail("hire: %s" % hired.error)
		return null
	var m: StaffMember = p.staff.member(int(hired.data["id"]))
	m.job = "inspect"
	m.job_target = r.id
	m.job_node = r.exit_node
	r.mechanic = m.id
	if working:
		m.state = StaffMember.State.WORKING
		m.work_end = p.clock.tick + 200
		p.staff._hold(m, p.clock.tick)
		p.staff._schedule(m, m.work_end)
	else:
		m.state = StaffMember.State.WALKING
	return m


func test_closing_keeps_an_inspection_and_a_move_sends_it_away() -> void:
	for working: bool in [false, true]:
		var p: Park = Fixture.make_park()
		var r: Ride = _carousel(p)
		if r == null:
			return
		var m: StaffMember = _mechanic_on(p, r, working)
		if m == null:
			return
		assert_true(p.execute(RideArea.ride_close(r.id)).ok)
		assert_eq(m.job, "inspect", "closing a ride keeps its inspection going")
		assert_eq(r.mechanic, m.id)
		var inspected: int = r.last_inspection_tick
		var done: int = m.jobs_done
		var moved: CommandResult = p.execute(RideMove.ride_move(r.id, 5, 10, -1, 0))
		assert_true(moved.ok, "moved: %s %s" % [moved.error, moved.data])
		assert_eq(r.mechanic, 0, "nobody is on the way any more")
		assert_eq(m.job, "", "the job dropped")
		assert_eq(m.state, StaffMember.State.WANDERING)
		for k: int in 600:
			p.tick()
		assert_eq(r.last_inspection_tick, inspected, "no inspection at the old place")
		assert_eq(m.jobs_done, done, "no job counted as done")
		assert_true(m.wake_tick >= 0, "it goes on wandering")


func test_a_guest_on_the_way_to_the_old_entrance_chooses_again() -> void:
	var p: Park = Fixture.make_park()
	var r: Ride = _carousel(p)
	if r == null:
		return
	var old_join: int = r.join_node
	assert_true(old_join != 0)
	var g: Guest = Fixture.guest_on(p, Vector2i(12, 14))
	p.guests._set_goal(g, Guest.Goal.RIDE, r.id, old_join, 1, p.clock.tick)
	assert_true(p.execute(RideArea.ride_close(r.id)).ok)
	assert_eq(g.goal, Guest.Goal.RIDE, "closing alone does not turn it round")
	var moved: CommandResult = p.execute(RideMove.ride_move(r.id, 5, 10, -1, 0))
	assert_true(moved.ok, "moved: %s %s" % [moved.error, moved.data])
	assert_true(p.execute(RideArea.ride_open(r.id)).ok, "open again at the new place")
	assert_ne(r.join_node, old_join, "joined somewhere else now")
	# It arrives where the line was.
	g.node = old_join
	p.guests._at_ride(p, g, p.clock.tick)
	assert_false(r.queue.has(g.id), "never in a line it is not standing at")
	assert_ne(g.state, Guest.State.QUEUING)
	assert_ne(g.goal_node, old_join, "the old place is dropped")


func test_signposts_and_the_bonus_follow_the_ride() -> void:
	var p: Park = Fixture.make_park()
	var r: Ride = _carousel(p)
	if r == null:
		return
	assert_true(p.execute(RideArea.ride_close(r.id)).ok)
	r.bonus_dirty = false
	assert_true(p.execute(RideMove.ride_move(r.id, 5, 10, -1, 0)).ok)
	assert_true(r.bonus_dirty, "the theme bonus is judged again")
	var arrows: Array[Dictionary] = Signposts.nearest_rides(p, Vector2i(12, 14))
	assert_eq(arrows.size(), 1)
	assert_eq(arrows[0]["entrance"], r.entrance, "a signpost points at the new entrance")
	assert_eq(r.entrance, Vector2i(5, 13))
