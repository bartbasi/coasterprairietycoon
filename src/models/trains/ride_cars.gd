# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Vehicles of the tracked rides that are not coasters: go-karts, vintage
## cars, story ride cars, the miniature steam train, monorail cars (on top of
## the beam or hanging under it), chairlift chairs, flume logs, rapids rafts
## and splash boats. Same conventions as train_cars.gd: origin on the drawn
## track line, x right, y up, -Z forward, seats at the riders' hips.

const Cars = preload("res://src/models/trains/train_cars.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")

## The steam engine's middle along z in its own mesh. Drawn at
## TrackRide.engine_transform moved this far along z.
const ENGINE_MID: float = -2.45

const LOOKS: Array[String] = ["kart", "vintage_car", "story_car", "steam_train", "monorail", "monorail_hung", "chair", "log", "raft", "splash_boat"]


static func handles(train: String) -> bool:
	return LOOKS.has(train)


static func build(kit: MeshKit, c: Dictionary, train: String, part: int, seats: Array[Transform3D]) -> void:
	match train:
		"kart":
			_kart(kit, c)
		"vintage_car":
			_vintage(kit, c)
		"story_car":
			_story(kit, c)
		"steam_train":
			_carriage(kit, c, part, seats)
		"monorail":
			_monorail(kit, c, part, false)
		"monorail_hung":
			_monorail(kit, c, part, true)
		"chair":
			_chair(kit, c, seats)
		"log":
			_log(kit, c)
		"raft":
			_raft(kit, c)
		"splash_boat":
			_splash_boat(kit, c, seats)


## True for a look with an engine drawn on its own (TrainCars.ENGINE).
static func has_engine(train: String) -> bool:
	return train == "steam_train"


## Every car of these looks is a front car: single vehicles.
static func all_front(train: String) -> bool:
	return train in ["kart", "vintage_car", "story_car", "chair", "log", "raft", "splash_boat"]


static func has_rear(train: String) -> bool:
	return train in ["steam_train", "monorail", "monorail_hung"]


## Seats, front row first, left before right, facing -Z.
static func seat_list(train: String, per_car: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var n: int = maxi(1, per_car)
	match train:
		"kart":
			out.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.25)))
			return out
		"raft":
			for i: int in n:
				var a: float = TAU * float(i) / float(n)
				# Riders sit round the rim, facing the middle.
				out.append(Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0.0, cos(a)) * 1.02 + Vector3(0.0, 0.42, 0.0)))
			return out
		"log":
			for i: int in n:
				out.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, _row(i, n, -0.75, 0.75))))
			return out
	var per_row: int = 2
	var span: float = 0.6
	var y: float = 0.55
	var z0: float = -0.3
	var z1: float = 0.5
	match train:
		"vintage_car":
			y = 0.62
			z0 = 0.2
			z1 = 0.85
		"story_car":
			y = 0.5
			z0 = -0.25
			z1 = 0.45
		"steam_train":
			z0 = -0.75
			z1 = 0.75
			y = 0.62
		"monorail", "monorail_hung":
			per_row = 4
			span = 1.5
			y = 0.82 if train == "monorail" else 0.85
			z0 = -0.5
			z1 = 0.5
		"chair":
			y = 1.0
			z0 = 0.05
			z1 = 0.05
		"splash_boat":
			per_row = 4
			span = 1.9
			y = 0.5
			z0 = -1.35
			z1 = 1.25
	@warning_ignore("integer_division")
	var rows: int = maxi(1, (n + per_row - 1) / per_row)
	for i: int in n:
		@warning_ignore("integer_division")
		var row: int = i / per_row
		var col: int = i % per_row
		var x: float = 0.0 if per_row == 1 else lerpf(-span * 0.5, span * 0.5, float(col) / float(per_row - 1))
		out.append(Transform3D(Basis.IDENTITY, Vector3(x, y, _row(row, rows, z0, z1))))
	return out


