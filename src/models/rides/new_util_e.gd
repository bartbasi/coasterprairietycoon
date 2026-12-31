# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Helpers shared by the rides of pack E (dock_crane, half_pipe_surf,
## storm_chasers, lantern_wheel, gravity_garden, orbit_works): extra colors,
## a lattice mast, a gull, a paint helper and a pose function for the checks.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")

const WOOD: String = "#A0613B"
const WOOD_L: String = "#D9975A"
const STONE: String = "#E9DCCB"
const STONE_D: String = "#BFAE9C"
const SAND: String = "#F7DFA6"
const LEAF: String = "#3FAE4B"
const LEAF_L: String = "#7BD35A"
const LEAF_D: String = "#23803F"
const BRASS: String = "#E0A63A"
const COPPER: String = "#D2703A"
const STORM: String = "#5A6894"
const STORM_D: String = "#2E3A6A"


## Moving water: the finish code 0 of the shared material.
static func water(hex: String = "#38B6FF") -> Color:
	var c: Color = U.lin(hex)
	return Color(c.r, c.g, c.b, 0.0)


## A gull standing at p, turned by yaw. About 0.5 m long at scale 1.
static func gull(kit: MeshKit, p: Vector3, yaw: float, s: float = 1.0) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	var white: Color = U.gloss(U.WHITE)
	var grey: Color = U.gloss("#9AA6C8")
	var beak: Color = U.gloss(U.ORANGE)
	U.ball(kit, p + b * Vector3(0.0, 0.24, 0.0) * s, 0.2 * s, white, 7, 4, Vector3(0.8, 0.85, 1.35))
	U.ball(kit, p + b * Vector3(0.0, 0.42, -0.2) * s, 0.1 * s, white, 6, 3)
	kit.box(Transform3D(b, p + b * Vector3(0.0, 0.41, -0.33) * s), Vector3(0.025, 0.02, 0.06) * s, beak, 0.0)
	for sx: float in [-1.0, 1.0]:
		var w0: Vector3 = p + b * Vector3(sx * 0.12, 0.3, 0.05) * s
		kit.tri_flat(w0, w0 + b * Vector3(sx * 0.18, 0.05, 0.25) * s, w0 + b * Vector3(sx * 0.1, 0.0, 0.35) * s, grey, Vector3.UP)
		kit.tri_flat(w0, w0 + b * Vector3(sx * 0.18, 0.05, 0.25) * s, w0 + b * Vector3(sx * 0.1, 0.0, 0.35) * s, grey, Vector3.DOWN)
		U.tube(kit, p + b * Vector3(sx * 0.06, 0.0, 0.0) * s, p + b * Vector3(sx * 0.06, 0.16, 0.0) * s, 0.015 * s, 0.015 * s, beak, 4, false)


## A square lattice mast from a to b. Half widths h0 at a and h1 at b.
static func lattice(kit: MeshKit, a: Vector3, b: Vector3, h0: float, h1: float, bays: int, leg: Color, brace: Color, leg_r: float = 0.11, brace_r: float = 0.055) -> void:
	var up: Vector3 = (b - a).normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var rt: Vector3 = ref.cross(up).normalized()
	var fw: Vector3 = up.cross(rt).normalized()
	var corners: Array[Vector2] = [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]
	var rings: Array[PackedVector3Array] = []
	for i: int in bays + 1:
		var t: float = float(i) / float(bays)
		var c: Vector3 = a.lerp(b, t)
		var h: float = lerpf(h0, h1, t)
		var ring: PackedVector3Array = PackedVector3Array()
		for k: int in 4:
			ring.append(c + rt * corners[k].x * h + fw * corners[k].y * h)
		rings.append(ring)
	for i: int in bays:
		for k: int in 4:
			var k1: int = (k + 1) % 4
			U.tube(kit, rings[i][k], rings[i + 1][k], leg_r, leg_r, leg, 5, false)
			U.tube(kit, rings[i + 1][k], rings[i + 1][k1], brace_r, brace_r, brace, 4, false)
			if (i + k) % 2 == 0:
				U.tube(kit, rings[i][k], rings[i + 1][k1], brace_r, brace_r, brace, 4, false)
			else:
				U.tube(kit, rings[i][k1], rings[i + 1][k], brace_r, brace_r, brace, 4, false)


## Marks the four paint slots of a finished kit. cols: Main, Second, Trim, Base
## (each a finished color as used in the kit).
static func paint(kit: MeshKit, cols: Array[Color], light_mask: int = 0) -> void:
	for slot: int in cols.size():
		kit.paint_color(slot, cols[slot], (light_mask >> slot) & 1 == 1)


## Where a seat is in model space for a pose of the ride: parts walked the way
## the renderer walks them. t is seconds into a run at full strength, p the
## share of the run (0 to 1) for "tilt" parts. Returns one transform per part.
static func pose(res: ModelResult, t: float, p: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in res.parts.size():
		var part: Dictionary = res.parts[i]
		var axis: Vector3 = part.get("axis", Vector3.UP)
		axis = axis.normalized() if axis.length_squared() > 1e-6 else Vector3.UP
		var speed: float = float(part.get("speed", 1.0))
		var amount: float = float(part.get("amount", 1.0))
		var phase: float = float(part.get("phase", 0.0))
		var anim: Transform3D = Transform3D.IDENTITY
		match str(part.get("anim", "")):
			"spin":
				anim.basis = Basis(axis, fposmod(speed * t, TAU))
			"swing":
				anim.basis = Basis(axis, amount * sin(TAU * (speed * t + phase)))
			"bob", "slide":
				anim.origin = axis * amount * sin(TAU * (speed * t + phase))
			"lift":
				anim.origin = axis * amount * 0.5
			"tilt":
				anim.basis = Basis(axis, amount * tilt_share(p, speed, phase))
		var pivot: Transform3D = part.get("pivot", Transform3D.IDENTITY)
		var local: Transform3D = pivot * anim
		var parent: int = int(part.get("parent", -1))
		if parent >= 0:
			local = out[parent] * local
		out.append(local)
	return out


## The share of a "tilt" part's angle at p of the run: a copy of the renderer's
## curve (RideView.tilt_share), for the checks.
static func tilt_share(p: float, rise: float, phase: float) -> float:
	var r: float = clampf(absf(rise), 0.02, (0.86 - 0.04) * 0.5)
	var shift: float = clampf(phase, 0.0, 1.0) * 0.1
	var up: float = smoothstep(0.04 + shift, 0.04 + shift + r, p)
	var down: float = smoothstep(0.86 + shift - r, 0.86 + shift, p)
	return up * (1.0 - down)


## A typed color list from a literal.
static func cl(list: Array) -> Array[Color]:
	var out: Array[Color] = []
	for c: Variant in list:
		out.append(c as Color)
	return out


## Gives every part without an "idle" key one. The renderer skips any part that
## carries a seat, so only the decorations move while the ride waits.
static func idle_all(res: ModelResult, amount: float = 0.6) -> void:
	for part: Dictionary in res.parts:
		if not part.has("idle"):
			part["idle"] = amount


## A flat gear outline in the XY plane with the given teeth.
static func gear_outline(r_root: float, r_tip: float, teeth: int) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var step: float = TAU / float(teeth)
	for i: int in teeth:
		var a: float = step * float(i)
		for p: Vector2 in [Vector2(-0.32, r_root), Vector2(-0.16, r_tip), Vector2(0.16, r_tip), Vector2(0.32, r_root)]:
			var ang: float = a + p.x * step
			out.append(Vector2(cos(ang), sin(ang)) * p.y)
	return out
