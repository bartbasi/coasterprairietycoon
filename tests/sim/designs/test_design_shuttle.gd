# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Shuttle designs (TrackRide.operation): an open track that runs out and
## back is a finished design, it survives saving, loading and placing, and a
## file that asks for a shuttle the type can not run, or a shuttle without a
## launch, is refused or falls back safely. An unfinished circuit is still
## refused.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## A type that only runs as a shuttle, and one that may run either way.
const ONLY: String = "shuttle_only_test"
const EITHER: String = "shuttle_either_test"
const SPIKE: Array = ["slope_0_1", "slope_1_2", "slope_2_2", "slope_2_2", "slope_2_2"]
const AT: Vector2i = Vector2i(30, 30)


func _copy_type(id: String, modes: Array) -> void:
	var lib: DefLibrary = Fx.library()
	var base: RideDef = lib.ride("launched_coaster")
	var d: RideDef = RideDef.new()
	for prop: Dictionary in base.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			d.set(str(prop["name"]), base.get(str(prop["name"])))
	d.id = id
	d.track = base.track.duplicate(true)
	d.track["modes"] = modes
	lib.rides[id] = d


func before_each() -> void:
	_copy_type(ONLY, ["shuttle"])
	_copy_type(EITHER, ["circuit", "shuttle"])


func after_each() -> void:
	Fx.library().rides.erase(ONLY)
	Fx.library().rides.erase(EITHER)


## The design file of a shuttle: four launch straights and spike A in front,
## two brakes and spike B behind.
func _file(type: String, launch: bool = true) -> Dictionary:
	var front: Array = []
	for k: int in 4:
		front.append("straight:launch" if launch else "straight")
	front.append_array(SPIKE)
	var back: Array = ["straight:brake:30", "straight:brake:30"]
	back.append_array(SPIKE)
	return {"format": 1, "name": "Twin Test", "ride": type, "station_length": 6, "front": front, "back": back,
		"trains": 1, "cars": 3}


func test_a_shuttle_design_reads_writes_and_places() -> void:
	var d: TrackDesign = TrackDesign.from_dict(_file(ONLY), Fx.library())
	assert_eq(d.problem, "", "an open shuttle track is a finished design")
	assert_eq(d.operation, "shuttle", "the type only runs so")
	var text: String = JSON.stringify(d.to_dict())
	assert_true(text.contains("\"operation\":\"shuttle\""), "written")
	var again: TrackDesign = TrackDesign.from_dict(JSON.parse_string(text), Fx.library())
	assert_eq(again.problem, "", "through JSON")
	assert_eq(again.operation, "shuttle")
	var p: Park = Fx.park(64, 0)
	var res: CommandResult = p.execute(DesignArea.design_place(again.to_dict(), AT.x, AT.y, 0, 0))
	assert_true(res.ok, "placed: %s %s" % [res.error, str(res.data.get("text", ""))])
	if res.ok:
		var r: Ride = p.rides.ride(int(res.data["id"]))
		assert_true(r.track.shuttle(), "runs as a shuttle")
		assert_true(r.track.shuttle_done, "finished")
		assert_true(r.track.is_circuit_complete(), "complete, so it can be tested")
		for inv: Dictionary in res.inverse:
			assert_true(p.execute(inv).ok)
		assert_eq(p.rides.ids.size(), 0, "one undo takes it all")
		assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_a_type_that_runs_either_way_needs_the_word() -> void:
	var asked: Dictionary = _file(EITHER)
	asked["operation"] = "shuttle"
	var d: TrackDesign = TrackDesign.from_dict(asked, Fx.library())
	assert_eq(d.problem, "")
	assert_eq(d.operation, "shuttle")
	var p: Park = Fx.park(64, 0)
	var res: CommandResult = p.execute(DesignArea.design_place(asked, AT.x, AT.y, 0, 0))
	assert_true(res.ok, "placed: %s" % res.error)
	if res.ok:
		assert_true(p.rides.ride(int(res.data["id"])).track.shuttle(), "switched to a shuttle before the pieces")
	var plain: TrackDesign = TrackDesign.from_dict(_file(EITHER), Fx.library())
	assert_ne(plain.problem, "", "without the word it is an unfinished circuit")


func test_hostile_files_are_refused_or_fall_back() -> void:
	# A shuttle on a type that can not run so: the word is dropped, and the
	# open track is then an unfinished circuit.
	var wrong: Dictionary = _file("launched_coaster")
	wrong["operation"] = "shuttle"
	var d: TrackDesign = TrackDesign.from_dict(wrong, Fx.library())
	assert_eq(d.operation, "")
	assert_ne(d.problem, "", "refused")
	for bad: Variant in [7, null, "x".repeat(5000), ["shuttle"], {"a": 1}, "circuit"]:
		var odd: Dictionary = _file(EITHER)
		odd["operation"] = bad
		var o: TrackDesign = TrackDesign.from_dict(odd, Fx.library())
		assert_eq(o.operation, "", "falls back for %s" % str(bad).left(16))
	# A type that only runs as a shuttle stays one, whatever the file says.
	var forced: Dictionary = _file(ONLY)
	forced["operation"] = "circuit"
	assert_eq(TrackDesign.from_dict(forced, Fx.library()).operation, "shuttle")
	# No launch: it can not run.
	var stuck: TrackDesign = TrackDesign.from_dict(_file(ONLY, false), Fx.library())
	assert_true(stuck.problem.contains("launch"), "refused for its launch: %s" % stuck.problem)
	var p: Park = Fx.park(64, 0)
	assert_eq(p.check(DesignArea.design_place(_file(ONLY, false), AT.x, AT.y, 0, 0)).error, "bad_design")


func test_an_unfinished_circuit_is_still_refused() -> void:
	var data: Dictionary = (Fx.library().designs["junior_coaster_meadow_hopper"] as TrackDesign).to_dict()
	var back: Array = data["back"]
	var front: Array = data["front"]
	if back.size() > 0:
		back.pop_back()
	else:
		front.pop_back()
	var d: TrackDesign = TrackDesign.from_dict(data, Fx.library())
	assert_eq(d.problem, "The track in this design is not finished.")
