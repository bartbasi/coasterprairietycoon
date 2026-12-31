# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/tools/finger_house.gd"
## A twin spike shuttle built with the builder's buttons only, in a window on
## the sandbox map: the station by Build, Extras and Launch, four straights,
## Steep up to a spike, Switch end, Extras and Brakes, Flat, six straights,
## Steep up to the second spike, Finish the track, the entrance and exit by
## Build, Test, then Connect and Open on the test card, and one lap with
## guests aboard. The strip is read at each step.
## The land along row 48 is made flat first, by a command, and the game runs
## by ticks while the test and the lap run.
##     bash scripts/gpu.sh 600 --path . --script res://tests/tools/finger_shuttle.gd -- --device=phone,cover
## Exit code 0 means every check passed.


func _initialize() -> void:
	_guard = FingerGuard.new("finger shuttle")
	_out = "user://finger_shuttle/"
	_devices = PackedStringArray(["phone", "cover"])
	super._initialize()


## No house plot: the land is made flat for the shuttle instead.
func _site(_screen: UiParkScreen) -> bool:
	return true


func _house(screen: UiParkScreen, cam: CameraRig, device: String) -> void:
	var park: Park = screen.park
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var flat: bool = park.execute(LandArea.level(Rect2i(4, 46, 56, 5), gate.z)).ok
	_say(device, "land", flat, "the land along row 48 made flat")
	var center: Vector2i = Vector2i(gate.tile.x, 48)
	cam.focus_on(Vector3(center.x * World.TILE + 2.0, float(gate.z), center.y * World.TILE + 2.0), true)
	await _frames(4)
	_touches = 0
	# The coaster's card on the Build sheet (ui) is one touch.
	_touches += 1
	screen.tools.start_track("twin_spike")
	await _frames(4)
	var track: TrackTool = screen.tools.track
	var panel: UiTrackPanel = screen.track_panel
	if track == null or panel == null:
		_say(device, "builder", false, "the builder did not open")
		return
	track._station_center = center
	track.refresh()
	await _press(panel, &"build")
	_say(device, "station", not track.placing_station, "Build places the station: \"%s\"" % _line(track, 1))
	var r: Ride = track._ride()
	if r == null:
		return
	# Launch straights.
	await _extras(screen, panel, "Launch")
	_say(device, "launch chosen", str(track.selection.get("modifier", "")) == "launch", "Extras, Launch")
	for i: int in 4:
		await _press(panel, &"build")
	_say(device, "finish offered", track.context_action() == "finish" and _context_shows(panel, "Finish the track"), "the context button reads \"%s\", never Close" % _context_label(panel))
	_say(device, "first hint", _line(track, 2).begins_with("Add a spike at this end"), "\"%s\"" % _line(track, 2))
	await _press(panel, &"s2")
	await _spike(panel, track)
	_say(device, "spike A", _line(track, 2).begins_with("Now the other end"), "\"%s\"" % _line(track, 2))
	await _snap("%s_1_spike_a" % device)
	# Finish too early: it says what is missing and builds nothing.
	var undo0: int = _undo(screen)
	await _tap(panel.controls[&"context"])
	_say(device, "early finish", _undo(screen) == undo0 and not r.track.is_circuit_complete(), "Finish says the next step and does nothing")
	await _press(panel, &"switch")
	_say(device, "switched", not track.at_front, "Switch end")
	await _press(panel, &"s0")
	await _extras(screen, panel, "Brakes")
	_say(device, "brakes chosen", str(track.selection.get("modifier", "")) == "brake", "Flat, then Extras, Brakes")
	for i: int in 6:
		await _press(panel, &"build")
	await _press(panel, &"s2")
	await _spike(panel, track)
	_say(device, "ready", _line(track, 2) == "Ready: tap Finish the track.", "\"%s\"" % _line(track, 2))
	await _snap("%s_2_both_spikes" % device)
	var undo1: int = _undo(screen)
	await _tap(panel.controls[&"context"])
	await _frames(4)
	_say(device, "finished", r.track.is_circuit_complete() and _line(track, 1).begins_with("Track finished."), "Finish the track: \"%s\"" % _line(track, 1))
	_say(device, "one undo", _undo(screen) == undo1 + 1, "one undo entry for the finish")
	await _press(panel, &"build")
	await _press(panel, &"build")
	_say(device, "gates", r.entrance.x >= 0 and r.exit.x >= 0, "Build places the entrance and the exit")
	await _frames(4)
	# The Connect card that follows the gates: Connect for me.
	await _snap("%s_3a_connect_card" % device)
	var for_me: UiButton = _find(screen, func(b: UiButton) -> bool: return b.label == "Connect for me")
	var tapped: bool = for_me != null
	if tapped:
		await _frames(10)
		await _tap(for_me)
		await _frames(6)
	_say(device, "connected", tapped and int(park.rides.find_links(park, r)["join"]) != 0, "Connect for me joins the queue to the path")
	await _snap("%s_3_finished" % device)
	_say(device, "test offered", _context_label(panel) == "Test", "the context button reads \"%s\"" % _context_label(panel))
	await _tap(panel.controls[&"context"])
	# The test starts on the next tick and runs until the train is home.
	var n: int = 0
	var started: bool = false
	while n < 20 * 900:
		park.tick()
		n += 1
		started = started or r.state == Ride.State.TESTING
		if started and r.state != Ride.State.TESTING or not started and n > 200:
			break
	await _frames(8)
	_say(device, "test passed", r.test_fail.is_empty() and not r.needs_test, "the test: \"%s\" in %d ticks" % [r.test_fail, n])
	await _snap("%s_4_tested" % device)
	# The test card: Just open.
	var open_button: UiButton = _find(screen, func(b: UiButton) -> bool: return b.name == &"open_button")
	var label: String = open_button.label if open_button != null else "none"
	if open_button != null:
		await _tap(open_button)
		await _frames(6)
	_say(device, "open", r.state == Ride.State.OPEN, "the test card's %s opens it" % label)
	park.execute(ParkArea.park_open(true))
	n = 0
	while n < 20 * 1200 and r.cycles_total == 0:
		park.tick()
		n += 1
	await _frames(8)
	_say(device, "one lap", r.cycles_total > 0 and r.riders_total > 0 and r.track.hazard == TrackRide.Hazard.NONE, "one lap in %d ticks with %d riders" % [n, r.riders_total])
	await _snap("%s_5_lap" % device)
	_report.append("%s: twin spike built, finished, tested and opened in %d touches" % [device, _touches])


