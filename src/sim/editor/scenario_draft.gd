# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ScenarioDraft
extends RefCounted
## The scenario being made in an editing session (DESIGN 4.3, UX 11.2): what
## the park itself does not hold. The map, the pre-built rides, stalls,
## paths, scenery and staff are the session park's own. This holds the land
## the scenario will own or sell (the session owns every tile, so the tools
## work anywhere), the per ride and per stall start settings, the litter, the
## content lists, the rules and the name. ScenarioState keeps it and saves it
## with the session. EditorArea changes it, always with an undo.

## Rules: name, lowest, highest. Bools are 0 or 1. See ScenarioDef.
const INT_RULES: Array[Array] = [
	["start_month", 0, 11], ["cash", 0, 1000000000], ["guest_cash_min", 0, 1000000000],
	["guest_cash_max", 0, 1000000000], ["entrance_fee", 0, 10000], ["fee_factor", 0, 1000],
	["guest_limit", 0, 2000], ["park_rating", 0, 1000], ["loan", 0, 1000000000],
	["max_loan", 0, 1000000000], ["loan_rate", 0, 5000], ["live_rating", 0, 1], ["vandalism", 0, 1],
	["night", 0, 1], ["gardens", 0, 1], ["groups", 0, 1], ["no_loss", 0, 1], ["difficulty", 1, 5],
	["underground", 0, 1],
]
const BOOL_RULES: PackedStringArray = ["live_rating", "vandalism", "night", "gardens", "groups", "no_loss", "underground"]
const ADMISSIONS: PackedStringArray = ["rides", "entrance", "both"]
const CLIMATES: PackedStringArray = ["", "temperate", "warm_coast", "highland", "dry_heat"]
const MAX_NAME: int = 40
const MAX_BLURB: int = 400
const MAX_MILESTONES: int = 5
## Start states a ride can have (StartingPark).
const RIDE_STATES: PackedStringArray = ["open", "closed", "broken", "untested"]
const MAX_LITTER: int = 1000000

## "" until the scenario is saved, then its id (ScenarioDef.PLAYER_PREFIX ...).
var id: String = ""
var name: String = ""
var blurb: String = ""
## By INT_RULES name.
var rules: Dictionary = {}
var admission: String = "rides"
var climate: String = "temperate"
var objective: Dictionary = {}
var milestones: Array[Dictionary] = []
## Carried from the scenario that was opened; no step edits it yet.
var vip: Dictionary = {}
## Content (step 3). An empty available list means every item is available,
## as in a data file. An id in research is researchable, in that order.
var available: PackedStringArray = PackedStringArray()
var research: PackedStringArray = PackedStringArray()
## The scenario's land, one value per tile: owned 0 or 1, and the price per
## tile in cents of land for sale (0 for not for sale).
var width: int = 0
var height: int = 0
var owned: PackedInt32Array = PackedInt32Array()
var sale: PackedInt32Array = PackedInt32Array()
## Start settings by ride id: {"state", "age_months", "condition",
## "price_factor"}. A ride with none starts open, new, at condition 100, at
## its own price. Stalls by id: {"price_factor"}.
var rides: Dictionary[int, Dictionary] = {}
var stalls: Dictionary[int, Dictionary] = {}
var litter_count: int = 0
var litter_seed: int = 1
## Guests at the start (DESIGN 4.3 step 2): how many, the percent that start
## lost, and the seed they are made from.
var guest_count: int = 0
var guest_lost: int = 0
var guest_seed: int = 1


func _init() -> void:
	for r: Array in INT_RULES:
		rules[r[0]] = int(r[1])
	rules["start_month"] = 2
	rules["cash"] = 1000000
	rules["guest_cash_min"] = 6000
	rules["guest_cash_max"] = 14000
	rules["guest_limit"] = 2000
	rules["park_rating"] = 500
	rules["live_rating"] = 1
	rules["difficulty"] = 1


