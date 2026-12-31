# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Spiral slide, 2 by 2 tiles, walk through. Magenta, sky and sun yellow with
## white and gold. A banded tower with two slides twisting round it like a
## double helix, a round lookout deck, a striped cone roof and a star flag.
## No seats.

const DECK_Y: float = 8.6
const SLIDE_R: float = 2.4


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_base(kit)
	_tower(kit)
	_slide(kit, 0.0, GentleUtil.gl("magenta"))
	_slide(kit, PI, GentleUtil.gl("sky"))
	_top(kit)
	_beds(kit)
	# The star on top turns, and the flag flutters, while the ride waits.
	var sk: MeshKit = MeshKit.new()
	GentleUtil.star(sk, Vector3(0.0, 0.0, -0.04), Vector3(0.0, 0.0, 1.0), 0.6, 0.08, GentleUtil.gw("yellow"))
	GentleUtil.star(sk, Vector3(-0.04, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 0.6, 0.08, GentleUtil.gw("yellow"))
	var si: int = ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y + 6.4, 0.0)), -1, "spin", Vector3.UP, 0.3, 1.0, 0.0)
	ContentUtil.set_idle(result, si, 1.0)
	var fk: MeshKit = MeshKit.new()
	GentleUtil.pennant(fk, Vector3.ZERO, Vector3(1.0, 0.0, 0.0), 1.3, 0.5, GentleUtil.c("magenta"))
	var fi: int = ContentUtil.add_part(result, fk, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y + 6.6, 0.0)), -1, "swing", Vector3.UP, 0.4, 0.3, 0.0)
	ContentUtil.set_idle(result, fi, 1.0)
	result.lights = [Vector3(0.0, 12.3, 0.0), Vector3(0.0, 1.8, 1.9), Vector3(-2.6, 2.4, 2.6), Vector3(2.6, 2.4, 2.6), Vector3(0.0, 5.0, 0.0), Vector3(0.0, 2.0, -2.8)]
	return ContentUtil.finish(result, kit)


static func _base(kit: MeshKit) -> void:
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("magenta"), GentleUtil.gl("warm")])
	GentleUtil.round_base(kit, 3.55, 20, stripes, GentleUtil.gl("warm"), GentleUtil.mt("gold"))
	# The door with a little porch.
	GentleUtil.flat_shape(kit, _arch(1.3, 2.3), Vector3(0.0, 0.36, 0.98), Vector3(0.0, 0.0, 1.0), 0.14, GentleUtil.gl("navy"))
	GentleUtil.flat_shape(kit, _arch(1.7, 2.6), Vector3(0.0, 0.36, 0.94), Vector3(0.0, 0.0, 1.0), 0.1, GentleUtil.gl("yellow"))
	GentleUtil.stairs(kit, Transform3D.IDENTITY, 3.1, 0.9, 2, 0.1, 0.35, GentleUtil.gl("sky"), GentleUtil.mt("gold"))
	var tops: Array[Vector3] = []
	for sx: float in [-1.5, 1.5]:
		tops.append(GentleUtil.lamp(kit, Vector3(sx, 0.36, 2.7), 1.6, GentleUtil.mt("gold"), GentleUtil.gw("yellow")))
	GentleUtil.bunting(kit, tops[0] + Vector3(0.0, -0.1, 0.0), tops[1] + Vector3(0.0, -0.1, 0.0), 6, 0.3, 0.25, [GentleUtil.c("magenta"), GentleUtil.c("sky"), GentleUtil.c("yellow"), GentleUtil.c("white")])
	# Flower tubs.
	for p: Vector3 in [Vector3(-3.0, 0.0, 1.0), Vector3(3.0, 0.0, 1.0), Vector3(-2.7, 0.0, -2.4)]:
		kit.cylinder(p + Vector3(0.0, 0.36, 0.0), p + Vector3(0.0, 0.9, 0.0), 0.4, 0.34, 8, GentleUtil.gl("coral"), true, false)
		for k: int in 5:
			var a: float = TAU * float(k) / 5.0
			kit.sphere(p + Vector3(cos(a) * 0.22, 1.0, sin(a) * 0.22), 0.16, GentleUtil.c("pink" if k % 2 == 0 else "yellow"), 5, 3, true)
		kit.sphere(p + Vector3(0.0, 0.95, 0.0), 0.3, GentleUtil.c("leaf2"), 6, 4, true)


