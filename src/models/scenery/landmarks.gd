# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Landmarks: tall, wide pieces that make a map recognizable. Origin at the
## middle of the footprint on the ground, front +Z. Windmill and tethered
## balloon are 2x2 pieces (inside 7.6 by 7.6 m), the rest fit one tile.
## The windmill sails, the clock hands and the lighthouse beams are posed in
## the static mesh: the scenery view draws one mesh per item, so nothing here
## moves by itself. The lantern and the lens use the glow finish, which chases
## at night.

const K = preload("res://src/models/scenery/scenery_kit.gd")


static func build(id: String, _style: ModelStyle, _params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	match id:
		"windmill_farm":
			_windmill(kit)
		"lighthouse":
			_lighthouse(kit)
		"balloon_tethered":
			_balloon(kit)
		"clock_tower":
			_clock_tower(kit)
		"bridge_ruin":
			_bridge_ruin(kit)
		"canyon_rock_arch":
			_rock_arch(kit)
		"sea_serpent":
			_sea_serpent(kit)
		"ice_swan":
			_ice_swan(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


## A box in the frame xf at a local position.
static func _lb(kit: MeshKit, xf: Transform3D, pos: Vector3, half: Vector3, c: Color) -> void:
	kit.box(xf * Transform3D(Basis.IDENTITY, pos), half, c, 0.0)


# Windmill --------------------------------------------------------------------

static func _windmill(kit: MeshKit) -> void:
	var cream: Color = K.mt("warm_white")
	var wood: Color = K.mt("trunk_dark")
	# Stone footing and the round, tapering tower.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(2.5, 0.0), Vector2(2.5, 0.35), Vector2(2.3, 0.8), Vector2(0.0, 0.8)]), 12, K.mt("stone_warm"), false)
	var st: int = kit.size()
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.1, 0.7), Vector2(1.3, 6.1)]), 12, cream, true)
	kit.shade_base_from(st, 0.7, 2.6, 0.6)
	for y: float in [2.2, 3.9, 5.5]:
		var r: float = 2.1 - (y - 0.7) * 0.8 / 5.4
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r + 0.08, y - 0.08), Vector2(r + 0.08, y + 0.08)]), 12, wood, false)
	# Gallery ring with a rail.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.55, 3.05), Vector2(2.2, 3.05), Vector2(2.2, 3.18), Vector2(1.55, 3.18)]), 12, K.gl("coral"), false)
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		kit.cylinder(Vector3(cos(a) * 2.12, 3.18, sin(a) * 2.12), Vector3(cos(a) * 2.12, 3.85, sin(a) * 2.12), 0.04, 0.04, 4, K.gl("warm_white"), false, false)
	K.torus(kit, Vector3(0.0, 3.85, 0.0), 2.12, 0.04, K.gl("warm_white"), Vector3.UP, 12, 4)
	# Door and windows on the front, a lit round window above.
	var rf: float = 2.1 - (0.7 - 0.7) * 0.15
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, rf * 0.93)), Vector3(0.5, 0.8, 0.1), K.gl("royal"), 0.04)
	kit.dome(Vector3(0.0, 1.8, rf * 0.9), 0.5, K.gl("royal"), 8, 3, 0.8)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, rf * 0.93 + 0.08)), Vector3(0.07, 0.8, 0.03), K.me("gold"), 0.0)
	kit.sphere(Vector3(0.28, 0.95, rf * 0.93 + 0.12), 0.06, K.me("gold"), 5, 3, true)
	for sy: float in [4.4]:
		var r2: float = 2.1 - (sy - 0.7) * 0.8 / 5.4
		K.torus(kit, Vector3(0.0, sy, r2 * 0.94), 0.34, 0.06, K.gl("coral"), Vector3.BACK, 10, 4)
		kit.cylinder(Vector3(0.0, sy, r2 * 0.94 - 0.02), Vector3(0.0, sy, r2 * 0.94 + 0.03), 0.3, 0.3, 10, K.gs("sky"), true, false)
	# Cap: a round roof with a gold ball.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(1.55, 6.0), Vector2(1.65, 6.25), Vector2(1.25, 6.95), Vector2(0.55, 7.45), Vector2(0.0, 7.7)]), 12, K.gl("red"), true)
	kit.sphere(Vector3(0.0, 7.78, 0.0), 0.15, K.me("gold"), 6, 4, true)
	# Tail: a little fan wheel at the back.
	kit.cylinder(Vector3(0.0, 6.6, -1.0), Vector3(0.0, 6.6, -2.0), 0.07, 0.07, 5, wood, false, false)
	for i2: int in 4:
		var a2: float = float(i2) * PI * 0.5 + 0.3
		var o: Vector3 = Vector3(cos(a2), sin(a2), 0.0)
		kit.box(Transform3D(Basis(Vector3.BACK, a2), Vector3(0.0, 6.6, -2.05) + o * 0.3), Vector3(0.3, 0.1, 0.02), K.mt("sun"), 0.0)
	# Axle, hub and four sails, turned a little as if mid spin.
	var hub: Vector3 = Vector3(0.0, 6.3, 2.0)
	kit.cylinder(Vector3(0.0, 6.3, 1.0), hub, 0.14, 0.14, 6, wood, false, false)
	for i3: int in 4:
		_sail(kit, hub, 0.4 + float(i3) * PI * 0.5, 3.6, i3 % 2 == 0)
	kit.sphere(hub + Vector3(0.0, 0.0, 0.18), 0.3, K.me("gold"), 8, 5, true)
	# Sacks and a barrow by the door.
	for p: Vector3 in [Vector3(-1.1, 0.0, 2.4), Vector3(-0.6, 0.0, 2.7)]:
		K.blob(kit, p + Vector3(0.0, 0.32, 0.0), 0.34, K.mt("stone_warm"), 5 + int(p.x * 10.0), Vector3(1.0, 1.2, 0.9), 7, 5, 0.06)
		kit.cylinder(p + Vector3(0.0, 0.62, 0.0), p + Vector3(0.0, 0.7, 0.0), 0.1, 0.06, 5, K.mt("trunk"), true, false)


