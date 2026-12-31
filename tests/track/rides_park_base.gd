# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What the park tests of the tracked rides that are not coasters share. They
## are three files, test_track_rides_park_*.gd, so they can run side by side.
## Each ride goes in the slice park, where the bot builds its coaster: built piece
## by piece, closed, entrance, exit and paths laid, tested and opened. After a
## month guests have ridden from their queue, and a save in the middle of the
## ride loads with the same state hash and runs on just like the park that
## never stopped.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
## The save slot; each ride adds its id, so files running at once never share one.
const SLOT: String = "track_rides_test_"
## Guests already in the park when the ride opens, spread over its paths, as
## a scenario can start with (SCENARIOS, starting crowd).
const START_GUESTS: int = 120


func _in_park(def_id: String, ids: Array) -> Ride:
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
	# The slice park does not sell these rides; this park has researched it.
	park.research.done.append(def_id)
	var started: CommandResult = park.execute(TrackArea.track_start(def_id, x, y, park.world.tile_low(Vector2i(x, y)), 1, 6))
	if not started.ok:
		fail("%s: station refused: %s" % [def_id, started.error])
		return null
	var id: int = int(started.data["id"])
	var r: Ride = park.rides.ride(id)
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		var built: CommandResult = park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "", 0))
		if not built.ok:
			fail("%s: %s refused: %s %s" % [def_id, item, built.error, built.data])
			return null
	var close: Dictionary = TrackBuilder.close_circuit(park, id)
	if close.is_empty() or not park.execute(close).ok:
		fail("%s: no way to close from %s" % [def_id, r.track.end_state(true)])
		return null
	# Gates on the north side, as the bot places them, unless the way home
	# took a tile there: then on the south side.
	var exit_x: int = x + 5
	var side: int = 0
	for s: int in [-1, 1]:
		var free: bool = true
		for t: Vector2i in [Vector2i(x, y + s), Vector2i(exit_x, y + s), Vector2i(x, y + 2 * s), Vector2i(x, y + 3 * s), Vector2i(exit_x, y + 2 * s), Vector2i(exit_x, y + 3 * s)]:
			free = free and bot._free_tile(park, t)
		if free:
			side = s
			break
	if side == 0:
		fail(def_id + ": no free side beside the station for the gates")
		return null
	var dir: int = 0 if side < 0 else 2
	var g1: CommandResult = park.execute(RideArea.ride_gate(id, "entrance", x, y + side, dir))
	var g2: CommandResult = park.execute(RideArea.ride_gate(id, "exit", exit_x, y + side, dir))
	assert_true(g1.ok and g2.ok, "%s: gates placed (%s, %s)" % [def_id, g1.error, g2.error])
	var exit_tiles: Array = [Vector2i(exit_x, y + 2 * side), Vector2i(exit_x, y + 3 * side)]
	var queue_tiles: Array = [Vector2i(x, y + 3 * side), Vector2i(x, y + 2 * side)]
	bot._lay_path(park, exit_tiles, PathNode.KIND_PATH)
	bot._lay_path(park, queue_tiles, PathNode.KIND_QUEUE)
	var avoid: Array = exit_tiles + queue_tiles
	# A walk that comes back empty must mean the tile already touches a path:
	# else say so, not leave a ride that nobody can reach.
	for start: Vector2i in [exit_tiles[1], queue_tiles[0]]:
		var route: Array = bot._route(park, start, avoid)
		if route.is_empty() and not bot._touches_network(park, start, avoid):
			fail("%s: no walk from %s to the park's paths" % [def_id, start])
			return null
		bot._lay_path(park, route, PathNode.KIND_PATH)
	assert_true(park.rides.open_problem(park, r) != "entrance_not_connected", def_id + ": the queue joins the park's paths")
	ParkSetup.run_ticks(park, 1)
	var tested: CommandResult = park.execute(RideArea.ride_test(id, true))
	assert_true(tested.ok, "%s: test refused: %s %s" % [def_id, tested.error, tested.data])
	var ticks: int = 0
	while r.state == Ride.State.TESTING and ticks < 12000:
		ParkSetup.run_ticks(park, 20)
		ticks += 20
	assert_eq(int(r.state), int(Ride.State.OPEN), "%s: open after its test ('%s', %s)" % [def_id, r.test_fail, park.rides.open_problem(park, r)])
	# A new park fills from the gate during its first month, and these rides
	# stand a 30 to 50 tile walk from its stalls and flat rides: the first
	# guest reached the railway line 70 s before the month ended. With a
	# crowd on the paths from the start, a month shows whether the ride
	# carries guests at all.
	park.guests.place_at_start(park, START_GUESTS, 0, 1)
	ParkSetup.run_ticks(park, SimClock.TICKS_PER_MONTH)
	if def_id == "chairlift":
		# A minute of watching the running cable: no chair goes slower than
		# 1 m/s. (A breakdown stops the cable, as it stops any ride, and it
		# takes 2 s to get back to speed: those ticks are not counted.)
		var slowest: float = 1.0e9
		var seen: int = 0
		for i: int in 60 * SimClock.TICKS_PER_SECOND:
			ParkSetup.run_ticks(park, 1)
			if r.state != Ride.State.OPEN or r.track.cable_speed < 1.0:
				continue
			seen += 1
			for tr: TrackTrain in r.track.trains:
				slowest = minf(slowest, tr.speed)
		assert_true(seen > 0, "chairlift: the cable ran")
		assert_true(slowest >= 0.999, "chairlift: no chair slower than 1 m/s: %.3f" % slowest)
	print("    %s in the park: %d vehicles, E %.2f I %.2f N %.2f, %d riders in a month" % [def_id, r.track.trains.size(), r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.riders_total])
	assert_true(r.riders_total > 0, "%s: guests rode in a month (state %d, queue %d)" % [def_id, int(r.state), r.queue.size()])
	assert_true(r.cycles_total > 0, def_id + ": vehicles came home with their riders")
	if def_id == "go_karts":
		assert_eq(r.laps, 3, "karts race 3 laps")
	# Save while riders are aboard, load, and run both on.
	for wait: int in 600:
		if r.rider_count() > 0 and r.track.trains[0].phase == TrackTrain.Phase.RUN:
			break
		ParkSetup.run_ticks(park, 1)
	assert_true(r.rider_count() > 0, def_id + ": riders aboard when saved")
	assert_eq(SaveStore.save_park(park, SLOT + def_id), "", def_id + ": saved")
	var b: Park = SaveStore.load_park(SLOT + def_id, ParkSetup.library())
	SaveStore.delete_park(SLOT + def_id)
	assert_not_null(b, def_id + ": loads: " + SaveStore.last_error)
	if b == null:
		return null
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(park), def_id + ": the same right after loading")
	ParkSetup.run_ticks(park, 2400)
	ParkSetup.run_ticks(b, 2400)
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(park), def_id + ": the same 2 minutes on")
	# Closing (DESIGN 9.13): riders finish their ride and get off, however
	# many vehicles there are, and the ride empties.
	assert_true(park.execute(RideArea.ride_close(id)).ok, def_id + ": closes")
	ParkSetup.run_ticks(park, 600 * SimClock.TICKS_PER_SECOND)
	assert_eq(r.rider_count(), 0, def_id + ": everyone off 10 minutes after closing")
	assert_true(park.rides.is_empty(r), def_id + ": empty after closing")
	return r
