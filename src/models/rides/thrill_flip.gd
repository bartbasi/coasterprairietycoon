# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Flip gondola: a long beam on two side pylons turns over and over. At each
## end a back to back bench hangs between two big butterfly wings edged with
## bulbs, and a pinwheel disc on the beam shows the turning. 30 seats,
## 4 by 4 tiles. Palette: mint, pink, sun yellow, with white and gold.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var mint: Color = U.gloss(U.MINT)
	var pink: Color = U.gloss(U.PINK)
	var sun: Color = U.gloss(U.SUN)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.PINK)
	var cols: Array[Color] = [bulb_a, bulb_b]
	var magenta: Color = U.gloss(U.MAGENTA)
	var pal: Dictionary = {"a": mint, "b": pink, "c": sun, "bulb": bulb_a, "gold": bulb_b}
	var deck: float = U.round_base(kit, 7.5, pal, 1, 32, 0.8, 3, true, 0.3)
	var hub_y: float = 8.4
	_plaza(kit, deck, 7.5)
	var flags: Array[Vector3] = []
	# Two hourglass pylons, one each side of the flip. Thin in z so the wings
	# turn past them. The beam's axle passes through each waist.
	for z: float in [-3.6, 3.6]:
		_hourglass(kit, hub_y, z, deck, mint, pink, white, gold, steel, cols)
		flags.append(Vector3(0.0, hub_y + 8.7, z))
	U.tube(kit, Vector3(0.0, hub_y, -3.9), Vector3(0.0, hub_y, 3.9), 0.3, 0.3, steel, 12, true)
	# The beam.
	var beam: MeshKit = MeshKit.new()
	U.tube(beam, Vector3(-5.1, 0.0, 0.0), Vector3(5.1, 0.0, 0.0), 0.3, 0.3, mint, 12, true)
	for sx: float in [-3.4, -1.9, 1.9, 3.4]:
		U.tube(beam, Vector3(sx - 0.2, 0.0, 0.0), Vector3(sx + 0.2, 0.0, 0.0), 0.36, 0.36, white, 12, true)
	for zz: float in [-1.0, 1.0]:
		var face: Basis = Basis(Vector3.RIGHT, PI * 0.5)
		var xf: Transform3D = Transform3D(face, Vector3(0.0, 0.0, zz * 1.05))
		U.sectors(beam, 0.0, 0.0, 1.5, pink, sun, 12, 0.0, xf if zz > 0.0 else Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.0, zz * 1.05)))
		U.torus(beam, Transform3D(face, Vector3(0.0, 0.0, zz * 1.05)), 1.5, 0.12, gold, 20, 6)
		U.ball(beam, Vector3(0.0, 0.0, zz * 1.2), 0.3, gold, 10, 7)
	U.tube(beam, Vector3(0.0, 0.0, -1.05), Vector3(0.0, 0.0, 1.05), 1.4, 1.4, mint, 16, false)
	var seats: Array[Transform3D] = []
	for sx2: float in [-5.0, 5.0]:
		var out: float = signf(sx2)
		# Two wings, a pair of big leaf plates in the XY plane.
		var wing: PackedVector2Array = PackedVector2Array()
		for i: int in 24:
			var a: float = TAU * float(i) / 24.0
			var rx: float = 0.85 + 0.2 * cos(a)
			wing.append(Vector2(cos(a) * rx * 0.92, sin(a) * 2.5 * (0.85 + 0.15 * cos(a * 2.0))))
		for z2: float in [-2.3, 2.3]:
			U.plate(beam, wing, 0.16, Transform3D(Basis.IDENTITY, Vector3(sx2, 0.0, z2)), pink if z2 < 0.0 else magenta)
			var inner: PackedVector2Array = PackedVector2Array()
			for p: Vector2 in wing:
				inner.append(p * 0.62)
			U.plate(beam, inner, 0.2, Transform3D(Basis.IDENTITY, Vector3(sx2, 0.0, z2 + signf(z2) * 0.02)), sun)
			var core: PackedVector2Array = PackedVector2Array()
			for p2: Vector2 in wing:
				core.append(p2 * 0.34)
			U.plate(beam, core, 0.24, Transform3D(Basis.IDENTITY, Vector3(sx2, 0.0, z2 + signf(z2) * 0.03)), U.glow("#FFE9A0"))
			for i2: int in 24:
				if i2 % 2 == 0:
					var q: Vector2 = wing[i2] * 1.02
					U.bulb(beam, Vector3(sx2 + q.x, q.y, z2 + signf(z2) * 0.14), 0.09, cols[(i2 / 2) % 2])
		# Cross arms to the beam and the bench body.
		U.tube(beam, Vector3(sx2 - out * 0.6, 0.0, 0.0), Vector3(sx2, 0.0, 0.0), 0.2, 0.2, steel, 8, true)
		beam.block(Vector3(sx2 - 0.55, -0.7, -2.3), Vector3(sx2 + 0.55, -0.45, 2.3), white, 0.05, 1)
		beam.block(Vector3(sx2 - 0.4, -0.76, -2.15), Vector3(sx2 + 0.4, -0.7, 2.15), U.glow("#FF8FC4"), 0.0)
		for ez: float in [-2.4, 2.4]:
			U.tube(beam, Vector3(sx2, -0.45, ez), Vector3(sx2, 0.5, ez), 0.05, 0.05, steel, 5, true)
			beam.sphere(Vector3(sx2, 0.62, ez), 0.2, U.glow("#FFE066"), 6, 4, true)
		beam.block(Vector3(sx2 - 0.07, -0.45, -2.3), Vector3(sx2 + 0.07, 0.6, 2.3), mint, 0.03, 1)
		for k2: int in 6:
			U.bulb(beam, Vector3(sx2, 0.7, -2.0 + float(k2) * 0.8), 0.09, cols[k2 % 2])
		for k3: int in 8:
			var xf2: Transform3D = Transform3D(Basis(Vector3.UP, -out * PI * 0.5), Vector3(sx2 + out * 0.55, -0.3, -1.75 + float(k3) * 0.5))
			U.seat(beam, xf2, sun if k3 % 2 == 0 else mint, steel, 0.4, true)
			seats.append(xf2)
		for k4: int in 7:
			var xf3: Transform3D = Transform3D(Basis(Vector3.UP, out * PI * 0.5), Vector3(sx2 - out * 0.55, -0.3, -1.5 + float(k4) * 0.5))
			U.seat(beam, xf3, mint if k4 % 2 == 0 else sun, steel, 0.4, true)
			seats.append(xf3)
	var part: int = ContentUtil.add_part(result, beam, Transform3D(Basis.IDENTITY, Vector3(0.0, hub_y, 0.0)), -1, "spin", Vector3(0.0, 0.0, 1.0), 0.8, 0.0, 0.0)
	for s: Transform3D in seats:
		ContentUtil.add_seat(result, part, s)
	for fp: Vector3 in flags:
		var fk: MeshKit = MeshKit.new()
		U.pennant(fk, Vector3.ZERO, Vector3.RIGHT, 1.5, pink)
		U.pennant(fk, Vector3(0.0, -0.5, 0.0), Vector3.RIGHT, 1.2, sun)
		var fi: int = ContentUtil.add_part(result, fk, Transform3D(Basis.IDENTITY, fp), -1, "swing", Vector3.UP, 0.5, 0.35, 0.0)
		ContentUtil.set_idle(result, fi, 0.8)
	U.sign_board(kit, Vector3(-4.8, deck, 4.2), 0.5, 3.0, 0.8, U.matte(U.NAVY), gold, bulb_a, steel)
	U.star(kit, Vector3(-4.8 + sin(0.5) * 0.12, deck + 1.47, 4.2 + cos(0.5) * 0.12), 0.38, 0.17, 0.08, U.glow(U.SUN), 0.5)
	result.lights = [Vector3(0.0, hub_y + 1.0, 0.0), Vector3(0.0, hub_y + 5.5, -3.6), Vector3(0.0, hub_y + 5.5, 3.6), Vector3(0.0, 2.2, -3.6), Vector3(0.0, 2.2, 3.6), Vector3(-4.8, 3.0, 4.0), Vector3(4.8, 3.0, -4.0)]
	return ContentUtil.finish(result, kit)


