# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Pack l, the very thrilling coaster types of RIDES_80 part 2 (T29 on): the
## look tables, every car and track piece inside its budget, and each type's
## definition. test_pack_l_rides.gd runs the ready designs.

const Looks = preload("res://src/models/trains/registry.gd")
const PackL = preload("res://src/models/trains/pack_l.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const CAR_BUDGET: int = 900
const FRONT_BUDGET: int = 1400

## Per type in list order: the type, its ready design ("" while it has
## none), the excitement and intensity it aims at, and the design's top speed
## worked out by hand (see test_pack_l_rides.gd). The aims rise in even steps
## over the twelve slots of T29 to T40, from E 6.5 and I 7.0 to E 9.5 and
## I 8.6: E = 6.5 + 3.0 k / 11 and I = 7.0 + 1.6 k / 11 for slot k, counted
## from 0. The superbike (T31) is the low, fast one without inversions: E 6.6
## and I 6.5. Slots 4, 5, 6 and 8 are pack m's.
## The storm launch design (Squall Line) is composed in a 64 by 64 field with
## a 14 m half loop and no drop above 18.9 m: its aim is what it rates, E 7.37
## and I 8.55, not the ladder value E 8.41, I 8.02, which its room does not
## reach. Its top speed is the launch, held at 28.0 m/s (no drop is faster:
## 8.8 m/s at the half loop, 14 m down, v^2 = 77 + 275 = 352).
## The giga design (Highline Run) is a 64 m lift east of the station, then a
## drop, a banked turn and two crest turns braked to 7 to 9 m/s, so no
## descent floats riders below -1 g: it rates E 7.65 and I 7.15, under the
## ladder values E 8.95 and I 8.31 that a full size field reaches. Its top
## speed 25.52 m/s comes from the last drop of 34 m.
## The super hybrid design (Crooked Pine) is a 41 m lift north of the
## station, a 40 m drop, an overbanked turn and a hill that leans outward,
## then a banked crest turn braked to about 14 m/s into a roll: it rates
## E 7.77 and I 7.59, under the ladder values E 9.23 and I 8.45 that a full
## size field reaches. Its top speed 27.9 m/s is the foot of the first drop.
## The cloud design (Anvil Top) is launched at 48 m/s up a 106 m hat with
## steep sides, turns on the top at about 8 m/s and drops back beside the
## climb. Trims at 29.5 m/s take it to a 34 m hill with a banked turn on its
## crest at about 12 m/s, and a second drop takes it home. It is 97 tiles
## long, for the 128 tile parks that offer the type. It rates E 8.26 and
## I 7.56, under the ladder values E 9.50 and I 8.60. Its top speed is the
## launch, held at 48.0 m/s.
const TYPES: Array = [
	["floorless_coaster", "floorless_coaster_barefoot_comet", 6.50, 7.00, 22.4],
	["blade_coaster", "blade_coaster_needle_thread", 6.77, 7.15, 22.4],
	["superbike_coaster", "superbike_coaster_throttle_twist", 6.60, 6.50, 21.0],
	["pipeline_coaster", "pipeline_coaster_hammock_hill", 7.32, 7.44, 22.2],
	["storm_launch", "storm_launch_squall_line", 7.37, 8.55, 28.0],
	["giga_coaster", "giga_coaster_highline_run", 7.65, 7.15, 25.52],
	["super_hybrid", "super_hybrid_crooked_pine", 7.77, 7.59, 27.9],
	["cloud_coaster", "cloud_coaster_anvil_top", 8.26, 7.56, 48.0],
]
## The coaster types whose looks a pack l piece must not outweigh.
const BASE_TYPES: PackedStringArray = ["looping_coaster", "wooden_coaster", "hybrid_coaster", "launched_coaster", "inverted_coaster",
	"bobsled_coaster", "water_coaster", "mine_train"]
## The pieces every look is weighed on, 8 m over flat ground so the supports
## show.
const SAMPLE: Array = ["slope_0_1", "slope_1_1", "slope_1_0", "straight", "curve_medium_r", "straight", "slope_0_m1", "slope_m1_0", "straight"]


func test_tables_match() -> void:
	for id: String in PackL.TRACKS:
		var train: String = str(PackL.TRACKS[id]["train"])
		assert_true(PackL.TRAINS.has(train), "%s: train look %s is listed" % [id, train])
		assert_eq(str(PackL.TRAINS[train]["track"]), id, "%s and %s point at each other" % [id, train])
		assert_true((Looks.TRACK_LOOKS as Array).has(id), "%s is in the registry" % id)
		assert_true((Looks.TRAIN_LOOKS as Array).has(train), "%s is in the registry" % train)
		assert_eq(Looks.pack_of_track(id), PackL)
		assert_eq(Looks.pack_of_train(train), PackL)
	assert_eq(PackL.TRAINS.size(), PackL.TRACKS.size())


## Each type is a tracked coaster drawn by its own pack l looks, names its
## four paint slots, its reliability falls from 90 toward 80 down the list,
## and every family it lists can be built.
func test_each_type_is_defined_with_its_own_looks() -> void:
	var last: int = 90
	for row: Array in TYPES:
		var d: RideDef = Fx.library().ride(str(row[0]))
		assert_not_null(d, str(row[0]))
		if d == null:
			continue
		assert_eq(d.kind, "tracked", d.id)
		var look: Dictionary = Looks.resolve(d)
		assert_eq(str(look["track"]), str(d.model_params.get("track_look", "")), d.id + " draws its own track")
		assert_eq(str(look["train"]), str(d.model_params.get("train_look", "")), d.id + " draws its own train")
		assert_true(PackL.TRACKS.has(str(look["track"])), d.id + ": the track look is pack l's")
		assert_true(d.reliability <= last and d.reliability >= 80, "%s: reliability %d after %d" % [d.id, d.reliability, last])
		last = d.reliability
		assert_eq(TrackBuilder.unusable_families(d), PackedStringArray(), d.id)
		assert_eq(d.paint_slots.size(), 4, d.id + " names its four paint slots")


## Every car, front, middle and rear, builds inside the budget with no nan
## and the same twice, with one seat per place, above the floor and inside
## the car's width.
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


## No pack l piece, track and supports, outweighs the heaviest existing look
## on the same piece.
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


## Triangles of each piece of SAMPLE in a type's look, track and supports.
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
