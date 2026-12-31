# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name MistView
extends Node3D
## The spray of misters on queues (FEATURES F10): a soft mist under each
## working mister's pipe while the park is at MIST_C or warmer, none below.
## One MultiMesh, one draw for every mister. Reads the park, never changes it.

const MistShader: Shader = preload("res://shaders/mist.gdshader")

## The temperature, in whole degrees C, from which misters spray.
const MIST_C: int = 24
## The pipe: puffs leave it along local x, at this height, a little toward
## the middle of the path (+Z).
const PIPE_Y: float = 2.3
const PIPE_HALF: float = 1.25
const PIPE_Z: float = 0.15
const PUFFS: int = 14

var _mmi: MultiMeshInstance3D
var _mat: ShaderMaterial
var _version: int = -1
var _count: int = 0


func _init() -> void:
	name = "Mist"
	_mat = ShaderMaterial.new()
	_mat.shader = MistShader
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = puff_mesh()
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = mm
	_mmi.material_override = _mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.visible = false
	add_child(_mmi)


## The puffs of one mister: a quad per puff at its start point on the pipe.
static func puff_mesh() -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var col: PackedColorArray = PackedColorArray()
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for k: int in PUFFS:
		var x: float = lerpf(-PIPE_HALF, PIPE_HALF, (float(k) + 0.5) / float(PUFFS))
		# Fixed spreads, not random: the same every run.
		var phase: float = fposmod(float(k) * 0.618034, 1.0)
		var drift: Color = Color(fposmod(float(k) * 0.37, 1.0), fposmod(float(k) * 0.73, 1.0), 0.0, phase)
		for c: Vector2 in corners:
			v.append(Vector3(x, PIPE_Y, PIPE_Z))
			uv.append(c)
			col.append(drift)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = col
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# The puffs move in the shader: a box that holds where they go.
	mesh.custom_aabb = AABB(Vector3(-PIPE_HALF - 1.0, PIPE_Y - 2.4, -1.0), Vector3(2.0 * PIPE_HALF + 2.0, 3.4, 3.0))
	return mesh


## Each frame: where the misters are (PathView.mist_points(), read again only
## when version changes) and how warm it is.
func update_view(points: Callable, version: int, temperature: int) -> void:
	if version != _version:
		_version = version
		var xfs: Array[Transform3D] = points.call()
		var mm: MultiMesh = _mmi.multimesh
		mm.instance_count = xfs.size()
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		_count = xfs.size()
	var on: bool = _count > 0 and temperature >= MIST_C
	if _mmi.visible != on:
		_mmi.visible = on
	if on:
		# Softer at night, when it would glow white against the dark.
		_mat.set_shader_parameter("strength", 1.0 - 0.55 * ModelStyle.night())


## True while mist is drawn (for checks).
func spraying() -> bool:
	return _mmi.visible


func mister_count() -> int:
	return _count
