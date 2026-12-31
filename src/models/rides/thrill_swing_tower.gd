# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Swing tower: a painted tower under a lamp-hung striped crown. Sixteen swings
## on chains turn around it, two seats each. It stands in a round garden of
## flower beds with a pond and a little bridge. 32 seats, 4 by 4 tiles.
## Paint slots: Tower white, Seats mint, Canopy magenta, Base sun yellow.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_i.gd")
const TOP_Y: float = 14.0
const GROUND: float = 0.5


static func build(_style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_garden(kit)
	_tower(kit)
	var magenta: Color = U.gloss(U.MAGENTA)
	var mint: Color = U.gloss(U.MINT)
	var sun: Color = U.gloss(U.SUN)
	var white: Color = U.gloss(U.WHITE)
	var pink: Color = U.gloss(U.PINK)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	# The crown: striped canopy, a drum of painted panels, lamps and pendants.
	var crown: MeshKit = MeshKit.new()
	var tent: PackedVector2Array = PackedVector2Array([Vector2(3.1, -0.45), Vector2(3.1, 0.0), Vector2(2.5, 0.6), Vector2(1.5, 1.25), Vector2(0.7, 1.7), Vector2(0.0, 1.9)])
	crown.lathe(Transform3D.IDENTITY, tent, 16, magenta, true, 0.0, PackedColorArray([magenta, white]), 25.0)
	crown.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -0.45), Vector2(3.1, -0.45)]), 16, U.tone(magenta, -0.15), false)
	U.torus(crown, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), 3.1, 0.12, gold, 24, 5)
	# The drum under the canopy: sixteen painted panels with lit frames.
	crown.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(2.1, -0.45), Vector2(2.1, -1.7), Vector2(0.0, -1.7)]), 16, U.tone(white, -0.05), false)
	var panel_cols: Array[Color] = [mint, sun, pink, magenta]
	for k: int in 16:
		var a: float = TAU * (float(k) + 0.5) / 16.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var yaw: Basis = ContentUtil.yaw_forward(dir)
		crown.box(Transform3D(yaw, dir * 2.1 + Vector3(0.0, -1.07, 0.0)), Vector3(0.36, 0.5, 0.05), panel_cols[k % 4], 0.0)
		if k % 2 == 0:
			U.ball(crown, dir * 2.17 + Vector3(0.0, -1.07, 0.0), 0.1, U.glow(U.WHITE), 5, 3)
	U.torus(crown, Transform3D(Basis.IDENTITY, Vector3(0.0, -1.7, 0.0)), 2.1, 0.09, gold, 18, 4)
	# Pendants and lamps round the rim, and a ring of lamps on a pole above the canopy.
	for k3: int in 16:
		var a3: float = TAU * (float(k3) + 0.5) / 16.0
		var dir3: Vector3 = Vector3(cos(a3), 0.0, sin(a3))
		var side: Vector3 = Vector3(-dir3.z, 0.0, dir3.x)
		var p0: Vector3 = dir3 * 3.1 + side * 0.6 + Vector3(0.0, -0.45, 0.0)
		var p1: Vector3 = dir3 * 3.1 - side * 0.6 + Vector3(0.0, -0.45, 0.0)
		var p2: Vector3 = dir3 * 3.1 + Vector3(0.0, -1.1, 0.0)
		var pc: Color = sun if k3 % 2 == 0 else mint
		crown.tri_flat(p0, p1, p2, pc, dir3)
		crown.tri_flat(p0, p1, p2, pc, -dir3)
		U.ball(crown, dir3 * 3.15 + Vector3(0.0, -1.2, 0.0), 0.15, cols[k3 % 2], 6, 4)
		U.bulb(crown, dir3 * 2.7 + Vector3(0.0, -0.5, 0.0), 0.1, cols[(k3 + 1) % 2])
		if k3 % 2 == 0:
			U.tube(crown, dir3 * 3.0 + Vector3(0.0, 0.0, 0.0), dir3 * 3.0 + Vector3(0.0, 0.7, 0.0), 0.04, 0.04, gold, 4, false)
			U.ball(crown, dir3 * 3.0 + Vector3(0.0, 0.8, 0.0), 0.17, U.glow(U.SUN), 6, 4)
	U.ball(crown, Vector3(0.0, 2.0, 0.0), 0.26, gold, 10, 7)
	U.tube(crown, Vector3(0.0, 2.0, 0.0), Vector3(0.0, 3.1, 0.0), 0.06, 0.04, steel, 6, true)
	U.torus(crown, Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0.0, 1.3, 0.0)), 1.1, 0.07, U.glow(U.SUN), 14, 4)
	U.pennant(crown, Vector3(0.0, 3.0, 0.0), Vector3.RIGHT, 1.6, sun)
	U.pennant(crown, Vector3(0.0, 2.6, 0.0), Vector3.RIGHT, 1.3, pink)
	# Swings: the chain tops at the rim, the seats low and out, exactly where they were.
	var seats: Array[Transform3D] = []
	for i: int in 16:
		var a4: float = TAU * float(i) / 16.0
		var out: Vector3 = Vector3(cos(a4), 0.0, sin(a4))
		var tang: Vector3 = Vector3(-out.z, 0.0, out.x)
		var low: Vector3 = out * 5.3 + Vector3(0.0, -6.2, 0.0)
		var yaw: Basis = ContentUtil.yaw_forward(tang)
		for off: float in [-0.5, 0.5]:
			var top: Vector3 = out * 2.7 + Vector3(0.0, -0.45, 0.0)
			U.tube(crown, top + tang * off * 0.8, low + tang * off * 0.5 + Vector3(0.0, 0.2, 0.0), 0.03, 0.03, steel, 4, false)
		var cc: Color = mint if i % 2 == 0 else magenta
		crown.box(Transform3D(yaw, low + Vector3(0.0, -0.05, 0.0)), Vector3(0.55, 0.07, 0.35), cc, 0.0)
		crown.box(Transform3D(yaw, low + yaw * Vector3(0.0, 0.4, 0.3)), Vector3(0.55, 0.35, 0.05), cc, 0.0)
		crown.box(Transform3D(yaw, low + yaw * Vector3(0.0, 0.2, -0.33)), Vector3(0.58, 0.03, 0.03), steel, 0.0)
		for sx: float in [-0.25, 0.25]:
			seats.append(Transform3D(yaw, low + yaw * Vector3(sx, 0.05, 0.0)))
	var part: int = ContentUtil.add_part(result, crown, Transform3D(Basis.IDENTITY, Vector3(0.0, TOP_Y, 0.0)), -1, "spin", Vector3.UP, 0.8, 0.0, 0.0)
	for s: Transform3D in seats:
		ContentUtil.add_seat(result, part, s)
	result.lights = [Vector3(0.0, TOP_Y + 2.0, 0.0)]
	# Butterflies over the beds, ducks and a fountain on the pond.
	var bf: MeshKit = MeshKit.new()
	for q: int in 4:
		var ba: float = TAU * float(q) / 4.0
		var bp: Vector3 = Vector3(cos(ba) * 3.7, 1.7 + 0.4 * float(q % 2), sin(ba) * 3.7)
		var tg: Vector3 = Vector3(-sin(ba), 0.0, cos(ba))
		var bc: Color = pink if q % 2 == 0 else sun
		for sw: float in [-1.0, 1.0]:
			bf.tri_flat(bp, bp + tg * sw * 0.4 + Vector3(0.0, 0.3, 0.0), bp + tg * sw * 0.4 + Vector3(cos(ba), 0.0, sin(ba)) * 0.3, bc, Vector3.UP)
			bf.tri_flat(bp, bp + tg * sw * 0.4 + Vector3(cos(ba), 0.0, sin(ba)) * 0.3, bp + tg * sw * 0.4 + Vector3(0.0, 0.3, 0.0), bc, Vector3.DOWN)
		U.ball(bf, bp, 0.07, U.matte(U.NAVY), 4, 3, Vector3(1.0, 1.0, 2.0))
	ContentUtil.add_part(result, bf, Transform3D.IDENTITY, -1, "spin", Vector3.UP, 0.15, 0.0, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 1.0
	var dk: MeshKit = MeshKit.new()
	for q2: int in 2:
		var dp: Vector3 = Vector3(float(q2) * 1.3, 0.0, 0.0)
		U.ball(dk, dp + Vector3(0.0, 0.15, 0.0), 0.28, U.gloss(U.SUN), 7, 4, Vector3(1.0, 0.8, 1.3))
		U.ball(dk, dp + Vector3(0.0, 0.5, -0.25), 0.16, U.gloss(U.SUN), 6, 4)
		U.tube(dk, dp + Vector3(0.0, 0.5, -0.38), dp + Vector3(0.0, 0.47, -0.55), 0.06, 0.04, U.gloss(U.ORANGE), 4, true)
	ContentUtil.add_part(result, dk, Transform3D(Basis.IDENTITY, Vector3(-4.5, 0.5, -6.0)), -1, "swing", Vector3.BACK, 0.2, 0.08, 0.0)
	result.parts[result.parts.size() - 1]["idle"] = 1.0
	return ContentUtil.finish(result, kit)


# The ground: a slab, a yellow plinth, eight flower beds, a pond ring and a bridge.
static func _garden(kit: MeshKit) -> void:
	var sun: Color = U.gloss(U.SUN)
	var cream: Color = U.matte("#F6E7C4")
	var water: Color = ModelStyle.flow(U.lin("#2CC4E6"))
	var white: Color = U.gloss(U.WHITE)
	# Ground slab (closed), then the plinth and the pond ring as closed solids on it.
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, GROUND), Vector2(8.1, GROUND), Vector2(8.1, 0.0), Vector2(0.0, 0.0)]), 28, cream, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, GROUND + 0.35), Vector2(5.0, GROUND + 0.35), Vector2(5.2, GROUND), Vector2(0.0, GROUND)]), 24, sun, false)
	kit.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(6.0, GROUND + 0.1), Vector2(7.5, GROUND + 0.1), Vector2(7.5, GROUND), Vector2(6.0, GROUND)]), 24, water, false)
	for rr: float in [5.7, 7.8]:
		U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, GROUND + 0.1, 0.0)), rr, 0.28, sun, 24, 5)
	# Eight beds: a green mound with a crowd of blooms in the Base colours.
	var bloom: Array[Color] = [U.gloss(U.PINK), U.gloss(U.SUN), U.gloss(U.WHITE), U.gloss(U.MAGENTA), U.gloss(U.CORAL)]
	for k: int in 8:
		var a: float = TAU * (float(k) + 0.5) / 8.0
		var c: Vector3 = Vector3(cos(a) * 3.9, GROUND + 0.35, sin(a) * 3.9)
		var bed: PackedVector2Array = PackedVector2Array()
		for j: int in 8:
			var ja: float = TAU * float(j) / 8.0
			bed.append(Vector2(c.x + cos(a + ja) * 0.0 + cos(ja) * 1.0, c.z + sin(ja) * 0.75))
		kit.extrude(bed, c.y - 0.01, c.y + 0.22, U.matte("#3FA34D"), Transform3D.IDENTITY, true)
		for b: int in 7:
			var ba: float = float(b) * 2.399
			var br: float = 0.12 + 0.62 * sqrt(float(b) / 7.0)
			U.ball(kit, c + Vector3(cos(ba) * br, 0.38 + 0.08 * float(b % 3), sin(ba) * br * 0.75), 0.17, bloom[(b + k) % 5], 6, 4)
	# The tower's own ring of blooms at its foot.
	U.torus(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, GROUND + 0.5, 0.0)), 2.1, 0.26, U.matte("#3FA34D"), 18, 4)
	for k2: int in 16:
		var a2: float = TAU * float(k2) / 16.0
		U.ball(kit, Vector3(cos(a2) * 2.1, GROUND + 0.85, sin(a2) * 2.1), 0.22, bloom[k2 % 5], 7, 4)
	# Lily pads and lotus in the pond, reeds at the edge.
	for k3: int in 9:
		var a3: float = 0.7 + 0.62 * float(k3) + 0.2 * sin(float(k3))
		var rp: float = 6.4 + 0.5 * sin(float(k3) * 1.7)
		var pp: Vector3 = Vector3(cos(a3) * rp, GROUND + 0.1, sin(a3) * rp)
		if absf(sin(a3) - 1.0) < 0.15 and cos(a3) > -0.4 and cos(a3) < 0.4:
			continue
		kit.cylinder(pp, pp + Vector3(0.0, 0.05, 0.0), 0.34, 0.34, 7, U.matte("#3FA34D"), true, false)
		if k3 % 3 == 0:
			U.ball(kit, pp + Vector3(0.0, 0.2, 0.0), 0.16, U.gloss(U.PINK), 6, 4)
	# A little arched bridge across the pond at the front, with rails and lamps.
	N.planks(kit, 0.0, 5.0, 7.9, GROUND + 0.45, 1.6, U.matte("#B5733C"), white, 0.75)
	for sx: float in [-1.0, 1.0]:
		U.lamp(kit, Vector3(sx * 1.0, GROUND + 0.4, 7.9), 1.9, U.metal(U.GOLD), U.glow(U.SUN))
	# Lamp posts along the plinth edge, a booth and a sign.
	var lamp_cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	for k4: int in 8:
		var a4: float = TAU * float(k4) / 8.0 + PI / 8.0
		if sin(a4) > 0.85 and absf(cos(a4)) < 0.5:
			continue
		var lp: Vector3 = Vector3(cos(a4) * 5.45, GROUND, sin(a4) * 5.45)
		U.lamp(kit, lp, 2.2, U.metal(U.GOLD), lamp_cols[k4 % 2])
	U.booth(kit, Vector3(6.2, GROUND, 5.6), -0.8, U.gloss(U.MINT), U.gloss(U.MAGENTA), white, U.glass(U.SKY), U.glow(U.SUN))
	U.sign_board(kit, Vector3(-5.8, GROUND, 6.0), 0.5, 2.8, 0.7, U.matte(U.NAVY), U.metal(U.GOLD), U.glow(U.SUN), U.metal(U.WARM))
	U.star(kit, Vector3(-5.8 + sin(0.5) * 0.1, GROUND + 1.07, 6.1), 0.36, 0.16, 0.08, U.glow(U.SUN), 0.5)
	# A little fountain in the pond at the back.
	var fp: Vector3 = Vector3(0.0, GROUND + 0.1, -6.75)
	U.tube(kit, fp, fp + Vector3(0.0, 0.7, 0.0), 0.35, 0.25, U.gloss("#D8D0F5"), 8, true)
	U.ball(kit, fp + Vector3(0.0, 0.95, 0.0), 0.28, U.glow(U.SKY), 7, 5)


