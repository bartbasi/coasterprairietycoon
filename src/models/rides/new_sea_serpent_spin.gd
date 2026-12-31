# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Sea serpent spin, 9 by 7 tiles, 28 m. A sea serpent in a stormy harbor:
## four coils of its body stand up on posts like wheels, each leaning in turn
## while it turns, with five benches of two riders on its rim (40 seats). Its
## neck rises out of the water at the back and the head roars over a sinking
## ship. Palette: teal and mint scales, gold crest, coral, sun, pink and sky
## seats, harbor navy.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const J: GDScript = preload("res://src/models/rides/new_util_j.gd")

const HX: float = 17.7
const HZ: float = 13.7
const HUB_Y: float = 8.6
const RING_R: float = 5.0
const MINOR: float = 0.85
const POD_R: float = 6.55
const COIL_X: Array[float] = [-14.0, -6.5, 1.0, 8.5]
const POST_DX: float = -1.9
const WATER_Y: float = 0.35
const AX: Basis = Basis(Vector3(0.0, 0.0, 1.0), -PI * 0.5)
const AX_NEG: Basis = Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5)
const HEAD_AT: Vector3 = Vector3(14.4, 22.2, 1.6)
const HS: float = 1.8
const SHIP_AT: Vector3 = Vector3(15.2, 1.0, 5.8)


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_harbor(kit)
	for i: int in 4:
		_post(kit, COIL_X[i] + POST_DX)
	for i: int in 4:
		_hump(kit, COIL_X[i] + 3.6)
	_neck(kit)
	_tail(kit)
	_lighthouse(kit)
	_boardwalk(kit)
	_storm(kit)
	var accents: Array[String] = [U.CORAL, U.SUN, U.PINK, U.SKY]
	for i: int in 4:
		var px: float = COIL_X[i] + POST_DX
		var mount_kit: MeshKit = MeshKit.new()
		_mount(mount_kit)
		var mount: int = ContentUtil.add_part(result, mount_kit, Transform3D(Basis.IDENTITY, Vector3(px, HUB_Y, 0.0)), -1, "tilt", Vector3(0.0, 0.0, 1.0), 0.3, 0.28, 0.33 * float(i))
		var coil: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = _coil(coil, accents[i], i)
		J.paint(coil, U.gloss(U.TEAL), U.gloss(accents[i]), U.metal(U.GOLD), U.gloss(U.NAVY))
		var spin: int = ContentUtil.add_part(result, coil, Transform3D(Basis.IDENTITY, Vector3(-POST_DX, 0.0, 0.0)), mount, "spin", Vector3.RIGHT, 0.55 if i % 2 == 0 else -0.65, 0.0, 0.0)
		for s: Transform3D in seats:
			ContentUtil.add_seat(result, spin, s)
	_head(result)
	_ship(result)
	result.lights = [Vector3(-15.0, 10.4, 10.8), HEAD_AT, SHIP_AT + Vector3(0.0, 2.6, 0.0), Vector3(0.0, 3.2, 11.8)]
	J.paint(kit, U.gloss(U.TEAL), U.gloss(U.MINT), U.metal(U.GOLD), U.matte(U.NAVY))
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- harbor

