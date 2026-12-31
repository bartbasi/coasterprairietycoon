# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name LandTool
extends ParkTool
## The Land tool (UX 5.4 to 5.6, DESIGN 5.3 to 5.5, brief section 9): shape
## the ground, set water, buy land.
##
## Picking land: a tap picks a square of the chosen size (1, 3 or 5 tiles)
## around the tile. A one finger drag that starts off the selection draws a
## rectangle. Two fingers move the camera, as in every paint tool.
## Raise and Water: a one finger drag that starts on the selection (or one tile
## round it) moves it up or down, one step per 24 dp of finger travel, with
## the new ground and the price shown live. Up and Down in the bar do the same
## one step at a time, for one thumb. If a step would be refused, the tool
## stops at the last good step and says why.
## Level sets the selection to the height of the corner touched first. Smooth
## moves each selected corner 1 m toward its neighbors, once per press.
## Buy: tap or drag marks land for sale.
## Paint (DESIGN 5.2): a tap paints a square of the chosen size, a drag paints
## a stroke of such squares along the finger, on owned land. Unlike the other
## modes it does not wait for the button: lifting the finger paints, and the
## whole stroke is one undo entry. The bar picks the surface.
##
## Nothing changes the park until the primary button: "Raise 3 m, $144",
## "Level, $120", "Buy 24 tiles, $1,200". Each press is one command and one
## undo entry. With nothing waiting the button says Done and closes the tool.
## Cancel drops what is waiting, then the selection, then closes the tool.

enum Mode { RAISE, LEVEL, SMOOTH, WATER, BUY, PAINT }
enum DragKind { NONE, SELECT, LIFT, MARK, PAINT }

const LandGhost = preload("res://src/render/land_ghost.gd")
## UX 2.2: 24 dp of finger travel per step.
const STEP_DP: float = 24.0
const SIZES: PackedInt32Array = [1, 3, 5]
const MODE_NAMES: PackedStringArray = ["Raise", "Level", "Smooth", "Water", "Buy", "Paint"]
## The ground paints, in the order of World.paint values (DESIGN 5.2).
const SURFACE_NAMES: PackedStringArray = ["Grass", "Short grass", "Sand", "Dirt", "Rock"]
## Said when this build has no paint command yet.
const ALREADY: String = "That ground is %s already."

var mode: Mode = Mode.RAISE
## Side of the square a tap picks, in tiles.
var size: int = 3
## Meters per step for Raise. 2 m steps make level areas a path slope apart.
var step_m: int = 1
## The picked tiles. Size zero means nothing is picked.
var selection: Rect2i = Rect2i()
## Meters waiting to be applied (Raise and Water), up positive.
var steps: int = 0
## Level: the height of the corner touched first.
var level_height: int = 0
## Buy: tiles marked to buy, in the order marked.
var marked: Array[Vector2i] = []
## The check of the command waiting, or null when nothing waits.
var result: CommandResult = null
## Why the next step was refused, or null.
var refusal: CommandResult = null

var _water_base: int = 0
var _drag: DragKind = DragKind.NONE
var _drag_from: Vector2 = Vector2.ZERO
var _drag_tile: Vector2i = Vector2i(-1, -1)
var _drag_steps: int = 0
var _before_selection: Rect2i = Rect2i()
var _before_marked: Array[Vector2i] = []
var _mark_adding: bool = true
var _last_mark: Vector2i = Vector2i(-1, -1)
var _ghost: Node3D = null
## Paint: the surface picked, and the tiles of the stroke under the finger.
var surface: int = 1
var stroke: Array[Vector2i] = []
var _stroke_has: Dictionary[Vector2i, bool] = {}
var _last_stamp: Vector2i = Vector2i(-1, -1)


func tool_name() -> String:
	return "land"


func paints() -> bool:
	return true


func begin() -> void:
	if host != null and host.view != null and park() != null:
		_ghost = LandGhost.new()
		_ghost.name = "LandGhost"
		host.view.add_child(_ghost)
		_ghost.setup(park().world, host.view.style)
	_update()


