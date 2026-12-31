# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ParkRating
extends RefCounted
## The park rating (DESIGN 17.1) and the yearly awards (17.3).
##
## A scenario with live_rating false keeps the Phase 2 rule: the rating stays
## at its starting value, nothing is sampled and no award is judged. Parks
## saved before this file existed load that way.
##
## The rating draws no random number. Factors are thousandths (DESIGN 7.4).

@warning_ignore_start("integer_division")

## The seven parts, in the order of the 17.1 table, with their maximums.
const PARTS: PackedStringArray = ["happiness", "ride_quality", "variety", "cleanliness", "reliability", "safety", "guest_flow"]
const PART_NAMES: PackedStringArray = ["Happiness", "Ride quality", "Variety", "Cleanliness", "Reliability", "Safety", "Guest flow"]
const PART_MAX: PackedInt32Array = [300, 200, 100, 150, 100, 100, 50]
## Cleanliness points lost per unit of dirt per path tile: 150 / 1 (17.1,
## since 2026-12-24; it was 150 / 0.5).
const DIRT_COST: int = 150
## Award ids, names, kinds and the rule each names (17.3). Story World and
## Smooth Journey are listed but not judged until themes and stations exist.
const AWARDS: PackedStringArray = [
	"sparkling_paths", "litter_warning", "fair_prices", "rip_off_warning", "steady_hands", "safety_warning",
	"big_thrills", "easy_afternoon", "feast", "empty_plates_warning", "picture_postcard", "smiles",
	"rising_star", "splash", "story_world", "smooth_journey",
]
const AWARD_NAMES: PackedStringArray = [
	"Sparkling Paths", "Litter Warning", "Fair Prices", "Rip-off Warning", "Steady Hands", "Safety Warning",
	"Big Thrills", "Easy Afternoon", "Feast", "Empty Plates Warning", "Picture Postcard", "Smiles",
	"Rising Star", "Splash", "Story World", "Smooth Journey",
]
const AWARD_WARNING: Array[bool] = [
	false, true, false, true, false, true, false, false, false, true, false, false, false, false, false, false,
]
const AWARD_RULES: PackedStringArray = [
	"The paths stayed very clean all year.",
	"The paths were dirty for much of the year.",
	"Ride prices were well under what guests thought fair, and the park was well rated.",
	"Ride prices were well over what guests thought fair.",
	"No crash all year, at least 10 rides, and few breakdowns.",
	"A train crashed with riders on board this year.",
	"5 or more open coasters with excitement 6.50 or more.",
	"8 or more open gentle rides with excitement 2.00 or more.",
	"6 or more foods and 3 or more drinks on sale, and enough stalls for the crowd.",
	"Far too few food and drink stalls for the crowd.",
	"The park is full of scenery for its size.",
	"Guests were very happy on average all year.",
	"The park rating rose by 150 or more this year.",
	"4 or more open water rides with excitement 3.00 or more.",
	"3 or more themed rides using 2 or more themes.",
	"2 or more open transport rides with 2 or more stations each.",
]
## Parts of the rating that look back in time. Breakdowns count over 8 days
## (17.1, since 2026-12-24). A save from before keeps up to 30 days; the load
## keeps the last 8 of them.
const BREAKDOWN_DAYS: int = 8
const BREAKDOWN_DAYS_OLD: int = 30
## Reliability counts per this many rides, and never fewer (17.1).
const RELIABILITY_PER: int = 5
const CRASH_SAFETY_TICKS: int = SimClock.TICKS_PER_MONTH * 12
const CRASH_ARRIVAL_TICKS: int = SimClock.TICKS_PER_MONTH * 2
## Awards need the park open this many months of the year.
const OPEN_MONTHS_NEEDED: int = 6
## Far ceilings for a save.
const MAX_SUM: int = 1 << 50
## The switch of a park saved with the fixed rating to the live one (17.1):
## in its first month the rating falls at most this far below the fixed
## value, and for its first two months the goals read it as at least the
## fixed value.
const SWITCH_HOLD: int = 60
const SWITCH_GOAL_TICKS: int = SimClock.TICKS_PER_MONTH * 2
const SWITCH_NEWS: String = "Guests now rate your park every day. See Park, Rating."

