# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Helpers shared by the rides of pack C (dragon_chase, clockwork_whirl,
## airship_swing, hula_disc, big_beat, whale_tail): a few extra colors, an
## ellipsoid, palm trees, gears and the paint slots.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")

const COPPER: String = "#D9843B"
const COPPER_DARK: String = "#A95A2B"
const EMERALD: String = "#2FBF6A"
const EMERALD_DARK: String = "#17855A"
const LIME: String = "#9BE04A"
const SAND: String = "#F3D9A0"
const BROWN: String = "#8A5A3A"
const BROWN_DARK: String = "#5A3A2A"
const DEEP: String = "#1E4FB8"
const AQUA: String = "#7FDCF0"
const STONE: String = "#C8BFB0"
const STONE_DARK: String = "#8F8678"


## An ellipsoid with half sizes (rx, ry, rz), axes along the model's axes.
static func ell(kit: MeshKit, c: Vector3, rx: float, ry: float, rz: float, col: Color, sides: int = 12, rings: int = 7) -> void:
	kit.sphere(c, 1.0, col, sides, rings, true, Vector3(rx, ry, rz))


## An ellipsoid turned by a basis.
static func ell_b(kit: MeshKit, c: Vector3, b: Basis, rx: float, ry: float, rz: float, col: Color, sides: int = 12, rings: int = 7) -> void:
	kit.sphere(c, 1.0, col, sides, rings, true, Vector3(rx, ry, rz), b)


## Marks the four paint slots (main, second, trim, base) by color. A color
## with alpha 0 skips its slot. Call last, after the colors are final.
static func paint(kit: MeshKit, main: Color, second: Color, trim: Color, base: Color) -> void:
	var cols: Array[Color] = [main, second, trim, base]
	for i: int in 4:
		if cols[i].a > 0.0:
			kit.paint_color(i, cols[i])


## A two sided triangle (a flat leaf, a fin, a flame).
static func tri2(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	kit.tri_flat(a, b, c, col, n)
	kit.tri_flat(a, b, c, col, -n)


## A palm tree with a leaning trunk, ten fronds and coconuts. Leans toward lean
## (flat direction). About 4 triangles per frond segment, 330 in all.
static func palm(kit: MeshKit, base: Vector3, h: float, lean: Vector3, trunk: Color, frond_a: Color, frond_b: Color, nut: Color) -> void:
	var l: Vector3 = Vector3(lean.x, 0.0, lean.z).normalized()
	var prev: Vector3 = base
	var segs: int = 5
	for i: int in segs:
		var t: float = float(i + 1) / float(segs)
		var p: Vector3 = base + l * (h * 0.22 * t * t) + Vector3(0.0, h * t, 0.0)
		var col: Color = trunk if i % 2 == 0 else U.tone(trunk, -0.14)
		U.tube(kit, prev, p, 0.3 - 0.13 * (float(i) / float(segs)), 0.3 - 0.13 * t, col, 7, false)
		prev = p
	var top: Vector3 = prev
	U.ball(kit, top + Vector3(0.0, 0.1, 0.0), 0.3, trunk, 8, 5)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + 0.5
		U.ball(kit, top + Vector3(cos(a) * 0.3, -0.25, sin(a) * 0.3), 0.19, nut, 7, 4)
	for k: int in 10:
		var a: float = TAU * float(k) / 10.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var droop: float = -0.55 - 0.25 * float(k % 2)
		var tip: Vector3 = top + dir * 2.3 + Vector3(0.0, droop * 1.5 + 0.7, 0.0)
		var mid: Vector3 = top + dir * 1.25 + Vector3(0.0, 0.75 + droop * 0.4, 0.0)
		var w: Vector3 = dir.cross(Vector3.UP) * 0.42
		var col: Color = frond_a if k % 2 == 0 else frond_b
		tri2(kit, top, mid + w, mid - w, col)
		tri2(kit, mid + w, tip, mid - w, col)


## A spur gear lying flat: a disc from y 0 to thick with teeth round its rim.
## Pitch radius r, teeth count n; tooth centers at angles phase + k TAU / n,
## measured from +X toward +Z. The top and the rim are the body color, the
## teeth another.
static func gear(kit: MeshKit, r: float, n: int, thick: float, body: Color, tooth: Color, phase: float) -> void:
	var rb: float = r - 0.14
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(rb - 0.1, 0.0), Vector2(rb, 0.08), Vector2(rb, thick - 0.08), Vector2(rb - 0.1, thick), Vector2(0.0, thick)]), 24, body, true)
	var pitch: float = TAU * r / float(n)
	for k: int in n:
		var a: float = phase + TAU * float(k) / float(n)
		var b: Basis = Basis(Vector3.UP, -a)
		kit.box(Transform3D(b, Vector3(cos(a) * (r + 0.02), thick * 0.5, sin(a) * (r + 0.02))), Vector3(0.3, thick * 0.5, pitch * 0.23), tooth, 0.0)
