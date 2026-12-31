# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Cut out span overlay (ParkView.show_track_span()): it covers exactly
## the chosen pieces, draws over everything, reuses its mesh for the same
## span, and is gone after Cancel, after the cut and after Undo when the
## builder drives it on a real park view.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const U_TURN: Array = ["curve_small_r", "curve_small_r"]

var park: Park
var view: ParkView
var host: ToolHost


func before_each() -> void:
	park = Fx.park()
	park.finance.cash = 50_000_000
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	host = ToolHost.new()
	host.setup(park, view)


func after_each() -> void:
	host.free()
	view.queue_free()
	view.free()


func _loop() -> Ride:
	var id: int = Fx.start(park, 20, 30, 0, 1, 3, "looping_coaster")
	for piece: String in Fx.times("straight", 4) + U_TURN + Fx.times("straight", 7) + U_TURN:
		assert_true(park.execute(TrackArea.track_build(id, true, piece)).ok, piece)
	var r: Ride = park.rides.ride(id)
	assert_true(r.track.is_circuit_complete(), "closed")
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	return r


func _verts(mesh: ArrayMesh) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if mesh == null:
		return out
	for i: int in mesh.get_surface_count():
		out.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


## The piece whose line runs nearest a point, seen from above.
func _nearest_piece(r: Ride, p: Vector3) -> int:
	var best: int = -1
	var best_d: float = INF
	for k: int in r.track.segments.size():
		var seg: TrackSegment = r.track.segments[k]
		var d: float = 0.0
		while d <= seg.length + 0.001:
			var q: Vector3 = seg.position_at(minf(d, seg.length))
			var dd: float = Vector2(q.x - p.x, q.z - p.z).length()
			if dd < best_d:
				best_d = dd
				best = k
			d += 0.25
	return best


func test_the_overlay_covers_exactly_the_chosen_pieces() -> void:
	var r: Ride = _loop()
	view.show_track_span(r.id, 8, 5)
	var span: Variant = view.track_span
	assert_true(span.is_shown(), "shown")
	assert_eq(Vector2i(span.shown_from, span.shown_to), Vector2i(5, 8), "either way round")
	var verts: PackedVector3Array = _verts(span.span_mesh())
	assert_true(verts.size() > 0, "rails and supports drawn")
	var start: Vector3 = r.track.segments[5].position_at(0.0)
	var last: TrackSegment = r.track.segments[8]
	var end: Vector3 = last.position_at(last.length)
	var fa: Vector3 = -r.track.segments[5].frame_at(0.0).basis.z
	var fb: Vector3 = -last.frame_at(last.length).basis.z
	var dir_a: Vector3 = Vector3(fa.x, 0.0, fa.z).normalized()
	var dir_b: Vector3 = Vector3(fb.x, 0.0, fb.z).normalized()
	var touched: Dictionary[int, bool] = {}
	var stray: int = 0
	for v: Vector3 in verts:
		var k: int = _nearest_piece(r, v)
		touched[k] = true
		# A part across the track right at a joint (a sleeper, a bed) is as
		# near the piece beyond: it counts when it lies on the joint.
		var at_joint: bool = absf((v - start).dot(dir_a)) < 0.3 or absf((v - end).dot(dir_b)) < 0.3
		if (k < 5 or k > 8) and not at_joint:
			stray += 1
	assert_eq(stray, 0, "nothing drawn over other pieces")
	for k: int in range(5, 9):
		assert_true(touched.has(k), "piece %d is drawn over" % k)


func test_it_draws_over_everything_and_reuses_its_mesh() -> void:
	var r: Ride = _loop()
	view.show_track_span(r.id, 2, 3)
	var span: Variant = view.track_span
	var mi: MeshInstance3D = span.get_child(0)
	var mat: ShaderMaterial = mi.material_override as ShaderMaterial
	assert_not_null(mat, "the striped material")
	assert_true(mat.render_priority >= 1, "over the track, as the ghosts")
	var builds: int = span.builds
	view.clear_ghost()
	view.show_track_span(r.id, 2, 3)
	assert_eq(span.builds, builds, "the same span again reuses the mesh")
	view.show_track_span(r.id, 2, 4)
	assert_eq(span.builds, builds + 1, "a new span builds once")


