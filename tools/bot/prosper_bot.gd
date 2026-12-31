# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bot/play_bot.gd"
## The prospering bot. It plays the park to grow it and keep it in the black,
## through the same commands as the all-parks bot, and does not run the random
## actions of that one (no price swings, no closing windows, no park closing).
## Money sense:
##   - a reserve of two months of running costs is never spent on building;
##   - a loan is taken only to build a ride, and only while the park earns
##     money (or in its first months), and is paid back from spare cash;
##   - staff, stalls, benches and bins follow the number of guests;
##   - the next ride is a kind the park does not have yet, cheapest first;
##   - a ride worn below 30 percent is taken down and its kind comes up again;
##   - prices follow the fair price (the all-parks bot's `_prices`), and a
##     campaign runs when cash is plentiful.
## It is stateless like the all-parks bot: every choice comes from the park and
## the seed, so a saved and loaded park goes on the same.

const RESERVE_MONTHS: int = 2
const MIN_RESERVE: int = 300000
const RUNNING: PackedStringArray = ["L25", "L26", "L27", "L28", "L29", "L30", "L31", "L32", "L33", "L34"]


func _day(park: Park) -> void:
	var d: int = park.clock.day_count()
	_caretaker_plain(park, d)
	_money(park)
	if park.clock.day() == 1:
		_prices(park)
	_build_pass(park, d)
	_staff_size(park, d)
	if park.clock.day() == 2:
		# Research and marketing cost money every month: only a park that earns pays for them.
		if _last_profit(park) > 0 and park.finance.cash > 6 * _reserve(park):
			if park.clock.month_count() % 4 == 0:
				_research(park)
			_campaigns(park, d)
	if d % 10 == 3:
		_replace_worn(park)
	if d % 12 == 5:
		_trim_staff(park)


## Opens, tests and clears rides. Nothing is closed for fun.
func _caretaker_plain(park: Park, _d: int) -> void:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		match r.state:
			Ride.State.CLOSED:
				if r.demolish_pending:
					continue
				var problem: String = park.rides.open_problem(park, r)
				if problem == "":
					_do(park, RideArea.ride_open(id))
				elif problem == "needs_test" and r.test_fail == "":
					_do(park, RideArea.ride_test(id, true))
				else:
					_remember_closed(r, problem if r.test_fail == "" else "test failed: " + r.test_fail)
			Ride.State.CRASHED:
				_do(park, RideArea.ride_clear(id))
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s != null and not s.open:
			_do(park, RideArea.stall_open(id, true))


# Money --------------------------------------------------------------------------------------

## Running costs of the month before, in cents, from the ledger.
func _running_costs(park: Park) -> int:
	var t: Dictionary = park.finance.month_totals(1)
	var sum: int = 0
	for key: String in RUNNING:
		sum += -int(t.get(key, 0))
	return maxi(0, sum)


func _reserve(park: Park) -> int:
	return maxi(MIN_RESERVE, RESERVE_MONTHS * _running_costs(park))


## Income minus running costs of the month before, construction left out.
func _last_profit(park: Park) -> int:
	var t: Dictionary = park.finance.month_totals(1)
	var income: int = 0
	for key: String in ["L10", "L11", "L12", "L13", "L14"]:
		income += int(t.get(key, 0))
	return income - _running_costs(park)


func _next_wish_cost(park: Park) -> int:
	for w: Dictionary in _ride_wishes(park):
		return _wish_cost(park, w)
	return 0


func _wish_cost(park: Park, w: Dictionary) -> int:
	if str(w["kind"]) == "design":
		return TRACKED_CASH
	var def: RideDef = park.defs.ride(str(w["def"]))
	if def == null:
		return 0
	if str(w["kind"]) == "tracked":
		return maxi(TRACKED_CASH, def.build_cost)
	return BoatHire.list_cost(def, BoatHire.default_count(def)) if def.is_boat_hire() else def.build_cost


