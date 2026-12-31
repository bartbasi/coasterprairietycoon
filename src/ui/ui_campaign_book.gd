# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiCampaignBook
extends RefCounted
## The campaign as the screens read it: the 20 parks in order, the four groups,
## which groups are open (DESIGN 20.6), what each park adds that the ones before
## it did not, and the short words for goals and dates. It only reads: the
## definitions and the progress it is given.
##
## Until the data says which group a park is in, the group comes from the id:
## clover_meadow_slice is park 1 and s02_... to s20_... are parks 2 to 20, five
## to a group.

const OPEN_AFTER: int = 3
const PARKS_PER_GROUP: int = 5
const FIRST_ID: String = "clover_meadow_slice"
## The tutorial park. It is not in the campaign list, and winning it leads to the
## first campaign park that is open and not won.
const TUTORIAL_ID: String = "s00_first_gates"
const GROUPS: Array[Dictionary] = [
	{"letter": "A", "name": "Opening Season"},
	{"letter": "B", "name": "Growing Pains"},
	{"letter": "C", "name": "Rough Country"},
	{"letter": "D", "name": "Master Builder"},
]
const CLIMATES: Dictionary[String, String] = {
	"temperate": "temperate", "warm_coast": "warm coast", "highland": "highland", "dry_heat": "dry heat",
}

var library: DefLibrary
var progress: CampaignProgress
## One per campaign park, in order: {"id", "number", "group", "name", "def",
## "new_systems": PackedStringArray, "new_rides": PackedStringArray}.
var entries: Array[Dictionary] = []


func _init(defs: DefLibrary, record: CampaignProgress) -> void:
	library = defs
	progress = record if record != null else CampaignProgress.new()
	if library == null:
		return
	for id: String in library.scenarios.keys():
		var number: int = number_of(id)
		if number > 0:
			var def: ScenarioDef = library.scenarios[id]
			entries.append({"id": id, "number": number, "group": group_of(number), "name": def.name, "def": def,
				"new_systems": PackedStringArray(), "new_rides": PackedStringArray()})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["number"]) < int(b["number"]))
	_find_what_is_new()


# Ids and groups ---------------------------------------------------------------

## 1 to 20 for a campaign park, 0 for anything else (the sandbox, tests).
static func number_of(id: String) -> int:
	if id == FIRST_ID:
		return 1
	if id.length() > 4 and id[0] == "s" and id[3] == "_" and id.substr(1, 2).is_valid_int():
		var n: int = int(id.substr(1, 2))
		if n >= 2 and n <= PARKS_PER_GROUP * GROUPS.size():
			return n
	return 0


## The group index, 0 for A to 3 for D.
static func group_of(number: int) -> int:
	return clampi((number - 1) / PARKS_PER_GROUP, 0, GROUPS.size() - 1)


static func group_name(group: int) -> String:
	return str(GROUPS[clampi(group, 0, GROUPS.size() - 1)]["name"])


func entry(id: String) -> Dictionary:
	for item: Dictionary in entries:
		if item["id"] == id:
			return item
	return {}


