# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The leaning curves (TrackCatalog._lean_curves): the flat curve's line in
## the flat curve's tiles, leaning into the turn inside the piece. Their
## shape and forces by hand, which types may build them, the engineer's swap
## of a flat curve the train takes too hard, Close circuit at speed, and the
## track tool's hint for the ghost curve.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

## The medium curve by hand. The flat curve turns a quarter turn of 10 m plan
## radius, its heading easing in over the first quarter of its length and
## out over the last (TrackShapes.CURVE_EASE). The mean cos of that heading
## is 0.604716 (TrackShapes.turn_cos_mean), so it is 10 / 0.604716 =
## 16.5367 m long, and in its middle half it turns at (pi / 2) / (0.75 x
## 16.5367) = 0.126648 per meter (as a circle of 7.90 m).
const MEDIUM_BEND: float = 0.126648
const G: float = 9.81


## The roll of a sample's frame in radians, positive leaning right. With no
## pitch, TrackShapes.frame(heading, 0, roll) has right.y = -sin(roll) and
## up.y = cos(roll).
static func _roll(q: Vector4) -> float:
	var b: Basis = Basis(Quaternion(q.x, q.y, q.z, q.w))
	return atan2(-b.x.y, b.y.y)


## Every leaning curve has its flat curve's center line to the last bit: the
## same samples, length, curvature, tiles, heights and exit, so it fits
## wherever the flat one fits, and a swap moves no other piece. It enters and
## leaves level, and costs a little more than the flat curve (1.2 against
## 1.1) and less than the banked one (1.3, which needs two bank changes too).
func test_each_leaning_curve_has_its_flat_curves_line_and_tiles() -> void:
	var n: int = 0
	for size: String in ["small", "medium", "large"]:
		for hand: String in ["l", "r"]:
			var flat: TrackPiece = TrackCatalog.piece("curve_%s_%s" % [size, hand])
			for level: int in [1, 2]:
				var id: String = "lean_curve_%s_%s_b%d" % [size, hand, level]
				var p: TrackPiece = TrackCatalog.piece(id)
				assert_not_null(p, id)
				if p == null:
					continue
				n += 1
				assert_true(is_same(TrackCatalog.lean_curve_of(flat, level), p), id + ": the flat curve's leaning form")
				assert_eq(TrackCatalog.lean_level(p), level, id)
				assert_eq([p.family, p.size, p.hand, p.turn, p.next_tile, p.rise, p.slope_in, p.slope_out, p.bank_in, p.bank_out, p.element],
						["lean_curve", size, flat.hand, flat.turn, flat.next_tile, 0, 0, 0, 0, 0, ""], id)
				assert_eq([p.length, p.step, p.units, p.top, p.bottom], [flat.length, flat.step, flat.units, flat.top, flat.bottom], id + ": its measures")
				assert_true(p.pos == flat.pos, id + ": the same samples")
				assert_true(p.curv == flat.curv, id + ": the same curvature")
				assert_eq(p.tiles, flat.tiles, id + ": the same tiles and heights")
				var last: int = p.rot.size() - 1
				assert_true(p.rot[0].is_equal_approx(flat.rot[0]) and p.rot[last].is_equal_approx(flat.rot[last]), id + ": level at both ends")
				assert_true(p.cost_mult > flat.cost_mult and p.cost_mult < TrackCatalog.piece(flat.id + "_b1").cost_mult, id + ": priced between flat and banked")
	assert_eq(n, 12, "small, medium and large, left and right, two leans")
	assert_null(TrackCatalog.lean_curve_of(TrackCatalog.piece("curve_medium_r_b1"), 1), "a banked curve has none")
	assert_null(TrackCatalog.lean_curve_of(TrackCatalog.piece("curve_tight_r"), 1), "nor a tight one")
	assert_eq(TrackCatalog.lean_level(TrackCatalog.piece("curve_medium_r_b2")), 0, "a banked curve is no leaning curve")


