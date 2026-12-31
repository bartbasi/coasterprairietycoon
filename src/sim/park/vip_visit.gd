# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name VipVisit
extends RefCounted
## VIP guests (DESIGN 7.19).
##
## A visit comes in two ways. A scenario may set it: "vip": {"months": [N,
## ...]} announces one at the end of scenario month N (month 1 is the start
## month). Otherwise, with the live park rating on, at most once a calendar
## year: at a month end after a full month of day ends at a rating of 650 or
## more, with chance 25%. A park without the live rating (Clover Meadow) only
## gets the visits its file sets, so it never draws a number for this.
##
## The visit is announced 2 days ahead with up to three demands fitted to the
## park: ride a ride of a category with excitement at least x, eat or drink
## an item, find no litter within 2 tiles of any path tile it stands on, and
## wait no more than 120 s in any queue. Watching fireworks comes with the
## show editor (DESIGN 19). The VIP is an ordinary guest with vip set, a large
## budget, a visit of 1,800 s and no price refusals (GuestStore.spawn_vip).
## All demands met: "VIP praise", f_market +0.25 for 2 months. None met:
## f_market -0.10 for 1 month. Otherwise nothing. The verdict is given when
## the VIP starts to leave. Thoughts: T62 on arrival, T63 for each ride or
## food demand met, T64 or T65 on the way out (DESIGN 8.2).
@warning_ignore_start("integer_division")

enum Phase { NONE, COMING, VISITING }

const RATING_FLOOR: int = 650
const CHANCE_PERCENT: int = 25
const NOTICE_TICKS: int = 2 * SimClock.TICKS_PER_DAY
const VISIT_S: int = 1800
## The VIP's budget in cents. "A large cash budget" (7.19): ten times the top
## of the usual guest range.
const CASH: int = 140000
const QUEUE_LIMIT_S: int = 120
## Demand kinds, in the order they are drawn from.
const KINDS: PackedStringArray = ["ride", "eat", "clean", "queue"]
## f_market changes in thousandths and how long they last (7.19).
const PRAISE_BOOST: int = 250
const PRAISE_TICKS: int = 2 * SimClock.TICKS_PER_MONTH
const SNUB_BOOST: int = -100
const SNUB_TICKS: int = SimClock.TICKS_PER_MONTH
const MAX_MONTHS: int = 1200

var phase: Phase = Phase.NONE
## When the VIP comes in at the road (COMING), the tick.
var arrive_tick: int = -1
## The VIP guest's id (VISITING), 0 otherwise.
var guest_id: int = 0
## The demands of the coming, current or last visit: {"kind", "category",
## "excitement", "item", "state"}. state is "open", "met" or "failed".
var demands: Array[Dictionary] = []
## "praise", "nothing" or "snub" for the last visit, "" before the first.
var last_result: String = ""
## Visits that ended in praise (a milestone may count them).
var praised: int = 0
## Calendar year of the last automatic announcement, 0 for none.
var last_year: int = 0
## Day ends in a row at a rating of 650 or more (only with the live rating).
var good_days: int = 0


## Problem with a scenario's "vip" object, or "". Pure.
static func problem(d: Dictionary) -> String:
	if d.is_empty():
		return ""
	for key: Variant in d.keys():
		if str(key) != "months":
			return "unknown key %s" % str(key)
	var list: Variant = d.get("months")
	if not (list is Array) or (list as Array).is_empty() or (list as Array).size() > 64:
		return "months must be a list of 1 to 64 scenario months"
	for v: Variant in list:
		if not SimRead.is_int_in(v, 1, MAX_MONTHS):
			return "months must be whole numbers from 1 to %d" % MAX_MONTHS
	return ""


## The scenario months that announce a visit, ascending. Pure.
static func set_months(def: ScenarioDef) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if def == null:
		return out
	var list: Variant = def.vip.get("months")
	if not (list is Array) or (list as Array).size() > 64:
		return out
	for v: Variant in list:
		if SimRead.is_int_in(v, 1, MAX_MONTHS):
			out.append(int(v))
	out.sort()
	return out


# The tick ------------------------------------------------------------------------

func end_day(park: Park) -> void:
	if not park.rating.live:
		return
	good_days = good_days + 1 if park.rating.value >= RATING_FLOOR else 0


