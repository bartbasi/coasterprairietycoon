# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GentleUtil
extends RefCounted
## Shared helpers for the gentle ride models (docs/art/DIRECTION.md). Colors
## come from the bright day palette by name, so these models do not depend on
## the older role keys. Every color helper carries its finish in alpha.

const HEX: Dictionary[String, String] = {
	"red": "#F0353F", "coral": "#FF6B57", "orange": "#FF9326", "yellow": "#FFD02E", "gold": "#F2B134",
	"mint": "#4EDBA6", "teal": "#12B5B0", "sky": "#38B6FF", "royal": "#2B5BE3",
	"violet": "#8450E6", "magenta": "#E83E9C", "pink": "#FF8FC4",
	"white": "#FFFFFF", "warm": "#FFF6E5", "navy": "#22305C", "silver": "#DCE9F5",
	"leaf": "#3FA34D", "leaf2": "#63BF4B", "emerald": "#2E8B57", "lime": "#A4D65E",
	"blossom": "#FF8FB8", "blush": "#FFC2D9",
	"paving": "#F4E3C3", "joint": "#DCC49A", "queue": "#8FD3E8",
	"water": "#4FD6E0", "deep": "#1488C8", "grass": "#7FCB4F", "grass2": "#6DBD45",
	"wood": "#B9773E", "wood_dark": "#8A5530", "stone": "#CFC8BC", "ink": "#2B2A44",
}


## A palette color by name, linear, matte.
static func c(key: String) -> Color:
	return ModelStyle.hex_lin(HEX[key])


static func gl(key: String) -> Color:
	return ModelStyle.gloss(c(key))


static func mt(key: String) -> Color:
	return ModelStyle.metal(c(key))


static func gs(key: String) -> Color:
	return ModelStyle.glass(c(key))


static func gw(key: String) -> Color:
	return ModelStyle.glow(c(key))


## Lighter (f above 0) or darker (f below 0), keeping the finish alpha.
static func tone(col: Color, f: float) -> Color:
	var out: Color = col.lerp(Color.WHITE, f) if f >= 0.0 else col.lerp(Color.BLACK, -f)
	out.a = col.a
	return out


static func cols(list: Array[Color]) -> PackedColorArray:
	return PackedColorArray(list)


## A turn about Y that makes local -Z point along dir.
static func yaw_to(dir: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(-dir.x, -dir.z))


## Direction of travel for a point at angle a (x = cos a, z = sin a) on a part
## that turns about +Y at a positive speed.
static func tangent(a: float) -> Vector3:
	return Vector3(sin(a), 0.0, -cos(a))


# Round shapes.


## Half ellipsoid on a flat base. Stripes, when given, color each side.
static func dome(kit: MeshKit, center: Vector3, radius: float, height: float, sides: int, rings: int, col: Color, stripes: PackedColorArray = PackedColorArray()) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in rings + 1:
		var t: float = PI * 0.5 * float(j) / float(rings)
		prof.append(Vector2(radius * cos(t), height * sin(t)))
	kit.lathe(Transform3D(Basis.IDENTITY, center), prof, sides, col, true, 0.0, stripes)


## A ring tube (donut). xf places it, the ring lies in the local XZ plane.
static func torus(kit: MeshKit, xf: Transform3D, major: float, minor: float, sides: int, tube_sides: int, col: Color) -> void:
	var ts: int = tube_sides
	if minor < 0.12:
		ts = mini(tube_sides, 4)
	elif minor < 0.25:
		ts = mini(tube_sides, 5)
	var sg: int = mini(sides, maxi(12, int(major * 10.0)))
	var prof: PackedVector2Array = PackedVector2Array()
	for j: int in ts + 1:
		var t: float = -PI * 0.5 + TAU * float(j) / float(ts)
		prof.append(Vector2(major + minor * cos(t), minor * sin(t)))
	kit.lathe(xf, prof, sg, col, true)


## A round tube along an arc about the Y axis, from angle a0 to a1.
static func arc_tube(kit: MeshKit, center: Vector3, radius: float, a0: float, a1: float, segs: int, tube_r: float, col: Color, tube_sides: int = 5) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	for i: int in segs + 1:
		var a: float = lerpf(a0, a1, float(i) / float(segs))
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		pts.append(center + out * radius)
		rights.append(out)
		ups.append(Vector3.UP)
	kit.sweep(pts, rights, ups, MeshKit.ring_shape(tube_r, tube_sides), Vector2.ZERO, col, true)


