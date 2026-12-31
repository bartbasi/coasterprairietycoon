# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The entertainer costumes as parts of the crowd figure (DESIGN 12.5, 18.6).
## crowd_view.gd calls add_near(), add_mid() and add_far() while it builds the
## staff mesh. Every vertex carries the figure's own codes (color slot, body
## part, show condition), so the whole figure takes the costume's colors: the
## shader looks the palette up by costume number (look bits 9 to 12 of a staff
## member) and shows only the parts whose condition is COND_FIRST + number.
## Torso, sleeves and legs of the base figure already take the costume colors
## (main, second, skin); the parts here add heads, hats, bodies and props.
##
## Slots used (guest_common.gdshaderinc): 0 main, 1 second (legs), 2 skin
## (hands and faces), 9 tool (accent), 14 hat, and the fixed colors 4 shoe,
## 5 white, 6 eye, 10 pink, 11 gold, 12 wood, 13 metal.

const COND_FIRST: int = 19
const COUNT: int = 9
## Palettes by costume number (same order as costumes.gd IDS):
## main, second, tool, hat, skin.
const MAIN: PackedStringArray = ["#B9794B", "#A9B6CC", "#F4F1EA", "#5A3FB5", "#FFD84A", "#E0314B", "#C0453A", "#FF8FC4", "#D9C48F"]
const SECOND: PackedStringArray = ["#B9794B", "#667592", "#2A3358", "#5A3FB5", "#FF8A1F", "#E0314B", "#4A6FA5", "#F4E4D0", "#8C7448"]
const TOOL: PackedStringArray = ["#F0D2A8", "#FF4FA0", "#D9302F", "#F2B134", "#FF8A1F", "#1FB5A8", "#7A3E1E", "#E0314B", "#C85A3C"]
const HAT: PackedStringArray = ["#B9794B", "#A9B6CC", "#1F2A44", "#5A3FB5", "#FFD84A", "#F2B134", "#B98450", "#FFB6D9", "#E9D7A8"]
const SKIN: PackedStringArray = ["#B9794B", "#667592", "#F2C9A0", "#F2C9A0", "#FFD84A", "#F2C9A0", "#F2C9A0", "#FFD6B8", "#F2C9A0"]

# Slots, parts (the same numbers as crowd_view.gd).
const S_MAIN: int = 0
const S_SECOND: int = 1
const S_SKIN: int = 2
const S_SHOE: int = 4
const S_WHITE: int = 5
const S_EYE: int = 6
const S_ACCENT: int = 7
const S_TOOL: int = 9
const S_PINK: int = 10
const S_GOLD: int = 11
const S_WOOD: int = 12
const S_METAL: int = 13
const S_HAT: int = 14
const P_BODY: int = 0
const P_LEG_L: int = 1
const P_LEG_R: int = 2
const P_ARM_L: int = 3
const P_ARM_R: int = 4
const P_HEAD: int = 5

const HEAD: Vector3 = Vector3(0.0, 1.5, 0.0)
## How far each costume's head sits below HEAD, so it rests on the shoulders
## with no gap (bear, robot, jester, cupcake and explorer; the others meet
## the body through a beard, a bill or a big round head).
const DROP: Array[float] = [0.1, 0.1, 0.0, 0.0, 0.0, 0.12, 0.0, 0.12, 0.12]


static func _down(n: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, -DROP[n], 0.0))


static func _c(slot: int, part: int, n: int) -> Color:
	return Color(float(slot) / 15.0, float(part) / 15.0, float(COND_FIRST + n) / 31.0, 1.0)


static func _s(kit: MeshKit, p: Vector3, r: float, col: Color, scale: Vector3 = Vector3.ONE, sides: int = 7, rings: int = 4, basis: Basis = Basis.IDENTITY) -> void:
	kit.sphere(p, r, col, sides, rings, true, scale, basis)


## A round human face under a hat: skin head and two dark eyes.
static func _face(kit: MeshKit, n: int, detail: int) -> void:
	_s(kit, HEAD, 0.31, _c(S_SKIN, P_HEAD, n), Vector3.ONE, 5 + detail, 3 + detail)
	for sx: float in [-1.0, 1.0]:
		_s(kit, HEAD + Vector3(sx * 0.11, 0.03, 0.27), 0.045, _c(S_EYE, P_HEAD, n), Vector3.ONE, 4, 3)


