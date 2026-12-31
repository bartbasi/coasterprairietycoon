# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The tools for building below the ground (DESIGN 5.9, UX 3.3, 4.8, 4.9 and
## 5.2): tunnels and ramps with the path tool, track that dives with the same
## buttons, the Underground view by itself and by the U key, taps that find
## what is below only through the view, and a dug in station connected for
## the player. Real park, fake view and touches.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const TopCamera: GDScript = preload("res://tests/tools/fakes/top_camera.gd")

## Flat ground at 4 m with a block of hill 8 m higher on x 10 to 15 and y 4
## to 13: its corners are all at 12 m, so its sides are steep.
const GROUND: int = 4
const HILL: Rect2i = Rect2i(10, 4, 6, 10)
const HILL_TOP: int = 12
const ROW: int = 8

static var _lib: DefLibrary

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	park = _hill_park(true)
	_rig_for(park)


func after_each() -> void:
	if rig != null:
		rig.free_all()


func _hill_park(on: bool) -> Park:
	var p: Park = Park.new(DefLibrary.new(), 3)
	p.world.setup(32, 32, GROUND)
	p.world.set_owned_rect(Rect2i(0, 0, 32, 32), true)
	p.finance.cash = 50_000_000
	for y: int in range(HILL.position.y, HILL.end.y + 1):
		for x: int in range(HILL.position.x, HILL.end.x + 1):
			p.world.set_corner(x, y, HILL_TOP)
	p.world.underground = on
	return p


func _rig_for(p: Park) -> void:
	if rig != null:
		rig.free_all()
	rig = Rig.new(p)
	host = rig.host
	# Straight down, so a ray finds what is below the screen point.
	rig.view.cam.free()
	rig.view.cam = TopCamera.new()
	rig.cam = rig.view.cam


func _row(y: int, from: int, to: int) -> Array:
	var out: Array = []
	var step: int = 1 if to >= from else -1
	for x: int in range(from, to + step, step):
		out.append(Vector2i(x, y))
	return out


func _column(x: int, from: int, to: int) -> Array:
	var out: Array = []
	var step: int = 1 if to >= from else -1
	for y: int in range(from, to + step, step):
		out.append(Vector2i(x, y))
	return out


func _node(t: Vector2i) -> PathNode:
	var nodes: Array[PathNode] = park.world.paths.nodes_at(t)
	return nodes[0] if not nodes.is_empty() else null


# Paths ------------------------------------------------------------------------

func test_keep_level_through_the_hill_says_depth_and_price_then_digs() -> void:
	host.start_path(false, "paved")
	host.path.set_height_mode(PathTool.Height.KEEP_LEVEL)
	var cash: int = park.finance.cash
	rig.drag(_row(ROW, 6, 19), false)
	var text: String = str(host.info()["text"])
	assert_true(text.contains("Tunnel, "), text)
	assert_true(text.contains("8 m below ground"), text)
	assert_true(text.contains("more."), "the extra price: " + text)
	assert_false(host.underground_on(), "the stroke ends on the surface")
	rig.host.handle_input(preload("res://tests/tools/fakes/events.gd").touch(0, rig.at(Vector2i(19, ROW)), false))
	var w: World = park.world
	assert_eq(Underground.path_state(w, _node(Vector2i(6, ROW))), Underground.SURFACE)
	assert_eq(Underground.path_state(w, _node(Vector2i(12, ROW))), Underground.BELOW, "inside the hill")
	assert_eq(Underground.path_state(w, _node(Vector2i(19, ROW))), Underground.SURFACE)
	assert_true(park.finance.cash < cash, "paid")


func test_the_view_goes_below_while_the_stroke_ends_inside_the_hill() -> void:
	host.start_path(false, "paved")
	host.path.set_height_mode(PathTool.Height.KEEP_LEVEL)
	rig.drag(_row(ROW, 6, 13), false)
	assert_true(host.underground_on(), "the end is inside the hill")
	assert_true(rig.view.below_on, "the view was told")
	assert_true(rig.view.below_center.is_finite(), "it cuts round the stroke's end")
	rig.drag(_row(ROW, 13, 13))
	host.close_tool()
	assert_false(host.underground_on(), "closing the tool hands the view back")
	assert_false(rig.view.below_on)


