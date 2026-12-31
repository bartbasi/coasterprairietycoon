# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StaffStore
extends RefCounted
## Every member of staff and what they do (DESIGN 12): handymen, mechanics,
## security guards and entertainers, with patrol zones (12.7), training (12.6)
## and the handyman duties (12.2). Guards are hired only in a scenario with
## vandalism on (7.16, 12.4). Entertainers cheer up the guests around them
## (12.5): the store keeps, per tile, how many entertainers of each level
## cover it (7.22), and guests read it.
##
## Like guests, each member runs a once per second update on the tick where
## tick mod 20 equals id mod 20, and moves by segments with a wake in a timing
## wheel at the end. Handymen walk a route found by a short search to the job;
## mechanics follow the route field to the ride's exit.
@warning_ignore_start("integer_division")

const SECOND: int = SimClock.TICKS_PER_SECOND
const SAVE_VERSION: int = 3
const KINDS: PackedStringArray = ["handyman", "mechanic", "security", "entertainer"]
## Kinds that exist in the design but come later. None now.
const LATER_KINDS: PackedStringArray = []
## ECONOMY 7: hiring fee, and monthly wages by level, in cents.
const HIRE_FEE: int = 5000
const WAGES: Dictionary = {
	"handyman": [12000, 15000, 21000],
	"mechanic": [20000, 23000, 29000],
	"security": [15000, 18000, 24000],
	"entertainer": [14000, 17000, 23000],
}
## DESIGN 12.6: ticks per 4 m path edge (1.25, 1.40, 1.55 m/s) and the work
## time factor in percent, by level.
const EDGE_TICKS: PackedInt32Array = [64, 57, 52]
const WORK_PERCENT: PackedInt32Array = [100, 80, 65]
## DESIGN 12.2 job times at level 1 in seconds, and 9.9 for inspections.
const SWEEP_S: int = 3
const EMPTY_BIN_S: int = 5
const INSPECT_S: int = 15
const REPAIR_ITEM_S: int = 6
const WATER_S: int = 4
const MOW_S: int = 2
## Handyman jobs in priority order (DESIGN 12.2). Watering and mowing come
## with their systems.
const JOB_VOMIT: int = 0
const JOB_FULL_BIN: int = 1
const JOB_LITTER_3: int = 2
const JOB_REPAIR_ITEM: int = 3
const JOB_HALF_BIN: int = 4
const JOB_LITTER: int = 5
const JOB_WATER: int = 6
const JOB_MOW: int = 7
## Kinds of handyman job in a search result.
const FOUND_SWEEP: int = 0
const FOUND_BIN: int = 1
const FOUND_REPAIR: int = 2
const FOUND_WATER: int = 3
const FOUND_MOW: int = 4
## Repair job keys sit above every bin key (node * 4 + edge) in _taken.
const REPAIR_KEY_BASE: int = 1 << 40
## Watering and mowing jobs use the tile index above these.
const WATER_KEY_BASE: int = 1 << 41
const MOW_KEY_BASE: int = 1 << 42
## DESIGN 12.4, 12.6: a guard deters vandalism over a square of this radius in
## tiles, by level.
const GUARD_RADIUS: PackedInt32Array = [6, 8, 10]
## DESIGN 12.5, 12.6: an entertainer's square radius in tiles by level, and
## its happiness factor in thousandths.
const CHEER_RADIUS: PackedInt32Array = [5, 6, 7]
const CHEER_FACTOR: PackedInt32Array = [1000, 1250, 1500]
## DESIGN 12.5: entertainers walk at 0.5 m/s on and next to queue tiles: ticks
## per 4 m path edge.
const CHEER_EDGE_TICKS: int = 160
## DESIGN 7.16: each repair costs half the item build price (ledger: repairs).
const L_REPAIRS: String = "L33"
const BIN_SIZE: int = PathNode.BIN_SIZE
## A higher priority job within this walking distance beats a nearer one.
const PRIORITY_REACH: int = 15
## How often an idle handyman looks again, and the far bound on the search.
const SEARCH_EVERY: int = 5 * SECOND
const SEARCH_NODES: int = 6000
const MAX_STAFF: int = 10000
## ECONOMY 7: training fee from level 1 to 2 and from 2 to 3 (ledger L29).
const TRAIN_FEES: PackedInt32Array = [30000, 60000]
## DESIGN 12.6: a member in training is away for 1 day.
const TRAIN_TICKS: int = SimClock.TICKS_PER_DAY
## DESIGN 12.2: handyman duties, bit i of StaffMember.duties is DUTIES[i].
## Entertainer costumes (DESIGN 12.5, 18.6), the ids of src/models/staff/
## costumes.gd, and the scenery theme each goes with, in the same order. The
## plain bear goes with no theme and is the default.
const COSTUMES: PackedStringArray = [
	"costume_bear", "costume_robot", "costume_pirate", "costume_wizard", "costume_duck",
	"costume_jester", "costume_prospector", "costume_cupcake", "costume_explorer",
]
const COSTUME_THEMES: PackedStringArray = ["", "space", "pirate", "spooky", "fairground", "castle", "western", "candy", "jungle"]
const PLAIN_COSTUME: String = "costume_bear"
const DUTIES: PackedStringArray = ["empty_bins", "sweep_litter", "sweep_vomit", "water_gardens", "mow_grass", "repair_items"]
const DUTY_BINS: int = 1
const DUTY_LITTER: int = 2
const DUTY_VOMIT: int = 4
const DUTY_WATER: int = 8
const DUTY_MOW: int = 16
const DUTY_REPAIR: int = 32
const ALL_DUTIES: int = 63
## DESIGN 12.7: zone cells are 4 by 4 tiles. A cell code is cell y * 32 +
## cell x, so a 128 tile map has 32 by 32 cells.
const ZONE_CELL: int = 4
const ZONE_ROW: int = 32
const MAX_ZONE_CELLS: int = 1024

var by_id: Dictionary[int, StaffMember] = {}
var ids: PackedInt32Array = PackedInt32Array()
var next_id: int = 1
## True when the scenario turns vandalism on (ScenarioDef.vandalism). Guests
## read it before they roll to break anything; guards may be hired only then.
var vandalism: bool = false

var _wheel: Dictionary[int, Array] = {}
var _exit_buf: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Search scratch, reused so a search allocates little. Not saved.
var _taken: Dictionary[int, bool] = {}
## Queue pieces the job search entered from an ordinary path. The search may
## go on along the line but never out of it onto another path, so a queue is
## never a short cut (DESIGN 12.1). Not saved.
var _in_line: Dictionary[int, bool] = {}
var _near_job: PackedInt32Array = PackedInt32Array([-1, 0, 0, 0, 0, 0, 0])
var _far_job: PackedInt32Array = PackedInt32Array([-1, 0, 0, 0, 0, 0, 0])
## Counts handyman jobs dropped unfinished, which can free work for others.
## Not saved: only compared with itself (StaffMember.quiet).
var _released: int = 0
## The park's grounds while a handyman search runs (11.8, 12.2).
var _grounds: Grounds = null
## The park's world while a handyman search runs, for the litter guests
## see within 2 tiles (12.2). Not saved.
var _world: World = null
## Scratch for the mechanic call passes. Not saved.
var _unknown: bool = false
## Per tile: how many guards' squares cover it (DESIGN 7.22). Rebuilt on load
## from each guard's saved cover, which gives the same counts.
var _cover: PackedInt32Array = PackedInt32Array()
var _cover_w: int = 0
var _cover_h: int = 0
## Per tile and level: how many entertainers' squares cover it, at index
## (tile y * width + tile x) * 3 + level - 1 (DESIGN 7.22). Rebuilt on load
## like the guards' grid.
var _cheer: PackedInt32Array = PackedInt32Array()


