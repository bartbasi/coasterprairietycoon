# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideFamilies
extends RefCounted
## The sound family of a flat ride. A ride's file may name one with model_params "sound". Without it the table
## FOR_ID below gives the family of the eighty newer rides, and the older rides keep the lists in the director.
## A family is a motor loop (one stream) and, for two of them, a behaviour: "tower" climbs and then drops,
## "swing" swooshes with the swing, "launch" climbs and then lets a whoosh go.

## Family name to the loop it plays. "" is silent.
const STREAMS: Dictionary[String, String] = {
	"cups": "cups", "belt": "belt", "ship": "ship", "paddles": "paddles", "organ": "organ", "bumps": "boat_bump",
	"tower": "tower_climb", "swing": "ship", "wheel": "wheel_tune", "whine": "whine", "silent": "",
	"frogs": "fam_frogs", "clockwork": "fam_clockwork", "drums": "fam_drums", "water": "fam_water", "volcano": "fam_volcano",
	"arcs": "fam_arcs", "storm": "fam_storm", "ice": "fam_ice", "beasts": "fam_beasts",
	"creak": "fam_creak", "bells": "fam_bells", "launch": "tower_climb",
}

## The family of each new ride, until its own file says so. Part 1 of docs/design/RIDES_80.md.
const FOR_ID: Dictionary[String, String] = {
	"frog_hoppers": "frogs", "busy_bees": "cups", "tugboat_rock": "swing", "rolling_barrels": "cups", "umbrella_whirl": "cups",
	"caterpillar_dash": "cups", "music_box": "wheel", "flying_carpet": "swing", "jellyfish_drift": "water", "moon_hopper": "belt",
	"balloon_rise": "tower", "kraken_tubs": "water", "snow_sleds": "bells", "windmill_wheel": "creak", "dragon_chase": "beasts",
	"clockwork_whirl": "clockwork", "airship_swing": "belt", "hula_disc": "cups", "big_beat": "drums", "whale_tail": "water",
	"grand_carousel": "organ", "comet_swings": "belt", "flower_power": "cups", "rodeo_bulls": "beasts", "deep_dive": "water",
	"beetle_bowl": "cups", "dock_crane": "belt", "half_pipe_surf": "ship", "storm_chasers": "storm", "lantern_wheel": "organ",
	"gravity_garden": "cups", "orbit_works": "clockwork",
	"snap_jaws": "beasts", "gyro_rings": "whine", "twin_hammers": "ship", "scorpion_sting": "beasts", "tumble_bench": "belt",
	"cyclone_disc": "storm", "thunder_claw": "ship", "sky_hook": "belt", "red_planet": "arcs", "mantis_strike": "beasts",
	"lava_launcher": "launch", "viper_pit": "beasts", "propeller": "belt", "double_blast": "tower", "whirlwind_tower": "storm",
	"crossfire": "ship", "ice_breaker": "ship", "nova_wheel": "arcs", "wishing_well": "tower", "canyon_swing": "swing",
	"firebird": "volcano", "clockwork_titan": "clockwork", "meteor_strike": "volcano", "sea_serpent_spin": "water",
	"black_hole": "arcs", "tesla_coils": "arcs", "sky_needle": "tower", "storm_king": "storm",
}


## The family of a ride definition, or "" when the older lists in the director decide.
static func of(def: RideDef) -> String:
	if def == null:
		return ""
	var own: String = String(def.model_params.get("sound", ""))
	if STREAMS.has(own):
		return own
	return String(FOR_ID.get(def.id, ""))


## The loop of a family, or "" for none.
static func stream_of(family: String) -> String:
	return String(STREAMS.get(family, ""))


## True when a family names a loop that is not one of the older ones, so the bank builds it on demand.
static func is_new_loop(stream: String) -> bool:
	return FamilySounds.NAMES.has(stream)
