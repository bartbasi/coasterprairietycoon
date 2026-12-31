# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GuestStore
extends RefCounted
## Every guest: needs, choices, movement, thoughts and arrivals (DESIGN 7, 8).
##
## Two clocks per guest (ARCHITECTURE 8.1). The guest update runs once every
## BEAT seconds, on the tick where tick mod UPDATE_TICKS equals id mod
## UPDATE_TICKS, and counts BEAT seconds. Movement is a segment with a wake in
## the timing wheel at its end. Each tick runs the wheel bucket first
## (insertion order), then the updates (id order).
##
## Needs and happiness are thousandths (0 to 1,000,000). Money is cents.
@warning_ignore_start("integer_division")

const SECOND: int = SimClock.TICKS_PER_SECOND
## One path edge is 4 m and guests walk 1.0 m/s (DESIGN 6.3).
const WALK_TICKS: int = 80
const K: int = 1000
const NEED_MAX: int = 1000000
## One guest in thousandths, times the ticks in a day (DESIGN 7.4).
const SPAWN_STEP: int = 1200000
const SAVE_VERSION: int = 1
## Item ids a guest can carry in Phase 2.
const ITEM_MAP: String = "park_map"
const ITEM_UMBRELLA: String = "umbrella"
## Needs in the urgent order of DESIGN 7.7 step 2.
const NEED_RESTROOM: int = 1
const NEED_THIRST: int = 2
const NEED_HUNGER: int = 3
const NEED_NAUSEA: int = 4
const NEED_ENERGY: int = 5
## Thrill class rows (DESIGN 7.3): share up to (percent), i_hi range, i_lo.
const THRILL_UP_TO: PackedInt32Array = [15, 50, 85, 100]
const THRILL_HI_MIN: PackedInt32Array = [250, 450, 700, 880]
const THRILL_HI_MAX: PackedInt32Array = [450, 700, 880, 990]
const THRILL_LO: PackedInt32Array = [0, 0, 100, 250]
## Nausea class rows: share up to, highest ride nausea, gain per point.
const NAUSEA_UP_TO: PackedInt32Array = [30, 70, 90, 100]
const NAUSEA_LIMIT: PackedInt32Array = [350, 550, 750, 990]
const NAUSEA_GAIN: PackedInt32Array = [120, 90, 65, 45]
## Novelty by times ridden, thousandths (7.8).
const NOVELTY: PackedInt32Array = [1000, 600, 350, 150]
## Cash thresholds after the money doubling (ECONOMY 4.1, DESIGN 28 M1).
const CASH_LOW: int = 2000
const CASH_OUT: int = 600
## How long a guest may sit in a state that others end before it gives up.
const USING_LIMIT: int = 120 * SECOND
const RIDING_LIMIT: int = 1200 * SECOND
## A guest remembers a refusal this long, and at most this many at once, so
## two stalls it refuses at one path piece do not turn it back and forth
## every tick (QA 2026-12-23 finding 5).
const REFUSAL_TICKS: int = 120 * SECOND
const REFUSALS_KEPT: int = 4
## Bench seats and bin size (DESIGN 11.7).
const BENCH_SEATS: int = 2
## Seats at a picnic table (FEATURES F23).
const TABLE_SEATS: int = 4
## How far, in path steps, a guest walks from a stall to a table it found in
## its tile's list (tables within 3 tiles, so at most 6 steps around a
## corner).
const TABLE_WALK: int = 6
## Chance in percent of T70 when a guest sits down to eat at a table.
const TABLE_THOUGHT_PERCENT: int = 25
## Thirst rises at this percent while seated under a parasol at PARASOL_C
## degrees or more.
const PARASOL_THIRST_PERCENT: int = 70
const PARASOL_C: int = 26
## The drinking fountain (F25): one guest at a time for 4 s, thirst -250,
## restroom +5, T71 at 25%. A guest waits up to 30 s for its turn.
const FOUNTAIN_TICKS: int = 4 * SECOND
const FOUNTAIN_THIRST: int = 250
const FOUNTAIN_RESTROOM: int = 5
const FOUNTAIN_THOUGHT_PERCENT: int = 25
const FOUNTAIN_WAIT_TICKS: int = 30 * SECOND
## The weather weight a fountain scores with against drink stalls, in
## thousandths (0.5): any decent drink stall wins, and the fountain is for
## those who find none.
const FOUNTAIN_WEATHER_WEIGHT: int = 500
## DESIGN 7.16: guests under this happiness may break a path item, with
## chance 2 in 1,000 per second.
const VANDAL_BELOW: int = 250000
const VANDAL_PER_MILLE: int = 2
## Each guest's update (_second) runs every BEAT seconds and counts BEAT
## times: needs, happiness, the chances and the counters in seconds. Until
## 2026-12-24 needs ran every second and only happiness every BEAT seconds.
const BEAT: int = 2
## Ticks between two updates of one guest; also the number of update slots.
const UPDATE_TICKS: int = BEAT * SECOND
## Path item roles in the order of their T37 subject codes (1 to 4).
const ITEM_ROLES: PackedStringArray = ["bench", "bin", "lamp", "screen", "mister", "table", "fountain"]
## DESIGN 7.6, 12.5: happiness per second inside an entertainer's radius at
## level factor 1.0, in thousandths; 7.9: queue patience inside it, and the
## cap with every factor, in thousandths.
const CHEER_GAIN: int = 500
const CHEER_PATIENCE: int = 1300
const PATIENCE_CAP: int = 1800
## DESIGN 11.7, 7.9, 7.6: queue screen patience factor and happiness per
## second while queuing in a screen's reach, in thousandths.
const SCREEN_PATIENCE: int = 1400
## A working mister over the queue on a hot day (FEATURES F10): patience
## times 1.2 and thirst rising at 70%, from MISTER_HEAT_C up.
const MISTER_PATIENCE: int = 1200
const MISTER_THIRST: int = 700
const MISTER_HEAT_C: int = 24
const SCREEN_GAIN: int = 100
## DESIGN 11.6 with the doubled guest money (ECONOMY 3): a cash machine pays
## out a whole dollar amount from $80 to $200, at most twice a visit.
const ATM_USES: int = 2
const ATM_MIN: int = 8000
const ATM_MAX: int = 20000
## DESIGN 11.5: the photo chance is 15% plus 3% per point of E_app.
const PHOTO_BASE: int = 15
const PHOTO_PER_E: int = 3
## Most rides a guest remembers a queue screen thought for (T49).
const MAX_SCREENED: int = 64
## DESIGN 7.6, 18.4: scenery value within 2 tiles that cheers guests, the
## gain per second, and the happiness it stops at, in thousandths.
const SCENERY_GOOD: int = 30
const SCENERY_GAIN: int = 200
const SCENERY_BELOW: int = 900000
## DESIGN 7.21 (T42, T43): hot and cold days, in whole degrees C.
const HOT_C: int = 28
const COLD_C: int = 8
const BIN_SIZE: int = PathNode.BIN_SIZE
## Guests in the 3 by 3 tiles around a guest that make it crowded (DESIGN
## 7.6, 7.22, T47).
const CROWD_AT: int = 36
## A guest with no map sees a ride within this many tiles, plus 1 for each
## meter of its height (sight_tiles, 7.8). Stalls: 24 tiles (_knows).
const SEE_TILES: int = 32
## Seconds a guest carries an empty container looking for a bin (7.13).
const BIN_LOOK_S: int = 60
## Seconds between stranded checks for a guest whose paths did not change.
const STRANDED_RECHECK_S: int = 30
## Far bound on the bench search, in nodes visited.
const BENCH_SEARCH_NODES: int = 600
const BENCH_SEARCH_TILES: int = 30

var by_id: Dictionary[int, Guest] = {}
## Ascending. Simulation loops walk this, never the dictionary.
var ids: PackedInt32Array = PackedInt32Array()
## The same guests in the same order as ids, so a loop over all of them needs
## no lookup in by_id. Kept by _add, _remove_gone and from_dict; read it
## through in_order().
var _list: Array[Guest] = []
var next_id: int = 1
## Guests past the gate, kept as a count so panels read it for free.
var in_park: int = 0
var arrivals_this_month: int = 0
var turned_away_this_month: int = 0
var arrivals_today: int = 0
var turned_away_today: int = 0
## Leave reason to count, for today (DESIGN 7.20).
var left_today: Dictionary[String, int] = {}
var arrivals_last_month: int = 0
var turned_away_last_month: int = 0
## The arrival rate in thousandths of a guest per day, recomputed at every
## second boundary (DESIGN 7.4). The fair entrance value F_entry is kept by
## the ride store (park.rides.entry_value).
var arrival_rate: int = 0
## Below zero for a while after a group arrives: a group uses one arrival
## for each member.
var arrival_acc: int = 0
## Guest groups (DESIGN 7.18): member lists and meeting points.
var groups: GuestGroups = GuestGroups.new()
## Goes up whenever guests may have made new work for a handyman (litter on
## a clean piece, vomit, a bin passing half full). Not saved: the staff store
## only compares it with itself to skip searches that would find nothing.
## Code that adds litter some other way must raise it too.
var dirt_made: int = 0

## Timing wheel: tick to guest ids in insertion order. Stale entries (the
## guest's wake_tick moved) are skipped.
var _wheel: Dictionary[int, Array] = {}
## Guest ids by id mod 20, ascending.
var _slots: Array[PackedInt32Array] = []
var _gone: int = 0
## The ids of the guests counted in _gone, so removing them does not walk
## every guest.
var _gone_ids: PackedInt32Array = PackedInt32Array()
## Thought counts: the running day, and the last 10 finished days.
var _day_bucket: Dictionary[String, int] = {}
var _buckets: Array[Dictionary] = []
var _summary: Array[Dictionary] = []
## Caches rebuilt from park state whenever it changes, never saved.
var _crowd: PackedInt32Array = PackedInt32Array()
var _crowd_w: int = 0
var _crowd_h: int = 0
var _bench_role: Dictionary[String, String] = {}
## Guests sitting on each bench, by bench key. Rebuilt on load from the
## sitting guests, so it needs no save.
var _bench_use: Dictionary[int, int] = {}
## Drinking fountains in use (F25), by fountain key: Vector2i(guest id, the
## tick the drink ends). Saved only while one is in use. An entry whose tick
## has passed is free.
var _fountain_use: Dictionary[int, Vector2i] = {}
## Parasol tables by item definition id, looked up once.
var _item_parasol: Dictionary[String, bool] = {}
## Ride entrances within 3 tiles of each tile (7.22), and a flag per tile so
## the second update can skip the lookup.
var _entrances: Dictionary[int, PackedInt32Array] = {}
## _queue_tiles(): per ride, its queue pieces by tile and what they were
## built from ([paths version, each line's nodes]).
var _qt_tiles: Dictionary[int, Dictionary] = {}
var _qt_from: Dictionary[int, Array] = {}
var _entrance_near: PackedByteArray = PackedByteArray()
var _ride_sig: int = 0
var _stalls_at: Dictionary[int, PackedInt32Array] = {}
## Per tick reads for the once a second updates, set by _refresh_caches at
## the start of tick(). Weather and night change only between ticks.
var _t_rng: RandomNumberGenerator = null
var _t_raining: bool = false
var _t_heavy: bool = false
var _t_temp: int = 20
var _t_thirst: int = 1000
var _t_night: bool = false
## A crash in the last second, a fireworks show running, vandalism on.
var _t_show: bool = false
var _t_vandal: bool = false
## The tick the reads above belong to, -1 for none yet.
var _t_at: int = -1
var _stall_sig: int = 0
## [shape version, path version, the stall store's path version, ride count,
## next ride id, stall count, next stall id] the signatures were last worked
## out at.
var _sig_key: PackedInt64Array = PackedInt64Array()
## The bins that are full, as node * 4 + edge, so a park with none skips the
## overflowing bin check. Bins only fill in _use_bin; anything that empties or
## removes one is caught by _prune_full_bins at the start of every tick, so
## the list matches the world whenever guests read it. Not saved: rebuilt
## from the world on load. Only its size is used, never its order.
var _full_bin_keys: PackedInt32Array = PackedInt32Array()
var _exit_buf: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _top_id: PackedInt32Array = PackedInt32Array([0, 0, 0])
## The order _decide() tries the needs below the urgent level (7.7).
const SEEK_ORDER: PackedInt32Array = [NEED_RESTROOM, NEED_THIRST, NEED_HUNGER, NEED_NAUSEA, NEED_ENERGY]
## Ride values for ride choice that hold for the whole guest phase of a tick
## (appeal, seats, dispatch interval, cover), built by the first choice in
## the tick. Used only while tick() runs (_rt_ok), so a command or a test
## that changes a ride between ticks never reads an old value.
var _rt_ok: bool = false
## True between begin_unload() and end_unload().
var _unloading: bool = false
var _rt_tick: int = -1
var _rt_appeal: PackedInt32Array = PackedInt32Array()
var _rt_seats: PackedInt32Array = PackedInt32Array()
var _rt_interval: PackedInt32Array = PackedInt32Array()
var _rt_covered: PackedByteArray = PackedByteArray()
## Money off (DESIGN 4.2, Finance.enabled false): guests pay nothing and
## never refuse for price. Read from the finance at each tick and load.
var _money_off: bool = false
## Each ride's walking field to its line for this tick (PathGraph.field_of),
## let go at the end of the tick so the graph never copies a field it changes.
var _rt_field: Array[PackedInt32Array] = []
var _rt_entrance: PackedInt32Array = PackedInt32Array()
var _rt_join: PackedInt32Array = PackedInt32Array()
var _rt_known: PackedByteArray = PackedByteArray()
var _rt_platforms: PackedByteArray = PackedByteArray()
## How far each ride is seen by a guest with no map, squared (sight_tiles).
var _rt_sight: PackedInt32Array = PackedInt32Array()
## The same for a guest near a working signpost (FEATURES F24): sight_tiles
## plus Signposts.SIGHT_BONUS, squared.
var _rt_sight_far: PackedInt32Array = PackedInt32Array()
## A ride's row is filled the first time a choice gets past the quick tests
## for it in this build of the table (_ride_row): _rt_row[i] == _rt_build
## when it is. Appeal, seats and interval come later still, when a choice
## first scores the ride: _rt_stamp[i] == _rt_build. Most choices turn many
## rides down before either, and nothing in the guests' part of a tick
## changes these values (rides move and dispatch in the rides' part, fields
## are built at the end of the tick).
var _rt_row: PackedInt64Array = PackedInt64Array()
var _rt_stamp: PackedInt64Array = PackedInt64Array()
var _rt_build: int = 0
## The dispatch interval changes when a ride dispatches, so in the rides'
## part it is read again for each ride's unload: _rt_wait[i] ==
## _rt_wait_build when it was read for this one.
var _rt_wait: PackedInt64Array = PackedInt64Array()
var _rt_wait_build: int = 0
## True while RideStore steps the rides (begin_ride_steps to end_ride_steps).
## The riders let off by every ride in that loop share one build of the
## table: rows and appeal read nothing a ride's step changes (links and
## bonuses are done before the loop, fields at the end of the tick, cover in
## the services' part), only the interval is read again per unload.
var _ride_steps: bool = false
var _top_score: PackedInt32Array = PackedInt32Array([0, 0, 0])


func _init() -> void:
	_slots.resize(UPDATE_TICKS)
	for i: int in UPDATE_TICKS:
		_slots[i] = PackedInt32Array()


func guest(id: int) -> Guest:
	return by_id.get(id)


## True when the guest is in the park and aboard the ride. Pure.
func rides_on(guest_id: int, ride_id: int) -> bool:
	var g: Guest = by_id.get(guest_id)
	return g != null and g.state == Guest.State.RIDING and g.goal_id == ride_id


## True when the guest is in the park and in the ride's line. Pure.
func queues_for(guest_id: int, ride_id: int) -> bool:
	var g: Guest = by_id.get(guest_id)
	return g != null and g.state == Guest.State.QUEUING and g.goal_id == ride_id


# ---------------------------------------------------------------- the tick


func tick(park: Park) -> void:
	var now: int = park.clock.tick
	_refresh_caches(park)
	_rt_ok = true
	_rt_tick = -1
	if _wheel.has(now):
		var bucket: Array = _wheel[now]
		_wheel.erase(now)
		for id: int in bucket:
			var g: Guest = by_id.get(id)
			if g == null or g.wake_tick != now:
				continue
			g.wake_tick = -1
			_on_wake(park, g, now)
			# Only a leader passes its moves on; a follower never leads.
			if g.group_id != 0 and g.follow == 0:
				groups.sync(self, park, g, now)
	if park.rides.crash_tick == now:
		_see_crash(park)
	var slot: PackedInt32Array = _slots[now % UPDATE_TICKS]
	for id: int in slot:
		var g: Guest = by_id[id]
		if g.state != Guest.State.GONE:
			_second(park, g, now)
			if g.group_id != 0 and g.follow == 0:
				groups.sync(self, park, g, now)
	_rt_ok = false
	_rt_field.clear()
	_rt_tick = -1


## A crash with riders (9.12, 7.22): every guest within 10 tiles thinks T16
## on the tick of the crash, not at its next update. One pass over the
## guests, only on that tick.
func _see_crash(park: Park) -> void:
	for id: int in ids:
		var g: Guest = by_id[id]
		if g.state == Guest.State.GONE or g.state == Guest.State.RIDING or g.leave_reason == "crash":
			continue
		if park.rides.near_crash(_guest_tile(park, g)):
			think(park, g, "T16", park.rides.crash_ride)


## Builds the crowd grid, the entrance marks and the other caches the tick
## builds first, so a command applied before the first tick after a load
## (a ride closing, which sends its line away) reads them as in the park
## that was saved. Called by Park.after_load().
func after_load(park: Park) -> void:
	_refresh_caches(park)


func tick_arrivals(park: Park) -> void:
	var now: int = park.clock.tick
	if now % SECOND == 0:
		arrival_rate = _compute_rate(park)
	if park.scenario.park_open and park.world.arrival_node != 0 and park.world.gate_node != 0:
		arrival_acc += arrival_rate
		var in_groups: bool = park.scenario.def != null and park.scenario.def.groups
		while arrival_acc >= SPAWN_STEP:
			arrival_acc -= SPAWN_STEP
			if in_groups:
				# 7.4 counts guests, so a group uses one arrival per member.
				arrival_acc -= SPAWN_STEP * (groups.spawn(self, park, now) - 1)
			else:
				_spawn(park, now)
	if _gone > 0:
		if not groups.members.is_empty():
			groups.on_gone(self, park, now)
		_remove_gone()


func end_day(park: Park) -> void:
	_buckets.append(_day_bucket)
	_day_bucket = {}
	while _buckets.size() > 10:
		_buckets.remove_at(0)
	_rebuild_summary(park)
	arrivals_today = 0
	turned_away_today = 0
	left_today = {}
	if park.clock.ends_month():
		arrivals_last_month = arrivals_this_month
		turned_away_last_month = turned_away_this_month
		arrivals_this_month = 0
		turned_away_this_month = 0


## Most guests the park's rides can draw (DESIGN 7.4). Pure.
func park_capacity(park: Park) -> int:
	var total: int = 50
	for ride_id: int in park.rides.ids:
		total += park.rides.guest_slots(park, park.rides.ride(ride_id))
	return total


## Arrival rate in thousandths of a guest per day, the integer path of 7.4:
## each factor in thousandths, in the order of the table, dividing by 1000
## after each step. A factor of 1000 leaves the rate exactly as it was.
func _compute_rate(park: Park) -> int:
	if not park.scenario.park_open:
		return 0
	var cap: int = park_capacity(park)
	var limit: int = 2000
	if park.scenario.def != null:
		limit = clampi(park.scenario.def.guest_limit, 0, 2000)
	if in_park >= limit:
		return 0
	var rate: int = cap * K
	rate = rate * park.rating.f_rating() / K
	rate = rate * park.weather.f_season(park) / K
	rate = rate * park.weather.f_weather() / K
	rate = rate * park.marketing.f_market() / K
	rate = rate * park.rating.f_awards() / K
	rate = rate * park.rating.f_crash(park) / K
	rate = rate * park.day_night.f_night(park) / K
	if in_park * 2 > cap * 3:
		rate = rate * 200 / K
	elif in_park > cap:
		rate = rate * 500 / K
	return rate / 25


# ---------------------------------------------------------------- arrivals


func _spawn(park: Park, now: int, from: RandomNumberGenerator = null) -> void:
	var rng: RandomNumberGenerator = from if from != null else park.rng.stream(RngStreams.ARRIVALS)
	var g: Guest = Guest.new()
	g.id = next_id
	next_id += 1
	var cash_min: int = 6000
	var cash_max: int = 14000
	if park.scenario.def != null:
		cash_min = park.scenario.def.guest_cash_min
		cash_max = maxi(cash_min, park.scenario.def.guest_cash_max)
	g.cash = rng.randi_range(cash_min / 100, cash_max / 100) * 100
	var roll: int = rng.randi_range(0, 99)
	var cls: int = 0
	while roll >= THRILL_UP_TO[cls]:
		cls += 1
	g.thrill_class = cls
	g.intensity_high = rng.randi_range(THRILL_HI_MIN[cls], THRILL_HI_MAX[cls])
	g.intensity_low = THRILL_LO[cls]
	roll = rng.randi_range(0, 99)
	cls = 0
	while roll >= NAUSEA_UP_TO[cls]:
		cls += 1
	g.nausea_class = cls
	if cash_max > cash_min:
		g.price_tolerance = 90 + 50 * (g.cash - cash_min) / (cash_max - cash_min)
	else:
		g.price_tolerance = 115
	g.patience_s = rng.randi_range(150, 400)
	g.max_visit_s = rng.randi_range(1080, 2160)
	g.hunger = rng.randi_range(100, 400) * K
	g.thirst = rng.randi_range(100, 400) * K
	g.restroom = rng.randi_range(0, 300) * K
	g.nausea = 0
	g.energy = rng.randi_range(800, 1000) * K
	g.happiness = rng.randi_range(600, 750) * K
	if rng.randi_range(0, 99) < 10:
		g.items.append(ITEM_MAP)
	if rng.randi_range(0, 99) < 5:
		g.items.append(ITEM_UMBRELLA)
	g.name = GuestNames.make(rng)
	g.look = rng.randi_range(0, 15)
	if park.marketing.has_vouchers():
		g.voucher = park.marketing.draw_voucher(park)
	g.state = Guest.State.ARRIVING
	g.node = park.world.arrival_node
	g.from_node = g.node
	var start: PathNode = park.world.paths.node(g.node)
	var pos: Vector3 = start.center() if start != null else Vector3.ZERO
	g.seg_a = pos
	g.seg_b = pos
	g.seg_t0 = now
	g.seg_t1 = now
	g.state_tick = now
	_add(g)
	park.world.paths.request(park.world.gate_node)
	_schedule(g, now + 1)


