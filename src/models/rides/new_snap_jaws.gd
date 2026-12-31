# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Snap Jaws, 3 by 3 tiles, 26 m. A dragon rises from its lair as a tall scaly
## neck. A ring of eight seats is its lower jaw: it creeps up the neck, waits
## with its fangs between the dragon's upper teeth, then snaps down. The head
## sways, the wings flap, smoke curls from the nostrils. Teal and mint scales,
## sun yellow belly, orange horns, violet wings, gold treasure.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_f.gd")

const NECK_TOP: float = 19.2
const RISE: float = 14.5
const CAR_Y: float = 2.3
const JAW_R: float = 3.9


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var teal: Color = U.gloss(U.TEAL)
	var mint: Color = U.gloss(U.MINT)
	var sun: Color = U.gloss(U.SUN)
	var orange: Color = U.gloss(U.ORANGE)
	var violet: Color = U.gloss(U.VIOLET)
	var coral: Color = U.gloss(U.CORAL)
	var white: Color = U.gloss(U.WHITE)
	var bone: Color = U.gloss(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var navy: Color = U.matte(U.NAVY)
	var eye: Color = U.glow(U.SUN)
	var ember: Color = U.glow(U.ORANGE)
	var bulbs: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	var deck: float = _rocks(kit, mint, sun, U.gloss(U.SKY), bulbs)
	_neck(kit, deck, teal, mint, sun, orange, gold, bulbs)
	_lair(kit, deck, teal, mint, sun, orange, coral, white, bone, gold, steel, navy, eye)
	var flame_pos: Array[Vector3] = []
	for k: int in 4:
		var a: float = PI * 0.12 + PI * 0.5 * float(k) + (0.0 if k % 2 == 0 else PI * 0.24)
		var p: Vector3 = Vector3(cos(a) * 4.95, deck, sin(a) * 4.95)
		_brazier(kit, p, bone, gold)
		flame_pos.append(p + Vector3(0.0, 1.45, 0.0))
	# Head, with its wings and smoke as parts on it.
	var head: MeshKit = MeshKit.new()
	_head(head, teal, mint, sun, orange, coral, white, bone, navy, eye, violet)
	var head_i: int = ContentUtil.add_part(result, head, Transform3D(Basis.IDENTITY, Vector3(0.0, NECK_TOP, 0.0)), -1, "swing", Vector3.RIGHT, 0.3, 0.035, 0.0)
	for s: float in [-1.0, 1.0]:
		var wing: MeshKit = MeshKit.new()
		_wing(wing, s, violet, magenta_of(), orange, gold)
		ContentUtil.add_part(result, wing, Transform3D(Basis(Vector3.RIGHT, -0.5).scaled(Vector3.ONE * 1.25), Vector3(s * 2.9, 2.3, -1.6)), head_i, "swing", Vector3(0.0, 0.0, s), 0.55, 0.32, 0.0)
	for k2: int in 3:
		var puff: MeshKit = MeshKit.new()
		var pr: float = 0.34 + 0.09 * float(k2)
		puff.sphere(Vector3.ZERO, pr, U.tone(U.matte(U.VIOLET), 0.72), 7, 4, true)
		var sx: float = -0.45 if k2 % 2 == 0 else 0.45
		ContentUtil.add_part(result, puff, Transform3D(Basis.IDENTITY, Vector3(sx, 1.7 + 0.5 * float(k2), 9.0 + 0.3 * float(k2))), head_i, "bob", Vector3.UP, 0.45 + 0.1 * float(k2), 0.7, 0.33 * float(k2))
	for k3: int in 4:
		var fl: MeshKit = MeshKit.new()
		N.flame(fl, Vector3.ZERO, 1.1, 0.34, ember, eye)
		ContentUtil.add_part(result, fl, Transform3D(Basis.IDENTITY, flame_pos[k3]), -1, "bob", Vector3.UP, 1.3 + 0.17 * float(k3), 0.1, 0.25 * float(k3))
	# The jaw: a ring of seats that climbs the neck.
	var jaw: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = _jaw(jaw, coral, orange, white, magenta_of(), gold, steel, sun, bulbs)
	var jaw_i: int = ContentUtil.add_part(result, jaw, Transform3D(Basis.IDENTITY, Vector3(0.0, CAR_Y, 0.0)), -1, "drop", Vector3.UP, 0.25, RISE, 0.0)
	for xf: Transform3D in seats:
		ContentUtil.add_seat(result, jaw_i, xf)
	result.lights = [Vector3(0.0, NECK_TOP + 2.2, 3.8), Vector3(3.5, deck + 2.0, 3.5), Vector3(-3.5, deck + 2.0, -3.5)]
	# Paint: Scales, Jaw, Wings, Base.
	var own: Array[Color] = [teal, coral, violet, mint]
	N.paint(kit, own)
	N.paint(head, own)
	N.paint(jaw, own)
	return ContentUtil.finish(result, kit)


static func magenta_of() -> Color:
	return U.gloss(U.MAGENTA)


# The neck centre line leans a little one way, then the other, ending at x 0.
static func neck_x(y: float, deck: float) -> float:
	var u: float = clampf((y - deck) / (NECK_TOP - deck), 0.0, 1.0)
	return 0.4 * sin(u * TAU) * (1.0 - u * 0.3)


# The neck: a mound, then stacked scale discs with belly plates, back spikes
# and gold collars with a ring of small lights. It follows the S bend.
static func _neck(kit: MeshKit, deck: float, teal: Color, mint: Color, sun: Color, orange: Color, gold: Color, bulbs: Array[Color]) -> void:
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(3.4, deck), Vector2(2.8, deck + 0.5), Vector2(2.2, deck + 1.0), Vector2(1.9, deck + 1.7), Vector2(1.75, deck + 2.4)]), 18, teal, true)
	var y: float = deck + 2.4
	var k: int = 0
	var span: float = NECK_TOP - deck - 2.4
	while y < NECK_TOP - 0.3:
		var c: Color = teal if k % 2 == 0 else mint
		var f: float = (y - deck - 2.4) / span
		var rr: float = 1.75 - 0.6 * f + 0.06 * sin(float(k) * 0.9)
		var cx: float = neck_x(y + 0.6, deck)
		U.ball(kit, Vector3(cx, y + 0.6, 0.0), rr, c, 14, 7, Vector3(1.0, 0.62, 1.0))
		# A belly plate that follows the neck: a flat ellipse on the front.
		U.ball(kit, Vector3(cx, y + 0.6, rr * 0.86), 1.0, sun if k % 2 == 0 else U.tone(sun, 0.35), 8, 5, Vector3(rr * 0.5, 0.42, 0.3))
		# Back spike: a fin that gets smaller going up.
		var bz: float = -rr * 0.9
		var sl: float = 1.05 - 0.4 * f
		kit.tri_flat(Vector3(cx, y + 0.1, bz), Vector3(cx, y + 1.0, bz), Vector3(cx, y + 1.25, bz - sl), U.glow(U.ORANGE), Vector3.RIGHT)
		kit.tri_flat(Vector3(cx, y + 0.1, bz), Vector3(cx, y + 1.0, bz), Vector3(cx, y + 1.25, bz - sl), U.glow(U.ORANGE), Vector3.LEFT)
		if k % 4 == 3:
			U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(cx, y + 1.2, 0.0)), rr + 0.12, 0.13, gold, 16, 5)
			for j: int in 8:
				var a: float = TAU * float(j) / 8.0
				U.bulb(kit, Vector3(cx + cos(a) * (rr + 0.2), y + 1.2, sin(a) * (rr + 0.2)), 0.1, bulbs[j % 2])
		y += 1.2
		k += 1
	U.tube(kit, Vector3(0.0, y - 0.3, 0.0), Vector3(0.0, NECK_TOP + 0.3, 0.0), 1.15, 1.15, teal, 12, true)