## The floor: a night blue clock face with a gold ring, glowing hour marks and
## two hands in the ground.
static func _plaza(kit: MeshKit, deck: float, r: float) -> void:
	var y: float = deck + 0.03
	U.annulus(kit, y, 0.0, r - 0.6, U.matte("#26356B"), 24)
	U.annulus(kit, y + 0.01, r - 1.5, r - 1.25, U.metal(U.GOLD), 24)
	U.annulus(kit, y + 0.01, 0.0, 1.0, U.metal(U.GOLD), 16)
	U.annulus(kit, y + 0.02, 0.0, 0.7, U.glow("#FFE066"), 12)
	for i: int in 12:
		var a: float = TAU * float(i) / 12.0
		var big: bool = i % 3 == 0
		var rr: float = r - 2.1
		var b: Basis = Basis(Vector3.UP, -a)
		kit.box(Transform3D(b, Vector3(cos(a) * rr, y + 0.03, sin(a) * rr)), Vector3(0.45 if big else 0.28, 0.02, 0.12 if big else 0.07), U.glow("#7FD6FF" if big else "#FF8FC4"), 0.0)
	# The hands: a long one toward ten and a short one toward two.
	for h: Vector2 in [Vector2(-0.95, 3.9), Vector2(0.5, 2.5)]:
		var ang: float = h.x * PI
		var len: float = h.y
		var bh: Basis = Basis(Vector3.UP, -ang)
		kit.box(Transform3D(bh, Vector3(cos(ang) * len * 0.5, y + 0.02, sin(ang) * len * 0.5)), Vector3(len * 0.5, 0.015, 0.1), U.metal(U.GOLD), 0.0)


