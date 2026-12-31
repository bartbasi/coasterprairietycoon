# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Haunted house, 3 by 3 tiles, walk through. Violet, orange and lime glow with
## white and gold. A crooked house with a leaning tower, lit windows, a gold
## crescent moon with bats hanging from its horns, a friendly ghost, pumpkins,
## crooked tombstones and a wobbly fence. No seats: guests walk through.


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_ground(kit)
	_back(kit)
	_house(kit)
	_tower(kit)
	_vane(kit)
	_yard(kit)
	_moon(kit)
	# Little ghosts that bob, shadows that pass the lit windows and low fog
	# that drifts. All of them keep moving a little while the ride waits.
	var ghosts: Array[Dictionary] = [
		{"at": Vector3(-2.2, 4.5, 2.6), "yaw": 0.2, "sc": 1.0, "amp": 0.22, "speed": 0.30, "phase": 0.0},
		{"at": Vector3(-4.4, 1.0, 4.6), "yaw": 0.6, "sc": 0.7, "amp": 0.2, "speed": 0.4, "phase": 0.3},
		{"at": Vector3(5.6, 8.4, 3.6), "yaw": -0.4, "sc": 0.8, "amp": 0.3, "speed": 0.25, "phase": 0.6}]
	for g: Dictionary in ghosts:
		var gk: MeshKit = MeshKit.new()
		_ghost(gk)
		var sc: float = float(g["sc"])
		gk.transform_from(0, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3.ZERO))
		var gi: int = ContentUtil.add_part(result, gk, Transform3D(Basis(Vector3.UP, float(g["yaw"])), g["at"]), -1, "bob", Vector3.UP, float(g["speed"]), float(g["amp"]), float(g["phase"]))
		ContentUtil.set_idle(result, gi, 1.0)
	for k: int in 2:
		var sk: MeshKit = MeshKit.new()
		_shadow(sk)
		var xw: float = -2.45 if k == 0 else 2.45
		var si: int = ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, Vector3(xw, 1.9, 2.0)), -1, "slide", Vector3.RIGHT, 0.2 + 0.05 * float(k), 0.3, 0.5 * float(k))
		ContentUtil.set_idle(result, si, 1.0)
	var fk: MeshKit = MeshKit.new()
	_fog(fk)
	var fi: int = ContentUtil.add_part(result, fk, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 3.6)), -1, "slide", Vector3.RIGHT, 0.1, 0.8, 0.0)
	ContentUtil.set_idle(result, fi, 1.0)
	result.lights = [Vector3(-2.4, 2.6, 2.0), Vector3(2.4, 2.6, 2.0), Vector3(0.0, 6.0, 1.6), Vector3(4.0, 6.0, 2.4), Vector3(0.0, 13.6, -0.8), Vector3(-2.0, 10.0, -4.0)]
	return ContentUtil.finish(result, kit)


## A big pale moon behind the house, with soft craters. It glows, so it stays
## bright at night.
static func _moon(kit: MeshKit) -> void:
	var c: Vector3 = Vector3(-1.8, 13.4, -5.6)
	kit.cylinder(c + Vector3(0.0, 0.0, -0.1), c + Vector3(0.0, 0.0, 0.25), 3.2, 3.2, 20, GentleUtil.gw("yellow"), true, true)
	for cr: Vector3 in [Vector3(-1.0, 0.8, 0.4), Vector3(1.1, -0.7, 0.55), Vector3(0.6, 1.5, 0.35), Vector3(-1.5, -1.2, 0.3)]:
		kit.cylinder(c + Vector3(cr.x, cr.y, 0.25), c + Vector3(cr.x, cr.y, 0.32), cr.z, cr.z, 10, GentleUtil.gw("orange"), true, false)


## A dark shadow of a little person in a pointy hat, to slide across a window.
static func _shadow(kit: MeshKit) -> void:
	var ink: Color = GentleUtil.c("navy")
	kit.sphere(Vector3(0.0, 0.62, 0.0), 0.17, ink, 6, 4, true, Vector3(1.0, 1.0, 0.25))
	kit.cylinder(Vector3(0.0, 0.72, 0.0), Vector3(0.0, 1.15, 0.0), 0.2, 0.0, 6, ink, false, false)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), Vector3(0.28, 0.3, 0.03), ink)


