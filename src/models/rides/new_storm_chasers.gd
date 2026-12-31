# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Storm chasers, 6 by 6 tiles. Sky blue trucks, barn red and sun yellow with
## white, wheat gold and storm violet. Six pickup trucks on six arms circle a
## turning funnel cloud. The arms lift and bank the trucks, each truck rocks on
## its own, and a cow rides the wind on the funnel. A red barn, a silo,
## haystacks, a scarecrow and a mailbox stand in a round field. Lightning
## glows under the cloud at night.
## Seat order: truck by truck, 4 seats each (two in the cab, two on the bed).

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const E: GDScript = preload("res://src/models/rides/new_util_e.gd")

const TRUCKS: int = 6
const ARM_Y: float = 6.0
const ARM_LEN: float = 7.4
const LIFT: float = 0.55
const CLOUD_Y: float = 13.4
const FUNNEL_Y: float = 0.7


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var cols: Array[Color] = [U.gloss(U.SKY), U.gloss(U.RED), U.gloss(U.WHITE), U.matte("#D9B34A")]
	_field(kit)
	_barn(kit)
	_farm(kit)
	E.paint(kit, cols)
	# Funnel and cloud, one part, turning against the trucks.
	var funnel: MeshKit = MeshKit.new()
	_funnel(funnel)
	_cloud(funnel)
	E.paint(funnel, cols)
	ContentUtil.add_part(result, funnel, Transform3D(Basis.IDENTITY, Vector3(0.0, FUNNEL_Y, 0.0)), -1, "spin", Vector3.UP, -0.9, 0.0, 0.0)
	# The belt with the six arm sockets.
	var hub: MeshKit = MeshKit.new()
	_hub(hub)
	E.paint(hub, cols)
	var hub_i: int = ContentUtil.add_part(result, hub, Transform3D(Basis.IDENTITY, Vector3(0.0, ARM_Y, 0.0)), -1, "spin", Vector3.UP, 0.55, 0.0, 0.0)
	for t: int in TRUCKS:
		var a: float = TAU * float(t) / float(TRUCKS)
		var arm: MeshKit = MeshKit.new()
		_arm(arm)
		E.paint(arm, cols)
		# The arm points along +X in its own frame; the tilt axis is its Z.
		var arm_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO), hub_i, "tilt", Vector3(0.0, 0.0, 1.0), 0.22, LIFT, 0.5 * float(t % 2))
		var truck: MeshKit = MeshKit.new()
		_truck(truck, t)
		E.paint(truck, cols)
		# The truck faces -Z, the way the hub carries it.
		var truck_i: int = ContentUtil.add_part(result, truck, Transform3D(Basis.IDENTITY, Vector3(ARM_LEN, 0.25, 0.0)), arm_i, "swing", Vector3(0.0, 0.0, 1.0), 0.17 + 0.02 * float(t % 3), 0.1, float(t) / 6.0)
		for k: int in 4:
			var x: float = -0.4 if k % 2 == 0 else 0.4
			var z: float = -0.25 if k < 2 else 1.15
			ContentUtil.add_seat(result, truck_i, Transform3D(Basis.IDENTITY, Vector3(x, 0.82, z)))
	result.lights = [Vector3(0.0, 8.0, 0.0), Vector3(-8.2, 3.0, 6.6), Vector3(0.0, CLOUD_Y, 0.0), Vector3(9.0, 3.0, -8.0)]
	return ContentUtil.finish(result, kit)


# ----------------------------------------------------------------- field and farm

