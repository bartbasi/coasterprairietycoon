# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiFeatureGate
extends RefCounted
## When each new feature shows (FEATURES 8). A new player meets them one at a
## time, by the park's age in months or by a fact about a ride. Nothing is
## saved: it is all worked out from the clock and the rides. The sandbox, the
## scenario editor and the track designer show everything from the start. A
## park older than every limit shows everything, and says nothing about it:
## news only comes when a month starts that is a feature's own month.
##
## Every page that holds a new feature asks shows() before it builds the part.

## Where a feature first shows.
## "start": always. "month": the park's month number (1 is the first month).
## "fact": a fact about one ride, named by rule.
## "first_test": once any tracked ride has passed its test.
const FEATURES: Dictionary[String, Dictionary] = {
	"look": {"when": "start"},
	"cars": {"when": "start"},
	"name_sign": {"when": "start"},
	"scenery_alive": {"when": "start"},
	"text_sign": {"when": "start"},
	"records": {"when": "first_test"},
	"program": {"when": "month", "month": 2, "name": "ride programs", "where": "Open a ride, then Operation."},
	"recipes": {"when": "month", "month": 2, "name": "recipes", "where": "Open a food or drink stall."},
	"tables": {"when": "month", "month": 2, "name": "tables and parasols", "where": "Look in the Paths list, after the bench."},
	"awnings": {"when": "month", "month": 2, "name": "awnings and neon signs", "where": "Look in the Walls list."},
	"music": {"when": "month", "month": 3, "name": "ride music", "where": "Open a ride and pick a tune."},
	"special": {"when": "month", "month": 3, "name": "today's special", "where": "Open a stall."},
	"signposts": {"when": "month", "month": 3, "name": "signposts", "where": "Look in the Paths list."},
	"fountains": {"when": "month", "month": 3, "name": "drinking fountains", "where": "Look in the Paths list."},
	"misters": {"when": "month", "month": 4, "name": "misters", "where": "Look in the Paths list, next to the queue screen.", "early_climates": ["warm_coast", "dry_heat"]},
	"second_counter": {"when": "month", "month": 4, "name": "a second counter", "where": "Open a stall."},
	"extras": {"when": "fact", "rule": "flat_open_1", "news": "New to try: extras for %s. Open its panel, then Operation."},
	"track_effects": {"when": "fact", "rule": "tracked_tested"},
	"coaster_extras": {"when": "fact", "rule": "tracked_open_3"},
	"overhaul": {"when": "fact", "rule": "age_24", "news": "%s is old enough for an overhaul. Open its panel, then Upkeep."},
}


## True for a park that shows everything from the start: a sandbox, the
## scenario editor and the track designer. A park with no scenario does too.
static func shows_all(park: Park) -> bool:
	if park == null or park.scenario == null or park.scenario.def == null:
		return true
	var def: ScenarioDef = park.scenario.def
	return def.sandbox or def.editor or def.id == ScenarioDef.DESIGNER_ID or def.id == ScenarioDef.EDITOR_ID or def.id == ScenarioDef.SANDBOX_ID


## The park's month number: 1 in the first month, 2 in the second.
static func month_number(park: Park) -> int:
	return park.clock.month_count() + 1 if park != null else 1


## True when the feature shows now. A feature that depends on a ride's own
## facts needs the ride; without one it does not show.
static func shows(park: Park, id: String, ride: Ride = null) -> bool:
	return shows_at(park, id, ride, park.clock.tick if park != null else 0)


## The same, as it is at this tick.
static func shows_at(park: Park, id: String, ride: Ride, now: int) -> bool:
	if not FEATURES.has(id):
		return true
	if shows_all(park):
		return true
	var row: Dictionary = FEATURES[id]
	match str(row["when"]):
		"start":
			return true
		"month":
			if now / SimClock.TICKS_PER_MONTH + 1 >= int(row["month"]):
				return true
			var early: Array = row.get("early_climates", [])
			return early.has(park.scenario.def.climate)
		"first_test":
			for ride_id: int in park.rides.ids:
				if _tested(park.rides.ride(ride_id)):
					return true
			return false
		"fact":
			return ride != null and _fact(ride, str(row["rule"]), now)
	return false


