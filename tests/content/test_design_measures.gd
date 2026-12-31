# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The built-in designs (data/designs) are read with the box, heights and cost stored in their
## files, not laid out and driven at every start. This proves the stored numbers equal a fresh
## measurement and that each design still builds, so a wrong value cannot ship, and that
## loading the library lays out no track.

const FOLDER: String = "res://data/designs"


func _files() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(FOLDER):
		if f.ends_with(".json"):
			out.append(f)
	out.sort()
	return out


func _read(f: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER.path_join(f)))
	return (parsed as Dictionary) if parsed is Dictionary else {}


func test_loading_the_library_lays_out_no_track() -> void:
	var before: int = TrackDesign.plans_built
	var library: DefLibrary = DefLoader.new().load_all()
	assert_eq(TrackDesign.plans_built, before, "no design was laid out by the loader")
	assert_true(library.designs.size() >= 48, "the built-in designs are in the library")
	for id: Variant in library.designs.keys():
		assert_eq((library.designs[id] as TrackDesign).problem, "", "%s loads" % str(id))


func test_every_stored_measure_equals_a_fresh_measurement() -> void:
	var library: DefLibrary = DefLoader.new().load_all()
	var files: PackedStringArray = _files()
	assert_true(files.size() >= 48, "the design files are found")
	for f: String in files:
		var data: Dictionary = _read(f)
		data.erase("id")
		var fast: TrackDesign = TrackDesign.from_dict(data, library, true)
		var before: int = TrackDesign.plans_built
		var full: TrackDesign = TrackDesign.from_dict(data, library, false)
		assert_eq(TrackDesign.plans_built, before + 1, "%s is measured when it is not trusted" % f)
		assert_eq(full.problem, "", "%s builds: %s" % [f, full.problem])
		assert_eq(fast.problem, "", "%s reads" % f)
		assert_eq(fast.box, full.box, "%s box" % f)
		assert_eq(fast.low, full.low, "%s low" % f)
		assert_eq(fast.high, full.high, "%s high" % f)
		assert_eq(fast.flat_cost, full.flat_cost, "%s cost" % f)
		assert_eq(fast.trains, full.trains, "%s trains" % f)
		assert_eq(fast.cars, full.cars, "%s cars" % f)
		assert_eq(fast.speeds, full.speeds, "%s speeds" % f)
		assert_eq(fast.to_dict(), full.to_dict(), "%s is written the same" % f)
		assert_true(fast._families_due, "%s families wait until asked" % f)
		assert_eq(fast.families, full.families, "%s families" % f)


func test_a_file_without_measures_is_measured() -> void:
	var library: DefLibrary = DefLoader.new().load_all()
	var data: Dictionary = _read(_files()[0])
	data.erase("id")
	data.erase("box")
	var before: int = TrackDesign.plans_built
	var d: TrackDesign = TrackDesign.from_dict(data, library, true)
	assert_eq(TrackDesign.plans_built, before + 1, "a missing box means a full measurement")
	assert_eq(d.problem, "", "it still builds")
	assert_true(d.box.size.x > 0, "and has its box")