static func _field(kit: MeshKit) -> void:
	var wheat: Color = U.matte("#D9B34A")
	var wheat_l: Color = U.matte("#F2D27A")
	var green: Color = U.matte(E.LEAF_L)
	var soil: Color = U.matte("#6E4A2E")
	var dirt: Color = U.matte("#A97B52")
	var asphalt: Color = U.matte("#4A4A58")
	# Torn ground: a dark soil slab with a lump on each side, so no edge is straight.
	kit.block(Vector3(-12.0, 0.0, -12.0), Vector3(12.0, 0.3, 12.0), soil, 0.12, 1)
	# Four plots of crop in rows, wheat and young corn, each a little off true.
	var plots: Array[Vector4] = [Vector4(-11.4, -11.4, -1.6, -2.2), Vector4(1.8, -11.4, 11.4, -3.4), Vector4(-11.4, -1.0, -6.4, 7.6), Vector4(7.0, -2.2, 11.4, 7.4)]
	for pi: int in plots.size():
		var p: Vector4 = plots[pi]
		var rows: int = 6
		var rh: float = (p.w - p.y) / float(rows)
		for r: int in rows:
			var col: Color = (wheat if r % 2 == 0 else wheat_l) if pi % 2 == 0 else (green if r % 2 == 0 else U.matte(E.LEAF))
			kit.block(Vector3(p.x, 0.3, p.y + rh * float(r) + 0.06), Vector3(p.z, 0.46 + 0.04 * float(r % 2), p.y + rh * float(r + 1) - 0.06), col, 0.0)
	# The scar: ripped earth round the funnel with three ridges spiralling out.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(6.6, 0.3), Vector2(6.0, 0.55), Vector2(2.0, 0.65), Vector2(0.0, 0.7)]), 18, dirt, true)
	for arm: int in 3:
		var prev: Vector3 = Vector3.ZERO
		for s: int in 9:
			var t: float = float(s) / 8.0
			var a: float = float(arm) * TAU / 3.0 + t * 3.2
			var rr: float = 1.4 + t * 6.6
			var q: Vector3 = Vector3(cos(a) * rr, 0.7 - 0.25 * t, sin(a) * rr)
			if s > 0:
				U.tube(kit, prev, q, 0.32 - 0.12 * t, 0.3 - 0.12 * t, U.matte("#5A3A22"), 5, false)
			prev = q
	# The swath: a flattened lane torn through the crop to the corner.
	kit.box(Transform3D(Basis(Vector3.UP, 0.62), Vector3(-6.4, 0.5, -6.0)), Vector3(1.0, 0.05, 6.2), dirt, 0.0)
	# The road at the front with a broken center line.
	kit.block(Vector3(-12.0, 0.3, 8.8), Vector3(12.0, 0.4, 11.6), asphalt, 0.0)
	for i: int in 8:
		if i == 3 or i == 6:
			continue
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-10.0 + 3.0 * float(i), 0.42, 10.2)), Vector3(0.8, 0.02, 0.1), U.gloss(U.SUN))
	# A crooked fence along the back and the left, posts leaning, rails missing.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 311
	var prevp: Vector3 = Vector3.ZERO
	for side: int in 2:
		for i2: int in 10:
			var base: Vector3 = Vector3(-11.6 + 2.2 * float(i2), 0.3, -11.6) if side == 0 else Vector3(-11.6, 0.3, -9.4 + 2.2 * float(i2))
			var lean: Vector3 = Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))
			var head: Vector3 = base + Vector3(0.0, 1.0, 0.0) + lean
			U.tube(kit, base, head, 0.09, 0.08, U.matte(E.WOOD_L), 4, true)
			if i2 > 0 and i2 % 4 != 2:
				U.tube(kit, prevp + Vector3(0.0, 0.8, 0.0), head - Vector3(0.0, 0.2, 0.0), 0.05, 0.05, U.matte(E.WOOD), 4, false)
			if i2 % 4 == 0:
				U.bulb(kit, head + Vector3(0.0, 0.1, 0.0), 0.1, U.glow(U.SUN))
			prevp = head
	# Haystacks, one knocked over, and corn shocks.
	for q: Vector3 in [Vector3(5.2, 0.0, 6.4), Vector3(8.2, 0.0, -6.8), Vector3(-6.6, 0.0, -8.6)]:
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(q.x, 0.5, q.z)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.9, 0.0), Vector2(0.95, 0.5), Vector2(0.7, 0.9), Vector2(0.0, 1.35)]), 8, U.matte("#EBC450"), true)
	kit.lathe(Transform3D(Basis(Vector3.FORWARD, 1.5), Vector3(-9.0, 0.9, -1.4)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.9, 0.0), Vector2(0.95, 0.5), Vector2(0.7, 0.9), Vector2(0.0, 1.35)]), 8, U.matte("#EBC450"), true)
	# Mailbox bent by the wind, a pumpkin patch and a scarecrow.
	var mb: Vector3 = Vector3(3.2, 0.4, 12.0)
	U.tube(kit, mb, mb + Vector3(0.4, 0.9, 0.0), 0.05, 0.05, U.matte(E.WOOD), 5, true)
	kit.lathe(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), mb + Vector3(0.45, 1.05, 0.0)), PackedVector2Array([Vector2(0.0, -0.3), Vector2(0.2, -0.3), Vector2(0.2, 0.3), Vector2(0.0, 0.3)]), 8, U.gloss(U.RED), true)
	for k: int in 5:
		var pp: Vector3 = Vector3(-4.8 + 0.7 * float(k % 3) + 0.3 * float(k / 3), 0.46, 6.6 - 0.7 * float(k / 3))
		U.ball(kit, pp + Vector3(0.0, 0.25, 0.0), 0.3, U.gloss(U.ORANGE), 8, 5, Vector3(1.1, 0.8, 1.1))
	var sc: Vector3 = Vector3(-3.6, 0.46, -9.0)
	U.tube(kit, sc, sc + Vector3(0.0, 2.2, 0.0), 0.06, 0.06, U.matte(E.WOOD), 5, true)
	U.tube(kit, sc + Vector3(-0.9, 1.7, 0.0), sc + Vector3(0.9, 1.7, 0.0), 0.05, 0.05, U.matte(E.WOOD), 5, true)
	kit.box(Transform3D(Basis.IDENTITY, sc + Vector3(0.0, 1.35, 0.0)), Vector3(0.28, 0.4, 0.15), U.gloss(U.ROYAL), 0.03)
	U.ball(kit, sc + Vector3(0.0, 2.2, 0.0), 0.26, U.matte("#EBC57D"), 8, 5)
	U.dome(kit, sc + Vector3(0.0, 2.35, 0.0), 0.38, U.matte(E.WOOD), 8, 3, 0.6)


