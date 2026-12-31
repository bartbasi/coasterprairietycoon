# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack J (docs/design/RIDES_80.md): sea_serpent_spin, black_hole, tesla_coils,
## sky_needle, storm_king.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"sea_serpent_spin": preload("res://src/models/rides/new_sea_serpent_spin.gd"),
	"black_hole": preload("res://src/models/rides/new_black_hole.gd"),
	"tesla_coils": preload("res://src/models/rides/new_tesla_coils.gd"),
	"sky_needle": preload("res://src/models/rides/new_sky_needle.gd"),
	"storm_king": preload("res://src/models/rides/new_storm_king.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	return script.call("build", params, style) as ModelResult
