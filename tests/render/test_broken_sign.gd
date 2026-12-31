# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The sign over a broken ride (BrokenSigns): there at every zoom, the
## farthest too, about the same size on the screen, unlit by the night, and
## none over a ride that is only closed.

const BrokenSigns = preload("res://src/render/broken_signs.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 48, "terrain": "flat", "seed": 3}))
	park.finance.cash += 100000000
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	ModelStyle.set_night(0.0)
	if view != null:
		view.queue_free()
		view.free()
		view = null


func _frames(n: int) -> void:
	for i: int in n:
		park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 20.0)


func _flat() -> Ride:
	var r: CommandResult = park.execute(RideArea.ride_place("balloon_rise", 10, 10, 0))
	assert_true(r.ok, r.error)
	return park.rides.ride(int(r.data["id"]))


func _shown() -> int:
	return view.broken_signs.multimesh.visible_instance_count


## The sign's height on the screen now, dp.
func _screen_dp() -> float:
	var rig: CameraRig = view.camera()
	return view.broken_signs.size_m * rig.px_per_meter() / rig.px_per_dp


func test_a_broken_ride_has_a_sign_at_every_zoom_and_a_closed_one_none() -> void:
	var ride: Ride = _flat()
	ride.state = Ride.State.CLOSED
	_frames(3)
	assert_eq(_shown(), 0, "no sign over a ride that is only closed")
	ride.state = Ride.State.BROKEN
	var rig: CameraRig = view.camera()
	for zoom: float in [CameraRig.ZOOM_MIN, CameraRig.ZOOM_START, 34.0, CameraRig.ZOOM_MAX]:
		rig.set_zoom(zoom)
		_frames(2)
		assert_eq(_shown(), 1, "one sign at zoom %s" % zoom)
		var want: float = BrokenSigns.sign_dp(zoom)
		assert_near(_screen_dp(), want, want * 0.1, "about %s dp on the screen at zoom %s" % [want, zoom])
	rig.set_zoom(CameraRig.ZOOM_MIN)
	_frames(2)
	assert_true(_screen_dp() >= BrokenSigns.SIGN_FAR_DP * 0.9, "readable at the farthest zoom: %s dp" % _screen_dp())
	var top: float = view.rides.sign_point(ride.id).y
	assert_true(top > float(ride.base_z), "it stands over the ride")
	ride.state = Ride.State.OPEN
	_frames(2)
	assert_eq(_shown(), 0, "gone once it runs again")


func test_the_sign_is_not_darkened_by_the_night() -> void:
	var mat: ShaderMaterial = view.broken_signs.material_override as ShaderMaterial
	assert_not_null(mat, "a material of its own")
	var names: Array[String] = []
	for u: Dictionary in mat.shader.get_shader_uniform_list():
		names.append(str(u["name"]))
	assert_false(names.has("night"), "it reads no night value: %s" % [names])
	assert_true(mat.shader.code.contains("unshaded"), "it is unshaded, so no light or night changes it")
	assert_false(ModelStyle.shared("solid") == mat, "not the park's material")


func test_a_broken_coaster_has_a_sign_over_its_station() -> void:
	var d: TrackDesign = park.defs.designs.get("junior_coaster_penny_hill")
	var placed: CommandResult = park.execute(DesignArea.design_place(d.to_dict(), 10, 30, park.world.tile_low(Vector2i(10, 30)), 0))
	assert_true(placed.ok, "%s" % placed.error)
	if not placed.ok:
		return
	var ride: Ride = park.rides.ride(int(placed.data["id"]))
	ride.state = Ride.State.BROKEN
	view.camera().set_zoom(CameraRig.ZOOM_MIN)
	_frames(3)
	assert_eq(_shown(), 1, "a sign over the coaster")
	var p: Vector3 = view.tracks.sign_point(ride.id)
	assert_true(p.y > ride.track.segments[0].top, "above its station: %s" % p)
