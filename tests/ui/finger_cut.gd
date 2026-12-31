# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A ride loses its exit path while the park runs: it closes by itself, the news
## line says so, a tap on the news line opens the ride's panel, and one tap on
## Connect joins it again. Real screens at the size of the device, with mouse
## events pushed into the viewport. Needs a window:
##     bash scripts/gpu.sh 300 --path . --script res://tests/ui/finger_cut.gd -- --device=cover,fold --text=200
## Options after "--": --device=cover,fold,phone --text=100 --out=user://finger_cut/
## Exit code 0 means every step worked on every device. A run where the park
## screen did not load fails (FingerGuard).

const DEVICES: Dictionary = {
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
const STEPS_PER_DEVICE: int = 7

var _devices: PackedStringArray = PackedStringArray(["cover", "fold"])
var _out: String = "user://finger_cut/"
var _percent: int = 100
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
var _guard: FingerGuard = FingerGuard.new("finger cut")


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
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		var spec: Dictionary = DEVICES[device]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = _percent
		UiSettings.apply_scale()
		await _try(device, spec["size"])
	print("finger cut: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * STEPS_PER_DEVICE))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _say(device: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger cut: %s %s: %s" % ["ok  " if ok else "FAIL", device, text])
	if not ok:
		_failed += 1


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
	_shell._begin_new("clover_meadow_slice")
	await _frames(4)
	if not _guard.loaded(_shell, "the park on %s" % device):
		await _close()
		return
	var screen: UiParkScreen = _shell.park_screen
	var park: Park = screen.park
	screen.set_speed(0)
	# A ride with its gates, joined and open, as a player leaves it.
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 19, 27, 0))
	var ride: Ride = park.rides.ride(int(made.data.get("id", 0))) if made.ok else null
	if ride == null:
		_say(device, false, "the ride was not placed: %s" % made.error)
		await _close()
		return
	# The one tap: gates, paths, open (the plan card, as the screen shows it).
	screen._on_queue_offered(ride.id)
	await _frames(4)
	var card: UiConfirm = _card(screen)
	if card != null:
		await _tap_button(card.accept_button)
	await _frames(4)
	var open_card: UiConfirm = _card(screen)
	if open_card != null:
		await _tap_button(open_card.accept_button)
	await _frames(4)
	_say(device, ride.state == Ride.State.OPEN, "the ride is joined and open (%s)" % RideLink.problem(park, ride))
	if ride.state != Ride.State.OPEN:
		await _close()
		return
	# Cut the exit path where it leaves the exit.
	var exit_node: int = int(park.rides.find_links(park, ride)["exit"])
	var cut: CommandResult = park.execute(WorldArea.path_remove([exit_node]))
	_say(device, cut.ok and RideLink.problem(park, ride) != "", "the exit path is cut (%s)" % cut.error)
	screen.set_speed(4)
	var waited: int = 0
	while waited < 900 and (screen._news.is_empty() or not str(screen._news[0]).contains("closed")):
		await _frames(1)
		waited += 1
	var told: bool = not screen._news.is_empty() and str(screen._news[0]).contains("closed")
	_say(device, told, "the ride closed and the news says so: %s" % (str(screen._news[0]) if told else "nothing after %d frames" % waited))
	if not told:
		await _close()
		return
	screen.set_speed(0)
	await _frames(3)
	await _snap(device, "1_news")
	# Tap the news line.
	var toast: Control = screen.hud.toast_panel
	_say(device, toast.visible and toast.mouse_filter == Control.MOUSE_FILTER_STOP, "the news line is there and takes a tap")
	await _tap_at(toast.get_global_rect().get_center())
	await _frames(6)
	var panel: UiRidePanel = null
	for p: UiInfoPanel in screen.panels:
		if p is UiRidePanel and p.object_id == ride.id:
			panel = p
	_say(device, panel != null, "a tap on the news line opens the ride's panel")
	if panel == null:
		await _close()
		return
	await _snap(device, "2_panel")
	# Connect shows its card first, with the price. One more tap joins it again
	# and opens it.
	await _tap_button(panel._connect)
	await _frames(6)
	var plan_card: UiConfirm = _card(screen)
	_say(device, plan_card != null and _all_text(plan_card).contains("It costs"), "Connect shows the card with the price first")
	if plan_card == null:
		await _close()
		return
	await _tap_button(plan_card.accept_button)
	await _frames(6)
	_say(device, RideLink.problem(park, ride).is_empty() and ride.state == Ride.State.OPEN, "one tap joined it again and it is open (%s, state %d)" % [RideLink.problem(park, ride), ride.state])
	await _snap(device, "3_joined")
	await _close()


func _all_text(node: Node) -> String:
	var out: String = node.text if node is Label else ""
	for child: Node in node.get_children():
		out += " " + _all_text(child)
	return out


func _close() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _card(screen: UiParkScreen) -> UiConfirm:
	for layer: Control in screen.layers:
		if is_instance_valid(layer) and layer is UiConfirm:
			return layer
	return null


func _tap_at(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = pressed
		_sub.push_input(e, true)
		await _frames(2)
	await _frames(2)


func _tap_button(button: UiButton) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		print("finger cut: a button was not there to tap")
		return
	var up: Node = button.get_parent()
	while up != null and not (up is ScrollContainer):
		up = up.get_parent()
	if up != null:
		(up as ScrollContainer).ensure_control_visible(button)
		await _frames(3)
	await _tap_at(button.get_global_rect().get_center())


func _snap(device: String, name_text: String) -> void:
	await _frames(3)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s.png" % [_out, device, name_text]))
