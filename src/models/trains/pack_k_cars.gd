# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Train looks of pack k. A car's origin is on the drawn rail line, front
## toward -Z, right +X, seats at the riders' hips (same as train_cars.gd).
## Hanging cars (treetop cycle, longboat) have the rail Cars.HANG over the
## origin. Paint slot 3 is the body color.

const Cars = preload("res://src/models/trains/train_cars.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")


## Sleds and carts are drawn a little larger so they read from far away.
const BIG: Dictionary[String, float] = {"toboggan": 1.15, "soapbox": 1.15}


static func build(train: String, kit: MeshKit, c: Dictionary, part: int, seats_in: Array[Transform3D]) -> void:
	var start: int = kit.size()
	# The seats come already scaled. The car is drawn at 1 and scaled after.
	var seats: Array[Transform3D] = seats_in.duplicate()
	if BIG.has(train):
		for i: int in seats.size():
			seats[i].origin /= BIG[train]
	match train:
		"toboggan":
			_toboggan(kit, c, seats)
		"treetop_cycle":
			_cycle(kit, c, seats)
		"steeple_horses":
			_horses(kit, c, part, seats)
		"soapbox":
			_soapbox(kit, c, seats)
		"dragon":
			_dragon(kit, c, part, seats)
		"sidecar":
			_sidecar(kit, c, seats)
		"longboat":
			_longboat(kit, c, seats)
		"bamboo_raft":
			_raft(kit, c, seats)
	if BIG.has(train):
		kit.transform_from(start, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * BIG[train]), Vector3.ZERO))
	kit.paint_color(3, c["body"] as Color)


## Seats in rows of per_row, front row first, left before right.
static func rows(n: int, per_row: int, span: float, y: float, z0: float, z1: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	@warning_ignore("integer_division")
	var count: int = maxi(1, (n + per_row - 1) / per_row)
	for i: int in n:
		@warning_ignore("integer_division")
		var row: int = i / per_row
		var col: int = i % per_row
		var x: float = 0.0 if per_row == 1 else lerpf(-span * 0.5, span * 0.5, float(col) / float(per_row - 1))
		var z: float = (z0 + z1) * 0.5 if count <= 1 else lerpf(z0, z1, float(row) / float(count - 1))
		out.append(Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
	return out


static func seat_list(train: String, per_car: int) -> Array[Transform3D]:
	var out_big: Array[Transform3D] = _seat_list(train, per_car)
	if BIG.has(train):
		for i: int in out_big.size():
			out_big[i].origin *= BIG[train]
	return out_big


static func _seat_list(train: String, per_car: int) -> Array[Transform3D]:
	var n: int = maxi(1, per_car)
	match train:
		"toboggan":
			return rows(n, 1, 0.0, 0.32, -0.4, 0.5)
		"treetop_cycle":
			return rows(n, 2, 0.7, 0.55, 0.05, 0.05)
		"steeple_horses":
			var out: Array[Transform3D] = []
			var xs: Array[float] = [-1.35, -0.45, 0.45, 1.35]
			for i: int in n:
				out.append(Transform3D(Basis.IDENTITY, Vector3(xs[i % 4], 1.2, 0.1)))
			return out
		"soapbox":
			return rows(n, 1, 0.0, 0.34, -0.3, 0.55)
		"dragon":
			return rows(n, 2, 0.62, 0.55, 0.0, 0.0)
		"sidecar":
			var out2: Array[Transform3D] = []
			out2.append(Transform3D(Basis.IDENTITY, Vector3(-0.35, 0.8, 0.28)))
			out2.append(Transform3D(Basis.IDENTITY, Vector3(0.78, 0.52, 0.12)))
			out2.resize(mini(n, 2))
			return out2
		"longboat":
			return rows(n, 2, 0.6, 0.5, -0.4, 0.4)
		"bamboo_raft":
			return rows(n, 2, 0.8, 0.4, -0.85, 0.85)
	return rows(n, 2, 0.6, 0.55, 0.0, 0.0)


static func _seat_pad(kit: MeshKit, c: Dictionary, seats: Array[Transform3D], back: bool = true) -> void:
	for s: Transform3D in seats:
		if c.get("fine", false):
			Cars.fine_pad(kit, c, s, back)
			continue
		kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.08, 0.0)), Vector3(0.22, 0.05, 0.21), c["seat"], 0.0)
		if back:
			kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.24)), Vector3(0.22, 0.26, 0.04), c["seat"], 0.0)


