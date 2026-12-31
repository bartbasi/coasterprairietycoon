# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GuestGroups
extends RefCounted
## Guest groups (DESIGN 7.18): couples, families and teens who arrive, choose,
## ride and leave together. Only scenarios with the groups switch make them.
##
## The first member is the leader. It picks the ride most members enjoy
## (GroupChoice) and walks as any guest does. The others follow: they copy its
## moves and make no choices of their own, so they cost less than a guest
## alone. At a ride the members who like it join the line, each on its own and
## "apart", and the rest wait at the exit; at a stall every member joins. When
## it is done a member waits at the meeting point, which is where the first
## one finished (the ride's exit when the group split). When nobody is apart
## any more the group comes together again and the leader decides. Nobody is
## lost for good: a member that cannot reach the meeting point makes the group
## meet at the park gate, and when WAIT_LIMIT_S seconds pass with nobody apart
## still in a line, aboard or at a counter, the group meets where the first
## member still apart stands.
##
## This is the guest store's helper and calls its working functions. It keeps
## the member lists, which are rebuilt from the guests on load, and the
## meeting points, which are saved.

const AGE_CHILD: int = 0
const AGE_TEEN: int = 1
const AGE_ADULT: int = 2
## Guest.group_wait values.
const WITH: int = 0
const APART: int = 1
const WAITING: int = 2

## The draw at spawn (7.18): alone 30%, couple 25%, family 25%, teens 20%.
const ALONE_UP_TO: int = 30
const COUPLE_UP_TO: int = 55
const FAMILY_UP_TO: int = 80
## Teens' thrill classes: Moderate 20%, Keen 50%, Daredevil 30%.
const TEEN_CLASS_UP_TO: PackedInt32Array = [20, 70, 100]
const TEEN_CASH_PERCENT: int = 60
## The longest the waiting members wait for the ones still apart. Not in
## DESIGN 7.18: a working number for the game-designer to confirm.
const WAIT_LIMIT_S: int = 300
## A member thinks T61 only after waiting this long (7.18).
const WAIT_THOUGHT_S: int = 30
## A member who does not hold the group's clock (7.17) still leaves once
## its own visit has run this many times its length, so no group stays for ever.
const VISIT_BACKSTOP: int = 2
## A group stays for an unhappy member while its mean happiness is at least
## this (the mark a guest alone leaves at, 7.17), unless a member is sick.
const GROUP_UNHAPPY: int = 150000
## Two adults and three children. A loaded group bigger than this is refused.
const MAX_SIZE: int = 5
## Where each follower walks beside the leader, by its place in the group.
const BESIDE: Array[Vector3] = [Vector3.ZERO, Vector3(0.55, 0.0, 0.3), Vector3(-0.55, 0.0, 0.3),
	Vector3(0.3, 0.0, -0.55), Vector3(-0.3, 0.0, -0.55)]

## Group id to its present members in id order. The leader is the first.
var members: Dictionary[int, PackedInt32Array] = {}
## Group id to the path node where its members meet again, while apart.
var meet: Dictionary[int, int] = {}

## Who rides and how the group likes a ride (7.18). Scratch, not saved.
var choice: GroupChoice = GroupChoice.new()


func clear() -> void:
	members = {}
	meet = {}


## The present members of a group, leader first. Pure.
func members_of(group_id: int) -> PackedInt32Array:
	return members.get(group_id, PackedInt32Array())


## True while g leads a group whose other members all walk with it. Pure.
func together(store: GuestStore, g: Guest) -> bool:
	if g.group_id == 0 or g.group_wait != WITH or g.follow != 0:
		return false
	var list: PackedInt32Array = members_of(g.group_id)
	if list.size() < 2 or list[0] != g.id:
		return false
	for i: int in range(1, list.size()):
		var m: Guest = store.by_id.get(list[i])
		if m == null or m.follow != g.id:
			return false
	return true


## True when the group has a member who is not a child. Pure.
func has_grown_up(store: GuestStore, group_id: int) -> bool:
	for id: int in members_of(group_id):
		var m: Guest = store.by_id.get(id)
		if m != null and m.age_band != AGE_CHILD:
			return true
	return false


# ---------------------------------------------------------------- arrival


