# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Coaster cars for every train look. A car's origin is on the drawn rail line
## (the track view's lifted frame), front toward -Z, right +X. Cars are 2.5 m
## apart. The front car of a train adds a nose, a face or a locomotive ahead
## of its seats; the rear car of some looks adds a tail.
##
## seats() gives each seat's transform in the car. Riders are drawn at those
## transforms by the crowd view (origin at the hips, facing -Z), and the seat
## shells and lap bars here are built at the same places.

const Palette = preload("res://src/models/trains/train_palette.gd")
const Registry = preload("res://src/models/trains/registry.gd")
const Shapes = preload("res://src/models/trains/shapes.gd")
const RideCars = preload("res://src/models/trains/ride_cars.gd")
const CarLamps = preload("res://src/models/trains/car_lamps.gd")
## Hanging cars: from the car origin up to the rail they hang from.
const HANG: float = 3.4

const FRONT: int = 0
const MIDDLE: int = 1
const REAR: int = 2
## The engine in front of a train whose def has an engine_length
## (TrackRide.engine_transform): drawn on its own, with no seats.
const ENGINE: int = 3

## Body half length: cars are 2.5 m apart.
const HL: float = 1.1


## A car mesh: {"mesh": ArrayMesh, "triangles": int}. fine: the seats as the
## ride camera sees them in the car right in front of the eye (_fine_seat()),
## for the plain upright seats of the core trains; other seats stay as built.
static func build(look: Dictionary, part: int, per_car: int, fine: bool = false) -> Dictionary:
	var kit: MeshKit = MeshKit.new()
	var train: String = str(look.get("train", "sleek"))
	var c: Dictionary = _colors(look)
	if train == "kart":
		RideCars.kart_colors(c, look)
	elif part == FRONT:
		_front_colors(c)
	var seats: Array[Transform3D] = seat_list(train, per_car)
	var pack: GDScript = Registry.pack_of_train(train)
	if pack != null:
		if fine:
			c["fine"] = true
		pack.call("build_car", train, kit, c, part, seats)
		return _finish(kit, train, part)
	if RideCars.handles(train):
		RideCars.build(kit, c, train, part, seats)
		if part != ENGINE:
			RideCars.seat_parts(kit, c, train, seats)
		return _finish(kit, train, part)
	match train:
		"classic_wood":
			_classic(kit, c, part)
		"mine_cart":
			_mine(kit, c, part)
		"mouse_car":
			_mouse(kit, c, part)
		"spinning":
			_spinning(kit, c)
		"inverted":
			_inverted(kit, c, part)
		"suspended":
			_suspended(kit, c, part)
		"flying":
			_flying(kit, c, part, seats)
		"stand_up":
			_stand_up(kit, c, part)
		"hyper":
			_hyper(kit, c, part)
		"launch_rocket":
			_rocket(kit, c, part)
		"vertical_drop":
			_drop(kit, c, part, seats)
		"bobsled":
			_bobsled(kit, c, part)
		"wing":
			_wing(kit, c, part)
		"water_boat":
			_boat(kit, c)
		"junior_animal":
			_junior(kit, c, part)
		_:
			_sleek(kit, c, part)
	_seat_parts(kit, c, train, seats, fine)
	return _finish(kit, train, part)


## The car with its head and tail lamps (CarLamps), built. The lamps' places
## in car space ride on the mesh as the meta "lamps".
## Head lamps only where they can show (front cars and engines; a middle or
## rear car is never a train's first), tail lamps on every car but an engine.
static func _finish(kit: MeshKit, train: String, part: int) -> Dictionary:
	var lamps: Dictionary = CarLamps.add(kit, train, part == FRONT or part == ENGINE, part != ENGINE)
	var mesh: ArrayMesh = kit.build()
	if not lamps.is_empty():
		mesh.set_meta("lamps", lamps)
	return {"mesh": mesh, "triangles": kit.tri_count()}


## The parts of a train that differ: front, middle and rear meshes. Looks
## without a tail share the middle mesh for the rear.
static func has_rear(train: String) -> bool:
	if Registry.pack_of_train(train) != null:
		return Registry.train_flag(train, "rear")
	return train in ["launch_rocket", "junior_animal", "flying"] or RideCars.has_rear(train)


## Every car of these looks is a front car (single car trains and boats).
static func all_front(train: String) -> bool:
	if Registry.pack_of_train(train) != null:
		return Registry.train_flag(train, "all_front")
	return train in ["mouse_car", "spinning", "water_boat"] or RideCars.all_front(train)


# Seats -----------------------------------------------------------------------

## Seat transforms in a car, front row first, left before right.
static func seat_list(train: String, per_car: int) -> Array[Transform3D]:
	var pack: GDScript = Registry.pack_of_train(train)
	if pack != null:
		var own: Array[Transform3D] = []
		own.assign(pack.call("seat_list", train, per_car))
		return own
	if RideCars.handles(train):
		return RideCars.seat_list(train, per_car)
	var out: Array[Transform3D] = []
	var n: int = maxi(1, per_car)
	match train:
		"spinning":
			for i: int in n:
				var a: float = TAU * float(i) / float(n) + PI * 0.25
				var out_dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
				# Riders sit back to back, facing out.
				var b: Basis = Basis(Vector3.UP, a + PI)
				out.append(Transform3D(b, out_dir * 0.45 + Vector3(0.0, 0.55, 0.0)))
			return out
		"wing":
			var xs: Array[float] = [-1.9, -1.3, 1.3, 1.9]
			@warning_ignore("integer_division")
			var rows: int = maxi(1, (n + 3) / 4)
			for i: int in n:
				@warning_ignore("integer_division")
				var row: int = i / 4
				var z: float = _row_z(row, rows, -0.3, 0.4)
				out.append(Transform3D(Basis.IDENTITY, Vector3(xs[i % 4], 0.72, z)))
			return out
		"bobsled":
			for i: int in n:
				out.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, _row_z(i, n, -0.45, 0.55))))
			return out
	var per_row: int = 2
	var y: float = 0.55
	var span: float = 0.62
	var z0: float = -0.45
	var z1: float = 0.5
	match train:
		"inverted":
			per_row = 4
			y = 0.48
			span = 1.86
		"flying":
			per_row = 4
			y = 1.0
			span = 1.86
		"stand_up":
			per_row = 4
			y = 0.95
			span = 1.8
		"vertical_drop":
			per_row = maxi(2, mini(n, 8))
			y = 0.72
			span = 3.7
		"junior_animal":
			y = 0.5
			z0 = 0.05
			z1 = 0.05
		"water_boat":
			y = 0.32
			z0 = -0.7
			z1 = 0.75
		"suspended":
			y = 0.5
		"mine_cart":
			y = 0.5
		"classic_wood":
			y = 0.52
		"hyper":
			y = 0.5
	@warning_ignore("integer_division")
	var rows: int = maxi(1, (n + per_row - 1) / per_row)
	for i: int in n:
		@warning_ignore("integer_division")
		var row: int = i / per_row
		var col: int = i % per_row
		var x: float = 0.0 if per_row == 1 else lerpf(-span * 0.5, span * 0.5, float(col) / float(per_row - 1))
		var z: float = _row_z(row, rows, z0, z1)
		var yy: float = y
		if train == "hyper" and rows > 1:
			yy += 0.12 * float(row)
		var b: Basis = Basis.IDENTITY
		if train == "flying":
			# Face down, head forward.
			b = Basis(Vector3.RIGHT, -PI * 0.5)
			z = _row_z(row, rows, 0.0, 0.6) + 0.3
		out.append(Transform3D(b, Vector3(x, yy, z)))
	return out