## One lattice sail. Local x runs out along the arm, y across it.
static func _sail(kit: MeshKit, hub: Vector3, ang: float, length: float, red_first: bool) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.BACK, ang), hub)
	var wood: Color = K.mt("trunk_dark")
	_lb(kit, xf, Vector3(length * 0.5 + 0.2, 0.0, 0.0), Vector3(length * 0.5 + 0.2, 0.07, 0.07), wood)
	var stripes: int = 6
	var x0: float = 0.9
	var span: float = length - x0
	for i: int in stripes:
		var c: Color = K.mt("red") if (i % 2 == 0) == red_first else K.mt("warm_white")
		var sx: float = x0 + span * (float(i) + 0.5) / float(stripes)
		_lb(kit, xf, Vector3(sx, 0.5, -0.02), Vector3(span / float(stripes) * 0.5, 0.42, 0.02), c)
	for yy: float in [0.08, 0.92]:
		_lb(kit, xf, Vector3(x0 + span * 0.5, yy, 0.0), Vector3(span * 0.5, 0.04, 0.05), wood)
	_lb(kit, xf, Vector3(length, 0.5, 0.0), Vector3(0.04, 0.46, 0.05), wood)


# Lighthouse ------------------------------------------------------------------

static func _lighthouse(kit: MeshKit) -> void:
	# Rocky footing with white foam.
	K.blob(kit, Vector3(0.0, 0.55, 0.0), 1.75, K.mt("stone_dark"), 31, Vector3(1.0, 0.3, 1.0), 10, 5, 0.08)
	K.blob(kit, Vector3(1.2, 0.3, 0.9), 0.6, K.mt("stone"), 32, Vector3(1.0, 0.7, 1.0), 7, 4)
	K.blob(kit, Vector3(-1.3, 0.3, 0.7), 0.5, K.mt("stone"), 33, Vector3(1.0, 0.7, 1.0), 7, 4)
	K.blob(kit, Vector3(-0.5, 0.3, -1.3), 0.6, K.mt("stone_dark"), 34, Vector3(1.0, 0.7, 1.0), 7, 4)
	var y0: float = 0.5
	var bands: int = 5
	var h: float = 1.34
	for i: int in bands:
		var ya: float = y0 + float(i) * h
		var yb: float = ya + h
		var ra: float = _lh_r(ya)
		var rb: float = _lh_r(yb)
		var c: Color = K.gl("red") if i % 2 == 1 else K.gl("warm_white")
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(ra, ya), Vector2(rb, yb)]), 12, c, true)
	var ytop: float = y0 + float(bands) * h
	# Door, round windows going up the front.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.15, _lh_r(1.15) * 0.97)), Vector3(0.32, 0.62, 0.08), K.gl("royal"), 0.03)
	kit.dome(Vector3(0.0, 1.77, _lh_r(1.7) * 0.95), 0.32, K.gl("royal"), 8, 3, 0.8)
	for wy: float in [3.0, 4.6, 6.0]:
		var rr: float = _lh_r(wy)
		K.torus(kit, Vector3(0.0, wy, rr * 0.96), 0.2, 0.05, K.me("gold"), Vector3.BACK, 8, 4)
		kit.cylinder(Vector3(0.0, wy, rr * 0.96 - 0.03), Vector3(0.0, wy, rr * 0.96 + 0.02), 0.18, 0.18, 8, K.gs("sky"), true, false)
	# Gallery.
	var gr: float = _lh_r(ytop) + 0.6
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(_lh_r(ytop) - 0.05, ytop - 0.2), Vector2(gr, ytop - 0.2), Vector2(gr, ytop), Vector2(_lh_r(ytop), ytop)]), 12, K.me("navy"), false)
	for i2: int in 12:
		var a: float = TAU * float(i2) / 12.0
		kit.cylinder(Vector3(cos(a) * (gr - 0.06), ytop, sin(a) * (gr - 0.06)), Vector3(cos(a) * (gr - 0.06), ytop + 0.55, sin(a) * (gr - 0.06)), 0.03, 0.03, 4, K.gl("warm_white"), false, false)
	K.torus(kit, Vector3(0.0, ytop + 0.55, 0.0), gr - 0.06, 0.035, K.gl("warm_white"), Vector3.UP, 12, 4)
	K.torus(kit, Vector3(0.0, ytop + 0.3, 0.0), gr - 0.06, 0.03, K.gl("warm_white"), Vector3.UP, 12, 4)
	# A life ring on the rail.
	K.torus(kit, Vector3(0.0, ytop + 0.32, gr - 0.1), 0.2, 0.07, K.gl("red"), Vector3.BACK, 10, 5)
	# Lantern room: glass between gold posts, a bright lens ring, a red cap.
	var yl: float = ytop
	kit.cylinder(Vector3(0.0, yl, 0.0), Vector3(0.0, yl + 1.35, 0.0), 0.62, 0.62, 8, K.gs("sky"), true, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.64, yl + 0.5), Vector2(0.64, yl + 0.95)]), 8, K.gw("yellow"), false)
	for i3: int in 8:
		var a3: float = TAU * float(i3) / 8.0 + PI / 8.0
		kit.cylinder(Vector3(cos(a3) * 0.64, yl, sin(a3) * 0.64), Vector3(cos(a3) * 0.64, yl + 1.35, sin(a3) * 0.64), 0.045, 0.045, 4, K.me("gold"), false, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.9, yl + 1.3), Vector2(0.9, yl + 1.4), Vector2(0.0, yl + 2.2)]), 12, K.gl("red"), true)
	kit.sphere(Vector3(0.0, yl + 2.25, 0.0), 0.12, K.me("gold"), 6, 4, true)
	kit.cylinder(Vector3(0.0, yl + 2.25, 0.0), Vector3(0.0, yl + 2.9, 0.0), 0.025, 0.025, 4, K.me("navy"), false, false)
	kit.tri_flat(Vector3(0.0, yl + 2.9, 0.0), Vector3(0.0, yl + 2.45, 0.0), Vector3(0.55, yl + 2.68, 0.0), K.mt("coral"), Vector3.BACK)
	kit.tri_flat(Vector3(0.0, yl + 2.9, 0.0), Vector3(0.0, yl + 2.45, 0.0), Vector3(0.55, yl + 2.68, 0.0), K.mt("coral"), Vector3.FORWARD)
	# The beams are not part of this model: src/render/lighthouse_beams.gd draws
	# them for every lighthouse at night, from the lens at height 7.98.


