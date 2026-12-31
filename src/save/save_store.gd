# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SaveStore
extends RefCounted
## Park saves and settings as checked JSON in user:// (ARCHITECTURE 11).
##
## THE CONVENTION FOR EVERY STORE (sim-engineer, 2026-12-16)
## Each store saves and loads its own state in its own folder with exactly:
##     func to_dict() -> Dictionary
##     func from_dict(park: Park, data: Dictionary) -> bool
## This file calls them on GuestStore, StaffStore, RideStore, StallStore, ParkHistory,
## Finance, ScenarioState, Weather, Research, Marketing and ParkRating (a
## missing section in an older save keeps that store's defaults; the tracked
## ride state goes inside RideStore's
## dictionary through TrackRide's own pair). World, PathGraph, SimClock and
## RngStreams already have theirs.
## Rules for to_dict(): plain JSON data only (null, bool, int, finite float,
## String, Array, Dictionary, packed arrays). No Vector, Color or Object
## values: write a Vector3 as [x, y, z]. No NaN or infinity. Ints that may pass
## 2^53 go through SaveCodec.int_text(). Big int arrays may use SaveCodec.rle().
## Write ids, never array positions, and lists in id order.
## Rules for from_dict(): every JSON number comes back as a float. Check each
## field with CommandInput.is_int() / has_int() / get_int() (whole number in
## range), get_string(), get_bool(), get_array(), then cast. A bad field falls
## back to its default. Return false only when the section cannot be used at
## all; the load is then refused with a message. Never call load() or any
## loader that makes objects from data. Look up defs by id in park.defs; an id
## the game no longer has drops that one object safely (refund a ride) and
## pushes an event so the player is told.
## The world saves every tile element itself: do not call add_element() again
## in from_dict(). from_dict() runs in this order: world, finance, scenario,
## rides, stalls, staff, guests, so later stores can look up earlier ones.
## Everything that can change a future tick must be saved (ARCHITECTURE 5.8),
## including queue orders and timing wheel bucket orders.

## 2 (2026-12-23): weather, research, marketing and the park rating got their
## own sections, and finance holds the loan limit and rate. Format 1 saves
## load with those systems off or at their defaults.
## 3 (2026-12-23): path items can be broken (item_broken per path node), the
## staff section holds the vandalism switch and each guard its cover square.
## Format 2 saves load with every item working and vandalism off.
## 4 (2026-12-23): staff have patrol zones, duties and training; stalls keep
## their build tick; a history section holds the graph points. Format 3 saves
## load with no zones, every duty on, stalls built at the park start, and an
## empty history.
## Still 4 (2026-12-23, not released yet): a day_night section holds the
## night switch, rides keep their crash record (last_crash_tick, crash_trains,
## crash_tile) and the rides section the park's last crash. Saves without
## them load with night off and no crash, which is how they played.
const FORMAT: int = 5
## Where the exported game keeps parks and settings. Never change these:
## the players' parks are there.
const GAME_PARKS_DIR: String = "user://parks"
const GAME_SETTINGS_PATH: String = "user://settings.json"
## Where everything else keeps them: the editor binary that runs the tests,
## the bot, the soak and the capture tool. It is the same app on this PC, so
## without this a test run could overwrite or delete a player's park.
const DEV_DIR: String = "user://dev"
## Far ceilings. A real 2,000 guest park is about 1 to 2 MB.
const MAX_SAVE_BYTES: int = 64 * 1024 * 1024
const MAX_META_BYTES: int = 16384
const MAX_SETTINGS_BYTES: int = 65536
const MAX_SETTINGS_KEYS: int = 200
const MAX_SLOTS: int = 500
## The highest save sequence number read or given. Far past any real
## player: a save a second for 30,000 years.
const MAX_SEQ: int = 1000000000000
const AUTOSAVE_SLOTS: int = 3
const MONTHS: PackedStringArray = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
## Stores other than the world, in load order, with their save key.
const STORES: PackedStringArray = ["finance", "scenario", "weather", "research", "marketing", "rating", "rides", "stalls", "staff", "guests", "history", "day_night", "vip", "grounds"]

## Where this run keeps its files when it is not the exported game.
static var _dev_dir: String = DEV_DIR
## True in a timing run of a debug build: see use_bench_folder().
static var _bench: bool = false
## Why the last load or save failed, in plain words.
static var last_error: String = ""
## Set by the last load when the main file came from a newer game.
static var _was_newer: bool = false
## Slots a load job is reading now. Nothing is saved into them meanwhile.
static var _opening: PackedStringArray = PackedStringArray()
## The highest save sequence number handed out or found on the device, so a
## save reads every meta file only once per run. -1 until the first save.
static var _top_seq: int = -1
## Old names for the two paths, for callers outside src/save/ that still use
## them. Read only: use parks_dir() and settings_path() in new code.
static var PARKS_DIR: String = parks_dir()
static var SETTINGS_PATH: String = settings_path()


## True only in a build made from an export template (the real game).
static func is_exported() -> bool:
	return OS.has_feature("template") and not _bench


## A debug build on a phone that times a full park (src/app/phone_bench.gd)
## keeps every file in a folder of its own, away from the player's parks.
## False, with nothing changed, in a release build.
static func use_bench_folder(name: String) -> bool:
	if not OS.is_debug_build() or not name.is_valid_filename():
		return false
	_bench = true
	use_dev_folder(name)
	return true


static func parks_dir() -> String:
	return GAME_PARKS_DIR if is_exported() else _dev_dir.path_join("parks")


static func settings_path() -> String:
	return GAME_SETTINGS_PATH if is_exported() else _dev_dir.path_join("settings.json")


## Gives this run its own folder under DEV_DIR, so two test runs at the same
## time never touch each other's files. Does nothing in the exported game.
static func use_dev_folder(name: String) -> void:
	_settle()
	if is_exported() or not name.is_valid_filename():
		return
	_dev_dir = DEV_DIR.path_join(name)
	_top_seq = -1
	PARKS_DIR = parks_dir()
	SETTINGS_PATH = settings_path()


## Makes the folders saves go in. The one place that creates them.
static func make_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(parks_dir())
	DirAccess.make_dir_recursive_absolute(settings_path().get_base_dir())


## Writes a park, and is done when it returns: the save for an app pause, a
## focus loss and leaving the park. A save still running on a worker is
## waited for first, so this one is the newest on the device. Returns "" or
## a plain reason it failed.
static func save_park(park: Park, slot: String, extra_meta: Dictionary = {}) -> String:
	_settle()
	var ready: Dictionary = _prepare(park, slot, extra_meta)
	if ready.has("problem"):
		return str(ready["problem"])
	return write_prepared(ready["data"], ready["meta"], ready["main"], ready["meta_path"])


