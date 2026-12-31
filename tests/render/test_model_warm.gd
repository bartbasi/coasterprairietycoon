# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The models of a saved park build while its save is read (ModelWarm): they
## land in the session's shared store, where the park view's cache finds them,
## ride and stall models with their near merge. A failed load lets go of them.

const ModelCache = preload("res://src/render/model_cache.gd")
const ModelWarm = preload("res://src/render/model_warm.gd")
const RideView = preload("res://src/render/ride_view.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")

const EARLY: Array = [["ride", "spinning_cups", 2], ["ride", "looping_coaster", 5], ["stall", "burger_stall", 1], ["stall", "burger_stall", 7], ["scenery", "bush_round", 0], ["ride", "no_such_ride", 1], ["bad"], "bad"]


static var _lib: DefLibrary = null


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func before_each() -> void:
	# The crowd figures are made once a session; made here, so no test waits
	# for them.
	CrowdView.mesh_set_of(CrowdView.lean)
	ModelWarm.finish()
	ModelWarm.on = true
	ModelCache.clear_shared()


func after_each() -> void:
	ModelWarm.finish()
	ModelWarm.on = true
	ModelCache.clear_shared()
	# The ride pack thread the builds started ends with the test.
	Lazy.finish()


func _cache() -> ModelCache:
	return ModelCache.new(ModelStyle.new())


func _key(model_id: String, params: Dictionary) -> String:
	return _cache().key_of(model_id, params, Vector3.ZERO)


func _build_all() -> void:
	for i: int in 2000:
		if ModelWarm.pump(4, 20.0):
			return
	fail("the warm never ended")


func test_the_models_of_a_report_build_into_the_shared_store() -> void:
	var defs: DefLibrary = _defs()
	ModelWarm.start(EARLY, defs)
	assert_true(ModelWarm.busy())
	_build_all()
	assert_false(ModelWarm.busy())
	assert_true(ModelCache._warming.is_empty(), "nothing counts as building any more")
	var cups: RideDef = defs.ride("spinning_cups")
	var stall: StallDef = defs.stall("burger_stall")
	var bush: SceneryDef = defs.scenery_item("bush_round")
	var cache: ModelCache = _cache()
	assert_true(cache.has_model(_key(cups.model, RideView.params_of(cups, 2))), "the ride")
	assert_true(cache.has_model(_key(stall.model, stall.model_params)), "the stall, once")
	assert_true(cache.has_model(_key(bush.model, bush.model_params)), "the scenery")
	var cups_model: ModelResult = cache.get_model(cups.model, RideView.params_of(cups, 2), Vector3.ONE)
	assert_true(cups_model.has_meta("warm_merged"), "a ride brings its near merge")
	var bush_model: ModelResult = cache.get_model(bush.model, bush.model_params, Vector3.ONE)
	assert_false(bush_model.has_meta("warm_merged"), "scenery builds as the scenery view builds it")
	# A coaster and an unknown def build nothing, and nothing turned into a box.
	assert_true(cache.missing.is_empty())
	assert_eq(ModelCache._shared.size(), 3)


func test_a_failed_load_lets_go_of_its_models() -> void:
	var defs: DefLibrary = _defs()
	ModelWarm.start(EARLY, defs)
	_build_all()
	assert_eq(ModelCache._shared.size(), 3)
	ModelWarm.drop()
	assert_eq(ModelCache._shared.size(), 0, "the store is as it was")
	assert_false(ModelWarm.busy())


func test_a_drop_while_builds_run_keeps_nothing_they_make() -> void:
	ModelWarm.start(EARLY, _defs())
	ModelWarm.step(2)
	ModelWarm.drop()
	_build_all()
	assert_eq(ModelCache._shared.size(), 0)


func test_once_handed_over_a_drop_leaves_the_models_be() -> void:
	ModelWarm.start(EARLY, _defs())
	_build_all()
	ModelWarm.handed_over()
	ModelWarm.drop()
	assert_eq(ModelCache._shared.size(), 3)


func test_models_already_built_are_not_built_again() -> void:
	var defs: DefLibrary = _defs()
	var stall: StallDef = defs.stall("burger_stall")
	var cache: ModelCache = _cache()
	var before: ModelResult = cache.get_model(stall.model, stall.model_params, Vector3.ONE)
	ModelWarm.start([["stall", "burger_stall", 1]], defs)
	assert_false(ModelWarm.busy(), "nothing queued")
	ModelWarm.drop()
	assert_eq(_cache().get_model(stall.model, stall.model_params, Vector3.ONE), before, "and a drop keeps what it did not add")


func test_a_model_on_its_way_counts_as_building_and_is_not_built_twice() -> void:
	var defs: DefLibrary = _defs()
	var cups: RideDef = defs.ride("spinning_cups")
	var params: Dictionary = RideView.params_of(cups, 2)
	ModelWarm.start([["ride", "spinning_cups", 2]], defs)
	var cache: ModelCache = _cache()
	assert_true(cache.is_building(cups.model, params), "the ride view waits for it")
	assert_null(cache.request(cups.model, params, Vector3.ONE), "and request() starts no build of its own")
	assert_true(ModelCache._building.is_empty())
	_build_all()
	assert_false(cache.is_building(cups.model, params))
	assert_not_null(cache.request(cups.model, params, Vector3.ONE), "ready")


func test_finish_lets_go_of_what_it_did_not_build() -> void:
	var defs: DefLibrary = _defs()
	ModelWarm.start(EARLY, defs)
	ModelWarm.step(1)
	ModelWarm.finish()
	assert_false(ModelWarm.busy())
	assert_true(ModelCache._warming.is_empty(), "a view builds the rest as before")
	var stall: StallDef = defs.stall("burger_stall")
	assert_false(_cache().is_building(stall.model, stall.model_params))


func test_switched_off_nothing_builds() -> void:
	ModelWarm.on = false
	ModelWarm.start(EARLY, _defs())
	assert_false(ModelWarm.busy())
	assert_true(ModelWarm.step(4))
	assert_eq(ModelCache._shared.size(), 0)


func test_the_ride_view_takes_the_near_merge_once() -> void:
	var defs: DefLibrary = _defs()
	ModelWarm.start([["ride", "spinning_cups", 2]], defs)
	_build_all()
	var cups: RideDef = defs.ride("spinning_cups")
	var model: ModelResult = _cache().get_model(cups.model, RideView.params_of(cups, 2), Vector3.ONE)
	var view: RideView = RideView.new()
	view._take_warm(model, RideView.params_of(cups, 2))
	assert_false(model.has_meta("warm_merged"), "taken")
	view._drop_jobs()
	view.free()


func test_the_continue_parks_packs_load_first() -> void:
	Lazy.finish()
	ModelWarm.packs_first(["swinging_ship", "carousel", "no_such_model"])
	assert_eq(Lazy._first, [&"ride_ship", &"ride_carousel"] as Array[StringName])
	# The warm up asks for them before any other pack.
	if not Lazy.pack_ready(&"ride_ship"):
		assert_true(Lazy.warm_next_pack())
		assert_true(Lazy._pack_asked.has(&"ride_ship"), "the first one asked")
	for i: int in 5000:
		if Lazy.pack_ready(&"ride_ship"):
			break
		OS.delay_msec(1)
	assert_true(Lazy.pack_ready(&"ride_ship"), "and it loads")
	Lazy.put_first([] as Array[StringName])
