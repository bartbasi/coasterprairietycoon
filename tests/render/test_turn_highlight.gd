# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The day highlight in shaders/bright_light.gdshaderinc, worked out here the
## same way: from no camera turn does a level gloss, metal or glass face light
## up whole, a ball keeps its full highlight at every turn, and the shallow
## dish of the black hole ride stays well under full at the turn that tilts
## the highlight toward it.

## Shininess per finish, as in light().
const FINISHES: Dictionary = {
	"gloss": 48.0,
	"metal": 26.0,
	"glass": 160.0,
}


func _hv_top() -> float:
	var text: String = FileAccess.get_file_as_string("res://shaders/bright_light.gdshaderinc")
	var at: int = text.find("const float HV_TOP = ")
	assert_true(at >= 0, "the light names HV_TOP")
	var line: String = text.substr(at, text.find(";", at) - at)
	return float(line.get_slice("=", 1).strip_edges())


func _half(turn: int, top: float) -> Vector3:
	var e: float = deg_to_rad(ModelStyle.SUN_ELEVATION)
	var a: float = deg_to_rad(ModelStyle.SUN_AZIMUTH)
	var sun: Vector3 = Vector3(cos(e) * sin(a), sin(e), cos(e) * cos(a))
	var p: float = deg_to_rad(CameraRig.PITCH_DEG)
	var y: float = deg_to_rad(CameraRig.YAW_DEG + 90.0 * float(turn))
	var back: Vector3 = Vector3(cos(p) * sin(y), sin(p), cos(p) * cos(y))
	var h: Vector3 = (sun + back).normalized()
	if h.y > top:
		var flat: Vector3 = Vector3(h.x, 0.0, h.z).normalized()
		h = flat * sqrt(1.0 - top * top) + Vector3.UP * top
	return h


func _strength(n: Vector3, h: Vector3, shin: float) -> float:
	return smoothstep(0.08, 0.6, pow(clampf(n.normalized().dot(h), 0.0, 1.0), shin))


func test_no_level_face_lights_up_whole_at_any_turn() -> void:
	var top: float = _hv_top()
	assert_true(top > 0.79 and top < 0.9, "HV_TOP sits above the other turns and under the level face")
	for turn: int in 4:
		var h: Vector3 = _half(turn, top)
		for fin: String in FINISHES:
			var s: float = _strength(Vector3.UP, h, float(FINISHES[fin]))
			assert_true(s < 0.02, "turn %d %s: level face %.2f" % [turn, fin, s])


func test_a_ball_keeps_its_highlight_at_every_turn() -> void:
	var top: float = _hv_top()
	for turn: int in 4:
		var h: Vector3 = _half(turn, top)
		# The ball's normal that faces the half vector gets the full highlight.
		assert_near(_strength(h, h, 48.0), 1.0, 0.001, "turn %d" % turn)
		assert_true(h.y > 0.6, "turn %d: the highlight still sits on top" % turn)


func test_the_black_hole_dish_stays_under_full_at_turn_three() -> void:
	var top: float = _hv_top()
	# Two of the dish's faces at rest, as the shine scan found them.
	var dish: Array[Vector3] = [Vector3(0.01, 0.92, 0.39), Vector3(-0.02, 0.92, 0.38)]
	for r: int in 4:
		var h: Vector3 = _half(3, top).rotated(Vector3.UP, -float(r) * PI * 0.5)
		for n: Vector3 in dish:
			assert_true(_strength(n, h, 48.0) < 0.6, "rot %d normal %s" % [r, n])
