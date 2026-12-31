# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bot/goal_bot.gd"
## The thrifty bot: a careful player who does not spend what the park has not
## earned. It is the second style next to the goal bot, used to tell a park
## that is too hard from a bot that spends too much. It uses only commands a
## player has, and keeps no state.
##   - Cheap, gentle rides first, the best guest room for the money, two of a
##     kind (three when nothing else is left), rougher rides only after those.
##     Three rides at the start, then one ride at a time: the next only when
##     every ride is open and a month old, and last month's profit was above zero.
##   - Stalls: the cheapest food, drink and restroom first, then one more of each
##     for every 200 guests (restrooms 150). No shops. Two benches and two bins.
##   - Staff: one handyman and one mechanic, one more of each for every 250
##     guests and every 6 rides. No guards, no entertainers.
##   - Prices as the game suggests. No research, no campaigns, no scenery.
##   - It never takes a loan. The loan is paid back whenever cash is above a
##     reserve of two months of costs, once the park has the rides its goal
##     needs. While it still wants rides for the goal, cash goes to the rides.

const MAX_PER_KIND: int = 2

## Rides built at the start before the one-at-a-time rule (`--start-rides=N`).
var start_rides: int = 3


func _init() -> void:
	ride_wish_depth = 1


func _day(park: Park) -> void:
	var d: int = park.clock.day_count()
	_caretaker_plain(park, d)
	if park.clock.day() == 1:
		_prices(park)
		_zones(park)
	_build_pass(park, d)
	_money(park)
	if park.clock.day() == 2 and park.research.funding > 0:
		_do(park, ParkArea.set_research(0))
	if d % 10 == 3:
		_replace_worn(park)


## True while the park still wants rides for its goal and a ride is left to build:
## not enough guest room, or the value is not there yet.
func _growing(park: Park) -> bool:
	if park.rides.ids.size() >= MAX_RIDES_GOAL or _pick_ride(park) == null:
		return false
	if _goal_guests(park) > 0 and _slots_have(park) < _slots_wanted(park):
		return true
	var v: int = _value_goal(park)
	return v > 0 and ParkHistory.park_value(park) < v * 11 / 10


## No new loan. Spare cash above the reserve goes to the loan once the rides are enough.
func _money(park: Park) -> void:
	var f: Finance = park.finance
	if not f.enabled or f.loan <= 0:
		return
	# A player reads the goal: the win is checked at the end of every day, so with the cash in hand and the
	# guests close to the number (85 percent), the loan goes at once and the day end finds it paid.
	if _kind(park) == "repay_loan" and park.guests.in_park * 100 >= _goal_guests(park) * 85 and f.cash >= f.loan:
		_do(park, ParkArea.repay_loan(f.loan))
		return
	if _growing(park):
		return
	var spare: int = f.cash - _reserve(park)
	var pay: int = mini(f.loan, spare / 100000 * 100000)
	if pay >= 100000:
		_do(park, ParkArea.repay_loan(pay))


func _afford(park: Park, w: Dictionary) -> bool:
	var cash: int = park.finance.cash
	var reserve: int = _reserve(park)
	match str(w["kind"]):
		"ride":
			return cash >= _wish_cost(park, w) + reserve
		"stall":
			var s: StallDef = park.defs.stall(str(w["def"]))
			return s != null and cash >= s.build_cost + reserve / 2
		"staff":
			return cash >= StaffStore.HIRE_FEE + reserve / 2
		"item", "stall_item":
			return cash >= 20000 + reserve / 4
	return false


## True when the park wants one more ride now.
func _wants_ride(park: Park) -> bool:
	var rides: int = park.rides.ids.size()
	if rides >= MAX_RIDES_GOAL:
		return false
	if rides < start_rides:
		return true
	if _last_profit(park) <= 0:
		return false
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.state != Ride.State.OPEN or r.age_months(park.clock.tick) < 1:
			return false
	if _goal_guests(park) > 0:
		return _slots_have(park) < _slots_wanted(park)
	return true


