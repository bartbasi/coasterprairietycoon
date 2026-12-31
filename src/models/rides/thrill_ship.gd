# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The two ship rides. The swinging ship is a carved galleon with a sea serpent
## figurehead and sails (royal blue, coral, sky). The looping ship is a longship
## with a dragon at each end and a row of round shields (coral, teal, yellow).
## The boat hangs from an axle between two A frames and swings along its length.
## Seats sit in two rows facing each other. The order is port, starboard, along
## the boat, as the old model had it.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const S: GDScript = preload("res://src/models/rides/thrill_scene.gd")


static func galleon() -> ModelResult:
	return _make({"viking": false, "L": 5.4, "B": 2.75, "D": 1.5, "S": 1.5, "per_side": 16, "axle": 11.0, "arm": 7.8, "swing": 0.95, "speed": 0.18, "hx": 6.9, "hz": 5.4})


static func longship() -> ModelResult:
	return _make({"viking": true, "L": 3.9, "B": 2.5, "D": 1.2, "S": 2.5, "per_side": 10, "axle": 13.0, "arm": 8.2, "swing": 2.4, "speed": 0.22, "hx": 8.0, "hz": 5.4})


static func _make(cfg: Dictionary) -> ModelResult:
	var viking: bool = bool(cfg["viking"])
	var l: float = float(cfg["L"])
	var axle: float = float(cfg["axle"])
	var arm: float = float(cfg["arm"])
	var per_side: int = int(cfg["per_side"])
	var hx: float = float(cfg["hx"])
	var hz: float = float(cfg["hz"])
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var steel: Color = U.metal(U.WARM)
	var main: Color = U.gloss(U.CORAL) if viking else U.gloss(U.ROYAL)
	var second: Color = U.gloss(U.TEAL) if viking else U.gloss(U.CORAL)
	var third: Color = U.gloss(U.SUN) if viking else U.gloss(U.SKY)
	var bulb_a: Color = U.glow(U.SUN)
	var bulb_b: Color = U.glow(U.WARM) if viking else U.glow(U.PINK)
	var pal: Dictionary = {"a": main, "b": U.tone(main, 0.5) if viking else third, "c": second, "bulb": bulb_a, "gold": bulb_b}
	var deck: float = _base(kit, hx, hz, pal, white, gold, steel, second, third, main, viking)
	_frame(kit, deck, l, axle, main, second, white, gold, steel, bulb_a, bulb_b, viking)
	var scene_parts: Array[Dictionary] = []
	if viking:
		_sky_scene(kit, hx, hz, scene_parts)
	else:
		_sea_scene(kit, hx, hz, scene_parts)
	# The boat, built with its deck at y = 0 and hung arm below the axle.
	var boat: MeshKit = MeshKit.new()
	_hull(boat, l, float(cfg["B"]), float(cfg["D"]), float(cfg["S"]), main, second, third, white, gold, viking)
	var flags: Array[Dictionary] = []
	if viking:
		_viking_dressing(boat, l, main, second, third, white, gold, steel, bulb_a, flags)
	else:
		_galleon_dressing(boat, l, main, second, third, white, gold, steel, bulb_a, bulb_b, flags)
	_glow_hull(boat, l, float(cfg["B"]), float(cfg["S"]), viking)
	var props: Array[Vector3] = []
	if viking:
		_props(boat, l, props)
	# Hangers from the axle to the boat.
	for z: float in [-3.1, 3.1]:
		U.tube(boat, Vector3(0.0, 0.3, z), Vector3(0.0, arm, z), 0.11, 0.11, steel, 8, true)
		U.tube(boat, Vector3(0.0, 0.1, z * 0.82), Vector3(0.0, 0.3, z), 0.09, 0.09, gold, 6, true)
		U.ball(boat, Vector3(0.0, arm, z), 0.2, gold, 10, 7)
	U.tube(boat, Vector3(0.0, 0.3, -3.1), Vector3(0.0, 0.3, 3.1), 0.06, 0.06, steel, 6, true)
	if viking:
		# The ship is longer than its row of seats: a pointed bow and stern.
		boat.transform_from(0, Transform3D(Basis.from_scale(Vector3(1.22, 1.0, 1.0)), Vector3.ZERO))
	# Seats.
	var seat_xf: Array[Transform3D] = []
	var span: float = 2.0 * (l - 1.2)
	var seat_z: float = 1.45
	var seat_y: float = 0.95
	for k: int in per_side:
		var x: float = -l + 1.2 + float(k) * span / float(maxi(per_side - 1, 1))
		for side: int in 2:
			var zz: float = -seat_z if side == 0 else seat_z
			var xf: Transform3D = Transform3D(Basis(Vector3.UP, PI if side == 0 else 0.0), Vector3(x, seat_y, zz))
			var sc: Color = second if (k + side) % 2 == 0 else third
			U.seat(boat, xf, sc, gold, 0.5, true)
			# A low block under the seat, so a raised seat does not float.
			boat.block(Vector3(x - 0.27, 0.02, zz - 0.22), Vector3(x + 0.27, seat_y - 0.14, zz + 0.22), sc, 0.0)
			seat_xf.append(xf)
	boat.transform_from(0, Transform3D(Basis.IDENTITY, Vector3(0.0, -arm, 0.0)))
	var boat_i: int = ContentUtil.add_part(result, boat, Transform3D(Basis.IDENTITY, Vector3(0.0, axle, 0.0)), -1, "swing", Vector3(0.0, 0.0, 1.0), float(cfg["speed"]), float(cfg["swing"]), 0.0)
	for xf2: Transform3D in seat_xf:
		ContentUtil.add_seat(result, boat_i, Transform3D(xf2.basis, xf2.origin + Vector3(0.0, -arm, 0.0)))
	# Flags and propellers: parts of their own that stir while the ride waits.
	for f: Dictionary in flags:
		var fk: MeshKit = MeshKit.new()
		var fc: Color = f["col"]
		var fc2: Color = f["col2"]
		U.pennant(fk, Vector3.ZERO, f["dir"], float(f["size"]), fc)
		U.pennant(fk, Vector3(0.0, -float(f["size"]) * 0.34, 0.0), f["dir"], float(f["size"]) * 0.8, fc2)
		var pv: Vector3 = f["at"]
		var fi: int = ContentUtil.add_part(result, fk, Transform3D(Basis.IDENTITY, pv + Vector3(0.0, -arm, 0.0)), boat_i, "swing", Vector3.UP, 0.5, 0.35, float(f["phase"]))
		ContentUtil.set_idle(result, fi, 0.8)
	for pp: Vector3 in props:
		var pk: MeshKit = MeshKit.new()
		S.propeller(pk, 1.45, U.gloss(U.WHITE), U.glow(U.SKY), U.metal(U.GOLD))
		var pi: int = ContentUtil.add_part(result, pk, Transform3D(Basis.IDENTITY, pp + Vector3(0.0, -arm, 0.0)), boat_i, "spin", Vector3(0.0, 0.0, 1.0), 5.0 * signf(pp.x + 0.001), 0.0, 0.0)
		ContentUtil.set_idle(result, pi, 1.0)
	for sp: Dictionary in scene_parts:
		var sk: MeshKit = sp["kit"]
		var si: int = ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, sp["at"]), -1, str(sp["kind"]), sp["axis"], float(sp["speed"]), float(sp["amp"]), float(sp["phase"]))
		ContentUtil.set_idle(result, si, float(sp["idle"]))
	result.lights = [Vector3(0.0, axle + 0.8, -4.6), Vector3(0.0, axle + 0.8, 4.6), Vector3(-hx + 1.5, 3.0, hz - 0.8), Vector3(hx - 1.5, 3.0, hz - 0.8), Vector3(0.0, 2.2, 0.0), Vector3(-hx + 1.5, 3.0, -hz + 0.8)]
	if not viking:
		result.lights.append(Vector3(12.2, 9.5, -4.2))
	return ContentUtil.finish(result, kit)


