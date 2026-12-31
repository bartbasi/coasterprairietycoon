# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends MultiMeshInstance3D
## The signs over broken (and crashed) rides and coasters: one MultiMesh for
## the whole park, one draw (shaders/broken_sign.gdshader). Each is a warning
## triangle with a "!", drawn over everything, as bright at night as by day.
## The park view gives the places and the size each frame (ParkView), so a
## sign keeps about the same size on the screen at every zoom: SIGN_DP near,
## shrinking to SIGN_FAR_DP at the farthest zoom, smaller than a ride there,
## so many broken rides side by side stay apart. A ride that is only closed
## has none, and the ride camera shows none.

const SHADER: Shader = preload("res://shaders/broken_sign.gdshader")
## Height of the sign on the screen, dp: from the park's opening zoom in, and
## at the farthest zoom.
const SIGN_DP: float = 26.0
const SIGN_FAR_DP: float = 16.0

## The world size of the signs last drawn, meters (for tests).
var size_m: float = 0.0


func _init() -> void:
	name = "BrokenSigns"
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	multimesh = mm
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 10
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The sign's height on the screen at a zoom, dp (CameraRig.zoom_dp).
static func sign_dp(zoom_dp: float) -> float:
	return lerpf(SIGN_FAR_DP, SIGN_DP, smoothstep(CameraRig.ZOOM_MIN, CameraRig.ZOOM_START, zoom_dp))


## Draws a sign at each point. half_m is half the sign's height in meters.
## t (seconds) makes them pulse a little, unless motion is 0.
func show_signs(points: PackedVector3Array, half_m: float, t: float, motion: float) -> void:
	size_m = half_m * 2.0
	var mm: MultiMesh = multimesh
	if mm.instance_count < points.size():
		mm.instance_count = maxi(8, nearest_po2(points.size()))
		# Signs can be anywhere a ride is: no box of its own to cull them by.
		mm.custom_aabb = AABB(Vector3(-1.0e4, -1.0e3, -1.0e4), Vector3(2.0e4, 2.0e3, 2.0e4))
	for i: int in points.size():
		var s: float = half_m * (1.0 + 0.06 * sin(t * 5.0 + float(i)) * motion)
		# Lifted by half its size, so its foot stays at the point.
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), points[i] + Vector3(0.0, s, 0.0)))
	mm.visible_instance_count = points.size()