## Starts a park save that finishes on a worker thread: the month end save
## and the save after 20 build actions (ARCHITECTURE 11). The save is built
## here, between two ticks, so it holds one tick; a deep copy goes to the
## worker, which checks it, turns it into text and writes it. The game goes
## on meanwhile. Ask the job's is_done() now and then, then its problem ("" when
## it worked). A save already running is waited for first, so two never
## write at once. A failed save leaves the old file as it was.
static func save_park_background(park: Park, slot: String, extra_meta: Dictionary = {}) -> SaveJob:
	_settle()
	var ready: Dictionary = _prepare(park, slot, extra_meta, true)
	if ready.has("problem"):
		return SaveJob.failed(slot, str(ready["problem"]))
	# Everything but the guests is copied now. The guests are copied a slice
	# a frame by step_save() while SimRunner holds the ticks; any change to
	# the park (a tick, a command) finishes the copy first, through
	# Park.before_change, and so does every other save call.
	var snap: GuestSnapshot = GuestSnapshot.new()
	snap.begin(park.guests)
	var job: SaveJob = SaveJob.new()
	job.slot = slot
	job.taking = true
	_running = job
	_taking = {"job": job, "snap": snap, "park": park, "frames": 0,
		"data": (ready["data"] as Dictionary).duplicate(true), "meta": (ready["meta"] as Dictionary).duplicate(true),
		"main": ready["main"], "meta_path": ready["meta_path"], "packs": ready["packs"]}
	park.before_change = finish_taking
	if snap.is_done():
		finish_taking()
	return job


## How long one frame may spend copying guests, in microseconds.
const SLICE_USEC: int = 6000
## After this many frames the rest of the guests are copied at once.
const MAX_SLICE_FRAMES: int = 30

## A save still copying its guests: {"job", "snap", "park", "frames",
## "data", "meta", "main", "meta_path"}, or {}.
static var _taking: Dictionary = {}
## What one guest took to copy last time, in microseconds.
static var _usec_per_guest: float = 25.0


## True while a background save is still copying its guests: SimRunner holds
## the ticks meanwhile.
static func is_taking() -> bool:
	return not _taking.is_empty()


## Copies the next slice of guests, about budget_usec worth, and starts the
## worker once they are all copied. SimRunner calls it once a frame.
static func step_save(budget_usec: int = SLICE_USEC) -> void:
	if _taking.is_empty():
		return
	_taking["frames"] = int(_taking["frames"]) + 1
	if int(_taking["frames"]) >= MAX_SLICE_FRAMES:
		finish_taking()
		return
	var snap: GuestSnapshot = _taking["snap"]
	var park: Park = _taking["park"]
	var count: int = mini(snap.left(), maxi(16, int(float(budget_usec) / _usec_per_guest)))
	var start: int = Time.get_ticks_usec()
	snap.take(park.guests, count)
	if count > 0:
		_usec_per_guest = clampf(float(Time.get_ticks_usec() - start) / float(count), 1.0, 2000.0)
	if snap.is_done():
		finish_taking()


## Copies every guest still left at once and starts the worker. For a tick,
## a command, a pause save, a quit or a load.
static func finish_taking() -> void:
	if _taking.is_empty():
		return
	var taking: Dictionary = _taking
	_taking = {}
	var snap: GuestSnapshot = taking["snap"]
	var park: Park = taking["park"]
	snap.take_rest(park.guests)
	park.before_change = Callable()
	var job: SaveJob = taking["job"]
	job.start(job.slot, taking["data"], taking["meta"], taking["main"], taking["meta_path"], snap, taking["packs"])


## True while a background save is still writing. Never blocks.
static func is_saving() -> bool:
	return _running != null and not _running.is_done()


## Waits for a background save still running. Call it before the app
## closes. Every call that reads or writes save files does it first, so
## nobody sees a half written slot.
static func finish_saves() -> void:
	finish_taking()
	if _running == null:
		return
	_running.wait()
	_running = null


## The save running on a worker thread, or null when none has run since.
static var _running: SaveJob = null


## finish_saves() on the main thread. The worker never calls into this file
## other than write_prepared(), so it can never wait for itself.
static func _settle() -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	finish_taking()
	if _running != null:
		finish_saves()


## Everything a save needs from the live park and the device, on the main
## thread: {"data", "meta", "main", "meta_path"}, or {"problem": reason}.
## for_thread: for save_park_background, which makes the guests, the world
## and the history on the save thread. The world and the history come back as
## copies in "packs" (packs_of); the guests are copied apart.
static func _prepare(park: Park, slot: String, extra_meta: Dictionary, for_thread: bool = false) -> Dictionary:
	if not good_slot(slot):
		return {"problem": "That save name can't be used."}
	if _opening.has(slot):
		# A load job reads this slot's files: it gets them as they were.
		return {"problem": "That save is being opened right now, so it was not written."}
	var data: Dictionary = park_to_dict(park, for_thread)
	make_dirs()
	# The format from the meta file, else from the save itself.
	var held: Dictionary = _read_meta(slot)
	if held.is_empty():
		held = _meta_from_save(slot)
	if CommandInput.get_int(held, "format", 0, 1000000) > FORMAT:
		return {"problem": "This slot holds a park from a newer version of the game. It was left as it is."}
	# The sequence number goes into the main file too, outside the park, so
	# the list still sorts this save right when its meta file is missing.
	var seq: int = _next_seq()
	data["seq"] = seq
	_forget(slot)
	var meta: Dictionary = _meta_of(park, slot)
	meta["seq"] = seq
	for k: String in ["name", "mode"]:
		if extra_meta.get(k) is String:
			meta[k] = extra_meta[k]
	# The game speed the park was left at, for the screens: 0 to 4.
	if CommandInput.has_int(extra_meta, "speed", 0, 4):
		meta["speed"] = int(extra_meta["speed"])
	var ready: Dictionary = {"data": data, "meta": meta, "main": _path(slot, ".json"), "meta_path": _path(slot, ".meta.json")}
	if for_thread:
		ready["packs"] = packs_of(park)
	return ready


## The parts of a save the save thread makes itself, as copies taken now
## (World.pack, ParkHistory.pack). SaveJob turns them into their save parts.
static func packs_of(park: Park) -> Dictionary:
	return {"world": park.world.pack(), "history": park.history.pack()}