# ------------------------------------------------------------------ base

static func _base(kit: MeshKit, hx: float, hz: float, pal: Dictionary, white: Color, gold: Color, steel: Color, second: Color, third: Color, main: Color, viking: bool) -> float:
	var deck: float = _cloud_deck(kit, hx, hz, pal) if viking else _dock(kit, hx, hz, pal)
	# Stairs at the front, a booth at the front right, lamp poles at the corners.
	U.stairs(kit, Vector3(0.0, 0.0, hz + 0.45), 0.0, 2.2, int(ceil(deck / 0.21)), 0.21, 0.5, tone_up(main), white)
	U.booth(kit, Vector3(hx - 1.6, deck, hz - 1.5), 0.0, main, second, white, U.glass(U.SKY), pal["bulb"])
	var tops: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var base: Vector3 = Vector3(sx * (hx - 0.6), deck, sz * (hz - 0.6))
			var top: Vector3 = base + Vector3(0.0, 3.6, 0.0)
			U.tube(kit, base, top, 0.08, 0.06, white, 8, true)
			U.ball(kit, top + Vector3(0.0, 0.15, 0.0), 0.22, pal["bulb"], 10, 7)
			tops.append(top)
	var flags: Array[Color] = [main, white, second, third, U.matte(U.SUN)]
	# tops order: (-,-), (-,+), (+,-), (+,+)
	U.bunting(kit, tops[1], tops[3], 0.8, 14, 0.6, flags, white)
	U.bunting(kit, tops[0], tops[2], 0.8, 14, 0.6, flags, white)
	U.bunting(kit, tops[0], tops[1], 0.6, 6, 0.55, flags, white)
	U.bunting(kit, tops[2], tops[3], 0.6, 6, 0.55, flags, white)
	# A lit sign at the front left.
	U.sign_board(kit, Vector3(-hx + 2.4, deck, hz - 1.0), 0.0, 3.4, 0.8, U.matte(U.NAVY), gold, pal["bulb"], steel)
	if viking:
		U.ball(kit, Vector3(-hx + 2.4, deck + 1.45, hz - 0.88), 0.28, U.glow(U.ORANGE), 8, 5)
		U.star(kit, Vector3(-hx + 1.5, deck + 1.45, hz - 0.9), 0.3, 0.14, 0.06, U.glow(U.SUN))
		U.star(kit, Vector3(-hx + 3.3, deck + 1.45, hz - 0.9), 0.3, 0.14, 0.06, U.glow(U.SUN))
	else:
		U.star(kit, Vector3(-hx + 2.4, deck + 1.45, hz - 0.9), 0.4, 0.18, 0.06, U.glow(U.SUN))
		U.ball(kit, Vector3(-hx + 1.4, deck + 1.45, hz - 0.88), 0.2, U.glow(U.PINK), 8, 5)
		U.ball(kit, Vector3(-hx + 3.4, deck + 1.45, hz - 0.88), 0.2, U.glow(U.PINK), 8, 5)
	return deck


static func tone_up(c: Color) -> Color:
	return U.tone(c, 0.15)


# ------------------------------------------------------------------ frame

