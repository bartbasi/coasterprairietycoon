# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The selected piece of track (ParkView.show_piece()) and the piece the test
## found wrong (ParkView.set_piece_trouble()): nothing is drawn without a
## piece, two meshes with one material when there is one, the trouble look
## only on its own piece and until the track changes, the outline keeps its
## size far out, and the pin stands over the piece. Then the lift's drive
## past the chain: the chain or drive tyres on the pieces it carries.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const PieceMark = preload("res://src/render/piece_mark.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const U_TURN: Array = ["curve_small_r", "curve_small_r"]
## The junior coaster's lift with no chain on its top piece (4) and a turn on
## top (5), as in tests/track/test_track_lift_drive.gd.
const SHORT_LIFT: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0", "curve_medium_r",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight", "straight", "curve_medium_r", "straight"]

var park: Park
var view: ParkView


func before_each() -> void:
	park = Fx.park()
	park.finance.cash = 50_000_000
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.queue_free()
	view.free()


func _loop() -> Ride:
	var id: int = Fx.start(park, 20, 30, 0, 1, 3, "looping_coaster")
	for piece: String in Fx.times("straight", 4) + U_TURN + Fx.times("straight", 7) + U_TURN:
		assert_true(park.execute(TrackArea.track_build(id, true, piece)).ok, piece)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	return park.rides.ride(id)


func _mark() -> PieceMark:
	return view.piece_mark as PieceMark


func _tris(mesh: ArrayMesh) -> int:
	if mesh == null or mesh.get_surface_count() == 0:
		return 0
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


func test_nothing_is_drawn_without_a_piece() -> void:
	var r: Ride = _loop()
	var m: PieceMark = _mark()
	assert_false(m.is_shown(), "hidden at first")
	view.show_piece(0, -1)
	assert_false(m.visible, "ride 0: hidden")
	assert_eq(m.builds, 0, "nothing built")
	view.show_piece(r.id, r.track.segments.size())
	assert_false(m.visible, "a piece the track does not have: hidden")
	view.show_piece(r.id, -1)
	assert_eq(m.shown_look(), "", "no look")
	assert_eq(m.builds, 0, "still nothing built")


