# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Hedge maze, 5 by 5 tiles, walk through. Greens with pink blossom, sun yellow
## and magenta, white and gold. Trimmed hedges with a lighter cap and flower
## dots, topiary balls on the posts, a rose arch at the gate, a gold flag arch
## at the exit and a little gazebo in the middle. The layout comes from the
## seed (a backtracker on an n by n grid). No seats.

const CELL: float = 4.0


static func build(seed_value: int, n: int) -> ModelResult:
	var result: ModelResult = ContentUtil.new_result()
	var kit: MeshKit = MeshKit.new()
	var half: float = float(n) * CELL * 0.5
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	_ground(kit, half)
	var east_open: Array[bool] = []
	var south_open: Array[bool] = []
	east_open.resize(n * n)
	south_open.resize(n * n)
	var seen: Array[bool] = []
	seen.resize(n * n)
	var stack: Array[int] = [0]
	seen[0] = true
	while not stack.is_empty():
		var cur: int = stack[stack.size() - 1]
		var cx: int = cur % n
		var cy: int = cur / n
		var options: Array[int] = []
		if cx + 1 < n and not seen[cur + 1]:
			options.append(0)
		if cy + 1 < n and not seen[cur + n]:
			options.append(1)
		if cx > 0 and not seen[cur - 1]:
			options.append(2)
		if cy > 0 and not seen[cur - n]:
			options.append(3)
		if options.is_empty():
			stack.pop_back()
			continue
		var pick: int = options[rng.randi_range(0, options.size() - 1)]
		var nxt: int = cur
		match pick:
			0:
				east_open[cur] = true
				nxt = cur + 1
			1:
				south_open[cur] = true
				nxt = cur + n
			2:
				east_open[cur - 1] = true
				nxt = cur - 1
			_:
				south_open[cur - n] = true
				nxt = cur - n
		seen[nxt] = true
		stack.append(nxt)
	var gate: int = n / 2
	var flower_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	flower_rng.seed = seed_value + 77
	for i: int in n + 1:
		for j: int in n:
			var wall_x: bool = true
			if i == 0 and j == gate:
				wall_x = false
			elif i == n and j == gate:
				wall_x = false
			elif i > 0 and i < n and south_open[(i - 1) * n + j]:
				wall_x = false
			if wall_x:
				_hedge(kit, Vector3(-half + float(j) * CELL, 0.0, -half + float(i) * CELL), Vector3(-half + float(j + 1) * CELL, 0.0, -half + float(i) * CELL), flower_rng)
			var wall_z: bool = true
			if i > 0 and i < n and east_open[j * n + (i - 1)]:
				wall_z = false
			if wall_z:
				_hedge(kit, Vector3(-half + float(i) * CELL, 0.0, -half + float(j) * CELL), Vector3(-half + float(i) * CELL, 0.0, -half + float(j + 1) * CELL), flower_rng)
	# Topiary balls on every post of the grid.
	for i2: int in n + 1:
		for j2: int in n + 1:
			var p: Vector3 = Vector3(-half + float(i2) * CELL, 0.0, -half + float(j2) * CELL)
			var tone: String = "leaf2" if (i2 + j2) % 2 == 0 else "emerald"
			kit.sphere(p + Vector3(0.0, 2.55, 0.0), 0.68, GentleUtil.gl(tone), 6, 4, true)
	_gazebo(kit, Vector3(0.0, 0.1, 0.0) + Vector3(0.0, 0.0, 0.0) if n % 2 == 1 else Vector3(0.0, 0.1, 0.0))
	_gate_arch(kit, Vector3(float(gate) * CELL - half + CELL * 0.5, 0.1, half), 1.0, "blossom", "pink")
	_gate_arch(kit, Vector3(float(gate) * CELL - half + CELL * 0.5, 0.1, -half), -1.0, "yellow", "gold")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_lollipop(kit, Vector3(sx * (half + 0.0), 0.1, sz * (half + 0.0)) * 1.0 + Vector3(sx * 0.0, 0.0, 0.0))
	_landmark(kit, half)
	_garden(kit, half, n)
	_border(kit, half)
	# A bright whirligig on top of the pole, so the maze is seen turning from far.
	var rotor: MeshKit = MeshKit.new()
	_rotor(rotor)
	var rotor_i: int = ContentUtil.add_part(result, rotor, Transform3D(Basis.IDENTITY, Vector3(0.0, 10.7, 0.0)), -1, "spin", Vector3.UP, 1.4, 0.0, 0.0)
	result.parts[rotor_i]["idle"] = 0.6
	# Fireflies drifting over the paths. They keep going while the maze is open.
	for q: int in 3:
		var ff: MeshKit = MeshKit.new()
		for k: int in 6:
			var fa: float = TAU * float(k) / 6.0 + float(q)
			GentleUtil.bulb(ff, Vector3(cos(fa) * 2.2, 0.35 * sin(float(k) * 2.1), sin(fa) * 2.2), 0.13, GentleUtil.gw("lime" if k % 2 == 0 else "yellow"))
		var fi: int = ContentUtil.add_part(result, ff, Transform3D(Basis.IDENTITY, Vector3(-half * 0.45 + float(q) * half * 0.45, 2.6, half * 0.4 - float(q) * half * 0.35)), -1, "spin" if q % 2 == 0 else "bob", Vector3.UP, 0.15 + 0.05 * float(q), 0.0 if q % 2 == 0 else 0.5, float(q) * 0.3)
		result.parts[fi]["idle"] = 1.0
	return ContentUtil.finish(result, kit)


