# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Entertainer costumes (DESIGN 12.5, 18.6): cosmetic only. Each builder
## returns one mesh in the staff figure's own frame, the one src/render/
## crowd_view.gd uses in _staff_props(): origin between the feet on the
## ground, front +Z, up +Y, head center at (0, 1.5, 0), shoulders about
## y = 1.05 with the arms 0.24 either side, belly patch at (0, 0.86, 0.13),
## tail at (0, 0.66, -0.19). The mesh holds only what the costume adds
## (head piece, chest piece, hat, tail), not the figure's own legs and arms.
## Colors keep their finish in alpha like every other model.
##
## Where it plugs in: crowd_view.gd builds the entertainer's head, belly and
## tail inline at the end of _staff_props(). A costume replaces that block: add
## the mesh of build(id) with the part code of the head (P_HEAD) and the
## C_ENTERTAINER condition. Show the costume the staff member wears (one per
## scenery theme, plus the plain bear). Reduced detail copies for the middle
## and far figures can reuse the same mesh through MeshFar.tiny().

const K = preload("res://src/models/scenery/scenery_kit.gd")

const IDS: Array[String] = [
	"costume_bear", "costume_robot", "costume_pirate", "costume_wizard", "costume_duck",
	"costume_jester", "costume_prospector", "costume_cupcake", "costume_explorer",
]
## id -> [display name, scenery theme it goes with].
const INFO: Dictionary = {
	"costume_bear": ["Bear", ""],
	"costume_robot": ["Robot", "space"],
	"costume_pirate": ["Pirate", "pirate"],
	"costume_wizard": ["Wizard", "spooky"],
	"costume_duck": ["Giant Duck", "fairground"],
	"costume_jester": ["Jester", "castle"],
	"costume_prospector": ["Prospector", "western"],
	"costume_cupcake": ["Cupcake", "candy"],
	"costume_explorer": ["Explorer", "jungle"],
}

const HEAD: Vector3 = Vector3(0.0, 1.5, 0.0)
const SKIN: String = "#F2C9A0"


static func build(id: String) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	match id:
		"costume_bear":
			_bear(kit)
		"costume_robot":
			_robot(kit)
		"costume_pirate":
			_pirate(kit)
		"costume_wizard":
			_wizard(kit)
		"costume_duck":
			_duck(kit)
		"costume_jester":
			_jester(kit)
		"costume_prospector":
			_prospector(kit)
		"costume_cupcake":
			_cupcake(kit)
		"costume_explorer":
			_explorer(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _s(kit: MeshKit, p: Vector3, r: float, c: Color, scale: Vector3 = Vector3.ONE, sides: int = 8, rings: int = 5) -> void:
	kit.sphere(p, r, c, sides, rings, true, scale)


static func _eyes(kit: MeshKit, y: float, z: float, spread: float, r: float) -> void:
	for sx: float in [-1.0, 1.0]:
		_s(kit, HEAD + Vector3(sx * spread, y, z), r, K.mt("white"), Vector3.ONE, 6, 4)
		_s(kit, HEAD + Vector3(sx * spread, y, z + r * 0.6), r * 0.55, K.mt("navy"), Vector3.ONE, 5, 3)


static func _bear(kit: MeshKit) -> void:
	var fur: Color = K.mt("#B9794B")
	var light: Color = K.mt("#F0D2A8")
	_s(kit, HEAD, 0.36, fur, Vector3(1.0, 0.95, 1.0), 10, 7)
	for sx: float in [-1.0, 1.0]:
		_s(kit, HEAD + Vector3(sx * 0.27, 0.27, -0.03), 0.13, fur, Vector3(1.0, 1.0, 0.7), 7, 5)
		_s(kit, HEAD + Vector3(sx * 0.27, 0.27, 0.02), 0.075, K.mt("pink"), Vector3(1.0, 1.0, 0.6), 6, 4)
	_s(kit, HEAD + Vector3(0.0, -0.1, 0.27), 0.16, light, Vector3(1.2, 0.9, 0.9), 8, 5)
	_s(kit, HEAD + Vector3(0.0, -0.03, 0.4), 0.05, K.mt("navy"), Vector3(1.3, 0.9, 1.0), 6, 4)
	_eyes(kit, 0.1, 0.3, 0.13, 0.06)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.16)), Vector3(0.16, 0.2, 0.04), light, 0.03)
	_s(kit, Vector3(0.0, 0.64, -0.2), 0.1, light, Vector3.ONE, 6, 4)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.08, 0.12)), Vector3(0.1, 0.04, 0.03), K.gl("red"), 0.0)
	kit.tri_flat(Vector3(0.0, 1.06, 0.15), Vector3(-0.1, 1.0, 0.15), Vector3(0.1, 1.0, 0.15), K.gl("red"), Vector3.BACK)


