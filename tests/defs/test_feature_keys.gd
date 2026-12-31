# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The loader keys of FEATURES wave 1 and 2: "extras" on rides (F4),
## "recipes" on stalls (F9), "train_styles" on ride types (F21), and the
## scenery role "mister" (F10), which stands only on queue tiles.

const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")

static var ROOT: String = SaveStore.settings_path().get_base_dir().path_join("test_feature_keys")


func after_each() -> void:
	_remove_tree(ROOT)


func test_good_lists_load() -> void:
	_write("rides/spinner.json", {"id": "spinner", "name": "Spinner", "extras": ["lights", "seats"]})
	_write("coasters/zoom.json", {"id": "zoom", "name": "Zoom", "train_styles": ["classic", "streamlined", "themed_front"]})
	_write("stalls/fries.json", {"id": "fries", "name": "Fries", "recipes": ["standard", "salty"]})
	_write("scenery/mist.json", {"id": "mist", "name": "Mist", "kind": "path_item", "role": "mister"})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_eq(loader.errors.size(), 0, str(loader.errors))
	assert_eq(lib.ride("spinner").extras, PackedStringArray(["lights", "seats"]))
	assert_eq(lib.ride("zoom").train_styles, PackedStringArray(["classic", "streamlined", "themed_front"]))
	assert_eq(lib.stall("fries").recipes, PackedStringArray(["standard", "salty"]))
	assert_eq(lib.scenery_item("mist").role, "mister")


func test_bad_lists_are_error_lines() -> void:
	_write("rides/a.json", {"id": "a", "name": "A", "extras": ["lasers"]})
	_write("rides/b.json", {"id": "b", "name": "B", "extras": ["lights", "lights"]})
	_write("coasters/c.json", {"id": "c", "name": "C", "train_styles": ["Bad Style"]})
	_write("coasters/d.json", {"id": "d", "name": "D", "train_styles": ["a", "b", "c", "d", "e", "f", "g", "h", "i"]})
	_write("stalls/e.json", {"id": "e", "name": "E", "recipes": ["spicy"]})
	_write("stalls/f.json", {"id": "f", "name": "F", "recipes": "salty"})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_eq(loader.errors.size(), 6, str(loader.errors))
	assert_true(lib.ride("a").extras.is_empty())
	assert_true(lib.ride("b").extras.is_empty())
	assert_true(lib.ride("c").train_styles.is_empty())
	assert_true(lib.ride("d").train_styles.is_empty())
	assert_true(lib.stall("e").recipes.is_empty())
	assert_true(lib.stall("f").recipes.is_empty())


func test_the_data_keys() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	assert_eq(lib.ride("carousel").extras, PackedStringArray(["lights", "effects", "seats"]))
	assert_true(lib.stall("fries_stall").recipes.has("salty"))
	assert_true(lib.stall("fries_stall").recipes.has("standard"))
	var mister: SceneryDef = lib.scenery_item("queue_mister")
	assert_not_null(mister)
	assert_eq(mister.role, "mister")
	assert_eq(mister.build_cost, 35000, "FEATURES F10: $350")
	for id: String in lib.rides:
		if not lib.rides[id].extras.is_empty():
			assert_eq(lib.rides[id].kind, "flat", "%s: extras are for flat rides" % id)


func test_a_mister_stands_only_on_a_queue() -> void:
	var p: Park = F.park()
	p.defs.scenery["queue_mister"] = F._item("queue_mister", "Mister", "path_item", "mister", 35000, 0, 3)
	p.execute(WorldArea.path_place(F.stroke(F.row(2, 2, 3)), PathNode.KIND_PATH, "paved"))
	p.execute(WorldArea.path_place(F.stroke(F.row(4, 2, 3)), PathNode.KIND_QUEUE, "paved"))
	var path: PathNode = F.node_at(p, Vector2i(2, 2))
	var queue: PathNode = F.node_at(p, Vector2i(2, 4))
	assert_eq(p.check(WorldArea.item_place(path.id, 0, "queue_mister")).error, "needs_queue")
	var r: CommandResult = p.execute(WorldArea.item_place(queue.id, 0, "queue_mister"))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 35000)


func _write(rel: String, data: Variant) -> void:
	var path: String = ROOT.path_join(rel)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)
