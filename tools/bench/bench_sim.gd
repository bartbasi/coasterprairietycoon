# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Headless simulation benchmark (ARCHITECTURE 16, brief section 6).
##
## Builds a big busy park on a flat 128 x 128 map through commands only:
## 8 coasters (the reference coaster of data/balance), 20 flat rides with
## queues, 25 stalls and facilities, benches, bins and lamps, garden beds and
## trees, and 20 staff. The scenario turns on vandalism, the live park rating,
## gardens, the night rules and the weather. Guests are let in at the gate up
## to the target (2,000) and kept there. Then it times one game month of ticks
## (9,600, so a month end and eight day ends are in it) and prints the mean,
## the 50th, 95th and 99th percentile, the worst tick, the share of each part
## of the tick, and the ten slowest ticks with their parts. Last it times the
## ticks after a few build commands with the guests in the park.
##
## The bench runs the game's own tick. Park.probe times each part and a
## GuestStore that only adds timers (TimedGuests) times the guests' work by
## state. The simulation itself never reads the clock.
##
## Run from the repo root (about a minute and a half):
##   timeout 900 godot --headless --path . --script res://tools/bench/bench_sim.gd
##   timeout 900 godot --headless --path . --script res://tools/bench/bench_sim.gd -- --guests=2000 --seed=1 --ticks=9600 --report
## --report also writes the lines to docs/bench/<date>-sim.md. --groups lets the
## guests come in groups (DESIGN 7.18).
## Exit code 0: every budget held. 1: a budget was missed. 2: the park could
## not be built or never held the guests.
##
## The default Godot binary is an editor build, so the numbers are pessimistic
## against an exported release build.

@warning_ignore_start("integer_division")

const MAP_SIZE: int = 128
const BASE: int = 4
const GATE: Vector2i = Vector2i(64, 124)
const SPINE_X: int = 64
## Street rows. Coasters stand north of each street, flat rides south.
const STREETS: PackedInt32Array = [18, 50, 82, 114]
## Coaster stations (x) in each band; the track runs 30 tiles west and 23 east.
const COASTER_X: PackedInt32Array = [34, 98]
const FLAT_IDS: PackedStringArray = ["carousel", "spinning_cups", "swinging_ship", "bumper_cars", "big_wheel",
	"twisting_arm", "swing_tower", "haunted_house", "motion_simulator", "spiral_slide"]
const STALL_IDS: PackedStringArray = ["burger_stall", "soft_drink_stall", "fries_stall", "restroom", "ice_cream_stall",
	"info_kiosk", "first_aid", "cash_machine"]
const STAFF: Dictionary = {"handyman": 10, "mechanic": 5, "security": 3, "entertainer": 2}
const FLAT_COUNT: int = 20
const STALL_COUNT: int = 25
## Budgets per tick on this PC, set by the lead for the 2026-12-23 pass.
const BUDGET_MEAN_MS: float = 2.5
const BUDGET_WORST_MS: float = 15.0

## The parts of a tick, in Park.tick order (Park.probe).
const PARTS: PackedStringArray = Park.PROBE_PARTS

var _target_guests: int = 2000
var _seed: int = 1
var _ticks: int = 9600
var _report: bool = false
## --groups: guests come in groups (DESIGN 7.18).
var _groups: bool = false
var _lines: PackedStringArray = PackedStringArray()
var _failures: Dictionary[String, int] = {}

## Microseconds per part for the tick being timed, and totals for the run.
var _part_now: PackedInt64Array = PackedInt64Array()
var _part_total: PackedInt64Array = PackedInt64Array()
var _part_worst: PackedInt64Array = PackedInt64Array()
## When the last part of the timed tick ended (_on_part).
var _probe_last: int = 0
var _state_names: PackedStringArray = PackedStringArray()


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--guests="):
			_target_guests = clampi(int(arg.get_slice("=", 1)), 1, 20000)
		elif arg.begins_with("--seed="):
			_seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--ticks="):
			_ticks = clampi(int(arg.get_slice("=", 1)), 100, 200000)
		elif arg == "--report":
			_report = true
		elif arg == "--groups":
			_groups = true
	quit(_run())