static func _robot(kit: MeshKit) -> void:
	var metal: Color = K.me("#A9B6CC")
	kit.box(Transform3D(Basis.IDENTITY, HEAD), Vector3(0.3, 0.27, 0.28), metal, 0.05)
	kit.box(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, 0.02, 0.2)), Vector3(0.24, 0.12, 0.12), K.gs("#1F2A44"), 0.03)
	for sx: float in [-1.0, 1.0]:
		K.bulb(kit, HEAD + Vector3(sx * 0.11, 0.02, 0.34), 0.06, K.gw("mint"))
		kit.cylinder(HEAD + Vector3(sx * 0.31, 0.0, 0.0), HEAD + Vector3(sx * 0.4, 0.0, 0.0), 0.09, 0.09, 6, K.me("navy"), true, false)
	kit.cylinder(HEAD + Vector3(0.0, 0.27, 0.0), HEAD + Vector3(0.0, 0.5, 0.0), 0.025, 0.02, 4, K.me("navy"), false, false)
	_s(kit, HEAD + Vector3(0.0, 0.54, 0.0), 0.07, K.gw("hot_pink"), Vector3.ONE, 6, 4)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.86, 0.15)), Vector3(0.19, 0.22, 0.05), metal, 0.03)
	for i: int in 3:
		K.bulb(kit, Vector3(-0.1 + 0.1 * float(i), 0.95, 0.21), 0.035, K.gw(["sun", "mint", "hot_pink"][i]))
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.78, 0.2)), Vector3(0.12, 0.03, 0.01), K.mt("navy"), 0.0)
	for sx2: float in [-1.0, 1.0]:
		_s(kit, Vector3(sx2 * 0.25, 1.1, 0.0), 0.11, K.me("coral"), Vector3.ONE, 7, 5)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, -0.2)), Vector3(0.13, 0.17, 0.06), metal, 0.03)


static func _pirate(kit: MeshKit) -> void:
	# Tricorn hat: a dark crown with turned up brim and a gold star badge.
	kit.cylinder(HEAD + Vector3(0.0, 0.2, 0.0), HEAD + Vector3(0.0, 0.42, 0.0), 0.3, 0.2, 8, K.gl("navy"), true, false)
	kit.cylinder(HEAD + Vector3(0.0, 0.19, 0.0), HEAD + Vector3(0.0, 0.25, 0.0), 0.42, 0.4, 3, K.gl("navy"), true, false)
	kit.star(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, 0.3, 0.3)), 0.09, 0.03, K.me("gold"))
	# Eye patch with a strap, a bushy beard and a mustache.
	_s(kit, HEAD + Vector3(0.1, 0.06, 0.3), 0.075, K.mt("navy"), Vector3(1.0, 1.0, 0.4), 6, 4)
	kit.box(Transform3D(Basis(Vector3.BACK, 0.35), HEAD + Vector3(0.0, 0.12, 0.28)), Vector3(0.3, 0.012, 0.012), K.mt("navy"), 0.0)
	_s(kit, HEAD + Vector3(0.0, -0.22, 0.2), 0.2, K.mt("#7A3E1E"), Vector3(1.0, 1.1, 0.9), 8, 5)
	_s(kit, HEAD + Vector3(0.0, -0.1, 0.32), 0.1, K.mt("#7A3E1E"), Vector3(1.8, 0.5, 0.6), 7, 4)
	# Red sash and a belt buckle.
	kit.box(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0.0, 0.85, 0.0)), Vector3(0.36, 0.06, 0.13), K.gl("red"), 0.02)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.66, 0.0)), Vector3(0.22, 0.04, 0.17), K.mt("trunk_dark"), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.66, 0.17)), Vector3(0.05, 0.05, 0.02), K.me("gold"), 0.0)
	# A little cutlass on the hip.
	kit.box(Transform3D(Basis(Vector3.BACK, -0.2), Vector3(-0.27, 0.45, 0.0)), Vector3(0.02, 0.28, 0.025), K.me("#C8D2E0"), 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(-0.28, 0.69, 0.0)), Vector3(0.07, 0.015, 0.03), K.me("gold"), 0.0)


