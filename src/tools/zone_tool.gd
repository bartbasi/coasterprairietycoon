# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name ZoneTool
extends ParkTool
## Paints one staff member's patrol zone (UX 5.9, DESIGN 12.7). The map is a
## grid of cells, 4 by 4 tiles. A one finger drag adds cells or erases them;
## two fingers move the camera as in every paint tool. Nothing is sent while
## painting. Done sends one staff_zone command. Cancel drops the draft. A
## zone is a setting, so it is not on the undo stack (DESIGN 21.2).
## An empty draft means the whole park.

## The zone was sent (saved) or the player took the whole park (saved too).
signal finished(staff_id: int)

var staff_id: int = 0
## True adds cells under the finger, false erases them.
var adding: bool = true
## The draft: cell codes (cell y * StaffStore.ZONE_ROW + cell x).
var cells: Dictionary[int, bool] = {}

var _grid: Vector2i = Vector2i.ZERO
var _last: Vector2i = Vector2i(-1, -1)


func tool_name() -> String:
	return "zone"


func paints() -> bool:
	return true


func begin() -> void:
	cells.clear()
	var p: Park = park()
	if p == null:
		return
	_grid = StaffStore.zone_grid(p)
	var m: StaffMember = p.staff.member(staff_id)
	if m != null:
		for code: int in m.zone:
			cells[code] = true
	_update()


func set_adding(on: bool) -> void:
	adding = on
	_update()


## The member's name for the strip.
func member_name() -> String:
	var p: Park = park()
	var m: StaffMember = p.staff.member(staff_id) if p != null else null
	return m.name if m != null else "Staff"


## The cell under a screen point, or (-1, -1) off the map.
func cell_at(at: Vector2) -> Vector2i:
	var tile: Vector2i = tile_at(at)
	if tile.x < 0 or tile.y < 0:
		return Vector2i(-1, -1)
	var cell: Vector2i = Vector2i(tile.x / StaffStore.ZONE_CELL, tile.y / StaffStore.ZONE_CELL)
	if cell.x >= _grid.x or cell.y >= _grid.y:
		return Vector2i(-1, -1)
	return cell


func tap(at: Vector2) -> void:
	_paint_cell(cell_at(at))
	_update()


func drag_start(at: Vector2) -> void:
	_last = Vector2i(-1, -1)
	drag_move(at)


func drag_move(at: Vector2) -> void:
	var cell: Vector2i = cell_at(at)
	if cell.x < 0:
		return
	if _last.x < 0:
		_paint_cell(cell)
	else:
		# A fast finger skips cells: fill the straight line from the last one.
		for step: Vector2i in _line(_last, cell):
			_paint_cell(step)
	_last = cell
	_update()


func drag_end(_at: Vector2) -> void:
	_last = Vector2i(-1, -1)


func drag_cancel() -> void:
	_last = Vector2i(-1, -1)


func _paint_cell(cell: Vector2i) -> void:
	if cell.x < 0:
		return
	var code: int = cell.y * StaffStore.ZONE_ROW + cell.x
	if adding:
		cells[code] = true
	else:
		cells.erase(code)


## The cells on a straight line from a to b, both included (Bresenham).
static func _line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var at: Vector2i = a
	for guard: int in 4096:
		out.append(at)
		if at == b:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			at.x += sx
		if e2 <= dx:
			err += dx
			at.y += sy
	return out


## Empties the draft. The member keeps the old zone until Done.
func clear_cells() -> void:
	cells.clear()
	_update()


## Cells as [[x, y], ...], in code order, for the command.
func cell_list() -> Array:
	var codes: Array = cells.keys()
	codes.sort()
	var out: Array = []
	for code: Variant in codes:
		out.append([int(code) % StaffStore.ZONE_ROW, int(code) / StaffStore.ZONE_ROW])
	return out


## Sends the zone and ends. False when the park refused it.
func save(list: Array) -> bool:
	var result: CommandResult = host.run(StaffArea.staff_zone(staff_id, list), "Patrol zone", 0, false)
	if not result.ok:
		return false
	finished.emit(staff_id)
	return true


func confirm() -> void:
	if save(cell_list()):
		say("%s's zone is saved." % member_name(), true)


## Takes the whole park: sends an empty zone at once.
func whole_park() -> void:
	cells.clear()
	if save([]):
		say("%s now works the whole park." % member_name(), true)


func info() -> Dictionary:
	var out: Dictionary = super.info()
	out["ok"] = true
	out["can_confirm"] = true
	out["label"] = "Done"
	out["text"] = status_text()
	return out


func status_text() -> String:
	if cells.is_empty():
		return "Whole park. Drag to pick squares."
	return "%d %s, %s" % [cells.size(), "square" if cells.size() == 1 else "squares", "adding" if adding else "erasing"]


func refresh() -> void:
	_update()


## Draws the outline of the draft: the tiles along the edge of each block of
## cells, so a big zone is a few hundred tiles and not thousands.
func edge_tiles() -> Array[Vector2i]:
	var seen: Dictionary[int, bool] = {}
	var out: Array[Vector2i] = []
	var width: int = _width()
	var height: int = _height()
	var codes: Array = cells.keys()
	codes.sort()
	for code_value: Variant in codes:
		var code: int = int(code_value)
		var cx: int = code % StaffStore.ZONE_ROW
		var cy: int = code / StaffStore.ZONE_ROW
		for dir: int in 4:
			var d: Vector2i = World.DIRS[dir]
			var next: int = (cy + d.y) * StaffStore.ZONE_ROW + cx + d.x
			if cx + d.x >= 0 and cx + d.x < StaffStore.ZONE_ROW and cy + d.y >= 0 and cells.has(next):
				continue
			for k: int in StaffStore.ZONE_CELL:
				var tile: Vector2i = _edge_tile(cx, cy, d, k)
				if tile.x < 0 or tile.y < 0 or tile.x >= width or tile.y >= height:
					continue
				var key: int = tile.y * 4096 + tile.x
				if not seen.has(key):
					seen[key] = true
					out.append(tile)
	return out


func _edge_tile(cx: int, cy: int, d: Vector2i, k: int) -> Vector2i:
	var z: int = StaffStore.ZONE_CELL
	var x0: int = cx * z
	var y0: int = cy * z
	if d.x != 0:
		return Vector2i(x0 + (z - 1 if d.x > 0 else 0), y0 + k)
	return Vector2i(x0 + k, y0 + (z - 1 if d.y > 0 else 0))


func _width() -> int:
	var p: Park = park()
	return p.world.width if p != null else 0


func _height() -> int:
	var p: Park = park()
	return p.world.height if p != null else 0


func _update() -> void:
	if host != null and host.view != null:
		host.view.clear_ghost()
		if not cells.is_empty():
			host.view.show_tiles(edge_tiles(), true)
	changed.emit()
