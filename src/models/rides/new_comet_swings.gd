# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Comet Swings, 5 by 5 tiles. A navy tower carries a crown painted as a night
## sky, with a crescent moon on a spire. The crown rises on a gold mast, tips
## to one side and turns, and eight swinging benches of four chairs each fly
## out under it. Every bench has a comet on its back. Palette: navy, royal
## blue and violet for the night, sun yellow and gold for the stars, magenta
## for the comets.
## Seats: 8 benches with 4 chairs. Parts: 0 the rising mast, 1 the tilting
## crown, 2 the turning crown, 3 to 10 the benches (swing), 11 the star ring,
## 12 the telescope dome.

const U: GDScript = preload("res://src/models/rides/new_util_d.gd")
const STEM_TOP: float = 6.0
const CROWN_R: float = 7.4
const CHAIN_R: float = 5.2
const CHAIN_L: float = 4.7
const REST: float = 0.45
const BENCHES: int = 8
const RISE: float = 2.0


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	var lights: Array[Vector3] = []
	_ground(base)
	_tower(base)
	_corners(base, lights)
	# The mast rises out of the tower.
	var mast: MeshKit = MeshKit.new()
	_mast(mast)
	var mast_i: int = ContentUtil.add_part(result, mast, Transform3D(Basis.IDENTITY, Vector3(0.0, STEM_TOP, 0.0)), -1, "lift", Vector3.UP, 0.0, RISE, 0.0)
	# The gimbal tips the crown, slowly.
	var gimbal: MeshKit = MeshKit.new()
	gimbal.sphere(Vector3.ZERO, 0.55, GentleUtil.mt("gold"), 8, 5, true)
	GentleUtil.torus(gimbal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.7, 0.07, 12, 4, GentleUtil.gl("yellow"))
	var tilt_i: int = ContentUtil.add_part(result, gimbal, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)), mast_i, "tilt", Vector3.BACK, 0.25, 0.16, 0.0)
	# The crown turns.
	var crown: MeshKit = MeshKit.new()
	_crown(crown)
	var spin_i: int = ContentUtil.add_part(result, crown, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)), tilt_i, "spin", Vector3.UP, 0.7, 0.0, 0.0)
	# Eight benches, each four chairs and a comet.
	var tones: Array[Array] = [["magenta", "yellow"], ["sky", "pink"], ["violet", "yellow"], ["coral", "sky"]]
	for i: int in BENCHES:
		var a: float = TAU * float(i) / float(BENCHES)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var tone: Array = tones[i % 4]
		var bk: MeshKit = MeshKit.new()
		_bench(bk, GentleUtil.gl(str(tone[0])), GentleUtil.gl(str(tone[1])))
		var yaw: Basis = Basis(Vector3.UP, atan2(out.x, out.z))
		var piv: Transform3D = Transform3D(yaw * Basis(Vector3.RIGHT, -REST), out * CHAIN_R + Vector3(0.0, -0.05, 0.0))
		var part: int = ContentUtil.add_part(result, bk, piv, spin_i, "swing", Vector3.RIGHT, 0.4 + 0.02 * float(i % 2), 0.32, 0.07 * float(i))
		for sx: float in [-1.2, -0.4, 0.4, 1.2]:
			ContentUtil.add_seat(result, part, Transform3D(Basis(Vector3.UP, PI), Vector3(sx, -CHAIN_L + 0.4, 0.05)))
	# A ring of stars turning over the tower's top, and the telescope dome.
	var ring: MeshKit = MeshKit.new()
	_star_ring(ring)
	ContentUtil.add_part(result, ring, Transform3D(Basis.IDENTITY, Vector3(0.0, STEM_TOP - 4.8, 0.0)), -1, "spin", Vector3.UP, -0.9, 0.0, 0.0)
	var dome: MeshKit = MeshKit.new()
	_telescope(dome)
	ContentUtil.add_part(result, dome, Transform3D(Basis(Vector3.UP, -PI * 0.75), Vector3(-7.4, 2.3, -7.4)), -1, "swing", Vector3.UP, 0.06, 0.9, 0.0)
	ContentUtil.set_idle(result, 11, 0.7)
	ContentUtil.set_idle(result, 12, 0.8)
	lights.append(Vector3(0.0, 4.0, 0.0))
	lights.append(Vector3(0.0, STEM_TOP + 3.0, 0.0))
	result.lights = lights
	return ContentUtil.finish(result, base)


