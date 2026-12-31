# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name EdgeTool
extends PlaceTool
## Builds walls, fences, hedges and other edge pieces (DESIGN 18.1a, UX 5.3
## "Walls and fences"). A drag draws one clean row along the tile edges
## (EdgeLine) and builds it when the finger lifts, as one undo. A tap puts one
## piece on the nearest edge; a tap on the same edge again builds the next
## level up. Turn (the Rotate button) faces the row the other way. Refused
## edges are skipped, the rest is built, and the strip says what to do.

## Turn: true faces the fronts the other way from the rule (out of a bend,
## toward the viewer on a straight row, as the walls they join).
var flipped: bool = false

var _line: EdgeLine = EdgeLine.new()
var _dragging: bool = false
## The row's commands that pass the check, their cost, and the edges refused.
var _cmds: Array[Dictionary] = []
var _cost: int = 0
var _bad: int = 0
var _bad_why: String = ""
## The last edge tapped, for the level sign: [x, y, side], or x = -1.
var _last: Vector3i = Vector3i(-1, -1, 0)


func tool_name() -> String:
	return "place_edge"


## Edge pieces are always drawn in rows: every drag is a row.
func paints() -> bool:
	return true


## No Paint switch: walls are always painted (UX 5.3).
func can_paint() -> bool:
	return false


func begin() -> void:
	_tile = Vector2i(-1, -1)
	_text = "Drag along the tile edges to build a row, or along a wall to build on top. Tap an edge for one piece. Tap a wall of the same set to swap it."
	changed.emit()


func wants_drag(_at: Vector2) -> bool:
	return true


func tap(at: Vector2) -> void:
	_reset_row()
	# A tap on a standing piece of another kind swaps it in place: a wall
	# for a door or a window of the set (UX 5.3).
	var hit: int = _piece_at(at)
	if hit != 0 and _swap(hit):
		return
	var e: Vector3i
	if hit != 0:
		# A tap on a piece of the same kind builds on top of it.
		var item: Dictionary = park().world.scenery_item(hit)
		var owner: Vector2i = item["tile"]
		e = Vector3i(owner.x, owner.y, int(item["edge"]))
	else:
		var near: Vector3i = EdgeLine.tap_edge(_ground(at), false)
		var faced: Array[Vector3i] = _facing(EdgeLine.corners_of(near))
		e = _fit(faced[0] if not faced.is_empty() else near)
	if e.x == -9999:
		return
	var name: String = _def_name()
	var result: CommandResult = host.run(WorldArea.scenery_place_edge(def_id, e.x, e.y, e.z), name)
	_last = e
	if result.ok:
		say("Placed %s." % name, true)
	_level_sign()
	_show_edges([e] as Array[Vector3i], result.ok)
	changed.emit()


func drag_start(at: Vector2) -> void:
	_reset_row()
	_dragging = true
	_line = EdgeLine.new()
	_line.add(_ground(at))
	_plan()


func drag_move(at: Vector2) -> void:
	if not _dragging:
		return
	var before: Array[Vector2i] = _line.corners.duplicate()
	_line.add(_ground(at))
	if _line.corners != before:
		_plan()


func drag_end(at: Vector2) -> void:
	if not _dragging:
		return
	_dragging = false
	_line.finish(_ground(at))
	_commit_row()


func drag_cancel() -> void:
	_reset_row()
	_text = ""
	if host != null and host.view != null:
		host.view.clear_ghost()
	changed.emit()


func cancel() -> bool:
	if _dragging:
		drag_cancel()
		return true
	return false


## Turn: faces the row, and the next ones, the other way.
func rotate() -> void:
	flipped = not flipped
	if _dragging:
		_plan()
	else:
		_text = "Fronts turned. The next pieces face the other way." if flipped else "Fronts face the usual way: out of a bend, toward you on a straight row."
		changed.emit()


func confirm() -> void:
	pass


func refresh() -> void:
	if _dragging:
		_plan()
	elif _last.x != -1:
		_level_sign()
	changed.emit()


