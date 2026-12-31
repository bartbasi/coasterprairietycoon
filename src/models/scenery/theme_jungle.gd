# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Jungle ruins set: mossy green grey stone, gold inlay, deep leaf green, bright
## orange and pink flowers, bamboo. Walls are 3.0 tall, roofs sit on y = 3.0.

const K = preload("res://src/models/scenery/scenery_kit.gd")
const STONE: String = "#A9BFA0"
const STONE_D: String = "#84A28A"
const STONE_L: String = "#C6D6B8"
const MOSS: String = "#4FB05A"
const BAMBOO: String = "#C9D45A"
const LEAF_D: String = "#1F8A4C"
const LEAF_M: String = "#3FB34F"
const LEAF_L: String = "#8FDD5A"


static func build(id: String, _style: ModelStyle, params: Dictionary = {}) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var posts: bool = bool(params.get("posts", true))
	match id:
		"jungle_wall_carved":
			_wall_carved(kit)
		"jungle_wall_vines":
			_wall_vines(kit)
		"jungle_roof_slab":
			_roof_slab(kit, posts)
		"jungle_roof_leaf":
			_roof_leaf(kit, posts)
		"jungle_stone_head":
			_stone_head(kit)
		"jungle_pillar":
			_pillar(kit)
		"jungle_bridge_post":
			_bridge_post(kit)
		"jungle_waterfall_rock":
			_waterfall(kit)
		"jungle_banyan":
			_banyan(kit)
		"jungle_fern_palm":
			_fern_palm(kit)
		"jungle_wall_door":
			_wall_door(kit)
		"jungle_wall_window":
			_wall_window(kit)
		"jungle_edge_lintel":
			_edge_lintel(kit)
		_:
			return null
	return ContentUtil.finish(result, kit)


static func _blocks(kit: MeshKit, half_t: float, y1: float) -> void:
	kit.block(Vector3(-2.0, 0.0, -half_t), Vector3(2.0, y1, half_t), K.mt(STONE_D), 0.05)
	var cols: Array[Color] = [K.mt(STONE), K.mt(STONE_L), K.mt("#96AE92"), K.mt(STONE)]
	K.bricks(kit, -2.0, 2.0, 0.0, y1, half_t + 0.005, true, 0.8, 0.5, 0.05, cols)
	K.bricks(kit, -2.0, 2.0, 0.0, y1, -half_t - 0.005, false, 0.8, 0.5, 0.05, cols)


static func _wall_carved(kit: MeshKit) -> void:
	_blocks(kit, 0.28, 2.5)
	kit.block(Vector3(-2.02, 2.5, -0.34), Vector3(2.02, 3.0, 0.34), K.mt(STONE_L), 0.06)
	# A carved band: zigzag blocks with gold inlay in the middle of each step.
	for i: int in 10:
		var x: float = -1.8 + 0.4 * float(i)
		var y: float = 1.3 + (0.2 if i % 2 == 0 else 0.0)
		K.sb(kit, Vector3(x - 0.15, y, 0.28), Vector3(x + 0.15, y + 0.3, 0.34), K.mt(STONE_L))
		K.sb(kit, Vector3(x - 0.05, y + 0.1, 0.34), Vector3(x + 0.05, y + 0.2, 0.36), K.me("gold"))
		K.sb(kit, Vector3(x - 0.15, y, -0.34), Vector3(x + 0.15, y + 0.3, -0.28), K.mt(STONE_L))
		K.sb(kit, Vector3(x - 0.05, y + 0.1, -0.36), Vector3(x + 0.05, y + 0.2, -0.34), K.me("gold"))
	# Moss on top and a couple of hanging leaves.
	for j: int in 4:
		K.blob(kit, Vector3(-1.5 + 1.0 * float(j), 3.0, 0.1 * float(j % 2)), 0.32, K.mt(MOSS), 90 + j, Vector3(1.6, 0.6, 1.0), 6, 4, 0.1, -0.2, 0.1)
	K.frond(kit, Vector3(-0.2, 2.95, 0.34), Vector3(0.0, 0.0, 1.0), 0.4, 0.14, -0.2, 0.5, K.mt(LEAF_M), K.mt(LEAF_L), 3)
	K.wall_posts(kit, 0.35, K.mt(STONE_D))