# Dark blue paving with a star inlay, a ring of lamps and a low fence.
static func _ground(kit: MeshKit) -> void:
	var navy: Color = GentleUtil.gl("navy")
	var royal: Color = GentleUtil.gl("royal")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(9.9, 0.0), Vector2(9.9, 0.24), Vector2(9.7, 0.3), Vector2(0.0, 0.3)]), 24, navy, false, 0.0, PackedColorArray([GentleUtil.tone(navy, -0.1), GentleUtil.tone(navy, -0.1)]))
	_sky_floor(kit)
	GentleUtil.flat_ring(kit, 0.31, 4.5, 5.0, 24, GentleUtil.gl("violet"))
	GentleUtil.flat_ring(kit, 0.31, 9.0, 9.4, 24, royal)
	# A great star in the paving.
	kit.star(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.33, 0.0)), 6.4, 0.05, GentleUtil.tone(royal, -0.15), 8, 0.62)
	kit.star(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, PI / 8.0), Vector3(0.0, 0.37, 0.0)), 4.2, 0.05, GentleUtil.gl("violet"), 8, 0.62)
	# A low fence of star posts, open at the front.
	for i: int in 36:
		var a: float = TAU * float(i) / 36.0
		if absf(a - PI * 0.5) < 0.3:
			continue
		var p: Vector3 = Vector3(cos(a) * 9.6, 0.3, sin(a) * 9.6)
		kit.cylinder(p, p + Vector3(0.0, 0.9, 0.0), 0.06, 0.05, 4, GentleUtil.mt("gold"), false, true)
		U.dot(kit, p + Vector3(0.0, 1.0, 0.0), 0.1, GentleUtil.gw("yellow") if i % 3 == 0 else GentleUtil.gw("white"))
	GentleUtil.arc_tube(kit, Vector3(0.0, 0.85, 0.0), 9.6, PI * 0.5 + 0.3, PI * 0.5 + TAU - 0.3, 40, 0.04, GentleUtil.mt("gold"), 4)
	# The gate: two crescent topped posts.
	for sx: float in [-1.0, 1.0]:
		var gp: Vector3 = Vector3(sx * 2.2, 0.3, 9.6)
		kit.cylinder(gp, gp + Vector3(0.0, 3.0, 0.0), 0.16, 0.12, 6, GentleUtil.gl("royal"), true, true)
		kit.star(Transform3D(Basis.IDENTITY, gp + Vector3(0.0, 3.5, 0.0)), 0.45, 0.1, GentleUtil.gw("yellow"), 5, 0.5)
		kit.star(Transform3D(Basis(Vector3.UP, PI * 0.5), gp + Vector3(0.0, 3.5, 0.0)), 0.45, 0.1, GentleUtil.gw("yellow"), 5, 0.5)
		U.dot(kit, gp + Vector3(0.0, 1.0, 0.2), 0.09, GentleUtil.gw("sky"))
	kit.stairs(Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, 8.2)), 3.2, 0.3, 0.9, 2, GentleUtil.gl("violet"), GentleUtil.gl("yellow"))


# The tower: a flared navy stem with star medallions and lit rings.
static func _tower(kit: MeshKit) -> void:
	var navy: Color = GentleUtil.gl("navy")
	var royal: Color = GentleUtil.gl("royal")
	var violet: Color = GentleUtil.gl("violet")
	var gold: Color = GentleUtil.mt("gold")
	var stripes: PackedColorArray = PackedColorArray([royal, navy, violet, navy])
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.2, 0.3), Vector2(2.7, 0.7), Vector2(1.7, 1.8), Vector2(1.25, 3.2), Vector2(1.1, STEM_TOP - 1.5), Vector2(1.2, STEM_TOP - 0.3), Vector2(1.5, STEM_TOP)]), 12, navy, true, 0.0, stripes)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.75, 0.0)), 2.7, 0.14, 12, 4, gold)
	for y: float in [2.4, 4.2]:
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), 1.3 - 0.1 * (y / 4.2), 0.1, 12, 4, gold)
		for k: int in 12:
			var a: float = TAU * float(k) / 12.0
			U.dot(kit, Vector3(cos(a) * (1.32 - 0.1 * (y / 4.2)), y + 0.2, sin(a) * (1.32 - 0.1 * (y / 4.2))), 0.07, GentleUtil.gw("yellow") if k % 2 == 0 else GentleUtil.gw("sky"))
	for k2: int in 4:
		var a2: float = TAU * float(k2) / 4.0 + PI * 0.25
		var d: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var yaw: Basis = Basis(Vector3.UP, atan2(d.x, d.z))
		kit.star(Transform3D(yaw, d * 1.42 + Vector3(0.0, 3.3, 0.0)), 0.55, 0.12, GentleUtil.gw("yellow"), 5, 0.45)
		kit.pictogram(Transform3D(yaw, d * 2.0 + Vector3(0.0, 1.6, 0.0)), 0.5, royal, GentleUtil.gw("yellow"), "star", gold)
	# A collar where the mast leaves.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, STEM_TOP - 0.1, 0.0)), PackedVector2Array([Vector2(1.55, 0.0), Vector2(1.4, 0.35), Vector2(0.75, 0.5)]), 12, gold, true)


