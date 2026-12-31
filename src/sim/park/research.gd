# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Research
extends RefCounted
## Research: funding, category priorities, daily points and unlocks
## (DESIGN 15, ECONOMY 8).
##
## The scenario lists its research items in order (ScenarioDef.research). An
## item is a ride, stall or scenery def id, or a track feature id (FEATURES).
## An id in the list that is also in the scenario's "available" list is open
## from the start. Every other listed id is locked until researched. A park
## whose scenario lists no research has nothing locked and funding None.
##
## Research draws no random number.

@warning_ignore_start("integer_division")

enum Funding { NONE, LOW, NORMAL, HIGH }

const FUNDING_IDS: PackedStringArray = ["none", "low", "normal", "high"]
const FUNDING_NAMES: PackedStringArray = ["None", "Low", "Normal", "High"]
## Points per day and cost per month in cents, by funding (15.1, ECONOMY 8).
const POINTS: PackedInt32Array = [0, 12, 24, 40]
const MONTH_COST: PackedInt32Array = [0, 15000, 30000, 55000]
## Categories in the order of 15.2.
const CATEGORIES: PackedStringArray = ["coasters", "thrill", "gentle", "transport", "water", "shops", "scenery"]
const CATEGORY_NAMES: PackedStringArray = ["Roller coasters", "Thrill rides", "Gentle rides", "Transport rides",
	"Water rides", "Shops and stalls", "Scenery and theming"]
## Points needed per tier 1 to 4 (15.3).
const TIER_POINTS: PackedInt32Array = [200, 320, 480, 720]
## Track features and their tiers (15.3). They belong to Roller coasters.
const FEATURES: Dictionary = {
	"helix": 1, "block_brakes": 1, "on_ride_photo": 1, "vertical_loop": 2, "corkscrew": 2,
	"half_loop": 3, "inline_roll": 3, "vertical_slope": 3,
}
const FEATURE_NAMES: Dictionary = {
	"helix": "Helixes", "block_brakes": "Block brakes", "on_ride_photo": "On-ride photo section",
	"vertical_loop": "Vertical loops", "corkscrew": "Corkscrews", "half_loop": "Half loops",
	"inline_roll": "Inline rolls", "vertical_slope": "Vertical slopes",
}
## Scenery themes (ROSTER 10). Each theme is one research item in Scenery
## and theming, with the id "theme_" and the theme, for example
## "theme_pirate". Researching it, or listing that id in the scenario's
## "available" list, opens every scenery item of the theme. Tiers from ROSTER.
const THEME_PREFIX: String = "theme_"
const THEME_TIERS: Dictionary = {
	"fairground": 1, "western": 1, "pirate": 2, "space": 3, "jungle": 2, "castle": 2, "spooky": 2, "candy": 3,
}
const THEME_NAMES: Dictionary = {
	"fairground": "Classic fairground", "western": "Western mining town", "pirate": "Pirate cove",
	"space": "Space port", "jungle": "Jungle ruins", "castle": "Medieval castle",
	"spooky": "Spooky hollow", "candy": "Candy land",
}
## Far ceilings for a save.
const MAX_ITEMS: int = 2000
const MAX_POINTS: int = 100000

var funding: int = Funding.NONE
## One switch per category, in CATEGORIES order. All on by default.
var priorities: Array[bool] = [true, true, true, true, true, true, true]
## Researched ids, in the order they finished.
var done: PackedStringArray = PackedStringArray()
## Points on the current item.
var points: int = 0
## True only while StartingPark places the scenario's own park, which may
## hold items of a theme that is still locked (DESIGN 15.3). Not saved.
var opening: bool = false


## A new park: the scenario's "research_funding" when it names one, else Low
## funding when there is something to research, else None (DESIGN 15.1).
func start(park: Park) -> void:
	done = PackedStringArray()
	points = 0
	priorities = [true, true, true, true, true, true, true]
	var named: int = FUNDING_IDS.find(park.scenario.def.research_funding)
	if named >= 0:
		funding = named
	else:
		funding = Funding.LOW if current(park) != "" else Funding.NONE


# Reads, all pure ------------------------------------------------------------------

