# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The neon finish (ModelStyle.FINISH_NEON): it survives 8 bit vertex colors,
## reads apart from moving water and glow, is never painted, and the solid
## material has its own branch for it.


func _round8(a: float) -> float:
	return float(roundi(a * 255.0)) / 255.0


func test_neon_reads_as_neon_after_eight_bits() -> void:
	var a: float = _round8(ModelStyle.FINISH_NEON)
	assert_near(MeshKit.finish_of(a), ModelStyle.FINISH_NEON, 0.0001, "neon stays neon")
	assert_eq(MeshKit.slot_of(a), -1, "neon has no paint slot")
	assert_near(MeshKit.finish_of(0.0), ModelStyle.FINISH_FLOW, 0.0001, "moving water stays water")
	assert_true(a >= 0.03 and a < 0.1, "neon sits in the shader's neon window")
	# The lowest painted glow (slot 3) stays out of the neon window.
	var glow3: float = _round8(ModelStyle.FINISH_GLOW - MeshKit.PAINT_STEP * 4.0)
	assert_true(glow3 >= 0.1, "painted glow is not read as neon")
	assert_near(MeshKit.finish_of(glow3), ModelStyle.FINISH_GLOW, 0.0001, "painted glow stays glow")


func test_neon_is_never_painted() -> void:
	var kit: MeshKit = MeshKit.new()
	var red: Color = Color(0.9, 0.1, 0.2)
	kit.block(Vector3.ZERO, Vector3.ONE, ModelStyle.neon(red), 0.0)
	kit.paint_from(0, 0, red, true)
	kit.paint_color(1, ModelStyle.neon(red), true)
	for c: Color in kit.cols:
		assert_near(c.a, ModelStyle.FINISH_NEON, 0.0001, "the neon alpha is kept")


func test_the_solid_material_has_a_neon_branch() -> void:
	var light: String = FileAccess.get_file_as_string("res://shaders/bright_light.gdshaderinc")
	var solid: String = FileAccess.get_file_as_string("res://shaders/solid.gdshaderinc")
	assert_true(light.contains("const int FINISH_NEON_CODE = 5;"), "the light names the neon code")
	assert_true(solid.contains("COLOR.a < 0.03"), "moving water is alpha 0 only")
	assert_true(solid.contains("f == FINISH_NEON_CODE"), "the solid material draws neon")