static func _harbor(kit: MeshKit) -> void:
	var stone: Color = U.matte("#8C93A6")
	var stone_hi: Color = U.matte("#B4BACB")
	var water: Color = U.matte("#1E9FD6")
	var deep: Color = U.matte("#17406E")
	# Water in a trough with a stone quay all round.
	kit.block(Vector3(-HX, 0.0, -HZ), Vector3(HX, WATER_Y, HZ), deep, 0.0)
	kit.block(Vector3(-HX + 1.0, WATER_Y - 0.01, -HZ + 1.0), Vector3(HX - 1.0, WATER_Y, HZ - 1.0), water, 0.0)
	kit.block(Vector3(-HX, 0.0, -HZ), Vector3(HX, 0.75, -HZ + 1.0), stone, 0.08, 1)
	kit.block(Vector3(-HX, 0.0, HZ - 1.0), Vector3(HX, 0.75, HZ), stone, 0.08, 1)
	kit.block(Vector3(-HX, 0.0, -HZ), Vector3(-HX + 1.0, 0.75, HZ), stone, 0.08, 1)
	kit.block(Vector3(HX - 1.0, 0.0, -HZ), Vector3(HX, 0.75, HZ), stone, 0.08, 1)
	# A lighter cap stone course.
	kit.block(Vector3(-HX, 0.75, -HZ), Vector3(HX, 0.85, -HZ + 0.7), stone_hi, 0.0)
	kit.block(Vector3(-HX, 0.75, -HZ), Vector3(-HX + 0.7, 0.85, HZ), stone_hi, 0.0)
	kit.block(Vector3(HX - 0.7, 0.75, -HZ), Vector3(HX, 0.85, HZ), stone_hi, 0.0)
	# Foam streaks on the water, so it looks stormy from far.
	var foam: Color = U.matte(U.WHITE)
	for k: int in 14:
		var fx: float = -15.5 + float(k) * 2.35
		var fz: float = -9.0 + 7.0 * sin(float(k) * 2.1) + (k % 3) * 3.0
		if fz > 8.5:
			fz -= 9.0
		kit.sphere(Vector3(fx, WATER_Y + 0.02, fz), 1.0, foam, 7, 2, false, Vector3(0.9 + 0.5 * float(k % 3), 0.05, 0.22))


static func _post(kit: MeshKit, x: float) -> void:
	var teal: Color = U.gloss(U.TEAL)
	var mint: Color = U.gloss(U.MINT)
	var gold: Color = U.metal(U.GOLD)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(x, WATER_Y, 0.0)), PackedVector2Array([Vector2(1.6, 0.0), Vector2(1.45, 0.4), Vector2(0.9, 1.3), Vector2(0.75, 2.2), Vector2(0.7, HUB_Y - WATER_Y - 0.4)]), 10, teal, true, 0.0, PackedColorArray([teal, mint]))
	for y: float in [2.6, 5.0]:
		U.tube(kit, Vector3(x, y, 0.0), Vector3(x, y + 0.35, 0.0), 0.95 - y * 0.03, 0.95 - y * 0.03, gold, 10, true)
	kit.sphere(Vector3(x, HUB_Y, 0.0), 0.95, gold, 10, 6)
	# A coin of foam round the foot.
	kit.sphere(Vector3(x, WATER_Y + 0.03, 0.0), 1.0, U.matte(U.WHITE), 10, 2, false, Vector3(1.8, 0.05, 1.7))


static func _hump(kit: MeshKit, x: float) -> void:
	# The body dives under and comes up again between two coils: an arch of
	# links with a ball at each joint, and a coin of foam where it goes in.
	var teal: Color = U.gloss(U.TEAL)
	var mint: Color = U.gloss(U.MINT)
	var gold: Color = U.gloss(U.SUN)
	var prev: Vector3 = Vector3.ZERO
	for i: int in 8:
		var a: float = 0.1 + (PI - 0.2) * float(i) / 7.0
		var p: Vector3 = Vector3(x, 1.3 + sin(a) * 6.4, cos(a) * 6.4)
		var col: Color = teal if i % 2 == 0 else mint
		if i > 0:
			U.tube(kit, prev, p, 1.7, 1.7, col, 8, false)
			var nprev: Vector3 = Vector3(0.0, sin(a - (PI - 0.2) / 7.0), cos(a - (PI - 0.2) / 7.0))
			U.tube(kit, prev + nprev * 1.62, p + Vector3(0.0, sin(a), cos(a)) * 1.62, 0.17, 0.17, U.glow(U.MINT if i % 2 == 0 else U.SUN), 4, false)
		kit.sphere(p, 1.7, col, 8, 4)
		if i % 2 == 1:
			var n: Vector3 = Vector3(0.0, sin(a), cos(a))
			var t: Vector3 = Vector3(0.0, cos(a), -sin(a))
			kit.tri_flat(p + n * 1.6 + t * 0.7, p + n * 1.6 - t * 0.7, p + n * 3.4, U.glow(U.CORAL), Vector3.RIGHT)
			kit.tri_flat(p + n * 1.6 + t * 0.7, p + n * 1.6 - t * 0.7, p + n * 3.4, U.glow(U.CORAL), Vector3.LEFT)
		prev = p
	for z: float in [-6.4 * cos(0.1), 6.4 * cos(0.1)]:
		kit.sphere(Vector3(x, WATER_Y + 0.03, z), 1.0, U.matte(U.WHITE), 9, 2, false, Vector3(2.6, 0.05, 2.2))