func _run() -> int:
	var started_ms: int = Time.get_ticks_msec()
	_part_now.resize(PARTS.size())
	_part_total.resize(PARTS.size())
	_part_worst.resize(PARTS.size())
	for key: String in Guest.State.keys():
		_state_names.append(key)
	var library: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(library, _seed)
	var timed: TimedGuests = TimedGuests.new()
	park.guests = timed
	park.scenario.start(park, _scenario())
	var built: Dictionary = _build(park)
	_say("# Simulation benchmark, %s" % Time.get_date_string_from_system())
	_say("")
	_say("- Godot: %s, %s build" % [Engine.get_version_info().get("string", "unknown"), "debug or editor" if OS.is_debug_build() else "release"])
	_say("- CPU: %s, %d logical cores" % [OS.get_processor_name(), OS.get_processor_count()])
	_say("- Seed %d, target guests %d, timed ticks %d, groups %s" % [_seed, _target_guests, _ticks, "on" if _groups else "off"])
	_say("- Built: %d coasters open of 8, %d flat rides of %d, %d stalls of %d, %d path items, %d scenery, %d staff, %d path pieces" % [
		built["coasters"], built["flats"], FLAT_COUNT, built["stalls"], STALL_COUNT, built["items"], built["scenery"],
		park.staff.ids.size(), park.world.paths.ids.size()])
	if not _failures.is_empty():
		var keys: Array = _failures.keys()
		keys.sort()
		var parts: PackedStringArray = PackedStringArray()
		for k: Variant in keys:
			parts.append("%s x%d" % [str(k), _failures[k]])
		_say("- Commands that failed: %s" % ", ".join(parts))
	if int(built["coasters"]) < 6 or int(built["flats"]) < 15:
		_say("Result: the park could not be built.")
		_write_report()
		return 2
	# Guests come in at the gate, at most 2 a tick, up to the target, then
	# a game day to spread out.
	var warm_ticks: int = 0
	while warm_ticks < 6000 and (park.guests.in_park < _target_guests or warm_ticks < _target_guests / 2 + SimClock.TICKS_PER_DAY):
		_top_up(park)
		park.tick()
		park.events.drain()
		warm_ticks += 1
	_say("- Warm-up: %d ticks, %d guests in the park, %.1f s so far" % [warm_ticks, park.guests.in_park, float(Time.get_ticks_msec() - started_ms) / 1000.0])
	_say("")
	if park.guests.in_park < _target_guests * 9 / 10:
		_say("Result: the park never held the guests.")
		_write_report()
		return 2
	# The timed run: the parts through the probe, the guests by state from here.
	park.probe = _on_part
	timed.wake_by_state.fill(0)
	timed.second_by_state.fill(0)
	timed.second_by_role.fill(0)
	var times: PackedInt64Array = PackedInt64Array()
	times.resize(_ticks)
	var slow: Array[Dictionary] = []
	var guests_min: int = 1000000
	var guests_max: int = 0
	for i: int in _ticks:
		_top_up(park)
		var t0: int = Time.get_ticks_usec()
		var day_end: bool = park.clock.ends_day()
		var month_end: bool = park.clock.ends_month()
		_timed_tick(park)
		var dt: int = Time.get_ticks_usec() - t0
		times[i] = dt
		park.events.drain()
		guests_min = mini(guests_min, park.guests.in_park)
		guests_max = maxi(guests_max, park.guests.in_park)
		for p: int in PARTS.size():
			_part_total[p] += _part_now[p]
			_part_worst[p] = maxi(_part_worst[p], _part_now[p])
		if slow.size() < 10 or dt > int(slow[slow.size() - 1]["us"]):
			slow.append({"us": dt, "tick": park.clock.tick - 1, "parts": _part_now.duplicate(), "day_end": day_end, "month_end": month_end})
			slow.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["us"]) > int(b["us"]))
			if slow.size() > 10:
				slow.resize(10)
	var stats: Dictionary = _stats(times)
	_say("## %d ticks with %d to %d guests" % [_ticks, guests_min, guests_max])
	_say("")
	_say("| Mean ms | p50 ms | p95 ms | p99 ms | Worst ms | Ticks over 15 ms |")
	_say("|---|---|---|---|---|---|")
	_say("| %.3f | %.3f | %.3f | %.3f | %.3f | %d |" % [stats["mean"], stats["p50"], stats["p95"], stats["p99"], stats["worst"], stats["over"]])
	_say("")
	_say("At 4x the game runs 80 ticks a second: a mean of %.2f ms a tick is %.0f ms of every second." % [stats["mean"], float(stats["mean"]) * 80.0])
	_say("")
	# Two versions of the simulation that play the same give the same hash.
	_say("- State hash after the timed ticks: %s" % SaveStore.state_hash(park))
	_say("")
	_parts_table()
	_guest_table("Guests, movement and timer events (by state before the event)", timed.wake_by_state)
	_guest_table("Guests, once a second updates (by state)", timed.second_by_state)
	if _groups:
		_say("")
		for r: int in 3:
			var calls: int = timed.second_by_role[2 * r + 1]
			_say("- Once a second, %s: %d calls, %.1f us a call" % [["group followers", "waiting group members", "everyone else"][r], calls, float(timed.second_by_role[2 * r]) / float(maxi(1, calls))])
		_say("")
	_say("## The ten slowest ticks")
	_say("")
	_say("| Tick | ms | Day end | Month end | Biggest parts |")
	_say("|---|---|---|---|---|")
	for s: Dictionary in slow:
		_say("| %d | %.2f | %s | %s | %s |" % [s["tick"], float(s["us"]) / 1000.0, "yes" if s["day_end"] else "", "yes" if s["month_end"] else "", _biggest(s["parts"])])
	_say("")
	_build_hitches(park)
	_say("- Whole benchmark: %.1f s. Static memory at the end: %.1f MB." % [float(Time.get_ticks_msec() - started_ms) / 1000.0, float(OS.get_static_memory_usage()) / 1048576.0])
	var ok: bool = float(stats["mean"]) <= BUDGET_MEAN_MS and float(stats["worst"]) <= BUDGET_WORST_MS
	_say("")
	_say("Result: %s (budget: mean %.1f ms, worst %.1f ms on this PC)." % ["every budget held" if ok else "a budget was missed", BUDGET_MEAN_MS, BUDGET_WORST_MS])
	_write_report()
	return 0 if ok else 1


