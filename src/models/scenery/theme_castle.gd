# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Medieval castle set: cool pale stone, royal blue and red cloth, gold, red
## tile and white plaster with timber. Walls are 3.0 tall, roofs sit on y = 3.0.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const STONE: String = "#CBD2E4"
const STONE_L: String = "#DDE2F0"
const STONE_D: String = "#A5AECA"
const ROYAL: String = "#2B5BE3"
const TIMBER: String = "#7A4A32"
const PLASTER: String = "#FFF6E5"
const TILE: String = "#E0483E"


static func build(id: String, _style: ModelStyle, params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var posts: bool = bool(params.get("posts", true))
	match id:
		"castle_wall_battlement":
			_wall_battlement(kit)
		"castle_wall_timber":
			_wall_timber(kit)
		"castle_roof_cone":
			_roof_cone(kit, posts)
		"castle_roof_tile":
			_roof_tile(kit, posts)
		"castle_banner":
			_banner(kit)
		"castle_knight":
			_knight(kit)
		"castle_well":
			_well(kit)
		"castle_catapult":
			_catapult(kit)
		"castle_poplar":
			_poplar(kit)
		"castle_apple_tree":
			_apple_tree(kit)
		"castle_wall_gate":
			_wall_gate(kit)
		"castle_wall_slit":
			_wall_slit(kit)
		"castle_edge_eave":
			_edge_eave(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _wall_battlement(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.3), Vector3(2.0, 0.35, 0.3), K.mt(STONE_D), 0.05)
	kit.block(Vector3(-2.0, 0.35, -0.25), Vector3(2.0, 2.45, 0.25), K.mt(STONE), 0.04)
	var cols: Array[Color] = [K.mt(STONE), K.mt(STONE_L), K.mt("#BCC5DE"), K.mt(STONE_L)]
	K.bricks(kit, -2.0, 2.0, 0.35, 2.45, 0.255, true, 0.7, 0.3, 0.04, cols)
	K.bricks(kit, -2.0, 2.0, 0.35, 2.45, -0.255, false, 0.7, 0.3, 0.04, cols)
	kit.block(Vector3(-2.0, 2.45, -0.32), Vector3(2.0, 2.6, 0.32), K.mt(STONE_L), 0.04)
	for i: int in 4:
		var x: float = -1.5 + 1.0 * float(i)
		kit.block(Vector3(x - 0.34, 2.6, -0.28), Vector3(x + 0.34, 3.0, 0.28), K.mt(STONE_L), 0.04)
	kit.block(Vector3(-0.1, 1.2, 0.25), Vector3(0.1, 1.9, 0.29), K.mt("#2A3358"), 0.0)
	kit.block(Vector3(-0.1, 1.2, -0.29), Vector3(0.1, 1.9, -0.25), K.mt("#2A3358"), 0.0)
	# A small blue pennant on the end merlon.
	kit.cylinder(Vector3(1.5, 3.0, 0.0), Vector3(1.5, 3.9, 0.0), 0.03, 0.03, 4, K.me("gold"), false, true)
	K.cloth(kit, Vector3(1.5, 3.85, 0.0), Vector3(1.5, 3.85, 0.4), 0.26, K.gl(ROYAL), 0.03, true)
	K.wall_posts(kit, 0.35, K.mt(STONE_D))


static func _wall_timber(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.28), Vector3(2.0, 0.6, 0.28), K.mt(STONE), 0.04)
	kit.block(Vector3(-2.0, 0.6, -0.2), Vector3(2.0, 2.9, 0.2), K.mt(PLASTER), 0.02)
	var wood: Color = K.mt(TIMBER)
	for zs: float in [1.0, -1.0]:
		var z: float = zs * 0.22
		for x: float in [-1.92, -0.7, 0.7, 1.92]:
			K.sb(kit, Vector3(x - 0.09, 0.6, z - 0.04), Vector3(x + 0.09, 3.0, z + 0.04), wood)
		K.sb(kit, Vector3(-2.0, 0.6, z - 0.04), Vector3(2.0, 0.75, z + 0.04), wood)
		K.sb(kit, Vector3(-2.0, 2.85, z - 0.04), Vector3(2.0, 3.0, z + 0.04), wood)
		K.sb(kit, Vector3(-2.0, 1.75, z - 0.04), Vector3(2.0, 1.88, z + 0.04), wood)
		K.beam(kit, Vector3(-1.8, 0.75, z), Vector3(-0.8, 1.75, z), 0.05, wood)
		K.beam(kit, Vector3(1.8, 0.75, z), Vector3(0.8, 1.75, z), 0.05, wood)
		K.beam(kit, Vector3(-1.8, 1.88, z), Vector3(-0.8, 2.85, z), 0.05, wood)
		K.beam(kit, Vector3(1.8, 1.88, z), Vector3(0.8, 2.85, z), 0.05, wood)
	# A window with glass and a flower box.
	K.sb(kit, Vector3(-0.45, 1.0, 0.2), Vector3(0.45, 1.65, 0.23), K.gw("#FFD98A"))
	K.sb(kit, Vector3(-0.02, 1.0, 0.23), Vector3(0.02, 1.65, 0.26), wood)
	K.sb(kit, Vector3(-0.5, 0.85, 0.2), Vector3(0.5, 1.0, 0.38), wood)
	for k: int in 5:
		kit.sphere(Vector3(-0.36 + 0.18 * float(k), 1.08, 0.3), 0.1, K.mt(["red", "yellow", "hot_pink", "red", "yellow"][k]), 5, 3, true)
	K.sb(kit, Vector3(-0.45, 1.0, -0.23), Vector3(0.45, 1.65, -0.2), K.gw("#FFD98A"))
	K.wall_posts(kit, 0.32, K.mt(STONE_D))