var value: int = 500
## True when the rating is worked out each day and awards are judged.
var live: bool = false
## The last day's parts, in PARTS order, for the park panel.
var parts: PackedInt32Array = PackedInt32Array([150, 0, 0, 150, 100, 100, 50])
## Breakdowns per day for the last BREAKDOWN_DAYS days, oldest first.
var daily_breakdowns: PackedInt32Array = PackedInt32Array()
## The sum of every ride's breakdowns this year at the last end of day.
var breakdown_total: int = 0
## Tick of the last crash with riders, -1 for none.
var last_crash_tick: int = -1
## This year's samples and totals, for the awards.
var year_days: int = 0
var year_dirt: int = 0
var year_happy_days: int = 0
var year_happiness: int = 0
var year_rating: int = 0
var year_start_rating: int = 500
var year_ticket_paid: int = 0
var year_ticket_fair: int = 0
var year_breakdowns: int = 0
var year_crash: bool = false
var open_months: int = 0
## The switch to the live rating: the tick it happened (-1 for none), the
## fixed value it started from, and true until the end of that year, which
## judges no awards. Saved; older saves have none.
var switch_tick: int = -1
var switch_from: int = -1
var quiet_year: bool = false
## True for a park loaded with the fixed rating: at its next end of day it
## switches if its scenario now has the live rating. Not saved: every load
## works it out again from the saved rating.
var switch_due: bool = false
## Awards and warnings held, each {"id": String, "year": int}. Each lasts
## until the next judging, 12 months.
var awards: Array[Dictionary] = []


func start(_park: Park, def: ScenarioDef) -> void:
	value = clampi(def.park_rating, 0, 1000)
	live = def.live_rating
	year_start_rating = value


# Arrival factors, all pure ---------------------------------------------------------

## f_rating in thousandths (7.4).
func f_rating() -> int:
	return 200 + value


## f_awards in thousandths: +0.10 per award, -0.10 per warning, 0.7 to 1.3.
func f_awards() -> int:
	var f: int = 1000
	for a: Dictionary in awards:
		f += -100 if is_warning(str(a["id"])) else 100
	return clampi(f, 700, 1300)


## f_crash in thousandths: 0.85 for 2 months after a crash with riders.
func f_crash(park: Park) -> int:
	if last_crash_tick >= 0 and park.clock.tick - last_crash_tick < CRASH_ARRIVAL_TICKS:
		return 850
	return 1000


static func is_warning(id: String) -> bool:
	var index: int = AWARDS.find(id)
	return index >= 0 and AWARD_WARNING[index]


static func award_name(id: String) -> String:
	var index: int = AWARDS.find(id)
	return AWARD_NAMES[index] if index >= 0 else ""


## For the park panel: one row per part, {"id", "name", "points", "max"}.
func breakdown() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in PARTS.size():
		out.append({"id": PARTS[i], "name": PART_NAMES[i], "points": parts[i], "max": PART_MAX[i]})
	return out


## Awards held, for a panel: {"id", "name", "kind" ("award" or "warning"),
## "rule", "year"}.
func held() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: Dictionary in awards:
		var index: int = AWARDS.find(str(a["id"]))
		out.append({"id": a["id"], "name": AWARD_NAMES[index], "kind": "warning" if AWARD_WARNING[index] else "award",
			"rule": AWARD_RULES[index], "year": a["year"]})
	return out


# Hooks other stores call -----------------------------------------------------------

## A crash with riders on board (DESIGN 9.12). The crash code calls this.
func note_crash(park: Park) -> void:
	last_crash_tick = park.clock.tick
	year_crash = true


## A ride ticket paid, with the ride's fair price at that moment, for the
## Fair Prices and Rip-off rules.
func note_ticket(price: int, fair: int) -> void:
	if not live:
		return
	year_ticket_paid = mini(MAX_SUM, year_ticket_paid + maxi(0, price))
	year_ticket_fair = mini(MAX_SUM, year_ticket_fair + maxi(0, fair))


# The parts --------------------------------------------------------------------------

## Works out the seven parts now (17.1). Pure.
func compute_parts(park: Park) -> PackedInt32Array:
	return _parts(park, PackedInt32Array([0, 0, 0, 0]))