static func _barn(kit: MeshKit) -> void:
	var at: Vector3 = Vector3(-8.0, 0.42, 6.4)
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, 0.55), at)
	var red: Color = U.gloss(U.RED)
	var dark: Color = U.tone(red, -0.3)
	var white: Color = U.gloss(U.WHITE)
	# Walls and gambrel roof as one profile, 4.6 m long along Z.
	var walls: PackedVector2Array = PackedVector2Array([Vector2(-2.1, 0.0), Vector2(2.1, 0.0), Vector2(2.1, 2.3), Vector2(1.5, 3.3), Vector2(0.0, 4.1), Vector2(-1.5, 3.3), Vector2(-2.1, 2.3)])
	U.plate(kit, walls, 4.6, xf, red)
	var roof: PackedVector2Array = PackedVector2Array([Vector2(2.35, 2.2), Vector2(1.65, 3.4), Vector2(0.0, 4.3), Vector2(-1.65, 3.4), Vector2(-2.35, 2.2), Vector2(-2.1, 2.2), Vector2(-1.5, 3.2), Vector2(0.0, 4.05), Vector2(1.5, 3.2), Vector2(2.1, 2.2)])
	var half: PackedVector2Array = PackedVector2Array([Vector2(0.0, 4.3), Vector2(1.65, 3.4), Vector2(2.35, 2.2), Vector2(2.1, 2.2), Vector2(1.5, 3.2), Vector2(0.0, 4.05)])
	U.plate(kit, half, 5.0, xf, U.gloss("#7C8AB8"))
	var lost: PackedVector2Array = PackedVector2Array([Vector2(0.0, 4.3), Vector2(-1.65, 3.4), Vector2(-2.35, 2.2), Vector2(-2.1, 2.2), Vector2(-1.5, 3.2), Vector2(0.0, 4.05)])
	U.plate(kit, lost, 5.0, Transform3D(Basis(Vector3(0.3, 0.9, 0.3).normalized(), 0.8) * xf.basis, Vector3(-10.6, 7.4, 8.0)), U.gloss("#7C8AB8"))
	for rf: float in [-1.6, 0.0, 1.6]:
		U.tube(kit, xf * Vector3(0.0, 4.0, rf), xf * Vector3(-2.0, 2.3, rf), 0.07, 0.07, U.matte(E.WOOD), 4, false)
	# Front (the +Z end): a big door with white X braces and a lit loft window.
	for fz: float in [-1.0, 1.0]:
		var zf: float = fz * 2.32
		U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, zf)), Vector3(1.0, 1.1, 0.04), white)
		U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, zf + fz * 0.03)), Vector3(0.9, 1.0, 0.03), dark)
		U.tube(kit, xf * Vector3(-0.9, 0.1, zf + fz * 0.08), xf * Vector3(0.9, 2.1, zf + fz * 0.08), 0.05, 0.05, white, 4, false)
		U.tube(kit, xf * Vector3(0.9, 0.1, zf + fz * 0.08), xf * Vector3(-0.9, 2.1, zf + fz * 0.08), 0.05, 0.05, white, 4, false)
		U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.95, zf + fz * 0.03)), Vector3(0.45, 0.4, 0.03), U.glow(U.SUN))
		U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.95, zf + fz * 0.06)), Vector3(0.05, 0.4, 0.02), white)
	# Side windows.
	for sx: float in [-1.0, 1.0]:
		for k: int in 2:
			U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(sx * 2.12, 1.4, -1.0 + 2.0 * float(k))), Vector3(0.03, 0.4, 0.35), U.glow(U.SUN))
			U.bx(kit, xf * Transform3D(Basis.IDENTITY, Vector3(sx * 2.15, 1.4, -1.0 + 2.0 * float(k))), Vector3(0.02, 0.05, 0.4), white)
	# A weathervane with a rooster that points into the wind.
	U.tube(kit, xf * Vector3(0.0, 4.3, 0.0), xf * Vector3(0.0, 5.3, 0.0), 0.03, 0.03, U.metal(U.GOLD), 4, false)
	U.plate(kit, PackedVector2Array([Vector2(-0.3, 0.0), Vector2(0.3, 0.0), Vector2(0.35, 0.3), Vector2(0.1, 0.35), Vector2(0.15, 0.55), Vector2(-0.1, 0.5), Vector2(-0.2, 0.25)]), 0.04, Transform3D(xf.basis, xf * Vector3(0.0, 5.3, 0.0)), U.metal(U.GOLD))
	# A silo next to it.
	var silo: Vector3 = Vector3(-10.4, 0.42, 3.6)
	U.striped(kit, Transform3D(Basis.IDENTITY, silo), PackedVector2Array([Vector2(1.2, 0.0), Vector2(1.2, 6.0)]), U.gloss("#C9D4F2"), U.gloss("#B5C2E8"), 12)
	for h: float in [1.5, 3.0, 4.5]:
		U.torus(kit, Transform3D(Basis.IDENTITY, silo + Vector3(0.0, h, 0.0)), 1.22, 0.05, U.metal(U.WARM), 12, 4)
	U.dome(kit, silo + Vector3(0.0, 6.0, 0.0), 1.25, U.gloss(U.RED), 12, 4, 0.8)
	U.ball(kit, silo + Vector3(0.0, 7.0, 0.0), 0.12, U.glow(U.SUN), 6, 3)


