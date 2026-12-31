# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/render/ride_tour.gd"
## Pictures of the trapdoor (the piece family "tilt") tipping with its train,
## and of seats that turn head over heels, on a test type: the launched
## coaster with the family "tilt", "seat_spin" on and at most 4 cars (as in
## tests/track/test_track_tilt.gd), until a pack brings a real one. Needs a
## window. Arguments:
##   view=park     the park camera close over the trapdoor (default), or
##   view=ride     the ride camera
##   back=1        riders face back too
##   out=<folder>  where the pictures go
##
##   bash scripts/gpu.sh 115 --path . --resolution 1280x800 -s res://tests/render/tip_shots.gd -- out=C:/tmp/tip

const TYPE: String = "tip_shot_test"
## Shots as the trapdoor turns past these angles (radians), then this many
## game seconds after it lets go.
const AT_ANGLES: PackedFloat32Array = [0.35, 0.9, 1.5]
const AFTER_S: PackedFloat32Array = [0.6, 1.5, 2.6]


func _run() -> void:
	var lib: DefLibrary = Fx.library()
	var base: RideDef = lib.ride("launched_coaster")
	var d: RideDef = RideDef.new()
	for prop: Dictionary in base.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			d.set(str(prop["name"]), base.get(str(prop["name"])))
	d.id = TYPE
	d.track = base.track.duplicate(true)
	(d.track["families"] as Array).append("tilt")
	d.track["cars_min"] = 2
	d.track["cars_max"] = 4
	d.track["cars_default"] = 3
	d.track["seat_spin"] = true
	d.track["backwards"] = args.has("back")
	d.breakdowns = PackedStringArray()
	lib.rides[TYPE] = d
	park = Fx.park(96, 0)
	ride = _build()
	if ride == null:
		print("TIP the ride does not build")
		quit(1)
		return
	_open(ride, TYPE)
	tag = "tip_%s%s" % [str(args.get("view", "park")), "_back" if args.has("back") else ""]
	await _open_view()
	await _catch(str(args.get("view", "park")) == "ride")
	quit(0)


func _add(id: int, piece: String, modifier: String = "", speed: int = 0) -> bool:
	var res: CommandResult = park.execute(TrackArea.track_build(id, true, piece, modifier, speed))
	if not res.ok:
		print("TIP %s refused: %s %s" % [piece, res.error, res.data])
	return res.ok


## The layout of tests/track/test_track_tilt.gd, with paths to it.
func _build() -> Ride:
	var id: int = Fx.start(park, 6, 40, 0, 1, 6, TYPE)
	if id == 0:
		return null
	var t: TrackRide = park.rides.ride(id).track
	for piece: String in ["straight", "slope_0_1", "slope_1_2"]:
		if not _add(id, piece, "lift" if piece != "straight" else ""):
			return null
	while int(t.end_state(true)["z"]) < 44:
		if not _add(id, "slope_2_2", "lift"):
			return null
	for piece: String in ["slope_2_1", "slope_1_0"]:
		if not _add(id, piece, "lift"):
			return null
	if not _add(id, "straight") or not _add(id, "straight", "block", 20) or not _add(id, "tilt_drop"):
		return null
	if not _add(id, "slope_m3_m2"):
		return null
	while int(t.end_state(true)["z"]) - 8 >= 15:
		if not _add(id, "slope_m2_m2"):
			return null
	if not _add(id, "slope_m2_m1"):
		return null
	while int(t.end_state(true)["z"]) > 3:
		if not _add(id, "slope_m1_m1"):
			return null
	if not _add(id, "slope_m1_0"):
		return null
	for k: int in 16:
		if not _add(id, "straight", "brake", 120):
			return null
	if not _add(id, "straight"):
		return null
	var route: Dictionary = TrackBuilder.close_circuit(park, id)
	if route.is_empty() or not park.execute(route).ok:
		return null
	return park.rides.ride(id)


func _catch(ride_cam: bool) -> void:
	var t: TrackRide = ride.track
	var tilt: int = -1
	for i: int in t.segments.size():
		if t.segments[i].piece == "tilt_drop":
			tilt = i
	var hinge: Vector3 = t.segments[tilt].frame_at(0.0).origin
	var drawing: bool = false
	var angle_shots: int = 0
	var after_shots: int = 0
	var let_go: int = -1
	_set_time("day")
	for n: int in 40000:
		park.tick()
		_seat_riders()
		var ahead: float = fposmod(t.segment_start(tilt) - t.trains[0].front, t.length())
		if not drawing and t.trains[0].phase != TrackTrain.Phase.STATION and ahead < 40.0:
			drawing = true
			if ride_cam:
				view.start_ride_view(ride.id)
			else:
				view.camera().set_zoom(110.0)
				view.camera().focus_on(hinge + Vector3(0.0, -5.0, 0.0), true)
		if not drawing:
			park.events.drain()
			continue
		for f: int in 3:
			await _draw(float(f) / 3.0)
			var a: float = t.tip_angle(tilt, float(f) / 3.0)
			if angle_shots < AT_ANGLES.size() and a >= AT_ANGLES[angle_shots]:
				print("TIP angle %.2f, seat %.2f" % [a, t.seat_angle(0, 0, float(f) / 3.0)])
				await _shot("tip_%d" % angle_shots)
				angle_shots += 1
			if let_go < 0 and angle_shots > 0 and t.tilt_phase == TrackRide.TILT_LETGO:
				let_go = park.clock.tick
			if let_go >= 0 and after_shots < AFTER_S.size():
				var since: float = float(park.clock.tick - let_go) / float(SimClock.TICKS_PER_SECOND)
				if since >= AFTER_S[after_shots]:
					print("TIP after %.1f s, seat %.2f" % [since, t.seat_angle(0, 0, float(f) / 3.0)])
					await _shot("drop_%d" % after_shots)
					after_shots += 1
		if after_shots >= AFTER_S.size():
			break
		if n > 30000:
			print("TIP gave up: phase %d, angle shots %d" % [t.tilt_phase, angle_shots])
			break