## The part of a save that needs nothing but its own data: the check, the
## text, the main file and the meta file. Safe on a worker thread with
## copies nobody else holds. Returns "" or a plain reason it failed.
##
## The check runs on a second thread while this one makes the text, so a
## save takes as long as the slower of the two, not both. Both only read
## data, and nothing writes it until both are done. A bad value still never
## reaches a file: the text is written only after the check says yes, and on
## a no the full walk finds the path for the message.
static func write_prepared(data: Dictionary, meta: Dictionary, main_path: String, meta_path: String) -> String:
	var checker: Thread = Thread.new()
	if checker.start(_all_good.bind(data)) != OK:
		checker = null
	var text: String = JSON.stringify(data, "", true, true)
	var good: bool = bool(checker.wait_to_finish()) if checker != null else _all_good(data)
	var bad: String = "" if good else find_bad_value(data, "")
	if not good and bad == "":
		bad = "a value JSON can't carry"
	if bad != "":
		printerr("Save refused, a bug: %s" % bad)
		return "The park could not be saved because of a bug (%s)." % bad
	var problem: String = _write_atomic(main_path, text, true)
	if problem != "":
		return problem
	if _write_atomic(meta_path, JSON.stringify(meta, "", true, true), false) != "":
		# The park is saved. A meta file left from an older save would show
		# old details, so it goes, and list_parks reads the save itself.
		if FileAccess.file_exists(meta_path):
			DirAccess.remove_absolute(meta_path)
	return ""


# Manual save slots (DESIGN 21.1) ------------------------------------------------

## Up to 10 manual saves per mode, beside each park's own main save and its
## three autosaves. A manual slot is "manual_<mode>_<number>". It is written
## and deleted only when the caller names it; nothing else ever touches it.
const MANUAL_SLOTS: int = 10
const MODES: PackedStringArray = ["campaign", "sandbox"]
## The longest name a player may give a save, in characters.
const MAX_SAVE_NAME: int = 32


## The slot of manual save number (1 to MANUAL_SLOTS) of a mode, or "" for a
## bad mode or number. Pure.
static func manual_slot(mode: String, number: int) -> String:
	if not MODES.has(mode) or number < 1 or number > MANUAL_SLOTS:
		return ""
	return "manual_%s_%d" % [mode, number]


## The mode a park's manual saves go in: "sandbox" for a sandbox park, else
## "campaign" (our parks and the player's own scenarios). Pure.
static func mode_of(park: Park) -> String:
	var def: ScenarioDef = park.scenario.def if park.scenario != null else null
	if def == null:
		return "campaign"
	# A park of ours with no goal is a sandbox too (the fixed sandbox map).
	var no_goal: bool = def.objective.is_empty() and not def.custom and not def.designer and not def.editor
	return "sandbox" if def.sandbox or no_goal else "campaign"


## A name the player typed, made safe to keep and show: control characters
## dropped, spaces joined, trimmed, at most MAX_SAVE_NAME characters. Empty
## when nothing is left. Pure.
static func clean_save_name(text: String) -> String:
	return CommandInput.clean_text(text, MAX_SAVE_NAME)


## All MANUAL_SLOTS slots of a mode, by number: {"slot", "number", "used",
## and when used everything _entry() gives}. A used slot with no meta file
## shows what the save holds.
## Empty for a bad mode.
static func list_manual(mode: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n: int in range(1, MANUAL_SLOTS + 1):
		var slot: String = manual_slot(mode, n)
		if slot == "":
			return out
		var entry: Dictionary = {"slot": slot, "number": n, "used": has_park(slot)}
		if bool(entry["used"]):
			entry.merge(_entry(slot))
		out.append(entry)
	return out


## The first unused manual slot of a mode, or "" when all are used (the
## player then picks one to write over, by name).
static func free_manual_slot(mode: String) -> String:
	for entry: Dictionary in list_manual(mode):
		if not bool(entry["used"]):
			return str(entry["slot"])
	return ""


## Writes the park to manual save number of a mode, over what is there:
## the caller asked for this slot. name is what the player typed (cleaned;
## the park's name when empty). Returns "" or a plain reason.
static func save_manual(park: Park, mode: String, number: int, name: String) -> String:
	var slot: String = manual_slot(mode, number)
	if slot == "":
		return "That save slot can't be used."
	var given: String = clean_save_name(name)
	return save_park(park, slot, {"name": given if given != "" else park.park_name.left(MAX_SAVE_NAME), "mode": mode})


## A key for a new park of its own (Park.save_key): base, else base_2,
## base_3 and so on, the first with no save at all under it (main or
## autosave) and not a manual slot. "" when base is no good.
static func new_park_key(base: String) -> String:
	if not good_slot(base) or base.length() > MAX_SLOT_LENGTH - 12 or base.begins_with("manual_"):
		return ""
	var key: String = base
	var n: int = 2
	while _key_used(key) and n < 100000:
		key = "%s_%d" % [base, n]
		n += 1
	return key


static func _key_used(key: String) -> bool:
	if has_park(key):
		return true
	for i: int in AUTOSAVE_SLOTS:
		if has_park("%s_auto%d" % [key, i + 1]):
			return true
	return false


## Saves to one of three rotating autosave slots for this park key
## (DESIGN 21.1), overwriting the oldest. Returns "" or a plain reason.
static func autosave(park: Park, park_key: String, extra_meta: Dictionary = {}) -> String:
	_settle()
	var slot: String = _autosave_slot(park_key)
	if slot == "":
		return "That save name can't be used."
	return save_park(park, slot, extra_meta)


## autosave() on a worker thread, as save_park_background() does it.
static func autosave_background(park: Park, park_key: String, extra_meta: Dictionary = {}) -> SaveJob:
	_settle()
	var slot: String = _autosave_slot(park_key)
	if slot == "":
		return SaveJob.failed(slot, "That save name can't be used.")
	return save_park_background(park, slot, extra_meta)


## The autosave slot of a park key that is free or holds the oldest
## autosave. "" for a key that makes a bad slot name.
static func _autosave_slot(park_key: String) -> String:
	var best: String = ""
	var best_seq: int = -1
	for i: int in AUTOSAVE_SLOTS:
		var slot: String = "%s_auto%d" % [park_key, i + 1]
		if not good_slot(slot):
			return ""
		if not has_park(slot):
			best = slot
			break
		var seq: int = int(_entry(slot)["seq"])
		if best == "" or seq < best_seq:
			best = slot
			best_seq = seq
	return best


## Reads a park, or null. last_error says why in plain words. Tries the main
## file, then the backup. A leftover temp file is never trusted.
static func load_park(slot: String, defs: DefLibrary) -> Park:
	_settle()
	last_error = ""
	if not good_slot(slot):
		last_error = "That save name can't be used."
		return null
	var main_path: String = _path(slot, ".json")
	if FileAccess.file_exists(main_path + ".tmp"):
		DirAccess.remove_absolute(main_path + ".tmp")
	var out: Dictionary = {}
	var park: Park = _read_slot(main_path, defs, out)
	_was_newer = bool(out.get("newer", false))
	if park == null:
		last_error = str(out.get("error", ""))
	return park


## The park in the main file, else in its backup, as load_park() reads them:
## why it failed in out["error"], out["newer"] true when the file read last
## came from a newer game. Touches nothing shared, so a worker thread can run
## it (LoadJob).
static func _read_slot(main_path: String, defs: DefLibrary, out: Dictionary) -> Park:
	var park: Park = _read_park(main_path, defs, out)
	if park != null:
		return park
	if bool(out.get("newer", false)):
		# Never fall back past a file this game cannot read: a later save
		# would push it out (ARCHITECTURE 11).
		return null
	var first_error: String = str(out.get("error", ""))
	var back: Dictionary = {}
	park = _read_park(main_path + ".bak", defs, back)
	out["newer"] = bool(back.get("newer", false))
	if park != null:
		out["error"] = ""
		return park
	out["error"] = first_error if first_error != "" else str(back.get("error", ""))
	return null


## load_park() on a worker thread, so the screen goes on while a big park
## loads. Ask the job is_done() once a frame, then take park() (null when it
## failed: problem and SaveStore.last_error say why). Main thread.
static func load_park_background(slot: String, defs: DefLibrary) -> LoadJob:
	return _start_load(slot, defs, false)


## open_save() on a worker thread, as load_park_background(). Main thread.
static func open_save_background(slot: String, defs: DefLibrary) -> LoadJob:
	return _start_load(slot, defs, true)


static func _start_load(slot: String, defs: DefLibrary, open: bool) -> LoadJob:
	_settle()
	last_error = ""
	if not good_slot(slot):
		last_error = "That save name can't be used."
		return LoadJob.failed(slot, last_error)
	var main_path: String = _path(slot, ".json")
	if FileAccess.file_exists(main_path + ".tmp"):
		DirAccess.remove_absolute(main_path + ".tmp")
	# The track piece table and the two scenarios the library makes when
	# first asked are made here if they are not there yet, so the worker
	# only reads them.
	TrackCatalog.ids()
	if defs != null:
		defs.scenario(ScenarioDef.DESIGNER_ID)
		defs.scenario(ScenarioDef.EDITOR_ID)
	var job: LoadJob = LoadJob.new()
	_opening.append(slot)
	job.start(slot, main_path, defs, open)
	return job


## A load job of this slot is over: the slot may be saved again.
static func _load_dropped(slot: String) -> void:
	var at: int = _opening.find(slot)
	if at >= 0:
		_opening.remove_at(at)


## True while a load job reads this slot.
static func is_opening(slot: String) -> bool:
	return _opening.has(slot)


## A load job is over: on the main thread, what load_park() or open_save()
## would have left behind. Called by LoadJob once.
static func _load_finished(job: LoadJob, park: Park) -> void:
	_load_dropped(job.slot)
	_was_newer = job.newer
	last_error = job.problem
	if park != null and job.open:
		_open_key(job.slot, park)


static func has_park(slot: String) -> bool:
	_settle()
	if not good_slot(slot):
		return false
	var main_path: String = _path(slot, ".json")
	return FileAccess.file_exists(main_path) or FileAccess.file_exists(main_path + ".bak")


## Every save, newest first, as _entry() describes it.
static func list_parks() -> Array[Dictionary]:
	_settle()
	var out: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(parks_dir()):
		return out
	# Every main file is listed; a missing meta file only loses the details.
	for slot: String in _slots_on_disk():
		if out.size() >= MAX_SLOTS:
			break
		out.append(_entry(slot))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["seq"]) > int(b["seq"]) or (int(a["seq"]) == int(b["seq"]) and str(a["slot"]) < str(b["slot"])))
	return out


