# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name NextStepWatch
extends RefCounted
## Decides when the next step line shows (UX 7.7). It keeps the calm rules so
## the screen only draws: one hint at a time, never while a finger is down, a
## tool is open or a card covers the park, only after the same step has stood
## for a while, gone the moment it is solved, and never when switched off.
## No Node, no clock of its own: the screen passes the time in milliseconds.
##
## Reading the whole park at once cost 6 to 10 ms in a park of 500 guests
## (one guest count for a quiet ride alone is about 7 ms), so the watch keeps
## the parts of NextStep.all() and remakes one small part per update(): one
## ride's step, one part of the basics, or one slice of a guest count. With
## the parts current it lists exactly what NextStep.all() lists. After the
## player acts (poke()), the parts of the step on show come first, so a
## solved hint goes within a few frames.

## The same step must stand this long, with the park idle, before it shows.
const STILL_MS: int = 6000
## A step that only needs a tap to open shows sooner.
const READY_MS: int = 1500
## How often update() reads the park again, at most.
const READ_MS: int = 500
## How long "Not yet" keeps a step away.
const SNOOZE_MS: int = 30000
## Guests per slice of a few riders count, when the guest store counts in
## slices (GuestStore.why_not_add()).
const WHY_SLICE: int = 40
## A ride's few riders count is kept this long: riders change slowly.
const FEW_KEEP_MS: int = 10000
## A guest store that cannot count in slices counts a whole ride at once
## (several ms), so at most one such count in this long.
const WHOLE_COUNT_MS: int = 2000

## The player's switch (Settings, "Show next steps"). Off hides every hint.
var enabled: bool = true
## Steps the player closed with the X, by id. A closed step stays away until
## it is solved and comes back, or until the park is loaded again.
var dismissed: Dictionary[String, bool] = {}

var _snoozed: Dictionary[String, int] = {}
## Goal lines the player closed, by id: the game tick they may come back.
var _goal_quiet: Dictionary[String, int] = {}
var _step: Dictionary = {}
var _since_ms: int = -1
var _shown: bool = false
var _read_ms: int = -1000000
## The kept parts (see the top). _steps: ride id -> NextStep.ride_step().
var _park: Park
var _steps: Dictionary[int, Dictionary] = {}
var _basics: Array[Array] = []
## Ride id -> its few riders step, or {}.
var _few: Dictionary[int, Dictionary] = {}
## Parts still to remake this round: [kind, ride id or basics part].
var _queue: Array[Array] = []
## A guest count being made in slices: the ride, the count, the next guest.
var _why_ride: int = 0
var _why: Dictionary = {}
var _why_at: int = 0
## Ride id -> when its few riders count was last made; the time of the last
## whole count; the time update() was given.
var _few_at: Dictionary[int, int] = {}
var _whole_ms: int = -1000000
var _now: int = 0


## The hint to show now, or {} for none. busy is true while a finger is down,
## a tool is open, a card or menu is up, or the tutorial runs. Pure for the
## park: it only reads it.
func update(park: Park, now_ms: int, busy: bool) -> Dictionary:
	if not enabled or park == null:
		_clear()
		return {}
	_now = now_ms
	if park != _park:
		_restart(park)
	_work(park)
	if now_ms - _read_ms >= READ_MS or now_ms < _read_ms:
		_read_ms = now_ms
		_refresh_named(park)
		_take(_pick(park, now_ms), now_ms)
	if _step.is_empty():
		return {}
	if busy:
		# The hint stays up through a tap on the park, but a new one waits.
		if not _shown:
			_since_ms = now_ms
		return {}
	var wait: int = READY_MS if str(_step.get("action", "")) == "open" else STILL_MS
	if _shown or now_ms - _since_ms >= wait:
		_shown = true
		return _step
	return {}


## The step being watched, shown or not, for the news card's top line.
func current() -> Dictionary:
	return _step


## The player closed the hint.
func dismiss() -> void:
	if not _step.is_empty():
		var id: String = str(_step["id"])
		if id.begins_with("goal") and _park != null:
			# A goal line closed with the X stays away for a game month, then may
			# come back (it is not a problem to be solved, so it is not in the bell).
			_goal_quiet[id] = _park.clock.tick + GoalStep.QUIET_DAYS * SimClock.TICKS_PER_DAY
		else:
			dismissed[id] = true
	_clear()


## The steps the player closed with the X, by id in sorted order, for the
## bell (UX 7.7). Each stays closed until it is solved.
func dismissed_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(dismissed.keys())
	out.sort()
	return out