static func _roof_cone(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("stone"), K.mt("stone_warm"))
	kit.cylinder(Vector3(0.0, 3.0, 0.0), Vector3(0.0, 3.5, 0.0), 2.25, 2.1, 14, K.mt(STONE), true, true)
	K.torus(kit, Vector3(0.0, 3.5, 0.0), 2.1, 0.08, K.me("gold"), Vector3.UP, 14, 4)
	# Blue cone with lighter and darker slices.
	var prof: PackedVector2Array = PackedVector2Array([Vector2(2.4, 3.45), Vector2(2.0, 3.9), Vector2(0.0, 7.2)])
	var sc: PackedColorArray = PackedColorArray()
	for i: int in 12:
		sc.append(K.mt(ROYAL) if i % 2 == 0 else K.mt("#4D7CF0"))
	kit.lathe(Transform3D.IDENTITY, prof, 12, K.mt(ROYAL), false, 0.0, sc)
	for k: int in 12:
		var a: float = TAU * float(k) / 12.0 + 0.26
		kit.sphere(Vector3(cos(a) * 2.35, 3.5, sin(a) * 2.35), 0.1, K.me("gold"), 5, 3, true)
	kit.cylinder(Vector3(0.0, 7.1, 0.0), Vector3(0.0, 8.0, 0.0), 0.04, 0.03, 5, K.me("gold"), false, true)
	K.cloth(kit, Vector3(0.0, 7.95, 0.0), Vector3(0.9, 7.95, 0.0), 0.45, K.gl("red"), 0.05, true)
	kit.sphere(Vector3(0.0, 7.2, 0.0), 0.14, K.me("gold"), 7, 5, true)
	# Dormer window on the cone.
	kit.sphere(Vector3(0.0, 4.4, 1.35), 0.3, K.gw("#FFD98A"), 8, 6, true, Vector3(1.0, 1.3, 0.5))
	K.torus(kit, Vector3(0.0, 4.4, 1.38), 0.3, 0.05, K.me("gold"), Vector3.BACK, 8, 4)
	if not posts:
		K.roof_fit(kit, K.mt("stone"))


