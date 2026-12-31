# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Beetle Bowl, 5 by 5 tiles. Five shiny beetles hang from the crown of a giant
## toadstool and race round the steep inside wall of a wooden bowl, rising up
## the wall as they go. The bowl's rim is a garland of leaves, berries and
## fireflies. Palette: leaf green, bowl brown, toadstool red, and a beetle each
## in red, blue, orange, violet and mint.
## Seats: 5 beetles with 4 riders (two rows of two). Parts: 0 the crown, 1 to 5
## the beetle arms (they swing up the wall), 6 the pinwheel on the cap, 7 the
## butterflies that circle the garland.

const U: GDScript = preload("res://src/models/rides/new_util_d.gd")
const FLOOR_Y: float = 0.8
const FLOOR_R: float = 3.2
const RIM_R: float = 9.0
const RIM_Y: float = 4.6
const WALL_POW: float = 1.7
const PIVOT_Y: float = 7.2
const BEETLE_R: float = 6.1
const BEETLE_Y: float = 3.7
const ARM_SWING: float = 0.13
const BEETLES: int = 5


## Height of the inside of the bowl at radius r.
static func wall_y(r: float) -> float:
	if r <= FLOOR_R:
		return FLOOR_Y
	var t: float = clampf((r - FLOOR_R) / (RIM_R - FLOOR_R), 0.0, 1.0)
	return FLOOR_Y + (RIM_Y - FLOOR_Y) * pow(t, WALL_POW)


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var base: MeshKit = MeshKit.new()
	_ground(base)
	_bowl(base)
	_garland(base)
	_mushroom(base)
	_entrance(base, result)
	_corners(base)
	# The crown that turns, with the arms hanging from it.
	var crown: MeshKit = MeshKit.new()
	_crown(crown)
	var crown_i: int = ContentUtil.add_part(result, crown, Transform3D(Basis.IDENTITY, Vector3(0.0, PIVOT_Y, 0.0)), -1, "spin", Vector3.UP, 0.75, 0.0, 0.0)
	var looks: Array[Array] = [["red", "navy"], ["royal", "yellow"], ["orange", "navy"], ["violet", "pink"], ["teal", "yellow"]]
	for i: int in BEETLES:
		var a: float = TAU * float(i) / float(BEETLES)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var look: Array = looks[i]
		var arm: MeshKit = MeshKit.new()
		var seats: Array[Transform3D] = _beetle_arm(arm, GentleUtil.gl(str(look[0])), GentleUtil.gl(str(look[1])))
		var frame: Basis = Basis(Vector3.UP, atan2(out.x, out.z))
		var part: int = ContentUtil.add_part(result, arm, Transform3D(frame, Vector3.ZERO), crown_i, "tilt", Vector3.RIGHT, 0.25, -ARM_SWING, 0.25 * float(i))
		for s: Transform3D in seats:
			ContentUtil.add_seat(result, part, s)
	# A pinwheel on the cap and butterflies over the garland.
	var pin: MeshKit = MeshKit.new()
	_pinwheel(pin)
	ContentUtil.add_part(result, pin, Transform3D(Basis.IDENTITY, Vector3(0.0, PIVOT_Y + 0.7, 0.0)), -1, "spin", Vector3.UP, -2.2, 0.0, 0.0)
	var fly: MeshKit = MeshKit.new()
	_butterflies(fly)
	ContentUtil.add_part(result, fly, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), -1, "spin", Vector3.UP, -0.2, 0.0, 0.0)
	for idle_i: int in range(6, result.parts.size()):
		ContentUtil.set_idle(result, idle_i, 0.8)
	result.lights = [Vector3(0.0, PIVOT_Y + 1.3, 0.0), Vector3(0.0, 5.0, 0.0), Vector3(6.0, 6.0, 6.0), Vector3(-6.0, 6.0, -6.0)]
	return ContentUtil.finish(result, base)


