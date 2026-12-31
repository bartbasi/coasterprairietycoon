# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The rider's own car from the front seat (RideCockpit): one cockpit per
## family, all of it under the line of about the lower fifth of the picture,
## cheap, sinking when the track ahead would hide behind it, and drawn in
## place of the car's copy only while the eye sits in it.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const RideCockpit = preload("res://src/render/ride_cockpit.gd")
const RideCamera = preload("res://src/render/ride_camera.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")

## The kinds and the family each must get.
const KINDS: Dictionary[String, String] = {
	"looping_coaster": "steel", "wooden_coaster": "wood", "mine_train": "cart",
	"water_coaster": "boat", "inverted_coaster": "hanging",
}


func _eye_of(look: Dictionary) -> Vector3:
	var list: Array[Transform3D] = TrainCars.seat_list(str(look["train"]), 4)
	var seat: Transform3D = RideCamera.front_seat(list)
	# As the ride camera has it: only a cart looks over something (its engine).
	var lift: float = RideCamera.eye_lift(look, TrainCars.FRONT, 4, seat) if RideCockpit.family(look) == "cart" else 0.0
	return seat * Vector3(0.0, RideCamera.EYE_UP + lift, -RideCamera.EYE_FWD)


func test_every_family_has_a_cheap_cockpit_under_the_line() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	for id: String in KINDS:
		var def: RideDef = lib.rides.get(id)
		assert_not_null(def, id)
		if def == null:
			continue
		var look: Dictionary = Looks.resolve_ride(def, "")
		var eye: Vector3 = _eye_of(look)
		var ck: Dictionary = RideCockpit.build(look, TrainCars.FRONT, 4, eye)
		assert_eq(str(ck.get("family", "")), KINDS[id], "%s family" % id)
		assert_true(int(ck.get("tris", 9999)) <= 800, "%s: a cheap cockpit, %s triangles" % [id, ck.get("tris")])
		var dash: ArrayMesh = ck.get("dash")
		assert_not_null(dash, "%s has a cockpit" % id)
		if dash == null:
			continue
		var high: float = 99.0
		for p: Vector3 in MeshKit.verts_of(dash):
			var dz: float = eye.z - p.z
			if dz > 0.3:
				high = minf(high, (eye.y - p.y) / dz)
		assert_true(high >= 0.54, "%s: it stays in about the lower fifth, highest at %.3f below level" % [id, high])
		var car: ArrayMesh = ck.get("car")
		assert_not_null(car, "%s: the rest of the car" % id)
		var cv: PackedVector3Array = MeshKit.verts_of(car)
		var left: int = 0
		for t: int in range(0, cv.size() - 2, 3):
			var ahead: bool = true
			for k: int in 3:
				if cv[t + k].z >= eye.z - RideCockpit.CUT_DZ or cv[t + k].y >= eye.y or cv[t + k].z < -TrainCars.HL - 0.05:
					ahead = false
			if ahead:
				left += 1
		assert_eq(left, 0, "%s: nothing of the old nose is left ahead of the seat" % id)


func test_closed_cabins_and_spinning_cars_have_none() -> void:
	for train: String in ["spinning", "monorail", "chair", "raft"]:
		assert_eq(RideCockpit.family({"train": train, "track": "steel_tube"}), "", train)


func test_the_cockpit_sinks_only_when_the_track_ahead_would_hide() -> void:
	var tops: PackedVector2Array = PackedVector2Array([Vector2(0.76, -0.47), Vector2(1.5, -0.91)])
	var eye: Vector3 = Vector3(0.0, 1.4, -0.5)
	# Level track ahead, at the car's floor: seen over the nose.
	var level: PackedVector3Array = PackedVector3Array([Vector3(0.0, 0.0, -6.0), Vector3(0.0, 0.0, -12.0)])
	assert_eq(RideCockpit.sink(tops, eye, level), 0.0, "level track shows over the nose")
	# Over a crest the track falls away steeply: the nose goes down.
	var drop: PackedVector3Array = PackedVector3Array([Vector3(0.0, -2.5, -4.0), Vector3(0.0, -6.0, -7.0)])
	var s: float = RideCockpit.sink(tops, eye, drop)
	assert_true(s > 0.2, "it sinks for a drop: %.2f m" % s)
	assert_true(s <= RideCockpit.SINK_MAX, "but not without end")