## The lean grows from none at the entry to the full lean into the turn (30
## degrees at lean 1, 60 at lean 2) where the turn is tightest, holds over the
## middle half, and goes back to none at the exit. tan(lean) follows the
## curvature: at every sample tan(lean) / tan(full lean) is the curvature
## over the most curvature. It never steps back, and no step between two
## samples rolls more than 14 degrees. The small curve at lean 2 rolls
## fastest: it is 40 samples long and eases in over 10 of them, so t, the
## share of the ease, grows by 0.1 a sample, and its lean is
## atan(1.732 x smoother(t)). That grows fastest near t = 0.37, by 2.33
## radians for each whole t: 0.233 radians or 13.3 degrees a sample (13.0
## between the samples themselves). An inline roll turns about 8 a sample.
func test_the_lean_eases_in_and_out_with_the_turn() -> void:
	for size: String in ["small", "medium", "large"]:
		for hand: String in ["l", "r"]:
			for level: int in [1, 2]:
				var p: TrackPiece = TrackCatalog.piece("lean_curve_%s_%s_b%d" % [size, hand, level])
				var n: int = p.rot.size()
				var full: float = p.hand * TrackShapes.roll(level)
				assert_near(_roll(p.rot[0]), 0.0, 1.0e-6, p.id + " enters level")
				assert_near(_roll(p.rot[n - 1]), 0.0, 1.0e-6, p.id + " leaves level")
				assert_near(_roll(p.rot[n / 2]), full, 1.0e-5, p.id + " leans fully in the middle")
				var most_bend: float = 0.0
				for c: Vector3 in p.curv:
					most_bend = maxf(most_bend, c.length())
				var widest: float = 0.0
				var worst: float = 0.0
				var tan_full: float = tan(absf(full))
				for i: int in n:
					var lean: float = _roll(p.rot[i]) * p.hand
					assert_true(lean >= -1.0e-5, "%s leans into the turn at %d" % [p.id, i])
					worst = maxf(worst, absf(tan(lean) / tan_full - p.curv[i].length() / most_bend))
					if i > 0:
						var step: float = lean - _roll(p.rot[i - 1]) * p.hand
						widest = maxf(widest, absf(step))
						if i <= n / 2:
							assert_true(step >= -1.0e-5, "%s leans more up to the middle (%d)" % [p.id, i])
						else:
							assert_true(step <= 1.0e-5, "%s leans less after it (%d)" % [p.id, i])
				assert_true(worst < 1.0e-3, "%s: the lean follows the curvature (off by %f)" % [p.id, worst])
				assert_true(widest < deg_to_rad(14.0), "%s: rolls at most %.1f degrees a sample" % [p.id, rad_to_deg(widest)])


## The forces by hand on the medium curve, where it turns hardest (the
## middle half, MEDIUM_BEND = 0.126648 per meter). At v the flat curve pushes
## v^2 x bend / g sideways: at 12 m/s, 144 x 0.126648 / 9.81 = 1.859 g, past
## the 1.4 g warning. Leaning by a, the push toward the outside and the 1 g
## of the seat share out as (s cos a - sin a) sideways and (s sin a + cos a)
## into the seat, s being the flat push:
## lean 2 (60 degrees): (1.859 - 1.732) x 0.5 = 0.064 g sideways, and
##   1.859 x 0.866 + 0.5 = 2.110 g into the seat;
## lean 1 (30 degrees): (1.859 - 0.577) x 0.866 = 1.110 g sideways, and
##   1.859 x 0.5 + 0.866 = 1.796 g into the seat.
## At 6 m/s the flat push is 36 x 0.126648 / 9.81 = 0.465 g: lean 2 leans
## too far for that, and riders feel |0.465 - 1.732| x 0.5 = 0.634 g toward
## the inside, while lean 1 leaves |0.465 - 0.577| x 0.866 = 0.098 g. So the
## gentle lean is for slower trains and the steep one for fast ones: both are
## worth having. Because tan(lean) grows with the curvature, the push grows
## with the curvature too, so the most of it is where the turn is tightest.
## TrackPiece.forces rounds the speed up to a whole m/s.
func test_the_forces_by_hand() -> void:
	var flat: TrackPiece = TrackCatalog.piece("curve_medium_r")
	var steep: TrackPiece = TrackCatalog.piece("lean_curve_medium_r_b2")
	var gentle: TrackPiece = TrackCatalog.piece("lean_curve_medium_r_b1")
	var most_bend: float = 0.0
	for c: Vector3 in flat.curv:
		most_bend = maxf(most_bend, c.length())
	assert_near(most_bend, MEDIUM_BEND, 1.0e-5, "the medium curve's tightest turn")
	assert_near(flat.forces(12.0).x, 1.859, 0.001, "flat at 12 m/s")
	assert_near(steep.forces(12.0).x, 0.064, 0.001, "lean 2 at 12 m/s, sideways")
	assert_near(steep.forces(12.0).y, 2.110, 0.001, "lean 2 at 12 m/s, into the seat")
	assert_near(gentle.forces(12.0).x, 1.110, 0.001, "lean 1 at 12 m/s, sideways")
	assert_near(gentle.forces(12.0).y, 1.796, 0.001, "lean 1 at 12 m/s, into the seat")
	assert_near(steep.forces(6.0).x, 0.634, 0.001, "lean 2 at 6 m/s leans too far")
	assert_near(gentle.forces(6.0).x, 0.098, 0.001, "lean 1 at 6 m/s")
	# The left hand is the mirror.
	var left: TrackPiece = TrackCatalog.piece("lean_curve_medium_l_b2")
	assert_near(left.forces(12.0).x, steep.forces(12.0).x, 1.0e-9, "left as right")
	assert_near(left.forces(12.0).y, steep.forces(12.0).y, 1.0e-9, "left as right, into the seat")


