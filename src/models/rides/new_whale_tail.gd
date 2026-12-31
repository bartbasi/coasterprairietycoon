# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Whale Tail, 5 by 4 tiles, 12 m. A great blue whale rises from a rolling sea.
## Its tail curls up out of the water and ends in broad flukes where 24 riders
## sit in two rows; the tail sweeps up and down. The blow hole sprays, the
## waves roll, a gull rests on its back. Palette: deep and royal blue, a
## cream belly, sky blue sea, white foam, with gold and coral touches.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const C: GDScript = preload("res://src/models/rides/new_util_c.gd")

const SEA_HX: float = 9.9
const SEA_HZ: float = 7.7
const SEA_TOP: float = 0.5
const PIVOT: Vector3 = Vector3(1.8, 2.25, 0.0)
const SWING: float = 0.34
## Whale stations along X: x, radius, height of the middle line.
const STATIONS: Array = [
	[-9.5, 0.25, 1.55], [-9.15, 1.1, 1.75], [-8.4, 2.0, 1.95], [-7.0, 2.75, 2.1], [-5.0, 3.1, 2.2],
	[-3.0, 3.0, 2.25], [-1.0, 2.5, 2.3], [0.6, 1.9, 2.3], [1.8, 1.45, 2.25],
]
## The curve of the tail stalk in the tail's frame: x, y, radius.
const STALK: Array = [[0.0, 0.0, 1.45], [1.0, 0.5, 1.3], [1.8, 1.5, 1.1], [2.4, 2.8, 0.9], [2.7, 4.0, 0.75], [2.8, 5.0, 0.65]]
## The fluke deck outline (x, z) of the right half, from the middle leading edge.
const FLUKE: Array = [[-1.7, 0.0], [-1.7, 3.4], [-1.0, 5.0], [0.4, 5.7], [2.0, 5.8], [2.6, 4.6], [3.0, 3.0], [2.9, 1.4], [2.5, 0.5], [2.2, 0.0]]


static func _pnt(k: MeshKit) -> void:
	C.paint(k, U.gloss(C.DEEP), U.gloss(U.WHITE), U.metal(U.GOLD), U.gloss(U.SKY))


## A point on the whale's skin at x and angle phi round the body (0 is the
## right side, +Y up).
static func _skin(x: float, phi: float, grow: float = 1.0) -> Vector3:
	var r: float = 0.25
	var cy: float = 1.55
	for i: int in STATIONS.size() - 1:
		var a: Array = STATIONS[i]
		var b: Array = STATIONS[i + 1]
		if x >= float(a[0]) and x <= float(b[0]):
			var t: float = smoothstep(0.0, 1.0, (x - float(a[0])) / (float(b[0]) - float(a[0])))
			r = lerpf(float(a[1]), float(b[1]), t)
			cy = lerpf(float(a[2]), float(b[2]), t)
			break
	return Vector3(x, cy + 0.9 * r * sin(phi) * grow, r * cos(phi) * grow)


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_sea(kit)
	_dock(kit)
	_water_dress(kit)
	_lighthouse(kit)
	_body(kit)
	_face(kit)
	_pnt(kit)
	# Rolling waves.
	for g: int in 2:
		var wk: MeshKit = MeshKit.new()
		_waves(wk, g)
		_pnt(wk)
		ContentUtil.add_part(result, wk, Transform3D(Basis.IDENTITY, Vector3.ZERO), -1, "bob", Vector3.UP, 0.33 + 0.07 * float(g), 0.28, 0.5 * float(g))
	# The blow hole spray.
	var sp: MeshKit = MeshKit.new()
	_spray(sp)
	_pnt(sp)
	var top: Vector3 = _skin(-4.3, PI * 0.5)
	ContentUtil.set_idle(result, ContentUtil.add_part(result, sp, Transform3D(Basis.IDENTITY, top + Vector3(0.0, 0.05, 0.0)), -1, "bob", Vector3.UP, 0.8, 0.5, 0.0), 1)
	# The tail with its flukes and riders.
	var tk: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = _tail(tk)
	_pnt(tk)
	var tail_i: int = ContentUtil.add_part(result, tk, Transform3D(Basis.IDENTITY, PIVOT), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.22, SWING, 0.0)
	for s: Transform3D in seats:
		ContentUtil.add_seat(result, tail_i, s)
	result.lights = [Vector3(-7.4, 3.0, 2.6), Vector3(-7.4, 3.0, -2.6), Vector3(-4.3, 7.0, 0.0), Vector3(0.0, 2.5, 6.4)]
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- sea and dock

