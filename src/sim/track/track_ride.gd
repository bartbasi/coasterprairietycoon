# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackRide
extends RefCounted
## The track and trains of one tracked ride (ARCHITECTURE 7.2). The ride
## lifecycle in src/sim/rides/ calls this; nothing here knows about guests.
##
## Distances run along the track in train order, from the station's back edge.
## Trains move on the fixed tick in SUBSTEPS steps. Friction and drag are
## slowdowns that do not depend on the load, so a full train runs the same lap
## as the empty one that passed the test (DESIGN 10.5).

enum Hazard { NONE, STALLED, ROLLED_BACK, CRASHED, TOO_FAST }
enum TestState { NONE, RUNNING, PASSED, FAILED }

const SUBSTEPS: int = 10
## Seconds per substep and per tick.
const DT: float = 1.0 / 200.0
const TICK: float = 1.0 / 20.0
const GRAVITY: float = 9.81
## Rolling friction as a slowdown, m/s^2.
const FRICTION: float = 0.12
## Air drag: slowdown per (m/s)^2.
const DRAG: float = 0.0002
## Meters of track per car.
const CAR_LENGTH: float = 2.5
## The train's front stops this far before the end of the platform.
const STOP_MARGIN: float = 1.0
## Station tyres: the speed they push to and hold, and how hard.
const STATION_SPEED: float = 2.0
const STATION_PUSH: float = 1.5
const STATION_BRAKE: float = 4.0
## Slowdown of the last stop at the platform, m/s^2.
const STOP_DECEL: float = 1.0
## How fast the chain brings a train up to lift speed, m/s^2.
const LIFT_PUSH: float = 2.0
## How hard launch motors push a train toward the launch speed, m/s^2: about
## 1.2 g, a firm launch. A type may set its own (track.launch_push, see
## launch_push) from a soft push of 0.3 g to a hard one of 2 g: from 20
## m/s^2 a train reaches 50 m/s in 2.5 s and 63 m of push.
const LAUNCH_PUSH: float = 12.0
const LAUNCH_PUSH_MIN: float = 3.0
const LAUNCH_PUSH_MAX: float = 20.0
## The most a swinging car swings out from under the rail, in radians.
const MAX_SWING: float = 1.2
## Trim brakes, m/s^2.
const BRAKE_DECEL: float = 5.0
## A train held at a block boundary slows on this profile...
const HOLD_DECEL: float = 3.0
## ...with brakes this strong.
const HOLD_GRIP: float = 15.0
## Brake speeds are in tenths of m/s. 0 on a piece means the default.
const DEFAULT_BRAKE: int = 60
const BLOCK_RELEASE: int = 20
## The fastest the block brakes' drive tyres push a train along the level
## track after them (_carry_at), m/s, whatever the release speed: enough to
## carry a train over a long flat, and no booster. A train comes into any
## station safely at this speed (TrackBuilder._safe_arrival2 is 6.6 m/s for
## the shortest platform).
const CARRY_MAX: float = 4.0
## The lift's drive (_find_lift_carry) goes on through a dip after the top
## that goes down at most this far, in meters, when the track then climbs
## higher than the train gets by itself. A deeper one is the real drop.
const LIFT_DIP_MAX: float = 6.0
## A train gets over the next top by itself when it would still have this
## speed there, in m/s (_dip_climb).
const LIFT_SPARE: float = 1.0
const STALL_SPEED: float = 0.1
## The step of guess(), in meters along the track.
const GUESS_STEP: float = 0.5
## The step of lap_rest() on the platform, in seconds.
const WALK_DT: float = 0.05
## lap_rest() gives up after this many steps: a train that never gets home.
const WALK_MOST: int = 40000
const STALL_TIME: float = 3.0
const MAX_LAP: float = 600.0
## Faster than this at the platform's end is a crash (DESIGN 9.12).
const OVERRUN_SPEED: float = 2.0
## A train towed back to the station after a fault moves this fast.
const TOW_SPEED: float = 6.0
## Rides that are not coasters (DESIGN 10.9). Powered vehicles speed up and
## slow down toward their set speed at these rates, m/s^2.
const DRIVE_PUSH: float = 1.5
const DRIVE_BRAKE: float = 3.0
## A water current pushes a slower boat along at this rate, m/s^2.
const CURRENT_PUSH: float = 1.0
## Level water slows a boat that is faster than the current by WATER_BRAKE
## m/s^2 for each m/s of its extra speed, and by at least WATER_DRAG m/s^2:
## a boat hitting the water at the foot of a drop loses most of its speed in
## a few meters, as real boats do (RATINGS 12). From 17 m/s with a 3 m/s
## current it is down to about 5.8 m/s after two tiles (8 m) of level water.
const WATER_BRAKE: float = 2.0
const WATER_DRAG: float = 4.0
## Along-track pull of gravity, m/s^2, under which the channel counts as
## level and the current carries the boat.
const LEVEL_PULL: float = 0.5
## A vehicle closing on the one ahead slows at this rate to stop at the gap.
const SPACE_DECEL: float = 3.0
## A splash pool (a piece of the splash_pool family) slows a boat twice as
## hard as plain water: SPLASH_BRAKE m/s^2 for each m/s of its extra speed,
## at least SPLASH_DRAG m/s^2.
const SPLASH_BRAKE: float = 4.0
const SPLASH_DRAG: float = 12.0
## A coaster's boats have no current to slow to: in a splash pool the water
## drags at their hulls by SPLASH_HULL x v^2 m/s^2 while the middle of the
## train is on it. Over the pool's 8 m a boat keeps e^(-0.4) = 0.67 of its
## speed: from 15 m/s it runs on at about 10 m/s, and it never stops there.
const SPLASH_HULL: float = 0.05
## An open line (a chairlift, DESIGN 10.9): the chairs go out along the line
## on its right, round the far station's wheel, back along the other side
## and round the first station's wheel. Half the gap between the cables, m.
const CABLE_R: float = 1.5
## A chair slows to this through each station, so riders get on and off
## while it moves; the cable itself never stops (DESIGN 9.5), m/s.
const CHAIR_SLOW: float = 1.0
## A chairlift's speed table has one entry per this many meters of its loop.
const CABLE_STEP: float = 0.25
## How fast a chairlift's cable starts and stops, as a share of its full
## speed per second: 2 s from standing to full speed.
const CABLE_RAMP: float = 0.5
## Meters of slack in a race grid (grid_point).
const GRID_MARGIN: float = 1.0
const MAX_PIECES: int = 600
## Far ceiling for a saved train or car count: past it the save is tampered.
## No type comes near it.
const FAR_COUNT: int = 1000
## Hold point kinds.
const HOLD_STATION: int = 0
const HOLD_LIFT: int = 1
const HOLD_BLOCK: int = 2
## A launch long enough to hold a whole train: trains wait on it, stopped,
## and it fires when the block ahead is free (DESIGN 10.6).
const HOLD_LAUNCH: int = 3
## The trapdoor (family "tilt"): every train stops at its mark on it.
const HOLD_TILT: int = 4
## The trapdoor's states: flat and empty; a train came on and is stopping;
## tipping nose down with it; pointing down, holding it; letting it go;
## tipping back up, empty.
const TILT_FLAT: int = 0
const TILT_STOPPING: int = 1
const TILT_TIPPING: int = 2
const TILT_DOWN: int = 3
const TILT_LETGO: int = 4
const TILT_BACK: int = 5
## Meters left at the trapdoor's end in front of a train standing on it.
const TILT_ROOM: float = 0.5
## A train leaving the station looks for its next block boundary only once
## its last car is off the platform, by then up to one substep's run past
## that point (0.25 m at 50 m/s): a boundary nearer than that after it may
## be run past, so it is no place to wait (clear_holds).
const LEAVE_SLACK: float = 0.25
## Seats that spin (RIDES_80 T35, the type field "seat_spin"): each seat
## hangs on an axle across the track, only a little heavy below it, so it
## turns over easily. How hard a push of 1 m/s^2 turns a seat back toward
## hanging, k = m r / I in 1/m: at 1 g it swings to and fro once in
## 2 pi / sqrt(0.06 x 9.81) = 8.2 s.
const SEAT_PULL: float = 0.06
## The axle's friction on the seat's turn against the car, per second.
const SEAT_DAMP: float = 0.2
## The seat table's step along the track (m), and its longest time step (s).
const SEAT_STEP: float = 0.5
const SEAT_DT: float = 0.05
## Meters before the station over which its brakes set the seats upright.
const SEAT_LOCK: float = 8.0
## The pieces the brake fault (B7) can fail: brakes and block brakes.
const FAULT_FLAGS: int = TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_BLOCK

var def: RideDef
## In order from the station's first tile, forward. A closed circuit joins the
## last to the first.
var segments: Array[TrackSegment] = []
## Raised by one on every change, so the view knows to rebuild.
var version: int = 0
## How the trains run: "circuit" round a closed track, or "shuttle" out
## and back on an open one (modes()). A type whose only mode is "shuttle"
## always runs so.
var operation: String = "circuit"
## A shuttle track the player said is done (TrackArea.track_finish): it
## counts as complete, so it can be tested and opened. Taking off a piece
## opens it again.
var shuttle_done: bool = false
## Raised by one when a track effect is set or taken off (FEATURES F20), so
## the view knows to redraw the effects. An effect leaves version alone: it
## never changes the track, so the test stays good. Not saved.
var fx_version: int = 0
var station_tile: Vector2i = Vector2i.ZERO
var station_z: int = 0
var station_dir: int = 0
var station_length: int = 6
var train_count: int = 1
## Trains a save had that the closed track has no room for now: from_dict
## cut train_count to what fits (max_trains), and the ride store pays them
## back and says so once the ride has loaded (TrackArea.pay_load_cut), which
## sets this back to 0. Not saved.
var trains_cut: int = 0
var cars: int = 6
var hazard: Hazard = Hazard.NONE
var hazard_segment: int = 0
## What stopped the last test, kept after its trains are put back (the
## hazard is cleared then) until the next test starts: the fault, and for a
## crash whether it was a train too fast at the platform's end. Read by
## TrackArea.repair() with hazard_segment.
var fail_hazard: Hazard = Hazard.NONE
var fail_overrun: bool = false
## For a crash, whether it was a shuttle train running off a spike's end.
var fail_off_end: bool = false
var test_state: TestState = TestState.NONE
## null until a test has passed.
var measurements: RideMeasurements
## Hundredths, -1 until a test has passed. The ride store copies them.
var excitement: int = -1
var intensity: int = -1
var nausea: int = -1
var why: PackedStringArray = PackedStringArray()

## Pieces built forward from the station's front end, and pieces built
## backward from its back end. segments holds [station, forward pieces in
## build order, backward pieces in train order].
var front_count: int = 0
var back_count: int = 0
## Of the back count, the pieces of a loose stretch: built forward, past the
## gap a cut left (UX 4.18), in segments right after the forward pieces and
## before the backward ones. A closed circuit has none: refresh() joins them
## to the front.
var loose_count: int = 0
## Set during a breakdown: trains run to their next block boundary or the
## station and wait there.
var held: bool = false
## The brake fault (B7, DESIGN 9.10), switched on and off by the ride store
## (set_brake_fault). While brake_fault is true it waits for the first train
## whose front reaches a run of brakes or block brakes, and lets that train
## through the run without slowing or holding it. When the train's last car
## has left the run, brake_fault turns false and the store stops the line.
## fault_train is that train until it stops at the station or crashes, -1
## before. fault_seg is the first piece of its run while it is on it, -1
## otherwise. fault_into is true when the block past the run held another
## train: then no hold point stops it until it meets that train (9.12).
## All saved.
var brake_fault: bool = false
var fault_train: int = -1
var fault_seg: int = -1
var fault_into: bool = false
## The hardest stop a held block brake made since the trains were last put
## back (reset_trains), in g along the track, and the first piece of that
## block brake run (-1 when none). A block brake too short for the train
## coming onto it still stops the train at its mark, harder than HOLD_GRIP
## (see short_blocks()). For the ride's warning only: the run never reads
## them, and they are not saved.
var hard_stop_g: float = 0.0
var hard_stop_seg: int = -1
## Chain speed, m/s.
var lift_speed: float = 4.5
## True when the lift's drive runs (_find_lift_carry). Every track has it,
## except one that passed its test in a save from before the drive: that
## one runs exactly as it passed, without it, until its next change or test
## turns it on (refresh, start_test). Saved as "lift_drive" with a passed
## test, so a missing one means a pass without it (from_dict). Planning
## copies keep it.
var lift_drive: bool = true
## Launch speed, m/s: launch pieces push the train up to it. 0 for a type
## with no launch.
var launch_speed: float = 0.0
## How hard the launch motors push, m/s^2: the type's track.launch_push,
## LAUNCH_PUSH when it has none, kept between LAUNCH_PUSH_MIN and
## LAUNCH_PUSH_MAX. Set by setup() from the type, so not saved.
var launch_push: float = LAUNCH_PUSH
## How the vehicles move (the type's track.drive): "" by gravity, with
## lifts, launches and brakes; "powered", held at drive_speed on the flat
## and on slopes, and slower in curves when the type sets curve_g; "current",
## carried by water at drive_speed where the channel is level, by gravity on
## slopes, and slowed hard by the water when faster (DESIGN 10.9).
## True for a type that is an open line with a station at each end (data
## track.line), such as the chairlift; see CABLE_R.
var line: bool = false
## A finished line's cable runs while this is true and stops when it is
## false. The ride store sets it before each step from the ride's state
## (open, or riders still aboard, and not stopped by a fault); during the
## test it always runs. So it needs no saving.
var cable_running: bool = false
## How fast the cable runs now, as a share of its set speed: 0 standing, 1
## full. Every chair moves at this share of the speed the loop has where it
## is (slow through the stations, see _cable_at), so chairs keep their
## places on the cable and never close on one another. Saved.
var cable_speed: float = 0.0
## The speed at full cable speed every CABLE_STEP meters round the loop, and
## the set speed it was made for. Built when first needed after a change.
var _cable_v: PackedFloat32Array = PackedFloat32Array()
var _cable_for: float = -1.0
var _line_len: float = 0.0
## A race (go-karts, DESIGN 9.5): karts drive from the station to a grid
## ahead of it and wait there for the start, run their laps through the
## station without stopping, and stop there after the last one.
var race: bool = false
## Karts past the finish in this race, for their places.
var race_finished: int = 0
## Meters of engine without seats at the front of each train (data
## track.engine_length, 0 when absent). The train's length counts it and the
## cars ride behind it; the renderer draws the engine there.
var engine_length: float = 0.0
var drive: String = ""
## Set speed of a powered vehicle or of the current, m/s.
var drive_speed: float = 0.0
## Meters kept clear in front of each vehicle instead of blocks (DESIGN 10.6):
## a vehicle stops short of the one ahead and goes on when the gap opens, and
## vehicles never crash. 0 for a coaster.
var spacing: float = 0.0
## Most sideways push a powered vehicle takes in a curve, in g, or 0.
var curve_g: float = 0.0
## Losses, kept as fields so the physics tests can turn them off.
var friction: float = FRICTION
var drag: float = DRAG
var trains: Array[TrackTrain] = []

## Where each segment starts, plus the total at the end.
var _starts: PackedFloat64Array = PackedFloat64Array()
var _total: float = 0.0
## Where the station's tyres stop pushing: they reach along the level track
## that follows the platform, up to the first piece that climbs, drops,
## leans into an element or has a modifier, so a turn out of the station
## carries the train on to its lift. The end of the platform for rides
## that are not pulled by gravity alone.
var _tyre_end: float = 0.0
## The drive tyres after each run of block brakes, like the station's (see
## _tyre_end): they reach along the level track that follows the run, trim
## brakes included, up to the first piece that climbs, drops, leans into an
## element or has another modifier (the photo is fine), or the station, or
## the open end. While a train's rear is on such a stretch and no block brake
## is under it, they push it, if slower, up to the block brake's release
## speed, CARRY_MAX at most (the block brake's own tyres push to the release
## speed), and over a trim no faster than the trim's set speed. They never
## slow a train or push one rolling back. So a train a block brake held and
## let go is never stranded on the flat before the station, even past the
## trims a closing route put there, and a climb after it still may stop it.
## The lift's drive after each run of chain pieces (_find_lift_carry) is kept
## here too, as more stretches at the lift's speed, so everything that reads
## the tyres reads it the same way.
## Per stretch: where it starts and ends along the track, in meters, the
## speed, m/s, and 1 for the lift's drive, 0 for block brake tyres. Worked
## out by refresh(), not saved.
var _carry_at: PackedFloat64Array = PackedFloat64Array()
var _carry_end: PackedFloat64Array = PackedFloat64Array()
var _carry_v: PackedFloat64Array = PackedFloat64Array()
var _carry_lift: PackedByteArray = PackedByteArray()
var _closed: bool = false
## The seats' turn along the track for seat_spin types, every SEAT_STEP-ish
## meters from the station, and the full turns it makes on a lap; worked out
## again when the key (what it depends on) changes. Not saved: a memo.
var _seat_key: PackedFloat64Array = PackedFloat64Array()
var _seat_table: PackedFloat32Array = PackedFloat32Array()
var _seat_flips: int = 0
## The trapdoor's index in segments and its hold point, or -1 (refresh).
var _tilt_seg: int = -1
var _tilt_hold: int = -1
## The trapdoor's state (TILT_*), ticks in it, and the train on it (-1).
var tilt_phase: int = TILT_FLAT
var tilt_ticks: int = 0
var tilt_train: int = -1
## A shuttle train ran off the end of a spike (ran_off_end). Not saved.
var _off_end: bool = false
var _top: float = 0.0
var _bottom: float = 0.0
## Block boundaries in track order, the station first: where a held front
## stops, where its holding zone starts, and its kind.
## The other stations (transport rides): each run of platform pieces in
## order along the loop, as its first and last segment and where a train's
## front stops there, in meters along the loop.
var _stop_first: PackedInt32Array = PackedInt32Array()
var _stop_last: PackedInt32Array = PackedInt32Array()
var _stop_at: PackedFloat64Array = PackedFloat64Array()
var _hold_at: PackedFloat64Array = PackedFloat64Array()
var _hold_from: PackedFloat64Array = PackedFloat64Array()
var _hold_kind: PackedInt32Array = PackedInt32Array()
var _lap: TrackLap = TrackLap.new()
var _test_time: float = 0.0
## The lap of the last test, kept when the trains go back to the station
## (reset_trains starts a new one), with the version of the track it ran on:
## its peaks by piece tell the piece that hurts (test_record). Not saved.
var _tested: TrackLap = null
var _tested_version: int = -1
## After a load: the version the track came back with, and whether the save
## said the track had changed since its last test (the optional key
## "changed_since_test", written only then), so a test a load forgot is
## still known to be about this track or not (test_is_current). -1 and
## false when the track was not loaded.
var _loaded_version: int = -1
var _changed_since_test: bool = false
## How high the middle of the train got, in world meters, before the test's
## rollback or stall (test_record). Not saved.
var _fail_reach: float = 0.0
## The test run again on a copy for the peaks by piece a load forgot
## (test_record), what it runs with, whether it is done and how many ticks
## it may still take. Kept until the track changes; not saved, and it never
## changes a result.
var _again: TrackRide = null
var _again_key: PackedFloat64Array = PackedFloat64Array()
var _again_done: bool = false
var _again_left: int = 0
## The hazard is a platform overrun (overran()).
var _overrun: bool = false
## A planning copy (plan_copy) shares its segments with the real track, so it
## never renumbers them, and has no trains unless it runs a test again
## for test_record().
var _plan: bool = false
## A planning copy that keeps guess()'s memo, as the track itself does: set
## on a copy that never changes after (TrackFinisher's copy with pieces
## taken off), which a closing search asks again and again; refresh()
## forgets the memo. Every other
## planning copy walks afresh each time: it has no version of its own to
## tell a change by.
var guess_memo: bool = false
## guess()'s memo of its walk until the train's front reaches the front end,
## which every guess on the same track shares: what the walk depends on, and
## the front and the speed squared there (0 when the train stopped first).
var _guess_key: PackedFloat64Array = PackedFloat64Array()
var _guess_front: float = 0.0
var _guess_v2: float = 0.0
## Where the remembered run stopped, when it did (see guess()'s stall_at).
var _guess_stall: int = -1
## Per segment, filled by _segment_flags() the first time a moving train
## needs them and cleared by refresh(), which every change to segments calls:
## 1 on a splash pool piece (_on_pool), and 1 where the piece is straight
## (TrackSegment.straight), so _drive_target can skip it.
var _pool: PackedByteArray = PackedByteArray()
var _straight: PackedByteArray = PackedByteArray()
## The same: 1 on an overbanked turn, which the lap counts as upright
## (_lap_up).
var _overbank: PackedByteArray = PackedByteArray()
## True when any piece is a splash pool, filled with _pool.
var _any_pool: bool = false
## What every substep of a tick asks, worked out once at the start of step()
## and read only by its substeps (_move, _measure): a shuttle, a powered
## drive, a current, the type's top speed, cars that swing out, and boats
## whose splash the lap counts.
var _tk_shuttle: bool = false
var _tk_powered: bool = false
var _tk_current: bool = false
var _tk_top: float = 1000.0
var _tk_swing: bool = false
var _tk_pool: bool = false


# Building --------------------------------------------------------------------

## A new track with only its station. tiles is the platform length.
func setup(ride_def: RideDef, tile: Vector2i, z: int, dir: int, tiles: int) -> void:
	def = ride_def
	operation = "shuttle" if modes() == PackedStringArray(["shuttle"]) else "circuit"
	shuttle_done = false
	station_tile = tile
	station_z = z
	station_dir = posmod(dir, 4)
	station_length = clampi(tiles, TrackCatalog.MIN_STATION, TrackCatalog.MAX_STATION)
	var t: Dictionary = def.track if def != null else {}
	cars = clampi(_num(t, "cars_default", 6), maxi(1, _num(t, "cars_min", 1)), maxi(1, _num(t, "cars_max", 8)))
	train_count = clampi(_num(t, "trains_default", 1), 1, maxi(1, _num(t, "trains_max", 1)))
	lift_speed = 0.5 * (_numf(t, "lift_min", 4.5) + _numf(t, "lift_max", 4.5))
	# The type's launch_default, else the middle of its launch range.
	var launch_low: float = _numf(t, "launch_min", 0.0)
	var launch_high: float = maxf(launch_low, _numf(t, "launch_max", 0.0))
	launch_speed = clampf(_numf(t, "launch_default", 0.5 * (launch_low + launch_high)), launch_low, launch_high)
	launch_push = clampf(_numf(t, "launch_push", LAUNCH_PUSH), LAUNCH_PUSH_MIN, LAUNCH_PUSH_MAX)
	line = t.get("line", false) == true
	race = ride_def != null and ride_def.mode == "race"
	engine_length = clampf(_numf(t, "engine_length", 0.0), 0.0, 10.0)
	drive = str(t.get("drive", ""))
	if not ["", "powered", "current"].has(drive):
		drive = ""
	drive_speed = 0.5 * (_numf(t, "drive_min", 0.0) + _numf(t, "drive_max", 0.0)) if drive != "" else 0.0
	spacing = maxf(0.0, _numf(t, "spacing", 0.0))
	curve_g = maxf(0.0, _numf(t, "curve_g", 0.0))
	var station: TrackSegment = TrackSegment.make(TrackCatalog.station(station_length), station_tile, station_dir, station_z + rail_raise(), false, clearance_above(), clearance_below(), hangs())
	station.flags = TrackSegment.FLAG_STATION
	segments = [station]
	front_count = 0
	back_count = 0
	loose_count = 0
	_tested = null
	_tested_version = -1
	_loaded_version = -1
	_changed_since_test = false
	_fail_reach = 0.0
	_again = null
	_again_key = PackedFloat64Array()
	_again_done = false
	refresh()