## Types lean as far as their banks go, in the sizes they have: the looping
## coaster (banks 0 to 2, small to large) has all twelve; the junior coaster
## (banks 0 and 1, small and medium) the gentle lean in its two sizes; the
## wild mouse (no lean) none. Every type that lists the family can build it.
func test_types_lean_as_far_as_their_banks_go() -> void:
	var lib: DefLibrary = Fx.library()
	var p: Park = Fx.park()
	var count: Dictionary = {}
	for def_id: String in ["looping_coaster", "junior_coaster", "wild_mouse"]:
		var n: int = 0
		for size: String in ["small", "medium", "large"]:
			for hand: String in ["l", "r"]:
				for level: int in [1, 2]:
					if TrackBuilder.piece_allowed(p, lib.ride(def_id), TrackCatalog.piece("lean_curve_%s_%s_b%d" % [size, hand, level])):
						n += 1
		count[def_id] = n
	assert_eq(count, {"looping_coaster": 12, "junior_coaster": 4, "wild_mouse": 0})
	assert_true(TrackBuilder.piece_allowed(p, lib.ride("junior_coaster"), TrackCatalog.piece("lean_curve_medium_l_b1")), "the junior coaster's gentle lean")
	assert_false(TrackBuilder.piece_allowed(p, lib.ride("junior_coaster"), TrackCatalog.piece("lean_curve_medium_l_b2")), "not its steep one")
	var ids: Array = lib.rides.keys()
	ids.sort()
	var listed: int = 0
	for id: Variant in ids:
		var d: RideDef = lib.rides[id]
		if d.kind != "tracked" or not (d.track.get("families", []) as Array).has("lean_curve"):
			continue
		listed += 1
		assert_true(TrackBuilder.bank_allowed(d, 1) or TrackBuilder.bank_allowed(d, 2), "%s leans" % d.id)
		for why: String in TrackBuilder.unusable_families(d):
			assert_false(why.begins_with("lean_curve"), "%s: %s" % [d.id, why])
	assert_eq(listed, 31, "every coaster type that can lean")


