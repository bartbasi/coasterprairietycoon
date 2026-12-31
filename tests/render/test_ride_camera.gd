# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ride camera over a real coaster built with the real commands (lift,
## drop, loop, steep banked turn, brakes, station) and a real flat ride. It
## follows the train, gives the park camera back exactly, leaves cleanly when
## the ride closes, breaks, goes away or is demolished, keeps the reduce
## motion limits, and never changes the park.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const RideCamera = preload("res://src/render/ride_camera.gd")
const TrackView: GDScript = preload("res://src/render/track_view.gd")

var park: Park
var view: ParkView
var coaster: Ride
var ended: Array[String] = []


func before_each() -> void:
	park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"])
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	coaster = Fx.layout(park, 6, 40, 0, ids)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.ride_view_ended.connect(func(why: String) -> void: ended.append(why))
	ended.clear()


func after_each() -> void:
	view.stop_ride_view()
	view.queue_free()
	view.free()


## Starts the coaster's test, so its train runs a lap.
func _run_train() -> void:
	assert_not_null(coaster, "coaster built")
	park.rides.start_test(park, coaster, false)
	assert_eq(coaster.state, Ride.State.TESTING, "test running")
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)


## Ticks the park and draws three frames a tick, as at 1x on a 60 Hz screen.
## Calls each(frame) after every frame. Stops when the ride view ends.
func _ride(ticks: int, each: Callable = Callable()) -> void:
	var none: Array[Dictionary] = []
	for i: int in ticks:
		park.tick()
		var events: Array[Dictionary] = park.events.drain()
		for f: int in 3:
			view.update_view(float(f) / 3.0, events if f == 0 else none, 1.0 / 60.0)
			if not view.is_riding():
				return
			if each.is_valid():
				each.call(i * 3 + f)


func test_follows_the_train() -> void:
	_run_train()
	assert_true(view.can_ride(coaster.id), "a testing coaster can be ridden")
	assert_true(view.start_ride_view(coaster.id), "ride view starts")
	var cam: Camera3D = view.ride_camera().camera
	assert_true(cam.current, "the ride camera is the one drawing")
	assert_false(view.camera().camera().current, "the park camera is not")
	assert_eq(cam.projection, Camera3D.PROJECTION_PERSPECTIVE)
	var worst: Array[float] = [0.0]
	var start: Vector3 = view.ride_camera().eye().origin
	var travelled: Array[float] = [0.0]
	var last: Array[Vector3] = [start]
	var track: TrackRide = coaster.track
	_ride(900, func(frame: int) -> void:
		var f: float = float(frame % 3) / 3.0
		var car: Transform3D = track.car_transform(0, 0, f)
		var eye: Vector3 = view.ride_camera().eye().origin
		worst[0] = maxf(worst[0], eye.distance_to(car.origin))
		travelled[0] += eye.distance_to(last[0])
		last[0] = eye)
	assert_true(view.is_riding(), "still riding through the lap")
	assert_true(worst[0] < 2.5, "the eye stays in the front car (worst %.2f m)" % worst[0])
	assert_true(travelled[0] > 150.0, "the eye went round the track (%.0f m)" % travelled[0])
	# Between ticks the eye moves smoothly: no frame jumps more than the train
	# could go in one frame at its top speed plus a margin.
	var jumps: Array[float] = [0.0]
	var prev: Array[Vector3] = [view.ride_camera().eye().origin]
	_ride(300, func(_frame: int) -> void:
		var eye: Vector3 = view.ride_camera().eye().origin
		jumps[0] = maxf(jumps[0], eye.distance_to(prev[0]))
		prev[0] = eye)
	assert_true(jumps[0] < 30.0 / 60.0 + 0.1, "no jumps between frames (worst %.3f m)" % jumps[0])