static func _arch(w: float, h: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([Vector2(-w * 0.5, 0.0), Vector2(w * 0.5, 0.0)])
	var cy: float = h - w * 0.5
	for i: int in 7:
		var t: float = PI * float(i) / 6.0
		out.append(Vector2(cos(t) * w * 0.5, cy + sin(t) * w * 0.5))
	return out


# A banded tower, with round windows climbing it.
static func _tower(kit: MeshKit) -> void:
	var bands: Array[String] = ["yellow", "warm", "mint", "warm", "yellow", "warm", "mint"]
	for k: int in 7:
		var y0: float = 0.36 + (DECK_Y - 0.36) * float(k) / 7.0
		var y1: float = 0.36 + (DECK_Y - 0.36) * float(k + 1) / 7.0
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y0, 0.0)), PackedVector2Array([Vector2(1.4, 0.0), Vector2(1.4, y1 - y0)]), 16, GentleUtil.gl(bands[k]), false)
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y1, 0.0)), 1.4, 0.07, 16, 4, GentleUtil.mt("gold"))
	for i: int in 9:
		var a: float = 1.2 + 0.95 * float(i)
		var y: float = 2.4 + 0.65 * float(i)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		kit.cylinder(out * 1.39 + Vector3(0.0, y, 0.0), out * 1.45 + Vector3(0.0, y, 0.0), 0.3, 0.3, 10, GentleUtil.gs("sky"), true, false)


# One slide wrapping the tower, a double helix with the other. phase turns it.
static func _slide(kit: MeshKit, phase: float, col: Color) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	var rights: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	var steps: int = 64
	var runout: int = 8
	for i: int in steps + runout + 1:
		var t: float = float(i) / float(steps)
		var y: float = lerpf(DECK_Y - 0.25, 0.75, minf(t, 1.0))
		if i > steps:
			y = lerpf(0.75, 0.48, float(i - steps) / float(runout))
		var a: float = phase + 2.0 * TAU * t * 0.5 * 2.0 + 0.4
		var r: float = SLIDE_R + (0.0 if i <= steps else 0.3 * float(i - steps) / float(runout))
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		pts.append(out * r + Vector3(0.0, y, 0.0))
		rights.append(out)
		ups.append(Vector3.UP)
	var shape: PackedVector2Array = PackedVector2Array([Vector2(-0.75, 0.0), Vector2(0.75, 0.0), Vector2(0.75, 0.55), Vector2(0.63, 0.55), Vector2(0.63, 0.12), Vector2(-0.63, 0.12), Vector2(-0.63, 0.55), Vector2(-0.75, 0.55)])
	kit.sweep(pts, rights, ups, shape, Vector2(0.0, 0.25), col, false)
	# The slide edges glow, so the spiral shows at night.
	for sd: float in [-1.0, 1.0]:
		var edge: PackedVector2Array = PackedVector2Array([Vector2(sd * 0.72, 0.56), Vector2(sd * 0.78, 0.56), Vector2(sd * 0.78, 0.62), Vector2(sd * 0.72, 0.62)])
		kit.sweep(pts, rights, ups, edge, Vector2(0.0, 0.25), GentleUtil.gw("white" if phase > 1.0 else "yellow"), false)
	# Gold posts holding it up.
	for i2: int in range(6, steps, 16):
		var p: Vector3 = pts[i2]
		GentleUtil.rod(kit, Vector3(p.x, 0.36, p.z), p, 0.06, GentleUtil.mt("gold"), 4)