func end() -> void:
	super.end()
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null


func set_mode(m: Mode) -> void:
	if m == mode:
		return
	mode = m
	steps = 0
	refusal = null
	marked.clear()
	_clear_stroke()
	if mode == Mode.BUY or mode == Mode.PAINT:
		selection = Rect2i()
	elif selection.size.x > 0:
		_picked()
	_update()


func set_surface(i: int) -> void:
	surface = clampi(i, 0, SURFACE_NAMES.size() - 1)
	_update()


func set_size(n: int) -> void:
	size = n if SIZES.has(n) else 3
	_update()


## The next size after this one, for a chip that cycles 1, 3, 5.
func next_size() -> int:
	var at: int = SIZES.find(size)
	return SIZES[(at + 1) % SIZES.size()]


func set_step(meters: int) -> void:
	step_m = 2 if meters == 2 else 1
	_update()


## The meters one step moves in this mode.
func step_size() -> int:
	return step_m if mode == Mode.RAISE else 1


## Up (+1) or Down (-1) one step, from the bar.
func nudge(dir: int) -> void:
	if mode != Mode.RAISE and mode != Mode.WATER:
		return
	if selection.size.x <= 0:
		say("Pick some land first: tap it or drag across it.")
		return
	_seek(steps + signi(dir) * step_size())
	if refusal != null:
		say(ToolText.reason(park(), refusal))
	_update()


# Gestures ------------------------------------------------------------------


func tap(at: Vector2) -> void:
	var p: Park = park()
	var tile: Vector2i = tile_at(at)
	if p == null or not p.world.in_map(tile):
		return
	if mode == Mode.BUY:
		_toggle_mark(tile, true)
		_update()
		return
	if mode == Mode.PAINT:
		_clear_stroke()
		_stamp(tile)
		_paint_stroke()
		return
	var half: int = size / 2
	var from: Vector2i = Vector2i(clampi(tile.x - half, 0, p.world.width - 1), clampi(tile.y - half, 0, p.world.height - 1))
	var to: Vector2i = Vector2i(clampi(tile.x + half, 0, p.world.width - 1), clampi(tile.y + half, 0, p.world.height - 1))
	selection = Rect2i(from, to - from + Vector2i.ONE)
	level_height = _corner_height_at(at)
	_picked()
	_update()


func drag_start(at: Vector2) -> void:
	var p: Park = park()
	if p == null:
		return
	var tile: Vector2i = tile_at(at)
	if mode == Mode.PAINT:
		_drag = DragKind.PAINT
		_clear_stroke()
		drag_move(at)
		return
	if mode == Mode.BUY:
		_drag = DragKind.MARK
		_before_marked = marked.duplicate()
		_mark_adding = not marked.has(tile)
		_last_mark = Vector2i(-1, -1)
		drag_move(at)
		return
	if (mode == Mode.RAISE or mode == Mode.WATER) and _on_selection(tile):
		_drag = DragKind.LIFT
		_drag_from = at
		_drag_steps = steps
		return
	if not p.world.in_map(tile):
		_drag = DragKind.NONE
		return
	_drag = DragKind.SELECT
	_before_selection = selection
	_drag_tile = tile
	level_height = _corner_height_at(at)
	drag_move(at)