## A tube from a to b.
static func rod(kit: MeshKit, a: Vector3, b: Vector3, r: float, col: Color, sides: int = 5) -> void:
	kit.cylinder(a, b, r, r, sides, col, false, true)


## A small glowing bulb.
static func bulb(kit: MeshKit, p: Vector3, r: float, col: Color) -> void:
	kit.sphere(p, r, col, 4, 2, true) if r < 0.1 else kit.sphere(p, r, col, 5, 3, true)


static func bulbs_ring(kit: MeshKit, center: Vector3, radius: float, count: int, r: float, cols_list: Array[Color], phase: float = 0.0) -> void:
	for i: int in count:
		var a: float = phase + TAU * float(i) / float(count)
		bulb(kit, center + Vector3(cos(a), 0.0, sin(a)) * radius, r, cols_list[i % cols_list.size()])


static func bulbs_line(kit: MeshKit, a: Vector3, b: Vector3, count: int, r: float, cols_list: Array[Color]) -> void:
	for i: int in count:
		var t: float = (float(i) + 0.5) / float(count)
		bulb(kit, a.lerp(b, t), r, cols_list[i % cols_list.size()])


## Hanging scallops under a round edge of radius r at height y. Each one is a
## flap that bulges downward by depth. Colors cycle.
static func scallops(kit: MeshKit, y: float, r: float, count: int, depth: float, cols_list: Array[Color], flare: float = 0.0, phase: float = 0.0) -> void:
	var n: int = 4
	for i: int in count:
		var a0: float = phase + TAU * float(i) / float(count)
		var a1: float = phase + TAU * float(i + 1) / float(count)
		var col: Color = cols_list[i % cols_list.size()]
		var out: Vector3 = Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
		var mid: Vector3 = Vector3(cos((a0 + a1) * 0.5) * r, y, sin((a0 + a1) * 0.5) * r)
		var prev: Vector3 = Vector3.ZERO
		for k: int in n + 1:
			var u: float = lerpf(a0, a1, float(k) / float(n))
			var drop: float = depth * sin(PI * float(k) / float(n))
			var rr: float = r + flare * sin(PI * float(k) / float(n))
			var p: Vector3 = Vector3(cos(u) * rr, y - drop, sin(u) * rr)
			if k > 0:
				kit.tri_flat(mid, prev, p, col, out)
				kit.tri_flat(mid, prev, p, col, -out)
			prev = p


## A pennant flag on a pole top. dir is the way it streams.
static func pennant(kit: MeshKit, top: Vector3, dir: Vector3, length: float, width: float, col: Color) -> void:
	var side: Vector3 = dir.cross(Vector3.UP).normalized()
	var tip: Vector3 = top + dir * length - Vector3.UP * width * 0.5
	kit.tri_flat(top, top - Vector3.UP * width, tip, col, side)
	kit.tri_flat(top, top - Vector3.UP * width, tip, col, -side)


static func flag_pole(kit: MeshKit, base: Vector3, height: float, dir: Vector3, col: Color, pole_col: Color) -> void:
	rod(kit, base, base + Vector3.UP * height, 0.04, pole_col, 4)
	bulb(kit, base + Vector3.UP * height, 0.07, pole_col)
	pennant(kit, base + Vector3.UP * (height - 0.05), dir, height * 0.34, height * 0.2, col)


## Triangle bunting hung between two points with a sag.
static func bunting(kit: MeshKit, a: Vector3, b: Vector3, count: int, sag: float, size: float, cols_list: Array[Color]) -> void:
	var side: Vector3 = (b - a).cross(Vector3.UP).normalized()
	var prev: Vector3 = a
	var string_col: Color = c("warm")
	for i: int in count + 1:
		var t: float = float(i) / float(count)
		var p: Vector3 = a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		if i > 0:
			rod(kit, prev, p, 0.012, string_col, 3)
			var mid: Vector3 = (prev + p) * 0.5 - Vector3.UP * size
			var col: Color = cols_list[(i - 1) % cols_list.size()]
			kit.tri_flat(prev, p, mid, col, side)
			kit.tri_flat(prev, p, mid, col, -side)
		prev = p


