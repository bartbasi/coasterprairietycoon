# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Hostile command input, for every command the park knows (Park.command_types),
## so a new command is covered by itself. Commands are untrusted (ARCHITECTURE
## 5.4): check() and execute() must answer every one of them without a script
## error, a refused command must leave the state hash as it was, check() never
## changes the park, and execute() refuses exactly what check() refuses.
##
## Each command's fields come from its constructor in its area's source file
## (the {"type": "..."} literal). Plausible values come from the park (real
## ride, stall, path, staff and scenery ids) and from the text literals in the
## same source file. Then every field in turn is left out and replaced by each
## hostile value: wrong types, huge and negative numbers, NaN and infinity,
## stale ids, very long text, deep and big arrays.
##
## The park is the busy park (tests/sim/busy_park.gd) at tick 4,000, with a
## closed boat hire ride and a ride waiting to be demolished. Each command type starts
## from a fresh copy of it. The scenario editor's commands also run on an
## editor session.

const Busy: GDScript = preload("res://tests/sim/busy_park.gd")
const PLAUSIBLE_ROUNDS: int = 6
const HOSTILE_ROUNDS: int = 4
const MAX_REPORTS: int = 40

var _lib: DefLibrary
var _base: Dictionary = {}
var _boats: int = 0
var _pending_ride: int = 0
## The commands that built the busy park (the log is not in the save).
var _log: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _reports: PackedStringArray = PackedStringArray()
var _checked: int = 0
var _applied: int = 0
## Per type: refusal codes seen, for the summary line.
var _codes: Dictionary[String, PackedStringArray] = {}
## Per source file: {"keys": {type: PackedStringArray}, "all_keys":
## PackedStringArray, "texts": PackedStringArray}.
var _sources: Dictionary[String, Dictionary] = {}


static func hostile_values() -> Array:
	var deep: Array = [1]
	for i: int in 12:
		deep = [deep]
	var many: Array = []
	for i: int in 400:
		many.append([i % 70, i % 50, (i * 7) % 40, (i % 5) - 1])
	return [null, "", "x", true, false, -1, 0, 1, 2147483647, -2147483648, 9223372036854775807,
		-9223372036854775807 - 1, 0.5, -0.5, 1e300, -1e300, INF, -INF, NAN, 999999, -999999,
		[], [1, 2], [[1, 2, 3, 4]], [null], [NAN, INF], {}, {"a": 1}, {"type": "park_open"}, "a".repeat(5000),
		"\u00fc".repeat(300), deep, many, PackedInt32Array([1, 2])]


## Built once for the whole file: [library, saved park, boats id, pending id,
## the commands that built it].
static var _made: Array = []


func before_each() -> void:
	_rng.seed = 909
	if _made.is_empty():
		var made: Dictionary = Busy.make(5, 4000)
		var p: Park = made["park"]
		_close_boats(p, int(made["boats"]))
		var pending: int = _make_pending(p)
		var log: Array[Dictionary] = []
		for entry: Dictionary in p.command_log:
			log.append((entry["command"] as Dictionary).duplicate(true))
		_made = [p.defs, SaveStore.park_to_dict(p), int(made["boats"]), pending, log]
	_lib = _made[0]
	_base = _made[1]
	_boats = _made[2]
	_pending_ride = _made[3]
	_log = _made[4]


## The boats and the coasters closed and empty, so a boat count can be set
## and the track commands get past "ride_open".
func _close_boats(p: Park, id: int) -> void:
	var r: Ride = p.rides.ride(id)
	if r == null:
		return
	p.execute(RideArea.ride_close(id))
	for other: int in p.rides.ids:
		if p.rides.ride(other).is_tracked():
			p.execute(RideArea.ride_close(other))
	for i: int in 6000:
		var busy: bool = not r.boats.all_home(r)
		for other: int in p.rides.ids:
			var t: Ride = p.rides.ride(other)
			busy = busy or (t.is_tracked() and t.state != Ride.State.CLOSED)
		if not busy:
			return
		p.tick()
		p.events.drain()


## A flat ride with riders aboard, told to go: it waits for them (9.13).
func _make_pending(p: Park) -> int:
	for i: int in 2400:
		for id: int in p.rides.ids:
			var r: Ride = p.rides.ride(id)
			if not r.is_tracked() and r.boats == null and r.state == Ride.State.OPEN and r.phase == Ride.Phase.RUNNING:
				var res: CommandResult = p.execute(RideArea.ride_demolish(id))
				if res.ok and r.demolish_pending:
					return id
		p.tick()
		p.events.drain()
	return 0


func _fresh() -> Park:
	return SaveStore.park_from_dict(_base, _lib)


