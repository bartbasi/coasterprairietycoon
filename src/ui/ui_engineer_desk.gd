# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEngineerDesk
extends RefCounted
## The park engineer's desk. One search for each ride, shared by every place that
## offers the engineer (the test card, the ride panel, the builder), so the work
## is done once. It runs a slice of the search each frame (TrackEngineer.step)
## and starts again when the track has changed since. Screens read state(),
## plan() and why(); they never run a search of their own.

enum State { NONE, LOOKING, READY, NO_PLAN }

## Test ticks for one call of step() (about a millisecond), and the most time one frame gives
## the search, in microseconds.
const SLICE_UNITS: int = TrackEngineer.STEP
const SLICE_US: int = 6000
## What a failed card gets when nothing else is going on.
const FAST_SLICE_US: int = 12000
## The most lines of what will change that a screen shows.
const SHOWN_CHANGES: int = 3
## Up to this many changes are all shown. More are cut to SHOWN_CHANGES and a
## last line "And N more." for the rest.
const SHOWN_MOST: int = 4

## Makes the search for a park and a ride. Tests put a stand in here that
## returns a TrackEngineer with a ready plan.
static var factory: Callable = Callable()

static var _jobs: Dictionary = {}
## Rides the engineer calmed, by ride id, and the track they had after (key_of):
## he is not offered again for the same track, so nobody pays twice for it.
static var _calmed: Dictionary = {}
## The engineer's jobs that the Undo can still take back whole, by ride id:
## {"key": the track after the job (key_of), "parts": what the parts cost net, in
## cents (below zero when the job paid back), "fee": the fee, "fee_back": what
## of the fee the undo gives back (0 when the fee stays paid)}. The park screen
## writes an entry when his command ran and drops them all at the next change on
## the undo stack (the player built or undid something else), so an entry stands
## only while his job is the newest thing there is to undo.
static var _fixes: Dictionary = {}


class Job:
	extends RefCounted
	var engineer: TrackEngineer
	var key: String = ""
	var frame: int = -1
	## True when it looks at a ride that passed but few guests would ride
	## (TrackEngineer.can_calm), false for a failed test.
	var calm: bool = false


## What the search was started for. A new key means the track changed.
static func key_of(park: Park, ride_id: int) -> String:
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.track == null:
		return ""
	return "%d:%d:%d" % [park.get_instance_id(), ride_id, r.track.version]


## Where the engineer stands for this ride. Starts the search when there is
## none for the track as it is now.
static func state(park: Park, ride_id: int) -> int:
	if park == null or not can_look(park, ride_id):
		_jobs.erase(ride_id)
		return State.NONE
	var job: Job = _job(park, ride_id)
	if not job.engineer.finished:
		return State.LOOKING
	return State.READY if not job.engineer.plan.is_empty() else State.NO_PLAN


## True when the engineer may look at the ride: after a failed test, or when it
## passed but few guests would ride it, and it is not open and he has not just
## calmed this very track. Pure.
static func can_look(park: Park, ride_id: int) -> bool:
	if park == null:
		return false
	if TrackEngineer.can_help(park, ride_id):
		return true
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.state == Ride.State.OPEN or str(_calmed.get(ride_id, "")) == key_of(park, ride_id):
		return false
	return NextStep.can_calm(park, ride_id)


## True when the engineer's look at this ride is to calm it, not to mend a failed test.
static func calming(park: Park, ride_id: int) -> bool:
	return park != null and can_look(park, ride_id) and not TrackEngineer.can_help(park, ride_id)


## The engineer's work on this ride was paid for: no second offer for the track
## it has now.
static func note_calmed(park: Park, ride_id: int) -> void:
	_calmed[ride_id] = key_of(park, ride_id)


## Writes down a job the Undo can take back: cost and fee as the plan said.
## fee_back is read from the inverse the command left, so the card says what
## the undo really does.
static func note_fix(park: Park, ride_id: int, cost: int, fee: int, fee_back: int) -> void:
	_fixes[ride_id] = {"key": key_of(park, ride_id), "parts": cost - fee, "fee": fee, "fee_back": clampi(fee_back, 0, fee)}

## What of the fee the command's undo gives back, from its inverse.
static func fee_back_of(done: CommandResult) -> int:
	if done == null or done.inverse.is_empty():
		return 0
	return maxi(0, -int(done.inverse[0].get("fee", 0)))


## The job {"parts", "fee"} the Undo can take back whole for this ride, or {}.
## Gone once the track changed, the ride is open or anything else was done.
static func fix_of(park: Park, ride_id: int) -> Dictionary:
	var fix: Dictionary = _fixes.get(ride_id, {}) as Dictionary
	if fix.is_empty() or park == null:
		return {}
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.state == Ride.State.OPEN or str(fix["key"]) != key_of(park, ride_id):
		return {}
	return fix