func clearance_above() -> float:
	var c: Variant = def.track.get("clearances") if def != null else null
	if c is Dictionary:
		return clampf(_numf(c as Dictionary, "above", 3.0), 0.0, 16.0)
	return 3.0


func clearance_below() -> float:
	var c: Variant = def.track.get("clearances") if def != null else null
	if c is Dictionary:
		return clampf(_numf(c as Dictionary, "below", 1.0), 0.0, 16.0)
	return 1.0


## True for a type whose riders hang under the rail (def.track "hang"):
## inverted, suspended and flying trains. Their clearance below the rail is
## the riders, so the ground must stay under it (TrackSegment.boxes_for).
func hangs() -> bool:
	return def != null and def.track.get("hang", false) == true


## True for a type whose cars swing out on the turns (def.track "swing").
## Riders then feel the turns in the seat, not sideways (_rider_g).
func swings() -> bool:
	return def != null and def.track.get("swing", false) == true


## How far above its platform a station's rail is, in whole meters: the
## riders' height for a type that hangs, so they board from the platform, and
## 0 for any other. station_z is the platform's height.
func rail_raise() -> int:
	return ceili(clearance_below() - 0.01) if hangs() else 0


## The open end where the next piece goes: {"tile", "dir", "z", "slope",
## "bank"}, seen walking away from the track. A catalog piece fits when its
## entry slope and bank match. At the back end the piece is placed reversed.
func end_state(at_front: bool) -> Dictionary:
	if at_front:
		var s: TrackSegment = segments[front_count]
		return {"tile": s.tile_out, "dir": s.dir_out, "z": s.z_out, "slope": s.slope_out, "bank": s.bank_out}
	var b: TrackSegment = segments[front_count + 1] if back_count > 0 else segments[0]
	return {"tile": b.tile_in - World.DIRS[b.dir_in], "dir": (b.dir_in + 2) % 4, "z": b.z_in, "slope": -b.slope_in, "bank": -b.bank_in}


func fits(p: TrackPiece, at_front: bool) -> bool:
	var e: Dictionary = end_state(at_front)
	# The trapdoor is built forward only, so it tips the way trains run.
	return p != null and p.slope_in == int(e["slope"]) and p.bank_in == int(e["bank"]) and (at_front or p.family != "tilt")


## The segment a piece would make at an end. Not added.
func make_segment(p: TrackPiece, at_front: bool) -> TrackSegment:
	var e: Dictionary = end_state(at_front)
	var seg: TrackSegment = TrackSegment.make(p, e["tile"], int(e["dir"]), int(e["z"]), not at_front, clearance_above(), clearance_below(), hangs())
	if p.family == "platform":
		seg.flags |= TrackSegment.FLAG_STATION
	return seg


## now false: the caller adds more and calls refresh() after the last (a
## planning copy's batch).
func add_segment(seg: TrackSegment, at_front: bool, now: bool = true) -> void:
	segments.insert(front_count + 1, seg)
	if at_front:
		front_count += 1
	else:
		back_count += 1
	if now:
		refresh()


## The newest piece at an end, or null when there is none.
func last_segment(at_front: bool) -> TrackSegment:
	if at_front:
		return segments[front_count] if front_count > 0 else null
	return segments[front_count + 1] if back_count > 0 else null


## Index in segments of the newest piece at an end, or -1.
func last_index(at_front: bool) -> int:
	if at_front:
		return front_count if front_count > 0 else -1
	return front_count + 1 if back_count > 0 else -1


## At the back of a track with a gap this takes the first piece of the loose
## stretch. gap > 0 takes away the piece that joined a gap of that many loose
## pieces (the undo of building it, TrackArea): they are a loose stretch
## beyond the gap again. now false: the caller refreshes later (a planning
## copy that tries pieces, TrackLeads).
func remove_last(at_front: bool, gap: int = 0, now: bool = true) -> TrackSegment:
	if gap > 0 and at_front and loose_count == 0 and gap < front_count:
		front_count -= gap
		back_count += gap
		loose_count = gap
	var i: int = last_index(at_front)
	if i < 0:
		return null
	shuttle_done = false
	var seg: TrackSegment = segments[i]
	segments.remove_at(i)
	if at_front:
		front_count -= 1
	else:
		back_count -= 1
		loose_count = maxi(0, loose_count - 1)
	if now:
		refresh()
	return seg


## The piece a loose piece goes right before: the first of the loose
## stretch, else the newest back piece, else the station.
func loose_next() -> TrackSegment:
	return segments[front_count + 1] if back_count > 0 else segments[0]


## True when a piece built forward fits right before loose_next(): its end
## meets that piece's start in slope and bank.
func fits_loose(p: TrackPiece) -> bool:
	var b: TrackSegment = loose_next()
	return p != null and p.slope_out == b.slope_in and p.bank_out == b.bank_in


## The segment a piece would make right before loose_next(), built forward:
## placed so its end meets that piece's start. Not added.
func make_loose(p: TrackPiece) -> TrackSegment:
	var b: TrackSegment = loose_next()
	var d: int = posmod(b.dir_in - p.turn, 4)
	var fwd: Vector2i = World.DIRS[d]
	var right: Vector2i = World.DIRS[(d + 1) % 4]
	var tile: Vector2i = b.tile_in - fwd * p.next_tile.x - right * p.next_tile.y
	var seg: TrackSegment = TrackSegment.make(p, tile, d, b.z_in - p.rise, false, clearance_above(), clearance_below(), hangs())
	if p.family == "platform":
		seg.flags |= TrackSegment.FLAG_STATION
	return seg


## Puts a piece back right before the loose stretch: an undo, or a load.
func add_loose(seg: TrackSegment, now: bool = true) -> void:
	segments.insert(front_count + 1, seg)
	back_count += 1
	loose_count += 1
	if now:
		refresh()


## True when the track is open with built track on both sides of the
## opening: the front end has a loose stretch or back pieces to join (UX
## 4.18). By the shape alone, so a track built at both ends and not joined
## has one too. Test and Open say so ("track_gap"). A track built only
## backward from the station has its opening at the station's front end,
## with nothing built past it, so the player sees no gap: that one is only
## not finished. Never a shuttle or a line, which are open by design.
func has_gap() -> bool:
	if _closed or line or shuttle():
		return false
	return loose_count > 0 or (front_count > 0 and back_count > 0)


## Why pieces i to j (indices in ride order, both in) can not be cut out
## together (UX 4.18), or "". "station": a station piece is never in a span.
## On a closed circuit the pieces before the span stay at the front, so they
## must all be built forward: a span inside track built backward from the
## station reaches its end, the newest back piece ("built_backward"). On an
## open track the span runs to an open end: the front end, or the far one
## (the newest back piece, or the loose stretch's first piece), else
## "open_end". Pure.
func cut_refusal(i: int, j: int) -> String:
	if i < 1 or j < i or j >= segments.size():
		return "bad_value"
	for k: int in range(i, j + 1):
		if segments[k].flags & TrackSegment.FLAG_STATION != 0:
			return "station"
	if _closed and not line and not shuttle():
		return "built_backward" if i > front_count + 1 else ""
	if j == front_count or (i == front_count + 1 and not line):
		return ""
	return "built_backward" if i > front_count + loose_count else "open_end"


## Takes pieces i to j out (cut_refusal(i, j) is ""). The rest stays where it
## stands: the pieces past the span that were built forward are the loose
## stretch beyond the gap. Returns the pieces taken out, in ride order. now
## false: the caller changes more and calls refresh() after the last (a
## planning copy's batch).
func cut(i: int, j: int, now: bool = true) -> Array[TrackSegment]:
	var out: Array[TrackSegment] = []
	for k: int in range(i, j + 1):
		out.append(segments[k])
	var loose: int = maxi(0, front_count + loose_count - j)
	var after: int = segments.size() - 1 - j
	for k: int in range(j, i - 1, -1):
		segments.remove_at(k)
	front_count = i - 1
	back_count = after
	loose_count = loose
	shuttle_done = false
	if now:
		refresh()
	return out


## Call after any change to the pieces or their flags.
func refresh() -> void:
	if not _plan:
		version += 1
		# A change: the next test runs with the lift's drive.
		lift_drive = true
	# guess()'s memo is stale: a planning copy has no version to tell the
	# change by.
	_guess_key = PackedFloat64Array()
	_starts = PackedFloat64Array()
	_starts.resize(segments.size() + 1)
	var at: float = 0.0
	_top = -1.0e9
	_bottom = 1.0e9
	_pool = PackedByteArray()
	_straight = PackedByteArray()
	_overbank = PackedByteArray()
	for i: int in segments.size():
		var s: TrackSegment = segments[i]
		if not _plan:
			s.id = i
		_starts[i] = at
		at += s.length
		_top = maxf(_top, s.top)
		_bottom = minf(_bottom, s.bottom)
	_starts[segments.size()] = at
	_total = at
	_line_len = at
	_closed = false
	if line:
		# A line is done when its last piece out is a platform, the far
		# station. Its loop runs out and back round both wheels.
		_closed = back_count == 0 and front_count >= 1 and segments[front_count].flags & TrackSegment.FLAG_STATION != 0
		if _closed:
			_total = 2.0 * at + TAU * CABLE_R
	elif segments.size() > 1:
		_closed = ends_meet()
		if shuttle():
			# Open at both ends: complete once the player says it is done.
			_closed = shuttle_done and not _closed and shuttle_shape() == ""
		elif _closed and loose_count > 0 and not _plan:
			# The gap is joined: the loose stretch is part of the front now,
			# as if built on from it. A planning copy keeps it apart, as it
			# keeps back pieces, so a closing search judges a way the same.
			front_count += loose_count
			back_count -= loose_count
			loose_count = 0
	_tyre_end = _starts[1] if segments.size() > 1 else 0.0
	if drive == "" and not line and not race:
		for i: int in range(1, segments.size()):
			if (i > front_count and not _closed) or segments[i].flags != 0 or not level_piece(TrackCatalog.piece(segments[i].piece)):
				break
			_tyre_end = _starts[i + 1]
	_tilt_seg = -1
	for i: int in range(1, segments.size()):
		var tp: TrackPiece = TrackCatalog.piece(segments[i].piece)
		if tp != null and tp.family == "tilt":
			_tilt_seg = i
			break
	_find_stops()
	_find_holds()
	_find_carry()
	_cable_v = PackedFloat32Array()
	if _plan:
		return
	if _closed:
		train_count = clampi(train_count, 1, max_trains())
	reset_trains()


## After cut(i, j, false) in a planning copy's batch, when a build at the
## front end comes next: what that build's check reads, whether the ends
## meet and the highest and lowest rail, and nothing more. The build then
## refreshes the copy fully (TrackArea._plan_step). For a track that is no
## line and no shuttle.
func refresh_ends() -> void:
	_top = -1.0e9
	_bottom = 1.0e9
	for s: TrackSegment in segments:
		_top = maxf(_top, s.top)
		_bottom = minf(_bottom, s.bottom)
	_closed = ends_meet()


## True when the open front end meets the start of the back end (or the
## station) in tile, direction, height, slope and bank: for a track that is
## no line and no shuttle, closed, as refresh() finds it. From the pieces
## and the counts alone, so a planning copy's batch that refreshes once at
## its end can ask it after each piece. Pure.
func ends_meet() -> bool:
	if segments.size() < 2:
		return false
	var e: Dictionary = end_state(true)
	var b: TrackSegment = segments[front_count + 1] if back_count > 0 else segments[0]
	return e["tile"] == b.tile_in and int(e["dir"]) == b.dir_in and int(e["z"]) == b.z_in and int(e["slope"]) == b.slope_in and int(e["bank"]) == b.bank_in


## A copy to try pieces on (a batch check, the closing search). It shares the
## segments, which nobody changes, and leaves the real track as it is.
func plan_copy() -> TrackRide:
	var c: TrackRide = TrackRide.new()
	c._plan = true
	c.def = def
	c.station_tile = station_tile
	c.station_z = station_z
	c.station_dir = station_dir
	c.station_length = station_length
	c.train_count = train_count
	c.cars = cars
	c.lift_speed = lift_speed
	c.lift_drive = lift_drive
	c.launch_speed = launch_speed
	c.launch_push = launch_push
	c.line = line
	c.race = race
	c.engine_length = engine_length
	c.drive = drive
	c.drive_speed = drive_speed
	c.spacing = spacing
	c.curve_g = curve_g
	c.segments = segments.duplicate()
	c.front_count = front_count
	c.back_count = back_count
	c.loose_count = loose_count
	c.operation = operation
	c.shuttle_done = shuttle_done
	c.refresh()
	return c


## True when adding this segment at an end would close the circuit.
func closes_with(seg: TrackSegment, at_front: bool) -> bool:
	if at_front:
		var b: TrackSegment = segments[front_count + 1] if back_count > 0 else segments[0]
		return seg.tile_out == b.tile_in and seg.dir_out == b.dir_in and seg.z_out == b.z_in and seg.slope_out == b.slope_in and seg.bank_out == b.bank_in
	var e: Dictionary = end_state(true)
	return e["tile"] == seg.tile_in and int(e["dir"]) == seg.dir_in and int(e["z"]) == seg.z_in and int(e["slope"]) == seg.slope_in and int(e["bank"]) == seg.bank_in


## Where the build point stands at an end, in world meters.
func end_position(at_front: bool) -> Vector3:
	if at_front:
		var s: TrackSegment = segments[front_count]
		return s.frame_at(s.length).origin
	var b: TrackSegment = segments[front_count + 1] if back_count > 0 else segments[0]
	return b.frame_at(0.0).origin


func is_circuit_complete() -> bool:
	return _closed


## Highest and lowest rail point in world meters.
func top() -> float:
	return _top


func bottom() -> float:
	return _bottom


## Block boundaries (DESIGN 10.6): the station, each lift top and each block
## brake run.
func block_count() -> int:
	return _hold_at.size() if _closed else 1


## The places a train may stand between laps: the station first, then the
## block boundaries a whole train fits behind, in circuit order, as indices
## into the hold points. A boundary counts when a train standing at it is
## clear of the counted place ahead: the next counted boundary, or the train
## in the station across the end of the circuit. The first one counted must
## also be a train's length past the platform's end, and LEAVE_SLACK more:
## a train leaving the station runs past every boundary (a launch's aside)
## until its last car is off the platform (_move), so one nearer is no place
## to wait, and a train standing past it would be run into. Walked back from
## the station, so the places nearest it count first; that keeps the most
## places. Longer trains need more room, so a boundary may count with short
## trains and not with long ones. max_trains() and reset_trains() both use
## this. Pure.
func clear_holds() -> PackedInt32Array:
	var kept: PackedInt32Array = PackedInt32Array([0])
	if not _closed or _hold_at.size() <= 1 or _total <= 0.0:
		return kept
	# A millimeter of slack, so marks exactly a train's length apart count
	# (the trains touch and do not meet: _check_meet allows a centimeter).
	var room: float = train_length() - 0.001
	var ahead: float = _hold_at[0] + _total
	var leave: float = segments[0].length + LEAVE_SLACK
	var back: PackedInt32Array = PackedInt32Array()
	for h: int in range(_hold_at.size() - 1, 0, -1):
		var at: float = _hold_at[h]
		# A launch holds a train still leaving; it need only be clear of the
		# station's train, which its waiting train always is.
		var after: float = _hold_at[0] if _hold_kind[h] == HOLD_LAUNCH else leave
		if at - after >= room and ahead - at >= room:
			back.append(h)
			ahead = at
	for i: int in range(back.size() - 1, -1, -1):
		kept.append(back[i])
	return kept


## The block boundaries that count as places for a train (clear_holds),
## the station included. Fewer than block_count() when some are closer
## together than a train is long. Pure.
func clear_blocks() -> int:
	return clear_holds().size() if _closed else 1


## The most trains the type allows, whatever the track.
func type_trains_max() -> int:
	return maxi(1, _num(def.track, "trains_max", 1)) if def != null else 1


func max_trains() -> int:
	if shuttle():
		return 1
	var type_max: int = type_trains_max()
	if spacing > 0.0:
		# As many as the type allows that fit around the track with their gaps.
		var room: int = floori(_total / (train_length() + spacing)) if _closed else 1
		if race and _closed:
			# The race grid must fit between the station and the end of the
			# loop, a meter short of it (grid_point).
			room = mini(room, floori((_total - 1.0 - stop_point() - GRID_MARGIN) / (train_length() + spacing)) + 1)
		return clampi(room, 1, type_max)
	# One place stays free, so a train always has a block to move into.
	return clampi(clear_blocks() - 1, 1, type_max)


## The largest train count allowed with trains of n cars, on the track as it
## is now: what the trains control may offer for that car count. Longer
## trains need more room between them, and a launch shorter than the train
## is no longer a place to wait. With the track's own car count it is
## max_trains(). Pure.
func max_trains_with(n: int) -> int:
	if n == cars:
		return max_trains()
	var c: TrackRide = plan_copy()
	c.cars = n
	c.refresh()
	return c.max_trains()


## The most trains the block boundaries would make room for with trains of
## n cars if none were too near the next: block_count() - 1, up to the
## type's most. More than max_trains_with(n) when some boundaries are closer
## together than such a train is long (clear_holds): the reason the trains
## control gives then says so. Pure.
func block_trains_with(n: int) -> int:
	var c: TrackRide = self
	if n != cars:
		c = plan_copy()
		c.cars = n
		c.refresh()
	if c.shuttle() or c.spacing > 0.0:
		return c.max_trains()
	return clampi(c.block_count() - 1, 1, c.type_trains_max())


## The largest train count allowed if the piece at index had these flags
## instead: for a modifier change on a closed track (a block brake taken off
## or put back). Pure.
func max_trains_if(index: int, new_flags: int) -> int:
	if index < 1 or index >= segments.size() or segments[index].flags == new_flags:
		return max_trains()
	var c: TrackRide = plan_copy()
	var twin: TrackSegment = segments[index].copy()
	twin.flags = new_flags
	c.segments[index] = twin
	c.refresh()
	return c.max_trains()


## The block brakes' drive tyres (_carry_at): the level track after each run
## of block brake pieces, on a closed circuit or along the open track's
## front, for a coaster pulled by gravity alone.
func _find_carry() -> void:
	_carry_at = PackedFloat64Array()
	_carry_end = PackedFloat64Array()
	_carry_v = PackedFloat64Array()
	_carry_lift = PackedByteArray()
	if drive != "" or line or race or shuttle():
		return
	var last: int = segments.size() - 1 if _closed else front_count
	var i: int = 1
	while i <= last:
		if segments[i].flags & TrackSegment.FLAG_BLOCK == 0:
			i += 1
			continue
		var j: int = i
		while j < last and segments[j + 1].flags & TrackSegment.FLAG_BLOCK != 0:
			j += 1
		var k: int = j + 1
		while k <= last and segments[k].flags & ~(TrackSegment.FLAG_PHOTO | TrackSegment.FLAG_BRAKE) == 0 and level_piece(TrackCatalog.piece(segments[k].piece)):
			k += 1
		if k > j + 1:
			_carry_at.append(_starts[j + 1])
			_carry_end.append(_starts[k])
			_carry_v.append(minf(CARRY_MAX, _brake_from(i, j, TrackSegment.FLAG_BLOCK, BLOCK_RELEASE)))
			_carry_lift.append(0)
		i = j + 1
	_find_lift_carry(last)


## The lift's drive (DESIGN 9.14): after each run of chain pieces the train
## is driven on at the lift's speed, as the chain drives it, over every piece
## that climbs or runs level, curved and banked ones too, up to where the
## track really goes down: the highest point of the first piece that goes
## down. A dip of at most LIFT_DIP_MAX after which the track climbs higher
## than the train gets by itself is not that place, and the drive goes on
## through it to the next top (_dip_climb). It ends at a piece with a
## modifier (the photo is fine) or one that turns over, and never reaches
## the station. Like the block brakes' tyres it pushes while the train's rear
## is on its stretch, so a train is pushed until all of it is over the top,
## and it never slows a train or pushes one rolling back. The chain's own end
## stays the block boundary. Worked out from the pieces alone, so tracks
## built before have it too. last: the last piece it may reach.
func _find_lift_carry(last: int) -> void:
	if lift_speed <= 0.0 or not lift_drive:
		return
	var i: int = 1
	while i <= last:
		if segments[i].flags & TrackSegment.FLAG_LIFT == 0:
			i += 1
			continue
		var j: int = i
		while j < last and segments[j + 1].flags & TrackSegment.FLAG_LIFT != 0:
			j += 1
		var to: float = _lift_reach(j + 1, last)
		if to > _starts[j + 1] + 0.001:
			_carry_at.append(_starts[j + 1])
			_carry_end.append(to)
			_carry_v.append(lift_speed)
			_carry_lift.append(1)
		i = j + 1


## Where the lift's drive that starts at piece k ends, in meters along the
## track (_find_lift_carry).
func _lift_reach(k: int, last: int) -> float:
	var at: int = k
	while at <= last and _lift_carries(at):
		var seg: TrackSegment = segments[at]
		if seg.slope_in >= 0 and seg.slope_out >= 0:
			at += 1
			continue
		var top_at: float = _starts[at] + _crest_on(seg)
		var next: int = _dip_climb(at, top_at, last)
		if next < 0:
			return top_at
		at = next
	return _starts[at]


## True when the lift's drive may go on over piece k: it has no modifier but
## the photo, does not turn over (TrackPiece.turns_over) and is not the
## trapdoor.
func _lift_carries(k: int) -> bool:
	var seg: TrackSegment = segments[k]
	if seg.flags & ~TrackSegment.FLAG_PHOTO != 0:
		return false
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	return p != null and not p.turns_over() and p.family != "tilt"


## The distance along a piece that goes down to its highest point: 0 unless
## it climbs first, as a camelback does.
func _crest_on(seg: TrackSegment) -> float:
	if seg.slope_in <= 0:
		return 0.0
	var best: float = 0.0
	var high: float = seg.height_at(0.0)
	var d: float = GUESS_STEP
	while d < seg.length:
		var y: float = seg.height_at(d)
		if y > high:
			high = y
			best = d
		d += GUESS_STEP
	return best


## The same on a catalog piece run forward, for guess()'s extra piece.
static func _piece_crest(p: TrackPiece) -> float:
	if p.slope_in <= 0:
		return 0.0
	var best: float = 0.0
	var high: float = p.height_at(0.0)
	var d: float = GUESS_STEP
	while d < p.length:
		var y: float = p.height_at(d)
		if y > high:
			high = y
			best = d
		d += GUESS_STEP
	return best