static func _lh_r(y: float) -> float:
	return lerpf(1.35, 0.85, clampf((y - 0.5) / 6.7, 0.0, 1.0))


# Tethered balloon --------------------------------------------------------------

static func _balloon(kit: MeshKit) -> void:
	var cy: float = 8.4
	var big: float = 2.5
	var prof: PackedVector2Array = PackedVector2Array()
	prof.append(Vector2(0.7, 4.95))
	prof.append(Vector2(0.95, 5.45))
	for j: int in range(0, 11):
		var a: float = -1.15 + (PI * 0.5 + 1.15) * float(j) / 10.0
		prof.append(Vector2(big * cos(a), cy + big * 1.25 * sin(a)))
	var gores: PackedColorArray = PackedColorArray([K.gl("red"), K.gl("warm_white"), K.gl("sky"), K.gl("sun"), K.gl("coral"), K.gl("warm_white"), K.gl("teal"), K.gl("sun")])
	kit.lathe(Transform3D.IDENTITY, prof, 16, K.gl("red"), true, 0.0, gores)
	# A mint band around the middle and a gold crown.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(big + 0.02, cy + 0.3), Vector2(big + 0.02, cy + 0.65)]), 16, K.gl("mint"), false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, cy + big * 1.25 - 0.1, 0.0)), PackedVector2Array([Vector2(0.4, 0.0), Vector2(0.25, 0.14), Vector2(0.0, 0.18)]), 8, K.me("gold"), true)
	# Skirt, ropes, burner, basket.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.55, 4.3), Vector2(0.7, 4.95)]), 8, K.gl("navy"), true)
	var by: float = 1.7
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.cylinder(Vector3(sx * 0.55, by + 0.95, sz * 0.45), Vector3(sx * 0.42, 4.5, sz * 0.4), 0.03, 0.03, 4, K.mt("trunk_dark"), false, false)
	kit.cylinder(Vector3(0.0, by + 0.9, 0.0), Vector3(0.0, by + 1.5, 0.0), 0.07, 0.07, 5, K.me("navy"), false, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, by + 1.4, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.26, 0.4), Vector2(0.0, 0.7)]), 7, K.gw("orange"), true)
	kit.block(Vector3(-0.65, by, -0.55), Vector3(0.65, by + 0.9, 0.55), K.mt("trunk"), 0.05)
	for yy: float in [0.25, 0.5, 0.75]:
		kit.block(Vector3(-0.67, by + yy - 0.04, -0.57), Vector3(0.67, by + yy + 0.04, 0.57), K.mt("trunk_dark"), 0.0)
	kit.block(Vector3(-0.72, by + 0.86, -0.62), Vector3(0.72, by + 0.98, 0.62), K.gl("coral"), 0.04)
	kit.block(Vector3(-0.55, by - 0.08, -0.45), Vector3(0.55, by, 0.45), K.mt("trunk_dark"), 0.0)
	# Two guests waving, a head and a hat each.
	for k: int in 2:
		var px: float = -0.28 + 0.56 * float(k)
		kit.block(Vector3(px - 0.17, by + 0.9, -0.1), Vector3(px + 0.17, by + 1.3, 0.1), K.mt("sky") if k == 0 else K.mt("hot_pink"), 0.04)
		kit.sphere(Vector3(px, by + 1.45, 0.0), 0.15, K.mt("#F2C9A0"), 8, 5, true)
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(px, by + 1.52, 0.0)), PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.14, 0.04), Vector2(0.1, 0.16), Vector2(0.0, 0.18)]), 7, K.gl("sun") if k == 0 else K.gl("violet"), true)
	# Three tether lines to pegs in the grass, and a flag on the envelope.
	for i: int in 3:
		var a2: float = TAU * float(i) / 3.0 + 0.6
		var peg: Vector3 = Vector3(cos(a2) * 2.9, 0.0, sin(a2) * 2.9)
		kit.cylinder(Vector3(cos(a2) * 0.5, by - 0.05, sin(a2) * 0.4), peg + Vector3(0.0, 0.2, 0.0), 0.035, 0.035, 4, K.mt("trunk_dark"), false, false)
		kit.cylinder(peg, peg + Vector3(0.0, 0.35, 0.0), 0.07, 0.07, 5, K.me("navy"), true, false)
		kit.sphere(peg + Vector3(0.0, 0.38, 0.0), 0.09, K.gl("red"), 6, 4, true)
	kit.cylinder(Vector3(0.0, cy + big * 1.25, 0.0), Vector3(0.0, cy + big * 1.25 + 0.7, 0.0), 0.03, 0.03, 4, K.me("navy"), false, false)
	kit.tri_flat(Vector3(0.0, cy + big * 1.25 + 0.7, 0.0), Vector3(0.0, cy + big * 1.25 + 0.3, 0.0), Vector3(0.7, cy + big * 1.25 + 0.5, 0.0), K.mt("coral"), Vector3.BACK)
	kit.tri_flat(Vector3(0.0, cy + big * 1.25 + 0.7, 0.0), Vector3(0.0, cy + big * 1.25 + 0.3, 0.0), Vector3(0.7, cy + big * 1.25 + 0.5, 0.0), K.mt("coral"), Vector3.FORWARD)