# Grass, stepping stones and a ring of small flowers.
static func _ground(kit: MeshKit) -> void:
	var grass: Color = GentleUtil.gl("grass")
	var grass2: Color = GentleUtil.gl("grass2")
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(10.1, 0.0), Vector2(10.1, 0.18), Vector2(9.9, 0.24), Vector2(0.0, 0.24)]), 28, grass, false, 0.0, PackedColorArray([grass, grass2]))
	for i: int in 9:
		var z: float = 9.9 - float(i) * 0.0
		var x: float = -1.2 + 0.3 * float(i % 3)
		GentleUtil.bx(kit, Transform3D(Basis(Vector3.UP, 0.3 * float(i)), Vector3(x + float(i % 2) * 1.0, 0.26, 9.0 - float(i) * 0.0 + float(i) * 0.1)), Vector3(0.3, 0.02, 0.22), GentleUtil.gl("stone"))
	var petals: Array[String] = ["pink", "yellow", "white", "coral"]
	for i2: int in 22:
		var a: float = TAU * (float(i2) + 0.3) / 22.0
		var r: float = 9.75
		if absf(a - PI * 0.5) < 0.3:
			continue
		var p: Vector3 = Vector3(cos(a) * r, 0.26, sin(a) * r)
		kit.cylinder(p, p + Vector3(0.0, 0.5, 0.0), 0.025, 0.025, 3, GentleUtil.gl("leaf"), false, true)
		kit.sphere(p + Vector3(0.0, 0.55, 0.0), 0.13, GentleUtil.gl(petals[i2 % 4]), 5, 3, true, Vector3(1.0, 0.7, 1.0))
		U.dot(kit, p + Vector3(0.0, 0.62, 0.0), 0.05, GentleUtil.gw("yellow"))


# The wooden bowl: staves outside, a curved wall inside, iron hoops.
static func _bowl(kit: MeshKit) -> void:
	var wood: Color = GentleUtil.gl("wood")
	var wood2: Color = GentleUtil.tone(wood, 0.16)
	var staves: PackedColorArray = PackedColorArray([wood, wood2, GentleUtil.tone(wood, -0.1)])
	# Outside, from the foot up to the rim.
	var out: PackedVector2Array = PackedVector2Array([Vector2(7.6, 0.24), Vector2(8.7, 1.4), Vector2(9.35, 3.0), Vector2(9.55, RIM_Y)])
	kit.lathe(Transform3D.IDENTITY, out, 24, wood, true, 0.0, staves)
	# Inside, the wall as a curve.
	var prof: PackedVector2Array = PackedVector2Array()
	prof.append(Vector2(RIM_R + 0.55, RIM_Y))
	for k: int in 11:
		var t: float = 1.0 - float(k) / 10.0
		var r: float = FLOOR_R + (RIM_R - FLOOR_R) * t
		prof.append(Vector2(r, wall_y(r)))
	prof.append(Vector2(0.0, FLOOR_Y))
	var inner: PackedColorArray = PackedColorArray([GentleUtil.tone(wood, 0.28), GentleUtil.tone(wood, 0.1)])
	# The lathe wants its profile from low to high, so run it reversed.
	var rev: PackedVector2Array = PackedVector2Array()
	for i: int in range(prof.size() - 1, -1, -1):
		rev.append(prof[i])
	kit.lathe(Transform3D.IDENTITY, rev, 24, GentleUtil.tone(wood, 0.2), true, 0.0, inner)
	# Hoops: brass bands on the outside and a gold lip on the rim.
	for h: Vector3 in [Vector3(8.0, 0.8, 0.1), Vector3(9.05, 2.1, 0.1), Vector3(9.5, 3.6, 0.1)]:
		GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, h.y, 0.0)), h.x + 0.12, h.z, 24, 4, GentleUtil.mt("gold"))
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, RIM_Y, 0.0)), RIM_R + 0.3, 0.2, 24, 5, GentleUtil.gl("wood_dark"))
	# Stripes on the floor: a rosette.
	GentleUtil.flat_ring(kit, FLOOR_Y + 0.02, 1.2, 2.6, 24, GentleUtil.gl("yellow"), PackedColorArray([GentleUtil.gl("yellow"), GentleUtil.gl("orange")]))
	GentleUtil.flat_ring(kit, FLOOR_Y + 0.03, 2.6, 3.1, 24, GentleUtil.gl("teal"))
	kit.paint_color(1, wood)


