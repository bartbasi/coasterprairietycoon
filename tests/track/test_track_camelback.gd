# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The camelback: one long crest from gentle up to gentle down, for the
## fast types, so a hill top floats riders. Its shape, how the builder
## reaches it, and a train over it against the hand numbers.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const G: float = 9.81
## The types fast enough for it: those with the extra long slopes.
const FAST: PackedStringArray = ["hyper_coaster", "hybrid_coaster", "launched_coaster", "vertical_drop_coaster", "outrider_coaster"]


## The pitch goes from up atan(0.5) = 0.4636 rad to down 0.4636 rad, 0.9273
## rad in all. Its rate of change (the bend) eases in over the first 30 % of
## the length, holds over the middle 40 % and eases out over the last 30 %
## (TrackShapes.ease_area with SLOPE_EASE 0.6), so the bend's area is
## 0.3 / 2 + 0.4 + 0.3 / 2 = 0.7 of length x peak:
##   peak = 0.9273 / (0.7 x L).
## L is 48 m of ground over the mean cos of the pitch, 50.78 m by the piece,
## so the peak is 0.9273 / 35.55 = 0.02609 /m, a radius of 38.3 m. The two
## long crest pieces (gentle to flat, flat to gentle) bend up to 0.0396 /m
## and meet at a flat point where the bend is zero.
## The top: an even arc of the same length would rise R (1 - cos 0.4636) =
## (50.78 / 0.9273) x 0.1056 = 5.78 m; two straight gentle slopes meeting at
## a point would rise 24 x 0.5 = 12 m. The eased crest lies between, 7.36 m.
func test_the_camelback_is_one_long_even_crest() -> void:
	var p: TrackPiece = TrackCatalog.piece("camelback")
	assert_not_null(p, "the piece")
	if p == null:
		return
	assert_eq(p.next_tile, Vector2i(12, 0), "twelve tiles")
	assert_eq(p.rise, 0, "ends as high as it starts")
	assert_eq([p.slope_in, p.slope_out, p.bank_in, p.bank_out], [1, -1, 0, 0], "gentle up to gentle down, level")
	assert_eq(p.family, "camelback")
	assert_eq(p.name, "Camelback")
	var peak: float = 0.0
	for c: Vector3 in p.curv:
		peak = maxf(peak, c.length())
	assert_near(peak, 2.0 * atan(0.5) / (0.7 * p.length), 0.0002, "the bend by the formula")
	assert_near(peak, 0.02609, 0.0002, "the bend")
	assert_near(p.curv[floori(p.curv.size() * 0.5)].length(), peak, 0.0002, "the top bends as hard as any point")
	assert_true(p.top > 5.78 and p.top < 12.0, "top %.2f m between the arc and the point" % p.top)
	assert_near(p.top, 7.36, 0.05, "the top")
	var long_peak: float = 0.0
	for c: Vector3 in TrackCatalog.piece("slope_1_0_long").curv:
		long_peak = maxf(long_peak, c.length())
	assert_true(peak < 0.7 * long_peak, "gentler than the long crest pieces")


## Riders over the top at a steady speed v are pressed into the seat by
## cos(pitch) - v^2 x bend / 9.81. The bend holds from 15.2 deg up to 15.2
## deg down (the ease in turns 0.15 / 0.7 = 21.4 % of the pitch: 0.4636 -
## 0.2143 x 0.9273 = 0.2649 rad), and the push is least at those ends, cos
## 0.9651 (0.004 g less just inside the ease, where the bend still holds but
## the pitch is steeper):
##   15 m/s: 0.9651 - 225 x 0.02609 / 9.81 = 0.9651 - 0.5984 = 0.367 g
##   19 m/s: 0.9651 - 361 x 0.002660 = 0.9651 - 0.9601 = 0.005 g, a float
##   25 m/s: 0.9651 - 625 x 0.002660 = 0.9651 - 1.6622 = -0.697 g, lifted
##   out of the seat, but short of the -1 g the ratings warn at.
func test_the_camelback_floats_riders_near_19_mps() -> void:
	var p: TrackPiece = TrackCatalog.piece("camelback")
	assert_near(p.forces(15.0).z, 0.367, 0.01, "15 m/s")
	assert_near(p.forces(19.0).z, 0.005, 0.01, "19 m/s")
	assert_near(p.forces(25.0).z, -0.697, 0.01, "25 m/s")
	assert_near(p.forces(19.0).x, 0.0, 0.001, "nothing sideways")


