# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A player's own scenario from start to end, by finger: make one, play it,
## leave, play again and see the card, Go on, Start over, Try again, delete the
## scenario, and still reach and restart the park made from it. Real screens at
## the size of the device, mouse events pushed into the viewport. It uses its
## own folder for saves and scenarios, so no real park is touched. Needs a window:
##     bash scripts/gpu.sh 400 --path . --script res://tests/ui/finger_own.gd -- --device=cover,fold --text=200
## Options after "--": --device=cover,fold,phone --text=100 --out=user://finger_own/
## Exit code 0 means every step worked on every device. A run where the park
## screen did not load fails (FingerGuard).

const DEVICES: Dictionary = {
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
const STEPS_PER_DEVICE: int = 9
const NAME: String = "Zz Finger Own"

var _devices: PackedStringArray = PackedStringArray(["cover", "fold"])
var _out: String = "user://finger_own/"
var _percent: int = 100
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
var _guard: FingerGuard = FingerGuard.new("finger own")
var _slot: String = ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_percent = int(arg.trim_prefix("--text="))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		var spec: Dictionary = DEVICES[device]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = _percent
		UiSettings.apply_scale()
		SaveStore.use_dev_folder("finger_own_%s" % device)
		_clean()
		await _try(device, spec["size"])
		_clean()
	print("finger own: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * STEPS_PER_DEVICE))


## Nothing of an earlier run is left in this device's folder.
func _clean() -> void:
	for entry: Dictionary in SaveStore.list_parks():
		SaveStore.delete_park(str(entry.get("slot", "")))
	var library: DefLibrary = DefLoader.new().load_all()
	for entry: Dictionary in ScenarioStore.list_scenarios(library):
		ScenarioStore.delete_scenario(str(entry.get("slot", "")))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _say(device: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger own: %s %s: %s" % ["ok  " if ok else "FAIL", device, text])
	if not ok:
		_failed += 1


func _try(device: String, size: Vector2i) -> void:
	var library: DefLibrary = DefLoader.new().load_all()
	var session: Park = UiEditorStart.new_session(library, 32, 21)
	session.execute(ScenarioEditArea.info(NAME, "A finger test.", 2))
	_slot = ScenarioStore.save_session(session)
	if _slot.is_empty():
		_say(device, false, "the scenario could not be saved: %s" % ScenarioStore.last_error)
		return
	var id: String = ScenarioStore.id_of(_slot)
	_sub = SubViewport.new()
	_sub.size = size
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	await _frames(1)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(3)
	_shell.show_screen(UiAppShell.Screen.EDITOR)
	await _frames(4)
	# 1. Play from the list starts a park at once (no park saved yet).
	await _tap_button(_list_button("play"))
	await _frames(8)
	if not _guard.loaded(_shell, "play on %s" % device):
		await _close()
		return
	var screen: UiParkScreen = _shell.park_screen
	_say(device, screen.park.scenario.def != null and screen.park.scenario.def.id == id, "Play starts a park of the scenario")
	screen.set_speed(0)
	for i: int in 80:
		screen.park.tick()
	var played: int = screen.park.clock.tick
	screen.save_now()
	await _snap(device, "1_playing")
	# 2. Leave by the pause menu.
	await _leave()
	_say(device, _shell.screen_id == UiAppShell.Screen.EDITOR, "Save and leave goes back to the list")
	# 3. Play again: a card, not a new park.
	await _tap_button(_list_button("play"))
	await _frames(6)
	var saved_card: UiSavedCard = _shell.modal as UiSavedCard
	_say(device, saved_card != null and _shell.screen_id == UiAppShell.Screen.EDITOR, "Play again shows the saved park card")
	await _snap(device, "2_card")
	if saved_card == null:
		await _close()
		return
	# 4. Go on opens the saved park.
	await _tap_button(saved_card.go_button)
	await _frames(8)
	var gone_on: bool = _guard.loaded(_shell, "go on on %s" % device) and _shell.park_screen.park.clock.tick == played
	_say(device, gone_on, "Go on opens the saved park at tick %d" % played)
	if not gone_on:
		await _close()
		return
	# 5. Leave, Play, Start over, accept: a new park.
	await _leave()
	await _tap_button(_list_button("play"))
	await _frames(6)
	saved_card = _shell.modal as UiSavedCard
	if saved_card != null:
		await _tap_button(saved_card.over_button)
		await _frames(4)
	var ask: UiConfirm = _shell.modal as UiConfirm
	_say(device, ask != null, "Start over asks before it deletes")
	if ask != null:
		await _snap(device, "3_start_over")
		await _tap_button(ask.accept_button)
		await _frames(8)
	var fresh: bool = _guard.loaded(_shell, "start over on %s" % device) and _shell.park_screen.park.clock.tick < played
	_say(device, fresh, "Start over made a new park")
	if not fresh:
		await _close()
		return
	# 6. Try again from the end card.
	var first_screen: UiParkScreen = _shell.park_screen
	first_screen.set_speed(0)
	for i: int in 30:
		first_screen.park.tick()
	first_screen.save_now()
	first_screen._show_end_card()
	await _frames(4)
	await _tap_button(_find(first_screen, "Try again"))
	await _frames(4)
	ask = _shell.modal as UiConfirm
	if ask != null:
		await _tap_button(ask.accept_button)
		await _frames(8)
	var again: bool = _guard.loaded(_shell, "try again on %s" % device) and _shell.park_screen != first_screen and _shell.park_screen.park.clock.tick < played
	_say(device, again, "Try again made a new park of the scenario")
	if not again:
		await _close()
		return
	_shell.park_screen.set_speed(0)
	_shell.park_screen.save_now()
	# 7. Delete the scenario. The park made from it stays.
	await _leave()
	var before_file: bool = ScenarioStore.load_scenario(_slot, library)["def"] != null
	var delete_button: UiButton = _list_button("delete")
	var diag: String = "before: file %s, button %s, screen %s" % [before_file, delete_button != null, _shell.current.get_class() if _shell.current != null else "none"]
	await _tap_button(_list_button("delete"))
	await _frames(4)
	var after_tap: bool = ScenarioStore.load_scenario(_slot, library)["def"] != null
	diag += ", after the tap: file %s, modal %s" % [after_tap, (_shell.modal.get_script() as Script).get_global_name() if _shell.modal != null and _shell.modal.get_script() != null else "none"]
	ask = _shell.modal as UiConfirm
	if ask == null:
		for node: Node in _shell.find_children("*", "Control", true, false):
			if node is UiConfirm:
				ask = node
	# The card frees itself when accepted, so remember now that it was there.
	var asked: bool = ask != null
	if ask != null:
		await _tap_button(ask.accept_button)
		await _frames(4)
	var no_file: bool = ScenarioStore.load_scenario(_slot, library)["def"] == null
	_say(device, asked and no_file and _park_kept(id), "Delete removes the scenario and keeps the park (asked %s, file gone %s, saves %s, %s)" % [asked, no_file, _saved_slots(), diag])
	# 8. Continue still opens the park, and Try again still works without the file.
	_shell.show_screen(UiAppShell.Screen.START)
	await _frames(4)
	var start: UiStartScreen = _shell.current as UiStartScreen
	if start != null and start.continue_button != null:
		await _tap_button(start.continue_button)
		await _frames(8)
	var continued: bool = _guard.loaded(_shell, "continue on %s" % device)
	_say(device, continued and _shell.park_screen.park.scenario.def.id == id, "Continue opens the park of the deleted scenario")
	if not continued:
		await _close()
		return
	var before: UiParkScreen = _shell.park_screen
	before.set_speed(0)
	before._show_end_card()
	await _frames(4)
	await _tap_button(_find(before, "Try again"))
	await _frames(4)
	ask = _shell.modal as UiConfirm
	if ask != null:
		await _snap(device, "4_retry_card")
		await _tap_button(ask.accept_button)
		await _frames(8)
	var restarted: bool = _guard.loaded(_shell, "try again after delete on %s" % device) and _shell.park_screen != before and SaveStore.has_park(id)
	_say(device, restarted, "Try again works after the scenario is gone, and the park is saved")
	await _close()



## True when some saved park belongs to the scenario (its key may be the scenario id or a later one).
func _park_kept(scenario_id: String) -> bool:
	for entry: Dictionary in SaveStore.list_parks():
		if str(entry.get("scenario", "")) == scenario_id:
			return true
	return SaveStore.has_park(scenario_id)


func _saved_slots() -> String:
	var out: PackedStringArray = PackedStringArray()
	for entry: Dictionary in SaveStore.list_parks():
		out.append(str(entry.get("slot", "")))
	return ",".join(out)


func _close() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


## The menu, then Save and leave.
func _leave() -> void:
	var screen: UiParkScreen = _shell.park_screen
	await _tap_button(screen.hud.buttons[&"menu"])
	await _frames(4)
	await _tap_button(_find(screen, "Save and leave"))
	await _frames(8)


func _list_button(key: String) -> UiButton:
	var list: UiScenarioList = _shell.current as UiScenarioList
	if list == null or not list.rows.has(_slot):
		return null
	return (list.rows[_slot] as Dictionary).get(key)


## The first visible UiButton under node with this label.
func _find(node: Node, label: String) -> UiButton:
	if node is UiButton and (node as UiButton).label == label and (node as CanvasItem).is_visible_in_tree():
		return node
	for child: Node in node.get_children():
		var found: UiButton = _find(child, label)
		if found != null:
			return found
	return null


func _tap_button(button: UiButton) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		print("finger own: a button was not there to tap")
		return
	var up: Node = button.get_parent()
	while up != null and not (up is ScrollContainer):
		up = up.get_parent()
	if up != null:
		(up as ScrollContainer).ensure_control_visible(button)
		await _frames(3)
	var at: Vector2 = button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = pressed
		_sub.push_input(e, true)
		await _frames(2)
	await _frames(2)


func _snap(device: String, name_text: String) -> void:
	await _frames(3)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s.png" % [_out, device, name_text]))
