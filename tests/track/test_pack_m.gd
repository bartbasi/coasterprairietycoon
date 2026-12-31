# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Pack m: the twin spike, trapdoor, somersault and backwards coasters (T33,
## T34, T35 and T37 of RIDES_80). Look tables, car and track budgets, each
## type's definition, and each ready design placed and rated.

const Looks = preload("res://src/models/trains/registry.gd")
const PackL = preload("res://src/models/trains/pack_l.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const CAR_BUDGET: int = 900
const FRONT_BUDGET: int = 1400
const AT: Vector2i = Vector2i(22, 24)
const Z: int = 12
const TEST_LIMIT: int = 20000
const MOST_INTENSE: float = 8.6

## Type, ready design, reliability, top speed worked out by hand and the
## slack allowed on it. The hand work, from 2 g h less rolling friction
## (0.12 per m) and drag:
## twin spike: the launch gives 23.0 m/s and the spike climbed on the way
## out gives it back on the way down, so the top speed stays near 23.1.
## trapdoor: a 46 m lift, the tilt piece gives 12 m, 34 m of fall below it
## over about 60 m of track: 2 x 9.81 x 46 = 902 less 24 friction and drag
## and the first 12 m taken at a crawl from the tilt, v = 25.8 to 28.7.
## somersault and backwards: a 32 m lift and 32 m drop over 65 m of track:
## 628 less 16 less drag gives 24.7 m/s, then a bit more from the lift's
## 6 m/s start, so 25.0.
## An empty design means the type has no ready layout yet. The trapdoor's
## first layout was too rough at the foot of its drop (4.5 g); the second
## ends it on the long pull out piece (3.7 g).
const TYPES: Array = [
	["twin_spike", "twin_spike_double_needle", 86, 23.1, 0.8, 7.2, 7.5],
	["trapdoor_coaster", "trapdoor_coaster_trapdoor_tumble", 85, 27.3, 2.0, 7.2, 8.4],
	["somersault_coaster", "somersault_coaster_cartwheel_hop", 84, 25.0, 0.8, 7.2, 8.4],
	["backwards_coaster", "backwards_coaster_moonwalk_loop", 82, 25.0, 0.8, 7.2, 8.4],
]
const BASE_TYPES: PackedStringArray = ["looping_coaster", "wooden_coaster", "hybrid_coaster", "launched_coaster", "inverted_coaster",
	"bobsled_coaster", "water_coaster", "mine_train"]
const SAMPLE: Array = ["slope_0_1", "slope_1_1", "slope_1_0", "straight", "curve_medium_r", "straight", "slope_0_m1", "slope_m1_0", "straight"]

static var _tested: Dictionary = {}


func test_tables_match() -> void:
	for row: Array in TYPES:
		var d: RideDef = Fx.library().ride(str(row[0]))
		assert_not_null(d, str(row[0]))
		if d == null:
			continue
		var track: String = str(d.model_params.get("track_look", ""))
		var train: String = str(d.model_params.get("train_look", ""))
		assert_true(PackL.TRACKS.has(track) and PackL.TRAINS.has(train), d.id + " looks are listed")
		assert_eq(str(PackL.TRACKS[track]["train"]), train, d.id)
		assert_eq(str(PackL.TRAINS[train]["track"]), track, d.id)
		assert_true((Looks.TRACK_LOOKS as Array).has(track) and (Looks.TRAIN_LOOKS as Array).has(train), d.id + " is in the registry")


func test_each_type_is_defined_with_its_own_looks() -> void:
	for row: Array in TYPES:
		var d: RideDef = Fx.library().ride(str(row[0]))
		if d == null:
			continue
		assert_eq(d.kind, "tracked", d.id)
		assert_eq(d.reliability, int(row[2]), d.id + " reliability")
		assert_eq(TrackBuilder.unusable_families(d), PackedStringArray(), d.id)
		assert_eq(d.paint_slots.size(), 4, d.id + " names its four paint slots")


func test_every_car_builds_inside_the_budget() -> void:
	for row: Array in TYPES:
		var d: RideDef = Fx.library().ride(str(row[0]))
		if d == null:
			continue
		var look: Dictionary = Looks.resolve(d)
		var train: String = str(look["train"])
		var per_car: int = int(d.track.get("seats_per_car", 4))
		var seats: Array[Transform3D] = TrainCars.seat_list(train, per_car)
		assert_eq(seats.size(), per_car, "%s: one seat per place" % train)
		for s: Transform3D in seats:
			assert_true(s.origin.y > 0.2, "%s: seat above the floor" % train)
			assert_true(absf(s.origin.x) < float(PackL.TRAINS[train]["half_width"]), "%s: seat inside the car" % train)
		for part: int in [TrainCars.FRONT, TrainCars.MIDDLE, TrainCars.REAR]:
			var built: Dictionary = TrainCars.build(look, part, per_car)
			var tris: int = int(built["triangles"])
			print("    car %s part %d: %d triangles" % [train, part, tris])
			assert_true(tris > 100, "%s part %d has a body: %d" % [train, part, tris])
			assert_true(tris <= (FRONT_BUDGET if part == TrainCars.FRONT else CAR_BUDGET), "%s part %d under budget: %d" % [train, part, tris])
			assert_eq(int(TrainCars.build(look, part, per_car)["triangles"]), tris, "%s part %d builds the same twice" % [train, part])
			var arrays: Array = (built["mesh"] as ArrayMesh).surface_get_arrays(0)
			for v: Vector3 in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				if is_nan(v.x) or is_nan(v.y) or is_nan(v.z):
					fail("%s part %d has a nan vertex" % [train, part])
					break


func test_every_track_piece_stays_under_the_heaviest_existing_look() -> void:
	var heaviest: Dictionary = {}
	for type_id: String in BASE_TYPES:
		var counts: Dictionary = _piece_tris(type_id)
		for piece: String in counts:
			heaviest[piece] = maxi(int(heaviest.get(piece, 0)), int(counts[piece]))
	for row: Array in TYPES:
		var mine: Dictionary = _piece_tris(str(row[0]))
		assert_eq(mine.size(), heaviest.size(), "%s builds every sample piece" % row[0])
		for piece: String in mine:
			print("    %s %s: %d triangles, heaviest existing %d" % [row[0], piece, mine[piece], heaviest.get(piece, 0)])
			assert_true(int(mine[piece]) <= int(heaviest.get(piece, 0)), "%s %s: %d triangles over %d" % [row[0], piece, mine[piece], heaviest.get(piece, 0)])


func test_each_design_rates_in_its_window() -> void:
	for row: Array in TYPES:
		var r: Ride = _shared(str(row[1]))
		if r == null:
			continue
		var m: RideMeasurements = r.track.measurements
		var e: float = r.excitement / 100.0
		var i: float = r.intensity / 100.0
		print("    %s: E %.2f I %.2f N %.2f, %s" % [row[1], e, i, r.nausea / 100.0, Fx.describe(m)])
		assert_true(e >= float(row[5]) and e <= MOST_INTENSE, "%s: E %.2f" % [row[1], e])
		assert_true(i >= 7.0 and i <= MOST_INTENSE, "%s: I %.2f" % [row[1], i])
		assert_true(m.g_vertical_min >= -1.0 and m.g_lateral <= 1.4, "%s: forces %s" % [row[1], Fx.describe(m)])
		assert_true(m.g_vertical_max <= 4.55, "%s: g up %.2f" % [row[1], m.g_vertical_max])


func test_each_design_reaches_its_top_speed() -> void:
	for row: Array in TYPES:
		var r: Ride = _shared(str(row[1]))
		if r == null:
			continue
		var top: float = r.track.measurements.top_speed
		assert_true(absf(top - float(row[3])) <= float(row[4]), "%s: top speed %.2f m/s, by hand %.1f" % [row[1], top, row[3]])


func test_each_design_runs() -> void:
	for row: Array in TYPES:
		if str(row[1]) == "":
			continue
		var r: Ride = _shared(str(row[1]))
		assert_not_null(r, str(row[1]) + " passes its test")


func _shared(id: String) -> Ride:
	if id == "":
		return null
	if not _tested.has(id):
		_tested[id] = _place(id)
	return _tested[id]


func _place(id: String) -> Ride:
	var lib: DefLibrary = Fx.library()
	var d: TrackDesign = lib.designs.get(id)
	assert_not_null(d, id + " loads")
	if d == null:
		return null
	assert_eq(d.problem, "", id)
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, lib.designer())
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 0))
	assert_true(placed.ok, "%s places: %s %s" % [id, placed.error, placed.data])
	if not placed.ok:
		return null
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	assert_true(r.test_fail == "" and r.state != Ride.State.TESTING, id + " passes its test: " + r.test_fail)
	return r if r.test_fail == "" and r.track.measurements != null else null