static func _wizard(kit: MeshKit) -> void:
	var blue: Color = K.gl("violet")
	# Tall bent hat with a wide brim and gold stars, a long beard, a robe.
	kit.cylinder(HEAD + Vector3(0.0, 0.2, 0.0), HEAD + Vector3(0.0, 0.26, 0.0), 0.45, 0.4, 10, blue, true, false)
	kit.cylinder(HEAD + Vector3(0.0, 0.24, 0.0), HEAD + Vector3(0.02, 0.62, 0.0), 0.28, 0.16, 8, blue, false, true)
	kit.cylinder(HEAD + Vector3(0.02, 0.6, 0.0), HEAD + Vector3(0.12, 0.98, 0.0), 0.16, 0.0, 8, blue, true, true)
	kit.star(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, 0.42, 0.27)), 0.09, 0.03, K.gw("yellow"))
	kit.star(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.1, 0.7, 0.12)), 0.06, 0.03, K.gw("yellow"))
	kit.lathe(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, -0.05, 0.22)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.22, -0.02), Vector2(0.2, -0.3), Vector2(0.08, -0.6), Vector2(0.0, -0.7)]), 8, K.mt("#F4F1EA"), true)
	_s(kit, HEAD + Vector3(0.0, -0.08, 0.3), 0.09, K.mt("#F4F1EA"), Vector3(1.8, 0.5, 0.6), 7, 4)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 1.04), Vector2(0.27, 1.02), Vector2(0.3, 0.7), Vector2(0.37, 0.12), Vector2(0.0, 0.1)]), 9, K.gl("royal"), true)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.38, 0.1), Vector2(0.37, 0.18)]), 9, K.me("gold"), false)
	kit.cylinder(Vector3(0.36, 0.1, 0.1), Vector3(0.36, 1.35, 0.1), 0.025, 0.025, 4, K.mt("trunk"), false, false)
	_s(kit, Vector3(0.36, 1.42, 0.1), 0.09, K.gw("mint"), Vector3.ONE, 7, 5)


static func _duck(kit: MeshKit) -> void:
	var yellow: Color = K.mt("#FFD84A")
	_s(kit, HEAD, 0.38, yellow, Vector3(1.0, 1.0, 1.05), 10, 7)
	_s(kit, HEAD + Vector3(0.0, 0.4, -0.02), 0.1, yellow, Vector3.ONE, 6, 4)
	kit.box(Transform3D(Basis(Vector3.RIGHT, -0.1), HEAD + Vector3(0.0, -0.08, 0.42)), Vector3(0.17, 0.045, 0.16), K.gl("orange"), 0.03)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.1), HEAD + Vector3(0.0, -0.17, 0.4)), Vector3(0.15, 0.03, 0.13), K.gl("orange"), 0.02)
	_eyes(kit, 0.12, 0.3, 0.17, 0.075)
	_s(kit, Vector3(0.0, 0.85, 0.05), 0.3, yellow, Vector3(1.0, 1.1, 0.95), 9, 6)
	_s(kit, Vector3(0.0, 0.8, 0.13), 0.18, K.mt("#FFF1B0"), Vector3(1.0, 1.1, 0.6), 8, 5)
	for sx: float in [-1.0, 1.0]:
		_s(kit, Vector3(sx * 0.34, 0.86, 0.0), 0.14, yellow, Vector3(0.45, 1.3, 1.1), 7, 5)
		kit.box(Transform3D(Basis(Vector3.UP, sx * 0.25), Vector3(sx * 0.1, 0.03, 0.2)), Vector3(0.1, 0.02, 0.16), K.gl("orange"), 0.0)
	for i: int in 3:
		var a: float = (float(i) - 1.0) * 0.45
		kit.cylinder(Vector3(0.0, 0.62, -0.25), Vector3(sin(a) * 0.12, 0.95 - 0.1 * absf(float(i) - 1.0), -0.5), 0.08, 0.02, 5, yellow, false, true)


