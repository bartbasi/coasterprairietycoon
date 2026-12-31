# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Classic fairground set: red and white stripes, sunny yellow, sky blue,
## strings of glowing bulbs. Walls are 3.0 tall, roofs sit on y = 3.0.

const K = preload("res://src/models/scenery/scenery_kit.gd")


## params "shadow" true on a clipped tree: the scenery view's shadow only
## copy (fewer sides, no bulbs or rim).
static func build(id: String, _style: ModelStyle, params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var posts: bool = bool(params.get("posts", true))
	var shade: bool = bool(params.get("shadow", false))
	match id:
		"fair_wall_canvas":
			_wall_canvas(kit)
		"fair_wall_plank":
			_wall_plank(kit)
		"fair_roof_canopy":
			_roof_canopy(kit, posts)
		"fair_roof_pennant":
			_roof_pennant(kit, posts)
		"fair_booth":
			_booth(kit)
		"fair_organ":
			_organ(kit)
		"fair_ticket_box":
			_ticket_box(kit)
		"fair_light_arch":
			_light_arch(kit)
		"fair_tree_ball":
			_tree_ball(kit, shade)
		"fair_tree_cone":
			_tree_cone(kit, shade)
		"fair_wall_door":
			_wall_door(kit)
		"fair_wall_window":
			_wall_window(kit)
		"fair_edge_valance":
			_edge_valance(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _wall_canvas(kit: MeshKit) -> void:
	for i: int in 8:
		var x0: float = -2.0 + 0.5 * float(i)
		var c: Color = K.mt("red") if i % 2 == 0 else K.mt("warm_white")
		K.sb(kit, Vector3(x0, 0.25, -0.07), Vector3(x0 + 0.5, 2.85, 0.07), c)
		# Scalloped flap hanging from the top band, on both faces.
		var fc: Color = K.mt("warm_white") if i % 2 == 0 else K.mt("red")
		for zf: float in [0.075, -0.075]:
			kit.tri_flat(Vector3(x0, 2.85, zf), Vector3(x0 + 0.5, 2.85, zf), Vector3(x0 + 0.25, 2.5, zf), fc, Vector3(0.0, 0.0, signf(zf)))
	K.sb(kit, Vector3(-2.0, 0.0, -0.12), Vector3(2.0, 0.25, 0.12), K.gl("sky"))
	kit.block(Vector3(-2.0, 2.85, -0.14), Vector3(2.0, 3.0, 0.14), K.gl("yellow"), 0.03)
	for sx: float in [-1.92, 1.92]:
		kit.cylinder(Vector3(sx, 0.0, 0.0), Vector3(sx, 2.95, 0.0), 0.1, 0.09, 8, K.gl("white"), true, true)
		kit.sphere(Vector3(sx, 3.02, 0.0), 0.13, K.me("gold"), 8, 5, true)
	for i2: int in 7:
		K.bulb(kit, Vector3(-1.5 + 0.5 * float(i2), 2.93, 0.17), 0.055, K.gw("warm_white"))
		K.bulb(kit, Vector3(-1.5 + 0.5 * float(i2), 2.93, -0.17), 0.055, K.gw("warm_white"))
	K.wall_posts(kit, 0.18, K.gl("red"))


static func _wall_plank(kit: MeshKit) -> void:
	var cols: Array[String] = ["coral", "yellow", "sky", "mint", "hot_pink"]
	for i: int in 16:
		var x0: float = -2.0 + 0.25 * float(i)
		var c: Color = K.gl(cols[i % cols.size()])
		K.sb(kit, Vector3(x0 + 0.01, 0.0, -0.09), Vector3(x0 + 0.24, 2.75, 0.09), c)
		for zf: float in [0.09, -0.09]:
			kit.tri_flat(Vector3(x0 + 0.01, 2.75, zf), Vector3(x0 + 0.24, 2.75, zf), Vector3(x0 + 0.125, 2.95, zf), c, Vector3(0.0, 0.0, signf(zf)))
	for y: float in [0.45, 1.9]:
		K.sb(kit, Vector3(-2.0, y, 0.09), Vector3(2.0, y + 0.14, 0.15), K.gl("warm_white"))
		K.sb(kit, Vector3(-2.0, y, -0.15), Vector3(2.0, y + 0.14, -0.09), K.gl("warm_white"))
	for sx: float in [-1.97, 1.97]:
		K.sb(kit, Vector3(sx - 0.07, 0.0, -0.16), Vector3(sx + 0.07, 3.0, 0.16), K.gl("navy"))
	for i2: int in 6:
		K.bulb(kit, Vector3(-1.6 + 0.64 * float(i2), 2.05, 0.2), 0.06, K.gw("yellow"))
	K.wall_posts(kit, 0.2, K.gl("red"))


## A square pyramid roof of stripes with a scalloped valance and a gold finial.
static func _roof_canopy(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.gl("warm_white"), K.gl("red"))
	var h: float = 2.15
	var y0: float = ROOF
	var apex: Vector3 = Vector3(0.0, 4.75, 0.0)
	var corners: Array[Vector3] = [Vector3(-h, y0, h), Vector3(h, y0, h), Vector3(h, y0, -h), Vector3(-h, y0, -h)]
	var k: int = 0
	for i: int in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var out: Vector3 = ((a + b) * 0.5 - Vector3(0.0, y0, 0.0)).normalized()
		for s: int in 6:
			var p: Vector3 = a.lerp(b, float(s) / 6.0)
			var q: Vector3 = a.lerp(b, float(s + 1) / 6.0)
			var c: Color = K.mt("red") if s % 2 == 0 else K.mt("warm_white")
			kit.tri_flat(apex, p, q, c, out + Vector3.UP * 0.6)
			var fc: Color = K.gl("warm_white") if s % 2 == 0 else K.gl("red")
			var tip: Vector3 = (p + q) * 0.5 + Vector3(0.0, -0.4, 0.0) + out * 0.12
			kit.tri_flat(p, q, tip, fc, out)
			kit.tri_flat(p, q, tip, fc, -out)
			K.bulb(kit, tip + Vector3(0.0, 0.05, 0.0) + out * 0.04, 0.06, K.gw("yellow"))
			k += 1
	K.sb(kit, Vector3(-h, y0 - 0.04, -h), Vector3(h, y0 + 0.01, h), K.mt("warm_white"))
	kit.cylinder(Vector3(0.0, 4.7, 0.0), Vector3(0.0, 5.35, 0.0), 0.05, 0.03, 5, K.me("gold"), false, true)
	kit.sphere(Vector3(0.0, 4.72, 0.0), 0.16, K.me("gold"), 8, 5, true)
	kit.tri_flat(Vector3(0.0, 5.3, 0.0), Vector3(0.0, 5.0, 0.0), Vector3(0.55, 5.15, 0.0), K.mt("coral"), Vector3.BACK)
	kit.tri_flat(Vector3(0.0, 5.3, 0.0), Vector3(0.0, 5.0, 0.0), Vector3(0.55, 5.15, 0.0), K.mt("coral"), Vector3.FORWARD)
	if not posts:
		K.roof_fit(kit, K.gl("warm_white"))


const ROOF: float = 3.0


## A low roof of sky and white panels under strings of pennants from a mast.
static func _roof_pennant(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.gl("warm_white"), K.gl("red"))
	var h: float = 2.15
	var y0: float = ROOF
	var mid: Vector3 = Vector3(0.0, 3.55, 0.0)
	var corners: Array[Vector3] = [Vector3(-h, y0, h), Vector3(h, y0, h), Vector3(h, y0, -h), Vector3(-h, y0, -h)]
	for i: int in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var out: Vector3 = ((a + b) * 0.5 - Vector3(0.0, y0, 0.0)).normalized()
		for s: int in 4:
			var p: Vector3 = a.lerp(b, float(s) / 4.0)
			var q: Vector3 = a.lerp(b, float(s + 1) / 4.0)
			kit.tri_flat(mid, p, q, K.mt("sky") if (s + i) % 2 == 0 else K.mt("warm_white"), out + Vector3.UP * 1.4)
	K.sb(kit, Vector3(-h, y0 - 0.05, -h), Vector3(h, y0 + 0.12, -h + 0.14), K.gl("royal"))
	K.sb(kit, Vector3(-h, y0 - 0.05, h - 0.14), Vector3(h, y0 + 0.12, h), K.gl("royal"))
	K.sb(kit, Vector3(-h, y0 - 0.05, -h), Vector3(-h + 0.14, y0 + 0.12, h), K.gl("royal"))
	K.sb(kit, Vector3(h - 0.14, y0 - 0.05, -h), Vector3(h, y0 + 0.12, h), K.gl("royal"))
	# Striped mast.
	for j: int in 8:
		var y: float = 3.5 + 0.25 * float(j)
		kit.cylinder(Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.25, 0.0), 0.07, 0.07, 6, K.gl("red") if j % 2 == 0 else K.gl("warm_white"), false, true)
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.75, -0.06)), 0.34, 0.12, K.me("gold"))
	var flags: Array[Color] = [K.mt("coral"), K.mt("yellow"), K.mt("sky"), K.mt("mint"), K.mt("hot_pink"), K.mt("orange")]
	for c: Vector3 in corners:
		K.bunting(kit, Vector3(0.0, 5.45, 0.0), Vector3(c.x * 0.97, 3.35, c.z * 0.97), 0.25, 6, flags, 0.5)
		K.bulb(kit, Vector3(c.x * 0.97, 3.3, c.z * 0.97), 0.1, K.gw("yellow"))
	if not posts:
		K.roof_fit(kit, K.gl("warm_white"))