static func _farm(kit: MeshKit) -> void:
	# A tire swing and an old tractor wheel by the barn; a sign with a spiral.
	var sb: Vector3 = Vector3(7.2, 0.46, 7.6)
	U.sign_board(kit, sb, -0.3, 3.0, 0.8, U.matte(U.NAVY), U.metal(U.GOLD), U.glow(U.SUN), U.matte(E.WOOD))
	var cx: Vector3 = Vector3(sb.x, sb.y + 1.4, sb.z + 0.12)
	for k: int in 9:
		var a: float = float(k) * 0.9
		var r: float = 0.05 + 0.032 * float(k)
		var p: Vector3 = cx + Basis(Vector3.UP, -0.3) * Vector3(cos(a) * r, sin(a) * r, 0.0)
		U.bulb(kit, p, 0.05, U.glow(U.WHITE))
	# Hay bales stacked at the barn.
	for i: int in 3:
		kit.box(Transform3D(Basis(Vector3.UP, 0.55), Vector3(-6.0 + 0.8 * float(i % 2), 0.42 + 0.35 + 0.7 * float(i / 2), 7.6 - 0.55 * float(i % 2))), Vector3(0.7, 0.35, 0.4), U.matte("#EBC450"), 0.04)


# ----------------------------------------------------------------- funnel and cloud