static func _eyes(kit: MeshKit, n: int, y: float, z: float, spread: float, r: float) -> void:
	for sx: float in [-1.0, 1.0]:
		_s(kit, HEAD + Vector3(sx * spread, y, z), r, _c(S_WHITE, P_HEAD, n), Vector3.ONE, 6, 4)
		_s(kit, HEAD + Vector3(sx * spread, y, z + r * 0.6), r * 0.55, _c(S_EYE, P_HEAD, n), Vector3.ONE, 5, 3)


## The full figure (near zoom).
static func add_near(kit: MeshKit) -> void:
	_bear(kit, 0)
	_robot(kit, 1)
	_pirate(kit, 2)
	_wizard(kit, 3)
	_duck(kit, 4)
	_jester(kit, 5)
	_prospector(kit, 6)
	_cupcake(kit, 7)
	_explorer(kit, 8)


static func _bear(kit: MeshKit, n: int) -> void:
	var start: int = kit.verts.size()
	_s(kit, HEAD, 0.36, _c(S_MAIN, P_HEAD, n), Vector3(1.0, 0.95, 1.0), 9, 6)
	for sx: float in [-1.0, 1.0]:
		_s(kit, HEAD + Vector3(sx * 0.27, 0.27, -0.03), 0.13, _c(S_MAIN, P_HEAD, n), Vector3(1.0, 1.0, 0.7), 6, 4)
		_s(kit, HEAD + Vector3(sx * 0.27, 0.27, 0.02), 0.075, _c(S_PINK, P_HEAD, n), Vector3(1.0, 1.0, 0.6), 5, 3)
	_s(kit, HEAD + Vector3(0.0, -0.1, 0.27), 0.16, _c(S_TOOL, P_HEAD, n), Vector3(1.2, 0.9, 0.9), 7, 4)
	_s(kit, HEAD + Vector3(0.0, -0.03, 0.4), 0.05, _c(S_EYE, P_HEAD, n), Vector3(1.3, 0.9, 1.0), 5, 3)
	_eyes(kit, n, 0.1, 0.3, 0.13, 0.06)
	kit.transform_from(start, _down(n))
	# A round, soft body, a pale belly, a tail and a big bow tie.
	_s(kit, Vector3(0.0, 0.84, 0.0), 0.29, _c(S_MAIN, P_BODY, n), Vector3(1.0, 1.15, 0.9), 8, 5)
	_s(kit, Vector3(0.0, 0.84, 0.14), 0.19, _c(S_TOOL, P_BODY, n), Vector3(1.0, 1.15, 0.5), 7, 4)
	_s(kit, Vector3(0.0, 0.66, -0.26), 0.11, _c(S_TOOL, P_BODY, n), Vector3.ONE, 6, 4)
	for sx2: float in [-1.0, 1.0]:
		_s(kit, Vector3(sx2 * 0.08, 1.1, 0.16), 0.07, _c(S_PINK, P_BODY, n), Vector3(1.3, 0.8, 0.7), 5, 3)
		_s(kit, Vector3(sx2 * 0.12, 0.62, 0.0), 0.12, _c(S_MAIN, P_BODY, n), Vector3(1.0, 1.0, 1.2), 5, 3)
	_s(kit, Vector3(0.0, 1.1, 0.19), 0.04, _c(S_PINK, P_BODY, n), Vector3.ONE, 4, 3)


