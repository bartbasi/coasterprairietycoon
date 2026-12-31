# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Simple's way changed in the style (TrackLeads.follow_way, the finisher's
## RESHAPE candidate): the lead lays Simple's own way home again, and where a
## change of the style fits it lays that instead, keeping the way's tiles so
## Simple's way goes on after it as before. Gentle: a hill on a run of
## straights, a turn one size wider, a flat curve that leans. Wild: airtime
## hills, a lift and a drop, a turn one size tighter, a long descent made
## steep. Tried first and kept aside: taken when no lead comes to a finish
## of the style (QA ninth round, finding 4). Also the two lead fixes that
## came with it: a lead levels out as Simple's way does where the style's
## limits let no piece do it, and a Wild lead with no room ahead turns first.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const L: GDScript = preload("res://src/sim/track/track_leads.gd")
## Simple's calm limits for a player's part that pushes riders 0.3 g
## sideways, 1.8 g into the seat and 0.5 g at the least:
## calm_limits = (max(0.3, 0.6) + 0.05, max(1.8, 1.8) + 0.05,
## min(0.5, 0.2) - 0.05) = (0.65, 1.85, 0.15).
const CALM: Vector3 = Vector3(0.65, 1.85, 0.15)

var _p: Park = null


## A run of route items does what its pieces do, one after another (the
## sizes in TrackCatalog's header): three straights go three tiles on, no
## turn, no rise. The lowest hill is slope_0_1 (3 tiles, 3 m up), slope_1_0
## (2 tiles, 2 m), slope_0_m1 (2 tiles, 2 m down) and slope_m1_0 (3 tiles,
## 3 m): 10 tiles on, back at the same height. A medium curve's 3 by 3 tiles
## take in a straight before and after a small one's 2 by 2, so the two runs
## end on the same tile, heading the same way; a large curve's 5 by 5 the
## two straights each side of a medium one.
func test_a_change_keeps_the_way_s_tiles() -> void:
	assert_eq(L._shift(["straight", "straight", "straight"]), Vector4i(3, 0, 0, 0))
	assert_eq(L._shift(["slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0"]), Vector4i(10, 0, 0, 0))
	assert_eq(L._shift(["slope_0_1", "slope_1_0"]).w, 5, "3 + 2 m up")
	for hand: String in ["l", "r"]:
		var medium: Vector4i = L._shift(["curve_medium_" + hand])
		assert_eq(L._shift(["straight", "curve_small_" + hand, "straight"]), medium, "small with a straight each side, " + hand)
		assert_eq(L._shift(["straight", "straight", "curve_medium_" + hand, "straight", "straight"]), L._shift(["curve_large_" + hand]), "large, " + hand)
		assert_eq(medium.z, 1 if hand == "r" else 3, "a quarter turn")
	assert_eq(L._shift(["no_such_piece"]).x, -999, "an unknown piece never matches")


## A climb's mirror is the drop of the same height: the pieces the other way
## round, each slope turned over. The steep climb is slope_0_1 (3 m),
## slope_1_2 (12 m), slope_2_2 (8 m), slope_2_1 (8 m), slope_1_0 (2 m):
## 33 m; its drop slope_0_m1 (2 m), slope_m1_m2 (8 m), slope_m2_m2 (8 m),
## slope_m2_m1 (12 m), slope_m1_0 (3 m): 33 m. The long one keeps its long
## ends. A plain descent of 35 m (slope_0_m1, fifteen plain down slopes,
## slope_m1_0: 2 + 30 + 3 m over 2 + 15 + 3 = 20 tiles) is the steep drop
## 2 + 8 + 8 + 12 + 2 + 3 = 35 m over 2 + 2 + 1 + 3 + 1 + 3 = 12 tiles and 8
## straights after it: the same tiles, as _descent_change lays it (a = 15,
## n2 = (15 - 10) / 4 = 1, b = 15 - 10 - 4 = 1).
func test_a_climb_s_mirror_is_its_drop() -> void:
	assert_eq(L._mirror(["slope_0_1", "slope_1_1", "slope_1_0"]), ["slope_0_m1", "slope_m1_m1", "slope_m1_0"])
	var steep: Array = ["slope_0_1", "slope_1_2", "slope_2_2", "slope_2_1", "slope_1_0"]
	var down: Array = L._mirror(steep)
	assert_eq(down, ["slope_0_m1", "slope_m1_m2", "slope_m2_m2", "slope_m2_m1", "slope_m1_0"])
	assert_eq(L._shift(steep).w, 33, "3 + 12 + 8 + 8 + 2 m")
	assert_eq(L._shift(steep + down).w, 0, "down again")
	assert_eq(L._mirror(["slope_0_1_long", "slope_1_1", "slope_1_0_long:lift"]), ["slope_0_m1_long", "slope_m1_m1", "slope_m1_0_long"])
	var plain: Array = ["slope_0_m1"] + Fx.times("slope_m1_m1", 15) + ["slope_m1_0"]
	var made: Array = ["slope_0_m1", "slope_m1_m2", "slope_m2_m2", "slope_m2_m1", "slope_m1_m1", "slope_m1_0"]
	assert_eq(L._shift(plain), Vector4i(20, 0, 0, -35))
	assert_eq(L._shift(made), Vector4i(12, 0, 0, -35))
	assert_eq(L._shift(made + Fx.times("straight", 8)), L._shift(plain))


