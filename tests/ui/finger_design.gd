# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The track designer and saved designs the way a player does them, by tapping
## the real buttons with mouse events pushed into the viewport at the size of
## the device: open the designer from the mode screen, build and test a coaster
## on the empty field, save it from the result card, leave, find it in the
## list, go to a park, place it turned once, undo, place it again. The only
## thing typed is the name. Needs a window:
##     bash scripts/gpu.sh 500 --path . --script res://tests/ui/finger_design.gd
## Options after "--": --device=phone,fold --text=100|200 --out=user://finger_design/
## Exit code 0 means every step worked. The design it saves is deleted at the end.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
}
const NAME: String = "Finger Looper"
## A small junior coaster: up a lift, round a half turn, down, and home.
const TYPE: String = "junior_coaster"
const PLAN: Array = [["s0", 1], ["lift", 4], ["s0", 1], ["t1", 2], ["s-1", 4], ["s0", 1]]

var _devices: PackedStringArray = PackedStringArray(["phone", "fold"])
var _text: int = 100
var _out: String = "user://finger_design/"
var _sub: SubViewport
var _shell: UiAppShell
var _screen: UiParkScreen
var _failed: int = 0
## Counts the steps and fails a run that did nothing or had no park screen.
var _guard: FingerGuard = FingerGuard.new("finger design")
var _taps: int = 0
var _device: String = ""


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
	print("finger design: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * 28))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _check(ok: bool, words: String) -> bool:
	_guard.step()
	print("finger design: %s %s: %s (%d taps)" % ["ok  " if ok else "FAIL", _device, words, _taps])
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
	var slot: String = ""
	# The front door, the mode screen, the designer page.
	await _tap(_find(_shell, "Play"))
	await _frames(3)
	# The mode card is one button with no label of its own: take it from the screen.
	var mode_screen: UiStartScreen = _shell.current as UiStartScreen
	await _tap(mode_screen.designer_button if mode_screen != null else null)
	await _frames(3)
	if not _check(_shell.screen_id == UiAppShell.Screen.DESIGNER, "the Track designer card opens the designer page"):
		await _end(slot)
		return
	await _snap("1_designer_page")
	await _tap(_find(_shell, "New design"))
	await _frames(6)
	_screen = _shell.park_screen
	if not _check(_screen != null and _screen.designer_mode, "New design opens the field"):
		await _end(slot)
		return
	var park: Park = _screen.park
	_screen.set_speed(0)
	_check(not _screen.hud.cash_button.visible and not _screen.hud.buttons[&"paths"].visible, "the HUD has no cash and no paths")
	# Build, then the looping coaster. The designer lists tracked rides only.
	await _tap(_screen.hud.buttons[&"build"])
	await _frames(4)
	var card_button: UiButton = _card_button(TYPE)
	for i: int in 30:
		if card_button != null:
			break
		await _frames(2)
		card_button = _card_button(TYPE)
	if not _check(card_button != null, "the junior coaster is in the Build list"):
		await _end(slot)
		return
	var sheet: UiBuildSheet = _screen.layers.back() as UiBuildSheet
	if sheet != null and not _screen.get_viewport_rect().encloses(card_button.get_global_rect()):
		sheet._scroller.ensure_control_visible(card_button)
		_taps += 1
		await _frames(4)
	await _tap(card_button)
	await _frames(6)
	var panel: UiTrackPanel = _screen.track_panel
	for turn: int in 4:
		await _tap_id(&"build")
		await _frames(2)
		if _screen.tools.track != null and _screen.tools.track.ride_id != 0:
			break
		await _tap_id(&"t1")
	var ride_id: int = _screen.tools.track.ride_id if _screen.tools.track != null else 0
	if not _check(ride_id != 0, "the station is built"):
		await _end(slot)
		return
	var ride: Ride = park.rides.ride(ride_id)
	for step: Array in PLAN:
		var key: String = str(step[0])
		for i: int in int(step[1]):
			if key == "lift":
				await _tap_id(&"s1")
				if str(_screen.tools.track.selection.get("modifier", "")) != "lift":
					await _tap_id(&"lift")
			else:
				await _tap_id(StringName(key))
			await _tap_id(&"build")
	await _tap_id(&"context")
	var waited: int = 0
	while _screen.tools.track.is_searching() and waited < 900:
		await _frames(1)
		waited += 1
	await _tap_id(&"build")
	_check(ride.track.is_circuit_complete(), "the circuit is closed: %s" % str(_screen.tools.track.readout().get("line1")))
	for i: int in 3:
		if not str(panel.controls[&"build"].label).begins_with("Place"):
			break
		await _tap_id(&"build")
	await _frames(3)
	_check(not _screen._save_chip.visible, "no Save design button before a test")
	await _snap("2_track")
	# The test starts the clock by itself, at 4x.
	var fast: bool = false
	var starter: UiButton = panel.controls[&"context"]
	await _tap(starter)
	for i: int in 90:
		fast = fast or _screen.runner.speed == 4
		if fast:
			break
		await process_frame
	_check(fast, "the test runs at 4x on its own")
	var guard: int = 0
	while ride.track.test_state != TrackRide.TestState.PASSED and ride.track.test_state != TrackRide.TestState.FAILED and guard < 400:
		for t: int in 200:
			park.tick()
		await process_frame
		guard += 1
	for seg: TrackSegment in ride.track.segments:
		print("finger design: piece %s flags %d" % [seg.piece, seg.flags])
	print("finger design: test state %s, fail '%s', excitement %d" % [str(ride.track.test_state), ride.test_fail, ride.excitement])
	var result: UiTestCard = null
	for i: int in 90:
		result = _result_card()
		if result != null:
			break
		await _frames(1)
	if not _check(ride.track.test_state == TrackRide.TestState.PASSED and result != null, "the test passed and the card showed"):
		await _end(slot)
		return
	await _snap("3_result")
	var save_button: UiButton = _first_of(result, UiDesignSaveButton)
	if not _check(save_button != null and not save_button.disabled, "the result card has Save design"):
		await _end(slot)
		return
	await _tap(save_button)
	await _frames(4)
	var name_sheet: UiDesignNameSheet = _name_sheet()
	if not _check(name_sheet != null, "Save design opens the name sheet"):
		await _end(slot)
		return
	name_sheet.field.text = NAME
	name_sheet.field.text_changed.emit(NAME)
	await _frames(2)
	await _snap("4_name")
	await _tap(name_sheet.accept_button)
	await _frames(4)
	slot = _slot_named(NAME)
	_check(not slot.is_empty(), "the design is in the store")
	# Close the card, leave the field, find the design in the list.
	await _tap(_find(result, "Keep building"))
	await _frames(3)
	await _tap_id(&"close")
	await _frames(3)
	_check(_screen.hud.visible, "the HUD is back after the builder")
	await _tap(_screen.hud.buttons[&"menu"])
	await _frames(4)
	await _tap(_find(_screen, "Save and leave"))
	await _frames(6)
	_check(_shell.screen_id == UiAppShell.Screen.DESIGNER, "leaving goes back to the designer page")
	var page: UiDesignerPage = _shell.current as UiDesignerPage
	_check(page != null and page.rows.has(slot) and page.rows[slot].has("delete"), "the saved design has its row, with Delete")
	await _snap("5_list")
	# A park: Build, Designs, Place.
	_shell._close_modal()
	_shell._begin_new("sandbox_meadow")
	await _frames(6)
	_screen = _shell.park_screen
	if not _guard.loaded(_shell, "the park"):
		return
	_screen.set_speed(0)
	park = _screen.park
	var before: int = park.rides.ids.size()
	await _place_from_list(slot, before, 1, true)
	# The ride's panel opened over the left side, where Undo is. Close it first.
	for shown: UiInfoPanel in _screen.panels.duplicate():
		for node: Node in _all(shown):
			if node is UiButton and (node as UiButton).icon == &"close" and (node as UiButton).is_visible_in_tree():
				await _tap(node as UiButton)
				break
	await _frames(4)
	print("finger design: undo says '%s', can_undo %s, button disabled %s, visible %s" % [_screen.tools.undo_text(), str(_screen.tools.can_undo()), str(_screen.hud.buttons[&"undo"].disabled), str(_screen.hud.buttons[&"undo"].is_visible_in_tree())])
	await _tap(_screen.hud.buttons[&"undo"])
	await _frames(4)
	_check(park.rides.ids.size() == before, "one Undo takes the whole ride away")
	await _place_from_list(slot, before, 0, false)
	await _end(slot)


## Build, the Designs chip, the card of the design, Place, then Turn the given
## number of times and Place again. Checks that the ride was built.
func _place_from_list(slot: String, before: int, turns: int, first: bool) -> void:
	var park: Park = _screen.park
	await _tap(_screen.hud.buttons[&"build"])
	await _frames(4)
	await _tap(_find(_screen, "My designs"))
	await _frames(4)
	var sheet: UiBuildSheet = _screen.layers.back() as UiBuildSheet
	var go: UiButton = null
	if sheet != null:
		for node: Node in _all(sheet):
			if node is PanelContainer and node.has_meta(&"slot") and str(node.get_meta(&"slot")) == slot:
				go = _first_of(node, UiButton)
	if not _check(go != null and not go.disabled, "the design is listed and can be placed (%s)" % ("not listed" if go == null else ("ok" if not go.disabled else go.reason))):
		await _snap("6_designs_list_problem")
		return
	if first:
		await _snap("6_designs_list")
	await _tap(go)
	await _frames(5)
	var tool: DesignTool = _screen.tools.designing
	for i: int in 300:
		if tool == null or not tool.searching:
			break
		await _frames(1)
	if not _check(tool != null, "the whole layout is a ghost"):
		return
	# The ghost starts at the middle of the view. Move it to a spot where it fits.
	if not bool(_screen.tools.info()["can_confirm"]):
		print("finger design: at the start the ghost says: %s" % str(_screen.tools.info()["text"]))
		_find_spot(tool)
		await _frames(3)
	for i: int in turns:
		await _tap(_screen.tool_bar.rotate_button)
		await _frames(3)
		if not bool(_screen.tools.info()["can_confirm"]):
			_find_spot(tool)
			await _frames(3)
	if turns > 0:
		_check(tool.rot == turns, "the ghost is turned %d time" % turns)
	await _snap("7_ghost" if first else "9_ghost_again")
	var ok: bool = bool(_screen.tools.info()["can_confirm"])
	_check(ok, "the ghost fits and says: %s" % str(_screen.tools.info()["text"]))
	if not ok:
		await _tap(_screen.tool_bar.cancel_button)
		return
	await _tap(_screen.tool_bar.confirm_button)
	await _frames(8)
	_check(park.rides.ids.size() == before + 1, "Place builds the whole ride")
	_check(_screen.tools.tool_name() == "", "the tool closed itself")
	await _snap("8_placed" if first else "10_placed_again")


## Slides the ghost over a ring of tiles until the check passes.
func _find_spot(tool: DesignTool) -> void:
	var w: World = _screen.park.world
	@warning_ignore("integer_division")
	var middle: Vector2i = Vector2i(w.width / 2, w.height / 2)
	for radius: int in range(0, 40, 3):
		for dy: int in range(-radius, radius + 1, 3):
			for dx: int in range(-radius, radius + 1, 3):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				tool._tile = middle + Vector2i(dx, dy)
				tool._recheck()
				if bool(_screen.tools.info()["can_confirm"]):
					print("finger design: moved the ghost to %s" % str(tool._tile))
					tool.fit_view()
					return


func _end(slot: String) -> void:
	if not slot.is_empty():
		var why: String = DesignStore.delete_design(slot)
		_check(why.is_empty(), "the test design is deleted again")
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _slot_named(name_text: String) -> String:
	for entry: Dictionary in DesignStore.list_designs(_shell._library()):
		if (entry["design"] as TrackDesign).name == name_text and not bool(entry["built_in"]):
			return str(entry["slot"])
	return ""


func _name_sheet() -> UiDesignNameSheet:
	for layer: Control in _screen.layers:
		if is_instance_valid(layer) and layer is UiDesignNameSheet:
			return layer
	return null


func _result_card() -> UiTestCard:
	for layer: Node in _screen.track_panel.get_children():
		if layer is UiTestCard and is_instance_valid(layer):
			return layer
	return null


func _card_button(type_id: String) -> UiButton:
	var def: RideDef = _screen.park.defs.rides.get(type_id)
	if def == null:
		return null
	var name_label: Label = null
	for node: Node in _all(_screen):
		if node is Label and (node as Label).text == def.name and (node as Label).is_visible_in_tree():
			name_label = node
			break
	if name_label == null:
		return null
	var card: Node = name_label.get_parent()
	while card != null and _find(card, "New track") == null:
		card = card.get_parent()
	return _find(card, "New track") if card != null else null


func _first_of(root_node: Node, kind: Variant) -> UiButton:
	for node: Node in _all(root_node):
		if is_instance_of(node, kind) and node is UiButton and (node as UiButton).is_visible_in_tree():
			return node
	return null


func _find(root_node: Node, label: String) -> UiButton:
	for node: Node in _all(root_node):
		if node is UiButton and (node as UiButton).label == label and (node as UiButton).is_visible_in_tree():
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


func _tap_id(id: StringName) -> void:
	var panel: UiTrackPanel = _screen.track_panel
	var button: UiButton = panel.controls.get(id) if panel != null else null
	if button == null or not button.is_visible_in_tree() or button.disabled:
		return
	await _tap(button)


func _tap(button: UiButton) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		print("finger design: a button was not there to tap")
		return
	# A tall card scrolls: bring the button into view first, as a swipe would.
	var up: Node = button.get_parent()
	while up != null:
		if up is ScrollContainer:
			(up as ScrollContainer).ensure_control_visible(button)
		up = up.get_parent()
	await _frames(2)
	_taps += 1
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


func _snap(name_text: String) -> void:
	await _frames(3)
	var suffix: String = "" if _text == 100 else "_t%d" % _text
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s%s.png" % [_out, _device, name_text, suffix]))