static func _row_z(row: int, rows: int, z0: float, z1: float) -> float:
	if rows <= 1:
		return (z0 + z1) * 0.5
	return lerpf(z0, z1, float(row) / float(rows - 1))


## Seat shells, headrests and lap bars at each seat.
static func _seat_parts(kit: MeshKit, c: Dictionary, train: String, seats: Array[Transform3D], fine: bool = false) -> void:
	var shell: Color = c["seat"]
	var bar: Color = c["bar"]
	for s: Transform3D in seats:
		if fine and _fine_seat(kit, c, train, s):
			continue
		match train:
			"flying":
				# A padded shell over the back, and shoulder pads.
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.25)), Vector3(0.22, 0.42, 0.07), shell)
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.2)), Vector3(0.24, 0.06, 0.12), bar)
			"stand_up":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.45, 0.2)), Vector3(0.05, 0.45, 0.05), bar, 0.0)
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.52, 0.12)), Vector3(0.22, 0.05, 0.14), bar)
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.2)), Vector3(0.2, 0.28, 0.05), shell)
			"inverted":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.22)), Vector3(0.24, 0.4, 0.07), shell)
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, 0.02)), Vector3(0.22, 0.06, 0.24), shell)
				# Over the shoulder bar.
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.74, 0.1)), Vector3(0.18, 0.05, 0.16), bar)
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.4, -0.12)), Vector3(0.14, 0.3, 0.05), bar)
			"spinning":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.2)), Vector3(0.3, 0.32, 0.06), shell)
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, -0.25)), Vector3(0.24, 0.04, 0.04), bar, 0.0)
			"bobsled":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.24)), Vector3(0.26, 0.24, 0.05), shell)
			"water_boat", "mine_cart", "classic_wood":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, 0.24)), Vector3(0.27, 0.26, 0.06), shell)
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, -0.3)), Vector3(0.24, 0.03, 0.03), bar, 0.0)
			_:
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.24)), Vector3(0.25, 0.34, 0.06), shell)
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.68, 0.26)), Vector3(0.16, 0.1, 0.06), c["accent"])
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.24, -0.28)), Vector3(0.22, 0.035, 0.035), bar, 0.0)
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, -0.24)), Vector3(0.03, 0.12, 0.03), bar, 0.0)


## The seat seen from right behind it, for the car in front of the ride
## camera's eye: a padded front, a rounded shell in the train's own color with
## seams in its second color, a lower shaped headrest in the second color on
## two short stems, a grab bar across the back for the rider behind, and the
## lap bar. Flying and inverted seats get the shell and a padded harness over
## the shoulders, bobsled seats a low shell and a grab bar. False for seats it
## does not know: those are built plain. Pack trains build their own fine
## seats through fine_lap(), fine_otsr() and fine_pad() (c["fine"]).
static func _fine_seat(kit: MeshKit, c: Dictionary, train: String, s: Transform3D) -> bool:
	match train:
		"flying":
			# The rider lies face down: the shell is over the back, the
			# shoulder pads round at its top end.
			fine_back(kit, c, s, 0.25, 0.42, 0.22, 0.21, false)
			for sx: float in [-1.0, 1.0]:
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(sx * 0.13, 0.62, 0.17)), Vector3(0.09, 0.06, 0.12), c["trim"], 0.04, 1)
			kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.27)), Vector3(0.05, 0.05, 0.04), c["bar"], 0.0)
			return true
		"inverted":
			kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, 0.02)), Vector3(0.22, 0.06, 0.24), c["seat"], 0.04, 1)
			fine_back(kit, c, s, 0.27, 0.31, 0.24, 0.19, false)
			_harness(kit, c, s, 0.52, 0.24)
			return true
		"bobsled":
			fine_back(kit, c, s, 0.22, 0.24, 0.26, 0.205, true)
			return true
		"stand_up", "spinning":
			return false
	var low: bool = train in ["water_boat", "mine_cart", "classic_wood"]
	var y: float = 0.18 if low else 0.25
	var hy: float = 0.26 if low else 0.34
	var hx: float = 0.27 if low else 0.25
	fine_back(kit, c, s, y, hy, hx, 0.225, true)
	if not low:
		fine_headrest(kit, c, s, y + hy, 0.262)
	# The lap bar, as on the plain seat.
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22 if low else 0.24, -0.29 if low else -0.28)), Vector3(0.24 if low else 0.22, 0.035, 0.035), c["bar"], 0.0)
	if not low:
		kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, -0.24)), Vector3(0.03, 0.12, 0.03), c["bar"], 0.0)
	return true