## Guests already in the park when a player's scenario starts (DESIGN 4.3
## step 2): count guests made by the normal rules (7.3) from a generator
## seeded with seed_value, each on a path piece drawn uniformly (not road,
## not queue), with a time in the park drawn from 0 to half its visit. The
## lowest ids, lost_pct percent of them, start lost (7.15). Counts against
## the guest limit. Returns how many were placed. Called once, at the start.
func place_at_start(park: Park, count: int, lost_pct: int, seed_value: int) -> int:
	var spots: PackedInt32Array = PackedInt32Array()
	for node_id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(node_id)
		if n != null and n.kind == PathNode.KIND_PATH and park.world.is_owned(n.tile):
			spots.append(node_id)
	if spots.is_empty() or count <= 0:
		return 0
	var limit: int = park.scenario.def.guest_limit if park.scenario.def != null else count
	count = mini(count, maxi(0, limit - in_park))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var now: int = park.clock.tick
	var lost: int = count * clampi(lost_pct, 0, 100) / 100
	for i: int in count:
		_spawn(park, now, rng)
		var g: Guest = by_id[next_id - 1]
		g.voucher = ""
		g.node = spots[rng.randi_range(0, spots.size() - 1)]
		g.from_node = g.node
		var pos: Vector3 = park.world.paths.node(g.node).center()
		g.seg_a = pos
		g.seg_b = pos
		g.inside = true
		in_park += 1
		g.arrived_tick = now - rng.randi_range(0, g.max_visit_s / 2) * SECOND
		_crowd_set(park, g)
		g.state = Guest.State.WANDERING
		if i < lost:
			g.lost_s = 60
			g.decide_tick = now + 30 * SECOND
		else:
			g.decide_tick = now + 1
	return count


## A VIP (DESIGN 7.19): an ordinary guest from the road with vip set, the
## budget given, a visit of visit_s seconds and no voucher. Returns its id.
func spawn_vip(park: Park, now: int, cash: int, visit_s: int) -> int:
	_spawn(park, now)
	var g: Guest = by_id[next_id - 1]
	g.vip = 1
	g.cash = cash
	g.max_visit_s = visit_s
	g.voucher = ""
	return g.id


## True when a price is over what this guest pays (7.9, 7.11, ECONOMY 4.2).
## A VIP never refuses on price (7.19). Pure.
## With money off nothing is too dear (DESIGN 4.2).
func _too_dear(g: Guest, price: int, fair: int) -> bool:
	return not _money_off and g.vip == 0 and price * 100 > fair * g.price_tolerance


func _add(g: Guest) -> void:
	by_id[g.id] = g
	ids.append(g.id)
	_list.append(g)
	var slot: PackedInt32Array = _slots[g.id % UPDATE_TICKS]
	slot.append(g.id)
	_slots[g.id % UPDATE_TICKS] = slot


## A ride's line now starts at to_node, not at from_node (it was drawn
## longer, shorter or again): every guest walking to from_node for that ride
## walks on to to_node. RideStore.refresh_links calls it.
func follow_line(ride_id: int, from_node: int, to_node: int) -> void:
	for g: Guest in in_order():
		if g.state == Guest.State.WALKING and g.goal == Guest.Goal.RIDE and g.goal_id == ride_id and g.goal_node == from_node:
			g.goal_node = to_node


## Every guest in ids order, gone ones too, for loops over all of them. The
## kept array, not a copy: do not change it. A park whose ids were set by
## hand (a test or a capture) gets a fresh array built from ids. Pure.
func in_order() -> Array[Guest]:
	if _list.size() == ids.size():
		return _list
	var out: Array[Guest] = []
	for id: int in ids:
		out.append(by_id[id])
	return out


## Takes the guests that left out of the lists. ids stays in ascending
## order, so each is found by a binary search.
func _remove_gone() -> void:
	for id: int in _gone_ids:
		var g: Guest = by_id.get(id)
		if g == null or g.state != Guest.State.GONE:
			continue
		var at: int = ids.bsearch(id)
		if at < ids.size() and ids[at] == id:
			ids.remove_at(at)
			if at < _list.size() and _list[at] == g:
				_list.remove_at(at)
		by_id.erase(id)
		var slot: PackedInt32Array = _slots[id % UPDATE_TICKS]
		var in_slot: int = slot.find(id)
		if in_slot >= 0:
			slot.remove_at(in_slot)
			_slots[id % UPDATE_TICKS] = slot
	_gone_ids = PackedInt32Array()
	_gone = 0


func _at_gate(park: Park, g: Guest, now: int) -> void:
	if g.group_id != 0 and groups.together(self, g):
		groups.at_gate(self, park, g, now)
		return
	var fee: int = _gate_fee(park, g)
	# A free entry voucher skips the fee and the fair value check (14.3).
	if not _free_entry(park, g) and (_too_dear(g, fee, park.rides.entry_value) or g.cash < fee):
		_turned_away(g)
		g.state = Guest.State.LEAVING
		g.goal = Guest.Goal.EXIT
		if not _step_or_wait(park, g, park.world.arrival_node, now):
			_set_gone(g)
		return
	_enter(park, g, g, fee, now)
	_decide(park, g, now)


## True when the guest's free entry voucher covers a fee due now (14.3). Pure.
func _free_entry(park: Park, g: Guest) -> bool:
	return park.finance.admission != "rides" and park.finance.entrance_fee > 0 and g.voucher.begins_with("entry:")


## The entrance fee this guest owes at the gate. Pure.
func _gate_fee(park: Park, g: Guest) -> int:
	if _money_off or park.finance.admission == "rides" or _free_entry(park, g):
		return 0
	return park.finance.entrance_fee


func _turned_away(g: Guest) -> void:
	turned_away_this_month += 1
	turned_away_today += 1
	g.leave_reason = "price"


## Through the gate: p pays the fee (a child's adult, 7.18, else g itself).
func _enter(park: Park, g: Guest, p: Guest, fee: int, now: int) -> void:
	if _free_entry(park, g):
		park.finance.add(park, "L10", 0, Marketing.voucher_source(g.voucher))
		g.voucher = ""
	if fee > 0:
		p.cash -= fee
		p.spent += fee
		park.finance.add(park, "L10", fee, 0)
	g.inside = true
	in_park += 1
	arrivals_this_month += 1
	arrivals_today += 1
	g.arrived_tick = now
	_crowd_set(park, g)
	if fee > 0 and fee * 100 <= park.rides.entry_value * 60:
		think(park, g, "T53", 0)
	if park.rating.value >= 800:
		think(park, g, "T52", 0)
	g.state = Guest.State.WANDERING


# ---------------------------------------------------------------- the wheel


func _schedule(g: Guest, at_tick: int) -> void:
	g.wake_tick = at_tick
	if _wheel.has(at_tick):
		_wheel[at_tick].append(g.id)
	else:
		_wheel[at_tick] = [g.id]


## Holds the guest where it stands, with no wake pending.
func _hold(g: Guest, now: int) -> void:
	var pos: Vector3 = g.position_at(now)
	g.seg_a = pos
	g.seg_b = pos
	g.seg_t0 = now
	g.seg_t1 = now
	g.wake_tick = -1


## Makes sure a guest that just chose a goal or wander gets moving.
func _ensure_moving(g: Guest, now: int) -> void:
	if g.wake_tick < 0:
		_schedule(g, now + 1)


func _on_wake(park: Park, g: Guest, now: int) -> void:
	if g.group_id != 0 and groups.took_wake(self, park, g, now):
		return
	if g.watch_until >= 0 and now >= g.watch_until:
		_end_watch(park, g, now)
		return
	match g.state:
		Guest.State.ARRIVING, Guest.State.WANDERING, Guest.State.WALKING, Guest.State.LEAVING:
			_at_node(park, g, now)
		Guest.State.SICK:
			_after_sick(park, g, now)
		Guest.State.SITTING:
			_stand_up(park, g, now)


## DESIGN 19.4. True while the guest watches a fireworks show: it starts when
## a walking or wandering guest's second falls on a tile near a running show.
## The walk is cut where it is: the rest of the segment moves to after the
## show, and the guest wakes at the show's end. Anything else that moved the
## guest since (being sick, the stranded rule) ends the watch with no reward.
func _watching(park: Park, g: Guest, now: int) -> bool:
	var moving: bool = g.state == Guest.State.WANDERING or g.state == Guest.State.WALKING
	if g.watch_until >= 0:
		if g.wake_tick == g.watch_until and now < g.watch_until and (moving or g.state == Guest.State.LEAVING):
			return true
		g.watch_until = -1
		return false
	if not moving:
		return false
	var end: int = park.day_night.fireworks.watch_end(_guest_tile(park, g), now)
	if end <= now:
		return false
	# Each watcher goes on within the second after the show, by its id, so
	# hundreds of them do not all decide again in one tick.
	end += g.id % SECOND
	g.watch_until = end
	if g.seg_t1 > now:
		var left: int = g.seg_t1 - now
		g.seg_a = g.position_at(now)
		g.seg_t0 = end
		g.seg_t1 = end + left
	else:
		_hold(g, now)
	_schedule(g, end)
	return true


## The show ended: the cut walk goes on, and a guest that watched it gains
## happiness, thinks T56 and decides again (19.4). One that started leaving
## while it watched just goes.
func _end_watch(park: Park, g: Guest, now: int) -> void:
	g.watch_until = -1
	if g.seg_t0 >= now and g.seg_t1 > g.seg_t0:
		_schedule(g, g.seg_t1)
	else:
		_schedule(g, now + 1)
	if g.state != Guest.State.WANDERING and g.state != Guest.State.WALKING:
		return
	g.happiness = clampi(g.happiness + park.day_night.fireworks.watch_gain(), 0, NEED_MAX)
	think(park, g, "T56", 0)
	g.goal_tick = now
	_decide(park, g, now)


# ---------------------------------------------------------------- movement


func _move(park: Park, g: Guest, next: int, now: int) -> void:
	var target: PathNode = park.world.paths.nodes[next]
	g.seg_a = g.position_at(now)
	g.seg_b = target.center()
	g.seg_t0 = now
	g.seg_t1 = now + WALK_TICKS
	g.from_node = g.node
	g.node = next
	if g.inside:
		_crowd_set_tile(g, target.tile)
	_schedule(g, g.seg_t1)


## Steps toward a destination by its route field. Waits a second while the
## field is not built yet. False when the destination cannot be reached.
func _step_or_wait(park: Park, g: Guest, destination: int, now: int, wrong_turns: bool = false) -> bool:
	var paths: PathGraph = park.world.paths
	if destination == 0 or paths.nodes.get(destination) == null:
		return false
	var next: int = paths.next_step(g.node, destination)
	if next == 0 or paths.nodes.get(next) == null:
		if paths.distance(g.node, destination) == PathGraph.UNKNOWN:
			paths.request(destination)
			_wait(park, g, now)
			return true
		return false
	if wrong_turns:
		next = _maybe_wrong_turn(park, g, next)
	_move(park, g, next, now)
	return true


## Stands still for a second and tries again. Guests outside the park that
## cannot make progress for a minute give up and go.
func _wait(_park: Park, g: Guest, now: int) -> void:
	_hold(g, now)
	if not g.inside:
		g.stranded_s += 1
		if g.stranded_s > 60:
			_set_gone(g)
			return
	_schedule(g, now + SECOND)


func _set_gone(g: Guest) -> void:
	if g.state != Guest.State.GONE:
		g.state = Guest.State.GONE
		g.wake_tick = -1
		_gone += 1
		_gone_ids.append(g.id)


## Fills _exit_buf with the walkable path neighbors. Returns the count.
func _exits(park: Park, n: PathNode) -> int:
	var count: int = 0
	var nodes: Dictionary[int, PathNode] = park.world.paths.nodes
	for d: int in 4:
		var link: int = n.links[d]
		if link == 0:
			continue
		var other: PathNode = nodes.get(link)
		if other != null and other.kind == PathNode.KIND_PATH:
			_exit_buf[count] = link
			count += 1
	return count


func _maybe_wrong_turn(park: Park, g: Guest, right: int) -> int:
	var n: PathNode = park.world.paths.node(g.node)
	if n == null:
		return right
	var count: int = _exits(park, n)
	if count < 3:
		return right
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.GUESTS)
	var chance: int = 2 if g.has_item(ITEM_MAP) else 10
	if rng.randi_range(0, 99) >= chance:
		return right
	var wrong: int = rng.randi_range(0, count - 2)
	for i: int in count:
		if _exit_buf[i] == right:
			continue
		if wrong == 0:
			return _exit_buf[i]
		wrong -= 1
	return right


func _wander_step(park: Park, g: Guest, now: int) -> void:
	var n: PathNode = park.world.paths.node(g.node)
	var count: int = _exits(park, n)
	var choices: int = 0
	for i: int in count:
		if _exit_buf[i] != g.from_node:
			_exit_buf[choices] = _exit_buf[i]
			choices += 1
	if choices == 0:
		if count > 0:
			_move(park, g, _exit_buf[0], now)
		else:
			_hold(g, now)
			_schedule(g, now + WALK_TICKS)
		return
	var pick: int = park.rng.stream(RngStreams.GUESTS).randi_range(0, choices - 1)
	_move(park, g, _exit_buf[pick], now)


## The guest's movement segment ended on g.node.
func _at_node(park: Park, g: Guest, now: int) -> void:
	var paths: PathGraph = park.world.paths
	var n: PathNode = paths.node(g.node)
	if n == null:
		if not _recover(park, g, now):
			_hold(g, now)
			_schedule(g, now + SECOND)
		return
	if g.inside:
		if g.sick_pending:
			_be_sick(park, g, now)
			return
		if g.state != Guest.State.LEAVING and _impulse(park, g, now):
			return
	match g.state:
		Guest.State.ARRIVING:
			if g.node == park.world.gate_node:
				_at_gate(park, g, now)
			elif not _step_or_wait(park, g, park.world.gate_node, now):
				_set_gone(g)
		Guest.State.LEAVING:
			_leaving_step(park, g, now)
		Guest.State.WALKING:
			if g.goal == Guest.Goal.BENCH:
				_bench_step(park, g, now)
			elif g.node == g.goal_node:
				_reach_goal(park, g, now)
			elif not _step_or_wait(park, g, g.goal_node, now, true):
				_goal_failed(park, g, now)
		Guest.State.WANDERING:
			_wander_step(park, g, now)


func _leaving_step(park: Park, g: Guest, now: int) -> void:
	var world: World = park.world
	if g.inside:
		if g.node == world.gate_node:
			_exit_park(park, g)
		elif not _step_or_wait(park, g, world.gate_node, now):
			# The stranded rule in the second update leads it out.
			_hold(g, now)
			_schedule(g, now + SECOND)
			return
		else:
			return
	if g.node == world.arrival_node or world.arrival_node == 0:
		_set_gone(g)
	elif not _step_or_wait(park, g, world.arrival_node, now):
		_set_gone(g)


func _exit_park(park: Park, g: Guest) -> void:
	g.inside = false
	in_park -= 1
	_crowd_clear(g)
	var reason: String = g.leave_reason if g.leave_reason != "" else "visit"
	left_today[reason] = left_today.get(reason, 0) + 1
	g.stranded_s = 0


## The guest stood on a node that is gone: move it to the nearest path node
## within 3 tiles at the same deck height (DESIGN 7.15). False if none.
func _recover(park: Park, g: Guest, now: int) -> bool:
	var pos: Vector3 = g.position_at(now)
	var tile: Vector2i = Vector2i(floori(pos.x / World.TILE), floori(pos.z / World.TILE))
	var deck: int = roundi(pos.y)
	for ring: int in 4:
		var best: PathNode = null
		for dy: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				for candidate: PathNode in park.world.paths.nodes_at(tile + Vector2i(dx, dy)):
					if candidate.kind != PathNode.KIND_PATH or absi(candidate.z - deck) > 1:
						continue
					if best == null or candidate.tile.y < best.tile.y or (candidate.tile.y == best.tile.y and candidate.tile.x < best.tile.x):
						best = candidate
		if best != null:
			_place_at(park, g, best, now)
			return true
	return false


func _place_at(park: Park, g: Guest, n: PathNode, now: int) -> void:
	g.path_version = -1
	g.node = n.id
	g.from_node = n.id
	g.seg_a = n.center()
	g.seg_b = g.seg_a
	g.seg_t0 = now
	g.seg_t1 = now
	g.wake_tick = -1
	if g.inside:
		_crowd_set(park, g)
	_schedule(g, now + 1)


# ---------------------------------------------------------------- decisions


## DESIGN 7.7: leave, urgent needs, seek rolls, cash, a ride, or wander.
## after_ride: the decision as the guest leaves a ride, when a need at its
## seek level is fixed first, with no roll (7.7 step 3).
func _decide(park: Park, g: Guest, now: int, after_ride: bool = false) -> void:
	if g.leave_reason != "":
		_start_leaving(park, g, now)
		return
	# A member of a group follows, or waits for the others (7.18).
	if g.group_id != 0 and groups.hold(self, park, g, now):
		return
	g.route = PackedInt32Array()
	# Only the leader of a group walking together counts the members' needs, as
	# in _seek_roll. A member on its own counts only its own (7.7, 7.18).
	var as_group: bool = g.group_id != 0 and groups.together(self, g)
	var urgent: int = groups.urgent(self, g) if as_group else _urgent_need(g)
	if urgent != 0 and _seek(park, g, urgent, now):
		_clear_refusal(g)
		return
	# The leader counts a need when any member is at its seek level, one roll
	# for the group.
	var list: PackedInt32Array = groups.members_of(g.group_id) if as_group else PackedInt32Array()
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.GUESTS)
	for need: int in SEEK_ORDER:
		if need == urgent or not _group_at_seek_level(g, list, need):
			continue
		var chance: int = 3 if need == NEED_RESTROOM or need == NEED_NAUSEA else 2
		if (after_ride or rng.randi_range(0, 99) < chance) and _seek(park, g, need, now):
			_clear_refusal(g)
			return
	if g.cash < CASH_LOW:
		think(park, g, "T51", 0)
		# Step 4 of 7.7: a cash machine while it has uses left.
		if g.atm_uses < ATM_USES and _choose_stall(park, g, "", now, "cash"):
			_clear_refusal(g)
			return
	if _choose_ride(park, g, now):
		_clear_refusal(g)
		return
	_clear_refusal(g)
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	g.goal_id = 0
	g.goal_node = 0
	g.decide_tick = now + 30 * SECOND
	_ensure_moving(g, now)


## The seek roll of 7.5, once per second ("chance p per second", 1.4): at
## each update a guest wandering or walking to a ride rolls the chance of each
## need at its seek level that its goal does not fix, in the order of 7.7, and
## on a success heads for a fix. A group's leader rolls for its group: a need
## counts when any member is at its seek level, one roll for the group (7.18).
## A follower or a member apart does not roll. The decisions of 7.7 roll too,
## so this runs only in the seconds without one.
func _seek_roll(park: Park, g: Guest, now: int, rng: RandomNumberGenerator) -> void:
	if g.leave_reason != "":
		return
	# One mask of the needs at their seek level, for the guest or its whole
	# group. Most guests need nothing and stop here.
	var mask: int = seek_mask(g)
	if g.group_id != 0:
		var list: PackedInt32Array = groups.members_of(g.group_id)
		if list.size() >= 2:
			# Only the leader of a group walking together rolls (as together()).
			if g.follow != 0 or g.group_wait != GuestGroups.WITH or list[0] != g.id:
				return
			for id: int in list:
				var m: Guest = by_id.get(id)
				if m != null and m != g and m.state != Guest.State.GONE:
					mask |= seek_mask(m)
			if mask != 0 and not groups.together(self, g):
				return
	if mask == 0:
		return
	# Only a stall or a bench can fix a need on the way. On the way to a ride
	# the guest turns aside only for a fix nearer than the ride (7.7): -1 is
	# no limit, looked up at the first success.
	var may_fix: bool = g.goal == Guest.Goal.STALL or g.goal == Guest.Goal.BENCH
	var nearer: int = -2
	for need: int in SEEK_ORDER:
		if mask & (1 << need) == 0 or (may_fix and _goal_fixes(park, g, need)):
			continue
		var chance: int = (3 if need == NEED_RESTROOM or need == NEED_NAUSEA else 2) * BEAT
		if rng.randi_range(0, 99) >= chance:
			continue
		if nearer == -2:
			nearer = maxi(-1, _distance(park, g.node, g.goal_node)) if g.goal == Guest.Goal.RIDE else -1
		if _seek(park, g, need, now, nearer):
			_clear_refusal(g)
			return


## The needs of g at their seek level, bit 1 << need for each: the same as
## _at_seek_level() for every need, in one go. Pure.
static func seek_mask(g: Guest) -> int:
	var mask: int = 0
	if g.restroom >= 600 * K:
		mask |= 1 << NEED_RESTROOM
	if g.holding == "":
		if g.thirst >= 500 * K:
			mask |= 1 << NEED_THIRST
		if g.hunger >= 500 * K:
			mask |= 1 << NEED_HUNGER
	if g.nausea >= 600 * K:
		mask |= 1 << NEED_NAUSEA
	if g.energy <= 300 * K:
		mask |= 1 << NEED_ENERGY
	return mask


## True when g, or a member of its group listed in list, is at the seek level
## of need. list is empty for a guest alone. Pure.
func _group_at_seek_level(g: Guest, list: PackedInt32Array, need: int) -> bool:
	if _at_seek_level(g, need):
		return true
	if list.size() < 2:
		return false
	for id: int in list:
		var m: Guest = by_id.get(id)
		if m != null and m != g and m.state != Guest.State.GONE and _at_seek_level(m, need):
			return true
	return false


func _clear_refusal(g: Guest) -> void:
	g.refused_goal = 0
	g.refused_id = 0