static func _wall_vines(kit: MeshKit) -> void:
	_blocks(kit, 0.25, 2.8)
	kit.block(Vector3(-2.02, 2.8, -0.3), Vector3(2.02, 3.0, 0.3), K.mt(STONE_D), 0.05)
	for i: int in 6:
		var x: float = -1.7 + 0.68 * float(i)
		for zs: float in [1.0, -1.0]:
			var top: float = 3.0
			var len: float = 1.6 + 0.35 * float((i * 3) % 4)
			var pts: PackedVector3Array = PackedVector3Array([Vector3(x, top, zs * 0.27), Vector3(x + 0.06, top - len * 0.4, zs * 0.31), Vector3(x - 0.04, top - len * 0.75, zs * 0.3), Vector3(x + 0.03, top - len, zs * 0.3)])
			K.path_tube(kit, pts, 0.035, 0.02, K.mt("#2F8F46"), 4)
			for k: int in 2:
				var t: float = 0.3 + 0.35 * float(k)
				var p: Vector3 = pts[0].lerp(pts[3], t)
				kit.sphere(p + Vector3(0.1 * float((k + i) % 2 * 2 - 1), 0.0, zs * 0.05), 0.12, K.mt(LEAF_M) if (i + k) % 2 == 0 else K.mt(LEAF_L), 5, 3, true, Vector3(1.0, 0.6, 1.0))
		if i % 3 == 0:
			kit.sphere(Vector3(x + 0.03, 1.4 + 0.2 * float(i % 2), 0.32), 0.1, K.mt("orange"), 5, 3, true)
			kit.sphere(Vector3(x + 0.03, 1.4 + 0.2 * float(i % 2), -0.32), 0.1, K.mt("hot_pink"), 5, 3, true)
	for j: int in 3:
		K.blob(kit, Vector3(-1.3 + 1.3 * float(j), 3.0, 0.0), 0.34, K.mt(MOSS), 40 + j, Vector3(1.7, 0.6, 1.0), 6, 4, 0.1, -0.2, 0.1)
	K.wall_posts(kit, 0.35, K.mt(STONE_D))


static func _roof_slab(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("trunk"), K.mt("leaf_dark"))
	var layers: Array[Vector3] = [Vector3(2.15, 3.0, 3.35), Vector3(1.75, 3.35, 3.7), Vector3(1.3, 3.7, 4.05)]
	for i: int in layers.size():
		var l: Vector3 = layers[i]
		kit.block(Vector3(-l.x, l.y, -l.x), Vector3(l.x, l.z, l.x), K.mt(STONE) if i % 2 == 0 else K.mt(STONE_L), 0.06)
		# Gold studs on the front edge of each slab.
		for k: int in 4:
			var sx: float = -l.x + 0.3 + (2.0 * l.x - 0.6) * float(k) / 3.0
			kit.sphere(Vector3(sx, (l.y + l.z) * 0.5, l.x + 0.02), 0.06, K.me("gold"), 5, 3, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.05, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.9, 0.0), Vector2(0.55, 0.5), Vector2(0.0, 0.9)]), 4, K.mt(STONE_D), false, PI * 0.25)
	kit.sphere(Vector3(0.0, 5.0, 0.0), 0.16, K.me("gold"), 7, 5, true)
	for j: int in 5:
		var a: float = float(j) * 1.3
		K.blob(kit, Vector3(cos(a) * 1.7, 3.4 + 0.0, sin(a) * 1.7), 0.35, K.mt(MOSS), 60 + j, Vector3(1.4, 0.55, 1.4), 6, 4, 0.1, -0.2, 0.1)
	for v: int in 4:
		var vx: float = -1.6 + 1.1 * float(v)
		var pts: PackedVector3Array = PackedVector3Array([Vector3(vx, 3.3, 2.2), Vector3(vx + 0.05, 2.9, 2.28), Vector3(vx - 0.03, 2.5, 2.25)])
		K.path_tube(kit, pts, 0.03, 0.02, K.mt("#2F8F46"), 4)
		kit.sphere(pts[2], 0.1, K.mt(LEAF_L), 5, 3, true, Vector3(1.0, 0.6, 1.0))
	if not posts:
		K.roof_fit(kit, K.mt("trunk"))