## What a list shows for one save: {"slot", "kind" ("main", "autosave" or
## "manual"), "park_key" (the key of the park it belongs to: its own saves
## and autosaves are that key and key_auto1 to _auto3), "park_name", "name"
## (the player's name for a manual save, else the park's), "scenario",
## "date_text", "cash", "guests", "seq", "speed", "models"}. Read from the meta file, or from
## the save itself when that is missing.
static func _entry(slot: String) -> Dictionary:
	_settle()
	var meta: Dictionary = _read_meta(slot)
	# A meta file older than its park file is from the save before (the app
	# stopped between the two writes, review 2026-12-24-save F4): the park
	# file says what it is. A rename keeps a file's time, and the meta file
	# is always written after the park file.
	var main_path: String = _path(slot, ".json")
	if not meta.is_empty() and FileAccess.file_exists(main_path) \
			and FileAccess.get_modified_time(_path(slot, ".meta.json")) < FileAccess.get_modified_time(main_path):
		var from_save: Dictionary = _meta_from_save(slot)
		if not from_save.is_empty():
			from_save["name"] = meta.get("name", "")
			from_save["speed"] = meta.get("speed", 1)
			from_save["models"] = meta.get("models", [])
			meta = from_save
	if meta.is_empty():
		# No meta file (a full device at the moment it was written): the
		# save itself says what it is. Never skipped.
		meta = _meta_from_save(slot)
	var kind: String = "main"
	var own: String = slot
	if slot.begins_with("manual_"):
		kind = "manual"
		own = CommandInput.get_string(meta, "park_key")
	elif _auto_base(slot) != "":
		kind = "autosave"
		own = _auto_base(slot)
	if not good_slot(own):
		own = CommandInput.get_string(meta, "scenario")
	var park_name: String = CommandInput.clean_text(CommandInput.get_string(meta, "park_name"), 64)
	var given: String = clean_save_name(CommandInput.get_string(meta, "name"))
	return {
		"slot": slot,
		"kind": kind,
		"park_key": own if good_slot(own) else "",
		"park_name": park_name,
		"name": given if given != "" else park_name,
		"scenario": CommandInput.get_string(meta, "scenario").left(64),
		"date_text": CommandInput.get_string(meta, "date_text").left(64),
		"cash": CommandInput.get_int(meta, "cash", -1000000000000, 1000000000000),
		"guests": CommandInput.get_int(meta, "guests", 0, 1000000),
		"seq": CommandInput.get_int(meta, "seq", 0, MAX_SEQ),
		"speed": CommandInput.get_int(meta, "speed", 0, 4, 1),
		# The ride models of the park, for the front page (_meta_models).
		"models": _meta_models(meta),
	}


