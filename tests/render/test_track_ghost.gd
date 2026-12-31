# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The track ghost (GhostView.show_track) has its own look: a halo under a
## strong body (shaders/ghost_halo.gdshader, ghost_track.gdshader), the bold
## track of the built track's zoom level, drawn again when that level
## changes. Model ghosts keep the shared ghost material. The track is built
## on a worker: the old ghost stays until the new one is ready, a move only
## moves it, refusal shows at once, and a late build shows nothing.

const TrackFar = preload("res://src/models/trains/track_far.gd")

var park: Park
var view: ParkView
var lib: DefLibrary


func before_each() -> void:
	lib = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 64, "terrain": "flat", "seed": 3}))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.ghosts.wait_for_tracks = true


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


## The second half of a built in design, laid out in the park, from the
## tile at and turned dir quarters.
func _segments(at: Vector2i = Vector2i(8, 8), dir: int = 0, z: int = -1) -> Array[TrackSegment]:
	var design: TrackDesign = lib.designs["steeple_chase_paddock_sweep"]
	var t: TrackRide = TrackRide.new()
	t.setup(design.ride_def, at - design.box.position, park.world.corner(at.x, at.y) if z < 0 else z, dir, design.station_length)
	for p: Array in design.front:
		var piece: TrackPiece = TrackCatalog.piece(str(p[0]))
		if piece == null or t.is_circuit_complete() or not t.fits(piece, true):
			break
		t.add_segment(t.make_segment(piece, true), true)
	var out: Array[TrackSegment] = []
	@warning_ignore("integer_division")
	for i: int in range(t.segments.size() / 2, t.segments.size()):
		if t.segments[i].flags & TrackSegment.FLAG_STATION == 0:
			out.append(t.segments[i])
	return out


## The track mesh of the visible ghost layer: [MeshInstance3D] or [].
func _shown_track() -> Array:
	for layer: Node in view.ghosts.get_children():
		if not (layer is Node3D) or not (layer as Node3D).visible:
			continue
		for child: Node in layer.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).material_override is ShaderMaterial:
				var mat: ShaderMaterial = (child as MeshInstance3D).material_override
				if mat.shader.resource_path.ends_with("ghost_halo.gdshader"):
					return [child]
	return []


func test_the_track_ghost_has_a_halo_under_a_strong_body() -> void:
	var segs: Array[TrackSegment] = _segments()
	assert_true(segs.size() > 4, "a finish of several pieces")
	view.show_ghost_track(segs, true, lib.designs["steeple_chase_paddock_sweep"].ride_def)
	var found: Array = _shown_track()
	assert_eq(found.size(), 1, "the track ghost draws with the halo")
	if found.is_empty():
		return
	var halo: ShaderMaterial = (found[0] as MeshInstance3D).material_override
	var body: ShaderMaterial = halo.next_pass as ShaderMaterial
	assert_not_null(body, "the body is the halo's next pass")
	if body != null:
		assert_true(body.shader.resource_path.ends_with("ghost_track.gdshader"), "the body shader")
		assert_true(body.render_priority > halo.render_priority, "the body draws over the halo")
	assert_true(float(halo.get_shader_parameter("width_px")) >= 1.0, "the halo is at least a pixel wide")


