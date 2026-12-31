# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name FaceTool
extends PlaceTool
## Hangs posters, awnings and neon signs on walls (FEATURES F26, UX 5.3 "On a
## wall"). A tap on a wall hangs the piece at the level the finger is on, on
## the side the camera sees. When that side is taken and the other is free, it
## goes on the other side, so a second tap on the same wall fills both. Turn
## swaps which side comes first. A drag along a row of walls hangs one on each
## when the finger lifts, as one undo. The ghost shows on the wall as soon as
## the finger is down.

const NO_WALL: String = ToolText.NO_WALL
## How near an edge the finger must be on the ground to count, in tiles,
## when no wall is drawn under it.
const NEAR_EDGE: float = 0.35

## Turn: true puts pieces on the far side of the wall first.
var flipped: bool = false

var _dragging: bool = false
## The walls the drag crossed, in order, each once.
var _walls: Array[int] = []
var _cmds: Array[Dictionary] = []
var _cost: int = 0
var _bad: int = 0
var _bad_why: String = ""
## The wall under the mouse at the last hover, 0 for none.
var _hover_wall: int = -1


func tool_name() -> String:
	return "place_face"


## Every drag is a row along the walls.
func paints() -> bool:
	return true


## No Paint switch: a drag always hangs a row.
func can_paint() -> bool:
	return false


func wants_drag(_at: Vector2) -> bool:
	return true


func begin() -> void:
	_tile = Vector2i(-1, -1)
	_text = "Tap a wall to hang it on the side you see. Tap again, or Turn, for the other side. Drag along walls to hang one on each."
	changed.emit()


## The finger is down: the ghost goes on the wall under it before it lifts.
func press(at: Vector2) -> void:
	var wall: int = wall_at(at)
	if wall == 0:
		if host != null and host.view != null:
			host.view.clear_ghost()
		return
	var plan: Dictionary = _plan_for(wall)
	var r: CommandResult = park().check(plan)
	_show_faces([plan] as Array[Dictionary], r.ok)
	_text = ToolText.cost_line(park(), r) if r.ok else ToolText.reason(park(), r)
	changed.emit()


## The mouse over a wall with no button held: the same ghost as a press.
## Only a change of wall redraws it.
func hover(at: Vector2) -> void:
	var wall: int = wall_at(at)
	if wall == _hover_wall:
		return
	_hover_wall = wall
	press(at)


func tap(at: Vector2) -> void:
	_hover_wall = -1
	_reset_row()
	var wall: int = wall_at(at)
	if wall == 0:
		_text = NO_WALL
		say(NO_WALL)
		if host != null and host.view != null:
			host.view.clear_ghost()
		changed.emit()
		return
	var command: Dictionary = _plan_for(wall)
	var name: String = _def_name()
	var result: CommandResult = host.run(command, name)
	if result.ok:
		say("Hung %s." % name, true)
		_text = "Hung %s. Tap the wall again for the other side." % name
	else:
		_text = ToolText.reason(park(), result)
	# The ghost moves to where the next tap on this wall would go.
	var next: Dictionary = _plan_for(wall)
	_show_faces([next] as Array[Dictionary], park().check(next).ok)
	changed.emit()


func long_press(at: Vector2) -> void:
	# Copy what is there, but only another wall piece: a wall itself is built
	# with the wall tool.
	var hit: Dictionary = pick(at)
	if str(hit.get("kind", "")) != "scenery" or not hit.has("def"):
		return
	var def: SceneryDef = park().defs.scenery_item(str(hit["def"]))
	if def != null and def.face:
		def_id = def.id
		changed.emit()


func drag_start(at: Vector2) -> void:
	_reset_row()
	_dragging = true
	_add_wall(at)
	_plan()


func drag_move(at: Vector2) -> void:
	if _dragging and _add_wall(at):
		_plan()


func drag_end(at: Vector2) -> void:
	if not _dragging:
		return
	_add_wall(at)
	_dragging = false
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


## Turn: the other side of the wall comes first, for this row and the next.
func rotate() -> void:
	flipped = not flipped
	if _dragging:
		_plan()
		return
	_text = "Next pieces go on the far side of the wall." if flipped else "Next pieces go on the side you see."
	changed.emit()


func confirm() -> void:
	pass


func refresh() -> void:
	if _dragging:
		_plan()
	changed.emit()


func info() -> Dictionary:
	var out: Dictionary = {"ok": _bad == 0, "cost": _cost, "refund": 0, "text": _text, "can_confirm": false, "can_rotate": true, "label": "Tap a wall"}
	out["can_paint"] = false
	out["painting"] = true
	out["flipped"] = flipped
	out["rotate_label"] = "Turn"
	return out


