# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Canyon Swing, 9 by 5 tiles, 46 m. Sandstone orange and terracotta, a river
## in sky blue, royal blue steel with white and gold. Two layered sandstone
## towers carry a girder. A long gondola hangs from two arms and swings out
## over the gorge, 12 riders facing out on each side, and rocks on its own
## hinge. A rope bridge sways between the towers, a gold fish leaps in the
## river, a gold sun turns on the girder.

const U: GDScript = preload("res://src/models/rides/thrill_util.gd")
const N: GDScript = preload("res://src/models/rides/new_util_i.gd")

const TOWER_X: float = 14.0
const TOWER_H: float = 40.5
const PIVOT_Y: float = 40.0
const ARM: float = 28.0
const HINGE_X: float = 6.9
const BRIDGE_Z: float = -3.4
const BRIDGE_Y: float = 5.6

const SAND: String = "#EDBE86"
const ORANGE_ROCK: String = "#DB8A4E"
const TERRA: String = "#C25F3A"
const DEEP: String = "#9E4632"
const PALE: String = "#F6D9A8"
const GRASS: String = "#63BF4B"


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	_ground(kit)
	_river(kit)
	_tower(kit, -TOWER_X, 3.5, 5.0, 11)
	_tower(kit, TOWER_X, 3.5, 5.0, 29)
	_girder(kit)
	_ledges(kit)
	_front(kit)
	_rocks(kit)
	_camp(kit)
	kit.paint_color(0, U.matte(SAND))
	kit.paint_color(1, U.gloss(U.ROYAL))
	kit.paint_color(2, U.gloss(U.RED))
	kit.paint_color(3, U.metal(U.GOLD))
	# 0: the two arms, swinging from the girder.
	var ak: MeshKit = MeshKit.new()
	_arms(ak)
	ak.paint_color(1, U.metal(U.WARM))
	var arms: int = ContentUtil.add_part(result, ak, Transform3D(Basis.IDENTITY, Vector3(0.0, PIVOT_Y, 0.0)), -1, "swing", Vector3.RIGHT, 0.1, 0.85, 0.0)
	# 1: the gondola, rocking on its own hinge a little behind the swing.
	var ck: MeshKit = MeshKit.new()
	var xfs: Array[Transform3D] = []
	for sgn: float in [1.0, -1.0]:
		for i: int in 12:
			var x: float = (float(i) - 5.5) * 1.1
			# Riders face outward on both sides (forward is -Z, so the +Z side turns round).
			var yaw: Basis = Basis(Vector3.UP, 0.0) if sgn < 0.0 else Basis(Vector3.UP, PI)
			xfs.append(Transform3D(yaw, Vector3(x, -1.8, sgn * 1.6)))
	_gondola(ck, xfs)
	ck.paint_color(1, U.gloss(U.ROYAL))
	ck.paint_color(2, U.gloss(U.RED))
	ck.paint_color(3, U.metal(U.GOLD))
	var gon: int = ContentUtil.add_part(result, ck, Transform3D(Basis.IDENTITY, Vector3(0.0, -ARM, 0.0)), arms, "swing", Vector3.RIGHT, 0.1, 0.38, 0.22)
	N.add_seats(result, gon, xfs)
	# 2: the rope bridge sways about its own length.
	var bk: MeshKit = MeshKit.new()
	_bridge(bk)
	ContentUtil.add_part(result, bk, Transform3D(Basis.IDENTITY, Vector3(0.0, BRIDGE_Y, BRIDGE_Z)), -1, "swing", Vector3.RIGHT, 0.32, 0.05, 0.0)
	# 3: a gold fish leaps in the river.
	var fk: MeshKit = MeshKit.new()
	_fish(fk)
	ContentUtil.add_part(result, fk, Transform3D(Basis.IDENTITY, Vector3(0.9, 1.7, 3.2)), -1, "bob", Vector3.UP, 0.42, 1.0, 0.0)
	# 4: the gold sun on the girder turns.
	var sk: MeshKit = MeshKit.new()
	_sun(sk)
	ContentUtil.add_part(result, sk, Transform3D(Basis.IDENTITY, Vector3(0.0, 46.3 - 1.4, 0.0)), -1, "spin", Vector3.UP, 0.8, 0.0, 0.0)
	result.lights = [Vector3(0.0, 40.0, 0.0), Vector3(-9.0, 8.0, BRIDGE_Z), Vector3(9.0, 8.0, BRIDGE_Z), Vector3(0.0, 2.5, 7.0)]
	return ContentUtil.finish(result, kit)


# ---------------------------------------------------------------- the land

static func _height(x: float, z: float) -> float:
	var ax: float = absf(x)
	var h: float = 0.12
	if ax > 4.2:
		h += minf((ax - 4.2) * 0.62, 4.6)
	h *= 1.0 - smoothstep(5.5, 9.4, absf(z)) * 0.88
	h += 0.22 * sin(x * 0.8 + z * 0.5) * smoothstep(3.0, 6.0, ax)
	var d: float = absf(x - _river_x(z))
	h = lerpf(0.06, h, smoothstep(1.7, 3.6, d))
	if ax > 15.5:
		h *= 1.0 - smoothstep(15.5, 17.8, ax)
	return maxf(h, 0.04)


static func _river_x(z: float) -> float:
	return 1.0 * sin(z * 0.32 + 0.6)