## compute_parts(), also leaving [path tiles, dirt, guests inside, sum of
## their happiness in whole points] in sums, so the day's end does not walk
## the guests and the paths twice.
func _parts(park: Park, sums: PackedInt32Array) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(PARTS.size())
	# Happiness and guest flow.
	var count: int = 0
	var happy: int = 0
	var lost: int = 0
	for g: Guest in park.guests.in_order():
		if not g.inside:
			continue
		count += 1
		happy += g.happiness / 1000
		if g.lost_s > 0:
			lost += 1
	out[0] = happy * 3 / (10 * count) if count > 0 else 150
	out[6] = maxi(0, (50 * count - 250 * lost) / count) if count > 0 else 50
	# Ride quality, variety, reliability.
	var appeals: PackedInt32Array = PackedInt32Array()
	var kinds: Dictionary[String, bool] = {}
	var broken: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.state == Ride.State.BROKEN:
			broken += 1
		if r.state != Ride.State.OPEN or r.def == null:
			continue
		appeals.append(maxi(0, park.rides.appeal(park, r)))
		kinds[r.def.id] = true
	appeals.sort()
	var top: int = 0
	for i: int in mini(10, appeals.size()):
		top += appeals[appeals.size() - 1 - i]
	out[1] = mini(PART_MAX[1], top / 50)
	out[2] = mini(10, kinds.size()) * 10
	var recent: int = 0
	for n: int in daily_breakdowns:
		recent += n
	# Per 5 rides: every built ride and coaster, open or not (17.1).
	var penalty: int = (25 * broken + 5 * recent) * RELIABILITY_PER / maxi(RELIABILITY_PER, park.rides.ids.size())
	out[4] = maxi(0, 100 - penalty)
	# Cleanliness: 150 on clean paths, 0 at 1 dirt per path tile (one vomit
	# counts as 3).
	var counted: Array = [0, 0]
	_dirt(park, counted)
	var tiles: int = counted[0]
	var dirt: int = counted[1]
	out[3] = maxi(0, (150 * tiles - DIRT_COST * dirt) / tiles) if tiles > 0 else 150
	sums[0] = tiles
	sums[1] = dirt
	sums[2] = count
	sums[3] = happy
	# Safety.
	out[5] = 0 if last_crash_tick >= 0 and park.clock.tick - last_crash_tick < CRASH_SAFETY_TICKS else 100
	return out


## Path and queue pieces, and their dirt (litter + 3 × vomit), into out[0]
## and out[1]. Roads are not paths the player keeps clean. World keeps both
## counts as pieces and dirt change.
static func _dirt(park: Park, out: Array) -> void:
	out[0] = park.world.path_pieces
	out[1] = park.world.path_dirt


# The tick ------------------------------------------------------------------------------

## End of day (DESIGN 6.4, after the weather): the new rating and the day's
## samples.
func end_day(park: Park) -> void:
	if not live:
		if not switch_due or park.scenario.def == null or not park.scenario.def.live_rating:
			return
		_go_live(park)
	var total: int = 0
	for id: int in park.rides.ids:
		total += park.rides.ride(id).breakdowns_this_year
	var today: int = total - breakdown_total if total >= breakdown_total else total
	breakdown_total = total
	daily_breakdowns.append(today)
	while daily_breakdowns.size() > BREAKDOWN_DAYS:
		daily_breakdowns.remove_at(0)
	year_breakdowns = mini(MAX_SUM, year_breakdowns + today)
	var sums: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	parts = _parts(park, sums)
	var target: int = 0
	for p: int in parts:
		target += p
	var delta: int = target - value
	if delta != 0:
		value += signi(delta) * ((absi(delta) + 3) / 4)
	value = clampi(value, 0, 1000)
	if switch_tick >= 0 and park.clock.tick - switch_tick < SimClock.TICKS_PER_MONTH:
		value = maxi(value, switch_from - SWITCH_HOLD)
	# Samples for the awards.
	year_days += 1
	year_rating += value
	# The same paths and guests the parts just counted.
	if sums[0] > 0:
		year_dirt += sums[1] * 1000 / sums[0]
	var count: int = sums[2]
	var happy: int = sums[3]
	if count > 0:
		year_happy_days += 1
		year_happiness += happy / count


## The one step from the fixed rating to the live one, at the first end of
## day after a load (17.1). The rating then moves as every day, a quarter of
## the way, from the fixed value. This year judges no awards, and the
## breakdowns count from today.
func _go_live(park: Park) -> void:
	live = true
	switch_due = false
	switch_tick = park.clock.tick
	switch_from = value
	quiet_year = true
	var total: int = 0
	for id: int in park.rides.ids:
		total += park.rides.ride(id).breakdowns_this_year
	breakdown_total = total
	daily_breakdowns = PackedInt32Array()
	year_days = 0
	year_dirt = 0
	year_happy_days = 0
	year_happiness = 0
	year_rating = 0
	year_breakdowns = 0
	open_months = 0
	year_start_rating = value
	park.events.push("park.rating_live", {"text": SWITCH_NEWS, "from": value})