## A fresh draft for a new map w by h: no land, defaults everywhere.
static func make(w: int, h: int) -> ScenarioDraft:
	var d: ScenarioDraft = ScenarioDraft.new()
	d.name = "My scenario"
	d.set_size(w, h)
	return d


func set_size(w: int, h: int) -> void:
	width = w
	height = h
	owned = PackedInt32Array()
	owned.resize(w * h)
	owned.fill(0)
	sale = PackedInt32Array()
	sale.resize(w * h)
	sale.fill(0)


static func rule_range(key: String) -> Array:
	for r: Array in INT_RULES:
		if r[0] == key:
			return r
	return []


func rule(key: String) -> int:
	return int(rules.get(key, 0))


## The settings a ride starts with.
func ride_settings(ride_id: int) -> Dictionary:
	var s: Dictionary = {"state": "open", "age_months": 0, "condition": 100, "price_factor": 0}
	if rides.has(ride_id):
		s.merge(rides[ride_id], true)
	return s


func stall_factor(stall_id: int) -> int:
	return int(stalls[stall_id].get("price_factor", 0)) if stalls.has(stall_id) else 0


## "available", "research" or "none" for one content id.
## The game's rule (RideArea.is_available, Research.is_locked): an id in
## research and not in available is researchable.
func content_state(item: String) -> String:
	if research.has(item) and not available.has(item):
		return "research"
	if available.is_empty() or available.has(item):
		return "available"
	return "none"


