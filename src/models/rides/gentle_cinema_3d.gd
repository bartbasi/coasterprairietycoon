# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## 3D cinema, 3 by 3 tiles, a show. Royal blue, red and cyan with sun yellow,
## white and gold. The front wears a giant pair of 3D glasses, over a bulb
## marquee, a red carpet and a popcorn bucket. Film reels and crossing
## searchlights stand on the roof. No seats.


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_ground(kit)
	_back(kit)
	_body(kit)
	_glasses(kit)
	_entrance(kit)
	_roof(result, kit)
	_sign(kit)
	_side_posters(kit)
	_popcorn(kit, Vector3(-4.3, 0.3, 4.6))
	result.lights = [Vector3(0.0, 3.8, 4.5), Vector3(0.0, 5.2, 3.5), Vector3(-4.0, 9.8, -2.0), Vector3(4.0, 9.8, -2.0), Vector3(4.1, 5.0, 4.8), Vector3(-4.8, 3.0, 0.0)]
	return ContentUtil.finish(result, kit)


static func _arch(w: float, h: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([Vector2(-w * 0.5, 0.0), Vector2(w * 0.5, 0.0)])
	var cy: float = h - w * 0.5
	for i: int in 7:
		var t: float = PI * float(i) / 6.0
		out.append(Vector2(cos(t) * w * 0.5, cy + sin(t) * w * 0.5))
	return out


static func _ground(kit: MeshKit) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)), Vector3(5.95, 0.15, 5.95), GentleUtil.c("royal"))
	for i: int in 12:
		for j: int in 12:
			if (i + j) % 2 == 0:
				GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-5.5 + float(i), 0.305, -5.5 + float(j))), Vector3(0.5, 0.005, 0.5), GentleUtil.c("sky"))


static func _body(kit: MeshKit) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.8, -0.6)), Vector3(4.6, 3.5, 3.8), GentleUtil.c("royal"))
	# Pilasters and a gold cornice.
	for x: float in [-4.3, 4.3]:
		GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(x, 3.8, 3.3)), Vector3(0.25, 3.3, 0.14), GentleUtil.gl("warm"))
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 7.45, -0.6)), Vector3(4.9, 0.22, 4.1), GentleUtil.mt("gold"))
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 7.75, -0.6)), Vector3(4.7, 0.12, 3.9), GentleUtil.gl("red"))
	for sx: float in [-4.62, 4.62]:
		for k: int in 5:
			GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx, 3.8, -3.0 + 1.5 * float(k))), Vector3(0.03, 3.2, 0.14), GentleUtil.gl("warm"))


# The giant 3D glasses: a red lens, a cyan lens, a bridge and arms down the sides.
static func _glasses(kit: MeshKit) -> void:
	var z: float = 3.2
	var y: float = 5.75
	var face: Basis = ContentUtil.face_south()
	for s: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(s * 1.85, y, z)
		kit.cylinder(c, c + Vector3(0.0, 0.0, 0.5), 1.55, 1.55, 16, GentleUtil.gl("navy"), true, false)
		GentleUtil.torus(kit, Transform3D(face, c + Vector3(0.0, 0.0, 0.5)), 1.47, 0.12, 16, 5, GentleUtil.gl("white"))
		var lens: Color = GentleUtil.gl("red") if s < 0.0 else GentleUtil.gl("sky")
		kit.cylinder(c + Vector3(0.0, 0.0, 0.5), c + Vector3(0.0, 0.0, 0.62), 1.36, 1.36, 16, lens, true, false)
		# A glint across each lens.
		GentleUtil.bx(kit, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -0.7), c + Vector3(-0.4, 0.5, 0.64)), Vector3(0.12, 0.7, 0.01), GentleUtil.gw("white"))
		GentleUtil.bx(kit, Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -0.7), c + Vector3(0.05, 0.25, 0.64)), Vector3(0.06, 0.4, 0.01), GentleUtil.gw("white"))
		# A hinge out to the side wall, then the arm runs back along it.
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(s * 4.05, y, z + 0.3)), Vector3(0.75, 0.12, 0.12), GentleUtil.gl("navy"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(s * 4.78, y, z - 3.6)), Vector3(0.12, 0.12, 3.9), GentleUtil.gl("navy"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(s * 4.78, y - 0.35, z - 7.4)), Vector3(0.12, 0.4, 0.12), GentleUtil.gl("navy"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.25, z + 0.3)), Vector3(0.3, 0.14, 0.14), GentleUtil.gl("navy"))
	GentleUtil.star(kit, Vector3(0.0, y + 2.6, z + 0.1), Vector3(0.0, 0.0, 1.0), 0.7, 0.12, GentleUtil.gw("yellow"))


