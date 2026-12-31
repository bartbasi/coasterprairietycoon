# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ride packs load when a ride of theirs is first built, not when the app
## starts. RideModels.PACK_OF says which pack builds which ride, Lazy.PATHS says
## where each pack file is. They must agree with the pack files in both directions.
## (test_pack_threads.gd: threads, warm up, unknown ids. test_pack_rides.gd: every ride builds.)


func after_each() -> void:
	Lazy.finish()


const RIDES_DIR: String = "res://data/rides"
const PACK_DIR: String = "res://src/models/rides"


func _pack_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	for key: StringName in Lazy.PATHS:
		if String(key).begins_with("pack_"):
			keys.append(key)
	return keys


func test_every_pack_file_has_a_path_and_every_path_has_a_file() -> void:
	var on_disk: Array[String] = []
	for file: String in DirAccess.get_files_at(PACK_DIR):
		if file.begins_with("pack_") and file.ends_with(".gd"):
			on_disk.append(PACK_DIR.path_join(file))
	var in_table: Array[String] = []
	for key: StringName in _pack_keys():
		in_table.append(Lazy.PATHS[key])
		assert_true(FileAccess.file_exists(Lazy.PATHS[key]), "%s exists" % Lazy.PATHS[key])
	on_disk.sort()
	in_table.sort()
	assert_eq(on_disk, in_table, "the pack files and Lazy.PATHS list the same packs")


func test_the_table_and_the_pack_files_agree_both_ways() -> void:
	var seen: Dictionary[String, bool] = {}
	for key: StringName in _pack_keys():
		var pack: GDScript = Lazy.pack(key)
		assert_not_null(pack, "%s loads" % key)
		if pack == null:
			continue
		var builders: Dictionary = pack.get_script_constant_map().get("BUILDERS", {})
		assert_true(builders.size() > 0, "%s builds something" % key)
		for id: Variant in builders:
			var model: String = str(id)
			assert_false(seen.has(model), "%s is in one pack only" % model)
			seen[model] = true
			assert_eq(RideModels.PACK_OF.get(model, &""), key, "%s in PACK_OF points at %s" % [model, key])
	for model: String in RideModels.PACK_OF:
		assert_true(seen.has(model), "%s of PACK_OF is built by a pack file" % model)
		assert_true(Lazy.PATHS.has(RideModels.PACK_OF[model]), "%s has a pack path" % model)


## Every ride of the data whose model the rides folder owns builds. A few rides
## (cars on a road, water rides, boats) have no flat model yet; test_content.gd
## counts those, and they are not the packs' business.

func test_the_older_builders_load_through_lazy_keys_too() -> void:
	var ids: Array[String] = ["carousel", "spinning_cups", "swinging_ship"]
	ids.append_array(RideModels.THRILL_IDS)
	ids.append_array(RideModels.GENTLE_IDS)
	for id: String in ids:
		var key: StringName = RideModels.script_key(id)
		assert_true(key != &"", "%s has a key" % id)
		assert_true(Lazy.PATHS.has(key), "%s of %s is in Lazy.PATHS" % [key, id])
		assert_true(String(key).begins_with("ride_"), "%s is an older builder" % id)
		assert_true(FileAccess.file_exists(Lazy.PATHS[key]), "%s exists" % Lazy.PATHS[key])
	assert_true(RideModels.script_key("frog_hoppers") == &"pack_a", "a pack ride has its pack key")
	assert_true(RideModels.script_key("no_such_ride") == &"", "an unknown id has none")
	var style: ModelStyle = ModelStyle.new()
	for id: String in ["carousel", "rocket_tower", "big_wheel"]:
		var made: ModelResult = RideModels.build(id, {}, style)
		assert_not_null(made, "%s builds through its lazy script" % id)
