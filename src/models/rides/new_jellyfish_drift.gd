# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Jellyfish Drift, 4 by 4 tiles. Eight glass jellyfish, each on a stalk with a
## cushion for two riders under its bell, rise and sink in a wave while a deep
## blue ring turns round a coral reef. A great mother jellyfish floats above the
## reef on a coral spire, a shoal of fish circles it and a clam keeps a pearl.
## Colors: pink, violet, sky, mint, orange and magenta, all glowing at night.
## Seat order: jelly 1 to 8, two seats each.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_b.gd")

const JELLIES: int = 8
const RING_R: float = 5.4
const DECK_TOP: float = 0.5
const PLINTH_R: float = 7.8
const SEAT_Y: float = 2.62
const BELL_Y: float = 4.0
const HUES: Array[String] = [U.PINK, U.VIOLET, U.SKY, U.MINT, U.ORANGE, U.MAGENTA, U.TEAL, U.SUN]
const GLOWS: Array[String] = [U.MAGENTA, U.SKY, U.WHITE, U.TEAL, U.SUN, U.PINK, U.MINT, U.ORANGE]


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var lights: Array[Vector3] = []
	var base: MeshKit = MeshKit.new()
	_plinth(base)
	_reef(base, lights)
	var deck: MeshKit = MeshKit.new()
	_deck(deck)
	var deck_i: int = ContentUtil.add_part(result, deck, Transform3D.IDENTITY, -1, "spin", Vector3.UP, 0.42, 0.0, 0.0)
	for i: int in JELLIES:
		var jk: MeshKit = MeshKit.new()
		_jelly(jk, i)
		var a: float = TAU * float(i) / float(JELLIES) + 0.3
		var piv: Transform3D = Transform3D(Basis.IDENTITY, Vector3(cos(a) * RING_R, DECK_TOP, sin(a) * RING_R))
		var part: int = ContentUtil.add_part(result, jk, piv, deck_i, "bob", Vector3.UP, 0.25, 1.0, float(i) / float(JELLIES))
		for s: int in 2:
			ContentUtil.add_seat(result, part, _seat_xf(s))
		lights.append(Vector3(cos(a) * RING_R, 4.0, sin(a) * RING_R))
	# The mother jellyfish over the spire.
	var mother: MeshKit = MeshKit.new()
	_mother(mother)
	ContentUtil.add_part(result, mother, Transform3D(Basis.IDENTITY, Vector3(0.0, 10.2, 0.0)), -1, "bob", Vector3.UP, 0.18, 0.4, 0.0)
	# A shoal of six fish round the spire, the other way to the ring.
	var shoal: MeshKit = MeshKit.new()
	_shoal(shoal)
	ContentUtil.add_part(result, shoal, Transform3D(Basis.IDENTITY, Vector3(0.0, 5.2, 0.0)), -1, "spin", Vector3.UP, -0.75, 0.0, 0.0)
	# The great anemone sways, and a stream of bubbles rises from the clam.
	var anem: MeshKit = MeshKit.new()
	_anemone(anem)
	ContentUtil.add_part(result, anem, Transform3D(Basis.IDENTITY, Vector3(-1.5, 0.9, 1.9)), -1, "swing", Vector3(0.0, 0.0, 1.0), 0.6, 0.14, 0.0)
	var bub: MeshKit = MeshKit.new()
	for k: int in 5:
		U.ball(bub, Vector3(0.1 * sin(float(k) * 2.0), 0.35 * float(k), 0.0), 0.1 + 0.025 * float(k), U.glass(U.WHITE), 6, 3)
	ContentUtil.add_part(result, bub, Transform3D(Basis.IDENTITY, Vector3(1.55, 1.3, 1.9)), -1, "bob", Vector3.UP, 0.8, 0.5, 0.0)
	lights.append(Vector3(0.0, 11.0, 0.0))
	var keep: Array[Vector3] = []
	for k: int in mini(4, lights.size()):
		keep.append(lights[k * (lights.size() / 4)])
	result.lights = keep
	N.paint(base, _slots())
	N.idle_all(result, 0.5)
	return ContentUtil.finish(result, base)


