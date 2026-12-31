# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Underground building (DESIGN 5.9, 1.x layers, 5.3, 16.4, ECONOMY 2.2 and
## 2.4, RATINGS 9.3): the scenario switch, tunnel paths, track and gates in
## the ground, land and water edits over a tunnel, undo, save and load, and
## the reads for the renderer.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")
const G: int = F.GROUND
## The hill: corners 5..9 at 18 m, the next ring at 14 m, then 10 m.
const HILL: Rect2i = Rect2i(5, 5, 4, 4)
const HILL_TOP: int = 18
const ROW: int = 6

static var _lib: DefLibrary


func after_each() -> void:
	# Some tests turn the switch on in the shared sandbox definition.
	if _lib != null and _lib.scenario("sandbox_meadow") != null:
		_lib.scenario("sandbox_meadow").underground = false


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## The fixture park with a hill, underground building on or off.
func _hill_park(on: bool) -> Park:
	var p: Park = F.park()
	assert_true(p.execute(LandArea.level(HILL, HILL_TOP)).ok, "the hill")
	p.world.underground = on
	return p


## A level path through the hill along ROW, x 2 to 11, at the ground of x 2.
func _through(p: Park) -> CommandResult:
	return p.execute(WorldArea.path_place(F.stroke(F.row(ROW, 2, 11)), PathNode.KIND_PATH, "paved"))


func _node(p: Park, x: int) -> PathNode:
	return F.node_at(p, Vector2i(x, ROW))


# The switch -------------------------------------------------------------------

func test_the_switch_is_off_by_default_and_the_terrain_stays_in_the_way() -> void:
	assert_false(ScenarioDef.new().underground, "off unless a scenario asks")
	var p: Park = _hill_park(false)
	var r: CommandResult = _through(p)
	assert_false(r.ok)
	assert_eq(r.error, "terrain", "UX 402: terrain in the way")
	assert_eq(int(r.data["ok_count"]), 2, "only the 2 tiles in the open")


func test_a_scenario_with_the_switch_sets_the_world_flag_at_start_and_after_a_load() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var def: ScenarioDef = lib.scenario("sandbox_meadow")
	assert_not_null(def)
	def.underground = true
	var p: Park = Park.new(lib, 5)
	p.scenario.start(p, def)
	assert_true(p.world.underground)
	var data: Dictionary = SaveStore.park_to_dict(p)
	var loaded: Park = SaveStore.park_from_dict(data, lib)
	assert_not_null(loaded)
	assert_true(loaded.world.underground, "comes from the scenario after a load")
	# The scenario file turns it off later: the park keeps what it started
	# with, which only helps (ScenarioRules).
	def.underground = false
	var kept: Park = SaveStore.park_from_dict(data, lib)
	assert_true(kept.world.underground, "a running park keeps it")
	var rules: Dictionary = (data["scenario"] as Dictionary)["rules"]
	rules["underground"] = false
	var off: Park = SaveStore.park_from_dict(data, lib)
	assert_false(off.world.underground, "off in both: off")
	def.underground = true
	var on: Park = SaveStore.park_from_dict(data, lib)
	assert_true(on.world.underground, "turned on in the file later: on, it only helps")


# Paths ------------------------------------------------------------------------

func test_a_level_path_goes_through_a_hill_as_a_tunnel() -> void:
	var p: Park = _hill_park(true)
	var cash: int = p.finance.cash
	var r: CommandResult = _through(p)
	assert_true(r.ok, r.error)
	var w: World = p.world
	assert_eq(Underground.path_state(w, _node(p, 2)), Underground.SURFACE)
	assert_eq(Underground.path_state(w, _node(p, 3)), Underground.PORTAL, "the hillside")
	for x: int in range(4, 10):
		assert_eq(Underground.path_state(w, _node(p, x)), Underground.BELOW, "inside at %d" % x)
	assert_eq(Underground.path_state(w, _node(p, 10)), Underground.PORTAL)
	assert_eq(Underground.path_state(w, _node(p, 11)), Underground.SURFACE)
	# ECONOMY 2.2: $12 paved, +$20 for each of the 8 tunnel tiles.
	assert_eq(r.cost, 10 * 1200 + 8 * 2000)
	assert_eq(p.finance.cash, cash - r.cost)
	assert_eq(Underground.depth(w, Vector2i(6, ROW), G), HILL_TOP - G, "8 m below ground")
	assert_eq(Underground.depth(w, Vector2i(2, ROW), G), 0)