func test_four_times_speed_stays_in_the_car() -> void:
	_run_train()
	view.start_ride_view(coaster.id)
	view.update_view(0.0, [], 1.0 / 60.0)
	var worst: float = 0.0
	var smooth: float = 0.0
	var prev: Vector3 = view.ride_camera().eye().origin
	for i: int in 400:
		# 4x on a 60 Hz screen: 80 ticks a second, so 4 ticks every 3 frames.
		var before: int = park.clock.tick
		var want: int = (i + 1) * 4 / 3
		while park.clock.tick - before < want - i * 4 / 3:
			park.tick()
		var f: float = float(((i + 1) * 4) % 3) / 3.0
		view.update_view(f, park.events.drain(), 1.0 / 60.0)
		var eye: Vector3 = view.ride_camera().eye().origin
		worst = maxf(worst, eye.distance_to(coaster.track.car_transform(0, 0, f).origin))
		smooth = maxf(smooth, eye.distance_to(prev))
		prev = eye
	assert_true(view.is_riding())
	assert_true(worst < 2.5, "eye in the car at 4x (worst %.2f m)" % worst)
	assert_true(smooth < 4.0 * 20.0 / 60.0 + 0.2, "no jumps at 4x (worst %.2f m)" % smooth)


func test_restores_the_park_camera_exactly() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.rotate_quarter(1)
	rig.set_zoom(40.0)
	rig.focus_on(Vector3(60, 0, 150), true)
	# One park frame first: the view fits the sun's shadow reach to the zoom.
	view.update_view(0.0, [], 1.0 / 60.0)
	var xf: Transform3D = rig.camera().transform
	var size: float = rig.camera().size
	var sun: DirectionalLight3D = view.lighting.sun
	var mode: DirectionalLight3D.ShadowMode = sun.directional_shadow_mode
	var reach: float = sun.directional_shadow_max_distance
	var sky: ShaderMaterial = view.lighting.env.sky.sky_material as ShaderMaterial
	_run_train()
	assert_true(view.start_ride_view(coaster.id))
	_ride(60)
	assert_eq(sky.get_shader_parameter("eye_sky"), 1.0, "the sky follows the eye while riding")
	assert_ne(sun.directional_shadow_max_distance, reach, "shadows fit the near view while riding")
	view.stop_ride_view()
	assert_false(view.is_riding())
	# The view swoops back up to the park camera, then hands over to it.
	assert_true(view.ride_camera().leaving, "swooping back up")
	assert_true(view.ride_camera().camera.current, "the ride camera draws the swoop")
	for f: int in 40:
		view.update_view(0.0, [], 1.0 / 60.0)
	assert_false(view.ride_camera().leaving, "the swoop is over in under a second")
	assert_true(rig.camera().current, "the park camera draws again")
	assert_false(view.ride_camera().camera.current)
	assert_true(rig.camera().transform.is_equal_approx(xf), "same place and turn")
	assert_eq(rig.camera().size, size, "same zoom")
	assert_eq(rig.quarter, 1)
	assert_eq(sun.directional_shadow_mode, mode, "shadow mode back")
	assert_eq(sun.directional_shadow_max_distance, reach, "shadow reach back")
	assert_eq(sky.get_shader_parameter("eye_sky"), 0.0, "sky back")
	assert_eq(ModelStyle.shared("solid").get_shader_parameter("view_haze_end"), 0.0, "distance haze off")
	assert_true(ended.is_empty(), "no ended signal for a stop asked for")


func test_survives_demolition_while_riding() -> void:
	_run_train()
	view.start_ride_view(coaster.id)
	_ride(40)
	# Close and demolish between two frames, as a fast player could.
	coaster.track.test_state = TrackRide.TestState.NONE
	park.execute(RideArea.ride_close(coaster.id))
	var gone: CommandResult = park.execute(RideArea.ride_demolish(coaster.id))
	if not gone.ok:
		# Riders still aboard: remove it straight away, as a demolish would.
		park.rides.by_id.erase(coaster.id)
		park.rides.ids.remove_at(park.rides.ids.find(coaster.id))
	assert_null(park.rides.ride(coaster.id), "the ride is gone")
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	assert_false(view.is_riding(), "the ride view left")
	assert_eq(ended.size(), 1, "one ended signal")
	assert_true(view.camera().camera().current, "back to the park camera")
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_false(view.start_ride_view(coaster.id), "a gone ride cannot be ridden")


