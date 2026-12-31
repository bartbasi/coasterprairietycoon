# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name DemolishTool
extends ParkTool
## Marks things to demolish, then removes them on confirm (UX 5.8). Tap marks
## or unmarks one thing. A drag marks every path and scenery item it crosses.
## Rides and stalls are marked by tap only, and get a confirm card. Terrain is
## never demolished; track pieces are removed in the track builder.

## Marked things: {"kind": "path" | "scenery" | "ride" | "stall", "id": int,
## "tiles": Array[Vector2i]}, in the order they were marked.
var marks: Array[Dictionary] = []
var _refund: int = 0
var _text: String = ""
var _reason: String = ""
## The walls crossed by the drag going on now, by their lowest piece.
var _crossed: Dictionary[int, bool] = {}


func tool_name() -> String:
	return "demolish"


func paints() -> bool:
	return true


func begin() -> void:
	marks.clear()
	_update()


## True when a ride or stall is marked, so the panel shows a confirm card.
func needs_card() -> bool:
	for m: Dictionary in marks:
		if m["kind"] == "ride" or m["kind"] == "stall":
			return true
	return false


func tap(at: Vector2) -> void:
	var hit: Dictionary = pick(at)
	var kind: String = str(hit.get("kind", ""))
	var id: int = int(hit.get("id", 0))
	if kind == "track":
		kind = "ride"
	if kind not in ["path", "scenery", "ride", "stall"] or id == 0:
		# A wall drawn under the finger that the view's pick did not report.
		var wall: int = FaceTool.wall_under(host, at, _ground_of(hit))
		if wall != 0:
			kind = "scenery"
			id = wall
			hit["tile"] = park().world.scenery_item(wall).get("tile", Vector2i(-1, -1))
	if kind not in ["path", "scenery", "ride", "stall"] or id == 0:
		say("Nothing to demolish there.")
		return
	# A poster, awning or neon sign on the side of the wall we see comes off
	# before the wall (F26): the first tap marks it, the next one the wall.
	if kind == "scenery":
		var piece: int = FaceTool.seen_piece(host, id)
		if piece != 0 and _find("scenery", piece) < 0:
			_mark("scenery", piece, hit)
			_update()
			return
	var stack: PackedInt32Array = _stack(kind, id)
	if not stack.is_empty():
		# A wall comes down from the top (DESIGN 18.1a): each tap marks the
		# top piece not marked yet. When all are marked, a tap unmarks them.
		var top: int = 0
		for level: int in range(stack.size() - 1, -1, -1):
			if stack[level] != 0 and _find("scenery", stack[level]) < 0:
				top = stack[level]
				break
		if top == 0:
			for piece: int in stack:
				var at_mark: int = _find("scenery", piece)
				if at_mark >= 0:
					marks.remove_at(at_mark)
		else:
			_mark("scenery", top, hit)
		_update()
		return
	var i: int = _find(kind, id)
	if i >= 0:
		marks.remove_at(i)
	else:
		_mark(kind, id, hit)
	_update()


func drag_start(at: Vector2) -> void:
	_crossed.clear()
	drag_move(at)


func drag_move(at: Vector2) -> void:
	var hit: Dictionary = pick(at)
	var kind: String = str(hit.get("kind", ""))
	var id: int = int(hit.get("id", 0))
	if kind not in ["path", "scenery"] or id == 0:
		return
	var stack: PackedInt32Array = _stack(kind, id)
	if not stack.is_empty():
		# A drag takes one piece of each wall it crosses: the top one not
		# marked yet. So a second drag along the same walls marks the level
		# under it, and one Demolish takes a whole storey or the whole house.
		if _crossed.has(stack[0]):
			return
		var top: int = 0
		for level: int in range(stack.size() - 1, -1, -1):
			if stack[level] != 0 and _find("scenery", stack[level]) < 0:
				top = stack[level]
				break
		if top == 0:
			return
		_crossed[stack[0]] = true
		id = top
	elif _find(kind, id) >= 0:
		return
	_mark(kind, id, hit)
	_update()


## The ground point of a pick, in tiles.
static func _ground_of(hit: Dictionary) -> Vector2:
	if hit.get("ground") is Vector3:
		var g: Vector3 = hit["ground"]
		return Vector2(g.x / World.TILE, g.z / World.TILE)
	if hit.get("tile") is Vector2i:
		return Vector2(hit["tile"] as Vector2i) + Vector2(0.5, 0.5)
	return Vector2(-100, -100)


