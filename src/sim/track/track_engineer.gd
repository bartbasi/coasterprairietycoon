# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackEngineer
extends RefCounted
## The park engineer (DESIGN 9.14): after a failed test, a search for a
## small, cheap change after which the real test passes, for a small fee.
## Shaped like TrackCloser: step() runs a slice of the work, so the track
## tool can give it a share of each frame, and run_all() runs it at once
## for tests. Pure until its command runs: it reads the park and changes
## nothing.
##
## How it works. It runs the real test on a copy of the track, trains,
## blocks and all, as the park would. When the test fails it looks at why
## and where, and lists changes for that fault, cheapest and smallest first
## (_options_for): the speed of the brakes or block brakes the train ran
## out of speed after; the chain on a climb; brakes added on flat
## straights, by the station or before the last hill home; the lift's or
## the launch's speed; fewer trains; an element the train cannot get over
## swapped for a smaller one or plain track in the same tiles
## (_swap_options); a block brake added where its drive tires push a slow
## train on. A speed is probed a step at a time (_probe_value), so it
## changes no more than it must. It puts a change on a new copy and tests
## again. A change is kept when the test gets further with it (_progress)
## and what stops the train then is something else; otherwise it is taken
## back and the next one tried. A track with several faults is mended one
## fault after another until it passes. A force riders could stand in the
## first test must stay one they stand (_stands). A pass is not the end
## while the ride suits fewer guests than its fair share (fair_share): with
## what is left of the budget it tries changes that keep the layout
## (_after_options), keeps one only when the test still passes and the ride
## suits more guests (_better), and offers the first passing plan that
## suits the most. Every budget counts test ticks, never time, so the same
## track gives the same plan however the work is sliced, and MAX_TESTS and
## MAX_TICKS cap the search. A plan is one command, so no change is tried
## that would make it, or its undo, longer than the park takes (_fits).
##
## He also calms a coaster that passed its test but that fewer guests would
## ride than its fair share (can_calm, calming). The search then starts
## from that pass, as after a pass, and a plan is offered only when it
## passes and suits CALM_MORE points more guests than now, and CALM_LEAST
## percent in all (_calms). Else there is no plan and no fee, and why says
## what makes the ride wild (_calm_words). The command is the same, marked
## calm, and the park refuses it once the ride may no longer be calmed.

## The fee is this share of what the ride cost to build, in percent...
const FEE_PERCENT: int = 2
## ...in whole dollars, at least this and at most that, in cents.
const FEE_MIN: int = 10000
const FEE_MAX: int = 50000
## Test ticks in a step() when the caller names no number: about a
## millisecond on the dev PC for a test with one train.
const STEP: int = 3
## What a look at a failed test and the choice of the next change count
## for, in test ticks.
const THINK_COST: int = 4
## What a walk of the whole track (TrackRide.walk_from) counts for in a
## step(), in test ticks: about as long as one takes on a long track (on the
## dev PC a walk of a 1135 m track took 9.6 ms, a test tick 0.23 ms). So a
## step given STEP walks once at most. It counts in the step only, never in
## MAX_TICKS, so the plan is the same however the work is sliced.
const WALK_COST: int = 40
## A change names at most this many pieces in its words; more are counted
## ("Swap 5 curves for leaning curves.").
const MAX_NAMED: int = 3
## The most tests it runs before it gives up: one of the track as built,
## then one for each change it tries.
const MAX_TESTS: int = 18
## And the most test ticks in all (400 s of tests, at most about 3.5 s on
## the dev PC): past it the search stops, with no plan. A plan is only ever
## one that passed, so there is no better one so far to give.
const MAX_TICKS: int = 8000
## A test whose first train has come to no new piece for this many ticks
## (60 s) is over: it stopped or rocks somewhere, and would run out of time
## there, a lap too long.
const STUCK_TICKS: int = 1200
## The fastest it lets a block brake release a train, in tenths of m/s.
const RELEASE_MAX: int = 250
## A setting probed a step at a time stops when the step is this small, in
## tenths of m/s.
const PROBE_STEP: int = 10
## Brakes added before the station are probed from this speed down to that,
## in tenths of m/s.
const STATION_FROM: int = 100
const STATION_SLOWEST: int = 20
## The most straights before the last hill home that get brakes.
const HILL_BRAKES: int = 32
## The most elements one plan swaps (_swap_options).
const MAX_SWAPS: int = 3
## How much over its limit a force may come out before it counts, in g:
## room for rounding between two runs.
const FORCE_ROOM: float = 0.05
## A pass is not the end of the search while the ride suits fewer guests
## than half of what the type's best ready design suits, in percent, from
## FAIR_MIN to FAIR_MAX (fair_share). FAIR_MAX where the type has none.
const FAIR_MIN: int = 5
const FAIR_MAX: int = 15
## A flat curve where the lap's averaged sideways force went past this is
## leaned into its turn (_lean_options), in g...
const LEAN_FROM: float = 1.0
## ...when leaning takes off at least this much of it, in g.
const LEAN_GAIN: float = 0.1
## Trims before a curve still past the sideways limit slow the train to take
## it at this, in g (_trim_options)...
const TRIM_TO: float = 1.2
## ...and before a dip or a hill past the limit into the seat or out of it,
## to these (_spot_speed).
const TRIM_UP_TO: float = 4.0
const TRIM_DOWN_TO: float = -0.5
## The slowest such trims are set to, in tenths of m/s.
const TRIM_SLOWEST: int = 30
## Trims set faster so the train gets home after them are set to within
## this of the slowest speed that does, in tenths (Floor).
const TRIM_STEP: int = 5
## After a swap for leaning curves that makes the ride suit its fair share,
## trims are still tried, and kept only when the ride suits this many
## points more with them (_judge).
const TRIMS_AFTER_LEAN: int = 10
## A change after a pass that suits no more guests must take at least this
## much off intensity and nausea together, in hundredths (_better).
const CALMER: int = 20
## A change after a pass after which the train stops, or comes into the
## station too fast, is tried again with each of at most this many of the
## changes listed for that fault on top (_follow_next).
const MAX_FOLLOW: int = 3
## A plan that calms a ride that passed (calming) is offered only when it
## suits at least CALM_MORE points more guests than the ride does now, and
## at least CALM_LEAST percent in all. Else there is no plan and no fee.
const CALM_MORE: int = 10
const CALM_LEAST: int = 10

## True once the search is over: plan then holds the change, or {} with why.
var finished: bool = false
## True when he looks at a ride that passed its test but suits fewer guests
## than its fair share (can_calm), to calm it. False after a failed test
## (can_help).
var calming: bool = false
## {} when no change was found. Else {"command": one command for
## park.execute, one action and one undo (TrackArea.track_engineer);
## "cost": everything to pay in cents, the fee and the parts, less refunds;
## "fee": the fee in cents; "changes": Array[Dictionary] of {"segment": the
## piece, an index into the track's segments; "what": a code; "words":
## what it will do, a short plain sentence for the offer; "done": what it
## did, for the card after the test}; "after": the ride's ratings after the
## change, from the test on the copy, as the card will show them:
## {"excitement" (with the scenery bonus it has now), "intensity",
## "nausea": whole hundredths like Ride.excitement, "suits": whole percent,
## 0 to 100, RideMath.suits_percent}}.
var plan: Dictionary = {}
## Plain words when there is no plan.
var why: String = ""
## Tests run, and test ticks stepped in all: for tests and timing.
var tests: int = 0
var ticks: int = 0
## What it tried and what each test found, a line each: for tests.
var trace: PackedStringArray = PackedStringArray()

var _park: Park
var _ride: Ride
var _key: String = ""
var _fee: int = 0
## The track with the changes kept so far, a planning copy.
var _work: TrackRide = null
## The copy under test, the ticks it may still run, and the ticks it ran.
var _run: TrackRide = null
var _left: int = 0
var _ran: int = 0
## The furthest piece the first train has come to in this test, and the
## ticks since it came to it (_stuck).
var _far: int = 0
var _still: int = 0
## The changes kept so far, in the order kept: {"steps", "changes", "set"}.
var _kept: Array[Dictionary] = []
## The change on trial: {"fault", "backup" (the track before it), "steps",
## "changes", "set"}, or {}.
var _trial: Dictionary = {}
## Per fault (_fault_of): the changes listed for it, how many were tried,
## and how far the train got (_where).
var _options: Dictionary = {}
var _tried: Dictionary = {}
var _reached: Dictionary = {}
## What kept changes set, so no later change undoes one: "lift", "launch",
## "trains" and "seg:<index>".
var _set: Dictionary = {}
## The lap of the first test, of the track as built.
var _first_lap: TrackLap = null
## The swaps in _work, in the order made: the piece each took out, and how
## many it put in its place (_first_index). At most MAX_SWAPS.
var _swaps: Array[Vector2i] = []
## The words for the first fault, for why.
var _first_words: String = ""
## The share of guests the search looks for after a pass (fair_share), and
## while calming at least what a calming plan must suit (_calms).
var _fair: int = FAIR_MAX
## While calming: the share of guests the ride suits now, in percent.
var _calm_from: int = -1
## The ratings of the changes kept so far (_kept), as plan["after"], once
## they pass; {} before the first pass.
var _best: Dictionary = {}
## The plan to offer: of the passing ones found, the first that suits the
## most guests, as its ratings and its kept changes. A change kept only for
## calmer ratings at the same share (_better) is offered only when a change
## after it suits more guests.
var _top: Dictionary = {}
var _top_kept: Array[Dictionary] = []
## How many times a pass was kept: the changes listed after each are new.
var _round: int = 0
## How many points more guests a change after a pass must suit to be kept:
## TRIMS_AFTER_LEAN in the round after a swap for leaning curves that suits
## the fair share, where only the trims listed with the swap are tried,
## else 0 (_judge).
var _need: int = 0
## The trims of the list after a pass being worked out a walk at a time
## (_trim_options), or null; and the fault, the passing run and how far it
## got, to go on with when they are done (_trims_done).
var _job: TrimsJob = null
var _job_fault: String = ""
var _job_run: TrackRide = null
var _job_at: Vector2i = Vector2i.ZERO
## The change after a pass being mended (_follow_next): its steps, changes
## and set, or {} when none; the mends listed for it and the one on trial;
## for a mend probed a step at a time, the value on trial, else -1.
var _follow_base: Dictionary = {}
var _follow_list: Array = []
var _follow_k: int = 0
var _follow_value: int = -1
## The change chosen to try, put on in the next round of step() (_try):
## [option, fault, probe, value], or empty.
var _pending: Array = []
## The change after a pass chosen to try, for the park to check in the next
## round first (_check_next): [fault, option], or empty.
var _pending_check: Array = []


## What the engineer charges for this ride, in cents: FEE_PERCENT of what the
## ride cost to build, in whole dollars, from FEE_MIN to FEE_MAX. 0 where
## money is off. Pure.
static func fee(park: Park, ride_id: int) -> int:
	if park == null or not park.finance.enabled:
		return 0
	var r: Ride = park.rides.ride(ride_id)
	if r == null:
		return 0
	var dollars: int = roundi(float(maxi(r.paid, 0)) * float(FEE_PERCENT) / 100.0 / 100.0)
	return clampi(dollars * 100, FEE_MIN, FEE_MAX)


## True for a finished track whose last test, on the track as it is now,
## failed: the engineer may look at it. Pure.
static func can_help(park: Park, ride_id: int) -> bool:
	if park == null:
		return false
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.track == null or r.track.line or r.state != Ride.State.CLOSED or r.test_fail.is_empty():
		return false
	var t: TrackRide = r.track
	return t.is_circuit_complete() and t.test_state == TrackRide.TestState.FAILED and t.test_is_current()


## True for a finished coaster whose last test, on the track as it is now,
## passed, but whose ratings suit fewer guests than the engineer's fair
## share (fair_share): he may look for a calmer ride. False for a line, a
## scenic ride (a transport ride, which is not about thrills), a flat ride
## and a ride with no ratings. Pure.
static func can_calm(park: Park, ride_id: int) -> bool:
	if park == null:
		return false
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.track == null or r.def == null or r.track.line or r.state != Ride.State.CLOSED:
		return false
	if r.def.mode == "transport" or r.def.category == "transport":
		return false
	if not r.test_fail.is_empty() or r.needs_test:
		return false
	var t: TrackRide = r.track
	if not t.is_circuit_complete() or t.test_state != TrackRide.TestState.PASSED or not t.test_is_current():
		return false
	var suits: int = RideMath.suits_percent(r.intensity, r.nausea)
	return suits >= 0 and suits < fair_share(park, r.def)


## What the track is now, as far as a test goes: a plan is only good for the
## track it was found for (TrackArea.track_engineer checks it). Pure.
static func key_of(t: TrackRide) -> String:
	if t == null:
		return ""
	return "%d:%d:%d:%d:%d:%d" % [t.version, t.segments.size(), t.train_count, t.cars,
		TrackArea.speed_of(t, "lift"), TrackArea.speed_of(t, "launch")]


## Cheap: the work starts in step().
func _init(park: Park, ride_id: int) -> void:
	_park = park
	_ride = park.rides.ride(ride_id) if park != null else null
	if not can_help(park, ride_id):
		if not can_calm(park, ride_id):
			why = "The engineer looks at a finished ride after a failed test, or at a tested ride that few guests would ride."
			finished = true
			return
		calming = true
		_calm_from = RideMath.suits_percent(_ride.intensity, _ride.nausea)
	_key = key_of(_ride.track)
	_fee = fee(park, ride_id)
	_fair = fair_share(park, _ride.def)
	if calming:
		# A calming plan is offered only when it suits this many (_calms):
		# the search looks for no less.
		_fair = maxi(_fair, maxi(_calm_from + CALM_MORE, CALM_LEAST))
	_work = _copy(_ride.track)


## The share of guests, in percent, a repaired ride of this type should
## suit before the engineer stops looking: half of what the type's best
## ready design suits (its saved ratings), from FAIR_MIN to FAIR_MAX, and
## FAIR_MAX for a type with no ready design. Pure.
static func fair_share(park: Park, ride_def: RideDef) -> int:
	var best: int = -1
	if park != null and park.defs != null and ride_def != null:
		for id: String in park.defs.design_ids():
			var d: TrackDesign = park.defs.designs[id]
			if d.ride == ride_def.id:
				best = maxi(best, RideMath.suits_percent(d.intensity, d.nausea))
	if best < 0:
		return FAIR_MAX
	return clampi(RideMath.round_half_up(float(best) / 2.0), FAIR_MIN, FAIR_MAX)


