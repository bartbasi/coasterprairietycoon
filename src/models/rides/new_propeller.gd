# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Propeller: one blade shaped arm, forty meters across, turning on two flat A
## frames over an airfield apron. At each tip a round cage with eight riders
## rolls freely about the arm while the arm turns. A striped spinner turns on
## the nose, a hangar stands behind, a small biplane waits in front and a wind
## sock swings on the corner mast. 5 by 4 tiles. Palette: sun yellow, coral
## red, royal blue, white, navy and sky.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const H: GDScript = preload("res://src/models/rides/new_util_h.gd")

const AXH: float = 24.0
const CAR_X: float = 17.6
const CAGE_R: float = 1.7
const FZ: float = 3.2
const FOOT: float = 7.4


## Half height of the blade at x along the arm.
static func blade_w(x: float) -> float:
	var ax: float = absf(x)
	if ax < 5.0:
		return 1.9 + 0.9 * smoothstep(1.8, 5.0, ax)
	return 2.8 - 1.7 * smoothstep(5.0, 15.0, ax)


## The outline of the blade between x0 and x1 (positive side), in x and y.
static func blade_slice(x0: float, x1: float, grow: float = 0.0) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = maxi(3, int((x1 - x0) / 1.5))
	for i: int in n + 1:
		var x: float = lerpf(x0, x1, float(i) / float(n))
		pts.append(Vector2(x, blade_w(x) + grow))
	for j: int in n + 1:
		var x2: float = lerpf(x1, x0, float(j) / float(n))
		pts.append(Vector2(x2, -blade_w(x2) - grow))
	return pts