## The pieces of the edge an edge piece stands on, one per level from the
## ground up (0 where a level is free), or none for anything else.
func _stack(kind: String, id: int) -> PackedInt32Array:
	if kind != "scenery":
		return PackedInt32Array()
	var item: Dictionary = park().world.scenery_item(id)
	# A poster or neon sign (F26) is taken by itself, not the wall under it.
	if not item.has("edge") or item.has("face") or not (item.get("tile") is Vector2i):
		return PackedInt32Array()
	return park().world.edge_pieces(item["tile"], int(item["edge"]))


func confirm() -> void:
	if marks.is_empty():
		return
	var commands: Array[Dictionary] = _commands()
	var label: String = _label()
	# Ride and stall names keep their capitals; "Path" and "3 things" do not.
	var named: bool = marks.size() == 1 and str(marks[0]["kind"]) in ["ride", "stall"]
	var said: String = label if named else label.to_lower()
	var done: bool = host.run_many(commands, label)
	# A busy ride has closed and goes by itself, so its mark is done too.
	var waiting: Array[String] = []
	for i: int in range(marks.size() - 1, -1, -1):
		var ride: Ride = park().rides.ride(int(marks[i]["id"])) if str(marks[i]["kind"]) == "ride" else null
		if ride != null and ride.demolish_pending:
			waiting.append(ride.name)
			marks.remove_at(i)
	# What was demolished drops out; what was refused stays marked, with why.
	_prune()
	if done and marks.is_empty():
		if waiting.is_empty():
			say("Demolished %s." % said, true)
		elif waiting.size() == 1:
			say("%s is closed and goes when its riders have left." % waiting[0], true)
		else:
			say("%d rides are closed and go when their riders have left." % waiting.size(), true)


func cancel() -> bool:
	if marks.is_empty():
		return false
	marks.clear()
	_update()
	return true


func refresh() -> void:
	_prune()


## Drops marks whose object is gone.
func _prune() -> void:
	var p: Park = park()
	var kept: Array[Dictionary] = []
	for m: Dictionary in marks:
		var id: int = int(m["id"])
		match str(m["kind"]):
			"path":
				if p.world.paths.node(id) != null:
					kept.append(m)
			"ride":
				if p.rides.ride(id) != null:
					kept.append(m)
			"stall":
				if p.stalls.stall(id) != null:
					kept.append(m)
			"scenery":
				if not p.world.scenery_item(id).is_empty():
					kept.append(m)
			_:
				kept.append(m)
	marks = kept
	_update()


func info() -> Dictionary:
	var out: Dictionary = super.info()
	out["text"] = _text
	out["ok"] = not marks.is_empty() and _reason.is_empty()
	out["refund"] = _refund
	out["can_confirm"] = out["ok"]
	out["card"] = needs_card()
	out["label"] = _button_label()
	return out


func _find(kind: String, id: int) -> int:
	for i: int in marks.size():
		if marks[i]["kind"] == kind and int(marks[i]["id"]) == id:
			return i
	return -1


func _mark(kind: String, id: int, hit: Dictionary) -> void:
	var tiles: Array[Vector2i] = []
	var p: Park = park()
	match kind:
		"ride":
			var ride: Ride = p.rides.ride(id)
			if ride != null:
				tiles = ride.tiles.duplicate()
		"stall":
			var stall: Stall = p.stalls.stall(id)
			if stall != null:
				tiles = [stall.tile]
		"path":
			var node: PathNode = p.world.paths.node(id)
			if node != null:
				tiles = [node.tile]
	if tiles.is_empty() and hit.get("tile") is Vector2i:
		tiles = [hit["tile"]]
	marks.append({"kind": kind, "id": id, "tiles": tiles})


func _commands() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var nodes: Array = []
	var pieces: Array[Vector2i] = []
	for m: Dictionary in marks:
		var id: int = int(m["id"])
		match str(m["kind"]):
			"path":
				nodes.append(id)
			"scenery":
				# Pieces on walls first, then roofs, then wall pieces from the
				# top level down, so nothing is taken from under what it holds
				# up. A piece on a wall that is marked too goes with its wall
				# and is not asked for twice.
				var item: Dictionary = park().world.scenery_item(id)
				if item.has("face"):
					if not _wall_marked(item):
						pieces.append(Vector2i(World.EDGE_LEVELS + 1, id))
					continue
				var order: int = int(item.get("level", -1)) if item.has("edge") else World.EDGE_LEVELS
				pieces.append(Vector2i(order, id))
			"ride":
				out.append(RideArea.ride_demolish(id))
			"stall":
				out.append(RideArea.stall_demolish(id))
	pieces.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x > b.x or (a.x == b.x and a.y < b.y))
	var at: int = 0
	for piece: Vector2i in pieces:
		out.insert(at, WorldArea.scenery_remove(piece.y))
		at += 1
	if not nodes.is_empty():
		out.push_front(WorldArea.path_remove(nodes))
	return out