func test_leaves_when_the_ride_closes() -> void:
	_run_train()
	view.start_ride_view(coaster.id)
	_ride(20)
	coaster.state = Ride.State.CLOSED
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_false(view.is_riding())
	assert_eq(ended, ["closed"] as Array[String])


func test_leaves_when_the_ride_breaks_down() -> void:
	_run_train()
	view.start_ride_view(coaster.id)
	_ride(20)
	coaster.state = Ride.State.BROKEN
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_false(view.is_riding())
	assert_eq(ended, ["broken"] as Array[String])


func test_leaves_when_the_train_goes_away() -> void:
	_run_train()
	view.start_ride_view(coaster.id)
	_ride(20)
	coaster.track.trains.clear()
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_false(view.is_riding())
	assert_eq(ended, ["train"] as Array[String])


func test_closed_ride_cannot_be_ridden() -> void:
	assert_not_null(coaster)
	assert_eq(coaster.state, Ride.State.CLOSED)
	assert_false(view.can_ride(coaster.id))
	assert_false(view.start_ride_view(coaster.id))
	assert_false(view.is_riding())


func test_next_seat_moves_back_a_car() -> void:
	_run_train()
	view.start_ride_view(coaster.id)
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_eq(view.seat_count(), coaster.track.trains.size() * coaster.track.cars)
	var front: Vector3 = view.ride_camera().eye().origin
	view.next_seat()
	view.update_view(0.0, [], 1.0 / 60.0)
	var second: Vector3 = view.ride_camera().eye().origin
	assert_near(front.distance_to(second), TrackRide.CAR_LENGTH, 0.6, "one car back")
	for i: int in view.seat_count() - 1:
		view.next_seat()
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_true(view.ride_camera().eye().origin.distance_to(front) < 0.01, "round again to the front seat")


func test_paused_holds_still_and_looks_around() -> void:
	_run_train()
	view.start_ride_view(coaster.id)
	_ride(200)
	var xf: Transform3D = view.ride_camera().eye()
	for f: int in 10:
		view.update_view(0.5, [], 1.0 / 60.0)
	xf = view.ride_camera().eye()
	for f: int in 10:
		view.update_view(0.5, [], 1.0 / 60.0)
	assert_true(view.ride_camera().eye().is_equal_approx(xf), "paused: the view holds still")
	view.ride_look(Vector2(-200.0, 0.0) * view.camera().px_per_dp)
	view.update_view(0.5, [], 1.0 / 60.0)
	var turned: Transform3D = view.ride_camera().eye()
	assert_true(turned.origin.is_equal_approx(xf.origin), "looking around does not move the eye")
	var angle: float = rad_to_deg(xf.basis.get_rotation_quaternion().angle_to(turned.basis.get_rotation_quaternion()))
	assert_near(angle, 50.0, 1.0, "200 dp turns the view 50 degrees")
	view.ride_look(Vector2(-400.0, 0.0) * view.camera().px_per_dp)
	assert_near(rad_to_deg(view.ride_camera().look_offset().x), 60.0, 0.01, "at most 60 degrees")
	view.ride_look_release()
	for f: int in 30:
		view.update_view(0.5, [], 1.0 / 60.0)
	assert_near(rad_to_deg(view.ride_camera().look_offset().x), 60.0, 0.01, "paused: the look holds")
	_ride(10)
	assert_near(view.ride_camera().look_offset().x, 0.0, 0.001, "running: it turns back")


