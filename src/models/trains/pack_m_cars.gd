# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Cars and seats of the pack m train looks (pack_l.gd lists them): the twin
## spike sled, the trapdoor car, the somersault wing car and the moonwalk
## car. A car's origin is on the drawn rail line, front toward -Z, right +X,
## as in train_cars.gd, whose helpers draw the wheels, hulls and lamps.
## Riders are drawn by the crowd view at the seats (origin at the hips,
## facing -Z).

const Cars = preload("res://src/models/trains/train_cars.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")

const FRONT: int = 0
const MIDDLE: int = 1
const REAR: int = 2
const GAUGE: float = 0.55
## The train looks drawn here.
const KINDS: PackedStringArray = ["twin_spike_car", "trapdoor_car", "somersault_car", "moonwalk_car"]


static func build_car(train: String, kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	match train:
		"twin_spike_car":
			_twin(kit, c, part, seats)
		"trapdoor_car":
			_trap(kit, c, part, seats)
		"somersault_car":
			_somer(kit, c, part, seats)
		"moonwalk_car":
			_moon(kit, c, part, seats)


## Seat transforms in a car, front row first, left before right.
static func seat_list(train: String, per_car: int) -> Array[Transform3D]:
	var n: int = maxi(1, per_car)
	match train:
		"twin_spike_car":
			return _rows(n, 2, 0.62, 0.52, -0.42, 0.55)
		"trapdoor_car":
			return _rows(n, 2, 0.6, 0.5, -0.42, 0.5)
		"somersault_car":
			# Two seats on each wing, on the line the car turns about.
			var out: Array[Transform3D] = []
			for i: int in n:
				@warning_ignore("integer_division")
				var row: int = i / 2
				out.append(Transform3D(Basis.IDENTITY, Vector3(-0.95 if i % 2 == 0 else 0.95, SOMER_PIVOT, -0.34 + 0.68 * float(row % 2))))
			return out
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
		var z: float = (z0 + z1) * 0.5 if rows <= 1 else lerpf(z0, z1, float(row) / float(rows - 1))
		out.append(Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
	return out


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


static func _at(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, p)


## Twin spike: a low sled with a sharp back and sides that rise into a thin
## blade over the seats; riders sit in shoulder bars. The front car ends in a
## long needle with a bulb at its tip (the train points up a spike like the
## spike itself), and the last has a tall tail blade with a line of light.
static func _twin(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	var glow: Color = ModelStyle.glow(Palette.shade(c["body"] as Color, 1.0))
	Cars.bogies(kit, c, GAUGE, 0.0, [-0.75, 0.75])
	kit.box(_at(Vector3(0.0, 0.32, 0.0)), Vector3(0.6, 0.05, 1.02), c["body_dark"], 0.0)
	var side: PackedVector2Array = PackedVector2Array([Vector2(-1.05, 0.28), Vector2(1.05, 0.28), Vector2(1.05, 0.82), Vector2(0.6, 0.9), Vector2(0.2, 0.64), Vector2(-0.7, 0.58), Vector2(-1.05, 0.52)])
	var band: PackedVector2Array = PackedVector2Array([Vector2(-1.0, 0.42), Vector2(1.0, 0.46), Vector2(1.0, 0.52), Vector2(-1.0, 0.48)])
	for s: float in [-1.0, 1.0]:
		Cars.hull(kit, side, 0.04, c["body"], s * 0.64)
		Cars.hull(kit, band, 0.006, c["trim"], s * 0.684)
	for st: Transform3D in seats:
		_otsr(kit, c, st)
	if part == FRONT:
		Cars.nose(kit, PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.6, 0.0), Vector2(0.52, 0.35), Vector2(0.24, 1.2), Vector2(0.07, 2.1), Vector2(0.0, 2.5)]), Vector3(0.0, 0.48, -1.05), c["body"], 10)
		Cars.nose(kit, PackedVector2Array([Vector2(0.605, 0.12), Vector2(0.56, 0.3)]), Vector3(0.0, 0.48, -1.05), c["trim"], 10)
		Cars.ball(kit, Vector3(0.0, 0.48, -3.6), 0.07, c["light"], 6, 4)
	if part == REAR:
		Cars.hull(kit, PackedVector2Array([Vector2(0.7, 0.9), Vector2(1.2, 0.9), Vector2(1.45, 1.9), Vector2(1.1, 1.9)]), 0.025, c["accent"])
		kit.box(_at(Vector3(0.0, 1.9, 1.28)), Vector3(0.02, 0.05, 0.08), glow, 0.0)
		kit.box(_at(Vector3(0.0, 0.5, 1.07)), Vector3(0.3, 0.04, 0.02), c["red_light"], 0.0)


