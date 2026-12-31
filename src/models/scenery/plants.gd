# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Trees, bushes, hedge and flower beds. Origin at the middle of the footprint
## on the ground. A hedge is an edge piece: it lies along X, centered on the
## tile edge. params "kind" picks the shape. Optional params: "leaf" (a hex
## color for the main crown), "blossom" (true adds flower dots to a crown).
## Set by the scenery view per tile: "v" (tree shape 0 to 2), "tone" on a
## maple ("copper" or "gold": kinds red or gold in leaf all summer), "bloom"
## on a blossom tree and "fc" (flower color 0 to 3) on a bush.
## params "shadow" true on a flower or rose bed: the scenery view's shadow
## only copy (fewer sides, no soil).

const K = preload("res://src/models/scenery/scenery_kit.gd")

## Leaf colors of the trees red or gold in leaf all summer: shade, main,
## light, top. Copper has more red than green, so the season grade of green
## leaves leaves it alone; its masses step from a deep shade to an amber top.
## Gold is a fresh lime gold with a little more green than red, so it stays
## fresh in summer and the season grade turns it gold in autumn.
const COPPER: Array[String] = ["#5C1C14", "#8E3624", "#A84E32", "#D8955A"]
const GOLD: Array[String] = ["#8FA82A", "#B8C83A", "#CCD648", "#E2E67A"]
## The gold tree after the summer ("tone" "amber", set by the scenery view):
## amber, more red than green, which the season grade leaves as it is.
const AMBER: Array[String] = ["#C4861C", "#DAA126", "#E6B532", "#EEC646"]
## The copper tree in spring ("tone" "blossom", set by the scenery view while
## blossom trees flower): rose and white blossom, soft and light on top, with
## one mass of fresh leaf.
const BLOOM: Array[String] = ["#D98AA6", "#F2A9C2", "#F8CBD9", "#FFF4F7"]
## Flower colors on bushes ("fc"): pink, white, yellow, lilac.
const FLOWERS: Array[String] = ["#FF7FB0", "#FFF6F0", "#FFD23F", "#B48CF0"]


