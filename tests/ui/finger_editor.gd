# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The scenario editor the way a player uses it, by tapping the real buttons
## with mouse events pushed into the viewport at the size of the device: the
## mode screen's Scenario editor card, a new scenario, a drag on the map, the
## Content and Rules pages, a name, Test play and back, Save, leave, find it in
## My scenarios, Play it, leave, Edit it and find the name again. Needs a window:
##     bash scripts/gpu.sh 500 --path . --script res://tests/ui/finger_editor.gd
## Options after "--": --device=phone,fold --text=100|200 --out=user://finger_editor/
## Exit code 0 means every step worked. The scenario it saves is deleted at the end.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
const NAME: String = "Finger Hollow"

var _devices: PackedStringArray = PackedStringArray(["phone", "fold"])
var _text: int = 100
var _out: String = "user://finger_editor/"
var _sub: SubViewport
var _shell: UiAppShell
var _screen: UiParkScreen
var _failed: int = 0
## Counts the steps and fails a run that did nothing or had no park screen.
var _guard: FingerGuard = FingerGuard.new("finger editor")
var _taps: int = 0
var _device: String = ""
## Set when the Opening veil was on screen at the end of a frame.
var _saw_opening: bool = false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_text = int(arg.trim_prefix("--text="))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		var spec: Dictionary = DEVICES[device]
		_device = device
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = _text
		UiSettings.apply_scale()
		await _try(spec["size"])
	print("finger editor: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * 30))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
		if _shell != null and is_instance_valid(_shell) and _shell.find_child("Opening", true, false) != null:
			_saw_opening = true


func _check(ok: bool, words: String) -> bool:
	_guard.step()
	print("finger editor: %s %s: %s (%d taps)" % ["ok  " if ok else "FAIL", _device, words, _taps])
	if not ok:
		_failed += 1
	return ok


func _try(size: Vector2i) -> void:
	_taps = 0
	_sub = SubViewport.new()
	_sub.size = size
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	await _frames(1)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(4)
	await _tap(_find(_shell, "Play"))
	await _frames(3)
	# The mode card is one button with no label of its own: take it from the screen.
	var mode_screen: UiStartScreen = _shell.current as UiStartScreen
	await _tap(mode_screen.editor_button if mode_screen != null else null)
	await _frames(3)
	if not _check(_shell.screen_id == UiAppShell.Screen.EDITOR, "the Scenario editor card opens My scenarios"):
		await _end()
		return
	await _snap("1_list")
	# A kept scenario is never lost without a question.
	var kept: Park = UiEditorStart.new_session(_shell._library(), 32, 8)
	kept.execute(ScenarioEditArea.info("Finger Kept", "", 2))
	UiEditorWork.keep(kept)
	await _tap(_find(_shell, "Medium"))
	await _frames(4)
	var card: UiKeptCard = _find_kept_card()
	_check(card != null and _find(card, "Go on with it") != null and _find(card, "Save it and start new") != null and _find(card, "Throw it away") != null, "starting new asks about the kept scenario first")
	_check(_shell.screen_id == UiAppShell.Screen.EDITOR, "nothing started while the question is open")
	await _snap("1b_kept_card")
	_saw_opening = false
	await _tap(_find(_shell, "Throw it away"))
	await _frames(8)
	_check(UiEditorWork.pending(_shell._library()).is_empty(), "Throw it away forgets it, and the new scenario starts")
	_check(_saw_opening, "Opening... was on screen while the scenario was made")
	_screen = _shell.park_screen
	if not _check(_screen != null and _screen.editor_mode, "Medium opens a new scenario"):
		await _end()
		return
	var park: Park = _screen.park
	var editor: UiEditor = _screen.editor
	_check(not _screen.hud.cash_button.visible, "no cash in the editor")
	_check(ScenarioEditor.problems(park).is_empty(), "a new scenario has nothing missing")
	# Map: For sale, then drag a rectangle over the ground.
	await _tap(editor.chips[1])
	await _tap(editor.strip_chips["sale"])
	await _frames(3)
	var before: int = _count(park.scenario.draft.sale)
	await _drag(Vector2(_sub.size) * Vector2(0.4, 0.55), Vector2(_sub.size) * Vector2(0.55, 0.7))
	await _frames(3)
	var place: UiButton = _find(_screen, "Place")
	if place != null and not place.disabled:
		await _tap(place)
	await _frames(3)
	_check(_count(park.scenario.draft.sale) > before, "a drag marked land for sale (%d tiles)" % _count(park.scenario.draft.sale))
	await _snap("2_map")
	# Land for sale under a path is a problem the rail shows. Undo clears it.
	if not ScenarioEditor.problems(park).is_empty():
		_check(editor.chips[2].sub_label == "Needs work", "the Park step says it needs work")
		await _tap(_screen.hud.buttons[&"undo"])
		await _frames(3)
		_check(ScenarioEditor.problems(park).is_empty() and editor.chips[2].sub_label == "Done", "Undo takes the problem away")
	# Content: everything available, then a ride group opened.
	await _tap(editor.chips[3])
	await _frames(3)
	_check(editor.page is UiEditorContentPage, "step 3 opens the Content page")
	await _tap(_find(editor.page, "Everything available"))
	await _tap(_find_prefix(editor.page, "Coasters"))
	await _frames(3)
	await _snap("3_content")
	await _tap(_find(editor.page, "Done"))
	await _frames(3)
	# Rules: a different goal.
	await _tap(editor.chips[4])
	await _frames(3)
	_check(editor.page is UiEditorRulesPage, "step 4 opens the Rules page")
	await _tap(_find(editor.page, "Park value"))
	await _frames(3)
	_check(str(park.scenario.draft.objective.get("kind", "")) == "park_value", "the goal is a park value")
	await _tap(_find(editor.page, "More settings"))
	await _frames(3)
	await _snap("4_rules")
	await _tap(_find(editor.page, "Done"))
	await _frames(3)
	# Name, then Test play.
	await _tap(editor.chips[5])
	await _frames(3)
	var named: UiEditorNamePage = editor.page as UiEditorNamePage
	if not _check(named != null, "step 5 opens the Name page"):
		await _end()
		return
	named.name_field.text = NAME
	named.name_field.text_changed.emit(NAME)
	await _frames(2)
	var before_hash: String = SaveStore.state_hash(park)
	_check(_count_of(_shell, "ParkView") == 1 and _count_of(_shell, "DirectionalLight3D") == 1 and _count_of(_shell, "WorldEnvironment") == 1, "the editor has one view, one sun, one environment")
	_saw_opening = false
	await _tap(named.test_button)
	await _frames(8)
	_check(_saw_opening, "Opening... was on screen before the test play")
	_check(_count_of(_shell, "ParkView") == 1 and _count_of(_shell, "DirectionalLight3D") == 1 and _count_of(_shell, "WorldEnvironment") == 1, "test play has one view, one sun, one environment (%d, %d, %d)" % [_count_of(_shell, "ParkView"), _count_of(_shell, "DirectionalLight3D"), _count_of(_shell, "WorldEnvironment")])
	_check(not _screen.is_inside_tree(), "the editor screen waits outside the tree")
	var testing: UiParkScreen = _shell.park_screen
	_check(testing != null and testing != _screen and testing.test_mode, "Test play opens the scenario")
	await _snap("5_test")
	await _tap(_find(testing, "Back to editor") if _find(testing, "Back to editor") != null else _find(testing, "Editor"))
	await _frames(6)
	_check(_shell.park_screen == _screen and _screen.is_inside_tree(), "Back to editor puts the editor back")
	_check(_count_of(_shell, "ParkView") == 1 and _count_of(_shell, "DirectionalLight3D") == 1 and _count_of(_shell, "WorldEnvironment") == 1, "one view, one sun, one environment again")
	_check(SaveStore.state_hash(park) == before_hash, "the session is the same")
	# Save.
	named = editor.page as UiEditorNamePage
	if named == null:
		await _tap(editor.chips[5])
		await _frames(3)
		named = editor.page as UiEditorNamePage
	await _tap(named.save_button)
	await _frames(3)
	_check(not editor.has_changes() and _slot_named(NAME) != "", "Save writes the scenario [%s] changes %s" % [editor.message, str(editor.has_changes())])
	# Leave through the menu.
	await _tap(_screen.hud.buttons[&"menu"])
	await _frames(3)
	await _tap(_find(_shell, "Leave"))
	await _frames(6)
	_check(_shell.screen_id == UiAppShell.Screen.EDITOR, "Leave returns to My scenarios")
	var slot: String = _slot_named(NAME)
	var list: UiScenarioList = _shell.current as UiScenarioList
	_check(list != null and list.rows.has(slot), "the scenario is in the list")
	if list == null or not list.rows.has(slot):
		await _end()
		return
	await _snap("6_list_with_one")
	# Play it, leave, then Edit it.
	await _tap(list.rows[slot]["play"])
	await _frames(8)
	_check(_shell.park_screen != null and not _shell.park_screen.editor_mode, "Play opens the scenario as a park")
	_shell.park_screen.set_speed(0)
	await _snap("7_play")
	_shell._leave_park()
	await _frames(6)
	list = _shell.current as UiScenarioList
	if list == null or not list.rows.has(slot):
		_check(false, "back at My scenarios after playing")
		await _end()
		return
	_saw_opening = false
	await _tap(list.rows[slot]["edit"])
	await _frames(8)
	_check(_saw_opening, "Opening... was on screen while Edit opened it")
	_screen = _shell.park_screen
	_check(_screen != null and _screen.editor_mode and _screen.park.scenario.draft.name == NAME, "Edit reopens it with its name")
	await _end()


func _find_kept_card() -> UiKeptCard:
	for n: Node in _all(_shell):
		if n is UiKeptCard:
			return n
	return null


func _count_of(node: Node, kind: String) -> int:
	var n: int = 0
	if node.is_class(kind) or (node.get_script() != null and (node.get_script() as Script).get_global_name() == kind):
		n = 1
	for c: Node in node.get_children():
		n += _count_of(c, kind)
	return n


func _count(grid: PackedInt32Array) -> int:
	var n: int = 0
	for v: int in grid:
		if v != 0:
			n += 1
	return n


func _end() -> void:
	for entry: Dictionary in ScenarioStore.list_scenarios(_shell._library()):
		if str(entry["name"]) == NAME:
			ScenarioStore.delete_scenario(str(entry["slot"]))
	_check(_slot_named(NAME) == "", "the test scenario is deleted again")
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _slot_named(name_text: String) -> String:
	for entry: Dictionary in ScenarioStore.list_scenarios(_shell._library()):
		if str(entry["name"]) == name_text:
			return str(entry["slot"])
	return ""


func _find(root_node: Node, label: String) -> UiButton:
	if root_node == null:
		return null
	for node: Node in _all(root_node):
		if node is UiButton and (node as UiButton).label == label and (node as UiButton).is_visible_in_tree():
			return node
	return null


func _find_prefix(root_node: Node, prefix: String) -> UiButton:
	for node: Node in _all(root_node):
		if node is UiButton and (node as UiButton).label.begins_with(prefix) and (node as UiButton).is_visible_in_tree():
			return node
	return null


func _all(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		for c: Node in n.get_children():
			stack.append(c)
	return out


func _tap(button: UiButton) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		print("finger editor: a button was not there to tap")
		return
	var up: Node = button.get_parent()
	while up != null:
		if up is ScrollContainer:
			(up as ScrollContainer).ensure_control_visible(button)
		up = up.get_parent()
	await _frames(2)
	_taps += 1
	await _press(button.get_global_rect().get_center(), button.get_global_rect().get_center())


func _drag(from: Vector2, to: Vector2) -> void:
	_taps += 1
	await _press(from, to)


func _press(from: Vector2, to: Vector2) -> void:
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = from
	down.global_position = from
	down.pressed = true
	_sub.push_input(down, true)
	await _frames(2)
	var steps: int = 6 if from != to else 0
	for i: int in steps:
		var move: InputEventMouseMotion = InputEventMouseMotion.new()
		move.position = from.lerp(to, float(i + 1) / steps)
		move.global_position = move.position
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		_sub.push_input(move, true)
		await _frames(1)
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = to
	up.global_position = to
	up.pressed = false
	_sub.push_input(up, true)
	await _frames(4)


func _snap(name_text: String) -> void:
	await _frames(3)
	var suffix: String = "" if _text == 100 else "_t%d" % _text
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s%s.png" % [_out, _device, name_text, suffix]))
