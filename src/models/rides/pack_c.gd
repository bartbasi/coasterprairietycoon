# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack C (docs/design/RIDES_80.md): dragon_chase, clockwork_whirl, airship_swing,
## hula_disc, big_beat, whale_tail.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"hula_disc": preload("res://src/models/rides/new_hula_disc.gd"),
	"airship_swing": preload("res://src/models/rides/new_airship_swing.gd"),
	"clockwork_whirl": preload("res://src/models/rides/new_clockwork_whirl.gd"),
	"whale_tail": preload("res://src/models/rides/new_whale_tail.gd"),
	"dragon_chase": preload("res://src/models/rides/new_dragon_chase.gd"),
	"big_beat": preload("res://src/models/rides/new_big_beat.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	return script.call("build", params, style) as ModelResult
