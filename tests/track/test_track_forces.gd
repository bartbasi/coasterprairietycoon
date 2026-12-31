# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What a rider feels, against answers worked out by hand. The train is put
## on the track at a set speed with no acceleration, so only the formula
## g = (v^2 x curvature + gravity's pull) / 9.81 in the rail's frame is
## tested here; test_track_physics runs the trains.
##
## Signs: g is the push of the seat on the rider. Vertical is 1 sitting
## still. Sideways is positive when the seat pushes the rider to the right,
## as in a right turn, where the rider feels thrown to the left.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const G: float = 9.81


## A track with one piece after the station, on a flat park. The circuit is
## left open: rider_g() only needs the frames.
func _track(piece: String) -> TrackRide:
	var t: TrackRide = TrackRide.new()
	var d: RideDef = RideDef.new()
	d.track = {"cars_min": 1, "cars_max": 1, "trains_max": 1}
	t.setup(d, Vector2i(20, 20), 10, 1, 4)
	t.add_segment(t.make_segment(TrackCatalog.piece(piece), true), true)
	t.cars = 1
	t.trains = [TrackTrain.new()]
	return t


## Puts the middle of the one car train at a distance into piece 1.
func _ride_at(t: TrackRide, into: float, v: float) -> Vector2:
	var tr: TrackTrain = t.trains[0]
	tr.front = t.segment_start(1) + into + 0.5 * t.train_length()
	tr.speed = v
	tr.accel = 0.0
	return t.rider_g(0)


## A flat right curve, large size. The curve eases in and out over a quarter
## of its length each end at half strength on average, so the 90 degrees
## turn over 0.75 L at the full curvature k: k = (pi / 2) / (0.75 L). The
## catalog's large curve is L = 29.8 m long, so k = 1.5708 / 22.35 = 0.0703
## per meter, a radius of 14.2 m. At 12 m/s in the middle:
##   g_lat = v^2 k / 9.81 = 144 x 0.0703 / 9.81 = 1.03 g, the seat pushing
## the rider toward the inside of the bend (right). Vertical: just gravity,
## 1 g.
func test_a_flat_curve_pushes_out_by_v_squared_over_r() -> void:
	var t: TrackRide = _track("curve_large_r")
	var p: TrackPiece = TrackCatalog.piece("curve_large_r")
	var k: float = (PI / 2.0) / (0.75 * p.length)
	print("    large curve: L %.2f m, k %.4f /m, radius %.2f m" % [p.length, k, 1.0 / k])
	assert_near(p.length, 29.8, 0.05)
	var g: Vector2 = _ride_at(t, 0.5 * p.length, 12.0)
	assert_near(g.y, 144.0 * k / G, 0.01, "sideways")
	assert_near(g.y, 1.03, 0.01)
	assert_near(g.x, 1.0, 0.0001, "vertical")
	# Twice the speed, four times the push.
	var g2: Vector2 = _ride_at(t, 0.5 * p.length, 24.0)
	assert_near(g2.y, 4.0 * g.y, 0.0001)
	# A left curve pushes the other way.
	var left: Vector2 = _ride_at(_track("curve_large_l"), 0.5 * p.length, 12.0)
	assert_near(left.y, -g.y, 0.0001)
	# Small curve: L = 9.9 m, k = 1.5708 / 7.425 = 0.2116, at 8 m/s
	# 64 x 0.2116 / 9.81 = 1.38 g.
	var small: TrackPiece = TrackCatalog.piece("curve_small_r")
	var ks: float = (PI / 2.0) / (0.75 * small.length)
	assert_near(ks, 0.2116, 0.001)
	assert_near(_ride_at(_track("curve_small_r"), 0.5 * small.length, 8.0).y, 64.0 * ks / G, 0.01)