static func _booth(kit: MeshKit) -> void:
	# Back wall and sides.
	kit.block(Vector3(-1.8, 0.0, -1.3), Vector3(1.8, 2.6, -1.1), K.gl("sky"), 0.03)
	K.sb(kit, Vector3(-1.8, 0.0, -1.3), Vector3(-1.6, 2.6, 1.2), K.gl("royal"))
	K.sb(kit, Vector3(1.6, 0.0, -1.3), Vector3(1.8, 2.6, 1.2), K.gl("royal"))
	# Counter with white stripes.
	kit.block(Vector3(-1.8, 0.0, 0.7), Vector3(1.8, 1.05, 1.2), K.gl("coral"), 0.04)
	for i: int in 4:
		var x: float = -1.5 + 1.0 * float(i)
		K.sb(kit, Vector3(x, 0.05, 1.2), Vector3(x + 0.3, 1.0, 1.23), K.gl("warm_white"))
	kit.block(Vector3(-1.9, 1.05, 0.65), Vector3(1.9, 1.15, 1.3), K.gl("warm_white"), 0.03)
	# Shelves of prizes: plush balls and a bear.
	K.sb(kit, Vector3(-1.5, 1.55, -1.1), Vector3(1.5, 1.62, -0.5), K.gl("warm_white"))
	K.sb(kit, Vector3(-1.5, 2.1, -1.1), Vector3(1.5, 2.17, -0.5), K.gl("warm_white"))
	var plush: Array[String] = ["pink", "yellow", "mint", "violet", "orange", "sky", "coral"]
	for i2: int in 6:
		kit.sphere(Vector3(-1.25 + 0.5 * float(i2), 1.82, -0.8), 0.22, K.mt(plush[i2 % plush.size()]), 6, 4, true)
		kit.sphere(Vector3(-1.0 + 0.5 * float(i2), 2.37, -0.8), 0.2, K.mt(plush[(i2 + 3) % plush.size()]), 6, 4, true)
	# Giant bear on the counter.
	var fur: Color = K.mt("#E0A66A")
	kit.sphere(Vector3(1.2, 1.55, 0.95), 0.34, fur, 9, 7, true, Vector3(1.0, 1.1, 0.9))
	kit.sphere(Vector3(1.2, 2.0, 0.95), 0.26, fur, 9, 7, true)
	kit.sphere(Vector3(1.06, 2.2, 0.95), 0.09, fur, 6, 4, true)
	kit.sphere(Vector3(1.34, 2.2, 0.95), 0.09, fur, 6, 4, true)
	kit.sphere(Vector3(1.2, 1.95, 1.17), 0.09, K.mt("warm_white"), 6, 4, true)
	kit.sphere(Vector3(1.2, 1.99, 1.25), 0.035, K.mt("navy"), 5, 3, true)
	kit.cylinder(Vector3(0.95, 1.5, 1.0), Vector3(0.75, 1.3, 1.1), 0.09, 0.08, 5, fur, false, true)
	kit.cylinder(Vector3(1.45, 1.5, 1.0), Vector3(1.65, 1.3, 1.1), 0.09, 0.08, 5, fur, false, true)
	# Striped awning with a scalloped front edge.
	var a0: Vector3 = Vector3(-1.95, 2.95, -1.25)
	var a1: Vector3 = Vector3(1.95, 2.95, -1.25)
	var f0: Vector3 = Vector3(-1.95, 2.45, 1.55)
	var f1: Vector3 = Vector3(1.95, 2.45, 1.55)
	for s: int in 8:
		var t0: float = float(s) / 8.0
		var t1: float = float(s + 1) / 8.0
		var c: Color = K.gl("red") if s % 2 == 0 else K.gl("warm_white")
		kit.quad_flat(a0.lerp(a1, t0), a0.lerp(a1, t1), f0.lerp(f1, t1), f0.lerp(f1, t0), c, Vector3.UP)
		kit.quad_flat(a0.lerp(a1, t0), a0.lerp(a1, t1), f0.lerp(f1, t1), f0.lerp(f1, t0), c, Vector3.DOWN)
		var tip: Vector3 = f0.lerp(f1, (t0 + t1) * 0.5) + Vector3(0.0, -0.3, 0.0)
		var fc: Color = K.gl("warm_white") if s % 2 == 0 else K.gl("red")
		kit.tri_flat(f0.lerp(f1, t0), f0.lerp(f1, t1), tip, fc, Vector3.BACK)
		kit.tri_flat(f0.lerp(f1, t0), f0.lerp(f1, t1), tip, fc, Vector3.FORWARD)
		K.bulb(kit, tip + Vector3(0.0, 0.05, 0.05), 0.06, K.gw("yellow"))
	for px: float in [-1.85, 1.85]:
		kit.cylinder(Vector3(px, 0.0, 1.45), Vector3(px, 2.5, 1.45), 0.08, 0.08, 6, K.gl("warm_white"), true, true)
	# Sign board with a star.
	kit.block(Vector3(-1.1, 3.0, -1.35), Vector3(1.1, 3.55, -1.15), K.gl("yellow"), 0.04)
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(-0.7, 3.28, -1.12)), 0.2, 0.06, K.gl("red"))
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.28, -1.12)), 0.2, 0.06, K.gl("royal"))
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.7, 3.28, -1.12)), 0.2, 0.06, K.gl("red"))