# The park ---------------------------------------------------------------------

func _scenario() -> ScenarioDef:
	var d: ScenarioDef = ScenarioDef.new()
	d.id = "bench_park"
	d.name = "Bench Park"
	d.map_size = Vector2i(MAP_SIZE, MAP_SIZE)
	d.map = {"base": BASE, "owned": [0, 0, MAP_SIZE - 1, MAP_SIZE - 1], "gate": {"x": GATE.x, "y": GATE.y, "dir": 2}}
	d.cash = 500000000
	d.guest_limit = 5000
	d.climate = "temperate"
	d.start_month = 5
	d.live_rating = true
	d.vandalism = true
	d.gardens = true
	d.night = true
	d.groups = _groups
	return d


func _build(park: Park) -> Dictionary:
	var out: Dictionary = {"coasters": 0, "flats": 0, "stalls": 0, "items": 0, "scenery": 0}
	# The spine from the gate north, and the streets.
	var spine: Array = []
	for y: int in range(GATE.y - 1, STREETS[0] - 1, -1):
		spine.append([SPINE_X, y, BASE, -1])
	_do(park, WorldArea.path_place(spine, PathNode.KIND_PATH, "paved"))
	for s: int in STREETS:
		var west: Array = []
		for x: int in range(SPINE_X - 1, 3, -1):
			west.append([x, s, BASE, -1])
		_do(park, WorldArea.path_place(west, PathNode.KIND_PATH, "paved"))
		var east: Array = []
		for x: int in range(SPINE_X + 1, MAP_SIZE - 4):
			east.append([x, s, BASE, -1])
		_do(park, WorldArea.path_place(east, PathNode.KIND_PATH, "paved"))
	var coaster_ids: PackedInt32Array = PackedInt32Array()
	for s: int in STREETS:
		for sx: int in COASTER_X:
			var id: int = _coaster(park, Vector2i(sx, s - 9), s)
			if id != 0:
				coaster_ids.append(id)
	# Flat rides south of the streets, five a band, clear of the spine.
	var flats: int = 0
	for b: int in STREETS.size():
		var s: int = STREETS[b]
		var x: int = 6
		var placed: int = 0
		while placed < 5 and x < MAP_SIZE - 8:
			var def_id: String = FLAT_IDS[(b * 5 + placed) % FLAT_IDS.size()]
			var def: RideDef = park.defs.ride(def_id)
			if def == null:
				placed += 1
				continue
			var w: int = def.footprint.x
			if x <= SPINE_X + 2 and x + w + 1 >= SPINE_X - 2:
				x = SPINE_X + 3
				continue
			if _flat(park, def, x, s):
				flats += 1
			placed += 1
			x += w + 3
	out["flats"] = flats
	# Stalls north of the streets, facing south, clear of the queues.
	var stalls: int = 0
	var k: int = 0
	for s: int in STREETS:
		var x: int = 6
		var in_band: int = 0
		while in_band < 7 and stalls < STALL_COUNT and x < MAP_SIZE - 6:
			var free: bool = absi(x - SPINE_X) > 1
			for sx: int in COASTER_X:
				if x == sx + 1 or x == sx + 4:
					free = false
			if free and _do(park, RideArea.stall_place(STALL_IDS[k % STALL_IDS.size()], x, s - 1, 2)).ok:
				stalls += 1
				in_band += 1
				k += 1
			x += 7
	out["stalls"] = stalls
	# Benches, bins and lamps along the streets and the spine.
	var items: int = 0
	var roles: PackedStringArray = ["bench", "litter_bin", "lamp"]
	var n: int = 0
	for node_id: int in park.world.paths.ids.duplicate():
		var node: PathNode = park.world.paths.node(node_id)
		if node == null or node.kind != PathNode.KIND_PATH or (node.tile.x + node.tile.y) % 3 != 0:
			continue
		for edge: int in 4:
			if node.links[edge] != 0:
				continue
			if _do(park, WorldArea.item_place(node_id, edge, roles[n % roles.size()]), false).ok:
				items += 1
				n += 1
				break
	out["items"] = items
	# Flower beds and trees in the free rows south of the coasters' tracks.
	var scenery: int = 0
	var trees: PackedStringArray = ["flower_bed", "fair_tree_ball", "fair_tree_cone", "rose_bed", "fountain_small"]
	for s: int in STREETS:
		for x: int in range(4, MAP_SIZE - 4, 2):
			if absi(x - SPINE_X) <= 1:
				continue
			if _do(park, WorldArea.scenery_place(trees[(x / 2) % trees.size()], x, s - 4, 0), false).ok:
				scenery += 1
	out["scenery"] = scenery
	for kind: String in STAFF.keys():
		for i: int in int(STAFF[kind]):
			_do(park, StaffArea.staff_hire(kind))
	_do(park, ParkArea.park_open(true))
	# Coasters test before they open: run until they are open.
	for r_id: int in coaster_ids:
		_do(park, RideArea.ride_test(r_id, true))
	for i: int in 4000:
		park.tick()
		park.events.drain()
		var open: int = 0
		for r_id: int in coaster_ids:
			if park.rides.ride(r_id).state == Ride.State.OPEN:
				open += 1
		if open == coaster_ids.size():
			break
	for r_id: int in coaster_ids:
		if park.rides.ride(r_id).state == Ride.State.OPEN:
			out["coasters"] = int(out["coasters"]) + 1
	return out


