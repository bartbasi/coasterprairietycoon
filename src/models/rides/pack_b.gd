# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack B (docs/design/RIDES_80.md): flying_carpet, jellyfish_drift, moon_hopper,
## balloon_rise, kraken_tubs, snow_sleds, windmill_wheel.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"flying_carpet": preload("res://src/models/rides/new_flying_carpet.gd"),
	"jellyfish_drift": preload("res://src/models/rides/new_jellyfish_drift.gd"),
	"moon_hopper": preload("res://src/models/rides/new_moon_hopper.gd"),
	"balloon_rise": preload("res://src/models/rides/new_balloon_rise.gd"),
	"kraken_tubs": preload("res://src/models/rides/new_kraken_tubs.gd"),
	"snow_sleds": preload("res://src/models/rides/new_snow_sleds.gd"),
	"windmill_wheel": preload("res://src/models/rides/new_windmill_wheel.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	return script.call("build", params, style) as ModelResult