static func _sea(kit: MeshKit) -> void:
	var white: Color = U.gloss(U.WHITE)
	kit.block(Vector3(-SEA_HX, 0.0, -SEA_HZ), Vector3(SEA_HX, 0.3, SEA_HZ), white, 0.1, 1)
	kit.block(Vector3(-SEA_HX + 0.2, 0.3, -SEA_HZ + 0.2), Vector3(SEA_HX - 0.2, SEA_TOP, SEA_HZ - 0.2), U.gloss(U.SKY), 0.0)
	var bc: Array[Color] = [U.glow(U.SKY), U.glow(U.WHITE)]
	for x: float in [-SEA_HX - 0.02, SEA_HX + 0.02]:
		U.bulb_row(kit, Vector3(x, 0.16, -SEA_HZ + 0.3), Vector3(x, 0.16, SEA_HZ - 0.3), 8, 0.08, bc)
	U.bulb_row(kit, Vector3(-SEA_HX + 0.3, 0.16, -SEA_HZ - 0.02), Vector3(SEA_HX - 0.3, 0.16, -SEA_HZ - 0.02), 14, 0.08, bc)


static func _dock(kit: MeshKit) -> void:
	var wood: Color = U.matte(C.BROWN)
	var wood2: Color = U.matte(C.SAND)
	var gold: Color = U.metal(U.GOLD)
	var z0: float = 5.3
	for i: int in 19:
		var x0: float = -SEA_HX + 0.2 + float(i) * 1.0
		kit.block(Vector3(x0, SEA_TOP, z0), Vector3(x0 + 0.96, SEA_TOP + 0.22, SEA_HZ - 0.1), wood if i % 2 == 0 else U.tone(wood, 0.1), 0.0)
	# Rail along the sea side of the dock, posts with caps, two life rings.
	U.railing(kit, Vector3(-SEA_HX + 0.5, SEA_TOP + 0.22, z0 + 0.1), Vector3(SEA_HX - 0.5, SEA_TOP + 0.22, z0 + 0.1), 0.85, U.gloss(U.WHITE), U.gloss(U.RED), 1.6)
	for x: float in [-6.0, 6.0]:
		var ring: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, SEA_TOP + 0.9, z0 + 0.18))
		var rc: PackedColorArray = PackedColorArray([U.gloss(U.RED), U.gloss(U.WHITE)])
		kit.torus(ring, 0.34, 0.1, U.gloss(U.RED), 12, 4, rc)
	# Steps, bollards and lamps at the front.
	U.stairs(kit, Vector3(0.0, 0.0, SEA_HZ + 0.9), 0.0, 3.0, 3, 0.24, 0.5, wood, U.gloss(U.WHITE))
	for x2: float in [-8.2, -2.2, 2.2, 8.2]:
		U.tube(kit, Vector3(x2, SEA_TOP + 0.22, 6.9), Vector3(x2, SEA_TOP + 0.65, 6.9), 0.16, 0.14, U.matte(U.NAVY), 6, true)
		U.ball(kit, Vector3(x2, SEA_TOP + 0.7, 6.9), 0.17, gold, 6, 4)
	for x3: float in [-4.6, 4.6]:
		U.lamp(kit, Vector3(x3, SEA_TOP + 0.22, 6.5), 2.4, gold, U.glow(U.SUN))
	var flags: Array[Color] = [U.gloss(U.RED), U.gloss(U.WHITE), U.gloss(U.SUN), U.gloss(U.SKY)]
	U.bunting(kit, Vector3(-4.6, SEA_TOP + 2.7, 6.5), Vector3(4.6, SEA_TOP + 2.7, 6.5), 0.6, 12, 0.5, flags, U.matte(U.WARM))
	# A starfish and a bucket on the dock.
	U.star(kit, Vector3(6.6, SEA_TOP + 0.26, 6.2), 0.36, 0.17, 0.06, U.gloss(U.CORAL), 0.0, 5, 0.0)
	var bucket: Vector3 = Vector3(-6.7, SEA_TOP + 0.22, 6.2)
	kit.lathe(Transform3D(Basis.IDENTITY, bucket), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.22, 0.0), Vector2(0.3, 0.4), Vector2(0.0, 0.4)]), 8, U.gloss(U.SUN), false)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, 0.0), bucket + Vector3(0.0, 0.4, 0.0)), 0.3, 0.03, U.metal(U.WARM), 8, 3)


