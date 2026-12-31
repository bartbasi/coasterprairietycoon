# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A ready made coaster's check asks each gate what ride_gate asks it, the
## wall on its front edge included (review 2026-12-28, R17-L5), and digs a
## gate out below the ground in an underground park as ride_gate does. So
## the check and the place agree on which gates are built, and the price is
## what is paid.

const HOPPER: String = "junior_coaster_meadow_hopper"
const FENCE: String = "fence_plain"
const AT: Vector2i = Vector2i(20, 30)
const Z: int = 12

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## A flat owned park at 12 m with money and no scenario.
func _money_park() -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, 12)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	return p


## A fence on the front edge of the gate the check lists as which (and
## station). Returns that gate.
func _fence_in_front(p: Park, check: CommandResult, which: String, station: int) -> Dictionary:
	for g: Dictionary in check.data["gates"]:
		if str(g["which"]) == which and int(g["station"]) == station:
			var placed: CommandResult = p.execute(WorldArea.scenery_place_edge(FENCE, int(g["x"]), int(g["y"]), int(g["dir"])))
			assert_true(placed.ok, "fence: %s" % placed.error)
			return g
	fail("no %s at station %d in %s" % [which, station, str(check.data["gates"])])
	return {}


## Places the design and checks that the place built what the check listed
## and took what it priced.
func _place_agrees(p: Park, d: TrackDesign, at: Vector2i, rot: int, check: CommandResult) -> Ride:
	var cash: int = p.finance.cash
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), at.x, at.y, Z, rot))
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	if not placed.ok:
		return null
	assert_eq(cash - p.finance.cash, check.cost, "the price is what is paid")
	assert_eq((placed.data["skipped"] as Array).size(), (check.data["skipped"] as Array).size(), "the place skips no more than the check")
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	for g: Dictionary in check.data["gates"]:
		var tile: Vector2i = Vector2i(int(g["x"]), int(g["y"]))
		var s: int = int(g["station"])
		var built: Vector2i
		if s == 0:
			built = r.entrance if str(g["which"]) == "entrance" else r.exit
		else:
			var station: TrackStation = r.platforms[s - 1] if s - 1 < r.platforms.size() else null
			built = Vector2i(-1, -1) if station == null else (station.entrance if str(g["which"]) == "entrance" else station.exit)
		assert_eq(built, tile, "%s of station %d is built where the check said" % [g["which"], s])
	return r


func _wall_in_front_of(which: String) -> void:
	var p: Park = _money_park()
	var d: TrackDesign = _defs().designs[HOPPER]
	var open: CommandResult = DesignArea.check_design(p, d, AT.x, AT.y, Z, 0)
	assert_true(open.ok, open.error)
	assert_eq((open.data["gates"] as Array).size(), 2, "both gates fit on open ground")
	var gate: Dictionary = _fence_in_front(p, open, which, 0)
	var check: CommandResult = DesignArea.check_design(p, d, AT.x, AT.y, Z, 0)
	assert_true(check.ok, check.error)
	var skipped: Array = check.data["skipped"]
	assert_eq(skipped.size(), 1)
	if skipped.size() == 1:
		assert_eq(str((skipped[0] as Dictionary)["which"]), which)
		assert_eq(str((skipped[0] as Dictionary)["error"]), "wall")
	var gate_cost: int = RideStore.ENTRANCE_COST if which == "entrance" else RideStore.EXIT_COST
	assert_eq(open.cost - check.cost, gate_cost, "the walled gate is not priced")
	var r: Ride = _place_agrees(p, d, AT, 0, check)
	if r != null:
		var built: Vector2i = r.entrance if which == "entrance" else r.exit
		assert_eq(built, Vector2i(-1, -1), "the walled %s is left for the player" % which)
		assert_ne(Vector2i(int(gate["x"]), int(gate["y"])), Vector2i(-1, -1))


func test_a_wall_in_front_of_the_entrance() -> void:
	_wall_in_front_of("entrance")


func test_a_wall_in_front_of_the_exit() -> void:
	_wall_in_front_of("exit")


func test_check_stays_pure_with_a_walled_gate() -> void:
	var p: Park = _money_park()
	var d: TrackDesign = _defs().designs[HOPPER]
	_fence_in_front(p, DesignArea.check_design(p, d, AT.x, AT.y, Z, 0), "entrance", 0)
	var before: String = SaveStore.state_hash(p)
	DesignArea.check_design(p, d, AT.x, AT.y, Z, 0)
	p.check(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 0))
	assert_eq(SaveStore.state_hash(p), before)