func test_the_track_ghost_follows_the_zoom_level() -> void:
	var segs: Array[TrackSegment] = _segments()
	var def: RideDef = lib.designs["steeple_chase_paddock_sweep"].ride_def
	view.tracks._level = TrackFar.MID
	view.show_ghost_track(segs, true, def)
	var mid: Array = _shown_track()
	assert_eq(mid.size(), 1, "a ghost at the middle level")
	view.tracks._level = 0
	view.ghosts._process(0.0)
	var near: Array = _shown_track()
	assert_eq(near.size(), 1, "one ghost after the level changed")
	if mid.is_empty() or near.is_empty():
		return
	assert_ne(near[0], mid[0], "drawn again for the near level")
	var a: int = ((mid[0] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0)
	var b: int = ((near[0] as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0)
	assert_true(b > a, "the near track has more to it than the bold middle track (%d, %d)" % [b, a])
	# Back to the middle level: the kept layer shows again.
	view.tracks._level = TrackFar.MID
	view.ghosts._process(0.0)
	var again: Array = _shown_track()
	assert_eq(again.size(), 1, "one ghost")
	if not again.is_empty():
		assert_eq(again[0], mid[0], "the middle level's layer is reused")


func test_model_ghosts_keep_the_shared_ghost_material() -> void:
	view.show_ghost_model("tree_oak", {"piece": "tree", "size": "F"}, Transform3D(Basis.IDENTITY, Vector3(20, 0, 20)), true)
	var shared: Material = ModelStyle.shared("ghost_ok")
	var seen: bool = false
	for layer: Node in view.ghosts.get_children():
		if not (layer is Node3D) or not (layer as Node3D).visible:
			continue
		var model: Node = layer.get_node_or_null("Model")
		if model == null or model.get_child_count() == 0 or not (model.get_child(0) is MeshInstance3D):
			continue
		seen = true
		assert_eq((model.get_child(0) as MeshInstance3D).material_override, shared, "a model ghost uses the shared ghost material")
	assert_true(seen, "a model ghost shows")


func _def() -> RideDef:
	return lib.designs["steeple_chase_paddock_sweep"].ride_def


## Runs the ghost's frames until done is true, for up to 20 s.
func _pump_until(done: Callable) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(done.call()) and Time.get_ticks_msec() - t0 < 20000:
		view.ghosts._process(0.0)
		RenderingServer.force_sync()
		OS.delay_usec(500)
	return bool(done.call())


## The keys of the visible track ghost layers.
func _shown_keys() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for layer: Node in view.ghosts.get_children():
		if layer is Node3D and (layer as Node3D).visible and layer.has_meta("key"):
			out.append(str(layer.get_meta("key")))
	return out


func test_the_track_ghost_builds_on_a_worker_and_the_old_one_stays_until_then() -> void:
	view.ghosts.wait_for_tracks = false
	var a: Array[TrackSegment] = _segments()
	view.show_ghost_track(a, true, _def())
	assert_eq(_shown_track().size(), 0, "nothing built on the main thread")
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(a, _def())), "the ghost comes")
	var b: Array[TrackSegment] = _segments(Vector2i(30, 30), 1)
	view.clear_ghost()
	view.show_ghost_track(b, true, _def())
	assert_true(view.ghosts.track_shown_for(a, _def()), "the old ghost stays while the turned one builds")
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(b, _def())), "the turned ghost comes")
	assert_eq(_shown_keys().size(), 1, "only the new ghost shows")


func test_moving_a_track_ghost_only_moves_it() -> void:
	view.ghosts.wait_for_tracks = false
	_empty()
	var a: Array[TrackSegment] = _segments()
	view.show_ghost_track(a, true, _def())
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(a, _def())), "the ghost comes")
	var builds: int = view.ghosts.track_builds
	for k: int in range(1, 6):
		var moved: Array[TrackSegment] = _segments(Vector2i(8 + k, 8 + k))
		view.clear_ghost()
		view.show_ghost_track(moved, true, _def())
		assert_true(view.ghosts.track_shown_for(moved, _def()), "moved at once, step %d" % k)
		view.ghosts._process(0.0)
	assert_eq(view.ghosts.track_builds, builds, "nothing built again")
	assert_eq(_shown_keys().size(), 1, "one ghost")