## A seat with a lap bar only: a pan, a high back, a headrest in the accent
## color and a T bar over the lap.
static func _lap_seat(kit: MeshKit, c: Dictionary, s: Transform3D, w: float = 0.23) -> void:
	if c.get("fine", false):
		Cars.fine_lap(kit, c, s, w)
		return
	kit.box(s * _at(Vector3(0.0, -0.05, 0.02)), Vector3(w, 0.045, 0.2), c["seat"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.25, 0.23)), Vector3(w, 0.31, 0.06), c["seat"])
	kit.box(s * _at(Vector3(0.0, 0.62, 0.25)), Vector3(w * 0.62, 0.08, 0.06), c["accent"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.2, -0.22)), Vector3(w * 0.85, 0.03, 0.04), c["bar"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.06, -0.2)), Vector3(0.03, 0.11, 0.03), c["bar"], 0.0)


# Moonwalk --------------------------------------------------------------------

## A star as a flat outline (z, y), for the side of a car.
static func _star(at: Vector2, r: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in 10:
		var a: float = -PI * 0.5 + TAU * float(i) / 10.0
		var rr: float = r if i % 2 == 0 else r * 0.45
		out.append(at + Vector2(cos(a), sin(a)) * rr)
	return out


## Moonwalk: the riders sit with their backs to the way the train goes, so
## the car is drawn the other way round (the view turns it half round): its
## nose, the glowing crescent, is at +Z here. A smooth violet body with a
## silver band and a star on each side; seats with high backs and lap bars.
## The first car has a long rounded nose and a tall crescent in front of the
## riders' backs; the last has a lamp on a short tail fin.
static func _moon(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	var moon: Color = ModelStyle.glow(Palette.color("warm_white"))
	var star: Color = ModelStyle.glow(Palette.color("bulb"))
	Cars.bogies(kit, c, GAUGE, 0.0, [-0.75, 0.75])
	kit.box(_at(Vector3(0.0, 0.32, 0.0)), Vector3(0.6, 0.05, 1.02), c["body_dark"], 0.0)
	var side: PackedVector2Array = PackedVector2Array([Vector2(-1.05, 0.28), Vector2(1.05, 0.28), Vector2(1.1, 0.5), Vector2(1.05, 0.72), Vector2(0.5, 0.76), Vector2(-0.6, 0.66), Vector2(-1.05, 0.6)])
	var band: PackedVector2Array = PackedVector2Array([Vector2(-1.0, 0.44), Vector2(1.0, 0.46), Vector2(1.0, 0.5), Vector2(-1.0, 0.48)])
	for s: float in [-1.0, 1.0]:
		Cars.hull(kit, side, 0.04, c["body"], s * 0.64)
		Cars.hull(kit, band, 0.006, c["steel"], s * 0.684)
		Cars.hull(kit, _star(Vector2(0.1, 0.6), 0.1), 0.006, star, s * 0.684)
	for st: Transform3D in seats:
		_lap_seat(kit, c, st)
	if part == FRONT:
		# A long rounded nose past the last row, and the crescent standing on it.
		Cars.hull(kit, PackedVector2Array([Vector2(1.0, 0.26), Vector2(1.9, 0.3), Vector2(2.15, 0.4), Vector2(2.1, 0.55), Vector2(1.7, 0.7), Vector2(1.0, 0.76)]), 0.62, c["body"])
		Cars.hull(kit, PackedVector2Array([Vector2(1.0, 0.46), Vector2(2.05, 0.46), Vector2(2.08, 0.5), Vector2(1.0, 0.5)]), 0.625, c["steel"])
		var crescent: PackedVector2Array = PackedVector2Array()
		for i: int in 7:
			var a: float = PI + PI * float(i) / 6.0
			crescent.append(Vector2(cos(a) * 0.78, 1.42 + sin(a) * 0.78))
		for i: int in range(5, 0, -1):
			var x: float = lerpf(-0.78, 0.78, float(i) / 6.0)
			crescent.append(Vector2(x, 1.42 - 0.34 * (1.0 - (x / 0.78) * (x / 0.78))))
		Cars.slab(kit, crescent, 1.34, 1.42, moon)
		for s: float in [-1.0, 1.0]:
			kit.box(_at(Vector3(s * 0.5, 0.88, 1.38)), Vector3(0.03, 0.2, 0.04), c["steel"], 0.0)
		Cars.ball(kit, Vector3(0.0, 0.5, 2.18), 0.07, c["light"], 6, 4)
	if part == REAR:
		Cars.hull(kit, PackedVector2Array([Vector2(-0.7, 0.76), Vector2(-1.2, 0.76), Vector2(-1.4, 1.35), Vector2(-1.1, 1.35)]), 0.025, c["steel"])
		Cars.ball(kit, Vector3(0.0, 1.4, -1.3), 0.1, c["light"], 5, 4)


# Trapdoor --------------------------------------------------------------------

## Trapdoor: a heavy square car for a fall straight down, yellow with a black
## chevron band down both sides, a roll hoop over each row and shoulder
## harnesses. The first car has a striped bumper and a round amber lamp on a
## stand, the last a pair of red lamps.
static func _trap(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	var amber: Color = ModelStyle.glow(Palette.color("orange"))
	Cars.bogies(kit, c, GAUGE, 0.0, [-0.75, 0.75])
	kit.box(_at(Vector3(0.0, 0.32, 0.0)), Vector3(0.64, 0.05, 1.02), c["body_dark"], 0.0)
	var side: PackedVector2Array = PackedVector2Array([Vector2(-1.05, 0.26), Vector2(1.05, 0.26), Vector2(1.05, 0.74), Vector2(0.95, 0.82), Vector2(-0.95, 0.82), Vector2(-1.05, 0.74)])
	for s: float in [-1.0, 1.0]:
		Cars.hull(kit, side, 0.07, c["body"], s * 0.66)
		for k: int in 2:
			var z: float = -0.5 + 1.0 * float(k)
			Cars.hull(kit, PackedVector2Array([Vector2(z, 0.34), Vector2(z + 0.12, 0.34), Vector2(z + 0.22, 0.7), Vector2(z + 0.1, 0.7)]), 0.006, c["dark"], s * 0.737)
	for z: float in [-1.0, 1.0]:
		kit.box(_at(Vector3(0.0, 0.5, z)), Vector3(0.6, 0.2, 0.05), c["body"], 0.0)
	var rows: Dictionary = {}
	for st: Transform3D in seats:
		rows[snappedf(st.origin.z, 0.01)] = true
		_otsr(kit, c, st, 0.2)
	for zk: Variant in rows:
		var z: float = float(zk)
		for s: float in [-1.0, 1.0]:
			kit.cylinder(Vector3(s * 0.62, 0.8, z + 0.3), Vector3(s * 0.62, 1.15, z + 0.3), 0.04, 0.04, 4, c["chassis"], false)
		kit.cylinder(Vector3(-0.62, 1.15, z + 0.3), Vector3(0.62, 1.15, z + 0.3), 0.05, 0.05, 3, c["chassis"], true, false)
	if part == FRONT:
		var bump: PackedVector2Array = PackedVector2Array([Vector2(-1.0, 0.24), Vector2(-1.3, 0.28), Vector2(-1.34, 0.46), Vector2(-1.0, 0.6)])
		Cars.hull(kit, bump, 0.7, c["body"])
		for k: int in 3:
			var x: float = -0.5 + 0.5 * float(k)
			kit.box(Transform3D(Basis(Vector3.UP, 0.0), Vector3(x, 0.42, -1.33)), Vector3(0.1, 0.13, 0.02), c["dark"], 0.0)
		Cars.headlights(kit, c, -1.32, 0.4, 0.36)
		kit.cylinder(Vector3(0.0, 0.82, -0.98), Vector3(0.0, 1.05, -0.98), 0.05, 0.05, 6, c["chassis"], false)
		kit.sphere(Vector3(0.0, 1.17, -0.98), 0.15, amber, 8, 5, true)
	# Its tail lamps are the ones every car has (CarLamps).


# Somersault ------------------------------------------------------------------

## The somersault car turns about a line across it, 0.7 m over the rail, so
## it is drawn to look the same half round: a hub on that line, a frame at
## each end with a wheel carrier above and below it (the top two are guide
## rollers), and a wing out to each side with a seat at its tip. Each seat
## has a shell in the train color and a back in the rail color, so one sees
## it turn. Nothing reaches past 0.95 m from the line.
static func _somer(kit: MeshKit, c: Dictionary, part: int, seats: Array[Transform3D]) -> void:
	var pivot: float = SOMER_PIVOT
	kit.cylinder(Vector3(-0.5, pivot, 0.0), Vector3(0.5, pivot, 0.0), 0.3, 0.3, 12, c["body"], true)
	kit.cylinder(Vector3(-0.2, pivot, 0.0), Vector3(0.2, pivot, 0.0), 0.34, 0.34, 12, c["trim"], true, false)
	for z: float in [-0.55, 0.55]:
		kit.box(_at(Vector3(0.0, pivot, z)), Vector3(0.36, 0.55, 0.05), c["body_dark"], 0.0)
		for dy: float in [-0.5, 0.5]:
			var y: float = pivot + dy
			for s: float in [-1.0, 1.0]:
				kit.box(_at(Vector3(s * GAUGE, y, z)), Vector3(0.11, 0.07, 0.2), c["chassis"], 0.0)
				Cars.disc_x(kit, Vector3(s * (GAUGE + 0.15), y + dy * 0.14, z), 0.1, 0.07, c["wheel"], 6)
			kit.box(_at(Vector3(0.0, y, z)), Vector3(GAUGE, 0.04, 0.06), c["chassis"], 0.0)
	for s: float in [-1.0, 1.0]:
		kit.box(_at(Vector3(s * 0.95, pivot - 0.08, 0.0)), Vector3(0.5, 0.05, 0.8), c["body_dark"], 0.0)
		kit.box(_at(Vector3(s * 0.95, pivot - 0.08, 0.0)), Vector3(0.5, 0.012, 0.08), c["trim"], 0.0)
	for st: Transform3D in seats:
		_somer_seat(kit, c, st)
	if part == FRONT:
		kit.sphere(Vector3(0.0, pivot, -0.62), 0.09, c["light"], 6, 4, true)


const SOMER_PIVOT: float = 0.7


## A wide seat for the wings: a shell in the train color, a back and a
## headrest in the accent color on the other side, a lap bar, so the two
## colors show whichever way up the seat is.
static func _somer_seat(kit: MeshKit, c: Dictionary, s: Transform3D) -> void:
	kit.box(s * _at(Vector3(0.0, -0.06, 0.0)), Vector3(0.27, 0.05, 0.26), c["body"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.26, 0.26)), Vector3(0.27, 0.34, 0.06), c["body"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.26, 0.32)), Vector3(0.25, 0.3, 0.03), c["accent"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.66, 0.27)), Vector3(0.17, 0.09, 0.07), c["accent"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.18, -0.24)), Vector3(0.24, 0.035, 0.04), c["bar"], 0.0)
	kit.box(s * _at(Vector3(0.0, 0.04, -0.2)), Vector3(0.03, 0.12, 0.03), c["bar"], 0.0)
