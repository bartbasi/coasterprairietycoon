# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## How the ride camera feels: the swoop from the park view into the seat and
## back, the fade instead with reduce motion, the head's small sway, hanging
## cars that swing out smoothly, flat ride turns that keep to the limit, and
## hire boats ridden out on the water, not tied up at the dock.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const RideCamera = preload("res://src/render/ride_camera.gd")
const TrackView: GDScript = preload("res://src/render/track_view.gd")

var park: Park
var view: ParkView


func after_each() -> void:
	if view != null:
		view.stop_ride_view(false)
		view.queue_free()
		view.free()
		view = null


## The coaster of test_ride_camera.gd: a lift hill, a loop, a banked turn.
func _coaster() -> Ride:
	park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"])
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	var r: Ride = Fx.layout(park, 6, 40, 0, ids)
	_show()
	park.rides.start_test(park, r, false)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	return r


func _show() -> void:
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func _frames(ticks: int, each: Callable = Callable()) -> void:
	var none: Array[Dictionary] = []
	for i: int in ticks:
		park.tick()
		var events: Array[Dictionary] = park.events.drain()
		for f: int in 3:
			view.update_view(float(f) / 3.0, events if f == 0 else none, 1.0 / 60.0)
			if each.is_valid():
				each.call()


## A camera's place: global in the tree, else its own (tests run outside it).
static func _xf(cam: Camera3D) -> Transform3D:
	return cam.global_transform if cam.is_inside_tree() else cam.transform


static func _angle(a: Basis, b: Basis) -> float:
	var q: Quaternion = (a.orthonormalized().get_rotation_quaternion().inverse() * b.orthonormalized().get_rotation_quaternion()).normalized()
	return rad_to_deg(2.0 * acos(clampf(absf(q.w), 0.0, 1.0)))


func test_the_view_swoops_from_the_park_view_into_the_seat() -> void:
	var r: Ride = _coaster()
	var rig: CameraRig = view.camera()
	rig.set_zoom(40.0)
	rig.focus_on(r.track.frame_at_distance(10.0).origin, true)
	view.update_view(0.0, [], 1.0 / 60.0)
	var park_xf: Transform3D = _xf(rig.camera())
	assert_true(view.start_ride_view(r.id), "rides")
	view.update_view(0.0, [], 1.0 / 60.0)
	var cam: Camera3D = view.ride_camera().camera
	assert_true(cam.current, "the ride camera draws the swoop")
	assert_true(_angle(_xf(cam).basis, park_xf.basis) < 3.0, "it starts looking the way the park camera looks")
	# The park's focus is still in the middle of the picture, at about the
	# same size: the first frame looks like the park view.
	var to_focus: Vector3 = rig.focus - _xf(cam).origin
	assert_true(rad_to_deg(to_focus.angle_to(-_xf(cam).basis.z)) < 2.0, "the focus stays in the middle")
	var shown_h: float = 2.0 * to_focus.length() * tan(deg_to_rad(cam.fov) * 0.5)
	assert_near(shown_h, rig.camera().size, rig.camera().size * 0.12, "about as much of the park in view")
	assert_true(cam.fov < 20.0, "a narrow view far back, like the flat one (%.1f)" % cam.fov)
	assert_false(view.ride_camera().fx.visible, "no hands or wind in the sky")
	_frames(20)
	assert_true(_xf(cam).is_equal_approx(view.ride_camera().eye()), "then it sits in the seat")
	assert_true(view.ride_camera().fx.visible, "with the hands and wind back")


func test_the_view_swoops_back_up_to_the_park_view() -> void:
	var r: Ride = _coaster()
	var rig: CameraRig = view.camera()
	view.update_view(0.0, [], 1.0 / 60.0)
	view.start_ride_view(r.id)
	_frames(40)
	view.stop_ride_view()
	assert_false(view.is_riding(), "not riding from the moment of stop")
	var cam: Camera3D = view.ride_camera().camera
	var last: Transform3D = _xf(cam)
	var n: int = 0
	while view.ride_camera().leaving and n < 120:
		last = _xf(cam)
		view.update_view(0.0, [], 1.0 / 60.0)
		n += 1
	assert_true(n > 10 and n < 60, "the swoop takes a moment (%d frames)" % n)
	assert_true(_angle(last.basis, _xf(rig.camera()).basis) < 6.0, "it ends looking the park camera's way")
	assert_true(rig.camera().current, "the park camera takes over")
	assert_false(cam.current)