# Everything on the ground: a sign, a hoard, an egg nest, a coiled tail.
static func _lair(kit: MeshKit, deck: float, teal: Color, mint: Color, sun: Color, orange: Color, coral: Color, white: Color, bone: Color, gold: Color, steel: Color, navy: Color, eye: Color) -> void:
	# The tail: balls round the rim, thinner and thinner, ending in a spade.
	var tail: Array[Vector3] = []
	for i: int in 11:
		var a: float = PI * 1.12 + 0.2 * float(i) * 0.95
		var rr: float = 4.75 - 0.05 * float(i)
		var lift: float = 0.62 - 0.035 * float(i)
		if i == 10:
			lift = 1.4
		tail.append(Vector3(cos(a) * rr, deck + lift, sin(a) * rr))
	N.chain(kit, tail, 0.78, 0.2, teal, 8)
	for i2: int in 10:
		var tp: Vector3 = tail[i2]
		kit.tri_flat(tp + Vector3(0.0, 0.2, 0.0), tp + Vector3(0.0, 0.2, 0.0) + (tail[i2 + 1] - tp), tp + Vector3(0.0, 1.0 - 0.07 * float(i2), 0.0) + (tail[i2 + 1] - tp) * 0.5, orange, Vector3(-tp.z, 0.0, tp.x))
		kit.tri_flat(tp + Vector3(0.0, 0.2, 0.0), tp + Vector3(0.0, 0.2, 0.0) + (tail[i2 + 1] - tp), tp + Vector3(0.0, 1.0 - 0.07 * float(i2), 0.0) + (tail[i2 + 1] - tp) * 0.5, orange, Vector3(tp.z, 0.0, -tp.x))
	var end: Vector3 = tail[10]
	var out_dir: Vector3 = Vector3(end.x, 0.0, end.z).normalized()
	var side: Vector3 = Vector3(-out_dir.z, 0.0, out_dir.x)
	kit.tri_flat(end + Vector3(0.0, 0.2, 0.0) + side * 0.55, end + Vector3(0.0, 0.2, 0.0) - side * 0.55, end + Vector3(0.0, 1.6, 0.0), orange, out_dir)
	kit.tri_flat(end + Vector3(0.0, 0.2, 0.0) + side * 0.55, end + Vector3(0.0, 0.2, 0.0) - side * 0.55, end + Vector3(0.0, 1.6, 0.0), orange, -out_dir)
	# Two front claws rest on the rocks, with the tail coiled round them.
	for cs: float in [-1.0, 1.0]:
		var sh: Vector3 = Vector3(cs * 1.5, deck + 0.5, 1.6)
		var el: Vector3 = Vector3(cs * 1.7, deck + 0.45, 3.2)
		var hd: Vector3 = Vector3(cs * 1.6, deck + 0.35, 4.6)
		U.tube(kit, sh, el, 0.5, 0.45, teal, 10, true)
		U.ball(kit, el, 0.5, mint, 10, 6)
		U.tube(kit, el, hd, 0.45, 0.42, teal, 10, true)
		U.ball(kit, hd, 0.85, mint, 10, 6, Vector3(1.1, 0.6, 1.3))
		for f: int in 3:
			var fx: float = (float(f) - 1.0) * 0.45
			N.fang(kit, hd + Vector3(fx + cs * 0.1, -0.1, 0.6), Vector3(fx * 0.4, 0.25, 1.0), 0.2, 0.8, bone, 5)
		U.ball(kit, el + Vector3(0.0, 0.45, -0.1), 0.16, orange, 5, 3)
	# A sign with a dragon's eye.
	U.sign_board(kit, Vector3(-3.7, deck, 4.4), 0.5, 2.4, 0.7, U.matte(U.NAVY), gold, U.glow(U.SUN), steel)
	var sy: float = deck + 0.7 + 0.7 * 0.55
	var sp: Vector3 = Vector3(-3.7, sy, 4.4) + Vector3(sin(0.5), 0.0, cos(0.5)) * 0.17
	kit.sphere(sp, 0.3, eye, 8, 5, true, Vector3(1.4, 1.0, 0.4), Basis(Vector3.UP, 0.5))
	kit.sphere(sp + Vector3(sin(0.5), 0.0, cos(0.5)) * 0.1, 0.14, navy, 6, 4, true, Vector3(0.45, 1.5, 0.4), Basis(Vector3.UP, 0.5))
	# The hoard: gold, a goblet, a sword.
	var hp: Vector3 = Vector3(3.6, deck, 0.6)
	_helmet(kit, hp + Vector3(1.3, 0.3, -1.3), steel, gold)
	N.coins(kit, hp + Vector3(0.0, 0.2, 0.0), 1.0, gold, U.metal(U.SUN))
	N.coins(kit, hp + Vector3(-0.6, 0.15, 0.9), 0.6, gold, U.metal(U.SUN))
	kit.lathe(Transform3D(Basis.IDENTITY, hp + Vector3(0.5, 0.65, -0.3)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.14, 0.0), Vector2(0.05, 0.2), Vector2(0.28, 0.5), Vector2(0.0, 0.5)]), 8, U.metal(U.SUN), true)
	U.ball(kit, hp + Vector3(-0.2, 1.05, -0.2), 0.16, U.glow(U.CORAL), 6, 4)
	U.ball(kit, hp + Vector3(0.1, 1.0, 0.3), 0.13, U.glow(U.SKY), 6, 4)
	var hilt: Vector3 = hp + Vector3(-0.9, 1.6, -0.3)
	U.tube(kit, hilt, hilt + Vector3(0.25, -1.3, 0.0), 0.07, 0.04, steel, 5, true)
	U.tube(kit, hilt + Vector3(-0.3, -0.12, 0.0), hilt + Vector3(0.3, 0.04, 0.0), 0.05, 0.05, gold, 5, true)
	U.ball(kit, hilt + Vector3(-0.02, 0.15, 0.0), 0.1, gold, 6, 4)
	# The nest: straw, three speckled eggs and a hatchling.
	var np: Vector3 = Vector3(-4.2, deck, 0.4)
	U.torus(kit, Transform3D(Basis.IDENTITY, np + Vector3(0.0, 0.2, 0.0)), 0.85, 0.24, U.gloss(U.GOLD), 14, 5)
	for i3: int in 3:
		var ea: float = TAU * float(i3) / 3.0 + 0.5
		var ep: Vector3 = np + Vector3(cos(ea) * 0.38, 0.62, sin(ea) * 0.38)
		var egg_cols: Array[Color] = [bone, U.gloss(U.PINK), U.gloss(U.SKY)]
		var ec: Color = egg_cols[i3]
		kit.sphere(ep, 0.36, ec, 8, 6, true, Vector3(1.0, 1.25, 1.0))
		for dd: int in 3:
			var da: float = TAU * float(dd) / 3.0 + float(i3)
			U.bulb(kit, ep + Vector3(cos(da) * 0.34, 0.1 * float(dd) - 0.05, sin(da) * 0.34), 0.07, orange)
	var hatch: Vector3 = np + Vector3(0.0, 1.0, 0.0)
	U.ball(kit, hatch + Vector3(0.0, 0.18, 0.0), 0.3, mint, 8, 5)
	U.ball(kit, hatch + Vector3(0.0, 0.18, 0.28), 0.2, mint, 8, 5, Vector3(0.9, 0.8, 1.3))
	for sx: float in [-1.0, 1.0]:
		U.ball(kit, hatch + Vector3(sx * 0.16, 0.34, 0.3), 0.07, eye, 5, 3)
		U.tube(kit, hatch + Vector3(sx * 0.18, 0.42, 0.0), hatch + Vector3(sx * 0.26, 0.62, -0.1), 0.05, 0.01, orange, 4, false)
	# Shells beside the nest.
	kit.tri_flat(np + Vector3(0.9, 0.05, 0.9), np + Vector3(1.3, 0.05, 0.8), np + Vector3(1.1, 0.4, 0.95), bone, Vector3.UP)


