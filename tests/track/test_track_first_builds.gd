# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A first coaster the way a new player builds it by hand: a turn out of the
## station, a climb without the chain, a drop, turns home. It must end in a
## running coaster with a tap or two: the station's tyres carry the train
## through the turn, the failed test names the climb and offers the chain
## on all of it, a train that comes in too fast gets brakes on the straights
## before the station, and the closing search finds a way home from any
## height the builder's pieces leave.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## Built from a station heading east, it closes on its last piece: two
## straights and a banked U-turn out of the station, a 13 m climb with no
## chain (3 + 4 x 2 + 2), the same drop (2 + 4 x 2 + 3), and level turns of
## every size home.
const FIRST: Array = ["straight", "straight", "bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0",
	"slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0",
	"straight", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "curve_small_r", "curve_large_l", "curve_medium_r",
	"curve_large_r", "straight", "curve_small_l"]
## The climb's pieces in FIRST, by segment (the station is segment 0).
const CLIMB: Array = [7, 8, 9, 10, 11, 12]


## The first coaster on a fresh flat park: [park, ride], or [] when it does
## not build. With lift the climb has the chain.
func _first(lift: bool, pieces: int = -1) -> Array:
	var p: Park = Fx.park(64)
	var ids: Array = FIRST.duplicate() if pieces < 0 else FIRST.slice(0, pieces)
	if lift:
		for k: int in CLIMB:
			if k - 1 < ids.size():
				ids[k - 1] = str(ids[k - 1]) + ":lift"
	var r: Ride = Fx.layout(p, 30, 30, 0, ids, false)
	assert_not_null(r, "the layout builds")
	if r == null:
		return []
	if pieces < 0:
		assert_true(r.track.is_circuit_complete(), "its last piece closes it")
	return [p, r]


## The platform pushes a train to 2 m/s until its rear leaves, and rolling
## friction (0.12 m/s^2) would stop it after 2^2 / (2 x 0.12) = 16.7 m. The
## straights and the U-turn before the climb are 4 + 4 + 4 + 16.5 + 16.5 + 4
## = 49 m, so without help the train would stand in the turn. The station's
## tyres reach along level track to the first climb: the guess has the train
## there at 2 m/s, and with the chain on the climb it gets over the top.
func test_the_stations_tyres_carry_a_train_through_a_turn() -> void:
	var made: Array = _first(false, 6)
	if made.is_empty():
		return
	var r: Ride = made[1]
	assert_near(r.track.end_speed(), 2.0, 0.01, "at 2 m/s where the climb starts")
	var lifted: Array = _first(true)
	if lifted.is_empty():
		return
	var lr: Ride = lifted[1]
	Fx.run_test(lifted[0], lr.id)
	assert_false(lr.test_fail.contains("stalled") or lr.test_fail.contains("rolled back"), lr.test_fail)


## A climb with no chain: the train rolls back from it, the reason names a
## piece of the climb, and the fix puts the chain on the whole climb, all
## six pieces, as track_modify commands. The test then gets past it.
func test_a_rollback_names_the_climb_and_the_fix_lifts_all_of_it() -> void:
	var made: Array = _first(false)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	Fx.run_test(p, r.id)
	assert_true(r.test_fail.contains("rolled back") or r.test_fail.contains("stalled"), r.test_fail)
	assert_true(CLIMB.has(r.track.hazard_segment), "names the climb: piece %d, %s" % [r.track.hazard_segment, r.test_fail])
	assert_true(r.test_fail.contains("without a chain lift"), r.test_fail)
	var fix: Array[Dictionary] = TrackArea.lift_climb(p, r.id, r.track.hazard_segment)
	assert_eq(fix.size(), CLIMB.size(), "the chain on every piece of the climb")
	for c: Dictionary in fix:
		assert_true(CLIMB.has(int(c["segment"])), str(c))
		assert_true(p.execute(c).ok, str(c))
	assert_eq(TrackArea.lift_climb(p, r.id, CLIMB[0]).size(), 0, "nothing left to lift")
	Fx.run_test(p, r.id)
	assert_false(r.test_fail.contains("chain"), "past the climb now: " + r.test_fail)