## A low bank of fog: flat translucent puffs.
static func _fog(kit: MeshKit) -> void:
	var fog: Color = ModelStyle.hex_lin("#9C90B8")
	var xs: Array[float] = [-4.8, -3.0, -1.2, 0.6, 2.4, 4.2, -3.9, 1.5]
	for i: int in xs.size():
		kit.sphere(Vector3(xs[i], 0.03 * float(i % 3), -1.6 + 1.3 * float(i % 4)), 1.0, fog, 6, 3, true, Vector3(1.5 + 0.3 * float(i % 3), 0.07, 0.45 + 0.12 * float(i % 2)))


static func _tilt(pivot: Vector3, roll: float, yaw: float) -> Transform3D:
	var r: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3(0.0, 0.0, 1.0), roll)
	return Transform3D(r, pivot - r * pivot)


static func _arch(w: float, h: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([Vector2(-w * 0.5, 0.0), Vector2(w * 0.5, 0.0)])
	var cy: float = h - w * 0.5
	for i: int in 7:
		var t: float = PI * float(i) / 6.0
		out.append(Vector2(cos(t) * w * 0.5, cy + sin(t) * w * 0.5))
	return out


static func _ground(kit: MeshKit) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)), Vector3(5.9, 0.15, 5.9), GentleUtil.gl("grass2"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31, 0.0)), Vector3(5.9, 0.02, 5.9), GentleUtil.c("grass2"))
	# A winding stone path from the gate to the door.
	for i: int in 7:
		var z: float = 5.2 - 0.55 * float(i) * 1.0
		var x: float = sin(float(i) * 0.9) * 0.5
		GentleUtil.bx(kit, Transform3D(Basis(Vector3.UP, 0.3 * sin(float(i))), Vector3(x, 0.34, z)), Vector3(0.7, 0.03, 0.25), GentleUtil.c("stone"))


# The house: stone base, two crooked stories, gable roofs, windows, door.
static func _house(kit: MeshKit) -> void:
	var wall: Color = GentleUtil.c("violet")
	var roof: Color = GentleUtil.c("royal")
	var gold: Color = GentleUtil.mt("gold")
	# First story.
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, -1.2)), Vector3(3.95, 0.3, 3.15), GentleUtil.c("stone"))
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.3, -1.2)), Vector3(3.8, 1.8, 3.0), wall)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.15, -1.2)), Vector3(4.15, 0.12, 3.35), roof)
	for sx: float in [-3.8, 3.8]:
		GentleUtil.rod(kit, Vector3(sx, 0.7, 1.82), Vector3(sx, 4.1, 1.82), 0.1, GentleUtil.gl("white"), 5)
	for xw: float in [-2.45, 2.45]:
		_window(kit, Vector3(xw, 1.6, 1.82), 1.0, 1.8, 0.0)
	# The door: an arch with a gold knob and a mint glow above.
	GentleUtil.flat_shape(kit, _arch(1.7, 3.0), Vector3(0.0, 0.34, 1.78), Vector3(0.0, 0.0, 1.0), 0.14, GentleUtil.gl("navy"))
	GentleUtil.flat_shape(kit, _arch(1.3, 2.6), Vector3(0.0, 0.34, 1.9), Vector3(0.0, 0.0, 1.0), 0.06, GentleUtil.gl("orange"))
	kit.sphere(Vector3(0.45, 1.5, 2.0), 0.09, gold, 6, 4, true)
	GentleUtil.rod(kit, Vector3(0.0, 0.34, 1.98), Vector3(0.0, 2.7, 1.98), 0.03, GentleUtil.gl("navy"), 4)
	GentleUtil.stairs(kit, Transform3D.IDENTITY, 3.5, 1.3, 2, 0.12, 0.35, GentleUtil.c("stone"), gold)
	# Second story, built flat then turned a little so it sits crooked.
	var s2: int = kit.size()
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.7, -1.2)), Vector3(3.1, 1.5, 2.55), wall)
	GentleUtil.flat_shape(kit, PackedVector2Array([Vector2(-3.6, 0.0), Vector2(3.6, 0.0), Vector2(0.0, 3.4)]), Vector3(0.0, 7.2, -4.0), Vector3(0.0, 0.0, 1.0), 5.4, roof)
	GentleUtil.flat_shape(kit, PackedVector2Array([Vector2(-3.2, 0.12), Vector2(3.2, 0.12), Vector2(0.0, 3.2)]), Vector3(0.0, 7.2, 1.45), Vector3(0.0, 0.0, 1.0), 0.18, GentleUtil.c("violet"))
	_window(kit, Vector3(-1.6, 5.0, 1.4), 0.95, 1.7, 0.0)
	_window(kit, Vector3(1.6, 5.0, 1.4), 0.95, 1.7, 0.0)
	# A round glowing attic window and a gold ridge.
	kit.cylinder(Vector3(0.0, 8.5, 1.5), Vector3(0.0, 8.5, 1.66), 0.62, 0.62, 12, gold, true, false)
	kit.cylinder(Vector3(0.0, 8.5, 1.66), Vector3(0.0, 8.5, 1.72), 0.48, 0.48, 12, GentleUtil.gw("lime"), true, false)
	GentleUtil.rod(kit, Vector3(-0.48, 8.5, 1.74), Vector3(0.48, 8.5, 1.74), 0.03, gold, 4)
	GentleUtil.rod(kit, Vector3(0.0, 8.02, 1.74), Vector3(0.0, 8.98, 1.74), 0.03, gold, 4)
	# Chimney, leaning, with smoke.
	var ch: int = kit.size()
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(-2.6, 9.2, -0.4)), Vector3(0.5, 1.2, 0.5), GentleUtil.gl("coral"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-2.6, 10.5, -0.4)), Vector3(0.62, 0.12, 0.62), gold)
	kit.transform_from(ch, _tilt(Vector3(-2.6, 7.6, -0.4), -0.09, 0.0))
	for i: int in 3:
		kit.sphere(Vector3(-2.9 - 0.3 * float(i), 11.2 + 0.5 * float(i), -0.4), 0.3 + 0.1 * float(i), GentleUtil.c("white"), 7, 4, true)
	kit.transform_from(s2, _tilt(Vector3(0.0, 4.2, -1.2), 0.06, -0.1))
	# Balcony slab and a rail over the door, with the ghost.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.0, 2.6)), Vector3(3.9, 0.12, 0.8), gold)
	GentleUtil.railing(kit, Vector3(-3.7, 4.1, 3.3), Vector3(3.7, 4.1, 3.3), 0.7, gold, GentleUtil.gl("white"), 0.8, 0.035)
	# Pumpkins by the door.
	for p: Vector3 in [Vector3(-1.5, 0.34, 2.6), Vector3(-1.05, 0.34, 2.95), Vector3(1.6, 0.34, 2.7)]:
		_pumpkin(kit, p, 0.42 if p.x < -1.2 else 0.34)
	# Lanterns beside the door.
	for sx2: float in [-1.35, 1.35]:
		GentleUtil.rod(kit, Vector3(sx2, 3.5, 2.0), Vector3(sx2, 3.0, 2.0), 0.02, gold, 3)
		kit.sphere(Vector3(sx2, 2.85, 2.0), 0.2, GentleUtil.gw("orange"), 6, 4, true)