static func _brazier(kit: MeshKit, p: Vector3, stone: Color, gold: Color) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, p), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.55, 0.0), Vector2(0.4, 0.3), Vector2(0.28, 0.9), Vector2(0.62, 1.15), Vector2(0.7, 1.45), Vector2(0.0, 1.3)]), 8, stone, true)
	U.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 1.45, 0.0)), 0.7, 0.07, gold, 12, 4)


# The head, around its pivot (the middle of the neck top, y 0 is the palate).
static func _head(kit: MeshKit, teal: Color, mint: Color, sun: Color, orange: Color, coral: Color, white: Color, bone: Color, navy: Color, eye: Color, violet: Color) -> void:
	U.dome(kit, Vector3.ZERO, 4.0, teal, 20, 7, 0.85)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.05), Vector2(3.95, -0.05)]), 20, coral, false)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 4.0, 0.2, orange, 20, 5)
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0
		N.fang(kit, Vector3(cos(a) * JAW_R, 0.0, sin(a) * JAW_R), Vector3.DOWN, 0.3, 1.3, white, 5)
	# The snout: a loft of ellipses, coral underneath.
	var specs: Array[Vector4] = [Vector4(1.8, 1.4, 1.9, 1.3), Vector4(3.6, 1.3, 1.75, 1.15), Vector4(5.6, 1.15, 1.45, 0.95), Vector4(7.4, 1.0, 1.2, 0.8), Vector4(8.3, 0.95, 0.85, 0.62)]
	var rings: Array[PackedVector3Array] = []
	for sp: Vector4 in specs:
		rings.append(N.ring(Vector3(0.0, sp.y, sp.x), Vector3(sp.z, 0.0, 0.0), Vector3(0.0, sp.w, 0.0), 14))
	var cols: PackedColorArray = PackedColorArray()
	for j: int in 14:
		var am: float = TAU * (float(j) + 0.5) / 14.0
		cols.append(coral if sin(am) < -0.35 else teal)
	U.loft(kit, rings, cols, Vector3.ZERO, false, false, true)
	U.ball(kit, Vector3(0.0, 0.95, 8.3), 0.62, teal, 10, 6, Vector3(1.4, 1.0, 0.8))
	for s: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(s * 0.42, 1.2, 8.75), 0.17, navy, 6, 4)
		# Snout teeth.
		for t: int in 4:
			var sz: float = 2.4 + 1.8 * float(t)
			var hw: float = lerpf(1.8, 1.0, float(t) / 3.0)
			N.fang(kit, Vector3(s * hw * 0.8, 0.2, sz), Vector3.DOWN, 0.2, 0.9 - 0.08 * float(t), white, 5)
		# Whiskers.
		var wp: Array[Vector3] = [Vector3(s * 0.9, 0.85, 8.0), Vector3(s * 1.7, 0.4, 8.7), Vector3(s * 2.6, 0.8, 8.4), Vector3(s * 3.3, 1.6, 7.6)]
		N.chain(kit, wp, 0.08, 0.04, orange, 4)
		# Eyes: glowing, with a slit.
		var ep: Vector3 = Vector3(s * 2.05, 2.1, 2.3)
		U.ball(kit, ep, 0.72, eye, 10, 6)
		var d: Vector3 = Vector3(s * 0.55, 0.1, 0.83).normalized()
		kit.sphere(ep + d * 0.65, 0.26, navy, 6, 4, true, Vector3(0.45, 1.6, 0.3), Basis(Vector3.UP, atan2(d.x, d.z)))
		# Brow.
		U.bx(kit, Transform3D(Basis(Vector3.UP, s * -0.5) * Basis(Vector3.FORWARD, s * 0.45), Vector3(s * 2.1, 2.85, 2.4)), Vector3(0.95, 0.17, 0.4), orange)
		# Horns, and a bird on one of them.
		var hp: Array[Vector3] = [Vector3(s * 2.3, 2.6, -0.6), Vector3(s * 3.1, 3.4, -1.5), Vector3(s * 3.8, 4.4, -2.3), Vector3(s * 3.9, 5.3, -2.0), Vector3(s * 3.6, 5.7, -1.7)]
		N.chain(kit, hp, 0.58, 0.07, bone, 8)
		for r: int in 3:
			var q: Vector3 = hp[r + 1]
			U.torus(kit, Transform3D(Basis.IDENTITY, q), 0.4 - 0.1 * float(r), 0.06, orange, 10, 4)
		# Cheek frill: two fins.
		kit.tri_flat(Vector3(s * 3.6, 1.2, 0.6), Vector3(s * 3.9, 0.3, 1.8), Vector3(s * 5.2, 0.4, 0.3), orange, Vector3.UP)
		kit.tri_flat(Vector3(s * 3.6, 1.2, 0.6), Vector3(s * 3.9, 0.3, 1.8), Vector3(s * 5.2, 0.4, 0.3), orange, Vector3.DOWN)
	# Back spines down the skull.
	for i2: int in 6:
		var t0: float = 0.85 + 0.34 * float(i2)
		var p0: Vector3 = Vector3(0.0, 3.4 * sin(t0 - 0.14), 4.0 * cos(t0 - 0.14))
		var p1: Vector3 = Vector3(0.0, 3.4 * sin(t0 + 0.14), 4.0 * cos(t0 + 0.14))
		var nrm: Vector3 = Vector3(0.0, sin(t0), cos(t0) * 0.9).normalized()
		var tip: Vector3 = Vector3(0.0, 3.4 * sin(t0), 4.0 * cos(t0)) + nrm * (1.0 - 0.07 * float(i2)) + Vector3(0.0, 0.0, -0.5)
		var sc: Color = U.glow(U.ORANGE) if i2 % 2 == 0 else U.glow(U.SUN)
		kit.tri_flat(p0, p1, tip, sc, Vector3.RIGHT)
		kit.tri_flat(p0, p1, tip, sc, Vector3.LEFT)
	# A small bird on the left horn.
	var bp: Vector3 = Vector3(-3.95, 5.95, -1.95)
	U.ball(kit, bp, 0.34, U.gloss(U.SKY), 8, 5, Vector3(1.0, 0.9, 1.25))
	U.ball(kit, bp + Vector3(0.0, 0.3, 0.3), 0.2, U.gloss(U.SKY), 7, 4)
	U.tube(kit, bp + Vector3(0.0, 0.3, 0.45), bp + Vector3(0.0, 0.26, 0.75), 0.07, 0.01, orange, 4, false)
	kit.tri_flat(bp + Vector3(0.0, 0.1, -0.3), bp + Vector3(0.0, 0.3, -0.3), bp + Vector3(0.0, 0.4, -0.85), violet, Vector3.RIGHT)
	kit.tri_flat(bp + Vector3(0.0, 0.1, -0.3), bp + Vector3(0.0, 0.3, -0.3), bp + Vector3(0.0, 0.4, -0.85), violet, Vector3.LEFT)