# Toboggan ---------------------------------------------------------------------

## A wooden sled on two steel runners that curl up at the front, a pull rope
## and, by the rear seat, a brake lever with a gold knob.
static func _toboggan(kit: MeshKit, c: Dictionary, seats: Array[Transform3D]) -> void:
	for sx: float in [-0.42, 0.42]:
		Cars.hull(kit, PackedVector2Array([Vector2(0.95, 0.0), Vector2(-0.85, 0.0), Vector2(-1.05, 0.08), Vector2(-1.15, 0.3), Vector2(-1.06, 0.32), Vector2(-0.98, 0.14), Vector2(-0.8, 0.08), Vector2(0.95, 0.08)]), 0.04, c["steel"], sx)
		for z: float in [-0.5, 0.45]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(sx, 0.13, z)), Vector3(0.04, 0.06, 0.05), c["chassis"], 0.0)
	_tub(kit, c, -0.9, 0.95, 0.17, 0.46, 0.54, 0.1)
	Cars.hull(kit, PackedVector2Array([Vector2(-0.9, 0.17), Vector2(-1.18, 0.3), Vector2(-1.08, 0.46), Vector2(-0.9, 0.46)]), 0.5, c["body"])
	kit.cylinder(Vector3(-0.36, 0.44, -1.06), Vector3(0.36, 0.44, -1.06), 0.025, 0.025, 4, c["white"], false)
	kit.cylinder(Vector3(0.0, 0.38, -1.14), Vector3(0.0, 0.42, -1.5), 0.02, 0.02, 4, c["white"], false)
	# The brake: a lever by the rear seat and a pad that drops between the runners.
	kit.cylinder(Vector3(0.3, 0.3, 0.7), Vector3(0.34, 0.78, 0.5), 0.025, 0.025, 5, c["steel"], false)
	Cars.ball(kit, Vector3(0.34, 0.8, 0.49), 0.055, c["gold"], 6, 4)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.06, 0.75)), Vector3(0.3, 0.02, 0.12), c["dark"], 0.0)
	for z: float in [-0.35, 0.9]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.47, z)), Vector3(0.5, 0.025, 0.04), c["trim"], 0.0)
	_seat_pad(kit, c, seats)
	# A pennant on the tail.
	kit.cylinder(Vector3(-0.4, 0.46, 0.92), Vector3(-0.4, 1.1, 0.92), 0.02, 0.02, 4, c["white"], false)
	kit.tri_flat(Vector3(-0.4, 1.1, 0.92), Vector3(-0.4, 0.85, 0.92), Vector3(-0.4, 0.98, 1.4), c["accent"], Vector3.RIGHT)
	kit.tri_flat(Vector3(-0.4, 1.1, 0.92), Vector3(-0.4, 0.98, 1.4), Vector3(-0.4, 0.85, 0.92), c["accent"], Vector3.LEFT)


# Treetop cycle -----------------------------------------------------------------

