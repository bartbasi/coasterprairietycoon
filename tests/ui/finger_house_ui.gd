# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## "A house in one minute": builds a small house with real touches in a
## window, on the real park screen at each device's size, and counts every
## touch. Buttons are tapped as Godot gets a touch on a control (a mouse
## press and release); strokes and taps on the park are touch events pushed
## into the viewport. A swipe that scrolls the scenery sheet counts as one
## touch per sheet height.
## Steps: the walls of a 3 by 2 house as one loop, a second storey along
## them, a door where the path arrives, two windows upstairs, a trim along
## the top, then every step undone one at a time, then the walls built
## again and demolished. With --roof a roof rectangle comes after the trim.
##     bash scripts/gpu.sh 600 --path . --script res://tests/ui/finger_house_ui.gd
## Options after "--": --device=fold,cover,phone --out=user://finger_house/ --roof
## Exit code 0 means every check passed.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
const WALL: String = "fair_wall_plank"
const DOOR: String = "fair_wall_door"
const WINDOW: String = "fair_wall_window"
const TRIM: String = "fair_edge_valance"
const ROOF: String = "fair_roof_canopy"
const SET: Array[String] = [WALL, DOOR, WINDOW, TRIM, ROOF]
const STEP: float = 0.25

var _devices: PackedStringArray = PackedStringArray(["fold", "cover", "phone"])
var _out: String = "user://finger_house_ui/"
var _roof: bool = false
var _sub: SubViewport
var _shell: UiAppShell
var _guard: FingerGuard = FingerGuard.new("finger house ui")
var _failed: int = 0
var _touches: int = 0
var _report: Array[String] = []

