# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What the transport rides and the karts add to the drawing: the railway's
## engine drawn on its own with its steam, gates at a second station, the
## chairlift's two cables, wheels and plumb chairs, the karts' start grid
## and place numbers, one sign per station, and legs under high stations and
## gates. The views only read the park.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const RideCars = preload("res://src/models/trains/ride_cars.gd")
const RideTracks = preload("res://src/models/trains/ride_tracks.gd")
const TrackView: GDScript = preload("res://src/render/track_view.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const Station = preload("res://src/models/trains/station_house.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")

const TRANSPORT: Array = ["straight", "straight", "straight", "curve_large_r", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1",
	"slope_m1_0", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]
const CHAIRLIFT: Array = ["straight", "straight", "slope_0_1", "slope_1_2", "slope_2_1", "slope_1_0", "straight", "straight"]
const KARTS: Array = ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_small_r", "curve_small_l", "straight",
	"curve_tight_r", "straight", "straight", "curve_medium_l", "curve_small_r", "straight", "straight", "straight", "straight"]

var park: Park
var view: ParkView


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()


func _show(def_id: String, ids: Array) -> Ride:
	park = Fx.park(96)
	var r: Ride = Fx.layout(park, 20, 40, 0, ids, true, true, def_id)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	return r


func _frames(n: int) -> void:
	for i: int in n:
		park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)


func _slots(mesh_of: Callable) -> int:
	var used: int = 0
	for mesh: ArrayMesh in view.tracks._pools:
		if mesh_of.call(mesh):
			var pool: Object = view.tracks._pools[mesh]
			used += int(pool.get("used")) - (pool.get("free") as PackedInt32Array).size()
	return used


## The engine is its own mesh, one per train, drawn at the sim's engine
## place; the first carriage no longer carries it. A running engine puffs.
func test_the_railway_engine_rides_on_its_own() -> void:
	var r: Ride = _show("mini_railway", TRANSPORT)
	if r == null:
		fail("built")
		return
	assert_true(r.track.engine_length > 0.0, "the def gives an engine")
	var look: Dictionary = Looks.resolve(r.track.def)
	var engine: ArrayMesh = view.tracks._car_mesh(look, TrainCars.ENGINE, 0)
	var front: ArrayMesh = view.tracks._car_mesh(look, TrainCars.FRONT, 6)
	var e_box: AABB = engine.get_aabb()
	assert_near(e_box.get_center().z, RideCars.ENGINE_MID, 0.3, "the engine mesh sits round its middle")
	assert_true(front.get_aabb().position.z > -1.5, "the first carriage has no engine in front any more")
	park.rides.start_test(park, r, false)
	_frames(60)
	assert_eq(_slots(func(m: ArrayMesh) -> bool: return m == engine), r.track.train_count, "one engine per train")
	assert_true(view.tracks._steam != null and view.tracks._steam.multimesh.visible_instance_count >= TrackView.PUFFS, "steam from the stack")
	# The view never moved the park.
	assert_eq(r.track.trains.size(), r.track.train_count)


## Gates at the second station stand at its platform; the view draws all
## four.
func test_a_second_station_gets_its_gates() -> void:
	var r: Ride = _show("mini_railway", TRANSPORT)
	if r == null:
		fail("built")
		return
	assert_eq(r.track.station_count(), 2)
	for s: int in 2:
		var tiles: Array[Vector2i] = r.track.station_tiles(s)
		var along: Vector2i = tiles[tiles.size() - 1] - tiles[0]
		along = Vector2i(signi(along.x), signi(along.y))
		var placed: bool = false
		for side: Vector2i in [Vector2i(along.y, -along.x), Vector2i(-along.y, along.x)]:
			var dir: int = World.DIRS.find(side)
			var a: Vector2i = tiles[0] + side
			var e: Vector2i = tiles[tiles.size() - 1] + side
			if park.execute(RideArea.ride_gate(r.id, "entrance", a.x, a.y, dir, s)).ok:
				placed = park.execute(RideArea.ride_gate(r.id, "exit", e.x, e.y, dir, s)).ok
				break
		assert_true(placed, "gates at station %d" % s)
	_frames(1)
	var gates: Node3D = view.rides._gates[r.id][1]
	assert_eq(gates.get_child_count(), 4, "two gates at each station")
	var z: float = float(r.track.station_ground(1))
	var high: int = 0
	for c: Node in gates.get_children():
		if absf((c as Node3D).position.y - z) < 0.01:
			high += 1
	assert_true(high >= 2, "the second station's gates stand at its platform")


