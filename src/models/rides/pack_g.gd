# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack G (docs/design/RIDES_80.md): thunder_claw, sky_hook, red_planet,
## mantis_strike, lava_launcher, viper_pit.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"thunder_claw": preload("res://src/models/rides/new_thunder_claw.gd"),
	"red_planet": preload("res://src/models/rides/new_red_planet.gd"),
	"mantis_strike": preload("res://src/models/rides/new_mantis_strike.gd"),
	"lava_launcher": preload("res://src/models/rides/new_lava_launcher.gd"),
	"viper_pit": preload("res://src/models/rides/new_viper_pit.gd"),
	"sky_hook": preload("res://src/models/rides/new_sky_hook.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	return script.call("build", params, style) as ModelResult