static func _robot(kit: MeshKit, n: int) -> void:
	var start: int = kit.verts.size()
	kit.box(Transform3D(Basis.IDENTITY, HEAD), Vector3(0.3, 0.27, 0.28), _c(S_HAT, P_HEAD, n), 0.05)
	kit.box(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, 0.02, 0.2)), Vector3(0.24, 0.12, 0.12), _c(S_EYE, P_HEAD, n), 0.03)
	for sx: float in [-1.0, 1.0]:
		_s(kit, HEAD + Vector3(sx * 0.11, 0.02, 0.34), 0.06, _c(S_TOOL, P_HEAD, n), Vector3.ONE, 5, 3)
		kit.cylinder(HEAD + Vector3(sx * 0.31, 0.0, 0.0), HEAD + Vector3(sx * 0.42, 0.0, 0.0), 0.09, 0.09, 6, _c(S_METAL, P_HEAD, n), true, false)
	kit.cylinder(HEAD + Vector3(0.0, 0.27, 0.0), HEAD + Vector3(0.0, 0.55, 0.0), 0.025, 0.02, 4, _c(S_METAL, P_HEAD, n), false, false)
	_s(kit, HEAD + Vector3(0.0, 0.6, 0.0), 0.08, _c(S_TOOL, P_HEAD, n), Vector3.ONE, 6, 4)
	kit.transform_from(start, _down(n))
	# A boxy body with a panel of lights, ball shoulders.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.84, 0.0)), Vector3(0.26, 0.3, 0.2), _c(S_MAIN, P_BODY, n), 0.04)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.86, 0.2)), Vector3(0.17, 0.17, 0.02), _c(S_SECOND, P_BODY, n), 0.01)
	for i: int in 3:
		_s(kit, Vector3(-0.1 + 0.1 * float(i), 0.9, 0.23), 0.035, _c(S_TOOL if i != 1 else S_GOLD, P_BODY, n), Vector3.ONE, 4, 3)
	for sx2: float in [-1.0, 1.0]:
		_s(kit, Vector3(sx2 * 0.29, 1.05, 0.0), 0.1, _c(S_SECOND, P_BODY, n), Vector3.ONE, 6, 4)


static func _pirate(kit: MeshKit, n: int) -> void:
	_face(kit, n, 1)
	kit.cylinder(HEAD + Vector3(0.0, 0.2, 0.0), HEAD + Vector3(0.0, 0.42, 0.0), 0.3, 0.2, 8, _c(S_HAT, P_HEAD, n), true, false)
	kit.cylinder(HEAD + Vector3(0.0, 0.19, 0.0), HEAD + Vector3(0.0, 0.25, 0.0), 0.44, 0.42, 3, _c(S_HAT, P_HEAD, n), true, false)
	kit.star(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, 0.3, 0.3)), 0.09, 0.03, _c(S_GOLD, P_HEAD, n))
	_s(kit, HEAD + Vector3(0.1, 0.05, 0.29), 0.075, _c(S_EYE, P_HEAD, n), Vector3(1.0, 1.0, 0.4), 5, 3)
	_s(kit, HEAD + Vector3(0.0, -0.2, 0.2), 0.19, _c(S_WOOD, P_HEAD, n), Vector3(1.0, 1.1, 0.9), 7, 4)
	_s(kit, HEAD + Vector3(0.0, -0.08, 0.31), 0.09, _c(S_WOOD, P_HEAD, n), Vector3(1.8, 0.5, 0.6), 6, 3)
	kit.box(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0.0, 0.85, 0.0)), Vector3(0.36, 0.07, 0.15), _c(S_TOOL, P_BODY, n), 0.02)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.66, 0.0)), Vector3(0.22, 0.04, 0.17), _c(S_SHOE, P_BODY, n), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.66, 0.17)), Vector3(0.05, 0.05, 0.02), _c(S_GOLD, P_BODY, n), 0.0)
	kit.box(Transform3D(Basis(Vector3.BACK, -0.2), Vector3(-0.3, 0.45, 0.0)), Vector3(0.02, 0.3, 0.03), _c(S_METAL, P_BODY, n), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(-0.31, 0.7, 0.0)), Vector3(0.08, 0.015, 0.03), _c(S_GOLD, P_BODY, n), 0.0)
	# Cuffs at the wrists and tall dark boots.
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 0.095, 0.3, 0.0), Vector3(sx * 0.095, 0.07, 0.0), 0.085, 0.08, 5, _c(S_SHOE, P_LEG_L if sx < 0.0 else P_LEG_R, n), false, false)