## A small flying machine hung from the rail: two seats side by side with
## pedals and a chain, stubby wings, a propeller at the back, and a trolley.
static func _cycle(kit: MeshKit, c: Dictionary, seats: Array[Transform3D]) -> void:
	var top: float = Cars.HANG
	# Gondola.
	Cars.hull(kit, PackedVector2Array([Vector2(-1.05, 0.2), Vector2(-1.35, 0.42), Vector2(-1.1, 0.62), Vector2(0.9, 0.62), Vector2(1.15, 0.5), Vector2(0.9, 0.2), Vector2(-0.6, 0.12)]), 0.52, c["body"])
	Cars.hull(kit, PackedVector2Array([Vector2(-1.2, 0.42), Vector2(-1.38, 0.44), Vector2(-1.1, 0.6), Vector2(-0.9, 0.6)]), 0.54, c["trim"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.64, 0.0)), Vector3(0.52, 0.02, 1.0), c["floor"], 0.0)
	# Wings with ribs, tipped up a little.
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis(Vector3.BACK, sx * -0.12), Vector3(sx * 1.0, 0.7, 0.1)), Vector3(0.62, 0.025, 0.5), c["white"], 0.0)
		kit.box(Transform3D(Basis(Vector3.BACK, sx * -0.12), Vector3(sx * 1.0, 0.72, 0.1)), Vector3(0.62, 0.012, 0.06), c["accent"], 0.0)
	# Pedals: a chain wheel in front of each rider.
	for s: Transform3D in seats:
		var at: Vector3 = Vector3(s.origin.x, 0.3, -0.5)
		Cars.disc_x(kit, at, 0.14, 0.04, c["gold"], 8)
		kit.box(Transform3D(Basis.IDENTITY, at + Vector3(0.0, -0.1, -0.06)), Vector3(0.07, 0.02, 0.05), c["dark"], 0.0)
		kit.box(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.1, 0.06)), Vector3(0.07, 0.02, 0.05), c["dark"], 0.0)
		kit.cylinder(at + Vector3(0.0, 0.0, 0.0), Vector3(s.origin.x * 0.6, 0.35, 0.55), 0.015, 0.015, 4, c["chassis"], false)
	_seat_pad(kit, c, seats)
	# Propeller and its mast at the back.
	kit.cylinder(Vector3(0.0, 0.5, 0.9), Vector3(0.0, 0.5, 1.45), 0.05, 0.05, 6, c["chassis"], false)
	Cars.ball(kit, Vector3(0.0, 0.5, 1.5), 0.09, c["gold"], 5, 3)
	for a: float in [0.0, PI * 0.5]:
		kit.box(Transform3D(Basis(Vector3.BACK, a + 0.4), Vector3(0.0, 0.5, 1.5)), Vector3(0.5, 0.06, 0.015), c["body_dark"], 0.0)
	# Nose lamp.
	Cars.ball(kit, Vector3(0.0, 0.46, -1.38), 0.1, c["light"], 5, 3)
	# Hangers up to the trolley on the rail.
	for sx: float in [-0.42, 0.42]:
		for z: float in [-0.55, 0.55]:
			kit.cylinder(Vector3(sx, 0.62, z), Vector3(sx * 0.2, top - 0.1, z * 0.3), 0.03, 0.03, 4, c["chassis"], false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, top, 0.0)), Vector3(0.3, 0.12, 0.5), c["chassis"], 0.0)


# Steeple horses ---------------------------------------------------------------

