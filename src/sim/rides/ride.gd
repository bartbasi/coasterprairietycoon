# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Ride
extends RefCounted
## One ride of any kind (DESIGN 9). Tracked rides also hold a TrackRide.

enum State { BUILDING, CLOSED, TESTING, OPEN, BROKEN, CRASHED }
enum Phase { IDLE, LOADING, RUNNING, UNLOADING }
## Far ceiling on age_start: 100 years.
const MAX_AGE_START: int = 1200

var id: int = 0
var def: RideDef
var name: String = ""
var state: State = State.CLOSED
## Flat rides: the top left tile of the rotated footprint and the rotation.
var tile: Vector2i = Vector2i.ZERO
var base_z: int = 0
var rot: int = 0
var tiles: Array[Vector2i] = []
## null for flat rides.
var track: TrackRide
## Entrance and exit tiles, (-1, -1) while not placed. The direction points
## from the gate tile away from the ride, toward its path.
var entrance: Vector2i = Vector2i(-1, -1)
var entrance_dir: int = 0
var exit: Vector2i = Vector2i(-1, -1)
var exit_dir: int = 0
## Path node where guests start to join (the path end of the queue line), and
## the node where riders step out. 0 while not connected.
var join_node: int = 0
var exit_node: int = 0
## Queue path nodes from the entrance outward, then the guests in line, front first.
var queue_nodes: PackedInt32Array = PackedInt32Array()
var queue: PackedInt32Array = PackedInt32Array()
## A transport ride's other stations in order along its track (DESIGN 9.5):
## platforms[i] is station i + 1. Station 0 uses the fields above.
var platforms: Array[TrackStation] = []
## Flat rides: the cycle, for the simulation and for the view's animation.
var phase: Phase = Phase.IDLE
var phase_start: int = 0
var phase_end: int = 0
## Guest id per seat, 0 for empty. Tracked rides keep riders per train here too:
## train * seats per train + seat.
var riders: PackedInt32Array = PackedInt32Array()
## The station each rider boarded at, seat by seat as riders. Empty, or 0,
## for station 0: only transport rides set it.
var rider_station: PackedInt32Array = PackedInt32Array()
## Cents.
var price: int = 0
var price_set_by_player: bool = false
var duration_s: int = 60
var power: int = 3
var laps: int = 1
var min_wait_s: int = 10
var max_wait_s: int = 40
## Quarters: 0 any guest, 1 to 4.
var load_rule: int = 2
var inspect_days: int = 4
## Ratings in hundredths. -1 while not known.
var excitement: int = -1
var intensity: int = -1
var nausea: int = -1
## Reason lines for the ratings, ready to show (RATINGS 11).
var why: PackedStringArray = PackedStringArray()
## The excitement bonus from scenery, tunnels, water and theme (RATINGS 9),
## in hundredths, already in excitement. bonus_parts is [scenery, tunnel,
## water, theme] before the cap; bonus_theme the theme id when themed, else "".
## RideBonus keeps them.
var bonus: int = 0
var bonus_parts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var bonus_theme: String = ""
## A tracked ride's tested excitement without the bonus; -1 means
## excitement - bonus.
var base_excitement: int = -1
## Worked out again at the next second boundary when true (9.7). Not saved:
## a loaded ride works it out again.
var bonus_dirty: bool = true
var bonus_rect: Rect2i = Rect2i()
var bonus_track_version: int = -1
var needs_test: bool = false
## Why the last test failed, "" if it passed or never ran.
var test_fail: String = ""
var condition: int = 100
var opened_tick: int = -1
## Breakdown id "B1" to "B8", or "".
var breakdown: String = ""
var last_inspection_tick: int = 0
## Staff id working on it or on the way, 0 for none.
var mechanic: int = 0
var riders_total: int = 0
var riders_this_month: int = 0
var riders_last_month: int = 0
var breakdowns_this_year: int = 0