# Clock tower -------------------------------------------------------------------

static func _clock_tower(kit: MeshKit) -> void:
	var stone: Color = K.mt("stone_warm")
	var light: Color = K.mt("warm_white")
	# Plinth, shaft, stone bands.
	K.sb(kit, Vector3(-1.7, 0.0, -1.7), Vector3(1.7, 0.45, 1.7), K.mt("stone"))
	kit.block(Vector3(-1.35, 0.45, -1.35), Vector3(1.35, 8.4, 1.35), stone, 0.0)
	for y: float in [2.6, 5.2, 8.1]:
		kit.block(Vector3(-1.47, y, -1.47), Vector3(1.47, y + 0.28, 1.47), light, 0.0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.block(Vector3(sx * 1.35 - 0.1 + (0.0 if sx > 0 else -0.0), 0.45, sz * 1.35 - 0.1), Vector3(sx * 1.35 + 0.1, 8.4, sz * 1.35 + 0.1), light, 0.0)
	# Door and tall windows on each side.
	for s: int in 4:
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, float(s) * PI * 0.5), Vector3.ZERO)
		if s == 0:
			_lb(kit, xf, Vector3(0.0, 1.2, 1.37), Vector3(0.5, 0.75, 0.05), K.gl("royal"))
			kit.dome(xf * Vector3(0.0, 1.95, 1.37), 0.5, K.gl("royal"), 8, 3, 0.8)
			_lb(kit, xf, Vector3(0.0, 1.2, 1.4), Vector3(0.04, 0.75, 0.03), K.me("gold"))
		for wy: float in [3.7, 6.6]:
			_lb(kit, xf, Vector3(0.0, wy, 1.36), Vector3(0.28, 0.55, 0.04), K.gw("#FFD98A"))
			kit.dome(xf * Vector3(0.0, wy + 0.55, 1.36), 0.28, K.gw("#FFD98A"), 8, 3, 0.8)
			_lb(kit, xf, Vector3(0.0, wy - 0.58, 1.4), Vector3(0.38, 0.05, 0.07), light)
	# Clock block and the four faces.
	kit.block(Vector3(-1.55, 8.4, -1.55), Vector3(1.55, 10.9, 1.55), K.mt("stone"), 0.0)
	kit.block(Vector3(-1.7, 10.9, -1.7), Vector3(1.7, 11.2, 1.7), light, 0.0)
	for s2: int in 4:
		_clock_face(kit, float(s2) * PI * 0.5)
	# Belfry: four arches, a bell, gold corner caps.
	for sx2: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			kit.block(Vector3(sx2 * 1.2 - 0.17, 11.2, sz2 * 1.2 - 0.17), Vector3(sx2 * 1.2 + 0.17, 12.7, sz2 * 1.2 + 0.17), stone, 0.0)
			kit.sphere(Vector3(sx2 * 1.2, 12.78, sz2 * 1.2), 0.17, K.me("gold"), 6, 4, true)
	kit.block(Vector3(-1.0, 11.2, -1.0), Vector3(1.0, 12.4, 1.0), K.mt("navy"), 0.0)
	kit.block(Vector3(-1.5, 12.65, -1.5), Vector3(1.5, 12.9, 1.5), light, 0.0)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 11.5, 0.0)), PackedVector2Array([Vector2(0.0, 1.0), Vector2(0.1, 0.95), Vector2(0.3, 0.9), Vector2(0.5, 0.2), Vector2(0.58, 0.0), Vector2(0.0, 0.05)]), 8, K.me("gold"), true)
	# Pyramid roof of tiles, a gold ball and a vane.
	var apex: Vector3 = Vector3(0.0, 15.2, 0.0)
	var corners: Array[Vector3] = [Vector3(-1.65, 12.9, 1.65), Vector3(1.65, 12.9, 1.65), Vector3(1.65, 12.9, -1.65), Vector3(-1.65, 12.9, -1.65)]
	for i: int in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var out: Vector3 = ((a + b) * 0.5 - Vector3(0.0, 12.9, 0.0)).normalized()
		for q: int in 4:
			var p: Vector3 = a.lerp(b, float(q) / 4.0)
			var p2: Vector3 = a.lerp(b, float(q + 1) / 4.0)
			kit.tri_flat(apex, p, p2, K.gl("teal") if (q + i) % 2 == 0 else K.gl("mint"), out + Vector3.UP * 0.7)
	kit.sphere(apex + Vector3(0.0, 0.1, 0.0), 0.2, K.me("gold"), 7, 5, true)
	kit.cylinder(apex, apex + Vector3(0.0, 1.0, 0.0), 0.03, 0.02, 4, K.me("gold"), false, false)
	kit.tri_flat(apex + Vector3(0.0, 1.0, 0.0), apex + Vector3(0.0, 0.5, 0.0), apex + Vector3(0.6, 0.75, 0.0), K.mt("coral"), Vector3.BACK)
	kit.tri_flat(apex + Vector3(0.0, 1.0, 0.0), apex + Vector3(0.0, 0.5, 0.0), apex + Vector3(0.6, 0.75, 0.0), K.mt("coral"), Vector3.FORWARD)