static func _frame(kit: MeshKit, deck: float, l: float, axle: float, main: Color, second: Color, white: Color, gold: Color, steel: Color, bulb_a: Color, bulb_b: Color, viking: bool) -> void:
	var leg_x: float = l + (0.4 if viking else -0.4) + (1.0 if viking else 0.0)
	for z: float in [-3.8, 3.8]:
		for x: float in [-leg_x, leg_x]:
			var foot: Vector3 = Vector3(x, deck, z)
			var top: Vector3 = Vector3(0.0, axle, z)
			U.tube(kit, foot, top, 0.34, 0.24, main, 8, true)
			# White sleeves and glowing bulbs up the leg.
			for t: float in [0.18, 0.5]:
				var p: Vector3 = foot.lerp(top, t)
				var p2: Vector3 = foot.lerp(top, t + 0.06)
				U.tube(kit, p, p2, 0.37 - 0.12 * t, 0.36 - 0.12 * (t + 0.06), white, 8, true)
			var cols: Array[Color] = [bulb_a, bulb_b]
			var inner_dir: Vector3 = Vector3(0.0, 0.0, -signf(z))
			for k: int in 6:
				var tt: float = 0.1 + 0.8 * float(k) / 5.0
				U.bulb(kit, foot.lerp(top, tt) + inner_dir * 0.3, 0.1, cols[k % 2])
			U.ball(kit, foot + Vector3(0.0, 0.1, 0.0), 0.46, white, 10, 6, Vector3(1.0, 0.45, 1.0))
		U.tube(kit, Vector3(-leg_x * 0.6, deck + 3.0, z), Vector3(leg_x * 0.6, deck + 3.0, z), 0.12, 0.12, steel, 8, true)
		# Bearing housing and a gold crown.
		kit.block(Vector3(-0.7, axle - 0.55, z - 0.45), Vector3(0.7, axle + 0.45, z + 0.45), second, 0.12, 1)
		U.dome(kit, Vector3(0.0, axle + 0.45, z), 0.55, gold, 12, 5)
		U.ball(kit, Vector3(0.0, axle + 1.1, z), 0.18, U.glow(U.SUN), 8, 5)
		U.flag_pole(kit, Vector3(0.0, axle + 0.9, z), 1.6, steel, second, U.matte(U.SUN), Vector3(0.0, 0.0, signf(z)) * 0.0 + Vector3(1.0, 0.0, 0.0), 1.4)
	U.tube(kit, Vector3(0.0, axle, -4.7), Vector3(0.0, axle, 4.7), 0.28, 0.28, steel, 10, true)
	U.ball(kit, Vector3(0.0, axle, -4.8), 0.34, gold, 10, 7)
	U.ball(kit, Vector3(0.0, axle, 4.8), 0.34, gold, 10, 7)


# ------------------------------------------------------------------ hull

static func _hull(boat: MeshKit, l: float, b: float, d: float, s_end: float, main: Color, second: Color, third: Color, white: Color, gold: Color, viking: bool) -> void:
	var stations: int = 15
	var rings: Array[PackedVector3Array] = []
	var inner_port: Array[PackedVector3Array] = []
	var inner_star: Array[PackedVector3Array] = []
	var rim: Array[PackedVector3Array] = []
	var deck_rings: Array[PackedVector3Array] = []
	for i: int in stations:
		var t: float = float(i) / float(stations - 1)
		var u: float = 2.0 * t - 1.0
		var x: float = u * l
		var au: float = absf(u)
		var w: float = maxf(b * pow(maxf(1.0 - pow(au, 2.6), 0.0), 0.5), 0.02)
		var dk: float = d * (1.0 - pow(au, 2.2))
		var s: float = 0.55 + s_end * pow(au, 2.6)
		var ring: PackedVector3Array = PackedVector3Array()
		var prof: Array[Vector2] = [Vector2(-0.9, s), Vector2(-1.0, 0.1), Vector2(-0.95, -0.35), Vector2(-0.6, -0.8), Vector2(0.0, -1.0), Vector2(0.6, -0.8), Vector2(0.95, -0.35), Vector2(1.0, 0.1), Vector2(0.9, s)]
		for q: int in prof.size():
			var pq: Vector2 = prof[q]
			var yy: float = pq.y if q == 0 or q == prof.size() - 1 else (pq.y * dk if pq.y < 0.0 else pq.y)
			ring.append(Vector3(x, yy, pq.x * w))
		rings.append(ring)
		var wi: float = maxf(w * 0.9 - 0.16, 0.0)
		# The inner edge of the hull sits lower than the outer one, so a rider
		# looks out over it. The outer sheer is as it was.
		var s_in: float = 0.12 + 0.4 * s
		inner_port.append(PackedVector3Array([Vector3(x, s_in, -wi), Vector3(x, 0.0, -wi)]))
		inner_star.append(PackedVector3Array([Vector3(x, s_in, wi), Vector3(x, 0.0, wi)]))
		rim.append(PackedVector3Array([Vector3(x, s + 0.02, -w * 0.9), Vector3(x, s_in + 0.02, -wi)]))
		var dr: PackedVector3Array = PackedVector3Array()
		for k: int in 9:
			dr.append(Vector3(x, 0.02, lerpf(-wi, wi, float(k) / 8.0)))
		deck_rings.append(dr)
	var outer_cols: PackedColorArray = PackedColorArray([third, main, main, main, main, main, main, third])
	if viking:
		outer_cols = PackedColorArray([main, second, main, U.matte("#E0A867"), U.matte("#F6D9A4"), main, second, main])
	U.loft(boat, rings, outer_cols)
	U.loft(boat, inner_port, PackedColorArray([U.tone(main, 0.1)]), Vector3(0.0, 0.0, 1.0))
	U.loft(boat, inner_star, PackedColorArray([U.tone(main, 0.1)]), Vector3(0.0, 0.0, -1.0))
	var rim_col: Color = gold
	U.loft(boat, rim, PackedColorArray([rim_col]), Vector3.UP)
	var rim2: Array[PackedVector3Array] = []
	for ring2: PackedVector3Array in rim:
		rim2.append(PackedVector3Array([Vector3(ring2[0].x, ring2[0].y, -ring2[0].z), Vector3(ring2[1].x, ring2[1].y, -ring2[1].z)]))
	U.loft(boat, rim2, PackedColorArray([rim_col]), Vector3.UP)
	var plank_a: Color = U.matte(U.WARM)
	var plank_b: Color = U.tone(U.matte(U.GOLD), 0.35)
	U.loft(boat, deck_rings, PackedColorArray([plank_a, plank_b]), Vector3.UP)
	if viking:
		# A dark keel line down the middle, a row of small lights each side.
		for i2: int in stations - 1:
			var ua: float = 2.0 * float(i2) / float(stations - 1) - 1.0
			var ub: float = 2.0 * float(i2 + 1) / float(stations - 1) - 1.0
			var da: float = d * (1.0 - pow(absf(ua), 2.2))
			var db: float = d * (1.0 - pow(absf(ub), 2.2))
			U.tube(boat, Vector3(ua * l, -da - 0.02, 0.0), Vector3(ub * l, -db - 0.02, 0.0), 0.1, 0.1, U.matte("#4A2E22"), 5, false)
		for k4: int in 13:
			var uk: float = -0.82 + 1.64 * float(k4) / 12.0
			var dk3: float = d * (1.0 - pow(absf(uk), 2.2))
			var wk: float = maxf(b * pow(maxf(1.0 - pow(absf(uk), 2.6), 0.0), 0.5), 0.02)
			for zk: float in [-1.0, 1.0]:
				boat.sphere(Vector3(uk * l, -dk3 * 0.92 - 0.03, zk * minf(0.55, wk * 0.35)), 0.15, U.glow("#FFF1A0"), 5, 3, true)
	if viking:
		# Thin amber lines along the plank edges and the upper edge of the hull.
		var amber: Color = U.glow("#FFB347")
		for i3: int in stations - 1:
			var u0: float = 2.0 * float(i3) / float(stations - 1) - 1.0
			var u1: float = 2.0 * float(i3 + 1) / float(stations - 1) - 1.0
			var q0: float = maxf(b * pow(maxf(1.0 - pow(absf(u0), 2.6), 0.0), 0.5), 0.02)
			var q1: float = maxf(b * pow(maxf(1.0 - pow(absf(u1), 2.6), 0.0), 0.5), 0.02)
			var e0: float = d * (1.0 - pow(absf(u0), 2.2))
			var e1: float = d * (1.0 - pow(absf(u1), 2.2))
			var s0: float = 0.55 + s_end * pow(absf(u0), 2.6)
			var s1: float = 0.55 + s_end * pow(absf(u1), 2.6)
			for sg: float in [-1.0, 1.0]:
				U.tube(boat, Vector3(u0 * l, -0.8 * e0, sg * 0.62 * q0), Vector3(u1 * l, -0.8 * e1, sg * 0.62 * q1), 0.06, 0.06, amber, 4, false)
				U.tube(boat, Vector3(u0 * l, -0.35 * e0, sg * 0.97 * q0), Vector3(u1 * l, -0.35 * e1, sg * 0.97 * q1), 0.06, 0.06, amber, 4, false)
				U.tube(boat, Vector3(u0 * l, s0 + 0.02, sg * 0.91 * q0), Vector3(u1 * l, s1 + 0.02, sg * 0.91 * q1), 0.07, 0.07, amber, 4, false)
	# A stem and a stern post in gold, and a keel strip.
	for e: float in [-1.0, 1.0]:
		var top: Vector3 = Vector3(e * l, 0.55 + s_end, 0.0)
		U.tube(boat, Vector3(e * l * 0.97, -0.1, 0.0), top, 0.12, 0.09, gold, 6, true)