static func _neck(kit: MeshKit) -> void:
	var teal: Color = U.gloss(U.TEAL)
	var mint: Color = U.gloss(U.MINT)
	var gold: Color = U.metal(U.GOLD)
	var coral: Color = U.gloss(U.CORAL)
	var pts: Array[Vector3] = [Vector3(14.2, 2.0, -10.4), Vector3(14.9, 5.2, -8.8), Vector3(15.0, 10.0, -6.6), Vector3(15.2, 14.8, -4.0), Vector3(14.8, 18.4, -1.6), Vector3(14.5, 20.6, 0.1)]
	var curve: Array[Vector3] = []
	for i: int in 5:
		for s: int in 3:
			var t: float = float(s) / 3.0
			curve.append(_catmull(pts, float(i) + t))
	curve.append(pts[5])
	var n: int = curve.size()
	for i: int in n - 1:
		var t0: float = float(i) / float(n - 1)
		var t1: float = float(i + 1) / float(n - 1)
		var r0: float = lerpf(2.3, 1.5, t0)
		var r1: float = lerpf(2.3, 1.5, t1)
		var col: Color = teal if i % 2 == 0 else mint
		U.tube(kit, curve[i], curve[i + 1], r0, r1, col, 10, false)
		U.tube(kit, curve[i] + Vector3(0.0, 0.0, -1.0) * (r0 * 0.98), curve[i + 1] + Vector3(0.0, 0.0, -1.0) * (r1 * 0.98), 0.2, 0.2, U.glow(U.MINT if i % 2 == 0 else U.SUN), 4, false)
		kit.sphere(curve[i + 1], r1 * 1.03, col, 8, 4)
		# Pale belly plates on the front of each link.
		var mid: Vector3 = (curve[i] + curve[i + 1]) * 0.5
		var run: Vector3 = (curve[i + 1] - curve[i]).normalized()
		var out: Vector3 = Vector3(0.0, 0.0, 1.0)
		out = (out - run * out.dot(run)).normalized()
		kit.box(Transform3D(Basis(out.cross(run).normalized(), run, out), mid + out * (lerpf(r0, r1, 0.5) - 0.02)), Vector3(0.3, 0.5, 0.07), U.glow(U.SUN), 0.0)
		# A crest fin on the back of every other link.
		if i % 2 == 0:
			var back: Vector3 = -out
			var side: Vector3 = out.cross(run).normalized()
			var base: Vector3 = mid + back * lerpf(r0, r1, 0.5)
			var tip: Vector3 = base + back * 0.9 + Vector3(0.0, 0.35, 0.0)
			kit.tri_flat(base + run * 0.6, base - run * 0.6, tip, gold if i % 4 == 0 else U.glow(U.CORAL), side)
			kit.tri_flat(base + run * 0.6, base - run * 0.6, tip, gold if i % 4 == 0 else U.glow(U.CORAL), -side)


