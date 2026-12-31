# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The one-time hints a park has shown (Park.hints_told): changed only by the
## hint_told command, saved only when not empty, and read back with anything
## wrong dropped, never refusing the park.

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _park() -> Park:
	var p: Park = Park.new(_defs(), 4)
	p.scenario.start(p, _defs().scenario("clover_meadow_slice"))
	return p


func _text(d: Dictionary) -> String:
	return JSON.stringify(d, "", true, true)


## The park read back from its save text.
func _again(data: Dictionary) -> Park:
	var parsed: Variant = JSON.parse_string(_text(data))
	assert_true(parsed is Dictionary)
	var park: Park = SaveStore.park_from_dict(parsed, _defs())
	assert_not_null(park, SaveStore.last_error)
	return park


func test_the_command_tells_a_hint_once_for_nothing() -> void:
	var p: Park = _park()
	var cash: int = p.finance.cash
	var r: CommandResult = p.execute(ParkArea.hint_told("busy_park"))
	assert_true(r.ok, r.error)
	assert_eq(r.cost, 0)
	assert_eq(p.hints_told, PackedStringArray(["busy_park"]))
	assert_true(p.execute(ParkArea.hint_told("busy_park")).ok, "twice is fine")
	assert_eq(p.hints_told.size(), 1, "and still once")
	assert_eq(p.finance.cash, cash)


func test_an_unknown_hint_is_refused() -> void:
	var p: Park = _park()
	for bad: Variant in ["", "no_such_hint", "BUSY_PARK", 3, null]:
		var r: CommandResult = p.execute({"type": "hint_told", "id": bad})
		assert_false(r.ok)
		assert_eq(r.error, "bad_value")
	assert_eq(p.execute({"type": "hint_told"}).error, "bad_value")
	assert_true(p.hints_told.is_empty())


func test_a_told_hint_comes_back_after_a_load() -> void:
	var p: Park = _park()
	assert_true(p.execute(ParkArea.hint_told("busy_park")).ok)
	var data: Dictionary = SaveStore.park_to_dict(p)
	assert_eq(data["hints_told"], ["busy_park"])
	var again: Park = _again(data)
	if again == null:
		return
	assert_eq(again.hints_told, PackedStringArray(["busy_park"]))
	assert_eq(SaveStore.state_hash(again), SaveStore.state_hash(p))


func test_an_old_save_without_the_list_loads_and_saves_as_before() -> void:
	var p: Park = _park()
	var data: Dictionary = SaveStore.park_to_dict(p)
	assert_false(data.has("hints_told"), "not written while empty")
	var again: Park = _again(data)
	if again == null:
		return
	assert_true(again.hints_told.is_empty())
	assert_eq(_text(SaveStore.park_to_dict(again)), _text(data), "byte for byte as before")


func test_junk_in_the_list_is_dropped_and_the_park_still_loads() -> void:
	var p: Park = _park()
	var data: Dictionary = SaveStore.park_to_dict(p)
	data["hints_told"] = ["busy_park", "busy_park", "no_such_hint", 7, null, {"a": 1}, ["busy_park"]]
	var again: Park = _again(data)
	if again != null:
		assert_eq(again.hints_told, PackedStringArray(["busy_park"]), "known ids only, each once")
	for junk: Variant in ["busy_park", 12, {"busy_park": true}, null]:
		data["hints_told"] = junk
		again = _again(data)
		if again != null:
			assert_true(again.hints_told.is_empty(), "not a list: nothing told")
	var long: Array = []
	for i: int in 2000:
		long.append("busy_park")
	data["hints_told"] = long
	again = _again(data)
	if again != null:
		assert_true(again.hints_told.is_empty(), "a list past the far ceiling is dropped")
	var many: Array = []
	for i: int in 40:
		many.append("busy_park")
	data["hints_told"] = many
	again = _again(data)
	if again != null:
		assert_eq(again.hints_told.size(), 1)
		assert_true(again.hints_told.size() <= Park.MAX_HINTS)
