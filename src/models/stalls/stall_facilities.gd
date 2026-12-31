# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Guest facilities: information kiosk, photo booth, restrooms, first aid and
## the cash machine. Pictures, not letters, say what each one is.

const RESTROOM: GDScript = preload("res://src/models/stalls/stall_restroom.gd")


## A little paved base shared by the facility buildings.
static func _base(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -2.0), Vector3(2.0, 0.07, 2.0), StallKit.c("#DCC49A"), 0.02, 1)
	kit.block(Vector3(-1.9, 0.07, -1.9), Vector3(1.9, 0.09, 1.9), StallKit.c("#F4E3C3"))


static func info(kit: MeshKit, res: ModelResult) -> void:
	_base(kit)
	var teal: Color = StallKit.g(StallKit.P_TEAL)
	var o: Vector3 = Vector3(0.0, 0.09, -0.2)
	# Round booth, faceted, with a glass belt all round.
	kit.lathe(Transform3D(Basis.IDENTITY, o), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.5, 0.0), Vector2(1.5, 1.2), Vector2(1.45, 1.25)]), 12, teal, false)
	kit.lathe(Transform3D(Basis.IDENTITY, o), PackedVector2Array([Vector2(1.46, 1.2), Vector2(1.5, 1.2), Vector2(1.5, 2.2), Vector2(1.46, 2.2)]), 12, StallKit.gl(StallKit.P_SKY), false)
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0 + TAU / 24.0
		kit.cylinder(o + Vector3(cos(a) * 1.5, 1.2, sin(a) * 1.5), o + Vector3(cos(a) * 1.5, 2.25, sin(a) * 1.5), 0.05, 0.05, 4, StallKit.g(StallKit.P_WHITE), false, false)
	kit.lathe(Transform3D(Basis.IDENTITY, o + Vector3(0.0, 2.2, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.55, 0.0), Vector2(1.55, 0.15), Vector2(1.4, 0.2)]), 12, StallKit.g(StallKit.P_WHITE), false)
	# Cone roof and a gold ball.
	kit.lathe(Transform3D(Basis.IDENTITY, o + Vector3(0.0, 2.4, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.9, 0.0), Vector2(1.9, 0.12), Vector2(1.7, 0.18), Vector2(0.0, 1.1)]), 12, StallKit.g(StallKit.P_YELLOW), false)
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		StallKit.bulb(kit, o + Vector3(cos(a) * 1.88, 2.4, sin(a) * 1.88), 0.07, StallKit.w(StallKit.P_WARM))
	# Counter at the front with two brochure racks and a map board.
	kit.block(Vector3(-1.1, 0.09, 1.2), Vector3(1.1, 1.05, 1.7), StallKit.g(StallKit.P_WHITE), 0.03, 1)
	kit.block(Vector3(-1.2, 1.05, 1.15), Vector3(1.2, 1.13, 1.78), StallKit.g(StallKit.P_YELLOW), 0.03, 1)
	for s: float in [-1.0, 1.0]:
		kit.block(Vector3(s * 1.55 - 0.3, 0.09, 1.1), Vector3(s * 1.55 + 0.3, 1.4, 1.4), StallKit.g(StallKit.P_NAVY), 0.03, 1)
		for k: int in 3:
			var cols: Array[String] = [StallKit.P_PINK, StallKit.P_YELLOW, StallKit.P_MINT]
			kit.block(Vector3(s * 1.55 - 0.26, 0.4 + 0.3 * float(k), 1.38), Vector3(s * 1.55 + 0.26, 0.64 + 0.3 * float(k), 1.46), StallKit.c(cols[(k + (1 if s > 0.0 else 0)) % 3]))
	StallKit.awning(kit, -1.0, 1.0, 2.3, 1.35, 2.0, 1.95, StallKit.c(StallKit.P_TEAL), StallKit.c(StallKit.P_WHITE), 6, true, StallKit.w(StallKit.P_YELLOW))
	# Everything from here is the topper. The low model (see stall.gd) stops before it.
	kit.set_meta("booth_verts", kit.verts.size())
	# A big spinning question mark on top.
	var qk: MeshKit = MeshKit.new()
	var q: PackedVector3Array = PackedVector3Array([Vector3(-0.6, 0.55, 0.0), Vector3(-0.45, 0.95, 0.0), Vector3(0.0, 1.2, 0.0), Vector3(0.45, 0.95, 0.0), Vector3(0.55, 0.55, 0.0), Vector3(0.25, 0.15, 0.0), Vector3(0.0, -0.1, 0.0), Vector3(0.0, -0.3, 0.0)])
	StallKit.tube(qk, StallKit.spline(q, 5), 0.17, StallKit.m(StallKit.P_GOLD), 7)
	StallKit.ball(qk, Vector3(0.0, -0.78, 0.0), 0.21, StallKit.m(StallKit.P_GOLD), 8, 6)
	qk.transform_from(0, Transform3D(Basis.from_scale(Vector3(2.4, 2.4, 2.4)), Vector3.ZERO))
	ContentUtil.add_part(res, qk, Transform3D(Basis.IDENTITY, o + Vector3(0.0, 5.7, 0.0)), -1, "spin", Vector3.UP, 0.9, 0.0, 0.0)
	kit.cylinder(o + Vector3(0.0, 3.5, 0.0), o + Vector3(0.0, 4.6, 0.0), 0.14, 0.14, 6, StallKit.m(StallKit.P_WHITE))