static func _wizard(kit: MeshKit, n: int) -> void:
	_face(kit, n, 1)
	kit.cylinder(HEAD + Vector3(0.0, 0.2, 0.0), HEAD + Vector3(0.0, 0.26, 0.0), 0.46, 0.4, 9, _c(S_HAT, P_HEAD, n), true, false)
	kit.cylinder(HEAD + Vector3(0.0, 0.24, 0.0), HEAD + Vector3(0.02, 0.62, 0.0), 0.28, 0.16, 7, _c(S_HAT, P_HEAD, n), false, true)
	kit.cylinder(HEAD + Vector3(0.02, 0.6, 0.0), HEAD + Vector3(0.14, 1.0, 0.0), 0.16, 0.0, 7, _c(S_HAT, P_HEAD, n), true, true)
	kit.star(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, 0.42, 0.28)), 0.09, 0.03, _c(S_TOOL, P_HEAD, n))
	kit.lathe(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, -0.05, 0.22)), PackedVector2Array([Vector2(0.0, -0.74), Vector2(0.08, -0.62), Vector2(0.2, -0.3), Vector2(0.22, -0.02), Vector2(0.0, 0.0)]), 7, _c(S_WHITE, P_HEAD, n), true)
	# A long robe from the shoulders to the ground: this is the silhouette.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.42, 0.06), Vector2(0.3, 0.72), Vector2(0.27, 1.04), Vector2(0.0, 1.07)]), 8, _c(S_MAIN, P_BODY, n), true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.425, 0.06), Vector2(0.415, 0.16)]), 8, _c(S_TOOL, P_BODY, n), false)
	kit.cylinder(Vector3(0.36, 0.1, 0.12), Vector3(0.36, 1.4, 0.12), 0.025, 0.025, 4, _c(S_WOOD, P_BODY, n), false, false)
	_s(kit, Vector3(0.36, 1.47, 0.12), 0.09, _c(S_TOOL, P_BODY, n), Vector3.ONE, 6, 4)
	# Wide sleeves.
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 0.25, 1.05, 0.0), Vector3(sx * 0.3, 0.7, 0.0), 0.09, 0.14, 5, _c(S_MAIN, P_ARM_L if sx < 0.0 else P_ARM_R, n), false, true)


static func _duck(kit: MeshKit, n: int) -> void:
	_s(kit, HEAD, 0.38, _c(S_MAIN, P_HEAD, n), Vector3(1.0, 1.0, 1.05), 9, 6)
	_s(kit, HEAD + Vector3(0.0, 0.4, -0.02), 0.1, _c(S_MAIN, P_HEAD, n), Vector3.ONE, 5, 3)
	kit.box(Transform3D(Basis(Vector3.RIGHT, -0.1), HEAD + Vector3(0.0, -0.08, 0.42)), Vector3(0.17, 0.045, 0.16), _c(S_TOOL, P_HEAD, n), 0.03)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.1), HEAD + Vector3(0.0, -0.17, 0.4)), Vector3(0.15, 0.03, 0.13), _c(S_TOOL, P_HEAD, n), 0.02)
	_eyes(kit, n, 0.12, 0.3, 0.17, 0.075)
	# A big round body, a pale belly, wings and tail feathers.
	_s(kit, Vector3(0.0, 0.85, 0.03), 0.31, _c(S_MAIN, P_BODY, n), Vector3(1.0, 1.1, 0.95), 8, 5)
	_s(kit, Vector3(0.0, 0.8, 0.14), 0.19, _c(S_WHITE, P_BODY, n), Vector3(1.0, 1.1, 0.55), 7, 4)
	for sx: float in [-1.0, 1.0]:
		_s(kit, Vector3(sx * 0.36, 0.84, 0.0), 0.14, _c(S_MAIN, P_ARM_L if sx < 0.0 else P_ARM_R, n), Vector3(0.45, 1.3, 1.1), 6, 4)
		kit.box(Transform3D(Basis(Vector3.UP, sx * 0.25), Vector3(sx * 0.1, 0.03, 0.2)), Vector3(0.11, 0.02, 0.17), _c(S_TOOL, P_LEG_L if sx < 0.0 else P_LEG_R, n), 0.0)
	for i: int in 3:
		var a: float = (float(i) - 1.0) * 0.45
		kit.cylinder(Vector3(0.0, 0.62, -0.25), Vector3(sin(a) * 0.14, 0.95 - 0.1 * absf(float(i) - 1.0), -0.5), 0.08, 0.02, 4, _c(S_MAIN, P_BODY, n), false, true)


