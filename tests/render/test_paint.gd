# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Player colors (MeshKit.paint_from(), shaders/paint.gdshaderinc): an
## unpainted model is unchanged, slots and finishes survive the mesh, the
## materials carry PaintPalette, the paint code packs four slots, and
## the views hand the paint to the shader.

const SceneryViewScript = preload("res://src/render/scenery_view.gd")
const ModelCacheScript = preload("res://src/render/model_cache.gd")
const FINISHES: Array[float] = [ModelStyle.FINISH_MATTE, ModelStyle.FINISH_GLOSS, ModelStyle.FINISH_METAL, ModelStyle.FINISH_GLASS, ModelStyle.FINISH_GLOW]


func _box_kit(c: Color) -> MeshKit:
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-1, 0, -1), Vector3(1, 1, 1), c, 0.0)
	return kit


func test_an_unpainted_kit_builds_as_before() -> void:
	var kit: MeshKit = _box_kit(Color(0.8, 0.2, 0.1))
	var before: PackedColorArray = kit.cols.duplicate()
	var mesh: ArrayMesh = kit.build(false)
	assert_eq(kit.cols, before, "colors untouched")
	assert_false(mesh.has_meta("paint_lum"), "no paint data on the mesh")
	var arrays: Array = mesh.surface_get_arrays(0)
	assert_null(arrays[Mesh.ARRAY_TEX_UV2], "no extra vertex data")
	assert_eq(kit.paint_lum, Vector4.ZERO)


func test_slots_and_finishes_survive_the_mesh() -> void:
	# Vertex colors are stored at 8 bits a channel: every slot of every finish
	# must still read back as itself.
	var kit: MeshKit = MeshKit.new()
	var starts: PackedInt32Array = PackedInt32Array()
	for f: float in FINISHES:
		for slot: int in 4:
			var s: int = kit.size()
			starts.append(s)
			kit.block(Vector3(slot, 0, f * 10.0), Vector3(slot + 0.5, 0.5, f * 10.0 + 0.5), Color(0.5, 0.3, 0.2, f), 0.0)
			kit.paint_from(s, slot, Color(0.5, 0.3, 0.2), true)
	var mesh: ArrayMesh = kit.build(false)
	var cols: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var i: int = 0
	for f: float in FINISHES:
		for slot: int in 4:
			var a: float = cols[starts[i]].a
			assert_eq(MeshKit.slot_of(a), slot, "slot %d of finish %.1f" % [slot, f])
			assert_near(MeshKit.finish_of(a), f, 0.001, "finish kept")
			# The shader's own reading (bright_light.gdshaderinc finish_code).
			var code: int = clampi(floori((1.0 - a) * 5.0 + 0.5), 0, 4)
			assert_eq(code, clampi(floori((1.0 - f) * 5.0 + 0.5), 0, 4), "the shader reads the same finish")
			i += 1
	for f: float in FINISHES:
		assert_eq(MeshKit.slot_of(f), -1, "an unpainted finish has no slot")


func test_glow_parts_keep_their_light_unless_the_slot_is_a_light() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(0, 0, 0), Vector3(1, 1, 1), ModelStyle.glow(Color(1, 0.8, 0.3)), 0.0)
	kit.paint_from(0, 1, Color(1, 0.8, 0.3))
	assert_eq(MeshKit.slot_of(kit.cols[0].a), -1, "a lamp is not painted")
	kit.paint_from(0, 2, Color(1, 0.8, 0.3), true)
	assert_eq(MeshKit.slot_of(kit.cols[0].a), 2, "a light slot paints the lamp")
	assert_near(MeshKit.finish_of(kit.cols[0].a), ModelStyle.FINISH_GLOW, 0.001, "and it still glows")


func test_paint_color_finds_the_color_and_its_shades() -> void:
	var red: Color = Color(0.8, 0.1, 0.1)
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(0, 0, 0), Vector3(1, 1, 1), red, 0.0)
	kit.shade_base_from(0, 0.0, 1.0, 0.7)
	var other: int = kit.size()
	kit.block(Vector3(2, 0, 0), Vector3(3, 1, 1), Color(0.1, 0.1, 0.8), 0.0)
	var metal: int = kit.size()
	kit.block(Vector3(4, 0, 0), Vector3(5, 1, 1), ModelStyle.metal(red), 0.0)
	kit.paint_color(0, red)
	for i: int in other:
		assert_eq(MeshKit.slot_of(kit.cols[i].a), 0, "red and its darker foot")
	for i: int in range(other, kit.size()):
		assert_eq(MeshKit.slot_of(kit.cols[i].a), -1, "blue and red metal stay")
	assert_eq(metal > other, true)
	assert_near(kit.paint_lum[0], MeshKit.lum(red), 0.0001)


func test_the_first_own_color_of_a_slot_stays() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(0, 0, 0), Vector3(1, 1, 1), Color.WHITE, 0.0)
	kit.paint_from(0, 0, Color.WHITE)
	var s: int = kit.size()
	kit.block(Vector3(2, 0, 0), Vector3(3, 1, 1), Color(0.9, 0.85, 0.75), 0.0)
	kit.paint_from(s, 0, Color(0.9, 0.85, 0.75))
	assert_near(kit.paint_lum[0], 1.0, 0.0001, "white is the slot's own")
	var whole: MeshKit = MeshKit.new()
	whole.append_kit(kit)
	assert_eq(whole.paint_lum, kit.paint_lum, "carried by append_kit")