## The reference coaster with its station at st, heading east, its gates on
## the row below and its queue and exit path down to the street.
func _coaster(park: Park, st: Vector2i, street: int) -> int:
	var plan: Dictionary = park.defs.balance.get("reference_coaster", {})
	var started: CommandResult = _do(park, TrackArea.track_start(str(plan.get("ride", "looping_coaster")), st.x, st.y, BASE, 1, int(plan.get("station_length", 6))))
	if not started.ok:
		return 0
	var id: int = int(started.data.get("id", 0))
	for p: Variant in plan.get("pieces", []):
		var piece: Dictionary = p
		if not _do(park, TrackArea.track_build(id, true, str(piece["piece"]), str(piece.get("modifier", "")), int(piece.get("brake_speed", 0)))).ok:
			return 0
	_do(park, TrackArea.track_trains(id, 1, int(plan.get("cars", 5))))
	_do(park, RideArea.ride_gate(id, "entrance", st.x + 1, st.y + 1, 2))
	_do(park, RideArea.ride_gate(id, "exit", st.x + 4, st.y + 1, 2))
	var queue: Array = []
	var exit_path: Array = []
	for y: int in range(street - 1, st.y + 1, -1):
		queue.append([st.x + 1, y, BASE, -1])
		exit_path.append([st.x + 4, y, BASE, -1])
	_do(park, WorldArea.path_place(queue, PathNode.KIND_QUEUE, "paved"))
	exit_path.reverse()
	_do(park, WorldArea.path_place(exit_path, PathNode.KIND_PATH, "paved"))
	return id


