# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The Land tool the way a player uses it on a phone: the real screens and the
## real camera at the size of the device, with touch events pushed into the
## viewport. A finger raises a hill, digs a hole, fills it with water, a boat
## dock goes on its shore, land is bought, and Undo takes all of it back. Then
## a layout audit of the Land bar on every screen at 100% and 200% text.
## Nothing here sends a command itself (the test only puts some land up for
## sale and lets the boats be built). Needs a window. About two minutes:
##     bash scripts/gpu.sh 300 --path . --script res://tests/ui/finger_land.gd
## Options after "--": --part=finger,audit --device=fold,phone --out=user://finger_land/
## Exit code 0 means everything worked.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4, "touch": 1},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "touch": 1},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6, "touch": 1},
	"windows": {"size": Vector2i(1280, 720), "density": 1.0, "touch": 0},
}
const AUDIT_DEVICES: PackedStringArray = ["phone", "fold", "cover", "windows"]
const SCENARIO: String = "clover_meadow_slice"

var _parts: PackedStringArray = PackedStringArray(["finger", "audit"])
var _devices: PackedStringArray = PackedStringArray(["fold", "phone"])
var _out: String = "user://finger_land/"
## Text size in percent for the finger part.
var _percent: int = 100
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
## Counts the steps and fails a run that did nothing or had no park screen.
var _guard: FingerGuard = FingerGuard.new("finger_land")


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_percent = int(arg.trim_prefix("--text="))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--part="):
			_parts = arg.trim_prefix("--part=").split(",")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	if _parts.has("finger"):
		for device: String in _devices:
			await _finger(device)
	if _parts.has("audit"):
		for device: String in AUDIT_DEVICES:
			for percent: int in [100, 200]:
				await _audit(device, percent)
	UiSettings.text_percent = 100
	UiSettings.apply_scale()
	print("finger_land: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * 11 if _parts.has("finger") else 1))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _use(device: String, percent: int) -> void:
	var spec: Dictionary = DEVICES[device]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = int(spec["touch"])
	UiScale.has_inset_override = device == "phone" or device == "cover"
	UiScale.inset_override = Vector4(11, 0, 0, 5) if UiScale.has_inset_override else Vector4.ZERO
	UiSettings.text_percent = percent
	UiSettings.apply_scale()


func _open(device: String) -> UiParkScreen:
	var spec: Dictionary = DEVICES[device]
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
	_shell._begin_new(SCENARIO)
	await _frames(4)
	var screen: UiParkScreen = _shell.park_screen
	if not _guard.loaded(_shell, "the park"):
		return null
	screen.set_speed(0)
	await _frames(2)
	return screen


func _close() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _say(device: String, step: String, ok: bool, text: String) -> void:
	_guard.step()
	print("finger_land: %s %s %s: %s" % ["ok  " if ok else "FAIL", device, step, text])
	if not ok:
		_failed += 1


# The finger run ---------------------------------------------------------------


func _finger(device: String) -> void:
	_use(device, _percent)
	var screen: UiParkScreen = await _open(device)
	var park: Park = screen.park
	var w: World = park.world
	var start_corners: PackedInt32Array = w.corners.duplicate()
	var start_water: PackedInt32Array = w.water.duplicate()
	var start_owned: PackedByteArray = w.owned.duplicate()
	var start_cash: int = park.finance.cash
	# Land to buy along the east edge, and boats allowed in this park.
	var strip: Rect2i = Rect2i(w.width - 4, 8, 4, 10)
	w.set_sale_rect(strip, 6000)
	var added_boats: bool = false
	if park.scenario.def != null and not park.scenario.def.available.is_empty() and not park.scenario.def.available.has("rowing_boats"):
		park.scenario.def.available.append("rowing_boats")
		added_boats = true
	var hill: Vector2i = _free_block(park, 7, Vector2i(-1, -1))
	var lake_block: Vector2i = _free_block(park, 13, hill)
	if hill.x < 0 or lake_block.x < 0:
		_say(device, "setup", false, "no free land found")
		await _close()
		return
	var hill_mid: Vector2i = hill + Vector2i(3, 3)
	var lake: Rect2i = Rect2i(lake_block + Vector2i(3, 2), Vector2i(6, 5))

	# Open the tool from the HUD.
	await _tap_button(screen.hud.buttons.get(&"land"))
	_say(device, "open", screen.tools.lander != null, "the Land button opens the Land tool")
	if screen.tools.lander == null:
		await _close()
		return
	var tool: LandTool = screen.tools.lander

	# 1. A hill: tap to pick 3 by 3, drag up three steps, press the price.
	await _focus(screen, hill_mid)
	await _tap(_screen_of(screen, hill_mid))
	_say(device, "pick", tool.selection == Rect2i(hill_mid - Vector2i(1, 1), Vector2i(3, 3)), "a tap picks 3 by 3: %s" % tool.selection)
	var per_step: float = LandTool.STEP_DP * screen.tools.px_per_dp()
	await _drag(_screen_of(screen, hill_mid), _screen_of(screen, hill_mid) - Vector2(0, per_step * 3.4), false)
	await _snap(device, "1_hill_preview")
	await _release(_screen_of(screen, hill_mid) - Vector2(0, per_step * 3.4))
	var label: String = screen.tool_bar.confirm_button.label
	_say(device, "hill_label", label.begins_with("Raise 3 m"), label)
	await _tap_button(screen.tool_bar.confirm_button)
	_say(device, "hill", w.corner(hill_mid.x, hill_mid.y) == start_corners[hill_mid.y * (w.width + 1) + hill_mid.x] + 3, "the hill is 3 m up")

	# 2. A hole: drag a rectangle, drag it down one step, press the price.
	await _focus(screen, lake.get_center())
	await _drag(_screen_of(screen, lake.position), _screen_of(screen, lake.end - Vector2i.ONE))
	_say(device, "rectangle", tool.selection == lake, "a drag draws the rectangle: %s" % tool.selection)
	var mid: Vector2 = _screen_of(screen, lake.get_center())
	await _drag(mid, mid + Vector2(0, per_step * 1.4))
	await _tap_button(screen.tool_bar.confirm_button)
	var bottom: int = w.corner(lake.position.x + 2, lake.position.y + 2)
	_say(device, "hole", bottom == start_corners[(lake.position.y + 2) * (w.width + 1) + lake.position.x + 2] - 1, "the hole is 1 m down")

	# 3. Water: Cancel drops the selection, pick the hole and its rim, drag up.
	await _tap_button(screen.land_bar.mode_buttons[LandTool.Mode.WATER])
	await _tap_button(screen.tool_bar.cancel_button)
	var wet: Rect2i = lake.grow(1)
	await _drag(_screen_of(screen, wet.position), _screen_of(screen, wet.end - Vector2i.ONE))
	await _drag(mid, mid - Vector2(0, per_step * 1.4), false)
	await _snap(device, "2_water_preview")
	await _release(mid - Vector2(0, per_step * 1.4))
	await _tap_button(screen.tool_bar.confirm_button)
	_say(device, "water", w.is_water(lake.get_center()) and LandArea.water_base(w, wet) == bottom + 1, "the hole holds water")

	# 4. A boat dock on the shore, placed by finger with the place tool.
	await _tap_button(screen.tool_bar.confirm_button)
	screen.tools.start_place("ride", "rowing_boats")
	await _frames(2)
	var shore: Vector2i = Vector2i(lake.position.x + 2, wet.end.y)
	var placed: bool = false
	for dx: int in [0, 1, -1, 2]:
		await _tap(_screen_of(screen, shore + Vector2i(dx, 0)))
		for r: int in 4:
			if not screen.tool_bar.confirm_button.disabled:
				break
			await _tap_button(screen.tool_bar.rotate_button)
		if not screen.tool_bar.confirm_button.disabled:
			await _tap_button(screen.tool_bar.confirm_button)
			placed = true
			break
	await _frames(3)
	var dock: Ride = park.rides.ride(park.rides.ids[0]) if not park.rides.ids.is_empty() else null
	_say(device, "dock", placed and dock != null and dock.boats != null and dock.boats.dock_ok(park, dock), "the dock stands on the shore")
	await _snap(device, "3_dock")
	for i: int in 3:
		if screen.tools.tool_name() != "":
			await _tap_button(screen.tool_bar.cancel_button)

	# 5. Buy land: the Buy chip, a drag across land for sale, the price.
	await _tap_button(screen.hud.buttons.get(&"land"))
	await _tap_button(screen.land_bar.mode_buttons[LandTool.Mode.BUY])
	await _focus(screen, strip.get_center())
	await _snap(device, "4_for_sale")
	var row_y: int = strip.position.y + 3
	await _drag(_screen_of(screen, Vector2i(strip.position.x, row_y)), _screen_of(screen, Vector2i(strip.end.x - 1, row_y)))
	var buy_label: String = screen.tool_bar.confirm_button.label
	await _tap_button(screen.tool_bar.confirm_button)
	_say(device, "buy", w.is_owned(Vector2i(strip.position.x, row_y)) and w.is_owned(Vector2i(strip.end.x - 1, row_y)), "bought with \"%s\"" % buy_label)
	await _snap(device, "5_bought")

	# 6. Undo all of it with the Undo button.
	for i: int in 12:
		var undo: UiButton = screen.hud.buttons.get(&"undo")
		if undo == null or undo.disabled or not screen.tools.can_undo():
			break
		await _tap_button(undo)
	var same: bool = w.corners == start_corners and w.water == start_water and w.owned == start_owned
	_say(device, "undo", same and park.rides.ids.is_empty(), "the land, water and ownership are back")
	_say(device, "money", park.finance.cash == start_cash and park.finance.ledger_matches(), "cash %d, was %d" % [park.finance.cash, start_cash])
	await _snap(device, "6_undone")
	if added_boats:
		park.scenario.def.available.remove_at(park.scenario.def.available.find("rowing_boats"))
	await _close()


## The top left tile of a size by size block of owned, dry, empty, flat
## land, away from avoid. (-1, -1) when there is none.
func _free_block(park: Park, size: int, avoid: Vector2i) -> Vector2i:
	var w: World = park.world
	var gate: Vector2i = w.gate_tile
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: int = 1 << 30
	for y: int in range(1, w.height - size - 1):
		for x: int in range(1, w.width - size - 1):
			if avoid.x >= 0 and absi(x - avoid.x) < size + 3 and absi(y - avoid.y) < size + 3:
				continue
			var d: int = absi(x - gate.x) + absi(y - gate.y)
			if d >= best_d or not _block_free(w, Vector2i(x, y), size):
				continue
			best = Vector2i(x, y)
			best_d = d
	return best


func _block_free(w: World, at: Vector2i, size: int) -> bool:
	var h: int = w.corner(at.x, at.y)
	for y: int in range(at.y - 1, at.y + size + 1):
		for x: int in range(at.x - 1, at.x + size + 1):
			var t: Vector2i = Vector2i(x, y)
			if not w.is_owned(t) or w.has_elements(t) or w.is_water(t) or w.tile_top(t) != h or w.tile_low(t) != h:
				return false
	return true


## Moves the camera over a tile and waits until it stops gliding.
func _focus(screen: UiParkScreen, t: Vector2i) -> void:
	var x: float = t.x * World.TILE + 2.0
	var z: float = t.y * World.TILE + 2.0
	screen.tools.follow_to(Vector3(x, screen.park.world.ground_at(x, z), z), true)
	screen.tools.follow = false
	var last: Vector2 = Vector2(-1.0e9, 0.0)
	for i: int in 240:
		await _frames(1)
		var now: Vector2 = _screen_of(screen, t)
		if now.distance_to(last) < 0.5:
			break
		last = now


func _screen_of(screen: UiParkScreen, t: Vector2i) -> Vector2:
	var x: float = t.x * World.TILE + 2.0
	var z: float = t.y * World.TILE + 2.0
	return screen.view.camera().to_screen(Vector3(x, screen.park.world.ground_at(x, z), z))


func _touch(at: Vector2, pressed: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = 0
	e.position = at
	e.pressed = pressed
	_sub.push_input(e, true)


func _tap(at: Vector2) -> void:
	_touch(at, true)
	await _frames(2)
	_touch(at, false)
	await _frames(3)


func _drag(from: Vector2, to: Vector2, lift: bool = true) -> void:
	_touch(from, true)
	await _frames(2)
	for i: int in 16:
		var e: InputEventScreenDrag = InputEventScreenDrag.new()
		e.index = 0
		e.position = from.lerp(to, float(i + 1) / 16.0)
		_sub.push_input(e, true)
		await _frames(1)
	if lift:
		await _release(to)
	else:
		await _frames(3)


func _release(at: Vector2) -> void:
	_touch(at, false)
	await _frames(4)


## A button is pressed with a mouse event, which is what Godot makes of a
## touch on a control.
func _tap_button(button: UiButton) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		print("finger_land: a button was not there to tap: %s" % (button.label if button != null and is_instance_valid(button) else "null"))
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


func _snap(device: String, name_text: String) -> void:
	await _frames(3)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s.png" % [_out, device, name_text]))


# The layout audit ---------------------------------------------------------------


func _audit(device: String, percent: int) -> void:
	_use(device, percent)
	var screen: UiParkScreen = await _open(device)
	var tag: String = "%s_%d" % [device, percent]
	await _tap_button(screen.hud.buttons.get(&"land"))
	if screen.tools.lander == null:
		_say(tag, "audit", false, "the Land tool did not open")
		await _close()
		return
	# A selection, so Up and Down are live.
	await _tap(screen.tools.free_view_center())
	for mode: int in [LandTool.Mode.RAISE, LandTool.Mode.BUY]:
		screen.tools.lander.set_mode(mode)
		await _frames(4)
		var problems: PackedStringArray = _layout_problems(screen)
		_say(tag, "layout_%s" % LandTool.MODE_NAMES[mode], problems.is_empty(), "fits" if problems.is_empty() else "; ".join(problems))
		await _snap("audit_" + tag, LandTool.MODE_NAMES[mode].to_lower())
	await _close()


## Every Land bar button: inside the safe area, at least 48 dp, clear of every
## other visible button, and out of the hinge band on the Fold (UX 2.6).
func _layout_problems(screen: UiParkScreen) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var safe: Rect2 = UiScale.safe_rect(screen.get_viewport())
	var k: float = UiScale.k
	var mine: Array[UiButton] = []
	_buttons(screen.land_bar, mine)
	var others: Array[UiButton] = []
	_buttons(screen.hud, others)
	_buttons(screen.tool_bar, others)
	if mine.is_empty():
		out.append("no Land bar buttons showing")
	var tall: bool = screen.form == UiScale.Form.TALL
	var view: Vector2 = Vector2(screen.get_viewport().get_visible_rect().size)
	var hinge: bool = tall and minf(view.x, view.y) >= 0.75 * maxf(view.x, view.y)
	for i: int in mine.size():
		var b: UiButton = mine[i]
		var r: Rect2 = b.get_global_rect()
		var name_text: String = b.label if not b.label.is_empty() else str(b.icon)
		if not safe.grow(1.0).encloses(r):
			out.append("%s outside the safe area" % name_text)
		if r.size.x < 48.0 * k - 1.0 or r.size.y < 48.0 * k - 1.0:
			out.append("%s smaller than 48 dp (%s)" % [name_text, r.size / k])
		if hinge and r.end.y > 351.0 * k and r.position.y < 399.0 * k:
			out.append("%s in the hinge band" % name_text)
		for o: UiButton in others:
			if r.intersection(o.get_global_rect()).get_area() > 1.0:
				out.append("%s overlaps %s" % [name_text, o.label if not o.label.is_empty() else str(o.icon)])
		for j: int in range(i + 1, mine.size()):
			if r.intersection(mine[j].get_global_rect()).get_area() > 1.0:
				out.append("%s overlaps %s" % [name_text, mine[j].label])
	return out


func _buttons(node: Node, out: Array[UiButton]) -> void:
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return
	if node is UiButton:
		out.append(node)
	for child: Node in node.get_children():
		_buttons(child, out)