## The ride to build next: gentle, cheap to build and to run for the guest room it adds. A rougher
## ride only costs more in the score, so the park does not stop when the gentle rides are all built.
## Two of a kind, then three.
func _pick_ride(park: Park) -> RideDef:
	var have: Dictionary[String, int] = {}
	for id: int in park.rides.ids:
		var k: String = park.rides.ride(id).def.id
		have[k] = int(have.get(k, 0)) + 1
	for cap: int in range(MAX_PER_KIND, MAX_PER_KIND + 2):
		var best: RideDef = null
		var best_score: int = 0
		for def: RideDef in _flat_defs(park):
			if def.is_boat_hire() or def.category == "transport":
				continue
			var n: int = int(have.get(def.id, 0))
			if n >= cap:
				continue
			var score: int = (def.build_cost + 24 * def.run_cost) * 100 / maxi(1, _def_slots(def)) * (10 + 5 * n) / 10
			if def.intensity > 700:
				score = score * 2
			elif def.intensity > 450:
				score = score * 3 / 2
			if best == null or score < best_score:
				best = def
				best_score = score
		if best != null:
			return best
	return null


func _ride_wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _wants_ride(park):
		return out
	var best: RideDef = _pick_ride(park)
	if best != null:
		var n: int = 0
		for id: int in park.rides.ids:
			if park.rides.ride(id).def.id == best.id:
				n += 1
		out.append({"kind": "ride", "def": best.id, "want": n + 1})
	return out


## The cheapest stall of a kind, as a wish for one more of it.
func _cheap_stall(park: Park, kind: String) -> Dictionary:
	var ids: Array = park.defs.stalls.keys()
	ids.sort()
	var best: StallDef = null
	for id: String in ids:
		var s: StallDef = park.defs.stall(id)
		if s.kind != kind or not RideArea.is_available(park, id):
			continue
		if best == null or s.build_cost < best.build_cost:
			best = s
	if best == null:
		return {}
	return {"kind": "stall", "def": best.id, "want": _have(park, {"kind": "stall", "def": best.id}, 0) + 1}


func _wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var guests: int = park.guests.in_park
	var rides: int = park.rides.ids.size()
	var rw: Array[Dictionary] = _ride_wishes(park)
	if rides < start_rides and not rw.is_empty():
		out.append(rw[0])
	if rides >= 1:
		out.append({"kind": "staff", "def": "handyman", "want": 1})
		out.append({"kind": "staff", "def": "mechanic", "want": 1})
		for kind: String in ["food", "drink", "restroom"]:
			if _count_kind(park, kind) < 1:
				var w: Dictionary = _cheap_stall(park, kind)
				if not w.is_empty():
					out.append(w)
	if rides >= start_rides and not rw.is_empty():
		out.append(rw[0])
	var targets: Dictionary = {"food": 1 + guests / 200, "drink": 1 + guests / 200, "restroom": 1 + guests / 150}
	for kind: String in ["food", "drink", "restroom"]:
		if _count_kind(park, kind) < int(targets[kind]):
			var more: Dictionary = _cheap_stall(park, kind)
			if not more.is_empty():
				out.append(more)
	out.append({"kind": "staff", "def": "handyman", "want": 1 + guests / 250})
	out.append({"kind": "staff", "def": "mechanic", "want": 1 + rides / 6})
	if rides >= 1:
		out.append({"kind": "item", "def": "bench", "want": 2})
		out.append({"kind": "item", "def": "litter_bin", "want": 2})
	return out


## Two tries a day at most, and one new ride.
func _build_pass(park: Park, d: int) -> void:
	var tried: int = 0
	var done: int = 0
	for w: Dictionary in _wishes(park):
		if tried >= 8:
			break
		if _have(park, w, d) >= int(w["want"]) or not _afford(park, w):
			continue
		tried += 1
		if _attempt(park, w, d):
			done += 1
			if done >= 2:
				return
