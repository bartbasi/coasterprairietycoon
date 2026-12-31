# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The pieces for the tallest and fastest types (RIDES_80 pack l): the
## longest slope changes, the nine tile ones between steep and gentle, the
## extra long bends between steep and vertical, the overbanked turn and the
## outward banked hill; and the launch push a type may set. Shapes and
## forces against hand numbers, what the builder offers, the pieces built
## from the back end, undo, a save and a load, a train run through them at
## the speed they are meant for, and an overbanked turn counting as no
## inversion.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const G: float = 9.81
const NEW_FAMILIES: PackedStringArray = ["xxlong_slope", "xlong_vertical", "overbank", "outward_bank", "long9_slope"]
const NEW_PIECES: PackedStringArray = ["slope_0_1_xxlong", "slope_m1_0_xxlong", "slope_2_3_xlong", "slope_3_2_xlong", "slope_m2_m3_xlong",
	"slope_m3_m2_xlong", "overbank_l", "overbank_r", "outward_bank_l", "outward_bank_r", "slope_1_2_long9", "slope_m2_m1_long9"]
## The test circuit's station, heading east.
const AT: Vector2i = Vector2i(24, 20)

## The real definitions plus "test_giant": the launched coaster with the new
## families, a launch range up to 50 m/s, a launch push of 15 m/s^2 and a
## height limit of 150 m.
static var _lib: DefLibrary


static func _library() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
		var base: RideDef = _lib.rides["launched_coaster"]
		var d: RideDef = RideDef.new()
		d.id = "test_giant"
		d.name = "Test giant"
		d.category = base.category
		d.kind = "tracked"
		d.mode = base.mode
		d.model = base.model
		d.model_params = base.model_params.duplicate(true)
		d.breakdowns = base.breakdowns
		d.reliability = base.reliability
		d.track = base.track.duplicate(true)
		var families: Array = d.track["families"]
		families.append_array(NEW_FAMILIES)
		d.track["launch_max"] = 50
		d.track["launch_push"] = 15
		d.track["max_height"] = 150
		d.track["max_speed"] = 60
		_lib.rides[d.id] = d
	return _lib


static func _park(size: int = 96) -> Park:
	var p: Park = Park.new(_library(), 11)
	p.world.setup(size, size, 0)
	p.world.set_owned_rect(Rect2i(0, 0, size, size), true)
	p.finance.opening_cash = 1000000000
	p.finance.add(p, "L01", 1000000000)
	return p


## A closed circuit on test_giant, station at AT heading east: eight launch
## straights, onto the gentle climb, the outward banked hill leaning right,
## down to flat and up again into the overbanked turn right. That comes out
## nine rows south heading west; down to flat, 32 straights west, up into a
## second overbanked turn right, which comes back onto the station's row
## heading east, and down to flat into the station. In tiles from AT.x: the
## hill starts at 17, the first turn at 35, out at 34 nine rows down; the
## straights end at -1, the second turn starts at -4 and comes out at -3,
## and the last slope ends at 0, the station's back end.
func _circuit(p: Park) -> Ride:
	var ids: Array = Fx.times("straight:launch", 8)
	ids.append_array(["slope_0_1", "outward_bank_r", "slope_m1_0", "slope_0_1", "overbank_r", "slope_m1_0"])
	ids.append_array(Fx.times("straight", 32))
	ids.append_array(["slope_0_1", "overbank_r", "slope_m1_0"])
	return Fx.layout(p, AT.x, AT.y, 0, ids, false, true, "test_giant")


func _index_of(t: TrackRide, piece: String) -> int:
	for i: int in t.segments.size():
		if t.segments[i].piece == piece:
			return i
	return -1


func _same_basis(a: Basis, b: Basis) -> bool:
	return a.x.dot(b.x) > 0.9999 and a.y.dot(b.y) > 0.9999 and a.z.dot(b.z) > 0.9999


## Every pair of segments that follow each other in train order meets with
## the same point and frame. In train order the pieces built backward come
## first, the newest first, then the station and the pieces built forward.
## "" when all meet, else the first pair that does not.
func _joins(t: TrackRide) -> String:
	var n: int = t.segments.size()
	for i: int in n:
		var a: TrackSegment = t.segments[i]
		var next: int = i + 1
		if i == t.front_count:
			# The open front end, or the join that closes the circuit.
			if not t.is_circuit_complete():
				continue
			next = t.front_count + 1 if t.back_count > 0 else 0
		elif i == n - 1:
			next = 0
		var fa: Transform3D = a.frame_at(a.length)
		var fb: Transform3D = t.segments[next].frame_at(0.0)
		if fa.origin.distance_to(fb.origin) > 0.001 or not _same_basis(fa.basis, fb.basis):
			return "%s (%d) then %s (%d)" % [a.piece, i, t.segments[next].piece, next]
	return ""


## The save as the save store writes it: JSON with full precision.
func _text(d: Dictionary) -> String:
	return JSON.stringify(d, "", true, true)


# The launch push -------------------------------------------------------------------

## The push comes from the type's track.launch_push, 12 m/s^2 without it,
## and stays between 3 and 20 whatever the file says. A planning copy keeps
## it. Every type in data/ that sets one keeps it inside that range, so the
## clamp never changes what its author wrote.
func test_the_launch_push_comes_from_the_type() -> void:
	var d: RideDef = RideDef.new()
	d.track = {"launch_min": 10, "launch_max": 40}
	var cases: Array = [[null, 12.0], [16, 16.0], [15.5, 15.5], [2, 3.0], [-5, 3.0], [50, 20.0], ["hard", 12.0], [true, 12.0]]
	for row: Array in cases:
		if row[0] == null:
			d.track.erase("launch_push")
		else:
			d.track["launch_push"] = row[0]
		var t: TrackRide = TrackRide.new()
		t.setup(d, Vector2i(10, 10), 0, 1, 6)
		assert_eq(t.launch_push, float(row[1]), "launch_push %s" % str(row[0]))
		assert_eq(t.plan_copy().launch_push, t.launch_push, "a planning copy keeps it")
	assert_eq(TrackRide.LAUNCH_PUSH, 12.0, "the default is as before")
	var lib: DefLibrary = Fx.library()
	var ids: Array = lib.rides.keys()
	ids.sort()
	for id: Variant in ids:
		var tr: Dictionary = (lib.rides[id] as RideDef).track
		if tr.has("launch_push"):
			var v: Variant = tr["launch_push"]
			assert_true((v is int or v is float) and float(v) >= TrackRide.LAUNCH_PUSH_MIN and float(v) <= TrackRide.LAUNCH_PUSH_MAX,
				"%s: launch_push %s inside %s to %s" % [id, str(v), TrackRide.LAUNCH_PUSH_MIN, TrackRide.LAUNCH_PUSH_MAX])


