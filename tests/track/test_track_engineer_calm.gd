# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The park engineer calms a coaster that passed its test but that fewer
## guests would ride than his fair share (TrackEngineer.can_calm). He offers
## a plan only when it passes and suits at least 10 points more guests, and
## at least 10 percent. Same fee, same command (marked calm), same undo.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const CLOVER: String = "junior_coaster_clover_hop"


## A park with money and a coaster built east from (20, 40), closed by Close
## circuit and tested. lean false: the type has no leaning curves in this
## park's own library. [park, ride], or [] with a failure.
func _tested(def_id: String, ids: Array, lean: bool = true) -> Array:
	var p: Park
	if lean:
		p = Fx.park(128)
	else:
		var lib: DefLibrary = DefLoader.new().load_all()
		var d: RideDef = lib.ride(def_id)
		var families: Array = (d.track.get("families", []) as Array).duplicate()
		families.erase("lean_curve")
		d.track["families"] = families
		p = Park.new(lib, 11)
		p.world.setup(128, 128, 0)
		p.world.set_owned_rect(Rect2i(0, 0, 128, 128), true)
		p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	var r: Ride = Fx.layout(p, 20, 40, 0, ids, true, true, def_id)
	assert_not_null(r, def_id + ": built and closed")
	if r == null:
		return []
	Fx.run_test(p, r.id)
	return [p, r]


## A wild mouse that passes but that no guest would ride: a 9 m lift, a
## drop, then two small flat curves taken at about 15 m/s, each after
## straights where brakes fit, and Close circuit home. The first curve's
## sideways push is v^2 / r: 15^2 / 4.5 m = 50 m/s^2, about 5 g, far past
## the 1.4 g riders take well (TrackRatings.G_LAT_LIMIT), so intensity is at
## its top, 15.00, and it suits 0 % of guests (RideMath.suits_percent). Brakes
## on the straights before the curves cure it.
func _mouse() -> Array:
	return _tested("wild_mouse", Fx.hill(2) + Fx.times("straight", 4) + ["curve_small_r"] + Fx.times("straight", 3) + ["curve_small_r"])


## A hybrid coaster with four flat curves right after its drop, too sharp at
## its speed: leaning curves in their place cure it.
func _hybrid() -> Array:
	return _tested("hybrid_coaster", Fx.hill(2) + ["curve_medium_r", "curve_small_r", "curve_small_r", "curve_small_l"])


## The piece ids of a ride's track, in ride order.
func _pieces(r: Ride) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for seg: TrackSegment in r.track.segments:
		out.append(seg.piece)
	return out


## True when the words say nothing about failing or passing a test: the
## ride passed.
func _calm_words(text: String) -> bool:
	var low: String = text.to_lower()
	return not low.contains("fail") and not low.contains("pass")


## The ride's ratings as the card after the change shows them.
func _ratings(p: Park, r: Ride) -> Dictionary:
	return {"excitement": r.excitement, "intensity": r.intensity, "nausea": r.nausea, "suits": maxi(p.rides.suits_percent(r), 0)}