static func _row(row: int, rows: int, z0: float, z1: float) -> float:
	if rows <= 1:
		return (z0 + z1) * 0.5
	return lerpf(z0, z1, float(row) / float(rows - 1))


## Seat shells and bars for these looks. Returns false for a look that has
## no extra seat parts.
static func seat_parts(kit: MeshKit, c: Dictionary, train: String, seats: Array[Transform3D]) -> bool:
	if not handles(train):
		return false
	for s: Transform3D in seats:
		match train:
			"kart":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.22)), Vector3(0.24, 0.3, 0.06), c["body_dark"])
			"vintage_car", "steam_train":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.06, 0.02)), Vector3(0.27, 0.05, 0.24), c["seat"])
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.26)), Vector3(0.28, 0.28, 0.05), c["seat"])
			"story_car", "splash_boat", "log":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, 0.25)), Vector3(0.26, 0.22, 0.05), c["seat"])
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, -0.3)), Vector3(0.22, 0.03, 0.03), c["bar"], 0.0)
			"chair":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.06, 0.02)), Vector3(0.3, 0.05, 0.26), c["seat"])
			"raft":
				kit.box(s * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.06, 0.05)), Vector3(0.22, 0.05, 0.2), c["seat"])
	return true


# Go-kart ---------------------------------------------------------------------

## A low kart: a flat chassis, side pods, a nose with a number, big rear
## tires and a bumper.
## Strong colors for the karts of a race: the ride's three colors, then
## magenta, lime and orange. Kart number n wears the nth.
const KART_COLORS: Array[String] = ["", "", "", "magenta", "lime", "orange"]


## Puts kart number look["variant"] in its own strong color: the body, and a
## white stripe stays. The colors are in c (see TrainCars._colors).
static func kart_colors(c: Dictionary, look: Dictionary) -> void:
	var n: int = int(look.get("variant", 0)) % KART_COLORS.size()
	var names: Array = look.get("names", []) as Array
	var pick: String = KART_COLORS[n]
	if pick == "" and n < names.size():
		pick = str(names[(n + 2) % 3])
	if pick == "" or not Palette.known(pick):
		return
	c["body"] = ModelStyle.gloss(Palette.color(pick))
	c["accent"] = ModelStyle.gloss(Palette.shade(Palette.color(pick), 0.7))


static func _kart(kit: MeshKit, c: Dictionary) -> void:
	var tire: Color = c["wheel"]
	# The tub and a seat back, in the kart's color, so it reads as that color
	# from far.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.12)), Vector3(0.42, 0.14, 0.5), c["body"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.5)), Vector3(0.36, 0.28, 0.07), c["body"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), Vector3(0.45, 0.04, 0.85), c["chassis"], 0.0)
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.42, 0.22, 0.05)), Vector3(0.12, 0.09, 0.45), c["body"])
		Cars.disc_x(kit, Vector3(s * 0.62, 0.2, 0.6), 0.2, 0.24, tire, 10)
		Cars.disc_x(kit, Vector3(s * 0.66, 0.2, 0.6), 0.1, 0.17, c["steel"], 6)
		Cars.disc_x(kit, Vector3(s * 0.55, 0.15, -0.62), 0.15, 0.16, tire, 10)
		Cars.disc_x(kit, Vector3(s * 0.58, 0.15, -0.62), 0.08, 0.11, c["steel"], 6)
	# Nose cone with a white number disc.
	Cars.hull(kit, PackedVector2Array([Vector2(-0.35, 0.1), Vector2(-0.95, 0.12), Vector2(-1.0, 0.24), Vector2(-0.35, 0.34)]), 0.32, c["body"])
	kit.cylinder(Vector3(0.0, 0.25, -0.98), Vector3(0.0, 0.25, -1.01), 0.11, 0.11, 10, c["white"], true, false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.26, -1.02)), Vector3(0.025, 0.06, 0.01), c["dark"], 0.0)
	# Steering wheel, engine and the rear bumper.
	kit.cylinder(Vector3(0.0, 0.38, -0.25), Vector3(0.0, 0.55, -0.12), 0.02, 0.02, 4, c["chassis"], false, false)
	kit.cylinder(Vector3(0.0, 0.57, -0.1), Vector3(0.0, 0.6, -0.08), 0.13, 0.13, 8, c["dark"], true, false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.2, 0.3, 0.62)), Vector3(0.12, 0.12, 0.12), c["steel"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.92)), Vector3(0.5, 0.05, 0.05), c["accent"], 0.0)


