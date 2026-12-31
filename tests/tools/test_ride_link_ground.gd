# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Connect for me changes the land by the gates when the ground is what stops
## the queue (QA tenth round, finding 2): RideLink with GateGround. The land
## command goes first, one price, one Undo; the look is worked in steps; a
## ride the plain plan joins plans as before.
##
## The start is one of the hill bench's (hill_starts_eval.gd, AROUND 9): a
## junior coaster in Pinecone Hollow, its station at (18, 28) to (23, 28)
## facing east on the hillside, five climbs with the chain, then Simple's
## finish. Beside the station the ground falls away too far for a gate.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var rig: Variant


## Slices by work, not by the clock (RideLink.pause_every): the same slices on
## a busy machine. The time a slice takes is the bench's to measure.
const PAUSE_EVERY: int = 20


func before_each() -> void:
	RideLink.pause_every = PAUSE_EVERY


func after_each() -> void:
	RideLink.pause_every = 0
	if rig != null:
		rig.free_all()
	rig = null
	RideLink.forget()


## The hill start, built and closed, or [] after failing.
func _hill(center: Vector2i, dir: int) -> Array:
	var lib: DefLibrary = Fx.library()
	var p: Park = Park.new(lib, 1)
	p.scenario.start(p, lib.scenario("s03_pinecone_hollow"))
	RideLink.forget()
	var first: Vector2i = center - World.DIRS[dir] * 2
	var base: int = 0
	for k: int in 6:
		base = maxi(base, p.world.tile_top(first + World.DIRS[dir] * k))
	var res: CommandResult = p.execute(TrackArea.track_start("junior_coaster", first.x, first.y, base, dir, 6))
	if not res.ok:
		fail("station: %s" % res.error)
		return []
	var r: Ride = p.rides.ride(int(res.data["id"]))
	var sel: Dictionary = TrackBuilder.target(0, 1, 0, "medium", "", "lift")
	for k: int in 5:
		var c: Dictionary = TrackBuilder.next_piece(p, r.id, true, sel)
		if not c.is_empty():
			p.execute(c)
	var f: TrackFinisher = TrackFinisher.new(p, r.id, TrackFinisher.Style.SIMPLE)
	while not f.step(1000000):
		pass
	if f.route.is_empty() or not p.execute(f.command()).ok or not r.track.is_circuit_complete():
		fail("finished: %s" % f.why)
		return []
	return [p, r]


## The park as saved, without the ledger (its entries and month counts keep
## the change and its undo) and the path counters an undo moves on.
static func _same(p: Park) -> String:
	var d: Dictionary = SaveStore.park_to_dict(p)
	d.erase("finance")
	var paths: Dictionary = (d["world"] as Dictionary)["paths"]
	paths.erase("next_id")
	paths.erase("version")
	return JSON.stringify(d, "", true, true).sha256_text()


func test_the_hill_start_is_joined_with_the_land_first() -> void:
	var made: Array = _hill(Vector2i(20, 28), 1)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var corners: PackedInt32Array = p.world.corners.duplicate()
	var plan: Dictionary = RideLink.plan_ride(p, r.id)
	assert_true(bool(plan["ok"]), str(plan.get("text", "")))
	assert_false(bool(plan["looking"]))
	var commands: Array = plan["commands"]
	assert_eq(str((commands[0] as Dictionary)["type"]), "land_shape", "the land goes first")
	assert_true(int(plan["levels"]) > 0, "it says how many tiles")
	assert_true(int(plan["land_cost"]) > 0)
	assert_true(int(plan["cost"]) > int(plan["land_cost"]), "and the queue and path on top")
	assert_eq(p.world.corners, corners, "planning changed no ground")
	assert_false(p.world.ghost_ground_on, "no ghost left")


## The plan in slices: "looking" until it ends, and at the end the same plan
## as all at once. (How long a slice takes is the bench's to measure.)
func test_the_look_in_steps_ends_with_the_same_plan() -> void:
	var made: Array = _hill(Vector2i(20, 28), 1)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var whole: Dictionary = RideLink.plan_ride(p, r.id)
	RideLink.forget()
	var first: Dictionary = RideLink.plan_ride(p, r.id, false)
	assert_true(bool(first["looking"]), "it looks first")
	assert_false(bool(first["ok"]), "no price yet, no tap")
	assert_true(RideLink.looking(p, r.id))
	var steps: int = 1
	var plan: Dictionary = first
	var corners: PackedInt32Array = p.world.corners.duplicate()
	while bool(plan["looking"]) and steps < 2000:
		# Between steps (frames) the true ground: the picture, the guests and
		# a save never see the ghost.
		assert_false(p.world.ghost_ground_on, "no ghost between steps")
		assert_eq(p.world.corners, corners, "the true ground between steps")
		plan = RideLink.plan_ride(p, r.id, false)
		steps += 1
	assert_false(bool(plan["looking"]))
	assert_true(steps > 2, "worked in steps: %d" % steps)
	assert_eq(JSON.stringify(plan["commands"]), JSON.stringify(whole["commands"]))
	assert_eq(int(plan["cost"]), int(whole["cost"]))
	assert_false(RideLink.looking(p, r.id))
	# look_on takes the steps for a caller that asks every frame.
	RideLink.forget()
	RideLink.plan_ride(p, r.id, false)
	var ended: bool = false
	for i: int in 2000:
		if RideLink.look_on(p):
			ended = true
			break
	assert_true(ended, "look_on ends it")
	assert_eq(int(RideLink.plan_ride(p, r.id, false)["cost"]), int(whole["cost"]), "and the plan is kept")