static func _roof_leaf(kit: MeshKit, posts: bool = true) -> void:
	if posts:
		K.roof_posts(kit, K.mt("trunk"), K.mt("leaf_dark"))
	# Bamboo rim and rafters.
	for s: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(-2.1, 3.0, s * 2.1), Vector3(2.1, 3.0, s * 2.1), 0.1, 0.1, 6, K.gl(BAMBOO), true, true)
		kit.cylinder(Vector3(s * 2.1, 3.0, -2.1), Vector3(s * 2.1, 3.0, 2.1), 0.1, 0.1, 6, K.gl(BAMBOO), true, true)
	var top: Vector3 = Vector3(0.0, 4.5, 0.0)
	for ring: int in 2:
		for k: int in 8:
			var a: float = TAU * float(k) / 8.0 + float(ring) * 0.39
			var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
			var start: Vector3 = top + d * (0.2 if ring == 0 else 0.5) - Vector3(0.0, 0.25 * float(ring), 0.0)
			var len: float = 2.3 if ring == 0 else 1.8
			K.frond(kit, start, d, len, 0.5, 0.3, 1.3 if ring == 0 else 0.9, K.mt(LEAF_D) if k % 2 == 0 else K.mt(LEAF_M), K.mt(LEAF_L), 4)
	kit.sphere(top + Vector3(0.0, 0.1, 0.0), 0.35, K.mt(LEAF_M), 8, 5, true)
	for fk: int in 3:
		var fa: float = float(fk) * 2.1
		kit.sphere(top + Vector3(cos(fa) * 0.3, 0.45, sin(fa) * 0.3), 0.12, K.mt("orange"), 5, 3, true)
	if not posts:
		K.roof_fit(kit, K.mt("trunk"))


static func _stone_head(kit: MeshKit) -> void:
	var st: Color = K.mt(STONE)
	var dk: Color = K.mt(STONE_D)
	kit.block(Vector3(-1.6, 0.0, -1.2), Vector3(1.6, 0.5, 1.2), dk, 0.08)
	# Big head block with a heavy brow, nose, cheeks, mouth.
	kit.block(Vector3(-1.3, 0.5, -1.0), Vector3(1.3, 3.2, 1.0), st, 0.2, 1)
	kit.block(Vector3(-1.2, 2.3, 0.9), Vector3(1.2, 2.65, 1.25), K.mt(STONE_L), 0.1)
	for ex: float in [-0.62, 0.62]:
		kit.block(Vector3(ex - 0.3, 1.85, 0.9), Vector3(ex + 0.3, 2.3, 1.1), K.mt("#3E5A4A"), 0.03)
		kit.sphere(Vector3(ex, 2.05, 1.1), 0.2, K.gw("#FFD02E"), 6, 4, true, Vector3(1.0, 1.0, 0.6))
	kit.block(Vector3(-0.3, 1.0, 0.9), Vector3(0.3, 2.0, 1.4), K.mt(STONE_L), 0.1)
	for cx: float in [-0.85, 0.85]:
		kit.sphere(Vector3(cx, 1.3, 1.0), 0.35, K.mt(STONE), 6, 4, true, Vector3(1.0, 0.8, 0.6))
	kit.block(Vector3(-0.8, 0.65, 0.95), Vector3(0.8, 1.0, 1.2), K.mt("#3E5A4A"), 0.03)
	for t: int in 5:
		kit.block(Vector3(-0.7 + 0.3 * float(t), 0.7, 1.15), Vector3(-0.5 + 0.3 * float(t), 0.98, 1.28), K.mt(STONE_L), 0.0)
	# Ears with gold discs, a headdress of gold bands and feather cones.
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 1.3, 1.8, 0.0), Vector3(sx * 1.55, 1.8, 0.0), 0.4, 0.4, 8, K.mt(STONE_L), true, true)
		kit.cylinder(Vector3(sx * 1.55, 1.8, 0.0), Vector3(sx * 1.62, 1.8, 0.0), 0.24, 0.24, 10, K.me("gold"), true, true)
	kit.block(Vector3(-1.4, 3.2, -1.1), Vector3(1.4, 3.5, 1.1), K.me("gold"), 0.06)
	var feather: Array[String] = ["red", "orange", "yellow", "mint", "sky", "orange", "red"]
	for f: int in 7:
		var fx: float = -1.2 + 0.4 * float(f)
		kit.cylinder(Vector3(fx, 3.5, 0.0), Vector3(fx * 1.2, 4.4 + 0.2 * float(3 - absi(f - 3)), 0.0), 0.16, 0.0, 5, K.gl(feather[f]), true, false)
	for j: int in 4:
		K.blob(kit, Vector3(-1.1 + 0.75 * float(j), 3.25, 0.3 * float((j % 2) * 2 - 1)), 0.3, K.mt(MOSS), 70 + j, Vector3(1.4, 0.6, 1.2), 6, 4, 0.1, -0.2, 0.1)
	for fl: int in 3:
		kit.sphere(Vector3(-1.3 + 1.3 * float(fl), 0.55, 1.3), 0.14, K.mt("orange") if fl != 1 else K.mt("hot_pink"), 5, 3, true)


