# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Transport rides with more than one station (DESIGN 9.5, 10.8, 10.9).
## Platform pieces in a row make a station. Trains stop at every station in
## turn. Each station has its own gates and line, and a guest rides all the
## way round and gets off where it got on.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")

const SLOT: String = "track_transport_test"
## A railway with a second station: out from the first, a U turn of two
## large curves, five platform pieces on the way back, then Close circuit.
const RAILWAY: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]


## Five platform pieces in a row are one station of five tiles, after the
## first. The railway may have 4 stations (DESIGN 10.8): a fourth platform
## run is refused, while a longer third one is fine.
func test_platform_runs_are_stations_up_to_four() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 20, 40, 0, RAILWAY, true, true, "mini_railway")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	assert_eq(r.track.station_count(), 2, "the first station and the platform run")
	assert_eq(r.track.station_tiles(1).size(), 5, "five tiles")
	assert_eq(r.track.station_ground(1), 0, "on the ground")
	var id: int = Fx.start(p, 10, 80, 0, 1, 6, "mini_railway")
	for piece: String in ["platform", "straight", "platform", "straight", "platform"]:
		assert_true(p.execute(TrackArea.track_build(id, true, piece)).ok, piece)
	var t: TrackRide = p.rides.ride(id).track
	assert_eq(t.station_count(), 4, "three platform runs")
	assert_true(p.execute(TrackArea.track_build(id, true, "platform")).ok, "a longer third run")
	assert_true(p.execute(TrackArea.track_build(id, true, "straight")).ok)
	assert_eq(p.execute(TrackArea.track_build(id, true, "platform")).error, "station_limit", "no fifth station")
	# Coasters have no platform pieces.
	var coaster: int = Fx.start(p, 10, 60, 0, 1, 6, "looping_coaster")
	assert_false(p.execute(TrackArea.track_build(coaster, true, "platform")).ok, "not on a coaster")


## In the test lap a train stops at the platform and goes on with the same
## lap; the lap still ends back at the first station.
func test_trains_stop_at_the_platform_on_their_lap() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 20, 40, 0, RAILWAY, true, true, "mini_railway")
	if r == null:
		fail("built")
		return
	p.rides.start_test(p, r, false)
	var stopped: bool = false
	var n: int = 0
	while n < 20 * 900 and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
		stopped = stopped or r.track.train_station(0) == 1
	assert_true(stopped, "stood at the platform")
	assert_eq(r.test_fail, "", "the test passes")
	assert_true(r.excitement >= 0, "rated")


## A station's gates go beside its own platform, at its height, and their
## undo names the station. A station the ride does not have is refused.
func test_each_station_has_its_own_gates() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 20, 40, 0, RAILWAY, true, true, "mini_railway")
	if r == null:
		fail("built")
		return
	var tiles: Array[Vector2i] = r.track.station_tiles(1)
	var side: Vector2i = _outside(r, tiles)
	var dir: int = World.DIRS.find(side)
	var at: Vector2i = tiles[0] + side
	assert_eq(p.execute(RideArea.ride_gate(r.id, "entrance", at.x, at.y, dir, 2)).error, "bad_value", "no third station")
	var beside_first: Vector2i = r.track.station_tiles(0)[0] + Vector2i(0, -1)
	assert_eq(p.execute(RideArea.ride_gate(r.id, "entrance", beside_first.x, beside_first.y, 0, 1)).error, "not_beside", "station 1's gate by station 0")
	var placed: CommandResult = p.execute(RideArea.ride_gate(r.id, "entrance", at.x, at.y, dir, 1))
	assert_true(placed.ok, "beside the platform: %s %s" % [placed.error, placed.data])
	assert_eq(r.platforms.size(), 1, "a record for station 1")
	assert_eq(r.platforms[0].entrance, at)
	assert_eq(r.entrance, Vector2i(-1, -1), "station 0 untouched")
	assert_eq(p.execute(RideArea.ride_gate(r.id, "exit", at.x, at.y, dir, 1)).error, "blocked", "not on its entrance")
	assert_eq(placed.inverse[0].get("station", 0), 1, "the undo names the station")
	assert_true(p.execute(placed.inverse[0]).ok, "undo")
	assert_eq(r.platforms[0].entrance, Vector2i(-1, -1), "taken away")


