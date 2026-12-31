# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The "tilt" and "loop" movements of moving parts (ride_view.gd
## tilt_share(), loop_angle(), model_result.gd): both start and end at
## rest, never jump over a run, and a part on a moving part, its riders and
## the ride camera's seats follow. A broken down ride stands still where it
## is; an idle one rests.

const RideView: GDScript = preload("res://src/render/ride_view.gd")
const ModelCache = preload("res://src/render/model_cache.gd")
const STEP: float = 1.0 / 60.0


static func _turn(a: float, b: float) -> float:
	return absf(wrapf(b - a, -PI, PI))


func test_a_tilt_eases_up_holds_and_comes_back() -> void:
	for phase: float in [0.0, 0.5, 1.0]:
		for rise: float in [0.1, 0.25, 0.4]:
			var last: float = RideView.tilt_share(0.0, rise, phase)
			assert_eq(last, 0.0, "at rest at the start")
			var top: float = 0.0
			var p: float = 0.0
			while p <= 1.0:
				var share: float = RideView.tilt_share(p, rise, phase)
				assert_true(absf(share - last) < 0.02, "no jump (rise %.2f phase %.1f at %.3f)" % [rise, phase, p])
				top = maxf(top, share)
				last = share
				p += 0.001
			assert_near(top, 1.0, 0.001, "reaches its full angle")
			assert_eq(RideView.tilt_share(0.97, rise, phase), 0.0, "back at rest before the run ends")
			assert_eq(RideView.tilt_share(1.0, rise, phase), 0.0, "at rest at the end")


func test_a_loop_swings_up_goes_round_and_comes_to_rest() -> void:
	for turns: float in [1.0, 2.0, -3.0]:
		var run: float = 40.0
		var last: float = RideView.loop_angle(0.0, run, 0.4, turns)
		assert_eq(last, 0.0, "at rest at the start")
		var most: float = 0.0
		var s: float = 0.0
		while s <= run + STEP:
			var a: float = RideView.loop_angle(s, run, 0.4, turns)
			assert_true(_turn(last, a) < 0.2, "no jump (%.0f turns at %.2f s)" % [turns, s])
			most = maxf(most, absf(a))
			last = a
			s += STEP
		assert_true(most > TAU * absf(turns), "goes right round (%.1f rad)" % most)
		assert_near(RideView.loop_angle(run * RideView.LOOP_OVER_AT, run, 0.4, turns), PI * signf(turns), 0.001, "upside down when the swing gets there")
		assert_eq(RideView.loop_angle(run * RideView.LOOP_REST_AT, run, 0.4, turns), 0.0, "rests exactly at 0")
		assert_eq(RideView.loop_angle(run, run, 0.4, turns), 0.0, "and stays there")
		# Just before rest the part is already all but still and upright.
		var before: float = RideView.loop_angle(run * RideView.LOOP_REST_AT - STEP, run, 0.4, turns)
		assert_true(_turn(0.0, before) < 0.01, "calm at the end (%.4f)" % before)


## A model with a tilting arm, a looping gondola on it and a seat in the
## gondola, drawn by a ride view without a park model.
func _model() -> ModelResult:
	var m: ModelResult = ModelResult.new()
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-0.5, 0, -0.5), Vector3(0.5, 1, 0.5), Color.WHITE)
	m.mesh = kit.build()
	m.parts.append({"mesh": m.mesh, "pivot": Transform3D(Basis.IDENTITY, Vector3(0, 4, 0)), "parent": -1, "anim": "tilt", "axis": Vector3.RIGHT, "amount": 0.8, "speed": 0.2})
	m.parts.append({"mesh": m.mesh, "pivot": Transform3D(Basis.IDENTITY, Vector3(0, 3, 0)), "parent": 0, "anim": "loop", "axis": Vector3.RIGHT, "amount": 2.0, "speed": 0.35})
	m.seats.append({"part": 1, "xf": Transform3D(Basis.IDENTITY, Vector3(0, -2, 0))})
	return m


func _view() -> RideView:
	var rv: RideView = RideView.new()
	rv.style = ModelStyle.new()
	rv.models = ModelCache.new(rv.style)
	return rv


