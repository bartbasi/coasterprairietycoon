# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Plays Clover Meadow from a fresh start the way a player who reads little
## does: the real screens at the size of the device, touch events pushed into
## the viewport, and only the big button of whatever the game offers. Nothing
## here sends a command itself. Needs a window:
##     bash scripts/gpu.sh 900 --path . --script res://tests/tools/finger_clover.gd
## Options after "--": --device=cover,fold --ways=cards,hints --out=user://clover/
## --text=100 --think=0.6 --shots --park=<a saved park's .json, read only>
## With --park the walk starts from that save (copied into this run's own
## dev folder, the file itself is never written) and passes when every ride
## in it is open and has had riders, at least three.
## Ways: cards takes the main button of every card the game shows, and the next
## step line when no card is up. hints says no to every card (its second
## button) and backs out of any tool the card opened, so only the next step
## line (UX 7.7) moves the park on. That is the player who dismissed every card.
## A way passes when three rides are open and each has had riders.
## It counts the touches from the first Build to the first rider, and lists
## every touch that changed nothing on screen and in the park (a dead tap).
## Exit code 0 means every way passed on every device.

const DEVICES: Dictionary = {
	"cover": {"size": Vector2i(2316, 904), "density": 2.6, "inset": Vector4.ZERO},
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4, "inset": Vector4.ZERO},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "inset": Vector4(11, 0, 0, 5)},
}
## Real seconds a way may take.
const LIMIT_S: float = 600.0
## Open rides, each with riders, for a pass.
const RIDES: int = 3
## The flat rides a player picks from the Gentle chip, in this order: the first
## cards a player sees there.
const GROUP: String = "Gentle"
## The name the ui-dev gives the next step line and its button (UX 7.7).
const LINE_NAME: String = "NextStepLine"
const BUTTON_NAME: String = "NextStepButton"