static func build(params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var kind: String = str(params.get("kind", "oak"))
	var blossom: bool = bool(params.get("blossom", false))
	var shade: bool = bool(params.get("shadow", false))
	# Trees come in three shapes (params "v", 0 to 2), picked per tile by the
	# scenery view, so a row of one kind is not a row of copies.
	var variant: int = clampi(int(params.get("v", 0)), 0, 2)
	match kind:
		"oak":
			# A broad crown of leaf masses round a dark core, on a trunk with
			# boughs that show between the masses.
			var main: String = str(params.get("leaf", "leaf"))
			var oak_cols: Array = [main, "leaf_mid", main, "leaf", "leaf_light"]
			match variant:
				1:
					_broadleaf(kit, 2.4, 0.32, Vector3(0.2, 3.8, 0.0), Vector3(2.45, 1.55, 2.2), 9, oak_cols, 101)
				2:
					_broadleaf(kit, 2.2, 0.3, Vector3(0.0, 3.6, 0.1), Vector3(2.0, 1.7, 2.05), 8, oak_cols, 131)
				_:
					_broadleaf(kit, 2.3, 0.32, Vector3(0.0, 3.75, 0.0), Vector3(2.3, 1.62, 2.3), 9, oak_cols, 111)
			if blossom:
				_blossoms(kit, Vector3(0.0, 3.6, 0.0), 2.3, 12, K.mt("pink_light"), 3)
		"maple":
			# A fresh yellow green, rounder and taller than the oak. Autumn turns
			# it red and gold through the season grade, like every leafy crown.
			# params "tone" (the scenery view, by tile): "copper", a dark red
			# leaved tree, or "gold", a yellow leaved one, the same all summer.
			var main2: String = str(params.get("leaf", "leaf_mid"))
			var mcols: Array = [main2, "leaf", main2, "leaf_mid", "leaf_light"]
			var tone: String = str(params.get("tone", ""))
			if tone == "copper" or tone == "gold" or tone == "amber":
				var t4: Array[String] = COPPER if tone == "copper" else (GOLD if tone == "gold" else AMBER)
				mcols = [t4[1], t4[0], t4[2], t4[1], t4[3]]
			elif tone == "blossom":
				mcols = [BLOOM[1], BLOOM[0], BLOOM[2], "leaf_light", BLOOM[3]]
			var warm: bool = tone == "copper" or tone == "gold" or tone == "amber"
			match variant:
				1:
					_broadleaf(kit, 2.1, 0.27, Vector3(0.0, 3.9, 0.0), Vector3(1.75, 2.1, 1.75), 8, mcols, 141, "trunk", warm)
				2:
					_broadleaf(kit, 1.9, 0.26, Vector3(0.1, 3.45, 0.0), Vector3(1.95, 1.75, 1.85), 8, mcols, 151, "trunk", warm)
				_:
					_broadleaf(kit, 2.0, 0.28, Vector3(0.0, 3.65, 0.0), Vector3(1.95, 1.92, 1.95), 8, mcols, 161, "trunk", warm)
			if blossom:
				_blossoms(kit, Vector3(0.0, 3.4, 0.0), 2.0, 10, K.mt("yellow"), 5)
		"blossom":
			# A spring tree in flower: pink masses with a few green leaves.
			# params "bloom" false (the scenery view, after the spring): the
			# same tree in plain leaf.
			var flowering: bool = bool(params.get("bloom", true))
			var cols: Array = ["pink", "pink_light", "pink", "leaf_light", "pink_light"] if flowering else ["leaf_mid", "leaf", "leaf_mid", "leaf", "leaf_light"]
			_broadleaf(kit, 2.1, 0.27, Vector3(0.0, 3.6, 0.0), Vector3(2.1, 1.55, 2.1), 9, cols, 171 + variant * 7, "trunk_dark")
			if flowering:
				_blossoms(kit, Vector3(0.0, 3.8, 0.0), 2.6, 12, K.mt("hot_pink"), 17)
		"pine":
			# Layered boughs: each tier a star of drooping bough tips, a dark
			# underside and a lighter top. Variant 1 is slim and tall, 2 broad.
			var wide: float = [1.0, 0.82, 1.15][variant]
			var tall: float = [1.0, 1.12, 0.92][variant]
			_trunk(kit, 1.3 * tall, 0.24, K.mt("trunk_dark"))
			var tiers: Array[Vector3] = [Vector3(1.95, 0.75, 1.35), Vector3(1.65, 1.6, 1.35), Vector3(1.35, 2.45, 1.3), Vector3(1.05, 3.3, 1.25), Vector3(0.7, 4.15, 1.2)]
			var tcols: Array[String] = ["leaf_teal", "leaf_dark", "leaf_dark", "leaf", "leaf"]
			for j: int in tiers.size():
				var t: Vector3 = tiers[j]
				_tier(kit, t.x * wide, t.y * tall, t.z * tall, K.mt(tcols[j]), 30 + j + variant * 5)
			K.blob(kit, Vector3(0.0, 5.45 * tall, 0.0), 0.22, K.mt("leaf_mid"), 40, Vector3(1.0, 1.6, 1.0), 5, 3)
			if blossom:
				_blossoms(kit, Vector3(0.0, 3.0, 0.0), 1.5, 8, K.mt("white"), 7)
		"birch":
			var bark: Color = K.mt("bark_pale")
			kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.1), Vector2(0.24, -0.1), Vector2(0.17, 0.4), Vector2(0.13, 2.4), Vector2(0.09, 3.8)]), 5, bark, true)
			for y: float in [0.6, 1.5, 2.4]:
				kit.cylinder(Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.1, 0.0), 0.162 - y * 0.017, 0.162 - y * 0.017, 5, K.mt("navy"), false, true)
			var main3: String = str(params.get("leaf", "leaf_mid"))
			# A light, open crown, taller than wide, of small masses.
			var lean: float = [0.0, 0.25, -0.2][variant]
			var st3: int = kit.size()
			_crown(kit, Vector3(lean, 4.1, 0.0), Vector3(1.3, 1.8, 1.3), 8, [main3, "leaf", main3, "leaf_light"], 181 + variant * 11, 0.5, 0.66)
			_boughs(kit, Vector3(0.0, 2.3, 0.0), Vector3(lean, 3.9, 0.0), Vector3(0.8, 1.2, 0.8), 3, 181 + variant * 11, 0.06, K.mt("bark_pale"))
			_crown_grade(kit, st3, 2.3, 6.0, -0.3, 0.2)
			if blossom:
				_blossoms(kit, Vector3(0.0, 3.9, 0.0), 1.2, 8, K.mt("pink_light"), 9)
		"bush":
			K.blob(kit, Vector3(0.0, 0.5, 0.0), 0.85, K.mt("leaf"), 51, Vector3(1.15, 0.85, 1.0), 7, 5)
			K.blob(kit, Vector3(0.55, 0.4, 0.35), 0.55, K.mt("leaf_mid"), 52, Vector3.ONE, 6, 4)
			K.blob(kit, Vector3(-0.5, 0.4, -0.3), 0.55, K.mt("leaf_dark"), 53, Vector3.ONE, 6, 4)
			K.blob(kit, Vector3(0.05, 0.95, -0.05), 0.5, K.mt("leaf_light"), 54, Vector3.ONE, 6, 4)
			if blossom:
				# Flower heads over the top half, in one color per bush.
				var fc: Color = K.mt(FLOWERS[clampi(int(params.get("fc", 0)), 0, FLOWERS.size() - 1)])
				for i: int in 11:
					var a: float = float(i) * 2.399 + 0.5
					var y: float = 0.15 + 0.8 * fposmod(float(i) * 0.618, 1.0)
					var rr: float = sqrt(maxf(1.0 - y * y, 0.0))
					var p: Vector3 = Vector3(cos(a) * rr * 1.0, 0.45 + y * 0.72, sin(a) * rr * 0.88)
					kit.sphere(p, 0.17, fc, 4, 2, true)
		"hedge":
			kit.block(Vector3(-1.98, 0.0, -0.4), Vector3(1.98, 0.55, 0.4), K.mt("leaf"), 0.0)
			for i: int in 5:
				var x: float = -1.6 + 0.8 * float(i)
				var c: Color = K.mt("leaf_mid") if i % 2 == 0 else K.mt("leaf")
				K.blob(kit, Vector3(x, 0.75, 0.0), 0.58, c, 60 + i, Vector3(1.15, 1.05, 0.8), 6, 3, 0.06)
			K.blob(kit, Vector3(0.0, 1.2, 0.0), 0.45, K.mt("leaf_light"), 70, Vector3(2.5, 0.5, 0.8), 6, 3, 0.05)
			if blossom:
				_blossoms(kit, Vector3(0.0, 0.9, 0.0), 1.0, 10, K.mt("pink"), 13)
		"flower_bed":
			_bed(kit, ["pink", "hot_pink", "yellow", "coral", "violet", "white", "magenta"], 0.2, 0.0, shade)
		"rose_bed":
			_bed(kit, ["red", "red", "pink_light", "hot_pink", "yellow", "white"], 0.26, 1.0, shade)
			# A little obelisk in the middle with a gold tip.
			kit.cylinder(Vector3(0.0, 0.4, 0.0), Vector3(0.0, 1.8, 0.0), 0.2, 0.06, 4, K.gl("navy"), true, false)
			if shade:
				kit.sphere(Vector3(0.0, 1.0, 0.0), 0.32, K.mt("leaf"), 4, 3, true, Vector3(1.0, 1.5, 1.0))
			else:
				K.blob(kit, Vector3(0.0, 1.0, 0.0), 0.32, K.mt("leaf"), 90, Vector3(1.0, 1.5, 1.0), 6, 4)
				kit.sphere(Vector3(0.0, 1.9, 0.0), 0.12, K.me("gold"), 6, 4, true)
				for k: int in 4:
					var a: float = float(k) * PI * 0.5 + 0.4
					kit.sphere(Vector3(cos(a) * 0.32, 0.9 + 0.3 * float(k % 2), sin(a) * 0.32), 0.1, K.mt("red"), 5, 3, true)
		_:
			return null
	return ContentUtil.finish(result, kit)


