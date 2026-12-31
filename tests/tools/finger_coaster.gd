# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/tools/finger_clover.gd"
## The first coaster on a fresh Clover Meadow, by finger, the way a new player
## does it. Needs a window:
##     bash scripts/gpu.sh 900 --path . --script res://tests/tools/finger_coaster.gd
## Options after "--": --device=cover,fold --ways=design,pieces,track,full,hill --taps --shots
## track: station to a closed circuit only. With --upto=drop it stops after the
## drop; with --from=turn the first half is built by commands and the finger
## starts at the turn. Each half is short enough for gpu.sh's quick place.
## Ways: design places a built-in design from the Build list, then takes the
## main button of every card, panel and line until guests ride. pieces builds
## one piece by piece with the track panel: station, a climb with the lift, a
## turn at the top, a drop, a turn home, Close circuit, then the same cards.
## A way passes when the coaster is open and has had riders. It counts the
## touches from the first Build, lists dead taps, and prints "no prompt" at
## every touch the bot made without anything on screen naming it, so the
## places where nothing says what comes next show.
## full builds a coaster of about 25 pieces the way the reference ride goes
## (station, lift, drop, turn, loop, brakes, Close circuit, test, entrance
## and exit, queue, price, open) and counts the touches of each part, the
## seconds a finger held a repeating button, and every Build where the end
## of the track was off screen or under a control. hill does full, then
## changes a hill in the middle of the finished track (close the ride, Edit
## track, take the track back to there, build the new hill, close, test,
## open). Holding Build lays a run of pieces; --taps taps it once per piece
## instead, as a player who never found the hold.

## The coaster type the park offers.
const COASTER: String = "looping_coaster"
## Meters of climb on the lift.
const CLIMB_M: int = 10

var _no_prompt: PackedStringArray = PackedStringArray()
## Per part: [name, touches, ms held on repeating buttons, Builds].
var _parts: Array[Array] = []
var _part: String = ""
var _part_touches: int = 0
var _part_held: int = 0
var _part_builds: int = 0
var _held_ms: int = 0
var _builds: int = 0
## Parts named by what is tapped, while the game's cards lead (test to open).
var _auto_parts: bool = false
var _taps_only: bool = false
## Builds where the end of the track sat off screen or under a control.
var _end_hidden: PackedStringArray = PackedStringArray()
var _ends_seen: int = 0
var _refusals: PackedStringArray = PackedStringArray()


## When this device and way started, for the time notes.
var _play_ms: int = 0