## The builder picks a leaning curve as an element (TrackBuilder.choose,
## "lean_curve"): turn picks the hand, size the size, bank the lean, which
## falls back to 1 where the type has no steeper one. From a banked end it
## levels out first. There is no tight leaning curve.
func test_the_builder_picks_a_leaning_curve() -> void:
	var lib: DefLibrary = Fx.library()
	var p: Park = Fx.park()
	var looping: RideDef = lib.ride("looping_coaster")
	assert_eq(TrackBuilder.choose(p, looping, 0, 0, TrackBuilder.target(1, 0, 2, "medium", "lean_curve")), "lean_curve_medium_r_b2")
	assert_eq(TrackBuilder.choose(p, looping, 0, 0, TrackBuilder.target(1, 0, 1, "large", "lean_curve")), "lean_curve_large_r_b1")
	assert_eq(TrackBuilder.choose(p, looping, 0, 0, TrackBuilder.target(-1, 0, -2, "small", "lean_curve")), "lean_curve_small_l_b2")
	assert_eq(TrackBuilder.choose(p, looping, 0, 0, TrackBuilder.target(1, 0, 0, "medium", "lean_curve")), "lean_curve_medium_r_b1", "no lean asked: the gentle one")
	assert_eq(TrackBuilder.choose(p, lib.ride("junior_coaster"), 0, 0, TrackBuilder.target(1, 0, 2, "medium", "lean_curve")), "lean_curve_medium_r_b1", "the junior coaster leans to 1 at most")
	assert_eq(TrackBuilder.choose(p, looping, 0, 1, TrackBuilder.target(1, 0, 2, "medium", "lean_curve")), "bank_r1_0", "level out first")
	assert_eq(TrackBuilder.choose(p, looping, 1, 0, TrackBuilder.target(1, 0, 2, "medium", "lean_curve")), "slope_1_0", "and flat out first")
	assert_eq(TrackBuilder.choose(p, looping, 0, 0, TrackBuilder.target(1, 0, 2, "tight", "lean_curve")), "", "no tight one")
	assert_eq(TrackBuilder.choose(p, lib.ride("wild_mouse"), 0, 0, TrackBuilder.target(1, 0, 1, "small", "lean_curve")), "", "a type that cannot lean")
	assert_eq(TrackBuilder.family_name("lean_curve"), "Leaning curve")


## The looping coaster with its chain taken off rolls back on its climb.
## The engineer puts the chain back on its two climbs and the test passes,
## but the medium curve right at the foot of the 11 m drop throws riders
## sideways far past the 1.4 g limit (averaged), with no straight before it,
## so it cannot lean with bank changes beside it. In the same tiles the
## leaning curve takes it (lean 2, the force by hand in the test above):
## the first change after the pass. The test on the copy passes and the ride
## suits at least the fair share. The card's numbers are the real test's,
## the price is what is paid, no piece moves, and Undo puts it all back.
func test_the_engineer_swaps_a_flat_curve_for_a_leaning_one() -> void:
	var p: Park = Fx.park(96)
	p.finance.add(p, "L01", 100000000)
	var ids: Array = ["straight"] + Fx.hill(3) + ["curve_medium_r", "straight", "straight", "straight"]
	var r: Ride = Fx.layout(p, 30, 40, 0, ids, true, true, "looping_coaster")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	var at: int = ids.find("curve_medium_r") + 1
	assert_eq(r.track.segments[at].piece, "curve_medium_r", "the curve is piece %d" % (at + 1))
	for i: int in range(1, r.track.segments.size()):
		if r.track.segments[i].flags & TrackSegment.FLAG_LIFT != 0:
			assert_true(p.execute(TrackArea.track_modify(r.id, i, "", 0)).ok)
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no chain: " + r.test_fail)
	var before: PackedStringArray = PackedStringArray()
	for seg: TrackSegment in r.track.segments:
		before.append(seg.piece)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var whats: PackedStringArray = PackedStringArray()
	var words: PackedStringArray = PackedStringArray()
	for c: Dictionary in e.plan["changes"]:
		whats.append(str(c["what"]))
		words.append(str(c["words"]))
	assert_true(whats.has("lean_curve"), "a leaning curve: %s\n%s" % [whats, "\n".join(e.trace)])
	assert_true(words.has("Swap the curve on piece %d for a leaning curve." % (at + 1)), str(words))
	var after: Dictionary = e.plan["after"]
	assert_true(int(after["suits"]) >= TrackEngineer.fair_share(p, r.def), "suits the fair share: %s" % after)
	var cash: int = p.finance.cash
	var res: CommandResult = p.execute(e.plan["command"])
	assert_true(res.ok, "the plan runs: " + res.error)
	if not res.ok:
		return
	assert_eq(cash - p.finance.cash, int(e.plan["cost"]), "paid what the card said")
	assert_eq(r.track.segments[at].piece, "lean_curve_medium_r_b2", "the steep lean, in the curve's tiles")
	assert_eq(r.track.segments.size(), before.size(), "no piece more or less")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the real test passes: " + r.test_fail)
	assert_eq({"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": p.rides.suits_percent(r)}, after, "the card said what the test found")
	assert_true(r.track.last_lap().win_lat[at] < TrackRatings.G_LAT_LIMIT, "the curve within the limit now: %.2f g" % r.track.last_lap().win_lat[at])
	var back: CommandResult = p.execute(res.inverse[0])
	assert_true(back.ok, "undo: " + back.error)
	assert_eq(p.finance.cash, cash, "every cent back")
	var now: PackedStringArray = PackedStringArray()
	for seg: TrackSegment in r.track.segments:
		now.append(seg.piece)
	assert_eq(now, before, "every piece back")