## The guest turned a goal away: it skips it at the next decision. When it
## judged the place itself (price, a long line, no money) it also skips it for
## REFUSAL_TICKS after (the short list, oldest dropped first). A ride or stall
## that was closed, broken or cut off is not held against it once it opens.
func _note_refusal(g: Guest, goal: int, goal_id: int, now: int, judged: bool) -> void:
	g.refused_goal = goal
	g.refused_id = goal_id
	if not judged or goal == Guest.Goal.NONE or goal_id == 0:
		return
	var list: PackedInt64Array = g.refusals
	var kept: PackedInt64Array = PackedInt64Array()
	for i: int in range(0, list.size() - 2, 3):
		if list[i + 2] > now and not (list[i] == goal and list[i + 1] == goal_id):
			kept.append(list[i])
			kept.append(list[i + 1])
			kept.append(list[i + 2])
	kept.append(goal)
	kept.append(goal_id)
	kept.append(now + REFUSAL_TICKS)
	if kept.size() > REFUSALS_KEPT * 3:
		kept = kept.slice(kept.size() - REFUSALS_KEPT * 3)
	g.refusals = kept


## True when the guest turned this goal away less than REFUSAL_TICKS ago.
## Pure.
func _refused_lately(g: Guest, goal: int, goal_id: int, now: int) -> bool:
	var list: PackedInt64Array = g.refusals
	for i: int in range(0, list.size() - 2, 3):
		if list[i + 1] == goal_id and list[i] == goal and list[i + 2] > now:
			return true
	return false


func _urgent_need(g: Guest) -> int:
	if g.restroom >= 750 * K:
		return NEED_RESTROOM
	# Food or drink in hand is the fix for hunger and thirst until it is finished.
	if g.thirst >= 700 * K and g.holding == "":
		return NEED_THIRST
	if g.hunger >= 700 * K and g.holding == "":
		return NEED_HUNGER
	if g.nausea >= 750 * K:
		return NEED_NAUSEA
	if g.energy <= 150 * K:
		return NEED_ENERGY
	return 0


func _at_seek_level(g: Guest, need: int) -> bool:
	match need:
		NEED_RESTROOM:
			return g.restroom >= 600 * K
		NEED_THIRST:
			return g.thirst >= 500 * K and g.holding == ""
		NEED_HUNGER:
			return g.hunger >= 500 * K and g.holding == ""
		NEED_NAUSEA:
			return g.nausea >= 600 * K
		NEED_ENERGY:
			return g.energy <= 300 * K
	return false


## Heads for something that fixes the need. False when nothing known fits.
## within: a fix only less than this many tiles away, -1 for any.
func _seek(park: Park, g: Guest, need: int, now: int, within: int = -1) -> bool:
	var found: bool = false
	match need:
		NEED_RESTROOM:
			found = _choose_stall(park, g, "restroom", now, "", within)
		NEED_THIRST:
			found = _seek_drink(park, g, now, within)
		NEED_HUNGER:
			found = _choose_stall(park, g, "food", now, "", within)
		NEED_NAUSEA:
			# A first aid room if it knows one, else a bench (11.6).
			found = _choose_stall(park, g, "", now, "first_aid", within) or _choose_bench(park, g, now, within)
		NEED_ENERGY:
			found = _choose_bench(park, g, now, within)
	if found:
		if g.want_need == need:
			g.want_need = 0
	elif g.want_need != need:
		g.want_need = need
		g.want_since = now
	return found


## The tile a guest stands on: in a line, the line tile under its place
## (its path node is the line's path end), else its path piece's tile. Pure.
func _standing_tile(park: Park, g: Guest) -> Vector2i:
	if g.state == Guest.State.QUEUING:
		return Vector2i(floori(g.seg_b.x / World.TILE), floori(g.seg_b.z / World.TILE))
	return _guest_tile(park, g)


## The queue piece of its ride's line under a queuing guest, or null. Pure.
## The path piece the guest stands on: its place in a line while queuing,
## else its node. Pure.
func _standing_node(park: Park, g: Guest) -> int:
	if g.state == Guest.State.QUEUING:
		var n: PathNode = _queue_piece_under(park, g)
		if n != null:
			return n.id
	return g.node


func _queue_piece_under(park: Park, g: Guest) -> PathNode:
	var ride: Ride = park.rides.ride(g.goal_id)
	if ride == null:
		return null
	var tile: Vector2i = _standing_tile(park, g)
	var id: int = _queue_tiles(park, ride).get(tile, 0)
	return park.world.paths.node(id) if id != 0 else null


## A ride's queue pieces by tile: for each tile the first piece in line
## order (station 0's line, then each platform's), as a search of the lines
## would find it. Kept per ride and built again when the paths or the ride's
## lines change, so the answer is always the search's. Not saved.
func _queue_tiles(park: Park, ride: Ride) -> Dictionary:
	var paths: PathGraph = park.world.paths
	var made: Array = _qt_from.get(ride.id, [])
	if made.size() == 2 + ride.platforms.size() and int(made[0]) == paths.version and made[1] == ride.queue_nodes:
		var same: bool = true
		for i: int in ride.platforms.size():
			if made[2 + i] != ride.platforms[i].queue_nodes:
				same = false
				break
		if same:
			return _qt_tiles[ride.id]
	var lines: Array[PackedInt32Array] = [ride.queue_nodes]
	for st: TrackStation in ride.platforms:
		lines.append(st.queue_nodes)
	var tiles: Dictionary[Vector2i, int] = {}
	for line: PackedInt32Array in lines:
		for id: int in line:
			var n: PathNode = paths.node(id)
			if n != null and not tiles.has(n.tile):
				tiles[n.tile] = id
	made = [paths.version]
	made.append_array(lines)
	_qt_from[ride.id] = made
	_qt_tiles[ride.id] = tiles
	return tiles


func _guest_tile(park: Park, g: Guest) -> Vector2i:
	var n: PathNode = park.world.paths.node(g.node)
	if n != null:
		return n.tile
	return Vector2i(floori(g.seg_b.x / World.TILE), floori(g.seg_b.z / World.TILE))


func _knows(g: Guest, here: Vector2i, there: Vector2i) -> bool:
	if g.has_item(ITEM_MAP):
		return true
	var d: Vector2i = there - here
	return d.x * d.x + d.y * d.y <= 24 * 24


## How far a guest with no map knows a ride, in tiles (DESIGN 7.8): 24, plus
## one for each full meter of the ride's highest point above the ground at
## its entrance. Tracked rides: the top of the built track. Flat rides: their
## height (RideDef.clearance). Derived from the ride as it stands, so nothing
## is saved. Pure.
static func sight_tiles(park: Park, ride: Ride) -> int:
	var extra: int = 0
	if ride.track != null:
		if not ride.track.segments.is_empty() and park.world.in_map(ride.entrance):
			extra = floori(ride.track.top()) - park.world.tile_low(ride.entrance)
	elif ride.def != null:
		extra = ride.def.clearance
	return SEE_TILES + clampi(extra, 0, World.MAX_HEIGHT)


## Why the guests in the park now would or would not choose this ride, for
## the screens (DESIGN 7.8). Each guest inside is counted once, under the
## first reason that holds, in this order: "unknown" (no map, never ridden
## it, too far to see it), "no_way" (no path from where it stands),
## "too_intense", "too_sickening", "afraid" (a crash since it came), "too_dear"
## (over its price limit or its cash), "rain" (an open-air ride in rain),
## else "fits". Also "total", "open" and "tested". A guest that fits may still
## pick another ride. Pure: called only by the screens, never in the tick; it
## draws no number and builds no field, so the state hash stays the same.
func why_not(park: Park, ride_id: int) -> Dictionary:
	var out: Dictionary = why_not_start(park, ride_id)
	why_not_add(park, ride_id, out, 0, ids.size())
	return out


## The counts of why_not() before any guest is counted, with "open" and
## "tested" set. Pure.
func why_not_start(park: Park, ride_id: int) -> Dictionary:
	var out: Dictionary = {"total": 0, "unknown": 0, "no_way": 0, "too_intense": 0, "too_sickening": 0,
		"afraid": 0, "too_dear": 0, "rain": 0, "fits": 0, "open": false, "tested": false}
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null:
		return out
	out["open"] = ride.state == Ride.State.OPEN
	out["tested"] = ride.intensity >= 0
	return out


## Counts into out (from why_not_start()) the guests at ids[from] to
## ids[to - 1], so a screen can spread the count over frames: any slicing
## adds up to the same as why_not(). Each guest is tested only as far as its
## reason, cheapest test first; the order of the reasons is as listed at
## why_not(). Pure, as why_not().
func why_not_add(park: Park, ride_id: int, out: Dictionary, from: int, to: int) -> void:
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null:
		return
	# Everything that is the same for every guest, worked out once. The
	# distance is paths.distance(g.node, join), read from the field directly.
	var paths: PathGraph = park.world.paths
	var sight: int = sight_tiles(park, ride)
	var sight_2: int = sight * sight
	var sight_far: int = (sight + Signposts.SIGHT_BONUS) * (sight + Signposts.SIGHT_BONUS)
	var raining: bool = park.weather.raining() and not park.services.ride_covered(ride)
	var fair: int = park.rides.fair_price(park, ride)
	var price: int = ride_price(park, ride)
	var join: int = ride.join_node
	var join_ok: bool = join != 0 and paths.has(join)
	var has_field: bool = join_ok and paths.has_field(join)
	var field: PackedInt32Array = paths.field_of(join) if has_field else PackedInt32Array()
	var join_area: int = paths.area_of(join) if join_ok and not has_field else -1
	var entrance: Vector2i = ride.entrance
	var intensity: int = ride.intensity
	var nausea: int = ride.nausea
	var crash: int = ride.last_crash_tick
	var counts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var total: int = 0
	var list: Array[Guest] = in_order()
	for k: int in range(maxi(from, 0), mini(to, list.size())):
		var g: Guest = list[k]
		if not g.inside:
			continue
		total += 1
		if g.rides_ridden.get(ride.id, 0) == 0 and not g.items.has(ITEM_MAP):
			var n: PathNode = paths.node(g.node)
			var here: Vector2i = n.tile if n != null else Vector2i(floori(g.seg_b.x / World.TILE), floori(g.seg_b.z / World.TILE))
			var off: Vector2i = entrance - here
			if off.x * off.x + off.y * off.y > (sight_far if park.services.signposts_near(here) > 0 else sight_2):
				counts[0] += 1
				continue
		var d: int = PathGraph.UNREACHABLE
		if has_field:
			var slot: int = paths.slot_of(g.node)
			if slot >= 0 and slot < field.size():
				d = field[slot]
		elif join_ok:
			d = PathGraph.UNKNOWN
			if join_area >= 0:
				var area: int = paths.area_of(g.node)
				if area >= 0:
					d = 0 if area == join_area else PathGraph.UNREACHABLE
		if d == PathGraph.UNREACHABLE:
			counts[1] += 1
		elif intensity >= 0 and intensity > g.intensity_high:
			counts[2] += 1
		elif nausea >= 0 and (nausea > NAUSEA_LIMIT[clampi(g.nausea_class, 0, 3)] or (g.nausea >= 400 * K and nausea >= 300)):
			counts[3] += 1
		elif crash >= 0 and g.arrived_tick <= crash + RideStore.CRASH_FEAR_TICKS:
			counts[4] += 1
		else:
			var pays: int = price
			if _money_off or (g.voucher != "" and Marketing.voucher_ride(g.voucher) == ride.id):
				pays = 0
			var payer: Guest = g if g.group_id == 0 or g.age_band != GuestGroups.AGE_CHILD else groups.payer(self, g)
			if payer.cash < pays or _too_dear(payer, pays, fair):
				counts[5] += 1
			elif raining:
				counts[6] += 1
			else:
				counts[7] += 1
	out["total"] = int(out["total"]) + total
	for i: int in WHY_REASONS.size():
		out[WHY_REASONS[i]] = int(out[WHY_REASONS[i]]) + counts[i]


## The reasons of why_not(), in the order they are tested.
const WHY_REASONS: PackedStringArray = ["unknown", "no_way", "too_intense", "too_sickening", "afraid", "too_dear", "rain", "fits"]


## Walking distance, or -1 when unknown or unreachable. Unknown asks for the
## field, which is fine here because decisions run inside a tick step.
func _distance(park: Park, from: int, destination: int) -> int:
	var d: int = park.world.paths.distance(from, destination)
	if d == PathGraph.UNKNOWN:
		park.world.paths.request(destination)
		return -1
	return d


## A drink for thirst (7.8). With urgent thirst a guest deciding for itself
## also weighs the working drinking fountains it knows (F25): a fountain
## scores as a drink stall would with weather weight FOUNTAIN_WEATHER_WEIGHT
## and no variety cut, and is free, so a stall must score more to win.
func _seek_drink(park: Park, g: Guest, now: int, within: int) -> bool:
	var fountain: Vector2i = Vector2i.ZERO
	if park.services.has_fountains() and g.thirst >= 700 * K and g.holding == "" and (g.group_id == 0 or not groups.together(self, g)):
		fountain = _best_fountain(park, g, now, within)
	var beat: int = -1
	if fountain.x != 0:
		beat = 1000 * FOUNTAIN_WEATHER_WEIGHT / K * 20000 / (20 + fountain.y)
	if _choose_stall(park, g, "drink", now, "", within, beat):
		return true
	if fountain.x == 0:
		return false
	_set_goal(g, Guest.Goal.FOUNTAIN, fountain.x, fountain.x / 4, fountain.y, now)
	return true


## The nearest working fountain the guest knows and can reach, as
## Vector2i(key, walking distance), or Vector2i.ZERO. Known like a stall:
## with a park map, or within 24 tiles in a straight line. Ties go to the
## lower key (the list is ascending).
func _best_fountain(park: Park, g: Guest, now: int, within: int) -> Vector2i:
	var here: Vector2i = _guest_tile(park, g)
	var has_map: bool = g.items.has(ITEM_MAP)
	var paths: PathGraph = park.world.paths
	var best: Vector2i = Vector2i.ZERO
	for key: int in park.services.fountains():
		var n: PathNode = paths.node(key / 4)
		if n == null or not park.world.item_works(n.id, key % 4):
			continue
		if not g.refusals.is_empty() and _refused_lately(g, Guest.Goal.FOUNTAIN, key, now):
			continue
		if not has_map:
			var to: Vector2i = n.tile - here
			if to.x * to.x + to.y * to.y > 24 * 24:
				continue
		var d: int = _distance(park, g.node, n.id)
		if d < 0 or (within >= 0 and d >= within):
			continue
		if best.x == 0 or d < best.y:
			best = Vector2i(key, d)
	return best


## At the fountain (F25): drinks for 4 s when it is free, waits its turn up
## to 30 s when another guest drinks, and walks on when it broke or is gone.
func _at_fountain(park: Park, g: Guest, now: int) -> void:
	var key: int = g.goal_id
	var use: Vector2i = _fountain_use.get(key, Vector2i.ZERO)
	if use.x == g.id and use.y <= now:
		# The drink is done.
		_fountain_use.erase(key)
		g.thirst = maxi(0, g.thirst - FOUNTAIN_THIRST * K)
		g.restroom = mini(NEED_MAX, g.restroom + FOUNTAIN_RESTROOM * K)
		if park.rng.stream(RngStreams.GUESTS).randi_range(0, 99) < FOUNTAIN_THOUGHT_PERCENT:
			think(park, g, "T71", 0)
		g.state = Guest.State.WANDERING
		g.goal = Guest.Goal.NONE
		g.goal_id = 0
		if g.leave_reason != "":
			_start_leaving(park, g, now)
		else:
			_decide(park, g, now)
		return
	var n: PathNode = park.world.paths.node(key / 4)
	if n == null or not park.world.item_works(n.id, key % 4) or _item_role(park, n.items[key % 4]) != "fountain":
		_goal_failed(park, g, now)
		return
	if use.x != 0 and use.x != g.id and use.y > now:
		if now - g.goal_tick > FOUNTAIN_WAIT_TICKS:
			_goal_failed(park, g, now)
			return
		# Its turn comes when the other guest is done.
		g.decide_tick = use.y + 10 * SECOND
		_schedule(g, use.y + 1)
		return
	_fountain_use[key] = Vector2i(g.id, now + FOUNTAIN_TICKS)
	g.decide_tick = now + FOUNTAIN_TICKS + 10 * SECOND
	_schedule(g, now + FOUNTAIN_TICKS)


## Food and drink by score, restrooms by distance (DESIGN 7.8).
## The best stall of a kind, or with service set, the nearest facility giving
## that service (11.6). False when none is open, known and reachable.
func _choose_stall(park: Park, g: Guest, kind: String, now: int, service: String = "", within: int = -1, beat: int = -1) -> bool:
	var here: Vector2i = _guest_tile(park, g)
	# Stalls are seen 24 tiles off, 16 more near a signpost (F24).
	var see: int = 24 + (Signposts.SIGHT_BONUS if park.services.signposts_near(here) > 0 else 0)
	var best_id: int = 0
	# beat: a stall must score more than this (a drinking fountain, F25).
	var best_score: int = beat
	var best_dist: int = 0
	var best_node: int = 0
	var has_map: bool = g.items.has(ITEM_MAP)
	var paths: PathGraph = park.world.paths
	var from_slot: int = paths.slot_of(g.node)
	var all: Dictionary[int, Stall] = park.stalls.by_id
	for stall_id: int in park.stalls.ids:
		var stall: Stall = all[stall_id]
		var def: StallDef = stall.def
		if def == null or not stall.open or stall.node == 0:
			continue
		if (service == "" and def.kind != kind) or (service != "" and def.service_kind() != service):
			continue
		if g.refused_goal == Guest.Goal.STALL and g.refused_id == stall_id:
			continue
		if not g.refusals.is_empty() and _refused_lately(g, Guest.Goal.STALL, stall_id, now):
			continue
		if kind != "restroom" and g.cash < _stall_price_for(g, stall):
			continue
		if not has_map:
			var to: Vector2i = stall.tile - here
			if to.x * to.x + to.y * to.y > see * see:
				continue
		# Walking distance (as _distance(), with the start looked up once).
		var field: PackedInt32Array = paths.field_of(stall.node)
		var d: int = -1
		if field.is_empty() or not paths.nodes.has(stall.node):
			d = _distance(park, g.node, stall.node)
		elif from_slot >= 0 and from_slot < field.size():
			d = field[from_slot]
		if d < 0 or (within >= 0 and d >= within):
			continue
		var score: int
		if kind == "restroom" or service != "":
			score = 1000000 - d
		else:
			# Weather weight × variety / (1 + d / 20) (7.8, 16.5).
			var variety: int = 500 if stall.def.id == g.last_item else 1000
			score = variety * park.stalls.weather_weight(park, stall) / K * 20000 / (20 + d)
			if g.voucher != "" and Marketing.voucher_item(g.voucher) == stall.def.id:
				score *= 2
			# Today's special: guests come further for it (FEATURES F22).
			if stall_id == park.stalls.special_stall:
				score = score * StallStore.SPECIAL_SCORE_PERCENT / 100
		if score > best_score:
			best_score = score
			best_id = stall_id
			best_dist = d
			best_node = stall.node
	if best_id == 0:
		return false
	_set_goal(g, Guest.Goal.STALL, best_id, best_node, best_dist, now)
	return true


## The nearest bench with a free seat, by a short search from the guest.
## role "table" looks only for a table (FEATURES F23); "" takes any seat.
func _choose_bench(park: Park, g: Guest, now: int, within: int = -1, role: String = "") -> bool:
	var paths: PathGraph = park.world.paths
	if paths.node(g.node) == null:
		return false
	var parent: Dictionary[int, int] = {g.node: 0}
	var level: PackedInt32Array = PackedInt32Array([g.node])
	var visited: int = 0
	for depth: int in BENCH_SEARCH_TILES + 1:
		if within >= 0 and depth >= within:
			return false
		var best_node: int = 0
		var best_key: int = 0
		for node_id: int in level:
			var key: int = _free_bench(park, paths.node(node_id), role)
			if key != 0 and (best_node == 0 or node_id < best_node):
				best_node = node_id
				best_key = key
		if best_node != 0:
			var route: PackedInt32Array = PackedInt32Array()
			var at: int = best_node
			while at != g.node:
				route.append(at)
				at = parent[at]
			route.reverse()
			_set_goal(g, Guest.Goal.BENCH, best_key, best_node, depth, now)
			g.route = route
			return true
		var next_level: PackedInt32Array = PackedInt32Array()
		for node_id: int in level:
			var n: PathNode = paths.node(node_id)
			for d: int in 4:
				var link: int = n.links[d]
				if link == 0 or parent.has(link):
					continue
				var other: PathNode = paths.node(link)
				if other == null or other.kind != PathNode.KIND_PATH:
					continue
				parent[link] = node_id
				next_level.append(link)
				visited += 1
		if next_level.is_empty() or visited > BENCH_SEARCH_NODES:
			return false
		next_level.sort()
		level = next_level
	return false


## Seat key (node * 4 + edge) with a free seat on this node, or 0: a bench
## or a table, or only a table with role "table" (FEATURES F23).
func _free_bench(park: Park, n: PathNode, role: String = "") -> int:
	for edge: int in 4:
		var def_id: String = n.items[edge]
		if def_id == "" or n.item_broken[edge] != 0:
			continue
		var seats: int = _seats(_item_role(park, def_id))
		if seats == 0 or (role != "" and _item_role(park, def_id) != role):
			continue
		var key: int = n.id * 4 + edge
		if _bench_users(key) < seats:
			return key
	return 0


## Seats of a path item by its role: 0 when it is not a seat.
static func _seats(role: String) -> int:
	if role == "bench":
		return BENCH_SEATS
	if role == "table":
		return TABLE_SEATS
	return 0


func _item_role(park: Park, def_id: String) -> String:
	if _bench_role.has(def_id):
		return _bench_role[def_id]
	var def: SceneryDef = park.defs.scenery_item(def_id)
	var role: String = def.role if def != null else ""
	_bench_role[def_id] = role
	return role


func _bench_users(key: int) -> int:
	return _bench_use.get(key, 0)


func _set_goal(g: Guest, goal: Guest.Goal, goal_id: int, goal_node: int, dist: int, now: int) -> void:
	g.state = Guest.State.WALKING
	g.goal = goal
	g.goal_id = goal_id
	g.goal_node = goal_node
	g.goal_tick = now
	g.goal_dist = dist
	g.decide_tick = now + 10 * SECOND
	g.route = PackedInt32Array()
	_ensure_moving(g, now)


