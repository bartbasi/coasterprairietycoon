# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name PlaceTool
extends ParkTool
## Places a flat ride, a stall, a path item or a scenery item (UX 5.3, 5.7).
## The ghost starts in the middle of the free view on the nearest spot where it
## fits. Tap a tile to move it there, drag the ghost to slide it, Rotate turns
## it, Place builds it. Scenery can also be painted by dragging.

## How far from the view's middle to look for a free spot, in tiles.
const SEARCH_RADIUS: int = 12
## Rings of tiles around the ghost that still count as "on the ghost" for a drag.
const GRAB_MARGIN: int = 1
## How far from a path tile's middle a bench or bin stands, in metres. Matches
## the park view's path items.
const ITEM_OFFSET: float = 1.45

const RideViewScript = preload("res://src/render/ride_view.gd")
const SceneryViewScript = preload("res://src/render/scenery_view.gd")

## Emitted with the new ride id after a flat ride is placed.
signal ride_placed(ride_id: int)

## "ride", "stall", "item" or "scenery".
var kind: String = "ride"
var def_id: String = ""
var rot: int = 0
## Scenery only: a drag paints one item on every tile crossed (UX 5.3).
var paint: bool = false
## The kinds of things a player lays in rows or fields, by the model's piece:
## trees, plants, gardens, fences and walls, and the path items lamps,
## benches and bins. Showpieces (props, fountains, roofs, water things) are
## placed one by one.
const PAINT_PIECES: PackedStringArray = ["tree", "plant", "garden", "fence", "wall", "lamp", "bench", "bin"]

## True when the next step line started this tool ("Build one"): one is what was
## asked for, so the tool ends after it.
var from_step: bool = false
## How many things this tool has placed, and what the strip says in between
## when the ghost is hidden after one (until the next tap).
var _placed: int = 0
var _after_text: String = ""
var _tile: Vector2i = Vector2i(-1, -1)
## Path items: the path node and edge.
var _node: int = 0
var _edge: int = 0
var _rotated_by_hand: bool = false
var _result: CommandResult
var _text: String = ""
var _moving: bool = false
var _painted: Array[Vector2i] = []
## A stall dug in beside a tunnel path (DESIGN 5.9): the floor height, or -1
## for a stall on the ground.
var _z: int = -1
var _paint_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The painted stroke's commands, its price so far, the tiles that can't
## take the item, and the path side a painted path item goes on.
var _paint_cmds: Array[Dictionary] = []
var _paint_cost: int = 0
var _paint_bad: int = 0
var _paint_side: int = -1
## A roof rectangle being dragged: its first tile ((-1, -1) when none) and
## the tile under the finger. At most ROOF_MAX tiles a side.
const ROOF_MAX: int = 12
var _roof_from: Vector2i = Vector2i(-1, -1)
var _roof_to: Vector2i = Vector2i(-1, -1)
var _roof_why: String = ""


func tool_name() -> String:
	return "place_" + kind


func paints() -> bool:
	return (paint and can_paint()) or is_roof()


## True for a roof: a drag lays a rectangle of them (DESIGN 18.3), a tap
## moves the ghost as for any item.
func is_roof() -> bool:
	if kind != "scenery" or park() == null:
		return false
	var cd: SceneryDef = park().defs.scenery_item(def_id)
	return cd != null and str(cd.model_params.get("piece", "")) == "roof"


## True when the item may be painted by dragging (PAINT_PIECES).
func can_paint() -> bool:
	if kind != "scenery" and kind != "item":
		return false
	var cd: SceneryDef = park().defs.scenery_item(def_id) if park() != null else null
	return cd != null and PAINT_PIECES.has(str(cd.model_params.get("piece", "")))


func begin() -> void:
	_paint_rng.seed = 1
	_tile = _find_start()
	_recheck()


## Where the ghost stands: its middle tile.
func ghost_tile() -> Vector2i:
	return _tile


func wants_drag(at: Vector2) -> bool:
	if _tile.x < 0:
		return false
	var t: Vector2i = tile_at_height(at, float(_z)) if _z >= 0 else tile_at(at)
	var half: Vector2i = _size() / 2 + Vector2i(GRAB_MARGIN, GRAB_MARGIN)
	return absi(t.x - _tile.x) <= half.x and absi(t.y - _tile.y) <= half.y