## The same outline turned about the origin, for the blade on the other side.
static func mirrored(pts: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		out.append(Vector2(-p.x, -p.y))
	return out


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var sun: Color = U.gloss(U.SUN)
	var coral: Color = U.gloss(U.CORAL)
	var red: Color = U.gloss(U.RED)
	var royal: Color = U.gloss(U.ROYAL)
	var sky: Color = U.gloss(U.SKY)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var orange: Color = U.gloss(U.ORANGE)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.SKY)
	var bulbs: Array[Color] = [bulb_a, bulb_b]
	var deck: float = H.stone_base(kit, 9.8, 7.8, U.matte(U.WARM), U.tone(U.matte(U.NAVY), 0.12), U.gloss(U.WHITE), U.glow(U.SUN), 11)
	# Runway marks: a dashed white line down the middle of the apron.
	for i: int in 7:
		var x: float = -7.8 + float(i) * 2.6
		kit.block(Vector3(x, deck + 0.02, -0.12), Vector3(x + 1.4, deck + 0.04, 0.12), white, 0.0)
	# Grass verges at the back corners and a wider, brighter runway centre line.
	var grass: Color = U.tone(U.matte(U.MINT), -0.35)
	for gs: float in [-1.0, 1.0]:
		kit.block(Vector3(5.8 * gs - 1.5, deck, -7.1), Vector3(5.8 * gs + 1.5, deck + 0.14, -2.8), grass, 0.1, 1)
		kit.block(Vector3(7.4 * gs - 1.0, deck, 1.8), Vector3(7.4 * gs + 1.0, deck + 0.12, 4.2), grass, 0.1, 1)
	# Two flat A frames, one each side of the blades.
	for sz: float in [-1.0, 1.0]:
		var apex: Vector3 = Vector3(0.0, AXH + 0.6, sz * FZ)
		H.aframe(kit, apex, deck, FOOT, 0.85, sun, white, steel, bulbs, 0.12)
		kit.block(Vector3(-1.0, AXH - 1.0, sz * FZ - 0.5), Vector3(1.0, AXH + 0.7, sz * FZ + 0.5), royal, 0.12, 1)
		U.dome(kit, Vector3(0.0, AXH + 0.7, sz * FZ), 0.7, gold, 10, 4)
	# The windows of the frames: a lit diamond near the top of each.
	U.tube(kit, Vector3(0.0, AXH, -FZ - 0.8), Vector3(0.0, AXH, FZ + 0.8), 0.28, 0.28, steel, 8, true)
	# The hangar behind: a half barrel with ribs and big doors at both ends.
	var hx0: float = -5.0
	var hx1: float = 5.0
	var hz: float = -5.5
	var hr: float = 2.5
	var arch: PackedVector2Array = PackedVector2Array()
	for k: int in 13:
		var a: float = PI * float(k) / 12.0
		arch.append(Vector2(-hr * sin(a), hr * cos(a)))
	var to_x: Transform3D = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(hx0, deck, hz))
	kit.extrude(arch, 0.0, hx1 - hx0, white, to_x)
	for k2: int in 6:
		var rx: float = hx0 + 0.9 + float(k2) * 1.64
		for a2: int in 8:
			var ang0: float = PI * float(a2) / 8.0
			var ang1: float = PI * float(a2 + 1) / 8.0
			var p0: Vector3 = Vector3(rx, deck + hr * sin(ang0) * 1.03, hz + hr * cos(ang0) * 1.03)
			var p1: Vector3 = Vector3(rx, deck + hr * sin(ang1) * 1.03, hz + hr * cos(ang1) * 1.03)
			U.tube(kit, p0, p1, 0.1, 0.1, royal if k2 % 2 == 0 else navy, 4, false)
	for dx: float in [hx0 - 0.03, hx1 + 0.03]:
		var dir: float = -1.0 if dx < 0.0 else 1.0
		for i2: int in 6:
			var sy: float = 0.0 + float(i2) * 0.5
			for leaf: float in [-1.0, 1.0]:
				var z0: float = hz + 0.85 * leaf
				var z1: float = hz + 1.75 * leaf
				kit.block(Vector3(dx + (0.0 if dir > 0.0 else -0.1), deck + sy, minf(z0, z1)), Vector3(dx + (0.1 if dir > 0.0 else 0.0), deck + sy + 0.5, maxf(z0, z1)), orange if i2 % 2 == 0 else sun, 0.0)
		kit.block(Vector3(dx - 0.04, deck, hz - 0.85), Vector3(dx + 0.04, deck + 3.0, hz + 0.85), navy, 0.0)
		kit.block(Vector3(dx - 0.05 * dir, deck + 0.0, hz - 0.5), Vector3(dx + 0.05 * dir, deck + 2.2, hz + 0.5), U.glow(U.SUN), 0.0)
	kit.block(Vector3(hx0 + 0.4, deck + hr - 0.2, hz - 0.2), Vector3(hx1 - 0.4, deck + hr + 0.35, hz + 0.2), coral, 0.08, 1)
	for k3: int in 5:
		U.bulb(kit, Vector3(hx0 + 1.2 + float(k3) * 1.9, deck + hr + 0.45, hz), 0.13, bulbs[k3 % 2])
	# A pair of oil drums and a step ladder by the hangar.
	for dxo: float in [-7.4, -6.6]:
		U.tube(kit, Vector3(dxo, deck, -6.9), Vector3(dxo, deck + 0.9, -6.9), 0.36, 0.36, red if dxo < -7.0 else royal, 10, true)
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(dxo, deck + 0.45, -6.9)), 0.36, 0.04, white, 10, 4)
	for bxo: float in [-8.2, -7.4, -6.6, -7.8, -7.0]:
		var bzo: float = -6.9 if bxo > -7.5 or bxo < -7.9 else -6.0
		U.tube(kit, Vector3(bxo, deck, bzo - 1.0), Vector3(bxo, deck + 0.9, bzo - 1.0), 0.36, 0.36, orange, 10, true)
	for li: int in 8:
		U.bulb(kit, Vector3(-7.8 + float(li) * 2.2, deck + 0.1, 0.9), 0.13, bulbs[li % 2])
		U.bulb(kit, Vector3(-7.8 + float(li) * 2.2, deck + 0.1, -0.9), 0.13, bulbs[li % 2])
	# The biplane waits on the apron, nose to the right.
	_biplane(kit, Vector3(-5.0, deck + 0.0, 5.4), coral, white, sun, navy)
	# The corner mast of the wind sock, and the booth and sign in front.
	U.tube(kit, Vector3(8.6, deck, -6.6), Vector3(8.6, deck + 5.6, -6.6), 0.1, 0.07, white, 6, true)
	U.ball(kit, Vector3(8.6, deck + 5.7, -6.6), 0.14, gold, 8, 5)
	U.booth(kit, Vector3(7.6, deck, 5.8), 0.0, white, coral, sun, U.glass(U.SKY), bulb_a)
	U.sign_board(kit, Vector3(1.6, deck, 6.6), 0.0, 4.4, 0.9, navy, gold, bulb_a, steel)
	U.plate(kit, PackedVector2Array([Vector2(-0.5, 0.0), Vector2(-0.12, 0.62), Vector2(0.5, 0.0), Vector2(-0.12, -0.62)]), 0.1, Transform3D(Basis.IDENTITY, Vector3(1.6, deck + 1.47, 6.76)), U.glow(U.SUN))
	U.railing(kit, Vector3(-9.6, deck, 7.4), Vector3(-1.0, deck, 7.4), 0.9, white, coral, 1.2)
	# A crane jib on the back frame: a boom, a cable and a hook.
	kit.block(Vector3(-0.5, AXH + 1.6, -FZ - 5.0), Vector3(0.5, AXH + 2.4, -FZ), coral, 0.08, 1)
	U.tube(kit, Vector3(0.0, AXH + 2.4, -FZ - 4.6), Vector3(0.0, AXH - 3.0, -FZ - 4.6), 0.06, 0.06, steel, 4, false)
	U.ball(kit, Vector3(0.0, AXH - 3.3, -FZ - 4.6), 0.3, gold, 6, 4)
	H.paint(kit, [sun, coral, royal, navy] as Array[Color])
	result.lights = [Vector3(0.0, AXH, 0.0), Vector3(0.0, 2.4, -5.5), Vector3(8.6, 5.5, -6.6), Vector3(-4.0, 2.0, 7.0)]
	# --- The arm -------------------------------------------------------------
	var arm: MeshKit = MeshKit.new()
	var bl: PackedVector2Array = blade_slice(1.9, 15.0)
	U.plate(arm, bl, 0.5, Transform3D.IDENTITY, sun)
	U.plate(arm, mirrored(bl), 0.5, Transform3D.IDENTITY, sun)
	# Painted tips and stripes on both faces.
	for side: float in [-1.0, 1.0]:
		for stripe: Array in [[9.0, 10.2, 0.0], [10.2, 11.4, 1.0], [11.4, 12.6, 0.0], [12.6, 15.0, 2.0]]:
			var col: Color = white
			if int(stripe[2]) == 1:
				col = royal
			elif int(stripe[2]) == 2:
				col = coral
			var sl: PackedVector2Array = blade_slice(float(stripe[0]), float(stripe[1]), 0.0)
			if side < 0.0:
				sl = mirrored(sl)
			U.plate(arm, sl, 0.56, Transform3D.IDENTITY, col)
		for rk: int in 14:
			var rx_: float = 2.6 + float(rk) * 0.88
			for rs: float in [-1.0, 1.0]:
				U.ball(arm, Vector3(rx_ * side, (blade_w(rx_) - 0.3) * rs, 0.3), 0.08, gold, 5, 3)
				U.ball(arm, Vector3(rx_ * side, (blade_w(rx_) - 0.3) * rs, -0.3), 0.08, gold, 5, 3)
		# Lamps along both edges and a glowing tip, to be seen at night.
		for lk: int in 12:
			var lx: float = 2.2 + float(lk) * 1.1
			for ls: float in [-1.0, 1.0]:
				U.bulb(arm, Vector3(lx * side, (blade_w(lx) + 0.1) * ls, 0.0), 0.22, U.glow(U.WARM))
		U.ball(arm, Vector3(15.1 * side, 0.0, 0.0), 0.55, U.glow(U.SUN), 8, 5)
		# A line of bulbs along each face of the blade.
		for k4: int in 7:
			var bx: float = 3.4 + float(k4) * 1.0
			for fz: float in [-0.34, 0.34]:
				U.bulb(arm, Vector3(bx * side, 0.0, fz), 0.12, bulbs[k4 % 2])
		# The yoke at the tip, a stub with a collar the car turns on.
		U.tube(arm, Vector3(14.9 * side, 0.0, 0.0), Vector3(15.9 * side, 0.0, 0.0), 0.62, 0.5, navy, 10, true)
		U.tube(arm, Vector3(15.6 * side, 0.0, 0.0), Vector3(16.0 * side, 0.0, 0.0), 0.7, 0.7, gold, 10, true)
		U.tube(arm, Vector3(15.9 * side, 0.0, 0.0), Vector3(CAR_X * side, 0.0, 0.0), 0.22, 0.22, steel, 6, true)
	# The hub drum with bolts.
	arm.cylinder(Vector3(0.0, 0.0, -1.35), Vector3(0.0, 0.0, 1.35), 2.2, 2.2, 18, royal, true, true)
	U.torus(arm, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 1.35)), 2.2, 0.16, gold, 18, 6)
	U.torus(arm, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -1.35)), 2.2, 0.16, gold, 18, 6)
	for k5: int in 10:
		var ba: float = TAU * float(k5) / 10.0
		U.ball(arm, Vector3(cos(ba) * 1.7, sin(ba) * 1.7, 1.45), 0.14, white, 6, 3)
	for eh: int in 12:
		if eh % 6 == 0:
			continue
		var ea: float = TAU * float(eh) / 12.0
		var ed: Vector3 = Vector3(cos(ea), sin(ea), 0.0)
		U.tube(arm, ed * 1.9, ed * 3.0, 0.5, 0.42, steel, 8, true)
		U.tube(arm, ed * 3.0, ed * 3.25, 0.55, 0.55, gold, 8, true)
	U.tube(arm, Vector3(0.0, 0.0, -3.8), Vector3(0.0, 0.0, 3.5), 0.3, 0.3, steel, 8, true)
	U.ball(arm, Vector3(0.0, 0.0, -3.9), 0.5, gold, 8, 5)
	H.paint(arm, [sun, coral, royal, navy] as Array[Color])
	var arm_i: int = ContentUtil.add_part(result, arm, Transform3D(Basis.IDENTITY, Vector3(0.0, AXH, 0.0)), -1, "spin", Vector3.BACK, 0.3, 0.0, 0.0)
	# --- The two cages --------------------------------------------------------
	for cs: float in [-1.0, 1.0]:
		var body: Color = coral if cs > 0.0 else royal
		var second: Color = white
		var trim: Color = sun if cs > 0.0 else sky
		var car: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = []
		for rx2: float in [-1.15, 1.15]:
			U.torus(car, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(rx2, 0.0, 0.0)), CAGE_R, 0.15, body, 18, 6)
		U.torus(car, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.0, 0.0)), CAGE_R + 0.02, 0.09, trim, 18, 5)
		for k6: int in 8:
			var ca: float = TAU * float(k6) / 8.0 + PI / 8.0
			var py: float = sin(ca) * CAGE_R
			var pz: float = cos(ca) * CAGE_R
			U.tube(car, Vector3(-1.2, py, pz), Vector3(1.2, py, pz), 0.1, 0.1, body if k6 % 2 == 0 else second, 5, false)
		for ex: float in [-1.0, 1.0]:
			for k7: int in 6:
				var sa: float = TAU * float(k7) / 6.0
				var p0: Vector3 = Vector3(1.15 * ex + 0.62 * ex, cos(sa) * 0.15, sin(sa) * 0.15)
				var p1: Vector3 = Vector3(1.15 * ex + 0.3 * ex, cos(sa) * CAGE_R * 0.7, sin(sa) * CAGE_R * 0.7)
				U.tube(car, p0, p1, 0.07, 0.07, trim if k7 % 2 == 0 else white, 4, false)
			U.ball(car, Vector3(1.8 * ex, 0.0, 0.0), 0.22, gold, 8, 5)
		U.tube(car, Vector3(-1.3, 0.0, 0.0), Vector3(1.3, 0.0, 0.0), 0.2, 0.2, steel, 6, true)
		car.box(Transform3D.IDENTITY, Vector3(0.7, 0.14, 2.3), body, 0.05)
		car.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), Vector3(0.5, 0.12, 0.6), trim, 0.05)
		U.tube(car, Vector3(1.8 * cs, 0.0, 0.0), Vector3(3.4 * cs, 0.0, 0.0), 0.22, 0.14, body, 6, true)
		car.sphere(Vector3(0.0, 0.0, 0.0), 0.62, U.glow(U.SKY), 8, 5, true, Vector3(1.0, 0.7, 0.7))
		U.ball(car, Vector3(2.0 * cs, 0.0, 0.0), 0.4, U.glow(U.WARM), 8, 5)
		car.box(Transform3D(Basis.IDENTITY, Vector3(3.1 * cs, 0.5, 0.0)), Vector3(0.45, 0.6, 0.07), trim, 0.03)
		car.box(Transform3D(Basis.IDENTITY, Vector3(3.1 * cs, 0.0, 0.0)), Vector3(0.45, 0.07, 1.0), body, 0.03)
		for wz: float in [-1.0, 1.0]:
			car.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 2.0 * wz)), Vector3(0.5, 0.12, 0.3), sun, 0.03)
			U.bulb(car, Vector3(0.0, 0.16, 2.3 * wz), 0.28, U.glow(U.RED) if wz < 0.0 else U.glow(U.MINT))
		for rx3: float in [-0.75, 0.75]:
			var fwd: Vector3 = Vector3(rx3 / absf(rx3), 0.0, 0.0)
			for k8: int in 4:
				var sa2: float = TAU * float(k8) / 4.0 + PI * 0.25
				var radial: Vector3 = Vector3(0.0, cos(sa2), sin(sa2))
				var at: Vector3 = Vector3(rx3, 0.0, 0.0) + radial * 1.32
				var basis: Basis = Basis.looking_at(fwd, -radial)
				var xf: Transform3D = Transform3D(basis, at)
				H.seat(car, xf, white if (k8 + int(rx3 > 0.0)) % 2 == 0 else trim, navy, 0.5)
				seats.append(xf)
		H.paint(car, [sun, coral, royal, navy] as Array[Color])
		var car_i: int = ContentUtil.add_part(result, car, Transform3D(Basis.IDENTITY, Vector3(CAR_X * cs, 0.0, 0.0)), arm_i, "spin", Vector3.RIGHT, 0.9 if cs > 0.0 else -0.75, 0.0, 0.0)
		for xf3: Transform3D in seats:
			ContentUtil.add_seat(result, car_i, xf3)
	# --- Spinner on the nose --------------------------------------------------
	var spin: MeshKit = MeshKit.new()
	var cone_prof: PackedVector2Array = PackedVector2Array([Vector2(1.5, 0.0), Vector2(1.45, 0.6), Vector2(1.0, 1.6), Vector2(0.5, 2.3), Vector2(0.0, 2.7)])
	var tf: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	spin.lathe(tf, cone_prof, 12, coral, true, 0.0, PackedColorArray([coral, white, coral, royal, sun, white]))
	U.tube(spin, Vector3(0.0, 0.0, -0.2), Vector3(0.0, 0.0, 0.2), 1.55, 1.55, gold, 12, true)
	for k9: int in 3:
		var qa: float = TAU * float(k9) / 3.0
		U.ball(spin, Vector3(cos(qa) * 1.1, sin(qa) * 1.1, 0.55), 0.17, U.glow(U.SUN), 6, 3)
	H.paint(spin, [sun, coral, royal, navy] as Array[Color])
	ContentUtil.add_part(result, spin, Transform3D(Basis.IDENTITY, Vector3(0.0, AXH, 3.7)), -1, "spin", Vector3.BACK, 1.5, 0.0, 0.0)
	# --- The wind sock ---------------------------------------------------------
	var sock: MeshKit = MeshKit.new()
	var sock_cols: PackedColorArray = PackedColorArray([orange, white])
	var sp: PackedVector2Array = PackedVector2Array([Vector2(0.55, 0.0), Vector2(0.5, 0.7), Vector2(0.4, 1.4), Vector2(0.3, 2.1), Vector2(0.22, 2.8)])
	sock.lathe(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO), sp, 10, orange, true, 0.0, sock_cols)
	U.torus(sock, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO), 0.56, 0.05, steel, 10, 4)
	ContentUtil.set_idle(result, ContentUtil.add_part(result, sock, Transform3D(Basis.IDENTITY, Vector3(8.6, deck + 5.3, -6.6)), -1, "swing", Vector3.UP, 0.4, 0.45, 0.0), 0.7)
	return ContentUtil.finish(result, kit)


