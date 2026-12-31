# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/tools/finger_house.gd"
## Cut out by finger (UX 4.18), in a window on the real park screen: a
## coaster on the ground and one with a loop, each built by commands, then in
## the builder Cut out, a tap on the first piece, a tap on the last, Cut out,
## Close circuit and Build, and the strip read at each step.
## The piece card's "Cut out from here to..." and the strip's Cut out button
## are pressed by finger, and counted.
##     bash scripts/gpu.sh 300 --path . --script res://tests/tools/finger_cut.gd -- --device=phone,cover
## Exit code 0 means every check passed.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const U_TURN: Array = ["curve_small_r", "curve_small_r"]


## The text size in percent: --text=200 runs the same cut at large text.
var _text: int = 100


func _initialize() -> void:
	_guard = FingerGuard.new("finger cut")
	_out = "user://finger_cut/"
	_devices = PackedStringArray(["phone", "cover"])
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--text="):
			_text = clampi(int(arg.trim_prefix("--text=")), 100, 200)
	if _text != 100:
		_out = "user://finger_cut_t%d/" % _text
	super._initialize()


func _device(device: String, size: Vector2i) -> void:
	UiSettings.text_percent = _text
	UiSettings.apply_scale()
	await super._device(device, size)


## No house plot: the coasters find their own ground.
func _site(_screen: UiParkScreen) -> bool:
	return true


func _house(screen: UiParkScreen, cam: CameraRig, device: String) -> void:
	var park: Park = screen.park
	var flat: Ride = _build(park, func(id: int) -> bool: return _pieces(park, id, Fx.times("straight", 4) + U_TURN + Fx.times("straight", 7) + U_TURN))
	_say(device, "ground coaster", flat != null, "a closed coaster on the ground")
	if flat != null:
		await _cut(screen, cam, device, flat, "ground", 6, 8)
	var looped: Ride = _build(park, func(id: int) -> bool: return _loop_layout(park, id), true)
	_say(device, "loop coaster", looped != null, "a closed coaster with a loop")
	if looped != null:
		var at: int = _loop_index(looped)
		# The span: the loop and the piece after it.
		await _cut(screen, cam, device, looped, "loop", at, mini(at + 1, looped.track.segments.size() - 1))


func _cut(screen: UiParkScreen, cam: CameraRig, device: String, ride: Ride, name: String, first: int, last: int) -> void:
	var park: Park = screen.park
	var before: int = ride.track.segments.size()
	screen.tools.edit_track(ride.id)
	await _frames(4)
	var track: TrackTool = screen.tools.track
	if track == null:
		_say(device, name + " builder", false, "the builder did not open")
		return
	screen.tools.follow = false
	var mid: Vector3 = _segment_point(ride, (first + last) / 2)
	cam.focus_on(mid, true)
	for i: int in 60:
		await process_frame
		if not cam.is_moving():
			break
	await _frames(3)
	_touches = 0
	var panel: UiTrackPanel = screen.track_panel
	var at1: Vector2 = cam.to_screen(_segment_point(ride, first))
	print("finger cut: %s first piece %d at %s on screen %s, pick %s" % [name, first, str(_segment_point(ride, first)), str(at1), str(screen.tools.pick_at(at1))])
	# A closed coaster with no gates yet takes a tap on track for the gate spot, so
	# Cut out starts from the Extras tray: two touches, then the pieces.
	var extras: UiButton = panel.controls.get(&"extras") as UiButton
	_say(device, name + " extras", extras != null and extras.is_visible_in_tree() and not extras.disabled, "the Extras button is on")
	if extras == null or not extras.is_visible_in_tree():
		screen.tools.close_tool()
		return
	_touches += 1
	await _tap(extras)
	await _frames(3)
	var cut_start: UiButton = panel.find_child("CutOut", true, false) as UiButton
	_say(device, name + " tray", cut_start != null and cut_start.is_visible_in_tree(), "the tray has Cut out")
	if cut_start == null or not cut_start.is_visible_in_tree():
		screen.tools.close_tool()
		return
	_touches += 1
	await _tap(cut_start)
	await _frames(3)
	_say(device, name + " mode", track.cutting(), "Cut out is on")
	await _snap("%s_%s_0_start" % [device, name])
	_touches += 1
	await _tap_at(at1)
	var picked: String = str(track.readout()["line1"])
	await _tap_at(cam.to_screen(_segment_point(ride, last)))
	var span: Vector2i = track.cut_span()
	var line: String = str(track.readout()["line1"])
	_say(device, name + " span", span == Vector2i(mini(first, last), maxi(first, last)), "two taps choose pieces %d to %d (%s); after the first: \"%s\"" % [first, last, str(span), picked])
	_say(device, name + " words", line.contains("refund $") and line.ends_with("Tap Cut out."), "\"%s\"" % line)
	await _snap("%s_%s_1_span" % [device, name])
	# The strip's Cut out button: one touch.
	var cut_button: UiButton = panel.controls.get(&"build") as UiButton
	_say(device, name + " button", cut_button != null and cut_button.label == "Cut out" and not cut_button.disabled and cut_button.sub_label.contains("piece"), "the button says Cut out and the count: \"%s %s\"" % [cut_button.label, cut_button.sub_label])
	_touches += 1
	await _tap(cut_button)
	await _frames(4)
	var cut: int = before - ride.track.segments.size()
	_say(device, name + " cut", cut == span.y - span.x + 1 and ride.track.loose_count > 0, "Cut out takes %d pieces and leaves a gap (loose %d): \"%s\"" % [cut, ride.track.loose_count, str(track.readout()["line2"])])
	_say(device, name + " near end", track.at_front and not track.can_switch_end(), "the build point at the near end, Switch end hidden")
	await _snap("%s_%s_2_gap" % [device, name])
	# Close circuit, then Build lays the route.
	var context: UiButton = panel.controls.get(&"context") as UiButton
	if context == null or not context.is_visible_in_tree():
		_say(device, name + " close", false, "no Close circuit button: \"%s\"" % str(track.readout()["line1"]))
		screen.tools.close_tool()
		return
	await _tap(context)
	# Wait on the tool's own state, not on a time: the search is done and the
	# route is on show (Build is on, the strip says "Route") before Build is tapped.
	var build: UiButton = panel.controls.get(&"build") as UiButton
	var waited: int = 0
	while waited < 900:
		await process_frame
		waited += 1
		if waited > 2 and not bool(track.get("_searching")) and build != null and not build.disabled and str(track.readout()["line1"]).begins_with("Route"):
			break
	_say(device, name + " route", build != null and not build.disabled, "the route is on show after %d frames: \"%s\"" % [waited, str(track.readout()["line1"])])
	if build != null and not build.disabled:
		await _tap(build)
	# Then wait for the circuit to close, again on the state.
	waited = 0
	while waited < 300 and not ride.track.is_circuit_complete():
		await process_frame
		waited += 1
	await _frames(4)
	var said: String = str(track.readout()["line1"])
	_say(device, name + " joined", cut > 0 and ride.track.is_circuit_complete() and ride.track.loose_count == 0, "Close circuit and Build join the gap: \"%s\"" % said)
	_say(device, name + " closed words", said.begins_with("Circuit closed."), "\"%s\"" % said)
	await _snap("%s_%s_3_joined" % [device, name])
	_report.append("%s %s: cut %d pieces and joined again in %d touches" % [device, name, cut, _touches])
	screen.tools.close_tool()
	await _frames(2)


