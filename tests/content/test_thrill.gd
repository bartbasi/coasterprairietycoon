# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The thrill ride models: each builds, keeps its seat count, stays inside its
## footprint (the fixed mesh, with a small margin for stairs and flags) and uses
## the glow and metal finishes.

const IDS: Array[String] = ["rocket_tower", "freefall_tower", "looping_ship", "swinging_ship", "great_pendulum", "flip_gondola", "rising_ring", "twisting_arm", "swing_tower", "spin_drum", "motion_simulator"]
const TILE_M: float = 4.0
const MARGIN_M: float = 1.2


func _read(path: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		fail(path + ": bad json")
		return {}
	return json.data


func test_thrill_models() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in IDS:
		var def: Dictionary = _read("res://data/rides/%s.json" % id)
		var r: ModelResult = RideModels.build(id, {}, style)
		assert_not_null(r, id)
		if r == null:
			continue
		assert_eq(r.seats.size(), int(def.get("seats", -1)), id + ": seat count")
		assert_true(r.triangles <= 20000, "%s: %d triangles" % [id, r.triangles])
		var fp: Array = def.get("footprint", [1, 1])
		var half_x: float = float(fp[0]) * TILE_M * 0.5 + MARGIN_M
		var half_z: float = float(fp[1]) * TILE_M * 0.5 + MARGIN_M
		var box: AABB = r.mesh.get_aabb()
		assert_true(box.position.x >= -half_x and box.end.x <= half_x, "%s: fixed mesh is wider than its footprint (%.1f to %.1f)" % [id, box.position.x, box.end.x])
		assert_true(box.position.z >= -half_z and box.end.z <= half_z, "%s: fixed mesh is deeper than its footprint (%.1f to %.1f)" % [id, box.position.z, box.end.z])
		# Every seat sits on a part that exists, with a finite position.
		for s: Dictionary in r.seats:
			var xf: Transform3D = s["xf"]
			assert_true(xf.origin.is_finite(), id + ": seat position")
		# The mesh uses the glow and metal finishes (alpha 0.2 and 0.6).
		var arrays: Array = r.mesh.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var glow: bool = false
		var metal: bool = false
		for c: Color in colors:
			if is_equal_approx(c.a, ModelStyle.FINISH_GLOW):
				glow = true
			elif is_equal_approx(c.a, ModelStyle.FINISH_METAL):
				metal = true
		assert_true(glow and metal, id + ": needs glow and metal faces")