## A flat ride south of the street: queue and exit path down from the
## street, gates on the next row, the body below.
func _flat(park: Park, def: RideDef, x: int, street: int) -> bool:
	var gate_y: int = street + 3
	var placed: CommandResult = _do(park, RideArea.ride_place(def.id, x, gate_y + 1, 2))
	if not placed.ok:
		return false
	var id: int = int(placed.data.get("id", 0))
	var r: Ride = park.rides.ride(id)
	var left: int = 1000
	var right: int = -1000
	for t: Vector2i in r.tiles:
		if t.y == gate_y + 1:
			left = mini(left, t.x)
			right = maxi(right, t.x)
	_do(park, RideArea.ride_gate(id, "entrance", left, gate_y, 0))
	_do(park, RideArea.ride_gate(id, "exit", right, gate_y, 0))
	_do(park, WorldArea.path_place([[left, street + 1, BASE, -1], [left, street + 2, BASE, -1]], PathNode.KIND_QUEUE, "paved"))
	_do(park, WorldArea.path_place([[right, street + 2, BASE, -1], [right, street + 1, BASE, -1]], PathNode.KIND_PATH, "paved"))
	return _do(park, RideArea.ride_open(id)).ok


func _do(park: Park, command: Dictionary, count_failure: bool = true) -> CommandResult:
	var result: CommandResult = park.execute(command)
	if not result.ok and count_failure:
		var key: String = "%s:%s" % [str(command.get("type", "")), result.error]
		_failures[key] = _failures.get(key, 0) + 1
	return result


## Lets guests in at the gate, at most 2 arrivals a tick, while the guests in
## the park and those still walking to the gate are under the target. So runs
## with groups on and off hold the same number of guests. Not timed.
func _top_up(park: Park) -> void:
	var store: GuestStore = park.guests
	var coming: int = 0
	for id: int in store.ids:
		if store.by_id[id].state == Guest.State.ARRIVING:
			coming += 1
	for i: int in 2:
		if store.in_park + coming >= _target_guests:
			return
		if _groups:
			coming += store.groups.spawn(store, park, park.clock.tick)
		else:
			store._spawn(park, park.clock.tick)
			coming += 1


# The timed tick -----------------------------------------------------------------

## One tick of the game's own Park.tick, with each part timed into
## _part_now by Park.probe (set in _run), so the bench cannot drift from it.
func _timed_tick(park: Park) -> void:
	_part_now.fill(0)
	_probe_last = Time.get_ticks_usec()
	park.tick()