## A seat back as the rider behind sees it: the padded front (c["seat"]) at
## z, the hard shell in the train's color behind it with two upright seams
## and one across in the second color, and with grab a grab bar on two stand
## offs across its back. y, hy and hx: the back's middle height, half height
## and half width in seat space.
static func fine_back(kit: MeshKit, c: Dictionary, s: Transform3D, y: float, hy: float, hx: float, z: float, grab: bool) -> void:
	var shell: Color = c["body"]
	var seam: Color = c["trim"]
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, y, z)), Vector3(hx - 0.015, hy - 0.015, 0.045), c["seat"], 0.03, 1)
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, y, z + 0.05)), Vector3(hx, hy, 0.03), shell, 0.028, 2)
	for sx: float in [-1.0, 1.0]:
		kit.box(s * Transform3D(Basis.IDENTITY, Vector3(sx * hx * 0.42, y, z + 0.082)), Vector3(0.007, hy - 0.06, 0.004), seam, 0.0)
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, y + hy - 0.07, z + 0.082)), Vector3(hx - 0.05, 0.007, 0.004), seam, 0.0)
	if not grab:
		return
	var gy: float = y + hy - 0.16
	var bar: Color = c["bar"]
	kit.cylinder(s * Vector3(-hx * 0.62, gy, z + 0.11), s * Vector3(hx * 0.62, gy, z + 0.11), 0.018, 0.018, 8, bar, true, true)
	for sx2: float in [-1.0, 1.0]:
		kit.cylinder(s * Vector3(sx2 * hx * 0.62, gy, z + 0.075), s * Vector3(sx2 * hx * 0.62, gy, z + 0.11), 0.014, 0.014, 6, bar, false, true)


## The headrest in the second color: rounded, narrower at the top, on two
## steel stems from the top of the back at top, and low, so the rider's head
## and the track ahead show over it. round false: one bevel step less (300
## triangles less), for seats that have more parts.
static func fine_headrest(kit: MeshKit, c: Dictionary, s: Transform3D, top: float, z: float, round: bool = true) -> void:
	var pad: Color = c["trim"]
	for sx: float in [-1.0, 1.0]:
		kit.cylinder(s * Vector3(sx * 0.07, top - 0.01, z), s * Vector3(sx * 0.07, top + 0.03, z), 0.012, 0.012, 6, c["steel"], false, true)
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, top + 0.075, z)), Vector3(0.15, 0.05, 0.058), pad, 0.045, 2 if round else 1)
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, top + 0.122, z)), Vector3(0.1, 0.018, 0.05), pad, 0.015, 1)
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, top + 0.075, z + 0.059)), Vector3(0.1, 0.005, 0.004), c["body"], 0.0)


## The padded harness over the shoulders, from behind: two round collars in
## the bar color rising from the back to the shoulders at top, bending over
## them beside the head and down the chest, and a padded headrest in the
## second color between them, low enough that the head shows over it.
## w: the seat's half width.
static func _harness(kit: MeshKit, c: Dictionary, s: Transform3D, top: float, w: float) -> void:
	var bar: Color = c["bar"]
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * w * 0.72
		var pts: Array[Vector3] = [Vector3(x, top - 0.1, 0.21), Vector3(x, top + 0.04, 0.18), Vector3(x * 1.05, top + 0.06, 0.02), Vector3(x * 1.05, top - 0.05, -0.12), Vector3(x * 0.75, top - 0.34, -0.15)]
		for i: int in pts.size() - 1:
			kit.cylinder(s * pts[i], s * pts[i + 1], 0.04, 0.04, 6, bar, false, true)
		for i2: int in range(1, pts.size() - 1):
			kit.sphere(s * pts[i2], 0.04, bar, 6, 3, true)
	fine_headrest(kit, c, s, top + 0.06, 0.262, false)


## A pack train's seat with a lap bar only, fine (c["fine"]): pan, the fine
## back and headrest, and the T bar over the lap. w: half width.
static func fine_lap(kit: MeshKit, c: Dictionary, s: Transform3D, w: float) -> void:
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, 0.02)), Vector3(w, 0.045, 0.2), c["seat"], 0.03, 1)
	fine_back(kit, c, s, 0.25, 0.31, w, 0.2, true)
	fine_headrest(kit, c, s, 0.56, 0.237)
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, -0.22)), Vector3(w * 0.85, 0.03, 0.04), c["bar"], 0.0)
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.06, -0.2)), Vector3(0.03, 0.11, 0.03), c["bar"], 0.0)


## A pack train's seat with a harness over the shoulders, fine (c["fine"]).
static func fine_otsr(kit: MeshKit, c: Dictionary, s: Transform3D, w: float) -> void:
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, 0.02)), Vector3(w, 0.045, 0.2), c["seat"], 0.03, 1)
	fine_back(kit, c, s, 0.28, 0.3, w, 0.2, false)
	_harness(kit, c, s, 0.52, w)


## A pack train's low seat, fine (c["fine"]): a rounded pan and, with back,
## a low fine back with a grab bar.
static func fine_pad(kit: MeshKit, c: Dictionary, s: Transform3D, back: bool) -> void:
	kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.08, 0.0)), Vector3(0.22, 0.05, 0.21), c["seat"], 0.03, 1)
	if back:
		fine_back(kit, c, s, 0.2, 0.26, 0.22, 0.2, true)


# Helpers ---------------------------------------------------------------------

static func _colors(look: Dictionary) -> Dictionary:
	var body: Color = look.get("train_color", Palette.color("blue")) as Color
	var trim: Color = look.get("trim", Palette.color("white")) as Color
	return {
		"body": ModelStyle.gloss(body),
		"body_dark": ModelStyle.gloss(Palette.shade(body, 0.72)),
		"trim": ModelStyle.gloss(trim),
		"white": ModelStyle.gloss(Palette.color("white")),
		"seat": ModelStyle.gloss(Palette.color("warm_white")),
		"floor": ModelStyle.gloss(Palette.shade(body, 0.55)),
		"glass": ModelStyle.glass(Palette.color("glass")),
		"dark": ModelStyle.gloss(Palette.color("navy")),
		"bar": ModelStyle.metal(Palette.color("gold")),
		"gold": ModelStyle.metal(Palette.color("gold")),
		"steel": ModelStyle.metal(Palette.color("steel")),
		"chassis": ModelStyle.metal(Palette.color("steel_dark")),
		"wheel": ModelStyle.gloss(Palette.color("rubber")),
		"light": ModelStyle.glow(Palette.color("bulb")),
		"red_light": ModelStyle.glow(Palette.color("red")),
		"green_light": ModelStyle.glow(Palette.color("mint")),
		"pink": ModelStyle.gloss(Palette.color("pink")),
		"eye": ModelStyle.gloss(Palette.color("navy")),
		"accent": ModelStyle.gloss(look.get("rail", Palette.color("yellow")) as Color),
	}


