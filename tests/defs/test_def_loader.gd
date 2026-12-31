# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## DefLoader: the real data loads clean, and bad files never crash it.

static var ROOT: String = SaveStore.settings_path().get_base_dir().path_join("test_def_loader")


func after_each() -> void:
	_remove_tree(ROOT)


func test_every_data_file_loads_without_errors() -> void:
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all()
	for line: String in loader.errors:
		fail(line)
	assert_true(lib.rides.size() > 0, "rides loaded")
	assert_true(lib.stalls.size() > 0, "stalls loaded")
	assert_true(lib.scenery.size() > 0, "scenery loaded")


## A hills recipe with more than ScenarioState reads, or a hill out of
## range, used to be skipped without a word and leave a flat map.
func test_a_map_recipe_that_would_be_skipped_is_an_error_line() -> void:
	var hills: Array = []
	for i: int in 300:
		hills.append({"x": 5, "y": 5, "r": 3, "h": 2})
	_write("scenarios/many.json", {"id": "many", "map_size": [48, 48], "map": {"hills": hills}})
	_write("scenarios/tall.json", {"id": "tall", "map_size": [48, 48], "map": {"hills": [{"x": 5, "y": 5, "r": 500, "h": 2}],
		"trees": [{"def": "tree_oak", "count": 9000}], "lakes": []}})
	var loader: DefLoader = DefLoader.new()
	loader.load_all(ROOT)
	var text: String = "\n".join(loader.errors)
	assert_true(text.contains("many.json: map hills has 300 entries but at most 256 are read"), text)
	assert_true(text.contains("tall.json: map hills[0]: r"), text)
	assert_true(text.contains("tall.json: map trees[0]: count"), text)
	assert_true(text.contains("tall.json: map has an unknown key lakes"), text)


func test_every_scenario_map_is_read_in_full() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var ids: Array = lib.scenarios.keys()
	ids.sort()
	assert_true(ids.size() >= 21, "all our scenarios")
	for id: String in ids:
		var def: ScenarioDef = lib.scenarios[id]
		for line: String in StartingPark.recipe_problems(def.map, def.map_size):
			fail("%s: %s" % [id, line])


func test_fields_are_typed_and_coasters_are_tracked() -> void:
	_write("rides/spinner.json", {"id": "spinner", "name": "Spinner", "footprint": [3, 2], "build_cost": 500000, "covered": true, "breakdowns": ["B1", "B2"], "model_params": {"arms": 4}})
	_write("coasters/zoom.json", {"id": "zoom", "name": "Zoom", "track": {"max_height": 30}})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_eq(loader.errors.size(), 0, "no errors: %s" % str(loader.errors))
	var ride: RideDef = lib.ride("spinner")
	assert_not_null(ride)
	assert_eq(ride.footprint, Vector2i(3, 2))
	assert_eq(typeof(ride.build_cost), TYPE_INT)
	assert_eq(ride.build_cost, 500000)
	assert_true(ride.covered)
	assert_eq(ride.breakdowns, PackedStringArray(["B1", "B2"]))
	assert_eq(ride.kind, "flat")
	assert_eq(lib.ride("zoom").kind, "tracked", "a file in coasters/ defaults to tracked")


func test_unknown_keys_and_bad_values_give_error_lines() -> void:
	_write("stalls/bad.json", {"id": "bad", "name": "Bad", "colour": "red", "build_cost": "lots", "hunger": 5000, "kind": "spaceship", "places": 2.5, "salty": 1})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	var stall: StallDef = lib.stall("bad")
	assert_not_null(stall, "the def still loads with defaults")
	assert_eq(stall.build_cost, 0)
	assert_eq(stall.hunger, 0)
	assert_eq(stall.kind, "food")
	assert_eq(stall.places, 1)
	assert_false(stall.salty)
	assert_eq(loader.errors.size(), 6, str(loader.errors))
	assert_true(" ".join(loader.errors).contains("unknown key colour"), "the unknown key is named")


func test_bad_files_never_crash() -> void:
	_write_text("rides/broken.json", "{\"id\": \"broken\", ")
	_write_text("rides/list.json", "[1, 2, 3]")
	_write("rides/noid.json", {"name": "No id"})
	_write("rides/badid.json", {"id": "Bad Id!"})
	_write("rides/a.json", {"id": "twin", "name": "First"})
	_write("rides/b.json", {"id": "twin", "name": "Second"})
	_write("scenarios/deep.json", {"id": "deep", "map": _deep(20)})
	_write("scenarios/size.json", {"id": "size", "map_size": [8, 500]})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_eq(lib.rides.size(), 1, "only the first twin loads")
	assert_eq(lib.ride("twin").name, "First")
	assert_eq(lib.scenario("deep").map, {}, "too deep data is refused")
	assert_eq(lib.scenario("size").map_size, Vector2i(48, 48))
	assert_eq(loader.errors.size(), 7, str(loader.errors))


func test_balance_files_merge_by_key() -> void:
	_write("balance/a.json", {"path_paved": 1300, "loan_rate": 600})
	_write("balance/b.json", {"path_paved": 9999, "wage": 50000})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_eq(lib.balance_int("path_paved", 0), 1300, "the first file wins")
	assert_eq(lib.balance_int("wage", 0), 50000)
	assert_eq(lib.balance_int("missing", 7), 7)
	assert_eq(loader.errors.size(), 1)