# One wing: a scalloped membrane on three finger bones, built reaching toward
# +X and mirrored by side.
static func _wing(kit: MeshKit, side: float, violet: Color, magenta: Color, orange: Color, gold: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, 1.0), Vector2(2.0, 3.2), Vector2(6.6, 5.0), Vector2(4.8, 2.5), Vector2(7.6, 1.5),
		Vector2(5.2, -0.2), Vector2(5.6, -2.6), Vector2(2.9, -1.2), Vector2(0.0, -1.5)])
	var flip: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		flip.append(Vector2(p.x * side, p.y))
	if side < 0.0:
		flip.reverse()
	U.plate(kit, flip, 0.12, Transform3D.IDENTITY, violet)
	var inner: PackedVector2Array = PackedVector2Array()
	for q: Vector2 in flip:
		inner.append(Vector2(q.x * 0.7, q.y * 0.7 + 0.2))
	U.plate(kit, inner, 0.16, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), magenta)
	var hand: Vector3 = Vector3(side * 2.0, 2.7, 0.1)
	U.tube(kit, Vector3.ZERO, hand, 0.22, 0.17, orange, 6, true)
	for tip: Vector2 in [Vector2(6.6, 5.0), Vector2(7.6, 1.5), Vector2(5.6, -2.6)]:
		U.tube(kit, hand, Vector3(tip.x * side, tip.y, 0.1), 0.2, 0.07, U.glow(U.SUN), 5, true)
	U.ball(kit, hand, 0.3, gold, 7, 4)