# The gold mast that rises, with a lamp ring at its foot.
static func _mast(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	kit.cylinder(Vector3(0.0, -2.4, 0.0), Vector3(0.0, 0.9, 0.0), 0.5, 0.42, 8, gold, false, true)
	for y: float in [-1.8, -0.9, 0.0]:
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), 0.52, 0.06, 8, 4, GentleUtil.gl("yellow"))


# The crown: a night sky dome with gores, stars, a moon and a comet, a lit valance under it.
static func _crown(kit: MeshKit) -> void:
	var navy: Color = GentleUtil.gl("navy")
	var royal: Color = GentleUtil.gl("royal")
	var violet: Color = GentleUtil.gl("violet")
	var gold: Color = GentleUtil.mt("gold")
	var gores: PackedColorArray = PackedColorArray([navy, royal, violet, navy, royal, navy])
	# Underside, flat and dark, with a ring of painted stars.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.9, 0.0), Vector2(CROWN_R, -0.1)]), 12, GentleUtil.tone(navy, -0.2), false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), PackedVector2Array([Vector2(CROWN_R, 0.0), Vector2(CROWN_R + 0.2, 0.2), Vector2(CROWN_R, 0.5), Vector2(CROWN_R - 1.3, 0.95), Vector2(CROWN_R - 3.6, 1.6), Vector2(1.2, 2.1), Vector2(0.0, 2.2)]), 12, royal, true, 0.0, gores)
	# The painted sky: stars and a bright comet on top.
	for i: int in 16:
		var a: float = float(i) * 2.399
		var rr: float = (1.1 + 5.6 * sqrt(float(i + 1) / 16.0))
		var yy: float = _dome_y(rr) + 0.04
		var col: Color = GentleUtil.gw("yellow") if i % 3 == 0 else GentleUtil.gw("white")
		var p: Vector3 = Vector3(cos(a) * rr, yy, sin(a) * rr)
		if i % 2 == 0:
			kit.star(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.0) * Basis(Vector3.BACK, a), p), 0.38, 0.07, col, 5, 0.45)
		else:
			U.dot(kit, p, 0.1, col)
	# The crescent moon on its spire.
	var spire: Vector3 = Vector3(0.0, 2.2, 0.0)
	kit.cylinder(spire, spire + Vector3(0.0, 0.9, 0.0), 0.12, 0.07, 5, gold, false, true)
	var moon: PackedVector2Array = PackedVector2Array()
	for k: int in 11:
		var t: float = -PI * 0.55 + PI * 1.1 * float(k) / 10.0
		moon.append(Vector2(cos(t) * 0.8, sin(t) * 0.8))
	for k2: int in range(10, -1, -1):
		var t2: float = -PI * 0.55 + PI * 1.1 * float(k2) / 10.0
		moon.append(Vector2(cos(t2) * 0.56 + 0.28, sin(t2) * 0.66))
	kit.plate(Transform3D(Basis.IDENTITY, spire + Vector3(0.0, 1.5, 0.0)), moon, 0.2, GentleUtil.gw("yellow"))
	kit.star(Transform3D(Basis(Vector3.UP, PI * 0.5), spire + Vector3(0.2, 1.8, 0.0)), 0.3, 0.1, GentleUtil.gw("white"), 5, 0.45)
	# A ring of bulbs and pennants at the rim, hooks for the chains.
	var cols: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("sky"), GentleUtil.gw("pink")]
	U.dots_ring(kit, 0.45, CROWN_R + 0.02, 24, 0.1, cols)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), CROWN_R + 0.05, 0.1, 12, 4, gold)
	for i2: int in BENCHES:
		var a2: float = TAU * float(i2) / float(BENCHES)
		var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		# A hanger plate with a gold ring at each chain spot.
		kit.sphere(out * CHAIN_R + Vector3(0.0, -0.2, 0.0), 0.34, gold, 6, 4, true)
		GentleUtil.rod(kit, out * CHAIN_R + Vector3(0.0, -0.1, 0.0), out * 3.0 + Vector3(0.0, -0.05, 0.0), 0.07, gold, 4)
		var b: float = a2 + TAU / float(BENCHES) * 0.5
		GentleUtil.flag_pole(kit, Vector3(cos(b) * (CROWN_R - 0.9), _dome_y(CROWN_R - 0.9) - 0.05, sin(b) * (CROWN_R - 0.9)), 1.0, GentleUtil.tangent(b), GentleUtil.c("magenta") if i2 % 2 == 0 else GentleUtil.c("yellow"), gold)
	# A scalloped valance in night colors under the rim.
	GentleUtil.scallops(kit, 0.0, CROWN_R + 0.1, 24, 0.55, [GentleUtil.gl("violet"), GentleUtil.gl("royal")], 0.12)