func test_parts_riders_and_seats_follow_and_stop_when_broken() -> void:
	var rv: RideView = _view()
	var v: RefCounted = rv._view_of(_model(), "test_model", Vector3(4, 8, 4), "test")
	rv._rides[1] = v
	var ride: Ride = Ride.new()
	ride.state = Ride.State.OPEN
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = 0
	ride.phase_end = 40 * SimClock.TICKS_PER_SECOND
	var seat0: Transform3D = rv.seat_transforms(1)[0]
	var last: Transform3D = seat0
	var moved: float = 0.0
	var worst: float = 0.0
	var tick: int = 0
	var mid_seat: Transform3D = Transform3D.IDENTITY
	while tick <= ride.phase_end:
		for f: int in 3:
			rv._animate(v, ride, tick, float(f) / 3.0, float(tick) / 20.0, STEP)
			var seat: Transform3D = rv.seat_transforms(1)[0]
			moved = maxf(moved, seat.origin.distance_to(seat0.origin))
			worst = maxf(worst, seat.origin.distance_to(last.origin))
			last = seat
		if tick == ride.phase_end / 2:
			mid_seat = last
			# Broken down in the middle: nothing moves for a while.
			ride.state = Ride.State.BROKEN
			for k: int in 30:
				rv._animate(v, ride, tick + k, 0.0, float(tick + k) / 20.0, STEP)
			assert_true(rv.seat_transforms(1)[0].is_equal_approx(mid_seat), "broken down: it stands still where it is")
			ride.state = Ride.State.OPEN
		tick += 1
	assert_true(moved > 4.0, "the seat swings up and round (%.1f m)" % moved)
	assert_true(worst < 0.6, "no jump between frames (%.2f m)" % worst)
	# The run is over: idle, at rest where it started.
	ride.phase = Ride.Phase.LOADING
	rv._animate(v, ride, tick + 5, 0.0, 0.0, STEP)
	assert_true(rv.seat_transforms(1)[0].origin.distance_to(seat0.origin) < 0.001, "at rest when the run ends")
	rv.free()


func test_a_mended_ride_comes_to_rest() -> void:
	var rv: RideView = _view()
	var v: RefCounted = rv._view_of(_model(), "test_model", Vector3(4, 8, 4), "test")
	rv._rides[1] = v
	var ride: Ride = Ride.new()
	ride.state = Ride.State.OPEN
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = 0
	ride.phase_end = 800
	var seat0: Transform3D = rv.seat_transforms(1)[0]
	rv._animate(v, ride, 300, 0.0, 15.0, STEP)
	assert_true(rv.seat_transforms(1)[0].origin.distance_to(seat0.origin) > 0.5, "moved")
	ride.state = Ride.State.BROKEN
	rv._animate(v, ride, 301, 0.0, 15.0, STEP)
	ride.state = Ride.State.OPEN
	ride.phase = Ride.Phase.IDLE
	rv._animate(v, ride, 400, 0.0, 20.0, STEP)
	assert_true(rv.seat_transforms(1)[0].origin.distance_to(seat0.origin) < 0.001, "mended and idle: at rest")
	rv.free()


## A spinning sign with "idle" 0.3, a swinging flag with "idle" 0.5, and a
## spinning arm with "idle" 1 that carries a seat on a child part.
func _idle_model() -> ModelResult:
	var m: ModelResult = ModelResult.new()
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-0.5, 0, -0.5), Vector3(0.5, 1, 0.5), Color.WHITE)
	m.mesh = kit.build()
	m.parts.append({"mesh": m.mesh, "pivot": Transform3D(Basis.IDENTITY, Vector3(0, 6, 0)), "parent": -1, "anim": "spin", "axis": Vector3.UP, "speed": 2.0, "idle": 0.3})
	m.parts.append({"mesh": m.mesh, "pivot": Transform3D(Basis.IDENTITY, Vector3(2, 6, 0)), "parent": -1, "anim": "swing", "axis": Vector3.RIGHT, "amount": 0.6, "speed": 0.5, "idle": 0.5})
	m.parts.append({"mesh": m.mesh, "pivot": Transform3D(Basis.IDENTITY, Vector3(0, 2, 0)), "parent": -1, "anim": "spin", "axis": Vector3.UP, "speed": 1.0, "idle": 1.0})
	m.parts.append({"mesh": m.mesh, "pivot": Transform3D(Basis.IDENTITY, Vector3(3, 0, 0)), "parent": 2, "anim": "", "idle": 1.0})
	m.seats.append({"part": 3, "xf": Transform3D.IDENTITY})
	return m


