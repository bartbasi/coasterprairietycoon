# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Cars and seats of the pack l train looks (pack_l.gd lists them). A car's
## origin is on the drawn rail line, front toward -Z, right +X, as in
## train_cars.gd, whose helpers draw the wheels, hulls and lamps. Riders are
## drawn by the crowd view at the seats (origin at the hips, facing -Z).

const Cars = preload("res://src/models/trains/train_cars.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")

const FRONT: int = 0
const MIDDLE: int = 1
const REAR: int = 2
const GAUGE: float = 0.55
## The pipeline's side rails, as in pack_l_tracks.gd.
const PIPE_X: float = 0.95
const PIPE_Y: float = 0.42
## Superbike riders lean forward over the tank this far, in radians.
const LEAN: float = 0.45


static func build_car(train: String, kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	match train:
		"floorless_car":
			_floorless(kit, c, part, seats)
		"blade_car":
			_blade(kit, c, part, seats)
		"superbike":
			_superbike(kit, c, part, seats)
		"pipeline_car":
			_pipeline(kit, c, part, seats)
		"storm_car":
			_storm(kit, c, part, seats)
		"skyline_car":
			_skyline(kit, c, part, seats)
		"giant_car":
			_giant(kit, c, part, seats)
		"cloud_car":
			_cloud(kit, c, part, seats)


## Seat transforms in a car, front row first, left before right.
static func seat_list(train: String, per_car: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var n: int = maxi(1, per_car)
	match train:
		"floorless_car":
			return _rows(n, 4, 1.86, 0.56, 0.12, 0.12)
		"blade_car":
			for i: int in n:
				out.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, _row_z(i, n, -0.45, 0.62))))
			return out
		"superbike":
			var lean: Basis = Basis(Vector3.RIGHT, -LEAN)
			for t: Transform3D in _rows(n, 2, 0.72, 0.66, -0.42, 0.66):
				out.append(Transform3D(lean, t.origin))
			return out
		"pipeline_car":
			return _rows(n, 2, 0.62, 0.32, -0.42, 0.55)
		"skyline_car":
			# Stadium seats: each row 0.12 m higher than the one in front.
			for t: Transform3D in _rows(n, 2, 0.62, 0.52, -0.45, 0.5):
				out.append(Transform3D(t.basis, t.origin + Vector3(0.0, 0.12 * (t.origin.z + 0.45) / 0.95, 0.0)))
			return out
		"giant_car":
			return _rows(n, 2, 0.6, 0.56, -0.42, 0.52)
		"cloud_car":
			return _rows(n, 2, 0.62, 0.52, -0.4, 0.55)
	return _rows(n, 2, 0.62, 0.55, -0.45, 0.5)


## n seats in rows of per_row across span, at height y, rows from z0 to z1.
static func _rows(n: int, per_row: int, span: float, y: float, z0: float, z1: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	@warning_ignore("integer_division")
	var rows: int = maxi(1, (n + per_row - 1) / per_row)
	for i: int in n:
		@warning_ignore("integer_division")
		var row: int = i / per_row
		var col: int = i % per_row
		var x: float = 0.0 if per_row == 1 else lerpf(-span * 0.5, span * 0.5, float(col) / float(per_row - 1))
		out.append(Transform3D(Basis.IDENTITY, Vector3(x, y, _row_z(row, rows, z0, z1))))
	return out


static func _row_z(row: int, rows: int, z0: float, z1: float) -> float:
	if rows <= 1:
		return (z0 + z1) * 0.5
	return lerpf(z0, z1, float(row) / float(rows - 1))


static func _at(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, p)


## A seat with an over the shoulder restraint: pan, shell, headrest in the
## accent color, the horseshoe over the shoulders and the bar down the chest.
static func _otsr(kit: MeshKit, c: Dictionary, s: Transform3D, w: float = 0.22) -> void:
	if c.get("fine", false):
		Cars.fine_otsr(kit, c, s, w)
		return
	kit.box(s * _at(Vector3(0.0, -0.05, 0.02)), Vector3(w, 0.045, 0.2), c["seat"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.28, 0.23)), Vector3(w, 0.33, 0.06), c["seat"])
	kit.box(s * _at(Vector3(0.0, 0.7, 0.25)), Vector3(w * 0.68, 0.1, 0.07), c["accent"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.64, 0.08)), Vector3(w * 0.78, 0.045, 0.15), c["bar"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.34, -0.1)), Vector3(w * 0.55, 0.24, 0.035), c["bar"], 0.0)