## The railway in the slice park with gates at both stations: guests queue
## at both, each rides all the way round and steps out of the station it got
## on at (DESIGN 9.5). A save with riders from both stations aboard loads
## the same and runs on the same.
func test_guests_ride_round_from_either_station() -> void:
	var park: Park = ParkSetup.new_park(1)
	var bot: RefCounted = Autopilot.new()
	bot._setup(park)
	var x: int = Autopilot.COASTER_X
	var y: int = Autopilot.COASTER_Y
	var area: Array = []
	for dx: int in range(-8, 34):
		for dy: int in range(-1, 14):
			area.append(Vector2i(x + dx, y + dy))
	bot._clear_tiles(park, area, 30)
	park.research.done.append("mini_railway")
	var started: CommandResult = park.execute(TrackArea.track_start("mini_railway", x, y, park.world.tile_low(Vector2i(x, y)), 1, 6))
	if not started.ok:
		fail("station refused: " + started.error)
		return
	var id: int = int(started.data["id"])
	var r: Ride = park.rides.ride(id)
	for piece: String in RAILWAY:
		var built: CommandResult = park.execute(TrackArea.track_build(id, true, piece))
		if not built.ok:
			fail("%s refused: %s %s" % [piece, built.error, built.data])
			return
	var close: Dictionary = TrackBuilder.close_circuit(park, id)
	if close.is_empty() or not park.execute(close).ok:
		fail("no way to close from %s" % r.track.end_state(true))
		return
	assert_eq(r.track.station_count(), 2, "two stations")
	for s: int in 2:
		if not _gates(park, bot, r, s):
			return
	ParkSetup.run_ticks(park, 1)
	assert_eq(park.rides.open_problem(park, r), "needs_test", "both gates joined")
	assert_true(r.platforms[0].boarding(), "station 1 is a boarding point")
	assert_true(park.execute(RideArea.ride_test(id, true)).ok, "test")
	var ticks: int = 0
	while r.state == Ride.State.TESTING and ticks < 12000:
		ParkSetup.run_ticks(park, 20)
		ticks += 20
	assert_eq(int(r.state), int(Ride.State.OPEN), "open after its test ('%s')" % r.test_fail)
	# The platform is the nearer line from the park's paths, so guests go
	# there. A month on, its line is cut off from the paths: it stops
	# boarding and the first station's line takes the guests.
	var tally: PackedInt32Array = _watch(park, r, SimClock.TICKS_PER_MONTH)
	print("    railway, both lines: %d boarded at station 0, %d at station 1, %d out of the right exit, %d not" % [tally[0], tally[1], tally[2], tally[3]])
	assert_true(tally[1] > 0, "guests boarded at the platform")
	assert_true(tally[2] > 0, "riders stepped out")
	assert_eq(tally[3], 0, "each out of the station it got on at")
	var line_end: int = r.platforms[0].queue_nodes[r.platforms[0].queue_nodes.size() - 1]
	assert_true(park.execute(WorldArea.path_remove([line_end])).ok, "the platform's line cut off")
	ParkSetup.run_ticks(park, 1)
	assert_false(r.platforms[0].boarding(), "no longer a boarding point")
	tally = _watch(park, r, SimClock.TICKS_PER_MONTH)
	print("    railway, first line only: %d boarded at station 0, %d at station 1, %d out of the right exit, %d not" % [tally[0], tally[1], tally[2], tally[3]])
	assert_true(tally[0] > 0, "guests boarded at the first station")
	assert_eq(tally[3], 0, "each out of the station it got on at")
	# Save with riders aboard, load, and run both on.
	for wait: int in 2400:
		if r.rider_count() > 0 and r.track.trains[0].phase == TrackTrain.Phase.RUN:
			break
		ParkSetup.run_ticks(park, 1)
	assert_true(r.rider_count() > 0, "riders aboard when saved")
	assert_eq(SaveStore.save_park(park, SLOT), "", "saved")
	var b: Park = SaveStore.load_park(SLOT, ParkSetup.library())
	SaveStore.delete_park(SLOT)
	assert_not_null(b, "loads: " + SaveStore.last_error)
	if b == null:
		return
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(park), "the same right after loading")
	ParkSetup.run_ticks(park, 2400)
	ParkSetup.run_ticks(b, 2400)
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(park), "the same 2 minutes on")


