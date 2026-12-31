# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Support heads under rolled track (TrackLooks.seat()): on level track the
## head stays where it was, on a leaning curve rolled 60 degrees it moves in
## to the spine, so the post holds the track instead of standing beside it.
## The track still builds with supports on every style that leans.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const PIECES: Array = ["straight", "slope_0_1", "slope_1_1", "slope_1_0", "straight", "lean_curve_medium_r_b2", "straight"]


func _rolled(deg: float) -> Transform3D:
	return Transform3D(Basis(Vector3(0, 0, -1), deg_to_rad(deg)), Vector3(0, 5, 0))


func test_the_head_stays_put_on_level_and_gentle_track() -> void:
	for deg: float in [0.0, 15.0]:
		var f: Transform3D = _rolled(deg)
		assert_true(TrackLooks.seat(f, -0.7).is_equal_approx(f.origin + f.basis.y * -0.7), "%d degrees: where it was" % int(deg))
	assert_near(TrackLooks.roll_share(_rolled(0.0)), 0.0, 0.0001, "level")
	assert_near(TrackLooks.roll_share(_rolled(60.0)), 1.0, 0.01, "60 degrees: all the way")
	assert_near(TrackLooks.roll_share(_rolled(-60.0)), 1.0, 0.01, "either way")


func test_on_steep_roll_the_head_is_in_the_spine() -> void:
	# The steel look's spine: radius 0.2, 0.48 under the drawn frame.
	for deg: float in [45.0, 60.0]:
		var f: Transform3D = _rolled(deg)
		var spine: Vector3 = f.origin + f.basis.y * -0.48
		var head: Vector3 = TrackLooks.seat(f, -0.7)
		var plain: Vector3 = f.origin + f.basis.y * -0.7
		assert_true(head.distance_to(spine) < plain.distance_to(spine), "%d degrees: nearer the spine" % int(deg))
	var steep: Transform3D = _rolled(60.0)
	assert_true(TrackLooks.seat(steep, -0.7).distance_to(steep.origin + steep.basis.y * -0.48) < 0.1, "60 degrees: inside the spine")


func test_leaning_curves_keep_their_supports_on_every_style() -> void:
	for def_id: String in ["looping_coaster", "wooden_coaster", "mine_train", "spinning_coaster", "inverted_coaster", "floorless_coaster", "super_hybrid"]:
		var p: Park = Fx.park(64, 2)
		var r: Ride = Fx.layout(p, 20, 20, 2, PIECES, false, true, def_id)
		if r == null:
			fail("%s does not build" % def_id)
			continue
		var seg: TrackSegment = null
		for s: TrackSegment in r.track.segments:
			if s.piece == "lean_curve_medium_r_b2":
				seg = s
		assert_not_null(seg, "%s leans" % def_id)
		if seg == null:
			continue
		var def: RideDef = r.track.def if r.track.def != null else r.def
		var look: Dictionary = Looks.resolve_ride(def, r.train_look)
		var with: Array = TrackLooks.build_segment(seg, look, p.world)
		var bare: Array = TrackLooks.build_segment(seg, look, p.world, true)
		var tris: int = (with[0] as MeshKit).tri_count() + (with[1] as MeshKit).tri_count()
		var bare_tris: int = (bare[0] as MeshKit).tri_count() + (bare[1] as MeshKit).tri_count()
		assert_true(tris > bare_tris, "%s: supports under the leaning curve" % def_id)


func test_the_drive_tyres_sit_on_a_frame() -> void:
	var p: Park = Fx.park(64, 2)
	var r: Ride = Fx.layout(p, 20, 20, 2, PIECES, false, true, "looping_coaster")
	if r == null:
		fail("does not build")
		return
	var seg: TrackSegment = r.track.segments[r.track.segments.size() - 1]
	var look: Dictionary = Looks.resolve_ride(r.track.def, r.train_look)
	var kit: MeshKit = MeshKit.new()
	TrackLooks.drive(kit, seg, look, seg.length)
	var count: int = maxi(1, int(round(seg.length / 1.1)))
	# Per pair: two tyres and two hubs (10 and 6 sides, capped), and a box.
	assert_true(kit.tri_count() >= count * (2 * 40 + 2 * 24 + 12), "tyres, hubs and their frame: %d" % kit.tri_count())
