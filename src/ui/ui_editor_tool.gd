# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiEditorTool
extends ParkTool
## The map tools of the scenario editor's first step (UX 11.2): paint who owns
## the land, place the park entrance, lay the public road, and mark where
## guests arrive. Every change is one editor command through the tool host, so
## it can be undone. The tool never touches the park by itself.

enum Mode { LAND, GATE, ROAD, ARRIVAL }

## Squares a tap paints, in tiles.
const BRUSHES: PackedInt32Array = [1, 3, 5]
## A road that ends this close to the map edge or to the entrance is joined to it.
const SNAP_TILES: int = 3
## What land for sale costs a tile at first, in cents.
const DEFAULT_PRICE: int = 5000

var mode: Mode = Mode.LAND
## "owned", "sale" or "none" (ScenarioEditArea.LAND_STATES).
var land_state: String = "owned"
var price: int = DEFAULT_PRICE
var brush: int = 3

var _gate_tile: Vector2i = Vector2i(-1, -1)
var _gate_dir: int = 2
var _stroke: Array[Vector2i] = []
var _drag_from: Vector2i = Vector2i(-1, -1)
var _dragging: bool = false
var _text: String = ""


func tool_name() -> String:
	return "editor"


func paints() -> bool:
	return mode == Mode.LAND or mode == Mode.ROAD


func begin() -> void:
	_start_mode()
	changed.emit()


func set_mode(m: Mode) -> void:
	mode = m
	_stroke.clear()
	_dragging = false
	_start_mode()
	if host != null and host.view != null:
		host.view.clear_ghost()
	refresh()
	changed.emit()


func _start_mode() -> void:
	var p: Park = park()
	match mode:
		Mode.LAND:
			_text = "Drag over the land to mark it, or tap to mark a square."
		Mode.GATE:
			if p != null and p.world.in_map(p.world.gate_tile):
				_gate_tile = p.world.gate_tile
				_gate_dir = p.world.gate_dir
			elif p != null:
				_gate_tile = center_tile()
			_text = "Tap where the entrance goes. Turn it to face the road, then Place."
		Mode.ROAD:
			_text = "Drag the road from the edge of the map to the entrance. It stays outside the park."
		Mode.ARRIVAL:
			_text = "Tap the road tile at the edge of the map where guests arrive."


func set_land(state: String, per_tile: int = -1) -> void:
	land_state = state if ScenarioEditArea.LAND_STATES.has(state) else "owned"
	if per_tile > 0:
		price = per_tile
	changed.emit()


func set_brush(n: int) -> void:
	brush = n if BRUSHES.has(n) else 3
	changed.emit()


func next_brush() -> int:
	return BRUSHES[(BRUSHES.find(brush) + 1) % BRUSHES.size()]


# Gestures ----------------------------------------------------------------------

func tap(at: Vector2) -> void:
	var t: Vector2i = tile_at(at)
	if not _in_map(t):
		return
	match mode:
		Mode.LAND:
			var half: int = brush / 2
			_apply_land(Rect2i(t - Vector2i(half, half), Vector2i(brush, brush)))
		Mode.GATE:
			_gate_tile = t
			refresh()
			changed.emit()
		Mode.ROAD:
			# One tap is a one tile road, to be joined by a drag from it.
			_stroke = [t]
			_finish_road()
		Mode.ARRIVAL:
			var done: CommandResult = host.run(ScenarioEditArea.arrival(t.x, t.y), "Arrival point")
			if done.ok:
				_text = "Guests arrive at (%d, %d)." % [t.x, t.y]
			changed.emit()


func drag_start(at: Vector2) -> void:
	var t: Vector2i = tile_at(at)
	if not _in_map(t):
		return
	_dragging = true
	_drag_from = t
	if mode == Mode.ROAD:
		_stroke = [t]
	_preview(t)


func drag_move(at: Vector2) -> void:
	if not _dragging:
		return
	var t: Vector2i = tile_at(at)
	if not _in_map(t):
		return
	if mode == Mode.ROAD:
		_extend(t)
	_preview(t)