func test_without_the_switch_the_hill_is_refused_with_the_sentence() -> void:
	park = _hill_park(false)
	_rig_for(park)
	host.start_path(false, "paved")
	host.path.set_height_mode(PathTool.Height.KEEP_LEVEL)
	rig.drag(_row(ROW, 6, 12), false)
	assert_eq(str(host.info()["text"]), "The ground is in the way here. Go a little higher.")
	assert_false(host.underground_on())
	assert_eq(rig.view.below_calls, 0, "the view is never asked")


func test_ramp_down_from_the_hilltop_leads_below() -> void:
	host.start_path(false, "paved")
	host.path.set_height_mode(PathTool.Height.RAMP_DOWN)
	rig.drag(_column(12, 5, 8), false)
	var pieces: Array = host.path.pieces()
	assert_eq(pieces.size(), 4)
	assert_eq(int(pieces[3][2]), HILL_TOP - 8, "2 m a tile")
	var text: String = str(host.info()["text"])
	assert_true(text.contains("below ground"), text)
	assert_true(host.underground_on(), "the ramp ends below the ground")
	host.handle_input(preload("res://tests/tools/fakes/events.gd").touch(0, rig.at(Vector2i(12, 8)), false))
	assert_eq(Underground.path_state(park.world, _node(Vector2i(12, 8))), Underground.BELOW)
	# Down in the tunnel the path goes on, level, from its end.
	host.path.set_height_mode(PathTool.Height.KEEP_LEVEL)
	rig.drag(_column(12, 8, 11))
	var end: PathNode = _node(Vector2i(12, 11))
	assert_not_null(end, str(rig.notices))
	assert_eq(end.z, HILL_TOP - 8, "level with the ramp's foot")
	assert_eq(Underground.path_state(park.world, end), Underground.BELOW)
	assert_eq(end.links[World.DIRS.find(Vector2i(0, -1))], _node(Vector2i(12, 10)).id, "joined")
	var foot: PathNode = _node(Vector2i(12, 8))
	assert_eq(foot.links[World.DIRS.find(Vector2i(0, 1))], _node(Vector2i(12, 9)).id, "the tunnel joins the ramp's foot")
	# And back up: Ramp up from the tunnel's end climbs 2 m a tile.
	host.path.set_height_mode(PathTool.Height.RAMP_UP)
	rig.drag(_column(12, 11, 13), false)
	var up: Array = host.path.pieces()
	assert_eq(up.size(), 2, "the tunnel's end is left as it is: %s" % str(up))
	assert_eq(int(up[0][2]), HILL_TOP - 8)
	assert_eq(int(up[1][2]), HILL_TOP - 6)


func test_a_ramp_stays_straight_under_a_wobbly_finger() -> void:
	host.start_path(false, "paved")
	host.path.set_height_mode(PathTool.Height.RAMP_DOWN)
	rig.drag([Vector2i(12, 5), Vector2i(13, 6), Vector2i(12, 6), Vector2i(13, 7), Vector2i(12, 8)], false)
	var pieces: Array = host.path.pieces()
	assert_eq(pieces.size(), 4, str(pieces))
	for piece: Array in pieces:
		assert_eq(int(piece[0]), 12, "on the line of the first step: %s" % str(pieces))


func test_follow_ground_stays_on_the_surface_in_a_park_that_digs() -> void:
	host.start_path(false, "paved")
	rig.drag(_row(ROW, 6, 19), false)
	var text: String = str(host.info()["text"])
	assert_false(text.contains("Tunnel"), text)
	assert_false(host.underground_on())


