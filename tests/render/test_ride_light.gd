# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A ride's own light by night (RideView._ride_light, the shader's
## ride_light): an open ride's meshes carry its warm light with its foot and
## height, a closed one carries none, and the change eases over frames.

const RideView = preload("res://src/render/ride_view.gd")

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


func _light_of(id: int) -> Vector4:
	var v: RefCounted = view.rides._rides.get(id)
	if v == null:
		return Vector4(-1, -1, -1, -1)
	var got: Variant = (v.get("base_mi") as MeshInstance3D).get_instance_shader_parameter("ride_light")
	return got if got is Vector4 else Vector4.ZERO


func _frames(n: int) -> void:
	for i: int in n:
		park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 20.0)


func test_an_open_ride_is_lit_over_its_height_and_a_closed_one_is_not() -> void:
	var r: CommandResult = park.execute(RideArea.ride_place("balloon_rise", 10, 10, 0))
	assert_true(r.ok, r.error)
	var ride: Ride = park.rides.ride(int(r.data["id"]))
	_frames(2)
	var shut: Vector4 = _light_of(ride.id)
	assert_eq(shut.x, 0.0, "a closed ride has no light of its own")
	assert_near(shut.w - floorf(shut.w), 0.75, 0.001, "and its bulbs are out: %s" % shut)
	ride.state = Ride.State.OPEN
	_frames(40)
	var lit: Vector4 = _light_of(ride.id)
	assert_true(lit.x > 0.3, "an open ride throws its warm light: %s" % lit)
	assert_near(lit.w - floorf(lit.w), 0.0, 0.001, "its bulbs are on")
	assert_true(lit.x > lit.z, "warm")
	var foot: float = floorf(lit.w / 256.0)
	var tall: float = lit.w - foot * 256.0
	assert_near(foot, float(ride.base_z), 1.0, "the foot is the ride's ground")
	assert_true(tall >= float(ride.def.clearance), "it reaches the top: %s m" % tall)
	var parts: Array = view.rides._rides[ride.id].get("part_mis")
	assert_true(parts.size() > 0, "the balloons are parts")
	for mi: MeshInstance3D in parts:
		assert_eq(mi.get_instance_shader_parameter("ride_light"), lit, "every moving part carries it")
	ride.state = Ride.State.CLOSED
	_frames(1)
	var easing: Vector4 = _light_of(ride.id)
	assert_true(easing.x > 0.0 and easing.x < lit.x, "it eases out: %s" % easing)
	_frames(40)
	var gone: Vector4 = _light_of(ride.id)
	assert_eq(gone.x, 0.0, "and is gone once closed")
	assert_near(gone.w - floorf(gone.w), 0.75, 0.001, "its bulbs out")


func test_a_closed_flat_ride_takes_its_lights_out_of_the_map_in_steps() -> void:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(placed.ok, placed.error)
	var ride: Ride = park.rides.ride(int(placed.data["id"]))
	# The game stays paused: a ride with no entrance would be closed by
	# the park on its next tick.
	ride.state = Ride.State.OPEN
	# Its model is made on a worker thread; its lamps come with it, and are
	# gathered once the opening has made every view.
	for i: int in 300:
		_paused_frames(1)
		if view.rides.lamp_ride.count(ride.id) > 0 and int(view._track_shown.get(ride.id, 0)) > 0:
			break
		OS.delay_msec(5)
	_paused_frames(2)
	var full: int = int(view._track_shown.get(ride.id, 0))
	assert_true(full > 0, "an open ride's lamps are in the light map: %d" % full)
	assert_eq(full, view.rides.lamp_ride.count(ride.id), "all of them")
	var whole_builds: int = view.lighting.light_builds.x
	ride.state = Ride.State.BROKEN
	var last: int = full
	for i: int in 20:
		_paused_frames(1)
		var now: int = int(view._track_shown.get(ride.id, 0))
		assert_true(last - now <= ParkView.TRACK_LIGHTS_A_STEP, "a few at a time: %d to %d" % [last, now])
		last = now
	assert_eq(last, 0, "broken, all its lamps are out")
	assert_eq(view.lighting.light_builds.x, whole_builds, "the light map is never made again whole")
	ride.state = Ride.State.OPEN
	_paused_frames(20)
	assert_eq(int(view._track_shown.get(ride.id, 0)), full, "open again, they come back")


## A small ready-made coaster, placed and shown with its trains.
func _coaster() -> Ride:
	var d: TrackDesign = park.defs.designs.get("junior_coaster_penny_hill")
	assert_not_null(d, "the design is there")
	var placed: CommandResult = park.execute(DesignArea.design_place(d.to_dict(), 10, 30, park.world.tile_low(Vector2i(10, 30)), 0))
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	return park.rides.ride(int(placed.data["id"]))