static func photo(kit: MeshKit, res: ModelResult) -> void:
	_base(kit)
	var body: Color = StallKit.g(StallKit.P_ORANGE)
	var warm: Color = StallKit.c("#FFE9B8")
	# Booth with an open front, curtain pulled to one side.
	kit.block(Vector3(-1.3, 0.09, -1.5), Vector3(1.3, 2.7, -1.3), body)
	kit.block(Vector3(-1.3, 0.09, -1.5), Vector3(-1.1, 2.7, 1.1), body)
	kit.block(Vector3(1.1, 0.09, -1.5), Vector3(1.3, 2.7, 1.1), body)
	# A rounded van roof with a wheel at each side, shared with the stalls.
	var _unused_top: float = StallBooth.roof_shape(kit, "barrel", StallKit.g(StallKit.P_WHITE), StallKit.g(StallKit.P_MAGENTA), body, StallKit.c(StallKit.P_MAGENTA), StallKit.c(StallKit.P_WHITE))
	kit.block(Vector3(-1.1, 0.09, -1.3), Vector3(1.1, 0.14, 1.1), warm)
	kit.block(Vector3(-1.1, 0.14, -1.3), Vector3(1.1, 2.7, -1.25), warm)
	# Stool, mirror and a flash lamp inside.
	StallKit.stool(kit, Vector3(0.0, 0.14, -0.6), StallKit.g(StallKit.P_MAGENTA))
	kit.block(Vector3(-0.4, 1.6, -1.25), Vector3(0.4, 2.3, -1.2), StallKit.gl(StallKit.P_SKY))
	StallKit.bulb(kit, Vector3(0.0, 2.45, -0.5), 0.1, StallKit.w(StallKit.P_WARM))
	# Curtain: bunched on the left, with a rod.
	kit.cylinder(Vector3(-1.1, 2.5, 1.05), Vector3(1.1, 2.5, 1.05), 0.04, 0.04, 5, StallKit.m(StallKit.P_GOLD))
	for i: int in 4:
		var cx: float = -1.05 + 0.2 * float(i)
		kit.block(Vector3(cx, 0.4, 1.0 + 0.06 * float(i % 2)), Vector3(cx + 0.16, 2.5, 1.1 + 0.06 * float(i % 2)), StallKit.c(StallKit.P_MAGENTA if i % 2 == 0 else StallKit.P_PINK))
	StallKit.ball(kit, Vector3(-0.75, 2.45, 1.0), 0.07, StallKit.m(StallKit.P_GOLD), 5, 3)
	# Photo strip display and a pickup tray on the right side wall front.
	kit.block(Vector3(1.3, 0.8, 0.0), Vector3(1.36, 2.2, 0.8), StallKit.g(StallKit.P_WHITE))
	var fr: Array[String] = [StallKit.P_YELLOW, StallKit.P_PINK, StallKit.P_SKY]
	for k: int in 3:
		kit.block(Vector3(1.36, 0.95 + 0.4 * float(k), 0.15), Vector3(1.4, 1.25 + 0.4 * float(k), 0.65), StallKit.g(fr[k]))
	kit.block(Vector3(1.1, 0.6, 1.0), Vector3(1.5, 1.0, 1.4), StallKit.g(StallKit.P_WHITE), 0.03, 1)
	kit.block(Vector3(1.15, 0.9, 1.25), Vector3(1.45, 1.6, 1.3), StallKit.g(StallKit.P_WARM))
	# Frames on the front pillars and a bulb arch.
	for s: float in [-1.0, 1.0]:
		kit.block(Vector3(s * 1.25 - 0.02, 1.3, 1.1), Vector3(s * 1.25 + 0.02, 1.9, 1.15), StallKit.g(StallKit.P_WHITE))
	var cols: Array[Color] = [StallKit.w(StallKit.P_YELLOW), StallKit.w(StallKit.P_PINK)]
	StallKit.bulb_row(kit, Vector3(-1.2, 2.62, 1.12), Vector3(1.2, 2.62, 1.12), 9, 0.07, cols)
	# Everything from here is the topper (the camera). The low model stops before it.
	kit.set_meta("booth_verts", kit.verts.size())
	# The big camera on the roof.
	var cam: Vector3 = Vector3(0.0, 3.45, -0.2)
	var cam_start: int = kit.size()
	kit.block(cam + Vector3(-1.2, 0.0, -0.5), cam + Vector3(1.2, 1.2, 0.5), StallKit.g(StallKit.P_NAVY), 0.1, 2)
	kit.block(cam + Vector3(-1.2, 0.7, -0.5), cam + Vector3(1.2, 1.2, 0.5), StallKit.g(StallKit.P_WHITE), 0.1, 2)
	kit.block(cam + Vector3(-0.5, 1.2, -0.2), cam + Vector3(0.0, 1.5, 0.3), StallKit.g(StallKit.P_NAVY), 0.04, 1)
	var lens_c: Vector3 = cam + Vector3(0.0, 0.6, 0.5)
	StallKit.torus(kit, Transform3D(StallKit.face_front(), lens_c), 0.55, 0.14, StallKit.m(StallKit.P_WHITE), 16, 6)
	StallKit.coin(kit, lens_c + Vector3(0.0, 0.0, 0.0), 0.5, 0.3, StallKit.gl("#2B3A8C"), 14)
	StallKit.coin(kit, lens_c + Vector3(-0.15, 0.15, 0.2), 0.12, 0.06, StallKit.g(StallKit.P_WHITE), 8)
	StallKit.coin(kit, lens_c + Vector3(0.0, 0.0, 0.18), 0.28, 0.1, StallKit.gl(StallKit.P_SKY), 12)
	for i: int in 3:
		StallKit.bulb(kit, cam + Vector3(0.7 + 0.2 * float(i), 1.0, 0.52), 0.09, StallKit.w(StallKit.P_YELLOW))
	StallKit.bulb(kit, cam + Vector3(-0.9, 1.0, 0.52), 0.15, StallKit.w(StallKit.P_WARM))
	# The camera is bigger again, so the booth stands out from the cash machine.
	StallKit.scale_about(kit, cam_start, cam, 1.6)
	# A flash that spins as a glowing star above the lens.
	var fk: MeshKit = MeshKit.new()
	var fs: PackedVector2Array = PackedVector2Array()
	for i2: int in 16:
		var fr2: float = 0.62 if i2 % 2 == 0 else 0.16
		var fa: float = TAU * float(i2) / 16.0
		fs.append(Vector2(cos(fa) * fr2, sin(fa) * fr2))
	StallKit.plate(fk, fs, 0.0, 0.06, StallKit.w(StallKit.P_WARM))
	ContentUtil.add_part(res, fk, Transform3D(Basis.from_scale(Vector3(1.6, 1.6, 1.6)), cam + Vector3(-0.9, 1.9, 0.5) * 1.6), -1, "spin", Vector3.BACK, 2.0, 0.0, 0.0)
	res.lights = [Vector3(0.0, 2.4, 1.0)]