func test_the_portals_open_toward_the_surface_pieces() -> void:
	var p: Park = _hill_park(true)
	assert_true(_through(p).ok)
	var w: World = p.world
	var west: int = 1 << World.DIRS.find(Vector2i(-1, 0))
	var east: int = 1 << World.DIRS.find(Vector2i(1, 0))
	assert_eq(Underground.path_openings(w, _node(p, 3)), west)
	assert_eq(Underground.path_openings(w, _node(p, 10)), east)
	assert_eq(Underground.path_openings(w, _node(p, 6)), 0, "no opening deep inside")
	assert_eq(Underground.path_openings(w, _node(p, 2)), 0, "a surface piece is no portal")
	var below: PackedInt32Array = Underground.paths_below(w, Rect2i(0, 0, F.SIZE, F.SIZE))
	assert_eq(below.size(), 8)
	assert_eq(Underground.paths_below(w, Rect2i(0, 0, 3, F.SIZE)).size(), 0)
	assert_eq(Underground.first_below(p), Vector2i(3, ROW))


func test_a_tunnel_path_is_linked_through_covered_and_hides_the_scenery() -> void:
	var p: Park = _hill_park(true)
	assert_true(_through(p).ok)
	var east: int = World.DIRS.find(Vector2i(1, 0))
	for x: int in range(2, 11):
		assert_eq(_node(p, x).links[east], _node(p, x + 1).id, "linked at %d" % x)
	p.services.refresh(p)
	assert_false(p.services.covered_node(_node(p, 2).id))
	assert_true(p.services.covered_node(_node(p, 6).id), "16.4: covered for rain")
	assert_true(p.services.tunnel_node(_node(p, 6).id), "18.4: no scenery seen")
	assert_true(p.services.tunnel_node(_node(p, 3).id), "the hillside piece too")
	# Wayfinding walks through it like any path.
	var g: PathGraph = p.world.paths
	g.request(_node(p, 11).id)
	F.settle(p)
	assert_eq(g.distance(_node(p, 2).id, _node(p, 11).id), 9)
	assert_eq(g.next_step(_node(p, 3).id, _node(p, 11).id), _node(p, 4).id)


func test_a_path_on_top_of_the_hill_crosses_over_the_tunnel() -> void:
	var p: Park = _hill_park(true)
	assert_true(_through(p).ok)
	var cross: Array = []
	for y: int in range(5, 9):
		cross.append([6, y, HILL_TOP, -1])
	var r: CommandResult = p.execute(WorldArea.path_place(cross, PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 4 * 1200, "no tunnel extra on top")
	assert_eq(p.world.paths.nodes_at(Vector2i(6, ROW)).size(), 2, "one above the other")


func test_ramps_lead_down_into_the_ground() -> void:
	var p: Park = _hill_park(true)
	var s: int = World.DIRS.find(Vector2i(0, 1))
	# Down from the hilltop at 18 m: the deck falls 2 m a tile going south,
	# so its high edge points north.
	var n: int = World.DIRS.find(Vector2i(0, -1))
	var tiles: Array = [[6, 6, 18, -1], [6, 7, 16, n], [6, 8, 14, n]]
	var r: CommandResult = p.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)
	var w: World = p.world
	var top: PathNode = F.node_at(p, Vector2i(6, 6))
	assert_eq(Underground.path_state(w, top), Underground.SURFACE)
	assert_ne(Underground.path_state(w, F.node_at(p, Vector2i(6, 8))), Underground.SURFACE, "dug in")
	assert_eq(top.links[s], F.node_at(p, Vector2i(6, 7)).id, "the ramp is linked")