var _devices: PackedStringArray = PackedStringArray(["cover", "fold"])
var _ways: PackedStringArray = PackedStringArray(["cards", "hints"])
var _out: String = "user://clover/"
var _text: int = 100
var _think: float = 0.6
var _shots: bool = false
## --undo-connect: after the first Connect the line does, one Undo must take
## it all back, money to the cent, and the line then offers Connect again.
var _undo_connect: bool = false
var _undone: bool = false
## A saved park to start from, or "" for a fresh Clover Meadow.
var _park_path: String = ""
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
var _guard: FingerGuard = FingerGuard.new("clover finger")
var _device: String = ""
var _way: String = ""
## Touches since the first Build, and the count when the first guest rode.
var _touches: int = 0
var _counting: bool = false
var _to_first_rider: int = -1
var _to_first_open: int = -1
var _dead: PackedStringArray = PackedStringArray()
var _said: PackedStringArray = PackedStringArray()
var _hints_seen: PackedStringArray = PackedStringArray()
## Acted for a missing line, so the run still shows the rules work.
var _stand_in: int = 0
var _watch: NextStepWatch = NextStepWatch.new()
var _picked: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--ways="):
			_ways = arg.trim_prefix("--ways=").split(",")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--text="):
			_text = int(arg.trim_prefix("--text="))
		elif arg.begins_with("--think="):
			_think = float(arg.trim_prefix("--think="))
		elif arg == "--shots":
			_shots = true
		elif arg == "--undo-connect":
			_undo_connect = true
		elif arg.begins_with("--park="):
			_park_path = arg.trim_prefix("--park=")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	SaveStore.use_dev_folder("finger_clover_park" if not _park_path.is_empty() else "finger_clover")
	SaveStore.make_dirs()
	# Start from an empty folder, so an old run's park never asks "start over?".
	for file: String in DirAccess.get_files_at(SaveStore.parks_dir()):
		DirAccess.remove_absolute(SaveStore.parks_dir().path_join(file))
	TutorialRecord.path_override = "user://dev/finger_clover/tutorial.json"
	CampaignProgress.path_override = "user://dev/finger_clover/campaign.json"
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		for way: String in _ways:
			await _play(device, way)
	print("clover finger: %d failed" % _failed)
	quit(_guard.finish(_failed, 1))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + roundi(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _say(ok: bool, text: String) -> void:
	_guard.step()
	print("clover finger: %s %s %s: %s" % ["ok  " if ok else "FAIL", _device, _way, text])
	if not ok:
		_failed += 1


func _note(text: String) -> void:
	print("clover finger: .... %s %s: %s" % [_device, _way, text])


func _open_device(device: String) -> void:
	var spec: Dictionary = DEVICES[device]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = 1
	var inset: Vector4 = spec["inset"]
	UiScale.has_inset_override = inset != Vector4.ZERO
	UiScale.inset_override = inset
	UiSettings.text_percent = _text
	UiSettings.apply_scale()
	_sub = SubViewport.new()
	_sub.size = spec["size"]
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	await _frames(2)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(4)


func _close_device() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(3)


# One way through ------------------------------------------------------------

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
	_stand_in = 0
	_undone = false
	_watch = NextStepWatch.new()
	_picked = PackedStringArray()
	await _open_device(device)
	var screen: UiParkScreen = await _open_clover()
	if screen == null:
		_say(false, "Clover Meadow did not open")
		await _close_device()
		return
	await _snap("0_start")
	if not _park_path.is_empty():
		# A saved park has its rides already: count from the first touch.
		_start_counting()
	var began: int = Time.get_ticks_msec()
	var idle: int = 0
	while Time.get_ticks_msec() - began < LIMIT_S * 1000.0:
		screen = _shell.park_screen
		var park: Park = screen.park
		_note_rider(park)
		if _done(park):
			break
		var top: Control = _top(screen)
		if top != null:
			await _answer(screen, top)
			idle = 0
			continue
		if not screen.tools.tool_name().is_empty():
			await _finish_tool(screen)
			idle = 0
			continue
		var step: Dictionary = await _hint(screen)
		if step.is_empty():
			# Nothing offered: the player lets time run, faster once guests ride.
			idle += 1
			await _let_time_run(screen)
			continue
		idle = 0
		await _follow(screen, step)
	var p: Park = _shell.park_screen.park
	_say(_done(p), "%d open rides with riders (%s) at %s game time" % [_open_with_riders(p), _ride_line(p), _clock(p)])
	if not _park_path.is_empty():
		_note("%d touches from the start until every ride ran" % _touches)
	elif _to_first_rider >= 0:
		_say(true, "%d touches from the %s to the first rider" % [_to_first_rider, "first Build" if _park_path.is_empty() else "start"])
	else:
		_say(false, "no guest rode")
	_note("hints in order: %s" % " | ".join(_hints_seen))
	if _stand_in > 0:
		_note("the next step line is not on screen yet (ui-dev): the bot did what its button does %d times" % _stand_in)
	for d: String in _dead:
		_note("dead tap: %s" % d)
	await _snap("9_end")
	await _close_device()


## Play, then the mode screen, then Campaign, then the first park's card.
func _open_clover() -> UiParkScreen:
	_shell.show_screen(UiAppShell.Screen.START)
	await _frames(4)
	if not _park_path.is_empty():
		# A copy in this run's own folder; the saved file is only read.
		var slot: String = _park_path.get_file().get_basename()
		for suffix: String in [".json", ".meta.json"]:
			var from: String = _park_path.get_basename() + suffix
			if FileAccess.file_exists(from):
				var text: String = FileAccess.get_file_as_string(from)
				var to: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join(slot + suffix), FileAccess.WRITE)
				if to != null:
					to.store_string(text)
					to.close()
		_shell.continue_park(slot)
	else:
		# The front door's Play and the campaign list are other agents' screens:
		# the bot opens the park the way the campaign card's Play button does.
		_shell.new_park("clover_meadow_slice")
	var screen: UiParkScreen = null
	for i: int in 300:
		await process_frame
		screen = _shell.park_screen
		if screen != null and screen.park != null and screen.is_inside_tree():
			break
	await _frames(8)
	if screen == null:
		return null
	if screen.runner.speed == 0:
		await _tap(screen.hud.speed_buttons[1], "1x")
	return screen


