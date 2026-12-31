# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The pieces and rules added for the 17 new coaster types: the launch, the
## hanging coasters' clearance, research locks on types and track features,
## the builder's choice of sloped curves and the new elements, and what the
## new pieces cost. The shape of every piece (ends, frames, smooth bends,
## joins) is checked for the whole catalog in test_track_catalog.gd.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const G: float = 9.81
## The most the launch adds in one tick: 12 m/s^2 x 0.05 s.
const LAUNCH_TICK: float = TrackRide.LAUNCH_PUSH * TrackRide.TICK


## The launched coaster on the slice's flat map: six launch straights, a
## 15 m hill, brakes, a turnaround and the way home, closed by the search.
func _launch_ride(p: Park) -> Ride:
	var ids: Array = Fx.times("straight:launch", 6)
	ids.append_array(Fx.hill(5, false))
	ids.append_array(Fx.times("straight:brake", 11))
	ids.append_array(["curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 30))
	return Fx.layout(p, 10, 30, 0, ids, true, true, "launched_coaster")


func _index_of(t: TrackRide, piece: String, modifier_flag: int = 0) -> int:
	for i: int in t.segments.size():
		if t.segments[i].piece == piece and (modifier_flag == 0 or t.segments[i].flags & modifier_flag != 0):
			return i
	return -1


## Mean rail height under the train: the train's height for its energy.
func _mean_height(t: TrackRide, tr: TrackTrain) -> float:
	var len: float = t.train_length()
	var sum: float = 0.0
	for k: int in 21:
		var w: float = 0.5 if k == 0 or k == 20 else 1.0
		sum += w * t.height_at_distance(tr.front - len * float(k) / 20.0)
	return sum / 20.0


## The motors push at 12 m/s^2 (LAUNCH_PUSH) while any car is on a launch
## piece, up to the type's launch_default of 20 m/s, and override friction.
## With constant push a the step (v += a dt, then s += v dt) keeps
##   v^2 - v0^2 = 2 a (s - s0) - a dt (v - v0),
## so from where the front first meets the launch at v0, v^2 grows by
## 24 m/s^2 for each meter, less at most 12 x 0.005 x 20 = 1.2 m^2/s^2.
## The first tick on the launch already has up to one tick of push in it
## (12 x 0.05 = 0.6 m/s), so v0 there is at most 2.6 m/s. From the station
## tyres' 2 m/s, 20 m/s takes (20^2 - 2^2) / 24 = 16.5 m: inside the 24 m. The speed then
## holds at 20 m/s while the rear is still on the launch.
## With no friction and no drag the train then keeps v^2 / 2 + g h, so at the
## top of the 15 m hill, with h the train's mean height there:
##   v^2 = 20^2 - 2 x 9.81 x h; for h = 15, v = 10.28 m/s.
func test_a_launch_pushes_to_its_speed_by_the_hand_numbers() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _launch_ride(p)
	assert_not_null(r, "launched ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t.launch_speed, 20.0, "the type's launch_default")
	t.friction = 0.0
	t.drag = 0.0
	t.cars = 1
	t.reset_trains()
	t.start_test()
	var first: int = _index_of(t, "straight", TrackSegment.FLAG_LAUNCH)
	var launch_start: float = t.segment_start(first)
	var launch_end: float = t.segment_start(first + 6)
	var crest: int = _index_of(t, "slope_1_0")
	var v0: float = -1.0
	var s0: float = 0.0
	var worst: float = 0.0
	var fastest: float = 0.0
	var reached: float = -1.0
	var best_h: float = -1.0
	var crest_v: float = 0.0
	for tick: int in 20 * 60:
		t.step()
		var tr: TrackTrain = t.trains[0]
		if tr.front < launch_start:
			continue
		var rear: float = tr.front - t.train_length()
		if rear < launch_end:
			if v0 < 0.0:
				v0 = tr.speed
				s0 = tr.front
			elif tr.speed < 19.99:
				worst = maxf(worst, absf(tr.speed * tr.speed - v0 * v0 - 24.0 * (tr.front - s0)))
			elif reached < 0.0:
				reached = tr.front - launch_start
			fastest = maxf(fastest, tr.speed)
			continue
		var h: float = _mean_height(t, tr)
		if h > best_h:
			best_h = h
			crest_v = tr.speed
		elif tr.front > t.segment_start(crest + 2):
			break
	print("    launch: met at %.3f m/s, 20 m/s after %.2f m, off by at most %.3f m^2/s^2; crest %.3f m at %.3f m/s" % [v0, reached, worst, best_h, crest_v])
	assert_true(v0 > 1.0 and v0 <= 2.0 + LAUNCH_TICK, "about the station tyres' speed: %.3f" % v0)
	assert_true(worst < 1.5, "v^2 grows 24 a meter: off by %.3f" % worst)
	assert_near(fastest, 20.0, 0.001, "held at the launch speed, never over")
	assert_true(reached > 14.5 and reached < 19.0, "20 m/s after about 16.5 m: %.2f" % reached)
	assert_near(crest_v, sqrt(20.0 * 20.0 - 2.0 * G * best_h), 0.05, "speed over the crest")
	assert_near(best_h, 15.0, 0.3, "the crest at 15 m")


## The launch speed is saved; a save from before launches keeps the type's
## default; a value outside the type's range is refused and the default kept.
func test_the_launch_speed_saves_and_old_saves_keep_the_default() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = _launch_ride(p)
	assert_not_null(r, "launched ride built")
	if r == null:
		return
	var t: TrackRide = r.track
	t.launch_speed = 30.0
	var d: Dictionary = JSON.parse_string(JSON.stringify(t.to_dict(), "", true, true))
	var copy: TrackRide = TrackRide.new()
	copy.def = t.def
	assert_true(copy.from_dict(p, d), "the save loads")
	assert_eq(copy.launch_speed, 30.0, "saved and loaded")
	d.erase("launch_speed")
	var old: TrackRide = TrackRide.new()
	old.def = t.def
	assert_true(old.from_dict(p, d), "an older save loads")
	assert_eq(old.launch_speed, 20.0, "the default stays")
	d["launch_speed"] = 1.0e9
	var bad: TrackRide = TrackRide.new()
	bad.def = t.def
	assert_true(bad.from_dict(p, d), "the rest of the save loads")
	assert_eq(bad.launch_speed, 20.0, "a tampered speed is refused")


## Hanging coasters (inverted, swinging suspended, flying) carry their cars
## under the rail: the station's rail sits 4 m over the platform (the
## type's 4 m below the rail, rounded up to whole meters), the platform and
## the gates stay on the ground, and no piece may take the cars below it. A
## sit-down coaster's rail is on the platform.
func test_a_hanging_coaster_keeps_its_cars_off_the_ground() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 10, 30, 0, 1, 6, "inverted_coaster")
	assert_ne(id, 0, "inverted station built")
	var r: Ride = p.rides.ride(id)
	assert_eq(r.track.segments[0].z_in, 4, "rail 4 m up")
	assert_eq(r.base_z, 0, "platform on the ground")
	var dip: CommandResult = p.check(TrackArea.track_build(id, true, "slope_0_m1"))
	print("    a 3 m dip from the hanging station: ", dip.error)
	assert_false(dip.ok, "a 3 m dip would put the cars in the ground")
	for piece: String in ["slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0"]:
		var res: CommandResult = p.execute(TrackArea.track_build(id, true, piece))
		assert_true(res.ok, "up and back down to the station's rail: %s %s" % [piece, res.error])
	assert_false(p.check(TrackArea.track_build(id, true, "slope_0_m1")).ok, "and no lower")
	var sit: int = Fx.start(p, 10, 44, 0, 1, 6, "looping_coaster")
	assert_ne(sit, 0, "sit-down station built")
	assert_eq(p.rides.ride(sit).track.segments[0].z_in, 0, "a sit-down rail on the platform")


## A scenario's research list locks coaster types (the "research" error
## with the name) and track features (DESIGN 15.3). A type's own families
## come with it: only the families its def lists as research can lock. A
## park with no list locks nothing, so sandbox offers every finished piece.
func test_research_locks_types_and_track_features() -> void:
	var lib: DefLibrary = Fx.library()
	var p: Park = Fx.park(64)
	var def: ScenarioDef = ScenarioDef.new()
	def.research = PackedStringArray(["inverted_coaster", "vertical_loop", "block_brakes", "corkscrew"])
	p.scenario.def = def
	var start: CommandResult = p.check(TrackArea.track_start("inverted_coaster", 10, 30, 0, 1, 6))
	assert_eq(start.error, "research", "a locked type")
	assert_eq(str(start.data.get("name", "")), lib.rides["inverted_coaster"].name, "named")
	var cork: RideDef = lib.rides["corkscrew_coaster"]
	var loop: RideDef = lib.rides["looping_coaster"]
	assert_eq(TrackBuilder.family_state(p, cork, "vertical_loop"), "research", "a research family of the type")
	assert_eq(TrackBuilder.family_state(p, cork, "corkscrew"), "ok", "the type's own element comes with it")
	assert_eq(TrackBuilder.family_state(p, cork, "helix"), "ok", "not on this scenario's list")
	assert_eq(TrackBuilder.family_state(p, loop, "vertical_loop"), "ok", "the looping coaster's own loop")
	assert_eq(TrackBuilder.family_state(p, loop, "block_brakes"), "research")
	assert_eq(TrackBuilder.choose(p, cork, 0, 0, {"element": "vertical_loop", "turn": 1}), "", "the builder offers no locked piece")
	assert_eq(TrackBuilder.choose(p, cork, 0, 0, {"element": "corkscrew", "turn": 1}), "corkscrew_r")
	p.research.done.append("block_brakes")
	p.research.done.append("inverted_coaster")
	assert_eq(TrackBuilder.family_state(p, loop, "block_brakes"), "ok", "researched")
	assert_true(p.check(TrackArea.track_start("inverted_coaster", 10, 30, 0, 1, 6)).ok, "researched type")
	var free: Park = Fx.park(64)
	assert_eq(TrackBuilder.family_state(free, cork, "vertical_loop"), "ok", "no list, no lock")
	assert_eq(TrackBuilder.family_state(free, loop, "block_brakes"), "ok")
	assert_true(free.check(TrackArea.track_start("inverted_coaster", 10, 30, 0, 1, 6)).ok)


## Curves on a gentle slope (a gap in the builder before): asking to turn
## while climbing or diving gives the sloped curve of the size asked for.
## They never lean, so a lean asked for there is left out. No curves on
## steeper slopes.
func test_the_builder_turns_on_gentle_slopes() -> void:
	var p: Park = Fx.park(64)
	var loop: RideDef = Fx.library().rides["looping_coaster"]
	assert_eq(TrackBuilder.choose(p, loop, 1, 0, {"turn": 1, "slope": 1, "size": "medium"}), "curve_medium_r_up")
	assert_eq(TrackBuilder.choose(p, loop, -1, 0, {"turn": -1, "slope": -1, "size": "small", "bank": 1}), "curve_small_l_down")
	assert_eq(TrackBuilder.choose(p, loop, 1, 0, {"turn": 1, "slope": 1, "size": "large"}), "curve_large_r_up")
	assert_eq(TrackBuilder.choose(p, loop, 2, 0, {"turn": 1, "slope": 2}), "", "no curves on a steep slope")
	var junior: RideDef = Fx.library().rides["junior_coaster"]
	assert_eq(TrackBuilder.choose(p, junior, 1, 0, {"turn": 1, "slope": 1, "size": "large"}), "", "a size the type has not got")
	# Built for real: a climbing curve and its way back down meet the flat.
	var id: int = Fx.start(p, 10, 30, 0, 1)
	var built: String = Fx.build(p, id, 0, 1, 0)
	built += " " + Fx.build(p, id, 1, 1, 0)
	built += " " + Fx.build(p, id, 1, -1, 0)
	assert_false(built.contains("!"), "built: " + built)
	assert_true(built.contains("curve_medium_r_up"), "a climbing curve: " + built)


## The new elements come from choose() on the flat and level, and on a slope
## the builder first steps back to the flat.
func test_the_builder_offers_the_new_elements() -> void:
	var p: Park = Fx.park(64)
	var inv: RideDef = Fx.library().rides["inverted_coaster"]
	assert_eq(TrackBuilder.choose(p, inv, 0, 0, {"element": "corkscrew", "turn": 1}), "corkscrew_r")
	assert_eq(TrackBuilder.choose(p, inv, 0, 0, {"element": "inline_roll", "turn": -1}), "inline_roll_l")
	assert_eq(TrackBuilder.choose(p, inv, 0, 0, {"element": "half_loop", "turn": 1, "slope": 1}), "half_loop_up_r")
	assert_eq(TrackBuilder.choose(p, inv, 0, 0, {"element": "half_loop", "turn": -1, "slope": -1}), "half_loop_down_l")
	assert_eq(TrackBuilder.choose(p, inv, 1, 0, {"element": "corkscrew", "turn": 1}), "slope_1_0", "back to the flat first")
	var junior: RideDef = Fx.library().rides["junior_coaster"]
	assert_eq(TrackBuilder.choose(p, junior, 0, 0, {"element": "corkscrew", "turn": 1}), "", "not a junior coaster's element")
	var drop: RideDef = Fx.library().rides["vertical_drop_coaster"]
	assert_eq(TrackBuilder.choose(p, drop, 2, 0, {"slope": 3}), "slope_2_3", "steep to vertical")
	assert_eq(TrackBuilder.choose(p, drop, -3, 0, {"slope": -3}), "slope_m3_m3", "straight down")
	var loop: RideDef = Fx.library().rides["looping_coaster"]
	assert_eq(TrackBuilder.choose(p, loop, 2, 0, {"slope": 3}), "", "no vertical track on the looping coaster")


## Each new family's cost multiplier (ECONOMY 2.5: track price per unit x
## multiplier x length units, rounded down to the dollar; money is in
## cents). Worked: the vertical drop's track is $62 a unit, so a tight curve
## (1 unit, x 1.1) costs $68.20, rounded down to $68. Every new piece has a
## rail height range over each tile it crosses, upright or turned over (the
## boxes the world checks are built from those), and the elements that turn
## riders over mark it.
func test_the_new_pieces_cost_and_clear_what_they_should() -> void:
	var mults: Array = [["curve_tight_l", 1.1], ["curve_medium_r_up", 1.2], ["curve_large_l_down", 1.2],
		["corkscrew_r", 2.5], ["inline_roll_l", 2.5], ["half_loop_up_r", 2.5], ["half_loop_down_l", 2.5],
		["slope_2_3", 2.0], ["slope_m3_m3", 2.0]]
	var drop: RideDef = Fx.library().rides["vertical_drop_coaster"]
	var price: float = float(drop.track["track_price"])
	for pair: Array in mults:
		var piece: TrackPiece = TrackCatalog.piece(pair[0])
		assert_not_null(piece, pair[0])
		if piece == null:
			continue
		assert_near(piece.cost_mult, float(pair[1]), 0.0001, "%s multiplier" % pair[0])
		assert_eq(TrackArea.piece_cost(drop, piece, ""), floori(price * piece.cost_mult * piece.units / 100.0 + 1.0e-6) * 100, "%s cost" % pair[0])
		assert_false(piece.tiles.is_empty(), "%s has a clearance volume" % pair[0])
		for tile: PackedFloat64Array in piece.tiles:
			assert_true(tile[3] >= tile[2] or tile[5] >= tile[4], "%s: rail heights over each tile" % pair[0])
	assert_eq(TrackArea.piece_cost(drop, TrackCatalog.piece("curve_tight_l"), ""), 6800, "the worked example")
	for id: String in ["corkscrew_r", "inline_roll_l", "half_loop_up_r"]:
		var inverted: bool = false
		for tile: PackedFloat64Array in TrackCatalog.piece(id).tiles:
			inverted = inverted or tile[5] >= tile[4]
		assert_true(inverted, "%s turns riders over" % id)


## Long slope changes: the tall types get them when the large size is
## picked, and the tallest (hyper, vertical drop, launched, hybrid,
## outrider) get the extra long ones first. Types without them, or another
## size, keep the plain ones. A long piece has twice the tiles and twice the
## height of the plain piece, so the bend is half as sharp; an extra long
## one four times, a quarter as sharp.
func test_long_slope_changes_for_the_fastest_types() -> void:
	var p: Park = Fx.park(64)
	var lib: DefLibrary = Fx.library()
	var hyper: RideDef = lib.rides["hyper_coaster"]
	var loop: RideDef = lib.rides["looping_coaster"]
	var junior: RideDef = lib.rides["junior_coaster"]
	assert_eq(TrackBuilder.choose(p, hyper, -1, 0, {"slope": 0, "size": "large"}), "slope_m1_0_xlong")
	assert_eq(TrackBuilder.choose(p, hyper, -2, 0, {"slope": 0, "size": "large"}), "slope_m2_m1_xlong")
	assert_eq(TrackBuilder.choose(p, hyper, 0, 0, {"slope": 2, "size": "large"}), "slope_0_1_xlong")
	assert_eq(TrackBuilder.choose(p, hyper, 0, 0, {"slope": -1, "size": "large"}), "slope_0_m1_long", "no extra long one there")
	assert_eq(TrackBuilder.choose(p, hyper, -1, 0, {"slope": 0, "size": "medium"}), "slope_m1_0", "another size")
	assert_eq(TrackBuilder.choose(p, loop, -1, 0, {"slope": 0, "size": "large"}), "slope_m1_0_long", "long only")
	assert_eq(TrackBuilder.choose(p, junior, -1, 0, {"slope": 0, "size": "large"}), "slope_m1_0", "no long pieces")
	for id: String in ["slope_0_1", "slope_1_2", "slope_m2_m1", "slope_m1_0"]:
		var plain: TrackPiece = TrackCatalog.piece(id)
		var xlong: TrackPiece = TrackCatalog.piece(id + "_xlong")
		assert_not_null(xlong, id + "_xlong")
		if xlong == null:
			continue
		assert_eq(xlong.next_tile, plain.next_tile * 4, id + ": four times the tiles")
		assert_eq(xlong.rise, plain.rise * 4, id + ": four times the height")
		assert_eq(xlong.family, "xlong_slope")
		var k_plain: float = 0.0
		var k_xlong: float = 0.0
		for c: Vector3 in plain.curv:
			k_plain = maxf(k_plain, c.length())
		for c: Vector3 in xlong.curv:
			k_xlong = maxf(k_xlong, c.length())
		assert_near(k_xlong, 0.25 * k_plain, 0.05 * k_plain, id + ": a quarter as sharp")
	for id: String in ["slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "slope_1_2", "slope_2_1", "slope_m1_m2", "slope_m2_m1"]:
		var plain: TrackPiece = TrackCatalog.piece(id)
		var long: TrackPiece = TrackCatalog.piece(id + "_long")
		assert_not_null(long, id + "_long")
		if long == null:
			continue
		assert_eq(long.next_tile, plain.next_tile * 2, id + ": twice the tiles")
		assert_eq(long.rise, plain.rise * 2, id + ": twice the height")
		assert_eq(long.family, "long_slope")
		var k_plain: float = 0.0
		var k_long: float = 0.0
		for c: Vector3 in plain.curv:
			k_plain = maxf(k_plain, c.length())
		for c: Vector3 in long.curv:
			k_long = maxf(k_long, c.length())
		assert_near(k_long, 0.5 * k_plain, 0.05 * k_plain, id + ": half as sharp")


## Each tall type can pull out of a full height drop at 4.5 g or less with
## its longest pieces at the foot. The worst case is a drop with no losses:
## v = sqrt(2 x 9.81 x H) at the foot, H the type's height limit (hyper
## 100 m: 44.3 m/s). The pull-out's sharpest bend k gives 1 + v^2 x k / 9.81
## (TrackPiece.forces, no averaging). A plain gentle to flat piece bends at
## about 0.053 per meter: 1 + 44.3^2 x 0.053 / 9.81 = 11.6 g on a hyper; the
## extra long one a quarter of that bend, 3.7 g.
func test_full_height_drops_pull_out_within_limits() -> void:
	var lib: DefLibrary = Fx.library()
	for id: String in ["wooden_coaster", "outrider_coaster", "looping_coaster", "flying_coaster", "inverted_coaster", "standup_coaster",
			"corkscrew_coaster", "suspended_coaster", "hyper_coaster", "launched_coaster", "hybrid_coaster", "vertical_drop_coaster"]:
		var t: Dictionary = lib.rides[id].track
		var families: Array = t["families"]
		var suffix: String = "_xlong" if families.has("xlong_slope") else ("_long" if families.has("long_slope") else "")
		assert_ne(suffix, "", id + " has long slope pieces")
		var v: float = sqrt(2.0 * 9.81 * float(t["max_height"]))
		for piece_id: String in ["slope_m2_m1", "slope_m1_0"]:
			var g: float = TrackCatalog.piece(piece_id + suffix).forces(v).y
			assert_true(g <= 4.5, "%s: %s%s at %.1f m/s gives %.2f g" % [id, piece_id, suffix, v, g])