# ------------------------------------------------------------------ galleon

static func _galleon_dressing(boat: MeshKit, l: float, main: Color, second: Color, third: Color, white: Color, gold: Color, steel: Color, bulb_a: Color, bulb_b: Color, flags: Array[Dictionary]) -> void:
	var bow: float = l
	# Sea serpent figurehead at the bow, curving up and forward.
	U.serpent(boat, Vector3(bow - 0.3, 0.7, 0.0), Vector3.RIGHT, 3.3, 1.3, second, U.matte(U.WARM), gold, U.matte(U.WHITE), U.matte(U.NAVY), 0.6)
	# Tail fin at the stern, a lifted scalloped curl.
	for k: int in 5:
		var a: float = float(k) / 4.0
		var p: Vector3 = Vector3(-l - 0.1 - 0.35 * sin(a * PI), 0.8 + a * 2.0, 0.0)
		U.ball(boat, p, 0.3 - 0.04 * float(k), second if k % 2 == 0 else gold, 8, 6)
	# Stern castle: a raised cabin with gold windows and lanterns.
	var sx: float = -l + 1.6
	boat.block(Vector3(sx - 1.3, 0.0, -1.9), Vector3(sx + 1.3, 1.5, 1.9), main, 0.08, 1)
	boat.block(Vector3(sx - 1.4, 1.5, -2.0), Vector3(sx + 1.4, 1.65, 2.0), gold, 0.04, 1)
	for z: float in [-1.0, 0.0, 1.0]:
		boat.block(Vector3(sx + 1.28, 0.45, z * 1.1 - 0.35), Vector3(sx + 1.36, 1.15, z * 1.1 + 0.35), U.glow(U.SUN))
		boat.block(Vector3(sx - 1.36, 0.45, z * 1.1 - 0.35), Vector3(sx - 1.28, 1.15, z * 1.1 + 0.35), U.glow(U.SUN))
		boat.block(Vector3(sx - 1.4, 0.38, z * 1.1 - 0.42), Vector3(sx - 1.3, 0.45, z * 1.1 + 0.42), gold)
		boat.block(Vector3(sx - 1.4, 1.15, z * 1.1 - 0.42), Vector3(sx - 1.3, 1.22, z * 1.1 + 0.42), gold)
	# A round stern lamp over the middle window.
	boat.sphere(Vector3(sx - 1.55, 1.5, 0.0), 0.2, U.glow(U.SUN), 8, 5, true)	# Lanterns on the corners of the stern roof.
	for z2: float in [-1.0, 1.0]:
		U.tube(boat, Vector3(sx - 1.2, 1.65, z2 * 1.8), Vector3(sx - 1.2, 2.4, z2 * 1.8), 0.05, 0.05, gold, 6, true)
		U.ball(boat, Vector3(sx - 1.2, 2.55, z2 * 1.8), 0.22, U.glow(U.SUN), 8, 6)
	# Cannon ports along the sides.
	for k2: int in 6:
		var x: float = -l * 0.55 + float(k2) * (l * 1.1 / 5.0)
		for z3: float in [-1.0, 1.0]:
			var w: float = 2.6 * pow(maxf(1.0 - pow(absf(x / l), 2.6), 0.0), 0.5)
			var p3: Vector3 = Vector3(x, -0.35, z3 * (w * 1.0 - 0.02))
			U.tube(boat, p3, p3 + Vector3(0.0, 0.0, z3 * 0.08), 0.2, 0.2, gold, 6, true)
			U.tube(boat, p3 + Vector3(0.0, 0.0, z3 * 0.02), p3 + Vector3(0.0, 0.0, z3 * 0.1), 0.12, 0.12, U.matte(U.NAVY), 5, true)
	# Masts, yards and sails.
	var masts: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(3.2, 0.0, 0.0)]
	var heights: Array[float] = [6.2, 5.4]
	var sail_cols: PackedColorArray = PackedColorArray([U.matte(U.WARM), U.matte(U.WARM), U.matte(U.CORAL), U.matte(U.WARM), U.matte(U.WARM), U.matte(U.CORAL), U.matte(U.WARM)])
	for mi: int in masts.size():
		var m: Vector3 = masts[mi]
		var hh: float = heights[mi]
		U.tube(boat, m, m + Vector3(0.0, hh, 0.0), 0.16, 0.1, U.matte(U.GOLD), 8, true)
		U.ball(boat, m + Vector3(0.0, hh + 0.12, 0.0), 0.16, gold, 8, 6)
		var lower_y: float = 1.7
		var top_y: float = hh - 0.5
		var half_w: float = 2.0 if mi == 0 else 1.6
		_sail(boat, m.x + 0.1, lower_y, lower_y + (top_y - lower_y) * 0.55, half_w, 0.55, sail_cols)
		_sail(boat, m.x + 0.1, lower_y + (top_y - lower_y) * 0.58, top_y, half_w * 0.78, 0.4, sail_cols)
		for yv: float in [lower_y + (top_y - lower_y) * 0.55 + 0.02, top_y]:
			U.tube(boat, Vector3(m.x, yv, -half_w - 0.1), Vector3(m.x, yv, half_w + 0.1), 0.06, 0.06, gold, 6, true)
		U.tube(boat, m + Vector3(0.0, hh + 0.2, 0.0), m + Vector3(0.0, hh + 0.7, 0.0), 0.04, 0.03, steel, 5, true)
		U.ball(boat, m + Vector3(0.0, hh + 0.75, 0.0), 0.09, gold, 6, 4)
		flags.append({"at": m + Vector3(0.0, hh + 0.6, 0.0), "dir": Vector3(-1.0, 0.0, 0.0), "size": 1.4, "col": second, "col2": third, "phase": 0.0 if mi == 0 else 0.3})
	# Rigging: cables from the main mast top to bow and stern.
	var top_main: Vector3 = Vector3(0.0, 6.2, 0.0)
	U.cable(boat, top_main, Vector3(bow - 0.3, 1.0, 0.0), 0.0, white, 4, 0.03)
	U.cable(boat, top_main, Vector3(-l + 0.3, 1.0, 0.0), 0.0, white, 4, 0.03)
	U.cable(boat, Vector3(3.2, 5.4, 0.0), Vector3(bow - 0.3, 1.0, 0.0), 0.0, white, 4, 0.03)
	# A string of bulbs along each gunwale.
	var cols: Array[Color] = [bulb_a, bulb_b]
	for z4: float in [-1.0, 1.0]:
		var pts: int = 13
		for k3: int in pts:
			var u: float = -0.78 + 1.56 * float(k3) / float(pts - 1)
			var w2: float = 2.75 * pow(maxf(1.0 - pow(absf(u), 2.6), 0.0), 0.5)
			U.bulb(boat, Vector3(u * l, 0.62 + 1.5 * pow(absf(u), 2.6), z4 * w2 * 0.9), 0.08, cols[k3 % 2])


