# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack H (docs/design/RIDES_80.md): propeller, double_blast, whirlwind_tower,
## crossfire, ice_breaker, nova_wheel.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"propeller": preload("res://src/models/rides/new_propeller.gd"),
	"whirlwind_tower": preload("res://src/models/rides/new_whirlwind_tower.gd"),
	"ice_breaker": preload("res://src/models/rides/new_ice_breaker.gd"),
	"double_blast": preload("res://src/models/rides/new_double_blast.gd"),
	"nova_wheel": preload("res://src/models/rides/new_nova_wheel.gd"),
	"crossfire": preload("res://src/models/rides/new_crossfire.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	return script.call("build", params, style) as ModelResult