static func _funnel(kit: MeshKit) -> void:
	var violet: Color = U.gloss(E.STORM)
	var dark: Color = U.gloss(E.STORM_D)
	var pale: Color = U.gloss("#B9C4EA")
	var top: float = CLOUD_Y - FUNNEL_Y
	# A swirl: bands of dark and pale, a little twisted from drum to drum.
	var n: int = 14
	var h: float = top / float(n)
	for i: int in n:
		var t0: float = float(i) / float(n)
		var t1: float = float(i + 1) / float(n)
		var r0: float = 0.55 + 4.5 * pow(t0, 1.35)
		var r1: float = 0.55 + 4.5 * pow(t1, 1.35)
		var ca: Color = violet if i % 3 != 1 else dark
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r0, h * float(i)), Vector2(r1, h * float(i + 1))]), 12, ca, true, 0.3 * float(i), PackedColorArray([ca, ca, pale if i % 2 == 0 else ca, ca]))
	# A debris ring: boards, a bucket, a hat and a lost boot caught on the way up.
	var debris: Array[Vector4] = [Vector4(2.0, 2.6, 0.2, 0.0), Vector4(3.6, 4.4, 2.0, 1.0), Vector4(2.6, 6.2, 3.3, 2.0), Vector4(3.5, 8.0, 4.4, 3.0), Vector4(4.4, 10.0, 5.6, 4.0), Vector4(3.4, 3.2, 5.2, 5.0)]
	for d: Vector4 in debris:
		var rr: float = 0.55 + 4.5 * pow(d.y / top, 1.35) + 0.35
		var pos: Vector3 = Vector3(cos(d.z) * rr, d.y, sin(d.z) * rr)
		match int(d.w):
			0, 4:
				kit.box(Transform3D(Basis(Vector3.UP, d.z) * Basis(Vector3.FORWARD, 0.4), pos), Vector3(0.6, 0.06, 0.14), U.matte(E.WOOD_L), 0.0)
			1:
				U.tube(kit, pos, pos + Vector3(0.0, 0.5, 0.0), 0.22, 0.3, U.gloss(U.TEAL), 8, true)
			2:
				U.dome(kit, pos, 0.35, U.matte("#EBC57D"), 8, 3, 0.7)
				kit.cylinder(pos + Vector3(0.0, -0.02, 0.0), pos + Vector3(0.0, 0.0, 0.0), 0.55, 0.55, 10, U.matte("#EBC57D"), true, true)
			3:
				_cow(kit, pos, d.z)
			_:
				U.tube(kit, pos, pos + Vector3(0.0, 0.5, 0.0), 0.12, 0.14, U.gloss(U.RED), 6, true)


static func _cow(kit: MeshKit, p: Vector3, yaw: float) -> void:
	var b: Basis = Basis(Vector3.UP, -yaw) * Basis(Vector3(0.0, 0.0, 1.0), 0.5)
	var white: Color = U.gloss(U.WHITE)
	var black: Color = U.matte(U.NAVY)
	var pink: Color = U.gloss(U.PINK)
	kit.sphere(p, 0.45, white, 9, 6, true, Vector3(1.5, 0.9, 0.95), b)
	for s: Vector3 in [Vector3(0.2, 0.3, 0.2), Vector3(-0.3, 0.25, -0.3)]:
		kit.sphere(p + b * s, 0.22, black, 6, 4, true, Vector3(1.0, 0.5, 1.0), b)
	U.ball(kit, p + b * Vector3(0.78, 0.2, 0.0), 0.28, white, 8, 5)
	U.ball(kit, p + b * Vector3(1.0, 0.1, 0.0), 0.15, pink, 6, 4, Vector3(1.0, 0.8, 1.3))
	for sz: float in [-1.0, 1.0]:
		U.tube(kit, p + b * Vector3(0.72, 0.42, sz * 0.14), p + b * Vector3(0.82, 0.62, sz * 0.24), 0.03, 0.02, U.gloss(U.SUN), 4, false)
		U.ball(kit, p + b * Vector3(0.82, 0.3, sz * 0.2), 0.08, black, 5, 3)
		for sx: float in [-0.35, 0.35]:
			U.tube(kit, p + b * Vector3(sx, -0.2, sz * 0.2), p + b * Vector3(sx + 0.15, -0.65, sz * 0.2), 0.07, 0.06, white, 5, false)
		# Small blue wings: the wind has her.
		kit.tri_flat(p + b * Vector3(0.0, 0.3, sz * 0.2), p + b * Vector3(-0.3, 0.9, sz * 0.9), p + b * Vector3(0.3, 0.5, sz * 0.7), U.gloss(U.SKY), b * Vector3(0.0, 0.0, sz))
		kit.tri_flat(p + b * Vector3(0.0, 0.3, sz * 0.2), p + b * Vector3(-0.3, 0.9, sz * 0.9), p + b * Vector3(0.3, 0.5, sz * 0.7), U.gloss(U.SKY), b * Vector3(0.0, 0.0, -sz))