## Draws a group at the road (7.18) and spawns it. Returns how many guests
## came, so the arrival count can stay the same with groups on.
func spawn(store: GuestStore, park: Park, now: int) -> int:
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.ARRIVALS)
	var roll: int = rng.randi_range(0, 99)
	var ages: PackedInt32Array = PackedInt32Array()
	if roll < ALONE_UP_TO:
		ages = [AGE_ADULT]
	elif roll < COUPLE_UP_TO:
		ages = [AGE_ADULT, AGE_ADULT]
	elif roll < FAMILY_UP_TO:
		ages = [AGE_ADULT, AGE_ADULT]
		for i: int in rng.randi_range(1, 3):
			ages.append(AGE_CHILD)
	else:
		for i: int in rng.randi_range(2, 4):
			ages.append(AGE_TEEN)
	if ages.size() == 1:
		store._spawn(park, now)
		return 1
	var group_id: int = store.next_id
	var list: PackedInt32Array = PackedInt32Array()
	for age: int in ages:
		store._spawn(park, now)
		var g: Guest = store.by_id[store.next_id - 1]
		g.group_id = group_id
		g.age_band = age
		if age == AGE_CHILD:
			_make_child(rng, g)
		elif age == AGE_TEEN:
			_make_teen(park, rng, g)
		if not list.is_empty():
			# Followers have no wakes: the leader moves them.
			g.follow = group_id
			g.wake_tick = -1
		list.append(g.id)
	members[group_id] = list
	sync(store, park, store.by_id[group_id], now)
	return ages.size()


## Children: Timid or Moderate, Low or Medium nausea class, no cash.
func _make_child(rng: RandomNumberGenerator, g: Guest) -> void:
	var roll: int = rng.randi_range(0, GuestStore.THRILL_UP_TO[1] - 1)
	var cls: int = 0 if roll < GuestStore.THRILL_UP_TO[0] else 1
	g.thrill_class = cls
	g.intensity_high = rng.randi_range(GuestStore.THRILL_HI_MIN[cls], GuestStore.THRILL_HI_MAX[cls])
	g.intensity_low = GuestStore.THRILL_LO[cls]
	roll = rng.randi_range(0, GuestStore.NAUSEA_UP_TO[1] - 1)
	g.nausea_class = 0 if roll < GuestStore.NAUSEA_UP_TO[0] else 1
	g.cash = 0


## Teens: keener on thrills, and cash from 60% of the scenario's range.
func _make_teen(park: Park, rng: RandomNumberGenerator, g: Guest) -> void:
	var roll: int = rng.randi_range(0, 99)
	var cls: int = 1
	while roll >= TEEN_CLASS_UP_TO[cls - 1]:
		cls += 1
	g.thrill_class = cls
	g.intensity_high = rng.randi_range(GuestStore.THRILL_HI_MIN[cls], GuestStore.THRILL_HI_MAX[cls])
	g.intensity_low = GuestStore.THRILL_LO[cls]
	var cash_min: int = 6000
	var cash_max: int = 14000
	if park.scenario.def != null:
		cash_min = park.scenario.def.guest_cash_min
		cash_max = maxi(cash_min, park.scenario.def.guest_cash_max)
	g.cash = rng.randi_range(cash_min * TEEN_CASH_PERCENT / 10000, cash_max * TEEN_CASH_PERCENT / 10000) * 100


# ---------------------------------------------------------------- following


## Puts the followers beside their leader after the leader moved or changed
## state. Cheap: a few copies per follower, no path work.
func sync(store: GuestStore, park: Park, leader: Guest, now: int) -> void:
	var list: PackedInt32Array = members_of(leader.group_id)
	if list.size() < 2 or list[0] != leader.id:
		return
	var state: Guest.State = leader.state
	var walking: bool = state == Guest.State.ARRIVING or state == Guest.State.AT_GATE \
			or state == Guest.State.WANDERING or state == Guest.State.WALKING \
			or state == Guest.State.LEAVING or state == Guest.State.SITTING
	# The leader's values are read once: nothing done to a member below
	# changes the leader.
	var node: int = leader.node
	var from_node: int = leader.from_node
	var path_version: int = leader.path_version
	var n: PathNode = park.world.paths.nodes.get(node)
	var tile: Vector2i = n.tile if n != null else Vector2i.ZERO
	var leader_id: int = leader.id
	var leader_inside: bool = leader.inside
	var goal: Guest.Goal = leader.goal
	var bench: bool = goal == Guest.Goal.BENCH
	# Members keep their own table seats while the leader sits (F23).
	var seated: bool = state == Guest.State.SITTING and bench
	var seg_a: Vector3 = leader.seg_a
	var seg_b: Vector3 = leader.seg_b
	var seg_t0: int = leader.seg_t0
	var seg_t1: int = leader.seg_t1
	var goal_id: int = leader.goal_id
	var goal_node: int = leader.goal_node
	if not walking:
		seg_a = leader.position_at(now)
	var by_id: Dictionary[int, Guest] = store.by_id
	var last: int = BESIDE.size() - 1
	for i: int in range(1, list.size()):
		var m: Guest = by_id.get(list[i])
		if m == null or m.follow != leader_id:
			continue
		var own_seat: bool = m.state == Guest.State.SITTING and m.goal == Guest.Goal.BENCH
		if own_seat and not seated:
			# The leader got up: so does everyone, all together.
			if m.container and store._table_seat(park, m) != null:
				store._bin_at_table(m)
			store._free_seat(m)
			own_seat = false
		var beside: Vector3 = BESIDE[i if i < last else last]
		m.node = node
		m.from_node = from_node
		m.path_version = path_version
		m.wake_tick = -1
		if walking:
			m.state = state
			m.seg_a = seg_a + beside
			m.seg_b = seg_b + beside
			m.seg_t0 = seg_t0
			m.seg_t1 = seg_t1
			# The leader's bench seat is its own: seats are counted per guest.
			# A member seated with it keeps its own seat.
			if not own_seat:
				m.goal = Guest.Goal.NONE if bench else goal
				m.goal_id = 0 if bench else goal_id
			m.goal_node = goal_node
		else:
			# Sick or busy: the others stand by.
			m.state = Guest.State.WANDERING
			var at: Vector3 = seg_a + beside
			m.seg_a = at
			m.seg_b = at
			m.seg_t0 = now
			m.seg_t1 = now
			m.goal = Guest.Goal.NONE
			m.goal_id = 0
		if m.inside:
			if not leader_inside:
				store._exit_park(park, m)
			elif n != null:
				store._crowd_set_tile(m, tile)