static func _ground(kit: MeshKit) -> void:
	var nx: int = 36
	var nz: int = 20
	var x0: float = -18.0
	var z0: float = -10.0
	var stops: Array[Color] = [U.matte("#EFD9A6"), U.matte(SAND), U.matte(ORANGE_ROCK), U.matte("#8DCB5A")]
	var grid: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	for iz: int in nz + 1:
		var row: PackedVector3Array = PackedVector3Array()
		var nrow: PackedVector3Array = PackedVector3Array()
		var crow: PackedColorArray = PackedColorArray()
		for ix: int in nx + 1:
			var x: float = x0 + float(ix)
			var z: float = z0 + float(iz)
			var h: float = _height(x, z)
			row.append(Vector3(x, h, z))
			var dx: float = _height(x + 0.5, z) - _height(x - 0.5, z)
			var dz: float = _height(x, z + 0.5) - _height(x, z - 0.5)
			nrow.append(Vector3(-dx, 1.0, -dz).normalized())
			var t: float = clampf(h / 4.2, 0.0, 1.0)
			var c: Color = stops[0].lerp(stops[1], smoothstep(0.0, 0.35, t)).lerp(stops[2], smoothstep(0.3, 1.0, t))
			# Green where the ground is gentle and away from the river.
			if absf(z) > 6.0 and absf(x) > 6.0 and absf(x) < 16.0:
				c = c.lerp(stops[3], 0.4 * smoothstep(6.0, 9.0, absf(z)))
			c.a = 1.0
			crow.append(c)
		grid.append(row)
		normals.append(nrow)
		colors.append(crow)
	for iz: int in nz:
		for ix: int in nx:
			var a: Vector3 = grid[iz][ix]
			var b: Vector3 = grid[iz][ix + 1]
			var c2: Vector3 = grid[iz + 1][ix + 1]
			var d: Vector3 = grid[iz + 1][ix]
			kit.quad(a, d, c2, b, normals[iz][ix], normals[iz + 1][ix], normals[iz + 1][ix + 1], normals[iz][ix + 1], colors[iz][ix], colors[iz + 1][ix], colors[iz + 1][ix + 1], colors[iz][ix + 1])
	# A rock wall all round the edge of the land, down to the ground, so no edge floats in the air.
	var wall_cols: Array[Color] = [U.matte(ORANGE_ROCK), U.matte(DEEP), U.matte(TERRA), U.matte(PALE)]
	for ix2: int in nx:
		var ca: Color = wall_cols[(ix2 / 2) % 4]
		var s0: Vector3 = grid[0][ix2]
		var s1: Vector3 = grid[0][ix2 + 1]
		kit.quad_flat(s0, s1, Vector3(s1.x, -0.6, s1.z), Vector3(s0.x, -0.6, s0.z), ca, Vector3(0.0, 0.0, -1.0))
		var n0: Vector3 = grid[nz][ix2]
		var n1: Vector3 = grid[nz][ix2 + 1]
		kit.quad_flat(n1, n0, Vector3(n0.x, -0.6, n0.z), Vector3(n1.x, -0.6, n1.z), ca, Vector3(0.0, 0.0, 1.0))
	for iz2: int in nz:
		var cb: Color = wall_cols[(iz2 / 2 + 1) % 4]
		var w0: Vector3 = grid[iz2][0]
		var w1: Vector3 = grid[iz2 + 1][0]
		kit.quad_flat(w1, w0, Vector3(w0.x, -0.6, w0.z), Vector3(w1.x, -0.6, w1.z), cb, Vector3(-1.0, 0.0, 0.0))
		var e0: Vector3 = grid[iz2][nx]
		var e1: Vector3 = grid[iz2 + 1][nx]
		kit.quad_flat(e0, e1, Vector3(e1.x, -0.6, e1.z), Vector3(e0.x, -0.6, e0.z), cb, Vector3(1.0, 0.0, 0.0))
	# A soft skirt so the edge of the land never shows a hole.
	kit.block(Vector3(-18.0, -0.5, -10.0), Vector3(18.0, 0.0, 10.0), U.matte(DEEP), 0.0)


static func _river(kit: MeshKit) -> void:
	var water: Color = ModelStyle.flow(U.lin(U.SKY))
	var foam: Color = U.matte(U.WHITE)
	var steps: int = 20
	var prev_l: Vector3 = Vector3.ZERO
	var prev_r: Vector3 = Vector3.ZERO
	for i: int in steps + 1:
		var z: float = -10.0 + 20.0 * float(i) / float(steps)
		var cx: float = _river_x(z)
		var half: float = 2.0 + 0.35 * sin(z * 0.5)
		var l: Vector3 = Vector3(cx - half, 0.24, z)
		var r: Vector3 = Vector3(cx + half, 0.24, z)
		if i > 0:
			kit.quad_flat(prev_l, prev_r, r, l, water, Vector3.UP)
			kit.quad_flat(prev_l + Vector3(-0.22, 0.01, 0.0), prev_l + Vector3(0.05, 0.01, 0.0), l + Vector3(0.05, 0.01, 0.0), l + Vector3(-0.22, 0.01, 0.0), foam, Vector3.UP)
			kit.quad_flat(prev_r + Vector3(-0.05, 0.01, 0.0), prev_r + Vector3(0.22, 0.01, 0.0), r + Vector3(0.22, 0.01, 0.0), r + Vector3(-0.05, 0.01, 0.0), foam, Vector3.UP)
		prev_l = l
		prev_r = r