func drag_move(at: Vector2) -> void:
	var p: Park = park()
	if p == null:
		return
	match _drag:
		DragKind.LIFT:
			var per: float = STEP_DP * (host.px_per_dp() if host != null else 1.0)
			var n: int = int((_drag_from.y - at.y) / maxf(per, 0.001))
			var target: int = _drag_steps + n * step_size()
			if target != steps or refusal != null:
				_seek(target)
				_update()
		DragKind.SELECT:
			var tile: Vector2i = tile_at(at)
			tile = Vector2i(clampi(tile.x, 0, p.world.width - 1), clampi(tile.y, 0, p.world.height - 1))
			var from: Vector2i = Vector2i(mini(tile.x, _drag_tile.x), mini(tile.y, _drag_tile.y))
			var to: Vector2i = Vector2i(maxi(tile.x, _drag_tile.x), maxi(tile.y, _drag_tile.y))
			var rect: Rect2i = Rect2i(from, to - from + Vector2i.ONE)
			if rect != selection:
				selection = rect
				_picked()
				_update()
		DragKind.PAINT:
			var tile: Vector2i = tile_at(at)
			if not p.world.in_map(tile) or tile == _last_stamp:
				return
			if _last_stamp.x < 0:
				_stamp(tile)
			else:
				for t: Vector2i in ZoneTool._line(_last_stamp, tile):
					_stamp(t)
			_last_stamp = tile
			_update()
		DragKind.MARK:
			var tile: Vector2i = tile_at(at)
			if not p.world.in_map(tile) or tile == _last_mark:
				return
			if _last_mark.x < 0:
				_toggle_mark(tile, false)
			else:
				for t: Vector2i in ZoneTool._line(_last_mark, tile):
					if t != _last_mark:
						_toggle_mark(t, false)
			_last_mark = tile
			_update()


func drag_end(_at: Vector2) -> void:
	var painting: bool = _drag == DragKind.PAINT
	_drag = DragKind.NONE
	if painting:
		_paint_stroke()


func drag_cancel() -> void:
	match _drag:
		DragKind.LIFT:
			_seek(_drag_steps)
		DragKind.SELECT:
			selection = _before_selection
			_picked()
		DragKind.MARK:
			marked = _before_marked.duplicate()
		DragKind.PAINT:
			_clear_stroke()
	_drag = DragKind.NONE
	_update()


# Commit and cancel ---------------------------------------------------------


## The command waiting for the primary button, or {} when none.
func pending_command() -> Dictionary:
	match mode:
		Mode.RAISE:
			if selection.size.x > 0 and steps != 0:
				return LandArea.raise(selection, steps)
		Mode.WATER:
			if selection.size.x > 0 and steps != 0 and not (steps < 0 and _selection_dry()):
				return LandArea.water(selection, clampi(_water_base + steps, 0, World.MAX_HEIGHT))
		Mode.LEVEL:
			if selection.size.x > 0:
				return LandArea.level(selection, level_height)
		Mode.SMOOTH:
			if selection.size.x > 0:
				return LandArea.smooth(selection)
		Mode.BUY:
			if not marked.is_empty():
				return LandArea.buy(marked)
	return {}


## True when a command waits (one that would change something).
func has_pending() -> bool:
	return result != null and result.error != "no_change"


func confirm() -> void:
	if not has_pending():
		if host != null:
			host.close_tool()
		return
	if not result.ok:
		say(ToolText.reason(park(), result))
		return
	var done: CommandResult = host.run(pending_command(), _undo_label())
	if not done.ok:
		_update()
		return
	var warnings: Array = done.data.get("warnings", [])
	for w: Variant in warnings:
		say("%s lost its lake. Boats need 24 tiles of water." % str((w as Dictionary).get("name", "A dock")))
	steps = 0
	refusal = null
	marked.clear()
	_picked()
	_update()


func cancel() -> bool:
	if not stroke.is_empty():
		_clear_stroke()
		_update()
		return true
	if steps != 0 or not marked.is_empty() or refusal != null:
		steps = 0
		refusal = null
		marked.clear()
		_update()
		return true
	if selection.size.x > 0:
		selection = Rect2i()
		_update()
		return true
	return false


func refresh() -> void:
	if selection.size.x > 0:
		_water_base = _water_start(selection)
	var keep: Array[Vector2i] = []
	for t: Vector2i in marked:
		if park().world.is_for_sale(t):
			keep.append(t)
	marked = keep
	_update()


# Words ---------------------------------------------------------------------


func info() -> Dictionary:
	var out: Dictionary = super.info()
	var p: Park = park()
	if p == null:
		return out
	var money_on: bool = p.finance.enabled
	out["text"] = status_text()
	if has_pending():
		out["ok"] = result.ok
		out["cost"] = result.cost
		out["can_confirm"] = result.ok
		var label: String = action_name()
		if money_on and result.cost > 0:
			label = "%s, %s" % [label, ToolText.money(result.cost)]
		out["label"] = label
	else:
		out["ok"] = true
		out["can_confirm"] = true
		out["label"] = "Done"
	out["mode"] = MODE_NAMES[mode]
	return out