## A monorail with a second station and gates there, built on the
## designer's field and taken out, as test_track_design.gd does.
func _two_station_design() -> TrackDesign:
	var p: Park = Park.new(_defs(), 3)
	p.scenario.start(p, _defs().designer())
	var res: CommandResult = p.execute(TrackArea.track_start("monorail", 6, 10, Z, 1, 4))
	assert_true(res.ok, res.error)
	if not res.ok:
		return null
	var id: int = int(res.data["id"])
	for piece: String in ["straight", "straight", "curve_large_r", "curve_large_r", "straight", "platform", "platform", "platform", "straight"]:
		var built: CommandResult = p.execute(TrackArea.track_build(id, true, piece, "", 0))
		assert_true(built.ok, "%s %s" % [piece, built.error])
	var r: Ride = p.rides.ride(id)
	if not r.track.is_circuit_complete():
		var route: Dictionary = TrackBuilder.close_circuit(p, id)
		if not route.is_empty():
			p.execute(route)
	if not r.track.is_circuit_complete() or r.track.station_count() != 2:
		fail("no two station monorail")
		return null
	p.rides.sync_platforms(p, r)
	for s: int in 2:
		for which: String in ["entrance", "exit"]:
			var done: bool = false
			for tile: Vector2i in r.track.station_tiles(s):
				for dir: int in 4:
					if not done and p.execute(RideArea.ride_gate(id, which, tile.x + World.DIRS[dir].x, tile.y + World.DIRS[dir].y, dir, s)).ok:
						done = true
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < 20000 and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	var d: TrackDesign = TrackDesign.from_ride(p, id)
	assert_eq(d.problem, "")
	return d if d.problem == "" else null


func test_a_wall_in_front_of_a_second_stations_gate() -> void:
	var d: TrackDesign = _two_station_design()
	if d == null:
		return
	var p: Park = _money_park()
	var at: Vector2i = Vector2i(6, 10)
	var open: CommandResult = DesignArea.check_design(p, d, at.x, at.y, Z, 1)
	assert_true(open.ok, "%s %s" % [open.error, open.data])
	if not open.ok:
		return
	var which: String = ""
	for g: Dictionary in open.data["gates"]:
		if int(g["station"]) == 1 and which == "":
			which = str(g["which"])
	assert_ne(which, "", "a gate at the second station fits on open ground")
	if which == "":
		return
	_fence_in_front(p, open, which, 1)
	var check: CommandResult = DesignArea.check_design(p, d, at.x, at.y, Z, 1)
	assert_true(check.ok, check.error)
	var walled: bool = false
	for g: Dictionary in check.data["skipped"]:
		walled = walled or (int(g["station"]) == 1 and str(g["which"]) == which and str(g["error"]) == "wall")
	assert_true(walled, "the second station's gate is left out: %s" % str(check.data["skipped"]))
	var gate_cost: int = RideStore.ENTRANCE_COST if which == "entrance" else RideStore.EXIT_COST
	assert_eq(open.cost - check.cost, gate_cost, "and not priced")
	_place_agrees(p, d, at, 1, check)


func test_underground_gates_are_dug_out_and_priced_as_the_place_builds_them() -> void:
	var p: Park = _money_park()
	p.world.underground = true
	var d: TrackDesign = _defs().designs[HOPPER]
	var deep: int = Z - 8
	var check: CommandResult = DesignArea.check_design(p, d, AT.x, AT.y, deep, 0)
	assert_true(check.ok, "%s %s" % [check.error, check.data])
	if not check.ok:
		return
	assert_eq((check.data["gates"] as Array).size(), 2, "both gates are dug out: %s" % str(check.data["skipped"]))
	assert_true(RideArea.gate_dug(p, AT + Vector2i(-1, -1), deep))
	var cash: int = p.finance.cash
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, deep, 0))
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	if not placed.ok:
		return
	assert_eq((placed.data["skipped"] as Array).size(), 0)
	assert_eq(cash - p.finance.cash, check.cost, "the dig is in the price and in what is paid")
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	for g: Dictionary in check.data["gates"]:
		var built: Vector2i = r.entrance if str(g["which"]) == "entrance" else r.exit
		assert_eq(built, Vector2i(int(g["x"]), int(g["y"])))