func test_idle_parts_keep_going_between_runs() -> void:
	assert_true(RideView.idle_shares(_model()).is_empty(), "no key, nothing to work out")
	var shares: PackedFloat32Array = RideView.idle_shares(_idle_model())
	assert_near(shares[0], 0.3, 0.0001, "the sign idles")
	assert_eq(shares[2], 0.0, "the arm carries a seat through its child: never idles")
	assert_eq(shares[3], 0.0, "nor the seat's own part")
	var rv: RideView = _view()
	var v: RefCounted = rv._view_of(_idle_model(), "test_model", Vector3(4, 8, 4), "test")
	rv._rides[1] = v
	var ride: Ride = Ride.new()
	ride.state = Ride.State.OPEN
	ride.phase = Ride.Phase.LOADING
	ride.phase_start = 0
	ride.phase_end = 400
	# Open and loading: the sign turns at its share once eased in.
	for k: int in 200:
		rv._animate(v, ride, 0, 0.0, float(k) * STEP, STEP)
	var a0: float = v.angles[0]
	rv._animate(v, ride, 0, 0.0, 200.0 * STEP, STEP)
	assert_near(wrapf(v.angles[0] - a0, -PI, PI), 2.0 * 0.3 * STEP, 0.0001, "the sign at 0.3 of its speed")
	assert_eq(v.angles[2], 0.0, "the arm with a seat waits still")
	# The run starts with no jump: the share grows from the idle one.
	ride.phase = Ride.Phase.RUNNING
	var last: float = v.angles[0]
	var worst: float = 0.0
	var last_flag: Quaternion = (v.parts[1] as Node3D).transform.basis.get_rotation_quaternion()
	var worst_flag: float = 0.0
	for tick: int in 401:
		for f: int in 3:
			var fraction: float = float(f) / 3.0
			rv._animate(v, ride, tick, fraction, 200.0 * STEP + (float(tick) + fraction) / float(SimClock.TICKS_PER_SECOND), STEP)
			worst = maxf(worst, absf(wrapf(v.angles[0] - last, -PI, PI)))
			last = v.angles[0]
			var q: Quaternion = (v.parts[1] as Node3D).transform.basis.get_rotation_quaternion()
			worst_flag = maxf(worst_flag, q.angle_to(last_flag))
			last_flag = q
	assert_true(worst <= 2.0 * STEP + 0.0001, "the sign never jumps (%.4f)" % worst)
	assert_true(worst_flag < 0.06, "nor the flag (%.4f)" % worst_flag)
	# Closed: it eases to rest, then stands still.
	ride.phase = Ride.Phase.IDLE
	ride.state = Ride.State.CLOSED
	for k: int in 120:
		rv._animate(v, ride, 500, 0.0, (700.0 + float(k)) * STEP, STEP)
	var still: float = v.angles[0]
	rv._animate(v, ride, 500, 0.0, 900.0 * STEP, STEP)
	assert_eq(v.angles[0], still, "closed: still")
	assert_true((v.parts[1] as Node3D).transform.basis.is_equal_approx(Basis.IDENTITY), "the flag at rest")
	# Broken down while open: frozen where it is.
	ride.state = Ride.State.OPEN
	for k: int in 60:
		rv._animate(v, ride, 500, 0.0, (900.0 + float(k)) * STEP, STEP)
	ride.state = Ride.State.BROKEN
	var held: float = v.angles[0]
	for k: int in 30:
		rv._animate(v, ride, 500, 0.0, (960.0 + float(k)) * STEP, STEP)
	assert_eq(v.angles[0], held, "broken down: frozen")
	rv.free()


func test_a_seat_facing_a_wall_counts_as_blocked() -> void:
	var m: ModelResult = ModelResult.new()
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-0.5, 0, -0.5), Vector3(0.5, 0.2, 0.5), Color.WHITE)
	m.mesh = kit.build()
	var arm: MeshKit = MeshKit.new()
	# A wall half a meter ahead of seat 0, at eye height; seat 1 faces away.
	arm.block(Vector3(-0.6, 0.0, -0.7), Vector3(0.6, 1.5, -0.6), Color.WHITE)
	m.parts.append({"mesh": arm.build(), "pivot": Transform3D.IDENTITY, "parent": -1, "anim": "spin", "axis": Vector3.UP, "speed": 1.0})
	m.seats.append({"part": 0, "xf": Transform3D.IDENTITY})
	m.seats.append({"part": 0, "xf": Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)})
	var rv: RideView = _view()
	rv._rides[1] = rv._view_of(m, "test_model", Vector3(4, 8, 4), "test")
	assert_true(rv.seat_view_blocked(1, 0, 0.84, 0.1, 0.9), "the wall is in the eye's way")
	assert_false(rv.seat_view_blocked(1, 1, 0.84, 0.1, 0.9), "the other seat looks out")
	assert_false(rv.seat_view_blocked(2, 0, 0.84, 0.1, 0.9), "no such ride: not blocked")
	rv.free()


