# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Plays First Gates the way a player does: the real screens at the size of
## the device, and touch events pushed into the viewport at whatever the
## tutorial card points to. Nothing here sends a command itself, so a step the
## card points at wrongly, or a control a finger cannot reach, shows. Needs a
## window:
##     bash scripts/gpu.sh 1500 --path . --script res://tests/tools/finger_tutorial.gd
## Options after "--": --device=fold,phone --ways=main,other,undo,return
## --think=1.0 (seconds a player reads before each touch) --out=user://tutorial/
## --text=200 --shots (save a picture at every step) --from=path (skip the
## steps before it, to try a later step quickly)
## Ways: main plays every step from the first run offer. other does the ride
## steps another way: draws the queue by hand and opens from the ride panel.
## undo undoes the queue and checks the card goes back. return saves, leaves
## and comes back through Continue in the middle. stray plays every step but
## first closes, cancels or taps away what holds the finger's target, once for
## each place the finger points (a card, a tool, a panel, a page): the card must
## still point at the way back, and the step must still finish. ready takes the
## card's Ready to ride button at the first coaster step and follows the finger
## from there: the later steps must pass or follow the ready made coaster.
## Exit code 0 means every way finished on every device. TUT_DEBUG=1 in the
## environment prints every touch and what it aimed at.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4, "inset": Vector4.ZERO},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6, "inset": Vector4.ZERO},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "inset": Vector4(11, 0, 0, 5)},
}
## Real seconds a way may take before it counts as stuck.
const LIMIT_S: float = 900.0
## The same step and target this many touches in a row counts as stuck.
const SAME_LIMIT: int = 14
## More touches than this on one step counts as stuck too.
const STEP_LIMIT: int = 60