## Ride choice (DESIGN 7.8), with integer scores in thousandths.
func _choose_ride(park: Park, g: Guest, now: int) -> bool:
	var here: Vector2i = _guest_tile(park, g)
	# Near a working signpost rides are seen 16 tiles further (F24).
	var signed: bool = park.services.signposts_near(here) > 0
	var limit: int = NAUSEA_LIMIT[clampi(g.nausea_class, 0, 3)]
	var hi: int = g.intensity_high
	var lo: int = g.intensity_low
	var raining: bool = park.weather.raining()
	var heavy: bool = park.weather.heavy()
	_ride_table(park)
	var has_map: bool = g.items.has(ITEM_MAP)
	var paths: PathGraph = park.world.paths
	var from_slot: int = paths.slot_of(g.node)
	var queasy: bool = g.nausea >= 400 * K
	# A group leader chooses the ride most of its members enjoy (7.18).
	var grouped: bool = g.group_id != 0 and groups.begin_choice(self, g)
	for i: int in 3:
		_top_id[i] = 0
		_top_score[i] = 0
	var rides_list: Dictionary[int, Ride] = park.rides.by_id
	var ride_ids: PackedInt32Array = park.rides.ids
	var campaigns: bool = not park.marketing.campaigns.is_empty()
	var voucher_ride: int = Marketing.voucher_ride(g.voucher) if g.voucher != "" else -1
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.GUESTS)
	# What the loop reads of the guest and its group, read once. Nothing in
	# the loop changes them.
	var refused_id: int = g.refused_id if g.refused_goal == Guest.Goal.RIDE else 0
	var refusals: bool = not g.refusals.is_empty()
	var arrived: int = g.arrived_tick
	var choice: GroupChoice = groups.choice
	# A ride over every member's limits fits nobody: GroupChoice.fit() gives
	# 0 for it at once, so it is skipped here without the call.
	var hi_most: int = choice._hi_most if grouped else 0
	var limit_most: int = choice._limit_most if grouped else 0
	for index: int in ride_ids.size():
		var ride_id: int = ride_ids[index]
		var ride: Ride = rides_list[ride_id]
		var intensity: int = ride.intensity
		if ride.state != Ride.State.OPEN or ride.join_node == 0 or intensity < 0:
			continue
		if ride_id == refused_id:
			continue
		if refusals and _refused_lately(g, Guest.Goal.RIDE, ride_id, now):
			continue
		var crash: int = ride.last_crash_tick
		if crash >= 0 and arrived <= crash + RideStore.CRASH_FEAR_TICKS:
			continue
		var nausea: int = ride.nausea
		var group_fit: int = 0
		if grouped:
			if intensity > hi_most or nausea > limit_most:
				continue
			group_fit = choice.fit(intensity, nausea, ride)
			if group_fit == 0:
				continue
		elif intensity > hi or nausea > limit or (queasy and nausea >= 300):
			continue
		# The table holds what every guest reads the same this tick.
		if _rt_row[index] != _rt_build:
			_ride_row(park, index, ride)
		# Open-air rides in rain (7.8): heavy rain always, light rain half the
		# time, one draw per ride per decision. Covered rides never.
		if raining and _rt_covered[index] == 0:
			if heavy or rng.randi_range(0, 1) == 0:
				continue
		var ridden: int = choice.ridden(ride_id) if grouped else g.rides_ridden.get(ride_id, 0)
		if ridden == 0 and not has_map:
			var dx: int = _rt_entrance[2 * index] - here.x
			var dy: int = _rt_entrance[2 * index + 1] - here.y
			if dx * dx + dy * dy > (_rt_sight_far[index] if signed else _rt_sight[index]):
				continue
		# Walking distance (as _distance(), with the start looked up once).
		var field: PackedInt32Array = _rt_field[index]
		var join: int = _rt_join[index]
		var d: int = -1
		if field.is_empty() or _rt_known[index] == 0:
			d = _distance(park, g.node, join)
		elif from_slot >= 0 and from_slot < field.size():
			d = field[from_slot]
		# A transport ride's other stations (9.5): the nearest line counts.
		if _rt_platforms[index] != 0:
			d = _station_distance(park, g, ride, d)[1]
		if d < 0:
			continue
		if _rt_stamp[index] != _rt_build:
			_rt_stamp[index] = _rt_build
			_rt_appeal[index] = park.rides.appeal(park, ride)
			_rt_seats[index] = ride.seats_per_dispatch()
		if _rt_wait[index] != _rt_wait_build:
			_rt_wait[index] = _rt_wait_build
			_rt_interval[index] = park.rides.dispatch_interval_ticks(ride)
		var e_app: int = maxi(0, _rt_appeal[index])
		var fit: int = group_fit if grouped else (1000 if intensity >= lo else 500)
		var wait: int = 0
		var seats: int = _rt_seats[index]
		var interval: int = _rt_interval[index]
		if seats > 0 and interval > 0:
			wait = (ride.queue.size() + seats) / seats * interval / SimClock.TICKS_PER_SECOND
		var score: int = (100 + e_app) * fit * NOVELTY[mini(ridden, 3)] * 9 / ((30 + d) * (300 + wait) * 100)
		# Marketing (7.8, 14.1): ride advertising × 1.5, a free ride voucher × 2.
		if campaigns and park.marketing.advertised_to(ride_id, g.arrived_tick):
			score = score * 3 / 2
		if voucher_ride == ride_id:
			score *= 2
		# The three best are kept best first, so a score no higher than the
		# third once all three are filled changes nothing.
		if _top_id[2] != 0 and score <= _top_score[2]:
			continue
		_offer_top(ride_id, score)
	if not _rt_ok:
		_rt_field.clear()
	if _top_id[0] == 0 or _top_score[0] < 500:
		return false
	var total: int = 0
	for i: int in 3:
		total += _top_score[i]
	# One draw over the three, listed in ride id order (DESIGN 1.7).
	var order: PackedInt32Array = PackedInt32Array()
	for i: int in 3:
		if _top_id[i] != 0:
			order.append(i)
	for a: int in order.size():
		for b: int in range(a + 1, order.size()):
			if _top_id[order[b]] < _top_id[order[a]]:
				var swap: int = order[a]
				order[a] = order[b]
				order[b] = swap
	var roll: int = park.rng.stream(RngStreams.GUESTS).randi_range(0, maxi(0, total - 1))
	var chosen: int = order[order.size() - 1]
	for i: int in order:
		if roll < _top_score[i]:
			chosen = i
			break
		roll -= _top_score[i]
	var ride: Ride = park.rides.ride(_top_id[chosen])
	var join: int = ride.join_node
	if not ride.platforms.is_empty():
		join = park.rides.station_join(ride, _station_distance(park, g, ride, park.world.paths.distance(g.node, join))[0])
	_set_goal(g, Guest.Goal.RIDE, ride.id, join, maxi(0, park.world.paths.distance(g.node, join)), now)
	return true


## The transport ride station whose line is the shortest walk for a guest,
## and that walk: [station, tiles]. d0 is the walk to station 0's line, -1
## when there is none.
func _station_distance(park: Park, g: Guest, ride: Ride, d0: int) -> PackedInt32Array:
	var best: PackedInt32Array = PackedInt32Array([0, d0])
	for i: int in ride.platforms.size():
		var join: int = park.rides.station_join(ride, i + 1)
		if join == 0:
			continue
		var d: int = _distance(park, g.node, join)
		if d >= 0 and (best[1] < 0 or d < best[1]):
			best[0] = i + 1
			best[1] = d
	return best


## Starts the ride table: what every guest choosing a ride reads the same
## this tick, in ride id order, so entry i belongs to park.rides.ids[i]. The
## rows are filled as choices need them (_ride_row). Inside tick() a build
## lasts the tick (rides, paths and fields change only before or after the
## guests' part); outside it, one call.
func _ride_table(park: Park) -> void:
	var now: int = park.clock.tick
	var ride_ids: PackedInt32Array = park.rides.ids
	if _rt_ok and _rt_tick == now and _rt_appeal.size() == ride_ids.size():
		return
	_rt_tick = now if _rt_ok else -1
	var count: int = ride_ids.size()
	_rt_appeal.resize(count)
	_rt_seats.resize(count)
	_rt_interval.resize(count)
	_rt_covered.resize(count)
	_rt_field.resize(count)
	_rt_entrance.resize(2 * count)
	_rt_join.resize(count)
	_rt_known.resize(count)
	_rt_platforms.resize(count)
	_rt_sight.resize(count)
	_rt_sight_far.resize(count)
	_rt_row.resize(count)
	_rt_stamp.resize(count)
	_rt_wait.resize(count)
	# A new build: every row is filled again when a choice first needs it.
	_rt_build += 1
	_rt_wait_build += 1


## Fills row i of the ride table for ride.
func _ride_row(park: Park, i: int, ride: Ride) -> void:
	var paths: PathGraph = park.world.paths
	_rt_row[i] = _rt_build
	_rt_entrance[2 * i] = ride.entrance.x
	_rt_entrance[2 * i + 1] = ride.entrance.y
	_rt_join[i] = ride.join_node
	_rt_known[i] = 1 if paths.nodes.has(ride.join_node) else 0
	_rt_platforms[i] = 0 if ride.platforms.is_empty() else 1
	var sight: int = sight_tiles(park, ride)
	_rt_sight[i] = sight * sight
	_rt_sight_far[i] = (sight + Signposts.SIGHT_BONUS) * (sight + Signposts.SIGHT_BONUS)
	_rt_field[i] = paths.field_of(ride.join_node)
	_rt_covered[i] = 1 if park.services.ride_covered(ride) else 0


## Keeps the three best; ties keep the lower ride id, which came first.
func _offer_top(ride_id: int, score: int) -> void:
	for i: int in 3:
		if _top_id[i] == 0 or score > _top_score[i]:
			for j: int in range(2, i, -1):
				_top_id[j] = _top_id[j - 1]
				_top_score[j] = _top_score[j - 1]
			_top_id[i] = ride_id
			_top_score[i] = score
			return


func _goal_failed(park: Park, g: Guest, now: int) -> void:
	_note_refusal(g, g.goal, g.goal_id, now, false)
	_hold(g, now)
	g.state = Guest.State.WANDERING
	_decide(park, g, now)


## judged: the guest turned the place down itself (price, a long line, no
## money), so it remembers that for a while (_note_refusal).
func _refuse(park: Park, g: Guest, now: int, judged: bool = false) -> void:
	_note_refusal(g, g.goal, g.goal_id, now, judged)
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	_decide(park, g, now)


func _reach_goal(park: Park, g: Guest, now: int) -> void:
	_hold(g, now)
	match g.goal:
		Guest.Goal.RIDE:
			_at_ride(park, g, now)
		Guest.Goal.STALL:
			_at_stall(park, g, now, false)
		Guest.Goal.FOUNTAIN:
			_at_fountain(park, g, now)
		_:
			g.state = Guest.State.WANDERING
			_decide(park, g, now)


func ride_price(park: Park, ride: Ride) -> int:
	return 0 if park.finance.admission == "entrance" else ride.price


## What this guest pays for the ride: nothing with a free ride voucher for it.
func _price_for(park: Park, g: Guest, ride: Ride) -> int:
	if _money_off or (g.voucher != "" and Marketing.voucher_ride(g.voucher) == ride.id):
		return 0
	return ride_price(park, ride)


## What this guest pays at a stall: half price with a food voucher for its
## item (14.1).
func _stall_price_for(g: Guest, stall: Stall) -> int:
	if _money_off:
		return 0
	if g.voucher != "" and stall.def != null and Marketing.voucher_item(g.voucher) == stall.def.id:
		return stall.price / 2
	return stall.price


## DESIGN 7.9: open, price, wait, room.
func _at_ride(park: Park, g: Guest, now: int) -> void:
	var ride: Ride = park.rides.ride(g.goal_id)
	if ride == null:
		_refuse(park, g, now)
		return
	if ride.state != Ride.State.OPEN:
		think(park, g, "T12", ride.id)
		_refuse(park, g, now)
		return
	# The line was drawn longer, shorter or again while it walked: it goes on
	# to where the line starts now. Only when the ride moved away, or the line
	# is gone, it chooses again.
	if park.rides.station_at_join(ride, g.goal_node) < 0:
		var near: int = park.rides.station_near(park, ride, g.goal_node)
		if near < 0:
			_refuse(park, g, now)
			return
		g.goal_node = park.rides.station_join(ride, near)
	if g.group_id != 0 and groups.together(self, g):
		groups.at_ride(self, park, g, ride, now)
		return
	var price: int = _price_for(park, g, ride)
	var fair: int = park.rides.fair_price(park, ride)
	if _too_dear(g, price, fair) or g.cash < price:
		think(park, g, "T07", ride.id)
		_refuse(park, g, now, true)
		return
	# The line of the station it walked to (a transport ride, 9.5), else the
	# ride's own.
	var station: int = maxi(0, park.rides.station_at_join(ride, g.goal_node))
	if park.rides.expected_wait(park, ride, station) > g.patience_s:
		think(park, g, "T09", ride.id)
		_refuse(park, g, now, true)
		return
	if not park.rides.queue_has_room(ride, station) or not park.rides.join_queue(park, ride, g.id, station):
		think(park, g, "T09", ride.id)
		_refuse(park, g, now, true)
		return
	_queue_up(park, g, ride, station, now)


## The guest just joined the ride's line: it walks to its place.
func _queue_up(park: Park, g: Guest, ride: Ride, station: int, now: int) -> void:
	g.passed_over = 0
	g.state = Guest.State.QUEUING
	g.state_tick = now
	g.queue_start_tick = now
	g.queue_warned = false
	var index: int = park.rides.station_queue(ride, station).find(g.id)
	if index >= 0:
		_walk_to(g, park.rides.queue_place(park, ride, index, station), now)


## A short walk to a point that is not a path node (a place in a line).
func _walk_to(g: Guest, place: Vector3, now: int) -> void:
	var from: Vector3 = g.position_at(now)
	g.seg_a = from
	g.seg_b = place
	g.seg_t0 = now
	g.seg_t1 = now + maxi(1, ceili(from.distance_to(place) * SECOND))


func _at_stall(park: Park, g: Guest, now: int, impulse: bool) -> void:
	var stall: Stall = park.stalls.stall(g.goal_id)
	if stall == null or not stall.open or stall.def == null:
		_refuse(park, g, now)
		return
	if not impulse and g.group_id != 0 and groups.together(self, g):
		groups.at_stall(self, park, g, stall, now)
		return
	if stall.def.kind != "restroom":
		var fair: int = park.stalls.fair_price(park, stall)
		if _too_dear(g, _stall_price_for(g, stall), fair):
			if not impulse:
				think(park, g, "T30", stall.id)
			_refuse(park, g, now, true)
			return
		if g.cash < _stall_price_for(g, stall):
			_refuse(park, g, now, true)
			return
	# A full line, or a stall that lost its path piece (has_room).
	if not park.stalls.join(park, stall, g.id):
		_refuse(park, g, now, stall.node != 0)
		return
	_use_stall(park, g, stall, now)


## The guest just joined the stall's line: it walks to its place.
func _use_stall(park: Park, g: Guest, stall: Stall, now: int) -> void:
	g.state = Guest.State.USING
	g.state_tick = now
	var index: int = stall.queue.find(g.id)
	if index >= 0:
		_walk_to(g, park.stalls.queue_place(park, stall, index), now)


## DESIGN 7.11 impulse buys: umbrellas in rain, then food and drink.
func _impulse(park: Park, g: Guest, now: int) -> bool:
	# Both kinds of impulse need a stall facing this piece: most pieces have
	# none, and this runs at every step.
	if not _stalls_at.has(g.node):
		return false
	if park.weather.raining() and not g.items.has(ITEM_UMBRELLA):
		_umbrella_impulse(park, g, now)
	if g.holding != "" or (g.hunger < 300 * K and g.thirst < 300 * K):
		return false
	if g.state != Guest.State.WANDERING and g.state != Guest.State.WALKING:
		return false
	if not _stalls_at.has(g.node):
		return false
	var facing: PackedInt32Array = _stalls_at[g.node]
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.GUESTS)
	for stall_id: int in facing:
		var stall: Stall = park.stalls.stall(stall_id)
		if stall == null or not stall.open or stall.def == null:
			continue
		if stall.def.kind != "food" and stall.def.kind != "drink":
			continue
		if now - g.impulse_ticks.get(stall_id, -1000000) < 60 * SECOND:
			continue
		g.impulse_ticks[stall_id] = now
		if rng.randi_range(0, 999) >= 50 * park.stalls.weather_weight(park, stall) / K:
			continue
		if g.cash < _stall_price_for(g, stall) or _too_dear(g, _stall_price_for(g, stall), park.stalls.fair_price(park, stall)):
			continue
		_hold(g, now)
		g.goal = Guest.Goal.STALL
		g.goal_id = stall_id
		g.goal_node = g.node
		_at_stall(park, g, now, true)
		return true
	return false


## Umbrella impulse buy at a stall that sells them, while it rains: chance 40%
## per pass, at most once per 60 s per stall (7.11). The guest buys it over
## the counter at once, without queuing, and keeps walking. The fair price in
## rain is base × 1.3 (ECONOMY 4.4), so every guest accepts the base price.
func _umbrella_impulse(park: Park, g: Guest, now: int) -> void:
	if g.state != Guest.State.WANDERING and g.state != Guest.State.WALKING:
		return
	if not _stalls_at.has(g.node):
		return
	var facing: PackedInt32Array = _stalls_at[g.node]
	for stall_id: int in facing:
		var stall: Stall = park.stalls.stall(stall_id)
		if stall == null or not stall.open or stall.def == null or stall.def.umbrella_price <= 0:
			continue
		if now - g.impulse_ticks.get(stall_id, -1000000) < 60 * SECOND:
			continue
		g.impulse_ticks[stall_id] = now
		if park.rng.stream(RngStreams.GUESTS).randi_range(0, 99) >= 40:
			continue
		var price: int = 0 if _money_off else stall.def.umbrella_price
		if g.cash < price:
			continue
		_pay(park, g, "L14", price, stall.id)
		if stall.def.umbrella_stock_cost > 0:
			park.finance.add(park, "L27", -stall.def.umbrella_stock_cost, stall.id)
		g.items.append(ITEM_UMBRELLA)
		return


func _bench_step(park: Park, g: Guest, now: int) -> void:
	if g.node == g.goal_node and g.route.is_empty():
		_at_bench(park, g, now)
		return
	if g.route.is_empty():
		_goal_failed(park, g, now)
		return
	var next: int = g.route[0]
	var n: PathNode = park.world.paths.node(g.node)
	if park.world.paths.node(next) == null or not n.links.has(next):
		_goal_failed(park, g, now)
		return
	g.route.remove_at(0)
	_move(park, g, next, now)


func _at_bench(park: Park, g: Guest, now: int) -> void:
	var key: int = g.goal_id
	var n: PathNode = park.world.paths.node(key / 4)
	var role: String = _item_role(park, n.items[key % 4]) if n != null else ""
	if n == null or n.item_broken[key % 4] != 0 or _bench_users(key) >= _seats(role):
		_goal_failed(park, g, now)
		return
	# A group walking together sits down together at a table (F23).
	if role == "table" and g.group_id != 0 and groups.together(self, g) and _seat_family(park, g, key, now):
		return
	_bench_use[key] = _bench_users(key) + 1
	g.state = Guest.State.SITTING
	g.state_tick = now
	var edge: Vector2i = World.DIRS[key % 4]
	_walk_to(g, n.center() + Vector3(edge.x * 1.5, 0.0, edge.y * 1.5), now)
	if role == "table" and g.holding != "":
		# It sits to eat (F23): up one update after the food is gone, so its
		# update finishes it here and the container goes in the table's bin.
		_schedule(g, maxi(g.eat_end_tick, now) + UPDATE_TICKS)
		if park.rng.stream(RngStreams.GUESTS).randi_range(0, 99) < TABLE_THOUGHT_PERCENT:
			think(park, g, "T70", 0)
	else:
		_schedule(g, now + 30 * SECOND)


## Seats the whole group of a leader that walks with it: everyone at the
## table key, or the first ones there and the rest at a working table next
## to it (within 1 tile) with room. Up one update after the last one's
## food is gone (each finishes its food in its own update), or after 30 s
## when nobody eats. False when there is no
## room for all, and then the leader sits alone as before.
func _seat_family(park: Park, g: Guest, key: int, now: int) -> bool:
	var list: PackedInt32Array = groups.members_of(g.group_id)
	var seats: PackedInt32Array = _family_seats(park, key, list.size())
	if seats.is_empty():
		return false
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.GUESTS)
	var up: int = now + 30 * SECOND
	var eating: bool = false
	for i: int in list.size():
		var m: Guest = by_id.get(list[i])
		if m == null:
			continue
		var k: int = seats[i]
		var n: PathNode = park.world.paths.node(k / 4)
		_bench_use[k] = _bench_users(k) + 1
		m.state = Guest.State.SITTING
		m.goal = Guest.Goal.BENCH
		m.goal_id = k
		m.state_tick = now
		var edge: Vector2i = World.DIRS[k % 4]
		var side: Vector3 = GuestGroups.BESIDE[mini(i, GuestGroups.BESIDE.size() - 1)]
		_walk_to(m, n.center() + Vector3(edge.x * 1.5, 0.0, edge.y * 1.5) + side, now)
		if m.holding != "":
			if not eating:
				up = 0
				eating = true
			up = maxi(up, maxi(m.eat_end_tick, now) + UPDATE_TICKS)
			if rng.randi_range(0, 99) < TABLE_THOUGHT_PERCENT:
				think(park, m, "T70", 0)
	_schedule(g, up)
	return true