func _done(park: Park) -> bool:
	if not _park_path.is_empty():
		return _open_with_riders(park) >= maxi(RIDES, park.rides.ids.size())
	return _open_with_riders(park) >= RIDES


func _open_with_riders(park: Park) -> int:
	var n: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.state == Ride.State.OPEN and r.riders_total > 0:
			n += 1
	return n


func _ride_line(park: Park) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		parts.append("%s %s, %d riders" % [r.name, ["building", "closed", "testing", "open", "broken", "crashed"][r.state], r.riders_total])
	return "; ".join(parts)


func _clock(park: Park) -> String:
	@warning_ignore("integer_division")
	return "%d:%02d" % [park.clock.tick / 1200, (park.clock.tick / 20) % 60]


func _note_rider(park: Park) -> void:
	if _to_first_rider >= 0 or not _counting:
		return
	if _to_first_open < 0:
		for id: int in park.rides.ids:
			var o: Ride = park.rides.ride(id)
			if o != null and o.state == Ride.State.OPEN:
				_to_first_open = _touches
				_note("first ride open at %s game time, %d touches after Build" % [_clock(park), _touches])
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.riders_total > 0:
			_to_first_rider = _touches
			_note("first rider at %s game time" % _clock(park))
			return


## The next step: the line on screen if the ui-dev's line is there, else the
## watch's pick with the same calm rules (counted as a stand in).
func _hint(screen: UiParkScreen) -> Dictionary:
	var line: Control = screen.find_child(LINE_NAME, true, false) as Control
	if line != null:
		var deadline: int = Time.get_ticks_msec() + (NextStepWatch.STILL_MS + 1500)
		while Time.get_ticks_msec() < deadline:
			if line.is_visible_in_tree():
				return {"line": line}
			await process_frame
		var why: String = "layer %s, tool '%s', gesture %s, tutorial %s, setting %s, step %s" % [screen.has_layer(), screen.tools.tool_name(), screen.tools.gestures.is_busy(), screen.tutorial != null, UiSettings.show_next_steps, str(NextStep.first(screen.park).get("id", ""))]
		if not _said.has(why):
			_said.append(why)
			_note("the line stayed hidden: %s" % why)
			await _snap("line_hidden_%02d" % _said.size())
		return {}
	var busy: bool = screen.tools.gestures.is_busy()
	var step: Dictionary = _watch.update(screen.park, Time.get_ticks_msec(), busy)
	if step.is_empty():
		return {}
	return step


func _follow(screen: UiParkScreen, step: Dictionary) -> void:
	await _wait(_think)
	if step.has("line"):
		var line: Control = step["line"]
		var button: Control = line.find_child(BUTTON_NAME, true, false) as Control
		var words: String = _words(line)
		if not _hints_seen.has(words):
			_hints_seen.append(words)
			await _snap("hint_%02d" % _hints_seen.size())
		if button == null:
			_say(false, "the next step line has no button named %s" % BUTTON_NAME)
			return
		var shown: Dictionary = screen.next_watch.current()
		var cash: int = screen.park.finance.cash
		var nodes: int = screen.park.world.paths.ids.size()
		await _tap(button, "next step: %s" % words)
		await _frames(6)
		if _undo_connect and not _undone and str(shown.get("action", "")) == "connect":
			await _undo_the_connect(screen, int(shown.get("target", 0)), cash, nodes)
		if _top(screen) is UiBuildSheet:
			# The line's Build opened the build menu: the player picks a ride.
			_start_counting()
			await _build_a_ride(screen)
			_watch.poke()
		return
	var words2: String = "%s [%s]" % [str(step["text"]), str(step["button"])]
	if not _hints_seen.has(words2):
		_hints_seen.append(words2)
	_stand_in += 1
	var action: String = str(step["action"])
	if action == "build":
		_start_counting()
		await _build_a_ride(screen)
		_watch.poke()
		return
	_touches += 1
	var said: String = NextStep.act(step, screen.tools)
	_watch.poke()
	match said:
		"":
			pass
		"speed":
			await _tap(screen.hud.speed_buttons[1], "1x for the test")
		"panel":
			screen.open_panel("ride", int(step["target"]))
		_:
			_note("the step's button said: %s" % said)
	await _frames(6)