func test_a_curve_item_says_its_size_hand_and_lean() -> void:
	assert_eq(L._curve_parts("curve_small_l"), ["small", "l", false, 0])
	assert_eq(L._curve_parts("lean_curve_large_r_b2"), ["large", "r", true, 2])
	assert_eq(L._curve_parts("curve_tight_r"), ["tight", "r", false, 0])
	assert_eq(L._curve_parts("curve_medium_l_b1"), [], "banked: left as it is")
	assert_eq(L._curve_parts("curve_small_l:brake"), [], "with a modifier: left as it is")
	assert_eq(L._curve_parts("straight"), [])
	assert_true(L._run_item("straight") and L._run_item("straight:brake:75") and L._run_item("straight:brake"))
	assert_false(L._run_item("straight:lift") or L._run_item("slope_0_1"))


## A station at (2, 30) heading east, two straights, the test's lift hill up
## 13 m (slope_0_1 3 m, four plain slopes 8 m, slope_1_0 2 m) and down
## again (2 + 8 + 3 m), and a straight: 2 + 18 + 1 tiles, so the open end is
## at (29, 30), fast at the foot of a 13 m drop, with 35 tiles to the edge.
func _fast_end() -> Ride:
	_p = Fx.park()
	return Fx.layout(_p, 2, 30, 0, Fx.times("straight", 2) + Fx.hill(4) + ["straight"], false)


## Four straights out of the same station: slow, a few m/s.
func _slow_end() -> Ride:
	_p = Fx.park()
	return Fx.layout(_p, 2, 30, 0, Fx.times("straight", 4), false)


## A lead that follows way from r's open end in style, laid to its end in
## steps.
func _follow(r: Ride, style: int, lim: Vector3, way: Array) -> TrackLeads:
	var leads: TrackLeads = TrackLeads.new(_p, r, r.track.plan_copy(), style, 0, 1, 300.0, lim, {}, 1)
	leads.follow_way(way, 60)
	var guard: int = 0
	while not leads.step() and guard < 400:
		guard += 1
	print("    ", " | ".join(leads.trace), ": ", " ".join(leads.lead))
	return leads


## The trim brake speed the lead's first item is set to, in m/s, or -1.
static func _first_trim(leads: TrackLeads) -> float:
	if leads.lead.is_empty() or not leads.lead[0].begins_with("straight:brake:"):
		return -1.0
	return float(leads.lead[0].get_slice(":", 2)) / 10.0