# The garland of leaves, berries and fireflies round the rim.
static func _garland(kit: MeshKit) -> void:
	var s0: int = kit.size()
	var leaf: Color = GentleUtil.gl("leaf")
	var leaf2: Color = GentleUtil.gl("leaf2")
	var rr: float = RIM_R + 0.3
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, RIM_Y + 0.28, 0.0)), rr, 0.26, 24, 5, GentleUtil.gl("emerald"))
	for i: int in 40:
		var a: float = TAU * float(i) / 40.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var c: Color = leaf if i % 2 == 0 else leaf2
		var tilt: float = 0.5 if i % 2 == 0 else -0.5
		var yaw: Basis = Basis(Vector3.UP, -a)
		var rot: Basis = yaw * Basis(Vector3.BACK, tilt)
		var p: Vector3 = out * (rr + (0.15 if i % 2 == 0 else -0.15)) + Vector3(0.0, RIM_Y + 0.5 + 0.06 * float(i % 3), 0.0)
		kit.sphere(p, 1.0, c, 4, 2, true, Vector3(0.1, 0.45, 0.45), Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, tilt))
		var tip: Vector3 = p + Vector3(-out.z, 0.0, out.x) * 0.0
		if i % 5 == 0:
			kit.sphere(tip + Vector3(0.0, 0.3, 0.0), 0.2, GentleUtil.gl("red"), 5, 3, true)
		elif i % 5 == 2:
			kit.sphere(tip + Vector3(0.0, 0.3, 0.0), 0.2, GentleUtil.gl("blossom"), 5, 3, true)
		elif i % 5 == 4:
			U.dot(kit, tip + Vector3(0.0, 0.35, 0.0), 0.09, GentleUtil.gw("yellow"))
	kit.paint_from(s0, 2, leaf)


# The toadstool: a cream stem with a red cap and white spots, a lamp ring under it.
static func _mushroom(kit: MeshKit) -> void:
	var cream: Color = GentleUtil.gl("warm")
	var red: Color = GentleUtil.gl("red")
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y, 0.0)), PackedVector2Array([Vector2(1.6, 0.0), Vector2(1.1, 0.5), Vector2(0.9, 1.6), Vector2(0.8, 3.0), Vector2(1.05, 3.8), Vector2(0.0, 3.8)]), 12, cream, true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + 3.0, 0.0)), 0.95, 0.12, 12, 4, GentleUtil.gl("pink"))
	var s0: int = kit.size()
	GentleUtil.dome(kit, Vector3(0.0, FLOOR_Y + 3.6, 0.0), 2.6, 1.4, 14, 5, red)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + 3.6, 0.0)), PackedVector2Array([Vector2(2.6, 0.0), Vector2(0.0, -0.2)]), 14, GentleUtil.gl("pink"), false)
	for i: int in 9:
		var a: float = TAU * float(i) / 9.0 + 0.2
		var el: float = 0.5 + 0.28 * float(i % 3)
		var d: Vector3 = Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
		var pos: Vector3 = Vector3(0.0, FLOOR_Y + 3.6, 0.0) + Vector3(d.x * 2.55, d.y * 1.35, d.z * 2.55)
		kit.sphere(pos, 1.0, GentleUtil.gl("white"), 5, 3, true, Vector3(0.3, 0.12, 0.3), Basis(Vector3.UP, -a) * Basis(Vector3.BACK, el - PI * 0.5))
	kit.paint_from(s0, 3, red)
	# The shaft up to the crown.
	kit.cylinder(Vector3(0.0, FLOOR_Y + 4.8, 0.0), Vector3(0.0, PIVOT_Y - 0.4, 0.0), 0.3, 0.26, 7, GentleUtil.mt("gold"), false, true)
	for i2: int in 12:
		var a2: float = TAU * float(i2) / 12.0
		U.dot(kit, Vector3(cos(a2) * 2.62, FLOOR_Y + 3.55, sin(a2) * 2.62), 0.09, GentleUtil.gw("yellow") if i2 % 2 == 0 else GentleUtil.gw("pink"))