# The lookout deck, roof, flags and bulbs.
static func _top(kit: MeshKit) -> void:
	GentleUtil.flat_ring(kit, DECK_Y, 0.0, 2.55, 20, GentleUtil.c("warm"), PackedColorArray([GentleUtil.c("warm"), GentleUtil.c("yellow")]))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y - 0.3, 0.0)), PackedVector2Array([Vector2(2.55, 0.0), Vector2(2.55, 0.3)]), 20, GentleUtil.gl("magenta"), false)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y, 0.0)), 2.55, 0.07, 20, 4, GentleUtil.mt("gold"))
	GentleUtil.ring_railing(kit, Vector3(0.0, DECK_Y, 0.0), 2.45, 0.9, 16, 0.2, 0.9, GentleUtil.mt("gold"), GentleUtil.gl("white"))
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0 + 0.3
		GentleUtil.rod(kit, Vector3(cos(a) * 2.3, DECK_Y, sin(a) * 2.3), Vector3(cos(a) * 1.0, DECK_Y + 3.0, sin(a) * 1.0), 0.07, GentleUtil.mt("gold"), 4)
	var roof: PackedColorArray = PackedColorArray([GentleUtil.gl("mint"), GentleUtil.gl("warm")])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y + 2.9, 0.0)), PackedVector2Array([Vector2(2.9, 0.0), Vector2(2.7, 0.12), Vector2(0.2, 2.5)]), 12, GentleUtil.gl("mint"), false, 0.0, roof)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, DECK_Y + 2.9, 0.0)), 2.9, 0.08, 12, 4, GentleUtil.mt("gold"))
	GentleUtil.scallops(kit, DECK_Y + 2.9, 2.9, 12, 0.35, [GentleUtil.gl("magenta"), GentleUtil.gl("warm")], 0.05)
	for i2: int in 12:
		var a2: float = TAU * (float(i2) + 0.5) / 12.0
		GentleUtil.bulb(kit, Vector3(cos(a2) * 2.95, DECK_Y + 2.6, sin(a2) * 2.95), 0.1, GentleUtil.gw("yellow"))
	kit.sphere(Vector3(0.0, DECK_Y + 5.5, 0.0), 0.22, GentleUtil.mt("gold"), 8, 5, true)
	GentleUtil.rod(kit, Vector3(0.0, DECK_Y + 5.5, 0.0), Vector3(0.0, DECK_Y + 6.8, 0.0), 0.05, GentleUtil.mt("gold"), 4)


## Flower beds in a ring round the base, a gap at the door, and a queue rail
## from the door out to the path.
static func _beds(kit: MeshKit) -> void:
	var tones: Array[String] = ["pink", "yellow", "coral", "white"]
	for i: int in 12:
		var a: float = TAU * (float(i) + 0.5) / 12.0
		if sin(a) > 0.75 and absf(cos(a)) < 0.6:
			continue
		var c: Vector3 = Vector3(cos(a) * 3.85, 0.0, sin(a) * 3.85)
		GentleUtil.bx(kit, Transform3D(Basis(Vector3.UP, -a + PI * 0.5), c + Vector3(0.0, 0.3, 0.0)), Vector3(0.7, 0.22, 0.25), GentleUtil.c("wood_dark"))
		for k: int in 3:
			var o: Vector3 = Vector3(-sin(a), 0.0, cos(a)) * (-0.45 + 0.45 * float(k))
			kit.sphere(c + o + Vector3(0.0, 0.62, 0.0), 0.2, GentleUtil.c(tones[(i + k) % 4]), 5, 3, true)
	for sx: float in [-1.0, 1.0]:
		GentleUtil.railing(kit, Vector3(sx * 1.0, 0.36, 3.3), Vector3(sx * 1.0, 0.36, 5.0), 0.8, GentleUtil.mt("gold"), GentleUtil.gl("white"), 0.85, 0.04)