func test_refusal_shows_at_once_on_the_ghost_that_is_up() -> void:
	view.ghosts.wait_for_tracks = false
	var a: Array[TrackSegment] = _segments()
	view.show_ghost_track(a, true, _def())
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(a, _def())), "the ghost comes")
	var refused: ShaderMaterial = view.ghosts._track_material(false)
	view.clear_ghost()
	view.show_ghost_track(a, false, _def())
	assert_eq((_shown_track()[0] as MeshInstance3D).material_override, refused, "refused at once")
	# Turned and refused: the old ghost turns red while the new one builds.
	view.clear_ghost()
	view.show_ghost_track(a, true, _def())
	view.clear_ghost()
	view.show_ghost_track(_segments(Vector2i(30, 30), 2), false, _def())
	assert_true(view.ghosts.track_shown_for(a, _def()), "the old ghost is still up")
	assert_eq((_shown_track()[0] as MeshInstance3D).material_override, refused, "and shows the refusal")


func test_a_late_build_never_replaces_a_newer_ghost() -> void:
	view.ghosts.wait_for_tracks = false
	var a: Array[TrackSegment] = _segments()
	var b: Array[TrackSegment] = _segments(Vector2i(30, 30), 1)
	view.show_ghost_track(a, true, _def())
	view.clear_ghost()
	view.show_ghost_track(b, true, _def())
	var a_key: String = str(view.ghosts._track_layers.keys()) # none built yet
	assert_eq(a_key, "[]")
	var wrong: Array[bool] = [false]
	assert_true(_pump_until(func() -> bool:
		if view.ghosts.track_shown_for(a, _def()):
			wrong[0] = true
		return view.ghosts.track_shown_for(b, _def())), "the newer ghost comes")
	assert_false(wrong[0], "the older build never showed")
	assert_eq(_shown_keys().size(), 1, "one ghost")


func test_nothing_arrives_after_the_tool_is_closed() -> void:
	view.ghosts.wait_for_tracks = false
	var a: Array[TrackSegment] = _segments()
	view.show_ghost_track(a, true, _def())
	view.clear_ghost()
	assert_true(_pump_until(func() -> bool: return view.ghosts._track_job == null), "the build ends")
	for i: int in 10:
		view.ghosts._process(0.0)
	assert_eq(_shown_keys().size(), 0, "no track ghost shows")
	for node: Node in view.ghosts.get_children():
		assert_false(node is Node3D and (node as Node3D).visible, "nothing of the ghost shows")


func test_a_closed_tool_leaves_no_old_ghost_for_the_next() -> void:
	view.ghosts.wait_for_tracks = false
	var a: Array[TrackSegment] = _segments()
	view.show_ghost_track(a, true, _def())
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(a, _def())), "the ghost comes")
	view.clear_ghost()
	view.ghosts._process(0.0)
	var b: Array[TrackSegment] = _segments(Vector2i(30, 30), 1)
	view.show_ghost_track(b, true, _def())
	assert_eq(_shown_keys().size(), 0, "the closed tool's ghost does not come back")
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(b, _def())), "the new ghost comes")


func test_nothing_arrives_after_the_park_is_left() -> void:
	view.ghosts.wait_for_tracks = false
	view.show_ghost_track(_segments(), true, _def())
	assert_not_null(view.ghosts._track_job, "a build runs")
	view.ghosts.forget()
	assert_null(view.ghosts._track_job, "waited for and dropped")
	for i: int in 10:
		view.ghosts._process(0.0)
	assert_eq(_shown_keys().size(), 0, "nothing shows in the next park")
	# Leaving the park view with a build running waits for it too.
	view.show_ghost_track(_segments(), true, _def())
	view.queue_free()
	view.free()
	view = null


## Makes the east part of the park a slope, from x = 28 on, rising a meter
## every four tiles.
func _slope() -> void:
	var base: int = park.world.corner(8, 8)
	for y: int in park.world.height + 1:
		for x: int in range(28, park.world.width + 1):
			@warning_ignore("integer_division")
			park.world.set_corner(x, y, base + (x - 28) / 4)


## The box of the shown track ghost's track, where it stands.
func _shown_box() -> AABB:
	var found: Array = _shown_track()
	if found.is_empty():
		return AABB()
	var mi: MeshInstance3D = found[0]
	var box: AABB = mi.mesh.get_aabb()
	box.position += (mi.get_parent() as Node3D).position
	return box