## The value of a "--name=value" option after "--", or "".
func _arg(prefix: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return ""


func _run() -> void:
	if _ways == PackedStringArray(["cards", "hints"]):
		_ways = PackedStringArray(["design", "pieces"])
	_taps_only = OS.get_cmdline_user_args().has("--taps")
	_guard = FingerGuard.new("coaster finger")
	await super._run()


func _say(ok: bool, text: String) -> void:
	_guard.step()
	print("coaster finger: %s %s %s: %s" % ["ok  " if ok else "FAIL", _device, _way, text])
	if not ok:
		_failed += 1


func _note(text: String) -> void:
	print("coaster finger: .... %s %s: %s" % [_device, _way, text])


func _play(device: String, way: String) -> void:
	_device = device
	_way = way
	_touches = 0
	_counting = false
	_to_first_rider = -1
	_to_first_open = -1
	_dead = PackedStringArray()
	_said = PackedStringArray()
	_hints_seen = PackedStringArray()
	_no_prompt = PackedStringArray()
	_stand_in = 0
	_watch = NextStepWatch.new()
	_play_ms = Time.get_ticks_msec()
	await _open_device(device)
	var screen: UiParkScreen = await _open_clover()
	_note("the park open after %.0f s" % ((Time.get_ticks_msec() - _play_ms) / 1000.0))
	if screen == null:
		_say(false, "Clover Meadow did not open")
		await _close_device()
		return
	_counting = true
	_touches = 0
	var ride_id: int = 0
	_parts.clear()
	_part = ""
	_held_ms = 0
	_builds = 0
	_end_hidden = PackedStringArray()
	_ends_seen = 0
	_refusals = PackedStringArray()
	_auto_parts = false
	if way == "track":
		# The short way, for the quick place in scripts/gpu.sh: station to a
		# closed circuit, no test and no riders.
		var t0_ms: int = _play_ms
		var id: int = await _full_track(screen)
		var r: Ride = screen.park.rides.ride(id) if id != 0 else null
		if _arg("--upto=") != "drop":
			_say(r != null and r.track != null and r.track.is_circuit_complete(), "the track closed")
		_parts_report("a coaster track by pieces%s, %.0f s" % [", taps only" if _taps_only else "", (Time.get_ticks_msec() - t0_ms) / 1000.0])
		await _close_device()
		return
	if way == "full" or way == "hill":
		await _full_and_hill(screen, way == "hill")
		await _close_device()
		return
	if way == "design":
		ride_id = await _place_design(screen)
	else:
		ride_id = await _build_by_pieces(screen)
	var ride: Ride = screen.park.rides.ride(ride_id) if ride_id != 0 else null
	if ride == null:
		_say(false, "no coaster was built")
		await _report_coaster(screen, null)
		await _close_device()
		return
	_note("%d touches to a built coaster (%s)" % [_touches, "closed" if ride.track != null and ride.track.is_circuit_complete() else "open ended"])
	await _until_riders(screen, ride)
	await _report_coaster(screen, ride)
	await _close_device()


func _report_coaster(screen: UiParkScreen, ride: Ride) -> void:
	var p: Park = screen.park
	var ok: bool = ride != null and ride.state == Ride.State.OPEN and ride.riders_total > 0
	_say(ok, "the coaster: %s at %s game time" % [_ride_line(p), _clock(p)])
	if _to_first_rider >= 0:
		_say(true, "%d touches from the first Build to the first rider" % _to_first_rider)
	_note("hints in order: %s" % " | ".join(_hints_seen))
	if _stand_in > 0:
		_note("the next step line is not on screen yet (ui-dev): the bot did what its button does %d times" % _stand_in)
	for d: String in _dead:
		_note("dead tap: %s" % d)
	for n: String in _no_prompt:
		_note("no prompt: %s" % n)
	await _snap("9_end")


## A touch the player had to think of alone: logs what the screen said then.
func _alone(screen: UiParkScreen, what: String) -> void:
	var strip: String = str(screen.tools.info().get("text", ""))
	_no_prompt.append("%s (the strip said: %s)" % [what, strip])


# A built-in design ----------------------------------------------------------

func _place_design(screen: UiParkScreen) -> int:
	await _tap(screen.hud.buttons[&"build"], "Build")
	var sheet: Control = _top(screen)
	if sheet == null:
		_say(false, "Build opened nothing")
		return 0
	await _snap("1_build")
	var chip: UiButton = _labelled(sheet, UiBuildSheet.READY)
	if chip == null:
		_say(false, "the Build list has no Ready made chip")
		return 0
	_alone(screen, "the Ready made chip: nothing points at it")
	await _tap(chip, "Ready made")
	await _frames(4)
	var go: UiButton = null
	for b: UiButton in _buttons(sheet):
		if b.label.begins_with("Place") and not b.disabled and b.is_visible_in_tree():
			go = b
			break
	if go == null:
		_say(false, "no design this park can place")
		return 0
	# The list scrolls: the player swipes down to it, past the ones this park
	# can't build.
	var locked: int = 0
	for b: UiButton in _buttons(sheet):
		if b == go:
			break
		if b.label.begins_with("Place") and b.disabled:
			locked += 1
	await _swipe_into_view(screen, go, "swipe down the Ready made list past %d designs this park can't build" % locked)
	await _snap("2_designs")
	await _tap(go, "Place the design")
	await _frames(8)
	if screen.tools.tool_name() != "place_design":
		_say(false, "the design ghost did not show (tool %s)" % screen.tools.tool_name())
		return 0
	var before: PackedInt32Array = screen.park.rides.ids.duplicate()
	for attempt: int in 12:
		var info: Dictionary = screen.tools.info()
		if bool(info.get("can_confirm", false)) and bool(info.get("ok", false)):
			break
		# The ghost does not fit where it stands: the player drags it elsewhere.
		_alone(screen, "move the design ghost")
		var spot: Vector2i = _open_ground(screen.park, 8 + attempt)
		await _touch_tap(await _aim(screen, spot), "a spot for the design")
	await _snap("3_ghost")
	await _tap(screen.tool_bar.confirm_button, "Place the coaster")
	await _frames(10)
	for id: int in screen.park.rides.ids:
		if not before.has(id):
			return id
	_say(false, "Place did not build the design: %s" % str(screen.tools.info().get("text", "")))
	return 0


## One swipe, when the control is not wholly inside the list that holds it.
func _swipe_into_view(screen: UiParkScreen, control: Control, what: String) -> void:
	var scroller: ScrollContainer = _scroller_of(control)
	if scroller == null or scroller.get_global_rect().encloses(control.get_global_rect()):
		return
	var k: float = UiScale.k
	var c: Rect2 = control.get_global_rect()
	var l: Rect2 = scroller.get_global_rect()
	_note("%s: %s at (%.0f, %.0f) %.0f x %.0f dp runs past the list %s, whose bottom is at %.0f dp" % [what, control.name,
		c.position.x / k, c.position.y / k, c.size.x / k, c.size.y / k, scroller.name, l.end.y / k])
	scroller.ensure_control_visible(control)
	_touches += 1
	await _frames(4)
	_alone(screen, what)


func _scroller_of(node: Node) -> ScrollContainer:
	var at: Node = node.get_parent()
	while at != null:
		if at is ScrollContainer:
			return at as ScrollContainer
		at = at.get_parent()
	return null


## Open grass some way from the gate, a different ring each try.
func _open_ground(park: Park, ring: int) -> Vector2i:
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var c: Vector2i = gate.tile if gate != null else Vector2i(park.world.width / 2, park.world.height / 2)
	for dy: int in range(-ring, ring + 1):
		for dx: int in range(-ring, ring + 1):
			if maxi(absi(dx), absi(dy)) != ring:
				continue
			var t: Vector2i = c + Vector2i(dx, dy)
			if park.world.in_map(t) and park.world.is_owned(t) and park.world.paths.nodes_at(t).is_empty():
				return t
	return c


# Piece by piece -------------------------------------------------------------

func _build_by_pieces(screen: UiParkScreen) -> int:
	var park: Park = screen.park
	screen.tools.notice.connect(func(text: String, _good: bool) -> void: _note("notice: %s" % text))
	await _tap(screen.hud.buttons[&"build"], "Build")
	var sheet: Control = _top(screen)
	if sheet == null:
		_say(false, "Build opened nothing")
		return 0
	var chip: UiButton = _labelled(sheet, "Coasters")
	if chip != null and not chip.active:
		await _tap(chip, "Coasters")
	var go: UiButton = null
	for card: Node in sheet.find_children("*", "", true, false):
		if card.has_meta(&"coaster_id") and str(card.get_meta(&"coaster_id")) == COASTER:
			for b: UiButton in _buttons(card):
				if b.label == "New track" and not b.disabled:
					go = b
	if go == null:
		_say(false, "no New track button for %s" % COASTER)
		return 0
	# At large text the card's button sits below the list's edge: the player
	# swipes it up into view first.
	await _swipe_into_view(screen, go, "swipe the Coasters list up to New track")
	await _snap("1_coasters")
	await _tap(go, "New track")
	await _frames(8)
	var track: TrackTool = screen.tools.track
	if track == null or not track.placing_station:
		_say(false, "the station ghost did not show")
		return 0
	var c: Dictionary = screen.track_panel.controls
	# The station: where the coaster has room ahead and to the right, on the
	# park's own open land. A player looks for such a place; the bot reads it.
	var spot: Dictionary = _station_spot(park)
	if spot.is_empty():
		_say(false, "no room for a coaster near the gate")
		return 0
	var guard_dir: int = 0
	while track.station_dir() != int(spot["dir"]) and guard_dir < 4:
		await _tap(c[&"t1"], "turn the station")
		guard_dir += 1
	if guard_dir > 0:
		_alone(screen, "turn the station to face open land (%d taps)" % guard_dir)
	await _touch_tap(await _aim(screen, spot["tile"]), "a spot for the station")
	_note("station spot %s facing %d; the ghost covers %s" % [str(spot["tile"]), int(spot["dir"]), str(track.station_tiles())])
	if not bool(track.info().get("ok", false)):
		_note("the station ghost is refused: %s" % str(track.info().get("text", "")))
	await _snap("2_station")
	await _tap(c[&"build"], "Build station")
	if track.placing_station:
		_say(false, "the station: %s" % str(track.info().get("text", "")))
		return 0
	var ride: Ride = park.rides.ride(track.ride_id)
	_note("station built: the strip says %s" % str(track.info().get("text", "")))
	# One straight out of the station.
	await _piece(screen, c, &"s0", &"t0", "a straight out of the station")
	# The climb, on the lift.
	_alone(screen, "climb: Up")
	await _tap(c[&"s1"], "Up")
	if not _lift_on(track):
		_alone(screen, "the lift")
		await _tap(c[&"lift"], "Lift")
	var guard: int = 0
	while _end_z(ride) < ride.track.station_z + CLIMB_M and guard < 10:
		await _build(screen, c, "climb")
		guard += 1
	await _snap("3_climb")
	# A first-timer turns the chain off once it looks high enough, then picks
	# Flat. The strip says when that leaves the chain short of the top.
	if _lift_on(track):
		await _tap(c[&"lift"], "Lift off")
	await _tap(c[&"s0"], "Flat")
	await _tap(c[&"t0"], "Straight")
	await _frames(4)
	if str(track.readout().get("warning", "")) == TrackTool.LIFT_SHORT:
		_note("the strip said: %s" % TrackTool.LIFT_SHORT)
		await _tap(c[&"lift"], "Lift on again")
	await _build(screen, c, "level at the top")
	# Turn round at the top.
	_alone(screen, "turn at the top")
	await _tap(c[&"t1"], "Right")
	guard = 0
	while not Tutorial.turned_back(ride) and guard < 8:
		await _build(screen, c, "turn")
		guard += 1
	await _tap(c[&"t0"], "Straight")
	# The drop.
	_alone(screen, "the drop: Down")
	await _tap(c[&"s-1"], "Down")
	guard = 0
	# Down to a little above the station: the ground is seldom flat.
	while _end_z(ride) > ride.track.station_z + 6 and guard < 12:
		await _build(screen, c, "drop")
		guard += 1
	await _tap(c[&"s0"], "Level")
	await _snap("4_drop")
	# The builder offers to find the way home as soon as the ends are near.
	await _frames(4)
	if track.context_action() == "close":
		if await _close_by_route(screen, c, track):
			_say(ride.track.is_circuit_complete(), "the circuit closed: %s" % str(track.info().get("text", "")))
			return ride.id
		# The strip said the way home is too rough: the player takes the
		# track on past the station, so the turn home has room to be wide.
		await _build(screen, c, "level out")
		var back: Vector2i = ride.track.segments[0].tile_in
		var ahead: Vector2i = World.DIRS[ride.track.station_dir]
		guard = 0
		while guard < 12:
			var e: Vector2i = ride.track.end_state(true)["tile"]
			if -((e - back).x * ahead.x + (e - back).y * ahead.y) >= 2:
				break
			await _build(screen, c, "on past the station")
			guard += 1
	# Turn home and close.
	_alone(screen, "turn home")
	await _tap(c[&"t1"], "Right")
	guard = 0
	var backed: int = 0
	while int(ride.track.end_state(true)["dir"]) != ride.track.station_dir and guard < 8:
		if not bool(track.info().get("ok", false)) and not str(track.info().get("text", "")).contains("ground"):
			# Not your land, or its own track: the turn ends here and the
			# builder's way home does the rest.
			_note("turn home stops: %s" % str(track.info().get("text", "")))
			break
		if not bool(track.info().get("ok", false)) and backed < 3:
			# "The ground is in the way here. Go a little higher.": the player
			# undoes the last piece down and turns from there.
			_note("turn home refused: %s. Undo the last piece down." % str(track.info().get("text", "")))
			await _tap(c[&"undo"], "Undo")
			await _tap(c[&"t1"], "Right")
			backed += 1
			continue
		await _build(screen, c, "turn home")
		guard += 1
	await _tap(c[&"t0"], "Straight")
	guard = 0
	while track.context_action() != "close" and not ride.track.is_circuit_complete() and guard < 10:
		await _build(screen, c, "toward the station")
		guard += 1
	if track.context_action() == "close" and not await _close_by_route(screen, c, track):
		# Still rough: build it anyway, as a player would, and see the test.
		await _tap(c[&"context"], "Close circuit")
		var until: int = Time.get_ticks_msec() + 8000
		while Time.get_ticks_msec() < until and not track.build_label().begins_with("Build "):
			await _frames(2)
		await _tap(c[&"build"], track.build_label())
	_say(ride.track.is_circuit_complete(), "the circuit closed: %s" % str(track.info().get("text", "")))
	return ride.id


## Taps Close circuit and builds the way home it finds. When the strip says
## that way rides too rough, the player takes it back (the context button
## turns into Cancel) and returns false.
func _close_by_route(screen: UiParkScreen, c: Dictionary, track: TrackTool) -> bool:
	await _snap("5_close_offered")
	await _tap(c[&"context"], "Close circuit")
	var until: int = Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < until and not track.build_label().begins_with("Build "):
		await _frames(2)
	_note("the route: %s (%s)" % [track.build_label(), str(track.info().get("text", ""))])
	var warning: String = str(track.readout().get("warning", ""))
	if warning in [TrackTool.ROUTE_SHARP, TrackTool.ROUTE_DIP, TrackTool.ROUTE_STALL]:
		_note("the strip said: %s" % warning)
		await _snap("5_route_rough")
		await _tap(c[&"context"], "Cancel the way home")
		return false
	await _tap(c[&"build"], track.build_label())
	return true


## A tile and a direction with a box of open, owned land: 8 tiles behind to 16
## ahead, and 8 to the right, where the loop turns.
func _station_spot(park: Park, ahead: int = 16, side: int = 8) -> Dictionary:
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var c: Vector2i = gate.tile if gate != null else Vector2i(park.world.width / 2, park.world.height / 2)
	for ring: int in range(4, 26):
		for dy: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var t: Vector2i = c + Vector2i(dx, dy)
				for d: int in 4:
					if _room(park, t, d, ahead, side):
						return {"tile": t, "dir": d}
	return {}


func _room(park: Park, t: Vector2i, d: int, ahead: int = 16, side: int = 8) -> bool:
	var w: World = park.world
	var fwd: Vector2i = World.DIRS[d]
	var right: Vector2i = World.DIRS[(d + 1) % 4]
	var z: int = w.ground_piece(t).x
	for a: int in range(-8, ahead + 1):
		for b: int in range(-1, side + 1):
			var at: Vector2i = t + fwd * a + right * b
			if not w.in_map(at) or not w.is_owned(at) or not w.paths.nodes_at(at).is_empty():
				return false
			var g: Vector2i = w.ground_piece(at)
			if g.y != -1 or absi(g.x - z) > 2 or not w.is_clear(at, g.x, g.x + 4):
				return false
	return true


func _lift_on(track: TrackTool) -> bool:
	return str(track.selection.get("modifier", "")) == "lift"


func _end_z(ride: Ride) -> int:
	return int(ride.track.end_state(true)["z"])


func _piece(screen: UiParkScreen, c: Dictionary, slope: StringName, turn: StringName, what: String) -> void:
	await _tap(c[slope], str(slope))
	await _tap(c[turn], str(turn))
	await _build(screen, c, what)


func _build(screen: UiParkScreen, c: Dictionary, what: String) -> void:
	var track: TrackTool = screen.tools.track
	var ok: bool = bool(track.info().get("ok", false))
	if not ok:
		_note("refused at %s: %s" % [what, str(track.info().get("text", ""))])
	await _tap(c[&"build"], "Build (%s)" % what)
	if OS.get_environment("COASTER_DEBUG") == "1":
		var r: Ride = screen.park.rides.ride(track.ride_id)
		var names: PackedStringArray = PackedStringArray()
		for seg: TrackSegment in r.track.segments:
			names.append(seg.piece)
		print("debug: %s -> %s, end %s, front %s" % [what, " ".join(names), str(r.track.end_state(true)), str(track.at_front)])


# Until guests ride ----------------------------------------------------------

## Takes the main button of whatever the game offers: a card, the test card,
## the builder's context button, the gate tool, then the next step line.
func _until_riders(screen: UiParkScreen, ride: Ride) -> void:
	var park: Park = screen.park
	if ride.track != null and not ride.track.is_circuit_complete():
		_say(false, "the track is not closed, so nothing more can happen")
		return
	var began: int = Time.get_ticks_msec()
	var last: String = ""
	while Time.get_ticks_msec() - began < LIMIT_S * 1000.0:
		_note_rider(park)
		if ride.state == Ride.State.OPEN and ride.riders_total > 0:
			return
		var now: String = "state %d, tested %s, link %s, tool %s" % [ride.state, ride.excitement >= 0, RideLink.problem(park, ride), screen.tools.tool_name()]
		if now != last:
			_note(now)
			last = now
		var top: Control = _top(screen)
		if top != null:
			await _answer(screen, top)
			continue
		if ride.state == Ride.State.OPEN and screen.tools.tool_name().is_empty():
			# Open: the player waits for the first train of guests.
			await _let_time_run(screen)
			continue
		var card: Control = _test_card(screen)
		if card != null:
			await _take_test_card(screen, card)
			continue
		var track: TrackTool = screen.tools.track
		if screen.tools.tool_name() == "track" and track != null:
			if track.gates != null and track.gates.pending():
				await _tap(screen.track_panel.controls[&"build"], track.build_label())
				continue
			if track.context_action() == "repair":
				await _tap(screen.track_panel.controls[&"context"], track.context_label())
				await _let_time_run(screen)
				continue
			if track.context_action() == "test" and not ride.test_fail.is_empty():
				# The same test again fails the same way, and no one tap fixes it.
				_say(false, "the test failed and nothing offers a fix: %s" % ride.test_fail)
				await _snap("test_failed_no_fix")
				return
			if track.context_action() == "test" and ride.excitement < 0:
				await _tap(screen.track_panel.controls[&"context"], "Test")
				await _let_time_run(screen)
				continue
			if track.context_action() == "stop_test" or ride.state == Ride.State.TESTING:
				await _wait(0.5)
				continue
			if ride.excitement >= 0 and not RideLink.problem(park, ride).is_empty():
				# Tested but not joined to a path: nothing in the builder says so.
				_alone(screen, "leave the builder to join the entrance to a path")
				await _tap(screen.track_panel.controls[&"close"], "Close the builder")
				continue
			# The builder has nothing more to offer: the player closes it.
			_alone(screen, "close the builder")
			await _tap(screen.track_panel.controls[&"close"], "Close the builder")
			continue
		if not screen.tools.tool_name().is_empty():
			await _finish_tool(screen)
			continue
		var step: Dictionary = await _hint(screen)
		if step.is_empty():
			await _let_time_run(screen)
			continue
		await _follow(screen, step)


func _test_card(screen: UiParkScreen) -> Control:
	for child: Node in screen.track_panel.get_children():
		if child is UiTestCard and not child.is_queued_for_deletion() and (child as Control).is_visible_in_tree():
			return child as Control
	return null


## The test result: its first PRIMARY button, the orange one a player taps.
func _take_test_card(screen: UiParkScreen, card: Control) -> void:
	await _wait(_think)
	var words: String = _words(card).substr(0, 140)
	if not _said.has(words):
		_said.append(words)
		_note("test card: %s" % words)
		await _snap("test_card_%02d" % _said.size())
	var main: UiButton = null
	for b: UiButton in _buttons(card):
		if b.look == UiButton.Look.PRIMARY and b.is_visible_in_tree() and not b.disabled:
			main = b
			break
	if main == null:
		main = _labelled(card, "Keep building")
	if main == null:
		await _wait(0.5)
		return
	var ride: Ride = screen.park.rides.ride(screen.tools.track.ride_id) if screen.tools.track != null else null
	var label: String = main.label
	await _tap(main, "test card: %s" % label)
	await _frames(8)
	if label == "Open and ride" and ride != null and ride.state != Ride.State.OPEN:
		# The big button was refused: the card offered what could not happen.
		_dead.append("test card: Open and ride, refused (%s)" % RideLink.problem(screen.park, ride))
		return
	# "Open and ride" starts the ride camera: back out of it as a player would.
	if label == "Open and ride" or label == "Ride it":
		await _wait(2.0)
		screen.handle_back()
		_touches += 1
		await _frames(6)


# Measured by parts: a 25 piece coaster, and a hill changed in the middle ---

func _tap(control: Control, what: String) -> void:
	if _auto_parts:
		_to_part(_part_of(what))
	await super._tap(control, what)


## The part a tap belongs to while the game's cards lead.
func _part_of(what: String) -> String:
	var w: String = what.to_lower()
	if w.contains("entrance") or w.contains("exit") or w.contains("gate"):
		return "entrance and exit"
	if w.contains("connect") or w.contains("queue") or w.contains("path"):
		return "queue"
	if w.contains("open") or w.contains("ride it"):
		return "open"
	if w.contains("test") or w.contains("repair") or w.contains("lift") or w.contains("brake"):
		return "test"
	if w.contains("1x") or w.contains("4x") or w.contains("2x"):
		return _part if not _part.is_empty() else "wait"
	return _part if not _part.is_empty() else "other"


func _to_part(name_text: String) -> void:
	if name_text == _part:
		return
	_end_part()
	_part = name_text
	_part_touches = _touches
	_part_held = _held_ms
	_part_builds = _builds


func _end_part() -> void:
	if _part.is_empty():
		return
	var add: Array = [_part, _touches - _part_touches, _held_ms - _part_held, _builds - _part_builds]
	# A part met again (the cards go back and forth) adds to its first line.
	for row: Array in _parts:
		if str(row[0]) == _part:
			row[1] = int(row[1]) + int(add[1])
			row[2] = int(row[2]) + int(add[2])
			row[3] = int(row[3]) + int(add[3])
			_part = ""
			return
	_parts.append(add)
	_part = ""


func _parts_report(title: String) -> void:
	_end_part()
	var total: int = 0
	var held: int = 0
	var lines: PackedStringArray = PackedStringArray()
	for row: Array in _parts:
		total += int(row[1])
		held += int(row[2])
		lines.append("%s %d%s" % [row[0], int(row[1]), (" (held %.1f s)" % (float(row[2]) / 1000.0)) if int(row[2]) > 0 else ""])
	_say(true, "%s: %d touches, %.1f s held on repeating buttons, %d pieces built by the finger: %s" % [title, total, float(held) / 1000.0, _builds, "; ".join(lines)])
	_note("the end of the track was hidden after %d of %d pieces%s" % [_end_hidden.size(), _ends_seen, (": " + ", ".join(_end_hidden.slice(0, 8))) if not _end_hidden.is_empty() else ""])
	for r: String in _refusals:
		_note("refused: %s" % r)
	_parts.clear()


func _full_and_hill(screen: UiParkScreen, hill: bool) -> void:
	_counting = true
	_touches = 0
	var ride_id: int = await _full_track(screen)
	var ride: Ride = screen.park.rides.ride(ride_id) if ride_id != 0 else null
	if ride == null or ride.track == null or not ride.track.is_circuit_complete():
		_say(false, "the coaster did not close")
		_parts_report("a coaster by pieces, unfinished")
		return
	_auto_parts = true
	await _until_riders(screen, ride)
	await _price(screen, ride)
	_auto_parts = false
	_say(ride.state == Ride.State.OPEN and ride.riders_total > 0, "the coaster runs: %s, %d pieces" % [_ride_line(screen.park), ride.track.segments.size()])
	await _snap("full_end")
	_parts_report("a coaster by pieces%s" % (", taps only" if _taps_only else ""))
	if hill:
		_touches = 0
		_held_ms = 0
		_builds = 0
		_end_hidden = PackedStringArray()
		_ends_seen = 0
		await _change_hill(screen, ride)
		_parts_report("a hill changed in the middle")


## Station, lift, drop, turn, loop, brakes, Close circuit.
func _full_track(screen: UiParkScreen) -> int:
	var park: Park = screen.park
	screen.tools.notice.connect(func(text: String, _good: bool) -> void: _note("notice: %s" % text))
	# --from=turn: the station, lift and drop are built by commands, uncounted,
	# so each half fits the quick place in scripts/gpu.sh (120 s).
	if _arg("--from=") == "turn":
		var made: int = await _first_half_by_commands(screen)
		return await _second_half(screen, made) if made != 0 else 0
	_to_part("station")
	await _tap(screen.hud.buttons[&"build"], "Build")
	var sheet: Control = _top(screen)
	if sheet == null:
		_say(false, "Build opened nothing")
		return 0
	var chip: UiButton = _labelled(sheet, "Coasters")
	if chip != null and not chip.active:
		await _tap(chip, "Coasters")
	var go: UiButton = null
	for card: Node in sheet.find_children("*", "", true, false):
		if card.has_meta(&"coaster_id") and str(card.get_meta(&"coaster_id")) == COASTER:
			for b: UiButton in _buttons(card):
				if b.label == "New track" and not b.disabled:
					go = b
	if go == null:
		_say(false, "no New track button for %s" % COASTER)
		return 0
	await _swipe_into_view(screen, go, "swipe the Coasters list up to New track")
	await _tap(go, "New track")
	await _frames(8)
	var track: TrackTool = screen.tools.track
	if track == null or not track.placing_station:
		_say(false, "the station ghost did not show")
		return 0
	var c: Dictionary = screen.track_panel.controls
	# Room for about 25 pieces: the climb and drop run long.
	var spot: Dictionary = _station_spot(park, 38, 14)
	if spot.is_empty():
		_say(false, "no room for a coaster near the gate")
		return 0
	var turns: int = 0
	while track.station_dir() != int(spot["dir"]) and turns < 4:
		await _tap(c[&"t1"], "turn the station")
		turns += 1
	await _touch_tap(await _aim(screen, spot["tile"]), "a spot for the station")
	await _tap(c[&"build"], "Build station")
	if track.placing_station:
		_say(false, "the station: %s" % str(track.info().get("text", "")))
		return 0
	var ride: Ride = park.rides.ride(track.ride_id)
	var base: int = ride.track.station_z
	var home: int = ride.track.station_dir
	_note("station at %s dir %d, the spot with room was %s dir %d" % [ride.track.station_tile, home, spot["tile"], int(spot["dir"])])
	await _snap("full_1_station")

	_to_part("lift")
	await _lay(screen, c, func() -> bool: return ride.track.front_count >= 1, 1, "out of the station")
	await _tap(c[&"s1"], "Up")
	if not _lift_on(track):
		await _tap(c[&"lift"], "Lift")
	await _lay(screen, c, func() -> bool: return _end_z(ride) >= base + 16, 12, "climb")
	await _tap(c[&"s0"], "Flat")
	await _frames(4)
	if str(track.readout().get("warning", "")) == TrackTool.LIFT_SHORT:
		await _tap(c[&"lift"], "Lift on again")
	await _lay(screen, c, func() -> bool: return _end_slope(ride) == 0, 3, "over the top")
	await _snap("full_2_lift")

	_to_part("drop")
	var steep: UiButton = c[&"s-2"]
	await _tap(steep if steep.is_visible_in_tree() and not steep.disabled else c[&"s-1"], "Steep down")
	# A player stops the drop while the strip still says enough height to
	# level out: steep to gentle takes 4 m, gentle to flat 1 m more.
	# The strip warns before the piece that leaves no room to level out, and
	# a held Build stops there by itself.
	await _lay(screen, c, func() -> bool: return _end_z(ride) <= base + 6 or str(track.readout().get("warning", "")) == TrackTool.TOO_LOW, 8, "drop")
	# The strip says when a steeper drop does not fit: a player reads it and
	# picks Down.
	if _end_z(ride) > base + 8 and str(track.info().get("text", "")).contains("Pick Down"):
		await _tap(c[&"s-1"], "Down")
		await _lay(screen, c, func() -> bool: return _end_z(ride) <= base + 6 or str(track.readout().get("warning", "")) == TrackTool.TOO_LOW, 8, "gentle drop")
	await _tap(c[&"s0"], "Flat")
	await _lay(screen, c, func() -> bool: return _end_slope(ride) == 0, 4, "level out")
	await _snap("full_3_drop")
	_note("first half done after %.0f s" % ((Time.get_ticks_msec() - _play_ms) / 1000.0))
	if _arg("--upto=") == "drop":
		return ride.id
	return await _second_half(screen, ride.id)


## The same first half as the finger builds, by commands: station, a 20 m
## lift, a drop to 5 m above the ground. Not counted. Opens the builder.
func _first_half_by_commands(screen: UiParkScreen) -> int:
	var park: Park = screen.park
	var spot: Dictionary = _station_spot(park, 38, 14)
	if spot.is_empty():
		_say(false, "no room for a coaster near the gate")
		return 0
	var at: Vector2i = spot["tile"]
	var st: CommandResult = park.execute(TrackArea.track_start(COASTER, at.x, at.y, park.world.tile_top(at), int(spot["dir"]), 6))
	if not st.ok:
		_say(false, "the station by command: %s" % st.error)
		return 0
	var id: int = int(st.data["id"])
	for item: String in ["straight", "slope_0_1_long:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift",
			"slope_1_0_long", "slope_0_m1_long", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"]:
		var parts: PackedStringArray = item.split(":")
		var r: CommandResult = park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else ""))
		if not r.ok:
			_say(false, "%s by command: %s" % [item, r.error])
			return 0
	screen.tools.edit_track(id)
	await _frames(8)
	if screen.tools.track == null:
		_say(false, "Edit track opened nothing")
		return 0
	_note("first half by commands, the builder open after %.0f s" % ((Time.get_ticks_msec() - _play_ms) / 1000.0))
	return id