## The once a second update of a follower or a waiting member, in place of
## the choices a guest alone makes there.
func second(store: GuestStore, park: Park, g: Guest, now: int) -> void:
	if g.follow != 0:
		var leader: Guest = store.by_id.get(g.follow)
		if leader == null or leader.state == Guest.State.GONE or leader.group_id != g.group_id or leader.follow != 0:
			# Lost its leader without notice: it goes on by itself.
			g.follow = 0
			store._hold(g, now)
			store._schedule(g, now + 1)
		return
	# Waiting. A path edit can take the ground from under it.
	if g.path_version != park.world.paths.version or g.stranded_s > 0:
		store._check_stranded(park, g, now)
		if g.group_wait != WAITING:
			return
	if now - g.wait_tick >= WAIT_THOUGHT_S * SimClock.TICKS_PER_SECOND:
		# Once a wait is long enough to notice (repeats are held back by T61's
		# repeat time).
		store.think(park, g, "T61", 0)
	if now - g.wait_tick >= WAIT_LIMIT_S * SimClock.TICKS_PER_SECOND:
		if _busy(store, g.group_id):
			# A member still in a line, aboard or at a counter comes out on its
			# own (queue patience, the ride watchdog): wait another minute.
			g.wait_tick = now - (WAIT_LIMIT_S - 60) * SimClock.TICKS_PER_SECOND
			return
		give_up(store, park, g.group_id, now)


## True while a member apart is in a line, aboard a ride or at a stall. Pure.
func _busy(store: GuestStore, group_id: int) -> bool:
	for id: int in members_of(group_id):
		var m: Guest = store.by_id.get(id)
		if m == null or m.group_wait != APART:
			continue
		if m.state == Guest.State.QUEUING or m.state == Guest.State.RIDING or m.state == Guest.State.USING:
			return true
	return false


## A wake for a follower or a waiting member. True when it took the wake.
func took_wake(store: GuestStore, park: Park, g: Guest, now: int) -> bool:
	if g.follow != 0:
		return true
	if g.group_wait == WAITING and g.state != Guest.State.SICK:
		store._decide(park, g, now)
		return true
	return false


# ---------------------------------------------------------------- choices


## Reads g's group into the choice, for the leader's ride choice and the
## split at the ride (7.18). False when g is not in a group of two or more.
func begin_choice(store: GuestStore, g: Guest) -> bool:
	var list: PackedInt32Array = members_of(g.group_id)
	if list.size() < 2:
		return false
	choice.begin(store, list)
	return true


## The most urgent need in the group. Need codes are numbered from the most
## urgent (restroom) down, as _urgent_need() checks them. Pure.
func urgent(store: GuestStore, g: Guest) -> int:
	var best: int = store._urgent_need(g)
	for id: int in members_of(g.group_id):
		var m: Guest = store.by_id.get(id)
		if m == null or m == g:
			continue
		var need: int = store._urgent_need(m)
		if need != 0 and (best == 0 or need < best):
			best = need
	return best


## Who pays for g: a child's adult with the most cash (7.18), else g. Pure.
func payer(store: GuestStore, g: Guest) -> Guest:
	if g.group_id == 0 or g.age_band != AGE_CHILD:
		return g
	var best: Guest = null
	for id: int in members_of(g.group_id):
		var m: Guest = store.by_id.get(id)
		if m != null and m.age_band == AGE_ADULT and m.state != Guest.State.GONE and (best == null or m.cash > best.cash):
			best = m
	return best if best != null else g