static func _slots() -> Array[Color]:
	return [U.glass(U.PINK), U.gloss(U.CORAL), U.metal(U.GOLD), U.gloss(U.WARM)]


static func _seat_xf(s: int) -> Transform3D:
	var b: float = PI * float(s) + 0.5
	return Transform3D(Basis(Vector3.UP, -b - PI * 0.5), Vector3(cos(b) * 0.88, SEAT_Y, sin(b) * 0.88))


# The sand plinth round the whole ride, with shells, steps and sea lanterns.
static func _plinth(kit: MeshKit) -> void:
	var sand: Color = U.gloss(U.WARM)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(PLINTH_R, 0.0), Vector2(PLINTH_R, 0.18), Vector2(PLINTH_R - 0.15, 0.3), Vector2(0.0, 0.3)])
	kit.lathe(Transform3D.IDENTITY, prof, 24, sand, true, 0.0, PackedColorArray(), 40.0)
	U.sectors(kit, 0.31, 7.5, PLINTH_R - 0.12, U.glow(U.SKY), U.gloss(U.WARM), 24)
	var cols: Array[Color] = [U.glow(U.SKY), U.glow(U.PINK), U.glow(U.MINT)]
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), PLINTH_R + 0.02, 24, 0.1, cols)
	# Scallop shells set in the rim, fan side up.
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0 + 0.4
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.5:
			continue
		var p: Vector3 = Vector3(cos(a) * 7.55, 0.34, sin(a) * 7.55)
		var shell: PackedColorArray = PackedColorArray([U.gloss(U.PINK), U.gloss(U.WARM)] if i % 2 == 0 else [U.gloss(U.SUN), U.gloss(U.WARM)])
		kit.lathe(Transform3D(Basis(Vector3.UP, -a), p), PackedVector2Array([Vector2(0.4, 0.0), Vector2(0.34, 0.2), Vector2(0.0, 0.3)]), 8, shell[0], false, 0.0, shell)
	# Tide rocks piled along the back and sides, with kelp tufts and a glow pool.
	for r: int in 9:
		var ra: float = PI + 0.2 + float(r) * 0.27
		var rr: float = PLINTH_R - 0.1 + 0.25 * sin(float(r) * 2.3)
		var rs: float = 0.75 + 0.3 * cos(float(r) * 1.7)
		var tone: Color = U.gloss("#7B5BD6") if r % 3 != 1 else U.gloss("#5A3FA8")
		kit.sphere(Vector3(cos(ra) * (rr - 0.3), 0.3 + rs * 0.12, sin(ra) * (rr - 0.3)), rs, tone, 6, 3, true, Vector3(1.0, 0.6, 1.0))
		if r % 2 == 0:
			var kp: Vector3 = Vector3(cos(ra) * (rr - 0.2), 0.8 + rs * 0.5, sin(ra) * (rr - 0.2))
			N.tube_path(kit, [kp, kp + Vector3(0.1, 0.7, 0.0), kp + Vector3(-0.1, 1.4, 0.1)] as Array[Vector3], 0.1, 0.04, U.gloss(U.MINT), 4, false)
			kit.sphere(kp + Vector3(-0.1, 1.45, 0.1), 0.13, U.glow(U.MINT), 5, 2, true)
	# Steps at the front, a lantern on each side with a glowing sea pearl.
	U.stairs(kit, Vector3(0.0, 0.0, 8.45), 0.0, 2.4, 2, 0.15, 0.55, U.gloss(U.SKY), U.gloss(U.WARM))
	for sx: float in [-1.0, 1.0]:
		N.lantern(kit, Vector3(sx * 2.0, 0.0, 8.1), 1.6, U.metal(U.GOLD), U.glow(U.PINK), 0.3)