func _start_counting() -> void:
	if not _counting:
		_counting = true
		_touches = 0


## Build, the Gentle chip, the first card not built yet, a tap on free grass
## near the gate, and Build on the tool bar.
func _build_a_ride(screen: UiParkScreen) -> void:
	var sheet: Control = _top(screen)
	if not sheet is UiBuildSheet:
		await _tap(screen.hud.buttons[&"build"], "Build")
		sheet = _top(screen)
	if sheet == null:
		_say(false, "Build opened nothing")
		return
	var chip: UiButton = _labelled(sheet, GROUP)
	if chip != null and not chip.active:
		await _tap(chip, GROUP)
	var go: UiButton = null
	var def_id: String = ""
	for card: Node in sheet.find_children("*", "PanelContainer", true, false):
		if not card.has_meta(&"def_id") or not (card as Control).is_visible_in_tree():
			continue
		var id: String = str(card.get_meta(&"def_id"))
		if _picked.has(id):
			continue
		for b: UiButton in _buttons(card):
			if b.label.begins_with("Place") and not b.disabled:
				go = b
				def_id = id
				break
		if go != null:
			break
	if go == null:
		_say(false, "no ride card to place on the %s chip" % GROUP)
		await _close_layers(screen)
		return
	_picked.append(def_id)
	await _tap(go, "Place %s" % def_id)
	await _frames(6)
	var spot: Vector2i = _free_spot(screen.park, def_id)
	if spot.x < 0:
		_say(false, "no free spot for %s" % def_id)
		return
	await _touch_tap(await _aim(screen, spot), "a spot for %s" % def_id)
	await _tap(screen.tool_bar.confirm_button, "Build the ride")
	await _frames(8)
	if _shots:
		await _snap("placed_%s" % def_id)


## Where a player would put the ride: free grass near the gate, the nearest
## spot the ghost turns good on. The bot looks with the same check the ghost
## uses, as the player's eye reads the ghost's color.
func _free_spot(park: Park, def_id: String) -> Vector2i:
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	if gate == null:
		return Vector2i(-1, -1)
	var c: Vector2i = gate.tile
	var def: RideDef = park.defs.rides.get(def_id)
	var fp: Vector2i = def.footprint if def != null else Vector2i(3, 3)
	for r: int in range(3, 16):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var at: Vector2i = c + Vector2i(dx, dy)
				if not park.check(RideArea.ride_place(def_id, at.x, at.y, 0)).ok:
					continue
				# Room around it for gates and a short path.
				var room: bool = true
				for t: Vector2i in [at + Vector2i(-1, -1), at + fp, at + Vector2i(fp.x, -1), at + Vector2i(-1, fp.y)]:
					room = room and park.world.paths.nodes_at(t).is_empty()
				if room:
					return at + fp / 2
	return Vector2i(-1, -1)