static func _pillar(kit: MeshKit) -> void:
	kit.block(Vector3(-0.8, 0.0, -0.8), Vector3(0.8, 0.35, 0.8), K.mt(STONE_D), 0.06)
	var st: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.35, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.52, 0.0), Vector2(0.45, 0.2), Vector2(0.42, 1.9), Vector2(0.4, 2.3)]), 8, K.mt(STONE), false)
	kit.grade_from(st, 0.35, 2.7, K.sh(K.mt(STONE), -0.25), K.sh(K.mt(STONE_L), 0.05))
	# A jagged broken top.
	for i: int in 8:
		var a0: float = TAU * float(i) / 8.0
		var a1: float = TAU * float(i + 1) / 8.0
		var h0: float = 2.65 + 0.35 * sin(float(i) * 2.0)
		var h1: float = 2.65 + 0.35 * sin(float(i + 1) * 2.0)
		kit.tri_flat(Vector3(cos(a0) * 0.4, 2.65, sin(a0) * 0.4), Vector3(cos(a1) * 0.4, 2.65, sin(a1) * 0.4), Vector3(cos((a0 + a1) * 0.5) * 0.4, (h0 + h1) * 0.5 + 0.1, sin((a0 + a1) * 0.5) * 0.4), K.mt(STONE_L), Vector3(cos((a0 + a1) * 0.5), 0.3, sin((a0 + a1) * 0.5)))
	K.torus(kit, Vector3(0.0, 1.0, 0.0), 0.45, 0.06, K.me("gold"), Vector3.UP, 8, 4)
	K.torus(kit, Vector3(0.0, 2.0, 0.0), 0.43, 0.06, K.me("gold"), Vector3.UP, 8, 4)
	# The fallen piece beside it.
	var fs: int = kit.size()
	kit.cylinder(Vector3(-0.55, 0.0, 0.0), Vector3(0.55, 0.0, 0.0), 0.36, 0.36, 8, K.mt(STONE), true, false)
	kit.transform_from(fs, Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.35, 0.36, 1.1)))
	K.blob(kit, Vector3(0.35, 0.75, 1.1), 0.34, K.mt(MOSS), 12, Vector3(1.5, 0.5, 1.0), 6, 4, 0.1, -0.2, 0.1)
	for v: int in 3:
		var vp: PackedVector3Array = PackedVector3Array([Vector3(0.3 * float(v) - 0.3, 2.4, 0.4), Vector3(0.3 * float(v) - 0.25, 1.6, 0.46), Vector3(0.3 * float(v) - 0.3, 0.9, 0.45)])
		K.path_tube(kit, vp, 0.03, 0.02, K.mt("#2F8F46"), 4)
		kit.sphere(vp[1], 0.1, K.mt(LEAF_L), 5, 3, true, Vector3(1.0, 0.6, 1.0))


static func _bridge_post(kit: MeshKit) -> void:
	for sx: float in [-0.6, 0.6]:
		kit.cylinder(Vector3(sx, -0.1, 0.0), Vector3(sx, 2.3, 0.0), 0.2, 0.18, 8, K.gl(BAMBOO), true, true)
		for y: float in [0.5, 1.2, 1.9]:
			K.torus(kit, Vector3(sx, y, 0.0), 0.2, 0.035, K.mt("#7A5A2A"), Vector3.UP, 8, 4)
		kit.sphere(Vector3(sx, 2.4, 0.0), 0.22, K.mt("#7A5A2A"), 8, 5, true)
		kit.sphere(Vector3(sx, 2.6, 0.0), 0.1, K.gl("orange"), 6, 4, true)
		# Feather tassel.
		kit.cylinder(Vector3(sx, 2.0, 0.22), Vector3(sx, 1.5, 0.3), 0.09, 0.0, 5, K.gl("red") if sx < 0.0 else K.gl("sky"), true, false)
	# Rope: a sagging line from each post to the edge, and a crossbar between.
	for sz: float in [-1.0, 1.0]:
		for sx2: float in [-0.6, 0.6]:
			var pts: PackedVector3Array = PackedVector3Array()
			for i: int in 5:
				var t: float = float(i) / 4.0
				pts.append(Vector3(sx2, 1.9 - 0.5 * sin(t * PI * 0.5), sz * t * 1.9))
			K.path_tube(kit, pts, 0.04, 0.04, K.mt("#E0C48A"), 4)
	kit.cylinder(Vector3(-0.6, 1.9, 0.0), Vector3(0.6, 1.9, 0.0), 0.05, 0.05, 5, K.mt("#E0C48A"), false, true)
	K.blob(kit, Vector3(0.0, 0.2, 0.0), 0.6, K.mt(MOSS), 5, Vector3(2.0, 0.4, 1.0), 7, 4, 0.1, -0.2, 0.1)


## Moving water: the solid shader runs streaks down the falls and rings across
## the pool for any color with alpha 0 (shaders/solid.gdshader).
static func _flow(key: String) -> Color:
	return ModelStyle.flow(K.col(key))