## Posts and a top rail from a to b.
static func railing(kit: MeshKit, a: Vector3, b: Vector3, h: float, post_col: Color, rail_col: Color, spacing: float = 0.9, r: float = 0.04) -> void:
	var count: int = maxi(1, int(round(a.distance_to(b) / spacing)))
	for i: int in count + 1:
		var p: Vector3 = a.lerp(b, float(i) / float(count))
		rod(kit, p, p + Vector3.UP * h, r, post_col, 4)
	rod(kit, a + Vector3.UP * h, b + Vector3.UP * h, r * 1.2, rail_col, 5)
	rod(kit, a + Vector3.UP * h * 0.5, b + Vector3.UP * h * 0.5, r * 0.8, rail_col, 4)


## A round railing with posts and rails, open between angles gap0 and gap1.
static func ring_railing(kit: MeshKit, center: Vector3, radius: float, h: float, posts: int, gap0: float, gap1: float, post_col: Color, rail_col: Color, r: float = 0.04) -> void:
	for i: int in posts:
		var a: float = TAU * float(i) / float(posts)
		if a > gap0 and a < gap1:
			continue
		var p: Vector3 = center + Vector3(cos(a), 0.0, sin(a)) * radius
		rod(kit, p, p + Vector3.UP * h, r, post_col, 4)
	var span: float = TAU - (gap1 - gap0)
	var segs: int = maxi(6, int(span * radius))
	arc_tube(kit, center + Vector3.UP * h, radius, gap1, gap0 + TAU, segs, r * 1.2, rail_col, 5)
	arc_tube(kit, center + Vector3.UP * h * 0.5, radius, gap1, gap0 + TAU, segs, r * 0.8, rail_col, 4)


## Steps going up toward local -Z. front_z is the outer edge of the lowest step.
static func stairs(kit: MeshKit, xf: Transform3D, front_z: float, half_w: float, steps: int, rise: float, run: float, col: Color, edge: Color) -> void:
	for i: int in steps:
		var z1: float = front_z - float(i) * run
		var z0: float = z1 - run
		var top: float = rise * float(i + 1)
		GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, top * 0.5, (z0 + z1) * 0.5)), Vector3(half_w, top * 0.5, run * 0.5), col)
		GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, top - 0.01, z1 - 0.03)), Vector3(half_w + 0.04, 0.03, 0.045), edge)


## A flat shape (outline in right, up units) extruded thickness t toward normal.
## The back sits at pos. up is the world direction the shape's up follows.
static func flat_shape(kit: MeshKit, outline: PackedVector2Array, pos: Vector3, normal: Vector3, t: float, col: Color, up: Vector3 = Vector3.UP) -> void:
	var n: Vector3 = normal.normalized()
	var x: Vector3 = up.cross(n).normalized()
	var z: Vector3 = x.cross(n).normalized()
	var pts: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in outline:
		pts.append(Vector2(p.x, -p.y))
	kit.extrude(pts, 0.0, t, col, Transform3D(Basis(x, n, z), pos))


static func star_outline(r_out: float, r_in: float, points: int = 5) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in points * 2:
		var a: float = PI * float(i) / float(points)
		var r: float = r_out if i % 2 == 0 else r_in
		out.append(Vector2(sin(a) * r, cos(a) * r))
	return out


static func star(kit: MeshKit, pos: Vector3, normal: Vector3, r_out: float, thick: float, col: Color, up: Vector3 = Vector3.UP) -> void:
	flat_shape(kit, star_outline(r_out, r_out * 0.45), pos, normal, thick, col, up)


static func heart_outline(r: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in 20:
		var t: float = TAU * float(i) / 20.0
		var x: float = 16.0 * pow(sin(t), 3.0)
		var y: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		out.append(Vector2(x, y) * (r / 16.0))
	return out


## A box from an xf and half size, flat shaded.
static func slab(kit: MeshKit, xf: Transform3D, half: Vector3, col: Color) -> void:
	kit.box(xf, half, col, 0.0)


## A flat disc on the ground plane at height y, one color.
static func disc(kit: MeshKit, center: Vector3, radius: float, sides: int, col: Color) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, center), PackedVector2Array([Vector2(0.0, 0.0), Vector2(radius, 0.0)]), sides, col, false)


## A round stepped base: wide low step, a narrower step, colored rim stripes.
static func round_base(kit: MeshKit, radius: float, sides: int, stripes: PackedColorArray, top: Color, trim: Color) -> float:
	var h0: float = 0.18
	var h1: float = 0.36
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(radius + 0.25, 0.0), Vector2(radius + 0.25, h0), Vector2(radius + 0.1, h0 + 0.04), Vector2(radius - 0.05, h0 + 0.04)]), sides, trim, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, h0 + 0.04, 0.0)), PackedVector2Array([Vector2(radius, 0.0), Vector2(radius, h1 - h0 - 0.04), Vector2(0.0, h1 - h0 - 0.04)]), sides, top, false, 0.0, stripes)
	return h1


