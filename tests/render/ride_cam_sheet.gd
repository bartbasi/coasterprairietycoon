# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/render/ride_tour.gd"
## Rides along on every kind of ride once and checks the ride camera: one
## design of every coaster type, every tracked ride that is not a coaster
## (water, transport, karts, the story ride, the chairlift), every flat ride
## with seats and the two hire boat rides on a lake. Per ride it first rides
## a whole lap (or a whole run) without drawing and measures every frame:
## eye jumps, turns faster than the car, roll faster than the car, the view
## upside down to the car, the eye under the ground or close to another
## train. Then it takes six pictures along the ride by day and the same six
## at night, in one sheet per ride (day on top). Needs a window:
##     bash scripts/gpu.sh 1500 --path . --resolution 1280x800 -s res://tests/render/ride_cam_sheet.gd -- out=<folder>
## Optional after "--": only=a,b (ride def ids), group=coaster,tracked,flat,boats,
## keep=1 (keep each picture next to the sheet),
## shots=0 (checks only), check=0 (pictures only, coasters and tracked
## rides), lights=day or night (one row), at=<meters> (one picture there,
## by day and night, tracked rides), switch=1 (frame times of the change into the ride
## camera and back, on the first ride).
## Prints CAM lines: one CAM ride line per ride with the worst numbers and
## FLAG words for anything over a limit.

## Tracked rides that are not coasters, with the layouts of
## tests/render/rides_capture.gd.
const TRACKED: Array = [
	["log_flume", "FLUME"], ["splash_boats", "SPLASH"], ["river_rapids", "RAPIDS"], ["car_ride", "CARS"],
	["story_ride", "STORY"], ["go_karts", "KARTS"], ["mini_railway", "TRANSPORT"], ["monorail", "TRANSPORT"],
	["chairlift", "CHAIRLIFT"],
]
const RidesCapture: GDScript = preload("res://tests/render/rides_capture.gd")
const TrackView = preload("res://src/render/track_view.gd")
const BOATS: PackedStringArray = ["rowing_boats", "swan_boats"]
## Limits for a FLAG, per frame at 60 frames a second.
const JUMP_M: float = 0.15
const TURN_DEG: float = 3.0
const ROLL_DEG: float = 1.5
const CLEAR_M: float = 0.3
const NEAR_TRAIN_M: float = 1.2
const FLAT_TURN_DEG_S: float = 110.0
const SHEET_CELL: Vector2i = Vector2i(320, 200)

var _flags_total: int = 0
var _summary: PackedStringArray = PackedStringArray()


func _wanted_group(group: String) -> bool:
	var g: PackedStringArray = str(args.get("group", "")).split(",", false)
	return g.is_empty() or g.has(group)


func _run() -> void:
	if not args.has("out"):
		out_dir = "user://ride_cam_sheet/"
		DirAccess.make_dir_recursive_absolute(_abs(out_dir))
	var lib: DefLibrary = Fx.library()
	for def_id: String in lib.rides.keys():
		(lib.rides[def_id] as RideDef).breakdowns = PackedStringArray()
	if _wanted_group("coaster"):
		var types: PackedStringArray = PackedStringArray()
		var first: Dictionary[String, String] = {}
		for id: String in lib.design_ids():
			var d: TrackDesign = lib.designs[id]
			if not first.has(d.ride):
				first[d.ride] = id
				types.append(d.ride)
		types.sort()
		for type: String in types:
			if not _wanted(type):
				continue
			park = Fx.park(MAP, BASE)
			ride = _place_design(lib.designs[first[type]])
			if ride != null:
				_put_effects(ride)
				await _cam_tracked(type)
	if _wanted_group("tracked"):
		for t: Array in TRACKED:
			var def_id: String = t[0]
			if not _wanted(def_id):
				continue
			park = Fx.park(MAP, BASE)
			ride = _place_track(def_id, RidesCapture.get_script_constant_map()[str(t[1])] as Array)
			if ride != null:
				await _cam_tracked(def_id)
	if _wanted_group("flat"):
		var ids: Array = lib.rides.keys()
		ids.sort()
		for def_id: String in ids:
			var def: RideDef = lib.rides[def_id]
			if def.kind != "flat" or BOATS.has(def_id) or not _wanted(def_id):
				continue
			park = Fx.park(MAP, BASE)
			ride = _place_flat(def_id)
			if ride == null:
				_summary.append("%s: does not place" % def_id)
				continue
			await _cam_flat(def_id)
	if _wanted_group("boats"):
		for def_id: String in BOATS:
			if not _wanted(def_id):
				continue
			park = Fx.park(MAP, BASE)
			ride = _place_boats(def_id)
			if ride != null:
				await _cam_boats(def_id)
	print("CAM done: %d flags" % _flags_total)
	for s: String in _summary:
		print("CAM summary ", s)
	quit(0)