func test_a_selected_piece_is_two_meshes_with_one_material() -> void:
	var r: Ride = _loop()
	var m: PieceMark = _mark()
	view.show_piece(r.id, 5)
	assert_true(m.is_shown(), "shown")
	assert_eq(m.shown_look(), "selected", "the plain look")
	assert_true(_tris(m.sleeve_mesh()) > 100, "a sleeve with an outline")
	assert_true(_tris(m.pin_mesh()) > 20, "a pin")
	var meshes: Array[MeshInstance3D] = []
	for c: Node in m.get_children():
		if c is MeshInstance3D:
			meshes.append(c as MeshInstance3D)
	assert_eq(meshes.size(), 2, "two draws")
	assert_true(meshes[0].material_override == meshes[1].material_override, "one material")
	var mat: StandardMaterial3D = meshes[0].material_override as StandardMaterial3D
	assert_true(mat.no_depth_test, "seen through what stands in front")
	assert_eq(mat.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "the same by day and night")
	assert_eq(meshes[0].cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow")
	var builds: int = m.builds
	for i: int in 5:
		view.show_piece(r.id, 5)
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	assert_eq(m.builds, builds, "every frame the same piece: not built again")


func test_the_sleeve_covers_the_piece_and_the_pin_stands_over_it() -> void:
	var r: Ride = _loop()
	var m: PieceMark = _mark()
	view.show_piece(r.id, 2)
	var seg: TrackSegment = r.track.segments[2]
	var box: AABB = m.sleeve_mesh().get_aabb()
	for d: float in [0.0, seg.length * 0.5, seg.length]:
		var p: Vector3 = seg.position_at(d)
		assert_true(box.grow(0.01).has_point(p), "the sleeve takes in the piece at %.1f m" % d)
	var mid: Vector3 = seg.position_at(seg.length * 0.5)
	var a: Vector3 = m.pin_anchor()
	assert_near(Vector2(a.x, a.z).distance_to(Vector2(mid.x, mid.z)), 0.0, 0.5, "the pin over the middle of the piece")
	assert_true(a.y > mid.y, "and above it")


func test_the_trouble_look_stays_on_its_piece_until_the_track_changes() -> void:
	var r: Ride = _loop()
	var m: PieceMark = _mark()
	view.show_piece(r.id, 9)
	var plain_pin: ArrayMesh = m.pin_mesh()
	view.set_piece_trouble(r.id, 9)
	assert_eq(m.shown_look(), "trouble", "the warning look at once")
	assert_true(m.pin_mesh() != plain_pin, "its own pin, with a \"!\"")
	view.show_piece(r.id, 3)
	assert_eq(m.shown_look(), "selected", "another piece: the plain look")
	view.show_piece(r.id, 9)
	assert_eq(m.shown_look(), "trouble", "back on it: the warning again")
	view.set_piece_trouble(0, -1)
	assert_eq(m.shown_look(), "selected", "cleared")
	view.set_piece_trouble(r.id, 9)
	var before: int = r.track.version
	assert_true(park.execute(TrackArea.track_modify(r.id, 9, "brake", 5)).ok, "a brake on the piece")
	assert_true(r.track.version != before, "the track changed")
	view.show_piece(r.id, 9)
	assert_eq(m.shown_look(), "selected", "the track changed: the warning is old")


func test_far_out_the_outline_keeps_its_size_on_screen() -> void:
	var r: Ride = _loop()
	var m: PieceMark = _mark()
	view.show_piece(r.id, 2)
	m.update_frame(1.0 / 96.0, null, 0.0)
	var near: AABB = m.sleeve_mesh().get_aabb()
	var builds: int = m.builds
	m.update_frame(1.0 / 96.0, null, 0.0)
	assert_eq(m.builds, builds, "the same zoom: not built again")
	m.update_frame(1.0 / 6.0, null, 0.0)
	assert_eq(m.builds, builds + 1, "far out: built for the zoom")
	var far: AABB = m.sleeve_mesh().get_aabb()
	assert_true(far.size.y > near.size.y + 1.0, "thicker in meters far out: %.2f against %.2f" % [far.size.y, near.size.y])


func test_the_pin_bobs_and_stands_still_with_reduce_motion() -> void:
	var r: Ride = _loop()
	var m: PieceMark = _mark()
	view.show_piece(r.id, 2)
	var pin: MeshInstance3D = m.get_child(1) as MeshInstance3D
	var was: float = ModelStyle.motion()
	ModelStyle.set_motion(1.0)
	m.update_frame(0.05, null, 0.0)
	var y0: float = pin.position.y
	m.update_frame(0.05, null, PieceMark.BOB_S * 0.5)
	assert_true(pin.position.y > y0 + 0.1, "it bobs")
	ModelStyle.set_motion(0.0)
	m.update_frame(0.05, null, 0.0)
	var y1: float = pin.position.y
	m.update_frame(0.05, null, PieceMark.BOB_S * 0.3)
	assert_near(pin.position.y, y1, 0.0001, "Reduce motion: it stands still")
	assert_true(pin.visible and m.visible, "and is still there")
	ModelStyle.set_motion(was)


func test_the_drive_past_the_chain_is_drawn_on_the_carried_pieces() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 30, 40, 0, SHORT_LIFT, true, true, "junior_coaster")
	if r == null or not r.track.is_circuit_complete():
		fail("the layout does not close")
		return
	var t: TrackRide = r.track
	assert_eq(t.lift_driven(), PackedInt32Array([4, 5]), "the top piece and the turn are carried")
	var look: Dictionary = Looks.resolve_ride(t.def, r.train_look)
	var kit: MeshKit = MeshKit.new()
	view.tracks._drive_parts(kit, t, look)
	assert_true(kit.tri_count() > 0, "drawn")
	# The climbing top piece gets the chain, the level turn the tyres.
	var top: MeshKit = MeshKit.new()
	TrackLooks.drive(top, t.segments[4], look, t.segments[4].length)
	var turn: MeshKit = MeshKit.new()
	TrackLooks.drive(turn, t.segments[5], look, t.segments[5].length)
	assert_true(top.tri_count() > 0 and turn.tri_count() > 0, "both pieces")
	assert_eq(kit.tri_count(), top.tri_count() + turn.tri_count(), "those two pieces and no other")
	var none: MeshKit = MeshKit.new()
	TrackLooks.drive(none, t.segments[5], look, 0.0)
	assert_eq(none.tri_count(), 0, "nothing past the top")


func test_the_drive_ends_at_the_top_of_a_piece_that_goes_down_after() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 30, 40, 0, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "straight"], false, true, "looping_coaster")
	if r == null:
		fail("the layout does not build")
		return
	assert_near(TrackLooks.crest(r.track.segments[4]), 0.0, 0.001, "a level piece: its start")
	var hump: TrackSegment = null
	for s: TrackSegment in r.track.segments:
		if s.slope_in > 0 and s.slope_out == 0:
			hump = s
	if hump != null:
		assert_near(TrackLooks.crest(hump), hump.length - 0.25, 0.26, "a piece that levels out tops out at its end")