# A sandstone tower: layers of rock, each a rough outline, narrowing as it goes up,
# with ledges and overhangs, a mesa cap and a grass top.
static func _tower(kit: MeshKit, cx: float, hx: float, hz: float, seed_value: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var layers: int = 17
	var sides: int = 10
	var base_noise: PackedFloat32Array = PackedFloat32Array()
	for j: int in sides:
		base_noise.append(0.9 + rng.randf() * 0.16)
	var tones: Array[Color] = [U.matte(SAND), U.matte(ORANGE_ROCK), U.matte(PALE), U.matte(TERRA), U.matte(DEEP), U.matte("#F2C88A"), U.matte(ORANGE_ROCK), U.matte("#D9A066")]
	var start: int = kit.size()
	var inward: float = 1.0 if cx < 0.0 else -1.0
	var weights: PackedFloat32Array = PackedFloat32Array()
	var wsum: float = 0.0
	for i0: int in layers:
		var w: float = 0.55 + rng.randf() * 1.1
		weights.append(w)
		wsum += w
	var lit: Array[Dictionary] = []
	var yy: float = 0.0
	for i: int in layers:
		var y0: float = yy
		yy += TOWER_H * weights[i] / wsum
		var y1: float = yy
		var t: float = float(i) / float(layers)
		var k: float = 1.12 - 0.34 * t + (rng.randf() - 0.5) * 0.2
		if i % 4 == 3:
			k += 0.1
		var outline: PackedVector2Array = PackedVector2Array()
		for j: int in sides:
			var a: float = TAU * (float(j) + 0.5) / float(sides)
			var f: float = base_noise[j] + (rng.randf() - 0.5) * 0.08
			var px: float = cos(a)
			var pz: float = sin(a)
			# Push the outline toward a box so the towers read as blocks of rock.
			var sx: float = signf(px) * pow(absf(px), 0.6)
			var sz: float = signf(pz) * pow(absf(pz), 0.6)
			var ox: float = cx + sx * hx * k * f * 1.15
			outline.append(Vector2(ox, sz * hz * k * f * 1.15))
		if y1 > 8.0 and y1 - y0 > 1.3:
			lit.append({"outline": outline, "y0": y0, "y1": y1, "i": i})
		kit.extrude(outline, y0, y1 - 0.02, U.tone(tones[(i * 5 + seed_value) % tones.size()], (rng.randf() - 0.5) * 0.3), Transform3D.IDENTITY, true)
	kit.shade_base_from(start, 0.0, 7.0, 0.6)
	_lights(kit, cx, lit)
	# The mesa cap, a darker slab that overhangs, and a green top.
	var cap: PackedVector2Array = PackedVector2Array()
	var top: PackedVector2Array = PackedVector2Array()
	for j: int in 12:
		var a2: float = TAU * (float(j) + 0.5) / 12.0
		var sx2: float = signf(cos(a2)) * pow(absf(cos(a2)), 0.5)
		var sz2: float = signf(sin(a2)) * pow(absf(sin(a2)), 0.5)
		cap.append(Vector2(cx + sx2 * hx * 0.95, sz2 * hz * 0.9))
		top.append(Vector2(cx + sx2 * hx * 0.88, sz2 * hz * 0.82))
	kit.extrude(cap, TOWER_H - 0.05, TOWER_H + 0.5, U.matte(DEEP), Transform3D.IDENTITY, false)
	kit.extrude(top, TOWER_H + 0.5, TOWER_H + 0.75, U.matte(GRASS), Transform3D.IDENTITY, true)
	# Green bushes on the ledges, and a small tree on the top.
	for i2: int in 6:
		var by: float = 4.0 + float(i2) * 6.5
		var bz: float = (-1.0 if i2 % 2 == 0 else 1.0) * (hz * 0.55)
		var bk: float = 1.12 - 0.34 * (by / TOWER_H)
		U.ball(kit, Vector3(cx + inward * hx * bk * 1.05, by, bz), 0.9, U.matte("#3FA34D") if i2 % 2 == 0 else U.matte("#63BF4B"), 8, 5, Vector3(1.3, 0.8, 1.3))
	# A wooden hut on the top with a flag.
	var hx2: float = cx + inward * 0.4
	var ytop: float = TOWER_H + 0.75
	if cx > 0.0:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(hx2 + 1.2, ytop + 0.8, -2.3)), Vector3(1.0, 0.8, 0.9), U.matte("#B5733C"), 0.04)
		kit.box(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), 0.0), Vector3(hx2 + 1.2, ytop + 1.75, -2.3)), Vector3(1.25, 0.12, 1.15), U.gloss(U.RED), 0.0)
		U.flag_pole(kit, Vector3(hx2 + 1.2, ytop + 1.8, -2.3), 2.6, U.metal(U.WARM), U.gloss(U.RED), U.gloss(U.SUN), Vector3.RIGHT, 1.6)
	else:
		U.flag_pole(kit, Vector3(hx2 - 1.0, ytop, 2.0), 3.4, U.metal(U.WARM), U.gloss(U.TEAL), U.gloss(U.SUN), Vector3.RIGHT, 1.7)