## A lamp post with a glowing globe. Returns the globe position.
static func lamp(kit: MeshKit, base: Vector3, h: float, post_col: Color, glow_col: Color) -> Vector3:
	kit.cylinder(base, base + Vector3.UP * h, 0.07, 0.05, 5, post_col, true, true)
	kit.cylinder(base, base + Vector3.UP * 0.35, 0.15, 0.09, 6, post_col, true, true)
	var top: Vector3 = base + Vector3.UP * (h + 0.14)
	kit.sphere(top, 0.17, glow_col, 7, 4, true)
	return top


## A small ticket booth: gloss body, striped awning, glass window, sign board.
## Faces local +Z. Returns the top of the roof.
static func booth(kit: MeshKit, xf: Transform3D, body: Color, roof: Color, awning_a: Color, awning_b: Color, trim: Color) -> void:
	bv(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)), Vector3(0.65, 0.9, 0.6), body)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), Vector3(0.72, 0.05, 0.67), trim)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.61)), Vector3(0.38, 0.26, 0.02), gs("sky"))
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.66)), Vector3(0.42, 0.03, 0.07), trim)
	for i: int in 6:
		var x: float = -0.6 + 0.24 * float(i) + 0.12
		var col: Color = awning_a if i % 2 == 0 else awning_b
		GentleUtil.bx(kit, xf * Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(x, 1.7, 0.78)), Vector3(0.12, 0.03, 0.34), col)
	GentleUtil.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.88, 0.0)), Vector3(0.74, 0.07, 0.7), roof)
	kit.cylinder(xf * Vector3(0.0, 1.95, 0.0), xf * Vector3(0.0, 2.4, 0.0), 0.5, 0.0, 6, roof, true, false)
	bulb(kit, xf * Vector3(0.0, 2.45, 0.0), 0.08, gw("yellow"))


## Moves part meshes. Adds a part that reuses a mesh built earlier, and counts
## its triangles again, so the total stays honest.
static func add_shared_part(result: ModelResult, mesh: ArrayMesh, tris: int, pivot: Transform3D, parent: int, anim: String, axis: Vector3, speed: float, amount: float, phase: float) -> int:
	result.parts.append({
		"mesh": mesh, "pivot": pivot, "parent": parent, "anim": anim,
		"axis": axis, "speed": speed, "amount": amount, "phase": phase,
	})
	result.triangles += tris
	return result.parts.size() - 1


## A flat ring (or disc, with r_in 0) at height y. Faces up, or down when up is false.
static func flat_ring(kit: MeshKit, y: float, r_in: float, r_out: float, sides: int, col: Color, stripes: PackedColorArray = PackedColorArray(), up: bool = true) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	if up:
		prof = PackedVector2Array([Vector2(r_out, y), Vector2(r_in, y)])
	else:
		prof = PackedVector2Array([Vector2(r_in, y), Vector2(r_out, y)])
	kit.lathe(Transform3D.IDENTITY, prof, sides, col, false, 0.0, stripes)


## A box with sharp edges (12 triangles). The kit bevels boxes by default,
## which costs 44, so small parts use this one.
static func bx(kit: MeshKit, xf: Transform3D, half: Vector3, col: Color) -> void:
	kit.box(xf, half, col, 0.0)


## A box with the soft chamfer, for big chunky parts.
static func bv(kit: MeshKit, xf: Transform3D, half: Vector3, col: Color) -> void:
	kit.box(xf, half, col, 0.06, 1)


## A round tube along an arc in the XY plane (a vertical arch facing +Z).
static func arc_xy(kit: MeshKit, center: Vector3, radius: float, a0_deg: float, a1_deg: float, segs: int, tube_r: float, col: Color) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	for i: int in segs + 1:
		var a: float = deg_to_rad(lerpf(a0_deg, a1_deg, float(i) / float(segs)))
		var d: Vector3 = Vector3(cos(a), sin(a), 0.0)
		pts.append(center + d * radius)
		rights.append(d)
		ups.append(Vector3(0.0, 0.0, 1.0))
	kit.sweep(pts, rights, ups, MeshKit.ring_shape(tube_r, 5), Vector2.ZERO, col, true)
