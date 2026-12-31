# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Nova Wheel: a wheel of royal blue and gold with nine star shaped cars,
## four riders each, lying flat on two piston masts. It rises, tips up on its
## side until it stands upright, turns, and flips every star about its own
## axis. The hub is a bursting star that turns the other way. Four low
## crystals with beams of light mark the rim of the crater.
## 7 by 7 tiles. Palette: royal blue, sun yellow, coral, white, violet, sky.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const H: GDScript = preload("res://src/models/rides/new_util_h.gd")

const R_RIM: float = 8.6
const R_CAR: float = 10.8
const STAR_R: float = 1.7
const FORK: float = 2.2
const OFFSET: float = 2.8
const MAST_Z: float = 1.6
const REST_Y: float = 1.15
const LIFT: float = 13.1
const CARS: int = 9


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var royal: Color = U.gloss(U.ROYAL)
	var sky: Color = U.gloss(U.SKY)
	var sun: Color = U.gloss(U.SUN)
	var coral: Color = U.gloss(U.CORAL)
	var violet: Color = U.gloss(U.VIOLET)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.SKY)
	var bulb_c: Color = U.glow(U.PINK)
	var bulbs: Array[Color] = [bulb_a, bulb_b, bulb_c]
	var deck: float = H.mound(kit, 13.4, U.matte(U.NAVY), U.matte(U.NAVY), U.matte(U.ROYAL), U.glow(U.PINK), 16, 1.3, 0.6, 0.45, 0.3)
	# Collars where the piston masts come out of the ground.
	for mz: float in [-MAST_Z, MAST_Z]:
		U.tube(kit, Vector3(0.0, deck, mz), Vector3(0.0, deck + 0.3, mz), 0.85, 0.85, gold, 12, true)
		U.tube(kit, Vector3(0.0, deck + 0.3, mz), Vector3(0.0, deck + 0.34, mz), 0.62, 0.62, navy, 12, true)
	# The boarding dock: a sector of deck at the front with a rail, posts and a stair.
	var dock_y: float = 3.45
	var a0: float = PI * 0.5 - 0.42
	var a1: float = PI * 0.5 + 0.42
	var dr0: float = 12.7
	var dr1: float = 13.8
	var steps: int = 8
	for i: int in steps:
		var aa: float = lerpf(a0, a1, float(i) / float(steps))
		var ab: float = lerpf(a0, a1, float(i + 1) / float(steps))
		var q: Array[Vector3] = [Vector3(cos(aa) * dr0, dock_y, sin(aa) * dr0), Vector3(cos(ab) * dr0, dock_y, sin(ab) * dr0), Vector3(cos(ab) * dr1, dock_y, sin(ab) * dr1), Vector3(cos(aa) * dr1, dock_y, sin(aa) * dr1)]
		kit.quad_flat(q[0], q[3], q[2], q[1], sky if i % 2 == 0 else white, Vector3.UP)
		kit.quad_flat(q[0], q[1], q[2], q[3], navy, Vector3.DOWN)
		var mid: float = (aa + ab) * 0.5
		var o: Vector3 = Vector3(cos(mid) * (dr1 - 0.1), 0.0, sin(mid) * (dr1 - 0.1))
		kit.block(Vector3(o.x - 0.08, deck, o.z - 0.08), Vector3(o.x + 0.08, dock_y, o.z + 0.08), white, 0.0)
	for rr: float in [dr0, dr1 - 0.05]:
		U.railing_ring(kit, dock_y, rr, 0.9, 24, white, coral, PI * 1.5, PI - 0.43)
	var dock_end: Vector3 = Vector3(cos(a1) * 13.5, 0.0, sin(a1) * 13.5)
	U.stairs(kit, Vector3(dock_end.x - 4.8, deck, dock_end.z), -PI * 0.5, 1.8, 12, (dock_y - deck) / 12.0, 0.4, sky, white)
	# Four low crystals at the rim, each with a beam of light going up.
	for ck: int in 4:
		var cang: float = PI * 0.25 + PI * 0.5 * float(ck)
		var cpos: Vector3 = Vector3(cos(cang), 0.0, sin(cang)) * 13.0 + Vector3(0.0, 0.9, 0.0)
		H.crystal(kit, cpos, 3.4, 0.9, U.glow(U.SKY), Vector3(0.0, 0.0, 0.0), 6)
		H.crystal(kit, cpos + Vector3(0.7, 0.0, 0.3), 2.0, 0.5, U.glow(U.PINK), Vector3(0.5, 0.0, 0.2), 5)
		H.crystal(kit, cpos + Vector3(-0.6, 0.0, -0.4), 1.6, 0.45, U.glow(U.WHITE), Vector3(-0.4, 0.0, -0.2), 5)
		kit.cylinder(cpos + Vector3(0.0, 3.4, 0.0), cpos + Vector3(0.0, 17.0, 0.0), 0.35, 0.0, 6, U.glow(U.SKY), false, true)
	# Control booth, sign, a bench of lights.
	U.booth(kit, Vector3(-11.4, 0.0, 9.6), 0.5, white, coral, sun, U.glass(U.SKY), bulb_a)
	U.sign_board(kit, Vector3(9.8, 0.0, 10.4), 0.0, 4.4, 0.9, navy, gold, bulb_a, steel)
	U.star(kit, Vector3(9.8, 1.05, 10.54), 0.45, 0.2, 0.1, U.glow(U.SUN), 0.0, 8)
	H.paint(kit, [royal, sun, coral, navy] as Array[Color])
	result.lights = [Vector3(0.0, 6.0, 0.0), Vector3(-8.0, 4.0, -8.0), Vector3(8.0, 4.0, 8.0), Vector3(0.0, 3.4, 12.0)]
	# --- Lift: the two piston masts ------------------------------------------------
	var mast: MeshKit = MeshKit.new()
	for mz2: float in [-MAST_Z, MAST_Z]:
		for i3: int in 5:
			var y0: float = -14.6 + float(i3) * 3.0
			U.tube(mast, Vector3(0.0, y0, mz2), Vector3(0.0, y0 + 3.0, mz2), 0.4, 0.4, white if i3 % 2 == 0 else royal, 8, false)
			U.tube(mast, Vector3(0.0, y0 + 2.9, mz2), Vector3(0.0, y0 + 3.1, mz2), 0.46, 0.46, gold, 8, false)
		U.tube(mast, Vector3(0.0, 0.0, mz2), Vector3(0.0, 0.4, mz2), 0.46, 0.46, gold, 10, true)
		U.ball(mast, Vector3(0.0, 0.45, mz2), 0.58, gold, 10, 6)
	H.paint(mast, [royal, sun, coral, navy] as Array[Color])
	var lift_i: int = ContentUtil.add_part(result, mast, Transform3D(Basis.IDENTITY, Vector3(0.0, REST_Y, 0.0)), -1, "lift", Vector3.UP, 0.0, LIFT, 0.0)
	# --- Tilt: the axle and the post under the hub ------------------------------------
	var axle: MeshKit = MeshKit.new()
	U.tube(axle, Vector3(0.0, 0.0, -MAST_Z - 0.3), Vector3(0.0, 0.0, MAST_Z + 0.3), 0.36, 0.36, steel, 10, true)
	for az: float in [-1.0, 1.0]:
		U.tube(axle, Vector3(0.0, 0.0, az * (MAST_Z - 0.35)), Vector3(0.0, 0.0, az * (MAST_Z + 0.1)), 0.7, 0.7, gold, 12, true)
	axle.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, OFFSET - 0.2, 0.0), 0.5, 0.62, 10, navy, true, true)
	for k3: int in 3:
		U.tube(axle, Vector3(0.0, 0.5 + float(k3) * 0.7, 0.0), Vector3(0.0, 0.62 + float(k3) * 0.7, 0.0), 0.64, 0.64, sun, 10, true)
	var tilt_i: int = ContentUtil.add_part(result, axle, Transform3D.IDENTITY, lift_i, "tilt", Vector3.BACK, 0.26, -PI * 0.5, 0.0)
	# --- The wheel ---------------------------------------------------------------------
	var wheel: MeshKit = MeshKit.new()
	U.torus(wheel, Transform3D.IDENTITY, R_RIM, 0.6, royal, 36, 8)
	U.torus(wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), R_RIM - 1.0, 0.26, white, 30, 6)
	U.torus(wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 4.8, 0.3, sun, 24, 6)
	U.bulb_circle(wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), R_RIM + 0.42, 36, 0.1, bulbs)
	for k4: int in 12:
		var sa: float = TAU * float(k4) / 12.0
		var d: Vector3 = Vector3(cos(sa), 0.0, sin(sa))
		U.tube(wheel, d * 2.0, d * (R_RIM - 0.1), 0.36, 0.3, white if k4 % 2 == 0 else sun, 6, false)
		for bk: int in 5:
			U.bulb(wheel, d * (3.6 + float(bk) * 0.95) + Vector3(0.0, 0.34, 0.0), 0.14, bulbs[(bk + k4) % 3])
		var sb: float = sa + TAU / 12.0
		var d2: Vector3 = Vector3(cos(sb), 0.0, sin(sb))
		U.tube(wheel, d * 4.8, d2 * (R_RIM - 0.9), 0.14, 0.14, steel, 5, false)
	wheel.cylinder(Vector3(0.0, -0.6, 0.0), Vector3(0.0, 0.5, 0.0), 3.0, 3.0, 16, royal, true, true)
	U.torus(wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), 3.0, 0.2, gold, 16, 5)
	U.torus(wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.6, 0.0)), 3.0, 0.2, gold, 16, 5)
	for ci: int in CARS:
		var ca: float = TAU * float(ci) / float(CARS)
		var r: Vector3 = Vector3(cos(ca), 0.0, sin(ca))
		var t: Vector3 = Vector3(-sin(ca), 0.0, cos(ca))
		for tt: float in [-1.0, 1.0]:
			U.tube(wheel, r * (R_RIM - 0.2) + t * FORK * tt, r * R_CAR + t * FORK * tt, 0.15, 0.15, gold, 6, true)
			U.tube(wheel, r * R_CAR + t * FORK * tt - t * tt * 0.12, r * R_CAR + t * FORK * tt + t * tt * 0.2, 0.26, 0.26, gold, 6, true)
		U.tube(wheel, r * (R_RIM + 0.3) - t * FORK, r * (R_RIM + 0.3) + t * FORK, 0.11, 0.11, steel, 5, true)
		for tt3: float in [-1.0, 1.0]:
			var tail_a: Vector3 = r * R_CAR + t * 2.5 * tt3
			var tail_b: Vector3 = r * R_CAR + t * 6.4 * tt3
			wheel.cylinder(tail_a, tail_b, 0.95, 0.0, 8, U.glow(U.CORAL) if tt3 < 0.0 else U.glow(U.SUN), false, true)
			wheel.cylinder(tail_a, tail_b - t * 0.6 * tt3, 0.4, 0.0, 6, U.glow(U.WARM), false, true)
	H.paint(wheel, [royal, sun, coral, navy] as Array[Color])
	var wheel_i: int = ContentUtil.add_part(result, wheel, Transform3D(Basis.IDENTITY, Vector3(0.0, OFFSET, 0.0)), tilt_i, "spin", Vector3.UP, 0.42, 0.0, 0.0)
	# --- The nine stars --------------------------------------------------------------------
	for ci2: int in CARS:
		var cb: float = TAU * float(ci2) / float(CARS)
		var rr2: Vector3 = Vector3(cos(cb), 0.0, sin(cb))
		var tt2: Vector3 = Vector3(-sin(cb), 0.0, cos(cb))
		var body: Color = [coral, violet, sun][ci2 % 3]
		var car: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = []
		car.extrude(U.star_outline(STAR_R, 1.1, 4), -0.15, 0.15, body)
		car.extrude(U.star_outline(1.25, 0.8, 4), 0.15, 0.19, U.glow(U.SUN))
		car.extrude(U.star_outline(1.25, 0.8, 4), -0.19, -0.15, U.glow(U.SUN))
		car.cylinder(Vector3(-FORK, 0.0, 0.0), Vector3(FORK, 0.0, 0.0), 0.14, 0.14, 6, steel, true, true)
		for k5: int in 4:
			var ta2: float = TAU * float(k5) / 4.0
			U.bulb(car, Vector3(cos(ta2), 0.0, sin(ta2)) * (STAR_R - 0.08), 0.12, U.glow(U.PINK))
		for row: float in [-1.0, 1.0]:
			for col: float in [-1.0, 1.0]:
				var fwd: Vector3 = Vector3(-row, 0.0, 0.0)
				var xf: Transform3D = Transform3D(Basis.looking_at(fwd, Vector3.UP), Vector3(row * 0.88, 0.36, col * 0.5))
				H.seat(car, xf, white if (int(row) + int(col)) % 2 == 0 else sky, navy, 0.5)
				seats.append(xf)
		H.paint(car, [royal, sun, coral, navy] as Array[Color])
		var basis: Basis = Basis(tt2, Vector3.UP, -rr2)
		var car_i: int = ContentUtil.add_part(result, car, Transform3D(basis, rr2 * R_CAR), wheel_i, "spin", Vector3.RIGHT, 1.1 if ci2 % 2 == 0 else -0.9, 0.0, 0.0)
		for xf2: Transform3D in seats:
			ContentUtil.add_seat(result, car_i, xf2)
	# --- The bursting star on the hub ----------------------------------------------------------
	var burst: MeshKit = MeshKit.new()
	burst.extrude(U.star_outline(6.6, 3.4, 12), 0.0, 0.3, coral)
	burst.extrude(U.star_outline(5.6, 3.0, 12), 0.3, 0.5, gold, Transform3D(Basis(Vector3.UP, PI / 24.0), Vector3.ZERO))
	burst.extrude(U.star_outline(4.2, 2.4, 12), 0.5, 0.7, sun, Transform3D(Basis(Vector3.UP, PI / 12.0), Vector3.ZERO))
	for k6: int in 6:
		var ba: float = TAU * float(k6) / 6.0
		var bd: Vector3 = Vector3(cos(ba), 0.0, sin(ba))
		burst.cylinder(bd * 1.0 + Vector3(0.0, 0.5, 0.0), bd * 6.2 + Vector3(0.0, 0.5, 0.0), 0.45, 0.0, 6, U.glow(U.SUN), false, true)
		burst.cylinder(bd * 0.5 + Vector3(0.0, 0.4, 0.0), bd * 1.3 + Vector3(0.0, 2.4, 0.0), 0.2, 0.0, 5, U.glow(U.PINK), false, true)
	U.ball(burst, Vector3(0.0, 0.5, 0.0), 0.95, U.glow(U.SUN), 10, 6)
	U.ball(burst, Vector3(0.0, 0.55, 0.0), 0.6, U.glow(U.WARM), 8, 5)
	ContentUtil.add_part(result, burst, Transform3D(Basis.IDENTITY, Vector3(0.0, OFFSET + 0.35, 0.0)), tilt_i, "spin", Vector3.UP, -0.8, 0.0, 0.0)
	return ContentUtil.finish(result, kit)