## The motors of test_giant push at 15 m/s^2 while any car is on a launch
## piece. The step (v += a dt, then s += v dt) keeps
##   v^2 - v0^2 = 2 a (s - s0) - a dt (v - v0),
## so from where the front first meets the launch at v0, v^2 grows by
## 2 x 15 = 30 m^2/s^2 for each meter, less at most 15 x 0.005 x 25 = 1.9.
## Up to 24.82 m/s from about 2.75 m/s (the station's 2 m/s and up to one
## tick of push, 15 x 0.05 = 0.75) takes (24.82^2 - 2.75^2) / 30 = 20.3 m,
## inside the 32 m of launch. The default 12 m/s^2 would take 25.4 m.
func test_a_type_launch_push_drives_the_train() -> void:
	var p: Park = _park()
	var r: Ride = _circuit(p)
	assert_not_null(r, "circuit built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t.launch_push, 15.0, "the type's push")
	t.friction = 0.0
	t.drag = 0.0
	t.cars = 1
	t.launch_speed = 24.82
	t.reset_trains()
	t.start_test()
	var launch_start: float = t.segment_start(1)
	var launch_end: float = t.segment_start(9)
	var v0: float = -1.0
	var s0: float = 0.0
	var worst: float = 0.0
	var reached: float = -1.0
	var fastest: float = 0.0
	for tick: int in 20 * 30:
		t.step()
		var tr: TrackTrain = t.trains[0]
		if tr.front < launch_start:
			continue
		if tr.front - t.train_length() >= launch_end:
			break
		if v0 < 0.0:
			v0 = tr.speed
			s0 = tr.front
		elif tr.speed < 24.81:
			worst = maxf(worst, absf(tr.speed * tr.speed - v0 * v0 - 30.0 * (tr.front - s0)))
		elif reached < 0.0:
			reached = tr.front - launch_start
		fastest = maxf(fastest, tr.speed)
	print("    launch push 15: met at %.3f m/s, 24.82 m/s after %.2f m, off by at most %.3f m^2/s^2" % [v0, reached, worst])
	assert_true(v0 > 1.0 and v0 <= 2.0 + 15.0 * TrackRide.TICK + 0.001, "about the station tyres' speed: %.3f" % v0)
	assert_true(worst < 2.0, "v^2 grows 30 a meter: off by %.3f" % worst)
	assert_near(fastest, 24.82, 0.001, "held at the launch speed, never over")
	assert_true(reached > 18.5 and reached < 22.5, "24.82 m/s after about 20.3 m: %.2f" % reached)


# Shapes and forces -------------------------------------------------------------------

## The longest slope changes: 16 tiles and 16 m, the plain piece (3 tiles,
## 3 m) drawn 16/3 times as big. The pitch turns atan(0.5) = 0.46365 rad;
## its bend eases in and out over 60 % of the length and holds over the
## rest, so the bend's area is 0.7 of length x peak whatever the split:
##   peak = 0.46365 / (0.7 x 66.89 m) = 0.009902 /m (a radius of 101 m).
## At a steady v the most a rider is pressed down is cos(pitch) + v^2 x peak
## / 9.81, where the hold ends nearest flat, about 0.1 rad short of it (cos
## 0.995):
##   50 m/s: 0.995 + 2500 x 0.009902 / 9.81 = 0.995 + 2.523 = 3.52 g
##   40 m/s: 0.995 + 1600 x 0.009902 / 9.81 = 0.995 + 1.615 = 2.61 g
## The extra long one (12 tiles) gives 4.36 g and 3.15 g by the same sum.
func test_the_longest_slope_changes() -> void:
	for row: Array in [["slope_0_1_xxlong", "slope_0_1", 1], ["slope_m1_0_xxlong", "slope_m1_0", -1]]:
		var p: TrackPiece = TrackCatalog.piece(str(row[0]))
		var plain: TrackPiece = TrackCatalog.piece(str(row[1]))
		assert_not_null(p, str(row[0]))
		if p == null:
			continue
		assert_eq(p.family, "xxlong_slope")
		assert_eq(p.next_tile, Vector2i(16, 0), p.id + ": 16 tiles")
		assert_eq(p.rise, 16 * int(row[2]), p.id + ": 16 m")
		assert_eq([p.slope_in, p.slope_out, p.bank_in, p.bank_out, p.turn], [plain.slope_in, plain.slope_out, 0, 0, 0], p.id + ": the plain piece's ends")
		assert_near(p.length, 66.89, 0.01, p.id + " length")
		var peak: float = 0.0
		for c: Vector3 in p.curv:
			peak = maxf(peak, c.length())
		assert_near(peak, 0.46365 / (0.7 * p.length), 0.0002, p.id + ": the bend by the formula")
		assert_near(peak, 0.009902, 0.0002, p.id + ": the bend")
		assert_near(p.forces(50.0).y, 3.52, 0.02, p.id + " at 50 m/s")
		assert_near(p.forces(40.0).y, 2.61, 0.02, p.id + " at 40 m/s")
		assert_near(p.forces(50.0).x, 0.0, 0.0001, p.id + ": nothing sideways")
	assert_near(TrackCatalog.piece("slope_m1_0_xlong").forces(50.0).y, 4.36, 0.02, "the extra long one at 50 m/s")


## The nine tile slope changes: the plain piece between gentle and steep
## (3 tiles, 12 m) drawn three times as big, 9 tiles and 36 m. The pitch
## turns from atan(1/2) = 26.57 to atan(2) = 63.43 degrees, 36.87 degrees or
## 0.6435 rad, over a center line of 52.30 m, so
##   peak = 0.6435 / (0.7 x 52.30 m) = 0.01758 /m (a radius of 56.9 m).
## The bend grows over the first and last 0.3 of the piece and holds in the
## middle, so it turns 0.15 / 0.7 = 0.214 of the 36.87 degrees, 7.90, while
## it grows. Both pieces press riders down, most where the hold ends nearest
## gentle, 26.57 + 7.90 = 34.47 degrees from flat (cos 0.824):
##   50 m/s: 0.824 + 2500 x 0.01758 / 9.81 = 0.824 + 4.480 = 5.30 g
##   40 m/s: 0.824 + 1600 x 0.01758 / 9.81 = 0.824 + 2.867 = 3.69 g
## Between the long one (6 tiles: 7.55 and 5.13 g) and the extra long one
## (12 tiles: 4.19 and 2.98 g). The least is gravity on the steep end, cos
## 63.43 = 0.447 g.
func test_the_nine_tile_slope_changes() -> void:
	for row: Array in [["slope_1_2_long9", "slope_1_2", 36], ["slope_m2_m1_long9", "slope_m2_m1", -36]]:
		var p: TrackPiece = TrackCatalog.piece(str(row[0]))
		var plain: TrackPiece = TrackCatalog.piece(str(row[1]))
		assert_not_null(p, str(row[0]))
		if p == null:
			continue
		assert_eq(p.family, "long9_slope")
		assert_eq(p.next_tile, Vector2i(9, 0), p.id + ": 9 tiles")
		assert_eq(p.rise, int(row[2]), p.id + ": 36 m")
		assert_eq([p.slope_in, p.slope_out, p.bank_in, p.bank_out, p.turn], [plain.slope_in, plain.slope_out, 0, 0, 0], p.id + ": the plain piece's ends")
		assert_near(p.length, 52.30, 0.01, p.id + " length")
		assert_near(p.length, 3.0 * plain.length, 0.01, p.id + ": three times the plain one")
		var peak: float = 0.0
		for c: Vector3 in p.curv:
			peak = maxf(peak, c.length())
		assert_near(peak, 0.6435 / (0.7 * p.length), 0.0002, p.id + ": the bend by the formula")
		assert_near(p.forces(50.0).y, 5.30, 0.03, p.id + " at 50 m/s")
		assert_near(p.forces(40.0).y, 3.69, 0.03, p.id + " at 40 m/s")
		assert_near(p.forces(50.0).z, 0.447, 0.01, p.id + ": the least is the steep end's")
		assert_near(p.forces(50.0).x, 0.0, 0.0001, p.id + ": nothing sideways")
	assert_near(TrackCatalog.piece("slope_m2_m1_long").forces(50.0).y, 7.55, 0.03, "the long one at 50 m/s")
	assert_near(TrackCatalog.piece("slope_m2_m1_xlong").forces(50.0).y, 4.19, 0.03, "the extra long one at 50 m/s")


## The extra long bends between steep and vertical: 3 tiles and 48 m, the
## one tile bend (16 m) drawn three times as big. The pitch turns from
## atan(2) to 90 degrees, again 0.46365 rad, so
##   peak = 0.46365 / (0.7 x 50.17 m) = 0.013202 /m (a radius of 76 m).
## The bends that press riders down (steep up into vertical up, vertical
## down out to steep down) do it most where the hold ends nearest steep,
## 69.1 degrees from flat, where gravity adds cos 69.1 = 0.357:
##   50 m/s: 0.357 + 2500 x 0.013202 / 9.81 = 0.357 + 3.364 = 3.72 g
##   40 m/s: 0.357 + 1600 x 0.013202 / 9.81 = 0.357 + 2.153 = 2.51 g
## The one tile bend gives 10.43 g and 6.80 g. The two that crest (vertical
## up to steep up, steep down to vertical down) lift riders instead: at
## most 0.45 g (steep, cos 63.4) and at 50 m/s at least about 0.08 - 3.36
## = -3.3 g, where the hold ends nearest vertical (cos about 0.08). They
## belong where the train is slow, over a top hat.
func test_the_extra_long_vertical_bends() -> void:
	for row: Array in [["slope_2_3_xlong", 2, 3, 48], ["slope_3_2_xlong", 3, 2, 48], ["slope_m2_m3_xlong", -2, -3, -48], ["slope_m3_m2_xlong", -3, -2, -48]]:
		var p: TrackPiece = TrackCatalog.piece(str(row[0]))
		assert_not_null(p, str(row[0]))
		if p == null:
			continue
		assert_eq(p.family, "xlong_vertical")
		assert_eq(p.next_tile, Vector2i(3, 0), p.id + ": 3 tiles")
		assert_eq([p.slope_in, p.slope_out, p.rise], [row[1], row[2], row[3]], p.id + " ends")
		assert_near(p.length, 50.17, 0.01, p.id + " length")
		var peak: float = 0.0
		for c: Vector3 in p.curv:
			peak = maxf(peak, c.length())
		assert_near(peak, 0.46365 / (0.7 * p.length), 0.0002, p.id + ": the bend by the formula")
		var presses: bool = absi(int(row[1])) == 2 and int(row[1]) > 0 or int(row[1]) == -3
		if presses:
			assert_near(p.forces(50.0).y, 3.72, 0.03, p.id + " at 50 m/s")
			assert_near(p.forces(40.0).y, 2.51, 0.03, p.id + " at 40 m/s")
		else:
			assert_true(p.forces(50.0).y < 0.46, p.id + " never presses harder than gravity on the steep slope")
			assert_true(p.forces(50.0).z < -2.9 and p.forces(50.0).z > -3.4, p.id + " lifts riders at 50 m/s: %.2f" % p.forces(50.0).z)
	assert_near(TrackCatalog.piece("slope_2_3").forces(40.0).y, 6.80, 0.03, "the one tile bend at 40 m/s")


## The overbanked turn, worked out at its top. The piece is half a turn
## 9 tiles (36 m) to the side over 80.37 m, its top 16.39 m above its ends.
## There the turn bends kh = 0.05212 /m across and the crest kv = 0.06593
## /m down (the piece's own numbers). A rider at speed v feels v^2 kh across
## and g - v^2 kv up; the roll that turns all of it into the seat has
## tan(roll) = v^2 kh / (g - v^2 kv). For a roll of 115 degrees (tan -2.1445):
##   v^2 = g / (kv + kh / tan 115) = 9.81 / (0.06593 - 0.02430) = 235.7,
##   v = 15.35 m/s over the top, sqrt(235.7 + 2 x 9.81 x 16.39) = 23.61 m/s
##   in at the climb. Pressed into the seat by sqrt(12.28^2 + 5.73^2) / 9.81
##   = 1.38 g there.
## Lower down the train is faster by the height, and the roll follows the
## push there too, so a rider at the shaped speed feels nothing sideways
## anywhere on it.
func test_the_overbanked_turn_at_its_top() -> void:
	for hand: int in [-1, 1]:
		var p: TrackPiece = TrackCatalog.piece("overbank_" + ("l" if hand < 0 else "r"))
		assert_not_null(p)
		if p == null:
			continue
		assert_eq([p.family, p.element, p.hand, p.turn, p.rise], ["overbank", "overbank", hand, 2, 0], p.id)
		assert_eq([p.slope_in, p.slope_out, p.bank_in, p.bank_out], [1, -1, 0, 0], p.id + ": gentle up in, gentle down out, level ends")
		assert_eq(p.next_tile, Vector2i(-1, 9 * hand), p.id + ": 9 tiles to the side, back the way it came")
		assert_near(p.length, 80.37, 0.01, p.id + " length")
		assert_near(p.top, 16.39, 0.01, p.id + " top")
		var top: int = 0
		for i: int in p.pos.size():
			if p.pos[i].y > p.pos[top].y:
				top = i
		var q: Vector4 = p.rot[top]
		var b: Basis = Basis(Quaternion(q.x, q.y, q.z, q.w))
		assert_near(rad_to_deg(acos(b.y.y)), 115.0, 0.2, p.id + ": banked 115 degrees over the top")
		# Over the top the train runs across, and the middle of the turn lies
		# back toward the row it started on (+Z) for either hand.
		assert_true(b.y.z > 0.85, p.id + ": leaning into the turn")
		var k: Vector3 = p.curv[top]
		assert_near(-k.y, 0.06593, 0.0005, p.id + ": the crest's bend")
		assert_near(Vector2(k.x, k.z).length(), 0.05212, 0.0005, p.id + ": the turn's bend")
		var v: float = TrackCatalog.overbank_speed()
		assert_near(v, 15.35, 0.01, "the speed over the top")
		var felt: Vector3 = k * v * v + Vector3(0.0, G, 0.0)
		assert_near(felt.dot(b.y) / G, 1.38, 0.01, p.id + ": pressed into the seat over the top")
		assert_near(felt.dot(b.x) / G, 0.0, 0.01, p.id + ": nothing sideways over the top")
		assert_near(sqrt(v * v + 2.0 * G * p.top), 23.61, 0.01, "the speed in at the climb")
		# The rail leans past upright: its up points down (below the lap's
		# -0.1). Still no inversion, see test_an_overbanked_turn_is_no_inversion.
		var least_up: float = 1.0
		for i: int in p.rot.size():
			var qq: Vector4 = p.rot[i]
			least_up = minf(least_up, Basis(Quaternion(qq.x, qq.y, qq.z, qq.w)).y.y)
		assert_true(least_up < -0.4, p.id + ": up points %.2f down at most" % least_up)


## The outward banked hill is the camelback's center line, leaning 45
## degrees to one side over the top. Over the top at v it bends 0.02609 /m
## down (the camelback's number), so a rider feels b = 1 - v^2 x 0.02609 /
## 9.81 g up in the world, turned by the lean: b cos 45 into the seat and
## -b sin 45 sideways (positive to the rider's right). At 21 m/s:
##   b = 1 - 441 x 0.02609 / 9.81 = 1 - 1.1729 = -0.173: -0.122 g into the
##   seat (lifted), 0.122 g sideways toward the low side, so the riders are
##   thrown up and toward the high side.
func test_the_outward_banked_hill() -> void:
	var camel: TrackPiece = TrackCatalog.piece("camelback")
	for hand: int in [-1, 1]:
		var p: TrackPiece = TrackCatalog.piece("outward_bank_" + ("l" if hand < 0 else "r"))
		assert_not_null(p)
		if p == null:
			continue
		assert_eq([p.family, p.element, p.hand, p.turn, p.rise, p.next_tile], ["outward_bank", "outward_bank", hand, 0, 0, Vector2i(12, 0)], p.id)
		assert_eq([p.slope_in, p.slope_out, p.bank_in, p.bank_out], [1, -1, 0, 0], p.id + " ends")
		assert_true(p.pos == camel.pos, p.id + ": the camelback's center line")
		var mid: int = int(0.5 * p.pos.size())
		var q: Vector4 = p.rot[mid]
		var b: Basis = Basis(Quaternion(q.x, q.y, q.z, q.w))
		assert_near(rad_to_deg(acos(b.y.y)), 45.0, 0.2, p.id + ": leans 45 degrees over the top")
		assert_true(b.y.x * hand > 0.0, p.id + ": to its own side")
		var felt: Vector3 = p.curv[mid] * 441.0 + Vector3(0.0, G, 0.0)
		assert_near(felt.dot(b.y) / G, -0.122, 0.005, p.id + ": lifted at 21 m/s")
		assert_near(felt.dot(b.x) / G * hand, 0.122, 0.005, p.id + ": pushed toward the low side at 21 m/s")


# The builder ---------------------------------------------------------------------------

## A type that lists the new families gets them, others never see them. With
## the large size the longest slope change the type has is picked, but the
## nine tile ones go in place of the 12 tile ones between steep and gentle;
## the elements first step onto the gentle climb, and turn picks the hand.
func test_the_builder_offers_them_only_to_types_that_list_them() -> void:
	var p: Park = _park(64)
	var giant: RideDef = _library().rides["test_giant"]
	var launched: RideDef = _library().rides["launched_coaster"]
	for family: String in NEW_FAMILIES:
		assert_eq(TrackBuilder.family_state(p, giant, family), "ok", family)
	var ids: Array = _library().rides.keys()
	ids.sort()
	for id: Variant in ids:
		var d: RideDef = _library().rides[id]
		if d.kind != "tracked" or id == "test_giant":
			continue
		var families: Variant = d.track.get("families")
		for family: String in NEW_FAMILIES:
			if families is Array and (families as Array).has(family):
				continue
			assert_eq(TrackBuilder.family_state(p, d, family), "hidden", "%s: %s" % [id, family])
	var large: Array = [
		[-1, {"slope": 0}, "slope_m1_0_xxlong"], [0, {"slope": 1}, "slope_0_1_xxlong"], [0, {"slope": 2}, "slope_0_1_xxlong"],
		[1, {"slope": 2}, "slope_1_2_long9"], [-2, {"slope": 0}, "slope_m2_m1_long9"], [2, {"slope": 3}, "slope_2_3_xlong"],
		[3, {"slope": 0}, "slope_3_2_xlong"], [-2, {"slope": -3}, "slope_m2_m3_xlong"], [-3, {"slope": 0}, "slope_m3_m2_xlong"],
		[0, {"slope": -1}, "slope_0_m1_long"],
	]
	for row: Array in large:
		var wanted: Dictionary = (row[1] as Dictionary).duplicate()
		wanted["size"] = "large"
		assert_eq(TrackBuilder.choose(p, giant, int(row[0]), 0, wanted), str(row[2]), "giant from slope %d to %s" % [row[0], wanted])
	# The same steps for a type without the new families stay as they were.
	assert_eq(TrackBuilder.choose(p, launched, -1, 0, {"slope": 0, "size": "large"}), "slope_m1_0_xlong", "launched: extra long")
	assert_eq(TrackBuilder.choose(p, launched, -2, 0, {"slope": 0, "size": "large"}), "slope_m2_m1_xlong", "launched: the 12 tile one")
	assert_eq(TrackBuilder.choose(p, launched, 2, 0, {"slope": 3, "size": "large"}), "slope_2_3", "launched: the one tile bend")
	assert_eq(TrackBuilder.choose(p, launched, -3, 0, {"slope": 0, "size": "large"}), "slope_m3_m2", "launched: the one tile bend")
	assert_eq(TrackBuilder.choose(p, giant, -1, 0, {"slope": 0, "size": "medium"}), "slope_m1_0", "another size: the plain piece")
	# Elements.
	assert_eq(TrackBuilder.choose(p, giant, 1, 0, {"element": "overbank", "turn": 1}), "overbank_r")
	assert_eq(TrackBuilder.choose(p, giant, 1, 0, {"element": "overbank", "turn": -1}), "overbank_l")
	assert_eq(TrackBuilder.choose(p, giant, 1, 0, {"element": "outward_bank", "turn": 1}), "outward_bank_r")
	assert_eq(TrackBuilder.choose(p, giant, 1, 0, {"element": "outward_bank", "turn": -1}), "outward_bank_l")
	assert_eq(TrackBuilder.choose(p, giant, 0, 0, {"element": "overbank"}), "slope_0_1", "climbs first")
	assert_eq(TrackBuilder.choose(p, giant, -1, 0, {"element": "outward_bank"}), "slope_m1_0", "levels out first")
	assert_eq(TrackBuilder.choose(p, launched, 1, 0, {"element": "overbank"}), "", "not the launched coaster's")
	assert_eq(TrackBuilder.family_name("overbank"), "Overbanked turn")
	assert_eq(TrackBuilder.family_name("outward_bank"), "Outward banked hill")
	assert_eq(TrackBuilder.family_name("long9_slope"), "Nine tile slope change")
	# The element list names them, for the type that has them only.
	var id: int = Fx.start(p, 4, 30, 0, 1, 6, "test_giant")
	var other: int = Fx.start(p, 4, 10, 0, 1, 6, "launched_coaster")
	assert_true(id > 0 and other > 0, "stations")
	if id == 0 or other == 0:
		return
	var names: PackedStringArray = PackedStringArray()
	for item: Dictionary in TrackBuilder.options(p, id, true)["elements"]:
		names.append(str(item["name"]))
	assert_true(names.has("Overbanked turn") and names.has("Outward banked hill"), "listed: %s" % ", ".join(names))
	for item: Dictionary in TrackBuilder.options(p, other, true)["elements"]:
		assert_false(["Overbanked turn", "Outward banked hill"].has(str(item["name"])), "not listed for the launched coaster")


## A type must list what the new families need: the long ones the large
## size, the vertical bends vertical slopes too.
func test_a_type_that_lists_them_without_what_they_need_is_caught() -> void:
	var d: RideDef = RideDef.new()
	d.track = {"families": ["straight", "curve_medium", "xxlong_slope", "xlong_vertical", "long9_slope"], "curve_sizes": ["medium"]}
	var bad: PackedStringArray = TrackBuilder.unusable_families(d)
	assert_eq(bad.size(), 3, "; ".join(bad))
	assert_true(" ".join(bad).contains("xxlong_slope: needs the large size"), "; ".join(bad))
	assert_true(" ".join(bad).contains("xlong_vertical: needs the large size"), "; ".join(bad))
	assert_true(" ".join(bad).contains("long9_slope: needs the large size"), "; ".join(bad))
	d.track = {"families": ["straight", "curve_medium", "curve_large", "xxlong_slope", "xlong_vertical", "long9_slope"], "curve_sizes": ["medium", "large"]}
	bad = TrackBuilder.unusable_families(d)
	assert_eq(bad.size(), 1, "; ".join(bad))
	assert_true(" ".join(bad).contains("xlong_vertical: the track after the bend needs vertical_slope"), "; ".join(bad))
	var good: RideDef = _library().rides["test_giant"]
	assert_eq(TrackBuilder.unusable_families(good).size(), 0, "; ".join(TrackBuilder.unusable_families(good)))


## Built with the window's own steps at both ends, the pieces meet their
## neighbours and the station: built at the back end they run reversed, the
## mirror of the piece built forward. Undo takes each off again.
func test_built_at_both_ends_and_undone() -> void:
	var p: Park = _park(96)
	var id: int = Fx.start(p, 40, 40, 0, 1, 6, "test_giant")
	assert_true(id > 0, "station")
	if id == 0:
		return
	var t: TrackRide = p.rides.ride(id).track
	var front: String = Fx.build(p, id, 1, 0, 0, "large", "overbank")
	front += " " + Fx.build(p, id, 1, 0, 0, "large", "overbank")
	front += " " + Fx.build(p, id, 0, 0, 0, "large")
	assert_eq(front, "slope_0_1_xxlong overbank_r slope_m1_0_xxlong", "front: up, the turn, down")
	var back: String = Fx.build(p, id, -1, 0, 0, "large", "outward_bank", "", false)
	back += " " + Fx.build(p, id, -1, 0, 0, "large", "outward_bank", "", false)
	assert_eq(back, "slope_0_1_xxlong outward_bank_l", "back: up walking away, then the hill")
	assert_eq(_joins(t), "", "every piece meets the next")
	var last: TrackSegment = t.last_segment(false)
	assert_true(last.reversed, "the back piece runs reversed")
	# Walking away it leans left; the trains run it the other way, so over
	# its top their right side is the low one, 45 degrees down: they lean
	# right, the mirror of the piece.
	var mid: Transform3D = last.frame_at(0.5 * last.length)
	assert_near(mid.basis.x.y, -sin(PI / 4.0), 0.01, "the trains lean right over the top")
	# Undo the newest piece at each end.
	for at_front: bool in [true, false]:
		var before: int = t.segments.size()
		var newest: String = t.last_segment(at_front).piece
		var cmd: Dictionary = TrackArea.track_remove_last(id, at_front)
		var res: CommandResult = p.execute(cmd)
		assert_true(res.ok, "removed %s: %s" % [newest, res.error])
		assert_eq(t.segments.size(), before - 1, "one piece fewer")
		if res.ok and not res.inverse.is_empty():
			var again: CommandResult = p.execute(res.inverse[0])
			assert_true(again.ok, "undo puts %s back: %s" % [newest, again.error])
			assert_eq(t.last_segment(at_front).piece, newest, "the same piece back")
	assert_eq(_joins(t), "", "every piece meets the next after the undo")


## The nine tile pieces built with the window's own steps at both ends meet
## their neighbours, 16 + 36 = 52 m up at each end. Undo takes each off and
## puts it back.
func test_the_nine_tile_pieces_built_at_both_ends_and_undone() -> void:
	var p: Park = _park(96)
	var id: int = Fx.start(p, 40, 40, 0, 1, 6, "test_giant")
	assert_true(id > 0, "station")
	if id == 0:
		return
	var t: TrackRide = p.rides.ride(id).track
	var front: String = Fx.build(p, id, 0, 1, 0, "large") + " " + Fx.build(p, id, 0, 2, 0, "large")
	assert_eq(front, "slope_0_1_xxlong slope_1_2_long9", "front: up, then up steep")
	var back: String = Fx.build(p, id, 0, 1, 0, "large", "", "", false) + " " + Fx.build(p, id, 0, 2, 0, "large", "", "", false)
	assert_eq(back, "slope_0_1_xxlong slope_1_2_long9", "back: up walking away, then steep")
	assert_eq(_joins(t), "", "every piece meets the next")
	assert_true(t.last_segment(false).reversed, "the back piece runs reversed")
	assert_eq(int(t.end_state(true)["z"]), 52, "52 m up at the front")
	assert_eq(int(t.end_state(false)["z"]), 52, "52 m up at the back")
	for at_front: bool in [true, false]:
		var newest: String = t.last_segment(at_front).piece
		var res: CommandResult = p.execute(TrackArea.track_remove_last(id, at_front))
		assert_true(res.ok, "removed %s: %s" % [newest, res.error])
		if res.ok and not res.inverse.is_empty():
			var again: CommandResult = p.execute(res.inverse[0])
			assert_true(again.ok, "undo puts %s back: %s" % [newest, again.error])
			assert_eq(t.last_segment(at_front).piece, newest, "the same piece back")
	assert_eq(_joins(t), "", "every piece meets the next after the undo")


## The repair advice for a hard pull-out offers a longer piece where the
## type has one: the longest after the extra long one, and after the long
## one between steep and gentle the nine tile one. The builder gives a type
## with the nine tile ones those in place of the 12 tile ones, so after the
## nine tile one nothing longer is offered.
func test_a_hard_pull_out_is_offered_the_longest_piece() -> void:
	var p: Park = _park(96)
	var r: Ride = Fx.layout(p, 30, 20, 20, ["slope_0_m1", "slope_m1_0_xlong"], false, true, "test_giant")
	var drop: Ride = Fx.layout(p, 30, 40, 60, ["slope_0_m3", "slope_m3_m2"], false, true, "test_giant")
	var plain: Ride = Fx.layout(p, 30, 60, 20, ["slope_0_m1", "slope_m1_0_xlong"], false, true, "launched_coaster")
	# 60 m less 2, 8 and 24 m, and less 2, 8 and 36 m.
	var steep: Ride = Fx.layout(p, 30, 72, 60, ["slope_0_m1", "slope_m1_m2", "slope_m2_m1_long"], false, true, "test_giant")
	var nine: Ride = Fx.layout(p, 30, 84, 60, ["slope_0_m1", "slope_m1_m2", "slope_m2_m1_long9"], false, true, "test_giant")
	assert_true(r != null and drop != null and plain != null and steep != null and nine != null, "built")
	if r == null or drop == null or plain == null or steep == null or nine == null:
		return
	assert_eq(TrackArea.cure_for(p, r.id, 2, "vertical_down"), "longer", "the giant has the longest pull-out")
	assert_eq(TrackArea.cure_for(p, drop.id, 2, "vertical_down"), "longer", "and the extra long vertical bend")
	assert_ne(TrackArea.cure_for(p, plain.id, 2, "vertical_down"), "longer", "the launched coaster has nothing longer")
	assert_eq(TrackArea.cure_for(p, steep.id, 3, "vertical_down"), "longer", "after the long one, the nine tile one")
	assert_ne(TrackArea.cure_for(p, nine.id, 3, "vertical_down"), "longer", "nothing longer than the nine tile one")


# A train through them -----------------------------------------------------------------

## A one car train with no friction or drag, launched to 24.82 m/s:
##   v^2 = 24.82^2 - 2 x 9.81 x h for h the car's height above the launch.
## Over the outward banked hill's top (3 m up, plus its 7.35 m):
##   v^2 = 616.03 - 19.62 x 10.35 = 412.97, v = 20.32 m/s;
##   b = 1 - 412.97 x 0.02609 / 9.81 = -0.098, so -0.070 g into the seat
##   and 0.070 g toward the low side (to the right, positive).
## Over the overbanked turn's top (3 m up plus 16.39 m):
##   v^2 = 616.03 - 19.62 x 19.39 = 235.6, v = 15.35 m/s, its shaped speed,
##   so 1.38 g into the seat and nothing sideways (see the piece's test).
## On the whole turn a rider at the shaped speed feels at most 2.09 g, on
## the climbing bank, and next to nothing sideways. The test takes the tick
## nearest each top.
func test_a_train_rides_them_at_their_speed() -> void:
	var p: Park = _park()
	var r: Ride = _circuit(p)
	assert_not_null(r, "circuit built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete(), "closed by hand")
	t.friction = 0.0
	t.drag = 0.0
	t.cars = 1
	t.launch_speed = 24.82
	t.reset_trains()
	t.start_test()
	var watch: Array = []
	for piece: String in ["outward_bank_r", "overbank_r"]:
		var i: int = _index_of(t, piece)
		watch.append({"piece": piece, "from": t.segment_start(i), "to": t.segment_start(i + 1), "best_h": -1.0, "v": 0.0, "g": Vector2.ZERO,
			"most": -9.0, "least": 9.0, "side": 0.0})
	for tick: int in 20 * 40:
		t.step()
		var tr: TrackTrain = t.trains[0]
		var mid: float = tr.front - 0.5 * t.train_length()
		if mid >= float(watch[1]["to"]):
			break
		for w: Dictionary in watch:
			if mid < float(w["from"]) or mid >= float(w["to"]):
				continue
			var g: Vector2 = t.rider_g(0)
			w["most"] = maxf(float(w["most"]), g.x)
			w["least"] = minf(float(w["least"]), g.x)
			w["side"] = maxf(float(w["side"]), absf(g.y))
			var h: float = t.height_at_distance(mid)
			if h > float(w["best_h"]):
				w["best_h"] = h
				w["v"] = tr.speed
				w["g"] = g
	for w: Dictionary in watch:
		print("    %s: top %.3f m at %.3f m/s, %.3f g up %.3f g side there; %.3f to %.3f g, at most %.3f g sideways" % [w["piece"], w["best_h"],
			w["v"], (w["g"] as Vector2).x, (w["g"] as Vector2).y, w["least"], w["most"], w["side"]])
	var hill: Dictionary = watch[0]
	assert_near(float(hill["best_h"]), 3.0 + 7.35, 0.05, "the hill's top")
	assert_near(float(hill["v"]), 20.32, 0.06, "speed over the hill")
	assert_near((hill["g"] as Vector2).x, -0.070, 0.03, "lifted a little over the hill")
	assert_near((hill["g"] as Vector2).y, 0.070, 0.03, "pushed toward the low side")
	var turn: Dictionary = watch[1]
	assert_near(float(turn["best_h"]), 3.0 + 16.39, 0.05, "the turn's top")
	assert_near(float(turn["v"]), 15.35, 0.06, "its shaped speed over the top")
	assert_near((turn["g"] as Vector2).x, 1.38, 0.03, "pressed into the seat over the top")
	assert_near((turn["g"] as Vector2).y, 0.0, 0.03, "nothing sideways over the top")
	assert_near(float(turn["most"]), 2.09, 0.05, "the most on the turn")
	assert_true(float(turn["side"]) < 0.05, "next to nothing sideways on the whole turn: %.3f" % float(turn["side"]))


## A giant vertical drop with the long pull-outs: the chain to 138 m, flat
## to vertical in the short pieces (2 + 8 + 16 m) and back to flat in the
## long ones: to steep in slope_m3_m2_xlong (48 m), to gentle in
## slope_m2_m1_xlong (48 m), to flat in slope_m1_0_xxlong (16 m). Then home
## round two overbanked turns, closed by hand as in _circuit(). A one car
## train with no friction or drag; once it is off the chain it keeps
##   v^2 = E - 2 x 9.81 x h,  E = v1^2 + 2 x 9.81 x h1
## from where it left the chain (about the chain's speed at 138 m, so E is
## about 9 + 2707.6). Each pull-out pushes hardest where its steady bend
## ends nearest the bottom, the train fastest there (the pieces' numbers):
##   slope_m3_m2_xlong: 78.22 m up, pitch 68.51 degrees, bend 0.01297 /m.
##     v^2 = 9 + 19.62 x 59.78 = 1181.9 (34.4 m/s):
##     cos 68.51 + 1181.9 x 0.01297 / 9.81 = 0.366 + 1.563 = 1.93 g.
##   slope_m2_m1_xlong: 25.28 m up, pitch 33.39, bend 0.01315.
##     v^2 = 9 + 19.62 x 112.72 = 2220.6 (47.1 m/s): 0.835 + 2.977 = 3.81 g.
##   slope_m1_0_xxlong: 0.34 m up, pitch 4.37, bend 0.00990.
##     v^2 = 9 + 19.62 x 137.66 = 2709.9 (52.1 m/s): 0.997 + 2.735 = 3.73 g.
## All under the 4.5 g warning. The test works each one out with the E it
## measured. The plain pieces there would give 5.8 g or more: the bend to
## gentle drawn twice as big gives 5.8 g where the extra long one gives 3.8.
func test_a_giant_drop_pulls_out_by_the_hand_numbers() -> void:
	var p: Park = _park(112)
	var ids: Array = ["slope_0_1_long:lift"]
	ids.append_array(Fx.times("slope_1_1:lift", 3))
	ids.append("slope_1_2:lift")
	ids.append_array(Fx.times("slope_2_2:lift", 13))
	ids.append_array(["slope_2_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_m2", "slope_m2_m3", "slope_m3_m2_xlong", "slope_m2_m1_xlong", "slope_m1_0_xxlong"])
	ids.append_array(["slope_0_1", "overbank_r", "slope_m1_0"])
	ids.append_array(Fx.times("straight", 71))
	ids.append_array(["slope_0_1", "overbank_r", "slope_m1_0"])
	var r: Ride = Fx.layout(p, 14, 30, 0, ids, false, true, "test_giant")
	assert_not_null(r, "built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete(), "closed by hand")
	assert_eq(_joins(t), "", "every piece meets the next")
	assert_near(t.top(), 138.0, 0.01, "138 m up")
	# [piece, height, pitch in degrees, bend]
	var hand: Array = [["slope_m3_m2_xlong", 78.22, 68.51, 0.01297], ["slope_m2_m1_xlong", 25.28, 33.39, 0.01315], ["slope_m1_0_xxlong", 0.34, 4.37, 0.00990]]
	_check_pull_outs(t, "slope_0_m1", hand, 138.0)


## A vertical drop of 113 m, the height the nine tile piece is for: the
## chain to 113 m (3 + 4 x 2 + 12 + 10 x 8 + 8 + 2), over the edge (5 m),
## one vertical piece (8 m), the extra long vertical bend to steep (48 m),
## the nine tile one to gentle (36 m) and the longest one to flat (16 m):
## 5 + 8 + 48 + 36 + 16 = 113. Home as in the giant drop: in tiles the lift
## takes 24 and the drop 29, so the way back west is 24 + 29 + 6 = 59
## straights. A one car train with no friction or drag keeps
##   v^2 = E - 2 x 9.81 x h,  E about 9 + 19.62 x 113 = 2226.1
## (about 3 m/s over the top). Each pull-out pushes hardest where its steady
## bend ends nearest the bottom (the pieces' numbers):
##   slope_m3_m2_xlong: 65.76 m up, pitch 68.14 degrees, bend 0.01280 /m.
##     v^2 = 2226.1 - 19.62 x 65.76 = 935.9 (30.6 m/s):
##     cos 68.14 + 935.9 x 0.01280 / 9.81 = 0.372 + 1.221 = 1.59 g.
##   slope_m2_m1_long9: 22.86 m up, pitch 33.21, bend 0.01750.
##     v^2 = 2226.1 - 19.62 x 22.86 = 1777.6 (42.2 m/s):
##     0.837 + 1777.6 x 0.01750 / 9.81 = 0.837 + 3.171 = 4.01 g.
##   slope_m1_0_xxlong: 0.34 m up, pitch 4.37, bend 0.00990.
##     v^2 = 2226.1 - 19.62 x 0.34 = 2219.4 (47.1 m/s):
##     0.997 + 2219.4 x 0.00990 / 9.81 = 0.997 + 2.240 = 3.24 g.
## All under the 4.5 g warning. The long one (6 tiles) would push 5.13 g at
## a steady 40 m/s, and with the 12 tile one the drop is 117 m.
func test_a_113_m_drop_pulls_out_with_the_nine_tile_piece() -> void:
	var p: Park = _park(96)
	var ids: Array = ["slope_0_1:lift"]
	ids.append_array(Fx.times("slope_1_1:lift", 4))
	ids.append("slope_1_2:lift")
	ids.append_array(Fx.times("slope_2_2:lift", 10))
	ids.append_array(["slope_2_1:lift", "slope_1_0:lift", "slope_0_m3", "slope_m3_m3", "slope_m3_m2_xlong", "slope_m2_m1_long9", "slope_m1_0_xxlong"])
	ids.append_array(["slope_0_1", "overbank_r", "slope_m1_0"])
	ids.append_array(Fx.times("straight", 59))
	ids.append_array(["slope_0_1", "overbank_r", "slope_m1_0"])
	var r: Ride = Fx.layout(p, 14, 30, 0, ids, false, true, "test_giant")
	assert_not_null(r, "built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete(), "closed by hand")
	assert_eq(_joins(t), "", "every piece meets the next")
	assert_near(t.top(), 113.0, 0.01, "113 m up")
	var hand: Array = [["slope_m3_m2_xlong", 65.76, 68.14, 0.01280], ["slope_m2_m1_long9", 22.86, 33.21, 0.01750], ["slope_m1_0_xxlong", 0.34, 4.37, 0.00990]]
	_check_pull_outs(t, "slope_0_m3", hand, 113.0)


## Runs a one car train with no friction or drag from the station over the
## drop that starts at the piece off_chain, and holds the most push on each
## piece of hand ([piece, height, pitch in degrees, bend] at the push's
## peak) to the hand number worked out with the E = v^2 + 2 g h the train
## had once its rear was past off_chain. top is the drop's height in m.
func _check_pull_outs(t: TrackRide, off_chain_piece: String, hand: Array, top: float) -> void:
	t.friction = 0.0
	t.drag = 0.0
	t.cars = 1
	t.reset_trains()
	t.start_test()
	var off_chain: float = t.segment_start(_index_of(t, off_chain_piece))
	var peaks: Array = []
	for row: Array in hand:
		var i: int = _index_of(t, str(row[0]))
		peaks.append({"from": t.segment_start(i), "to": t.segment_start(i + 1), "g": -9.0, "v": 0.0})
	var energy: float = -1.0
	var bottom_v: float = 0.0
	for tick: int in 20 * 150:
		t.step()
		var tr: TrackTrain = t.trains[0]
		var mid: float = tr.front - 0.5 * t.train_length()
		if mid >= float(peaks[peaks.size() - 1]["to"]):
			bottom_v = tr.speed
			break
		if energy < 0.0:
			if tr.front - t.train_length() >= off_chain:
				energy = tr.speed * tr.speed + 2.0 * G * t.height_at_distance(mid)
			continue
		for w: Dictionary in peaks:
			if mid >= float(w["from"]) and mid < float(w["to"]):
				var g: float = t.rider_g(0).x
				if g > float(w["g"]):
					w["g"] = g
					w["v"] = tr.speed
	assert_true(energy > 0.0, "the train left the chain")
	print("    drop: E %.1f (v at %.0f m %.2f m/s), at the bottom %.2f m/s" % [energy, top, sqrt(maxf(0.0, energy - 2.0 * G * top)), bottom_v])
	for k: int in hand.size():
		var row: Array = hand[k]
		var w: Dictionary = peaks[k]
		var v2: float = energy - 2.0 * G * float(row[1])
		var want: float = cos(deg_to_rad(float(row[2]))) + v2 * float(row[3]) / G
		print("    %s: %.3f g at %.2f m/s, by hand %.3f g at %.2f m/s" % [row[0], w["g"], w["v"], want, sqrt(v2)])
		assert_near(float(w["g"]), want, 0.04, str(row[0]) + ": the most push")
		# A tick is 0.05 s: on the steep part the speed grows about 0.45
		# m/s a tick, so the tick nearest the peak is off by that much.
		assert_near(float(w["v"]), sqrt(v2), 0.6, str(row[0]) + ": the speed there")
		assert_true(float(w["g"]) < 4.5, str(row[0]) + ": under the warning")
	assert_near(bottom_v, sqrt(energy), 0.05, "at the bottom, 0 m up")


## An overbanked turn leans past upright, but riders and record books do not
## count it as an inversion, so the lap does not either. A circuit with two
## of them, launched to 28 m/s and braked to 8 m/s before the station, has
## none. In tiles from the station's back end: the first turn starts at 17
## and comes out at 16 nine rows down heading west; down to flat (16 to 14)
## and 34 straights (13 to -20), up (-21 to -23) into the second turn at
## -24, out at -23 heading east, down to flat (-23 to -21) and 20 brakes
## (-20 to -1) into the station at 0. Loops and corkscrews still count
## (test_track_reference, test_track_types).
func test_an_overbanked_turn_is_no_inversion() -> void:
	var p: Park = _park(96)
	var ids: Array = Fx.times("straight:launch", 8)
	ids.append_array(["slope_0_1", "overbank_r", "slope_m1_0"])
	ids.append_array(Fx.times("straight", 34))
	ids.append_array(["slope_0_1", "overbank_r", "slope_m1_0"])
	ids.append_array(Fx.times("straight:brake", 20))
	var r: Ride = Fx.layout(p, 36, 50, 0, ids, false, true, "test_giant")
	assert_not_null(r, "built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete(), "closed by hand")
	t.launch_speed = 28.0
	Fx.run_test(p, r.id)
	assert_eq(r.test_fail, "", "the test passes")
	var m: RideMeasurements = t.measurements
	assert_not_null(m, "measured")
	if m == null:
		return
	print("    ", Fx.describe(m))
	assert_eq(m.inversions, 0, "two overbanked turns, no inversion")


## The circuit saved with its train halfway round loads to the same save
## text and runs on exactly like the one never saved.
func test_saved_and_loaded_runs_on_the_same() -> void:
	var p: Park = _park()
	var r: Ride = _circuit(p)
	assert_not_null(r, "circuit built")
	if r == null:
		return
	var t: TrackRide = r.track
	# The type's own train (a one car train is under its cars_min, so a load
	# would put that right): the launch speed is any in its range.
	t.launch_speed = 24.82
	t.reset_trains()
	t.start_test()
	for tick: int in 140:
		t.step()
	var copy: TrackRide = TrackRide.new()
	copy.def = t.def
	var parsed: Variant = JSON.parse_string(_text(t.to_dict()))
	assert_true(parsed is Dictionary and copy.from_dict(p, parsed), "the save loads")
	if not (parsed is Dictionary):
		return
	copy.friction = t.friction
	copy.drag = t.drag
	var pieces: PackedStringArray = PackedStringArray()
	for seg: TrackSegment in copy.segments:
		pieces.append(seg.piece)
	for id: String in ["outward_bank_r", "overbank_r", "straight"]:
		assert_true(pieces.has(id), id + " came back")
	assert_eq(copy.launch_push, 15.0, "the push comes back from the type")
	var a: String = _text(t.to_dict())
	var b: String = _text(copy.to_dict())
	assert_true(a == b, "the same save text after a load: " + _first_difference(a, b))
	for tick: int in 300:
		t.step()
		copy.step()
	a = _text(t.to_dict())
	b = _text(copy.to_dict())
	assert_true(a == b, "the same save text 300 ticks on: " + _first_difference(a, b))


func _first_difference(a: String, b: String) -> String:
	for i: int in mini(a.length(), b.length()):
		if a[i] != b[i]:
			return "at %d: ...%s... and ...%s..." % [i, a.substr(maxi(0, i - 80), 160), b.substr(maxi(0, i - 80), 160)]
	return "lengths %d and %d" % [a.length(), b.length()]


## The closing search keeps to heights from 0 to World.MAX_HEIGHT (64 m),
## the ground's ceiling, which is as high as a station may stand. A front
## end left higher finds no route: from 85 m on the flat every first piece
## ends above 64 m, so TrackCloser.walled says "high" and the builder says
## "Come down below 64 m first." An end above 64 m that one piece can bring
## down is not turned away: from 67 m on the flat the long first drop
## (4 m) ends at 63 m.
func test_the_closing_search_stays_below_64_m() -> void:
	var p: Park = _park(96)
	var ids: Array = ["slope_0_1:lift"]
	ids.append_array(Fx.times("slope_1_1:lift", 10))
	ids.append("slope_1_0:lift")
	var r: Ride = Fx.layout(p, 30, 40, 60, ids, false, true, "test_giant")
	assert_not_null(r, "built")
	if r == null:
		return
	assert_eq(World.MAX_HEIGHT, 64)
	assert_eq(int(r.track.end_state(true)["z"]), 85, "60 + 3 + 10 x 2 + 2")
	assert_eq(TrackCloser.walled(p, r), "high", "an end at 85 m")
	assert_true(TrackBuilder.close_circuit(p, r.id).is_empty(), "no route from 85 m")
	var low: Ride = Fx.layout(p, 30, 60, 60, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift"], false, true, "test_giant")
	assert_not_null(low, "built")
	if low == null:
		return
	assert_eq(int(low.track.end_state(true)["z"]), 67, "60 + 3 + 2 + 2")
	assert_eq(TrackCatalog.piece("slope_0_m1_long").rise, -4, "the long first drop")
	assert_ne(TrackCloser.walled(p, low), "high", "one piece brings it down to 63 m")


## A vertical open end has no way home until it is levelled out: no piece a
## search may use starts on vertical track. TrackCloser.walled says
## "vertical" for an end pointing straight down (60 m, over the 5 m edge,
## 55 m) and for one pointing straight up (3 + 12 + 16 = 31 m).
func test_a_vertical_end_is_told_to_level_out() -> void:
	var p: Park = _park(96)
	var down: Ride = Fx.layout(p, 30, 20, 60, ["slope_0_m3"], false, true, "test_giant")
	var up: Ride = Fx.layout(p, 30, 40, 0, ["slope_0_1", "slope_1_2", "slope_2_3"], false, true, "test_giant")
	assert_true(down != null and up != null, "built")
	if down == null or up == null:
		return
	var e: Dictionary = down.track.end_state(true)
	assert_eq([int(e["z"]), int(e["slope"])], [55, -3], "pointing down at 55 m")
	e = up.track.end_state(true)
	assert_eq([int(e["z"]), int(e["slope"])], [31, 3], "pointing up at 31 m")
	assert_eq(TrackCloser.walled(p, down), "vertical", "straight down")
	assert_eq(TrackCloser.walled(p, up), "vertical", "straight up")
	assert_true(TrackBuilder.close_circuit(p, down.id).is_empty(), "no route from straight down")


## Every new piece is in the catalog with an id, a name and a family, and
## costs at least what its length does.
func test_every_new_piece_is_named() -> void:
	for id: String in NEW_PIECES:
		var p: TrackPiece = TrackCatalog.piece(id)
		assert_not_null(p, id)
		if p == null:
			continue
		assert_false(p.name.is_empty(), id + " has a name")
		assert_true(NEW_FAMILIES.has(p.family), id + " in a new family")
		assert_true(p.cost_mult >= 1.2 and p.units >= 12.0, "%s: x%.1f, %.1f units" % [id, p.cost_mult, p.units])
		assert_true(TrackCatalog.ids().has(id), id + " listed")
