# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Small helpers shared by the six rides of pack D (docs/design/RIDES_80.md).
## Colors come from GentleUtil by name. Every helper keeps the triangle count low.


## A tiny glowing bulb of 16 triangles.
static func dot(kit: MeshKit, p: Vector3, r: float, col: Color) -> void:
	kit.sphere(p, r, col, 4, 2, true)


## A ring of tiny bulbs about the Y axis at height y.
static func dots_ring(kit: MeshKit, y: float, radius: float, count: int, r: float, cols: Array[Color], phase: float = 0.0) -> void:
	for i: int in count:
		var a: float = phase + TAU * float(i) / float(count)
		dot(kit, Vector3(cos(a) * radius, y, sin(a) * radius), r, cols[i % cols.size()])


## A turn about Y that puts local +Z toward the middle from a point at angle a.
static func face_center(a: float) -> Basis:
	return Basis(Vector3.UP, atan2(-cos(a), -sin(a)))


## A turn about Y that points local -Z along the direction of travel of a
## point at angle a on a part that turns at a positive speed.
static func forward_tangent(a: float) -> Basis:
	return GentleUtil.yaw_to(GentleUtil.tangent(a))


## A short striped band (a cylinder collar) from y0 to y1.
static func band(kit: MeshKit, center: Vector3, r: float, y0: float, y1: float, col: Color, sides: int = 8) -> void:
	kit.cylinder(center + Vector3(0.0, y0, 0.0), center + Vector3(0.0, y1, 0.0), r, r, sides, col, false, true)


## Two little eyes on a head: white with a dark pupil that looks forward (-Z).
static func eyes(kit: MeshKit, center: Vector3, dx: float, r: float) -> void:
	for sx: float in [-1.0, 1.0]:
		kit.sphere(center + Vector3(sx * dx, 0.0, 0.0), r, GentleUtil.gl("white"), 4, 2, true)
		kit.sphere(center + Vector3(sx * dx * 1.04, -r * 0.1, -r * 0.55), r * 0.55, GentleUtil.gl("navy"), 4, 2, true)


## A gold six pointed badge star facing +Z of xf.
static func badge(kit: MeshKit, xf: Transform3D, r: float, depth: float, col: Color) -> void:
	kit.star(xf, r, depth, col, 6, 0.55)


## A rod of triangles-cheap round pole with a collar at each end.
static func pole(kit: MeshKit, a: Vector3, b: Vector3, r: float, col: Color, collar: Color) -> void:
	kit.cylinder(a, b, r, r, 5, col, false, true)
	kit.sphere(a, r * 1.8, collar, 5, 3, true)
	kit.sphere(b, r * 1.8, collar, 5, 3, true)


## Seats of a part in a row of seats along a tangent. Returns the xfs.
static func seat_xf(pos: Vector3, yaw: Basis) -> Transform3D:
	return Transform3D(yaw, pos)


## A window with a thin frame, 60 triangles, facing +Z of xf.
static func win(kit: MeshKit, xf: Transform3D, size: Vector2, frame_col: Color, glass_col: Color) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.01)), Vector3(hx, hy, 0.02), glass_col, 0.0)
	var f: float = 0.05
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, hy, 0.02)), Vector3(hx + f, f, 0.04), frame_col, 0.0)
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -hy, 0.02)), Vector3(hx + f, f, 0.04), frame_col, 0.0)
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(hx, 0.0, 0.02)), Vector3(f, hy, 0.04), frame_col, 0.0)
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(-hx, 0.0, 0.02)), Vector3(f, hy, 0.04), frame_col, 0.0)


## A plain sign board with a frame, 36 triangles.
static func board(kit: MeshKit, xf: Transform3D, size: Vector2, board_col: Color, frame_col: Color) -> void:
	kit.box(xf, Vector3(size.x * 0.5, size.y * 0.5, 0.05), board_col, 0.0)
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.03)), Vector3(size.x * 0.5 + 0.06, size.y * 0.5 + 0.06, 0.02), frame_col, 0.0)


## A flat round badge facing +Z of xf, 8 sided, one color, with a smaller one on it.
static func badge_round(kit: MeshKit, xf: Transform3D, r: float, col: Color, icon: Color) -> void:
	kit.cylinder(xf * Vector3(0.0, 0.0, -0.03), xf * Vector3(0.0, 0.0, 0.03), r, r, 8, col, true, false)
	kit.star(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.05)), r * 0.7, 0.05, icon, 5, 0.45)