static func _roof_tile(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("stone"), K.mt("stone_warm"))
	# Matte and a little deep: a flat gloss slope lights up whole and goes pink.
	var cols: Array[Color] = [K.mt("#CC3A32"), K.mt("#D84A3E"), K.mt("#BC3030"), K.mt("#DE5A48")]
	var hx: float = 2.2
	var rz: float = 2.2
	var ridge: float = 4.5
	var slope_from: int = kit.cols.size()
	K.grid_quad(kit, Vector3(-hx, 3.0, rz), Vector3(hx, 3.0, rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), 7, 10, cols, Vector3(0.0, 1.0, 1.0), true, 0.012)
	K.grid_quad(kit, Vector3(-hx, 3.0, -rz), Vector3(hx, 3.0, -rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), 7, 10, cols, Vector3(0.0, 1.0, -1.0), true, 0.012)
	K.paint_shades(kit, slope_from, cols)
	K.underlay(kit, Vector3(-hx, 3.0, rz), Vector3(hx, 3.0, rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), K.mt("#9E2E36"), Vector3(0.0, 1.0, 1.0))
	K.underlay(kit, Vector3(-hx, 3.0, -rz), Vector3(hx, 3.0, -rz), Vector3(hx, ridge, 0.0), Vector3(-hx, ridge, 0.0), K.mt("#9E2E36"), Vector3(0.0, 1.0, -1.0))
	kit.tri_flat(Vector3(-hx, 3.0, rz), Vector3(-hx, 3.0, -rz), Vector3(-hx, ridge, 0.0), K.mt(PLASTER), Vector3.LEFT)
	kit.tri_flat(Vector3(hx, 3.0, rz), Vector3(hx, 3.0, -rz), Vector3(hx, ridge, 0.0), K.mt(PLASTER), Vector3.RIGHT)
	kit.cylinder(Vector3(-hx - 0.05, ridge + 0.03, 0.0), Vector3(hx + 0.05, ridge + 0.03, 0.0), 0.15, 0.15, 6, K.gl(PLASTER), true, true)
	# Chimney with a pot and a tiny gold weathervane.
	kit.block(Vector3(0.9, 3.6, -1.2), Vector3(1.5, 5.2, -0.6), K.mt(STONE), 0.04)
	kit.block(Vector3(0.85, 5.2, -1.25), Vector3(1.55, 5.35, -0.55), K.mt(STONE_L), 0.03)
	kit.cylinder(Vector3(1.2, 5.35, -0.9), Vector3(1.2, 5.75, -0.9), 0.18, 0.15, 7, K.gl("#E07A4E"), true, true)
	kit.cylinder(Vector3(-1.4, ridge, 0.0), Vector3(-1.4, ridge + 0.7, 0.0), 0.025, 0.025, 4, K.me("gold"), false, true)
	kit.sphere(Vector3(-1.4, ridge + 0.75, 0.0), 0.07, K.me("gold"), 5, 3, true)
	if not posts:
		K.roof_fit(kit, K.mt("stone"))


static func _banner(kit: MeshKit) -> void:
	kit.block(Vector3(-0.6, 0.0, -0.6), Vector3(0.6, 0.35, 0.6), K.mt(STONE), 0.05)
	kit.cylinder(Vector3(0.0, 0.35, 0.0), Vector3(0.0, 4.3, 0.0), 0.07, 0.05, 6, K.me("#8FA0C4"), true, true)
	kit.sphere(Vector3(0.0, 4.4, 0.0), 0.13, K.me("gold"), 8, 6, true)
	kit.cylinder(Vector3(0.0, 3.8, 0.0), Vector3(0.9, 3.8, 0.0), 0.04, 0.04, 5, K.me("gold"), true, true)
	K.cloth(kit, Vector3(0.0, 3.75, 0.0), Vector3(0.9, 3.75, 0.0), 2.0, K.gl(ROYAL), 0.05, true)
	K.star(kit, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.45, 2.85, 0.0)), 0.3, 0.05, K.me("gold"))
	K.sb(kit, Vector3(0.0, 3.5, -0.03), Vector3(0.9, 3.6, 0.03), K.me("gold"))
	# A second, small red pennant on top.
	K.cloth(kit, Vector3(0.0, 4.2, 0.0), Vector3(0.0, 4.2, -0.7), 0.3, K.gl("red"), 0.03, true)


