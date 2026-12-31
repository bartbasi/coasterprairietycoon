# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Sandbox parks and the save lists, by finger: set up a sandbox park on its
## page, play, save it under a name, start a second sandbox park, load the
## named save (it becomes a park of its own and the others stay as they were),
## and delete a save after the question. Real screens at the size of the
## device, mouse events pushed into the viewport. It uses its own save folder,
## so no real park is touched. Needs a window:
##     bash scripts/gpu.sh 500 --path . --script res://tests/ui/finger_saves.gd -- --device=cover,fold --text=200
## Options after "--": --device=cover,fold,phone --text=100 --out=user://finger_saves/
## Exit code 0 means every step worked on every device. A run where the park
## screen did not load fails (FingerGuard).

const DEVICES: Dictionary = {
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
const STEPS_PER_DEVICE: int = 14
const NAME: String = "Lake day one"

var _devices: PackedStringArray = PackedStringArray(["cover", "fold"])
var _out: String = "user://finger_saves/"
var _percent: int = 100
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
var _guard: FingerGuard = FingerGuard.new("finger saves")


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
		SaveStore.use_dev_folder("finger_saves_%s" % device)
		_clean()
		await _try(device, spec["size"])
		_clean()
	print("finger saves: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * STEPS_PER_DEVICE))


## Nothing of an earlier run is left in this device's folder.
func _clean() -> void:
	for entry: Dictionary in SaveStore.list_parks():
		SaveStore.delete_park(str(entry.get("slot", "")))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _say(device: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger saves: %s %s: %s" % ["ok  " if ok else "FAIL", device, text])
	if not ok:
		_failed += 1


func _file(slot: String) -> String:
	return FileAccess.get_file_as_string(SaveStore.parks_dir().path_join(slot + ".json"))


func _try(device: String, size: Vector2i) -> void:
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
	_shell.show_screen(UiAppShell.Screen.START)
	await _frames(4)
	# 1. The Sandbox card opens the setup page. Lake land, a new map, Start.
	await _tap_button((_shell.current as UiStartScreen).sandbox_button)
	await _frames(6)
	var page: UiSandboxPage = _shell.current as UiSandboxPage
	_say(device, page != null, "The Sandbox card opens the setup page")
	if page == null:
		await _close()
		return
	var seed_before: int = int(page.choices["seed"])
	await _tap_button(page.dice_button)
	await _frames(3)
	_say(device, int(page.choices["seed"]) != seed_before, "The dice roll a new map")
	await _tap_button(_chip(page, "terrain", "Lake"))
	await _frames(3)
	_say(device, str(page.choices["terrain"]) == "lake", "The Lake chip picks the land")
	await _snap(device, "1_setup")
	await _tap_button(page.start_button)
	await _frames(10)
	if not _guard.loaded(_shell, "start on %s" % device):
		await _close()
		return
	var first: UiParkScreen = _shell.park_screen
	_say(device, first.park.save_key == "sandbox_custom" and SaveStore.has_park("sandbox_custom"), "Start opens the park and saves it at once")
	first.set_speed(0)
	for i: int in 120:
		first.park.tick()
	# 2. Save as, under a name. The park ran a few ticks before it was paused.
	var saved_tick: int = first.park.clock.tick
	await _tap_button(first.hud.buttons[&"menu"])
	await _frames(4)
	await _tap_button(_find(first, "Save as"))
	await _frames(4)
	var list: UiSaveList = first.layers[first.layers.size() - 1] as UiSaveList
	_say(device, list != null and list.new_button != null, "Save as shows the list with New save")
	if list == null or list.new_button == null:
		await _close()
		return
	await _snap(device, "2_save_as")
	await _tap_button(list.new_button)
	await _frames(4)
	var sheet: UiSaveNameSheet = list._sub as UiSaveNameSheet
	_say(device, sheet != null, "New save asks for a name")
	if sheet == null:
		await _close()
		return
	sheet.field.text = NAME
	await _snap(device, "3_name")
	await _tap_button(sheet.accept_button)
	await _frames(4)
	var named: Array[Dictionary] = _used()
	_say(device, named.size() == 1 and str(named[0]["name"]) == NAME, "The save is kept under the name")
	# 3. Leave. The park keeps its own save.
	await _leave(first)
	var kept_first: String = _file("sandbox_custom")
	_say(device, _shell.screen_id != UiAppShell.Screen.PARK and not kept_first.is_empty(), "Save and leave goes back to a page, and the park is saved")
	# 4. A second sandbox park gets its own key and the first stays.
	_shell.show_screen(UiAppShell.Screen.SANDBOX)
	await _frames(6)
	page = _shell.current as UiSandboxPage
	await _tap_button(page.dice_button)
	await _tap_button(page.start_button)
	await _frames(10)
	if not _guard.loaded(_shell, "second start on %s" % device):
		await _close()
		return
	var second: UiParkScreen = _shell.park_screen
	_say(device, second.park.save_key == "sandbox_custom_2" and _file("sandbox_custom") == kept_first, "A second sandbox park has its own key and the first is as it was")
	second.set_speed(0)
	for i: int in 40:
		second.park.tick()
	# 5. Load the named save from the pause menu. The park has changes: asked.
	await _tap_button(second.hud.buttons[&"menu"])
	await _frames(4)
	await _tap_button(_find(second, "Load"))
	await _frames(4)
	var load_list: UiSaveList = second.layers[second.layers.size() - 1] as UiSaveList
	var row: Dictionary = _named_row(load_list)
	_say(device, load_list != null and not row.is_empty(), "Load lists the named save")
	if row.is_empty():
		await _close()
		return
	await _snap(device, "4_load")
	await _tap_button(row["open"] as UiButton)
	await _frames(4)
	var card: UiSaveOpenCard = load_list._sub as UiSaveOpenCard
	_say(device, card != null, "Opening over a park with changes asks first")
	if card == null:
		await _close()
		return
	await _snap(device, "5_ask")
	await _tap_button(card.save_button)
	await _frames(12)
	if not _guard.loaded(_shell, "load on %s" % device):
		await _close()
		return
	var third: UiParkScreen = _shell.park_screen
	_say(device, third != second and third.park.save_key == "sandbox_custom_3" and third.park.clock.tick == saved_tick, "The named save opens as its own park, at its own day (key %s, tick %d)" % [third.park.save_key, third.park.clock.tick])
	_say(device, _file("sandbox_custom") == kept_first and SaveStore.has_park("sandbox_custom_2"), "The other parks are as they were, the second was saved first")
	await _snap(device, "6_loaded")
	# 6. Delete the named save from the mode screen's list, after the question.
	await _leave(third)
	_shell.show_screen(UiAppShell.Screen.START)
	await _frames(4)
	var start: UiStartScreen = _shell.current as UiStartScreen
	await _tap_button(start.saves_button)
	await _frames(4)
	var all: UiSaveList = _shell.modal as UiSaveList
	var doomed: Dictionary = _named_row(all)
	if all == null or doomed.is_empty():
		_say(device, false, "The saved parks list shows the named save")
		await _close()
		return
	await _snap(device, "7_list")
	await _tap_button(doomed["delete"] as UiButton)
	await _frames(4)
	var ask: UiConfirm = all._sub as UiConfirm
	_say(device, ask != null and not _used().is_empty(), "Delete asks first and nothing is gone yet")
	if ask == null:
		await _close()
		return
	await _snap(device, "8_delete")
	await _tap_button(ask.accept_button)
	await _frames(6)
	_say(device, _used().is_empty() and SaveStore.has_park("sandbox_custom") and SaveStore.has_park("sandbox_custom_2") and SaveStore.has_park("sandbox_custom_3"), "Only the named save is gone, the three parks stay")
	await _close()


## The named saves of the sandbox that hold a park (the list has all ten places).
func _used() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in SaveStore.list_manual("sandbox"):
		if bool(entry.get("used", false)):
			out.append(entry)
	return out


## The row of the first save the player named.
func _named_row(list: UiSaveList) -> Dictionary:
	if list == null:
		return {}
	for row: Dictionary in list.rows:
		if UiSaveWords.is_manual(row["entry"]):
			return row
	return {}


func _chip(page: UiSandboxPage, key: String, label: String) -> UiButton:
	return _find(page.chips[key], label)


func _close() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


## The menu, then Save and leave.
func _leave(screen: UiParkScreen) -> void:
	# The pause menu can still be open after Save as.
	if _find(screen, "Save and leave") == null:
		await _tap_button(screen.hud.buttons[&"menu"])
		await _frames(4)
	await _tap_button(_find(screen, "Save and leave"))
	await _frames(8)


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
		print("finger saves: a button was not there to tap")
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