## Runs about budget test ticks of the search.
func step(budget: int = STEP) -> void:
	var left: int = budget
	while not finished and left > 0:
		# The change chosen last time round goes on the copy (_try).
		if not _pending.is_empty():
			left -= THINK_COST
			var a: Array = _pending
			_pending = []
			_try_now(a[0] as Dictionary, str(a[1]), a[2] as Dictionary, int(a[3]))
			continue
		# Or the park checks it first (_next).
		if not _pending_check.is_empty():
			left -= THINK_COST
			var b: Array = _pending_check
			_pending_check = []
			_check_next(str(b[0]), b[1] as Dictionary)
			continue
		# Trims listed after a pass: a walk of the track at most each
		# time round, and the list goes on once they are all worked out.
		if _job != null:
			if _job.done:
				left -= THINK_COST
				_trims_done()
			else:
				left -= WALK_COST if _trims_advance(_job) else 1
			continue
		if _run == null:
			left -= THINK_COST
			_start_run()
			continue
		var used: int = 0
		var most: int = mini(mini(left, _left), MAX_TICKS - ticks)
		while used < most and _run.test_state == TrackRide.TestState.RUNNING:
			_run.step()
			used += 1
			if _stuck():
				break
		left -= maxi(used, 1)
		_left -= used
		_ran += used
		ticks += used
		if _run.test_state != TrackRide.TestState.RUNNING or _left <= 0:
			left -= THINK_COST
			_judge()
		elif ticks >= MAX_TICKS:
			trace.append("out of time")
			_run = null
			_give_up()


## True, and the test over, when its first train has come to no new piece
## for STUCK_TICKS: it stopped or rocks somewhere, where the time would run
## out. The fault is then a lap too long at that piece.
func _stuck() -> bool:
	var lap: TrackLap = _run.last_lap()
	if lap == null or lap.done:
		return false
	while _far + 1 < lap.front_in.size() and lap.front_in[_far + 1] >= 0.0:
		_far += 1
		_still = 0
	_still += 1
	if _still < STUCK_TICKS:
		return false
	_run.test_state = TrackRide.TestState.FAILED
	_run.hazard_segment = _far
	return true


## Runs the whole search at once.
func run_all() -> void:
	while not finished:
		step(1000000)


# The search ------------------------------------------------------------------

## A planning copy of t that runs tests as the ride does.
static func _copy(t: TrackRide) -> TrackRide:
	var c: TrackRide = t.plan_copy()
	c.friction = t.friction
	c.drag = t.drag
	return c


func _start_run() -> void:
	if tests >= MAX_TESTS or ticks >= MAX_TICKS:
		trace.append("out of time")
		_give_up()
		return
	tests += 1
	_ran = 0
	_far = 0
	_still = 0
	_run = _copy(_work)
	_run.reset_trains()
	_run.start_test()
	_left = ceili(TrackRide.MAX_LAP * float(_run.trains.size() + 1) / TrackRide.TICK) + 2


## The test on the copy is over: keep or take back the change on trial, then
## finish or try the next change.
func _judge() -> void:
	var run: TrackRide = _run
	_run = null
	if run.test_state == TrackRide.TestState.RUNNING:
		run.test_state = TrackRide.TestState.FAILED
	if _first_lap == null:
		_first_lap = run.last_lap()
		if calming:
			_judge_first_calm(run)
			return
		if run.test_state == TrackRide.TestState.PASSED:
			why = "The track passes its test as it is now. Test it again."
			finished = true
			return
		_first_words = _words_for(run)
	if run.test_state == TrackRide.TestState.PASSED:
		trace.append("test %d: passed" % tests)
		if not _stands(run):
			# The change made a force riders could stand too strong.
			trace.append("too strong")
			_back_off(false)
			return
		var after: Dictionary = _after_of(run)
		# A swap for leaning curves must make the ride suit more guests: calmer
		# alone is not enough, since it takes away the hard spots that trims
		# before them would cure, and the push into the seat it adds can keep
		# the ride as intense.
		var leaned: bool = _trial_is("lean_curve")
		var leans: bool = leaned and not _best.is_empty() and int(after["suits"]) <= int(_best["suits"])
		# After such a swap, trims must make it suit _need points more.
		var short: bool = _need > 0 and not _best.is_empty() and int(after["suits"]) < int(_best["suits"]) + _need
		if not _best.is_empty() and (leans or short or not _better(after, _best)):
			trace.append("suits %d%%, no better" % int(after["suits"]))
			# A setting probed after a pass (_lower_trims_options) went not
			# far enough: look past it.
			_back_off(true)
			return
		# The trims listed with a swap for leaning curves, for before the
		# curves as they were (_after_options lists the swap first).
		var trims: Array = []
		if leaned:
			for option: Dictionary in _options.get(str(_trial["fault"]), []):
				if _what_of(option) == "curve_brakes":
					trims.append(option)
		_keep_trial()
		_need = 0
		_best = after
		if _top.is_empty() or int(after["suits"]) > int(_top["suits"]):
			_top = after
			_top_kept = _kept.duplicate()
		trace.append("suits %d%%" % int(after["suits"]))
		if int(after["suits"]) >= _fair and not _too_fast(run):
			if not trims.is_empty():
				# Leaning curves take away the hard spots trims before them
				# would have cured, and the ride may still suit far more with
				# those trims too: with what is left of the budget they are
				# tried on top, and kept only for TRIMS_AFTER_LEAN points more.
				# The swap keeps every piece where it was, so they still fit.
				_need = TRIMS_AFTER_LEAN
				_round += 1
				var key: String = "after:%d" % _round
				_options[key] = trims
				_tried[key] = 0
				_reached[key] = Vector2i.ZERO
				_next(key, run)
				return
			_finish_plan()
			return
		# A pass is not the end while the ride suits few guests, or the train
		# still throws riders too hard sideways in a curve: the search goes on
		# with what is left of its budget, for changes that keep the layout
		# (_after_options). The plan so far stays the best one.
		_round += 1
		_next("after:%d" % _round, run)
		return
	var key: String = _fault_of(run)
	var at: Vector2i = _progress(run, _ran)
	trace.append("test %d: %s at piece %d" % [tests, key, run.hazard_segment + 1])
	if not _best.is_empty():
		# After a pass, only a change that passes too can be kept. One after
		# which the train stops, or comes into the station too fast, may get
		# a mend of its own first (_follow_next).
		if _follow_next(run):
			return
		_back_off(false)
		return
	if _trial.is_empty():
		_next(key, run, at)
		return
	# A change is kept when the test got further with it, riders can still
	# stand every force on the way, and what stops it now is something else.
	var stands: bool = _stands(run)
	var probe: Dictionary = _trial["probe"]
	var same: bool = key == str(_trial["fault"])
	var further: bool = not same and at > (_trial["at"] as Vector2i)
	# A swap must get the train past what it put in.
	var swap: Vector2i = _trial["swap"]
	if swap.x >= 0 and at.x < swap.x + swap.y:
		further = false
	if further and stands and (probe.is_empty() or not _same_cause(run, probe)):
		_keep_trial()
		_next(key, run, at)
		return
	# The same fault, but other brakes hold the train back now: these let
	# it through. Kept, and the fault looked at afresh.
	if same and stands and not probe.is_empty() and _cause_moved(run, probe):
		_keep_trial()
		_options.erase(key)
		_next(key, run, at)
		return
	# Not far enough, or too far: for a setting, which way to look next.
	_back_off((same or further) and stands)


## Takes the change on trial back and tries the next. For a setting probed
## a step at a time (a probe), more: the value was not enough, so look past
## it; else it was too much, so look short of it.
func _back_off(more: bool) -> void:
	_follow_end()
	if _trial.is_empty():
		_give_up()
		return
	var old: String = str(_trial["fault"])
	var probe: Dictionary = _trial["probe"]
	if not probe.is_empty():
		var v: int = int(_trial["value"])
		if more:
			probe["a"] = v
		else:
			probe["b"] = v
			probe["b_tried"] = true
	_undo_trial()
	_next(old, null)


## Tries the next change listed for fault, listing them first from the
## failed test run when this fault is new. at: how far the test got
## (_progress).
func _next(fault: String, run: TrackRide, at: Vector2i = Vector2i.ZERO) -> void:
	if not _options.has(fault):
		if run == null:
			_give_up()
			return
		_tried[fault] = 0
		_reached[fault] = at
		if fault.begins_with("after:"):
			var out: Array = []
			_options[fault] = out
			if _after_options(run, out):
				# The trims are worked out a walk at a time first (step), then
				# the list goes on from here (_trims_done).
				_job_fault = fault
				_job_run = run
				_job_at = at
				return
		else:
			_options[fault] = _options_for(run)
	var list: Array = _options[fault]
	var k: int = int(_tried[fault])
	while k < list.size():
		var option: Dictionary = list[k]
		if _clashes(option):
			k += 1
			continue
		if bool(option.get("probe", false)):
			var v: int = _probe_value(option)
			if v < 0:
				k += 1
				continue
			# Every value sets the same pieces: one too long is all too long.
			var concrete: Dictionary = _concrete(option, v)
			if not _fits(concrete):
				k += 1
				continue
			if v == int(option["b"]):
				option["b_tried"] = true
			_tried[fault] = k
			_try(concrete, fault, option, v)
			return
		_tried[fault] = k + 1
		if not _fits(option):
			k += 1
			continue
		if option.has("swap") and (_swaps.size() >= MAX_SWAPS or not _allowed(option)):
			k += 1
			continue
		# After a pass the plan in hand is kept whatever happens, so a change
		# the park would refuse (a leaned piece that does not fit) is never
		# tried, and never taken into it. The park checks it in the next
		# round of step() (_check_next), most of a round's work for a large
		# change: tried when it fits, else the list goes on from here.
		if fault.begins_with("after:"):
			_pending_check = [fault, option]
			return
		_try(option, fault, {}, 0)
		return
	_tried[fault] = k
	_give_up()


## The park's check of the change after a pass chosen last round (_next):
## tried when the park would take it, else the next on the list.
func _check_next(fault: String, option: Dictionary) -> void:
	if _allowed(option):
		_try(option, fault, {}, 0)
		return
	_next(fault, null)


## True when the park would take the change with those kept so far: a swap
## must fit (clearance, land, height, research) before it is tested.
func _allowed(option: Dictionary) -> bool:
	var res: CommandResult = _park.check(TrackArea.track_engineer(_ride.id, _key, _fee, _plan_with(option), calming))
	if res.ok or res.error == "no_cash":
		return true
	trace.append("refused: %s" % res.error)
	return false