# Looks -----------------------------------------------------------------------

## Floorless: four seats in a row on a wide beam over the chassis, swept
## fins at both ends of the beam and nothing under the riders' feet. The
## front car has a low pointed nose with a chevron and two lamps.
static func _floorless(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	Cars.bogies(kit, c, GAUGE, 0.0, [-0.75, 0.75])
	kit.box(_at(Vector3(0.0, 0.3, 0.0)), Vector3(0.3, 0.07, 1.0), c["chassis"], 0.0)
	kit.box(_at(Vector3(0.0, 0.4, 0.34)), Vector3(1.24, 0.08, 0.17), c["body"])
	kit.box(_at(Vector3(0.0, 0.4, 0.164)), Vector3(1.22, 0.025, 0.012), c["trim"], 0.0)
	var fin: PackedVector2Array = PackedVector2Array([Vector2(0.56, 0.3), Vector2(-0.18, 0.3), Vector2(-0.5, 0.5), Vector2(0.1, 0.9), Vector2(0.56, 0.9)])
	for s: float in [-1.0, 1.0]:
		Cars.hull(kit, fin, 0.045, c["body"], s * 1.27)
		kit.box(_at(Vector3(s * 1.32, 0.62, 0.32)), Vector3(0.012, 0.04, 0.22), c["trim"], 0.0)
	for st: Transform3D in seats:
		_otsr(kit, c, st)
	if part == FRONT:
		Cars.hull(kit, PackedVector2Array([Vector2(-0.95, 0.2), Vector2(-1.85, 0.24), Vector2(-1.97, 0.32), Vector2(-1.62, 0.5), Vector2(-0.95, 0.54)]), 0.44, c["body"])
		Cars.hull(kit, PackedVector2Array([Vector2(-1.5, 0.47), Vector2(-1.2, 0.53), Vector2(-1.1, 0.53), Vector2(-1.38, 0.47)]), 0.45, c["trim"])
		Cars.headlights(kit, c, -1.9, 0.33, 0.26)


## Blade: a narrow keel that clamps the top of the I beam, riders one behind
## the other with foot boards out to both sides. The front car has a wedge
## nose with a thin fin like a knife; the last car a tall tail fin.
static func _blade(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	for z: float in [-0.7, 0.7]:
		kit.box(_at(Vector3(0.0, 0.09, z)), Vector3(0.2, 0.05, 0.24), c["chassis"], 0.0)
		Cars.disc_x(kit, Vector3(0.0, 0.07, z), 0.08, 0.1, c["wheel"], 6)
		for s: float in [-1.0, 1.0]:
			kit.box(_at(Vector3(s * 0.21, -0.03, z)), Vector3(0.025, 0.1, 0.2), c["chassis"], 0.0)
	Cars.hull(kit, PackedVector2Array([Vector2(1.05, 0.15), Vector2(-1.0, 0.15), Vector2(-1.1, 0.3), Vector2(-1.0, 0.46), Vector2(1.05, 0.46)]), 0.2, c["body"])
	for s: float in [-1.0, 1.0]:
		kit.box(_at(Vector3(s * 0.205, 0.34, 0.0)), Vector3(0.008, 0.035, 1.0), c["trim"], 0.0)
	for st: Transform3D in seats:
		for s: float in [-1.0, 1.0]:
			kit.box(_at(st.origin + Vector3(s * 0.32, -0.44, -0.12)), Vector3(0.11, 0.02, 0.16), c["body_dark"], 0.0)
		_otsr(kit, c, st, 0.19)
	if part == FRONT:
		Cars.hull(kit, PackedVector2Array([Vector2(-1.0, 0.15), Vector2(-2.0, 0.2), Vector2(-1.3, 0.6), Vector2(-1.0, 0.64)]), 0.18, c["body"])
		Cars.hull(kit, PackedVector2Array([Vector2(-1.12, 0.56), Vector2(-1.75, 0.4), Vector2(-1.2, 0.98), Vector2(-0.98, 0.98)]), 0.025, c["trim"])
		Cars.ball(kit, Vector3(0.0, 0.26, -1.92), 0.065, c["light"], 6, 4)
	if part == REAR:
		Cars.hull(kit, PackedVector2Array([Vector2(0.95, 0.46), Vector2(1.45, 0.46), Vector2(1.6, 1.05), Vector2(1.32, 1.05)]), 0.025, c["trim"])
		kit.box(_at(Vector3(0.0, 0.34, 1.07)), Vector3(0.12, 0.05, 0.02), c["red_light"], 0.0)


## Superbike: two rows of two race bikes on a low deck. Each bike has a
## tank the rider leans over, a fairing with a smoked screen, a front wheel,
## bars and a pad behind the rider. Lamps on the front bikes, tail lights on
## the last car.
static func _superbike(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	Cars.bogies(kit, c, GAUGE, 0.0, [-0.75, 0.75])
	kit.box(_at(Vector3(0.0, 0.3, 0.0)), Vector3(0.72, 0.05, 1.05), c["chassis"], 0.0)
	var screen: Color = ModelStyle.gloss(Palette.shade(Palette.color("glass"), 0.42))
	var first_z: float = 1.0e9
	var last_z: float = -1.0e9
	for st: Transform3D in seats:
		first_z = minf(first_z, st.origin.z)
		last_z = maxf(last_z, st.origin.z)
	for st: Transform3D in seats:
		var x: float = st.origin.x
		var z: float = st.origin.z
		Cars.hull(kit, PackedVector2Array([Vector2(z + 0.34, 0.35), Vector2(z - 0.5, 0.35), Vector2(z - 0.62, 0.55), Vector2(z - 0.46, 0.8), Vector2(z - 0.14, 0.72), Vector2(z + 0.1, 0.6), Vector2(z + 0.34, 0.66)]), 0.17, c["body"], x)
		Cars.hull(kit, PackedVector2Array([Vector2(z - 0.47, 0.66), Vector2(z - 0.7, 0.62), Vector2(z - 0.64, 0.84), Vector2(z - 0.5, 0.97)]), 0.13, screen, x)
		kit.box(_at(Vector3(x, 0.775, z - 0.3)), Vector3(0.05, 0.012, 0.13), c["trim"], 0.0)
		Cars.disc_x(kit, Vector3(x, 0.36, z - 0.56), 0.17, 0.09, c["wheel"], 8)
		kit.box(_at(Vector3(x, 0.88, z - 0.4)), Vector3(0.24, 0.02, 0.02), c["bar"], 0.0)
		kit.box(_at(Vector3(x, 0.86, z + 0.28)), Vector3(0.14, 0.12, 0.05), c["seat"], 0.0)
		if part == FRONT and z == first_z:
			kit.cylinder(Vector3(x, 0.6, z - 0.66), Vector3(x, 0.6, z - 0.72), 0.06, 0.06, 6, c["light"], true, false)
		if part == REAR and z == last_z:
			kit.box(_at(Vector3(x, 0.58, z + 0.35)), Vector3(0.08, 0.03, 0.012), c["red_light"], 0.0)
	if part == FRONT:
		kit.box(_at(Vector3(0.0, 0.48, first_z - 0.66)), Vector3(0.16, 0.1, 0.015), c["white"], 0.0)


## Pipeline: a round ended tub that sits low between the side rails, with
## wheel arms out to them and wheels over and under each rail, portholes
## along its sides and, on the front car, a round nose with a lamp.
static func _pipeline(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	for z: float in [-0.72, 0.72]:
		for s: float in [-1.0, 1.0]:
			kit.box(_at(Vector3(s * 0.83, PIPE_Y, z)), Vector3(0.13, 0.05, 0.16), c["chassis"], 0.0)
			for dy: float in [0.16, -0.16]:
				Cars.disc_x(kit, Vector3(s * PIPE_X, PIPE_Y + dy, z), 0.07, 0.07, c["wheel"], 6)
	_tub(kit, c, -1.05, 1.05, 0.06, 0.62, 0.72, -0.14)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.55, 0.55]:
			Cars.disc_x(kit, Vector3(s * 0.725, 0.28, z), 0.09, 0.02, c["trim"], 6)
	for st: Transform3D in seats:
		_otsr(kit, c, st)
	if part == FRONT:
		Cars.nose(kit, PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.5, 0.0), Vector2(0.45, 0.3), Vector2(0.25, 0.52), Vector2(0.0, 0.6)]), Vector3(0.0, 0.26, -1.05), c["body"], 10)
		Cars.ball(kit, Vector3(0.0, 0.28, -1.66), 0.08, c["light"], 6, 4)
		kit.box(_at(Vector3(0.0, 0.52, -1.25)), Vector3(0.3, 0.02, 0.12), c["trim"], 0.0)