## One tap through the tool host: the land, the gates, the queue and the
## path, for the price shown; one Undo takes all of it back, cash too, also
## after a save and load.
func test_connect_pays_the_price_shown_and_one_undo_takes_it_all_back() -> void:
	var made: Array = _hill(Vector2i(20, 28), 1)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	rig = Rig.new(p)
	var host: ToolHost = rig.host
	var plan: Dictionary = host.plan_connect(r.id, true)
	assert_true(bool(plan["ok"]), str(plan.get("text", "")))
	var before: String = _same(p)
	var cash: int = p.finance.cash
	var steps: int = host.undo_count()
	var why: String = host.connect_ride(r.id, plan)
	assert_eq(why, "", "joined")
	assert_eq(RideLink.problem(p, r), "")
	assert_eq(cash - p.finance.cash, int(plan["cost"]), "the price shown, to the cent")
	assert_eq(host.undo_count(), steps + 1, "one undo step")
	var loaded: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(p), p.defs)
	assert_not_null(loaded)
	assert_eq(RideLink.problem(loaded, loaded.rides.ride(r.id)), "", "joined after a load")
	host.undo()
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(_same(p), before, "the park as before the tap")
	assert_ne(RideLink.problem(p, r), "")


## A ride the plain plan joins: no look, no land, the same plan as before.
func test_a_ride_joined_the_plain_way_plans_as_before() -> void:
	var made: Array = _hill(Vector2i(20, 28), 0)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var plain: Dictionary = RideLink._plan_ride(p, r.id)
	assert_true((plain["missing"] as Array).is_empty(), "joined the plain way")
	var plan: Dictionary = RideLink.plan_ride(p, r.id)
	assert_false(bool(plan["looking"]), "no look")
	assert_eq(int(plan["levels"]), 0)
	assert_eq(JSON.stringify(plan["commands"]), JSON.stringify(plain["commands"]))
	assert_eq(int(plan["cost"]), int(plain["cost"]))


## The ground ghost never outlives a plan: a tick, an applied command or a
## save ends it, and the true corners come back.
func test_the_ground_ghost_ends_before_anything_is_built_ticked_or_saved() -> void:
	var made: Array = _hill(Vector2i(20, 28), 1)
	if made.is_empty():
		return
	var p: Park = made[0]
	var corners: PackedInt32Array = p.world.corners.duplicate()
	var c: int = p.world.corner(5, 5)
	var changes: Array = [[5, 5, c, c + 1]]
	for way: String in ["tick", "command", "save"]:
		p.world.ghost_ground(changes)
		assert_eq(p.world.corner(5, 5), c + 1, way)
		p.check(LandArea.shape([[6, 6, p.world.corner(6, 6) + 1]]))
		assert_true(p.world.ghost_ground_on, "a check leaves it on")
		match way:
			"tick":
				p.tick()
			"command":
				p.execute({"type": "nothing_at_all"})
			"save":
				SaveStore.park_to_dict(p)
		assert_false(p.world.ghost_ground_on, way)
		assert_eq(p.world.corners, corners, way)


## Where nothing can be changed (the land by the gates is not the park's),
## the words say what is in the way and the ground fields name it.
func test_land_not_owned_is_named() -> void:
	var made: Array = _hill(Vector2i(20, 28), 1)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	for y: int in range(26, 32):
		for x: int in range(16, 26):
			var t: Vector2i = Vector2i(x, y)
			if not r.body_tiles().has(t):
				p.world.set_owned(t, false)
	var plan: Dictionary = RideLink.plan_ride(p, r.id)
	assert_false(bool(plan["ok"]))
	assert_eq(str(plan["ground_why"]), "owned", str(plan))
	assert_true(str(plan["ground_help"]) in ["land", "move"])
	assert_false(str(plan["text"]).contains("Level it with Land"), "no button that may not be there: %s" % plan["text"])