## Turn, loop, brakes, Close circuit, by finger.
func _second_half(screen: UiParkScreen, id: int) -> int:
	var park: Park = screen.park
	var track: TrackTool = screen.tools.track
	var c: Dictionary = screen.track_panel.controls
	var ride: Ride = park.rides.ride(id)
	if track == null or ride == null or ride.track == null:
		_say(false, "no track to go on with")
		return 0
	var home: int = ride.track.station_dir

	_to_part("turn")
	await _tap(c[&"t1"], "Right")
	await _lay(screen, c, func() -> bool: return _end_dir(ride) == (home + 2) % 4, 6, "turn")
	await _tap(c[&"t0"], "Straight")
	await _lay(screen, c, func() -> bool: return _end_bank(ride) == 0, 2, "level the bank")

	_to_part("loop")
	await _tap(c[&"elements"], "Elements")
	await _frames(4)
	var loop: UiButton = _labelled(screen.track_panel, "Vertical loop")
	if loop == null or loop.disabled:
		_say(false, "no Vertical loop in the elements picker: %s" % _words(screen.track_panel).substr(0, 200))
		screen.track_panel.close_tray()
	else:
		await _tap(loop, "Vertical loop")
		var before: int = ride.track.front_count
		await _tap(c[&"build"], "Build (loop)")
		_builds += 1
		_end_seen(screen, track, "loop")
		_say(ride.track.front_count == before + 1, "the loop: %s" % str(track.info().get("text", "")))
	await _snap("full_4_loop")

	_to_part("brakes")
	await _tap(c[&"extras"], "Extras")
	await _frames(4)
	var brakes: UiButton = _labelled(screen.track_panel, "Brakes")
	if brakes == null or brakes.disabled:
		_say(false, "no Brakes chip in the extras tray: %s" % _words(screen.track_panel).substr(0, 300))
		screen.track_panel.close_tray()
	else:
		await _tap(brakes, "Brakes")
		var at: int = ride.track.front_count
		await _lay(screen, c, func() -> bool: return ride.track.front_count >= at + 2, 2, "brakes")
		await _tap(c[&"extras"], "Brakes off")
		var chip_b: UiButton = _labelled(screen.track_panel, "Brakes")
		_note("after Brakes off: modifier '%s', tray open %s" % [str(track.selection.get("modifier", "")), str(chip_b != null and chip_b.is_visible_in_tree())])

	_to_part("close circuit")
	await _frames(4)
	if track.context_action() == "close":
		await _tap(c[&"context"], "Close circuit")
		var hov: Control = _sub.gui_get_hovered_control()
		_note("Close circuit tap: searching %s, route %s, under the finger %s '%s', context '%s' visible %s" % [str(track.is_searching()), str(track._route_mode),
			hov.get_class() if hov != null else "nothing", str(hov.get("label")) if hov != null else "", track.context_label(), str((c[&"context"] as Control).is_visible_in_tree())])
		var look0: int = Time.get_ticks_msec()
		var until: int = look0 + 60000
		while Time.get_ticks_msec() < until and (track.is_searching() or not track.build_label().begins_with("Build ")) and (track.is_searching() or Time.get_ticks_msec() - look0 < 3000):
			await _frames(2)
		_note("the route after %.1f s of looking: %s (%s)" % [(Time.get_ticks_msec() - look0) / 1000.0, track.build_label(), str(track.info().get("text", ""))])
		if track.build_label().begins_with("Build "):
			await _tap(c[&"build"], track.build_label())
	else:
		_note("Close circuit not offered: %s" % str(track.info().get("text", "")))
	_say(ride.track.is_circuit_complete(), "the circuit closed with %d pieces: %s" % [ride.track.segments.size(), str(track.info().get("text", ""))])
	await _snap("full_5_closed")
	return ride.id


