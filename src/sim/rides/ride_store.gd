# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideStore
extends RefCounted
## Every ride, and the operation of each (DESIGN 9). The guest store calls the
## queue functions; this store calls guests.board() and guests.alight().

@warning_ignore_start("integer_division")

## Guests per queue tile (DESIGN 9.6). A queue of length zero (entrance straight
## onto a path) still holds one tile's worth, on the path in front.
const QUEUE_PER_TILE: int = 6
## Restraints close in 4 s, unloading takes 3 s (DESIGN 9.4).
const RESTRAINT_TICKS: int = 80
const UNLOAD_TICKS: int = 60
## Departures averaged for the dispatch interval (DESIGN 9.6).
const INTERVALS_KEPT: int = 5
## Motion in one month, in ticks (480 s).
const MONTH_MOTION_TICKS: int = 480 * SimClock.TICKS_PER_SECOND
## Breakdown types and their base repair times in seconds (DESIGN 9.10).
const BREAKDOWNS: PackedStringArray = ["B1", "B2", "B3", "B4", "B5", "B6", "B7", "B8"]
const REPAIR_SECONDS: PackedInt32Array = [20, 15, 40, 35, 30, 25, 45, 35]
## An inspection takes 15 s at level 1 (DESIGN 9.9).
const INSPECT_SECONDS: int = 15
## Condition after a repair, by mechanic level (DESIGN 9.11). It was 70,
## 80, 90 until 2026-12-24: a repaired old ride then broke again before its
## next inspection, and the mechanics only ever repaired.
const REPAIR_CONDITION: PackedInt32Array = [85, 92, 100]
## Entrance and exit prices in cents (ECONOMY 2.5).
const ENTRANCE_COST: int = 15000
const EXIT_COST: int = 10000
## Inspection intervals the player may pick, in days. 0 is never.
const INSPECT_CHOICES: PackedInt32Array = [0, 1, 2, 4, 8, 16]
const MAX_RIDES: int = 10000
const MAX_SEATS: int = 4096
## A ride waiting to be demolished goes anyway after this long, its riders
## helped off, so a stuck train or boat never keeps it for ever (DESIGN 9.13).
const DEMOLISH_WAIT_TICKS: int = 720 * SimClock.TICKS_PER_SECOND
## DESIGN 9.12: guests who arrive by 2 months after a crash with riders fear
## the ride, and guests within 10 tiles of it see it happen.
const CRASH_FEAR_TICKS: int = SimClock.TICKS_PER_MONTH * 2
const CRASH_SEEN_TILES: int = 10
const CRASH_NEWS: String = "%s crashed. Riders were checked by first aid staff and sent home."
## The longest wait at loading, in seconds, when the player set no maximum
## wait (0): riders aboard are never held for good.
const NO_LIMIT_WAIT_S: int = 120
## A ride broken this long with riders aboard: staff help them off (9.10).
const HELP_OFF_TICKS: int = 60 * SimClock.TICKS_PER_SECOND
## Riders who step off one ride in one tick, in seat order, so a full ride
## does not make every rider choose a goal in the same tick (9.6).
const OFF_PER_TICK: int = 2
## Ride music (FEATURES F3): the tunes, by number, and what a tune adds to
## the running cost a month, in cents. A guest in the line of a ride with a
## tune has patience × MUSIC_PATIENCE / 1000 (inside GuestStore's cap).
const MUSIC_NAMES: PackedStringArray = ["Carnival March", "Sunny Waltz", "Mystery Shuffle", "Star Drift", "Sea Shanty Jig", "Sugar Polka"]
const MUSIC_TUNES: int = 6
const MUSIC_COST: int = 500
const MUSIC_PATIENCE: int = 1100
## Ride extras (FEATURES F4), bit i is EXTRA_IDS[i]. Price in percent of the
## build price, bonus in hundredths added to B before the cap, and each one
## adds EXTRA_COST cents a month to the running cost. At most EXTRAS_MAX.
## The last three are the coaster extras (FEATURES F27): tracked rides take
## those and only those (extras_for), at the fixed prices of coaster_price().
const EXTRA_IDS: PackedStringArray = ["lights", "effects", "seats", "splash", "track_lights", "station_front", "photo_plus"]
const EXTRA_NAMES: PackedStringArray = ["Light show", "Show effects", "Padded seats", "Splash jets", "Track lights", "Themed station", "Better ride camera"]
const EXTRA_PRICE_PERCENT: PackedInt32Array = [15, 20, 10, 15, 0, 0, 0]
const EXTRA_BONUS: PackedInt32Array = [10, 15, 0, 10, 10, 0, 0]
## The coaster extras' bits (16, 32 and 64) and the far ceiling of the saved
## field (FEATURES F27).
const COASTER_EXTRAS: int = 112
const EXTRAS_SAVE_MAX: int = 127
## Track lights: cents a meter of track, and the least they cost.
const TRACK_LIGHTS_PER_M: int = 400
const TRACK_LIGHTS_MIN: int = 50000
const STATION_FRONT_PRICE: int = 150000
const PHOTO_PLUS_PRICE: int = 80000
## The themed station: scenery value on the station's middle tile.
const STATION_FRONT_VALUE: int = 12
## Better ride camera: photo chance points, in the hundredths of a percent the
## photo draw uses (DESIGN 11.5).
const PHOTO_PLUS_CHANCE: int = 500
const EXTRA_COST: int = 500
const EXTRAS_MAX: int = 3
## Lights at night: appeal × 1.10. Padded seats: intensity × 0.95, nausea × 0.90.
const LIGHTS_NIGHT_APPEAL: int = 1100
const SEATS_INTENSITY: int = 95
const SEATS_NAUSEA: int = 90
## Splash jets: the warm day lift of water rides starts at this temperature.
const SPLASH_WARM_C: int = 22
## Overhaul (FEATURES F5): from this age in months, at this percent of the
## build price, for this many ticks (3 game days).
const OVERHAUL_AGE: int = 24
const OVERHAUL_PERCENT: int = 35
const OVERHAUL_TICKS: int = 3600
## Water jets on a coaster's track (FEATURES F20): from JETS_WARM_C riders
## get JETS_JOY happiness points at the exit and think T69 with this chance.
const JETS_WARM_C: int = 24
const JETS_JOY: int = 5
const JETS_THOUGHT_PERCENT: int = 30

var by_id: Dictionary[int, Ride] = {}
## Ride ids in ascending order. Simulation loops walk this, never the dictionary.
var ids: PackedInt32Array = PackedInt32Array()
var next_id: int = 1
## The fair entrance value F_entry in cents, kept and recomputed at every
## second boundary (ECONOMY 4.3).
var entry_value: int = 1000
## Names of rides the last load left out, for the player's notice. Not saved.
var dropped: PackedStringArray = PackedStringArray()
## Path graph version the ride links were last found for.
var _paths_version: int = -1
## The park's path graph, kept from the last tick, relink or link refresh,
## so a save can tell links not yet found again since a path change.
var _graph: PathGraph = null
## From a save made between a path change and the next tick: the version
## the links were found for and each stale ride's links, by ride id
## (looked up only). relink() puts them back, so the loaded park meets the
## change at its next tick as the saved one does. Empty otherwise.
var _saved_links_at: int = -2
var _saved_links: Dictionary[int, Dictionary] = {}
## Water tiles held by boats, tile index to how many boats hold it. Built
## again from the boats after a load (rebuild_boat_claims()). Only looked up,
## never walked.
var boat_claims: Dictionary[int, int] = {}
## The park's last crash with riders (7.22): its tick, the tile where the
## trains stopped and the ride. -1 for none. Saved.
var crash_tick: int = -1
var crash_tile: Vector2i = Vector2i(-1, -1)
var crash_ride: int = 0
## How many more riders may step off the ride stepping now, this tick. Set to
## OFF_PER_TICK before each ride steps. Not saved.
var _off_left: int = 0
## Set by a load: the first tick takes out of seats and lines the ids of
## guests that are not aboard or in line (drop_stale_guests()). Not saved.
var _check_guests: bool = false
## For tools that time the tick (the bench, the soak), off in the game. When
## set, tick() calls it with null just before the rides step and with each
## ride after its step, so a tool can time each ride. The simulation itself
## never reads a clock: the tool's callable does.
var probe_ride: Callable = Callable()
## Rides demolished in this session, newest last, so an undo can put one back
## exactly as it was (DESIGN 21.2): {"ride": Ride, "refund", "boxes": world
## boxes of the body, gates and track, "kinds": the element kind of each box
## group, "ground"}. Not saved: the undo stack is not saved either.
var _gone: Array[Dictionary] = []
## Rides whose demolish waits for them to empty, and that were open when it
## was asked (an undo opens them again). Not saved, like _gone.
var _was_open: Dictionary[int, bool] = {}
## How many demolish strokes the undo memory keeps (the tool keeps 30 undo
## entries), and its ceiling in records. A stroke is every record made on
## one tick: one tool action applies on one tick. The ceiling drops whole old
## strokes first, and records of the newest stroke only past it. While the
## game is paused every stroke falls on one tick, so only the ceiling counts.
const GONE_STROKES: int = 30
const GONE_MOST: int = 500


func ride(id: int) -> Ride:
	return by_id.get(id)


# Creating and removing ---------------------------------------------------

## A placed flat ride. The caller has checked and pays.
func add_flat(park: Park, def: RideDef, tile: Vector2i, rot: int, base_z: int) -> Ride:
	var r: Ride = _new_ride(park, def)
	r.tile = tile
	r.rot = rot
	r.base_z = base_z
	r.tiles = footprint(def, tile, rot)
	r.state = Ride.State.CLOSED
	r.duration_s = def.duration_default
	r.riders.resize(maxi(0, def.seats))
	if def.is_boat_hire():
		r.boats = BoatHire.new()
		r.boats.level = park.world.water_level(BoatHire.berths(r.tiles, rot)[0])
		r.boats.set_count(BoatHire.default_count(def))
		r.riders.resize(r.boats.count() * maxi(0, def.seats))
	update_flat_ratings(r)
	if not r.price_set_by_player:
		r.price = suggested_price(park, r)
	set_elements(park, r)
	return r


## Makes the ride for a new tracked ride. TrackArea.track_start calls this.
## The ride is Building until the circuit closes, and needs a test.
func add_tracked(park: Park, def: RideDef, track: TrackRide) -> Ride:
	var r: Ride = _new_ride(park, def)
	r.track = track
	r.tile = track.station_tile
	r.base_z = track.station_z
	r.rot = track.station_dir
	r.state = Ride.State.BUILDING
	r.needs_test = true
	r.track_version = track.version
	r.price = 0
	# A race runs the type's default laps (go-karts: 3, ROSTER 4).
	if def.mode == "race":
		r.laps = clampi(def.duration_default, 1, 8)
	return r


## Takes a ride out of the park with no refund: the caller pays or refunds.
## Queuing guests are sent away. TrackArea calls this to undo track_start.
func remove(park: Park, ride_id: int) -> void:
	var r: Ride = ride(ride_id)
	if r == null:
		return
	_dismiss_queue(park, r)
	park.guests.begin_unload()
	for seat: int in r.riders.size():
		if r.riders[seat] != 0:
			park.guests.alight(park, r.riders[seat], r)
			r.riders[seat] = 0
	park.guests.end_unload()
	if r.boats != null:
		for b: int in r.boats.count():
			r.boats.bring_home(self, b, park.clock.tick)
	park.world.remove_elements(World.EL_RIDE, r.id)
	park.world.mark_dirty(World.LAYER_SCENERY, r.tile)
	by_id.erase(ride_id)
	var index: int = ids.find(ride_id)
	if index >= 0:
		ids.remove_at(index)


func _new_ride(_park: Park, def: RideDef) -> Ride:
	var r: Ride = Ride.new()
	r.id = next_id
	next_id += 1
	r.def = def
	r.name = _coaster_name(r.id) if def.category == "coaster" else ""
	if r.name == "":
		r.name = _free_name(def.name)
	r.last_inspection_tick = 0
	by_id[r.id] = r
	ids.append(r.id)
	return r


## Made up names for a new coaster (VOICE 4), picked by the ride's id and never
## by a random draw. The player can rename as before.
const COASTER_NAMES: PackedStringArray = [
	"Thistle Twister", "Copper Comet", "Hilltop Hurry", "Brookside Bolt", "Pinecone Plunge", "Lantern Loop",
	"Meadowlark", "Gristmill Run", "Saltmarsh Swoop", "Quarry Drop", "Windmill Whirl", "Redrock Rattler",
	"Frostline Flyer", "Marigold Rush", "Garden Gallop", "Downs Dash", "Cinder Streak", "Lagoon Leap",
	"Glassridge Glide", "Driftwood Dive", "Starlight Sprint", "Clover Corkscrew", "Puffin Express", "Sparrow Swing",
	"Bramble Bounce", "Kestrel Climb", "Juniper Jump", "Ember Arrow", "Moonbeam Rally", "Pebble Rocket",
	"Hazel Hurricane", "Otter Slide", "Bumblebee Bend", "Foxglove Flight", "Riverbend Racer", "Tumbleweed",
	"Sunflower Spin", "Nightjar", "Skylark Scramble", "Willow Whip",
]


## The first name from the list, counting on from the ride id, that no ride in
## the park has. "" when all of them are taken.
func _coaster_name(ride_id: int) -> String:
	var count: int = COASTER_NAMES.size()
	for k: int in count:
		var candidate: String = COASTER_NAMES[(ride_id + k) % count]
		var used: bool = false
		for id: int in ids:
			if by_id[id].name == candidate:
				used = true
				break
		if not used:
			return candidate
	return ""


func _free_name(base: String) -> String:
	var n: int = 1
	while true:
		var candidate: String = "%s %d" % [base, n]
		var used: bool = false
		for id: int in ids:
			if by_id[id].name == candidate:
				used = true
				break
		if not used:
			return candidate
		n += 1
	return base


## Footprint tiles of a flat ride, rotated: odd rotations swap the sides.
static func footprint(def: RideDef, tile: Vector2i, rot: int) -> Array[Vector2i]:
	var size: Vector2i = def.footprint if rot % 2 == 0 else Vector2i(def.footprint.y, def.footprint.x)
	var out: Array[Vector2i] = []
	for y: int in size.y:
		for x: int in size.x:
			out.append(tile + Vector2i(x, y))
	return out


## Puts the body and gate elements in the world again.
func set_elements(park: Park, r: Ride) -> void:
	park.world.remove_elements(World.EL_RIDE, r.id)
	if not r.is_tracked():
		for t: Vector2i in r.tiles:
			park.world.add_element(t, World.EL_RIDE, r.id, r.base_z, r.base_z + r.def.clearance)
			park.world.mark_dirty(World.LAYER_SCENERY, t)
	if r.boats != null:
		# The berth is kept clear for the boats tied up there.
		for t: Vector2i in BoatHire.berths(r.tiles, r.rot):
			park.world.add_element(t, World.EL_RIDE, r.id, r.boats.level, r.boats.level + BoatHire.BERTH_CLEARANCE)
			park.world.mark_dirty(World.LAYER_SCENERY, t)
	for gate: Vector2i in [r.entrance, r.exit]:
		if gate.x >= 0:
			# On a plinth the box starts at the ground (RideArea.gate_from).
			park.world.add_element(gate, World.EL_RIDE, r.id, RideArea.gate_from(park, gate, r.base_z), r.base_z + 4)
			park.world.mark_dirty(World.LAYER_SCENERY, gate)
	for i: int in r.platforms.size():
		var z: int = r.track.station_ground(i + 1)
		for gate: Vector2i in [r.platforms[i].entrance, r.platforms[i].exit]:
			if gate.x >= 0:
				park.world.add_element(gate, World.EL_RIDE, r.id, RideArea.gate_from(park, gate, z), z + 4)
				park.world.mark_dirty(World.LAYER_SCENERY, gate)


# The tick ------------------------------------------------------------------

func tick(park: Park) -> void:
	_graph = park.world.paths
	if _check_guests:
		_check_guests = false
		drop_stale_guests(park)
		walk_out_unseated(park)
	if park.world.paths.version != _paths_version:
		_paths_version = park.world.paths.version
		for id: int in ids:
			refresh_links(park, by_id[id])
			_close_if_cut(park, by_id[id])
	RideBonus.refresh(park)
	var gone: PackedInt32Array = PackedInt32Array()
	var probed: bool = probe_ride.is_valid()
	if probed:
		probe_ride.call(null)
	park.guests.begin_ride_steps()
	for id: int in ids:
		var r: Ride = by_id[id]
		_off_left = OFF_PER_TICK
		if r.is_tracked():
			_tick_tracked(park, r)
		elif r.boats != null:
			r.boats.step(park, r, self)
		else:
			_tick_flat(park, r)
		if r.state == Ride.State.BROKEN and r.broke_tick >= 0 and park.clock.tick - r.broke_tick >= HELP_OFF_TICKS:
			_help_off_stuck(park, r)
		if probed:
			probe_ride.call(r)
		if r.demolish_pending and (is_empty(r) or park.clock.tick - r.demolish_since >= DEMOLISH_WAIT_TICKS):
			gone.append(id)
		if r.overhaul_until > 0 and park.clock.tick >= r.overhaul_until:
			_end_overhaul(park, r)
		if r.track != null:
			_step_goal(r)
	park.guests.end_ride_steps()
	for id: int in gone:
		var r: Ride = by_id[id]
		demolish(park, r, RideArea.ride_refund(r, false), false)
	if park.clock.is_second():
		entry_value = compute_entry_value(park)


