# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The flat ride camera never has a surface right at the nose: its near
## plane sits out (FLAT_NEAR), the seat for each choice comes from the picks
## worked out over the whole run (seat_picks.gd), and a seat shut in while
## the ride stands sends the eye out over the ride.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const RideCamera = preload("res://src/render/ride_camera.gd")
const SeatPicks = preload("res://src/render/seat_picks.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	park = Fx.park(96)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.stop_ride_view()
	view.queue_free()
	view.free()


## Places a flat ride, gives it gates and paths, opens it and starts a run.
func _flat(def_id: String, x: int, y: int) -> Ride:
	var r: CommandResult = park.execute(RideArea.ride_place(def_id, x, y, 0))
	assert_true(r.ok, "%s placed: %s" % [def_id, r.error])
	if not r.ok:
		return null
	var ride: Ride = park.rides.ride(int(r.data.get("id", park.rides.ids[park.rides.ids.size() - 1])))
	var lo: Vector2i = ride.tiles[0]
	var hi: Vector2i = ride.tiles[0]
	for t: Vector2i in ride.tiles:
		lo = lo.min(t)
		hi = hi.max(t)
	var south: int = World.DIRS.find(Vector2i(0, 1))
	var w: World = park.world
	park.execute(RideArea.ride_gate(ride.id, "entrance", lo.x, hi.y + 1, south))
	park.execute(RideArea.ride_gate(ride.id, "exit", hi.x, hi.y + 1, south))
	park.execute(WorldArea.path_place([WorldArea.ground_tile(w, Vector2i(lo.x, hi.y + 2))], PathNode.KIND_QUEUE, "paved"))
	var row: Array = [WorldArea.ground_tile(w, Vector2i(hi.x, hi.y + 2))]
	for xx: int in range(lo.x, hi.x + 1):
		row.append(WorldArea.ground_tile(w, Vector2i(xx, hi.y + 3)))
	park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved"))
	var opened: CommandResult = park.execute(RideArea.ride_open(ride.id))
	assert_true(opened.ok, "%s opens: %s" % [def_id, opened.error])
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = park.clock.tick
	ride.phase_end = park.clock.tick + 4000
	view.update_view(0.0, [], 1.0 / 60.0)
	return ride


func _frames(n: int) -> void:
	var none: Array[Dictionary] = []
	for i: int in n:
		park.tick()
		ride_phase_hold()
		var events: Array[Dictionary] = park.events.drain()
		for f: int in 3:
			view.update_view(float(f) / 3.0, events if f == 0 else none, 1.0 / 60.0)


var _hold: Ride = null
var _hold_phase: int = Ride.Phase.RUNNING


## Keeps the held ride in the phase the test wants while the park ticks.
func ride_phase_hold() -> void:
	if _hold != null:
		_hold.phase = _hold_phase as Ride.Phase
		if _hold_phase == Ride.Phase.RUNNING:
			_hold.phase_end = _hold.phase_start + 64 * SimClock.TICKS_PER_SECOND


func test_a_flat_ride_draws_nothing_right_at_the_nose() -> void:
	var cups: Ride = _flat("spinning_cups", 30, 10)
	assert_true(view.start_ride_view(cups.id), "rides the cups")
	assert_near(view.ride_camera().camera.near, RideCamera.FLAT_NEAR, 0.001, "the near plane sits out on a flat ride")
	assert_true(RideCamera.FLAT_NEAR >= 1.0 and RideCamera.FLAT_NEAR <= 1.5, "about a meter and a bit")


func test_the_seat_picks_are_used_and_checked() -> void:
	assert_true(SeatPicks.PICKS.size() >= 60, "picks for every flat ride: %d" % SeatPicks.PICKS.size())
	assert_eq(SeatPicks.pick("no_such_model", 8, 0), -1, "a model not listed: the camera's own check")
	var row: Array = SeatPicks.PICKS["propeller"]
	assert_eq(SeatPicks.pick("propeller", int(row[0]) + 1, 0), -1, "another seat count: the camera's own check")
	assert_eq(SeatPicks.pick("propeller", int(row[0]), 99), -1, "a choice out of range")
	# Every pick is a seat of the model, and no two choices share one.
	for model: String in SeatPicks.PICKS.keys():
		var list: Array = SeatPicks.PICKS[model]
		var seen: Dictionary[int, bool] = {}
		for i: int in range(1, list.size()):
			assert_true(int(list[i]) >= 0 and int(list[i]) < int(list[0]), "%s: seat %d in range" % [model, int(list[i])])
			assert_false(seen.has(int(list[i])), "%s: seat %d picked once" % [model, int(list[i])])
			seen[int(list[i])] = true
	var prop: Ride = _flat("propeller", 30, 30)
	var n: int = view.rides.seat_transforms(prop.id).size()
	assert_eq(n, int(row[0]), "the propeller has the seats the picks were made for")
	var count: int = RideCamera.seat_count(park, view.rides, prop.id)
	for c: int in count:
		assert_true(view.start_ride_view(prop.id, c))
		assert_eq(view.ride_camera()._flat_seat, int(row[c + 1]), "choice %d takes its picked seat" % c)
		view.stop_ride_view()


func test_a_shut_in_seat_looks_out_while_the_ride_stands() -> void:
	var well: Ride = _flat("wishing_well", 30, 50)
	assert_true(view.start_ride_view(well.id, 0))
	var cam: RideCamera = view.ride_camera()
	var seat: int = cam._flat_seat
	assert_true(cam._shut_in, "seat %d of the well faces its wall while the bucket stands" % seat)
	assert_true(SeatPicks.shut_in("wishing_well", view.rides.seat_transforms(well.id).size(), seat))
	var box: AABB = view.rides.ride_box(well.id)
	# Standing between runs: the eye goes out over the ride and looks at it.
	_hold = well
	_hold_phase = Ride.Phase.LOADING
	_frames(60)
	assert_true(view.is_riding(), "still riding")
	assert_true(cam.eye().origin.y > box.end.y, "the eye waits over the ride (%.1f over a top of %.1f)" % [cam.eye().origin.y, box.end.y])
	# A new run starts and the bucket climbs: back in the seat.
	_hold_phase = Ride.Phase.RUNNING
	well.phase_start = park.clock.tick
	_frames(200)
	var s: Transform3D = view.rides.seat_transforms(well.id)[seat]
	assert_true(cam.eye().origin.distance_to(s.origin) < 1.5, "back in the seat on the run (%.2f m)" % cam.eye().origin.distance_to(s.origin))
	# A seat that is not shut in stays in it while the ride stands.
	view.stop_ride_view()
	var cups: Ride = _flat("spinning_cups", 60, 10)
	assert_true(view.start_ride_view(cups.id, 0))
	assert_false(view.ride_camera()._shut_in, "the cups are open to the sky")


## Every flat ride with seats has its picks, made for the
## seat count its model has now. A model change that moves seats fails here:
## run tools/capture/seat_picks/picks.sh for that ride.
func test_every_flat_ride_has_seat_picks_for_its_model() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var style: ModelStyle = ModelStyle.new()
	var checked: int = 0
	var ids: Array[String] = []
	ids.assign(lib.rides.keys())
	ids.sort()
	for id: String in ids:
		var def: RideDef = lib.rides[id]
		if def.kind != "flat" or def.is_boat_hire():
			continue
		var built: ModelResult = ModelRegistry.build(def.model, def.model_params, style)
		assert_not_null(built, "%s: model %s builds" % [id, def.model])
		if built == null:
			continue
		var n: int = built.seats.size()
		if n == 0:
			# Walk through and show rides: no seat, no seat camera.
			continue
		var row: Variant = SeatPicks.PICKS.get(def.model)
		assert_true(row is Array, "%s: no row in seat_picks.gd for model %s" % [id, def.model])
		if not row is Array:
			continue
		var list: Array = row
		assert_eq(int(list[0]), n, "%s: seat_picks.gd was made for %d seats, the model has %d" % [id, int(list[0]), n])
		assert_eq(SeatPicks.pick(def.model, n, 0), int(list[1]) if list.size() > 1 else -1, "%s: the first choice has its seat" % id)
		# A look row, if any, belongs to the same seats and stays a look.
		for table: Dictionary in [SeatPicks.TURNS, SeatPicks.DOWNS]:
			if table.has(def.model):
				var look_row: Array = table[def.model]
				assert_eq(int(look_row[0]), n, "%s: its look row was made for its seats" % id)
				assert_eq(look_row.size(), list.size(), "%s: a look for every choice" % id)
				for k: int in range(1, look_row.size()):
					assert_true(absf(float(look_row[k])) <= 180.0, "%s: a look of %s degrees" % [id, str(look_row[k])])
		checked += 1
	assert_true(checked >= 75, "flat rides checked: %d" % checked)


## A picked look turns the first frame by its degrees from the seat's way.
func test_a_picked_look_turns_the_view() -> void:
	var models: Array = SeatPicks.TURNS.keys()
	if models.is_empty():
		return
	var lib: DefLibrary = DefLoader.new().load_all()
	var def_id: String = ""
	var choice: int = -1
	for model: String in models:
		var row: Array = SeatPicks.TURNS[model]
		for k: int in range(1, row.size()):
			if absf(float(row[k])) >= 30.0 and lib.rides.has(model) and not SeatPicks.SHUT.has(model):
				def_id = model
				choice = k - 1
				break
		if choice >= 0:
			break
	if choice < 0:
		return
	var r: Ride = _flat(def_id, 30, 70)
	assert_true(view.start_ride_view(r.id, choice))
	var cam: RideCamera = view.ride_camera()
	var n: int = view.rides.seat_transforms(r.id).size()
	var want: Vector2 = SeatPicks.look(lib.rides[def_id].model, n, choice)
	assert_near(rad_to_deg(cam._flat_turn), want.x, 0.01, "%s choice %d: turned as picked" % [def_id, choice])
	assert_near(rad_to_deg(cam._flat_down), want.y, 0.01, "and tipped as picked")
	# Standing still, past the swoop into the seat.
	_hold = r
	_hold_phase = Ride.Phase.LOADING
	_frames(90)
	var seat: Transform3D = view.rides.seat_transforms(r.id)[cam._flat_seat]
	var f: Vector3 = -seat.basis.z
	var seat_yaw: float = atan2(-f.x, -f.z)
	var look: Vector3 = -cam.eye().basis.z
	var eye_yaw: float = atan2(-look.x, -look.z)
	var off: float = rad_to_deg(wrapf(eye_yaw - seat_yaw, -PI, PI))
	# The first frame may also take the seat's back way round (+180).
	var d: float = minf(absf(wrapf(off - want.x, -180.0, 180.0)), absf(wrapf(off - want.x - 180.0, -180.0, 180.0)))
	assert_true(d < 20.0, "the view looks %.0f degrees off the seat's way, picked %.0f" % [off, want.x])


## A seat at radius 4 m round a middle at the origin, its way turned by
## spin (radians) from the way round, after t seconds orbiting at orbit
## radians a second.
static func _orbit_seat(t: float, orbit: float, spin: float) -> Transform3D:
	var a: float = orbit * t
	var pos: Vector3 = Vector3(cos(a), 0.0, sin(a)) * 4.0
	var tangent: Vector3 = Vector3(-sin(a), 0.0, cos(a))
	var yaw: float = atan2(-tangent.x, -tangent.z) + spin
	return Transform3D(Basis(Vector3.UP, yaw), pos)


## Runs the flat pose for seconds at 60 frames; returns the largest turn of
## the view in one frame. spin_rate turns the seat on its own axis.
func _spin(rc: RideCamera, seconds: float, orbit: float, spin_rate: float) -> float:
	var worst: float = 0.0
	var prev: float = INF
	rc._fresh = true
	for k: int in roundi(seconds * 60.0):
		var t: float = float(k) / 60.0
		var pose: Transform3D = rc._flat_pose(_orbit_seat(t, orbit, spin_rate * t), 1.0 / 60.0, false)
		rc._fresh = false
		var f: Vector3 = -pose.basis.z
		var yaw: float = atan2(-f.x, -f.z)
		if prev != INF:
			worst = maxf(worst, absf(wrapf(yaw - prev, -PI, PI)))
		prev = yaw
	return worst


static func _yaw_of(b: Basis) -> float:
	var f: Vector3 = -b.z
	return atan2(-f.x, -f.z)


func test_a_spin_under_the_limit_keeps_the_view_on_the_seat() -> void:
	var rc: RideCamera = RideCamera.new()
	rc._flat_mid = Vector3.ZERO
	rc._flat_has_mid = true
	# 1.5 rad/s of turn in all (orbit 1.0 plus 0.5 of its own), under 2.4.
	var worst: float = _spin(rc, 4.0, 1.0, 0.5)
	var s: Transform3D = _orbit_seat(4.0, 1.0, 0.5 * 4.0)
	var off: float = absf(wrapf(rc._flat_yaw - _yaw_of(s.basis), -PI, PI))
	assert_true(off < 0.12, "locked to the seat's way, no drift (%.2f rad off)" % off)
	assert_true(worst <= RideCamera.FLAT_TURN_CAP / 60.0 + 0.0005, "never past the limit in a frame (%.4f)" % worst)
	rc.free()


func test_a_spin_past_the_limit_looks_toward_the_middle() -> void:
	for reduce: bool in [false, true]:
		var rc: RideCamera = RideCamera.new()
		rc.reduce_motion = reduce
		rc._flat_mid = Vector3.ZERO
		rc._flat_has_mid = true
		# The seat turns 5 rad/s on its own while going round slowly.
		var orbit: float = 0.3 if reduce else 0.8
		var worst: float = _spin(rc, 6.0, orbit, 5.0)
		var s: Transform3D = _orbit_seat(6.0, orbit, 5.0 * 6.0)
		var to_mid: Vector3 = -s.origin
		var mid_yaw: float = atan2(-to_mid.x, -to_mid.z)
		var off: float = absf(wrapf(rc._flat_yaw - mid_yaw, -PI, PI))
		var cap: float = RideCamera.FLAT_TURN_CAP_REDUCED if reduce else RideCamera.FLAT_TURN_CAP
		assert_true(off < 0.35, "reduce %s: the middle stays in the picture (%.2f rad off)" % [str(reduce), off])
		assert_true(worst <= cap / 60.0 + 0.0005, "reduce %s: never past the limit in a frame (%.4f)" % [str(reduce), worst])
		rc.free()