# The crown on the shaft: a hub with five hinges, a ring of bulbs and little tassels.
static func _crown(kit: MeshKit) -> void:
	var gold: Color = GentleUtil.mt("gold")
	var red: Color = GentleUtil.gl("red")
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.4, 0.0)), PackedVector2Array([Vector2(0.4, 0.0), Vector2(1.3, 0.2), Vector2(1.4, 0.6), Vector2(1.1, 0.95), Vector2(0.5, 1.0)]), 10, gold, true)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), 1.38, 0.1, 10, 4, red)
	for i: int in BEETLES:
		var a: float = TAU * float(i) / float(BEETLES)
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		kit.sphere(out * 1.4 + Vector3(0.0, 0.1, 0.0), 0.28, GentleUtil.gl("yellow"), 6, 4, true)
		U.dot(kit, out * 1.1 + Vector3(0.0, 0.62, 0.0), 0.1, GentleUtil.gw("yellow"))
	for i2: int in 10:
		var a2: float = TAU * float(i2) / 10.0 + 0.3
		U.dot(kit, Vector3(cos(a2) * 1.25, 0.8, sin(a2) * 1.25), 0.08, GentleUtil.gw("white") if i2 % 2 == 0 else GentleUtil.gw("pink"))


# A beetle arm in the frame of the crown's hinge: +Z outward, +Y up, +X along the way it runs.
# Returns the seats.
static func _beetle_arm(kit: MeshKit, shell: Color, dots: Color) -> Array[Transform3D]:
	var gold: Color = GentleUtil.mt("gold")
	var tilt: float = -atan2(wall_y(BEETLE_R + 0.2) - wall_y(BEETLE_R - 0.2), 0.4)
	var rot: Basis = Basis(Vector3.RIGHT, tilt)
	var at: Vector3 = Vector3(0.0, BEETLE_Y - PIVOT_Y, BEETLE_R)
	# The arm: two tubes meeting at a clevis on the beetle's back.
	var hinge: Vector3 = Vector3(0.0, 0.0, 1.2)
	var join: Vector3 = at + rot * Vector3(0.0, 0.5, -0.35)
	for sx: float in [-0.25, 0.25]:
		kit.cylinder(Vector3(sx, 0.0, 1.0), join + Vector3(sx * 0.4, 0.0, 0.0), 0.09, 0.07, 5, gold, false, true)
	kit.cylinder(Vector3(-0.25, 0.0, 1.0), Vector3(0.25, 0.0, 1.0), 0.14, 0.14, 6, GentleUtil.gl("yellow"), true, true)
	GentleUtil.rod(kit, join, at + rot * Vector3(0.0, 0.1, -0.35), 0.1, gold, 5)
	var start: int = kit.size()
	_beetle(kit, rot, at, shell, dots)
	kit.transform_from(start, Transform3D(Basis.from_scale(Vector3.ONE * 1.25), at * -0.25))
	kit.paint_from(start, 0, shell)
	var out: Array[Transform3D] = []
	var look: Basis = rot * Basis(Vector3.UP, -PI * 0.5)
	for sx2: float in [-0.26, 0.26]:
		for sz: float in [0.3, -0.75]:
			out.append(Transform3D(look, at + rot * Vector3(sz, 0.5, sx2) * 1.25))
	return out


