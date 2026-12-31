# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Pack k, the eight medium tracked rides: every look is in the registry, every
## track piece and car builds inside its budget with no nan, seats are above
## the car floor, the coaster types resolve to their own looks, and a second
## build gives the same triangles.

const Looks = preload("res://src/models/trains/registry.gd")
const PackK = preload("res://src/models/trains/pack_k.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const TrackFar = preload("res://src/models/trains/track_far.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const TYPES: Array[String] = ["toboggan_trough", "treetop_rail", "steeple_rails", "soapbox_road", "dragon_spine", "sidecar_track", "longboat_rail", "bamboo_channel"]
const SEATS: Array[int] = [2, 2, 4, 2, 2, 2, 4, 6]
const DEFS: Array[String] = ["toboggan_run", "treetop_cycles", "steeple_chase", "soapbox_derby", "dragon_family", "sidecar_coaster", "swing_boats", "bamboo_rapids"]
const CAR_BUDGET: int = 900
const FRONT_BUDGET: int = 1400
## The heaviest existing track look builds about this many triangles for the test layout.
const TRACK_BUDGET: int = 22000
const TIGHT: Array = ["slope_0_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_0", "curve_small_r", "straight"]
const LAYOUT: Array = ["slope_0_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_0", "curve_medium_r", "straight"]


func test_tables_match() -> void:
	for id: String in PackK.TRACKS:
		var train: String = str(PackK.TRACKS[id]["train"])
		assert_true(PackK.TRAINS.has(train), "%s: train look %s is listed" % [id, train])
		assert_eq(str(PackK.TRAINS[train]["track"]), id, "%s and %s point at each other" % [id, train])
		assert_true((Looks.TRACK_LOOKS as Array).has(id), "%s is in the registry" % id)
		assert_true((Looks.TRAIN_LOOKS as Array).has(train), "%s is in the registry" % train)
		assert_eq(Looks.pack_of_track(id), PackK)
		assert_eq(Looks.pack_of_train(train), PackK)
	assert_eq(PackK.TRACKS.size(), TYPES.size())
	for id: String in TYPES:
		assert_true(PackK.TRACKS.has(id), id)


func test_every_car_builds_inside_the_budget() -> void:
	for id: String in TYPES:
		var train: String = str(PackK.TRACKS[id]["train"])
		var per_car: int = SEATS[TYPES.find(id)]
		for once: int in 1:
			var look: Dictionary = Looks.resolve_params({"track_look": id, "train_look": train}, 1 if PackK.TRAINS[train]["hang"] else 0)
			assert_eq(str(look["train"]), train, "%s resolves to itself" % train)
			assert_eq(bool(look["hang"]), bool(PackK.TRAINS[train]["hang"]), "%s hangs as listed" % train)
			var parts: Array[int] = [TrainCars.FRONT]
			if not bool(PackK.TRAINS[train]["all_front"]):
				parts.append_array([TrainCars.MIDDLE, TrainCars.REAR])
			for part: int in parts:
				var r: Dictionary = TrainCars.build(look, part, per_car)
				var tris: int = int(r["triangles"])
				print("    car %s part %d: %d triangles" % [train, part, tris])
				var limit: int = FRONT_BUDGET if part == TrainCars.FRONT else CAR_BUDGET
				assert_true(tris > 40, "%s part %d has a body: %d" % [train, part, tris])
				assert_true(tris <= limit, "%s part %d at %d seats under budget: %d" % [train, part, per_car, tris])
				var again: Dictionary = TrainCars.build(look, part, per_car)
				assert_eq(int(again["triangles"]), tris, "%s part %d builds the same twice" % [train, part])
				var arrays: Array = (r["mesh"] as ArrayMesh).surface_get_arrays(0)
				for v: Vector3 in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
					if is_nan(v.x) or is_nan(v.y) or is_nan(v.z):
						fail("%s part %d has a nan vertex" % [train, part])
						break
		var seats: Array[Transform3D] = TrainCars.seat_list(train, 4)
		assert_false(seats.is_empty(), "%s has seats" % train)
		for s: Transform3D in seats:
			assert_true(s.origin.y > 0.2, "%s seat above the floor" % train)
			assert_true(absf(s.origin.x) < float(PackK.TRAINS[train]["half_width"]), "%s seat inside the car width" % train)


func test_every_track_look_builds_a_segment_and_station() -> void:
	for i: int in DEFS.size():
		var p: Park = Fx.park(64)
		var def_id: String = DEFS[i]
		var r: Ride = Fx.layout(p, 10, 20, 0, TIGHT if def_id == "soapbox_derby" else LAYOUT, false, true, def_id)
		assert_not_null(r, "%s: a layout builds" % def_id)
		if r == null:
			continue
		var look: Dictionary = Looks.resolve(Fx.library().ride(def_id))
		assert_eq(str(look["track"]), TYPES[i], "%s uses its own track look" % def_id)
		var tris: int = 0
		var station: int = 0
		for seg: TrackSegment in r.track.segments:
			var kits: Array = TrackLooks.build_segment(seg, look, p.world)
			var n: int = (kits[0] as MeshKit).tri_count() + (kits[1] as MeshKit).tri_count()
			for k: MeshKit in kits:
				for v: Vector3 in k.verts:
					if is_nan(v.x) or is_nan(v.y) or is_nan(v.z):
						fail("%s has a nan vertex" % def_id)
						break
			if seg.flags & TrackSegment.FLAG_STATION:
				station += n
			else:
				tris += n
		for lvl: int in [1, 2]:
			var far_tris: int = 0
			for seg2: TrackSegment in r.track.segments:
				far_tris += TrackFar.build(seg2, look, p.world, lvl).tri_count()
			assert_true(far_tris > 20, "%s draws a bold track at level %d" % [TYPES[i], lvl])
		assert_true(tris > 150, "%s draws track: %d" % [TYPES[i], tris])
		assert_true(tris < TRACK_BUDGET, "%s track under budget: %d" % [TYPES[i], tris])
		assert_true(station > 200, "%s draws a station: %d" % [TYPES[i], station])
		print("    %s: track %d, station %d" % [TYPES[i], tris, station])


func test_defs_use_their_looks() -> void:
	var seen: Dictionary[String, String] = {}
	for i: int in DEFS.size():
		var def: RideDef = Fx.library().ride(DEFS[i])
		assert_not_null(def, DEFS[i])
		if def == null:
			continue
		assert_eq(def.kind, "tracked")
		assert_eq(def.category, "coaster")
		var look: Dictionary = Looks.resolve(def)
		assert_eq(str(look["track"]), TYPES[i])
		assert_eq(str(look["train"]), str(PackK.TRACKS[TYPES[i]]["train"]))
		assert_eq(bool(look["hang"]), def.track.get("hang", false) == true, "%s hangs as its def says" % DEFS[i])
		assert_false(seen.has(str(look["key"])), "%s looks like %s" % [DEFS[i], seen.get(str(look["key"]), "")])
		seen[str(look["key"])] = DEFS[i]
		assert_eq(def.paint_slots.size(), 4, "%s has four paint slots" % DEFS[i])