## Planning on ghost ground leaves nothing behind: a plan that finds a way,
## one that finds none, and one given up half way, then 200 ticks, give the
## same park as a twin that never planned.
func test_planning_on_ghost_ground_leaves_the_park_as_its_twin() -> void:
	var a: Array = _hill(Vector2i(20, 28), 1)
	var b: Array = _hill(Vector2i(20, 28), 1)
	if a.is_empty() or b.is_empty():
		return
	var p: Park = a[0]
	var twin: Park = b[0]
	var r: Ride = a[1]
	assert_eq(SaveStore.state_hash(p), SaveStore.state_hash(twin), "twins to start")
	assert_true(bool(RideLink.plan_ride(p, r.id)["ok"]), "found")
	# Given up half way: two steps, then the park ticks on.
	RideLink.forget()
	RideLink.plan_ride(p, r.id, false)
	RideLink.plan_ride(p, r.id, false)
	assert_true(RideLink.looking(p, r.id), "half way")
	for i: int in 100:
		p.tick()
		twin.tick()
	RideLink.look_on(p)
	# Not found: the land round the station is not the park's for one plan.
	var ring: Array[Vector2i] = []
	for y: int in range(26, 32):
		for x: int in range(16, 26):
			var t: Vector2i = Vector2i(x, y)
			if p.world.is_owned(t) and not r.body_tiles().has(t):
				ring.append(t)
	for park: Park in [p, twin]:
		for t: Vector2i in ring:
			park.world.set_owned(t, false)
	RideLink.forget()
	assert_false(bool(RideLink.plan_ride(p, r.id)["ok"]), "not found")
	for park: Park in [p, twin]:
		for t: Vector2i in ring:
			park.world.set_owned(t, true)
	for i: int in 100:
		p.tick()
		twin.tick()
	assert_false(p.world.ghost_ground_on)
	assert_eq(p.world.corners, twin.world.corners)
	assert_eq(SaveStore.state_hash(p), SaveStore.state_hash(twin), "the same park after 200 ticks")


## A copy is never made of ghost ground, and asking for one does not end
## the ghost of the plan that asked.
func test_what_if_refuses_while_the_ground_is_a_ghost() -> void:
	var made: Array = _hill(Vector2i(20, 28), 1)
	if made.is_empty():
		return
	var p: Park = made[0]
	var c: int = p.world.corner(5, 5)
	p.world.ghost_ground([[5, 5, c, c + 1]])
	assert_null(SaveStore.what_if(p, []), "no copy of ghost ground")
	assert_true(p.world.ghost_ground_on, "the plan's ghost stays")
	p.world.end_ghost_ground()
	assert_eq(p.world.corner(5, 5), c)
	assert_not_null(SaveStore.what_if(p, []), "a copy of the true ground")


## A change to the park drops a plan in slices half way: no ghost, nothing
## left waiting, and the next ask starts again from the park as it is now.
func test_a_change_drops_the_plan_half_way() -> void:
	var made: Array = _hill(Vector2i(20, 28), 1)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var whole: Dictionary = RideLink.plan_ride(p, r.id)
	RideLink.forget()
	assert_true(bool(RideLink.plan_ride(p, r.id, false)["looking"]))
	RideLink.look_on(p)
	assert_true(RideLink.looking(p, r.id), "half way")
	var corners: PackedInt32Array = p.world.corners.duplicate()
	# A path piece far off changes the paths version.
	var laid: CommandResult = null
	for y: int in range(2, p.world.height - 2):
		for x: int in range(2, 12):
			var t: Vector2i = Vector2i(x, y)
			var c: Dictionary = WorldArea.path_place([[t.x, t.y, p.world.tile_top(t), -1]], PathNode.KIND_PATH, "paved")
			if laid == null and p.world.tile_low(t) == p.world.tile_top(t) and p.check(c).ok:
				laid = p.execute(c)
	if laid == null:
		fail("no tile for a path")
		return
	assert_true(laid.ok, "a path far off: %s" % laid.error)
	assert_false(RideLink.look_on(p), "dropped, not ended")
	assert_false(RideLink.looking(p, r.id))
	assert_false(p.world.ghost_ground_on)
	assert_eq(p.world.corners, corners)
	p.execute(laid.inverse[0])
	var again: Dictionary = RideLink.plan_ride(p, r.id)
	assert_eq(JSON.stringify(again["commands"]), JSON.stringify(whole["commands"]), "the same plan from the start")


## The plain calls never stop half way, even while a plan in slices waits.
func test_plain_calls_run_to_the_end_beside_a_plan_in_slices() -> void:
	var made: Array = _hill(Vector2i(20, 28), 1)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var whole: Dictionary = RideLink.plan_ride(p, r.id)
	var one: Dictionary = RideLink.plan(p, r.id)
	var plain: Dictionary = RideLink._plan_ride(p, r.id)
	RideLink.forget()
	assert_true(bool(RideLink.plan_ride(p, r.id, false)["looking"]))
	assert_eq(JSON.stringify(RideLink.plan(p, r.id)), JSON.stringify(one), "plan() whole")
	assert_eq(JSON.stringify(RideLink._plan_ride(p, r.id)["commands"]), JSON.stringify(plain["commands"]), "the plain plan whole")
	assert_true(RideLink.looking(p, r.id), "the plan in slices still waits")
	var end: Dictionary = RideLink.plan_ride(p, r.id)
	assert_false(bool(end["looking"]))
	assert_eq(JSON.stringify(end["commands"]), JSON.stringify(whole["commands"]))