## The table key for each of size members, in list order: all at key, or
## the first ones at key and the rest at the lowest working table within 1
## tile of it that has room for them. Empty when they do not fit or the
## group is larger than two tables. Pure.
func _family_seats(park: Park, key: int, size: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if size < 2 or size > 2 * TABLE_SEATS:
		return out
	var free_a: int = TABLE_SEATS - _bench_users(key)
	if free_a >= size:
		out.resize(size)
		out.fill(key)
		return out
	var here: PathNode = park.world.paths.node(key / 4)
	if here == null or free_a <= 0:
		return out
	for other: int in park.services.tables_near(park, here.id):
		if other == key or not park.world.item_works(other / 4, other % 4):
			continue
		var n: PathNode = park.world.paths.node(other / 4)
		if n == null or absi(n.tile.x - here.tile.x) > 1 or absi(n.tile.y - here.tile.y) > 1:
			continue
		if free_a + TABLE_SEATS - _bench_users(other) < size:
			continue
		for i: int in size:
			out.append(key if i < free_a else other)
		return out
	return out


## A group that just came back together with food in hand walks to a table
## in its tile's list where all of it fits, within TABLE_WALK steps (F23).
## Tables are tried in key order. False when there is none.
func family_to_table(park: Park, leader: Guest, list: PackedInt32Array, now: int) -> bool:
	if list.size() < 2 or list.size() > 2 * TABLE_SEATS:
		return false
	var food: bool = false
	for id: int in list:
		var m: Guest = by_id.get(id)
		if m != null and m.holding != "" and m.eat_end_tick > now:
			food = true
			break
	if not food:
		return false
	for key: int in park.services.tables_near(park, leader.node):
		if not park.world.item_works(key / 4, key % 4) or _family_seats(park, key, list.size()).is_empty():
			continue
		var route: PackedInt32Array = _route_to(park, leader.node, key / 4, TABLE_WALK)
		if route.is_empty() and leader.node != key / 4:
			continue
		_set_goal(leader, Guest.Goal.BENCH, key, key / 4, route.size(), now)
		leader.route = route
		return true
	return false


## The path pieces from one node to another, not counting the start, by a
## short search over walking paths up to max_steps; empty when it is
## further or the same node. Ties go to the lower node id. Pure.
func _route_to(park: Park, from: int, to: int, max_steps: int) -> PackedInt32Array:
	var paths: PathGraph = park.world.paths
	if from == to or paths.node(from) == null or paths.node(to) == null:
		return PackedInt32Array()
	var parent: Dictionary[int, int] = {from: 0}
	var level: PackedInt32Array = PackedInt32Array([from])
	for depth: int in max_steps:
		var next_level: PackedInt32Array = PackedInt32Array()
		for node_id: int in level:
			var n: PathNode = paths.node(node_id)
			for d: int in 4:
				var link: int = n.links[d]
				if link == 0 or parent.has(link):
					continue
				var other: PathNode = paths.node(link)
				if other == null or other.kind != PathNode.KIND_PATH:
					continue
				parent[link] = node_id
				if link == to:
					var route: PackedInt32Array = PackedInt32Array()
					var at: int = to
					while at != from:
						route.append(at)
						at = parent[at]
					route.reverse()
					return route
				next_level.append(link)
		if next_level.is_empty():
			break
		next_level.sort()
		level = next_level
	return PackedInt32Array()


## True when the guest, or a member of the group it leads, still eats at a
## table. Pure.
func _family_eating(park: Park, g: Guest) -> bool:
	if _table_seat(park, g) == null:
		return false
	if g.holding != "":
		return true
	if g.group_id == 0:
		return false
	for id: int in groups.members_of(g.group_id):
		var m: Guest = by_id.get(id)
		if m != null and m != g and m.follow == g.id and m.holding != "" and m.state == Guest.State.SITTING and m.goal == Guest.Goal.BENCH:
			return true
	return false


func _stand_up(park: Park, g: Guest, now: int) -> void:
	if g.container and _table_seat(park, g) != null:
		_bin_at_table(g)
	_free_seat(g)
	g.wake_tick = -1
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	var n: PathNode = park.world.paths.node(g.node)
	if n != null:
		_walk_to(g, n.center(), now)
		_schedule(g, g.seg_t1)
	else:
		_hold(g, now)
	if g.leave_reason != "":
		_start_leaving(park, g, now)
	else:
		_decide(park, g, now)


## The table definition the guest sits at, or null (F23). Pure.
func _table_seat(park: Park, g: Guest) -> SceneryDef:
	if g.state != Guest.State.SITTING or g.goal != Guest.Goal.BENCH:
		return null
	var n: PathNode = park.world.paths.node(g.goal_id / 4)
	if n == null or n.items[g.goal_id % 4] == "" or _item_role(park, n.items[g.goal_id % 4]) != "table":
		return null
	return park.defs.scenery_item(n.items[g.goal_id % 4])


## True when the guest sits at a parasol table (F23). Pure.
func _parasol_seat(park: Park, g: Guest) -> bool:
	if g.state != Guest.State.SITTING or g.goal != Guest.Goal.BENCH:
		return false
	var n: PathNode = park.world.paths.node(g.goal_id / 4)
	if n == null:
		return false
	var def_id: String = n.items[g.goal_id % 4]
	if def_id == "":
		return false
	if not _item_parasol.has(def_id):
		var def: SceneryDef = park.defs.scenery_item(def_id)
		_item_parasol[def_id] = def != null and def.role == "table" and def.parasol
	return _item_parasol[def_id]


## The container goes in the table's own bin, which never fills (F23).
func _bin_at_table(g: Guest) -> void:
	g.container = false
	g.container_s = 0
	g.recipe = ""


## Right after buying food or a drink, a guest alone with a table with a
## free seat in its tile's list sits there to eat (F23). False when it does
## not, and then it eats while it walks.
func _sit_to_eat(park: Park, g: Guest, now: int) -> bool:
	if g.holding == "" or g.group_id != 0:
		return false
	if park.services.tables_near(park, g.node).is_empty():
		return false
	return _choose_bench(park, g, now, TABLE_WALK + 1, "table")


func _free_seat(g: Guest) -> void:
	if g.state == Guest.State.SITTING and g.goal == Guest.Goal.BENCH:
		var users: int = _bench_users(g.goal_id) - 1
		if users > 0:
			_bench_use[g.goal_id] = users
		else:
			_bench_use.erase(g.goal_id)


# ---------------------------------------------------------------- leaving


## Sets the reason and thought once, then heads for the gate (DESIGN 7.17).
func leave(park: Park, g: Guest, reason: String, thought_id: String) -> void:
	if g.leave_reason != "" or not g.inside:
		return
	g.leave_reason = reason
	if thought_id != "":
		think(park, g, thought_id, 0)
	# A group goes home together (7.18).
	if g.group_id != 0 and groups.leave_together(self, park, g, park.clock.tick):
		return
	if g.state == Guest.State.RIDING or g.state == Guest.State.SICK:
		return
	_start_leaving(park, g, park.clock.tick)


func _start_leaving(park: Park, g: Guest, now: int) -> void:
	match g.state:
		Guest.State.QUEUING:
			var ride: Ride = park.rides.ride(g.goal_id)
			if ride != null:
				park.rides.leave_queue(park, ride, g.id)
			_back_to_node(park, g, now)
		Guest.State.USING:
			var stall: Stall = park.stalls.stall(g.goal_id)
			if stall != null:
				park.stalls.leave(park, stall, g.id)
		Guest.State.SITTING:
			_free_seat(g)
	g.state = Guest.State.LEAVING
	g.goal = Guest.Goal.EXIT
	g.goal_id = 0
	g.goal_node = park.world.gate_node
	g.route = PackedInt32Array()
	_ensure_moving(g, now)


## From a place in a line back to the line's path end.
func _back_to_node(park: Park, g: Guest, now: int) -> void:
	var n: PathNode = park.world.paths.node(g.node)
	g.wake_tick = -1
	if n != null:
		_walk_to(g, n.center(), now)
		_schedule(g, g.seg_t1)


# ---------------------------------------------------------------- rides and stalls


## The ride store takes the guest at the front of the line aboard. The guest
## pays here. False when the guest will not or cannot pay; it then walks away.
func board(park: Park, guest_id: int, ride: Ride) -> bool:
	var g: Guest = by_id.get(guest_id)
	if g == null or ride == null or g.state != Guest.State.QUEUING or g.goal_id != ride.id:
		return false
	var now: int = park.clock.tick
	var price: int = _price_for(park, g, ride)
	if price == 0 and Marketing.voucher_ride(g.voucher) == ride.id:
		park.finance.add(park, "L11", 0, Marketing.voucher_source(g.voucher))
		g.voucher = ""
	# A child's adult pays for it (7.18).
	var p: Guest = _payer(g)
	if p.cash < price:
		g.state = Guest.State.WANDERING
		g.goal = Guest.Goal.NONE
		_back_to_node(park, g, now)
		_decide(park, g, now)
		return false
	if price > 0:
		p.cash -= price
		p.spent += price
		park.finance.add(park, "L11", price, ride.id)
		park.rating.note_ticket(price, park.rides.fair_price(park, ride))
	g.paid_last = price
	g.passed_over = 0
	g.state = Guest.State.RIDING
	g.state_tick = now
	g.wake_tick = -1
	_crowd_clear(g)
	return true


## The ride is over: ride effects, thoughts, and back onto the exit path of
## the station it got off at (a transport ride's, DESIGN 9.5; else 0).
## RideStore lets off one ride's riders between these two calls. Nothing a
## choice reads (rides' states, ratings, intervals, the paths) changes while
## they step off one by one, so their choices share one ride table, as in the
## guests' tick, instead of building it for every rider.
func begin_unload() -> void:
	if _rt_ok:
		return
	_unloading = true
	_rt_ok = true
	_rt_wait_build += 1
	if not _ride_steps:
		_rt_tick = -1


func end_unload() -> void:
	if not _unloading:
		return
	_unloading = false
	_rt_ok = false
	if not _ride_steps:
		_rt_field.clear()
		_rt_tick = -1


## RideStore.tick around its loop over the rides: see _ride_steps.
func begin_ride_steps() -> void:
	_ride_steps = true
	_rt_tick = -1


func end_ride_steps() -> void:
	_ride_steps = false
	_rt_field.clear()
	_rt_tick = -1


func alight(park: Park, guest_id: int, ride: Ride, station: int = 0) -> void:
	var g: Guest = by_id.get(guest_id)
	if g == null or ride == null or g.state != Guest.State.RIDING:
		return
	var now: int = park.clock.tick
	_put_at_exit(park, g, ride, now, station)
	var limit_gain: int = NAUSEA_GAIN[clampi(g.nausea_class, 0, 3)]
	if ride.nausea > 0:
		g.nausea = mini(NEED_MAX, g.nausea + ride.nausea * limit_gain * 10)
	g.energy = maxi(0, g.energy - (40 * K if ride.intensity >= 500 else 10 * K))
	var e_app: int = maxi(0, park.rides.appeal(park, ride))
	var below: bool = ride.intensity >= 0 and ride.intensity < g.intensity_low
	if below:
		g.happiness += 10 * K + 40 * e_app
	else:
		g.happiness += 20 * K + 80 * e_app
	if g.nausea >= 700 * K:
		g.happiness -= 30 * K
	g.happiness = clampi(g.happiness, 0, NEED_MAX)
	g.rides_ridden[ride.id] = mini(255, g.rides_ridden.get(ride.id, 0) + 1)
	g.last_ride = ride.id
	_photo(park, g, ride, e_app)
	# Water jets on the track on a warm day (FEATURES F20): +5, and T69 three
	# times in ten. No draw for a ride without jets, so other parks run as before.
	if ride.track != null and park.rides.jets_cool(park, ride):
		g.happiness = mini(NEED_MAX, g.happiness + RideStore.JETS_JOY * K)
		if park.rng.stream(RngStreams.GUESTS).randi_range(0, 99) < RideStore.JETS_THOUGHT_PERCENT:
			think(park, g, "T69", ride.id)
	if below:
		think(park, g, "T03", ride.id)
	elif e_app >= 600:
		think(park, g, "T01", ride.id)
	else:
		think(park, g, "T02", ride.id)
	if park.finance.admission != "entrance":
		var fair: int = park.rides.fair_price(park, ride)
		if fair > 0 and g.paid_last * 100 <= fair * 60:
			think(park, g, "T08", ride.id)
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	if g.leave_reason != "":
		_start_leaving(park, g, now)
	else:
		_decide(park, g, now, true)


## DESIGN 11.5: leaving a ride with a linked, open photo booth, the guest buys
## a photo with chance 15% + 3% per point of E_app, if it can pay, the price is
## fair to it and it has no photo yet. The booth books the sale.
func _photo(park: Park, g: Guest, ride: Ride, e_app: int) -> void:
	var booth: Stall = park.stalls.stall(park.services.photo_booth(ride.id))
	# One of each item at most (7.12).
	if booth == null or not booth.open or booth.def == null or g.items.has(booth.def.id):
		return
	var price: int = _stall_price_for(g, booth)
	# The better ride camera adds its points (FEATURES F27).
	if park.rng.stream(RngStreams.GUESTS).randi_range(0, 9999) >= PHOTO_BASE * 100 + PHOTO_PER_E * e_app + RideStore.photo_extra(ride):
		return
	var p: Guest = _payer(g)
	if p.cash < price or _too_dear(p, price, park.stalls.fair_price(park, booth)):
		return
	_pay(park, p, "L14", price, booth.id)
	park.stalls.photo_sold(park, booth)
	g.items.append(booth.def.id)
	think(park, g, "T60", ride.id)


## DESIGN 9.12: the guest was on a train that crashed. Staff help it off at
## the exit; it thinks T15 (happiness to 0) and goes home at once (7.17).
func crash_rider(park: Park, guest_id: int, ride: Ride) -> void:
	var g: Guest = by_id.get(guest_id)
	if g == null or ride == null or g.state != Guest.State.RIDING:
		return
	var now: int = park.clock.tick
	_put_at_exit(park, g, ride, now)
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	think(park, g, "T15", ride.id)
	# Crash comes first in the 7.17 order, before any reason it already had.
	g.leave_reason = "crash"
	if g.group_id == 0 or not groups.leave_together(self, park, g, now):
		_start_leaving(park, g, now)


## The ride stopped under the guest: staff help it off at the exit of station
## (0 the main one). A crash on another train of the ride gives no thought; a
## breakdown that held it too long (9.10) gives thought, which costs the
## happiness in the thought table. No ride effects.
func help_off(park: Park, guest_id: int, ride: Ride, thought: String = "", station: int = 0) -> void:
	var g: Guest = by_id.get(guest_id)
	if g == null or ride == null or g.state != Guest.State.RIDING:
		return
	var now: int = park.clock.tick
	_put_at_exit(park, g, ride, now, station)
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	if thought != "":
		think(park, g, thought, ride.id)
	if g.leave_reason != "":
		_start_leaving(park, g, now)
	else:
		_decide(park, g, now)


func _put_at_exit(park: Park, g: Guest, ride: Ride, now: int, station: int = 0) -> void:
	var exit_node: PathNode = park.world.paths.node(ride.exit_node)
	var pos: Vector3 = park.rides.exit_position(park, ride)
	if station > 0 and station <= ride.platforms.size() and ride.platforms[station - 1].exit_node != 0:
		exit_node = park.world.paths.node(ride.platforms[station - 1].exit_node)
		pos = park.rides.exit_position(park, ride, station)
	# An exit whose path was cut lets the rider out on the nearest path that
	# leads to the gate instead, so nobody is shut in.
	var out: PathNode = park.world.paths.node(park.rides.rider_out_node(park, ride, station))
	if out != exit_node:
		exit_node = out
		pos = out.center() if out != null else pos
	g.wake_tick = -1
	if exit_node != null:
		g.node = exit_node.id
		g.from_node = exit_node.id
		if pos == Vector3.ZERO:
			pos = exit_node.center()
	g.seg_a = pos
	g.seg_b = pos
	g.seg_t0 = now
	g.seg_t1 = now
	if g.inside:
		_crowd_set(park, g)
	if exit_node != null and pos != exit_node.center():
		_walk_to(g, exit_node.center(), now)
	_schedule(g, maxi(now + 1, g.seg_t1))


## The line in front of the guest moved up, or the ride or stall closed.
func queue_moved(park: Park, guest_id: int, place: Vector3) -> void:
	var g: Guest = by_id.get(guest_id)
	if g == null or (g.state != Guest.State.QUEUING and g.state != Guest.State.USING):
		return
	_walk_to(g, place, park.clock.tick)


func queue_dismissed(park: Park, guest_id: int) -> void:
	var g: Guest = by_id.get(guest_id)
	if g == null:
		return
	var now: int = park.clock.tick
	if g.state == Guest.State.QUEUING:
		think(park, g, "T12", g.goal_id)
		_note_refusal(g, Guest.Goal.RIDE, g.goal_id, now, false)
		_back_to_node(park, g, now)
	elif g.state == Guest.State.USING:
		_note_refusal(g, Guest.Goal.STALL, g.goal_id, now, false)
		_hold(g, now)
	else:
		return
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	_decide(park, g, now)


## The stall has served the guest. The guest pays here and takes the item.
func served(park: Park, guest_id: int, stall: Stall) -> void:
	var g: Guest = by_id.get(guest_id)
	if g == null or stall == null or stall.def == null or g.state != Guest.State.USING or g.goal_id != stall.id:
		return
	var now: int = park.clock.tick
	var def: StallDef = stall.def
	var price: int = _stall_price_for(g, stall) if def.kind != "restroom" or _money_off else stall.price
	# A child's adult pays for it (7.18).
	var p: Guest = _payer(g)
	if def.kind == "restroom":
		g.restroom = 0
		var fair_fee: int = maxi(0, park.stalls.fair_price(park, stall))
		if price > 0 and p.cash >= price:
			_pay(park, p, "L15", price, stall.id)
			if price * 100 > fair_fee * p.price_tolerance:
				think(park, g, "T67", stall.id)
	elif def.service_kind() == "first_aid":
		# 11.6: free, nausea back to 0.
		g.nausea = 0
		think(park, g, "T66", 0)
	elif def.service_kind() == "cash":
		if g.atm_uses < ATM_USES:
			g.atm_uses += 1
			g.cash += park.rng.stream(RngStreams.GUESTS).randi_range(ATM_MIN / 100, ATM_MAX / 100) * 100
	elif p.cash >= price:
		var category: String = "L12"
		if def.kind == "drink":
			category = "L13"
		elif def.kind == "shop":
			category = "L14"
		# The stall store books the stock cost for the sale (DESIGN 11.2).
		_pay(park, p, category, price, stall.id)
		if g.voucher != "" and Marketing.voucher_item(g.voucher) == def.id:
			# A zero entry so voucher uses can be counted (14.3).
			park.finance.add(park, category, 0, Marketing.voucher_source(g.voucher))
			g.voucher = ""
		var fair: int = park.stalls.fair_price(park, stall)
		if fair > 0 and price * 100 <= fair * 60:
			think(park, g, "T31", stall.id)
		if def.kind == "shop":
			if not g.items.has(def.id):
				g.items.append(def.id)
			g.happiness = mini(NEED_MAX, g.happiness + 30 * K)
			think(park, g, "T33", stall.id)
		else:
			# A roll only for the special, so other parks draw as before (F22).
			if park.stalls.is_special(stall) and park.rng.stream(RngStreams.GUESTS).randi_range(0, 99) < StallStore.SPECIAL_THOUGHT_PERCENT:
				think(park, g, "T72", stall.id)
			g.holding = def.id
			g.recipe = "" if stall.recipe == StallRecipes.STANDARD else stall.recipe
			g.eat_end_tick = now + 20 * SECOND
			g.ate_hungry = g.hunger >= 500 * K
			g.last_item = def.id
			g.food_stall = stall.id
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	_hold(g, now)
	if g.leave_reason != "":
		_start_leaving(park, g, now)
	elif not _sit_to_eat(park, g, now):
		_decide(park, g, now)


## Who pays for the guest: a child in a group is paid for by an adult of its
## group (7.18). Anyone else pays for itself. Pure.
func _payer(g: Guest) -> Guest:
	if g.group_id == 0 or g.age_band != GuestGroups.AGE_CHILD:
		return g
	return groups.payer(self, g)


## A guest's group for the screens (GuestGroups.info): "others", "waiting",
## "waiting_for", "kind" and "leader". Empty for a guest alone. Pure.
func group_info(guest_id: int) -> Dictionary:
	return groups.info(self, guest_id)


## How many guests at the front of a line came together, one after another
## (7.18). 1 for a guest alone, 0 for an empty line. Pure.
func group_run(line: PackedInt32Array, from: int = 0) -> int:
	if from >= line.size():
		return 0
	if groups.members.is_empty():
		return 1
	return groups.run_at_front(self, line, from)


## Guest.passed_over for a group too big for any vehicle: never a vehicle stop,
## so it never waits.
const SPLIT_MARK: int = 1


## The group of run guests at the front of a line is too big for any vehicle
## of the ride: each member boards as seats allow (7.18).
func mark_split(line: PackedInt32Array, run: int) -> void:
	for i: int in mini(run, line.size()):
		var m: Guest = by_id.get(line[i])
		if m != null:
			m.passed_over = SPLIT_MARK


## Called by a ride for the group of run guests at the front of a line when a
## vehicle has too few free seats for them (7.18). True when they let this
## vehicle stop (visit names it) go: the first one they meet, which is
## marked on them, saved. False once a later vehicle comes: they then board
## as seats allow.
func passed_over(front_id: int, visit: int, run: int, line: PackedInt32Array) -> bool:
	var front: Guest = by_id.get(front_id)
	if front == null:
		return false
	if front.passed_over == 0:
		for i: int in mini(run, line.size()):
			var m: Guest = by_id.get(line[i])
			if m != null:
				m.passed_over = visit
		return true
	return front.passed_over == visit


func _pay(park: Park, g: Guest, category: String, cents: int, source: int) -> void:
	if cents <= 0:
		return
	g.cash -= cents
	g.spent += cents
	park.finance.add(park, category, cents, source)


## Finishing food or drink (DESIGN 7.5, 7.6, 11.4).
func _finish_food(park: Park, g: Guest) -> void:
	var def: StallDef = park.defs.stall(g.holding)
	g.holding = ""
	if def == null:
		return
	if g.nausea >= 400 * K:
		g.nausea += 100 * K
	# The recipe changes the numbers (FEATURES F9); "" is the house recipe.
	var recipe: String = g.recipe
	g.hunger += StallRecipes.hunger(def, recipe) * K
	g.thirst += StallRecipes.thirst(def, recipe) * K
	g.restroom += def.restroom * K
	g.energy += def.energy * K
	g.happiness += (def.happiness + StallRecipes.finish_joy(recipe)) * K
	g.nausea += StallRecipes.finish_nausea(recipe) * K
	# A hot drink on a cold day (7.6).
	if def.kind == "drink" and def.weather == "hot" and park.weather.temperature <= 10:
		g.happiness += 20 * K
	_clamp_needs(g)
	if g.ate_hungry and def.kind == "food":
		think(park, g, "T32", g.food_stall)
	if def.container != "" and def.container != "none":
		g.container = true
		g.container_s = 0
	else:
		g.recipe = ""


func _clamp_needs(g: Guest) -> void:
	g.hunger = clampi(g.hunger, 0, NEED_MAX)
	g.thirst = clampi(g.thirst, 0, NEED_MAX)
	g.restroom = clampi(g.restroom, 0, NEED_MAX)
	g.nausea = clampi(g.nausea, 0, NEED_MAX)
	g.energy = clampi(g.energy, 0, NEED_MAX)
	g.happiness = clampi(g.happiness, 0, NEED_MAX)


# ---------------------------------------------------------------- the second update


## The once per second update (DESIGN 7.5 to 7.17). This runs 100 times a
## tick at 2,000 guests, so the common path is kept short: cheap compares
## first, calls only when something applies.
func _second(park: Park, g: Guest, now: int) -> void:
	if not g.inside:
		return
	if _t_at != park.clock.tick:
		_tick_reads(park)
	var state: Guest.State = g.state
	var walking: bool = state == Guest.State.WANDERING or state == Guest.State.WALKING or state == Guest.State.LEAVING
	var sitting: bool = state == Guest.State.SITTING
	# Needs (DESIGN 7.5), with the thoughts for crossing a level.
	var hunger: int = g.hunger + 800 * BEAT
	if hunger > NEED_MAX:
		hunger = NEED_MAX
	if g.hunger < 700000 and hunger >= 700000:
		think(park, g, "T17", 0)
	if g.hunger < 900000 and hunger >= 900000:
		think(park, g, "T18", 0)
	g.hunger = hunger
	var rise: int = _t_thirst
	# A mister over the queue (F10) or a parasol over the table (F23) on a
	# hot day. The cheap checks come first.
	if state == Guest.State.QUEUING and park.services.has_misters() and _misted(park, g, _standing_tile(park, g)):
		rise = rise * MISTER_THIRST / 1000
	elif sitting and _t_temp >= PARASOL_C and _parasol_seat(park, g):
		rise = rise * PARASOL_THIRST_PERCENT / 100
	var thirst: int = g.thirst + rise * BEAT
	if thirst > NEED_MAX:
		thirst = NEED_MAX
	if g.thirst < 700000 and thirst >= 700000:
		think(park, g, "T19", 0)
	if g.thirst < 900000 and thirst >= 900000:
		think(park, g, "T20", 0)
	g.thirst = thirst
	var restroom: int = g.restroom + 300 * BEAT
	if restroom > NEED_MAX:
		restroom = NEED_MAX
	if g.restroom < 750000 and restroom >= 750000:
		think(park, g, "T21", 0)
	g.restroom = restroom
	var energy: int = g.energy
	if walking:
		energy -= (520 if _t_temp >= 32 else 400) * BEAT
	elif state == Guest.State.QUEUING:
		energy -= 200 * BEAT
	elif sitting:
		energy += 4000 * BEAT
	energy = clampi(energy, 0, NEED_MAX)
	if g.energy > 300000 and energy <= 300000:
		think(park, g, "T23", 0)
	g.energy = energy
	var nausea: int = g.nausea - (2000 if sitting else 600) * BEAT
	if nausea < 0:
		nausea = 0
	g.nausea = nausea
	if nausea >= 600000:
		think(park, g, "T25", 0)
	# Food in hand and empty containers (7.12, 7.13).
	if g.holding != "" and now >= g.eat_end_tick:
		_finish_food(park, g)
	if g.container:
		_use_bin(park, g)
	# Happiness (7.6), the surroundings and the chance thoughts, BEAT seconds
	# at a time like the needs above.
	var waited: int = 0
	var patience: int = g.patience_s
	if state == Guest.State.QUEUING:
		waited = (now - g.queue_start_tick) / SECOND
		# Patience only grows (queue_patience), so a wait within the guest's
		# own patience is within it either way.
		if waited > g.patience_s:
			patience = queue_patience(park, g)
	var litter: int = 0
	var vomit: int = 0
	var broken: int = 0
	var crowd: int = 0
	var dark: bool = false
	var soaked: bool = false
	var rng: RandomNumberGenerator = _t_rng
	var change: int = 0
	if g.hunger >= 700000 and g.holding == "":
		change -= 1000 if g.hunger >= 900000 else 500
	if g.thirst >= 700000:
		change -= 1000 if g.thirst >= 900000 else 500
	if g.restroom >= 750000:
		change -= 1500 if g.restroom >= 900000 else 500
	if g.energy <= 200000:
		change -= 500
	if g.nausea >= 600000:
		change -= 500
	if waited > patience:
		change -= 500
	var w: World = park.world
	var outside: bool = walking or sitting or state == Guest.State.QUEUING
	# The node's tile, and where the guest stands (its place in a line while
	# queuing), worked out once. The window counters are read straight from
	# the world's arrays.
	var n: PathNode = w.paths.nodes.get(g.node)
	var tile: Vector2i = n.tile if n != null else Vector2i(floori(g.seg_b.x / World.TILE), floori(g.seg_b.z / World.TILE))
	var stand: Vector2i = tile
	var stand_node: int = g.node
	if state == Guest.State.QUEUING:
		stand = Vector2i(floori(g.seg_b.x / World.TILE), floori(g.seg_b.z / World.TILE))
		var piece: PathNode = _queue_piece_under(park, g)
		if piece != null:
			stand_node = piece.id
	if outside:
		if n != null:
			var ni: int = tile.y * w.width + tile.x
			litter = w._litter_win[ni]
			if litter < 3:
				vomit = w._vomit_win[ni]
			if not w._broken_keys.is_empty():
				broken = w._broken_win[ni]
		if litter >= 3 or vomit > 0:
			change -= 300
		if broken > 0:
			change -= 200
		if g.crowd_tile >= 0:
			crowd = _crowd[g.crowd_tile]
			if crowd >= CROWD_AT:
				change -= 200
	# Weather on guests outdoors (16.4): a path in a tunnel or under a roof
	# is covered. Rain soaks a guest without an umbrella; one with an
	# umbrella opens it when the rain finds it (T41).
	var cover: PackedByteArray = park.services._covered
	var covered: int = cover[stand_node] if stand_node > 0 and stand_node < cover.size() else 0
	var outdoors: bool = outside and covered == 0
	# A guest at a parasol table is covered for rain (F23).
	if outdoors and sitting and _t_raining and _parasol_seat(park, g):
		outdoors = false
	if not _t_raining:
		g.umbrella_open = false
	elif outdoors and g.items.has(ITEM_UMBRELLA):
		if not g.umbrella_open:
			g.umbrella_open = true
			think(park, g, "T41", 0)
	elif outdoors:
		soaked = true
		change -= 600 if _t_heavy else 300
		if rng.randi_range(0, 99) < 2 * BEAT:
			think(park, g, "T40", 0)
	if outdoors and (_t_temp >= HOT_C or _t_temp <= COLD_C) and rng.randi_range(0, 99) < BEAT:
		think(park, g, "T42" if _t_temp >= HOT_C else "T43", 0)
	# Night on an unlit path (16.6, 7.6). Only with the scenario's night
	# switch.
	if _t_night and outside and park.day_night.light_count(tile) == 0:
		dark = true
		change -= DayNight.UNLIT_LOSS
	if change == 0 and g.happiness < 750000 and g.hunger < 500000 and g.thirst < 500000 and g.restroom < 500000 and g.nausea < 500000 and g.energy > 300000:
		change = 100
	# An entertainer's radius (12.5, 7.6, T48 once on entering).
	var cheer: int = 0
	if outside:
		cheer = park.staff.cheer_level(stand)
	if cheer > 0:
		change += CHEER_GAIN * StaffStore.CHEER_FACTOR[cheer - 1] / 1000
		if not g.cheered:
			think(park, g, "T48", 0)
	g.cheered = cheer > 0
	# Beautiful surroundings (7.6, 18.4, T38). Guests in a tunnel see none.
	if outside and covered != 2 and stand.x >= 0 and stand.y >= 0 and stand.x < w.width and stand.y < w.height:
		if w._scenery_win[stand.y * w.width + stand.x] >= SCENERY_GOOD:
			if g.happiness < SCENERY_BELOW:
				change += SCENERY_GAIN
			if rng.randi_range(0, 99) < 2 * BEAT:
				think(park, g, "T38", 0)
	# A working queue screen's reach while queuing (11.7, 7.6, T49 once a
	# visit for each ride).
	if state == Guest.State.QUEUING and park.services.screen_covers(stand):
		change += SCREEN_GAIN
		if not g.screened.has(g.goal_id) and g.screened.size() < MAX_SCREENED:
			g.screened.append(g.goal_id)
			think(park, g, "T49", g.goal_id)
	if change != 0:
		g.happiness = clampi(g.happiness + BEAT * change, 0, NEED_MAX)
	if g.happiness < 150000:
		g.unhappy_s += BEAT
	else:
		g.unhappy_s = 0
	if g.lost_s > 0:
		g.lost_s = maxi(0, g.lost_s - BEAT)
	# Sickness (7.14). A walking guest is sick where its step ends; one
	# standing still or sitting is sick at once.
	if g.nausea >= 700000 and (walking or sitting) and not g.sick_pending:
		if rng.randi_range(0, 2999999) < (g.nausea - 650000) * BEAT:
			if g.follow != 0:
				_sick_here(park, g)
			elif sitting or g.wake_tick < 0:
				_free_seat(g)
				_be_sick(park, g, now)
				return
			else:
				g.sick_pending = true
	# Leaving (7.17). This runs for every guest every second and most have no
	# reason to go, so the group is asked only once one has: a child in a
	# group goes when its grown-ups go (7.18), and in a group one member reads
	# the visit length and the rain (7.17).
	var stayed: int = now - g.arrived_tick
	var cause: bool = g.unhappy_s >= 60 or g.restroom >= NEED_MAX or g.energy <= 100000 or g.cash < CASH_OUT
	if g.leave_reason == "" and (cause or stayed >= g.max_visit_s * SECOND or (soaked and _t_heavy)) \
			and (g.age_band != GuestGroups.AGE_CHILD or g.group_id == 0 or not groups.has_grown_up(self, g.group_id)):
		var visit_s: int = g.max_visit_s
		if g.group_id != 0 and stayed >= visit_s * SECOND and not groups.holds_clock(self, g):
			visit_s = g.max_visit_s * GuestGroups.VISIT_BACKSTOP
		if cause or stayed >= visit_s * SECOND:
			_check_leave(park, g, now, visit_s)
		elif soaked and _t_heavy and (g.group_id == 0 or groups.holds_clock(self, g)) and rng.randi_range(0, 999) < 2 * BEAT:
			leave(park, g, "rain", "T40")
	# A follower copies its leader and a waiting member waits (7.18): neither
	# chooses anything here.
	if g.group_id != 0 and (g.follow != 0 or g.group_wait == GuestGroups.WAITING):
		groups.second(self, park, g, now)
		if walking and g.follow != 0:
			_walk_thoughts(park, g, now, litter, vomit, broken, crowd, dark, rng)
		return
	state = g.state
	# Fireworks (19.4): near a show, a walking guest stops and watches.
	if (g.watch_until >= 0 or _t_show) and _watching(park, g, now):
		return
	# Stranded (7.15): checked again after a path edit, while it is, and every
	# STRANDED_RECHECK_S seconds in case a guest got shut in some other way
	# (a park saved before exits were checked).
	if state == Guest.State.WANDERING or state == Guest.State.WALKING or state == Guest.State.LEAVING or state == Guest.State.SITTING:
		if g.path_version != park.world.paths.version or g.stranded_s > 0 or (now / UPDATE_TICKS + g.id) % (STRANDED_RECHECK_S / BEAT) == 0:
			_check_stranded(park, g, now)
			state = g.state
	match state:
		Guest.State.WANDERING:
			if now >= g.decide_tick:
				_decide(park, g, now)
			else:
				_seek_roll(park, g, now, rng)
		Guest.State.WALKING:
			if now >= g.decide_tick or now - g.goal_tick > (12 * g.goal_dist + 60) * SECOND:
				_walking_checks(park, g, now)
			elif g.goal == Guest.Goal.RIDE:
				_seek_roll(park, g, now, rng)
		Guest.State.QUEUING:
			if waited > patience:
				_queue_checks(park, g, now, waited)
			elif park.rides.ride(g.goal_id) == null:
				_queue_checks(park, g, now, waited)
		Guest.State.SITTING:
			# Rested, unless it still eats at a table (F23).
			if g.energy >= 900000 and g.nausea < 600000 and not _family_eating(park, g):
				_stand_up(park, g, now)
			elif g.goal == Guest.Goal.BENCH and park.world.item_broken(g.goal_id / 4, g.goal_id % 4):
				# The bench was broken under it (DESIGN 7.16: it does nothing).
				_stand_up(park, g, now)
		Guest.State.USING:
			if now - g.state_tick > USING_LIMIT:
				var stall: Stall = park.stalls.stall(g.goal_id)
				if stall != null:
					park.stalls.leave(park, stall, g.id)
				# Waited too long in its line.
				_refuse(park, g, now, true)
		Guest.State.RIDING:
			if now - g.state_tick > RIDING_LIMIT or park.rides.ride(g.goal_id) == null:
				_riding_watchdog(park, g, now)
	if g.want_need != 0 and now - g.want_since >= 60 * SECOND:
		_want_thought(park, g)
	# An unhappy guest in a line may break the queue screen on its tile.
	if _t_vandal and g.state == Guest.State.QUEUING and g.happiness < VANDAL_BELOW:
		_vandalism(park, g, BEAT)
	if not walking:
		return
	_walk_thoughts(park, g, now, litter, vomit, broken, crowd, dark, rng)


## True on the tick of guest g's update (every UPDATE_TICKS ticks). Pure.
static func on_beat(g: Guest, now: int) -> bool:
	return now % UPDATE_TICKS == g.id % UPDATE_TICKS


## Chance thoughts about the surroundings (7.13, T47, 7.8, T58, T59) for a
## walking guest, from the counters its update read. Runs every BEAT
## seconds, so each chance counts BEAT times.
func _walk_thoughts(park: Park, g: Guest, now: int, litter: int, vomit: int, broken: int, crowd: int, dark: bool, rng: RandomNumberGenerator) -> void:
	if litter >= 3 or vomit > 0:
		if rng.randi_range(0, 99) < 2 * BEAT:
			think(park, g, "T34" if litter >= 3 else "T35", 0)
	elif not _full_bin_keys.is_empty() and _overflowing_near(park, g):
		if rng.randi_range(0, 99) < 2 * BEAT:
			think(park, g, "T36", 0)
	if broken > 0 and rng.randi_range(0, 99) < 2 * BEAT:
		think(park, g, "T37", _broken_subject(park, g))
	if crowd >= CROWD_AT and rng.randi_range(0, 99) < BEAT:
		think(park, g, "T47", 0)
	if dark and rng.randi_range(0, 99) < DayNight.T39_PERCENT * BEAT:
		think(park, g, "T39", 0)
	if g.crowd_tile >= 0 and _entrance_near[g.crowd_tile] != 0:
		_passing_rides(park, g, BEAT)
	# The 300th second in the park or the next, whichever an update falls on.
	var in_park: int = (now - g.arrived_tick) / SECOND
	if in_park == 300 or in_park == 301:
		_variety_thought(park, g)
	if _t_vandal and g.happiness < VANDAL_BELOW and (g.state == Guest.State.WANDERING or g.state == Guest.State.WALKING):
		_vandalism(park, g, BEAT)


## DESIGN 7.16: an unhappy guest may break one working path item on its
## piece, chosen uniformly, unless a security guard covers the tile. A
## walking guest breaks things on a path piece, a queuing one the queue screen
## on its queue piece; handymen repair both (12.2).
func _vandalism(park: Park, g: Guest, times: int = 1) -> void:
	var n: PathNode = park.world.paths.node(g.node)
	if g.state == Guest.State.QUEUING:
		n = _queue_piece_under(park, g)
	if n == null or n.kind == PathNode.KIND_ROAD:
		return
	var count: int = 0
	for edge: int in 4:
		if n.items[edge] != "" and n.item_broken[edge] == 0:
			count += 1
	if count == 0 or park.staff.deterred(n.tile):
		return
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.GUESTS)
	if rng.randi_range(0, 999) >= VANDAL_PER_MILLE * times:
		return
	var pick: int = rng.randi_range(0, count - 1)
	for edge: int in 4:
		if n.items[edge] == "" or n.item_broken[edge] != 0:
			continue
		if pick > 0:
			pick -= 1
			continue
		var version_before: int = park.world.items_version
		park.world.break_item(n.id, edge)
		park.day_night.item_switched(park, n, edge, version_before)
		park.services.item_switched(park, n, edge, version_before)
		# New work for a handyman (StaffMember.quiet).
		dirt_made += 1
		park.events.push("world.item_broken", {"node": n.id, "edge": edge, "def": n.items[edge], "guest": g.id})
		return