static func _organ(kit: MeshKit) -> void:
	# Wagon body and wheels.
	kit.block(Vector3(-1.7, 0.55, -0.9), Vector3(1.7, 1.35, 0.9), K.gl("red"), 0.05)
	K.sb(kit, Vector3(-1.72, 0.9, -0.92), Vector3(1.72, 1.0, 0.92), K.gl("yellow"))
	kit.block(Vector3(-1.5, 1.35, -0.8), Vector3(1.5, 1.45, 0.8), K.gl("warm_white"), 0.03)
	for sx: float in [-1.0, 1.0]:
		K.wheel(kit, Vector3(sx, 0.5, 1.0), 0.5, 0.14, K.gl("royal"), K.me("gold"), 6)
		K.wheel(kit, Vector3(sx, 0.5, -1.0), 0.5, 0.14, K.gl("royal"), K.me("gold"), 6)
	# Organ front: backboard, pipes, arch.
	kit.block(Vector3(-1.4, 1.45, -0.7), Vector3(1.4, 3.0, -0.5), K.gl("sky"), 0.04)
	var heights: Array[float] = [1.3, 1.7, 2.0, 1.6, 2.4, 1.6, 2.0, 1.7, 1.3]
	for i: int in 9:
		var x: float = -1.15 + 0.29 * float(i)
		var hgt: float = heights[i] * 0.85
		kit.cylinder(Vector3(x, 1.45, -0.2), Vector3(x, 1.45 + hgt, -0.2), 0.11, 0.11, 8, K.me("gold"), true, true)
		kit.cylinder(Vector3(x, 1.45 + hgt * 0.5, -0.2), Vector3(x, 1.45 + hgt * 0.5 + 0.03, -0.2), 0.125, 0.125, 8, K.me("warm_white"), false, true)
	# Gilded arch and top ornament.
	K.torus(kit, Vector3(0.0, 2.7, -0.45), 1.3, 0.07, K.me("gold"), Vector3.BACK, 16, 5)
	for j: int in 9:
		var a: float = PI * float(j) / 8.0
		K.bulb(kit, Vector3(cos(a) * 1.3, 2.7 + sin(a) * 1.3, -0.4), 0.075, K.gw("yellow") if j % 2 == 0 else K.gw("coral"))
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.35, -0.55)), 0.3, 0.1, K.me("gold"))
	# Two painted figures with drums at the sides.
	for sx2: float in [-1.55, 1.55]:
		kit.cylinder(Vector3(sx2, 1.45, 0.1), Vector3(sx2, 2.0, 0.1), 0.2, 0.17, 8, K.gl("mint"), true, true)
		kit.sphere(Vector3(sx2, 2.2, 0.1), 0.16, K.mt("#F2C9A0"), 8, 6, true)
		kit.cylinder(Vector3(sx2, 2.3, 0.1), Vector3(sx2, 2.65, 0.1), 0.14, 0.1, 8, K.gl("red"), true, true)


