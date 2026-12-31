# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Save, load and compare (ARCHITECTURE 11 and 14). The park under test is a
## bot park a few game days old, so it holds guests, queues, stalls and staff.
## All slots are named qa_* and removed again.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const SharedRun: GDScript = preload("res://tools/bot/shared_run.gd")
const Replay: GDScript = preload("res://tools/bot/replay.gd")

const SLOT: String = "qa_roundtrip"
const FIXTURES: String = "res://tests/save/fixtures"
const AGE_TICKS: int = 4800

var _slots: PackedStringArray = PackedStringArray()


func after_each() -> void:
	for slot: String in _slots:
		SaveStore.delete_park(slot)


func _slot(name: String) -> String:
	_slots.append(name)
	return name


## A bot park AGE_TICKS old, made by replaying the shared run's commands.
func _aged_park(run: SharedRun.Run) -> Park:
	var park: Park = ParkSetup.new_park(SharedRun.SEED)
	Replay.play(park, run.bot.log, AGE_TICKS)
	return park


func _ready_run() -> SharedRun.Run:
	var run: SharedRun.Run = SharedRun.get_run()
	if not run.problems.is_empty():
		print("SKIP save: %s" % run.problems[0])
		return null
	return run


func test_save_load_same_hash() -> void:
	var run: SharedRun.Run = _ready_run()
	if run == null:
		return
	var park: Park = _aged_park(run)
	assert_true(park.guests.in_park > 0, "the aged park has no guests, so the test proves little")
	var before: String = SaveStore.state_hash(park)
	var problem: String = SaveStore.save_park(park, _slot(SLOT))
	assert_eq(problem, "", "save_park failed")
	var loaded: Park = SaveStore.load_park(SLOT, ParkSetup.library())
	assert_not_null(loaded, "load_park failed: " + SaveStore.last_error)
	if loaded == null:
		return
	assert_eq(SaveStore.state_hash(loaded), before, "the loaded park hashes differently")
	assert_eq(loaded.clock.tick, park.clock.tick)
	assert_eq(loaded.finance.cash, park.finance.cash)
	assert_eq(loaded.guests.in_park, park.guests.in_park)
	assert_eq(loaded.rides.ids.size(), park.rides.ids.size())
	# Save the loaded park again: the file text is the same.
	var text_a: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var text_b: String = JSON.stringify(SaveStore.park_to_dict(loaded), "", true, true)
	assert_true(text_a == text_b, "saving the loaded park gives other text")


func test_continuation_after_load() -> void:
	var run: SharedRun.Run = _ready_run()
	if run == null:
		return
	var a: Park = _aged_park(run)
	assert_eq(SaveStore.save_park(a, _slot(SLOT)), "", "save_park failed")
	var b: Park = SaveStore.load_park(SLOT, ParkSetup.library())
	assert_not_null(b, "load_park failed: " + SaveStore.last_error)
	if b == null:
		return
	var until: int = AGE_TICKS + 4800
	var mismatches_a: int = Replay.play(a, run.bot.log, until)
	var mismatches_b: int = Replay.play(b, run.bot.log, until)
	assert_eq(mismatches_a + mismatches_b, 0, "a command gave another result than when recorded")
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(a), "the loaded park drifted from the one never saved")


func test_queued_commands_survive_a_save() -> void:
	var run: SharedRun.Run = _ready_run()
	if run == null:
		return
	var a: Park = _aged_park(run)
	var ride_id: int = a.rides.ids[0]
	# Queued, not applied yet. The save must hold it.
	a.submit(RideArea.ride_set(ride_id, "price", 70))
	assert_eq(SaveStore.save_park(a, _slot(SLOT)), "", "save_park failed")
	var b: Park = SaveStore.load_park(SLOT, ParkSetup.library())
	assert_not_null(b, "load_park failed: " + SaveStore.last_error)
	if b == null:
		return
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(a), "the queue changed in the save")
	ParkSetup.run_ticks(a, 20)
	ParkSetup.run_ticks(b, 20)
	assert_eq(a.rides.ride(ride_id).price, 70, "the queued price was not applied in the original")
	assert_eq(b.rides.ride(ride_id).price, 70, "the queued price was lost by the save")
	assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(a))