# Vintage car -----------------------------------------------------------------

## An old-style open car: a long hood with a gold grille, round lamps, dark
## fenders and running boards, spoked wheels and a spare on the back.
static func _vintage(kit: MeshKit, c: Dictionary) -> void:
	var fender: Color = c["dark"]
	# Body tub behind the hood.
	Cars.tub(kit, c, -0.2, 1.05, 0.38, 0.86, 0.6, 0.3)
	# Hood and the grille.
	Cars.hull(kit, PackedVector2Array([Vector2(-0.2, 0.3), Vector2(-1.15, 0.3), Vector2(-1.18, 0.78), Vector2(-0.2, 0.86)]), 0.42, c["body"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, -1.2)), Vector3(0.36, 0.27, 0.04), c["gold"])
	for k: int in 4:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(-0.21 + 0.14 * float(k), 0.55, -1.25)), Vector3(0.02, 0.22, 0.01), c["dark"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.88, -0.32)), Vector3(0.44, 0.02, 0.1), c["trim"], 0.0)
	# Windscreen in a gold frame.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.06, -0.2)), Vector3(0.5, 0.2, 0.015), c["glass"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.27, -0.2)), Vector3(0.52, 0.02, 0.025), c["gold"], 0.0)
	# Fenders over the wheels, running boards between them.
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.8, 0.75]:
			var prof: PackedVector2Array = PackedVector2Array([Vector2(z - 0.42, 0.32), Vector2(z - 0.3, 0.55), Vector2(z, 0.63), Vector2(z + 0.3, 0.55), Vector2(z + 0.42, 0.32), Vector2(z + 0.3, 0.45), Vector2(z, 0.52), Vector2(z - 0.3, 0.45)])
			Cars.hull(kit, prof, 0.13, fender, s * 0.66)
			Cars.disc_x(kit, Vector3(s * 0.66, 0.3, z), 0.3, 0.16, c["wheel"], 10)
			Cars.disc_x(kit, Vector3(s * 0.7, 0.3, z), 0.17, 0.12, c["white"], 8)
			Cars.disc_x(kit, Vector3(s * 0.74, 0.3, z), 0.06, 0.06, c["gold"], 6)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.7, 0.3, -0.02)), Vector3(0.13, 0.03, 0.36), fender, 0.0)
		# Round lamps on stalks.
		kit.cylinder(Vector3(s * 0.38, 0.86, -1.05), Vector3(s * 0.38, 0.86, -1.28), 0.12, 0.12, 8, c["gold"], true, false)
		kit.cylinder(Vector3(s * 0.38, 0.86, -1.28), Vector3(s * 0.38, 0.86, -1.3), 0.09, 0.09, 8, c["light"], true, false)
	# Spare wheel on the back.
	kit.cylinder(Vector3(0.0, 0.6, 1.08), Vector3(0.0, 0.6, 1.24), 0.28, 0.28, 10, c["wheel"], true, false)
	kit.cylinder(Vector3(0.0, 0.6, 1.24), Vector3(0.0, 0.6, 1.26), 0.15, 0.15, 8, c["body"], true, false)
	# The guide pin down to the rail.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.16, -0.5)), Vector3(0.05, 0.14, 0.05), c["chassis"], 0.0)