# The beetle, in its own frame: forward +X, up +Y, tub 1.85 long.
static func _beetle(kit: MeshKit, rot: Basis, at: Vector3, shell: Color, dots: Color) -> void:
	var xf: Transform3D = Transform3D(rot, at)
	var navy: Color = GentleUtil.gl("navy")
	var gold: Color = GentleUtil.mt("gold")
	var dark: Color = GentleUtil.tone(shell, -0.35)
	# Tub and shell halves.
	kit.sphere(xf * Vector3(0.0, -0.2, 0.0), 1.0, GentleUtil.tone(shell, -0.15), 8, 5, true, Vector3(1.9, 0.62, 1.15), rot)
	for sz: float in [-1.0, 1.0]:
		var wing: Transform3D = xf * Transform3D(Basis(Vector3.RIGHT, -sz * 0.45), Vector3(-0.3, 0.6, sz * 1.1))
		kit.sphere(wing.origin, 1.0, shell, 7, 4, true, Vector3(1.35, 0.34, 0.5), rot * Basis(Vector3.RIGHT, -sz * 0.45))
		for k: int in 3:
			var dx: float = -0.9 + 0.7 * float(k)
			var dp: Vector3 = wing * Vector3(dx, 0.3, 0.0)
			kit.sphere(dp, 1.0, dots, 4, 2, true, Vector3(0.22, 0.07, 0.2), rot * Basis(Vector3.RIGHT, -sz * 0.45))
		# A gold line along each wing case.
		kit.cylinder(wing * Vector3(-1.2, 0.33, 0.0), wing * Vector3(0.9, 0.34, 0.0), 0.035, 0.035, 4, gold, false, true)
	# Benches, a cockpit floor and a back bar.
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(-0.2, 0.34, 0.0)), Vector3(1.3, 0.03, 0.78), navy, 0.0)
	for bx: float in [0.3, -0.75]:
		kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(bx, 0.42, 0.0)), Vector3(0.28, 0.07, 0.75), GentleUtil.gl("yellow"), 0.0)
	kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(-1.25, 0.8, 0.0)), Vector3(0.08, 0.34, 0.75), shell, 0.0)
	GentleUtil.rod(kit, xf * Vector3(0.62, 0.55, -0.62), xf * Vector3(0.62, 0.55, 0.62), 0.04, gold, 4)
	for sz2: float in [-0.62, 0.62]:
		GentleUtil.rod(kit, xf * Vector3(0.62, 0.34, sz2), xf * Vector3(0.62, 0.55, sz2), 0.04, gold, 4)
	# Thorax, head, eyes, mandibles and feelers.
	kit.sphere(xf * Vector3(1.45, 0.15, 0.0), 1.0, dark, 7, 4, true, Vector3(0.62, 0.55, 0.85), rot)
	kit.sphere(xf * Vector3(2.15, 0.1, 0.0), 1.0, shell, 7, 4, true, Vector3(0.55, 0.5, 0.65), rot)
	for sz3: float in [-1.0, 1.0]:
		kit.sphere(xf * Vector3(2.45, 0.38, sz3 * 0.38), 1.0, GentleUtil.gw("yellow"), 5, 3, true, Vector3(0.26, 0.26, 0.26), rot)
		kit.sphere(xf * Vector3(2.66, 0.4, sz3 * 0.38), 1.0, GentleUtil.gw("orange"), 4, 2, true, Vector3(0.12, 0.12, 0.12), rot)
		kit.cylinder(xf * Vector3(2.5, -0.1, sz3 * 0.28), xf * Vector3(2.9, -0.15, sz3 * 0.12), 0.07, 0.015, 4, gold, false, true)
		kit.cylinder(xf * Vector3(2.2, 0.55, sz3 * 0.2), xf * Vector3(2.9, 1.0, sz3 * 0.5), 0.035, 0.03, 4, navy, false, true)
		kit.sphere(xf * Vector3(2.92, 1.02, sz3 * 0.5), 0.1, GentleUtil.gw("yellow"), 4, 2, true)
		# Three legs on each side, reaching for the wall.
		for lx: float in [-0.8, 0.3, 1.3]:
			var j0: Vector3 = Vector3(lx, -0.3, sz3 * 0.9)
			var j1: Vector3 = Vector3(lx + 0.15, -0.55, sz3 * 1.5)
			var j2: Vector3 = Vector3(lx + 0.45, -1.0, sz3 * 1.35)
			kit.cylinder(xf * j0, xf * j1, 0.07, 0.05, 4, dark, false, true)
			kit.cylinder(xf * j1, xf * j2, 0.05, 0.04, 4, gold, false, true)


# The pinwheel on the shaft: four colored vanes.
static func _pinwheel(kit: MeshKit) -> void:
	var cols: Array[Color] = [GentleUtil.gl("yellow"), GentleUtil.gl("coral"), GentleUtil.gl("sky"), GentleUtil.gl("mint")]
	kit.sphere(Vector3(0.0, 0.0, 0.0), 0.16, GentleUtil.mt("gold"), 6, 4, true)
	for i: int in 4:
		var a: float = PI * 0.5 * float(i)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-d.z, 0.0, d.x)
		var p0: Vector3 = d * 0.1
		var p1: Vector3 = d * 0.95
		var p2: Vector3 = d * 0.95 + side * 0.5 + Vector3(0.0, 0.25, 0.0)
		kit.tri_flat(p0, p1, p2, cols[i], Vector3.UP)
		kit.tri_flat(p0, p1, p2, cols[i], Vector3.DOWN)
	kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.9, 0.0), 0.04, 0.0, 4, GentleUtil.mt("gold"), false, true)
	U.dot(kit, Vector3(0.0, 0.95, 0.0), 0.12, GentleUtil.gw("yellow"))


