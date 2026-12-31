# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The piece catalog: every piece ends where its tiles say, starts and ends
## with the frame its slope, bank and turn say, and joins every piece that may
## follow it with no kink in position, direction, roll or curvature.

const DIRS: Array[Vector3] = [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]


## Where the next piece starts, in the piece's own meters. The entry point is
## the origin and the entry tile's center is 2 m ahead (-Z). The next tile's
## center is 4 m per tile forward and right from there, and the exit point is
## 2 m back from that center along the exit heading.
func _exit_point(p: TrackPiece) -> Vector3:
	var center: Vector3 = Vector3(4.0 * p.next_tile.y, float(p.rise), -2.0 - 4.0 * p.next_tile.x)
	return center - DIRS[p.turn] * 2.0


func _same_basis(a: Basis, b: Basis) -> bool:
	return a.x.dot(b.x) > 0.99999 and a.y.dot(b.y) > 0.99999 and a.z.dot(b.z) > 0.99999


func test_the_catalog_has_the_looping_coaster_pieces() -> void:
	for id: String in ["straight", "straight_r1", "bank_0_r1", "bank_r1_r2", "slope_0_1", "slope_1_1", "slope_1_2", "slope_2_2", "slope_2_1", "slope_1_0",
			"slope_0_m1", "slope_m1_m2", "slope_m2_m1", "slope_m1_0", "curve_small_l", "curve_medium_r_b1", "curve_large_l_b2",
			"sbend_l", "sbend_r", "helix_medium_r_up_b1", "helix_large_l_down_b2", "loop_medium_l", "loop_large_r"]:
		assert_not_null(TrackCatalog.piece(id), id)
	assert_eq(TrackCatalog.station(6).units, 6.0)
	assert_eq(TrackCatalog.station(6).next_tile, Vector2i(6, 0))


func test_every_piece_ends_where_its_tiles_say() -> void:
	for id: String in TrackCatalog.ids():
		var p: TrackPiece = TrackCatalog.piece(id)
		var n: int = p.pos.size()
		assert_true(n >= 2 and p.rot.size() == n and p.curv.size() == n, id + " has samples")
		assert_true(p.pos[0].length() < 0.0001, id + " starts at its entry point")
		# The trapdoor is drawn flat and ends where it says once tipped: its
		# flat end turned a quarter nose down about the hinge (the origin).
		var end: Vector3 = Basis(Vector3.RIGHT, -PI * 0.5) * p.pos[n - 1] if p.family == "tilt" else p.pos[n - 1]
		assert_true(end.distance_to(_exit_point(p)) < 0.0001, "%s ends at %s, not %s" % [id, end, _exit_point(p)])
		assert_near(p.step * float(n - 1), p.length, 0.000001, id + " samples cover the length")
		assert_eq(p.units, maxf(0.5, roundf(p.length / 4.0 * 2.0) / 2.0), id + " length units")
		assert_false(p.tiles.is_empty(), id + " covers tiles")


func test_end_frames_match_slope_bank_and_turn() -> void:
	for id: String in TrackCatalog.ids():
		var p: TrackPiece = TrackCatalog.piece(id)
		var n: int = p.rot.size()
		var q0: Vector4 = p.rot[0]
		var q1: Vector4 = p.rot[n - 1]
		var want0: Basis = TrackShapes.frame(0.0, TrackShapes.pitch(p.slope_in), TrackShapes.roll(p.bank_in))
		var want1: Basis = TrackShapes.frame(p.turn * PI * 0.5, TrackShapes.pitch(p.slope_out), TrackShapes.roll(p.bank_out))
		assert_true(_same_basis(Basis(Quaternion(q0.x, q0.y, q0.z, q0.w)), want0), id + " entry frame")
		var out: Basis = Basis(Quaternion(q1.x, q1.y, q1.z, q1.w))
		if p.family == "tilt":
			out = Basis(Vector3.RIGHT, -PI * 0.5) * out
		assert_true(_same_basis(out, want1), id + " exit frame")


