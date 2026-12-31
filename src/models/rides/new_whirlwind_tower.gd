# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Whirlwind Tower: a real tornado. A solid funnel of stacked, offset rings in
## dust brown, storm gray and violet, 3 m wide where it touches the torn
## farmland and 14 m wide under a dark storm cloud at the top. It turns in
## three layers at three speeds. A cow, a barn door, a bicycle, an umbrella
## and a mailbox are caught in it under the cloud. The ring of 24 riders
## climbs round the funnel, spins and tips. Lightning glows in the crevices.
## Ground: a field with a broken fence, hay, rubble and a tilted windmill.
## 5 by 5 tiles. Palette: storm gray, violet, dust brown, sun yellow, coral.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const H: GDScript = preload("res://src/models/rides/new_util_h2.gd")
const H1: GDScript = preload("res://src/models/rides/new_util_h.gd")

const GROUND: float = 0.5
const Y0: float = 0.6
const TOPY: float = 46.0
const LIFT: float = 22.0
const PIVOT_Y: float = 4.6
const RING_IN: float = 7.0
const RING_OUT: float = 10.05
const SEAT_R: float = 8.5
const DEBRIS_R: float = 12.5


## The outside radius of the funnel at height y.
static func env(y: float) -> float:
	var t: float = clampf((y - Y0) / (TOPY - Y0), 0.0, 1.0)
	return 2.3 + 5.6 * pow(t, 1.35)


static func _col(hex: String, finish: int = 0) -> Color:
	match finish:
		1:
			return U.gloss(hex)
		2:
			return U.metal(hex)
		3:
			return U.glow(hex)
	return U.matte(hex)


## One layer of the funnel: rings from ya to yb, a dark core and glowing
## crevices. cols gives the ring colors in turn.
static func funnel_layer(ya: float, yb: float, n: int, phase: float, cols: Array[Color], core: Color, vein: Color) -> MeshKit:
	var kit: MeshKit = MeshKit.new()
	var dy: float = (yb - ya) / float(n)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, ya)])
	for i: int in n + 1:
		var y: float = ya + dy * float(i)
		var e: float = env(y)
		var m: float = minf(0.62 * dy, 0.36 * e)
		var off: float = 0.12 * e + 0.04
		prof.append(Vector2(maxf(0.3, e - m * 1.2 - 2.0 * off), y))
	prof.append(Vector2(0.0, yb))
	kit.lathe(Transform3D.IDENTITY, prof, 12, core, true)
	for i2: int in n:
		var y2: float = ya + dy * (float(i2) + 0.5)
		var e2: float = env(y2)
		var m2: float = minf(0.62 * dy, 0.36 * e2)
		var off2: float = 0.12 * e2 + 0.04
		var r2: float = e2 - m2 - off2
		var a: float = phase + float(i2) * 1.3
		var bend: float = 0.9 * sin((y2 - Y0) * 0.09)
		var c: Vector3 = Vector3(cos(a) * off2 + bend, y2, sin(a) * off2)
		# Every ring leans the same way, so the stack reads as a screw.
		var lean: Basis = Basis(Vector3(-sin(a), 0.0, cos(a)), 0.24)
		var segs: int = 12 if r2 < 3.0 else (14 if r2 < 5.0 else 16)
		U.torus(kit, Transform3D(lean, c), r2, m2, cols[i2 % cols.size()], segs, 5)
		if i2 % 2 == 1:
			var ev: float = env(y2 - dy * 0.5)
			var mv: float = minf(0.62 * dy, 0.36 * ev)
			U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, y2 - dy * 0.5, 0.0)), maxf(0.3, ev - 0.3 * dy - (0.12 * ev + 0.04)) + 0.1, 0.16, vein, 14, 4)
	return kit