static func _cloud(kit: MeshKit) -> void:
	var y0: float = CLOUD_Y - FUNNEL_Y
	var low: Color = U.matte(E.STORM_D)
	var mid: Color = U.matte(E.STORM)
	var top: Color = U.matte("#A9B6E2")
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y0, 0.0)), PackedVector2Array([Vector2(0.0, -0.4), Vector2(3.4, -0.35), Vector2(5.4, 0.0), Vector2(5.6, 0.6), Vector2(4.6, 1.4), Vector2(0.0, 1.6)]), 16, low, true)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0 + 0.2
		U.ball(kit, Vector3(cos(a) * 4.3, y0 + 0.5 + 0.35 * float(i % 3), sin(a) * 4.3), 2.0 - 0.2 * float(i % 2), mid if i % 3 != 0 else low, 10, 6, Vector3(1.25, 0.7, 1.25))
	for j: int in 5:
		var b: float = TAU * float(j) / 5.0
		U.ball(kit, Vector3(cos(b) * 2.6, y0 + 1.5 + 0.3 * float(j % 2), sin(b) * 2.6), 2.1, top if j % 2 == 0 else mid, 10, 6, Vector3(1.2, 0.7, 1.2))
	U.ball(kit, Vector3(0.0, y0 + 2.4, 0.0), 2.6, top, 10, 6, Vector3(1.2, 0.65, 1.2))
	# Lightning hangs under the edge of the cloud and crackles over its flank, and glows.
	var bolt: PackedVector2Array = PackedVector2Array([Vector2(0.2, 0.0), Vector2(-0.35, -0.0), Vector2(-0.6, -1.5), Vector2(-0.15, -1.5), Vector2(-0.55, -3.0), Vector2(0.4, -1.3), Vector2(0.0, -1.3)])
	for k: int in 3:
		var ang: float = TAU * (float(k) + 0.5) / 3.0
		var rr: float = 4.6
		var bx: Vector3 = Vector3(cos(ang) * rr, y0 - 0.2, sin(ang) * rr)
		U.plate(kit, bolt, 0.18, Transform3D(Basis(Vector3.UP, -ang + PI * 0.5), bx), U.glow(U.SUN))
	# A rain curtain's worth of drops under the cloud edge.
	for r: int in 10:
		var ar: float = TAU * float(r) / 10.0 + 0.3
		var rp: Vector3 = Vector3(cos(ar) * 3.3, y0 - 0.6, sin(ar) * 3.3)
		U.tube(kit, rp, rp + Vector3(0.0, -1.1, 0.0), 0.03, 0.02, U.glass(U.SKY), 4, false)


# ----------------------------------------------------------------- hub, arms, trucks