## A tall striped pole in the middle with a glowing lantern and flags, and
## strings of bunting down to the four corners, so the maze is seen from far.
static func _landmark(kit: MeshKit, half: float) -> void:
	var top: float = 9.0
	for k: int in 9:
		var y0: float = 0.1 + (top - 0.1) * float(k) / 9.0
		var y1: float = 0.1 + (top - 0.1) * float(k + 1) / 9.0
		kit.cylinder(Vector3(0.0, y0, 0.0), Vector3(0.0, y1, 0.0), 0.2, 0.2, 6, GentleUtil.gl("white") if k % 2 == 0 else GentleUtil.gl("magenta"), false, false)
	kit.sphere(Vector3(0.0, top + 0.5, 0.0), 0.55, GentleUtil.gw("yellow"), 8, 5, true)
	GentleUtil.flag_pole(kit, Vector3(0.0, top + 1.0, 0.0), 2.6, Vector3(1.0, 0.0, 0.0), GentleUtil.c("magenta"), GentleUtil.mt("gold"))
	var cols: Array[Color] = [GentleUtil.c("magenta"), GentleUtil.c("white"), GentleUtil.c("yellow"), GentleUtil.c("blossom")]
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			GentleUtil.bunting(kit, Vector3(0.0, top - 0.3, 0.0), Vector3(sx * (half - 0.5), 3.6, sz * (half - 0.5)), 12, 0.9, 0.4, cols)


# Lanterns in the ways, a fountain, topiary animals, flower beds and a lookout.
static func _garden(kit: MeshKit, half: float, n: int) -> void:
	var special: Array[Vector2i] = [Vector2i(1, 1), Vector2i(n - 2, 1), Vector2i(1, n - 2), Vector2i(n / 2, n / 2), Vector2i(n / 2, n - 1)]
	for i: int in n:
		for j: int in n:
			var c: Vector3 = Vector3(-half + (float(i) + 0.5) * CELL, 0.1, -half + (float(j) + 0.5) * CELL)
			if Vector2i(i, j) in special:
				continue
			# A lantern post with a glowing glass, and a ring of flowers at its foot.
			GentleUtil.rod(kit, c, c + Vector3(0.0, 1.5, 0.0), 0.06, GentleUtil.mt("gold"), 4)
			kit.sphere(c + Vector3(0.0, 1.75, 0.0), 0.3, GentleUtil.gw(["yellow", "pink", "mint", "sky"][(i + j) % 4]), 6, 3, true)
			var fl: Array[String] = ["blossom", "yellow", "white", "coral"]
			for k: int in 4:
				var a: float = TAU * float(k) / 4.0 + float(i)
				kit.sphere(c + Vector3(cos(a) * 0.5, 0.2, sin(a) * 0.5), 0.17, GentleUtil.c(fl[(k + i + j) % 4]), 4, 2, true)
	var rc: Vector3 = Vector3(-half + 1.5 * CELL, 0.1, -half + 1.5 * CELL)
	_rabbit(kit, rc, 0.8)
	_swan(kit, Vector3(-half + (float(n - 2) + 0.5) * CELL, 0.1, -half + 1.5 * CELL), -0.6)
	_giraffe(kit, Vector3(-half + 1.5 * CELL, 0.1, -half + (float(n - 2) + 0.5) * CELL), 0.5)
	_fountain(kit, Vector3(0.0, 0.1, half - 0.5 * CELL))
	_lookout(kit)