# ---------------------------------------------------------------- the whale

static func _body(kit: MeshKit) -> void:
	var n: int = 14
	var rings: Array[PackedVector3Array] = []
	for st: Array in STATIONS:
		var ring: PackedVector3Array = PackedVector3Array()
		for k: int in n:
			var p: Vector3 = _skin(float(st[0]), TAU * float(k) / float(n))
			p.y = maxf(p.y, 0.3)
			ring.append(p)
		rings.append(ring)
	var cols: PackedColorArray = PackedColorArray()
	var back: Color = U.gloss(C.DEEP)
	var side: Color = U.gloss(U.ROYAL)
	var belly: Color = U.gloss("#F2E9D2")
	var belly2: Color = U.gloss("#BFE3FF")
	for k2: int in n:
		var s: float = sin(TAU * (float(k2) + 0.5) / float(n))
		if s > 0.45:
			cols.append(back)
		elif s > -0.3:
			cols.append(side)
		else:
			cols.append(belly if k2 % 2 == 0 else belly2)
	U.loft(kit, rings, cols, Vector3.ZERO, false, false, true)
	# Pectoral fins, one each side, drooping and swept back.
	for sd: float in [-1.0, 1.0]:
		var root: Vector3 = _skin(-5.9, -0.4)
		var outline: PackedVector2Array = PackedVector2Array()
		for p: Array in [[0.0, 0.0], [0.3, 1.1], [1.4, 2.7], [2.6, 3.4], [2.4, 2.3], [1.7, 1.0], [1.2, 0.0]]:
			outline.append(Vector2(float(p[0]), float(p[1]) * sd))
		kit.extrude(outline, -0.15, 0.15, U.gloss(U.ROYAL), Transform3D(Basis(Vector3.RIGHT, 0.36 * sd), Vector3(root.x - 0.2, root.y + 0.3, root.z * sd - sd * 0.3)))
	# A small dorsal bump near the tail.
	var d: Vector3 = _skin(-0.2, PI * 0.5)
	C.ell(kit, d + Vector3(0.0, -0.1, 0.0), 0.7, 0.55, 0.28, U.gloss(C.DEEP), 8, 5)
	# The blow hole: a dark ring and a gull on the back.
	var bh: Vector3 = _skin(-4.3, PI * 0.5)
	U.torus(kit, Transform3D(Basis.IDENTITY, bh + Vector3(0.0, 0.02, 0.0)), 0.3, 0.1, U.matte(U.NAVY), 10, 4)
	var g: Vector3 = _skin(-2.4, PI * 0.5) + Vector3(0.0, 0.0, 0.9)
	C.ell(kit, g + Vector3(0.0, 0.22, 0.0), 0.2, 0.18, 0.34, U.gloss(U.WHITE), 8, 5)
	U.ball(kit, g + Vector3(0.0, 0.5, -0.28), 0.12, U.gloss(U.WHITE), 7, 4)
	C.tri2(kit, g + Vector3(0.0, 0.48, -0.38), g + Vector3(0.0, 0.44, -0.38), g + Vector3(0.0, 0.46, -0.6), U.gloss(U.ORANGE))
	U.ball(kit, g + Vector3(0.1, 0.54, -0.31), 0.03, U.matte(U.NAVY), 4, 3)
	for s: float in [-1.0, 1.0]:
		C.tri2(kit, g + Vector3(s * 0.15, 0.34, 0.05), g + Vector3(s * 0.15, 0.34, -0.2), g + Vector3(s * 0.38, 0.2, 0.22), U.gloss(U.SKY))
	C.tri2(kit, g + Vector3(0.0, 0.3, 0.3), g + Vector3(0.0, 0.18, 0.3), g + Vector3(0.0, 0.1, 0.62), U.gloss(U.SKY))


