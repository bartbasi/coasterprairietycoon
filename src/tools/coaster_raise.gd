# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name CoasterRaise
extends RefCounted
## What would raise a coaster's excitement, worked out from its own test
## measurements and the rating rules (TrackRatings.compute), and only with what
## its ride type can have. Each idea is a change to the measurements of the
## ride, rated again: the gain is what the rules give, not a fixed tip. Pure.

## A taller drop, in meters, one more loop, drops and laps are tried in these
## sizes.
const DROP_STEP: float = 10.0
const GRAVITY: float = 9.81
const MIN_GAIN: int = 5
## Every excitement term at its cap (TrackRatings: 2 + 1 + 1.5 + 1.2 + 2 + 1.6 + 1 + 0.6 + 0.5
## + 0.5) and the most scenery can add, in excitement units. No ride of a type can
## rate above type_bound(), whatever its track.
const TERMS_MAX: float = 11.9
const BONUS_MAX: float = 3.0
const BACKWARDS_E: float = 0.3
## The forces riders take well (TrackRatings x), and the air time that earns all of e5.
const G_HI_LIMIT: float = 4.5
const G_LO_LIMIT: float = -1.0
const G_LAT_LIMIT: float = 1.4
const AIR_FULL: float = 4.0
const INVERSIONS: PackedStringArray = ["vertical_loop", "corkscrew", "inline_roll", "half_loop"]


## The most excitement any track of this ride type can ever reach, in hundredths,
## rounded up: every term at its cap, the type's own factor and offset, the most
## the scenery can add. Only a bound: no real ride gets near it. A line may say
## "cannot reach" only when this is under the goal. Pure.
static func type_bound(def: RideDef) -> int:
	if def == null:
		return 0
	var c: Dictionary = def.track
	var a_e: float = float(c.get("a_e", 1.0)) if (c.get("a_e") is float or c.get("a_e") is int) else 1.0
	var b_e: float = float(c.get("b_e", 0.0)) if (c.get("b_e") is float or c.get("b_e") is int) else 0.0
	if c.get("backwards", false) == true:
		b_e += BACKWARDS_E
	return mini(1000, ceili((maxf(TERMS_MAX * a_e, 0.0) + b_e + BONUS_MAX) * 100.0))


## {"now": excitement in hundredths, "best": the most all the ideas give
## together, "ideas": [{"text": String, "gain": hundredths}, ...] best first}.
## Empty when the ride has no test lap measured yet.
static func for_ride(park: Park, ride: Ride) -> Dictionary:
	if ride == null or ride.def == null or ride.track == null or ride.track.measurements == null or ride.excitement < 0:
		return {}
	var m: RideMeasurements = ride.track.measurements
	var consts: Dictionary = ride.def.track
	var bonus: float = float(ride.bonus) / 100.0
	var base: int = int(TrackRatings.compute(m, consts, bonus)["excitement"])
	var now: int = ride.excitement
	var fams: Array = consts.get("families", []) if consts.get("families") is Array else []
	var ideas: Array[Dictionary] = []
	var all: RideMeasurements = m.copy()
	# Forces over the limits cut the whole of excitement (TrackRatings f_force): easing
	# them to the limits brings it back. This one is the rules' own arithmetic.
	if m.g_vertical_max > G_HI_LIMIT or m.g_vertical_min < G_LO_LIMIT or m.g_lateral > G_LAT_LIMIT:
		var eased: RideMeasurements = m.copy()
		_ease(eased)
		_ease(all)
		var gain: int = int(TrackRatings.compute(eased, consts, bonus)["excitement"]) - base
		if gain >= MIN_GAIN:
			ideas.append({"text": "Softer turns and drop bottoms", "gain": gain, "sized": true})
	# The ceiling: every idea used as far as the type and its height allow.
	var room: float = float(consts.get("max_height", 60.0)) - ride.track.max_height()
	if fams.has("gentle_slope") or fams.has("steep_slope") or fams.has("long_slope"):
		if m.airtime < AIR_FULL:
			var aired: RideMeasurements = m.copy()
			aired.airtime = AIR_FULL
			all.airtime = AIR_FULL
			_idea(ideas, "Hills that lift riders from their seats", base, aired, consts, bonus)
	var tall: bool = fams.has("steep_slope") or fams.has("steep_drop") or fams.has("vertical_slope") or fams.has("long_slope") or fams.has("gentle_slope")
	if tall and room >= 3.0:
		var d: float = minf(DROP_STEP, room)
		_drop(all, room)
		var tried: RideMeasurements = m.copy()
		_drop(tried, d)
		_idea(ideas, "A taller drop", base, tried, consts, bonus)
	var loops: bool = false
	for family: String in INVERSIONS:
		loops = loops or fams.has(family)
	if loops:
		var tried_loop: RideMeasurements = m.copy()
		_loop(tried_loop)
		for i: int in 3:
			_loop(all)
		_idea(ideas, "One more loop" if fams.has("vertical_loop") else "One more inversion", base, tried_loop, consts, bonus)
	if fams.has("gentle_slope") or fams.has("steep_slope") or fams.has("steep_drop"):
		var tried_drops: RideMeasurements = m.copy()
		_drops(tried_drops)
		for i: int in 4:
			_drops(all)
		_idea(ideas, "Two more drops", base, tried_drops, consts, bonus)
	if TrackArea.speed_limits(ride.def, "launch").y > 0 or TrackArea.speed_limits(ride.def, "drive").y > 0:
		var tried_fast: RideMeasurements = m.copy()
		_faster(tried_fast)
		_faster(all)
		_faster(all)
		_idea(ideas, "A faster train" if TrackArea.speed_limits(ride.def, "launch").y <= 0 else "A faster launch", base, tried_fast, consts, bonus)
	var tried_long: RideMeasurements = m.copy()
	_longer(tried_long)
	for i: int in 3:
		_longer(all)
	_idea(ideas, "A longer track", base, tried_long, consts, bonus)
	ideas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["gain"]) > int(b["gain"]))
	var best: int = now + int(TrackRatings.compute(all, consts, bonus)["excitement"]) - base
	return {"now": now, "best": maxi(best, now), "ideas": ideas}


