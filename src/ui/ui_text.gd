# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiText
extends RefCounted
## Plain words for codes the simulation gives out. The simulation never builds
## text (UX 4.9); the screens do.

## Under the state of a crashed ride (DESIGN 9.12). No injuries are shown or
## mentioned.
const CRASH_NOTE: String = "A train crashed. The riders were checked by first aid staff and sent home. Clear the ride to put new trains on."

const PROBLEMS: Dictionary[String, String] = {
	"not_food_or_drink": "Only a food or drink stall can be today's special.",
	"already_special": "This stall is already today's special.",
	"no_special": "There is no special to end.",
	"changed_today": "The special can change only once a day. Try again tomorrow.",
	"one_tilt": "This ride has a trapdoor already. A ride can have only one.",
	"tilt_train_long": "The longest train of this ride is too long to stand on the trapdoor. Use a ride type with shorter trains.",
	"already_open": "It is already open.",
	"full": "This edge is already built as high as it goes.",
	"holds_up": "Something is built on top of this. Take the top piece down first.",
	"no_support": "This piece needs another one under it. Build the lower piece first.",
	"wall": "A wall is in the way. Take the wall down first.",
	"broken": "It is broken. A mechanic has to fix it first.",
	"not_complete": "The track is not finished yet.",
	"track_gap": "There is a gap in the track. Close it in the builder.",
	"testing": "It is being tested.",
	"crashed": "It crashed. Clear it for new trains, then test it again.",
	"not_crashed": "It has not crashed.",
	"needs_test": "It needs a test run first.",
	"no_entrance": "Place its entrance first.",
	"no_exit": "Place its exit first.",
	"entrance_not_connected": "Guests can't get in: no queue joins the entrance to a path.",
	"exit_not_connected": "Guests can't get out: the exit is not joined to a path.",
	"exit_cut_off": "Guests can't get out: the exit path does not lead to the park gate.",
	"path_cut_off": "Guests can't reach it: its path doesn't lead to the park gate.",
	"no_cash": "Not enough cash.",
	"demolishing": "It is waiting to be demolished.",
	"gone": "It cannot be brought back.",
	"no_shore": "A dock goes on the shore, facing the water.",
	"shore_high": "The shore is too high above the water for a dock.",
	"water_small": "The water is too small for boats.",
	"water_blocked": "Something is in the water in front of the dock.",
	"money_off": "Money is switched off in this park.",
	"no_loans": "This park has no loans.",
	"loan_limit": "That is over what you may owe.",
	"over_loan": "You owe less than that.",
	"too_many": "You have the most staff the park allows.",
	"not_available": "Not available yet.",
	"bad_value": "That value is not allowed.",
	"unknown_id": "That is gone.",
	"max_level": "Already fully trained.",
	"training": "Away for training.",
	"wrong_kind": "That is for another kind of staff.",
	"blocked": "Something is in the way.",
	"not_owned": "That is not your land.",
	"price_fixed": "That price is set by how this park charges.",
	"has_counter": "This stall already has its second counter.",
	"not_counter": "This one cannot take a second counter.",
	"not_paintable": "This has no parts to paint.",
}

## Breakdown ids B1 to B8 (DESIGN 9.10) in plain words.
const BREAKDOWNS: Dictionary[String, String] = {
	"B1": "A restraint is stuck.",
	"B2": "The station gates are jammed.",
	"B3": "The train has a fault.",
	"B4": "The lift chain slipped.",
	"B5": "The launch failed.",
	"B6": "The power is out.",
	"B7": "The brakes failed.",
	"B8": "The water pump failed.",
}

## What ToolText says for a code it does not know.
const GENERIC_REFUSAL: String = "Can't do that here."

## The scenery themes by id (DESIGN 18.6).
const THEME_NAMES: Dictionary[String, String] = {
	"fairground": "Classic fairground", "western": "Western mining town", "pirate": "Pirate cove",
	"space": "Space port", "jungle": "Jungle ruins", "castle": "Medieval castle",
	"spooky": "Spooky hollow", "candy": "Candy land",
}


static func theme_name(id: String) -> String:
	return THEME_NAMES.get(id, id.capitalize())


## A breakdown id as a sentence. Never the id itself.
static func breakdown_word(id: String) -> String:
	return BREAKDOWNS.get(id, "Something broke.")


## True when a mechanic is on staff.
static func has_mechanic(park: Park) -> bool:
	if park == null or park.staff == null:
		return false
	for id: int in park.staff.ids:
		var member: StaffMember = park.staff.member(id)
		if member != null and member.kind == "mechanic":
			return true
	return false


## Words for an error code. Unknown codes read as their own words.
## One line of the ride panel's list of what keeps guests away. A transport
## ride names the station.
## The reason for an exit path that only touches the queue (the path past it
## looks joined, but a walker never goes through a line).
const QUEUE_ONLY: String = "This path only touches the queue. Guests can't walk through a line."


static func link_line(code: String, station: int, stations: int) -> String:
	var text: String = problem(code)
	if stations > 1:
		return "Station %d: %s" % [station + 1, text]
	return text