## Every drawn thing under n with its ride_light: [lit, unlit].
func _lit_count(n: Node) -> Vector2i:
	var out: Vector2i = Vector2i.ZERO
	if n is GeometryInstance3D:
		var got: Variant = (n as GeometryInstance3D).get_instance_shader_parameter("ride_light")
		if got is Vector4 and (got as Vector4).x > 0.0:
			out.x += 1
		else:
			out.y += 1
	for c: Node in n.get_children():
		out += _lit_count(c)
	return out


func test_a_running_coaster_lights_its_track_and_cars_and_a_closed_one_does_not() -> void:
	var ride: Ride = _coaster()
	if ride == null:
		return
	_frames(3)
	view.tracks.finish_now()
	var node: Node3D = view.tracks._rides[ride.id].node
	assert_eq(_lit_count(node).x, 0, "a closed coaster's track has no light of its own")
	assert_true(park.execute(RideArea.ride_test(ride.id, false)).ok, "the test run starts")
	_frames(40)
	assert_eq(ride.state, Ride.State.TESTING, "still testing")
	view.tracks.finish_now()
	_frames(1)
	var got: Vector2i = _lit_count(node)
	assert_true(got.x > 0, "a running coaster lights its track")
	assert_eq(got.y, 0, "all of it: %s" % got)
	assert_near(float(view.tracks._rides[ride.id].get("light_now")), 1.0, 0.001, "the light its cars take")
	var any_car: bool = view.tracks._pools.is_empty()
	for pool: RefCounted in view.tracks._pools.values():
		var mmi: MultiMeshInstance3D = pool.get("mmi")
		var rl: Variant = mmi.get_instance_shader_parameter("ride_light")
		assert_true(rl is Vector4 and (rl as Vector4).w < 0.0, "a car copy takes each car's light from its own data")
		var lights: PackedFloat32Array = pool.get("lights")
		for l: float in lights:
			any_car = any_car or l > 0.9
	assert_true(any_car, "the running coaster's cars carry their light (pools: %d)" % view.tracks._pools.size())
	ride.state = Ride.State.CLOSED
	_frames(40)
	assert_eq(_lit_count(node).x, 0, "dark again once closed")
	for pool: RefCounted in view.tracks._pools.values():
		for l: float in (pool.get("lights") as PackedFloat32Array):
			assert_eq(l, 0.0, "and its cars too")


## The ride_light on the first drawn mesh of a coaster's track.
func _track_value(id: int) -> Vector4:
	var node: Node3D = view.tracks._rides[id].node
	for c: Node in node.get_children():
		if c is MeshInstance3D:
			var got: Variant = (c as MeshInstance3D).get_instance_shader_parameter("ride_light")
			return got if got is Vector4 else Vector4.ZERO
	return Vector4.ZERO


func test_a_closed_coaster_puts_its_bulbs_out_and_its_lights_leave_the_map_in_steps() -> void:
	var ride: Ride = _coaster()
	if ride == null:
		return
	assert_true(park.execute(RideArea.ride_test(ride.id, false)).ok, "the test run starts")
	_frames(40)
	view.tracks.finish_now()
	_frames(1)
	var lit: Vector4 = _track_value(ride.id)
	assert_near(lit.w - floorf(lit.w), 0.0, 0.001, "under test its bulbs are on: %s" % lit)
	var full: int = int(view._track_shown.get(ride.id, 0))
	assert_true(full > ParkView.TRACK_LIGHTS_A_STEP, "its track lights are in the light map: %d" % full)
	var whole_builds: int = view.lighting.light_builds.x
	ride.state = Ride.State.CLOSED
	var last: int = full
	var steps: int = 0
	for i: int in 30:
		_frames(1)
		var now: int = int(view._track_shown.get(ride.id, 0))
		assert_true(last - now <= ParkView.TRACK_LIGHTS_A_STEP, "a few at a time: %d to %d" % [last, now])
		if now != last:
			steps += 1
		last = now
	assert_eq(last, 0, "all out in the end")
	assert_true(steps >= 2, "over more than one frame: %d" % steps)
	assert_eq(view.lighting.light_builds.x, whole_builds, "the light map is never made again whole")
	_frames(40)
	var dark: Vector4 = _track_value(ride.id)
	assert_near(dark.w - floorf(dark.w), 0.75, 0.01, "closed, its bulbs are out: %s" % dark)
	assert_eq(dark.x, 0.0, "and it throws no light")
	ride.state = Ride.State.OPEN
	_frames(30)
	assert_eq(int(view._track_shown.get(ride.id, 0)), full, "open again, its lights come back")