## After the 13 m drop the train reaches about 16 m/s and keeps most of it
## on the level way home, so it comes into the station too fast. The fix
## puts trim brakes on the two straights of that level run nearest the
## station (the last straight and the one at the foot of the drop), and
## then the lap passes. Brakes at 6 m/s keep the small curves gentle:
## 6^2 / 6 m = 6 m/s^2, about 0.6 g.
func test_a_train_too_fast_at_the_station_gets_brakes_before_it() -> void:
	var made: Array = _first(true)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	Fx.run_test(p, r.id)
	assert_true(r.test_fail.contains("too fast"), r.test_fail)
	var fix: Array[Dictionary] = TrackArea.station_brakes(p, r.id)
	assert_eq(fix.size(), 2, "two straights")
	var at: Array = []
	for c: Dictionary in fix:
		at.append(int(c["segment"]))
		assert_eq(str(c["modifier"]), "brake")
		assert_true(p.execute(c).ok, str(c))
	assert_true(at.has(27) and at.has(19), "the straights before the station: %s" % [at])
	Fx.run_test(p, r.id)
	assert_eq(r.test_fail, "", "the lap passes")
	assert_true(r.intensity > 0 and r.intensity < 600, "rides gently enough: I %d" % r.intensity)
	print("    first coaster: E %d I %d N %d %s; %s" % [r.excitement, r.intensity, r.nausea, r.why, Fx.describe(r.track.measurements)])


## Long slope changes (built by default for types that have them) climb an
## even number of meters: 6 + 5 x 2 + 4 = 20 m here, and a large U-turn
## leaves the end 20 m above the station in a corner of the map, as in the
## track tool's own test. Every plain run of slopes from flat to flat drops
## 2 + 2 a + 3 m, an odd number, so the way down takes at least two runs
## (four of 5 m, or 5 + 15), and near the corner it winds: the first search
## needed 7214 nodes, past the 5000 it may use from low down. From 12 m up
## or more it may use 4000 more.
func test_close_circuit_from_high_up_in_a_corner() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = ["slope_0_1_long:lift"] + Fx.times("slope_1_1:lift", 5) + ["slope_1_0_long:lift", "curve_large_r", "curve_large_r"]
	var r: Ride = Fx.layout(p, 6, 8, 0, ids, false)
	if r == null:
		return
	assert_eq(int(r.track.end_state(true)["z"]) - r.track.segments[0].z_in, 20, "20 m up")
	var t0: int = Time.get_ticks_msec()
	var route: Dictionary = TrackBuilder.close_circuit(p, r.id)
	print("    from 20 m up: %d pieces in %d ms" % [(route.get("commands", []) as Array).size(), Time.get_ticks_msec() - t0])
	assert_false(route.is_empty(), "a way home")
	if not route.is_empty():
		assert_true(p.execute(route).ok, "it builds")
		assert_true(r.track.is_circuit_complete(), "and closes")


## The builder's guess names where the train stops (stall_at), so the tool
## can point at it: the ghost piece itself (front_count + 1) when the ghost
## is the climb, and the built climb for every piece after it. A 3 m climb
## with no chain stalls a train the tyres leave at 2 m/s (see
## test_track_estimate.gd), and the chain on the climb it names clears it.
func test_the_guess_names_where_the_train_stops() -> void:
	var made: Array = _first(false, 6)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var ghost: Dictionary = TrackBuilder.estimate(p, TrackArea.track_build(r.id, true, "slope_0_1"))
	assert_true(bool(ghost["stalls"]), "the climb stalls")
	assert_eq(int(ghost["stall_at"]), 7, "on the ghost")
	for id: String in ["slope_0_1", "slope_1_1"]:
		assert_true(p.execute(TrackArea.track_build(r.id, true, id)).ok, id)
	var after: Dictionary = TrackBuilder.estimate(p, TrackArea.track_build(r.id, true, "slope_1_1"))
	assert_true(bool(after["stalls"]), "still stalls")
	var at: int = int(after["stall_at"])
	assert_true(at == 7 or at == 8, "on the built climb: %d" % at)
	var fix: Array[Dictionary] = TrackArea.lift_climb(p, r.id, at)
	assert_eq(fix.size(), 2, "both climbing pieces")
	for c: Dictionary in fix:
		assert_true(p.execute(c).ok, str(c))
	var lifted: Dictionary = TrackBuilder.estimate(p, TrackArea.track_build(r.id, true, "slope_1_1"))
	assert_false(bool(lifted["stalls"]), "with the chain it climbs")
	assert_eq(int(lifted["stall_at"]), -1)