# Story ride ------------------------------------------------------------------

## A round topped car with a tall curved back painted with stars and a lamp
## on the front, for riding through dark scenes.
static func _story(kit: MeshKit, c: Dictionary) -> void:
	Cars.tub(kit, c, -0.75, 0.95, 0.32, 0.7, 0.68, 0.22)
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.4, 0.12, 0.0)), Vector3(0.08, 0.08, 0.7), c["chassis"], 0.0)
	# A tall shell behind the back seats, round on top.
	var back: PackedVector2Array = PackedVector2Array([Vector2(0.95, 0.3), Vector2(0.95, 1.45), Vector2(0.8, 1.7), Vector2(0.62, 1.6), Vector2(0.72, 0.7)])
	Cars.hull(kit, back, 0.7, c["body_dark"])
	for k: int in 3:
		_star_x(kit, Vector3(-0.71, 0.7 + 0.32 * float(k), 0.8 - 0.05 * float(k)), 0.11, c["gold"], -1.0)
		_star_x(kit, Vector3(0.71, 0.7 + 0.32 * float(k), 0.8 - 0.05 * float(k)), 0.11, c["gold"], 1.0)
	# Rounded front with a small glowing lamp low on its face, under the
	# line of the hood, so at night it does not glare in the rider's eye.
	Cars.hull(kit, PackedVector2Array([Vector2(-0.72, 0.24), Vector2(-1.1, 0.3), Vector2(-1.12, 0.62), Vector2(-0.72, 0.78)]), 0.62, c["body"])
	kit.cylinder(Vector3(0.0, 0.42, -1.08), Vector3(0.0, 0.42, -1.15), 0.1, 0.1, 8, c["gold"], true)
	Cars.ball(kit, Vector3(0.0, 0.42, -1.14), 0.075, c["light"], 8, 5)


## A small flat star facing along x (dir picks the side).
static func _star_x(kit: MeshKit, at: Vector3, r: float, col: Color, dir: float) -> void:
	var b: Basis = Basis(Vector3(0, 0, -dir), Vector3.UP, Vector3(dir, 0, 0))
	for i: int in 5:
		var a0: float = TAU * float(i) / 5.0
		var a1: float = a0 + TAU / 10.0
		var a2: float = a0 - TAU / 10.0
		var tip: Vector3 = at + b * Vector3(sin(a0) * r, cos(a0) * r, 0.0)
		var l: Vector3 = at + b * Vector3(sin(a1) * r * 0.42, cos(a1) * r * 0.42, 0.0)
		var rr: Vector3 = at + b * Vector3(sin(a2) * r * 0.42, cos(a2) * r * 0.42, 0.0)
		kit.tri_flat(tip, l, at, col, b.z)
		kit.tri_flat(tip, rr, at, col, b.z)


# Miniature railway -----------------------------------------------------------

## An open carriage with benches under a striped canopy; the last car has a
## red tail lamp. The ENGINE part is the little steam engine that pulls them,
## drawn on its own so it follows the curves.
static func _carriage(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	var red: Color = ModelStyle.gloss(Palette.color("red"))
	if part == Cars.ENGINE:
		_engine(kit, c, red)
		return
	Cars.bogies(kit, c, 0.55, 0.0, [-0.75, 0.75])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, 0.0)), Vector3(0.7, 0.06, 1.15), c["chassis"], 0.0)
	Cars.tub(kit, c, -1.1, 1.1, 0.4, 0.72, 0.68, 0.3)
	# Four posts and a canopy with a stripe and a scalloped edge.
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.9, 0.9]:
			kit.cylinder(Vector3(s * 0.6, 0.72, z), Vector3(s * 0.6, 1.82, z), 0.035, 0.035, 5, c["gold"], false, false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.86, 0.0)), Vector3(0.66, 0.04, 0.98), c["white"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.91, 0.0)), Vector3(0.22, 0.02, 0.98), c["accent"], 0.0)
	for s: float in [-1.0, 1.0]:
		for k: int in 5:
			var z: float = lerpf(-0.98, 0.98, (float(k) + 0.5) / 5.0)
			var col: Color = c["accent"] if k % 2 == 0 else c["white"]
			kit.tri_flat(Vector3(s * 0.67, 1.83, z - 0.19), Vector3(s * 0.67, 1.83, z + 0.19), Vector3(s * 0.67, 1.68, z), col, Vector3(s, 0, 0))
			kit.tri_flat(Vector3(s * 0.67, 1.83, z - 0.19), Vector3(s * 0.67, 1.83, z + 0.19), Vector3(s * 0.67, 1.68, z), col, Vector3(-s, 0, 0))
	if part == Cars.REAR:
		kit.cylinder(Vector3(0.0, 0.62, 1.12), Vector3(0.0, 0.62, 1.2), 0.08, 0.08, 8, ModelStyle.glow(Palette.color("red")), true, false)


