# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends MultiMeshInstance3D
## The light beams of every lighthouse: one MultiMesh, one draw. Each
## instance is a pair of soft cones that start at the lamp, rise a little and
## fade to nothing long before they end. They are added to the picture (they
## never darken it), see through, brightest at the lamp, turn with the park's
## clock and show only at night. Reads nothing from the park but the places.

const LENGTH: float = 24.0
const END_RADIUS: float = 2.6
## The beams point this far above level, so they never reach the ground.
const PITCH: float = 0.1
const RINGS: int = 10
const SIDES: int = 12
const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float night = 0.0;
uniform float t = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.82, 0.42);

varying float v_u;

void vertex() {
	v_u = UV.x;
	float a = t * 0.9;
	float c = cos(a);
	float s = sin(a);
	VERTEX = vec3(VERTEX.x * c + VERTEX.z * s, VERTEX.y, -VERTEX.x * s + VERTEX.z * c);
	NORMAL = vec3(NORMAL.x * c + NORMAL.z * s, NORMAL.y, -NORMAL.x * s + NORMAL.z * c);
}

void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float along = pow(1.0 - v_u, 2.2);
	float k = night * along * (0.15 + 0.85 * pow(edge, 1.4));
	ALBEDO = tint * k;
	ALPHA = 1.0;
}
"""

var _mat: ShaderMaterial


func _init() -> void:
	name = "LighthouseBeams"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader: Shader = Shader.new()
	shader.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	material_override = _mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = beam_mesh()
	visible = false


## Puts a beam pair at each lamp point (the lens, in world space).
func set_lamps(points: PackedVector3Array) -> void:
	multimesh.instance_count = points.size()
	for i: int in points.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, points[i]))


## night is 0 by day to 1 at midnight; clock is the park's time in seconds.
func set_state(night: float, clock: float) -> void:
	var on: bool = night > 0.2 and multimesh.instance_count > 0
	visible = on
	if on:
		_mat.set_shader_parameter("night", smoothstep(0.2, 0.8, night))
		_mat.set_shader_parameter("t", clock if ModelStyle.motion() > 0.5 else 0.0)


## Two cones along plus and minus x, narrow at the lamp, UV.x from 0 at the
## lamp to 1 at the far end, tilted up by PITCH.
static func beam_mesh() -> ArrayMesh:
	var tilt: Basis = Basis(Vector3(0.0, 0.0, 1.0), PITCH)
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for sgn: float in [1.0, -1.0]:
		var flip: Basis = Basis(Vector3.UP, 0.0 if sgn > 0.0 else PI)
		var base: int = verts.size()
		for i: int in RINGS + 1:
			var u: float = float(i) / float(RINGS)
			var r: float = lerpf(0.12, END_RADIUS, u)
			for j: int in SIDES:
				var a: float = TAU * float(j) / float(SIDES)
				var p: Vector3 = Vector3(u * LENGTH, cos(a) * r, sin(a) * r)
				var n: Vector3 = Vector3(0.0, cos(a), sin(a))
				verts.append(flip * (tilt * p))
				norms.append(flip * (tilt * n))
				uvs.append(Vector2(u, 0.0))
		for i: int in RINGS:
			for j: int in SIDES:
				var a0: int = base + i * SIDES + j
				var a1: int = base + i * SIDES + (j + 1) % SIDES
				var b0: int = a0 + SIDES
				var b1: int = a1 + SIDES
				idx.append_array([a0, b0, a1, a1, b0, b1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