## The fast types get the camelback with their extra long slopes; it waits
## on research of those slopes where a type has them as research; the other
## types never see it. On anything but the gentle climb the builder first
## steps onto one. The element list names it.
func test_the_builder_reaches_the_camelback() -> void:
	var p: Park = Fx.park(64)
	var lib: DefLibrary = Fx.library()
	for id: String in FAST:
		assert_eq(TrackBuilder.family_state(p, lib.rides[id], "camelback"), "ok", id)
	for id: String in ["looping_coaster", "junior_coaster", "wooden_coaster", "inverted_coaster"]:
		assert_eq(TrackBuilder.family_state(p, lib.rides[id], "camelback"), "hidden", id)
	var hyper: RideDef = lib.rides["hyper_coaster"]
	assert_eq(TrackBuilder.choose(p, hyper, 1, 0, {"element": "camelback"}), "camelback", "on the gentle climb")
	assert_eq(TrackBuilder.choose(p, hyper, 1, 0, {"element": "camelback", "size": "large"}), "camelback", "one size")
	assert_eq(TrackBuilder.choose(p, hyper, 0, 0, {"element": "camelback"}), "slope_0_1", "climbs first")
	assert_eq(TrackBuilder.choose(p, hyper, -1, 0, {"element": "camelback"}), "slope_m1_0", "levels out first")
	assert_eq(TrackBuilder.choose(p, lib.rides["looping_coaster"], 1, 0, {"element": "camelback"}), "", "not a looping coaster's")
	# Research: a type that has the extra long slopes as research waits for
	# them before it gets the camelback.
	var locked: RideDef = RideDef.new()
	locked.id = hyper.id
	locked.track = hyper.track.duplicate(true)
	locked.track["families_research"] = ["xlong_slope"]
	var def: ScenarioDef = ScenarioDef.new()
	def.research = PackedStringArray(["xlong_slope"])
	p.scenario.def = def
	assert_eq(TrackBuilder.family_state(p, locked, "camelback"), "research", "waits on the slopes")
	p.research.done.append("xlong_slope")
	assert_eq(TrackBuilder.family_state(p, locked, "camelback"), "ok", "researched")
	# Built with the window's own steps, and named in its element list.
	var free: Park = Fx.park(64)
	var id: int = Fx.start(free, 4, 30, 0, 1, 6, "hyper_coaster")
	assert_true(id > 0, "station")
	if id == 0:
		return
	var names: PackedStringArray = PackedStringArray()
	for item: Dictionary in TrackBuilder.options(free, id, true)["elements"]:
		names.append(str(item["name"]))
	assert_true(names.has("Camelback"), "listed: %s" % ", ".join(names))
	var built: String = Fx.build(free, id, 0, 0, 0, "medium", "camelback")
	built += " " + Fx.build(free, id, 0, 0, 0, "medium", "camelback")
	assert_eq(built, "slope_0_1 camelback", "climb, then the crest")
	var e: Dictionary = free.rides.ride(id).track.end_state(true)
	assert_eq([int(e["slope"]), int(e["z"])], [-1, 3], "heading down at the height it started the crest")


## Mean rail height under the train: the train's height for its energy.
func _mean_height(t: TrackRide, tr: TrackTrain) -> float:
	var len: float = t.train_length()
	var sum: float = 0.0
	for k: int in 21:
		var w: float = 0.5 if k == 0 or k == 20 else 1.0
		sum += w * t.height_at_distance(tr.front - len * float(k) / 20.0)
	return sum / 20.0


## A train over the camelback against the hand numbers: one car, no
## friction, no drag. The chain lifts it to 27 m (flat to gentle 3 m, eleven
## gentle pieces 22 m, gentle to flat 2 m) and lets go at 6 m/s, the middle
## of the hyper's 4 to 8 m/s. The track drops to the ground, climbs flat to
## gentle (3 m) and goes into the camelback, whose top is 7.36 m above its
## ends: 10.36 m. With h the car's mean height:
##   v^2 = 6^2 + 2 x 9.81 x (27 - h)
## At the top, h = 10.36 m: v^2 = 36 + 19.62 x 16.64 = 362.5, v = 19.04 m/s,
## pressed into the seat by 1 - 362.5 x 0.02609 / 9.81 = 1 - 0.964 = 0.04 g:
## the float. The car's middle passes the top between ticks, so the test
## takes the tick nearest the top, as the loop test does.
func test_a_train_floats_over_the_camelback_by_the_hand_numbers() -> void:
	var p: Park = Fx.park(96)
	var ids: Array = ["slope_0_1:lift"]
	ids.append_array(Fx.times("slope_1_1:lift", 11))
	ids.append_array(["slope_1_0:lift", "slope_0_m1"])
	ids.append_array(Fx.times("slope_m1_m1", 11))
	ids.append_array(["slope_m1_0", "straight", "straight", "slope_0_1", "camelback", "slope_m1_0"])
	var r: Ride = Fx.layout(p, 4, 40, 0, ids, true, true, "hyper_coaster")
	assert_not_null(r, "built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_near(t.lift_speed, 6.0, 0.001, "the middle of 4 to 8 m/s")
	t.friction = 0.0
	t.drag = 0.0
	t.cars = 1
	t.reset_trains()
	t.start_test()
	var camel: int = -1
	for i: int in t.segments.size():
		if t.segments[i].piece == "camelback":
			camel = i
			break
	var start: float = t.segment_start(camel)
	var end: float = t.segment_start(camel + 1)
	var best_h: float = -1.0
	var mean_h: float = 0.0
	var top_speed: float = 0.0
	var top_g: float = 0.0
	var top_k: float = 0.0
	var least_g: float = 9.0
	for tick: int in 20 * 200:
		t.step()
		var tr: TrackTrain = t.trains[0]
		var mid: float = tr.front - 0.5 * t.train_length()
		if mid >= start and mid < end:
			least_g = minf(least_g, t.rider_g(0).x)
			var h: float = t.height_at_distance(mid)
			if h > best_h:
				best_h = h
				mean_h = _mean_height(t, tr)
				top_speed = tr.speed
				top_g = t.rider_g(0).x
				top_k = t.segments[camel].curvature_at(mid - start).length()
		if mid >= end:
			break
	print("    camelback: top %.3f m, k %.5f /m, %.3f m/s, %.3f g there, least %.3f g" % [best_h, top_k, top_speed, top_g, least_g])
	assert_near(best_h, 3.0 + TrackCatalog.piece("camelback").top, 0.05, "the train passed close to the top")
	var v2: float = 36.0 + 2.0 * G * (27.0 - mean_h)
	assert_near(top_speed, sqrt(v2), 0.05, "speed at the top")
	assert_near(top_speed, 19.04, 0.05, "the worked number")
	assert_near(top_g, 1.0 - v2 * top_k / G, 0.05, "g at the top")
	assert_true(top_g > -0.1 and top_g < 0.15, "a float, %.3f g" % top_g)
	assert_true(least_g > -0.2, "no ejection anywhere on it, least %.3f g" % least_g)