static func _catmull(pts: Array[Vector3], t: float) -> Vector3:
	var i: int = clampi(int(floor(t)), 0, pts.size() - 2)
	var u: float = t - float(i)
	var p0: Vector3 = pts[maxi(i - 1, 0)]
	var p1: Vector3 = pts[i]
	var p2: Vector3 = pts[i + 1]
	var p3: Vector3 = pts[mini(i + 2, pts.size() - 1)]
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u)


static func _tail(kit: MeshKit) -> void:
	var teal: Color = U.gloss(U.TEAL)
	var pts: Array[Vector3] = [Vector3(-15.8, 1.3, 11.0), Vector3(-16.2, 2.0, 8.8), Vector3(-15.9, 3.4, 6.8), Vector3(-15.0, 5.0, 5.8)]
	for i: int in 3:
		U.tube(kit, pts[i], pts[i + 1], 0.95 - 0.22 * float(i), 0.95 - 0.22 * float(i + 1), teal if i % 2 == 0 else U.gloss(U.MINT), 8, false)
		U.ball(kit, pts[i + 1], 0.95 - 0.22 * float(i + 1), teal if i % 2 == 0 else U.gloss(U.MINT), 8, 4)
	# A big spade fin at the tip, two sided.
	var tip: Vector3 = pts[3]
	var out: PackedVector3Array = PackedVector3Array([tip + Vector3(0.6, 0.2, -0.6), tip + Vector3(2.8, 2.4, -2.2), tip + Vector3(0.9, 3.8, -1.2), tip + Vector3(-1.2, 2.6, 0.2), tip + Vector3(0.0, 0.4, 0.2)])
	for k: int in 3:
		var c: Color = U.gloss(U.CORAL) if k == 1 else U.metal(U.GOLD)
		kit.tri_flat(out[0], out[k + 1], out[k + 2], c, Vector3(0.4, 0.2, 1.0))
		kit.tri_flat(out[0], out[k + 1], out[k + 2], c, Vector3(-0.4, -0.2, -1.0))


# ---------------------------------------------------------------- the four coils

static func _mount(kit: MeshKit) -> void:
	# An axle that leaves the post's ball and runs to the wheel.
	var gold: Color = U.metal(U.GOLD)
	U.tube(kit, Vector3.ZERO, Vector3(-POST_DX - 0.6, 0.0, 0.0), 0.34, 0.34, U.metal(U.WARM), 8, true)
	U.tube(kit, Vector3(0.3, 0.0, 0.0), Vector3(0.7, 0.0, 0.0), 0.55, 0.55, gold, 10, true)