## The front car is a lighter, brighter copy of the body color, so the head
## of a train stands out at play zoom. (Trading body and trim gave a white
## front car that was lost against white supports and pale track.)
static func _front_colors(c: Dictionary) -> void:
	var body: Color = c["body"]
	var light: Color = Color.from_hsv(body.h, minf(body.s * 1.05, 1.0), minf(body.v * 1.1 + 0.08, 1.0)).lightened(0.22)
	light.a = body.a
	c["body"] = light


## A side profile (z, y) pushed out to both sides by half_w.
static func hull(kit: MeshKit, profile: PackedVector2Array, half_w: float, col: Color, x: float = 0.0) -> void:
	var b: Basis = Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	kit.extrude(profile, -half_w, half_w, col, Transform3D(b, Vector3(x, 0.0, 0.0)))


## A front profile (x, y) pushed along z from z0 to z1.
static func slab(kit: MeshKit, profile: PackedVector2Array, z0: float, z1: float, col: Color) -> void:
	var b: Basis = Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
	kit.extrude(profile, z0, z1, col, Transform3D(b, Vector3.ZERO))


## A shape spun around an axis that runs along -Z from z_start (profile is
## (radius, distance forward)).
static func nose(kit: MeshKit, profile: PackedVector2Array, at: Vector3, col: Color, sides: int = 10) -> void:
	var b: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	kit.lathe(Transform3D(b, at), profile, sides, col, true)


static func ball(kit: MeshKit, at: Vector3, r: float, col: Color, sides: int = 8, rings: int = 5) -> void:
	kit.sphere(at, r, col, sides, rings, true)


static func disc_x(kit: MeshKit, at: Vector3, r: float, thick: float, col: Color, sides: int = 10) -> void:
	kit.cylinder(at - Vector3(thick * 0.5, 0, 0), at + Vector3(thick * 0.5, 0, 0), r, r, sides, col, true, false)


## Wheel carriers on both rails at two places, with wheels on the outside.
static func bogies(kit: MeshKit, c: Dictionary, gauge: float, y: float, zs: Array[float]) -> void:
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			kit.box(Transform3D(Basis.IDENTITY, Vector3(s * gauge, y + 0.17, z)), Vector3(0.11, 0.07, 0.26), c["chassis"], 0.0)
			for dz: float in [-0.15, 0.15]:
				disc_x(kit, Vector3(s * (gauge + 0.15), y + 0.1, z + dz), 0.1, 0.07, c["wheel"], 8)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.2, z)), Vector3(gauge, 0.04, 0.06), c["chassis"], 0.0)


static func headlights(kit: MeshKit, c: Dictionary, z: float, y: float, x: float) -> void:
	for s: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(s * x, y, z + 0.04), Vector3(s * x, y, z - 0.03), 0.1, 0.1, 8, c["gold"], true, false)
		kit.cylinder(Vector3(s * x, y, z - 0.03), Vector3(s * x, y, z - 0.06), 0.075, 0.075, 8, c["light"], true, false)


## Two big friendly eyes looking forward.
static func eyes(kit: MeshKit, c: Dictionary, at: Vector3, apart: float, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		var e: Vector3 = at + Vector3(s * apart, 0.0, 0.0)
		ball(kit, e, r, c["white"], 8, 5)
		ball(kit, e + Vector3(s * r * 0.1, r * 0.05, -r * 0.72), r * 0.45, c["eye"], 6, 4)
		ball(kit, e + Vector3(s * r * 0.1 - r * 0.12, r * 0.25, -r * 1.02), r * 0.13, c["white"], 4, 3)


# Looks -----------------------------------------------------------------------

## The default: a glossy open car with a stripe and a trim rail, and on the
## front car a rounded nose with a windscreen, a chrome bumper and headlights.
static func _sleek(kit: MeshKit, c: Dictionary, part: int) -> void:
	bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	tub(kit, c, -1.05, 1.05, 0.42, 0.74, 0.66)
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.665, 0.5, 0.0)), Vector3(0.012, 0.05, 1.0), c["trim"], 0.0)
	if part == FRONT:
		var n: PackedVector2Array = PackedVector2Array([Vector2(-1.0, 0.27), Vector2(-1.75, 0.27), Vector2(-1.95, 0.38), Vector2(-1.88, 0.55), Vector2(-1.5, 0.72), Vector2(-1.0, 0.78)])
		hull(kit, n, 0.62, c["body"])
		hull(kit, PackedVector2Array([Vector2(-1.9, 0.48), Vector2(-1.97, 0.4), Vector2(-1.5, 0.4), Vector2(-1.45, 0.48)]), 0.63, c["trim"])
		# A raked windscreen of smoked plastic. Not the glass finish: that is
		# a window lit from inside at night, and the front rider looks over it.
		var ws: Transform3D = Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0.0, 0.88, -1.12))
		kit.box(ws, Vector3(0.5, 0.13, 0.02), ModelStyle.gloss(Palette.shade(Palette.color("glass"), 0.42)), 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, -1.97)), Vector3(0.52, 0.06, 0.05), c["steel"], 0.0)
		headlights(kit, c, -1.9, 0.5, 0.36)


## Low sides, chevrons, a stepped rear row and a long pointed nose with a fin.
static func _hyper(kit: MeshKit, c: Dictionary, part: int) -> void:
	bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	tub(kit, c, -1.05, 1.05, 0.4, 0.62, 0.64)
	for z: float in [-0.55, 0.35]:
		hull(kit, PackedVector2Array([Vector2(z, 0.3), Vector2(z - 0.3, 0.46), Vector2(z, 0.6), Vector2(z + 0.15, 0.6), Vector2(z - 0.15, 0.46), Vector2(z + 0.15, 0.3)]), 0.655, c["trim"])
	if part == FRONT:
		hull(kit, PackedVector2Array([Vector2(-1.0, 0.27), Vector2(-2.2, 0.3), Vector2(-2.3, 0.38), Vector2(-1.6, 0.6), Vector2(-1.0, 0.66)]), 0.6, c["body"])
		# The nose fin stays low, under the front rider's view of the track.
		hull(kit, PackedVector2Array([Vector2(-1.75, 0.55), Vector2(-1.2, 0.65), Vector2(-1.12, 0.92), Vector2(-1.28, 0.92)]), 0.05, c["trim"])
		headlights(kit, c, -2.05, 0.42, 0.34)