func test_clear_track_span_and_clear_ghost_hide_it() -> void:
	var r: Ride = _loop()
	view.show_track_span(r.id, 2, 3)
	view.clear_track_span()
	assert_false(view.track_span.is_shown(), "clear_track_span")
	view.show_track_span(r.id, 2, 3)
	view.clear_ghost()
	assert_false(view.track_span.is_shown(), "clear_ghost")


func test_the_builder_shows_it_and_cancel_hides_it() -> void:
	var r: Ride = _loop()
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.start_cut()
	track.cut_tap(5)
	assert_true(view.track_span.is_shown(), "the first piece is marked")
	assert_eq(Vector2i(view.track_span.shown_from, view.track_span.shown_to), Vector2i(5, 5))
	track.cut_tap(7)
	assert_eq(Vector2i(view.track_span.shown_from, view.track_span.shown_to), Vector2i(5, 7), "the span")
	assert_true(track.cancel())
	assert_false(view.track_span.is_shown(), "gone after Cancel")


func test_it_is_gone_after_the_cut_and_after_undo() -> void:
	var r: Ride = _loop()
	var before: int = r.track.segments.size()
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.start_cut()
	track.cut_tap(5)
	track.cut_tap(8)
	assert_true(view.track_span.is_shown())
	host.confirm()
	assert_eq(r.track.segments.size(), before - 4, "cut")
	assert_false(view.track_span.is_shown(), "gone after the cut")
	host.undo()
	assert_eq(r.track.segments.size(), before, "undone")
	assert_false(view.track_span.is_shown(), "gone after Undo")


func test_far_out_a_line_shows_and_the_marks_keep_their_size() -> void:
	var r: Ride = _loop()
	view.show_track_span(r.id, 2, 4)
	var span: Variant = view.track_span
	span.set_px_per_m(3.0)
	assert_true((span.get("_line") as Node3D).visible, "the line far out")
	assert_true((span.get("_marks")[0] as Node3D).scale.x > span.MARK_SCALE, "bigger marks far out")
	var far_grow: float = float((span.get("_line_mat") as ShaderMaterial).get_shader_parameter("grow"))
	span.set_px_per_m(30.0)
	assert_true((span.get("_line") as Node3D).visible, "the line close up too, for thin rails")
	var near_grow: float = float((span.get("_line_mat") as ShaderMaterial).get_shader_parameter("grow"))
	assert_true(near_grow + span.LINE_BASE_M >= 0.24, "about half a meter across close up")
	assert_true(far_grow > near_grow, "wider far out")
	assert_near((span.get("_marks")[1] as Node3D).scale.x, span.MARK_SCALE, 0.001, "marks at their own size close up")


## A piece in a tunnel has no supports or bed: they would stand on the hill
## over it.
func test_a_piece_in_a_tunnel_is_drawn_without_supports() -> void:
	park.world.underground = true
	var w: World = park.world
	for cy: int in range(26, 36):
		for cx: int in range(24, 36):
			w.set_corner(cx, cy, 16)
	var id: int = Fx.start(park, 14, 30, 0, 1, 3, "junior_coaster")
	for i: int in 16:
		if not park.execute(TrackArea.track_build(id, true, "straight")).ok:
			break
	var r: Ride = park.rides.ride(id)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var buried: int = -1
	for k: int in r.track.segments.size():
		var mid: Vector3 = r.track.segments[k].position_at(r.track.segments[k].length * 0.5)
		if w.ground_at(mid.x, mid.z) > mid.y + 2.0:
			buried = k
			break
	assert_true(buried > 0, "a piece under the hill")
	view.show_track_span(id, buried, buried)
	var verts: PackedVector3Array = _verts(view.track_span.span_mesh())
	assert_true(verts.size() > 0, "its rails are drawn")
	var top: float = -INF
	for v: Vector3 in verts:
		top = maxf(top, v.y)
	var rail: float = r.track.segments[buried].position_at(0.0).y
	assert_true(top < rail + 1.5, "nothing up on the hill: top %.2f, rail %.2f" % [top, rail])
