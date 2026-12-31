# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ScenarioRules
extends RefCounted
## A running park keeps the rules it started with, unless the new ones only
## help. The scenario files change between versions of the game; a park
## saved under the old rules must not get a harder goal or lose things it
## could build in the middle of the game.
##
## A save keeps a snapshot of the rules its park plays by (snapshot(), in
## ScenarioState.to_dict()). On load, merged() starts from today's scenario
## file and puts back each saved rule unless today's only helps:
## - objective: today's when it is the same kind, asks for nothing new, and
##   every number is the same or easier (a later or no deadline, a lower
##   target), else the saved one.
## - milestones: the saved list, so the saved ticks stay on the right ones.
## - available: the saved list plus anything today's adds. research: the
##   saved list plus anything today's adds. Nothing open is locked again.
## - guest_limit: the higher. guest cash: today's when both ends are as high.
## - no_loss, underground: on if either is on.
## - groups and the VIP months: the saved ones.
## The other rules are kept by the stores themselves (night, gardens,
## vandalism, live rating, weather, loans, admission) or only matter at the
## start (map, cash, starting park).
##
## A save from the beta builds (format 4 and older) holds no snapshot. Those
## builds played the rules in BetaRules, which the migration writes in as
## the save's own block (SaveStore._from_4).

const MAX_IDS: int = 4000
## The far ceiling on guest cash, in cents, as in DefLoader.RANGES: guests
## draw their cash with a 32 bit random range.
const MAX_GUEST_CASH: int = 1000000000


## The rules a park plays by, as plain data for the save, whole numbers as
## ints so a park hashes the same before and after a load. Pure.
static func snapshot(def: ScenarioDef) -> Dictionary:
	return SaveCodec.whole_numbers({
		"objective": def.objective.duplicate(true), "milestones": def.milestones.duplicate(true),
		"available": Array(def.available), "research": Array(def.research),
		"groups": def.groups, "guest_limit": def.guest_limit,
		"guest_cash_min": def.guest_cash_min, "guest_cash_max": def.guest_cash_max,
		"vip": def.vip.duplicate(true), "no_loss": def.no_loss, "underground": def.underground,
	})


## The saved rules of a park: the save's own snapshot, or null (play
## today's file as it is). A beta save gets its block from the migration
## (SaveStore._from_4, BetaRules). id is kept for callers. Pure.
static func saved_rules(_id: String, section: Variant) -> Variant:
	if section is Dictionary and (section as Dictionary).get("rules") is Dictionary:
		return (section as Dictionary)["rules"]
	return null


## Today's scenario with each saved rule put back unless today's only helps.
## file_def is never changed. Every saved value is checked; a bad one counts
## as missing, and a missing one leaves today's. Pure.
static func merged(file_def: ScenarioDef, rules: Dictionary) -> ScenarioDef:
	var d: ScenarioDef = file_def.copy()
	# The goal.
	var old_goal: Variant = SaveCodec.whole_numbers(rules.get("objective"))
	if old_goal is Dictionary and Objectives.objective_problem(old_goal) == "" and not objective_helps(old_goal, d.objective):
		d.objective = old_goal
	# Milestones: all of the saved list or none of it.
	var old_steps: Variant = rules.get("milestones")
	if old_steps is Array and (old_steps as Array).size() <= 64:
		var steps: Array[Dictionary] = []
		var good: bool = true
		for m: Variant in old_steps:
			var step: Variant = SaveCodec.whole_numbers(m)
			if not (step is Dictionary) or Objectives.milestone_problem(step) != "":
				good = false
				break
			steps.append(step)
		if good:
			d.milestones = steps
	# What can be built.
	var old_open: PackedStringArray = _ids(rules.get("available"))
	var old_locked: PackedStringArray = _ids(rules.get("research"))
	# An empty list opens everything, so it wins on either side.
	if rules.get("available") is Array and (old_open.is_empty() or d.available.is_empty()):
		d.available = PackedStringArray()
		var all_locked: PackedStringArray = old_locked.duplicate()
		for id: String in d.research:
			if not all_locked.has(id):
				all_locked.append(id)
		d.research = all_locked
	elif rules.get("available") is Array:
		var open: PackedStringArray = old_open.duplicate()
		for id: String in d.available:
			if not open.has(id):
				open.append(id)
		# An id in both lists is open; it may stay in research.
		var locked: PackedStringArray = old_locked.duplicate()
		for id: String in d.research:
			if not locked.has(id):
				locked.append(id)
		d.available = open
		d.research = locked
	# Guests.
	var limit: Variant = rules.get("guest_limit")
	if SimRead.is_int_in(limit, 0, 2000):
		d.guest_limit = maxi(d.guest_limit, int(limit))
	var lo: Variant = rules.get("guest_cash_min")
	var hi: Variant = rules.get("guest_cash_max")
	if SimRead.is_int_in(lo, 0, MAX_GUEST_CASH) and SimRead.is_int_in(hi, 0, MAX_GUEST_CASH):
		if not (d.guest_cash_min >= int(lo) and d.guest_cash_max >= int(hi)):
			d.guest_cash_min = int(lo)
			d.guest_cash_max = int(hi)
	if rules.get("groups") is bool:
		d.groups = bool(rules["groups"])
	var vip: Variant = SaveCodec.whole_numbers(rules.get("vip"))
	if vip is Dictionary and VipVisit.problem(vip) == "":
		d.vip = vip
	# Switches that only open things up.
	if rules.get("no_loss") is bool and bool(rules["no_loss"]):
		d.no_loss = true
	if rules.get("underground") is bool and bool(rules["underground"]):
		d.underground = true
	return d


## True when the new goal asks for no more than the old one: the same kind,
## no condition the old one did not have, and every number the same or
## easier. A deadline of 0 is none, the easiest. Pure.
static func objective_helps(old_goal: Dictionary, new_goal: Dictionary) -> bool:
	if old_goal.is_empty():
		return new_goal.is_empty()
	if new_goal.is_empty():
		return true
	if str(old_goal.get("kind", "")) != str(new_goal.get("kind", "")):
		return false
	var keys: Array = new_goal.keys()
	keys.sort()
	for key: Variant in keys:
		if key == "text" or key == "kind":
			continue
		var b: Variant = new_goal[key]
		if key == "deadline_months":
			var old_deadline: int = int(old_goal.get(key, 0)) if SimRead.is_int_in(old_goal.get(key, 0), 0, Objectives.MAX_MONTHS) else 0
			if not SimRead.is_int_in(b, 0, Objectives.MAX_MONTHS):
				return false
			if int(b) != 0 and (old_deadline == 0 or int(b) < old_deadline):
				return false
			continue
		if not old_goal.has(key):
			return false
		var a: Variant = old_goal[key]
		if b is bool and a is bool:
			if bool(b) and not bool(a):
				return false
		elif SimRead.is_int_in(b, -SimRead.MAX_CENTS, SimRead.MAX_CENTS) and SimRead.is_int_in(a, -SimRead.MAX_CENTS, SimRead.MAX_CENTS):
			if int(b) > int(a):
				return false
		elif JSON.stringify(a) != JSON.stringify(b):
			return false
	return true


static func _ids(v: Variant) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not (v is Array) or (v as Array).size() > MAX_IDS:
		return out
	for item: Variant in v:
		if item is String and (item as String).length() <= 64:
			out.append(item)
	return out