static func _waterfall(kit: MeshKit) -> void:
	# A mossy cliff at the back, a ledge, two falls and a pool in front.
	var tones: Array[String] = ["#8EA58A", "#B3A58A", "#7B9A86", "#A3B592"]
	var rocks: Array[Array] = [
		[Vector3(0.0, 2.6, -3.4), 2.3, Vector3(1.6, 1.35, 0.8), 0],
		[Vector3(-2.5, 2.3, -2.3), 1.5, Vector3(1.0, 1.4, 1.0), 1],
		[Vector3(2.5, 2.1, -2.3), 1.5, Vector3(1.0, 1.35, 1.0), 2],
		[Vector3(0.0, 2.4, -1.2), 0.9, Vector3(1.7, 0.55, 1.1), 3],
		[Vector3(-3.0, 0.7, -0.2), 1.0, Vector3(1.0, 0.8, 1.0), 1],
		[Vector3(3.1, 0.6, 0.0), 1.0, Vector3(1.0, 0.8, 1.0), 0],
		[Vector3(-2.4, 0.5, 1.9), 0.6, Vector3(1.0, 0.8, 1.0), 2],
		[Vector3(2.6, 0.45, 2.0), 0.5, Vector3(1.0, 0.8, 1.0), 3],
	]
	for i: int in rocks.size():
		var r: Array = rocks[i]
		var col: Color = K.mt(tones[int(r[3])])
		var st: int = kit.size()
		kit.sphere(r[0], float(r[1]), col, 8, 6, false, r[2])
		kit.jitter_from(st, float(r[1]) * 0.1, 200 + i)
		var cy: float = (r[0] as Vector3).y
		kit.grade_from(st, cy - float(r[1]) * (r[2] as Vector3).y, cy + float(r[1]) * (r[2] as Vector3).y, K.sh(col, -0.3), K.sh(col, 0.12))
	# Moss caps and a few bright ferns and flowers on the rocks.
	for p: Vector3 in [Vector3(0.0, 5.1, -3.2), Vector3(-2.5, 3.5, -2.3), Vector3(2.5, 3.3, -2.3), Vector3(0.0, 2.85, -1.2), Vector3(-3.0, 1.4, -0.2), Vector3(3.1, 1.3, 0.0)]:
		K.blob(kit, p, 0.75, K.mt(MOSS), int(p.x * 7.0 + 30.0), Vector3(1.4, 0.45, 1.2), 7, 4, 0.1, -0.2, 0.1)
	for fp: Vector3 in [Vector3(-1.5, 3.9, -1.8), Vector3(1.6, 3.8, -1.8)]:
		for k: int in 5:
			var ak: float = TAU * float(k) / 5.0
			K.frond(kit, fp, Vector3(cos(ak), 0.0, sin(ak)), 0.8, 0.2, 0.4, 0.6, K.mt(LEAF_D), K.mt(LEAF_L), 3)
	# Upper fall hugging the cliff, lower fall from the ledge to the pool.
	var up: Vector3 = Vector3(0.0, 0.0, 0.0)
	kit.quad_flat(Vector3(-0.6, 5.35, -2.5) + up, Vector3(0.6, 5.35, -2.5) + up, Vector3(0.7, 2.75, -1.35) + up, Vector3(-0.7, 2.75, -1.35) + up, _flow("#BFF3FF"), Vector3(0.0, 0.6, 1.0))
	kit.quad_flat(Vector3(-0.75, 2.65, -0.4), Vector3(0.75, 2.65, -0.4), Vector3(0.9, 0.3, 1.1), Vector3(-0.9, 0.3, 1.1), _flow("#BFF3FF"), Vector3(0.0, 0.6, 1.0))
	for i2: int in 4:
		var x: float = -0.45 + 0.3 * float(i2)
		kit.quad_flat(Vector3(x, 5.3, -2.45), Vector3(x + 0.1, 5.3, -2.45), Vector3(x + 0.12, 2.8, -1.3), Vector3(x + 0.02, 2.8, -1.3), _flow("#FFFFFF"), Vector3(0.0, 0.6, 1.0))
		kit.quad_flat(Vector3(x, 2.6, -0.35), Vector3(x + 0.1, 2.6, -0.35), Vector3(x + 0.14, 0.35, 1.05), Vector3(x + 0.03, 0.35, 1.05), _flow("#FFFFFF"), Vector3(0.0, 0.6, 1.0))
	# Pool with foam and lily pads.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 1.9)), PackedVector2Array([Vector2(0.0, 0.14), Vector2(2.4, 0.12), Vector2(2.45, 0.0), Vector2(0.0, 0.0)]), 14, _flow("#12B5B0"), true)
	for k2: int in 8:
		var a2: float = TAU * float(k2) / 8.0
		kit.sphere(Vector3(cos(a2) * 0.9, 0.3, 1.1 + sin(a2) * 0.45), 0.3, _flow("white"), 6, 4, true, Vector3(1.0, 0.7, 1.0))
	for lp: Vector3 in [Vector3(1.6, 0.16, 2.7), Vector3(-1.5, 0.16, 3.0), Vector3(0.2, 0.16, 3.4)]:
		kit.lathe(Transform3D(Basis.IDENTITY, lp), PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.4, 0.02), Vector2(0.0, 0.0)]), 7, K.gl(LEAF_M), true)
	kit.sphere(Vector3(-1.5, 0.28, 3.0), 0.13, K.mt("hot_pink"), 5, 3, true)
	kit.sphere(Vector3(1.6, 0.28, 2.7), 0.13, K.mt("orange"), 5, 3, true)
	for fx: float in [-3.3, 3.4]:
		for k3: int in 5:
			var a3: float = TAU * float(k3) / 5.0
			K.frond(kit, Vector3(fx, 0.5, 1.3), Vector3(cos(a3), 0.0, sin(a3)), 0.9, 0.2, 0.5, 0.7, K.mt(LEAF_D), K.mt(LEAF_L), 3)
		kit.sphere(Vector3(fx, 0.9, 1.3), 0.14, K.mt("orange"), 5, 3, true)
	kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(0.8, 0.8, 0.8)), Vector3(0.0, 0.0, 0.5)))


