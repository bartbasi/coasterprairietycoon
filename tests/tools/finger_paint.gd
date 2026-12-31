# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Paints scenery and picks path looks with real touches in a window: the
## real park screen at each device's size, the Paint switch and the look
## swatches tapped, strokes pushed into the viewport as touch events.
## Checks: a tree row and a fence row paint one item a tile, the price shows
## while dragging, one stroke is one undo, a second finger paints nothing,
## and a path drawn after tapping a look is built in that look.
##     bash scripts/gpu.sh 600 --path . --script res://tests/tools/finger_paint.gd
## Options after "--": --device=fold,cover --out=user://finger_paint/
## Pictures go to the out folder. Exit code 0 means every check passed.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
const ROW: int = 6

var _devices: PackedStringArray = PackedStringArray(["fold", "cover"])
var _out: String = "user://finger_paint/"
var _sub: SubViewport
var _shell: UiAppShell
var _guard: FingerGuard = FingerGuard.new("finger paint")
var _failed: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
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
		UiSettings.text_percent = 100
		UiSettings.apply_scale()
		await _device(device, spec["size"])
	print("finger paint: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size()))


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
	_shell._begin_new("clover_meadow_slice")
	await _frames(4)
	if not _guard.loaded(_shell, device):
		return
	var screen: UiParkScreen = _shell.park_screen
	screen.park.finance.cash = 50_000_000
	var cam: CameraRig = screen.view.camera()
	cam.set_zoom(CameraRig.ZOOM_START)
	await _paint_row(screen, cam, device, "scenery", "tree_oak", "trees")
	await _paint_row(screen, cam, device, "scenery", "fence_picket", "fences")
	await _second_finger(screen, cam, device)
	await _looks(screen, cam, device)
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


## Paints a row by tapping the Paint switch and dragging across free tiles.
func _paint_row(screen: UiParkScreen, cam: CameraRig, device: String, kind: String, def_id: String, what: String) -> void:
	var park: Park = screen.park
	var row: Array[Vector2i] = _free_row(park, def_id)
	if row.is_empty():
		_say(device, what, false, "no free row found")
		return
	await _aim(screen, cam, row[ROW / 2])
	screen.tools.start_place(kind, def_id)
	await _frames(4)
	var switch: UiButton = screen.tool_bar.paint_button
	var edge: bool = screen.tools.placer is EdgeTool
	if edge:
		# Walls and fences are always drawn in rows: no switch (UX 5.3).
		_say(device, what + " switch", not switch.is_visible_in_tree() and screen.tools.painting(), "no Paint switch, every drag draws a row")
	elif switch == null or not switch.is_visible_in_tree():
		_say(device, what, false, "no Paint switch on the tool bar")
		screen.tools.close_tool()
		return
	else:
		if not screen.tools.painting():
			await _tap(switch)
		_say(device, what + " switch", screen.tools.painting(), "the Paint switch turns painting on (%s)" % switch.label)
	var before: int = _count(park, def_id)
	var undo_before: int = _undo(screen)
	var points: Array[Vector2] = []
	for t: Vector2i in row:
		points.append(_screen_of(screen, t))
	_touch(0, points[0], true)
	await _frames(2)
	for i: int in range(1, points.size()):
		await _move(points[i - 1], points[i])
	var text: String = str(screen.tools.info().get("text", ""))
	await _snap("%s_%s_while_dragging" % [device, what])
	_say(device, what + " price", text.contains("$") and text.contains("%d %s" % [ROW, "pieces" if edge else "items"]), "the price so far shows while dragging: \"%s\"" % text)
	_touch(0, points[points.size() - 1], false)
	await _frames(6)
	var made: int = _count(park, def_id) - before
	_say(device, what + " row", made == ROW, "%d of %d tiles got one" % [made, ROW])
	_say(device, what + " undo", _undo(screen) == undo_before + 1, "one stroke is one undo entry")
	await _snap("%s_%s_painted" % [device, what])
	screen.tools.undo()
	await _frames(3)
	_say(device, what + " undone", _count(park, def_id) == before, "one undo takes the row away")
	screen.tools.close_tool()
	await _frames(3)


## A second finger during a paint stroke moves the camera and paints nothing.
func _second_finger(screen: UiParkScreen, cam: CameraRig, device: String) -> void:
	var park: Park = screen.park
	var row: Array[Vector2i] = _free_row(park, "tree_oak")
	if row.is_empty():
		return
	await _aim(screen, cam, row[ROW / 2])
	screen.tools.start_place("scenery", "tree_oak")
	screen.tools.set_painting(true)
	await _frames(3)
	var before: int = _count(park, "tree_oak")
	var a: Vector2 = _screen_of(screen, row[0])
	var b: Vector2 = _screen_of(screen, row[ROW - 1])
	_touch(0, a, true)
	await _frames(2)
	await _move(a, a.lerp(b, 0.5))
	_touch(1, a + Vector2(160, 120), true)
	await _frames(4)
	_touch(1, a + Vector2(160, 120), false)
	await _move(a.lerp(b, 0.5), b)
	_touch(0, b, false)
	await _frames(6)
	_say(device, "second finger", _count(park, "tree_oak") == before, "a second finger drops the stroke, nothing painted")
	screen.tools.close_tool()
	await _frames(3)


## Taps two looks on the path tool's swatch row and draws a path in each.
func _looks(screen: UiParkScreen, cam: CameraRig, device: String) -> void:
	var park: Park = screen.park
	for look: String in ["brick", "candy"]:
		var row: Array[Vector2i] = _free_row(park, "tree_oak")
		if row.is_empty():
			_say(device, look, false, "no free row found")
			return
		await _aim(screen, cam, row[ROW / 2])
		screen.tools.start_path(false, "")
		await _frames(4)
		var swatch: Control = await _swatch(screen, look)
		if swatch == null:
			_say(device, look, false, "no %s swatch on screen" % look)
			screen.tools.close_tool()
			return
		await _tap(swatch)
		_say(device, look + " picked", screen.tools.path_style() == look, "tapping the swatch picks %s (%s)" % [look, screen.tools.path_style()])
		var points: Array[Vector2] = []
		for t: Vector2i in row.slice(0, 4):
			points.append(_screen_of(screen, t))
		_touch(0, points[0], true)
		await _frames(2)
		for i: int in range(1, points.size()):
			await _move(points[i - 1], points[i])
		_touch(0, points[points.size() - 1], false)
		await _frames(8)
		var nodes: Array = park.world.paths.nodes_at(row[1])
		var style: String = (nodes[0] as PathNode).style if not nodes.is_empty() else "none"
		_say(device, look + " built", style == look, "the path is built in %s (%s)" % [look, style])
		await _snap("%s_path_%s" % [device, look])
		screen.tools.close_tool()
		await _frames(3)
	screen.tools.start_path(false, "")
	await _frames(3)
	_say(device, "look kept", screen.tools.path_style() == "candy", "the last look is kept for the next path")
	screen.tools.close_tool()
	await _frames(2)


## The swatch for a look, scrolled into view.
func _swatch(screen: UiParkScreen, id: String) -> Control:
	for c: Node in screen.find_children("*", "UiLookSwatch", true, false):
		var s: Control = c as Control
		if str(s.get("style_id")) == id and s.is_visible_in_tree():
			var scroll: ScrollContainer = s.get_parent().get_parent() as ScrollContainer
			if scroll != null:
				scroll.ensure_control_visible(s)
			await _frames(3)
			return s
	return null


## The first row of ROW tiles, west to east, that takes the item on every
## tile and holds no path, scanned out from the park's middle.
func _free_row(park: Park, def_id: String) -> Array[Vector2i]:
	var w: World = park.world
	var mid: Vector2i = Vector2i(w.width / 2, w.height / 2)
	for r: int in range(0, maxi(w.width, w.height) / 2):
		for y: int in [mid.y - r, mid.y + r]:
			for x: int in range(maxi(1, mid.x - r), mini(w.width - ROW - 1, mid.x + r)):
				var row: Array[Vector2i] = []
				for i: int in ROW:
					var t: Vector2i = Vector2i(x + i, y)
					if not w.in_map(t) or not w.paths.nodes_at(t).is_empty() or w.is_water(t):
						break
					# Flat ground, so a path can lie on every tile too.
					if w.ground_piece(t).x < 0 or w.ground_piece(t).y != -1:
						break
					if not park.check(WorldArea.scenery_place(def_id, t.x, t.y, 0)).ok:
						break
					row.append(t)
				if row.size() == ROW:
					return row
	return []


func _count(park: Park, def_id: String) -> int:
	var n: int = 0
	for id: int in park.world.scenery_ids:
		if str(park.world.scenery_item(id).get("def", "")) == def_id:
			n += 1
	return n


func _undo(screen: UiParkScreen) -> int:
	return (screen.tools.get("_undo") as Array).size()


func _aim(screen: UiParkScreen, cam: CameraRig, tile: Vector2i) -> void:
	cam.focus_on(Vector3(tile.x * 4.0 + 2.0, screen.park.world.tile_top(tile), tile.y * 4.0 + 2.0), true)
	for i: int in 60:
		await process_frame
		if not cam.is_moving():
			break
	await _frames(2)


func _screen_of(screen: UiParkScreen, t: Vector2i) -> Vector2:
	return screen.view.camera().to_screen(Vector3(t.x * 4.0 + 2.0, screen.park.world.tile_top(t), t.y * 4.0 + 2.0))


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	_sub.push_input(e, true)


## Moves finger 0 from one point to the next in four steps, a frame apart.
func _move(from: Vector2, to: Vector2) -> void:
	var last: Vector2 = from
	for i: int in 4:
		var at: Vector2 = from.lerp(to, float(i + 1) / 4.0)
		var e: InputEventScreenDrag = InputEventScreenDrag.new()
		e.index = 0
		e.position = at
		e.relative = at - last
		_sub.push_input(e, true)
		last = at
		await _frames(1)


## A tap on a control is a mouse press and release, which is what Godot
## makes of a touch on a control.
func _tap(control: Control) -> void:
	var at: Vector2 = control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = pressed
		_sub.push_input(e, true)
		await _frames(2)
	await _frames(2)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _say(device: String, what: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger paint: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, what, text])
	if not ok:
		_failed += 1


func _snap(name_text: String) -> void:
	await _frames(3)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s.png" % [_out, name_text]))
