# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The mesh kit, the style palette and the model registry fallback.


func test_sharp_box_makes_twelve_outward_triangles() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-1, 0, -1), Vector3(1, 2, 1), Color.WHITE, 0.0)
	assert_eq(kit.tri_count(), 12)
	_assert_outward(kit)


func test_default_box_is_bevelled_and_faces_out() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-1, 0, -1), Vector3(1, 2, 1), Color.WHITE)
	assert_eq(kit.tri_count(), 44)
	_assert_outward(kit)
	# Every vertex stays inside the box.
	for v: Vector3 in kit.verts:
		assert_true(absf(v.x) <= 1.0001 and v.y >= -0.0001 and v.y <= 2.0001 and absf(v.z) <= 1.0001)
	# A tiny part stays a plain box.
	var small: MeshKit = MeshKit.new()
	small.block(Vector3.ZERO, Vector3(0.03, 0.03, 0.03), Color.WHITE)
	assert_eq(small.tri_count(), 12)


func _assert_outward(kit: MeshKit) -> void:
	# Godot's front face is clockwise seen from outside: the cross product of
	# (b - a) and (c - a) points inward, against the stored normal.
	var i: int = 0
	while i < kit.verts.size():
		var face: Vector3 = (kit.verts[i + 1] - kit.verts[i]).cross(kit.verts[i + 2] - kit.verts[i])
		assert_true(face.dot(kit.norms[i]) < 0.0, "triangle %d faces the wrong way" % (i / 3))
		i += 3


func test_build_keeps_the_finish_in_vertex_alpha() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(Vector3.ZERO, Vector3(0, 2, 0), 0.5, 0.5, 6, ModelStyle.metal(Color.RED))
	var mesh: ArrayMesh = kit.build()
	assert_eq(mesh.get_surface_count(), 1)
	var arrays: Array = mesh.surface_get_arrays(0)
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	assert_near(cols[0].a, ModelStyle.FINISH_METAL, 0.01)
	# The *_from helpers keep the finish too.
	kit.tint_from(0, Color(0.5, 0.5, 0.5))
	kit.shade_base_from(0, 0.0, 1.0, 0.6)
	kit.grade_from(0, 0.0, 2.0, ModelStyle.gloss(Color.RED), ModelStyle.gloss(Color.BLUE))
	for c: Color in kit.cols:
		assert_near(c.a, ModelStyle.FINISH_GLOSS, 0.001)
	var other: MeshKit = MeshKit.new()
	other.append_kit(kit, Transform3D(Basis.IDENTITY, Vector3(1, 0, 0)))
	assert_near(other.cols[0].a, ModelStyle.FINISH_GLOSS, 0.001)


func test_new_shape_helpers_make_triangles() -> void:
	var c: Color = ModelStyle.gloss(Color.RED)
	var xf: Transform3D = Transform3D.IDENTITY
	var makers: Dictionary[String, Callable] = {
		"dome": func(k: MeshKit) -> void: k.dome(Vector3.ZERO, 1.0, c),
		"torus": func(k: MeshKit) -> void: k.torus(xf, 1.0, 0.3, c),
		"capsule": func(k: MeshKit) -> void: k.capsule(Vector3.ZERO, Vector3(0, 2, 0), 0.4, c),
		"star": func(k: MeshKit) -> void: k.star(xf, 1.0, 0.1, c),
		"heart": func(k: MeshKit) -> void: k.heart(xf, 1.0, 0.1, c),
		"awning": func(k: MeshKit) -> void: k.awning(xf, 3.0, 1.0, 0.5, 6, c, Color.WHITE),
		"bunting": func(k: MeshKit) -> void: k.bunting(Vector3.ZERO, Vector3(4, 0, 0), 0.4, 6, PackedColorArray([Color.RED, Color.BLUE])),
		"bulbs": func(k: MeshKit) -> void: k.bulb_string(PackedVector3Array([Vector3.ZERO, Vector3(3, 0, 0)]), 0.5, PackedColorArray([Color.YELLOW])),
		"railing": func(k: MeshKit) -> void: k.railing(Vector3.ZERO, Vector3(4, 0, 0), 1.0, Color.WHITE, Color.RED),
		"stairs": func(k: MeshKit) -> void: k.stairs(xf, 1.0, 1.0, 2.0, 5, Color.WHITE),
		"sign": func(k: MeshKit) -> void: k.sign_board(xf, Vector2(2, 1), 0.1, Color.WHITE, Color.RED),
		"window": func(k: MeshKit) -> void: k.window(xf, Vector2(1, 1), Color.WHITE, Color.BLUE),
		"arch": func(k: MeshKit) -> void: k.arch(xf, 3.0, 4.0, 0.4, 0.4, c),
	}
	for key: String in makers:
		var kit: MeshKit = MeshKit.new()
		makers[key].call(kit)
		assert_true(kit.tri_count() > 4, "%s made no triangles" % key)
	for icon: String in MeshKit.PICTOGRAMS:
		var kit: MeshKit = MeshKit.new()
		kit.pictogram(xf, 0.5, Color.WHITE, Color.RED, icon)
		assert_true(kit.tri_count() > 20, "pictogram %s is empty" % icon)
	# Bulbs glow.
	var bulbs: MeshKit = MeshKit.new()
	bulbs.bulb_string(PackedVector3Array([Vector3.ZERO, Vector3(3, 0, 0)]), 0.5, PackedColorArray([Color.YELLOW]))
	var glowing: int = 0
	for col: Color in bulbs.cols:
		if absf(col.a - ModelStyle.FINISH_GLOW) < 0.01:
			glowing += 1
	assert_true(glowing > 0)