## A round clock face on one side of the clock block, hands at ten past ten.
static func _clock_face(kit: MeshKit, yaw: float) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	var cz: float = 1.56
	var cy: float = 9.65
	kit.cylinder(xf * Vector3(0.0, cy, cz - 0.04), xf * Vector3(0.0, cy, cz + 0.07), 1.0, 1.0, 14, K.gw("#FFF1C4"), true, false)
	K.torus(kit, xf * Vector3(0.0, cy, cz + 0.05), 1.0, 0.08, K.me("gold"), xf.basis * Vector3.BACK, 14, 4)
	for h: int in 12:
		var a: float = TAU * float(h) / 12.0
		var big: bool = h % 3 == 0
		var ff: Transform3D = xf * Transform3D(Basis(Vector3.BACK, -a), Vector3(0.0, cy, cz + 0.08))
		var hw: float = 0.07 if big else 0.035
		var hl: float = 0.14 if big else 0.08
		kit.quad_flat(ff * Vector3(-hw, 0.9 - hl, 0.0), ff * Vector3(hw, 0.9 - hl, 0.0), ff * Vector3(hw, 0.9, 0.0), ff * Vector3(-hw, 0.9, 0.0), K.mt("navy"), xf.basis * Vector3.BACK)
	_hands(kit, yaw, 10.0 + 10.0 / 60.0)


## The four pairs of clock hands alone, for a view that wants to turn them to
## the park's time of day: hour is 0 to 24. It is placed at the tower's origin,
## the same place the hands stand in the static tower (which shows ten past
## ten). Nothing calls it yet.
static func clock_hands(hour: float) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	for s: int in 4:
		_hands(kit, float(s) * PI * 0.5, hour)
	return kit.build()


static func _hands(kit: MeshKit, yaw: float, hour: float) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	var cz: float = 1.56
	var cy: float = 9.65
	var hour_a: float = -fposmod(hour, 12.0) / 12.0 * TAU
	var min_a: float = -fposmod(hour, 1.0) * TAU
	_hand(kit, xf, cy, cz, hour_a, 0.5, 0.07)
	_hand(kit, xf, cy, cz, min_a, 0.78, 0.045)
	kit.sphere(xf * Vector3(0.0, cy, cz + 0.16), 0.08, K.me("gold"), 6, 4, true)


static func _hand(kit: MeshKit, xf: Transform3D, cy: float, cz: float, ang: float, length: float, half_w: float) -> void:
	var dir: Vector3 = xf.basis * Vector3(-sin(ang), cos(ang), 0.0)
	var base: Vector3 = xf * Vector3(0.0, cy, cz + 0.12)
	var f: Transform3D = MeshKit.frame_between(base, base + dir)
	f.origin = base + dir * length * 0.5
	kit.box(f, Vector3(half_w, length * 0.5, 0.025), K.mt("navy"), 0.0)


# Stone bridge ruin ----------------------------------------------------------------

