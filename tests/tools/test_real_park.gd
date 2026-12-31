# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The tools against the real simulation's commands, where those exist.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	park = Park.new(DefLibrary.new(), 3)
	park.world.setup(32, 32, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 20, 32), true)
	park.finance.cash = 5_000_000
	var def: RideDef = RideDef.new()
	def.id = "spinner"
	def.name = "Spinner"
	def.kind = "flat"
	def.footprint = Vector2i(3, 3)
	def.clearance = 8
	def.build_cost = 300_000
	park.defs.rides["spinner"] = def
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


func test_a_path_stroke_builds_real_nodes_and_undo_takes_them_away() -> void:
	host.start_path(false, "paved")
	var cash: int = park.finance.cash
	rig.drag([Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)])
	assert_eq(park.world.paths.nodes_at(Vector2i(3, 2)).size(), 1)
	assert_eq(park.world.paths.nodes_at(Vector2i(5, 2)).size(), 1)
	assert_true(park.finance.cash < cash, "paid for it")
	host.undo()
	assert_eq(park.world.paths.nodes_at(Vector2i(3, 2)).size(), 0)
	assert_eq(park.finance.cash, cash, "undo refunds all of it")


func test_land_not_owned_gives_the_real_reason_and_builds_the_rest() -> void:
	host.start_path(false, "paved")
	rig.drag([Vector2i(18, 4), Vector2i(19, 4), Vector2i(20, 4), Vector2i(21, 4)])
	var info: Dictionary = host.info()
	assert_eq(info["text"], "Not your land. Buy it with the Land tool.")
	assert_eq(info["label"], "Build 2 of 4 tiles")
	host.confirm()
	assert_eq(park.world.paths.nodes_at(Vector2i(19, 4)).size(), 1)
	assert_eq(park.world.paths.nodes_at(Vector2i(20, 4)).size(), 0)


func test_follow_ground_climbs_a_real_slope() -> void:
	var w: World = park.world
	for y: int in w.height + 1:
		for x: int in range(4, w.width + 1):
			w.set_corner(x, y, 6)
	host.start_path(false, "paved")
	rig.drag([Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6)])
	var slope: Array[PathNode] = w.paths.nodes_at(Vector2i(3, 6))
	assert_eq(slope.size(), 1)
	assert_eq(slope[0].slope, 1, "rises to the east")
	assert_eq(w.paths.nodes_at(Vector2i(4, 6))[0].z, 6)
	assert_eq(w.paths.node(w.paths.nodes_at(Vector2i(2, 6))[0].id).links[1], slope[0].id, "the pieces connect")


func test_a_flat_ride_gets_real_gates_facing_the_path() -> void:
	for x: int in range(4, 13):
		park.world.add_path(Vector2i(x, 5), 4, -1, PathNode.KIND_PATH, "paved")
	host.start_place("ride", "spinner")
	assert_true(host.info()["can_confirm"], str(host.info()["text"]))
	park.world.gate_node = park.world.paths.nodes_at(Vector2i(4, 5))[0].id
	var offered: Array[int] = []
	host.queue_offered.connect(func(id: int) -> void: offered.append(id))
	host.confirm()
	assert_eq(park.rides.ids.size(), 1)
	# Its plan may look a few frames first (ToolHost.plan_connect): nothing opens
	# until it has a price.
	var frames: int = 0
	while offered.is_empty() and host.tool_name() == "" and frames < 200:
		rig.advance(1)
		frames += 1
	# The one tap is offered once the plan has its price; "Place them myself" opens the gates.
	assert_eq(offered, [park.rides.ids[0]], "Connect for me is offered right after placing")
	assert_eq(host.tool_name(), "")
	host.start_queue(park.rides.ids[0])
	assert_eq(host.tool_name(), "gates")
	host.confirm()
	var ride: Ride = park.rides.ride(park.rides.ids[0])
	assert_eq(ride.entrance.y, 6, "the entrance sits between the ride and the path")
	assert_eq(ride.entrance_dir, 0)
	host.confirm()
	assert_true(ride.exit.x >= 0, "exit placed")
	assert_eq(host.tool_name(), "")