## can_calm, one condition at a time. A passed coaster at 0 % may be calmed.
## Not: no park, no ride, a flat ride, a line, a scenic ride, a ride with no
## ratings (-1), one that suits the fair share or more, one that is open,
## one that needs a test, one changed since its test, one whose test
## failed. can_help stays for failed tests only. Opening a ride needs gates
## and paths; the check reads only its state, so the state is set here, and
## so are the other fields no layout can give a coaster that passed.
func test_who_the_engineer_may_calm() -> void:
	assert_false(TrackEngineer.can_calm(null, 1), "no park")
	var got: Array = _mouse()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "it passes: " + r.test_fail)
	assert_eq(p.rides.suits_percent(r), 0, "no guest would ride it: I %d N %d" % [r.intensity, r.nausea])
	assert_eq(TrackEngineer.fair_share(p, r.def), 15, "the wild mouse's fair share")
	assert_true(TrackEngineer.can_calm(p, r.id), "passed, 0 %, below 15 %")
	assert_false(TrackEngineer.can_help(p, r.id), "the repair is for a failed test only")
	assert_false(TrackEngineer.can_calm(p, r.id + 1000), "no such ride")
	var i: int = r.intensity
	var n: int = r.nausea
	r.intensity = -1
	assert_false(TrackEngineer.can_calm(p, r.id), "no ratings")
	r.intensity = 250
	r.nausea = 300
	assert_eq(p.rides.suits_percent(r), 100, "every guest")
	assert_false(TrackEngineer.can_calm(p, r.id), "at the fair share or more")
	r.intensity = i
	r.nausea = n
	r.state = Ride.State.OPEN
	assert_false(TrackEngineer.can_calm(p, r.id), "open")
	r.state = Ride.State.CLOSED
	r.needs_test = true
	assert_false(TrackEngineer.can_calm(p, r.id), "needs a test")
	r.needs_test = false
	r.track.line = true
	assert_false(TrackEngineer.can_calm(p, r.id), "a line")
	r.track.line = false
	assert_true(TrackEngineer.can_calm(p, r.id), "all put back")
	# Changed since its test: the lift's speed.
	var limits: Vector2i = TrackArea.speed_limits(r.def, "lift")
	var other: int = limits.x if TrackArea.speed_of(r.track, "lift") != limits.x else limits.y
	assert_true(p.execute(TrackArea.track_speed(r.id, "lift", other)).ok, "the lift's speed changed")
	assert_false(TrackEngineer.can_calm(p, r.id), "changed since its test")
	# A failed test: the chain off.
	for k: int in range(1, r.track.segments.size()):
		if r.track.segments[k].flags & TrackSegment.FLAG_LIFT != 0:
			assert_true(p.execute(TrackArea.track_modify(r.id, k, "", 0)).ok, "chain off piece %d" % (k + 1))
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.FAILED, "no chain, no pass")
	assert_false(TrackEngineer.can_calm(p, r.id), "a failed test")
	assert_true(TrackEngineer.can_help(p, r.id), "that is the repair's")
	# A scenic ride: the monorail, even with ratings nobody would ride.
	var mono: Park = Fx.park(96)
	var m: Ride = Fx.layout(mono, 20, 40, 0, ["straight", "straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "curve_large_r", "curve_large_r",
		"straight", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight"], true, true, "monorail")
	assert_not_null(m, "the monorail")
	if m != null:
		Fx.run_test(mono, m.id)
		assert_eq(m.track.test_state, TrackRide.TestState.PASSED, "the monorail passes: " + m.test_fail)
		m.intensity = 1500
		m.nausea = 1000
		assert_false(TrackEngineer.can_calm(mono, m.id), "a scenic ride")
	# A flat ride.
	var placed: CommandResult = mono.execute(RideArea.ride_place("airship_swing", 60, 60, 0))
	assert_true(placed.ok, "the flat ride: " + placed.error)
	if placed.ok:
		assert_false(TrackEngineer.can_calm(mono, int(placed.data["id"])), "a flat ride")


## Neither failed nor calmable: the engineer has nothing to look at.
func test_a_ride_before_its_test_is_not_looked_at() -> void:
	var p: Park = Fx.park(128)
	var r: Ride = Fx.layout(p, 20, 40, 0, Fx.hill(2) + Fx.times("straight", 4), true, true, "wild_mouse")
	assert_not_null(r)
	if r == null:
		return
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	assert_true(e.finished, "done at once")
	assert_false(e.calming)
	assert_true(e.plan.is_empty())
	assert_ne(e.why, "", "says why")


## The mouse at 0 % gets a plan: brakes before its two curves. It passes on
## the copy and suits 89 %, at least 10 points more than now and at least
## 10 % (CALM_MORE, CALM_LEAST). The command is marked calm. It pays the
## plan's cost, the fee once, the test passes, and the ratings are the
## card's. A second go is refused, and so the fee is never paid twice.
func test_a_ride_no_guest_would_ride_gets_a_calmer_plan_and_pays_once() -> void:
	var got: Array = _mouse()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	assert_true(TrackEngineer.can_calm(p, r.id), "may be calmed")
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	assert_true(e.calming, "a calming look")
	e.run_all()
	assert_true(e.finished)
	assert_false(e.plan.is_empty(), "a plan: " + e.why + "\n" + "\n".join(e.trace))
	if e.plan.is_empty():
		return
	assert_eq(e.why, "")
	var after: Dictionary = e.plan["after"]
	assert_true(int(after["suits"]) >= TrackEngineer.CALM_LEAST, "at least 10 %%: %d" % int(after["suits"]))
	assert_true(int(after["suits"]) >= p.rides.suits_percent(r) + TrackEngineer.CALM_MORE, "10 points more than now")
	var cmd: Dictionary = e.plan["command"]
	assert_eq(str(cmd["type"]), "track_engineer")
	assert_true(cmd.get("calm", false) == true, "marked calm")
	for change: Dictionary in e.plan["changes"]:
		assert_true(_calm_words(str(change["words"])), "calm words: " + str(change["words"]))
		assert_true(_calm_words(str(change["done"])), "calm words: " + str(change["done"]))
	var fee: int = TrackEngineer.fee(p, r.id)
	assert_eq(int(e.plan["fee"]), fee, "the same fee rule")
	assert_eq(fee, TrackEngineer.FEE_MIN, "2 % of a small ride is under $100, so $100")
	# The fee and the brakes both go to ride construction (L20).
	var cash: int = p.finance.cash
	var built: int = p.finance.source_total("L20", r.id, 0)
	var res: CommandResult = p.execute(cmd)
	assert_true(res.ok, "the plan runs: " + res.error)
	if not res.ok:
		return
	assert_eq(cash - p.finance.cash, int(e.plan["cost"]), "paid what the plan said")
	assert_true(int(e.plan["cost"]) > fee, "the fee and the brakes")
	assert_eq(built - p.finance.source_total("L20", r.id, 0), int(e.plan["cost"]), "all of it to ride construction")
	cash = p.finance.cash
	var again: CommandResult = p.execute(cmd)
	assert_false(again.ok, "not twice")
	assert_eq(again.error, "engineer_stale")
	assert_eq(p.finance.cash, cash, "the fee once")
	assert_false(TrackEngineer.can_calm(p, r.id), "changed: no more calming until it is tested")
	Fx.run_test(p, r.id)
	assert_eq(r.track.test_state, TrackRide.TestState.PASSED, "the test passes: " + r.test_fail)
	assert_eq(_ratings(p, r), after, "the ratings are the card's")
	assert_false(TrackEngineer.can_calm(p, r.id), "it suits more than its fair share now")


## The bar: at 0 % now, 10 % is enough; at 4 %, 14 % is, 13 % is not.
func test_a_calming_plan_must_suit_ten_points_more_and_ten_percent() -> void:
	var got: Array = _mouse()
	if got.is_empty():
		return
	var e: TrackEngineer = TrackEngineer.new(got[0], (got[1] as Ride).id)
	assert_true(e.calming)
	assert_eq(e._calm_from, 0, "0 % now")
	assert_false(e._calms({}), "no ratings")
	assert_false(e._calms({"suits": 9}))
	assert_true(e._calms({"suits": 10}))
	e._calm_from = 4
	assert_false(e._calms({"suits": 13}))
	assert_true(e._calms({"suits": 14}))


## Leaning curves in place of the hybrid's four flat ones: a change of
## shape. Undone, every piece is back, every cent too, and tested again the
## ride is as it was and may be calmed again.
func test_a_calming_swap_is_undone_whole() -> void:
	var got: Array = _hybrid()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	assert_true(TrackEngineer.can_calm(p, r.id), "passed at %d %%" % p.rides.suits_percent(r))
	var before: Dictionary = _ratings(p, r)
	var pieces: PackedStringArray = _pieces(r)
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	assert_eq(str((e.plan["changes"] as Array)[0]["what"]), "lean_curve", "leaning curves")
	var cash: int = p.finance.cash
	var built: int = p.finance.source_total("L20", r.id, 0)
	var res: CommandResult = p.execute(e.plan["command"])
	assert_true(res.ok, "the plan runs: " + res.error)
	if not res.ok:
		return
	assert_eq(cash - p.finance.cash, int(e.plan["cost"]), "paid what the plan said")
	assert_ne(_pieces(r), pieces, "the curves changed")
	Fx.run_test(p, r.id)
	assert_eq(_ratings(p, r), e.plan["after"], "the ratings are the card's")
	var back: CommandResult = p.execute(res.inverse[0])
	assert_true(back.ok, "undo: " + back.error)
	assert_eq(_pieces(r), pieces, "every piece back")
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(p.finance.source_total("L20", r.id, 0), built, "the fee and the pieces given back")
	assert_true(r.track.is_circuit_complete(), "closed")
	Fx.run_test(p, r.id)
	assert_eq(_ratings(p, r), before, "as it was")
	assert_true(TrackEngineer.can_calm(p, r.id), "and may be calmed again")


## Nothing calms these enough: no plan, nothing to pay, and words that say
## why without a word about failing. Two small flat curves right after the
## drop: no straight before them for brakes, and leaning curves do not take
## enough of a 5 g push. On the first the lift at its slowest is kept as
## calmer, but at 0 % it is far below the bar.
func test_no_plan_and_no_fee_when_nothing_calms_the_ride() -> void:
	var got: Array = _tested("looping_coaster", Fx.hill(3) + ["curve_small_r", "curve_small_l"])
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	assert_true(TrackEngineer.can_calm(p, r.id), "passed at %d %%" % p.rides.suits_percent(r))
	var cash: int = p.finance.cash
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_true(e.plan.is_empty(), "no plan")
	assert_true(e.trace.has("not calm enough: suits 0%"), "the calmer lift is below the bar:\n" + "\n".join(e.trace))
	assert_eq(e.why, "The engineer found no way to calm this ride. The curve on piece 12 is too sharp for the speed. There is no straight before it for brakes. Make it larger, or lower the lift before it.")
	assert_true(_calm_words(e.why))
	assert_eq(p.finance.cash, cash, "nothing paid")
	# A type with no leaning curves: nothing is kept at all.
	var bare: Array = _tested("looping_coaster", Fx.hill(4) + ["curve_small_r", "curve_small_r"], false)
	if bare.is_empty():
		return
	var q: Park = bare[0]
	var s: Ride = bare[1]
	assert_true(TrackEngineer.can_calm(q, s.id), "passed at %d %%" % q.rides.suits_percent(s))
	var f: TrackEngineer = TrackEngineer.new(q, s.id)
	f.run_all()
	assert_true(f.plan.is_empty(), "no plan")
	assert_true(f.why.begins_with("The engineer found no way to calm this ride. The curve on piece 14 is too sharp for the speed."), f.why)
	assert_true(_calm_words(f.why))


## A calming plan holds while the ride is as it was, tested again or not.
## Opened, needing a test, or changed, it is refused and nothing is paid.
func test_a_calming_plan_is_refused_once_the_ride_opened_or_changed() -> void:
	var got: Array = _mouse()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var cmd: Dictionary = e.plan["command"]
	Fx.run_test(p, r.id)
	assert_true(p.check(cmd).ok, "tested again, the same ride")
	var entries: int = p.finance.source_count("L20", r.id, 0)
	r.state = Ride.State.OPEN
	assert_eq(p.execute(cmd).error, "ride_open", "open")
	r.state = Ride.State.CLOSED
	r.needs_test = true
	assert_eq(p.execute(cmd).error, "engineer_stale", "needs a test, as a ride a crash closed")
	r.needs_test = false
	assert_true(p.check(cmd).ok, "as it was")
	var limits: Vector2i = TrackArea.speed_limits(r.def, "lift")
	var other: int = limits.x if TrackArea.speed_of(r.track, "lift") != limits.x else limits.y
	assert_eq(p.finance.source_count("L20", r.id, 0), entries, "nothing paid while refused")
	assert_true(p.execute(TrackArea.track_speed(r.id, "lift", other)).ok, "the lift's speed changed")
	var cash: int = p.finance.cash
	entries = p.finance.source_count("L20", r.id, 0)
	assert_eq(p.execute(cmd).error, "engineer_stale", "changed")
	assert_eq(p.finance.cash, cash, "nothing paid")
	assert_eq(p.finance.source_count("L20", r.id, 0), entries, "no fee")


## A plan for a failed test marked calm is refused: the ride may not be
## calmed. Unmarked it holds.
func test_a_repair_marked_calm_is_refused() -> void:
	var p: Park = Fx.park(128, 12)
	p.finance.add(p, "L01", 100000000)
	var d: TrackDesign = p.defs.designs.get(CLOVER)
	assert_not_null(d, "the design")
	if d == null:
		return
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 64, 64, 12, 0))
	assert_true(placed.ok, placed.error)
	if not placed.ok:
		return
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	for k: int in range(1, r.track.segments.size()):
		if r.track.segments[k].flags & TrackSegment.FLAG_LIFT != 0:
			assert_true(p.execute(TrackArea.track_modify(r.id, k, "", 0)).ok, "chain off piece %d" % (k + 1))
	Fx.run_test(p, r.id)
	assert_true(TrackEngineer.can_help(p, r.id), "failed")
	var e: TrackEngineer = TrackEngineer.new(p, r.id)
	assert_false(e.calming, "a repair")
	e.run_all()
	assert_false(e.plan.is_empty(), "a plan: " + e.why)
	if e.plan.is_empty():
		return
	var cmd: Dictionary = e.plan["command"]
	assert_false(cmd.has("calm"), "a repair is not marked")
	var marked: Dictionary = cmd.duplicate(true)
	marked["calm"] = true
	assert_eq(p.check(marked).error, "engineer_stale", "marked calm")
	assert_true(p.check(cmd).ok, "unmarked")


## The same state gives the same plan, after the same search, at once or a
## step at a time.
func test_the_same_calming_plan_from_the_same_state() -> void:
	var got: Array = _hybrid()
	if got.is_empty():
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var a: TrackEngineer = TrackEngineer.new(p, r.id)
	a.run_all()
	var b: TrackEngineer = TrackEngineer.new(p, r.id)
	b.run_all()
	var sliced: TrackEngineer = TrackEngineer.new(p, r.id)
	var steps: int = 0
	while not sliced.finished and steps < 100000:
		sliced.step(TrackEngineer.STEP)
		steps += 1
	assert_false(a.plan.is_empty(), "a plan: " + a.why)
	assert_eq(b.plan, a.plan, "the same plan")
	assert_eq(b.trace, a.trace, "after the same search")
	assert_eq(sliced.plan, a.plan, "sliced, the same plan")
	assert_eq(sliced.trace, a.trace, "sliced, the same search")
	assert_eq(sliced.tests, a.tests)