## Called by _decide() for a member of a group. True when the member does not
## decide now: it follows, walks to the meeting point or waits there.
func hold(store: GuestStore, park: Park, g: Guest, now: int) -> bool:
	var list: PackedInt32Array = members_of(g.group_id)
	if list.size() < 2:
		g.follow = 0
		g.group_wait = WITH
		return false
	if g.follow != 0:
		return true
	if together(store, g):
		return false
	var paths: PathGraph = park.world.paths
	var spot: int = meet.get(g.group_id, 0)
	if spot == 0 or paths.node(spot) == null:
		spot = g.node
		meet[g.group_id] = spot
	if g.node != spot and paths.node(g.node) != null:
		var d: int = paths.distance(g.node, spot)
		if d == PathGraph.UNKNOWN or d > 0:
			if g.wait_tick == 0:
				# Once per split: the others wait long enough for this walk
				# (a long way round from another station of a transport ride).
				g.wait_tick = now
				_wait_for_walk(store, list, maxi(0, d), now)
			g.group_wait = APART
			store._set_goal(g, Guest.Goal.NONE, 0, spot, maxi(0, d), now)
			return true
		# It cannot get there (a cut path): the group meets at the park gate
		# instead, so nobody is lost (7.18).
		var gate: int = park.world.gate_node
		if spot != gate and paths.node(gate) != null:
			_meet_at(store, park, g.group_id, gate, now)
			return hold(store, park, g, now)
		# Not even the gate: the stranded rule (7.15) brings it there.
		g.group_wait = APART
		g.path_version = -1
		g.goal = Guest.Goal.NONE
		g.state = Guest.State.WANDERING
		store._hold(g, now)
		return true
	var started: bool = g.group_wait != WAITING
	if started:
		g.group_wait = WAITING
		g.wait_tick = now
	g.route = PackedInt32Array()
	if g.state != Guest.State.SITTING:
		g.goal = Guest.Goal.NONE
		g.goal_id = 0
		g.goal_node = 0
		g.state = Guest.State.WANDERING
		store._hold(g, now)
		_sit_down(store, park, g, now)
	g.wake_tick = -1
	try_regroup(store, park, g.group_id, now)
	return true


## Moves the meeting point, and sends the members waiting at the old one
## there.
func _meet_at(store: GuestStore, park: Park, group_id: int, spot: int, now: int) -> void:
	meet[group_id] = spot
	for id: int in members_of(group_id).duplicate():
		var m: Guest = store.by_id.get(id)
		if m == null or m.group_wait != WAITING:
			continue
		if m.state == Guest.State.SITTING:
			store._free_seat(m)
		m.state = Guest.State.WANDERING
		m.goal = Guest.Goal.NONE
		m.group_wait = APART
		m.wait_tick = 0
		store._decide(park, m, now)


## Moves the waiting members' limit so it ends no sooner than a minute after
## a walk of tiles path tiles from now.
func _wait_for_walk(store: GuestStore, list: PackedInt32Array, tiles: int, now: int) -> void:
	var start: int = now + tiles * GuestStore.WALK_TICKS + (60 - WAIT_LIMIT_S) * SimClock.TICKS_PER_SECOND
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m != null and m.group_wait == WAITING and m.wait_tick < start:
			m.wait_tick = start


## A waiting member takes a free bench seat on its piece (7.18).
func _sit_down(store: GuestStore, park: Park, g: Guest, now: int) -> void:
	var n: PathNode = park.world.paths.node(g.node)
	if n == null:
		return
	var key: int = store._free_bench(park, n)
	if key == 0:
		return
	store._bench_use[key] = store._bench_users(key) + 1
	g.state = Guest.State.SITTING
	g.goal = Guest.Goal.BENCH
	g.goal_id = key
	g.state_tick = now
	var edge: Vector2i = World.DIRS[key % 4]
	store._walk_to(g, n.center() + Vector3(edge.x * 1.5, 0.0, edge.y * 1.5), now)


## When nobody is apart, the group walks on together and the leader decides.
func try_regroup(store: GuestStore, park: Park, group_id: int, now: int) -> void:
	var list: PackedInt32Array = members_of(group_id)
	if list.is_empty():
		meet.erase(group_id)
		return
	var waiting: bool = false
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m == null:
			continue
		# A leaving member walks out on its own; one apart is still busy.
		if m.group_wait == APART or m.leave_reason != "":
			return
		if m.group_wait == WAITING:
			waiting = true
	if not waiting:
		return
	meet.erase(group_id)
	var leader: Guest = store.by_id[list[0]]
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m == null:
			continue
		if m.state == Guest.State.SITTING:
			store._free_seat(m)
		m.group_wait = WITH
		m.wait_tick = 0
		m.goal = Guest.Goal.NONE
		m.goal_id = 0
		m.goal_node = 0
		m.state = Guest.State.WANDERING
		if m != leader:
			m.follow = leader.id
			m.wake_tick = -1
	leader.follow = 0
	store._hold(leader, now)
	# With food in hand the family first looks for a table (F23).
	if not store.family_to_table(park, leader, list, now):
		store._decide(park, leader, now)
	sync(store, park, leader, now)


