# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The Views popover the way a player uses it, on the Fold5 covers and inner
## screen: the real park screen at the size of the device, touch events pushed
## into the viewport. Every row is reachable (the list scrolls when it is
## taller than the screen), each overlay row switches its overlay and shows its
## legend chip in the free view clear of the bottom bar, a tap on the chip turns
## the overlay off, and Ride heights switches on. Needs a window:
##     bash scripts/gpu.sh 300 --path . --script res://tests/ui/finger_views.gd
## Options after "--": --device=cover,fold --text=100|200 --out=user://finger_views/
## Exit code 0 means everything worked.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4, "touch": 1},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "touch": 1},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6, "touch": 1},
	"windows": {"size": Vector2i(1280, 720), "density": 1.0, "touch": 0},
}

var _devices: PackedStringArray = PackedStringArray(["cover", "fold"])
var _out: String = "user://finger_views/"
var _percent: int = 100
var _device: String = ""
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
## Counts the steps and fails a run that did nothing or had no park screen.
var _guard: FingerGuard = FingerGuard.new("finger views")


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_percent = int(arg.trim_prefix("--text="))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		_device = device
		await _try(device)
	UiSettings.text_percent = 100
	UiSettings.apply_scale()
	print("finger views: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * 28))


func _check(ok: bool, words: String) -> bool:
	_guard.step()
	print("finger views: %s %s: %s" % ["ok  " if ok else "FAIL", _device, words])
	if not ok:
		_failed += 1
	return ok


func _try(device: String) -> void:
	var spec: Dictionary = DEVICES[device]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = int(spec["touch"])
	UiScale.has_inset_override = device == "phone" or device == "cover"
	UiScale.inset_override = Vector4(11, 0, 0, 5) if UiScale.has_inset_override else Vector4.ZERO
	UiSettings.text_percent = _percent
	UiSettings.apply_scale()
	_sub = SubViewport.new()
	_sub.size = spec["size"]
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	await _frames(1)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(6)
	if not _guard.loaded(_shell, "the park"):
		return
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	await _frames(2)
	await _open_views(screen)
	var popover: UiPopover = _popover(screen)
	if not _check(popover != null, "the Views button opens the popover (layers %d, Views at %s)" % [screen.layers.size(), str(screen.hud.rect_of(&"views"))]):
		await _snap("0_no_popover")
		return
	var labels: PackedStringArray = PackedStringArray()
	var reachable: bool = true
	var tall_enough: bool = true
	for button: UiButton in _buttons(popover):
		labels.append(button.label)
		popover._scroll.ensure_control_visible(button)
		await _frames(2)
		var rect: Rect2 = button.get_global_rect()
		reachable = reachable and Rect2(Vector2.ZERO, Vector2(_sub.size)).encloses(rect)
		tall_enough = tall_enough and rect.size.y >= UiScale.dp(48.0) - 1.0
	_check(labels.has("Ride heights") and labels.has("Guest happiness") and labels.has("Lit paths") and labels.has("No overlay"), "the popover lists Ride heights and the overlays: %s" % ", ".join(labels))
	_check(reachable, "every row can be scrolled onto the screen")
	_check(tall_enough, "every row is a 48 dp touch target")
	await _snap("1_popover")
	await _tap_label(popover, "Ride heights")
	await _frames(3)
	_check(screen.extras.heights_on, "Ride heights switches on")
	await _open_views(screen)
	popover = _popover(screen)
	var heights_active: bool = false
	for button: UiButton in _buttons(popover):
		if button.label == "Ride heights":
			heights_active = button.active
	_check(heights_active, "the Ride heights row shows it is on")
	await _tap_label(popover, "Ride heights")
	await _frames(2)
	_check(not screen.extras.heights_on, "a second tap switches it off")
	# Every overlay: its chip shows, sits in view, clear of the buttons, and a tap turns it off.
	for item: Dictionary in UiViewExtras.OVERLAYS:
		var kind: StringName = item["kind"]
		if kind == &"":
			continue
		await _open_views(screen)
		popover = _popover(screen)
		await _tap_label(popover, str(item["label"]))
		await _frames(4)
		var chip: UiButton = screen.extras.legend
		var ok: bool = _check(screen.extras.overlay == kind and chip != null and chip.label == str(item["label"]), "%s: the overlay is on and its legend chip says so" % item["label"])
		if not ok or chip == null:
			continue
		var rect: Rect2 = chip.get_global_rect()
		var inside: bool = Rect2(Vector2.ZERO, Vector2(_sub.size)).encloses(rect)
		var clear: bool = true
		var others: Array[UiButton] = []
		for key: Variant in screen.hud.buttons.keys():
			others.append(screen.hud.buttons[key] as UiButton)
		for key: Variant in screen.hud.speed_buttons.keys():
			others.append(screen.hud.speed_buttons[key] as UiButton)
		for other: UiButton in others:
			if other != null and other.is_visible_in_tree() and other.get_global_rect().intersects(rect):
				clear = false
		_check(inside and clear and rect.size.y >= UiScale.dp(48.0) - 1.0, "%s: the chip is on screen, clear of the buttons, 48 dp tall (%s)" % [item["label"], str(rect)])
		if kind == &"happiness":
			await _snap("2_happiness")
		await _tap_at(rect.get_center())
		await _frames(3)
		_check(screen.extras.overlay == &"", "%s: a tap on the chip turns it off" % item["label"])
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _open_views(screen: UiParkScreen) -> void:
	await _tap_at(screen.hud.rect_of(&"views").get_center())
	await _frames(4)


func _popover(screen: UiParkScreen) -> UiPopover:
	for layer: Control in screen.layers:
		if layer is UiPopover and is_instance_valid(layer):
			return layer as UiPopover
	return null


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is UiButton:
			out.append(n)
		for c: Node in n.get_children():
			stack.append(c)
	return out


func _tap_label(popover: UiPopover, label: String) -> void:
	for button: UiButton in _buttons(popover):
		if button.label == label:
			popover._scroll.ensure_control_visible(button)
			await _frames(3)
			await _tap_at(button.get_global_rect().get_center())
			return
	_check(false, "no row called %s" % label)


## A touch on a control arrives as a mouse event, which is what Godot makes of
## a touch on a control.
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


func _snap(name_text: String) -> void:
	await _frames(3)
	var suffix: String = "" if _percent == 100 else "_t%d" % _percent
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s%s.png" % [_out, _device, name_text, suffix]))