# Marquee with bulbs, double door, red carpet, posters and rope posts.
static func _entrance(kit: MeshKit) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.55, 4.05)), Vector3(2.9, 0.35, 0.95), GentleUtil.c("yellow"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, 4.9)), Vector3(2.9, 0.04, 0.06), GentleUtil.mt("gold"))
	for i: int in 24:
		var x: float = -2.75 + 0.239 * float(i)
		var col: Color = GentleUtil.gw("white") if i % 2 == 0 else GentleUtil.gw("red")
		GentleUtil.bulb(kit, Vector3(x, 3.15, 5.0), 0.1, col)
		GentleUtil.bulb(kit, Vector3(x, 3.95, 5.0), 0.1, col)
	for s: float in [-1.0, 1.0]:
		for i2: int in 4:
			GentleUtil.bulb(kit, Vector3(s * 2.95, 3.55, 3.4 + 0.45 * float(i2)), 0.1, GentleUtil.gw("white"))
		GentleUtil.rod(kit, Vector3(s * 2.7, 0.3, 4.9), Vector3(s * 2.7, 3.2, 4.9), 0.1, GentleUtil.mt("gold"), 6)
	# The door and its glow.
	GentleUtil.flat_shape(kit, _arch(2.6, 2.7), Vector3(0.0, 0.3, 3.2), Vector3(0.0, 0.0, 1.0), 0.14, GentleUtil.gl("navy"))
	GentleUtil.flat_shape(kit, _arch(2.1, 2.3), Vector3(0.0, 0.3, 3.3), Vector3(0.0, 0.0, 1.0), 0.06, GentleUtil.gw("orange"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 3.38)), Vector3(0.03, 1.0, 0.02), GentleUtil.mt("gold"))
	# Red carpet, with rope posts.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.32, 4.6)), Vector3(0.9, 0.015, 1.4), GentleUtil.gl("red"))
	for s2: float in [-1.15, 1.15]:
		for z: float in [3.8, 5.4]:
			GentleUtil.rod(kit, Vector3(s2, 0.3, z), Vector3(s2, 1.0, z), 0.05, GentleUtil.mt("gold"), 5)
			kit.sphere(Vector3(s2, 1.05, z), 0.09, GentleUtil.mt("gold"), 5, 3, true)
		GentleUtil.rod(kit, Vector3(s2, 0.95, 3.8), Vector3(s2, 0.95, 5.4), 0.035, GentleUtil.gl("red"), 4)
	# Posters on the wall beside the door.
	var icons: Array[String] = ["star", "heart", "bolt", "star"]
	var tones: Array[String] = ["coral", "mint", "yellow", "violet"]
	var px: Array[float] = [-3.7, -3.7, 3.7, 3.7]
	var py: Array[float] = [1.2, 2.6, 1.2, 2.6]
	for i3: int in 4:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(px[i3], py[i3] + 0.4, 3.27)), Vector3(0.62, 0.55, 0.04), GentleUtil.gl("warm"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(px[i3], py[i3] + 0.4, 3.3)), Vector3(0.54, 0.47, 0.03), GentleUtil.gl(tones[i3]))
		var pos: Vector3 = Vector3(px[i3], py[i3] + 0.4, 3.33)
		match icons[i3]:
			"star":
				GentleUtil.star(kit, pos, Vector3(0.0, 0.0, 1.0), 0.32, 0.04, GentleUtil.gw("yellow"))
			"heart":
				GentleUtil.flat_shape(kit, GentleUtil.heart_outline(0.35), pos, Vector3(0.0, 0.0, 1.0), 0.04, GentleUtil.gw("white"))
			_:
				GentleUtil.star(kit, pos, Vector3(0.0, 0.0, 1.0), 0.3, 0.04, GentleUtil.gw("white"))
	var l0: Vector3 = GentleUtil.lamp(kit, Vector3(-3.3, 0.3, 5.4), 2.0, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
	var l1: Vector3 = GentleUtil.lamp(kit, Vector3(3.3, 0.3, 5.4), 2.0, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
	GentleUtil.bunting(kit, l0, l1, 12, 0.6, 0.3, [GentleUtil.c("red"), GentleUtil.c("teal"), GentleUtil.c("yellow"), GentleUtil.c("white")])


# Two film reels and a ribbon of film on the roof, two crossing searchlights.
static func _roof(result: ModelResult, kit: MeshKit) -> void:
	var face: Basis = ContentUtil.face_south()
	var base_y: float = 8.0
	for s: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(s * 2.9, base_y + 1.75, -1.0)
		var rk: MeshKit = MeshKit.new()
		var o: Vector3 = Vector3.ZERO
		rk.cylinder(o + Vector3(0.0, 0.0, -0.3), o + Vector3(0.0, 0.0, 0.3), 1.6, 1.6, 20, GentleUtil.mt("gold"), true, false)
		rk.cylinder(o + Vector3(0.0, 0.0, 0.3), o + Vector3(0.0, 0.0, 0.34), 0.35, 0.35, 10, GentleUtil.gl("navy"), true, false)
		for k: int in 6:
			var a: float = TAU * float(k) / 6.0
			rk.cylinder(o + Vector3(cos(a) * 0.95, sin(a) * 0.95, 0.3), o + Vector3(cos(a) * 0.95, sin(a) * 0.95, 0.35), 0.35, 0.35, 8, GentleUtil.c("royal"), true, false)
		GentleUtil.torus(rk, Transform3D(face, o), 1.6, 0.1, 20, 5, GentleUtil.gl("red"))
		var ri: int = ContentUtil.add_part(result, rk, Transform3D(Basis.IDENTITY, c), -1, "spin", Vector3(0.0, 0.0, 1.0), 0.1 * s, 1.0, 0.0)
		ContentUtil.set_idle(result, ri, 1.0)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(s * 2.9, base_y + 0.15, -1.0)), Vector3(0.3, 0.3, 0.3), GentleUtil.gl("navy"))
	# Film strip drooping between the reels (a flat dark ribbon with sprocket dots).
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	for i: int in 17:
		var t: float = float(i) / 16.0
		var x: float = lerpf(-1.3, 1.3, t)
		pts.append(Vector3(x, base_y + 3.0 - 0.9 * 4.0 * t * (1.0 - t), -1.0 + 0.0))
		rights.append(Vector3(0.0, 0.0, 1.0))
		ups.append(Vector3.UP)
	kit.sweep(pts, rights, ups, PackedVector2Array([Vector2(-0.3, -0.04), Vector2(0.3, -0.04), Vector2(0.3, 0.04), Vector2(-0.3, 0.04)]), Vector2.ZERO, GentleUtil.gl("navy"), false)
	# Searchlights: a base, and a lamp with a pale glowing beam that sways.
	for s2: float in [-1.0, 1.0]:
		var p: Vector3 = Vector3(s2 * 4.2, base_y, 2.2)
		kit.cylinder(p, p + Vector3(0.0, 0.6, 0.0), 0.4, 0.3, 8, GentleUtil.gl("navy"), true, true)
		var lk: MeshKit = MeshKit.new()
		lk.sphere(Vector3.ZERO, 0.34, GentleUtil.gw("white"), 8, 5, true)
		var dir: Vector3 = Vector3(-s2 * 0.35, 1.0, -0.2).normalized()
		lk.cylinder(Vector3.ZERO, dir * 6.5, 0.1, 0.5, 8, GentleUtil.gw("warm"), false, true)
		var li: int = ContentUtil.add_part(result, lk, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.8, 0.0)), -1, "swing", Vector3(1.0, 0.0, 0.0), 0.12, 0.14, 0.5 * s2)
		ContentUtil.set_idle(result, li, 1.0)