## Park.probe: part i of the tick just ended.
func _on_part(i: int) -> void:
	var t: int = Time.get_ticks_usec()
	_part_now[i] += t - _probe_last
	_probe_last = t


## The game's GuestStore with timers around each guest's wake and once a
## second update, by the guest's state before it. It only adds timers: the
## guests' rules run in GuestStore itself.
class TimedGuests extends GuestStore:
	## [microseconds, calls] at 2 * state and 2 * state + 1.
	var wake_by_state: PackedInt64Array = PackedInt64Array()
	var second_by_state: PackedInt64Array = PackedInt64Array()
	## Group followers, waiting members and everyone else, the same way.
	var second_by_role: PackedInt64Array = PackedInt64Array([0, 0, 0, 0, 0, 0])

	func _init() -> void:
		super()
		wake_by_state.resize(2 * Guest.State.size())
		second_by_state.resize(2 * Guest.State.size())

	func _on_wake(park: Park, g: Guest, now: int) -> void:
		var s: int = 2 * g.state
		var t: int = Time.get_ticks_usec()
		super(park, g, now)
		wake_by_state[s] += Time.get_ticks_usec() - t
		wake_by_state[s + 1] += 1

	func _second(park: Park, g: Guest, now: int) -> void:
		var s: int = 2 * g.state
		var role: int = 0 if g.follow != 0 else (2 if g.group_wait == GuestGroups.WAITING else 4)
		var t: int = Time.get_ticks_usec()
		super(park, g, now)
		var dt: int = Time.get_ticks_usec() - t
		second_by_state[s] += dt
		second_by_state[s + 1] += 1
		second_by_role[role] += dt
		second_by_role[role + 1] += 1


# Build hitches ------------------------------------------------------------------

