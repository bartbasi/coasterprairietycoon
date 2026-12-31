# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Helpers shared by the five rides of pack J (sea serpent spin, black hole,
## lightning works, sky needle, storm king): bench pods, jagged glow bolts,
## cloud puffs, rock lumps, gulls, and the checks the pack test uses.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


## A zigzag glow tube from a to b. kinks is the number of bends, jag their
## size in meters. The same inputs always give the same bolt.
static func bolt(kit: MeshKit, a: Vector3, b: Vector3, col: Color, r: float, kinks: int, jag: float, seed_value: int) -> void:
	var along: Vector3 = (b - a)
	var dir: Vector3 = along.normalized()
	var side: Vector3 = dir.cross(Vector3.UP)
	if side.length() < 0.1:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up: Vector3 = side.cross(dir).normalized()
	var prev: Vector3 = a
	for i: int in range(1, kinks + 2):
		var t: float = float(i) / float(kinks + 1)
		var p: Vector3 = a.lerp(b, t)
		if i <= kinks:
			var h1: float = sin(float(seed_value * 31 + i * 17) * 1.7)
			var h2: float = cos(float(seed_value * 13 + i * 29) * 2.3)
			p += side * h1 * jag + up * h2 * jag * 0.6
		kit.cylinder(prev, p, r, r, 4, col, false, false)
		prev = p


## A cloud: a lumpy heap of spheres around c, r the size of the heap.
static func puff(kit: MeshKit, c: Vector3, r: float, col: Color, lumps: int = 6, flat: float = 0.78) -> void:
	var offs: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.7, -0.15, 0.2), Vector3(-0.7, -0.1, -0.15), Vector3(0.25, 0.1, -0.7), Vector3(-0.2, -0.05, 0.72), Vector3(0.1, 0.45, 0.05), Vector3(0.95, -0.25, -0.5)]
	var sizes: Array[float] = [0.62, 0.5, 0.52, 0.46, 0.48, 0.42, 0.34]
	for i: int in mini(lumps, offs.size()):
		kit.sphere(c + offs[i] * r, sizes[i] * r, col, 8, 4, true, Vector3(1.0, flat, 1.0))


## A rough lump of rock, jittered so it is not a ball. size is the radius.
static func rock(kit: MeshKit, c: Vector3, size: Vector3, col: Color, seed_value: int) -> void:
	var start: int = kit.size()
	kit.sphere(c, 1.0, col, 7, 4, false, size)
	kit.jitter_from(start, 0.16 * minf(size.x, minf(size.y, size.z)), seed_value)
	floor_from(kit, start, 0.0)


## Lifts every vertex from index start on that is under y up to y, so a
## jittered lump never digs below the ground.
static func floor_from(kit: MeshKit, start: int, y: float) -> void:
	for i: int in range(start, kit.verts.size()):
		if kit.verts[i].y < y:
			kit.verts[i].y = y


## A seagull. Local forward is -Z, origin under the body.
static func gull(kit: MeshKit, p: Vector3, yaw: float, col: Color, tip: Color) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	kit.sphere(p + b * Vector3(0.0, 0.16, 0.0), 0.16, col, 6, 3, true, Vector3(0.8, 0.8, 1.5), b)
	kit.sphere(p + b * Vector3(0.0, 0.3, -0.24), 0.09, col, 5, 3, true)
	kit.box(Transform3D(b, p + b * Vector3(0.0, 0.3, -0.36)), Vector3(0.02, 0.02, 0.08), tip, 0.0)
	for s: float in [-1.0, 1.0]:
		kit.tri_flat(p + b * Vector3(s * 0.1, 0.2, -0.1), p + b * Vector3(s * 0.1, 0.2, 0.15), p + b * Vector3(s * 0.55, 0.3, 0.1), tip, Vector3.UP)
		kit.tri_flat(p + b * Vector3(s * 0.1, 0.2, -0.1), p + b * Vector3(s * 0.1, 0.2, 0.15), p + b * Vector3(s * 0.55, 0.3, 0.1), tip, Vector3.DOWN)


## A bench pod: a rounded shell with count seats side by side along local X,
## riders looking along -Z. frame places the pod (the rider origin is the seat
## origin). Returns the seat transforms in the same space as frame.
static func bench(kit: MeshKit, frame: Transform3D, shell: Color, cushion: Color, bar: Color, count: int, spacing: float = 0.56) -> Array[Transform3D]:
	var half_w: float = float(count) * spacing * 0.5 + 0.1
	kit.box(frame * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.4, 0.08)), Vector3(half_w, 0.2, 0.5), shell)
	kit.box(frame * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0.0, 0.12, 0.43)), Vector3(half_w, 0.5, 0.07), shell)
	var out: Array[Transform3D] = []
	for i: int in count:
		var x: float = (float(i) - float(count - 1) * 0.5) * spacing
		var xf: Transform3D = frame * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0))
		seat(kit, xf, cushion, bar, spacing - 0.06)
		out.append(Transform3D(frame.basis, frame.origin + frame.basis * Vector3(x, 0.0, 0.0)))
	return out


## A bucket seat in 36 triangles: a base, a leaning back and one lap bar. The
## rider origin is the anchor, looking along -Z.
static func seat(kit: MeshKit, xf: Transform3D, col: Color, bar: Color, width: float = 0.5) -> void:
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), Vector3(width * 0.5, 0.06, 0.26), col, 0.0)
	kit.box(xf * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 0.26, 0.27)), Vector3(width * 0.5, 0.34, 0.05), col, 0.0)
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, -0.26)), Vector3(width * 0.5 + 0.02, 0.035, 0.035), bar, 0.0)


## A hanging bulb: a sphere with the glow finish.
static func lamp(kit: MeshKit, p: Vector3, r: float, col: Color) -> void:
	U.bulb(kit, p, r, col)


## Mark the four paint slots on a finished kit. Each slot takes the own color
## of the part it names. Called last, once the colors are final.
static func paint(kit: MeshKit, main: Color, second: Color, trim: Color, base: Color) -> void:
	kit.paint_color(0, main)
	kit.paint_color(1, second)
	kit.paint_color(2, trim)
	kit.paint_color(3, base)


## A tapered tower section as a lathe with stripes of two colors.
static func banded(kit: MeshKit, xf: Transform3D, prof: PackedVector2Array, ca: Color, cb: Color, sides: int) -> void:
	U.striped(kit, xf, prof, ca, cb, sides)
