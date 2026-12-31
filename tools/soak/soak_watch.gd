# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The daily health checks of the soak runner. Call sample(park) once per game
## day. It only reads the park. Every problem is a record
## {"kind", "tick", "ids", "text"}, reported once per kind and ids (the count of
## repeats is kept), so one stuck guest is one line, not a thousand.
##
## Checks: the money books balance; no guest stays in one place and state for
## days; no guest waits or stays past what its own limits allow; no ride keeps
## riders after closing; no open ride with a line that never moves; no staff
## member stuck; no NaN or infinite position; counts inside their limits.
## ParkWatch (tools/bot/park_watch.gd) runs too, for the list checks.

const ParkWatch: GDScript = preload("res://tools/bot/park_watch.gd")

const DAY: int = SimClock.TICKS_PER_DAY
## A guest in one place and state for this many days is stuck, however long its
## own state allows (ParkWatch.limit_for) is longer.
const STUCK_DAYS: int = 3
## A guest that wants to leave has this long to walk out, in days.
const LEAVE_DAYS: int = 20
## A ride closed with riders aboard for this long never empties: ten game
## minutes, as tests/track/test_track_rides.gd expects.
const EMPTY_TICKS: int = 12000
## An open ride with a line and no cycle done in this long is not running.
const NOT_RUNNING_TICKS: int = 12000
## Staff that stand in one state at one place this long are stuck.
const STAFF_STUCK_TICKS: int = 8 * DAY
const MAX_PROBLEMS: int = 120
## Far ceilings on counts that no park should reach.
const MAX_CASH: int = 100000000000
const MAX_GUESTS_OVER_LIMIT: int = 60

var problems: Array[Dictionary] = []
var repeats: Dictionary[String, int] = {}
var samples: int = 0
var best_guests: int = 0
## Counts of how many guests, rides and staff were seen stuck, for the report.
var stuck_guests: int = 0
var stuck_staff: int = 0

var _watch: RefCounted = ParkWatch.new()
var _watch_seen: int = 0
var _keys: Dictionary[String, bool] = {}
var _g_sig: Dictionary[int, String] = {}
var _g_since: Dictionary[int, int] = {}
## The tick a guest was first seen on its way out. Guest.state_tick cannot say:
## the guest store sets it for riding, queuing, using, sitting and being sick
## only, so a guest that roamed for days and then turns to leave still holds the
## tick of its arrival (QA report 2026-12-24, finding 1).
var _leave_since: Dictionary[int, int] = {}
var _s_sig: Dictionary[int, String] = {}
var _s_since: Dictionary[int, int] = {}
var _r_closed_since: Dictionary[int, int] = {}
var _r_cycles: Dictionary[int, int] = {}
var _r_moved: Dictionary[int, int] = {}
var _tick_now: int = 0


func add(kind: String, tick: int, ids: String, text: String) -> void:
	var key: String = "%s|%s" % [kind, ids]
	if _keys.has(key):
		repeats[key] = repeats.get(key, 0) + 1
		return
	_keys[key] = true
	if problems.size() < MAX_PROBLEMS:
		problems.append({"kind": kind, "tick": tick, "ids": ids, "text": text})


func sample(park: Park) -> void:
	samples += 1
	var now: int = park.clock.tick
	_tick_now = now
	_watch.sample(park)
	while _watch_seen < _watch.problems.size():
		var line: String = _watch.problems[_watch_seen]
		_watch_seen += 1
		add("watch", now, _ids_in(line), line)
	_guests(park, now)
	_rides(park, now)
	if park.clock.day_count() % 4 == 0:
		_islands(park, now)
	_staff(park, now)
	_counts(park, now)


## A key for a line from ParkWatch: the first "guest N", "ride N" or "stall N"
## and the words of the line with the numbers taken out.
func _ids_in(line: String) -> String:
	var re: RegEx = RegEx.new()
	re.compile("(guest|ride|stall)( id)? (\\d+)")
	var digits: RegEx = RegEx.new()
	digits.compile("\\d+")
	var shape: String = digits.sub(line, "", true).left(48)
	var m: RegExMatch = re.search(line)
	if m == null:
		return shape
	return "%s:%s:%s" % [m.get_string(1), m.get_string(3), shape]