func test_the_busy_park_has_what_the_hostile_tests_need() -> void:
	assert_ne(_boats, 0, "a boat hire ride")
	assert_ne(_pending_ride, 0, "a ride waiting to be demolished")
	var p: Park = _fresh()
	assert_not_null(p)
	var tracked: int = 0
	for id: int in p.rides.ids:
		tracked += 1 if p.rides.ride(id).is_tracked() else 0
	assert_true(tracked >= 1, "a coaster")
	assert_true(p.command_types().size() >= 40, "the command list")
	for type: String in p.command_types():
		assert_false(_keys_of(p, type).is_empty(), "%s: no constructor fields found" % type)


func test_every_command_refuses_hostile_input_cleanly() -> void:
	var p: Park = _fresh()
	var types: PackedStringArray = p.command_types()
	var editor_types: PackedStringArray = ScenarioEditArea.new().types()
	for type: String in types:
		if editor_types.has(type):
			continue
		_one_type(_fresh(), type)
	for type: String in editor_types:
		_one_type(ScenarioEditor.new_session(_lib, 64, 48, 3), type)
	print("  hostile commands: %d checked, %d applied, %d types" % [_checked, _applied, types.size()])
	var lines: PackedStringArray = PackedStringArray()
	for type: String in types:
		lines.append("%s [%s]" % [type, ", ".join(_codes.get(type, PackedStringArray()))])
	print("  refusals by type: " + "; ".join(lines))
	assert_eq(_reports, PackedStringArray())


## The deep paths the brief names: a boat count and cancelling a demolish.
func test_boats_and_demolish_cancel_take_hostile_values() -> void:
	var p: Park = _fresh()
	assert_true(p.check(RideArea.ride_set(_boats, "boats", 8)).ok, "a good boat count")
	assert_true(p.check(RideArea.ride_demolish_cancel(_pending_ride)).ok, "a good cancel")
	_hash = SaveStore.state_hash(p)
	_dirty = false
	for v: Variant in hostile_values():
		_run(p, {"type": "ride_set", "ride": _boats, "key": "boats", "value": v}, "ride_set boats")
		_run(p, {"type": "ride_demolish_cancel", "ride": v}, "ride_demolish_cancel")
		_run(p, {"type": "ride_set", "ride": v, "key": "boats", "value": 8}, "ride_set boats ride")
	_settle(p, "the boats and the cancel")
	assert_eq(_reports, PackedStringArray())


# The run ------------------------------------------------------------------------

var _hash: String = ""
var _dirty: bool = false


func _one_type(p: Park, type: String) -> void:
	_hash = SaveStore.state_hash(p)
	_dirty = false
	var keys: PackedStringArray = _keys_of(p, type)
	# Fields missing: the type alone, then one field at a time.
	_run(p, {"type": type}, type + " alone")
	for key: String in keys:
		var c: Dictionary = {"type": type}
		c[key] = _plausible(p, key, type)
		_run(p, c, type + " only " + key)
	# Plausible commands, some of which pass.
	var bases: Array[Dictionary] = _bases(p, type)
	for round: int in PLAUSIBLE_ROUNDS:
		var c: Dictionary = {"type": type}
		for key: String in keys:
			c[key] = _plausible(p, key, type)
		_run(p, c, type + " plausible")
		if bases.size() < 3 and p.check(c).ok:
			bases.append(c)
	if bases.is_empty():
		var c: Dictionary = {"type": type}
		for key: String in keys:
			c[key] = _plausible(p, key, type)
		bases.append(c)
	# One field at a time: left out, then each hostile value.
	for base: Dictionary in bases:
		for key: String in keys:
			var gone: Dictionary = base.duplicate(true)
			gone.erase(key)
			_run(p, gone, "%s without %s" % [type, key])
			for v: Variant in hostile_values():
				var c: Dictionary = base.duplicate(true)
				c[key] = v
				_run(p, c, "%s %s=%s" % [type, key, _short(v)])
		var extra: Dictionary = base.duplicate(true)
		extra["zz_unknown"] = "a".repeat(3000)
		_run(p, extra, type + " with an unknown long field")
	# Every field hostile at once.
	var hostile: Array = hostile_values()
	for round: int in HOSTILE_ROUNDS:
		var c: Dictionary = {"type": type}
		for key: String in keys:
			c[key] = hostile[_rng.randi_range(0, hostile.size() - 1)]
		_run(p, c, type + " all hostile")
	_settle(p, type)
	# The park still runs and keeps its books.
	for i: int in 5:
		p.tick()
		p.events.drain()
	if not p.finance.ledger_matches():
		_report("%s: the ledger broke" % type)


## Checks the hash against the last good one when refusals happened since.
func _settle(p: Park, what: String) -> void:
	if _dirty:
		var now: String = SaveStore.state_hash(p)
		if now != _hash:
			_report("%s: a refused command or a check changed the park" % what)
			_hash = now
		_dirty = false