## Two cables, a wheel at each end, and chairs that hang plumb on a slope,
## the cable speed's riders going out on one side and back on the other.
func test_the_chairlift_cables_wheels_and_chairs() -> void:
	var r: Ride = _show("chairlift", CHAIRLIFT)
	if r == null:
		fail("built")
		return
	assert_true(r.track.line and r.track.is_circuit_complete(), "an open line, closed")
	var wheel: MeshKit = MeshKit.new()
	RideTracks.cable_wheel(wheel, Vector3.ZERO, Color.WHITE, -4.0)
	assert_true(wheel.tri_count() > 0, "a wheel")
	# A chair on the slope hangs plumb, 3.4 m below its grip.
	var slope: TrackSegment = r.track.segments[r.track.segments.size() - 5]
	var rail: Transform3D = slope.frame_at(slope.length * 0.5)
	assert_true(rail.basis.y.normalized().dot(Vector3.UP) < 0.99, "the rail tilts here")
	var chair: Transform3D = TrackView.car_frame(rail, "chair")
	assert_near(chair.basis.y.dot(Vector3.UP), 1.0, 0.0001, "plumb")
	assert_near((rail.origin + rail.basis.y.normalized() * Looks.train_lift("chair")).y - chair.origin.y, TrainCars.HANG, 0.0001, "below the grip")
	park.rides.start_test(park, r, false)
	_frames(30)
	assert_true(_slots(func(_m: ArrayMesh) -> bool: return true) >= r.track.trains.size(), "every chair drawn")


## The karts' grid has a box per kart, and a kart that finished a race shows
## its place.
func test_kart_grid_and_places() -> void:
	var r: Ride = _show("go_karts", KARTS)
	if r == null:
		fail("built")
		return
	assert_true(r.track.race, "a race ride")
	_frames(1)
	var v: Object = view.tracks._rides[r.id]
	var grid: MeshInstance3D = v.get("grid")
	assert_true(grid != null and grid.mesh != null, "a start grid")
	view.tracks._level = 0
	r.track.trains[0].place = 1
	view.tracks._places(v, r.track)
	var labels: Array = v.get("places")
	assert_eq(labels.size(), r.track.trains.size(), "a number for each kart")
	assert_eq((labels[0] as Label3D).text, "1")
	assert_true((labels[0] as Label3D).visible, "the winner's number shows")
	assert_false((labels[1] as Label3D).visible, "no place, no number")
	view.tracks._level = 2
	view.tracks._places(v, r.track)
	assert_false((labels[0] as Label3D).visible, "not far out")


## Each station is one run of pieces, so it gets one booth and one sign: the
## railway's two stations are two runs, and so are the chairlift's two ends.
func test_one_sign_per_station() -> void:
	var r: Ride = _show("mini_railway", TRANSPORT)
	if r == null:
		fail("built")
		return
	var runs: Array[Array] = TrackView._station_runs(r.track)
	assert_eq(runs.size(), r.track.station_count(), "one run per station")
	assert_eq(runs[runs.size() - 1].size(), 5, "the second station's five pieces are one run")
	view.queue_free()
	view.free()
	view = null
	var c: Ride = _show("chairlift", CHAIRLIFT)
	if c == null:
		fail("built")
		return
	assert_eq(TrackView._station_runs(c.track).size(), 2, "a line's two ends are two stations")


## The chairlift's top station stands high: a braced frame, no brick, and
## stairs reaching the ground. A station on the ground has a brick plinth.
func test_a_high_station_stands_on_legs() -> void:
	var c: Ride = _show("chairlift", CHAIRLIFT)
	if c == null:
		fail("built")
		return
	var look: Dictionary = Looks.resolve(c.track.def)
	var runs: Array[Array] = TrackView._station_runs(c.track)
	var top: TrackSegment = runs[runs.size() - 1][0]
	var low: TrackSegment = runs[0][0]
	var f: Dictionary = Station._frame(top, look, park.world)
	assert_true(float(f["bottom"]) < -0.1 - Station.HIGH_DECK, "the top station is high")
	var brick: Color = ModelStyle.matte(Palette.color("rust"))
	assert_false(_has_color(_station_kit(top, look), brick), "no brick under a high platform")
	assert_true(_has_color(_station_kit(low, look), brick), "a brick plinth under a low one")
	# Stairs and the frame go down to the ground.
	var once: MeshKit = MeshKit.new()
	var once_small: MeshKit = MeshKit.new()
	var run: Array[TrackSegment] = []
	run.assign(runs[runs.size() - 1])
	Station.build_once(once, once_small, run, look, park.world)
	var lowest: float = INF
	for v: Vector3 in once.verts:
		lowest = minf(lowest, v.y)
	var ground: float = park.world.ground_at(top.frame_at(0.0).origin.x, top.frame_at(0.0).origin.z)
	assert_true(lowest < ground + 0.3, "the stairs reach the ground")


## A gate over lower ground stands on legs; one on the ground has none.
func test_a_high_gate_stands_on_legs() -> void:
	var r: Ride = _show("mini_railway", TRANSPORT)
	if r == null:
		fail("built")
		return
	var c: Vector3 = Vector3(10.0, park.world.ground_at(10.0, 10.0), 10.0)
	assert_null(view.rides._gate_legs(c), "on the ground")
	var legs: ArrayMesh = view.rides._gate_legs(c + Vector3(0.0, 3.0, 0.0))
	assert_not_null(legs, "high")
	if legs != null:
		var box: AABB = legs.get_aabb()
		assert_true(box.position.y < c.y + 0.1 and box.end.y > c.y + 2.5, "from the ground up to the gate")


func _station_kit(seg: TrackSegment, look: Dictionary) -> MeshKit:
	var kit: MeshKit = MeshKit.new()
	Station.build(kit, MeshKit.new(), seg, look, park.world)
	return kit


func _has_color(kit: MeshKit, col: Color) -> bool:
	for c: Color in kit.cols:
		if c.is_equal_approx(col):
			return true
	return false