## A cow, white with dark patches, head along +X.
static func cow() -> MeshKit:
	var k: MeshKit = MeshKit.new()
	var white: Color = U.gloss(U.WHITE)
	var black: Color = U.matte("#2A2A3A")
	var pink: Color = U.gloss(U.PINK)
	k.sphere(Vector3.ZERO, 1.0, white, 12, 7, true, Vector3(1.85, 1.0, 1.0))
	k.sphere(Vector3(0.5, 0.55, 0.45), 0.75, black, 8, 5, true, Vector3(1.0, 0.5, 0.35))
	k.sphere(Vector3(-0.9, 0.5, -0.5), 0.8, black, 8, 5, true, Vector3(1.0, 0.55, 0.35))
	k.sphere(Vector3(-0.2, -0.3, 0.8), 0.6, black, 8, 5, true, Vector3(1.0, 0.7, 0.3))
	k.sphere(Vector3(2.05, 0.35, 0.0), 0.7, white, 10, 6, true, Vector3(1.0, 1.0, 0.9))
	k.sphere(Vector3(2.65, 0.15, 0.0), 0.42, pink, 8, 5, true, Vector3(1.0, 0.8, 1.1))
	for sz: float in [-1.0, 1.0]:
		k.sphere(Vector3(2.35, 0.62, sz * 0.43), 0.15, U.matte(U.WHITE), 6, 4)
		k.sphere(Vector3(2.45, 0.63, sz * 0.5), 0.08, black, 5, 3)
		k.sphere(Vector3(1.95, 0.8, sz * 0.7), 0.3, pink, 6, 4, true, Vector3(1.0, 0.4, 1.0))
		k.cylinder(Vector3(2.0, 0.95, sz * 0.35), Vector3(2.05, 1.55, sz * 0.55), 0.13, 0.0, 5, U.matte(U.WARM), false, true)
	for lx: float in [-1.0, 1.0]:
		for lz: float in [-1.0, 1.0]:
			var kneed: Vector3 = Vector3(lx * 1.0 + 0.2 * lz, -1.05, lz * 0.55)
			k.cylinder(Vector3(lx * 1.0, -0.6, lz * 0.5), kneed, 0.22, 0.2, 6, white, true, true)
			k.cylinder(kneed, kneed + Vector3(0.25 * lx, -0.9, 0.2 * lz), 0.2, 0.17, 6, white, true, true)
			k.cylinder(kneed + Vector3(0.25 * lx, -0.9, 0.2 * lz), kneed + Vector3(0.28 * lx, -1.1, 0.22 * lz), 0.2, 0.2, 6, black, true, true)
	k.sphere(Vector3(0.3, -0.85, 0.0), 0.4, pink, 8, 5, true, Vector3(1.0, 0.6, 1.0))
	k.cylinder(Vector3(-1.8, 0.4, 0.0), Vector3(-2.7, -0.4, 0.0), 0.1, 0.07, 5, white, true, true)
	k.sphere(Vector3(-2.8, -0.55, 0.0), 0.28, black, 6, 4)
	return k


## A barn door torn off its hinges: red planks, white frame and a cross brace.
static func barn_door() -> MeshKit:
	var k: MeshKit = MeshKit.new()
	var red: Color = U.gloss("#C8312F")
	var white: Color = U.gloss(U.WHITE)
	k.box(Transform3D.IDENTITY, Vector3(1.5, 2.0, 0.12), red, 0.0)
	for fx: float in [-1.5, 1.5]:
		k.box(Transform3D(Basis.IDENTITY, Vector3(fx, 0.0, 0.0)), Vector3(0.14, 2.1, 0.2), white, 0.0)
	for fy: float in [-2.0, 2.0, 0.0]:
		k.box(Transform3D(Basis.IDENTITY, Vector3(0.0, fy, 0.0)), Vector3(1.6, 0.14, 0.2), white, 0.0)
	for sg: float in [-1.0, 1.0]:
		k.box(Transform3D(Basis(Vector3.BACK, sg * 0.93), Vector3(0.0, 0.0, 0.0)), Vector3(2.1, 0.12, 0.2), white, 0.0)
	for hy: float in [-1.3, 1.3]:
		k.box(Transform3D(Basis.IDENTITY, Vector3(-1.2, hy, 0.15)), Vector3(0.5, 0.12, 0.05), U.matte("#2A2A3A"), 0.0)
	k.sphere(Vector3(1.0, 0.0, 0.2), 0.16, U.metal(U.GOLD), 6, 4)
	return k


## A bike with its wheels bent a little, frame in coral.
static func bicycle() -> MeshKit:
	var k: MeshKit = MeshKit.new()
	var navy: Color = U.matte("#2A2A3A")
	var frame: Color = U.gloss(U.CORAL)
	var steel: Color = U.metal(U.WARM)
	for wx: float in [-1.6, 1.6]:
		var w: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(wx, 0.0, 0.0))
		U.torus(k, w, 1.2, 0.13, navy, 16, 5)
		k.sphere(Vector3(wx, 0.0, 0.0), 0.22, steel, 6, 4)
		for sp: int in 8:
			var sa: float = TAU * float(sp) / 8.0
			U.tube(k, Vector3(wx, 0.0, 0.0), Vector3(wx, sin(sa) * 1.15, cos(sa) * 1.15), 0.045, 0.045, steel, 4, false)
	var bb: Vector3 = Vector3(-0.1, -0.2, 0.0)
	var seat_top: Vector3 = Vector3(-0.55, 1.35, 0.0)
	var head: Vector3 = Vector3(1.1, 1.3, 0.0)
	U.tube(k, bb, seat_top, 0.13, 0.13, frame, 6, true)
	U.tube(k, seat_top, head, 0.13, 0.13, frame, 6, true)
	U.tube(k, bb, head, 0.13, 0.13, frame, 6, true)
	U.tube(k, Vector3(-1.6, 0.0, 0.0), bb, 0.1, 0.1, frame, 6, true)
	U.tube(k, Vector3(-1.6, 0.0, 0.0), seat_top, 0.1, 0.1, frame, 6, true)
	U.tube(k, head, Vector3(1.6, 0.0, 0.0), 0.11, 0.11, steel, 6, true)
	U.tube(k, head, head + Vector3(-0.1, 0.5, 0.0), 0.08, 0.08, steel, 5, true)
	U.tube(k, head + Vector3(-0.1, 0.5, -0.8), head + Vector3(-0.1, 0.5, 0.8), 0.09, 0.09, steel, 6, true)
	for gz: float in [-0.8, 0.8]:
		k.sphere(head + Vector3(-0.1, 0.5, gz), 0.16, navy, 6, 4)
	k.box(Transform3D(Basis.IDENTITY, seat_top + Vector3(0.0, 0.2, 0.0)), Vector3(0.5, 0.12, 0.22), navy, 0.04)
	return k