static func restroom(kit: MeshKit, res: ModelResult) -> void:
	RESTROOM.build(kit, res)


static func first_aid(kit: MeshKit, res: ModelResult) -> void:
	_base(kit)
	var wall: Color = StallKit.g(StallKit.P_WHITE)
	var red: Color = StallKit.g(StallKit.P_RED)
	kit.block(Vector3(-1.7, 0.09, -1.7), Vector3(1.7, 2.4, 1.3), wall, 0.04, 1)
	kit.block(Vector3(-1.72, 0.09, -1.72), Vector3(1.72, 0.5, 1.32), red)
	# Gable roof, ridge along x, red, with the front gable showing a big cross.
	var roof: Color = StallKit.c("#E8434B")
	var rh: float = 3.9
	kit.quad_flat(Vector3(-1.75, 2.4, 1.6), Vector3(-1.75, rh, -0.2), Vector3(1.75, rh, -0.2), Vector3(1.75, 2.4, 1.6), roof, Vector3(0.0, 1.0, 1.0))
	kit.quad_flat(Vector3(-1.75, 2.4, -2.0), Vector3(-1.75, rh, -0.2), Vector3(1.75, rh, -0.2), Vector3(1.75, 2.4, -2.0), roof, Vector3(0.0, 1.0, -1.0))
	for s: float in [-1.0, 1.0]:
		kit.tri_flat(Vector3(s * 1.7, 2.4, 1.3), Vector3(s * 1.7, 2.4, -1.7), Vector3(s * 1.7, 3.6, -0.2), wall, Vector3(s, 0.0, 0.0))
	kit.cylinder(Vector3(-1.75, rh, -0.2), Vector3(1.75, rh, -0.2), 0.08, 0.08, 5, StallKit.g(StallKit.P_WHITE))
	# Big cross on a round white badge over the door.
	var cc: Vector3 = Vector3(0.0, 1.75, 1.34)
	StallKit.coin(kit, cc + Vector3(0.0, 0.0, 0.0), 0.5, 0.12, StallKit.g(StallKit.P_WHITE), 16)
	kit.block(cc + Vector3(-0.38, -0.11, 0.05), cc + Vector3(0.38, 0.11, 0.12), red, 0.02, 1)
	kit.block(cc + Vector3(-0.11, -0.38, 0.05), cc + Vector3(0.11, 0.38, 0.12), red, 0.02, 1)
	var sg: Vector3 = Vector3(0.0, rh + 0.8, -0.2)
	# A big red cross, solid so it reads from every side, turns on the pole.
	var xk: MeshKit = MeshKit.new()
	xk.block(Vector3(-1.1, -0.34, -0.34), Vector3(1.1, 0.34, 0.34), red, 0.06, 1)
	xk.block(Vector3(-0.34, -1.1, -0.34), Vector3(0.34, 1.1, 0.34), red, 0.06, 1)
	xk.block(Vector3(-0.8, -0.2, -0.4), Vector3(0.8, 0.2, 0.4), StallKit.g(StallKit.P_WHITE), 0.03, 1)
	xk.block(Vector3(-0.2, -0.8, -0.4), Vector3(0.2, 0.8, 0.4), StallKit.g(StallKit.P_WHITE), 0.03, 1)
	ContentUtil.add_part(res, xk, Transform3D(Basis.from_scale(Vector3(1.4, 1.4, 1.4)), sg + Vector3(0.0, 1.9, 0.0)), -1, "spin", Vector3.UP, 0.5, 0.0, 0.0)
	var eave: Array[Color] = [StallKit.w(StallKit.P_WARM)]
	StallKit.bulb_row(kit, Vector3(-1.5, 2.36, 1.55), Vector3(1.5, 2.36, 1.55), 8, 0.06, eave, 0.12)
	# Door and round windows.
	kit.block(Vector3(-0.5, 0.5, 1.3), Vector3(0.5, 1.6, 1.4), StallKit.g(StallKit.P_SKY), 0.02, 1)
	kit.block(Vector3(-0.58, 0.5, 1.28), Vector3(-0.5, 1.68, 1.42), StallKit.g(StallKit.P_WHITE))
	kit.block(Vector3(0.5, 0.5, 1.28), Vector3(0.58, 1.68, 1.42), StallKit.g(StallKit.P_WHITE))
	kit.block(Vector3(-0.58, 1.6, 1.28), Vector3(0.58, 1.68, 1.42), StallKit.g(StallKit.P_WHITE))
	for s: float in [-1.0, 1.0]:
		StallKit.coin(kit, Vector3(s * 1.15, 1.35, 1.34), 0.36, 0.1, StallKit.gl(StallKit.P_SKY), 12)
		StallKit.torus(kit, Transform3D(StallKit.face_front(), Vector3(s * 1.15, 1.35, 1.38)), 0.36, 0.05, StallKit.g(StallKit.P_RED), 12, 4)
		kit.block(Vector3(s * 1.15 - 0.45, 0.75, 1.3), Vector3(s * 1.15 + 0.45, 0.95, 1.55), StallKit.c(StallKit.P_BROWN))
		for k: int in 4:
			StallKit.ball(kit, Vector3(s * 1.15 - 0.3 + 0.2 * float(k), 1.05, 1.45), 0.1, StallKit.c([StallKit.P_PINK, StallKit.P_YELLOW, StallKit.P_WHITE, StallKit.P_PINK][k]), 5, 3)
	# The other three sides are not bare: a big cross badge on each, and
	# lit round windows on both sides.
	var warm: Color = StallKit.w(StallKit.P_WARM)
	for face: int in 3:
		var rot: Basis = Basis(Vector3.UP, PI * 0.5 * (1.0 if face == 0 else -1.0)) if face < 2 else Basis(Vector3.UP, PI)
		var at: Vector3 = Vector3(1.7, 1.45, -0.2) if face == 0 else (Vector3(-1.7, 1.45, -0.2) if face == 1 else Vector3(0.0, 1.45, -1.7))
		var out: Vector3 = rot * Vector3.BACK
		RESTROOM.disc(kit, at + out * 0.01, 0.55, 0.12, red, 12, rot)
		RESTROOM.disc(kit, at + out * 0.02, 0.5, 0.12, StallKit.g(StallKit.P_WHITE), 12, rot)
		var cx: Transform3D = Transform3D(rot, at + out * 0.08)
		kit.box(cx, Vector3(0.36, 0.1, 0.04), red, 0.02, 1)
		kit.box(cx, Vector3(0.1, 0.36, 0.04), red, 0.02, 1)
		if face < 2:
			for wz: float in [0.75, -1.15]:
				var wp: Vector3 = Vector3(at.x, 1.5, wz)
				RESTROOM.disc(kit, wp + out * 0.01, 0.3, 0.1, red, 10, rot)
				RESTROOM.disc(kit, wp + out * 0.03, 0.22, 0.1, warm, 10, rot)
	# Ramp to the door and a heart lamp.
	kit.quad_flat(Vector3(-0.6, 0.09, 1.3), Vector3(0.6, 0.09, 1.3), Vector3(0.6, 0.09, 2.0), Vector3(-0.6, 0.09, 2.0), StallKit.c(StallKit.P_BLUSH), Vector3.UP)
	# Siren beacon turning on the roof ridge.
	var bk: MeshKit = MeshKit.new()
	bk.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.2, 0.0), 0.28, 0.28, 8, StallKit.m(StallKit.P_WHITE))
	StallKit.dome(bk, Vector3(0.0, 0.2, 0.0), 0.28, StallKit.w(StallKit.P_RED), 8, 4)
	StallKit.dome(bk, Vector3(0.0, 0.2, 0.0), 0.2, StallKit.w(StallKit.P_SKY), 8, 3)
	ContentUtil.add_part(res, bk, Transform3D(Basis.IDENTITY, Vector3(1.4, rh - 0.5, -0.2)), -1, "spin", Vector3.UP, 3.0, 0.0, 0.0)
	# Chimney with a heart on it.
	kit.block(Vector3(1.0, 3.1, -1.2), Vector3(1.5, 4.0, -0.7), StallKit.g(StallKit.P_WARM), 0.03, 1)
	# The pole of the turning cross is the topper. The low model stops before it.
	kit.set_meta("booth_verts", kit.verts.size())
	kit.cylinder(Vector3(0.0, rh, -0.2), sg + Vector3(0.0, 0.6, 0.0), 0.08, 0.08, 5, StallKit.m(StallKit.P_WHITE))
	res.lights = [Vector3(0.0, 2.0, 1.8)]


