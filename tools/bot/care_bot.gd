# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bot/prosper_bot.gd"
## The careful bot, for long runs of a park that does well. It plays like a
## good keeper and uses only the commands a player has:
##   - a handyman for every 120 guests, a mechanic for every 3 rides, a guard
##     for every 300 guests where vandalism is on, an entertainer for every 300;
##   - food, drink and restroom stalls and shops follow the guest number, and a
##     bench and a bin stand next to every stall;
##   - a new ride whenever cash allows (the reserve of the prospering bot stays)
##     and there are 30 guests or more for each ride;
##   - a ride that is worn out or very old is taken down, and the kind comes up
##     again as a new ride;
##   - prices are the game's own suggestion, set on the first day of a month;
##   - tracked rides come as a person would build them: a coaster early, then about
##     one for every four or five flat rides, a design with two trains every second
##     time, trains set to the most the track allows;
##   - when cash runs short it takes the ways out of the cash card: a loan while the
##     bank lends, and staff the park does not need are let go.
## Like the others it keeps no state: every choice comes from the park and the
## seed, so a saved and loaded park goes on the same.

const GUESTS_PER_RIDE: int = 30
const MAX_RIDES: int = 70
const OLD_MONTHS: int = 150

## How many of the rides the park wants next are tried in a day (the goal bot tries more).
var ride_wish_depth: int = 6
## The mix of flat and tracked rides. The goal bot has its own plans and turns this off.
var care_mix: bool = true
## The cash card steps: a loan while the bank lends, staff cut. The goal bot uses them too.
var care_cash: bool = true


## Staff the park does not need are let go when cash is short, one a time, as the cash card
## suggests. Nobody is let go while the money is fine.
func _trim_staff(park: Park) -> void:
	if not care_cash or not _cash_short(park):
		return
	var guests: int = park.guests.in_park
	for kind: String in ["entertainer", "security", "handyman", "mechanic"]:
		var want: int = 0
		match kind:
			"handyman":
				want = maxi(1, guests / 150)
			"mechanic":
				want = 1 + park.rides.ids.size() / 5
			"security":
				want = 0 if guests < 150 else 1
			"entertainer":
				want = 0 if guests < 100 else 1
		var extra: int = park.staff.count_of(kind) - want
		for id: int in park.staff.ids:
			if extra <= 0:
				break
			var m: StaffMember = park.staff.member(id)
			if m != null and m.kind == kind and _do(park, StaffArea.staff_fire(id)).ok:
				extra -= 1


## True when the cash card would speak: cash under its safe line or below zero, a month end
## below zero still counts, or the calm line of the card says last month lost more than half the cash.
func _cash_short(park: Park) -> bool:
	var f: Finance = park.finance
	if not f.enabled:
		return false
	return f.cash < maxi(0, UiCashWatch.safe_line(park)) or f.cash < 0 or f.negative_month_ends > 0 or UiCashWatch.early_hint(park) != ""


## The first step of the cash card: borrow while the bank lends, enough for the safe line and a bit more.
func _money(park: Park) -> void:
	super._money(park)
	_cash_card_loan(park)


func _cash_card_loan(park: Park) -> void:
	if not care_cash or not _cash_short(park):
		return
	var lend: int = UiCashWatch.borrowable(park)
	if lend <= 0:
		return
	var need: int = 2 * maxi(UiCashWatch.safe_line(park), 300000) - park.finance.cash
	var amount: int = mini(lend, (maxi(need, 100000) + 99999) / 100000 * 100000)
	if amount >= 100000:
		_do(park, ParkArea.take_loan(amount))


## A ride is taken down when it is worn out, or old and tired.
func _replace_worn(park: Park) -> void:
	if park.rides.ids.size() < 4:
		return
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.state != Ride.State.OPEN or r.demolish_pending:
			continue
		var old: bool = r.age_months(park.clock.tick) >= OLD_MONTHS and r.condition < 50
		if r.condition < 30 or old:
			_do(park, RideArea.ride_demolish(id))
			return