## The one tap repair (TrackArea.repair): after the rollback, the chain on
## the six climbing pieces as one track_batch, priced by Park.check() first:
## each piece costs what it would with the chain, the difference charged.
## One undo takes all six back and refunds it (the ride has never opened, so
## in full). The fault is kept through a save. After the next test, too fast
## into the station, the repair is two trim brakes; after that the lap
## passes and there is nothing to repair.
func test_one_tap_repairs_lead_to_a_running_coaster() -> void:
	var made: Array = _first(false)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	Fx.run_test(p, r.id)
	var fix: Dictionary = TrackArea.repair(p, r.id)
	assert_eq(str(fix.get("label", "")), "Make this climb a lift", r.test_fail)
	assert_eq(int(fix.get("pieces", 0)), CLIMB.size())
	if fix.is_empty():
		return
	var price: int = 0
	for k: int in CLIMB:
		var piece: TrackPiece = TrackCatalog.piece(r.track.segments[k].piece)
		price += TrackArea.piece_cost(r.def, piece, "lift") - TrackArea.piece_cost(r.def, piece, "")
	var check: CommandResult = p.check(fix["command"])
	assert_true(check.ok, "it can be paid: %s" % check.error)
	assert_eq(check.cost, price, "the price shown first")
	var reloaded: TrackRide = TrackRide.new()
	reloaded.def = r.track.def
	assert_true(reloaded.from_dict(p, JSON.parse_string(JSON.stringify(r.track.to_dict(), "", true, true))), "the save loads")
	assert_eq(int(reloaded.fail_hazard), int(r.track.fail_hazard), "the fault is kept through a save")
	var cash: int = p.finance.cash
	var res: CommandResult = p.execute(fix["command"])
	assert_true(res.ok, "one action")
	assert_eq(p.finance.cash, cash - price, "charged")
	for k: int in CLIMB:
		assert_true(r.track.segments[k].flags & TrackSegment.FLAG_LIFT != 0, "chain on piece %d" % k)
	assert_eq(res.inverse.size(), 1, "one undo")
	assert_true(p.execute(res.inverse[0]).ok, "the undo")
	assert_eq(p.finance.cash, cash, "refunded")
	for k: int in CLIMB:
		assert_true(r.track.segments[k].flags & TrackSegment.FLAG_LIFT == 0, "chain off piece %d" % k)
	assert_true(p.execute(fix["command"]).ok, "again")
	Fx.run_test(p, r.id)
	var brakes: Dictionary = TrackArea.repair(p, r.id)
	assert_eq(str(brakes.get("label", "")), "Add brakes before the station", r.test_fail)
	if brakes.is_empty():
		return
	assert_true(p.execute(brakes["command"]).ok, "the brakes")
	Fx.run_test(p, r.id)
	assert_eq(r.test_fail, "", "the lap passes")
	assert_true(TrackArea.repair(p, r.id).is_empty(), "nothing to repair")


## A batch of modifier changes is that alone, each piece once. A finish
## (TrackFinisher) is the one exception: on a track not yet closed, the chain
## first, then pieces off the front and the way home; never a change between
## them, and never on a piece the batch takes off.
func test_a_batch_does_not_mix_modifier_changes_with_building() -> void:
	var made: Array = _first(false)
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var lift: Dictionary = TrackArea.track_modify(r.id, 7, "lift", 0)
	assert_false(p.check(TrackArea.track_batch(r.id, [lift, lift])).ok, "the same piece twice")
	assert_false(p.check(TrackArea.track_batch(r.id, [lift, TrackArea.track_remove_last(r.id, true)])).ok, "mixed, on a closed circuit")
	assert_true(p.check(TrackArea.track_batch(r.id, [lift])).ok, "alone")
	var part: Array = _first(false, 14)
	if part.is_empty():
		return
	var q: Park = part[0]
	var s: Ride = part[1]
	var chain: Dictionary = TrackArea.track_modify(s.id, 7, "lift", 0)
	var off: Dictionary = TrackArea.track_remove_last(s.id, true)
	var build: Dictionary = TrackArea.track_build(s.id, true, "slope_m1_m1", "", 0)
	assert_true(q.check(TrackArea.track_batch(s.id, [chain, off, build])).ok, "a finish: the chain, a piece off, a piece on")
	assert_false(q.check(TrackArea.track_batch(s.id, [off, chain, build])).ok, "a change between them")
	var top: Dictionary = TrackArea.track_modify(s.id, 14, "lift", 0)
	assert_false(q.check(TrackArea.track_batch(s.id, [top, off, build])).ok, "a change on a piece that comes off")