static func _knight(kit: MeshKit) -> void:
	var steel: Color = K.me("#C4D0EA")
	kit.block(Vector3(-0.8, 0.0, -0.8), Vector3(0.8, 0.3, 0.8), K.mt(STONE_D), 0.05)
	kit.block(Vector3(-0.6, 0.3, -0.6), Vector3(0.6, 0.85, 0.6), K.mt(STONE), 0.05)
	kit.block(Vector3(-0.3, 0.45, 0.6), Vector3(0.3, 0.7, 0.63), K.me("gold"))
	for sx: float in [-0.22, 0.22]:
		kit.cylinder(Vector3(sx, 0.85, 0.0), Vector3(sx, 1.65, 0.0), 0.14, 0.12, 8, steel, true, true)
		kit.block(Vector3(sx - 0.15, 0.85, -0.1), Vector3(sx + 0.15, 0.98, 0.3), steel, 0.03)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.55, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.0), Vector2(0.46, 0.5), Vector2(0.4, 0.9), Vector2(0.0, 0.95)]), 10, steel, true)
	kit.sphere(Vector3(0.0, 2.75, 0.0), 0.28, steel, 10, 7, true)
	K.sb(kit, Vector3(-0.2, 2.7, 0.22), Vector3(0.2, 2.78, 0.3), K.mt("#2A3358"))
	kit.cylinder(Vector3(0.0, 3.0, 0.0), Vector3(0.0, 3.35, -0.1), 0.1, 0.04, 6, K.gl("red"), true, true)
	kit.sphere(Vector3(0.0, 3.3, -0.2), 0.14, K.gl("red"), 6, 4, true, Vector3(0.7, 1.0, 1.4))
	# Shield on one arm, sword planted in front.
	kit.sphere(Vector3(-0.5, 2.35, 0.0), 0.16, steel, 6, 4, true)
	kit.cylinder(Vector3(-0.45, 2.4, 0.0), Vector3(-0.55, 1.7, 0.2), 0.1, 0.09, 6, steel, true, true)
	var shield: Vector3 = Vector3(-0.7, 1.95, 0.35)
	kit.block(Vector3(shield.x - 0.08, shield.y - 0.5, shield.z - 0.35), Vector3(shield.x + 0.08, shield.y + 0.3, shield.z + 0.35), K.gl(ROYAL), 0.03)
	K.star(kit, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(shield.x - 0.1, shield.y, shield.z)), 0.22, 0.04, K.me("gold"))
	kit.cylinder(Vector3(0.45, 2.3, 0.1), Vector3(0.35, 1.75, 0.4), 0.09, 0.08, 6, steel, true, true)
	kit.cylinder(Vector3(0.35, 1.75, 0.55), Vector3(0.35, 0.85, 0.55), 0.05, 0.02, 4, K.me("#E6EEFF"), true, true)
	K.sb(kit, Vector3(0.2, 1.7, 0.5), Vector3(0.5, 1.78, 0.6), K.me("gold"))
	kit.sphere(Vector3(0.35, 1.9, 0.55), 0.08, K.me("gold"), 6, 4, true)


static func _well(kit: MeshKit) -> void:
	var sc: PackedColorArray = PackedColorArray()
	for i: int in 12:
		sc.append(K.mt(STONE) if i % 2 == 0 else K.mt(STONE_L))
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.45, 0.0), Vector2(1.4, 0.4), Vector2(1.4, 1.0), Vector2(1.5, 1.05), Vector2(1.5, 1.15), Vector2(0.95, 1.15)]), 12, K.mt(STONE), false, 0.0, sc)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)), PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.0, 0.0)]), 12, K.gl("#1488C8"), false)
	for k: int in 5:
		var a: float = float(k) * 1.2
		kit.sphere(Vector3(cos(a) * 1.5, 0.12, sin(a) * 1.5), 0.2, K.mt(STONE_D), 6, 4, false, Vector3(1.0, 0.7, 1.0))
	for sx: float in [-1.25, 1.25]:
		kit.cylinder(Vector3(sx, 1.1, 0.0), Vector3(sx, 3.2, 0.0), 0.11, 0.11, 6, K.mt(TIMBER), true, true)
	var cols: Array[Color] = [K.gl(TILE), K.gl("#EE6A58")]
	K.grid_quad(kit, Vector3(-1.6, 3.15, 1.1), Vector3(1.6, 3.15, 1.1), Vector3(1.6, 3.8, 0.0), Vector3(-1.6, 3.8, 0.0), 3, 7, cols, Vector3(0.0, 1.0, 1.0), true, 0.01)
	K.grid_quad(kit, Vector3(-1.6, 3.15, -1.1), Vector3(1.6, 3.15, -1.1), Vector3(1.6, 3.8, 0.0), Vector3(-1.6, 3.8, 0.0), 3, 7, cols, Vector3(0.0, 1.0, -1.0), true, 0.01)
	kit.tri_flat(Vector3(-1.6, 3.15, 1.1), Vector3(-1.6, 3.15, -1.1), Vector3(-1.6, 3.8, 0.0), K.mt(PLASTER), Vector3.LEFT)
	kit.tri_flat(Vector3(1.6, 3.15, 1.1), Vector3(1.6, 3.15, -1.1), Vector3(1.6, 3.8, 0.0), K.mt(PLASTER), Vector3.RIGHT)
	# Windlass with a crank, rope and bucket.
	kit.cylinder(Vector3(-1.25, 2.4, 0.0), Vector3(1.25, 2.4, 0.0), 0.12, 0.12, 8, K.mt(TIMBER), true, true)
	kit.cylinder(Vector3(1.25, 2.4, 0.0), Vector3(1.6, 2.4, 0.0), 0.04, 0.04, 4, K.me("#8FA0C4"), false, true)
	kit.cylinder(Vector3(1.6, 2.4, 0.0), Vector3(1.6, 2.0, 0.3), 0.04, 0.04, 4, K.me("#8FA0C4"), false, true)
	kit.sphere(Vector3(1.6, 1.95, 0.33), 0.08, K.gl("red"), 5, 3, true)
	kit.cylinder(Vector3(0.0, 2.4, 0.0), Vector3(0.0, 1.55, 0.0), 0.03, 0.03, 4, K.mt("#E0C48A"), false, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.22, 0.0), Vector2(0.28, 0.35), Vector2(0.0, 0.35)]), 8, K.mt(TIMBER), true)
	K.torus(kit, Vector3(0.0, 1.45, 0.0), 0.28, 0.025, K.me("#8FA0C4"), Vector3.UP, 8, 4)