static func _jester(kit: MeshKit) -> void:
	var red: Color = K.gl("red")
	var teal: Color = K.gl("teal")
	# Two bent horns with golden bells, a diamond collar, diamond chest.
	for sx: float in [-1.0, 1.0]:
		var c: Color = red if sx < 0.0 else teal
		var base: Vector3 = HEAD + Vector3(sx * 0.12, 0.25, 0.0)
		var mid: Vector3 = base + Vector3(sx * 0.12, 0.25, 0.0)
		var tip: Vector3 = mid + Vector3(sx * 0.18, 0.05, 0.0)
		kit.cylinder(base, mid, 0.17, 0.1, 7, c, true, true)
		kit.cylinder(mid, tip, 0.1, 0.03, 7, c, false, true)
		kit.sphere(tip + Vector3(sx * 0.04, -0.07, 0.0), 0.07, K.me("gold"), 6, 4, true)
	kit.cylinder(HEAD + Vector3(0.0, 0.2, 0.0), HEAD + Vector3(0.0, 0.28, 0.0), 0.34, 0.28, 8, K.gl("sun"), true, false)
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		var c2: Color = red if i % 2 == 0 else teal
		kit.tri_flat(Vector3(cos(a) * 0.17, 1.12, sin(a) * 0.17), Vector3(cos(a + 1.0) * 0.17, 1.12, sin(a + 1.0) * 0.17), Vector3(cos(a + 0.5) * 0.3, 0.9, sin(a + 0.5) * 0.3), c2, Vector3(cos(a + 0.5), 0.0, sin(a + 0.5)))
	var dia: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.2), Vector2(0.13, 0.0), Vector2(0.0, -0.2), Vector2(-0.13, 0.0)])
	kit.plate(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.13)), dia, 0.04, red)
	kit.plate(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.15)), PackedVector2Array([Vector2(0.0, 0.11), Vector2(0.07, 0.0), Vector2(0.0, -0.11), Vector2(-0.07, 0.0)]), 0.04, K.gl("sun"))
	for sx2: float in [-1.0, 1.0]:
		kit.sphere(Vector3(sx2 * 0.1, 0.62, 0.12), 0.05, K.me("gold"), 5, 3, true)


static func _prospector(kit: MeshKit) -> void:
	# Wide floppy hat, grizzled beard, suspenders, a pickaxe over the shoulder.
	kit.cylinder(HEAD + Vector3(0.0, 0.19, 0.0), HEAD + Vector3(0.0, 0.24, 0.0), 0.48, 0.44, 10, K.mt("#B98450"), true, false)
	kit.cylinder(HEAD + Vector3(0.0, 0.22, 0.0), HEAD + Vector3(0.0, 0.46, 0.0), 0.27, 0.2, 8, K.mt("#B98450"), true, true)
	kit.cylinder(HEAD + Vector3(0.0, 0.24, 0.0), HEAD + Vector3(0.0, 0.31, 0.0), 0.28, 0.275, 8, K.mt("#7A3E1E"), false, false)
	_s(kit, HEAD + Vector3(0.0, -0.17, 0.2), 0.22, K.mt("#CFC8BC"), Vector3(1.0, 1.1, 0.9), 8, 5)
	_s(kit, HEAD + Vector3(0.0, -0.05, 0.31), 0.09, K.mt("#CFC8BC"), Vector3(1.8, 0.5, 0.6), 7, 4)
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.13, 0.85, 0.16)), Vector3(0.025, 0.28, 0.015), K.gl("red"), 0.0)
		kit.sphere(Vector3(sx * 0.13, 0.62, 0.17), 0.035, K.me("gold"), 5, 3, true)
	kit.cylinder(Vector3(0.28, 0.9, -0.12), Vector3(0.12, 1.75, -0.2), 0.025, 0.025, 4, K.mt("trunk"), false, false)
	kit.box(Transform3D(Basis(Vector3.BACK, 0.1), Vector3(0.12, 1.77, -0.2)), Vector3(0.22, 0.03, 0.03), K.me("#8C93A8"), 0.0)
	kit.tri_flat(Vector3(0.34, 1.8, -0.2), Vector3(0.34, 1.74, -0.2), Vector3(0.42, 1.76, -0.2), K.me("#8C93A8"), Vector3.BACK)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.68, -0.2)), Vector3(0.13, 0.12, 0.07), K.mt("#7A3E1E"), 0.03)