# Butterflies that circle above the garland.
static func _butterflies(kit: MeshKit) -> void:
	var wings: Array[Color] = [GentleUtil.gl("yellow"), GentleUtil.gl("pink"), GentleUtil.gl("sky"), GentleUtil.gl("orange"), GentleUtil.gl("violet"), GentleUtil.gl("mint")]
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0 + 0.4
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-d.z, 0.0, d.x)
		var c: Vector3 = d * (RIM_R + 0.6) + Vector3(0.0, RIM_Y + 1.6 + 0.4 * float(i % 3), 0.0)
		for sd: float in [-1.0, 1.0]:
			var p0: Vector3 = c
			var p1: Vector3 = c + side * sd * 0.45 + Vector3(0.0, 0.3, 0.0) + d * 0.18
			var p2: Vector3 = c + side * sd * 0.45 + Vector3(0.0, 0.0, 0.0) - d * 0.22 - Vector3(0.0, 0.1, 0.0)
			kit.tri_flat(p0, p1, p2, wings[i], Vector3.UP)
			kit.tri_flat(p0, p1, p2, wings[i], Vector3.DOWN)
		kit.cylinder(c - d * 0.2, c + d * 0.2, 0.04, 0.04, 4, GentleUtil.gl("navy"), false, true)


# Stairs up to a landing, an acorn ticket booth and a leaf umbrella at the front.
static func _entrance(kit: MeshKit, _result: ModelResult) -> void:
	var wood: Color = GentleUtil.gl("wood")
	var gold: Color = GentleUtil.mt("gold")
	# A wide landing and stairs at the front (+Z), against the bowl.
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 8.65)), Vector3(2.2, 0.9, 0.75), wood)
	kit.stairs(Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, 10.2)), 3.0, 1.8, 1.5, 6, GentleUtil.gl("yellow"), GentleUtil.gl("orange"))
	for sx: float in [-1.6, 1.6]:
		GentleUtil.railing(kit, Vector3(sx, 0.0, 10.2), Vector3(sx, 1.8, 8.7), 0.8, gold, GentleUtil.gl("leaf"))
	# Two posts and a big leaf umbrella above the landing.
	for sx2: float in [-1.9, 1.9]:
		kit.cylinder(Vector3(sx2, 1.8, 8.65), Vector3(sx2, 5.0, 8.65), 0.1, 0.08, 5, gold, false, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.8, 8.65)), PackedVector2Array([Vector2(2.3, -0.3), Vector2(1.9, 0.15), Vector2(1.0, 0.4), Vector2(0.0, 0.55)]), 8, GentleUtil.gl("leaf2"), true, 0.0, PackedColorArray([GentleUtil.gl("leaf2"), GentleUtil.gl("leaf")]))
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0 + 0.2
		U.dot(kit, Vector3(cos(a) * 2.25, 4.5, 8.65 + sin(a) * 2.25), 0.08, GentleUtil.gw("yellow"))
	# The acorn booth.
	var bp: Vector3 = Vector3(-4.4, 0.0, 9.3)
	kit.sphere(bp + Vector3(0.0, 0.9, 0.0), 1.0, GentleUtil.gl("orange"), 8, 5, true, Vector3(0.85, 0.95, 0.85))
	kit.dome(bp + Vector3(0.0, 1.5, 0.0), 1.0, GentleUtil.gl("wood_dark"), 8, 4, 0.7)
	kit.cylinder(bp + Vector3(0.0, 2.1, 0.0), bp + Vector3(0.0, 2.45, 0.0), 0.07, 0.05, 4, GentleUtil.gl("wood_dark"), false, true)
	kit.window(Transform3D(Basis(Vector3.UP, 0.3), bp + Vector3(0.28, 0.95, 0.78)), Vector2(0.55, 0.4), GentleUtil.gl("wood_dark"), GentleUtil.gw("yellow"))
	GentleUtil.bx(kit, Transform3D(Basis(Vector3.UP, 0.3), bp + Vector3(0.28, 0.72, 0.9)), Vector3(0.38, 0.03, 0.1), GentleUtil.gl("wood_dark"))
	U.dot(kit, bp + Vector3(0.0, 2.55, 0.0), 0.1, GentleUtil.gw("yellow"))
	# A lamp flower on each side of the stairs.
	for sx3: float in [-2.9, 2.9]:
		var top: Vector3 = GentleUtil.lamp(kit, Vector3(sx3, 0.2, 9.9), 1.8, GentleUtil.gl("leaf"), GentleUtil.gw("yellow"))
		kit.sphere(top - Vector3(0.0, 0.15, 0.0), 0.38, GentleUtil.gl("blossom"), 6, 3, true, Vector3(1.0, 0.35, 1.0))
		kit.sphere(top, 0.17, GentleUtil.gw("yellow"), 5, 3, true)