static func _dome_y(r: float) -> float:
	# The crown profile above: heights at radii from the rim in.
	var pts: Array[Vector2] = [Vector2(CROWN_R, 0.4), Vector2(CROWN_R - 1.3, 0.85), Vector2(CROWN_R - 3.6, 1.5), Vector2(1.2, 2.0), Vector2(0.0, 2.1)]
	for i: int in pts.size() - 1:
		if r <= pts[i].x and r >= pts[i + 1].x:
			var t: float = (pts[i].x - r) / maxf(pts[i].x - pts[i + 1].x, 0.001)
			return lerpf(pts[i].y, pts[i + 1].y, t)
	return 2.1


# A bench of four chairs on two chains, in the frame of its hinge: hangs down, faces +Z.
static func _bench(kit: MeshKit, chair: Color, comet: Color) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var navy: Color = GentleUtil.gl("navy")
	var s0: int = kit.size()
	for sx: float in [-1.9, 1.9]:
		kit.cylinder(Vector3(sx, 0.0, 0.0), Vector3(sx, -CHAIN_L + 0.55, 0.0), 0.035, 0.035, 3, GentleUtil.mt("silver"), false, true)
		for k: int in 3:
			kit.sphere(Vector3(sx, -0.9 - 1.3 * float(k), 0.0), 0.1, gold, 4, 3, true)
	var y0: float = -CHAIN_L
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y0 + 0.05, 0.0)), Vector3(2.15, 0.07, 0.6), GentleUtil.gl("wood_dark"))
	for sx2: float in [-1.2, -0.4, 0.4, 1.2]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx2, y0 + 0.2, 0.0)), Vector3(0.36, 0.06, 0.42), chair)
		GentleUtil.bx(kit, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(sx2, y0 + 0.62, -0.42)), Vector3(0.34, 0.36, 0.05), chair)
	kit.paint_from(s0, 1, chair)
	# Back rail and armrests, and a lap bar on two posts.
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y0 + 1.05, -0.45)), Vector3(2.05, 0.04, 0.05), gold)
	for sx3: float in [-2.0, 2.0]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sx3, y0 + 0.5, -0.02)), Vector3(0.05, 0.5, 0.5), navy)
	GentleUtil.rod(kit, Vector3(-1.95, y0 + 0.55, 0.38), Vector3(1.95, y0 + 0.55, 0.38), 0.04, gold, 4)
	for sx4: float in [-1.95, 1.95]:
		GentleUtil.rod(kit, Vector3(sx4, y0 + 0.2, 0.38), Vector3(sx4, y0 + 0.55, 0.38), 0.04, gold, 4)
	# The comet on the outer face: a glowing head, three streaks trailing down.
	var s1: int = kit.size()
	kit.star(Transform3D(Basis.IDENTITY, Vector3(0.0, y0 - 0.18, 0.66)), 0.4, 0.1, GentleUtil.gw("yellow"), 5, 0.45)
	for k2: int in 3:
		var x: float = -0.5 + 0.5 * float(k2)
		kit.box(Transform3D(Basis(Vector3.BACK, 0.0), Vector3(x, y0 - 0.55, 0.62)), Vector3(0.07, 0.3 - 0.05 * float(k2 % 2), 0.03), comet, 0.0)
	# A comet's tail behind every chair: flat glowing spikes trailing back toward the tower.
	for k3: int in 4:
		var tx: float = -1.2 + 0.8 * float(k3)
		var tail: Color = GentleUtil.gw("yellow") if k3 % 2 == 0 else GentleUtil.gw("sky")
		var base_p: Vector3 = Vector3(tx, y0 + 0.75, -0.5)
		var tip: Vector3 = Vector3(tx + 0.05, y0 + 1.5, -2.1)
		kit.tri_flat(base_p + Vector3(-0.17, 0.0, 0.0), base_p + Vector3(0.17, 0.0, 0.0), tip, tail, Vector3.UP)
		kit.tri_flat(base_p + Vector3(-0.17, 0.0, 0.0), base_p + Vector3(0.17, 0.0, 0.0), tip, tail, Vector3.DOWN)
		kit.sphere(base_p + Vector3(0.0, 0.0, -0.05), 0.15, tail, 4, 2, true)
	kit.paint_from(s1, 2, comet)