# The house: tiles x0..x0+2, y0..y0+1; the path tile in front of the door.
var _x0: int = 0
var _y0: int = 0
var _front: Vector2i = Vector2i.ZERO
## Side of the front tile that faces the house (0 north, 2 south).
var _door_side: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg == "--roof":
			_roof = true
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
	for line: String in _report:
		print("finger house: %s" % line)
	print("finger house: %d failed" % _failed)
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
	_shell._begin_new("sandbox_meadow")
	await _frames(4)
	if not _guard.loaded(_shell, device):
		return
	var screen: UiParkScreen = _shell.park_screen
	screen.park.finance.cash = 50_000_000
	var cam: CameraRig = screen.view.camera()
	cam.set_zoom(CameraRig.ZOOM_START)
	await _frames(3)
	if not _site(screen):
		_say(device, "site", false, "no flat 3 by 2 plot beside a path")
	else:
		await _house(screen, cam, device)
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _house(screen: UiParkScreen, cam: CameraRig, device: String) -> void:
	var park: Park = screen.park
	var cash0: int = park.finance.cash
	var undo0: int = _undo(screen)
	if not await _aim(screen, cam, device):
		return
	_touches = 0
	var counts: Dictionary[String, int] = {}
	var loop: Array[Vector2] = _loop()

	# 1. The walls, one loop.
	if not await _choose(screen, device, WALL):
		return
	await _stroke(screen, loop)
	_say(device, "walls", _count(park, WALL) == 10, "one loop builds 10 walls (%d)" % _count(park, WALL))
	_say(device, "fronts out", _fronts_out(park), "every front faces out of the house")
	await _snap("%s_1_walls" % device)
	counts["walls"] = _touches

	# 2. The second storey: the same loop again, along the walls.
	var text: String = await _stroke(screen, loop)
	_say(device, "storey words", text.contains("level 2"), "the strip says the row goes up a level: \"%s\"" % text)
	_say(device, "storey", _count(park, WALL) == 20 and _level_count(park, 1) == 10, "the second loop builds 10 walls on level 2")
	await _snap("%s_2_storey" % device)
	counts["storey"] = _touches

	# 3. A door where the path arrives: one tap on the wall, a swap.
	if not await _choose(screen, device, DOOR):
		return
	var door_owner: Vector2i = _front
	var cash: int = park.finance.cash
	await _tap_at(_face(screen, door_owner, _door_side, 0))
	var stack: PackedInt32Array = park.world.edge_pieces(door_owner, _door_side)
	_say(device, "door", _def(park, stack[0]) == DOOR and _def(park, stack[1]) == WALL, "the door takes the bottom of the wall, the storey stays (%s, %s)" % [_def(park, stack[0]), _def(park, stack[1])])
	var diff: int = park.defs.scenery_item(DOOR).build_cost - park.defs.scenery_item(WALL).build_cost
	_say(device, "door price", cash - park.finance.cash == diff, "the swap costs the difference: %d, paid %d" % [diff, cash - park.finance.cash])
	counts["door"] = _touches

	# 4. Two windows upstairs, beside the door.
	if not await _choose(screen, device, WINDOW):
		return
	var windows: Array[Vector2i] = [door_owner + Vector2i(-1, 0), door_owner + Vector2i(1, 0)]
	for owner: Vector2i in windows:
		await _tap_at(_face(screen, owner, _door_side, 1))
	var got: int = 0
	for owner: Vector2i in windows:
		if _def(park, park.world.edge_pieces(owner, _door_side)[1]) == WINDOW:
			got += 1
	_say(device, "windows", got == 2 and _count(park, WINDOW) == 2, "two taps, two windows upstairs (%d)" % got)
	await _snap("%s_3_door_windows" % device)
	counts["windows"] = _touches

	var steps: int = 6
	# 5. The roof: one drag over the house, the finger at the top of the
	# walls (DESIGN 18.1b).
	if _roof:
		if await _choose(screen, device, ROOF):
			var a: Vector2 = Vector2(_x0 + 0.5, _y0 + 0.5)
			var b: Vector2 = Vector2(_x0 + 2.5, _y0 + 1.5)
			text = await _stroke(screen, [a, b] as Array[Vector2], 2.0 * World.EDGE_LEVEL_M)
			_say(device, "roof", _count(park, ROOF) == 6, "one drag roofs the house (%d of 6): \"%s\"" % [_count(park, ROOF), text])
			counts["roof"] = _touches
			steps += 1

	# 6. A trim along the top: the same loop with the trim.
	if not await _choose(screen, device, TRIM):
		return
	text = await _stroke(screen, loop)
	_say(device, "trim", _count(park, TRIM) == 10 and _level_count(park, 2) == 10, "one loop puts the trim on level 3 (%d)" % _count(park, TRIM))
	_say(device, "trim words", text.contains("level 3"), "\"%s\"" % text)
	counts["trim"] = _touches
	await _snap("%s_4_house" % device)
	var built: int = _touches

	# 7. Undo every step, one tap each (the Undo button stays while a tool
	# is open).
	var undo_left: int = _undo(screen) - undo0
	_say(device, "steps", undo_left == steps, "%d undo steps for %d build steps" % [undo_left, steps])
	var start_undo: int = _touches
	for i: int in undo_left:
		await _tap_hud(screen, &"undo")
	_say(device, "undone", _count_set(park) == 0 and park.finance.cash == cash0, "every piece gone and the money back (%d pieces, cash %d of %d)" % [_count_set(park), park.finance.cash, cash0])
	var undo_touches: int = _touches - start_undo

	# 8. Build the two storeys again and demolish them.
	if not await _choose(screen, device, WALL):
		return
	await _stroke(screen, loop)
	await _stroke(screen, loop)
	var rebuilt: int = _count(park, WALL)
	var start_demolish: int = _touches
	await _close(screen)
	await _tap_hud(screen, &"demolish")
	var ground: Array[Vector2] = _loop(0.15)
	await _stroke(screen, ground)
	await _stroke(screen, ground)
	var marked: int = (screen.tools.demolisher as DemolishTool).marks.size()
	await _snap("%s_5_demolish_marked" % device)
	await _tap(screen.tool_bar.confirm_button)
	_say(device, "demolish", rebuilt == 20 and marked == 20 and _count_set(park) == 0, "two drags mark both storeys (%d of %d), one tap takes them (%d left)" % [marked, rebuilt, _count_set(park)])
	var demolish_touches: int = _touches - start_demolish
	screen.tools.close_tool()
	await _frames(2)
	await _tower(screen, device)
	var parts: PackedStringArray = PackedStringArray()
	var last: int = 0
	for key: String in counts:
		parts.append("%s %d" % [key, counts[key] - last])
		last = counts[key]
	_report.append("%s: house built in %d touches (%s); undo %d; demolish %d" % [device, built, ", ".join(parts), undo_touches, demolish_touches])


## Taps one edge up to its 4 levels: the first tap on the ground by the
## edge, the next ones on the top piece. A fifth tap says the edge is full.
func _tower(screen: UiParkScreen, device: String) -> void:
	var park: Park = screen.park
	if not await _choose(screen, device, WALL):
		return
	var edge_y: float = float(_front.y) + (0.12 if _door_side == 0 else 0.88)
	await _tap_at(_at(screen, Vector2(_front.x + 0.5, edge_y), 0.0))
	for level: int in range(1, World.EDGE_LEVELS + 1):
		await _tap_at(_face(screen, _front, _door_side, level - 1))
	var stack: PackedInt32Array = park.world.edge_pieces(_front, _door_side)
	var built: int = 0
	for id: int in stack:
		if id != 0:
			built += 1
	var text: String = str(screen.tools.info().get("text", ""))
	_say(device, "four levels", built == World.EDGE_LEVELS and _count(park, WALL) == World.EDGE_LEVELS, "tapping the wall builds it up to 4 levels (%d)" % built)
	_say(device, "full", text.contains("full"), "the next tap says the edge is full: \"%s\"" % text)
	await _snap("%s_6_four_levels" % device)
	screen.tools.undo()
	screen.tools.close_tool()
	await _frames(3)