func _guests(park: Park, now: int) -> void:
	var inside: int = 0
	var live: Dictionary[int, bool] = {}
	for id: int in park.guests.ids:
		var g: Guest = park.guests.guest(id)
		if g == null:
			continue
		live[id] = true
		if g.inside:
			inside += 1
		if g.state == Guest.State.GONE:
			continue
		if not g.seg_a.is_finite() or not g.seg_b.is_finite():
			add("nan", now, "guest:%d" % id, "guest %d has a position that is not a number" % id)
		var sig: String = "%d:%d" % [g.state, g.node]
		if _g_sig.get(id, "") != sig:
			_g_sig[id] = sig
			_g_since[id] = now
		else:
			var limit: int = maxi(ParkWatch.limit_for(g), STUCK_DAYS * DAY)
			var over: bool = now - int(_g_since[id]) > limit
			if g.group_wait == GuestGroups.WAITING:
				over = ParkWatch.is_stuck(g, now, int(_g_since[id]))
			if over and not _watch.stuck_ids.has(id):
				stuck_guests += 1
				add("guest_stuck", now, "guest:%d" % id, "guest %d stuck %d ticks in state %d at node %d (goal %d id %d)" % [id, now - int(_g_since[id]), g.state, g.node, g.goal, g.goal_id])
		if g.inside and g.state != Guest.State.GONE:
			# A group's visit may run to VISIT_BACKSTOP times the member's own (DESIGN 7.17).
			var visit_factor: int = GuestGroups.VISIT_BACKSTOP if g.group_id != 0 else 1
			var stay: int = g.max_visit_s * SimClock.TICKS_PER_SECOND * visit_factor + LEAVE_DAYS * DAY
			if now - g.arrived_tick > stay and g.state != Guest.State.RIDING:
				add("guest_stays", now, "guest:%d" % id, "guest %d is still inside %d ticks after arriving (limit %d, state %d)" % [id, now - g.arrived_tick, stay, g.state])
			if g.state == Guest.State.LEAVING:
				if not _leave_since.has(id):
					_leave_since[id] = now
				elif now - int(_leave_since[id]) > LEAVE_DAYS * DAY:
					add("guest_leaving", now, "guest:%d" % id, "guest %d has been on its way out for %d ticks (node %d)" % [id, now - int(_leave_since[id]), g.node])
			else:
				_leave_since.erase(id)
		if g.state == Guest.State.QUEUING and now - g.queue_start_tick > g.patience_s * 27 / 10 * SimClock.TICKS_PER_SECOND + 3 * DAY:
			add("guest_waits", now, "guest:%d" % id, "guest %d has queued %d ticks (patience %d s) for goal %d" % [id, now - g.queue_start_tick, g.patience_s, g.goal_id])
		if g.happiness < 0 or g.happiness > 1000000 or g.energy < 0 or g.energy > 1000000:
			add("range", now, "guest:%d" % id, "guest %d has happiness %d energy %d" % [id, g.happiness, g.energy])
	var gone: Array[int] = []
	for id: int in _g_sig.keys():
		if not live.has(id):
			gone.append(id)
	for id: int in gone:
		_g_sig.erase(id)
		_g_since.erase(id)
		_leave_since.erase(id)
	best_guests = maxi(best_guests, inside)


## An open ride whose entrance or exit path is not joined to the gate: guests
## who board are shut in for good (see the QA report).
func _islands(park: Park, now: int) -> void:
	var gate: int = park.world.gate_node
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or (r.state != Ride.State.OPEN and r.state != Ride.State.TESTING):
			continue
		for pair: Array in [["entrance", r.join_node], ["exit", r.exit_node]]:
			var node_id: int = int(pair[1])
			if node_id != 0 and not ParkWatch.joined(park.world.paths, node_id, gate):
				add("ride_island", now, "ride:%d:%s" % [id, pair[0]], "ride %d (%s) is open but its %s path (node %d) is not joined to the park gate" % [id, r.name, pair[0], node_id])


