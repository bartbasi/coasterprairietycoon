# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ModelRegistry
extends RefCounted
## Finds a model builder by id. It lists the folder registries only. Each folder
## registry (RideModels, StallModels, SceneryModels) has
## static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult
## and returns null for an id it does not know.

## The folder registries, one line each. Adding a folder is one line here.
const FOLDERS: Array[Script] = [
	preload("res://src/models/rides/registry.gd"),
	preload("res://src/models/stalls/registry.gd"),
	preload("res://src/models/scenery/registry.gd"),
]


## Tiles and decorations of roofs that join (src/render/roof_shapes.gd).
const RoofJoin: GDScript = preload("res://src/models/scenery/roof_join.gd")


## The model, or null when no folder knows the id.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if model_id.is_empty():
		return null
	# A roof tile of a house drawn as one roof: its shape key picks the mesh.
	var join: Variant = params.get("join")
	if join is String:
		return RoofJoin.call("build", model_id, join) as ModelResult
	for script: Script in FOLDERS:
		var result: Variant = script.call("build", model_id, params, style)
		if result is ModelResult:
			return result as ModelResult
	return null


## The model, or a plain labeled box of the given size when no builder knows
## the id, so a missing model never stops the game.
static func build_or_box(model_id: String, params: Dictionary, style: ModelStyle, size: Vector3) -> ModelResult:
	var found: ModelResult = build(model_id, params, style)
	if found != null and found.mesh != null:
		return found
	return placeholder(size, style)


## A cream box with a red band and an ink cap: the "model missing" look.
## The view adds the name as a label.
static func placeholder(size: Vector3, style: ModelStyle) -> ModelResult:
	var kit: MeshKit = MeshKit.new()
	var h: float = maxf(size.y, 0.5)
	kit.block(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), Vector3(size.x * 0.5, h, size.z * 0.5), style.color("cream"))
	kit.block(Vector3(-size.x * 0.5 - 0.02, h * 0.42, -size.z * 0.5 - 0.02), Vector3(size.x * 0.5 + 0.02, h * 0.58, size.z * 0.5 + 0.02), style.color("red"))
	kit.block(Vector3(-size.x * 0.45, h, -size.z * 0.45), Vector3(size.x * 0.45, h + 0.15, size.z * 0.45), style.color("ink"))
	var result: ModelResult = ModelResult.new()
	result.mesh = kit.build()
	result.triangles = kit.tri_count()
	return result