## A small dip after the top at top_at on piece k, the first piece that goes
## down after a lift (_lift_reach). When the track goes down no more than
## LIFT_DIP_MAX from that top, over pieces the drive may go on over, and
## then climbs higher than a train that left the top at the lift's speed
## gets by itself, LIFT_SPARE to spare, friction counted: the piece where
## that climb stops climbing, so the drive goes on to it. Else -1.
func _dip_climb(k: int, top_at: float, last: int) -> int:
	var seg: TrackSegment = segments[k]
	var h: float = seg.height_at(top_at - _starts[k])
	var low: float = seg.height_at(seg.length)
	var m: int = k + 1
	# The lowest point only falls on the way, so once it is too deep it
	# stays so: no need to walk the rest of a long flat run.
	if h - low > LIFT_DIP_MAX:
		return -1
	while m <= last and _lift_carries(m) and segments[m].slope_in <= 0 and segments[m].slope_out <= 0:
		low = minf(low, segments[m].bottom)
		if h - low > LIFT_DIP_MAX:
			return -1
		m += 1
	var climbed: bool = false
	var high: float = -1.0e9
	while m <= last and _lift_carries(m) and segments[m].slope_in >= 0 and segments[m].slope_out >= 0:
		high = maxf(high, segments[m].top)
		climbed = climbed or segments[m].slope_in > 0 or segments[m].slope_out > 0
		m += 1
	var to: float = _starts[m]
	if m <= last and _lift_carries(m) and segments[m].slope_in > 0:
		# It climbs, then goes down: its own top is the next top.
		var c: float = _crest_on(segments[m])
		high = maxf(high, segments[m].height_at(c))
		to = _starts[m] + c
		climbed = true
	if not climbed:
		return -1
	var spare2: float = lift_speed * lift_speed + 2.0 * GRAVITY * (h - high) - 2.0 * friction * (to - top_at)
	return m if spare2 < LIFT_SPARE * LIFT_SPARE else -1


## The block brake tyres' speed squared for a train whose rear is this far
## along the track, or 0 off their stretches (_carry_at).
func _carry2(rear: float) -> float:
	var best: float = 0.0
	for c: int in _carry_at.size():
		if rear >= _carry_at[c] and rear < _carry_end[c]:
			best = maxf(best, _carry_v[c] * _carry_v[c])
	return best


## The speed a block brake's drive tyres, or the lift's drive, keep a train
## at on level track built on from the open front end, in m/s, or 0: the
## front ends in a run of block brakes or of chain pieces, or on the stretch
## after one (_carry_at). For the closing search, which keeps it while its
## way stays level. Pure.
func end_carry() -> float:
	# Not while the lengths wait for a refresh (add_segment(..., false)).
	if _closed or front_count < 1 or front_count >= segments.size() or _starts.size() != segments.size() + 1 or drive != "" or line or race or shuttle():
		return 0.0
	var built: float = _starts[front_count + 1]
	for c: int in _carry_at.size():
		if _carry_end[c] >= built - 0.001:
			return _carry_v[c]
	if segments[front_count].flags & TrackSegment.FLAG_LIFT != 0:
		return maxf(lift_speed, 0.0)
	if segments[front_count].flags & TrackSegment.FLAG_BLOCK == 0:
		return 0.0
	var i: int = front_count
	while i > 1 and segments[i - 1].flags & TrackSegment.FLAG_BLOCK != 0:
		i -= 1
	return minf(CARRY_MAX, _brake_from(i, front_count, TrackSegment.FLAG_BLOCK, BLOCK_RELEASE))


## The speed the station's tyres keep a train at on level track built on
## from the open front end, in m/s: STATION_SPEED when they reach the open
## end (every piece from the platform to it is level, with no modifier, see
## _tyre_end), else 0. Pure.
func end_tyres() -> float:
	# Not while the lengths wait for a refresh (add_segment(..., false)).
	if _closed or front_count < 1 or front_count >= segments.size() or _starts.size() != segments.size() + 1 or drive != "" or line or race or shuttle():
		return 0.0
	return STATION_SPEED if _tyre_end >= _starts[front_count + 1] - 0.001 else 0.0


## The lift's speed when the lift's drive would go on over a piece built on
## from the open front end (_find_lift_carry): the front ends in a run of
## chain pieces, or on the drive's stretch after one. Else 0. Pure.
func end_lift_carry() -> float:
	# Not while the lengths wait for a refresh (add_segment(..., false)).
	if _closed or front_count < 1 or front_count >= segments.size() or _starts.size() != segments.size() + 1 or drive != "" or line or race or shuttle():
		return 0.0
	if segments[front_count].flags & TrackSegment.FLAG_LIFT != 0:
		return maxf(lift_speed, 0.0)
	var built: float = _starts[front_count + 1]
	for c: int in _carry_at.size():
		if _carry_lift[c] == 1 and _carry_end[c] >= built - 0.001:
			return _carry_v[c]
	return 0.0


## True when the lift's drive would push a train over all of piece p built
## on from the open front end with no modifier: end_lift_carry() is not 0,
## and p climbs or runs level and does not turn over. The builder keeps the
## Lift choice on over such a piece. Pure.
func lift_carries(p: TrackPiece) -> bool:
	if p == null or end_lift_carry() <= 0.0 or p.turns_over() or p.family == "tilt":
		return false
	return p.slope_in >= 0 and p.slope_out >= 0


## The pieces the lift's drive pushes trains over after the chain, in train
## order, a piece it reaches only part of (up to a camelback's top) too:
## where the view may draw the drive. Pure.
func lift_driven() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for c: int in _carry_at.size():
		if _carry_lift[c] == 0:
			continue
		var i: int = segment_at(_carry_at[c] + 0.001)
		while i < segments.size() and _starts[i] < _carry_end[c] - 0.001:
			out.append(i)
			i += 1
	return out


## Turns the lift's drive on (start_test): see lift_drive.
func drive_on() -> void:
	if lift_drive:
		return
	lift_drive = true
	_find_carry()


## Runs the track without the lift's drive, as before it: a test that
## passed in a save from before the drive (from_dict), and the tools that
## compare the two (tests/track/beginner_eval.gd). The next change or test
## turns it on again.
func drive_off() -> void:
	if not lift_drive:
		return
	lift_drive = false
	_find_carry()


## True when the lift's drive pushes trains from the start of piece i on.
func _lift_drives(i: int) -> bool:
	if i < 1 or i >= segments.size():
		return false
	for c: int in _carry_at.size():
		if _carry_lift[c] == 1 and _carry_at[c] <= _starts[i] + 0.001 and _carry_end[c] > _starts[i] + 0.001:
			return true
	return false


func _find_holds() -> void:
	_tilt_hold = -1
	_hold_at = PackedFloat64Array([stop_point()])
	_hold_from = PackedFloat64Array([0.0])
	_hold_kind = PackedInt32Array([HOLD_STATION])
	if not _closed or spacing > 0.0:
		return
	var n: int = segments.size()
	var i: int = 1
	while i < n:
		var f: int = segments[i].flags
		var kind: int = -1
		var flag: int = 0
		if f & TrackSegment.FLAG_LIFT != 0:
			kind = HOLD_LIFT
			flag = TrackSegment.FLAG_LIFT
		elif f & TrackSegment.FLAG_BLOCK != 0:
			kind = HOLD_BLOCK
			flag = TrackSegment.FLAG_BLOCK
		elif f & TrackSegment.FLAG_LAUNCH != 0:
			kind = HOLD_LAUNCH
			flag = TrackSegment.FLAG_LAUNCH
		if kind < 0 and i == _tilt_seg:
			# The trapdoor: the train stops with its front just short of the end.
			_hold_from.append(_starts[i])
			_hold_at.append(_starts[i + 1] - TILT_ROOM)
			_hold_kind.append(HOLD_TILT)
			_tilt_hold = _hold_at.size() - 1
			i += 1
			continue
		if kind < 0:
			i += 1
			continue
		var j: int = i
		while j + 1 < n and segments[j + 1].flags & flag != 0:
			j += 1
		if kind != HOLD_LAUNCH:
			_hold_from.append(_starts[i])
			_hold_at.append(_starts[j + 1] - (0.5 if kind == HOLD_BLOCK else 0.0))
			_hold_kind.append(kind)
		elif _starts[j + 1] - _starts[i] >= train_length():
			# The train waits with its last car at the launch's start.
			_hold_from.append(_starts[i])
			_hold_at.append(_starts[i] + train_length())
			_hold_kind.append(kind)
		i = j + 1


## Where a train's front stops in the station.
func stop_point() -> float:
	return maxf(0.5, (segments[0].length if not segments.is_empty() else 0.0) - STOP_MARGIN)


## Platform pieces in a row make one more station. Across the open ends of a
## track still being built two runs stay apart, as they are on the ground.
func _find_stops() -> void:
	_stop_first = PackedInt32Array()
	_stop_last = PackedInt32Array()
	_stop_at = PackedFloat64Array()
	var n: int = segments.size()
	var i: int = 1
	while i < n:
		if segments[i].flags & TrackSegment.FLAG_STATION == 0:
			i += 1
			continue
		var j: int = i
		while j + 1 < n and (j != front_count or _closed) and segments[j + 1].flags & TrackSegment.FLAG_STATION != 0:
			j += 1
		_stop_first.append(i)
		_stop_last.append(j)
		_stop_at.append(maxf(_starts[i] + 0.5, _starts[j + 1] - STOP_MARGIN))
		i = j + 1


## Stations on the track: the first piece, then each run of platform pieces
## in order along the loop (DESIGN 9.5, 10.8).
func station_count() -> int:
	return 1 + _stop_first.size()


