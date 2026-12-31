# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRideAdvice
extends RefCounted
## The advice on the result card, worked out from what the ride type can really
## have: its track families, its speeds and its laps. A sentence names only
## things this type offers. Reads definitions only.

const INVERSIONS: PackedStringArray = ["vertical_loop", "corkscrew", "inline_roll", "half_loop"]


static func families(def: RideDef) -> Array:
	var list: Variant = def.track.get("families") if def != null else null
	return list as Array if list is Array else []


## A calm scenic ride: the monorail, the railway and the chairlift (DESIGN 9.5).
static func is_scenic(def: RideDef) -> bool:
	return def != null and (def.mode == "transport" or def.category == "transport")


## Room left to the type's height limit, in meters, for a ride built so far.
## Large when there is no ride to look at.
static func room(def: RideDef, ride: Ride) -> float:
	if def == null or ride == null or ride.track == null:
		return 1000.0
	return float(def.track.get("max_height", 1000.0)) - ride.track.max_height()


## The families of the pieces a ride has, and "launch" when a piece launches.
static func built(ride: Ride) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if ride == null or ride.track == null:
		return out
	for seg: TrackSegment in ride.track.segments:
		var piece: TrackPiece = TrackCatalog.piece(seg.piece)
		if piece != null and not out.has(piece.family):
			out.append(piece.family)
		if seg.flags & TrackSegment.FLAG_LAUNCH != 0 and not out.has("launch"):
			out.append("launch")
	return out


## What would make the ride livelier, in words, from what the type can have and
## what the ride does not have yet. At most `limit` ideas, the best first.
static func ideas(def: RideDef, limit: int = 3, ride: Ride = null) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if def == null:
		return PackedStringArray(["a taller drop", "a loop", "more speed"]).slice(0, limit)
	var f: Array = families(def)
	var have: PackedStringArray = built(ride)
	var tall: bool = f.has("steep_slope") or f.has("steep_drop") or f.has("vertical_slope") or f.has("long_slope")
	# A taller drop only while there is room under the height limit.
	var space: bool = room(def, ride) >= 3.0
	if tall and space:
		out.append("a taller drop")
	elif not tall and f.has("gentle_slope") and float(def.track.get("max_height", 0)) >= 8.0 and space:
		out.append("a taller hill")
	if f.has("splash_pool") and not have.has("splash_pool"):
		out.append("a splash pool")
	var inverts: bool = false
	var inverted: bool = false
	for family: String in INVERSIONS:
		inverts = inverts or f.has(family)
		inverted = inverted or have.has(family)
	if f.has("vertical_loop") and not have.has("vertical_loop"):
		out.append("a loop")
	elif inverts and not inverted:
		out.append("an inversion")
	elif f.has("helix") and not have.has("helix") and not inverts:
		out.append("a helix")
	if TrackArea.speed_limits(def, "launch").y > 0:
		out.append("a faster launch" if have.has("launch") else "a launch")
	elif TrackArea.speed_limits(def, "drive").y > 0:
		out.append("a faster current" if str(def.track.get("drive", "")) == "current" else "a higher vehicle speed")
	if out.size() < limit and (f.has("curve_tight") or f.has("curve_small")):
		out.append("more curves")
	if out.size() < limit and def.duration_max >= 4:
		out.append("more laps")
	if out.is_empty():
		out.append("a longer track")
	return out.slice(0, limit)


## The first letter big, the rest as it is.
static func sentence(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)


## "a taller drop, a loop or more speed".
static func join_ideas(list: PackedStringArray) -> String:
	if list.size() <= 1:
		return list[0] if list.size() == 1 else ""
	return "%s or %s" % [", ".join(list.slice(0, list.size() - 1)), list[list.size() - 1]]


## How to calm a ride down, from what the type has: its own speed, brakes, and
## a splash pool where the ride has none yet.
static func calm(def: RideDef, ride: Ride = null) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var f: Array = families(def)
	if def == null:
		return "Slow the train with brakes, or ease the sharpest part."
	if TrackArea.speed_limits(def, "launch").y > 0:
		parts.append("lower the launch speed")
	if f.has("brakes") or f.has("block_brakes"):
		parts.append("slow the train with brakes")
	if TrackArea.speed_limits(def, "drive").y > 0:
		parts.append("lower the vehicle speed" if str(def.track.get("drive", "")) != "current" else "slow the current")
	if f.has("splash_pool") and not built(ride).has("splash_pool"):
		parts.append("add a splash pool")
	if parts.is_empty():
		parts.append("ease the sharpest part")
	return sentence(join_ideas(parts)) + "."


## What to do about sickness: fewer inversions only where the type has them.
static func settle(def: RideDef) -> String:
	var inverts: bool = false
	for family: String in INVERSIONS:
		inverts = inverts or families(def).has(family)
	if def == null or inverts:
		return "Use fewer upside down parts and gentler curves."
	return "Use gentler curves."