func test_a_tunnel_may_pass_under_a_lake_only_below_the_bed() -> void:
	var p: Park = _hill_park(true)
	var w: World = p.world
	var t: Vector2i = Vector2i(6, ROW)
	w.set_water(t, HILL_TOP + 2)
	assert_true(w.is_water(t))
	var deep: CommandResult = p.execute(WorldArea.path_place([[6, ROW, G, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(deep.ok, deep.error)
	var high: CommandResult = p.execute(WorldArea.path_place([[7, ROW, HILL_TOP - 2, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(high.ok, "a dry tile")
	w.set_water(Vector2i(7, ROW), HILL_TOP + 2)
	var p2: Park = _hill_park(true)
	p2.world.set_water(t, HILL_TOP + 2)
	var shallow: CommandResult = p2.execute(WorldArea.path_place([[6, ROW, HILL_TOP - 2, -1]], PathNode.KIND_PATH, "paved"))
	assert_false(shallow.ok)
	assert_eq(shallow.error, "water", "the head room would reach the lake")


func test_undo_takes_the_tunnel_away_and_pays_it_back() -> void:
	var p: Park = _hill_park(true)
	var cash: int = p.finance.cash
	var r: CommandResult = _through(p)
	assert_true(r.ok)
	for inv: Dictionary in r.inverse:
		assert_true(p.execute(inv).ok)
	assert_eq(p.world.paths.ids.size(), 0)
	assert_eq(p.finance.cash, cash)


# Land and water over a tunnel ---------------------------------------------------

func test_land_edits_keep_the_cover_or_are_refused() -> void:
	var p: Park = _hill_park(true)
	assert_true(_through(p).ok)
	# Down to 14 m over x 6..7: still 1 m of cover over the 13 m head room.
	var keep: CommandResult = p.execute(LandArea.level(Rect2i(6, 5, 2, 3), G + 4))
	assert_true(keep.ok, keep.error)
	var cut: CommandResult = p.execute(LandArea.level(Rect2i(6, 5, 2, 3), G + 2))
	assert_false(cut.ok)
	assert_eq(cut.error, "cuts", "would break into the tunnel")
	var up: CommandResult = p.execute(LandArea.raise(Rect2i(6, 5, 2, 3), 2))
	assert_true(up.ok, up.error)
	var side: CommandResult = p.execute(LandArea.raise(Rect2i(3, ROW, 1, 1), 1))
	assert_false(side.ok, "the hillside piece rests on the ground")


func test_water_over_a_tunnel_needs_cover() -> void:
	var p: Park = _hill_park(true)
	assert_true(_through(p).ok)
	var lake: CommandResult = p.execute(LandArea.water(Rect2i(6, 5, 2, 3), HILL_TOP + 1))
	assert_true(lake.ok, "covered: %s %s" % [lake.error, lake.data])
	var off: Park = _hill_park(true)
	assert_true(_through(off).ok)
	off.world.underground = false
	var refused: CommandResult = off.execute(LandArea.water(Rect2i(6, 5, 2, 3), HILL_TOP + 1))
	assert_false(refused.ok, "without the switch, as before")


# Save, load and determinism ------------------------------------------------------

func _tunnel_park(seed_value: int) -> Park:
	var lib: DefLibrary = _defs()
	var def: ScenarioDef = lib.scenario("sandbox_meadow")
	def.underground = true
	var p: Park = Park.new(lib, seed_value)
	p.scenario.start(p, def)
	var w: World = p.world
	var at: Vector2i = Vector2i(-1, -1)
	# A spot of owned land well inside the map.
	for y: int in range(8, w.height - 8):
		for x: int in range(8, w.width - 12):
			if at.x < 0 and _owned_block(w, Rect2i(x - 3, y - 3, 12, 7)):
				at = Vector2i(x, y)
	assert_true(at.x >= 0, "owned land for the hill")
	var base: int = w.tile_low(at)
	assert_true(p.execute(LandArea.level(Rect2i(at.x + 3, at.y - 1, 3, 3), base + 8)).ok, "hill")
	var tiles: Array = []
	for x: int in range(at.x, at.x + 9):
		tiles.append([x, at.y, base, -1])
	var r: CommandResult = p.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, "tunnel: %s %s" % [r.error, r.data])
	return p


func _owned_block(w: World, rect: Rect2i) -> bool:
	var h: int = w.tile_low(rect.position)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var t: Vector2i = Vector2i(x, y)
			if not w.in_map(t) or not w.is_owned(t) or w.tile_low(t) != h or w.tile_top(t) != h or w.is_water(t) or not w.elements_at(t).is_empty():
				return false
	return true


func test_a_park_with_a_tunnel_saves_and_loads_to_the_same_hash() -> void:
	var p: Park = _tunnel_park(11)
	for i: int in 200:
		p.tick()
	var loaded: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(p), _defs())
	assert_not_null(loaded, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(p))
	assert_ne(Underground.first_below(loaded), Vector2i(-1, -1), "the tunnel is still there")
	for i: int in 200:
		p.tick()
		loaded.tick()
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(p), "and runs the same after")
	_defs().scenario("sandbox_meadow").underground = false


func test_a_tunnel_in_a_save_for_a_park_without_the_switch_loads_safely() -> void:
	var p: Park = _tunnel_park(13)
	var data: Dictionary = SaveStore.park_to_dict(p)
	_defs().scenario("sandbox_meadow").underground = false
	((data["scenario"] as Dictionary)["rules"] as Dictionary)["underground"] = false
	var loaded: Park = SaveStore.park_from_dict(data, _defs())
	assert_not_null(loaded, SaveStore.last_error)
	assert_false(loaded.world.underground)
	assert_ne(Underground.first_below(loaded), Vector2i(-1, -1), "what is built stays")
	for i: int in 100:
		loaded.tick()
	var tile: Vector2i = Underground.first_below(loaded)
	var more: CommandResult = loaded.execute(WorldArea.path_place([[tile.x, tile.y + 1, loaded.world.paths.nodes_at(tile)[0].z, -1]], PathNode.KIND_PATH, "paved"))
	assert_false(more.ok and Underground.path_state(loaded.world, F.node_at(loaded, tile + Vector2i(0, 1))) != Underground.SURFACE, "but no new tunnel")


func test_two_parks_with_the_same_tunnels_stay_the_same() -> void:
	var a: Park = _tunnel_park(21)
	var b: Park = _tunnel_park(21)
	for i: int in 300:
		a.tick()
		b.tick()
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))
	_defs().scenario("sandbox_meadow").underground = false


# Track --------------------------------------------------------------------------

const TZ: int = 12
const TROW: int = 30


## A flat owned park at 12 m with a hill from x 20 to 29 at 30 m.
func _track_park(on: bool) -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, TZ)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	assert_true(p.execute(LandArea.level(Rect2i(20, 24, 10, 12), 30)).ok, "the hill")
	p.world.underground = on
	return p


func _straight_to(p: Park, id: int, x_end: int) -> Array[CommandResult]:
	var out: Array[CommandResult] = []
	var r: Ride = p.rides.ride(id)
	for i: int in 40:
		var end: Vector3 = r.track.end_position(true)
		if floori(end.x / World.TILE) >= x_end:
			break
		var res: CommandResult = p.execute(TrackArea.track_build(id, true, "straight"))
		out.append(res)
		if not res.ok:
			break
	return out


func test_track_into_the_hill_is_refused_without_the_switch() -> void:
	var p: Park = _track_park(false)
	var start: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 6, TROW, TZ, 1, 4))
	assert_true(start.ok, start.error)
	var built: Array[CommandResult] = _straight_to(p, int(start.data["id"]), 26)
	var last: CommandResult = built[built.size() - 1]
	assert_false(last.ok)
	assert_eq(last.error, "terrain")


