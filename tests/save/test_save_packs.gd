# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A background save makes the world and the history on its thread, from
## copies taken at once (World.pack, PathGraph.pack, ParkHistory.pack). The
## copies give what to_dict() writes, and nothing the park does after they
## are taken reaches them.

const BUSY: String = "res://tests/save/fixtures/format_5_busy.json"

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _busy() -> Park:
	var park: Park = SaveStore._load_file(ProjectSettings.globalize_path(BUSY), _defs())
	assert_not_null(park, SaveStore.last_error)
	return park


func _text(d: Dictionary) -> String:
	return JSON.stringify(d, "", true, true)


func test_the_copies_give_what_to_dict_writes() -> void:
	var park: Park = _busy()
	if park == null:
		return
	assert_true(park.world.paths.ids.size() > 0, "the park has paths")
	assert_true(park.world.scenery_ids.size() > 0, "and scenery")
	assert_true(park.history.day_count() > 0, "and history")
	var world: Dictionary = World.dict_from_pack(park.world.pack())
	assert_eq(_text(world), _text(park.world.to_dict()))
	assert_eq(_text(world["paths"]), _text(PathGraph.dict_from_pack(park.world.paths.pack())))
	assert_eq(_text(ParkHistory.dict_from_pack(park.history.pack())), _text(park.history.to_dict()))
	# The parts keep the save format: a park read back from them saves the same.
	var data: Dictionary = SaveStore.park_to_dict(park)
	var again: Park = SaveStore.park_from_dict(JSON.parse_string(_text(data)), _defs())
	assert_not_null(again, SaveStore.last_error)
	if again != null:
		assert_eq(_text(SaveStore.park_to_dict(again)), _text(data))


func test_later_changes_never_reach_the_copies() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var world_pack: Dictionary = park.world.pack()
	var history_pack: Dictionary = park.history.pack()
	var want_world: String = _text(park.world.to_dict())
	var want_history: String = _text(park.history.to_dict())
	var w: World = park.world
	w.corners[0] = w.corners[0] + 1
	w.paint[0] = (w.paint[0] + 1) % 4
	w.water[0] = w.water[0] + 1
	w.owned[0] = 1 - w.owned[0]
	var n: PathNode = w.paths.node(w.paths.ids[0])
	n.litter += 1
	n.items[0] = "changed"
	n.item_paid[0] += 1
	n.item_broken[0] = 1 - n.item_broken[0]
	n.style = "changed"
	var record: Dictionary = w.scenery[w.scenery_ids[0]]
	record["paid"] = int(record["paid"]) + 1
	record["text"] = "changed"
	park.history.end_day(park)
	assert_ne(_text(w.to_dict()), want_world, "the park did change")
	assert_ne(_text(park.history.to_dict()), want_history)
	assert_eq(_text(World.dict_from_pack(world_pack)), want_world)
	assert_eq(_text(ParkHistory.dict_from_pack(history_pack)), want_history)


func test_a_thread_makes_the_parts_while_the_park_runs() -> void:
	var park: Park = _busy()
	if park == null:
		return
	var hash_before: String = SaveStore.state_hash(park)
	var packs: Dictionary = SaveStore.packs_of(park)
	var want: String = _text(park.world.to_dict()) + _text(park.history.to_dict())
	assert_eq(SaveStore.state_hash(park), hash_before, "taking the copies changes nothing")
	var worker: Thread = Thread.new()
	assert_eq(worker.start(func() -> String:
		return _text(World.dict_from_pack(packs["world"])) + _text(ParkHistory.dict_from_pack(packs["history"]))), OK)
	for i: int in 60:
		park.tick()
	var got: String = worker.wait_to_finish()
	assert_eq(got, want)
