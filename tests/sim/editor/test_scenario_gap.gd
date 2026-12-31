# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A track with a gap in the scenario editor (UX 4.18): the stretch beyond the
## gap was built forward, so the scenario keeps it in its own "loose" list, in
## ride order, and a test play builds it back where it stood. Before, it went
## into "back" and came out mirrored.

const U_TURN: Array = ["curve_small_r", "curve_small_r"]
const STATION: Vector2i = Vector2i(10, 8)

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## A session as in test_scenario_editor.gd, with the plain loop of
## tests/track/test_track_gap.gd and pieces 6 to 10 cut out: 1 to 5 at the
## front and 11 to 15 a loose stretch. Returns [park, ride id].
func _gap_session() -> Array:
	var p: Park = ScenarioEditor.new_session(_defs(), 48, 48)
	assert_true(p.execute(ScenarioEditArea.land(Rect2i(4, 4, 40, 27), "owned")).ok, "land")
	assert_true(p.execute(ScenarioEditArea.gate(24, 30, 2)).ok, "gate")
	var tiles: Array = []
	for y: int in range(47, 30, -1):
		tiles.append([24, y, 12, -1])
	assert_true(p.execute(ScenarioEditArea.road(tiles)).ok, "road")
	assert_true(p.execute(ScenarioEditArea.arrival(24, 47)).ok, "arrival")
	var started: CommandResult = p.execute(TrackArea.track_start("looping_coaster", STATION.x, STATION.y, p.world.tile_low(STATION), 1, 3))
	assert_true(started.ok, started.error)
	if not started.ok:
		return [p, 0]
	var id: int = int(started.data["id"])
	var pieces: Array = []
	for i: int in 4:
		pieces.append("straight")
	pieces.append_array(U_TURN)
	for i: int in 7:
		pieces.append("straight")
	pieces.append_array(U_TURN)
	for piece: String in pieces:
		var built: CommandResult = p.execute(TrackArea.track_build(id, true, piece))
		assert_true(built.ok, "%s: %s" % [piece, built.error])
	var t: TrackRide = p.rides.ride(id).track
	assert_true(t.is_circuit_complete(), "closed")
	var cut: CommandResult = p.execute(TrackArea.track_cut(id, 6, 10))
	assert_true(cut.ok, cut.error)
	assert_eq([t.front_count, t.loose_count, t.back_count], [5, 5, 5])
	return [p, id]


## Each piece as [piece, tile in, dir in, z in], in segment order.
func _where(t: TrackRide) -> Array:
	var out: Array = []
	for s: TrackSegment in t.segments:
		out.append([s.piece, s.tile_in, s.dir_in, s.z_in])
	return out


func _coaster_entry(p: Park) -> Dictionary:
	var data: Dictionary = ScenarioEditor.to_scenario(p)
	var existing: Dictionary = SimRead.dict_at(data, "existing")
	var list: Array = SimRead.array_at(existing, "coasters", 100)
	assert_eq(list.size(), 1, "one coaster")
	return list[0] if list.size() == 1 and list[0] is Dictionary else {}


func test_the_loose_stretch_goes_in_its_own_list() -> void:
	var made: Array = _gap_session()
	if int(made[1]) == 0:
		return
	var e: Dictionary = _coaster_entry(made[0])
	assert_eq((e.get("pieces", []) as Array).size(), 5, "the front")
	assert_false(e.has("back"), "nothing built backward")
	assert_eq(e.get("loose", []), ["straight", "straight", "straight", "curve_small_r", "curve_small_r"], "in ride order")


func test_a_test_play_builds_the_gap_back_where_it_stood() -> void:
	var made: Array = _gap_session()
	if int(made[1]) == 0:
		return
	var session: Park = made[0]
	var want: Array = _where(session.rides.ride(int(made[1])).track)
	var played: Dictionary = ScenarioEditor.test_play(session)
	var p: Park = played["park"]
	assert_not_null(p, str(played["errors"]))
	if p == null:
		return
	var found: TrackRide = null
	for id: int in p.rides.ids:
		if p.rides.ride(id).track != null:
			found = p.rides.ride(id).track
	assert_not_null(found, str(played["errors"]))
	if found == null:
		return
	assert_eq([found.front_count, found.loose_count, found.back_count], [5, 5, 5], str(played["errors"]))
	assert_eq(_where(found), want, "every piece where it stood")
	for line: String in played["errors"]:
		assert_true(line.contains("not closed"), "only the open circuit is named: " + line)


func test_the_starting_park_checks_the_loose_list() -> void:
	var entry: Dictionary = {"def": "looping_coaster", "x": 10, "y": 8, "dir": 1, "pieces": [], "loose": "straight"}
	var out: PackedStringArray = StartingPark.problems({"coasters": [entry]})
	assert_eq(out.size(), 1, str(out))
	entry["loose"] = ["straight", 7]
	out = StartingPark.problems({"coasters": [entry]})
	assert_eq(out.size(), 1, str(out))
	if out.size() == 1:
		assert_true(out[0].contains("loose[1]"), out[0])
	entry["loose"] = ["straight"]
	assert_eq(StartingPark.problems({"coasters": [entry]}).size(), 0)
