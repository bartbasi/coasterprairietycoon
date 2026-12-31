# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Health checks on a running park. The tests and the soak call sample() on a
## fixed schedule. Every check reads state only.

## A guest that has not changed state, node or goal for this long is stuck.
## Waiting in a line, riding and using a stall legitimately last longer than a
## day, so those states get their own limit plus one day.
const DAY: int = SimClock.TICKS_PER_DAY

## Problems found so far, one line each, capped.
var problems: PackedStringArray = PackedStringArray()
var stuck_ids: PackedInt32Array = PackedInt32Array()
var samples: int = 0
var max_guests: int = 0

var _seen: Dictionary[int, String] = {}
var _since: Dictionary[int, int] = {}
var _last_guest_total: int = -1
## Guests whose goal is a ride or stall that is gone: since which tick.
var _dangling: Dictionary[int, int] = {}


func _problem(text: String) -> void:
	if problems.size() < 60:
		problems.append(text)


## True when the path node "from" is joined, by path and queue links, to the
## node "to" (the park gate, usually). Pure.
static func joined(graph: PathGraph, from: int, to: int) -> bool:
	if from == 0 or to == 0:
		return false
	var seen: Dictionary[int, bool] = {from: true}
	var todo: Array[int] = [from]
	while not todo.is_empty():
		var cur: int = todo.pop_back()
		if cur == to:
			return true
		var n: PathNode = graph.node(cur)
		if n == null:
			continue
		for dir: int in 4:
			var o: int = n.links[dir]
			if o != 0 and not seen.has(o):
				seen[o] = true
				todo.append(o)
	return false


## True when a guest is stuck at tick now, having stood in this state since
## the given tick. A group member that waits at the exit for the others is
## let go WAIT_LIMIT_S seconds after wait_tick (later when a member walks over
## from another station, which moves wait_tick on), so it is stuck only a day
## past that. Every other guest uses limit_for.
static func is_stuck(g: Guest, now: int, since: int) -> bool:
	if g.group_wait == GuestGroups.WAITING:
		return now > g.wait_tick + GuestGroups.WAIT_LIMIT_S * SimClock.TICKS_PER_SECOND + DAY
	return now - since > limit_for(g)


## Limit in ticks for a state, beyond which a guest counts as stuck.
static func limit_for(g: Guest) -> int:
	match g.state:
		Guest.State.QUEUING:
			# A guest leaves the line after 1.5 times its patience, and a queue
			# screen and an entertainer stretch patience up to 1.8 times.
			return g.patience_s * 27 / 10 * SimClock.TICKS_PER_SECOND + DAY
		Guest.State.RIDING:
			return GuestStore.RIDING_LIMIT + DAY
		Guest.State.USING, Guest.State.SITTING, Guest.State.SICK:
			return GuestStore.USING_LIMIT + DAY
	return DAY


## Looks at every guest and every number that must hold. Call it once per
## game day or more often.
func sample(park: Park) -> void:
	samples += 1
	var now: int = park.clock.tick
	var live: Dictionary[int, bool] = {}
	var inside: int = 0
	for id: int in park.guests.ids:
		var g: Guest = park.guests.guest(id)
		if g == null:
			_problem("tick %d: guest id %d is listed but has no object" % [now, id])
			continue
		live[id] = true
		if g.inside:
			inside += 1
		if g.state == Guest.State.GONE:
			continue
		var sig: String = "%d:%d:%d:%d:%d" % [g.state, g.node, g.goal, g.goal_id, g.seg_t1]
		# A guest that watches a fireworks show stands still on purpose (DESIGN 19.4),
		# and so does a group member that follows one who watches.
		var held: bool = g.watch_until >= 0
		if not held and g.follow != 0:
			var leader: Guest = park.guests.guest(g.follow)
			held = leader != null and leader.watch_until >= 0
		if _seen.get(id, "") != sig or held:
			_seen[id] = sig
			_since[id] = now
		elif is_stuck(g, now, int(_since[id])) and not stuck_ids.has(id):
			stuck_ids.append(id)
			_problem("tick %d: guest %d stuck for %d ticks (state %d, node %d, goal %d)" % [now, id, now - int(_since[id]), g.state, g.node, g.goal])
		if g.inside and g.state != Guest.State.LEAVING and g.state != Guest.State.RIDING:
			if not park.world.paths.has(g.node) and not (g.state == Guest.State.QUEUING or g.state == Guest.State.USING):
				_problem("tick %d: guest %d stands on path node %d that does not exist (state %d)" % [now, id, g.node, g.state])
		# A guest may head for a ride that was just taken down: it finds out on
		# arrival. Only one that still does a day later counts.
		var gone_goal: bool = (g.goal == Guest.Goal.RIDE and park.rides.ride(g.goal_id) == null) or (g.goal == Guest.Goal.STALL and park.stalls.stall(g.goal_id) == null)
		if not gone_goal:
			_dangling.erase(id)
		elif not _dangling.has(id):
			_dangling[id] = now
		elif now - int(_dangling[id]) >= DAY:
			_problem("tick %d: guest %d has headed for %s %d that does not exist since tick %d" % [now, id, "ride" if g.goal == Guest.Goal.RIDE else "stall", g.goal_id, int(_dangling[id])])
			_dangling[id] = now + 100000000
		if g.cash < 0:
			_problem("tick %d: guest %d has negative cash %d" % [now, id, g.cash])
		if g.hunger < 0 or g.thirst < 0 or g.restroom < 0 or g.nausea < 0:
			_problem("tick %d: guest %d has a negative need" % [now, id])
	# Forget guests that left the list, so the tables stay small.
	var gone: Array[int] = []
	for id: int in _seen.keys():
		if not live.has(id):
			gone.append(id)
	for id: int in gone:
		_seen.erase(id)
		_since.erase(id)
		_dangling.erase(id)
	max_guests = maxi(max_guests, inside)
	if park.guests.in_park < 0:
		_problem("tick %d: guests.in_park is negative (%d)" % [now, park.guests.in_park])
	if inside != park.guests.in_park:
		_problem("tick %d: guests.in_park is %d but %d guests are inside" % [now, park.guests.in_park, inside])
	if park.guests.arrivals_this_month < 0 or park.guests.turned_away_this_month < 0:
		_problem("tick %d: a monthly guest counter is negative" % now)
	if not park.finance.ledger_matches():
		_problem("tick %d: cash %d does not equal the ledger sum %d" % [now, park.finance.cash, park.finance.ledger_sum()])
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			_problem("tick %d: ride id %d is listed but has no object" % [now, id])
			continue
		if r.queue.size() > 100000 or r.riders_total < 0 or r.riders_this_month < 0:
			_problem("tick %d: ride %d has a bad count" % [now, id])
		for guest_id: int in r.queue:
			if park.guests.guest(guest_id) == null:
				_problem("tick %d: ride %d queue holds missing guest %d" % [now, id, guest_id])
				break
		for guest_id: int in r.riders:
			if guest_id != 0 and park.guests.guest(guest_id) == null:
				_problem("tick %d: ride %d holds missing rider %d" % [now, id, guest_id])
				break
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s == null:
			_problem("tick %d: stall id %d is listed but has no object" % [now, id])
			continue
		for guest_id: int in s.queue:
			if park.guests.guest(guest_id) == null:
				_problem("tick %d: stall %d queue holds missing guest %d" % [now, id, guest_id])
				break
	if _last_guest_total >= 0 and park.guests.next_id < _last_guest_total:
		_problem("tick %d: guest ids went backwards" % now)
	_last_guest_total = park.guests.next_id


func ok() -> bool:
	return problems.is_empty()
