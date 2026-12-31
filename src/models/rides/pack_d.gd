# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack D (docs/design/RIDES_80.md): grand_carousel, comet_swings, flower_power,
## rodeo_bulls, deep_dive, beetle_bowl.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"rodeo_bulls": preload("res://src/models/rides/new_rodeo_bulls.gd"),
	"beetle_bowl": preload("res://src/models/rides/new_beetle_bowl.gd"),
	"flower_power": preload("res://src/models/rides/new_flower_power.gd"),
	"comet_swings": preload("res://src/models/rides/new_comet_swings.gd"),
	"deep_dive": preload("res://src/models/rides/new_deep_dive.gd"),
	"grand_carousel": preload("res://src/models/rides/new_grand_carousel.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	return script.call("build", params, style) as ModelResult
