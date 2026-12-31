# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The render probe's parts (shader variants, cases) and the ground noise
## texture of 2026-12-26.

const ProbeShaders = preload("res://src/render/probe_shaders.gd")
const ProbeCases = preload("res://src/render/probe_cases.gd")
const RenderProbe = preload("res://src/render/render_probe.gd")


func test_every_shader_variant_can_be_made_from_the_text() -> void:
	var names: Array[String] = ProbeShaders.CANDIDATES.duplicate()
	names.append("old noise")
	for name: String in names:
		var code: String = ProbeShaders.code(name)
		assert_true(code.begins_with("shader_type spatial;"), "%s is made" % name)
	assert_eq(ProbeShaders.code("no such variant"), "")


func test_each_variant_leaves_out_its_suspect() -> void:
	assert_true(ProbeShaders.code("copy").contains("#include \"res://shaders/bright_light.gdshaderinc\""))
	assert_false(ProbeShaders.code("no light").contains("void light()"), "no light() left")
	assert_true(ProbeShaders.code("no light").contains("float finish_roughness("), "the rest of the light include stays")
	assert_false(ProbeShaders.code("no ground").contains(ProbeShaders.GROUND_START), "no ground detail")
	assert_true(ProbeShaders.code("no ground").contains("void fragment()"))
	assert_false(ProbeShaders.code("no instance uniforms").contains("instance uniform"))
	var old: String = ProbeShaders.code("old noise")
	assert_false(old.contains("textureLod(noise_map"), "old noise reads no texture")
	assert_true(old.contains("hash12(i + vec2(1.0, 1.0))"))
	assert_true(ProbeShaders.code("flat noise").contains("return vec4(0.5);"), "the four noises in one are flat too")


func test_the_noise_texture_holds_the_shader_hash_in_red() -> void:
	var tex: ImageTexture = ModelStyle.noise_texture()
	assert_eq(tex.get_size(), Vector2(128.0, 128.0))
	var img: Image = tex.get_image()
	for p: Vector2i in [Vector2i(0, 0), Vector2i(5, 7), Vector2i(127, 3), Vector2i(64, 127)]:
		assert_near(img.get_pixel(p.x, p.y).r, ModelStyle.hash12(float(p.x), float(p.y)), 0.003, "red at %s" % p)
	assert_true(ModelStyle.noise_texture() == tex, "made once")
	assert_true(ModelStyle.shared("ground").get_shader_parameter("noise_map") == tex, "the ground reads it")


func test_cases_put_back_what_they_found() -> void:
	var view: ParkView = ParkView.new()
	var m: ShaderMaterial = ModelStyle.shared("ground")
	var detail: Variant = m.get_shader_parameter("detail")
	var shader: Shader = m.shader
	assert_true(ProbeCases.apply(view, "terrain plain", true))
	assert_eq(float(m.get_shader_parameter("detail")), 0.0)
	ProbeCases.apply(view, "terrain plain", false)
	assert_eq(m.get_shader_parameter("detail"), detail)
	assert_true(ProbeCases.apply(view, "ground shader old noise", true))
	assert_ne(m.shader, shader)
	ProbeCases.apply(view, "ground shader old noise", false)
	assert_eq(m.shader, shader)
	assert_false(ProbeCases.apply(view, "no such case", true))
	assert_false(ProbeCases.apply(null, "terrain plain", true))
	view.free()


func test_the_probe_names_compile_sources() -> void:
	assert_eq(RenderProbe._sources([1, 2, 3], [3, 2, 4]), "surface +2, specialization +1")
	assert_eq(RenderProbe._sources([1, 2, 3], [1, 2, 3]), "no pipelines")
	for case: String in RenderProbe.CASES:
		assert_true(ProbeCases.NAMES.has(case) or case.begins_with("ground shader "), "%s is a known case" % case)


func test_the_new_cases_put_back_what_they_found() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 3)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	var view: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	var solid: Shader = ModelStyle.shared("solid").shader
	assert_true(ProbeCases.apply(view, "models no ground", true))
	assert_ne(ModelStyle.shared("solid").shader, solid)
	ProbeCases.apply(view, "models no ground", false)
	assert_eq(ModelStyle.shared("solid").shader, solid)
	var m: ShaderMaterial = ModelStyle.shared("ground")
	var was: Variant = m.get_shader_parameter("mask_on")
	assert_true(ProbeCases.apply(view, "ground param mask on 0", true))
	assert_eq(float(m.get_shader_parameter("mask_on")), 0.0)
	ProbeCases.apply(view, "ground param mask on 0", false)
	assert_eq(m.get_shader_parameter("mask_on"), was)
	var meshes: Array[Mesh] = []
	for n: Node in view.crowd.find_children("*", "MultiMeshInstance3D", true, false):
		meshes.append((n as MultiMeshInstance3D).multimesh.mesh)
	for c: String in ["crowd far", "rides tiny", "rides cast none"]:
		assert_true(ProbeCases.apply(view, c, true), c)
		ProbeCases.apply(view, c, false)
	var after: Array[Mesh] = []
	for n: Node in view.crowd.find_children("*", "MultiMeshInstance3D", true, false):
		after.append((n as MultiMeshInstance3D).multimesh.mesh)
	assert_eq(after, meshes, "the crowd's meshes are back")
	assert_true(ProbeCases._held.is_empty(), "nothing left held")
	view.free()
	Lazy.finish()