func test_track_through_the_hill_costs_half_again_with_no_supports() -> void:
	var p: Park = _track_park(true)
	var start: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 6, TROW, TZ, 1, 4))
	assert_true(start.ok, start.error)
	var id: int = int(start.data["id"])
	var built: Array[CommandResult] = _straight_to(p, id, 28)
	var r: Ride = p.rides.ride(id)
	var open_cost: int = -1
	var dug_cost: int = -1
	for i: int in built.size():
		assert_true(built[i].ok, built[i].error)
		var seg: TrackSegment = r.track.segments[i + 1]
		if Underground.fully_below(p.world, seg):
			dug_cost = built[i].cost
		elif open_cost < 0:
			open_cost = built[i].cost
	assert_true(dug_cost > 0, "some pieces wholly inside the hill")
	assert_eq(dug_cost, TrackArea._dollars(open_cost * 1.5), "ECONOMY 2.4: x 1.5, no supports")
	var tiles: Array[Dictionary] = Underground.track_tiles(p, r)
	assert_false(tiles.is_empty())
	var portals: int = 0
	for t: Dictionary in tiles:
		if int(t["state"]) == Underground.PORTAL or int(t["openings"]) != 0:
			portals += 1
	assert_true(portals > 0, "a tunnel mouth at the hillside")
	assert_true(RideBonus.tunnel_tiles(p, r) > 0, "RATINGS 9.3")
	assert_eq(Underground.rides_below(p, Rect2i(0, 0, 64, 64)), PackedInt32Array([id]))
	assert_eq(Underground.rides_below(p, Rect2i(0, 0, 10, 64)).size(), 0)


