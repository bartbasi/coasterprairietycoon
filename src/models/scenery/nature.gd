# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Small nature and farm pieces: reeds, driftwood, a rowing boat pulled up on
## the bank and a hay cart. Origin at the middle of the footprint on the
## ground, front +Z. Reeds sway in the wind (they are plants for the scenery
## view); the rest stand still.

const K = preload("res://src/models/scenery/scenery_kit.gd")


static func build(id: String, _style: ModelStyle, _params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	match id:
		"reeds":
			_reeds(kit)
		"driftwood":
			_driftwood(kit)
		"rowing_boat":
			_rowing_boat(kit)
		"hay_cart":
			_hay_cart(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _reeds(kit: MeshKit) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 404
	# A mud and moss base.
	K.blob(kit, Vector3(0.0, 0.05, 0.0), 0.7, K.mt("#6E8F4E"), 8, Vector3(1.3, 0.25, 1.1), 8, 4, 0.1)
	var greens: Array[String] = ["leaf_mid", "leaf", "leaf_light", "leaf_dark"]
	for i: int in 16:
		var a: float = rng.randf() * TAU
		var r: float = 0.1 + rng.randf() * 0.6
		var base: Vector3 = Vector3(cos(a) * r, 0.0, sin(a) * r)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var h: float = 1.2 + rng.randf() * 0.9
		K.frond(kit, base, out, 0.15 + rng.randf() * 0.4, 0.06, h, 0.35 + rng.randf() * 0.3, K.mt(greens[i % 4]), K.mt("leaf_light"), 3)
	# Cattails: a thin stem and a brown sausage head.
	for k: int in 5:
		var a2: float = float(k) * 1.3 + 0.4
		var r2: float = 0.2 + 0.12 * float(k % 3)
		var p: Vector3 = Vector3(cos(a2) * r2, 0.0, sin(a2) * r2)
		var top: Vector3 = p + Vector3(cos(a2) * 0.08, 1.45 + 0.15 * float(k % 3), sin(a2) * 0.08)
		kit.cylinder(p, top, 0.025, 0.018, 4, K.mt("leaf"), false, false)
		kit.capsule(top - Vector3(0.0, 0.18, 0.0), top + Vector3(0.0, 0.14, 0.0), 0.06, K.mt("trunk_dark"), 6, 2)
		kit.cylinder(top + Vector3(0.0, 0.16, 0.0), top + Vector3(0.0, 0.34, 0.0), 0.015, 0.005, 3, K.mt("leaf_light"), false, false)


static func _driftwood(kit: MeshKit) -> void:
	var silver: Color = K.mt("#E2CFA8")
	var dark: Color = K.mt("#A98B62")
	# Sand and pebbles.
	K.blob(kit, Vector3(0.0, 0.03, 0.0), 0.9, K.mt("#F0DFB4"), 3, Vector3(1.3, 0.12, 1.0), 9, 3, 0.05)
	# Three weathered logs, one with a root fan.
	var logs: Array = [
		[Vector3(-0.55, 0.3, 0.0), Vector3(0.8, 0.22, 0.25), 0.2],
		[Vector3(-0.3, 0.45, -0.3), Vector3(0.7, 0.25, 0.3), 0.14],
		[Vector3(0.2, 0.15, 0.45), Vector3(-0.6, 0.15, 0.6), 0.12],
	]
	for l: Array in logs:
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var r: float = l[2]
		kit.capsule(a, b, r, silver, 7, 2)
		var mid: Vector3 = (a + b) * 0.5
		kit.capsule(a.lerp(b, 0.15) + Vector3(0.0, 0.0, 0.0), a.lerp(b, 0.15) + Vector3(0.1, 0.35, 0.12), r * 0.35, dark, 5, 2)
		kit.sphere(mid + Vector3(0.0, r * 0.7, 0.0), r * 0.5, dark, 5, 3, true, Vector3(1.6, 0.4, 1.0))
	# Gnarled roots.
	var root_base: Vector3 = Vector3(-0.6, 0.3, 0.0)
	for k: int in 4:
		var ang: float = 2.4 + float(k) * 0.55
		var tip: Vector3 = root_base + Vector3(cos(ang) * 0.5, 0.4 + 0.15 * float(k % 2), sin(ang) * 0.5)
		kit.cylinder(root_base, tip, 0.09, 0.025, 5, dark, false, true)
	# A shell, pebbles and a tuft of beach grass.
	kit.sphere(Vector3(0.6, 0.08, 0.7), 0.1, K.mt("pink_light"), 6, 3, true, Vector3(1.2, 0.5, 1.0))
	for p: Vector3 in [Vector3(-0.8, 0.05, 0.6), Vector3(0.9, 0.05, -0.5), Vector3(0.4, 0.04, -0.8)]:
		kit.sphere(p, 0.1, K.mt("stone"), 5, 3, true, Vector3(1.3, 0.6, 1.0))
	for i: int in 5:
		var a3: float = float(i) * 1.2
		K.frond(kit, Vector3(0.8, 0.0, 0.2), Vector3(cos(a3), 0.0, sin(a3)), 0.4, 0.04, 0.5, 0.2, K.mt("leaf_light"), K.mt("#E6D88A"), 2)


static func _rowing_boat(kit: MeshKit) -> void:
	# Sand, a stake with a rope.
	K.blob(kit, Vector3(0.0, 0.03, 0.0), 1.0, K.mt("#EAD6A0"), 5, Vector3(1.4, 0.1, 1.3), 10, 3, 0.05)
	var st: int = kit.size()
	_hull(kit)
	# Seats, an oar laid across, a ring on the bow.
	for z: float in [-0.5, 0.35]:
		kit.block(Vector3(-0.55, 0.38, z - 0.1), Vector3(0.55, 0.45, z + 0.1), K.mt("#D9A66B"), 0.01)
	kit.cylinder(Vector3(-0.9, 0.5, 0.2), Vector3(0.9, 0.62, 0.1), 0.035, 0.035, 5, K.mt("#D9A66B"), true, false)
	kit.block(Vector3(0.85, 0.55, -0.02), Vector3(1.25, 0.65, 0.3), K.mt("#D9A66B"), 0.01)
	K.torus(kit, Vector3(0.0, 0.58, 1.3), 0.08, 0.025, K.me("gold"), Vector3.RIGHT, 8, 4)
	# Heel the boat a little and turn it on the sand.
	kit.transform_from(st, Transform3D(Basis(Vector3.UP, 2.3).scaled(Vector3.ONE * 1.2) * Basis(Vector3.BACK, 0.06), Vector3(0.0, 0.12, 0.0)))
	# Second oar on the sand.
	kit.cylinder(Vector3(1.0, 0.07, -1.1), Vector3(1.4, 0.07, 0.9), 0.035, 0.035, 5, K.mt("#D9A66B"), true, false)
	kit.block(Vector3(1.28, 0.03, 0.55), Vector3(1.5, 0.1, 1.05), K.mt("#D9A66B"), 0.0)
	kit.cylinder(Vector3(-1.4, 0.0, 1.2), Vector3(-1.4, 0.55, 1.2), 0.05, 0.05, 5, K.mt("trunk_dark"), true, false)
	kit.sphere(Vector3(-1.4, 0.57, 1.2), 0.07, K.me("gold"), 5, 3, true)


## The hull: sections along Z, each a half round, pinched to a point at the bow
## and the stern. Outer skin, inner skin, and the rim between them.
static func _hull(kit: MeshKit) -> void:
	var n: int = 10
	var prof: int = 5
	var half_len: float = 1.35
	var outer: Array = []
	var inner: Array = []
	for i: int in n + 1:
		var t: float = float(i) / float(n)
		var z: float = lerpf(-half_len, half_len, t)
		var w: float = 0.62 * pow(sin(PI * t), 0.55)
		var yg: float = 0.62 + 0.3 * pow(absf(t - 0.5) * 2.0, 2.0)
		var y0: float = 0.12 + 0.08 * pow(absf(t - 0.5) * 2.0, 2.0)
		var o: Array[Vector3] = []
		var inn: Array[Vector3] = []
		for k: int in prof:
			var u: float = float(k) / float(prof - 1)
			var x: float = -w * cos(u * PI)
			var y: float = yg - (yg - y0) * sin(u * PI)
			o.append(Vector3(x, y, z))
			var wi: float = maxf(w - 0.06, 0.0)
			inn.append(Vector3(-wi * cos(u * PI), yg - (yg - y0 - 0.05) * sin(u * PI) , z))
		outer.append(o)
		inner.append(inn)
	for i2: int in n:
		for k2: int in prof - 1:
			var a: Vector3 = outer[i2][k2]
			var b: Vector3 = outer[i2 + 1][k2]
			var c: Vector3 = outer[i2 + 1][k2 + 1]
			var d: Vector3 = outer[i2][k2 + 1]
			var mid: Vector3 = (a + b + c + d) * 0.25
			var out_hint: Vector3 = Vector3(mid.x, mid.y - 0.45, 0.0)
			var col: Color = K.gl("royal")
			if k2 == 0 or k2 == prof - 2:
				col = K.gl("warm_white")
			elif k2 == 1 or k2 == prof - 3:
				col = K.gl("sky") if i2 % 2 == 0 else K.gl("mint")
			kit.quad_flat(a, b, c, d, col, out_hint)
			var ia: Vector3 = inner[i2][k2]
			var ib: Vector3 = inner[i2 + 1][k2]
			var ic: Vector3 = inner[i2 + 1][k2 + 1]
			var id2: Vector3 = inner[i2][k2 + 1]
			var imid: Vector3 = (ia + ib + ic + id2) * 0.25
			kit.quad_flat(ia, ib, ic, id2, K.mt("#C98F55"), Vector3(-imid.x, 0.5 - imid.y, 0.0) + Vector3(0.0, 1.0, 0.0))
	# Rim along both sides.
	for i3: int in n:
		for kk: int in [0, prof - 1]:
			kit.quad_flat(outer[i3][kk], outer[i3 + 1][kk], inner[i3 + 1][kk], inner[i3][kk], K.mt("trunk_dark"), Vector3.UP)
	# Keel strip.
	for i4: int in n:
		var ka: Vector3 = (outer[i4][2] as Vector3) - Vector3(0.0, 0.03, 0.0)
		var kb: Vector3 = (outer[i4 + 1][2] as Vector3) - Vector3(0.0, 0.03, 0.0)
		kit.cylinder(ka, kb, 0.04, 0.04, 4, K.mt("trunk_dark"), false, false)


static func _hay_cart(kit: MeshKit) -> void:
	var wood: Color = K.mt("#B97A47")
	var dark: Color = K.mt("trunk_dark")
	# Bed with side rails and end boards.
	kit.block(Vector3(-0.75, 0.62, -1.25), Vector3(0.75, 0.74, 1.25), dark, 0.02)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.15, -0.4, 0.4, 1.15]:
			kit.block(Vector3(sx * 0.75 - 0.05, 0.74, z - 0.05), Vector3(sx * 0.75 + 0.05, 1.45, z + 0.05), wood, 0.0)
		for y: float in [0.85, 1.12, 1.38]:
			kit.block(Vector3(sx * 0.75 - 0.04, y, -1.2), Vector3(sx * 0.75 + 0.04, y + 0.1, 1.2), wood, 0.0)
	for y2: float in [0.85, 1.12, 1.38]:
		kit.block(Vector3(-0.75, y2, -1.24), Vector3(0.75, y2 + 0.1, -1.16), wood, 0.0)
	# Wheels on an axle, turned to face sideways.
	kit.cylinder(Vector3(-1.0, 0.6, 0.0), Vector3(1.0, 0.6, 0.0), 0.06, 0.06, 5, dark, false, false)
	for sx2: float in [-1.0, 1.0]:
		var wk: MeshKit = MeshKit.new()
		K.wheel(wk, Vector3.ZERO, 0.6, 0.12, K.gl("coral"), K.me("gold"), 8)
		kit.append_kit(wk, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx2 * 0.92, 0.6, 0.0)))
	# Shafts resting on the ground ahead.
	for sx3: float in [-0.5, 0.5]:
		K.beam(kit, Vector3(sx3, 0.7, 0.9), Vector3(sx3 * 0.8, 0.14, 1.85), 0.05, wood)
	kit.block(Vector3(-0.55, 0.1, 1.8), Vector3(0.55, 0.18, 1.88), wood, 0.0)
	# Hay piled high, a few loose stalks and a fork stuck in it.
	var hay: Array[String] = ["#F2C14E", "#E8B13C", "#F7D36B"]
	var pile: Array = [
		[Vector3(0.0, 1.5, 0.0), 0.85, Vector3(0.95, 0.9, 1.5)],
		[Vector3(-0.15, 1.95, -0.3), 0.6, Vector3(1.0, 0.8, 1.2)],
		[Vector3(0.25, 1.85, 0.55), 0.5, Vector3(1.0, 0.8, 1.0)],
		[Vector3(0.0, 1.3, 1.05), 0.45, Vector3(1.0, 0.7, 0.9)],
	]
	for i: int in pile.size():
		K.blob(kit, pile[i][0], pile[i][1], K.mt(hay[i % 3]), 60 + i, pile[i][2], 9, 5, 0.12, -0.2, 0.18)
	kit.cylinder(Vector3(0.45, 1.5, 0.3), Vector3(0.75, 2.9, 0.0), 0.03, 0.03, 4, wood, false, false)
	for tx: float in [-0.1, 0.0, 0.1]:
		kit.cylinder(Vector3(0.45 + tx * 0.5, 1.5, 0.3), Vector3(0.45 + tx * 0.5 + tx * 0.2, 1.1, 0.35), 0.015, 0.012, 3, K.me("navy"), false, false)
	# A round bale and two square bales beside the cart.
	var bale: MeshKit = MeshKit.new()
	bale.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.4), Vector2(0.48, -0.4), Vector2(0.5, -0.3), Vector2(0.5, 0.3), Vector2(0.48, 0.4), Vector2(0.0, 0.4)]), 10, K.mt("#E8B13C"), true)
	bale.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.51, -0.2), Vector2(0.51, -0.14)]), 10, K.mt("#B97A47"), false)
	bale.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.51, 0.14), Vector2(0.51, 0.2)]), 10, K.mt("#B97A47"), false)
	kit.append_kit(bale, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.3), Vector3(-1.45, 0.5, -0.7)))
	for z2: float in [0.35, 1.1]:
		kit.block(Vector3(-1.75, 0.0, z2 - 0.25), Vector3(-1.2, 0.35, z2 + 0.25), K.mt("#F2C14E"), 0.03)
		kit.block(Vector3(-1.76, 0.1, z2 - 0.26), Vector3(-1.19, 0.14, z2 + 0.26), K.mt("#B97A47"), 0.0)
		kit.block(Vector3(-1.76, 0.22, z2 - 0.26), Vector3(-1.19, 0.26, z2 + 0.26), K.mt("#B97A47"), 0.0)
	kit.block(Vector3(-1.7, 0.35, 0.5), Vector3(-1.25, 0.7, 0.95), K.mt("#E8B13C"), 0.03)