func test_riding_again_during_the_swoop_back() -> void:
	var r: Ride = _coaster()
	view.start_ride_view(r.id)
	_frames(30)
	view.stop_ride_view()
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_true(view.start_ride_view(r.id), "rides again at once")
	assert_false(view.ride_camera().leaving)
	assert_true(view.ride_camera().camera.current)
	assert_false(view.camera().camera().current)
	view.stop_ride_view(false)
	assert_true(view.camera().camera().current, "a hard stop gives the park camera back at once")


func test_reduce_motion_fades_up_and_never_swoops() -> void:
	var r: Ride = _coaster()
	view.ride_camera().reduce_motion = true
	view.start_ride_view(r.id)
	view.update_view(0.0, [], 1.0 / 60.0)
	var rc: RideCamera = view.ride_camera()
	assert_true(_xf(rc.camera).is_equal_approx(rc.eye()), "in the seat from the first frame")
	assert_true(rc._fade_layer.visible, "coming up from dark")
	rc._process(1.0)
	assert_false(rc._fade_layer.visible, "and the dark goes")
	view.stop_ride_view()
	assert_false(rc.leaving, "no swoop back")
	assert_true(view.camera().camera().current, "the park camera at once")


func test_the_head_sways_a_little_and_not_with_reduce_motion() -> void:
	var r: Ride = _coaster()
	for reduce: bool in [false, true]:
		view.ride_camera().reduce_motion = reduce
		view.start_ride_view(r.id)
		var rc: RideCamera = view.ride_camera()
		var most: Array[float] = [0.0]
		_frames(900, func() -> void: most[0] = maxf(most[0], rc._sway.length()))
		if reduce:
			assert_eq(most[0], 0.0, "reduce motion: no sway")
		else:
			assert_true(most[0] > 0.01, "the head moves with the forces (%.3f m)" % most[0])
			assert_true(most[0] <= Vector2(RideCamera.SWAY_MAX, RideCamera.SWAY_MAX_UP).length() + 0.001, "a few centimeters at most (%.3f m)" % most[0])
		view.stop_ride_view(false)


func test_hanging_cars_swing_out_smoothly() -> void:
	park = Fx.park(64)
	var ids: Array = Fx.hill(5)
	ids.append_array(["straight", "curve_medium_r", "straight", "curve_small_l", "straight", "curve_medium_r", "curve_medium_r"])
	ids.append_array(Fx.times("straight", 10))
	var r: Ride = Fx.layout(park, 6, 30, 0, ids, true, true, "suspended_coaster")
	assert_not_null(r, "a suspended coaster")
	park.rides.start_test(park, r, false)
	var worst: float = 0.0
	var most: float = 0.0
	var last: Basis = Basis.IDENTITY
	var first: bool = true
	for i: int in 1600:
		park.tick()
		for f: int in 3:
			var fr: float = float(f) / 3.0
			var xf: Transform3D = TrackView.car_frame(r.track.car_transform(0, 0, fr), "suspended")
			var swung: Basis = TrackView.car_motion(xf, r.track, "suspended", 0, 0, fr).basis
			var swing: Basis = xf.basis.inverse() * swung
			most = maxf(most, _angle(swing, Basis.IDENTITY))
			if not first:
				worst = maxf(worst, _angle(swing, last))
			last = swing
			first = false
	assert_true(most > 8.0, "the car swings out in the turns (%.1f deg)" % most)
	assert_true(worst < 3.5, "never more than a little a frame (%.2f deg)" % worst)


func test_flat_ride_view_keeps_to_the_turn_limit() -> void:
	park = Fx.park(64)
	var res: CommandResult = park.execute(RideArea.ride_place("flip_gondola", 20, 20, 0))
	assert_true(res.ok, "placed")
	var r: Ride = park.rides.ride(int(res.data["id"]))
	r.state = Ride.State.OPEN
	_show()
	view.update_view(0.0, [], 1.0 / 60.0)
	r.phase = Ride.Phase.RUNNING
	r.phase_start = park.clock.tick
	r.phase_end = park.clock.tick + 2000
	assert_true(view.start_ride_view(r.id), "rides the gondola")
	var rc: RideCamera = view.ride_camera()
	var worst: Array[float] = [0.0]
	var prev: Array[float] = [INF]
	_frames(600, func() -> void:
		r.phase = Ride.Phase.RUNNING
		var f: Vector3 = -rc.eye().basis.z
		var yaw: float = atan2(-f.x, -f.z)
		if prev[0] != INF:
			worst[0] = maxf(worst[0], absf(wrapf(yaw - prev[0], -PI, PI)))
		prev[0] = yaw)
	assert_true(worst[0] <= RideCamera.FLAT_TURN_CAP / 60.0 + 0.0005, "at most the turn limit a frame (%.4f rad)" % worst[0])