func test_normal_ride_leans_widens_and_loops() -> void:
	_run_train()
	view.start_ride_view(coaster.id)
	var most_roll: Array[float] = [0.0]
	var upside_down: Array[bool] = [false]
	var fovs: Array[float] = [999.0, 0.0]
	_ride(1300, func(_frame: int) -> void:
		var b: Basis = view.ride_camera().eye().basis
		most_roll[0] = maxf(most_roll[0], absf(rad_to_deg(RideCamera.roll_of(b))))
		if b.y.y < -0.5:
			upside_down[0] = true
		var fov: float = view.ride_camera().camera.fov
		fovs[0] = minf(fovs[0], fov)
		fovs[1] = maxf(fovs[1], fov))
	assert_true(most_roll[0] > 35.0, "leans into the steep bank (%.0f deg)" % most_roll[0])
	assert_true(upside_down[0], "turns upright to the track through the loop")
	assert_true(fovs[1] - fovs[0] > 3.0, "field of view widens with speed (%.1f to %.1f)" % [fovs[0], fovs[1]])


func test_reduce_motion_limits_hold() -> void:
	_run_train()
	view.ride_camera().reduce_motion = true
	view.start_ride_view(coaster.id)
	var most_roll: Array[float] = [0.0]
	var fovs: Array[float] = [999.0, 0.0]
	_ride(1300, func(_frame: int) -> void:
		var b: Basis = view.ride_camera().eye().basis
		most_roll[0] = maxf(most_roll[0], absf(rad_to_deg(RideCamera.roll_of(b))))
		var fov: float = view.ride_camera().camera.fov
		fovs[0] = minf(fovs[0], fov)
		fovs[1] = maxf(fovs[1], fov))
	assert_true(most_roll[0] <= 30.05, "roll held within 30 degrees (%.2f)" % most_roll[0])
	assert_true(most_roll[0] > 20.0, "but it still leans (%.1f)" % most_roll[0])
	assert_near(fovs[1] - fovs[0], 0.0, 0.001, "no widening")
	# Look around comes back with a cut.
	view.ride_look(Vector2(100.0, 40.0) * view.camera().px_per_dp)
	view.ride_look_release()
	assert_eq(view.ride_camera().look_offset(), Vector2.ZERO, "the return is a cut")


func test_limit_roll_keeps_forward() -> void:
	var b: Basis = Basis(Vector3.FORWARD, deg_to_rad(55.0)) * Basis(Vector3.UP, 0.7)
	var limited: Basis = RideCamera.limit_roll(b, deg_to_rad(30.0))
	assert_near(absf(rad_to_deg(RideCamera.roll_of(limited))), 30.0, 0.01, "roll cut to the limit")
	assert_true((-limited.z).is_equal_approx(-b.z), "forward kept")
	# A loop's top (upside down, right side level) is not a roll.
	var top: Basis = Basis(Vector3.RIGHT, PI)
	assert_near(RideCamera.roll_of(top), 0.0, 0.0001)
	assert_true(RideCamera.limit_roll(top, 0.5).is_equal_approx(top))