## Lays pieces until done says so: one hold of Build, or one tap a piece
## with --taps. At most most pieces.
func _lay(screen: UiParkScreen, c: Dictionary, done: Callable, most: int, what: String) -> void:
	var track: TrackTool = screen.tools.track
	var ride: Ride = screen.park.rides.ride(track.ride_id)
	if bool(done.call()):
		return
	var start: int = ride.track.segments.size()
	if _taps_only:
		while not bool(done.call()) and ride.track.segments.size() - start < most:
			var n: int = ride.track.segments.size()
			if not bool(track.info().get("ok", false)):
				_refusals.append("%s: %s" % [what, str(track.info().get("text", ""))])
			await _tap(c[&"build"], "Build (%s)" % what)
			if ride.track.segments.size() == n:
				break
			_builds += 1
			_end_seen(screen, track, what)
		return
	var button: UiButton = c[&"build"]
	if not bool(track.info().get("ok", false)):
		_refusals.append("%s: %s" % [what, str(track.info().get("text", ""))])
	var at: Vector2 = button.get_global_rect().get_center()
	_touches += 1
	var t0: int = Time.get_ticks_msec()
	var last_change: int = t0
	var n: int = start
	_mouse(at, true)
	while true:
		await process_frame
		var now: int = ride.track.segments.size()
		if now != n:
			_builds += now - n
			n = now
			last_change = Time.get_ticks_msec()
			_end_seen(screen, track, what)
		if bool(done.call()) or now - start >= most or ride.track.is_circuit_complete():
			break
		# The window lets go of a hold before a refused piece, and before a
		# drop with no room to level out (a warning: the player reads it).
		if Time.get_ticks_msec() - last_change > 600 and not track.can_repeat() and bool(track.info().get("ok", false)):
			_note("%s: the hold stopped on: %s" % [what, str(track.readout().get("warning", ""))])
			break
		if Time.get_ticks_msec() - last_change > 1500:
			_refusals.append("%s: the hold stopped: %s" % [what, str(track.info().get("text", "")) + " " + (str(track._ghost_result.data) if track._ghost_result != null else "")])
			break
	_mouse(at, false)
	_held_ms += Time.get_ticks_msec() - t0
	await _frames(4)