## The wait ran out and nobody apart is busy any more (a member stuck on its
## way back): the group meets where the first member still apart stands, so
## nobody is lost for good (7.18).
func give_up(store: GuestStore, park: Park, group_id: int, now: int) -> void:
	var list: PackedInt32Array = members_of(group_id).duplicate()
	var first: Guest = null
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m != null and m.group_wait == APART and m.leave_reason == "":
			first = m
			break
	if first == null:
		try_regroup(store, park, group_id, now)
		return
	var paths: PathGraph = park.world.paths
	var spot: int = first.node if paths.node(first.node) != null else park.world.gate_node
	if paths.node(spot) == null:
		return
	_meet_at(store, park, group_id, spot, now)
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m == null or m.group_wait != APART or m.leave_reason != "" or m.state == Guest.State.SICK:
			continue
		if m.state == Guest.State.WANDERING or m.state == Guest.State.WALKING:
			m.wait_tick = 0
			m.state = Guest.State.WANDERING
			m.goal = Guest.Goal.NONE
			store._decide(park, m, now)


# ---------------------------------------------------------------- leaving


## True when g reads the group's leaving clocks (7.17): the visit length and
## the rain. That is the first grown-up in the group's order, or the first
## member when there is none, or g itself when it is not in a group of two or
## more. A child with a grown-up never leaves on its own, so a child never
## holds the clock while a grown-up is with it. Pure.
func holds_clock(store: GuestStore, g: Guest) -> bool:
	var list: PackedInt32Array = members_of(g.group_id)
	if list.size() < 2:
		return true
	var first: int = 0
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m == null or m.state == Guest.State.GONE:
			continue
		if first == 0:
			first = id
		if m.age_band != AGE_CHILD:
			return id == g.id
	return first == g.id or first == 0


## True when the group stays although member g has been unhappy long enough
## to go home (7.17): its mean happiness is at least GROUP_UNHAPPY and nobody
## in it is sick. Pure.
func keeps_unhappy(store: GuestStore, g: Guest) -> bool:
	var list: PackedInt32Array = members_of(g.group_id)
	if list.size() < 2:
		return false
	var sum: int = 0
	var count: int = 0
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m == null or m.state == Guest.State.GONE:
			continue
		if m.state == Guest.State.SICK or m.nausea >= 750 * GuestStore.K:
			return false
		sum += m.happiness
		count += 1
	return count >= 2 and sum / count >= GROUP_UNHAPPY


## 7.18: when one member goes home they all do. Every member takes the reason.
## A group walking together leaves behind its leader; a group that is apart
## leaves member by member. True when it handled g.
func leave_together(store: GuestStore, park: Park, g: Guest, now: int) -> bool:
	var list: PackedInt32Array = members_of(g.group_id).duplicate()
	if list.size() < 2:
		return false
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m != null and m.leave_reason == "":
			m.leave_reason = g.leave_reason
	var leader: Guest = store.by_id.get(list[0])
	if leader != null and together(store, leader):
		if leader.state != Guest.State.RIDING and leader.state != Guest.State.SICK and leader.state != Guest.State.LEAVING:
			store._start_leaving(park, leader, now)
		sync(store, park, leader, now)
		return true
	meet.erase(g.group_id)
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m == null or m.state == Guest.State.GONE:
			continue
		if m.follow != 0:
			m.follow = 0
			store._hold(m, now)
		m.group_wait = WITH
		if m.state == Guest.State.RIDING or m.state == Guest.State.SICK or m.state == Guest.State.LEAVING:
			continue
		store._start_leaving(park, m, now)
	return true


## Members that left the map (state GONE). A leader's followers go with it;
## the rest of the group may now be complete again. Runs once a tick before
## the gone guests are taken out.
func on_gone(store: GuestStore, park: Park, now: int) -> void:
	var i: int = 0
	while i < store._gone_ids.size():
		var g: Guest = store.by_id.get(store._gone_ids[i])
		i += 1
		if g == null or g.group_id == 0:
			continue
		var group_id: int = g.group_id
		var list: PackedInt32Array = members_of(group_id)
		var at: int = list.find(g.id)
		if at < 0:
			continue
		list.remove_at(at)
		if list.is_empty():
			members.erase(group_id)
			meet.erase(group_id)
			continue
		members[group_id] = list
		var new_leader: Guest = store.by_id.get(list[0])
		for id: int in list.duplicate():
			var m: Guest = store.by_id.get(id)
			if m == null or m.follow != g.id:
				continue
			if not m.inside:
				# Outside with its leader: it goes too.
				m.follow = 0
				store._set_gone(m)
			elif m == new_leader:
				m.follow = 0
				store._schedule(m, now + 1)
			else:
				m.follow = new_leader.id
		if new_leader != null and new_leader.state != Guest.State.GONE:
			try_regroup(store, park, group_id, now)


# ---------------------------------------------------------------- the gate, rides and stalls