## A dock's gates as a player sets them: the entrance south onto a queue
## and a path, the exit east onto a path. Then open.
func _gates(r: Ride, x: int, y: int) -> void:
	var south: int = World.DIRS.find(Vector2i(0, 1))
	var east: int = World.DIRS.find(Vector2i(1, 0))
	park.execute(RideArea.ride_gate(r.id, "entrance", x, y + 1, south))
	park.execute(RideArea.ride_gate(r.id, "exit", x + 2, y, east))
	park.execute(WorldArea.path_place([[x, y + 2, 2, -1], [x, y + 3, 2, -1]], PathNode.KIND_QUEUE, "paved"))
	park.execute(WorldArea.path_place([[x, y + 4, 2, -1], [x + 1, y + 4, 2, -1], [x + 2, y + 4, 2, -1], [x + 3, y + 4, 2, -1], [x + 3, y + 3, 2, -1], [x + 3, y + 2, 2, -1], [x + 3, y + 1, 2, -1], [x + 3, y, 2, -1]], PathNode.KIND_PATH, "paved"))
	var opened: CommandResult = park.execute(RideArea.ride_open(r.id))
	assert_true(opened.ok, "the dock opens: %s" % opened.error)


## The test's guests stay in the line (nothing else here would bring them).
func _keep_queuing(r: Ride) -> void:
	for gid: int in r.queue:
		var g: Guest = park.guests.guest(gid)
		if g != null:
			g.state = Guest.State.QUEUING
			g.goal_id = r.id


func test_a_boat_ride_along_goes_out_on_the_water() -> void:
	park = Fx.park(96, 2)
	var lake: Rect2i = Rect2i(30, 20, 20, 14)
	for y: int in range(lake.position.y + 1, lake.end.y):
		for x: int in range(lake.position.x + 1, lake.end.x):
			park.world.set_corner(x, y, 0)
	for y: int in range(lake.position.y, lake.end.y):
		for x: int in range(lake.position.x, lake.end.x):
			park.world.set_water(Vector2i(x, y), 2)
	var res: CommandResult = park.execute(RideArea.ride_place("rowing_boats", lake.position.x + 8, lake.end.y, 0))
	assert_true(res.ok, "a dock on the shore: %s" % res.error)
	var r: Ride = park.rides.ride(int(res.data["id"]))
	_gates(r, lake.position.x + 8, lake.end.y)
	r.boats.load_since = park.clock.tick
	for i: int in 12:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.cash = 100000
		g.look = i * 37
		g.state = Guest.State.QUEUING
		g.goal_id = r.id
		g.inside = true
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
		r.queue.append(g.id)
	for i: int in 400:
		_keep_queuing(r)
		park.tick()
	assert_true(r.boats.boats_out() > 0, "boats are out (state %s, queue %d)" % [Ride.State.keys()[r.state], r.queue.size()])
	_show()
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_true(view.start_ride_view(r.id), "rides a boat (state %s, seats %d)" % [Ride.State.keys()[r.state], view.rides.seat_transforms(r.id).size()])
	view.update_view(0.0, [], 1.0 / 60.0)
	var rc: RideCamera = view.ride_camera()
	var boat: int = rc._boat_base
	assert_true(r.boats.state[boat] != BoatHire.Boat.DOCKED, "on a boat that is out, not tied up")
	var start: Vector3 = rc.eye().origin
	var far: Array[float] = [0.0, 0.0]
	# The dock behind the eye: the boat still moves.
	_frames(200, func() -> void:
		_keep_queuing(r)
		var hull: Vector3 = park.rides.boat_transform(park, r, boat, 0.0).origin
		far[1] = maxf(far[1], Vector2(hull.x - rc.eye().origin.x, hull.z - rc.eye().origin.z).length())
		far[0] = maxf(far[0], rc.eye().origin.distance_to(start)))
	assert_true(far[1] < 2.5, "the eye stays in its boat (%.2f m)" % far[1])
	assert_true(far[0] > 3.0, "and goes somewhere (%.1f m)" % far[0])