## A square sail: a bulging, two sided sheet with vertical stripes and a
## scalloped foot. x is where it hangs, y0 to y1 its height, half_w its half width.
static func _sail(boat: MeshKit, x: float, y0: float, y1: float, half_w: float, bulge: float, cols: PackedColorArray) -> void:
	var rows: int = 5
	var colsn: int = 7
	var rings: Array[PackedVector3Array] = []
	for i: int in rows:
		var ty: float = float(i) / float(rows - 1)
		var ring: PackedVector3Array = PackedVector3Array()
		for j: int in colsn + 1:
			var tz: float = float(j) / float(colsn)
			var z: float = lerpf(-half_w, half_w, tz)
			var bx: float = bulge * sin(PI * tz) * (0.55 + 0.45 * sin(PI * (0.15 + 0.7 * ty)))
			var scallop: float = 0.0
			if i == 0:
				scallop = 0.22 * absf(sin(PI * tz * 3.0))
			ring.append(Vector3(x + bx, lerpf(y0, y1, ty) + scallop, z))
		rings.append(ring)
	U.loft(boat, rings, cols, Vector3.ZERO, false, true)


# ------------------------------------------------------------------ longship

static func _viking_dressing(boat: MeshKit, l: float, main: Color, second: Color, third: Color, white: Color, gold: Color, steel: Color, bulb_a: Color, flags: Array[Dictionary]) -> void:
	# A dragon at each end, leaning out over the water.
	U.serpent(boat, Vector3(l - 0.1, 0.7, 0.0), Vector3.RIGHT, 3.2, 1.9, U.gloss(U.MINT), U.glow("#FFE9A0"), U.glow(U.SUN), U.glow(U.WHITE), U.matte(U.NAVY), 0.55)
	U.serpent(boat, Vector3(-l + 0.1, 0.7, 0.0), Vector3.LEFT, 2.6, 1.6, U.gloss(U.MINT), U.glow("#FFE9A0"), U.glow(U.SUN), U.glow(U.WHITE), U.matte(U.NAVY), 0.45)
	# Round shields along both sides.
	var shield_cols: Array[Color] = [U.gloss(U.SUN), U.gloss(U.RED), white, U.gloss(U.ORANGE)]
	var n: int = 8
	for k: int in n:
		var u: float = -0.66 + 1.32 * float(k) / float(n - 1)
		var w: float = 2.5 * pow(maxf(1.0 - pow(absf(u), 2.6), 0.0), 0.5)
		for z: float in [-1.0, 1.0]:
			var p: Vector3 = Vector3(u * l, 0.05, z * (w + 0.05))
			var col: Color = shield_cols[(k + (0 if z < 0.0 else 2)) % 4]
			U.tube(boat, p, p + Vector3(0.0, 0.0, z * 0.14), 0.42, 0.42, col, 14, true)
			U.torus(boat, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p + Vector3(0.0, 0.0, z * 0.14)), 0.42, 0.045, gold, 14, 5)
			U.ball(boat, p + Vector3(0.0, 0.0, z * 0.2), 0.1, gold, 8, 5)
	# Overhead hoops, one pair of rows per hoop, like a rib cage over the riders.
	for k2: int in 5:
		var x: float = -l + 1.4 + float(k2) * (2.0 * l - 2.8) / 4.0
		for z2: float in [-1.0, 1.0]:
			U.tube(boat, Vector3(x, 0.5, z2 * 1.8), Vector3(x, 2.3, z2 * 1.1), 0.05, 0.05, steel, 6, false)
		U.tube(boat, Vector3(x, 2.3, -1.1), Vector3(x, 2.3, 1.1), 0.05, 0.05, steel, 6, false)
		U.ball(boat, Vector3(x, 2.35, 0.0), 0.12, bulb_a, 6, 4)
	# A glowing keel lamp at the middle and a mast stub with a flag.
	# A tall mast with a big striped sail, so the ship reads at once, upright or upside down.
	# A big lamp at the bow and at the stern.
	for e2: float in [-1.0, 1.0]:
		U.tube(boat, Vector3(e2 * (l - 0.3), 1.5, 0.0), Vector3(e2 * (l - 0.3), 3.3, 0.0), 0.06, 0.06, gold, 6, true)
		U.ball(boat, Vector3(e2 * (l - 0.3), 3.6, 0.0), 0.4, U.glow("#FFE08A"), 10, 7)
	U.tube(boat, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 6.9, 0.0), 0.14, 0.09, U.matte(U.GOLD), 8, true)
	U.ball(boat, Vector3(0.0, 7.0, 0.0), 0.2, U.glow(U.SUN), 8, 6)
	var sail_cols: PackedColorArray = PackedColorArray([U.matte(U.CORAL), U.glow("#FFE9C0"), U.matte(U.CORAL), U.glow("#FFE9C0"), U.matte(U.CORAL), U.glow("#FFE9C0"), U.matte(U.CORAL)])
	_sail(boat, 0.1, 2.9, 6.3, 2.4, 0.7, sail_cols)
	for yv: float in [2.9, 6.3]:
		U.tube(boat, Vector3(0.0, yv, -2.55), Vector3(0.0, yv, 2.55), 0.07, 0.07, gold, 6, true)
		U.ball(boat, Vector3(0.0, yv, -2.6), 0.13, U.glow(U.SUN), 6, 4)
		U.ball(boat, Vector3(0.0, yv, 2.6), 0.13, U.glow(U.SUN), 6, 4)
	flags.append({"at": Vector3(0.0, 7.1, 0.0), "dir": Vector3(1.0, 0.0, 0.0), "size": 1.7, "col": second, "col2": third, "phase": 0.0})