static func _face(kit: MeshKit) -> void:
	var navy: Color = U.matte(U.NAVY)
	for sd: float in [-1.0, 1.0]:
		# A big friendly eye, a rosy cheek, a long smile.
		var e: Vector3 = _skin(-7.35, 0.38) * Vector3(1.0, 1.0, sd) + Vector3(0.0, 0.0, 0.0)
		var out: Basis = Basis(Vector3.UP, 0.0 if sd > 0.0 else 0.0)
		C.ell_b(kit, e + Vector3(0.0, 0.0, 0.12 * sd), out, 0.6, 0.66, 0.22, U.gloss(U.WHITE), 10, 6)
		C.ell_b(kit, e + Vector3(0.05, -0.03, 0.3 * sd), out, 0.36, 0.42, 0.14, U.matte(U.NAVY), 8, 5)
		U.ball(kit, e + Vector3(-0.08, 0.14, 0.42 * sd), 0.1, U.gloss(U.WHITE), 6, 4)
		# Lashes.
		for k: int in 3:
			var a: float = -0.5 + 0.5 * float(k)
			C.tri2(kit, e + Vector3(sin(a) * 0.55, 0.55, 0.2 * sd), e + Vector3(sin(a) * 0.68, 0.53, 0.2 * sd), e + Vector3(sin(a) * 0.95 - 0.1, 0.9, 0.2 * sd), navy)
		var ch: Vector3 = _skin(-6.5, -0.28) * Vector3(1.0, 1.0, sd)
		C.ell(kit, ch + Vector3(0.0, 0.0, 0.05 * sd), 0.5, 0.36, 0.14, U.gloss(U.PINK), 8, 5)
		var prev: Vector3 = Vector3.ZERO
		for k2: int in 8:
			var t: float = float(k2) / 7.0
			var x: float = lerpf(-8.9, -6.5, t)
			var phi: float = -0.85 + 0.75 * t * t
			var p: Vector3 = _skin(x, phi, 1.015) * Vector3(1.0, 1.0, sd)
			if k2 > 0:
				U.tube(kit, prev, p, 0.075, 0.075, navy, 5, false)
			prev = p
		U.ball(kit, prev, 0.1, navy, 5, 3)
	# Two nostril dots on top of the nose.
	for sz: float in [-0.25, 0.25]:
		var np: Vector3 = _skin(-8.9, 1.3)
		U.ball(kit, Vector3(np.x, np.y + 0.02, sz), 0.07, navy, 4, 3)


static func _wave(kit: MeshKit, at: Vector3, yaw: float, size: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array([Vector2(-1.5, 0.0), Vector2(-0.9, 0.35), Vector2(-0.3, 0.85), Vector2(0.4, 1.15), Vector2(0.95, 1.0), Vector2(1.15, 0.65), Vector2(0.85, 0.6), Vector2(0.75, 0.8), Vector2(0.4, 0.7), Vector2(0.35, 0.4), Vector2(1.5, 0.0)])
	var b: Basis = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size, size, 1.0))
	U.plate(kit, pts, 0.7, Transform3D(b, at), U.gloss(U.SKY))
	var foam: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.62), Vector2(0.4, 1.14), Vector2(0.95, 1.0), Vector2(1.15, 0.65), Vector2(0.85, 0.6), Vector2(0.75, 0.8), Vector2(0.4, 0.7)])
	U.plate(kit, foam, 0.78, Transform3D(b, at + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.02, 0.0)), U.gloss(U.WHITE))


static func _waves(kit: MeshKit, group: int) -> void:
	var sets: Array = [
		[[-6.0, -5.2, 0.0, 1.4], [0.5, -5.4, 0.2, 1.2], [6.2, -5.0, -0.1, 1.5], [8.0, 3.0, PI * 0.5, 1.0], [-8.2, 3.0, PI * 0.5, 1.0]],
		[[-2.8, -5.7, 0.1, 1.0], [3.6, -5.8, -0.2, 1.1], [8.2, -1.2, PI * 0.5, 1.2], [-8.4, -3.0, -PI * 0.5, 1.0], [6.0, 4.1, 0.0, 1.0]],
	]
	for w: Array in sets[group]:
		_wave(kit, Vector3(float(w[0]), SEA_TOP, float(w[1])), float(w[2]), float(w[3]))


static func _spray(kit: MeshKit) -> void:
	var water: Color = U.gloss("#C8F2FF")
	var white: Color = U.gloss(U.WHITE)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.28, 0.0), Vector2(0.22, 1.2), Vector2(0.3, 2.4), Vector2(0.0, 2.9)]), 8, water, true)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + 0.4
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		for j: int in 4:
			var t: float = 0.2 + 0.25 * float(j)
			var p: Vector3 = d * (0.5 + 1.1 * t) + Vector3(0.0, 2.6 + 1.0 * t - 1.9 * t * t, 0.0)
			U.ball(kit, p, 0.2 - 0.03 * float(j), white if j % 2 == 0 else water, 6, 4)
	U.ball(kit, Vector3(0.0, 3.0, 0.0), 0.34, white, 7, 4)