static func _catapult(kit: MeshKit) -> void:
	var wood: Color = K.mt("#B07A4A")
	var dark: Color = K.mt(TIMBER)
	var iron: Color = K.me("#5A6894")
	# Two long runners and cross beams.
	for sx: float in [-1.4, 1.4]:
		K.sb(kit, Vector3(sx - 0.2, 0.55, -3.0), Vector3(sx + 0.2, 1.0, 3.2), dark)
	for z: float in [-2.6, -0.6, 1.4, 2.8]:
		K.sb(kit, Vector3(-1.6, 0.8, z - 0.15), Vector3(1.6, 1.15, z + 0.15), wood)
	# Wheels.
	for sx2: float in [-1.8, 1.8]:
		for sz: float in [-2.0, 2.2]:
			var st: int = kit.size()
			K.wheel(kit, Vector3.ZERO, 0.6, 0.2, wood, iron, 8)
			kit.transform_from(st, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx2, 0.6, sz)))
	# A frame of two uprights with a braced top.
	for sx3: float in [-1.0, 1.0]:
		K.beam(kit, Vector3(sx3 * 1.25, 1.0, -0.4), Vector3(sx3 * 0.8, 3.6, -0.2), 0.2, wood)
		K.beam(kit, Vector3(sx3 * 1.25, 1.0, 1.0), Vector3(sx3 * 0.8, 3.6, -0.2), 0.14, dark)
		K.beam(kit, Vector3(sx3 * 1.25, 1.0, -1.8), Vector3(sx3 * 0.8, 3.4, -0.3), 0.14, dark)
	kit.cylinder(Vector3(-1.3, 3.55, -0.2), Vector3(1.3, 3.55, -0.2), 0.14, 0.14, 8, iron, true, true)
	# The throwing arm, cocked back, with a spoon and a counterweight.
	var arm_a: Vector3 = Vector3(0.0, 3.55, -0.2)
	var arm_tail: Vector3 = Vector3(0.0, 2.0, 1.6)
	var arm_tip: Vector3 = Vector3(0.0, 5.7, -2.6)
	K.beam(kit, arm_tail, arm_tip, 0.17, wood)
	kit.sphere(arm_tip + Vector3(0.0, 0.1, -0.1), 0.5, dark, 8, 6, true, Vector3(1.0, 0.5, 1.0))
	kit.block(Vector3(-0.5, 1.5, 1.3), Vector3(0.5, 2.3, 1.9), iron, 0.06)
	# Ammunition stack and a red flag.
	for p: Vector3 in [Vector3(-2.3, 0.28, 3.0), Vector3(-1.8, 0.28, 3.3), Vector3(-2.05, 0.28, 2.7), Vector3(-2.05, 0.7, 3.0)]:
		kit.sphere(p, 0.3, K.mt("#B8BCD0"), 8, 6, true)
	kit.cylinder(Vector3(1.4, 1.0, -2.8), Vector3(1.4, 3.6, -2.8), 0.05, 0.04, 5, K.me("gold"), false, true)
	K.cloth(kit, Vector3(1.4, 3.55, -2.8), Vector3(1.4, 3.55, -2.0), 0.45, K.gl("red"), 0.06, true)
	# A bundle of rope on the winch.
	kit.cylinder(Vector3(-0.5, 1.2, 2.6), Vector3(0.5, 1.2, 2.6), 0.2, 0.2, 8, K.mt("#E0C48A"), true, true)
	kit.cylinder(Vector3(0.0, 1.2, 2.6), Vector3(0.0, 2.1, 1.7), 0.03, 0.03, 4, K.mt("#E0C48A"), false, true)