static func _leafy(i: int) -> Color:
	return GentleUtil.gl("leaf2") if i % 2 == 0 else GentleUtil.gl("emerald")


static func _rabbit(kit: MeshKit, c: Vector3, yaw: float) -> void:
	var start: int = kit.size()
	kit.cylinder(c, c + Vector3(0.0, 0.5, 0.0), 0.8, 0.7, 8, GentleUtil.gl("stone"), true, true)
	kit.sphere(c + Vector3(0.0, 1.5, 0.0), 0.95, _leafy(0), 8, 5, true, Vector3(1.0, 0.95, 1.2))
	kit.sphere(c + Vector3(0.0, 2.65, 0.55), 0.6, _leafy(1), 8, 5, true)
	for s: float in [-1.0, 1.0]:
		kit.sphere(c + Vector3(s * 0.28, 3.85, 0.4), 0.2, _leafy(0), 6, 4, true, Vector3(0.8, 3.0, 0.8), Basis(Vector3.BACK, -s * 0.15))
		kit.sphere(c + Vector3(s * 0.28, 3.8, 0.5), 0.1, GentleUtil.c("blush"), 5, 3, true, Vector3(0.6, 2.8, 0.5))
		kit.sphere(c + Vector3(s * 0.25, 2.8, 1.05), 0.09, GentleUtil.gw("yellow"), 4, 2, true)
	kit.sphere(c + Vector3(0.0, 2.55, 1.1), 0.12, GentleUtil.c("pink"), 4, 2, true)
	kit.sphere(c + Vector3(0.0, 1.55, -1.1), 0.4, GentleUtil.gl("white"), 6, 4, true)
	kit.transform_from(start, Transform3D(Basis(Vector3.UP, yaw), c - Basis(Vector3.UP, yaw) * c))


static func _swan(kit: MeshKit, c: Vector3, yaw: float) -> void:
	var start: int = kit.size()
	kit.cylinder(c, c + Vector3(0.0, 0.5, 0.0), 0.9, 0.8, 8, GentleUtil.gl("stone"), true, true)
	kit.sphere(c + Vector3(0.0, 1.4, 0.0), 0.9, GentleUtil.gl("white"), 8, 5, true, Vector3(0.9, 0.8, 1.5))
	for s: float in [-1.0, 1.0]:
		kit.sphere(c + Vector3(s * 0.75, 1.9, -0.2), 0.5, GentleUtil.gl("white"), 6, 3, true, Vector3(0.35, 0.8, 1.4), Basis(Vector3.BACK, s * 0.35))
	var pts: Array[Vector3] = [Vector3(0.0, 1.6, 1.0), Vector3(0.0, 2.2, 1.6), Vector3(0.0, 3.1, 1.6), Vector3(0.0, 3.7, 1.2), Vector3(0.0, 3.8, 0.9)]
	for k: int in pts.size() - 1:
		kit.cylinder(c + pts[k], c + pts[k + 1], 0.3 - 0.04 * float(k), 0.3 - 0.04 * float(k + 1), 6, GentleUtil.gl("white"), false, true)
		kit.sphere(c + pts[k + 1], 0.3 - 0.04 * float(k + 1), GentleUtil.gl("white"), 5, 3, true)
	kit.sphere(c + Vector3(0.0, 3.85, 0.85), 0.28, GentleUtil.gl("white"), 6, 4, true)
	kit.cylinder(c + Vector3(0.0, 3.82, 1.0), c + Vector3(0.0, 3.7, 1.5), 0.12, 0.04, 5, GentleUtil.gl("orange"), false, true)
	for s2: float in [-1.0, 1.0]:
		kit.sphere(c + Vector3(s2 * 0.15, 3.95, 0.95), 0.06, GentleUtil.gw("navy"), 4, 2, true)
	kit.transform_from(start, Transform3D(Basis(Vector3.UP, yaw), c - Basis(Vector3.UP, yaw) * c))