func test_connect_for_me_right_after_placing_joins_a_ride_with_no_gates() -> void:
	for x: int in range(4, 13):
		park.world.add_path(Vector2i(x, 5), 4, -1, PathNode.KIND_PATH, "paved")
	park.world.gate_node = park.world.paths.nodes_at(Vector2i(4, 5))[0].id
	host.start_place("ride", "spinner")
	host.confirm()
	var ride: Ride = park.rides.ride(park.rides.ids[0])
	assert_true(ride.entrance.x < 0, "no gates yet")
	var why: String = host.connect_ride(ride.id)
	assert_true(ride.entrance.x >= 0 and ride.exit.x >= 0, "the one tap placed the gates: %s" % why)
	var said: Array[String] = []
	host.notice.connect(func(t: String, _good: bool) -> void: said.append(t))
	host.undo()
	assert_true(ride.entrance.x < 0, "and one undo takes it all back: %s" % str(said))


func _track_start() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park.defs.rides["looping_coaster"] = lib.ride("looping_coaster")
	host.start_track("looping_coaster")
	host.track.search_at_once = true


func _station_spot_is_good() -> void:
	var tiles: Array[Vector2i] = host.track.station_tiles()
	var w: World = park.world
	for t: Vector2i in tiles:
		assert_true(w.is_owned(t), "owned %s" % t)
		assert_eq(w.tile_low(t), w.tile_top(t), "level %s" % t)
		assert_true(w.blocker(t, w.tile_top(t), w.tile_top(t) + 4).is_empty(), "clear %s" % t)


func test_the_station_starts_on_free_land_not_on_the_gate_path() -> void:
	# A path runs right through the middle of the view, tile (8, 8).
	for x: int in range(0, 20):
		park.world.add_path(Vector2i(x, 8), 4, -1, PathNode.KIND_PATH, "paved")
	_track_start()
	_station_spot_is_good()
	var tiles: Array[Vector2i] = host.track.station_tiles()
	assert_true(tiles[0].distance_to(Vector2i(8, 8)) <= 6.0, "still near the middle")


func test_the_station_turns_to_fit_a_narrow_strip() -> void:
	# Only a strip 2 tiles wide and running north to south is owned.
	park.world.set_owned_rect(Rect2i(0, 0, 32, 32), false)
	park.world.set_owned_rect(Rect2i(7, 0, 2, 32), true)
	_track_start()
	_station_spot_is_good()
	var tiles: Array[Vector2i] = host.track.station_tiles()
	assert_eq(tiles[1].x - tiles[0].x, 0, "runs north to south")


func test_a_long_ride_starts_turned_on_free_level_land() -> void:
	var long_def: RideDef = park.defs.ride("spinner")
	long_def.footprint = Vector2i(5, 2)
	# Unowned in the middle, owned in a strip 3 wide to the east.
	park.world.set_owned_rect(Rect2i(0, 0, 32, 32), false)
	park.world.set_owned_rect(Rect2i(14, 0, 3, 32), true)
	host.start_place("ride", "spinner")
	assert_true(host.info()["can_confirm"], str(host.info()["text"]))
	host.confirm()
	assert_eq(park.rides.ids.size(), 1)
	var ride: Ride = park.rides.ride(park.rides.ids[0])
	assert_eq(ride.rot % 2, 1, "turned a quarter to fit")
	for t: Vector2i in ride.body_tiles():
		assert_true(park.world.is_owned(t))


## Builds n pieces through the track tool, failing with the strip's words.
func _build(n: int, what: String) -> void:
	for i: int in n:
		if not host.track.build():
			fail("%s, piece %d: %s" % [what, i + 1, host.track.readout()["line1"]])
			return