## The T37 subject: the role code (ITEM_ROLES, from 1) of the lowest broken
## item within 2 tiles.
func _broken_subject(park: Park, g: Guest) -> int:
	var key: int = park.world.first_broken_near(g.node)
	if key < 0:
		return 0
	var n: PathNode = park.world.paths.node(key / 4)
	return ITEM_ROLES.find(_item_role(park, n.items[key % 4])) + 1


## A ride that was demolished under a rider, or held it far too long.
func _riding_watchdog(park: Park, g: Guest, now: int) -> void:
	var ride: Ride = park.rides.ride(g.goal_id)
	g.state = Guest.State.WANDERING
	g.goal = Guest.Goal.NONE
	if ride != null:
		# Off the seat first, so the ride never holds a guest that walked away.
		park.rides.drop_rider(ride, g.id)
		_put_at_exit(park, g, ride, now)
	elif not _recover(park, g, now):
		_place_at_gate(park, g, now)
	if g.leave_reason != "":
		_start_leaving(park, g, now)
	else:
		_decide(park, g, now)


func _check_leave(park: Park, g: Guest, now: int, visit_s: int = -1) -> void:
	if visit_s < 0:
		visit_s = g.max_visit_s
	if g.unhappy_s >= 60 and g.group_id != 0 and groups.keeps_unhappy(self, g):
		# The group is content: one unhappy member does not send it home (7.17).
		g.unhappy_s = 0
	if g.unhappy_s >= 60:
		leave(park, g, "unhappy", "T55")
	elif g.restroom >= NEED_MAX:
		leave(park, g, "restroom", "T57")
	elif g.energy <= 100 * K:
		leave(park, g, "tired", "T24")
	elif g.cash < CASH_OUT:
		# 7.17: out of cash only with no uses left or no cash machine it knows.
		if g.atm_uses < ATM_USES and _heading_to_cash(park, g):
			return
		if g.atm_uses < ATM_USES and (g.state == Guest.State.WANDERING or g.state == Guest.State.WALKING) and _choose_stall(park, g, "", now, "cash"):
			return
		leave(park, g, "cash", "T50")
	elif now - g.arrived_tick >= visit_s * SECOND:
		leave(park, g, "visit", "T54" if g.happiness >= 600 * K else "T55")


## True while the guest walks to, waits at or uses a cash machine. Pure.
func _heading_to_cash(park: Park, g: Guest) -> bool:
	if g.goal != Guest.Goal.STALL:
		return false
	var stall: Stall = park.stalls.stall(g.goal_id)
	return stall != null and stall.def != null and stall.def.service_kind() == "cash"


func _walking_checks(park: Park, g: Guest, now: int) -> void:
	# The ride or stall it walks to was demolished: it chooses again.
	if (g.goal == Guest.Goal.RIDE and park.rides.ride(g.goal_id) == null) or (g.goal == Guest.Goal.STALL and park.stalls.stall(g.goal_id) == null):
		_refuse(park, g, now)
		return
	var limit: int = (3 * g.goal_dist * 4 + 60) * SECOND
	if now - g.goal_tick > limit:
		think(park, g, "T45" if g.goal == Guest.Goal.RIDE else "T44", g.goal_id if g.goal == Guest.Goal.RIDE else 0)
		g.happiness = maxi(0, g.happiness - 40 * K)
		g.lost_s = 60
		g.state = Guest.State.WANDERING
		g.goal = Guest.Goal.NONE
		g.route = PackedInt32Array()
		g.decide_tick = now + 30 * SECOND
		return
	if now >= g.decide_tick:
		g.decide_tick = now + 10 * SECOND
		var urgent: int = _urgent_need(g) if g.group_id == 0 else groups.urgent(self, g)
		if urgent != 0 and not _goal_fixes(park, g, urgent):
			_decide(park, g, now)


func _goal_fixes(park: Park, g: Guest, need: int) -> bool:
	if g.goal == Guest.Goal.BENCH:
		return need == NEED_ENERGY or need == NEED_NAUSEA
	if g.goal == Guest.Goal.FOUNTAIN:
		return need == NEED_THIRST
	if g.goal != Guest.Goal.STALL:
		return false
	var stall: Stall = park.stalls.stall(g.goal_id)
	if stall == null or stall.def == null:
		return false
	match need:
		NEED_RESTROOM:
			return stall.def.kind == "restroom"
		NEED_THIRST:
			return stall.def.kind == "drink"
		NEED_HUNGER:
			return stall.def.kind == "food"
	return false


## Patience in a queue (7.9): times 1.4 under a working queue screen's reach,
## times 1.3 inside an entertainer's radius, times 1.1 in the line of a ride
## with music, times 1.2 under a working mister's reach at MISTER_HEAT_C or
## more (FEATURES F10), capped at times 1.8. Pure.
func queue_patience(park: Park, g: Guest) -> int:
	var factor: int = 1000
	var tile: Vector2i = _standing_tile(park, g)
	if g.state == Guest.State.QUEUING and park.services.screen_covers(tile):
		factor = factor * SCREEN_PATIENCE / 1000
	if _misted(park, g, tile):
		factor = factor * MISTER_PATIENCE / 1000
	if park.staff.cheer_level(tile) > 0:
		factor = factor * CHEER_PATIENCE / 1000
	# A tune at the ride (FEATURES F3): times 1.1, inside the cap.
	if g.state == Guest.State.QUEUING:
		var queued: Ride = park.rides.ride(g.goal_id)
		if queued != null and queued.music >= 0:
			factor = factor * RideStore.MUSIC_PATIENCE / 1000
	return g.patience_s * mini(factor, PATIENCE_CAP) / 1000