static func _poplar(kit: MeshKit) -> void:
	kit.cylinder(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 1.0, 0.0), 0.15, 0.1, 6, K.mt("trunk"), true, true)
	var blobs: Array[Array] = [[0.7, 0.62, "#1F8A4C"], [1.5, 0.7, "#2E9A52"], [2.4, 0.66, "#3FB34F"], [3.3, 0.55, "#4FC25A"], [4.1, 0.4, "#8FDD5A"]]
	for i: int in blobs.size():
		var b: Array = blobs[i]
		K.blob(kit, Vector3(0.0 + 0.08 * float(i % 2), 1.0 + float(b[0]), 0.0), float(b[1]), K.mt(str(b[2])), 400 + i, Vector3(0.9, 1.5, 0.9), 8, 5)
	kit.sphere(Vector3(0.0, 5.3, 0.0), 0.18, K.mt("#B6EE6A"), 6, 4, true, Vector3(1.0, 1.6, 1.0))


static func _apple_tree(kit: MeshKit) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.55, 0.0), Vector2(0.38, 0.35), Vector2(0.3, 1.2), Vector2(0.24, 2.0)]), 7, K.mt("#8A5A3C"), true)
	for pair: Array in [[Vector3(0.0, 1.7, 0.0), Vector3(0.9, 2.6, 0.2)], [Vector3(0.0, 1.9, 0.0), Vector3(-0.8, 2.7, -0.3)]]:
		kit.cylinder(pair[0], pair[1], 0.1, 0.06, 5, K.mt("#8A5A3C"), false, true)
	var blobs: Array[Array] = [
		[Vector3(0.0, 3.2, 0.0), 1.5, Vector3(1.2, 0.85, 1.2), "leaf"],
		[Vector3(1.2, 2.8, 0.4), 0.95, Vector3.ONE, "leaf_dark"],
		[Vector3(-1.1, 2.9, -0.3), 1.0, Vector3.ONE, "leaf"],
		[Vector3(0.1, 2.8, -1.2), 0.9, Vector3.ONE, "leaf_dark"],
		[Vector3(0.1, 4.0, 0.1), 1.0, Vector3(1.1, 0.8, 1.1), "leaf_mid"],
		[Vector3(-0.5, 4.2, -0.3), 0.6, Vector3.ONE, "leaf_light"],
	]
	for i: int in blobs.size():
		var b: Array = blobs[i]
		K.blob(kit, b[0], float(b[1]), K.mt(str(b[3])), 500 + i, b[2], 8, 5)
	# Apples and a few white blossoms.
	for k: int in 11:
		var a: float = float(k) * 2.4
		var y: float = 2.6 + 0.9 * sin(float(k) * 1.3)
		var rr: float = 1.35 - 0.4 * (y - 2.6)
		kit.sphere(Vector3(cos(a) * rr, y, sin(a) * rr), 0.14, K.gl("red") if k % 3 != 0 else K.gl("yellow"), 7, 5, true)
	for k2: int in 6:
		var a2: float = float(k2) * 1.1 + 0.4
		kit.sphere(Vector3(cos(a2) * 1.1, 3.9 + 0.2 * float(k2 % 2), sin(a2) * 1.1), 0.1, K.mt("white"), 5, 3, true)


const WP = preload("res://src/models/scenery/wall_parts.gd")