## The house's walls as a loop of corner points in tiles, starting at the
## north west corner, closed and run a little past the start. inset moves
## it onto the house's own ground (demolish picks what is near the finger).
func _loop(inset: float = 0.0) -> Array[Vector2]:
	var a: Vector2 = Vector2(_x0 + inset, _y0 + inset)
	var b: Vector2 = Vector2(_x0 + 3 - inset, _y0 + 2 - inset)
	return [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), a, a + Vector2(0.6, 0)] as Array[Vector2]


## Finds a 3 by 2 plot of flat, owned, empty ground with a path tile in
## front of its middle on the side that faces the camera, and the walls
## allowed on every edge of it.
func _site(screen: UiParkScreen) -> bool:
	var park: Park = screen.park
	var w: World = park.world
	var cam: CameraRig = screen.view.camera()
	var o: Vector2 = cam.to_screen(Vector3.ZERO)
	var south: bool = cam.to_screen(Vector3(0, 0, World.TILE)).y > o.y
	for y: int in range(1, w.height - 1):
		for x: int in range(1, w.width - 1):
			var p: Vector2i = Vector2i(x, y)
			var nodes: Array = w.paths.nodes_at(p)
			if nodes.size() != 1 or (nodes[0] as PathNode).kind != PathNode.KIND_PATH or not _flat(w, p):
				continue
			var x0: int = x - 1
			var y0: int = y - 2 if south else y + 1
			if _plot_ok(park, x0, y0):
				_x0 = x0
				_y0 = y0
				_front = p
				_door_side = 0 if south else 2
				return true
	return false


func _plot_ok(park: Park, x0: int, y0: int) -> bool:
	var w: World = park.world
	for y: int in range(y0 - 1, y0 + 3):
		for x: int in range(x0 - 1, x0 + 4):
			var t: Vector2i = Vector2i(x, y)
			if not w.in_map(t) or not w.is_owned(t):
				return false
			var inside: bool = x >= x0 and x < x0 + 3 and y >= y0 and y < y0 + 2
			if inside and (not w.paths.nodes_at(t).is_empty() or not w.elements_at(t).is_empty() or not _flat(w, t)):
				return false
	# Every edge of the loop takes a wall, three levels high, and the ground
	# is level all round, so the walls stand in one line.
	var h: int = w.ground_piece(Vector2i(x0, y0)).x
	for x: int in range(x0 - 1, x0 + 4):
		for y: int in [y0 - 1, y0 + 2]:
			if not _flat(w, Vector2i(x, y)) or w.ground_piece(Vector2i(x, y)).x != h:
				return false
	for y: int in range(y0, y0 + 2):
		for x: int in [x0 - 1, x0 + 3]:
			if not _flat(w, Vector2i(x, y)) or w.ground_piece(Vector2i(x, y)).x != h:
				return false
	for e: Vector3i in _edges(x0, y0):
		if not park.check(WorldArea.scenery_place_edge(WALL, e.x, e.y, e.z, 0)).ok:
			return false
	return true


## The 10 edges of the plot as [x, y, side] of the tile outside.
func _edges(x0: int, y0: int) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for x: int in range(x0, x0 + 3):
		out.append(Vector3i(x, y0 - 1, 2))
		out.append(Vector3i(x, y0 + 2, 0))
	for y: int in range(y0, y0 + 2):
		out.append(Vector3i(x0 - 1, y, 1))
		out.append(Vector3i(x0 + 3, y, 3))
	return out


func _flat(w: World, t: Vector2i) -> bool:
	return w.ground_piece(t).x >= 0 and w.ground_piece(t).y == -1 and not w.is_water(t)


