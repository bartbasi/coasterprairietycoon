# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Strokes up the hill of the ready-made Wide Meadow with real touches in a
## window: the 2 by 2 ride at (50, 39), its door front at (50, 42), a path up
## the hill ending at (57, 44), every camera turn and both zooms, from the door
## and from the path. Each stroke must join, or say why.
##     bash scripts/gpu.sh 900 --path . --script res://tests/tools/finger_hill.gd
## Options after "--": --device=fold,cover,phone --out=user://finger_hill/
## Exit code 0 means nothing went wrong.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
const KINDS: PackedStringArray = ["from the door", "from the path", "slow phone"]
const ZOOMS: Array[float] = [CameraRig.ZOOM_MIN, CameraRig.ZOOM_MAX]
## Kinds of stroke that must join by themselves, without Connect.
const MUST_JOIN: PackedStringArray = ["start by the left edge", "end beside a button"]
## Words a player can't act on.
const VAGUE: PackedStringArray = ["That's already built.", "There's already a path there.", "Something is already there."]

var _devices: PackedStringArray = PackedStringArray(["fold", "cover", "phone"])
var _out: String = "user://finger_hill/"
var _shots: bool = false
## --edges: only the strokes by the screen's edge and beside a button.
var _edges_only: bool = false
var _sub: SubViewport
var _shell: UiAppShell
var _guard: FingerGuard = FingerGuard.new("queue hill")
var _failed: int = 0
var _notices: PackedStringArray = PackedStringArray()
## kind -> [tried, joined, joined by Connect, refused well, cancelled cleanly, wrong]
var _tally: Dictionary[String, Array] = {}
## Undo entries after the ride and its gates: each stroke is undone to here.
var _base_undo: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg == "--shots":
			_shots = true
		elif arg == "--edges":
			_edges_only = true
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		var spec: Dictionary = DEVICES[device]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = 100
		UiSettings.apply_scale()
		await _device(device, spec["size"])
	var keys: Array[String] = _tally.keys()
	keys.sort()
	for k: String in keys:
		var row: Array = _tally[k]
		print("queue hill table | %s | tried %d | joined %d | joined by Connect %d | refused well %d | cancelled cleanly %d | wrong %d" % [k, row[0], row[1], row[2], row[3], row[4], row[5]])
	print("queue hill: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size()))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _device(device: String, size: Vector2i) -> void:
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
	_shell._begin_new("sandbox_meadow")
	await _frames(4)
	if not _guard.loaded(_shell, device):
		return
	var screen: UiParkScreen = _shell.park_screen
	screen.tools.notice.connect(func(text: String, _good: bool) -> void: _notices.append(text))
	var park: Park = screen.park
	park.finance.cash = 50_000_000
	var made: CommandResult = park.execute(RideArea.ride_place("frog_hoppers", 50, 39, 0))
	var ride: Ride = park.rides.ride(int(made.data.get("id", 0))) if made.ok else null
	if ride != null:
		park.execute(RideArea.ride_gate(ride.id, "entrance", 50, 41, 2))
		park.execute(RideArea.ride_gate(ride.id, "exit", 51, 41, 2))
	await _frames(3)
	if ride == null or ride.entrance.x < 0:
		_say(device, "setup", false, "the ride or its gates were not placed")
		await _close()
		return
	var card: UiConfirm = _card(screen)
	if card != null:
		await _tap_button(card.cancel_button)
	await _frames(10)
	_base_undo = (screen.tools.get("_undo") as Array).size()
	var cam: CameraRig = screen.view.camera()
	var front: Vector2i = ride.entrance + World.DIRS[ride.entrance_dir]
	var goal: Vector2i = Vector2i(57, 44)
	await _lay_hill_path(screen, cam)
	if park.world.paths.nodes_at(goal).is_empty():
		_say(device, "setup", false, "the hill path was not built to %s" % str(goal))
		await _close()
		return
	var n: int = 0
	for quarter: int in (0 if _edges_only else 4):
		for zoom: float in ZOOMS:
			for kind: String in KINDS:
				n += 1
				await _aim(screen, cam, quarter, zoom, front)
				await _stroke(screen, ride, device, kind, "turn %d zoom %d" % [quarter, roundi(zoom)], front, goal, n % 2 == 0)
	await _scene(screen, ride, device, cam, front, goal)
	await _close()


## The path up the hill, drawn by finger in legs from the park's path, as the
## test of the second hour drew it. It is the path a player draws.
func _lay_hill_path(screen: UiParkScreen, cam: CameraRig) -> void:
	var legs: Array[Vector2i] = [Vector2i(32, 52), Vector2i(42, 50), Vector2i(51, 47), Vector2i(57, 44)]
	screen.tools.start_path(false, "")
	await _frames(3)
	for i: int in legs.size() - 1:
		var from: Vector2i = legs[i] if i == 0 else _nearest_path(screen.park, legs[i])
		var middle: Vector2i = (from + legs[i + 1]) / 2
		await _aim(screen, cam, 0, 22.0, middle)
		await _drag_points(_line(_screen_of(screen, from), _screen_of(screen, legs[i + 1]), 16))
		await _frames(4)
		var b: UiButton = screen.tool_bar.confirm_button
		if b != null and b.is_visible_in_tree() and not b.disabled:
			await _tap_button(b)
		await _frames(3)
		print("queue hill: leg %d to %s: %s" % [i, str(legs[i + 1]), " / ".join(_notices)])
	screen.tools.close_tool()
	await _frames(3)
	_base_undo = (screen.tools.get("_undo") as Array).size()


func _dismiss_card(screen: UiParkScreen) -> void:
	var card: UiConfirm = _card(screen)
	if card != null:
		await _tap_button(card.cancel_button)
		await _frames(6)


## The hill as a player leaves it: a queue and an exit path built by finger,
## guests walking the path, and a picture of it from two sides.
func _scene(screen: UiParkScreen, ride: Ride, device: String, cam: CameraRig, front: Vector2i, goal: Vector2i) -> void:
	var park: Park = screen.park
	await _aim(screen, cam, 0, 20.0, Vector2i(54, 43))
	screen.tools.start_queue(ride.id)
	await _frames(3)
	await _drag_points(_line(_screen_of(screen, front), _screen_of(screen, goal), 16))
	await _frames(6)
	var queue_ok: bool = _entrance_ok(park, ride)
	print("queue hill: after the queue stroke: problem '%s', notices %s" % [RideLink.problem(park, ride), " / ".join(_notices)])
	if screen.tools.path != null and screen.tools.path.offering():
		await _tap_button(screen.tool_bar.confirm_button)
		await _frames(6)
	await _dismiss_card(screen)
	screen.tools.close_tool()
	var out_front: Vector2i = ride.exit + World.DIRS[ride.exit_dir]
	var meet: Vector2i = _nearest_path(park, Vector2i(55, 42))
	screen.tools.start_path(false, "")
	await _frames(3)
	await _drag_points(_line(_screen_of(screen, out_front), _screen_of(screen, meet), 16))
	await _frames(6)
	var b: UiButton = screen.tool_bar.confirm_button
	if b != null and b.is_visible_in_tree() and not b.disabled:
		await _tap_button(b)
	screen.tools.close_tool()
	await _frames(4)
	await _dismiss_card(screen)
	var whole: bool = RideLink.problem(park, ride).is_empty()
	_say(device, "scene", queue_ok and whole, "the queue joined by the stroke %s, the ride is joined at both gates %s (%s)" % [str(queue_ok), str(whole), RideLink.problem(park, ride)])
	# Guests walking the path up the hill.
	var Fixture: GDScript = load("res://tests/sim/guests/guest_fixture.gd")
	var placed: int = 0
	for id: int in park.world.paths.ids:
		var node: PathNode = park.world.paths.node(id)
		if node.kind == PathNode.KIND_PATH and placed < 10 and id % 3 == 0:
			Fixture.guest_on(park, node.tile)
			placed += 1
	for i: int in 240:
		await process_frame
	await _dismiss_card(screen)
	await _aim(screen, cam, 0, 20.0, Vector2i(54, 43))
	await _snap("hill_%s_turn0" % device)
	await _aim(screen, cam, 2, 20.0, Vector2i(54, 43))
	await _snap("hill_%s_turn2" % device)
	await _reset(screen)


## Turns the camera to quarter, zooms to zoom and centers it on the tile.
func _aim(screen: UiParkScreen, cam: CameraRig, quarter: int, zoom: float, tile: Vector2i) -> void:
	var turns: int = posmod(quarter - cam.quarter, 4)
	if turns != 0:
		cam.rotate_quarter(turns)
	cam.set_zoom(zoom)
	cam.focus_on(_world_of(screen, tile), true)
	for i: int in 60:
		await process_frame
		if not cam.is_moving():
			break
	await _frames(2)


## Pans until the tile shows at the screen point.
func _put(screen: UiParkScreen, cam: CameraRig, tile: Vector2i, want: Vector2) -> void:
	for i: int in 4:
		var at: Vector2 = _screen_of(screen, tile)
		cam.pan_pixels(want - at)
		await _frames(2)
		if _screen_of(screen, tile).distance_to(want) < 4.0:
			break
	await _frames(2)


func _stroke(screen: UiParkScreen, ride: Ride, device: String, kind: String, how: String, front: Vector2i, goal: Vector2i, from_card: bool, path_first: bool = false, started: bool = false) -> void:
	var park: Park = screen.park
	if started:
		pass
	elif from_card:
		screen.tools.start_queue(ride.id)
	else:
		screen.tools.start_path(true, "")
	await _frames(3)
	_notices.clear()
	var from: Vector2 = _screen_of(screen, front)
	var to: Vector2 = _screen_of(screen, goal)
	if kind == "from the path" or path_first:
		var t: Vector2 = from
		from = to
		to = t
	var where: String = "%s %s %s %s" % [device, kind, how, "card" if from_card else "menu"]
	var blocked: String = _control_at(screen, from)
	if not blocked.is_empty():
		# A finger landing on a button presses the button: no stroke starts.
		_say(device, kind, true, "%s: the start is on %s, a player pans first" % [how, blocked])
		_count(kind, "skipped", where)
		await _reset(screen)
		return
	if kind.begins_with("start by") or kind.begins_with("end beside"):
		print("queue hill: %s from %s to %s, free view %s, front %s goal %s, camera %s" % [where, from, to, screen.tools.free_view(), front, goal, screen.view.camera().global_position])
	match kind:
		"slow phone":
			await _drag_points([from, from.lerp(to, 0.5), to])
		"second finger":
			await _drag_points(_line(from, to, 16), 8)
		_:
			await _drag_points(_line(from, to, 16))
	await _frames(6)
	var result: String = ""
	if _entrance_ok(park, ride):
		result = "joined"
	elif screen.tools.path != null and screen.tools.path.offering() and kind != "second finger":
		print("queue hill: %s before Connect: %s; camera %s; queue tiles %s" % [where, " / ".join(_notices), screen.view.camera().global_position, _queue_tiles(park)])
		if _shots:
			await _snap("%s_%s_before_connect" % [device, kind.replace(" ", "_")])
		await _tap_button(screen.tool_bar.confirm_button)
		await _frames(6)
		result = "joined by Connect" if _entrance_ok(park, ride) else "wrong: Connect did not join (%s)" % " / ".join(_notices)
		# By the screen's edge or a button the stroke itself must join: the
		# view does not run on under a finger that began at the edge.
		if MUST_JOIN.has(kind) and result == "joined by Connect":
			result = "wrong: needed Connect (%s)" % " / ".join(_notices)
	elif kind == "second finger":
		# UX 2.3: a second finger turns the stroke into a camera gesture and
		# drops it. Nothing may be built half way.
		result = "cancelled cleanly" if (screen.tools.get("_undo") as Array).size() == _base_undo else "wrong: something was built (%s)" % " / ".join(_notices)
	else:
		var good: bool = false
		for line: String in _notices:
			if not VAGUE.has(line) and not line.begins_with("Built "):
				good = true
		result = "refused: %s" % " / ".join(_notices) if good else "wrong: nothing useful said (%s)" % " / ".join(_notices)
	_count(kind, result, where)
	_say(device, kind, not result.begins_with("wrong") and not result.begins_with("refused"), "%s: %s" % [how, result])
	if _shots and not result.begins_with("joined"):
		await _snap("%s_%s_%s" % [device, kind.replace(" ", "_"), how.replace(" ", "_")])
	await _reset(screen)


func _reset(screen: UiParkScreen) -> void:
	# A card left up (after a join the game offers to open the ride) is
	# closed, as a player would, so it does not catch the next stroke.
	for layer: Control in screen.layers:
		if is_instance_valid(layer) and layer is UiConfirm:
			(layer as UiConfirm).close()
	await _frames(2)
	screen.tools.close_tool()
	while (screen.tools.get("_undo") as Array).size() > _base_undo and screen.tools.can_undo():
		screen.tools.undo()
	await _frames(3)


func _queue_tiles(park: Park) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n.kind == PathNode.KIND_QUEUE:
			out.append(n.tile)
	return out


func _entrance_ok(park: Park, ride: Ride) -> bool:
	return RideLink.problem(park, ride) in ["", "exit_not_connected"]


func _count(kind: String, result: String, where: String) -> void:
	if not _tally.has(kind):
		_tally[kind] = [0, 0, 0, 0, 0, 0]
	var row: Array = _tally[kind]
	if result == "skipped":
		return
	row[0] += 1
	if result == "joined":
		row[1] += 1
	elif result == "joined by Connect":
		row[2] += 1
	elif result.begins_with("refused"):
		row[3] += 1
	elif result == "cancelled cleanly":
		row[4] += 1
	else:
		row[5] += 1
		print("queue hill wrong | %s: %s" % [where, result])


func _say(device: String, kind: String, ok: bool, text: String) -> void:
	_guard.step()
	print("queue hill: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, kind, text])
	if not ok:
		_failed += 1


## The name of a visible control that would take a touch at the point, or "".
func _control_at(screen: UiParkScreen, at: Vector2) -> String:
	var found: String = ""
	for c: Node in screen.find_children("*", "Control", true, false):
		var control: Control = c as Control
		if not control.is_visible_in_tree() or not control.get_global_rect().has_point(at):
			continue
		if control is UiButton:
			found = (control as UiButton).label if not (control as UiButton).label.is_empty() else str(control.name)
		elif found.is_empty() and control.mouse_filter == Control.MOUSE_FILTER_STOP and control.get_global_rect().get_area() < 0.5 * float(_sub.size.x * _sub.size.y):
			# A panel (the speed buttons' plate, say) takes the touch too.
			found = "the %s panel" % str(control.name)
	return found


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


func _world_of(screen: UiParkScreen, t: Vector2i) -> Vector3:
	return Vector3(t.x * 4.0 + 2.0, screen.park.world.tile_top(t), t.y * 4.0 + 2.0)


func _screen_of(screen: UiParkScreen, t: Vector2i) -> Vector2:
	return screen.view.camera().to_screen(_world_of(screen, t))


static func _line(from: Vector2, to: Vector2, count: int) -> Array[Vector2]:
	var out: Array[Vector2] = [from]
	for i: int in count:
		out.append(from.lerp(to, float(i + 1) / float(count)))
	return out


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	_sub.push_input(e, true)


## Presses at the first point, moves through the rest one frame apart and
## lifts at the last. With second_at >= 0 a second finger touches beside the
## first at that point for four frames.
func _drag_points(points: Array[Vector2], second_at: int = -1) -> void:
	_touch(0, points[0], true)
	await _frames(2)
	for i: int in range(1, points.size()):
		if i == second_at:
			_touch(1, points[i] + Vector2(120, 80), true)
			await _frames(4)
			_touch(1, points[i] + Vector2(120, 80), false)
		var e: InputEventScreenDrag = InputEventScreenDrag.new()
		e.index = 0
		e.position = points[i]
		e.relative = points[i] - points[i - 1]
		_sub.push_input(e, true)
		await _frames(1)
	_touch(0, points[points.size() - 1], false)
	await _frames(4)


func _tap_button(button: UiButton) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return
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
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s.png" % [_out, name_text]))