func test_a_short_wide_view_squeezes_the_cockpit_into_its_lower_fifth() -> void:
	assert_near(RideCamera.squash_for(RideCamera.VFOV_MAX_DEG), 1.0, 0.001, "the tallest view keeps it as built")
	# The Fold's cover screen and most phones: the narrowest view there is.
	var s: float = RideCamera.squash_for(RideCamera.VFOV_MIN_DEG)
	assert_true(s > 0.55 and s < 0.75, "squeezed to %.2f" % s)
	# The line that was the lower fifth of the tall view becomes the lower
	# fifth of the short one.
	var pitch: float = deg_to_rad(-RideCamera.EYE_PITCH_DEG)
	var half: float = tan(deg_to_rad(RideCamera.VFOV_MIN_DEG) * 0.5)
	var line: float = RideCockpit.SIGHT_TAN * s
	var share: float = (half - tan(atan(line) - pitch)) / (2.0 * half)
	assert_true(share > 0.15 and share < 0.25, "its top at %.0f%% of the height" % (share * 100.0))


func test_track_under_the_picture_does_not_sink_the_cockpit_out_of_it() -> void:
	var tops: PackedVector2Array = PackedVector2Array([Vector2(0.76, -0.47), Vector2(1.5, -0.91)])
	var eye: Vector3 = Vector3(0.0, 1.4, -0.5)
	var drop: PackedVector3Array = PackedVector3Array([Vector3(0.0, -2.5, -4.0), Vector3(0.0, -6.0, -7.0)])
	# The drop lies under the bottom edge: nothing to clear.
	assert_eq(RideCockpit.sink(tops, eye, drop, 1.0, 0.5), 0.0, "track out of the picture is left")
	# Seen, but some of the car stays above the keep line.
	var free: float = RideCockpit.sink(tops, eye, drop, 0.65)
	var kept: float = RideCockpit.sink(tops, eye, drop, 0.65, INF, 0.5)
	assert_true(kept < free, "the keep line holds it up: %.2f against %.2f" % [kept, free])
	var highest: float = INF
	for top: Vector2 in tops:
		highest = minf(highest, (kept - top.y) * 0.65 / top.x)
	assert_true(highest <= 0.5 + 0.001, "an edge stays at the line: %.3f" % highest)


func test_the_eye_car_is_drawn_from_the_cockpit_only_while_riding() -> void:
	var park: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	var coaster: Ride = Fx.layout(park, 6, 40, 0, ids)
	assert_not_null(coaster, "coaster built")
	var view: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	park.rides.start_test(park, coaster, false)
	view.ride_camera().reduce_motion = true
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	assert_true(view.start_ride_view(coaster.id), "ride view starts")
	for i: int in 40:
		park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	assert_false(view.ride_camera().cockpit.is_empty(), "a cockpit for the seat")
	assert_true(view.tracks.eye_car_shown(), "the rider's car is drawn from it")
	# At night its cone lies on the track ahead, without the lamps' halos.
	view.set_night(1.0)
	for i: int in 4:
		park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	var cones: int = 0
	var halos: int = 0
	# This frame's glows as TrackView gathered them (a headless MultiMesh
	# reads back empty).
	var xfs: Array = view.tracks.get("_lamp_xfs")
	var cols: PackedColorArray = view.tracks.get("_lamp_cols")
	assert_true(xfs.size() > 0, "train lamps by night")
	for k: int in xfs.size():
		if ((xfs[k] as Transform3D).origin).distance_to(view.ride_camera().eye().origin) > 9.0:
			continue
		if cols[k].a > 0.5:
			cones += 1
		else:
			halos += 1
	assert_eq(cones, 1, "one cone ahead of the rider")
	assert_eq(halos, 0, "no halo in the rider's face")
	view.stop_ride_view(false)
	view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	assert_false(view.tracks.eye_car_shown(), "and its copy is back once off the ride")
	view.queue_free()
	view.free()