## The gate for a group walking together: if one is turned away they all are.
func at_gate(store: GuestStore, park: Park, g: Guest, now: int) -> void:
	var list: PackedInt32Array = members_of(g.group_id).duplicate()
	var fees: PackedInt32Array = PackedInt32Array()
	var payers: PackedInt32Array = PackedInt32Array()
	var owed: PackedInt32Array = PackedInt32Array()
	var refused: bool = false
	for id: int in list:
		var m: Guest = store.by_id[id]
		var fee: int = store._gate_fee(park, m)
		fees.append(fee)
		var p: Guest = payer(store, m)
		if fee > 0 and store._too_dear(p, fee, park.rides.entry_value):
			refused = true
		var at: int = payers.find(p.id)
		if at < 0:
			payers.append(p.id)
			owed.append(fee)
		else:
			owed[at] += fee
	for i: int in payers.size():
		if store.by_id[payers[i]].cash < owed[i]:
			refused = true
	if refused:
		for id: int in list:
			store._turned_away(store.by_id[id])
		g.state = Guest.State.LEAVING
		g.goal = Guest.Goal.EXIT
		if not store._step_or_wait(park, g, park.world.arrival_node, now):
			for id: int in list:
				store._set_gone(store.by_id[id])
			return
		sync(store, park, g, now)
		return
	for i: int in list.size():
		var m: Guest = store.by_id[list[i]]
		store._enter(park, m, payer(store, m), fees[i], now)
	store._decide(park, g, now)
	sync(store, park, g, now)


## The leader reached a ride with its group (7.18). The family splits when the
## ride refuses small riders: the adult who most wants it rides (the keenest,
## the highest i_hi) and the rest go to the exit. Otherwise everyone rides.
func at_ride(store: GuestStore, park: Park, g: Guest, ride: Ride, now: int) -> void:
	var list: PackedInt32Array = members_of(g.group_id).duplicate()
	# The members who like the ride and its price go on it; the others wait
	# at the exit, never a child without a grown-up (7.18).
	var riders: PackedInt32Array = PackedInt32Array()
	var dear: int = 0
	if begin_choice(store, g):
		var prices: PackedInt32Array = PackedInt32Array()
		for id: int in list:
			prices.append(store._price_for(park, store.by_id[id], ride))
		dear = _too_dear_mask(store, list, prices, park.rides.fair_price(park, ride))
		if dear & 1 != 0:
			# The leader (first in list) turns the price down as a guest alone
			# would and remembers that, even when the others go on.
			store.think(park, g, "T07", ride.id)
			store._note_refusal(g, Guest.Goal.RIDE, ride.id, now, true)
		riders = choice.riders_for(ride, dear)
		for k: int in list.size():
			var short: int = _cash_veto(store, list, prices, _mask_of(list, riders))
			if short == 0:
				break
			dear |= short
			riders = choice.riders_for(ride, dear)
	if riders.is_empty():
		if dear != 0 and dear & 1 == 0:
			store.think(park, g, "T07", ride.id)
		store._refuse(park, g, now, true)
		return
	var split: bool = riders.size() < list.size()
	var station: int = maxi(0, park.rides.station_at_join(ride, g.goal_node))
	if park.rides.expected_wait(park, ride, station) > g.patience_s or not park.rides.queue_has_room(ride, station):
		store.think(park, g, "T09", ride.id)
		store._refuse(park, g, now, true)
		return
	var goal_node: int = g.goal_node
	for id: int in list:
		var m: Guest = store.by_id[id]
		m.follow = 0
		m.group_wait = APART
		store._hold(m, now)
	if split:
		meet[g.group_id] = ride.exit_node if park.world.paths.node(ride.exit_node) != null else g.node
	else:
		meet.erase(g.group_id)
	var joined: int = 0
	for id: int in riders:
		var m: Guest = store.by_id[id]
		m.goal = Guest.Goal.RIDE
		m.goal_id = ride.id
		m.goal_node = goal_node
		if park.rides.queue_has_room(ride, station) and park.rides.join_queue(park, ride, m.id, station):
			store._queue_up(park, m, ride, station, now)
			joined += 1
	if joined == 0:
		_back_together(store, park, g, list)
		store.think(park, g, "T09", ride.id)
		store._refuse(park, g, now, true)
		sync(store, park, g, now)
		return
	# The rest wait (at the exit when the family split). A member who waits
	# this ride out has a bigger say in the next choice (group_turns).
	for id: int in list:
		var m: Guest = store.by_id[id]
		if m.state == Guest.State.QUEUING:
			m.group_turns = 0
		else:
			m.group_turns = mini(GroupChoice.MAX_TURNS, m.group_turns + 1)
	for id: int in list:
		var m: Guest = store.by_id[id]
		if m.state != Guest.State.QUEUING:
			m.goal = Guest.Goal.NONE
			m.goal_id = 0
			m.state = Guest.State.WANDERING
			store._decide(park, m, now)


