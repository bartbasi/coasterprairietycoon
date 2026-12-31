# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bot/prosper_bot.gd"
## A simple, sensible first-time player, for the question "can a park earn
## money at all". It builds five flat rides joined to the paths and opens them,
## two food and two drink stalls, a restroom, two benches and bins, two
## handymen and a mechanic. Prices are the suggested ones, set every month.
## No loan, no research, no campaigns, nothing random. It spends cash it has
## and keeps nothing back.


func _day(park: Park) -> void:
	_caretaker_plain(park, park.clock.day_count())
	if park.clock.day() == 1:
		_prices(park)
	_build_pass(park, park.clock.day_count())


func _money(_park: Park) -> void:
	pass


func _afford(park: Park, w: Dictionary) -> bool:
	var cash: int = park.finance.cash
	match str(w["kind"]):
		"ride":
			var def: RideDef = park.defs.ride(str(w["def"]))
			return def != null and cash >= def.build_cost + 20000
		"stall":
			var s: StallDef = park.defs.stall(str(w["def"]))
			return s != null and cash >= s.build_cost + 10000
		"staff":
			return cash >= StaffStore.HIRE_FEE + 10000
	return cash >= 20000


func _wishes(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rides: Array[RideDef] = []
	for def: RideDef in _flat_defs(park):
		if not def.is_boat_hire():
			rides.append(def)
	var food: Array[String] = _stall_ids(park, "food")
	var drink: Array[String] = _stall_ids(park, "drink")
	_add_ride(out, rides, 0)
	_add_stall(out, food, 0)
	_add_stall(out, drink, 0)
	_add_stall(out, ["restroom"], 0)
	_add_ride(out, rides, 1)
	_add_ride(out, rides, 2)
	out.append({"kind": "staff", "def": "handyman", "want": 1})
	out.append({"kind": "staff", "def": "mechanic", "want": 1})
	_add_stall(out, food, 1)
	_add_stall(out, drink, 1)
	_add_ride(out, rides, 3)
	_add_ride(out, rides, 4)
	out.append({"kind": "staff", "def": "handyman", "want": 2})
	out.append({"kind": "item", "def": "bench", "want": 2})
	out.append({"kind": "item", "def": "litter_bin", "want": 2})
	return out


func _add_ride(out: Array[Dictionary], rides: Array[RideDef], index: int) -> void:
	if index < rides.size():
		out.append({"kind": "ride", "def": rides[index].id, "want": 1})


func _add_stall(out: Array[Dictionary], ids: Array[String], index: int) -> void:
	if index < ids.size():
		out.append({"kind": "stall", "def": ids[index], "want": 1})


## Stall definitions of a kind that the park may build, cheapest first.
func _stall_ids(park: Park, kind: String) -> Array[String]:
	var defs: Array[StallDef] = []
	for id: String in park.defs.stalls.keys():
		var s: StallDef = park.defs.stall(id)
		if s != null and s.kind == kind and RideArea.is_available(park, id):
			defs.append(s)
	defs.sort_custom(func(a: StallDef, b: StallDef) -> bool: return a.build_cost < b.build_cost or (a.build_cost == b.build_cost and a.id < b.id))
	var out: Array[String] = []
	for s: StallDef in defs:
		out.append(s.id)
	return out


## Every price is the game's own suggestion, set on the first day of each month.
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