static func _banyan(kit: MeshKit) -> void:
	var bark: Color = K.mt("#8A6247")
	var bark_d: Color = K.mt("#6E4A34")
	# A fat gnarled trunk made of three strands, with a flared foot.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.9, 0.0), Vector2(1.2, 0.5), Vector2(0.9, 1.2)]), 9, bark_d, true)
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + 0.4
		var pts: PackedVector3Array = PackedVector3Array([Vector3(cos(a) * 0.5, 0.8, sin(a) * 0.5), Vector3(cos(a + 0.5) * 0.45, 2.0, sin(a + 0.5) * 0.45), Vector3(cos(a + 1.0) * 0.4, 3.2, sin(a + 1.0) * 0.4), Vector3(cos(a + 1.3) * 0.3, 4.6, sin(a + 1.3) * 0.3)])
		K.path_tube(kit, pts, 0.62, 0.4, bark, 7)
	# Aerial roots: thick curved columns reaching down from the canopy.
	for j: int in 10:
		var a2: float = TAU * float(j) / 10.0 + 0.2
		var rr: float = 1.8 + 1.0 * float(j % 3)
		var top: Vector3 = Vector3(cos(a2) * (rr - 0.6), 4.8, sin(a2) * (rr - 0.6))
		var pts2: PackedVector3Array = PackedVector3Array([top, Vector3(cos(a2) * (rr - 0.1), 3.4, sin(a2) * (rr - 0.1)), Vector3(cos(a2) * (rr + 0.05), 1.6, sin(a2) * (rr + 0.05)), Vector3(cos(a2) * (rr + 0.1), -0.1, sin(a2) * (rr + 0.1))])
		K.path_tube(kit, pts2, 0.1, 0.2, bark if j % 2 == 0 else bark_d, 6)
	# A broad, lumpy canopy in layers.
	var blobs: Array[Array] = [
		[Vector3(0.0, 5.7, 0.0), 2.4, Vector3(1.5, 0.75, 1.5), LEAF_D],
		[Vector3(2.8, 5.1, 1.0), 1.7, Vector3(1.3, 0.75, 1.3), LEAF_M],
		[Vector3(-2.7, 5.2, 1.3), 1.8, Vector3(1.3, 0.75, 1.3), LEAF_D],
		[Vector3(0.7, 5.0, -2.9), 1.7, Vector3(1.3, 0.75, 1.3), LEAF_M],
		[Vector3(-1.3, 4.9, 3.0), 1.5, Vector3(1.3, 0.75, 1.3), LEAF_M],
		[Vector3(2.0, 6.5, -0.8), 1.6, Vector3(1.2, 0.8, 1.2), LEAF_L],
		[Vector3(-1.8, 6.6, 0.2), 1.5, Vector3(1.2, 0.8, 1.2), LEAF_M],
		[Vector3(0.2, 7.0, 0.8), 1.4, Vector3(1.2, 0.8, 1.2), LEAF_L],
		[Vector3(-3.0, 4.7, -1.8), 1.3, Vector3(1.2, 0.8, 1.2), LEAF_D],
		[Vector3(3.2, 4.6, -1.8), 1.3, Vector3(1.2, 0.8, 1.2), LEAF_D],
	]
	for i3: int in blobs.size():
		var b: Array = blobs[i3]
		K.blob(kit, b[0], float(b[1]), K.mt(str(b[3])), 300 + i3, b[2], 8, 5, 0.14)
	for f: int in 6:
		var af: float = float(f) * 1.1
		kit.sphere(Vector3(cos(af) * 2.6, 4.9 + 0.5 * float(f % 3), sin(af) * 2.6), 0.18, K.mt("orange") if f % 2 == 0 else K.mt("hot_pink"), 5, 3, true)
	kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(0.74, 0.74, 0.74)), Vector3.ZERO))