## The plan's steps with the change taken into it, as _keep_trial leaves
## them: what a kept change sets that the change sets again (reopen) gives
## way to it.
func _plan_with(option: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var reopen: PackedStringArray = option.get("reopen", PackedStringArray())
	for group: Dictionary in _kept:
		for st: Dictionary in _without(group, reopen)["steps"]:
			steps.append(st)
	for st: Dictionary in option["steps"]:
		steps.append(st)
	return steps


## True when the plan with the change taken into it still fits in one
## command, and so does its undo (_size). A change that does not is never
## tried, so every plan the search keeps is one the park takes.
func _fits(option: Dictionary) -> bool:
	var size: int = _size(_plan_with(option))
	if size <= TrackArea.MAX_BATCH:
		return true
	trace.append("too long: %d steps" % size)
	return false


## How long a plan's command is, or its undo when that is longer:
## TrackArea takes at most MAX_BATCH steps in either. The undo puts each
## piece a cut took out back with a step of its own, and takes back every
## other step with one.
static func _size(steps: Array) -> int:
	var undo: int = 0
	for st: Dictionary in steps:
		if str(st.get("type", "")) == "track_cut":
			undo += int(st["to"]) - int(st["from"]) + 1
		else:
			undo += 1
	return maxi(steps.size(), undo)


## Room left in the plan for a new change, as _size counts it, after the
## changes kept so far.
func _room() -> int:
	var steps: Array[Dictionary] = []
	for group: Dictionary in _kept:
		for st: Dictionary in group["steps"]:
			steps.append(st)
	return TrackArea.MAX_BATCH - _size(steps)


## How far a failed test got: the furthest piece the first train came to on
## its lap (all of them once it is round, or came too fast into the
## station), then how many ticks the test ran, so a fault of a later train
## counts as further.
static func _progress(run: TrackRide, ran: int) -> Vector2i:
	var far: int = 0
	var lap: TrackLap = run.last_lap()
	if run.fail_overrun or (lap != null and lap.done):
		far = run.segments.size()
	elif lap != null:
		for k: int in range(lap.front_in.size() - 1, -1, -1):
			if lap.front_in[k] >= 0.0:
				far = k
				break
	return Vector2i(far, ran)


## True when a change touches something a kept change set, other than
## what it may set again (reopen).
func _clashes(option: Dictionary) -> bool:
	var reopen: PackedStringArray = option.get("reopen", PackedStringArray())
	for key: String in option["set"]:
		if _set.has(key) and not reopen.has(key):
			return true
	return false


## The value a probe tries next, in tenths of m/s: halfway between a (not
## enough) and b (too much, or the furthest it may go), in whole m/s, then b
## itself once they are close (or first: b_first). -1 when it is done.
static func _probe_value(option: Dictionary) -> int:
	var a: int = int(option["a"])
	var b: int = int(option["b"])
	# b first, when a probe that does not work at its furthest is no use.
	if bool(option.get("b_first", false)) and not bool(option["b_tried"]) and b != a:
		return b
	if absi(b - a) > PROBE_STEP:
		var mid: int = roundi(float(a + b) / 20.0) * 10
		if mid != a and mid != b:
			return mid
	if not bool(option["b_tried"]) and b != a:
		return b
	return -1


## True when the train still stops for the reason the probe is about: it is
## still too slow, after the same brakes (cause), or with no brakes to
## blame for a probe of the lift or the launch.
func _same_cause(run: TrackRide, probe: Dictionary) -> bool:
	var hazard: int = run.fail_hazard
	if hazard != TrackRide.Hazard.ROLLED_BACK and hazard != TrackRide.Hazard.STALLED and hazard != TrackRide.Hazard.NONE:
		return false
	var behind: PackedInt32Array = _brakes_behind(_work, clampi(run.hazard_segment, 1, _work.segments.size() - 1), run.last_lap())
	var cause: PackedInt32Array = probe["cause"]
	return behind == cause


## True when a probe of brakes leaves the train too slow after other
## brakes than its own.
func _cause_moved(run: TrackRide, probe: Dictionary) -> bool:
	if str(probe["kind"]) != "modify":
		return false
	var hazard: int = run.fail_hazard
	if hazard != TrackRide.Hazard.ROLLED_BACK and hazard != TrackRide.Hazard.STALLED:
		return false
	var behind: PackedInt32Array = _brakes_behind(_work, clampi(run.hazard_segment, 1, _work.segments.size() - 1), run.last_lap())
	var cause: PackedInt32Array = probe["cause"]
	return not behind.is_empty() and behind != cause


## Puts the change on trial: on a new copy in the next round of step(), so no
## round both checks a large change with the park (_allowed) and puts it on
## (_try_now). The same work in the same order, so the same plan.
func _try(option: Dictionary, fault: String, probe: Dictionary, value: int) -> void:
	_pending = [option, fault, probe, value]


func _try_now(option: Dictionary, fault: String, probe: Dictionary, value: int) -> void:
	for c: Dictionary in option["changes"]:
		trace.append("try: %s (piece %d)" % [str(c["words"]), int(c["segment"]) + 1])
	var reopen: PackedStringArray = (probe if not probe.is_empty() else option).get("reopen", PackedStringArray())
	_trial = {"fault": fault, "at": _reached[fault] as Vector2i, "backup": _work, "steps": option["steps"], "changes": option["changes"], "set": option["set"],
		"probe": probe, "value": value, "reopen": reopen, "swaps_were": _swaps.duplicate(), "swap": option.get("swap", Vector2i(-1, 0))}
	if option.has("swap"):
		_swaps.append(option["swap"])
	_work = _copy(_work)
	# One refresh after all the steps, not one after each cut and build: a
	# swap of 19 curves took 31 ms with them on a 183 piece track.
	var batch: bool = not _work.line and not _work.shuttle()
	for st: Dictionary in option["steps"]:
		_apply_to(_work, st, not batch)
	_work.refresh()


## True when a lift or a launch piece lies after the first piece the steps
## change and up to piece last: more speed from it carries past them.
func _drive_between(steps: Array, last: int) -> bool:
	var first: int = _work.segments.size()
	for step: Dictionary in steps:
		first = mini(first, int(step.get("segment", first)))
	for k: int in range(first + 1, mini(last + 1, _work.segments.size())):
		if _work.segments[k].flags & (TrackSegment.FLAG_LIFT | TrackSegment.FLAG_LAUNCH) != 0:
			return true
	return false


## What a listed change does, as its "what": a probe's own, or its first
## change's.
static func _what_of(option: Dictionary) -> String:
	if bool(option.get("probe", false)):
		return str(option["what"])
	return str((option["changes"] as Array)[0].get("what", ""))


## True when a change on trial is of this kind (its "what").
func _trial_is(what: String) -> bool:
	if _trial.is_empty():
		return false
	for c: Dictionary in _trial["changes"]:
		if str(c.get("what", "")) == what:
			return true
	return false


## Keeps the change on trial. One that sets again what a kept change set
## (reopen: the same brakes, or the same speed, probed further) takes the
## place of what it sets again (_without): a kept change that set more
## keeps the rest, so the plan's steps still make the track the tests ran.
func _keep_trial() -> void:
	_follow_end()
	if _trial.is_empty():
		return
	var reopen: PackedStringArray = _trial["reopen"]
	if not reopen.is_empty():
		var left: Array[Dictionary] = []
		for group: Dictionary in _kept:
			var kept: Dictionary = _without(group, reopen)
			if not (kept["steps"] as Array).is_empty():
				left.append(kept)
		_kept = left
	var swap: Vector2i = _trial["swap"]
	if swap.x >= 0:
		# The pieces after a swap are counted anew: so are the keys of the
		# changes kept before it.
		# Their steps stay as they are: they run before the swap.
		for group: Dictionary in _kept:
			var keys: PackedStringArray = PackedStringArray()
			for key: String in group["set"]:
				var at: int = int(key.trim_prefix("seg:")) if key.begins_with("seg:") else -1
				keys.append("seg:%d" % (at + swap.y - 1) if at > swap.x else key)
			group["set"] = keys
			var changes: Array = []
			for c: Dictionary in group["changes"]:
				var moved: Dictionary = c.duplicate()
				if int(c["segment"]) > swap.x:
					moved["segment"] = int(c["segment"]) + swap.y - 1
				changes.append(moved)
			group["changes"] = changes
		# Faults seen before name pieces as they were counted then.
		_options = {}
		_tried = {}
		_reached = {}
	_kept.append({"steps": _trial["steps"], "changes": _trial["changes"], "set": _trial["set"]})
	_set = {}
	for group: Dictionary in _kept:
		for key: String in group["set"]:
			_set[key] = true
	_trial = {}


func _undo_trial() -> void:
	if _trial.is_empty():
		return
	_work = _trial["backup"]
	_swaps = _trial["swaps_were"]
	_trial = {}


## After a pass, the change on trial failed its test. Where the train stopped,
## or came into the station too fast, the changes listed for that fault
## (_options_for, but no swap) are tried with it on top, one at a time and
## at most MAX_FOLLOW of them, a setting probed a step at a time as before a
## pass: trims that slow the train for a curve may need the brakes by the
## station to let it through faster, or the chain on a later climb (the
## stops their floor leaves them, Floor). The change and its mend are then
## kept or taken back together. True when one is on trial now; false when
## there is none left to try (or the change on trial is a probed setting,
## which looks short of its value instead), and the change is then taken
## back as before.
func _follow_next(run: TrackRide) -> bool:
	if _trial.is_empty() or not str(_trial["fault"]).begins_with("after:"):
		return false
	if _follow_base.is_empty():
		var hazard: int = run.fail_hazard
		if not (_trial["probe"] as Dictionary).is_empty():
			return false
		if hazard != TrackRide.Hazard.STALLED and hazard != TrackRide.Hazard.ROLLED_BACK and not (hazard == TrackRide.Hazard.CRASHED and run.fail_overrun):
			return false
		_follow_base = {"steps": _trial["steps"], "changes": _trial["changes"], "set": _trial["set"]}
		_follow_list = []
		var own: PackedStringArray = _trial["set"]
		# More speed from the lift or the launch is no mend for new trims
		# where neither lies between them and the stop: they take it off
		# again.
		var no_drive: bool = _trial_is("curve_brakes") and not _drive_between(_trial["steps"], run.hazard_segment)
		for option: Dictionary in _options_for(run):
			if option.has("swap") or _shares(option["set"], own):
				continue
			if no_drive and (_what_of(option) == "lift_speed" or _what_of(option) == "launch_speed"):
				continue
			_follow_list.append(option)
			if _follow_list.size() >= MAX_FOLLOW:
				break
		_follow_k = 0
		_follow_value = -1
	elif _follow_value >= 0:
		# A probed mend: which way to look next, as before a pass.
		var probe: Dictionary = _follow_list[_follow_k]
		if _same_cause(run, probe):
			probe["a"] = _follow_value
		else:
			probe["b"] = _follow_value
			probe["b_tried"] = true
	else:
		_follow_k += 1
	var fault: String = _trial["fault"]
	while _follow_k < _follow_list.size():
		var option: Dictionary = _follow_list[_follow_k]
		if _clashes(option):
			_follow_k += 1
			continue
		var mend: Dictionary = option
		_follow_value = -1
		if bool(option.get("probe", false)):
			var v: int = _probe_value(option)
			if v < 0:
				_follow_k += 1
				continue
			if v == int(option["b"]):
				option["b_tried"] = true
			_follow_value = v
			mend = _concrete(option, v)
		var steps: Array[Dictionary] = []
		for st: Dictionary in _follow_base["steps"]:
			steps.append(st)
		for st: Dictionary in mend["steps"]:
			steps.append(st)
		var changes: Array = (_follow_base["changes"] as Array).duplicate()
		changes.append_array(mend["changes"])
		var keys: PackedStringArray = (_follow_base["set"] as PackedStringArray).duplicate()
		keys.append_array(mend["set"])
		var both: Dictionary = {"steps": steps, "changes": changes, "set": keys, "reopen": option.get("reopen", PackedStringArray())}
		if not _fits(both) or not _allowed(both):
			_follow_value = -1
			_follow_k += 1
			continue
		_undo_trial()
		_try(both, fault, {}, 0)
		return true
	_follow_end()
	return false


func _follow_end() -> void:
	_follow_base = {}
	_follow_list = []
	_follow_k = 0
	_follow_value = -1


## A kept change without what it sets that keys name (a track_modify of
## "seg:<i>", a track_speed of its "which"): what a change that sets those
## again leaves of it. The change itself when keys name none of it. Its
## words stay: they still say what its other steps do.
static func _without(group: Dictionary, keys: PackedStringArray) -> Dictionary:
	if not _shares(group["set"], keys):
		return group
	var steps: Array[Dictionary] = []
	for st: Dictionary in group["steps"]:
		var key: String = ""
		match str(st.get("type", "")):
			"track_modify":
				key = "seg:%d" % int(st["segment"])
			"track_speed":
				key = str(st["which"])
		if key != "" and keys.has(key):
			continue
		steps.append(st)
	var left: PackedStringArray = PackedStringArray()
	for key: String in group["set"]:
		if not keys.has(key):
			left.append(key)
	return {"steps": steps, "changes": group["changes"], "set": left}


## True when the two lists of keys (an option's "set") share one.
static func _shares(a: PackedStringArray, b: PackedStringArray) -> bool:
	for key: String in a:
		if b.has(key):
			return true
	return false


## The search is over with no change left to try, or out of time. After a
## pass the plan is the best passing one found (_top); before it, none.
func _give_up() -> void:
	if not _top.is_empty():
		_undo_trial()
		_finish_plan()
		return
	plan = {}
	if calming:
		why = _calm_words()
	else:
		why = _first_words if _first_words != "" else "No change makes this ride pass. Change the track and test it again."
	finished = true


## True when the test run's lap has a curve, dip or hill (not an element)
## past a limit riders feel (_past, with FORCE_ROOM): the train is too fast
## there, whether or not the test needs it slower.
static func _too_fast(run: TrackRide) -> bool:
	var lap: TrackLap = run.last_lap()
	if lap == null or not lap.by_piece:
		return false
	for c: int in range(1, mini(mini(run.segments.size(), lap.win_lat.size()), mini(lap.win_hi.size(), lap.win_lo.size()))):
		if _past(run, c, lap) > 1.0 + FORCE_ROOM:
			return true
	return false


## The first test while calming: the ride as it is, which passed in the
## park. The search goes on from its ratings as after a pass
## (_after_options), but the ride as it is is no plan: it never becomes
## _top, so only a change that suits more guests is ever offered.
func _judge_first_calm(run: TrackRide) -> void:
	if run.test_state != TrackRide.TestState.PASSED:
		# Not how the park's test went: there is nothing to start from.
		trace.append("test %d: %s at piece %d, not as tested" % [tests, _fault_of(run), run.hazard_segment + 1])
		why = "The engineer could not run this ride the way it was tested. Test it again."
		finished = true
		return
	_best = _after_of(run)
	trace.append("test %d: passed, suits %d%%" % [tests, int(_best["suits"])])
	_round += 1
	_next("after:%d" % _round, run)


## True when the ratings after a calming plan (as _after_of) suit enough
## more guests to offer it: CALM_MORE points more than now, and CALM_LEAST
## percent in all.
func _calms(after: Dictionary) -> bool:
	if after.is_empty():
		return false
	var suits: int = int(after["suits"])
	return suits >= _calm_from + CALM_MORE and suits >= CALM_LEAST


## Plain words when no plan calms the ride enough: what makes it wild, the
## piece where its test went furthest past a limit riders feel when there
## is one (_wildest), and what the player can do about it. Never that it
## failed: it passed.
func _calm_words() -> String:
	var head: String = "The engineer found no way to calm this ride. "
	var t: TrackRide = _ride.track
	var w: Vector3i = _wildest(t, _first_lap)
	if w.x < 0:
		# Wild all the way round: too intense, or too likely to make guests
		# feel sick, whichever keeps more of them off.
		if RideMath.suits_percent(0, _ride.nausea) < RideMath.suits_percent(_ride.intensity, 0):
			return head + "It would make most guests feel sick, with no one piece to blame. Make it shorter and gentler."
		return head + "It is too intense for most guests, with no one piece to blame. Make it lower and slower."
	var piece: int = w.x + 1
	var many: bool = w.z > 1
	var slower: String = _slower_words(t, w.x, many)
	var p: TrackPiece = TrackCatalog.piece(t.segments[w.x].piece)
	if p != null and not p.element.is_empty():
		var word: String = str(TrackArea.ELEMENT_WORDS.get(p.element, p.element.replace("_", " ")))
		return head + "The %s on piece %d is too strong for the speed. Take it out, or %s." % [word, piece, slower]
	# Brakes before it would slow the train for it, but none fit where no
	# straight comes before it (_straights_before, as the trims look).
	var bare: bool = TrackBuilder.family_state(_park, t.def, "brakes") == "ok" and _straights_before(t, w.x, false).is_empty()
	var note: String = ""
	if bare:
		note = " That one has no straight before it for brakes." if many else " There is no straight before it for brakes."
	match w.y:
		1:
			if many:
				return head + "Its curves are too sharp for the speed, worst on piece %d.%s Make them larger, or %s." % [piece, note, slower]
			return head + "The curve on piece %d is too sharp for the speed.%s Make it larger, or %s." % [piece, note, slower]
		2:
			if many:
				return head + "Its dips press riders into their seats too hard, worst at piece %d.%s Make them gentler, or %s." % [piece, note, slower]
			return head + "The dip at piece %d presses riders into their seats too hard.%s Make it gentler, or %s." % [piece, note, slower]
	if many:
		return head + "Its hills lift riders out of their seats too hard, worst at piece %d.%s Make them gentler, or %s." % [piece, note, slower]
	return head + "The hill at piece %d lifts riders out of their seats too hard.%s Make it gentler, or %s." % [piece, note, slower]


## The piece where the lap went furthest past a limit riders feel (as
## _past, elements too): (piece, kind, how many runs of pieces went past
## that limit), kind 1 sideways in a curve, 2 into the seat, 3 out of it.
## (-1, 0, 0) where none did, or the lap has no forces by piece. Pure.
static func _wildest(t: TrackRide, lap: TrackLap) -> Vector3i:
	var best: Vector3i = Vector3i(-1, 0, 0)
	if lap == null or not lap.by_piece:
		return best
	var n: int = mini(mini(t.segments.size(), lap.in_speed.size()), mini(lap.win_lat.size(), mini(lap.win_hi.size(), lap.win_lo.size())))
	var most: float = 1.0
	var runs: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	var was: PackedByteArray = PackedByteArray([0, 0, 0, 0])
	for c: int in range(1, n):
		var p: TrackPiece = TrackCatalog.piece(t.segments[c].piece)
		var past: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
		if p != null and lap.in_speed[c] > 0.0:
			if p.turn != 0:
				past[1] = lap.win_lat[c] / TrackRatings.G_LAT_LIMIT
			past[2] = lap.win_hi[c] / TrackRatings.G_UP_LIMIT
			past[3] = (1.0 - lap.win_lo[c]) / (1.0 - TrackRatings.G_DOWN_LIMIT)
		for k: int in range(1, 4):
			var over: bool = past[k] > 1.0
			if over and was[k] == 0:
				runs[k] += 1
			was[k] = 1 if over else 0
			if past[k] > most:
				most = past[k]
				best = Vector3i(c, k, 0)
	if best.x >= 0:
		best.z = runs[best.y]
	return best


## How the player takes speed off before piece c, as words to end a
## sentence: the lift or the launch nearest before it, else the drop. them:
## for more than one piece.
static func _slower_words(t: TrackRide, c: int, them: bool) -> String:
	var it: String = "them" if them else "it"
	for k: int in range(mini(c, t.segments.size()) - 1, 0, -1):
		var f: int = t.segments[k].flags
		if f & TrackSegment.FLAG_LIFT != 0:
			return "lower the lift before " + it
		if f & TrackSegment.FLAG_LAUNCH != 0:
			return "make the launch before %s slower" % it
	return "make the drop before %s lower" % it


## A passing test run's ratings, as plan["after"] gives them.
func _after_of(run: TrackRide) -> Dictionary:
	var e: int = clampi(run.excitement + _ride.bonus, 0, 1000) if run.excitement >= 0 else run.excitement
	return {"excitement": e, "intensity": run.intensity, "nausea": run.nausea, "suits": maxi(RideMath.suits_percent(run.intensity, run.nausea), 0)}


## True when ratings a (as _after_of) suit more guests than b, or as many
## but with intensity and nausea together at least CALMER lower: a step
## toward the guests even while none would ride it yet.
static func _better(a: Dictionary, b: Dictionary) -> bool:
	if int(a["suits"]) != int(b["suits"]):
		return int(a["suits"]) > int(b["suits"])
	return int(a["intensity"]) + int(a["nausea"]) <= int(b["intensity"]) + int(b["nausea"]) - CALMER


func _finish_plan() -> void:
	# A calmer ride is only worth his fee when many more guests would ride.
	if calming and not _calms(_top):
		trace.append("not calm enough: suits %d%%" % int(_top.get("suits", 0)))
		_top = {}
		_give_up()
		return
	var steps: Array[Dictionary] = []
	var changes: Array[Dictionary] = []
	for group: Dictionary in _top_kept:
		for st: Dictionary in group["steps"]:
			steps.append(st)
		for c: Dictionary in group["changes"]:
			changes.append(c)
	if steps.is_empty():
		# Never so: a plan is only kept with a change in it. Should it be,
		# there is no plan, and no going round from _give_up back here.
		_top = {}
		_give_up()
		return
	# Never a plan longer than one command, or its undo, may be. No change
	# that would make it so is tried (_fits), so this only guards.
	if _size(steps) > TrackArea.MAX_BATCH:
		trace.append("too long: %d steps" % _size(steps))
		_best = {}
		_top = {}
		_give_up()
		return
	var cmd: Dictionary = TrackArea.track_engineer(_ride.id, _key, _fee, steps, calming)
	var res: CommandResult = _park.check(cmd)
	# Never a plan the park would refuse for anything but the money.
	if not res.ok and res.error != "no_cash":
		trace.append("refused: %s" % res.error)
		_best = {}
		_top = {}
		_give_up()
		return
	var cost: int = res.cost - res.refund if res.ok else int(res.data.get("cost", res.cost))
	plan = {"command": cmd, "cost": cost, "fee": _fee, "changes": changes, "after": _top.duplicate()}
	why = ""
	finished = true


## A fault as a key: what failed, where, and how.
static func _fault_of(run: TrackRide) -> String:
	return "%d:%d:%d:%d" % [run.fail_hazard, run.hazard_segment, 1 if run.fail_overrun else 0, 1 if run.fail_off_end else 0]


## True when every piece where riders could stand the forces in the first
## test still has forces they can stand (TrackRatings' limits).
func _stands(run: TrackRide) -> bool:
	var lap: TrackLap = run.last_lap()
	var first: TrackLap = _first_lap
	if lap == null or first == null or not lap.by_piece or not first.by_piece:
		return true
	var n: int = mini(lap.in_speed.size(), lap.win_hi.size())
	for i: int in n:
		var j: int = _first_index(i)
		if j < 0 or j >= mini(first.in_speed.size(), first.win_hi.size()):
			continue
		if first.in_speed[j] < 0.0 or lap.in_speed[i] < 0.0:
			continue
		if first.win_hi[j] > TrackRatings.G_UP_LIMIT or first.win_lo[j] < TrackRatings.G_DOWN_LIMIT or first.win_lat[j] > TrackRatings.G_LAT_LIMIT:
			continue
		if lap.win_hi[i] > TrackRatings.G_UP_LIMIT + FORCE_ROOM or lap.win_lo[i] < TrackRatings.G_DOWN_LIMIT - FORCE_ROOM or lap.win_lat[i] > TrackRatings.G_LAT_LIMIT + FORCE_ROOM:
			return false
	return true


# Putting a change on a copy -----------------------------------------------------

## The piece of the track as built that piece i of _work is, or -1 for a
## piece a swap put in.
func _first_index(i: int) -> int:
	var at: int = i
	for k: int in range(_swaps.size() - 1, -1, -1):
		var swap: Vector2i = _swaps[k]
		if at < swap.x:
			continue
		if at < swap.x + swap.y:
			return -1
		at -= swap.y - 1
	return at


## Does what a step command does to the ride's track, on the copy t. now
## false, for a track that is no line and no shuttle: a cut or a build
## leaves the refresh to the caller, who calls refresh() after the last
## step (_try). A refresh is worked out from the pieces alone, so the copy
## ends the same, a refresh after each cut and build sooner.
static func _apply_to(t: TrackRide, st: Dictionary, now: bool = true) -> void:
	match str(st.get("type", "")):
		"track_modify":
			var i: int = int(st["segment"])
			var seg: TrackSegment = t.segments[i].copy()
			var modifier: String = str(st["modifier"])
			seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackArea.modifier_flag(modifier)
			seg.brake_speed = int(st["brake_speed"]) if modifier == "brake" or modifier == "block" else 0
			t.segments[i] = seg
		"track_speed":
			var v: float = float(int(st["speed"])) / 10.0
			if str(st["which"]) == "lift":
				t.lift_speed = v
			else:
				t.launch_speed = v
		"track_trains":
			t.train_count = int(st["trains"])
			t.cars = int(st["cars"])
		"track_cut":
			t.cut(int(st["from"]), int(st["to"]), now)
		"track_build":
			var p: TrackPiece = TrackCatalog.piece(str(st["piece"]))
			var built: TrackSegment = t.make_segment(p, true)
			built.flags = (built.flags & TrackSegment.FLAG_STATION) | TrackArea.modifier_flag(str(st.get("modifier", "")))
			t.add_segment(built, true, now)
			if now:
				TrackArea._plan_join(t)
			elif t.loose_count > 0 and t.ends_meet():
				# The join as _plan_join makes it, with the refresh left to the
				# end of the batch.
				t.front_count += t.loose_count
				t.back_count -= t.loose_count
				t.loose_count = 0


# What to try for a fault ----------------------------------------------------------

## The changes to try for the fault the failed run found, in order.
func _options_for(run: TrackRide) -> Array:
	var out: Array = []
	var t: TrackRide = _work
	var n: int = t.segments.size()
	if n < 2:
		return out
	var at: int = clampi(run.hazard_segment, 1, n - 1)
	var hazard: int = run.fail_hazard
	if t.shuttle():
		_launch_options(out, run.fail_off_end)
		return out
	if hazard == TrackRide.Hazard.ROLLED_BACK or hazard == TrackRide.Hazard.STALLED:
		_slow_options(run, at, out)
	elif hazard == TrackRide.Hazard.CRASHED and run.fail_overrun:
		_station_options(run, out)
	elif hazard == TrackRide.Hazard.CRASHED:
		_crash_options(at, out)
	elif hazard == TrackRide.Hazard.TOO_FAST:
		_fast_options(at, out)
	else:
		# The lap took too long: a train crawling, or rocking in a dip, where
		# it was when the time ran out.
		_slow_options(run, at, out)
		_trains_option(out)
	return out


## The changes to try after a pass, while the ride suits few guests or the
## train is still too fast somewhere (_too_fast), from that passing run.
## Almost every repaired ride that suits few guests throws its riders
## sideways in flat curves (fast after a chain the engineer put on), so: the
## curves swapped for leaning curves, or leaned into their turns with the
## straights beside them, then trims that slow the train before the curves,
## dips and hills still too hard, then trims it has already set slower, then
## a slower lift or launch. All keep the layout. Listed into out; true when
## the trims are still to be worked out (_trim_options, _job), and they and
## the changes after them come when they are (_trims_done).
func _after_options(run: TrackRide, out: Array) -> bool:
	var lap: TrackLap = run.last_lap()
	if lap == null or not lap.by_piece or _work.shuttle():
		return false
	_lean_curve_options(lap, out)
	_lean_options(lap, out)
	_job = _trim_options(lap)
	if _job != null:
		return true
	_after_tail(lap, out)
	return false


## The changes on the list after a pass after the trims: trims the train
## has already set slower, then the lift at its slowest, and the launch
## halfway to its slowest: less speed everywhere after them.
func _after_tail(lap: TrackLap, out: Array) -> void:
	_lower_trims_options(lap, out)
	_speed_option(out, "lift", false)
	var limits: Vector2i = TrackArea.speed_limits(_work.def, "launch")
	var now: int = TrackArea.speed_of(_work, "launch")
	if limits.y > 0 and _has_flag(_work, TrackSegment.FLAG_LAUNCH) and now - limits.x > PROBE_STEP:
		var to: int = roundi(float(now + limits.x) / 20.0) * 10
		out.append(_speed(["launch", to], "launch_speed", "Lower the launch speed to %s m/s." % _tenths(to), "Lowered the launch speed to %s m/s." % _tenths(to)))


## Flat curves the train takes hard (the lap's averaged sideways force past
## LEAN_FROM) swapped for the leaning curve of their size and hand, each in
## its own tiles (_lean_curve_for). One change for all of them, hardest
## first: in both test sets no plan ever kept a swap of the hardest alone,
## so it is not tried (each try is a test). The first change after a pass:
## the train keeps its speed, nothing else on the track moves, and no
## straights are needed beside the curve. It is kept only when the ride
## suits more guests with it (_judge).
func _lean_curve_options(lap: TrackLap, out: Array) -> void:
	var t: TrackRide = _work
	var n: int = mini(t.segments.size(), mini(lap.win_lat.size(), lap.in_speed.size()))
	# [piece, force in thousandths of g, lean].
	var swaps: Array[Vector3i] = []
	for i: int in range(1, n):
		if lap.win_lat[i] <= LEAN_FROM:
			continue
		var level: int = _lean_curve_for(t, i, lap.in_speed[i])
		if level < 0:
			continue
		trace.append("leaning curve: piece %d at %.2f g, %.1f m/s, lean %d" % [i + 1, lap.win_lat[i], lap.in_speed[i], level])
		if level > 0:
			swaps.append(Vector3i(i, roundi(lap.win_lat[i] * 1000.0), level))
	swaps.sort_custom(func(x: Vector3i, y: Vector3i) -> bool: return x.y > y.y or (x.y == y.y and x.x < y.x))
	# The hardest, as many as the plan has room for (_room): each swap is a
	# cut and a build, and its undo two steps.
	var most: int = maxi(_room() / 2, 0)
	if swaps.size() > most:
		trace.append("leaning curve: room for %d of %d" % [most, swaps.size()])
		swaps.resize(most)
	if swaps.is_empty():
		return
	out.append(_lean_curve_change(swaps))


## The lean (1 or 2) of the leaning curve that takes flat curve i best at
## speed (m/s): of the leans the type and the park allow, the one that
## leaves the least sideways force there (TrackPiece.forces, as a rider in
## the middle feels it, rounded up to a whole m/s) and pushes no harder into
## the seat than the limit, when it takes off LEAN_GAIN or more; 0 when none
## does. -1 for any piece but a flat small, medium or large curve with no
## modifier or effect, built forward, that may be cut out.
func _lean_curve_for(t: TrackRide, i: int, speed: float) -> int:
	var seg: TrackSegment = t.segments[i]
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	if TrackCatalog.lean_curve_of(p, 1) == null or speed <= 0.0 or seg.flags != 0 or seg.reversed or seg.fx != TrackSegment.FX_NONE or t.cut_refusal(i, i) != "":
		return -1
	var best: int = 0
	var least: float = p.forces(speed).x - LEAN_GAIN
	for level: int in [1, 2]:
		var q: TrackPiece = TrackCatalog.lean_curve_of(p, level)
		if q == null or not TrackBuilder.piece_allowed(_park, t.def, q):
			continue
		var felt: Vector3 = q.forces(speed)
		if felt.y > TrackRatings.G_UP_LIMIT - FORCE_ROOM:
			continue
		if felt.x < least:
			least = felt.x
			best = level
	return best


## The swaps [piece, force, lean] as one change: each flat curve cut out and
## its leaning curve built in the same tiles, so no piece moves in the count.
func _lean_curve_change(swaps: Array[Vector3i]) -> Dictionary:
	var steps: Array[Dictionary] = []
	var keys: PackedStringArray = PackedStringArray()
	var at: PackedStringArray = PackedStringArray()
	for sw: Vector3i in swaps:
		steps.append(TrackArea.track_cut(_ride.id, sw.x, sw.x))
		steps.append(TrackArea.track_build(_ride.id, true, TrackCatalog.lean_curve_of(TrackCatalog.piece(_work.segments[sw.x].piece), sw.z).id))
		keys.append("seg:%d" % sw.x)
		at.append(str(sw.x + 1))
	var words: String = "Swap the curve on piece %s for a leaning curve." % at[0]
	var done: String = "Swapped the curve on piece %s for a leaning curve." % at[0]
	if at.size() > MAX_NAMED:
		words = "Swap %d curves for leaning curves." % at.size()
		done = "Swapped %d curves for leaning curves." % at.size()
	elif at.size() > 1:
		words = "Swap the curves on pieces %s for leaning curves." % _list(at)
		done = "Swapped the curves on pieces %s for leaning curves." % _list(at)
	return {"steps": steps, "set": keys, "changes": [{"segment": swaps[0].x, "what": "lean_curve", "words": words, "done": done}]}


## Flat curves the train takes hard (the lap's averaged sideways force past
## LEAN_FROM) leaned into their turns: the curves, and every flat curve
## turning the same way next to them, swapped for their banked forms, and a
## plain straight on each side (two for the steeper lean) for the pieces
## that roll the track in and out. Each in the tiles it had, so the layout
## stays. The lean is the one that leaves the least sideways force there
## (_lean_level). One change for all of them, then one for the hardest.
func _lean_options(lap: TrackLap, out: Array) -> void:
	var t: TrackRide = _work
	var n: int = mini(t.segments.size(), lap.win_lat.size())
	# The runs of flat curves turning the same way, with the hardest force on
	# each: [first, last, force in thousandths of g].
	var runs: Array[Vector3i] = []
	var i: int = 1
	while i < n:
		if not _leanable(t, i):
			i += 1
			continue
		var hand: int = TrackCatalog.piece(t.segments[i].piece).hand
		var b: int = i
		var hard: float = lap.win_lat[i]
		while b + 1 < n and _leanable(t, b + 1) and TrackCatalog.piece(t.segments[b + 1].piece).hand == hand:
			b += 1
			hard = maxf(hard, lap.win_lat[b])
		if hard > LEAN_FROM:
			runs.append(Vector3i(i, b, roundi(hard * 1000.0)))
		i = b + 1
	runs.sort_custom(func(x: Vector3i, y: Vector3i) -> bool: return x.z > y.z or (x.z == y.z and x.x < y.x))
	var claimed: PackedByteArray = PackedByteArray()
	claimed.resize(t.segments.size())
	var spans: Array[Vector3i] = []
	# The plan's room (_room), the hardest first: a lean of m pieces is a cut
	# and m builds, and its undo 2 m steps.
	var left: int = _room()
	for run_of: Vector3i in runs:
		var room: int = mini(_plain_run(t, run_of.x - 1, -1, claimed), _plain_run(t, run_of.y + 1, 1, claimed))
		var k: int = _lean_level(t.def, float(run_of.z) / 1000.0, room)
		trace.append("lean: pieces %d to %d at %.2f g, room %d, bank %d" % [run_of.x + 1, run_of.y + 1, float(run_of.z) / 1000.0, room, k])
		if k == 0 or t.cut_refusal(run_of.x - k, run_of.y + k) != "" or _lean_ids(t, run_of.x, run_of.y, k).is_empty():
			continue
		var size: int = 2 * (run_of.y - run_of.x + 1 + 2 * k)
		if size > left:
			continue
		left -= size
		for c: int in range(run_of.x - k, run_of.y + k + 1):
			claimed[c] = 1
		spans.append(Vector3i(run_of.x, run_of.y, k))
	if spans.is_empty():
		return
	out.append(_lean(spans))
	if spans.size() > 1:
		var hardest: Array[Vector3i] = [spans[0]]
		out.append(_lean(hardest))


## True for piece i as a lean takes it: a flat curve with no bank, element,
## modifier or effect, built forward, that has a banked form.
static func _leanable(t: TrackRide, i: int) -> bool:
	var seg: TrackSegment = t.segments[i]
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	return p != null and p.turn != 0 and p.family.begins_with("curve_") and p.element.is_empty() and p.slope_in == 0 and p.slope_out == 0 \
			and p.bank_in == 0 and p.bank_out == 0 and seg.flags == 0 and not seg.reversed and seg.fx == TrackSegment.FX_NONE \
			and TrackCatalog.piece(seg.piece + "_b1") != null


## How many plain straights (no modifier or effect, built forward, not
## claimed by another lean) follow one another from piece i, stepping by
## dir, up to two.
static func _plain_run(t: TrackRide, i: int, dir: int, claimed: PackedByteArray) -> int:
	var count: int = 0
	var k: int = i
	while count < 2 and k >= 1 and k < t.segments.size():
		var seg: TrackSegment = t.segments[k]
		if seg.piece != "straight" or seg.flags != 0 or seg.reversed or seg.fx != TrackSegment.FX_NONE or claimed[k] != 0:
			break
		count += 1
		k += dir
	return count


## The lean (bank 1 or 2) that leaves the least sideways force in a flat
## curve where riders felt hard g sideways, with room straights on each
## side for it, or 0 when none takes off LEAN_GAIN. The steeper lean only
## when it takes off LEAN_GAIN more than the gentler one. Leaning a curve by
## angle a turns the push toward the curve's outside, hard, and the 1 g of
## the seat into hard cos a - sin a sideways and hard sin a + cos a into the
## seat; the straights that roll the track in feel sin a sideways at the
## full lean. A lean that pushes past the vertical limit is out.
static func _lean_level(ride_def: RideDef, hard: float, room: int) -> int:
	var best: int = 0
	var least: float = hard
	for k: int in [1, 2]:
		if k > room or not TrackBuilder.bank_allowed(ride_def, k):
			continue
		var a: float = absf(TrackShapes.roll(k))
		var side: float = maxf(absf(hard * cos(a) - sin(a)), sin(a))
		if hard * sin(a) + cos(a) > TrackRatings.G_UP_LIMIT - FORCE_ROOM:
			continue
		if side < least - LEAN_GAIN:
			best = k
			least = side
	return best


## The pieces a lean of k puts on pieces first - k to last + k, in ride
## order, or none when the type or the park does not allow one of them.
func _lean_ids(t: TrackRide, first: int, last: int, k: int) -> PackedStringArray:
	var hand: String = "l" if TrackCatalog.piece(t.segments[first].piece).hand < 0 else "r"
	var ids: PackedStringArray = PackedStringArray(["bank_0_%s1" % hand])
	if k == 2:
		ids.append("bank_%s1_%s2" % [hand, hand])
	for c: int in range(first, last + 1):
		ids.append("%s_b%d" % [t.segments[c].piece, k])
	if k == 2:
		ids.append("bank_%s2_%s1" % [hand, hand])
	ids.append("bank_%s1_0" % hand)
	for id: String in ids:
		if not TrackBuilder.piece_allowed(_park, t.def, TrackCatalog.piece(id)):
			return PackedStringArray()
	return ids


## The leans of spans [first curve, last curve, bank] as one change: each
## cut out and built again leaned, the same number of pieces in the same
## tiles, so no piece moves in the count.
func _lean(spans: Array[Vector3i]) -> Dictionary:
	var steps: Array[Dictionary] = []
	var keys: PackedStringArray = PackedStringArray()
	var at: PackedStringArray = PackedStringArray()
	for span: Vector3i in spans:
		steps.append(TrackArea.track_cut(_ride.id, span.x - span.z, span.y + span.z))
		for id: String in _lean_ids(_work, span.x, span.y, span.z):
			steps.append(TrackArea.track_build(_ride.id, true, id))
		for c: int in range(span.x - span.z, span.y + span.z + 1):
			keys.append("seg:%d" % c)
		at.append(str(span.x + 1))
	var words: String = "Lean the curve on piece %s into the turn." % at[0]
	var done: String = "Leaned the curve on piece %s into the turn." % at[0]
	if at.size() > MAX_NAMED:
		words = "Lean %d curves into their turns." % at.size()
		done = "Leaned %d curves into their turns." % at.size()
	elif at.size() > 1:
		words = "Lean the curves on pieces %s into their turns." % _list(at)
		done = "Leaned the curves on pieces %s into their turns." % _list(at)
	return {"steps": steps, "set": keys, "changes": [{"segment": spans[0].x, "what": "lean", "words": words, "done": done}]}


## Trims where the train is too fast: before each curve it still takes past
## the sideways limit, and each dip or hill past the limit into the seat or
## out of it (_past), whether or not the test needs them. On the level
## straights into the spot, as many, nearest it first, as brake the train
## from the speed it came onto them to the one that brings the force back
## (_spot_speed; v^2 falls by 2 x BRAKE_DECEL x the length braked), set to
## that speed. Where there are none, on the nearest free straights further
## back, set slower by what the train gains from them to the spot. Each is
## checked against what comes after them (the floor, Floor): a block brake
## may go with them to push the train on, or they are set faster. One change
## for all of them, then one for the hardest (_trims_done).
##
## The checks walk the track (TrackRide.walk_from), up to about ten times a
## spot on a long track with many spots, so they are worked out a walk at a
## time (_trims_advance), each walk counted in the step() that runs it
## (WALK_COST). This begins them: the spots past a limit, hardest first, so
## the hardest gets the straights two of them share. null when the type or
## the park has no brakes, or no spot is past a limit.
func _trim_options(lap: TrackLap) -> TrimsJob:
	var t: TrackRide = _work
	if TrackBuilder.family_state(_park, t.def, "brakes") != "ok":
		return null
	var n: int = mini(mini(t.segments.size(), lap.win_lat.size()), mini(lap.in_speed.size(), lap.front_in.size()))
	var j: TrimsJob = TrimsJob.new()
	j.lap = lap
	for c: int in range(1, n):
		var past: float = _past(t, c, lap)
		if past > 1.0:
			j.spots.append(Vector2i(roundi(past * 1000.0), c))
	if j.spots.is_empty():
		return null
	j.spots.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return x.x > y.x or (x.x == y.x and x.y < y.y))
	j.used.resize(t.segments.size())
	j.out_at.resize(t.segments.size())
	j.out_at.fill(-1)
	j.left = _room()
	return j


