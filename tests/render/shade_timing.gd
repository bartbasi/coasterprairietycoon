# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Times what the tracks' lean shadow copies (TrackView.lean_shadows) cost:
## opening a park with a 180 piece coaster, and placing and undoing a piece
## at its end, with the copies off and on. Also the dearest frame spent on
## shadow copies after each, and how long until the copy casts again.
## From the repo root:
##     BATCH_OFF=1 bash scripts/cpu.sh 300 --path . --script res://tests/render/shade_timing.gd
## Optional after "--": look=wooden_coaster (any coaster ride id),
## rounds=12, zoom=34, laps=1 (the view's own steps, OpenProfile).
## Without a window the copy is built and timed all the same.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackView = preload("res://src/render/track_view.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const MAP: int = 128
const PIECES: int = 180

var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	var def_id: String = str(args.get("look", "looping_coaster"))
	var p: Park = Fx.park(MAP, 2)
	var id: int = Fx.start(p, 30, 8, 2, 1, 6, def_id)
	if id == 0:
		print("SHADE no station for %s" % def_id)
		quit(1)
		return
	_coaster(p, id)
	var r: Ride = p.rides.ride(id)
	print("SHADE %s: %d pieces" % [def_id, r.track.segments.size()])
	for lean: bool in [false, true, false, true]:
		TrackView.lean_shadows = lean
		await _round(p, id, lean)
	quit(0)


## A serpentine of hills: rows east and west joined by half turns, until
## the track has PIECES pieces.
func _coaster(p: Park, id: int) -> void:
	var row: Array = ["straight"]
	row.append_array(Fx.hill(1))
	row.append_array(["straight", "straight", "straight"])
	var side: String = "r"
	while p.rides.ride(id).track.segments.size() < PIECES:
		var ids: Array = row.duplicate()
		ids.append_array(["curve_small_" + side, "curve_small_" + side])
		side = "l" if side == "r" else "r"
		for item: Variant in ids:
			if p.rides.ride(id).track.segments.size() >= PIECES:
				return
			var parts: PackedStringArray = str(item).split(":")
			var res: CommandResult = p.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "", 0))
			if not res.ok:
				print("SHADE stops at %d: %s %s" % [p.rides.ride(id).track.segments.size(), item, res.error])
				return


func _round(p: Park, id: int, lean: bool) -> void:
	var view: ParkView = ParkView.new()
	root.add_child(view)
	var t0: int = Time.get_ticks_usec()
	view.show_park(p)
	view.camera().set_zoom(float(args.get("zoom", "34")))
	view.update_view(0.0, p.events.drain(), 1.0 / 60.0)
	var open_ms: float = _ms(t0)
	await process_frame
	OpenProfile.clear()
	OpenProfile.on = true
	var after_open: Vector2 = await _settle(view, p)
	OpenProfile.on = false
	if args.has("laps"):
		print("SHADE settle laps ", OpenProfile.ms)
	var place: PackedFloat32Array = PackedFloat32Array()
	var undo: PackedFloat32Array = PackedFloat32Array()
	var worst: float = 0.0
	var until: float = 0.0
	var rounds: int = int(args.get("rounds", "12"))
	for i: int in rounds:
		var cmd: Dictionary = TrackBuilder.next_piece(p, id, true, TrackBuilder.target(0, 0, 0, "medium", "", ""))
		if cmd.is_empty() or not p.execute(cmd).ok:
			print("SHADE could not place a piece")
			break
		OpenProfile.clear()
		OpenProfile.on = args.has("laps")
		var t1: int = Time.get_ticks_usec()
		view.update_view(0.0, p.events.drain(), 1.0 / 60.0)
		place.append(_ms(t1))
		OpenProfile.on = false
		if args.has("laps") and i == 0:
			print("SHADE place laps ", OpenProfile.ms)
		await process_frame
		var s: Vector2 = await _settle(view, p)
		worst = maxf(worst, s.x)
		until = maxf(until, s.y)
		p.execute(TrackArea.track_remove_last(id, true))
		var t2: int = Time.get_ticks_usec()
		view.update_view(0.0, p.events.drain(), 1.0 / 60.0)
		undo.append(_ms(t2))
		await process_frame
		s = await _settle(view, p)
		worst = maxf(worst, s.x)
		until = maxf(until, s.y)
	print("SHADE lean=%s open_ms=%.1f then worst_frame_ms=%.2f cast_after_ms=%.0f | place mean %.2f max %.2f | undo mean %.2f max %.2f | later worst_frame_ms=%.2f cast_after_ms=%.0f | shadow_tris=%d" % [
		str(lean), open_ms, after_open.x, after_open.y, _mean(place), _max(place), _mean(undo), _max(undo), worst, until, _shadow_tris(view, id)])
	view.queue_free()
	await process_frame


## Runs frames until no shadow copy is waiting (at most 600). Returns the
## dearest frame's view time and the time until the copy was cast, ms.
func _settle(view: ParkView, p: Park) -> Vector2:
	var t0: int = Time.get_ticks_usec()
	var worst: float = 0.0
	for f: int in 600:
		var t: int = Time.get_ticks_usec()
		view.update_view(0.0, p.events.drain(), 1.0 / 60.0)
		worst = maxf(worst, _ms(t))
		if (view.tracks as TrackView)._shade_queue.is_empty():
			break
		await process_frame
	return Vector2(worst, _ms(t0))


func _shadow_tris(view: ParkView, id: int) -> int:
	var m: ArrayMesh = (view.tracks as TrackView).lean_shadow_of(id)
	if m == null:
		return 0
	var n: int = 0
	for s: int in m.get_surface_count():
		n += m.surface_get_array_len(s) / 3
	return n


func _ms(t: int) -> float:
	return float(Time.get_ticks_usec() - t) / 1000.0


func _mean(a: PackedFloat32Array) -> float:
	var s: float = 0.0
	for x: float in a:
		s += x
	return s / float(maxi(1, a.size()))


func _max(a: PackedFloat32Array) -> float:
	var m: float = 0.0
	for x: float in a:
		m = maxf(m, x)
	return m