## A curve banked 60 degrees (bank 2) at the speed where the bank carries
## the whole push: v^2 k cos 60 = g sin 60, so v^2 = g tan 60 / k. For the
## large curve, v^2 = 9.81 x 1.7321 / 0.0703 = 241.8, v = 15.55 m/s. Then
## the rider feels nothing sideways and is pressed into the seat by
## 1 / cos 60 = 2 g.
func test_a_well_banked_curve_has_no_side_push() -> void:
	var p: TrackPiece = TrackCatalog.piece("curve_large_r_b2")
	var k: float = (PI / 2.0) / (0.75 * p.length)
	var v: float = sqrt(G * tan(PI / 3.0) / k)
	assert_near(v, 15.55, 0.05)
	var g: Vector2 = _ride_at(_track("curve_large_r_b2"), 0.5 * p.length, v)
	assert_near(g.y, 0.0, 0.01, "sideways")
	assert_near(g.x, 2.0, 0.01, "vertical")
	# Banked 30 degrees at the same speed it is only part carried:
	# (241.8 x 0.0703 x cos 30 - 9.81 sin 30) / 9.81 = (14.72 - 4.905) / 9.81
	# = 1.00 g sideways.
	var g1: Vector2 = _ride_at(_track("curve_large_r_b1"), 0.5 * p.length, v)
	assert_near(g1.y, (v * v * k * cos(PI / 6.0) - G * sin(PI / 6.0)) / G, 0.01)
	assert_near(g1.y, 1.0, 0.02)


## Standing still on a banked straight a rider leans with the track: gravity
## pulls down the slope of the seat by sin 30 = 0.5 g and into it by
## cos 30 = 0.87 g.
func test_standing_still_on_a_bank() -> void:
	var t: TrackRide = _track("straight_r1")
	var g: Vector2 = _ride_at(t, 2.0, 0.0)
	assert_near(g.x, cos(PI / 6.0), 0.0001)
	assert_near(absf(g.y), 0.5, 0.0001)


## Every legal pair at 20 m/s: the felt g just before the join and just
## after differ by no more than it changes from one sample to the next
## inside the pieces themselves, and never by more than 0.1 g.
func test_no_join_adds_a_jump_in_g() -> void:
	var v: float = 20.0
	var pairs: int = 0
	var worst: float = 0.0
	var worst_pair: String = ""
	for a_id: String in TrackCatalog.ids():
		var a: TrackPiece = TrackCatalog.piece(a_id)
		# The trapdoor meets the piece after it only once tipped, straight
		# down, where nobody rides through at speed: it lets go from rest.
		if a.family == "tilt":
			continue
		var ga: Vector2 = _felt(a, a.pos.size() - 1, v)
		var inner_a: float = (ga - _felt(a, a.pos.size() - 2, v)).length()
		for b: TrackPiece in TrackCatalog.entering(a.slope_out, a.bank_out):
			var gb: Vector2 = _felt(b, 0, v)
			var inner_b: float = (_felt(b, 1, v) - gb).length()
			var jump: float = (gb - ga).length()
			pairs += 1
			if jump > worst:
				worst = jump
				worst_pair = a_id + " then " + b.id
			assert_true(jump <= maxf(0.1, maxf(inner_a, inner_b)), "%s then %s: g jumps by %.3f at the join" % [a_id, b.id, jump])
	print("    %d pairs; the biggest change of g across a join is %.4f g (%s)" % [pairs, worst, worst_pair])


## g at one sample of a piece at a steady speed, in the piece's own frame.
func _felt(p: TrackPiece, i: int, v: float) -> Vector2:
	var q: Vector4 = p.rot[i]
	var b: Basis = Basis(Quaternion(q.x, q.y, q.z, q.w))
	var felt: Vector3 = p.curv[i] * (v * v) + Vector3(0.0, G, 0.0)
	return Vector2(felt.dot(b.y), felt.dot(b.x)) / G


## The force table the closing search uses gives the same numbers.
func test_piece_forces_match_the_hand_numbers() -> void:
	var p: TrackPiece = TrackCatalog.piece("curve_large_r")
	var k: float = (PI / 2.0) / (0.75 * p.length)
	assert_near(p.forces(12.0).x, 144.0 * k / G, 0.01)
	assert_near(TrackCatalog.piece("straight").forces(30.0).x, 0.0, 0.000001)
	assert_near(TrackCatalog.piece("bank_r1_r2").forces(0.0).x, sin(PI / 3.0), 0.0001)
