# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every flat ride model with seats moves without a jump: frame by frame over
## the start of a run, its middle, its end and the start of the next one, no
## part or seat makes a step much bigger than the steps around it. And a ride
## seen fresh in the middle of a run (a park just loaded) stands in the same
## pose as one watched from the start: the run's own clock drives it.

const RideView: GDScript = preload("res://src/render/ride_view.gd")
const ModelCache = preload("res://src/render/model_cache.gd")
const TPS: int = SimClock.TICKS_PER_SECOND
const FRAMES: int = 3
const STEP_S: float = 1.0 / 60.0
## A step this many times the larger of the steps before and after it, and
## SPIKE_M more, is a jump.
const SPIKE: float = 3.0
const SPIKE_M: float = 0.03


func _view() -> RideView:
	var rv: RideView = RideView.new()
	rv.style = ModelStyle.new()
	rv.models = ModelCache.new(rv.style)
	return rv


## Two points of every part (its box corners) and every seat, in model space.
func _points(rv: RideView, v: RefCounted, boxes: Array[AABB]) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var frames: Array[Transform3D] = []
	frames.resize(v.parts.size())
	for i: int in v.parts.size():
		var chain: Transform3D = Transform3D.IDENTITY
		var k: int = i
		var guard: int = 0
		while k >= 0 and k < v.parts.size() and guard < 16:
			chain = (v.parts[k] as Node3D).transform * chain
			k = int(v.model.parts[k].get("parent", -1))
			guard += 1
		out.append(chain * boxes[i].position)
		out.append(chain * boxes[i].end)
	for s: Transform3D in rv.seat_transforms(1):
		out.append(s.origin)
	return out


## Frames from tick a to tick b (FRAMES a tick); appends the biggest point
## step of each frame to steps. The run starts at phase_start and ends at
## phase_end, as the simulation would switch it.
func _watch(rv: RideView, v: RefCounted, ride: Ride, a: int, b: int, boxes: Array[AABB], steps: PackedFloat32Array) -> void:
	var last: PackedVector3Array = PackedVector3Array()
	for tick: int in range(a, b):
		if tick == ride.phase_start:
			ride.phase = Ride.Phase.RUNNING
		if tick == ride.phase_end:
			ride.phase = Ride.Phase.LOADING
		for f: int in FRAMES:
			var fraction: float = float(f) / float(FRAMES)
			rv._animate(v, ride, tick, fraction, (float(tick) + fraction) / float(TPS), STEP_S)
			var pts: PackedVector3Array = _points(rv, v, boxes)
			if not last.is_empty():
				var worst: float = 0.0
				for i: int in pts.size():
					worst = maxf(worst, pts[i].distance_to(last[i]))
				steps.append(worst)
			last = pts


## The first jump in steps, as text, or "".
func _jump(steps: PackedFloat32Array) -> String:
	for k: int in range(1, steps.size() - 1):
		var around: float = maxf(steps[k - 1], steps[k + 1])
		if steps[k] > around * SPIKE + SPIKE_M:
			return "frame %d: %.3f m after %.3f, before %.3f" % [k, steps[k], steps[k - 1], steps[k + 1]]
	return ""


func test_no_flat_ride_jumps_over_a_run_and_into_the_next() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var style: ModelStyle = ModelStyle.new()
	var ids: Array[String] = []
	ids.assign(lib.rides.keys())
	ids.sort()
	var checked: int = 0
	for id: String in ids:
		var def: RideDef = lib.rides[id]
		if def.kind != "flat" or def.is_boat_hire():
			continue
		var model: ModelResult = ModelRegistry.build(def.model, def.model_params, style)
		if model == null or model.seats.is_empty():
			continue
		checked += 1
		var boxes: Array[AABB] = []
		for part: Dictionary in model.parts:
			var mesh: ArrayMesh = part.get("mesh") as ArrayMesh
			boxes.append(mesh.get_aabb() if mesh != null else AABB())
		var rv: RideView = _view()
		var v: RefCounted = rv._view_of(model, def.model, Vector3(8, 8, 8), id)
		rv._rides[1] = v
		var ride: Ride = Ride.new()
		ride.state = Ride.State.OPEN
		ride.phase = Ride.Phase.LOADING
		var run: int = maxi(20, def.cycle_s) * TPS
		var start: int = 10 * TPS
		ride.phase_start = start
		ride.phase_end = start + run
		# Open and loading a while first, so idle parts are going.
		var warm: PackedFloat32Array = PackedFloat32Array()
		_watch(rv, v, ride, 0, start - 2 * TPS, boxes, warm)
		var where: Array[String] = ["start", "middle", "end", "next start"]
		var spans: Array[Vector2i] = [
			Vector2i(start - 2 * TPS, start + 3 * TPS),
			Vector2i(start + run / 2 - TPS, start + run / 2 + TPS),
			Vector2i(start + run - 3 * TPS, start + run + 2 * TPS),
		]
		for w: int in 4:
			var steps: PackedFloat32Array = PackedFloat32Array()
			if w == 3:
				# The next run, after a short load.
				ride.phase = Ride.Phase.LOADING
				var again: int = start + run + 4 * TPS
				_watch(rv, v, ride, start + run + 2 * TPS, again - 2 * TPS, boxes, warm)
				ride.phase_start = again
				ride.phase_end = again + run
				spans.append(Vector2i(again - 2 * TPS, again + 3 * TPS))
			_watch(rv, v, ride, spans[w].x, spans[w].y, boxes, steps)
			var jump: String = _jump(steps)
			assert_eq(jump, "", "%s jumps at the %s of a run: %s" % [id, where[w], jump])
			if w == 1:
				_same_when_seen_fresh(id, model, v, ride, spans[1].y - 1)
		rv.free()
	assert_true(checked >= 75, "flat rides with seats checked: %d" % checked)


## A view made fresh at the last frame of tick (a park loaded there) gives
## every part that does not spin the pose of the view watched all along.
func _same_when_seen_fresh(id: String, model: ModelResult, v: RefCounted, ride: Ride, tick: int) -> void:
	var rv2: RideView = _view()
	var v2: RefCounted = rv2._view_of(model, id, Vector3(8, 8, 8), id)
	rv2._rides[1] = v2
	var fraction: float = float(FRAMES - 1) / float(FRAMES)
	rv2._animate(v2, ride, tick, fraction, (float(tick) + fraction) / float(TPS), STEP_S)
	for i: int in v.parts.size():
		if v.kinds[i] == RideView.ANIM_SPIN:
			continue
		var a: Transform3D = (v.parts[i] as Node3D).transform
		var b: Transform3D = (v2.parts[i] as Node3D).transform
		assert_true(a.is_equal_approx(b), "%s part %d: the same pose seen fresh in the middle of a run" % [id, i])
	rv2.free()