## After each piece: is the end of the track on screen and clear of every
## control? A player builds by looking at it.
func _end_seen(screen: UiParkScreen, track: TrackTool, what: String) -> void:
	_ends_seen += 1
	var r: Ride = screen.park.rides.ride(track.ride_id)
	if r != null and r.track != null and not r.track.segments.is_empty():
		var e: Dictionary = r.track.end_state(true)
		_note("%s: %s, end z %d slope %d dir %d, ground %d" % [what, r.track.segments[r.track.front_count].piece if r.track.front_count < r.track.segments.size() else "?", int(e["z"]), int(e["slope"]), int(e["dir"]), screen.park.world.tile_top(e["tile"]) if screen.park.world.in_map(e["tile"]) else -1])
	var bp: Dictionary = track.queries.build_point(screen.park, track.ride_id, track.at_front)
	if not (bp.get("pos") is Vector3):
		return
	var at: Vector2 = screen.view.camera().to_screen(bp["pos"])
	var where: String = ""
	if not Rect2(Vector2.ZERO, Vector2(_sub.size)).has_point(at):
		where = "off screen"
	else:
		for id: StringName in screen.track_panel.controls:
			var b: UiButton = screen.track_panel.controls[id]
			if b.is_visible_in_tree() and b.get_global_rect().grow(UiScale.dp(8.0)).has_point(at):
				where = "under %s" % id
				break
	if not where.is_empty():
		_end_hidden.append("%s %s" % [what, where])


