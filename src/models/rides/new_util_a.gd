# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Small shared pieces for ride pack A (docs/design/RIDES_80.md): eyes, flowers,
## leaves, lily pads, a dragonfly, and the paint call. Colors come from
## GentleUtil by name, so a palette change stays in one place.


## An eye: a white ball with a dark pupil pushed toward look.
static func eye(kit: MeshKit, p: Vector3, r: float, look: Vector3, white: Color, pupil: Color) -> void:
	kit.sphere(p, r, white, 6, 3, true)
	var d: Vector3 = look.normalized()
	kit.sphere(p + d * r * 0.66, r * 0.58, pupil, 5, 2, true)


## Marks the main color of a kit as player paint slot (unless a test turned paint off).
static func paint(kit: MeshKit, params: Dictionary, slot: int, own: Color) -> void:
	if bool(params.get("no_paint", false)):
		return
	kit.paint_color(slot, own)


## A leaf shape lying in the XZ plane, pointing along +X from the origin, length len,
## width w. Extruded thin so it reads from every side.
static func leaf_outline(len: float, w: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = 7
	for i: int in n + 1:
		var t: float = float(i) / float(n)
		out.append(Vector2(len * t, w * 0.5 * sin(PI * pow(t, 0.8))))
	for i: int in range(n - 1, 0, -1):
		var t2: float = float(i) / float(n)
		out.append(Vector2(len * t2, -w * 0.5 * sin(PI * pow(t2, 0.8))))
	return out


## A leaf pointing along dir (flat part of it), starting at p, drooping by droop.
static func leaf(kit: MeshKit, p: Vector3, yaw: float, len: float, w: float, tilt: float, col: Color, vein: Color) -> void:
	var b: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3(0.0, 0.0, 1.0), tilt)
	kit.extrude(leaf_outline(len, w), 0.0, 0.04, col, Transform3D(b, p))
	kit.cylinder(p + b * Vector3(0.0, 0.05, 0.0), p + b * Vector3(len * 0.92, 0.05, 0.0), 0.025, 0.012, 4, vein, false)


## A round lily pad lying at p with a wedge cut out toward notch (radians).
static func lily_pad(kit: MeshKit, p: Vector3, r: float, notch: float, col: Color, rim: Color) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	out.append(Vector2.ZERO)
	var gap: float = 0.28
	var n: int = 12
	for i: int in n + 1:
		var a: float = notch + gap + (TAU - 2.0 * gap) * float(i) / float(n)
		out.append(Vector2(cos(a), sin(a)) * r)
	kit.extrude(out, 0.0, 0.05, col, Transform3D(Basis.IDENTITY, p))
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.03, 0.0)), r * 0.97, 0.025, 12, 3, rim)


## A lotus flower: a ring of petals around a glowing heart, opening upward.
static func lotus(kit: MeshKit, p: Vector3, r: float, petals: int, petal_col: Color, tip_col: Color, heart: Color) -> void:
	for i: int in petals:
		var a: float = TAU * float(i) / float(petals)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var c: Color = petal_col if i % 2 == 0 else tip_col
		kit.cylinder(p + out * r * 0.25, p + out * r * 0.85 + Vector3(0.0, r * 0.85, 0.0), r * 0.32, 0.0, 5, c, false, true)
	kit.sphere(p + Vector3(0.0, r * 0.3, 0.0), r * 0.3, heart, 6, 3, true)


## A sunflower on a stem: a gold star of petals tilted to the front, a brown heart.
static func sunflower(kit: MeshKit, base: Vector3, h: float, r: float, petal: Color, heart: Color, stem: Color, tilt: float = 0.5) -> void:
	kit.cylinder(base, base + Vector3(0.0, h, 0.0), r * 0.09, r * 0.06, 5, stem, false, true)
	var top: Vector3 = base + Vector3(0.0, h, 0.0)
	var up: Vector3 = Vector3(0.0, cos(tilt), sin(tilt))
	GentleUtil.flat_shape(kit, GentleUtil.star_outline(r, r * 0.6, 8), top, up, 0.04, petal, Vector3.UP)
	kit.sphere(top + up * 0.05, r * 0.45, heart, 7, 3, true, Vector3(1.0, 0.45, 1.0), Basis(Vector3.RIGHT, tilt))
	leaf(kit, base + Vector3(0.0, h * 0.35, 0.0), 0.6, r * 1.6, r * 0.7, 0.35, stem, stem)


## A tuft of grass blades.
static func tuft(kit: MeshKit, p: Vector3, h: float, col: Color, col2: Color) -> void:
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + p.x
		var lean: Vector3 = Vector3(cos(a), 0.0, sin(a)) * h * 0.22
		kit.cylinder(p, p + lean + Vector3(0.0, h * (0.8 + 0.2 * float(i % 2)), 0.0), h * 0.07, 0.0, 3, col if i % 2 == 0 else col2, false, false)


## A boulder: a squashed ball with a lighter cap.
static func rock(kit: MeshKit, p: Vector3, r: float, col: Color, cap: Color) -> void:
	kit.sphere(p, r, col, 7, 4, true, Vector3(1.0, 0.7, 0.9))
	kit.sphere(p + Vector3(0.0, r * 0.18, 0.0), r * 0.7, cap, 6, 3, true, Vector3(1.0, 0.5, 0.9))


## A dragonfly flying along dir (flat), body at p. Wings are thin plates.
static func dragonfly(kit: MeshKit, p: Vector3, dir: Vector3, body: Color, wing: Color, eye_col: Color) -> void:
	var b: Basis = GentleUtil.yaw_to(dir)
	var xf: Transform3D = Transform3D(b, p)
	kit.capsule(xf * Vector3(0.0, 0.0, -0.3), xf * Vector3(0.0, 0.0, 0.9), 0.07, body, 5, 2)
	kit.sphere(xf * Vector3(0.0, 0.03, -0.38), 0.13, eye_col, 6, 3, true)
	for s: float in [-1.0, 1.0]:
		var wa: Vector3 = xf * Vector3(s * 0.05, 0.06, -0.12)
		var wb: Vector3 = xf * Vector3(s * 0.75, 0.12, -0.28)
		var wc: Vector3 = xf * Vector3(s * 0.7, 0.12, 0.12)
		var wd: Vector3 = xf * Vector3(s * 0.05, 0.06, 0.08)
		kit.quad_flat(wa, wb, wc, wd, wing, Vector3.UP)
		kit.quad_flat(wa, wb, wc, wd, wing, Vector3.DOWN)
		var we: Vector3 = xf * Vector3(s * 0.05, 0.05, 0.12)
		var wf: Vector3 = xf * Vector3(s * 0.62, 0.1, 0.18)
		var wg: Vector3 = xf * Vector3(s * 0.55, 0.1, 0.5)
		var wh: Vector3 = xf * Vector3(s * 0.05, 0.05, 0.42)
		kit.quad_flat(we, wf, wg, wh, wing, Vector3.UP)
		kit.quad_flat(we, wf, wg, wh, wing, Vector3.DOWN)


## Marks up to four main colors of a kit as the four paint slots, in order.
static func paint_all(kit: MeshKit, params: Dictionary, cols: Array[Color]) -> void:
	for i: int in cols.size():
		paint(kit, params, i, cols[i])


## Lets a part that carries no seat keep moving at this share while the ride waits.
static func idle(result: ModelResult, part: int, share: float) -> void:
	result.parts[part]["idle"] = share