# The lower jaw: a ring with a tongue floor, a row of fangs and eight seats.
# Origin at the top of the floor. Returns the seat anchors.
static func _jaw(kit: MeshKit, coral: Color, orange: Color, white: Color, magenta: Color, gold: Color, steel: Color, sun: Color, bulbs: Array[Color]) -> Array[Transform3D]:
	U.sectors(kit, 0.0, 2.4, JAW_R, coral, U.tone(coral, 0.45), 16)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.4, -0.35), Vector2(3.1, -0.6), Vector2(JAW_R - 0.05, -0.3), Vector2(JAW_R - 0.05, 0.0)]), 20, white, true, 0.0, PackedColorArray(), 30.0)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.4, 0.0), Vector2(2.4, -0.35)]), 20, orange, false)
	U.torus(kit, Transform3D.IDENTITY, JAW_R, 0.26, magenta, 20, 6)
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 2.42, 0.1, gold, 20, 4)
	for i: int in 16:
		var a: float = TAU * (float(i) + 0.5) / 16.0
		N.fang(kit, Vector3(cos(a) * JAW_R, 0.15, sin(a) * JAW_R), Vector3.UP, 0.3, 1.5, white, 5)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.3, 0.0)), JAW_R + 0.02, 28, 0.09, bulbs)
	# The chin: a lower jaw bone reaching forward from the front of the ring,
	# with a row of teeth along each edge. It stays inside the footprint.
	var chin: Array[PackedVector3Array] = []
	var cs: Array[Vector4] = [Vector4(JAW_R - 0.6, 0.1, 1.5, 0.55), Vector4(JAW_R + 0.1, 0.0, 1.4, 0.5), Vector4(JAW_R + 0.9, -0.05, 1.1, 0.42), Vector4(JAW_R + 1.5, -0.05, 0.6, 0.35)]
	for q: Vector4 in cs:
		chin.append(N.ring(Vector3(0.0, q.y - 0.1, q.x), Vector3(q.z, 0.0, 0.0), Vector3(0.0, q.w, 0.0), 12))
	var ccols: PackedColorArray = PackedColorArray()
	for j2: int in 12:
		var am: float = TAU * (float(j2) + 0.5) / 12.0
		ccols.append(coral if sin(am) < 0.2 else magenta)
	U.loft(kit, chin, ccols, Vector3.ZERO, false, false, true)
	for s: float in [-1.0, 1.0]:
		for t: int in 4:
			var cz: float = JAW_R + 0.1 + 0.45 * float(t)
			N.fang(kit, Vector3(s * (1.2 - 0.18 * float(t)), 0.3, cz), Vector3.UP, 0.18, 1.0 - 0.12 * float(t), white, 5)
		U.bulb(kit, Vector3(s * 1.3, 0.35, JAW_R - 0.1), 0.1, bulbs[0])
	var out: Array[Transform3D] = []
	for k: int in 8:
		var ang: float = TAU * float(k) / 8.0
		var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var xf: Transform3D = N.seat_at(dir * 3.05 + Vector3(0.0, 0.62, 0.0), dir)
		N.stool(kit, xf, sun if k % 2 == 0 else orange, steel, steel, 0.62, 0.5)
		out.append(xf)
	return out