## A broadleaf tree: a trunk, boughs out into the crown, and a crown of
## leaf masses (see _crown()), lit on top and shaded below as one.
## warm: a red or gold crown, lit toward amber, not toward cream (a red lit
## toward cream turns salmon pink).
static func _broadleaf(kit: MeshKit, h: float, r: float, center: Vector3, size: Vector3, masses: int, cols: Array, seed_value: int, bark: String = "trunk", warm: bool = false) -> void:
	_trunk(kit, h, r, K.mt(bark))
	var st: int = kit.size()
	_crown(kit, center, size, masses, cols, seed_value, 0.56, 0.7, warm)
	_boughs(kit, Vector3(0.0, h * 0.72, 0.0), center, size, 3, seed_value, r * 0.38, K.mt(bark))
	_crown_grade(kit, st, center.y - size.y * 1.1, center.y + size.y * 1.1, -0.3, 0.2, warm)


## A crown: a full core and leaf masses that overlap it round an ellipsoid
## shell (size is its half extents), of uneven size and reach, so it reads as
## one crown with a broken outline. Only the low masses and the core take the
## shade, the top ones the lightest color (the last in cols). cols cycle over
## the other masses. lo and hi bound the mass radius as a share of the
## smallest half extent.
static func _crown(kit: MeshKit, center: Vector3, size: Vector3, masses: int, cols: Array, seed_value: int, lo: float, hi: float, warm: bool = false) -> void:
	var m: float = minf(size.x, minf(size.y, size.z))
	# The core is the shade between the masses. It stays inside them, so its
	# edge never shows as a thin lit band round a mass in front.
	var core: Color = K.sh(K.mt(str(cols[0])), -0.3)
	K.blob(kit, center - Vector3(0.0, size.y * 0.05, 0.0), m * 0.78, core, seed_value, size / m * 0.9, 7, 4, 0.05, -0.2, 0.0)
	var top_key: String = str(cols[cols.size() - 1])
	for i: int in masses:
		var hsh: float = float(seed_value) * 0.37 + float(i) * 1.618
		var a: float = float(i) * 2.399 + float(seed_value) * 0.7
		# Heights from just under the middle to the top, more of them high.
		var y: float = lerpf(-0.4, 0.85, fposmod(float(i) * 0.618 + float(seed_value) * 0.13, 1.0))
		var ring: float = sqrt(maxf(1.0 - y * y, 0.0))
		var reach: float = 0.66 + 0.14 * sin(hsh * 3.1)
		var p: Vector3 = center + Vector3(cos(a) * ring * size.x, y * size.y, sin(a) * ring * size.z) * reach
		var mr: float = m * lerpf(lo, hi, 0.5 + 0.5 * sin(hsh * 5.3))
		var key: String = top_key if y > 0.5 else str(cols[i % maxi(cols.size() - 1, 1)])
		K.blob(kit, p, mr, K.mt(key), seed_value + i * 3, Vector3(1.1, 0.88, 1.1), 6, 4, 0.1, -0.16, 0.0 if warm else 0.12)