## A new park: vandalism and guards as the scenario says.
func start(_park: Park, def: ScenarioDef) -> void:
	vandalism = def != null and def.vandalism


func member(id: int) -> StaffMember:
	return by_id.get(id)


## Monthly wage in cents.
func wage(kind: String, level: int) -> int:
	if not WAGES.has(kind):
		return 0
	var row: Array = WAGES[kind]
	return int(row[clampi(level, 1, 3) - 1])


func count_of(kind: String) -> int:
	var count: int = 0
	for id: int in ids:
		if by_id[id].kind == kind:
			count += 1
	return count


# ---------------------------------------------------------------- zones, duties, training


## The zone cell code of a tile.
static func cell_of(tile: Vector2i) -> int:
	return (tile.y / ZONE_CELL) * ZONE_ROW + tile.x / ZONE_CELL


## True when the tile is in the member's zone. An empty zone is the whole
## park (DESIGN 12.7). Pure.
static func in_zone(m: StaffMember, tile: Vector2i) -> bool:
	if m.zone.is_empty():
		return true
	if tile.x < 0 or tile.y < 0:
		return false
	var code: int = cell_of(tile)
	var at: int = m.zone.bsearch(code)
	return at < m.zone.size() and m.zone[at] == code


## How far apart, in tiles across or down, the ride exits must be before
## the mechanic zone tip shows.
const ZONE_TIP_SPAN: int = 24


## The staff panel tip "Give your mechanics an area near the rides". In the
## breakdown runs of 2026-12-24 walking was most of the time a broken ride
## stood (51 to 90 s walking against 10 to 17 s of work), because a mechanic
## without a zone may be anywhere in the park. True when the park has 2 or
## more mechanics, none of them has a patrol zone yet, and the ride exits
## (the tile for a ride without one) spread over ZONE_TIP_SPAN tiles or more
## across or down. Pure.
static func mechanic_zone_tip(park: Park) -> bool:
	var mechanics: int = 0
	for sid: int in park.staff.ids:
		var m: StaffMember = park.staff.member(sid)
		if m == null or m.kind != "mechanic":
			continue
		if not m.zone.is_empty():
			return false
		mechanics += 1
	if mechanics < 2:
		return false
	var lo: Vector2i = Vector2i(2147483647, 2147483647)
	var hi: Vector2i = Vector2i(-2147483647, -2147483647)
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		var at: Vector2i = r.exit if r.exit.x >= 0 else r.tile
		lo = Vector2i(mini(lo.x, at.x), mini(lo.y, at.y))
		hi = Vector2i(maxi(hi.x, at.x), maxi(hi.y, at.y))
	return hi.x - lo.x >= ZONE_TIP_SPAN or hi.y - lo.y >= ZONE_TIP_SPAN


