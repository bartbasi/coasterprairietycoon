# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The search for a way from a gate to a path (RideLink._way) can be stepped:
## a search run a little at a time ends with the same way, piece for piece, as
## the whole call, wherever its calls stop, and the ways that are not found
## stay not found.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## The cases: a park and a design; for each, every gate of the design at the
## spot the start search chooses, and at some other spots around it.
const CASES: Array = [
	["s17_halfmoon_lagoon", "Rain Barrel Run"],
	["s08_twin_ponds_estate", "Old Oak Rumbler"],
	["s13_marigold_isles", "Rain Barrel Run"],
	["s14_sunken_garden_works", "Pinwheel Run"],
	["s16_cinderpeak_caldera", "Hang Eight"],
	["s20_starlight_exposition", "Penny Hill"],
	["s10_lantern_bay_boardwalk", "Penny Hill"],
]


func _spot_ways(park_id: String, name: String) -> Dictionary:
	var park: Park = Park.new(_defs(), 1)
	park.scenario.start(park, _defs().scenario(park_id))
	var d: TrackDesign = null
	for row: Dictionary in UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(park, _defs()))):
		if (row["design"] as TrackDesign).name == name:
			d = row["design"]
	assert_not_null(d, "%s in %s" % [name, park_id])
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(d)
	var tool: DesignTool = host.designing
	var home: Dictionary[int, bool] = RideLink.reachable(park)
	var far: PackedInt32Array = RideLink._distances(park, home, null)
	var same: int = 0
	var none: int = 0
	var stepped: int = 0
	var starts: Array[Vector2i] = [tool._tile, tool._tile + Vector2i(3, 0), tool._tile + Vector2i(0, -4), tool._tile + Vector2i(-5, 5)]
	for at: Vector2i in starts:
		tool._tile = at
		var station: Vector2i = tool.station_tile()
		if not park.world.in_map(station):
			continue
		var taken: Dictionary[Vector2i, bool] = {}
		var foot: Rect2i = tool.footprint_rect()
		for y: int in range(foot.position.y, foot.end.y):
			for x: int in range(foot.position.x, foot.end.x):
				taken[Vector2i(x, y)] = true
		for g: Dictionary in d.gates:
			var gate: Vector2i = station + TrackDesign.turn(Vector2i(int(g["x"]), int(g["y"])), tool.rot)
			var dir: int = posmod(int(g["dir"]) + tool.rot, 4)
			var z: int = park.world.tile_low(station)
			var whole: Array = RideLink._way(park, gate, dir, z, null, taken, home, {}, far)
			for budget: int in [0, 300]:
				var s: RideLink.WaySearch = RideLink._way_search(park, gate, dir, z, null, taken, home, {}, far)
				var guard: int = 0
				while not s.run(budget) and guard < 100000:
					guard += 1
				assert_true(s.done)
				assert_eq(s.way(), whole, "%s / %s gate at %s, budget %d" % [park_id, name, str(gate), budget])
				if budget == 0 and s.runs > 1:
					stepped += 1
			if whole.is_empty():
				none += 1
			else:
				same += 1
	rig.free_all()
	return {"found": same, "none": none, "stepped": stepped}


func test_a_stepped_search_gives_the_way_of_the_whole_call_in_several_parks() -> void:
	var found: int = 0
	var none: int = 0
	var stepped: int = 0
	for c: Array in CASES:
		var got: Dictionary = _spot_ways(str(c[0]), str(c[1]))
		found += int(got["found"])
		none += int(got["none"])
		stepped += int(got["stepped"])
	assert_true(found >= 10, "ways were found: %d" % found)
	assert_true(none >= 3, "and some were not found: %d" % none)
	assert_true(stepped >= 10, "and the search really took several calls: %d" % stepped)


## The search from a piece of path carried on (the planner's way, tail given)
## and from several gates at once (_search) end the same stepped as whole.
func test_a_stepped_search_from_a_tail_and_from_several_roots_matches_too() -> void:
	var park: Park = Park.new(_defs(), 1)
	park.scenario.start(park, _defs().scenario("s10_lantern_bay_boardwalk"))
	var home: Dictionary[int, bool] = RideLink.reachable(park)
	var far: PackedInt32Array = RideLink._distances(park, home, null)
	var w: World = park.world
	var roots: Array = []
	var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * 12
	for i: int in 4:
		roots.append([tile + Vector2i(i * 3, i), i % 4])
	var z: int = w.tile_low(tile)
	var whole: Array = RideLink._search(park, roots, z, null, {}, home, {}, far, {}, {}, {})
	var s: RideLink.WaySearch = RideLink.WaySearch.new(park, roots, z, null, {}, home, {}, far, {}, {}, {})
	s.start()
	var guard: int = 0
	while not s.run(0) and guard < 100000:
		guard += 1
	assert_eq(s.result, whole)
	# From the end of a loose piece of path (a tail).
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if n.kind != PathNode.KIND_PATH:
			continue
		var gate: Vector2i = n.tile
		var one: Array = RideLink._way(park, gate, 0, n.z, n, {}, home, {}, PackedInt32Array())
		var st: RideLink.WaySearch = RideLink._way_search(park, gate, 0, n.z, n, {}, home, {}, PackedInt32Array())
		guard = 0
		while not st.run(0) and guard < 100000:
			guard += 1
		assert_eq(st.way(), one, "tail at %s" % str(gate))
		break