# The girder across the two towers, with the bearings the arms hang from.
# Lit mine windows on the faces of the rock and a lantern on some ledges. All glow faces, no lights.
static func _lights(kit: MeshKit, cx: float, lit: Array[Dictionary]) -> void:
	var frame: Color = U.matte("#2B1E1A")
	var wood: Color = U.matte("#B5733C")
	var n: int = 0
	for d: Dictionary in lit:
		var outline: PackedVector2Array = d["outline"] as PackedVector2Array
		var y0: float = float(d["y0"])
		var y1: float = float(d["y1"])
		var i: int = int(d["i"])
		var hh: float = minf(0.62, (y1 - y0) * 0.3)
		for pair: int in 2:
			if (i + pair) % 3 == 2:
				continue
			var ja: int = 1 + pair
			var va: Vector2 = outline[ja]
			var vb: Vector2 = outline[ja + 1]
			var m: Vector2 = (va + vb) * 0.5
			var e: Vector2 = (vb - va).normalized()
			var nrm: Vector2 = Vector2(-e.y, e.x)
			if nrm.dot(m - Vector2(cx, 0.0)) < 0.0:
				e = -e
				nrm = -nrm
			var xb: Vector3 = Vector3(e.x, 0.0, e.y)
			var zb: Vector3 = Vector3(nrm.x, 0.0, nrm.y)
			var basis: Basis = Basis(xb, Vector3.UP, zb)
			var ym: float = (y0 + y1) * 0.5
			var o: Vector3 = Vector3(m.x, ym, m.y) + zb * 0.05
			kit.box(Transform3D(basis, o), Vector3(0.55, hh + 0.12, 0.1), frame, 0.0)
			var warm: Color = U.glow(U.SUN) if (n % 2 == 0) else U.glow(U.ORANGE)
			kit.box(Transform3D(basis, o + zb * 0.07), Vector3(0.42, hh, 0.05), warm, 0.0)
			n += 1
		# A lantern on a short post at the ledge corner.
		if i % 3 == 0:
			var v: Vector2 = outline[2]
			var pos: Vector3 = Vector3(lerpf(v.x, cx, 0.1), y1 + 0.02, v.y * 0.9)
			U.tube(kit, pos, pos + Vector3(0.0, 0.55, 0.0), 0.05, 0.05, wood, 4, false)
			U.ball(kit, pos + Vector3(0.0, 0.75, 0.0), 0.22, U.glow(U.SUN), 6, 4)


static func _girder(kit: MeshKit) -> void:
	var blue: Color = U.gloss(U.ROYAL)
	var white: Color = U.gloss(U.WHITE)
	var gold: Color = U.metal(U.GOLD)
	var y: float = TOWER_H + 1.5
	for z: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(-16.5, y + 1.0, z * 1.1), Vector3(16.5, y + 1.0, z * 1.1), 0.26, 0.26, blue, 8, true)
		U.tube(kit, Vector3(-16.5, y - 1.0, z * 1.1), Vector3(16.5, y - 1.0, z * 1.1), 0.26, 0.26, blue, 8, true)
	for i: int in 22:
		var x0: float = -16.0 + 1.5 * float(i)
		var up: bool = i % 2 == 0
		for z2: float in [-1.0, 1.0]:
			U.tube(kit, Vector3(x0, y + (-1.0 if up else 1.0), z2 * 1.1), Vector3(x0 + 1.5, y + (1.0 if up else -1.0), z2 * 1.1), 0.1, 0.1, white, 5, false)
	for i2: int in 12:
		var xx: float = -16.0 + 3.0 * float(i2)
		U.tube(kit, Vector3(xx, y - 1.0, -1.1), Vector3(xx, y - 1.0, 1.1), 0.09, 0.09, white, 4, false)
		U.tube(kit, Vector3(xx, y + 1.0, -1.1), Vector3(xx, y + 1.0, 1.1), 0.09, 0.09, white, 4, false)
	# Bearings under the girder where the two arms hang.
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.9, PIVOT_Y + 0.7, 0.0)), Vector3(0.7, 0.9, 1.6), blue, 0.08)
		U.tube(kit, Vector3(sx * 0.9, PIVOT_Y, -2.0), Vector3(sx * 0.9, PIVOT_Y, 2.0), 0.5, 0.5, gold, 10, true)
	# Gold medallions on both faces and lamps at the ends.
	for sz: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(0.0, y, sz * 1.42), Vector3(0.0, y, sz * 1.5), 1.3, 1.3, gold, 14, true)
		U.star(kit, Vector3(0.0, y, sz * 1.58), 1.0, 0.45, 0.14, U.glow(U.SUN), 0.0 if sz > 0.0 else PI)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	for sz2: float in [-1.0, 1.0]:
		U.bulb_row(kit, Vector3(-14.0, y + 1.25, sz2 * 1.4), Vector3(14.0, y + 1.25, sz2 * 1.4), 22, 0.1, cols)
	for sx2: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(sx2 * 16.6, y, 0.0), 0.55, gold, 8, 5)
		U.ball(kit, Vector3(sx2 * 16.6, y + 1.0, 0.0), 0.3, U.glow(U.SUN), 6, 4)


# Ledges where the bridge meets each tower, and stairs of rock below.
static func _ledges(kit: MeshKit) -> void:
	var wood: Color = U.matte("#B5733C")
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 11.2, BRIDGE_Y - 0.35, BRIDGE_Z)), Vector3(1.4, 0.3, 1.5), U.matte(DEEP), 0.04)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 10.7, BRIDGE_Y - 0.02, BRIDGE_Z)), Vector3(0.9, 0.05, 1.3), wood, 0.0)
		# Posts and a lamp at each end of the bridge.
		for sz: float in [-1.0, 1.0]:
			U.tube(kit, Vector3(sx * 10.2, BRIDGE_Y, BRIDGE_Z + sz * 1.3), Vector3(sx * 10.2, BRIDGE_Y + 1.9, BRIDGE_Z + sz * 1.3), 0.13, 0.11, wood, 6, true)
		U.ball(kit, Vector3(sx * 10.2, BRIDGE_Y + 2.1, BRIDGE_Z + 1.3), 0.26, U.glow(U.SUN), 7, 4)
		U.ball(kit, Vector3(sx * 10.2, BRIDGE_Y + 2.1, BRIDGE_Z - 1.3), 0.26, U.glow(U.SUN), 7, 4)
		# A rock stair from the ground to the ledge, cut into the bank.
		for k: int in 6:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * (7.4 + 0.45 * float(k)), 0.7 + (BRIDGE_Y - 1.0) * float(k + 1) / 6.0, BRIDGE_Z + 2.4)), Vector3(0.6, 0.15, 0.7), U.matte(PALE), 0.0)