## What the primary button does: "Raise 3 m", "Water down 1 m", "Buy 4 tiles".
func action_name() -> String:
	match mode:
		Mode.RAISE:
			return "%s %d m" % ["Raise" if steps > 0 else "Lower", absi(steps)]
		Mode.WATER:
			return "Water %s %d m" % ["up" if steps > 0 else "down", absi(steps)]
		Mode.LEVEL:
			return "Level"
		Mode.SMOOTH:
			return "Smooth"
		Mode.BUY:
			return "Buy %s" % ToolText.count(marked.size(), "tile", "tiles")
	return "Done"


func _undo_label() -> String:
	match mode:
		Mode.RAISE:
			return "Land %s %d m" % ["up" if steps > 0 else "down", absi(steps)]
		Mode.WATER:
			return "Water %s %d m" % ["up" if steps > 0 else "down", absi(steps)]
		Mode.LEVEL:
			return "Level land"
		Mode.SMOOTH:
			return "Smooth land"
		Mode.BUY:
			return "Land, %s" % ToolText.count(marked.size(), "tile", "tiles")
	return "Land"


## The strip's line: what is picked, what would happen, or why not.
func status_text() -> String:
	var p: Park = park()
	if p == null:
		return ""
	var w: World = p.world
	var lines: PackedStringArray = PackedStringArray()
	if mode == Mode.PAINT:
		if stroke.is_empty():
			return "Drag to paint %s on your land. Each stroke is one undo." % SURFACE_NAMES[surface].to_lower()
		var cost: int = paint_cost()
		var money: String = ", %s" % ToolText.money(cost) if p.finance.enabled and cost > 0 else ""
		return "%s: %s%s." % [SURFACE_NAMES[surface], ToolText.count(stroke.size(), "tile", "tiles"), money]
	if mode == Mode.BUY:
		if marked.is_empty():
			lines.append("Land for sale has a dashed edge and coins. Tap or drag to pick it.")
		elif result != null and not result.ok:
			lines.append(ToolText.reason(p, result))
		else:
			lines.append("%s picked." % ToolText.count(marked.size(), "tile", "tiles"))
	elif selection.size.x <= 0:
		match mode:
			Mode.WATER:
				lines.append("Tap or drag to pick land. Then drag up or down on it for water.")
			Mode.LEVEL:
				lines.append("Tap or drag to pick land. It levels to the corner you touch first.")
			Mode.SMOOTH:
				lines.append("Tap or drag to pick land to smooth.")
			_:
				lines.append("Tap or drag to pick land. Then drag up or down on it.")
	else:
		var where: String = "%d by %d tiles" % [selection.size.x, selection.size.y]
		match mode:
			Mode.RAISE:
				if steps == 0:
					lines.append("%s, ground %s. Drag up or down on it." % [where, _height_range(w)])
				else:
					lines.append(_change_line())
			Mode.WATER:
				var level: int = clampi(_water_base + steps, 0, World.MAX_HEIGHT)
				lines.append("%s. Water level %d m." % [where, level] if steps != 0 or w.is_water(selection.position) else "%s. Drag up to fill it with water." % where)
			Mode.LEVEL:
				lines.append("%s. Level to %d m." % [where, level_height])
			Mode.SMOOTH:
				lines.append("%s. Each press smooths one step." % where)
		if result != null and not result.ok and result.error != "no_change":
			lines.append(ToolText.reason(p, result))
		elif result != null and result.error == "no_change" and (mode == Mode.LEVEL or mode == Mode.SMOOTH):
			lines.append("It's already %s." % ("level" if mode == Mode.LEVEL else "smooth"))
		if refusal != null:
			lines.append("Can't go further: %s" % ToolText.reason(p, refusal))
	if result != null and result.ok:
		for v: Variant in result.data.get("warnings", []):
			lines.append("%s would lose its lake." % str((v as Dictionary).get("name", "A dock")))
		if not ToolText.clears(result).is_empty():
			lines.append(ToolText.clears(result))
	return " ".join(lines)


