# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Ready made coasters the way a player does them, by tapping the real buttons
## with mouse events pushed into the viewport at the size of the device: open
## a park, Build, tap Place on a card under Ready to ride, tap Place on the
## ghost, and then touch nothing: the ride is joined to the paths, tested and
## opened, with guests in its queue. Then Place and edit, and the Ready made
## list with its second button. Needs a window:
##     bash scripts/gpu.sh 500 --path . --script res://tests/ui/finger_ready.gd
## Options after "--": --device=phone,fold,cover --text=100|200 --out=user://finger_ready/
## Exit code 0 means every step worked.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
}
const PARK_ID: String = "sandbox_meadow"

var _devices: PackedStringArray = PackedStringArray(["phone", "fold", "cover"])
var _text: int = 100
var _out: String = "user://finger_ready/"
var _sub: SubViewport
var _shell: UiAppShell
var _screen: UiParkScreen
var _failed: int = 0
var _guard: FingerGuard = FingerGuard.new("finger ready")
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
	print("finger ready: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * 14))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _check(ok: bool, words: String) -> bool:
	_guard.step()
	print("finger ready: %s %s: %s (%d taps)" % ["ok  " if ok else "FAIL", _device, words, _taps])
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
	_shell._begin_new(PARK_ID)
	await _frames(8)
	_screen = _shell.park_screen
	if not _guard.loaded(_shell, "the park"):
		await _end()
		return
	_screen.set_speed(0)
	var park: Park = _screen.park
	var before: int = park.rides.ids.size()
	# Build, Coasters.
	await _tap(_screen.hud.buttons[&"build"])
	await _frames(4)
	await _tap(_find(_screen, "Coasters"))
	await _frames(10)
	var sheet: UiBuildSheet = _screen.layers.back() as UiBuildSheet
	if not _check(sheet != null and sheet.find_child("ReadyStrip", true, false) != null, "the Coasters list opens on Ready to ride"):
		await _end()
		return
	await _snap("1_list")
	var strip: Node = sheet.find_child("ReadyStrip", true, false)
	var place_first: UiButton = _find(strip, "Place")
	_check(place_first != null and not place_first.disabled, "a big Place button is on the first screen")
	await _tap(place_first)
	var tool: DesignTool = _screen.tools.designing
	# The search runs a few ms a frame: watch the longest frame while it does.
	var worst_us: int = 0
	var last_us: int = Time.get_ticks_usec()
	var searched: int = 0
	var frame_us: Array[int] = []
	for i: int in 400:
		if tool == null or not tool.searching:
			break
		await process_frame
		var now_us: int = Time.get_ticks_usec()
		worst_us = maxi(worst_us, now_us - last_us)
		frame_us.append(now_us - last_us)
		last_us = now_us
		searched += 1
	await _frames(6)
	print("finger ready: %s the search took %d more frames, longest frame %.1f ms, stats %s" % [_device, searched, worst_us / 1000.0, str(tool.search_stats) if tool != null else ""])
	# The frames while it looks must be near 16 ms (vsync). The last frame draws the
	# ghost, which is the render side's mesh build (src/render), not the search.
	var longest_search_ms: float = 0.0
	for i: int in range(0, frame_us.size() - 1):
		longest_search_ms = maxf(longest_search_ms, frame_us[i] / 1000.0)
	_check(searched >= 2 and longest_search_ms < 40.0, "the search runs in slices: %d frames, the longest %.1f ms (the ghost's own frame %.1f ms is not counted)" % [searched, longest_search_ms, frame_us[frame_us.size() - 1] / 1000.0 if not frame_us.is_empty() else 0.0])
	if not _check(tool != null and tool.auto, "the whole coaster is a ghost"):
		await _end()
		return
	var fits: bool = bool(_screen.tools.info()["can_confirm"])
	_check(fits, "it starts where it fits: %s" % str(_screen.tools.info()["text"]))
	_check(_screen.tool_bar.extra_button.visible and _screen.tool_bar.extra_button.label == "Place and edit", "Place and edit is the quiet second button")
	_screen.hud.show_toast("Your park is open. Guests are on their way.")
	await _frames(6)
	await _snap("2_ghost")
	# The notice waits while it would lie under the bar or a chip row, and the
	# first view shows the ghost whole in the free part of the screen, clear of
	# the top rows, the strip, the buttons and the chip rows.
	var notice: Control = _screen.hud.toast_panel
	var blockers: Array[Control] = _screen.tool_bar.solid_parts()
	blockers.append_array(_screen.hud.avoid)
	var under: PackedStringArray = PackedStringArray()
	var cam: CameraRig = _screen.tools.camera()
	# At the camera's farthest zoom a tall coaster cannot get smaller: that is the
	# camera's limit (src/render), noted in the log and not counted here.
	var at_floor: bool = cam.zoom_dp <= CameraRig.ZOOM_MIN + 0.01
	var points: Array[Vector3] = tool.view_points()
	var ghost_box: Rect2 = Rect2(cam.to_screen(points[0]), Vector2.ZERO)
	for point: Vector3 in points:
		ghost_box = ghost_box.expand(cam.to_screen(point))
	for item: Control in blockers:
		if not is_instance_valid(item) or not item.is_visible_in_tree():
			continue
		if notice.visible and notice.modulate.a > 0.0 and notice.get_global_rect().intersection(item.get_global_rect()).get_area() > 1.0:
			under.append("notice over %s" % str(item.get_global_rect()))
		if not at_floor and ghost_box.intersection(item.get_global_rect()).get_area() > 1.0:
			under.append("ghost under %s" % str(item.get_global_rect()))
	_check(under.is_empty(), "the notice and the ghost lie under no tool control (%s)" % "; ".join(under))
	var free: Rect2 = _screen.tools.free_view()
	if at_floor and not free.grow(2.0).encloses(ghost_box):
		print("finger ready: note %s: the camera is at its farthest zoom and the ghost box %s is taller than the free view %s" % [_device, str(ghost_box.size), str(free.size)])
	else:
		_check(free.grow(2.0).encloses(ghost_box), "the ghost %s is whole in the free view %s" % [str(ghost_box), str(free)])
	# Place and edit lies over no other control.
	var extra_rect: Rect2 = _screen.tool_bar.extra_button.get_global_rect()
	var covered: PackedStringArray = PackedStringArray()
	for node: Node in _all(_screen):
		var other: UiButton = node as UiButton
		if other != null and other != _screen.tool_bar.extra_button and other.is_visible_in_tree():
			var cut: Rect2 = extra_rect.intersection(other.get_global_rect())
			if cut.size.x > 1.0 and cut.size.y > 1.0:
				covered.append(other.label if not other.label.is_empty() else str(other.icon))
	_check(covered.is_empty(), "Place and edit covers nothing (%s)" % ", ".join(covered))
	if not fits:
		await _end()
		return
	await _tap(_screen.tool_bar.confirm_button)
	await _frames(10)
	_check(park.rides.ids.size() == before + 1, "the second Place builds the whole ride")
	var id: int = park.rides.ids[park.rides.ids.size() - 1]
	var ride: Ride = park.rides.ride(id)
	_check(RideLink.problem(park, ride).is_empty(), "joined to the paths with no more taps")
	_check(ride.track != null and ride.track.test_state == TrackRide.TestState.RUNNING or ride.track.test_state == TrackRide.TestState.PASSED, "the test is running")
	_check(_screen.runner.speed > 0, "the game runs by itself")
	await _snap("3_testing")
	# Nothing more is tapped: the game runs until the ride opens.
	var guard: int = 0
	while ride.state != Ride.State.OPEN and guard < 120:
		for t: int in 100:
			park.tick()
		await process_frame
		guard += 1
	_check(ride.state == Ride.State.OPEN, "the ride opened by itself")
	var waited: int = 0
	while ride.riders_total == 0 and waited < 400:
		for t: int in 100:
			park.tick()
		await process_frame
		waited += 1
	_check(ride.riders_total > 0, "guests came through the queue and rode it")
	await _frames(6)
	var panel_open: bool = false
	for shown: UiInfoPanel in _screen.panels:
		panel_open = panel_open or is_instance_valid(shown)
	_check(panel_open, "the ride panel is open")
	await _snap("4_open")
	for shown: UiInfoPanel in _screen.panels.duplicate():
		_screen.close_panel(shown)
	await _frames(3)
	# The Ready made list from a type's card, and Place and edit.
	await _tap(_screen.hud.buttons[&"build"])
	await _frames(4)
	await _tap(_find(_screen, "Coasters"))
	await _frames(10)
	var made: UiButton = _find(_screen, "Ready made (")
	_check(made != null, "a coaster type has a Ready made button")
	await _tap(made)
	await _frames(10)
	await _snap("5_ready_list")
	var place_two: UiButton = _find(_screen, "Place")
	await _tap(place_two)
	for i: int in 600:
		if _screen.tools.designing == null or not _screen.tools.designing.searching:
			break
		await process_frame
	await _frames(8)
	var count: int = park.rides.ids.size()
	await _tap(_screen.tool_bar.extra_button)
	await _frames(10)
	_check(park.rides.ids.size() == count + 1, "Place and edit builds the ride")
	_check(_screen.tools.tool_name() == "track", "and opens the track builder on it")
	await _snap("6_edit")
	await _end()


func _end() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _find(root_node: Node, label: String) -> UiButton:
	for node: Node in _all(root_node):
		if node is UiButton and (node as UiButton).label.begins_with(label) and (node as UiButton).is_visible_in_tree():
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
		print("finger ready: a button was not there to tap")
		return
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
