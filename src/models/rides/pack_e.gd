# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack E (docs/design/RIDES_80.md): dock_crane, half_pipe_surf, storm_chasers,
## lantern_wheel, gravity_garden, orbit_works.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"dock_crane": preload("res://src/models/rides/new_dock_crane.gd"),
	"half_pipe_surf": preload("res://src/models/rides/new_half_pipe_surf.gd"),
	"storm_chasers": preload("res://src/models/rides/new_storm_chasers.gd"),
	"lantern_wheel": preload("res://src/models/rides/new_lantern_wheel.gd"),
	"gravity_garden": preload("res://src/models/rides/new_gravity_garden.gd"),
	"orbit_works": preload("res://src/models/rides/new_orbit_works.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	var result: ModelResult = script.call("build", params, style) as ModelResult
	# Parts that carry no rider move a little while the ride waits (the renderer
	# skips any part that carries a seat).
	if result != null:
		for part: Dictionary in result.parts:
			if not part.has("idle"):
				part["idle"] = 0.6
	return result