func info() -> Dictionary:
	var out: Dictionary = {"ok": _bad == 0, "cost": _cost, "refund": 0, "text": _text, "can_confirm": false, "can_rotate": true, "label": "Drag along edges"}
	out["can_paint"] = false
	out["painting"] = true
	out["flipped"] = flipped
	out["rotate_label"] = "Turn"
	out["edge_level"] = _next_level(_last) if _last.x != -1 else -1
	return out


## The edges of the row drawn so far, as [x, y, side].
func row() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for e: Vector3i in _facing(_line.corners):
		var fit: Vector3i = _fit(e)
		if fit.x != -9999:
			out.append(fit)
	return out


func _reset_row() -> void:
	_line = EdgeLine.new()
	_cmds.clear()
	_cost = 0
	_bad = 0
	_bad_why = ""
	_dragging = false


## Checks every edge of the row and says the price of the whole row.
func _plan() -> void:
	_cmds.clear()
	_cost = 0
	_bad = 0
	_bad_why = ""
	var p: Park = park()
	var good: Array[Vector3i] = []
	var refused: Array[Vector3i] = []
	var edges: Array[Vector3i] = row()
	for e: Vector3i in edges:
		var command: Dictionary = WorldArea.scenery_place_edge(def_id, e.x, e.y, e.z)
		var r: CommandResult = p.check(command)
		if r.ok:
			_cmds.append(command)
			_cost += r.cost
			good.append(e)
		else:
			_bad += 1
			refused.append(e)
			if _bad_why.is_empty():
				_bad_why = ToolText.reason(p, r)
	_show_edges(good, true, refused)
	if edges.is_empty():
		_text = "Drag along the tile edges."
		changed.emit()
		return
	var words: String = "%s, %s" % [_def_name(), ToolText.count(_cmds.size(), "piece", "pieces")]
	# Drawn along standing walls, the row goes up a level on all of them.
	var levels: Dictionary[int, bool] = {}
	for e: Vector3i in good:
		levels[_next_level(e)] = true
	if levels.size() == 1 and not levels.has(0):
		words += ", level %d" % (int(levels.keys()[0]) + 1)
	elif levels.size() > 1:
		words += ", each on its next level"
	if p.finance.enabled and _cost > 0:
		words += ", %s" % ToolText.money(_cost)
	words += "."
	if _bad > 0:
		words += " %s skipped: %s" % [ToolText.count(_bad, "edge", "edges"), _bad_why]
	_text = words
	changed.emit()


func _commit_row() -> void:
	_plan()
	var list: Array[Dictionary] = _cmds.duplicate()
	var why: String = _bad_why
	var bad: int = _bad
	_line = EdgeLine.new()
	_cmds.clear()
	if list.is_empty():
		if bad > 0:
			say("Nothing built: %s" % why)
		_text = ""
		if host != null and host.view != null:
			host.view.clear_ghost()
		changed.emit()
		return
	var name: String = "%s, %s" % [_def_name(), ToolText.count(list.size(), "piece", "pieces")]
	# One drag is one undo. A refused edge is skipped and the rest is built.
	host.run_many(list, name, 0, true)
	if bad > 0:
		say("Built %s. %s skipped: %s" % [ToolText.count(list.size(), "piece", "pieces"), ToolText.count(bad, "edge", "edges"), why])
	var last: Dictionary = list[list.size() - 1]
	_last = Vector3i(int(last["x"]), int(last["y"]), int(last["edge"]))
	_level_sign()
	# The row's marks go; the ghost stays on its last edge, a level up.
	_show_edges([_last] as Array[Vector3i], true)
	changed.emit()


## The edges for these corners, facing by the rule: out of a bend, toward
## the viewer on a straight row, and as the walls they join do. Turn flips.
func _facing(corners: Array[Vector2i]) -> Array[Vector3i]:
	if corners.size() < 2:
		return []
	var extra: Array[Vector2i] = []
	var same: int = 0
	var w: World = park().world
	for end: int in [0, corners.size() - 1]:
		var c: Vector2i = corners[end]
		var inner: Vector2i = corners[1] if end == 0 else corners[corners.size() - 2]
		var out_dir: Vector2i = c - inner
		# The four edges that meet at this corner, other than the row's own.
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if c + d == inner:
				continue
			var e: Vector3i = _edge_from_corner(c, d)
			if not w.in_map(Vector2i(e.x, e.y)) or w.edge_pieces(Vector2i(e.x, e.y), e.z) == PackedInt32Array([0, 0, 0, 0]):
				continue
			var first: int = 0
			for id: int in w.edge_pieces(Vector2i(e.x, e.y), e.z):
				if id != 0:
					first = id
					break
			if d == out_dir:
				# A wall on the same line: face as it does.
				var item: Dictionary = w.scenery_item(first)
				var t: Vector2i = item.get("tile", Vector2i(e.x, e.y))
				same = 1 if (t.y == c.y if d.x != 0 else t.x == c.x) else -1
			else:
				extra.append(c + d)
	return EdgeLine.edges(corners, flipped, _toward(), extra, same)