static func _front(kit: MeshKit) -> void:
	var wood: Color = U.matte("#B5733C")
	var wood_d: Color = U.tone(wood, -0.2)
	# A footbridge over the river at the front.
	for i: int in 14:
		var x: float = -4.2 + 0.6 * float(i)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(x + 0.3, 1.0, 6.0)), Vector3(0.28, 0.05, 1.0), wood if i % 2 == 0 else wood_d, 0.0)
	for sz: float in [-1.0, 1.0]:
		U.railing(kit, Vector3(-4.2, 1.05, 6.0 + sz * 1.0), Vector3(4.2, 1.05, 6.0 + sz * 1.0), 0.9, wood_d, U.gloss(U.WHITE), 1.4)
	for sx: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 4.0, 0.5, 6.0 + sz2 * 0.9)), Vector3(0.18, 0.55, 0.18), wood_d, 0.0)
	# A booth and a sign on the front, and lamps.
	U.booth(kit, Vector3(10.0, 0.4, 7.6), -0.4, U.gloss(U.ROYAL), U.gloss(U.RED), U.gloss(U.WHITE), U.glass(U.SKY), U.glow(U.SUN))
	U.sign_board(kit, Vector3(-9.0, 0.4, 7.8), 0.0, 3.4, 0.9, U.matte(U.NAVY), U.metal(U.GOLD), U.glow(U.SUN), wood)
	U.star(kit, Vector3(-9.0, 0.4 + 1.62, 7.9), 0.45, 0.2, 0.08, U.glow(U.SUN), 0.0)
	for x2: float in [-6.0, 6.0]:
		U.lamp(kit, Vector3(x2, 0.2, 8.6), 2.6, wood_d, U.glow(U.SUN))


static func _rocks(kit: MeshKit) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	for i: int in 9:
		var z: float = -8.5 + rng.randf() * 17.0
		var x: float = _river_x(z) + (rng.randf() - 0.5) * 3.2
		var r: float = 0.35 + rng.randf() * 0.5
		N.rock(kit, Vector3(x, 0.25 + r * 0.3, z), r, Vector3(1.2, 0.7, 1.0), U.matte("#B7A28C") if i % 2 == 0 else U.matte("#8E7B6A"), 100 + i)
	for i2: int in 10:
		var sgn: float = -1.0 if i2 % 2 == 0 else 1.0
		var x2: float = sgn * (5.2 + rng.randf() * 4.5)
		var z2: float = -9.0 + rng.randf() * 18.0
		if absf(z2 - BRIDGE_Z) < 2.8 and absf(x2) > 7.0:
			continue
		var r2: float = 0.6 + rng.randf() * 0.9
		N.rock(kit, Vector3(x2, _height(x2, z2) + r2 * 0.25, z2), r2, Vector3(1.3, 0.8, 1.1), U.matte(ORANGE_ROCK) if i2 % 3 != 0 else U.matte(TERRA), 200 + i2)
	for i3: int in 7:
		var x3: float = (-1.0 if i3 % 2 == 0 else 1.0) * (4.6 + rng.randf() * 5.0)
		var z3: float = 5.0 + rng.randf() * 4.0
		if absf(x3) > 8.5 and z3 > 8.0:
			continue
		U.ball(kit, Vector3(x3, _height(x3, z3) + 0.4, z3), 0.55, U.matte("#3FA34D") if i3 % 2 == 0 else U.matte("#63BF4B"), 8, 5, Vector3(1.3, 0.85, 1.3))


# ---------------------------------------------------------------- moving parts

# The arms: two bars from the bearings down to the gondola's hinges, with rungs
# and zigzag bracing, and chasing bulbs.
static func _arms(kit: MeshKit) -> void:
	var steel: Color = U.metal(U.WARM)
	var blue: Color = U.gloss(U.ROYAL)
	var white: Color = U.gloss(U.WHITE)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	for sx: float in [-1.0, 1.0]:
		var top: Vector3 = Vector3(sx * 0.9, 0.0, 0.0)
		var low: Vector3 = Vector3(sx * HINGE_X, -ARM, 0.0)
		U.tube(kit, top, low, 0.36, 0.3, blue, 8, true)
		# Rungs and zigzag braces between the bar and a second, thinner bar.
		var steps: int = 9
		for k: int in steps:
			var t0: float = float(k) / float(steps)
			var t1: float = float(k + 1) / float(steps)
			var a: Vector3 = top.lerp(low, t0)
			var b: Vector3 = top.lerp(low, t1)
			U.tube(kit, a + Vector3(0.0, 0.0, -0.9), b + Vector3(0.0, 0.0, 0.9) if k % 2 == 0 else b + Vector3(0.0, 0.0, -0.9), 0.08, 0.08, white, 4, false)
		for k2: int in 8:
			var t: float = (float(k2) + 0.5) / 8.0
			var p: Vector3 = top.lerp(low, t)
			U.tube(kit, p + Vector3(0.0, 0.0, -0.9), p + Vector3(0.0, 0.0, 0.9), 0.1, 0.1, steel, 5, false)
			U.bulb(kit, p + Vector3(0.0, 0.0, 0.95), 0.11, cols[k2 % 2])
			U.bulb(kit, p + Vector3(0.0, 0.0, -0.95), 0.11, cols[(k2 + 1) % 2])
		for z2: float in [-0.9, 0.9]:
			U.tube(kit, top + Vector3(0.0, 0.0, z2), low + Vector3(0.0, 0.0, z2), 0.14, 0.12, steel, 6, false)
		U.ball(kit, low, 0.5, U.metal(U.GOLD), 8, 5)
		U.ball(kit, top, 0.45, U.metal(U.GOLD), 8, 5)
	for y: float in [-5.0, -14.0, -22.0]:
		var t2: float = -y / ARM
		U.tube(kit, Vector3(-0.9 - (HINGE_X - 0.9) * t2, y, 0.0), Vector3(0.9 + (HINGE_X - 0.9) * t2, y, 0.0), 0.1, 0.1, steel, 5, false)