## The train comes off the 11 m drop at about 13 m/s heading away, and Close
## must turn it round. A flat medium curve would push riders over 2 g there
## and a flat large one about 1.2 g, so the way home leans its curves inside
## their own tiles (lean curves only where the flat one would push past
## TrackCloser.LEAN_FREE), riders feel it no harder than the gentle limit,
## and the way builds and passes its test. The train comes home on its own
## speed, so the way has no chain.
func test_close_leans_its_curves_at_speed() -> void:
	var p: Park = Fx.park(96)
	var ids: Array = ["straight"] + Fx.hill(3) + Fx.times("straight", 6)
	var r: Ride = Fx.layout(p, 20, 40, 0, ids, false)
	assert_not_null(r, "built")
	if r == null:
		return
	var c: TrackCloser = TrackCloser.new(p, r.id)
	c.run_all()
	assert_false(c.route.is_empty(), "a way home: %s" % " | ".join(c.trace))
	var leaning: int = 0
	for item: String in c.route:
		if item.begins_with("lean_curve_"):
			leaning += 1
	assert_true(leaning > 0, "leaning curves on the way home: %s" % " ".join(c.route))
	assert_true(float(c.judged.get("g_lat", 9.0)) <= TrackCloser.GENTLE.x, "gentle sideways: %s" % c.judged)
	assert_eq(TrackCloser._lifts(c.route), 0, "no chain on the way home: %s" % " ".join(c.route))
	var res: CommandResult = p.execute(TrackBuilder.route_command(p, r.id, c.route))
	assert_true(res.ok and r.track.is_circuit_complete(), "builds and closes: " + res.error)
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)


## The track tool's hint on the ghost curve. Off the 11 m drop the train
## comes to the next piece at about 13 m/s, where the flat medium curve
## pushes riders past 1.4 g. The steep leaning curve takes it within the
## limit (the forces by hand above), the gentle one does not, and it costs
## the looping coaster's $42 a unit x (1.2 - 1.1) x 4 units more: the flat
## curve $184.80, so $184, the leaning one $201.60, so $201, and $17 more.
## use_lean_curve() picks it and the next Build builds it. A held Build
## stops before the too sharp curve, and goes on over a plain straight.
func test_the_tool_offers_the_leaning_curve_for_a_curve_too_sharp() -> void:
	var p: Park = Fx.park(96)
	var ids: Array = ["straight"] + Fx.hill(3) + ["straight"]
	var r: Ride = Fx.layout(p, 20, 40, 0, ids, false)
	assert_not_null(r, "built")
	if r == null:
		return
	var rig: Variant = Rig.new(p)
	var host: ToolHost = rig.host
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.select("turn", 0)
	track.refresh()
	assert_eq(str(track._ghost_cmd.get("piece", "")), "straight")
	assert_true(track.lean_hint().is_empty(), "no hint on a straight")
	assert_true(track.can_repeat(), "a held Build goes on over a straight")
	track.select("turn", 1)
	track.select("size", "medium")
	track.select("bank", 0)
	assert_eq(str(track._ghost_cmd.get("piece", "")), "curve_medium_r", "the flat medium curve")
	var feel: Dictionary = track.ghost_feel()
	assert_true(float(feel.get("g_lat", 0.0)) > TrackTool.MAX_G_LAT, "too sharp: %s" % feel)
	assert_false(bool(feel.get("lifted", true)), "the train gets here as built")
	assert_true(track.rough_piece(), "a rough piece")
	assert_false(track.can_repeat(), "a held Build stops before it")
	var hint: Dictionary = track.lean_hint()
	assert_eq(str(hint.get("lean", "")), "lean_curve_medium_r_b2", "the steep lean: %s" % hint)
	assert_true(bool(hint.get("cures", false)), "it takes the curve: %s" % hint)
	assert_true(float(hint.get("lean_g_lat", 9.0)) <= TrackTool.MAX_G_LAT, "within the limit")
	assert_eq(int(hint.get("cost", 0)), 20100, "$201")
	assert_eq(int(hint.get("more", 0)), 1700, "$17 more")
	assert_true(str(hint.get("text", "")).begins_with("Too sharp at "), str(hint.get("text", "")))
	assert_true(str(hint.get("text", "")).ends_with("A leaning curve takes it, for $17 more."), str(hint.get("text", "")))
	assert_true(track.use_lean_curve(), "picked")
	assert_eq(str(track._ghost_cmd.get("piece", "")), "lean_curve_medium_r_b2", "the ghost leans")
	assert_true(track.build(), "built")
	assert_eq(r.track.segments[r.track.front_count].piece, "lean_curve_medium_r_b2")
	assert_eq(str(track.selection.get("element", "")), "", "back to the curve picked before")
	rig.free_all()


