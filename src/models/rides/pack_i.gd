# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack I (docs/design/RIDES_80.md): wishing_well, canyon_swing, firebird,
## clockwork_titan, meteor_strike.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"wishing_well": preload("res://src/models/rides/new_wishing_well.gd"),
	"canyon_swing": preload("res://src/models/rides/new_canyon_swing.gd"),
	"firebird": preload("res://src/models/rides/new_firebird.gd"),
	"clockwork_titan": preload("res://src/models/rides/new_clockwork_titan.gd"),
	"meteor_strike": preload("res://src/models/rides/new_meteor_strike.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	return script.call("build", params, style) as ModelResult