## A card is up. cards: its main button. hints: its second button, the way a
## player who says no to everything does.
func _answer(screen: UiParkScreen, top: Control) -> void:
	await _wait(_think)
	var card: UiConfirm = top as UiConfirm
	var title: String = _words(top).substr(0, 60)
	if not _said.has(title):
		_said.append(title)
		_note("card: %s" % title)
		if _shots:
			await _snap("card_%02d" % _said.size())
	if card != null:
		if _way != "hints":
			await _tap(card.accept_button, "card: %s" % card.accept_button.label)
		else:
			await _tap(card.cancel_button, "card: %s" % card.cancel_button.label)
			if title.begins_with("Open ") and screen.find_child(LINE_NAME, true, false) == null:
				# What the screen does on Not yet (UX 7.7), done here while
				# the line is not on screen yet.
				for id: int in screen.park.rides.ids:
					var r: Ride = screen.park.rides.ride(id)
					if r != null and title.begins_with("Open %s?" % r.name):
						_watch.snooze("ready:%d" % id, Time.get_ticks_msec())
		await _frames(6)
		return
	# A panel or sheet the bot did not ask for: back out.
	screen.handle_back()
	_touches += 1
	await _frames(4)


## A tool is open. The gate tool takes its suggestion with Place in the cards
## way; any other tool, and every tool in the hints way, is left with Back.
func _finish_tool(screen: UiParkScreen) -> void:
	var name_text: String = screen.tools.tool_name()
	if name_text == "gates" and _way != "hints":
		await _wait(_think)
		await _tap(screen.tool_bar.confirm_button, "Place the gate")
		await _frames(6)
		return
	if name_text == "gates":
		# Even a player who says no to every card places the gates the tool
		# asks for: it is the only button on screen.
		await _wait(_think)
		await _tap(screen.tool_bar.confirm_button, "Place the gate")
		await _frames(6)
		return
	if name_text == "track":
		var track: TrackTool = screen.tools.track
		if track != null and (track.context_action() == "stop_test" or screen.park.rides.ride(track.ride_id) != null and screen.park.rides.ride(track.ride_id).state == Ride.State.TESTING):
			# A test is running: the player watches it to the end.
			await _let_time_run(screen)
			return
		await _tap(screen.track_panel.controls[&"close"], "Close the builder")
		await _frames(6)
		return
	await _tap(screen.tool_bar.cancel_button, "leave the %s tool" % name_text)
	if not screen.tools.tool_name().is_empty():
		screen.handle_back()
	await _frames(6)


## One Undo after the line's Connect: the ride is unjoined again and the
## cash is what it was before the tap, to the cent.
func _undo_the_connect(screen: UiParkScreen, ride_id: int, cash_before: int, nodes_before: int) -> void:
	var park: Park = screen.park
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null or not RideLink.problem(park, ride).is_empty():
		return
	_undone = true
	var paid: int = cash_before - park.finance.cash
	await _wait(_think)
	await _tap(screen.hud.buttons[&"undo"], "Undo the connect")
	await _frames(6)
	_say(not RideLink.problem(park, ride).is_empty(), "one Undo unjoins %s again (it cost %s)" % [ride.name, ToolText.money(paid)])
	_say(park.finance.cash == cash_before, "the money is back to the cent: %s, was %s" % [ToolText.money(park.finance.cash), ToolText.money(cash_before)])
	_say(park.world.paths.ids.size() == nodes_before, "every path piece it laid is gone: %d nodes, was %d" % [park.world.paths.ids.size(), nodes_before])
	await _snap("undo_connect")


func _let_time_run(screen: UiParkScreen) -> void:
	var want: int = 4 if _to_first_rider >= 0 or not _counting else 1
	if screen.runner.speed != want:
		var b: UiButton = screen.hud.speed_buttons.get(want)
		if b != null and b.is_visible_in_tree():
			await _tap(b, "%dx" % want)
			return
	await _wait(0.5)


func _close_layers(screen: UiParkScreen) -> void:
	for i: int in 4:
		if _top(screen) == null:
			return
		screen.handle_back()
		await _frames(4)


func _top(screen: UiParkScreen) -> Control:
	for i: int in range(screen.layers.size() - 1, -1, -1):
		if is_instance_valid(screen.layers[i]):
			return screen.layers[i]
	return null


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	if node == null:
		return out
	if node is UiButton:
		out.append(node as UiButton)
	for child: Node in node.get_children():
		out.append_array(_buttons(child))
	return out