## Builds one coil about its own X axis at the origin. Returns the seats.
static func _coil(kit: MeshKit, accent_hex: String, index: int) -> Array[Transform3D]:
	var teal: Color = U.gloss(U.TEAL)
	var mint: Color = U.gloss(U.MINT)
	var gold: Color = U.metal(U.GOLD)
	var accent: Color = U.gloss(accent_hex)
	var bulb_cols: Array[Color] = [U.glow(accent_hex), U.glow(U.WHITE)]
	# The body: a ring of alternating scale bands.
	kit.torus(Transform3D(AX, Vector3.ZERO), RING_R, MINOR, teal, 20, 8, PackedColorArray([teal, mint]))
	# A dish on each face, with a sunburst of two colors and a gold rim.
	for side: float in [1.0, -1.0]:
		var b: Basis = AX if side > 0.0 else AX_NEG
		var f: Transform3D = Transform3D(b, Vector3.ZERO)
		U.sectors(kit, 0.34, 1.0, RING_R - 0.7, U.glow(accent_hex), U.tone(accent, 0.55), 20, 0.0, f)
		U.annulus(kit, 0.36, RING_R - 1.2, RING_R - 1.0, U.glow(accent_hex), 20, f)
		kit.lathe(f, PackedVector2Array([Vector2(0.0, 0.9), Vector2(0.55, 0.85), Vector2(1.0, 0.45), Vector2(1.15, 0.3), Vector2(1.0, 0.0)]), 10, gold, true)
		for k: int in 8:
			var a: float = TAU * float(k) / 8.0 + 0.4
			var p: Vector3 = f * Vector3(0.0, 0.0, 0.0) + Vector3(side * 0.84, cos(a) * (RING_R - 0.15), sin(a) * (RING_R - 0.15))
			U.bulb(kit, p, 0.17, bulb_cols[k % 2])
	# Pods on the rim: five benches of two.
	var seats: Array[Transform3D] = []
	var shell: Color = accent
	for k: int in 5:
		var a2: float = TAU * float(k) / 5.0 + 0.4 * float(index)
		var o: Vector3 = Vector3(0.0, cos(a2), sin(a2))
		var z_axis: Vector3 = Vector3.RIGHT.cross(o)
		var frame: Transform3D = Transform3D(Basis(Vector3.RIGHT, o, z_axis), o * POD_R)
		var got: Array[Transform3D] = J.bench(kit, frame, shell, U.matte(U.WHITE) if k % 2 == 0 else U.matte(U.NAVY), gold, 2)
		seats.append_array(got)
		# Two brackets from the bench to the ring.
		for sx: float in [-0.5, 0.5]:
			U.tube(kit, frame * Vector3(sx, -0.5, 0.1), frame * Vector3(sx, -0.78, 0.1), 0.1, 0.12, gold, 5, false)
	return seats


# ---------------------------------------------------------------- the head