## Four horses on a frame, one to each rail, in a gallop, each with a saddle.
static func _horses(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	var coats: Array[Color] = [c["body"], c["white"], c["body_dark"], c["trim"]]
	var xs: Array[float] = [-1.35, -0.45, 0.45, 1.35]
	for i: int in 4:
		_horse(kit, c, xs[i], coats[i], i)
	# The frame ties the four horses together under their skids.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), Vector3(1.55, 0.04, 0.07), c["chassis"], 0.0)
	if part == Cars.FRONT:
		for sx: float in [-1.0, 1.0]:
			kit.cylinder(Vector3(sx * 1.7, 0.1, -0.8), Vector3(sx * 1.7, 1.2, -0.8), 0.03, 0.03, 4, c["white"], false)
		kit.tri_flat(Vector3(-1.7, 1.2, -0.8), Vector3(-1.7, 0.95, -0.8), Vector3(-1.7, 1.07, -1.3), c["accent"], Vector3.RIGHT)
		kit.tri_flat(Vector3(-1.7, 1.2, -0.8), Vector3(-1.7, 1.07, -1.3), Vector3(-1.7, 0.95, -0.8), c["accent"], Vector3.LEFT)


static func _horse(kit: MeshKit, c: Dictionary, x: float, coat: Color, i: int) -> void:
	var dark: Color = c["dark"]
	var mane: Color = c["body_dark"] if i % 2 == 0 else c["dark"]
	# Body, neck, head.
	kit.capsule(Vector3(x, 0.86, 0.5), Vector3(x, 0.9, -0.35), 0.27, coat, 6, 1)
	kit.cylinder(Vector3(x, 0.95, -0.4), Vector3(x, 1.5, -0.78), 0.17, 0.11, 6, coat, false)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(x, 1.5, -0.95)), Vector3(0.1, 0.1, 0.25), coat, 0.0)
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(x + sx * 0.06, 1.58, -0.8), Vector3(x + sx * 0.08, 1.76, -0.77), 0.035, 0.0, 4, coat, false)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(x + sx * 0.105, 1.54, -0.88)), Vector3(0.012, 0.025, 0.025), dark, 0.0)
	kit.box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(x, 1.52, -0.66)), Vector3(0.025, 0.2, 0.06), mane, 0.0)
	# A tail streaming back.
	kit.cylinder(Vector3(x, 1.0, 0.72), Vector3(x, 0.55, 1.0), 0.07, 0.015, 5, mane, false)
	# Legs in a gallop: the front pair reaching forward, the hind pair back.
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(x + sx * 0.14, 0.78, -0.25), Vector3(x + sx * 0.14, 0.14, -0.62), 0.07, 0.04, 5, coat, false)
		kit.cylinder(Vector3(x + sx * 0.14, 0.8, 0.4), Vector3(x + sx * 0.14, 0.14, 0.78), 0.08, 0.04, 5, coat, false)
	# Skid on the rail, saddle, and a pair of rail wheels.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.1, 0.1)), Vector3(0.05, 0.03, 0.8), c["steel"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(x, 1.12, 0.12)), Vector3(0.21, 0.045, 0.2), c["gold"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(x, 1.0, 0.12)), Vector3(0.27, 0.06, 0.15), c["accent"], 0.0)
	for z: float in [-0.6, 0.65]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.07, z)), Vector3(0.04, 0.07, 0.07), c["wheel"], 0.0)


# Soapbox ---------------------------------------------------------------------

## A home made cart: mismatched planks, big wooden wheels, a rope steering
## line, a number board and a flag.
static func _soapbox(kit: MeshKit, c: Dictionary, seats: Array[Transform3D]) -> void:
	var plank_a: Color = c["body"]
	var plank_b: Color = c["body_dark"]
	var plank_c: Color = ModelStyle.gloss(Palette.color("timber"))
	# Floor and a nose that slopes down to the front axle.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.0)), Vector3(0.46, 0.04, 1.0), plank_b, 0.0)
	kit.box(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0.0, 0.34, -1.12)), Vector3(0.46, 0.04, 0.34), plank_a, 0.0)
	# Side planks, three heights and three colors.
	for sx: float in [-1.0, 1.0]:
		var cols: Array[Color] = [plank_a, plank_c, plank_b]
		for r: int in 3:
			var z0: float = -0.9 + 0.25 * float(r)
			var z1: float = 1.0 - 0.15 * float(r)
			kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.5, 0.28 + 0.1 * float(r), (z0 + z1) * 0.5)), Vector3(0.03, 0.045, (z1 - z0) * 0.5), cols[(r + (1 if sx > 0.0 else 0)) % 3], 0.0)
	# The back board with a big number plate, a front cross board.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 1.0)), Vector3(0.5, 0.3, 0.03), plank_c, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.54, 1.04)), Vector3(0.24, 0.17, 0.012), c["white"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.54, 1.052)), Vector3(0.06, 0.12, 0.01), c["accent"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, -0.9)), Vector3(0.5, 0.05, 0.03), plank_c, 0.0)
	# Axles and wooden wheels with a hub.
	for z: float in [-0.95, 0.72]:
		kit.cylinder(Vector3(-0.72, 0.3, z), Vector3(0.72, 0.3, z), 0.04, 0.04, 5, c["chassis"], false)
		for sx: float in [-1.0, 1.0]:
			Cars.disc_x(kit, Vector3(sx * 0.7, 0.3, z), 0.3, 0.1, plank_c, 9)
			Cars.disc_x(kit, Vector3(sx * 0.7 + sx * 0.05, 0.3, z), 0.1, 0.06, c["gold"], 5)
	# A rope from the front axle ends back to the driver.
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 0.5, 0.32, -0.95), Vector3(sx * 0.2, 0.45, -0.2), 0.012, 0.012, 4, c["white"], false)
	_seat_pad(kit, c, seats)
	# A flag on a pole at the back.
	kit.cylinder(Vector3(0.4, 0.5, 1.0), Vector3(0.4, 1.35, 1.0), 0.02, 0.02, 4, c["white"], false)
	kit.tri_flat(Vector3(0.4, 1.35, 1.0), Vector3(0.4, 1.08, 1.0), Vector3(0.4, 1.2, 1.55), c["accent"], Vector3.RIGHT)
	kit.tri_flat(Vector3(0.4, 1.35, 1.0), Vector3(0.4, 1.2, 1.55), Vector3(0.4, 1.08, 1.0), c["accent"], Vector3.LEFT)


