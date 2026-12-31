# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Helpers shared by the ride pack B models (flying_carpet, jellyfish_drift,
## moon_hopper, balloon_rise, kraken_tubs, snow_sleds, windmill_wheel). Colors
## come from thrill_util (hex from docs/art/DIRECTION.md, already with their
## finish). Everything is made from the mesh kit, nothing is loaded.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


## Marks the four paint slots of a kit (main, second, trim, base) by color.
## Only the alpha of the vertices changes, so a ride with its own colors looks
## exactly as without. Call it last, once per kit, with the same colors.
static func paint(kit: MeshKit, own: Array) -> void:
	for i: int in mini(own.size(), 4):
		kit.paint_color(i, own[i] as Color)


## A basis whose local -Z looks along a flat direction.
static func facing(dir: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(-dir.x, -dir.z))


## A seat made and registered in one go. xf is in the part's space.
static func seat(result: ModelResult, part: int, kit: MeshKit, xf: Transform3D, col: Color, bar: Color, width: float = 0.5, with_bar: bool = true) -> void:
	U.seat(kit, xf, col, bar, width, with_bar)
	ContentUtil.add_seat(result, part, xf)


## A chain of round tubes through points, with a ball at every joint.
static func tube_path(kit: MeshKit, pts: Array[Vector3], r0: float, r1: float, col: Color, sides: int = 8, joints: bool = true) -> void:
	var n: int = pts.size()
	for i: int in n - 1:
		var ra: float = lerpf(r0, r1, float(i) / float(n - 1))
		var rb: float = lerpf(r0, r1, float(i + 1) / float(n - 1))
		kit.cylinder(pts[i], pts[i + 1], ra, rb, sides, col, false, true)
		if joints and i + 1 < n - 1:
			U.ball(kit, pts[i + 1], rb, col, sides, 4)


## An onion dome: a belly, a pinched neck, a gold finial. Base at the ground of
## the dome, r the belly radius, h the whole height to the tip of the spike.
static func onion(kit: MeshKit, base: Vector3, r: float, h: float, col: Color, trim: Color, sides: int = 10) -> void:
	var prof: PackedVector2Array = PackedVector2Array([
		Vector2(r * 0.7, 0.0), Vector2(r * 0.98, h * 0.12), Vector2(r * 1.05, h * 0.3),
		Vector2(r * 0.85, h * 0.5), Vector2(r * 0.45, h * 0.68), Vector2(r * 0.16, h * 0.82), Vector2(0.03, h * 0.9)])
	kit.lathe(Transform3D(Basis.IDENTITY, base), prof, sides, col, true, 0.0, PackedColorArray(), 60.0)
	U.torus(kit, Transform3D(Basis.IDENTITY, base + Vector3(0.0, h * 0.02, 0.0)), r * 0.72, r * 0.06, trim, sides, 4)
	U.torus(kit, Transform3D(Basis.IDENTITY, base + Vector3(0.0, h * 0.5, 0.0)), r * 0.85, r * 0.05, trim, sides, 4)
	kit.cylinder(base + Vector3(0.0, h * 0.86, 0.0), base + Vector3(0.0, h, 0.0), 0.05, 0.015, 4, trim, false, false)
	U.ball(kit, base + Vector3(0.0, h * 0.9, 0.0), r * 0.12, trim, 6, 3)


## A crescent: a flat torus arc made of a few boxes. Faces +Z, in the XY plane.
static func crescent(kit: MeshKit, center: Vector3, r: float, thick: float, col: Color) -> void:
	var pts: Array[Vector3] = []
	for i: int in 7:
		var a: float = deg_to_rad(-120.0 + 240.0 * float(i) / 6.0)
		pts.append(center + Vector3(-sin(a) * r * 0.6 + r * 0.2, cos(a) * r, 0.0) * 1.0)
	for i: int in pts.size() - 1:
		kit.cylinder(pts[i], pts[i + 1], thick, thick * 0.9, 4, col, false, false)