## An umbrella, striped sun and magenta, a rib broken, shaft bent.
static func umbrella() -> MeshKit:
	var k: MeshKit = MeshKit.new()
	var sun: Color = U.gloss(U.SUN)
	var mag: Color = U.gloss(U.MAGENTA)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(2.2, 0.0), Vector2(2.05, 0.5), Vector2(1.5, 0.95), Vector2(0.8, 1.25), Vector2(0.0, 1.35)])
	k.lathe(Transform3D.IDENTITY, prof, 8, sun, false, 0.0, PackedColorArray([sun, mag]))
	k.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(2.2, 0.0)]), 8, U.matte("#6B4BB8"), false)
	U.tube(k, Vector3(0.0, 1.35, 0.0), Vector3(0.0, 1.8, 0.0), 0.08, 0.02, U.metal(U.GOLD), 5, true)
	U.tube(k, Vector3(0.0, 0.0, 0.0), Vector3(0.1, -1.4, 0.0), 0.09, 0.09, U.metal(U.WARM), 6, true)
	U.tube(k, Vector3(0.1, -1.4, 0.0), Vector3(0.45, -2.1, 0.0), 0.09, 0.09, U.metal(U.WARM), 6, true)
	U.torus(k, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.45, -2.1, 0.0) + Vector3(0.35, 0.0, 0.0)), 0.36, 0.1, U.gloss(U.CORAL), 10, 5)
	for rb: int in 8:
		var ra: float = TAU * (float(rb) + 0.5) / 8.0
		U.tube(k, Vector3(cos(ra) * 2.2, 0.0, sin(ra) * 2.2), Vector3(cos(ra) * 2.6, -0.35, sin(ra) * 2.6), 0.05, 0.03, U.metal(U.WARM), 4, true)
	return k


## A tractor wheel: a fat black tire with lugs, a red hub and spokes. Faces +Z.
static func tractor_wheel() -> MeshKit:
	var k: MeshKit = MeshKit.new()
	var tire: Color = U.matte("#262633")
	var hub: Color = U.gloss("#C8312F")
	U.torus(k, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 1.5, 0.55, tire, 14, 6)
	for lg: int in 10:
		var la: float = TAU * float(lg) / 10.0
		k.box(Transform3D(Basis(Vector3.BACK, la), Vector3(cos(la) * 2.0, sin(la) * 2.0, 0.0)), Vector3(0.18, 0.2, 0.6), tire, 0.0)
	k.cylinder(Vector3(0.0, 0.0, -0.4), Vector3(0.0, 0.0, 0.4), 0.7, 0.7, 10, hub, true, true)
	for sp: int in 4:
		var sa: float = TAU * float(sp) / 4.0 + 0.4
		U.tube(k, Vector3.ZERO, Vector3(cos(sa) * 1.5, sin(sa) * 1.5, 0.0), 0.12, 0.12, U.metal(U.WARM), 5, true)
	return k