# Dragon -----------------------------------------------------------------------

## A long green dragon. The front car is the head with horns, cheeks and a
## flame tongue, the middle cars have a ridge of gold spikes, scales and
## little feet and wings, and the last car ends in a curling tail.
static func _dragon(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	_wheels(kit, c, 0.55, 0.1, [-0.75, 0.75])
	_tub(kit, c, -1.05, 1.05, 0.4, 0.7, 0.62, 0.22)
	# Belly stripe and scales along the sides.
	for sx: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(sx * 0.665, 0.5, 0.0)), Vector3(0.012, 0.05, 1.0), c["gold"], 0.0)
		for z: float in [-0.5, 0.5]:
			Cars.disc_x(kit, Vector3(sx * 0.66, 0.58, z), 0.1, 0.02, c["body_dark"], 5)
		# A little foot at each side.
		Cars.ball(kit, Vector3(sx * 0.5, 0.2, -0.45), 0.13, c["body_dark"], 5, 3)
		for t: float in [-0.07, 0.07]:
			kit.cylinder(Vector3(sx * 0.5 + t, 0.15, -0.55), Vector3(sx * 0.5 + t * 1.5, 0.08, -0.68), 0.03, 0.0, 4, c["white"], false)
	_seat_pad(kit, c, seats, false)
	if part == Cars.MIDDLE or part == Cars.REAR:
		# A ridge of spikes down the back, behind the riders' heads.
		for z: float in [-0.7, -0.2, 0.3, 0.8]:
			kit.cylinder(Vector3(0.0, 0.72, z), Vector3(0.0, 1.3 - absf(z) * 0.1, z + 0.12), 0.15, 0.0, 4, c["gold"], false)
		# Wings folded up, one each side, on every middle car.
		if part == Cars.MIDDLE:
			for sx: float in [-1.0, 1.0]:
				kit.plate(Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(sx * 0.62, 0.0, 0.0)), PackedVector2Array([Vector2(0.55, 0.7), Vector2(-0.1, 0.72), Vector2(-0.55, 0.78), Vector2(-0.3, 1.0), Vector2(0.0, 1.35), Vector2(0.25, 1.05), Vector2(0.55, 0.95)]), 0.03, c["accent"])
	if part == Cars.FRONT:
		var head: Vector3 = Vector3(0.0, 0.8, -1.5)
		kit.sphere(head, 0.62, c["body"], 10, 6, true, Vector3(1.0, 0.88, 1.0))
		kit.sphere(head + Vector3(0.0, -0.1, -0.62), 0.38, c["body"], 8, 5, true, Vector3(1.0, 0.75, 1.1))
		# Eyes on top of the head, cheeks, nostrils, horns.
		_eyes(kit, c, head + Vector3(0.0, 0.3, -0.34), 0.26, 0.16)
		for sx: float in [-1.0, 1.0]:
			Cars.ball(kit, head + Vector3(sx * 0.4, -0.12, -0.34), 0.09, c["pink"], 6, 3)
			Cars.ball(kit, head + Vector3(sx * 0.1, -0.02, -1.02), 0.045, c["dark"], 4, 3)
			kit.cylinder(head + Vector3(sx * 0.3, 0.45, 0.05), head + Vector3(sx * 0.48, 0.98, 0.22), 0.1, 0.0, 6, c["white"], false)
			kit.cylinder(head + Vector3(sx * 0.55, 0.12, 0.1), head + Vector3(sx * 0.95, 0.28, 0.25), 0.1, 0.0, 4, c["gold"], false)
		# A flame tongue.
		kit.box(Transform3D(Basis(Vector3.RIGHT, 0.2), head + Vector3(0.0, -0.4, -1.0)), Vector3(0.07, 0.02, 0.22), c["red_light"], 0.0)
		for k: int in 3:
			kit.cylinder(head + Vector3(0.0, 0.62 + 0.0 * float(k), 0.12 + 0.28 * float(k)), head + Vector3(0.0, 0.95 - 0.1 * float(k), 0.18 + 0.28 * float(k)), 0.09, 0.0, 4, c["gold"], false)
	if part == Cars.REAR:
		# A tail curling up to a spade.
		var p0: Vector3 = Vector3(0.0, 0.55, 1.05)
		var p1: Vector3 = Vector3(0.0, 0.5, 1.75)
		var p2: Vector3 = Vector3(0.0, 0.85, 2.3)
		var p3: Vector3 = Vector3(0.0, 1.35, 2.35)
		kit.cylinder(p0, p1, 0.28, 0.2, 7, c["body"], false)
		kit.cylinder(p1, p2, 0.2, 0.13, 7, c["body"], false)
		kit.cylinder(p2, p3, 0.13, 0.08, 6, c["body"], false)
		kit.plate(Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), p3), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.28, 0.2), Vector2(0.0, 0.6), Vector2(-0.28, 0.2)]), 0.04, c["gold"])