static func problem(code: String) -> String:
	if PROBLEMS.has(code):
		return PROBLEMS[code]
	return code.replace("_", " ").capitalize() + "."


## Words for a refused command result.
static func result(park: Park, outcome: CommandResult) -> String:
	if outcome.ok:
		return ""
	var text: String = ToolText.reason(park, outcome)
	# ToolText answers with a generic line for a code it does not know. Prefer our own sentence.
	if (text.is_empty() or text == GENERIC_REFUSAL) and PROBLEMS.has(outcome.error):
		return PROBLEMS[outcome.error]
	return text if not text.is_empty() else problem(outcome.error)


static func state_word(state: int) -> String:
	match state:
		Ride.State.BUILDING:
			return "Building"
		Ride.State.CLOSED:
			return "Closed"
		Ride.State.TESTING:
			return "Testing"
		Ride.State.OPEN:
			return "Open"
		Ride.State.BROKEN:
			return "Broken"
		Ride.State.CRASHED:
			return "Crashed"
	return ""


static func state_icon(state: int) -> StringName:
	match state:
		Ride.State.OPEN:
			return &"check"
		Ride.State.CLOSED:
			return &"no"
		Ride.State.TESTING:
			return &"test"
		Ride.State.BUILDING:
			return &"build"
	return &"warn"


## Needs bars: "Fine", "Wants" or "Urgent". Needs are 0 to 1,000,000; energy
## runs the other way (DESIGN 7.5).
static func need_word(need: String, value: int) -> String:
	var wants: int
	var urgent: int
	match need:
		"hunger", "thirst":
			wants = 500000
			urgent = 700000
		"restroom", "nausea":
			wants = 600000
			urgent = 750000
		_:
			if value <= 150000:
				return "Urgent"
			return "Wants" if value <= 300000 else "Fine"
	if value >= urgent:
		return "Urgent"
	return "Wants" if value >= wants else "Fine"


## Time since a tick, "2 min ago".
static func ago(clock: SimClock, tick: int) -> String:
	var seconds: int = maxi(0, clock.tick - tick) / SimClock.TICKS_PER_SECOND
	if seconds < 60:
		return "just now"
	return "%d min ago" % (seconds / 60)


# Goal progress ------------------------------------------------------------------

## One part of a goal or milestone (Objectives) in words: "120 of 300
## guests", "Rating 420 of 600", "$800 of $2,500".
static func goal_part(p: Dictionary) -> String:
	var now: int = int(p.get("now", 0))
	var target: int = int(p.get("target", 0))
	match str(p.get("unit", "")):
		"guests":
			return "%s of %s guests" % [UiKit.number(now), UiKit.number(target)]
		"rating":
			return "Rating %d of %d" % [now, target]
		"money":
			return "%s of %s" % [UiKit.money_whole(now), UiKit.money_whole(target)]
		"months":
			return "%d of %d months" % [now, target]
		"tiles":
			return "%s of %s tiles" % [UiKit.number(now), UiKit.number(target)]
		"intensity":
			return "Top intensity %s, %s at most" % [UiKit.rating(now), UiKit.rating(target)]
		"dirt":
			return "Litter %d.%03d a tile, under %d.%03d" % [now / 1000, now % 1000, target / 1000, target % 1000]
		"percent":
			return "%d%% lost, under %d%%" % [now, target]
	return "%s of %s" % [UiKit.number(now), UiKit.number(target)]


## A coaster goal row in words: what is missing, or "Counts". reason is a code
## of Objectives.coaster_reason (or "same_type"). excitement is what the ride
## has and wanted what the goal asks for, both in hundredths.
static func coaster_reason_words(reason: String, excitement: int, wanted: int) -> String:
	match reason:
		"":
			return "Counts"
		"needs_test":
			return "Needs a test run"
		"not_open":
			return "Not open yet"
		"too_dull":
			return "Excitement %.1f, needs %.1f" % [excitement / 100.0, wanted / 100.0]
		"too_short":
			return "Too short"
		"same_type":
			return "You already have one of this type"
	return "Does not count"


## The coaster goal (kind "coasters") of a scenario, in its objective or one of
## its parts, or an empty dictionary.
static func coaster_goal_of(def: ScenarioDef) -> Dictionary:
	if def == null:
		return {}
	var list: Array = [def.objective]
	var parts: Variant = def.objective.get("parts", [])
	if parts is Array:
		list.append_array(parts as Array)
	for entry: Variant in list:
		if not (entry is Dictionary):
			continue
		var item: Dictionary = entry
		if str(item.get("kind", "")) == "coasters":
			return item
	return {}


## The excitement a coaster needs for the park's goal, in hundredths, 0 when the
## park has no unfinished coaster goal (an objective, a part or a milestone).
static func goal_excitement(park: Park) -> int:
	return GoalStep.excitement_wanted(park)


## What a ready made coaster must also fit to count for the park's coaster goal, besides
## its excitement: see GoalStep.goal_fit.
static func goal_fit(park: Park) -> Dictionary:
	return GoalStep.goal_fit(park)


## Whether a design is long enough and of a type that does not count yet: see
## GoalStep.design_fits.
static func design_fits_goal(fit: Dictionary, design: TrackDesign) -> bool:
	return GoalStep.design_fits(fit, design)