func ids_in_group(group: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for item: Dictionary in entries:
		if int(item["group"]) == group:
			out.append(str(item["id"]))
	return out


func won_in_group(group: int) -> int:
	return progress.wins_among(ids_in_group(group))


## The group opens when OPEN_AFTER parks of the group before it are won.
func is_group_open(group: int) -> bool:
	if group <= 0 or CampaignProgress.open_all:
		return true
	return won_in_group(group - 1) >= OPEN_AFTER


func is_open(id: String) -> bool:
	var item: Dictionary = entry(id)
	return not item.is_empty() and is_group_open(int(item["group"]))


## Plain words for what opens a group, "" for a group that is open.
func unlock_text(group: int) -> String:
	if is_group_open(group):
		return ""
	return "Win %d parks in %s to open this group." % [OPEN_AFTER, group_name(group - 1)]


## "You have won 1 of the 3 you need." for a locked group, "" otherwise.
func unlock_progress(group: int) -> String:
	if is_group_open(group):
		return ""
	return "You have won %d of the %d you need." % [mini(won_in_group(group - 1), OPEN_AFTER), OPEN_AFTER]


func won_total() -> int:
	var count: int = 0
	for item: Dictionary in entries:
		if progress.is_won(str(item["id"])):
			count += 1
	return count


## The park to offer next after the player played park id: "" until id is won,
## then the next one that is open and not won. The win page and the front door
## both ask this, so they always name the same park.
func next_park(id: String) -> String:
	if not progress.is_won(id):
		return ""
	return next_after(id)


## The next park after this one that is open and not won yet, or "".
func next_after(id: String) -> String:
	var number: int = number_of(id)
	if number <= 0 and id != TUTORIAL_ID:
		return ""
	for item: Dictionary in entries:
		if int(item["number"]) > number and is_open(str(item["id"])) and not progress.is_won(str(item["id"])):
			return str(item["id"])
	return ""


# Words ------------------------------------------------------------------------

## "End of October, Year 2", or "" when the goal has no deadline.
static func deadline_text(def: ScenarioDef) -> String:
	var months: int = _int_in(def.objective, "deadline_months")
	if months <= 0:
		return ""
	var last: int = def.start_month + months - 1
	return "End of %s, Year %d" % [UiKit.MONTHS_LONG[last % 12], last / 12 + 1]


## "Dec, Year 4" for a short line.
static func deadline_short(def: ScenarioDef) -> String:
	var months: int = _int_in(def.objective, "deadline_months")
	if months <= 0:
		return ""
	var last: int = def.start_month + months - 1
	return "%s, Year %d" % [UiKit.MONTHS[last % 12], last / 12 + 1]


## The goal in one short line: "1,100 guests by Dec, Year 4".
static func goal_short(def: ScenarioDef) -> String:
	if def.objective.is_empty():
		return "No goal. Build what you like."
	var o: Dictionary = def.objective
	var text: String = ""
	match str(o.get("kind", "")):
		"guests":
			text = "%s guests" % UiKit.number(_int_in(o, "target"))
			if _int_in(o, "rating") > 0:
				text += ", rating %d" % _int_in(o, "rating")
		"park_value":
			text = "Park value %s" % UiKit.money_whole(_int_in(o, "target"))
		"ride_income":
			text = "%s of rides a month" % UiKit.money_whole(_int_in(o, "target"))
		"coasters":
			text = "%d coasters at excitement %s or more" % [_int_in(o, "target"), UiKit.rating(_int_in(o, "excitement"))]
		"repay_loan":
			text = "Pay off the loan"
		"rescue":
			text = "Rescue: rating %d, %s guests" % [_int_in(o, "rating"), UiKit.number(_int_in(o, "guests"))]
	if text.is_empty():
		return str(o.get("text", ""))
	var when: String = deadline_short(def)
	return text if when.is_empty() else "%s by %s" % [text, when]


## The full goal sentence: the data's own text, else one made from the goal.
static func goal_long(def: ScenarioDef) -> String:
	if def == null or def.objective.is_empty():
		return "No goal. Build what you like."
	var own: String = str(def.objective.get("text", ""))
	return own if not own.is_empty() else objective_sentence(def)


## A sentence for any objective kind (DESIGN 20.1).
static func objective_sentence(def: ScenarioDef) -> String:
	var o: Dictionary = def.objective
	var text: String = ""
	match str(o.get("kind", "")):
		"guests":
			text = "Have %s guests in the park" % UiKit.number(_int_in(o, "target"))
			if _int_in(o, "rating") > 0:
				text += " and a park rating of %d or more" % _int_in(o, "rating")
		"park_value":
			text = "Make the park worth %s or more" % UiKit.money_whole(_int_in(o, "target"))
		"ride_income":
			var months: int = maxi(1, _int_in(o, "months"))
			text = "Take %s or more in ride tickets in a month" % UiKit.money_whole(_int_in(o, "target"))
			if months > 1:
				text = "Take %s or more in ride tickets in each of %d months in a row" % [UiKit.money_whole(_int_in(o, "target")), months]
		"coasters":
			text = "Have %d open coasters with excitement %s or more" % [_int_in(o, "target"), UiKit.rating(_int_in(o, "excitement"))]
			if _int_in(o, "length") > 0:
				text += ", each %s m long or more" % UiKit.number(_int_in(o, "length"))
			if bool(o.get("different", false)):
				text += ", all of different types"
		"repay_loan":
			text = "Pay off the whole loan"
			if _int_in(o, "value") > 0:
				text += " with the park worth %s or more" % UiKit.money_whole(_int_in(o, "value"))
			if _int_in(o, "guests") > 0:
				text += " with %s guests in the park" % UiKit.number(_int_in(o, "guests"))
		"rescue":
			text = "Get the park rating to %d with %s guests and cash of $0 or more at %d month ends in a row" % [
				_int_in(o, "rating"), UiKit.number(_int_in(o, "guests")), maxi(1, _int_in(o, "months"))]
	if text.is_empty():
		return ""
	var when: String = deadline_text(def)
	return "%s by the %s." % [text, when.to_lower()] if not when.is_empty() else text + "."


## A milestone's words: the text the event or the file gave, else a sentence
## made from milestone index of the scenario.
static func milestone_words(def: ScenarioDef, index: int, given: String) -> String:
	if not given.is_empty() or def == null or index < 0 or index >= def.milestones.size():
		return given
	var own: String = str(def.milestones[index].get("text", ""))
	return own if not own.is_empty() else milestone_sentence(def.milestones[index])


## The same words for a stage on the way to a bigger goal of the same kind:
## "Halfway: 50 guests in the park." when the goal is a guest count twice as
## large, "On the way: 50 guests in the park." when it is just larger. Any other
## step keeps its words. goal_guests is the goal's guest count, or 0.
static func stage_words(def: ScenarioDef, index: int, words: String, goal_guests: int) -> String:
	if def == null or index < 0 or index >= def.milestones.size():
		return words
	var m: Dictionary = def.milestones[index]
	var n: int = _int_in(m, "target")
	if str(m.get("kind", "")) != "guests" or goal_guests <= n or n <= 0:
		return words
	var lead: String = "Halfway" if goal_guests == n * 2 else "On the way"
	return "%s: %s guests in the park." % [lead, UiKit.number(n)]


## A sentence for any milestone kind (DESIGN 20.4).
static func milestone_sentence(m: Dictionary) -> String:
	var n: int = _int_in(m, "target")
	var thing: String = str(m.get("def", "")).replace("_", " ")
	match str(m.get("kind", "")):
		"open_rides":
			return "Open %d rides." % n
		"open_food_and_drink":
			return "Open a food stall and a drink stall."
		"guests":
			return "Reach %s guests in the park." % UiKit.number(n)
		"open_ride_type":
			return "Open a %s." % thing
		"open_ride_category":
			return "Open %d %s rides." % [n, str(m.get("category", ""))]
		"open_stall_type":
			return "Open a %s." % thing
		"coaster_excitement":
			return "Open %d coasters with excitement %s or more." % [n, UiKit.rating(_int_in(m, "excitement"))]
		"coaster_trains":
			return "Run a coaster with %d trains." % n
		"rating":
			return "Reach a park rating of %d." % n
		"park_value":
			return "Make the park worth %s." % UiKit.money_whole(n)
		"monthly_profit":
			return "Make a profit of %s in a month." % UiKit.money_whole(n)
		"ride_income":
			return "Take %s in ride tickets in a month." % UiKit.money_whole(n)
		"loan_repaid":
			return "Repay %s of the loan." % UiKit.money_whole(n)
		"research_done":
			return "Finish researching %s." % (thing if not thing.is_empty() else "%d items" % n)
		"staff":
			return "Hire %d %s." % [n, str(m.get("role", "staff"))]
		"repair_ride":
			return "Repair the %s." % thing
		"max_intensity":
			return "Have no open ride with intensity over %s." % UiKit.rating(n)
		"dirt_per_tile":
			return "Keep litter under %d.%03d a path tile." % [n / 1000, n % 1000]
		"lost_guests":
			return "Get lost guests under %d%%." % n
		"award":
			return "Win an award."
		"vip_praise":
			return "Win a VIP's praise." if n <= 1 else "Win a VIP's praise %d times." % n
		"cash_streak":
			return "Keep cash at $0 or more at %d month ends in a row." % n
		"land_bought":
			return "Buy %d tiles of land." % n
		"path_over_water":
			return "Build a path over the water."
		"paths_join":
			return "Join the two paths."
	return ""


static func _int_in(item: Dictionary, key: String) -> int:
	return CommandInput.get_int(item, key, 0, 1000000000, 0)


## "Won in March, Year 2" from a progress entry.
static func won_text(item: Dictionary) -> String:
	return "Won in %s, Year %d" % [UiKit.MONTHS_LONG[clampi(int(item.get("month", 0)), 0, 11)], maxi(1, int(item.get("year", 1)))]


## "64 by 48 tiles".
static func map_text(def: ScenarioDef) -> String:
	return "%d by %d tiles" % [def.map_size.x, def.map_size.y]


# What is new ------------------------------------------------------------------

## For each park, what the parks before it did not have. The first park has
## everything it uses, so it says "the basics" instead.
func _find_what_is_new() -> void:
	var seen_rides: Dictionary[String, bool] = {}
	var seen_climates: Dictionary[String, bool] = {}
	var weather: bool = false
	var loans: bool = false
	var research: bool = false
	var rating: bool = false
	var gate: bool = false
	var vandals: bool = false
	for item: Dictionary in entries:
		var def: ScenarioDef = item["def"]
		var systems: PackedStringArray = PackedStringArray()
		var first: bool = int(item["number"]) == 1
		if def.climate != "":
			if not weather:
				systems.append("weather and seasons")
			elif not seen_climates.has(def.climate):
				systems.append("a %s climate" % CLIMATES.get(def.climate, def.climate))
			weather = true
			seen_climates[def.climate] = true
		if (def.max_loan > 0 or def.loan > 0) and not loans:
			loans = true
			systems.append("bank loans")
		if def.research.size() > 0 and not research:
			research = true
			systems.append("research")
		if def.live_rating and not rating:
			rating = true
			systems.append("the park rating")
		if def.admission != "rides" and not gate:
			gate = true
			systems.append("entrance fees")
		if def.vandalism and not vandals:
			vandals = true
			systems.append("vandals and guards")
		var fresh: PackedStringArray = PackedStringArray()
		for ride_id: String in def.available:
			if library.rides.has(ride_id) and not seen_rides.has(ride_id):
				seen_rides[ride_id] = true
				fresh.append(library.rides[ride_id].name)
		item["new_systems"] = systems
		item["new_rides"] = PackedStringArray() if first else fresh


## One short line for a card: "New: weather and seasons, bank loans, 3 rides".
func new_text(id: String) -> String:
	var item: Dictionary = entry(id)
	if item.is_empty():
		return ""
	if int(item["number"]) == 1:
		return "The basics: rides, stalls and staff."
	var bits: PackedStringArray = PackedStringArray()
	for system: String in item["new_systems"]:
		bits.append(system)
	var rides: PackedStringArray = item["new_rides"]
	if rides.size() == 1:
		bits.append("1 ride")
	elif rides.size() > 1:
		bits.append("%d rides" % rides.size())
	if bits.is_empty():
		return "A new map and a bigger goal."
	return "New: " + ", ".join(bits) + "."


## The names of the new rides, for the details sheet.
func new_rides(id: String) -> PackedStringArray:
	var item: Dictionary = entry(id)
	return item["new_rides"] if not item.is_empty() else PackedStringArray()