func test_star_walls_face_out() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.extrude(MeshKit.star_outline(1.0, 0.4), 0.0, 1.0, Color.WHITE, Transform3D.IDENTITY, false)
	var i: int = 0
	while i < kit.verts.size():
		var mid: Vector3 = (kit.verts[i] + kit.verts[i + 1] + kit.verts[i + 2]) / 3.0
		var n: Vector3 = kit.norms[i]
		# Walls near the star tips must face away from the middle.
		if Vector2(mid.x, mid.z).length() > 0.75:
			assert_true(Vector2(n.x, n.z).dot(Vector2(mid.x, mid.z)) > 0.0)
		i += 3


func test_empty_kit_builds_an_empty_mesh() -> void:
	var kit: MeshKit = MeshKit.new()
	assert_eq(kit.build().get_surface_count(), 0)


func test_extrude_closes_its_caps() -> void:
	var kit: MeshKit = MeshKit.new()
	var square: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	kit.extrude(square, 0.0, 1.0, Color.WHITE)
	assert_eq(kit.tri_count(), 12)


func test_style_colors_are_linear_and_known() -> void:
	var style: ModelStyle = ModelStyle.new()
	var cream: Color = style.color("cream")
	assert_near(cream.r, Color("#FFF6E5").srgb_to_linear().r, 0.0001)
	assert_near(style.color("grass").g, Color("#62BA4A").srgb_to_linear().g, 0.0001)
	assert_eq(style.color("rail"), style.color("red"))
	for key: String in ModelStyle.ROLES:
		assert_true(ModelStyle.BASE.has(ModelStyle.ROLES[key]), "role %s points nowhere" % key)
	assert_eq(style.color_list("shirts").size(), 8)


func test_shared_materials_are_shared() -> void:
	var a: ModelStyle = ModelStyle.new()
	var b: ModelStyle = ModelStyle.new()
	assert_true(a.material() == b.material())
	# No ink outline pass in this direction.
	assert_null((a.material() as ShaderMaterial).next_pass)
	assert_null((a.material_plain() as ShaderMaterial).next_pass)


func test_finishes_have_their_codes() -> void:
	assert_near(ModelStyle.matte(Color.RED).a, 1.0, 0.0001)
	assert_near(ModelStyle.gloss(Color.RED).a, 0.8, 0.0001)
	assert_near(ModelStyle.metal(Color.RED).a, 0.6, 0.0001)
	assert_near(ModelStyle.glass(Color.RED).a, 0.4, 0.0001)
	assert_near(ModelStyle.glow(Color.RED).a, 0.2, 0.0001)
	for key: String in ["coral", "sun", "gold", "mint", "sky", "royal", "violet", "magenta", "pink", "white", "warm_white", "navy", "leaf_a", "leaf_d", "blossom_a", "blossom_c", "paving", "queue", "foam"]:
		assert_true(ModelStyle.BASE.has(key), "palette has no %s" % key)


func test_unknown_model_gives_a_placeholder_box() -> void:
	var style: ModelStyle = ModelStyle.new()
	assert_null(ModelRegistry.build("no_such_model_id", {}, style))
	var box: ModelResult = ModelRegistry.build_or_box("no_such_model_id", {}, style, Vector3(4, 3, 4))
	assert_not_null(box)
	assert_true(box.triangles > 0)