# The gondola: a long capsule hull, seats on both sides, rails and lamps.
static func _gondola(kit: MeshKit, xfs: Array[Transform3D]) -> void:
	var wood: Color = U.matte("#C2692E")
	var wood_d: Color = U.matte("#7A3F1E")
	var sun: Color = U.gloss(U.SUN)
	var gold: Color = U.metal(U.GOLD)
	var red: Color = U.gloss(U.RED)
	var white: Color = U.gloss(U.WHITE)
	# A canyon raft: a flat hull of planks with pointed ends, a dark keel and a white gunwale band.
	var keel: PackedVector2Array = _raft_outline(7.0, 1.5, 1.0)
	var deck: PackedVector2Array = _raft_outline(8.0, 2.4, 1.3)
	var band: PackedVector2Array = _raft_outline(8.15, 2.5, 1.35)
	kit.extrude(keel, -3.55, -3.15, wood_d, Transform3D.IDENTITY, true)
	kit.extrude(deck, -3.15, -2.2, wood, Transform3D.IDENTITY, true)
	kit.extrude(band, -2.2, -2.05, white, Transform3D.IDENTITY, true)
	# Plank lines along the hull sides and across the deck ends.
	for sgn0: float in [-1.0, 1.0]:
		for k: int in 6:
			var x0: float = -6.6 + 2.6 * float(k)
			kit.box(Transform3D(Basis.IDENTITY, Vector3(x0, -2.65, sgn0 * 2.42)), Vector3(1.28, 0.42, 0.04), sun if k % 2 == 0 else red, 0.0)
	# Hinge pins, and a lit post at each end with a carved curl on top.
	for sx: float in [-1.0, 1.0]:
		U.tube(kit, Vector3(sx * 6.5, 0.0, 0.0), Vector3(sx * 7.3, 0.0, 0.0), 0.35, 0.35, gold, 8, true)
		U.tube(kit, Vector3(sx * 6.9, 0.0, 0.0), Vector3(sx * 6.9, -2.0, 0.0), 0.2, 0.2, U.metal(U.WARM), 6, false)
		var base: Vector3 = Vector3(sx * 8.0, -2.1, 0.0)
		U.tube(kit, base, base + Vector3(sx * 0.6, 1.6, 0.0), 0.22, 0.16, wood_d, 6, true)
		U.torus(kit, Transform3D(Basis(Vector3.BACK, PI * 0.5), base + Vector3(sx * 0.9, 1.9, 0.0)), 0.45, 0.12, gold, 10, 4)
		U.ball(kit, base + Vector3(sx * 0.6, 1.9, 0.0), 0.34, U.glow(U.CORAL), 8, 5)
	# Rails, footboards, life rings on both long sides, a lamp row along the rim.
	for sgn: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -3.1, sgn * 2.2)), Vector3(7.0, 0.07, 0.4), U.matte("#B5733C"), 0.0)
		U.tube(kit, Vector3(-7.0, -1.2, sgn * 2.5), Vector3(7.0, -1.2, sgn * 2.5), 0.06, 0.06, gold, 5, false)
		for i: int in 9:
			var x: float = -7.0 + 1.75 * float(i)
			U.tube(kit, Vector3(x, -2.1, sgn * 2.5), Vector3(x, -1.2, sgn * 2.5), 0.07, 0.07, gold, 4, false)
		for r: int in 3:
			var rx: float = -4.6 + 4.6 * float(r)
			U.torus(kit, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(rx, -2.6, sgn * 2.55)), 0.55, 0.17, red if r % 2 == 0 else white, 12, 4)
	var cols: Array[Color] = [U.glow(U.SUN), U.glow(U.CORAL)]
	U.bulb_row(kit, Vector3(-7.0, -2.0, 2.6), Vector3(7.0, -2.0, 2.6), 16, 0.1, cols)
	U.bulb_row(kit, Vector3(-7.0, -2.0, -2.6), Vector3(7.0, -2.0, -2.6), 16, 0.1, cols)
	N.draw_seats(kit, xfs, white, U.gloss(U.SUN), gold, 0.62)