func drag_end(at: Vector2) -> void:
	if not _dragging:
		return
	var t: Vector2i = tile_at(at)
	_dragging = false
	if host != null and host.view != null:
		host.view.clear_ghost()
	if mode == Mode.LAND:
		if _in_map(t):
			_apply_land(_rect_of(_drag_from, t))
	elif mode == Mode.ROAD:
		if _in_map(t):
			_extend(t)
		_finish_road()
	changed.emit()


func drag_cancel() -> void:
	_dragging = false
	_stroke.clear()
	if host != null and host.view != null:
		host.view.clear_ghost()


func rotate() -> void:
	if mode == Mode.GATE:
		_gate_dir = (_gate_dir + 1) % 4
		refresh()
		changed.emit()


func confirm() -> void:
	if mode != Mode.GATE or not _in_map(_gate_tile):
		return
	var done: CommandResult = host.run(ScenarioEditArea.gate(_gate_tile.x, _gate_tile.y, _gate_dir), "Park entrance")
	if done.ok:
		_text = "The entrance is placed. Lay the road to it next."
	refresh()
	changed.emit()


func cancel() -> bool:
	if _dragging or not _stroke.is_empty():
		drag_cancel()
		return true
	return false


func refresh() -> void:
	var p: Park = park()
	if p == null or host == null or host.view == null:
		return
	if mode == Mode.GATE and _in_map(_gate_tile):
		var ok: bool = p.check(ScenarioEditArea.gate(_gate_tile.x, _gate_tile.y, _gate_dir)).ok
		host.view.show_ghost_gate(tile_center(_gate_tile), _gate_dir, false, ok or _is_current_gate())


func info() -> Dictionary:
	var out: Dictionary = {"ok": true, "cost": 0, "refund": 0, "text": _text, "can_confirm": false, "can_rotate": false, "label": ""}
	if mode == Mode.GATE:
		out["can_rotate"] = true
		out["label"] = "Place entrance"
		var p: Park = park()
		if p != null and _in_map(_gate_tile):
			var check: CommandResult = p.check(ScenarioEditArea.gate(_gate_tile.x, _gate_tile.y, _gate_dir))
			out["can_confirm"] = check.ok
			out["ok"] = check.ok or _is_current_gate()
			if not check.ok and not _is_current_gate():
				out["text"] = ToolText.reason(p, check)
	return out


# Inside ------------------------------------------------------------------------

func _in_map(t: Vector2i) -> bool:
	var p: Park = park()
	return p != null and p.world.in_map(t)


func _is_current_gate() -> bool:
	var p: Park = park()
	return p != null and p.world.gate_tile == _gate_tile and p.world.gate_dir == _gate_dir


## The rectangle between two tiles, both included.
static func _rect_of(a: Vector2i, b: Vector2i) -> Rect2i:
	var low: Vector2i = Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	var high: Vector2i = Vector2i(maxi(a.x, b.x), maxi(a.y, b.y))
	return Rect2i(low, high - low + Vector2i.ONE)


func _apply_land(rect: Rect2i) -> void:
	var p: Park = park()
	var clipped: Rect2i = rect.intersection(Rect2i(Vector2i.ZERO, Vector2i(p.world.width, p.world.height)))
	if clipped.size.x <= 0 or clipped.size.y <= 0:
		return
	var label: String = {"owned": "Mark as owned", "sale": "Mark for sale", "none": "Mark as not available"}[land_state]
	var done: CommandResult = host.run(ScenarioEditArea.land(clipped, land_state, price), label)
	if done.ok:
		_text = "%d tiles: %s." % [clipped.size.x * clipped.size.y, {"owned": "owned by the park", "sale": "for sale", "none": "not available"}[land_state]]