func test_a_train_carries_head_lamps_in_front_and_tail_lamps_behind_by_night() -> void:
	var ride: Ride = _coaster()
	if ride == null:
		return
	assert_true(park.execute(RideArea.ride_test(ride.id, false)).ok, "the test run starts")
	_frames(30)
	var cars: Array = view.tracks._rides[ride.id].get("cars")
	assert_true(cars.size() >= 2, "a train of cars: %d" % cars.size())
	var first: RefCounted = cars[0][0]
	var last: RefCounted = cars[cars.size() - 1][0]
	assert_eq((first.get("roles") as PackedFloat32Array)[int(cars[0][1])], 1.0, "the first car shows its head lamps")
	assert_eq((last.get("roles") as PackedFloat32Array)[int(cars[cars.size() - 1][1])], 2.0, "the last its tail lamps")
	var lamps: Dictionary = first.get("lamps")
	assert_eq((lamps.get("head", PackedVector3Array()) as PackedVector3Array).size(), 2, "two head lamps")
	assert_eq((lamps.get("tail", PackedVector3Array()) as PackedVector3Array).size(), 2, "two tail lamps")
	var head: Vector3 = (lamps["head"] as PackedVector3Array)[0]
	assert_true(head.z < 0.0, "at the front (-z): %s" % head)
	var mmi: MultiMeshInstance3D = view.tracks.get("_lamps")
	assert_true(mmi == null or mmi.multimesh.visible_instance_count == 0, "no glows by day")
	view.set_night(1.0, 0)
	_frames(3)
	mmi = view.tracks.get("_lamps")
	assert_not_null(mmi, "glows by night")
	if mmi != null:
		var n: int = mmi.multimesh.visible_instance_count
		assert_true(n > 0 and n % 5 == 0, "two head glows, a cone and two tail glows a train: %d for %d trains" % [n, ride.track.train_count])
	ride.state = Ride.State.CLOSED
	_frames(40)
	if mmi != null:
		assert_eq(mmi.multimesh.visible_instance_count, 0, "none on a closed coaster")


## Frames drawn while the game is paused: the park's clock stands still.
func _paused_frames(n: int) -> void:
	for i: int in n:
		view.update_view(0.0, park.events.drain(), 1.0 / 20.0)


func test_lights_change_while_the_game_is_paused() -> void:
	var r: CommandResult = park.execute(RideArea.ride_place("balloon_rise", 10, 10, 0))
	assert_true(r.ok, r.error)
	var ride: Ride = park.rides.ride(int(r.data["id"]))
	_frames(2)
	var tick: int = park.clock.tick
	ride.state = Ride.State.OPEN
	_paused_frames(40)
	assert_eq(park.clock.tick, tick, "paused all along")
	assert_true(_light_of(ride.id).x > 0.3, "a flat ride opened while paused lights up: %s" % _light_of(ride.id))
	var coaster: Ride = _coaster()
	if coaster == null:
		return
	assert_true(park.execute(RideArea.ride_test(coaster.id, false)).ok, "the test run starts")
	_frames(40)
	view.tracks.finish_now()
	_frames(1)
	assert_true(_track_value(coaster.id).x > 0.0, "the coaster under test is lit")
	tick = park.clock.tick
	coaster.state = Ride.State.CLOSED
	_paused_frames(40)
	assert_eq(park.clock.tick, tick, "still paused")
	var dark: Vector4 = _track_value(coaster.id)
	assert_eq(dark.x, 0.0, "a coaster closed while paused goes dark: %s" % dark)
	assert_near(dark.w - floorf(dark.w), 0.75, 0.01, "its bulbs out")
	assert_eq(int(view._track_shown.get(coaster.id, -1)), 0, "and its lights leave the map")


func test_a_demolished_ride_leaves_no_light_entry() -> void:
	var r: CommandResult = park.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(r.ok, r.error)
	var id: int = int(r.data["id"])
	park.rides.ride(id).state = Ride.State.OPEN
	for i: int in 300:
		_frames(1)
		if view._track_shown.has(id):
			break
		OS.delay_msec(5)
	assert_true(view._track_shown.has(id), "an open ride has an entry")
	park.rides.ride(id).state = Ride.State.CLOSED
	_frames(2)
	assert_true(park.execute(RideArea.ride_demolish(id)).ok, "demolished")
	_frames(10)
	assert_null(park.rides.ride(id), "gone")
	assert_false(view._track_shown.has(id), "and its entry with it")