func _update() -> void:
	_refund = 0
	_reason = ""
	var p: Park = park()
	for c: Dictionary in _commands():
		var r: CommandResult = p.check(c)
		if r.ok:
			_refund += r.refund
		elif r.error == "holds_up" and _find("scenery", int(r.data.get("above", 0))) >= 0:
			# What it holds up is marked too and comes down first.
			_refund += WorldArea.scenery_refund(p, int(c.get("id", 0)))
		elif _reason.is_empty():
			if r.error == "not_closed" and c.has("ride") and not r.data.has("ride"):
				# Name the ride: "Close Twister first."
				r = CommandResult.failure(r.error, {"ride": c["ride"]})
			_reason = ToolText.reason(p, r)
	if marks.is_empty():
		_text = "Tap things to mark them. Drag over paths and scenery."
	elif not _reason.is_empty():
		_text = _reason
	else:
		_text = _card_text()
	if host != null and host.view != null:
		host.view.clear_ghost()
		var tiles: Array[Vector2i] = []
		for m: Dictionary in marks:
			var mt: Array[Vector2i] = m["tiles"]
			tiles.append_array(mt)
		if not tiles.is_empty():
			host.view.show_tiles(tiles, false)
	changed.emit()


func _label() -> String:
	if marks.size() == 1:
		return _name_of(marks[0])
	return ToolText.count(marks.size(), "thing", "things")


func _button_label() -> String:
	if marks.is_empty():
		return "Demolish"
	if park().finance.enabled:
		return "Demolish %d, refund %s" % [marks.size(), ToolText.money(_refund)]
	return "Demolish %d" % marks.size()


## The confirm card's line.
func _card_text() -> String:
	var p: Park = park()
	if marks.size() == 1 and str(marks[0]["kind"]) == "ride":
		var r: CommandResult = p.check(RideArea.ride_demolish(int(marks[0]["id"])))
		if r.ok and bool(r.data.get("waits", false)):
			var back: String = (" You get %s back." % ToolText.money(_refund)) if p.finance.enabled else ""
			return "%s closes now and goes when its riders have left.%s" % [_label(), back]
	var refund: String = (" Refund %s." % ToolText.money(_refund)) if p.finance.enabled else ""
	return "Demolish %s?%s%s" % [_label(), refund, _faces_go_text()]


## The wall it hangs on, for a piece on a wall (F26), or 0.
func _wall_of(item: Dictionary) -> int:
	if not item.has("face") or not (item.get("tile") is Vector2i):
		return 0
	return park().world.edge_piece(item["tile"], int(item["edge"]), int(item.get("level", 0)))


func _wall_marked(item: Dictionary) -> bool:
	var wall: int = _wall_of(item)
	return wall != 0 and _find("scenery", wall) >= 0


## " The Neon Star on it goes too." when marked walls carry pieces that are
## not marked themselves; "" when none do.
func _faces_go_text() -> String:
	var w: World = park().world
	var going: Array[int] = []
	for m: Dictionary in marks:
		if str(m["kind"]) != "scenery":
			continue
		var item: Dictionary = w.scenery_item(int(m["id"]))
		if not item.has("edge") or item.has("face") or not (item.get("tile") is Vector2i):
			continue
		for face_id: int in w.faces_on(item["tile"], int(item["edge"]), int(item.get("level", 0))):
			if _find("scenery", face_id) < 0 and not going.has(face_id):
				going.append(face_id)
	if going.is_empty():
		return ""
	if going.size() == 1:
		return " The %s on it goes too." % _scenery_name(going[0])
	return " The %d pieces on the walls go too." % going.size()


func _scenery_name(id: int) -> String:
	var def: SceneryDef = park().defs.scenery_item(str(park().world.scenery_item(id).get("def", "")))
	return def.name if def != null and not def.name.is_empty() else "piece"


func _name_of(m: Dictionary) -> String:
	var p: Park = park()
	var id: int = int(m["id"])
	match str(m["kind"]):
		"ride":
			var ride: Ride = p.rides.ride(id)
			return ride.name if ride != null and not ride.name.is_empty() else "Ride"
		"stall":
			var stall: Stall = p.stalls.stall(id)
			return stall.name if stall != null and not stall.name.is_empty() else "Stall"
		"path":
			return "Path"
		"scenery":
			# A piece on a wall says what it is: "Neon Star".
			if p.world.scenery_item(id).has("face"):
				return _scenery_name(id)
			return "Scenery"
		_:
			return "Scenery"