## Where the floor of a spot's trims has got to (TrimsJob.phase): the spot
## is to be looked at; its first walk, with the trims at the speed for the
## spot, is next; then, for a stop on the level, the walk with the brakes
## after them letting the train through (_let_through) and the walk with a
## block brake to push it on (_push_piece); the walk without them; and the
## walks that find, by halves to within TRIM_STEP, the slowest speed at which
## the train gets home.
enum Floor { START, FIRST, LET_THROUGH, PUSH, BASE, HALVE }


## The trims of _trim_options as they are worked out: what the loop over
## the spots holds, and the spot on hand.
class TrimsJob:
	extends RefCounted
	var lap: TrackLap
	## The spots past a limit, hardest first: (how far past in thousandths,
	## the piece), and the one on hand.
	var spots: Array[Vector2i] = []
	var k: int = 0
	## Per spot with trims: (how far past, the piece, set speed in tenths),
	## the pieces braked for it, and the piece of a block brake that goes
	## with them, or -1.
	var hard: Array[Vector3i] = []
	var braked: Array[PackedInt32Array] = []
	var pushes: PackedInt32Array = PackedInt32Array()
	## Pieces those take, by piece.
	var used: PackedByteArray = PackedByteArray()
	## Per straight: how many spots had trims when trims on the straights
	## from it were left out, so another spot on them is too.
	var out_at: PackedInt32Array = PackedInt32Array()
	## The plan's room left (_room): a step a piece.
	var left: int = 0
	var done: bool = false
	## The spot on hand: where its floor has got to (Floor), the straights
	## its trims go on, their speed in tenths and pieces, where the first walk
	## stopped, and the halving's bounds.
	var phase: int = 0
	var run: PackedInt32Array = PackedInt32Array()
	var tenths: int = 0
	var pieces: PackedInt32Array = PackedInt32Array()
	var at: int = -1
	var lo: int = 0
	var hi: int = 0
	var top: int = 0