# Toadstools, ferns and a ladybird in the four corners.
static func _corners(kit: MeshKit) -> void:
	var caps: Array[String] = ["red", "orange", "violet", "magenta", "coral", "sky"]
	var spots: Array[Vector3] = [Vector3(-8.0, 0.0, -8.0), Vector3(8.0, 0.0, -8.0), Vector3(-8.2, 0.0, 7.4), Vector3(8.2, 0.0, 7.6)]
	for k: int in spots.size():
		for j: int in 3:
			var p: Vector3 = spots[k] + Vector3(float(j) * 0.85 - 0.8, 0.0, float((j + k) % 2) * 0.9 - 0.4)
			var h: float = 1.5 - 0.4 * float(j % 2) - (0.0 if j != 1 else -0.5)
			var cap: Color = GentleUtil.gl(caps[(k * 3 + j) % caps.size()])
			kit.cylinder(p + Vector3(0.0, 0.24, 0.0), p + Vector3(0.0, 0.24 + h, 0.0), 0.2, 0.15, 6, GentleUtil.gl("warm"), true, true)
			GentleUtil.dome(kit, p + Vector3(0.0, 0.24 + h - 0.05, 0.0), 0.7 - 0.1 * float(j % 2), 0.45, 8, 3, cap)
			kit.sphere(p + Vector3(0.2, 0.24 + h + 0.38, 0.1), 1.0, GentleUtil.gl("white"), 4, 2, true, Vector3(0.15, 0.06, 0.15))
			kit.sphere(p + Vector3(-0.2, 0.24 + h + 0.3, -0.15), 1.0, GentleUtil.gl("white"), 4, 2, true, Vector3(0.12, 0.05, 0.12))
		# Ferns: three curved leaves.
		for f: int in 3:
			var fa: float = TAU * float(f) / 3.0 + float(k)
			var base: Vector3 = spots[k] + Vector3(0.0, 0.24, 1.3 if k < 2 else -1.3)
			kit.cylinder(base, base + Vector3(cos(fa) * 0.6, 1.1, sin(fa) * 0.6), 0.06, 0.01, 4, GentleUtil.gl("leaf"), false, true)
	# A big ladybird on the back right.
	var lb: Vector3 = Vector3(5.2, 0.24, -8.4)
	kit.sphere(lb + Vector3(0.0, 0.5, 0.0), 1.0, GentleUtil.gl("red"), 7, 4, true, Vector3(0.7, 0.5, 0.6))
	kit.sphere(lb + Vector3(0.0, 0.55, -0.75), 1.0, GentleUtil.gl("navy"), 5, 3, true, Vector3(0.28, 0.25, 0.28))
	for dp: Vector3 in [Vector3(0.2, 0.95, 0.15), Vector3(-0.25, 0.9, -0.1), Vector3(0.0, 0.85, 0.35)]:
		kit.sphere(lb + dp, 1.0, GentleUtil.gl("navy"), 4, 2, true, Vector3(0.13, 0.05, 0.13))