## A mailbox on a snapped post, flag up.
static func mailbox() -> MeshKit:
	var k: MeshKit = MeshKit.new()
	var blue: Color = U.gloss(U.ROYAL)
	k.cylinder(Vector3(0.0, -2.0, 0.0), Vector3(0.0, -0.3, 0.0), 0.2, 0.17, 6, U.matte("#8A5E3C"), true, true)
	k.cylinder(Vector3(0.0, -0.4, 0.0), Vector3(0.5, 0.3, 0.0), 0.15, 0.15, 5, U.matte("#8A5E3C"), true, true)
	k.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), Vector3(1.0, 0.45, 0.5), blue, 0.12)
	k.dome(Vector3(0.0, 0.85, 0.0), 0.5, blue, 8, 4, 0.7)
	k.box(Transform3D(Basis.IDENTITY, Vector3(1.02, 0.5, 0.0)), Vector3(0.05, 0.4, 0.42), U.matte("#2A2A3A"), 0.0)
	k.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.52)), Vector3(0.6, 0.18, 0.03), U.gloss(U.WHITE), 0.0)
	k.box(Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.2, -0.52)), Vector3(0.07, 0.5, 0.05), U.gloss(U.RED), 0.0)
	k.box(Transform3D(Basis.IDENTITY, Vector3(0.1, 1.6, -0.52)), Vector3(0.38, 0.22, 0.04), U.gloss(U.RED), 0.02)
	return k


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var violet: Color = U.gloss(U.VIOLET)
	var deep: Color = U.gloss("#5A33B0")
	var storm: Color = U.matte("#6E6A93")
	var gray: Color = U.matte("#A7A9C2")
	var pale: Color = U.matte("#D6D8E8")
	var dust_a: Color = U.matte("#A08A78")
	var dust_b: Color = U.matte("#7C6A62")
	var night: Color = U.matte("#2F2B54")
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var sun: Color = U.gloss(U.SUN)
	var coral: Color = U.gloss(U.CORAL)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var dark_steel: Color = U.metal("#4A4F78")
	var lit_sun: Color = U.glow(U.SUN)
	var lit_pink: Color = U.glow(U.PINK)
	var lit_mint: Color = U.glow(U.MINT)
	var lit_vio: Color = U.glow("#B79BFF")
	var bulbs: Array[Color] = [lit_sun, lit_pink, lit_mint]
	var soil: Color = U.matte("#6E4A36")
	var soil_hi: Color = U.matte("#8A6246")
	var wheat: Color = U.matte("#E0B24A")
	var crop: Color = U.matte("#5FA84A")
	var wood: Color = U.matte("#9A6A44")
	var wood_dk: Color = U.matte("#6E4A32")
	# ---- The ground: torn farmland ----------------------------------------------
	kit.block(Vector3(-10.2, 0.0, -10.2), Vector3(10.2, GROUND, 10.2), soil, 0.2, 1)
	kit.block(Vector3(-9.6, GROUND, -9.6), Vector3(9.6, GROUND + 0.08, 9.6), soil_hi, 0.03, 1)
	# Furrows in the left half, golden wheat back right, green rows front left.
	for fi: int in 11:
		var fx: float = -9.2 + float(fi) * 0.85
		for zs: float in [-1.0, 1.0]:
			var cut: float = 0.0
			if absf(fx) < 6.4:
				cut = sqrt(6.4 * 6.4 - fx * fx)
			var z_in: float = maxf(cut, 0.0)
			if zs > 0.0 and fx > -3.2:
				continue
			if 9.2 - z_in < 0.6:
				continue
			var zc: float = zs * (z_in + 9.2) * 0.5
			kit.box(Transform3D(Basis.IDENTITY, Vector3(fx, GROUND + 0.14, zc)), Vector3(0.28, 0.14, (9.2 - z_in) * 0.5), soil if fi % 2 == 0 else U.matte("#5A3C2C"), 0.0)
	for wk: int in 9:
		var wx: float = 3.2 + float(wk) * 0.72
		kit.box(Transform3D(Basis.IDENTITY, Vector3(wx, GROUND + 0.35, -6.2)), Vector3(0.24, 0.34, 3.0), wheat if wk % 2 == 0 else U.matte("#C99A3C"), 0.0)
	for ci: int in 6:
		var cz: float = 1.6 + float(ci) * 1.25
		kit.box(Transform3D(Basis.IDENTITY, Vector3(-7.2, GROUND + 0.22, cz)), Vector3(2.2, 0.2, 0.34), crop if ci % 2 == 0 else U.matte("#7CC25A"), 0.0)
	# The foot of the funnel: a crater lip of torn earth and stones.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, GROUND, 0.0)), PackedVector2Array([Vector2(1.0, 0.1), Vector2(1.9, 0.35), Vector2(2.9, 1.05), Vector2(3.9, 0.7), Vector2(5.2, 0.25), Vector2(6.4, 0.0)]), 22, soil_hi, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, GROUND, 0.0)), PackedVector2Array([Vector2(2.3, 0.5), Vector2(3.0, 1.1), Vector2(3.5, 0.9), Vector2(3.9, 0.7)]), 14, dust_a, true)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1507
	for st: int in 16:
		var sa: float = TAU * float(st) / 16.0 + rng.randf() * 0.3
		var sr: float = 2.7 + rng.randf() * 2.4
		var sh: float = 0.3 + rng.randf() * 0.5
		kit.box(Transform3D(Basis(Vector3.UP, sa) * Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3)), Vector3(cos(sa) * sr, GROUND + 0.75 + sh * 0.3 - sr * 0.08, sin(sa) * sr)), Vector3(0.45 + rng.randf() * 0.35, sh, 0.4 + rng.randf() * 0.3), U.matte("#9A98B0") if st % 3 != 0 else U.matte("#7A7898"), 0.04)
	# Glowing veins in the churned earth.
	for vi: int in 6:
		var va: float = TAU * float(vi) / 6.0 + 0.4
		var v0: Vector3 = Vector3(cos(va) * 3.4, GROUND + 0.5, sin(va) * 3.4)
		var v1: Vector3 = Vector3(cos(va + 0.35) * 5.8, GROUND + 0.1, sin(va + 0.35) * 5.8)
		U.tube(kit, v0, v1, 0.1, 0.07, lit_vio, 4, false)
	# Hay bales, fence, planks.
	for hb: Array in [[-4.6, 7.2, 0.3], [-3.2, 8.2, -0.4], [-4.0, 7.8, 1.2], [8.2, 3.2, 0.7]]:
		var hp: Vector3 = Vector3(float(hb[0]), GROUND + 0.7, float(hb[1]))
		H.lying(kit, hp, Vector3(cos(float(hb[2])), 0.0, sin(float(hb[2]))), 1.6, 0.7, U.matte("#D8B65A"))
		for bd: float in [-0.4, 0.4]:
			var bc: Vector3 = hp + Vector3(cos(float(hb[2])), 0.0, sin(float(hb[2]))) * bd
			U.torus(kit, Transform3D(Basis(Vector3(-sin(float(hb[2])), 0.0, cos(float(hb[2]))), PI * 0.5) * Basis(Vector3.UP, 0.0), bc), 0.7, 0.04, U.matte("#8A6A2A"), 10, 4)
	var posts: Array[Vector3] = []
	for pi: int in 7:
		posts.append(Vector3(-9.6 + float(pi) * 1.5, GROUND, 9.5))
	for pj: int in 5:
		posts.append(Vector3(9.5, GROUND, 8.2 - float(pj) * 1.8))
	for pk: int in posts.size():
		var pp: Vector3 = posts[pk]
		var lean: float = 0.0 if pk % 4 != 2 else 0.4
		var pb: Basis = Basis(Vector3.BACK, lean) if pp.z > 9.0 else Basis(Vector3.RIGHT, lean)
		kit.box(Transform3D(pb, pp + Vector3(0.0, 0.7, 0.0) + pb * Vector3(0.0, 0.0, 0.0)), Vector3(0.14, 0.75, 0.14), wood, 0.0)
		if pk < posts.size() - 1 and pk != 6 and pk % 3 != 1:
			var qq: Vector3 = posts[pk + 1]
			for rh: float in [0.55, 1.05]:
				var a0: Vector3 = pp + Vector3(0.0, rh, 0.0)
				var b0: Vector3 = qq + Vector3(0.0, rh + (0.0 if pk % 2 == 0 else -0.25), 0.0)
				U.tube(kit, a0, b0, 0.07, 0.07, wood_dk if rh < 0.8 else wood, 5, true)
	# A broken board lying on the ground.
	kit.box(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.1), Vector3(-1.6, GROUND + 0.1, 8.6)), Vector3(1.0, 0.06, 0.14), wood, 0.02)
	kit.box(Transform3D(Basis(Vector3.UP, -0.7), Vector3(2.6, GROUND + 0.08, 7.6)), Vector3(0.8, 0.06, 0.14), wood_dk, 0.02)
	# The windmill, leaning away from the storm, its blades turn on a part.
	var wp: Vector3 = Vector3(-8.5, GROUND, -8.5)
	var out_dir: Vector3 = Vector3(-0.7071, 0.0, -0.7071)
	var in_dir: Vector3 = -out_dir
	var up_t: Vector3 = (Vector3.UP + out_dir * tan(0.13)).normalized()
	var tf: Transform3D = MeshKit.frame_between(wp, wp + up_t * 9.4)
	var tower_prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.7, 0.0), Vector2(1.5, 1.0), Vector2(1.15, 8.4), Vector2(1.3, 9.0), Vector2(0.0, 9.0)])
	kit.lathe(tf, tower_prof, 8, white, false, 0.0, PackedColorArray([white, U.gloss("#C8312F")]))
	kit.lathe(tf, PackedVector2Array([Vector2(1.4, 8.9), Vector2(1.5, 9.2), Vector2(0.0, 11.2)]), 8, U.gloss("#C8312F"), true, 0.0)
	var top: Vector3 = wp + up_t * 9.1
	kit.box(Transform3D(tf.basis, wp + up_t * 1.6 + in_dir * 1.2), Vector3(0.32, 0.5, 0.05), navy, 0.02)
	for wy: float in [3.6, 6.0]:
		kit.box(Transform3D(tf.basis, wp + up_t * wy + in_dir * 1.25), Vector3(0.3, 0.3, 0.04), U.glass(U.SKY), 0.0)
	var hub: Vector3 = top + in_dir * 1.5 + Vector3(0.0, 0.3, 0.0)
	U.tube(kit, top + Vector3(0.0, 0.3, 0.0), hub, 0.3, 0.3, gold, 8, true)
	# A grain silo in the other back corner, cracked open at the top and leaning.
	var sp0: Vector3 = Vector3(8.3, GROUND, -8.3)
	var s_up: Vector3 = (Vector3.UP + Vector3(0.7071, 0.0, -0.7071) * tan(0.11)).normalized()
	var sf: Transform3D = MeshKit.frame_between(sp0, sp0 + s_up * 9.0)
	kit.lathe(sf, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.55, 0.0), Vector2(1.45, 8.2), Vector2(1.5, 8.6), Vector2(1.1, 9.0), Vector2(0.0, 8.9)]), 10, steel, false, 0.0, PackedColorArray([steel, U.metal("#8D96BE")]))
	for sb: float in [1.5, 3.4, 5.3, 7.2]:
		U.torus(kit, Transform3D(sf.basis, sp0 + s_up * sb), 1.55 - 0.03 * sb, 0.1, dark_steel, 12, 4)
	kit.lathe(sf * Transform3D(Basis.IDENTITY, Vector3(0.0, 8.6, 0.0)), PackedVector2Array([Vector2(1.3, 0.0), Vector2(1.0, 0.5), Vector2(0.4, 0.2), Vector2(0.3, 0.05)]), 10, U.matte("#2F2B54"), true)
	kit.box(Transform3D(sf.basis, sp0 + s_up * 1.0 + Vector3(-0.9, 0.0, 0.9)), Vector3(0.5, 0.8, 0.12), navy, 0.0)
	# A snapped telephone pole with its wires hanging, front left.
	var pp0: Vector3 = Vector3(-8.6, GROUND, 8.6)
	var p_up: Vector3 = (Vector3.UP + Vector3(-0.7071, 0.0, 0.7071) * tan(0.4)).normalized()
	U.tube(kit, pp0, pp0 + p_up * 7.0, 0.3, 0.22, wood_dk, 7, true)
	kit.box(Transform3D(MeshKit.frame_between(pp0, pp0 + p_up * 7.0).basis * Basis(Vector3.RIGHT, 0.0), pp0 + p_up * 6.2), Vector3(1.4, 0.12, 0.12), wood, 0.02)
	for pw: float in [-1.1, 1.1]:
		U.ball(kit, pp0 + p_up * 6.4 + Vector3(0.7071, 0.0, 0.7071) * pw + Vector3(0.0, 0.1, 0.0), 0.16, U.glass(U.TEAL), 6, 4)
		U.cable(kit, pp0 + p_up * 6.4 + Vector3(0.7071, 0.0, 0.7071) * pw, Vector3(-4.6 + pw * 0.4, GROUND + 0.3, 6.0), 0.4, U.matte("#2A2A3A"), 8, 0.05)
	# Control booth and a sign at the front.
	U.booth(kit, Vector3(6.4, GROUND, 8.4), 0.0, white, coral, sun, U.glass(U.SKY), lit_sun)
	U.sign_board(kit, Vector3(1.6, GROUND, 8.8), 0.0, 4.4, 1.0, navy, gold, lit_sun, steel)
	U.plate(kit, H1.bolt_outline(0.5), 0.1, Transform3D(Basis.IDENTITY, Vector3(0.6, GROUND + 1.47, 8.96)), lit_sun)
	U.plate(kit, H1.bolt_outline(0.5), 0.1, Transform3D(Basis.IDENTITY, Vector3(2.6, GROUND + 1.47, 8.96)), lit_vio)
	U.ball(kit, Vector3(1.6, GROUND + 1.47, 8.96), 0.22, lit_pink, 6, 4)
	H.paint(kit, [violet, sun, white, soil] as Array[Color])
	result.lights = [Vector3(0.0, 47.0, 0.0), Vector3(0.0, 20.0, 0.0), Vector3(0.0, 2.0, 0.0), Vector3(3.0, 2.0, 8.0)]
	# ---- Parts --------------------------------------------------------------------
	# The funnel in three layers at three speeds.
	var cols_a: Array[Color] = [dust_a, dust_b, dust_a, storm, dust_b, gray]
	var cols_b: Array[Color] = [gray, violet, storm, pale, deep, gray, storm]
	var cols_c: Array[Color] = [deep, storm, violet, night, gray, deep, storm]
	var la: MeshKit = funnel_layer(Y0, 15.0, 7, 0.0, cols_a, night, lit_vio)
	H.paint(la, [violet, sun, white, soil] as Array[Color])
	var ia: int = ContentUtil.add_part(result, la, Transform3D.IDENTITY, -1, "spin", Vector3.UP, 0.4, 0.0, 0.0)
	ContentUtil.set_idle(result, ia, 0.6)
	var lb: MeshKit = funnel_layer(15.0, 29.0, 7, 1.0, cols_b, night, lit_vio)
	H.paint(lb, [violet, sun, white, soil] as Array[Color])
	var ib: int = ContentUtil.add_part(result, lb, Transform3D.IDENTITY, -1, "spin", Vector3.UP, -0.55, 0.0, 0.0)
	ContentUtil.set_idle(result, ib, 0.6)
	var lc: MeshKit = funnel_layer(29.0, 45.6, 6, 2.0, cols_c, night, lit_vio)
	# The storm cloud on top, a wide dark anvil with lightning glowing inside.
	# A flat anvil: a wide dark plate with a ridge of lumps on top.
	lc.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 43.4, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(11.0, 0.3), Vector2(15.5, 1.5), Vector2(15.0, 2.6), Vector2(9.0, 3.6), Vector2(0.0, 3.9)]), 14, U.matte("#443F70"), true, 0.0, PackedColorArray([U.matte("#443F70"), U.matte("#5A5590")]))
	H.cloud(lc, Vector3(0.0, 44.6, 0.0), 14.0, 4.6, U.matte("#5A5590"), U.matte("#7C78AE"), U.matte("#8E8ABE"), lit_vio, 77, 6)
	for sk: int in 0:
		var ska: float = TAU * float(sk) / 4.0 + 0.2
		lc.sphere(Vector3(cos(ska) * 7.6, 44.2, sin(ska) * 7.6), 1.3 + 0.3 * float(sk % 3), U.matte("#38345E"), 8, 4, true, Vector3(1.0, 0.8, 1.0))
	lc.sphere(Vector3(0.0, 46.3, 0.0), 3.0, lit_sun, 8, 5)
	lc.sphere(Vector3(8.4, 45.0, 5.6), 1.8, lit_vio, 6, 4)
	lc.sphere(Vector3(-7.5, 45.2, -7.0), 2.0, lit_sun, 6, 4)
	lc.sphere(Vector3(-5.0, 45.0, 8.6), 1.6, lit_vio, 6, 4)
	for bk: int in 3:
		var ba: float = TAU * float(bk) / 3.0 + 0.55
		var bo: PackedVector2Array = H.zig_outline(8.0, 1.8, 5, 1.1, 40 + bk)
		var bb: Basis = Basis(Vector3.UP, -ba + PI * 0.5)
		U.plate(lc, bo, 0.34, Transform3D(bb, Vector3(cos(ba) * 13.0, 40.6, sin(ba) * 13.0)), lit_sun if bk % 2 == 0 else lit_vio)
	# Things caught in the storm, a third bigger than life so they read from far.
	var debris: Array[Dictionary] = [
		{"k": cow(), "a": 0.0, "y": 37.0, "bank": 0.5, "roll": 2.4, "s": 3.4},
		{"k": barn_door(), "a": 1.6, "y": 40.6, "bank": -0.5, "roll": 0.5, "s": 3.0},
		{"k": tractor_wheel(), "a": 3.2, "y": 35.6, "bank": 0.4, "roll": 0.3, "s": 2.6},
		{"k": mailbox(), "a": 4.7, "y": 39.0, "bank": 0.6, "roll": -0.7, "s": 3.0},
	]
	for d: Dictionary in debris:
		var da: float = float(d["a"])
		var tang: Vector3 = Vector3(-sin(da), 0.0, cos(da))
		# Local X goes along the tangent, so each thing flies round the funnel.
		var bas: Basis = Basis(Vector3.UP, -atan2(tang.z, tang.x)) * Basis(Vector3.BACK, float(d["bank"])) * Basis(Vector3.RIGHT, float(d["roll"]))
		bas = bas.scaled(Vector3.ONE * float(d["s"]))
		var xf: Transform3D = Transform3D(bas, Vector3(cos(da) * DEBRIS_R, float(d["y"]), sin(da) * DEBRIS_R))
		lc.append_kit(d["k"] as MeshKit, xf)
		# A wind streak behind each thing.
		U.torus(lc, Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.0, float(d["y"]) - 0.6, 0.0)), DEBRIS_R - 3.6, 0.22, lit_vio, 16, 4)
	H.paint(lc, [violet, sun, white, soil] as Array[Color])
	var ic: int = ContentUtil.add_part(result, lc, Transform3D.IDENTITY, -1, "spin", Vector3.UP, 0.75, 0.0, 0.0)
	ContentUtil.set_idle(result, ic, 0.6)
	# The riders' carriage: lift, tilt, then the spin of the ring.
	var runner: MeshKit = MeshKit.new()
	runner.box(Transform3D.IDENTITY, Vector3(0.06, 0.06, 0.06), gold, 0.0)
	var lift_i: int = ContentUtil.add_part(result, runner, Transform3D(Basis.IDENTITY, Vector3(0.0, PIVOT_Y, 0.0)), -1, "lift", Vector3.UP, 0.0, LIFT, 0.0)
	var tilt_k: MeshKit = MeshKit.new()
	tilt_k.box(Transform3D.IDENTITY, Vector3(0.06, 0.06, 0.06), gold, 0.0)
	var tilt_i: int = ContentUtil.add_part(result, tilt_k, Transform3D.IDENTITY, lift_i, "tilt", Vector3.RIGHT, 0.45, 0.25, 0.0)
	var ring: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = []
	# The deck: a broad dish with a thick underside, white and violet sectors.
	U.sectors(ring, 0.0, RING_IN, RING_OUT - 0.2, violet, white, 24)
	ring.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(RING_OUT - 0.2, 0.0), Vector2(RING_OUT, -0.2), Vector2(RING_OUT - 0.5, -1.0), Vector2(RING_IN + 0.9, -1.1), Vector2(RING_IN + 0.1, -0.5), Vector2(RING_IN, 0.0)]), 24, deep, true)
	U.annulus(ring, 0.02, SEAT_R + 0.55, SEAT_R + 0.7, sun, 24)
	U.annulus(ring, 0.02, SEAT_R - 0.7, SEAT_R - 0.55, sun, 24)
	U.torus(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), RING_OUT - 0.05, 0.2, gold, 24, 6)
	U.torus(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), RING_IN + 0.05, 0.18, gold, 20, 6)
	U.torus(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 0.0)), RING_OUT - 0.15, 0.1, steel, 24, 5)
	for rp: int in 12:
		var rpa: float = TAU * (float(rp) + 0.5) / 12.0
		U.tube(ring, Vector3(cos(rpa) * (RING_OUT - 0.15), 0.0, sin(rpa) * (RING_OUT - 0.15)), Vector3(cos(rpa) * (RING_OUT - 0.15), 1.05, sin(rpa) * (RING_OUT - 0.15)), 0.09, 0.09, steel, 5, true)
	U.bulb_circle(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), RING_OUT + 0.2, 24, 0.17, bulbs)
	U.bulb_circle(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), RING_IN - 0.18, 14, 0.11, bulbs)
	U.bulb_circle(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.75, 0.0)), RING_OUT - 0.7, 12, 0.11, [lit_vio, lit_sun] as Array[Color])
	U.torus(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.95, 0.0)), RING_OUT - 0.9, 0.2, lit_vio, 24, 4)
	# The collar round the funnel, with eight thick spokes out to the deck.
	ring.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.3, -2.6), Vector2(3.9, -2.5), Vector2(4.1, -1.6), Vector2(3.9, -0.7), Vector2(3.3, -0.6), Vector2(3.2, -1.6), Vector2(3.3, -2.6)]), 18, white, true)
	U.torus(ring, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.6, 0.0)), 4.12, 0.16, lit_sun, 18, 5)
	for sk: int in 8:
		var sa2: float = TAU * float(sk) / 8.0 + 0.2
		var d_out: Vector3 = Vector3(cos(sa2), 0.0, sin(sa2))
		var a_in: Vector3 = d_out * 3.9 + Vector3(0.0, -1.5, 0.0)
		var b_out: Vector3 = d_out * (RING_IN + 0.8) + Vector3(0.0, -0.7, 0.0)
		var mid: Vector3 = (a_in + b_out) * 0.5
		var fwd: Vector3 = (b_out - a_in)
		var yaw_b: Basis = Basis(Vector3.UP, -atan2(d_out.z, d_out.x)) * Basis(Vector3.BACK, atan2(fwd.y, Vector2(fwd.x, fwd.z).length()))
		ring.box(Transform3D(yaw_b, mid), Vector3(fwd.length() * 0.5, 0.42, 0.2), deep if sk % 2 == 0 else violet, 0.06)
		U.tube(ring, a_in + Vector3(0.0, 0.5, 0.0), b_out + Vector3(0.0, 0.5, 0.0), 0.16, 0.16, steel, 6, true)
	for i2: int in 24:
		var a2: float = TAU * float(i2) / 24.0
		var o: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		var at: Vector3 = o * SEAT_R + Vector3(0.0, 0.18, 0.0)
		var sxf: Transform3D = H1.seat_at(at, o)
		H1.seat(ring, sxf, sun if i2 % 2 == 0 else coral, navy, 0.62, false)
		seats.append(sxf)
	H.paint(ring, [violet, sun, white, navy] as Array[Color])
	var spin_i: int = ContentUtil.add_part(result, ring, Transform3D.IDENTITY, tilt_i, "spin", Vector3.UP, -1.1, 0.0, 0.0)
	for sxf2: Transform3D in seats:
		ContentUtil.add_seat(result, spin_i, sxf2)
	# The windmill's blades, four sails with a bent one.
	var blades: MeshKit = MeshKit.new()
	blades.sphere(Vector3.ZERO, 0.45, gold, 8, 5)
	for bi: int in 4:
		var ba2: float = TAU * float(bi) / 4.0
		var bdir: Vector3 = Vector3(cos(ba2), sin(ba2), 0.0)
		var bsid: Vector3 = Vector3(-bdir.y, bdir.x, 0.0)
		var blen: float = 4.6 if bi != 2 else 3.2
		U.tube(blades, bdir * 0.4, bdir * blen, 0.1, 0.07, wood_dk, 5, true)
		for rr: float in [0.4, 0.8, 1.2, 1.6, 2.0]:
			if rr * 1.5 < blen:
				blades.box(Transform3D(Basis(Vector3.BACK, ba2), bdir * (0.9 + rr * 1.1) + Vector3(0.0, 0.0, 0.0) + bsid * 0.0), Vector3(0.12, 0.04, 0.5), wood, 0.0)
		blades.box(Transform3D(Basis(Vector3.BACK, ba2), bdir * (0.5 + blen * 0.5) + bsid * 0.45 + Vector3(0.0, 0.0, 0.06)), Vector3((blen - 0.7) * 0.5, 0.45, 0.04), white if bi % 2 == 0 else U.gloss("#C8312F"), 0.0)
	var wb: Basis = Basis(Vector3.UP, atan2(in_dir.x, in_dir.z))
	var wi: int = ContentUtil.add_part(result, blades, Transform3D(wb, hub), -1, "spin", Vector3.BACK, 1.0, 0.0, 0.0)
	ContentUtil.set_idle(result, wi, 0.5)
	return ContentUtil.finish(result, kit)