## Times the tick that applies a build command and the 40 after it, with the
## guests in the park (what a player notices as a hitch).
func _build_hitches(park: Park) -> void:
	_say("## Ticks after a build command, %d guests in the park" % park.guests.in_park)
	_say("")
	_say("| Command | Result | Tick that applies it, ms | Its biggest parts | Worst of the next 40, ms | Mean of the next 40, ms |")
	_say("|---|---|---|---|---|---|")
	var street: int = STREETS[1]
	var tiles: Array = []
	for x: int in range(20, 30):
		tiles.append([x, street - 2, BASE, -1])
	_hitch(park, "path stroke of 10 tiles", WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	var node: int = 0
	for id: int in park.world.paths.ids_at(Vector2i(25, street - 2)):
		node = id
	_hitch(park, "remove one path tile", WorldArea.path_remove([node]) if node != 0 else {})
	var next_ride: int = park.rides.next_id
	_hitch(park, "place a flat ride", RideArea.ride_place("carousel", 70, STREETS[1] + 10, 0))
	if park.rides.ride(next_ride) != null:
		_hitch(park, "demolish that ride", RideArea.ride_demolish(next_ride))
	_hitch(park, "place a tree", WorldArea.scenery_place("fair_tree_ball", 30, STREETS[0] + 2, 0))
	# Close the first coaster, take off its last piece, wait for the riders to
	# get off, then put the piece back: the circuit closes again.
	var coaster: Ride = park.rides.ride(park.rides.ids[0])
	park.execute(RideArea.ride_close(coaster.id))
	for i: int in 3000:
		park.tick()
		park.events.drain()
		if coaster.rider_count() == 0 and park.check(TrackArea.track_remove_last(coaster.id, true)).ok:
			break
	var last: TrackSegment = coaster.track.segments[coaster.track.segments.size() - 1]
	var removed: CommandResult = park.execute(TrackArea.track_remove_last(coaster.id, true))
	if removed.ok:
		_hitch(park, "close a circuit", TrackArea.track_build(coaster.id, true, last.piece, TrackArea.modifier_of(last), 0))
	else:
		_say("| close a circuit | not tried: %s | | | |" % removed.error)
	_say("")


func _hitch(park: Park, label: String, command: Dictionary) -> void:
	if command.is_empty():
		_say("| %s | not tried | | | | |" % label)
		return
	var results: Array[CommandResult] = [park.check(command)]
	park.submit(command)
	var t0: int = Time.get_ticks_usec()
	_timed_tick(park)
	var first: int = Time.get_ticks_usec() - t0
	var first_parts: String = _biggest(_part_now)
	park.events.drain()
	var worst: int = 0
	var total: int = 0
	for i: int in 40:
		_top_up(park)
		var t1: int = Time.get_ticks_usec()
		park.tick()
		var dt: int = Time.get_ticks_usec() - t1
		worst = maxi(worst, dt)
		total += dt
		park.events.drain()
	var res: String = "ok" if not results.is_empty() and results[0].ok else ("failed: %s" % (results[0].error if not results.is_empty() else "none"))
	_say("| %s | %s | %.2f | %s | %.2f | %.2f |" % [label, res, float(first) / 1000.0, first_parts, float(worst) / 1000.0, float(total) / 40000.0])


## The three biggest parts of one tick, as text.
func _biggest(parts_now: PackedInt64Array) -> String:
	var order: Array = range(PARTS.size())
	order.sort_custom(func(a: int, b: int) -> bool: return parts_now[a] > parts_now[b])
	var text: PackedStringArray = PackedStringArray()
	for k: int in 3:
		text.append("%s %.2f" % [PARTS[order[k]], float(parts_now[order[k]]) / 1000.0])
	return ", ".join(text)


# Output -------------------------------------------------------------------------

func _stats(times: PackedInt64Array) -> Dictionary:
	var sorted: PackedInt64Array = times.duplicate()
	sorted.sort()
	var sum: int = 0
	var over: int = 0
	for t: int in times:
		sum += t
		if t > int(BUDGET_WORST_MS * 1000.0):
			over += 1
	var n: int = times.size()
	return {
		"mean": float(sum) / float(n) / 1000.0,
		"p50": float(sorted[n / 2]) / 1000.0,
		"p95": float(sorted[int(float(n) * 0.95)]) / 1000.0,
		"p99": float(sorted[int(float(n) * 0.99)]) / 1000.0,
		"worst": float(sorted[n - 1]) / 1000.0,
		"over": over,
	}


func _parts_table() -> void:
	var all: int = 0
	for v: int in _part_total:
		all += v
	_say("## Share of each part")
	_say("")
	_say("| Part | Mean ms a tick | Share | Worst in one tick, ms |")
	_say("|---|---|---|---|")
	for p: int in PARTS.size():
		_say("| %s | %.3f | %.1f%% | %.2f |" % [PARTS[p], float(_part_total[p]) / float(_ticks) / 1000.0, 100.0 * float(_part_total[p]) / float(maxi(1, all)), float(_part_worst[p]) / 1000.0])
	_say("")


func _guest_table(title: String, table: PackedInt64Array) -> void:
	_say("## %s" % title)
	_say("")
	_say("| State | Calls | Mean us a call | ms a tick |")
	_say("|---|---|---|---|")
	for s: int in _state_names.size():
		var us: int = table[2 * s]
		var calls: int = table[2 * s + 1]
		if calls > 0:
			_say("| %s | %d | %.1f | %.3f |" % [_state_names[s], calls, float(us) / float(calls), float(us) / float(_ticks) / 1000.0])
	_say("")


func _say(line: String) -> void:
	_lines.append(line)
	print(line)


func _write_report() -> void:
	if not _report:
		return
	var dir: String = ProjectSettings.globalize_path("res://docs/bench")
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = "%s/%s-sim.md" % [dir, Time.get_date_string_from_system()]
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write %s (error %d)." % [path, FileAccess.get_open_error()])
		return
	file.store_string("\n".join(_lines) + "\n")
	file.close()
	print("Report written to docs/bench/%s-sim.md" % Time.get_date_string_from_system())