## The news lines for the month that has just begun. Only a feature whose own
## month this is is named, once, so a park opened late gets none, and a
## feature that shows from the start by its climate is not announced.
static func news_lines(park: Park, month: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if shows_all(park):
		return out
	var ids: Array = FEATURES.keys()
	ids.sort()
	for id: String in ids:
		var row: Dictionary = FEATURES[id]
		if str(row["when"]) != "month" or int(row["month"]) != month:
			continue
		var early: Array = row.get("early_climates", [])
		if early.has(park.scenario.def.climate):
			continue
		out.append("New to try: %s. %s" % [str(row["name"]), str(row["where"])])
	return out


## The news line for the first record of a park (F7).
const RECORDS_NEWS: String = "New to try: park records. Open Park, then Records."


## The busy park hint (DESIGN 17.2a), word for word.
const BUSY_PARK_HINT: String = "Your park is busy, but the rating fell because the paths are dirty. Open Staff and hire another handyman, and put bins along the busy paths."
## The rating fall, the guests and the Cleanliness limit of that hint.
## The id the park saves once it has told the hint (Park.hints_told).
const BUSY_HINT_ID: String = "busy_park"
const BUSY_RATING_FALL: int = 40
const BUSY_GUESTS: int = 150
const BUSY_CLEANLINESS_UNDER: int = 110


## True at a month end when the busy park hint is due (DESIGN 17.2a): the
## rating is at least 40 lower than at the month end before, the month's
## average guests are at least 150 and at least last month's, and the
## Cleanliness part is under 110 of 150. Not in the tutorial, and not in a park
## whose rating is not live. False once the park has told it (park.hints_told). Pure: it reads the
## history.
static func busy_park_hint_due(park: Park) -> bool:
	if park == null or park.rating == null or not park.rating.live or Tutorial.is_tutorial(park):
		return false
	if park.hints_told.has(BUSY_HINT_ID):
		return false
	var rating: PackedInt64Array = park.history.monthly("rating")
	var guests: PackedInt64Array = park.history.monthly("guests")
	if rating.size() < 2 or guests.size() < 2:
		return false
	if rating[rating.size() - 2] - rating[rating.size() - 1] < BUSY_RATING_FALL:
		return false
	var now: int = guests[guests.size() - 1]
	if now < BUSY_GUESTS or now < guests[guests.size() - 2]:
		return false
	return park.rating.parts[ParkRating.PARTS.find("cleanliness")] < BUSY_CLEANLINESS_UNDER


## True while every record of the park was set this month: the first test of a
## park that had none. Nothing is saved for it. A later month with a record
## for every kind at once may say it again, which does no harm.
static func records_are_new(park: Park) -> bool:
	if park == null or park.records.is_empty() or shows_all(park):
		return false
	var month: int = park.clock.month_count()
	for e: Dictionary in park.records.entries:
		if int(e["month"]) != month:
			return false
	return true


static func _tested(ride: Ride) -> bool:
	return ride != null and ride.is_tracked() and ride.track != null and ride.track.test_state == TrackRide.TestState.PASSED


static func _open_ticks(ride: Ride, now: int) -> int:
	if ride.opened_tick < 0:
		return -1
	return now - ride.opened_tick


static func _fact(ride: Ride, rule: String, now: int) -> bool:
	match rule:
		"flat_open_1":
			return not ride.is_tracked() and _open_ticks(ride, now) >= SimClock.TICKS_PER_MONTH
		"tracked_tested":
			return _tested(ride)
		"tracked_open_3":
			return ride.is_tracked() and _open_ticks(ride, now) >= 3 * SimClock.TICKS_PER_MONTH
		"age_24":
			return ride.age_months(now) >= RideStore.OVERHAUL_AGE
	return false


## The news for the month that is about to begin. Call it when the month closes
## (the clock is then on the last tick of the month). It names what shows from
## the next month on and did not before: the month features of that month, and
## a ride that reaches a fact in it. Nothing is saved: a park opened long after
## gets no lines because nothing newly shows, and a feature that shows from the
## start is not announced.
static func news_at_month_end(park: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if park == null or shows_all(park):
		return out
	out.append_array(news_lines(park, month_number(park) + 1))
	var next: int = park.clock.tick + 1
	for ride_id: int in park.rides.ids:
		var ride: Ride = park.rides.ride(ride_id)
		if ride == null:
			continue
		for id: String in ["extras", "overhaul"]:
			if shows_at(park, id, ride, next) and not shows_at(park, id, ride, next - SimClock.TICKS_PER_MONTH):
				out.append(str(FEATURES[id]["news"]) % ride.name)
	return out