# Building ---------------------------------------------------------------------

## fx=4,1,3: puts these track effects (TrackSegment.FX_*) on pieces spread
## along the ride, past the station and the lift, for pictures of them.
func _put_effects(r: Ride) -> void:
	if not args.has("fx"):
		return
	var kinds: PackedStringArray = str(args["fx"]).split(",", false)
	var open: Array[int] = []
	for i: int in r.track.segments.size():
		var s: TrackSegment = r.track.segments[i]
		if s.flags & (TrackSegment.FLAG_STATION | TrackSegment.FLAG_LIFT) == 0:
			open.append(i)
	for k: int in kinds.size():
		if open.is_empty():
			break
		@warning_ignore("integer_division")
		var i: int = open[(k + 1) * open.size() / (kinds.size() + 1)]
		r.track.segments[i].fx = clampi(int(kinds[k]), 0, 5)
		print("CAM fx %d on piece %d at %.0f m" % [r.track.segments[i].fx, i, r.track.segment_start(i) + r.track.segments[i].length * 0.5])
	r.track.fx_version += 1


## A tracked ride from a layout, opened the way ride_tour.gd opens its flume;
## when the gates do not fit, it is set open by hand (no guests come, the
## script seats the riders itself).
func _place_track(def_id: String, ids: Array) -> Ride:
	var at: Vector2i = Vector2i(56, 60)
	var r: Ride = Fx.layout(park, at.x, at.y, BASE, ids, true, true, def_id)
	if r == null:
		print("CAM %s does not build" % def_id)
		_summary.append("%s: does not build" % def_id)
		return null
	for dy: int in [-1, 1]:
		var side: int = World.DIRS.find(Vector2i(0, dy))
		var g1: CommandResult = park.execute(RideArea.ride_gate(r.id, "entrance", at.x + 1, at.y + dy, side))
		var g2: CommandResult = park.execute(RideArea.ride_gate(r.id, "exit", at.x + 3, at.y + dy, side))
		if g1.ok and g2.ok:
			park.execute(WorldArea.path_place([[at.x + 1, at.y + 2 * dy, BASE, -1]], PathNode.KIND_QUEUE, "paved"))
			var row: Array = [[at.x + 3, at.y + 2 * dy, BASE, -1]]
			for x: int in range(at.x + 3, at.x - 3, -1):
				row.append([x, at.y + 3 * dy, BASE, -1])
			park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved"))
			break
	_dress(_track_box(r.track))
	_open(r, def_id)
	if r.state != Ride.State.OPEN:
		print("CAM %s set open by hand" % def_id)
		r.state = Ride.State.OPEN
		r.opened_tick = park.clock.tick
	return r