func test_a_station_and_its_gates_dug_into_the_hill() -> void:
	var p: Park = _track_park(true)
	var start: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 22, TROW, TZ, 1, 4))
	assert_true(start.ok, start.error)
	var id: int = int(start.data["id"])
	var south: int = World.DIRS.find(Vector2i(0, 1))
	var r: Ride = p.rides.ride(id)
	var gate_tile: Vector2i = r.body_tiles()[1] + World.DIRS[south]
	var gate: CommandResult = p.execute(RideArea.ride_gate(id, "entrance", gate_tile.x, gate_tile.y, south))
	assert_true(gate.ok, "%s %s" % [gate.error, gate.data])
	assert_eq(gate.cost, RideStore.ENTRANCE_COST + 5000, "ECONOMY 2.4: +$50 underground")
	assert_eq(Underground.gate_tiles_below(p, r), [gate_tile] as Array[Vector2i])
	var off: Park = _track_park(false)
	var refused: CommandResult = off.execute(TrackArea.track_start("junior_coaster", 22, TROW, TZ, 1, 4))
	assert_false(refused.ok, "no station in the hill without the switch")


# The scenario editor -------------------------------------------------------------

func test_the_editor_asks_for_the_rule_when_something_is_underground() -> void:
	var p: Park = ScenarioEditor.new_session(_defs(), 48, 48, 7)
	assert_true(p.world.underground, "an editing session may always dig")
	var w: World = p.world
	assert_true(p.execute(ScenarioEditArea.land(Rect2i(10, 10, 24, 24), "owned")).ok)
	assert_true(p.execute(LandArea.level(Rect2i(20, 20, 4, 4), w.tile_low(Vector2i(20, 20)) + 8)).ok)
	var base: int = w.tile_low(Vector2i(16, 21))
	var tiles: Array = []
	for x: int in range(16, 28):
		tiles.append([x, 21, base, -1])
	var r: CommandResult = p.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, "%s %s" % [r.error, r.data])
	assert_true(_codes(ScenarioEditor.problems(p)).has("underground_off"))
	assert_false(ScenarioEditor.to_scenario(p).has("underground"), "left out while off")
	assert_true(p.execute(ScenarioEditArea.rule("underground", 1)).ok)
	assert_false(_codes(ScenarioEditor.problems(p)).has("underground_off"))
	assert_true(bool(ScenarioEditor.to_scenario(p)["underground"]))
	# Played from the file, the tunnel is built again.
	var played: Dictionary = ScenarioEditor.test_play(p)
	var park: Park = played["park"]
	assert_not_null(park)
	assert_eq((played["errors"] as PackedStringArray).size(), 0, str(played["errors"]))
	if park != null:
		assert_true(park.world.underground)
		assert_eq(Underground.first_below(park), Underground.first_below(p))
	assert_true(p.execute(ScenarioEditArea.rule("underground", 0)).ok)
	var refused: Dictionary = ScenarioEditor.play_data(JSON.parse_string(JSON.stringify(ScenarioEditor.to_scenario(p))), _defs())
	assert_true((refused["errors"] as PackedStringArray).size() > 0, "a tunnel in a park without the switch is refused")