static func _bridge_ruin(kit: MeshKit) -> void:
	# A low stone bridge along x: one whole arch over a dry stream bed, a road
	# deck on top and a parapet with a gap broken out of it.
	var cols: Array[Color] = [K.mt("stone_warm"), K.mt("stone"), K.mt("stone_moss"), K.mt("stone_warm")]
	var r_in: float = 1.3
	var spring: float = 0.35
	var r_out: float = r_in + 0.5
	var deck_y: float = spring + r_out + 0.05
	# The dry stream bed: sand with pebbles, running across the arch (along z).
	kit.block(Vector3(-1.5, 0.0, -2.6), Vector3(1.5, 0.12, 2.6), K.mt("#E8D3A0"), 0.03)
	for i: int in 9:
		var pz: float = -2.3 + 0.58 * float(i)
		kit.sphere(Vector3(sin(float(i) * 2.1) * 0.8, 0.16, pz), 0.12 + 0.03 * float(i % 3), K.mt("stone") if i % 2 == 0 else K.mt("stone_warm"), 5, 3, true, Vector3(1.0, 0.6, 1.0))
	# The arch ring: a whole semicircle of stones.
	var n: int = 15
	for i2: int in n:
		var t0: float = PI * float(i2) / float(n)
		var t1: float = PI * float(i2 + 1) / float(n)
		var tm: float = (t0 + t1) * 0.5
		var rad: float = r_in + 0.25
		var c: Vector3 = Vector3(cos(tm) * rad, spring + sin(tm) * rad, 0.0)
		var arc_len: float = rad * (t1 - t0)
		var col: Color = cols[i2 % cols.size()] if i2 != 7 else K.mt("sun")
		kit.box(Transform3D(Basis(Vector3.BACK, tm), c), Vector3(0.25, arc_len * 0.5 - 0.012, 1.0), col, 0.0)
	# The walls on both sides of the arch, in courses, up to the deck.
	for sgn: float in [-1.0, 1.0]:
		var rows: int = int(ceil(deck_y / 0.45))
		for row: int in rows:
			var ya: float = float(row) * 0.45
			var off: float = 0.0 if row % 2 == 0 else 0.35
			var top: float = minf(ya + 0.45, spring + r_out - 0.01)
			var lim: float = r_in
			if top > spring:
				lim = sqrt(maxf(r_out * r_out - (top - spring) * (top - spring), 0.0)) + 0.02
			for k: int in 5:
				var xa: float = maxf(lim + off + 0.72 * float(k) - 0.35, lim)
				var xb: float = minf(lim + off + 0.72 * float(k + 1) - 0.37, 3.65)
				if xb - xa < 0.15 or (row * 7 + k * 5) % 23 == 0:
					continue
				var lo: float = xa if sgn > 0.0 else -xb
				var hi: float = xb if sgn > 0.0 else -xa
				kit.block(Vector3(lo, ya + 0.02, -0.98), Vector3(hi, ya + 0.43, 0.98), cols[(row * 2 + k) % cols.size()], 0.0)
		# Deck, curbs and parapet; the right side has a gap.
		var x0: float = 0.0 if sgn > 0.0 else -3.7
		var x1: float = 3.7 if sgn > 0.0 else 0.0
		kit.block(Vector3(x0, deck_y - 0.12, -1.05), Vector3(x1, deck_y + 0.12, 1.05), K.mt("stone"), 0.02)
		kit.block(Vector3(x0 + 0.1, deck_y + 0.12, -0.7), Vector3(x1 - 0.1, deck_y + 0.15, 0.7), K.mt("stone_warm"), 0.0)
		for z: float in [-1.0, 1.0]:
			var za: float = minf(z * 0.72, z * 1.04)
			var zb: float = maxf(z * 0.72, z * 1.04)
			if sgn < 0.0:
				kit.block(Vector3(-3.7, deck_y + 0.12, za), Vector3(0.0, deck_y + 0.62, zb), K.mt("stone_warm"), 0.02)
			elif z < 0.0:
				kit.block(Vector3(0.0, deck_y + 0.12, za), Vector3(3.7, deck_y + 0.62, zb), K.mt("stone_warm"), 0.02)
			else:
				# The gap: a stub at each end and a low heap between.
				kit.block(Vector3(0.0, deck_y + 0.12, za), Vector3(0.9, deck_y + 0.62, zb), K.mt("stone_warm"), 0.02)
				kit.block(Vector3(1.9, deck_y + 0.12, za), Vector3(3.7, deck_y + 0.62, zb), K.mt("stone_warm"), 0.02)
				kit.block(Vector3(1.2, deck_y + 0.12, za), Vector3(1.6, deck_y + 0.3, zb), K.mt("stone"), 0.02)
		K.blob(kit, Vector3(sgn * 3.0, deck_y + 0.15, 0.0), 0.6, K.mt("leaf"), 41 + int(sgn), Vector3(1.2, 0.4, 1.0), 8, 5, 0.1)
		K.blob(kit, Vector3(sgn * 2.5, 0.9, 1.05), 0.45, K.mt("leaf_dark"), 43 + int(sgn), Vector3(0.7, 1.5, 0.4), 7, 5, 0.1)
	# Fallen stones from the gap, a lamp post stub, flowers.
	for p: Vector3 in [Vector3(1.5, deck_y + 0.15, 1.6), Vector3(1.3, 0.2, 1.6), Vector3(1.9, 0.18, 2.2)]:
		kit.box(Transform3D(Basis(Vector3.UP, p.x * 3.0), p), Vector3(0.28, 0.18, 0.2), K.mt("stone_warm"), 0.03)
	kit.cylinder(Vector3(-3.4, deck_y + 0.15, -0.88), Vector3(-3.4, deck_y + 1.3, -0.88), 0.1, 0.07, 6, K.me("navy"), true, true)
	kit.sphere(Vector3(-3.4, deck_y + 1.4, -0.88), 0.14, K.gw("yellow"), 6, 4, true)
	for q: Vector3 in [Vector3(2.6, deck_y + 0.25, 0.5), Vector3(-2.4, deck_y + 0.25, 0.5)]:
		kit.sphere(q, 0.1, K.mt("pink"), 5, 3, true)
		kit.sphere(q + Vector3(0.15, 0.05, 0.1), 0.08, K.mt("sun"), 5, 3, true)