# ---------------------------------------------------------------- tail

## The tail stalk, flukes and seats in the tail's own frame. Returns seats.
static func _tail(kit: MeshKit) -> Array[Transform3D]:
	var n: int = 12
	var rings: Array[PackedVector3Array] = []
	var curve: Array[Vector3] = []
	for s: Array in STALK:
		curve.append(Vector3(float(s[0]), float(s[1]), 0.0))
	for i: int in STALK.size():
		var tan: Vector3 = (curve[mini(i + 1, curve.size() - 1)] - curve[maxi(i - 1, 0)]).normalized()
		var up: Vector3 = Vector3(0.0, 0.0, 1.0).cross(tan).normalized()
		var r: float = float((STALK[i] as Array)[2])
		var ring: PackedVector3Array = PackedVector3Array()
		for k: int in n:
			var a: float = TAU * float(k) / float(n)
			ring.append(curve[i] + up * (0.9 * r * sin(a)) + Vector3(0.0, 0.0, r * cos(a)))
		rings.append(ring)
	var cols: PackedColorArray = PackedColorArray()
	for k2: int in n:
		var sn: float = sin(TAU * (float(k2) + 0.5) / float(n))
		cols.append(U.gloss(C.DEEP) if sn > 0.4 else (U.gloss(U.ROYAL) if sn > -0.3 else (U.gloss("#F2E9D2") if k2 % 2 == 0 else U.gloss("#BFE3FF"))))
	U.loft(kit, rings, cols, Vector3.ZERO, false, false, true)
	# The flukes: a broad deck on top of the stalk's end, level at rest.
	var tip: Vector3 = curve[curve.size() - 1] + Vector3(-0.2, 0.3, 0.0)
	var outline: PackedVector2Array = PackedVector2Array()
	for p: Array in FLUKE:
		outline.append(Vector2(float(p[0]), float(p[1])))
	for i2: int in range(FLUKE.size() - 1, -1, -1):
		var q: Array = FLUKE[i2]
		if float(q[1]) > 0.0:
			outline.append(Vector2(float(q[0]), -float(q[1])))
	var xf: Transform3D = Transform3D(Basis.IDENTITY, tip)
	kit.extrude(outline, -0.55, 0.0, U.gloss("#F2E9D2"), xf)
	kit.extrude(outline, -0.2, 0.28, U.gloss(U.ROYAL), Transform3D(Basis.IDENTITY, tip + Vector3(0.0, 0.0, 0.0)))
	var inner: PackedVector2Array = PackedVector2Array()
	for p2: Vector2 in outline:
		inner.append(p2 * 0.86 + Vector2(0.15, 0.0))
	kit.extrude(inner, 0.28, 0.34, U.gloss("#FFE9A8"), xf)
	# A string of bulbs round the rim of the flukes.
	var glow: Array[Color] = [U.glow(U.PINK), U.glow(U.SUN), U.glow(U.SKY)]
	for j: int in outline.size():
		var q: Vector2 = outline[j]
		U.bulb(kit, tip + Vector3(q.x * 0.97, 0.0, q.y * 0.97), 0.13, glow[j % 3])
	# Two rows of seats, the back row on a step. Riders face away from the whale.
	var seats: Array[Transform3D] = []
	var face: Basis = Basis(Vector3.UP, -PI * 0.5)
	var gold: Color = U.metal(U.GOLD)
	var rows: Array = [[-0.1, 0.62], [1.5, 0.34]]
	kit.block(tip + Vector3(-0.9, 0.34, -4.9), tip + Vector3(0.75, 0.62, 4.9), U.gloss("#FFE9A8"), 0.06, 1)
	for row: Array in rows:
		for i3: int in 12:
			var z2: float = (float(i3) - 5.5) * 0.82
			var at: Vector3 = tip + Vector3(float(row[0]), float(row[1]) + 0.22, z2)
			U.seat(kit, Transform3D(face, at), U.gloss(U.RED) if i3 % 2 == 0 else U.gloss(U.TEAL), gold, 0.7, false)
			seats.append(Transform3D(face, at))
		U.tube(kit, tip + Vector3(float(row[0]) + 0.32, float(row[1]) + 0.55, -5.0), tip + Vector3(float(row[0]) + 0.32, float(row[1]) + 0.55, 5.0), 0.045, 0.045, gold, 5, true)
	return seats