func _piece_tris(type_id: String) -> Dictionary:
	var out: Dictionary = {}
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 4, 30, 8, 1, 6, type_id)
	assert_true(id != 0, type_id + ": station")
	if id == 0:
		return out
	var r: Ride = Fx.layout_more(p, p.rides.ride(id), SAMPLE)
	assert_not_null(r, type_id + ": sample layout")
	if r == null:
		return out
	var look: Dictionary = Looks.resolve(Fx.library().ride(type_id))
	for seg: TrackSegment in r.track.segments:
		if seg.flags & TrackSegment.FLAG_STATION:
			continue
		var kits: Array = TrackLooks.build_segment(seg, look, p.world)
		var n: int = (kits[0] as MeshKit).tri_count() + (kits[1] as MeshKit).tri_count()
		out[seg.piece] = maxi(int(out.get(seg.piece, 0)), n)
	return out


const TrackFar = preload("res://src/models/trains/track_far.gd")
## The most a bold version may weigh against the full track and supports.
## Middle 0.38 and far 0.27: a bold track is two clear rails and a spine, and
## thinner than that it turns into a grey line. Measured before the last trim,
## the middle was 0.26 to 0.37 (about 2,000 to 2,800 triangles on a 9 piece
## sample), the far 0.19 to 0.26 (1,500 to 1,900).
const MID_RATIO: float = 0.38
const FAR_RATIO: float = 0.27


