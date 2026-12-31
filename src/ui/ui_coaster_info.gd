# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiCoasterInfo
extends RefCounted
## What the pick a coaster screen says about each type: the group it sits in,
## one line of character, the typical ratings in words (ROSTER 2.2), the price
## per meter and the height limit. Reads definitions only.

## Groups, in the order they are shown. The first holds the good first choices.
const GROUPS: PackedStringArray = ["Good first coasters", "Family and fun", "Loops and twists", "Giants"]
const GROUP_NOTES: PackedStringArray = [
	"Easy to build, and guests like them.",
	"Gentler or quirky. Short, lively rides.",
	"Upside down and sideways. More to learn.",
	"Tall, fast and costly. Build these last.",
]

## Types the menu does not offer yet. None now.
const HIDDEN: PackedStringArray = []

## id: [group, line, E low, E high, I low, I high, N low, N high] (ratings x 10).
const TABLE: Dictionary = {
	"junior_coaster": [0, "Gentle hills for small riders. A safe first coaster.", 30, 42, 25, 38, 10, 18],
	"mine_train": [0, "A rattling train through rocky turns. Easy to build.", 40, 55, 35, 50, 18, 28],
	"wooden_coaster": [0, "Long hills, loud and rough, that lift riders out of their seats.", 50, 70, 50, 70, 25, 35],
	"looping_coaster": [0, "Fast and smooth, with a big vertical loop.", 50, 65, 55, 70, 30, 45],
	"water_coaster": [1, "A coaster in boats that splashes through water.", 45, 58, 35, 50, 20, 30],
	"bobsled_coaster": [1, "Cars slide down a channel and lean through every turn.", 40, 55, 40, 55, 25, 35],
	"wild_mouse": [1, "Small cars whip round tight hairpins. Short and lively.", 45, 55, 45, 60, 30, 40],
	"spinning_coaster": [1, "Round cars that spin as they go. Fun, and a bit dizzy.", 45, 58, 40, 55, 45, 60],
	"suspended_coaster": [1, "Cars hang from the rail and swing out in the turns.", 50, 65, 45, 60, 30, 40],
	"corkscrew_coaster": [2, "Steel sit-down rides that twist through corkscrews.", 50, 65, 55, 70, 32, 48],
	"standup_coaster": [2, "Riders stand through loops and rolls. Intense.", 55, 70, 65, 80, 40, 55],
	"inverted_coaster": [2, "Hang under the rail through loops and rolls.", 60, 75, 60, 75, 35, 50],
	"flying_coaster": [2, "Lie face down and fly through rolls and turns.", 65, 80, 65, 80, 40, 55],
	"outrider_coaster": [2, "Seats on both sides of the rail, with nothing above or below.", 65, 80, 60, 75, 35, 50],
	"hyper_coaster": [3, "Tall and fast, with hills that lift riders out of their seats. Never upside down.", 70, 85, 60, 75, 30, 40],
	"hybrid_coaster": [3, "Steel on timber: steep and twisting, with rolls.", 70, 85, 65, 80, 35, 45],
	"vertical_drop_coaster": [3, "Wide cars hang over a vertical drop. A short, thrilling ride.", 65, 80, 65, 80, 30, 45],
	"bamboo_rapids": [1, "Rafts glide down a water slide with small drops.", 40, 55, 30, 45, 18, 28],
	"dragon_family": [0, "A friendly dragon train on gentle hills. Good for families.", 30, 45, 25, 38, 10, 20],
	"sidecar_coaster": [2, "Motorbikes with sidecars fire off low launches and twist round.", 55, 70, 55, 70, 35, 48],
	"soapbox_derby": [1, "Home made carts race down a wide wooden road with wild bends.", 45, 60, 45, 60, 25, 38],
	"steeple_chase": [1, "Four horses gallop side by side over hedges.", 40, 55, 35, 50, 15, 28],
	"swing_boats": [1, "Longboats hang under the rail and rock in the bends.", 45, 60, 40, 55, 30, 42],
	"toboggan_run": [0, "Single sleds glide down a low steel channel and brake in the bends.", 35, 50, 30, 45, 15, 25],
	"treetop_cycles": [0, "Two riders pedal a flying cycle along a slim rail above the trees.", 30, 45, 15, 28, 8, 18],
	"floorless_coaster": [2, "No floor under the feet. Big sweeping loops and rolls.", 65, 80, 65, 80, 40, 55],
	"blade_coaster": [2, "One narrow rail, riders in single file. Very quick changes.", 60, 75, 65, 80, 35, 50],
	"superbike_coaster": [2, "Riders lean forward on race bikes. A strong launch, low and fast.", 60, 75, 70, 85, 35, 50],
	"pipeline_coaster": [2, "Cars run between two rails as if in a pipe. Slow, heavy rolls.", 55, 70, 55, 70, 40, 55],
	"twin_spike": [2, "Launched up one spike and back up another. Never a full lap.", 60, 75, 70, 85, 35, 50],
	"trapdoor_coaster": [3, "The track tips from flat to straight down and drops the train.", 65, 80, 70, 85, 35, 50],
	"somersault_coaster": [2, "Seats beside the rail turn head over heels on their own.", 60, 75, 70, 85, 50, 65],
	"storm_launch": [3, "Several launches on one lap: up, back and over.", 70, 85, 70, 85, 35, 50],
	"backwards_coaster": [2, "The seats face backwards, so every drop is a surprise.", 55, 70, 60, 75, 35, 50],
	"giga_coaster": [3, "Up to 95 m high, with long, fast hills.", 75, 90, 65, 80, 30, 40],
	"super_hybrid": [3, "Steel on timber, up to 75 m, with overbanked and outward turns.", 75, 90, 70, 85, 35, 45],
	"cloud_coaster": [3, "The tallest and fastest ride there is. Up to 130 m, one launch, one huge hill.", 80, 95, 75, 90, 35, 50],
	"launched_coaster": [3, "Fired out of a launch section. May climb straight up a tower.", 70, 85, 70, 85, 35, 50],
}