static func _jester(kit: MeshKit, n: int) -> void:
	var start: int = kit.verts.size()
	_face(kit, n, 1)
	# Two horns, one red and one teal, with gold bells.
	for sx: float in [-1.0, 1.0]:
		var slot: int = S_MAIN if sx < 0.0 else S_TOOL
		var base: Vector3 = HEAD + Vector3(sx * 0.12, 0.25, 0.0)
		var mid: Vector3 = base + Vector3(sx * 0.12, 0.25, 0.0)
		var tip: Vector3 = mid + Vector3(sx * 0.2, 0.05, 0.0)
		kit.cylinder(base, mid, 0.17, 0.1, 6, _c(slot, P_HEAD, n), true, true)
		kit.cylinder(mid, tip, 0.1, 0.03, 6, _c(slot, P_HEAD, n), false, true)
		_s(kit, tip + Vector3(sx * 0.04, -0.07, 0.0), 0.07, _c(S_GOLD, P_HEAD, n), Vector3.ONE, 5, 3)
	kit.transform_from(start, _down(n))
	# A ruff that sits on the shoulders, under the chin.
	kit.cylinder(Vector3(0.0, 1.03, 0.0), Vector3(0.0, 1.14, 0.0), 0.2, 0.37, 8, _c(S_HAT, P_BODY, n), false, false)
	kit.cylinder(Vector3(0.0, 1.14, 0.0), Vector3(0.0, 1.03, 0.0), 0.37, 0.2, 8, _c(S_HAT, P_BODY, n), false, false)
	# The right half of the body, the right leg and the right sleeve in teal.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.11, 0.84, 0.0)), Vector3(0.11, 0.27, 0.16), _c(S_TOOL, P_BODY, n), 0.01)
	kit.cylinder(Vector3(0.095, 0.66, 0.0), Vector3(0.095, 0.36, 0.0), 0.093, 0.078, 5, _c(S_TOOL, P_LEG_R, n), false, false)
	kit.cylinder(Vector3(0.095, 0.37, 0.0), Vector3(0.095, 0.07, 0.0), 0.074, 0.063, 5, _c(S_TOOL, P_LEG_R, n), false, false)
	kit.cylinder(Vector3(0.235, 1.06, 0.0), Vector3(0.26, 0.86, 0.0), 0.07, 0.063, 5, _c(S_TOOL, P_ARM_R, n), false, false)
	# A ruffled skirt of points around the waist.
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		kit.tri_flat(Vector3(cos(a) * 0.2, 0.72, sin(a) * 0.17), Vector3(cos(a + 1.0) * 0.2, 0.72, sin(a + 1.0) * 0.17), Vector3(cos(a + 0.5) * 0.34, 0.5, sin(a + 0.5) * 0.3), _c(S_GOLD if i % 2 == 0 else S_MAIN, P_BODY, n), Vector3(cos(a + 0.5), 0.0, sin(a + 0.5)))


static func _prospector(kit: MeshKit, n: int) -> void:
	_face(kit, n, 1)
	kit.cylinder(HEAD + Vector3(0.0, 0.19, 0.0), HEAD + Vector3(0.0, 0.24, 0.0), 0.5, 0.45, 9, _c(S_HAT, P_HEAD, n), true, false)
	kit.cylinder(HEAD + Vector3(0.0, 0.22, 0.0), HEAD + Vector3(0.0, 0.46, 0.0), 0.27, 0.2, 7, _c(S_HAT, P_HEAD, n), true, true)
	kit.cylinder(HEAD + Vector3(0.0, 0.24, 0.0), HEAD + Vector3(0.0, 0.31, 0.0), 0.28, 0.275, 7, _c(S_TOOL, P_HEAD, n), false, false)
	_s(kit, HEAD + Vector3(0.0, -0.17, 0.2), 0.22, _c(S_WHITE, P_HEAD, n), Vector3(1.0, 1.15, 0.9), 7, 4)
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.13, 0.85, 0.17)), Vector3(0.03, 0.28, 0.015), _c(S_TOOL, P_BODY, n), 0.0)
	kit.cylinder(Vector3(0.28, 0.9, -0.12), Vector3(0.12, 1.78, -0.2), 0.025, 0.025, 4, _c(S_WOOD, P_BODY, n), false, false)
	kit.box(Transform3D(Basis(Vector3.BACK, 0.1), Vector3(0.12, 1.8, -0.2)), Vector3(0.24, 0.035, 0.035), _c(S_METAL, P_BODY, n), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.68, -0.2)), Vector3(0.13, 0.12, 0.07), _c(S_TOOL, P_BODY, n), 0.03)