## Prices as the game suggests, once a month.
func _prices(park: Park) -> void:
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.state != Ride.State.OPEN or park.finance.admission == "entrance":
			continue
		var want: int = park.rides.fair_price(park, r)
		want -= want % 10
		if want != r.price and want > 0:
			_do(park, RideArea.ride_set(id, "price", want))
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s == null or s.def.kind == "restroom":
			continue
		var fair: int = park.stalls.fair_price(park, s)
		fair -= fair % 10
		if s.price != fair and fair > 0:
			_do(park, RideArea.stall_price(id, fair))
	if park.finance.admission != "rides":
		var fee: int = ParkArea.suggested_fee(park)
		if fee != park.finance.entrance_fee:
			_do(park, ParkArea.entrance_fee(fee))


# What the park wants --------------------------------------------------------------------------

## Rides the park wants next: none while the guests per ride are few.
func _ride_wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rides: int = park.rides.ids.size()
	if rides >= MAX_RIDES:
		return out
	var tracked_have: int = _tracked_count(park)
	var designs: Array[Dictionary] = []
	if care_mix and rides >= 3:
		designs = _design_wishes(park, tracked_have)
	if rides >= 4 and park.guests.in_park < GUESTS_PER_RIDE * rides:
		# The first coaster does not wait for the guests: a person builds it early.
		if tracked_have == 0:
			return designs
		return out
	var defs: Array[RideDef] = []
	for def: RideDef in _flat_defs(park):
		defs.append(def)
	for id: String in _tracked_ids(park):
		if rides >= 3:
			defs.append(park.defs.ride(id))
	var have: Dictionary[String, int] = {}
	for id: int in park.rides.ids:
		var k: String = park.rides.ride(id).def.id
		have[k] = int(have.get(k, 0)) + 1
	var scored: Array[Dictionary] = []
	for def: RideDef in defs:
		var n: int = int(have.get(def.id, 0))
		if n >= 4 or (def.is_boat_hire() and n >= 1):
			continue
		var late: int = 0 if (def.kind != "tracked" or park.clock.day_count() % 15 == 0) else 300000000
		scored.append({"kind": "tracked" if def.kind == "tracked" else "ride", "def": def.id, "want": n + 1, "score": n * 100000000 + def.build_cost + late - (400000000 if def.kind == "tracked" and late == 0 else 0)})
	if rides >= 3 and not care_mix:
		for design_id: String in park.defs.design_ids():
			var design: TrackDesign = park.defs.designs.get(design_id)
			if design != null and design.availability(park).is_empty() and not _design_ride_exists(park, design_id):
				scored.append({"kind": "design", "def": design_id, "want": 1, "score": 50000000 + _h(1, design_id.hash()) % 1000000})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) < int(b["score"]) or (int(a["score"]) == int(b["score"]) and str(a["def"]) < str(b["def"])))
	for w: Dictionary in scored:
		out.append({"kind": w["kind"], "def": w["def"], "want": w["want"]})
	if care_mix and not designs.is_empty():
		# A coaster first, then one for every four or five flat rides.
		if tracked_have == 0 or tracked_have * 5 <= rides - tracked_have:
			designs.append_array(out)
			return designs
		out.append_array(designs)
	return out


func _tracked_count(park: Park) -> int:
	var n: int = 0
	for id: int in park.rides.ids:
		if park.rides.ride(id).is_tracked():
			n += 1
	return n