## Gentle on thirty straights at the foot of the 13 m drop. By hand: the
## chain lets the train over the crest at v0, at most the type's 6 m/s
## (lift_max), so off the drop it has at most v^2 = v0^2 + 2 x 9.81 x 13 =
## 36 + 255 = 291, 17.1 m/s, less friction; the guess says about 16 m/s
## (printed). The guess reads a piece's forces at 1.05 times the speed,
## rounded up to a whole m/s (TrackBuilder._felt): at 16 m/s that is 17 m/s,
## where slope_0_1 pushes riders with more than 2.4 g, past Simple's calm
## 1.85 g. So no hill goes on by itself. On the chain, a trim first slows
## the train to the fastest speed the climb takes within 1.85 g
## (_element_speed, steps of 1 m/s): 12 m/s by that reading is 1.78 g, so
## the trim is set to 11.4 m/s or less (12 / 1.05), and the hill is the
## highest of 7 and 5 m whose foot stays within the limits too. Thirty
## straights take two such hills (10 tiles each, and the trims). Every piece
## of the lead keeps within the calm limits, and the lead keeps the way's
## tiles to its last piece, which joins the station and stays as Simple has
## it.
func test_gentle_lays_a_hill_on_the_chain_on_fast_straights() -> void:
	var r: Ride = _fast_end()
	assert_not_null(r, "built")
	if r == null:
		return
	var climb: TrackPiece = TrackCatalog.piece("slope_0_1")
	assert_true(climb.forces(16.0).y > CALM.y, "at 16 m/s slope_0_1 pushes %.2f g" % climb.forces(16.0).y)
	var way: Array = Fx.times("straight", 30)
	var leads: TrackLeads = _follow(r, TrackLeads.GENTLE, CALM, way)
	var v: float = leads.speeds[0] if not leads.speeds.is_empty() else 0.0
	print("    %.1f m/s at the open end" % v)
	assert_true(v > 12.0 and v < 17.1, "fast off the drop, slower than with no friction: %.1f" % v)
	assert_true(leads.seen >= 1, "a change a player sees: %s" % str(leads.changes))
	for change: String in leads.changes:
		assert_true(change.begins_with("hill ") and change.contains("on the chain"), change)
	var u: float = _first_trim(leads)
	assert_true(u > 0.0 and u <= 12.0 / 1.05, "a trim first, to 11.4 m/s or less: %.1f m/s" % u)
	assert_true(climb.forces(ceilf(u * 1.05)).y <= CALM.y, "slope_0_1 at %.1f m/s keeps within %.2f g" % [u, CALM.y])
	assert_true(leads.lead.has("slope_0_1:lift"), "the climb is on the chain")
	for felt: Vector3 in leads.felts:
		assert_true(felt.x <= CALM.x and felt.y <= CALM.y and felt.z >= CALM.z, "within the calm limits: %s" % felt)
	assert_eq(L._shift(Array(leads.lead)), L._shift(way.slice(0, 29)), "the way's tiles")
	assert_eq(leads.changed_from, 0, "the change starts at the open end")


## Where the train is too slow for any hill by itself (four straights out of
## the station, a few m/s), Wild climbs on the chain and drops, as high as
## the run's 29 tiles and the type's pieces let (LIFT_MOST 25 m at most),
## then trims or none at the end of the run. A drop of 10 m or more is wild.
## Gentle lays low hills on the chain with trims after each, down to
## Simple's speed there. Both keep the way's tiles, and the same lead comes
## again however often it is laid.
func test_a_slow_run_gets_a_lift_and_a_drop() -> void:
	var r: Ride = _slow_end()
	assert_not_null(r, "built")
	if r == null:
		return
	var way: Array = Fx.times("straight", 30)
	var wild: TrackLeads = _follow(r, TrackLeads.WILD, TrackFinisher.WILD_LIM, way)
	assert_true(not wild.changes.is_empty() and wild.changes[0].begins_with("lift and drop "), str(wild.changes))
	var h: int = int(wild.changes[0].get_slice(" ", 3)) if not wild.changes.is_empty() else 0
	assert_true(h >= 10, "a big drop: %d m" % h)
	assert_true(not wild.lead.is_empty() and wild.lead[0].begins_with("slope_0_1") and wild.lead[0].ends_with(":lift"), "the climb has the chain: %s" % str(wild.lead))
	assert_eq(L._shift(Array(wild.lead)), L._shift(way.slice(0, 29)), "the way's tiles")
	var again: TrackLeads = _follow(r, TrackLeads.WILD, TrackFinisher.WILD_LIM, way)
	assert_eq(again.lead, wild.lead, "the same lead again")
	var gentle: TrackLeads = _follow(r, TrackLeads.GENTLE, CALM, way)
	assert_true(not gentle.changes.is_empty() and gentle.changes[0].contains("on the chain"), str(gentle.changes))
	assert_eq(L._shift(Array(gentle.lead)), L._shift(way.slice(0, 29)), "the way's tiles")