## The command that hangs this tool's piece on a wall: at the wall's level,
## on the side the camera sees (the far side when turned). When that side is
## taken and the other is free, the other side.
func _plan_for(wall: int) -> Dictionary:
	var w: World = park().world
	var item: Dictionary = w.scenery_item(wall)
	var tile: Vector2i = item["tile"]
	var edge: int = int(item["edge"])
	var level: int = int(item.get("level", 0))
	var face: int = seen_face(edge, _toward())
	if flipped:
		face = 1 - face
	if w.face_piece(tile, edge, level, face) != 0 and w.face_piece(tile, edge, level, 1 - face) == 0:
		face = 1 - face
	return WorldArea.scenery_place_face(def_id, tile.x, tile.y, edge, level, face)


## The face of a wall on side edge of its tile that the camera sees: 0 faces
## the wall's own tile, 1 the tile across. toward is the ground direction
## that goes down the screen, toward the viewer.
static func seen_face(edge: int, toward: Vector2) -> int:
	var d: Vector2i = World.DIRS[posmod(edge, 4)]
	# Face 0 looks back into the wall's own tile, against DIRS[edge].
	return 0 if -(d.x * toward.x + d.y * toward.y) > 0.0 else 1


## The wall drawn under a screen point, nearest the camera, or 0. Each wall
## piece is its face on screen, the edge's length by one level high. Without
## a real camera (the tests), the wall on the edge nearest the finger's
## ground point, at its lowest level. Face pieces are never walls.
func wall_at(at: Vector2) -> int:
	var w: World = park().world
	var cam: CameraRig = host.camera() if host != null else null
	if cam == null or cam.camera() == null:
		var hit: Dictionary = pick(at)
		var id: int = int(hit.get("id", 0))
		if str(hit.get("kind", "")) == "scenery" and _is_wall(w.scenery_item(id)):
			return id
		return _wall_near(_ground(at))
	var best: int = wall_under(host, at, _ground(at))
	return best if best != 0 else _wall_near(_ground(at))


## The wall piece drawn under a screen point, nearest the camera, or 0, by
## each piece's face on screen. g is the finger's ground point in tiles.
## 0 without a real camera. Pure.
static func wall_under(tools: ToolHost, at: Vector2, g: Vector2) -> int:
	var cam: CameraRig = tools.camera() if tools != null else null
	if cam == null or cam.camera() == null or tools.park == null:
		return 0
	var w: World = tools.park.world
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
					if not _is_wall(item):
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


## The piece hanging on the side of a wall the camera sees, or 0. Pure.
static func seen_piece(tools: ToolHost, wall: int) -> int:
	if tools == null or tools.park == null:
		return 0
	var w: World = tools.park.world
	var item: Dictionary = w.scenery_item(wall)
	if not _is_wall(item) or not (item.get("tile") is Vector2i):
		return 0
	var edge: int = int(item["edge"])
	return w.face_piece(item["tile"], edge, int(item.get("level", 0)), seen_face(edge, toward_of(tools)))


## The lowest wall piece on the tile edge nearest a ground point, when the
## point is within NEAR_EDGE of it, or 0.
func _wall_near(g: Vector2) -> int:
	var w: World = park().world
	var t: Vector2i = Vector2i(floori(g.x), floori(g.y))
	var f: Vector2 = g - Vector2(t)
	# Distance to each side of the tile: north, east, south, west.
	var dist: Array[float] = [f.y, 1.0 - f.x, 1.0 - f.y, f.x]
	var best: int = 0
	var best_d: float = NEAR_EDGE
	for side: int in 4:
		if dist[side] > best_d:
			continue
		if not w.in_map(t) and not w.in_map(t + World.DIRS[side]):
			continue
		var key_tile: Vector2i = t if w.in_map(t) else t + World.DIRS[side]
		var key_side: int = side if w.in_map(t) else (side + 2) % 4
		for id: int in w.edge_pieces(key_tile, key_side):
			if id != 0 and _is_wall(w.scenery_item(id)):
				best = id
				best_d = dist[side]
				break
	return best


## True for an edge piece a face piece can hang on: a wall, fence or gate,
## not a face piece itself.
static func _is_wall(item: Dictionary) -> bool:
	return item.has("edge") and not item.has("face")


## Adds the wall under the finger to the row. True when it was new.
func _add_wall(at: Vector2) -> bool:
	var wall: int = wall_at(at)
	if wall == 0 or _walls.has(wall):
		return false
	_walls.append(wall)
	return true


