# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"

## How a Wild lead (TrackLeads) climbs and what it does where a block does
## not go in: a climb from the lowest rail, a climb on the launch for a type
## with no chain, trim brakes before a climb the train comes to too fast,
## the same lead again found at no cost, and the way home after a wild lead
## (TrackCloser) without the gentle search.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var _p: Park = null


## Four straights out of a station on open ground, from (20, 30) heading
## east, so the open end is at (30, 30), of type def_id.
func _open(def_id: String = "looping_coaster") -> Ride:
	_p = Fx.park()
	return Fx.layout(_p, 20, 30, 0, Fx.times("straight", 4), false, true, def_id)


## A Wild lead of plan 0 (lift, drop, helix, air, element), blocks of it.
func _leads(r: Ride, blocks: int = 5) -> TrackLeads:
	return TrackLeads.new(_p, r, r.track.plan_copy(), TrackLeads.WILD, 0, blocks, 300.0, TrackFinisher.WILD_LIM, {}, 1)


static func _run(leads: TrackLeads) -> void:
	var guard: int = 0
	while not leads.step() and guard < 100:
		guard += 1
	print("    ", " | ".join(leads.trace), ": ", " ".join(leads.lead))


## The highest rail of a lead's pieces over the open end, in m.
static func _climbed(r: Ride, leads: TrackLeads) -> float:
	var t: TrackRide = TrackFinisher.with_lead(r.track.plan_copy(), leads.lead)
	var z0: float = float(r.track.end_state(true)["z"])
	var top: float = z0
	for i: int in range(r.track.front_count + 1, t.front_count + 1):
		top = maxf(top, float(t.segments[i].top))
	return top - z0


## The junior type may span 16 m, lowest rail to highest. The open end is at
## the ground (0 m), on the copy's lowest rail, so the climb may go to 16 m
## less 4 m spare: 12 m, and plain climbs go up in odd heights (3 + 2 a tile
## + 2 m), so 11 m. The old count took the height from the station's top,
## not the rail, and left no room for a climb at all. Wild climbs 9 m at
## least where the type allows that (LIFT_LEAST).
func test_a_small_type_climbs_from_its_lowest_rail() -> void:
	var r: Ride = _open("junior_coaster")
	assert_not_null(r, "built")
	if r == null:
		return
	var leads: TrackLeads = _leads(r, 1)
	assert_eq(leads._climb_top(TrackLeads.LIFT_MOST), 12, "12 m of room")
	_run(leads)
	assert_true(leads.lead.has("slope_0_1:lift"), "up on the chain: %s" % leads.lead)
	var up: int = 0
	for item: String in leads.lead:
		var p: TrackPiece = TrackCatalog.piece(item.get_slice(":", 0))
		if p != null and item.ends_with(":lift"):
			up += p.rise
	assert_eq(up, 11, "11 m up the chain")


## A type with no chain climbs on its launch. The storm launch type has no
## chain and launches at 26 m/s by default. A launched train gets over a top
## h m up with CREST_MIN (4 m/s) to spare, by the same guess as a hill (0.85
## of its v^2): h = (0.85 x 26^2 - 4^2) / (2 x 9.81) = (574.6 - 16) / 19.62
## = 28.5 m, so the climb may go as high as the type's room allows, under
## that. Where the climb's first slope pushes too hard at that speed, the
## launch alone goes in: a launch is wild by itself.
func test_a_type_with_no_chain_climbs_on_its_launch() -> void:
	var r: Ride = _open("storm_launch")
	assert_not_null(r, "built")
	if r == null:
		return
	assert_near(r.track.launch_speed, 26.0, 0.001, "launches at 26 m/s")
	var leads: TrackLeads = _leads(r, 1)
	assert_eq(TrackBuilder.family_state(_p, leads._def, "chain_lift") == "ok", false, "no chain")
	_run(leads)
	assert_true(leads.lead.size() >= 2, "something went in: %s" % leads.trace)
	if leads.lead.size() < 2:
		return
	assert_eq(leads.lead[0], "straight:launch", "the launch first")
	assert_eq(leads.lead[1], "straight:launch", "two launch straights")
	var top: float = _climbed(r, leads)
	assert_true(top <= 28.5, "no higher than the launch gets over: %.1f m" % top)