## A lake south of the middle, a dock on its south shore, a few trees, and
## sixteen guests in the line who stay in it.
func _place_boats(def_id: String) -> Ride:
	var lake: Rect2i = Rect2i(48, 40, 22, 16)
	var w: World = park.world
	for y: int in range(lake.position.y + 1, lake.end.y):
		for x: int in range(lake.position.x + 1, lake.end.x):
			w.set_corner(x, y, BASE - 2)
	for y: int in range(lake.position.y, lake.end.y):
		for x: int in range(lake.position.x, lake.end.x):
			w.set_water(Vector2i(x, y), BASE)
	var res: CommandResult = park.execute(RideArea.ride_place(def_id, lake.position.x + 8, lake.end.y, 0))
	if not res.ok:
		print("CAM %s does not place: %s %s" % [def_id, res.error, res.data])
		_summary.append("%s: does not place (%s)" % [def_id, res.error])
		return null
	var r: Ride = park.rides.ride(int(res.data["id"]))
	var x: int = lake.position.x + 8
	var y: int = lake.end.y
	park.execute(RideArea.ride_gate(r.id, "entrance", x, y + 1, World.DIRS.find(Vector2i(0, 1))))
	park.execute(RideArea.ride_gate(r.id, "exit", x + 2, y, World.DIRS.find(Vector2i(1, 0))))
	park.execute(WorldArea.path_place([[x, y + 2, BASE, -1], [x, y + 3, BASE, -1]], PathNode.KIND_QUEUE, "paved"))
	park.execute(WorldArea.path_place([[x, y + 4, BASE, -1], [x + 1, y + 4, BASE, -1], [x + 2, y + 4, BASE, -1], [x + 3, y + 4, BASE, -1], [x + 3, y + 3, BASE, -1], [x + 3, y + 2, BASE, -1], [x + 3, y + 1, BASE, -1], [x + 3, y, BASE, -1]], PathNode.KIND_PATH, "paved"))
	_dress(lake.grow(-2))
	var opened: CommandResult = park.execute(RideArea.ride_open(r.id))
	if not opened.ok:
		print("CAM %s does not open: %s, set open by hand" % [def_id, opened.error])
		r.state = Ride.State.OPEN
		r.opened_tick = park.clock.tick
	r.boats.load_since = park.clock.tick
	for i: int in 24:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.cash = 100000
		g.look = (i * 37) % 512
		g.state = Guest.State.QUEUING
		g.goal_id = r.id
		g.inside = true
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
		r.queue.append(g.id)
	for i: int in 400:
		_boat_tick(r)
	print("CAM %s boats out %d of %d" % [def_id, r.boats.boats_out(), r.boats.count()])
	return r


func _boat_tick(r: Ride = null) -> void:
	if r == null:
		r = ride
	for gid: int in r.queue:
		var g: Guest = park.guests.guest(gid)
		if g != null:
			g.state = Guest.State.QUEUING
			g.goal_id = r.id
	park.tick()
	park.events.drain()


# Measuring ----------------------------------------------------------------------

## Worst numbers of one lap or run.
class Worst:
	var frames: int = 0
	var jump: float = 0.0
	var jump_at: float = 0.0
	## How far the car itself turned in the frame of the worst jump, degrees:
	## a seat well off the rail swings with a fast roll.
	var jump_car_turn: float = 0.0
	var turn: float = 0.0
	var turn_at: float = 0.0
	var roll: float = 0.0
	var roll_at: float = 0.0
	var up: float = 1.0
	var up_at: float = 0.0
	var clear: float = INF
	var clear_at: float = 0.0
	var near_train: float = INF
	var near_at: float = 0.0
	var yaw_rate: float = 0.0
	var seat_gap: float = 0.0
	var moved: float = 0.0
	var ended: String = ""


