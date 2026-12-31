# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A loaded park must go on exactly like the park that was never saved, also
## when a command comes before its first tick. The busy park
## (tests/sim/busy_park.gd) is saved and loaded at many moments. At each:
## - the state the save leaves out and the load rebuilds (ride and stall
##   links, path fields, service caches, guest grids, world windows, staff
##   grids, grounds jobs) must match the unbroken park right after loading;
## - the same commands then go to both parks before any tick: every open
##   ride with a line and every stall with guests closes, which sends the
##   guests off to choose again at once (the soak fault of s02 seed 2: ride
##   links came back only on the first tick, so guests sent off by a command
##   right after a load found no ride);
## - both run on side by side, and the hashes must match after one tick and
##   after RUN_ON ticks.

const Busy: GDScript = preload("res://tests/sim/busy_park.gd")
const START: int = 3000
const MOMENTS: int = 8
const GAP: int = 1300
const RUN_ON: int = 900
## Ticks a moment may move on to find a stall with guests.
const SEEK_STALL: int = 400


func test_a_loaded_park_matches_and_goes_on_like_the_unbroken_one_after_commands() -> void:
	_moments(23, false)


func test_the_same_with_guests_in_groups() -> void:
	_moments(31, true)


func _stall_busy(p: Park) -> bool:
	for id: int in p.stalls.ids:
		var s: Stall = p.stalls.stall(id)
		if s.open and (not s.serving.is_empty() or not s.queue.is_empty()):
			return true
	return false


func _moments(seed_value: int, groups: bool) -> void:
	var made: Dictionary = Busy.make(seed_value, START, groups)
	var p: Park = made["park"]
	assert_eq(p.scenario.def.groups, groups)
	assert_eq(made["problems"], PackedStringArray(), "the busy park was built")
	var closed_rides: int = 0
	var closed_stalls: int = 0
	for m: int in MOMENTS:
		# Stalls serve fast (2 s since the tuning of 2026-12-24), so the moment
		# moves on a little until some stall has guests, when one soon does.
		for k: int in SEEK_STALL:
			if _stall_busy(p):
				break
			p.tick()
		var copy: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), p.defs)
		assert_not_null(copy, SaveStore.last_error)
		if copy == null:
			return
		var at: int = p.clock.tick
		assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(p), "just loaded at %d" % at)
		var a: Dictionary = derived(p)
		var b: Dictionary = derived(copy)
		for key: String in a.keys():
			assert_eq(b.get(key), a[key], "rebuilt the same at %d: %s" % [at, key])
		# The same commands to both, before either ticks.
		var reopen_rides: PackedInt32Array = PackedInt32Array()
		for id: int in p.rides.ids:
			var r: Ride = p.rides.ride(id)
			if r.state == Ride.State.OPEN and not r.queue.is_empty():
				reopen_rides.append(id)
		var reopen_stalls: PackedInt32Array = PackedInt32Array()
		for id: int in p.stalls.ids:
			var s: Stall = p.stalls.stall(id)
			if s.open and (not s.serving.is_empty() or not s.queue.is_empty()):
				reopen_stalls.append(id)
		for id: int in reopen_rides:
			_both(p, copy, RideArea.ride_close(id), "close ride %d at %d" % [id, at])
		for id: int in reopen_stalls:
			_both(p, copy, RideArea.stall_open(id, false), "close stall %d at %d" % [id, at])
		closed_rides += reopen_rides.size()
		closed_stalls += reopen_stalls.size()
		_tick_both(p, copy)
		assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(p), "one tick after the commands at %d" % at)
		for id: int in reopen_rides:
			_both(p, copy, RideArea.ride_open(id), "open ride %d" % id)
		for id: int in reopen_stalls:
			_both(p, copy, RideArea.stall_open(id, true), "open stall %d" % id)
		for i: int in RUN_ON:
			_tick_both(p, copy)
		assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(p), "saved at %d, %d ticks on" % [at, RUN_ON])
		for i: int in GAP - RUN_ON:
			p.tick()
			p.events.drain()
	assert_true(closed_rides > 0, "some ride had a line when the park was saved")
	assert_true(closed_stalls > 0, "some stall had guests when the park was saved")
	if groups:
		var grouped: int = 0
		for id: int in p.guests.ids:
			var g: Guest = p.guests.guest(id)
			if g != null and g.group_id != 0:
				grouped += 1
		assert_true(grouped > 0, "some guests came in groups")
	print("  load continuity%s: %d moments, %d rides and %d stalls closed right after a load, %d guests" % [" with groups" if groups else "", MOMENTS, closed_rides, closed_stalls, p.guests.in_park])


func _both(p: Park, q: Park, command: Dictionary, what: String) -> void:
	var a: CommandResult = p.execute(command)
	var b: CommandResult = q.execute(command)
	assert_eq(b.ok, a.ok, what)
	assert_eq(b.error, a.error, what)