static func _ticket_box(kit: MeshKit) -> void:
	kit.block(Vector3(-0.8, 0.0, -0.7), Vector3(0.8, 2.3, 0.7), K.gl("sky"), 0.05)
	kit.block(Vector3(-0.85, 0.0, -0.75), Vector3(0.85, 0.3, 0.75), K.gl("royal"), 0.04)
	# Glass window with a counter shelf.
	K.sb(kit, Vector3(-0.5, 1.15, 0.7), Vector3(0.5, 1.95, 0.73), K.gs("#BDEBFF"))
	kit.block(Vector3(-0.62, 1.05, 0.7), Vector3(0.62, 1.17, 0.95), K.gl("warm_white"), 0.02)
	for s: float in [-0.56, 0.56]:
		K.sb(kit, Vector3(s - 0.04, 1.15, 0.7), Vector3(s + 0.04, 1.97, 0.76), K.gl("warm_white"))
	K.sb(kit, Vector3(-0.6, 1.95, 0.7), Vector3(0.6, 2.02, 0.76), K.gl("warm_white"))
	# Striped roof with a ticket shaped sign.
	for i: int in 6:
		var x: float = -0.95 + 0.317 * float(i)
		var c: Color = K.gl("red") if i % 2 == 0 else K.gl("warm_white")
		kit.quad_flat(Vector3(x, 2.3, -0.8), Vector3(x + 0.317, 2.3, -0.8), Vector3(x + 0.317, 2.65, 0.0), Vector3(x, 2.65, 0.0), c, Vector3(0.0, 1.0, -0.5))
		kit.quad_flat(Vector3(x, 2.3, 0.85), Vector3(x + 0.317, 2.3, 0.85), Vector3(x + 0.317, 2.65, 0.0), Vector3(x, 2.65, 0.0), c, Vector3(0.0, 1.0, 0.5))
	kit.block(Vector3(-0.55, 2.7, -0.08), Vector3(0.55, 3.15, 0.08), K.gl("yellow"), 0.03)
	K.sb(kit, Vector3(-0.45, 2.78, 0.08), Vector3(0.45, 2.84, 0.1), K.gl("red"))
	K.sb(kit, Vector3(-0.45, 2.98, 0.08), Vector3(0.2, 3.04, 0.1), K.gl("red"))
	kit.sphere(Vector3(-0.55, 2.92, 0.0), 0.1, K.mt("sky"), 6, 4, true)
	kit.sphere(Vector3(0.55, 2.92, 0.0), 0.1, K.mt("sky"), 6, 4, true)
	for i2: int in 5:
		K.bulb(kit, Vector3(-0.8 + 0.4 * float(i2), 2.28, 0.88), 0.06, K.gw("yellow"))


