# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Polar Swing: a red icebreaker ship hangs between two arms and swings higher
## until it goes over the top with its 40 riders, then turns full circles and
## settles. A polar bear stands at the bow and a penguin captain at the
## stern. Two icebergs by the arcs crack open and shut, crystals crown the two
## frames and ribbons of northern light stream from them. 7 by 5 tiles.
## Palette: red, white, ice blue, navy, mint and violet light, sun yellow.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const H: GDScript = preload("res://src/models/rides/new_util_h.gd")

const AX: float = 13.0
const ARM: float = 7.4
const ZA: float = 6.4
const ZF: float = 8.0
const SC: float = 1.5
const HL: float = 6.5
const HB: float = 3.8


static func hull_b(u: float) -> float:
	return HB * pow(maxf(1.0 - pow(absf(u), 2.6), 0.0), 0.55)


static func keel(u: float) -> float:
	return -1.75 + 2.5 * u * u


static func sheer(u: float) -> float:
	return 0.45 + 1.4 * pow(absf(u), 2.5) + 6.0 * pow(maxf(u - 0.45, 0.0), 2.2)


## Rings of the hull, one per station along x, each a U of points from the
## port rim to the starboard rim.
static func hull_rings(inset: float) -> Array[PackedVector3Array]:
	var rings: Array[PackedVector3Array] = []
	var steps: int = 12
	for i: int in steps + 1:
		var s: float = -0.985 + 1.97 * float(i) / float(steps)
		var u: float = sin(s * PI * 0.5)
		var ring: PackedVector3Array = PackedVector3Array()
		var b: float = maxf(hull_b(u) - inset, 0.01)
		var k: float = keel(u) + inset
		var sh: float = sheer(u) - inset * 0.3
		for j: int in 9:
			var ph: float = -PI * 0.5 + PI * float(j) / 8.0
			ring.append(Vector3(u * HL, sh - (sh - k) * cos(ph), b * sin(ph)))
		rings.append(ring)
	return rings


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	var ice: Color = U.tone(U.gloss(U.SKY), 0.62)
	var sky: Color = U.gloss(U.SKY)
	var navy: Color = U.gloss(U.NAVY)
	var sun: Color = U.gloss(U.SUN)
	var royal: Color = U.gloss(U.ROYAL)
	var orange: Color = U.gloss(U.ORANGE)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var ice_glass: Color = U.tone(U.gloss(U.SKY), 0.45)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.SKY)
	var bulbs: Array[Color] = [bulb_a, bulb_b]
	var deck: float = H.stone_base(kit, 13.6, 9.6, U.matte(U.SKY), U.gloss(U.WHITE), U.gloss(U.SKY), U.glow(U.SKY), 14)
	# Two frames, tall white A's with ice crystals on top and icicles under the bars.
	for sz: float in [-1.0, 1.0]:
		var apex: Vector3 = Vector3(0.0, AX + 0.9, sz * ZF)
		H.aframe(kit, apex, deck, 5.2, 0.5, white, sky, steel, bulbs, 0.12)
		kit.block(Vector3(-0.9, AX - 0.9, sz * ZF - 0.5), Vector3(0.9, AX + 0.9, sz * ZF + 0.5), navy, 0.12, 1)
		U.dome(kit, Vector3(0.0, AX + 0.9, sz * ZF), 0.7, gold, 10, 4)
		H.crystal(kit, Vector3(0.0, AX + 1.2, sz * ZF), 3.6, 0.5, ice_glass, Vector3(0.3, 0.0, 0.0))
		H.crystal(kit, Vector3(-0.5, AX + 1.2, sz * ZF), 2.4, 0.34, ice_glass, Vector3(-0.7, 0.0, 0.0))
		H.crystal(kit, Vector3(0.5, AX + 1.2, sz * ZF), 2.0, 0.3, ice_glass, Vector3(0.9, 0.0, 0.2 * sz))
		for ic2: int in 5:
			var ix2: float = -3.0 + float(ic2) * 1.5
			var ly2: float = deck + (apex.y - deck) * 0.3
			var hw: float = 5.2 * 0.7
			if absf(ix2) < hw - 0.4:
				kit.cylinder(Vector3(ix2, ly2 - 0.1, sz * ZF), Vector3(ix2, ly2 - 0.5 - 0.35 * float(ic2 % 2), sz * ZF), 0.1, 0.0, 5, ice_glass, false, true)
	U.tube(kit, Vector3(0.0, AX, -ZF), Vector3(0.0, AX, ZF), 0.4, 0.4, steel, 8, true)
	# The two bergs and the floes. The halves of the bergs are parts below.
	for fx: float in [-1.0, 1.0]:
		kit.block(Vector3(fx * 11.6 - 2.4, deck, -2.4), Vector3(fx * 11.6 + 2.4, deck + 0.35, 2.4), white, 0.2, 1)
	# Dark water in the middle, where the floes slide apart.
	kit.block(Vector3(-9.2, deck, -6.2), Vector3(9.2, deck + 0.05, 6.2), U.gloss(U.NAVY), 0.0)
	for wz: float in [-6.2, 6.2]:
		kit.block(Vector3(-9.2, deck, wz - 0.3), Vector3(9.2, deck + 0.2, wz + 0.3), white, 0.1, 1)
	# Floes: low white slabs with a blue edge round the base.
	for fl: Array in [[-9.5, 7.4, 1.6, 1.1], [-4.2, 8.0, 1.1, 0.9], [4.8, 7.8, 1.5, 1.0], [10.6, 6.9, 1.2, 1.2], [-10.8, -7.6, 1.4, 1.0], [-3.0, -8.2, 1.7, 0.9], [5.2, -8.0, 1.2, 1.1], [11.0, -6.8, 1.5, 0.9]]:
		kit.block(Vector3(float(fl[0]) - float(fl[2]), deck, float(fl[1]) - float(fl[3])), Vector3(float(fl[0]) + float(fl[2]), deck + 0.28, float(fl[1]) + float(fl[3])), white, 0.1, 1)
		kit.block(Vector3(float(fl[0]) - float(fl[2]) * 0.8, deck + 0.28, float(fl[1]) - float(fl[3]) * 0.8), Vector3(float(fl[0]) + float(fl[2]) * 0.8, deck + 0.34, float(fl[1]) + float(fl[3]) * 0.8), ice, 0.02, 1)
	# An igloo for the booth, a sign with a snow flake, three small penguins.
	var ig: Vector3 = Vector3(9.4, deck, 7.2)
	U.dome(kit, ig, 2.0, white, 14, 6, 0.8)
	for r: int in 3:
		var ry: float = 0.5 + 0.55 * float(r)
		var rr: float = 2.0 * sqrt(maxf(1.0 - pow(ry / 1.6, 2.0), 0.0)) + 0.02
		U.torus(kit, Transform3D(Basis.IDENTITY, ig + Vector3(0.0, ry, 0.0)), rr, 0.035, ice, 14, 4)
	kit.block(ig + Vector3(-0.6, 0.0, 1.5), ig + Vector3(0.6, 1.0, 2.7), white, 0.2, 1)
	kit.block(ig + Vector3(-0.38, 0.0, 2.55), ig + Vector3(0.38, 0.8, 2.75), navy, 0.05, 1)
	U.ball(kit, ig + Vector3(0.0, 1.62, 0.0), 0.3, U.glow(U.SUN), 8, 5)
	U.sign_board(kit, Vector3(-4.6, deck, 9.0), 0.0, 4.4, 0.9, navy, gold, bulb_a, steel)
	U.star(kit, Vector3(-4.6, deck + 1.47, 9.14), 0.45, 0.2, 0.1, U.glow(U.SKY), 0.0, 6)
	for pq: int in 3:
		_penguin(kit, Vector3(-9.0 + float(pq) * 1.1, deck, 8.2 + 0.2 * float(pq % 2)), 0.5 + 0.12 * float(pq), 0.4 * float(pq) - 0.3, navy, white, orange, sun if pq == 1 else red)
	U.railing(kit, Vector3(-13.0, deck, 9.2), Vector3(-7.0, deck, 9.2), 0.9, white, red, 1.2)
	H.paint(kit, [red, white, sky, navy] as Array[Color])
	result.lights = [Vector3(0.0, AX + 4.0, 0.0), Vector3(9.4, 2.0, 7.2), Vector3(-10.2, 3.0, 0.0), Vector3(10.2, 3.0, 0.0)]
	# --- The ship and its arms, one part that swings and turns over ----------------
	var ship: MeshKit = MeshKit.new()
	var seats: Array[Transform3D] = []
	var outer: Array[PackedVector3Array] = hull_rings(0.0)
	var inner: Array[PackedVector3Array] = hull_rings(0.09)
	var dark_red: Color = U.tone(red, -0.3)
	var segs: PackedColorArray = PackedColorArray([white, dark_red, dark_red, navy, navy, dark_red, dark_red, white])
	U.loft(ship, outer, segs, Vector3.ZERO, false, false, false)
	var in_cols: PackedColorArray = PackedColorArray([ice])
	U.loft(ship, inner, in_cols, Vector3.ZERO, true, false, false)
	# The gunwale, a white rail all round.
	for side: int in 2:
		var jj: int = 0 if side == 0 else 8
		for i: int in outer.size() - 1:
			U.tube(ship, outer[i][jj], outer[i + 1][jj], 0.14, 0.14, white, 5, false)
		for i2: int in outer.size():
			U.ball(ship, outer[i2][jj], 0.14, white, 5, 3)
			U.bulb(ship, outer[i2][jj] + Vector3(0.0, 0.2, 0.0), 0.16, U.glow(U.WHITE))
		# A glowing white stripe along the hull below the rail.
		for i3: int in outer.size() - 1:
			U.tube(ship, outer[i3][1 if side == 0 else 7], outer[i3 + 1][1 if side == 0 else 7], 0.1, 0.1, U.glow(U.WHITE), 4, false)
	# The floor and the spine.
	var fo: PackedVector2Array = PackedVector2Array()
	for fi: int in 24:
		var fa: float = TAU * float(fi) / 24.0
		fo.append(Vector2(cos(fa) * 5.6, sin(fa) * 3.1))
	ship.extrude(fo, -0.62, -0.5, ice)
	ship.block(Vector3(-5.0, -0.5, -0.55), Vector3(5.0, -0.18, 0.55), red, 0.1, 1)
	for k: int in 11:
		U.bulb(ship, Vector3(-4.6 + float(k) * 0.92, -0.14, 0.0), 0.1, bulbs[k % 2])
	var rows: Array[Vector2] = [Vector2(-2.2, 1.0), Vector2(-0.85, -1.0), Vector2(0.85, 1.0), Vector2(2.2, -1.0)]
	for row: Vector2 in rows:
		ship.block(Vector3(-4.3, -0.5, row.x - 0.3), Vector3(4.3, -0.28, row.x + 0.3), navy, 0.05, 1)
		for i3: int in 10:
			var sx: float = (float(i3) - 4.5) * 0.85
			var xf: Transform3D = H.seat_at(Vector3(sx, -0.1, row.x), Vector3(0.0, 0.0, row.y))
			H.seat(ship, xf, white if i3 % 2 == 0 else sky, steel, 0.5)
			seats.append(xf)
		U.tube(ship, Vector3(-4.4, 0.2, row.x + row.y * 0.32), Vector3(4.4, 0.2, row.x + row.y * 0.32), 0.07, 0.07, orange, 6, true)
	# Portholes along both sides, lit at night.
	for px: int in 7:
		var x: float = -4.8 + float(px) * 1.6
		var u: float = x / HL
		var bw: float = hull_b(u)
		var py: float = sheer(u) - 0.9
		var cph: float = (sheer(u) - py) / (sheer(u) - keel(u))
		var zz: float = bw * sqrt(maxf(1.0 - cph * cph, 0.0)) + 0.02
		for ps: float in [-1.0, 1.0]:
			ship.sphere(Vector3(x, py, ps * zz), 0.3, U.glow(U.SUN), 8, 4, true, Vector3(1.0, 1.0, 0.3))
			U.torus(ship, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, py, ps * zz)), 0.22, 0.05, gold, 8, 4)
	# A searchlight on the bow: a lamp and a short beam.
	ship.sphere(Vector3(HL - 0.3, sheer(0.95) + 0.5, 0.0), 0.5, U.glow(U.WHITE), 8, 5)
	ship.cylinder(Vector3(HL - 0.3, sheer(0.95) + 0.5, 0.0), Vector3(HL + 0.7, sheer(0.95) + 0.7, 0.0), 0.5, 0.0, 8, U.glow(U.WHITE), false, true)
	# The bear at the bow.
	var bear: Color = U.matte(U.WHITE)
	var dark: Color = U.matte(U.NAVY)
	var bx: float = 6.0
	ship.sphere(Vector3(bx + 0.3, 1.75, 0.0), 0.8, bear, 10, 6, true, Vector3(1.05, 0.95, 1.0))
	ship.sphere(Vector3(bx + 1.0, 1.55, 0.0), 0.4, bear, 8, 5, true, Vector3(1.2, 0.8, 0.9))
	ship.sphere(Vector3(bx + 1.38, 1.68, 0.0), 0.13, dark, 6, 4)
	ship.sphere(Vector3(bx - 0.4, 0.95, 0.0), 0.8, bear, 10, 6, true, Vector3(1.0, 1.0, 1.1))
	for ez: float in [-1.0, 1.0]:
		ship.sphere(Vector3(bx + 0.1, 2.5, ez * 0.55), 0.22, bear, 6, 4)
		ship.sphere(Vector3(bx + 0.18, 2.5, ez * 0.55), 0.12, U.matte(U.PINK), 6, 3)
		ship.sphere(Vector3(bx + 0.85, 1.95, ez * 0.3), 0.09, dark, 6, 4)
		ship.sphere(Vector3(bx + 0.6, 1.0, ez * 0.7), 0.3, bear, 6, 4, true, Vector3(1.3, 0.7, 0.9))
	U.torus(ship, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(bx - 0.1, 1.25, 0.0)), 0.62, 0.17, red, 10, 5)
	ship.block(Vector3(bx - 0.4, 0.5, 0.45), Vector3(bx - 0.2, 1.0, 0.72), red, 0.04, 1)
	# The bridge, the funnel and the anchor.
	ship.block(Vector3(-6.1, 0.4, -1.3), Vector3(-4.9, 2.1, 1.3), white, 0.1, 1)
	ship.block(Vector3(-6.3, 2.1, -1.5), Vector3(-4.7, 2.35, 1.5), red, 0.08, 1)
	for wz: float in [-0.7, 0.0, 0.7]:
		ship.block(Vector3(-4.93, 1.1, wz - 0.22), Vector3(-4.88, 1.7, wz + 0.22), U.glow(U.SUN), 0.0)
	U.tube(ship, Vector3(-5.5, 2.3, 0.0), Vector3(-5.5, 3.9, 0.0), 0.62, 0.5, red, 12, true)
	U.tube(ship, Vector3(-5.5, 3.3, 0.0), Vector3(-5.5, 3.5, 0.0), 0.66, 0.66, sun, 12, false)
	U.tube(ship, Vector3(-5.5, 3.8, 0.0), Vector3(-5.5, 4.1, 0.0), 0.52, 0.52, navy, 12, true)
	for az3: float in [-1.0, 1.0]:
		var ap: Vector3 = Vector3(5.1, 0.2, az3 * 2.65)
		U.tube(ship, ap + Vector3(0.0, 0.7, 0.0), ap + Vector3(0.0, -0.7, 0.0), 0.12, 0.12, steel, 6, true)
		U.tube(ship, ap + Vector3(0.0, 0.45, -0.3), ap + Vector3(0.0, 0.45, 0.3), 0.1, 0.1, steel, 6, true)
		U.tube(ship, ap + Vector3(0.0, -0.7, 0.0), ap + Vector3(0.0, -0.4, az3 * 0.45), 0.1, 0.1, steel, 6, true)
	# The penguin captain at the stern.
	_penguin(ship, Vector3(-5.5, 2.35, 0.9), 1.0, PI, dark, bear, orange, sun)
	# The arms: two pairs of beams, rungs, round bearings at the pins.
	ship.transform_from(0, Transform3D(Basis.from_scale(Vector3(SC, SC, SC)), Vector3(0.0, -ARM, 0.0)))
	for az2: float in [-1.0, 1.0]:
		var z2: float = ZA * az2
		U.tube(ship, Vector3(0.0, 0.0, z2), Vector3(0.0, -ARM + 0.3, z2), 0.32, 0.28, red, 8, true)
		for q: float in [-1.8, -4.1, -6.4]:
			U.tube(ship, Vector3(0.0, q, z2), Vector3(0.0, q - 0.4, z2), 0.4, 0.4, white, 8, true)
		U.tube(ship, Vector3(0.0, 0.0, z2 - az2 * 0.14), Vector3(0.0, 0.0, z2 + az2 * 0.18), 1.1, 1.1, gold, 14, true)
		U.star(ship, Vector3(0.0, 0.0, z2 + az2 * 0.24), 0.8, 0.36, 0.12, U.glow(U.SKY), 0.0 if az2 > 0.0 else PI, 6)
		U.tube(ship, Vector3(0.0, -ARM + 0.3, z2 - az2 * 0.16), Vector3(0.0, -ARM + 0.3, z2 + az2 * 0.16), 0.55, 0.55, gold, 12, true)
		U.tube(ship, Vector3(0.0, -ARM + 0.3, az2 * (HB * SC - 0.5)), Vector3(0.0, -ARM + 0.3, z2), 0.5, 0.5, gold, 10, true)
	for k2: int in 3:
		var ry: float = -2.5 - float(k2) * 2.0
		U.tube(ship, Vector3(0.0, ry, -ZA), Vector3(0.0, ry, ZA), 0.07, 0.07, steel, 5, true)
	H.paint(ship, [red, white, sky, navy] as Array[Color])
	var ship_i: int = ContentUtil.add_part(result, ship, Transform3D(Basis.IDENTITY, Vector3(0.0, AX, 0.0)), -1, "loop", Vector3.BACK, 0.17, 1.0, 0.0)
	for xf2: Transform3D in seats:
		var moved: Transform3D = Transform3D(xf2.basis, xf2.origin * SC + Vector3(0.0, -ARM, 0.0))
		ContentUtil.add_seat(result, ship_i, moved)
	# --- Icebergs: each in two halves that open and close --------------------------
	for bi: int in 2:
		var cx: float = -11.6 if bi == 0 else 11.6
		for half: float in [-1.0, 1.0]:
			var hk: MeshKit = MeshKit.new()
			var base_y: float = deck + 0.35
			var zc: float = half * 1.5
			H.crystal(hk, Vector3(0.0, base_y, zc), 5.0 - 0.4 * float(bi), 1.5, ice_glass, Vector3(0.5 * half * 0.0 + 0.3, 0.0, half * 0.2), 6)
			U.ball(hk, Vector3(0.3, base_y + 3.7 - 0.4 * float(bi), zc + half * 0.1), 0.65, white, 8, 5)
			H.crystal(hk, Vector3(-1.0, base_y, zc * 1.5), 2.0, 0.62, ice_glass, Vector3(-0.8, 0.0, half * 0.3), 5)
			H.crystal(hk, Vector3(1.0, base_y, zc * 1.4), 1.6, 0.55, ice_glass, Vector3(1.0, 0.0, half * 0.2), 5)
			hk.block(Vector3(-1.6, base_y, half * 0.5), Vector3(1.6, base_y + 0.7, half * 2.3), white, 0.25, 1)
			var piv: Transform3D = Transform3D(Basis.IDENTITY, Vector3(cx, 0.0, 0.0))
			ContentUtil.set_idle(result, ContentUtil.add_part(result, hk, piv, -1, "slide", Vector3(0.0, 0.0, half), 0.3, 1.3, 0.0), 0.3)
	# The floes in the middle slide apart and together with the swing.
	for fh: float in [-1.0, 1.0]:
		var fk: MeshKit = MeshKit.new()
		fk.block(Vector3(-5.6, deck + 0.05, 0.0 if fh > 0.0 else -3.0), Vector3(5.6, deck + 0.4, 3.0 if fh > 0.0 else 0.0), white, 0.2, 1)
		fk.block(Vector3(-4.6, deck + 0.4, 0.3 if fh > 0.0 else -2.7), Vector3(4.6, deck + 0.46, 2.7 if fh > 0.0 else -0.3), U.gloss(U.SKY), 0.02, 1)
		H.crystal(fk, Vector3(-2.0, deck + 0.4, 1.5 * fh), 1.4, 0.5, ice_glass, Vector3(0.0, 0.0, 0.0), 5)
		ContentUtil.set_idle(result, ContentUtil.add_part(result, fk, Transform3D.IDENTITY, -1, "slide", Vector3(0.0, 0.0, fh), 0.17, 2.4, 0.0), 0.4)
	# --- Northern lights streaming from the two frames ------------------------------
	for rz: float in [-1.0, 1.0]:
		var rk: MeshKit = MeshKit.new()
		_ribbon(rk, 7.5, 1.0)
		ContentUtil.set_idle(result, ContentUtil.add_part(result, rk, Transform3D(Basis.IDENTITY, Vector3(0.0, AX + 4.2, rz * ZF)), -1, "swing", Vector3.UP, 0.22, 0.35, 0.0 if rz < 0.0 else 0.5), 0.6)
	return ContentUtil.finish(result, kit)