## A way with nothing to change (no run of four straights, no turn to make
## wider or tighter) gives no lead, and one of Simple's pieces that does not
## go on as it is ends it with none: the finisher then goes on to the leads.
func test_nothing_to_change_is_no_lead() -> void:
	var r: Ride = _fast_end()
	assert_not_null(r, "built")
	if r == null:
		return
	var leads: TrackLeads = _follow(r, TrackLeads.GENTLE, CALM, ["straight", "straight", "straight"])
	assert_true(leads.lead.is_empty(), "three straights: nothing to change")
	assert_eq(leads.changed_from, -1)
	leads = _follow(r, TrackLeads.GENTLE, CALM, ["no_such_piece", "straight"])
	assert_true(leads.lead.is_empty(), "a piece that does not lay again")
	assert_true(" ".join(leads.trace).contains("does not lay again"), str(leads.trace))


## Ten m down a gentle slope and the end still slopes (slope_0_m1 2 m, four
## plain slopes 8 m), at about 14 m/s: slope_m1_0 levels it out and pushes
## riders with about 2.4 g there (16 m/s by the guess's reading, as above),
## past the calm 1.85 g, so no piece levels it out within the limits. The
## lead levels out with Simple's own piece as Simple's way does (level_with),
## counts it (own_from), and its own part starts after it.
func test_a_gentle_lead_levels_out_as_simple_s_way_does() -> void:
	_p = Fx.park()
	var r: Ride = Fx.layout(_p, 2, 30, 0, ["straight", "straight", "slope_0_1:lift"] + Fx.times("slope_1_1:lift", 4) + ["slope_1_0:lift", "slope_0_m1"] + Fx.times("slope_m1_m1", 4), false)
	assert_not_null(r, "built")
	if r == null:
		return
	assert_eq(int(r.track.end_state(true)["slope"]), -1, "still going down")
	var leads: TrackLeads = TrackLeads.new(_p, r, r.track.plan_copy(), TrackLeads.GENTLE, 0, 7, 300.0, CALM, {}, 1)
	leads.level_with = ["slope_m1_0", "straight"]
	assert_false(leads.step(), "the first step levels out")
	print("    ", " | ".join(leads.trace), ": ", " ".join(leads.lead))
	assert_eq(leads.own_from, 1, "one of Simple's pieces")
	assert_true(not leads.lead.is_empty() and leads.lead[0] == "slope_m1_0", str(leads.lead))
	assert_true(leads.trace.has("levels out as a way home does"), str(leads.trace))


## A Wild lead whose end has no room ahead for a climb and its drop turns
## first, to the side with more room, before its first block; on open
## ground it does not. Here the station's first tile is (30, 30), heading
## east, then two straights and the test's 9 m hill (3 + 2 + 2 tiles up,
## 2 + 2 + 3 down): the open end is at (52, 30), 12 tiles from the map's
## east edge, at the foot of a 9 m drop.
func test_a_wild_lead_with_no_room_ahead_turns_first() -> void:
	_p = Fx.park()
	var r: Ride = Fx.layout(_p, 30, 30, 0, Fx.times("straight", 2) + Fx.hill(2), false)
	assert_not_null(r, "built")
	if r == null:
		return
	var leads: TrackLeads = TrackLeads.new(_p, r, r.track.plan_copy(), TrackLeads.WILD, 0, 5, 300.0, TrackFinisher.WILD_LIM, {}, 1)
	assert_true(leads._room_ahead(TrackLeads.ROOM_AHEAD) < TrackLeads.ROOM_AHEAD, "little room ahead: %d" % leads._room_ahead(TrackLeads.ROOM_AHEAD))
	assert_false(leads.step(), "the first step")
	print("    ", " | ".join(leads.trace), ": ", " ".join(leads.lead))
	assert_true(" ".join(leads.trace).contains("first: room for"), str(leads.trace))
	_p = Fx.park()
	r = Fx.layout(_p, 2, 30, 0, Fx.times("straight", 4), false)
	leads = TrackLeads.new(_p, r, r.track.plan_copy(), TrackLeads.WILD, 0, 5, 300.0, TrackFinisher.WILD_LIM, {}, 1)
	assert_eq(leads._room_ahead(TrackLeads.ROOM_AHEAD), TrackLeads.ROOM_AHEAD, "room ahead")
	leads.step()
	assert_false(" ".join(leads.trace).contains("first: room for"), str(leads.trace))
