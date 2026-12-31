# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Train styles (FEATURES F21): the "train_styles" lists of the coaster
## definitions, the command that picks the cars, the saved look (ride and
## track design), and the look the view resolves from it.

const Looks = preload("res://src/models/trains/registry.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

## Types that keep their own cars: the motion or the posture is drawn into
## them, so no list.
const OWN_ONLY: PackedStringArray = ["flying_coaster", "spinning_coaster", "wild_mouse", "floorless_coaster", "blade_coaster",
	"pipeline_coaster", "superbike_coaster", "twin_spike", "trapdoor_coaster", "somersault_coaster", "dragon_family", "steeple_chase",
	"sidecar_coaster", "soapbox_derby", "toboggan_run", "swing_boats", "treetop_cycles", "bamboo_rapids"]


func _styled() -> Array[RideDef]:
	var out: Array[RideDef] = []
	var lib: DefLibrary = Fx.library()
	for id: String in lib.rides:
		var d: RideDef = lib.rides[id]
		if d.kind == "tracked" and not RideArea.train_styles(d).is_empty():
			out.append(d)
	return out


## Every list starts with the usual look, holds only known looks, and holds
## looks that hang exactly when the type hangs, so riders sit the right way.
func test_the_lists_are_sound() -> void:
	var seen: int = 0
	for d: RideDef in _styled():
		seen += 1
		var styles: PackedStringArray = RideArea.train_styles(d)
		assert_eq(styles[0], str(Looks.resolve(d)["train"]), d.id + ": the first is the usual look")
		var hang: bool = d.track.get("hang", false) == true
		for look: String in styles:
			assert_true((Looks.TRAIN_LOOKS as Array).has(look), "%s: %s is a train look" % [d.id, look])
			assert_eq(Looks.HANGING.has(look), hang, "%s: %s hangs like the type" % [d.id, look])
			assert_false(["spinning", "mouse_car", "flying"].has(look), "%s: %s keeps to its own type" % [d.id, look])
	assert_true(seen >= 16, "sixteen types list styles: %d" % seen)
	for id: String in OWN_ONLY:
		var d: RideDef = Fx.library().ride(id)
		if d != null:
			assert_true(RideArea.train_styles(d).is_empty(), id + " keeps its own cars")


## One front and one back seat of every offered look sit right: above the
## floor and inside the car for sit-down looks, under the rail for hanging
## ones, every seat there, and the car builds without nan.
func test_every_offered_look_seats_riders_right() -> void:
	for d: RideDef in _styled():
		var hang: bool = d.track.get("hang", false) == true
		var per_car: int = int(d.track.get("seats_per_car", 4))
		for look: String in RideArea.train_styles(d):
			var seats: Array[Transform3D] = TrainCars.seat_list(look, per_car)
			assert_eq(seats.size(), per_car, "%s on %s: one seat per place" % [d.id, look])
			if seats.is_empty():
				continue
			for s: Transform3D in [seats[0], seats[seats.size() - 1]]:
				assert_true(s.origin.y > 0.1, "%s on %s: the seat is above the floor (%.2f)" % [d.id, look, s.origin.y])
				if look != RideArea.train_styles(d)[0]:
					assert_true(absf(s.origin.x) < 1.2, "%s on %s: the seat is inside the car (%.2f)" % [d.id, look, s.origin.x])
			# As far over the rail as the usual look's seats, so the ride camera sits right.
			var usual: Array[Transform3D] = TrainCars.seat_list(RideArea.train_styles(d)[0], per_car)
			for k: int in [0, seats.size() - 1]:
				assert_true(absf(seats[k].origin.y - usual[k].origin.y) <= 0.6, "%s on %s: seat %d at the usual height (%.2f against %.2f)" % [d.id, look, k, seats[k].origin.y, usual[k].origin.y])
			var chosen: Dictionary = Looks.resolve_ride(d, look)
			assert_eq(str(chosen["train"]), look, "%s: %s resolves" % [d.id, look])
			assert_eq(str(chosen["track"]), str(Looks.resolve(d)["track"]), "%s: the track stays under %s" % [d.id, look])
			assert_eq(bool(chosen["hang"]), hang, "%s on %s: hangs like the type" % [d.id, look])
			for part: int in [TrainCars.FRONT, TrainCars.MIDDLE, TrainCars.REAR]:
				var built: Dictionary = TrainCars.build(chosen, part, per_car)
				assert_true(int(built["triangles"]) > 50, "%s on %s part %d builds" % [d.id, look, part])
				for v: Vector3 in (built["mesh"] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
					if is_nan(v.x) or is_nan(v.y) or is_nan(v.z):
						fail("%s on %s part %d has a nan vertex" % [d.id, look, part])
						break


func test_resolve_ride_falls_back_to_the_usual_look() -> void:
	var d: RideDef = Fx.library().ride("wooden_coaster")
	assert_eq(str(Looks.resolve_ride(d, "")["train"]), "classic_wood")
	assert_eq(str(Looks.resolve_ride(d, "mine_cart")["train"]), "mine_cart")
	assert_eq(str(Looks.resolve_ride(d, "no_such_look")["train"]), "classic_wood")
	assert_eq(str(Looks.resolve_ride(d, "inverted")["train"]), str(Looks.resolve(d)["train"]), "a look that would change the track is not drawn")


func _ride(p: Park, type_id: String) -> Ride:
	var id: int = Fx.start(p, 4, 30, 8, 1, 6, type_id)
	assert_true(id != 0, type_id + ": station")
	return p.rides.ride(id)


func test_a_wooden_coaster_takes_mine_cart_and_refuses_inverted() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _ride(p, "wooden_coaster")
	var cash: int = p.finance.cash
	var version: int = r.paint_version
	var bad: CommandResult = p.execute(RideArea.ride_train_look(r.id, "inverted"))
	assert_false(bad.ok)
	assert_eq(bad.error, "not_style")
	assert_eq(r.train_look, "")
	var ok: CommandResult = p.execute(RideArea.ride_train_look(r.id, "mine_cart"))
	assert_true(ok.ok, ok.error)
	assert_eq(ok.cost, 0)
	assert_eq(p.finance.cash, cash, "free")
	assert_eq(r.train_look, "mine_cart")
	assert_eq(r.paint_version, version + 1, "the view can tell")
	var back: CommandResult = p.execute(ok.inverse[0])
	assert_true(back.ok, back.error)
	assert_eq(r.train_look, "", "undo puts the usual cars back")
	assert_true(p.execute(back.inverse[0]).ok)
	assert_eq(r.train_look, "mine_cart", "and the undo has an inverse")
	assert_eq(p.execute(RideArea.ride_train_look(r.id, "classic_wood")).ok, true, "the usual look is a choice too")
	assert_eq(r.train_look, "", "kept as the usual look")
	assert_eq(p.execute(RideArea.ride_train_look(9999, "sleek")).error, "unknown_id")


func test_a_type_without_a_list_refuses() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _ride(p, "twin_spike")
	var res: CommandResult = p.execute(RideArea.ride_train_look(r.id, "sleek"))
	assert_false(res.ok)
	assert_eq(res.error, "not_style")


func test_the_choice_survives_save_and_load() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _ride(p, "wooden_coaster")
	assert_true(p.execute(RideArea.ride_train_look(r.id, "sleek")).ok)
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), p.defs)
	assert_not_null(q, SaveStore.last_error)
	assert_eq(q.rides.ride(r.id).train_look, "sleek")
	# An old save has no key: the usual cars. A look the list does not hold is dropped.
	var data: Dictionary = JSON.parse_string(text)
	for item: Variant in data["rides"]["rides"]:
		(item as Dictionary).erase("train_look")
	var old: Park = SaveStore.park_from_dict(data, p.defs)
	assert_eq(old.rides.ride(r.id).train_look, "")
	for item: Variant in data["rides"]["rides"]:
		(item as Dictionary)["train_look"] = "inverted"
	var odd: Park = SaveStore.park_from_dict(data, p.defs)
	assert_eq(odd.rides.ride(r.id).train_look, "", "a look the type does not list is dropped")
	for item: Variant in data["rides"]["rides"]:
		(item as Dictionary)["train_look"] = 7
	var worse: Park = SaveStore.park_from_dict(data, p.defs)
	assert_eq(worse.rides.ride(r.id).train_look, "", "a number is dropped")