## Something of another part, or of the body, in front of the face counts
## too: a pole on the body ahead of a seat on a moving arm.
func test_a_seat_facing_another_part_counts_as_blocked() -> void:
	var m: ModelResult = ModelResult.new()
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-0.5, 0, -0.5), Vector3(0.5, 0.2, 0.5), Color.WHITE)
	# A pole on the body, 0.5 m ahead of seat 0 at eye height.
	kit.block(Vector3(1.9, 0.0, -0.75), Vector3(2.1, 3.0, -0.55), Color.WHITE)
	m.mesh = kit.build()
	var arm: MeshKit = MeshKit.new()
	arm.block(Vector3(-0.2, 0.0, -0.2), Vector3(0.2, 0.3, 0.2), Color.WHITE)
	m.parts.append({"mesh": arm.build(), "pivot": Transform3D(Basis.IDENTITY, Vector3(2, 0, 0)), "parent": -1, "anim": "spin", "axis": Vector3.UP, "speed": 1.0})
	m.seats.append({"part": 0, "xf": Transform3D.IDENTITY})
	m.seats.append({"part": 0, "xf": Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)})
	var rv: RideView = _view()
	rv._rides[1] = rv._view_of(m, "test_model", Vector3(4, 8, 4), "test")
	assert_true(rv.seat_view_blocked(1, 0, 0.84, 0.1, 0.9), "the body's pole is in the eye's way")
	assert_false(rv.seat_view_blocked(1, 1, 0.84, 0.1, 0.9), "the other seat looks out")
	rv.free()


## A row of riders in front: their heads are in the line of sight; the front
## row's is not, and a neighbor the camera hides does not count.
func test_a_head_in_the_row_ahead_is_seen() -> void:
	var m: ModelResult = ModelResult.new()
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-0.5, 0, -2.0), Vector3(0.5, 0.2, 0.5), Color.WHITE)
	m.mesh = kit.build()
	m.seats.append({"part": -1, "xf": Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))})
	m.seats.append({"part": -1, "xf": Transform3D(Basis.IDENTITY, Vector3(0, 0.3, -1.2))})
	var rv: RideView = _view()
	rv._rides[1] = rv._view_of(m, "test_model", Vector3(4, 8, 4), "test")
	assert_true(rv.seat_head_ahead(1, 0, 0.84, 0.1, 1.6, 0.9), "a head in the row ahead")
	assert_false(rv.seat_head_ahead(1, 1, 0.84, 0.1, 1.6, 0.9), "the front row looks out")
	assert_false(rv.seat_head_ahead(1, 0, 0.84, 0.1, 1.6, 1.5), "a hidden neighbor does not count")
	rv.free()


## A seat leaned back on purpose looks level: a bar overhead is not in the
## view, a post straight ahead is.
func test_a_leaned_seat_is_checked_looking_level() -> void:
	var m: ModelResult = ModelResult.new()
	var kit: MeshKit = MeshKit.new()
	kit.block(Vector3(-0.5, -2.2, -0.5), Vector3(0.5, -2.0, 0.5), Color.WHITE)
	# Over seat 0's eye, where its tipped way would run.
	kit.block(Vector3(-0.3, 0.85, 0.3), Vector3(0.3, 1.0, 0.5), Color.WHITE)
	# Level ahead of seat 1's eye.
	kit.block(Vector3(2.7, 0.45, -0.1), Vector3(3.3, 0.65, 0.1), Color.WHITE)
	m.mesh = kit.build()
	var lean: Basis = Basis(Vector3.RIGHT, 1.0)
	m.seats.append({"part": -1, "xf": Transform3D(lean, Vector3.ZERO)})
	m.seats.append({"part": -1, "xf": Transform3D(lean, Vector3(3, 0, 0))})
	var rv: RideView = _view()
	rv._rides[1] = rv._view_of(m, "test_model", Vector3(4, 8, 4), "test")
	assert_near(rv.seat_lean(1, 0).x, 1.0, 0.001, "the seat's own lean")
	assert_false(rv.seat_view_blocked(1, 0, 0.84, 0.1, 0.9), "the bar overhead is out of the level view")
	assert_true(rv.seat_view_blocked(1, 1, 0.84, 0.1, 0.9), "a post level ahead is in it")
	rv.free()