func tap(at: Vector2) -> void:
	if paints() and not is_roof():
		_painted.clear()
		_paint_cmds.clear()
		_paint_cost = 0
		_paint_bad = 0
		_paint_side = -1
		_paint_at(at)
		_commit_paint()
		return
	_move_to(at)


func long_press(at: Vector2) -> void:
	# Copy what is there (UX 5.3): picks the scenery item under the finger.
	var hit: Dictionary = pick(at)
	if kind == "scenery" and str(hit.get("kind", "")) == "scenery" and hit.has("def"):
		def_id = str(hit["def"])
		_recheck()


func drag_start(at: Vector2) -> void:
	if is_roof():
		_roof_from = _roof_tile(at)
		_roof_to = _roof_from
		_plan_roofs()
		return
	if paints():
		_painted.clear()
		_paint_cmds.clear()
		_paint_cost = 0
		_paint_bad = 0
		_paint_side = -1
		drag_move(at)
		return
	_moving = true
	_move_to(at)


func drag_move(at: Vector2) -> void:
	if is_roof():
		var t: Vector2i = _roof_tile(at)
		if _roof_from.x >= 0 and t != _roof_to and park().world.in_map(t):
			_roof_to = t
			_plan_roofs()
		return
	if paints():
		_paint_at(at)
		return
	if _moving:
		_move_to(at)


func drag_end(_at: Vector2) -> void:
	if is_roof():
		_commit_roofs()
		return
	if paints():
		_commit_paint()
	_moving = false


func drag_cancel() -> void:
	_roof_from = Vector2i(-1, -1)
	_paint_cmds.clear()
	_painted.clear()
	_paint_cmds.clear()
	_moving = false
	_recheck()


func rotate() -> void:
	rot = (rot + 1) % 4
	_rotated_by_hand = true
	_recheck()


func confirm() -> void:
	if _tile.x < 0:
		return
	if _result == null or not _result.ok:
		say(_text)
		return
	var name: String = _def_name()
	var result: CommandResult = host.run(_command(), name)
	if not result.ok:
		return
	say("Placed %s." % name, true)
	if kind == "ride":
		ride_placed.emit(int(result.data.get("id", 0)))
		return
	_placed += 1
	if from_step and host != null:
		# One was asked for and one is built: the tool ends, and the next step
		# comes back on its own.
		host.close_tool()
		return
	# More may follow: the ghost stands where it was placed, which is now taken, so
	# it hides until the next tap, and the strip says so.
	_tile = Vector2i(-1, -1)
	_node = 0
	_edge = 0
	_z = -1
	_after_text = "Placed %s. Tap another spot, or Done." % name
	_recheck()


func cancel() -> bool:
	if _moving or not _painted.is_empty():
		drag_cancel()
		return true
	return false


func refresh() -> void:
	_recheck()


func info() -> Dictionary:
	var out: Dictionary = super.info()
	out["text"] = _text
	out["can_paint"] = can_paint()
	out["painting"] = paints() and not is_roof()
	if is_roof() and _roof_from.x >= 0:
		out["can_rotate"] = true
		out["can_confirm"] = false
		out["ok"] = _paint_bad == 0
		out["cost"] = _paint_cost
		out["label"] = "Lift to build"
		return out
	if paints() and not is_roof():
		# No Place button while painting: a drag or a tap builds.
		out["can_rotate"] = kind != "item"
		out["can_confirm"] = false
		out["ok"] = _paint_bad == 0
		out["cost"] = _paint_cost
		out["label"] = "Drag to paint"
		return out
	out["can_rotate"] = kind != "item"
	# After something was placed, Cancel says what it now is.
	if _placed > 0:
		out["cancel_label"] = "Done"
	if _result != null:
		out["ok"] = _result.ok
		out["cost"] = _result.cost
		out["can_confirm"] = _result.ok
	var price: String = ToolText.cost_line(park(), _result) if _result != null and _result.ok else ""
	# A dug in stall says so on the button, with the full price.
	var verb: String = "Dig in" if _z >= 0 and _result != null and _result.ok else "Place"
	out["label"] = "%s, %s" % [verb, price] if not price.is_empty() else verb
	return out