static func cash(kit: MeshKit, res: ModelResult) -> void:
	_base(kit)
	var blue: Color = StallKit.g(StallKit.P_ROYAL)
	var o: Vector3 = Vector3(0.0, 0.09, -0.1)
	var cash_start: int = kit.size()
	kit.block(o + Vector3(-1.1, 0.0, -0.6), o + Vector3(1.1, 2.5, 0.6), blue, 0.08, 2)
	kit.block(o + Vector3(-1.2, 0.0, -0.7), o + Vector3(1.2, 0.3, 0.7), StallKit.g(StallKit.P_NAVY), 0.04, 1)
	kit.block(o + Vector3(-1.2, 2.5, -0.7), o + Vector3(1.2, 2.7, 0.7), StallKit.g(StallKit.P_YELLOW), 0.05, 1)
	# Screen, keypad, card slot and a cash tray with notes sticking out.
	kit.block(o + Vector3(-0.85, 1.55, 0.58), o + Vector3(0.85, 2.3, 0.64), StallKit.g(StallKit.P_WHITE), 0.02, 1)
	kit.block(o + Vector3(-0.75, 1.62, 0.64), o + Vector3(0.75, 2.22, 0.68), StallKit.gl(StallKit.P_MINT))
	StallKit.coin(kit, o + Vector3(0.0, 1.92, 0.72), 0.2, 0.05, StallKit.g(StallKit.P_YELLOW), 10)
	for r: int in 3:
		for c2: int in 3:
			kit.block(o + Vector3(-0.85 + 0.2 * float(c2), 1.05 + 0.15 * float(r), 0.58), o + Vector3(-0.7 + 0.2 * float(c2), 1.17 + 0.15 * float(r), 0.68), StallKit.g(StallKit.P_WHITE), 0.01, 1)
	kit.block(o + Vector3(0.0, 1.15, 0.6), o + Vector3(0.7, 1.28, 0.66), StallKit.c(StallKit.P_NAVY))
	StallKit.bulb(kit, o + Vector3(0.35, 1.2, 0.7), 0.04, StallKit.w(StallKit.P_LIME))
	kit.block(o + Vector3(-0.6, 0.45, 0.58), o + Vector3(0.6, 0.9, 0.7), StallKit.c(StallKit.P_NAVY))
	for k: int in 3:
		kit.block(o + Vector3(-0.4 + 0.3 * float(k), 0.55, 0.7), o + Vector3(-0.2 + 0.3 * float(k), 0.78, 0.9 + 0.05 * float(k)), StallKit.g(StallKit.P_LIME))
	# Small canopy with bulbs.
	StallKit.awning(kit, -1.2, 1.2, 2.45, 0.6, 2.05, 1.5, StallKit.c(StallKit.P_YELLOW), StallKit.c(StallKit.P_WHITE), 6, true, StallKit.w(StallKit.P_WARM))
	StallKit.scale_about(kit, cash_start, o, 1.25)
	# Coin stacks and a piggy bank at the sides.
	for s: float in [-1.0, 1.0]:
		for k: int in 6 if s < 0.0 else 4:
			kit.cylinder(Vector3(s * 1.55, 0.09 + 0.1 * float(k), 1.4), Vector3(s * 1.55, 0.19 + 0.1 * float(k), 1.4), 0.22, 0.22, 10, StallKit.m(StallKit.P_GOLD), true, false)
	# A big golden coin with a dollar S, turning slowly.
	var ck: MeshKit = MeshKit.new()
	StallKit.coin(ck, Vector3.ZERO, 1.1, 0.25, StallKit.m(StallKit.P_GOLD), 20, Basis.IDENTITY)
	StallKit.torus(ck, Transform3D(StallKit.face_front(), Vector3(0.0, 0.0, 0.14)), 0.88, 0.05, StallKit.m("#FFE08A"), 20, 4)
	StallKit.torus(ck, Transform3D(StallKit.face_front(), Vector3(0.0, 0.0, -0.14)), 0.88, 0.05, StallKit.m("#FFE08A"), 20, 4)
	var s_pts: PackedVector3Array = PackedVector3Array([Vector3(0.35, 0.4, 0.0), Vector3(0.1, 0.55, 0.0), Vector3(-0.25, 0.4, 0.0), Vector3(-0.2, 0.1, 0.0), Vector3(0.2, -0.1, 0.0), Vector3(0.3, -0.4, 0.0), Vector3(0.0, -0.55, 0.0), Vector3(-0.35, -0.4, 0.0)])
	var sp: PackedVector3Array = StallKit.spline(s_pts, 4)
	for side: float in [-1.0, 1.0]:
		var moved: PackedVector3Array = PackedVector3Array()
		for p: Vector3 in sp:
			moved.append(Vector3(p.x * side, p.y, side * 0.16))
		StallKit.tube(ck, moved, 0.07, StallKit.m("#FFE08A"), 5)
		ck.block(Vector3(-0.03, -0.7, side * 0.16 - 0.03), Vector3(0.03, 0.7, side * 0.16 + 0.03), StallKit.m("#FFE08A"))
	ContentUtil.add_part(res, ck, Transform3D(Basis.from_scale(Vector3(1.5, 1.5, 1.5)), o + Vector3(0.0, 5.5, 0.0)), -1, "spin", Vector3.UP, 1.0, 0.0, 0.0)
	# Three coins that hop out of the tray, one after another.
	for h: int in 3:
		var hk: MeshKit = MeshKit.new()
		StallKit.coin(hk, Vector3.ZERO, 0.2, 0.06, StallKit.m(StallKit.P_GOLD), 10, Basis.IDENTITY)
		ContentUtil.add_part(res, hk, Transform3D(Basis.IDENTITY, o + Vector3(-0.4 + 0.4 * float(h), 1.1, 1.45)), -1, "bob", Vector3.UP, 0.4 + 0.2 * float(h), 0.3 + 0.1 * float(h), 0.0)
	# The pole of the coin is the topper. The low model stops before it.
	kit.set_meta("booth_verts", kit.verts.size())
	kit.cylinder(o + Vector3(0.0, 3.4, 0.0), o + Vector3(0.0, 4.4, 0.0), 0.15, 0.15, 6, StallKit.m(StallKit.P_WHITE))
	res.lights = [Vector3(0.0, 2.0, 1.2)]