## A small steam engine running ahead of the first carriage: boiler, smoke
## box, tall stack, gold dome, cab with a roof, red drive wheels with a rod,
## a cow catcher and a lamp.
static func _engine(kit: MeshKit, c: Dictionary, red: Color) -> void:
	var body: Color = c["body"]
	var dark: Color = c["dark"]
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, -2.45)), Vector3(0.5, 0.08, 1.25), c["chassis"], 0.0)
	# Cab behind the boiler.
	kit.block(Vector3(-0.6, 0.38, -1.75), Vector3(0.6, 1.5, -1.2), body)
	kit.block(Vector3(-0.68, 1.5, -1.85), Vector3(0.68, 1.62, -1.1), dark)
	for s: float in [-1.0, 1.0]:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.605, 1.15, -1.48)), Vector3(0.01, 0.18, 0.16), c["glass"], 0.0)
	# Boiler with gold bands, smoke box and stack.
	Cars.nose(kit, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.44, 0.0), Vector2(0.44, 1.5), Vector2(0.0, 1.5)]), Vector3(0.0, 0.92, -1.75), body, 12)
	for z: float in [-2.2, -2.75]:
		Cars.nose(kit, PackedVector2Array([Vector2(0.46, 0.0), Vector2(0.46, 0.07)]), Vector3(0.0, 0.92, z), c["gold"], 12)
	Cars.nose(kit, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.47, 0.0), Vector2(0.47, 0.4), Vector2(0.3, 0.48), Vector2(0.0, 0.5)]), Vector3(0.0, 0.92, -3.25), dark, 12)
	kit.cylinder(Vector3(0.0, 1.25, -3.15), Vector3(0.0, 1.95, -3.15), 0.13, 0.24, 8, dark, true, true)
	kit.cylinder(Vector3(0.0, 1.95, -3.15), Vector3(0.0, 2.02, -3.15), 0.27, 0.27, 8, c["gold"], true, false)
	Cars.ball(kit, Vector3(0.0, 1.38, -2.45), 0.2, c["gold"], 8, 4)
	# Lamp on the smoke box.
	kit.cylinder(Vector3(0.0, 1.52, -3.5), Vector3(0.0, 1.52, -3.62), 0.11, 0.11, 8, c["gold"], true, false)
	kit.cylinder(Vector3(0.0, 1.52, -3.62), Vector3(0.0, 1.52, -3.65), 0.08, 0.08, 8, c["light"], true, false)
	# Drive wheels and their rod.
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.65, -2.3, -2.95]:
			Cars.disc_x(kit, Vector3(s * 0.56, 0.36, z), 0.32 if z > -2.6 else 0.24, 0.08, red, 12)
			Cars.disc_x(kit, Vector3(s * 0.61, 0.36, z), 0.08, 0.04, c["gold"], 6)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.64, 0.3, -2.3)), Vector3(0.02, 0.03, 0.7), c["steel"], 0.0)
	# Cow catcher.
	Cars.hull(kit, PackedVector2Array([Vector2(-3.4, 0.05), Vector2(-3.8, 0.05), Vector2(-3.4, 0.45)]), 0.45, red)