func _change_line() -> String:
	var text: String = "%s %d m." % ["Up" if steps > 0 else "Down", absi(steps)]
	if result != null and result.ok:
		var pushed: int = int(result.data.get("pushed", 0))
		if pushed > 0:
			text += " The slope moves %s more." % ToolText.count(pushed, "corner", "corners")
	return text


func _height_range(w: World) -> String:
	var lo: int = World.MAX_HEIGHT
	var hi: int = 0
	for cy: int in range(selection.position.y, selection.end.y + 1):
		for cx: int in range(selection.position.x, selection.end.x + 1):
			lo = mini(lo, w.corner(cx, cy))
			hi = maxi(hi, w.corner(cx, cy))
	return "%d m" % lo if lo == hi else "%d to %d m" % [lo, hi]


# Paint ---------------------------------------------------------------------


## The stroke as commands: one per run of tiles along a row, so no tile is
## paid twice, leaving out tiles that already have the surface. Rows by y,
## then x.
func paint_commands() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if stroke.is_empty():
		return out
	var w: World = park().world if park() != null else null
	var tiles: Array[Vector2i] = []
	for t: Vector2i in stroke:
		if w == null or w.paint.size() != w.width * w.height or w.paint[t.y * w.width + t.x] != surface:
			tiles.append(t)
	if tiles.is_empty():
		return out
	tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var start: Vector2i = tiles[0]
	var length: int = 1
	for i: int in range(1, tiles.size() + 1):
		var t: Vector2i = tiles[i] if i < tiles.size() else Vector2i(-9, -9)
		if t.y == start.y and t.x == start.x + length:
			length += 1
			continue
		out.append(LandArea.paint(Rect2i(start, Vector2i(length, 1)), surface))
		start = t
		length = 1
	return out


## What the stroke would cost, from the checks. Pure.
func paint_cost() -> int:
	var p: Park = park()
	var total: int = 0
	if p == null:
		return 0
	for command: Dictionary in paint_commands():
		var r: CommandResult = p.check(command)
		if r.ok:
			total += r.cost
	return total


## Adds a square of the chosen size round a tile to the stroke, owned tiles
## only (the park can paint only its own land, DESIGN 5.2).
func _stamp(tile: Vector2i) -> void:
	var p: Park = park()
	var half: int = size / 2
	for y: int in range(tile.y - half, tile.y - half + size):
		for x: int in range(tile.x - half, tile.x - half + size):
			var t: Vector2i = Vector2i(x, y)
			if p.world.in_map(t) and p.world.is_owned(t) and not _stroke_has.has(t):
				_stroke_has[t] = true
				stroke.append(t)


## Paints the stroke as one undo entry, then forgets it.
func _paint_stroke() -> void:
	if stroke.is_empty():
		_update()
		return
	var commands: Array[Dictionary] = paint_commands()
	var label: String = "Paint %s" % SURFACE_NAMES[surface].to_lower()
	if commands.is_empty():
		say(ALREADY % SURFACE_NAMES[surface].to_lower())
	elif host != null:
		host.run_many(commands, label)
	_clear_stroke()
	_update()


func _clear_stroke() -> void:
	stroke.clear()
	_stroke_has.clear()
	_last_stamp = Vector2i(-1, -1)


## The label over the selection: "up 3 m, $144" (UX 5.4).
func label_text() -> String:
	if not has_pending() or mode == Mode.BUY:
		return ""
	var p: Park = park()
	var text: String = action_name().to_lower()
	if p != null and p.finance.enabled and result.cost > 0:
		text += ", " + ToolText.money(result.cost)
	return text


# Inside --------------------------------------------------------------------