func _move_to(at: Vector2) -> void:
	# Through the Underground view a stall goes beside a tunnel path, at its
	# height (UX 5.7).
	if kind == "stall" and host != null and host.underground_on():
		var dug: Dictionary = _dig_spot(at)
		if not dug.is_empty():
			var changed_spot: bool = _tile != dug["tile"] or _z != int(dug["z"])
			_tile = dug["tile"]
			_z = int(dug["z"])
			if not _rotated_by_hand:
				rot = int(dug["dir"])
			if changed_spot:
				_recheck()
			return
	if _z >= 0:
		_z = -1
		_tile = Vector2i(-1, -1)
	var t: Vector2i = tile_at(at)
	if not park().world.in_map(t):
		return
	if kind == "item":
		_aim_item(at, t)
	if t == _tile and kind != "item":
		return
	_tile = t
	_recheck()


func _size() -> Vector2i:
	if kind == "scenery":
		var sd: SceneryDef = park().defs.scenery_item(def_id)
		var side: int = WorldArea.scenery_size(sd) if sd != null else 1
		return Vector2i(side, side)
	if kind != "ride":
		return Vector2i.ONE
	var def: RideDef = park().defs.ride(def_id)
	var size: Vector2i = def.footprint if def != null else Vector2i(3, 3)
	if rot % 2 == 1:
		size = Vector2i(size.y, size.x)
	return size


## The command for the ghost where it is now.
func _command() -> Dictionary:
	match kind:
		"ride":
			var corner: Vector2i = _corner()
			return RideArea.ride_place(def_id, corner.x, corner.y, rot)
		"stall":
			return RideArea.stall_place(def_id, _tile.x, _tile.y, rot, _z)
		"item":
			return WorldArea.item_place(_node, _edge, def_id)
		_:
			return WorldArea.scenery_place(def_id, _tile.x, _tile.y, rot)


func _recheck() -> void:
	_result = null
	if _tile.x < 0:
		_text = _after_text if not _after_text.is_empty() else "Tap where it should go."
		if host != null and host.view != null:
			host.view.clear_ghost()
		changed.emit()
		return
	_after_text = ""
	if kind == "stall" and not _rotated_by_hand and _z < 0:
		var facing_dir: int = _single_path_side(_tile)
		if facing_dir >= 0:
			rot = facing_dir
	if kind == "item" and _node == 0:
		_text = _after_text if not _after_text.is_empty() else "Tap a path to put it on."
		changed.emit()
		return
	var p: Park = park()
	_result = p.check(_command())
	_text = ToolText.cost_line(p, _result) if _result.ok else ToolText.reason(p, _result)
	if not ToolText.clears(_result).is_empty():
		_text = (_text + ". " if not _text.is_empty() else "") + ToolText.clears(_result)
	if not _result.ok and _z >= 0 and _result.error == "not_level":
		_text = "It can't be dug in level with the tunnel here."
	if _result.ok and bool(_result.data.get("underground", false)):
		_text = (_text + ". " if not _text.is_empty() else "") + dig_text()
	var hint: String = signpost_hint(p, def_id if kind == "scenery" else "", _tile)
	if _result.ok and not hint.is_empty():
		_text = (_text + ". " if not _text.is_empty() else "") + hint
	_show()
	changed.emit()


## A signpost (F24) helps only guests within Signposts.REACH tiles of it, so
## it belongs beside a path. The hint when no path is that near this tile,
## else "". Pure.
static func signpost_hint(p: Park, scenery_id: String, tile: Vector2i) -> String:
	if p == null or scenery_id.is_empty():
		return ""
	var def: SceneryDef = p.defs.scenery_item(scenery_id)
	if def == null or def.role != "signpost":
		return ""
	var r: int = Signposts.REACH
	for y: int in range(tile.y - r, tile.y + r + 1):
		for x: int in range(tile.x - r, tile.x + r + 1):
			var t: Vector2i = Vector2i(x, y)
			if p.world.in_map(t) and not p.world.paths.nodes_at(t).is_empty():
				return ""
	return "No path within %d tiles: guests won't see it. Put it beside a path." % r