## Puts the house in the middle of the free part of the screen. False when
## a corner of it lies under a control wherever it goes.
func _aim(screen: UiParkScreen, cam: CameraRig, device: String) -> bool:
	var mid: Vector3 = Vector3((_x0 + 1.5) * World.TILE, _height(screen), (_y0 + 1.0) * World.TILE)
	cam.focus_on(mid, true)
	for i: int in 60:
		await process_frame
		if not cam.is_moving():
			break
	await _frames(2)
	var size: Vector2 = Vector2(_sub.size)
	for want: Vector2 in [size * 0.5, size * Vector2(0.5, 0.42), size * Vector2(0.5, 0.58), size * Vector2(0.4, 0.5), size * Vector2(0.6, 0.5)]:
		cam.pan_pixels(want - cam.to_screen(mid))
		await _frames(3)
		var clear: bool = true
		for c: Vector2 in _loop(-0.3):
			if _control_at(screen, _at(screen, c, 0.0)):
				clear = false
		if clear:
			return true
	_say(device, "aim", false, "the house lies under a control wherever it goes")
	return false


## Picks a piece the way the player does now. With a scenery tool open and the
## piece in the set row: one tap on its chip. Otherwise the sheet: the Scenery
## button (or the row's sheet chip when a tool is open), the theme chip, the
## kind chip and the card's Place button. Swipes that scroll count as one touch
## per sheet height.
func _choose(screen: UiParkScreen, device: String, def_id: String) -> bool:
	var row: UiSetRow = screen._set_row
	if screen.tools.placer != null and row != null and row.visible:
		for chip: UiPieceChip in row.piece_chips:
			if chip.piece_id != def_id:
				continue
			if not chip.chosen:
				await _scroll_into_view(row, chip)
				await _tap(chip)
				await _frames(3)
			var done: bool = screen.tools.placer != null and str(screen.tools.placer.get("def_id")) == def_id
			if not done:
				_say(device, def_id, false, "tapping the chip did not pick %s" % def_id)
			return done
	if screen.tools.placer != null and row != null and row.visible and row.sheet_chip != null:
		await _tap(row.sheet_chip)
	else:
		await _close(screen)
		await _tap_hud(screen, &"scenery")
	var sheet: UiBuildSheet = null
	for layer: Control in screen.layers:
		if layer is UiBuildSheet:
			sheet = layer as UiBuildSheet
	if sheet == null:
		_say(device, def_id, false, "the scenery sheet did not open")
		return false
	await _frames(4)
	var def: SceneryDef = screen.park.defs.scenery_item(def_id)
	var theme: String = def.theme
	var kind: String = UiCatalog.scenery_kind(def)
	if sheet._theme != theme:
		for chip2: Node in sheet._theme_chips.get_children():
			if chip2 is UiButton and (chip2 as UiButton).label == UiCatalog.theme_words(theme):
				await _tap(chip2 as UiButton)
				break
		await _frames(3)
	if sheet._group != kind:
		for chip3: Node in sheet._chips.get_children():
			if chip3 is UiButton and (chip3 as UiButton).label == kind:
				await _tap(chip3 as UiButton)
				break
		await _frames(3)
	var card: Control = null
	for c: Node in sheet.find_children("*", "PanelContainer", true, false):
		if (c as Control).get_meta(&"def_id", "") == def_id:
			card = c as Control
	if card == null:
		_say(device, def_id, false, "no card for %s in the sheet" % def_id)
		return false
	var scroll: ScrollContainer = null
	var up: Node = card.get_parent()
	while up != null and scroll == null:
		scroll = up as ScrollContainer
		up = up.get_parent()
	if scroll != null:
		var before: Vector2 = Vector2(scroll.scroll_horizontal, scroll.scroll_vertical)
		scroll.ensure_control_visible(card)
		await _frames(3)
		var moved: Vector2 = (Vector2(scroll.scroll_horizontal, scroll.scroll_vertical) - before).abs()
		var swipes: int = ceili(maxf(moved.x / maxf(1.0, scroll.size.x), moved.y / maxf(1.0, scroll.size.y)))
		_touches += swipes
	var go: UiButton = null
	for b: Node in card.find_children("*", "UiButton", true, false):
		if (b as UiButton).label.begins_with("Place"):
			go = b as UiButton
	if go == null or go.disabled:
		_say(device, def_id, false, "the %s card has no Place button to tap" % def_id)
		return false
	await _tap(go)
	await _frames(3)
	var ok: bool = screen.tools.placer != null and str(screen.tools.placer.get("def_id")) == def_id
	if not ok:
		_say(device, def_id, false, "tapping Place did not pick %s" % def_id)
	return ok


## A chip out of sight in the row takes one swipe to bring it in.
func _scroll_into_view(row: ScrollContainer, chip: Control) -> void:
	var before: int = row.scroll_horizontal
	row.ensure_control_visible(chip)
	await _frames(3)
	if row.scroll_horizontal != before:
		_touches += 1