## Runs the park and counts, seat by seat: [boarded at station 0, boarded at
## another station, stepped out of the station they got on at, did not].
func _watch(park: Park, r: Ride, ticks: int) -> PackedInt32Array:
	var tally: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	var seats: PackedInt32Array = r.riders.duplicate()
	var seat_from: PackedInt32Array = r.rider_station.duplicate()
	for tick: int in ticks:
		park.tick()
		for seat: int in r.riders.size():
			var was: int = seats[seat] if seat < seats.size() else 0
			var sitting: int = r.riders[seat]
			if was != 0 and sitting != was:
				var from: int = seat_from[seat] if seat < seat_from.size() else 0
				var g: Guest = park.guests.by_id.get(was)
				var want: int = r.exit_node if from == 0 else r.platforms[from - 1].exit_node
				tally[2 if g != null and g.node == want else 3] += 1
			if sitting != 0 and sitting != was:
				tally[1 if seat < r.rider_station.size() and r.rider_station[seat] != 0 else 0] += 1
		seats = r.riders.duplicate()
		seat_from = r.rider_station.duplicate()
	return tally


## The side of a straight run of tiles away from the rest of the ride.
func _outside(r: Ride, tiles: Array[Vector2i]) -> Vector2i:
	var along: Vector2i = tiles[tiles.size() - 1] - tiles[0]
	along = Vector2i(signi(along.x), signi(along.y))
	var left: Vector2i = Vector2i(along.y, -along.x)
	var middle: Vector2 = Vector2.ZERO
	for t: Vector2i in r.track.station_tiles(0):
		middle += Vector2(t)
	middle /= float(r.track.station_length)
	return left if Vector2(left).dot(middle - Vector2(tiles[0])) < 0.0 else -left


## Gates for station s on its outer side, a queue and an exit path of two
## tiles each, and walks from them to the park's paths. False after a fail.
func _gates(park: Park, bot: RefCounted, r: Ride, s: int) -> bool:
	var tiles: Array[Vector2i] = r.track.station_tiles(s)
	var side: Vector2i = _outside(r, tiles) if s > 0 else Vector2i.ZERO
	if s == 0:
		# The bot's side: north, unless the track took a tile there.
		side = Vector2i(0, -1)
		for t: Vector2i in [tiles[0] + side, tiles[0] + side * 3, tiles[tiles.size() - 1] + side, tiles[tiles.size() - 1] + side * 3]:
			if not bot._free_tile(park, t):
				side = Vector2i(0, 1)
	var dir: int = World.DIRS.find(side)
	var at: Vector2i = tiles[0] + side
	var out: Vector2i = tiles[tiles.size() - 1] + side
	var g1: CommandResult = park.execute(RideArea.ride_gate(r.id, "entrance", at.x, at.y, dir, s))
	var g2: CommandResult = park.execute(RideArea.ride_gate(r.id, "exit", out.x, out.y, dir, s))
	if not g1.ok or not g2.ok:
		fail("station %d: gates refused (%s %s, %s %s)" % [s, g1.error, g1.data, g2.error, g2.data])
		return false
	var queue_tiles: Array = [at + side * 2, at + side]
	var exit_tiles: Array = [out + side, out + side * 2]
	bot._lay_path(park, exit_tiles, PathNode.KIND_PATH)
	bot._lay_path(park, queue_tiles, PathNode.KIND_QUEUE)
	var avoid: Array = exit_tiles + queue_tiles
	for start: Vector2i in [exit_tiles[1], queue_tiles[0]]:
		var route: Array = bot._route(park, start, avoid)
		if route.is_empty() and not bot._touches_network(park, start, avoid):
			fail("station %d: no walk from %s to the park's paths" % [s, start])
			return false
		bot._lay_path(park, route, PathNode.KIND_PATH)
	return true