## The box of the same pieces built as the built track builds them, on the
## park's ground.
func _built_box(segs: Array[TrackSegment]) -> AABB:
	var kits: Array[MeshKit] = view.tracks.build_segments_kits(segs, _def(), view.tracks.level())
	kits[0].append_kit(kits[1])
	return kits[0].build(false).get_aabb()


func _same_box(a: AABB, b: AABB) -> bool:
	return a.position.distance_to(b.position) < 0.05 and a.size.distance_to(b.size) < 0.05


func test_a_ghost_moved_onto_other_ground_is_built_again_for_it() -> void:
	view.ghosts.wait_for_tracks = false
	_slope()
	var z: int = park.world.corner(8, 8) + 10
	var a: Array[TrackSegment] = _segments(Vector2i(8, 8), 0, z)
	view.show_ghost_track(a, true, _def())
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(a, _def())), "the ghost comes")
	assert_true(_same_box(_shown_box(), _built_box(a)), "its supports reach the flat ground")
	var builds: int = view.ghosts.track_builds
	# The same pieces at the same height, over the slope.
	var b: Array[TrackSegment] = _segments(Vector2i(34, 8), 0, z)
	view.clear_ghost()
	view.show_ghost_track(b, true, _def())
	var up: Node3D = view.ghosts._track_up
	assert_not_null(up, "the old ghost is still up")
	if up != null:
		var at: Vector3 = up.position + (up.get_meta("origin") as Vector3)
		assert_true(at.is_equal_approx(b[0].frame_at(0.0).origin), "and moved along at once")
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(b, _def())), "the ghost for the slope comes")
	assert_eq(view.ghosts.track_builds, builds + 1, "built again for the other ground")
	assert_false(_same_box(_built_box(a), _built_box(b)), "the two grounds give different supports")
	assert_true(_same_box(_shown_box(), _built_box(b)), "its supports end at the sloped ground: %s, %s" % [_shown_box(), _built_box(b)])
	# Back over the first ground: the kept ghost, at once.
	view.clear_ghost()
	view.show_ghost_track(a, true, _def())
	assert_true(view.ghosts.track_shown_for(a, _def()), "the first ground's ghost again at once")
	assert_eq(view.ghosts.track_builds, builds + 1, "nothing built")


func test_what_stands_under_a_ghost_is_part_of_its_ground() -> void:
	view.ghosts.wait_for_tracks = false
	var a: Array[TrackSegment] = _segments()
	view.show_ghost_track(a, true, _def())
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(a, _def())), "the ghost comes")
	var builds: int = view.ghosts.track_builds
	@warning_ignore("integer_division")
	var t: Vector2i = Vector2i(a[a.size() / 2].box_rect.position)
	park.world.add_element(t, World.EL_SCENERY, 999, park.world.corner(t.x, t.y), park.world.corner(t.x, t.y) + 2)
	view.clear_ghost()
	view.show_ghost_track(a, true, _def())
	assert_false(view.ghosts.track_shown_for(a, _def()), "not the ghost built before something stood there")
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(a, _def())), "built again")
	assert_eq(view.ghosts.track_builds, builds + 1)


## Takes away everything that stands in the park (trees, paths, the gate),
## so the ground is flat and empty.
func _empty() -> void:
	var w: World = park.world
	for y: int in w.height:
		for x: int in w.width:
			for e: Dictionary in w.elements_at(Vector2i(x, y)):
				w.remove_elements(int(e["kind"]), int(e["id"]))


## The faint value of the shown track's halo and body: [halo, body].
func _faint_of() -> Array:
	var found: Array = _shown_track()
	if found.is_empty():
		return []
	var halo: ShaderMaterial = (found[0] as MeshInstance3D).material_override
	return [float(halo.get_shader_parameter("faint")), float((halo.next_pass as ShaderMaterial).get_shader_parameter("faint"))]