## Seats with a lap bar only: a pan, a high back, a headrest in the accent
## color and a T bar over the lap, for the trains that leave the shoulders
## free.
static func _lap_seat(kit: MeshKit, c: Dictionary, s: Transform3D, w: float = 0.23) -> void:
	if c.get("fine", false):
		Cars.fine_lap(kit, c, s, w)
		return
	kit.box(s * _at(Vector3(0.0, -0.05, 0.02)), Vector3(w, 0.045, 0.2), c["seat"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.25, 0.23)), Vector3(w, 0.31, 0.06), c["seat"])
	kit.box(s * _at(Vector3(0.0, 0.62, 0.25)), Vector3(w * 0.62, 0.08, 0.06), c["accent"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.2, -0.22)), Vector3(w * 0.85, 0.03, 0.04), c["bar"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.06, -0.2)), Vector3(0.03, 0.11, 0.03), c["bar"], 0.0)


## Storm: a dark low wedge with a sharp lightning stripe down each side in
## glowing yellow and a glowing motor strip along the sill (they light up at
## night). The front car has a long dark spear nose with a glowing bolt on
## top; the last car a tall swept fin with a glowing tip.
static func _storm(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	var motor: Color = ModelStyle.glow(Palette.color("sky"))
	Cars.bogies(kit, c, GAUGE, 0.0, [-0.75, 0.75])
	kit.box(_at(Vector3(0.0, 0.33, 0.0)), Vector3(0.6, 0.05, 1.02), c["body_dark"], 0.0)
	var wedge: PackedVector2Array = PackedVector2Array([Vector2(-1.05, 0.26), Vector2(1.05, 0.26), Vector2(1.05, 0.8), Vector2(0.8, 0.84), Vector2(-0.6, 0.62), Vector2(-1.05, 0.5)])
	var bolt: PackedVector2Array = PackedVector2Array([Vector2(-0.9, 0.64), Vector2(-0.05, 0.74), Vector2(-0.17, 0.62), Vector2(0.9, 0.7), Vector2(0.02, 0.45), Vector2(0.12, 0.55)])
	for s: float in [-1.0, 1.0]:
		Cars.hull(kit, wedge, 0.04, c["dark"], s * 0.64)
		Cars.hull(kit, PackedVector2Array([Vector2(-1.0, 0.3), Vector2(1.0, 0.3), Vector2(1.0, 0.36), Vector2(-1.0, 0.36)]), 0.008, motor, s * 0.688)
		Cars.hull(kit, bolt, 0.01, c["light"], s * 0.69)
		Cars.hull(kit, PackedVector2Array([Vector2(-1.05, 0.5), Vector2(-0.6, 0.62), Vector2(0.8, 0.84), Vector2(1.05, 0.8), Vector2(1.05, 0.72), Vector2(0.8, 0.76), Vector2(-0.6, 0.54), Vector2(-1.05, 0.42)]), 0.014, c["body"], s * 0.683)
	for st: Transform3D in seats:
		_lap_seat(kit, c, st)
	if part == FRONT:
		Cars.nose(kit, PackedVector2Array([Vector2(0.0, -0.1), Vector2(0.4, 0.0), Vector2(0.3, 0.7), Vector2(0.14, 1.4), Vector2(0.0, 1.9)]), Vector3(0.0, 0.46, -1.0), c["dark"], 8)
		Cars.nose(kit, PackedVector2Array([Vector2(0.37, 0.15), Vector2(0.3, 0.7)]), Vector3(0.0, 0.46, -1.0), c["body"], 8)
		Cars.hull(kit, PackedVector2Array([Vector2(-1.0, 0.8), Vector2(-1.6, 0.66), Vector2(-2.3, 0.5), Vector2(-1.6, 0.74)]), 0.03, c["light"])
		kit.box(_at(Vector3(0.0, 0.4, -1.05)), Vector3(0.52, 0.02, 0.02), motor, 0.0)
	if part == REAR:
		Cars.hull(kit, PackedVector2Array([Vector2(0.6, 0.8), Vector2(1.2, 0.8), Vector2(1.5, 1.7), Vector2(1.08, 1.5)]), 0.03, c["dark"])
		Cars.hull(kit, PackedVector2Array([Vector2(1.3, 1.42), Vector2(1.5, 1.7), Vector2(1.38, 1.7)]), 0.034, c["light"])
		# Its tail lamps are the ones every car has (CarLamps).


## Skyline (the giga coaster): long and low and smooth. The sides sweep up at
## the back, a white stripe runs the length and a thin strip glows underneath.
## The front car is a needle with a glass canopy and a pair of small wings;
## the last car carries a tall swept fin behind the riders.
static func _skyline(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	var under: Color = ModelStyle.glow(Palette.color("orange"))
	Cars.bogies(kit, c, GAUGE, 0.0, [-0.75, 0.75])
	kit.box(_at(Vector3(0.0, 0.32, 0.0)), Vector3(0.62, 0.05, 1.02), c["body_dark"], 0.0)
	kit.box(_at(Vector3(0.0, 0.43, 0.5)), Vector3(0.6, 0.07, 0.44), c["body"], 0.0)
	var side: PackedVector2Array = PackedVector2Array([Vector2(-1.05, 0.28), Vector2(1.05, 0.28), Vector2(1.05, 0.9), Vector2(0.8, 0.96), Vector2(0.3, 0.7), Vector2(-0.6, 0.58), Vector2(-1.05, 0.5)])
	for s: float in [-1.0, 1.0]:
		Cars.hull(kit, side, 0.035, c["body"], s * 0.64)
		Cars.hull(kit, PackedVector2Array([Vector2(-1.04, 0.46), Vector2(1.02, 0.5), Vector2(1.02, 0.58), Vector2(-1.04, 0.54)]), 0.01, c["white"], s * 0.684)
		Cars.hull(kit, PackedVector2Array([Vector2(-1.0, 0.3), Vector2(1.0, 0.3), Vector2(1.0, 0.34), Vector2(-1.0, 0.34)]), 0.01, under, s * 0.684)
	for st: Transform3D in seats:
		_lap_seat(kit, c, st)
	if part == FRONT:
		Cars.nose(kit, PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.6, 0.0), Vector2(0.5, 0.7), Vector2(0.3, 1.5), Vector2(0.1, 2.2), Vector2(0.0, 2.45)]), Vector3(0.0, 0.46, -1.0), c["body"], 10)
		Cars.nose(kit, PackedVector2Array([Vector2(0.52, 0.5), Vector2(0.4, 1.1), Vector2(0.28, 1.5)]), Vector3(0.0, 0.46, -1.0), c["white"], 10)
		Cars.hull(kit, PackedVector2Array([Vector2(-1.0, 0.75), Vector2(-1.5, 0.82), Vector2(-1.9, 0.7), Vector2(-1.4, 0.78)]), 0.2, c["glass"])
		for s: float in [-1.0, 1.0]:
			kit.box(Transform3D(Basis(Vector3.UP, s * 0.5), Vector3(s * 0.6, 0.42, -1.3)), Vector3(0.3, 0.018, 0.12), c["white"], 0.0)
		Cars.ball(kit, Vector3(0.0, 0.46, -3.4), 0.06, c["light"], 6, 4)
	if part == REAR:
		Cars.hull(kit, PackedVector2Array([Vector2(0.78, 0.9), Vector2(1.5, 0.9), Vector2(1.7, 1.95), Vector2(1.36, 1.7)]), 0.03, c["body"])
		Cars.hull(kit, PackedVector2Array([Vector2(1.5, 1.45), Vector2(1.68, 1.9), Vector2(1.5, 1.74)]), 0.034, c["white"])
		for s: float in [-1.0, 1.0]:
			kit.box(_at(Vector3(s * 0.45, 0.7, 1.07)), Vector3(0.1, 0.04, 0.02), c["red_light"], 0.0)