# The turning ring: deep blue, with waves in sectors and glowing plankton.
static func _deck(kit: MeshKit) -> void:
	var ring: PackedVector2Array = PackedVector2Array([Vector2(7.5, 0.3), Vector2(7.5, DECK_TOP), Vector2(3.4, DECK_TOP), Vector2(3.4, 0.3)])
	kit.lathe(Transform3D.IDENTITY, ring, 24, U.gloss(U.ROYAL), true, 0.0, PackedColorArray(), 40.0)
	U.sectors(kit, DECK_TOP + 0.01, 3.7, 7.2, U.gloss("#3F6FF0"), U.glow("#2FA4FF"), 24)
	U.annulus(kit, DECK_TOP + 0.02, 7.2, 7.4, U.metal(U.GOLD), 24)
	U.annulus(kit, DECK_TOP + 0.02, 3.5, 3.7, U.metal(U.GOLD), 24)
	var plank: Array[Color] = [U.glow(U.MINT), U.glow(U.PINK), U.glow(U.SKY), U.glow(U.WHITE)]
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0
		var rr: float = 4.2 if i % 2 == 0 else 6.7
		U.bulb(kit, Vector3(cos(a) * rr, DECK_TOP + 0.04, sin(a) * rr), 0.07, plank[i % 4])
	# Grommets where the stalks come up, with a pink collar.
	for i2: int in JELLIES:
		var a2: float = TAU * float(i2) / float(JELLIES) + 0.3
		var c: Vector3 = Vector3(cos(a2) * RING_R, DECK_TOP, sin(a2) * RING_R)
		kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.9, 0.0), Vector2(0.78, 0.16), Vector2(0.5, 0.22)]), 10, U.gloss(U.PINK), true)
	N.paint(kit, _slots())