## A timber style car with gold rails, bench seats and, on the front car, a
## tall rounded dash with a gold star and a lamp.
static func _classic(kit: MeshKit, c: Dictionary, part: int) -> void:
	bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	tub(kit, c, -1.08, 1.08, 0.4, 0.82, 0.68)
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.685, 0.56, 0.0)), Vector3(0.012, 0.025, 1.0), c["gold"], 0.0)
	if part == FRONT:
		hull(kit, PackedVector2Array([Vector2(-1.04, 0.27), Vector2(-1.5, 0.27), Vector2(-1.6, 0.62), Vector2(-1.5, 1.05), Vector2(-1.3, 1.22), Vector2(-1.04, 1.15)]), 0.66, c["body"])
		hull(kit, PackedVector2Array([Vector2(-1.5, 1.05), Vector2(-1.3, 1.22), Vector2(-1.04, 1.15), Vector2(-1.04, 1.22), Vector2(-1.3, 1.3), Vector2(-1.55, 1.1)]), 0.68, c["gold"])
		_star(kit, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, -1.605)), 0.24, c["gold"])
		kit.cylinder(Vector3(0.0, 1.32, -1.3), Vector3(0.0, 1.32, -1.48), 0.12, 0.12, 8, c["gold"], true, false)
		kit.cylinder(Vector3(0.0, 1.32, -1.48), Vector3(0.0, 1.32, -1.51), 0.09, 0.09, 8, c["light"], true, false)


## A riveted tub with iron bands. The front car pulls a little engine with a
## boiler, a stack, a bell dome and a cow catcher.
static func _mine(kit: MeshKit, c: Dictionary, part: int) -> void:
	bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	slab(kit, PackedVector2Array([Vector2(-0.5, 0.26), Vector2(0.5, 0.26), Vector2(0.6, 0.44), Vector2(-0.6, 0.44)]), -1.02, 1.02, c["body"])
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis(Vector3.BACK, s * -0.18), Vector3(s * 0.64, 0.62, 0.0)), Vector3(0.06, 0.2, 1.02), c["body"])
	for z: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, z)), Vector3(0.62, 0.17, 0.06), c["body"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 0.0)), Vector3(0.56, 0.012, 0.95), c["floor"], 0.0)
	for z: float in [-0.98, 0.0, 0.98]:
		for s: float in [-1.0, 1.0]:
			kit.box(Transform3D(Basis(Vector3.BACK, s * -0.18), Vector3(s * 0.71, 0.6, z)), Vector3(0.015, 0.24, 0.07), c["chassis"], 0.0)
	if part == FRONT:
		kit.block(Vector3(-0.5, 0.2, -3.0), Vector3(0.5, 0.42, -1.12), c["chassis"], 0.0)
		# A low cab, so the front riders look over it at the engine (the ride
		# camera sits in the front seat).
		kit.block(Vector3(-0.62, 0.42, -1.55), Vector3(0.62, 1.02, -1.15), c["body_dark"])
		kit.block(Vector3(-0.72, 1.02, -1.64), Vector3(0.72, 1.12, -1.12), c["accent"])
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, -1.15)), Vector3(0.4, 0.14, 0.02), c["glass"], 0.0)
		nose(kit, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.42, 0.0), Vector2(0.42, 1.2), Vector2(0.38, 1.28), Vector2(0.0, 1.3)]), Vector3(0.0, 0.8, -1.55), c["body"], 10)
		for z: float in [-1.9, -2.5]:
			nose(kit, PackedVector2Array([Vector2(0.44, 0.0), Vector2(0.44, 0.08)]), Vector3(0.0, 0.8, z), c["gold"], 10)
		kit.cylinder(Vector3(0.0, 1.1, -2.5), Vector3(0.0, 1.6, -2.5), 0.13, 0.26, 8, c["dark"], true, true)
		ball(kit, Vector3(0.0, 1.22, -2.0), 0.18, c["gold"], 8, 4)
		hull(kit, PackedVector2Array([Vector2(-2.85, 0.2), Vector2(-3.25, 0.2), Vector2(-2.85, 0.62)]), 0.5, c["accent"])
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, -2.88)), Vector3(0.14, 0.12, 0.1), c["gold"], 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, -2.99)), Vector3(0.1, 0.09, 0.02), c["light"], 0.0)
		for z: float in [-1.4, -2.0, -2.6]:
			for s: float in [-1.0, 1.0]:
				disc_x(kit, Vector3(s * 0.56, 0.28, z), 0.24 if z < -1.5 else 0.18, 0.06, c["accent"], 10)


## A single rounded car with a friendly face: tall ears, big eyes and a nose.
static func _mouse(kit: MeshKit, c: Dictionary, part: int) -> void:
	bogies(kit, c, 0.45, 0.0, [-0.7, 0.7])
	tub(kit, c, -1.0, 1.08, 0.42, 0.76, 0.64)
	kit.block(Vector3(-0.69, 0.28, -1.0), Vector3(0.69, 0.38, 1.1), c["wheel"])
	hull(kit, PackedVector2Array([Vector2(-0.95, 0.28), Vector2(-1.2, 0.36), Vector2(-1.24, 0.66), Vector2(-1.1, 0.86), Vector2(-0.95, 0.88)]), 0.6, c["body"])
	for s: float in [-1.0, 1.0]:
		var e: Vector3 = Vector3(s * 0.4, 1.22, -0.98)
		var tilt: Basis = Basis(Vector3.BACK, -s * 0.35)
		kit.sphere(e, 0.3, c["body"], 10, 5, true, Vector3(0.75, 1.1, 0.2), tilt)
		kit.sphere(e + Vector3(0.0, 0.0, -0.05), 0.2, c["pink"], 8, 4, true, Vector3(0.75, 1.1, 0.12), tilt)
	eyes(kit, c, Vector3(0.0, 0.8, -1.12), 0.23, 0.14)
	ball(kit, Vector3(0.0, 0.56, -1.26), 0.11, c["pink"], 8, 4)
	for s: float in [-1.0, 1.0]:
		for dy: float in [-0.04, 0.05]:
			kit.box(Transform3D(Basis(Vector3.BACK, s * dy * 3.0), Vector3(s * 0.32, 0.55 + dy, -1.24)), Vector3(0.17, 0.012, 0.012), c["eye"], 0.0)