static func _giraffe(kit: MeshKit, c: Vector3, yaw: float) -> void:
	var start: int = kit.size()
	var body: Color = GentleUtil.gl("lime")
	kit.sphere(c + Vector3(0.0, 2.2, 0.0), 0.8, body, 8, 5, true, Vector3(0.8, 0.9, 1.7))
	for sx: float in [-0.35, 0.35]:
		for sz: float in [-0.9, 0.9]:
			kit.cylinder(c + Vector3(sx, 0.0, sz), c + Vector3(sx, 1.9, sz), 0.15, 0.12, 5, body, true, true)
	kit.cylinder(c + Vector3(0.0, 2.5, 0.9), c + Vector3(0.0, 4.6, 1.5), 0.3, 0.2, 7, body, false, true)
	kit.sphere(c + Vector3(0.0, 4.7, 1.65), 0.38, body, 7, 4, true, Vector3(0.9, 0.9, 1.3))
	for s: float in [-1.0, 1.0]:
		kit.cylinder(c + Vector3(s * 0.15, 5.0, 1.5), c + Vector3(s * 0.15, 5.45, 1.5), 0.04, 0.04, 4, GentleUtil.gl("wood_dark"), false, true)
		kit.sphere(c + Vector3(s * 0.15, 5.5, 1.5), 0.09, GentleUtil.gw("yellow"), 4, 2, true)
		kit.sphere(c + Vector3(s * 0.2, 4.8, 1.88), 0.08, GentleUtil.gw("navy"), 4, 2, true)
	for k: int in 6:
		var a: float = float(k) * 1.3
		kit.sphere(c + Vector3(cos(a) * 0.7, 2.2 + 0.4 * sin(a * 2.0), sin(a) * 1.0), 0.17, GentleUtil.c("yellow" if k % 2 == 0 else "orange"), 4, 2, true)
	kit.sphere(c + Vector3(0.0, 2.0, -1.4), 0.2, GentleUtil.c("yellow"), 5, 3, true)
	kit.transform_from(start, Transform3D(Basis(Vector3.UP, yaw), c - Basis(Vector3.UP, yaw) * c))


static func _fountain(kit: MeshKit, c: Vector3) -> void:
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.7, 0.0), Vector2(1.7, 0.6), Vector2(1.5, 0.6), Vector2(1.5, 0.45), Vector2(0.0, 0.45)]), 14, GentleUtil.gl("stone"), false)
	kit.lathe(Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.46, 0.0)), PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.5, 0.0)]), 14, ModelStyle.flow(GentleUtil.c("water")), false)
	kit.cylinder(c + Vector3(0.0, 0.4, 0.0), c + Vector3(0.0, 1.9, 0.0), 0.2, 0.14, 6, GentleUtil.gl("stone"), true, true)
	kit.lathe(Transform3D(Basis.IDENTITY, c + Vector3(0.0, 1.5, 0.0)), PackedVector2Array([Vector2(0.9, 0.0), Vector2(0.7, 0.25), Vector2(0.1, 0.3)]), 10, GentleUtil.gl("stone"), false)
	kit.sphere(c + Vector3(0.0, 2.3, 0.0), 0.32, ModelStyle.flow(GentleUtil.c("water")), 6, 4, true)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		kit.sphere(c + Vector3(cos(a) * 1.0, 1.6, sin(a) * 1.0), 0.14, GentleUtil.gw("sky"), 4, 2, true)
		kit.sphere(c + Vector3(cos(a) * 1.7, 0.7, sin(a) * 1.7), 0.14, GentleUtil.gw("yellow"), 4, 2, true)


# A lookout on four legs round the middle pole, with a railing and a glowing rim.
static func _lookout(kit: MeshKit) -> void:
	var y: float = 7.0
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		kit.cylinder(Vector3(cos(a) * 3.4, 0.1, sin(a) * 3.4), Vector3(cos(a) * 1.9, y, sin(a) * 1.9), 0.14, 0.1, 5, GentleUtil.gl("white"), false, true)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), PackedVector2Array([Vector2(2.0, 0.0), Vector2(2.0, 0.2), Vector2(0.3, 0.2), Vector2(0.3, 0.0)]), 12, GentleUtil.gl("warm"), false)
	GentleUtil.ring_railing(kit, Vector3(0.0, y + 0.2, 0.0), 1.9, 0.8, 10, 0.0, 0.0, GentleUtil.mt("gold"), GentleUtil.gl("magenta"))
	GentleUtil.bulbs_ring(kit, Vector3(0.0, y + 0.05, 0.0), 2.05, 12, 0.1, [GentleUtil.gw("yellow"), GentleUtil.gw("pink")])


