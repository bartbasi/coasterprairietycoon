# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every ride of data/rides whose model the rides folder owns builds through
## ModelRegistry, the pack rides through the lazy table.


func after_each() -> void:
	Lazy.finish()


const RIDES_DIR: String = "res://data/rides"
const PACK_DIR: String = "res://src/models/rides"


## Every ride of the data whose model the rides folder owns builds. A few rides
## (cars on a road, water rides, boats) have no flat model yet; test_content.gd
## counts those, and they are not the packs' business.
func test_every_ride_of_the_data_builds_through_the_table() -> void:
	var style: ModelStyle = ModelStyle.new()
	var owned: Array[String] = ["carousel", "spinning_cups", "swinging_ship"]
	owned.append_array(RideModels.THRILL_IDS)
	owned.append_array(RideModels.GENTLE_IDS)
	var checked: int = 0
	var from_packs: int = 0
	for file: String in DirAccess.get_files_at(RIDES_DIR):
		if not file.ends_with(".json"):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(RIDES_DIR.path_join(file)))
		if not (data is Dictionary):
			continue
		var model: String = str((data as Dictionary).get("model", ""))
		var pack_ride: bool = RideModels.PACK_OF.has(model)
		if not pack_ride and not owned.has(model):
			continue
		var made: ModelResult = ModelRegistry.build(model, {}, style)
		assert_not_null(made, "%s (model %s) builds" % [file, model])
		if made != null:
			assert_true(made.triangles > 0, "%s has triangles" % model)
		checked += 1
		if pack_ride:
			from_packs += 1
	assert_eq(from_packs, RideModels.PACK_OF.size(), "every pack ride has a data file")
	assert_true(checked >= 70, "the ride data was read (%d)" % checked)