## The middle and far bold tracks of each look stay under
## MID_RATIO and FAR_RATIO of the full track on the sample pieces.
func test_bold_tracks_stay_light() -> void:
	for row: Array in TYPES:
		var p: Park = Fx.park(64)
		var id: int = Fx.start(p, 4, 30, 8, 1, 6, str(row[0]))
		if id == 0:
			fail(str(row[0]) + ": station")
			continue
		var r: Ride = Fx.layout_more(p, p.rides.ride(id), SAMPLE)
		if r == null:
			fail(str(row[0]) + ": sample layout")
			continue
		var look: Dictionary = Looks.resolve(Fx.library().ride(str(row[0])))
		var full: int = 0
		var mid: int = 0
		var far: int = 0
		for seg: TrackSegment in r.track.segments:
			if seg.flags & TrackSegment.FLAG_STATION:
				continue
			var kits: Array = TrackLooks.build_segment(seg, look, p.world)
			full += (kits[0] as MeshKit).tri_count() + (kits[1] as MeshKit).tri_count()
			mid += TrackFar.build(seg, look, p.world, TrackFar.MID).tri_count()
			far += TrackFar.build(seg, look, p.world, TrackFar.FAR).tri_count()
		print("    %s: full %d, middle %d (%.2f), far %d (%.2f)" % [row[0], full, mid, float(mid) / float(full), far, float(far) / float(full)])
		assert_true(float(mid) <= MID_RATIO * float(full), "%s: middle bold track %d of %d" % [row[0], mid, full])
		assert_true(float(far) <= FAR_RATIO * float(full), "%s: far bold track %d of %d" % [row[0], far, full])