## The leader reached a stall with its group. Everyone buys at a food, drink
## or souvenir stall and uses a restroom; first aid is for whoever feels sick
## and the cash machine for the leader. The others wait at the stall.
func at_stall(store: GuestStore, park: Park, g: Guest, stall: Stall, now: int) -> void:
	var list: PackedInt32Array = members_of(g.group_id).duplicate()
	var service: String = stall.def.service_kind()
	var restroom: bool = stall.def.kind == "restroom"
	# Only a member who needs it goes to the counter, by the thresholds of a
	# guest alone, with free hands for food and drink (7.18).
	var users: PackedInt32Array = PackedInt32Array()
	for id: int in list:
		if _wants(store, store.by_id[id], g, stall):
			users.append(id)
	if users.is_empty():
		store._refuse(park, g, now, true)
		return
	if not restroom:
		# A member who finds the price too high, or whose payer does, or who
		# cannot be paid for, does not buy and waits for the others (7.18).
		var prices: PackedInt32Array = PackedInt32Array()
		for id: int in users:
			prices.append(store._stall_price_for(store.by_id[id], stall))
		var dear: int = _too_dear_mask(store, users, prices, park.stalls.fair_price(park, stall))
		var lead_at: int = users.find(g.id)
		if lead_at >= 0 and dear & (1 << lead_at) != 0:
			# The leader turns it down as a guest alone would and remembers
			# that, so the group does not walk back here at once.
			store.think(park, g, "T30", stall.id)
			store._note_refusal(g, Guest.Goal.STALL, stall.id, now, true)
		var chosen: int = ((1 << users.size()) - 1) & ~dear
		for k: int in users.size():
			var short: int = _cash_veto(store, users, prices, chosen)
			if short == 0:
				break
			chosen &= ~short
		var buying: PackedInt32Array = PackedInt32Array()
		for i: int in users.size():
			if chosen & (1 << i) != 0:
				buying.append(users[i])
		if buying.is_empty():
			if dear != 0 and (lead_at < 0 or dear & (1 << lead_at) == 0):
				store.think(park, g, "T30", stall.id)
			store._refuse(park, g, now, true)
			return
		users = buying
	for id: int in list:
		var m: Guest = store.by_id[id]
		m.follow = 0
		m.group_wait = APART
		store._hold(m, now)
	meet[g.group_id] = g.node
	var goal_node: int = g.goal_node
	var joined: int = 0
	for id: int in users:
		var m: Guest = store.by_id[id]
		m.goal = Guest.Goal.STALL
		m.goal_id = stall.id
		m.goal_node = goal_node
		if park.stalls.join(park, stall, m.id):
			store._use_stall(park, m, stall, now)
			joined += 1
	if joined == 0:
		_back_together(store, park, g, list)
		store._refuse(park, g, now, stall.node != 0)
		sync(store, park, g, now)
		return
	for id: int in list:
		var m: Guest = store.by_id[id]
		if m.state != Guest.State.USING:
			m.goal = Guest.Goal.NONE
			m.goal_id = 0
			m.state = Guest.State.WANDERING
			store._decide(park, m, now)


## True when member m of leader g's group goes to the counter of stall: the
## leader alone at a cash machine; at first aid one who feels sick; at a
## restroom, food or drink stall one at the seek level of a guest alone
## (food and drink with free hands); at a shop one without the item. Pure.
func _wants(store: GuestStore, m: Guest, g: Guest, stall: Stall) -> bool:
	match stall.def.service_kind():
		"cash":
			return m == g
		"first_aid":
			return m.nausea >= 400 * GuestStore.K
	match stall.def.kind:
		"restroom":
			return store._at_seek_level(m, GuestStore.NEED_RESTROOM)
		"drink":
			return store._at_seek_level(m, GuestStore.NEED_THIRST)
		"food":
			return store._at_seek_level(m, GuestStore.NEED_HUNGER)
	return not m.items.has(stall.def.id)


## Bit i set for each member of list whose price is above what it, or the one
## who pays for it, thinks fair. Pure.
func _too_dear_mask(store: GuestStore, list: PackedInt32Array, prices: PackedInt32Array, fair: int) -> int:
	var mask: int = 0
	for i: int in list.size():
		if store._too_dear(payer(store, store.by_id[list[i]]), prices[i], fair):
			mask |= 1 << i
	return mask


## The first payer (in list order) who cannot pay for every member set in
## chosen: the bit of the last member it pays for other than itself, or its
## own bit when it pays only for itself. 0 when everyone can be paid for. Pure.
func _cash_veto(store: GuestStore, list: PackedInt32Array, prices: PackedInt32Array, chosen: int) -> int:
	for i: int in list.size():
		if chosen & (1 << i) == 0:
			continue
		var p: Guest = payer(store, store.by_id[list[i]])
		var owed: int = 0
		var last_other: int = -1
		var own: int = -1
		for j: int in list.size():
			if chosen & (1 << j) == 0 or payer(store, store.by_id[list[j]]) != p:
				continue
			owed += prices[j]
			if list[j] == p.id:
				own = j
			else:
				last_other = j
		if p.cash < owed:
			return 1 << (last_other if last_other >= 0 else maxi(own, i))
	return 0