## A small two wing plane, nose along +X, standing on its wheels at base.
static func _biplane(kit: MeshKit, base: Vector3, body: Color, wing: Color, trim: Color, dark: Color) -> void:
	kit.sphere(base + Vector3(0.0, 0.95, 0.0), 0.5, body, 10, 6, true, Vector3(2.1, 0.8, 0.8))
	kit.cylinder(base + Vector3(-0.7, 0.98, 0.0), base + Vector3(-2.0, 1.2, 0.0), 0.38, 0.1, 8, body, true, true)
	kit.block(base + Vector3(-2.35, 1.2, -0.04), base + Vector3(-1.75, 1.95, 0.04), trim, 0.0)
	kit.block(base + Vector3(-2.2, 1.0, -0.8), base + Vector3(-1.7, 1.08, 0.8), wing, 0.0)
	for wy: float in [0.7, 1.75]:
		kit.block(base + Vector3(-0.3, wy, -1.9), base + Vector3(0.5, wy + 0.08, 1.9), wing if wy < 1.0 else trim, 0.02, 1)
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-0.1, 0.35]:
			kit.cylinder(base + Vector3(sx, 0.78, sz * 1.3), base + Vector3(sx, 1.78, sz * 1.3), 0.04, 0.04, 4, dark, false, false)
		kit.cylinder(base + Vector3(0.45, 0.5, sz * 0.38), base + Vector3(0.45, 0.45, sz * 0.38 + sz * 0.1), 0.04, 0.04, 4, dark, false, false)
		kit.cylinder(base + Vector3(0.5, 0.36, sz * 0.4), base + Vector3(0.5, 0.36, sz * 0.4 + sz * 0.1), 0.36, 0.36, 8, dark, true, true)
	kit.cylinder(base + Vector3(1.05, 0.95, 0.0), base + Vector3(1.28, 0.95, 0.0), 0.12, 0.12, 6, dark, true, true)
	kit.box(Transform3D(Basis.IDENTITY, base + Vector3(1.3, 0.95, 0.0)), Vector3(0.04, 0.6, 0.07), trim, 0.0)
	kit.sphere(base + Vector3(0.1, 1.28, 0.0), 0.22, U.glass(U.SKY), 8, 5, true, Vector3(1.3, 0.8, 0.8))
