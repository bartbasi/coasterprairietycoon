# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The road that failed in play (QA third round, finding 1), as the player's
## commands on the Wide Meadow ready-made map. A junior coaster built by
## hand: a 6 tile station, a chain lift up 9 m, a medium right turn, a drop
## to the ground, two more medium right turns, Close circuit. Tested. Then
## the first straight on the ground cut out and a block brake built into the
## gap, which closes the circuit. Tested. Two trains, and the new test the
## ride then asks for. Entrance, exit and paths, opened, and run with guests
## until both trains have left the station.
##
## The QA's ride was 193 m long. Its exact pieces and place are not known.
## These pieces here make 250.4 m, and Close circuit's way home starts with
## a straight with trims, the first straight on the ground, which is the one
## cut. The train comes onto the block brake at 12.9 m/s. The block brake
## trims at 5 m/s^2 while any car is on it, 4 m plus the 10 m train, so with
## friction v^2 falls by 2 x 5.12 x 14 = 143 from 166, and the train leaves
## it at sqrt(23) = 4.8 m/s (4.7 measured). The front then has 103 m to go to
## the station. Friction and drag alone stop a train from 4.7 m/s within
## ln((0.12 + 0.0002 x 22) / 0.12) / 0.0004 = 90 m: that was the stall in the
## QA's test. The block brake's tyres (TrackRide._carry_at) hold it at 2 m/s
## once it has slowed to that, after
## ln((0.12 + 0.0002 x 22) / (0.12 + 0.0002 x 4)) / 0.0004 = 73 m, and it
## rolls the rest. The second train waits at the block brake, leaves it at
## 2 m/s and rolls the 113 m home in 57 s.
##
## Weather is off, so rain keeps no guest off this open-air ride. GUESTS
## guests come in at the gate when it opens, as a busy park would send them.
## They need about a day to walk in. Then each train leaves with riders.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")

const STATION: Vector2i = Vector2i(44, 50)
## West: the lift climbs away from the park's gate road, and the right turn
## takes the ride north of the station.
const HEADING: int = 3
const PIECES: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift",
	"curve_medium_r", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "curve_medium_r", "curve_medium_r"]
## The gates on the station's south side, the queue and paths to the gate
## road at x 32.
const ENTRANCE: Vector2i = Vector2i(44, 51)
const EXIT: Vector2i = Vector2i(39, 51)
const QUEUE: Array = [Vector2i(44, 53), Vector2i(44, 52)]
const EXIT_PATH: Array = [Vector2i(39, 52), Vector2i(39, 53), Vector2i(38, 53), Vector2i(37, 53),
	Vector2i(36, 53), Vector2i(35, 53), Vector2i(34, 53), Vector2i(33, 53)]
const WAY_IN: Array = [Vector2i(44, 54), Vector2i(43, 54), Vector2i(42, 54), Vector2i(41, 54),
	Vector2i(40, 54), Vector2i(39, 54), Vector2i(38, 54), Vector2i(37, 54), Vector2i(36, 54),
	Vector2i(35, 54), Vector2i(34, 54), Vector2i(33, 54)]
const GUESTS: int = 40
## The most game days to wait for both trains to leave.
const DAYS: int = 4
## The most ticks for one test: two trains take about 4 minutes here.
const TEST_TICKS: int = 7200


## The Wide Meadow with its weather off.
func _park() -> Park:
	var lib: DefLibrary = ParkSetup.library()
	var def: ScenarioDef = lib.scenarios.get("sandbox_meadow")
	if def == null:
		fail("no Wide Meadow scenario")
		return null
	var climate: String = def.climate
	def.climate = ""
	var park: Park = Park.new(lib, 1)
	park.scenario.start(park, def)
	def.climate = climate
	return park


## Presses Test after a tick, as a player would, and runs it to its end.
## True when it passed.
func _test(park: Park, r: Ride) -> bool:
	park.tick()
	var res: CommandResult = park.execute(RideArea.ride_test(r.id, false))
	if not res.ok:
		fail("Test refused: " + res.error)
		return false
	var n: int = 0
	while n < TEST_TICKS and r.state == Ride.State.TESTING:
		park.tick()
		n += 1
	return r.state == Ride.State.CLOSED and r.test_fail.is_empty() and not r.needs_test


## Lays a stroke of path or queue over tiles, scenery cleared first.
func _path(park: Park, tiles: Array, kind: int) -> void:
	var stroke: Array = []
	for tile: Vector2i in tiles:
		var z: int = park.world.tile_low(tile)
		var blocker: Dictionary = park.world.element_blocker(tile, z, z + PathNode.CLEARANCE)
		if not blocker.is_empty() and int(blocker.get("kind", -1)) == World.EL_SCENERY:
			park.execute(WorldArea.scenery_remove(int(blocker["id"])))
		stroke.append([tile.x, tile.y, z, -1])
	var res: CommandResult = park.execute(WorldArea.path_place(stroke, kind, "paved"))
	assert_true(res.ok, "the stroke from %s: %s" % [str(tiles[0]), res.error])