## Bit i set for each member of list that is in some. Pure.
func _mask_of(list: PackedInt32Array, some: PackedInt32Array) -> int:
	var mask: int = 0
	for i: int in list.size():
		if some.has(list[i]):
			mask |= 1 << i
	return mask


func _back_together(store: GuestStore, _park: Park, g: Guest, list: PackedInt32Array) -> void:
	for id: int in list:
		var m: Guest = store.by_id[id]
		m.group_wait = WITH
		if m != g:
			m.follow = g.id
			m.wake_tick = -1
	meet.erase(g.group_id)


## How many guests from place from in a line belong to that guest's group,
## one after another. 1 for a guest alone, 0 past the end. Pure.
func run_at_front(store: GuestStore, line: PackedInt32Array, from: int = 0) -> int:
	if from >= line.size():
		return 0
	var first: Guest = store.by_id.get(line[from])
	if first == null or first.group_id == 0:
		return 1
	var count: int = 1
	while from + count < line.size():
		var m: Guest = store.by_id.get(line[from + count])
		if m == null or m.group_id != first.group_id:
			break
		count += 1
	return count


# ---------------------------------------------------------------- reads


## A guest's group for the screens, as plain data. Empty when it is alone.
## "others": the other members' ids, so a panel can say "With 3 others";
## "waiting": true while it waits for them ("Waiting for the others");
## "waiting_for": the ids still apart; "kind": "family", "teens" or "couple";
## "leader": the leader's id. Pure.
func info(store: GuestStore, guest_id: int) -> Dictionary:
	var g: Guest = store.by_id.get(guest_id)
	if g == null or g.group_id == 0:
		return {}
	var list: PackedInt32Array = members_of(g.group_id)
	if list.size() < 2:
		return {}
	var others: PackedInt32Array = PackedInt32Array()
	var apart: PackedInt32Array = PackedInt32Array()
	var child: bool = false
	var adult: bool = false
	for id: int in list:
		var m: Guest = store.by_id.get(id)
		if m == null:
			continue
		child = child or m.age_band == AGE_CHILD
		adult = adult or m.age_band == AGE_ADULT
		if id == guest_id:
			continue
		others.append(id)
		if m.group_wait == APART:
			apart.append(id)
	var waiting: bool = g.group_wait == WAITING
	return {
		"group": g.group_id,
		"kind": "family" if child else ("couple" if adult else "teens"),
		"leader": list[0],
		"others": others,
		"waiting": waiting,
		"waiting_for": apart if waiting else PackedInt32Array(),
	}


# ---------------------------------------------------------------- saving


## The meeting points in group id order.
func meet_out() -> Array:
	var keys: Array = meet.keys()
	keys.sort()
	var out: Array = []
	for key: int in keys:
		out.append([key, meet[key]])
	return out


## Rebuilds the member lists from the loaded guests and checks every group
## field. A group that could not have happened is taken apart, and a broken
## follow link becomes a wait, so a tampered save never strands anyone.
func rebuild(store: GuestStore, park: Park, meet_data: Variant) -> void:
	clear()
	for id: int in store.ids:
		var g: Guest = store.by_id[id]
		if g.group_id == 0 or g.state == Guest.State.GONE:
			g.follow = 0
			g.group_wait = WITH
			continue
		var list: PackedInt32Array = members.get(g.group_id, PackedInt32Array())
		list.append(id)
		members[g.group_id] = list
	var group_ids: Array = members.keys()
	group_ids.sort()
	var now: int = park.clock.tick
	for group_id: int in group_ids:
		var list: PackedInt32Array = members[group_id]
		# The group id is its first member's id and members only ever leave.
		if list.size() > MAX_SIZE or group_id > list[0]:
			for id: int in list:
				var m: Guest = store.by_id[id]
				m.group_id = 0
				m.follow = 0
				m.group_wait = WITH
			members.erase(group_id)
			continue
		var leader: Guest = store.by_id[list[0]]
		if leader.follow != 0:
			leader.follow = 0
			leader.group_wait = WAITING
			leader.wait_tick = now
		for i: int in range(1, list.size()):
			var m: Guest = store.by_id[list[i]]
			if m.follow == 0:
				continue
			if m.follow != leader.id or leader.group_wait != WITH:
				m.follow = 0
				m.group_wait = WAITING
				m.wait_tick = now
			else:
				m.group_wait = WITH
				m.wake_tick = -1
		if list.size() == 1:
			leader.group_wait = WITH
	if meet_data is Array and (meet_data as Array).size() <= CheckedRead.MAX_LIST:
		for pair: Variant in meet_data:
			if not (pair is Array) or (pair as Array).size() != 2:
				continue
			if not CheckedRead.is_int_in(pair[0], 1, CheckedRead.MAX_ID) or not CheckedRead.is_int_in(pair[1], 1, CheckedRead.MAX_ID):
				continue
			if members.has(int(pair[0])) and park.world.paths.node(int(pair[1])) != null:
				meet[int(pair[0])] = int(pair[1])