## The edge from corner c one step along d, as [x, y, side] of the tile on
## its larger side.
static func _edge_from_corner(c: Vector2i, d: Vector2i) -> Vector3i:
	if d.y == 0:
		return Vector3i(mini(c.x, c.x + d.x), c.y, 0)
	return Vector3i(c.x, mini(c.y, c.y + d.y), 3)


## The ground direction toward the camera, in tiles: the way that goes down
## the screen. (1, 1) without a camera.
func _toward() -> Vector2:
	var cam: CameraRig = host.camera() if host != null else null
	if cam == null or cam.camera() == null:
		return Vector2(1, 1)
	var o: Vector2 = cam.to_screen(Vector3.ZERO)
	return Vector2(cam.to_screen(Vector3(World.TILE, 0, 0)).y - o.y, cam.to_screen(Vector3(0, 0, World.TILE)).y - o.y)


## Swaps a standing edge piece for the chosen one in place, at its level,
## as one undo: a wall for a door or a window. False when the tap is not
## on a piece that can be swapped, so the tap builds as usual.
func _swap(id: int) -> bool:
	var p: Park = park()
	var item: Dictionary = p.world.scenery_item(id)
	if not item.has("edge") or item.has("face") or not swappable(p, str(item.get("def", "")), def_id):
		return false
	var t: Vector2i = item["tile"]
	var edge: int = int(item["edge"])
	var name: String = _def_name()
	var cash: int = p.finance.cash
	var list: Array[Dictionary] = [WorldArea.scenery_swap_edge(id, def_id)]
	_last = Vector3i(t.x, t.y, edge)
	if host.run_many(list, "Swap for %s" % name):
		var paid: int = cash - p.finance.cash
		var price: String = ""
		if p.finance.enabled and paid != 0:
			price = " Cost %s." % ToolText.money(paid) if paid > 0 else " Refund %s." % ToolText.money(-paid)
		say("Swapped for %s.%s" % [name, price], true)
		_text = "Swapped for %s." % name
	changed.emit()
	return true


## The edge piece drawn under a screen point, nearest the camera, or 0.
## Each piece is its face on screen: the edge's length by one level high.
## Without a real camera (the tests) the view's pick decides.
func _piece_at(at: Vector2) -> int:
	var w: World = park().world
	var cam: CameraRig = host.camera() if host != null else null
	if cam == null or cam.camera() == null:
		var hit: Dictionary = pick(at)
		var id: int = int(hit.get("id", 0))
		var found: Dictionary = w.scenery_item(id)
		# A poster or neon sign on a wall (F26) is not a wall to build on.
		return id if str(hit.get("kind", "")) == "scenery" and found.has("edge") and not found.has("face") else 0
	var g: Vector2 = _ground(at)
	var c: Vector2i = Vector2i(floori(g.x), floori(g.y))
	var origin: Vector3 = cam.ray(at)[0]
	var best: int = 0
	var best_d: float = INF
	var seen: Dictionary[int, bool] = {}
	var up: Vector3 = Vector3(0, World.EDGE_LEVEL_M, 0)
	# A tall stack is hit far in front of the ground point: look 5 tiles round.
	for ty: int in range(c.y - 5, c.y + 6):
		for tx: int in range(c.x - 5, c.x + 6):
			var t: Vector2i = Vector2i(tx, ty)
			if not w.in_map(t):
				continue
			for side: int in 4:
				for id: int in w.edge_pieces(t, side):
					if id == 0 or seen.has(id):
						continue
					seen[id] = true
					var item: Dictionary = w.scenery_item(id)
					if not item.has("edge") or item.has("face"):
						continue
					var owner: Vector2i = item["tile"]
					var p: Vector3 = w.edge_pos(owner, int(item["edge"]), int(item.get("level", 0)))
					var along: Vector3 = Vector3(World.TILE * 0.5, 0, 0) if int(item["edge"]) % 2 == 0 else Vector3(0, 0, World.TILE * 0.5)
					var face: PackedVector2Array = PackedVector2Array([cam.to_screen(p - along), cam.to_screen(p + along),
						cam.to_screen(p + along + up), cam.to_screen(p - along + up)])
					if not Geometry2D.is_point_in_polygon(at, face):
						continue
					var d: float = origin.distance_to(p + up * 0.5)
					if d < best_d:
						best_d = d
						best = id
	return best