# ------------------------------------------------------------------ places

## The swinging ship's dock: a wooden pier on piles in a harbor.
static func _dock(kit: MeshKit, hx: float, hz: float, _pal: Dictionary) -> float:
	var deck_y: float = 0.62
	S.sea_slab(kit, -13.8, -5.9, 13.8, hz, 0.3)
	var wood_dark: Color = U.matte("#6E4530")
	kit.block(Vector3(-hx, 0.3, -hz + 0.5), Vector3(hx, deck_y - 0.1, hz), wood_dark, 0.05, 1)
	var n: int = int(floor(hx * 2.0 / 0.6))
	for i: int in n:
		var x0: float = -hx + 0.3 + float(i) * 0.6
		kit.block(Vector3(x0 + 0.02, deck_y - 0.1, -hz + 0.5), Vector3(x0 + 0.58, deck_y, hz), U.matte("#C9915A") if i % 2 == 0 else U.matte("#B97E48"), 0.0)
	# Piles with rope and lanterns along the back and the two ends.
	var tops: Array[Vector3] = []
	for k: int in 11:
		tops.append(Vector3(-hx + 0.3 + float(k) * (2.0 * hx - 0.6) / 10.0, deck_y, -hz + 0.6))
	for k2: int in 5:
		tops.append(Vector3(-hx + 0.3, deck_y, lerpf(-hz + 0.6, hz - 0.5, float(k2) / 4.0)))
		tops.append(Vector3(hx - 0.3, deck_y, lerpf(-hz + 0.6, hz - 0.5, float(k2) / 4.0)))
	for j: int in tops.size():
		var tp: Vector3 = tops[j]
		U.tube(kit, Vector3(tp.x, 0.0, tp.z), Vector3(tp.x, tp.y + 0.55, tp.z), 0.16, 0.14, wood_dark, 6, true)
		if j % 2 == 0:
			kit.sphere(Vector3(tp.x, tp.y + 0.78, tp.z), 0.16, U.glow("#FFD02E"), 5, 3, true)
	for k3: int in 10:
		U.cable(kit, tops[k3] + Vector3(0.0, 0.4, 0.0), tops[k3 + 1] + Vector3(0.0, 0.4, 0.0), 0.12, U.matte("#E9D9B5"), 2, 0.03)
	# Barrels and a coil of rope at the back left.
	S.barrel(kit, Vector3(-hx + 1.2, deck_y, -hz + 1.5), U.matte("#B86B3A"))
	S.barrel(kit, Vector3(-hx + 2.1, deck_y, -hz + 1.4), U.matte("#A25B2F"))
	S.barrel(kit, Vector3(-hx + 1.6, deck_y + 1.0, -hz + 1.45), U.matte("#B86B3A"))
	return deck_y