# Sidecar ---------------------------------------------------------------------

## A small motorbike with a sidecar pod, a wheel on each, and a lamp.
static func _sidecar(kit: MeshKit, c: Dictionary, seats: Array[Transform3D]) -> void:
	var bx: float = -0.35
	var sx: float = 0.78
	# Bike wheels and forks.
	for z: float in [-0.78, 0.72]:
		Cars.disc_x(kit, Vector3(bx, 0.3, z), 0.3, 0.1, c["wheel"], 12)
		Cars.disc_x(kit, Vector3(bx, 0.3, z), 0.14, 0.12, c["steel"], 8)
	kit.cylinder(Vector3(bx, 0.3, -0.78), Vector3(bx, 0.85, -0.5), 0.035, 0.035, 5, c["steel"], false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(bx, 0.42, 0.2)), Vector3(0.14, 0.14, 0.45), c["chassis"], 0.02)
	kit.capsule(Vector3(bx, 0.78, -0.45), Vector3(bx, 0.76, 0.0), 0.2, c["body"], 8, 2)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(bx, 0.62, 0.52)), Vector3(0.12, 0.05, 0.4), c["seat"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(bx, 0.7, 0.8)), Vector3(0.1, 0.12, 0.07), c["body"], 0.02)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(bx, 0.92, -0.48)), Vector3(0.36, 0.025, 0.025), c["steel"], 0.0)
	Cars.ball(kit, Vector3(bx, 0.86, -0.62), 0.1, c["light"], 6, 4)
	kit.cylinder(Vector3(bx + 0.18, 0.4, 0.1), Vector3(bx + 0.2, 0.34, 1.05), 0.045, 0.06, 6, c["gold"], false)
	# Struts to the sidecar.
	for z: float in [-0.1, 0.55]:
		kit.cylinder(Vector3(bx + 0.1, 0.48, z), Vector3(sx - 0.2, 0.42, z), 0.03, 0.03, 4, c["chassis"], false)
	# The pod: a rounded boat shaped body with an open seat and a screen.
	Cars.hull(kit, PackedVector2Array([Vector2(-1.1, 0.3), Vector2(-0.6, 0.62), Vector2(0.5, 0.65), Vector2(0.85, 0.5), Vector2(0.7, 0.28), Vector2(-0.7, 0.24)]), 0.34, c["body"], sx)
	Cars.hull(kit, PackedVector2Array([Vector2(-0.7, 0.62), Vector2(-0.35, 0.78), Vector2(-0.3, 0.64)]), 0.3, c["glass"], sx)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(sx, 0.64, 0.12)), Vector3(0.25, 0.02, 0.4), c["floor"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(sx, 0.55, 0.62)), Vector3(0.22, 0.2, 0.04), c["seat"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(sx + 0.345, 0.5, -0.15)), Vector3(0.012, 0.09, 0.2), c["white"], 0.0)
	Cars.disc_x(kit, Vector3(sx + 0.36, 0.22, 0.2), 0.22, 0.1, c["wheel"], 10)
	Cars.disc_x(kit, Vector3(sx + 0.36, 0.22, 0.2), 0.1, 0.12, c["steel"], 6)
	_seat_pad(kit, c, seats, false)