## True when a piece of def old may be swapped for one of def new by a tap:
## two different walls of one set (theme), neither of them a top trim.
static func swappable(p: Park, old: String, new: String) -> bool:
	if old == new or p == null or p.defs == null:
		return false
	var a: SceneryDef = p.defs.scenery_item(old)
	var b: SceneryDef = p.defs.scenery_item(new)
	if a == null or b == null or a.cap or b.cap or a.face or b.face or a.theme.is_empty():
		return false
	return a.theme == b.theme and WorldArea.is_edge_def(a) and WorldArea.is_edge_def(b)


## The level the next piece on this edge takes, 0 to 3, or 4 when it is full.
func _next_level(e: Vector3i) -> int:
	var w: World = park().world
	if not w.in_map(Vector2i(e.x, e.y)):
		return -1
	var level: int = w.next_edge_level(Vector2i(e.x, e.y), e.z)
	return World.EDGE_LEVELS if level < 0 else level


## The sign on the last edge: which level comes next.
func _level_sign() -> void:
	var level: int = _next_level(_last)
	if level < 0:
		return
	if level >= World.EDGE_LEVELS:
		_text = "This edge is full."
	else:
		_text = "Level %d of %d next." % [level + 1, World.EDGE_LEVELS]


## The edge as given, or the same edge from the tile across when its own
## tile is off the map. x = -9999 when neither tile is on the map.
func _fit(e: Vector3i) -> Vector3i:
	var w: World = park().world
	if w.in_map(Vector2i(e.x, e.y)):
		return e
	var other: Vector3i = EdgeLine.across(e)
	if w.in_map(Vector2i(other.x, other.y)):
		return other
	return Vector3i(-9999, 0, 0)


## The finger's spot on the ground, in tiles.
func _ground(at: Vector2) -> Vector2:
	var hit: Dictionary = pick(at)
	if hit.get("ground") is Vector3:
		var g: Vector3 = hit["ground"]
		return Vector2(g.x / World.TILE, g.z / World.TILE)
	var t: Vector2i = tile_at(at)
	return Vector2(t) + Vector2(0.5, 0.5)


## The ghost: the piece on the last edge of the row, and the tiles the row
## faces. The view draws one ghost model at a time.
func _show_edges(edges: Array[Vector3i], ok: bool, refused: Array[Vector3i] = []) -> void:
	if host == null or host.view == null:
		return
	host.view.clear_ghost()
	var pieces: Array = []
	for e: Vector3i in edges:
		pieces.append(_ghost_piece(e, ok))
	for e: Vector3i in refused:
		pieces.append(_ghost_piece(e, false))
	if not pieces.is_empty():
		# Every piece of the row at once, each on its edge's slope; a refused
		# one hatched with a cross (ParkView.show_ghost_edges).
		host.view.show_ghost_edges(pieces, ok and refused.is_empty())


## One ghost piece for ParkView.show_ghost_edges: on the edge's next free
## level, or its top level when it is full.
func _ghost_piece(e: Vector3i, ok: bool) -> Dictionary:
	var level: int = _next_level(e)
	if level < 0 or level >= World.EDGE_LEVELS:
		level = World.EDGE_LEVELS - 1
	return {"def": def_id, "tile": Vector2i(e.x, e.y), "edge": e.z, "level": level, "ok": ok}
