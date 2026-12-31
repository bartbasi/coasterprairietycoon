# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/render/ride_tour.gd"
## Pictures of track effects going off (FEATURES F20,
## src/render/track_extras.gd), taken at 0.2, 0.5 and 1.0 game seconds after
## the train's front comes onto the piece. Needs a window. Arguments:
##   fx=1,2,3      the kinds (TrackSegment.FX_*), one piece each
##   view=park     the park camera close over the piece (default), or
##   view=ride     the ride camera
##   light=day     or night
##   out=<folder>  where the pictures go
## Prints "FX <kind> fired at tick N" from the view's own record, so a
## picture with nothing in it can be told from an effect that never went off.
##
##   bash scripts/gpu.sh 115 --path . --resolution 1280x800 -s res://tests/render/fx_shots.gd -- fx=3 out=C:/tmp/fx

const TrackExtras = preload("res://src/render/track_extras.gd")
const AFTER_S: PackedFloat32Array = [0.2, 0.5, 1.0]
const TYPE: String = "looping_coaster"


func _run() -> void:
	var lib: DefLibrary = Fx.library()
	for def_id: String in lib.rides.keys():
		(lib.rides[def_id] as RideDef).breakdowns = PackedStringArray()
	var design: TrackDesign = null
	for id: String in lib.design_ids():
		if (lib.designs[id] as TrackDesign).ride == str(args.get("type", TYPE)):
			design = lib.designs[id]
			break
	if design == null:
		print("FX no design")
		quit(1)
		return
	park = Fx.park(MAP, BASE)
	ride = _place_design(design)
	if ride == null:
		quit(1)
		return
	tag = "fx_%s_%s" % [str(args.get("view", "park")), str(args.get("light", "day"))]
	var pieces: Array[int] = _put(str(args.get("fx", "1,2,3")).split(",", false))
	await _open_view()
	var ride_cam: bool = str(args.get("view", "park")) == "ride"
	for i: int in pieces:
		await _catch(i, ride_cam)
	quit(0)


## The kinds on pieces spread over the open track (no station or lift).
func _put(kinds: PackedStringArray) -> Array[int]:
	var open: Array[int] = []
	for i: int in ride.track.segments.size():
		var s: TrackSegment = ride.track.segments[i]
		if s.flags & (TrackSegment.FLAG_STATION | TrackSegment.FLAG_LIFT) == 0:
			open.append(i)
	var out: Array[int] = []
	for k: int in kinds.size():
		@warning_ignore("integer_division")
		var i: int = open[(k + 1) * open.size() / (kinds.size() + 1)]
		ride.track.segments[i].fx = clampi(int(kinds[k]), 0, 5)
		out.append(i)
	ride.track.fx_version += 1
	return out


## Runs the train to the piece, drawing from a few seconds before, and takes
## the pictures after its front comes on.
func _catch(i: int, ride_cam: bool) -> void:
	var t: TrackRide = ride.track
	var seg: TrackSegment = t.segments[i]
	var start: float = t.segment_start(i)
	var total: float = t.length()
	var mid: Vector3 = seg.frame_at(seg.length * 0.5).origin
	var drawing: bool = false
	var entered: int = -1
	var taken: int = 0
	_set_time(str(args.get("light", "day")))
	for n: int in 30000:
		var ahead: float = fposmod(start - t.trains[0].front, total)
		var moving: bool = t.trains[0].phase != TrackTrain.Phase.STATION
		park.tick()
		_seat_riders()
		if not drawing and moving and ahead < maxf(absf(t.speed(0)), 2.0) * 3.0 + 5.0:
			drawing = true
			if ride_cam:
				view.start_ride_view(ride.id)
			else:
				view.camera().set_zoom(90.0)
				view.camera().focus_on(mid, true)
		if not drawing:
			park.events.drain()
			continue
		for f: int in 3:
			await _draw(float(f) / 3.0)
			var extras: TrackExtras = view.tracks._extras
			var fx: RefCounted = null
			for e: RefCounted in extras._rides[ride.id].fx:
				if int(e.seg) == i:
					fx = e
			if entered < 0 and fx != null and int(fx.shots) > 0:
				entered = park.clock.tick
				print("FX %d fired at tick %d (bits drawn %d, visible %s)" % [seg.fx, entered, extras._bits.multimesh.visible_instance_count, extras._bits.visible])
			if entered >= 0 and taken < AFTER_S.size():
				var since: float = (float(park.clock.tick - entered) + float(f) / 3.0) / float(SimClock.TICKS_PER_SECOND)
				if since >= AFTER_S[taken]:
					await _shot("%d_%.1f" % [seg.fx, AFTER_S[taken]])
					taken += 1
		if taken >= AFTER_S.size():
			break
		if entered < 0 and drawing and ahead > total * 0.5 and n > 200:
			print("FX %d on piece %d never went off" % [seg.fx, i])
			break
	if ride_cam:
		view.stop_ride_view(false)