static func _cupcake(kit: MeshKit, n: int) -> void:
	var start: int = kit.verts.size()
	_s(kit, HEAD, 0.31, _c(S_SKIN, P_HEAD, n), Vector3.ONE, 7, 5)
	_eyes(kit, n, 0.0, 0.26, 0.11, 0.06)
	# Frosting swirl hat with a cherry.
	for i: int in 3:
		var r: float = 0.4 - 0.1 * float(i)
		kit.torus(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, 0.3 + 0.18 * float(i), 0.0)), r * 0.7, 0.12 - 0.015 * float(i), _c(S_HAT, P_HEAD, n), 9, 5)
	_s(kit, HEAD + Vector3(0.0, 0.88, 0.0), 0.1, _c(S_TOOL, P_HEAD, n), Vector3.ONE, 6, 4)
	for k: int in 6:
		var a: float = float(k) * 1.05
		kit.box(Transform3D(Basis(Vector3.UP, a), HEAD + Vector3(cos(a) * 0.34, 0.34 + 0.1 * float(k % 3), sin(a) * 0.34)), Vector3(0.05, 0.016, 0.016), _c(S_ACCENT, P_HEAD, n), 0.0)
	kit.transform_from(start, _down(n))
	# A paper cup that widens upward and hides the legs: the wide silhouette.
	# Closed all round, with white ribs lying on its outside.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.25), Vector2(0.27, 0.26), Vector2(0.4, 0.98), Vector2(0.34, 1.04), Vector2(0.0, 1.06)]), 9, _c(S_MAIN, P_BODY, n), true)
	for i2: int in 9:
		var b: float = TAU * (float(i2) + 0.5) / 9.0
		var lo: Vector3 = Vector3(cos(b) * 0.282, 0.3, sin(b) * 0.282)
		var hi: Vector3 = Vector3(cos(b) * 0.395, 0.95, sin(b) * 0.395)
		kit.cylinder(lo, hi, 0.014, 0.014, 3, _c(S_WHITE, P_BODY, n), false, false)


static func _explorer(kit: MeshKit, n: int) -> void:
	var start: int = kit.verts.size()
	_face(kit, n, 1)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.46, HEAD.y + 0.2), Vector2(0.4, HEAD.y + 0.26), Vector2(0.28, HEAD.y + 0.36), Vector2(0.16, HEAD.y + 0.5), Vector2(0.0, HEAD.y + 0.55)]), 9, _c(S_HAT, P_HEAD, n), true)
	kit.cylinder(HEAD + Vector3(0.0, 0.23, 0.0), HEAD + Vector3(0.0, 0.31, 0.0), 0.3, 0.28, 9, _c(S_TOOL, P_HEAD, n), false, false)
	kit.transform_from(start, _down(n))
	kit.box(Transform3D(Basis(Vector3.BACK, 0.7), Vector3(0.0, 0.92, 0.1)), Vector3(0.32, 0.03, 0.14), _c(S_WOOD, P_BODY, n), 0.0)
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 0.07, 0.72, 0.17), Vector3(sx * 0.07, 0.72, 0.32), 0.05, 0.065, 5, _c(S_METAL, P_BODY, n), true, false)
	# A parrot on the shoulder.
	var perch: Vector3 = Vector3(0.25, 1.2, 0.0)
	_s(kit, perch + Vector3(0.0, 0.1, 0.0), 0.11, _c(S_TOOL, P_BODY, n), Vector3(0.9, 1.2, 0.9), 6, 4)
	_s(kit, perch + Vector3(0.0, 0.26, 0.03), 0.08, _c(S_TOOL, P_BODY, n), Vector3.ONE, 5, 3)
	kit.box(Transform3D(Basis.IDENTITY, perch + Vector3(0.0, 0.25, 0.1)), Vector3(0.02, 0.025, 0.03), _c(S_GOLD, P_BODY, n), 0.0)
	kit.cylinder(perch + Vector3(0.0, 0.05, -0.08), perch + Vector3(0.02, -0.2, -0.22), 0.05, 0.015, 4, _c(S_PINK, P_BODY, n), false, true)
	# Shorts end, long socks and boots.
	for sx2: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx2 * 0.095, 0.37, 0.0), Vector3(sx2 * 0.095, 0.2, 0.0), 0.075, 0.075, 5, _c(S_WHITE, P_LEG_L if sx2 < 0.0 else P_LEG_R, n), false, false)