## One frame against the last: the eye and the thing it rides (the car
## frame or the seat).
func _measure(w: Worst, at: float, eye: Transform3D, last_eye: Transform3D, ref: Transform3D, last_ref: Transform3D, tunnel_ok: bool) -> void:
	w.frames += 1
	var move: float = eye.origin.distance_to(last_eye.origin)
	w.moved += move
	var jump: float = move - ref.origin.distance_to(last_ref.origin)
	var cam_turn: float = rad_to_deg(_angle(eye.basis, last_eye.basis))
	var ref_turn: float = rad_to_deg(_angle(ref.basis, last_ref.basis))
	if jump > w.jump:
		w.jump = jump
		w.jump_at = at
		w.jump_car_turn = ref_turn
	if cam_turn - ref_turn > w.turn:
		w.turn = cam_turn - ref_turn
		w.turn_at = at
	var f1: float = absf((-eye.basis.z).normalized().y)
	var f2: float = absf((-ref.basis.z).normalized().y)
	if f1 < 0.8 and f2 < 0.8:
		var d_cam: float = absf(rad_to_deg(wrapf(_roll(eye.basis) - _roll(last_eye.basis), -PI, PI)))
		var d_ref: float = absf(rad_to_deg(wrapf(_roll(ref.basis) - _roll(last_ref.basis), -PI, PI)))
		if d_cam - d_ref > w.roll:
			w.roll = d_cam - d_ref
			w.roll_at = at
	var up: float = eye.basis.y.normalized().dot(ref.basis.y.normalized())
	if up < w.up:
		w.up = up
		w.up_at = at
	var ground: float = park.world.ground_at(eye.origin.x, eye.origin.z)
	var tile: Vector2i = Vector2i(floori(eye.origin.x / World.TILE), floori(eye.origin.z / World.TILE))
	if park.world.in_map(tile) and park.world.is_water(tile):
		ground = maxf(ground, float(park.world.water_level(tile)))
	var c: float = eye.origin.y - ground
	if not tunnel_ok or c > -1.0:
		if c < w.clear:
			w.clear = c
			w.clear_at = at


## Roll about the forward axis against the world's up, the whole way round.
static func _roll(b: Basis) -> float:
	return atan2(b.x.normalized().y, b.y.normalized().y)


static func _angle(a: Basis, b: Basis) -> float:
	var q: Quaternion = (a.orthonormalized().get_rotation_quaternion().inverse() * b.orthonormalized().get_rotation_quaternion()).normalized()
	return 2.0 * acos(clampf(absf(q.w), 0.0, 1.0))


## The car the eye rides in, as the camera frames it.
func _car_ref(rc: RideCamera, fraction: float) -> Transform3D:
	var t: TrackRide = ride.track
	var tr: int = int(rc.get("_train"))
	var car: int = int(rc.get("_car"))
	var look: String = str(rc.get("_train_look"))
	return TrackView.car_frame(t.car_transform(tr, car, fraction), look)


## The nearest car of another train to the eye.
func _near_train(rc: RideCamera, fraction: float) -> float:
	var t: TrackRide = ride.track
	var mine: int = int(rc.get("_train"))
	var eye: Vector3 = rc.eye().origin
	var best: float = INF
	for tr: int in t.trains.size():
		if tr == mine:
			continue
		for car: int in maxi(1, t.cars):
			var o: Vector3 = t.car_transform(tr, car, fraction).origin
			if o != Vector3.ZERO:
				best = minf(best, o.distance_to(eye))
	return best


## A whole lap without drawing: from leaving the station to coming back
## (or 2400 ticks on a line that never stops), three frames a tick.
func _lap_check(w: Worst) -> void:
	var t: TrackRide = ride.track
	var rc: RideCamera = view.ride_camera()
	_wait_station()
	for i: int in 3000:
		if t.trains[0].phase != TrackTrain.Phase.STATION:
			break
		park.tick()
		_seat_riders()
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var left: bool = false
	var last_eye: Transform3D = rc.eye()
	var last_ref: Transform3D = _car_ref(rc, 0.0)
	var first: bool = true
	for i: int in 4000:
		park.tick()
		_seat_riders()
		var events: Array[Dictionary] = park.events.drain()
		var none: Array[Dictionary] = []
		for f: int in 3:
			var fr: float = float(f) / 3.0
			view.update_view(fr, events if f == 0 else none, 1.0 / 60.0)
			if not view.is_riding():
				w.ended = "ended at %.0f m" % _front(t)
				return
			var eye: Transform3D = rc.eye()
			var ref: Transform3D = _car_ref(rc, fr)
			if not first:
				_measure(w, _front(t), eye, last_eye, ref, last_ref, park.world.underground)
			first = false
			var n: float = _near_train(rc, fr)
			if n < w.near_train:
				w.near_train = n
				w.near_at = _front(t)
			last_eye = eye
			last_ref = ref
		var ph: int = t.trains[0].phase
		if ph == TrackTrain.Phase.STATION:
			if left:
				break
		else:
			left = true
		if t.line and i > 2400:
			break