# Longboat ---------------------------------------------------------------------

## A viking style boat with carved prow and stern, a row of round shields and
## four ropes up to the rail.
static func _longboat(kit: MeshKit, c: Dictionary, seats: Array[Transform3D]) -> void:
	var top: float = Cars.HANG
	var plan: PackedVector2Array = PackedVector2Array([Vector2(0.0, -1.15), Vector2(0.38, -0.8), Vector2(0.5, -0.2), Vector2(0.5, 0.45), Vector2(0.36, 0.95), Vector2(0.0, 1.12), Vector2(-0.36, 0.95), Vector2(-0.5, 0.45), Vector2(-0.5, -0.2), Vector2(-0.38, -0.8)])
	var keel: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in plan:
		keel.append(p * 0.8)
	kit.extrude(plan, 0.12, 0.2, c["body_dark"])
	kit.extrude(keel, 0.04, 0.12, c["body_dark"])
	# Low walls round the deck.
	var pts: Array[Vector2] = []
	for p: Vector2 in plan:
		pts.append(p)
	for i: int in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var mid: Vector2 = (a + b) * 0.5
		var d: Vector2 = b - a
		var yaw: float = atan2(d.x, d.y)
		kit.box(Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, 0.38, mid.y)), Vector3(0.045, 0.18, d.length() * 0.5 + 0.02), c["body"] if i % 2 == 0 else c["trim"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.21, 0.0)), Vector3(0.44, 0.012, 1.0), c["floor"], 0.0)
	# Round shields on the sides.
	var shields: Array[Color] = [c["white"], c["accent"], c["gold"], c["trim"]]
	for sx: float in [-1.0, 1.0]:
		for k: int in 3:
			Cars.disc_x(kit, Vector3(sx * 0.54, 0.4, lerpf(-0.4, 0.55, float(k) / 2.0)), 0.14, 0.03, shields[(k + (1 if sx > 0.0 else 0)) % 4], 6)
	# Prow and stern curl up; the prow has a carved head.
	var bow: Vector3 = Vector3(0.0, 0.3, -1.1)
	kit.cylinder(bow, bow + Vector3(0.0, 0.5, -0.2), 0.07, 0.05, 6, c["body"], false)
	kit.sphere(bow + Vector3(0.0, 0.6, -0.26), 0.16, c["body"], 8, 5, true)
	_eyes(kit, c, bow + Vector3(0.0, 0.66, -0.4), 0.07, 0.05)
	kit.cylinder(Vector3(0.0, 0.3, 1.1), Vector3(0.0, 0.8, 1.28), 0.06, 0.03, 6, c["body"], false)
	Cars.ball(kit, Vector3(0.0, 0.82, 1.3), 0.07, c["gold"], 6, 4)
	_seat_pad(kit, c, seats)
	# Ropes to a trolley on the rail.
	for sx: float in [-0.46, 0.46]:
		for z: float in [-0.7, 0.7]:
			kit.cylinder(Vector3(sx, 0.5, z), Vector3(sx * 0.15, top - 0.1, z * 0.3), 0.025, 0.025, 4, c["white"], false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, top, 0.0)), Vector3(0.3, 0.12, 0.5), c["chassis"], 0.0)


# Bamboo raft ------------------------------------------------------------------