## Designs not built yet, as wishes: cheap first, a design with two trains first on every second
## turn, and the list turned by the day so that a design that does not fit does not hold up the rest.
## A footprint longer than the map is left out, as a player would see it at once.
func _design_wishes(park: Park, tracked_have: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var short: int = mini(park.world.width, park.world.height) - 4
	var long: int = maxi(park.world.width, park.world.height) - 4
	for design_id: String in park.defs.design_ids():
		var design: TrackDesign = park.defs.designs.get(design_id)
		if design == null or not design.availability(park).is_empty() or _design_ride_exists(park, design_id):
			continue
		if mini(design.box.size.x, design.box.size.y) > short or maxi(design.box.size.x, design.box.size.y) > long:
			continue
		list.append({"id": design_id, "cost": design.flat_cost, "two": design.trains >= 2})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["cost"]) < int(b["cost"]) or (int(a["cost"]) == int(b["cost"]) and str(a["id"]) < str(b["id"])))
	var wanted_two: bool = tracked_have % 2 == 1
	var first: Array[Dictionary] = []
	var rest: Array[Dictionary] = []
	for d: Dictionary in list:
		if bool(d["two"]) == wanted_two:
			first.append(d)
		else:
			rest.append(d)
	# Twos first on odd turns, ones first on even turns, each list turned by the day.
	var out: Array[Dictionary] = []
	var turn: int = park.clock.day_count()
	for part: Array[Dictionary] in [first, rest]:
		for i: int in mini(part.size(), 2):
			out.append({"kind": "design", "def": str(part[(turn + i) % part.size()]["id"]), "want": 1})
	return out


## What a design costs to place and join: its price and two thousand for the gates and paths.
func _design_price(park: Park, design_id: String) -> int:
	var design: TrackDesign = park.defs.designs.get(design_id)
	return (design.flat_cost if design != null else TRACKED_CASH) + 200000


func _wish_cost(park: Park, w: Dictionary) -> int:
	if care_mix and str(w["kind"]) == "design":
		return _design_price(park, str(w["def"]))
	return super._wish_cost(park, w)


func _afford(park: Park, w: Dictionary) -> bool:
	if care_mix and str(w["kind"]) == "design":
		return park.finance.cash >= _design_price(park, str(w["def"])) + _reserve(park)
	return super._afford(park, w)


## A new design gets as many trains as the track allows, as a player drags the trains up on the ride card.
func _try_design(park: Park, design_id: String, d: int) -> int:
	var rid: int = super._try_design(park, design_id, d)
	if rid > 0 and care_mix:
		var r: Ride = park.rides.ride(rid)
		if r != null and r.is_tracked():
			var most: int = r.track.max_trains()
			if most > r.track.train_count:
				var command: Dictionary = TrackArea.track_trains(rid, most, r.track.cars)
				if park.check(command).ok and park.finance.cash > _design_price(park, design_id):
					_do(park, command)
	return rid


## The stall of a kind the park has the fewest of, as a wish for one more.
func _stall_wish(park: Park, kind: String) -> Dictionary:
	var ids: Array = park.defs.stalls.keys()
	ids.sort()
	var best: String = ""
	var best_have: int = 99
	for id: String in ids:
		var s: StallDef = park.defs.stall(id)
		if s.kind != kind or not RideArea.is_available(park, id):
			continue
		var n: int = _have(park, {"kind": "stall", "def": id}, 0)
		if n < best_have:
			best_have = n
			best = id
	if best == "":
		return {}
	return {"kind": "stall", "def": best, "want": best_have + 1}