static func _hub(kit: MeshKit) -> void:
	var yellow: Color = U.gloss(U.SUN)
	var navy: Color = U.gloss(U.NAVY)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.75, -0.55), Vector2(3.6, -0.55), Vector2(3.7, -0.3), Vector2(3.7, 0.3), Vector2(3.5, 0.55), Vector2(2.75, 0.55)]), 18, navy, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 3.7, 0.12, yellow, 18, 5)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.58, 0.0)), 3.3, 18, 0.1, E.cl([U.glow(U.SUN), U.glow(U.SKY)]))
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		U.ball(kit, Vector3(cos(a), 0.0, sin(a)) * 3.75, 0.3, U.metal(U.GOLD), 8, 4)


static func _arm(kit: MeshKit) -> void:
	var navy: Color = U.gloss(U.NAVY)
	var yellow: Color = U.gloss(U.SUN)
	var steel: Color = U.metal(U.WARM)
	U.tube(kit, Vector3(3.5, -0.05, 0.0), Vector3(ARM_LEN, -0.05, 0.0), 0.22, 0.2, navy, 8, true)
	for k: int in 5:
		var x: float = 4.2 + 0.7 * float(k)
		U.tube(kit, Vector3(x, -0.05, 0.0), Vector3(x + 0.2, -0.05, 0.0), 0.26, 0.26, yellow if k % 2 == 0 else U.gloss(U.WHITE), 8, false)
	# A mast near the hub and two stay cables to the arm.
	U.tube(kit, Vector3(3.9, 0.0, 0.0), Vector3(3.9, 3.0, 0.0), 0.1, 0.07, steel, 6, true)
	U.ball(kit, Vector3(3.9, 3.1, 0.0), 0.16, U.glow(U.SKY), 7, 4)
	U.tube(kit, Vector3(3.9, 3.0, 0.0), Vector3(ARM_LEN - 0.6, 0.0, 0.0), 0.04, 0.04, steel, 4, false)
	U.tube(kit, Vector3(3.9, 3.0, 0.0), Vector3(5.6, 0.0, 0.0), 0.04, 0.04, steel, 4, false)
	# The end plate the truck stands on.
	kit.cylinder(Vector3(ARM_LEN, -0.2, 0.0), Vector3(ARM_LEN, 0.0, 0.0), 0.55, 0.5, 10, navy, true, true)


