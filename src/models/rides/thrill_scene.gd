# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Scenery pieces that belong to a ride's own place: a sea with waves, rocks,
## a harbor wall, a lighthouse, clouds, a propeller. Used by the ship rides and
## the flip gondola. Everything is built into a kit the caller gives. No shared
## state, so models can build on worker threads.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


static func stone() -> Color:
	return U.matte("#9AA3B5")


static func stone_dark() -> Color:
	return U.matte("#7C879C")


## Deep water as a slab from y 0 to y1.
static func sea_slab(kit: MeshKit, x0: float, z0: float, x1: float, z1: float, y1: float) -> void:
	kit.block(Vector3(x0, 0.0, z0), Vector3(x1, y1, z1), U.matte("#1B6FD1"), 0.12, 1)
	kit.block(Vector3(x0 + 0.5, y1, z0 + 0.5), Vector3(x1 - 0.5, y1 + 0.02, z1 - 0.5), U.matte("#2E8CE6"), 0.0)


## Short white wave crests and a few glints. keep_out holds rectangles (x, z,
## width, depth) that stay free.
static func waves(kit: MeshKit, x0: float, z0: float, x1: float, z1: float, y: float, count: int, seed_v: int, keep_out: Array[Rect2]) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	var foam: Color = U.gloss("#D6F1FF")
	var spark: Color = U.glow("#7FD6FF")
	var placed: int = 0
	var tries: int = 0
	while placed < count and tries < count * 6:
		tries += 1
		var p: Vector2 = Vector2(rng.randf_range(x0 + 0.6, x1 - 0.6), rng.randf_range(z0 + 0.6, z1 - 0.6))
		var blocked: bool = false
		for r: Rect2 in keep_out:
			if r.grow(0.4).has_point(p):
				blocked = true
				break
		if blocked:
			continue
		placed += 1
		var ang: float = rng.randf_range(-0.25, 0.25)
		var len: float = rng.randf_range(0.5, 0.95)
		kit.sphere(Vector3(p.x, y + 0.02, p.y), len, foam, 5, 2, true, Vector3(1.0, 0.13, 0.22), Basis(Vector3.UP, ang))
		if placed % 2 == 0:
			kit.sphere(Vector3(p.x + 0.35, y + 0.015, p.y + 0.4), len * 0.55, foam, 5, 2, true, Vector3(1.0, 0.12, 0.2), Basis(Vector3.UP, ang))
		if placed % 3 == 0:
			kit.sphere(Vector3(p.x - 0.3, y + 0.07, p.y - 0.25), 0.07, spark, 4, 2, false)