func _end_slope(ride: Ride) -> int:
	return int(ride.track.end_state(true)["slope"])


func _end_dir(ride: Ride) -> int:
	return int(ride.track.end_state(true)["dir"])


func _end_bank(ride: Ride) -> int:
	return int(ride.track.end_state(true)["bank"])


## The ticket price: the ride's panel, then its suggested price.
func _price(screen: UiParkScreen, ride: Ride) -> void:
	_to_part("price")
	if not screen.tools.tool_name().is_empty():
		await _finish_tool(screen)
	var panel: Control = await _ride_panel(screen, ride)
	if panel == null:
		return
	var suggest: UiButton = null
	for b: UiButton in _buttons(panel):
		if b.is_visible_in_tree() and b.label.to_lower().begins_with("suggest"):
			suggest = b
	if suggest == null:
		_note("no suggested price button on the ride panel: %s" % _words(panel).substr(0, 160))
	else:
		await _tap(suggest, "Suggested price")
	_note("the price is %s" % ToolText.money(ride.price))
	await _close_layers(screen)


## Opens a ride's panel with a tap on its station, as a player does.
func _ride_panel(screen: UiParkScreen, ride: Ride) -> Control:
	var tile: Vector2i = ride.track.segments[0].tile_in
	await _touch_tap(await _aim(screen, tile), "tap the coaster")
	await _frames(8)
	for p: Node in screen.find_children("*", "UiRidePanel", true, false):
		if (p as Control).is_visible_in_tree():
			return p as Control
	_say(false, "a tap on the station opened no ride panel")
	return null