## The looping ship's deck: a night blue floor with stars and a glowing edge,
## sitting in a bank of clouds.
static func _cloud_deck(kit: MeshKit, hx: float, hz: float, pal: Dictionary) -> float:
	var deck_y: float = 0.42
	var white: Color = U.gloss(U.WHITE)
	kit.block(Vector3(-hx, 0.0, -hz), Vector3(hx, 0.22, hz), white, 0.08, 1)
	kit.block(Vector3(-hx + 0.12, 0.22, -hz + 0.12), Vector3(hx - 0.12, deck_y, hz - 0.12), U.matte("#26356B"))
	var edge: Color = U.glow("#7FD6FF")
	kit.block(Vector3(-hx + 0.55, deck_y, -hz + 0.55), Vector3(hx - 0.55, deck_y + 0.02, -hz + 0.7), edge, 0.0)
	kit.block(Vector3(-hx + 0.55, deck_y, hz - 0.7), Vector3(hx - 0.55, deck_y + 0.02, hz - 0.55), edge, 0.0)
	kit.block(Vector3(-hx + 0.55, deck_y, -hz + 0.55), Vector3(-hx + 0.7, deck_y + 0.02, hz - 0.55), edge, 0.0)
	kit.block(Vector3(hx - 0.7, deck_y, -hz + 0.55), Vector3(hx - 0.55, deck_y + 0.02, hz - 0.55), edge, 0.0)
	# A compass star in the middle, and small stars on the floor.
	kit.extrude(U.star_outline(3.2, 1.3, 8), -0.03, 0.0, U.glow("#FFD02E"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, deck_y + 0.03, 0.0)))
	kit.extrude(U.star_outline(1.6, 0.7, 8), -0.04, 0.0, U.matte("#26356B"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, deck_y + 0.05, 0.0)))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 21
	for i: int in 14:
		var p: Vector2 = Vector2(rng.randf_range(-hx + 1.0, hx - 1.0), rng.randf_range(-hz + 1.0, hz - 1.0))
		if absf(p.x) < 3.4 and absf(p.y) < 3.4:
			continue
		kit.sphere(Vector3(p.x, deck_y + 0.05, p.y), 0.07, U.glow("#FFE066" if i % 2 == 0 else "#FF8FC4"), 4, 2, true)
	var cols: Array[Color] = [pal["bulb"], pal["gold"]]
	U.bulb_row(kit, Vector3(-hx + 0.1, 0.15, hz + 0.02), Vector3(hx - 0.1, 0.15, hz + 0.02), int(hx * 2.0 / 0.7), 0.07, cols)
	U.bulb_row(kit, Vector3(-hx + 0.1, 0.15, -hz - 0.02), Vector3(hx - 0.1, 0.15, -hz - 0.02), int(hx * 2.0 / 0.7), 0.07, cols)
	U.bulb_row(kit, Vector3(hx + 0.02, 0.15, -hz + 0.1), Vector3(hx + 0.02, 0.15, hz - 0.1), int(hz * 2.0 / 0.7), 0.07, cols)
	U.bulb_row(kit, Vector3(-hx - 0.02, 0.15, -hz + 0.1), Vector3(-hx - 0.02, 0.15, hz - 0.1), int(hz * 2.0 / 0.7), 0.07, cols)
	return deck_y


## Sea, rocks, a harbor wall, a lighthouse with a turning beam and buoys.
static func _sea_scene(kit: MeshKit, hx: float, hz: float, parts: Array[Dictionary]) -> void:
	var y: float = 0.3
	var dock: Array[Rect2] = [Rect2(-hx - 0.2, -hz + 0.3, 2.0 * hx + 0.4, 2.0 * hz)]
	S.waves(kit, -13.8, -5.9, 13.8, hz, y, 28, 11, dock)
	S.quay(kit, -13.8, -6.2, -5.3, 1.5)
	S.rock(kit, Vector3(-12.3, y, 2.2), 0.95, 3)
	S.rock(kit, Vector3(-12.9, y, -1.4), 1.15, 4)
	S.rock(kit, Vector3(-11.2, y, 4.2), 0.6, 5)
	S.rock(kit, Vector3(12.4, y, -4.2), 1.9, 6)
	S.rock(kit, Vector3(13.0, y, -1.9), 0.8, 7)
	S.rock(kit, Vector3(10.5, y, -4.8), 0.9, 8)
	S.buoy(kit, Vector3(-11.4, y, 0.6))
	S.buoy(kit, Vector3(10.8, y, 1.6))
	var lamp: float = S.lighthouse(kit, Vector3(12.4, 1.1, -4.2), 8.0, 1.0)
	var bk: MeshKit = MeshKit.new()
	S.beacon(bk, 1.0)
	parts.append({"kit": bk, "at": Vector3(12.4, 1.1 + lamp, -4.2), "kind": "spin", "axis": Vector3.UP, "speed": 1.6, "amp": 0.0, "phase": 0.0, "idle": 1.0})


## Clouds around the deck. The front stays clear for the steps.
static func _sky_scene(kit: MeshKit, hx: float, hz: float, parts: Array[Dictionary]) -> void:
	var spots: Array[Vector3] = [
		Vector3(-hx - 1.3, 0.55, -2.8), Vector3(-hx - 1.6, 0.45, 1.6), Vector3(-hx + 1.5, 0.45, -hz - 0.1), Vector3(-2.5, 0.5, -hz - 0.35),
		Vector3(2.6, 0.55, -hz - 0.2), Vector3(hx - 1.2, 0.5, -hz - 0.1), Vector3(hx + 1.3, 0.55, -2.2), Vector3(hx + 1.5, 0.45, 2.0),
		Vector3(-hx - 0.4, 0.4, hz - 0.2), Vector3(hx + 0.4, 0.4, hz - 0.3),
		Vector3(-hx - 2.2, 0.6, -0.6), Vector3(hx + 2.3, 0.6, 0.0), Vector3(-5.2, 0.45, -hz - 0.2), Vector3(5.4, 0.45, -hz - 0.3), Vector3(-hx - 0.9, 0.4, -hz + 0.9), Vector3(hx + 0.9, 0.4, -hz + 0.9)]
	for i: int in spots.size():
		# Kept inside the footprint: a cloud reaches about 2.4 m from its centre.
		var sp: Vector3 = Vector3(clampf(spots[i].x, -8.6, 8.6), spots[i].y, clampf(spots[i].z, -5.0, 5.0))
		S.cloud(kit, sp, 1.25 + 0.15 * float(i % 3), 30 + i)
	# A rainbow arch behind the ship.
	var bands: Array[Color] = [U.matte(U.RED), U.matte(U.ORANGE), U.matte(U.SUN), U.matte(U.MINT), U.matte(U.SKY), U.matte(U.VIOLET)]
	for bi: int in bands.size():
		var rr: float = 6.9 - 0.34 * float(bi)
		var prev: Vector3 = Vector3(-rr, 0.4, -hz + 0.5)
		for sg: int in range(1, 17):
			var ang: float = PI - PI * float(sg) / 16.0
			var cur: Vector3 = Vector3(cos(ang) * rr, 0.4 + sin(ang) * rr * 0.95, -hz + 0.5)
			U.tube(kit, prev, cur, 0.17, 0.17, bands[bi], 5, false)
			prev = cur
	# A pair of crescent moons and stars on poles at the back corners.
	for sx: float in [-1.0, 1.0]:
		var base: Vector3 = Vector3(sx * (hx - 0.2), 0.42, -hz + 0.4)
		U.tube(kit, base, base + Vector3(0.0, 4.4, 0.0), 0.07, 0.05, U.metal(U.GOLD), 6, true)
		U.star(kit, base + Vector3(0.0, 4.9, 0.0), 0.55, 0.24, 0.1, U.glow("#FFE066"), 0.0, 5)
		U.ball(kit, base + Vector3(0.0, 4.35, 0.0), 0.14, U.glow("#FF8FC4"), 6, 4)
	var sk: MeshKit = MeshKit.new()
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		sk.sphere(Vector3(cos(a) * 0.9, sin(a) * 0.3, sin(a) * 0.9), 0.12, U.glow("#FFE066" if k % 2 == 0 else "#7FD6FF"), 5, 3, true)
	parts.append({"kit": sk, "at": Vector3(0.0, 4.8, -hz + 0.4), "kind": "spin", "axis": Vector3.UP, "speed": 1.0, "amp": 0.0, "phase": 0.0, "idle": 1.0})


