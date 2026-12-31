# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A scenario may name the research funding a new park starts with
## (DESIGN 15.1, "research_funding"). Only a new park reads it, never a load.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")

static var ROOT: String = SaveStore.settings_path().get_base_dir().path_join("test_research_funding")
## Read once for the file. Each test sets the scenario fields it uses.
static var _lib: DefLibrary
var _research: PackedStringArray = PackedStringArray()


func before_each() -> void:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	_research = _clover().research.duplicate()


func after_each() -> void:
	_clover().research_funding = ""
	_clover().research = _research
	_remove_tree(ROOT)


func _clover() -> ScenarioDef:
	return _lib.scenarios["clover_meadow_slice"]


func _park(funding: String) -> Park:
	_clover().research_funding = funding
	var p: Park = Park.new(_lib, 7)
	p.guests = Fakes.FakeGuests.new()
	p.scenario.start(p, _clover())
	return p


func test_each_named_level_starts_a_new_park() -> void:
	assert_true(_clover().research.size() > 0, "the park has things to research")
	assert_eq(_park("none").research.funding, Research.Funding.NONE)
	assert_eq(_park("low").research.funding, Research.Funding.LOW)
	assert_eq(_park("normal").research.funding, Research.Funding.NORMAL)
	assert_eq(_park("high").research.funding, Research.Funding.HIGH)


func test_a_named_level_holds_with_nothing_to_research() -> void:
	_clover().research = PackedStringArray()
	assert_eq(_park("normal").research.funding, Research.Funding.NORMAL)


func test_no_key_keeps_the_rule_of_today() -> void:
	assert_eq(_park("").research.funding, Research.Funding.LOW, "Low with something to research")
	_clover().research = PackedStringArray()
	assert_eq(_park("").research.funding, Research.Funding.NONE, "None with nothing to research")


func test_the_loader_reads_each_level_and_refuses_others() -> void:
	_write("scenarios/a_none.json", {"id": "a_none", "research_funding": "none"})
	_write("scenarios/b_high.json", {"id": "b_high", "research_funding": "high"})
	_write("scenarios/c_none_key.json", {"id": "c_none_key"})
	_write("scenarios/d_odd.json", {"id": "d_odd", "research_funding": "medium"})
	_write("scenarios/e_number.json", {"id": "e_number", "research_funding": 2})
	_write("scenarios/f_empty.json", {"id": "f_empty", "research_funding": ""})
	var loader: DefLoader = DefLoader.new()
	var lib: DefLibrary = loader.load_all(ROOT)
	assert_eq(lib.scenario("a_none").research_funding, "none")
	assert_eq(lib.scenario("b_high").research_funding, "high")
	assert_eq(lib.scenario("c_none_key").research_funding, "")
	assert_eq(lib.scenario("d_odd").research_funding, "", "a bad value keeps the default")
	assert_eq(lib.scenario("e_number").research_funding, "")
	assert_eq(lib.scenario("f_empty").research_funding, "")
	var text: String = "\n".join(loader.errors)
	assert_eq(loader.errors.size(), 3, text)
	assert_true(text.contains("d_odd.json") and text.contains("research_funding"), text)
	assert_true(text.contains("e_number.json"), text)
	assert_true(text.contains("f_empty.json"), text)
	for level: String in ["low", "normal"]:
		var def: ScenarioDef = ScenarioDef.new()
		assert_eq(loader._set_field(def, "scenario", "research_funding", TYPE_STRING, level), "")
		assert_eq(def.research_funding, level)


func test_the_real_data_has_no_bad_level() -> void:
	var ids: Array = _lib.scenarios.keys()
	ids.sort()
	for id: Variant in ids:
		var level: String = (_lib.scenarios[id] as ScenarioDef).research_funding
		assert_true(level == "" or Research.FUNDING_IDS.has(level), "%s: %s" % [str(id), level])


func test_a_saved_park_keeps_the_players_choice() -> void:
	var p: Park = _park("none")
	assert_eq(p.research.funding, Research.Funding.NONE)
	var done: CommandResult = p.execute(ParkArea.set_research(Research.Funding.HIGH))
	assert_true(done.ok, done.error)
	assert_eq(p.research.funding, Research.Funding.HIGH)
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	# The scenario now names another level: a load must not read it.
	_clover().research_funding = "low"
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), _lib)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(q.research.funding, Research.Funding.HIGH)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	# And a park saved at None stays at None.
	var r: Park = _park("high")
	r.execute(ParkArea.set_research(Research.Funding.NONE))
	text = JSON.stringify(SaveStore.park_to_dict(r), "", true, true)
	var s: Park = SaveStore.park_from_dict(JSON.parse_string(text), _lib)
	assert_not_null(s, SaveStore.last_error)
	assert_eq(s.research.funding, Research.Funding.NONE)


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