func test_the_choice_travels_with_a_track_design() -> void:
	var lib: DefLibrary = Fx.library()
	var base: TrackDesign = lib.designs.get("wooden_coaster_oak_bend")
	if base == null:
		for id: String in lib.designs:
			if lib.designs[id].ride == "wooden_coaster":
				base = lib.designs[id]
				break
	assert_not_null(base, "a built-in wooden design")
	var d: Dictionary = base.to_dict()
	d["train_look"] = "mine_cart"
	assert_eq(TrackDesign.from_dict(d, lib).train_look, "mine_cart")
	assert_eq(str(TrackDesign.from_dict(d, lib).to_dict().get("train_look", "")), "mine_cart", "and it is written again")
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, lib.designer())
	var placed: CommandResult = p.execute(DesignArea.design_place(d, 22, 24, 12, 0))
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	if placed.ok:
		assert_eq(p.rides.ride(int(placed.data["id"])).train_look, "mine_cart", "a ride placed from it has the cars")
	d["train_look"] = "inverted"
	assert_eq(TrackDesign.from_dict(d, lib).train_look, "", "dropped on load when the type does not list it")
	d.erase("train_look")
	assert_eq(TrackDesign.from_dict(d, lib).train_look, "")


## The cars are looks only: two parks that differ in nothing else run the
## same ticks and end with the same cash and random numbers.
func test_nothing_in_the_simulation_changes() -> void:
	var a: Park = Fx.park(64)
	var b: Park = Fx.park(64)
	_ride(a, "wooden_coaster")
	var rb: Ride = _ride(b, "wooden_coaster")
	assert_true(b.execute(RideArea.ride_train_look(rb.id, "mine_cart")).ok)
	for i: int in 400:
		a.tick()
		b.tick()
	assert_eq(a.finance.cash, b.finance.cash)
	assert_eq(JSON.stringify(a.rng.to_dict()), JSON.stringify(b.rng.to_dict()))