## Tiles of station s, beside which its gates stand.
func station_tiles(s: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if s <= 0:
		for i: int in station_length:
			out.append(station_tile + World.DIRS[station_dir] * i)
	elif s <= _stop_first.size():
		for i: int in range(_stop_first[s - 1], _stop_last[s - 1] + 1):
			out.append(segments[i].tile_in)
	return out


## Ground height at station s's platform, where its gates stand.
func station_ground(s: int) -> int:
	if s <= 0 or s > _stop_first.size():
		return station_z
	return segments[_stop_first[s - 1]].z_in - rail_raise()


## The first platform stop at or ahead of a front distance, or -1.
func _next_stop(front: float) -> int:
	for s: int in _stop_at.size():
		if _stop_at[s] >= front - 0.001:
			return s
	return -1


# Trains ----------------------------------------------------------------------

## Puts the trains back in the station, empty and still. With more than one
## train, the others wait at the block boundaries before the station, one at
## each place max_trains() counts (clear_holds), nearest the station first,
## so no two stand closer than a train's length.
func reset_trains() -> void:
	trains.clear()
	var count: int = clampi(train_count, 1, max_trains())
	var places: PackedInt32Array = clear_holds()
	for k: int in count:
		var tr: TrackTrain = TrackTrain.new()
		if k == 0:
			tr.front = stop_point()
			tr.phase = TrackTrain.Phase.STATION
		elif spacing > 0.0:
			# Lined up behind the station, each with its gap. One already on
			# the platform moves up to the stop when the one ahead leaves.
			tr.front = fposmod(stop_point() - float(k) * (train_length() + spacing), maxf(_total, 0.001))
			tr.phase = TrackTrain.Phase.ARRIVE if tr.front < segments[0].length else TrackTrain.Phase.RUN
		else:
			# max_trains() leaves the first place after the station free.
			tr.front = _hold_at[places[maxi(1, places.size() - k)]]
			tr.phase = TrackTrain.Phase.RUN
		tr.prev_front = tr.front
		trains.append(tr)
	cable_running = false
	cable_speed = 0.0
	if cable():
		_place_chairs()
	# hazard_segment stays: after a failed test the card shows that piece and
	# offers its fix (TrackArea.lift_climb).
	hazard = Hazard.NONE
	_overrun = false
	_off_end = false
	held = false
	tilt_phase = TILT_FLAT
	tilt_ticks = 0
	tilt_train = -1
	# A brake fault still waiting goes on waiting; the train it let through
	# is gone.
	fault_train = -1
	fault_seg = -1
	fault_into = false
	hard_stop_g = 0.0
	hard_stop_seg = -1
	race_finished = 0
	if test_state == TestState.RUNNING:
		test_state = TestState.NONE
	_lap = TrackLap.new()
	_test_time = 0.0


## Starts a measured lap with empty trains. Watch test_state.
func start_test() -> void:
	drive_on()
	measurements = null
	excitement = -1
	intensity = -1
	nausea = -1
	why = PackedStringArray()
	hazard = Hazard.NONE
	_overrun = false
	_off_end = false
	fail_hazard = Hazard.NONE
	fail_overrun = false
	fail_off_end = false
	_test_time = 0.0
	_tested = null
	_changed_since_test = false
	_loaded_version = -1
	_fail_reach = 0.0
	for tr: TrackTrain in trains:
		tr.laps = 0
	if not _closed or trains.is_empty():
		test_state = TestState.FAILED
		return
	test_state = TestState.RUNNING


func can_dispatch(train: int) -> bool:
	if train < 0 or train >= trains.size() or not _closed or held or hazard != Hazard.NONE:
		return false
	var tr: TrackTrain = trains[train]
	if tr.phase != TrackTrain.Phase.STATION or tr.frozen:
		return false
	return _gap_ahead(train) >= spacing if spacing > 0.0 else _block_free(0, train)


## Meters from a train's front to the back of the nearest train ahead, or a
## very large number when it runs alone.
func _gap_ahead(k: int) -> float:
	var best: float = 1.0e9
	if _total <= 0.0:
		return best
	var len: float = train_length()
	var front: float = trains[k].front
	for j: int in trains.size():
		if j != k:
			best = minf(best, fposmod(trains[j].front - len - front, _total))
	return best


func dispatch(train: int) -> void:
	if not can_dispatch(train):
		return
	var tr: TrackTrain = trains[train]
	tr.phase = TrackTrain.Phase.DEPART
	tr.stall = 0.0
	# From a platform the train goes on with the lap it is on.
	if tr.stop != 0:
		return
	tr.dispatched = true
	tr.lap_time = 0.0
	if shuttle():
		tr.pass_no = 1


## Train index standing in the first station ready to load, or -1.
func train_in_station() -> int:
	for k: int in trains.size():
		if trains[k].phase == TrackTrain.Phase.STATION and trains[k].stop == 0:
			return k
	return -1


## The station a train stands at (0 the first, then the platforms in order),
## or -1 while it is not standing at one.
func train_station(train: int) -> int:
	if train < 0 or train >= trains.size():
		return -1
	var tr: TrackTrain = trains[train]
	if cable():
		return -1 if tr.frozen else _cable_station(tr.front - 0.5 * train_length())
	return tr.stop if tr.phase == TrackTrain.Phase.STATION and not tr.frozen else -1


## True for a finished chairlift line: its chairs hang on a moving cable,
## pass through the stations slowly instead of stopping, and riders get on
## and off on the way (train_station() names the station a chair is in).
# Shuttle runs (twin_spike, DESIGN 9.5) -------------------------------------------

## The ways the type can run, from its field "modes": "circuit" and
## "shuttle". ["circuit"] when the type does not say. Pure.
func modes() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var listed: Variant = def.track.get("modes") if def != null else null
	if listed is Array:
		for m: Variant in listed:
			if (m == "circuit" or m == "shuttle") and not out.has(str(m)):
				out.append(str(m))
	if out.is_empty():
		out.append("circuit")
	return out


## True when the trains run out and back. Pure.
func shuttle() -> bool:
	return operation == "shuttle"


## Why this open track cannot run as a shuttle yet, or "": the first thing
## missing, in the order a player builds one (the front first), so the
## builder can say the next step. Each end must climb steeply away from the
## station at its far end (slope 2 or more on its last piece).
##   "shuttle_no_front": no piece in front of the station.
##   "shuttle_front_climb": the front does not end in a steep climb.
##   "shuttle_no_back": no piece behind the station.
##   "shuttle_closed": the two ends meet as a circuit.
##   "shuttle_back_climb": the back does not end in a steep climb.
##   "no_launch": no launch piece anywhere.
## Pure.
func shuttle_shape() -> String:
	if front_count < 1:
		return "shuttle_no_front"
	var front_up: bool = segments[front_count].slope_out >= 2
	if back_count < 1:
		return "shuttle_no_back" if front_up else "shuttle_front_climb"
	var e: Dictionary = end_state(true)
	var b: TrackSegment = segments[front_count + 1]
	if e["tile"] == b.tile_in and int(e["dir"]) == b.dir_in and int(e["z"]) == b.z_in:
		return "shuttle_closed"
	if not front_up:
		return "shuttle_front_climb"
	if b.slope_in > -2:
		return "shuttle_back_climb"
	for seg: TrackSegment in segments:
		if seg.flags & TrackSegment.FLAG_LAUNCH != 0:
			return ""
	return "no_launch"


## Where the two ends of a shuttle track meet in ride order: the far end of
## the front pieces, which is also the far end of the back ones. A train may
## never reach across it. Pure.
func shuttle_gap() -> float:
	return segment_start(front_count + 1) if shuttle() and front_count + 1 < segments.size() else -1.0


# Track effects (FEATURES F20) ---------------------------------------------------

## The pieces with a track effect. Pure.
func fx_count() -> int:
	var n: int = 0
	for s: TrackSegment in segments:
		if s.fx != TrackSegment.FX_NONE:
			n += 1
	return n


## B_effects in hundredths: the sum of the effects' values (FX_BONUS),
## at most FX_BONUS_MAX. It goes into the bonus before the cap. Pure.
func fx_bonus() -> int:
	var sum: int = 0
	for s: TrackSegment in segments:
		sum += FX_BONUS[s.fx] if s.fx >= 0 and s.fx < FX_BONUS.size() else 0
	return mini(sum, FX_BONUS_MAX)


## The effects' running cost in cents a month (FX_RUN). Pure.
func fx_running_cost() -> int:
	var sum: int = 0
	for s: TrackSegment in segments:
		sum += FX_RUN[s.fx] if s.fx >= 0 and s.fx < FX_RUN.size() else 0
	return sum


## The tiles under light tunnel pieces, each once, in ride order: they count
## as tunnel tiles for B_tunnel (RATINGS 9.3), once even where the piece is
## under the ground too. Pure.
func fx_ring_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for s: TrackSegment in segments:
		if s.fx != TrackSegment.FX_RINGS:
			continue
		for box: Array in s.boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not out.has(tile):
				out.append(tile)
	return out


## True when some piece has an effect of this kind (FX_JETS for the
## riders' splash at the exit). Pure.
func has_fx(kind: int) -> bool:
	for s: TrackSegment in segments:
		if s.fx == kind:
			return true
	return false


## The kinds by the names the type field "fx" uses, in TrackSegment.FX_*
## order.
const FX_NAMES: PackedStringArray = ["", "jets", "fog", "confetti", "rings", "sound"]


## True when the ride's type may have effects of this kind: the type field
## "fx" lists the kinds by name (FX_NAMES); a type without it may have all
## five when it is a coaster and none otherwise. Pure.
func fx_allowed(kind: int) -> bool:
	if def == null or kind <= TrackSegment.FX_NONE or kind >= FX_NAMES.size():
		return false
	var listed: Variant = def.track.get("fx")
	if listed is Array:
		return (listed as Array).has(FX_NAMES[kind])
	return def.category == "coaster"


## Why a piece of this shape cannot take an effect of this kind, or "":
## "fx_station" on a station platform, "fx_straight_only" for a light tunnel
## on anything but a straight piece, flat or gently sloped. Pure.
static func fx_shape_refusal(p: TrackPiece, kind: int) -> String:
	if p == null or p.family == "platform":
		return "fx_station"
	if kind == TrackSegment.FX_RINGS:
		if (p.family != "straight" and p.family != "gentle_slope") or p.turn != 0 or p.next_tile.y != 0 \
				or p.element != "" or absi(p.slope_in) > 1 or absi(p.slope_out) > 1:
			return "fx_straight_only"
	return ""


## Per kind (TrackSegment.FX_*): the price in cents, the running cost in
## cents a month, and the value in hundredths for B_effects (FEATURES F20).
const FX_COST: PackedInt32Array = [0, 40000, 35000, 30000, 50000, 15000]
const FX_RUN: PackedInt32Array = [0, 500, 500, 500, 800, 200]
const FX_BONUS: PackedInt32Array = [0, 6, 6, 6, 6, 3]
## At most this many effects on a ride, and B_effects at most this.
const FX_MAX: int = 4
const FX_BONUS_MAX: int = 24


func cable() -> bool:
	return line and _closed


## The station beside the point w of a chairlift's loop (0 the first, then
## the far one), or -1. A chair passes each station both ways, round its
## wheel, and that counts as one pass.
func _cable_station(w: float) -> int:
	if segments.is_empty():
		return -1
	var u: float = _line_u(_wrap(w))
	if u <= segments[0].length:
		return 0
	for st: int in _stop_first.size():
		if u >= _starts[_stop_first[st]] and u <= _starts[_stop_last[st] + 1]:
			return st + 1
	return -1


## A chair on a chairlift's cable moves at the cable's share of the speed
## for where its middle is. Each time it comes round the first station's
## wheel it has done a lap. Only in a tick's substeps, as _move.
func _move_chair(k: int) -> void:
	var tr: TrackTrain = trains[k]
	var v0: float = tr.speed
	var v: float = cable_speed * _cable_at(tr.front - 0.5 * train_length())
	tr.speed = v
	tr.accel = (v - v0) / DT
	tr.phase = TrackTrain.Phase.RUN
	var moved: float = tr.front + v * DT
	tr.lap_time += DT
	if moved >= _total:
		moved -= _total
		tr.laps += 1
		if k == 0 and _lap.active:
			measurements = _lap.finish(_total, tr.lap_time, max_height())
			measurements.flips = seat_flips()
		tr.lap_time = 0.0
	tr.front = moved
	if k == 0 and _lap.active:
		_measure(tr, tr.accel, train_length())


## A chair's speed at full cable speed with its middle at d: the set speed
## out on the line and CHAIR_SLOW in the stations, braking at DRIVE_BRAKE
## before each one and speeding up at DRIVE_PUSH after it. Linear between
## the table's points, so the speed never jumps.
func _cable_at(d: float) -> float:
	if _cable_v.size() < 2 or _cable_for != drive_speed:
		_cable_table()
	var x: float = _wrap(d) / CABLE_STEP
	var i: int = clampi(int(x), 0, _cable_v.size() - 2)
	return lerpf(_cable_v[i], _cable_v[i + 1], clampf(x - float(i), 0.0, 1.0))


func _cable_table() -> void:
	_cable_for = drive_speed
	# The stations on the loop as [from, to] pairs of distances. Each is
	# passed on the way out and on the way back; the far end's and the first
	# station's run on round their wheels, the first one over the loop's end.
	var arc: float = PI * CABLE_R
	var back: float = 2.0 * _line_len + arc
	var zones: PackedFloat64Array = PackedFloat64Array([back - segments[0].length, segments[0].length])
	for st: int in _stop_first.size():
		var u0: float = _starts[_stop_first[st]]
		var u1: float = _starts[_stop_last[st] + 1]
		if u1 >= _line_len - 0.001:
			zones.append_array([u0, back - u0])
		else:
			zones.append_array([u0, u1, back - u1, back - u0])
	var n: int = maxi(1, ceili(_total / CABLE_STEP))
	_cable_v.resize(n + 1)
	var slow2: float = CHAIR_SLOW * CHAIR_SLOW
	for i: int in n + 1:
		var x: float = minf(float(i) * CABLE_STEP, _total)
		var v: float = drive_speed
		for z: int in range(0, zones.size(), 2):
			var a: float = zones[z]
			var b: float = zones[z + 1]
			if (a <= b and x >= a and x <= b) or (a > b and (x >= a or x <= b)):
				v = CHAIR_SLOW
				break
			v = minf(v, sqrt(slow2 + 2.0 * DRIVE_BRAKE * fposmod(a - x, _total)))
			v = minf(v, sqrt(slow2 + 2.0 * DRIVE_PUSH * fposmod(x - b, _total)))
		_cable_v[i] = minf(v, drive_speed)


## Spreads a chairlift's chairs round its loop an equal time apart, so they
## keep their gaps on the cable: close together in the stations, where they
## go slowly, and spread out on the line. The first chair stands at the
## start of the first station, so the test rides it once round; the rest
## follow behind it. The cable stands until the ride runs it.
func _place_chairs() -> void:
	var n: int = trains.size()
	var steps: int = maxi(1, ceili(_total / CABLE_STEP))
	# Seconds for a chair's front to come from each step back to the start.
	var times: PackedFloat64Array = PackedFloat64Array()
	times.resize(steps + 1)
	times[0] = 0.0
	var t: float = 0.0
	for i: int in steps:
		var x: float = _total - (float(i) + 0.5) * CABLE_STEP
		t += CABLE_STEP / maxf(_cable_at(x - 0.5 * train_length()), 0.1)
		times[i + 1] = t
	var at: int = 0
	for k: int in n:
		var want: float = t * float(k) / float(n)
		while at < steps and times[at] < want:
			at += 1
		var tr: TrackTrain = trains[k]
		tr.front = fposmod(_total - float(at) * CABLE_STEP, _total)
		tr.prev_front = tr.front
		tr.phase = TrackTrain.Phase.RUN
		tr.speed = 0.0


## True on the tick a train stopped at a platform.
func has_stopped(train: int) -> bool:
	return train >= 0 and train < trains.size() and trains[train].stopped


## Where the first kart waits for a race's start: far enough past the station
## for every kart to line up behind it with its gap, and a meter more, so the
## last one still reaches the stop in the station.
func grid_point() -> float:
	var n: int = maxi(1, trains.size())
	return minf(stop_point() + float(n - 1) * (train_length() + spacing) + GRID_MARGIN, maxf(stop_point(), _total - 1.0))


## Sends a loaded kart from the station to wait on the grid.
func dispatch_to_grid(train: int) -> void:
	if not can_dispatch(train):
		return
	dispatch(train)
	trains[train].grid = true


## True while a kart waits on the grid, stopped.
func on_grid(train: int) -> bool:
	if train < 0 or train >= trains.size():
		return false
	var tr: TrackTrain = trains[train]
	return tr.grid and not tr.frozen and absf(tr.speed) < 0.01


## Starts the race: the karts on the grid, and home, the one standing in
## the station (-1 for none), set off for this many laps. Places count from 1
## again.
func start_race(laps: int, home_train: int = -1) -> void:
	race_finished = 0
	for k: int in trains.size():
		var tr: TrackTrain = trains[k]
		if tr.frozen:
			continue
		var home: bool = k == home_train and tr.phase == TrackTrain.Phase.STATION and tr.stop == 0
		if not tr.grid and not home:
			continue
		tr.grid = false
		tr.laps_left = clampi(laps, 1, 8)
		tr.place = 0
		if home:
			tr.phase = TrackTrain.Phase.DEPART
			tr.dispatched = true
			tr.lap_time = 0.0
			tr.stall = 0.0


## The place a kart finished its last race in, 0 when none.
func place(train: int) -> int:
	return trains[train].place if train >= 0 and train < trains.size() else 0


## True when any piece carries the chain lift.
func has_lift() -> bool:
	for seg: TrackSegment in segments:
		if seg.flags & TrackSegment.FLAG_LIFT != 0:
			return true
	return false


## True when piece i climbs, the way trains run it, without the chain lift
## or the lift's drive after it (_find_lift_carry): where a slow train
## stalls. Boats climb only on the chain.
func climbs_without_chain(i: int) -> bool:
	if i < 0 or i >= segments.size():
		return false
	var seg: TrackSegment = segments[i]
	return (seg.slope_in > 0 or seg.slope_out > 0) and seg.flags & TrackSegment.FLAG_LIFT == 0 and not _lift_drives(i)


## The pieces of the climb at piece i, from its foot to its top, that have
## no chain and can take one: what "Make this climb a lift" changes after a
## train stalled or rolled back there (the failed test names piece i). A
## piece up to two before a climb counts as its foot, for a train that
## stopped short. Empty when there is no such climb or it has the chain
## already. Pure.
func climb_without_lift(i: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var at: int = i
	while at >= 1 and at < segments.size() and at <= i + 2 and not _climbs(at):
		at += 1
	if not _climbs(at):
		return out
	var foot: int = at
	while _climbs(foot - 1):
		foot -= 1
	var top: int = at
	while _climbs(top + 1):
		top += 1
	for k: int in range(foot, top + 1):
		var seg: TrackSegment = segments[k]
		if seg.flags & TrackSegment.FLAG_LIFT == 0 and TrackBuilder.modifier_fits(def, TrackCatalog.piece(seg.piece), not seg.reversed, "lift"):
			out.append(k)
	return out


## True when piece k climbs the way trains run it. Never the station.
func _climbs(k: int) -> bool:
	return k >= 1 and k < segments.size() and (segments[k].slope_in > 0 or segments[k].slope_out > 0)


## The climb a train stopped on at piece i, as (foot, top) piece indices:
## the climb at piece i or up to two pieces after it (a train that stopped
## short of it), else the nearest one within a train length behind (a front
## over the top while the rest still hung on the climb), as the one tap
## repair looks for it (TrackArea.repair). (-1, -1) when there is none.
## Pure.
func climb_near(i: int) -> Vector2i:
	var at: int = -1
	for k: int in range(maxi(i, 1), mini(i + 3, segments.size())):
		if _climbs(k):
			at = k
			break
	if at < 0:
		var span: float = train_length()
		var behind: float = 0.0
		for k: int in range(mini(i - 1, segments.size() - 1), 0, -1):
			if _climbs(k):
				at = k
				break
			behind += segments[k].length
			if behind > span:
				break
	if at < 0:
		return Vector2i(-1, -1)
	var foot: int = at
	while _climbs(foot - 1):
		foot -= 1
	var top: int = at
	while _climbs(top + 1):
		top += 1
	return Vector2i(foot, top)


## What the last test knew piece by piece, for the piece that hurts
## (TrackArea.sore_spots): {"lap": its TrackLap, whose peaks by piece cover
## the whole run; "hazard": the fault that failed it (Hazard), NONE when it
## passed or ran out of time; "at": the piece the fault named; "reach": how
## high the middle of the train got before a rollback or stall, in world
## meters}. {} while no test of the track as it is now has ended. A load
## keeps no peaks by piece, so the test is then run again on a copy, once,
## and kept until the track changes: the same trains from the same places
## give the same lap. That takes about as long as the test's own physics
## (half a second for a minute's lap on the dev PC). ticks > 0 lets one
## call step it that many ticks at most: until it is done the answer is {}
## and record_pending() is true, and the next call goes on. Pure.
func test_record(ticks: int = 0) -> Dictionary:
	if not _closed or line or segments.size() < 2:
		return {}
	if not test_is_current():
		return {}
	if _tested != null and _tested.by_piece:
		return {"lap": _tested, "hazard": fail_hazard, "at": hazard_segment, "reach": _fail_reach}
	var key: PackedFloat64Array = PackedFloat64Array([version, test_state, segments.size(), train_count, cars,
		lift_speed, launch_speed, drive_speed, friction, drag, launch_push, 1.0 if lift_drive else 0.0])
	if _again == null or key != _again_key:
		# The test once more on a planning copy, the way the ride runs it:
		# reset_trains, start_test, then a step a tick.
		_again = plan_copy()
		_again.friction = friction
		_again.drag = drag
		_again.reset_trains()
		_again.start_test()
		# A pass from before the lift's drive ran without it.
		if not lift_drive:
			_again.drive_off()
		_again_key = key
		_again_done = false
		_again_left = ceili(MAX_LAP * float(_again.trains.size() + 1) / TICK) + 2
	# A failed test goes on to its end, as the failure may be another
	# train's; a passed one only until the first train is back.
	var to_end: bool = test_state == TestState.FAILED
	var stepped: int = 0
	while not _again_done:
		var lap_done: bool = _again._tested != null and _again._tested.done
		if _again.test_state != TestState.RUNNING or (lap_done and not to_end) or _again_left <= 0:
			_again_done = true
		elif ticks > 0 and stepped >= ticks:
			break
		else:
			_again.step()
			_again_left -= 1
			stepped += 1
	if not _again_done:
		return {}
	var lap: TrackLap = _again._tested
	if lap == null or not lap.by_piece:
		return {}
	return {"lap": lap, "hazard": _again.fail_hazard, "at": _again.hazard_segment, "reach": _again._fail_reach}


## The lap of the test that ran last on this track, or null: its peaks and
## speeds by piece (TrackLap). The park engineer reads it on its copies
## (TrackEngineer). Pure.
func last_lap() -> TrackLap:
	return _tested


## How high the middle of the train got before the last test's rollback or
## stall, in world meters. Pure.
func fail_reach() -> float:
	return _fail_reach


## The block brakes too short to stop a train as fast as the last test's
## first train came onto them. The hold brakes at HOLD_GRIP, with the trim
## while the train is faster than the run's release speed r, so a = HOLD_GRIP
## + BRAKE_DECEL in all, and against the tyres' push while it is slower, so
## b = HOLD_GRIP - LIFT_PUSH. With d meters from the run's start to its mark
## it stops a train from up to sqrt(2 a d - (a / b - 1) r^2) m/s, or, when r
## is above sqrt(2 b d), from up to sqrt(2 b d). Such a block still stops a
## train it holds back from another at its mark (step), only harder. Each is
## {"segment": the run's first piece, "speed": how fast the front of the
## train came onto it, in m/s, "most": the most speed it stops normally, in
## m/s, "g": how hard it stops a train that fast, in g along the track}, in
## track order. [] while no test of the track as it is now has ended
## (test_record, whose ticks it passes on). Pure.
func short_blocks(ticks: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rec: Dictionary = test_record(ticks)
	if rec.is_empty():
		return out
	var lap: TrackLap = rec["lap"]
	for h: int in range(1, _hold_at.size()):
		if _hold_kind[h] != HOLD_BLOCK:
			continue
		var seg: int = segment_at(_hold_from[h])
		var room: float = _hold_at[h] - _hold_from[h]
		if seg < 0 or seg >= lap.front_in.size() or lap.front_in[seg] < 0.0 or room <= 0.0:
			continue
		var v: float = lap.front_in[seg]
		var r: float = _brake_from(seg, segment_at(_hold_at[h]), TrackSegment.FLAG_BLOCK, BLOCK_RELEASE)
		var a: float = HOLD_GRIP + BRAKE_DECEL
		var b: float = HOLD_GRIP - LIFT_PUSH
		var most: float = sqrt(2.0 * b * room) if r * r >= 2.0 * b * room else sqrt(2.0 * a * room - (a / b - 1.0) * r * r)
		if v > most:
			out.append({"segment": seg, "speed": v, "most": most, "g": v * v / (2.0 * room) / GRAVITY})
	return out


## True when the last test has ended (passed or failed) and it ran on the
## track as it is now: no piece or flag changed since (refresh), in this
## session or, when the test was before a load, before the save. Pure.
func test_is_current() -> bool:
	if test_state != TestState.PASSED and test_state != TestState.FAILED:
		return false
	if _tested != null:
		return _tested_version == version
	return _loaded_version >= 0 and _loaded_version == version and not _changed_since_test


## True while test_record has a test run again that is not done yet (it was
## given ticks to step at a time).
func record_pending() -> bool:
	return _again != null and not _again_done


## True on the tick a dispatched train has come back and stopped.
func has_returned(train: int) -> bool:
	return train >= 0 and train < trains.size() and trains[train].returned


## Stops or frees the trains (breakdowns). Held trains run on to their next
## block boundary or the station and wait there. Freeing clears the hazard;
## a train stopped by a fault is then towed back to the station.
func set_held(is_held: bool) -> void:
	held = is_held
	if is_held:
		return
	hazard = Hazard.NONE
	_overrun = false
	_off_end = false
	for tr: TrackTrain in trains:
		if tr.frozen:
			tr.frozen = false
			tr.towed = true
			tr.speed = 0.0
			tr.stall = 0.0
			if tr.phase == TrackTrain.Phase.STATION:
				tr.phase = TrackTrain.Phase.RUN


## The ride store's switch for the brake fault (B7, DESIGN 9.10). On: the
## next run of brakes or block brakes a train reaches does not slow it. Off,
## at the repair: every brake works again. A track without brakes has
## nothing to fail, so there the fault is over at once and the store stops
## the line.
func set_brake_fault(on: bool) -> void:
	brake_fault = on and _has_brakes()
	fault_train = -1
	fault_seg = -1
	fault_into = false


## True while the brake fault waits for a train or is letting one through
## its run. The ride store stops the line once it is false. Pure.
func brake_fault_active() -> bool:
	return brake_fault


func speed(train: int) -> float:
	if train < 0 or train >= trains.size():
		return 0.0
	return trains[train].speed


## True while the chain pulls this train, for the chain sound.
func train_on_lift(train: int) -> bool:
	if train < 0 or train >= trains.size() or not _closed:
		return false
	var tr: TrackTrain = trains[train]
	if tr.speed <= 0.05 or tr.frozen:
		return false
	return _flags_over(tr.front - train_length(), tr.front) & TrackSegment.FLAG_LIFT != 0


## World transform of a car at this tick plus a fraction toward the next.
func car_transform(train: int, car: int, fraction: float = 0.0) -> Transform3D:
	if train < 0 or train >= trains.size() or segments.is_empty():
		return Transform3D.IDENTITY
	var tr: TrackTrain = trains[train]
	var f: float = tr.front
	if _closed and not tr.frozen and tr.phase != TrackTrain.Phase.STATION:
		f += tr.speed * TICK * clampf(fraction, 0.0, 1.0)
	return _frame_at(f - engine_length - (float(car) + 0.5) * CAR_LENGTH, fraction)


## World transform of the middle of a train's engine (see engine_length).
func engine_transform(train: int, fraction: float = 0.0) -> Transform3D:
	if train < 0 or train >= trains.size() or segments.is_empty():
		return Transform3D.IDENTITY
	var tr: TrackTrain = trains[train]
	var f: float = tr.front
	if _closed and not tr.frozen and tr.phase != TrackTrain.Phase.STATION:
		f += tr.speed * TICK * clampf(fraction, 0.0, 1.0)
	return _frame_at(f - 0.5 * engine_length, fraction)


# What the view draws for the new coaster types (RIDES_80 part 2) -----------------
# Fixed names. Each has a type field in the coaster file's "track" object
# whose default leaves every type as it is; until a type sets it, these give
# the plain answer.

## True when the riders face backwards: the type field "backwards" (default
## false). The view turns the seats and riders half round. Pure.
func backwards() -> bool:
	return def != null and def.track.get("backwards", false) == true


## How far the seats of a car have turned head over heels on their own, in
## radians about the car's side axis (frame basis.x), 0 for upright and more
## than 0 when the riders' heads go back. For a type with the field
## "seat_spin" (default false); 0 for every other type. Worked out from the
## car's place on the track alone, so nothing is saved. Pure.
func seat_angle(train: int, car: int, fraction: float = 0.0) -> float:
	if not seat_spin() or train < 0 or train >= trains.size() or car < 0:
		return 0.0
	_seat_build()
	var n: int = _seat_table.size() - 1
	if n < 1:
		return 0.0
	var tr: TrackTrain = trains[train]
	var f: float = tr.front
	if _closed and not tr.frozen and tr.phase != TrackTrain.Phase.STATION:
		f += tr.speed * TICK * clampf(fraction, 0.0, 1.0)
	var at: float = _wrap(f - engine_length - (float(car) + 0.5) * CAR_LENGTH) / _total * n
	var i: int = clampi(int(at), 0, n - 1)
	return wrapf(lerpf(_seat_table[i], _seat_table[i + 1], at - float(i)), -PI, PI)


## True for a type whose seats spin on their own: the type field
## "seat_spin" (default false). Pure.
func seat_spin() -> bool:
	return def != null and def.track.get("seat_spin", false) == true


## How many times the seats turn right over on a lap, beyond what the track
## does: full turns against the car, each way from upright, counted once
## (RideMeasurements.flips). 0 for other types. Pure.
func seat_flips() -> int:
	if not seat_spin():
		return 0
	_seat_build()
	return _seat_flips


## One step of h seconds of a spinning seat (see _seat_build): from its
## angle phi against the car and its turn rate w against the world, with the
## push the riders feel up and back in the car and the car's own pitch rate.
## Returns [phi, w] after the step: w first, then phi with the new w.
static func seat_step(phi: float, w: float, up: float, back: float, pitch: float, h: float) -> PackedFloat64Array:
	var turn: float = w + h * (SEAT_PULL * (back * cos(phi) - up * sin(phi)) - SEAT_DAMP * (w - pitch))
	return PackedFloat64Array([phi + h * (turn - pitch), turn])


## Works out the seat table when what it depends on has changed. A seat is a
## pendulum on an axle along the car's side axis x, its weight r below the
## axle. Its angle against the car is phi (more when the heads go back), its
## turn rate against the world is w = phi' + c, where c = v (T x K).x is
## how fast the car itself pitches (T forward, K the curvature). With F the
## push the riders feel, in the car's up (y) and back (z) directions:
##   w' = SEAT_PULL (F.z cos phi - F.y sin phi) - SEAT_DAMP (w - c)
##   phi' = w - c
## Upright and level at 1 g, F = (0, g, 0) and c = 0: phi stays 0. The train
## runs the lap as guess() walks it, by the train's mean height, from the
## station at STATION_SPEED: friction and drag, lifts at lift_speed at least,
## launches up to launch_speed, brakes down to theirs. The station holds the
## seats upright; its brakes turn them upright over the last SEAT_LOCK m.
func _seat_build() -> void:
	var key: PackedFloat64Array = PackedFloat64Array([version, segments.size(), cars, engine_length, lift_speed, launch_speed, friction, drag, _total, 1.0 if _closed else 0.0, launch_push])
	if key == _seat_key:
		return
	_seat_key = key
	_seat_table = PackedFloat32Array()
	_seat_flips = 0
	if not _closed or _total <= 0.0 or segments.size() < 2:
		return
	var n: int = maxi(2, ceili(_total / SEAT_STEP))
	var ds: float = _total / n
	var span: float = train_length()
	_seat_table.resize(n + 1)
	_seat_table[0] = 0.0
	var v: float = STATION_SPEED
	var phi: float = 0.0
	var w: float = 0.0
	var most: float = 0.0
	var least: float = 0.0
	for i: int in n:
		var s: float = (float(i) + 0.5) * ds
		var k: int = segment_at(s)
		var seg: TrackSegment = segments[k]
		var at: float = s - _starts[k]
		var v0: float = v
		var dh: float = (_height(s + 0.5 * span) - _height(s - 0.5 * span)) * ds / span
		var v2: float = v * v - 2.0 * (GRAVITY * dh + (friction + drag * v * v) * ds)
		v = sqrt(maxf(v2, 0.0))
		if seg.flags & TrackSegment.FLAG_LIFT != 0:
			v = maxf(v, lift_speed)
		if seg.flags & TrackSegment.FLAG_LAUNCH != 0:
			v = maxf(v, minf(launch_speed, sqrt(v * v + 2.0 * launch_push * ds)))
		if seg.flags & (TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_BLOCK) != 0:
			var fallback: int = DEFAULT_BRAKE if seg.flags & TrackSegment.FLAG_BRAKE != 0 else BLOCK_RELEASE
			var b: float = float(seg.brake_speed if seg.brake_speed > 0 else fallback) / 10.0
			v = minf(v, b)
			# A trim on the block brakes' stretch: their tyres up to its speed.
			if seg.flags & TrackSegment.FLAG_BLOCK == 0 and not _carry_at.is_empty():
				v = maxf(v, minf(b, sqrt(_carry2(s - 0.5 * span))))
		elif not _carry_at.is_empty():
			v = maxf(v, sqrt(_carry2(s - 0.5 * span)))
		v = maxf(v, 1.0)
		var dt: float = 2.0 * ds / (v + v0)
		var fr: Transform3D = seg.frame_at(at)
		var bend: Vector3 = seg.curvature_at(at)
		var ahead: Vector3 = -fr.basis.z
		var felt: Vector3 = ahead * ((v - v0) / dt) + bend * (v * v) + Vector3(0.0, GRAVITY, 0.0)
		var up: float = felt.dot(fr.basis.y)
		var back: float = felt.dot(fr.basis.z)
		var pitch: float = v * ahead.cross(bend).dot(fr.basis.x)
		if seg.flags & TrackSegment.FLAG_STATION != 0:
			phi = 0.0
			w = pitch
		else:
			var m: int = maxi(1, ceili(dt / SEAT_DT))
			for j: int in m:
				var next: PackedFloat64Array = seat_step(phi, w, up, back, pitch, dt / m)
				phi = next[0]
				w = next[1]
		most = maxf(most, phi)
		least = minf(least, phi)
		_seat_table[i + 1] = phi
	_seat_flips = floori(most / TAU) + floori(-least / TAU)
	# The last brakes before the station turn the seats to the nearest
	# upright, so they come in as they left.
	var lock: int = mini(n, ceili(SEAT_LOCK / ds))
	var upright: float = roundf(_seat_table[n] / TAU) * TAU
	for i: int in range(n - lock, n + 1):
		var u: float = float(i - (n - lock)) / float(lock)
		_seat_table[i] = lerpf(_seat_table[i], upright, u * u * (3.0 - 2.0 * u))


## How far the tipping piece at this index has turned, in radians: 0 lying
## flat, PI / 2 pointing straight down (the piece family "tilt", only on the
## types that list it). 0 for every other piece. Pure.
func tip_angle(index: int, fraction: float = 0.0) -> float:
	if index < 0 or index != _tilt_seg:
		return 0.0
	var turn: float = float(_tilt_turn_ticks())
	var part: float = clampf((float(tilt_ticks) + clampf(fraction, 0.0, 1.0)) / turn, 0.0, 1.0)
	match tilt_phase:
		TILT_TIPPING:
			return PI * 0.5 * part
		TILT_DOWN, TILT_LETGO:
			return PI * 0.5
		TILT_BACK:
			return PI * 0.5 * (1.0 - part)
	return 0.0


## The turn to put on a tipping piece drawn flat: a rotation by tip_angle(),
## nose down, about the line through its first point along its side axis
## (segments[index].frame_at(0.0): origin and basis.x). Identity for every
## other piece. Trains on the piece come turned already from car_transform().
## Pure.
func tip_transform(index: int, fraction: float = 0.0) -> Transform3D:
	var angle: float = tip_angle(index, fraction)
	if angle == 0.0:
		return Transform3D.IDENTITY
	var hinge: Transform3D = segments[index].frame_at(0.0)
	var turn: Basis = Basis(hinge.basis.x.normalized(), -angle)
	return Transform3D(turn, hinge.origin - turn * hinge.origin)


## True when the track has a trapdoor. Pure.
func has_tilt() -> bool:
	return _tilt_seg >= 0


## True when the type's longest train stands on a trapdoor with TILT_ROOM
## to spare at both ends. Pure.
func tilt_fits_train() -> bool:
	return tilt_fits(def)


## tilt_fits_train for a type: its engine and cars_max cars of CAR_LENGTH
## within TrackCatalog.TILT_LENGTH less TILT_ROOM at both ends. Pure.
static func tilt_fits(d: RideDef) -> bool:
	if d == null:
		return false
	var most: int = maxi(1, _num(d.track, "cars_max", 8))
	var engine: float = clampf(_numf(d.track, "engine_length", 0.0), 0.0, 10.0)
	return engine + float(most) * CAR_LENGTH <= float(TrackCatalog.TILT_LENGTH) - 2.0 * TILT_ROOM


## Ticks the trapdoor takes to tip, and to hold the train pointing down:
## the type fields "tilt_s" (default 3) and "tilt_hold_s" (default 1.5).
func _tilt_turn_ticks() -> int:
	return maxi(1, roundi(_numf(def.track, "tilt_s", 3.0) / TICK)) if def != null else 60


func _tilt_hold_ticks() -> int:
	return maxi(1, roundi(_numf(def.track, "tilt_hold_s", 1.5) / TICK)) if def != null else 30


## The trapdoor's turn of a tick (TILT_*): a train that came on stops at
## the mark, and once the block past it is free and the line is not held it
## tips, holds, lets go, and the piece tips back up when the train is off.
func _tilt_tick() -> void:
	match tilt_phase:
		TILT_FLAT:
			for k: int in trains.size():
				if not trains[k].frozen and segment_at(_wrap(trains[k].front)) == _tilt_seg:
					tilt_phase = TILT_STOPPING
					tilt_train = k
					break
		TILT_STOPPING:
			var tr: TrackTrain = trains[tilt_train]
			if segment_at(_wrap(tr.front)) != _tilt_seg:
				# Gone past it, after a crash and a tow: nothing to tip.
				tilt_phase = TILT_FLAT
				tilt_train = -1
			elif absf(tr.speed) < 0.001 and absf(_wrap(tr.front) - _hold_at[_tilt_hold]) < 0.01 and not held and not tr.frozen \
					and _block_free(_tilt_hold, tilt_train):
				tilt_phase = TILT_TIPPING
				tilt_ticks = 0
		TILT_TIPPING:
			tilt_ticks += 1
			if tilt_ticks >= _tilt_turn_ticks():
				tilt_phase = TILT_DOWN
				tilt_ticks = 0
		TILT_DOWN:
			tilt_ticks += 1
			if tilt_ticks >= _tilt_hold_ticks():
				tilt_phase = TILT_LETGO
				tilt_ticks = 0
		TILT_LETGO:
			var tr: TrackTrain = trains[tilt_train]
			if fposmod(tr.front - train_length() - _starts[_tilt_seg + 1], _total) < 0.5 * _total:
				tilt_phase = TILT_BACK
				tilt_ticks = 0
				tilt_train = -1
		TILT_BACK:
			tilt_ticks += 1
			if tilt_ticks >= _tilt_turn_ticks():
				tilt_phase = TILT_FLAT
				tilt_ticks = 0


func seats_per_train() -> int:
	var per_car: int = _num(def.track, "seats_per_car", 4) if def != null else 4
	return cars * maxi(1, per_car)


## Meters of center line, station included.
func length() -> float:
	return _total


## Meters from the lowest rail point to the highest.
func max_height() -> float:
	return maxf(0.0, _top - _bottom) if not segments.is_empty() else 0.0


func train_length() -> float:
	return float(maxi(1, cars)) * CAR_LENGTH + engine_length


## The rail frame at a distance along the track. On an open track, points
## behind the station with no piece there continue straight back.
func frame_at_distance(d: float) -> Transform3D:
	return _frame_at(d, 0.0)


## frame_at_distance, with a trapdoor turned as far as it is a fraction of
## the way to the next tick, so a car on it moves with the piece the view
## turns by tip_transform(index, fraction).
func _frame_at(d: float, fraction: float) -> Transform3D:
	if segments.is_empty():
		return Transform3D.IDENTITY
	if d < 0.0 and not _closed and back_count == 0:
		var f0: Transform3D = segments[0].frame_at(0.0)
		f0.origin += -f0.basis.z * d
		return f0
	var w: float = _wrap(d)
	if line and _closed:
		return _line_frame(w)
	var i: int = segment_at(w)
	return _frame_on(i, w - _starts[i], fraction)


## A piece's frame at a distance along it, turned with the trapdoor when it
## is the trapdoor and not flat.
func _frame_on(i: int, at: float, fraction: float = 0.0) -> Transform3D:
	if i == _tilt_seg and tilt_phase != TILT_FLAT and tilt_phase != TILT_STOPPING:
		return tip_transform(i, fraction) * segments[i].frame_at(at)
	return segments[i].frame_at(at)


## A line ride's frame at a point of its loop: the line's frame turned by
## the angle round the wheels and moved out to that side's cable.
func _line_frame(w: float) -> Transform3D:
	var arc: float = PI * CABLE_R
	var u: float = _line_u(w)
	var i: int = segment_at(u)
	var f: Transform3D = segments[i].frame_at(u - _starts[i])
	var phi: float = 0.0
	if w > 2.0 * _line_len + arc:
		phi = PI + (w - 2.0 * _line_len - arc) / CABLE_R
	elif w > _line_len + arc:
		phi = PI
	elif w > _line_len:
		phi = (w - _line_len) / CABLE_R
	var up: Vector3 = f.basis.y.normalized()
	return Transform3D(f.basis.rotated(up, phi), f.origin + (f.basis.x * CABLE_R).rotated(up, phi))


## Where a point of a line ride's loop is along the line: out, at the far
## end round its wheel, back, and at the start round the first wheel.
func _line_u(w: float) -> float:
	var arc: float = PI * CABLE_R
	if w <= _line_len:
		return w
	if w <= _line_len + arc:
		return _line_len
	if w <= 2.0 * _line_len + arc:
		return 2.0 * _line_len + arc - w
	return 0.0


## Index of the segment holding a distance (wrapped onto the track).
func segment_at(d: float) -> int:
	if segments.size() <= 1:
		return 0
	var w: float = _wrap(d)
	if line and _closed:
		w = _line_u(w)
	return _search(w)


## Index of the segment holding w, a distance already on the track: the last
## one that starts at or before it (0 when none does).
func _search(w: float) -> int:
	var lo: int = 0
	var hi: int = segments.size() - 1
	while lo < hi:
		var mid: int = (lo + hi + 1) >> 1
		if _starts[mid] <= w:
			lo = mid
		else:
			hi = mid - 1
	return lo


## _search(w) that looks first at the segment hint and the two next to it,
## where a train's front or rear is a substep after it was there. Any hint
## gives the same answer, a wrong or old one only costs the search, so the
## hints are never saved.
func _search_near(w: float, hint: int) -> int:
	var n: int = segments.size()
	if n <= 1:
		return 0
	if hint >= 0 and hint < n:
		if _starts[hint] <= w:
			if hint == n - 1 or w < _starts[hint + 1]:
				return hint
			if hint + 1 == n - 1 or w < _starts[hint + 2]:
				return hint + 1
		elif hint > 0 and _starts[hint - 1] <= w:
			return hint - 1
	return _search(w)


## Where a segment starts along the track.
func segment_start(i: int) -> float:
	return _starts[clampi(i, 0, segments.size())]


func _wrap(d: float) -> float:
	if _total <= 0.0:
		return 0.0
	var w: float = fposmod(d, _total)
	return 0.0 if w >= _total else w


func _height(d: float) -> float:
	if d < 0.0 and not _closed and back_count == 0:
		return segments[0].height_at(0.0) - segments[0].frame_at(0.0).basis.z.y * d
	var w: float = _wrap(d)
	if line and _closed:
		w = _line_u(w)
	var i: int = segment_at(w)
	return segments[i].height_at(w - _starts[i])


## Flags of every segment under a stretch of track from rear to front.
func _flags_over(rear: float, front: float) -> int:
	if line and _closed:
		# Short chairs on a line, which runs both ways: the two ends do.
		return segments[segment_at(rear)].flags | segments[segment_at(front)].flags
	return _flags_from(segment_at(rear), segment_at(front))


## Flags of the segments from i on to j in train order.
func _flags_from(i: int, j: int) -> int:
	var flags: int = segments[i].flags
	var guard: int = 0
	while i != j and guard < 64:
		i = (i + 1) % segments.size()
		flags |= segments[i].flags
		guard += 1
	return flags


## Lowest set speed of the brake segments with a flag from segment i on to
## j in train order, m/s.
func _brake_from(i: int, j: int, flag: int, fallback: int) -> float:
	var best: float = 1.0e9
	var guard: int = 0
	while guard < 64:
		var s: TrackSegment = segments[i]
		if s.flags & flag != 0:
			best = minf(best, float(s.brake_speed if s.brake_speed > 0 else fallback) / 10.0)
		if i == j:
			break
		i = (i + 1) % segments.size()
		guard += 1
	return best


## True when no train but skip is in the block that starts at hold point h.
func _block_free(h: int, skip: int) -> bool:
	# Nobody comes onto the trapdoor until it is back flat and empty.
	if _tilt_hold >= 0 and (h + 1) % _hold_at.size() == _tilt_hold and tilt_phase != TILT_FLAT and tilt_phase != TILT_STOPPING:
		return false
	if trains.size() <= 1 or _total <= 0.0:
		return true
	var a: float = _hold_at[h]
	var b: float = _hold_at[(h + 1) % _hold_at.size()]
	var span: float = fposmod(b - a, _total)
	if span <= 0.0:
		span = _total
	var len: float = train_length()
	for k: int in trains.size():
		if k == skip:
			continue
		var start: float = trains[k].front - len
		if fposmod(start - a, _total) < span or fposmod(a - start, _total) < len:
			return false
	return true


# The tick --------------------------------------------------------------------

## A speed one substep nearer the target: up at push, down at brake (m/s^2).
func _driven(v0: float, target: float, push: float, brake: float) -> float:
	if v0 < target:
		return minf(target, maxf(v0, 0.0) + push * DT)
	return maxf(target, v0 - brake * DT)


## A boat's speed after one step on level water: the current pushes a slow
## boat up to its speed, and the water brakes a fast one in proportion to
## its extra speed, twice as hard in a splash pool.
func _water(v0: float, pool: bool) -> float:
	if v0 <= drive_speed:
		return minf(drive_speed, maxf(v0, 0.0) + CURRENT_PUSH * DT)
	return maxf(drive_speed, v0 - water_brake(v0 - drive_speed, pool) * DT)


## True when the track at d is a splash pool piece.
func _on_pool(d: float) -> bool:
	if segments.is_empty():
		return false
	_segment_flags()
	return _pool[segment_at(_wrap(d))] == 1


## Fills _pool, _straight and _overbank for the segments as they are now.
func _segment_flags() -> void:
	var n: int = segments.size()
	if n == 0:
		# No pieces, no pool, whatever the last track had (the arrays below
		# are empty then, so they would not be filled again).
		_any_pool = false
	if _pool.size() == n and _straight.size() == n and _overbank.size() == n:
		return
	_pool.resize(n)
	_straight.resize(n)
	_overbank.resize(n)
	_any_pool = false
	for i: int in n:
		var piece: TrackPiece = TrackCatalog.piece(segments[i].piece)
		_pool[i] = 1 if piece != null and piece.family == "splash_pool" else 0
		_straight[i] = 1 if segments[i].straight() else 0
		_overbank[i] = 1 if piece != null and piece.family == "overbank" else 0
		if _pool[i] == 1:
			_any_pool = true


## True when the ride has a splash pool piece anywhere.
func _has_pool() -> bool:
	if segments.is_empty():
		return false
	_segment_flags()
	return _any_pool


## How hard level water slows a boat extra m/s faster than the current, m/s^2.
## True for a piece the station's tyres reach along (see _tyre_end): flat
## and level from end to end, no element, not a platform.
static func level_piece(p: TrackPiece) -> bool:
	return p != null and p.element == "" and p.slope_in == 0 and p.slope_out == 0 and p.rise == 0 and p.top < 0.01 and p.bottom > -0.01 and p.family != "platform" and p.family != "station"


static func water_brake(extra: float, pool: bool) -> float:
	if pool:
		return maxf(SPLASH_DRAG, SPLASH_BRAKE * extra)
	return maxf(WATER_DRAG, WATER_BRAKE * extra)


## A powered vehicle's speed with its middle at d: the set speed, or slower
## for a curve here or close ahead, so the sideways push stays under curve_g.
## A curve s meters ahead allows sqrt(v^2 + 2 x DRIVE_BRAKE x s) now.
func _drive_target(d: float) -> float:
	if curve_g <= 0.0 or segments.is_empty():
		return drive_speed
	var target: float = drive_speed
	var reach: float = drive_speed * drive_speed / (2.0 * DRIVE_BRAKE) + 1.0
	var s: float = 0.0
	# The points ahead only move forward along the track until it wraps
	# round, so the segment is found by walking on from the last one (the
	# same answer as segment_at). Straight pieces have no curvature to read.
	_segment_flags()
	var walk: bool = not (line and _closed)
	var n: int = segments.size()
	var at: int = 0
	var last: float = INF
	while s <= reach:
		var w: float = _wrap(d + s)
		var i: int = 0
		if walk and not is_nan(w):
			if w < last:
				at = segment_at(w)
			else:
				while at + 1 < n and _starts[at + 1] <= w:
					at += 1
			last = w
			if _straight[at] == 1:
				s += 0.5
				continue
			i = at
		else:
			i = segment_at(w)
		var k: float = segments[i].curvature_at(w - _starts[i]).length()
		if k >= 0.0001:
			target = minf(target, sqrt(curve_g * GRAVITY / k + 2.0 * DRIVE_BRAKE * s))
		s += 0.5
	return target


## Advances every train one tick.
func step() -> void:
	for tr: TrackTrain in trains:
		tr.returned = false
		tr.stopped = false
		tr.prev_front = tr.front
	if not _closed or trains.is_empty():
		return
	var testing: bool = test_state == TestState.RUNNING
	if testing:
		_test_dispatch()
	var chairs: bool = cable()
	if chairs and testing:
		# The test rides the first chair once round on a running cable.
		cable_running = true
		if not _lap.active and trains[0].laps == 0:
			_lap.begin(_height(trains[0].front - 0.5 * train_length()), segments.size())
			_tested = _lap
			_tested_version = version
	# The same for every substep: the train's length, and whether a coaster's
	# boats can meet a splash pool; the per-segment flags (_segment_flags)
	# and what the substeps ask again and again (_tk_shuttle and the rest).
	var span: float = train_length()
	var pools: bool = drive == "" and _has_pool()
	_segment_flags()
	_tk_shuttle = shuttle()
	_tk_powered = drive == "powered"
	_tk_current = drive == "current"
	_tk_top = _numf(def.track, "max_speed", 1000.0) if def != null else 1000.0
	_tk_swing = swings()
	_tk_pool = drive != "powered" and _any_pool
	for sub: int in SUBSTEPS:
		if chairs:
			cable_speed = move_toward(cable_speed, 1.0 if cable_running else 0.0, CABLE_RAMP * DT)
		for k: int in trains.size():
			_move(k, span, pools)
		if trains.size() > 1:
			_check_meet(span)
		if testing and test_state == TestState.FAILED:
			return
	if _tilt_seg >= 0 and _tilt_hold >= 0:
		_tilt_tick()
	if testing:
		_test_time += TICK
		_test_check()


## One substep of train k. span is train_length(); pools is true for a coaster
## whose boats can meet a splash pool. Only in a tick's substeps (step()):
## it reads what step() works out once a tick (_tk_shuttle, _tk_powered,
## _tk_current, _tk_top, and through _measure _tk_pool and _tk_swing), which
## from anywhere else would be the last tick's, of a track or type that may
## have changed since.
func _move(k: int, span: float, pools: bool) -> void:
	var tr: TrackTrain = trains[k]
	if line and _closed:
		if not tr.frozen:
			_move_chair(k)
		return
	if tr.frozen or tr.phase == TrackTrain.Phase.STATION:
		return
	# Tipping, or pointing down: the trapdoor holds the train still. The
	# lap goes on, and its riders feel the turn.
	if k == tilt_train and (tilt_phase == TILT_TIPPING or tilt_phase == TILT_DOWN):
		tr.speed = 0.0
		tr.accel = 0.0
		if tr.dispatched:
			tr.lap_time += DT
		if k == 0 and _lap.active:
			_measure(tr, 0.0, span)
		return
	var v0: float = tr.speed
	var front: float = tr.front
	var rear: float = front - span
	# The segments under the front and the rear, looked for first where they
	# were a substep ago: the same as segment_at, _height and _flags_over
	# on this closed track, each found once. The two points wrapped as
	# _wrap() does, written out because this runs so often.
	var w_front: float = 0.0
	var w_rear: float = 0.0
	if _total > 0.0:
		w_front = fposmod(front, _total)
		w_rear = fposmod(rear, _total)
		if w_front >= _total:
			w_front = 0.0
		if w_rear >= _total:
			w_rear = 0.0
	# Most substeps the front and the rear are where they were: _search_near
	# finds them there first, so that is asked here before it is called.
	var n_seg: int = segments.size()
	var at_front: int = tr.front_seg
	if not (n_seg > 1 and at_front >= 0 and at_front < n_seg and _starts[at_front] <= w_front and (at_front == n_seg - 1 or w_front < _starts[at_front + 1])):
		at_front = _search_near(w_front, tr.front_seg)
	var at_rear: int = tr.rear_seg
	if not (n_seg > 1 and at_rear >= 0 and at_rear < n_seg and _starts[at_rear] <= w_rear and (at_rear == n_seg - 1 or w_rear < _starts[at_rear + 1])):
		at_rear = _search_near(w_rear, tr.rear_seg)
	if k == 0 and at_front != tr.front_seg and _lap.active:
		_lap.front_came(at_front, v0)
	tr.front_seg = at_front
	tr.rear_seg = at_rear
	var flags: int = segments[at_front].flags if at_rear == at_front else _flags_from(at_rear, at_front)
	var h_front: float = segments[at_front].height_at(w_front - _starts[at_front])
	var h_rear: float = segments[at_rear].height_at(w_rear - _starts[at_rear])
	if _tilt_seg >= 0 and tilt_phase == TILT_LETGO:
		# Let go: the trapdoor points straight down from its hinge.
		var hinge: float = segments[_tilt_seg].height_at(0.0)
		if at_front == _tilt_seg:
			h_front = hinge - (w_front - _starts[at_front])
		if at_rear == _tilt_seg:
			h_rear = hinge - (w_rear - _starts[at_rear])
	var a: float = -GRAVITY * (h_front - h_rear) / span
	var v: float = v0
	# What a block brake under the train took off this substep, in m/s^2:
	# its trim, or less than nothing while its tyres push the train.
	var trim: float = 0.0
	if tr.towed:
		v = TOW_SPEED
		# A shuttle tows home the short way: back from the front pieces.
		if _tk_shuttle and w_front > stop_point() and w_front <= shuttle_gap():
			v = -TOW_SPEED
	else:
		var loss: float = friction + drag * v0 * v0
		if v0 > 0.0:
			v = v0 + (a - loss) * DT
			if v < 0.0 and a >= 0.0:
				v = 0.0
		elif v0 < 0.0:
			v = v0 + (a + loss) * DT
			if v > 0.0 and a <= 0.0:
				v = 0.0
		elif absf(a) > friction:
			v = (a - signf(a) * friction) * DT
		# The chain: never slower than the lift, never backward.
		if flags & TrackSegment.FLAG_LIFT != 0:
			v = maxf(v, minf(lift_speed, maxf(v0, 0.0) + LIFT_PUSH * DT))
		# Launch motors: while any car is on a launch piece they push the
		# train forward up to the launch speed. They never slow it.
		if flags & TrackSegment.FLAG_LAUNCH != 0:
			if _tk_shuttle:
				v = _shuttle_launch(tr, v, v0)
			else:
				v = maxf(v, minf(launch_speed, maxf(v0, 0.0) + launch_push * DT))
		# The train the brake fault lets through its run: no brake under it
		# slows it until its last car is off the run (DESIGN 9.10). A block
		# brake's tyres still push a slow one along.
		var failing: bool = fault_seg >= 0 and k == fault_train
		if _tk_shuttle:
			v = _shuttle_brakes(tr, flags, at_rear, at_front, v)
		elif flags & TrackSegment.FLAG_BRAKE != 0 and not failing:
			var target: float = _brake_from(at_rear, at_front, TrackSegment.FLAG_BRAKE, DEFAULT_BRAKE)
			if v > target:
				v = maxf(target, v - BRAKE_DECEL * DT)
		if flags & TrackSegment.FLAG_BLOCK != 0 and not _tk_shuttle:
			var release: float = _brake_from(at_rear, at_front, TrackSegment.FLAG_BLOCK, BLOCK_RELEASE)
			if v > release and not failing:
				v = maxf(release, v - BRAKE_DECEL * DT)
				trim = BRAKE_DECEL
			elif v < release:
				v = minf(release, maxf(v, 0.0) + LIFT_PUSH * DT)
				trim = -LIFT_PUSH
		# The block brakes' drive tyres on the level track after them (see
		# _carry_at) push a train that moves on, as the station's do, up to the
		# release speed, and the lift's drive after the chain up to the lift's
		# speed: never one rolling back, never past the set speed of a trim
		# under the train, never on a block brake, and not once it comes into
		# the station.
		if not _carry_at.is_empty() and tr.phase == TrackTrain.Phase.RUN and v0 >= 0.0 and flags & TrackSegment.FLAG_BLOCK == 0 and not _tk_shuttle:
			var carry2: float = _carry2(w_rear)
			if carry2 > 0.0:
				var carry: float = sqrt(carry2)
				if flags & TrackSegment.FLAG_BRAKE != 0 and not failing:
					carry = minf(carry, _brake_from(at_rear, at_front, TrackSegment.FLAG_BRAKE, DEFAULT_BRAKE))
				v = maxf(v, minf(carry, v0 + LIFT_PUSH * DT))
		# A coaster's boats in a splash pool: the water drags at the hulls.
		if pools and v > 0.0 and _on_pool(front - 0.5 * span):
			v = maxf(0.0, v - SPLASH_HULL * v0 * v0 * DT)
		if _tk_powered:
			v = _driven(v0, _drive_target(front - 0.5 * span), DRIVE_PUSH, DRIVE_BRAKE)
		elif _tk_current and absf(a) < LEVEL_PULL and flags & TrackSegment.FLAG_LIFT == 0:
			v = _water(v0, _on_pool(front - 0.5 * span))
	var in_station: bool = false
	if tr.phase == TrackTrain.Phase.DEPART:
		in_station = true
		var leave_at: float = segments[0].length
		if tr.stop > 0 and tr.stop <= _stop_last.size():
			leave_at = _starts[_stop_last[tr.stop - 1] + 1]
		if rear < leave_at:
			v = maxf(v, minf(STATION_SPEED, maxf(v0, 0.0) + STATION_PUSH * DT))
		else:
			tr.phase = TrackTrain.Phase.RUN
	# The station's tyres along the level track after the platform push a
	# train that moves on, never one rolling back.
	if tr.phase == TrackTrain.Phase.RUN and not tr.towed and v0 >= 0.0 and rear >= 0.0 and rear < _tyre_end:
		v = maxf(v, minf(STATION_SPEED, v0 + STATION_PUSH * DT))
	var holding: bool = false
	if tr.phase == TrackTrain.Phase.ARRIVE:
		in_station = true
		var d: float = stop_point() - front
		var target_v: float = minf(STATION_SPEED, sqrt(2.0 * STOP_DECEL * maxf(d, 0.0)))
		if tr.towed:
			v = minf(v, TOW_SPEED)
		if v > target_v:
			# The train the brake fault let through comes to a normal stop at
			# the mark however fast it comes (DESIGN 9.10): the platform
			# brakes as hard as it must to get there.
			var grip: float = STATION_BRAKE
			if k == fault_train and d > 0.0:
				grip = maxf(grip, (v * v - target_v * target_v) / (2.0 * d))
			v = maxf(target_v, v - grip * DT)
		elif v < target_v:
			v = minf(target_v, maxf(v, 0.0) + STATION_PUSH * DT)
		# A train on its slow last approach stops at the mark. A fast one runs
		# past it, still braking, and crashes if it reaches the platform end.
		if d > 0.0 and v <= 0.5 and front + v * DT >= stop_point() - 0.0005:
			tr.front = stop_point()
			_arrive(k)
			return
		if d <= 0.0 and v <= 0.001:
			_arrive(k)
			return
	# A launch right after the platform holds a train that is still leaving.
	elif not _tk_shuttle and (tr.phase == TrackTrain.Phase.RUN or (tr.phase == TrackTrain.Phase.DEPART and _hold_kind[_next_hold(front)] == HOLD_LAUNCH)):
		holding = _hold(k, front)
		if holding:
			var h: int = _next_hold(front)
			var dist: float = maxf(0.0, _hold_at[h] - front)
			var cap: float = sqrt(2.0 * HOLD_DECEL * dist)
			if v > cap:
				# The train the brake fault let through stops on the trapdoor
				# however fast it comes: its own brakes grip as hard as they must.
				var grip: float = HOLD_GRIP
				if h == _tilt_hold and k == fault_train and dist > 0.0:
					grip = maxf(grip, (v * v - cap * cap) / (2.0 * dist))
				elif _hold_kind[h] == HOLD_BLOCK and dist >= 0.001:
					# A block brake holding a train back from another train never
					# lets it past its mark. With the trim, while the train is faster
					# than the release speed, or against its tyres' push while it is
					# slower, it stops a train from up to sqrt(2 (HOLD_GRIP + trim) d)
					# at d meters to the mark, as it always did. A faster train it
					# stops evenly at the mark, at v^2 / 2d in all, and the ride
					# remembers the hardest such stop for its warning, the release
					# speed above the train's or not. A slow train on the profile the
					# tyres push on, and in the last millimeter the hold stops it as
					# before. Held for a breakdown with the block past it free, a
					# train too fast to stop goes on to the next mark.
					var need: float = v * v / (2.0 * dist) - trim
					if need > HOLD_GRIP and not _block_free(h, k):
						grip = need
						var g: float = (need + trim) / GRAVITY
						if g > hard_stop_g:
							hard_stop_g = g
							hard_stop_seg = segment_at(_hold_from[h])
				v = maxf(cap, v - grip * DT)
			elif h == _tilt_hold:
				# The trapdoor's tyres bring a slow train on to its mark.
				var creep: float = minf(cap, float(BLOCK_RELEASE) / 10.0)
				if v < creep:
					v = minf(creep, maxf(v, 0.0) + LIFT_PUSH * DT)
			# A lift chain stops, and launch motors hold the train against their
			# own push, so those stop at the mark however they came.
			if dist < 0.001 or _hold_kind[h] == HOLD_LIFT or _hold_kind[h] == HOLD_LAUNCH:
				v = maxf(0.0, minf(v, cap))
	# A race kart on its way to the grid stops there (DESIGN 9.5).
	if race and tr.grid and tr.phase != TrackTrain.Phase.ARRIVE:
		in_station = true
		var to_grid: float = grid_point() - front
		var grid_v: float = sqrt(2.0 * HOLD_DECEL * maxf(to_grid, 0.0))
		if v > grid_v:
			v = maxf(grid_v, v - HOLD_GRIP * DT)
		if to_grid < 0.001 or (v <= 0.5 and front + v * DT >= grid_point() - 0.0005):
			v = 0.0
	# A transport ride stops at each platform on its way (DESIGN 9.5).
	if tr.phase == TrackTrain.Phase.RUN and not _stop_at.is_empty() and not tr.towed:
		var s: int = _next_stop(front)
		if s >= 0:
			var to_stop: float = _stop_at[s] - front
			var stop_v: float = sqrt(2.0 * STOP_DECEL * maxf(to_stop, 0.0))
			if v > stop_v:
				v = maxf(stop_v, v - STATION_BRAKE * DT)
				in_station = true
			if v <= 0.5 and front + v * DT >= _stop_at[s] - 0.0005:
				tr.front = _stop_at[s]
				_stop(k, s + 1)
				return
	# Keep the gap to the vehicle ahead: slow to stop short of it.
	var spaced: bool = false
	if spacing > 0.0 and trains.size() > 1:
		var room: float = _gap_ahead(k) - spacing
		var cap_v: float = sqrt(2.0 * SPACE_DECEL * maxf(room, 0.0))
		if v > cap_v:
			v = maxf(0.0, cap_v)
			spaced = true
	# A shuttle's pass changes each time the train turns round.
	if _tk_shuttle and tr.pass_no >= 1 and ((v < 0.0 and tr.pass_no % 2 == 1) or (v > 0.0 and tr.pass_no % 2 == 0)):
		tr.pass_no += 1
	var start_seg: int = at_front
	var moved: float = front + v * DT
	var accel: float = (v - v0) / DT
	tr.speed = v
	tr.accel = accel
	if moved >= _total:
		moved -= _total
		# A racing kart with laps to go runs on through the station. Over
		# the line on its last lap it has finished: its place.
		if race and tr.laps_left > 1 and not held and tr.phase == TrackTrain.Phase.RUN:
			tr.laps_left -= 1
		elif tr.phase == TrackTrain.Phase.RUN:
			if tr.laps_left > 0:
				tr.laps_left = 0
				race_finished += 1
				tr.place = race_finished
			tr.phase = TrackTrain.Phase.ARRIVE
	elif moved < 0.0:
		moved += _total
	tr.front = moved
	if brake_fault:
		_brake_fault_step(k, front, v * DT)
	if tr.dispatched:
		tr.lap_time += DT
	if k == 0 and _lap.active:
		_measure(tr, accel, span)
	# Hazards.
	# Over the end of a trapdoor that has not let the train go: a train too
	# fast for its brakes runs into the end stop.
	if _tilt_seg >= 0 and v > 0.0 and not (k == tilt_train and tilt_phase == TILT_LETGO) and _passes(front, v * DT, _starts[_tilt_seg + 1]):
		_fault(k, Hazard.CRASHED, _tilt_seg)
		return
	if tr.phase == TrackTrain.Phase.ARRIVE and moved > segments[0].length and v > OVERRUN_SPEED:
		if hazard == Hazard.NONE:
			_overrun = true
		_fault(k, Hazard.CRASHED, 0)
		return
	if _tk_shuttle:
		# Never across the far end of either spike.
		var past: float = fposmod(moved - shuttle_gap(), _total)
		if past > 0.0 and past < span:
			_off_end = true
			_fault(k, Hazard.CRASHED, front_count if v > 0.0 else front_count + 1)
			return
		# Towed back from the front pieces: home at the stop mark.
		if tr.towed and v < 0.0 and moved <= stop_point() and front > stop_point() - 0.001:
			tr.front = stop_point()
			_arrive(k)
			return
	if v < 0.0 and segment_at(moved) != start_seg and not _tk_shuttle:
		# Named by the piece it rolled back from: the climb it did not make.
		_fault(k, Hazard.ROLLED_BACK, start_seg)
		return
	var exempt: bool = in_station or holding or spaced or tr.towed or flags & (TrackSegment.FLAG_LIFT | TrackSegment.FLAG_BLOCK | TrackSegment.FLAG_STATION | TrackSegment.FLAG_LAUNCH) != 0
	if _tk_shuttle:
		# Nothing holds a shuttle train on the way, so standing still anywhere
		# but the station is a stall.
		exempt = in_station or tr.towed or tr.phase == TrackTrain.Phase.STATION
	if absf(v) < STALL_SPEED and not exempt:
		tr.stall += DT
		if tr.stall >= STALL_TIME:
			if _tk_shuttle and held:
				# A breakdown stopped the launch: the train is towed home.
				tr.towed = true
				tr.stall = 0.0
				return
			_fault(k, Hazard.STALLED)
			return
	else:
		tr.stall = 0.0
	if test_state == TestState.RUNNING:
		var top_speed: float = _tk_top
		if absf(v) > top_speed:
			_fault(k, Hazard.TOO_FAST)
			return
		if tr.lap_time > MAX_LAP:
			test_state = TestState.FAILED
			hazard_segment = segment_at(moved)


## A shuttle's launch motors: on the way out (pass 1) they push forward and
## on the way back through the station (pass 2) backward, up to the launch
## speed; heading home (pass 3 on) they slow the train to the station's
## speed. While the line is held (a breakdown) they push nothing, so a
## running train coasts home.
func _shuttle_launch(tr: TrackTrain, v: float, v0: float) -> float:
	if tr.pass_no >= 3 or tr.pass_no == 0:
		return move_toward(v, clampf(v, -STATION_SPEED, STATION_SPEED), BRAKE_DECEL * DT)
	if held:
		return v
	if tr.pass_no == 1 and v0 >= 0.0:
		return maxf(v, minf(launch_speed, maxf(v0, 0.0) + launch_push * DT))
	if tr.pass_no == 2 and v0 <= 0.0:
		return minf(v, maxf(-launch_speed, minf(v0, 0.0) - launch_push * DT))
	return v


## A shuttle's brakes and block brakes slow a train only on its way home
## (pass 3 on), whichever way it moves. On the way out and back they stand
## open, so the train keeps its speed for the spikes.
func _shuttle_brakes(tr: TrackTrain, flags: int, at_rear: int, at_front: int, v: float) -> float:
	if tr.pass_no == 1 or tr.pass_no == 2:
		return v
	var target: float = 0.0
	if flags & TrackSegment.FLAG_BRAKE != 0:
		target = _brake_from(at_rear, at_front, TrackSegment.FLAG_BRAKE, DEFAULT_BRAKE)
	elif flags & TrackSegment.FLAG_BLOCK != 0:
		target = _brake_from(at_rear, at_front, TrackSegment.FLAG_BLOCK, BLOCK_RELEASE)
	else:
		return v
	if absf(v) > target:
		v = move_toward(v, signf(v) * target, BRAKE_DECEL * DT)
	return v


## True when the last failed test ended with a shuttle train running off the
## far end of a spike. Pure.
func ran_off_end() -> bool:
	return _off_end or fail_off_end


## True when the train must stop at the next hold point ahead: the line is
## held, or the block past it holds another train.
func _hold(k: int, front: float) -> bool:
	if _hold_at.size() <= 1 and not held:
		return false
	# One train with no trapdoor, the line not held: no block holds it
	# (_block_free), so the hold point ahead is not looked for.
	if trains.size() <= 1 and not held and _tilt_hold < 0:
		return false
	var h: int = _next_hold(front)
	if h <= 0:
		return false
	if front < _hold_from[h] - 0.001:
		return false
	# The trapdoor holds every train at its mark until it has tipped it and
	# lets it go, breakdown or not: once tipped, it always finishes.
	if h == _tilt_hold:
		return not (tilt_train == k and tilt_phase == TILT_LETGO)
	# The brake fault: its failed block brake holds nobody, and a train it let
	# into an occupied block stops for nothing until it meets a train.
	if k == fault_train and (fault_into or (fault_seg >= 0 and h == _fault_hold())):
		return false
	return held or not _block_free(h, k)


## The first hold point at or ahead of a front distance, other than the
## station; 0 when none is left before the station.
func _next_hold(front: float) -> int:
	for h: int in range(1, _hold_at.size()):
		if _hold_at[h] >= front - 0.001:
			return h
	return 0


## Stops a train at platform station s, partway round its lap.
func _stop(k: int, s: int) -> void:
	var tr: TrackTrain = trains[k]
	tr.phase = TrackTrain.Phase.STATION
	tr.stop = s
	tr.speed = 0.0
	tr.accel = 0.0
	tr.stall = 0.0
	tr.stopped = true


func _arrive(k: int) -> void:
	var tr: TrackTrain = trains[k]
	tr.phase = TrackTrain.Phase.STATION
	tr.stop = 0
	tr.pass_no = 0
	tr.speed = 0.0
	tr.stall = 0.0
	tr.towed = false
	if k == fault_train:
		# The train the brake fault let through has stopped at the station:
		# the fault is over, even with its last car still on the run.
		_end_brake_fault()
	if tr.dispatched:
		tr.dispatched = false
		tr.returned = true
		tr.laps += 1
		if k == 0 and _lap.active:
			measurements = _lap.finish(_total, tr.lap_time, max_height())
			measurements.flips = seat_flips()


## Stops a train for good until the ride is repaired. at is the piece to
## name in the reason; by default the one under the train's front.
func _fault(k: int, kind: Hazard, at: int = -1) -> void:
	var tr: TrackTrain = trains[k]
	tr.frozen = true
	tr.speed = 0.0
	# A fault stops the line itself, so a brake fault has nothing left to do.
	_end_brake_fault()
	if hazard == Hazard.NONE:
		hazard = kind
		hazard_segment = at if at >= 0 else segment_at(tr.front)
	if test_state == TestState.RUNNING:
		if fail_hazard == Hazard.NONE:
			fail_hazard = kind
			fail_overrun = kind == Hazard.CRASHED and _overrun
			fail_off_end = kind == Hazard.CRASHED and _off_end
			if kind == Hazard.ROLLED_BACK or kind == Hazard.STALLED:
				# The lap knows how high the first train got on this climb
				# before it stopped; another train is where it stopped.
				_fail_reach = _lap.high() if k == 0 and _lap.active else _height(tr.front - 0.5 * train_length())
		test_state = TestState.FAILED


## Two trains meeting is a crash (DESIGN 9.12). span is train_length().
func _check_meet(span: float) -> void:
	if spacing > 0.0:
		return
	var near: float = span - 0.01
	var n: int = trains.size()
	for i: int in n:
		var at: float = trains[i].front
		for j: int in range(i + 1, n):
			var d: float = fposmod(trains[j].front - at, _total)
			if d < near or _total - d < near:
				_fault(i, Hazard.CRASHED)
				_fault(j, Hazard.CRASHED)


# The brake fault (B7, DESIGN 9.10) ------------------------------------------

## One train's substep under the brake fault, after it moved dist meters on
## from front. The first train whose front reaches a run of brakes or block
## brakes takes the fault. When its front passes the run's block hold point
## into a block that holds another train, the two will meet (fault_into).
## When its last car leaves the run, the fault is over.
func _brake_fault_step(k: int, front: float, dist: float) -> void:
	if fault_train < 0:
		var s: int = segment_at(front + dist)
		if s > 0 and segments[s].flags & FAULT_FLAGS != 0 and segments[s - 1].flags & FAULT_FLAGS == 0 and _passes(front, dist, _starts[s]):
			fault_train = k
			fault_seg = s
		return
	if k != fault_train or fault_seg < 0:
		return
	var h: int = _fault_hold()
	if h > 0 and _passes(front, dist, _hold_at[h]) and not _block_free(h, k):
		fault_into = true
	if _passes(front - train_length(), dist, _starts[_fault_last() + 1]):
		brake_fault = false
		fault_seg = -1


## Ends the brake fault and forgets its train.
func _end_brake_fault() -> void:
	brake_fault = false
	fault_train = -1
	fault_seg = -1
	fault_into = false


## True when some piece after the platform has brakes or block brakes.
func _has_brakes() -> bool:
	for i: int in range(1, segments.size()):
		if segments[i].flags & FAULT_FLAGS != 0:
			return true
	return false


## True when a stretch of track dist meters long from a point reaches over a
## mark: the mark may be the point itself but not the stretch's far end, so a
## train passing a mark in steps passes it once.
func _passes(from: float, dist: float, mark: float) -> bool:
	return dist > 0.0 and _total > 0.0 and fposmod(mark - from, _total) < dist


## The last piece of the run of brakes the brake fault failed.
func _fault_last() -> int:
	var last: int = maxi(fault_seg, 1)
	while last + 1 < segments.size() and segments[last + 1].flags & FAULT_FLAGS != 0:
		last += 1
	return last


## The block hold point on the run the brake fault failed, or 0 when the run
## has none (plain brakes) or there is no run.
func _fault_hold() -> int:
	if fault_seg < 1:
		return 0
	var a: float = _starts[fault_seg]
	var b: float = _starts[_fault_last() + 1]
	for h: int in range(1, _hold_at.size()):
		if _hold_kind[h] == HOLD_BLOCK and _hold_from[h] >= a - 0.001 and _hold_from[h] < b:
			return h
	return 0


# The test --------------------------------------------------------------------

func _test_dispatch() -> void:
	if _all_lapped():
		return
	for k: int in trains.size():
		if trains[k].phase == TrackTrain.Phase.STATION and can_dispatch(k):
			var first: bool = k == 0 and trains[k].laps == 0 and trains[k].stop == 0
			dispatch(k)
			if first:
				var tr: TrackTrain = trains[k]
				_lap.begin(_height(tr.front - 0.5 * train_length()), segments.size())
				_tested = _lap
				_tested_version = version
			return


func _all_lapped() -> bool:
	for tr: TrackTrain in trains:
		if tr.laps < 1:
			return false
	return true


func _test_check() -> void:
	if test_state != TestState.RUNNING:
		return
	if _all_lapped() and measurements != null:
		var rated: Dictionary = TrackRatings.compute(measurements, def.track if def != null else {}, 0.0)
		excitement = int(rated["excitement"])
		intensity = int(rated["intensity"])
		nausea = int(rated["nausea"])
		why = rated["why"]
		test_state = TestState.PASSED
		return
	if _test_time > MAX_LAP * float(trains.size() + 1):
		test_state = TestState.FAILED


## One sample of the first train's lap at the middle of the train. span is
## train_length(). On a closed track that is not a chairlift, rider_g and
## frame_at_distance find the same segment and frame, so they are found once
## here, looked for first where the middle was a substep ago (TrackTrain.
## mid_seg). Only in a tick's substeps (step()), which set what it reads
## (_tk_pool, _tk_swing, _overbank): from anywhere else those would be the
## last tick's.
func _measure(tr: TrackTrain, accel: float, span: float) -> void:
	var mid: float = tr.front - 0.5 * span
	var pool: bool = _tk_pool and _on_pool(mid)
	if line or not _closed:
		var g0: Vector2 = _rider_g(mid, tr.speed, accel)
		var f0: Transform3D = frame_at_distance(mid)
		var i0: int = segment_at(mid)
		_lap.sample(DT, tr.speed, g0.x, g0.y, f0.origin.y, _lap_up(i0, f0.basis.y.y), pool, i0)
		return
	var w: float = _wrap(mid)
	var i: int = _search_near(w, tr.mid_seg)
	tr.mid_seg = i
	var seg: TrackSegment = segments[i]
	var at: float = w - _starts[i]
	var f: Transform3D = _frame_on(i, at)
	var g: Vector2 = _felt(seg, at, f, tr.speed, accel, 0.0, _tk_swing)
	_lap.sample(DT, tr.speed, g.x, g.y, f.origin.y, 1.0 if _overbank[i] == 1 else f.basis.y.y, pool, i)


## The rail's up (its y) as the lap counts inversions. A turn that leans past
## upright, the overbanked turn, is no inversion: riders and record books do
## not count one. On it the lap sees the rail upright.
func _lap_up(i: int, up_y: float) -> float:
	_segment_flags()
	if i >= 0 and i < _overbank.size() and _overbank[i] == 1:
		return 1.0
	return up_y


## What a rider in the middle of a train feels right now, in g: x is
## vertical (1 sitting still, more pushes into the seat), y is sideways
## (positive pushes to the rider's right). Not averaged.
func rider_g(train: int) -> Vector2:
	if train < 0 or train >= trains.size() or segments.is_empty():
		return Vector2(1.0, 0.0)
	var tr: TrackTrain = trains[train]
	return _rider_g(tr.front - 0.5 * train_length(), tr.speed, tr.accel)


## Felt force = (acceleration - gravity) / g in the rider's frame:
## acceleration = a along the track + v^2 x curvature toward the bend.
func _rider_g(d: float, v: float, accel: float) -> Vector2:
	var w: float = _wrap(d)
	var wheel: float = 0.0
	if line and _closed:
		# Round a station's wheel the chair is pushed out: v^2 / r sideways.
		if (w > _line_len and w <= _line_len + PI * CABLE_R) or w > 2.0 * _line_len + PI * CABLE_R:
			wheel = v * v / CABLE_R / GRAVITY
		w = _line_u(w)
	var i: int = segment_at(w)
	var seg: TrackSegment = segments[i]
	var at: float = w - _starts[i]
	return _felt(seg, at, _frame_on(i, at), v, accel, wheel, swings())


## rider_g at a point of a segment whose frame f is known. wheel is the push
## round a chairlift station's wheel; swing is swings(), asked by the caller.
func _felt(seg: TrackSegment, at: float, f: Transform3D, v: float, accel: float, wheel: float, swing: bool) -> Vector2:
	var felt: Vector3 = -f.basis.z * accel + seg.curvature_at(at) * (v * v) + Vector3(0.0, GRAVITY, 0.0)
	var g_vert: float = felt.dot(f.basis.y) / GRAVITY
	var g_lat: float = felt.dot(f.basis.x) / GRAVITY + wheel
	if swing:
		# The car hangs free and swings out until the push is in the seat,
		# as far as it can swing. Riders feel the swing as the sideways part
		# of the ride: sin of the swing angle, under 1 g however far it goes,
		# plus whatever push is left past the swing (RATINGS 2).
		var phi: float = clampf(atan2(g_lat, maxf(g_vert, 0.0)), -MAX_SWING, MAX_SWING)
		return Vector2(g_vert * cos(phi) + g_lat * sin(phi), g_lat * cos(phi) - g_vert * sin(phi) + sin(phi))
	return Vector2(g_vert, g_lat)


## The speed the train has when its middle reaches the front end of the
## track, by guess(), or 0 when it would stop on the way. The closing search
## uses it to keep its curves gentle at speed.
func end_speed() -> float:
	return float(guess()["speed"])


## A guess at how a train runs from the station to the front end, and on
## over one more piece when one is given (UX 4.10, DESIGN 10.8). It moves the
## whole train the way _move() does: gravity on the train's mean height,
## friction and drag, the platform's push while the rear is on it, the block
## brakes' tyres on the level after them and the lift's drive after the
## chain (_carry_at), the chain while any car is on a lift, and trim and block brakes while any car is on
## them, and launch motors while any car is on a launch piece. Past the end
## the track is taken as level. No rollbacks.
## Returns {"speed": m/s when the train's middle reaches the front end, 0
## when it stops first; "stalls": true when it stops before its middle
## reaches the end of the extra piece, or of the track; and what a rider in
## the middle of the train feels on the extra piece, at a point with no
## averaging: "g_lat" the most sideways, "g_vert" the most and "g_vert_min"
## the least vertical, in g}.
## The walk until the front reaches the end is the same for every extra
## piece, so it is kept until the track changes (the builder asks for up to
## a dozen guesses on one tap). That memo is not saved and never changes a
## result.
func guess(extra: TrackPiece = null, extra_lift: bool = false) -> Dictionary:
	var out: Dictionary = {"speed": 0.0, "stalls": true, "g_lat": 0.0, "g_vert": 1.0, "g_vert_min": 1.0, "stall_at": -1}
	if segments.is_empty() or front_count >= segments.size() or _starts.size() != segments.size() + 1:
		return out
	var span: float = train_length()
	var half: float = 0.5 * span
	var built: float = _starts[front_count + 1]
	var goal: float = built + (extra.length if extra != null else 0.0)
	var h_end: float = segments[front_count].height_at(segments[front_count].length)
	var key: PackedFloat64Array = PackedFloat64Array([version, front_count, segments.size(), cars, lift_speed, friction, drag, launch_speed, launch_push])
	var memo: bool = (not _plan or guess_memo) and key == _guess_key
	var front: float = _guess_front if memo else stop_point()
	var v2: float = _guess_v2 if memo else STATION_SPEED * STATION_SPEED
	# The station's tyres (see _tyre_end), over the extra piece too when it
	# is level and they reach the end of the track.
	var tyres: float = _tyre_end
	if extra != null and drive == "" and not line and not race and _tyre_end >= built - 0.001 and level_piece(extra):
		tyres = goal
	# The block brakes' drive tyres (see _carry_at), over the extra piece too
	# when it is level and the track ends on their stretch (end_carry). The
	# lift's drive, when the track ends on it, over the extra piece up to
	# where it goes down (_find_lift_carry).
	var carry_x: float = 0.0
	var carry_to: float = goal
	var lift_x: float = end_lift_carry() if extra != null and not extra_lift else 0.0
	if lift_x > 0.0 and not extra.turns_over() and extra.family != "tilt":
		carry_x = lift_x * lift_x
		if extra.slope_in < 0 or extra.slope_out < 0:
			carry_to = built + _piece_crest(extra)
	elif extra != null and not extra_lift and level_piece(extra):
		var ec: float = end_carry()
		carry_x = ec * ec
	if v2 <= 0.0:
		out["stall_at"] = _guess_stall
		return out
	# Pieces under the front and rear height samples, and under the train,
	# with what those last are: their flags, and the lowest trim and block
	# brake speeds among them.
	var kf: int = 0
	var kr: int = 0
	var ri: int = -1
	var fi: int = -1
	var fi_pool: bool = false
	var on_built: int = 0
	var trim: float = 1.0e9
	var block: float = 1.0e9
	var passed: bool = false
	var side: float = 0.0
	var hi: float = -1.0e9
	var lo: float = 1.0e9
	while front - half < goal:
		var next: float = front + GUESS_STEP
		if next > built and not memo and (not _plan or guess_memo):
			_guess_key = key
			_guess_front = front
			_guess_v2 = v2
			memo = true
		# The train's mean height changes by what enters at the front less
		# what leaves at the rear. The rest, as in _move(), depends on where
		# the train is when the step starts.
		var xf: float = front + 0.5 * GUESS_STEP
		var xr: float = xf - span
		while kf < front_count and _starts[kf + 1] <= xf:
			kf += 1
		while kr < front_count and _starts[kr + 1] <= xr:
			kr += 1
		var dh: float = (_guess_h(kf, xf, built, h_end, extra) - _guess_h(kr, xr, built, h_end, extra)) * GUESS_STEP / span
		v2 -= 2.0 * (GRAVITY * dh + (friction + drag * maxf(v2, 0.0)) * GUESS_STEP)
		# Powered vehicles hold their speed; on the level a current pushes a
		# slow boat up to its speed and the water slows a fast one to it.
		if drive == "powered":
			v2 = drive_speed * drive_speed
		elif drive == "current" and absf(GRAVITY * dh) < LEVEL_PULL * GUESS_STEP:
			# As in _water(), by v^2: d(v^2) = 2 a ds. The piece under the
			# front stands for the one under the boat.
			var d2: float = drive_speed * drive_speed
			if v2 > d2:
				var pool: bool = extra.family == "splash_pool" if front > built and extra != null else fi >= 0 and fi_pool
				v2 = maxf(d2, v2 - 2.0 * water_brake(sqrt(v2) - drive_speed, pool) * GUESS_STEP)
			else:
				v2 = minf(d2, v2 + 2.0 * CURRENT_PUSH * GUESS_STEP)
		elif drive == "" and (extra.family == "splash_pool" if front > built and extra != null else fi >= 0 and fi_pool):
			# As in _move(): a coaster's boats in a splash pool, by v^2.
			v2 -= 2.0 * SPLASH_HULL * maxf(v2, 0.0) * GUESS_STEP
		var rear: float = front - span
		var r_at: int = maxi(ri, 0)
		while r_at < front_count and _starts[r_at + 1] <= rear:
			r_at += 1
		var f_at: int = maxi(fi, 0)
		while f_at < front_count and _starts[f_at + 1] < front:
			f_at += 1
		if r_at != ri or f_at != fi:
			ri = r_at
			if f_at != fi and drive != "powered":
				var under: TrackPiece = TrackCatalog.piece(segments[f_at].piece)
				fi_pool = under != null and under.family == "splash_pool"
			fi = f_at
			on_built = 0
			trim = 1.0e9
			block = 1.0e9
			for i: int in range(ri, fi + 1):
				var s: TrackSegment = segments[i]
				on_built |= s.flags
				if s.flags & (TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_BLOCK) != 0:
					var fallback: int = DEFAULT_BRAKE if s.flags & TrackSegment.FLAG_BRAKE != 0 else BLOCK_RELEASE
					var b: float = float(s.brake_speed if s.brake_speed > 0 else fallback) / 10.0
					if s.flags & TrackSegment.FLAG_BRAKE != 0:
						trim = minf(trim, b)
					if s.flags & TrackSegment.FLAG_BLOCK != 0:
						block = minf(block, b)
		var on: int = on_built if rear < built else 0
		if extra_lift and front > built:
			on |= TrackSegment.FLAG_LIFT
		if rear < tyres:
			v2 = maxf(v2, STATION_SPEED * STATION_SPEED)
		if (carry_x > 0.0 or not _carry_at.is_empty()) and on & TrackSegment.FLAG_BLOCK == 0:
			var c2: float = _carry2(rear) if rear < built else (carry_x if rear < carry_to else 0.0)
			v2 = maxf(v2, minf(c2, trim * trim) if on & TrackSegment.FLAG_BRAKE != 0 else c2)
		if on & TrackSegment.FLAG_LIFT != 0:
			v2 = maxf(v2, lift_speed * lift_speed)
		if on & TrackSegment.FLAG_LAUNCH != 0 and v2 < launch_speed * launch_speed:
			v2 = minf(launch_speed * launch_speed, maxf(v2, 0.0) + 2.0 * launch_push * GUESS_STEP)
		if on & TrackSegment.FLAG_BRAKE != 0 and v2 > trim * trim:
			v2 = maxf(trim * trim, v2 - 2.0 * BRAKE_DECEL * GUESS_STEP)
		if on & TrackSegment.FLAG_BLOCK != 0:
			v2 = maxf(block * block, v2 - 2.0 * BRAKE_DECEL * GUESS_STEP) if v2 > block * block else block * block
		if v2 <= 0.0:
			# Where it stops: the built piece under the front, or the extra
			# piece (front_count + 1).
			var stop: int = maxi(fi, 0) if front < built else front_count + 1
			if not memo and (not _plan or guess_memo):
				_guess_key = key
				_guess_v2 = 0.0
				_guess_stall = stop
			out["stall_at"] = stop
			return out
		front = next
		var mid: float = front - half
		if not passed and mid >= built:
			out["speed"] = sqrt(v2)
			passed = true
		if extra != null and mid >= built and mid <= goal:
			var at: int = clampi(int((mid - built) / extra.step), 0, extra.pos.size() - 1)
			var q: Vector4 = extra.rot[at]
			var basis: Basis = Basis(Quaternion(q.x, q.y, q.z, q.w))
			var felt: Vector3 = extra.curv[at] * v2 + Vector3(0.0, GRAVITY, 0.0)
			side = maxf(side, absf(felt.dot(basis.x)) / GRAVITY)
			hi = maxf(hi, felt.dot(basis.y) / GRAVITY)
			lo = minf(lo, felt.dot(basis.y) / GRAVITY)
	if hi >= lo:
		out["g_lat"] = side
		out["g_vert"] = hi
		out["g_vert_min"] = lo
	out["stalls"] = false
	return out


## A guess at how the first train's test lap ends on this closed track, for
## the excitement guess of a finish (DESIGN 10.8): from when the front of
## the train comes onto piece from at v m/s, with the lap so far as state
## holds it (TrackLap.front_state), to its stop at the platform. It moves
## the train as guess() does, GUESS_STEP meters at a time: gravity on the
## train's mean height, friction and drag, the chain, launch motors, trim
## and block brakes, the block and lift drives' tyres and the station's.
## On the platform it brakes and stops the train as _move() does, WALK_DT
## seconds at a time. The rider in the middle of the train is measured as
## the test lap measures (TrackLap.walk_sample). No holds, no rollbacks, no
## other train. Returns what the lap would measure, or null where the train
## stops or runs off the platform's end, or where the walk does not know
## the track (RestState.said). The same walk a slice at a time:
## rest_begin(), rest_on(). Pure, caches aside.
func lap_rest(from: int, v: float, state: PackedFloat64Array) -> RideMeasurements:
	var w: RestState = rest_begin(from, v, state)
	rest_on(w, 1 << 30)
	return w.out


## What a lap_rest() walk knows between slices (rest_begin, rest_on).
class RestState extends RefCounted:
	## Once done: what the lap would measure; null when the walk says no
	## more than said does.
	var out: RideMeasurements = null
	## Once done with out null, why: "stops" when the train stops or rolls
	## back (stop_at: the piece under its front then), "over" when it runs
	## off the platform's end too fast, "cant" where the walk does not know
	## the track: a line, a shuttle, a race, a powered or floating drive,
	## seats that spin, a splash pool or the trapdoor from piece from on, or
	## a lap too long to walk (WALK_MOST steps).
	var said: String = ""
	var stop_at: int = -1
	var done: bool = false
	## The steps walked so far, on the way and on the platform.
	var steps: int = 0
	var lap: TrackLap = null
	var span: float = 0.0
	var half: float = 0.0
	var front: float = 0.0
	var v2: float = 0.0
	## On the platform at the end (ARRIVE in _move()): front from the
	## platform's start, the speed, the stop mark.
	var home: bool = false
	var speed: float = 0.0
	var stop: float = 0.0
	## The speed the train came onto the platform at, in m/s, or -1 before.
	var came: float = -1.0
	## The flags under the train and the lowest trim and block brake speeds
	## among its pieces, from the piece under the rear (ri) to the front's
	## (fi); the piece under the middle (mi).
	var ri: int = -1
	var fi: int = -1
	var on: int = 0
	var trim: float = 1.0e9
	var block: float = 1.0e9
	var mi: int = 0


## The start of a lap_rest(from, v, state) walk, to go on with rest_on() a
## slice at a time. Pure, caches aside.
func rest_begin(from: int, v: float, state: PackedFloat64Array) -> RestState:
	var w: RestState = RestState.new()
	if not _closed or line or race or shuttle() or drive != "" or seat_spin() or from < 1 or from >= segments.size() \
			or _starts.size() != segments.size() + 1 or state.size() != TrackLap.FRONT_STATE or v <= 0.0:
		return _rest_said(w, "cant", -1)
	_segment_flags()
	for i: int in range(from, segments.size()):
		if _pool[i] == 1 or i == _tilt_seg:
			return _rest_said(w, "cant", -1)
	w.lap = TrackLap.new()
	w.lap.resume(state)
	w.span = train_length()
	w.half = 0.5 * w.span
	w.front = _starts[from]
	w.v2 = v * v
	w.mi = from
	return w


## Goes on with walk w for up to steps more of its steps. True once it is
## done, with lap_rest()'s result in w.out. The numbers are the same
## however the walk is sliced. Pure but for w, caches aside.
func rest_on(w: RestState, steps: int) -> bool:
	if w.done:
		return true
	var lap: TrackLap = w.lap
	var span: float = w.span
	var half: float = w.half
	var front: float = w.front
	var v2: float = w.v2
	var speed: float = w.speed
	var ri: int = w.ri
	var fi: int = w.fi
	var on: int = w.on
	var trim: float = w.trim
	var block: float = w.block
	var mi: int = w.mi
	var lift2: float = lift_speed * lift_speed
	var launch2: float = launch_speed * launch_speed
	var station2: float = STATION_SPEED * STATION_SPEED
	var taken: int = 0
	while taken < steps:
		if not w.home and front >= _total:
			# On the platform (ARRIVE in _move()): braked to STATION_SPEED, and
			# from there slowed to the stop mark.
			w.home = true
			front -= _total
			speed = sqrt(v2)
			w.came = speed
			w.stop = stop_point()
		taken += 1
		w.steps += 1
		if w.steps > WALK_MOST:
			return _rest_said(w, "cant", -1).done
		if not w.home:
			var ds: float = GUESS_STEP
			var v2_0: float = v2
			var xf: float = front + 0.5 * ds
			var dh: float = (_height(xf) - _height(xf - span)) * ds / span
			v2 -= 2.0 * (GRAVITY * dh + (friction + drag * maxf(v2, 0.0)) * ds)
			var rear: float = front + ds - span
			var r_at: int = _search_near(_wrap(rear), ri)
			var f_at: int = _search_near(_wrap(front + ds), fi)
			if r_at != ri or f_at != fi:
				ri = r_at
				fi = f_at
				on = _flags_from(ri, fi)
				trim = _brake_from(ri, fi, TrackSegment.FLAG_BRAKE, DEFAULT_BRAKE) if on & TrackSegment.FLAG_BRAKE != 0 else 1.0e9
				block = _brake_from(ri, fi, TrackSegment.FLAG_BLOCK, BLOCK_RELEASE) if on & TrackSegment.FLAG_BLOCK != 0 else 1.0e9
			if on & TrackSegment.FLAG_LIFT != 0:
				v2 = maxf(v2, minf(lift2, maxf(v2_0, 0.0) + 2.0 * LIFT_PUSH * ds))
			if on & TrackSegment.FLAG_LAUNCH != 0 and v2 < launch2:
				v2 = minf(launch2, maxf(v2, 0.0) + 2.0 * launch_push * ds)
			if on & TrackSegment.FLAG_BRAKE != 0 and v2 > trim * trim:
				v2 = maxf(trim * trim, v2 - 2.0 * BRAKE_DECEL * ds)
			if on & TrackSegment.FLAG_BLOCK != 0:
				if v2 > block * block:
					v2 = maxf(block * block, v2 - 2.0 * BRAKE_DECEL * ds)
				else:
					v2 = minf(block * block, maxf(v2, 0.0) + 2.0 * LIFT_PUSH * ds)
			elif not _carry_at.is_empty():
				var c2: float = _carry2(_wrap(rear))
				if c2 > 0.0:
					if on & TrackSegment.FLAG_BRAKE != 0:
						c2 = minf(c2, trim * trim)
					v2 = maxf(v2, minf(c2, maxf(v2_0, 0.0) + 2.0 * LIFT_PUSH * ds))
			# Leaving the platform, and on the station's tyres after it.
			if rear < segments[0].length or (rear >= 0.0 and rear < _tyre_end):
				v2 = maxf(v2, minf(station2, maxf(v2_0, 0.0) + 2.0 * STATION_PUSH * ds))
			if v2 <= 0.0:
				return _rest_said(w, "stops", _search_near(_wrap(front), fi)).done
			var vv: float = sqrt(v2)
			var dt: float = ds / maxf(0.5 * (sqrt(maxf(v2_0, 0.0)) + vv), 0.05)
			front += ds
			mi = _walk_sample(lap, front - half, vv, dt, mi)
			continue
		var d: float = w.stop - front
		var target: float = minf(STATION_SPEED, sqrt(2.0 * STOP_DECEL * maxf(d, 0.0)))
		var a: float = -GRAVITY * (_height(front) - _height(front - span)) / span
		var nv: float = speed
		if speed > 0.0:
			nv = speed + (a - friction - drag * speed * speed) * WALK_DT
			if nv < 0.0 and a >= 0.0:
				nv = 0.0
		elif absf(a) > friction:
			nv = (a - signf(a) * friction) * WALK_DT
		var r_on: int = segment_at(front - span)
		var f_on: int = segment_at(front)
		if r_on != ri or f_on != fi:
			ri = r_on
			fi = f_on
			on = _flags_from(ri, fi)
			trim = _brake_from(ri, fi, TrackSegment.FLAG_BRAKE, DEFAULT_BRAKE) if on & TrackSegment.FLAG_BRAKE != 0 else 1.0e9
			block = _brake_from(ri, fi, TrackSegment.FLAG_BLOCK, BLOCK_RELEASE) if on & TrackSegment.FLAG_BLOCK != 0 else 1.0e9
		if on & TrackSegment.FLAG_BRAKE != 0 and nv > trim:
			nv = maxf(trim, nv - BRAKE_DECEL * WALK_DT)
		if on & TrackSegment.FLAG_BLOCK != 0 and nv > block:
			nv = maxf(block, nv - BRAKE_DECEL * WALK_DT)
		if nv > target:
			nv = maxf(target, nv - STATION_BRAKE * WALK_DT)
		elif nv < target:
			nv = minf(target, maxf(nv, 0.0) + STATION_PUSH * WALK_DT)
		if (d > 0.0 and nv <= 0.5 and front + nv * WALK_DT >= w.stop - 0.0005) or (d <= 0.0 and nv <= 0.001):
			w.out = lap.finish(_total, lap.time, max_height())
			w.done = true
			return true
		var moved: float = front + nv * WALK_DT
		if nv < 0.0:
			return _rest_said(w, "stops", f_on).done
		if moved > segments[0].length and nv > OVERRUN_SPEED:
			return _rest_said(w, "over", 0).done
		front = moved
		speed = nv
		mi = _walk_sample(lap, front - half, speed, WALK_DT, mi)
	w.front = front
	w.v2 = v2
	w.speed = speed
	w.ri = ri
	w.fi = fi
	w.on = on
	w.trim = trim
	w.block = block
	w.mi = mi
	return false


## Walk w is over with nothing measured: why (RestState.said), and the
## piece the train stopped on, or -1.
static func _rest_said(w: RestState, said: String, at: int) -> RestState:
	w.said = said
	w.stop_at = at
	w.done = true
	w.out = null
	return w


## One step of a walk's lap (lap_rest) at the middle of the train, mid along
## the track, at v m/s for dt seconds. hint: the segment it was on last.
## Returns the one it is on.
func _walk_sample(lap: TrackLap, mid: float, v: float, dt: float, hint: int) -> int:
	var w: float = _wrap(mid)
	var i: int = _search_near(w, hint)
	var seg: TrackSegment = segments[i]
	var at: float = w - _starts[i]
	var f: Transform3D = seg.frame_at(at)
	var g: Vector2 = _felt(seg, at, f, v, 0.0, 0.0, swings())
	lap.walk_sample(dt, v, g.x, g.y, f.origin.y, _lap_up(i, f.basis.y.y))
	return i


## Rail height at x for guess(): on built piece k, on the extra piece past
## the front end, or level after that.
func _guess_h(k: int, x: float, built: float, h_end: float, extra: TrackPiece) -> float:
	if x < built or extra == null:
		return segments[k].height_at(x - _starts[k])
	return h_end + extra.height_at(x - built)


## What a walk_from() walk knows between slices (walk_begin, walk_on).
class WalkState extends RefCounted:
	var out: Dictionary = {"stalls": true, "stall_at": -1, "g_lat": 0.0, "g_vert": 1.0, "g_vert_min": 1.0, "speed": 0.0, "slowest": 0.0}
	var done: bool = false
	var span: float = 0.0
	var half: float = 0.0
	var built: float = 0.0
	var h_end: float = 0.0
	var watch: float = 0.0
	var front: float = 0.0
	var v2: float = 0.0
	var kf: int = 0
	var kr: int = 0
	var km: int = 0
	var ri: int = -1
	var fi: int = -1
	var fi_pool: bool = false
	var on_built: int = 0
	var trim: float = 1.0e9
	var block: float = 1.0e9
	var side: float = 0.0
	var hi: float = -1.0e9
	var lo: float = 1.0e9
	var slow2: float = 1.0e18


## The walk of guess() once over the whole track as it stands, with no extra
## piece: from the station until the middle of the train reaches the front
## end. The closing search judges a whole way home with it on a planning copy
## (TrackCloser), where one walk does what a guess per piece would. What a
## rider in the middle of the train feels is taken on every piece from index
## from on, at the point under the middle, with no averaging, as guess()
## takes it on its extra piece.
## Returns {"stalls": true when the train stops first, "stall_at": the piece
## under its front then, else -1; "g_lat" the most sideways, "g_vert" the
## most and "g_vert_min" the least vertical on those pieces, in g; "speed":
## m/s as the middle reaches the end; "slowest": the least speed of the
## middle on those pieces where it coasts: nothing holds its speed up (the
## chain, the lift's drive, the drive tyres of the block brakes or of the
## platform) and no brake sets it, in m/s, INF where it never coasts}. Pure.
func walk_from(from: int) -> Dictionary:
	var w: WalkState = walk_begin(from)
	walk_on(w, 1 << 30)
	return w.out


## The start of a walk_from(from) walk, to go on with walk_on() as far as
## wanted at a time: the closing search judges a long way home a slice a
## step. Pure.
func walk_begin(from: int) -> WalkState:
	var w: WalkState = WalkState.new()
	if segments.is_empty() or front_count >= segments.size() or _starts.size() != segments.size() + 1:
		w.done = true
		return w
	w.span = train_length()
	w.half = 0.5 * w.span
	w.built = _starts[front_count + 1]
	w.h_end = segments[front_count].height_at(segments[front_count].length)
	w.watch = _starts[clampi(from, 0, front_count + 1)]
	w.front = stop_point()
	w.v2 = STATION_SPEED * STATION_SPEED
	return w


## Goes on with walk w for up to steps steps of GUESS_STEP. True once it is
## done, with walk_from()'s result in w.out. The numbers are the same
## however the walk is sliced. Pure but for w.
func walk_on(w: WalkState, steps: int) -> bool:
	if w.done:
		return true
	var out: Dictionary = w.out
	var span: float = w.span
	var half: float = w.half
	var built: float = w.built
	var h_end: float = w.h_end
	var watch: float = w.watch
	var front: float = w.front
	var v2: float = w.v2
	var kf: int = w.kf
	var kr: int = w.kr
	var km: int = w.km
	var ri: int = w.ri
	var fi: int = w.fi
	var fi_pool: bool = w.fi_pool
	var on_built: int = w.on_built
	var trim: float = w.trim
	var block: float = w.block
	var side: float = w.side
	var hi: float = w.hi
	var lo: float = w.lo
	var slow2: float = w.slow2
	var taken: int = 0
	while front - half < built:
		if taken >= steps:
			w.front = front
			w.v2 = v2
			w.kf = kf
			w.kr = kr
			w.km = km
			w.ri = ri
			w.fi = fi
			w.fi_pool = fi_pool
			w.on_built = on_built
			w.trim = trim
			w.block = block
			w.side = side
			w.hi = hi
			w.lo = lo
			w.slow2 = slow2
			return false
		taken += 1
		# As in guess(): the mean height changes by what enters at the front
		# less what leaves at the rear.
		var xf: float = front + 0.5 * GUESS_STEP
		var xr: float = xf - span
		while kf < front_count and _starts[kf + 1] <= xf:
			kf += 1
		while kr < front_count and _starts[kr + 1] <= xr:
			kr += 1
		var dh: float = (_guess_h(kf, xf, built, h_end, null) - _guess_h(kr, xr, built, h_end, null)) * GUESS_STEP / span
		v2 -= 2.0 * (GRAVITY * dh + (friction + drag * maxf(v2, 0.0)) * GUESS_STEP)
		if drive == "powered":
			v2 = drive_speed * drive_speed
		elif drive == "current" and absf(GRAVITY * dh) < LEVEL_PULL * GUESS_STEP:
			var d2: float = drive_speed * drive_speed
			if v2 > d2:
				v2 = maxf(d2, v2 - 2.0 * water_brake(sqrt(v2) - drive_speed, fi >= 0 and fi_pool) * GUESS_STEP)
			else:
				v2 = minf(d2, v2 + 2.0 * CURRENT_PUSH * GUESS_STEP)
		elif drive == "" and fi >= 0 and fi_pool:
			v2 -= 2.0 * SPLASH_HULL * maxf(v2, 0.0) * GUESS_STEP
		var rear: float = front - span
		var r_at: int = maxi(ri, 0)
		while r_at < front_count and _starts[r_at + 1] <= rear:
			r_at += 1
		var f_at: int = maxi(fi, 0)
		while f_at < front_count and _starts[f_at + 1] < front:
			f_at += 1
		if r_at != ri or f_at != fi:
			ri = r_at
			if f_at != fi and drive != "powered":
				var under: TrackPiece = TrackCatalog.piece(segments[f_at].piece)
				fi_pool = under != null and under.family == "splash_pool"
			fi = f_at
			on_built = 0
			trim = 1.0e9
			block = 1.0e9
			for i: int in range(ri, fi + 1):
				var s: TrackSegment = segments[i]
				on_built |= s.flags
				if s.flags & (TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_BLOCK) != 0:
					var fallback: int = DEFAULT_BRAKE if s.flags & TrackSegment.FLAG_BRAKE != 0 else BLOCK_RELEASE
					var b: float = float(s.brake_speed if s.brake_speed > 0 else fallback) / 10.0
					if s.flags & TrackSegment.FLAG_BRAKE != 0:
						trim = minf(trim, b)
					if s.flags & TrackSegment.FLAG_BLOCK != 0:
						block = minf(block, b)
		var on: int = on_built if rear < built else 0
		var held: bool = rear < _tyre_end or on & (TrackSegment.FLAG_LIFT | TrackSegment.FLAG_BLOCK) != 0
		if rear < _tyre_end:
			v2 = maxf(v2, STATION_SPEED * STATION_SPEED)
		if not _carry_at.is_empty() and on & TrackSegment.FLAG_BLOCK == 0:
			var c2: float = _carry2(rear)
			v2 = maxf(v2, minf(c2, trim * trim) if on & TrackSegment.FLAG_BRAKE != 0 else c2)
			held = held or c2 > 0.0
		if on & TrackSegment.FLAG_LIFT != 0:
			v2 = maxf(v2, lift_speed * lift_speed)
		if on & TrackSegment.FLAG_LAUNCH != 0 and v2 < launch_speed * launch_speed:
			v2 = minf(launch_speed * launch_speed, maxf(v2, 0.0) + 2.0 * launch_push * GUESS_STEP)
		if on & TrackSegment.FLAG_BRAKE != 0 and v2 > trim * trim:
			v2 = maxf(trim * trim, v2 - 2.0 * BRAKE_DECEL * GUESS_STEP)
		if on & TrackSegment.FLAG_BLOCK != 0:
			v2 = maxf(block * block, v2 - 2.0 * BRAKE_DECEL * GUESS_STEP) if v2 > block * block else block * block
		if v2 <= 0.0:
			out["stall_at"] = maxi(fi, 0)
			w.done = true
			return true
		front += GUESS_STEP
		var mid: float = front - half
		if mid >= watch and mid <= built:
			while km < front_count and _starts[km + 1] <= mid:
				km += 1
			var seg: TrackSegment = segments[km]
			var at: float = mid - _starts[km]
			var basis: Basis = seg.frame_at(at).basis
			var felt: Vector3 = seg.curvature_at(at) * v2 + Vector3(0.0, GRAVITY, 0.0)
			side = maxf(side, absf(felt.dot(basis.x)) / GRAVITY)
			hi = maxf(hi, felt.dot(basis.y) / GRAVITY)
			lo = minf(lo, felt.dot(basis.y) / GRAVITY)
			if not held and on & TrackSegment.FLAG_BRAKE == 0:
				slow2 = minf(slow2, v2)
	if hi >= lo:
		out["g_lat"] = side
		out["g_vert"] = hi
		out["g_vert_min"] = lo
	out["speed"] = sqrt(maxf(v2, 0.0))
	out["slowest"] = sqrt(maxf(slow2, 0.0)) if slow2 < 1.0e17 else INF
	out["stalls"] = false
	w.done = true
	return true


## True when the hazard is a train that came into the station too fast and
## ran off the platform's end (DESIGN 9.12). The fix is brakes before the
## station, so the reason can say so.
func overran() -> bool:
	return hazard == Hazard.CRASHED and _overrun


## The trains a crash stopped, for the ride code, which knows who is aboard
## and tells the park rating (DESIGN 9.12). Empty when there was no crash.
func crashed_trains() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if hazard != Hazard.CRASHED:
		return out
	for k: int in trains.size():
		if trains[k].frozen:
			out.append(k)
	return out


## Rail height at a distance along the track.
func height_at_distance(d: float) -> float:
	if segments.is_empty():
		return 0.0
	return _height(d)


# Saving ----------------------------------------------------------------------

func to_dict() -> Dictionary:
	var front: Array = []
	var back: Array = []
	for i: int in range(1, front_count + 1):
		front.append(_seg_dict(segments[i]))
	for i: int in range(segments.size() - 1, front_count + loose_count, -1):
		back.append(_seg_dict(segments[i]))
	var train_list: Array = []
	for tr: TrackTrain in trains:
		train_list.append(tr.to_dict())
	var m: Variant = null
	if measurements != null:
		var values: Array[float] = _measured(measurements)
		var md: Dictionary = {"drops": measurements.drops, "inversions": measurements.inversions}
		for i: int in MEASURED.size():
			md[MEASURED[i]] = TrackCodec.text(values[i])
		md["splash_speed"] = TrackCodec.text(measurements.splash_speed)
		if measurements.flips != 0:
			md["flips"] = measurements.flips
		m = md
	var out: Dictionary = {
		"station": {"x": station_tile.x, "y": station_tile.y, "z": station_z, "dir": station_dir, "length": station_length, "cost": segments[0].cost if not segments.is_empty() else 0},
		"front": front, "back": back, "version": version,
		"trains": train_count, "cars": cars, "lift_speed": TrackCodec.text(lift_speed), "launch_speed": TrackCodec.text(launch_speed), "drive_speed": TrackCodec.text(drive_speed),
		"held": held, "hazard": int(hazard), "hazard_segment": hazard_segment, "overrun": _overrun,
		"fail_hazard": int(fail_hazard), "fail_overrun": fail_overrun,
		"test_state": int(test_state), "test_time": TrackCodec.text(_test_time),
		"measurements": m, "excitement": excitement, "intensity": intensity, "nausea": nausea,
		"why": Array(why), "train_state": train_list, "lap": _lap.to_dict(),
	}
	# Only a race in progress has places to keep, and only a chairlift has
	# a cable.
	if race_finished != 0:
		out["race_finished"] = race_finished
	if fail_off_end:
		out["fail_off_end"] = true
	# Only a trapdoor that is not flat and empty has a state to keep.
	if tilt_phase != TILT_FLAT:
		out["tilt"] = [tilt_phase, tilt_ticks, tilt_train]
	# Only a shuttle has these.
	if shuttle():
		out["operation"] = operation
	if shuttle_done:
		out["shuttle_done"] = true
	# A finished test the track has changed since: a load must not take it
	# for a test of the track as it is (test_is_current).
	if (test_state == TestState.PASSED or test_state == TestState.FAILED) and not test_is_current():
		out["changed_since_test"] = true
	# A pass with the lift's drive. A pass without it (a save from before
	# the drive) writes nothing, as those saves did (from_dict).
	if lift_drive and test_state == TestState.PASSED:
		out["lift_drive"] = true
	if cable():
		out["cable"] = TrackCodec.text(cable_speed)
	# Only a brake fault in progress has a state to keep.
	if brake_fault or fault_train >= 0:
		out["brake_fault"] = {"on": brake_fault, "train": fault_train, "piece": fault_seg, "into": fault_into}
	# Only a track with a gap has a loose stretch, in ride order, so older
	# saves and the saves of other tracks stay as they were.
	if loose_count > 0:
		var loose: Array = []
		for i: int in range(front_count + 1, front_count + loose_count + 1):
			loose.append(_seg_dict(segments[i]))
		out["loose"] = loose
	return out


func _seg_dict(s: TrackSegment) -> Dictionary:
	var out: Dictionary = {"piece": s.piece, "flags": s.flags, "brake": s.brake_speed, "cost": s.cost}
	# Only a piece with a track effect has its keys, so older saves and the
	# saves of rides without effects stay as they were.
	if s.fx != TrackSegment.FX_NONE:
		out["fx"] = s.fx
		out["fx_cost"] = s.fx_cost
		if s.fx == TrackSegment.FX_SOUND:
			out["fx_sound"] = s.fx_sound
	return out


## Rebuilds the track from a save by placing its pieces again in build
## order, so a damaged file can never make a broken chain. def must be set.
## False when anything is missing, out of range or does not fit.
func from_dict(park: Park, data: Dictionary) -> bool:
	if def == null:
		return false
	var st: Variant = data.get("station")
	if not (st is Dictionary):
		return false
	var s: Dictionary = st
	if not CommandInput.has_int(s, "x", -4096, 4096) or not CommandInput.has_int(s, "y", -4096, 4096):
		return false
	if not CommandInput.has_int(s, "z", 0, World.MAX_BOX) or not CommandInput.has_int(s, "dir", 0, 3):
		return false
	if not CommandInput.has_int(s, "length", TrackCatalog.MIN_STATION, TrackCatalog.MAX_STATION):
		return false
	setup(def, Vector2i(int(s["x"]), int(s["y"])), int(s["z"]), int(s["dir"]), int(s["length"]))
	segments[0].cost = CommandInput.get_int(s, "cost", 0, 1000000000000, 0)
	# The cars come before the pieces: each piece refreshes the track, and a
	# launch is a place to wait only for a train no longer than it, with its
	# mark a train's length in (_find_holds). A count is clamped, never a
	# reason to drop the ride. Past the far ceiling (a tampered save) the
	# type's default from setup() stays.
	cars = clampi(CommandInput.get_int(data, "cars", 1, FAR_COUNT, cars), maxi(1, _num(def.track, "cars_min", 1)), maxi(1, _num(def.track, "cars_max", 8)))
	var front: Variant = data.get("front")
	var back: Variant = data.get("back")
	# The loose stretch beyond a gap, only in the saves of tracks with one.
	var loose: Variant = data.get("loose", [])
	if not (front is Array) or not (back is Array) or not (loose is Array):
		return false
	if (front as Array).size() + (back as Array).size() + (loose as Array).size() > MAX_PIECES:
		return false
	for pass_no: int in 2:
		var list: Array = front if pass_no == 0 else back
		for item: Variant in list:
			if not _load_piece(item, pass_no == 0):
				return false
	# Each loose piece goes right before the ones already there, so the
	# stretch is placed from its last piece back.
	var loose_list: Array = loose
	for k: int in range(loose_list.size() - 1, -1, -1):
		if not _load_piece(loose_list[k], false, true):
			return false
	# A shuttle: the type runs only so, or it may and the save says it does.
	if shuttle() or (data.get("operation") == "shuttle" and modes().has("shuttle")):
		operation = "shuttle"
		shuttle_done = CommandInput.get_bool(data, "shuttle_done")
		refresh()
	# A shuttle or a line is open by design: it never has a gap.
	if loose_count > 0 and (line or shuttle()):
		return false
	# Every piece on the map, or the ride is dropped like any damaged one.
	if park != null and park.world != null and park.world.width > 0:
		for seg: TrackSegment in segments:
			for box: Array in seg.boxes:
				if not park.world.in_map(Vector2i(int(box[0]), int(box[1]))):
					return false
	# The count as building leaves it: up to the type's most, and on a
	# closed track up to what fits (refresh). An open track keeps its
	# default, though only one train runs on it.
	train_count = clampi(CommandInput.get_int(data, "trains", 1, FAR_COUNT, train_count), 1, type_trains_max())
	trains_cut = 0
	if _closed:
		# An older build counted block boundaries closer than a train is long
		# (clear_holds): the trains it no longer fits are cut here and paid
		# back by the ride store, as an edit that leaves less room does.
		var fits: int = clampi(train_count, 1, max_trains())
		trains_cut = train_count - fits
		train_count = fits
	# Saved speeds stay inside the type's range, so undoing a speed change
	# always passes the change's own check. Older saves without one keep the
	# type's default from setup().
	lift_speed = _saved_speed(data.get("lift_speed"), "lift", lift_speed)
	launch_speed = _saved_speed(data.get("launch_speed"), "launch", launch_speed)
	if drive != "":
		drive_speed = _saved_speed(data.get("drive_speed"), "drive", drive_speed)
	reset_trains()
	version = CommandInput.get_int(data, "version", 0, 2000000000, version)
	_loaded_version = version
	_changed_since_test = CommandInput.get_bool(data, "changed_since_test")
	held = CommandInput.get_bool(data, "held")
	hazard = CommandInput.get_int(data, "hazard", 0, Hazard.TOO_FAST, 0) as Hazard
	hazard_segment = CommandInput.get_int(data, "hazard_segment", 0, MAX_PIECES, 0)
	fail_hazard = CommandInput.get_int(data, "fail_hazard", 0, Hazard.TOO_FAST, 0) as Hazard
	fail_overrun = fail_hazard == Hazard.CRASHED and CommandInput.get_bool(data, "fail_overrun")
	fail_off_end = fail_hazard == Hazard.CRASHED and CommandInput.get_bool(data, "fail_off_end")
	_overrun = hazard == Hazard.CRASHED and CommandInput.get_bool(data, "overrun")
	test_state = CommandInput.get_int(data, "test_state", 0, TestState.FAILED, 0) as TestState
	excitement = CommandInput.get_int(data, "excitement", -1, 1000, -1)
	intensity = CommandInput.get_int(data, "intensity", -1, 1500, -1)
	nausea = CommandInput.get_int(data, "nausea", -1, 1000, -1)
	why = PackedStringArray()
	var why_list: Variant = data.get("why")
	if why_list is Array and (why_list as Array).size() <= 32:
		for line: Variant in why_list:
			if line is String and (line as String).length() <= 120:
				why.append(line)
	measurements = _load_measurements(data.get("measurements"))
	var t: float = TrackCodec.read(data.get("test_time"), 0.0, 1.0e7)
	if not is_nan(t):
		_test_time = t
	var states: Variant = data.get("train_state")
	var restored: bool = false
	if states is Array and (states as Array).size() == trains.size():
		restored = true
		var frozen: bool = false
		for k: int in trains.size():
			var item: Variant = (states as Array)[k]
			if not (item is Dictionary) or not trains[k].from_dict(item, _total):
				restored = false
				break
			frozen = frozen or trains[k].frozen
		# A fault freezes a train and sets the hazard, and only a repair
		# clears them, both at once. A save with one and not the other
		# would leave the ride stuck for good, so its trains start over.
		if restored and frozen != (hazard != Hazard.NONE):
			restored = false
		for tr: TrackTrain in trains:
			if tr.stop >= station_count():
				restored = false
	if not restored:
		reset_trains()
		held = CommandInput.get_bool(data, "held")
		if test_state == TestState.RUNNING:
			test_state = TestState.NONE
	race_finished = CommandInput.get_int(data, "race_finished", 0, 64, 0) if restored else 0
	# The trapdoor, with its trains: a state that does not fit starts flat.
	var tilt: Variant = data.get("tilt")
	if restored and _tilt_seg >= 0 and tilt is Array and (tilt as Array).size() == 3:
		var tl: Array = tilt
		var ph: int = int(tl[0]) if CommandInput.is_int(tl[0], TILT_STOPPING, TILT_BACK) else -1
		var ti: int = int(tl[1]) if CommandInput.is_int(tl[1], 0, 100000) else -1
		var tt: int = int(tl[2]) if CommandInput.is_int(tl[2], -1, trains.size() - 1) else -2
		var needs_train: bool = ph >= TILT_STOPPING and ph <= TILT_LETGO
		if ph >= TILT_STOPPING and ph <= TILT_BACK and ti >= 0 and ti <= 100000 and tt >= -1 and tt < trains.size() and needs_train == (tt >= 0):
			tilt_phase = ph
			tilt_ticks = ti
			tilt_train = tt
	if restored and cable():
		# Chairs always ride the cable; an older save may have them standing
		# in a station. Without a saved cable speed it starts from standing.
		var c: float = TrackCodec.read(data.get("cable"), 0.0, 1.0)
		cable_speed = 0.0 if is_nan(c) else c
		for tr: TrackTrain in trains:
			tr.phase = TrackTrain.Phase.RUN
	var lap: Variant = data.get("lap")
	if restored and lap is Dictionary:
		if not _lap.from_dict(lap):
			_lap = TrackLap.new()
	_load_brake_fault(data.get("brake_fault"), restored)
	# A pass from a save before the lift's drive keeps running as it passed:
	# without it, until the next change or test. Any other track has it.
	if test_state == TestState.PASSED and not CommandInput.get_bool(data, "lift_drive"):
		drive_off()
	return true


## The brake fault's saved state. Whatever does not fit this track and its
## trains falls back to a fault still waiting for a train, or to none.
func _load_brake_fault(value: Variant, restored: bool) -> void:
	_end_brake_fault()
	if not (value is Dictionary):
		return
	var d: Dictionary = value
	brake_fault = CommandInput.get_bool(d, "on") and _has_brakes()
	if not restored:
		return
	fault_train = CommandInput.get_int(d, "train", -1, trains.size() - 1, -1)
	fault_seg = CommandInput.get_int(d, "piece", -1, segments.size() - 1, -1)
	fault_into = fault_train >= 0 and CommandInput.get_bool(d, "into")
	# On its run the fault is on and the piece starts a run of brakes. Past
	# the run the fault is over and the train is still on its way.
	var starts_run: bool = fault_seg >= 1 and segments[fault_seg].flags & FAULT_FLAGS != 0 and segments[fault_seg - 1].flags & FAULT_FLAGS == 0
	if fault_train < 0 or (brake_fault and not starts_run):
		fault_train = -1
		fault_seg = -1
		fault_into = false
	elif not brake_fault:
		fault_seg = -1


## A saved speed in m/s, clamped to the type's range (TrackArea.speed_limits).
## The fallback when it does not read, is past a far ceiling (a tampered
## save), or the type has no such range.
func _saved_speed(v: Variant, which: String, fallback: float) -> float:
	var limits: Vector2i = TrackArea.speed_limits(def, which)
	var x: float = TrackCodec.read(v, 0.0, 1000.0)
	if limits.y <= 0 or is_nan(x):
		return fallback
	return clampf(x, limits.x / 10.0, limits.y / 10.0)


## loose: a piece of the loose stretch beyond a gap (at_front false).
func _load_piece(item: Variant, at_front: bool, loose: bool = false) -> bool:
	if not (item is Dictionary):
		return false
	var d: Dictionary = item
	var id: Variant = d.get("piece")
	if not (id is String) or (id as String).length() > 64:
		return false
	var p: TrackPiece = TrackCatalog.piece(id)
	if p == null or _closed or not (fits_loose(p) if loose else fits(p, at_front)):
		return false
	var seg: TrackSegment = make_loose(p) if loose else make_segment(p, at_front)
	seg.flags = CommandInput.get_int(d, "flags", 0, 63, 0) & ~TrackSegment.FLAG_STATION
	if p.family == "platform":
		seg.flags |= TrackSegment.FLAG_STATION
	seg.brake_speed = CommandInput.get_int(d, "brake", 0, 300, 0)
	seg.cost = CommandInput.get_int(d, "cost", 0, 1000000000000, 0)
	# Who built it is not saved.
	seg.origin = TrackSegment.ORIGIN_UNKNOWN
	# A track effect: none on a station, none past the fourth, and never
	# more paid than its price.
	var kind: int = CommandInput.get_int(d, "fx", 0, FX_COST.size() - 1, 0)
	if kind != TrackSegment.FX_NONE and fx_shape_refusal(p, kind) == "" and fx_count() < FX_MAX:
		seg.fx = kind
		seg.fx_cost = CommandInput.get_int(d, "fx_cost", 0, FX_COST[kind], 0)
		if kind == TrackSegment.FX_SOUND:
			seg.fx_sound = CommandInput.get_int(d, "fx_sound", 0, 3, 0)
	if loose:
		add_loose(seg)
	else:
		add_segment(seg, at_front)
	return true


func _load_measurements(value: Variant) -> RideMeasurements:
	if not (value is Dictionary):
		return null
	var d: Dictionary = value
	var values: Array[float] = []
	for key: String in MEASURED:
		var x: float = TrackCodec.read(d.get(key), -1.0e7, 1.0e7)
		if is_nan(x):
			return null
		values.append(x)
	if not CommandInput.has_int(d, "drops", 0, 100000) or not CommandInput.has_int(d, "inversions", 0, 100000):
		return null
	var m: RideMeasurements = RideMeasurements.new()
	m.top_speed = values[0]
	m.average_speed = values[1]
	m.g_vertical_max = values[2]
	m.g_vertical_min = values[3]
	m.g_lateral = values[4]
	m.airtime = values[5]
	m.biggest_drop = values[6]
	m.length = values[7]
	m.lap_time = values[8]
	m.max_height = values[9]
	m.drops = int(d["drops"])
	m.inversions = int(d["inversions"])
	# Saves from before the splash pool counted have no splash_speed.
	var splash: float = TrackCodec.read(d.get("splash_speed"), 0.0, 1.0e4)
	m.splash_speed = 0.0 if is_nan(splash) else splash
	# Only seats that spin have flips.
	m.flips = CommandInput.get_int(d, "flips", 0, 100000, 0)
	return m


## The saved float measurements, in MEASURED order.
const MEASURED: PackedStringArray = ["top_speed", "average_speed", "g_vertical_max", "g_vertical_min", "g_lateral", "airtime", "biggest_drop", "length", "lap_time", "max_height"]


static func _measured(m: RideMeasurements) -> Array[float]:
	return [m.top_speed, m.average_speed, m.g_vertical_max, m.g_vertical_min, m.g_lateral, m.airtime, m.biggest_drop, m.length, m.lap_time, m.max_height]


static func _num(d: Dictionary, key: String, fallback: int) -> int:
	var v: Variant = d.get(key)
	if (v is int or v is float) and is_finite(float(v)) and absf(float(v)) < 1.0e9:
		return int(v)
	return fallback


static func _numf(d: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = d.get(key)
	if (v is int or v is float) and is_finite(float(v)):
		return float(v)
	return fallback