## Truck origin: the middle of the floor. It faces -Z, 1.9 wide, 3.4 long.
static func _truck(kit: MeshKit, index: int) -> void:
	var body: Color = U.gloss(U.SKY)
	var dark: Color = U.tone(body, -0.28)
	var yellow: Color = U.gloss(U.SUN)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var steel: Color = U.metal(U.WARM)
	# Floor, hood, fenders.
	kit.block(Vector3(-0.92, -0.05, -1.0), Vector3(0.92, 0.2, 1.7), body, 0.05, 1)
	kit.block(Vector3(-0.92, 0.0, -1.7), Vector3(0.92, 0.75, -0.9), body, 0.1, 1)
	kit.block(Vector3(-0.5, 0.75, -1.65), Vector3(0.5, 0.82, -0.95), yellow, 0.03, 1)
	for sx: float in [-1.0, 1.0]:
		# Door panels (low, so riders stay in view), side stripes, bed walls.
		kit.block(Vector3(sx * 0.92 - 0.05, 0.2, -0.9), Vector3(sx * 0.92 + 0.05, 0.85, 0.3), body, 0.03, 1)
		kit.block(Vector3(sx * 0.92 - 0.05, 0.2, 0.3), Vector3(sx * 0.92 + 0.05, 0.8, 1.7), body, 0.03, 1)
		U.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx * 0.98, 0.5, 0.0)), Vector3(0.02, 0.06, 1.65), yellow)
		# Wheels.
		for wz: float in [-1.05, 1.0]:
			kit.cylinder(Vector3(sx * 0.82, -0.2, wz), Vector3(sx * 1.08, -0.2, wz), 0.45, 0.45, 10, navy, true, true)
			kit.cylinder(Vector3(sx * 1.08, -0.2, wz), Vector3(sx * 1.12, -0.2, wz), 0.24, 0.24, 8, yellow, true, true)
		# Headlights.
		U.ball(kit, Vector3(sx * 0.6, 0.45, -1.72), 0.14, U.glow(U.SUN), 7, 4)
		# Windscreen posts and mirrors.
		U.tube(kit, Vector3(sx * 0.88, 0.85, -0.9), Vector3(sx * 0.88, 1.9, -0.45), 0.05, 0.05, dark, 5, false)
		U.tube(kit, Vector3(sx * 0.88, 0.85, 0.3), Vector3(sx * 0.88, 1.9, 0.3), 0.05, 0.05, dark, 5, false)
	kit.block(Vector3(-0.9, 1.9, -0.5), Vector3(0.9, 2.0, 0.35), body, 0.03, 1)
	kit.block(Vector3(-0.84, 0.9, -0.94), Vector3(0.84, 1.88, -0.88), U.glass(U.SKY), 0.0)
	# Cab back wall, tailgate, bumper, bench cushions.
	kit.block(Vector3(-0.9, 0.2, 0.25), Vector3(0.9, 1.5, 0.35), body, 0.03, 1)
	kit.block(Vector3(-0.9, 0.2, 1.7), Vector3(0.9, 0.85, 1.78), dark, 0.03, 1)
	kit.block(Vector3(-0.95, -0.05, -1.78), Vector3(0.95, 0.2, -1.62), steel, 0.04, 1)
	# Cab seats (two) and bed seats (two) on the floor of the truck.
	for k: int in 4:
		var x: float = -0.4 if k % 2 == 0 else 0.4
		var z: float = -0.25 if k < 2 else 1.15
		U.seat(kit, Transform3D(Basis.IDENTITY, Vector3(x, 0.82, z)), yellow if k < 2 else white, steel, 0.5)
	# Roof gear, a different gadget on every truck.
	var rg: Vector3 = Vector3(0.0, 2.0, -0.07)
	match index:
		0:
			kit.lathe(Transform3D(Basis.IDENTITY, rg), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.0), Vector2(0.4, 0.25), Vector2(0.0, 0.6)]), 8, white, true)
			U.ball(kit, rg + Vector3(0.0, 0.65, 0.0), 0.08, U.glow(U.RED), 5, 3)
		1:
			kit.lathe(Transform3D(Basis(Vector3.RIGHT, -0.9), rg + Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(0.0, -0.1), Vector2(0.35, 0.0), Vector2(0.55, 0.2), Vector2(0.5, 0.2), Vector2(0.3, 0.05), Vector2(0.0, -0.04)]), 10, white, true)
			U.tube(kit, rg, rg + Vector3(0.0, 0.5, 0.0), 0.04, 0.04, steel, 4, false)
		2:
			U.tube(kit, rg, rg + Vector3(0.0, 1.2, 0.0), 0.03, 0.03, steel, 4, false)
			U.pennant(kit, rg + Vector3(0.0, 1.15, 0.0), Vector3(1.0, 0.0, 0.0), 0.5, U.gloss(U.RED))
		3:
			kit.block(rg + Vector3(-0.6, 0.0, -0.1), rg + Vector3(0.6, 0.16, 0.1), navy, 0.02, 1)
			U.ball(kit, rg + Vector3(-0.45, 0.2, 0.0), 0.12, U.glow(U.RED), 6, 3)
			U.ball(kit, rg + Vector3(0.45, 0.2, 0.0), 0.12, U.glow(U.SKY), 6, 3)
			U.ball(kit, rg + Vector3(0.0, 0.2, 0.0), 0.12, U.glow(U.SUN), 6, 3)
		4:
			U.tube(kit, rg, rg + Vector3(0.0, 1.4, 0.0), 0.02, 0.02, white, 4, false)
			U.ball(kit, rg + Vector3(0.0, 1.7, 0.0), 0.3, U.gloss(U.CORAL), 8, 5)
		_:
			for sx3: float in [-1.0, 0.0, 1.0]:
				U.tube(kit, rg + Vector3(sx3 * 0.2, 0.0, 0.0), rg + Vector3(sx3 * 0.5, 0.75, 0.0), 0.03, 0.03, steel, 4, false)
			kit.box(Transform3D(Basis.IDENTITY, rg + Vector3(0.0, 0.8, 0.0)), Vector3(0.18, 0.12, 0.14), navy, 0.02)
			U.ball(kit, rg + Vector3(0.0, 0.8, -0.16), 0.08, U.glow(U.SUN), 5, 3)