## The rating the goals read (20.1): for the first two months after the
## switch at least the fixed value it had, so a goal met or half counted
## under the fixed rating is not lost to the switch. Pure.
func goal_value(park: Park) -> int:
	if switch_tick >= 0 and park.clock.tick - switch_tick < SWITCH_GOAL_TICKS:
		return maxi(value, switch_from)
	return value


func end_month(park: Park) -> void:
	if live and park.scenario.park_open:
		open_months += 1


## End of year, after the month end (DESIGN 6.4): awards, then the new year.
func end_year(park: Park) -> void:
	if not live:
		return
	awards = []
	# The year of the switch judges nothing: it was not rated all year.
	var quiet: bool = quiet_year
	quiet_year = false
	if open_months >= OPEN_MONTHS_NEEDED and not quiet:
		var year: int = park.clock.year()
		for id: String in judge(park):
			awards.append({"id": id, "year": year})
			var index: int = AWARDS.find(id)
			park.events.push("park.award", {"id": id, "name": AWARD_NAMES[index],
				"kind": "warning" if AWARD_WARNING[index] else "award", "text": AWARD_RULES[index]})
	year_days = 0
	year_dirt = 0
	year_happy_days = 0
	year_happiness = 0
	year_rating = 0
	year_ticket_paid = 0
	year_ticket_fair = 0
	year_breakdowns = 0
	year_crash = false
	open_months = 0
	year_start_rating = value


