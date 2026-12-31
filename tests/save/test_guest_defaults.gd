# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A guest field that holds the value the loader gives a missing one is left
## out of the save (GuestStore.SAVE_DEFAULTS). The loader reads such a save
## exactly as the full one: same format, same keys, same park.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")
const FIXTURES: PackedStringArray = ["format_1_slice.json", "format_2_slice.json", "format_3_slice.json", "format_4_busy.json", "format_5_busy.json", "format_5_edges.json"]

var _lib: DefLibrary = null


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _fixture(file_name: String) -> Park:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/save/fixtures/" + file_name))
	var format: int = int((data as Dictionary)["format"])
	var current: Dictionary = data if format == SaveStore.FORMAT else SaveStore.migrate(data, format)
	return SaveStore.park_from_dict(current, _defs())


## The park's save as a file would hold it, every guest field written.
func _full(park: Park) -> Dictionary:
	var d: Dictionary = SaveStore.park_to_dict(park)
	var rows: Array = []
	for id: int in park.guests.ids:
		rows.append(park.guests._guest_out(park.guests.by_id[id], true))
	d["guests"]["guests"] = rows
	return JSON.parse_string(JSON.stringify(d))


func _compact(park: Park) -> Dictionary:
	return JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(park)))


func test_the_table_is_what_the_loader_gives_a_missing_field() -> void:
	var store: GuestStore = GuestStore.new()
	var keys: PackedStringArray = GuestStore.SAVE_DEFAULT_KEYS
	assert_eq(keys.size(), GuestStore.SAVE_DEFAULTS.size(), "one key list, one table")
	# A group member writes the group fields, and a show watcher its own.
	var bare: Dictionary = store._guest_out(store._guest_in({"id": 1}), true)
	var member: Dictionary = store._guest_out(store._guest_in({"id": 2, "group_id": 5}), true)
	for key: String in keys:
		assert_true(GuestStore.SAVE_DEFAULTS.has(key), key)
		var loaded: Variant = bare.get(key, member.get(key))
		if key == "group_id":
			loaded = bare[key]
		if key == "watch_until" or key == "recipe" or key == "group_turns":
			# Written only when not at their default: missing reads as it.
			assert_false(bare.has(key), key)
			continue
		assert_eq(typeof(loaded), typeof(GuestStore.SAVE_DEFAULTS[key]), key)
		assert_eq(JSON.stringify(loaded), JSON.stringify(GuestStore.SAVE_DEFAULTS[key]), key)
	# Every field the save writes is in the table but the three it keeps.
	for key: Variant in member.keys():
		if not ["id", "seg_a", "seg_b", "seg_t1"].has(key):
			assert_true(keys.has(str(key)), "%s is in the table" % key)
	# A bare guest saves as its id, its place and nothing else.
	var compact: Dictionary = store._guest_out(store._guest_in({"id": 1}))
	assert_eq(compact.keys().size(), 2, str(compact))
	assert_true(compact.has("id") and compact.has("seg_a"))


func test_seg_b_and_seg_t1_go_only_when_they_match_their_pair() -> void:
	var store: GuestStore = GuestStore.new()
	var g: Guest = store._guest_in({"id": 1, "seg_a": [4.0, 0.0, 8.0], "seg_t0": 10, "seg_t1": 30})
	g.seg_b = Vector3(4.0, 0.0, 8.0)
	assert_false(store._guest_out(g).has("seg_b"), "the same point")
	g.seg_b = Vector3(4.0000005, 0.0, 8.0)
	assert_true(store._guest_out(g).has("seg_b"))
	assert_true(store._guest_out(g).has("seg_t1"))
	g.seg_t1 = 10
	assert_false(store._guest_out(g).has("seg_t1"))


func test_every_fixture_loads_the_same_with_and_without_the_default_fields() -> void:
	for file_name: String in FIXTURES:
		var p: Park = _fixture(file_name)
		assert_not_null(p, "%s: %s" % [file_name, SaveStore.last_error])
		if p == null:
			continue
		# Played a while, so guests walk, queue, ride and think.
		for t: int in 300:
			p.tick()
		var full: Dictionary = _full(p)
		var compact: Dictionary = _compact(p)
		var a: Park = SaveStore.park_from_dict(full, _defs())
		var b: Park = SaveStore.park_from_dict(compact, _defs())
		assert_not_null(a, file_name)
		assert_not_null(b, file_name)
		if a == null or b == null:
			continue
		var want: String = SaveStore.state_hash(p)
		assert_eq(SaveStore.state_hash(a), want, file_name + " full")
		assert_eq(SaveStore.state_hash(b), want, file_name + " compact")
		# Every guest, field by field, with every field written.
		for id: int in p.guests.ids:
			var from_full: String = JSON.stringify(a.guests._guest_out(a.guests.by_id[id], true))
			var from_compact: String = JSON.stringify(b.guests._guest_out(b.guests.by_id[id], true))
			if from_full != from_compact:
				fail("%s guest %d differs" % [file_name, id])
				break
		for t: int in 60:
			a.tick()
			b.tick()
		assert_eq(SaveStore.state_hash(b), SaveStore.state_hash(a), file_name + " plays on the same")
		if not p.guests.ids.is_empty():
			assert_true(JSON.stringify(compact["guests"]).length() < JSON.stringify(full["guests"]).length(), file_name + " is smaller")


func test_a_saved_and_loaded_file_keeps_the_park() -> void:
	var p: Park = _fixture("format_5_busy.json")
	assert_not_null(p)
	if p == null:
		return
	for t: int in 120:
		p.tick()
	assert_eq(SaveStore.save_park(p, "test_guest_defaults"), "")
	var q: Park = SaveStore.load_park("test_guest_defaults", _defs())
	SaveStore.delete_park("test_guest_defaults")
	assert_not_null(q, SaveStore.last_error)
	if q != null:
		assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