## A round tub with stripes, four seats back to back, a hub with a gold ball
## and bulbs round the rim.
static func _spinning(kit: MeshKit, c: Dictionary) -> void:
	bogies(kit, c, 0.45, 0.0, [-0.55, 0.55])
	kit.block(Vector3(-0.6, 0.24, -0.8), Vector3(0.6, 0.36, 0.8), c["chassis"], 0.0)
	var prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.32), Vector2(0.95, 0.32), Vector2(1.1, 0.48), Vector2(1.12, 0.72), Vector2(1.02, 0.82), Vector2(0.92, 0.78), Vector2(0.92, 0.42)])
	var stripes: PackedColorArray = PackedColorArray([c["body"], c["body"], c["trim"]])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3.ZERO), prof, 18, c["body"], true, 0.0, stripes)
	kit.cylinder(Vector3(0.0, 0.4, 0.0), Vector3(0.0, 0.42, 0.0), 0.93, 0.93, 18, c["floor"], true, false)
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3.ZERO), PackedVector2Array([Vector2(1.14, 0.6), Vector2(1.16, 0.68), Vector2(1.14, 0.76)]), 18, c["gold"], true)
	kit.cylinder(Vector3(0.0, 0.4, 0.0), Vector3(0.0, 1.05, 0.0), 0.16, 0.12, 8, c["gold"], false)
	ball(kit, Vector3(0.0, 1.12, 0.0), 0.16, c["gold"], 8, 5)
	for k: int in 8:
		var a: float = TAU * float(k) / 8.0
		kit.box(Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 1.13, 0.6, cos(a) * 1.13)), Vector3(0.05, 0.05, 0.05), c["light"], 0.0)


## Hanging cars: wheels in the rails above, an arm down, four seats in a row
## with over the shoulder bars. The front car has a pointed fairing.
static func _inverted(kit: MeshKit, c: Dictionary, part: int) -> void:
	_hanger(kit, c, 1.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.82, 0.12)), Vector3(1.12, 0.08, 0.2), c["body"])
	if part == FRONT:
		nose(kit, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.4, 0.5), Vector2(0.0, 0.85)]), Vector3(0.0, HANG - 0.42, -1.05), c["body"], 10)
		headlights(kit, c, -1.72, HANG - 0.45, 0.18)


## Arm and wheel carrier for the hanging looks. arm_to is where the arm ends.
static func _hanger(kit: MeshKit, c: Dictionary, arm_to: float) -> void:
	var top: float = HANG
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, top - 0.32, 0.0)), Vector3(0.62, 0.12, 0.95), c["chassis"], 0.0)
	for z: float in [-0.7, 0.7]:
		for s: float in [-1.0, 1.0]:
			disc_x(kit, Vector3(s * 0.4, top - 0.12, z), 0.1, 0.07, c["wheel"], 8)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, top - 0.55, 0.0)), Vector3(0.55, 0.12, 1.0), c["body"])
	var mid: float = (top - 0.6 + arm_to) * 0.5
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, mid, 0.15)), Vector3(0.12, (top - 0.6 - arm_to) * 0.5, 0.18), c["body_dark"])


## A rounded gondola under a pivot arm. The view swings it in turns.
static func _suspended(kit: MeshKit, c: Dictionary, part: int) -> void:
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, HANG - 0.32, 0.0)), Vector3(0.55, 0.12, 0.9), c["chassis"], 0.0)
	for z: float in [-0.65, 0.65]:
		for s: float in [-1.0, 1.0]:
			disc_x(kit, Vector3(s * 0.4, HANG - 0.12, z), 0.1, 0.07, c["wheel"], 8)
	# The canopy sits well over the riders' heads, so the front rider sees
	# out under it.
	for z: float in [-0.75, 0.75]:
		kit.cylinder(Vector3(0.0, HANG - 0.42, z), Vector3(0.0, 1.62, z), 0.06, 0.06, 6, c["steel"], false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.62, 0.0)), Vector3(0.66, 0.06, 0.82), c["accent"])
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.75, 0.75]:
			kit.cylinder(Vector3(s * 0.6, 1.6, z), Vector3(s * 0.6, 0.7, z), 0.03, 0.03, 4, c["steel"], false, false)
	hull(kit, PackedVector2Array([Vector2(1.05, 0.12), Vector2(-1.05, 0.12), Vector2(-1.25, 0.32), Vector2(1.25, 0.32)]), 0.62, c["body"])
	tub(kit, c, -1.15, 1.15, 0.32, 0.72, 0.68, 0.3)
	if part == FRONT:
		hull(kit, PackedVector2Array([Vector2(-1.15, 0.14), Vector2(-1.6, 0.35), Vector2(-1.55, 0.62), Vector2(-1.15, 0.74)]), 0.5, c["body"])
		headlights(kit, c, -1.58, 0.48, 0.22)


## Riders lie face down under a shell. Little wings on every car, a nose on
## the front one and a tail fin on the last.
static func _flying(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	_hanger(kit, c, 1.75)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.62, 0.3)), Vector3(1.12, 0.07, 0.12), c["body"])
	for s: float in [-1.0, 1.0]:
		var root: Vector3 = Vector3(s * 1.1, 1.62, 0.3)
		kit.tri_flat(root + Vector3(0, 0, -0.3), root + Vector3(0, 0, 0.35), root + Vector3(s * 0.7, 0.0, 0.45), c["trim"], Vector3.UP)
		kit.tri_flat(root + Vector3(0, 0, -0.3), root + Vector3(0, 0, 0.35), root + Vector3(s * 0.7, 0.0, 0.45), c["trim"], Vector3.DOWN)
		kit.box(Transform3D(Basis.IDENTITY, root + Vector3(s * 0.68, 0.0, 0.42)), Vector3(0.05, 0.05, 0.05), c["red_light"] if s < 0.0 else c["green_light"], 0.0)
	for st: Transform3D in seats:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(st.origin.x, 1.45, 0.3)), Vector3(0.04, 0.16, 0.04), c["chassis"], 0.0)
	if part == FRONT:
		nose(kit, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.38, 0.5), Vector2(0.0, 0.9)]), Vector3(0.0, HANG - 0.45, -1.05), c["body"], 10)
		headlights(kit, c, -1.75, HANG - 0.48, 0.18)
	if part == REAR:
		hull(kit, PackedVector2Array([Vector2(0.9, HANG - 0.45), Vector2(1.5, HANG - 0.45), Vector2(1.7, HANG + 0.35), Vector2(1.45, HANG + 0.35)]), 0.04, c["trim"])