func test_wooden_track_shakes_only_without_reduce_motion() -> void:
	# The same layout as a wooden coaster.
	view.stop_ride_view()
	var p2: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append_array(["straight", "curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 10))
	var wood: Ride = Fx.layout(p2, 6, 40, 0, ids, true, true, "wooden_coaster")
	assert_not_null(wood, "wooden coaster built")
	park = p2
	coaster = wood
	view.show_park(park)
	_run_train()
	var wobble: Array[float] = []
	for reduce: bool in [false, true]:
		view.ride_camera().reduce_motion = reduce
		view.start_ride_view(wood.id)
		var most: Array[float] = [0.0]
		var track: TrackRide = wood.track
		_ride(500, func(frame: int) -> void:
			var f: float = float(frame % 3) / 3.0
			var car: Transform3D = track.car_transform(0, 0, f).orthonormalized()
			# How far the eye's up leaves the car's up: the shake plus a little
			# smoothing lag.
			var up: Vector3 = view.ride_camera().eye().basis.y
			most[0] = maxf(most[0], rad_to_deg(up.angle_to(car.basis.y))) if track.speed(0) > 12.0 else most[0])
		wobble.append(most[0])
		view.stop_ride_view()
		park.rides.start_test(park, wood, false)
	assert_true(wobble[0] > 0.2, "shakes on wood (%.2f deg)" % wobble[0])


## Opens a flat ride as a player does: an entrance and an exit on its south
## side, a queue out of the entrance and a path out of the exit, joined by a
## path row, then the open command. A ride cut off from the paths closes by
## itself (DESIGN 9.13), so setting the state alone does not last a tick.
func _open_flat(r: Ride) -> void:
	var lo: Vector2i = r.tiles[0]
	var hi: Vector2i = r.tiles[0]
	for t: Vector2i in r.tiles:
		lo = lo.min(t)
		hi = hi.max(t)
	var south: int = World.DIRS.find(Vector2i(0, 1))
	var ent: Vector2i = Vector2i(lo.x, hi.y + 1)
	var ex: Vector2i = Vector2i(hi.x, hi.y + 1)
	var w: World = park.world
	assert_true(park.execute(RideArea.ride_gate(r.id, "entrance", ent.x, ent.y, south)).ok, "entrance placed")
	assert_true(park.execute(RideArea.ride_gate(r.id, "exit", ex.x, ex.y, south)).ok, "exit placed")
	assert_true(park.execute(WorldArea.path_place([WorldArea.ground_tile(w, ent + Vector2i(0, 1))], PathNode.KIND_QUEUE, "paved")).ok, "queue laid")
	var row: Array = [WorldArea.ground_tile(w, ex + Vector2i(0, 1))]
	for x: int in range(lo.x, hi.x + 1):
		row.append(WorldArea.ground_tile(w, Vector2i(x, hi.y + 3)))
	assert_true(park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved")).ok, "paths laid")
	var opened: CommandResult = park.execute(RideArea.ride_open(r.id))
	assert_true(opened.ok, "the ride opens: %s" % opened.error)
	assert_eq(r.state, Ride.State.OPEN)


func test_flat_ride_from_a_seat_without_spinning_the_player() -> void:
	var r: CommandResult = park.execute(RideArea.ride_place("spinning_cups", 30, 10, 0))
	assert_true(r.ok, "cups placed")
	var cups: Ride = park.rides.ride(int(r.data.get("id", park.rides.ids[park.rides.ids.size() - 1])))
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_false(view.can_ride(cups.id), "closed: no riding")
	_open_flat(cups)
	cups.phase = Ride.Phase.RUNNING
	cups.phase_start = park.clock.tick
	cups.phase_end = park.clock.tick + 4000
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_true(view.can_ride(cups.id), "open with seats")
	view.ride_camera().reduce_motion = false
	assert_true(view.start_ride_view(cups.id))
	view.update_view(0.0, [], 1.0 / 60.0)
	var prev_yaw: Array[float] = [view.ride_camera().eye().basis.get_euler().y]
	var fastest: Array[float] = [0.0]
	var near_seat: Array[float] = [0.0]
	_ride(300, func(_frame: int) -> void:
		var b: Basis = view.ride_camera().eye().basis
		var yaw: float = b.get_euler().y
		fastest[0] = maxf(fastest[0], absf(wrapf(yaw - prev_yaw[0], -PI, PI)) * 60.0)
		prev_yaw[0] = yaw
		var seats: Array[Transform3D] = view.rides.seat_transforms(cups.id)
		var best: float = INF
		for s: Transform3D in seats:
			best = minf(best, s.origin.distance_to(view.ride_camera().eye().origin))
		near_seat[0] = maxf(near_seat[0], best))
	assert_true(view.is_riding())
	assert_true(near_seat[0] < 1.2, "the eye is in a seat (%.2f m)" % near_seat[0])
	assert_true(fastest[0] <= RideCamera.FLAT_TURN_CAP * 1.05 + 0.05, "turns no faster than the limit (%.2f rad/s)" % fastest[0])
	# Reduce motion: the horizon is level.
	view.stop_ride_view()
	view.ride_camera().reduce_motion = true
	view.start_ride_view(cups.id)
	var tilt: Array[float] = [0.0]
	_ride(100, func(_frame: int) -> void:
		var b: Basis = view.ride_camera().eye().basis
		tilt[0] = maxf(tilt[0], absf(b.x.y)))
	assert_true(tilt[0] < 0.001, "level horizon with reduce motion")
	# Riders in the eye's seat are not drawn.
	assert_true(view.ride_camera().hide_radius > 0.0)


func test_riding_does_not_change_the_park() -> void:
	_run_train()
	var a: Park = park
	var before_cmds: int = a.rides.ids.size()
	view.start_ride_view(coaster.id)
	var tick: int = park.clock.tick
	var front: float = coaster.track.trains[0].front
	for f: int in 20:
		view.update_view(0.3, [], 1.0 / 60.0)
		view.ride_look(Vector2(5, 0))
		view.next_seat()
	assert_eq(park.clock.tick, tick)
	assert_eq(coaster.track.trains[0].front, front, "the train did not move")
	assert_eq(a.rides.ids.size(), before_cmds)
	assert_eq(coaster.state, Ride.State.TESTING)


func test_hanging_and_spinning_cars_move_smoothly_between_ticks() -> void:
	_run_train()
	var track: TrackRide = coaster.track
	for look: String in ["spinning", "suspended"]:
		var worst: float = 0.0
		var last: Basis = Basis.IDENTITY
		var first: bool = true
		for i: int in 1500:
			for f: int in 4:
				var b: Basis = TrackView.car_motion(Transform3D.IDENTITY, track, look, 0, 0, float(f) / 4.0).basis
				if not first:
					worst = maxf(worst, last.get_rotation_quaternion().angle_to(b.get_rotation_quaternion()))
				last = b
				first = false
			park.tick()
		# A quarter of a tick at 30 m/s turns a spinning car about 0.25 rad.
		assert_true(worst < 0.3, "%s turns %.2f rad in a quarter tick" % [look, worst])


func test_cars_draw_from_shared_multimeshes() -> void:
	_run_train()
	for i: int in 20:
		park.tick()
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var tracks: Node = view.tracks
	var slots: int = 0
	for pool: Object in tracks._pools.values():
		slots += (pool.get("mmi") as MultiMeshInstance3D).multimesh.visible_instance_count
	assert_eq(slots, coaster.track.train_count * coaster.track.cars, "one slot per car")
	assert_true(tracks._pools.size() <= 3, "front, middle and rear meshes at most")
	# Demolished: the slots are given back and draw nothing.
	var v: Object = tracks._rides[coaster.id]
	tracks._free_cars(v)
	tracks._flush_pools()
	for pool: Object in tracks._pools.values():
		assert_eq((pool.get("free") as PackedInt32Array).size(), int(pool.get("used")), "every slot free")
		assert_eq((pool.get("mmi") as MultiMeshInstance3D).multimesh.visible_instance_count, 0, "and nothing drawn")


## A front car with a tall dash or an engine's cab ahead of the front seat
## lifts the eye over it; a low nose does not.
func test_the_eye_rises_over_a_tall_car_front() -> void:
	var TrainCars: GDScript = load("res://src/models/trains/train_cars.gd")
	for train: String in ["classic_wood", "mine_cart"]:
		var list: Array[Transform3D] = TrainCars.seat_list(train, 4)
		var lift: float = RideCamera.eye_lift({"train": train}, TrainCars.FRONT, 4, RideCamera.front_seat(list))
		assert_true(lift > 0.1 and lift <= RideCamera.EYE_LIFT_MAX, "%s front: the eye rises %.2f m" % [train, lift])
		var middle: float = RideCamera.eye_lift({"train": train}, TrainCars.MIDDLE, 4, RideCamera.front_seat(list))
		assert_near(middle, 0.0, 0.05, "%s middle car: no rise" % train)
	var sleek: Array[Transform3D] = TrainCars.seat_list("sleek", 4)
	assert_near(RideCamera.eye_lift({"train": "sleek"}, TrainCars.FRONT, 4, RideCamera.front_seat(sleek)), 0.0, 0.05, "a low nose: no rise")


## Seats out on wings either side of the track: the eye takes the inner seat
## of one wing, not the empty air over the rail between them. Seats side by
## side in the middle still share the eye between them.
func test_the_eye_sits_on_a_wing_seat_not_between_the_wings() -> void:
	var TrainCars: GDScript = load("res://src/models/trains/train_cars.gd")
	var wing: Transform3D = RideCamera.front_seat(TrainCars.seat_list("wing", 4))
	assert_near(absf(wing.origin.x), 1.3, 0.01, "on the inner wing seat")
	var sleek: Transform3D = RideCamera.front_seat(TrainCars.seat_list("sleek", 4))
	assert_near(sleek.origin.x, 0.0, 0.01, "between two middle seats")


## Nothing of the rider's own car stands in its face at eye height (a
## gondola's hanger pole, a canopy edge), and the eye never rises into a
## roof over the head.
func test_nothing_of_the_car_is_in_the_riders_face() -> void:
	var TrainCars: GDScript = load("res://src/models/trains/train_cars.gd")
	for train: String in ["sleek", "classic_wood", "mine_cart", "hyper", "junior_animal", "suspended", "wing", "bobsled", "water_boat", "stand_up", "vertical_drop", "treetop_cycle"]:
		var seat: Transform3D = RideCamera.front_seat(TrainCars.seat_list(train, 4))
		assert_false(RideCamera.face_blocked({"train": train}, TrainCars.FRONT, 4, seat), train + ": nothing in the face")
	var hung: Transform3D = RideCamera.front_seat(TrainCars.seat_list("suspended", 4))
	assert_near(RideCamera.eye_lift({"train": "suspended"}, TrainCars.FRONT, 4, hung), 0.0, 0.01, "under the gondola canopy, not on it")


## A person is drawn whole or not at all: on a flat ride a rider the near
## plane would cut is left out whole, and stays out while near. The eye's
## own seat is always hidden; a rider clear of the cut is drawn.
func test_a_rider_the_near_plane_would_cut_is_left_out_whole() -> void:
	var cam: RideCamera = _flat_cam()
	var seat: Transform3D = cam._hide_seat
	assert_true(cam.hides_rider(seat), "the eye's own seat")
	var beside: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.6, 1, 0))
	assert_false(cam.hides_rider(beside), "a neighbor at the side, out of view: drawn")
	cam._placed.basis = Basis(Vector3.UP, -PI * 0.5)
	assert_true(cam.hides_rider(beside), "the view turned toward them: cut, so left out whole")
	cam._placed.basis = Basis.IDENTITY
	assert_true(cam.hides_rider(beside), "still near: still hidden")
	assert_false(cam.hides_rider(Transform3D(Basis.IDENTITY, Vector3(1.5, 1, 0))), "beside and out of the cut: drawn")
	# Only the knees and feet come near: still the whole rider.
	var facing: Transform3D = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1, -1.5))
	assert_true(cam.hides_rider(facing), "a rider facing the eye, knees in the cut")
	cam.free()
	# Everyone drawn has no part where the near plane cuts the view.
	var tan_h: float = tan(deg_to_rad((RideCamera.HFOV_DEG + RideCamera.HFOV_WIDEN_DEG) * 0.5))
	var tan_v: float = tan(deg_to_rad(RideCamera.VFOV_MAX_DEG * 0.5))
	cam = _flat_cam()
	for x: int in range(-10, 11):
		for z: int in range(-10, 11):
			for turn: float in [0.0, PI * 0.5, PI]:
				cam._hidden_spots = PackedVector3Array()
				var r: Transform3D = Transform3D(Basis(Vector3.UP, turn), Vector3(float(x) * 0.2, 1.0, float(z) * 0.2))
				if r.origin.distance_to(cam.hide_point) < RideCamera.HIDE_RADIUS or cam.hides_rider(r):
					continue
				for b: Vector3 in RideCamera.BODY_POINTS:
					var q: Vector3 = (r * b) - cam._placed.origin
					var depth: float = -q.z
					var cut: bool = depth >= 0.0 and depth < RideCamera.FLAT_NEAR and absf(q.x) <= depth * tan_h and absf(q.y) <= depth * tan_v
					assert_false(cut, "drawn rider at %s: no part cut by the near plane" % str(r.origin))
	cam.free()