static func _head(result: ModelResult) -> void:
	var teal: Color = U.gloss(U.TEAL)
	var mint: Color = U.gloss(U.MINT)
	var gold: Color = U.metal(U.GOLD)
	var coral: Color = U.gloss(U.CORAL)
	var eye: Color = U.glow(U.SUN)
	var dark: Color = U.matte("#1A1030")
	var red: Color = U.matte("#B3203A")
	var white: Color = U.matte(U.WHITE)
	var fwd: Vector3 = Vector3(0.0, -0.3, 1.0).normalized()
	var hb: Basis = Basis.looking_at(fwd, Vector3.UP)
	var hk: MeshKit = MeshKit.new()
	hk.sphere(Vector3(0.0, 0.1, 0.1), 1.55, teal, 12, 7, true, Vector3(1.0, 0.9, 1.25))
	hk.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, -1.7)), Vector3(0.85, 0.5, 1.3), teal)
	hk.sphere(Vector3(0.0, 0.0, -3.0), 0.85, mint, 10, 5, true, Vector3(1.0, 0.7, 0.9))
	for s: float in [-1.0, 1.0]:
		hk.sphere(Vector3(s * 0.32, 0.15, -3.5), 0.14, dark, 6, 3)
		# Eyes with a heavy brow.
		hk.sphere(Vector3(s * 1.0, 0.55, -0.55), 0.46, eye, 8, 5)
		hk.sphere(Vector3(s * 1.1, 0.5, -0.92), 0.22, dark, 6, 4)
		hk.box(Transform3D(Basis(Vector3.FORWARD, s * 0.35), Vector3(s * 1.0, 1.0, -0.6)), Vector3(0.5, 0.12, 0.38), coral)
		# A great frill on each side.
		var fb: Vector3 = Vector3(s * 1.2, 0.2, 0.9)
		for k: int in 4:
			var tip: Vector3 = fb + Vector3(s * (1.1 + 0.55 * float(k)), 1.5 - 0.7 * float(k), 0.6 + 0.2 * float(k))
			var c: Color = coral if k % 2 == 0 else gold
			hk.tri_flat(fb, tip, fb + Vector3(0.0, -0.5 + 0.1 * float(k), 0.8), c, Vector3(0.0, 0.4, 1.0))
			hk.tri_flat(fb, tip, fb + Vector3(0.0, -0.5 + 0.1 * float(k), 0.8), c, Vector3(0.0, -0.4, -1.0))
		# Fangs on the upper jaw.
		for k2: int in 3:
			var z: float = -1.2 - float(k2) * 0.75
			U.tube(hk, Vector3(s * 0.7, -0.55, z), Vector3(s * 0.7, -1.3 + 0.1 * float(k2), z), 0.16 - 0.02 * float(k2), 0.0, white, 5, false)
	# Horns and a spiked crest down the back of the skull.
	for k3: int in 4:
		var y: float = 1.2 - 0.1 * float(k3)
		var z2: float = -0.2 + 0.7 * float(k3)
		U.tube(hk, Vector3(0.0, y, z2), Vector3(0.0, y + 1.5 - 0.2 * float(k3), z2 + 0.5), 0.3 - 0.04 * float(k3), 0.0, gold, 6, false)
	hk.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.55, -1.7)), Vector3(0.75, 0.06, 1.2), red)
	var big: MeshKit = MeshKit.new()
	big.append_kit(hk, Transform3D(Basis.from_scale(Vector3(HS, HS, HS)), Vector3.ZERO))
	var head: int = ContentUtil.add_part(result, big, Transform3D(hb, HEAD_AT), -1, "bob", Vector3.UP, 0.45, 0.35, 0.0)
	# The lower jaw hangs open and works as the serpent roars.
	var jk: MeshKit = MeshKit.new()
	jk.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.18, -1.45)), Vector3(0.8, 0.2, 1.4), teal)
	jk.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, -1.2)), Vector3(0.6, 0.06, 1.1), red)
	jk.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, -1.1)), Vector3(0.28, 0.07, 0.9), U.matte(U.PINK))
	jk.sphere(Vector3(0.0, -0.18, -2.85), 0.5, mint, 8, 4)
	for s2: float in [-1.0, 1.0]:
		for k4: int in 3:
			var z3: float = -1.3 - float(k4) * 0.8
			U.tube(jk, Vector3(s2 * 0.62, 0.0, z3), Vector3(s2 * 0.62, 0.5, z3), 0.13, 0.0, white, 5, false)
	var bigj: MeshKit = MeshKit.new()
	bigj.append_kit(jk, Transform3D(Basis.from_scale(Vector3(HS, HS, HS)), Vector3.ZERO))
	ContentUtil.add_part(result, bigj, Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0.0, -0.6, 0.6) * HS), head, "swing", Vector3.RIGHT, 0.2, 0.2, 0.0)


# ---------------------------------------------------------------- the ship