# The tower: a fat white column with painted panels, gold collars and lamp lines.
static func _tower(kit: MeshKit) -> void:
	var white: Color = U.gloss(U.WHITE)
	var mint: Color = U.gloss(U.MINT)
	var gold: Color = U.metal(U.GOLD)
	var base: float = GROUND + 0.35
	var r0: float = 1.7
	var r1: float = 1.15
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, base, 0.0)), PackedVector2Array([Vector2(r0, 0.0), Vector2(r0 - 0.1, 1.5), Vector2(r1, TOP_Y - base)]), 16, white, false, 0.0, PackedColorArray([white, U.tone(white, -0.06)]))
	var span: float = TOP_Y - base
	var panel_cols: Array[Color] = [mint, U.gloss(U.SUN), U.gloss(U.PINK), U.gloss(U.MAGENTA)]
	for lvl: int in 3:
		var y: float = base + 2.3 + float(lvl) * 3.8
		var t: float = (y - base) / span
		var rr: float = lerpf(r0 - 0.1, r1, t)
		for k: int in 8:
			var a: float = TAU * float(k) / 8.0 + float(lvl) * PI / 8.0
			var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
			var yaw: Basis = ContentUtil.yaw_forward(dir)
			var c: Vector3 = dir * (rr - 0.02) + Vector3(0.0, y, 0.0)
			kit.box(Transform3D(yaw, c), Vector3(0.42, 1.2, 0.05), gold, 0.0)
			kit.box(Transform3D(yaw, c + dir * 0.03), Vector3(0.34, 1.12, 0.05), panel_cols[(k + lvl) % 4], 0.0)
			U.star(kit, c + dir * 0.08, 0.26, 0.12, 0.05, U.glow(U.SUN) if k % 2 == 0 else U.glow(U.WHITE), -a + PI * 0.5)
	for yy: float in [3.2, 7.0, 10.8, 13.4]:
		var rc: float = lerpf(r0 - 0.1, r1, (yy - base) / span)
		U.tube(kit, Vector3(0.0, yy, 0.0), Vector3(0.0, yy + 0.35, 0.0), rc + 0.18, rc + 0.15, gold, 16, true)
	# Lamp lines up the tower between the panel columns.
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.PINK)]
	for side: int in 8:
		var sa: float = TAU * (float(side) + 0.5) / 8.0
		for k2: int in 10:
			var ya: float = base + 1.0 + float(k2) * 1.2
			var rr2: float = lerpf(r0 - 0.1, r1, (ya - base) / span) + 0.04
			U.bulb(kit, Vector3(cos(sa) * rr2, ya, sin(sa) * rr2), 0.08, cols[k2 % 2])