func end_month(park: Park) -> void:
	if phase != Phase.NONE:
		return
	var month: int = park.clock.month_count() + 1
	if set_months(park.scenario.def).has(month):
		_announce(park)
		return
	if not park.rating.live or good_days < SimClock.DAYS_PER_MONTH or last_year == park.clock.year():
		return
	if park.rng.stream(RngStreams.MISC).randi_range(0, 99) >= CHANCE_PERCENT:
		return
	last_year = park.clock.year()
	_announce(park)


func tick(park: Park) -> void:
	if phase == Phase.NONE or not park.clock.is_second():
		return
	var now: int = park.clock.tick
	if phase == Phase.COMING:
		if now >= arrive_tick:
			_arrive(park, now)
		return
	var g: Guest = park.guests.guest(guest_id)
	if g == null or g.state == Guest.State.GONE or g.state == Guest.State.LEAVING:
		_finish(park, g)
		return
	if g.inside:
		_check(park, g, now)


## Draws the demands from what the park has now and sets the arrival.
func _announce(park: Park) -> void:
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.MISC)
	var choices: Array[Dictionary] = []
	var ride: Dictionary = _ride_demand(park, rng)
	if not ride.is_empty():
		choices.append(ride)
	var eat: Dictionary = _eat_demand(park, rng)
	if not eat.is_empty():
		choices.append(eat)
	choices.append({"kind": "clean"})
	choices.append({"kind": "queue"})
	# Three of them, drawn without repeats, kept in KINDS order.
	while choices.size() > 3:
		choices.remove_at(rng.randi_range(0, choices.size() - 1))
	demands = []
	for c: Dictionary in choices:
		var d: Dictionary = {"kind": c["kind"], "category": str(c.get("category", "")),
			"excitement": int(c.get("excitement", 0)), "item": str(c.get("item", "")), "state": "open"}
		demands.append(d)
	phase = Phase.COMING
	arrive_tick = park.clock.tick + NOTICE_TICKS
	guest_id = 0
	park.events.push("vip.announced", {"arrive_tick": arrive_tick, "demands": demands.duplicate(true)})


## A category with an open rated ride, and x the best excitement there rounded
## down to 0.50, so the park can meet it. {} when no ride is open and rated.
func _ride_demand(park: Park, rng: RandomNumberGenerator) -> Dictionary:
	var categories: PackedStringArray = PackedStringArray()
	var best: PackedInt32Array = PackedInt32Array()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.state != Ride.State.OPEN or r.def == null or r.excitement <= 0:
			continue
		var at: int = categories.find(r.def.category)
		if at < 0:
			categories.append(r.def.category)
			best.append(r.excitement)
		else:
			best[at] = maxi(best[at], r.excitement)
	if categories.is_empty():
		return {}
	var pick: int = rng.randi_range(0, categories.size() - 1)
	return {"kind": "ride", "category": categories[pick], "excitement": best[pick] / 50 * 50}


## An item an open food or drink stall sells. {} when none is open.
func _eat_demand(park: Park, rng: RandomNumberGenerator) -> Dictionary:
	var items: PackedStringArray = PackedStringArray()
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s.open and s.def != null and (s.def.kind == "food" or s.def.kind == "drink") and not items.has(s.def.id):
			items.append(s.def.id)
	if items.is_empty():
		return {}
	return {"kind": "eat", "item": items[rng.randi_range(0, items.size() - 1)]}


func _arrive(park: Park, now: int) -> void:
	if park.world.paths.node(park.world.arrival_node) == null or park.world.paths.node(park.world.gate_node) == null:
		phase = Phase.NONE
		arrive_tick = -1
		park.events.push("vip.cancelled", {})
		return
	guest_id = park.guests.spawn_vip(park, now, CASH, VISIT_S)
	park.guests.think(park, park.guests.guest(guest_id), "T62", 0)
	phase = Phase.VISITING
	park.events.push("vip.arrived", {"guest": guest_id})