## True when a queuing guest stands in a working mister's reach on a day of
## MISTER_HEAT_C or more (FEATURES F10). Pure.
func _misted(park: Park, g: Guest, tile: Vector2i) -> bool:
	return g.state == Guest.State.QUEUING and park.weather.temperature >= MISTER_HEAT_C and park.services.mister_covers(tile)


func _queue_checks(park: Park, g: Guest, now: int, waited: int) -> void:
	var ride: Ride = park.rides.ride(g.goal_id)
	if ride == null:
		g.state = Guest.State.WANDERING
		if not _recover(park, g, now):
			_place_at_gate(park, g, now)
		_decide(park, g, now)
		return
	# T13 for a breakdown comes from the ride store when the ride breaks.
	var patience: int = queue_patience(park, g)
	if waited > patience and not g.queue_warned:
		g.queue_warned = true
		think(park, g, "T11", ride.id)
	if waited * 2 > patience * 3:
		park.rides.leave_queue(park, ride, g.id)
		think(park, g, "T10", ride.id)
		g.happiness = maxi(0, g.happiness - 60 * K)
		# A line that stood still because the ride broke down is not held
		# against the ride once it runs again.
		_note_refusal(g, Guest.Goal.RIDE, ride.id, now, ride.state == Ride.State.OPEN)
		g.state = Guest.State.WANDERING
		g.goal = Guest.Goal.NONE
		_back_to_node(park, g, now)
		_decide(park, g, now)


func _want_thought(park: Park, g: Guest) -> void:
	match g.want_need:
		NEED_RESTROOM:
			if g.restroom >= 750 * K:
				think(park, g, "T22", 0)
		NEED_THIRST:
			think(park, g, "T29", 0)
		NEED_HUNGER:
			think(park, g, "T28", 0)
		NEED_ENERGY:
			if g.energy <= 150 * K:
				think(park, g, "T27", 0)
	if not _at_seek_level(g, g.want_need):
		g.want_need = 0


## T04 to T06: rides this guest would skip, near where it stands (DESIGN 7.8).
func _passing_rides(park: Park, g: Guest, times: int = 1) -> void:
	var near: PackedInt32Array = _entrances.get(g.crowd_tile, PackedInt32Array())
	if near.is_empty():
		return
	var rng: RandomNumberGenerator = null
	var limit: int = NAUSEA_LIMIT[clampi(g.nausea_class, 0, 3)]
	var rides_list: Dictionary[int, Ride] = park.rides.by_id
	for ride_id: int in near:
		var ride: Ride = rides_list.get(ride_id)
		if ride == null or ride.intensity < 0:
			continue
		# T14 (9.12): passing a ride it will not choose after a crash.
		if ride.last_crash_tick >= 0 and RideStore.crash_fear(ride, g.arrived_tick):
			if rng == null:
				rng = park.rng.stream(RngStreams.GUESTS)
			if rng.randi_range(0, 99) < 5 * times:
				think(park, g, "T14", ride_id)
			continue
		if ride.intensity > g.intensity_high and not g.seen_skips.has(ride_id * 2):
			if rng == null:
				rng = park.rng.stream(RngStreams.GUESTS)
			if rng.randi_range(0, 99) < 5 * times:
				g.seen_skips.append(ride_id * 2)
				think(park, g, "T05" if ride.intensity > 990 else "T04", ride_id)
		elif ride.nausea > limit and not g.seen_skips.has(ride_id * 2 + 1):
			if rng == null:
				rng = park.rng.stream(RngStreams.GUESTS)
			if rng.randi_range(0, 99) < 5 * times:
				g.seen_skips.append(ride_id * 2 + 1)
				think(park, g, "T06", ride_id)


## T58 and T59, once per visit at 300 s in the park.
func _variety_thought(park: Park, g: Guest) -> void:
	if g.thrill_class >= 2:
		for ride_id: int in park.rides.ids:
			var ride: Ride = park.rides.ride(ride_id)
			if ride.state == Ride.State.OPEN and ride.intensity >= 600:
				return
		think(park, g, "T58", 0)
	elif g.thrill_class == 0:
		var gentle: int = 0
		for ride_id: int in park.rides.ids:
			var ride: Ride = park.rides.ride(ride_id)
			if ride.state == Ride.State.OPEN and ride.intensity >= 0 and ride.intensity <= 400:
				gentle += 1
		if gentle < 2:
			think(park, g, "T59", 0)


## DESIGN 7.15 stranded: no route to the entrance for 60 s.
func _check_stranded(park: Park, g: Guest, now: int) -> void:
	var paths: PathGraph = park.world.paths
	var gate: int = park.world.gate_node
	if gate == 0:
		return
	var reachable: bool = true
	if paths.node(g.node) == null:
		if g.state == Guest.State.SITTING:
			_free_seat(g)
			g.state = Guest.State.WANDERING
		if _recover(park, g, now):
			return
		reachable = false
	else:
		var d: int = paths.distance(g.node, gate)
		if d == PathGraph.UNKNOWN:
			paths.request(gate)
			return
		reachable = d != PathGraph.UNREACHABLE
	if reachable:
		g.stranded_s = 0
		# Trusted until the next path edit, once the field is up to date.
		if not paths.is_pending(gate):
			g.path_version = paths.version
		return
	g.stranded_s += BEAT
	if g.stranded_s < 60:
		return
	g.stranded_s = 0
	if g.state == Guest.State.SITTING:
		_free_seat(g)
	think(park, g, "T46", 0)
	g.happiness = maxi(0, g.happiness - 50 * K)
	_place_at_gate(park, g, now)
	if g.leave_reason != "":
		_start_leaving(park, g, now)
	else:
		g.state = Guest.State.WANDERING
		_decide(park, g, now)


func _place_at_gate(park: Park, g: Guest, now: int) -> void:
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	if gate != null:
		_place_at(park, g, gate, now)
	else:
		_hold(g, now)
		_schedule(g, now + SECOND)


func _be_sick(park: Park, g: Guest, now: int) -> void:
	g.sick_pending = false
	_hold(g, now)
	g.state = Guest.State.SICK
	g.state_tick = now
	_sick_here(park, g)
	_schedule(g, now + 3 * SECOND)


## The sickness itself, where the guest is. A group's follower is sick in its
## stride and keeps walking with its group.
func _sick_here(park: Park, g: Guest) -> void:
	park.world.add_vomit(g.node, 1)
	dirt_made += 1
	g.nausea = maxi(0, g.nausea - 400 * K)
	g.happiness = maxi(0, g.happiness - 80 * K)
	if g.last_ride != 0:
		think(park, g, "T26", g.last_ride)
	park.events.push("guest.sick", {"guest": g.id, "node": g.node})


func _after_sick(park: Park, g: Guest, now: int) -> void:
	if g.leave_reason != "":
		g.state = Guest.State.LEAVING
		_start_leaving(park, g, now)
		return
	g.state = Guest.State.WANDERING
	_decide(park, g, now)


# ---------------------------------------------------------------- litter


## The lowest bin within 3 tiles that is not full takes the container
## (DESIGN 7.13). The world keeps the bins near each tile and each bin's fill.
func _use_bin(park: Park, g: Guest) -> void:
	if g.state == Guest.State.SITTING and _table_seat(park, g) != null:
		_bin_at_table(g)
		return
	var paths: PathGraph = park.world.paths
	for key: int in park.world.bins_near(g.node):
		var bin_node: PathNode = paths.node(key / 4)
		if bin_node != null and bin_node.item_fill[key % 4] < BIN_SIZE:
			bin_node.item_fill[key % 4] += 1
			# Only a bin that just went over half full is new work.
			if bin_node.item_fill[key % 4] == BIN_SIZE / 2 + 1:
				dirt_made += 1
			if bin_node.item_fill[key % 4] >= BIN_SIZE and not _full_bin_keys.has(key):
				_full_bin_keys.append(key)
			g.container = false
			g.container_s = 0
			g.recipe = ""
			return
	g.container_s += BEAT
	var here: PathNode = paths.node(g.node)
	if g.container_s >= BIN_LOOK_S and here != null:
		# Litter on a clean piece is new work; on a full one it spills onto
		# others, which may be clean.
		if (here.litter == 0 and here.vomit == 0) or here.litter >= PathNode.MAX_LITTER:
			dirt_made += 1
		# A big portion's container counts as 2 (FEATURES F9).
		park.world.add_litter(g.node, StallRecipes.litter(g.recipe))
		g.container = false
		g.container_s = 0
		g.recipe = ""


## How many bins are full. Pure, and right even before the next prune.
func full_bin_count(park: Park) -> int:
	var count: int = 0
	for key: int in _full_bin_keys:
		var n: PathNode = park.world.paths.node(key / 4)
		if n != null and n.items[key % 4] != "" and n.item_fill[key % 4] >= BIN_SIZE:
			count += 1
	return count


## Drops bins that were emptied or removed (with their path) since the last
## tick.
func _prune_full_bins(park: Park) -> void:
	var i: int = _full_bin_keys.size() - 1
	while i >= 0:
		var key: int = _full_bin_keys[i]
		var n: PathNode = park.world.paths.node(key / 4)
		if n == null or n.items[key % 4] == "" or n.item_fill[key % 4] < BIN_SIZE:
			_full_bin_keys.remove_at(i)
		i -= 1


## A full bin within 2 tiles (T36).
func _overflowing_near(park: Park, g: Guest) -> bool:
	var paths: PathGraph = park.world.paths
	var here: PathNode = paths.node(g.node)
	if here == null:
		return false
	for key: int in park.world.bins_near(g.node):
		var bin_node: PathNode = paths.node(key / 4)
		if bin_node == null or bin_node.item_fill[key % 4] < BIN_SIZE:
			continue
		var d: Vector2i = bin_node.tile - here.tile
		if absi(d.x) <= 2 and absi(d.y) <= 2:
			return true
	return false


# ---------------------------------------------------------------- crowding


func _crowd_set(park: Park, g: Guest) -> void:
	var n: PathNode = park.world.paths.node(g.node)
	if n == null:
		return
	_crowd_set_tile(g, n.tile)


## _crowd_set() for a guest whose node is on this tile.
func _crowd_set_tile(g: Guest, at: Vector2i) -> void:
	if _crowd_w == 0:
		return
	var tile: int = at.y * _crowd_w + at.x
	if tile == g.crowd_tile or at.x < 0 or at.y < 0 or at.x >= _crowd_w or at.y >= _crowd_h:
		return
	_crowd_clear(g)
	g.crowd_tile = tile
	_crowd_add(tile, 1)


func _crowd_clear(g: Guest) -> void:
	if g.crowd_tile >= 0:
		_crowd_add(g.crowd_tile, -1)
	g.crowd_tile = -1


## Adds to the 3 by 3 window sums around a tile (DESIGN 7.22).
func _crowd_add(tile: int, amount: int) -> void:
	if _crowd_w == 0 or tile >= _crowd_w * _crowd_h:
		return
	var tx: int = tile % _crowd_w
	var ty: int = tile / _crowd_w
	for y: int in range(maxi(0, ty - 1), mini(_crowd_h, ty + 2)):
		for x: int in range(maxi(0, tx - 1), mini(_crowd_w, tx + 2)):
			_crowd[y * _crowd_w + x] += amount


## Guests counted in the 3 by 3 tiles around a tile. Pure.
func crowd_at(tile: Vector2i) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= _crowd_w or tile.y >= _crowd_h:
		return 0
	return _crowd[tile.y * _crowd_w + tile.x]


# ---------------------------------------------------------------- caches


## Rebuilds the lookups that come from park state when that state changed.
## They are a pure function of the park, so a loaded park gets the same ones.
## The signatures are worked out again only when the world's shape, the paths
## or the ride and stall lists changed, or the stall store found its stalls'
## path pieces again: gates and stalls are world elements, and stall nodes
## change in the stall tick (after a load, or when the paths changed).
func _refresh_caches(park: Park) -> void:
	var world: World = park.world
	_money_off = not park.finance.enabled
	_tick_reads(park)
	_prune_full_bins(park)
	if world.width != _crowd_w or world.height != _crowd_h:
		_rebuild_crowd(park)
		_ride_sig = 0
		_sig_key = PackedInt64Array()
	var key: PackedInt64Array = PackedInt64Array([world.shape_version, world.paths.version, park.stalls._paths_version,
			park.rides.ids.size(), park.rides.next_id, park.stalls.ids.size(), park.stalls.next_id])
	if key == _sig_key:
		return
	_sig_key = key
	var sig: int = 17
	for ride_id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(ride_id)
		sig = sig * 31 + ride_id
		sig = sig * 31 + ride.entrance.x * 1000 + ride.entrance.y
	if sig != _ride_sig:
		_ride_sig = sig
		_rebuild_entrances(park)
	sig = 17
	for stall_id: int in park.stalls.ids:
		sig = sig * 31 + stall_id
		sig = sig * 31 + park.stalls.stall(stall_id).node
	if sig != _stall_sig:
		_stall_sig = sig
		_rebuild_stalls(park)


## The per tick reads for _second(). Pure apart from the fields it sets.
func _tick_reads(park: Park) -> void:
	_t_at = park.clock.tick
	_t_rng = park.rng.stream(RngStreams.GUESTS)
	_t_raining = park.weather.raining()
	_t_heavy = park.weather.heavy()
	_t_temp = park.weather.temperature
	_t_thirst = park.weather.thirst_factor()
	_t_night = park.day_night.is_night(park)
	_t_show = park.day_night.fireworks.run_slot != 0
	_t_vandal = park.staff.vandalism


func _rebuild_crowd(park: Park) -> void:
	_crowd_w = park.world.width
	_crowd_h = park.world.height
	_crowd = PackedInt32Array()
	_crowd.resize(_crowd_w * _crowd_h)
	_crowd.fill(0)
	for id: int in ids:
		var g: Guest = by_id[id]
		if g.crowd_tile >= _crowd_w * _crowd_h:
			g.crowd_tile = -1
		if g.crowd_tile >= 0:
			_crowd_add(g.crowd_tile, 1)


func _rebuild_entrances(park: Park) -> void:
	_entrances = {}
	_entrance_near = PackedByteArray()
	_entrance_near.resize(_crowd_w * _crowd_h)
	_entrance_near.fill(0)
	for ride_id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(ride_id)
		if ride.entrance.x < 0:
			continue
		for dy: int in range(-3, 4):
			for dx: int in range(-3, 4):
				var t: Vector2i = ride.entrance + Vector2i(dx, dy)
				if t.x < 0 or t.y < 0 or t.x >= _crowd_w or t.y >= _crowd_h:
					continue
				var index: int = t.y * _crowd_w + t.x
				var list: PackedInt32Array = _entrances.get(index, PackedInt32Array())
				list.append(ride_id)
				_entrances[index] = list
				_entrance_near[index] = 1


func _rebuild_stalls(park: Park) -> void:
	_stalls_at = {}
	for stall_id: int in park.stalls.ids:
		var node_id: int = park.stalls.stall(stall_id).node
		if node_id == 0:
			continue
		var list: PackedInt32Array = _stalls_at.get(node_id, PackedInt32Array())
		list.append(stall_id)
		_stalls_at[node_id] = list


# ---------------------------------------------------------------- thoughts


func think(park: Park, g: Guest, thought_id: String, subject: int) -> void:
	if g == null or not Thoughts.exists(thought_id):
		return
	var now: int = park.clock.tick
	var window: int = Thoughts.repeat_s(thought_id) * SECOND
	for t: Dictionary in g.thoughts:
		if t["id"] == thought_id and t["subject"] == subject and now - int(t["tick"]) < window:
			return
	g.thoughts.insert(0, {"id": thought_id, "subject": subject, "tick": now})
	if g.thoughts.size() > 5:
		g.thoughts.resize(5)
	var value: int = Thoughts.happiness(thought_id)
	if value == -1000:
		g.happiness = 0
	elif value != 0:
		g.happiness = clampi(g.happiness + value * K, 0, NEED_MAX)
	_day_bucket[thought_id] = _day_bucket.get(thought_id, 0) + 1
	var with_subject: String = "%s:%d" % [thought_id, subject]
	_day_bucket[with_subject] = _day_bucket.get(with_subject, 0) + 1
	park.events.push("guest.thought", {"guest": g.id, "id": thought_id, "subject": subject})


## The text of a thought, with the subject's name filled in. Pure.
## guest_id picks the wording (VOICE 1); 0 gives today's text.
func thought_text(park: Park, thought: Dictionary, guest_id: int = 0) -> String:
	var id: String = str(thought.get("id", ""))
	var wording: int = Thoughts.wording_for(id, guest_id, int(thought.get("tick", 0))) if guest_id != 0 else 0
	return Thoughts.text(park, id, int(thought.get("subject", 0)), wording)


## Thought counts for the park summary, most common first:
## {"id", "subject", "count", "text", "good": bool, "mood": -1, 0 or 1}.
func thought_summary(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _summary:
		var id: String = row["id"]
		var subject: int = row["subject"]
		var mood: int = Thoughts.mood(id)
		out.append({"id": id, "subject": subject, "count": row["count"], "text": Thoughts.text(park, id, subject), "good": mood > 0, "mood": mood})
	return out


## DESIGN 8.3: counts over the last 10 days, top 10, ties to the lower id.
func _rebuild_summary(_park: Park) -> void:
	var counts: Dictionary[String, int] = {}
	var best_subject: Dictionary[String, int] = {}
	var best_count: Dictionary[String, int] = {}
	var subject_counts: Dictionary[String, int] = {}
	for bucket: Dictionary in _buckets:
		var keys: Array = bucket.keys()
		keys.sort()
		for key: String in keys:
			if key.contains(":"):
				subject_counts[key] = subject_counts.get(key, 0) + int(bucket[key])
			else:
				counts[key] = counts.get(key, 0) + int(bucket[key])
	var subject_keys: Array = subject_counts.keys()
	subject_keys.sort()
	for key: String in subject_keys:
		var parts: PackedStringArray = key.split(":")
		var id: String = parts[0]
		var subject: int = parts[1].to_int()
		var count: int = subject_counts[key]
		if not best_count.has(id) or count > best_count[id] or (count == best_count[id] and subject < best_subject[id]):
			best_count[id] = count
			best_subject[id] = subject
	var ids_sorted: Array = counts.keys()
	ids_sorted.sort()
	var rows: Array[Dictionary] = []
	for id: String in ids_sorted:
		rows.append({"id": id, "subject": best_subject.get(id, 0), "count": counts[id]})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["count"] != b["count"]:
			return a["count"] > b["count"]
		return a["id"] < b["id"])
	if rows.size() > 10:
		rows.resize(10)
	_summary = rows


# ---------------------------------------------------------------- read helpers


## Park wide numbers for the guest panel (DESIGN 7.20). Pure.
func stats(park: Park) -> Dictionary:
	var count: int = 0
	var happy: int = 0
	var cash: int = 0
	var time_in: int = 0
	var lost: int = 0
	for id: int in ids:
		var g: Guest = by_id[id]
		if not g.inside:
			continue
		count += 1
		happy += g.happiness / K
		cash += g.cash
		time_in += park.clock.tick - g.arrived_tick
		if g.lost_s > 0:
			lost += 1
	return {
		"in_park": in_park,
		"arrivals_today": arrivals_today,
		"turned_away_today": turned_away_today,
		"left_today": left_today.duplicate(),
		"avg_happiness": happy / count if count > 0 else 0,
		"avg_cash": cash / count if count > 0 else 0,
		"avg_time_s": time_in / count / SECOND if count > 0 else 0,
		"lost": lost,
	}


# ---------------------------------------------------------------- save


## with_guests false leaves out the "guests" list, for a save that copies the
## guests over several frames (GuestSnapshot). Pure.
func to_dict(with_guests: bool = true) -> Dictionary:
	var wheel_ticks: Array = _wheel.keys()
	wheel_ticks.sort()
	var wheel_out: Array = []
	for t: int in wheel_ticks:
		var list: Array = []
		var seen: Dictionary[int, bool] = {}
		for id: int in _wheel[t]:
			var g: Guest = by_id.get(id)
			if g != null and g.wake_tick == t and not seen.has(id):
				seen[id] = true
				list.append(id)
		if not list.is_empty():
			wheel_out.append([t, list])
	var buckets_out: Array = []
	for bucket: Dictionary in _buckets:
		buckets_out.append(_sorted_counts(bucket))
	var out: Dictionary = {
		"version": SAVE_VERSION,
		"next_id": next_id,
		"in_park": in_park,
		"arrivals_this_month": arrivals_this_month,
		"turned_away_this_month": turned_away_this_month,
		"arrivals_today": arrivals_today,
		"turned_away_today": turned_away_today,
		"left_today": _sorted_counts(left_today),
		"arrivals_last_month": arrivals_last_month,
		"turned_away_last_month": turned_away_last_month,
		"arrival_rate": arrival_rate,
		"arrival_acc": arrival_acc,
		"wheel": wheel_out,
		"day_bucket": _sorted_counts(_day_bucket),
		"buckets": buckets_out,
	}
	if with_guests:
		var guests_out: Array = []
		for id: int in ids:
			guests_out.append(_guest_out(by_id[id]))
		out["guests"] = guests_out
	# Only while a group is apart, so parks without groups save as before.
	if not groups.meet.is_empty():
		out["group_meet"] = groups.meet_out()
	# Only while a fountain is in use (F25), for the same reason.
	if not _fountain_use.is_empty():
		var keys: Array = _fountain_use.keys()
		keys.sort()
		var uses: Array = []
		for key: int in keys:
			uses.append([key, _fountain_use[key].x, _fountain_use[key].y])
		out["fountain_use"] = uses
	return out


func _sorted_counts(source: Dictionary) -> Dictionary:
	var keys: Array = source.keys()
	keys.sort()
	var out: Dictionary = {}
	for key: String in keys:
		out[key] = source[key]
	return out