## The verdict for a calm scenic ride. Its ratings are not the point.
static func scenic(intensity: int, too_wild: int, def: RideDef) -> Dictionary:
	if intensity >= too_wild:
		return {"title": "Too rough for a calm ride", "text": "Guests expect a gentle trip. %s" % calm(def), "good": false}
	var more: PackedStringArray = PackedStringArray(["scenery next to the track", "a longer route"])
	# More stations only on a ride that loops: a chairlift has its two ends.
	if families(def).has("platform") and def.track.get("line", false) != true:
		more.append("another station")
	return {"title": "A calm ride with a view", "text": "Guests ride the whole way round. %s would make it better." % sentence(join_ideas(more)), "good": true}


## What to try after a failed lap. has_lift: the ride already has a lift piece.
static func failed(reason: String, def: RideDef, has_lift: bool) -> String:
	var f: Array = families(def)
	# With no type to ask, answer as for an ordinary coaster.
	var brakes: bool = def == null or f.has("brakes") or f.has("block_brakes")
	var lift_type: bool = def == null or f.has("chain_lift")
	var drive: bool = TrackArea.speed_limits(def, "drive").y > 0
	if reason.contains("too fast. Add brakes") or reason.contains("crashed"):
		if brakes:
			return "Add brakes before this part, or lower the first drop."
		return "Lower the first drop, or ease the part before it."
	if reason.contains("faster than this type allows"):
		if brakes:
			return "Slow the train with brakes before this piece, or lower the first drop."
		return "Lower the drop before this piece." if not drive else "Lower the drop before this piece, or lower the vehicle speed."
	if reason.contains("rolled back"):
		if lift_type:
			return "The hill was too steep or too high for the speed. Use a lift, a lower hill or a gentler climb."
		return "The hill was too steep or too high for the speed. Use a lower hill or a gentler climb."
	if reason.contains("stalled"):
		if lift_type and not has_lift:
			return "It ran out of speed. Add a lift, or lower the hills."
		if lift_type and has_lift:
			return "It ran out of speed after the lift. Raise the lift speed, or lower the hills after it."
		if drive:
			return "The vehicles ran out of speed on a climb. Use gentler climbs, or raise the vehicle speed."
		return "It ran out of speed. Use gentler climbs or lower hills."
	return "Fix the track and test again."


## The sentence for a warning line of TrackRatings, by what the type can do.
## "" for a line that does not apply to this type.
static func fix_for(line: String, def: RideDef, ride: Ride = null) -> String:
	if line.begins_with("Vertical forces too high"):
		return "Ease the bottom of the biggest drop with a longer curve."
	if line.begins_with("Negative g too strong"):
		return "Flatten the tops of the hills."
	if line.begins_with("Lateral forces too high"):
		var f: Array = families(def)
		if def != null and str(def.track.get("drive", "")) == "current":
			# Boats and rafts: the cure is speed taken off before the turn.
			if f.has("splash_pool") and not built(ride).has("splash_pool"):
				return "Let the boat run level for a bit before the turn, or add a splash pool."
			return "Let the boat run level for a bit before the turn, or lower the current."
		if def != null and TrackArea.speed_limits(def, "drive").y > 0 and not f.has("brakes"):
			return "Make the curves larger, or lower the vehicle speed."
		return "Lean the curves, make them larger, or brake before them."
	if line.begins_with("Ride is too short") or line.begins_with("Track is too short"):
		return "Add more track."
	if line.begins_with("Nothing much happens"):
		return "Try %s." % join_ideas(ideas(def, 3, ride))
	if line.begins_with("Too intense"):
		return calm(def, ride)
	if line.begins_with("Only daredevils"):
		return "Ease the sharpest part to suit more guests."
	if line.contains("feel sick"):
		return settle(def)
	return ""


## True for a line that costs excitement by its own formula (RATINGS 5): the
## forces and a short ride.
static func costs_excitement(line: String) -> bool:
	return line.begins_with("Vertical forces too high") or line.begins_with("Negative g too strong") or line.begins_with("Lateral forces too high") or line.begins_with("Ride is too short") or line.begins_with("Track is too short") or line.begins_with("Nothing much happens")


## The share of excitement a warning line costs, 0 to 100, read from the same
## formula the rating uses (TrackRatings terms). 0 when it costs nothing.
static func cost_percent(line: String, m: RideMeasurements, def: RideDef) -> int:
	if m == null or def == null:
		return 0
	var terms: Dictionary = TrackRatings.compute(m, def.track).get("terms", {})
	var factor: float = 1.0
	if line.begins_with("Vertical forces") or line.begins_with("Negative g") or line.begins_with("Lateral forces"):
		factor = float(terms.get("f_force", 1.0))
	elif line.contains("too short"):
		factor = float(terms.get("f_short", 1.0))
	elif line.begins_with("Nothing much"):
		factor = float(terms.get("f_dull", 1.0))
	return clampi(roundi((1.0 - factor) * 100.0), 0, 100)