# A lit arched window with a cross frame, a sill and crooked shutters.
static func _window(kit: MeshKit, pos: Vector3, w: float, h: float, tilt: float) -> void:
	GentleUtil.flat_shape(kit, _arch(w + 0.35, h + 0.2), pos + Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.0, 1.0), 0.1, GentleUtil.gl("white"))
	GentleUtil.flat_shape(kit, _arch(w, h), pos, Vector3(0.0, 0.0, 1.0), 0.16, GentleUtil.gw("yellow"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, pos + Vector3(0.0, h * 0.45, 0.2)), Vector3(w * 0.5, 0.04, 0.03), GentleUtil.gl("navy"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, pos + Vector3(0.0, h * 0.5, 0.2)), Vector3(0.04, h * 0.5, 0.03), GentleUtil.gl("navy"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, pos + Vector3(0.0, -0.12, 0.22)), Vector3(w * 0.5 + 0.3, 0.06, 0.2), GentleUtil.mt("gold"))
	for s: float in [-1.0, 1.0]:
		GentleUtil.bx(kit, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), s * (0.12 + tilt)), pos + Vector3(s * (w * 0.5 + 0.45), h * 0.5, 0.1)), Vector3(0.22, h * 0.5, 0.05), GentleUtil.gl("orange"))


# The leaning round tower with a witch hat roof.
static func _tower(kit: MeshKit) -> void:
	var start: int = kit.size()
	var cx: float = 3.7
	var cz: float = 0.9
	var base: Vector3 = Vector3(cx, 0.0, cz)
	kit.lathe(Transform3D(Basis.IDENTITY, base), PackedVector2Array([Vector2(1.9, 0.3), Vector2(1.75, 0.7), Vector2(1.55, 7.2), Vector2(1.9, 7.4), Vector2(1.9, 7.7), Vector2(0.0, 7.7)]), 14, GentleUtil.c("violet"), true)
	kit.lathe(Transform3D(Basis.IDENTITY, base + Vector3(0.0, 7.7, 0.0)), PackedVector2Array([Vector2(2.5, 0.0), Vector2(2.5, 0.15), Vector2(1.6, 0.45), Vector2(0.9, 2.2), Vector2(0.0, 4.2)]), 14, GentleUtil.c("navy"), true, 0.0, PackedColorArray([GentleUtil.c("navy"), GentleUtil.c("navy"), GentleUtil.c("royal")]))
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, base + Vector3(0.0, 7.75, 0.0)), 2.5, 0.09, 14, 5, GentleUtil.mt("gold"))
	GentleUtil.rod(kit, base + Vector3(0.0, 11.8, 0.0), base + Vector3(0.0, 12.6, 0.0), 0.04, GentleUtil.mt("gold"), 4)
	kit.sphere(base + Vector3(0.0, 11.9, 0.0), 0.16, GentleUtil.mt("gold"), 6, 4, true)
	# Windows spiral up the tower (toward the camera side).
	for i: int in 3:
		var a: float = PI * 0.35 + 0.45 * float(i) - 0.1
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var y: float = 2.0 + 2.2 * float(i)
		var p: Vector3 = base + out * 1.62 + Vector3(0.0, y, 0.0)
		GentleUtil.flat_shape(kit, _arch(0.7, 1.3), p, out, 0.12, GentleUtil.gw("yellow" if i != 1 else "lime"), Vector3.UP)
		GentleUtil.flat_shape(kit, _arch(0.95, 1.55), p + out * -0.02 + Vector3(0.0, -0.1, 0.0), out, 0.07, GentleUtil.gl("white"), Vector3.UP)
	kit.transform_from(start, _tilt(base, -0.075, 0.0))