## The closed steps as the park has them now, in NextStep.all() order: the
## same dictionaries, so the bell can show each with its button. Pure.
func dismissed_steps(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if park == null or dismissed.is_empty():
		return out
	for step: Dictionary in _list(park):
		if dismissed.has(str(step.get("id", ""))):
			out.append(step)
	return out


## The player said "Not yet" to this step somewhere else (the Open it card):
## it stays away for SNOOZE_MS, then may come back. Saying no once is not
## asking never to hear of it, and a ride left closed for good is the
## silent park this line is for.
func snooze(id: String, now_ms: int) -> void:
	if id.is_empty():
		return
	_snoozed[id] = now_ms + SNOOZE_MS
	if str(_step.get("id", "")) == id:
		_clear()
	poke()


## Reads again on the next update (after the player did something). The
## parts of the step on show are remade first, with the basics.
func poke() -> void:
	_read_ms = -1000000
	var target: int = int(_step.get("target", 0))
	var first: Array[Array] = []
	if target != 0:
		first.append(["ride", target])
	for part: int in NextStep.BASICS_PARTS:
		first.append(["basics", part])
	if target != 0:
		first.append(["few", target])
		_few_at.erase(target)
	first.append_array(_queue)
	_queue = first


## The first step not closed or snoozed by the player. A closed step that is
## no longer a problem is forgotten, so when it comes back later it is new.
func _pick(park: Park, now_ms: int) -> Dictionary:
	var found: Dictionary = {}
	var live: Dictionary[String, bool] = {}
	for id: String in _snoozed.keys():
		if _snoozed[id] <= now_ms:
			_snoozed.erase(id)
	var listed: Array[Dictionary] = _list(park)
	for step: Dictionary in listed:
		var id: String = str(step["id"])
		live[id] = true
		if found.is_empty() and _may_show(park, id):
			found = step
	# Every listed step was closed by the player: the quiet stretch's own steps
	# (the goal line among them) still have their turn, as if the list were empty.
	if found.is_empty() and not listed.is_empty():
		var open: int = 0
		for rid: int in park.rides.ids:
			var r: Ride = park.rides.ride(rid)
			if r != null and (r.state == Ride.State.OPEN or r.state == Ride.State.BROKEN):
				open += 1
		if open > 0:
			for step: Dictionary in NextStep.idle_steps(park, open, park.guests.ids.size() if park.guests != null else 0):
				live[str(step["id"])] = true
				if found.is_empty() and _may_show(park, str(step["id"])):
					found = step
	for id: String in dismissed.keys():
		if not live.has(id):
			dismissed.erase(id)
	return found


## Whether a step may be shown: not closed, not snoozed, not a goal line closed
## for the month.
func _may_show(park: Park, id: String) -> bool:
	return not dismissed.has(id) and not _snoozed.has(id) and int(_goal_quiet.get(id, 0)) <= park.clock.tick


func _take(step: Dictionary, now_ms: int) -> void:
	var same: bool = not step.is_empty() and not _step.is_empty() and str(step["id"]) == str(_step["id"])
	if not same:
		_since_ms = now_ms
		_shown = false
	_step = step


func _clear() -> void:
	_step = {}
	_since_ms = -1
	_shown = false


## NextStep.all() from the kept parts. Pure for the park.
func _list(park: Park) -> Array[Dictionary]:
	if park != _park:
		_restart(park)
	var guests: int = park.guests.ids.size() if park.guests != null else 0
	var basics: Array[Dictionary] = []
	if guests >= NextStep.GUESTS_FOR_BASICS:
		for part: Array in _basics:
			for step: Variant in part:
				basics.append(step as Dictionary)
	var few: Dictionary = {}
	if guests >= NextStep.GUESTS_FOR_FEW_RIDERS:
		for id: int in park.rides.ids:
			var step: Dictionary = _few.get(id, {})
			if not step.is_empty() and NextStep.few_riders_due(park, park.rides.ride(id), guests):
				few = step
				break
	return NextStep.assemble(park, _steps, basics, few)


## A new park: the parts are made afresh, the rides' steps and the basics at
## once (the park has just opened, so a few ms now is no stutter). The few
## riders counts come in their turn.
func _restart(park: Park) -> void:
	_park = park
	_goal_quiet.clear()
	_steps.clear()
	_few.clear()
	_few_at.clear()
	_basics.clear()
	for part: int in NextStep.BASICS_PARTS:
		_basics.append([])
	_queue.clear()
	_why_ride = 0
	if park == null or park.rides == null:
		return
	_refill(park)
	var guard: int = 0
	while not _queue.is_empty() and str(_queue[0][0]) != "few" and guard < 100000:
		guard += 1
		_work(park)


## At every read, the kept part behind the step on show and behind each
## closed step is made again, so a solved one goes at the next read, as when
## the whole park was read. A few riders step waits for its turn: a guest
## count is the costly part, and riders change slowly.
func _refresh_named(park: Park) -> void:
	var names: Dictionary[String, bool] = {}
	if not _step.is_empty():
		names[str(_step["id"])] = true
	for id: String in dismissed:
		names[id] = true
	if names.is_empty():
		return
	for rid: int in _steps.keys():
		if names.has(str(_steps[rid].get("id", ""))):
			var r: Ride = park.rides.ride(rid)
			if r == null or r.demolish_pending:
				_steps.erase(rid)
			else:
				_steps[rid] = NextStep.ride_step(park, r)
	var guests: int = park.guests.ids.size() if park.guests != null else 0
	for part: int in _basics.size():
		for step: Variant in _basics[part]:
			if names.has(str((step as Dictionary).get("id", ""))):
				_basics[part] = NextStep.basics_part(park, part, guests) if guests >= NextStep.GUESTS_FOR_BASICS else []
				break


## The next round: every ride's step, the basics, every ride's few riders.
func _refill(park: Park) -> void:
	for id: int in park.rides.ids:
		_queue.append(["ride", id])
	for part: int in NextStep.BASICS_PARTS:
		_queue.append(["basics", part])
	for id: int in park.rides.ids:
		_queue.append(["few", id])


## Remakes one part: one ride's step, one basics part or one slice of a
## guest count. Parts that cost nothing to settle (a ride gone, a ride the
## few riders line does not look at) do not count.
func _work(park: Park) -> void:
	if park == null or park.rides == null:
		return
	var refilled: bool = false
	var guard: int = 0
	while guard < 1000:
		guard += 1
		if _queue.is_empty():
			# One new round per update at most, so a park with nothing to
			# remake does not spin.
			if refilled:
				return
			refilled = true
			_refill(park)
			if _queue.is_empty():
				return
		var unit: Array = _queue.pop_front()
		var id: int = int(unit[1])
		var guests: int = park.guests.ids.size() if park.guests != null else 0
		match str(unit[0]):
			"ride":
				var r: Ride = park.rides.ride(id)
				if r == null or r.demolish_pending:
					_steps.erase(id)
					continue
				_steps[id] = NextStep.ride_step(park, r)
				return
			"basics":
				if guests < NextStep.GUESTS_FOR_BASICS:
					_basics[id] = []
					continue
				_basics[id] = NextStep.basics_part(park, id, guests)
				return
			"few":
				var r: Ride = park.rides.ride(id)
				if park.guests == null or guests < NextStep.GUESTS_FOR_FEW_RIDERS or not NextStep.few_riders_due(park, r, guests):
					_few.erase(id)
					if _why_ride == id:
						_why_ride = 0
					continue
				var kept: bool = _few_at.has(id) and _now - _few_at[id] < FEW_KEEP_MS and _now >= _few_at[id]
				var whole_wait: bool = not park.guests.has_method("why_not_add") and _now - _whole_ms < WHOLE_COUNT_MS and _now >= _whole_ms
				if _why_ride != id and (kept or whole_wait):
					continue
				if _count_slice(park, r):
					_few[id] = NextStep.few_riders_step(park, r, _why, not NextStep.is_sandbox(park))
					_few_at[id] = _now
				else:
					_queue.push_front(unit)
				return


## Counts one slice of the guests for the few riders line of this ride. True
## when the count is whole. A guest store that cannot count in slices counts
## all at once.
func _count_slice(park: Park, r: Ride) -> bool:
	if not park.guests.has_method("why_not_add"):
		NextStep.counted_why_not += 1
		_why = park.guests.why_not(park, r.id)
		_why_ride = 0
		_whole_ms = _now
		return true
	if _why_ride != r.id:
		_why_ride = r.id
		_why = park.guests.call("why_not_start", park, r.id)
		_why_at = 0
	var total: int = park.guests.ids.size()
	var to: int = mini(_why_at + WHY_SLICE, total)
	NextStep.counted_why_not += 1
	park.guests.call("why_not_add", park, r.id, _why, _why_at, to)
	_why_at = to
	if _why_at < total:
		return false
	_why_ride = 0
	return true