## The ideas as the ride page says them: "To get to 4.0, try: a taller drop, one more loop." or, when all together fall short, that it is hard to reach.
## Empty when nothing is known or the ride counts already.
static func words(park: Park, ride: Ride, wanted: int) -> String:
	var got: Dictionary = for_ride(park, ride)
	if got.is_empty() or int(got["now"]) >= wanted:
		return ""
	# The sizes are not promised: the rules rate every piece of a track together, so the
	# real gain of a change is often bigger than a part by part count says. The ideas
	# are the changes the measured rides gain from, the biggest first.
	var parts: PackedStringArray = PackedStringArray()
	for idea: Dictionary in got["ideas"]:
		parts.append(str(idea["text"]).to_lower() + (" (about +%.1f)" % (float(idea["gain"]) / 100.0) if bool(idea.get("sized", false)) else ""))
		if parts.size() == 3:
			break
	if type_bound(ride.def) < wanted:
		return "This type cannot reach %.1f." % (float(wanted) / 100.0) + (" The ready made ones that count are in the list." if any_design_counts(park, wanted) else "")
	if int(got["best"]) < wanted:
		return "Hard to reach %.1f with this type." % (float(wanted) / 100.0) + (" The ready made ones that do are in the list." if any_design_counts(park, wanted) else "")
	if parts.is_empty():
		return ""
	return "To get to %.1f, try: %s." % [float(wanted) / 100.0, ", ".join(parts)]


## True when the rules say this ride's type cannot reach the excitement wanted.
## This is the only time a line may say "cannot".
static func cannot_reach(park: Park, ride: Ride, wanted: int) -> bool:
	return ride != null and ride.def != null and type_bound(ride.def) < wanted


## True when the ideas of this ride, all used as far as they go, still fall short:
## "hard", never "cannot".
static func hard_to_reach(park: Park, ride: Ride, wanted: int) -> bool:
	var got: Dictionary = for_ride(park, ride)
	return not got.is_empty() and int(got["best"]) < wanted


## True when a ready made design of the park rated wanted or more in its test.
static func any_design_counts(park: Park, wanted: int) -> bool:
	for id: String in park.defs.design_ids():
		var d: TrackDesign = park.defs.designs[id]
		if d != null and d.excitement >= wanted and GoalStep.design_counts(park, d):
			return true
	return false


static func _idea(out: Array[Dictionary], text: String, now: int, tried: RideMeasurements, consts: Dictionary, bonus: float) -> void:
	var gain: int = int(TrackRatings.compute(tried, consts, bonus)["excitement"]) - now
	if gain >= MIN_GAIN:
		out.append({"text": text, "gain": gain})


## A taller drop: the train leaves it faster by the fall (v squared adds 2 g h).
static func _drop(m: RideMeasurements, d: float) -> void:
	m.biggest_drop += d
	m.max_height += d
	m.top_speed = sqrt(m.top_speed * m.top_speed + 2.0 * GRAVITY * d)
	m.average_speed *= 1.04
	m.drops += 1
	m.length += 2.0 * d
	m.lap_time += 2.0


static func _ease(m: RideMeasurements) -> void:
	m.g_vertical_max = minf(m.g_vertical_max, G_HI_LIMIT)
	m.g_vertical_min = maxf(m.g_vertical_min, G_LO_LIMIT)
	m.g_lateral = minf(m.g_lateral, G_LAT_LIMIT)


static func _loop(m: RideMeasurements) -> void:
	m.inversions += 1
	m.length += 40.0
	m.lap_time += 3.0


static func _drops(m: RideMeasurements) -> void:
	m.drops += 2
	m.length += 60.0
	m.lap_time += 8.0


static func _faster(m: RideMeasurements) -> void:
	m.top_speed *= 1.15
	m.average_speed *= 1.1
	m.lap_time /= 1.05


static func _longer(m: RideMeasurements) -> void:
	m.length += 150.0
	m.lap_time += 20.0