## The stone body of a gate or slit wall from x0 to x1, y0 to y1, 0.5 thick,
## with brick faces.
static func _stone(kit: MeshKit, x0: float, x1: float, y0: float, y1: float) -> void:
	kit.block(Vector3(x0, y0, -0.25), Vector3(x1, y1, 0.25), K.mt(STONE), 0.0)
	var cols: Array[Color] = [K.mt(STONE), K.mt(STONE_L), K.mt("#BCC5DE"), K.mt(STONE_L)]
	K.bricks(kit, x0, x1, y0, y1, 0.255, true, 0.7, 0.3, 0.04, cols)
	K.bricks(kit, x0, x1, y0, y1, -0.255, false, 0.7, 0.3, 0.04, cols)


## A gatehouse wall with a wide round arch (2.4 m, over a path): a raised
## portcullis, one oak door leaf ajar, merlons on top and a lantern each side.
## Open to the ground.
static func _wall_gate(kit: MeshKit) -> void:
	_stone(kit, -2.0, -1.2, 0.0, 2.45)
	_stone(kit, 1.2, 2.0, 0.0, 2.45)
	# Stone filling the corners above the round arch, front and back.
	for k: int in 6:
		var a0: float = PI * float(k) / 6.0
		var a1: float = PI * float(k + 1) / 6.0
		var p0: Vector2 = Vector2(cos(a0) * 1.2, 1.25 + sin(a0) * 1.2)
		var p1: Vector2 = Vector2(cos(a1) * 1.2, 1.25 + sin(a1) * 1.2)
		for zs: float in [0.256, -0.256]:
			kit.quad_flat(Vector3(p0.x, p0.y, zs), Vector3(p1.x, p1.y, zs), Vector3(p1.x, 2.45, zs), Vector3(p0.x, 2.45, zs), K.mt(STONE_L), Vector3(0.0, 0.0, signf(zs)))
	kit.block(Vector3(-2.0, 2.45, -0.32), Vector3(2.0, 2.6, 0.32), K.mt(STONE_L), 0.0)
	for i: int in 4:
		var x: float = -1.5 + 1.0 * float(i)
		kit.block(Vector3(x - 0.34, 2.6, -0.28), Vector3(x + 0.34, 3.0, 0.28), K.mt(STONE_L), 0.0)
	kit.arch(Transform3D(Basis.IDENTITY, Vector3.ZERO), 2.4, 2.45, 0.14, 0.6, K.mt(STONE_D), 8)
	# Portcullis raised into the arch: bars and a cross rail.
	for i2: int in 5:
		K.sb(kit, Vector3(-0.8 + 0.4 * float(i2) - 0.025, 1.95, -0.03), Vector3(-0.8 + 0.4 * float(i2) + 0.025, 2.2, 0.03), K.me("#4D5878"))
	K.sb(kit, Vector3(-1.0, 2.05, -0.05), Vector3(1.0, 2.1, 0.05), K.me("#4D5878"))
	# One oak leaf swung open against the wall, banded in iron.
	var yaw: Basis = Basis(Vector3.UP, -0.3)
	kit.box(Transform3D(yaw, Vector3(-0.72, 1.0, 0.43)), Vector3(0.5, 1.0, 0.04), K.mt(TIMBER), 0.0)
	kit.box(Transform3D(yaw, Vector3(-0.72, 0.45, 0.43)), Vector3(0.51, 0.05, 0.05), K.me("#4D5878"), 0.0)
	kit.box(Transform3D(yaw, Vector3(-0.72, 1.55, 0.43)), Vector3(0.51, 0.05, 0.05), K.me("#4D5878"), 0.0)
	for sd: float in [1.0, -1.0]:
		WP.lantern(kit, -1.6, 1.9, 0.25, sd, K.me("gold"), K.gw("orange"))
		WP.lantern(kit, 1.6, 1.9, 0.25, sd, K.me("gold"), K.gw("orange"))
	# Royal pennant on a merlon.
	kit.cylinder(Vector3(0.5, 3.0, 0.0), Vector3(0.5, 3.8, 0.0), 0.03, 0.03, 4, K.me("gold"), false, true)
	K.cloth(kit, Vector3(0.5, 3.75, 0.0), Vector3(0.5, 3.75, 0.4), 0.24, K.gl(ROYAL), 0.03, true)
	# The same glow along the underside of the arch, both faces.
	for k: int in 6:
		var a0: float = PI * float(k) / 6.0
		var a1: float = PI * float(k + 1) / 6.0
		for zs: float in [0.1, -0.1]:
			kit.quad_flat(Vector3(cos(a0) * 1.06, 1.25 + sin(a0) * 1.06, zs), Vector3(cos(a1) * 1.06, 1.25 + sin(a1) * 1.06, zs), Vector3(cos(a1) * 0.86, 1.25 + sin(a1) * 0.86, zs), Vector3(cos(a0) * 0.86, 1.25 + sin(a0) * 0.86, zs), K.gw("#FFE49A"), Vector3(0.0, 0.0, signf(zs)))
	WP.door_light(kit, 1.06, 1.25, K.gw("#FFE49A"), false, 0.1)
	K.wall_posts(kit, 0.35, K.mt(STONE_D))