static func _fern_palm(kit: MeshKit) -> void:
	var st: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.4, 0.4), Vector2(0.3, 1.6), Vector2(0.28, 2.2)]), 8, K.mt("#7A5236"), true)
	kit.shade_base_from(st, 0.0, 1.0, 0.7)
	for r: int in 5:
		K.torus(kit, Vector3(0.0, 0.5 + 0.4 * float(r), 0.0), 0.36 - 0.02 * float(r), 0.05, K.mt("#9A6A44"), Vector3.UP, 8, 4)
	for k: int in 9:
		var a: float = TAU * float(k) / 9.0 + float(k % 2) * 0.2
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var long_leaf: float = 1.5 + 0.25 * float(k % 3)
		K.frond(kit, Vector3(0.0, 2.1, 0.0), d, long_leaf, 0.3, 0.8, 1.3, K.mt(LEAF_D), K.mt(LEAF_L), 4)
	for c: int in 3:
		var ca: float = float(c) * 2.1
		kit.sphere(Vector3(cos(ca) * 0.2, 2.25, sin(ca) * 0.2), 0.14, K.mt("#E8C24A"), 5, 3, true)


const WP = preload("res://src/models/scenery/wall_parts.gd")


## Stone blocks of a temple wall from x0 to x1, y0 to y1 (0.28 half thick).
static func _slab(kit: MeshKit, x0: float, x1: float, y0: float, y1: float) -> void:
	kit.block(Vector3(x0, y0, -0.28), Vector3(x1, y1, 0.28), K.mt(STONE_D), 0.0)
	var cols: Array[Color] = [K.mt(STONE), K.mt(STONE_L), K.mt("#96AE92"), K.mt(STONE)]
	K.bricks(kit, x0, x1, y0, y1, 0.285, true, 0.8, 0.5, 0.05, cols)
	K.bricks(kit, x0, x1, y0, y1, -0.285, false, 0.8, 0.5, 0.05, cols)


## A temple doorway, 2.4 m wide: a carved lintel with a gold eyed stone face,
## a stone pillar each side, a bamboo torch each side with a big flame, vines
## and moss. Open to the ground, with an amber lit hall behind.
static func _wall_door(kit: MeshKit) -> void:
	_slab(kit, -2.0, -1.3, 0.0, 2.5)
	_slab(kit, 1.3, 2.0, 0.0, 2.5)
	_slab(kit, -1.3, 1.3, 2.1, 2.5)
	kit.block(Vector3(-2.02, 2.5, -0.34), Vector3(2.02, 3.0, 0.34), K.mt(STONE_L), 0.0)
	for sx: float in [-1.2, 1.2]:
		K.sb(kit, Vector3(sx - 0.13, 0.0, -0.33), Vector3(sx + 0.13, 2.1, 0.33), K.mt(STONE_L))
		K.sb(kit, Vector3(sx - 0.16, 1.1, -0.35), Vector3(sx + 0.16, 1.2, 0.35), K.me("gold"))
	# The face over the door, both sides: a flat stone disc with gold eyes.
	for zs: float in [1.0, -1.0]:
		kit.sphere(Vector3(0.0, 2.3, 0.3 * zs), 0.32, K.mt(STONE_L), 8, 4, true, Vector3(1.0, 1.0, 0.3))
		for ex: float in [-0.13, 0.13]:
			kit.sphere(Vector3(ex, 2.36, 0.37 * zs), 0.07, K.gw("#FFD02E"), 5, 2, true)
		K.sb(kit, Vector3(-0.12, 2.12, 0.34 * zs - 0.02), Vector3(0.12, 2.18, 0.34 * zs + 0.02), K.me("gold"))
	# Bamboo torches with a big warm flame on each side.
	for sd: float in [1.0, -1.0]:
		for tx: float in [-1.65, 1.65]:
			kit.cylinder(Vector3(tx, 0.0, 0.38 * sd), Vector3(tx, 1.7, 0.38 * sd), 0.05, 0.05, 5, K.mt(BAMBOO), false, true)
			kit.sphere(Vector3(tx, 1.85, 0.38 * sd), 0.17, K.gw("#FFB347"), 5, 2, true, Vector3(1.0, 1.4, 1.0))
	K.path_tube(kit, PackedVector3Array([Vector3(-1.4, 3.0, 0.3), Vector3(-1.35, 2.2, 0.35), Vector3(-1.42, 1.4, 0.34)]), 0.035, 0.02, K.mt("#2F8F46"), 4)
	K.path_tube(kit, PackedVector3Array([Vector3(1.4, 3.0, -0.3), Vector3(1.35, 2.2, -0.35), Vector3(1.42, 1.4, -0.34)]), 0.035, 0.02, K.mt("#2F8F46"), 4)
	K.blob(kit, Vector3(-0.8, 3.0, 0.0), 0.32, K.mt(MOSS), 51, Vector3(1.6, 0.6, 1.0), 6, 4, 0.1, -0.2, 0.1)
	K.blob(kit, Vector3(1.0, 3.0, 0.0), 0.3, K.mt(MOSS), 52, Vector3(1.6, 0.6, 1.0), 6, 4, 0.1, -0.2, 0.1)
	WP.door_light(kit, 1.07, 2.1, K.gw("#FFE49A"), true, 0.1)
	K.wall_posts(kit, 0.35, K.mt(STONE_D))