# A giant popcorn bucket.
static func _popcorn(kit: MeshKit, p: Vector3) -> void:
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("red"), GentleUtil.gl("white")])
	kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.55, 0.0), Vector2(0.85, 1.7), Vector2(0.0, 1.7)]), 12, GentleUtil.gl("red"), false, 0.0, stripes)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.7, 0.0)), 0.85, 0.07, 12, 4, GentleUtil.mt("gold"))
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0
		var r: float = 0.55 * sqrt(float(i % 7) / 7.0 + 0.1)
		var h: float = 1.7 + 0.3 + 0.25 * float(i % 3)
		kit.sphere(p + Vector3(cos(a) * r, h, sin(a) * r), 0.22, GentleUtil.c("warm" if i % 3 != 0 else "yellow"), 6, 4, true)


# The back: a stage door under a striped awning, an exit sign, two posters
# under bulbs, a lamp and two roof vents, so the back is not a blank wall.
static func _back(kit: MeshKit) -> void:
	var z: float = -4.42
	var back: Vector3 = Vector3(0.0, 0.0, -1.0)
	GentleUtil.flat_shape(kit, _arch(2.2, 2.6), Vector3(0.0, 0.3, z), back, 0.14, GentleUtil.gl("navy"))
	GentleUtil.flat_shape(kit, _arch(1.8, 2.3), Vector3(0.0, 0.3, z - 0.1), back, 0.06, GentleUtil.gw("orange"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, z - 0.6)), Vector3(1.3, 0.04, 0.5), GentleUtil.gl("red"))
	kit.awning(Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 3.5, z - 0.05)), 3.4, 0.9, 0.3, 6, GentleUtil.gl("red"), GentleUtil.gl("warm"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.05, z - 0.08)), Vector3(0.55, 0.2, 0.05), GentleUtil.gw("mint"))
	for s: float in [-1.0, 1.0]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(s * 3.1, 2.3, z - 0.06)), Vector3(0.7, 1.0, 0.04), GentleUtil.gl("warm"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(s * 3.1, 2.3, z - 0.1)), Vector3(0.6, 0.9, 0.03), GentleUtil.gl("coral" if s < 0.0 else "mint"))
		GentleUtil.star(kit, Vector3(s * 3.1, 2.3, z - 0.14), Vector3(0.0, 0.0, -1.0), 0.4, 0.04, GentleUtil.gw("yellow"))
		for i: int in 5:
			GentleUtil.bulb(kit, Vector3(s * 3.1 - 0.6 + 0.3 * float(i), 3.4, z - 0.12), 0.08, GentleUtil.gw("white"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(s * 3.2, 8.25, -3.0)), Vector3(0.7, 0.35, 0.5), GentleUtil.gl("warm"))
		kit.cylinder(Vector3(s * 3.2, 8.6, -3.0), Vector3(s * 3.2, 8.65, -3.0), 0.3, 0.3, 8, GentleUtil.gl("navy"), true, false)
	GentleUtil.lamp(kit, Vector3(-1.9, 0.3, z - 0.5), 2.2, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))
	GentleUtil.lamp(kit, Vector3(1.9, 0.3, z - 0.5), 2.2, GentleUtil.mt("gold"), GentleUtil.gw("yellow"))