## A wall with three arrow slits that glow at night and a blue shield with a
## gold star between the two near the middle.
static func _wall_slit(kit: MeshKit) -> void:
	_stone(kit, -2.0, 2.0, 0.0, 2.45)
	kit.block(Vector3(-2.0, 2.45, -0.32), Vector3(2.0, 2.6, 0.32), K.mt(STONE_L), 0.0)
	for i: int in 4:
		var x: float = -1.5 + 1.0 * float(i)
		kit.block(Vector3(x - 0.34, 2.6, -0.28), Vector3(x + 0.34, 3.0, 0.28), K.mt(STONE_L), 0.0)
	for sx: float in [-1.4, 1.4]:
		for zs: float in [1.0, -1.0]:
			var z0: float = 0.25 * zs
			var z1: float = 0.3 * zs
			var lo: float = minf(z0, z1)
			var hi: float = maxf(z0, z1)
			K.sb(kit, Vector3(sx - 0.16, 0.9, lo), Vector3(sx + 0.16, 2.05, hi), K.mt(STONE_D))
			K.sb(kit, Vector3(sx - 0.05, 1.0, lo), Vector3(sx + 0.05, 1.95, hi + 0.01 * zs), K.gw("orange"))
			K.sb(kit, Vector3(sx - 0.14, 1.38, lo), Vector3(sx + 0.14, 1.46, hi + 0.01 * zs), K.gw("orange"))
	# A shield in the middle on both faces.
	for zs2: float in [1.0, -1.0]:
		var zz: float = 0.28 * zs2
		var hint: Vector3 = Vector3(0.0, 0.0, zs2)
		kit.quad_flat(Vector3(-0.4, 1.7, zz), Vector3(0.4, 1.7, zz), Vector3(0.4, 1.0, zz), Vector3(-0.4, 1.0, zz), K.gl(ROYAL), hint)
		kit.tri_flat(Vector3(-0.4, 1.0, zz), Vector3(0.4, 1.0, zz), Vector3(0.0, 0.5, zz), K.gl(ROYAL), hint)
		K.star(kit, Transform3D(Basis(Vector3.UP, 0.0 if zs2 > 0.0 else PI), Vector3(0.0, 1.2, zz + 0.02 * zs2)), 0.26, 0.04, K.me("gold"))
	K.wall_posts(kit, 0.35, K.mt(STONE_D))


## A top trim: a low stone parapet with a corbel course and pennants on a
## string, standing on the wall below.
static func _edge_eave(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.34), Vector3(2.0, 0.2, 0.34), K.mt(STONE_D), 0.0)
	kit.block(Vector3(-2.0, 0.2, -0.24), Vector3(2.0, 0.48, 0.24), K.mt(STONE), 0.0)
	for i: int in 8:
		var x: float = -1.75 + 0.5 * float(i)
		kit.block(Vector3(x - 0.18, 0.48, -0.22), Vector3(x + 0.18, 0.85, 0.22), K.mt(STONE_L), 0.0)
	for sx: float in [-2.0, 2.0]:
		kit.cylinder(Vector3(sx, 0.48, 0.0), Vector3(sx, 1.0, 0.0), 0.03, 0.03, 4, K.me("gold"), false, true)
	var flags: PackedColorArray = PackedColorArray([K.gl(ROYAL), K.gl("red"), K.gl("#FFF6E5")])
	kit.bunting(Vector3(-2.0, 0.98, 0.0), Vector3(2.0, 0.98, 0.0), 0.15, 8, flags, 0.22)