func test_a_faint_ghost_is_a_shader_value_only() -> void:
	var a: Array[TrackSegment] = _segments()
	view.show_ghost_track(a, true, _def())
	var mi: MeshInstance3D = _shown_track()[0]
	var mat: Material = mi.material_override
	var mesh: Mesh = mi.mesh
	var builds: int = view.ghosts.track_builds
	var children: int = view.ghosts.get_child_count()
	view.set_ghost_faint(true)
	assert_eq(_faint_of(), [1.0, 1.0], "the halo and the body go faint")
	assert_eq(view.ghosts.track_builds, builds, "nothing built")
	assert_eq(view.ghosts.get_child_count(), children, "no new node")
	assert_eq(mi.material_override, mat, "the same material")
	assert_eq(mi.mesh, mesh, "the same mesh")
	view.set_ghost_faint(true)
	view.set_ghost_faint(false)
	assert_eq(_faint_of(), [0.0, 0.0], "and back")
	# Refused and faint: the refused material goes faint too.
	view.show_ghost_track(a, false, _def())
	view.set_ghost_faint(true)
	assert_eq(_faint_of(), [1.0, 1.0], "a refused ghost goes faint")
	assert_eq(float((_shown_track()[0] as MeshInstance3D).material_override.next_pass.get_shader_parameter("refused")), 1.0, "and stays refused")
	assert_eq(view.ghosts.track_builds, builds, "still nothing built")


func test_the_next_show_draws_normal_and_a_building_ghost_comes_faint() -> void:
	view.ghosts.wait_for_tracks = false
	var a: Array[TrackSegment] = _segments()
	view.show_ghost_track(a, true, _def())
	view.set_ghost_faint(true)
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(a, _def())), "the ghost comes")
	assert_eq(_faint_of(), [1.0, 1.0], "faint once it is built")
	# A change of zoom level draws it again, still faint.
	view.tracks._level = TrackFar.MID if view.tracks.level() == 0 else 0
	assert_true(_pump_until(func() -> bool:
		return view.ghosts.track_shown_for(a, _def())), "drawn for the new level")
	assert_eq(_faint_of(), [1.0, 1.0], "still faint")
	view.clear_ghost()
	view.show_ghost_track(a, true, _def())
	assert_eq(_faint_of(), [0.0, 0.0], "the next show is normal")


## A fast drag over changing ground builds nothing while the ghost of the same
## pieces moves along; once it has stood TRACK_SETTLE_MS, one build for the
## place where it stopped (finger_move: a 38 ms frame of copies per step).
func test_a_fast_drag_builds_once_where_it_stops() -> void:
	view.ghosts.wait_for_tracks = false
	_slope()
	var z: int = park.world.corner(8, 8) + 10
	var a: Array[TrackSegment] = _segments(Vector2i(8, 8), 0, z)
	view.show_ghost_track(a, true, _def())
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(a, _def())), "the ghost comes")
	var builds: int = view.ghosts.track_builds
	var last: Array[TrackSegment] = a
	for k: int in range(1, 6):
		last = _segments(Vector2i(30 + k * 2, 8), 0, z)
		view.clear_ghost()
		view.show_ghost_track(last, true, _def())
		view.ghosts._process(0.0)
		assert_eq(view.ghosts.track_builds, builds, "nothing built while it moves, step %d" % k)
	assert_true(_pump_until(func() -> bool: return view.ghosts.track_shown_for(last, _def())), "the ghost for where it stopped comes")
	assert_eq(view.ghosts.track_builds, builds + 1, "built once")


## The ghost's marks reuse one mesh for every place.
func test_the_end_mark_is_made_once() -> void:
	var a: Array[TrackSegment] = _segments()
	view.show_ghost_track(a, true, _def())
	var first: Mesh = view.ghosts._ghost_meshes.get("mark|ok")
	assert_not_null(first, "the mark mesh is kept")
	view.clear_ghost()
	view.show_ghost_track(_segments(Vector2i(12, 12)), true, _def())
	assert_eq(view.ghosts._ghost_meshes.get("mark|ok"), first, "the same mesh at the next place")