func _reset_row() -> void:
	_walls.clear()
	_cmds.clear()
	_cost = 0
	_bad = 0
	_bad_why = ""
	_dragging = false


## Checks every wall of the row and says the price of the whole row.
func _plan() -> void:
	_cmds.clear()
	_cost = 0
	_bad = 0
	_bad_why = ""
	var p: Park = park()
	var good: Array[Dictionary] = []
	var refused: Array[Dictionary] = []
	for wall: int in _walls:
		if p.world.scenery_item(wall).is_empty():
			continue
		var command: Dictionary = _plan_for(wall)
		var r: CommandResult = p.check(command)
		if r.ok:
			_cmds.append(command)
			_cost += r.cost
			good.append(command)
		else:
			_bad += 1
			refused.append(command)
			if _bad_why.is_empty():
				_bad_why = ToolText.reason(p, r)
	_show_faces(good, true, refused)
	if good.is_empty() and refused.is_empty():
		_text = "Drag along walls to hang one on each."
		changed.emit()
		return
	var words: String = "%s, %s" % [_def_name(), ToolText.count(_cmds.size(), "piece", "pieces")]
	if p.finance.enabled and _cost > 0:
		words += ", %s" % ToolText.money(_cost)
	words += "."
	if _bad > 0:
		words += " %s skipped: %s" % [ToolText.count(_bad, "wall", "walls"), _bad_why]
	_text = words
	changed.emit()


func _commit_row() -> void:
	_plan()
	var list: Array[Dictionary] = _cmds.duplicate()
	var why: String = _bad_why
	var bad: int = _bad
	var crossed: int = _walls.size()
	_reset_row()
	if list.is_empty():
		if crossed == 0:
			say(NO_WALL)
			_text = NO_WALL
		elif bad > 0:
			say("Nothing hung: %s" % why)
		if host != null and host.view != null:
			host.view.clear_ghost()
		changed.emit()
		return
	var name: String = "%s, %s" % [_def_name(), ToolText.count(list.size(), "piece", "pieces")]
	# One drag is one undo. A refused wall is skipped and the rest is hung.
	host.run_many(list, name, 0, true)
	if bad > 0:
		say("Hung %s. %s skipped: %s" % [ToolText.count(list.size(), "piece", "pieces"), ToolText.count(bad, "wall", "walls"), why])
	else:
		say("Hung %s." % name, true)
	_text = ""
	if host != null and host.view != null:
		host.view.clear_ghost()
	changed.emit()


## The ground direction toward the camera, in tiles: the way that goes down
## the screen. (1, 1) without a camera.
func _toward() -> Vector2:
	return toward_of(host)


## The ground direction toward the camera, in tiles. (1, 1) without one.
static func toward_of(tools: ToolHost) -> Vector2:
	var cam: CameraRig = tools.camera() if tools != null else null
	if cam == null or cam.camera() == null:
		return Vector2(1, 1)
	var o: Vector2 = cam.to_screen(Vector3.ZERO)
	return Vector2(cam.to_screen(Vector3(World.TILE, 0, 0)).y - o.y, cam.to_screen(Vector3(0, 0, World.TILE)).y - o.y)


## The finger's spot on the ground, in tiles.
func _ground(at: Vector2) -> Vector2:
	var hit: Dictionary = pick(at)
	if hit.get("ground") is Vector3:
		var g: Vector3 = hit["ground"]
		return Vector2(g.x / World.TILE, g.z / World.TILE)
	var t: Vector2i = tile_at(at)
	return Vector2(t) + Vector2(0.5, 0.5)


## The ghost: each planned piece on its wall and side, a refused one hatched
## (ParkView.show_ghost_edges, with "face").
func _show_faces(commands: Array[Dictionary], ok: bool, refused: Array[Dictionary] = []) -> void:
	if host == null or host.view == null:
		return
	host.view.clear_ghost()
	var pieces: Array = []
	for c: Dictionary in commands:
		pieces.append(_ghost_piece(c, ok))
	for c: Dictionary in refused:
		pieces.append(_ghost_piece(c, false))
	if not pieces.is_empty():
		host.view.show_ghost_edges(pieces, ok and refused.is_empty())


func _ghost_piece(c: Dictionary, ok: bool) -> Dictionary:
	return {"def": def_id, "tile": Vector2i(int(c["x"]), int(c["y"])), "edge": int(c["edge"]), "level": int(c["level"]), "face": int(c["face"]), "ok": ok}