func test_a_whole_coaster_through_the_track_tool_and_undo_back_to_the_same_cash() -> void:
	park.world.setup(64, 64, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	var cash: int = park.finance.cash
	_track_start()
	var track: TrackTool = host.track
	assert_true(track.build(), "station: %s" % track.readout()["line1"])
	var id: int = track.ride_id
	assert_ne(id, 0)
	var ride: Ride = park.rides.ride(id)
	var after_station: int = ride.track.segments.size()
	# A lift hill.
	track.select("slope", 1)
	# Up turns the chain on by itself on a first climb (UX 4.15).
	if str(track.selection["modifier"]) != "lift":
		track.select("modifier", "lift")
	_build(4, "lift")
	var top: float = track.readout()["height"]
	assert_true(top > 4.0, "the hill climbs, now %s" % top)
	# The drop: the lift turns itself off.
	track.select("slope", -1)
	_build(5, "drop")
	assert_eq(track.selection["modifier"], "", "the lift turned itself off on the way down")
	track.select("slope", 0)
	_build(1, "level out")
	# Two right turns bring it back toward the station.
	track.select("turn", 1)
	_build(2, "turn")
	track.select("turn", 0)
	_build(1, "straight")
	assert_true(ride.track.segments.size() > after_station + 10, "pieces built")
	# Close the circuit with the route the builder finds.
	var closed: bool = false
	for i: int in 12:
		if track.can_close():
			track.close_circuit()
		if track.context_action() == "cancel_route":
			assert_true(track.build_label().begins_with("Build "), track.build_label())
			assert_true(track.build(), "route: %s" % track.readout()["line1"])
			closed = true
			break
		if not track.build():
			break
	assert_true(closed, "a closing route was found: %s" % track.readout()["line1"])
	assert_true(ride.track.is_circuit_complete(), "circuit closed")
	assert_true(park.finance.cash < cash, "it cost money")
	var lifts: int = 0
	for seg: TrackSegment in ride.track.segments:
		if seg.flags & TrackSegment.FLAG_LIFT:
			lifts += 1
	assert_true(lifts >= 3, "the hill has a chain lift, %d pieces" % lifts)
	# Undo everything, one action at a time.
	var undone: int = 0
	while host.can_undo() and undone < 60:
		host.undo()
		undone += 1
	assert_eq(park.finance.cash, cash, "undo gives back every cent")
	assert_null(park.rides.ride(id), "the ride is gone")
	assert_true(track.placing_station, "back to placing a station")


## With the real TrackBuilder.estimate(): after a drop the strip gives a speed,
## and a new curve starts at a size and lean that ride well when one exists.
## Until the coaster-engineer adds estimate(), this says so and checks only
## that the strip stays quiet.
func test_the_real_estimate_after_a_drop() -> void:
	park.world.setup(64, 64, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	_track_start()
	var track: TrackTool = host.track
	assert_true(track.build(), "station")
	track.select("slope", 1)
	# Up turns the chain on by itself on a first climb (UX 4.15).
	if str(track.selection["modifier"]) != "lift":
		track.select("modifier", "lift")
	_build(5, "lift")
	track.select("slope", -1)
	_build(5, "drop")
	track.select("slope", 0)
	_build(1, "level out")
	var r: Dictionary = track.readout()
	if not TrackQueries._has_estimate():
		print("    TrackBuilder.estimate() is not there yet: real estimate test skipped")
		assert_eq(float(r["speed"]), -1.0)
		assert_false(str(r["line2"]).contains("m/s"))
		return
	assert_true(float(r["speed"]) > 3.0, "moving after the drop: %s" % r["line2"])
	assert_true(str(r["line2"]).contains(" m/s here."), str(r["line2"]))
	track.select("turn", 1)
	var w: String = str(track.readout()["warning"])
	assert_false(w.begins_with("Too sharp") and w.contains("larger curve"),
		"a larger curve was available, so it should have been picked: %s %s" % [w, track.selection])


## Review L5: a hill, then a U turn back, ends more than 14 m above the
## station. Close circuit is still offered, and finds the way down.
func test_close_circuit_is_offered_from_high_above_the_station() -> void:
	park.world.setup(64, 64, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	_track_start()
	var track: TrackTool = host.track
	assert_true(track.build(), "station")
	track.select("slope", 1)
	# Up turns the chain on by itself on a first climb (UX 4.15).
	if str(track.selection["modifier"]) != "lift":
		track.select("modifier", "lift")
	_build(6, "lift")
	track.select("slope", 0)
	_build(1, "crest")
	track.select("turn", 1)
	track.select("bank", 0)
	_build(2, "U turn")
	track.select("turn", 0)
	var rise: float = float(TrackBuilder.build_point(park, track.ride_id, true)["pos"].y) - float(TrackBuilder.build_point(park, track.ride_id, false)["pos"].y)
	print("    end %.1f m above the station" % rise)
	assert_true(rise > 14.0, "high enough to have been hidden before: %.1f m" % rise)
	assert_eq(track.context_action(), "close")
	track.run_context()
	assert_true(track.build_label().begins_with("Build "), "a route down: %s / %s" % [track.build_label(), track.readout()["line1"]])


## A station built through the track tool, on a 64 by 64 map. Returns
## [ride id, station tiles, left side dir, right side dir].
func _gate_station() -> Array:
	park.world.setup(64, 64, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	_track_start()
	var track: TrackTool = host.track
	assert_true(track.build(), "station")
	var ride: Ride = park.rides.ride(track.ride_id)
	var dir: int = ride.track.station_dir
	var tiles: Array[Vector2i] = []
	for i: int in ride.track.station_length:
		tiles.append(ride.track.station_tile + World.DIRS[dir] * i)
	return [ride.id, tiles, (dir + 3) % 4, (dir + 1) % 4]


## Every tile on the line that runs beside the station, off tiles away on one side.
func _line(tiles: Array[Vector2i], side: int, off: int) -> Array[Vector2i]:
	var along: Vector2i = tiles[1] - tiles[0]
	var start: Vector2i = tiles[0] + World.DIRS[side] * off
	var out: Array[Vector2i] = []
	for i: int in range(-64, 64):
		var t: Vector2i = start + along * i
		if park.world.in_map(t):
			out.append(t)
	return out


func _path_line(tiles: Array[Vector2i], side: int, off: int) -> void:
	for t: Vector2i in _line(tiles, side, off):
		park.world.add_path(t, 4, -1, PathNode.KIND_PATH, "paved")


## Review follow up: the near path is behind a wall, so the far side wins.
func test_a_station_walled_in_on_one_side_gets_its_gates_on_the_other() -> void:
	var s: Array = _gate_station()
	var id: int = s[0]
	var tiles: Array[Vector2i] = s[1]
	var left: int = s[2]
	var right: int = s[3]
	# A path 3 tiles to the left, cut off by land that isn't the park's.
	_path_line(tiles, left, 3)
	for t: Vector2i in _line(tiles, left, 2):
		park.world.set_owned_rect(Rect2i(t, Vector2i.ONE), false)
	# A path 8 tiles to the right, open.
	_path_line(tiles, right, 8)
	host.start_gates(id)
	assert_false(host.gates.spots.is_empty())
	assert_eq(int(host.gates.spots[0][1]), right, "the entrance faces the side guests can reach")
	host.confirm()
	assert_eq(host.gates.which, "exit")
	assert_eq(int(host.gates.spots[0][1]), right, "the exit too")
	var ride: Ride = park.rides.ride(id)
	assert_ne(host.gates.spots[0][0], ride.entrance)


func test_an_open_station_suggests_the_near_side_for_both_gates() -> void:
	var s: Array = _gate_station()
	var id: int = s[0]
	var tiles: Array[Vector2i] = s[1]
	var left: int = s[2]
	_path_line(tiles, left, 3)
	host.start_gates(id)
	assert_eq(int(host.gates.spots[0][1]), left)
	host.confirm()
	var ride: Ride = park.rides.ride(id)
	assert_eq(ride.entrance_dir, left)
	var exit: Vector2i = host.gates.spots[0][0]
	assert_eq(int(host.gates.spots[0][1]), left, "same side")
	assert_true(absi(exit.x - ride.entrance.x) + absi(exit.y - ride.entrance.y) >= 2, "not right beside the entrance's way")


func test_gates_with_no_paths_at_all_still_get_a_suggestion() -> void:
	var s: Array = _gate_station()
	host.start_gates(s[0])
	assert_false(host.gates.spots.is_empty())
	host.confirm()
	assert_eq(host.gates.which, "exit")
	assert_false(host.gates.spots.is_empty())