## Works the trims on until one walk of the track is done, or every spot is
## (j.done). True when it walked. However the work is sliced, the trims come
## out the same.
func _trims_advance(j: TrimsJob) -> bool:
	while j.k < j.spots.size():
		if j.phase == Floor.START:
			if _trims_start(j):
				j.phase = Floor.FIRST
		elif j.phase == Floor.FIRST:
			_trims_first(j)
			return true
		elif j.phase == Floor.LET_THROUGH:
			if not _brakes_after(j.pieces, j.at):
				j.phase = Floor.PUSH
				continue
			if _let_through(j.hard, j.braked, j.pushes, j.pieces, j.tenths, j.at):
				trace.append("trims: at %s the train stops on piece %d, after brakes that could let it through faster" % [_tenths(j.tenths), j.at + 1])
				_trims_settle(j, Vector2i(j.tenths, -1), true)
			else:
				j.phase = Floor.PUSH
			return true
		elif j.phase == Floor.PUSH:
			if _trims_push(j):
				return true
		elif j.phase == Floor.BASE:
			_trims_base(j)
			return true
		elif _trims_halve(j):
			return true
	j.done = true
	return false


## The spot on hand: its trims at the speed for it, on the level straights
## into it or further back. True when they need the floor's walks; false
## when it is settled with none: no straights for them, no room left in the
## plan, or trims on those straights were left out for a spot before.
func _trims_start(j: TrimsJob) -> bool:
	var t: TrackRide = _work
	var lap: TrackLap = j.lap
	var c: int = j.spots[j.k].y
	var came: float = lap.in_speed[c]
	var v: float = _spot_speed(t, c, lap)
	j.tenths = maxi(floori(v * 10.0), TRIM_SLOWEST)
	j.run = _straights_before(t, c, true)
	var where: String = ""
	if _nearest_run(j.run, j.used).is_empty():
		# None on the level run into the spot: the nearest free straights
		# further back, past a dip or a drop. What the train gains from
		# them to the spot (v^2 there less v^2 after them, as in this lap)
		# comes off the speed squared they slow it to, so none where that
		# leaves less than TRIM_SLOWEST.
		var back: PackedInt32Array = _nearest_run(_straights_before(t, c, false), j.used)
		if not back.is_empty() and back[0] + 1 < lap.in_speed.size() and lap.in_speed[back[0] + 1] > 0.0:
			var gain: float = came * came - lap.in_speed[back[0] + 1] * lap.in_speed[back[0] + 1]
			var set2: float = v * v - gain
			var slowest: float = float(TRIM_SLOWEST) / 10.0
			if set2 >= slowest * slowest:
				j.tenths = mini(floori(sqrt(set2) * 10.0), TrackArea.MAX_BRAKE)
				j.run = back
				where = " further back"
	j.pieces = _trim_pieces(t, j.run, j.tenths, lap, j.used)
	trace.append("trims: piece %d at %s, %.1f m/s, set %s on %d%s" % [c + 1, _force_words(t, c, lap), came, _tenths(j.tenths), j.pieces.size(), where])
	# With no room left, no trims of this spot or any after it could go in:
	# no walk for them.
	if j.pieces.is_empty() or j.left < 1:
		_trims_settle(j, Vector2i(j.tenths, -1), false)
		return false
	if j.out_at[j.run[0]] == j.hard.size():
		_trims_settle(j, Vector2i(-1, -1), true)
		return false
	return true


## The first walk of the floor, with the trims of the spot on hand and of
## the spots before (hard, braked, pushes). Where the train gets home, they
## stay. Where it stops on a climb the chain could carry it up
## (_chain_piece), they stay too: the test then stops there, and the chain
## goes on with them (_follow_next). A stop on any other climb is past what
## a mend after the test could do: the walk without them is next.
func _trims_first(j: TrimsJob) -> void:
	var walk: Dictionary = _with_trims(j.hard, j.braked, j.pushes, j.pieces, j.tenths, -1).walk_from(0)
	if not bool(walk["stalls"]):
		_trims_settle(j, Vector2i(j.tenths, -1), true)
		return
	j.at = int(walk["stall_at"])
	if _work.climb_near(j.at).x >= 1:
		if _chain_piece(_work, j.at) >= 0:
			trace.append("trims: at %s the train stops on the climb at piece %d, which the chain could take" % [_tenths(j.tenths), j.at + 1])
			_trims_settle(j, Vector2i(j.tenths, -1), true)
			return
		j.phase = Floor.BASE
		return
	j.phase = Floor.LET_THROUGH