## The scenario's research list, keeping only ids this game knows, in order.
func items(park: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if park.scenario == null or park.scenario.def == null:
		return out
	# A set for the repeats, so a long list stays quick (it is read every day).
	var seen: Dictionary[String, bool] = {}
	for id: String in park.scenario.def.research:
		if not seen.has(id) and category_of(park, id) != "":
			seen[id] = true
			out.append(id)
	return out


## Sets (for lookups only) of a list, for the reads below that go over the
## whole research list. Pure.
static func _set_of(list: PackedStringArray) -> Dictionary[String, bool]:
	var out: Dictionary[String, bool] = {}
	for id: String in list:
		out[id] = true
	return out


## is_locked() with the scenario's research and available lists and done as
## sets: the same answer, without a search through each list. Pure.
func _locked_in(park: Park, id: String, research: Dictionary[String, bool], available: Dictionary[String, bool],
		done_set: Dictionary[String, bool]) -> bool:
	if research.has(id) and not available.has(id) and not done_set.has(id):
		return true
	if opening:
		return false
	var theme: String = theme_of(park, id)
	if theme == "" or not research.has(theme) or available.has(theme) or done_set.has(theme):
		return false
	return not (available.has(id) or done_set.has(id))


## True when the scenario lists the id as research, it is not open from the
## start, and it has not been researched yet. Building it then fails with
## the error "research". A scenery item is locked too while its theme is
## (locked_theme), unless the scenario names the item itself as available.
func is_locked(park: Park, id: String) -> bool:
	if park.scenario == null or park.scenario.def == null:
		return false
	var def: ScenarioDef = park.scenario.def
	if def.research.has(id) and not def.available.has(id) and not done.has(id):
		return true
	return locked_theme(park, id) != ""


## The research id of the theme that keeps a scenery item locked, or "".
## Pure.
func locked_theme(park: Park, id: String) -> String:
	if opening or park.scenario == null or park.scenario.def == null:
		return ""
	var theme: String = theme_of(park, id)
	if theme == "":
		return ""
	var def: ScenarioDef = park.scenario.def
	if not def.research.has(theme) or def.available.has(theme) or done.has(theme):
		return ""
	return "" if def.available.has(id) or done.has(id) else theme


## True when the id, or the theme of a scenery item, was researched or is
## named open in the scenario's "available" list (RideArea.is_available).
func is_open(park: Park, id: String) -> bool:
	if done.has(id):
		return true
	var theme: String = theme_of(park, id)
	if theme == "":
		return false
	if done.has(theme):
		return true
	if park.scenario == null or park.scenario.def == null:
		return false
	# The scenario's own park may hold items of a theme in its research list.
	if opening and park.scenario.def.research.has(theme):
		return true
	return park.scenario.def.available.has(theme)


## The theme research id of a scenery item ("theme_pirate"), or "" for an
## item with no theme or a theme this game does not list.
static func theme_of(park: Park, id: String) -> String:
	var item: SceneryDef = park.defs.scenery_item(id)
	if item == null or not THEME_TIERS.has(item.theme):
		return ""
	return THEME_PREFIX + item.theme


## The theme part of a theme research id ("pirate"), or "".
static func theme_key(id: String) -> String:
	if not id.begins_with(THEME_PREFIX):
		return ""
	var key: String = id.trim_prefix(THEME_PREFIX)
	return key if THEME_TIERS.has(key) else ""


## True when the id was researched in this park.
func is_done(id: String) -> bool:
	return done.has(id)


## The item being researched now, or "" when nothing is left (15.4).
func current(park: Park) -> String:
	var list: PackedStringArray = items(park)
	var any_on: bool = false
	for on: bool in priorities:
		any_on = any_on or on
	if list.is_empty():
		return ""
	var research: Dictionary[String, bool] = _set_of(park.scenario.def.research)
	var available: Dictionary[String, bool] = _set_of(park.scenario.def.available)
	var done_set: Dictionary[String, bool] = _set_of(done)
	for id: String in list:
		if _locked_in(park, id, research, available, done_set) and (not any_on or priorities[CATEGORIES.find(category_of(park, id))]):
			return id
	return ""


## The category id of an item, or "" for an id this game does not have.
static func category_of(park: Park, id: String) -> String:
	var ride: RideDef = park.defs.ride(id)
	if ride != null:
		match ride.category:
			"coaster":
				return "coasters"
			"thrill", "gentle", "transport", "water":
				return ride.category
		return "gentle"
	if park.defs.stall(id) != null:
		return "shops"
	if park.defs.scenery_item(id) != null:
		return "scenery"
	if FEATURES.has(id):
		return "coasters"
	if theme_key(id) != "":
		return "scenery"
	return ""


## Points needed for an item.
static func cost_of(park: Park, id: String) -> int:
	var tier: int = 1
	var ride: RideDef = park.defs.ride(id)
	var stall: StallDef = park.defs.stall(id)
	var item: SceneryDef = park.defs.scenery_item(id)
	if ride != null:
		tier = ride.research_tier
	elif stall != null:
		tier = stall.research_tier
	elif item != null:
		tier = item.research_tier
	elif FEATURES.has(id):
		tier = int(FEATURES[id])
	elif theme_key(id) != "":
		tier = int(THEME_TIERS[theme_key(id)])
	return TIER_POINTS[clampi(tier, 1, 4) - 1]


## The player facing name of an item.
static func name_of(park: Park, id: String) -> String:
	var ride: RideDef = park.defs.ride(id)
	if ride != null:
		return ride.name
	var stall: StallDef = park.defs.stall(id)
	if stall != null:
		return stall.name
	var item: SceneryDef = park.defs.scenery_item(id)
	if item != null:
		return item.name
	if theme_key(id) != "":
		return str(THEME_NAMES[theme_key(id)])
	return str(FEATURE_NAMES.get(id, id))


static func category_name(category: String) -> String:
	var index: int = CATEGORIES.find(category)
	return CATEGORY_NAMES[index] if index >= 0 else ""


## For the research panel (15.4): {"id", "name", "category", "category_name",
## "points", "cost", "percent", "days_left" (-1 with funding None)}, or {}
## when nothing is left.
func progress(park: Park) -> Dictionary:
	var id: String = current(park)
	if id == "":
		return {}
	var cost: int = cost_of(park, id)
	var per_day: int = POINTS[funding]
	var left: int = maxi(0, cost - points)
	var category: String = category_of(park, id)
	return {"id": id, "name": name_of(park, id), "category": category, "category_name": category_name(category),
		"points": points, "cost": cost, "percent": mini(100, points * 100 / cost),
		"days_left": (left + per_day - 1) / per_day if per_day > 0 else -1}


## Items still locked, in research order: [{"id", "name", "category"}].
func remaining(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var list: PackedStringArray = items(park)
	if list.is_empty():
		return out
	var research: Dictionary[String, bool] = _set_of(park.scenario.def.research)
	var available: Dictionary[String, bool] = _set_of(park.scenario.def.available)
	var done_set: Dictionary[String, bool] = _set_of(done)
	for id: String in list:
		if _locked_in(park, id, research, available, done_set):
			out.append({"id": id, "name": name_of(park, id), "category": category_of(park, id)})
	return out


## The funding level's monthly cost in cents.
func month_cost() -> int:
	return MONTH_COST[funding]


# Commands ---------------------------------------------------------------------------

## Pure. Errors: "bad_value", "research_complete" (nothing left to fund),
## "no_cash" (cash below zero, DESIGN 13.6).
func check_funding(park: Park, level: int) -> String:
	if level < Funding.NONE or level > Funding.HIGH:
		return "bad_value"
	if level == Funding.NONE:
		return ""
	if current_or_any(park) == "":
		return "research_complete"
	if park.finance.enabled and park.finance.cash < 0:
		return "no_cash"
	return ""


## The current item, or with every category off the first locked one, so a
## park with work left can always be funded.
func current_or_any(park: Park) -> String:
	var id: String = current(park)
	if id != "":
		return id
	for item: String in items(park):
		if is_locked(park, item):
			return item
	return ""


func set_funding(park: Park, level: int) -> void:
	funding = level
	park.events.push("park.research_funding", {"level": FUNDING_IDS[level], "name": FUNDING_NAMES[level]})


func set_priority(category: String, on: bool) -> void:
	var index: int = CATEGORIES.find(category)
	if index >= 0:
		priorities[index] = on


# The tick ------------------------------------------------------------------------------

## End of day: the day's points go to the current item; a finished item is
## researched and the surplus carries on (15.4).
func end_day(park: Park) -> void:
	if funding == Funding.NONE:
		return
	if park.finance.enabled and park.finance.cash < 0:
		_cut(park, "cash")
		return
	var id: String = current(park)
	# With work left only in categories that are off, the day's points have
	# nowhere to go and are not kept.
	if id != "":
		points = mini(MAX_POINTS, points + POINTS[funding])
	while id != "" and points >= cost_of(park, id):
		points -= cost_of(park, id)
		done.append(id)
		var category: String = category_of(park, id)
		park.events.push("park.research_done", {"id": id, "name": name_of(park, id), "category": category,
			"category_name": category_name(category)})
		id = current(park)
	# id is current(park) now: nothing it reads changed since it was worked out.
	if id == "" and current_or_any(park) == "":
		points = 0
		funding = Funding.NONE
		park.events.push("park.research_complete", {})


## Month end (DESIGN 6.4): the charge for the level set now, ledger L31.
func end_month(park: Park) -> void:
	if funding != Funding.NONE and park.finance.enabled and park.finance.cash < 0:
		_cut(park, "cash")
	if MONTH_COST[funding] > 0:
		park.finance.add(park, "L31", -MONTH_COST[funding])


func _cut(park: Park, reason: String) -> void:
	funding = Funding.NONE
	park.events.push("park.research_funding", {"level": FUNDING_IDS[funding], "name": FUNDING_NAMES[funding], "reason": reason})


# Saving ---------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"funding": funding, "priorities": priorities.duplicate(), "done": Array(done), "points": points}


## Bad fields fall back to defaults. A missing section (an older save) means
## nothing was researched and funding is None. Never refuses the load.
func from_dict(_park: Park, data: Dictionary) -> bool:
	funding = SimRead.int_at(data, "funding", 0, Funding.HIGH, Funding.NONE)
	var list: Array = SimRead.array_at(data, "priorities", CATEGORIES.size())
	priorities = [true, true, true, true, true, true, true]
	for i: int in mini(list.size(), CATEGORIES.size()):
		if list[i] is bool:
			priorities[i] = list[i]
	done = PackedStringArray()
	for id: String in SimRead.strings_kept(data.get("done"), MAX_ITEMS):
		if not done.has(id):
			done.append(id)
	points = SimRead.int_at(data, "points", 0, MAX_POINTS, 0)
	return true