## A rock: two or three squashed lumps.
static func rock(kit: MeshKit, at: Vector3, r: float, seed_v: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	kit.sphere(at + Vector3(0.0, r * 0.3, 0.0), r, stone(), 6, 3, false, Vector3(1.2, 0.8, 1.0), Basis(Vector3.UP, rng.randf() * TAU))
	kit.sphere(at + Vector3(r * 0.7, r * 0.15, r * 0.3), r * 0.55, stone_dark(), 5, 3, false, Vector3(1.1, 0.8, 1.0), Basis(Vector3.UP, rng.randf() * TAU))
	kit.sphere(at + Vector3(-r * 0.4, r * 0.7, -r * 0.1), r * 0.5, U.matte("#B3BCCB"), 5, 2, false, Vector3(1.2, 0.6, 1.0), Basis(Vector3.UP, rng.randf() * TAU))
	# Foam where the sea meets it.
	kit.sphere(at + Vector3(0.0, 0.0, 0.0), r * 1.45, U.gloss("#D6F1FF"), 8, 2, true, Vector3(1.0, 0.07, 0.8))


## A harbor wall along x from x0 to x1 at z, with crenellations, a walkway and
## small lamps on top (glow, so it stays visible at night).
static func quay(kit: MeshKit, x0: float, x1: float, z: float, h: float) -> void:
	kit.block(Vector3(x0, 0.0, z - 0.6), Vector3(x1, h, z + 0.6), stone(), 0.1, 1)
	kit.block(Vector3(x0 - 0.05, h - 0.2, z - 0.72), Vector3(x1 + 0.05, h, z + 0.72), U.matte("#B3BCCB"), 0.06, 1)
	var n: int = maxi(int((x1 - x0) / 1.1), 2)
	for i: int in n:
		var x: float = lerpf(x0 + 0.4, x1 - 0.4, float(i) / float(maxi(n - 1, 1)))
		kit.block(Vector3(x - 0.3, h, z + 0.25), Vector3(x + 0.3, h + 0.45, z + 0.7), U.matte("#B3BCCB"), 0.04, 1)
	# Stone courses.
	for k: int in 3:
		kit.block(Vector3(x0 - 0.02, 0.5 + 0.8 * float(k), z + 0.58), Vector3(x1 + 0.02, 0.56 + 0.8 * float(k), z + 0.63), stone_dark(), 0.0)
	var m: int = maxi(int((x1 - x0) / 4.0), 1)
	for j: int in m + 1:
		var lx: float = lerpf(x0 + 0.8, x1 - 0.8, float(j) / float(maxi(m, 1)))
		U.tube(kit, Vector3(lx, h, z - 0.3), Vector3(lx, h + 1.1, z - 0.3), 0.06, 0.05, U.metal("#22305C"), 5, true)
		kit.sphere(Vector3(lx, h + 1.25, z - 0.3), 0.2, U.glow("#FFD02E"), 6, 4, true)


## A striped lighthouse. Returns the y of its lamp room. The beacon is built
## separately by beacon() so that it can be a part of its own.
static func lighthouse(kit: MeshKit, at: Vector3, h: float, r: float) -> float:
	var white: Color = U.gloss("#FFFFFF")
	var red: Color = U.gloss("#F0353F")
	var bands: int = 5
	for i: int in bands:
		var y0: float = h * float(i) / float(bands)
		var y1: float = h * float(i + 1) / float(bands)
		var ra: float = lerpf(r, r * 0.62, float(i) / float(bands))
		var rb: float = lerpf(r, r * 0.62, float(i + 1) / float(bands))
		kit.cylinder(at + Vector3(0.0, y0, 0.0), at + Vector3(0.0, y1, 0.0), ra, rb, 12, red if i % 2 == 0 else white, false, true)
	kit.cylinder(at, at + Vector3(0.0, 0.5, 0.0), r * 1.25, r * 1.1, 12, stone(), true, true)
	var rt: float = r * 0.62
	# Gallery with a rail.
	kit.cylinder(at + Vector3(0.0, h, 0.0), at + Vector3(0.0, h + 0.2, 0.0), rt * 1.7, rt * 1.7, 12, U.metal("#22305C"), true, false)
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0
		var p: Vector3 = at + Vector3(cos(a) * rt * 1.6, h + 0.2, sin(a) * rt * 1.6)
		U.tube(kit, p, p + Vector3(0.0, 0.5, 0.0), 0.04, 0.04, U.metal("#22305C"), 4, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, at + Vector3(0.0, h + 0.7, 0.0)), rt * 1.6, 0.035, U.metal("#22305C"), 12, 4)
	# Lamp room: glass cylinder with a glowing heart, roof and a gold ball.
	kit.cylinder(at + Vector3(0.0, h + 0.2, 0.0), at + Vector3(0.0, h + 1.5, 0.0), rt * 1.05, rt * 1.05, 10, U.glass("#BFEFFF"), false, true)
	for k2: int in 4:
		var a2: float = TAU * float(k2) / 4.0 + 0.4
		U.tube(kit, at + Vector3(cos(a2) * rt * 1.05, h + 0.2, sin(a2) * rt * 1.05), at + Vector3(cos(a2) * rt * 1.05, h + 1.5, sin(a2) * rt * 1.05), 0.04, 0.04, U.metal("#22305C"), 4, false)
	kit.sphere(at + Vector3(0.0, h + 0.85, 0.0), rt * 0.55, U.glow("#FFE066"), 8, 5, true)
	kit.cylinder(at + Vector3(0.0, h + 1.5, 0.0), at + Vector3(0.0, h + 2.1, 0.0), rt * 1.3, 0.05, 12, red, true, true)
	kit.sphere(at + Vector3(0.0, h + 2.15, 0.0), 0.14, U.metal("#F2B134"), 6, 4, true)
	return h + 0.85