## For a stop on the level that brakes after the trims do not explain: a
## block brake on the nearest free straight before it (_push_piece) pushes
## the train on with its tyres. Where the walk then gets home it goes with
## them, they stay, and no test is lost to the stop; else the walk without
## them is next. True when it walked.
func _trims_push(j: TrimsJob) -> bool:
	var push: int = _push_piece(j.at, j.used, j.pieces)
	if push < 0:
		j.phase = Floor.BASE
		return false
	if not bool(_with_trims(j.hard, j.braked, j.pushes, j.pieces, j.tenths, push).walk_from(0)["stalls"]):
		trace.append("trims: at %s the train stops on piece %d: a block brake on piece %d pushes it on" % [_tenths(j.tenths), j.at + 1, push + 1])
		_trims_settle(j, Vector2i(j.tenths, push), true)
	else:
		j.phase = Floor.BASE
	return true


## The walk without the trims of the spot on hand. Where the train does not
## get home even then, the walk cannot judge them, and they stay. Else they
## are to be set faster: the halving between their speed and the fastest
## the train comes onto their straights is next, or they are left out where
## that is no faster.
func _trims_base(j: TrimsJob) -> void:
	if bool(_with_trims(j.hard, j.braked, j.pushes, PackedInt32Array(), 0, -1).walk_from(0)["stalls"]):
		_trims_settle(j, Vector2i(j.tenths, -1), true)
		return
	trace.append("trims: at %s the train stops on piece %d" % [_tenths(j.tenths), j.at + 1])
	j.lo = j.tenths
	j.top = mini(ceili(_fastest_on(j.lap, j.run) * 10.0), TrackArea.MAX_BRAKE)
	j.hi = j.top
	if j.hi <= j.lo:
		_trims_settle(j, Vector2i(-1, -1), true)
		return
	j.phase = Floor.HALVE


## One walk of the halving: the train gets home with the trims at hi, not at
## lo. Once they are within TRIM_STEP, the trims are set to hi, or left out
## where only trims that slow the train less than PROBE_STEP would do: those
## change next to nothing, and a test of them is wasted. True when it
## walked.
func _trims_halve(j: TrimsJob) -> bool:
	while j.hi - j.lo > TRIM_STEP:
		var mid: int = (j.lo + j.hi) / 2
		var those: PackedInt32Array = _trim_pieces(_work, j.run, mid, j.lap, j.used)
		if those.is_empty():
			j.hi = mid
			continue
		if bool(_with_trims(j.hard, j.braked, j.pushes, those, mid, -1).walk_from(0)["stalls"]):
			j.lo = mid
		else:
			j.hi = mid
		return true
	if j.hi > j.top - PROBE_STEP or _trim_pieces(_work, j.run, j.hi, j.lap, j.used).is_empty():
		_trims_settle(j, Vector2i(-1, -1), true)
	else:
		_trims_settle(j, Vector2i(j.hi, -1), true)
	return false


## The spot on hand settled, and the job on to the next. how is what its
## floor gave, (set speed in tenths, the block brake's piece or -1), or
## (-1, -1) when its trims are left out; floored is false when it had no
## floor. Its trims go into the change where the plan has room for them
## (the hardest first: a step a piece, and one for a block brake).
func _trims_settle(j: TrimsJob, how: Vector2i, floored: bool) -> void:
	var spot: Vector2i = j.spots[j.k]
	j.k += 1
	j.phase = Floor.START
	var push: int = -1
	if floored:
		if how.x < 0:
			j.out_at[j.run[0]] = j.hard.size()
			trace.append("trims: piece %d left out: slowed enough to matter, the train does not get home" % (spot.y + 1))
			return
		push = how.y
		if how.x > j.tenths:
			j.tenths = how.x
			j.pieces = _trim_pieces(_work, j.run, j.tenths, j.lap, j.used)
			trace.append("trims: piece %d set %s on %d, so the train gets home" % [spot.y + 1, _tenths(j.tenths), j.pieces.size()])
	var size: int = j.pieces.size() + (1 if push >= 0 else 0)
	if j.pieces.is_empty() or size > j.left:
		return
	j.left -= size
	for k: int in j.pieces:
		j.used[k] = 1
	if push >= 0:
		j.used[push] = 1
	j.hard.append(Vector3i(spot.x, spot.y, j.tenths))
	j.braked.append(j.pieces)
	j.pushes.append(push)


## The trims worked out (_trims_advance): one change for all of them, then
## one for the hardest, into the list after a pass, with the changes after
## them (_after_tail); then on with the search as if they had been listed at
## once.
func _trims_done() -> void:
	var j: TrimsJob = _job
	_job = null
	var out: Array = _options[_job_fault]
	if not j.hard.is_empty():
		out.append(_trims(j.hard, j.braked, j.pushes, j.hard.size()))
		if j.hard.size() > 1:
			out.append(_trims(j.hard, j.braked, j.pushes, 1))
	_after_tail(j.lap, out)
	var run: TrackRide = _job_run
	_job_run = null
	_next(_job_fault, run, _job_at)


## True when the track has trims or a block brake after these trims
## (pieces, the last of them first) and up to piece at.
func _brakes_after(pieces: PackedInt32Array, at: int) -> bool:
	for k: int in range(maxi(pieces[0] + 1, 1), mini(at + 1, _work.segments.size())):
		if _work.segments[k].flags & (TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_BLOCK) != 0:
			return true
	return false


## True when the track has brakes after these trims (pieces, the last of
## them first) and up to piece at where the train stops, and the walk gets
## home with them letting it through as fast as a mend after the test could
## (_slow_options): trims taken off, block brakes letting trains go at
## RELEASE_MAX. Brakes the train comes onto slower than they are set do not
## count, whatever they are near.
func _let_through(hard: Array[Vector3i], braked: Array[PackedInt32Array], pushes: PackedInt32Array, pieces: PackedInt32Array, tenths: int, at: int) -> bool:
	var c: TrackRide = _with_trims(hard, braked, pushes, pieces, tenths, -1)
	var any: bool = false
	for k: int in range(maxi(pieces[0] + 1, 1), mini(at + 1, _work.segments.size())):
		var flags: int = _work.segments[k].flags
		if flags & TrackSegment.FLAG_BLOCK != 0:
			_apply_to(c, TrackArea.track_modify(_ride.id, k, "block", RELEASE_MAX))
			any = true
		elif flags & TrackSegment.FLAG_BRAKE != 0:
			_apply_to(c, TrackArea.track_modify(_ride.id, k, "", 0))
			any = true
	if not any:
		return false
	c.refresh()
	return not bool(c.walk_from(0)["stalls"])


## The piece a block brake goes on to push a train that stops at piece at
## on along the level with its tyres, as _slow_options puts one: the
## nearest straight before it on the level run there that no trims take
## (used, pieces). -1 where there is none or the type or the park has no
## block brakes.
func _push_piece(at: int, used: PackedByteArray, pieces: PackedInt32Array) -> int:
	if TrackBuilder.family_state(_park, _work.def, "block_brakes") != "ok":
		return -1
	for k: int in _straights_before(_work, at, true):
		if used[k] == 0 and not pieces.has(k) and _takes(_work, k, "block"):
			return k
	return -1


## A planning copy of the track with trims on: the pieces of each spot
## before (braked[k] set to hard[k].z, with a block brake on pushes[k] where
## that is not -1), these pieces set to tenths, and a block brake on push
## where that is not -1.
func _with_trims(hard: Array[Vector3i], braked: Array[PackedInt32Array], pushes: PackedInt32Array, pieces: PackedInt32Array, tenths: int, push: int) -> TrackRide:
	var c: TrackRide = _copy(_work)
	for k: int in hard.size():
		for piece: int in braked[k]:
			_apply_to(c, TrackArea.track_modify(_ride.id, piece, "brake", hard[k].z))
		if pushes[k] >= 0:
			_apply_to(c, TrackArea.track_modify(_ride.id, pushes[k], "block", 0))
	for piece: int in pieces:
		_apply_to(c, TrackArea.track_modify(_ride.id, piece, "brake", tenths))
	if push >= 0:
		_apply_to(c, TrackArea.track_modify(_ride.id, push, "block", 0))
	c.refresh()
	return c


## The piece of the climb a train stops on at piece at that the chain
## would go on (the first of it with no modifier that takes the chain, at
## its foot: the lift's drive carries the train on to the top), or -1 where
## there is none or the type or the park has no chain.
func _chain_piece(t: TrackRide, at: int) -> int:
	if TrackBuilder.family_state(_park, t.def, "chain_lift") != "ok":
		return -1
	var climb: Vector2i = t.climb_near(at)
	if climb.x < 1:
		return -1
	for k: int in range(climb.x, climb.y + 1):
		var seg: TrackSegment = t.segments[k]
		if seg.flags == 0 and TrackBuilder.modifier_fits(t.def, TrackCatalog.piece(seg.piece), not seg.reversed, "lift"):
			return k
	return -1


## How far past its limit the hardest force on piece c of the lap is, as a
## share of the limit (more than 1 past it), where trims before it could
## help: sideways in a curve (TrackRatings.G_LAT_LIMIT), into the seat
## (G_UP_LIMIT) or out of it (G_DOWN_LIMIT, as 1 g less the force over 1 g
## less the limit) on any piece but an element, which needs its speed.
static func _past(t: TrackRide, c: int, lap: TrackLap) -> float:
	var p: TrackPiece = TrackCatalog.piece(t.segments[c].piece)
	if p == null or not p.element.is_empty() or c >= mini(lap.in_speed.size(), mini(lap.win_lat.size(), mini(lap.win_hi.size(), lap.win_lo.size()))) or lap.in_speed[c] <= 0.0:
		return 0.0
	var past: float = 0.0
	if p.turn != 0:
		past = lap.win_lat[c] / TrackRatings.G_LAT_LIMIT
	past = maxf(past, lap.win_hi[c] / TrackRatings.G_UP_LIMIT)
	past = maxf(past, (1.0 - lap.win_lo[c]) / (1.0 - TrackRatings.G_DOWN_LIMIT))
	return past


## The speed in m/s the train must come onto piece c at so that each force
## past its limit there comes back to TRIM_TO sideways (_trim_speed),
## TRIM_UP_TO into the seat or TRIM_DOWN_TO out of it. Over a hill or a dip
## the seat pushes with 1 g plus or minus v^2 / r, so the speed for a force
## g_to where it was g is the speed it came at times sqrt((g_to - 1) /
## (g - 1)).
static func _spot_speed(t: TrackRide, c: int, lap: TrackLap) -> float:
	var came: float = lap.in_speed[c]
	var v: float = came
	var p: TrackPiece = TrackCatalog.piece(t.segments[c].piece)
	if p != null and p.turn != 0 and lap.win_lat[c] > TrackRatings.G_LAT_LIMIT:
		v = minf(v, _trim_speed(t, c, lap))
	if lap.win_hi[c] > TrackRatings.G_UP_LIMIT:
		v = minf(v, came * sqrt((TRIM_UP_TO - 1.0) / (lap.win_hi[c] - 1.0)))
	if lap.win_lo[c] < TrackRatings.G_DOWN_LIMIT:
		v = minf(v, came * sqrt((1.0 - TRIM_DOWN_TO) / (1.0 - lap.win_lo[c])))
	return v


## The force that sets the speed at piece c, for the trace: "3.71 g"
## sideways, "5.19 g up" or "-3.40 g down".
static func _force_words(t: TrackRide, c: int, lap: TrackLap) -> String:
	var p: TrackPiece = TrackCatalog.piece(t.segments[c].piece)
	var lat: float = lap.win_lat[c] / TrackRatings.G_LAT_LIMIT if p != null and p.turn != 0 else 0.0
	var up: float = lap.win_hi[c] / TrackRatings.G_UP_LIMIT
	var down: float = (1.0 - lap.win_lo[c]) / (1.0 - TrackRatings.G_DOWN_LIMIT)
	if lat >= up and lat >= down:
		return "%.2f g" % lap.win_lat[c]
	if up >= down:
		return "%.2f g up" % lap.win_hi[c]
	return "%.2f g down" % lap.win_lo[c]


## The speed in m/s the train must come onto curve c at to take it at
## TRIM_TO, from the lap: the push toward the outside grows with v^2, on a
## curve leaned by a as v^2 / r cos a - sin a, so it is the speed it came at
## times sqrt((TRIM_TO + sin a) / (force + sin a)).
static func _trim_speed(t: TrackRide, c: int, lap: TrackLap) -> float:
	# A leaning curve leans most where it turns hardest (TrackCatalog
	# _lean_curves): there it is a banked curve at its lean.
	var lean: int = TrackCatalog.lean_level(TrackCatalog.piece(t.segments[c].piece))
	var s: float = sin(absf(TrackShapes.roll(lean if lean > 0 else t.segments[c].bank_in)))
	return lap.in_speed[c] * sqrt((TRIM_TO + s) / (lap.win_lat[c] + s))


## Of these straights (nearest the curve first), not used, as many as brake
## the train from the fastest it came onto them to tenths: v^2 falls by 2 x
## BRAKE_DECEL x the length braked.
static func _trim_pieces(t: TrackRide, straights: PackedInt32Array, tenths: int, lap: TrackLap, used: PackedByteArray) -> PackedInt32Array:
	var pieces: PackedInt32Array = PackedInt32Array()
	var fastest: float = 0.0
	var braking: float = 0.0
	for k: int in straights:
		if used[k] != 0 or k >= lap.front_in.size():
			continue
		fastest = maxf(fastest, lap.front_in[k])
		if fastest * fastest - float(tenths * tenths) / 100.0 - braking <= 0.0:
			break
		pieces.append(k)
		braking += 2.0 * TrackRide.BRAKE_DECEL * t.segments[k].length
	return pieces


## The first run of pieces next to one another in the list (indices nearest
## first, as _straights_before gives them) that are not used, nearest first.
static func _nearest_run(straights: PackedInt32Array, used: PackedByteArray) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for k: int in straights:
		if used[k] != 0 or (not out.is_empty() and k != out[out.size() - 1] - 1):
			if out.is_empty():
				continue
			break
		out.append(k)
	return out