static func _ship(result: ModelResult) -> void:
	var navy: Color = U.gloss("#2A3F73")
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	var wood: Color = U.matte("#B9803F")
	var gold: Color = U.metal(U.GOLD)
	var k: MeshKit = MeshKit.new()
	# The hull, a long egg, with a white stripe and a row of portholes.
	k.sphere(Vector3(0.0, 0.6, 0.0), 1.0, navy, 12, 7, true, Vector3(1.7, 1.15, 4.3))
	k.sphere(Vector3(0.0, 0.95, 0.0), 1.0, white, 12, 3, true, Vector3(1.69, 0.18, 4.28))
	for i: int in 6:
		var z: float = -2.9 + float(i) * 1.1
		for s: float in [-1.0, 1.0]:
			k.sphere(Vector3(s * 1.66, 0.86, z), 0.17, U.glass(U.SKY), 6, 3, true, Vector3(0.5, 1.0, 1.0))
	k.block(Vector3(-1.45, 1.5, -3.3), Vector3(1.45, 1.62, 3.3), wood, 0.0)
	for s2: float in [-1.0, 1.0]:
		U.railing(k, Vector3(s2 * 1.45, 1.62, -3.2), Vector3(s2 * 1.45, 1.62, 3.2), 0.5, white, red, 1.1)
	# The cabin and a crooked funnel with a gull.
	k.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.3, 1.4)), Vector3(1.0, 0.7, 1.0), white)
	k.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.05, 1.4)), Vector3(1.2, 0.1, 1.2), red)
	for s3: float in [-1.0, 1.0]:
		k.box(Transform3D(Basis.IDENTITY, Vector3(s3 * 1.02, 2.4, 1.4)), Vector3(0.03, 0.28, 0.5), U.glass(U.SUN), 0.0)
	U.tube(k, Vector3(0.0, 3.1, 0.4), Vector3(0.1, 5.2, 0.5), 0.55, 0.45, U.gloss(U.SUN), 10, true)
	U.tube(k, Vector3(0.1, 4.6, 0.5), Vector3(0.1, 4.9, 0.5), 0.58, 0.58, U.matte(U.NAVY), 10, true)
	J.gull(k, Vector3(0.1, 5.2, 0.5), 0.6, white, U.matte("#7B8294"))
	# A snapped mast leans over, with a crow's nest and a torn flag.
	U.tube(k, Vector3(0.0, 1.6, -1.6), Vector3(0.5, 7.8, -2.4), 0.2, 0.14, wood, 6, true)
	k.box(Transform3D(Basis.IDENTITY, Vector3(0.38, 6.2, -2.2)), Vector3(0.5, 0.18, 0.5), wood)
	U.flag_pole(k, Vector3(0.5, 7.8, -2.4), 1.0, wood, red, U.matte(U.SUN), Vector3.RIGHT, 1.4)
	# A life ring and an anchor.
	k.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.05, 2.0, 1.9)), 0.34, 0.1, red, 10, 5, PackedColorArray([red, white]))
	U.tube(k, Vector3(-1.2, 1.7, -3.0), Vector3(-1.2, 2.6, -3.0), 0.07, 0.07, gold, 5, false)
	k.torus(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.2, 2.8, -3.0)), 0.22, 0.05, gold, 8, 4)
	var b: Basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.22)
	ContentUtil.add_part(result, k, Transform3D(b, SHIP_AT), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.28, 0.07, 0.2)
	# Foam round the wreck.
	var fk: MeshKit = MeshKit.new()
	fk.sphere(Vector3.ZERO, 1.0, U.matte(U.WHITE), 14, 2, false, Vector3(2.2, 0.05, 6.0))
	ContentUtil.add_part(result, fk, Transform3D(Basis.IDENTITY, Vector3(SHIP_AT.x, WATER_Y + 0.03, SHIP_AT.z)), -1, "bob", Vector3.RIGHT, 0.35, 0.18, 0.5)


# ---------------------------------------------------------------- the quay

static func _lighthouse(kit: MeshKit) -> void:
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var c: Vector3 = Vector3(-15.0, 0.85, 10.8)
	for i: int in 4:
		var y0: float = float(i) * 2.1
		var r0: float = 1.5 - 0.12 * float(i)
		U.tube(kit, c + Vector3(0.0, y0, 0.0), c + Vector3(0.0, y0 + 2.1, 0.0), r0, r0 - 0.12, red if i % 2 == 0 else white, 10, false)
	kit.cylinder(c + Vector3(0.0, 8.4, 0.0), c + Vector3(0.0, 8.7, 0.0), 1.55, 1.55, 10, gold, true)
	kit.cylinder(c + Vector3(0.0, 8.7, 0.0), c + Vector3(0.0, 10.0, 0.0), 0.75, 0.75, 8, U.glow(U.SUN), false)
	kit.cylinder(c + Vector3(0.0, 10.0, 0.0), c + Vector3(0.0, 11.5, 0.0), 1.0, 0.05, 8, red, true)
	U.ball(kit, c + Vector3(0.0, 11.6, 0.0), 0.15, gold, 6, 4)
	J.gull(kit, c + Vector3(1.0, 8.7, 0.3), -0.8, white, U.matte("#7B8294"))
	# A warm beam that sweeps out over the water.
	var beam: Vector3 = Vector3(0.85, -0.12, -0.5).normalized()
	U.tube(kit, c + Vector3(0.0, 9.35, 0.0) + beam * 0.9, c + Vector3(0.0, 9.35, 0.0) + beam * 9.0, 0.2, 0.85, U.glow(U.SUN), 8, true)