func _codes(list: Array[Dictionary]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for d: Dictionary in list:
		out.append(str(d.get("code", "")))
	return out


# Stalls and facilities ----------------------------------------------------------

func test_a_stall_and_a_restroom_dug_into_the_hill_beside_a_tunnel() -> void:
	var p: Park = _track_park(true)
	var east: int = World.DIRS.find(Vector2i(1, 0))
	var west: int = World.DIRS.find(Vector2i(-1, 0))
	# A tunnel along row 30 from the open ground into the hill.
	var tiles: Array = []
	for x: int in range(14, 27):
		tiles.append([x, TROW, TZ, -1])
	var path: CommandResult = p.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	assert_true(path.ok, "%s %s" % [path.error, path.data])
	var south: int = World.DIRS.find(Vector2i(0, 1))
	var north: int = World.DIRS.find(Vector2i(0, -1))
	# Counters face the tunnel: north of it facing south, south facing north.
	var burger: StallDef = p.defs.stall("burger_stall")
	var cash: int = p.finance.cash
	var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 24, TROW - 1, south, TZ))
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	assert_eq(placed.cost, burger.build_cost + 30000, "ECONOMY 2.4: +$300 underground")
	assert_eq(p.finance.cash, cash - placed.cost)
	var st: Stall = p.stalls.stall(int(placed.data["id"]))
	assert_eq(st.base_z, TZ)
	assert_true(Underground.stall_below(p.world, st))
	p.tick()
	assert_ne(st.node, 0, "guests reach it from the tunnel")
	var loo: CommandResult = p.execute(RideArea.stall_place("restroom", 22, TROW + 1, north, TZ))
	assert_true(loo.ok, "%s %s" % [loo.error, loo.data])
	assert_eq(Underground.stalls_below(p, Rect2i(0, 0, 64, 64)).size(), 2)
	# On the ground, with or without z, nothing extra.
	var top: CommandResult = p.execute(RideArea.stall_place("burger_stall", 8, 8, east))
	assert_true(top.ok, top.error)
	assert_eq(top.cost, burger.build_cost)
	var top_z: CommandResult = p.execute(RideArea.stall_place("burger_stall", 10, 8, east, TZ))
	assert_true(top_z.ok, top_z.error)
	assert_eq(top_z.cost, burger.build_cost)
	var wrong: CommandResult = p.execute(RideArea.stall_place("burger_stall", 12, 8, west, TZ + 2))
	assert_eq(wrong.error, "not_level", "z must match the ground above ground")
	# Hostile values.
	var bad: Dictionary = RideArea.stall_place("burger_stall", 24, TROW + 1, north)
	for v: Variant in [-1, 65, 1.5, "12", null]:
		bad["z"] = v
		assert_eq(p.execute(bad).error, "bad_value", "z %s" % str(v))
	# Save and load keep it.
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), _defs())
	assert_not_null(q, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	assert_eq(q.stalls.stall(st.id).node, st.node)


func test_no_stall_below_ground_without_the_switch() -> void:
	var p: Park = _track_park(false)
	var south: int = World.DIRS.find(Vector2i(0, 1))
	var r: CommandResult = p.execute(RideArea.stall_place("burger_stall", 24, TROW - 1, south, TZ))
	assert_false(r.ok)
	assert_eq(r.error, "not_level", "the ground is at 30 m there")