## Trims a train still comes through too fast for a spot after them: for
## each run of trims, the curves, dips and hills past a limit after it
## (_past), before the next lift, launch, station, block brake or trims.
## They are probed down from their speed now to the one at which the train
## takes the hardest of those spots well (_spot_speed, less what the train
## gains from the trims to the spot, as in _trim_options), that one first,
## then a step at a time back up as far as the train still passes and the
## ride suits more guests. Where the engineer raised trims so the train gets on (_slow_options
## lets it through as fast as it came), this takes back what the ride does
## not need.
func _lower_trims_options(lap: TrackLap, out: Array) -> void:
	var t: TrackRide = _work
	if TrackBuilder.family_state(_park, t.def, "brakes") != "ok":
		return
	var n: int = mini(mini(t.segments.size(), lap.win_lat.size()), mini(lap.in_speed.size(), lap.front_in.size()))
	var stop: int = TrackSegment.FLAG_LIFT | TrackSegment.FLAG_LAUNCH | TrackSegment.FLAG_STATION | TrackSegment.FLAG_BLOCK | TrackSegment.FLAG_BRAKE
	var k: int = 1
	while k < n:
		if t.segments[k].flags & TrackSegment.FLAG_BRAKE == 0:
			k += 1
			continue
		var trims: PackedInt32Array = _run_of(t, k)
		var after: int = trims[trims.size() - 1] + 1
		k = after
		if after >= n or lap.in_speed[after] <= 0.0:
			continue
		var now: int = _slowest(t, trims, TrackRide.DEFAULT_BRAKE)
		var to: float = -1.0
		var spot: int = -1
		for c: int in range(after, n):
			if t.segments[c].flags & stop != 0:
				break
			if _past(t, c, lap) <= 1.0:
				continue
			var v: float = _spot_speed(t, c, lap)
			var set2: float = v * v - (lap.in_speed[c] * lap.in_speed[c] - lap.in_speed[after] * lap.in_speed[after])
			var v_set: float = sqrt(maxf(set2, 0.0))
			if to < 0.0 or v_set < to:
				to = v_set
				spot = c
		if to < 0.0:
			continue
		var tenths: int = maxi(floori(to * 10.0), TRIM_SLOWEST)
		trace.append("lower trims: pieces %d to %d at %s, for %s (piece %d at %s, %.1f m/s, %.1f m/s after them)" % [trims[0] + 1, after, _tenths(now), _tenths(tenths),
				spot + 1, _force_words(t, spot, lap), lap.in_speed[spot], lap.in_speed[after]])
		if now - tenths <= PROBE_STEP:
			continue
		var lower: Dictionary = _probe_modify(trims, "brake", now, tenths, "trim_lower", "Lower the brakes' speed to %s m/s.", "Lowered the brakes' speed to %s m/s.")
		lower["b_first"] = true
		out.append(lower)


## The trims of _trim_options for the first count curves (the hardest
## first), with the block brakes that go with them (pushes), as one change.
func _trims(hard: Array[Vector3i], braked: Array[PackedInt32Array], pushes: PackedInt32Array, count: int) -> Dictionary:
	var steps: Array[Dictionary] = []
	var keys: PackedStringArray = PackedStringArray()
	var at: PackedStringArray = PackedStringArray()
	var blocks: Array[Dictionary] = []
	for k: int in count:
		for piece: int in braked[k]:
			steps.append(TrackArea.track_modify(_ride.id, piece, "brake", hard[k].z))
			keys.append("seg:%d" % piece)
		at.append(str(hard[k].y + 1))
		if pushes[k] >= 0:
			steps.append(TrackArea.track_modify(_ride.id, pushes[k], "block", 0))
			keys.append("seg:%d" % pushes[k])
			blocks.append({"segment": pushes[k], "what": "block_added", "words": "Add a block brake on piece %d, to push the train on." % (pushes[k] + 1),
				"done": "Added a block brake on piece %d. It pushes the train on." % (pushes[k] + 1)})
	var first: Vector3i = hard[0]
	# "the curve" where every spot is a curve, else the pieces alone.
	var curves: bool = true
	for k: int in count:
		var p: TrackPiece = TrackCatalog.piece(_work.segments[hard[k].y].piece)
		curves = curves and p != null and p.turn != 0
	var words: String = "Add brakes before the curve on piece %s, set to %s m/s." % [at[0], _tenths(first.z)]
	var done: String = "Added brakes before the curve on piece %s, set to %s m/s." % [at[0], _tenths(first.z)]
	if at.size() > MAX_NAMED:
		words = "Add brakes before %d curves, to slow the train for them." % at.size()
		done = "Added brakes before %d curves, to slow the train for them." % at.size()
	elif at.size() > 1:
		words = "Add brakes before the curves on pieces %s, to slow the train for them." % _list(at)
		done = "Added brakes before the curves on pieces %s, to slow the train for them." % _list(at)
	if not curves:
		words = "Add brakes before piece %s, set to %s m/s." % [at[0], _tenths(first.z)]
		done = "Added brakes before piece %s, set to %s m/s." % [at[0], _tenths(first.z)]
		if at.size() > MAX_NAMED:
			words = "Add brakes before %d pieces, to slow the train there." % at.size()
			done = "Added brakes before %d pieces, to slow the train there." % at.size()
		elif at.size() > 1:
			words = "Add brakes before pieces %s, to slow the train there." % _list(at)
			done = "Added brakes before pieces %s, to slow the train there." % _list(at)
	var changes: Array = [{"segment": braked[0][0], "what": "curve_brakes", "words": words, "done": done}]
	changes.append_array(blocks)
	return {"steps": steps, "set": keys, "changes": changes}


## "12", "12 and 18", "12, 18 and 25".
static func _list(items: PackedStringArray) -> String:
	if items.size() < 2:
		return items[0] if items.size() == 1 else ""
	return ", ".join(items.slice(0, items.size() - 1)) + " and " + items[items.size() - 1]


## A train rolled back or stalled at piece at.
func _slow_options(run: TrackRide, at: int, out: Array) -> void:
	var t: TrackRide = _work
	var lap: TrackLap = run.last_lap()
	# Brakes the train ran out of speed after: let it through faster. First
	# as fast as it came onto them, so they hardly slow it: when that is too
	# much (a force too strong), a step at a time below.
	var pieces: PackedInt32Array = _brakes_behind(t, at, lap)
	if not pieces.is_empty():
		var first: int = pieces[0]
		var came: float = lap.front_in[first] if lap != null and first < lap.front_in.size() else -1.0
		if t.segments[first].flags & TrackSegment.FLAG_BLOCK != 0:
			var now: int = _slowest(t, pieces, TrackRide.BLOCK_RELEASE)
			var most: int = mini(RELEASE_MAX, ceili(came * 10.0)) if came > 0.0 else RELEASE_MAX
			if now < most:
				var release: Dictionary = _probe_modify(pieces, "block", now, most, "block_speed", "Let trains leave the block brake at %s m/s.", "Trains leave the block brake at %s m/s.")
				release["b_first"] = true
				out.append(release)
		elif TrackBuilder.family_state(_park, t.def, "brakes") == "ok":
			var now2: int = _slowest(t, pieces, TrackRide.DEFAULT_BRAKE)
			var top: int = mini(TrackArea.MAX_BRAKE, ceili(came * 10.0)) if came > 0.0 else TrackArea.MAX_BRAKE
			if top > now2:
				var raise: Dictionary = _probe_modify(pieces, "brake", now2, top, "trim_speed", "Raise the brakes' speed to %s m/s.", "Raised the brakes' speed to %s m/s.")
				raise["b_first"] = true
				out.append(raise)
			out.append(_modify(pieces, "", 0, "trims_off", "Take off the brakes that slow the train.", "Took off the brakes that slowed the train."))
	# A climb with no chain: the chain at its foot, and the lift's drive
	# carries the train on to the top.
	var chain: int = _chain_piece(t, at)
	if chain >= 0:
		out.append(_modify(PackedInt32Array([chain]), "lift", 0, "chain", "Put the chain lift on this climb, to carry the train over the top.", "Put the chain lift on this climb. It carries the train over the top."))
	# More speed from the lift or the launch before it.
	_speed_option(out, "lift", true)
	_launch_up(out)
	# Too slow for an element: a smaller one, or plain track, in its place.
	var element: int = TrackArea._element_near(t, at)
	if element >= 1:
		_swap_options(element, out)
		return
	# A block brake's drive tires push a train that crawls on along level
	# track.
	if TrackBuilder.family_state(_park, t.def, "block_brakes") == "ok":
		var spots: PackedInt32Array = _straights_before(t, at, true)
		if not spots.is_empty():
			out.append(_modify(PackedInt32Array([spots[0]]), "block", 0, "block_added", "Add a block brake here, to push the train on.", "Added a block brake here. It pushes the train on."))


## The element at piece i swapped for a smaller one, or for plain track,
## inside the same tiles. Only an element that starts and ends flat and
## level, at the same height and heading, built forward with no modifier:
## a large loop for straights and a medium loop (7 tiles on, one to the
## side, as 2 + 5); any such element for straights, with an s-bend (3 tiles
## on, one to the side) where it moves the track one tile to the side as a
## loop or a corkscrew does.
func _swap_options(i: int, out: Array) -> void:
	var t: TrackRide = _work
	var seg: TrackSegment = t.segments[i]
	var p: TrackPiece = TrackCatalog.piece(seg.piece)
	if p == null or p.element == "" or p.family == "s_bend" or seg.flags != 0 or seg.reversed or t.cut_refusal(i, i) != "":
		return
	if p.slope_in != 0 or p.slope_out != 0 or p.bank_in != 0 or p.bank_out != 0 or p.turn != 0 or p.rise != 0:
		return
	var side: int = p.next_tile.y
	var tiles: int = p.next_tile.x
	if p.family == "vertical_loop" and p.size == "large" and absi(side) == 1:
		out.append(_swap(i, ["straight", "straight", "loop_medium_" + ("l" if side < 0 else "r")], "smaller_loop", "Swap the large loop for a medium one.", "Swapped the large loop for a medium one."))
	var plain: Array = []
	if side == 0:
		for k: int in tiles:
			plain.append("straight")
	elif absi(side) == 1 and tiles >= 3 and TrackBuilder.family_state(_park, t.def, "s_bend") == "ok":
		var before: int = (tiles - 3) / 2
		for k: int in before:
			plain.append("straight")
		plain.append("sbend_l" if side < 0 else "sbend_r")
		for k: int in tiles - 3 - before:
			plain.append("straight")
	if not plain.is_empty():
		var word: String = str(TrackArea.ELEMENT_WORDS.get(p.element, p.element.replace("_", " ")))
		out.append(_swap(i, plain, "plain_track", "Swap the %s for plain track." % word, "Swapped the %s for plain track." % word))


## The cut and the builds of a swap, as one change.
func _swap(i: int, pieces: Array, what: String, words: String, done: String) -> Dictionary:
	var steps: Array[Dictionary] = [TrackArea.track_cut(_ride.id, i, i)]
	for id: Variant in pieces:
		steps.append(TrackArea.track_build(_ride.id, true, str(id)))
	return {"steps": steps, "set": PackedStringArray(["seg:%d" % i]), "swap": Vector2i(i, pieces.size()),
		"changes": [{"segment": i, "what": what, "words": words, "done": done}]}


## The run of trim brakes or block brakes the train came through last
## before piece at, back to the last lift, launch or station, which set its
## speed anew: the pieces of the run in ride order, or none. Trims count
## only where they slowed the train (lap given): it came onto them faster
## than they let through.
static func _brakes_behind(t: TrackRide, at: int, lap: TrackLap) -> PackedInt32Array:
	var any: int = TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_BLOCK
	for k: int in range(mini(at, t.segments.size() - 1), 0, -1):
		var seg: TrackSegment = t.segments[k]
		if seg.flags & (TrackSegment.FLAG_LIFT | TrackSegment.FLAG_LAUNCH | TrackSegment.FLAG_STATION) != 0:
			return PackedInt32Array()
		if seg.flags & any == 0:
			continue
		var kind: int = seg.flags & any
		var first: int = k
		while first > 1 and t.segments[first - 1].flags & any == kind:
			first -= 1
		var run: PackedInt32Array = _run_of(t, first)
		if kind == TrackSegment.FLAG_BRAKE and lap != null and first < lap.front_in.size():
			var set_to: float = float(_slowest(t, run, TrackRide.DEFAULT_BRAKE)) / 10.0
			if lap.front_in[first] >= 0.0 and lap.front_in[first] <= set_to + TrackArea.CURE_BRAKE_MARGIN:
				# Not slowed by these: look further back.
				continue
		return run
	return PackedInt32Array()


## A setting probed a step at a time (_probe_value) on these pieces: from
## now (not enough) toward far.
func _probe_modify(pieces: PackedInt32Array, modifier: String, now: int, far: int, what: String, words: String, done: String) -> Dictionary:
	var keys: PackedStringArray = PackedStringArray()
	var kept: bool = true
	for k: int in pieces:
		keys.append("seg:%d" % k)
		kept = kept and _set.has("seg:%d" % k)
	# Brakes a kept change set: probed on from there, in its place.
	return {"probe": true, "a": now, "b": far, "b_tried": false, "kind": "modify", "pieces": pieces, "modifier": modifier, "which": "",
		"what": what, "words": words, "done": done, "set": keys, "cause": pieces, "reopen": keys if kept else PackedStringArray()}


## The same for the lift's or the launch's speed.
func _probe_speed(which: String, now: int, far: int, words: String, done: String) -> Dictionary:
	return {"probe": true, "a": now, "b": far, "b_tried": false, "kind": "speed", "pieces": PackedInt32Array(), "modifier": "", "which": which,
		"what": which + "_speed", "words": words, "done": done, "set": PackedStringArray([which]), "cause": PackedInt32Array(),
		"reopen": PackedStringArray([which]) if _set.has(which) else PackedStringArray()}


## A probe at value v as a plain change.
func _concrete(probe: Dictionary, v: int) -> Dictionary:
	var words: String = str(probe["words"]) % _tenths(v)
	var done: String = str(probe["done"]) % _tenths(v)
	if str(probe["kind"]) == "speed":
		return _speed([str(probe["which"]), v], str(probe["what"]), words, done)
	# Trims a kept change set, set again in its place (reopen): the words say
	# what the ride's own track gets, brakes where it has none, and faster or
	# slower than its own.
	var pieces: PackedInt32Array = probe["pieces"]
	var what: String = str(probe["what"])
	if (what == "trim_speed" or what == "trim_lower") and not pieces.is_empty():
		if not _has_brakes(_ride.track, pieces):
			var where: String = "piece %d" % (pieces[0] + 1) if pieces.size() == 1 else "pieces %d to %d" % [pieces[0] + 1, pieces[pieces.size() - 1] + 1]
			words = "Add brakes on %s, set to %s m/s." % [where, _tenths(v)]
			done = "Added brakes on %s, set to %s m/s." % [where, _tenths(v)]
		else:
			# "Raise" where the track's own are slower, "Lower" where faster.
			var own: int = _slowest(_ride.track, pieces, TrackRide.DEFAULT_BRAKE)
			if own < v and words.begins_with("Lower "):
				words = "Raise " + words.trim_prefix("Lower ")
				done = "Raised " + done.trim_prefix("Lowered ")
			elif own > v and words.begins_with("Raise "):
				words = "Lower " + words.trim_prefix("Raise ")
				done = "Lowered " + done.trim_prefix("Raised ")
	var option: Dictionary = _modify(pieces, str(probe["modifier"]), v, what, words, done)
	# Pieces set with it at a fixed speed (also, at also_speed).
	if probe.has("also"):
		var more: Dictionary = _modify(probe["also"], str(probe["modifier"]), int(probe["also_speed"]), "", "", "")
		var steps: Array[Dictionary] = option["steps"]
		for st: Dictionary in more["steps"]:
			steps.append(st)
		var keys: PackedStringArray = option["set"]
		keys.append_array(more["set"])
		option["set"] = keys
	return option


