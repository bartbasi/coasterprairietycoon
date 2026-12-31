# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Connects a ride the way a player does on a phone: the real screens and the
## real camera at the size of the device, with touch events pushed into the
## viewport. Nothing here sends a command itself, so a break anywhere between
## the finger and the path graph shows. Needs a window. Takes under a minute:
##     bash scripts/gpu.sh 120 --path . --script res://tests/ui/finger_queue.gd
## Options after "--": --device=fold,phone --out=user://finger/
## Exit code 0 means every way of connecting worked on every device.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
## Another window taking the focus cancels a stroke, as it should on a phone.
## It must not look like a bug here, so a try that lost focus runs again.
const TRIES: int = 3
const WAYS: PackedStringArray = ["card", "drag_from_entrance", "drag_from_path", "sloppy_drag", "panel"]

var _devices: PackedStringArray = PackedStringArray(["fold", "cover", "phone"])
var _out: String = "user://finger/"
## Text size in percent, 100 to 200.
var _percent: int = 100
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
## Counts the steps and fails a run that did nothing or had no park screen.
var _guard: FingerGuard = FingerGuard.new("finger")
var _lost_focus: bool = false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_percent = int(arg.trim_prefix("--text="))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	root.focus_exited.connect(func() -> void: _lost_focus = true)
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		var spec: Dictionary = DEVICES[device]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = _percent
		UiSettings.apply_scale()
		for way: String in WAYS:
			for i: int in TRIES:
				var before: int = _failed
				_lost_focus = false
				await _try(device, spec["size"], way)
				if _failed == before or not _lost_focus or i == TRIES - 1:
					break
				print("finger: the window lost focus, trying again")
				_failed = before
	print("finger: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * WAYS.size()))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _try(device: String, size: Vector2i, way: String) -> void:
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
	_shell._begin_new("clover_meadow_slice")
	await _frames(4)
	var screen: UiParkScreen = _shell.park_screen
	if not _guard.loaded(_shell, "the park"):
		return
	var park: Park = screen.park
	# A carousel is placed (by command: where the ghost goes is not what this
	# script is about), then the gates the game suggests are taken by its own
	# buttons.
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 19, 27, 0))
	if made.ok:
		screen.tools.start_gates(int(made.data.get("id", 0)))
	await _frames(3)
	await _tap_button(screen.tool_bar.confirm_button)
	await _tap_button(screen.tool_bar.confirm_button)
	await _frames(3)
	var ride: Ride = park.rides.ride(park.rides.ids[0]) if not park.rides.ids.is_empty() else null
	if ride == null or ride.exit.x < 0:
		_say(device, way, false, "the ride or its gates were not placed")
		await _close()
		return
	var card: UiConfirm = _card(screen)
	if card == null:
		_say(device, way, false, "no card offered to connect the ride")
		await _close()
		return
	if way == "card":
		await _snap(device, "1_card")
	if way == "card":
		await _tap_button(card.accept_button)
	elif way == "panel":
		card.close()
		await _frames(2)
		screen.open_panel("ride", ride.id)
		await _frames(4)
		await _snap(device, "2_panel")
		await _tap_button((screen.panels[0] as UiRidePanel)._connect)
		await _frames(6)
		# The panel's button shows the card with the price first.
		var panel_card: UiConfirm = null
		for layer: Control in screen.layers:
			if is_instance_valid(layer) and layer is UiConfirm:
				panel_card = layer
		if panel_card != null:
			await _tap_button(panel_card.accept_button)
	else:
		await _tap_button(card.cancel_button)
		await _frames(30)
		if way == "drag_from_entrance":
			await _snap(device, "3_offer")
		var front: Vector2i = ride.entrance + World.DIRS[ride.entrance_dir]
		var goal: Vector2i = _nearest_path(park, front)
		var from: Vector2 = _screen_of(screen, ride.entrance)
		var to: Vector2 = _screen_of(screen, goal)
		if way == "drag_from_path":
			var t: Vector2 = from
			from = to
			to = t
		elif way == "sloppy_drag":
			# Half a tile off at the start, and short of the path at the end.
			from = _screen_of(screen, front) + Vector2(18, 10)
			to = to.lerp(from, 0.25)
		await _drag(from, to)
	await _frames(6)
	var problem: String = RideLink.problem(park, ride)
	var joined: bool = int(park.rides.find_links(park, ride)["join"]) != 0
	# A drag joins the queue. The tool then offers the exit path.
	if joined and problem == "exit_not_connected":
		await _snap(device, "4_exit_%s" % way)
		await _tap_button(screen.tool_bar.confirm_button)
		await _frames(6)
		problem = RideLink.problem(park, ride)
	_say(device, way, problem.is_empty(), problem if not problem.is_empty() else "connected")
	await _snap(device, "5_done_%s" % way)
	await _close()


func _say(device: String, way: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, way, text])
	if not ok:
		_failed += 1


func _close() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _card(screen: UiParkScreen) -> UiConfirm:
	for layer: Control in screen.layers:
		if is_instance_valid(layer) and layer is UiConfirm:
			return layer
	return null


func _nearest_path(park: Park, from: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n.kind == PathNode.KIND_PATH and (best.x < 0 or RideLink.steps(n.tile, from) < RideLink.steps(best, from)):
			best = n.tile
	return best


func _screen_of(screen: UiParkScreen, t: Vector2i) -> Vector2:
	var y: float = screen.park.world.tile_top(t)
	return screen.view.camera().to_screen(Vector3(t.x * 4.0 + 2.0, y, t.y * 4.0 + 2.0))


func _touch(at: Vector2, pressed: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = 0
	e.position = at
	e.pressed = pressed
	_sub.push_input(e, true)


## A button is pressed with a mouse event, which is what Godot makes of a
## touch on a control.
func _tap_button(button: UiButton) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		print("finger: a button was not there to tap")
		return
	# A panel that scrolls is scrolled to the button first, as a player would.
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


func _drag(from: Vector2, to: Vector2) -> void:
	_touch(from, true)
	await _frames(2)
	for i: int in 16:
		var e: InputEventScreenDrag = InputEventScreenDrag.new()
		e.index = 0
		e.position = from.lerp(to, float(i + 1) / 16.0)
		_sub.push_input(e, true)
		await _frames(1)
	_touch(to, false)
	await _frames(4)


func _snap(device: String, name_text: String) -> void:
	await _frames(3)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s.png" % [_out, device, name_text]))
