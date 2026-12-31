# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A save's meta file lists the models of its flat rides ("models"), so the
## front page can load their ride scripts before Continue. Optional: an older
## meta file without it still lists, and a bad list is cut to what is sound.

const SLOT: String = "test_meta_models"


func after_each() -> void:
	SaveStore.delete_park(SLOT)


func _entry() -> Dictionary:
	for e: Dictionary in SaveStore.list_parks():
		if str(e.get("slot", "")) == SLOT:
			return e
	return {}


func _park() -> Park:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, lib.scenarios.get("clover_meadow_slice"))
	return p


func _write_meta(meta: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join(SLOT + ".meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()


func test_the_meta_lists_the_flat_ride_models_once() -> void:
	var p: Park = _park()
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var want: Array[String] = []
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		if r != null and r.track == null and not want.has(r.def.model):
			want.append(r.def.model)
	assert_eq(_entry().get("models"), want)


func test_an_old_meta_without_the_list_still_lists() -> void:
	var p: Park = _park()
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(SLOT + ".meta.json")))
	meta.erase("models")
	_write_meta(meta)
	var e: Dictionary = _entry()
	assert_false(e.is_empty())
	assert_eq(e.get("models"), [] as Array[String])
	assert_not_null(SaveStore.load_park(SLOT, DefLoader.new().load_all()), "the park still loads")


func test_a_bad_list_keeps_only_plain_ids() -> void:
	var p: Park = _park()
	assert_eq(SaveStore.save_park(p, SLOT), "")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(SLOT + ".meta.json")))
	var many: Array = ["carousel", 5, "../x", "carousel", "a b", "x".repeat(65), {"k": 1}]
	for i: int in 100:
		many.append("m%d" % i)
	meta["models"] = many
	_write_meta(meta)
	var got: Array = _entry().get("models")
	assert_eq(got[0], "carousel")
	assert_eq(got.size(), SaveStore.META_MODELS_MAX)
	assert_false(got.has("../x"))
	assert_false(got.has("a b"))
	meta["models"] = "carousel"
	_write_meta(meta)
	assert_eq(_entry().get("models"), [] as Array[String])