func _rides(park: Park, now: int) -> void:
	var live: Dictionary[int, bool] = {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		live[id] = true
		var name: String = "%s #%d" % [r.def.id, id]
		var closed: bool = r.state == Ride.State.CLOSED or r.demolish_pending
		if closed and (r.rider_count() > 0):
			if not _r_closed_since.has(id):
				_r_closed_since[id] = now
			elif now - int(_r_closed_since[id]) > EMPTY_TICKS:
				add("ride_not_empty", now, "ride:%d" % id, "%s closed %d ticks ago and still carries %d riders (state %d, phase %d)" % [name, now - int(_r_closed_since[id]), r.rider_count(), r.state, r.phase])
		else:
			_r_closed_since.erase(id)
		if closed and r.queue.size() > 0 and r.state == Ride.State.CLOSED and not r.demolish_pending:
			if now - int(_r_closed_since.get(-id, now)) > 3 * DAY:
				add("queue_on_closed", now, "ride:%d" % id, "%s is closed with %d guests in its line" % [name, r.queue.size()])
			if not _r_closed_since.has(-id):
				_r_closed_since[-id] = now
		else:
			_r_closed_since.erase(-id)
		# An open ride with a line must complete cycles.
		if r.state == Ride.State.OPEN and r.queue.size() > 0:
			var progress: int = r.cycles_total + r.riders_total
			if int(_r_cycles.get(id, -1)) != progress:
				_r_cycles[id] = progress
				_r_moved[id] = now
			elif now - int(_r_moved.get(id, now)) > NOT_RUNNING_TICKS:
				add("ride_idle", now, "ride:%d" % id, "%s is open with %d guests in line and has run nothing for %d ticks (phase %d)" % [name, r.queue.size(), now - int(_r_moved[id]), r.phase])
		else:
			_r_cycles.erase(id)
			_r_moved.erase(id)
		if r.condition < 0 or r.condition > 100:
			add("range", now, "ride:%d" % id, "%s has condition %d" % [name, r.condition])
		var cap: int = park.rides.queue_capacity(r)
		if cap > 0 and r.queue.size() > cap + 4:
			add("range", now, "ride:%d:queue" % id, "%s has %d guests in a line that holds %d" % [name, r.queue.size(), cap])
		if r.track != null:
			for t: TrackTrain in r.track.trains:
				if not is_finite(t.front) or not is_finite(t.speed) or not is_finite(t.stall):
					add("nan", now, "ride:%d" % id, "%s has a train with a position or speed that is not a number" % name)
					break
	var gone: Array[int] = []
	for id: int in _r_cycles.keys():
		if not live.has(id):
			gone.append(id)
	for id: int in gone:
		_r_cycles.erase(id)
		_r_moved.erase(id)
		_r_closed_since.erase(id)
		_r_closed_since.erase(-id)


func _staff(park: Park, now: int) -> void:
	var live: Dictionary[int, bool] = {}
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.member(id)
		if m == null:
			continue
		live[id] = true
		if not m.seg_a.is_finite() or not m.seg_b.is_finite():
			add("nan", now, "staff:%d" % id, "staff %d (%s) has a position that is not a number" % [id, m.kind])
		if m.state == StaffMember.State.WORKING:
			if m.work_end > 0 and now - m.work_end > 2 * DAY:
				stuck_staff += 1
				add("staff_stuck", now, "staff:%d" % id, "%s %d has been working %d ticks past the end of its job (%s, target %d)" % [m.kind, id, now - m.work_end, m.job, m.job_target])
			_s_sig.erase(id)
			continue
		# A walker with a zone small enough to hold no path to walk stands still on
		# purpose, so only staff with no zone count while they wander.
		if m.state == StaffMember.State.WANDERING and not m.zone.is_empty():
			_s_sig.erase(id)
			continue
		var sig: String = "%d:%d:%s" % [m.state, m.node, m.job]
		if _s_sig.get(id, "") != sig:
			_s_sig[id] = sig
			_s_since[id] = now
		elif now - int(_s_since[id]) > STAFF_STUCK_TICKS:
			stuck_staff += 1
			add("staff_stuck", now, "staff:%d" % id, "%s %d stands at node %d in state %d for %d ticks (job '%s' target %d)" % [m.kind, id, m.node, m.state, now - int(_s_since[id]), m.job, m.job_target])
	var gone: Array[int] = []
	for id: int in _s_sig.keys():
		if not live.has(id):
			gone.append(id)
	for id: int in gone:
		_s_sig.erase(id)
		_s_since.erase(id)


func _counts(park: Park, now: int) -> void:
	var f: Finance = park.finance
	if absi(f.cash) > MAX_CASH:
		add("range", now, "cash", "cash is %d" % f.cash)
	if f.enabled and (f.loan < 0 or f.loan > maxi(f.max_loan, 100000000)):
		add("range", now, "loan", "loan %d with a maximum of %d" % [f.loan, f.max_loan])
	if park.rating.value < 0 or park.rating.value > 1000:
		add("range", now, "rating", "park rating is %d" % park.rating.value)
	var limit: int = park.scenario.def.guest_limit if park.scenario.def != null else 2000
	if limit > 0 and park.guests.in_park > limit + MAX_GUESTS_OVER_LIMIT:
		add("range", now, "guests", "%d guests inside with a limit of %d" % [park.guests.in_park, limit])
	if park.guests.ids.size() > 20000:
		add("range", now, "guest_list", "%d guest objects" % park.guests.ids.size())
	if park.staff.ids.size() > StaffStore.MAX_STAFF:
		add("range", now, "staff_list", "%d staff" % park.staff.ids.size())
	if park.world.paths.ids.size() > PathGraph.MAX_NODES:
		add("range", now, "paths", "%d path pieces" % park.world.paths.ids.size())
	if park.command_log.size() > Park.MAX_LOG:
		add("range", now, "command_log", "the command log holds %d entries" % park.command_log.size())
	if not f.ledger_ok:
		add("ledger", now, "ledger_ok", "Finance.ledger_ok is false")
	if park.research.points < 0 or park.research.points > Research.MAX_POINTS:
		add("range", now, "research", "research points %d" % park.research.points)