static func _light_arch(kit: MeshKit) -> void:
	for sx: float in [-1.6, 1.6]:
		for j: int in 6:
			var y: float = 0.5 * float(j)
			kit.cylinder(Vector3(sx, y, 0.0), Vector3(sx, y + 0.5, 0.0), 0.26, 0.26, 10, K.gl("red") if j % 2 == 0 else K.gl("warm_white"), false, true)
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0.0), Vector2(0.3, 0.25), Vector2(0.0, 0.25)]), 10, K.gl("royal"), true)
		kit.sphere(Vector3(sx, 3.1, 0.0), 0.24, K.me("gold"), 8, 5, true)
	var tube_pts: PackedVector3Array = PackedVector3Array()
	for j2: int in 13:
		var a: float = PI * float(j2) / 12.0
		tube_pts.append(Vector3(-cos(a) * 1.6, 3.1 + sin(a) * 1.35, 0.0))
	K.path_tube(kit, tube_pts, 0.15, 0.15, K.me("gold"), 6)
	var cols: Array[Color] = [K.gw("yellow"), K.gw("coral"), K.gw("sky"), K.gw("mint"), K.gw("hot_pink")]
	for j3: int in 15:
		var a2: float = PI * (float(j3) + 0.5) / 15.0
		K.bulb(kit, Vector3(-cos(a2) * 1.6, 3.1 + sin(a2) * 1.35, 0.15), 0.13, cols[j3 % cols.size()])
		K.bulb(kit, Vector3(-cos(a2) * 1.6, 3.1 + sin(a2) * 1.35, -0.15), 0.13, cols[(j3 + 2) % cols.size()])
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.9, -0.08)), 0.38, 0.16, K.me("gold"))