func _money(park: Park) -> void:
	var f: Finance = park.finance
	if not f.enabled:
		return
	var reserve: int = _reserve(park)
	var cost: int = _next_wish_cost(park)
	var room: int = f.max_loan - f.loan
	var earning: bool = _last_profit(park) >= 0 or park.clock.month_count() < 4
	if cost > 0 and f.cash < cost + reserve and room >= 100000 and earning:
		var need: int = cost + reserve - f.cash
		var cap: int = f.max_loan if _last_profit(park) > 0 else f.max_loan / 2
		var amount: int = mini(room, cap - f.loan)
		amount = mini(amount, (need + 99999) / 100000 * 100000)
		amount = amount / 100000 * 100000
		if amount >= 100000:
			_do(park, ParkArea.take_loan(amount))
	elif f.cash < 100000 and room >= 100000:
		_do(park, ParkArea.take_loan(mini(room, 500000) / 100000 * 100000))
	elif f.loan > 0 and f.cash > 3 * reserve + cost:
		var pay: int = mini(f.loan, (f.cash - 2 * reserve - cost) / 100000 * 100000)
		if pay >= 100000:
			_do(park, ParkArea.repay_loan(pay))


func _afford(park: Park, w: Dictionary) -> bool:
	var cash: int = park.finance.cash
	var reserve: int = _reserve(park)
	var def_id: String = str(w["def"])
	match str(w["kind"]):
		"ride", "tracked":
			return cash >= _wish_cost(park, w) + reserve
		"design":
			return cash >= TRACKED_CASH + reserve
		"stall":
			var s: StallDef = park.defs.stall(def_id)
			return s != null and cash >= s.build_cost + reserve / 2
		"staff":
			return cash >= StaffStore.HIRE_FEE + reserve / 2
	return cash >= 20000 + reserve / 4


# What the park wants -------------------------------------------------------------------------

func _count_kind(park: Park, kind: String) -> int:
	var n: int = 0
	for id: int in park.stalls.ids:
		if park.stalls.stall(id).def.kind == kind:
			n += 1
	return n


## Rides the park wants next, the kinds it has not got first, cheapest first.
## Empty when it has enough rides for its size.
func _ride_wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var guests: int = park.guests.in_park
	var target: int = mini(40, 3 + park.clock.month_count() / 3 + guests / 50)
	if park.rides.ids.size() >= target:
		return out
	var defs: Array[RideDef] = []
	for def: RideDef in _flat_defs(park):
		defs.append(def)
	for id: String in _tracked_ids(park):
		if park.rides.ids.size() >= 3:
			defs.append(park.defs.ride(id))
	var have: Dictionary[String, int] = {}
	for id: int in park.rides.ids:
		var k: String = park.rides.ride(id).def.id
		have[k] = int(have.get(k, 0)) + 1
	var scored: Array[Dictionary] = []
	for def: RideDef in defs:
		var n: int = int(have.get(def.id, 0))
		if n >= 3 or (def.is_boat_hire() and n >= 1):
			continue
		# A coaster comes up first only every fifteenth day: a map that has no room
		# for it must not stop the park from growing with more flat rides.
		var late: int = 0 if (def.kind != "tracked" or park.clock.day_count() % 15 == 0) else 300000000
		scored.append({"kind": "tracked" if def.kind == "tracked" else "ride", "def": def.id, "want": n + 1, "score": n * 100000000 + def.build_cost + late - (400000000 if def.kind == "tracked" and late == 0 else 0)})
	# A ready-made design fits where a hand built coaster does not, so it comes
	# before the generic coaster of its type, once the park has a few rides.
	if park.rides.ids.size() >= 3:
		for design_id: String in park.defs.design_ids():
			var design: TrackDesign = park.defs.designs.get(design_id)
			if design != null and design.availability(park).is_empty() and not _design_ride_exists(park, design_id):
				scored.append({"kind": "design", "def": design_id, "want": 1, "score": 50000000 + _h(1, design_id.hash()) % 1000000})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) < int(b["score"]) or (int(a["score"]) == int(b["score"]) and str(a["def"]) < str(b["def"])))
	for w: Dictionary in scored:
		out.append({"kind": w["kind"], "def": w["def"], "want": w["want"]})
	return out