## A palm: a curved trunk, a crown of drooping fronds. lean is a flat direction.
static func palm(kit: MeshKit, base: Vector3, h: float, lean: Vector3, trunk: Color, leaf: Color, leaf2: Color) -> void:
	var pts: Array[Vector3] = []
	var flat: Vector3 = Vector3(lean.x, 0.0, lean.z)
	for i: int in 5:
		var t: float = float(i) / 4.0
		pts.append(base + flat * (0.55 * t * t * h * 0.3) + Vector3(0.0, h * t, 0.0))
	tube_path(kit, pts, 0.2, 0.12, trunk, 6, false)
	for i: int in 4:
		var ring: float = float(i) * 0.25 + 0.2
		U.tube(kit, pts[i] + Vector3(0.0, h * 0.06, 0.0), pts[i + 1] - Vector3(0.0, h * 0.06, 0.0), 0.215 - 0.02 * ring, 0.215 - 0.02 * ring, U.tone(trunk, -0.18), 6, false)
	var top: Vector3 = pts[4]
	U.ball(kit, top, 0.22, U.tone(trunk, -0.25), 6, 3)
	for k: int in 7:
		var a: float = TAU * float(k) / 7.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var c: Color = leaf if k % 2 == 0 else leaf2
		var p1: Vector3 = top + dir * 1.0 + Vector3(0.0, 0.5, 0.0)
		var p2: Vector3 = top + dir * 1.9 + Vector3(0.0, 0.1, 0.0)
		var p3: Vector3 = top + dir * 2.4 + Vector3(0.0, -0.75, 0.0)
		kit.tri_flat(top, p1 + side * 0.32, p1 - side * 0.32, c, Vector3.UP)
		kit.tri_flat(top, p1 + side * 0.32, p1 - side * 0.32, c, Vector3.DOWN)
		kit.tri_flat(p1 + side * 0.32, p1 - side * 0.32, p2, c, Vector3.UP)
		kit.tri_flat(p1 + side * 0.32, p1 - side * 0.32, p2, c, Vector3.DOWN)
		kit.tri_flat(p2 + side * 0.25, p2 - side * 0.25, p3, c, Vector3.UP)
		kit.tri_flat(p2 + side * 0.25, p2 - side * 0.25, p3, c, Vector3.DOWN)


## A little fish pointing along dir (flat). size is the body length.
static func fish(kit: MeshKit, p: Vector3, dir: Vector3, size: float, col: Color, fin: Color) -> void:
	var b: Basis = facing(dir)
	var xf: Transform3D = Transform3D(b, p)
	kit.sphere(p, size * 0.3, col, 7, 4, true, Vector3(0.55, 0.8, 1.7), b)
	var tail: Vector3 = xf * Vector3(0.0, 0.0, size * 0.5)
	var t1: Vector3 = xf * Vector3(0.0, size * 0.28, size * 0.85)
	var t2: Vector3 = xf * Vector3(0.0, -size * 0.28, size * 0.85)
	var side: Vector3 = b * Vector3.RIGHT
	kit.tri_flat(tail, t1, t2, fin, side)
	kit.tri_flat(tail, t1, t2, fin, -side)
	var top: Vector3 = xf * Vector3(0.0, size * 0.22, -size * 0.05)
	var top2: Vector3 = xf * Vector3(0.0, size * 0.42, size * 0.25)
	var top3: Vector3 = xf * Vector3(0.0, size * 0.2, size * 0.3)
	kit.tri_flat(top, top2, top3, fin, side)
	kit.tri_flat(top, top2, top3, fin, -side)
	for s: float in [-1.0, 1.0]:
		kit.sphere(xf * Vector3(s * size * 0.15, size * 0.06, -size * 0.38), size * 0.06, U.matte(U.NAVY), 4, 2, true)


## A tulip: a thin stem, two leaves and a cup of petals.
static func tulip(kit: MeshKit, p: Vector3, h: float, col: Color, stem: Color) -> void:
	kit.cylinder(p, p + Vector3(0.0, h, 0.0), 0.035, 0.03, 3, stem, false, false)
	kit.sphere(p + Vector3(0.0, h + 0.1, 0.0), 0.15, col, 5, 3, true, Vector3(1.0, 1.35, 1.0))
	kit.tri_flat(p + Vector3(0.0, 0.05, 0.0), p + Vector3(0.2, h * 0.5, 0.0), p + Vector3(0.0, h * 0.55, 0.0), stem, Vector3.BACK)
	kit.tri_flat(p + Vector3(0.0, 0.05, 0.0), p + Vector3(0.2, h * 0.5, 0.0), p + Vector3(0.0, h * 0.55, 0.0), stem, Vector3.FORWARD)


## A little round bulb on a lamp stalk, for night.
static func lantern(kit: MeshKit, base: Vector3, h: float, post: Color, lamp_col: Color, r: float = 0.22) -> Vector3:
	U.tube(kit, base, base + Vector3(0.0, h, 0.0), 0.05, 0.04, post, 5, true)
	U.ball(kit, base + Vector3(0.0, h + r * 0.8, 0.0), r, lamp_col, 7, 4)
	return base + Vector3(0.0, h + r * 0.8, 0.0)