# Monorail --------------------------------------------------------------------

## A sleek car with a band of windows. On the beam it wraps the beam with a
## skirt; hanging, it hangs from an arm up to the beam. Front and rear cars
## get a rounded cab.
static func _monorail(kit: MeshKit, c: Dictionary, part: int, hung: bool) -> void:
	var y0: float = 0.25 if hung else -0.95
	var outline: PackedVector2Array = PackedVector2Array([
		Vector2(-0.55 if not hung else -0.95, y0), Vector2(0.55 if not hung else 0.95, y0), Vector2(1.15, 0.35),
		Vector2(1.2, 1.7), Vector2(0.95, 2.3), Vector2(-0.95, 2.3), Vector2(-1.2, 1.7), Vector2(-1.15, 0.35),
	])
	Cars.slab(kit, outline, -1.2, 1.2, c["white"])
	Cars.slab(kit, PackedVector2Array([Vector2(-1.17, 0.42), Vector2(1.17, 0.42), Vector2(1.18, 0.68), Vector2(-1.18, 0.68)]), -1.21, 1.21, c["body"])
	Cars.slab(kit, PackedVector2Array([Vector2(-1.21, 1.08), Vector2(1.21, 1.08), Vector2(1.21, 1.62), Vector2(-1.21, 1.62)]), -1.12, 1.12, c["glass"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.32, 0.0)), Vector3(0.6, 0.04, 1.1), c["body"], 0.0)
	if hung:
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.85, 0.0)), Vector3(0.14, 0.55, 0.3), c["chassis"], 0.0)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, Cars.HANG - 0.25, 0.0)), Vector3(0.3, 0.18, 0.75), c["chassis"], 0.0)
	if part == Cars.FRONT or part == Cars.REAR:
		var e: float = -1.0 if part == Cars.FRONT else 1.0
		var yb: float = y0 if hung else 0.35
		Cars.hull(kit, _ends(e, [Vector2(1.2, yb), Vector2(1.85, yb + 0.15), Vector2(2.1, 0.9), Vector2(1.95, 1.7), Vector2(1.5, 2.2), Vector2(1.2, 2.3)]), 1.05, c["white"])
		Cars.hull(kit, _ends(e, [Vector2(1.3, 1.12), Vector2(2.12, 1.02), Vector2(2.0, 1.65), Vector2(1.3, 1.72)]), 0.85, c["glass"])
		Cars.hull(kit, _ends(e, [Vector2(1.22, 0.42), Vector2(1.95, 0.52), Vector2(2.06, 0.74), Vector2(1.22, 0.68)]), 1.07, c["body"])
		if part == Cars.FRONT:
			Cars.headlights(kit, c, -2.1, 0.8, 0.62)
		else:
			for sx: float in [-0.62, 0.62]:
				kit.box(Transform3D(Basis.IDENTITY, Vector3(sx, 0.8, 2.08)), Vector3(0.12, 0.06, 0.03), c["red_light"], 0.0)


## A profile of (distance past the car end, height) turned into (z, y) at the
## front (e = -1) or the back (e = 1) of a car.
static func _ends(e: float, pts: Array[Vector2]) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		out.append(Vector2(e * p.x, p.y))
	return out


# Chairlift -------------------------------------------------------------------

