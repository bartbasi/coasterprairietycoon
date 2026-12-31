# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The special moments and the cheaper far meshes: the win celebration ends
## by itself, a crashed train tilts the same way every time, guests show what
## they carry, and the far scenery meshes have fewer triangles.

const CelebrateView = preload("res://src/render/celebrate_view.gd")
const MeshFar = preload("res://src/render/mesh_far.gd")
const TrackView = preload("res://src/render/track_view.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")
const SceneryModels = preload("res://src/models/scenery/registry.gd")


func test_celebration_ends_by_itself_and_fires_bursts() -> void:
	var c: CelebrateView = CelebrateView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(c)
	var fired: Array[String] = []
	c.launch = func(kind: String, _col: Color, _pos: Vector3, _size: float, _seed: int, _tick: int) -> void:
		fired.append(kind)
	c.start(Vector3(50, 0, 50), 60.0, Vector3(40, 0, 70), 1.0)
	assert_true(c.is_running(), "running after start")
	for f: int in 600:
		c.update(1.0 / 60.0, f)
	assert_false(c.is_running(), "over after ten seconds")
	assert_eq(fired.size(), CelebrateView.BURST_AT.size(), "every burst fired once")
	for child: Node in c.get_children():
		assert_false((child as Node3D).visible, "%s hidden at the end" % child.name)
	c.free()


func test_celebration_is_softer_with_reduced_motion() -> void:
	var c: CelebrateView = CelebrateView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(c)
	var fired: Array[String] = []
	c.launch = func(kind: String, _col: Color, _pos: Vector3, _size: float, _seed: int, _tick: int) -> void:
		fired.append(kind)
	c.start(Vector3.ZERO, 40.0, Vector3.ZERO, 0.0)
	for f: int in 600:
		c.update(1.0 / 60.0, f)
	assert_eq(fired.size(), 2, "two bursts only")
	c.free()


func test_derailed_train_tilts_the_same_way_every_time() -> void:
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(10, 5, 10))
	var a: Transform3D = TrackView.derailed(xf, 2)
	var b: Transform3D = TrackView.derailed(xf, 2)
	assert_true(a.is_equal_approx(b), "pure")
	assert_false(a.is_equal_approx(xf), "tilted")
	assert_true(a.basis.y.y > 0.85, "still upright enough to look like a cartoon stop")


func test_guest_bits_show_vip_sick_hat_and_umbrella() -> void:
	var g: Guest = Guest.new()
	g.id = 7
	var plain: int = CrowdView.guest_bits(g, true)
	assert_eq(plain & (CrowdView.BIT_VIP | CrowdView.BIT_SICK | CrowdView.BIT_HAT | CrowdView.BIT_UMBRELLA), 0)
	g.vip = 1
	g.nausea = CrowdView.SICK_NAUSEA
	g.items.append("hat_shop")
	g.items.append("umbrella")
	var bits: int = CrowdView.guest_bits(g, true)
	assert_true(bits & CrowdView.BIT_VIP != 0, "vip")
	assert_true(bits & CrowdView.BIT_SICK != 0, "sick")
	assert_true(bits & CrowdView.BIT_HAT != 0, "hat")
	assert_true(bits & CrowdView.BIT_UMBRELLA != 0, "umbrella up in the rain")
	assert_eq(CrowdView.guest_bits(g, false) & CrowdView.BIT_UMBRELLA, 0, "umbrella down when dry")
	var rider: int = CrowdView.rider_code(g, 0.0)
	assert_true(rider & CrowdView.BIT_VIP != 0, "a VIP rider keeps the hat and star")
	assert_true(bits < (1 << 24), "look bits stay exact in a float")


func test_far_scenery_meshes_are_lighter() -> void:
	var model: ArrayMesh = SceneryModels.build("tree_maple", {}, ModelStyle.new()).mesh
	if model == null:
		fail("tree_maple model missing")
		return
	var near: int = _tris(model)
	var far: ArrayMesh = MeshFar.simplify(model)
	var shadow: ArrayMesh = MeshFar.cluster(model, 0.5)
	assert_true(_tris(far) <= near, "far mesh is not heavier")
	assert_true(_tris(shadow) < near, "shadow proxy is lighter")


func _tris(m: ArrayMesh) -> int:
	var n: int = 0
	for s: int in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(s)
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		n += ((idx as PackedInt32Array).size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n