## Tries station spots on a grid until the whole layout builds and closes in
## the open air. With level, the land round the spot is made flat first (the
## sandbox map is hilly, and a loop needs room).
func _build(park: Park, lay: Callable, level: bool = false) -> Ride:
	for y: int in range(10, 52, 3):
		for x: int in range(6, 40, 3):
			var z: int = park.world.tile_top(Vector2i(x, y))
			if level and not park.execute(LandArea.level(Rect2i(x - 2, y - 10, 24, 14), z)).ok:
				continue
			var id: int = Fx.start(park, x, y, z, 1, 3, "looping_coaster")
			if id == 0:
				continue
			if bool(lay.call(id)) and park.rides.ride(id).track.is_circuit_complete() and _in_open_air(park, park.rides.ride(id)):
				return park.rides.ride(id)
			park.execute(RideArea.ride_demolish(id))
	return null


## True when no box of the pieces the finger taps (all of them on the ground
## coaster, the loop and the piece after it on the other) is under the ground.
func _in_open_air(park: Park, ride: Ride) -> bool:
	var at: int = _loop_index(ride)
	var looped: bool = TrackCatalog.piece(ride.track.segments[at].piece).element == "vertical_loop"
	for k: int in ride.track.segments.size():
		if looped and k != at and k != at + 1:
			continue
		for box: Array in ride.track.segments[k].boxes:
			if Underground.box_state(park.world, box) != Underground.SURFACE:
				return false
	return true


func _pieces(park: Park, id: int, ids: Array) -> bool:
	for piece: Variant in ids:
		if not park.execute(TrackArea.track_build(id, true, str(piece))).ok:
			return false
	return true


var _why: String = ""


func _loop_layout(park: Park, id: int) -> bool:
	# A lift and a drop back to the station's height, then the loop.
	for piece: Variant in Fx.hill(4) + ["straight"]:
		var parts: PackedStringArray = str(piece).split(":")
		var res: CommandResult = park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else ""))
		if not res.ok:
			_why = "%s: %s" % [piece, res.error]
			return false
	var loop: String = Fx.build(park, id, 1, 0, 0, "medium", "vertical_loop")
	if loop.is_empty() or loop.begins_with("!"):
		_why = "loop: " + loop
		return false
	var route: Dictionary = TrackBuilder.close_circuit(park, id)
	if route.is_empty():
		_why = "no closing route"
		return false
	var res: CommandResult = park.execute(route)
	_why = "route: " + res.error
	return res.ok


func _loop_index(ride: Ride) -> int:
	for k: int in ride.track.segments.size():
		var p: TrackPiece = TrackCatalog.piece(ride.track.segments[k].piece)
		if p != null and p.element == "vertical_loop":
			return k
	return ride.track.segments.size() / 2


func _segment_point(ride: Ride, k: int) -> Vector3:
	var seg: TrackSegment = ride.track.segments[k]
	return seg.position_at(seg.length * 0.5)


func _say(device: String, what: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger cut: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, what, text])
	if not ok:
		_failed += 1