func end_day(park: Park) -> void:
	var day: int = park.clock.day()
	for id: int in ids:
		var r: Ride = by_id[id]
		if r.state != Ride.State.OPEN and r.state != Ride.State.BROKEN:
			continue
		var part: int = Finance.daily_part(monthly_cost(r), day)
		if part > 0:
			park.finance.add(park, "L25", -part, r.id)


func end_month(park: Park) -> void:
	var year_ends: bool = park.clock.ends_year()
	for id: int in ids:
		var r: Ride = by_id[id]
		# A coaster closed at the month's end leaves the coaster goal, unless
		# it is away for an overhaul (the goals are read after this).
		if r.goal_counted and (r.state == Ride.State.CLOSED or r.state == Ride.State.TESTING) and r.overhaul_until == 0:
			r.goal_counted = false
		r.riders_last_month = r.riders_this_month
		r.riders_this_month = 0
		if year_ends:
			r.breakdowns_this_year = 0


## Monthly running cost in cents (ECONOMY 6). Tracked rides add a per car
## amount from the type's "run_cost_per_car" field.
func monthly_cost(r: Ride) -> int:
	var cost: int = r.def.run_cost
	if r.is_tracked():
		cost += int(r.def.track.get("run_cost_per_car", 0)) * r.track.cars * r.trains()
	if r.track != null:
		cost += r.track.fx_running_cost()
	if r.boats != null:
		cost += r.def.boat_run_cost * r.boats.count()
	if r.music >= 0:
		cost += MUSIC_COST
	cost += EXTRA_COST * extra_count(r)
	return cost


## True when riders leaving this ride get the water jets' splash: its track
## has jets and it is JETS_WARM_C or warmer (FEATURES F20). Pure.
func jets_cool(park: Park, r: Ride) -> bool:
	return r.track != null and park.weather.temperature >= JETS_WARM_C and r.track.has_fx(TrackSegment.FX_JETS)


## The price of an overhaul in cents (FEATURES F5): OVERHAUL_PERCENT of the
## build price, rounded to whole dollars. A tracked ride's build price is its
## track, supports and trains as built. Pure.
static func overhaul_price(r: Ride) -> int:
	if r == null or r.def == null:
		return 0
	var base: int = r.def.build_cost
	if r.track != null:
		base = TrackArea.vehicle_cost(r.def, r.track.cars, r.track.train_count)
		for seg: TrackSegment in r.track.segments:
			base += seg.cost
	return (base * OVERHAUL_PERCENT / 100 + 50) / 100 * 100


## Ends an overhaul whose time is up: condition 100, and its age counts from
## 3 months again. The ride stays closed until the player opens it.
func _end_overhaul(park: Park, r: Ride) -> void:
	r.overhaul_until = 0
	@warning_ignore("integer_division")
	r.overhaul_month = park.clock.tick / SimClock.TICKS_PER_MONTH
	r.condition = 100
	park.events.push("ride.overhauled", {"ride": r.id, "name": r.name, "pos": position_of(park, r)})


## The coaster goal flag (Ride.goal_counted), each tick: on once the tested
## track is open, off when the track needs a new test.
static func _step_goal(r: Ride) -> void:
	if r.goal_counted:
		if r.needs_test or r.excitement < 0:
			r.goal_counted = false
	elif r.state == Ride.State.OPEN and not r.needs_test and r.excitement >= 0:
		r.goal_counted = true


## What Ride.goal_counted is for a ride in this state without other news:
## a tested tracked ride that is open, broken down or in overhaul. A save
## writes the flag only when it differs. Pure.
static func goal_default(r: Ride) -> bool:
	return r.track != null and not r.needs_test and r.excitement >= 0 \
		and (r.state == Ride.State.OPEN or r.state == Ride.State.BROKEN or r.overhaul_until > 0)


## The bit of an extra id, 0 for an unknown one. Pure.
static func extra_bit(extra: String) -> int:
	var i: int = EXTRA_IDS.find(extra)
	return 1 << i if i >= 0 else 0


static func has_extra(r: Ride, extra: String) -> bool:
	return r.extras & extra_bit(extra) != 0


static func extra_count(r: Ride) -> int:
	var n: int = 0
	for i: int in EXTRA_IDS.size():
		if r.extras & (1 << i) != 0:
			n += 1
	return n


## The bits of the extras this definition takes (its "extras" list). Pure.
static func extras_allowed(def: RideDef) -> int:
	var bits: int = 0
	if def == null:
		return 0
	for extra: String in def.extras:
		bits |= extra_bit(extra)
	return bits


## Price of an extra in cents: its percent of the build price, rounded to
## whole dollars. Pure.
static func extra_price(def: RideDef, extra: String) -> int:
	var i: int = EXTRA_IDS.find(extra)
	if def == null or i < 0:
		return 0
	return (def.build_cost * EXTRA_PRICE_PERCENT[i] / 100 + 50) / 100 * 100


## The bits of the extras this ride takes: a tracked ride the coaster extras
## (FEATURES F27), a flat ride what its definition lists (F4). Pure.
static func extras_for(r: Ride) -> int:
	if r == null:
		return 0
	if r.track != null:
		return COASTER_EXTRAS
	return extras_allowed(r.def) & ~COASTER_EXTRAS


## Price of an extra for this ride in cents: a coaster extra at its fixed
## price (track lights by the meter of track as it is now, FEATURES F27), a
## flat ride's at its percent of the build price (F4). Pure.
static func extra_price_for(r: Ride, extra: String) -> int:
	if r == null:
		return 0
	if extra_bit(extra) & COASTER_EXTRAS == 0:
		return extra_price(r.def, extra)
	match extra:
		"track_lights":
			var meters: int = roundi(r.track.length()) if r.track != null else 0
			return maxi(TRACK_LIGHTS_MIN, meters * TRACK_LIGHTS_PER_M)
		"station_front":
			return STATION_FRONT_PRICE
		"photo_plus":
			return PHOTO_PLUS_PRICE
	return 0


## True when the ride's track has an on-ride photo piece (FEATURES F27). Pure.
static func has_photo_piece(r: Ride) -> bool:
	if r == null or r.track == null:
		return false
	for s: TrackSegment in r.track.segments:
		if s.flags & TrackSegment.FLAG_PHOTO != 0:
			return true
	return false


## What the better ride camera adds to a guest's photo chance, in hundredths
## of a percent (DESIGN 11.5, FEATURES F27): PHOTO_PLUS_CHANCE while it is
## fitted and the photo piece is still on the track, else 0. Pure.
static func photo_extra(r: Ride) -> int:
	if r == null or r.extras & extra_bit("photo_plus") == 0 or not has_photo_piece(r):
		return 0
	return PHOTO_PLUS_CHANCE


## The tiles of a ride with track lights (FEATURES F27): every tile its track
## runs over, each once, in track order. Empty without them. Pure.
static func track_light_tiles(r: Ride) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if r == null or r.track == null or r.extras & extra_bit("track_lights") == 0:
		return out
	var seen: Dictionary[Vector2i, bool] = {}
	for s: TrackSegment in r.track.segments:
		for box: Array in s.boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not seen.has(tile):
				seen[tile] = true
				out.append(tile)
	return out


## The station's middle tile, where a themed station counts as scenery
## (FEATURES F27), or (-1, -1) without one. Pure.
static func station_front_tile(r: Ride) -> Vector2i:
	if r == null or r.track == null or r.extras & extra_bit("station_front") == 0 or r.track.station_length <= 0:
		return Vector2i(-1, -1)
	@warning_ignore("integer_division")
	return r.track.station_tile + World.DIRS[r.track.station_dir] * (r.track.station_length / 2)


## B_extras in hundredths (FEATURES F4), added to B before the cap. Pure.
static func extras_bonus(r: Ride) -> int:
	var total: int = 0
	for i: int in EXTRA_IDS.size():
		if r.extras & (1 << i) != 0:
			total += EXTRA_BONUS[i]
	return total


## True for a flat ride in Timed or Power mode: its power is its program
## (FEATURES F2), Mild 2, Normal 3, Wild 4.
static func has_programs(r: Ride) -> bool:
	return r.track == null and r.boats == null and r.def != null and (r.def.mode == "timed" or r.def.mode == "power")


# Flat ride operation -------------------------------------------------------

func _tick_flat(park: Park, r: Ride) -> void:
	var now: int = park.clock.tick
	match r.phase:
		Ride.Phase.IDLE:
			if r.state == Ride.State.OPEN:
				_start_loading(r, now)
		Ride.Phase.LOADING:
			_load_flat(park, r, now)
		Ride.Phase.RUNNING:
			if r.state == Ride.State.BROKEN and r.breakdown == "B6":
				return
			if now >= r.phase_end:
				r.cycles_total += 1
				r.condition = maxi(0, r.condition - RideMath.flat_wear(r.def.wear, r.power if has_programs(r) else 3, r.cycles_total - 1))
				if r.state == Ride.State.OPEN:
					_roll_breakdown(park, r, 1)
				if r.state == Ride.State.BROKEN and r.breakdown == "B6":
					return
				r.phase = Ride.Phase.UNLOADING
				r.phase_start = now
				r.phase_end = now + UNLOAD_TICKS
		Ride.Phase.UNLOADING:
			# The riders step off a few a tick from the start of unloading;
			# the next riders board when the time is up and all are off.
			var clear: bool = _let_off(park, r, 0, r.riders.size(), -1)
			if now >= r.phase_end and clear:
				if r.state == Ride.State.OPEN or r.state == Ride.State.BROKEN:
					_start_loading(r, now)
				else:
					r.phase = Ride.Phase.IDLE
					r.phase_start = now


func _start_loading(r: Ride, now: int) -> void:
	r.phase = Ride.Phase.LOADING
	r.phase_start = now
	r.phase_end = now


func _load_flat(park: Park, r: Ride, now: int) -> void:
	var seats: int = r.riders.size()
	var aboard: int = r.rider_count()
	if r.state == Ride.State.OPEN:
		# Nobody in line boards nobody (station 0 is the ride's own line).
		if not r.queue.is_empty():
			aboard += _board(park, r, 0, seats)
	elif r.state != Ride.State.BROKEN:
		# Closed while loading: anyone aboard rides, else the ride stops.
		if aboard > 0:
			_dispatch_flat(r, now)
		else:
			r.phase = Ride.Phase.IDLE
		return
	if aboard == 0:
		r.idle_ticks += 1
		return
	if r.state == Ride.State.BROKEN:
		return
	if _may_leave(r, aboard, seats, now):
		_dispatch_flat(r, now)


## The loading rules (DESIGN 9.4).
func _may_leave(r: Ride, aboard: int, seats: int, now: int) -> bool:
	return may_leave_since(r, aboard, seats, now, r.phase_start)


## The loading rules for a vehicle that started loading at since. A maximum
## wait of 0 means the player set no limit: then NO_LIMIT_WAIT_S counts, so
## riders aboard are never held for good by a line that stays empty.
func may_leave_since(r: Ride, aboard: int, seats: int, now: int, since: int) -> bool:
	var waited: int = now - since
	if waited < r.min_wait_s * SimClock.TICKS_PER_SECOND:
		return false
	var target: int = 1 if r.load_rule <= 0 else (seats * r.load_rule + 3) / 4
	if aboard >= target:
		return true
	var longest: int = r.max_wait_s if r.max_wait_s > 0 else NO_LIMIT_WAIT_S
	return aboard > 0 and waited >= longest * SimClock.TICKS_PER_SECOND


func _dispatch_flat(r: Ride, now: int) -> void:
	_record_departure(r, now)
	r.phase = Ride.Phase.RUNNING
	r.phase_start = now
	r.phase_end = now + RESTRAINT_TICKS + r.duration_s * SimClock.TICKS_PER_SECOND


## The dispatch interval counts the time between departures less the time the
## vehicle stood empty, so a quiet ride does not look slow (see the report to
## the lead: DESIGN 9.6 open question).
func _record_departure(r: Ride, now: int) -> void:
	if r.last_departure >= 0:
		r.intervals.append(maxi(1, now - r.last_departure - r.idle_ticks))
		while r.intervals.size() > INTERVALS_KEPT:
			r.intervals.remove_at(0)
	r.last_departure = now
	r.idle_ticks = 0


## Boards guests from the front of the line into free seats from first to
## last. Returns how many sat down.
func _board(park: Park, r: Ride, first_seat: int, seat_count: int, station: int = 0) -> int:
	var st: TrackStation = _platform(r, station)
	var seated: int = 0
	var seat: int = first_seat
	var moved: bool = false
	while (r.queue.size() if st == null else st.queue.size()) > 0:
		while seat < first_seat + seat_count and r.riders[seat] != 0:
			seat += 1
		if seat >= first_seat + seat_count:
			break
		# A group boards one vehicle together when it has the seats (DESIGN
		# 7.18). One that would fit an empty vehicle lets this part full one
		# go, once, and keeps its place while the guests behind it who fit
		# take the seats. At the next vehicle it boards as seats allow and
		# meets again at the exit. One too big for any vehicle boards at once.
		var line: PackedInt32Array = r.queue if st == null else st.queue
		var run: int = park.guests.group_run(line)
		if run > seat_count:
			# Never fits: the rest board as seats allow too, chair by chair.
			park.guests.mark_split(line, run)
		elif run > 1 and _free_seats(r, first_seat, seat_count) < run:
			var visit: int = _visit_key(r, first_seat, seat_count)
			if park.guests.passed_over(line[0], visit, run, line):
				seated += _board_behind(park, r, first_seat, seat_count, station, run)
				moved = true
				break
		var guest_id: int = line[0]
		if st == null:
			r.queue.remove_at(0)
		else:
			st.queue.remove_at(0)
		moved = true
		if _seat_guest(park, r, guest_id, seat, station):
			seated += 1
	if moved:
		_notify_queue(park, r, 0, station)
	return seated


## Puts a guest just taken from the line in a seat, if it boards (it pays).
func _seat_guest(park: Park, r: Ride, guest_id: int, seat: int, station: int) -> bool:
	if not park.guests.board(park, guest_id, r):
		return false
	r.riders[seat] = guest_id
	if seat < r.rider_station.size():
		r.rider_station[seat] = station
	r.riders_total += 1
	r.riders_this_month += 1
	return true


## Free seats in a vehicle. Pure.
func _free_seats(r: Ride, first_seat: int, seat_count: int) -> int:
	var free: int = 0
	for s: int in range(first_seat, mini(first_seat + seat_count, r.riders.size())):
		if r.riders[s] == 0:
			free += 1
	return free


## Names one stop of one vehicle at a station: its first seat and the tick it
## began loading there, so the same vehicle waiting over several ticks counts
## once. Pure.
func _visit_key(r: Ride, first_seat: int, seat_count: int) -> int:
	var k: int = first_seat / maxi(1, seat_count)
	var since: int = r.train_since[k] if k < r.train_since.size() else r.phase_start
	return maxi(0, since) * 4096 + (first_seat % 4096) + GuestStore.SPLIT_MARK + 1


## While a group at the front waits, the guests behind it board in line order
## when they fit the free seats: a guest alone, or a whole group that fits.
## Those that do not fit keep their places. Returns how many sat down.
func _board_behind(park: Park, r: Ride, first_seat: int, seat_count: int, station: int, skip: int) -> int:
	var st: TrackStation = _platform(r, station)
	var seated: int = 0
	var free: int = _free_seats(r, first_seat, seat_count)
	var at: int = skip
	while free > 0:
		var line: PackedInt32Array = r.queue if st == null else st.queue
		if at >= line.size():
			break
		var unit: int = park.guests.group_run(line, at)
		if unit > free:
			at += unit
			continue
		for i: int in unit:
			var seat: int = first_seat
			while r.riders[seat] != 0:
				seat += 1
			line = r.queue if st == null else st.queue
			if at >= line.size():
				break
			var guest_id: int = line[at]
			line.remove_at(at)
			if st == null:
				r.queue = line
			else:
				st.queue = line
			if _seat_guest(park, r, guest_id, seat, station):
				seated += 1
			free = _free_seats(r, first_seat, seat_count)
	return seated


func _unload_seats(park: Park, r: Ride, first_seat: int, seat_count: int) -> void:
	park.guests.begin_unload()
	for seat: int in range(first_seat, mini(first_seat + seat_count, r.riders.size())):
		var guest_id: int = r.riders[seat]
		if guest_id != 0:
			r.riders[seat] = 0
			park.guests.alight(park, guest_id, r)
	park.guests.end_unload()


## Lets riders off seats first_seat to first_seat + seat_count - 1 in seat
## order, as many as _off_left still allows this tick: those who boarded at
## station s, or every rider with s = -1. Each steps off at the exit of the
## station it boarded at. True when none of them is left aboard.
func _let_off(park: Park, r: Ride, first_seat: int, seat_count: int, s: int) -> bool:
	var started: bool = false
	var clear: bool = true
	for seat: int in range(first_seat, mini(first_seat + seat_count, r.riders.size())):
		var guest_id: int = r.riders[seat]
		if guest_id == 0 or (s >= 0 and _seat_station(r, seat) != s):
			continue
		if _off_left <= 0:
			clear = false
			break
		if not started:
			started = true
			park.guests.begin_unload()
		var station: int = maxi(0, s)
		r.riders[seat] = 0
		if seat < r.rider_station.size():
			r.rider_station[seat] = 0
		_off_left -= 1
		park.guests.alight(park, guest_id, r, station)
	if started:
		park.guests.end_unload()
	return clear