## Where the water tool counts from. Water that is already in the selection:
## its level. Dry land: the highest low corner among the tiles, so the first
## step up floods every tile of the selection and the player sees it (counting
## from the lowest corner put the first meter under most of the ground).
func _water_start(rect: Rect2i) -> int:
	var w: World = park().world
	var high: int = 0
	for y: int in range(maxi(rect.position.y, 0), mini(rect.end.y, w.height)):
		for x: int in range(maxi(rect.position.x, 0), mini(rect.end.x, w.width)):
			var t: Vector2i = Vector2i(x, y)
			if w.is_water(t):
				return LandArea.water_base(w, rect)
			high = maxi(high, w.tile_low(t))
	return high


## True when no tile of the selection holds water.
func _selection_dry() -> bool:
	var w: World = park().world
	for y: int in range(maxi(selection.position.y, 0), mini(selection.end.y, w.height)):
		for x: int in range(maxi(selection.position.x, 0), mini(selection.end.x, w.width)):
			if w.is_water(Vector2i(x, y)):
				return false
	return true


## A new selection: steps start again and water starts from what is there.
func _picked() -> void:
	steps = 0
	refusal = null
	if selection.size.x > 0 and park() != null:
		_water_base = _water_start(selection)


func _on_selection(tile: Vector2i) -> bool:
	return selection.size.x > 0 and selection.grow(1).has_point(tile)


## The height of the corner nearest the finger, for Level.
func _corner_height_at(at: Vector2) -> int:
	var p: Park = park()
	var hit: Dictionary = pick(at)
	if hit.get("ground") is Vector3:
		var g: Vector3 = hit["ground"]
		return p.world.corner(roundi(g.x / World.TILE), roundi(g.z / World.TILE))
	var t: Vector2i = tile_at(at)
	return p.world.corner(t.x, t.y)


## Moves the waiting steps toward target one step at a time and stops at the
## last one the park allows.
func _seek(target: int) -> void:
	refusal = null
	var p: Park = park()
	if p == null or selection.size.x <= 0:
		return
	var unit: int = step_size()
	# Dry land has no water to lower: a drag down does nothing.
	if mode == Mode.WATER and target < 0 and _selection_dry():
		target = 0
	while steps != target:
		var next: int = steps + (unit if target > steps else -unit)
		if (target > steps and next > target) or (target < steps and next < target):
			next = target
		if next == 0:
			steps = 0
			continue
		var command: Dictionary = LandArea.raise(selection, next) if mode == Mode.RAISE else LandArea.water(selection, clampi(_water_base + next, 0, World.MAX_HEIGHT))
		var r: CommandResult = p.check(command)
		if not r.ok and r.error != "no_change":
			refusal = r
			return
		steps = next


func _toggle_mark(tile: Vector2i, from_tap: bool) -> void:
	var p: Park = park()
	var at: int = marked.find(tile)
	if from_tap:
		if at >= 0:
			marked.remove_at(at)
			return
		if not p.world.is_for_sale(tile):
			say("The park owns that land already." if p.world.is_owned(tile) else "That land isn't for sale.")
			return
		marked.append(tile)
		return
	if _mark_adding:
		if at < 0 and p.world.is_for_sale(tile):
			marked.append(tile)
	elif at >= 0:
		marked.remove_at(at)


func _update() -> void:
	var p: Park = park()
	var command: Dictionary = pending_command()
	result = p.check(command) if p != null and not command.is_empty() else null
	if host != null and host.view != null:
		# The land preview is its own node; the ghost layer only marks the
		# map's trees the change would clear.
		host.view.clear_ghost()
		host.mark_trees(result)
	if _ghost != null and is_instance_valid(_ghost):
		var corners: Array = []
		var waters: Array = []
		var bad: Array = []
		var ok: bool = true
		if result != null:
			ok = result.ok or result.error == "no_change"
			corners = result.data.get("corners", [])
			waters = result.data.get("water", [])
			bad = result.data.get("bad", [])
		var shown: Array[Vector2i] = stroke if mode == Mode.PAINT else marked
		_ghost.show_preview(selection, corners, waters, ok, bad, shown, mode == Mode.BUY, label_text())
	changed.emit()