## n boughs from a point on the trunk up and out into the crown, so a branch
## shows in the gaps between the leaf masses.
static func _boughs(kit: MeshKit, from: Vector3, center: Vector3, size: Vector3, n: int, seed_value: int, r: float, c: Color) -> void:
	for i: int in n:
		var a: float = float(i) * TAU / float(n) + float(seed_value) * 0.9
		var to: Vector3 = center + Vector3(cos(a) * size.x * 0.55, -size.y * 0.2, sin(a) * size.z * 0.55)
		kit.cylinder(from + Vector3(0.0, float(i) * 0.15, 0.0), to, r, r * 0.45, 4, c, false, true)


## Trunk with a flared foot, a little darker at the ground.
static func _trunk(kit: MeshKit, h: float, r: float, c: Color) -> void:
	var st: int = kit.size()
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.1), Vector2(r * 1.7, -0.1), Vector2(r * 1.15, 0.3), Vector2(r, 0.8), Vector2(r * 0.72, h)]), 6, c, true)
	kit.shade_base_from(st, 0.0, 1.2, 0.65)


## Lights the top of a crown and darkens its underside across all blobs built
## since vertex start, by height, so separate blobs read as one soft crown.
static func _crown_grade(kit: MeshKit, start: int, y0: float, y1: float, under: float, top: float, warm: bool = false) -> void:
	for i: int in range(start, kit.verts.size()):
		var t: float = clampf((kit.verts[i].y - y0) / maxf(y1 - y0, 0.001), 0.0, 1.0)
		var c: Color = kit.cols[i]
		var lit: Color = K.sh(c, top)
		if warm:
			lit = c.lerp(Color(1.0, 0.5, 0.08, c.a), top)
		kit.cols[i] = K.sh(c, under).lerp(lit, t)


static func _branch(kit: MeshKit, a: Vector3, b: Vector3, r: float) -> void:
	kit.cylinder(a, b, r, r * 0.6, 4, K.mt("trunk"), false, true)