## shade: the shadow only copy, eight sides and no rim.
static func _tub(kit: MeshKit, r: float, shade: bool = false) -> void:
	if shade:
		kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(r * 0.8, 0.0), Vector2(r * 1.05, 0.7), Vector2(0.0, 0.7)]), 8, K.gl("red"), true)
		return
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(r * 0.8, 0.0), Vector2(r, 0.6), Vector2(r * 1.05, 0.7), Vector2(0.0, 0.7)]), 10, K.gl("red"), true)
	K.torus(kit, Vector3(0.0, 0.5, 0.0), r * 0.97, 0.05, K.me("gold"), Vector3.UP, 12, 4)


## shade: the shadow only copy (see build()).
static func _tree_ball(kit: MeshKit, shade: bool = false) -> void:
	_tub(kit, 0.62, shade)
	kit.cylinder(Vector3(0.0, 0.6, 0.0), Vector3(0.0, 1.5, 0.0), 0.09, 0.07, 3 if shade else 6, K.mt("trunk"), not shade, true)
	var c: Vector3 = Vector3(0.0, 2.35, 0.0)
	if shade:
		kit.sphere(c, 0.95, K.mt("leaf"), 8, 5, true)
		return
	kit.sphere(c, 0.95, K.mt("leaf"), 12, 8, true)
	for i: int in 16:
		var y: float = 1.0 - 2.0 * (float(i) + 0.5) / 16.0
		var rr: float = sqrt(1.0 - y * y)
		var a: float = float(i) * 2.399
		K.bulb(kit, c + Vector3(cos(a) * rr, y, sin(a) * rr) * 0.97, 0.07, K.gw("yellow") if i % 2 == 0 else K.gw("hot_pink"))