## A low deck, four riders standing in a row inside gold frames.
static func _stand_up(kit: MeshKit, c: Dictionary, part: int) -> void:
	bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	hull(kit, PackedVector2Array([Vector2(HL, 0.3), Vector2(-HL, 0.3), Vector2(-HL - 0.05, 0.5), Vector2(HL, 0.5)]), 1.2, c["body"])
	hull(kit, PackedVector2Array([Vector2(HL + 0.01, 0.38), Vector2(-HL - 0.06, 0.38), Vector2(-HL - 0.06, 0.44), Vector2(HL + 0.01, 0.44)]), 1.21, c["trim"])
	if part == FRONT:
		hull(kit, PackedVector2Array([Vector2(-HL, 0.3), Vector2(-1.7, 0.34), Vector2(-1.62, 0.58), Vector2(-HL, 0.66)]), 1.0, c["body"])
		headlights(kit, c, -1.66, 0.46, 0.6)


## A long rocket: a pointed nose cone up front, fins on each car, and a glowing
## nozzle on the last car.
static func _rocket(kit: MeshKit, c: Dictionary, part: int) -> void:
	bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	tub(kit, c, -1.05, 1.05, 0.42, 0.72, 0.64)
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis(Vector3.BACK, s * 0.25), Vector3(s * 0.95, 0.52, 0.75)), Vector3(0.3, 0.035, 0.24), c["trim"])
	if part == FRONT:
		nose(kit, PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.6, 0.0), Vector2(0.55, 0.5), Vector2(0.3, 1.05), Vector2(0.0, 1.35)]), Vector3(0.0, 0.5, -1.05), c["body"], 12)
		nose(kit, PackedVector2Array([Vector2(0.58, 0.25), Vector2(0.59, 0.4)]), Vector3(0.0, 0.5, -1.05), c["trim"], 12)
		ball(kit, Vector3(0.0, 0.5, -2.42), 0.08, c["light"], 6, 4)
		headlights(kit, c, -1.4, 0.45, 0.4)
	if part == REAR:
		nose(kit, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.35, -0.45), Vector2(0.0, -0.45)]), Vector3(0.0, 0.5, 1.05), c["steel"], 10)
		kit.cylinder(Vector3(0.0, 0.5, 1.49), Vector3(0.0, 0.5, 1.52), 0.3, 0.3, 10, ModelStyle.glow(Palette.color("orange")), true, false)


## A wide floorless car: a long beam with a row of seats and a glowing light
## bar across the front car.
static func _drop(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	kit.block(Vector3(-0.6, 0.24, -HL), Vector3(0.6, 0.34, HL), c["chassis"], 0.0)
	hull(kit, PackedVector2Array([Vector2(0.75, 0.3), Vector2(-0.3, 0.3), Vector2(-0.5, 0.55), Vector2(0.75, 0.62)]), 2.12, c["body"])
	hull(kit, PackedVector2Array([Vector2(0.76, 0.5), Vector2(-0.42, 0.5), Vector2(-0.46, 0.56), Vector2(0.76, 0.6)]), 2.13, c["trim"])
	for s: Transform3D in seats:
		kit.box(Transform3D(Basis.IDENTITY, s.origin + Vector3(0.0, -0.32, 0.12)), Vector3(0.05, 0.08, 0.05), c["chassis"], 0.0)
	if part == FRONT:
		hull(kit, PackedVector2Array([Vector2(-0.45, 0.3), Vector2(-0.85, 0.3), Vector2(-0.8, 0.5), Vector2(-0.45, 0.58)]), 2.0, c["body"])
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.4, -0.87)), Vector3(1.85, 0.05, 0.02), c["light"], 0.0)


## A sled in the trough: a pointed nose, a racing stripe and steel runners.
static func _bobsled(kit: MeshKit, c: Dictionary, part: int) -> void:
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.32, -0.24, 0.0)), Vector3(0.04, 0.05, HL - 0.05), c["steel"], 0.0)
	hull(kit, PackedVector2Array([Vector2(HL, -0.2), Vector2(-0.9, -0.2), Vector2(-HL, 0.0), Vector2(-HL, 0.08), Vector2(HL, 0.08)]), 0.48, c["body"])
	tub(kit, c, -HL, HL, 0.06, 0.42, 0.48, 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.43, 0.0)), Vector3(0.09, 0.02, HL), c["trim"], 0.0)
	if part == FRONT:
		nose(kit, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.45, 0.0), Vector2(0.32, 0.4), Vector2(0.0, 0.65)]), Vector3(0.0, 0.12, -HL + 0.02), c["body"], 10)
		for s: float in [-1.0, 1.0]:
			disc_x(kit, Vector3(s * 0.49, 0.22, -0.7), 0.15, 0.02, c["white"], 10)
		ball(kit, Vector3(0.0, 0.14, -1.72), 0.07, c["light"], 6, 4)