## The member's zone as cells [Vector2i(cell x, cell y)], ascending. Empty is
## the whole park. Pure.
func zone_cells(staff_id: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var m: StaffMember = by_id.get(staff_id)
	if m == null:
		return out
	for code: int in m.zone:
		out.append(Vector2i(code % ZONE_ROW, code / ZONE_ROW))
	return out


## Zone cells across and down for a map. Pure.
static func zone_grid(park: Park) -> Vector2i:
	return Vector2i((park.world.width + ZONE_CELL - 1) / ZONE_CELL, (park.world.height + ZONE_CELL - 1) / ZONE_CELL)


## True when a handyman has this duty on ("empty_bins" and so on). Pure.
static func has_duty(m: StaffMember, duty: String) -> bool:
	var bit: int = DUTIES.find(duty)
	return bit >= 0 and (m.duties >> bit) & 1 == 1


## The handyman duties that have work in this park, in DUTIES order, for the
## staff panel's switches. Watering and mowing ("water_gardens",
## "mow_grass") only where the park plays the gardens rule (Grounds.enabled);
## elsewhere a bed never dries and grass never grows. Read one with
## has_duty(), switch it with StaffArea.staff_duty(). Pure.
static func duties_for(park: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var gardens: bool = park != null and park.grounds != null and park.grounds.enabled
	for duty: String in DUTIES:
		if gardens or (duty != "water_gardens" and duty != "mow_grass"):
			out.append(duty)
	return out


## The fee to train from this level to the next, or 0 at level 3 (ECONOMY 7).
static func train_fee(level: int) -> int:
	if level < 1 or level > TRAIN_FEES.size():
		return 0
	return TRAIN_FEES[level - 1]


## True while the member is off duty on its training day: it is not in the
## park and should not be drawn (DESIGN 12.6). Pure.
static func is_away(m: StaffMember) -> bool:
	return m.job == "train" and m.state == StaffMember.State.WORKING


## True from the training order until it returns. Pure.
static func is_training(m: StaffMember) -> bool:
	return m.job == "train"


## Pure. Why training would fail, or "" when it can go ahead.
func train_problem(park: Park, staff_id: int) -> String:
	var m: StaffMember = by_id.get(staff_id)
	if m == null:
		return "unknown_id"
	if m.level >= 3:
		return "max_level"
	if m.job == "train":
		return "training"
	if park.world.paths.node(park.world.gate_node) == null:
		return "no_entrance"
	# DESIGN 13.6: no training while cash is below zero.
	if park.finance.enabled and park.finance.cash < 0:
		return "no_cash"
	return ""


## Sends a member to train: it drops its job, walks to the entrance, is away
## for a day and comes back one level up. The fee is paid now.
func train(park: Park, staff_id: int) -> void:
	var m: StaffMember = by_id.get(staff_id)
	if m == null:
		return
	var now: int = park.clock.tick
	var fee: int = train_fee(m.level)
	var was_working: bool = m.state == StaffMember.State.WORKING
	_release(park, m)
	m.job = "train"
	m.job_node = park.world.gate_node
	m.state = StaffMember.State.WALKING
	park.finance.add(park, "L29", -fee, m.id)
	park.events.push("staff.training", {"id": m.id, "level": m.level + 1})
	_set_off(m, now, was_working)


## The costume for an entertainer hired now: the one of the scenery theme
## with the most items in the zone (the whole park for an empty zone), the
## earlier one in COSTUMES on a tie, or the plain bear when no themed item
## stands there. Pure.
static func costume_for(park: Park, zone: PackedInt32Array) -> String:
	var counts: PackedInt32Array = PackedInt32Array()
	counts.resize(COSTUMES.size())
	counts.fill(0)
	var themes: Dictionary[String, int] = {}
	var w: World = park.world
	var probe: StaffMember = StaffMember.new()
	probe.zone = zone
	for id: int in w.scenery_ids:
		var item: Dictionary = w.scenery_item(id)
		var def_id: String = str(item.get("def", ""))
		if not themes.has(def_id):
			var def: SceneryDef = park.defs.scenery_item(def_id)
			themes[def_id] = COSTUME_THEMES.find(def.theme) if def != null and def.theme != "" else -1
		var at: int = themes[def_id]
		if at > 0 and in_zone(probe, item.get("tile", Vector2i(-1, -1))):
			counts[at] += 1
	var best: int = 0
	for i: int in range(1, COSTUMES.size()):
		if counts[i] > counts[best]:
			best = i
	return COSTUMES[best]


## Sets an entertainer's costume. The command checks the id and the kind.
func set_costume(staff_id: int, costume: String) -> void:
	var m: StaffMember = by_id.get(staff_id)
	if m != null and COSTUMES.has(costume):
		m.costume = costume


## Sets a member's zone from cell codes. Codes are checked by the command.
func set_zone(staff_id: int, codes: PackedInt32Array) -> void:
	var m: StaffMember = by_id.get(staff_id)
	if m == null:
		return
	m.zone = codes
	m.zone_retry = 0
	m.route = PackedInt32Array() if m.job == "" else m.route


func set_duty(staff_id: int, duty: String, on: bool) -> void:
	var m: StaffMember = by_id.get(staff_id)
	var bit: int = DUTIES.find(duty)
	if m == null or bit < 0:
		return
	if on:
		m.duties |= 1 << bit
	else:
		m.duties &= ~(1 << bit)


# ---------------------------------------------------------------- security


## Deterrence radius in tiles for a guard of this level (DESIGN 12.4, 12.6).
func guard_radius(level: int) -> int:
	return GUARD_RADIUS[clampi(level, 1, 3) - 1]


## How many guards' squares cover a tile (DESIGN 7.22). Pure.
func guard_cover(tile: Vector2i) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= _cover_w or tile.y >= _cover_h:
		return 0
	return _cover[tile.y * _cover_w + tile.x]


## True when a guard deters vandalism on the tile (DESIGN 7.16). Pure.
func deterred(tile: Vector2i) -> bool:
	return guard_cover(tile) > 0


## True for the kinds that cover a square of tiles: guards and entertainers.
static func covers(m: StaffMember) -> bool:
	return m.kind == "security" or m.kind == "entertainer"


## Moves a guard's or entertainer's square to a new center, or off the map
## with (-1, -1). The radius is fixed when the square is added, so it comes
## off exactly.
func _set_cover(park: Park, m: StaffMember, tile: Vector2i) -> void:
	_fit_cover(park)
	if m.cover.x >= 0:
		_add_square(m, m.cover, m.cover_r, -1)
	m.cover = tile
	m.cover_r = 0
	if tile.x >= 0 and covers(m):
		m.cover_r = cheer_radius(m.level) if m.kind == "entertainer" else guard_radius(m.level)
		_add_square(m, tile, m.cover_r, 1)


func _add_square(m: StaffMember, center: Vector2i, radius: int, delta: int) -> void:
	var cheer: bool = m.kind == "entertainer"
	var level: int = CHEER_RADIUS.find(radius)
	if cheer and level < 0:
		return
	for y: int in range(maxi(0, center.y - radius), mini(_cover_h, center.y + radius + 1)):
		for x: int in range(maxi(0, center.x - radius), mini(_cover_w, center.x + radius + 1)):
			if cheer:
				_cheer[(y * _cover_w + x) * 3 + level] += delta
			else:
				_cover[y * _cover_w + x] += delta


# ---------------------------------------------------------------- entertainers


## Effect radius in tiles for an entertainer of this level (DESIGN 12.5, 12.6).
func cheer_radius(level: int) -> int:
	return CHEER_RADIUS[clampi(level, 1, 3) - 1]


## The highest level of the entertainers whose squares cover a tile, 0 for
## none (DESIGN 12.5: a guest inside several uses the highest once). Pure.
func cheer_level(tile: Vector2i) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= _cover_w or tile.y >= _cover_h:
		return 0
	var i: int = (tile.y * _cover_w + tile.x) * 3
	if i + 2 >= _cheer.size():
		return 0
	if _cheer[i + 2] > 0:
		return 3
	if _cheer[i + 1] > 0:
		return 2
	if _cheer[i] > 0:
		return 1
	return 0


## How many entertainers of each level cover a tile, as [level 1, 2, 3]. Pure.
func cheer_counts(tile: Vector2i) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array([0, 0, 0])
	if tile.x < 0 or tile.y < 0 or tile.x >= _cover_w or tile.y >= _cover_h:
		return out
	var i: int = (tile.y * _cover_w + tile.x) * 3
	if i + 2 < _cheer.size():
		out = _cheer.slice(i, i + 3)
	return out


## True when the tile holds a queue piece or touches one along an edge.
func _near_queue(paths: PathGraph, tile: Vector2i) -> bool:
	for d: int in 5:
		var t: Vector2i = tile if d == 4 else tile + World.DIRS[d]
		for id: int in paths.ids_at(t):
			if paths.nodes[id].kind == PathNode.KIND_QUEUE:
				return true
	return false


## Sizes the cover grid to the map and counts every guard again when the map
## size changed. Only commands, ticks and the loader call it.
func _fit_cover(park: Park) -> void:
	var w: int = park.world.width
	var h: int = park.world.height
	if w == _cover_w and h == _cover_h and _cover.size() == w * h:
		return
	_cover_w = w
	_cover_h = h
	_cover = PackedInt32Array()
	_cover.resize(w * h)
	_cover.fill(0)
	_cheer = PackedInt32Array()
	_cheer.resize(w * h * 3)
	_cheer.fill(0)
	for id: int in ids:
		var m: StaffMember = by_id[id]
		if covers(m) and m.cover.x >= 0:
			_add_square(m, m.cover, m.cover_r, 1)


# ---------------------------------------------------------------- path item repairs


## A handyman finished repairing a path item: it works again, and the park
## pays half the item's build price (DESIGN 7.16, ledger: repairs).
func repair_item(park: Park, node_id: int, edge: int, staff_id: int) -> void:
	var n: PathNode = park.world.paths.node(node_id)
	if n == null or not park.world.item_broken(node_id, edge):
		return
	var def: SceneryDef = park.defs.scenery_item(n.items[edge])
	var cost: int = repair_cost(def, park)
	var version_before: int = park.world.items_version
	park.world.repair_item(node_id, edge, def != null and def.role == "bin")
	park.day_night.item_switched(park, n, edge, version_before)
	park.services.item_switched(park, n, edge, version_before)
	if cost > 0:
		park.finance.add(park, L_REPAIRS, -cost)
	park.events.push("world.item_repaired", {"node": node_id, "edge": edge, "def": n.items[edge], "staff": staff_id, "cost": cost})


## The share of an item's build price a repair costs, in percent (DESIGN 7.16).
## data/balance/economy.json may override it: [path_item_repair_pct].
const REPAIR_PCT: int = 50


## What repairing one of these items costs: REPAIR_PCT of its build price, or
## the park's balance share when a park is given. Pure.
static func repair_cost(def: SceneryDef, park: Park = null) -> int:
	if def == null:
		return 0
	var pct: int = REPAIR_PCT
	if park != null:
		var v: Variant = park.defs.balance.get("path_item_repair_pct")
		if CommandInput.is_int(v, 0, 1000):
			pct = int(v)
	@warning_ignore("integer_division")
	return def.build_cost * pct / 100


# ---------------------------------------------------------------- hiring


## Pure. Why a hire would fail, or "" when it can go ahead.
func hire_problem(park: Park, kind: String) -> String:
	if LATER_KINDS.has(kind) or (kind == "security" and not vandalism):
		return "not_available"
	if not KINDS.has(kind):
		return "bad_value"
	if ids.size() >= MAX_STAFF:
		return "too_many"
	if park.world.paths.node(park.world.gate_node) == null:
		return "no_entrance"
	# DESIGN 13.6: no hiring while cash is below zero. The fee itself may
	# take cash below zero.
	if park.finance.enabled and park.finance.cash < 0:
		return "no_cash"
	return ""


func hire(park: Park, kind: String) -> StaffMember:
	var m: StaffMember = StaffMember.new()
	m.id = next_id
	next_id += 1
	m.kind = kind
	m.duties = ALL_DUTIES
	m.name = GuestNames.make(park.rng.stream(RngStreams.STAFF))
	m.level = 1
	var now: int = park.clock.tick
	m.hired_tick = now
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	m.node = gate.id
	m.from_node = gate.id
	m.seg_a = gate.center()
	m.seg_b = m.seg_a
	m.seg_t0 = now
	m.seg_t1 = now
	m.state = StaffMember.State.WANDERING
	if kind == "entertainer":
		m.costume = costume_for(park, m.zone)
	by_id[m.id] = m
	ids.append(m.id)
	if covers(m):
		_set_cover(park, m, gate.tile)
	park.finance.add(park, "L29", -HIRE_FEE, m.id)
	_schedule(m, now + 1)
	park.events.push("staff.hired", {"id": m.id, "kind": kind})
	return m


## Firing is free and at once (DESIGN 12.1). A ride it was working on is
## released so another mechanic answers.
func fire(park: Park, staff_id: int) -> void:
	var m: StaffMember = by_id.get(staff_id)
	if m == null:
		return
	_release(park, m)
	_set_cover(park, m, Vector2i(-1, -1))
	by_id.erase(staff_id)
	ids.remove_at(ids.find(staff_id))
	park.events.push("staff.fired", {"id": staff_id})


# ---------------------------------------------------------------- the tick


func tick(park: Park) -> void:
	var now: int = park.clock.tick
	if _wheel.has(now):
		var bucket: Array = _wheel[now]
		_wheel.erase(now)
		for id: int in bucket:
			var m: StaffMember = by_id.get(id)
			if m == null or m.wake_tick != now:
				continue
			m.wake_tick = -1
			_on_wake(park, m, now)
	if now % SECOND == 0:
		_answer_calls(park, now)
	var slot: int = now % SECOND
	for id: int in ids:
		if id % SECOND == slot:
			_second(park, by_id[id], now)


## Wages, charged daily in 8 parts of the monthly amount (DESIGN 13.3).
func end_day(park: Park) -> void:
	var day: int = park.clock.day()
	for id: int in ids:
		var m: StaffMember = by_id[id]
		var monthly: int = wage(m.kind, m.level)
		var part: int = monthly / 8 if day < 8 else monthly - 7 * (monthly / 8)
		if part > 0:
			park.finance.add(park, "L28", -part, m.id)


func _schedule(m: StaffMember, at_tick: int) -> void:
	m.wake_tick = at_tick
	if _wheel.has(at_tick):
		_wheel[at_tick].append(m.id)
	else:
		_wheel[at_tick] = [m.id]


func _hold(m: StaffMember, now: int) -> void:
	var pos: Vector3 = m.position_at(now)
	m.seg_a = pos
	m.seg_b = pos
	m.seg_t0 = now
	m.seg_t1 = now
	m.wake_tick = -1


func _move(park: Park, m: StaffMember, next: int, now: int) -> void:
	var target: PathNode = park.world.paths.node(next)
	m.seg_a = m.position_at(now)
	m.seg_b = target.center()
	m.seg_t0 = now
	m.seg_t1 = now + EDGE_TICKS[clampi(m.level, 1, 3) - 1]
	if m.kind == "entertainer":
		var here: PathNode = park.world.paths.node(m.node)
		if _near_queue(park.world.paths, target.tile) or (here != null and _near_queue(park.world.paths, here.tile)):
			m.seg_t1 = now + CHEER_EDGE_TICKS
	m.from_node = m.node
	m.node = next
	if covers(m) and target.tile != m.cover:
		_set_cover(park, m, target.tile)
	_schedule(m, m.seg_t1)


func _on_wake(park: Park, m: StaffMember, now: int) -> void:
	if is_away(m):
		_finish_job(park, m, now)
		return
	if park.world.paths.node(m.node) == null:
		_rescue(park, m, now)
		return
	match m.state:
		StaffMember.State.WORKING:
			_finish_job(park, m, now)
		StaffMember.State.WALKING:
			_walk_on(park, m, now)
		StaffMember.State.WANDERING:
			_wander_step(park, m, now)


## The path under it is gone: back to the entrance, job dropped. A member
## on its way to training keeps going: it is at the entrance now.
func _rescue(park: Park, m: StaffMember, now: int) -> void:
	if m.job != "train":
		_release(park, m)
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	if gate == null:
		_hold(m, now)
		_schedule(m, now + SECOND)
		return
	m.node = gate.id
	m.from_node = gate.id
	m.seg_a = gate.center()
	m.seg_b = m.seg_a
	m.seg_t0 = now
	m.seg_t1 = now
	if covers(m):
		_set_cover(park, m, gate.tile)
	_schedule(m, now + 1)


func _second(park: Park, m: StaffMember, now: int) -> void:
	if m.state != StaffMember.State.WANDERING:
		return
	if m.kind == "handyman":
		if now >= m.next_search:
			_find_handyman_job(park, m, now)
	elif m.kind == "mechanic":
		_find_inspection(park, m, now)
	if m.wake_tick < 0:
		_schedule(m, now + 1)


func _wander_step(park: Park, m: StaffMember, now: int) -> void:
	var paths: PathGraph = park.world.paths
	var n: PathNode = paths.node(m.node)
	# On its way back into its zone (DESIGN 12.7: it walks its zone).
	if not m.route.is_empty():
		var step: int = m.route[0]
		m.route.remove_at(0)
		if paths.node(step) != null and n.links.has(step):
			_move(park, m, step, now)
			return
		m.route = PackedInt32Array()
	# Done sweeping a queue tile: back along the line to an ordinary path.
	if n.kind == PathNode.KIND_QUEUE:
		m.route = _route_off_queue(park, m)
		if not m.route.is_empty():
			var out: int = m.route[0]
			m.route.remove_at(0)
			_move(park, m, out, now)
			return
		_hold(m, now)
		_schedule(m, now + 2 * SECOND)
		return
	var zoned: bool = not m.zone.is_empty()
	var inside: bool = in_zone(m, n.tile)
	if zoned and not inside and now >= m.zone_retry:
		m.route = _route_to_zone(park, m)
		if not m.route.is_empty():
			var first: int = m.route[0]
			m.route.remove_at(0)
			_move(park, m, first, now)
			return
		m.zone_retry = now + SEARCH_EVERY
	var count: int = 0
	var back: int = 0
	var leave_to: int = 0
	for d: int in 4:
		var link: int = n.links[d]
		var other: PathNode = paths.node(link)
		if other == null or other.kind != PathNode.KIND_PATH:
			continue
		# Inside its zone it keeps to the zone's cells.
		if zoned and inside and not in_zone(m, other.tile):
			if leave_to == 0:
				leave_to = link
			continue
		if link == m.from_node:
			back = link
			continue
		_exit_buf[count] = link
		count += 1
	if count == 0:
		if back != 0:
			_move(park, m, back, now)
		elif leave_to != 0:
			# The only zone piece here leads nowhere in the zone: a step out,
			# and the way back in, so it walks by its zone.
			_move(park, m, leave_to, now)
		else:
			_hold(m, now)
			_schedule(m, now + 2 * SECOND)
		return
	var pick: int = park.rng.stream(RngStreams.STAFF).randi_range(0, count - 1)
	_move(park, m, _exit_buf[pick], now)


## The steps from the member to the nearest path piece in its zone, by a
## search over the paths (lower node id first at each distance). When no
## piece it can reach is in the zone, the steps to the piece nearest to the
## zone (QA 2026-12-23 finding 8), so it waits by its zone and never stands
## still far away. Empty when it is already there.
func _route_to_zone(park: Park, m: StaffMember) -> PackedInt32Array:
	var paths: PathGraph = park.world.paths
	var parent: Dictionary[int, int] = {m.node: 0}
	var level: PackedInt32Array = PackedInt32Array([m.node])
	var visited: int = 0
	var near_id: int = m.node
	var near_d: int = _zone_distance(m, paths.node(m.node).tile)
	while not level.is_empty() and visited <= SEARCH_NODES:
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
		next_level.sort()
		for node_id: int in next_level:
			var tile: Vector2i = paths.node(node_id).tile
			if in_zone(m, tile):
				return _route_back(parent, node_id, m.node)
			var near: int = _zone_distance(m, tile)
			if near < near_d:
				near_d = near
				near_id = node_id
		level = next_level
	if near_id == m.node:
		return PackedInt32Array()
	return _route_back(parent, near_id, m.node)


## The steps from start to node_id along a search's parents.
static func _route_back(parent: Dictionary[int, int], node_id: int, start: int) -> PackedInt32Array:
	var route: PackedInt32Array = PackedInt32Array()
	var at: int = node_id
	while at != start:
		route.append(at)
		at = parent[at]
	route.reverse()
	return route


## The squared distance in tiles from a tile to the nearest cell of the
## member's zone, 0 inside it. Pure.
static func _zone_distance(m: StaffMember, tile: Vector2i) -> int:
	var best: int = -1
	for code: int in m.zone:
		var x0: int = (code % ZONE_ROW) * ZONE_CELL
		var y0: int = (code / ZONE_ROW) * ZONE_CELL
		var dx: int = maxi(0, maxi(x0 - tile.x, tile.x - (x0 + ZONE_CELL - 1)))
		var dy: int = maxi(0, maxi(y0 - tile.y, tile.y - (y0 + ZONE_CELL - 1)))
		var d: int = dx * dx + dy * dy
		if best < 0 or d < best:
			best = d
	return maxi(0, best)


## The steps from a member standing on a queue line, along the line, to the
## nearest ordinary path piece (lower node id first at each distance), or
## empty when the line touches no path.
func _route_off_queue(park: Park, m: StaffMember) -> PackedInt32Array:
	var paths: PathGraph = park.world.paths
	var parent: Dictionary[int, int] = {m.node: 0}
	var level: PackedInt32Array = PackedInt32Array([m.node])
	var visited: int = 0
	while not level.is_empty() and visited <= SEARCH_NODES:
		var next_level: PackedInt32Array = PackedInt32Array()
		var found: int = 0
		for node_id: int in level:
			var n: PathNode = paths.node(node_id)
			if n.kind != PathNode.KIND_QUEUE:
				continue
			for d: int in 4:
				var link: int = n.links[d]
				if link == 0 or parent.has(link):
					continue
				var other: PathNode = paths.node(link)
				if other == null or other.kind == PathNode.KIND_ROAD:
					continue
				parent[link] = node_id
				next_level.append(link)
				visited += 1
				if other.kind == PathNode.KIND_PATH and (found == 0 or link < found):
					found = link
		if found != 0:
			var route: PackedInt32Array = PackedInt32Array()
			var at: int = found
			while at != m.node:
				route.append(at)
				at = parent[at]
			route.reverse()
			return route
		next_level.sort()
		level = next_level
	return PackedInt32Array()


# ---------------------------------------------------------------- walking to work


func _walk_on(park: Park, m: StaffMember, now: int) -> void:
	if m.node == m.job_node and m.route.is_empty():
		_start_work(park, m, now)
		return
	if m.job == "train" and m.job_node != park.world.gate_node:
		# The entrance moved since the order.
		m.job_node = park.world.gate_node
	if m.kind == "mechanic" or m.job == "train":
		var paths: PathGraph = park.world.paths
		var next: int = paths.next_step(m.node, m.job_node)
		if next == 0 or paths.node(next) == null:
			var d: int = paths.distance(m.node, m.job_node)
			if d == PathGraph.UNKNOWN:
				paths.request(m.job_node)
				_hold(m, now)
				_schedule(m, now + SECOND)
				return
			if m.job == "train":
				# No walk to the entrance: park staff take it there.
				_rescue(park, m, now)
				return
			_give_up(park, m, now)
			return
		_move(park, m, next, now)
		return
	if m.route.is_empty():
		_give_up(park, m, now)
		return
	var step: int = m.route[0]
	var here: PathNode = park.world.paths.node(m.node)
	if park.world.paths.node(step) == null or not here.links.has(step):
		_give_up(park, m, now)
		return
	m.route.remove_at(0)
	_move(park, m, step, now)


func _give_up(park: Park, m: StaffMember, now: int) -> void:
	_release(park, m)
	m.next_search = now + SECOND
	_hold(m, now)
	_schedule(m, now + 1)


## The mechanic on its way to this ride, or at work on it, drops the job and
## wanders on from where it is (the ride moved, RideMove). The ride's claim
## goes too.
func recall(park: Park, r: Ride) -> void:
	var m: StaffMember = member(r.mechanic)
	r.mechanic = 0
	if m == null or m.kind != "mechanic" or m.job_target != r.id or not (m.job == "inspect" or m.job == "repair"):
		return
	var now: int = park.clock.tick
	var working: bool = m.state == StaffMember.State.WORKING
	_release(park, m)
	if working:
		_hold(m, now)
	if m.wake_tick < 0:
		_schedule(m, now + 1)


## Drops the job, and the ride claim if it held one.
func _release(park: Park, m: StaffMember) -> void:
	if m.kind == "handyman" and m.job != "":
		_released += 1
	if m.kind == "mechanic" and m.job_target != 0:
		var r: Ride = park.rides.ride(m.job_target)
		if r != null and r.mechanic == m.id:
			r.mechanic = 0
	m.job = ""
	m.job_target = 0
	m.job_node = 0
	m.route = PackedInt32Array()
	m.state = StaffMember.State.WANDERING


func _work_ticks(m: StaffMember, seconds: int) -> int:
	return maxi(1, seconds * SECOND * WORK_PERCENT[clampi(m.level, 1, 3) - 1] / 100)


func _start_work(park: Park, m: StaffMember, now: int) -> void:
	if m.job == "train":
		# Off duty for a day: it leaves the park at the entrance.
		_hold(m, now)
		m.state = StaffMember.State.WORKING
		m.work_end = now + TRAIN_TICKS
		if covers(m):
			_set_cover(park, m, Vector2i(-1, -1))
		_schedule(m, m.work_end)
		return
	var seconds: int = 0
	match m.job:
		"sweep":
			var n: PathNode = park.world.paths.node(m.job_target)
			if n != null and _sweep_work(m, n):
				seconds = SWEEP_S
		"empty_bin":
			var n: PathNode = park.world.paths.node(m.job_target / 4)
			if n != null and n.items[m.job_target % 4] != "" and n.item_broken[m.job_target % 4] == 0 and n.item_fill[m.job_target % 4] > 0:
				seconds = EMPTY_BIN_S
		"repair_item":
			if park.world.item_broken(m.job_target / 4, m.job_target % 4):
				seconds = REPAIR_ITEM_S
		"water":
			if park.grounds.needs(park.grounds.tile_of(m.job_target * 2), Grounds.JOB_WATER):
				seconds = WATER_S
		"mow":
			if park.grounds.needs(park.grounds.tile_of(m.job_target * 2), Grounds.JOB_MOW):
				seconds = MOW_S
		"repair":
			var r: Ride = park.rides.ride(m.job_target)
			if r != null and r.state == Ride.State.BROKEN and r.mechanic == m.id:
				seconds = park.rides.repair_seconds(r)
		"inspect":
			var r: Ride = park.rides.ride(m.job_target)
			if r != null and r.mechanic == m.id and r.state != Ride.State.BROKEN:
				seconds = INSPECT_S
	if seconds <= 0:
		# The job went away meanwhile (DESIGN 12.3: a fixed ride sends it back).
		_give_up(park, m, now)
		return
	_hold(m, now)
	m.state = StaffMember.State.WORKING
	m.work_end = now + _work_ticks(m, seconds)
	_schedule(m, m.work_end)


func _finish_job(park: Park, m: StaffMember, now: int) -> void:
	if m.job == "train":
		_back_from_training(park, m, now)
		return
	match m.job:
		"sweep":
			var n: PathNode = park.world.paths.node(m.job_target)
			if n != null:
				# Only what its duties cover (DESIGN 12.2).
				if m.duties & DUTY_LITTER != 0:
					park.world.add_litter(n.id, -n.litter)
				if m.duties & DUTY_VOMIT != 0:
					park.world.add_vomit(n.id, -n.vomit)
		"empty_bin":
			var n: PathNode = park.world.paths.node(m.job_target / 4)
			if n != null:
				n.item_fill[m.job_target % 4] = 0
		"repair_item":
			repair_item(park, m.job_target / 4, m.job_target % 4, m.id)
		"water":
			park.grounds.water(park, park.grounds.tile_of(m.job_target * 2))
		"mow":
			park.grounds.mow(park, park.grounds.tile_of(m.job_target * 2))
		"repair":
			var r: Ride = park.rides.ride(m.job_target)
			if r != null and r.mechanic == m.id:
				park.rides.finish_repair(park, r)
		"inspect":
			var r: Ride = park.rides.ride(m.job_target)
			if r != null and r.mechanic == m.id:
				park.rides.finish_inspection(park, r)
	m.jobs_done += 1
	m.job = ""
	m.job_target = 0
	m.job_node = 0
	m.state = StaffMember.State.WANDERING
	m.next_search = now
	if m.kind == "handyman":
		_find_handyman_job(park, m, now)
	elif m.kind == "mechanic":
		_find_inspection(park, m, now)
	if m.wake_tick < 0:
		_schedule(m, now + 1)


## Training day over: one level up, back at the entrance, wage raised.
func _back_from_training(park: Park, m: StaffMember, now: int) -> void:
	m.level = mini(m.level + 1, 3)
	m.job = ""
	m.job_target = 0
	m.job_node = 0
	m.route = PackedInt32Array()
	m.state = StaffMember.State.WANDERING
	m.next_search = now
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	if gate != null:
		m.node = gate.id
		m.from_node = gate.id
		m.seg_a = gate.center()
		m.seg_b = m.seg_a
		m.seg_t0 = now
		m.seg_t1 = now
		if covers(m):
			_set_cover(park, m, gate.tile)
	park.events.push("staff.trained", {"id": m.id, "level": m.level})
	_schedule(m, now + 1)


# ---------------------------------------------------------------- mechanics


## DESIGN 12.3: each broken ride, in the order it broke, calls the nearest
## mechanic who is not repairing. An inspecting mechanic drops its inspection.
func _answer_calls(park: Park, now: int) -> void:
	var calls: PackedInt32Array = park.rides.rides_needing_repair()
	if calls.is_empty():
		return
	var paths: PathGraph = park.world.paths
	for ride_id: int in calls:
		var r: Ride = park.rides.ride(ride_id)
		if r == null:
			continue
		# The exit first (DESIGN 9.11). When no mechanic can walk there (its
		# path was cut), any other way in will do: the entrance's path, then
		# another station's.
		var best: StaffMember = null
		var spot: int = 0
		for node_id: int in park.rides.work_nodes(park, r):
			# DESIGN 12.3: a zoned mechanic whose zone holds the spot, else
			# one with no zone, else any free mechanic.
			var spot_tile: Vector2i = paths.node(node_id).tile
			_unknown = false
			best = _nearest_free_mechanic(paths, node_id, spot_tile, 0)
			# A pass with a distance not known yet waits for its field, so a
			# better placed mechanic is never skipped.
			if best == null and not _unknown:
				best = _nearest_free_mechanic(paths, node_id, spot_tile, 1)
			if best == null and not _unknown:
				best = _nearest_free_mechanic(paths, node_id, spot_tile, 2)
			if _unknown:
				paths.request(node_id)
			if best != null or _unknown:
				spot = node_id
				break
		if best == null:
			continue
		var was_working: bool = best.state == StaffMember.State.WORKING
		_release(park, best)
		best.job = "repair"
		best.job_target = r.id
		best.job_node = spot
		best.state = StaffMember.State.WALKING
		r.mechanic = best.id
		_set_off(best, now, was_working)


## The nearest mechanic that is not repairing or training, by walking
## distance, lower id on a tie. pass 0: zoned with the exit tile in its zone;
## 1: no zone; 2: any. Sets _unknown when a distance is not known yet.
func _nearest_free_mechanic(paths: PathGraph, exit_node: int, exit_tile: Vector2i, pass_index: int) -> StaffMember:
	var best: StaffMember = null
	var best_d: int = 0
	for id: int in ids:
		var m: StaffMember = by_id[id]
		if m.kind != "mechanic" or m.job == "repair" or m.job == "train":
			continue
		if pass_index == 0 and (m.zone.is_empty() or not in_zone(m, exit_tile)):
			continue
		if pass_index == 1 and not m.zone.is_empty():
			continue
		var d: int = paths.distance(m.node, exit_node)
		if d == PathGraph.UNKNOWN:
			_unknown = true
			continue
		if d < 0:
			continue
		if best == null or d < best_d:
			best = m
			best_d = d
	return best


## Starts walking to a new job. A member mid-step finishes the step first, so
## it never cuts a corner; one stopped at work starts at once.
func _set_off(m: StaffMember, now: int, was_working: bool) -> void:
	if was_working:
		_hold(m, now)
	if m.wake_tick < 0:
		_schedule(m, now + 1)


## An idle mechanic takes the most overdue inspection it can reach.
func _find_inspection(park: Park, m: StaffMember, now: int) -> void:
	var paths: PathGraph = park.world.paths
	for ride_id: int in park.rides.rides_due_inspection(park):
		var r: Ride = park.rides.ride(ride_id)
		if r.exit_node == 0 or paths.node(r.exit_node) == null:
			continue
		if not in_zone(m, paths.node(r.exit_node).tile):
			continue
		var d: int = paths.distance(m.node, r.exit_node)
		if d == PathGraph.UNKNOWN:
			paths.request(r.exit_node)
			continue
		if d < 0:
			continue
		m.job = "inspect"
		m.job_target = r.id
		m.job_node = r.exit_node
		m.state = StaffMember.State.WALKING
		r.mechanic = m.id
		_set_off(m, now, false)
		return


# ---------------------------------------------------------------- handymen


## DESIGN 12.2: a search out from the handyman over the paths. The nearest
## job wins, but a higher priority job within 15 tiles beats a nearer lower
## one. Ties: lower tile y, then x. Jobs another handyman holds are skipped.
func _find_handyman_job(park: Park, m: StaffMember, now: int) -> void:
	m.next_search = now + SEARCH_EVERY
	var paths: PathGraph = park.world.paths
	if paths.node(m.node) == null:
		return
	_grounds = park.grounds
	_world = park.world
	var log_size: int = -1 if park.log_full else park.command_log.size()
	if m.quiet[0] == park.guests.dirt_made and m.quiet[1] == paths.version and m.quiet[2] == log_size and m.quiet[3] == _released and log_size >= 0:
		return
	_taken.clear()
	for id: int in ids:
		var other: StaffMember = by_id[id]
		if other.id != m.id and other.kind == "handyman" and other.job != "":
			_taken[_job_key(other.job, other.job_target)] = true
	# A plain pass over the nodes is far cheaper than the search, and in a
	# clean park (or one where every job is taken) it is all that runs.
	if not _any_open_job(park.world, m):
		_set_quiet(park, m, log_size)
		return
	var parent: Dictionary[int, int] = {m.node: 0}
	var level: PackedInt32Array = PackedInt32Array([m.node])
	var depth: int = 0
	var visited: int = 0
	_in_line.clear()
	_near_job[0] = -1
	_far_job[0] = -1
	var cut_short: bool = false
	while not level.is_empty():
		for node_id: int in level:
			_offer_jobs(m, paths.node(node_id), depth)
		if _near_job[0] >= 0 and (depth >= PRIORITY_REACH or _near_job[0] == JOB_VOMIT):
			break
		if _near_job[0] < 0 and _far_job[0] >= 0:
			break
		var next_level: PackedInt32Array = PackedInt32Array()
		for node_id: int in level:
			var n: PathNode = paths.node(node_id)
			# Queue tiles are swept like any other (DESIGN 12.2): the search
			# walks into a line from either end, along it, and not out of it.
			var closed: bool = _in_line.has(node_id)
			for d: int in 4:
				var link: int = n.links[d]
				if link == 0 or parent.has(link):
					continue
				var other: PathNode = paths.node(link)
				if other == null or other.kind == PathNode.KIND_ROAD:
					continue
				var to_queue: bool = other.kind == PathNode.KIND_QUEUE
				if closed and not to_queue:
					continue
				parent[link] = node_id
				if to_queue and (closed or n.kind != PathNode.KIND_QUEUE):
					_in_line[link] = true
				next_level.append(link)
				visited += 1
		if visited > SEARCH_NODES:
			cut_short = true
			break
		next_level.sort()
		level = next_level
		depth += 1
	var job: PackedInt32Array = _near_job if _near_job[0] >= 0 else _far_job
	if job[0] < 0:
		if not cut_short:
			_set_quiet(park, m, log_size)
		return
	# job: [priority, depth, tile y, tile x, kind, target, node]
	var target_node: int = job[6]
	var route: PackedInt32Array = PackedInt32Array()
	var at: int = target_node
	while at != m.node:
		route.append(at)
		at = parent[at]
	route.reverse()
	m.job = ["sweep", "empty_bin", "repair_item", "water", "mow"][job[4]]
	m.job_target = job[5]
	m.job_node = target_node
	m.route = route
	m.state = StaffMember.State.WALKING
	_set_off(m, now, false)


func _set_quiet(park: Park, m: StaffMember, log_size: int) -> void:
	m.quiet[0] = park.guests.dirt_made
	m.quiet[1] = park.world.paths.version
	m.quiet[2] = log_size
	m.quiet[3] = _released


## True when some path node has litter, vomit, a bin over half full or a
## broken item that no other handyman holds. Pure.
func _any_open_job(world: World, m: StaffMember) -> bool:
	if m.duties & (DUTY_WATER | DUTY_MOW) != 0 and _grounds_job_open(world, m):
		return true
	if m.duties & DUTY_REPAIR != 0:
		for key: int in world.broken_items():
			var n: PathNode = world.paths.node(key / 4)
			if n != null and n.kind != PathNode.KIND_ROAD and in_zone(m, n.tile) and not _taken.has(REPAIR_KEY_BASE + key):
				return true
	var paths: PathGraph = world.paths
	var half: int = BIN_SIZE / 2
	var bins: bool = m.duties & DUTY_BINS != 0
	for node_id: int in paths.ids:
		var n: PathNode = paths.nodes[node_id]
		if _sweep_work(m, n) and not _taken.has(-node_id) and in_zone(m, n.tile):
			return true
		var fill: PackedInt32Array = n.item_fill
		if bins and (fill[0] > half or fill[1] > half or fill[2] > half or fill[3] > half) and in_zone(m, n.tile):
			for edge: int in 4:
				if fill[edge] > half and n.items[edge] != "" and n.item_broken[edge] == 0 and not _taken.has(node_id * 4 + edge):
					return true
	return false


## The grounds have new jobs (a day's end): every handyman looks again.
func grounds_changed() -> void:
	_released += 1


## True when a bed or grass job this handyman may do is free. Pure.
func _grounds_job_open(world: World, m: StaffMember) -> bool:
	if _grounds == null:
		return false
	var list: PackedInt32Array = _grounds.job_list()
	var i: int = 0
	while i < list.size():
		var code: int = list[i + 1]
		var water: bool = code % 2 == Grounds.JOB_WATER
		var n: PathNode = world.paths.node(list[i])
		i += 2
		if n == null or m.duties & (DUTY_WATER if water else DUTY_MOW) == 0 or not in_zone(m, n.tile):
			continue
		if not _taken.has((WATER_KEY_BASE if water else MOW_KEY_BASE) + code / 2):
			return true
	return false


## Sweep jobs use the node id, bin jobs the bin key (node * 4 + edge), kept
## apart by sign. Repairs use the item key above REPAIR_KEY_BASE.
func _job_key(job: String, target: int) -> int:
	if job == "sweep":
		return -target
	if job == "repair_item":
		return REPAIR_KEY_BASE + target
	if job == "water":
		return WATER_KEY_BASE + target
	if job == "mow":
		return MOW_KEY_BASE + target
	return target


## True when the node holds dirt this handyman's duties sweep. Pure.
func _sweep_work(m: StaffMember, n: PathNode) -> bool:
	return (n.vomit > 0 and m.duties & DUTY_VOMIT != 0) or (n.litter > 0 and m.duties & DUTY_LITTER != 0)


## Puts the node's jobs into the two running bests: only jobs inside the
## handyman's zone and on its duties (DESIGN 12.2, 12.7).
func _offer_jobs(m: StaffMember, n: PathNode, depth: int) -> void:
	if not in_zone(m, n.tile):
		return
	if _sweep_work(m, n) and not _taken.has(-n.id):
		var vomit: bool = n.vomit > 0 and m.duties & DUTY_VOMIT != 0
		# Urgent where guests see 3 or more pieces within 2 tiles (12.2), the
		# same window sum they react to (World.litter_near).
		var urgent: bool = n.litter >= 3 or (_world != null and _world.litter_near(n.id) >= 3)
		var priority: int = JOB_VOMIT if vomit else (JOB_LITTER_3 if urgent else JOB_LITTER)
		_offer(priority, depth, n, FOUND_SWEEP, n.id)
	# On a queue tile it sweeps and repairs a broken queue screen; a queue
	# holds no bins (WorldArea).
	for edge: int in 4:
		if n.items[edge] == "":
			continue
		var key: int = n.id * 4 + edge
		if n.item_broken[edge] != 0:
			if m.duties & DUTY_REPAIR != 0 and not _taken.has(REPAIR_KEY_BASE + key):
				_offer(JOB_REPAIR_ITEM, depth, n, FOUND_REPAIR, key)
			continue
		var fill: int = n.item_fill[edge]
		if fill * 2 <= BIN_SIZE or _taken.has(key) or m.duties & DUTY_BINS == 0:
			continue
		_offer(JOB_FULL_BIN if fill >= BIN_SIZE else JOB_HALF_BIN, depth, n, FOUND_BIN, key)
	# Beds and grass within one tile of the piece (11.8, 12.2).
	if _grounds != null and m.duties & (DUTY_WATER | DUTY_MOW) != 0:
		for code: int in _grounds.jobs_at(n.id):
			var water: bool = code % 2 == Grounds.JOB_WATER
			if m.duties & (DUTY_WATER if water else DUTY_MOW) == 0:
				continue
			if _taken.has((WATER_KEY_BASE if water else MOW_KEY_BASE) + code / 2):
				continue
			_offer(JOB_WATER if water else JOB_MOW, depth, n, FOUND_WATER if water else FOUND_MOW, code / 2)


## Near: priority, then distance, then tile y, x, target. Far: distance
## first, then priority. Neither allocates.
func _offer(priority: int, depth: int, n: PathNode, kind: int, target: int) -> void:
	if depth <= PRIORITY_REACH and _beats(_near_job, priority, depth, n, target, true):
		_fill_job(_near_job, priority, depth, n, kind, target)
	if _beats(_far_job, priority, depth, n, target, false):
		_fill_job(_far_job, priority, depth, n, kind, target)


func _beats(best: PackedInt32Array, priority: int, depth: int, n: PathNode, target: int, by_priority: bool) -> bool:
	if best[0] < 0:
		return true
	var first: int = priority if by_priority else depth
	var best_first: int = best[0] if by_priority else best[1]
	if first != best_first:
		return first < best_first
	var second: int = depth if by_priority else priority
	var best_second: int = best[1] if by_priority else best[0]
	if second != best_second:
		return second < best_second
	if n.tile.y != best[2]:
		return n.tile.y < best[2]
	if n.tile.x != best[3]:
		return n.tile.x < best[3]
	return target < best[5]


func _fill_job(job: PackedInt32Array, priority: int, depth: int, n: PathNode, kind: int, target: int) -> void:
	job[0] = priority
	job[1] = depth
	job[2] = n.tile.y
	job[3] = n.tile.x
	job[4] = kind
	job[5] = target
	job[6] = n.id


# ---------------------------------------------------------------- save


func to_dict() -> Dictionary:
	var members: Array = []
	for id: int in ids:
		var m: StaffMember = by_id[id]
		var entry: Dictionary = {
			"id": m.id, "kind": m.kind, "name": m.name, "state": int(m.state), "job": m.job,
			"job_target": m.job_target, "node": m.node, "from_node": m.from_node,
			"seg_a": CheckedRead.vec3_out(m.seg_a), "seg_b": CheckedRead.vec3_out(m.seg_b),
			"seg_t0": m.seg_t0, "seg_t1": m.seg_t1, "work_end": m.work_end, "level": m.level,
			"hired_tick": m.hired_tick, "jobs_done": m.jobs_done, "wake_tick": m.wake_tick,
			"job_node": m.job_node, "route": Array(m.route), "next_search": m.next_search,
			"cover": [m.cover.x, m.cover.y, m.cover_r],
			"zone": Array(m.zone), "duties": m.duties, "zone_retry": m.zone_retry,
		}
		# Entertainers only, so other staff save as before.
		if m.kind == "entertainer":
			entry["costume"] = m.costume
		members.append(entry)
	var ticks: Array = _wheel.keys()
	ticks.sort()
	var wheel_out: Array = []
	for t: int in ticks:
		var list: Array = []
		for id: int in _wheel[t]:
			var m: StaffMember = by_id.get(id)
			if m != null and m.wake_tick == t and not list.has(id):
				list.append(id)
		if not list.is_empty():
			wheel_out.append([t, list])
	return {"version": SAVE_VERSION, "next_id": next_id, "members": members, "wheel": wheel_out, "vandalism": vandalism}


func from_dict(park: Park, data: Dictionary) -> bool:
	if not (data.get("members") is Array) or (data["members"] as Array).size() > MAX_STAFF:
		return false
	by_id = {}
	ids = PackedInt32Array()
	_wheel = {}
	_cover = PackedInt32Array()
	_cheer = PackedInt32Array()
	_cover_w = 0
	_cover_h = 0
	# Format 2 and older saves have no vandalism and no guards.
	vandalism = CheckedRead.bool_at(data, "vandalism", false)
	var last_id: int = 0
	var T: int = CheckedRead.MAX_TICK
	var I: int = CheckedRead.MAX_ID
	for entry: Variant in data["members"]:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry
		var m: StaffMember = StaffMember.new()
		m.id = CheckedRead.int_at(d, "id", 1, I, 0)
		m.kind = CheckedRead.text_at(d, "kind", "")
		if m.id <= last_id or not (KINDS.has(m.kind) or LATER_KINDS.has(m.kind)):
			continue
		last_id = m.id
		m.name = CheckedRead.text_at(d, "name", "Staff")
		m.state = CheckedRead.int_at(d, "state", 0, StaffMember.State.WORKING, 0) as StaffMember.State
		m.job = CheckedRead.text_at(d, "job", "")
		if not ["", "sweep", "empty_bin", "repair_item", "repair", "inspect", "train", "water", "mow"].has(m.job):
			m.job = ""
		m.job_target = CheckedRead.int_at(d, "job_target", 0, I, 0)
		m.node = CheckedRead.int_at(d, "node", 0, I, 0)
		m.from_node = CheckedRead.int_at(d, "from_node", 0, I, 0)
		m.seg_a = CheckedRead.vec3_at(d, "seg_a", Vector3.ZERO)
		m.seg_b = CheckedRead.vec3_at(d, "seg_b", m.seg_a)
		m.seg_t0 = CheckedRead.int_at(d, "seg_t0", 0, T, 0)
		m.seg_t1 = CheckedRead.int_at(d, "seg_t1", 0, T, m.seg_t0)
		m.work_end = CheckedRead.int_at(d, "work_end", 0, T, 0)
		m.level = CheckedRead.int_at(d, "level", 1, 3, 1)
		m.hired_tick = CheckedRead.int_at(d, "hired_tick", 0, T, 0)
		m.jobs_done = CheckedRead.int_at(d, "jobs_done", 0, I, 0)
		m.wake_tick = CheckedRead.int_at(d, "wake_tick", -1, T, -1)
		m.job_node = CheckedRead.int_at(d, "job_node", 0, I, 0)
		m.route = CheckedRead.ints_at(d, "route", 1, I, SEARCH_NODES)
		m.next_search = CheckedRead.int_at(d, "next_search", 0, T, 0)
		var cover: PackedInt32Array = CheckedRead.ints_at(d, "cover", -1, World.MAX_SIZE, 3)
		if m.kind == "security" and cover.size() == 3 and cover[0] >= 0 and cover[1] >= 0 and cover[2] >= 1:
			m.cover = Vector2i(cover[0], cover[1])
			m.cover_r = mini(cover[2], GUARD_RADIUS[2])
		elif m.kind == "entertainer" and cover.size() == 3 and cover[0] >= 0 and cover[1] >= 0 and CHEER_RADIUS.has(cover[2]):
			m.cover = Vector2i(cover[0], cover[1])
			m.cover_r = cover[2]
		# Format 3 and older saves have no zones (the whole park) and every
		# duty on.
		var zone: PackedInt32Array = CheckedRead.ints_at(d, "zone", 0, ZONE_ROW * ZONE_ROW - 1, MAX_ZONE_CELLS)
		zone.sort()
		for code: int in zone:
			if m.zone.is_empty() or m.zone[m.zone.size() - 1] != code:
				m.zone.append(code)
		m.duties = CheckedRead.int_at(d, "duties", 0, ALL_DUTIES, ALL_DUTIES)
		m.zone_retry = CheckedRead.int_at(d, "zone_retry", 0, T, 0)
		# Format 5 saves from before costumes: the plain bear.
		var costume: String = CheckedRead.text_at(d, "costume", PLAIN_COSTUME)
		m.costume = costume if m.kind == "entertainer" and COSTUMES.has(costume) else PLAIN_COSTUME
		by_id[m.id] = m
		ids.append(m.id)
	next_id = maxi(last_id + 1, CheckedRead.int_at(data, "next_id", 1, I, 1))
	for pair: Variant in CheckedRead.array_at(data, "wheel"):
		if not (pair is Array) or (pair as Array).size() != 2 or not CheckedRead.is_int_in(pair[0], 0, T) or not (pair[1] is Array):
			continue
		var t: int = int(pair[0])
		for value: Variant in pair[1]:
			if not CheckedRead.is_int_in(value, 1, I):
				continue
			var m: StaffMember = by_id.get(int(value))
			if m == null or m.wake_tick != t:
				continue
			var bucket: Array = _wheel.get(t, [])
			if not bucket.has(m.id):
				bucket.append(m.id)
				_wheel[t] = bucket
	for id: int in ids:
		var m: StaffMember = by_id[id]
		if m.wake_tick >= 0 and not (_wheel.has(m.wake_tick) and (_wheel[m.wake_tick] as Array).has(id)):
			_schedule(m, maxi(m.wake_tick, park.clock.tick))
	_fit_cover(park)
	return true