## Holds Build (one tap each here) until the end climbs steeply, then on up
## to the type's height limit, as a player holding Build does.
func _spike(panel: UiTrackPanel, track: TrackTool) -> void:
	for i: int in 16:
		var before: int = track._ride().track.segments.size()
		await _press(panel, &"build")
		if track._ride().track.segments.size() == before:
			break


func _press(panel: UiTrackPanel, id: StringName) -> void:
	var b: UiButton = panel.controls.get(id) as UiButton
	if b == null or not b.is_visible_in_tree():
		print("finger shuttle: no %s button" % id)
		return
	await _tap(b)
	await _frames(2)


func _extras(screen: UiParkScreen, panel: UiTrackPanel, label: String) -> void:
	await _press(panel, &"extras")
	await _frames(4)
	var chip: UiButton = _find(screen, func(b: UiButton) -> bool: return b.label == label)
	if chip == null:
		print("finger shuttle: no %s chip" % label)
		return
	await _tap(chip)
	await _frames(4)


func _labels(screen: UiParkScreen) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for c: Node in screen.find_children("*", "UiButton", true, false):
		var b: UiButton = c as UiButton
		if b.is_visible_in_tree() and not b.label.is_empty():
			out.append("%s%s" % [b.label, " (off)" if b.disabled else ""])
	return out


func _find(root: Node, want: Callable) -> UiButton:
	for child: Node in root.get_children():
		var b: UiButton = child as UiButton
		if b != null and b.is_visible_in_tree() and not b.disabled and bool(want.call(b)):
			return b
		var deeper: UiButton = _find(child, want)
		if deeper != null:
			return deeper
	return null


func _context_label(panel: UiTrackPanel) -> String:
	var c: UiButton = panel.controls.get(&"context") as UiButton
	return c.label if c != null and c.is_visible_in_tree() else ""


func _context_shows(panel: UiTrackPanel, text: String) -> bool:
	return _context_label(panel) == text


func _line(track: TrackTool, which: int) -> String:
	return str(track.readout()["line%d" % which])


func _say(device: String, what: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger shuttle: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, what, text])
	if not ok:
		_failed += 1