## True when the park's only goal is the coaster goal, with no parts.
static func coaster_goal_alone(def: ScenarioDef) -> bool:
	return not coaster_goal_of(def).is_empty() and (def.objective.get("parts", []) as Array).is_empty()


## The goal chip of the HUD: the tracker's line, and for a coaster goal alone
## how many types count ("2 of 3 types") until it is done.
static func goal_chip_line(park: Park, goal: Dictionary) -> String:
	if coaster_goal_alone(park.scenario.def) and int(goal.get("progress", 0)) < 1000:
		var coasters: Dictionary = coaster_goal_of(park.scenario.def)
		var line: String = coaster_goal_line(park, coasters, false)
		# The number a coaster needs is on the chip, so nobody guesses at it.
		if int(coasters.get("excitement", 0)) > 0:
			line += " at excitement %s" % UiKit.rating(int(coasters["excitement"]))
		return line
	return goal_line(goal)


## What counts so far for a coaster goal: "2 of 3 types: Wild Mouse, Mine
## Train" with different, "2 of 3 coasters: Red Streak, Gale" without. names
## false gives only "2 of 3 types". Reads through Objectives.coaster_rows. Pure.
static func coaster_goal_line(park: Park, goal: Dictionary, names: bool = true) -> String:
	var different: bool = bool(goal.get("different", false))
	var rows: Array[Dictionary] = Objectives.coaster_rows(park, int(goal.get("excitement", 0)), int(goal.get("length", 0)), different)
	var found: PackedStringArray = PackedStringArray()
	for row: Dictionary in rows:
		if not bool(row["counts"]):
			continue
		var ride: Ride = park.rides.ride(int(row["ride"]))
		if ride == null:
			continue
		found.append(ride.def.name if different and ride.def != null else str(row["name"]))
	var line: String = "%d of %d %s" % [found.size(), int(goal.get("target", 1)), "types" if different else "coasters"]
	if names and not found.is_empty():
		line += ": " + ", ".join(found)
	return line


## One line for a coaster's panel: whether it counts for the park's coaster goal
## and, when it does not, why with the numbers. Empty when the park has no coaster
## goal, the ride is no coaster, or the goal is done. Pure.
static func coaster_goal_note(park: Park, ride: Ride) -> String:
	if park == null or ride == null or park.scenario == null or park.scenario.def == null:
		return ""
	var goal: Dictionary = coaster_goal_of(park.scenario.def)
	if goal.is_empty() or int(park.scenario.objective(park).get("progress", 0)) >= 1000:
		return ""
	var rows: Array[Dictionary] = Objectives.coaster_rows(park, int(goal.get("excitement", 0)), int(goal.get("length", 0)), bool(goal.get("different", false)))
	for row: Dictionary in rows:
		if int(row["ride"]) != ride.id:
			continue
		if bool(row["counts"]):
			return "Counts for the goal."
		# A coaster just tested is not open yet, but its excitement is known:
		# say how it stands against the goal first.
		if ride.excitement >= 0 and ride.excitement < int(goal.get("excitement", 0)) and ["needs_test", "not_open"].has(str(row["reason"])):
			return "Excitement %.1f, the goal needs %.1f." % [ride.excitement / 100.0, int(goal.get("excitement", 0)) / 100.0]
		return "Does not count for the goal yet. %s." % coaster_row_words(park, row, rows, goal)
	return ""


## Why a coaster row of Objectives.coaster_rows counts or not, with the
## numbers: "Excitement 3.8, needs 4.0", "Too short: 320 m, needs 500 m",
## "Same type as Wild Mouse 1". rows is the whole list, to find the twin. Pure.
static func coaster_row_words(park: Park, row: Dictionary, rows: Array[Dictionary], goal: Dictionary) -> String:
	var reason: String = str(row["reason"])
	var ride: Ride = park.rides.ride(int(row["ride"]))
	var wanted: int = int(goal.get("excitement", 0))
	match reason:
		"too_short":
			var have: float = 0.0
			if ride != null and ride.track != null and ride.track.measurements != null:
				have = ride.track.measurements.length
			return "Too short: %d m, needs %d m" % [roundi(have), int(goal.get("length", 0))]
		"same_type":
			if ride != null:
				for other: Dictionary in rows:
					var twin: Ride = park.rides.ride(int(other["ride"]))
					if bool(other["counts"]) and twin != null and twin.def != null and twin.def == ride.def:
						return "Same type as %s" % str(other["name"])
	return coaster_reason_words(reason, ride.excitement if ride != null else 0, wanted)


## The goal tracker's line: the part furthest from done, or "Done" once won.
static func goal_line(o: Dictionary) -> String:
	var parts: Array = o.get("parts", [])
	if parts.is_empty():
		return goal_part(o)
	if int(o.get("progress", 0)) >= 1000:
		return goal_part(parts[0])
	var weakest: Dictionary = parts[0]
	for entry: Variant in parts:
		var p: Dictionary = entry
		if Objectives.part_progress(p) < Objectives.part_progress(weakest):
			weakest = p
	return goal_part(weakest)
