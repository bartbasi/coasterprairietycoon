# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSpeeds
extends RefCounted
## The lift, launch and drive speeds a player can set: their names, the speed in
## plain units and a line on what each one does. The window shows them in the
## Extras tray while building and in the ride panel (UX 4.14).

const NAMES: Dictionary = {"lift": "Lift speed", "launch": "Launch speed", "drive": "Vehicle speed"}


## "Lift speed", "Launch speed", or for a ride carried by water "Current".
static func name_of(which: String, def: RideDef) -> String:
	if which == "drive" and def != null and str(def.track.get("drive", "")) == "current":
		return "Current speed"
	return str(NAMES.get(which, which.capitalize()))


## 255 tenths as "25.5 m/s, 92 km/h".
static func text(tenths: int) -> String:
	var ms: float = float(tenths) / 10.0
	return "%s m/s, %d km/h" % [("%d" % roundi(ms)) if is_equal_approx(ms, roundf(ms)) else ("%.1f" % ms), roundi(ms * 3.6)]


## One line on what the speed does.
static func effect(which: String, def: RideDef) -> String:
	match which:
		"lift":
			return "How fast the chain pulls the train up. Faster means less waiting on the hill."
		"launch":
			return "How fast the launch fires the train. Faster gives more speed all the way round, so more thrill and stronger forces."
		"drive":
			if def != null and str(def.track.get("drive", "")) == "current":
				return "How fast the water carries the boats. Faster means shorter trips and more splash."
			return "How fast the vehicles drive. Faster means more laps for guests and a livelier ride."
	return ""


## The step of a stepper in tenths: about twelve steps over the range, in
## whole halves of a meter per second at least.
static func step_of(low: int, high: int) -> int:
	var raw: float = float(high - low) / 12.0
	return maxi(5, roundi(raw / 5.0) * 5)
