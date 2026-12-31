# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack A (docs/design/RIDES_80.md): frog_hoppers, busy_bees, tugboat_rock,
## rolling_barrels, umbrella_whirl, caterpillar_dash, music_box.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"frog_hoppers": preload("res://src/models/rides/new_frog_hoppers.gd"),
	"busy_bees": preload("res://src/models/rides/new_busy_bees.gd"),
	"tugboat_rock": preload("res://src/models/rides/new_tugboat_rock.gd"),
	"rolling_barrels": preload("res://src/models/rides/new_rolling_barrels.gd"),
	"umbrella_whirl": preload("res://src/models/rides/new_umbrella_whirl.gd"),
	"caterpillar_dash": preload("res://src/models/rides/new_caterpillar_dash.gd"),
	"music_box": preload("res://src/models/rides/new_music_box.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	return script.call("build", params, style) as ModelResult