## Why a dug in stall costs more: "Dug in beside the tunnel, 8 m below
## ground, $300 more." Empty for a stall on the ground.
func dig_text() -> String:
	if _z < 0 or _tile.x < 0:
		return ""
	var p: Park = park()
	var words: String = "Dug in beside the tunnel"
	var deep: int = Underground.depth(p.world, _tile, _z)
	if deep > 0:
		words += ", %d m below ground" % deep
	if p.finance.enabled:
		words += ", %s more" % ToolText.money(Underground.balance(p, "underground_stall_extra", Underground.STALL_EXTRA))
	return words + "."


## The spot beside a tunnel path under the finger, seen through the
## Underground view: {"tile", "z", "dir" toward the path}. For each level
## tunnel piece inside the cut, the finger's tile is found at that piece's
## deck; a tile beside the piece wins, the one drawn nearest the finger.
## Empty when the finger is not beside one.
func _dig_spot(at: Vector2) -> Dictionary:
	var p: Park = park()
	var w: World = p.world
	var cam: CameraRig = host.camera()
	var c: Vector3 = host.underground_center()
	if cam == null or not c.is_finite():
		return {}
	var cut: int = ceili(ToolHost.CUT_TILES)
	var ct: Vector2i = Vector2i(floori(c.x / World.TILE), floori(c.z / World.TILE))
	var rect: Rect2i = Rect2i(ct - Vector2i(cut, cut), Vector2i(cut * 2 + 1, cut * 2 + 1))
	var best: Dictionary = {}
	var best_d: float = INF
	for id: int in Underground.paths_below(w, rect):
		var n: PathNode = w.paths.node(id)
		if n == null or n.slope >= 0:
			continue
		var t: Vector2i = tile_at_height(at, float(n.z))
		for dir: int in 4:
			if t + World.DIRS[dir] != n.tile:
				continue
			var d: float = cam.to_screen(Vector3((t.x + 0.5) * World.TILE, n.z, (t.y + 0.5) * World.TILE)).distance_to(at)
			if d < best_d:
				best_d = d
				best = {"tile": t, "z": n.z, "dir": dir}
	return best


func _show() -> void:
	if host == null or host.view == null:
		return
	host.view.clear_ghost()
	var model: String = ""
	var params: Dictionary = {}
	match kind:
		"ride":
			var rd: RideDef = park().defs.ride(def_id)
			if rd != null:
				model = rd.model
				params = rd.model_params
		"stall":
			var sd: StallDef = park().defs.stall(def_id)
			if sd != null:
				model = sd.model
				params = sd.model_params
		_:
			var cd: SceneryDef = park().defs.scenery_item(def_id)
			if cd != null:
				model = cd.model
				params = cd.model_params
	var ok: bool = _result != null and _result.ok
	if not model.is_empty():
		# The view shows one ghost at a time: the model, else its footprint.
		host.view.show_ghost_model(model, params, ghost_transform(), ok)
		host.mark_trees(_result)
		return
	host.view.show_tiles(footprint(), ok)
	host.mark_trees(_result)


## Where the ghost model stands. It uses the same functions the park view uses
## for the built object, so the two can't drift apart (review M1 and M2).
func ghost_transform() -> Transform3D:
	var p: Park = park()
	match kind:
		"ride":
			var ride: Ride = Ride.new()
			ride.def = p.defs.ride(def_id)
			ride.rot = rot
			ride.tile = _corner()
			var c: Vector3 = RideViewScript.ride_center(ride)
			c.y = tile_center(_tile).y
			return Transform3D(Basis(Vector3.UP, SceneryViewScript.rot_yaw(rot)), c)
		"stall":
			var at: Vector3 = tile_center(_tile)
			if _z >= 0:
				at.y = float(_z)
			return Transform3D(Basis(Vector3.UP, RideViewScript.facing_yaw(rot)), at)
		"item":
			# Same spot and turn as PathView draws a bench: near the edge, facing in.
			var dv: Vector2 = Vector2(World.DIRS[posmod(_edge, 4)])
			var c: Vector3 = tile_center(_tile) + Vector3(dv.x, 0.0, dv.y) * ITEM_OFFSET
			var node: PathNode = p.world.paths.node(_node)
			if node != null:
				c.y = node.center().y
			return Transform3D(Basis(Vector3.UP, RideViewScript.facing_yaw(_edge + 2)), c)
		_:
			var half: float = World.TILE * _size().x * 0.5
			var x: float = _tile.x * World.TILE + half
			var z: float = _tile.y * World.TILE + half
			var y: float = p.world.ground_at(x, z) if p.world.width > 0 else 0.0
			return Transform3D(Basis(Vector3.UP, SceneryViewScript.rot_yaw(rot)), Vector3(x, y, z))