static func delete_park(slot: String) -> void:
	_settle()
	if not good_slot(slot):
		return
	_forget(slot)
	for suffix: String in [".json", ".json.bak", ".json.tmp", ".meta.json", ".meta.json.tmp"]:
		var path: String = _path(slot, suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## The longest slot name. A player's scenario id is "my_" and up to 32
## characters (ScenarioStore.MAX_SLOT), and its autosaves add "_auto3", 41 in
## all, so 64 leaves room. The longest file name, "<slot>.meta.json.tmp", is
## 78 characters, far inside the 255 a file name may have on Android and
## Windows. Saves under the old limit of 40 keep their names.
const MAX_SLOT_LENGTH: int = 64


## Slot names: 1 to MAX_SLOT_LENGTH of a to z, 0 to 9, _ and -. Never a path.
static func good_slot(slot: String) -> bool:
	if slot.is_empty() or slot.length() > MAX_SLOT_LENGTH:
		return false
	for i: int in slot.length():
		var c: int = slot.unicode_at(i)
		if not ((c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95 or c == 45):
			return false
	return true


# The canonical form ----------------------------------------------------------


## The canonical save form, and its hash for tests (ARCHITECTURE 5.8).
## for_thread leaves out the world, the history and the guests, which a
## background save makes on its thread (see _prepare).
static func park_to_dict(park: Park, for_thread: bool = false) -> Dictionary:
	var data: Dictionary = {
		"format": FORMAT,
		"app": str(ProjectSettings.get_setting("application/config/version", "")),
		"park_name": park.park_name,
		"seed": SaveCodec.int_text(park.park_seed),
		"scenario_id": park.scenario.def.id if park.scenario != null and park.scenario.def != null else "",
		"clock": park.clock.to_dict(),
		"rng": park.rng.to_dict(),
		"pending": Array(park.pending()),
	}
	if not for_thread:
		data["world"] = park.world.to_dict()
	# Only when set, so a park keyed by its scenario saves as before.
	if park.save_key != "":
		data["save_key"] = park.save_key
	# Only when there is one (FEATURES F7), so a park without saves as before.
	if not park.records.is_empty():
		data["records"] = park.records.to_list()
	# Only when a hint was told, so older parks save as before.
	if not park.hints_told.is_empty():
		data["hints_told"] = Array(park.hints_told)
	for key: String in STORES:
		if for_thread and (key == "guests" or key == "history"):
			continue
		var store: Object = _store(park, key)
		if store != null and store.has_method("to_dict"):
			var part: Variant = store.call("to_dict")
			data[key] = part if part is Dictionary else {}
	return data


static func state_hash(park: Park) -> String:
	return JSON.stringify(park_to_dict(park), "", true, true).sha256_text()


## A copy of the park with the commands run on it in order, for a planner
## that must look at the park as those would leave it (GateGround: a queue
## over ground that is not changed yet). null when one is refused. The park
## itself does not change. Slow: a whole save and load, so only for a
## plan made once when the player asks.
static func what_if(park: Park, commands: Array) -> Park:
	# A plan looking at ground not there (World.ghost_ground) is not copied:
	# the copy would read that ground, and pack() would end the plan's look.
	if park.world.ghost_ground_on:
		return null
	var copy: Park = park_from_dict(park_to_dict(park), park.defs)
	if copy == null:
		return null
	for c: Variant in commands:
		if not (c is Dictionary) or not copy.execute(c).ok:
			return null
	return copy


## Builds a park from a parsed save of the current format, or null with
## last_error set. Every field is checked.
static func park_from_dict(data: Dictionary, defs: DefLibrary) -> Park:
	var out: Dictionary = {}
	var park: Park = _park_from_dict(data, defs, out)
	if park == null:
		last_error = str(out.get("error", ""))
	return park


## park_from_dict() with why it failed in out["error"], touching nothing
## shared, so a worker thread can run it (LoadJob).
static func _park_from_dict(data: Dictionary, defs: DefLibrary, out: Dictionary) -> Park:
	var ok: Array = [true]
	var seed_value: int = SaveCodec.text_int(data.get("seed"), ok)
	if not ok[0]:
		out["error"] = "This save is damaged (seed)."
		return null
	var park: Park = Park.new(defs, seed_value)
	var name: String = CommandInput.get_string(data, "park_name", "My Park")
	name = CommandInput.clean_text(name, 64)
	park.park_name = name if not name.is_empty() else "My Park"
	var own_key: String = CommandInput.get_string(data, "save_key")
	# Never a manual slot or an autosave name (SaveStore.open_save gives the
	# key of a main or autosave from its slot).
	park.save_key = own_key if good_slot(own_key) and not own_key.begins_with("manual_") and _auto_base(own_key) == "" else ""
	var clock: Variant = data.get("clock")
	if not (clock is Dictionary) or not park.clock.from_dict(clock):
		out["error"] = "This save is damaged (date)."
		return null
	var rng: Variant = data.get("rng")
	if not (rng is Dictionary) or not park.rng.from_dict(rng):
		out["error"] = "This save is damaged (random streams)."
		return null
	var scenario_id: String = CommandInput.get_string(data, "scenario_id")
	if scenario_id != "" and park.scenario != null:
		park.scenario.def = ScenarioState.saved_def(defs, scenario_id, data.get("scenario"))
		# Underground building comes from the scenario's rules (ScenarioRules).
		var sd: ScenarioDef = park.scenario.def
		park.world.underground = sd != null and (sd.underground or sd.editor)
	var pending: Array[Dictionary] = []
	for command: Variant in CommandInput.get_array(data, "pending", Park.MAX_PENDING):
		if command is Dictionary and (command as Dictionary).get("type") is String and CommandInput.is_plain(command):
			pending.append(command)
	park.set_pending(pending)
	var world: Variant = data.get("world")
	if not (world is Dictionary) or not park.world.from_dict(park, world):
		out["error"] = "This save is damaged (map)."
		return null
	for key: String in STORES:
		var part: Variant = data.get(key)
		var store: Object = _store(park, key)
		if data.has(key) and not (part is Dictionary):
			# Missing is an older format; there and of the wrong type is damage,
			# and load_park then tries the backup.
			out["error"] = "This save is damaged (%s)." % key
			return null
		if not (part is Dictionary) or store == null or not store.has_method("from_dict"):
			continue
		var loaded: Variant = store.call("from_dict", park, part)
		if not (loaded is bool) or not loaded:
			out["error"] = "This save is damaged (%s)." % key
			return null
	# Missing in older saves: no records yet. Of the wrong type is damage.
	if data.has("records"):
		if not (data["records"] is Array) or (data["records"] as Array).size() > 64:
			out["error"] = "This save is damaged (records)."
			return null
		park.records.from_list(data["records"])
	# Missing in older saves. Anything wrong in it is dropped: hints only.
	park.hints_told = _read_hints(data.get("hints_told"))
	# A park saved with the fixed rating, a section or not, switches to the
	# live one at its next end of day if its scenario has it now (17.1).
	park.rating.switch_due = not park.rating.live
	park.after_load()
	return park


## The known hint ids of a saved list, each once, at most Park.MAX_HINTS.
## Anything else, or a list past a far ceiling, is dropped. Never refuses.
static func _read_hints(raw: Variant) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not (raw is Array) or (raw as Array).size() > 1000:
		return out
	for v: Variant in raw:
		if v is String and Park.HINTS.has(v) and not out.has(v) and out.size() < Park.MAX_HINTS:
			out.append(v)
	return out


static func _store(park: Park, key: String) -> Object:
	match key:
		"finance":
			return park.finance
		"weather":
			return park.weather
		"research":
			return park.research
		"marketing":
			return park.marketing
		"rating":
			return park.rating
		"scenario":
			return park.scenario
		"rides":
			return park.rides
		"stalls":
			return park.stalls
		"staff":
			return park.staff
		"guests":
			return park.guests
		"history":
			return park.history
		"day_night":
			return park.day_night
		"vip":
			return park.vip
		"grounds":
			return park.grounds
	return null


## Upgrades a parsed save from an older format to the next, one step at a
## time. Each format change adds a step here and a fixture in
## tests/save/fixtures/. An empty result means the save cannot be read.
static func migrate(data: Dictionary, from_format: int) -> Dictionary:
	if from_format < 1 or from_format > FORMAT:
		return {}
	var out: Dictionary = data
	var format: int = from_format
	if format == 1:
		out = _from_1(out)
		format = 2
	if format == 2:
		out = _from_2(out)
		format = 3
	if format == 3:
		out = _from_3(out)
		format = 4
	if format == 4:
		out = _from_4(out)
		format = 5
	return out if format == FORMAT else {}


## Format 1 had no weather, research, marketing or park rating sections and
## no loan limit. Each store's from_dict() fills a missing field with the
## default that matches how a format 1 park played (no weather, no research,
## no campaigns, the rating fixed at 500, no loans), so only the number moves.
static func _from_1(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate()
	out["format"] = 2
	return out


## Format 2 had no broken path items, no vandalism switch and no security
## guards. Missing fields load as working items and vandalism off, which is
## how a format 2 park played, so only the number moves.
static func _from_2(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate()
	out["format"] = 3
	return out


## Format 3 had no zones, duties, training, stall build ticks or history.
## Missing fields load as the whole park, every duty on, built at tick 0 and
## an empty history, which plays as a format 3 park did.
static func _from_3(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate()
	out["format"] = 4
	return out


## Format 4 is the beta builds up to 2026-12-23 (commit 3776e7d). It had
## no guest groups, no record of guests passing a ride by, no themes, cable
## or transport stations, no copy of a player's scenario, no editor draft
## and no underground building. Every store's from_dict() reads a missing
## field as the default that plays like a format 4 park: guests alone, no
## platforms, nothing underground. A format 4 park was always one of ours,
## so its scenario comes from data/scenarios/ by id, as before. It played
## by the rules of that version of the file, so those (BetaRules) are
## written in as the park's own rules block (ScenarioRules). A format 5 save
## always holds its own block; one without plays today's file as it is.
static func _from_4(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate()
	out["format"] = 5
	var section: Variant = out.get("scenario")
	if section is Dictionary:
		var id: Variant = (section as Dictionary).get("def")
		if id is String and BetaRules.RULES.has(id):
			var copy: Dictionary = (section as Dictionary).duplicate()
			copy["rules"] = (BetaRules.RULES[id] as Dictionary).duplicate(true)
			out["scenario"] = copy
	return out


## The first value that JSON cannot carry back exactly, as a path, or "".
static func find_bad_value(v: Variant, path: String) -> String:
	# The quick walk first: no path text is made unless something is wrong.
	if path == "" and _all_good(v):
		return ""
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return ""
		TYPE_FLOAT:
			return path + " is not a finite number" if is_nan(v) or is_inf(v) else ""
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			for f: float in v:
				if is_nan(f) or is_inf(f):
					return path + " holds a number that is not finite"
			return ""
		TYPE_ARRAY:
			var a: Array = v
			for i: int in a.size():
				var bad: String = find_bad_value(a[i], "%s[%d]" % [path, i])
				if bad != "":
					return bad
			return ""
		TYPE_DICTIONARY:
			var d: Dictionary = v
			var keys: Array = d.keys()
			keys.sort()
			for key: Variant in keys:
				if not (key is String):
					return path + " has a key that is not text, which JSON would change"
				var bad: String = find_bad_value(d[key], "%s.%s" % [path, str(key)])
				if bad != "":
					return bad
			return ""
	return "%s is a %s, which a save cannot hold" % [path, type_string(typeof(v))]


## True when JSON carries every value back exactly: find_bad_value()'s rules
## with no path text. Pure.
static func _all_good(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return true
		TYPE_FLOAT:
			return not (is_nan(v) or is_inf(v))
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			for f: float in v:
				if is_nan(f) or is_inf(f):
					return false
			return true
		TYPE_ARRAY:
			for item: Variant in (v as Array):
				if not _all_good(item):
					return false
			return true
		TYPE_DICTIONARY:
			var d: Dictionary = v
			for key: Variant in d:
				if not (key is String) or not _all_good(d[key]):
					return false
			return true
	return false


# Files -------------------------------------------------------------------------


static func _path(slot: String, suffix: String) -> String:
	return parks_dir().path_join(slot + suffix)


## Writes text to path through a temp file and a rename. With keep_backup the
## old file becomes path.bak first. Returns "" or a plain reason.
static func _write_atomic(path: String, text: String, keep_backup: bool) -> String:
	match write_text_file(path, text, keep_backup):
		"":
			return ""
		"open":
			return "The park could not be saved: the device refused to write the file."
		"full":
			return "The park could not be saved: the device may be full."
		"aside":
			return "The park could not be saved: the old save could not be moved aside."
	return "The park could not be saved: the new file could not be put in place."


## Tests only: when 0 or more, every write stores at most this many bytes,
## as a full device does. Game code never sets it.
static var test_write_cap: int = -1


## Writes text to path through a temp file and a rename, for every file the
## game keeps. With keep_backup the old file becomes path.bak first. Returns
## "" or what went wrong: "open", "full" (the file on disk came out short),
## "aside" or "place". Safe on a worker thread: it touches no shared state
## but test_write_cap.
static func write_text_file(path: String, text: String, keep_backup: bool) -> String:
	var tmp: String = path + ".tmp"
	var bytes: PackedByteArray = text.to_utf8_buffer()
	var file: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return "open"
	var stored: bool = false
	if test_write_cap >= 0 and test_write_cap < bytes.size():
		stored = file.store_buffer(bytes.slice(0, test_write_cap))
	else:
		stored = file.store_buffer(bytes)
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	# A full device may cut the file short without any error: the size on
	# disk is the proof (review 2026-12-24-save F1).
	if not stored or write_error != OK or FileAccess.get_size(tmp) != bytes.size():
		DirAccess.remove_absolute(tmp)
		return "full"
	var had_main: bool = FileAccess.file_exists(path)
	if keep_backup and had_main and not _reads_whole(path):
		# A cut off file never pushes the good backup out: it goes instead.
		DirAccess.remove_absolute(path)
		had_main = false
	if keep_backup and had_main:
		if DirAccess.rename_absolute(path, path + ".bak") != OK:
			# Some systems will not rename onto a file: clear the old backup.
			DirAccess.remove_absolute(path + ".bak")
			if DirAccess.rename_absolute(path, path + ".bak") != OK:
				DirAccess.remove_absolute(tmp)
				return "aside"
	if DirAccess.rename_absolute(tmp, path) != OK:
		if FileAccess.file_exists(path) and not keep_backup:
			DirAccess.remove_absolute(path)
		if DirAccess.rename_absolute(tmp, path) != OK:
			if keep_backup and had_main:
				DirAccess.rename_absolute(path + ".bak", path)
			DirAccess.remove_absolute(tmp)
			return "place"
	return ""


## True when the file at path can be a whole JSON object: it starts with {
## and ends with }. Cheap: two bytes are read, whatever its size. Every file
## the game writes is one JSON object with nothing after it.
static func _reads_whole(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var size: int = file.get_length()
	if size < 2:
		file.close()
		return false
	var first: int = file.get_8()
	file.seek(size - 1)
	var last: int = file.get_8()
	file.close()
	return first == 0x7B and last == 0x7D


static func _load_file(path: String, defs: DefLibrary) -> Park:
	var out: Dictionary = {}
	var park: Park = _read_park(path, defs, out)
	_was_newer = bool(out.get("newer", false))
	if park == null:
		last_error = str(out.get("error", ""))
	return park


## _load_file() with why it failed in out["error"] and out["newer"] true for
## a save from a newer game, touching nothing shared, so a worker thread can
## run it (LoadJob).
## Most entries early_ids() gives: far over any real park.
const EARLY_MAX: int = 4000


static func _read_park(path: String, defs: DefLibrary, out: Dictionary) -> Park:
	if not FileAccess.file_exists(path):
		out["error"] = "There is no saved park here."
		return null
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		out["error"] = "The saved park could not be opened."
		return null
	if file.get_length() > MAX_SAVE_BYTES:
		out["error"] = "This save is too large to be a real park."
		return null
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		out["error"] = "This save is damaged and can't be read."
		return null
	var data: Dictionary = json.data
	if not CommandInput.has_int(data, "format", 1, 1000000):
		out["error"] = "This save is damaged (format)."
		return null
	var format: int = int(data["format"])
	if format > FORMAT:
		out["newer"] = true
		out["error"] = "This park was saved by a newer version of the game. Update the game to open it."
		return null
	if format < FORMAT:
		data = migrate(data, format)
		if data.is_empty():
			out["error"] = "This save is from an old version that can no longer be read."
			return null
	# A load on a worker (LoadJob) hears what models the park needs before
	# the park is built, so they can build meanwhile.
	var early: Variant = out.get("early")
	if early is Callable:
		(early as Callable).call(early_ids(data))
	return _park_from_dict(data, defs, out)


## The rides, stalls and scenery of a parsed save, before any check, as
## [kind, def id, id] entries (kind "ride", "stall" or "scenery"; scenery
## once per def, id 0). Only a hint of what to build early: the real load
## still checks every field. Pure.
static func early_ids(data: Dictionary) -> Array:
	var out: Array = []
	var seen: Dictionary[String, bool] = {}
	for part: Array in [["rides", "rides", "ride"], ["stalls", "stalls", "stall"], ["world", "scenery", "scenery"]]:
		var block: Variant = data.get(part[0])
		var list: Variant = (block as Dictionary).get(part[1]) if block is Dictionary else null
		if not (list is Array):
			continue
		for rec: Variant in list:
			if out.size() >= EARLY_MAX:
				return out
			if not (rec is Dictionary) or not ((rec as Dictionary).get("def") is String):
				continue
			var def_id: String = rec["def"]
			var id_v: Variant = (rec as Dictionary).get("id", 0)
			var id: int = int(id_v) if (id_v is float or id_v is int) and absf(float(id_v)) < 1.0e9 else 0
			if part[2] == "scenery":
				if seen.has(def_id):
					continue
				seen[def_id] = true
				id = 0
			out.append([part[2], def_id, id])
	return out


## The key of a park's own saves: Park.save_key, else its scenario id. Pure.
static func key_of(park: Park) -> String:
	if park.save_key != "":
		return park.save_key
	return park.scenario.def.id if park.scenario != null and park.scenario.def != null else ""


static func _meta_of(park: Park, slot: String) -> Dictionary:
	var month: int = park.clock.month()
	return {
		"slot": slot,
		"park_name": park.park_name,
		"scenario": park.scenario.def.id if park.scenario != null and park.scenario.def != null else "",
		"park_key": key_of(park),
		"date_text": "Day %d of %s, Year %d" % [park.clock.day(), MONTHS[month], park.clock.year()],
		"cash": park.finance.cash,
		"guests": park.guests.in_park,
		"format": FORMAT,
		"models": _models_of(park),
	}


## Most ride model ids a meta file lists, and their longest length.
const META_MODELS_MAX: int = 64
const META_MODEL_LEN: int = 64


## The model ids of the park's flat rides, each once, in ride order, for the
## meta file: the front page loads their ride scripts before Continue is
## tapped. Only a hint; nothing else reads it.
static func _models_of(park: Park) -> Array:
	var out: Array = []
	for id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(id)
		if ride == null or ride.def == null or ride.track != null:
			continue
		var model: String = ride.def.model
		if model != "" and model.length() <= META_MODEL_LEN and not out.has(model):
			out.append(model)
			if out.size() >= META_MODELS_MAX:
				break
	return out


## The "models" list of a meta file, checked: strings that are plain ids,
## at most META_MODELS_MAX. [] when missing (every older meta file) or bad.
static func _meta_models(meta: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var list: Variant = meta.get("models")
	if not (list is Array):
		return out
	for v: Variant in list:
		if out.size() >= META_MODELS_MAX:
			break
		if v is String and (v as String).length() <= META_MODEL_LEN and (v as String).is_valid_ascii_identifier() and not out.has(v):
			out.append(v)
	return out


## The details of a save read from its main file (or its backup), for a
## save whose meta file is missing or damaged: scenario id, park name, date,
## cash, guests and the sequence number. {} when neither file reads.
static func _meta_from_save(slot: String) -> Dictionary:
	for suffix: String in [".json", ".json.bak"]:
		var path: String = _path(slot, suffix)
		if not FileAccess.file_exists(path):
			continue
		# A file read before, unchanged since, is not read again: a big or
		# damaged save would otherwise be parsed for every list.
		var stamp: String = "%d:%d" % [FileAccess.get_modified_time(path), FileAccess.get_size(path)]
		var memo: Variant = _save_meta_memo.get(path)
		if memo is Array and str((memo as Array)[0]) == stamp:
			if ((memo as Array)[1] as Dictionary).is_empty():
				continue
			return ((memo as Array)[1] as Dictionary).duplicate()
		var found: Dictionary = _read_save_details(slot, path)
		if _save_meta_memo.size() >= MAX_SLOTS:
			_save_meta_memo.clear()
		_save_meta_memo[path] = [stamp, found]
		if not found.is_empty():
			return found.duplicate()
	return {}


## Save files read by _meta_from_save: path -> [stamp, details].
static var _save_meta_memo: Dictionary = {}


static func _read_save_details(slot: String, path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_SAVE_BYTES:
		return {}
	var json: JSON = JSON.new()
	var failed: bool = json.parse(file.get_as_text()) != OK
	file.close()
	if failed or not (json.data is Dictionary):
		return {}
	var data: Dictionary = json.data
	var clock: SimClock = SimClock.new()
	var clock_data: Variant = data.get("clock")
	if not (clock_data is Dictionary) or not clock.from_dict(clock_data):
		clock = SimClock.new()
	var finance: Variant = data.get("finance")
	var guests: Variant = data.get("guests")
	return {
		"slot": slot,
		"park_name": CommandInput.get_string(data, "park_name"),
		"scenario": CommandInput.get_string(data, "scenario_id"),
		"date_text": "Day %d of %s, Year %d" % [clock.day(), MONTHS[clock.month()], clock.year()],
		"cash": CommandInput.get_int(finance, "cash", -1000000000000, 1000000000000) if finance is Dictionary else 0,
		"guests": CommandInput.get_int(guests, "in_park", 0, 1000000) if guests is Dictionary else 0,
		"seq": CommandInput.get_int(data, "seq", 0, MAX_SEQ),
		"park_key": CommandInput.get_string(data, "save_key", CommandInput.get_string(data, "scenario_id")),
		"format": CommandInput.get_int(data, "format", 0, 1000000),
	}


static func _read_meta(slot: String) -> Dictionary:
	var path: String = _path(slot, ".meta.json")
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_META_BYTES:
		return {}
	# A JSON instance reports a damaged file quietly, without an engine error.
	var json: JSON = JSON.new()
	var failed: bool = json.parse(file.get_as_text()) != OK
	file.close()
	return json.data if not failed and json.data is Dictionary else {}


## One more than the highest save sequence number on the device, so the list
## sorts newest first without reading any clock.
## Only the game writes the folder, so the files are read the first time only
## and the number is kept after that.
static func _next_seq() -> int:
	if _top_seq < 0:
		_top_seq = 0
		for slot: String in _slots_on_disk():
			_top_seq = maxi(_top_seq, int(_entry(slot)["seq"]))
	# Never past the ceiling _entry reads (review 2026-12-24-save-fixes S3): a
	# tampered meta file at the top would make every later save read as 0.
	_top_seq = mini(_top_seq + 1, MAX_SEQ)
	return _top_seq


## Every slot with a park on the device, sorted: a main file, or only its
## .bak when a save was cut off between its two renames (review
## 2026-12-24-save F3), since load_park opens that too.
static func _slots_on_disk() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(parks_dir()):
		return out
	var names: PackedStringArray = DirAccess.get_files_at(parks_dir())
	for file_name: String in names:
		var slot: String = ""
		if file_name.ends_with(".json.bak"):
			slot = file_name.trim_suffix(".json.bak")
		elif file_name.ends_with(".json") and not file_name.ends_with(".meta.json"):
			slot = file_name.trim_suffix(".json")
		if slot != "" and good_slot(slot) and not out.has(slot):
			out.append(slot)
	out.sort()
	return out


## Drops what _meta_from_save remembers about a slot's files.
static func _forget(slot: String) -> void:
	for suffix: String in [".json", ".json.bak"]:
		_save_meta_memo.erase(_path(slot, suffix))


## The park key of an autosave slot ("key" of "key_auto2"), or "" when slot
## is not an autosave name. Pure.
static func _auto_base(slot: String) -> String:
	for i: int in AUTOSAVE_SLOTS:
		var tail: String = "_auto%d" % (i + 1)
		if slot.ends_with(tail) and slot.length() > tail.length():
			return slot.left(slot.length() - tail.length())
	return ""


## Opens a save for play (DESIGN 21.1). The one call screens use, so a
## loaded park never saves over another park's saves:
## - a main save or autosave plays as the park of that slot (its key comes
##   from the slot name, whatever the file says);
## - a manual save plays as the park it was made from while that park has no
##   main save or autosave left; else it becomes a park of its own with a
##   new key (new_park_key). The manual save itself is never changed.
## Null with last_error when it can not be read.
static func open_save(slot: String, defs: DefLibrary) -> Park:
	var park: Park = load_park(slot, defs)
	if park == null:
		return null
	_open_key(slot, park)
	return park


## The key a park opened from this slot saves under (open_save()).
static func _open_key(slot: String, park: Park) -> void:
	var scenario: String = park.scenario.def.id if park.scenario != null and park.scenario.def != null else ""
	if slot.begins_with("manual_"):
		var from: String = key_of(park)
		if from != "" and not _key_used(from):
			return
		var fresh: String = new_park_key(scenario if good_slot(scenario) else "park")
		if fresh == "":
			fresh = new_park_key("park")
		park.save_key = "" if fresh == scenario else fresh
		return
	var own: String = _auto_base(slot)
	if own == "":
		own = slot
	park.save_key = "" if own == scenario else own


# Settings ------------------------------------------------------------------------


## The saved settings, checked. Keys are text up to 64 characters. Values are
## true or false, whole numbers (as int), other finite numbers, text up to 256
## characters, or lists of up to 64 of those. Anything else is dropped. An
## empty dictionary when there is no file or it is damaged.
static func load_settings() -> Dictionary:
	if not FileAccess.file_exists(settings_path()):
		return {}
	var file: FileAccess = FileAccess.open(settings_path(), FileAccess.READ)
	if file == null or file.get_length() > MAX_SETTINGS_BYTES:
		return {}
	var json: JSON = JSON.new()
	var parsed: int = json.parse(file.get_as_text())
	file.close()
	if parsed != OK or not (json.data is Dictionary):
		return {}
	return clean_settings(json.data)


static func save_settings(settings: Dictionary) -> void:
	var clean: Dictionary = clean_settings(settings)
	make_dirs()
	_write_atomic(settings_path(), JSON.stringify(clean, "", true, true), false)


## Keeps only the keys and values load_settings() accepts.
static func clean_settings(settings: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var keys: Array = settings.keys()
	keys.sort()
	for key: Variant in keys:
		if out.size() >= MAX_SETTINGS_KEYS:
			break
		if not (key is String) or (key as String).is_empty() or (key as String).length() > 64:
			continue
		var value: Variant = _clean_setting(settings[key])
		if value != null:
			out[key] = value
	return out


static func _clean_setting(v: Variant) -> Variant:
	if v is bool:
		return v
	if v is int:
		return v
	if v is float:
		if is_nan(v) or is_inf(v):
			return null
		if v == floorf(v) and absf(v) <= CommandInput.MAX_EXACT:
			return int(v)
		return v
	if v is String:
		return v if (v as String).length() <= 256 else null
	if v is Array and (v as Array).size() <= 64:
		var out: Array = []
		for item: Variant in v:
			if item is Array:
				return null
			var clean: Variant = _clean_setting(item)
			if clean == null:
				return null
			out.append(clean)
		return out
	return null