## A ribbon of light rising from the origin in a wave, wide at the top, mint to
## violet, two sided.
static func _ribbon(kit: MeshKit, h: float, w: float) -> void:
	var cols: Array[Color] = [U.glow(U.MINT), U.glow(U.TEAL), U.glow(U.SKY), U.glow(U.VIOLET), U.glow(U.MAGENTA)]
	var rows: int = 8
	var prev_c: Vector3 = Vector3.ZERO
	var prev_w: Vector3 = Vector3(0.0, 0.0, w * 0.3)
	var prev_col: Color = cols[0]
	for i: int in range(1, rows + 1):
		var t: float = float(i) / float(rows)
		var c: Vector3 = Vector3(sin(t * 5.0) * 0.9 * t, h * t, 0.0)
		var wv: Vector3 = Vector3(0.0, 0.0, w * (0.3 + 1.6 * t))
		var col: Color = cols[mini(int(t * float(cols.size())), cols.size() - 1)]
		var n: Vector3 = Vector3(1.0, 0.0, 0.0)
		kit.quad(prev_c - prev_w, prev_c + prev_w, c + wv, c - wv, n, n, n, n, prev_col, prev_col, col, col)
		kit.quad(prev_c - prev_w, prev_c + prev_w, c + wv, c - wv, -n, -n, -n, -n, prev_col, prev_col, col, col)
		prev_c = c
		prev_w = wv
		prev_col = col