# The reef in the middle: a rock mound, corals, a clam, kelp and a spire.
static func _reef(kit: MeshKit, lights: Array[Vector3]) -> void:
	var rock: Color = U.gloss("#6C4BC4")
	var prof: PackedVector2Array = PackedVector2Array([Vector2(3.3, 0.3), Vector2(3.25, 0.7), Vector2(2.7, 1.2), Vector2(1.9, 1.7), Vector2(1.1, 2.1), Vector2(0.0, 2.3)])
	kit.lathe(Transform3D.IDENTITY, prof, 12, rock, true, 0.0, PackedColorArray([rock, U.tone(rock, 0.1), rock, U.tone(rock, -0.1)]), 60.0)
	# A spiral spire of pink and orange coral with glowing knobs.
	U.spiral_column(kit, 2.2, 7.4, 0.95, 0.3, U.gloss(U.CORAL), U.gloss(U.PINK), 10, 0.8, 0.45)
	for k: int in 5:
		var t: float = float(k) / 4.0
		var a: float = t * TAU * 1.5
		var r: float = lerpf(0.95, 0.3, t) + 0.1
		kit.sphere(Vector3(cos(a) * r, 2.8 + t * 4.2, sin(a) * r), 0.15, U.glow(U.SUN), 5, 2, true)
	U.ball(kit, Vector3(0.0, 7.5, 0.0), 0.3, U.glow(U.WHITE), 8, 4)
	# Branching corals round the foot.
	var colors: Array[String] = [U.MAGENTA, U.ORANGE, U.PINK, U.CORAL, U.VIOLET, U.ORANGE]
	var tips: Array[String] = [U.PINK, U.SUN, U.WHITE, U.SUN, U.SKY, U.PINK]
	for i: int in 6:
		var a2: float = TAU * float(i) / 6.0 + 0.6
		var p: Vector3 = Vector3(cos(a2) * 2.3, 1.25, sin(a2) * 2.3)
		var out: Vector3 = Vector3(cos(a2), 0.0, sin(a2))
		_coral(kit, p, (out * 0.5 + Vector3.UP).normalized(), 1.7, 0.2, 1, U.gloss(colors[i]), U.glow(tips[i]), a2)
	# Brain corals and sea fans.
	for j: int in 3:
		var a3: float = TAU * float(j) / 3.0 + 2.0
		var c: Vector3 = Vector3(cos(a3) * 2.9, 0.35, sin(a3) * 2.9)
		var brain: PackedColorArray = PackedColorArray([U.gloss(U.PINK), U.gloss(U.CORAL)])
		kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.78, 0.0), Vector2(0.6, 0.45), Vector2(0.0, 0.62)]), 10, brain[0], true, 0.0, brain, 80.0)
	for f: int in 2:
		var af: float = 0.2 + float(f) * 3.3
		var fp: Vector3 = Vector3(cos(af) * 3.0, 0.5, sin(af) * 3.0)
		var outline: PackedVector2Array = PackedVector2Array([Vector2(-0.1, 0.0), Vector2(-0.8, 0.9), Vector2(-0.6, 1.5), Vector2(0.0, 1.8), Vector2(0.6, 1.5), Vector2(0.8, 0.9), Vector2(0.1, 0.0)])
		kit.plate(Transform3D(Basis(Vector3.UP, -af + PI * 0.5), fp), outline, 0.07, U.gloss(U.MINT) if f == 0 else U.gloss(U.VIOLET))
		kit.cylinder(fp, fp + Vector3(0.0, 0.6, 0.0), 0.05, 0.03, 4, U.gloss(U.WARM), false, false)
	# The clam with its pearl, at the front.
	var clam: Vector3 = Vector3(0.0, 0.3, 2.9)
	U.ball(kit, clam + Vector3(0.0, 0.2, 0.0), 0.9, U.gloss(U.WARM), 10, 4, Vector3(1.0, 0.35, 0.8))
	for s: float in [-1.0, 1.0]:
		var shell: Basis = Basis(Vector3(0.0, 0.0, 1.0), s * 0.7)
		kit.box(Transform3D(shell, clam + Vector3(s * 0.55, 0.65, 0.0)), Vector3(0.62, 0.07, 0.7), U.gloss(U.PINK), 0.04)
	U.ball(kit, clam + Vector3(0.0, 0.55, 0.0), 0.28, U.glow(U.WHITE), 8, 5)
	lights.append(clam + Vector3(0.0, 1.0, 0.0))
	# Kelp strands swaying in a fixed curve.
	for k2: int in 4:
		var ak: float = 1.2 + float(k2) * 1.35
		var pts: Array[Vector3] = []
		for q: int in 5:
			var tq: float = float(q) / 4.0
			pts.append(Vector3(cos(ak) * 2.4 + sin(tq * 5.0 + float(k2)) * 0.3, 1.0 + tq * (2.2 + 0.4 * float(k2)), sin(ak) * 2.4 + cos(tq * 4.0) * 0.25))
		N.tube_path(kit, pts, 0.1, 0.05, U.gloss(U.MINT) if k2 % 2 == 0 else U.gloss(U.TEAL), 4, false)
	# A starfish or two on the rock.
	for st: int in 3:
		var sa: float = 4.0 + float(st) * 0.9
		kit.extrude(U.star_outline(0.4, 0.17), 0.0, 0.08, U.gloss(U.ORANGE), Transform3D(Basis(Vector3.UP, sa), Vector3(cos(sa) * 2.0, 1.2 + 0.1 * float(st), sin(sa) * 2.0)))
	N.paint(kit, _slots())


static func _coral(kit: MeshKit, p: Vector3, d: Vector3, len: float, r: float, depth: int, col: Color, tip: Color, seed_a: float) -> void:
	var q: Vector3 = p + d * len
	kit.cylinder(p, q, r, r * 0.72, 5, col, false, true)
	if depth <= 0:
		kit.sphere(q + d * r * 0.3, r * 0.95, tip, 5, 2, true)
		return
	var side: Vector3 = d.cross(Vector3.UP)
	if side.length() < 0.05:
		side = Vector3.RIGHT
	side = side.normalized()
	var other: Vector3 = d.cross(side).normalized()
	for k: int in 2:
		var s: float = -1.0 if k == 0 else 1.0
		var swing: Vector3 = (side * cos(seed_a) + other * sin(seed_a)) * s
		var nd: Vector3 = (d + swing * 0.75).normalized()
		_coral(kit, q, nd, len * 0.7, r * 0.72, depth - 1, col, tip, seed_a + 1.3)