# Canyon rock arch ----------------------------------------------------------------

static func _rock_arch(kit: MeshKit) -> void:
	var bands: Array[String] = ["#D9643F", "#EE8F52", "#C4513A", "#F6B073", "#D9643F", "#B84632"]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 91
	var st: int = kit.size()
	var rows: int = 13
	var hh: float = 0.5
	var hole_top: float = 4.4
	var hole_a: float = 1.3
	for i: int in rows:
		var ya: float = float(i) * hh
		var ym: float = ya + hh * 0.5
		var c: Color = K.mt(bands[(i / 2) % bands.size()])
		# The outer shape: a stout foot that narrows toward a rounded top.
		var outer: float = 1.82 - 0.0036 * float(i * i)
		if i >= rows - 3:
			outer -= 0.32 * float(i - (rows - 4))
		var depth: float = 1.0 + 0.2 * sin(float(i) * 1.3) - 0.01 * float(i)
		var yaw: float = rng.randf_range(-0.1, 0.1)
		var hw: float = 0.0
		if ym < hole_top:
			hw = hole_a * sqrt(maxf(1.0 - pow(ym / hole_top, 2.4), 0.0))
		if hw > 0.2:
			var wl: float = outer - hw
			for sgn: float in [-1.0, 1.0]:
				var wmod: float = rng.randf_range(-0.12, 0.1)
				var cx: float = sgn * (hw + (wl + wmod) * 0.5) + rng.randf_range(-0.05, 0.05)
				kit.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(cx, ya + hh * 0.5, 0.0)), Vector3((wl + wmod) * 0.5, hh * 0.5, depth), c, 0.09)
		else:
			kit.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(rng.randf_range(-0.05, 0.05), ya + hh * 0.5, 0.0)), Vector3(outer, hh * 0.5, depth * 0.9), c, 0.07)
	kit.jitter_from(st, 0.06, 77)
	# Boulders at the feet, dry tufts and a little cairn.
	K.blob(kit, Vector3(1.1, 0.3, 1.2), 0.55, K.mt("#C9704A"), 51, Vector3(1.2, 0.6, 1.0), 7, 4, 0.12)
	K.blob(kit, Vector3(-1.3, 0.25, 1.3), 0.5, K.mt("#EE8F52"), 52, Vector3(1.2, 0.6, 1.0), 7, 4, 0.12)
	K.blob(kit, Vector3(-1.2, 0.3, -1.0), 0.55, K.mt("#B84632"), 53, Vector3(1.2, 0.6, 1.0), 7, 4, 0.12)
	for k: int in 3:
		kit.sphere(Vector3(0.1 + 0.1 * float(k % 2), 0.12 + 0.2 * float(k), 1.45), 0.2 - 0.04 * float(k), K.mt("stone_warm"), 6, 4, true, Vector3(1.0, 0.7, 1.0))
	for tx: float in [-0.6, 0.7]:
		K.blob(kit, Vector3(tx, 0.18, 1.6), 0.25, K.mt("#B9B35A"), 55 + int(tx * 10.0), Vector3(1.0, 0.8, 1.0), 6, 4, 0.12)


# Sea serpent statue ------------------------------------------------------------