func test_scenario_lists_and_milestones() -> void:
	_write("scenarios/meadow.json", {"id": "meadow", "available": ["carousel", "bench"], "milestones": [{"kind": "guests", "target": 100}], "admission": "both", "start_month": 2})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	var s: ScenarioDef = lib.scenario("meadow")
	assert_eq(loader.errors.size(), 0, str(loader.errors))
	assert_eq(s.available, PackedStringArray(["carousel", "bench"]))
	assert_eq(s.milestones.size(), 1)
	assert_eq(s.admission, "both")


func test_bad_goals_and_starting_parks_are_refused() -> void:
	_write("scenarios/goal.json", {"id": "goal", "objective": {"kind": "park_value", "target": -5, "text": "Be rich."},
		"milestones": [{"kind": "rating", "target": 650}, {"kind": "staff", "target": 1, "role": "juggler"}]})
	_write("scenarios/park.json", {"id": "park", "objective": {"kind": "rescue", "rating": 600, "guests": 300, "months": 2, "deadline_months": 0},
		"existing": {"rides": [{"def": "carousel", "x": 4}], "litter": {"count": 5}},
		"map": {"owned": [[9, 9, 1, 1]], "paint": [{"paint": "sand", "area": [0, 0, 2, 2]}]}})
	_write("scenarios/many.json", {"id": "many", "milestones": [{"kind": "award", "target": 1}, {"kind": "award", "target": 1},
		{"kind": "award", "target": 1}, {"kind": "award", "target": 1}, {"kind": "award", "target": 1}, {"kind": "award", "target": 1}]})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	var all: String = "\n".join(loader.errors)
	assert_true(all.contains("goal.json: objective target must be a whole number from 1 to"), all)
	assert_true(all.contains("goal.json: milestones[1] role must be one of"), all)
	assert_true(all.contains("park.json: existing rides[0]: y is missing"), all)
	assert_true(all.contains("park.json: existing has problems; default kept"), all)
	assert_true(all.contains("park.json: map owned must be"), all)
	assert_true(all.contains("many.json: milestones has more than 5"), all)
	assert_eq(loader.errors.size(), 6, all)
	assert_eq(lib.scenario("goal").objective, {}, "a bad goal falls back to none")
	assert_eq(lib.scenario("goal").milestones.size(), 0, "one bad milestone drops the list")
	assert_eq(lib.scenario("park").existing, {}, "a bad starting park falls back to an empty one")
	assert_eq(str(lib.scenario("park").objective["kind"]), "rescue", "deadline 0 means no deadline")
	assert_eq(lib.scenario("many").milestones.size(), 0)


func test_vip_visits_are_checked() -> void:
	_write("scenarios/vip_ok.json", {"id": "vip_ok", "vip": {"months": [4, 16]}})
	_write("scenarios/vip_bad.json", {"id": "vip_bad", "vip": {"months": [0]}})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_eq(Array(VipVisit.set_months(lib.scenario("vip_ok"))), [4, 16])
	assert_eq(lib.scenario("vip_bad").vip, {}, "a bad list falls back to none")
	assert_eq(loader.errors.size(), 1, str(loader.errors))
	assert_true(loader.errors[0].contains("vip_bad.json: vip months must be whole numbers from 1 to 1200"), str(loader.errors))


func _deep(n: int) -> Dictionary:
	var d: Dictionary = {"leaf": 1}
	for i: int in n:
		d = {"next": d}
	return d


func _write(rel: String, data: Variant) -> void:
	_write_text(rel, JSON.stringify(data))


func _write_text(rel: String, text: String) -> void:
	var path: String = ROOT.path_join(rel)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)


func test_park_management_fields() -> void:
	_write("scenarios/full.json", {"id": "full", "climate": "warm_coast", "loan": 1000000, "max_loan": 2500000,
		"loan_rate": 600, "research": ["bumper_cars", "helix"], "live_rating": true})
	_write("scenarios/odd.json", {"id": "odd", "climate": "moon", "loan_rate": 90000})
	_write("stalls/cocoa.json", {"id": "cocoa", "kind": "drink", "weather": "hot", "research_tier": 2})
	_write("stalls/kiosk.json", {"id": "kiosk", "kind": "shop", "umbrella_price": 1200, "umbrella_stock_cost": 400, "weather": "warm"})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	var full: ScenarioDef = lib.scenario("full")
	assert_eq(full.climate, "warm_coast")
	assert_eq(full.loan, 1000000)
	assert_eq(full.max_loan, 2500000)
	assert_eq(full.loan_rate, 600)
	assert_eq(full.research, PackedStringArray(["bumper_cars", "helix"]))
	assert_true(full.live_rating)
	var odd: ScenarioDef = lib.scenario("odd")
	assert_eq(odd.climate, "", "a bad climate keeps the default")
	assert_eq(odd.loan_rate, 0)
	assert_eq(lib.stall("cocoa").weather, "hot")
	assert_eq(lib.stall("cocoa").research_tier, 2)
	assert_eq(lib.stall("kiosk").umbrella_price, 1200)
	assert_eq(lib.stall("kiosk").weather, "neutral")
	assert_eq(loader.errors.size(), 3, "climate, rate and weather: %s" % str(loader.errors))


func test_vandalism_switch() -> void:
	_write("scenarios/rough.json", {"id": "rough", "vandalism": true})
	_write("scenarios/calm.json", {"id": "calm"})
	_write("scenarios/odd.json", {"id": "odd", "vandalism": 1})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_true(lib.scenario("rough").vandalism)
	assert_false(lib.scenario("calm").vandalism, "off by default")
	assert_false(lib.scenario("odd").vandalism, "a number is not true or false")
	assert_eq(loader.errors.size(), 1, str(loader.errors))