func _tick_both(p: Park, q: Park) -> void:
	p.tick()
	q.tick()
	p.events.drain()
	q.events.drain()


## The state a save leaves out, as text per part, for comparing two parks.
## Keys and lists that only say when a cache was built (versions, signature
## keys, per tick tables) are left out: they may differ while the values
## they guard are the same.
static func derived(p: Park) -> Dictionary:
	var out: Dictionary = {}
	var rides: Array = []
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		# bonus_dirty is left out: a loaded park works every bonus out again
		# at the next second (Ride.bonus_dirty), which gives the same values.
		var row: Array = [id, r.join_node, r.exit_node, Array(r.queue_nodes), r.paths_version]
		for st: TrackStation in r.platforms:
			row.append([st.join_node, st.exit_node, Array(st.queue_nodes)])
		rides.append(row)
	out["rides"] = rides
	out["rides_paths_version"] = p.rides._paths_version
	var stalls: Array = []
	for id: int in p.stalls.ids:
		stalls.append([id, p.stalls.stall(id).node])
	out["stalls"] = stalls
	out["stalls_paths_version"] = p.stalls._paths_version
	var g: PathGraph = p.world.paths
	var fields: Array = []
	var dests: Array = g._fields.keys()
	dests.sort()
	for dest: int in dests:
		var field: PackedInt32Array = g._fields[dest]
		var row: Array = [dest]
		for id: int in g.ids:
			var slot: int = g._slot_of.get(id, -1)
			row.append(field[slot] if slot >= 0 and slot < field.size() else -2)
		fields.append(row)
	out["path_fields"] = fields
	out["path_todo"] = Array(g._todo)
	var by_tile: Array = []
	for id: int in g.ids:
		by_tile.append(Array(g.ids_at(g.node(id).tile)))
	out["path_by_tile"] = by_tile
	var s: ServiceCache = p.services
	out["covered"] = _per_node(g, s._covered)
	out["covered_rides"] = _keys(s._covered_rides)
	out["screens"] = Array(s._screen)
	out["photo"] = _pairs(s._photo)
	var gs: GuestStore = p.guests
	out["crowd"] = Array(gs._crowd)
	out["entrance_near"] = Array(gs._entrance_near)
	out["entrances"] = _pairs(gs._entrances)
	out["stalls_at"] = _pairs(gs._stalls_at)
	out["bench_use"] = _pairs(gs._bench_use)
	var full: PackedInt32Array = gs._full_bin_keys.duplicate()
	full.sort()
	out["full_bins"] = Array(full)
	var w: World = p.world
	out["litter_win"] = Array(w._litter_win)
	out["vomit_win"] = Array(w._vomit_win)
	out["scenery_win"] = Array(w._scenery_win)
	out["broken_win"] = Array(w._broken_win)
	out["broken_keys"] = Array(w._broken_keys)
	out["bins"] = _pairs(w._bins)
	out["long_near"] = Array(w._long_near)
	out["staff_cover"] = _counts(p.staff._cover)
	out["staff_cheer"] = _counts(p.staff._cheer)
	out["grounds_jobs"] = Array(p.grounds._job_list)
	for key: String in out.keys():
		out[key] = JSON.stringify(out[key])
	return out


## A grid of counts, empty when all are 0 (a park with no guards never
## builds the grid; a loaded one builds it full of zeros).
static func _counts(grid: PackedInt32Array) -> Array:
	return [] if grid.count(0) == grid.size() else Array(grid)


static func _per_node(g: PathGraph, values: PackedByteArray) -> Array:
	var list: Array = []
	for id: int in g.ids:
		list.append(values[id] if id < values.size() else -1)
	return list


static func _keys(d: Dictionary) -> Array:
	var keys: Array = d.keys()
	keys.sort()
	return keys


static func _pairs(d: Dictionary) -> Array:
	var list: Array = []
	for key: Variant in _keys(d):
		var v: Variant = d[key]
		list.append([key, Array(v) if v is PackedInt32Array else v])
	return list


func test_a_players_scenario_hashes_the_same_after_a_save_and_load() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	# One of our parks as a player's scenario, with whole numbers as ints, as
	# the editor makes them.
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios/s02_brookside_commons.json"))
	assert_true(parsed is Dictionary)
	var data: Dictionary = SaveCodec.whole_numbers(parsed)
	data["id"] = "my_hash_check"
	data["name"] = "Hash check"
	# Played straight from the dictionary: whole numbers are ints here and
	# come back from the save as floats.
	var played: Dictionary = ScenarioEditor.play_data(data, defs, 5)
	var p: Park = played["park"]
	assert_not_null(p, str(played.get("errors", "")))
	if p == null:
		return
	assert_true(p.scenario.def.custom)
	var copy: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))), defs)
	assert_not_null(copy, SaveStore.last_error)
	assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(p))
	for i: int in 50:
		p.tick()
		copy.tick()
	assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(p), "and after going on")