func test_the_players_road_to_two_trains() -> void:
	var park: Park = _park()
	if park == null:
		return
	var z: int = park.world.tile_low(STATION)
	var started: CommandResult = park.execute(TrackArea.track_start("junior_coaster", STATION.x, STATION.y, z, HEADING, 6))
	assert_true(started.ok, "the station: " + started.error)
	if not started.ok:
		return
	var id: int = int(started.data["id"])
	for item: String in PIECES:
		var parts: PackedStringArray = item.split(":")
		var built: CommandResult = park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "", 0))
		assert_true(built.ok, "%s: %s" % [item, built.error])
		if not built.ok:
			return
	var close: Dictionary = TrackBuilder.close_circuit(park, id)
	assert_false(close.is_empty(), "Close circuit finds a way home")
	if close.is_empty():
		return
	assert_true(park.execute(close).ok, "the way home builds")
	var r: Ride = park.rides.ride(id)
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete(), "closed")
	assert_true(_test(park, r), "it passes as built: " + r.test_fail)
	# The player taps the first straight on the ground after the drop.
	var cut: int = -1
	for i: int in range(PIECES.size() + 1, t.segments.size()):
		if t.segments[i].piece == "straight" and t.segments[i].z_in == z:
			cut = i
			break
	assert_true(cut > 0, "a straight on the ground on the way home")
	if cut < 0:
		return
	print("    %.1f m, piece %d cut out (flags %d)" % [t.length(), cut, t.segments[cut].flags])
	var gap: CommandResult = park.execute(TrackArea.track_cut(id, cut, cut))
	assert_true(gap.ok, "Cut out: " + gap.error)
	assert_false(t.is_circuit_complete(), "a gap of one piece")
	var block: CommandResult = park.execute(TrackArea.track_build(id, true, "straight", "block", 0))
	assert_true(block.ok, "the block brake: " + block.error)
	assert_true(t.is_circuit_complete(), "it closes the gap")
	assert_eq(t.max_trains(), 2, "room for two trains")
	assert_true(_test(park, r), "it passes with the block brake: " + r.test_fail)
	var two: CommandResult = park.execute(TrackArea.track_trains(id, 2, t.cars))
	assert_true(two.ok, "two trains: " + two.error)
	park.tick()
	assert_eq(park.rides.open_problem(park, r), "needs_test", "a new test for two trains")
	assert_true(_test(park, r), "it passes with two trains: " + r.test_fail)
	assert_true(park.execute(RideArea.ride_gate(id, "entrance", ENTRANCE.x, ENTRANCE.y, 2)).ok, "the entrance")
	assert_true(park.execute(RideArea.ride_gate(id, "exit", EXIT.x, EXIT.y, 2)).ok, "the exit")
	_path(park, QUEUE, PathNode.KIND_QUEUE)
	_path(park, EXIT_PATH, PathNode.KIND_PATH)
	_path(park, WAY_IN, PathNode.KIND_PATH)
	assert_eq(park.rides.open_problem(park, r), "", "ready to open")
	var opened: CommandResult = park.execute(RideArea.ride_open(id))
	assert_true(opened.ok, "Open: " + opened.error)
	if not opened.ok:
		return
	for g: int in GUESTS:
		park.guests._spawn(park, park.clock.tick)
	assert_eq(t.trains.size(), 2, "two trains on the track")
	var left: PackedInt32Array = PackedInt32Array([0, 0])
	var was: PackedInt32Array = PackedInt32Array([int(t.trains[0].phase), int(t.trains[1].phase)])
	var ticks: int = 0
	while ticks < DAYS * SimClock.TICKS_PER_DAY and (left[0] == 0 or left[1] == 0) and t.hazard == TrackRide.Hazard.NONE:
		park.tick()
		ticks += 1
		for k: int in mini(2, t.trains.size()):
			var phase: int = int(t.trains[k].phase)
			if phase == TrackTrain.Phase.DEPART and was[k] != TrackTrain.Phase.DEPART:
				left[k] += 1
			was[k] = phase
	print("    open %.2f days: departures %d and %d, %d riders, hazard %d, state %d" % [float(ticks) / SimClock.TICKS_PER_DAY, left[0], left[1], r.riders_total, t.hazard, int(r.state)])
	assert_eq(t.hazard, TrackRide.Hazard.NONE, "no stall, rollback or crash")
	assert_eq(int(r.state), int(Ride.State.OPEN), "still open")
	assert_true(left[0] >= 1 and left[1] >= 1, "both trains left the station with riders")