## Iron timber: a forged beast. Heavy plank sides in timber brown held by an
## iron frame, straps with rivet heads, iron rails along the top and bottom.
## The front car has a jaw of steel with teeth, upper and lower, and one big
## lamp on a stand; the last car an iron buffer beam and tail lamps.
static func _giant(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	var wood: Color = ModelStyle.gloss(Palette.color("timber"))
	Cars.bogies(kit, c, GAUGE, 0.0, [-0.75, 0.75])
	kit.box(_at(Vector3(0.0, 0.32, 0.0)), Vector3(0.6, 0.05, 1.02), c["body_dark"], 0.0)
	var side: PackedVector2Array = PackedVector2Array([Vector2(-1.05, 0.26), Vector2(1.05, 0.26), Vector2(1.05, 0.76), Vector2(0.95, 0.84), Vector2(-0.95, 0.84), Vector2(-1.05, 0.76)])
	for s: float in [-1.0, 1.0]:
		Cars.hull(kit, side, 0.07, wood, s * 0.62)
		for z: float in [-0.6, 0.6]:
			kit.box(_at(Vector3(s * 0.7, 0.55, z)), Vector3(0.012, 0.3, 0.06), c["chassis"], 0.0)
			kit.box(_at(Vector3(s * 0.715, 0.76, z)), Vector3(0.012, 0.025, 0.025), c["steel"], 0.0)
		kit.box(_at(Vector3(s * 0.7, 0.86, 0.0)), Vector3(0.045, 0.03, 1.06), c["chassis"], 0.0)
	for st: Transform3D in seats:
		_lap_seat(kit, c, st)
	if part == FRONT:
		kit.box(_at(Vector3(0.0, 0.36, -1.3)), Vector3(0.62, 0.1, 0.22), c["chassis"], 0.0)
		kit.box(_at(Vector3(0.0, 0.7, -1.2)), Vector3(0.6, 0.06, 0.2), c["chassis"], 0.0)
		for i: int in 5:
			var x: float = lerpf(-0.5, 0.5, float(i) / 4.0)
			Cars.hull(kit, PackedVector2Array([Vector2(-1.56, 0.44), Vector2(-1.3, 0.47), Vector2(-1.3, 0.41)]), 0.05, c["steel"], x)
			Cars.hull(kit, PackedVector2Array([Vector2(-1.46, 0.64), Vector2(-1.2, 0.67), Vector2(-1.2, 0.61)]), 0.05, c["steel"], x)
		kit.box(_at(Vector3(0.0, 0.84, -0.98)), Vector3(0.05, 0.1, 0.05), c["chassis"], 0.0)
		kit.cylinder(Vector3(0.0, 1.0, -0.92), Vector3(0.0, 1.0, -1.12), 0.15, 0.15, 8, c["gold"], true, false)
		kit.cylinder(Vector3(0.0, 1.0, -1.12), Vector3(0.0, 1.0, -1.15), 0.12, 0.12, 8, c["light"], true, false)
	if part == REAR:
		for s: float in [-1.0, 1.0]:
			kit.box(_at(Vector3(s * 0.4, 0.62, 1.07)), Vector3(0.08, 0.04, 0.02), c["red_light"], 0.0)


## Cloud: a glider. White body with a colored belly stripe, a small swept
## wing each side of every car (tipped up a little), two rows of two under
## lap bars. The front car has a white cone with a round glass nose ball; the
## last car a tail fin and two glowing exhausts.
static func _cloud(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	Cars.bogies(kit, c, GAUGE, 0.0, [-0.75, 0.75])
	kit.box(_at(Vector3(0.0, 0.32, 0.0)), Vector3(0.6, 0.05, 1.02), c["body_dark"], 0.0)
	var side: PackedVector2Array = PackedVector2Array([Vector2(-1.05, 0.26), Vector2(1.05, 0.26), Vector2(1.05, 0.72), Vector2(0.6, 0.78), Vector2(-0.6, 0.68), Vector2(-1.05, 0.6)])
	for s: float in [-1.0, 1.0]:
		Cars.hull(kit, side, 0.04, c["white"], s * 0.63)
		Cars.hull(kit, PackedVector2Array([Vector2(-1.0, 0.27), Vector2(1.0, 0.27), Vector2(1.0, 0.46), Vector2(-1.0, 0.44)]), 0.012, c["body"], s * 0.672)
		var wing: Basis = Basis(Vector3.UP, s * 0.35) * Basis(Vector3.BACK, s * 0.18)
		kit.box(Transform3D(wing, Vector3(s * 0.9, 0.58, 0.1)), Vector3(0.3, 0.016, 0.2), c["white"], 0.0)
	for st: Transform3D in seats:
		_lap_seat(kit, c, st)
	if part == FRONT:
		Cars.nose(kit, PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.58, 0.0), Vector2(0.54, 0.4), Vector2(0.4, 0.8), Vector2(0.3, 1.0)]), Vector3(0.0, 0.46, -1.05), c["white"], 10)
		Cars.ball(kit, Vector3(0.0, 0.5, -1.95), 0.36, c["glass"], 10, 7)
		Cars.ball(kit, Vector3(0.0, 0.5, -1.95), 0.2, c["body"], 8, 5)
		Cars.ball(kit, Vector3(0.0, 0.5, -2.31), 0.05, c["light"], 6, 4)
	if part == REAR:
		var flame: Color = ModelStyle.glow(Palette.color("sky"))
		Cars.hull(kit, PackedVector2Array([Vector2(0.8, 0.78), Vector2(1.3, 0.78), Vector2(1.5, 1.45), Vector2(1.25, 1.45)]), 0.025, c["body"])
		for s: float in [-1.0, 1.0]:
			kit.cylinder(Vector3(s * 0.32, 0.46, 1.0), Vector3(s * 0.32, 0.46, 1.32), 0.16, 0.13, 6, c["steel"], false)
			kit.cylinder(Vector3(s * 0.32, 0.46, 1.32), Vector3(s * 0.32, 0.46, 1.34), 0.11, 0.11, 8, flame, true, false)


