# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Entrances and exits on a plinth (DESIGN 9.1, decided 2026-12-30): a gate
## stands level with its station, over ground that is up to 2 m lower, flat
## or sloped, for no more than a gate on the ground. Ground higher than the
## station or lower still refuses it. Nothing is built or dug under a plinth
## while it stands, and old parks load the same.

const COASTER: String = "junior_coaster"
const HOPPER: String = "junior_coaster_meadow_hopper"
const Z: int = 12
## The station: 4 tiles from (20, 30) going east. Gates go on row 31.
const AT: Vector2i = Vector2i(20, 30)
const GATE: Vector2i = Vector2i(21, 31)
const FIXTURES: PackedStringArray = ["format_1_slice.json", "format_2_slice.json", "format_3_slice.json", "format_4_busy.json", "format_5_busy.json", "format_5_edges.json"]

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## A flat owned park at 12 m with money, its corners along row 32 moved by
## drop meters (negative lowers): the far side of the gate row slopes.
func _park(drop: int) -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, Z)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	for x: int in range(16, 30):
		p.world.set_corner(x, 32, Z + drop)
	return p


## A closed junior coaster station there. Returns its ride.
func _station(p: Park) -> Ride:
	var res: CommandResult = p.execute(TrackArea.track_start(COASTER, AT.x, AT.y, Z, 1, 4))
	assert_true(res.ok, "station: %s %s" % [res.error, res.data])
	return p.rides.ride(int(res.data["id"])) if res.ok else null


## The entrance on GATE, facing away from the station.
func _gate_cmd(r: Ride) -> Dictionary:
	return RideArea.ride_gate(r.id, "entrance", GATE.x, GATE.y, 2)


func test_a_gate_stands_on_a_plinth_over_ground_up_to_2_m_lower() -> void:
	for drop: int in [-1, -2]:
		var p: Park = _park(drop)
		var r: Ride = _station(p)
		if r == null:
			fail("setup: no station")
			return
		assert_eq(p.world.tile_low(GATE), Z + drop, "sloped ground under the gate")
		var check: CommandResult = p.check(_gate_cmd(r))
		assert_true(check.ok, "drop %d: %s %s" % [drop, check.error, check.data])
		assert_eq(check.cost, RideStore.ENTRANCE_COST, "a plinth costs nothing more")
		var cash: int = p.finance.cash
		var placed: CommandResult = p.execute(_gate_cmd(r))
		assert_true(placed.ok, "placed")
		assert_eq(cash - p.finance.cash, check.cost, "paid what the check said")
		assert_eq(r.entrance, GATE)
		var box: Dictionary = {}
		for e: Dictionary in p.world.elements_at(GATE):
			if int(e["kind"]) == World.EL_RIDE and int(e["id"]) == r.id:
				box = e
		assert_eq(int(box.get("from", -1)), Z + drop, "the box starts at the ground's lowest corner")
		assert_eq(int(box.get("to", -1)), Z + 4, "and ends where a gate on the ground does")
		# Moved to the next plinth, free; the move undone; the place undone,
		# every cent back; that undo undone, the gate's price once more.
		var moved: CommandResult = p.execute(RideArea.ride_gate(r.id, "entrance", GATE.x + 1, GATE.y, 2))
		assert_true(moved.ok, "moved: %s" % moved.error)
		assert_eq(cash - p.finance.cash, check.cost, "a move is free")
		assert_true(p.execute(moved.inverse[0]).ok, "move undone")
		assert_eq(cash - p.finance.cash, check.cost, "and its undo too")
		var back: CommandResult = p.execute(placed.inverse[0])
		assert_true(back.ok, "undo: %s" % back.error)
		assert_eq(p.finance.cash, cash, "every cent back")
		assert_true(p.execute(back.inverse[0]).ok, "the undo undone")
		assert_eq(cash - p.finance.cash, check.cost, "the gate's price once, no more")


func test_ground_higher_or_more_than_2_m_lower_refuses() -> void:
	var low: Park = _park(-3)
	var r: Ride = _station(low)
	if r == null:
		fail("setup: no station")
		return
	var c: CommandResult = low.check(_gate_cmd(r))
	assert_eq(c.error, "not_level", "3 m below")
	assert_eq(int(c.data.get("most", 0)), RideArea.PLINTH_MAX)
	assert_eq(ToolText.reason(low, c), "The ground there is too far below the station. An entrance or exit can stand at most 2 m above the ground.")
	var high: Park = _park(1)
	var h: Ride = _station(high)
	if h == null:
		fail("setup: no station")
		return
	var c2: CommandResult = high.check(_gate_cmd(h))
	assert_eq(c2.error, "not_level", "ground above the station")
	assert_eq(ToolText.reason(high, c2), "The ground there is higher than the station.")


## Land raised, lowered or levelled there, or next to it where a corner is
## shared, and a path below the gate: all refused while the gate stands.
func test_nothing_is_built_or_dug_under_a_plinth() -> void:
	var p: Park = _park(-2)
	var r: Ride = _station(p)
	if r == null:
		fail("setup: no station")
		return
	assert_true(p.execute(_gate_cmd(r)).ok, "the gate on its plinth")
	var under: Rect2i = Rect2i(GATE, Vector2i.ONE)
	var beside: Rect2i = Rect2i(GATE + Vector2i(0, 1), Vector2i.ONE)
	for cmd: Dictionary in [LandArea.raise(under, 1), LandArea.raise(under, -1), LandArea.level(under, Z - 2), LandArea.raise(beside, -1), LandArea.raise(beside, 1)]:
		var res: CommandResult = p.check(cmd)
		assert_false(res.ok, "%s refused" % str(cmd))
		assert_eq(res.error, "ground", "%s: the gate stands on that ground" % str(cmd))
	for slope: int in [-1, 0, 2]:
		var path: CommandResult = p.check(WorldArea.path_place([[GATE.x, GATE.y, Z - 2, slope]], PathNode.KIND_PATH, "paved"))
		assert_false(path.ok, "a path under the plinth, slope %d" % slope)
	assert_eq(p.world.tile_low(GATE), Z - 2, "the ground under it is as it was")