## The turning beam of the lighthouse: two glowing fins around the lamp. The
## part origin is the lamp.
static func beacon(kit: MeshKit, r: float) -> void:
	var beam: Color = U.glow("#FFE9A0")
	for s: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(s * r * 0.6, 0.0, 0.0), Vector3(s * (r * 0.6 + 3.4), 0.0, 0.0), 0.08, 0.4, 6, beam, false, true)
		kit.sphere(Vector3(s * (r * 0.6 + 3.45), 0.0, 0.0), 0.4, beam, 6, 4, true, Vector3(0.3, 1.0, 1.0))


## A buoy: a red and white float with a glowing top.
static func buoy(kit: MeshKit, at: Vector3) -> void:
	kit.cylinder(at + Vector3(0.0, 0.0, 0.0), at + Vector3(0.0, 0.5, 0.0), 0.34, 0.26, 8, U.gloss("#F0353F"), true, true)
	kit.cylinder(at + Vector3(0.0, 0.18, 0.0), at + Vector3(0.0, 0.32, 0.0), 0.33, 0.3, 8, U.gloss("#FFFFFF"), false, true)
	U.tube(kit, at + Vector3(0.0, 0.5, 0.0), at + Vector3(0.0, 1.0, 0.0), 0.04, 0.04, U.metal("#22305C"), 4, false)
	kit.sphere(at + Vector3(0.0, 1.08, 0.0), 0.12, U.glow("#FF6B57"), 6, 4, true)


## A barrel.
static func barrel(kit: MeshKit, at: Vector3, col: Color) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, at), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.38, 0.3), Vector2(0.4, 0.5), Vector2(0.38, 0.7), Vector2(0.3, 1.0), Vector2(0.0, 1.0)]), 6, col, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.5, 0.0)), 0.4, 0.03, U.metal("#22305C"), 6, 3)


## A cloud: a cluster of puffs.
static func cloud(kit: MeshKit, at: Vector3, r: float, seed_v: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	var top: Color = U.matte("#F6FAFF")
	var under: Color = U.matte("#CFE0F7")
	kit.sphere(at + Vector3(0.0, r * 0.1, 0.0), r, top, 6, 3, true, Vector3(1.2, 0.8, 1.0))
	for i: int in 2:
		var a: float = TAU * float(i) / 2.0 + rng.randf() * 0.8 + 0.4
		var rr: float = r * rng.randf_range(0.5, 0.75)
		kit.sphere(at + Vector3(cos(a) * r * 0.95, -r * 0.05 + rng.randf() * 0.2, sin(a) * r * 0.8), rr, top if i % 2 == 0 else under, 6, 3, true, Vector3(1.1, 0.8, 1.0))


## A propeller in the XY plane around the origin, three blades with glowing tips.
static func propeller(kit: MeshKit, r: float, blade: Color, tip: Color, hub: Color) -> void:
	kit.sphere(Vector3.ZERO, r * 0.2, hub, 6, 3, true)
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + 0.4
		var b: Basis = Basis(Vector3(0.0, 0.0, 1.0), a)
		kit.box(Transform3D(b, b * Vector3(r * 0.5, 0.0, 0.0)), Vector3(r * 0.4, r * 0.12, 0.025), blade, 0.0)
		kit.sphere(b * Vector3(r * 0.92, 0.0, 0.0), r * 0.12, tip, 4, 2, true)