## A two seat chair hanging from a grip on the cable, with a safety bar and a
## footrest.
static func _chair(kit: MeshKit, c: Dictionary, seats: Array[Transform3D]) -> void:
	var top: float = Cars.HANG
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, top - 0.12, 0.0)), Vector3(0.08, 0.14, 0.22), c["chassis"], 0.0)
	kit.cylinder(Vector3(0.0, top - 0.2, 0.0), Vector3(0.0, 1.95, 0.3), 0.04, 0.04, 5, c["steel"], false, false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.92, 0.32)), Vector3(0.7, 0.035, 0.035), c["steel"], 0.0)
	for s: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(s * 0.68, 1.92, 0.32), Vector3(s * 0.68, 0.95, 0.32), 0.03, 0.03, 4, c["steel"], false, false)
		kit.cylinder(Vector3(s * 0.68, 0.95, 0.32), Vector3(s * 0.68, 0.95, -0.15), 0.03, 0.03, 4, c["steel"], false, false)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.92, 0.05)), Vector3(0.72, 0.05, 0.3), c["body"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.25, 0.34)), Vector3(0.72, 0.3, 0.04), c["body"])
	# Safety bar and footrest.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.38, -0.32)), Vector3(0.68, 0.025, 0.025), c["gold"], 0.0)
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, -0.42)), Vector3(0.6, 0.025, 0.08), c["gold"], 0.0)
	for s: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(s * 0.64, 1.38, -0.32), Vector3(s * 0.64, 0.45, -0.42), 0.02, 0.02, 4, c["gold"], false, false)


# Log flume -------------------------------------------------------------------

## A hollowed log: a bark tube with cut ends showing the rings, open on top.
static func _log(kit: MeshKit, c: Dictionary) -> void:
	var bark: Color = ModelStyle.matte(Palette.color("timber_dark"))
	var wood: Color = ModelStyle.matte(Palette.color("timber"))
	var ring: Color = ModelStyle.matte(Palette.shade(Palette.color("timber"), 0.8))
	# A half tube for the sides and bottom, outside in bark.
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 9:
		var a: float = lerpf(-PI * 0.62, PI * 0.62, float(i) / 8.0)
		pts.append(Vector2(sin(a) * 0.62, 0.3 - cos(a) * 0.62))
	for i: int in pts.size() - 1:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var n0: Vector3 = Vector3(p0.x, p0.y - 0.3, 0.0).normalized()
		var n1: Vector3 = Vector3(p1.x, p1.y - 0.3, 0.0).normalized()
		var a0: Vector3 = Vector3(p0.x, p0.y, -1.2)
		var a1: Vector3 = Vector3(p1.x, p1.y, -1.2)
		var b0: Vector3 = Vector3(p0.x, p0.y, 1.15)
		var b1: Vector3 = Vector3(p1.x, p1.y, 1.15)
		kit.quad(a0, a1, b1, b0, n0, n1, n1, n0, bark, bark, bark, bark)
		kit.quad(b0 * Vector3(0.9, 1, 1) + Vector3(0, 0.03, 0), b1 * Vector3(0.9, 1, 1) + Vector3(0, 0.03, 0), a1 * Vector3(0.9, 1, 1) + Vector3(0, 0.03, 0), a0 * Vector3(0.9, 1, 1) + Vector3(0, 0.03, 0), -n0, -n1, -n1, -n0, wood, wood, wood, wood)
	# A floor inside, and rounded rings at both ends.
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.08, 0.0)), Vector3(0.42, 0.03, 1.1), wood, 0.0)
	for z: float in [-1.2, 1.15]:
		var e: float = -1.0 if z < 0.0 else 1.0
		kit.cylinder(Vector3(0.0, 0.3, z), Vector3(0.0, 0.3, z + 0.06 * e), 0.62, 0.62, 10, ring, true, false)
		kit.cylinder(Vector3(0.0, 0.3, z + 0.06 * e), Vector3(0.0, 0.3, z + 0.08 * e), 0.42, 0.42, 10, wood, true, false)
	# A knot and a branch stub for character.
	kit.cylinder(Vector3(0.55, 0.45, 0.4), Vector3(0.78, 0.62, 0.45), 0.1, 0.08, 6, bark, true)


