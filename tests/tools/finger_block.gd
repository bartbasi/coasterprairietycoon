# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/tools/finger_house.gd"
## The short block brake's words, in a window on the sandbox map: a coaster
## with a block brake one tile long (test_track_short_block.layout), its test
## run by ticks, then the builder's strip, and the ride's page with the hard
## stop warning. hard_stop_g is set by hand for the page's picture: the run
## sets it only once two trains meet at the block.
##     bash scripts/gpu.sh 400 --path . --script res://tests/tools/finger_block.gd -- --device=phone,cover
## Exit code 0 means every check passed.

const Short: GDScript = preload("res://tests/tools/test_track_short_block.gd")


func _initialize() -> void:
	_guard = FingerGuard.new("finger block")
	_out = "user://finger_block/"
	_devices = PackedStringArray(["phone", "cover"])
	super._initialize()


func _site(_screen: UiParkScreen) -> bool:
	return true


func _house(screen: UiParkScreen, cam: CameraRig, device: String) -> void:
	var park: Park = screen.park
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var level: CommandResult = park.execute(LandArea.level(Rect2i(2, 22, 60, 26), gate.z))
	print("finger block: land %s" % ("made flat" if level.ok else level.error))
	var r: Ride = null
	for y: int in range(28, 44, 3):
		for x: int in [34, 30, 38, 26]:
			if r == null:
				r = Short.layout(park, 1, x, y, gate.z)
				if r == null:
					for id: int in park.rides.ids.duplicate():
						park.execute(RideArea.ride_demolish(id))
	_say(device, "layout", r != null, "a coaster with a block brake one tile long")
	if r == null:
		return
	Short.run_test(park, r)
	_say(device, "test", r.test_fail.is_empty() and not r.track.short_blocks().is_empty(), "the test passes and names the short block")
	screen.tools.edit_track(r.id)
	await _frames(4)
	var track: TrackTool = screen.tools.track
	if track.gates != null and track.gates.pending():
		track.build()
		track.build()
		await _frames(4)
	# Cards that follow the gates (Connect) are put away.
	for c: Node in screen.find_children("*", "UiConfirm", true, false):
		c.queue_free()
	screen.tools.follow = false
	var seg: TrackSegment = r.track.segments[int(r.track.short_blocks()[0]["segment"])]
	cam.focus_on(seg.position_at(0.0), true)
	await _frames(6)
	var line2: String = str(track.readout()["line2"])
	_say(device, "strip", line2.begins_with("This block is too short to stop a train at ") and line2.ends_with(" km/h. Make it longer or slow the train first."), "\"%s\"" % line2)
	await _snap("%s_1_strip" % device)
	screen.tools.close_tool()
	await _frames(4)
	r.track.hard_stop_g = 2.94
	screen.open_panel("ride", r.id)
	await _frames(8)
	var found: bool = false
	for c: Node in screen.find_children("*", "Label", true, false):
		if (c as Label).is_visible_in_tree() and (c as Label).text.contains("A block brake stops trains hard (2.9 g). Make it longer."):
			found = true
	_say(device, "page", found, "the ride's page shows the hard stop warning")
	await _snap("%s_2_page" % device)


func _say(device: String, what: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger block: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, what, text])
	if not ok:
		_failed += 1