static func _boardwalk(kit: MeshKit) -> void:
	var wood: Color = U.matte("#B9803F")
	var wood2: Color = U.matte("#9C6A30")
	var gold: Color = U.metal(U.GOLD)
	var z0: float = HZ - 2.7
	for i: int in 14:
		var x: float = -HX + 1.0 + float(i) * 2.4
		kit.block(Vector3(x, 0.85, z0), Vector3(x + 2.3, 0.97, HZ - 0.9), wood if i % 2 == 0 else wood2, 0.0)
	# Bollards, lamps, barrels and a coil of rope.
	for i2: int in 5:
		var x2: float = -12.0 + float(i2) * 6.0
		U.tube(kit, Vector3(x2, 0.97, z0 + 0.25), Vector3(x2, 1.6, z0 + 0.25), 0.2, 0.15, U.matte(U.NAVY), 6, true)
		U.ball(kit, Vector3(x2, 1.62, z0 + 0.25), 0.22, gold, 6, 4)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	for x3: float in [-9.0, 3.0, 9.5]:
		U.lamp(kit, Vector3(x3, 0.97, HZ - 1.3), 3.2, U.metal(U.WARM), U.glow(U.WARM))
		U.bulb_swag(kit, Vector3(x3, 4.0, HZ - 1.3), Vector3(x3 + 6.0 if x3 < 9.0 else x3 - 6.0, 4.0, HZ - 1.3), 0.8, 7, 0.1, cols)
	for p: Vector3 in [Vector3(-5.5, 0.97, HZ - 1.7), Vector3(-4.6, 0.97, HZ - 1.5), Vector3(-5.0, 1.95, HZ - 1.6), Vector3(6.2, 0.97, HZ - 1.6)]:
		U.tube(kit, p + Vector3(0.0, 0.0, 0.0), p + Vector3(0.0, 0.95, 0.0), 0.42, 0.42, U.matte("#8A5528"), 8, true)
		U.tube(kit, p + Vector3(0.0, 0.25, 0.0), p + Vector3(0.0, 0.3, 0.0), 0.44, 0.44, U.metal(U.WARM), 8, false)
		U.tube(kit, p + Vector3(0.0, 0.7, 0.0), p + Vector3(0.0, 0.75, 0.0), 0.44, 0.44, U.metal(U.WARM), 8, false)
	# The board over the walk, with the picture of a wave.
	U.sign_board(kit, Vector3(0.0, 0.97, HZ - 1.9), 0.0, 4.6, 0.9, U.matte(U.NAVY), gold, U.glow(U.SUN), U.metal(U.WARM))
	kit.pictogram(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.9, HZ - 1.78)), 0.62, U.matte(U.TEAL), U.matte(U.WHITE), "drop", gold)


static func _storm(kit: MeshKit) -> void:
	# A dark cloud with a little lightning behind the neck, kept under the 28 m.
	var cloud: Color = U.matte("#5F6C8E")
	var cloud_hi: Color = U.matte("#8794B5")
	J.puff(kit, Vector3(14.0, 22.4, -7.4), 2.8, cloud, 6)
	J.puff(kit, Vector3(11.6, 24.4, -6.0), 2.2, cloud_hi, 5)
	J.puff(kit, Vector3(14.6, 25.4, -4.6), 1.8, cloud_hi, 4)
	J.bolt(kit, Vector3(15.2, 21.6, -5.4), Vector3(14.6, 16.4, -4.8), U.glow(U.SUN), 0.1, 4, 0.5, 3)