## Something else came onto or off the undo stack: no job is the newest.
static func lose_fixes() -> void:
	_fixes.clear()


static func _job(park: Park, ride_id: int) -> Job:
	var key: String = key_of(park, ride_id)
	var job: Job = _jobs.get(ride_id) as Job
	if job != null and job.key == key:
		return job
	job = Job.new()
	job.key = key
	job.calm = not TrackEngineer.can_help(park, ride_id)
	if factory.is_valid():
		job.engineer = factory.call(park, ride_id) as TrackEngineer
	else:
		job.engineer = TrackEngineer.new(park, ride_id)
	_jobs[ride_id] = job
	return job


## One frame's share of the search, once for each frame however many screens
## ask. With now true the whole search runs at once (tests).
static func work(park: Park, ride_id: int, now: bool = false, slice_us: int = SLICE_US) -> void:
	if state(park, ride_id) != State.LOOKING:
		return
	var job: Job = _jobs[ride_id] as Job
	if now:
		job.engineer.run_all()
		return
	var frame: int = Engine.get_process_frames()
	if job.frame == frame:
		return
	job.frame = frame
	var t0: int = Time.get_ticks_usec()
	while not job.engineer.finished:
		job.engineer.step(SLICE_UNITS)
		if Time.get_ticks_usec() - t0 >= slice_us:
			break


## The plan, or {} when there is none for the track as it is now.
static func plan(park: Park, ride_id: int) -> Dictionary:
	if state(park, ride_id) != State.READY:
		return {}
	return (_jobs[ride_id] as Job).engineer.plan


## Plain words for why there is no plan.
static func why(park: Park, ride_id: int) -> String:
	if state(park, ride_id) != State.NO_PLAN:
		return ""
	var said: String = (_jobs[ride_id] as Job).engineer.why
	return said if not said.is_empty() else "The park engineer found nothing to change."


## True when the engineer's plan (READY) is exactly the change of the one tap repair
## fix (TrackArea.repair): the same steps in the same order, so a second paid button
## would be the same thing at another price.
static func same_change(park: Park, ride_id: int, fix: Dictionary) -> bool:
	if fix.is_empty() or not (fix.get("command") is Dictionary):
		return false
	var the_plan: Dictionary = plan(park, ride_id)
	if the_plan.is_empty() or not (the_plan.get("command") is Dictionary):
		return false
	var cmd: Dictionary = the_plan["command"] as Dictionary
	var steps: Variant = cmd.get("steps", cmd.get("commands"))
	var repair_steps: Variant = (fix["command"] as Dictionary).get("commands")
	if not (steps is Array) or not (repair_steps is Array):
		return false
	return JSON.stringify(steps, "", true) == JSON.stringify(repair_steps, "", true)


## Whether the one tap repair fix stands beside the engineer's offer. Not while the
## engineer is still working out his price. When his plan is ready: only when it is
## another change and costs less than his (a dearer repair that does less helps
## nobody). With no plan from him it stands, it is the one paid fix. And when the
## park can pay the repair but not his plan (the same change or not), it stands:
## the cheaper one that fits the money is better than a grey button.
static func repair_stands(park: Park, ride_id: int, fix: Dictionary) -> bool:
	if fix.is_empty() or not (fix.get("command") is Dictionary):
		return false
	match state(park, ride_id):
		State.LOOKING:
			return false
		State.READY:
			var asked: int = int(plan(park, ride_id).get("cost", 0))
			var priced: CommandResult = park.check(fix["command"])
			if priced.ok and not park.finance.can_pay(asked):
				return true
			if same_change(park, ride_id, fix):
				return false
			return int(priced.cost) < asked
	return true


## At most SHOWN_CHANGES short lines of what the plan changes. Before the
## player pays they say what will be done ("words": "Carry the lift over the
## top."), afterwards what was done (done true: "done": "Carried the lift over
## the top."). A change with no "done" falls back to its "words".
static func lines(the_plan: Dictionary, done: bool = false) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var changes: Array = the_plan.get("changes", []) as Array
	for entry: Variant in changes:
		if entry is Dictionary:
			var words: String = ""
			if done:
				words = str((entry as Dictionary).get("done", "")).strip_edges()
			if words.is_empty():
				words = str((entry as Dictionary).get("words", "")).strip_edges()
			if not words.is_empty():
				out.append(words)
	if out.size() > SHOWN_MOST:
		var rest: int = out.size() - SHOWN_CHANGES
		out.resize(SHOWN_CHANGES)
		out.append(UiEngineerWords.more_line(rest))
	return out


static func forget(ride_id: int) -> void:
	_jobs.erase(ride_id)


static func reset() -> void:
	forget_all()
	factory = Callable()


## Lets go of every job (and with them the park each one holds), keeping the
## factory. The park screen calls it when it starts and when it leaves.
static func forget_all() -> void:
	_jobs.clear()
	_calmed.clear()
	_fixes.clear()