# Four big paddles that turn round the pole top.
static func _rotor(kit: MeshKit) -> void:
	var tones: Array[String] = ["magenta", "yellow", "sky", "coral"]
	for k: int in 4:
		var a: float = PI * 0.5 * float(k)
		var basis: Basis = Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.25)
		GentleUtil.bx(kit, Transform3D(basis, Vector3(cos(a) * 1.5, 0.0, sin(a) * 1.5)), Vector3(1.0, 0.05, 0.4), GentleUtil.gl(tones[k]))
		GentleUtil.rod(kit, Vector3.ZERO, Vector3(cos(a) * 0.5, 0.0, sin(a) * 0.5), 0.06, GentleUtil.mt("gold"), 4)
	kit.sphere(Vector3.ZERO, 0.22, GentleUtil.mt("gold"), 6, 4, true)


# A flower bed all round the maze: a magenta band with a white edge, which
# also lifts the maze off the grass.
static func _border(kit: MeshKit, half: float) -> void:
	var o: float = half + 0.45
	for sgn: float in [-1.0, 1.0]:
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, sgn * (o + 0.75))), Vector3(o + 1.5, 0.08, 0.75), GentleUtil.gl("magenta"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sgn * (o + 0.75), 0.14, 0.0)), Vector3(0.75, 0.08, o), GentleUtil.gl("magenta"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, sgn * (o + 1.6))), Vector3(o + 1.6, 0.06, 0.12), GentleUtil.gl("white"))
		GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(sgn * (o + 1.6), 0.1, 0.0)), Vector3(0.12, 0.06, o + 1.6), GentleUtil.gl("white"))


static func _ground(kit: MeshKit, half: float) -> void:
	GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), Vector3(half, 0.05, half), GentleUtil.gl("paving"))
	var n: int = int(round(half * 2.0 / CELL))
	for i: int in n:
		for j: int in n:
			if (i + j) % 2 == 0:
				GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3(-half + (float(i) + 0.5) * CELL, 0.105, -half + (float(j) + 0.5) * CELL)), Vector3(CELL * 0.5 - 0.1, 0.005, CELL * 0.5 - 0.1), GentleUtil.gl("joint"))


# One hedge wall between a and b: dark body, lighter trimmed cap, blossom dots.
static func _hedge(kit: MeshKit, a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	var t: float = 0.45
	var lo: Vector3 = Vector3(minf(a.x, b.x) - t, 0.1, minf(a.z, b.z) - t)
	var hi: Vector3 = Vector3(maxf(a.x, b.x) + t, 2.2, maxf(a.z, b.z) + t)
	var start: int = kit.size()
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, (lo + hi) * 0.5), (hi - lo) * 0.5, GentleUtil.gl("leaf2"))
	GentleUtil.bx(kit, Transform3D(Basis.IDENTITY, Vector3((lo.x + hi.x) * 0.5, 2.25, (lo.z + hi.z) * 0.5)), Vector3((hi.x - lo.x) * 0.5 + 0.03, 0.14, (hi.z - lo.z) * 0.5 + 0.03), GentleUtil.gl("lime"))
	kit.shade_base_from(start, 0.1, 1.4, 0.7)
	var along_x: bool = absf(b.x - a.x) > absf(b.z - a.z)
	var dots: int = rng.randi_range(1, 3)
	var cols: Array[String] = ["blossom", "yellow", "white", "pink"]
	for k: int in dots:
		var f: float = rng.randf_range(0.15, 0.85)
		var p: Vector3 = a.lerp(b, f)
		var side: float = 1.0 if rng.randf() < 0.5 else -1.0
		var off: Vector3 = Vector3(0.0, 0.0, side * 0.46) if along_x else Vector3(side * 0.46, 0.0, 0.0)
		kit.sphere(Vector3(p.x, rng.randf_range(1.0, 2.0), p.z) + off, 0.14, GentleUtil.c(cols[rng.randi_range(0, 3)]), 4, 2, true)