## A train came into the station too fast.
func _station_options(run: TrackRide, out: Array) -> void:
	var t: TrackRide = _work
	if TrackBuilder.family_state(_park, t.def, "brakes") != "ok":
		_launch_down(out)
		_speed_option(out, "lift", false)
		return
	# The way into the station, back to the last climb, element that turns
	# riders over, or modifier other than trims and block brakes: brakes
	# there slow nothing that needs the speed. Its trims, and its flat
	# straights free for brakes, nearest the station first.
	var n: int = t.segments.size()
	var trims: PackedInt32Array = PackedInt32Array()
	var free: PackedInt32Array = PackedInt32Array()
	var k0: int = n - 1
	while k0 >= 1:
		var seg: TrackSegment = t.segments[k0]
		var p: TrackPiece = TrackCatalog.piece(seg.piece)
		if p == null or seg.slope_in > 0 or seg.slope_out > 0 or p.turns_over() or seg.flags & ~(TrackSegment.FLAG_BRAKE | TrackSegment.FLAG_BLOCK | TrackSegment.FLAG_PHOTO) != 0:
			break
		if seg.flags & TrackSegment.FLAG_BRAKE != 0:
			trims.append(k0)
		elif seg.flags == 0 and _takes(t, k0, "brake"):
			free.append(k0)
		k0 -= 1
	# Past a hill on the way in: flat straights before it, nearest first,
	# where brakes set just fast enough to get the train over it slow it
	# for the station.
	var before_hill: PackedInt32Array = PackedInt32Array()
	for k: int in _straights_before(t, k0 + 1, false, true):
		if before_hill.size() < HILL_BRAKES:
			before_hill.append(k)
	var lap: TrackLap = run.last_lap()
	# Trims there set slower, a step at a time. Their slowest first: when
	# that does not do it, nothing between will.
	if not trims.is_empty():
		var now: int = _slowest(t, trims, TrackRide.DEFAULT_BRAKE)
		if now > STATION_SLOWEST:
			var lower: Dictionary = _probe_modify(trims, "brake", now, STATION_SLOWEST, "trim_speed", "Lower the brakes before the station to %s m/s.", "Lowered the brakes before the station to %s m/s.")
			lower["b_first"] = true
			out.append(lower)
	if not free.is_empty():
		# As many brakes, nearest the station first, as take the train from
		# the fastest it came onto them down to STATION_SLOWEST: v^2 falls by
		# 2 x BRAKE_DECEL x the length braked. Their speed is probed down
		# from STATION_FROM: too slow and the train stops short of the
		# station, too fast and it still runs through.
		var came: float = _fastest_on(lap, free)
		var low: float = float(STATION_SLOWEST) / 10.0
		var need: float = came * came - low * low
		var count: int = 0
		while count < free.size() and (need > 0.0 or count < 2):
			need -= 2.0 * TrackRide.BRAKE_DECEL * t.segments[free[count]].length
			count += 1
		for few: bool in [true, false]:
			if not few and count >= free.size():
				break
			var added: Dictionary = _probe_modify(free.slice(0, count) if few else free, "brake", STATION_FROM, STATION_SLOWEST, "brakes_added", "Add brakes before the station, set to %s m/s.", "Added brakes before the station, set to %s m/s.")
			added["b_first"] = true
			out.append(added)
	# Brakes on the straights before the last hill: too fast and the train
	# still runs into the station too fast, too slow and it stops on the
	# hill. Probed down from the speed it came onto them.
	# With the free straights by the station braking to STATION_SLOWEST too,
	# when there are any: the train comes over the hill as slow as it may,
	# and still fast.
	var came_hill: float = _fastest_on(lap, before_hill)
	if came_hill > 0.0:
		var top: int = mini(TrackArea.MAX_BRAKE, ceili(came_hill * 10.0) + PROBE_STEP)
		if top > STATION_SLOWEST:
			var hill: Dictionary
			if free.is_empty():
				hill = _probe_modify(before_hill, "brake", top, STATION_SLOWEST, "brakes_added", "Add brakes before the last hill, set to %s m/s.", "Added brakes before the last hill, set to %s m/s.")
			else:
				hill = _probe_modify(before_hill, "brake", top, STATION_SLOWEST, "brakes_added",
					"Add brakes before the last hill, set to %s m/s, and brakes before the station, set to " + _tenths(STATION_SLOWEST) + " m/s.",
					"Added brakes before the last hill, set to %s m/s, and brakes before the station, set to " + _tenths(STATION_SLOWEST) + " m/s.")
				hill["also"] = free
				hill["also_speed"] = STATION_SLOWEST
				var keys: PackedStringArray = hill["set"]
				for k: int in free:
					keys.append("seg:%d" % k)
				hill["set"] = keys
			out.append(hill)
	_launch_down(out)
	_speed_option(out, "lift", false)


## The fastest the front of the train came onto any of these pieces in the
## lap, in m/s: 0 when it came onto none.
static func _fastest_on(lap: TrackLap, pieces: PackedInt32Array) -> float:
	var came: float = 0.0
	if lap != null:
		for k: int in pieces:
			if k < lap.front_in.size():
				came = maxf(came, lap.front_in[k])
	return came


## Trains crashed into each other, or a train into a trapdoor's end.
func _crash_options(at: int, out: Array) -> void:
	var t: TrackRide = _work
	if t.train_count > 1:
		_trains_option(out)
	if TrackBuilder.family_state(_park, t.def, "brakes") == "ok":
		var spots: PackedInt32Array = _straights_before(t, at, false)
		if not spots.is_empty():
			for tenths: int in [40, 20]:
				out.append(_modify(PackedInt32Array([spots[0]]), "brake", tenths, "brakes_added", "Add brakes before piece %d, set to %d m/s." % [at + 1, tenths / 10], "Added brakes before piece %d, set to %d m/s." % [at + 1, tenths / 10]))


## A train went faster than the type allows at piece at.
func _fast_options(at: int, out: Array) -> void:
	var t: TrackRide = _work
	_launch_down(out)
	_speed_option(out, "lift", false)
	if TrackBuilder.family_state(_park, t.def, "brakes") != "ok":
		return
	var spots: PackedInt32Array = _straights_before(t, at, false)
	if spots.is_empty():
		return
	# Slow enough at the brakes that the fall from them to piece at stays
	# under the limit, with a tenth to spare: v^2 = (0.9 top)^2 - 2 g dh.
	var top: float = TrackArea._f(t.def.track, "max_speed", 1000.0)
	var k: int = spots[0]
	var dh: float = t.segments[k].z_in - t.segments[at].bottom
	var v2: float = 0.81 * top * top - 2.0 * TrackRide.GRAVITY * dh
	var first: int = clampi(floori(sqrt(maxf(v2, 0.0)) * 10.0), 20, TrackArea.MAX_BRAKE)
	var tried: int = 1000000
	for tenths: int in [first, first * 7 / 10, first / 2]:
		var to: int = maxi(tenths, 20)
		if to < tried:
			tried = to
			out.append(_modify(PackedInt32Array([k]), "brake", to, "brakes_added", "Add brakes before piece %d, set to %d m/s." % [at + 1, ceili(float(to) / 10.0)], "Added brakes before piece %d, set to %d m/s." % [at + 1, ceili(float(to) / 10.0)]))


## A shuttle that ran off a spike's end (too fast) or did not come home.
func _launch_options(out: Array, off_end: bool) -> void:
	if off_end:
		_launch_down(out)
		return
	_launch_up(out)
	_launch_down(out)


## The launch faster, probed up to the type's fastest.
func _launch_up(out: Array) -> void:
	var limits: Vector2i = TrackArea.speed_limits(_work.def, "launch")
	if limits.y <= 0 or not _has_flag(_work, TrackSegment.FLAG_LAUNCH):
		return
	var now: int = TrackArea.speed_of(_work, "launch")
	if now < limits.y:
		out.append(_probe_speed("launch", now, limits.y, "Raise the launch speed to %s m/s.", "Raised the launch speed to %s m/s."))


## The launch slower, probed down to the type's slowest.
func _launch_down(out: Array) -> void:
	var limits: Vector2i = TrackArea.speed_limits(_work.def, "launch")
	if limits.y <= 0 or not _has_flag(_work, TrackSegment.FLAG_LAUNCH):
		return
	var now: int = TrackArea.speed_of(_work, "launch")
	if now > limits.x:
		out.append(_probe_speed("launch", now, limits.x, "Lower the launch speed to %s m/s.", "Lowered the launch speed to %s m/s."))


## The lift's or the launch's speed at its fastest (up) or slowest.
func _speed_option(out: Array, which: String, up: bool) -> void:
	var flag: int = TrackSegment.FLAG_LIFT if which == "lift" else TrackSegment.FLAG_LAUNCH
	var limits: Vector2i = TrackArea.speed_limits(_work.def, which)
	if limits.y <= 0 or not _has_flag(_work, flag):
		return
	var now: int = TrackArea.speed_of(_work, which)
	var to: int = limits.y if up else limits.x
	if to == now:
		return
	var verb: String = "Raise" if up else "Lower"
	var verb_done: String = "Raised" if up else "Lowered"
	out.append(_speed([which, to], which + "_speed", "%s the %s speed to %s m/s." % [verb, which, _tenths(to)], "%s the %s speed to %s m/s." % [verb_done, which, _tenths(to)]))


## One train fewer, down to one.
func _trains_option(out: Array) -> void:
	var t: TrackRide = _work
	for n: int in range(t.train_count - 1, 0, -1):
		var noun: String = "train" if n == 1 else "trains"
		var words: String = "Run %d %s instead of %d." % [n, noun, t.train_count]
		var done: String = "Runs %d %s instead of %d." % [n, noun, t.train_count]
		out.append({"steps": [TrackArea.track_trains(_ride.id, n, t.cars)], "set": PackedStringArray(["trains"]),
			"changes": [{"segment": 0, "what": "fewer_trains", "words": words, "done": done}]})


## A change of modifier on pieces. words: what it will do, for the offer;
## done: what it did, for the card after the test.
func _modify(pieces: PackedInt32Array, modifier: String, tenths: int, what: String, words: String, done: String) -> Dictionary:
	var steps: Array[Dictionary] = []
	var keys: PackedStringArray = PackedStringArray()
	for k: int in pieces:
		steps.append(TrackArea.track_modify(_ride.id, k, modifier, tenths))
		keys.append("seg:%d" % k)
	return {"steps": steps, "set": keys, "changes": [{"segment": pieces[0] if not pieces.is_empty() else 0, "what": what, "words": words, "done": done}]}


func _speed(which_to: Array, what: String, words: String, done: String) -> Dictionary:
	var which: String = str(which_to[0])
	return {"steps": [TrackArea.track_speed(_ride.id, which, int(which_to[1]))], "set": PackedStringArray([which]),
		"changes": [{"segment": 0, "what": what, "words": words, "done": done}]}


static func _tenths(v: int) -> String:
	return str(v / 10) if v % 10 == 0 else "%d.%d" % [v / 10, v % 10]


## The run of pieces with the same modifier from piece first on.
static func _run_of(t: TrackRide, first: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array([first])
	var flags: int = t.segments[first].flags & ~TrackSegment.FLAG_PHOTO
	var k: int = first + 1
	while k < t.segments.size() and t.segments[k].flags & ~TrackSegment.FLAG_PHOTO == flags:
		out.append(k)
		k += 1
	return out


## The slowest set speed among the pieces, in tenths.
static func _slowest(t: TrackRide, pieces: PackedInt32Array, fallback: int) -> int:
	var low: int = 1000000
	for k: int in pieces:
		var b: int = t.segments[k].brake_speed
		low = mini(low, b if b > 0 else fallback)
	return low


## True when any of these pieces of t has trims.
static func _has_brakes(t: TrackRide, pieces: PackedInt32Array) -> bool:
	for k: int in pieces:
		if k >= 0 and k < t.segments.size() and t.segments[k].flags & TrackSegment.FLAG_BRAKE != 0:
			return true
	return false


static func _has_flag(t: TrackRide, flag: int) -> bool:
	for seg: TrackSegment in t.segments:
		if seg.flags & flag != 0:
			return true
	return false


## True when piece k may take the modifier.
func _takes(t: TrackRide, k: int, modifier: String) -> bool:
	var seg: TrackSegment = t.segments[k]
	return TrackBuilder.modifier_fits(t.def, TrackCatalog.piece(seg.piece), not seg.reversed, modifier)


## Flat straights with no modifier before piece at, nearest first, back to
## the first lift, launch, station or block brake. level: only along the
## level run that ends at piece at. elements: not past an element that
## turns riders over either.
func _straights_before(t: TrackRide, at: int, level: bool, elements: bool = false) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for k: int in range(mini(at, t.segments.size()) - 1, 0, -1):
		var seg: TrackSegment = t.segments[k]
		if seg.flags & (TrackSegment.FLAG_LIFT | TrackSegment.FLAG_LAUNCH | TrackSegment.FLAG_STATION | TrackSegment.FLAG_BLOCK) != 0:
			break
		if elements and TrackCatalog.piece(seg.piece) != null and TrackCatalog.piece(seg.piece).turns_over():
			break
		if level and not TrackRide.level_piece(TrackCatalog.piece(seg.piece)):
			break
		if seg.flags == 0 and _takes(t, k, "brake"):
			out.append(k)
	return out


## Plain words for what failed, when no change helps: what the player can
## do about it. Short, for the narrow card: the card says it is the
## engineer speaking.
func _words_for(run: TrackRide) -> String:
	var piece: int = run.hazard_segment + 1
	match run.fail_hazard:
		TrackRide.Hazard.ROLLED_BACK, TrackRide.Hazard.STALLED:
			var at: int = TrackArea._element_near(_work, run.hazard_segment)
			if at >= 0:
				var element: String = TrackCatalog.piece(_work.segments[at].piece).element
				var word: String = str(TrackArea.ELEMENT_WORDS.get(element, element.replace("_", " ")))
				return "The train can't get over the %s on piece %d. Build a higher hill before it, or take it out." % [word, at + 1]
			if TrackBuilder.family_state(_park, _work.def, "chain_lift") != "ok":
				return "The train can't get past piece %d. Make the climb there lower." % piece
			return "The train can't get past piece %d. Put the chain on a straight climb before it, or make it lower." % piece
		TrackRide.Hazard.CRASHED:
			if run.fail_overrun:
				return "The train comes into the station too fast. Build a flat straight or two before it, or make the last drop lower."
			return "The trains crash on piece %d. Run fewer trains, or add a block brake." % piece
		TrackRide.Hazard.TOO_FAST:
			return "The train goes too fast on piece %d. Make the drop before it lower." % piece
	return "No change makes this ride pass. Change the track and test it again."