## A small penguin standing on base, facing along yaw (0 faces +x), scale s.
static func _penguin(kit: MeshKit, base: Vector3, s: float, yaw: float, dark: Color, belly: Color, beak: Color, hat: Color) -> void:
	var b: Basis = Basis(Vector3.UP, -yaw)
	var xf: Transform3D = Transform3D(b, base)
	kit.sphere(xf * (Vector3(0.0, 0.7, 0.0) * s), 0.55 * s, dark, 10, 6, true, Vector3(0.85, 1.25, 0.85), b)
	kit.sphere(xf * (Vector3(0.12, 0.62, 0.0) * s), 0.44 * s, belly, 8, 5, true, Vector3(0.6, 1.1, 0.8), b)
	kit.sphere(xf * (Vector3(0.0, 1.5, 0.0) * s), 0.36 * s, dark, 8, 5, true, Vector3.ONE, b)
	kit.cylinder(xf * (Vector3(0.28, 1.5, 0.0) * s), xf * (Vector3(0.62, 1.45, 0.0) * s), 0.1 * s, 0.0, 5, beak, false, true)
	for ez: float in [-1.0, 1.0]:
		kit.sphere(xf * (Vector3(0.24, 1.6, ez * 0.14) * s), 0.07 * s, belly, 5, 3)
		kit.box(Transform3D(b, xf.origin + b * (Vector3(0.0, 0.78, ez * 0.5) * s)), Vector3(0.12, 0.34, 0.04) * s, dark, 0.0)
		kit.box(Transform3D(b, xf.origin + b * (Vector3(0.12, 0.04, ez * 0.2) * s)), Vector3(0.2, 0.04, 0.12) * s, beak, 0.0)
	kit.cylinder(xf * (Vector3(0.0, 1.8, 0.0) * s), xf * (Vector3(0.0, 2.25, 0.0) * s), 0.34 * s, 0.1 * s, 6, hat, true, true)