func _wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var guests: int = park.guests.in_park
	var rides: int = park.rides.ids.size()
	var night: bool = park.scenario.def != null and park.scenario.def.night
	var flat: Array[RideDef] = []
	for def: RideDef in _flat_defs(park):
		if not def.is_boat_hire():
			flat.append(def)
	var rw: Array[Dictionary] = _ride_wishes(park)
	if rides == 0 and not flat.is_empty():
		out.append({"kind": "ride", "def": flat[0].id, "want": 1})
	for pair: Array in [["burger_stall", 1], ["soft_drink_stall", 1], ["restroom", 1]]:
		out.append({"kind": "stall", "def": str(pair[0]), "want": int(pair[1])})
	out.append({"kind": "item", "def": "bench", "want": 2})
	out.append({"kind": "item", "def": "litter_bin", "want": 2})
	out.append({"kind": "staff", "def": "handyman", "want": 1})
	out.append({"kind": "staff", "def": "mechanic", "want": 1})
	if not rw.is_empty():
		out.append(rw[0])
	# Stalls follow the guests: a food or drink stall for every 45, a restroom for every 90.
	var eaters: int = _count_kind(park, "food") + _count_kind(park, "drink")
	if eaters < 2 + guests / 45:
		var ids: Array = park.defs.stalls.keys()
		ids.sort()
		var best: String = ""
		var best_have: int = 99
		for id: String in ids:
			var s: StallDef = park.defs.stall(id)
			if s.kind != "food" and s.kind != "drink" or not RideArea.is_available(park, id):
				continue
			var n: int = _have(park, {"kind": "stall", "def": id}, 0)
			if n < best_have:
				best_have = n
				best = id
		if best != "":
			out.append({"kind": "stall", "def": best, "want": best_have + 1})
	if _count_kind(park, "restroom") < 1 + guests / 90:
		out.append({"kind": "stall", "def": "restroom", "want": _count_kind(park, "restroom") + 1})
	out.append({"kind": "item", "def": "bench", "want": mini(20, 2 + guests / 40)})
	out.append({"kind": "item", "def": "litter_bin", "want": mini(20, 2 + guests / 40)})
	if night:
		out.append({"kind": "item", "def": "lamp", "want": mini(20, 4 + guests / 60)})
	out.append({"kind": "staff", "def": "handyman", "want": mini(6, 1 + guests / 150)})
	out.append({"kind": "staff", "def": "mechanic", "want": mini(6, 1 + rides / 5)})
	if guests > 150:
		out.append({"kind": "staff", "def": "security", "want": 1 + guests / 400})
	if guests > 100:
		out.append({"kind": "staff", "def": "entertainer", "want": 1 + guests / 300})
	for i: int in range(1, mini(rw.size(), 6)):
		out.append(rw[i])
	out.append({"kind": "scenery", "def": "", "want": 6 + 6 * clampi(park.clock.year() - 1, 0, 2)})
	if RideArea.is_available(park, "queue_screen") and guests > 120:
		out.append({"kind": "item", "def": "queue_screen", "want": 1})
	return out


## Training and zones are left alone. The staff a park has is kept to its size.
func _staff_size(_park: Park, _d: int) -> void:
	pass


func _trim_staff(park: Park) -> void:
	# More handymen than the park needs cost wages for nothing.
	var guests: int = park.guests.in_park
	if park.finance.cash >= _reserve(park):
		return
	for kind: String in ["entertainer", "security", "handyman", "mechanic"]:
		var want: int = 0
		match kind:
			"handyman":
				want = 1 + guests / 150
			"mechanic":
				want = 1 + park.rides.ids.size() / 5
			"security":
				want = 0 if guests < 150 else 1
			"entertainer":
				want = 0 if guests < 100 else 1
		if park.staff.count_of(kind) > want:
			for id: int in park.staff.ids:
				var m: StaffMember = park.staff.member(id)
				if m != null and m.kind == kind:
					_do(park, StaffArea.staff_fire(id))
					return


func _replace_worn(park: Park) -> void:
	if park.rides.ids.size() < 4:
		return
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.condition < 30 and r.state == Ride.State.OPEN and not r.demolish_pending:
			_do(park, RideArea.ride_demolish(id))
			return