## A ride broken for HELP_OFF_TICKS with riders aboard (9.10): staff help
## them off at the exit of the station each boarded at, a few a tick, wherever
## the vehicle stands. They think T68. The ride stays broken; its vehicles
## carry on empty once it is repaired.
func _help_off_stuck(park: Park, r: Ride) -> void:
	for seat: int in r.riders.size():
		var guest_id: int = r.riders[seat]
		if guest_id == 0:
			continue
		if _off_left <= 0:
			return
		var station: int = _seat_station(r, seat)
		r.riders[seat] = 0
		if seat < r.rider_station.size():
			r.rider_station[seat] = 0
		_off_left -= 1
		park.guests.help_off(park, guest_id, r, "T68", station)


# Tracked ride operation ----------------------------------------------------

func _tick_tracked(park: Park, r: Ride) -> void:
	var t: TrackRide = r.track
	if t.version != r.track_version:
		r.track_version = t.version
		r.needs_test = true
		# The edit put the trains back in their places, empty and still: the
		# ride starts their cycles over.
		r.train_phase = PackedInt32Array()
		r.train_since = PackedInt32Array()
		r.train_laps = PackedInt32Array()
		sync_platforms(park, r)
	match r.state:
		Ride.State.BUILDING:
			if t.is_circuit_complete():
				r.state = Ride.State.CLOSED
			return
		Ride.State.CLOSED:
			if not t.is_circuit_complete() and r.rider_count() == 0:
				r.state = Ride.State.BUILDING
				return
			# A train stopped by a fault with nobody aboard (R22-M1): the
			# trains go back to the station, so a frozen train never stands on
			# a closed ride. A park saved so by an older build mends here too.
			if r.rider_count() == 0 and t.hazard != TrackRide.Hazard.NONE and t.hazard != TrackRide.Hazard.CRASHED:
				t.reset_trains()
				r.train_phase = PackedInt32Array()
				r.train_since = PackedInt32Array()
				r.train_laps = PackedInt32Array()
				return
			# A chairlift's cable may still be slowing to a stop.
			if r.rider_count() > 0 or _any_running(r) or t.cable_speed > 0.0:
				_operate_tracked(park, r)
		Ride.State.TESTING:
			t.step()
			if t.test_state == TrackRide.TestState.PASSED:
				_test_passed(park, r)
			elif t.test_state == TrackRide.TestState.FAILED:
				if t.hazard == TrackRide.Hazard.CRASHED:
					# A crash in a test, with no riders (9.12): the trains
					# are destroyed and replaced at their cost.
					var count: int = maxi(1, t.crashed_trains().size())
					var cost: int = _charge_trains(park, r, count)
					park.events.push("ride.crashed", {"ride": r.id, "riders": false, "test": true, "trains": count, "cost": cost, "pos": _crash_pos(park, r)})
				_test_failed(park, r)
		Ride.State.OPEN, Ride.State.BROKEN:
			_operate_tracked(park, r)
		Ride.State.CRASHED:
			# The trains stay where they stopped until the player clears it.
			pass


func _any_running(r: Ride) -> bool:
	for phase: int in r.train_phase:
		if phase == Ride.Phase.RUNNING or phase == Ride.Phase.UNLOADING:
			return true
	return false


func _size_trains(r: Ride, now: int) -> void:
	var trains: int = r.trains()
	var seats: int = r.seats_per_dispatch()
	if r.train_phase.size() != trains:
		r.train_phase.resize(trains)
		r.train_since.resize(trains)
		r.train_laps.resize(trains)
		for k: int in trains:
			r.train_phase[k] = Ride.Phase.LOADING
			r.train_since[k] = now
			r.train_laps[k] = 0
	if r.riders.size() != trains * seats:
		r.riders.resize(trains * seats)


func _operate_tracked(park: Park, r: Ride) -> void:
	var t: TrackRide = r.track
	var now: int = park.clock.tick
	_size_trains(r, now)
	if t.cable():
		# A chairlift's cable runs while the ride is open, and after it
		# closes or breaks down until every rider is off (DESIGN 9.5). A
		# vehicle fault or a stopped lift (B3, B4) stops it where it is.
		t.cable_running = (r.state == Ride.State.OPEN or r.rider_count() > 0) and not t.held
	var before: TrackRide.Hazard = t.hazard
	t.step()
	if t.hazard == TrackRide.Hazard.CRASHED and before != TrackRide.Hazard.CRASHED:
		_crash(park, r)
		return
	if t.hazard != TrackRide.Hazard.NONE and r.state == Ride.State.OPEN:
		# A stall or rollback in operation is a vehicle fault (DESIGN 10.5).
		_break(park, r, "B3")
	elif t.hazard != TrackRide.Hazard.NONE and r.state == Ride.State.CLOSED and r.rider_count() > 0:
		# The same on a ride closed while riders finish their run (9.13,
		# R22-M1): the mechanic comes, the riders are helped off, and the
		# repair leaves it Closed (9.11).
		_break(park, r, "B3")
		r.close_after_repair = true
	if r.state == Ride.State.BROKEN and r.breakdown == "B7" and not t.held and t.hazard == TrackRide.Hazard.NONE and not _brake_fault_active(t):
		# The failed brake was passed with nothing ahead: the brake fault
		# becomes a normal stop at the station (9.10).
		t.set_held(true)
	if r.def.mode == "transport" and t.cable():
		_operate_cable(park, r, now)
		return
	if r.def.mode == "transport":
		_operate_transport(park, r, now)
		return
	if r.def.mode == "race" and t.race:
		_operate_race(park, r, now)
		return
	var seats: int = r.seats_per_dispatch()
	for k: int in r.train_phase.size():
		if r.train_phase[k] == Ride.Phase.RUNNING and t.has_returned(k):
			r.train_laps[k] += 1
			if r.train_laps[k] < r.laps and r.state == Ride.State.OPEN and t.can_dispatch(k):
				t.dispatch(k)
				continue
			r.train_phase[k] = Ride.Phase.UNLOADING
			r.train_since[k] = now
			r.cycles_total += 1
			r.condition = maxi(0, r.condition - r.def.wear)
			if r.state == Ride.State.OPEN:
				_roll_breakdown(park, r, r.trains())
		elif r.train_phase[k] == Ride.Phase.UNLOADING:
			if _let_off(park, r, k * seats, seats, -1) and now - r.train_since[k] >= UNLOAD_TICKS:
				r.train_phase[k] = Ride.Phase.LOADING
				r.train_since[k] = now
		else:
			_done_if_empty(r, k, seats, now)
	var k: int = t.train_in_station()
	if k < 0 or k >= r.train_phase.size() or r.train_phase[k] != Ride.Phase.LOADING:
		r.phase = Ride.Phase.RUNNING if _any_running(r) else Ride.Phase.IDLE
		return
	r.phase = Ride.Phase.LOADING
	r.phase_start = r.train_since[k]
	var aboard: int = 0
	for seat: int in range(k * seats, (k + 1) * seats):
		if r.riders[seat] != 0:
			aboard += 1
	if r.state == Ride.State.OPEN:
		aboard += _board(park, r, k * seats, seats)
	if aboard == 0:
		r.idle_ticks += 1
		if not _make_room(r, k, seats, now):
			return
	var leave: bool = false
	if aboard == 0 or r.state == Ride.State.CLOSED:
		leave = true
	elif r.state == Ride.State.OPEN:
		leave = _may_leave(r, aboard, seats, now)
	if leave and t.can_dispatch(k):
		if aboard > 0:
			_record_departure(r, now)
		t.dispatch(k)
		r.train_phase[k] = Ride.Phase.RUNNING
		r.train_since[k] = now
		r.train_laps[k] = 0
		r.phase = Ride.Phase.RUNNING


## A transport ride (DESIGN 9.5): every train stops at every station in
## turn. There the riders who boarded at that station get off, having gone
## all the way round, and that station's line boards. An open ride's train
## leaves after the dwell (the minimum wait, 10 to 60 s) whether or not anyone
## got on; a closed one runs on only while riders are aboard. A train the ride
## has sent off that stands at a station again has arrived there.
func _operate_transport(park: Park, r: Ride, now: int) -> void:
	var t: TrackRide = r.track
	var seats: int = r.seats_per_dispatch()
	if r.rider_station.size() != r.riders.size():
		r.rider_station.resize(r.riders.size())
	var dwell: int = clampi(r.min_wait_s, 10, 60) * SimClock.TICKS_PER_SECOND
	var loading: bool = false
	for k: int in r.train_phase.size():
		var s: int = t.train_station(k)
		if s < 0:
			_done_if_empty(r, k, seats, now)
			# Not standing at a station yet: its dwell starts when it does.
			if r.train_phase[k] == Ride.Phase.LOADING:
				r.train_since[k] = now
			continue
		if r.train_phase[k] == Ride.Phase.RUNNING:
			if s == 0:
				r.cycles_total += 1
				r.condition = maxi(0, r.condition - r.def.wear)
				if r.state == Ride.State.OPEN:
					_roll_breakdown(park, r, r.trains())
			r.train_phase[k] = Ride.Phase.UNLOADING
			r.train_since[k] = now
		if r.train_phase[k] == Ride.Phase.UNLOADING:
			# Nobody to let off here: it loads at once. Else they step off a
			# few a tick and it loads when the time is up and all are off.
			if now != r.train_since[k] or _riders_from(r, k * seats, seats, s) > 0:
				if not _let_off(park, r, k * seats, seats, s) or now - r.train_since[k] < UNLOAD_TICKS:
					continue
			r.train_phase[k] = Ride.Phase.LOADING
			r.train_since[k] = now
		if r.train_phase[k] != Ride.Phase.LOADING:
			continue
		loading = true
		var aboard: int = _riders_from(r, k * seats, seats, -1)
		if r.state == Ride.State.OPEN:
			aboard += _board(park, r, k * seats, seats, s)
		var leave: bool = false
		if r.state == Ride.State.OPEN:
			leave = now - r.train_since[k] >= dwell
		elif r.state == Ride.State.CLOSED:
			leave = aboard > 0 or _make_room(r, k, seats, now)
		if leave and t.can_dispatch(k):
			if s == 0 and aboard > 0:
				_record_departure(r, now)
			t.dispatch(k)
			r.train_phase[k] = Ride.Phase.RUNNING
			r.train_since[k] = now
			r.train_laps[k] = 0
	if loading:
		r.phase = Ride.Phase.LOADING
	else:
		r.phase = Ride.Phase.RUNNING if _any_running(r) else Ride.Phase.IDLE


## A chairlift (DESIGN 9.5). The cable never stops while the ride runs:
## chairs slow through the stations (TrackRide.CHAIR_SLOW), and as a chair
## comes into a station the riders who got on there get off and guests
## waiting there get on, with no dwell. Each pass is served once.
func _operate_cable(park: Park, r: Ride, now: int) -> void:
	var t: TrackRide = r.track
	var seats: int = r.seats_per_dispatch()
	if r.rider_station.size() != r.riders.size():
		r.rider_station.resize(r.riders.size())
	var open: bool = r.state == Ride.State.OPEN
	var standing: bool = t.cable_speed <= 0.0
	for k: int in r.train_phase.size():
		if standing:
			# Nobody gets on or off a standing cable. An empty chair is done
			# until it runs again, so a closed ride counts as empty.
			if _riders_from(r, k * seats, seats, -1) == 0:
				r.train_phase[k] = Ride.Phase.LOADING
			continue
		var s: int = t.train_station(k)
		if s < 0:
			r.train_phase[k] = Ride.Phase.RUNNING
			continue
		if r.train_phase[k] == Ride.Phase.LOADING:
			continue
		if s == 0:
			r.cycles_total += 1
			r.condition = maxi(0, r.condition - r.def.wear)
			if open:
				_roll_breakdown(park, r, r.trains())
		_unload_station(park, r, k * seats, seats, s)
		if open and _board(park, r, k * seats, seats, s) > 0 and s == 0:
			_record_departure(r, now)
		r.train_phase[k] = Ride.Phase.LOADING
		r.train_since[k] = now
	r.phase = Ride.Phase.IDLE if standing else Ride.Phase.RUNNING


## A race (go-karts, DESIGN 9.5). Each kart loads in the station by the
## usual rules and drives on to wait on the grid. A kart nobody is waiting
## for joins the grid empty once its minimum wait is over and someone sits
## on the grid, so the race never waits for karts nobody wants. When every
## kart is on the grid, or all but the one in the station and that one is
## ready, they start together and run the set laps; each unloads in the
## station after the finish and gets its place (TrackRide.place).
func _operate_race(park: Park, r: Ride, now: int) -> void:
	var t: TrackRide = r.track
	var seats: int = r.seats_per_dispatch()
	for k: int in r.train_phase.size():
		if r.train_phase[k] == Ride.Phase.RUNNING and t.has_returned(k):
			r.train_phase[k] = Ride.Phase.UNLOADING
			r.train_since[k] = now
			r.cycles_total += 1
			r.condition = maxi(0, r.condition - r.def.wear)
			if r.state == Ride.State.OPEN:
				_roll_breakdown(park, r, r.trains())
		elif r.train_phase[k] == Ride.Phase.UNLOADING:
			if _let_off(park, r, k * seats, seats, -1) and now - r.train_since[k] >= UNLOAD_TICKS:
				r.train_phase[k] = Ride.Phase.LOADING
				r.train_since[k] = now
		else:
			_done_if_empty(r, k, seats, now)
	var waiting: int = 0
	var riders_waiting: bool = false
	for k: int in r.train_phase.size():
		if t.on_grid(k):
			waiting += 1
			riders_waiting = riders_waiting or _riders_from(r, k * seats, seats, -1) > 0
	var open: bool = r.state == Ride.State.OPEN
	var k: int = t.train_in_station()
	var loading: bool = k >= 0 and k < r.train_phase.size() and r.train_phase[k] == Ride.Phase.LOADING
	if r.state == Ride.State.CLOSED:
		# Closing (DESIGN 9.13): whoever waits on the grid, or sits ready in
		# the station, races now and comes home.
		var home: int = k if loading and _riders_from(r, k * seats, seats, -1) > 0 else -1
		if waiting > 0 or home >= 0:
			t.start_race(r.laps, home)
			if home >= 0:
				r.train_phase[home] = Ride.Phase.RUNNING
				r.train_since[home] = now
		elif loading and _make_room(r, k, seats, now) and t.can_dispatch(k):
			# Empty, with karts behind it to come home: one lap, out of the way.
			t.dispatch(k)
			r.train_phase[k] = Ride.Phase.RUNNING
			r.train_since[k] = now
		r.phase = Ride.Phase.RUNNING if _any_running(r) else Ride.Phase.IDLE
		return
	if not loading:
		r.phase = Ride.Phase.RUNNING if _any_running(r) else Ride.Phase.IDLE
		if open and riders_waiting and waiting == t.trains.size():
			t.start_race(r.laps)
		return
	r.phase = Ride.Phase.LOADING
	r.phase_start = r.train_since[k]
	var aboard: int = _riders_from(r, k * seats, seats, -1)
	if open:
		aboard += _board(park, r, k * seats, seats)
	var ready: bool = false
	if open and aboard > 0:
		ready = _may_leave(r, aboard, seats, now)
	elif open:
		ready = (riders_waiting and now - r.train_since[k] >= r.min_wait_s * SimClock.TICKS_PER_SECOND) or _make_room(r, k, seats, now)
	if aboard == 0:
		r.idle_ticks += 1
	if not ready:
		return
	if waiting == t.trains.size() - 1:
		_record_departure(r, now)
		t.start_race(r.laps, k)
		r.train_phase[k] = Ride.Phase.RUNNING
		r.train_since[k] = now
		r.phase = Ride.Phase.RUNNING
	elif t.can_dispatch(k):
		_record_departure(r, now)
		t.dispatch_to_grid(k)
		r.train_phase[k] = Ride.Phase.RUNNING
		r.train_since[k] = now


## Riders in a train's seats who boarded at station s, or all with s = -1.
func _riders_from(r: Ride, first_seat: int, seat_count: int, s: int) -> int:
	var count: int = 0
	for seat: int in range(first_seat, mini(first_seat + seat_count, r.riders.size())):
		if r.riders[seat] != 0 and (s < 0 or _seat_station(r, seat) == s):
			count += 1
	return count


## An empty vehicle in a station leaves anyway when one with riders waits
## behind it to come home (DESIGN 9.13): at once on a closed ride, after its
## minimum wait on an open one.
func _make_room(r: Ride, k: int, seats: int, now: int) -> bool:
	if r.state == Ride.State.OPEN:
		if now - r.train_since[k] < r.min_wait_s * SimClock.TICKS_PER_SECOND:
			return false
	elif r.state != Ride.State.CLOSED:
		return false
	var t: TrackRide = r.track
	for j: int in mini(r.train_phase.size(), t.trains.size()):
		var tr: TrackTrain = t.trains[j]
		# Standing still outside the stations and off the race grid: something
		# ahead holds it, in the end the vehicle in the station.
		if j == k or tr.phase == TrackTrain.Phase.STATION or tr.grid or tr.frozen or absf(tr.speed) > 0.01:
			continue
		if _riders_from(r, j * seats, seats, -1) > 0:
			return true
	return false


