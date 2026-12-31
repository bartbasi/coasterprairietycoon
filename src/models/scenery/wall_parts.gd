# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Small shared parts for the door, window and trim pieces that stand on a tile
## edge (DESIGN 18.1a). Pieces are 4 m long along X, front toward +Z, centered
## on x = 0 and z = 0. side is +1 for the front face and -1 for the back.

const K = preload("res://src/models/scenery/scenery_kit.gd")


## A lantern on a short bracket, hung from a wall face at z = face * side.
## p is the center of the glowing globe (x, y) with z = face * side + out.
static func lantern(kit: MeshKit, x: float, y: float, face: float, side: float, body: Color, glow: Color) -> void:
	var zc: float = (face + 0.16) * side
	K.sb(kit, Vector3(x - 0.025, y - 0.02, minf(face * side, zc)), Vector3(x + 0.025, y + 0.04, maxf(face * side, zc)), body)
	kit.sphere(Vector3(x, y - 0.05, zc), 0.15, glow, 5, 2, true)


## A lit window pane with a cross bar, from lo to hi in x and y, on both faces
## of a wall that is half_t thick. The glow shows at night and as a warm pane
## by day.
static func lit_pane(kit: MeshKit, x0: float, x1: float, y0: float, y1: float, half_t: float, glow: Color, bar: Color, bars: bool = true) -> void:
	K.sb(kit, Vector3(x0, y0, -half_t), Vector3(x1, y1, half_t), glow)
	if not bars:
		return
	var xm: float = (x0 + x1) * 0.5
	var ym: float = (y0 + y1) * 0.5
	for zs: float in [1.0, -1.0]:
		var za: float = half_t * zs
		var zb: float = (half_t + 0.03) * zs
		var zlo: float = minf(za, zb)
		var zhi: float = maxf(za, zb)
		K.sb(kit, Vector3(xm - 0.03, y0, zlo), Vector3(xm + 0.03, y1, zhi), bar)
		K.sb(kit, Vector3(x0, ym - 0.03, zlo), Vector3(x1, ym + 0.03, zhi), bar)


## A frame of four boards around a hole x0..x1, y0..y1, on both faces
## (thick is the frame's half depth, w the board width).
static func frame(kit: MeshKit, x0: float, x1: float, y0: float, y1: float, thick: float, w: float, col: Color, sill: bool = true) -> void:
	K.sb(kit, Vector3(x0 - w, y1, -thick), Vector3(x1 + w, y1 + w, thick), col)
	K.sb(kit, Vector3(x0 - w, y0, -thick), Vector3(x0, y1, thick), col)
	K.sb(kit, Vector3(x1, y0, -thick), Vector3(x1 + w, y1, thick), col)
	if sill:
		K.sb(kit, Vector3(x0 - w, y0 - w, -thick - 0.06), Vector3(x1 + w, y0, thick + 0.06), col)


## The light of a doorway that is open: wide glowing bands on the inner faces
## of the two jambs and (if lintel) under the lintel, and a faint warm wash on
## the wall faces beside the opening, so the opening shows a lit room behind
## and nothing blocks the way. inner is the clear half width, top the clear
## height, half_t the half thickness of the wall (for the wash).
static func door_light(kit: MeshKit, inner: float, top: float, glow: Color, lintel: bool = true, half_t: float = 0.15) -> void:
	var wash: Color = Color(glow.r * 0.55, glow.g * 0.5, glow.b * 0.4, glow.a)
	for sx: float in [-1.0, 1.0]:
		var x0: float = minf(sx * inner, sx * (inner - 0.22))
		var x1: float = maxf(sx * inner, sx * (inner - 0.22))
		K.sb(kit, Vector3(x0, 0.04, -0.1), Vector3(x1, top, 0.1), glow)
		var w0: float = minf(sx * (inner + 0.16), sx * (inner + 0.5))
		var w1: float = maxf(sx * (inner + 0.16), sx * (inner + 0.5))
		for zs: float in [1.0, -1.0]:
			var z: float = zs * (half_t + 0.012)
			kit.quad_flat(Vector3(w0, 0.3, z), Vector3(w1, 0.3, z), Vector3(w1, top - 0.1, z), Vector3(w0, top - 0.1, z), wash, Vector3(0.0, 0.0, zs))
	if lintel:
		K.sb(kit, Vector3(-inner, top - 0.22, -0.1), Vector3(inner, top, 0.1), glow)