func _labelled(node: Node, text: String) -> UiButton:
	for b: UiButton in _buttons(node):
		if b.label == text and b.is_visible_in_tree():
			return b
	return null


## Every label and button text under a node, joined.
func _words(node: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for n: Node in node.find_children("*", "", true, false):
		if n is Label and (n as Label).is_visible_in_tree() and not (n as Label).text.is_empty():
			parts.append((n as Label).text)
		elif n is UiButton and (n as UiButton).is_visible_in_tree() and not (n as UiButton).label.is_empty():
			parts.append("[%s]" % (n as UiButton).label)
	return " ".join(parts)


## Brings a tile into view, lets the camera settle, then gives where it is
## on screen, as a player looks before touching.
func _aim(screen: UiParkScreen, tile: Vector2i) -> Vector2:
	_screen_of(screen, tile)
	await _frames(30)
	var park: Park = screen.park
	var at: Vector3 = Vector3(tile.x * World.TILE + 2.0, 0.0, tile.y * World.TILE + 2.0)
	at.y = park.world.ground_at(at.x, at.z)
	return screen.view.camera().to_screen(at)


func _screen_of(screen: UiParkScreen, tile: Vector2i) -> Vector2:
	var park: Park = screen.park
	var at: Vector3 = Vector3(tile.x * World.TILE + 2.0, 0.0, tile.y * World.TILE + 2.0)
	at.y = park.world.ground_at(at.x, at.z)
	screen.tools.bring_into_view(at)
	return screen.view.camera().to_screen(at)


# Fingers --------------------------------------------------------------------

## What the screen and the park look like, to tell a dead tap.
func _state() -> String:
	var screen: UiParkScreen = _shell.park_screen
	if screen == null:
		return ""
	var top: Control = _top(screen)
	return "%s|%s|%d|%s|%s|%d" % [screen.tools.tool_name(), str(top.get_instance_id()) if top != null else "", screen.layers.size(), SaveStore.state_hash(screen.park), str(screen.tools.info()), screen.runner.speed]


func _mouse(at: Vector2, pressed: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = pressed
	_sub.push_input(e, true)


func _tap(control: Control, what: String) -> void:
	if control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
		_say(false, "%s: not on screen to tap" % what)
		return
	var at: Vector2 = control.get_global_rect().get_center()
	if not Rect2(Vector2.ZERO, Vector2(_sub.size)).has_point(at):
		_say(false, "%s: off the screen at %s" % [what, str(at)])
		return
	# A list clips what scrolls past its edge, and a tap there reaches
	# nothing: say so, so the walk names the real reason.
	var up: Node = control.get_parent()
	while up != null:
		if up is Control and (up as Control).clip_contents and not (up as Control).get_global_rect().has_point(at):
			_say(false, "%s: its middle is clipped by %s at %s" % [what, up.name, str(at)])
			return
		up = up.get_parent()
	var size_dp: Vector2 = control.get_global_rect().size / UiScale.k
	if minf(size_dp.x, size_dp.y) < 47.5:
		_say(false, "%s: target %.0f x %.0f dp, under 48" % [what, size_dp.x, size_dp.y])
	var before: String = _state()
	_touches += 1
	_mouse(at, true)
	await _frames(2)
	_mouse(at, false)
	await _frames(4)
	if _state() == before:
		_dead.append(what)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	_sub.push_input(e, true)


func _touch_tap(at: Vector2, what: String) -> void:
	var before: String = _state()
	_touches += 1
	_touch(0, at, true)
	await _frames(2)
	_touch(0, at, false)
	await _frames(4)
	if _state() == before:
		_dead.append(what)


func _snap(name_text: String) -> void:
	await _frames(3)
	var suffix: String = "_t%d" % _text if _text != 100 else ""
	var path: String = "%s%s_%s_%s%s.png" % [_out, _device, _way, name_text, suffix]
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