func _wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var guests: int = park.guests.in_park
	var rides: int = park.rides.ids.size()
	var night: bool = park.scenario.def != null and park.scenario.def.night
	var vandals: bool = park.scenario.def != null and park.scenario.def.vandalism
	var flat: Array[RideDef] = []
	for def: RideDef in _flat_defs(park):
		if not def.is_boat_hire():
			flat.append(def)
	var rw: Array[Dictionary] = _ride_wishes(park)
	if rides == 0 and not flat.is_empty():
		out.append({"kind": "ride", "def": flat[0].id, "want": 1})
	# The first of each kind a park needs.
	for kind: String in ["food", "drink", "restroom"]:
		if _count_kind(park, kind) < 1:
			var w: Dictionary = _stall_wish(park, kind)
			if not w.is_empty():
				out.append(w)
	out.append({"kind": "staff", "def": "handyman", "want": 1})
	out.append({"kind": "staff", "def": "mechanic", "want": 1})
	if not rw.is_empty():
		out.append(rw[0])
	# A bench and a bin next to every stall.
	var stalls: int = park.stalls.ids.size()
	out.append({"kind": "stall_item", "def": "bench", "want": stalls})
	out.append({"kind": "stall_item", "def": "litter_bin", "want": stalls})
	# Stalls follow the guests.
	var targets: Dictionary = {"food": 1 + guests / 100, "drink": 1 + guests / 100, "restroom": 1 + guests / 80, "shop": guests / 200}
	for kind: String in ["food", "drink", "restroom", "shop"]:
		if _count_kind(park, kind) < int(targets[kind]):
			var more: Dictionary = _stall_wish(park, kind)
			if not more.is_empty():
				out.append(more)
	# Staff follow the guests and the rides.
	out.append({"kind": "staff", "def": "handyman", "want": maxi(1, (guests + 119) / 120)})
	out.append({"kind": "staff", "def": "mechanic", "want": maxi(1, (rides + 2) / 3)})
	if vandals:
		out.append({"kind": "staff", "def": "security", "want": maxi(1, (guests + 299) / 300)})
	if guests > 100:
		out.append({"kind": "staff", "def": "entertainer", "want": 1 + guests / 300})
	out.append({"kind": "item", "def": "bench", "want": mini(40, 2 + guests / 40)})
	out.append({"kind": "item", "def": "litter_bin", "want": mini(40, 2 + guests / 40)})
	if night:
		out.append({"kind": "item", "def": "lamp", "want": mini(40, 4 + guests / 60)})
	for i: int in range(1, mini(rw.size(), ride_wish_depth)):
		out.append(rw[i])
	out.append({"kind": "scenery", "def": "", "want": 6 + 6 * clampi(park.clock.year() - 1, 0, 2)})
	if RideArea.is_available(park, "queue_screen") and guests > 120:
		out.append({"kind": "item", "def": "queue_screen", "want": 1})
	return out


# Items beside stalls --------------------------------------------------------------------------

func _have(park: Park, w: Dictionary, d: int) -> int:
	if str(w["kind"]) != "stall_item":
		return super._have(park, w, d)
	var count: int = 0
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s != null and _stall_has_item(park, s, str(w["def"])):
			count += 1
	return count


func _attempt(park: Park, w: Dictionary, d: int) -> bool:
	if str(w["kind"]) != "stall_item":
		return super._attempt(park, w, d)
	var ok: bool = _try_item_near_stall(park, str(w["def"]), d)
	var key: String = "stall_item:%s" % str(w["def"])
	if ok:
		built[key] = built.get(key, 0) + 1
	else:
		gave_up[key] = gave_up.get(key, 0) + 1
	return ok


func _stall_has_item(park: Park, s: Stall, def_id: String) -> bool:
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			for n: PathNode in park.world.paths.nodes_at(s.tile + Vector2i(dx, dy)):
				if n.items.has(def_id):
					return true
	return false


func _try_item_near_stall(park: Park, def_id: String, d: int) -> bool:
	var count: int = park.stalls.ids.size()
	for k: int in count:
		var s: Stall = park.stalls.stall(park.stalls.ids[(k + d) % count])
		if s == null or _stall_has_item(park, s, def_id):
			continue
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				var nodes: Array[PathNode] = park.world.paths.nodes_at(s.tile + Vector2i(dx, dy))
				if nodes.is_empty():
					continue
				for edge: int in 4:
					var command: Dictionary = WorldArea.item_place(nodes[0].id, edge, def_id)
					if park.check(command).ok:
						return _do(park, command).ok
	return false
