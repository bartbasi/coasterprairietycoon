# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Ride pack F (docs/design/RIDES_80.md): snap_jaws, gyro_rings, twin_hammers,
## scorpion_sting, tumble_bench, cyclone_disc.
## One file per ride, new_<id>.gd, preloaded here. BUILDERS maps the model id
## to its script.

const BUILDERS: Dictionary[String, GDScript] = {
	"snap_jaws": preload("res://src/models/rides/new_snap_jaws.gd"),
	"gyro_rings": preload("res://src/models/rides/new_gyro_rings.gd"),
	"twin_hammers": preload("res://src/models/rides/new_twin_hammers.gd"),
	"scorpion_sting": preload("res://src/models/rides/new_scorpion_sting.gd"),
	"tumble_bench": preload("res://src/models/rides/new_tumble_bench.gd"),
	"cyclone_disc": preload("res://src/models/rides/new_cyclone_disc.gd"),
}


## Null for an id this pack does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not BUILDERS.has(model_id):
		return null
	var script: GDScript = BUILDERS[model_id]
	var res: ModelResult = script.call("build", params, style) as ModelResult
	_idle(res)
	return res


## Parts that only decorate (wings, flames, smoke, claws, jets, clouds, funnels)
## keep a little of their motion while the ride waits. The renderer leaves
## parts that carry seats still.
static func _idle(res: ModelResult) -> void:
	for p: Dictionary in res.parts:
		var kind: String = str(p["anim"])
		if kind == "swing" or kind == "bob" or kind == "spin":
			p["idle"] = 0.4