## A climb the train comes to too fast for the Wild limits gets trim brakes
## before it (_put_trimmed, as _lift and _drop lay their pieces; a long
## climb, where the type has one, may go in without). v is the slowest
## whole m/s at which the foot of a plain climb
## (slope_0_1) pushes riders past 4.0 g up by the guess, and the train comes
## at v + 1. _element_speed finds the fastest speed a whole m/s step under
## that which keeps the foot within the limit, u, and the trims are set to
## it. Each trim takes 2 x BRAKE_DECEL x 4 m = 40 off v^2 and the first also
## half a train more (5 x 15 m = 75): from v + 1 to u that is one or two.
func test_a_fast_climb_gets_trims_first() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var leads: TrackLeads = _leads(r, 1)
	var foot: TrackPiece = TrackCatalog.piece("slope_0_1")
	var v: float = 10.0
	while v < 40.0 and leads._felt_of(foot, Vector4(v * v, 0.0, 0.0, 1.0e9), Vector4(v * v, 0.0, 0.0, 1.0e9)).y <= TrackFinisher.WILD_LIM.y:
		v += 1.0
	print("    slope_0_1 past 4.0 g from %.0f m/s" % v)
	assert_true(v < 40.0, "too much at some speed")
	var come: float = v + 1.0
	leads._states[leads._states.size() - 1] = Vector4(come * come, 0.0, 0.0, 1.0e9)
	var u: float = leads._element_speed(foot)
	assert_true(u > 0.0 and u < v, "a slower speed for it: %.1f" % u)
	# The tallest plain climb there is room for (3 + 2 a tile + 2 m): the
	# chain holds the train at its crest, so only its foot is too fast.
	var h: int = leads._climb_top(TrackLeads.LIFT_MOST)
	h = h if h % 2 == 1 else h - 1
	var ids: Array = ["slope_0_1"]
	@warning_ignore("integer_division")
	for k: int in (h - 5) / 2:
		ids.append("slope_1_1")
	ids.append("slope_1_0")
	var ok: bool = leads._put_trimmed(TrackLeads._lifted(ids))
	print("    ", leads._why, ": ", " ".join(leads.lead))
	assert_true(ok, "the climb goes in")
	if not ok:
		return
	assert_true(leads.lead[0].begins_with("straight:brake:"), "trims first: %s" % leads.lead)
	assert_eq(TrackBuilder.trim_of(leads.lead[0]), floori(u * 10.0), "set to %.1f m/s" % u)
	var n: int = 0
	while n < leads.lead.size() and leads.lead[n].begins_with("straight:brake:"):
		n += 1
	assert_true(n >= 1 and n <= TrackLeads.ELEMENT_TRIMS, "one to three: %d" % n)
	assert_eq(leads.lead[n], "slope_0_1:lift", "then the climb")


## The half plan lays the same lead as the whole plan when no block after
## the half went in: last_block_in() is then under the half. That is how the
## finisher knows it is the same lead again without laying it (TrackFinisher
## _same).
func test_the_same_lead_is_known_without_laying_it_again() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var whole: TrackLeads = _leads(r, 5)
	_run(whole)
	var last: int = whole.last_block_in()
	assert_true(last >= 0, "a block went in")
	for b: int in whole.blocks_in:
		assert_true(b <= last, "the last one is the highest")
	for half: int in range(last + 1, 6):
		var part: TrackLeads = _leads(r, half)
		_run(part)
		assert_eq(part.lead, whole.lead, "with %d blocks the same lead" % half)
	if last >= 1:
		var less: TrackLeads = _leads(r, last)
		_run(less)
		assert_ne(less.lead, whole.lead, "without the last block that went in, another")


## After a wild lead the way home goes to the quick search, then straight to
## the trims search, with no gentle search between (skip_gentle), and the
## quick search keeps to quick_most nodes.
func test_the_way_home_after_a_wild_lead_skips_the_gentle_search() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var leads: TrackLeads = _leads(r, 5)
	_run(leads)
	assert_false(leads.lead.is_empty(), "a lead")
	var start: TrackRide = TrackFinisher.with_lead(r.track.plan_copy(), leads.lead)
	var c: TrackCloser = TrackCloser.new(_p, r.id, true, false, start)
	c.quick_most = TrackFinisher.WILD_QUICK
	c.skip_gentle = true
	var guard: int = 0
	while not c.step(1000000) and guard < 1000:
		guard += 1
	print("    ", c.how, " ", c.why, ": ", "; ".join(c.trace))
	for line: String in c.trace:
		assert_false(line.begins_with("gentle"), "no gentle search: %s" % line)
		if line.begins_with("quick"):
			var spent: int = int(line.get_slice(" ", 1))
			assert_true(spent <= TrackFinisher.WILD_QUICK, "quick within its nodes: %s" % line)


## A Wild block that is in the way on both hands, with nothing else left to
## try for it, tries again MOVE_ON (2) straights further on, once. Ten
## straights out of the station, so the open end, at (36, 30) heading east,
## is clear of the tiles kept free near the platform. Scenery 6 m high fills
## five rows on each side of the open end's row for twelve tiles on (scenery
## is not kept clear like a path, only not hit), so no turn fits either way
## there or two straights on, and the straights between go in. The turn is
## tried on both hands, then two straights go in, then the turn is tried on
## both hands again, and that is all. The train comes at 6 m/s, so no turn
## is too fast for it.
func test_a_block_in_the_way_moves_on_two_straights_once() -> void:
	_p = Fx.park()
	var r: Ride = Fx.layout(_p, 20, 30, 0, Fx.times("straight", 10), false)
	assert_not_null(r, "built")
	if r == null:
		return
	var id: int = 9000
	for x: int in range(36, 48):
		for y: int in [25, 26, 27, 28, 29, 31, 32, 33, 34, 35]:
			id += 1
			_p.world.add_element(Vector2i(x, y), World.EL_SCENERY, id, 0, 6)
	var leads: TrackLeads = _leads(r, 1)
	leads._words = ["turn"]
	leads._plan_words = PackedStringArray(["turn"])
	leads._block_of = PackedInt32Array([0])
	leads._states[leads._states.size() - 1] = Vector4(36.0, 0.0, 0.0, 1.0e9)
	_run(leads)
	var words: PackedStringArray = PackedStringArray()
	for line: String in leads.trace:
		if line.begins_with("turn") and line.contains("(in the way)"):
			words.append("turn")
		elif line.begins_with("straight:2 in"):
			words.append("straight:2")
	assert_eq(" ".join(words), "turn turn straight:2 turn turn", "both hands, two straights on, both hands again: %s" % [leads.trace])