# River rapids ----------------------------------------------------------------

## A round raft: a fat colored tube with stripes, a floor and a hub in the
## middle with grab handles.
static func _raft(kit: MeshKit, c: Dictionary) -> void:
	var prof: PackedVector2Array = PackedVector2Array()
	for i: int in 9:
		var a: float = TAU * float(i) / 8.0
		prof.append(Vector2(1.32 + cos(a) * 0.3, 0.3 + sin(a) * 0.3))
	var stripes: PackedColorArray = PackedColorArray([c["body"], c["body"], c["trim"]])
	kit.lathe(Transform3D(Basis.IDENTITY, Vector3.ZERO), prof, 18, c["body"], true, 0.0, stripes)
	kit.cylinder(Vector3(0.0, 0.05, 0.0), Vector3(0.0, 0.12, 0.0), 1.1, 1.1, 18, c["floor"], true, false)
	kit.cylinder(Vector3(0.0, 0.1, 0.0), Vector3(0.0, 0.7, 0.0), 0.32, 0.26, 10, c["accent"], true, true)
	kit.cylinder(Vector3(0.0, 0.7, 0.0), Vector3(0.0, 0.76, 0.0), 0.34, 0.34, 10, c["gold"], true, false)
	for k: int in 8:
		var a: float = TAU * (float(k) + 0.5) / 8.0
		var p: Vector3 = Vector3(sin(a), 0.0, cos(a))
		kit.box(Transform3D(Basis(Vector3.UP, a), p * 1.32 + Vector3(0.0, 0.62, 0.0)), Vector3(0.12, 0.03, 0.03), c["dark"], 0.0)


# Splash boats ----------------------------------------------------------------

## A big open boat with a pointed bow, four rows across, a white rim, a
## rubbing strake and a flag on the bow.
static func _splash_boat(kit: MeshKit, c: Dictionary, seats: Array[Transform3D]) -> void:
	var half: float = 1.3
	var hull_pts: PackedVector2Array = PackedVector2Array([Vector2(1.9, -0.2), Vector2(-1.9, -0.2), Vector2(-2.7, 0.3), Vector2(-2.85, 0.7), Vector2(1.95, 0.6), Vector2(2.0, 0.1)])
	Cars.hull(kit, hull_pts, half, c["body"])
	Cars.tub(kit, c, -1.9, 1.95, 0.28, 0.72, half + 0.02, 0.5)
	# Bow deck and its point.
	Cars.hull(kit, PackedVector2Array([Vector2(-1.9, 0.6), Vector2(-2.85, 0.72), Vector2(-2.6, 0.8), Vector2(-1.9, 0.8)]), half * 0.7, c["white"])
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.0)), Vector3(half + 0.06, 0.06, 1.95), c["wheel"], 0.0)
	# The mast stands off to one side and low, so it is not in the middle of
	# the ride camera's view.
	kit.cylinder(Vector3(0.95, 0.8, -2.45), Vector3(0.95, 1.35, -2.45), 0.03, 0.03, 4, c["gold"], false, false)
	kit.tri_flat(Vector3(0.95, 1.35, -2.45), Vector3(0.95, 1.12, -2.45), Vector3(0.95, 1.24, -2.0), c["accent"], Vector3.RIGHT)
	kit.tri_flat(Vector3(0.95, 1.35, -2.45), Vector3(0.95, 1.12, -2.45), Vector3(0.95, 1.24, -2.0), c["accent"], Vector3.LEFT)
	Cars.ball(kit, Vector3(0.0, 0.7, -2.9), 0.09, c["light"], 6, 4)
	# Benches across the boat.
	var rows: Dictionary[float, bool] = {}
	for s: Transform3D in seats:
		rows[snappedf(s.origin.z, 0.01)] = true
	for z: float in rows.keys():
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, z + 0.05)), Vector3(half - 0.1, 0.04, 0.22), c["seat"], 0.0)