## A temple wall with two square windows framed in carved stone with a gold
## band. The panes glow warm.
static func _wall_window(kit: MeshKit) -> void:
	_slab(kit, -2.0, 2.0, 0.0, 2.5)
	kit.block(Vector3(-2.02, 2.5, -0.34), Vector3(2.02, 3.0, 0.34), K.mt(STONE_L), 0.0)
	for wx: float in [-1.0, 1.0]:
		WP.lit_pane(kit, wx - 0.4, wx + 0.4, 1.0, 1.9, 0.3, K.gw("#FFD98A"), K.mt(STONE_D))
		WP.frame(kit, wx - 0.4, wx + 0.4, 1.0, 1.9, 0.34, 0.12, K.mt(STONE_L))
		for zs: float in [1.0, -1.0]:
			K.sb(kit, Vector3(wx - 0.28, 2.0, minf(0.34 * zs, 0.37 * zs)), Vector3(wx + 0.28, 2.06, maxf(0.34 * zs, 0.37 * zs)), K.me("gold"))
	K.frond(kit, Vector3(0.0, 2.95, 0.34), Vector3(0.0, 0.0, 1.0), 0.4, 0.14, -0.2, 0.5, K.mt(LEAF_M), K.mt(LEAF_L), 3)
	K.blob(kit, Vector3(0.0, 3.0, 0.0), 0.34, K.mt(MOSS), 61, Vector3(1.7, 0.6, 1.0), 6, 4, 0.1, -0.2, 0.1)
	K.wall_posts(kit, 0.35, K.mt(STONE_D))


## A top trim: a carved stone lintel band with gold inlay and tufts of moss.
static func _edge_lintel(kit: MeshKit) -> void:
	kit.block(Vector3(-2.0, 0.0, -0.3), Vector3(2.0, 0.22, 0.3), K.mt(STONE_L), 0.0)
	kit.block(Vector3(-2.0, 0.22, -0.24), Vector3(2.0, 0.55, 0.24), K.mt(STONE), 0.0)
	for i: int in 8:
		var x: float = -1.75 + 0.5 * float(i)
		var up: float = 0.18 if i % 2 == 0 else 0.0
		K.sb(kit, Vector3(x - 0.16, 0.55, -0.2), Vector3(x + 0.16, 0.7 + up, 0.2), K.mt(STONE_L))
		K.sb(kit, Vector3(x - 0.05, 0.3, 0.24), Vector3(x + 0.05, 0.42, 0.27), K.me("gold"))
		K.sb(kit, Vector3(x - 0.05, 0.3, -0.27), Vector3(x + 0.05, 0.42, -0.24), K.me("gold"))
	K.blob(kit, Vector3(-1.1, 0.78, 0.0), 0.26, K.mt(MOSS), 71, Vector3(1.6, 0.6, 1.0), 6, 4, 0.1, -0.2, 0.1)
	K.blob(kit, Vector3(0.9, 0.78, 0.0), 0.24, K.mt(MOSS), 72, Vector3(1.6, 0.6, 1.0), 6, 4, 0.1, -0.2, 0.1)