## A climb is laid a try a step (TrackLeads._climb_part), so no step does
## too much: on ride 101 of the beginner set one step tried 173 pieces of
## climbs before one went in, 17 ms on the dev PC. Here the train comes to
## the climb at the first whole m/s from 14 up at which the first climbs do
## not go in (they push too hard even with trims), and the lead must be the
## one the whole list tried in one go lays: the first try that goes in. Each
## step tries one climb, so no step tries more pieces than the longest try
## with its trims.
func test_a_climb_is_tried_a_step_at_a_time() -> void:
	var r: Ride = _open()
	assert_not_null(r, "built")
	if r == null:
		return
	var v: float = 14.0
	while v <= 34.0:
		var whole: TrackLeads = _leads(r, 1)
		whole._states[whole._states.size() - 1] = Vector4(v * v, 0.0, 0.0, 1.0e9)
		var tries: Array = whole._climb_tries("lift")
		var at: int = -1
		var longest: int = 0
		for k: int in tries.size():
			longest = maxi(longest, (tries[k][1] as Array).size() + TrackLeads.ELEMENT_TRIMS)
			if at < 0 and (whole._put_trimmed(tries[k][1]) if bool(tries[k][0]) else whole._put(tries[k][1])):
				at = k
		if at > 0:
			var sliced: TrackLeads = _leads(r, 1)
			sliced._states[sliced._states.size() - 1] = Vector4(v * v, 0.0, 0.0, 1.0e9)
			var steps: int = 0
			var most: int = 0
			while not sliced.trace.size() > 0 or not sliced.trace[sliced.trace.size() - 1].begins_with("lift"):
				var before: int = sliced.fits
				sliced.step()
				steps += 1
				most = maxi(most, sliced.fits - before)
				if steps > 100:
					break
			print("    at %.0f m/s: climb %d of %d goes in, in %d steps, %d pieces tried at most in one; %s" % [v, at + 1, tries.size(), steps, most, sliced.trace[sliced.trace.size() - 1]])
			assert_eq(" ".join(sliced.lead), " ".join(whole.lead), "the same climb as the whole list")
			assert_eq(steps, at + 2, "a step to level, then a try a step")
			assert_true(most <= 2 * longest, "no step tries more than one climb: %d" % most)
			assert_eq(sliced.trace.size(), 1, "one line for the block: %s" % [sliced.trace])
			return
		v += 1.0
	fail("no speed from 14 to 34 m/s at which the first climb does not go in")


## Wild plan 1 (lift, turn, drop, ...) on a type with tight curves: the turn
## at the crest is a tight one, as a mouse takes its hairpins, where a
## looping coaster, with none, takes a large one. At the crest the chain
## lets the train over at the type's chain speed, 4 m/s at most here
## (lift_max). The tight curve's radius is a tile or less, about 2 m, so it
## pushes riders sideways with at most v^2 / (r g) = 16 / (2 x 9.81) = 0.8 g,
## within the Wild 1.2 g.
func test_a_wild_turn_at_the_crest_is_tight_on_a_mouse() -> void:
	var r: Ride = _open("wild_mouse")
	assert_not_null(r, "built")
	if r == null:
		return
	var leads: TrackLeads = TrackLeads.new(_p, r, r.track.plan_copy(), TrackLeads.WILD, 1, 2, 300.0, TrackFinisher.WILD_LIM, {}, 1)
	_run(leads)
	var tight: int = -1
	for i: int in leads.lead.size():
		if leads.lead[i].begins_with("curve_tight_"):
			tight = i
			break
	var climbed: bool = false
	for i: int in maxi(tight, 0):
		climbed = climbed or leads.lead[i].ends_with(":lift")
	assert_true(tight > 0 and climbed, "a tight turn after the climb: %s" % leads.lead)
	if tight > 0:
		assert_true(leads.felts[tight].x <= TrackFinisher.WILD_LIM.x, "within the Wild limits: %s" % leads.felts[tight])
	r = _open("looping_coaster")
	leads = TrackLeads.new(_p, r, r.track.plan_copy(), TrackLeads.WILD, 1, 2, 300.0, TrackFinisher.WILD_LIM, {}, 1)
	_run(leads)
	for item: String in leads.lead:
		assert_false(item.begins_with("curve_tight_"), "no tight curves on a looping coaster: %s" % leads.lead)