## The tiles the object would cover where the ghost is now.
func footprint() -> Array[Vector2i]:
	var size: Vector2i = _size()
	var corner: Vector2i = _corner()
	var tiles: Array[Vector2i] = []
	for y: int in size.y:
		for x: int in size.x:
			tiles.append(corner + Vector2i(x, y))
	return tiles


## Top left tile of the footprint. A ride is centered on the ghost tile; on an
## even side the extra tile goes right or down. Scenery starts at the ghost tile.
func _corner() -> Vector2i:
	if kind != "ride":
		return _tile
	var size: Vector2i = _size()
	@warning_ignore("integer_division")
	return _tile - Vector2i((size.x - 1) / 2, (size.y - 1) / 2)


## Path items: the path under the finger and its edge nearest the touch.
func _aim_item(at: Vector2, t: Vector2i) -> void:
	var hit: Dictionary = pick(at)
	var nodes: Array[PathNode] = park().world.paths.nodes_at(t)
	if str(hit.get("kind", "")) == "path" and park().world.paths.node(int(hit.get("id", 0))) != null:
		_node = int(hit["id"])
	elif not nodes.is_empty():
		_node = nodes[0].id
	else:
		_node = 0
		return
	var ground: Vector3 = hit.get("ground", tile_center(t))
	var off: Vector2 = Vector2(ground.x - (t.x * World.TILE + World.TILE * 0.5), ground.z - (t.y * World.TILE + World.TILE * 0.5))
	if absf(off.x) >= absf(off.y):
		_edge = 1 if off.x >= 0.0 else 3
	else:
		_edge = 2 if off.y >= 0.0 else 0


## The direction of the one neighboring path, or -1 when there are none or several.
func _single_path_side(t: Vector2i) -> int:
	var w: World = park().world
	var found: int = -1
	for dir: int in 4:
		if not w.paths.nodes_at(t + World.DIRS[dir]).is_empty():
			if found >= 0:
				return -1
			found = dir
	return found


## The free spot nearest the middle of the view, searched in rings.
func _find_start() -> Vector2i:
	var p: Park = park()
	var center: Vector2i = center_tile()
	if not p.world.in_map(center):
		return Vector2i(-1, -1)
	if kind == "item":
		return _find_path_near(center)
	var start_rot: int = rot
	var size: Vector2i = _size()
	# A long ride may fit only when turned a quarter.
	var turns: Array[int] = [start_rot]
	if kind == "ride" and size.x != size.y:
		turns.append((start_rot + 1) % 4)
	for r: int in SEARCH_RADIUS + 1:
		for y: int in range(center.y - r, center.y + r + 1):
			for x: int in range(center.x - r, center.x + r + 1):
				if maxi(absi(x - center.x), absi(y - center.y)) != r:
					continue
				var t: Vector2i = Vector2i(x, y)
				if not p.world.in_map(t):
					continue
				_tile = t
				for turn: int in turns:
					rot = turn
					if kind == "stall" and not _rotated_by_hand:
						var facing_dir: int = _single_path_side(t)
						if facing_dir >= 0:
							rot = facing_dir
					if _fits(p.check(_command())):
						return t
	rot = start_rot
	return center


## A spot fits when the check passes, or fails only for money: the ghost then
## stands where it can go and the strip says what it costs.
static func _fits(result: CommandResult) -> bool:
	return result.ok or result.error == "no_cash"


func _find_path_near(center: Vector2i) -> Vector2i:
	var w: World = park().world
	for r: int in SEARCH_RADIUS + 1:
		for y: int in range(center.y - r, center.y + r + 1):
			for x: int in range(center.x - r, center.x + r + 1):
				if maxi(absi(x - center.x), absi(y - center.y)) != r:
					continue
				var nodes: Array[PathNode] = w.paths.nodes_at(Vector2i(x, y))
				if not nodes.is_empty():
					_node = nodes[0].id
					_edge = 0
					return Vector2i(x, y)
	return center