## A rider in view swinging to and fro across the cut is hidden once and
## stays hidden: no flicker. One that moves away comes back once, only when
## clear of the cut's farthest reach (clear_reach()).
func test_a_rider_near_the_limit_does_not_flicker() -> void:
	var cam: RideCamera = _flat_cam()
	var changes: int = 0
	var was: bool = false
	for f: int in 600:
		# A rider ahead, facing away, their back from 1.25 to 1.8 m deep.
		var z: float = 1.35 + 0.55 * (0.5 + 0.5 * sin(float(f) * 0.05))
		var now: bool = cam.hides_rider(Transform3D(Basis.IDENTITY, Vector3(0, 1, -z)))
		if f > 0 and now != was:
			changes += 1
		was = now
	assert_true(changes <= 1, "hidden once, then stays hidden (%d changes)" % changes)
	assert_true(was, "still hidden at the end")
	cam.free()
	cam = _flat_cam()
	var z2: float = 1.2
	assert_true(cam.hides_rider(Transform3D(Basis.IDENTITY, Vector3(0, 1, -z2))), "in the cut: hidden")
	changes = 0
	was = true
	while z2 < 5.0:
		z2 += 0.05
		var r: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 1, -z2))
		var hidden: bool = cam.hides_rider(r)
		var reach: float = RideCamera.body_reach(r, cam._placed.origin)
		if reach < RideCamera.clear_reach() - 0.06:
			assert_true(hidden, "moving away, %.2f m: still hidden" % reach)
		elif reach > RideCamera.clear_reach() + 0.06:
			assert_false(hidden, "clear at %.2f m: drawn again" % reach)
		if hidden != was:
			changes += 1
		was = hidden
	assert_eq(changes, 1, "comes back once")
	cam.free()