# A round gazebo with a magenta roof in the middle of the maze.
static func _gazebo(kit: MeshKit, c: Vector3) -> void:
	var start: int = kit.size()
	kit.lathe(Transform3D(Basis.IDENTITY, c), PackedVector2Array([Vector2(1.5, 0.0), Vector2(1.5, 0.22), Vector2(0.0, 0.22)]), 12, GentleUtil.gl("warm"), false)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 0.22, 0.0)), 1.5, 0.06, 12, 5, GentleUtil.mt("gold"))
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var p: Vector3 = c + Vector3(cos(a) * 1.3, 0.22, sin(a) * 1.3)
		GentleUtil.rod(kit, p, p + Vector3(0.0, 2.6, 0.0), 0.07, GentleUtil.gl("white"), 5)
	var stripes: PackedColorArray = PackedColorArray([GentleUtil.gl("magenta"), GentleUtil.gl("warm")])
	kit.lathe(Transform3D(Basis.IDENTITY, c + Vector3(0.0, 2.8, 0.0)), PackedVector2Array([Vector2(1.9, 0.0), Vector2(1.6, 0.18), Vector2(0.0, 1.5)]), 8, GentleUtil.gl("magenta"), false, 0.0, stripes)
	GentleUtil.torus(kit, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 2.8, 0.0)), 1.9, 0.07, 8, 5, GentleUtil.mt("gold"))
	GentleUtil.flag_pole(kit, c + Vector3(0.0, 4.2, 0.0), 1.0, Vector3(1.0, 0.0, 0.0), GentleUtil.c("yellow"), GentleUtil.mt("gold"))
	kit.sphere(c + Vector3(0.0, 4.25, 0.0), 0.15, GentleUtil.mt("gold"), 6, 4, true)
	GentleUtil.bulbs_ring(kit, c + Vector3(0.0, 2.7, 0.0), 1.85, 8, 0.09, [GentleUtil.gw("yellow")])
	kit.transform_from(start, Transform3D(Basis.from_scale(Vector3(1.3, 1.3, 1.3)), c - c * 1.3))


# A rose arch at a gate. dir is +1 for the south gate (faces +Z) or -1.
static func _gate_arch(kit: MeshKit, p: Vector3, dir: float, bloom: String, trim: String) -> void:
	var white: Color = GentleUtil.gl("white")
	for sx: float in [-1.9, 1.9]:
		GentleUtil.bv(kit, Transform3D(Basis.IDENTITY, p + Vector3(sx, 1.9, dir * 0.0)), Vector3(0.22, 1.9, 0.22), white)
		kit.sphere(p + Vector3(sx, 4.0, 0.0), 0.24, GentleUtil.mt("gold"), 6, 4, true)
	var s: MeshKit = MeshKit.new()
	GentleUtil.arc_xy(s, Vector3(0.0, 3.8, 0.0), 1.9, 0.0, 180.0, 14, 0.15, white)
	GentleUtil.arc_xy(s, Vector3(0.0, 3.8, 0.0), 1.55, 15.0, 165.0, 12, 0.07, GentleUtil.mt("gold"))
	kit.append_kit(s, Transform3D(Basis.IDENTITY, p))
	# Blossoms and leaves on the arch and posts.
	for i: int in 13:
		var a: float = PI * float(i) / 12.0
		var q: Vector3 = p + Vector3(cos(a) * 1.9, 3.8 + sin(a) * 1.9, 0.0)
		kit.sphere(q + Vector3(0.0, 0.0, 0.12), 0.2, GentleUtil.c("leaf2"), 5, 3, true)
		kit.sphere(q + Vector3(0.0, 0.1, 0.22), 0.16, GentleUtil.c(bloom if i % 2 == 0 else "white"), 5, 3, true)
	for sx2: float in [-1.9, 1.9]:
		for k: int in 6:
			kit.sphere(p + Vector3(sx2, 0.5 + 0.65 * float(k), dir * 0.22), 0.19, GentleUtil.c(bloom if k % 2 == 0 else "leaf2"), 5, 3, true)
	var _t: String = trim
	GentleUtil.star(kit, p + Vector3(0.0, 6.2, 0.0), Vector3(0.0, 0.0, dir), 0.6, 0.1, GentleUtil.gw("yellow"))


# A lollipop tree at each corner.
static func _lollipop(kit: MeshKit, p: Vector3) -> void:
	kit.cylinder(p, p + Vector3(0.0, 2.2, 0.0), 0.16, 0.12, 6, GentleUtil.c("wood_dark"), true, true)
	kit.sphere(p + Vector3(0.0, 3.2, 0.0), 1.1, GentleUtil.gl("leaf"), 9, 6, true)
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		kit.sphere(p + Vector3(cos(a) * 0.95, 3.2 + sin(float(k) * 2.0) * 0.4, sin(a) * 0.95), 0.18, GentleUtil.c("blossom" if k % 2 == 0 else "yellow"), 5, 3, true)