var _devices: PackedStringArray = PackedStringArray(["fold", "phone"])
var _ways: PackedStringArray = PackedStringArray(["main", "other", "undo", "return"])
var _think: float = 1.0
var _out: String = "user://tutorial/"
var _text: int = 100
var _shots: bool = false
var _from: String = ""
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
## Counts the steps and fails a run that did nothing or had no park screen.
var _guard: FingerGuard = FingerGuard.new("tutorial finger")
var _device: String = ""
var _way: String = ""
var _first_ride_tick: int = -1
var _step_seen: Dictionary[String, bool] = {}
var _strayed: Dictionary[String, bool] = {}
## Steps where no finger is no fault: the finger waits for the game or for a guest.
const STRAY_WAITS: PackedStringArray = ["look", "rider", "thoughts"]


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--ways="):
			_ways = arg.trim_prefix("--ways=").split(",")
		elif arg.begins_with("--think="):
			_think = float(arg.trim_prefix("--think="))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--text="):
			_text = int(arg.trim_prefix("--text="))
		elif arg == "--shots":
			_shots = true
		elif arg.begins_with("--from="):
			_from = arg.trim_prefix("--from=")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	SaveStore.use_dev_folder("finger_tutorial")
	SaveStore.make_dirs()
	TutorialRecord.path_override = "user://dev/finger_tutorial/tutorial.json"
	CampaignProgress.path_override = "user://dev/finger_tutorial/campaign.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		for way: String in _ways:
			_clean()
			await _play(device, way)
	_clean()
	print("tutorial finger: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * _ways.size() * 2))


## No saves and no tutorial record: a fresh install.
func _clean() -> void:
	for slot: Dictionary in SaveStore.list_parks():
		SaveStore.delete_park(str(slot.get("slot", "")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TutorialRecord.path_override))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TutorialRecord.path_override + ".bak"))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + roundi(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _say(ok: bool, text: String) -> void:
	_guard.step()
	print("tutorial finger: %s %s %s: %s" % ["ok  " if ok else "FAIL", _device, _way, text])
	if not ok:
		_failed += 1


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


# One way through ------------------------------------------------------------------

func _play(device: String, way: String) -> void:
	_device = device
	_way = way
	_first_ride_tick = -1
	_step_seen = {}
	_strayed = {}
	await _open_device(device)
	# A fresh install: Play shows the tutorial as the first choice.
	_shell.show_screen(UiAppShell.Screen.START)
	await _frames(4)
	var start: UiStartScreen = _shell.current as UiStartScreen
	if start == null or start.tutorial_button == null:
		_say(false, "the first run offer is missing")
		await _close_device()
		return
	await _snap("0_offer")
	await _tap_control(start.tutorial_button)
	await _frames(6)
	var screen: UiParkScreen = _shell.park_screen
	if screen == null or screen.tutorial == null:
		_say(false, "the tutorial park did not open with its card")
		await _close_device()
		return
	if not TutorialRecord.load_file().offered:
		_say(false, "the offer was not marked as answered")
	var stop_after: String = {"main": "", "other": "thoughts", "undo": "rider", "return": "path"}.get(way, "")
	if not _from.is_empty():
		var tut0: Tutorial = screen.tutorial.tutorial
		for i: int in Tutorial.index_of(_from):
			tut0.skipped[str(Tutorial.STEPS[i]["id"])] = true
		await _tap_control(screen.hud.speed_buttons[4])
	var began_ms: int = Time.get_ticks_msec()
	var last_key: String = ""
	var same: int = 0
	var undo_done: bool = false
	var returned: bool = false
	var drew_queue: bool = false
	var chose_ready: bool = false
	var touches: Dictionary[String, int] = {}
	while true:
		screen = _shell.park_screen
		var ui: UiTutorial = screen.tutorial
		ui.refresh()
		var park: Park = screen.park
		var tut: Tutorial = ui.tutorial
		_note_first_ride(park)
		if tut.finished():
			break
		var step_id: String = str(tut.step().get("id", ""))
		if not _step_seen.has(step_id):
			_step_seen[step_id] = true
			print("tutorial finger: %s %s step %d %s at %.0f s game time" % [_device, _way, tut.current + 1, step_id, park.clock.tick / 20.0])
			if _shots or step_id in ["look", "ride", "connect", "rider", "stalls", "station", "lift", "drop", "test", "goal"]:
				await _snap("%02d_%s" % [tut.current + 1, step_id])
			if step_id == stop_after:
				break
		if Time.get_ticks_msec() - began_ms > LIMIT_S * 1000.0:
			_say(false, "ran out of time at step %s" % step_id)
			break
		# The ways that do things differently.
		if way == "undo" and step_id == "open" and not undo_done:
			undo_done = true
			await _close_layers(screen)
			await _tap_control(screen.hud.buttons[&"undo"])
			await _frames(6)
			ui.refresh()
			var back: String = str(tut.step().get("id", ""))
			_say(back == "connect", "undo took the card back to %s" % back)
			continue
		if way == "return" and step_id == "staff" and not returned:
			returned = true
			await _leave_and_continue()
			screen = _shell.park_screen
			if screen == null or screen.tutorial == null:
				_say(false, "coming back did not show the card")
				break
			screen.tutorial.refresh()
			var now_id: String = str(screen.tutorial.tutorial.step().get("id", ""))
			_say(now_id == "staff" and screen.tutorial.tutorial.notes.has("guest_panel"), "came back at %s with notes kept" % now_id)
			continue
		if way == "other" and step_id == "connect" and not drew_queue:
			drew_queue = true
			await _draw_queue_by_hand(screen)
			continue
		if way == "ready" and step_id == "station" and not chose_ready:
			chose_ready = true
			await _tap_control(ui.choice_button)
			await _frames(10)
			await _snap("ready_sheet")
			ui.refresh()
			_say(ui.target_word == "ready:place", "Ready to ride opened the strip and the finger is on its Place (it is on %s)" % ui.target_word)
			continue
		if way == "other" and step_id == "open":
			var card: UiConfirm = _top(screen) as UiConfirm
			if card != null:
				await _tap_control(card.cancel_button)
				continue
		var target: Dictionary = ui.target
		var key: String = "%s|%s|%d" % [step_id, ui.target_word, park.rides.ids.size()]
		same = same + 1 if key == last_key else 0
		last_key = key
		touches[step_id] = int(touches.get(step_id, 0)) + 1
		if (same > SAME_LIMIT or int(touches[step_id]) > STEP_LIMIT) and not (step_id in ["rider", "test"]):
			_say(false, "stuck at step %s on %s" % [step_id, ui.target_word])
			await _snap("stuck_%s" % step_id)
			break
		if target.is_empty():
			await _no_target(screen, step_id)
			continue
		await _wait(_think)
		ui.refresh()
		target = ui.target
		if target.is_empty():
			continue
		if way == "stray" and await _stray(screen, ui, step_id):
			continue
		if OS.get_environment("TUT_DEBUG") == "1":
			print("debug: step %s word %s target %s notes %s cur %d ended %s from %s to %s zoom %.1f" % [step_id, ui.target_word, str(target.get("gesture")), str(tut.notes.keys()), tut.current, str(tut.ended), str(target.get("from")), str(target.get("to")), screen.view.camera().zoom_dp])
		if OS.get_environment("TUT_DEBUG") == "1" and target.get("control") is Control:
			var dc: Control = target["control"]
			print("debug control: %s %s %s visible %s top %s" % [dc.get_path(), str(dc.get("label")), str(dc.get_global_rect()), str(dc.is_visible_in_tree()), str(_top(screen))])
		await _act(screen, step_id, target)
	await _report(screen, way, stop_after)
	await _close_device()


## The stray way: when something holds the finger's target (a card, a tool in
## hand, a panel, a page), closes it once, as a stray tap or the back key would,
## and checks that the card still points at a way back and says so. True when
## it closed something.
func _stray(screen: UiParkScreen, ui: UiTutorial, step_id: String) -> bool:
	var key: String = "%s|%s" % [step_id, ui.target_word]
	if _strayed.has(key) or STRAY_WAITS.has(step_id):
		return false
	_strayed[key] = true
	var holds: String = ""
	if _top(screen) != null:
		holds = "a card or page"
	elif not screen.tools.tool_name().is_empty():
		holds = "a tool"
	elif not screen.panels.is_empty():
		holds = "a panel"
	if holds.is_empty():
		return false
	var before: String = ui.target_word
	screen.handle_back()
	await _frames(8)
	ui.refresh()
	await _frames(4)
	var word: String = ui.target_word
	var body: String = ui._body.text
	var gone: String = Tutorial.gone_text(screen.tutorial.tutorial.step(), word, true)
	# A coaster under test is a wait: there is nothing to tap.
	var under_test: Ride = Tutorial.coaster_ride(screen.park)
	var ok: bool = not ui.target.is_empty() or str(screen.tutorial.tutorial.step().get("id", "")) != step_id or (under_test != null and under_test.state == Ride.State.TESTING)
	_say(ok, "step %s: closed %s (finger was on %s), now %s, card says '%s'" % [step_id, holds, before, word if not word.is_empty() else "nothing", body.left(60)])
	if not gone.is_empty():
		_say(body == gone, "step %s: the card says how to get back" % step_id)
	if _shots or not ok:
		await _snap("stray_%s_%s" % [step_id, word.replace(":", "_")])
	return true


func _report(screen: UiParkScreen, way: String, stop_after: String) -> void:
	var ui: UiTutorial = screen.tutorial if screen != null else null
	if ui == null:
		return
	var tut: Tutorial = ui.tutorial
	if stop_after.is_empty():
		_say(tut.finished(), ("finished all %d steps at %.0f s game time" if tut.finished() else "did not finish the %d steps (%.0f s game time)") % [Tutorial.count(), screen.park.clock.tick / 20.0])
		if tut.finished():
			await _snap("99_done")
			await _tap_control(ui.done_button)
			_say(TutorialRecord.load_file().completed, "the record says completed")
	else:
		_say(_step_seen.has(stop_after), "reached %s" % stop_after)
	if _first_ride_tick >= 0:
		print("tutorial finger: %s %s first guest rode at %.0f s game time (%d:%02d)" % [_device, way, _first_ride_tick / 20.0, _first_ride_tick / 1200, (_first_ride_tick / 20) % 60])


func _note_first_ride(park: Park) -> void:
	if _first_ride_tick >= 0:
		return
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.riders_total > 0:
			_first_ride_tick = park.clock.tick


## Nothing to touch: the player waits. After the first rider, 4x speeds up the
## waits for guests and the coaster test, as a player would.
func _no_target(screen: UiParkScreen, step_id: String) -> void:
	if step_id != "rider" and screen.runner.speed > 0 and screen.runner.speed < 4 and _top(screen) == null and _first_ride_tick >= 0:
		var four: UiButton = screen.hud.speed_buttons.get(4)
		if four != null and four.is_visible_in_tree():
			await _tap_control(four)
			return
	await _wait(0.5)


func _act(screen: UiParkScreen, step_id: String, target: Dictionary) -> void:
	var gesture: String = str(target["gesture"])
	var kind: String = str(target["kind"])
	match gesture:
		"tap":
			if kind == "control":
				await _tap_control(target["control"] as Control)
			else:
				var at: Vector2 = target["from"]
				if target.has("guest"):
					# Guests walk: tap where this one is now.
					var g: Guest = screen.park.guests.guest(int(target["guest"]))
					if g != null:
						at = screen.view.camera().to_screen(g.position_at(screen.park.clock.tick) + UiTutorial.GUEST_BODY)
				elif target.has("world"):
					at = screen.view.camera().to_screen(target["world"])
				await _touch_tap(at)
		"hold":
			await _hold_build(screen, target["control"] as Control)
		"drag":
			var from: Vector2 = target["from"]
			var to: Vector2 = target["to"]
			if target.has("world_from"):
				# Let the camera settle, then aim where the ends are now.
				await _wait(0.6)
				from = screen.view.camera().to_screen(target["world_from"])
				to = screen.view.camera().to_screen(target["world_to"])
			await _drag(from, to)
		"pinch":
			await _pinch(target["from"], target["to"])
	await _frames(4)


## Holds Build until the card ticks the climb, as a player watching it would.
func _hold_build(screen: UiParkScreen, button: Control) -> void:
	var at: Vector2 = button.get_global_rect().get_center()
	_mouse(at, true)
	var until: int = Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < until:
		await process_frame
		if screen.tutorial.tutorial.check("lift", screen.park):
			break
	_mouse(at, false)
	await _frames(4)


## The other way to connect: Draw it myself, then a finger from the entrance
## to the path, then the exit path the tool offers.
func _draw_queue_by_hand(screen: UiParkScreen) -> void:
	var card: UiConfirm = _top(screen) as UiConfirm
	if card != null:
		await _tap_control(card.cancel_button)
		await _frames(20)
	screen.tutorial.refresh()
	var target: Dictionary = screen.tutorial.target
	if str(target.get("gesture", "")) != "drag":
		_say(false, "the card did not show the queue drag (it showed %s)" % screen.tutorial.target_word)
		return
	await _wait(_think)
	await _drag(target["from"], target["to"])
	await _frames(8)
	var ride: Ride = Tutorial.flat_ride(screen.park)
	if ride != null and RideLink.problem(screen.park, ride) == "exit_not_connected":
		await _tap_control(screen.tool_bar.confirm_button)
		await _frames(8)
	_say(ride != null and RideLink.problem(screen.park, ride).is_empty(), "queue drawn by hand: %s" % (RideLink.problem(screen.park, ride) if ride != null else "no ride"))


## Pause menu, Save and leave, then Play and the Continue card.
func _leave_and_continue() -> void:
	UiParkScreen.saving_enabled = true
	var screen: UiParkScreen = _shell.park_screen
	await _close_layers(screen)
	await _tap_control(screen.hud.buttons[&"menu"])
	await _frames(6)
	var menu: Control = _top(screen)
	var leave: UiButton = null
	for button: UiButton in _buttons(menu):
		if button.label == "Save and leave":
			leave = button
	if leave == null:
		_say(false, "no Save and leave button")
		return
	await _tap_control(leave)
	await _frames(8)
	_shell.show_screen(UiAppShell.Screen.START)
	await _frames(6)
	var start: UiStartScreen = _shell.current as UiStartScreen
	if start == null or start.continue_button == null:
		_say(false, "no Continue card after leaving")
		return
	_say(start.tutorial_button == null, "the offer is not shown again")
	await _snap("r_continue")
	await _tap_control(start.continue_button)
	await _frames(10)
	# A loaded park starts paused. The player starts time again.
	var back: UiParkScreen = _shell.park_screen
	if back != null and back.runner.speed == 0:
		await _tap_control(back.hud.speed_buttons[1])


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


# Fingers ----------------------------------------------------------------------

func _mouse(at: Vector2, pressed: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = pressed
	_sub.push_input(e, true)


## A touch on a control arrives as a mouse event, which is what Godot makes of
## a touch on a control.
func _tap_control(control: Control) -> void:
	if control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
		print("tutorial finger: a control was not there to tap")
		return
	var at: Vector2 = control.get_global_rect().get_center()
	if not Rect2(Vector2.ZERO, Vector2(_sub.size)).has_point(at):
		_say(false, "a control is off the screen at %s" % str(at))
		return
	_mouse(at, true)
	await _frames(2)
	_mouse(at, false)
	await _frames(3)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	_sub.push_input(e, true)


func _touch_move(index: int, at: Vector2) -> void:
	var e: InputEventScreenDrag = InputEventScreenDrag.new()
	e.index = index
	e.position = at
	_sub.push_input(e, true)


func _touch_tap(at: Vector2) -> void:
	_touch(0, at, true)
	await _frames(2)
	_touch(0, at, false)
	await _frames(3)


func _drag(from: Vector2, to: Vector2) -> void:
	_touch(0, from, true)
	await _frames(2)
	for i: int in 18:
		_touch_move(0, from.lerp(to, float(i + 1) / 18.0))
		await _frames(1)
	_touch(0, to, false)
	await _frames(4)


func _pinch(from: Vector2, to: Vector2) -> void:
	var mid: Vector2 = from.lerp(to, 0.5)
	var half: Vector2 = (to - from) * 0.5
	_touch(0, mid - half * 0.6, true)
	_touch(1, mid + half * 0.6, true)
	await _frames(2)
	# Spreads the fingers to about one and a half times: a small zoom in.
	for i: int in 14:
		var k: float = 0.6 + 0.4 * float(i + 1) / 14.0
		_touch_move(0, mid - half * k)
		_touch_move(1, mid + half * k)
		await _frames(1)
	_touch(0, mid - half, false)
	_touch(1, mid + half, false)
	await _frames(4)


func _snap(name_text: String) -> void:
	await _frames(3)
	var suffix: String = "_t%d" % _text if _text != 100 else ""
	var path: String = "%s%s_%s_%s%s.png" % [_out, _device, _way, name_text, suffix]
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