static func _star_ring(kit: MeshKit) -> void:
	var cols: Array[Color] = [GentleUtil.gw("yellow"), GentleUtil.gw("white"), GentleUtil.gw("sky")]
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var p: Vector3 = Vector3(cos(a) * 1.7, 0.0, sin(a) * 1.7)
		kit.star(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), p), 0.3, 0.07, cols[i % 3], 5, 0.45)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3.ZERO), 1.35, 0.05, 12, 3, GentleUtil.mt("gold"))


# Corner dressing: a lamp with a crescent, a bench, a planet fountain, a rocket.
static func _corners(kit: MeshKit, lights: Array[Vector3]) -> void:
	var gold: Color = GentleUtil.mt("gold")
	# A planet with a ring on a stand (back right).
	var p: Vector3 = Vector3(7.3, 0.3, -7.3)
	kit.cylinder(p, p + Vector3(0.0, 1.4, 0.0), 0.2, 0.15, 6, gold, true, true)
	kit.sphere(p + Vector3(0.0, 2.6, 0.0), 1.1, GentleUtil.gl("orange"), 10, 6, true)
	GentleUtil.torus(kit, Transform3D(Basis(Vector3.BACK, 0.35), p + Vector3(0.0, 2.6, 0.0)), 1.9, 0.12, 14, 4, GentleUtil.gl("yellow"))
	kit.sphere(p + Vector3(0.45, 2.9, 0.7), 1.0, GentleUtil.tone(GentleUtil.gl("orange"), -0.25), 5, 3, true, Vector3(0.35, 0.18, 0.3))
	# A small rocket (front left).
	var r: Vector3 = Vector3(-7.4, 0.3, 7.0)
	kit.lathe(Transform3D(Basis.IDENTITY, r + Vector3(0.0, 0.5, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.65, 0.0), Vector2(0.8, 1.2), Vector2(0.6, 2.4), Vector2(0.0, 3.4)]), 8, GentleUtil.gl("white"), true)
	kit.cylinder(r + Vector3(0.0, 2.7, 0.0), r + Vector3(0.0, 3.7, 0.0), 0.5, 0.0, 8, GentleUtil.gl("red"), true, true)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		kit.box(Transform3D(Basis(Vector3.UP, -a), r + d * 0.7 + Vector3(0.0, 0.8, 0.0)), Vector3(0.45, 0.45, 0.04), GentleUtil.gl("red"), 0.0)
	kit.window(Transform3D(Basis(Vector3.UP, 0.0), r + Vector3(0.0, 1.9, 0.62)), Vector2(0.45, 0.45), gold, GentleUtil.gw("sky"))
	# A crescent bench (front right).
	var b: Vector3 = Vector3(7.3, 0.3, 7.2)
	var cres: PackedVector2Array = PackedVector2Array()
	for k2: int in 9:
		var t: float = -PI * 0.5 + PI * float(k2) / 8.0
		cres.append(Vector2(cos(t) * 1.7, sin(t) * 1.7))
	for k3: int in range(8, -1, -1):
		var t2: float = -PI * 0.5 + PI * float(k3) / 8.0
		cres.append(Vector2(cos(t2) * 1.25 + 0.15, sin(t2) * 1.25))
	kit.extrude(cres, 0.35, 0.55, GentleUtil.gl("violet"), Transform3D(Basis(Vector3.UP, -PI * 0.75), b), true)
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(b + Basis(Vector3.UP, -PI * 0.75) * Vector3(0.0, 0.0, sx * 1.4), b + Basis(Vector3.UP, -PI * 0.75) * Vector3(0.0, 0.35, sx * 1.4), 0.07, 0.07, 4, gold, false, true)
	# A lamp topped with a crescent and a star (back left, by the dome).
	var lamp_top: Vector3 = GentleUtil.lamp(kit, Vector3(-4.6, 0.3, -8.2), 3.4, gold, GentleUtil.gw("yellow"))
	lights.append(lamp_top)
	lights.append(Vector3(7.3, 4.0, -7.3))