## On a closed ride a vehicle out on its run with nobody aboard has nobody to
## bring home: its run is done, wherever it stops (so the ride can be empty).
func _done_if_empty(r: Ride, k: int, seats: int, now: int) -> void:
	if r.state == Ride.State.CLOSED and r.train_phase[k] == Ride.Phase.RUNNING and _riders_from(r, k * seats, seats, -1) == 0:
		r.train_phase[k] = Ride.Phase.LOADING
		r.train_since[k] = now


func _seat_station(r: Ride, seat: int) -> int:
	return r.rider_station[seat] if seat < r.rider_station.size() else 0


## Lets off at station s the riders who boarded there.
func _unload_station(park: Park, r: Ride, first_seat: int, seat_count: int, s: int) -> void:
	park.guests.begin_unload()
	for seat: int in range(first_seat, mini(first_seat + seat_count, r.riders.size())):
		var guest_id: int = r.riders[seat]
		if guest_id != 0 and _seat_station(r, seat) == s:
			r.riders[seat] = 0
			if seat < r.rider_station.size():
				r.rider_station[seat] = 0
			park.guests.alight(park, guest_id, r, s)
	park.guests.end_unload()


func _test_passed(park: Park, r: Ride) -> void:
	var t: TrackRide = r.track
	# The scenery bonus goes on top of what the test measured (RATINGS 9.7).
	r.base_excitement = t.excitement
	r.excitement = clampi(t.excitement + r.bonus, 0, 1000) if t.excitement >= 0 else t.excitement
	r.intensity = t.intensity
	r.nausea = t.nausea
	r.why = t.why.duplicate()
	r.needs_test = false
	r.test_fail = ""
	r.track_version = t.version
	r.state = Ride.State.CLOSED
	t.reset_trains()
	r.train_phase = PackedInt32Array()
	if not r.price_set_by_player:
		r.price = suggested_price(park, r)
	park.events.push("ride.test_passed", {"ride": r.id, "pos": position_of(park, r)})
	park.records.ride_tested(park, r)
	if r.open_after_test and open_problem(park, r) == "":
		open_ride(park, r)
	r.open_after_test = false


func _test_failed(park: Park, r: Ride) -> void:
	var t: TrackRide = r.track
	r.test_fail = fail_text(t)
	r.needs_test = true
	r.state = Ride.State.CLOSED
	r.open_after_test = false
	t.reset_trains()
	r.train_phase = PackedInt32Array()
	park.events.push("ride.test_failed", {"ride": r.id, "reason": r.test_fail, "pos": position_of(park, r)})


## The words for a failed test, naming the piece (DESIGN 9.14).
static func fail_text(t: TrackRide) -> String:
	if t.overran():
		return "The train came in too fast. Add brakes before the station."
	var piece: int = t.hazard_segment + 1
	match t.hazard:
		TrackRide.Hazard.STALLED:
			return "A train stalled on piece %d.%s" % [piece, _climb_hint(t)]
		TrackRide.Hazard.ROLLED_BACK:
			return "A train rolled back on piece %d.%s" % [piece, _climb_hint(t)]
		TrackRide.Hazard.CRASHED:
			return "A train crashed on piece %d." % piece
		TrackRide.Hazard.TOO_FAST:
			return "A train went faster than this type allows on piece %d." % piece
	return "The test did not finish."


## Advice after a stall or a rollback, for a type with the chain lift: a
## climb there with no chain needs one; a ride with no lift at all may.
static func _climb_hint(t: TrackRide) -> String:
	if TrackBuilder.family_state(null, t.def, "chain_lift") != "ok":
		return ""
	if t.climbs_without_chain(t.hazard_segment):
		return " It climbs there without a chain lift. Make this climb a lift."
	if not t.has_lift():
		return " Add a chain lift to carry the train up."
	return ""


# Crashes (DESIGN 9.12) -------------------------------------------------------

## The track has just crashed in operation. Riders on the crashed trains are
## helped off, think T15 and go home; riders on any other train are helped
## off too. With nobody on the crashed trains it is like a crash in a test:
## the trains are replaced now and the ride is Closed, needing a test. With
## riders the ride is Crashed until the player clears it, and the park takes
## the penalties: safety, f_crash, crash fear, T16 nearby, a news line and a
## pause. Never gory: the trains stop where they are, the view adds smoke.
func _crash(park: Park, r: Ride) -> void:
	var t: TrackRide = r.track
	var now: int = park.clock.tick
	var crashed: PackedInt32Array = t.crashed_trains()
	if crashed.is_empty():
		crashed.append(0)
	var seats: int = r.seats_per_dispatch()
	var hurt: PackedInt32Array = PackedInt32Array()
	var others: PackedInt32Array = PackedInt32Array()
	for seat: int in r.riders.size():
		var guest_id: int = r.riders[seat]
		if guest_id == 0:
			continue
		r.riders[seat] = 0
		if seats > 0 and crashed.has(seat / seats):
			hurt.append(guest_id)
		else:
			others.append(guest_id)
	var pos: Vector3 = _crash_pos(park, r)
	r.breakdown = ""
	r.broke_tick = -1
	r.close_after_repair = false
	r.open_after_test = false
	r.crash_tile = Vector2i(floori(pos.x / World.TILE), floori(pos.z / World.TILE))
	r.train_phase = PackedInt32Array()
	r.train_since = PackedInt32Array()
	r.train_laps = PackedInt32Array()
	r.phase = Ride.Phase.IDLE
	_dismiss_queue(park, r)
	for guest_id: int in others:
		park.guests.help_off(park, guest_id, r)
	if hurt.is_empty():
		var cost: int = _charge_trains(park, r, crashed.size())
		_reset_after_crash(r)
		park.events.push("ride.crashed", {"ride": r.id, "riders": false, "test": false, "trains": crashed.size(), "cost": cost, "pos": pos})
		return
	r.state = Ride.State.CRASHED
	r.crash_trains = crashed.size()
	r.last_crash_tick = now
	crash_tick = now
	crash_tile = r.crash_tile
	crash_ride = r.id
	park.rating.note_crash(park)
	for guest_id: int in hurt:
		park.guests.crash_rider(park, guest_id, r)
	park.events.push("ride.crashed", {
		"ride": r.id, "riders": true, "test": false, "trains": crashed.size(), "sent_home": hurt.size(),
		"pos": pos, "text": CRASH_NEWS % r.name, "pause": true,
	})


## Charges the replacement of destroyed trains to repairs (ledger L33).
func _charge_trains(park: Park, r: Ride, count: int) -> int:
	var cost: int = TrackArea.vehicle_cost(r.def, r.track.cars, count) if r.is_tracked() else 0
	if cost > 0:
		park.finance.add(park, "L33", -cost, r.id)
	return cost


## Back to Closed with new trains in the station, needing a test.
func _reset_after_crash(r: Ride) -> void:
	r.state = Ride.State.CLOSED
	r.needs_test = true
	r.crash_trains = 0
	r.crash_tile = Vector2i(-1, -1)
	r.riders.fill(0)
	r.train_phase = PackedInt32Array()
	r.train_since = PackedInt32Array()
	r.train_laps = PackedInt32Array()
	r.phase = Ride.Phase.IDLE
	if r.is_tracked():
		r.track.reset_trains()


## Where the first crashed train's front car stands. Pure.
func _crash_pos(park: Park, r: Ride) -> Vector3:
	if not r.is_tracked() or r.track.trains.is_empty():
		return position_of(park, r)
	var crashed: PackedInt32Array = r.track.crashed_trains()
	var k: int = crashed[0] if not crashed.is_empty() else 0
	return r.track.car_transform(k, 0).origin


## True while the track's brake fault (B7) waits for a train or is letting
## one through. False for a track without the hook. Pure.
func _brake_fault_active(t: TrackRide) -> bool:
	if not t.has_method("brake_fault_active"):
		return false
	var active: Variant = t.call("brake_fault_active")
	return active is bool and active


## Crash fear (9.12, 7.22): a guest who arrived by 2 months after the ride's
## last crash with riders will not choose it. Pure.
static func crash_fear(r: Ride, arrived_tick: int) -> bool:
	return r.last_crash_tick >= 0 and arrived_tick <= r.last_crash_tick + CRASH_FEAR_TICKS


## True when a tile is within 10 tiles of the park's last crash. Pure.
func near_crash(tile: Vector2i) -> bool:
	if crash_tick < 0 or crash_tile.x < 0:
		return false
	return absi(tile.x - crash_tile.x) <= CRASH_SEEN_TILES and absi(tile.y - crash_tile.y) <= CRASH_SEEN_TILES


## What clearing a crashed ride costs: its destroyed trains at their price.
## Pure.
func clear_cost(r: Ride) -> int:
	if r.state != Ride.State.CRASHED or not r.is_tracked():
		return 0
	return TrackArea.vehicle_cost(r.def, r.track.cars, maxi(1, r.crash_trains))


## The player's Clear (9.12): the destroyed trains are replaced at their
## cost (L33) and the ride is Closed, needing a new test.
func clear_crash(park: Park, r: Ride) -> int:
	var cost: int = clear_cost(r)
	if cost > 0:
		park.finance.add(park, "L33", -cost, r.id)
	_reset_after_crash(r)
	park.events.push("ride.cleared", {"ride": r.id, "cost": cost, "pos": position_of(park, r)})
	return cost


# Breakdowns, repairs, inspections -------------------------------------------

## One draw per cycle or train lap (DESIGN 9.9). A brand new ride does not
## break down in its first month open (in_grace), but the draws are made all
## the same, so the rest of the park draws the same numbers as before.
func _roll_breakdown(park: Park, r: Ride, trains: int) -> void:
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.BREAKDOWNS)
	var chance: int = RideMath.breakdown_chance(reliability(park, r), r.condition, trains)
	if rng.randi_range(0, 999999) >= chance:
		return
	var allowed: PackedStringArray = breakdown_types(r)
	if allowed.is_empty():
		return
	var kind: String = allowed[rng.randi_range(0, allowed.size() - 1)]
	if in_grace(park, r):
		return
	_break(park, r, kind)


## Days a brand new ride runs without a breakdown (DESIGN 9.9), a month.
const GRACE_DAYS: int = SimClock.DAYS_PER_MONTH


## Whether r is in its first month open, so it does not break down: it was
## opened, less than breakdown_grace_days ago, with no age from a scenario and
## no overhaul. Pure.
func in_grace(park: Park, r: Ride) -> bool:
	if r.opened_tick < 0 or r.age_start > 0 or r.overhaul_month >= 0:
		return false
	var days: int = Underground.balance(park, "breakdown_grace_days", GRACE_DAYS, 0, 10000)
	return park.clock.tick - r.opened_tick < days * SimClock.TICKS_PER_DAY


## The breakdown types this ride may have now (DESIGN 9.10).
func breakdown_types(r: Ride) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for kind: String in r.def.breakdowns:
		if not BREAKDOWNS.has(kind):
			continue
		if kind == "B7" and (r.condition >= 40 or r.trains() < 2):
			continue
		if kind == "B4" and not _has_flag(r, TrackSegment.FLAG_LIFT) and not (r.is_tracked() and r.track.cable()):
			continue
		if kind == "B5" and not _has_flag(r, TrackSegment.FLAG_LAUNCH):
			continue
		out.append(kind)
	return out


func _has_flag(r: Ride, flag: int) -> bool:
	if not r.is_tracked():
		return false
	for segment: TrackSegment in r.track.segments:
		if segment.flags & flag:
			return true
	return false


func _break(park: Park, r: Ride, kind: String) -> void:
	r.state = Ride.State.BROKEN
	r.breakdown = kind
	r.broke_tick = park.clock.tick
	r.breakdowns_this_year += 1
	if r.is_tracked() and ["B3", "B4", "B5", "B8"].has(kind):
		r.track.set_held(true)
	elif r.is_tracked() and kind == "B7":
		# DESIGN 9.10: the next brake a train reaches does not slow it. The
		# track does the physics when it has the hook (see _brake_fault_active);
		# until then the line stops at its next boundary like a vehicle fault.
		if r.track.has_method("set_brake_fault"):
			r.track.call("set_brake_fault", true)
		else:
			r.track.set_held(true)
	for guest_id: int in r.queue:
		_think(park, guest_id, "T13", r.id)
	for guest_id: int in r.riders:
		if guest_id != 0:
			_think(park, guest_id, "T13", r.id)
	park.events.push("ride.broke", {"ride": r.id, "breakdown": kind, "pos": position_of(park, r)})


func _think(park: Park, guest_id: int, thought: String, subject: int) -> void:
	var g: Guest = park.guests.guest(guest_id)
	if g != null:
		park.guests.think(park, g, thought, subject)


## Current reliability R in percent (DESIGN 9.9).
func reliability(park: Park, r: Ride) -> int:
	return RideMath.reliability(r.def.reliability, r.age_months(park.clock.tick))


## Base repair time in seconds for the ride's breakdown, before the level factor.
func repair_seconds(r: Ride) -> int:
	var index: int = BREAKDOWNS.find(r.breakdown)
	return REPAIR_SECONDS[index] if index >= 0 else 0


## Broken rides waiting for a mechanic, in the order they broke. Pure.
func rides_needing_repair() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var ticks: PackedInt32Array = PackedInt32Array()
	for id: int in ids:
		var r: Ride = by_id[id]
		if r.state != Ride.State.BROKEN or r.mechanic != 0:
			continue
		var at: int = 0
		while at < out.size() and ticks[at] <= r.broke_tick:
			at += 1
		out.insert(at, id)
		ticks.insert(at, r.broke_tick)
	return out


## True when an open ride's inspection interval has run out (DESIGN 9.9). Pure.
func is_inspection_due(park: Park, r: Ride) -> bool:
	if r.inspect_days <= 0 or r.state != Ride.State.OPEN:
		return false
	return park.clock.tick - r.last_inspection_tick >= r.inspect_days * SimClock.TICKS_PER_DAY


## Rides due an inspection with no mechanic on them, most overdue first. Pure.
func rides_due_inspection(park: Park) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var overdue: PackedInt32Array = PackedInt32Array()
	for id: int in ids:
		var r: Ride = by_id[id]
		if r.mechanic != 0 or not is_inspection_due(park, r):
			continue
		var late: int = park.clock.tick - r.last_inspection_tick - r.inspect_days * SimClock.TICKS_PER_DAY
		var at: int = 0
		while at < out.size() and overdue[at] >= late:
			at += 1
		out.insert(at, id)
		overdue.insert(at, late)
	return out


## For mechanics. Both called by the staff store.
func finish_repair(park: Park, r: Ride) -> void:
	if r.state != Ride.State.BROKEN:
		r.mechanic = 0
		return
	var level: int = 1
	var member: StaffMember = park.staff.member(r.mechanic)
	if member != null:
		level = clampi(member.level, 1, 3)
	r.condition = REPAIR_CONDITION[level - 1]
	r.breakdown = ""
	r.mechanic = 0
	r.broke_tick = -1
	r.last_inspection_tick = park.clock.tick
	if r.is_tracked():
		if r.track.has_method("set_brake_fault"):
			r.track.call("set_brake_fault", false)
		r.track.set_held(false)
	if r.close_after_repair:
		r.state = Ride.State.CLOSED
		r.close_after_repair = false
	else:
		r.state = Ride.State.OPEN
	if not r.is_tracked() and r.boats == null and r.phase == Ride.Phase.RUNNING and park.clock.tick >= r.phase_end:
		r.phase = Ride.Phase.UNLOADING
		r.phase_start = park.clock.tick
		r.phase_end = park.clock.tick + UNLOAD_TICKS
	park.events.push("ride.repaired", {"ride": r.id, "pos": position_of(park, r)})


func finish_inspection(park: Park, r: Ride) -> void:
	r.condition = 100
	r.last_inspection_tick = park.clock.tick
	r.mechanic = 0


# Opening and closing --------------------------------------------------------

## Why the ride cannot open now, or "" when it can. Pure.
func open_problem(park: Park, r: Ride) -> String:
	match r.state:
		Ride.State.OPEN:
			return "already_open"
		Ride.State.BROKEN:
			return "broken"
		Ride.State.BUILDING:
			return "not_complete"
		Ride.State.TESTING:
			return "testing"
		Ride.State.CRASHED:
			return "crashed"
	if r.demolish_pending:
		return "demolishing"
	if r.overhaul_until > 0:
		return "overhaul"
	if r.boats != null:
		var site: Dictionary = BoatHire.dock_problem(park, r.tiles, r.rot, r.base_z, r.id)
		if site.has("error"):
			return str(site["error"])
		if int(site["level"]) != r.boats.level:
			return "no_shore"
	if r.is_tracked() and (r.needs_test or r.excitement < 0):
		return "needs_test"
	if r.entrance.x < 0:
		return "no_entrance"
	if r.exit.x < 0:
		return "no_exit"
	var links: Dictionary = find_links(park, r)
	if int(links["join"]) == 0:
		return "entrance_not_connected"
	return str(exit_problem(park, r).get("problem", ""))