static func _sea_serpent(kit: MeshKit) -> void:
	var st0: int = kit.size()
	var scale_c: Color = K.gl("teal")
	var belly: Color = K.gl("sun")
	# A stone plinth in the water with white foam rings round the coils.
	var pts: PackedVector3Array = PackedVector3Array()
	var steps: int = 22
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var x: float = lerpf(-1.7, 1.1, t)
		var y: float = 0.55 * absf(sin(t * PI * 2.5 + 0.2)) * (1.0 - 0.0) + 0.0
		y = maxf(y, 0.0) * 1.3 + 0.0
		pts.append(Vector3(x, y + 0.05, sin(t * 6.0) * 0.18))
	# Neck rises on the right.
	var neck: Array[Vector3] = [Vector3(1.1, 0.1, 0.0), Vector3(1.3, 0.7, 0.0), Vector3(1.35, 1.4, 0.0), Vector3(1.1, 2.1, 0.0), Vector3(0.7, 2.5, 0.0), Vector3(0.45, 2.4, 0.0)]
	for p: Vector3 in neck:
		pts.append(p)
	K.path_tube(kit, pts, 0.26, 0.2, scale_c, 8)
	# A lighter belly stripe along the coils.
	var belly_pts: PackedVector3Array = PackedVector3Array()
	for p2: Vector3 in neck:
		belly_pts.append(p2 + Vector3(0.0, 0.0, 0.19))
	K.path_tube(kit, belly_pts, 0.06, 0.05, belly, 5)
	# Head: snout, jaw, eye, horns, crest.
	var head: Vector3 = Vector3(0.45, 2.4, 0.0)
	kit.sphere(head, 0.34, scale_c, 9, 6, true, Vector3(1.3, 1.0, 1.0))
	kit.sphere(head + Vector3(-0.35, -0.05, 0.0), 0.2, scale_c, 8, 5, true, Vector3(1.4, 0.9, 0.9))
	kit.sphere(head + Vector3(-0.28, -0.22, 0.0), 0.15, belly, 7, 4, true, Vector3(1.6, 0.6, 0.8))
	for sz: float in [-1.0, 1.0]:
		kit.sphere(head + Vector3(-0.08, 0.13, sz * 0.22), 0.1, K.mt("white"), 6, 4, true)
		kit.sphere(head + Vector3(-0.12, 0.14, sz * 0.29), 0.05, K.mt("navy"), 5, 3, true)
		kit.cylinder(head + Vector3(0.1, 0.25, sz * 0.15), head + Vector3(0.5, 0.65, sz * 0.2), 0.07, 0.015, 5, K.me("gold"), false, true)
	for i2: int in 7:
		var q: Vector3 = (neck[min(i2 + 0, neck.size() - 1)]).lerp(neck[min(i2 + 1, neck.size() - 1)], 0.5)
		kit.tri_flat(q + Vector3(0.0, 0.2, 0.0), q + Vector3(0.0, 0.0, 0.3), q + Vector3(0.0, 0.0, -0.3), K.gl("coral"), Vector3.UP)
	# Fins and spines on the humps.
	for fx: float in [-1.3, -0.6, 0.1, 0.8]:
		var fy: float = 0.45 + 0.35 * sin(fx * 2.2)
		kit.tri_flat(Vector3(fx - 0.15, fy, 0.0), Vector3(fx + 0.15, fy, 0.0), Vector3(fx, fy + 0.4, 0.0), K.gl("coral"), Vector3.BACK)
		kit.tri_flat(Vector3(fx - 0.15, fy, 0.0), Vector3(fx + 0.15, fy, 0.0), Vector3(fx, fy + 0.4, 0.0), K.gl("coral"), Vector3.FORWARD)
	kit.transform_from(st0, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.15), Vector3(0.15, 0.0, 0.0)))
	# Splash ring at the foot, in moving water.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.85, 0.0), Vector2(1.9, 0.08), Vector2(1.7, 0.12), Vector2(0.0, 0.12)]), 14, ModelStyle.flow(K.col("sky")), false)


# Ice swan -----------------------------------------------------------------------

static func _ice_swan(kit: MeshKit) -> void:
	var ice: Color = K.gl("#F4FDFF")
	var ice_lite: Color = K.gs("#8FD6F0")
	# A block of ice with a skirt of snow.
	kit.block(Vector3(-0.9, 0.0, -0.7), Vector3(0.9, 0.5, 0.7), K.gs("#9FDCF5"), 0.1)
	K.blob(kit, Vector3(0.0, 0.1, 0.0), 1.0, K.mt("#F4FBFF"), 21, Vector3(1.0, 0.3, 0.75), 9, 4, 0.08)
	# A deep body with a tail that sweeps up, and two big wings held high.
	kit.sphere(Vector3(0.0, 1.05, -0.05), 0.55, ice, 10, 7, true, Vector3(1.0, 0.8, 1.45))
	kit.sphere(Vector3(0.0, 1.35, -0.85), 0.28, ice, 9, 6, true, Vector3(0.55, 0.5, 1.5), Basis(Vector3.RIGHT, 0.45))
	for sx: float in [-1.0, 1.0]:
		for k: int in 3:
			var wf: Transform3D = Transform3D(Basis(Vector3.BACK, sx * (0.55 + 0.1 * float(k))) * Basis(Vector3.UP, sx * 0.12), Vector3(sx * (0.5 + 0.1 * float(k)), 1.5 + 0.12 * float(k), -0.15 - 0.2 * float(k)))
			kit.sphere(wf.origin, 0.42 - 0.04 * float(k), ice_lite if k == 1 else ice, 8, 5, true, Vector3(0.18, 1.2, 1.1), wf.basis)
	# A thick S neck that rises and bends back, then a head looking down.
	var neck: PackedVector3Array = PackedVector3Array([Vector3(0.0, 1.2, 0.55), Vector3(0.0, 1.5, 0.95), Vector3(0.0, 2.0, 1.05), Vector3(0.0, 2.55, 0.8), Vector3(0.0, 2.75, 0.45), Vector3(0.0, 2.65, 0.25)])
	K.path_tube(kit, neck, 0.21, 0.12, ice, 8)
	kit.sphere(Vector3(0.0, 2.65, 0.3), 0.26, ice, 8, 5, true)
	kit.cylinder(Vector3(0.0, 2.6, 0.45), Vector3(0.0, 2.38, 0.88), 0.14, 0.03, 6, K.gl("coral"), true, true)
	for ex: float in [-1.0, 1.0]:
		kit.sphere(Vector3(ex * 0.13, 2.72, 0.38), 0.04, K.mt("navy"), 4, 3, true)
	# Sparkling glow flecks around it.
	for k2: int in 5:
		var a2: float = TAU * float(k2) / 5.0 + 0.4
		kit.sphere(Vector3(cos(a2) * 0.95, 0.35 + 0.5 * float(k2 % 3), sin(a2) * 0.8), 0.06, K.gw("#E4FAFF"), 4, 2, true)
	# A frosty star on the block.
	kit.star(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.28, 0.7)), 0.18, 0.04, K.gw("#E4FAFF"))