## A tub like train_cars.gd's, lighter: rounded edges only on the two long
## sides, the floor, ends and trim flat.
static func _tub(kit: MeshKit, c: Dictionary, z0: float, z1: float, floor_y: float, top: float, w: float, under: float) -> void:
	var mid: float = (z0 + z1) * 0.5
	var hz: float = (z1 - z0) * 0.5
	kit.box(_at(Vector3(0.0, (under + floor_y) * 0.5, mid)), Vector3(w, (floor_y - under) * 0.5, hz), c["body"], 0.0)
	var t: float = 0.06
	var hy: float = (top - floor_y) * 0.5 + 0.03
	var cy: float = (top + floor_y) * 0.5 - 0.03
	for s: float in [-1.0, 1.0]:
		kit.box(_at(Vector3(s * (w - t), cy, mid)), Vector3(t, hy, hz), c["body"])
		kit.box(_at(Vector3(s * (w - t), top + 0.02, mid)), Vector3(t + 0.015, 0.03, hz + 0.01), c["trim"], 0.0)
	kit.box(_at(Vector3(0.0, cy, z0 + t)), Vector3(w - 0.02, hy, t), c["body"], 0.0)
	kit.box(_at(Vector3(0.0, cy, z1 - t)), Vector3(w - 0.02, hy, t), c["body"], 0.0)
	kit.box(_at(Vector3(0.0, floor_y + 0.01, mid)), Vector3(w - 2.0 * t, 0.012, hz - 2.0 * t), c["floor"], 0.0)