static func hidden(id: String) -> bool:
	return HIDDEN.has(id)


## How wild a coaster is, for the Calm, Medium and Wild filter and the mark on
## its card: from the middle of its usual intensity. A type with no row keeps
## the heat the catalog gave it.
static func heat_of(id: String, fallback: String) -> String:
	var row: Variant = TABLE.get(id)
	if not (row is Array):
		return fallback
	var mid: int = roundi((float((row as Array)[4]) + float((row as Array)[5])) * 5.0)
	return "Calm" if mid < 400 else ("Medium" if mid < 650 else "Wild")


static func group_of(id: String) -> int:
	var row: Variant = TABLE.get(id)
	return int((row as Array)[0]) if row is Array else GROUPS.size()


static func line_of(id: String, blurb: String) -> String:
	var row: Variant = TABLE.get(id)
	return str((row as Array)[1]) if row is Array else blurb


## "Excitement high, intensity medium, nausea low." from the middle of the
## typical range. "" when the type has no table row.
static func ratings_text(id: String) -> String:
	var row: Variant = TABLE.get(id)
	if not (row is Array):
		return ""
	var r: Array = row
	var parts: PackedStringArray = PackedStringArray()
	var names: PackedStringArray = ["excitement", "intensity", "nausea"]
	for i: int in 3:
		var mid: int = roundi((float(r[2 + i * 2]) + float(r[3 + i * 2])) * 5.0)
		parts.append("%s %s" % [names[i], UiKit.rating_word(mid).to_lower()])
	return "Usually %s." % ", ".join(parts)


## "$10.50 a meter. Up to 48 m high."
static func facts_text(def: RideDef) -> String:
	var per_unit: int = int(def.track.get("track_price", 0))
	var height: int = int(def.track.get("max_height", 0))
	var parts: PackedStringArray = PackedStringArray()
	if per_unit > 0:
		parts.append("%s a meter" % UiKit.price(roundi(float(per_unit) / 4.0)))
	if height > 0:
		parts.append("Up to %d m high" % height)
	return ". ".join(parts) + ("." if not parts.is_empty() else "")


## What the locked card says: what unlocks the type, in words.
static func unlock_text(park: Park, id: String) -> String:
	if park == null or park.research == null:
		return "Needs research."
	if park.research.current(park) == id:
		var progress: Dictionary = park.research.progress(park)
		return "Researching now: %d%% done." % int(progress.get("percent", 0))
	var rest: Array[Dictionary] = park.research.remaining(park)
	for i: int in rest.size():
		if str(rest[i]["id"]) == id:
			return "Needs research. It is number %d of %d to research. Open the Research page to fund it." % [i + 1, rest.size()]
	return "Needs research. Open the Research page."