## shade: the shadow only copy (see build()).
static func _tree_cone(kit: MeshKit, shade: bool = false) -> void:
	_tub(kit, 0.62, shade)
	kit.cylinder(Vector3(0.0, 0.6, 0.0), Vector3(0.0, 1.1, 0.0), 0.09, 0.07, 3 if shade else 6, K.mt("trunk"), not shade, true)
	if shade:
		kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)), PackedVector2Array([Vector2(0.95, 0.0), Vector2(0.9, 0.2), Vector2(0.0, 2.7)]), 8, K.mt("leaf_dark"), true)
		K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.8, -0.04)), 0.26, 0.08, K.me("gold"))
		return
	var st: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.95, 0.0), Vector2(0.9, 0.2), Vector2(0.0, 2.7)]), 12, K.mt("leaf_dark"), true)
	kit.grade_from(st, 0.9, 3.6, K.sh(K.mt("leaf_dark"), -0.25), K.sh(K.mt("leaf_mid"), 0.1))
	for i: int in 14:
		var t: float = float(i) / 14.0
		var a: float = t * TAU * 2.5
		var rr: float = 0.88 * (1.0 - t) + 0.02
		K.bulb(kit, Vector3(cos(a) * rr * 1.03, 1.15 + t * 2.35, sin(a) * rr * 1.03), 0.07, K.gw("sky") if i % 2 == 0 else K.gw("yellow"))
	K.star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.8, -0.04)), 0.26, 0.08, K.me("gold"))


const WP = preload("res://src/models/scenery/wall_parts.gd")


## Stripe columns of the canvas wall from x0 to x1 (0.4 wide each), y0 to y1.
static func _stripes(kit: MeshKit, x0: float, x1: float, y0: float, y1: float, first: int) -> void:
	var n: int = int(roundf((x1 - x0) / 0.4))
	for i: int in n:
		var c: Color = K.mt("red") if (i + first) % 2 == 0 else K.mt("warm_white")
		K.sb(kit, Vector3(x0 + 0.4 * float(i), y0, -0.07), Vector3(x0 + 0.4 * float(i + 1), y1, 0.07), c)


## A canvas wall with a wide tent door (2.4 m, over a path): tied back flaps, a
## scalloped valance, gold poles and a lantern each side. Open to the ground.
static func _wall_door(kit: MeshKit) -> void:
	_stripes(kit, -2.0, -1.2, 0.25, 2.85, 0)
	_stripes(kit, 1.2, 2.0, 0.25, 2.85, 0)
	_stripes(kit, -1.2, 1.2, 2.45, 2.85, 1)
	K.sb(kit, Vector3(-2.0, 0.0, -0.12), Vector3(-1.2, 0.25, 0.12), K.gl("sky"))
	K.sb(kit, Vector3(1.2, 0.0, -0.12), Vector3(2.0, 0.25, 0.12), K.gl("sky"))
	kit.block(Vector3(-2.0, 2.85, -0.14), Vector3(2.0, 3.0, 0.14), K.gl("yellow"), 0.0)
	for sx: float in [-1.2, 1.2]:
		K.sb(kit, Vector3(sx - 0.06, 0.0, -0.1), Vector3(sx + 0.06, 2.45, 0.1), K.me("gold"))
		var s: float = signf(sx)
		# A flap tied back at the pole: wide at the top, a point at the tie.
		for zs: float in [0.11, -0.11]:
			kit.tri_flat(Vector3(sx, 2.45, zs), Vector3(sx - s * 0.6, 2.45, zs), Vector3(sx, 1.0, zs), K.gl("sky"), Vector3(0.0, 0.0, signf(zs)))
		kit.sphere(Vector3(sx - s * 0.03, 1.0, 0.0), 0.1, K.me("gold"), 5, 3, true)
	# Scalloped valance over the opening, front and back.
	for i: int in 12:
		var x: float = -1.2 + 0.2 * float(i)
		var c: Color = K.gl("red") if i % 2 == 0 else K.gl("warm_white")
		for zs: float in [0.145, -0.145]:
			kit.tri_flat(Vector3(x, 2.45, zs), Vector3(x + 0.2, 2.45, zs), Vector3(x + 0.1, 2.22, zs), c, Vector3(0.0, 0.0, signf(zs)))
		if i % 2 == 0:
			for zs2: float in [0.17, -0.17]:
				K.bulb(kit, Vector3(x + 0.1, 2.2, zs2), 0.045, K.gw("warm_white"))
	for sd: float in [1.0, -1.0]:
		WP.lantern(kit, -1.6, 2.0, 0.07, sd, K.me("gold"), K.gw("warm_white"))
		WP.lantern(kit, 1.6, 2.0, 0.07, sd, K.me("gold"), K.gw("warm_white"))
	WP.door_light(kit, 1.14, 2.35, K.gw("#FFE49A"), true, 0.1)
	K.wall_posts(kit, 0.18, K.gl("red"))