# The weather vane on the main roof: a gold crescent moon, stars and bats.
static func _vane(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var top: Vector3 = Vector3(0.0, 10.55, -1.2)
	GentleUtil.rod(kit, top, top + Vector3(0.0, 2.6, 0.0), 0.07, gold, 5)
	var r: float = 1.4
	var ri: float = 1.15
	var o: float = 0.55
	var ix: float = (r * r - ri * ri + o * o) / (2.0 * o)
	var iy: float = sqrt(r * r - ix * ix)
	var t0: float = atan2(iy, ix)
	var pu: float = atan2(iy, ix - o)
	var shape: PackedVector2Array = PackedVector2Array()
	for i: int in 13:
		var t: float = lerpf(t0, TAU - t0, float(i) / 12.0)
		shape.append(Vector2(cos(t), sin(t)) * r)
	for j: int in 1 + 8:
		var u: float = lerpf(TAU - pu, pu, float(j) / 8.0)
		shape.append(Vector2(o + cos(u) * ri, sin(u) * ri))
	var cen: Vector3 = top + Vector3(0.0, 2.9, 0.0)
	GentleUtil.flat_shape(kit, shape, cen + Vector3(0.0, 0.0, -0.1), Vector3(0.0, 0.0, 1.0), 0.2, GentleUtil.gw("gold"), Vector3(0.0, 1.0, 0.0))
	GentleUtil.star(kit, cen + Vector3(0.3, 0.1, -0.05), Vector3(0.0, 0.0, 1.0), 0.28, 0.1, GentleUtil.gw("white"))
	# Bats hanging by their feet from the moon's horns.
	for s: float in [-1.0, 1.0]:
		var horn: Vector3 = cen + Vector3(ix * 0.9, s * iy * 0.9, 0.0)
		GentleUtil.rod(kit, horn, horn + Vector3(0.0, -0.45, 0.0), 0.015, gold, 3)
		_bat(kit, horn + Vector3(0.0, -0.95, 0.05), 1.3 if s > 0.0 else 1.1)
	# Two bats flying beside the tower and one on the roof ridge.
	_bat(kit, Vector3(2.4, 11.6, 3.0), 1.5)
	_bat(kit, Vector3(-2.2, 12.4, 3.0), 1.2)


static func _bat(kit: MeshKit, pos: Vector3, scale: float) -> void:
	var half: Array[Vector2] = [Vector2(0.0, 0.2), Vector2(0.1, 0.36), Vector2(0.18, 0.2), Vector2(0.55, 0.3), Vector2(0.95, 0.12), Vector2(0.84, -0.04), Vector2(0.66, 0.02), Vector2(0.52, -0.14), Vector2(0.36, -0.02), Vector2(0.16, -0.27), Vector2(0.0, -0.18)]
	var pts: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in half:
		pts.append(p * scale)
	for i: int in range(half.size() - 2, 0, -1):
		pts.append(Vector2(-half[i].x, half[i].y) * scale)
	GentleUtil.flat_shape(kit, pts, pos, Vector3(0.0, 0.0, 1.0), 0.07, GentleUtil.gl("navy"))
	for sx: float in [-0.05, 0.05]:
		kit.sphere(pos + Vector3(sx * scale, 0.1 * scale, 0.1), 0.025, GentleUtil.gw("orange"), 4, 3, true)


# A friendly ghost, 1.4 tall, with a scalloped hem.
static func _ghost(kit: MeshKit) -> void:
	var white: Color = GentleUtil.gl("white")
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.66, 0.2), Vector2(0.64, 0.6), Vector2(0.58, 0.95), Vector2(0.42, 1.2), Vector2(0.2, 1.3), Vector2(0.0, 1.32)]), 10, white, true)
	GentleUtil.scallops(kit, 0.22, 0.62, 5, 0.25, [white], 0.03)
	for s: float in [-1.0, 1.0]:
		kit.sphere(Vector3(s * 0.2, 1.05, -0.5), 0.09, GentleUtil.gl("navy"), 5, 4, true)
		kit.sphere(Vector3(s * 0.36, 0.85, -0.45), 0.08, GentleUtil.gl("pink"), 5, 3, true)
		kit.cylinder(Vector3(s * 0.55, 0.7, -0.1), Vector3(s * 0.95, 1.1, -0.2), 0.1, 0.07, 5, white, false, true)
	kit.sphere(Vector3(0.0, 0.8, -0.58), 0.12, GentleUtil.gl("navy"), 6, 4, true, Vector3(1.4, 0.8, 0.5))


