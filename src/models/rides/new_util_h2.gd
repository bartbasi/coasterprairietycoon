# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Shared helpers of the second round of ride pack H (whirlwind_tower,
## double_blast, crossfire): storm clouds, zigzag bolts, paint, small ground
## pieces. Pure mesh code. Every color a helper takes already carries its
## finish.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


## Marks the colors of a finished kit as the four paint slots. A slot with
## alpha 0 is left out. Call it last.
static func paint(kit: MeshKit, own: Array[Color]) -> void:
	for slot: int in mini(own.size(), 4):
		if own[slot].a > 0.0:
			kit.paint_color(slot, own[slot])


## A lightning bolt outline (x, y): a zigzag from (0, h/2) down to (0, -h/2),
## w wide at the top and thin at the tip. Same seed, same bolt.
static func zig_outline(h: float, w: float, steps: int, jag: float, seed_value: int) -> PackedVector2Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var mids: PackedVector2Array = PackedVector2Array()
	var widths: PackedFloat32Array = PackedFloat32Array()
	var x: float = 0.0
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		if i > 0 and i < steps:
			var dx: float = jag * (0.5 + rng.randf() * 0.7) * (1.0 if i % 2 == 0 else -1.0)
			x = clampf(x + dx, -jag * 1.2, jag * 1.2)
		elif i == steps:
			x *= 0.5
		mids.append(Vector2(x, h * 0.5 - h * t))
		widths.append(w * lerpf(1.0, 0.12, t))
	var out: PackedVector2Array = PackedVector2Array()
	for i2: int in mids.size():
		out.append(mids[i2] + Vector2(-widths[i2] * 0.5, 0.0))
	for i3: int in range(mids.size() - 1, -1, -1):
		out.append(mids[i3] + Vector2(widths[i3] * 0.5, 0.0))
	return out


## A heap of storm cloud on c (the middle of its flat bottom): a dark ring of
## lumps under a paler second layer and a pale crown, glow balls in the gaps
## underneath. rx is the half width, h the height.
static func cloud(kit: MeshKit, c: Vector3, rx: float, h: float, dark: Color, mid: Color, pale: Color, lit: Color, seed_value: int, lumps: int = 8) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var rl: float = rx * 0.34
	for i: int in lumps:
		var a: float = TAU * (float(i) + rng.randf() * 0.4) / float(lumps)
		var rr: float = rx * (0.55 + rng.randf() * 0.2)
		var p: Vector3 = c + Vector3(cos(a) * rr, h * 0.3 + rng.randf() * h * 0.08, sin(a) * rr)
		kit.sphere(p, rl * (0.9 + rng.randf() * 0.3), dark, 9, 5, true, Vector3(1.0, 0.82, 1.0))
	for j: int in maxi(lumps - 2, 3):
		var a2: float = TAU * (float(j) + 0.5) / float(maxi(lumps - 2, 3)) + 0.3
		var rr2: float = rx * (0.3 + rng.randf() * 0.12)
		var p2: Vector3 = c + Vector3(cos(a2) * rr2, h * 0.58, sin(a2) * rr2)
		kit.sphere(p2, rl * (0.95 + rng.randf() * 0.25), mid, 9, 5, true, Vector3(1.0, 0.85, 1.0))
	kit.sphere(c + Vector3(0.0, h * 0.74, 0.0), rl * 1.15, pale, 9, 5, true, Vector3(1.0, 0.8, 1.0))
	for k: int in 3:
		var a3: float = TAU * float(k) / 3.0 + 0.5
		kit.sphere(c + Vector3(cos(a3) * rx * 0.5, h * 0.12, sin(a3) * rx * 0.5), rl * 0.42, lit, 6, 4)


## A cross-section of a ground tile: a block with a lighter lip, for fences,
## sleepers and the like (centered at p, turned by yaw).
static func slab(kit: MeshKit, p: Vector3, yaw: float, half: Vector3, col: Color, r: float = 0.05) -> void:
	kit.box(Transform3D(Basis(Vector3.UP, yaw), p), half, col, r)


## A cylinder lying on the ground along dir, for hay bales, drums and logs.
static func lying(kit: MeshKit, p: Vector3, dir: Vector3, length: float, r: float, col: Color, sides: int = 8) -> void:
	var d: Vector3 = dir.normalized() * length * 0.5
	kit.cylinder(p - d, p + d, r, r, sides, col, true, true)