func _preview(t: Vector2i) -> void:
	if host == null or host.view == null:
		return
	var tiles: Array[Vector2i] = []
	if mode == Mode.LAND:
		var rect: Rect2i = _rect_of(_drag_from, t)
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				tiles.append(Vector2i(x, y))
				if tiles.size() > 2500:
					break
	elif mode == Mode.ROAD:
		tiles = _stroke.duplicate()
	host.view.show_tiles(tiles, true)


## Adds the tiles from the end of the stroke to t, one step at a time. Going
## back over the stroke takes tiles off its end.
func _extend(t: Vector2i) -> void:
	if _stroke.is_empty():
		_stroke = [t]
		return
	var guard: int = 0
	while _stroke[_stroke.size() - 1] != t and guard < 400:
		guard += 1
		var at: Vector2i = _stroke[_stroke.size() - 1]
		var delta: Vector2i = t - at
		var step: Vector2i = Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
		var next: Vector2i = at + step
		var seen: int = _stroke.find(next)
		if seen >= 0:
			_stroke.resize(seen + 1)
		else:
			_stroke.append(next)


## The road the stroke makes, as editor_road tiles, or [] with the reason said.
func road_tiles(tiles: Array[Vector2i]) -> Array:
	var w: World = park().world
	var out: Array = []
	for t: Vector2i in tiles:
		var piece: Vector2i = w.ground_piece(t)
		if piece.x < 0:
			say("The ground is too steep for a road at (%d, %d). Level it with the Land tool first." % [t.x, t.y])
			return []
		out.append([t.x, t.y, piece.x, piece.y])
	return out


func _finish_road() -> void:
	var p: Park = park()
	var tiles: Array[Vector2i] = _snapped(_stroke)
	_stroke.clear()
	if tiles.is_empty() or p == null:
		return
	var list: Array = road_tiles(tiles)
	if list.is_empty():
		return
	var done: CommandResult = host.run(ScenarioEditArea.road(list), "Road")
	if not done.ok:
		return
	_text = "Road laid: %d tiles." % tiles.size()
	# The first road that reaches the edge of the map is where guests arrive.
	if p.world.paths.node(p.world.arrival_node) == null:
		for edge_tile: Vector2i in [tiles[0], tiles[tiles.size() - 1]]:
			if _on_edge(edge_tile):
				var arrived: CommandResult = host.run(ScenarioEditArea.arrival(edge_tile.x, edge_tile.y), "Arrival point")
				if arrived.ok:
					_text = "Road laid. Guests arrive at the edge of the map."
				break


func _on_edge(t: Vector2i) -> bool:
	var w: World = park().world
	return t.x == 0 or t.y == 0 or t.x == w.width - 1 or t.y == w.height - 1


## The stroke, joined to the nearest map edge at its start and to the front of
## the entrance at its end when they are close.
func _snapped(tiles: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = tiles.duplicate()
	if out.is_empty():
		return out
	var w: World = park().world
	var first: Vector2i = out[0]
	var edge: Vector2i = first
	var best: int = SNAP_TILES + 1
	for candidate: Vector2i in [Vector2i(0, first.y), Vector2i(w.width - 1, first.y), Vector2i(first.x, 0), Vector2i(first.x, w.height - 1)]:
		var d: int = absi(candidate.x - first.x) + absi(candidate.y - first.y)
		if d < best:
			best = d
			edge = candidate
	if edge != first and best <= SNAP_TILES:
		var lead: Array[Vector2i] = []
		var at: Vector2i = first
		while at != edge:
			at += Vector2i(signi(edge.x - at.x), signi(edge.y - at.y))
			lead.append(at)
		lead.reverse()
		lead.append_array(out)
		out = lead
	if w.in_map(w.gate_tile):
		var front: Vector2i = w.gate_tile + World.DIRS[w.gate_dir]
		var last: Vector2i = out[out.size() - 1]
		var gap: int = absi(front.x - last.x) + absi(front.y - last.y)
		if gap > 0 and gap <= SNAP_TILES:
			var at2: Vector2i = last
			while at2 != front:
				var delta: Vector2i = front - at2
				at2 += Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
				if not out.has(at2):
					out.append(at2)
	return out