# One jellyfish: the stalk, a cushion, a glass bell with a glowing rim and
# hanging tentacles. The riders sit on the cushion under the bell.
static func _jelly(kit: MeshKit, i: int) -> void:
	var hue: Color = U.glow(HUES[i])
	var light: Color = U.glow(GLOWS[i])
	var soft: Color = U.gloss(HUES[i])
	# Stalk: a tapering tube that starts under the deck.
	kit.cylinder(Vector3(0.0, -1.0, 0.0), Vector3(0.0, BELL_Y + 0.2, 0.0), 0.5, 0.3, 8, soft, false, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, 0.0)), PackedVector2Array([Vector2(0.4, 0.0), Vector2(0.5, 0.1), Vector2(0.4, 0.2)]), 8, light, true)
	# Cushion for two riders: a round pad with a bead rim.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, 0.0)), PackedVector2Array([Vector2(0.4, 0.0), Vector2(1.35, 0.0), Vector2(1.45, 0.15), Vector2(1.35, 0.3), Vector2(0.4, 0.3)]), 12, soft, true)
	U.bulb_circle(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.25, 0.0)), 1.46, 8, 0.07, N.cl([light]))
	# The bell: ribs alternate in two tones, a thick glowing rim.
	var rib: PackedColorArray = PackedColorArray()
	var prof: PackedVector2Array = PackedVector2Array([Vector2(1.9, 0.0), Vector2(2.0, 0.3), Vector2(1.85, 0.9), Vector2(1.5, 1.6), Vector2(1.0, 2.15), Vector2(0.45, 2.5), Vector2(0.0, 2.6)])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, BELL_Y, 0.0)), prof, 12, hue, true, 0.0, rib, 60.0)
	# Soft glowing spots instead of stripes.
	var rings: Array[Vector2] = [Vector2(1.86, 0.9), Vector2(1.5, 1.6)]
	for rg: int in 2:
		for sp: int in 4:
			var sa: float = TAU * float(sp) / 4.0 + float(rg) * 0.6 + float(i)
			kit.sphere(Vector3(cos(sa) * (rings[rg].x + 0.02), BELL_Y + rings[rg].y, sin(sa) * (rings[rg].x + 0.02)), 0.17 - 0.03 * float(rg), light, 4, 2, true)
	# A glowing core inside the see-through bell, and a frilled skirt of lobes.
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, BELL_Y + 0.2, 0.0)), PackedVector2Array([Vector2(1.2, 0.0), Vector2(1.1, 0.7), Vector2(0.75, 1.3), Vector2(0.3, 1.7), Vector2(0.0, 1.8)]), 8, light, true)
	for fl: int in 8:
		var fa: float = TAU * float(fl) / 8.0
		var fy: float = 0.28 if fl % 2 == 0 else 0.0
		kit.sphere(Vector3(cos(fa) * 1.95, BELL_Y - 0.05 - fy, sin(fa) * 1.95), 0.3, hue if fl % 2 == 0 else light, 5, 3, true, Vector3(1.0, 1.0 + fy * 2.0, 1.0))
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, BELL_Y, 0.0)), PackedVector2Array([Vector2(1.98, -0.06), Vector2(2.1, 0.04), Vector2(2.02, 0.16), Vector2(1.9, 0.12)]), 12, light, true)
	kit.sphere(Vector3(0.0, BELL_Y + 2.68, 0.0), 0.26, light, 5, 3, true)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + 0.3
		kit.sphere(Vector3(cos(a) * 1.5, BELL_Y + 1.3, sin(a) * 1.5), 0.2, light, 5, 2, true)
	# Tentacles of three links, long and short in turn.
	for k2: int in 6:
		var a2: float = TAU * float(k2) / 6.0
		var drop: float = 2.7 if k2 % 2 == 0 else 1.7
		var pts: Array[Vector3] = []
		for q: int in 4:
			var t: float = float(q) / 3.0
			pts.append(Vector3(cos(a2) * (1.92 - 0.15 * t) + sin(t * 6.0 + a2) * 0.3, BELL_Y - drop * t, sin(a2) * (1.92 - 0.15 * t) + cos(t * 5.0 + a2) * 0.3))
		N.tube_path(kit, pts, 0.1, 0.05, light, 4, false)
	for s: int in 2:
		U.seat(kit, _seat_xf(s), U.gloss(U.WHITE) if s == 0 else U.gloss(U.GOLD), U.metal(U.WARM), 0.5, true)
	N.paint(kit, _slots())