## Seats out on wings to both sides of the rail, with red and green lights on
## the wing tips and a fin on the front car.
static func _wing(kit: MeshKit, c: Dictionary, part: int) -> void:
	bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.0)), Vector3(0.38, 0.14, HL - 0.05), c["body"])
	var wing: PackedVector2Array = PackedVector2Array([Vector2(0.35, 0.36), Vector2(-0.45, 0.36), Vector2(-0.6, 0.5), Vector2(0.35, 0.52)])
	hull(kit, wing, 2.1, c["body"])
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 2.12, 0.45, -0.1)), Vector3(0.06, 0.08, 0.35), c["trim"], 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 2.2, 0.45, -0.32)), Vector3(0.04, 0.04, 0.04), c["red_light"] if s < 0.0 else c["green_light"], 0.0)
	if part == FRONT:
		hull(kit, PackedVector2Array([Vector2(-HL + 0.1, 0.3), Vector2(-1.7, 0.36), Vector2(-HL, 1.1), Vector2(-0.8, 1.1)]), 0.06, c["trim"])
		nose(kit, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0.0), Vector2(0.3, 0.4), Vector2(0.0, 0.62)]), Vector3(0.0, 0.42, -HL + 0.05), c["body"], 10)
		headlights(kit, c, -1.6, 0.42, 0.16)


## A round nosed boat with a white rim and a rubber bumper.
static func _boat(kit: MeshKit, c: Dictionary) -> void:
	hull(kit, PackedVector2Array([Vector2(1.15, -0.15), Vector2(-0.9, -0.15), Vector2(-1.3, 0.12), Vector2(-1.38, 0.24), Vector2(1.2, 0.24), Vector2(1.25, 0.1)]), 0.85, c["body"])
	tub(kit, c, -1.2, 1.18, 0.22, 0.55, 0.86, 0.2)
	kit.block(Vector3(-0.92, -0.02, -1.0), Vector3(0.92, 0.1, 1.1), c["wheel"])
	hull(kit, PackedVector2Array([Vector2(-1.15, 0.2), Vector2(-1.5, 0.3), Vector2(-1.45, 0.62), Vector2(-1.15, 0.62)]), 0.5, c["body"])
	ball(kit, Vector3(0.0, 0.52, -1.5), 0.08, c["light"], 6, 4)


## A friendly invented creature: a round head with big eyes, rosy cheeks and
## two antennae on the front car, spotted body cars, and a curly tail last.
static func _junior(kit: MeshKit, c: Dictionary, part: int) -> void:
	bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	tub(kit, c, -1.05, 1.05, 0.4, 0.72, 0.64)
	for z: float in [-0.6, 0.15, 0.75]:
		for s: float in [-1.0, 1.0]:
			disc_x(kit, Vector3(s * 0.645, 0.52 + (0.05 if z > 0.0 else -0.02), z), 0.12 if z != 0.15 else 0.09, 0.02, c["white"], 8)
	for z: float in [-0.75, 0.75]:
		for s: float in [-1.0, 1.0]:
			ball(kit, Vector3(s * 0.5, 0.22, z), 0.13, c["body_dark"], 6, 4)
	if part == FRONT:
		# Low enough that the front rider sees the track over it.
		var head: Vector3 = Vector3(0.0, 0.86, -1.3)
		kit.sphere(head, 0.55, c["body"], 12, 7, true, Vector3(1.0, 0.92, 0.9))
		eyes(kit, c, head + Vector3(0.0, 0.12, -0.38), 0.21, 0.16)
		for s: float in [-1.0, 1.0]:
			ball(kit, head + Vector3(s * 0.36, -0.15, -0.36), 0.08, c["pink"], 6, 3)
			var tip: Vector3 = head + Vector3(s * 0.32, 0.85, 0.05)
			kit.cylinder(head + Vector3(s * 0.18, 0.42, 0.0), tip, 0.035, 0.03, 5, c["body_dark"], false)
			ball(kit, tip, 0.1, c["gold"], 6, 4)
		for k: int in 5:
			var a: float = lerpf(-0.6, 0.6, float(k) / 4.0)
			kit.box(Transform3D(Basis(Vector3.BACK, a), head + Vector3(sin(a) * 0.17, -0.15 - cos(a) * 0.05, -0.5)), Vector3(0.05, 0.018, 0.02), c["eye"], 0.0)
	if part == REAR:
		var base: Vector3 = Vector3(0.0, 0.6, HL)
		kit.cylinder(base, base + Vector3(0.0, 0.35, 0.45), 0.16, 0.06, 6, c["body"], false)
		ball(kit, base + Vector3(0.0, 0.4, 0.5), 0.12, c["gold"], 6, 4)


## A flat five point star facing -Z.
static func _star(kit: MeshKit, xf: Transform3D, r: float, col: Color) -> void:
	var c: Vector3 = xf.origin
	for i: int in 5:
		var a0: float = TAU * float(i) / 5.0
		var a1: float = a0 + TAU / 10.0
		var a2: float = a0 - TAU / 10.0
		var tip: Vector3 = xf * Vector3(sin(a0) * r, cos(a0) * r, 0.0)
		var l: Vector3 = xf * Vector3(sin(a1) * r * 0.42, cos(a1) * r * 0.42, 0.0)
		var rr: Vector3 = xf * Vector3(sin(a2) * r * 0.42, cos(a2) * r * 0.42, 0.0)
		kit.tri_flat(tip, l, c, col, Vector3.FORWARD)
		kit.tri_flat(tip, rr, c, col, Vector3.FORWARD)


## An open car body: a rounded lower hull, side and end walls with a trim
## rail on top, and a floor inside in a darker shade, so riders sit in it.
static func tub(kit: MeshKit, c: Dictionary, z0: float, z1: float, floor_y: float, top: float, w: float, under: float = 0.26) -> void:
	var mid: float = (z0 + z1) * 0.5
	var hz: float = (z1 - z0) * 0.5
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, (under + floor_y) * 0.5, mid)), Vector3(w, (floor_y - under) * 0.5, hz), c["body"])
	var t: float = 0.06
	var hy: float = (top - floor_y) * 0.5 + 0.03
	var cy: float = (top + floor_y) * 0.5 - 0.03
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * (w - t), cy, mid)), Vector3(t, hy, hz), c["body"])
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * (w - t), top + 0.02, mid)), Vector3(t + 0.015, 0.03, hz + 0.01), c["trim"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, cy, z0 + t)), Vector3(w - 0.02, hy, t), c["body"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, cy, z1 - t)), Vector3(w - 0.02, hy, t), c["body"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y + 0.01, mid)), Vector3(w - 2.0 * t, 0.012, hz - 2.0 * t), c["floor"], 0.0)


## True for a look with an engine drawn on its own in front (ENGINE).
static func has_engine(train: String) -> bool:
	return RideCars.has_engine(train)
