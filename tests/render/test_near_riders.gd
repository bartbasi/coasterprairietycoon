# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What the ride camera sees right in front of the eye: the riders of the car
## ahead drawn from a rounder figure with every look of the plain one, and
## that car's seats built fine (TrainCars.build(fine)). The rest of the train
## and the park keep the plain models.

const Looks = preload("res://src/models/trains/registry.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")
const RideCamera = preload("res://src/render/ride_camera.gd")


func _codes(mesh: ArrayMesh) -> Dictionary:
	var out: Dictionary = {}
	for s: int in mesh.get_surface_count():
		var cols: PackedColorArray = mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
		for c: Color in cols:
			out[c.to_html()] = true
	return out


func test_the_near_rider_is_rounder_and_keeps_every_look() -> void:
	var plain: ArrayMesh = CrowdView.make_guest_mesh(false)
	var fine: ArrayMesh = CrowdView.make_guest_mesh(false, false, true, true)
	var plain_tris: int = int(plain.get_faces().size() / 3.0)
	var fine_tris: int = int(fine.get_faces().size() / 3.0)
	assert_true(fine_tris > plain_tris * 2, "rounder: %d triangles against %d" % [fine_tris, plain_tris])
	assert_true(fine_tris < 6000, "still small: %d" % fine_tris)
	# Every part, color slot and show condition (hair styles, hats, the VIP,
	# props) of the plain figure is on the fine one, and nothing new.
	var a: Dictionary = _codes(plain)
	var b: Dictionary = _codes(fine)
	for k: String in a:
		assert_true(b.has(k), "the fine rider has code %s" % k)
	for k: String in b:
		assert_true(a.has(k), "no code the plain rider lacks: %s" % k)


func test_fine_seats_only_where_asked_and_inside_the_budget() -> void:
	var look: Dictionary = Looks.resolve_params({"train_look": "sleek"})
	for part: int in [TrainCars.FRONT, TrainCars.MIDDLE]:
		var plain: int = int(TrainCars.build(look, part, 4)["triangles"])
		var fine: int = int(TrainCars.build(look, part, 4, true)["triangles"])
		assert_true(fine > plain, "part %d: fine seats %d against %d" % [part, fine, plain])
		# About 600 triangles more a seat, for the one car that is drawn so.
		assert_true(fine < plain + 4 * 800, "part %d: inside the budget: %d against %d" % [part, fine, plain])
	# Flying, inverted and bobsled seats and the pack trains' seats have
	# fine ones too, inside the same budget.
	for name: String in ["flying", "inverted", "bobsled", "floorless_car", "toboggan", "somersault_car", "superbike"]:
		var other: Dictionary = Looks.resolve_params({"train_look": name})
		assert_eq(str(other.get("train", "")), name, "the look of " + name)
		var plain2: int = int(TrainCars.build(other, TrainCars.MIDDLE, 4)["triangles"])
		var fine2: int = int(TrainCars.build(other, TrainCars.MIDDLE, 4, true)["triangles"])
		assert_true(fine2 < plain2 + 4 * 800, "%s: inside the budget: %d against %d" % [name, fine2, plain2])
		if name in ["flying", "inverted", "bobsled", "floorless_car", "toboggan"]:
			assert_true(fine2 > plain2, "%s: fine seats %d against %d" % [name, fine2, plain2])
	# A look whose seats it does not know stays as built.
	var spinning: Dictionary = Looks.resolve_params({"train_look": "spinning"})
	assert_eq(int(TrainCars.build(spinning, TrainCars.MIDDLE, 4, true)["triangles"]), int(TrainCars.build(spinning, TrainCars.MIDDLE, 4)["triangles"]))


func test_the_car_in_front_of_the_eye_is_the_fine_one_and_only_while_riding() -> void:
	var park: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	var coaster: Ride = Fx.layout(park, 6, 40, 0, ids)
	assert_not_null(coaster, "coaster built")
	if coaster == null:
		return
	assert_true(coaster.track.cars >= 2, "a train of %d cars" % coaster.track.cars)
	var view: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.ride_camera().reduce_motion = true
	park.rides.start_test(park, coaster, false)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var near: MeshInstance3D = view.tracks.get("_near_car")
	assert_true(near == null or not near.visible, "nothing before riding")
	assert_true(view.start_ride_view(coaster.id), "ride view starts")
	_frames(view, 90)
	near = view.tracks.get("_near_car")
	assert_true(near == null or not near.visible, "the front seat has no car ahead")
	var front_eye: float = view.ride_camera().eye_local().y
	view.next_seat()
	_frames(view, 90)
	assert_eq(view.ride_camera().eye_car(), 1, "the second car")
	# The eye looks over the heads in the car ahead.
	assert_near(view.ride_camera().eye_local().y - front_eye, RideCamera.EYE_BEHIND, 0.01, "the eye sits higher behind a car")
	near = view.tracks.get("_near_car")
	assert_not_null(near, "the near car exists")
	if near != null:
		assert_true(near.visible, "the car ahead is drawn fine")
		# Right in front of the eye, one car ahead (the track view sits at
		# the origin).
		var eye: Transform3D = view.ride_camera().eye()
		var off: Vector3 = near.position - eye.origin
		assert_true(off.length() > 0.5 and off.length() < TrackRide.CAR_LENGTH * 1.6, "one car from the eye: %.2f m" % off.length())
		assert_true(off.dot(-eye.basis.z) > 0.3, "ahead of the eye: %s" % off)
		view.stop_ride_view(false)
		_frames(view, 3)
		assert_false(near.visible, "gone off the ride")
	view.queue_free()
	view.free()


func _frames(view: ParkView, n: int) -> void:
	for i: int in n:
		view.update_view(0.0, [], 1.0 / 60.0)


## Riders marked near go to the small fine MultiMesh with the same material;
## the rest stay in the plain one.
func test_near_riders_take_the_fine_figure_with_the_same_material() -> void:
	var park: Park = Fx.park(32)
	var view: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	var crowd: Node = view.crowd
	var plain_mmi: MultiMeshInstance3D = crowd.get("_riders")
	var near_mmi: MultiMeshInstance3D = crowd.get("_near_riders")
	assert_not_null(near_mmi, "the near riders exist")
	if near_mmi == null:
		view.free()
		return
	var xfs: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(1, 0, 0)), Transform3D(Basis.IDENTITY, Vector3(2, 0, 0)), Transform3D(Basis.IDENTITY, Vector3(3, 0, 0))]
	var looks: PackedInt32Array = PackedInt32Array([CrowdView.RIDER_CODED | 7, CrowdView.RIDER_CODED | CrowdView.RIDER_NEAR | (3 << CrowdView.RIDER_ARMS_SHIFT) | 5, CrowdView.RIDER_CODED | 9])
	crowd.call("set_riders", xfs, looks)
	assert_eq(plain_mmi.multimesh.visible_instance_count, 2, "two plain riders")
	assert_eq(near_mmi.multimesh.visible_instance_count, 1, "one near rider")
	# (A headless run reads no instance data back, so only counts here.)
	assert_true(near_mmi.material_override == plain_mmi.material_override, "the same material")
	assert_eq(near_mmi.multimesh.mesh, CrowdView.near_rider_mesh, "the fine figure")
	# Nobody near: the fine MultiMesh draws nothing.
	crowd.call("set_riders", xfs, PackedInt32Array([7, 8, 9]))
	assert_eq(near_mmi.multimesh.visible_instance_count, 0)
	assert_eq(plain_mmi.multimesh.visible_instance_count, 3)
	view.queue_free()
	view.free()