## A tall blade sign on the right of the door, with a film star and arrows on
## both faces and no letters.
static func _sign(kit: MeshKit) -> void:
	var x: float = 4.1
	var z: float = 5.0
	GentleUtil.rod(kit, Vector3(x, 0.3, z), Vector3(x, 3.4, z), 0.1, GentleUtil.mt("gold"), 6)
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 5.2, z)), Vector3(0.85, 1.9, 0.1), GentleUtil.c("navy"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 7.15, z)), Vector3(0.95, 0.08, 0.14), GentleUtil.mt("gold"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(x, 3.25, z)), Vector3(0.95, 0.08, 0.14), GentleUtil.mt("gold"))
	var g: Color = GentleUtil.gw("yellow")
	# A big film star on both faces, with arrows pointing down to the door, so
	# the sign reads from every side.
	for side: float in [-1.0, 1.0]:
		var f: float = z + 0.07 * side
		var n: Vector3 = Vector3(0.0, 0.0, side)
		GentleUtil.star(kit, Vector3(x, 5.9, f), n, 0.7, 0.04, g)
		for k: int in 2:
			var ay: float = 4.6 - 0.75 * float(k)
			GentleUtil.flat_shape(kit, PackedVector2Array([Vector2(-0.45, 0.3), Vector2(0.0, 0.0), Vector2(0.45, 0.3), Vector2(0.45, 0.5), Vector2(0.0, 0.2), Vector2(-0.45, 0.5)]), Vector3(x, ay, f), n, 0.04, GentleUtil.gw("red"))
	for i: int in 6:
		GentleUtil.bulb(kit, Vector3(x - 0.78, 3.5 + 0.7 * float(i), z + 0.1), 0.07, GentleUtil.gw("white" if i % 2 == 0 else "red"))
		GentleUtil.bulb(kit, Vector3(x + 0.78, 3.5 + 0.7 * float(i), z + 0.1), 0.07, GentleUtil.gw("white" if i % 2 == 0 else "red"))


## A poster wall along the left side: three big framed posters with glowing
## shapes, each lit by a small lamp.
static func _side_posters(kit: MeshKit) -> void:
	var tones: Array[String] = ["coral", "mint", "violet"]
	for i: int in 3:
		var z: float = -2.4 + 2.0 * float(i)
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-4.7, 3.0, z)), Vector3(0.05, 1.05, 0.7), GentleUtil.mt("gold"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-4.76, 3.0, z)), Vector3(0.04, 0.95, 0.6), GentleUtil.c(tones[i]))
		var pos: Vector3 = Vector3(-4.82, 3.0, z)
		var n: Vector3 = Vector3(-1.0, 0.0, 0.0)
		if i == 1:
			GentleUtil.flat_shape(kit, GentleUtil.heart_outline(0.4), pos, n, 0.04, GentleUtil.gw("white"))
		else:
			GentleUtil.star(kit, pos, n, 0.42, 0.04, GentleUtil.gw("yellow"))
		GentleUtil.bulb(kit, Vector3(-4.9, 4.2, z), 0.1, GentleUtil.gw("yellow"))