## One hourglass pylon at z: a flat glass body with a gold sand heap, a thin
## falling stream, caps, two posts and a bearing at the waist where the axle
## goes through.
static func _hourglass(kit: MeshKit, hub_y: float, z: float, deck: float, mint: Color, pink: Color, white: Color, gold: Color, steel: Color, cols: Array[Color]) -> void:
	var prof: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -7.6), Vector2(1.6, -7.0), Vector2(2.35, -6.0), Vector2(2.6, -4.6), Vector2(2.3, -3.2), Vector2(1.4, -1.6), Vector2(0.55, -0.4),
		Vector2(0.45, 0.0), Vector2(0.55, 0.4), Vector2(1.4, 1.6), Vector2(2.3, 3.2), Vector2(2.6, 4.6), Vector2(2.35, 6.0), Vector2(1.6, 7.0), Vector2(0.0, 7.6)])
	# No glass body, only its outline: two thin bright ribs and three rings.
	var rim: Color = U.glow("#7FD6FF")
	for sx: float in [-1.0, 1.0]:
		for i: int in range(1, prof.size() - 2):
			var p0: Vector2 = prof[i]
			var p1: Vector2 = prof[i + 1]
			U.tube(kit, Vector3(sx * p0.x, hub_y + p0.y, z), Vector3(sx * p1.x, hub_y + p1.y, z), 0.1, 0.1, rim, 5, false)
	var flat: Basis = Basis.from_scale(Vector3(1.0, 1.0, 0.3))
	for ry: Vector2 in [Vector2(1.6, -7.0), Vector2(0.45, 0.0), Vector2(1.6, 7.0)]:
		var rr: float = ry.x
		var yy: float = ry.y
		kit.lathe(Transform3D(flat, Vector3(0.0, hub_y, z)), PackedVector2Array([Vector2(rr + 0.05, yy - 0.09), Vector2(rr + 0.05, yy + 0.09), Vector2(rr - 0.1, yy + 0.09)]), 12, rim, false)
		kit.lathe(Transform3D(flat, Vector3(0.0, hub_y, z)), PackedVector2Array([Vector2(rr - 0.1, yy - 0.09), Vector2(rr + 0.05, yy - 0.09)]), 12, rim, false)
	# The sand, a solid body: a peaked heap below, a sinking bowl above and a
	# thin stream between.
	var sand: Color = U.glow("#FFC24D")
	var sflat: Basis = Basis.from_scale(Vector3(0.9, 1.0, 0.3))
	var heap: PackedVector2Array = PackedVector2Array([Vector2(0.0, -7.3), Vector2(1.5, -7.1), Vector2(2.1, -6.4), Vector2(1.7, -5.4), Vector2(0.9, -4.4), Vector2(0.35, -3.4), Vector2(0.0, -3.2)])
	kit.lathe(Transform3D(sflat, Vector3(0.0, hub_y, z)), heap, 12, sand, true)
	var upper: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.2), Vector2(0.4, 0.25), Vector2(1.2, 1.4), Vector2(2.0, 2.9), Vector2(2.3, 4.1), Vector2(1.5, 4.0), Vector2(0.0, 3.0)])
	kit.lathe(Transform3D(sflat, Vector3(0.0, hub_y, z)), upper, 12, sand, true)
	kit.cylinder(Vector3(0.0, hub_y + 0.2, z), Vector3(0.0, hub_y - 3.3, z), 0.09, 0.09, 5, sand, false, false)
	# Caps and posts.
	for s: float in [-1.0, 1.0]:
		var cy: float = hub_y + s * 7.85
		kit.block(Vector3(-3.3, cy - 0.3, z - 0.6), Vector3(3.3, cy + 0.3, z + 0.6), gold, 0.1, 1)
		kit.block(Vector3(-2.9, cy + (0.3 if s > 0.0 else -0.4), z - 0.45), Vector3(2.9, cy + (0.4 if s > 0.0 else -0.3), z + 0.45), pink, 0.05, 1)
	for x: float in [-3.0, 3.0]:
		var bottom: float = hub_y - 7.55
		U.tube(kit, Vector3(x, bottom, z), Vector3(x, hub_y + 7.6, z), 0.3, 0.26, mint, 10, true)
		for k: int in 5:
			var yy: float = bottom + 1.4 + float(k) * 3.0
			U.tube(kit, Vector3(x, yy, z), Vector3(x, yy + 0.35, z), 0.34, 0.34, white, 10, true)
		for k2: int in 10:
			U.bulb(kit, Vector3(x * 0.9, bottom + 0.6 + float(k2) * 1.5, z - signf(z) * 0.32), 0.1, cols[k2 % 2])
		U.ball(kit, Vector3(x, hub_y + 7.75, z), 0.34, gold, 8, 5)
	# A glowing star on the top cap and feet on the deck.
	U.star(kit, Vector3(0.0, hub_y + 8.9, z), 0.7, 0.3, 0.12, U.glow("#FFE066"), 0.0, 5)
	U.tube(kit, Vector3(0.0, hub_y + 8.25, z), Vector3(0.0, hub_y + 8.6, z), 0.1, 0.1, steel, 6, true)
	for x2: float in [-3.0, 3.0]:
		U.ball(kit, Vector3(x2, deck + 0.1, z), 0.6, white, 10, 6, Vector3(1.0, 0.45, 1.0))
	# The bearing at the waist: a pink block, a gold ring and a dome.
	kit.block(Vector3(-0.75, hub_y - 0.6, z - 0.5), Vector3(0.75, hub_y + 0.6, z + 0.5), pink, 0.12, 1)
	U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, hub_y, z - signf(z) * 0.52)), 0.55, 0.1, gold, 14, 5)