## A ready made coaster on ground that falls away beside its station places
## its gates on plinths, for what it costs on flat ground.
func test_a_ready_made_coaster_puts_its_gates_on_plinths() -> void:
	var d: TrackDesign = _defs().designs[HOPPER]
	var probe: Park = _park(0)
	var cmd: Dictionary = DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 0)
	var flat: CommandResult = probe.execute(cmd)
	assert_true(flat.ok, "placed on flat ground: %s" % flat.error)
	if not flat.ok:
		fail("setup: the design does not fit")
		return
	var r0: Ride = probe.rides.ride(int(flat.data["id"]))
	var station: Dictionary = {}
	for s: Vector2i in r0.track.station_tiles(0):
		for c: Vector2i in [s, s + Vector2i(1, 0), s + Vector2i(0, 1), s + Vector2i(1, 1)]:
			station[c] = true
	var p: Park = _park(0)
	var lowered: Array[Vector2i] = []
	for g: Vector2i in [r0.entrance, r0.exit]:
		for c: Vector2i in [g, g + Vector2i(1, 0), g + Vector2i(0, 1), g + Vector2i(1, 1)]:
			if not station.has(c) and not lowered.has(c):
				lowered.append(c)
				p.world.set_corner(c.x, c.y, Z - 2)
	var check: CommandResult = p.check(cmd)
	assert_true(check.ok, "the check: %s" % check.error)
	assert_eq((check.data["skipped"] as Array).size(), 0, "no gate skipped")
	var placed: CommandResult = p.execute(cmd)
	assert_true(placed.ok, "placed: %s" % placed.error)
	if not placed.ok:
		return
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	assert_eq(r.entrance, r0.entrance, "the entrance where the design has it")
	assert_eq(r.exit, r0.exit, "the exit too")
	assert_true(p.world.tile_low(r.entrance) < Z and p.world.tile_low(r.exit) < Z, "both on plinths")
	assert_eq(placed.cost, flat.cost, "the price of flat ground")
	assert_eq(check.cost, placed.cost, "the check's price is what is paid")


## Parks saved before the rule: every gate's box starts where it always did,
## so placing elements again changes nothing, and a save and a load give the
## same park.
func test_old_parks_with_gates_load_the_same() -> void:
	var gates: int = 0
	for file_name: String in FIXTURES:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/save/fixtures/" + file_name))
		if not (data is Dictionary):
			fail("setup: %s does not read" % file_name)
			continue
		var format: int = int((data as Dictionary)["format"])
		var current: Dictionary = data if format == SaveStore.FORMAT else SaveStore.migrate(data, format)
		var p: Park = SaveStore.park_from_dict(current, _defs())
		if p == null:
			fail("setup: %s does not load: %s" % [file_name, SaveStore.last_error])
			continue
		for id: int in p.rides.ids:
			var r: Ride = p.rides.ride(id)
			for s: int in p.rides.station_count(r):
				for which: String in ["entrance", "exit"]:
					var tile: Vector2i = RideArea._gate(r, which, s)
					if tile.x < 0:
						continue
					gates += 1
					var level: int = r.base_z if s == 0 else r.track.station_ground(s)
					assert_eq(RideArea.gate_from(p, tile, level), level, "%s ride %d %s: the box starts at its level" % [file_name, id, which])
					for e: Dictionary in p.world.elements_at(tile):
						if int(e["kind"]) == World.EL_RIDE and int(e["id"]) == id:
							assert_eq(int(e["from"]), level, "%s ride %d %s: as saved" % [file_name, id, which])
		var again: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))) as Dictionary, _defs())
		assert_not_null(again, "%s saves and loads" % file_name)
		if again != null:
			assert_eq(SaveStore.state_hash(again), SaveStore.state_hash(p), "%s: the same park" % file_name)
	assert_true(gates > 0, "the fixtures have gates")


## In an underground park a tunnel may lie under any ground. Under a plinth
## on a sloped tile, a dug box that ends above the tile's lowest corner would
## stand in the open space under the gate: refused. One wholly below that
## corner is allowed, as under any gate.
func test_a_tunnel_may_not_reach_into_the_space_under_a_plinth() -> void:
	var p: Park = _park(-2)
	p.world.underground = true
	var r: Ride = _station(p)
	if r == null:
		fail("setup: no station")
		return
	assert_true(p.execute(_gate_cmd(r)).ok, "the gate on its plinth")
	var low: int = p.world.tile_low(GATE)
	# A tunnel's box is its deck and the path clearance above it.
	var reaching: int = low - PathNode.CLEARANCE + 1
	var twin: Vector2i = GATE + Vector2i(2, 0)
	var free: CommandResult = p.check(WorldArea.path_place([[twin.x, twin.y, reaching, -1]], PathNode.KIND_PATH, "paved"))
	var under: CommandResult = p.check(WorldArea.path_place([[GATE.x, GATE.y, reaching, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(free.ok, "the same tunnel on the sloped tile beside it, with no gate: %s %s" % [free.error, free.data])
	assert_false(under.ok, "reaching above the low corner under the plinth: refused")
	var deep: CommandResult = p.check(WorldArea.path_place([[GATE.x, GATE.y, low - PathNode.CLEARANCE - 1, -1]], PathNode.KIND_PATH, "paved"))
	assert_true(deep.ok, "wholly below it: allowed: %s %s" % [deep.error, deep.data])