func test_a_queue_still_connects_the_simple_way_in_a_park_that_digs() -> void:
	var def: RideDef = RideDef.new()
	def.id = "spinner"
	def.name = "Spinner"
	def.kind = "flat"
	def.footprint = Vector2i(3, 3)
	def.clearance = 8
	def.build_cost = 300_000
	park.defs.rides["spinner"] = def
	var line: Array = []
	for x: int in range(2, 9):
		line.append([x, 24, GROUND, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok, "path")
	assert_true(park.execute(RideArea.ride_place("spinner", 4, 18, 0)).ok, "ride")
	var ride: Ride = park.rides.ride(park.rides.ids[0])
	assert_true(park.execute(RideArea.ride_gate(ride.id, "entrance", 4, 21, 2)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(ride.id, "exit", 6, 21, 2)).ok, "exit")
	host.start_queue(ride.id)
	rig.drag(_column(4, 22, 24))
	assert_ne(int(park.rides.find_links(park, ride)["join"]), 0, str(rig.notices))
	assert_false(host.underground_on())


# The view ---------------------------------------------------------------------

func test_the_u_key_turns_the_view_on_and_off() -> void:
	rig.key(KEY_U)
	rig.key(KEY_U, false)
	assert_true(host.underground_on())
	assert_true(rig.view.below_on)
	assert_false(rig.view.below_center.is_finite(), "it cuts round the middle of the screen")
	rig.key(KEY_U)
	rig.key(KEY_U, false)
	assert_false(host.underground_on())
	assert_false(rig.view.below_on)


func test_the_u_key_in_a_park_without_digging_says_so() -> void:
	park = _hill_park(false)
	_rig_for(park)
	rig.key(KEY_U)
	assert_false(host.underground_on())
	assert_eq(rig.view.below_calls, 0)
	assert_eq(Array(rig.notices), [ToolHost.NO_UNDERGROUND])


func test_the_players_switch_outlasts_a_build_point_coming_up() -> void:
	host.set_underground(true)
	host.show_below(true, Vector3(48, 2, 32))
	host.show_below(false)
	assert_true(host.underground_on(), "still on: the player turned it on")
	host.set_underground(false)
	assert_false(host.underground_on())


# Taps -------------------------------------------------------------------------

## A walking guest standing at a point.
func _guest_at(id: int, p: Vector3) -> Guest:
	var g: Guest = Guest.new()
	g.id = id
	g.state = Guest.State.WALKING
	g.seg_a = p
	g.seg_b = p
	park.guests.by_id[id] = g
	park.guests.ids.append(id)
	return g


func test_a_guest_in_a_tunnel_is_found_only_through_the_view() -> void:
	var tile: Vector2i = Vector2i(12, ROW)
	var p: Vector3 = Vector3((tile.x + 0.5) * World.TILE, GROUND, (tile.y + 0.5) * World.TILE)
	_guest_at(41, p)
	# The fake view's pick reports the guest as a plain pick would.
	rig.view.things[tile] = {"kind": "guest", "id": 41}
	rig.tap(tile)
	assert_eq(rig.picks[rig.picks.size() - 1], ["", 0], "hidden under the hill")
	host.set_underground(true)
	rig.cam.focus = Vector3(12 * World.TILE, HILL_TOP, ROW * World.TILE)
	rig.tap(tile)
	assert_eq(rig.picks[rig.picks.size() - 1], ["guest", 41], "seen through the cut")


func test_with_the_view_on_a_tap_finds_the_guest_below_before_the_hill() -> void:
	var tile: Vector2i = Vector2i(13, ROW)
	_guest_at(42, Vector3((tile.x + 0.5) * World.TILE, GROUND, (tile.y + 0.5) * World.TILE))
	host.set_underground(true)
	# Center the cut on the hill.
	rig.cam.focus = Vector3(12 * World.TILE, HILL_TOP, ROW * World.TILE)
	rig.tap(tile)
	assert_eq(rig.picks[rig.picks.size() - 1], ["guest", 42])


func test_a_guest_below_outside_the_cut_is_not_found() -> void:
	var tile: Vector2i = Vector2i(12, ROW)
	_guest_at(43, Vector3((tile.x + 0.5) * World.TILE, GROUND, (tile.y + 0.5) * World.TILE))
	rig.view.things[tile] = {"kind": "guest", "id": 43}
	host.set_underground(true)
	rig.cam.focus = Vector3(30 * World.TILE, GROUND, 30 * World.TILE)
	rig.tap(tile)
	assert_eq(rig.picks[rig.picks.size() - 1], ["", 0])


func test_a_guest_on_the_surface_is_found_with_the_view_off() -> void:
	var tile: Vector2i = Vector2i(4, ROW)
	_guest_at(44, Vector3((tile.x + 0.5) * World.TILE, GROUND, (tile.y + 0.5) * World.TILE))
	rig.view.things[tile] = {"kind": "guest", "id": 44}
	rig.tap(tile)
	assert_eq(rig.picks[rig.picks.size() - 1], ["guest", 44])


func test_with_the_view_on_a_tap_finds_a_tunnel_path_below() -> void:
	var line: Array = []
	for x: int in range(6, 20):
		line.append([x, ROW, GROUND, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok)
	host.set_underground(true)
	rig.cam.focus = Vector3(12 * World.TILE, HILL_TOP, ROW * World.TILE)
	var hit: Dictionary = host.pick_at(rig.at(Vector2i(12, ROW)))
	assert_eq(str(hit["kind"]), "path")
	assert_eq(int(hit["id"]), _node(Vector2i(12, ROW)).id)
	assert_eq(hit["tile"], Vector2i(12, ROW))


# Stalls -----------------------------------------------------------------------

func _restroom() -> void:
	var def: StallDef = StallDef.new()
	def.id = "restroom"
	def.name = "Restroom"
	def.build_cost = 80_000
	def.clearance = 3
	park.defs.stalls["restroom"] = def
	var line: Array = []
	for x: int in range(6, 20):
		line.append([x, ROW, GROUND, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok, "the tunnel")


func test_through_the_view_a_restroom_digs_in_beside_the_tunnel() -> void:
	_restroom()
	host.set_underground(true)
	rig.cam.focus = Vector3(12 * World.TILE, HILL_TOP, ROW * World.TILE)
	host.start_place("stall", "restroom")
	var beside: Vector2i = Vector2i(12, ROW + 1)
	rig.tap(beside)
	var info: Dictionary = host.info()
	assert_true(info["can_confirm"], str(info["text"]))
	assert_eq(str(info["label"]), "Dig in, $1,100", "the full price on the button")
	assert_true(str(info["text"]).contains("Dug in beside the tunnel, 8 m below ground, $300 more."), str(info["text"]))
	host.confirm()
	var st: Stall = park.stalls.stall(park.stalls.ids[0]) if not park.stalls.ids.is_empty() else null
	assert_not_null(st, str(rig.notices))
	if st == null:
		return
	assert_eq(st.tile, beside)
	assert_eq(st.base_z, GROUND, "at the tunnel's height")
	assert_eq(st.rot, World.DIRS.find(Vector2i(0, -1)), "facing the tunnel")
	assert_true(Underground.stall_below(park.world, st))


func test_without_the_view_a_stall_goes_on_the_ground() -> void:
	_restroom()
	host.start_place("stall", "restroom")
	rig.tap(Vector2i(4, ROW + 1))
	var info: Dictionary = host.info()
	assert_eq(str(info["label"]).begins_with("Place"), true, str(info))
	assert_false(str(info["text"]).contains("Dug in"), str(info["text"]))


# Track ------------------------------------------------------------------------

func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## A flat owned park at 12 m with the real coasters, underground on or off.
func _track_park(on: bool) -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, 12)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	p.world.underground = on
	return p


func _start_coaster(on: bool) -> TrackTool:
	park = _track_park(on)
	_rig_for(park)
	host.start_track("junior_coaster")
	var track: TrackTool = host.track
	track._station_center = Vector2i(12, 30)
	track._station_dir = 1
	track.refresh()
	track.build()
	assert_false(track.placing_station, "station built: %s" % str(track.info()))
	return track


func test_a_coaster_dives_below_and_comes_back_with_the_same_buttons() -> void:
	var track: TrackTool = _start_coaster(true)
	var ride: Ride = park.rides.ride(track.ride_id)
	track.select("slope", -1)
	var tries: int = 0
	while track.below_m() < 6 and tries < 12:
		assert_true(track.info()["ok"], "down %d: %s" % [tries, str(track.info())])
		track.build()
		tries += 1
	assert_true(track.below_m() >= 6, "went down: %s" % str(track.info()))
	assert_true(host.underground_on(), "the view turned on by itself")
	assert_true(str(track.readout()["line1"]).contains("m below ground"), str(track.readout()))
	track.select("slope", 0)
	tries = 0
	while not track.digs() and tries < 4:
		track.build()
		tries += 1
	assert_true(track.digs(), "a level piece wholly below: %s" % str(track.readout()))
	assert_eq(str(track.readout()["warning"]), TrackTool.TUNNEL_WARNING)
	var cash: int = park.finance.cash
	track.build()
	assert_true(park.finance.cash < cash, "paid for the tunnel")
	track.select("slope", 1)
	tries = 0
	while track.below_m() > 0 and tries < 12:
		track.build()
		tries += 1
	assert_eq(track.below_m(), 0, "came up: %s" % str(track.readout()))
	assert_false(host.underground_on(), "the view turned off by itself")
	assert_true(Underground.track_tiles(park, ride).size() > 0, "the ride has tiles in the ground")


func test_without_the_switch_the_dive_is_refused_with_the_sentence() -> void:
	var track: TrackTool = _start_coaster(false)
	track.select("slope", -1)
	var tries: int = 0
	while track.info()["ok"] and tries < 12:
		track.build()
		tries += 1
	# Going down, "higher" can't help: the words say to level out sooner (UX 4.8).
	assert_true(str(track.info()["text"]).contains("The ground is in the way. Undo the last piece, then pick Flat one piece sooner."), str(track.info()))
	assert_false(host.underground_on())


func test_a_station_lowered_into_the_ground_says_how_deep() -> void:
	park = _track_park(true)
	_rig_for(park)
	host.start_track("junior_coaster")
	var track: TrackTool = host.track
	track._station_center = Vector2i(12, 30)
	track._station_dir = 1
	for i: int in 8:
		track.select("slope", -1)
	assert_true(track.below_m() > 0, str(track.readout()))
	assert_true(str(track.readout()["line1"]).contains("m below ground"), str(track.readout()))
	assert_true(host.underground_on(), "the view went below with the station")
	track.build()
	assert_false(track.placing_station, "built in the ground: %s" % str(track.info()))


func test_a_dug_in_station_gets_gates_and_is_connected_for_the_player() -> void:
	park = _track_park(true)
	_rig_for(park)
	# A path on the surface to the south, the way home.
	var line: Array = []
	for x: int in range(4, 30):
		line.append([x, 40, 12, -1])
	assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok)
	var start: CommandResult = park.execute(TrackArea.track_start("junior_coaster", 10, 30, 4, 1, 4))
	assert_true(start.ok, start.error)
	var ride: Ride = park.rides.ride(int(start.data["id"]))
	var spots: Array = GateTool.candidates(park, ride)
	var placed: int = 0
	for which: String in ["entrance", "exit"]:
		for spot: Array in spots:
			var t: Vector2i = spot[0]
			if t == ride.entrance:
				continue
			if park.execute(RideArea.ride_gate(ride.id, which, t.x, t.y, int(spot[1]))).ok:
				placed += 1
				break
	assert_eq(placed, 2, "both gates dug in")
	assert_eq(Underground.gate_tiles_below(park, ride).size(), 2)
	var plan: Dictionary = RideLink.plan(park, ride.id)
	assert_true(plan["ok"], str(plan["text"]))
	assert_eq(host.connect_ride(ride.id), "", str(rig.notices))
	assert_eq(RideLink.problem(park, ride), "", "joined to the path above")