func test_every_fixture_loads() -> void:
	var run: SharedRun.Run = _ready_run()
	if run == null:
		return
	if not DirAccess.dir_exists_absolute(FIXTURES):
		print("SKIP fixtures: %s does not exist yet" % FIXTURES)
		return
	var names: PackedStringArray = DirAccess.get_files_at(FIXTURES)
	names.sort()
	var count: int = 0
	for file_name: String in names:
		if not file_name.ends_with(".json"):
			continue
		count += 1
		var text: String = FileAccess.get_file_as_string(FIXTURES.path_join(file_name))
		var slot: String = _slot("qa_fixture_%d" % count)
		DirAccess.make_dir_recursive_absolute(SaveStore.PARKS_DIR)
		var file: FileAccess = FileAccess.open("%s/%s.json" % [SaveStore.PARKS_DIR, slot], FileAccess.WRITE)
		assert_not_null(file, "could not copy fixture " + file_name)
		if file == null:
			continue
		file.store_string(text)
		file.close()
		var loaded: Park = SaveStore.load_park(slot, ParkSetup.library())
		assert_not_null(loaded, "fixture %s did not load: %s" % [file_name, SaveStore.last_error])
		if loaded != null:
			ParkSetup.run_ticks(loaded, 1200)
	if count == 0:
		print("SKIP fixtures: no .json files in %s yet" % FIXTURES)


func _write_slot(slot: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(SaveStore.PARKS_DIR)
	var file: FileAccess = FileAccess.open("%s/%s.json" % [SaveStore.PARKS_DIR, slot], FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_damaged_files_are_refused_not_crashed() -> void:
	var park: Park = ParkSetup.new_park(1)
	if not ParkSetup.save_alive(park):
		print("SKIP damaged saves: SaveStore.park_to_dict() is empty")
		return
	var library: DefLibrary = ParkSetup.library()
	var good: String = JSON.stringify(SaveStore.park_to_dict(park), "", true, true)
	var newer: Dictionary = SaveStore.park_to_dict(park)
	newer["format"] = 9999
	var cases: Dictionary[String, String] = {
		"qa_empty": "",
		"qa_garbage": "this is not json {{{",
		"qa_truncated": good.substr(0, good.length() >> 1),
		"qa_array": "[1, 2, 3]",
		"qa_null": "null",
		"qa_deep": "[".repeat(600) + "]".repeat(600),
		"qa_newer": JSON.stringify(newer),
	}
	var keys: Array = cases.keys()
	keys.sort()
	for key: String in keys:
		var slot: String = _slot(key)
		_write_slot(slot, cases[key])
		var loaded: Park = SaveStore.load_park(slot, library)
		assert_null(loaded, "%s loaded, it should be refused" % key)
		assert_ne(SaveStore.last_error, "", "%s was refused with no message" % key)
		assert_true(FileAccess.file_exists("%s/%s.json" % [SaveStore.PARKS_DIR, slot]), "%s was overwritten or deleted" % key)


## Every top level field replaced by a wrong type or a hostile number. The
## load may refuse the file or fall back, but it must not crash.
func test_wrong_field_types_do_not_crash() -> void:
	var park: Park = ParkSetup.new_park(1)
	if not ParkSetup.save_alive(park):
		print("SKIP damaged saves: SaveStore.park_to_dict() is empty")
		return
	var library: DefLibrary = ParkSetup.library()
	var data: Dictionary = SaveStore.park_to_dict(park)
	var keys: Array = data.keys()
	keys.sort()
	var junk: Array = [null, "text", [], {}, -1, 1e300, true, [[]], {"a": {"b": "c"}}]
	var slot: String = _slot("qa_fuzz")
	for key: String in keys:
		for value: Variant in junk:
			var copy: Dictionary = data.duplicate(true)
			copy[key] = value
			var loaded: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(copy)), library)
			if loaded != null:
				# A park that loaded must also run and save.
				ParkSetup.run_ticks(loaded, 20)
				assert_false(SaveStore.park_to_dict(loaded).is_empty())
	assert_true(true)
	_write_slot(slot, "{}")