## The hint is worked out once for the track and the ghost: the panel asks
## for it several times a refresh, and gets the same answer back. A park
## with no cash gets the same hint at the same price, $201 and $17 more
## than the flat curve: the cash is not why a piece does not take the
## curve, and Build says so when it is tapped.
func test_the_hint_is_kept_and_says_the_price_with_no_cash() -> void:
	var p: Park = Fx.park(96)
	var ids: Array = ["straight"] + Fx.hill(3) + ["straight"]
	var r: Ride = Fx.layout(p, 20, 40, 0, ids, false)
	assert_not_null(r, "built")
	if r == null:
		return
	p.finance.cash = 0
	var rig: Variant = Rig.new(p)
	var host: ToolHost = rig.host
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.select("turn", 1)
	track.select("size", "medium")
	track.select("bank", 0)
	assert_eq(str(track._ghost_cmd.get("piece", "")), "curve_medium_r", "the flat medium curve")
	var hint: Dictionary = track.lean_hint()
	assert_eq(str(hint.get("lean", "")), "lean_curve_medium_r_b2", "the steep lean: %s" % hint)
	assert_true(bool(hint.get("cures", false)), "it takes the curve, cash or not: %s" % hint)
	assert_eq(int(hint.get("cost", 0)), 20100, "$201")
	assert_eq(int(hint.get("more", 0)), 1700, "$17 more")
	assert_true(is_same(track.lean_hint(), hint), "the same answer, not worked out again")
	track.select("turn", 0)
	assert_true(track.lean_hint().is_empty(), "no hint on a straight")
	rig.free_all()


## Where the train stops on a climb with no chain before it gets to the
## ghost, the hint guesses for the ride with the chain on that climb, as
## Close circuit does (TrackCloser.lifted_copy).
func test_the_hint_guesses_with_the_chain_where_the_train_stops() -> void:
	var p: Park = Fx.park(96)
	var ids: Array = ["straight"] + Fx.hill(3, false) + ["straight"]
	var r: Ride = Fx.layout(p, 20, 40, 0, ids, false)
	assert_not_null(r, "built")
	if r == null:
		return
	var rig: Variant = Rig.new(p)
	var host: ToolHost = rig.host
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.select("turn", 1)
	track.select("size", "medium")
	track.select("bank", 0)
	assert_eq(str(track._ghost_cmd.get("piece", "")), "curve_medium_r", "the flat medium curve")
	assert_true(bool(r.track.guess(TrackCatalog.piece("curve_medium_r"))["stalls"]), "the train stops on the climb as built")
	var feel: Dictionary = track.ghost_feel()
	assert_true(bool(feel.get("lifted", false)), "guessed with the chain: %s" % feel)
	assert_true(float(feel.get("g_lat", 0.0)) > TrackTool.MAX_G_LAT, "too sharp then")
	assert_true(bool(track.lean_hint().get("lifted", false)), "the hint says so")
	assert_eq(str(track.lean_hint().get("lean", "")), "lean_curve_medium_r_b2")
	rig.free_all()