## What is wrong with the ride's exits, for the open check and the ride panel
## (next to the entrance codes in open_problem): {} when every exit leads to
## the paths the park gate is on, else {"problem": code, "station": s}.
## Codes: "no_exit" and "exit_not_connected" for the first station (a
## transport ride's other stations are boarding points only when the player
## joins them), and "exit_cut_off" for any station whose exit path does not
## lead to the gate. Pure: it reads the paths as they are now.
func exit_problem(park: Park, r: Ride) -> Dictionary:
	for s: int in station_count(r):
		var exit_id: int = int(find_links(park, r, s)["exit"])
		if s == 0:
			if r.exit.x < 0:
				return {"problem": "no_exit", "station": 0}
			if exit_id == 0:
				return {"problem": "exit_not_connected", "station": 0}
		if exit_id != 0 and not leads_to_gate(park, exit_id):
			return {"problem": "exit_cut_off", "station": s}
	return {}


## True when a path piece is on the paths the park gate is on, so a guest
## there can walk out. Every path counts while the park has no gate. Pure.
func leads_to_gate(park: Park, node_id: int) -> bool:
	var graph: PathGraph = park.world.paths
	if graph.node(node_id) == null:
		return false
	var gate: int = park.world.gate_node
	if gate == 0 or graph.node(gate) == null:
		return true
	return graph.same_area(node_id, gate)


## Why an open ride has to close by itself: its entrance lost its path, or an
## exit lost its path or no longer leads to the gate. Reads the links found at
## the last path edit. {} when nothing is wrong, else {"problem": code,
## "station": s} with the codes of open_problem and exit_problem. Pure.
func cut_problem(park: Park, r: Ride) -> Dictionary:
	if r.join_node == 0:
		return {"problem": "entrance_not_connected", "station": 0}
	if r.exit_node == 0:
		return {"problem": "exit_not_connected", "station": 0}
	if not leads_to_gate(park, r.exit_node):
		return {"problem": "exit_cut_off", "station": 0}
	for i: int in r.platforms.size():
		var exit_id: int = r.platforms[i].exit_node
		if exit_id != 0 and not leads_to_gate(park, exit_id):
			return {"problem": "exit_cut_off", "station": i + 1}
	return {}


## An open ride whose links were cut closes by itself (DESIGN 9.13 closing:
## riders finish and come out, the line leaves) and says why. A broken one
## closes once it is repaired. Runs after the links are found again.
func _close_if_cut(park: Park, r: Ride) -> void:
	if r.state != Ride.State.OPEN and not (r.state == Ride.State.BROKEN and not r.close_after_repair):
		return
	var cut: Dictionary = cut_problem(park, r)
	if cut.is_empty():
		return
	close_ride(park, r)
	park.events.push("ride.cut_off", {"ride": r.id, "pos": position_of(park, r), "problem": str(cut["problem"]), "station": int(cut["station"])})


## The path piece where a rider of station s steps off: that station's exit
## (the first station's when it has none) when it leads to the gate, else
## the path piece nearest to it that does, else the exit, the entrance's path
## or the gate as before. 0 when there is none. Pure.
func rider_out_node(park: Park, r: Ride, station: int = 0) -> int:
	var graph: PathGraph = park.world.paths
	var exit_id: int = r.exit_node
	var from: Vector2i = r.exit if r.exit.x >= 0 else r.tile
	var st: TrackStation = _platform(r, station)
	if st != null and st.exit_node != 0:
		exit_id = st.exit_node
		from = st.exit
	if graph.node(exit_id) != null and leads_to_gate(park, exit_id):
		return exit_id
	var near: int = _nearest_gate_path(park, from)
	if near != 0:
		return near
	for id: int in [exit_id, r.join_node, park.world.gate_node]:
		if graph.node(id) != null:
			return id
	return 0


## The ordinary path piece on the gate's paths nearest to a tile, in tiles
## across, lower id on a tie. 0 for none. Only used when a ride's exit is cut.
func _nearest_gate_path(park: Park, tile: Vector2i) -> int:
	var graph: PathGraph = park.world.paths
	var gate: int = park.world.gate_node
	if gate == 0 or graph.node(gate) == null:
		return 0
	var gate_area: int = graph.area_of(gate)
	var best: int = 0
	var best_d: int = 0
	for id: int in graph.ids:
		var n: PathNode = graph.nodes[id]
		if n.kind != PathNode.KIND_PATH or graph.area_of(id) != gate_area:
			continue
		var d: int = absi(n.tile.x - tile.x) + absi(n.tile.y - tile.y)
		if best == 0 or d < best_d:
			best = id
			best_d = d
	return best


## Path pieces a mechanic can work from at this ride, best first: its exit,
## its entrance's path, then each other station's exit and entrance path.
## Only pieces that exist, each once. Pure.
func work_nodes(park: Park, r: Ride) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var wanted: PackedInt32Array = PackedInt32Array([r.exit_node, r.join_node])
	for st: TrackStation in r.platforms:
		wanted.append(st.exit_node)
		wanted.append(st.join_node)
	for id: int in wanted:
		if id != 0 and park.world.paths.node(id) != null and not out.has(id):
			out.append(id)
	return out


func open_ride(park: Park, r: Ride) -> void:
	refresh_links(park, r)
	r.state = Ride.State.OPEN
	r.close_after_repair = false
	if r.track != null:
		_step_goal(r)
	if r.opened_tick < 0:
		r.opened_tick = park.clock.tick
		r.last_inspection_tick = park.clock.tick
	if r.is_tracked():
		_size_trains(r, park.clock.tick)
	elif r.boats != null:
		r.boats.load_since = park.clock.tick
	elif r.phase == Ride.Phase.IDLE:
		_start_loading(r, park.clock.tick)
	park.events.push("ride.opened", {"ride": r.id, "pos": position_of(park, r)})


## Closing: no new guests, the line empties, riders finish (DESIGN 9.13).
func close_ride(park: Park, r: Ride) -> void:
	match r.state:
		Ride.State.OPEN:
			r.state = Ride.State.CLOSED
		Ride.State.BROKEN:
			r.close_after_repair = true
		Ride.State.TESTING:
			r.state = Ride.State.CLOSED
			r.open_after_test = false
			if r.track != null:
				r.track.reset_trains()
			r.train_phase = PackedInt32Array()
	_dismiss_queue(park, r)
	park.events.push("ride.closed", {"ride": r.id, "pos": position_of(park, r)})


## True when nobody is aboard or in line and nothing is out on its run, so
## the ride can go (DESIGN 9.13).
func is_empty(r: Ride) -> bool:
	if r.rider_count() > 0 or r.queue.size() > 0:
		return false
	for st: TrackStation in r.platforms:
		if st.queue.size() > 0:
			return false
	for phase: int in r.train_phase:
		if phase == Ride.Phase.RUNNING:
			return false
	if r.boats != null:
		return r.boats.all_home(r)
	return r.is_tracked() or r.phase != Ride.Phase.RUNNING


## Takes the ride out of the park and books the refund (ECONOMY 3). An undo of
## placing reverses the build entry; a demolish is a refund (DESIGN 13.2,
## 21.2). Anyone still aboard is helped off at the exit.
func demolish(park: Park, r: Ride, refund: int, undo: bool) -> void:
	var pos: Vector3 = position_of(park, r)
	# Kept for undo, and for the roll back of an undo that took it away.
	_remember(park, r, refund, undo)
	_was_open.erase(r.id)
	if refund > 0:
		park.finance.add(park, "L20" if undo and not r.scenario_placed else "L16", refund, r.id)
	if r.is_tracked():
		park.world.remove_elements(World.EL_TRACK, r.id)
	remove(park, r.id)
	park.day_night.mark_dirty()
	park.events.push("ride.demolished", {"ride": r.id, "pos": pos})


## Asks for the ride to go when it is empty: it closes now, riders finish and
## the line leaves, then it goes by itself (DESIGN 9.13).
func demolish_when_empty(park: Park, r: Ride) -> void:
	if r.state == Ride.State.OPEN or r.state == Ride.State.TESTING:
		close_ride(park, r)
	r.demolish_pending = true
	r.demolish_since = park.clock.tick
	park.events.push("ride.demolish_waiting", {"ride": r.id, "pos": position_of(park, r)})


func cancel_demolish(park: Park, r: Ride) -> void:
	r.demolish_pending = false
	r.demolish_since = -1
	_was_open.erase(r.id)
	park.events.push("ride.demolish_cancelled", {"ride": r.id, "pos": position_of(park, r)})


## Notes that a ride waiting to be demolished was open when it was asked.
func note_was_open(r: Ride) -> void:
	_was_open[r.id] = true


func was_open(ride_id: int) -> bool:
	return _was_open.has(ride_id)


# Undoing a demolish (DESIGN 21.2) -------------------------------------------

func _remember(park: Park, r: Ride, refund: int, undo: bool = false) -> void:
	var body: PackedInt32Array = park.world.element_boxes(World.EL_RIDE, r.id)
	var rails: PackedInt32Array = park.world.element_boxes(World.EL_TRACK, r.id)
	var all: PackedInt32Array = body.duplicate()
	all.append_array(rails)
	_gone.append({"ride": r, "refund": refund, "body": body, "rails": rails, "ground": park.world.ground_of(all), "was_open": _was_open.has(r.id), "undo": undo, "tick": park.clock.tick})
	_gone = trim_gone(_gone, GONE_STROKES, GONE_MOST)