## A tapped button with this label in the panel, trying its tabs in turn.
func _find_in_tabs(panel: Control, label: String) -> UiButton:
	var b: UiButton = _labelled(panel, label)
	if b != null:
		return b
	for tab: String in ["Status", "Operation", "Ratings", "Upkeep"]:
		var t: UiButton = _labelled(panel, tab)
		if t == null:
			continue
		await _tap(t, "tab %s" % tab)
		await _frames(4)
		b = _labelled(panel, label)
		if b != null:
			return b
	return null


## Changes a hill in the middle: close the ride, Edit track, take the track
## back to just after the loop, build a new hill there, close, test, open.
func _change_hill(screen: UiParkScreen, ride: Ride) -> void:
	var park: Park = screen.park
	_to_part("into the builder")
	var panel: Control = await _ride_panel(screen, ride)
	if panel == null:
		return
	var close: UiButton = await _find_in_tabs(panel, "Close")
	if close != null and not close.disabled:
		await _tap(close, "Close the ride")
	var edit: UiButton = await _find_in_tabs(panel, "Edit track")
	if edit == null or edit.disabled:
		_say(false, "no Edit track button: %s" % _words(panel).substr(0, 200))
		return
	await _tap(edit, "Edit track")
	await _frames(8)
	var track: TrackTool = screen.tools.track
	if track == null:
		_say(false, "Edit track opened no builder")
		return
	var c: Dictionary = screen.track_panel.controls
	var loop_at: int = -1
	for i: int in ride.track.segments.size():
		if ride.track.segments[i].piece.begins_with("loop"):
			loop_at = i
	if loop_at < 0:
		_say(false, "no loop in the track to change the hill after")
		return
	_to_part("take the track back")
	var demolish: UiButton = c[&"demolish_last"]
	var t0: int = Time.get_ticks_msec()
	var at: Vector2 = demolish.get_global_rect().get_center()
	if _taps_only:
		var guard: int = 0
		while ride.track.front_count > loop_at and guard < 40:
			await _tap(demolish, "Demolish last")
			guard += 1
	else:
		_touches += 1
		_mouse(at, true)
		var last: int = ride.track.segments.size()
		var changed: int = Time.get_ticks_msec()
		while ride.track.front_count > loop_at:
			await process_frame
			if ride.track.segments.size() != last:
				last = ride.track.segments.size()
				changed = Time.get_ticks_msec()
			if Time.get_ticks_msec() - changed > 1500:
				_note("the demolish hold stopped: %s" % str(track.info().get("text", "")))
				break
		_mouse(at, false)
		_held_ms += Time.get_ticks_msec() - t0
		await _frames(4)
	_say(ride.track.front_count == loop_at, "back to the piece after the loop: %d pieces left of %d at the front" % [ride.track.front_count, loop_at])
	_to_part("the new hill")
	var base: int = ride.track.station_z
	var top: int = _end_z(ride) + 6
	await _tap(c[&"s1"], "Up")
	await _lay(screen, c, func() -> bool: return _end_z(ride) >= top, 6, "new hill up")
	await _tap(c[&"s-1"], "Down")
	await _lay(screen, c, func() -> bool: return _end_z(ride) <= maxi(base + 2, top - 6) and _end_slope(ride) < 0, 8, "new hill down")
	await _tap(c[&"s0"], "Flat")
	await _lay(screen, c, func() -> bool: return _end_slope(ride) == 0, 3, "level out")
	await _snap("hill_1_built")
	_to_part("close circuit")
	await _frames(4)
	if track.context_action() == "close":
		await _tap(c[&"context"], "Close circuit")
		var look0: int = Time.get_ticks_msec()
		var until: int = look0 + 60000
		while Time.get_ticks_msec() < until and (track.is_searching() or not track.build_label().begins_with("Build ")) and (track.is_searching() or Time.get_ticks_msec() - look0 < 3000):
			await _frames(2)
		_note("the route home after %.1f s of looking: %s" % [(Time.get_ticks_msec() - look0) / 1000.0, track.build_label()])
		if track.build_label().begins_with("Build "):
			await _tap(c[&"build"], track.build_label())
	_say(ride.track.is_circuit_complete(), "closed again: %s" % str(track.info().get("text", "")))
	if not ride.track.is_circuit_complete():
		return
	_auto_parts = true
	await _until_riders(screen, ride)
	_auto_parts = false
	_say(ride.state == Ride.State.OPEN, "open again after the new hill: %s" % _ride_line(park))
	await _snap("hill_2_open")
