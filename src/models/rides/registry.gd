# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideModels
extends RefCounted
## Model builders for flat rides and coasters, by model id.

## The older builders are not preloaded either: each loads the first time one of its
## rides is built, through Lazy (keys ride_carousel, ride_cups, ride_ship, ride_thrill
## and ride_gentle in Lazy.PATHS), the same way as the packs below.
const DRESS: GDScript = preload("res://src/models/rides/dress.gd")
const PAINT: GDScript = preload("res://src/models/rides/paint.gd")
const EXTRAS: GDScript = preload("res://src/models/rides/extras.gd")

## Which pack builds which of the rides of docs/design/RIDES_80.md: the model id,
## then the key of its pack in Lazy.PATHS (src/app/lazy.gd, where the path of
## each pack file is written once). A pack is loaded the first time one of its
## rides is built, so the start of the app does not compile them all. A new ride
## in a pack is one line here (and its id in the pack's BUILDERS, which
## tests/content/test_pack_table.gd checks against this table). A new pack file
## is one line in Lazy.PATHS and a line here for each of its rides.
const PACK_OF: Dictionary[String, StringName] = {
	"frog_hoppers": &"pack_a",
	"busy_bees": &"pack_a",
	"tugboat_rock": &"pack_a",
	"rolling_barrels": &"pack_a",
	"umbrella_whirl": &"pack_a",
	"caterpillar_dash": &"pack_a",
	"music_box": &"pack_a",
	"flying_carpet": &"pack_b",
	"jellyfish_drift": &"pack_b",
	"moon_hopper": &"pack_b",
	"balloon_rise": &"pack_b",
	"kraken_tubs": &"pack_b",
	"snow_sleds": &"pack_b",
	"windmill_wheel": &"pack_b",
	"hula_disc": &"pack_c",
	"airship_swing": &"pack_c",
	"clockwork_whirl": &"pack_c",
	"whale_tail": &"pack_c",
	"dragon_chase": &"pack_c",
	"big_beat": &"pack_c",
	"rodeo_bulls": &"pack_d",
	"beetle_bowl": &"pack_d",
	"flower_power": &"pack_d",
	"comet_swings": &"pack_d",
	"deep_dive": &"pack_d",
	"grand_carousel": &"pack_d",
	"dock_crane": &"pack_e",
	"half_pipe_surf": &"pack_e",
	"storm_chasers": &"pack_e",
	"lantern_wheel": &"pack_e",
	"gravity_garden": &"pack_e",
	"orbit_works": &"pack_e",
	"snap_jaws": &"pack_f",
	"gyro_rings": &"pack_f",
	"twin_hammers": &"pack_f",
	"scorpion_sting": &"pack_f",
	"tumble_bench": &"pack_f",
	"cyclone_disc": &"pack_f",
	"thunder_claw": &"pack_g",
	"red_planet": &"pack_g",
	"mantis_strike": &"pack_g",
	"lava_launcher": &"pack_g",
	"viper_pit": &"pack_g",
	"sky_hook": &"pack_g",
	"propeller": &"pack_h",
	"whirlwind_tower": &"pack_h",
	"ice_breaker": &"pack_h",
	"double_blast": &"pack_h",
	"nova_wheel": &"pack_h",
	"crossfire": &"pack_h",
	"wishing_well": &"pack_i",
	"canyon_swing": &"pack_i",
	"firebird": &"pack_i",
	"clockwork_titan": &"pack_i",
	"meteor_strike": &"pack_i",
	"sea_serpent_spin": &"pack_j",
	"black_hole": &"pack_j",
	"tesla_coils": &"pack_j",
	"sky_needle": &"pack_j",
	"storm_king": &"pack_j",
}

const THRILL_IDS: Array[String] = ["rocket_tower", "freefall_tower", "looping_ship", "great_pendulum", "flip_gondola", "rising_ring", "twisting_arm", "swing_tower", "spin_drum", "motion_simulator"]
const GENTLE_IDS: Array[String] = ["big_wheel", "observation_tower", "bumper_cars", "haunted_house", "fun_house", "hedge_maze", "mini_golf", "spiral_slide", "cinema_3d", "circus_tent", "bumper_boats", "rowing_boats", "swan_boats"]


## Returns null for an id this folder does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	var res: ModelResult = _build(model_id, params, style)
	DRESS.apply(model_id, res)
	PAINT.apply(model_id, res)
	EXTRAS.apply(model_id, res)
	return res


static func _build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	match model_id:
		"carousel":
			return _lazy_build(&"ride_carousel", params, style)
		"spinning_cups":
			return _lazy_build(&"ride_cups", params, style)
		"swinging_ship":
			return _lazy_build(&"ride_ship", params, style)
	var merged: Dictionary = params.duplicate()
	merged["kind"] = model_id
	if THRILL_IDS.has(model_id):
		return _lazy_build(&"ride_thrill", merged, style)
	if GENTLE_IDS.has(model_id):
		return _lazy_build(&"ride_gentle", merged, style)
	if PACK_OF.has(model_id):
		# Safe on the worker threads that build models: Lazy loads a pack once,
		# and a second thread that wants it waits for the first.
		var pack: GDScript = Lazy.pack(PACK_OF[model_id])
		if pack != null:
			return pack.call("build", model_id, params, style) as ModelResult
	return null


## One of the older builders: its script's static build(params, style).
static func _lazy_build(key: StringName, params: Dictionary, style: ModelStyle) -> ModelResult:
	var script: GDScript = Lazy.pack(key)
	if script == null:
		return null
	return script.call("build", params, style) as ModelResult


## The Lazy key of the script that builds a model id, or &"" for an id this folder does
## not know.
static func script_key(model_id: String) -> StringName:
	match model_id:
		"carousel":
			return &"ride_carousel"
		"spinning_cups":
			return &"ride_cups"
		"swinging_ship":
			return &"ride_ship"
	if THRILL_IDS.has(model_id):
		return &"ride_thrill"
	if GENTLE_IDS.has(model_id):
		return &"ride_gentle"
	return PACK_OF.get(model_id, &"")


## Starts loading, in the background and at once, the scripts that these model ids
## need (ids this folder does not know are ignored). The park view calls it with the
## models of a park when the park opens. Never waits.
static func warm(model_ids: Array) -> void:
	for id: Variant in model_ids:
		var key: StringName = script_key(str(id))
		if key != &"":
			Lazy.request_pack(key)
