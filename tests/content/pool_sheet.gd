# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/render/rides_capture.gd"
## The splash pool of the water coaster (only=water_coaster), the splash boats and the log flume, with a boat in it:
## at play zoom (the park camera, zoom=N) and from the ride camera. Needs a
## window. From the repo root:
##   bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/content/pool_sheet.gd -- only=splash_boats zoom=36
## PNGs go to docs/art/trains/rides/ as <id>_pool_play.png and <id>_pool_ride.png.


func _rides() -> Array:
	var list: Array = super._rides()
	list.append(["water_coaster", FLUME])
	return list


func _run() -> void:
	var only: String = str(args.get("only", "splash_boats"))
	for t: Array in _rides():
		if str(t[0]) != only:
			continue
		park = Fx.park(MAP)
		var r: Ride = Fx.layout(park, 20, 40, 0, t[1], true, true, only)
		if r == null:
			print("CAP did not build")
			quit(1)
			return
		if r.track.trains.size() < 2:
			park.execute(TrackArea.track_trains(r.id, 2, r.track.cars))
		_gates(r)
		park.execute(RideArea.ride_test(r.id, false))
		_riders(r)
		view = ParkView.new()
		root.add_child(view)
		view.show_park(park)
		view.set_night(0.0, 0)
		var at: float = 0.0
		var mid: float = -1.0
		for seg: TrackSegment in r.track.segments:
			var piece: TrackPiece = TrackCatalog.piece(seg.piece)
			if piece != null and piece.family == "splash_pool" and mid < 0.0:
				mid = at + seg.length * 0.5
			at += seg.length
		if mid < 0.0:
			print("CAP no pool piece")
			quit(1)
			return
		var rig: CameraRig = view.camera()
		rig.reduce_motion = true
		rig.set_zoom(float(args.get("zoom", "80")))
		var focus: Vector3 = r.track.frame_at_distance(mid).origin
		rig.focus_on(focus, true)
		var lap: float = r.track.length()
		# Run until the first boat is 9 m before the pool, then ride in.
		for f: int in 20000:
			park.tick()
			if f % 4 == 0:
				view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			var gap: float = fposmod(mid - r.track.trains[0].front, lap)
			if gap < 9.0 and gap > 6.0 and r.track.trains[0].speed > 1.0:
				break
		view.ride_camera().reduce_motion = false
		print("CAP ride view ", view.start_ride_view(r.id))
		for f: int in 3000:
			park.tick()
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
			var d: float = fposmod(r.track.trains[0].front - mid, lap)
			if d > 0.3 and d < 1.2:
				break
		await _shoot("%s_pool_ride" % only)
		view.stop_ride_view()
		rig.focus_on(focus, true)
		await _frames(4, false)
		await _shoot("%s_pool_play" % only)
	quit(0)