## Adds the tile under the finger to the stroke, with its command, and says
## the price so far: "Oak, 6 items, $240."
func _paint_at(at: Vector2) -> void:
	var t: Vector2i = tile_at(at)
	if not park().world.in_map(t) or _painted.has(t):
		return
	var travel: int = -1
	if not _painted.is_empty():
		var step: Vector2i = t - _painted[_painted.size() - 1]
		travel = (1 if step.x > 0 else 3) if absi(step.x) >= absi(step.y) else (2 if step.y > 0 else 0)
	var command: Dictionary = _paint_command(at, t, travel)
	_painted.append(t)
	var shown: Array[Vector2i] = []
	if not command.is_empty():
		var r: CommandResult = park().check(command)
		if r.ok:
			_paint_cmds.append(command)
			_paint_cost += r.cost
		else:
			_paint_bad += 1
	else:
		_paint_bad += 1
	for c: Dictionary in _paint_cmds:
		shown.append(Vector2i(int(c.get("x", -1)), int(c.get("y", -1))) if c.has("x") else _node_tile(int(c.get("node", 0))))
	if host != null and host.view != null:
		host.view.show_tiles(shown, true)
	var words: String = "%s, %s" % [_def_name(), ToolText.count(_paint_cmds.size(), "item", "items")]
	if park().finance.enabled and _paint_cost > 0:
		words += ", %s" % ToolText.money(_paint_cost)
	words += "."
	if _paint_bad > 0:
		words += " %s can't take one." % ToolText.count(_paint_bad, "tile", "tiles") if kind != "item" else " Only path tiles take one."
	_text = words
	changed.emit()


## The command for one painted tile, or {} when it can't take the item.
## Trees and plants get a turn picked here and written into the command, so
## a replay matches. Fences and walls run along the stroke. A path item goes
## on the side of the path the finger started on, if that side is open.
func _paint_command(at: Vector2, t: Vector2i, travel: int) -> Dictionary:
	var cd: SceneryDef = park().defs.scenery_item(def_id)
	if kind == "item":
		var nodes: Array[PathNode] = park().world.paths.nodes_at(t)
		if nodes.is_empty():
			return {}
		var n: PathNode = nodes[0]
		if _paint_side < 0:
			_aim_item(at, t)
			_paint_side = _edge
		# The side the finger aimed at, else the one across, else the ones
		# beside them; the side found is kept, so a row stays on one side.
		# The end of a path (the side across leads on) comes last: a row
		# runs along the path's sides.
		for pass_end: bool in [false, true]:
			for edge: int in [_paint_side, (_paint_side + 2) % 4, (_paint_side + 1) % 4, (_paint_side + 3) % 4]:
				if n.links[edge] != 0 or n.items[edge] != "":
					continue
				if not pass_end and n.links[(edge + 2) % 4] != 0:
					continue
				_paint_side = edge
				return WorldArea.item_place(n.id, edge, def_id)
		return {}
	var size: String = str(cd.model_params.get("size", "F")) if cd != null else "F"
	var r: int = _paint_rng.randi_range(0, 3)
	if size == "E":
		# Along the stroke: a stroke going east or west takes the north or
		# south edge, the one the Rotate button points at.
		r = rot
		if travel >= 0 and (travel % 2 == r % 2):
			r = (r + 1) % 4
	return WorldArea.scenery_place(def_id, t.x, t.y, r)


func _node_tile(id: int) -> Vector2i:
	var n: PathNode = park().world.paths.node(id)
	return n.tile if n != null else Vector2i(-1, -1)


func _commit_paint() -> void:
	var list: Array[Dictionary] = _paint_cmds.duplicate()
	_painted.clear()
	_paint_cmds.clear()
	if list.is_empty():
		if _paint_bad > 0:
			say("Nothing painted: %s" % _text)
		_recheck()
		return
	var name: String = "%s, %s" % [_def_name(), ToolText.count(list.size(), "item", "items")]
	# One stroke is one undo. Painting may stop half way (money, a blocked
	# tile): keep what was placed.
	host.run_many(list, name, 0, true)
	_recheck()