# The telescope dome (back left corner): a white dome with a slit, a telescope that swings.
static func _telescope(kit: MeshKit) -> void:
	var white: Color = GentleUtil.gl("white")
	var gold: Color = GentleUtil.mt("gold")
	kit.cylinder(Vector3(0.0, -2.0, 0.0), Vector3(0.0, 0.0, 0.0), 1.5, 1.6, 10, GentleUtil.gl("royal"), true, true)
	GentleUtil.dome(kit, Vector3(0.0, 0.0, 0.0), 1.6, 1.4, 10, 4, white, PackedColorArray([white, GentleUtil.gl("silver")]))
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, -0.85)), Vector3(0.33, 0.8, 0.2), GentleUtil.gl("navy"), 0.0)
	kit.cylinder(Vector3(0.0, 0.95, -0.7), Vector3(0.0, 1.5, -1.55), 0.17, 0.12, 6, gold, true, true)
	kit.sphere(Vector3(0.0, 1.55, -1.6), 0.14, GentleUtil.gw("sky"), 5, 3, true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), 1.58, 0.07, 10, 4, gold)


# The sky floor: a comet trail across the ground, craters at the rim and a sprinkle of stars.
static func _sky_floor(kit: MeshKit) -> void:
	var violet: Color = GentleUtil.gw("violet")
	var navy: Color = GentleUtil.gl("navy")
	# The trail: discs that shrink along a curve toward a bright head near the gate side.
	for i: int in 13:
		var t: float = float(i) / 12.0
		var a: float = lerpf(PI * 1.1, PI * 0.35, t)
		var r: float = lerpf(8.2, 5.8, t)
		var rad: float = lerpf(0.12, 0.62, t)
		var c: Vector3 = Vector3(cos(a) * r, 0.33, sin(a) * r)
		kit.cylinder(c, c + Vector3(0.0, 0.02, 0.0), rad, rad, 8, violet if i % 3 != 0 else GentleUtil.gw("sky"), true, false)
	var head: Vector3 = Vector3(cos(PI * 0.35) * 5.8, 0.35, sin(PI * 0.35) * 5.8)
	kit.star(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), head), 0.75, 0.04, GentleUtil.gw("yellow"), 5, 0.45)
	# Craters: a raised pale lip round a dark dish, never in front of the gate.
	var lip: Color = GentleUtil.tone(GentleUtil.gl("royal"), 0.25)
	for k: int in 7:
		var ca: float = PI * 0.5 + 0.9 + (TAU - 1.8) * float(k) / 6.0
		var cp: Vector3 = Vector3(cos(ca) * 8.7, 0.3, sin(ca) * 8.7)
		var cr: float = 0.55 + 0.2 * float(k % 3)
		kit.torus(Transform3D(Basis.IDENTITY, cp + Vector3(0.0, 0.05, 0.0)), cr, 0.1, lip, 10, 3)
		kit.cylinder(cp + Vector3(0.0, 0.31 - 0.3, 0.0), cp + Vector3(0.0, 0.015, 0.0), cr - 0.05, cr - 0.05, 10, GentleUtil.tone(navy, -0.35), true, false)
	# Stars in the sky floor.
	for j: int in 20:
		var sa: float = TAU * fposmod(float(j) * 0.618, 1.0)
		var sr: float = 1.8 + 7.4 * fposmod(float(j) * 0.382 + 0.1, 1.0)
		if absf(angle_difference(sa, PI * 0.5)) < 0.3 and sr > 7.0:
			continue
		U.dot(kit, Vector3(cos(sa) * sr, 0.33, sin(sa) * sr), 0.07, GentleUtil.gw("white") if j % 2 == 0 else GentleUtil.gw("yellow"))