static func _mother(kit: MeshKit) -> void:
	var hue: Color = U.glow(U.PINK)
	var light: Color = U.glow(U.MAGENTA)
	var rib: PackedColorArray = PackedColorArray()
	var prof: PackedVector2Array = PackedVector2Array([Vector2(2.6, 0.0), Vector2(2.65, 0.15), Vector2(2.45, 0.7), Vector2(1.95, 1.3), Vector2(1.2, 1.75), Vector2(0.45, 1.95), Vector2(0.0, 1.98)])
	kit.lathe(Transform3D.IDENTITY, prof, 14, hue, true, 0.0, rib, 60.0)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.58, -0.1), Vector2(2.78, 0.05), Vector2(2.68, 0.25), Vector2(2.5, 0.2)]), 14, light, true)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		kit.sphere(Vector3(cos(a) * 1.7, 1.0, sin(a) * 1.7), 0.22, U.glow(U.WHITE), 5, 2, true)
	kit.sphere(Vector3(0.0, 2.05, 0.0), 0.28, U.glow(U.WHITE), 6, 3, true)
	# Oral arms in the middle and ribbons round the rim.
	for k2: int in 4:
		var a2: float = TAU * float(k2) / 4.0
		var pts: Array[Vector3] = []
		for q: int in 4:
			var t: float = float(q) / 3.0
			pts.append(Vector3(cos(a2) * (0.5 + 0.2 * t) + sin(t * 5.0) * 0.2, -0.2 - 1.5 * t, sin(a2) * (0.5 + 0.2 * t)))
		N.tube_path(kit, pts, 0.22, 0.1, U.gloss(U.PINK), 6, false)
	for k3: int in 10:
		var a3: float = TAU * float(k3) / 10.0 + 0.2
		var pts2: Array[Vector3] = []
		var len: float = 2.6 if k3 % 2 == 0 else 1.6
		for q2: int in 4:
			var t2: float = float(q2) / 3.0
			pts2.append(Vector3(cos(a3) * (2.55 - 0.3 * t2) + sin(t2 * 4.0 + a3) * 0.18, -len * t2, sin(a3) * (2.55 - 0.3 * t2) + cos(t2 * 3.0 + a3) * 0.18))
		N.tube_path(kit, pts2, 0.09, 0.04, light, 4, false)
	kit.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.2, 1.8, 1.2)), Vector3.ZERO))
	N.paint(kit, _slots())


static func _shoal(kit: MeshKit) -> void:
	var cols: Array[String] = [U.SUN, U.ORANGE, U.SKY, U.SUN, U.CORAL, U.MINT]
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		var p: Vector3 = Vector3(cos(a) * 2.7, 0.5 * sin(a * 2.0), sin(a) * 2.7)
		N.fish(kit, p, Vector3(-sin(a), 0.0, cos(a)), 0.7, U.gloss(cols[i]), U.gloss(U.WHITE))


static func _anemone(kit: MeshKit) -> void:
	U.ball(kit, Vector3(0.0, 0.0, 0.0), 0.4, U.gloss(U.VIOLET), 8, 4, Vector3(1.0, 0.6, 1.0))
	for k: int in 10:
		var a: float = TAU * float(k) / 10.0
		var pts: Array[Vector3] = [Vector3(cos(a) * 0.2, 0.1, sin(a) * 0.2), Vector3(cos(a) * 0.5, 0.6, sin(a) * 0.5), Vector3(cos(a) * 0.65, 1.2, sin(a) * 0.65)]
		N.tube_path(kit, pts, 0.08, 0.04, U.gloss(U.MAGENTA) if k % 2 == 0 else U.gloss(U.PINK), 4, false)
		U.ball(kit, pts[2], 0.07, U.glow(U.WHITE), 5, 3)