static func _pumpkin(kit: MeshKit, p: Vector3, r: float) -> void:
	for k: int in 5:
		var a: float = PI * float(k) / 5.0
		kit.sphere(p + Vector3(0.0, r * 0.85, 0.0), r, GentleUtil.gl("orange"), 8, 5, true, Vector3(0.55 + 0.45 * absf(sin(a)), 0.85, 0.55 + 0.45 * absf(cos(a))), Basis(Vector3.UP, a))
	kit.cylinder(p + Vector3(0.0, r * 1.5, 0.0), p + Vector3(0.0, r * 1.85, 0.05), 0.07 * r / 0.4, 0.05, 5, GentleUtil.gl("leaf"), true, true)


# Fence, tombstones, a bare tree and the gate.
static func _yard(kit: MeshKit) -> void:
	var ink: Color = GentleUtil.gl("navy")
	var white: Color = GentleUtil.gl("white")
	for i: int in 17:
		var x: float = -5.4 + 0.675 * float(i)
		if absf(x) < 1.0:
			continue
		var lean: float = sin(float(i) * 2.1) * 0.12
		var p: Vector3 = Vector3(x, 0.32, 5.55)
		var xf: Transform3D = Transform3D(Basis(Vector3(0.0, 0.0, 1.0), lean), p + Vector3(0.0, 0.45, 0.0))
		GentleUtil.bx(kit, xf, Vector3(0.1, 0.45, 0.04), white)
		kit.cylinder(xf * Vector3(0.0, 0.45, 0.0), xf * Vector3(0.0, 0.7, 0.0), 0.1, 0.0, 4, white, false, false)
	for z: float in [0.55, 0.9]:
		GentleUtil.rod(kit, Vector3(-5.6, 0.32 + z * 0.55, 5.55), Vector3(-1.0, 0.32 + z * 0.55, 5.55), 0.04, white, 4)
		GentleUtil.rod(kit, Vector3(1.0, 0.32 + z * 0.55, 5.55), Vector3(5.6, 0.32 + z * 0.55, 5.55), 0.04, white, 4)
	for sx: float in [-1.0, 1.0]:
		GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(sx * 1.1, 1.0, 5.55)), Vector3(0.22, 0.7, 0.22), GentleUtil.gl("violet"))
		kit.sphere(Vector3(sx * 1.1, 1.85, 5.55), 0.24, GentleUtil.gw("lime"), 6, 4, true)
	# Tombstones, leaning, in the front left.
	var stones: Array[Vector3] = [Vector3(-4.6, 0.32, 3.8), Vector3(-3.4, 0.32, 4.3), Vector3(-5.0, 0.32, 2.4)]
	for i2: int in stones.size():
		var lean2: float = [0.14, -0.1, 0.07][i2]
		GentleUtil.flat_shape(kit, _arch(0.8, 1.2), stones[i2], Vector3(0.0, 0.0, 1.0), 0.22, GentleUtil.c("stone"), Vector3(-sin(lean2), cos(lean2), 0.0))
		GentleUtil.bx(kit, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), lean2), stones[i2] + Vector3(0.0, 0.85, 0.24)), Vector3(0.06, 0.2, 0.02), GentleUtil.gw("lime"))
		GentleUtil.bx(kit, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), lean2), stones[i2] + Vector3(0.0, 0.9, 0.24)), Vector3(0.18, 0.05, 0.02), GentleUtil.gw("lime"))
	# A bare, twisty tree with a few orange leaves, back left.
	var tb: Vector3 = Vector3(-4.6, 0.32, -4.3)
	kit.cylinder(tb, tb + Vector3(0.3, 3.0, 0.0), 0.4, 0.22, 7, GentleUtil.c("wood_dark"), true, true)
	var tops: Array[Vector3] = [Vector3(-1.4, 4.4, 0.3), Vector3(1.5, 4.9, -0.3), Vector3(0.3, 5.2, 1.0)]
	for t: Vector3 in tops:
		kit.cylinder(tb + Vector3(0.3, 2.6, 0.0), tb + t, 0.16, 0.07, 5, GentleUtil.c("wood_dark"), false, true)
		kit.sphere(tb + t + Vector3(0.0, 0.2, 0.0), 0.55, GentleUtil.c("orange"), 6, 4, true, Vector3(1.2, 0.8, 1.0))
	GentleUtil.rod(kit, tb + Vector3(1.8, 4.9, -0.3), tb + Vector3(1.8, 4.2, -0.3), 0.02, GentleUtil.mt("gold"), 3)
	kit.sphere(tb + Vector3(1.8, 4.0, -0.3), 0.18, GentleUtil.gw("lime"), 6, 4, true)