## A canvas wall with a ticket window: a lit pane, a yellow sill, a striped
## awning and a row of bulbs under it.
static func _wall_window(kit: MeshKit) -> void:
	_stripes(kit, -2.0, -0.8, 0.25, 2.85, 0)
	_stripes(kit, 0.8, 2.0, 0.25, 2.85, 1)
	_stripes(kit, -0.8, 0.8, 0.25, 0.95, 1)
	_stripes(kit, -0.8, 0.8, 2.1, 2.85, 1)
	K.sb(kit, Vector3(-2.0, 0.0, -0.12), Vector3(2.0, 0.25, 0.12), K.gl("sky"))
	kit.block(Vector3(-2.0, 2.85, -0.14), Vector3(2.0, 3.0, 0.14), K.gl("yellow"), 0.0)
	WP.lit_pane(kit, -0.8, 0.8, 0.95, 2.1, 0.05, K.gw("#FFE3A0"), K.gl("white"))
	WP.frame(kit, -0.8, 0.8, 0.95, 2.1, 0.09, 0.07, K.gl("yellow"))
	for sd: float in [1.0, -1.0]:
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, 0.0 if sd > 0.0 else PI), Vector3(0.0, 2.3, 0.1 * sd))
		kit.awning(xf, 1.9, 0.4, 0.25, 4, K.gl("red"), K.gl("warm_white"))
		for i: int in (5 if sd > 0.0 else 0):
			K.bulb(kit, Vector3(-0.7 + 0.35 * float(i), 2.0, 0.2 * sd), 0.045, K.gw("warm_white"))
	K.wall_posts(kit, 0.18, K.gl("red"))


## A top trim: a row of striped canvas peaks with a bulb on each tip.
static func _edge_valance(kit: MeshKit) -> void:
	K.sb(kit, Vector3(-2.0, 0.0, -0.13), Vector3(2.0, 0.14, 0.13), K.gl("navy"))
	for i: int in 10:
		var x: float = -2.0 + 0.4 * float(i)
		var c: Color = K.gl("red") if i % 2 == 0 else K.gl("warm_white")
		K.sb(kit, Vector3(x, 0.14, -0.06), Vector3(x + 0.4, 0.45, 0.06), c)
		for zs: float in [0.065, -0.065]:
			kit.tri_flat(Vector3(x, 0.45, zs), Vector3(x + 0.4, 0.45, zs), Vector3(x + 0.2, 0.8, zs), c, Vector3(0.0, 0.0, signf(zs)))
		K.bulb(kit, Vector3(x + 0.2, 0.84, 0.0), 0.07, K.gw("yellow"))
	for sx: float in [-2.0, 2.0]:
		K.sb(kit, Vector3(sx - 0.1, 0.0, -0.1), Vector3(sx + 0.1, 0.55, 0.1), K.gl("red"))
