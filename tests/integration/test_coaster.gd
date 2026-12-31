# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The bot builds the reference coaster (data/balance/reference_coaster.json)
## on the slice, then the park tests it, opens it and runs it with guests. One
## test builds a small ride and lets close_circuit finish it, with the paths
## laid after. Skips with a line when the track commands are not alive.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const ParkWatch: GDScript = preload("res://tools/bot/park_watch.gd")

const SLOT: String = "qa_coaster"
const COASTER_QUEUE_TILE_X: int = 12
const COASTER_EXIT_TILE_X: int = 17


## A park with the bot's flat rides and a finished coaster: the reference
## one, or with circuit true a small ride closed by close_circuit.
## Returns [park, bot] or an empty array.
func _built(circuit: bool = false) -> Array:
	var park: Park = ParkSetup.new_park(1)
	if not ParkSetup.problems(park).is_empty() or not ParkSetup.track_alive(park):
		print("SKIP coaster: the slice or the track commands are not alive")
		return []
	var bot: RefCounted = Autopilot.new()
	bot._setup(park)
	if circuit:
		bot._build_circuit_coaster(park)
	else:
		bot._build_reference_coaster(park)
	if bot.coaster_state != "built":
		fail("the bot could not build the coaster: %s. Notes: %s" % [bot.coaster_state, " | ".join(bot.notes.slice(-6))])
		return []
	return [park, bot]


func test_test_is_allowed_right_after_the_circuit_closes() -> void:
	var made: Array = _built()
	if made.is_empty():
		return
	var park: Park = made[0]
	var bot: RefCounted = made[1]
	# Building works while the game is paused, so no tick has run yet.
	var result: CommandResult = park.check(RideArea.ride_test(bot.coaster_id, true))
	assert_true(result.ok, "ride_test is refused with '%s' after the circuit closed and before the next tick (RideStore only leaves BUILDING inside its tick, so a paused player cannot press Test)" % result.error)


func test_the_coaster_tests_opens_and_carries_guests() -> void:
	var made: Array = _built()
	if made.is_empty():
		return
	var park: Park = made[0]
	var bot: RefCounted = made[1]
	var ride: Ride = park.rides.ride(bot.coaster_id)
	ParkSetup.run_ticks(park, 1)
	var started: CommandResult = park.execute(RideArea.ride_test(bot.coaster_id, true))
	assert_true(started.ok, "ride_test refused: " + started.error)
	var ticks: int = 0
	while ride.state == Ride.State.TESTING and ticks < 6000:
		ParkSetup.run_ticks(park, 20)
		ticks += 20
	assert_ne(int(ride.state), int(Ride.State.TESTING), "the test lap never ended in %d ticks" % ticks)
	assert_true(ride.excitement >= 0 and ride.intensity >= 0 and ride.nausea >= 0, "no ratings after the test (E%d I%d N%d, fail '%s')" % [ride.excitement, ride.intensity, ride.nausea, ride.test_fail])
	assert_eq(int(ride.state), int(Ride.State.OPEN), "the ride is not open after a passed test: state %d, '%s'" % [int(ride.state), ride.test_fail])
	assert_not_null(ride.track.measurements, "no measurements after a passed test")
	print("coaster test took %d ticks: E %d I %d N %d, state %d" % [ticks, ride.excitement, ride.intensity, ride.nausea, int(ride.state)])
	var watch: RefCounted = ParkWatch.new()
	for day: int in 12:
		ParkSetup.run_ticks(park, SimClock.TICKS_PER_DAY)
		watch.sample(park)
	assert_true(ride.riders_total > 0, "nobody rode the coaster in 12 game days (guests %d, state %d, hazard %d, E%d I%d N%d)" % [park.guests.in_park, int(ride.state), int(ride.track.hazard), ride.excitement, ride.intensity, ride.nausea])
	for line: String in watch.problems:
		fail(line)


func test_coaster_save_load_and_continuation() -> void:
	var made: Array = _built()
	if made.is_empty():
		return
	var a: Park = made[0]
	var bot: RefCounted = made[1]
	ParkSetup.run_ticks(a, 1)
	a.execute(RideArea.ride_test(bot.coaster_id, true))
	# Save in the middle of the test lap, then again once it carries guests.
	for stage: int in 2:
		ParkSetup.run_ticks(a, 60 if stage == 0 else 4800)
		assert_eq(SaveStore.save_park(a, SLOT), "", "save_park failed")
		var b: Park = SaveStore.load_park(SLOT, ParkSetup.library())
		SaveStore.delete_park(SLOT)
		assert_not_null(b, "load_park failed: " + SaveStore.last_error)
		if b == null:
			return
		assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(a), "stage %d: hash differs right after load" % stage)
		ParkSetup.run_ticks(a, 2400)
		ParkSetup.run_ticks(b, 2400)
		assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(a), "stage %d: the loaded park drifted from the original (coaster state not saved completely)" % stage)


## close_circuit finishes a small ride and the paths go in afterwards. The
## ride may crash on its test lap (the route home has no brakes), so this
## only asks that the circuit closes, the paths join, and the ride can be
## tested and the park stays healthy.
func test_close_circuit_then_paths() -> void:
	var made: Array = _built(true)
	if made.is_empty():
		return
	var park: Park = made[0]
	var bot: RefCounted = made[1]
	var result: CommandResult = park.check(RideArea.ride_test(bot.coaster_id, true))
	assert_true(result.ok, "ride_test is refused after close_circuit: " + result.error)
	var queue_ok: bool = not park.world.paths.nodes_at(Vector2i(COASTER_QUEUE_TILE_X, 7)).is_empty()
	var exit_ok: bool = not park.world.paths.nodes_at(Vector2i(COASTER_EXIT_TILE_X, 7)).is_empty()
	assert_true(queue_ok and exit_ok, "the circuit coaster's queue or exit path was not laid")
	var watch: RefCounted = ParkWatch.new()
	ParkSetup.run_ticks(park, 1)
	park.execute(RideArea.ride_test(bot.coaster_id, true))
	for day: int in 3:
		ParkSetup.run_ticks(park, SimClock.TICKS_PER_DAY)
		watch.sample(park)
	for line: String in watch.problems:
		fail(line)