## Prints the worst numbers and FLAG words; counts the flags.
func _report(name: String, w: Worst, flat: bool) -> void:
	var flags: PackedStringArray = PackedStringArray()
	if not w.ended.is_empty():
		flags.append("ENDED(%s)" % w.ended)
	if w.jump > JUMP_M:
		flags.append("JUMP(%.2f m at %.0f, car turned %.1f deg)" % [w.jump, w.jump_at, w.jump_car_turn])
	if w.turn > TURN_DEG and not flat:
		flags.append("TURN(%.1f deg at %.0f)" % [w.turn, w.turn_at])
	if w.roll > ROLL_DEG and not flat:
		flags.append("ROLL(%.1f deg at %.0f)" % [w.roll, w.roll_at])
	if w.up < 0.5 and not flat:
		flags.append("TILT(up dot %.2f at %.0f)" % [w.up, w.up_at])
	if w.clear < CLEAR_M:
		flags.append("LOW(%.2f m at %.0f)" % [w.clear, w.clear_at])
	if w.near_train < NEAR_TRAIN_M:
		flags.append("NEAR_TRAIN(%.2f m at %.0f)" % [w.near_train, w.near_at])
	if flat and w.yaw_rate > FLAT_TURN_DEG_S:
		flags.append("SPIN(%.0f deg/s)" % w.yaw_rate)
	if flat and w.seat_gap > 1.5:
		flags.append("OFF_SEAT(%.2f m)" % w.seat_gap)
	_flags_total += flags.size()
	var line: String = "%s: %d frames, moved %.0f m, jump %.2f, turn %.1f, roll %.1f, up %.2f, clear %.2f, near train %.2f, yaw %.0f/s, seat gap %.2f %s" % [
		name, w.frames, w.moved, w.jump, w.turn, w.roll, w.up, w.clear, w.near_train, w.yaw_rate, w.seat_gap, " ".join(flags)]
	print("CAM ride ", line)
	_summary.append(line)


# Riding -------------------------------------------------------------------------

func _cam_tracked(name: String) -> void:
	tag = name
	shots.clear()
	await _open_view()
	if not view.start_ride_view(ride.id):
		print("CAM %s cannot ride (state %s)" % [name, Ride.State.keys()[ride.state]])
		_summary.append("%s: cannot ride" % name)
		return
	if args.has("switch"):
		args.erase("switch")
		await _switch_bench()
	var w: Worst = Worst.new()
	if str(args.get("check", "1")) != "0":
		_lap_check(w)
		_report(name, w, false)
	if str(args.get("shots", "1")) == "0":
		view.stop_ride_view()
		return
	if not view.is_riding():
		view.start_ride_view(ride.id)
	_sample_lap()
	var spots: Dictionary = _spots()
	var at: Array[float] = _six(spots)
	if args.has("at"):
		at = [float(str(args["at"]))]
	for light: String in str(args.get("lights", "day,night")).split(",", false):
		_wait_station()
		for k: int in at.size():
			await _ride_to(at[k], light)
			await _shot("%s_%d" % [light, k])
	view.stop_ride_view()
	_sheet6()