func _run(p: Park, command: Dictionary, what: String) -> void:
	_checked += 1
	var checked: CommandResult = p.check(command)
	if checked == null:
		_report("%s: check returned null" % what)
		return
	if checked.ok:
		_settle(p, what + " (before)")
	var done: CommandResult = p.execute(command)
	if done == null:
		_report("%s: execute returned null" % what)
		return
	if done.ok != checked.ok:
		_report("%s: check said %s (%s) but execute said %s (%s)" % [what, str(checked.ok), checked.error, str(done.ok), done.error])
	if done.ok:
		_applied += 1
		_hash = SaveStore.state_hash(p)
		_dirty = false
	else:
		var seen: PackedStringArray = _codes.get(str(command.get("type", "")), PackedStringArray())
		if not seen.has(done.error):
			seen.append(done.error)
		_codes[str(command.get("type", ""))] = seen
		if checked.error != done.error and not checked.ok:
			_report("%s: check refused with %s, execute with %s" % [what, checked.error, done.error])
		_dirty = true


func _report(line: String) -> void:
	if _reports.size() < MAX_REPORTS:
		_reports.append(line.left(300))


static func _short(v: Variant) -> String:
	return str(v).left(24) if typeof(v) != TYPE_STRING else "text of %d" % (v as String).length()


# Fields and values ----------------------------------------------------------------

func _source(p: Park, type: String) -> Dictionary:
	var area: CommandArea = p.area_of(type)
	var path: String = (area.get_script() as Script).resource_path
	if _sources.has(path):
		return _sources[path]
	var text: String = FileAccess.get_file_as_string(path)
	var keys: Dictionary = {}
	var all_keys: PackedStringArray = PackedStringArray()
	var literal: RegEx = RegEx.create_from_string("\\{\"type\": \"([a-z_]+)\"((?:[^{}]|\\{[^{}]*\\})*)\\}")
	var key_re: RegEx = RegEx.create_from_string("\"([a-z_]+)\":")
	for m: RegExMatch in literal.search_all(text):
		var t: String = m.get_string(1)
		var list: PackedStringArray = keys.get(t, PackedStringArray())
		for k: RegExMatch in key_re.search_all(m.get_string(2)):
			var key: String = k.get_string(1)
			if not list.has(key):
				list.append(key)
			if not all_keys.has(key):
				all_keys.append(key)
		keys[t] = list
	var texts: PackedStringArray = PackedStringArray()
	var text_re: RegEx = RegEx.create_from_string("\"([a-z][a-z0-9_]{1,40})\"")
	for m: RegExMatch in text_re.search_all(text):
		if not texts.has(m.get_string(1)):
			texts.append(m.get_string(1))
	var out: Dictionary = {"keys": keys, "all_keys": all_keys, "texts": texts}
	_sources[path] = out
	return out


## The fields of a command: from its constructor, or every field its area's
## constructors use when it has none of its own.
func _keys_of(p: Park, type: String) -> PackedStringArray:
	var src: Dictionary = _source(p, type)
	var own: PackedStringArray = (src["keys"] as Dictionary).get(type, PackedStringArray())
	return own if not own.is_empty() else src["all_keys"]


## Up to two real commands of this type from the park's own log, and the
## cases the brief names.
func _bases(p: Park, type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in _log:
		if str(c.get("type", "")) == type and out.size() < 2:
			out.append(c.duplicate(true))
	match type:
		"ride_set":
			out.append(RideArea.ride_set(_boats, "boats", 8))
		"ride_demolish_cancel":
			out.append(RideArea.ride_demolish_cancel(_pending_ride))
	return out


func _plausible(p: Park, key: String, type: String) -> Variant:
	var ids: Array = []
	match key:
		"ride":
			ids = Array(p.rides.ids)
		"stall":
			ids = Array(p.stalls.ids)
		"node", "from", "to":
			ids = Array(p.world.paths.ids.slice(0, 4))
		"staff", "member":
			ids = Array(p.staff.ids)
		"id", "item", "pad", "slot":
			ids = Array(p.world.scenery_ids.slice(0, 3)) + Array(p.rides.ids) + [1]
	if not ids.is_empty() and _rng.randi_range(0, 3) != 0:
		return ids[_rng.randi_range(0, ids.size() - 1)]
	var texts: PackedStringArray = _source(p, type)["texts"]
	var pool: Array = [0, 1, 2, 3, 10, 24, 30, 100, 1000, 25000, true, false, "", "carousel", "bush_round", "lamp",
		"paved", "handyman", "Name", [], [[30, 31, 12, -1]], [[24, 33, 12, -1], [25, 33, 12, -1]]]
	if _rng.randi_range(0, 2) == 0 and not texts.is_empty():
		return texts[_rng.randi_range(0, texts.size() - 1)]
	return pool[_rng.randi_range(0, pool.size() - 1)]