## Once a second while the VIP is in the park.
func _check(park: Park, g: Guest, now: int) -> void:
	for d: Dictionary in demands:
		if d["state"] != "open":
			continue
		match str(d["kind"]):
			"ride":
				if g.last_ride != 0:
					var r: Ride = park.rides.ride(g.last_ride)
					if r != null and r.def != null and r.def.category == d["category"] and r.excitement >= int(d["excitement"]):
						d["state"] = "met"
						park.guests.think(park, g, "T63", 0)
			"eat":
				if g.last_item == d["item"]:
					d["state"] = "met"
					park.guests.think(park, g, "T63", 0)
			"clean":
				# In a line the guest's node is the line's path end.
				var on_path: bool = g.state != Guest.State.RIDING and g.state != Guest.State.USING and g.state != Guest.State.ARRIVING
				if on_path and (park.world.litter_near(g.node) > 0 or park.world.vomit_near(g.node) > 0):
					d["state"] = "failed"
			"queue":
				if g.state == Guest.State.QUEUING and (now - g.queue_start_tick) / SimClock.TICKS_PER_SECOND > QUEUE_LIMIT_S:
					d["state"] = "failed"


## The VIP is leaving or gone (g may be null): count the demands and give
## the result, with T64 or T65 on its way out.
func _finish(park: Park, g: Guest) -> void:
	var met: int = 0
	for d: Dictionary in demands:
		var kind: String = d["kind"]
		if d["state"] == "open" and (kind == "clean" or kind == "queue"):
			d["state"] = "met"
		elif d["state"] == "open":
			d["state"] = "failed"
		if d["state"] == "met":
			met += 1
	var now: int = park.clock.tick
	if met == demands.size() and met > 0:
		last_result = "praise"
		praised += 1
		park.marketing.set_vip_boost(PRAISE_BOOST, now + PRAISE_TICKS)
	elif met == 0:
		last_result = "snub"
		park.marketing.set_vip_boost(SNUB_BOOST, now + SNUB_TICKS)
	else:
		last_result = "nothing"
	if g != null and g.state != Guest.State.GONE and last_result != "nothing":
		park.guests.think(park, g, "T64" if last_result == "praise" else "T65", 0)
	phase = Phase.NONE
	arrive_tick = -1
	park.events.push("vip.left", {"guest": guest_id, "result": last_result, "met": met, "demands": demands.duplicate(true)})
	guest_id = 0


# Reads for the UI -------------------------------------------------------------------

## Everything a VIP panel shows: {"phase": "none" | "coming" | "visiting",
## "arrive_tick", "guest", "demands" (copies), "last_result", "praised"}.
## Pure.
func info() -> Dictionary:
	var names: PackedStringArray = ["none", "coming", "visiting"]
	return {"phase": names[int(phase)], "arrive_tick": arrive_tick, "guest": guest_id,
		"demands": demands.duplicate(true), "last_result": last_result, "praised": praised}


# Save ---------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"phase": int(phase), "arrive_tick": arrive_tick, "guest": guest_id, "demands": demands.duplicate(true),
		"last_result": last_result, "praised": praised, "last_year": last_year, "good_days": good_days}


func from_dict(_park: Park, data: Dictionary) -> bool:
	var T: int = CheckedRead.MAX_TICK
	var I: int = CheckedRead.MAX_ID
	phase = CheckedRead.int_at(data, "phase", 0, Phase.VISITING, 0) as Phase
	arrive_tick = CheckedRead.int_at(data, "arrive_tick", -1, T, -1)
	guest_id = CheckedRead.int_at(data, "guest", 0, I, 0)
	praised = CheckedRead.int_at(data, "praised", 0, I, 0)
	last_year = CheckedRead.int_at(data, "last_year", 0, 100000, 0)
	good_days = CheckedRead.int_at(data, "good_days", 0, I, 0)
	last_result = CheckedRead.text_at(data, "last_result", "")
	if not ["", "praise", "nothing", "snub"].has(last_result):
		last_result = ""
	demands = []
	for entry: Variant in CheckedRead.array_at(data, "demands"):
		if demands.size() >= 3 or not (entry is Dictionary):
			continue
		var d: Dictionary = entry
		var kind: String = CheckedRead.text_at(d, "kind", "")
		var state: String = CheckedRead.text_at(d, "state", "open")
		if not KINDS.has(kind) or not ["open", "met", "failed"].has(state):
			continue
		demands.append({"kind": kind, "category": CheckedRead.text_at(d, "category", "").left(32),
			"excitement": CheckedRead.int_at(d, "excitement", 0, 5000, 0), "item": CheckedRead.text_at(d, "item", "").left(64),
			"state": state})
	# A coming visit needs its time, a visit its guest.
	if (phase == Phase.COMING and arrive_tick < 0) or (phase == Phase.VISITING and guest_id == 0):
		phase = Phase.NONE
	return true
