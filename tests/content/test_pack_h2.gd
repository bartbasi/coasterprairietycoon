# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Second round of pack H: whirlwind_tower, double_blast and crossfire. Each
## builds, matches its definition, stays inside its footprint below 4 m, keeps
## its seats clear of every mesh through a whole run, keeps the clearance of
## its definition over the highest moving point and builds the same twice. The
## checks come from test_pack_h.gd, so both files judge the same way.

const T: GDScript = preload("res://tests/content/test_pack_h.gd")
const PACK: GDScript = preload("res://src/models/rides/pack_h.gd")
const TRI_MAX: int = 20000
const PART_MAX: int = 14
const TILE_M: float = 4.0


func _check(id: String) -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--ride=") and a != "--ride=" + id:
			return
	var style: ModelStyle = ModelStyle.new()
	var def: Dictionary = T.read_def(id)
	assert_false(def.is_empty(), id + ": no definition")
	var res: ModelResult = RideModels.build(id, {}, style)
	assert_not_null(res, id)
	if res == null or def.is_empty():
		return
	assert_eq(res.seats.size(), int(def.get("seats", -1)), id + ": seat count")
	assert_true(res.triangles <= TRI_MAX and res.triangles >= 6000, "%s: %d triangles" % [id, res.triangles])
	assert_true(res.parts.size() <= PART_MAX, "%s: %d parts" % [id, res.parts.size()])
	assert_true(PACK.build(id, {}, style).lights.size() <= 4, id + ": lights")
	for i: int in res.parts.size():
		assert_true(int(res.parts[i]["parent"]) < i, "%s: part %d parent order" % [id, i])
	res.gather_paint()
	assert_true(res.painted(), id + ": has paint slots")
	var again: ModelResult = RideModels.build(id, {}, style)
	assert_eq(T.mesh_hash(res), T.mesh_hash(again), id + ": same twice")
	var fp: Array = def.get("footprint", [1, 1])
	var run_s: float = float(def.get("duration_default", 60)) if str(def.get("mode", "")) == "timed" else 80.0
	var rep: Dictionary = T.analyze(res, run_s, float(fp[0]) * TILE_M * 0.5 + 0.3, float(fp[1]) * TILE_M * 0.5 + 0.3)
	assert_eq(int(rep["nan"]), 0, id + ": nan")
	for line: String in rep["seat_hits"]:
		fail("%s: %s" % [id, line])
	for line2: String in rep["outside"]:
		fail("%s: below 4 m outside the footprint: %s" % [id, line2])
	assert_true(float(rep["min_seat_y"]) > 0.3, "%s: a seat goes down to %.2f m" % [id, float(rep["min_seat_y"])])
	assert_true(float(rep["min_y"]) > 0.35, "%s: a moving part goes down to %.2f m" % [id, float(rep["min_y"])])
	var top: float = float(rep["max_y"])
	var clear: float = float(def.get("clearance", 0))
	assert_true(clear >= top - 0.01, "%s: clearance %s is under the highest moving point %.2f" % [id, str(clear), top])
	assert_true(clear <= ceilf(top) + 8.0, "%s: clearance %s is far over the highest moving point %.2f" % [id, str(clear), top])
	print("  %s: %d triangles, %d parts, highest moving point %.2f m" % [id, res.triangles, res.parts.size(), top])


func test_whirlwind_tower() -> void:
	_check("whirlwind_tower")


func test_double_blast() -> void:
	_check("double_blast")


func test_crossfire() -> void:
	_check("crossfire")