## What keeps the hull from going black at night: glowing lines along the hull,
## portholes and lanterns hung over the side.
static func _glow_hull(boat: MeshKit, l: float, b: float, s_end: float, viking: bool) -> void:
	var line: Color = U.glow("#7FD6FF") if viking else U.glow("#FFD02E")
	for sgn: float in [-1.0, 1.0]:
		var rings: Array[PackedVector3Array] = []
		for i: int in range(1, 14):
			var u: float = 2.0 * float(i) / 14.0 - 1.0
			var w: float = maxf(b * pow(maxf(1.0 - pow(absf(u), 2.6), 0.0), 0.5), 0.02)
			var s: float = 0.55 + s_end * pow(absf(u), 2.6)
			var ty: float = 0.26
			var za: float = w * (1.0 - 0.1 * (0.14 - 0.1) / maxf(s - 0.1, 0.1)) + 0.02
			var zb: float = w * (1.0 - 0.1 * (ty - 0.1) / maxf(s - 0.1, 0.1)) + 0.02
			rings.append(PackedVector3Array([Vector3(u * l, 0.14, sgn * za), Vector3(u * l, ty, sgn * zb)]))
		U.loft(boat, rings, PackedColorArray([line]), Vector3(0.0, 0.0, sgn))
		if viking:
			# Lit portholes low on the hull between the shields, so the sides glow.
			for kp: int in 8:
				var up: float = -0.57 + 1.14 * float(kp) / 7.0
				var wp2: float = b * pow(maxf(1.0 - pow(absf(up), 2.6), 0.0), 0.5)
				var dkp: float = 1.2 * (1.0 - pow(absf(up), 2.2))
				var pp2: Vector3 = Vector3(up * l, -0.4 * dkp, sgn * wp2 * 0.95)
				U.tube(boat, pp2, pp2 + Vector3(0.0, 0.0, sgn * 0.1), 0.26, 0.26, U.metal(U.GOLD), 8, true)
				U.tube(boat, pp2 + Vector3(0.0, 0.0, sgn * 0.04), pp2 + Vector3(0.0, 0.0, sgn * 0.14), 0.19, 0.19, U.glow("#FFF1A0"), 8, true)
		# Lanterns on short brackets over the side.
		for k: int in 6:
			var uu: float = -0.62 + 1.24 * float(k) / 5.0
			var ww: float = b * pow(maxf(1.0 - pow(absf(uu), 2.6), 0.0), 0.5)
			var ss: float = 0.55 + s_end * pow(absf(uu), 2.6)
			var p: Vector3 = Vector3(uu * l, ss, sgn * ww * 0.92)
			U.tube(boat, p, p + Vector3(0.0, 0.18, sgn * 0.3), 0.03, 0.03, U.metal(U.GOLD), 4, false)
			boat.sphere(p + Vector3(0.0, 0.05, sgn * 0.34), 0.2 if viking else 0.14, U.glow("#FFD02E" if k % 2 == 0 else "#FF8FC4"), 6, 4, true)
		if not viking:
			for k2: int in 5:
				var ux: float = -0.55 * 1.0 + 1.1 * (float(k2) + 0.5) / 5.0
				var wp: float = b * pow(maxf(1.0 - pow(absf(ux), 2.6), 0.0), 0.5) * 0.985
				var pp: Vector3 = Vector3(ux * l, 0.42, sgn * wp)
				U.tube(boat, pp, pp + Vector3(0.0, 0.0, sgn * 0.06), 0.2, 0.2, U.metal(U.GOLD), 6, true)
				U.tube(boat, pp + Vector3(0.0, 0.0, sgn * 0.02), pp + Vector3(0.0, 0.0, sgn * 0.08), 0.14, 0.14, U.glow("#FFE9A0"), 6, true)


## Where the four propellers of the sky ship go (boat space, deck at y 0): two
## each side, on short struts.
static func _props(boat: MeshKit, l: float, props: Array[Vector3]) -> void:
	for sx: float in [-1.0, 1.0]:
		for sgn: float in [-1.0, 1.0]:
			var x: float = sx * l * 0.55
			var w: float = 2.5 * pow(maxf(1.0 - pow(absf(x / l), 2.6), 0.0), 0.5)
			var at: Vector3 = Vector3(x, 1.5, sgn * (w + 0.75))
			U.tube(boat, Vector3(x, 0.55, sgn * (w - 0.05)), at - Vector3(0.0, 0.0, sgn * 0.05), 0.07, 0.07, U.metal(U.GOLD), 6, true)
			U.tube(boat, Vector3(x, 0.15, sgn * (w - 0.05)), at - Vector3(0.0, 0.1, sgn * 0.05), 0.05, 0.05, U.metal(U.GOLD), 5, true)
			props.append(at)