func tile_owned(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < width and t.y < height and owned[t.y * width + t.x] == 1


# Saving with the session ----------------------------------------------------------------

func to_dict() -> Dictionary:
	var ride_list: Array = []
	var ids: Array = rides.keys()
	ids.sort()
	for key: int in ids:
		var s: Dictionary = rides[key]
		ride_list.append([key, str(s.get("state", "open")), int(s.get("age_months", 0)), int(s.get("condition", 100)), int(s.get("price_factor", 0))])
	var stall_list: Array = []
	ids = stalls.keys()
	ids.sort()
	for key: int in ids:
		stall_list.append([key, stall_factor(key)])
	var rule_out: Dictionary = {}
	for r: Array in INT_RULES:
		rule_out[r[0]] = rule(r[0])
	# Left out while off, so sessions saved before the rule keep their hash.
	if rule("underground") == 0:
		rule_out.erase("underground")
	var out: Dictionary = {
		"id": id, "name": name, "blurb": blurb, "rules": rule_out, "admission": admission, "climate": climate,
		"objective": objective.duplicate(true), "milestones": milestones.duplicate(true), "vip": vip.duplicate(true),
		"available": Array(available), "research": Array(research),
		"w": width, "h": height, "owned": SaveCodec.rle(owned), "sale": SaveCodec.rle(sale),
		"rides": ride_list, "stalls": stall_list, "litter": [litter_count, litter_seed],
	}
	# Left out while none, so sessions saved before keep their hash.
	if guest_count > 0:
		out["guests"] = [guest_count, guest_lost, guest_seed]
	return out


## JSON numbers load as floats. A whole number in a goal or milestone becomes
## an int again, here, so nothing downstream sees 300.0 for 300.
static func _whole_numbers(source: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in source:
		var value: Variant = source[key]
		if value is float and is_equal_approx(floorf(value), value) and absf(value) < 4.0e15:
			out[key] = int(value)
		else:
			out[key] = value
	return out


## Every field checked; a bad one keeps its default. Null when the land
## does not fit the map.
static func from_dict(data: Dictionary, w: int, h: int) -> ScenarioDraft:
	var d: ScenarioDraft = ScenarioDraft.new()
	var text: String = CommandInput.get_string(data, "id", "")
	d.id = text if text.begins_with(ScenarioDef.PLAYER_PREFIX) and Objectives._good_id(text) else ""
	d.name = clean_text(CommandInput.get_string(data, "name", ""), MAX_NAME)
	d.blurb = clean_text(CommandInput.get_string(data, "blurb", ""), MAX_BLURB)
	var rule_data: Dictionary = SimRead.dict_at(data, "rules")
	for r: Array in INT_RULES:
		d.rules[r[0]] = CommandInput.get_int(rule_data, r[0], int(r[1]), int(r[2]), d.rule(r[0]))
	var adm: String = CommandInput.get_string(data, "admission", "rides")
	d.admission = adm if ADMISSIONS.has(adm) else "rides"
	var cl: String = CommandInput.get_string(data, "climate", "temperate")
	d.climate = cl if CLIMATES.has(cl) else "temperate"
	var o: Dictionary = SimRead.dict_at(data, "objective")
	d.objective = _whole_numbers(o) if Objectives.objective_problem(o) == "" else {}
	for m: Variant in CommandInput.get_array(data, "milestones", MAX_MILESTONES):
		if m is Dictionary and Objectives.milestone_problem(m) == "":
			d.milestones.append(_whole_numbers(m))
	d.vip = SimRead.dict_at(data, "vip")
	if VipVisit.problem(d.vip) != "":
		d.vip = {}
	d.available = _ids(CommandInput.get_array(data, "available", 4000))
	d.research = _ids(CommandInput.get_array(data, "research", 4000))
	d.width = w
	d.height = h
	d.owned = SaveCodec.unrle_ints(data.get("owned"), w * h, 0, 1)
	d.sale = SaveCodec.unrle_ints(data.get("sale"), w * h, 0, World.MAX_LAND_PRICE)
	if d.owned.size() != w * h or d.sale.size() != w * h:
		return null
	for item: Variant in CommandInput.get_array(data, "rides", 100000):
		if item is Array and (item as Array).size() == 5 and CommandInput.is_int(item[0], 1, 2147483647) and item[1] is String \
				and RIDE_STATES.has(item[1]) and CommandInput.is_int(item[2], 0, Ride.MAX_AGE_START) \
				and CommandInput.is_int(item[3], 0, 100) and CommandInput.is_int(item[4], 0, StartingPark.MAX_FACTOR):
			d.rides[int(item[0])] = {"state": str(item[1]), "age_months": int(item[2]), "condition": int(item[3]), "price_factor": int(item[4])}
	for item: Variant in CommandInput.get_array(data, "stalls", 100000):
		if item is Array and (item as Array).size() == 2 and CommandInput.is_int(item[0], 1, 2147483647) \
				and CommandInput.is_int(item[1], 0, StartingPark.MAX_FACTOR):
			d.stalls[int(item[0])] = {"price_factor": int(item[1])}
	var litter: Array = CommandInput.get_array(data, "litter", 2)
	if litter.size() == 2 and CommandInput.is_int(litter[0], 0, MAX_LITTER) and CommandInput.is_int(litter[1], 0, 2147483647):
		d.litter_count = int(litter[0])
		d.litter_seed = int(litter[1])
	var crowd: Array = CommandInput.get_array(data, "guests", 3)
	if crowd.size() == 3 and CommandInput.is_int(crowd[0], 0, StartingPark.MAX_START_GUESTS) and CommandInput.is_int(crowd[1], 0, 100) \
			and CommandInput.is_int(crowd[2], 0, 2147483647):
		d.guest_count = int(crowd[0])
		d.guest_lost = int(crowd[1])
		d.guest_seed = int(crowd[2])
	return d


static func _ids(list: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for item: Variant in list:
		if item is String and Objectives._good_id(item) and not out.has(item):
			out.append(item)
	return out


## No control characters, at most most characters, trimmed.
static func clean_text(text: String, most: int) -> String:
	var out: String = ""
	for i: int in mini(text.length(), most * 4):
		var c: int = text.unicode_at(i)
		if c >= 32 and c != 127:
			out += char(c)
	return out.strip_edges().left(most).strip_edges()