## The middle zoom figure: heads, hats and bodies in fewer pieces.
static func add_mid(kit: MeshKit) -> void:
	for n: int in COUNT:
		_far(kit, n, 5, 3)


## The far figure: one head piece and the body shape, nothing finer.
static func add_far(kit: MeshKit) -> void:
	for n: int in COUNT:
		_far(kit, n, 4, 2)


static func _far(kit: MeshKit, n: int, sides: int, rings: int) -> void:
	var m: int = S_MAIN
	var head: Vector3 = HEAD + _down(n).origin
	var head_col: Color = _c(S_SKIN, P_HEAD, n)
	var head_r: float = 0.3
	match n:
		0:
			head_col = _c(m, P_HEAD, n)
			head_r = 0.36
		1:
			head_col = _c(S_HAT, P_HEAD, n)
		4:
			head_col = _c(m, P_HEAD, n)
			head_r = 0.38
	_s(kit, head, head_r, head_col, Vector3.ONE, sides, rings)
	match n:
		0:
			for sx: float in [-1.0, 1.0]:
				_s(kit, head + Vector3(sx * 0.27, 0.27, -0.03), 0.13, _c(m, P_HEAD, n), Vector3.ONE, 4, 2)
			_s(kit, Vector3(0.0, 0.84, 0.0), 0.29, _c(m, P_BODY, n), Vector3(1.0, 1.15, 0.9), sides, rings)
		1:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.84, 0.0)), Vector3(0.26, 0.3, 0.2), _c(m, P_BODY, n), 0.0)
			_s(kit, head + Vector3(0.0, 0.6, 0.0), 0.08, _c(S_TOOL, P_HEAD, n), Vector3.ONE, 4, 2)
		2:
			kit.cylinder(head + Vector3(0.0, 0.2, 0.0), head + Vector3(0.0, 0.42, 0.0), 0.44, 0.2, sides, _c(S_HAT, P_HEAD, n), true, false)
		3:
			kit.cylinder(head + Vector3(0.0, 0.2, 0.0), head + Vector3(0.1, 1.0, 0.0), 0.46, 0.0, sides, _c(S_HAT, P_HEAD, n), true, true)
			kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.42, 0.06), Vector2(0.3, 1.0), Vector2(0.0, 1.07)]), sides, _c(m, P_BODY, n), false)
		4:
			kit.box(Transform3D(Basis.IDENTITY, head + Vector3(0.0, -0.1, 0.42)), Vector3(0.17, 0.06, 0.16), _c(S_TOOL, P_HEAD, n), 0.0)
			_s(kit, Vector3(0.0, 0.85, 0.03), 0.31, _c(m, P_BODY, n), Vector3(1.0, 1.1, 0.95), sides, rings)
		5:
			for sx2: float in [-1.0, 1.0]:
				kit.cylinder(head + Vector3(sx2 * 0.12, 0.25, 0.0), head + Vector3(sx2 * 0.4, 0.55, 0.0), 0.17, 0.04, 4, _c(m if sx2 < 0.0 else S_TOOL, P_HEAD, n), true, false)
			kit.box(Transform3D(Basis.IDENTITY, Vector3(0.11, 0.84, 0.0)), Vector3(0.11, 0.27, 0.16), _c(S_TOOL, P_BODY, n), 0.0)
		6:
			kit.cylinder(head + Vector3(0.0, 0.19, 0.0), head + Vector3(0.0, 0.4, 0.0), 0.5, 0.2, sides, _c(S_HAT, P_HEAD, n), true, false)
		7:
			kit.cylinder(head + Vector3(0.0, 0.3, 0.0), head + Vector3(0.0, 0.85, 0.0), 0.42, 0.06, sides, _c(S_HAT, P_HEAD, n), true, true)
			kit.cylinder(Vector3(0.0, 0.26, 0.0), Vector3(0.0, 1.05, 0.0), 0.27, 0.4, sides, _c(m, P_BODY, n), false, false)
		8:
			kit.cylinder(head + Vector3(0.0, 0.2, 0.0), head + Vector3(0.0, 0.52, 0.0), 0.46, 0.06, sides, _c(S_HAT, P_HEAD, n), true, true)