## One pine tier: a skirt of bough tips (every other edge point reaches out
## and droops), a dark underside and a lighter top.
static func _tier(kit: MeshKit, r: float, y: float, h: float, c: Color, seed_value: int) -> void:
	var st: int = kit.size()
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, y - 0.05), Vector2(r, y - 0.05), Vector2(r * 0.5, y + h * 0.55), Vector2(r * 0.12, y + h)])
	kit.lathe(Transform3D.IDENTITY, prof, 10, c, true, float(seed_value) * 0.3)
	for i: int in range(st, kit.verts.size()):
		var p: Vector3 = kit.verts[i]
		var t: float = clampf((p.y - y) / h, 0.0, 1.0)
		var base: Color = kit.cols[i]
		kit.cols[i] = K.sh(base, -0.42).lerp(K.sh(base, 0.24), t)
		if t < 0.2:
			# Bough tips: every other point of the hem reaches out and hangs a
			# little lower; the ones between pull in.
			var ang: float = atan2(p.z, p.x) - float(seed_value) * 0.3
			var k: int = posmod(roundi(ang / (TAU / 10.0)), 2)
			var f: float = 1.12 if k == 0 else 0.78
			kit.verts[i] = Vector3(p.x * f, p.y - (0.18 if k == 0 else -0.05), p.z * f)


static func _blossoms(kit: MeshKit, center: Vector3, radius: float, count: int, c: Color, seed_value: int) -> void:
	for i: int in count:
		var a: float = float(i) * 2.399 + float(seed_value)
		var y: float = sin(float(i) * 1.7 + float(seed_value)) * 0.7
		var rr: float = sqrt(maxf(1.0 - y * y, 0.0))
		var p: Vector3 = center + Vector3(cos(a) * rr, y * 0.8, sin(a) * rr) * radius * 0.5
		kit.sphere(p, 0.13, c, 4, 2, true)


## A flower bed: a stone curb, soil with mounds of leaves, and rows of flower
## heads at three heights so it reads as full of color.
## shade: the shadow only copy. The soil casts on nothing anyone sees, the
## leaves and flower heads keep their place and size with fewer sides.
static func _bed(kit: MeshKit, hues: Array[String], head: float, tall: float, shade: bool = false) -> void:
	var curb: Color = K.gl("paving")
	kit.block(Vector3(-1.75, 0.0, -1.75), Vector3(1.75, 0.32, -1.5), curb, 0.0)
	kit.block(Vector3(-1.75, 0.0, 1.5), Vector3(1.75, 0.32, 1.75), curb, 0.0)
	kit.block(Vector3(-1.75, 0.0, -1.5), Vector3(-1.5, 0.32, 1.5), curb, 0.0)
	kit.block(Vector3(1.5, 0.0, -1.5), Vector3(1.75, 0.32, 1.5), curb, 0.0)
	if not shade:
		kit.block(Vector3(-1.5, 0.0, -1.5), Vector3(1.5, 0.26, 1.5), K.mt("trunk_dark"), 0.0)
	for k: int in 5:
		var mx: float = -0.9 + 0.45 * float(k) + 0.0
		var mz: float = -0.8 + 0.4 * float((k * 3) % 5)
		if shade:
			kit.sphere(Vector3(mx, 0.26, mz), 0.85, K.mt("leaf"), 5, 2, true, Vector3(1.2, 0.4, 1.2))
			continue
		K.blob(kit, Vector3(mx, 0.26, mz), 0.85, K.mt("leaf_mid") if k % 2 == 0 else K.mt("leaf"), 100 + k, Vector3(1.2, 0.4, 1.2), 6, 3, 0.05)
	var n: int = 0
	for gz: int in 6:
		for gx: int in 6:
			var jx: float = 0.1 * sin(float(gx * 5 + gz * 3))
			var jz: float = 0.1 * cos(float(gx * 2 + gz * 7))
			var x: float = -1.3 + 0.52 * float(gx) + jx
			var z: float = -1.3 + 0.52 * float(gz) + jz
			var tier: float = float((gx * 2 + gz * 3) % 3)
			var y: float = 0.45 + 0.14 * tier + tall * 0.1 * tier
			var c: Color = K.mt(hues[(gx * 3 + gz * 2 + n) % hues.size()])
			kit.sphere(Vector3(x, y, z), head * 1.2, c, 3 if shade else 4, 2, true, Vector3(1.0, 0.8, 1.0))
			n += 1
