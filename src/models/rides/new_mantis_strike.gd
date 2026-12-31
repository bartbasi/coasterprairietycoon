# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Mantis Strike: a green praying mantis, 20 m tall. Two spiked raptor arms,
## each with a round car of 12 riders in its pincers, lift, bend and throw
## the cars while the cars turn. The head looks about, the antennae twitch,
## the wings buzz and the eyes glow at night. 6 by 5 tiles.
## Palette: lime and leaf green, amber, orange, white, a little pink.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const G: GDScript = preload("res://src/models/rides/new_util_g.gd")

const SHOULDER: Vector3 = Vector3(4.7, 11.7, 1.4)
const UPPER: float = 4.0
const FORE: float = 3.2
const POD_DROP: float = 2.1


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var lime: Color = U.gloss(G.LIME)
	var leaf: Color = U.gloss(G.LEAF)
	var deep: Color = U.gloss(G.DEEP)
	var orange: Color = U.gloss(U.ORANGE)
	var white: Color = U.gloss(U.WHITE)
	var navy: Color = U.gloss(U.NAVY)
	var sun: Color = U.gloss(U.SUN)
	var pink: Color = U.gloss(U.PINK)
	var steel: Color = U.metal(U.WARM)
	var gold: Color = U.metal(U.GOLD)
	var eye: Color = U.glow(U.ORANGE)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.MINT)
	var pal: Dictionary = {"a": deep, "b": leaf, "c": lime, "bulb": bulb_a, "gold": bulb_b}
	var deck: float = _bed(kit, pal)
	# --- Leaves, mushrooms and flowers on the deck -----------------------------
	var leaf_out: PackedVector2Array = PackedVector2Array([Vector2(-3.2, 0.0), Vector2(-2.2, 1.1), Vector2(-0.6, 1.5), Vector2(1.4, 1.2), Vector2(3.4, 0.0), Vector2(1.4, -1.2), Vector2(-0.6, -1.5), Vector2(-2.2, -1.1)])
	var leaves: Array[Vector4] = [Vector4(-8.2, 6.6, 0.4, 0.0), Vector4(8.4, 6.2, PI - 0.5, 1.0), Vector4(-8.0, -5.8, -0.5, 0.0), Vector4(8.2, -5.8, 2.6, 1.0), Vector4(0.0, 6.8, 0.0, 0.0)]
	for i: int in leaves.size():
		var lf: Vector4 = leaves[i]
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, lf.z).scaled(Vector3(0.85, 1.0, 0.85)), Vector3(lf.x, deck + 0.03 + 0.02 * float(i), lf.y))
		var col: Color = leaf if i % 2 == 0 else lime
		kit.extrude(leaf_out, 0.0, 0.14, col, xf)
		kit.box(xf * Transform3D(Basis.IDENTITY, Vector3(0.2, 0.17, 0.0)), Vector3(3.0, 0.03, 0.06), deep, 0.0)
		for k: int in 3:
			var vx: float = -1.4 + float(k) * 1.4
			kit.box(xf * Transform3D(Basis(Vector3.UP, 0.7), Vector3(vx, 0.17, 0.5)), Vector3(0.7, 0.03, 0.04), deep, 0.0)
			kit.box(xf * Transform3D(Basis(Vector3.UP, -0.7), Vector3(vx, 0.17, -0.5)), Vector3(0.7, 0.03, 0.04), deep, 0.0)
		# A dew drop on each leaf.
		U.ball(kit, xf * Vector3(1.6, 0.25, 0.3), 0.16, U.glass(U.SKY), 6, 4)
	for m: Vector3 in [Vector3(-10.4, 0.0, 1.0), Vector3(10.2, 0.0, 0.8), Vector3(6.4, 0.0, 8.4), Vector3(-6.6, 0.0, -8.4)]:
		kit.cylinder(Vector3(m.x, deck, m.z), Vector3(m.x, deck + 0.9, m.z), 0.22, 0.18, 6, white, false, true)
		U.dome(kit, Vector3(m.x, deck + 0.8, m.z), 0.85, U.gloss(U.RED) if m.x > 0.0 else orange, 10, 4, 0.7)
		for d: int in 4:
			var da: float = float(d) * 1.57 + 0.4
			U.ball(kit, Vector3(m.x + cos(da) * 0.45, deck + 1.2, m.z + sin(da) * 0.45), 0.1, white, 5, 3)
	for f: Vector3 in [Vector3(-10.8, 0.0, 5.0), Vector3(10.8, 0.0, 4.6), Vector3(-3.0, 0.0, 9.0), Vector3(3.0, 0.0, -9.2), Vector3(10.8, 0.0, -3.0)]:
		U.tube(kit, Vector3(f.x, deck, f.z), Vector3(f.x, deck + 1.3, f.z), 0.04, 0.04, leaf, 4, false)
		for p: int in 6:
			var pa: float = TAU * float(p) / 6.0
			U.ball(kit, Vector3(f.x + cos(pa) * 0.3, deck + 1.35, f.z + sin(pa) * 0.3), 0.16, pink if int(f.x) % 2 == 0 else white, 6, 3)
		U.ball(kit, Vector3(f.x, deck + 1.38, f.z), 0.14, sun, 6, 3)
	# --- The body ------------------------------------------------------------------
	# Four walking legs, hip to knee to foot, thick and green.
	var hips: Array[Vector3] = [Vector3(1.0, 7.2, -2.4), Vector3(1.0, 6.6, -4.2)]
	for sx: float in [-1.0, 1.0]:
		for h: int in 2:
			var hip: Vector3 = Vector3(hips[h].x * sx, hips[h].y, hips[h].z)
			var knee: Vector3 = Vector3(sx * (4.0 + float(h)), 9.2 - 0.5 * float(h), hips[h].z - 0.7)
			var foot: Vector3 = Vector3(sx * (6.0 + 0.8 * float(h)), deck + 0.15, hips[h].z - 1.2)
			U.tube(kit, hip, knee, 0.5, 0.4, lime, 8, true)
			U.ball(kit, knee, 0.5, leaf, 8, 5)
			U.tube(kit, knee, foot, 0.36, 0.14, lime, 8, true)
			U.ball(kit, foot + Vector3(0.0, 0.1, 0.0), 0.24, deep, 6, 4)
			G.spike(kit, knee + Vector3(0.0, 0.1, 0.0), (foot - knee).normalized() + Vector3(0.0, 0.5, 0.2), 0.7, 0.1, white, 4)
	# The thorax rises from the haunch to the neck, a belly stripe down the front.
	var t0: Vector3 = Vector3(0.0, 5.6, -3.0)
	var t1: Vector3 = Vector3(0.0, 11.6, 0.2)
	var seg: int = 6
	for i2: int in seg:
		var a: float = float(i2) / float(seg)
		var b: float = float(i2 + 1) / float(seg)
		var pa2: Vector3 = t0.lerp(t1, a)
		var pb: Vector3 = t0.lerp(t1, b)
		var ra: float = lerpf(1.9, 1.15, a)
		var rb: float = lerpf(1.9, 1.15, b)
		U.tube(kit, pa2, pb, ra, rb, lime if i2 % 2 == 0 else leaf, 10, false)
		kit.sphere(pb, rb * 1.01, lime if i2 % 2 == 0 else leaf, 10, 5, true)
	# Shoulder bars to the arms, and the long collar (pronotum) in front.
	for sx2: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sx2 * 0.9, SHOULDER.y - 0.2, 0.6), Vector3(sx2 * SHOULDER.x, SHOULDER.y, SHOULDER.z), 0.75, 0.7, lime, 10, true)
		U.ball(kit, Vector3(sx2 * SHOULDER.x, SHOULDER.y, SHOULDER.z), 0.95, leaf, 10, 6)
		U.ball(kit, Vector3(sx2 * SHOULDER.x, SHOULDER.y, SHOULDER.z + 0.5), 0.35, gold, 6, 4)
	U.tube(kit, Vector3(0.0, 10.9, 0.5), Vector3(0.0, 12.3, 1.2), 0.85, 0.6, deep, 10, true)
	# Pale belly plates down the front of the thorax.
	for i3: int in 5:
		var py: float = 6.4 + float(i3) * 1.0
		var pz: float = lerpf(-3.0, 0.2, (py - 5.6) / 6.0) + lerpf(1.7, 1.0, (py - 5.6) / 6.0)
		kit.box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0.0, py, pz - 0.15)), Vector3(0.7 - 0.07 * float(i3), 0.2, 0.06), U.gloss(U.WARM), 0.0)
	# Gate bits: booth, sign, landings and steps for the two cars.
	U.booth(kit, Vector3(0.0, deck, 8.2), 0.0, white, orange, sun, U.glass(U.SKY), bulb_a)
	U.sign_board(kit, Vector3(-7.4, deck, 8.0), 0.0, 4.0, 0.8, navy, gold, bulb_a, steel)
	for sx3: float in [-1.0, 1.0]:
		kit.block(Vector3(sx3 * SHOULDER.x - 1.2, deck, 6.2), Vector3(sx3 * SHOULDER.x + 1.2, 2.3, 8.0), white, 0.08, 1)
		kit.block(Vector3(sx3 * SHOULDER.x - 1.25, 2.3, 6.1), Vector3(sx3 * SHOULDER.x + 1.25, 2.45, 8.1), orange, 0.03, 1)
		U.stairs(kit, Vector3(sx3 * SHOULDER.x, deck, 9.9), 0.0, 1.8, 8, 0.23, 0.22, leaf, white)
		U.railing(kit, Vector3(sx3 * SHOULDER.x - 1.25, 2.45, 6.1), Vector3(sx3 * SHOULDER.x - 1.25, 2.45, 8.1), 0.9, white, lime, 1.0)
		U.railing(kit, Vector3(sx3 * SHOULDER.x + 1.25, 2.45, 6.1), Vector3(sx3 * SHOULDER.x + 1.25, 2.45, 8.1), 0.9, white, lime, 1.0)
	kit.paint_color(0, lime)
	kit.paint_color(1, leaf)
	kit.paint_color(2, white)
	kit.paint_color(3, deep)
	result.lights = [Vector3(0.0, 13.5, 3.0), Vector3(-4.0, 3.0, 8.0), Vector3(4.0, 3.0, 8.0), Vector3(0.0, 8.0, 1.0)]
	# --- Moving parts -----------------------------------------------------------
	# 0: the abdomen, breathing.
	var abd: MeshKit = MeshKit.new()
	for i4: int in 6:
		var f4: float = float(i4)
		var pos: Vector3 = Vector3(0.0, -0.1 * f4 + 0.15 * sin(f4 * 0.5), -1.35 * f4 - 1.2)
		var rr: float = 1.95 - 0.19 * f4
		abd.sphere(pos, rr, lime if i4 % 2 == 0 else leaf, 10, 6, true, Vector3(1.0, 0.9, 1.35))
		U.torus(abd, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), pos + Vector3(0.0, 0.0, 0.5)), rr * 0.93, 0.1, U.glow(U.SUN), 12, 4)
	for sx4: float in [-1.0, 1.0]:
		U.tube(abd, Vector3(sx4 * 0.25, -0.5, -8.6), Vector3(sx4 * 0.55, -0.7, -9.6), 0.2, 0.04, deep, 5, false)
	abd.paint_color(0, lime)
	ContentUtil.add_part(result, abd, Transform3D(Basis.IDENTITY, Vector3(0.0, 6.5, -2.4)), -1, "swing", Vector3.RIGHT, 0.3, 0.05, 0.0)
	# 1: the head, looking about; 2: its antennae.
	var head: MeshKit = MeshKit.new()
	head.sphere(Vector3(0.0, 0.7, 0.4), 1.2, lime, 12, 7, true, Vector3(1.25, 0.95, 1.0))
	head.sphere(Vector3(0.0, -0.45, 0.85), 0.8, leaf, 10, 5, true, Vector3(1.0, 0.7, 0.9))
	for sx5: float in [-1.0, 1.0]:
		U.ball(head, Vector3(sx5 * 1.35, 1.0, 0.65), 0.82, eye, 12, 7, Vector3(0.9, 1.1, 1.0))
		U.ball(head, Vector3(sx5 * 1.4, 1.0, 1.35), 0.3, navy, 8, 5)
		U.ball(head, Vector3(sx5 * 1.1, 1.35, 1.45), 0.1, white, 5, 3)
		U.tube(head, Vector3(sx5 * 0.28, -0.8, 1.55), Vector3(sx5 * 0.55, -1.55, 1.65), 0.2, 0.04, white, 5, false)
		U.ball(head, Vector3(sx5 * 0.18, 1.7, 1.2), 0.12, eye, 6, 3)
	for k5: int in 3:
		U.ball(head, Vector3((float(k5) - 1.0) * 0.28, 1.5, 1.2), 0.1, eye, 5, 3)
	head.transform_from(0, Transform3D(Basis.from_scale(Vector3.ONE * 1.3), Vector3.ZERO))
	var head_i: int = ContentUtil.add_part(result, head, Transform3D(Basis.IDENTITY, Vector3(0.0, 12.4, 1.2)), -1, "swing", Vector3.UP, 0.09, 0.4, 0.0)
	var ant: MeshKit = MeshKit.new()
	for sx6: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = [Vector3(sx6 * 0.2, 0.0, 0.0), Vector3(sx6 * 0.8, 1.6, 0.5), Vector3(sx6 * 1.9, 3.0, 0.2), Vector3(sx6 * 2.9, 4.0, -0.5)]
		for j: int in pts.size() - 1:
			U.tube(ant, pts[j], pts[j + 1], 0.14 - 0.03 * float(j), 0.12 - 0.03 * float(j), deep, 6, false)
		U.ball(ant, pts[3], 0.28, eye, 7, 4)
	ContentUtil.add_part(result, ant, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.3, 1.2)), head_i, "swing", Vector3.BACK, 0.7, 0.18, 0.0)
	# 3, 4: the wings, swept back along the thorax, flapping in a buzz.
	var wing_out: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.6, 0.5), Vector2(3.6, 0.2), Vector2(4.6, -1.4), Vector2(4.2, -4.6), Vector2(2.4, -6.4), Vector2(0.6, -5.2), Vector2(0.0, -2.4)])
	for sx7: float in [-1.0, 1.0]:
		var wing: MeshKit = MeshKit.new()
		var mirrored: PackedVector2Array = PackedVector2Array()
		for p2: Vector2 in wing_out:
			mirrored.append(Vector2(p2.x * sx7, p2.y))
		var wing_col: Color = U.gloss(U.MINT)
		wing.extrude(mirrored, 0.0, 0.07, wing_col, Transform3D.IDENTITY)
		for v: Vector2 in [Vector2(3.8, -1.0), Vector2(3.6, -3.2), Vector2(2.0, -4.8), Vector2(1.0, -2.0)]:
			U.tube(wing, Vector3(0.0, 0.1, 0.0), Vector3(v.x * sx7, 0.1, v.y), 0.05, 0.03, lime, 4, false)
		wing.box(Transform3D(Basis.IDENTITY, Vector3(sx7 * 4.2, 0.08, -3.0)), Vector3(0.12, 0.05, 1.3), eye, 0.0)
		ContentUtil.add_part(result, wing, Transform3D(Basis(Vector3.BACK, sx7 * 0.38) * Basis(Vector3.RIGHT, 0.12), Vector3(sx7 * 0.8, 11.1, -1.2)), -1, "swing", Vector3.BACK, 5.5, 0.16, 0.0 if sx7 < 0.0 else 0.5)
	# 5 to 10: the arms. Upper arm hangs from the shoulder, forearm from its
	# elbow, and the car from the forearm's end.
	for sx8: float in [-1.0, 1.0]:
		var up: MeshKit = MeshKit.new()
		U.tube(up, Vector3.ZERO, Vector3(0.0, -UPPER, 0.0), 0.9, 0.75, lime, 10, true)
		for k6: int in 5:
			var sy: float = -0.9 - float(k6) * 0.75
			G.spike(up, Vector3(0.0, sy, 0.55), Vector3(0.0, -0.35, 1.0).normalized(), 0.8, 0.14, U.glow(U.MINT) if k6 % 2 == 0 else white, 4)
		U.ball(up, Vector3(0.0, -UPPER, 0.0), 0.75, leaf, 10, 6)
		up.paint_color(0, lime)
		var up_i: int = ContentUtil.add_part(result, up, Transform3D(Basis.IDENTITY, SHOULDER * Vector3(sx8, 1.0, 1.0)), -1, "tilt", Vector3.RIGHT, 0.28, -1.25, 0.0 if sx8 < 0.0 else 0.3)
		var fore: MeshKit = MeshKit.new()
		U.tube(fore, Vector3.ZERO, Vector3(0.0, -FORE, 0.0), 0.75, 0.55, lime, 10, true)
		for k7: int in 4:
			var sy2: float = -0.7 - float(k7) * 0.6
			G.spike(fore, Vector3(0.0, sy2, 0.4), Vector3(0.0, -0.5, 1.0).normalized(), 0.7, 0.13, U.glow(U.SUN), 4)
		# The pincers: two curved hooks round the post of the car.
		for sz: float in [-1.0, 1.0]:
			U.tube(fore, Vector3(0.0, -FORE, 0.0), Vector3(sz * 0.45, -FORE - 0.35, 0.0), 0.2, 0.15, leaf, 6, false)
			U.tube(fore, Vector3(sz * 0.45, -FORE - 0.35, 0.0), Vector3(sz * 0.3, -FORE - 0.9, 0.0), 0.15, 0.05, white, 5, false)
		fore.paint_color(0, lime)
		var fore_i: int = ContentUtil.add_part(result, fore, Transform3D(Basis.IDENTITY, Vector3(0.0, -UPPER, 0.0)), up_i, "swing", Vector3.RIGHT, 0.11, 0.6, 0.0 if sx8 < 0.0 else 0.35)
		var pod: MeshKit = MeshKit.new()
		U.tube(pod, Vector3(0.0, 0.1, 0.0), Vector3(0.0, -POD_DROP, 0.0), 0.28, 0.28, steel, 8, true)
		U.ball(pod, Vector3(0.0, 0.0, 0.0), 0.4, gold, 8, 5)
		pod.lathe(Transform3D.IDENTITY, PackedVector2Array([Vector2(0.0, -POD_DROP - 0.4), Vector2(1.6, -POD_DROP - 0.3), Vector2(2.6, -POD_DROP + 0.0), Vector2(2.7, -POD_DROP + 0.35), Vector2(0.0, -POD_DROP + 0.4)]), 16, orange, true)
		U.sectors(pod, -POD_DROP + 0.41, 0.5, 2.5, sun, white, 16)
		U.torus(pod, Transform3D(Basis.IDENTITY, Vector3(0.0, -POD_DROP + 0.35, 0.0)), 2.7, 0.1, gold, 16, 5)
		U.bulb_circle(pod, Transform3D(Basis.IDENTITY, Vector3(0.0, -POD_DROP - 0.1, 0.0)), 2.7, 16, 0.09, [bulb_a, bulb_b] as Array[Color])
		var pod_seats: Array[Transform3D] = []
		for i5: int in 12:
			var a5: float = TAU * float(i5) / 12.0
			var out: Vector3 = Vector3(cos(a5), 0.0, sin(a5))
			var yaw: Basis = ContentUtil.yaw_forward(out)
			var at: Vector3 = out * 1.75 + Vector3(0.0, -POD_DROP + 0.62, 0.0)
			U.seat(pod, Transform3D(yaw, at), orange if i5 % 2 == 0 else white, steel, 0.5, true)
			pod_seats.append(Transform3D(yaw, at))
		# Feelers on the rim of the car, so it looks like a leaf pod.
		for i6: int in 6:
			var a6: float = TAU * (float(i6) + 0.5) / 6.0
			var o6: Vector3 = Vector3(cos(a6), 0.0, sin(a6))
			G.spike(pod, o6 * 2.6 + Vector3(0.0, -POD_DROP + 0.3, 0.0), (o6 + Vector3(0.0, 0.6, 0.0)).normalized(), 0.55, 0.1, lime, 4)
		pod.paint_color(1, orange)
		var pod_i: int = ContentUtil.add_part(result, pod, Transform3D(Basis.IDENTITY, Vector3(0.0, -FORE - 0.5, 0.0)), fore_i, "spin", Vector3.UP, 1.5 * sx8, 0.0, 0.0)
		for s: Transform3D in pod_seats:
			ContentUtil.add_seat(result, pod_i, s)
	return ContentUtil.finish(result, kit)