## Six distances along the track: the named spots that exist, in a fixed
## order of interest, filled up with even spacing.
func _six(spots: Dictionary) -> Array[float]:
	var total: float = ride.track.length()
	var out: Array[float] = []
	var names: Array[String] = []
	for s: String in spots.keys():
		if str(s).begins_with("scene"):
			names.append(s)
	names.sort()
	names.append_array(["lift", "lift_top", "drop", "turn", "low", "tunnel", "brake"] as Array[String])
	for s: String in names:
		if out.size() >= 6 or not spots.has(s):
			continue
		var d: float = float(spots[s])
		var apart: bool = true
		for o: float in out:
			if absf(fposmod(d - o + total * 0.5, total) - total * 0.5) < total * 0.06:
				apart = false
		if apart:
			out.append(d)
	var k: int = 0
	while out.size() < 6 and k < 24:
		var d: float = total * (float(k % 12) + 0.5) / 12.0
		var apart: bool = true
		for o: float in out:
			if absf(fposmod(d - o + total * 0.5, total) - total * 0.5) < total * (0.06 if k < 12 else 0.02):
				apart = false
		if apart:
			out.append(d)
		k += 1
	out.sort()
	return out


func _cam_flat(name: String) -> void:
	tag = name
	shots.clear()
	await _open_view()
	var seats: int = view.rides.seat_transforms(ride.id).size()
	if seats == 0:
		print("CAM %s has no seats (walk in)" % name)
		_summary.append("%s: walk in, no seats" % name)
		return
	if ride.riders.size() < seats:
		ride.riders.resize(seats)
	for i: int in mini(seats, park.guests.ids.size()):
		ride.riders[i] = park.guests.ids[i]
	var cycle: int = int(ride.def.cycle_s) * SimClock.TICKS_PER_SECOND if ride.def != null else 2000
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = park.clock.tick
	ride.phase_end = park.clock.tick + cycle
	if not view.start_ride_view(ride.id):
		print("CAM %s cannot ride" % name)
		_summary.append("%s: cannot ride" % name)
		return
	var w: Worst = Worst.new()
	var rc: RideCamera = view.ride_camera()
	var last_eye: Transform3D = rc.eye()
	var last_seat: Vector3 = rc.hide_point
	var none: Array[Dictionary] = []
	var first: bool = true
	for i: int in cycle + 20:
		park.tick()
		ride.phase = Ride.Phase.RUNNING
		var events: Array[Dictionary] = park.events.drain()
		for f: int in 3:
			view.update_view(float(f) / 3.0, events if f == 0 else none, 1.0 / 60.0)
			if not view.is_riding():
				w.ended = "ended at tick %d" % i
				break
			var eye: Transform3D = rc.eye()
			var seat_xf: Transform3D = Transform3D(eye.basis, rc.hide_point)
			if not first:
				_measure(w, float(i), eye, last_eye, seat_xf, Transform3D(last_eye.basis, last_seat), false)
				var yaw: float = absf(wrapf(atan2(-eye.basis.z.x, -eye.basis.z.z) - atan2(-last_eye.basis.z.x, -last_eye.basis.z.z), -PI, PI))
				w.yaw_rate = maxf(w.yaw_rate, rad_to_deg(yaw) * 60.0)
			first = false
			w.seat_gap = maxf(w.seat_gap, eye.origin.distance_to(rc.hide_point) - RideCamera.EYE_UP)
			last_eye = eye
			last_seat = rc.hide_point
		if not w.ended.is_empty():
			break
	_report(name, w, true)
	if str(args.get("shots", "1")) == "0":
		view.stop_ride_view()
		return
	for light: String in ["day", "night"]:
		for p: float in [0.05, 0.22, 0.4, 0.58, 0.76, 0.94]:
			if not view.is_riding() and not view.start_ride_view(ride.id):
				break
			await _flat_at(p, light, cycle, "")
	view.stop_ride_view()
	_sheet6()