static func _raft_outline(half_len: float, half_wid: float, point: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = 10
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		var ca: float = cos(a)
		var sa: float = sin(a)
		var x: float = half_len * signf(ca) * pow(absf(ca), 0.55)
		var z: float = half_wid * signf(sa) * pow(absf(sa), 0.45)
		out.append(Vector2(x, z))
	return out


# The rope bridge: planks along a sagging line, two hand ropes with hangers,
# in the bridge part frame (the axis along X at deck level).
static func _bridge(kit: MeshKit) -> void:
	var wood: Color = U.matte("#B5733C")
	var wood_d: Color = U.tone(wood, -0.22)
	var rope: Color = U.matte("#E8D3A8")
	var half: float = 10.2
	var sag: float = 1.5
	var count: int = 34
	for i: int in count:
		var x: float = -half + (2.0 * half) * (float(i) + 0.5) / float(count)
		var u: float = x / half
		var y: float = -sag * (1.0 - u * u)
		var slope: float = atan2(sag * 2.0 * u / half, 1.0)
		kit.box(Transform3D(Basis(Vector3(0.0, 0.0, 1.0), slope), Vector3(x, y, 0.0)), Vector3(0.28, 0.05, 1.05), wood if i % 2 == 0 else wood_d, 0.0)
	for sz: float in [-1.0, 1.0]:
		var rail_prev: Vector3 = Vector3.ZERO
		var low_prev: Vector3 = Vector3.ZERO
		for i2: int in 13:
			var x2: float = -half + (2.0 * half) * float(i2) / 12.0
			var u2: float = x2 / half
			var y2: float = -sag * (1.0 - u2 * u2)
			var rp: Vector3 = Vector3(x2, y2 + 1.15, sz * 1.1)
			var lp: Vector3 = Vector3(x2, y2 + 0.05, sz * 1.1)
			if i2 > 0:
				U.tube(kit, rail_prev, rp, 0.05, 0.05, rope, 5, false)
				U.tube(kit, low_prev, lp, 0.04, 0.04, rope, 4, false)
			if i2 % 2 == 0:
				U.tube(kit, lp, rp, 0.035, 0.035, rope, 4, false)
				if i2 % 4 == 0:
					U.bulb(kit, rp + Vector3(0.0, 0.14, 0.0), 0.09, U.glow(U.SUN))
			rail_prev = rp
			low_prev = lp


static func _fish(kit: MeshKit) -> void:
	var gold: Color = U.gloss(U.ORANGE)
	U.ball(kit, Vector3.ZERO, 0.4, gold, 8, 5, Vector3(0.75, 0.7, 1.7))
	kit.tri_flat(Vector3(0.0, 0.0, 0.55), Vector3(0.0, 0.4, 1.05), Vector3(0.0, -0.4, 1.05), U.gloss(U.SUN), Vector3.RIGHT)
	kit.tri_flat(Vector3(0.0, 0.0, 0.55), Vector3(0.0, 0.4, 1.05), Vector3(0.0, -0.4, 1.05), U.gloss(U.SUN), Vector3.LEFT)
	kit.tri_flat(Vector3(0.0, 0.25, -0.3), Vector3(0.0, 0.5, 0.1), Vector3(0.0, 0.25, 0.3), U.gloss(U.RED), Vector3.RIGHT)
	kit.tri_flat(Vector3(0.0, 0.25, -0.3), Vector3(0.0, 0.5, 0.1), Vector3(0.0, 0.25, 0.3), U.gloss(U.RED), Vector3.LEFT)
	for s: float in [-1.0, 1.0]:
		U.ball(kit, Vector3(s * 0.2, 0.1, -0.55), 0.1, U.matte(U.WHITE), 5, 3)
		U.ball(kit, Vector3(s * 0.25, 0.1, -0.6), 0.05, U.matte(U.NAVY), 4, 3)


# The sun on the girder: a gold disc with rays, turning on a pole.
static func _sun(kit: MeshKit) -> void:
	var gold: Color = U.metal(U.GOLD)
	U.tube(kit, Vector3(0.0, -1.4, 0.0), Vector3(0.0, 0.0, 0.0), 0.12, 0.12, gold, 6, false)
	U.ball(kit, Vector3(0.0, 0.2, 0.0), 0.5, U.glow(U.SUN), 9, 6)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var base: Vector3 = Vector3(0.0, 0.2, 0.0) + dir * 0.4
		var tip: Vector3 = Vector3(0.0, 0.2, 0.0) + dir * (1.7 if i % 2 == 0 else 1.2)
		kit.tri_flat(base + side * 0.28, base - side * 0.28, tip, U.glow(U.SUN) if i % 2 == 0 else U.glow(U.ORANGE), Vector3.UP)
		kit.tri_flat(base + side * 0.28, base - side * 0.28, tip, U.glow(U.SUN) if i % 2 == 0 else U.glow(U.ORANGE), Vector3.DOWN)


# A little camp at the front by the river: tents, a fire, barrels, a dock and cactus.
static func _camp(kit: MeshKit) -> void:
	var canvas: Array[Color] = [U.gloss(U.RED), U.gloss(U.SUN)]
	var wood: Color = U.matte("#B5733C")
	var wood_d: Color = U.tone(wood, -0.25)
	for i: int in 2:
		var tx: float = -15.5 + 3.4 * float(i)
		var tz: float = 8.0 - 0.8 * float(i)
		var at: Vector3 = Vector3(tx, _height(tx, tz), tz)
		kit.cylinder(at, at + Vector3(0.0, 2.4, 0.0), 1.9, 0.08, 6, canvas[i], true, false)
		kit.cylinder(at + Vector3(0.0, 0.01, 0.0), at + Vector3(0.0, 0.02, 0.0), 1.9, 1.9, 6, U.matte(DEEP), true, false)
		U.ball(kit, at + Vector3(0.0, 2.5, 0.0), 0.16, U.glow(U.SUN), 6, 4)
		kit.box(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.6, 1.7)), Vector3(0.42, 0.6, 0.04), U.matte(U.NAVY), 0.0)
	# A campfire with stones round it.
	var fire: Vector3 = Vector3(-8.2, _height(-8.2, 7.6), 7.6)
	for k: int in 7:
		var a: float = TAU * float(k) / 7.0
		N.rock(kit, fire + Vector3(cos(a) * 0.9, 0.12, sin(a) * 0.9), 0.28, Vector3(1.2, 0.8, 1.0), U.matte("#8E7B6A"), 30 + k, 0.2)
	for k2: int in 3:
		var a2: float = float(k2) * 2.1
		N.plume(kit, fire + Vector3(cos(a2) * 0.2, 0.2, sin(a2) * 0.2), Vector3(cos(a2) * 0.2, 1.0, sin(a2) * 0.2), Vector3(cos(a2), 0.0, sin(a2)), 1.5 - 0.25 * float(k2), 0.5, 0.45, Vector3(-sin(a2), 0.0, cos(a2)), Vector3(cos(a2), 0.0, sin(a2)), U.glow(U.ORANGE) if k2 != 2 else U.glow(U.SUN), U.glow(U.SUN), 2, 4, 0.08)
	for k3: int in 3:
		var ca: float = 0.3 + float(k3) * 2.1
		U.tube(kit, fire + Vector3(cos(ca) * 1.0, 0.0, sin(ca) * 1.0), fire + Vector3(-cos(ca) * 0.1, 0.5, -sin(ca) * 0.1), 0.1, 0.1, wood_d, 5, false)
	# Barrels and crates.
	for k4: int in 4:
		var bp: Vector3 = Vector3(13.4 + 0.9 * float(k4 % 2), 0.0, 8.2 + 0.9 * float(k4 / 2))
		bp.y = _height(bp.x, bp.z)
		kit.cylinder(bp, bp + Vector3(0.0, 1.0, 0.0), 0.45, 0.45, 8, wood, true, true)
		U.torus(kit, Transform3D(Basis.IDENTITY, bp + Vector3(0.0, 0.3, 0.0)), 0.46, 0.04, U.metal(U.WARM), 8, 4)
		U.torus(kit, Transform3D(Basis.IDENTITY, bp + Vector3(0.0, 0.75, 0.0)), 0.46, 0.04, U.metal(U.WARM), 8, 4)
	kit.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(16.2, _height(16.2, 8.4) + 0.45, 8.4)), Vector3(0.5, 0.45, 0.5), wood, 0.03)
	kit.box(Transform3D(Basis(Vector3.UP, 0.6), Vector3(16.3, _height(16.3, 8.4) + 1.35, 8.3)), Vector3(0.4, 0.4, 0.4), wood_d, 0.03)
	# A wooden dock into the river and a boat tied to it.
	N.planks(kit, _river_x(-7.0), -9.0, -5.2, 0.55, 1.6, wood, wood_d)
	for k5: int in 3:
		var dz: float = -8.6 + 1.6 * float(k5)
		for sx: float in [-0.8, 0.8]:
			U.tube(kit, Vector3(_river_x(-7.0) + sx, 0.0, dz), Vector3(_river_x(-7.0) + sx, 0.7, dz), 0.1, 0.1, wood_d, 5, true)
	U.ball(kit, Vector3(_river_x(-7.0) + 0.8, 1.0, -5.2), 0.2, U.glow(U.SUN), 6, 4)
	# Cactus.
	for k6: int in 5:
		var cx: float = (-1.0 if k6 % 2 == 0 else 1.0) * (6.5 + 1.6 * float(k6))
		var cz: float = -7.5 + 1.2 * float(k6 % 3)
		var cp: Vector3 = Vector3(cx, _height(cx, cz), cz)
		U.tube(kit, cp, cp + Vector3(0.0, 1.8, 0.0), 0.22, 0.2, U.matte("#3FA34D"), 6, true)
		U.ball(kit, cp + Vector3(0.0, 1.8, 0.0), 0.2, U.matte("#3FA34D"), 6, 4)
		U.tube(kit, cp + Vector3(0.0, 0.9, 0.0), cp + Vector3(0.5, 1.0, 0.0), 0.12, 0.12, U.matte("#3FA34D"), 5, true)
		U.tube(kit, cp + Vector3(0.5, 1.0, 0.0), cp + Vector3(0.5, 1.5, 0.0), 0.12, 0.1, U.matte("#3FA34D"), 5, true)
		kit.sphere(cp + Vector3(0.0, 2.05, 0.0), 0.1, U.matte(U.PINK), 5, 3, true)
	# A mine door at the foot of each tower with rails running out.
	for sx2: float in [-1.0, 1.0]:
		var dx: float = sx2 * (TOWER_X - 2.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(dx, 1.3, 6.0)), Vector3(0.9, 1.3, 0.14), U.matte("#2B1E1A"), 0.0)
		for sz: float in [-1.0, 1.0]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(dx + sz * 1.05, 1.3, 6.1)), Vector3(0.14, 1.4, 0.18), wood_d, 0.02)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(dx, 2.75, 6.1)), Vector3(1.3, 0.14, 0.18), wood_d, 0.02)
		U.ball(kit, Vector3(dx, 2.95, 6.2), 0.2, U.glow(U.SUN), 6, 4)
		for sz2: float in [-0.5, 0.5]:
			U.tube(kit, Vector3(dx + sz2, 0.12, 6.2), Vector3(dx + sz2, 0.12, 8.0), 0.04, 0.04, U.metal(U.WARM), 4, false)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(dx, 0.55, 7.2)), Vector3(0.5, 0.25, 0.6), U.metal(U.WARM), 0.04)
		U.ball(kit, Vector3(dx, 0.95, 7.2), 0.25, U.glow(U.ORANGE), 6, 4)