## Seven bamboo poles lashed side by side with raised ends, rope bands and
## seats on mats; a few leaves at the front.
static func _raft(kit: MeshKit, c: Dictionary, seats: Array[Transform3D]) -> void:
	var pole: Color = c["body"]
	var pole_b: Color = c["body_dark"]
	for i: int in 5:
		var x: float = lerpf(-0.64, 0.64, float(i) / 4.0)
		var col: Color = pole if i % 2 == 0 else pole_b
		var long: float = 1.25 - 0.14 * absf(float(i) - 2.0)
		kit.cylinder(Vector3(x, 0.14, -long + 0.2), Vector3(x, 0.14, long), 0.15, 0.15, 5, col, true, false)
		kit.cylinder(Vector3(x, 0.14, -long + 0.2), Vector3(x, 0.42, -long - 0.15), 0.15, 0.1, 5, col, true, false)
		kit.cylinder(Vector3(x, 0.14, long), Vector3(x, 0.34, long + 0.2), 0.15, 0.1, 5, col, true, false)
	# Rope bands: gold across the poles.
	for z: float in [-0.95, -0.2, 0.55, 1.05]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.225, z)), Vector3(0.74, 0.02, 0.045), c["gold"], 0.0)
	# Mats and a rear back rest hoop of bamboo.
	for s: Transform3D in seats:
		kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), Vector3(0.24, 0.035, 0.22), c["seat"], 0.0)
	for sx: float in [-0.5, 0.5]:
		kit.cylinder(Vector3(sx, 0.2, 1.0), Vector3(sx, 0.85, 1.0), 0.04, 0.04, 5, pole, false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.83, 1.0)), Vector3(0.52, 0.03, 0.03), c["gold"], 0.0)
	# Handrail between the rows on each side.
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx * 0.62, 0.55, -0.95), Vector3(sx * 0.62, 0.55, 0.95), 0.025, 0.025, 4, c["white"], false)
		for z: float in [-0.95, 0.0, 0.95]:
			kit.cylinder(Vector3(sx * 0.62, 0.2, z), Vector3(sx * 0.62, 0.55, z), 0.025, 0.025, 4, c["white"], false)
	# Palm leaves at the front.
	for k: int in 3:
		var a: float = float(k - 1) * 0.5
		kit.box(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.5), Vector3(sin(a) * 0.3, 0.55, -1.5)), Vector3(0.04, 0.012, 0.3), ModelStyle.gloss(Palette.color("leaf")), 0.0)


# Cheap parts ------------------------------------------------------------------

## An open car body with sharp edged walls: a rounded lower body, side and end
## walls, a trim strip and a floor. About a quarter of Cars.tub's triangles.
static func _tub(kit: MeshKit, c: Dictionary, z0: float, z1: float, floor_y: float, top: float, w: float, under: float = 0.26) -> void:
	var mid: float = (z0 + z1) * 0.5
	var hz: float = (z1 - z0) * 0.5
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, (under + floor_y) * 0.5, mid)), Vector3(w, (floor_y - under) * 0.5, hz), c["body"])
	var t: float = 0.06
	var hy: float = (top - floor_y) * 0.5
	var cy: float = (top + floor_y) * 0.5
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * (w - t), cy, mid)), Vector3(t, hy, hz), c["body"], 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * (w - t), top + 0.02, mid)), Vector3(t + 0.015, 0.025, hz + 0.01), c["trim"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, cy, z0 + t)), Vector3(w - 0.02, hy, t), c["body"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, cy, z1 - t)), Vector3(w - 0.02, hy, t), c["body"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y + 0.01, mid)), Vector3(w - 2.0 * t, 0.012, hz - 2.0 * t), c["floor"], 0.0)


## Wheels on both rails at some places along the car: four flat boxes and an axle.
static func _wheels(kit: MeshKit, c: Dictionary, gauge: float, y: float, zs: Array[float]) -> void:
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(s * gauge, y, z)), Vector3(0.07, 0.1, 0.16), c["wheel"], 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.1, z)), Vector3(gauge, 0.03, 0.05), c["chassis"], 0.0)


## Two big friendly eyes looking forward, a ball and a pupil each.
static func _eyes(kit: MeshKit, c: Dictionary, at: Vector3, apart: float, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		var e: Vector3 = at + Vector3(s * apart, 0.0, 0.0)
		Cars.ball(kit, e, r, c["white"], 6, 4)
		Cars.ball(kit, e + Vector3(s * r * 0.1, r * 0.05, -r * 0.7), r * 0.5, c["eye"], 4, 3)