func _cam_boats(name: String) -> void:
	tag = name
	shots.clear()
	await _open_view()
	if not view.start_ride_view(ride.id):
		print("CAM %s cannot ride" % name)
		_summary.append("%s: cannot ride" % name)
		return
	view.update_view(0.0, [], 1.0 / 60.0)
	var rc: RideCamera = view.ride_camera()
	var w: Worst = Worst.new()
	var last_eye: Transform3D = rc.eye()
	var last_seat: Vector3 = rc.hide_point
	var start: Vector3 = rc.eye().origin
	var far: float = 0.0
	var none: Array[Dictionary] = []
	for i: int in 1200:
		_boat_tick()
		for f: int in 3:
			view.update_view(float(f) / 3.0, none, 1.0 / 60.0)
			if not view.is_riding():
				w.ended = "ended at tick %d" % i
				break
			var eye: Transform3D = rc.eye()
			_measure(w, float(i), eye, last_eye, Transform3D(eye.basis, rc.hide_point), Transform3D(last_eye.basis, last_seat), false)
			far = maxf(far, eye.origin.distance_to(start))
			last_eye = eye
			last_seat = rc.hide_point
		if not w.ended.is_empty():
			break
	print("CAM %s the eye went %.1f m from where it started (boats out %d)" % [name, far, ride.boats.boats_out()])
	_summary.append("%s: eye went %.1f m from its start over 1200 ticks" % [name, far])
	_report(name, w, true)
	if str(args.get("shots", "1")) == "0":
		view.stop_ride_view()
		return
	for light: String in ["day", "night"]:
		_set_time(light)
		for k: int in 6:
			for i: int in 60:
				_boat_tick()
				if i >= 50:
					await _draw(0.0)
			if not view.is_riding():
				view.start_ride_view(ride.id)
			await _shot("%s_%d" % [light, k])
	view.stop_ride_view()
	_sheet6()


## One sheet per ride: six across, day on top, night under it.
func _sheet6() -> void:
	if shots.is_empty():
		return
	var rows: int = ceili(float(shots.size()) / 6.0)
	var sheet: Image = Image.create_empty(SHEET_CELL.x * 6, SHEET_CELL.y * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in shots.size():
		var img: Image = Image.load_from_file(_abs(out_dir + shots[i]))
		if img == null:
			continue
		img.convert(Image.FORMAT_RGB8)
		img.resize(SHEET_CELL.x - 2, SHEET_CELL.y - 2, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % 6) * SHEET_CELL.x + 1, (i / 6) * SHEET_CELL.y + 1))
	sheet.save_png(_abs(out_dir + "sheet_" + tag + ".png"))
	if str(args.get("keep", "0")) == "0":
		for f: String in shots:
			DirAccess.remove_absolute(_abs(out_dir + f))
	print("CAM sheet %s (%d shots)" % [tag, shots.size()])


## Frame times of the change into the ride camera and back, drawn: the ten
## frames before, the frame of the change and the ten after, three times.
func _switch_bench() -> void:
	view.stop_ride_view()
	for round: int in 3:
		for dir: String in ["in", "out"]:
			var times: PackedFloat32Array = PackedFloat32Array()
			var last: int = Time.get_ticks_usec()
			var call_ms: float = 0.0
			for f: int in 21:
				if f == 10:
					var t0: int = Time.get_ticks_usec()
					if dir == "in":
						view.start_ride_view(ride.id)
					else:
						view.stop_ride_view()
					call_ms = float(Time.get_ticks_usec() - t0) / 1000.0
				if f % 3 == 0:
					park.tick()
					_seat_riders()
				view.update_view(float(f % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
				await process_frame
				var now: int = Time.get_ticks_usec()
				times.append(float(now - last) / 1000.0)
				last = now
			var before: float = 0.0
			for f: int in 10:
				before = maxf(before, times[f])
			var after: float = 0.0
			for f: int in range(11, 21):
				after = maxf(after, times[f])
			print("CAM switch %s round %d: call %.2f ms, frame of change %.1f ms, worst before %.1f, worst after %.1f" % [dir, round, call_ms, times[10], before, after])
	if not view.is_riding():
		view.start_ride_view(ride.id)