## A guest record for the save. keep_all writes every field, defaults too,
## for tests.
func _guest_out(g: Guest, keep_all: bool = false) -> Dictionary:
	var ridden_keys: Array = g.rides_ridden.keys()
	ridden_keys.sort()
	var ridden: Array = []
	for key: int in ridden_keys:
		ridden.append([key, g.rides_ridden[key]])
	var impulse_keys: Array = g.impulse_ticks.keys()
	impulse_keys.sort()
	var impulses: Array = []
	for key: int in impulse_keys:
		impulses.append([key, g.impulse_ticks[key]])
	var thoughts_out: Array = []
	for t: Dictionary in g.thoughts:
		thoughts_out.append({"id": t["id"], "subject": t["subject"], "tick": t["tick"]})
	var out: Dictionary = {
		"id": g.id, "name": g.name, "state": int(g.state), "goal": int(g.goal), "goal_id": g.goal_id,
		"node": g.node, "from_node": g.from_node,
		"seg_a": CheckedRead.vec3_out(g.seg_a), "seg_b": CheckedRead.vec3_out(g.seg_b),
		"seg_t0": g.seg_t0, "seg_t1": g.seg_t1,
		"cash": g.cash, "spent": g.spent, "hunger": g.hunger, "thirst": g.thirst,
		"restroom": g.restroom, "nausea": g.nausea, "energy": g.energy, "happiness": g.happiness,
		"thrill_class": g.thrill_class, "intensity_low": g.intensity_low, "intensity_high": g.intensity_high,
		"nausea_class": g.nausea_class, "price_tolerance": g.price_tolerance, "patience_s": g.patience_s,
		"max_visit_s": g.max_visit_s, "arrived_tick": g.arrived_tick,
		"items": Array(g.items), "holding": g.holding, "rides_ridden": ridden, "thoughts": thoughts_out,
		"lost_s": g.lost_s, "stranded_s": g.stranded_s, "queue_start_tick": g.queue_start_tick,
		"atm_uses": g.atm_uses, "leave_reason": g.leave_reason, "look": g.look,
		"voucher": g.voucher, "group_id": g.group_id, "age_band": g.age_band, "vip": g.vip,
		"inside": g.inside, "wake_tick": g.wake_tick, "state_tick": g.state_tick,
		"goal_node": g.goal_node, "goal_tick": g.goal_tick, "goal_dist": g.goal_dist,
		"route": Array(g.route), "decide_tick": g.decide_tick, "eat_end_tick": g.eat_end_tick,
		"ate_hungry": g.ate_hungry, "container": g.container, "container_s": g.container_s,
		"last_item": g.last_item, "paid_last": g.paid_last, "unhappy_s": g.unhappy_s,
		"want_need": g.want_need, "want_since": g.want_since, "refused_goal": g.refused_goal,
		"refused_id": g.refused_id, "refusals": Array(g.refusals), "sick_pending": g.sick_pending, "queue_warned": g.queue_warned, "cheered": g.cheered, "screened": Array(g.screened), "umbrella_open": g.umbrella_open,
		"seen_skips": Array(g.seen_skips), "impulse_ticks": impulses, "last_ride": g.last_ride,
		"crowd_tile": g.crowd_tile, "food_stall": g.food_stall, "path_version": g.path_version,
	}
	# Only while watching a show, so parks without shows save as before.
	if g.watch_until >= 0:
		out["watch_until"] = g.watch_until
	# Only for a member of a group (7.18), so other guests save as before.
	if g.group_id != 0:
		out["follow"] = g.follow
		out["group_wait"] = g.group_wait
		out["wait_tick"] = g.wait_tick
		out["passed_over"] = g.passed_over
		if g.group_turns > 0:
			out["group_turns"] = g.group_turns
	# Only for a recipe other than the house one (FEATURES F9).
	if g.recipe != "":
		out["recipe"] = g.recipe
	if not keep_all:
		_drop_defaults(out)
	return out


## What _guest_in() gives a guest for each field the save leaves out. A
## field that holds this value is not written: the loader reads the guest
## the same, and a full park saves about a quarter smaller. The two fields
## whose missing value is another field (seg_b is seg_a, seg_t1 is seg_t0)
## are dropped only when they match it. seg_a is always written. (JSON
## writes -0.0 as 0.0, so no save ever kept the sign of a zero.)
## tests/save/test_guest_defaults.gd
## checks this table against _guest_in().
const SAVE_DEFAULTS: Dictionary = {
	"name": "Guest", "state": Guest.State.WANDERING, "goal": Guest.Goal.NONE, "goal_id": 0,
	"node": 0, "from_node": 0, "seg_t0": 0,
	"cash": 0, "spent": 0, "hunger": 0, "thirst": 0, "restroom": 0, "nausea": 0,
	"energy": NEED_MAX, "happiness": 700 * K, "thrill_class": 1, "intensity_low": 0,
	"intensity_high": 600, "nausea_class": 1, "price_tolerance": 115, "patience_s": 250,
	"max_visit_s": 1600, "arrived_tick": 0, "items": [], "holding": "", "rides_ridden": [],
	"thoughts": [], "lost_s": 0, "stranded_s": 0, "queue_start_tick": 0, "atm_uses": 0,
	"leave_reason": "", "look": 0, "voucher": "", "group_id": 0, "age_band": 2, "vip": 0,
	"inside": false, "wake_tick": -1, "state_tick": 0, "goal_node": 0, "goal_tick": 0,
	"goal_dist": 0, "route": [], "decide_tick": 0, "eat_end_tick": 0, "ate_hungry": false,
	"container": false, "container_s": 0, "last_item": "", "paid_last": 0, "unhappy_s": 0,
	"want_need": 0, "want_since": 0, "refused_goal": 0, "refused_id": 0, "refusals": [],
	"sick_pending": false, "queue_warned": false, "cheered": false, "screened": [],
	"umbrella_open": false, "seen_skips": [], "impulse_ticks": [], "last_ride": 0,
	"crowd_tile": -1, "food_stall": 0, "path_version": -1, "watch_until": -1,
	"follow": 0, "group_wait": 0, "wait_tick": 0, "passed_over": 0, "group_turns": 0,
	"recipe": "",
}
## The keys of SAVE_DEFAULTS in a fixed order.
const SAVE_DEFAULT_KEYS: PackedStringArray = [
	"name", "state", "goal", "goal_id", "node", "from_node", "seg_t0",
	"cash", "spent", "hunger", "thirst", "restroom", "nausea", "energy", "happiness",
	"thrill_class", "intensity_low", "intensity_high", "nausea_class", "price_tolerance",
	"patience_s", "max_visit_s", "arrived_tick", "items", "holding", "rides_ridden",
	"thoughts", "lost_s", "stranded_s", "queue_start_tick", "atm_uses", "leave_reason",
	"look", "voucher", "group_id", "age_band", "vip", "inside", "wake_tick", "state_tick",
	"goal_node", "goal_tick", "goal_dist", "route", "decide_tick", "eat_end_tick",
	"ate_hungry", "container", "container_s", "last_item", "paid_last", "unhappy_s",
	"want_need", "want_since", "refused_goal", "refused_id", "refusals", "sick_pending",
	"queue_warned", "cheered", "screened", "umbrella_open", "seen_skips", "impulse_ticks",
	"last_ride", "crowd_tile", "food_stall", "path_version", "watch_until", "follow",
	"group_wait", "wait_tick", "passed_over", "group_turns", "recipe",
]


## Leaves out of a guest record each field that holds the value _guest_in()
## gives a missing one.
static func _drop_defaults(out: Dictionary) -> void:
	# The pairs first, while the field they fall back to is still there.
	if out.has("seg_b") and out.has("seg_a") and out["seg_b"] == out["seg_a"]:
		out.erase("seg_b")
	if out.has("seg_t1") and out["seg_t1"] == out.get("seg_t0"):
		out.erase("seg_t1")
	for key: String in SAVE_DEFAULT_KEYS:
		if out.has(key) and typeof(out[key]) == typeof(SAVE_DEFAULTS[key]) and out[key] == SAVE_DEFAULTS[key]:
			out.erase(key)


## Restores the store from a parsed save. Bad fields fall back to safe
## values; a broken guest is dropped. False when the shape is wrong.
func from_dict(park: Park, data: Dictionary) -> bool:
	if not (data.get("guests") is Array) or (data["guests"] as Array).size() > CheckedRead.MAX_LIST:
		return false
	by_id = {}
	ids = PackedInt32Array()
	_list = []
	_wheel = {}
	_bench_use = {}
	_fountain_use = {}
	for i: int in UPDATE_TICKS:
		_slots[i] = PackedInt32Array()
	_gone = 0
	_gone_ids = PackedInt32Array()
	var last_id: int = 0
	for entry: Variant in data["guests"]:
		if not (entry is Dictionary):
			continue
		var g: Guest = _guest_in(entry)
		if g == null or g.id <= last_id:
			continue
		last_id = g.id
		_add(g)
		if g.state == Guest.State.GONE:
			_gone += 1
			_gone_ids.append(g.id)
		if g.state == Guest.State.SITTING and g.goal == Guest.Goal.BENCH:
			_bench_use[g.goal_id] = _bench_users(g.goal_id) + 1
	next_id = maxi(last_id + 1, CheckedRead.int_at(data, "next_id", 1, CheckedRead.MAX_ID, 1))
	in_park = 0
	for id: int in ids:
		if by_id[id].inside:
			in_park += 1
	arrivals_this_month = CheckedRead.int_at(data, "arrivals_this_month", 0, CheckedRead.MAX_ID, 0)
	turned_away_this_month = CheckedRead.int_at(data, "turned_away_this_month", 0, CheckedRead.MAX_ID, 0)
	arrivals_today = CheckedRead.int_at(data, "arrivals_today", 0, CheckedRead.MAX_ID, 0)
	turned_away_today = CheckedRead.int_at(data, "turned_away_today", 0, CheckedRead.MAX_ID, 0)
	left_today = {}
	var left: Variant = data.get("left_today")
	if left is Dictionary:
		var counts: Dictionary = _counts_in(left)
		for key: String in counts:
			left_today[key] = counts[key]
	arrivals_last_month = CheckedRead.int_at(data, "arrivals_last_month", 0, CheckedRead.MAX_ID, 0)
	turned_away_last_month = CheckedRead.int_at(data, "turned_away_last_month", 0, CheckedRead.MAX_ID, 0)
	arrival_rate = CheckedRead.int_at(data, "arrival_rate", 0, CheckedRead.MAX_CENTS, 0)
	arrival_acc = CheckedRead.int_at(data, "arrival_acc", -GuestGroups.MAX_SIZE * SPAWN_STEP, CheckedRead.MAX_CENTS, 0)
	for pair: Variant in CheckedRead.array_at(data, "wheel"):
		if not (pair is Array) or (pair as Array).size() != 2 or not CheckedRead.is_int_in(pair[0], 0, CheckedRead.MAX_TICK) or not (pair[1] is Array):
			continue
		var t: int = int(pair[0])
		for value: Variant in pair[1]:
			if not CheckedRead.is_int_in(value, 1, CheckedRead.MAX_ID):
				continue
			var g: Guest = by_id.get(int(value))
			if g != null and g.wake_tick == t:
				var bucket: Array = _wheel.get(t, [])
				if bucket.has(g.id):
					continue
				bucket.append(g.id)
				_wheel[t] = bucket
	groups.rebuild(self, park, data.get("group_meet"))
	for entry: Variant in CheckedRead.array_at(data, "fountain_use"):
		if not (entry is Array) or (entry as Array).size() != 3:
			continue
		var row: Array = entry
		if not (CheckedRead.is_int_in(row[0], 4, CheckedRead.MAX_ID) and CheckedRead.is_int_in(row[1], 1, CheckedRead.MAX_ID) and CheckedRead.is_int_in(row[2], 0, CheckedRead.MAX_TICK)):
			continue
		if by_id.has(int(row[1])) and not _fountain_use.has(int(row[0])):
			_fountain_use[int(row[0])] = Vector2i(int(row[1]), int(row[2]))
	# A wake the wheel lost is put back, so no guest is left without one.
	for id: int in ids:
		var g: Guest = by_id[id]
		if g.wake_tick >= 0 and not (_wheel.has(g.wake_tick) and (_wheel[g.wake_tick] as Array).has(id)):
			_schedule(g, maxi(g.wake_tick, park.clock.tick))
	var day: Variant = data.get("day_bucket")
	_day_bucket = {}
	if day is Dictionary:
		var counts: Dictionary = _counts_in(day)
		for key: String in counts:
			_day_bucket[key] = counts[key]
	_buckets = []
	for bucket: Variant in CheckedRead.array_at(data, "buckets", 10):
		if bucket is Dictionary:
			_buckets.append(_counts_in(bucket))
	_rebuild_summary(park)
	_crowd_w = -1
	_ride_sig = 0
	_stall_sig = 0
	_sig_key = PackedInt64Array()
	_full_bin_keys = PackedInt32Array()
	for node_id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(node_id)
		for edge: int in 4:
			if n.items[edge] != "" and n.item_fill[edge] >= BIN_SIZE:
				_full_bin_keys.append(node_id * 4 + edge)
	_bench_role = {}
	_refresh_caches(park)
	return true


func _counts_in(source: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var keys: Array = source.keys()
	keys.sort()
	for key: Variant in keys:
		if key is String and (key as String).length() <= 24 and CheckedRead.is_int_in(source[key], 0, CheckedRead.MAX_ID):
			out[key] = int(source[key])
	return out


## The remembered refusals of a saved guest: whole triples of a ride or stall
## goal, an id and a tick, at most REFUSALS_KEPT. Anything else, or an older
## save without them, gives none.
static func _refusals_in(d: Dictionary) -> PackedInt64Array:
	var out: PackedInt64Array = PackedInt64Array()
	var list: Array = CheckedRead.array_at(d, "refusals", REFUSALS_KEPT * 3)
	if list.size() % 3 != 0:
		return out
	for i: int in range(0, list.size(), 3):
		if not CheckedRead.is_int_in(list[i], Guest.Goal.RIDE, Guest.Goal.EXIT) or not CheckedRead.is_int_in(list[i + 1], 1, CheckedRead.MAX_ID) or not CheckedRead.is_int_in(list[i + 2], 0, CheckedRead.MAX_TICK):
			return PackedInt64Array()
		out.append(int(list[i]))
		out.append(int(list[i + 1]))
		out.append(int(list[i + 2]))
	return out


func _guest_in(d: Dictionary) -> Guest:
	var g: Guest = Guest.new()
	g.id = CheckedRead.int_at(d, "id", 1, CheckedRead.MAX_ID, 0)
	if g.id == 0:
		return null
	var T: int = CheckedRead.MAX_TICK
	var I: int = CheckedRead.MAX_ID
	g.name = CheckedRead.text_at(d, "name", "Guest")
	g.state = CheckedRead.int_at(d, "state", 0, Guest.State.GONE, Guest.State.WANDERING) as Guest.State
	g.goal = CheckedRead.int_at(d, "goal", 0, Guest.Goal.FOUNTAIN, Guest.Goal.NONE) as Guest.Goal
	g.goal_id = CheckedRead.int_at(d, "goal_id", 0, I, 0)
	g.node = CheckedRead.int_at(d, "node", 0, I, 0)
	g.from_node = CheckedRead.int_at(d, "from_node", 0, I, 0)
	g.seg_a = CheckedRead.vec3_at(d, "seg_a", Vector3.ZERO)
	g.seg_b = CheckedRead.vec3_at(d, "seg_b", g.seg_a)
	g.seg_t0 = CheckedRead.int_at(d, "seg_t0", 0, T, 0)
	g.seg_t1 = CheckedRead.int_at(d, "seg_t1", 0, T, g.seg_t0)
	g.cash = CheckedRead.int_at(d, "cash", 0, CheckedRead.MAX_CENTS, 0)
	g.spent = CheckedRead.int_at(d, "spent", 0, CheckedRead.MAX_CENTS, 0)
	g.hunger = CheckedRead.int_at(d, "hunger", 0, NEED_MAX, 0)
	g.thirst = CheckedRead.int_at(d, "thirst", 0, NEED_MAX, 0)
	g.restroom = CheckedRead.int_at(d, "restroom", 0, NEED_MAX, 0)
	g.nausea = CheckedRead.int_at(d, "nausea", 0, NEED_MAX, 0)
	g.energy = CheckedRead.int_at(d, "energy", 0, NEED_MAX, NEED_MAX)
	g.happiness = CheckedRead.int_at(d, "happiness", 0, NEED_MAX, 700 * K)
	g.thrill_class = CheckedRead.int_at(d, "thrill_class", 0, 3, 1)
	g.intensity_low = CheckedRead.int_at(d, "intensity_low", 0, 2000, 0)
	g.intensity_high = CheckedRead.int_at(d, "intensity_high", 0, 2000, 600)
	g.nausea_class = CheckedRead.int_at(d, "nausea_class", 0, 3, 1)
	g.price_tolerance = CheckedRead.int_at(d, "price_tolerance", 0, 1000, 115)
	g.patience_s = CheckedRead.int_at(d, "patience_s", 1, 100000, 250)
	g.max_visit_s = CheckedRead.int_at(d, "max_visit_s", 1, 1000000, 1600)
	# Below zero for a guest who was in the park when it started (4.3).
	g.arrived_tick = CheckedRead.int_at(d, "arrived_tick", -1000000 * SECOND, T, 0)
	for item: Variant in CheckedRead.array_at(d, "items", 32):
		if item is String and (item as String).length() <= CheckedRead.MAX_TEXT:
			g.items.append(item)
	g.holding = CheckedRead.text_at(d, "holding", "")
	# An unknown recipe is the house one.
	var recipe: String = CheckedRead.text_at(d, "recipe", "", 16)
	g.recipe = recipe if StallRecipes.IDS.has(recipe) and recipe != StallRecipes.STANDARD else ""
	for pair: Variant in CheckedRead.array_at(d, "rides_ridden", 10000):
		if pair is Array and (pair as Array).size() == 2 and CheckedRead.is_int_in(pair[0], 1, I) and CheckedRead.is_int_in(pair[1], 0, 255):
			g.rides_ridden[int(pair[0])] = int(pair[1])
	for t: Variant in CheckedRead.array_at(d, "thoughts", 5):
		if t is Dictionary and Thoughts.exists(str(t.get("id", ""))) and CheckedRead.is_int_in(t.get("subject"), 0, I) and CheckedRead.is_int_in(t.get("tick"), 0, T):
			g.thoughts.append({"id": str(t["id"]), "subject": int(t["subject"]), "tick": int(t["tick"])})
	g.lost_s = CheckedRead.int_at(d, "lost_s", 0, 100000, 0)
	g.stranded_s = CheckedRead.int_at(d, "stranded_s", 0, 100000, 0)
	g.queue_start_tick = CheckedRead.int_at(d, "queue_start_tick", 0, T, 0)
	g.atm_uses = CheckedRead.int_at(d, "atm_uses", 0, 2, 0)
	g.leave_reason = CheckedRead.text_at(d, "leave_reason", "")
	g.look = CheckedRead.int_at(d, "look", 0, 1000, 0)
	g.voucher = CheckedRead.text_at(d, "voucher", "")
	g.group_id = CheckedRead.int_at(d, "group_id", 0, I, 0)
	g.age_band = CheckedRead.int_at(d, "age_band", 0, 2, 2)
	g.vip = CheckedRead.int_at(d, "vip", 0, I, 0)
	g.follow = CheckedRead.int_at(d, "follow", 0, I, 0)
	g.group_wait = CheckedRead.int_at(d, "group_wait", 0, GuestGroups.WAITING, 0)
	# A wait pushed back early in a park's first day is below 0.
	g.wait_tick = CheckedRead.int_at(d, "wait_tick", -T, T, 0)
	g.group_turns = CheckedRead.int_at(d, "group_turns", 0, GroupChoice.MAX_TURNS, 0)
	g.passed_over = CheckedRead.int_at(d, "passed_over", 0, T * 4096 + 4096 + SPLIT_MARK + 1, 0)
	g.inside = CheckedRead.bool_at(d, "inside", false)
	g.wake_tick = CheckedRead.int_at(d, "wake_tick", -1, T, -1)
	g.state_tick = CheckedRead.int_at(d, "state_tick", 0, T, 0)
	g.goal_node = CheckedRead.int_at(d, "goal_node", 0, I, 0)
	g.goal_tick = CheckedRead.int_at(d, "goal_tick", 0, T, 0)
	g.goal_dist = CheckedRead.int_at(d, "goal_dist", 0, I, 0)
	g.route = CheckedRead.ints_at(d, "route", 1, I, BENCH_SEARCH_TILES + 1)
	g.decide_tick = CheckedRead.int_at(d, "decide_tick", 0, T, 0)
	g.eat_end_tick = CheckedRead.int_at(d, "eat_end_tick", 0, T, 0)
	g.ate_hungry = CheckedRead.bool_at(d, "ate_hungry", false)
	g.container = CheckedRead.bool_at(d, "container", false)
	g.container_s = CheckedRead.int_at(d, "container_s", 0, 100000, 0)
	g.last_item = CheckedRead.text_at(d, "last_item", "")
	g.paid_last = CheckedRead.int_at(d, "paid_last", 0, CheckedRead.MAX_CENTS, 0)
	g.unhappy_s = CheckedRead.int_at(d, "unhappy_s", 0, 100000, 0)
	g.want_need = CheckedRead.int_at(d, "want_need", 0, NEED_ENERGY, 0)
	g.want_since = CheckedRead.int_at(d, "want_since", 0, T, 0)
	g.refused_goal = CheckedRead.int_at(d, "refused_goal", 0, Guest.Goal.EXIT, 0)
	g.refused_id = CheckedRead.int_at(d, "refused_id", 0, I, 0)
	g.refusals = _refusals_in(d)
	g.sick_pending = CheckedRead.bool_at(d, "sick_pending", false)
	g.queue_warned = CheckedRead.bool_at(d, "queue_warned", false)
	g.cheered = CheckedRead.bool_at(d, "cheered", false)
	g.screened = CheckedRead.ints_at(d, "screened", 1, I, MAX_SCREENED)
	g.umbrella_open = CheckedRead.bool_at(d, "umbrella_open", false)
	g.seen_skips = CheckedRead.ints_at(d, "seen_skips", 0, I, 10000)
	for pair: Variant in CheckedRead.array_at(d, "impulse_ticks", 10000):
		if pair is Array and (pair as Array).size() == 2 and CheckedRead.is_int_in(pair[0], 1, I) and CheckedRead.is_int_in(pair[1], -T, T):
			g.impulse_ticks[int(pair[0])] = int(pair[1])
	g.last_ride = CheckedRead.int_at(d, "last_ride", 0, I, 0)
	g.crowd_tile = CheckedRead.int_at(d, "crowd_tile", -1, I, -1)
	g.food_stall = CheckedRead.int_at(d, "food_stall", 0, I, 0)
	g.path_version = CheckedRead.int_at(d, "path_version", -1, CheckedRead.MAX_TICK, -1)
	g.watch_until = CheckedRead.int_at(d, "watch_until", -1, CheckedRead.MAX_TICK, -1)
	if not g.inside:
		g.crowd_tile = -1
	return g