# The back of the house: a lit back door with a stoop, two lit arched windows,
# a drain pipe, a lamp, pumpkins and a leaning tombstone.
static func _back(kit: MeshKit) -> void:
	var z: float = -4.22
	var back: Vector3 = Vector3(0.0, 0.0, -1.0)
	GentleUtil.flat_shape(kit, _arch(1.5, 2.5), Vector3(0.0, 0.62, z), back, 0.14, GentleUtil.gl("navy"))
	GentleUtil.flat_shape(kit, _arch(1.1, 2.1), Vector3(0.0, 0.62, z - 0.06), back, 0.1, GentleUtil.gw("orange"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, z - 0.55)), Vector3(1.0, 0.12, 0.45), GentleUtil.c("stone"))
	for xw: float in [-2.6, 2.6]:
		GentleUtil.flat_shape(kit, _arch(1.4, 2.1), Vector3(xw, 1.6, z), back, 0.1, GentleUtil.gl("white"))
		GentleUtil.flat_shape(kit, _arch(1.0, 1.9), Vector3(xw, 1.7, z - 0.04), back, 0.14, GentleUtil.gw("yellow"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(xw, 2.6, z - 0.2)), Vector3(0.5, 0.04, 0.03), GentleUtil.gl("navy"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(xw, 2.2, z - 0.2)), Vector3(0.04, 0.9, 0.03), GentleUtil.gl("navy"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(xw, 1.5, z - 0.22)), Vector3(0.75, 0.06, 0.2), GentleUtil.mt("gold"))
	GentleUtil.rod(kit, Vector3(3.75, 0.4, z - 0.15), Vector3(3.75, 4.1, z - 0.15), 0.1, GentleUtil.mt("gold"), 5)
	GentleUtil.lamp(kit, Vector3(-1.5, 0.32, z - 0.7), 2.0, GentleUtil.mt("gold"), GentleUtil.gw("lime"))
	_pumpkin(kit, Vector3(1.8, 0.32, z - 1.0), 0.42)
	_pumpkin(kit, Vector3(-3.4, 0.32, z - 1.3), 0.32)
	GentleUtil.flat_shape(kit, _arch(0.8, 1.2), Vector3(3.2, 0.32, z - 1.8), back, 0.22, GentleUtil.c("stone"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(3.2, 1.2, z - 2.04)), Vector3(0.06, 0.2, 0.02), GentleUtil.gw("lime"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(3.2, 1.25, z - 2.04)), Vector3(0.18, 0.05, 0.02), GentleUtil.gw("lime"))