## A finger stroke through points in tiles, at the given height above the
## ground. Returns the strip's words just before the finger lifts.
func _stroke(screen: UiParkScreen, points: Array[Vector2], up: float = 0.0) -> String:
	_touches += 1
	var at: Vector2 = _at(screen, points[0], up)
	_touch(0, at, true)
	await _frames(2)
	var last: Vector2 = at
	for i: int in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var n: int = maxi(1, ceili(a.distance_to(b) / STEP))
		for k: int in n:
			at = _at(screen, a.lerp(b, float(k + 1) / float(n)), up)
			var e: InputEventScreenDrag = InputEventScreenDrag.new()
			e.index = 0
			e.position = at
			e.relative = at - last
			_sub.push_input(e, true)
			last = at
			await _frames(1)
	await _frames(2)
	var text: String = str(screen.tools.info().get("text", ""))
	_touch(0, at, false)
	await _frames(6)
	return text


func _tap_at(at: Vector2) -> void:
	_touches += 1
	_touch(0, at, true)
	await _frames(2)
	_touch(0, at, false)
	await _frames(6)


## The middle of a wall piece's face on screen.
func _face(screen: UiParkScreen, owner: Vector2i, side: int, level: int) -> Vector2:
	var p: Vector3 = screen.park.world.edge_pos(owner, side, level) + Vector3(0, World.EDGE_LEVEL_M * 0.5, 0)
	return screen.view.camera().to_screen(p)


func _at(screen: UiParkScreen, f: Vector2, up: float) -> Vector2:
	return screen.view.camera().to_screen(Vector3(f.x * World.TILE, _height(screen) + up, f.y * World.TILE))


func _height(screen: UiParkScreen) -> float:
	return screen.park.world.tile_top(Vector2i(_x0, _y0))


## True when a control that takes touches covers the point (a panel that
## fills more than half the screen is the screen itself).
func _control_at(screen: UiParkScreen, at: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, Vector2(_sub.size)).grow(-8.0).has_point(at):
		return true
	var half: float = float(_sub.size.x * _sub.size.y) * 0.5
	for c: Node in screen.find_children("*", "Control", true, false):
		var control: Control = c as Control
		if control.mouse_filter != Control.MOUSE_FILTER_STOP or not control.is_visible_in_tree():
			continue
		var r: Rect2 = control.get_global_rect()
		if r.get_area() < half and r.has_point(at):
			return true
	return false


func _fronts_out(park: Park) -> bool:
	for id: int in park.world.scenery_ids:
		var item: Dictionary = park.world.scenery_item(id)
		if str(item.get("def", "")) != WALL:
			continue
		var t: Vector2i = item["tile"]
		if t.x >= _x0 and t.x < _x0 + 3 and t.y >= _y0 and t.y < _y0 + 2:
			return false
	return true


func _def(park: Park, id: int) -> String:
	return str(park.world.scenery_item(id).get("def", "")) if id != 0 else ""


func _count(park: Park, def_id: String) -> int:
	var n: int = 0
	for id: int in park.world.scenery_ids:
		if str(park.world.scenery_item(id).get("def", "")) == def_id:
			n += 1
	return n


func _count_set(park: Park) -> int:
	var n: int = 0
	for def_id: String in SET:
		n += _count(park, def_id)
	return n


## Pieces of the house's set standing on one level.
func _level_count(park: Park, level: int) -> int:
	var n: int = 0
	for id: int in park.world.scenery_ids:
		var item: Dictionary = park.world.scenery_item(id)
		if str(item.get("def", "")) in SET and item.has("edge") and int(item.get("level", -1)) == level:
			n += 1
	return n


func _undo(screen: UiParkScreen) -> int:
	return (screen.tools.get("_undo") as Array).size()


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	_sub.push_input(e, true)


## Taps the tool bar's close button when a tool is open.
func _close(screen: UiParkScreen) -> void:
	if screen.tools.tool_name().is_empty():
		return
	await _tap(screen.tool_bar.cancel_button)
	await _frames(2)


func _tap_hud(screen: UiParkScreen, id: StringName) -> void:
	_touches += 1
	await _click(screen.hud.rect_of(id).get_center())


## A tap on a control is a mouse press and release, which is what Godot
## makes of a touch on a control.
func _tap(control: Control) -> void:
	_touches += 1
	await _click(control.get_global_rect().get_center())


func _click(at: Vector2) -> void:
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
	print("finger house: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, what, text])
	if not ok:
		_failed += 1


func _snap(name_text: String) -> void:
	await _frames(3)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s.png" % [_out, name_text]))