func test_the_materials_carry_paint_palette() -> void:
	for kind: String in ["solid", "ground", "foliage", "evergreen", "ghost_ok", "ghost_bad"]:
		var got: PackedVector3Array = ModelStyle.shared(kind).get_shader_parameter("paint_colors")
		assert_eq(got.size(), 24, kind)
		for i: int in mini(got.size(), PaintPalette.count()):
			var want: Color = PaintPalette.color_of(i).srgb_to_linear()
			assert_near(got[i].distance_to(Vector3(want.r, want.g, want.b)), 0.0, 0.0001, "%s color %d" % [kind, i])


func test_paint_codes_pack_four_slots() -> void:
	assert_eq(ModelStyle.paint_code(PackedInt32Array()), 0.0, "nothing")
	assert_eq(ModelStyle.paint_code(PaintPalette.default_paint()), 0.0, "own colors")
	assert_eq(ModelStyle.paint_code(PackedInt32Array([0, -1, -1, -1])), 2.0)
	var top: float = ModelStyle.paint_code(PackedInt32Array([23, 23, 23, 23]))
	assert_eq(top, float(1 + 24 * (1 + 25 + 625 + 15625)), "the largest code")
	assert_true(top < 16777216.0, "exact in a 32 bit float")
	# Decode as the shader does.
	var paint: PackedInt32Array = PackedInt32Array([5, -1, 17, 0])
	var c: int = int(ModelStyle.paint_code(paint)) - 1
	var p: int = 1
	for slot: int in 4:
		@warning_ignore("integer_division")
		assert_eq((c / p) % 25 - 1, paint[slot], "slot %d" % slot)
		p *= 25
	assert_eq(ModelStyle.paint_code(PackedInt32Array([99, -7, 3])), float(1 + 4 * 625), "bad values are own colors")


func test_bake_matches_the_shader_rule() -> void:
	var own: Color = Color(0.6, 0.1, 0.1)
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(0, 0, 0), Vector3(1, 1, 1), own, 0.0)
	kit.cols[0] = Color(own.r * 0.5, own.g * 0.5, own.b * 0.5, own.a)
	kit.paint_from(0, 1, own)
	kit.bake_paint_from(0, PackedInt32Array([-1, 10, -1, -1]), kit.paint_lum)
	var sky: Color = PaintPalette.color_of(10).srgb_to_linear()
	assert_near(kit.cols[1].b, sky.b, 0.001, "a lit face takes the color")
	assert_near(kit.cols[0].b, sky.b * 0.5, 0.001, "a darker face stays darker")
	assert_near(kit.cols[0].a, 1.0, 0.0001, "the finish comes back clean")


func test_a_model_result_gathers_its_slots() -> void:
	var kit: MeshKit = _box_kit(Color(0.2, 0.5, 0.2))
	kit.paint_from(0, 3, Color(0.2, 0.5, 0.2))
	var part: MeshKit = _box_kit(Color(0.9, 0.9, 0.2))
	part.paint_from(0, 1, Color(0.9, 0.9, 0.2))
	var m: ModelResult = ModelResult.new()
	m.mesh = kit.build(false)
	m.parts.append({"mesh": part.build(false)})
	assert_false(m.painted())
	m.gather_paint()
	assert_true(m.painted())
	assert_near(m.paint_lum[3], MeshKit.lum(Color(0.2, 0.5, 0.2)), 0.0001)
	assert_near(m.paint_lum[1], MeshKit.lum(Color(0.9, 0.9, 0.2)), 0.0001)
	assert_eq(m.paint_lum[0], 0.0)


func test_scenery_reads_paint_safely() -> void:
	assert_eq(SceneryViewScript.paint_code_of({}), 0.0)
	assert_eq(SceneryViewScript.paint_code_of({"paint": "red"}), 0.0)
	assert_eq(SceneryViewScript.paint_code_of({"paint": [-1, -1, -1, -1]}), 0.0)
	assert_eq(SceneryViewScript.paint_code_of({"paint": [2.0, -1, -1, -1]}), 4.0, "save numbers load as floats")
	assert_eq(SceneryViewScript.paint_code_of({"paint": ["x", 0]}), float(1 + 25), "junk is the own color")


func test_the_preview_paints_without_building_again() -> void:
	var cache: RefCounted = ModelCacheScript.new(ModelStyle.new())
	var kit: MeshKit = _box_kit(Color(0.8, 0.2, 0.1))
	kit.paint_from(0, 0, Color(0.8, 0.2, 0.1))
	var m: ModelResult = ModelResult.new()
	m.mesh = kit.build(false)
	cache.call("put", "zz_paint_probe|{}|(3.0, 3.0, 3.0)", m)
	var p: ModelPreview = ModelPreview.new()
	# A model no builder knows shows the box.
	assert_false(p.set_model("zz_no_such_model", {}))
	assert_false(p.paintable(), "the box has no slots")
	p.set_paint(PackedInt32Array([3, -1, -1, -1]))
	p.free()
	assert_true(m.painted(), "put() gathers the slots")


## The picture on the Look page turned black once a ride was painted, because
## its own material had no palette (2026-12-25).
func test_the_picture_material_knows_the_paint_colors_and_stays_in_the_day() -> void:
	var before: float = ModelStyle.night()
	ModelStyle.set_night(1.0)
	var m: ShaderMaterial = ModelStyle.picture()
	var colors: Variant = m.get_shader_parameter("paint_colors")
	assert_eq(colors, ModelStyle.paint_colors(), "the same palette as in the park")
	assert_eq(colors, ModelStyle.shared("solid").get_shader_parameter("paint_colors"))
	assert_near(float(m.get_shader_parameter("night")), 0.0, 0.001, "broad day at night")
	ModelStyle.set_night(before)