# The ground is the dragon's lair: a rocky mound ringed by boulders with a
# gap at the front, mossy tops and a few glowing crystals. Returns the top.
static func _rocks(kit: MeshKit, mint: Color, sun: Color, sky: Color, bulbs: Array[Color]) -> float:
	var rock: Color = U.tone(U.matte(U.VIOLET), -0.5)
	var rock2: Color = U.tone(U.matte(U.NAVY), 0.05)
	var rock3: Color = U.tone(U.matte(U.VIOLET), -0.3)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, 0.0), Vector2(6.0, 0.0), Vector2(6.05, 0.35), Vector2(5.6, 0.65), Vector2(4.6, 0.72), Vector2(0.0, 0.72)]), 20, rock, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(5.4, 0.7), Vector2(4.6, 0.74), Vector2(0.0, 0.74)]), 20, U.tone(U.matte(U.MINT), -0.1), false)
	var n: int = 15
	for i: int in n:
		var a: float = TAU * float(i) / float(n) + 0.1
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.45 or _near_brazier(a):
			continue
		var big: float = 1.0 + 0.2 * sin(float(i) * 2.3)
		var pr: float = 5.0 + 0.15 * sin(float(i) * 1.7)
		var c: Color = [rock, rock2, rock3][i % 3]
		U.ball(kit, Vector3(cos(a) * pr, 0.55 + 0.45 * big, sin(a) * pr), 0.8 * big, c, 7, 5, Vector3(1.0, 1.0, 1.0))
		U.ball(kit, Vector3(cos(a) * (pr - 0.1), 0.9 + 0.8 * big, sin(a) * (pr - 0.1)), 0.5 * big, mint, 6, 4, Vector3(1.4, 0.4, 1.2))
	# Crystals tucked among the rocks.
	for k: int in 3:
		var ca: float = PI * 1.25 + 0.5 * float(k)
		var cp: Vector3 = Vector3(cos(ca) * 5.2, 0.8, sin(ca) * 5.2)
		N.fang(kit, cp, Vector3(0.1 * float(k) - 0.1, 1.0, 0.0), 0.38, 1.6 - 0.3 * float(k), U.glow(U.SKY), 5)
		N.fang(kit, cp + Vector3(0.4, 0.0, 0.2), Vector3(0.4, 1.0, 0.2), 0.25, 1.0, U.glow(U.MAGENTA), 5)
	U.bulb_row(kit, Vector3(-1.5, 0.25, 6.05), Vector3(1.5, 0.25, 6.05), 6, 0.08, bulbs)
	return 0.74


# A knight's helmet left in the hoard, with a plume.
static func _helmet(kit: MeshKit, p: Vector3, steel: Color, gold: Color) -> void:
	U.dome(kit, p, 0.62, steel, 12, 5, 1.0)
	kit.block(p + Vector3(-0.5, -0.02, 0.35), p + Vector3(0.5, 0.18, 0.62), U.tone(steel, -0.3), 0.04, 1)
	kit.block(p + Vector3(-0.4, 0.3, 0.52), p + Vector3(0.4, 0.38, 0.66), U.tone(steel, -0.5), 0.0)
	U.torus(kit, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.0, 0.0)), 0.62, 0.07, gold, 12, 4)
	U.tube(kit, p + Vector3(0.0, 0.55, -0.1), p + Vector3(0.0, 0.95, -0.55), 0.12, 0.05, U.gloss(U.CORAL), 5, true)


# True when a boulder at this angle would sit on one of the four braziers.
static func _near_brazier(a: float) -> bool:
	for k: int in 4:
		var ba: float = PI * 0.12 + PI * 0.5 * float(k) + (0.0 if k % 2 == 0 else PI * 0.24)
		if absf(wrapf(a - ba, -PI, PI)) < 0.38:
			return true
	return false