## The tile a roof drag means: the finger points at the roof's height, the
## top of the walls, not the ground behind it. The highest wall level whose
## height under the finger lands on a tile walls carry at that level; the
## ground tile when there is none.
func _roof_tile(at: Vector2) -> Vector2i:
	var p: Park = park()
	var t0: Vector2i = tile_at(at)
	if not p.world.in_map(t0) or not p.world.has_edge_pieces():
		return t0
	for level: int in range(World.EDGE_LEVELS, 0, -1):
		var t: Vector2i = tile_at_height(at, p.world.tile_top(t0) + World.EDGE_LEVEL_M * level)
		if p.world.in_map(t) and WorldArea.roof_walls(p, t) == level:
			return t
	return t0


## A rectangle of roofs from the tile where the drag began to the one under
## the finger, each on the walls there or on posts (DESIGN 18.1b, 18.3).
func _plan_roofs() -> void:
	_paint_cmds.clear()
	_paint_cost = 0
	_paint_bad = 0
	var why: String = ""
	var p: Park = park()
	var lo: Vector2i = Vector2i(mini(_roof_from.x, _roof_to.x), mini(_roof_from.y, _roof_to.y))
	var hi: Vector2i = Vector2i(maxi(_roof_from.x, _roof_to.x), mini(maxi(_roof_from.y, _roof_to.y), lo.y + ROOF_MAX - 1))
	hi.x = mini(hi.x, lo.x + ROOF_MAX - 1)
	var ghosts: Array = []
	for y: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			var command: Dictionary = WorldArea.scenery_place(def_id, x, y, rot)
			var r: CommandResult = p.check(command)
			var t: Vector2i = Vector2i(x, y)
			if r.ok:
				_paint_cmds.append(command)
				_paint_cost += r.cost
				# The eave stands 3 m above the model's origin: on the walls'
				# top, or on posts at path height.
				var eave: float = float(r.data.get("from", p.world.tile_top(t) + World.EDGE_LEVEL_M))
				ghosts.append({"def": def_id, "tile": t, "y": eave - World.EDGE_LEVEL_M, "rot": rot,
					"posts": bool(r.data.get("posts", true)), "ok": true})
			else:
				_paint_bad += 1
				ghosts.append({"def": def_id, "tile": t, "y": p.world.tile_top(t), "rot": rot, "ok": false})
				if why.is_empty():
					why = ToolText.reason(p, r)
	if host != null and host.view != null:
		host.view.clear_ghost()
		host.view.show_ghost_roofs(ghosts, _paint_bad == 0)
	var words: String = "%s, %s" % [_def_name(), ToolText.count(_paint_cmds.size(), "roof", "roofs")]
	if p.finance.enabled and _paint_cost > 0:
		words += ", %s" % ToolText.money(_paint_cost)
	words += "."
	if _paint_bad > 0:
		words += " %s skipped: %s" % [ToolText.count(_paint_bad, "tile", "tiles"), why]
	_roof_why = why
	_text = words
	changed.emit()


func _commit_roofs() -> void:
	if _roof_from.x < 0:
		return
	_plan_roofs()
	_roof_from = Vector2i(-1, -1)
	var list: Array[Dictionary] = _paint_cmds.duplicate()
	var bad: int = _paint_bad
	_paint_cmds.clear()
	if list.is_empty():
		say("Nothing built: %s" % _roof_why)
		_recheck()
		return
	# One drag is one undo; a refused tile is skipped.
	host.run_many(list, "%s, %s" % [_def_name(), ToolText.count(list.size(), "roof", "roofs")], 0, true)
	if bad > 0:
		say("Built %s. %s skipped: %s" % [ToolText.count(list.size(), "roof", "roofs"), ToolText.count(bad, "tile", "tiles"), _roof_why])
	_recheck()


func _def_name() -> String:
	var p: Park = park()
	match kind:
		"ride":
			var rd: RideDef = p.defs.ride(def_id)
			return rd.name if rd != null else def_id
		"stall":
			var sd: StallDef = p.defs.stall(def_id)
			return sd.name if sd != null else def_id
		_:
			var cd: SceneryDef = p.defs.scenery_item(def_id)
			return cd.name if cd != null else def_id
