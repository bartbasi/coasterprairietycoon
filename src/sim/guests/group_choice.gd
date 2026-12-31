# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GroupChoice
extends RefCounted
## Which members of a group go on a ride, and how much the whole group likes
## it (DESIGN 7.18). Groups split up at rides: the members who like a ride go
## on it and the others wait at the exit. A child never waits without a
## grown-up (an adult or a teen) and rides only with one aboard. A member who
## waited out the last rides weighs more in the leader's next choice, so each
## member gets its turn.
##
## begin() reads the members into a small cache; fit() and riders_for() read
## the cache. Scratch only: nothing here is saved.

## Rides waited out that still count for a member's turn (Guest.group_turns),
## and how much more its wishes weigh in the ride choice for each.
const MAX_TURNS: int = 4
const TURN_WEIGHT: int = 2

var _ids: PackedInt32Array = PackedInt32Array()
var _hi: PackedInt32Array = PackedInt32Array()
var _lo: PackedInt32Array = PackedInt32Array()
var _limit: PackedInt32Array = PackedInt32Array()
var _weight: PackedInt32Array = PackedInt32Array()
var _queasy: PackedByteArray = PackedByteArray()
var _child: PackedByteArray = PackedByteArray()
var _total: int = 0
## The most intense and the most sickening ride any member takes: past
## either, nobody rides, so fit() can stop at once.
var _hi_most: int = -1
var _limit_most: int = -1
var _guests: Array[Guest] = []
## The riders fit() found last, as bits in group order.
var _last_mask: int = 0


## Reads what each member in list (group order) takes into the cache.
func begin(store: GuestStore, list: PackedInt32Array) -> void:
	var n: int = list.size()
	_ids = list
	_hi.resize(n)
	_lo.resize(n)
	_limit.resize(n)
	_weight.resize(n)
	_queasy.resize(n)
	_child.resize(n)
	_guests.resize(n)
	_total = 0
	_hi_most = -1
	_limit_most = -1
	for i: int in n:
		var m: Guest = store.by_id.get(list[i])
		_guests[i] = m
		if m == null:
			# Takes nothing, weighs nothing.
			_hi[i] = -1
			_lo[i] = 0
			_limit[i] = -1
			_weight[i] = 0
			_queasy[i] = 0
			_child[i] = 0
			continue
		_hi[i] = m.intensity_high
		_lo[i] = mini(m.intensity_low, m.intensity_high)
		_limit[i] = GuestStore.NAUSEA_LIMIT[clampi(m.nausea_class, 0, 3)]
		_weight[i] = 1 + TURN_WEIGHT * clampi(m.group_turns, 0, MAX_TURNS)
		_queasy[i] = 1 if m.nausea >= 400 * GuestStore.K else 0
		_child[i] = 1 if m.age_band == GuestGroups.AGE_CHILD else 0
		_total += _weight[i]
		_hi_most = maxi(_hi_most, _hi[i])
		_limit_most = maxi(_limit_most, _limit[i])


## The group's fit for a ride in thousandths, on the scale of a guest alone's
## fit (7.8): each member who would ride adds 1000 when the ride is thrilling
## enough for it and 500 when tame, times its weight, over the weight of the
## whole group. 0 when the group cannot split for the ride. Pure.
func fit(intensity: int, nausea: int, ride: Ride) -> int:
	if intensity > _hi_most or nausea > _limit_most:
		_last_mask = 0
		return 0
	var mask: int = _riders_mask(intensity, nausea, ride)
	_last_mask = mask
	if mask == 0:
		return 0
	var sum: int = 0
	for i: int in _ids.size():
		if mask & (1 << i) != 0:
			sum += (1000 if intensity >= _lo[i] else 500) * _weight[i]
	return maxi(1, sum / maxi(1, _total))


## The most times any rider of the last fit() has ridden ride_id, for the
## novelty of the ride to the ones who would go on it (7.8). Pure.
func ridden(ride_id: int) -> int:
	var most: int = 0
	for i: int in _guests.size():
		if _last_mask & (1 << i) != 0 and _guests[i] != null:
			most = maxi(most, _guests[i].rides_ridden.get(ride_id, 0))
	return most


## The members who ride, in group order. Bit i of veto set keeps member i off
## (the price is too high for it, or for whoever pays for it). Empty when the
## group cannot split for the ride. Pure.
func riders_for(ride: Ride, veto: int = 0) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var mask: int = _riders_mask(maxi(0, ride.intensity), ride.nausea, ride, veto)
	for i: int in _ids.size():
		if mask & (1 << i) != 0:
			out.append(_ids[i])
	return out


## Bit i set for member i if it rides: every member who takes the ride and is
## not vetoed, but a child only with a grown-up aboard, and a child never
## waits without a grown-up. When every grown-up would ride and a child
## waits, the grown-up who waited out the fewest rides stays with it (on a tie
## the one the ride suits least, then the later one). 0 when no such split
## exists. Pure.
func _riders_mask(intensity: int, nausea: int, ride: Ride, veto: int = 0) -> int:
	var small: bool = ride == null or ride.def == null or ride.def.small_riders
	var n: int = _ids.size()
	var mask: int = 0
	var grown: int = 0
	for i: int in n:
		if veto & (1 << i) != 0:
			continue
		# Member i takes the ride on its own wishes: not too intense or too
		# sickening for it, nothing sickening while it is queasy, and a child
		# only on a ride for small riders.
		if intensity > _hi[i] or nausea > _limit[i] or (_queasy[i] != 0 and nausea >= 300) or (_child[i] != 0 and not small):
			continue
		mask |= 1 << i
		if _child[i] == 0:
			grown += 1
	if grown == 0:
		return 0
	var child_waits: bool = false
	var grown_waits: bool = false
	for i: int in n:
		# A member not found (weight 0) neither rides nor waits.
		if mask & (1 << i) == 0 and _weight[i] > 0:
			if _child[i] != 0:
				child_waits = true
			else:
				grown_waits = true
	if not child_waits or grown_waits:
		return mask
	if grown < 2:
		# The only grown-up aboard would have to stay with the children.
		return 0
	var stay: int = -1
	var stay_fit: int = 0
	for i: int in n:
		if mask & (1 << i) == 0 or _child[i] != 0:
			continue
		var f: int = 1000 if intensity >= _lo[i] else 500
		if stay < 0 or _weight[i] < _weight[stay] or (_weight[i] == _weight[stay] and f <= stay_fit):
			stay = i
			stay_fit = f
	return mask & ~(1 << stay)