## A cat sitting, seen from the side, facing dir. About 0.7 tall.
static func cat(kit: MeshKit, p: Vector3, dir: Vector3, fur: Color, eye: Color) -> void:
	var b: Basis = facing(dir)
	var xf: Transform3D = Transform3D(b, p)
	kit.sphere(xf * Vector3(0.0, 0.25, 0.1), 0.26, fur, 7, 4, true, Vector3(0.8, 1.0, 1.0))
	kit.sphere(xf * Vector3(0.0, 0.58, -0.12), 0.19, fur, 7, 4, true)
	for s: float in [-1.0, 1.0]:
		kit.tri_flat(xf * Vector3(s * 0.08, 0.7, -0.12), xf * Vector3(s * 0.2, 0.7, -0.1), xf * Vector3(s * 0.15, 0.88, -0.12), fur, b * Vector3.BACK)
		kit.tri_flat(xf * Vector3(s * 0.08, 0.7, -0.12), xf * Vector3(s * 0.2, 0.7, -0.1), xf * Vector3(s * 0.15, 0.88, -0.12), fur, b * Vector3.FORWARD)
		kit.sphere(xf * Vector3(s * 0.08, 0.6, -0.28), 0.04, eye, 4, 2, true)
	kit.cylinder(xf * Vector3(0.0, 0.1, 0.34), xf * Vector3(0.0, 0.5, 0.5), 0.05, 0.035, 4, fur, false, false)


## A seagull seen sitting, facing dir. About 0.5 long.
static func gull(kit: MeshKit, p: Vector3, dir: Vector3, size: float = 1.0) -> void:
	var b: Basis = facing(dir)
	var xf: Transform3D = Transform3D(b, p)
	var white: Color = U.matte(U.WHITE)
	kit.sphere(xf * Vector3(0.0, 0.18 * size, 0.0), 0.2 * size, white, 6, 3, true, Vector3(0.8, 0.8, 1.4))
	kit.sphere(xf * Vector3(0.0, 0.38 * size, -0.2 * size), 0.1 * size, white, 5, 3, true)
	kit.cylinder(xf * Vector3(0.0, 0.38 * size, -0.28 * size), xf * Vector3(0.0, 0.34 * size, -0.4 * size), 0.035 * size, 0.01, 4, U.matte(U.ORANGE), false, false)
	var wing: Color = U.matte("#7C86A8")
	kit.box(xf * Transform3D(Basis(Vector3.FORWARD, 0.0), Vector3(0.0, 0.2 * size, 0.1 * size)), Vector3(0.21 * size, 0.04 * size, 0.2 * size), wing, 0.0)
	kit.tri_flat(xf * Vector3(0.0, 0.18 * size, 0.25 * size), xf * Vector3(0.1 * size, 0.2 * size, 0.1 * size), xf * Vector3(-0.1 * size, 0.2 * size, 0.1 * size), wing, Vector3.UP)


## Stars sprinkled on the faces of a thing, a fixed count in fixed places.
static func star_plate(kit: MeshKit, p: Vector3, normal: Vector3, r: float, col: Color) -> void:
	var up: Vector3 = Vector3.UP if absf(normal.y) < 0.9 else Vector3.BACK
	var z: Vector3 = normal.normalized()
	var x: Vector3 = up.cross(z).normalized()
	var y: Vector3 = z.cross(x).normalized()
	kit.star(Transform3D(Basis(x, y, z), p), r, r * 0.25, col, 5, 0.45)


## Bunting between two points with a sag, in the given colors.
static func flags(kit: MeshKit, a: Vector3, b: Vector3, sag: float, count: int, size: float, cols: Array[Color], string: Color) -> void:
	U.bunting(kit, a, b, sag, count, size, cols, string)


## A round deck with a bulb ring on its rim, a trim ring and an optional
## second tone, to stand rides on. Returns the deck height.
static func deck(kit: MeshKit, r: float, rim: Color, top: Color, trim: Color, bulb_a: Color, bulb_b: Color, sides: int = 24, h: float = 0.4) -> float:
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r, h * 0.6), Vector2(r - 0.12, h), Vector2(0.0, h)])
	kit.lathe(Transform3D.IDENTITY, prof, sides, rim, true, 0.0, PackedColorArray(), 40.0)
	U.annulus(kit, h + 0.01, r - 0.55, r - 0.3, trim, sides)
	var cols: Array[Color] = [bulb_a, bulb_b]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.62, 0.0)), r + 0.02, int(r * 3.0), 0.1, cols)
	if top.a > 0.0:
		U.annulus(kit, h + 0.005, 0.0, r - 0.55, top, sides)
	return h


## A typed color list from a plain one.
static func cl(list: Array) -> Array[Color]:
	var out: Array[Color] = []
	for c: Variant in list:
		out.append(c as Color)
	return out


## At most four lights, picked evenly from a longer list (the renderer asks for
## few, and the night dress adds the rest).
static func four(list: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if list.size() <= 4:
		return list
	for i: int in 4:
		out.append(list[int(float(i) * float(list.size()) / 4.0)])
	return out


## Lets every spin, swing, bob and slide part keep going a little while the
## ride is open and waits. The renderer leaves out any part that carries a seat.
static func idle_all(result: ModelResult, share: float) -> void:
	for p: Dictionary in result.parts:
		var kind: String = str(p["anim"])
		if kind == "spin" or kind == "swing" or kind == "bob" or kind == "slide":
			p["idle"] = share