static func _cupcake(kit: MeshKit) -> void:
	# A frosting swirl hat with a cherry, a paper cup collar and sprinkles.
	var wrap: PackedColorArray = PackedColorArray([K.gl("hot_pink"), K.gl("warm_white")])
	kit.lathe(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, 0.08, 0.0)), PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.4, 0.2), Vector2(0.42, 0.28), Vector2(0.0, 0.28)]), 10, K.gl("pink"), true, 0.0, wrap)
	for i: int in 3:
		var r: float = 0.4 - 0.1 * float(i)
		var y: float = 0.3 + 0.2 * float(i)
		kit.torus(Transform3D(Basis.IDENTITY, HEAD + Vector3(0.0, y, 0.0)), r * 0.7, 0.11 - 0.015 * float(i), K.gl("pink_light"), 10, 5)
	kit.sphere(HEAD + Vector3(0.0, 0.8, 0.0), 0.1, K.gl("red"), 7, 5, true)
	kit.cylinder(HEAD + Vector3(0.0, 0.88, 0.0), HEAD + Vector3(0.06, 1.0, 0.0), 0.012, 0.01, 3, K.mt("leaf"), false, false)
	var sp: Array[String] = ["sky", "sun", "mint", "violet"]
	for k: int in 8:
		var a: float = float(k) * 0.9
		kit.box(Transform3D(Basis(Vector3.UP, a), HEAD + Vector3(cos(a) * 0.33, 0.5 + 0.1 * float(k % 3), sin(a) * 0.33)), Vector3(0.05, 0.015, 0.015), K.mt(sp[k % 4]), 0.0)
	# A friendly face on the body wrapper.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.86, 0.14)), Vector3(0.18, 0.22, 0.04), K.gl("hot_pink"), 0.03)
	for i2: int in 4:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(-0.13 + 0.087 * float(i2), 0.86, 0.185)), Vector3(0.012, 0.2, 0.005), K.mt("warm_white"), 0.0)
	_s(kit, Vector3(0.0, 0.66, -0.19), 0.09, K.gl("pink_light"), Vector3.ONE, 6, 4)


static func _explorer(kit: MeshKit) -> void:
	# Pith helmet with a band, binoculars on a strap and a parrot on the shoulder.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.44, HEAD.y + 0.2), Vector2(0.4, HEAD.y + 0.26), Vector2(0.28, HEAD.y + 0.36), Vector2(0.16, HEAD.y + 0.5), Vector2(0.0, HEAD.y + 0.54)]), 10, K.mt("#E9D7A8"), true)
	kit.cylinder(HEAD + Vector3(0.0, 0.23, 0.0), HEAD + Vector3(0.0, 0.31, 0.0), 0.3, 0.28, 10, K.gl("coral"), false, false)
	K.bulb(kit, HEAD + Vector3(0.0, 0.52, 0.0), 0.04, K.gw("yellow"))
	kit.box(Transform3D(Basis(Vector3.BACK, 0.7), Vector3(0.0, 0.92, 0.1)), Vector3(0.3, 0.025, 0.13), K.mt("#7A3E1E"), 0.0)
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 0.07, 0.72, 0.17), Vector3(sx * 0.07, 0.72, 0.3), 0.05, 0.06, 6, K.me("navy"), true, false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, 0.17)), Vector3(0.07, 0.03, 0.02), K.me("navy"), 0.0)
	var perch: Vector3 = Vector3(0.24, 1.2, 0.0)
	_s(kit, perch + Vector3(0.0, 0.1, 0.0), 0.11, K.gl("red"), Vector3(0.9, 1.2, 0.9), 7, 5)
	_s(kit, perch + Vector3(0.0, 0.26, 0.03), 0.08, K.gl("red"), Vector3.ONE, 6, 4)
	kit.box(Transform3D(Basis.IDENTITY, perch + Vector3(0.0, 0.25, 0.1)), Vector3(0.02, 0.025, 0.03), K.mt("sun"), 0.0)
	kit.cylinder(perch + Vector3(0.0, 0.05, -0.08), perch + Vector3(0.02, -0.2, -0.22), 0.05, 0.015, 5, K.gl("royal"), false, true)
	kit.cylinder(perch + Vector3(0.02, -0.2, -0.22), perch + Vector3(0.03, -0.3, -0.28), 0.02, 0.01, 4, K.gl("sun"), false, false)
	for sx2: float in [-1.0, 1.0]:
		_s(kit, perch + Vector3(sx2 * 0.09, 0.1, -0.02), 0.08, K.gl("sky"), Vector3(0.3, 1.1, 0.8), 6, 4)