## A striped lighthouse on a few rocks in the back corner, its lamp lit.
static func _lighthouse(kit: MeshKit) -> void:
	var at: Vector3 = Vector3(-8.2, SEA_TOP, -5.3)
	for k: int in 5:
		var a: float = TAU * float(k) / 5.0
		C.ell(kit, at + Vector3(cos(a) * 1.3, 0.2, sin(a) * 1.3), 0.8, 0.55, 0.7, U.gloss(C.STONE_DARK) if k % 2 == 0 else U.gloss(C.STONE), 7, 4)
	var bands: int = 4
	for b: int in bands:
		var y0: float = 0.4 + 1.1 * float(b)
		var r0: float = 0.95 - 0.1 * float(b)
		kit.lathe(Transform3D(Basis.IDENTITY, at), PackedVector2Array([Vector2(r0, y0), Vector2(r0 - 0.1, y0 + 1.1)]), 10, U.gloss(U.RED) if b % 2 == 0 else U.gloss(U.WHITE), true)
	U.torus(kit, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 4.8, 0.0)), 0.75, 0.1, U.metal(U.GOLD), 10, 4)
	kit.lathe(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 4.8, 0.0)), PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.62, 0.9)]), 8, U.glass(U.SKY), false)
	U.ball(kit, at + Vector3(0.0, 5.25, 0.0), 0.34, U.glow(U.SUN), 7, 4)
	kit.lathe(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 5.7, 0.0)), PackedVector2Array([Vector2(0.8, 0.0), Vector2(0.0, 0.9)]), 10, U.gloss(U.RED), true)
	kit.box(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 1.0, 0.85)), Vector3(0.22, 0.45, 0.05), U.matte(C.BROWN_DARK), 0.0)


## Deeper water, foam rings, buoys and a rock stack, so the sea is not one flat blue.
static func _water_dress(kit: MeshKit) -> void:
	var deep: Color = U.gloss(U.ROYAL)
	var foam: Color = U.gloss(U.WHITE)
	var y: float = SEA_TOP
	for p: Vector3 in [Vector3(-6.0, 0.0, -2.5), Vector3(5.5, 0.0, -4.5), Vector3(7.0, 0.0, 2.0)]:
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(p.x, y, p.z)), PackedVector2Array([Vector2(0.0, 0.03), Vector2(2.2, 0.03), Vector2(2.3, 0.0)]), 14, deep, false)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(p.x, y + 0.05, p.z)), 2.0, 0.05, foam, 14, 3)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(p.x, y + 0.05, p.z)), 1.2, 0.04, foam, 12, 3)
	# Buoys: red and white balls with a glowing top.
	for b: Vector3 in [Vector3(-9.0, 0.0, 3.0), Vector3(9.0, 0.0, -0.5), Vector3(0.5, 0.0, -6.8)]:
		U.ball(kit, Vector3(b.x, y + 0.15, b.z), 0.42, U.gloss(U.RED), 8, 5)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(b.x, y + 0.2, b.z)), 0.43, 0.08, foam, 10, 3)
		U.tube(kit, Vector3(b.x, y + 0.45, b.z), Vector3(b.x, y + 1.0, b.z), 0.05, 0.05, U.metal(U.WARM), 4, false)
		U.ball(kit, Vector3(b.x, y + 1.08, b.z), 0.14, U.glow(U.SUN), 6, 4)
	# Rock stack with white spray at the front right.
	for r: int in 4:
		var a: float = TAU * float(r) / 4.0
		C.ell(kit, Vector3(9.0 + cos(a) * 0.6, y + 0.1, -7.0 + sin(a) * 0.6) , 0.7, 0.5 + 0.2 * float(r % 2), 0.65, U.gloss(C.STONE_DARK) if r % 2 == 0 else U.gloss(C.STONE), 7, 4)
	for q: int in 5:
		var qa: float = TAU * float(q) / 5.0
		U.ball(kit, Vector3(9.0 + cos(qa) * 1.3, y + 0.2, -7.0 + sin(qa) * 1.3), 0.22, foam, 5, 3)