## The undo memory with only its last strokes kept whole, and at most most
## records: whole old strokes go first. Each record has "tick", newest last.
## StallStore uses it too.
static func trim_gone(list: Array[Dictionary], strokes: int, most: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = list
	var groups: int = 0
	for i: int in range(out.size() - 1, -1, -1):
		if i == out.size() - 1 or int(out[i]["tick"]) != int(out[i + 1]["tick"]):
			groups += 1
			if groups > strokes:
				out = out.slice(i + 1)
				break
	while out.size() > most:
		var first: int = int(out[0]["tick"])
		var n: int = 0
		while n < out.size() and int(out[n]["tick"]) == first:
			n += 1
		# The newest stroke alone is over the ceiling: its oldest records go.
		out = out.slice(n if n < out.size() else out.size() - most)
	return out


## The record of a ride demolished in this session, or {}. Pure.
func gone_record(ride_id: int) -> Dictionary:
	for i: int in range(_gone.size() - 1, -1, -1):
		if (_gone[i]["ride"] as Ride).id == ride_id:
			return _gone[i]
	return {}


## Why a demolished ride can not come back now, as {"error", ...}, or {}
## when it can. Pure.
func restore_problem(park: Park, ride_id: int) -> Dictionary:
	var rec: Dictionary = gone_record(ride_id)
	if rec.is_empty() or by_id.has(ride_id):
		return {"error": "gone"}
	var w: World = park.world
	var ground: PackedInt32Array = rec["ground"]
	if w.ground_of(_boxes_of(rec)) != ground:
		for i: int in range(0, ground.size(), 5):
			var t: Vector2i = Vector2i(ground[i] % w.width, ground[i] / w.width)
			if PackedInt32Array([ground[i], w.tile_low(t), w.tile_top(t), w.water_level(t), w.owned[ground[i]]]) != ground.slice(i, i + 5):
				return {"error": "changed", "tile": t}
	var boxes: PackedInt32Array = _boxes_of(rec)
	for i: int in range(0, boxes.size(), 3):
		var t: Vector2i = Vector2i(boxes[i] % w.width, boxes[i] / w.width)
		var b: Dictionary = w.element_blocker(t, boxes[i + 1], boxes[i + 2])
		if not b.is_empty():
			return {"error": "blocked", "tile": t, "blocker": b}
	var wall: Dictionary = _wall_problem(park, rec)
	if not wall.is_empty():
		return wall
	return {}


## A wall built since a ride was demolished that it would come back into
## (DESIGN 18.1a): on the front edge of one of its gates, or between two of
## its own tiles. Empty when there is none. Pure.
static func _wall_problem(park: Park, rec: Dictionary) -> Dictionary:
	var w: World = park.world
	if not w.has_edge_pieces():
		return {}
	var r: Ride = rec["ride"]
	var body: PackedInt32Array = rec["body"]
	var gates: Array = [[r.entrance, r.entrance_dir], [r.exit, r.exit_dir]]
	for p: TrackStation in r.platforms:
		gates.append([p.entrance, p.entrance_dir])
		gates.append([p.exit, p.exit_dir])
	for gate: Array in gates:
		var tile: Vector2i = gate[0]
		if tile.x < 0:
			continue
		var z: int = r.base_z
		for i: int in range(0, body.size(), 3):
			if body[i] == tile.y * w.width + tile.x:
				z = body[i + 1]
				break
		var id: int = WorldArea.wall_between(park, tile, int(gate[1]), z, z + PathNode.CLEARANCE)
		if id != 0:
			return {"error": "wall", "why": "gate", "tile": tile, "blocker": {"kind": World.EL_SCENERY, "id": id}}
	if r.is_tracked():
		# Track: only a wall the track really runs across, by the rule of
		# building it piece by piece (TrackArea.walls_across_track).
		var crossed: Dictionary = TrackArea.walls_across_track(park, r.track) if r.track != null else {}
		if crossed.is_empty():
			return {}
		var at: Array = crossed.get("tile", [0, 0])
		return {"error": "wall", "tile": Vector2i(int(at[0]), int(at[1])), "blocker": {"kind": World.EL_SCENERY, "id": int(crossed["id"])}}
	# Two of its own tiles side by side with a wall between them.
	for i: int in range(0, body.size(), 3):
		for j: int in range(0, body.size(), 3):
			var a: int = body[i]
			var b: int = body[j]
			var side: int = 1 if b == a + 1 and b % w.width != 0 else (2 if b == a + w.width else -1)
			if side < 0 or not (body[i + 1] < body[j + 2] and body[j + 1] < body[i + 2]):
				continue
			var tile: Vector2i = Vector2i(a % w.width, a / w.width)
			var id: int = WorldArea.wall_between(park, tile, side, maxi(body[i + 1], body[j + 1]), mini(body[i + 2], body[j + 2]))
			if id != 0:
				return {"error": "wall", "tile": tile, "blocker": {"kind": World.EL_SCENERY, "id": id}}
	return {}


static func _boxes_of(rec: Dictionary) -> PackedInt32Array:
	var all: PackedInt32Array = (rec["body"] as PackedInt32Array).duplicate()
	all.append_array(rec["rails"])
	return all


## Puts a demolished ride back as it was (restore_problem() said it can):
## its boxes, its settings, statistics, age, condition and state. Nobody is
## in line or aboard. The caller books the money. Returns the ride.
func restore(park: Park, ride_id: int) -> Ride:
	var rec: Dictionary = gone_record(ride_id)
	_gone.erase(rec)
	var r: Ride = rec["ride"]
	var w: World = park.world
	for pair: Array in [[World.EL_RIDE, rec["body"]], [World.EL_TRACK, rec["rails"]]]:
		var boxes: PackedInt32Array = pair[1]
		for i: int in range(0, boxes.size(), 3):
			var t: Vector2i = Vector2i(boxes[i] % w.width, boxes[i] / w.width)
			w.add_element(t, int(pair[0]), r.id, boxes[i + 1], boxes[i + 2])
			w.mark_dirty(World.LAYER_SCENERY, t)
	by_id[r.id] = r
	var at: int = ids.bsearch(r.id)
	ids.insert(at, r.id)
	r.queue = PackedInt32Array()
	for st: TrackStation in r.platforms:
		st.queue = PackedInt32Array()
	r.riders.fill(0)
	r.rider_station.fill(0)
	r.mechanic = 0
	r.demolish_pending = false
	r.demolish_since = -1
	r.paths_version = -1
	r.bonus_dirty = true
	refresh_links(park, r)
	rebuild_boat_claims()
	park.day_night.mark_dirty()
	park.events.push("ride.placed", {"ride": r.id, "pos": position_of(park, r), "restored": true})
	return r


func start_test(park: Park, r: Ride, open_after: bool) -> void:
	r.state = Ride.State.TESTING
	r.open_after_test = open_after
	r.test_fail = ""
	r.track.reset_trains()
	r.track.start_test()
	park.events.push("ride.test_started", {"ride": r.id, "pos": position_of(park, r)})


## Runs a whole test lap at once, with no park time passing, for a scenario's
## starting park (StartingPark). The lap steps the track as the tick would.
## True when the test passed; false when it failed or ran past max_ticks.
func test_now(park: Park, r: Ride, max_ticks: int) -> bool:
	start_test(park, r, false)
	var t: TrackRide = r.track
	for i: int in max_ticks:
		if t.test_state != TrackRide.TestState.RUNNING:
			break
		t.step()
	if t.test_state == TrackRide.TestState.PASSED:
		_test_passed(park, r)
		return true
	if t.test_state == TrackRide.TestState.FAILED:
		_test_failed(park, r)
	else:
		close_ride(park, r)
		r.needs_test = true
	return false


## Breaks an open ride down at once with the first breakdown its type
## allows (DESIGN 9.10), for a scenario's starting park. False when it has
## none.
func break_now(park: Park, r: Ride) -> bool:
	var allowed: PackedStringArray = breakdown_types(r)
	if allowed.is_empty() or r.state != Ride.State.OPEN:
		return false
	_break(park, r, allowed[0])
	return true


## Ratings and why lines of a flat ride from its settings (RATINGS 12).
## A new bonus from RideBonus (RATINGS 9): flat rides through their rating
## formula, tracked rides on top of their tested excitement.
func set_bonus(r: Ride, total: int) -> void:
	if total == r.bonus:
		return
	if r.track == null:
		r.bonus = total
		if r.def != null:
			update_flat_ratings(r)
		return
	if r.excitement >= 0:
		var base: int = r.base_excitement if r.base_excitement >= 0 else r.excitement - r.bonus
		r.base_excitement = base
		r.excitement = clampi(base + total, 0, 1000)
	r.bonus = total


func update_flat_ratings(r: Ride) -> void:
	var rated: PackedInt32Array = RideMath.flat_ratings(r.def, r.duration_s, r.power, r.bonus)
	# Padded seats (FEATURES F4), rounded half up.
	if r.extras != 0 and has_extra(r, "seats"):
		rated[1] = (rated[1] * SEATS_INTENSITY + 50) / 100
		rated[2] = (rated[2] * SEATS_NAUSEA + 50) / 100
	r.excitement = rated[0]
	r.intensity = rated[1]
	r.nausea = rated[2]
	r.why = RideMath.warning_lines(r.intensity, r.nausea)


# Stale guest ids ------------------------------------------------------------------

## Frees every seat the guest holds, with no ride effects. The guest store
## calls it when its watchdog takes a rider off, so the seat never keeps the
## id of a guest that walked away (QA 2026-12-23 finding 3). True if a seat
## held it.
func drop_rider(r: Ride, guest_id: int) -> bool:
	if r == null or guest_id == 0:
		return false
	var found: bool = false
	for seat: int in r.riders.size():
		if r.riders[seat] == guest_id:
			r.riders[seat] = 0
			found = true
	return found


## After a load, at the first tick: takes out of every ride's seats and lines
## the ids of guests that are not in the park, or not riding or queuing for
## that ride. Saves from before the fix may hold them. Nobody moves.
func drop_stale_guests(park: Park) -> void:
	for id: int in ids:
		var r: Ride = by_id[id]
		for seat: int in r.riders.size():
			if r.riders[seat] != 0 and not park.guests.rides_on(r.riders[seat], r.id):
				r.riders[seat] = 0
		r.queue = _live_line(park, r.queue, r.id)
		for st: TrackStation in r.platforms:
			st.queue = _live_line(park, st.queue, r.id)


## After a load, at the first tick, from the saved state alone: every guest
## riding a ride that holds it in no seat (settle emptied the seats of a ride
## it had to stop) is helped off at that ride's exit, in the guest store's
## order, so nobody waits for the watchdog. A healthy park has no such guest:
## a guest is seated in the same step it boards, on every kind of ride, and
## its seat is emptied in the same step it gets off. A guest whose ride is
## gone is left to the watchdog, as before.
func walk_out_unseated(park: Park) -> void:
	for guest_id: int in park.guests.ids:
		var g: Guest = park.guests.guest(guest_id)
		if g == null or g.state != Guest.State.RIDING:
			continue
		var r: Ride = ride(g.goal_id)
		if r != null and not r.riders.has(guest_id):
			park.guests.help_off(park, guest_id, r)


## The line without the guests that are not queuing for the ride.
func _live_line(park: Park, line: PackedInt32Array, ride_id: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for guest_id: int in line:
		if park.guests.queues_for(guest_id, ride_id):
			out.append(guest_id)
	return out


# Boats ----------------------------------------------------------------------------

## For BoatHire: boards guests into a boat's seats and lets them off.
func board_seats(park: Park, r: Ride, first_seat: int, seat_count: int) -> int:
	return _board(park, r, first_seat, seat_count)


func unload_seats(park: Park, r: Ride, first_seat: int, seat_count: int) -> void:
	_unload_seats(park, r, first_seat, seat_count)


func record_departure(r: Ride, now: int) -> void:
	_record_departure(r, now)


## A boat is back from its trip: one cycle of wear and the breakdown roll for
## one vehicle of the fleet (DESIGN 9.9).
func end_boat_trip(park: Park, r: Ride) -> void:
	r.cycles_total += 1
	r.condition = maxi(0, r.condition - r.def.wear)
	if r.state == Ride.State.OPEN:
		_roll_breakdown(park, r, r.trains())


func claim(tile_index: int) -> void:
	boat_claims[tile_index] = boat_claims.get(tile_index, 0) + 1


func unclaim(tile_index: int) -> void:
	var held: int = boat_claims.get(tile_index, 0) - 1
	if held > 0:
		boat_claims[tile_index] = held
	else:
		boat_claims.erase(tile_index)


func claimed(tile_index: int) -> bool:
	return boat_claims.has(tile_index)


## The claims follow from where the boats are, so a load builds them again.
func rebuild_boat_claims() -> void:
	boat_claims = {}
	for id: int in ids:
		var r: Ride = by_id[id]
		if r.boats == null:
			continue
		for b: int in r.boats.count():
			for t: int in r.boats.claims_of(b):
				claim(t)


## How many boats a boat hire ride has, 0 for other rides. Pure.
func boat_count(r: Ride) -> int:
	return r.boats.count() if r != null and r.boats != null else 0


## Boat i of a boat hire ride in the world, fraction of the way into the
## current tick (0 to 1), for drawing. Front along -Z, origin on the water. Pure.
func boat_transform(park: Park, r: Ride, i: int, fraction: float) -> Transform3D:
	if r == null or r.boats == null:
		return Transform3D.IDENTITY
	return r.boats.transform(park, r, i, fraction)


## True while boat i is moving under oars or pedals. Pure.
func boat_moving(r: Ride, i: int) -> bool:
	return r != null and r.boats != null and r.boats.moving(i)


# Queue and links -------------------------------------------------------------

## Finds the queue line from the entrance outward and the exit path (DESIGN
## 9.1, 5.7). Pure: {"join": node id or 0, "exit": node id or 0,
## "queue": PackedInt32Array of queue node ids, entrance first}.
func find_links(park: Park, r: Ride, station: int = 0) -> Dictionary:
	var st: TrackStation = _platform(r, station)
	if st != null:
		return _links(park, st.entrance, st.entrance_dir, st.exit, st.exit_dir, r.track.station_ground(station))
	return _links(park, r.entrance, r.entrance_dir, r.exit, r.exit_dir, r.base_z)


func _links(park: Park, entrance: Vector2i, entrance_dir: int, exit: Vector2i, exit_dir: int, z: int) -> Dictionary:
	var out: Dictionary = {"join": 0, "exit": 0, "queue": PackedInt32Array()}
	var graph: PathGraph = park.world.paths
	if entrance.x >= 0:
		var first: PathNode = _node_facing(park, entrance + World.DIRS[entrance_dir], entrance_dir, z)
		if first != null and first.kind == PathNode.KIND_PATH:
			out["join"] = first.id
		elif first != null and first.kind == PathNode.KIND_QUEUE:
			# A line can leave the first piece two ways. Take the one that
			# reaches a path, else the first, so a dead end can be shown.
			for way: int in 2:
				var line: PackedInt32Array = _queue_line(graph, first, way)
				if line.is_empty():
					break
				if way == 0:
					out["queue"] = line
				if _touches_path_of(graph, graph.node(line[line.size() - 1])):
					out["queue"] = line
					out["join"] = line[line.size() - 1]
					break
	if exit.x >= 0:
		var exit_node: PathNode = _node_facing(park, exit + World.DIRS[exit_dir], exit_dir, z)
		if exit_node != null and exit_node.kind == PathNode.KIND_PATH:
			out["exit"] = exit_node.id
	return out


## The queue pieces from the first one outward, taking its first (way 0) or
## second (way 1) queue neighbor. The line ends at the last piece that touches
## a path, so a stub past that point does not cut the ride off. Empty when the
## first piece has no such neighbor and way is 1. Pure.
func _queue_line(graph: PathGraph, first: PathNode, way: int) -> PackedInt32Array:
	var line: PackedInt32Array = PackedInt32Array([first.id])
	var seen: Dictionary[int, bool] = {first.id: true}
	var last_touch: int = 0 if _touches_path_of(graph, first) else -1
	var current: PathNode = first
	var skip: int = way
	while line.size() < 10000:
		var next_queue: PathNode = null
		for dir: int in 4:
			var neighbor: PathNode = graph.node(current.links[dir])
			if neighbor == null or seen.has(neighbor.id) or neighbor.kind != PathNode.KIND_QUEUE:
				continue
			if current == first and skip > 0:
				skip -= 1
				continue
			next_queue = neighbor
			break
		if next_queue == null:
			if current == first and way > 0:
				return PackedInt32Array()
			break
		seen[next_queue.id] = true
		line.append(next_queue.id)
		current = next_queue
		if _touches_path_of(graph, current):
			last_touch = line.size() - 1
	return line.slice(0, last_touch + 1) if last_touch >= 0 else line


static func _touches_path_of(graph: PathGraph, n: PathNode) -> bool:
	for dir: int in 4:
		var m: PathNode = graph.node(n.links[dir])
		if m != null and m.kind == PathNode.KIND_PATH:
			return true
	return false


## The path or queue node on a tile whose edge toward the gate is at height z.
func _node_facing(park: Park, tile: Vector2i, dir: int, z: int) -> PathNode:
	return park.world.paths.node_at_edge(tile, (dir + 2) % 4, z)


## follow: guests walking to where a line started go on to where it starts
## now (GuestStore.follow_line). False when the ride itself moved (RideMove):
## then they choose again when they get there.
func refresh_links(park: Park, r: Ride, follow: bool = true) -> void:
	_graph = park.world.paths
	var links: Dictionary = find_links(park, r)
	var old_join: int = r.join_node
	r.join_node = int(links["join"])
	r.exit_node = int(links["exit"])
	# The first look after a load only finds the line again. Nobody moves, or
	# the loaded park would drift from the one that was saved.
	var first_look: bool = r.paths_version < 0
	var moved: bool = not first_look and r.queue_nodes != links["queue"]
	r.queue_nodes = links["queue"]
	r.paths_version = park.world.paths.version
	if moved and not r.queue.is_empty():
		# The line runs another way now: everyone in it steps to their new place.
		_notify_queue(park, r, 0)
	if follow and not first_look and old_join != 0 and r.join_node != 0 and r.join_node != old_join:
		park.guests.follow_line(r.id, old_join, r.join_node)
	for i: int in r.platforms.size():
		var st: TrackStation = r.platforms[i]
		var more: Dictionary = find_links(park, r, i + 1)
		var was_join: int = st.join_node
		st.join_node = int(more["join"])
		if follow and not first_look and was_join != 0 and st.join_node != 0 and st.join_node != was_join:
			park.guests.follow_line(r.id, was_join, st.join_node)
		st.exit_node = int(more["exit"])
		var shifted: bool = not first_look and st.queue_nodes != more["queue"]
		st.queue_nodes = more["queue"]
		if shifted and not st.queue.is_empty():
			_notify_queue(park, r, 0, i + 1)


# Stations (transport rides, DESIGN 9.5) ----------------------------------

## A transport ride's record for station s, or null for station 0 (the
## ride's own fields) and for a station it does not have.
func _platform(r: Ride, s: int) -> TrackStation:
	return r.platforms[s - 1] if s > 0 and s <= r.platforms.size() else null


## Stations a ride has: its first, and a transport ride's platforms.
func station_count(r: Ride) -> int:
	return 1 + r.platforms.size()


## The station whose line, as it lies now, takes in a guest who walked to
## this path node: the node where the line starts, a piece of the line, or a
## path piece linked to its start (where the line ended before it was drawn
## longer, shorter or again). Never a path beside the middle of the line, so
## nobody cuts across its fence. -1 when none does: the ride moved away, or
## its line is gone. Pure.
func station_near(park: Park, r: Ride, node_id: int) -> int:
	var at: int = station_at_join(r, node_id)
	if at >= 0:
		return at
	var n: PathNode = park.world.paths.node(node_id)
	if n == null:
		return -1
	for s: int in station_count(r):
		var join: int = station_join(r, s)
		if join == 0:
			continue
		var line: PackedInt32Array = r.queue_nodes if s == 0 else r.platforms[s - 1].queue_nodes
		if line.has(node_id):
			return s
		if n.kind != PathNode.KIND_PATH:
			continue
		for dir: int in 4:
			var link: int = n.links[dir]
			if link != 0 and link == join:
				return s
	return -1


## The guests in line at station s, front first. Read only.
func station_queue(r: Ride, s: int) -> PackedInt32Array:
	var st: TrackStation = _platform(r, s)
	return r.queue if st == null else st.queue


## The node where guests join station s's line, 0 when it is not a boarding
## point. Station 0 joins as before; another needs both gates on paths.
func station_join(r: Ride, s: int) -> int:
	var st: TrackStation = _platform(r, s)
	if st == null:
		return r.join_node
	return st.join_node if st.boarding() else 0


## The station whose line starts at this path node, or -1.
func station_at_join(r: Ride, node_id: int) -> int:
	if node_id == 0:
		return -1
	if node_id == r.join_node:
		return 0
	for i: int in r.platforms.size():
		if r.platforms[i].join_node == node_id and r.platforms[i].boarding():
			return i + 1
	return -1


## The station where a guest stands in line, or -1.
func station_of_guest(r: Ride, guest_id: int) -> int:
	if r.queue.has(guest_id):
		return 0
	for i: int in r.platforms.size():
		if r.platforms[i].queue.has(guest_id):
			return i + 1
	return -1


## Keeps one station record per run of platform pieces on the track. A
## station that is gone sends its line away; a gate no longer beside its
## platform is taken off. Runs when the track changes.
func sync_platforms(park: Park, r: Ride) -> void:
	if not r.is_tracked():
		return
	var want: int = r.track.station_count() - 1
	var changed: bool = false
	while r.platforms.size() > want:
		var gone: TrackStation = r.platforms[r.platforms.size() - 1]
		r.platforms.remove_at(r.platforms.size() - 1)
		for guest_id: int in gone.queue:
			park.guests.queue_dismissed(park, guest_id)
		changed = true
	while r.platforms.size() < want:
		r.platforms.append(TrackStation.new())
		changed = true
	for i: int in r.platforms.size():
		var st: TrackStation = r.platforms[i]
		var tiles: Array[Vector2i] = r.track.station_tiles(i + 1)
		if st.entrance.x >= 0 and not tiles.has(st.entrance - World.DIRS[st.entrance_dir]):
			st.entrance = Vector2i(-1, -1)
			changed = true
		if st.exit.x >= 0 and not tiles.has(st.exit - World.DIRS[st.exit_dir]):
			st.exit = Vector2i(-1, -1)
			changed = true
	if changed:
		set_elements(park, r)
		refresh_links(park, r)


func queue_capacity(r: Ride, station: int = 0) -> int:
	var st: TrackStation = _platform(r, station)
	return QUEUE_PER_TILE * maxi(1, r.queue_nodes.size() if st == null else st.queue_nodes.size())


func queue_has_room(r: Ride, station: int = 0) -> bool:
	return r.state == Ride.State.OPEN and station_join(r, station) != 0 and station_queue(r, station).size() < queue_capacity(r, station)


## Adds a guest to the end of a station's line. False when full or not open.
func join_queue(_park: Park, r: Ride, guest_id: int, station: int = 0) -> bool:
	if not queue_has_room(r, station) or station_of_guest(r, guest_id) >= 0:
		return false
	var st: TrackStation = _platform(r, station)
	if st == null:
		r.queue.append(guest_id)
	else:
		st.queue.append(guest_id)
	return true


## Takes a guest out of whichever line of the ride it stands in.
func leave_queue(park: Park, r: Ride, guest_id: int) -> void:
	var station: int = station_of_guest(r, guest_id)
	if station < 0:
		return
	var st: TrackStation = _platform(r, station)
	var index: int = 0
	if st == null:
		index = r.queue.find(guest_id)
		r.queue.remove_at(index)
	else:
		index = st.queue.find(guest_id)
		st.queue.remove_at(index)
	_notify_queue(park, r, index, station)


func _notify_queue(park: Park, r: Ride, from_index: int, station: int = 0) -> void:
	var line: PackedInt32Array = station_queue(r, station)
	for i: int in range(from_index, line.size()):
		park.guests.queue_moved(park, line[i], queue_place(park, r, i, station))


func _dismiss_queue(park: Park, r: Ride) -> void:
	var line: PackedInt32Array = r.queue
	r.queue = PackedInt32Array()
	for st: TrackStation in r.platforms:
		line.append_array(st.queue)
		st.queue = PackedInt32Array()
	for guest_id: int in line:
		park.guests.queue_dismissed(park, guest_id)


## World position of place number index in the line, 0 at the entrance. Six
## places share a queue tile, spread from its center toward the next tile.
func queue_place(park: Park, r: Ride, index: int, station: int = 0) -> Vector3:
	var graph: PathGraph = park.world.paths
	var st: TrackStation = _platform(r, station)
	var nodes: PackedInt32Array = r.queue_nodes if st == null else st.queue_nodes
	var gate: Vector3 = gate_center(r.entrance, r.base_z)
	if st != null:
		gate = gate_center(st.entrance, r.track.station_ground(station))
	if nodes.is_empty():
		var join: PathNode = graph.node(r.join_node if st == null else st.join_node)
		return join.center() if join != null else gate
	var slot: int = clampi(index / QUEUE_PER_TILE, 0, nodes.size() - 1)
	var share: float = (clampf(float(index - slot * QUEUE_PER_TILE), 0.0, QUEUE_PER_TILE - 1.0) + 0.5) / QUEUE_PER_TILE
	var here: PathNode = graph.node(nodes[slot])
	if here == null:
		return gate
	var center: Vector3 = here.center()
	var before: Vector3 = gate
	if slot > 0 and graph.node(nodes[slot - 1]) != null:
		before = graph.node(nodes[slot - 1]).center()
	var edge_in: Vector3 = (before + center) * 0.5
	var edge_out: Vector3 = center * 2.0 - edge_in
	if slot + 1 < nodes.size() and graph.node(nodes[slot + 1]) != null:
		edge_out = (center + graph.node(nodes[slot + 1]).center()) * 0.5
	if share < 0.5:
		return edge_in.lerp(center, share * 2.0)
	return center.lerp(edge_out, (share - 0.5) * 2.0)


## World position just outside the exit.
func exit_position(_park: Park, r: Ride, station: int = 0) -> Vector3:
	var st: TrackStation = _platform(r, station)
	if st != null and st.exit.x >= 0:
		var out: Vector2i = World.DIRS[st.exit_dir]
		return gate_center(st.exit, r.track.station_ground(station)) + Vector3(out.x * 2.0, 0.0, out.y * 2.0)
	if r.exit.x < 0:
		return gate_center(r.tile, r.base_z)
	var dir: Vector2i = World.DIRS[r.exit_dir]
	return gate_center(r.exit, r.base_z) + Vector3(dir.x * 2.0, 0.0, dir.y * 2.0)


static func gate_center(tile: Vector2i, z: int) -> Vector3:
	return Vector3(tile.x * World.TILE + 2.0, float(z), tile.y * World.TILE + 2.0)


## Where events about the ride point the camera: its entrance, else its body.
func position_of(_park: Park, r: Ride) -> Vector3:
	if r.entrance.x >= 0:
		return gate_center(r.entrance, r.base_z)
	if not r.tiles.is_empty():
		var a: Vector2i = r.tiles[0]
		var b: Vector2i = r.tiles[r.tiles.size() - 1]
		return Vector3((a.x + b.x + 1) * World.TILE * 0.5, float(r.base_z), (a.y + b.y + 1) * World.TILE * 0.5)
	return gate_center(r.tile, r.base_z)


# Numbers for guests and panels -------------------------------------------------

## Cycle time in ticks for capacity before any departures (DESIGN 9.6). 0 while
## not known (a tracked ride with no passed test).
func nominal_cycle_ticks(r: Ride) -> int:
	if r.is_tracked():
		var m: RideMeasurements = r.track.measurements
		if m == null or m.lap_time <= 0.0:
			return 0
		return RideMath.round_half_up((m.lap_time * r.laps + 30.0) * SimClock.TICKS_PER_SECOND)
	var cycle: int = r.def.cycle_s
	if r.def.mode == "timed" or r.def.mode == "power" or r.def.mode == "boat_hire":
		cycle += r.duration_s - r.def.duration_default
	return maxi(1, cycle) * SimClock.TICKS_PER_SECOND


## Average time between departures in ticks, 0 while not known.
func dispatch_interval_ticks(r: Ride) -> int:
	if r.intervals.size() >= INTERVALS_KEPT:
		var total: int = 0
		for value: int in r.intervals:
			total += value
		return maxi(1, total / r.intervals.size())
	return nominal_cycle_ticks(r) / r.trains()


func capacity_per_month(_park: Park, r: Ride) -> int:
	var interval: int = dispatch_interval_ticks(r)
	if interval <= 0:
		return 0
	return MONTH_MOTION_TICKS * r.seats_per_dispatch() / interval


## Expected wait in game seconds for a guest who joins now (DESIGN 9.6).
func expected_wait(_park: Park, r: Ride, station: int = 0) -> int:
	var seats: int = r.seats_per_dispatch()
	var interval: int = dispatch_interval_ticks(r)
	if seats <= 0 or interval <= 0:
		return 0
	var dispatches: int = (station_queue(r, station).size() + 1 + seats - 1) / seats
	return dispatches * interval / SimClock.TICKS_PER_SECOND


## Guest slots this ride adds to the park (DESIGN 7.4), 0 unless open.
func guest_slots(park: Park, r: Ride) -> int:
	if r.state != Ride.State.OPEN and r.state != Ride.State.BROKEN:
		return 0
	var young: bool = r.age_months(park.clock.tick) < 3
	return RideMath.slots(r.def.category, r.excitement, capacity_per_month(park, r), young)


## Appeal excitement in hundredths (RATINGS 13), -1 while not known.
func appeal(park: Park, r: Ride) -> int:
	var factor: int = 1000
	if r.def != null:
		var water: bool = r.def.category == "water"
		factor = park.weather.appeal_factor(park.services.ride_covered(r), water)
		# Splash jets bring the warm day lift down to SPLASH_WARM_C (FEATURES F4).
		if r.extras != 0 and water and has_extra(r, "splash") and park.weather.temperature >= SPLASH_WARM_C and park.weather.temperature < 26:
			factor = factor * 1200 / 1000
	var value: int = RideMath.appeal(r.excitement, r.age_months(park.clock.tick), factor)
	# A light show is worth more at night (FEATURES F4), as are track lights (F27).
	if r.extras != 0 and (has_extra(r, "lights") or has_extra(r, "track_lights")) and park.day_night.is_night(park):
		value = value * LIGHTS_NIGHT_APPEAL / 1000
	return value


## Fair price in cents for this park's admission mode (ECONOMY 4).
func fair_price(park: Park, r: Ride) -> int:
	return RideMath.fair_ride_price(appeal(park, r), park.finance.admission)


func suggested_price(park: Park, r: Ride) -> int:
	if park.finance.admission == "entrance":
		return 0
	return RideMath.suggested(fair_price(park, r), 10)


## "Suits about p% of guests" (RATINGS 11), -1 while not known.
func suits_percent(r: Ride) -> int:
	return RideMath.suits_percent(r.intensity, r.nausea)


## F_entry in cents from the open rides (ECONOMY 4.3). Pure.
func compute_entry_value(park: Park) -> int:
	var total: int = 0
	for id: int in ids:
		var r: Ride = by_id[id]
		if r.state == Ride.State.OPEN or r.state == Ride.State.BROKEN:
			total += mini(maxi(0, appeal(park, r)), 800)
	var value: int = mini(10000, 1000 + 50 * total / 100)
	if park.finance.admission == "both":
		value /= 2
	return value


func fair_entry(_park: Park) -> int:
	return entry_value


## Ticket income, running cost and profit from the ledger (DESIGN 9.15).
func money_of(park: Park, r: Ride) -> Dictionary:
	var f: Finance = park.finance
	var income_now: int = f.source_total("L11", r.id, 0)
	var cost_now: int = f.source_total("L25", r.id, 0)
	return {
		"income_month": income_now, "income_last_month": f.source_total("L11", r.id, 1),
		"income_year": f.source_this_year(park, "L11", r.id),
		"cost_month": cost_now, "profit_month": income_now + cost_now,
	}


# Saving ----------------------------------------------------------------------

func to_dict() -> Dictionary:
	var list: Array = []
	# A store that never met the paths (no tick, no ride linked yet) saves
	# links_at -1 too, as its loaded copy will once relink() has run, so a
	# park saved before its first tick and its loaded copy save the same.
	var stale: bool = _graph == null or _paths_version != _graph.version
	for id: int in ids:
		var d: Dictionary = _ride_to_dict(by_id[id])
		if _graph != null and stale and by_id[id].paths_version != _graph.version:
			d["links"] = _links_to_dict(by_id[id])
		list.append(d)
	var out: Dictionary = {
		"next_id": next_id, "entry_value": entry_value, "rides": list,
		"crash": {"tick": crash_tick, "tile": SimRead.tile_to(crash_tile), "ride": crash_ride},
	}
	if stale:
		out["links_at"] = _paths_version
	return out


## A ride's links as found at an older path version (see _saved_links).
func _links_to_dict(r: Ride) -> Dictionary:
	var platforms: Array = []
	for st: TrackStation in r.platforms:
		platforms.append({"join": st.join_node, "exit": st.exit_node, "queue": Array(st.queue_nodes)})
	return {"seen": r.paths_version, "join": r.join_node, "exit": r.exit_node, "queue": Array(r.queue_nodes), "platforms": platforms}


func _ride_to_dict(r: Ride) -> Dictionary:
	var out: Dictionary = {
		"id": r.id, "def": r.def.id, "name": r.name, "state": int(r.state),
		"tile": SimRead.tile_to(r.tile), "base_z": r.base_z, "rot": r.rot,
		"entrance": SimRead.tile_to(r.entrance), "entrance_dir": r.entrance_dir,
		"exit": SimRead.tile_to(r.exit), "exit_dir": r.exit_dir,
		"queue": Array(r.queue), "phase": int(r.phase), "phase_start": r.phase_start, "phase_end": r.phase_end,
		"riders": Array(r.riders), "price": r.price, "price_set_by_player": r.price_set_by_player,
		"duration_s": r.duration_s, "power": r.power, "laps": r.laps, "min_wait_s": r.min_wait_s,
		"max_wait_s": r.max_wait_s, "load_rule": r.load_rule, "inspect_days": r.inspect_days,
		"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "why": Array(r.why),
		"bonus": r.bonus, "bonus_parts": Array(r.bonus_parts), "bonus_theme": r.bonus_theme, "base_e": r.base_excitement,
		"needs_test": r.needs_test, "test_fail": r.test_fail, "condition": r.condition,
		"opened_tick": r.opened_tick, "breakdown": r.breakdown, "last_inspection_tick": r.last_inspection_tick,
		"mechanic": r.mechanic, "riders_total": r.riders_total, "riders_this_month": r.riders_this_month,
		"riders_last_month": r.riders_last_month, "breakdowns_this_year": r.breakdowns_this_year,
		"paid": r.paid, "scenario_placed": r.scenario_placed, "open_after_test": r.open_after_test,
		"close_after_repair": r.close_after_repair, "broke_tick": r.broke_tick,
		"intervals": Array(r.intervals), "last_departure": r.last_departure, "idle_ticks": r.idle_ticks,
		"train_phase": Array(r.train_phase), "train_since": Array(r.train_since), "train_laps": Array(r.train_laps),
		"track_version": r.track_version, "cycles_total": r.cycles_total,
		"demolish_pending": r.demolish_pending, "demolish_since": r.demolish_since,
		"last_crash_tick": r.last_crash_tick, "crash_trains": r.crash_trains, "crash_tile": SimRead.tile_to(r.crash_tile),
	}
	# Only a scenario's starting rides have an age at the start, so other
	# parks save as they always did.
	if r.age_start > 0:
		out["age_start"] = r.age_start
	# Colors only when painted, so other parks save as they always did.
	if not PaintPalette.is_default(r.paint):
		out["paint"] = PaintPalette.to_save(r.paint)
	if r.train_look != "":
		out["train_look"] = r.train_look
	if r.music >= 0:
		out["music"] = r.music
	if r.extras != 0:
		out["extras"] = r.extras
	if r.overhaul_month >= 0:
		out["overhaul_month"] = r.overhaul_month
	if r.overhaul_until > 0:
		out["overhaul_until"] = r.overhaul_until
	if r.move_credit > 0:
		out["move_credit"] = r.move_credit
	if r.track != null and r.goal_counted != goal_default(r):
		out["goal_counted"] = r.goal_counted
	if r.boats != null:
		out["boats"] = r.boats.to_dict()
	# A transport ride's other stations, and where its riders boarded. Only
	# written when there are some, so other rides save as they always did.
	if not r.platforms.is_empty():
		var more: Array = []
		for st: TrackStation in r.platforms:
			more.append(st.to_dict())
		out["platforms"] = more
	for at: int in r.rider_station:
		if at != 0:
			out["rider_station"] = Array(r.rider_station)
			break
	if r.is_tracked() and r.track.has_method("to_dict"):
		out["track"] = r.track.call("to_dict")
	return out


## Rebuilds every ride from a save. A ride the loader cannot keep (its
## definition is gone, or its track will not rebuild) is dropped the way
## ARCHITECTURE 11 asks: its tiles, gates and track boxes are freed, what the
## player paid comes back as a refund, and a "ride.dropped" event names it.
## Guests saved in its line or seats find their way back to a path on their
## next update, because the guest store checks for a ride that is gone.
## A bad entry in a list is skipped, never the whole ride, and an odd state
## settles into one that can be closed and demolished (settle()).
func from_dict(park: Park, data: Dictionary) -> bool:
	var list: Array = SimRead.array_at(data, "rides", MAX_RIDES)
	var loaded: Dictionary[int, Ride] = {}
	var order: PackedInt32Array = PackedInt32Array()
	var lost: Array[Dictionary] = []
	dropped = PackedStringArray()
	var top_id: int = 0
	for item: Variant in list:
		if not (item is Dictionary):
			return false
		var d: Dictionary = item
		top_id = maxi(top_id, SimRead.int_at(d, "id", 1, 2147483647, 0))
		var r: Ride = _ride_from_dict(park, d)
		if r == null:
			lost.append(d)
			continue
		if loaded.has(r.id) or (order.size() > 0 and r.id <= order[order.size() - 1]):
			return false
		loaded[r.id] = r
		order.append(r.id)
	by_id = loaded
	ids = order
	next_id = maxi(top_id + 1, SimRead.int_at(data, "next_id", 1, 2147483647, 1))
	entry_value = SimRead.int_at(data, "entry_value", 0, 10000, 1000)
	# Older saves have no crash record.
	var crash: Dictionary = SimRead.dict_at(data, "crash")
	crash_tick = SimRead.int_at(crash, "tick", -1, 1 << 40, -1)
	var crash_at: Variant = SimRead.tile(crash.get("tile"))
	crash_tile = crash_at if crash_at != null else Vector2i(-1, -1)
	crash_ride = SimRead.int_at(crash, "ride", 0, 2147483647, 0)
	if crash_tick < 0 or crash_tile.x < 0:
		crash_tick = -1
		crash_tile = Vector2i(-1, -1)
		crash_ride = 0
	for d: Dictionary in lost:
		_drop(park, d)
	for id: int in ids:
		settle(park, by_id[id])
	rebuild_boat_claims()
	# The world saves ride elements itself. Links come back in relink(),
	# which the loader calls once every part is read.
	_paths_version = -1
	_check_guests = true
	_saved_links = {}
	# -1 is a store that never found its links (no tick yet); -2 none saved.
	_saved_links_at = SimRead.int_at(data, "links_at", -1, 2147483647, -2)
	if _saved_links_at >= -1:
		for item: Variant in SimRead.array_at(data, "rides"):
			if item is Dictionary and (item as Dictionary).get("links") is Dictionary:
				var id: int = SimRead.int_at(item, "id", 1, 2147483647, 0)
				if by_id.has(id):
					_saved_links[id] = (item as Dictionary)["links"]
	return true


## Finds every ride's line, entrance and exit pieces again, as the tick does
## when the paths change. The loader calls it once the whole park is read, so
## a command applied before the first tick sees the same links as in the
## park that was saved (soak, s02 seed 2, tick 100800). No one moves.
func relink(park: Park) -> void:
	_graph = park.world.paths
	_paths_version = park.world.paths.version
	for id: int in ids:
		refresh_links(park, by_id[id])
	var at: int = _saved_links_at
	var links: Dictionary[int, Dictionary] = _saved_links
	_saved_links_at = -2
	_saved_links = {}
	if at < -1 or at >= park.world.paths.version:
		return
	# Saved between a path change and the next tick: the stale links come
	# back, so the next tick finds them again as in the saved park.
	_paths_version = at
	var big: int = 2147483647
	for id: int in ids:
		var d: Dictionary = links.get(id, {})
		if d.is_empty():
			continue
		var r: Ride = by_id[id]
		var platforms: Array = SimRead.array_at(d, "platforms")
		if platforms.size() != r.platforms.size():
			continue
		r.paths_version = SimRead.int_at(d, "seen", -1, park.world.paths.version, maxi(at, -1))
		r.join_node = SimRead.int_at(d, "join", 0, big, 0)
		r.exit_node = SimRead.int_at(d, "exit", 0, big, 0)
		r.queue_nodes = SimRead.ints_kept(d.get("queue"), 1, big)
		for i: int in platforms.size():
			var p: Dictionary = platforms[i] if platforms[i] is Dictionary else {}
			r.platforms[i].join_node = SimRead.int_at(p, "join", 0, big, 0)
			r.platforms[i].exit_node = SimRead.int_at(p, "exit", 0, big, 0)
			r.platforms[i].queue_nodes = SimRead.ints_kept(p.get("queue"), 1, big)


## Frees what a dropped ride still holds in the world, refunds it and tells
## the player. An id another loaded ride uses is left alone.
func _drop(park: Park, d: Dictionary) -> void:
	var id: int = SimRead.int_at(d, "id", 1, 2147483647, 0)
	var name: String = SimRead.text_at(d, "name", "A ride", 40)
	var refund: int = 0
	if not SimRead.bool_at(d, "scenario_placed", false):
		refund = SimRead.int_at(d, "paid", 0, SimRead.MAX_CENTS, 0)
	if id > 0 and not by_id.has(id):
		park.world.remove_elements(World.EL_RIDE, id)
		park.world.remove_elements(World.EL_TRACK, id)
	if refund > 0:
		park.finance.add(park, "L16", refund, id)
	dropped.append(name)
	park.events.push("ride.dropped", {"ride": id, "name": name, "refund": refund})


## Puts a loaded ride into a state it can leave on its own or by a player
## command, so a damaged or hand edited save never leaves a ride stuck.
func settle(park: Park, r: Ride) -> void:
	var now: int = park.clock.tick
	# A crash keeps its stopped trains until the player clears it. One the
	# track does not back up (or an older save's) is Closed and needs a test.
	if r.state == Ride.State.CRASHED and not (r.is_tracked() and r.crash_trains > 0 and r.track.hazard == TrackRide.Hazard.CRASHED and r.track.is_circuit_complete()):
		r.state = Ride.State.CLOSED
		r.needs_test = r.needs_test or r.is_tracked()
	if r.state != Ride.State.CRASHED:
		r.crash_trains = 0
		r.crash_tile = Vector2i(-1, -1)
	if r.state == Ride.State.BROKEN and r.breakdown == "":
		r.state = Ride.State.CLOSED
	if r.state != Ride.State.BROKEN:
		r.breakdown = ""
		r.close_after_repair = false
	if r.state != Ride.State.TESTING:
		r.open_after_test = false
	if r.is_tracked():
		_settle_tracked(r, now)
		# Trains the save had that the track has no room for now are paid
		# back, and the player is told.
		TrackArea.pay_load_cut(park, r)
	elif r.boats != null:
		_settle_boats(r, now)
	else:
		_settle_flat(r, now)
	if r.demolish_pending:
		r.demolish_since = clampi(r.demolish_since, 0, now)
	else:
		r.demolish_since = -1
	if r.state == Ride.State.OPEN and (r.entrance.x < 0 or r.exit.x < 0):
		r.state = Ride.State.CLOSED


func _settle_flat(r: Ride, now: int) -> void:
	if r.state == Ride.State.BUILDING or r.state == Ride.State.TESTING:
		r.state = Ride.State.CLOSED
	r.train_phase = PackedInt32Array()
	r.train_since = PackedInt32Array()
	r.train_laps = PackedInt32Array()
	r.phase_start = mini(r.phase_start, now)
	match r.phase:
		Ride.Phase.IDLE:
			# Nobody stays aboard a ride that is standing still.
			if r.rider_count() > 0:
				r.phase = Ride.Phase.UNLOADING
				r.phase_start = now
				r.phase_end = now
		Ride.Phase.RUNNING:
			r.phase_end = mini(r.phase_end, now + RESTRAINT_TICKS + r.duration_s * SimClock.TICKS_PER_SECOND)
		Ride.Phase.UNLOADING:
			r.phase_end = mini(r.phase_end, now + UNLOAD_TICKS)


## Boat legs and hire times never reach further ahead than a real trip can.
func _settle_boats(r: Ride, now: int) -> void:
	if r.state == Ride.State.BUILDING or r.state == Ride.State.TESTING:
		r.state = Ride.State.CLOSED
	r.train_phase = PackedInt32Array()
	r.train_since = PackedInt32Array()
	r.train_laps = PackedInt32Array()
	var boats: BoatHire = r.boats
	var longest: int = maxi(maxi(BoatHire.LEG_TICKS, BoatHire.DOCK_TICKS), UNLOAD_TICKS)
	var hire_max: int = BoatHire.DOCK_TICKS + maxi(r.duration_s, r.def.duration_max) * SimClock.TICKS_PER_SECOND
	boats.load_since = mini(boats.load_since, now)
	for b: int in boats.count():
		boats.leg_start[b] = mini(boats.leg_start[b], now)
		boats.leg_end[b] = mini(boats.leg_end[b], now + longest)
		boats.hire_end[b] = mini(boats.hire_end[b], now + hire_max)
		if boats.blocked_since[b] > now:
			boats.blocked_since[b] = now


func _settle_tracked(r: Ride, now: int) -> void:
	var t: TrackRide = r.track
	if r.state == Ride.State.CRASHED:
		# Nobody is aboard or in line on a crashed ride, and nothing runs.
		r.riders.fill(0)
		r.rider_station.fill(0)
		r.queue = PackedInt32Array()
		for st: TrackStation in r.platforms:
			st.queue = PackedInt32Array()
		r.train_phase = PackedInt32Array()
		r.train_since = PackedInt32Array()
		r.train_laps = PackedInt32Array()
		r.phase = Ride.Phase.IDLE
		if t.test_state == TrackRide.TestState.RUNNING:
			t.test_state = TrackRide.TestState.NONE
		return
	var odd: bool = false
	if not t.is_circuit_complete():
		odd = r.state != Ride.State.BUILDING or r.rider_count() > 0
		r.state = Ride.State.BUILDING
	elif r.state == Ride.State.BUILDING:
		r.state = Ride.State.CLOSED
	if r.state == Ride.State.TESTING and t.test_state != TrackRide.TestState.RUNNING:
		odd = true
	if r.state != Ride.State.TESTING and t.test_state == TrackRide.TestState.RUNNING:
		odd = true
	if r.state == Ride.State.OPEN and (r.needs_test or r.excitement < 0):
		odd = true
	if r.train_since.size() != r.train_phase.size() or r.train_laps.size() != r.train_phase.size():
		odd = true
	# Trains the save had that the track has no room for now (read before
	# TrackArea.pay_load_cut clears the count, review 2026-12-30 R24-L1): the
	# ride's trains no longer match its train phases and seats.
	if t.trains_cut > 0:
		odd = true
	if odd:
		# Stop everything and start from a closed ride with its trains home.
		# Guests left in the seats are walked out at the first tick (walk_out_unseated).
		if r.state != Ride.State.BUILDING:
			r.state = Ride.State.CLOSED
			r.needs_test = true
		r.open_after_test = false
		if t.test_state == TrackRide.TestState.RUNNING:
			t.test_state = TrackRide.TestState.NONE
		t.reset_trains()
		r.train_phase = PackedInt32Array()
		r.train_since = PackedInt32Array()
		r.train_laps = PackedInt32Array()
		r.riders.fill(0)
		r.rider_station.fill(0)
		r.phase = Ride.Phase.IDLE
		return
	# A train the ride thinks is out but the track has home would never come
	# back: let its riders off instead.
	for k: int in r.train_phase.size():
		r.train_since[k] = mini(r.train_since[k], now)
		# A transport ride's train may be out without having left the first
		# station: it arrives wherever it next stands.
		if r.train_phase[k] == Ride.Phase.RUNNING and (k >= t.trains.size() or (not t.trains[k].dispatched and r.def.mode != "transport")):
			r.train_phase[k] = Ride.Phase.UNLOADING
			r.train_since[k] = now


func _ride_from_dict(park: Park, d: Dictionary) -> Ride:
	var def: RideDef = park.defs.ride(SimRead.text_at(d, "def", ""))
	if def == null:
		return null
	var r: Ride = Ride.new()
	r.def = def
	r.id = SimRead.int_at(d, "id", 1, 2147483647, 0)
	if r.id == 0:
		return null
	# Cleaned like a typed name (review 2026-12-24 L8); nothing left keeps
	# the type's name.
	r.name = CommandInput.clean_text(SimRead.text_at(d, "name", def.name, 4000), RideArea.NAME_MAX)
	if r.name.is_empty():
		r.name = def.name
	r.state = SimRead.int_at(d, "state", 0, Ride.State.CRASHED, Ride.State.CLOSED) as Ride.State
	var tile_value: Variant = SimRead.tile(d.get("tile"))
	var entrance_value: Variant = SimRead.tile(d.get("entrance"))
	var exit_value: Variant = SimRead.tile(d.get("exit"))
	if tile_value == null:
		return null
	r.tile = tile_value
	# A gate that does not read is treated as not built; the player can place
	# it again.
	r.entrance = entrance_value if entrance_value != null else Vector2i(-1, -1)
	r.exit = exit_value if exit_value != null else Vector2i(-1, -1)
	r.base_z = SimRead.int_at(d, "base_z", 0, 64, 0)
	r.rot = SimRead.int_at(d, "rot", 0, 3, 0)
	r.entrance_dir = SimRead.int_at(d, "entrance_dir", 0, 3, 0)
	r.exit_dir = SimRead.int_at(d, "exit_dir", 0, 3, 0)
	if def.kind == "tracked":
		var track_data: Dictionary = SimRead.dict_at(d, "track")
		var t: TrackRide = TrackRide.new()
		t.def = def
		if not t.from_dict(park, track_data):
			return null
		r.track = t
	else:
		r.tiles = footprint(def, r.tile, r.rot)
	var ids_max: int = 2147483647
	# One bad entry is skipped (or, for seats, left empty); the ride stays.
	r.queue = PackedInt32Array()
	for guest_id: int in SimRead.ints_kept(d.get("queue"), 1, ids_max, SimRead.MAX_LIST):
		if not r.queue.has(guest_id):
			r.queue.append(guest_id)
	r.riders = SimRead.ints_filled(d.get("riders"), 0, ids_max, 0, MAX_SEATS)
	for seat: int in r.riders.size():
		if r.riders[seat] != 0 and (r.queue.has(r.riders[seat]) or r.riders.find(r.riders[seat]) < seat):
			r.riders[seat] = 0
	# A transport ride's other stations (at most 3) and where riders boarded.
	# A guest already in another line or seat is left out of this one.
	if r.is_tracked():
		for item: Variant in SimRead.array_at(d, "platforms", 3):
			if item is Dictionary and r.platforms.size() < r.track.station_count() - 1:
				var st: TrackStation = TrackStation.from_dict(item, SimRead.MAX_LIST)
				var kept: PackedInt32Array = PackedInt32Array()
				for guest_id: int in st.queue:
					if not r.queue.has(guest_id) and not r.riders.has(guest_id) and station_of_guest(r, guest_id) < 0:
						kept.append(guest_id)
				st.queue = kept
				r.platforms.append(st)
		while r.platforms.size() < r.track.station_count() - 1:
			r.platforms.append(TrackStation.new())
		r.rider_station = SimRead.ints_filled(d.get("rider_station"), 0, r.platforms.size(), 0, MAX_SEATS)
		r.rider_station.resize(r.riders.size())
	r.why = SimRead.strings_kept(d.get("why"), 64)
	r.intervals = SimRead.ints_kept(d.get("intervals"), 1, ids_max, INTERVALS_KEPT)
	r.train_phase = SimRead.ints_filled(d.get("train_phase"), 0, Ride.Phase.UNLOADING, Ride.Phase.LOADING, 64)
	r.train_since = SimRead.ints_filled(d.get("train_since"), 0, ids_max, 0, 64)
	r.train_laps = SimRead.ints_filled(d.get("train_laps"), 0, 16, 0, 64)
	if def.is_boat_hire():
		r.boats = BoatHire.from_dict(SimRead.dict_at(d, "boats"), def, park.world.width * park.world.height)
		if r.boats == null:
			# Missing or damaged: every boat is tied up at the dock again.
			# Guests saved aboard are walked off by the guest store.
			r.boats = BoatHire.new()
			r.boats.level = park.world.water_level(BoatHire.berths(r.tiles, r.rot)[0])
			r.boats.set_count(BoatHire.default_count(def))
			r.riders = PackedInt32Array()
		var seats_needed: int = r.boats.count() * maxi(0, def.seats)
		if r.riders.size() != seats_needed:
			r.riders.resize(seats_needed)
	elif not r.is_tracked() and r.riders.size() != def.seats:
		r.riders.resize(maxi(0, def.seats))
	r.phase = SimRead.int_at(d, "phase", 0, Ride.Phase.UNLOADING, 0) as Ride.Phase
	r.phase_start = SimRead.int_at(d, "phase_start", 0, ids_max, 0)
	r.phase_end = SimRead.int_at(d, "phase_end", 0, ids_max, 0)
	r.price = SimRead.int_at(d, "price", 0, 4000, 0)
	r.price_set_by_player = SimRead.bool_at(d, "price_set_by_player", false)
	r.duration_s = SimRead.int_at(d, "duration_s", 1, 3600, def.duration_default)
	r.power = SimRead.int_at(d, "power", 1, 5, 3)
	r.laps = SimRead.int_at(d, "laps", 1, 8, 1)
	r.min_wait_s = SimRead.int_at(d, "min_wait_s", 0, 60, 10)
	r.max_wait_s = SimRead.int_at(d, "max_wait_s", 0, 120, 40)
	r.load_rule = SimRead.int_at(d, "load_rule", 0, 4, 2)
	r.inspect_days = SimRead.int_at(d, "inspect_days", 0, 16, 4)
	r.excitement = SimRead.int_at(d, "excitement", -1, 1000, -1)
	r.intensity = SimRead.int_at(d, "intensity", -1, 1500, -1)
	r.nausea = SimRead.int_at(d, "nausea", -1, 1000, -1)
	r.bonus = SimRead.int_at(d, "bonus", 0, RideBonus.CAP_STORY, 0)
	var parts: Variant = SimRead.ints(d.get("bonus_parts"), 0, 1000, 4)
	if parts != null and (parts as PackedInt32Array).size() == 4:
		r.bonus_parts = parts
	r.bonus_theme = SimRead.text_at(d, "bonus_theme", "")
	if r.bonus_theme.length() > 32:
		r.bonus_theme = ""
	r.base_excitement = SimRead.int_at(d, "base_e", -1, 1000, -1)
	r.needs_test = SimRead.bool_at(d, "needs_test", r.is_tracked())
	r.test_fail = SimRead.text_at(d, "test_fail", "")
	r.condition = SimRead.int_at(d, "condition", 0, 100, 100)
	r.opened_tick = SimRead.int_at(d, "opened_tick", -1, ids_max, -1)
	r.age_start = SimRead.int_at(d, "age_start", 0, Ride.MAX_AGE_START, 0)
	r.paint = PaintPalette.from_save(d.get("paint"), def.paint_slots.size())
	r.train_look = RideArea.clean_train_look(def, d.get("train_look"))
	r.music = SimRead.int_at(d, "music", -1, MUSIC_TUNES - 1, -1)
	# Only the extras the ride takes, at most EXTRAS_MAX of them.
	r.extras = SimRead.int_at(d, "extras", 0, EXTRAS_SAVE_MAX, 0) & extras_for(r)
	if extra_count(r) > EXTRAS_MAX:
		r.extras = 0
	@warning_ignore("integer_division")
	r.overhaul_month = SimRead.int_at(d, "overhaul_month", -1, CheckedRead.MAX_TICK / SimClock.TICKS_PER_MONTH, -1)
	r.overhaul_until = SimRead.int_at(d, "overhaul_until", 0, CheckedRead.MAX_TICK, 0)
	# An overhaul under way keeps the ride closed.
	if r.overhaul_until > 0 and r.state == Ride.State.OPEN:
		r.state = Ride.State.CLOSED
	r.goal_counted = r.track != null and SimRead.bool_at(d, "goal_counted", goal_default(r))
	# A timed ride's program is power 2 to 4 (FEATURES F2).
	if def.mode == "timed" and (r.power < 2 or r.power > 4):
		r.power = 3
	r.breakdown = SimRead.text_at(d, "breakdown", "")
	if r.breakdown != "" and not BREAKDOWNS.has(r.breakdown):
		r.breakdown = ""
	r.last_inspection_tick = SimRead.int_at(d, "last_inspection_tick", 0, ids_max, 0)
	r.mechanic = SimRead.int_at(d, "mechanic", 0, ids_max, 0)
	r.riders_total = SimRead.int_at(d, "riders_total", 0, ids_max, 0)
	r.riders_this_month = SimRead.int_at(d, "riders_this_month", 0, ids_max, 0)
	r.riders_last_month = SimRead.int_at(d, "riders_last_month", 0, ids_max, 0)
	r.breakdowns_this_year = SimRead.int_at(d, "breakdowns_this_year", 0, ids_max, 0)
	r.paid = SimRead.int_at(d, "paid", 0, SimRead.MAX_CENTS, 0)
	r.move_credit = SimRead.int_at(d, "move_credit", 0, SimRead.MAX_CENTS, 0)
	r.scenario_placed = SimRead.bool_at(d, "scenario_placed", false)
	r.open_after_test = SimRead.bool_at(d, "open_after_test", false)
	r.close_after_repair = SimRead.bool_at(d, "close_after_repair", false)
	r.broke_tick = SimRead.int_at(d, "broke_tick", -1, ids_max, -1)
	r.last_departure = SimRead.int_at(d, "last_departure", -1, ids_max, -1)
	r.idle_ticks = SimRead.int_at(d, "idle_ticks", 0, ids_max, 0)
	r.track_version = SimRead.int_at(d, "track_version", -1, ids_max, -1)
	r.cycles_total = SimRead.int_at(d, "cycles_total", 0, ids_max, 0)
	r.demolish_pending = SimRead.bool_at(d, "demolish_pending", false)
	r.demolish_since = SimRead.int_at(d, "demolish_since", -1, ids_max, -1)
	r.last_crash_tick = SimRead.int_at(d, "last_crash_tick", -1, ids_max, -1)
	r.crash_trains = SimRead.int_at(d, "crash_trains", 0, 64, 0)
	var crash_value: Variant = SimRead.tile(d.get("crash_tile"))
	r.crash_tile = crash_value if crash_value != null else Vector2i(-1, -1)
	if r.state == Ride.State.BROKEN and r.breakdown == "":
		r.state = Ride.State.CLOSED
	return r