## A garden bed: dark earth with a mossy lawn top, a plank path to the
## middle, pebbles along the edge. Returns the deck height.
static func _bed(kit: MeshKit, pal: Dictionary) -> float:
	var deck: float = 0.55
	var earth: Color = U.matte("#7A4E3A")
	var moss: Color = U.matte("#4FA84A")
	var moss_light: Color = U.matte("#8ED13F")
	kit.block(Vector3(-11.7, 0.0, -9.7), Vector3(11.7, 0.35, 9.7), earth, 0.1, 1)
	kit.block(Vector3(-11.3, 0.3, -9.3), Vector3(11.3, deck, 9.3), moss, 0.12, 1)
	for p: Vector3 in [Vector3(-5.0, 0.0, 2.0), Vector3(6.0, 0.0, -3.0), Vector3(-7.5, 0.0, -2.5), Vector3(3.5, 0.0, 5.0)]:
		U.ball(kit, Vector3(p.x, deck, p.z), 1.7, moss_light, 9, 4, Vector3(1.0, 0.18, 0.8))
	for i: int in 9:
		var z: float = 9.0 - float(i) * 1.05
		kit.block(Vector3(-1.1, deck, z - 0.45), Vector3(1.1, deck + 0.1, z + 0.45), U.gloss("#C48A55") if i % 2 == 0 else U.gloss("#A8693A"), 0.03, 1)
	var bulbs: Array[Color] = [pal["bulb"], pal["gold"]]
	for i2: int in 26:
		var t: float = float(i2) / 25.0
		var x: float = lerpf(-11.2, 11.2, t)
		U.ball(kit, Vector3(x, deck + 0.1, 9.45), 0.2, U.matte("#E9DCCB") if i2 % 3 != 0 else bulbs[0], 6, 3)
		U.ball(kit, Vector3(x, deck + 0.1, -9.45), 0.2, U.matte("#E9DCCB") if i2 % 3 != 0 else bulbs[1], 6, 3)
	for i3: int in 20:
		var zz: float = lerpf(-9.2, 9.2, float(i3) / 19.0)
		U.ball(kit, Vector3(11.45, deck + 0.1, zz), 0.2, U.matte("#E9DCCB") if i3 % 3 != 0 else bulbs[0], 6, 3)
		U.ball(kit, Vector3(-11.45, deck + 0.1, zz), 0.2, U.matte("#E9DCCB") if i3 % 3 != 0 else bulbs[1], 6, 3)
	return deck