## The award and warning ids this year earns, in AWARDS order. Pure.
func judge(park: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var counted: Array = [0, 0]
	_dirt(park, counted)
	var tiles: int = counted[0]
	var avg_dirt: int = year_dirt / year_days if year_days > 0 else 0
	var avg_rating: int = year_rating / year_days if year_days > 0 else value
	var avg_happy: int = year_happiness / year_happy_days if year_happy_days > 0 else 0
	var ride_count: int = park.rides.ids.size()
	var coasters: int = 0
	var gentle: int = 0
	var water: int = 0
	# Story World counts every ride with a theme bonus (RATINGS 9.5), open or
	# not, as 17.3 says; Smooth Journey counts open transport lines.
	var themed: int = 0
	var themes: PackedStringArray = PackedStringArray()
	var lines: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.bonus_theme != "":
			themed += 1
			if not themes.has(r.bonus_theme):
				themes.append(r.bonus_theme)
		if r.state != Ride.State.OPEN or r.def == null:
			continue
		if r.def.category == "transport" and park.rides.station_count(r) >= 2:
			lines += 1
		if r.def.category == "coaster" and r.excitement >= 650:
			coasters += 1
		elif r.def.category == "gentle" and r.excitement >= 200:
			gentle += 1
		elif r.def.category == "water" and r.excitement >= 300:
			water += 1
	var foods: Dictionary[String, bool] = {}
	var drinks: Dictionary[String, bool] = {}
	var stalls: int = 0
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if not s.open or s.def == null:
			continue
		if s.def.kind == "food":
			foods[s.def.id] = true
			stalls += 1
		elif s.def.kind == "drink":
			drinks[s.def.id] = true
			stalls += 1
	var guests: int = park.guests.in_park
	if tiles >= 100 and year_days > 0 and avg_dirt < 20:
		out.append("sparkling_paths")
	if year_days > 0 and avg_dirt > 100:
		out.append("litter_warning")
	if year_ticket_fair > 0 and year_ticket_paid * 100 <= year_ticket_fair * 75 and avg_rating >= 600:
		out.append("fair_prices")
	if year_ticket_fair > 0 and year_ticket_paid * 100 >= year_ticket_fair * 115:
		out.append("rip_off_warning")
	if not year_crash and ride_count >= 10 and year_breakdowns <= ride_count:
		out.append("steady_hands")
	if year_crash:
		out.append("safety_warning")
	if coasters >= 5:
		out.append("big_thrills")
	if gentle >= 8:
		out.append("easy_afternoon")
	if foods.size() >= 6 and drinks.size() >= 3 and stalls * 150 >= guests:
		out.append("feast")
	if guests >= 300 and stalls * 400 < guests:
		out.append("empty_plates_warning")
	if tiles > 0 and park.world.scenery_total() >= 20 * tiles:
		out.append("picture_postcard")
	if year_happy_days > 0 and avg_happy >= 780:
		out.append("smiles")
	if value >= year_start_rating + 150:
		out.append("rising_star")
	if water >= 4:
		out.append("splash")
	if themed >= 3 and themes.size() >= 2:
		out.append("story_world")
	if lines >= 2:
		out.append("smooth_journey")
	return out


# Saving -----------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var list: Array = []
	for a: Dictionary in awards:
		list.append(a.duplicate())
	return {
		"value": value, "live": live, "parts": Array(parts), "daily_breakdowns": Array(daily_breakdowns),
		"breakdown_total": breakdown_total, "last_crash_tick": last_crash_tick, "year_days": year_days,
		"year_dirt": year_dirt, "year_happy_days": year_happy_days, "year_happiness": year_happiness,
		"year_rating": year_rating, "year_start_rating": year_start_rating, "year_ticket_paid": year_ticket_paid,
		"year_ticket_fair": year_ticket_fair, "year_breakdowns": year_breakdowns, "year_crash": year_crash,
		"open_months": open_months, "awards": list,
		"switch_tick": switch_tick, "switch_from": switch_from, "quiet_year": quiet_year,
	}


## A missing section (an older save) gives the Phase 2 rule: 500, not live.
## Bad fields fall back to defaults. Never refuses the load.
func from_dict(park: Park, data: Dictionary) -> bool:
	value = SimRead.int_at(data, "value", 0, 1000, 500)
	live = SimRead.bool_at(data, "live", false)
	switch_due = not live
	# Ticks that have happened: none past the park's clock (loaded first).
	var now: int = park.clock.tick
	switch_tick = SimRead.int_at(data, "switch_tick", -1, now, -1)
	switch_from = SimRead.int_at(data, "switch_from", -1, 1000, -1)
	quiet_year = SimRead.bool_at(data, "quiet_year", false)
	if switch_from < 0:
		switch_tick = -1
	var p: PackedInt32Array = SimRead.ints_kept(data.get("parts"), 0, 300, PARTS.size())
	parts = p if p.size() == PARTS.size() else PackedInt32Array([150, 0, 0, 150, 100, 100, 50])
	daily_breakdowns = SimRead.ints_kept(data.get("daily_breakdowns"), 0, 1000000, BREAKDOWN_DAYS_OLD)
	if daily_breakdowns.size() > BREAKDOWN_DAYS:
		daily_breakdowns = daily_breakdowns.slice(daily_breakdowns.size() - BREAKDOWN_DAYS)
	breakdown_total = SimRead.int_at(data, "breakdown_total", 0, MAX_SUM, 0)
	last_crash_tick = SimRead.int_at(data, "last_crash_tick", -1, now, -1)
	year_days = SimRead.int_at(data, "year_days", 0, 1000, 0)
	year_dirt = SimRead.int_at(data, "year_dirt", 0, MAX_SUM, 0)
	year_happy_days = SimRead.int_at(data, "year_happy_days", 0, 1000, 0)
	year_happiness = SimRead.int_at(data, "year_happiness", 0, MAX_SUM, 0)
	year_rating = SimRead.int_at(data, "year_rating", 0, MAX_SUM, 0)
	year_start_rating = SimRead.int_at(data, "year_start_rating", 0, 1000, value)
	year_ticket_paid = SimRead.int_at(data, "year_ticket_paid", 0, MAX_SUM, 0)
	year_ticket_fair = SimRead.int_at(data, "year_ticket_fair", 0, MAX_SUM, 0)
	year_breakdowns = SimRead.int_at(data, "year_breakdowns", 0, MAX_SUM, 0)
	year_crash = SimRead.bool_at(data, "year_crash", false)
	open_months = SimRead.int_at(data, "open_months", 0, 12, 0)
	awards = []
	for item: Variant in SimRead.array_at(data, "awards", AWARDS.size()):
		if item is Dictionary:
			var id: String = SimRead.text_at(item, "id", "")
			if AWARDS.has(id):
				awards.append({"id": id, "year": SimRead.int_at(item, "year", 1, 100000, 1)})
	return true