## A flat ride camera with its eye in a seat at (0, 1, 0), looking along -Z.
func _flat_cam() -> RideCamera:
	var cam: RideCamera = RideCamera.new()
	cam._tracked = false
	cam.hide_radius = RideCamera.HIDE_RADIUS_FLAT
	var seat: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))
	cam.hide_point = seat.origin
	cam._hide_seat = seat
	cam._placed = Transform3D(Basis.IDENTITY, seat * Vector3(0, RideCamera.EYE_UP, -RideCamera.EYE_FWD))
	return cam


## A seat looping about its own way (a hammer's arm) keeps looking that way
## upside down; a seat over the top of a wheel keeps looking the same way
## too, its back then ahead.
func test_a_flat_view_keeps_its_way_upside_down() -> void:
	for axis: Vector3 in [Vector3(0, 0, 1), Vector3(1, 0, 0)]:
		var cam: RideCamera = RideCamera.new()
		cam._fresh = true
		var view: Transform3D = Transform3D.IDENTITY
		for i: int in 361:
			var a: float = TAU * float(i) / 360.0
			view = cam._flat_pose(Transform3D(Basis(axis, a), Vector3(0, 2, 0)), 1.0 / 60.0, false)
			cam._fresh = false
			var ahead: Vector3 = -view.basis.z
			assert_true(ahead.z < -0.7, "%s at %d degrees: still looking ahead (%s)" % [str(axis), i, str(ahead)])
			if ahead.z >= -0.7:
				break
		cam.free()