## Samples are spaced evenly along the center line, and the curvature never
## jumps: it changes by less than 0.08 per meter per sample anywhere.
func test_samples_are_even_and_curvature_is_smooth() -> void:
	for id: String in TrackCatalog.ids():
		var p: TrackPiece = TrackCatalog.piece(id)
		var worst_gap: float = 0.0
		var worst_jump: float = 0.0
		for i: int in p.pos.size() - 1:
			worst_gap = maxf(worst_gap, absf(p.pos[i].distance_to(p.pos[i + 1]) - p.step))
			worst_jump = maxf(worst_jump, (p.curv[i + 1] - p.curv[i]).length())
		assert_true(worst_gap < 0.01, "%s samples uneven by %.4f m" % [id, worst_gap])
		assert_true(worst_jump < 0.08, "%s curvature jumps by %.4f" % [id, worst_jump])
		assert_true(p.curv[0].length() < 0.000001 and p.curv[p.curv.size() - 1].length() < 0.000001, id + " curvature is zero at both ends")


## Every pair that may follow each other meets with the same point, the same
## frame (direction and roll) and zero curvature on both sides.
func test_every_legal_pair_joins_smoothly() -> void:
	var pairs: int = 0
	for a_id: String in TrackCatalog.ids():
		var a: TrackPiece = TrackCatalog.piece(a_id)
		# The trapdoor meets the piece after it only once tipped (above).
		if a.family == "tilt":
			continue
		var sa: TrackSegment = TrackSegment.make(a, Vector2i(30, 30), 1, 60, false)
		var fa: Transform3D = sa.frame_at(sa.length)
		for b: TrackPiece in TrackCatalog.entering(a.slope_out, a.bank_out):
			var sb: TrackSegment = TrackSegment.make(b, sa.tile_out, sa.dir_out, sa.z_out, false)
			var fb: Transform3D = sb.frame_at(0.0)
			pairs += 1
			if fa.origin.distance_to(fb.origin) > 0.001 or not _same_basis(fa.basis, fb.basis):
				fail("%s then %s do not meet: %s %s" % [a_id, b.id, fa, fb])
			if sa.curvature_at(sa.length).length() > 0.000001 or sb.curvature_at(0.0).length() > 0.000001:
				fail("%s then %s have curvature at the join" % [a_id, b.id])
	print("    %d pieces, %d legal pairs joined" % [TrackCatalog.ids().size(), pairs])
	assert_true(pairs > 500, "pairs checked")


## Pieces built backward from the station end run toward it in train order:
## their last frame is the station's first, with the same slope and bank.
func test_pieces_built_backward_meet_the_station() -> void:
	var t: TrackRide = TrackRide.new()
	t.setup(RideDef.new(), Vector2i(30, 30), 40, 2, 6)
	var station: TrackSegment = t.segments[0]
	var f0: Transform3D = station.frame_at(0.0)
	var count: int = 0
	for p: TrackPiece in TrackCatalog.entering(0, 0):
		# The trapdoor is built from the front end only (TrackRide.fits).
		if p.family == "tilt":
			continue
		var seg: TrackSegment = t.make_segment(p, false)
		var f1: Transform3D = seg.frame_at(seg.length)
		count += 1
		assert_true(f1.origin.distance_to(f0.origin) < 0.001 and _same_basis(f1.basis, f0.basis), p.id + " meets the station's back end")
		assert_eq([seg.tile_out, seg.dir_out, seg.z_out, seg.slope_out, seg.bank_out], [station.tile_in, station.dir_in, station.z_in, 0, 0], p.id + " end state")
		assert_true(seg.reversed)
	# A piece that climbs walking away from the station falls for the trains.
	var climb: TrackSegment = t.make_segment(TrackCatalog.piece("slope_0_1"), false)
	assert_eq([climb.slope_in, climb.slope_out, climb.z_in, climb.z_out], [-1, 0, 43, 40])
	var lean: TrackSegment = t.make_segment(TrackCatalog.piece("bank_0_r1"), false)
	assert_eq([lean.bank_in, lean.bank_out], [-1, 0], "walking right is the trains' left")
	assert_true(count >= 10)


func test_ease_curves_end_at_one_with_flat_ends() -> void:
	assert_near(TrackShapes.smoother(0.5), 0.5)
	assert_near(TrackShapes.smoother_area(1.0), 0.5)
	assert_near(TrackShapes.ease_area(1.0, 0.25, 0.25), 1.0)
	assert_near(TrackShapes.ease_area(0.5, 0.3, 0.3), 0.5)
	# The slope solver hits the rise it was asked for: flat to gentle over 3
	# tiles (12 m) climbs exactly 3 m.
	var p: TrackPiece = TrackCatalog.piece("slope_0_1")
	assert_near(p.pos[p.pos.size() - 1].y, 3.0, 0.0001)
	assert_near(TrackCatalog.piece("slope_1_2").pos[TrackCatalog.piece("slope_1_2").pos.size() - 1].y, 12.0, 0.0001)
