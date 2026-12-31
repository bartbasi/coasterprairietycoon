# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ContentUtil
extends RefCounted
## Small helpers shared by the ride, stall and scenery builders.
##
## Animator conventions used by every builder here (the renderer reads them):
##   spin:  turns about "axis" at "speed" radians per second at full ride speed.
##   swing: rocks about "axis", peak angle "amount" radians, "speed" cycles per
##          second at full ride speed.
##   bob:   moves along "axis" by +/- "amount" meters, "speed" cycles per second.
##   phase: offset in cycles, 0 to 1.
## A part's mesh is built around its pivot. "pivot" is in the parent's space
## (model space when parent is -1). A seat xf is in its part's space, the rider
## sits at the origin of xf and looks along -Z.


static func new_result() -> ModelResult:
	return ModelResult.new()


static func finish(result: ModelResult, kit: MeshKit) -> ModelResult:
	result.mesh = kit.build()
	result.triangles += kit.tri_count()
	return result


static func add_part(result: ModelResult, kit: MeshKit, pivot: Transform3D, parent: int, anim: String, axis: Vector3, speed: float, amount: float, phase: float) -> int:
	result.parts.append({
		"mesh": kit.build(), "pivot": pivot, "parent": parent, "anim": anim,
		"axis": axis, "speed": speed, "amount": amount, "phase": phase,
	})
	result.triangles += kit.tri_count()
	return result.parts.size() - 1


static func add_seat(result: ModelResult, part: int, xf: Transform3D) -> void:
	result.seats.append({"part": part, "xf": xf})


## A color a little lighter (f > 0) or darker (f < 0).
static func shade(c: Color, f: float) -> Color:
	if f >= 0.0:
		return c.lerp(Color.WHITE, f)
	return c.lerp(Color.BLACK, -f)


## A basis that turns local +Y into world +Z, so a lathe makes a disc facing south.
static func face_south() -> Basis:
	return Basis(Vector3.RIGHT, PI * 0.5)


## A carousel style horse on a pole. Local forward is -Z, origin at its middle.
static func horse(kit: MeshKit, body: Color, saddle: Color, mane: Color, scale: float = 1.0) -> void:
	var start: int = kit.size()
	kit.box(Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(0.2, 0.22, 0.55), body)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.0, 0.38, -0.55)), Vector3(0.14, 0.3, 0.14), body)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, -0.75)), Vector3(0.13, 0.12, 0.24), body)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.0, 0.46, -0.44)), Vector3(0.04, 0.3, 0.1), mane)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.24, 0.05)), Vector3(0.22, 0.05, 0.2), saddle)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.4, -0.4)), Vector3(0.12, 0.25, 0.07), body)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.4, 0.4)), Vector3(0.12, 0.25, 0.07), body)
	if scale != 1.0:
		kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(scale, scale, scale)), Vector3.ZERO))


## A turn about Y that points local -Z along dir (dir is flat or nearly).
static func yaw_forward(dir: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(-dir.x, -dir.z))


## A flat plinth for a ride: dark rim and a light top. Sizes in meters.
static func plinth(kit: MeshKit, style: ModelStyle, half_x: float, half_z: float, height: float = 0.3) -> void:
	kit.block(Vector3(-half_x, 0.0, -half_z), Vector3(half_x, height, half_z), style.color("ride_base"))
	kit.block(Vector3(-half_x + 0.3, height, -half_z + 0.3), Vector3(half_x - 0.3, height + 0.05, half_z - 0.3), style.color("ride_floor"))


## A round plinth.
static func round_plinth(kit: MeshKit, style: ModelStyle, radius: float, sides: int = 12, height: float = 0.3) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(radius, 0.0), Vector2(radius, height), Vector2(radius - 0.3, height), Vector2(radius - 0.3, height + 0.05), Vector2(0.0, height + 0.05)]), sides, style.color("ride_base"), false)


## A bench seat row for riders: seat anchors along X, facing -Z, spaced evenly.
static func seat_row(result: ModelResult, part: int, origin: Vector3, yaw: float, count: int, spacing: float) -> void:
	var basis: Basis = Basis(Vector3.UP, yaw)
	for i: int in count:
		var x: float = (float(i) - float(count - 1) * 0.5) * spacing
		add_seat(result, part, Transform3D(basis, origin + basis * Vector3(x, 0.0, 0.0)))


## Lets a part keep moving a little while the ride waits (share 0 to 1).
static func set_idle(result: ModelResult, part: int, share: float) -> void:
	if part >= 0 and part < result.parts.size():
		result.parts[part]["idle"] = share