## Added by the ride store.
## Cents paid for everything on this ride: the body or track, trains, entrance
## and exit. The track area adds what it charges. Refunds read this.
var paid: int = 0
## Cents this ride's moves have taken and their undos not given back: the
## most an undo move may give the player (RideMove). Saved only when not 0.
var move_credit: int = 0
## Placed by the scenario: refunds 25% of list cost (ECONOMY 2.6).
var scenario_placed: bool = false
## Months old it already was when the scenario began (a starting park ride).
## Counted in age_months from when it opened. Saved only when above 0.
var age_start: int = 0
## "Open after test" was ticked on the running test.
var open_after_test: bool = false
## The player closed it while broken: it returns to Closed after the repair.
var close_after_repair: bool = false
## Tick the breakdown happened, for the order mechanics answer calls.
var broke_tick: int = -1
## Departures: the last few dispatch intervals in ticks, the tick of the last
## departure, and ticks spent loading with nobody aboard since then.
var intervals: PackedInt32Array = PackedInt32Array()
var last_departure: int = -1
var idle_ticks: int = 0
## Per train: phase (Phase enum), the tick it entered it, and laps done.
var train_phase: PackedInt32Array = PackedInt32Array()
var train_since: PackedInt32Array = PackedInt32Array()
var train_laps: PackedInt32Array = PackedInt32Array()
## The track version the ride last saw. A change marks "needs test".
var track_version: int = -1
## The path graph version the links were last found for.
var paths_version: int = -1
## Completed cycles (flat rides) or train laps (tracked rides).
var cycles_total: int = 0
## Boat hire rides: the boats on the lake. null for every other ride.
var boats: BoatHire
## The player asked to demolish it while it was open or busy (DESIGN 9.13): it
## is closed, and goes by itself once it is empty. The tick it was asked.
var demolish_pending: bool = false
var demolish_since: int = -1
## The last crash with riders (DESIGN 9.12), -1 for none. A guest who
## arrived by 2 months after it fears the ride (7.22).
var last_crash_tick: int = -1
## Trains destroyed in the crash that the ride is Crashed for. The player's
## Clear replaces them at their cost. 0 when it is not Crashed.
var crash_trains: int = 0
## Tile where the crashed trains stopped, for the smoke and the camera.
## (-1, -1) when there is none.
var crash_tile: Vector2i = Vector2i(-1, -1)
## The player's colors, one PaintPalette index per slot, NONE (-1) for the
## model's own color. Only looks: nothing in the simulation reads it. Saved
## only when not all NONE.
var paint: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## Goes up by one each time paint changes, so a view can tell at a glance.
## Not saved: a loaded ride is drawn fresh.
var paint_version: int = 0
## The cars the player chose (FEATURES F21): a train look id from the type's
## "train_styles" list, "" for the usual look. Only looks. Saved only when
## not "".
var train_look: String = ""
## The tune it plays (FEATURES F3): -1 for none, else 0 to
## RideStore.MUSIC_TUNES - 1. Guests in its line are a little more patient,
## and it costs RideStore.MUSIC_COST a month. Saved only when not -1.
var music: int = -1
## Extras fitted (FEATURES F4, F27), one bit each in the order of
## RideStore.EXTRA_IDS: lights 1, effects 2, seats 4, splash 8, track_lights
## 16, station_front 32, photo_plus 64. Saved only when not 0.
var extras: int = 0
## The theme a themed station's facade shows (FEATURES F27), "" for none or
## no themed station. Worked out with the ride bonus (RideBonus), for the
## view only: not saved, and no rule reads it.
var front_theme: String = ""
## Overhaul (FEATURES F5): the month count (tick / TICKS_PER_MONTH) when the
## last one finished, -1 for never, and the tick the one under way ends, 0
## for none. Saved only when set.
var overhaul_month: int = -1
var overhaul_until: int = 0
## For the coaster goal (Objectives.coaster_reason): true once the tested
## track has been open to guests. It stays true while the ride is broken,
## inspected or in overhaul, and goes false when the track needs a new test
## or the ride is closed at a month's end. Saved only when it differs from
## RideStore.goal_default(), so older saves read as before.
var goal_counted: bool = false


## The program (FEATURES F2) of a flat ride in Timed or Power mode: 0 Mild,
## 1 Normal, 2 Wild, from its power (2, 3, 4). -1 for any other power (a
## Power ride set to 1 or 5) or a ride that has no programs.
func program() -> int:
	if not RideStore.has_programs(self):
		return -1
	return power - 2 if power >= 2 and power <= 4 else -1


## Tiles of the ride's station platform or body, where gates may touch.
func body_tiles() -> Array[Vector2i]:
	if track == null:
		return tiles
	var out: Array[Vector2i] = []
	for i: int in track.station_length:
		out.append(track.station_tile + World.DIRS[track.station_dir] * i)
	return out


func seats_per_dispatch() -> int:
	if track != null:
		return track.seats_per_train()
	return def.seats if def != null else 0


func trains() -> int:
	if boats != null:
		return maxi(1, boats.count())
	return maxi(1, track.train_count) if track != null else 1


func is_tracked() -> bool:
	return track != null


func rider_count() -> int:
	var count: int = 0
	for guest_id: int in riders:
		if guest_id != 0:
			count += 1
	return count


## Whole months since it first opened, 0 if never opened. A scenario's
## starting ride adds the age it already had (age_start).
func age_months(now: int) -> int:
	@warning_ignore("integer_division")
	if overhaul_month >= 0:
		# After an overhaul: 3 months plus the whole months since (FEATURES F5).
		return 3 + maxi(0, now / SimClock.TICKS_PER_MONTH - overhaul_month)
	if opened_tick < 0:
		return 0
	@warning_ignore("integer_division")
	return age_start + maxi(0, now - opened_tick) / SimClock.TICKS_PER_MONTH
