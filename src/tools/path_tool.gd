# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name PathTool
extends ParkTool
## Paths and queues by dragging (UX 5.2). One finger paints a line of tiles,
## release builds it as one command and one undo entry. A tap builds one tile.
##
## Queues are forgiving. A stroke that starts or ends near a ride's entrance is
## made to start right in front of it, tiles on the ride itself are left out,
## and an end that nearly reaches a path is carried on to it (RideLink). When
## the tool is opened for a ride it first offers the whole connection, queue
## and exit path, ready to build with one tap.
##
## Underground (DESIGN 5.9, UX 5.2): in a park that allows it, Keep level
## into a hillside makes a tunnel and Ramp down leads below. The strip says
## how deep and what the tunnel adds before anything is built. The view cuts
## the ground away while the stroke's end is below it, and a stroke that
## starts on a path below the ground follows the finger at its deck height.

## Emitted when a ride asked for, or found by a stroke, is fully connected.
signal connected(ride_id: int)

enum Height { FOLLOW_GROUND, KEEP_LEVEL, RAMP_UP, RAMP_DOWN }

## Longest stroke. Far above what a finger draws in one go.
const MAX_STROKE: int = 256
## Why the last stroke stops short of its end, in words, or "".
var _stop_note: String = ""
## True while the last stroke was planned from a ride's door.
var _door_planned: bool = false
## The old pieces the planned stroke takes the place of: {"id", "tile", "style",
## "items"}. They are taken away and the new pieces put in as one step.
var _replaced: Array[Dictionary] = []
const SLOPE_RISE: int = 2
const MAX_Z: int = 64
## The most a planned piece may stand above the lowest corner of its tile, on
## posts. Higher than that the stroke stops and says so.
const MAX_FLOAT: int = 8
## What taking an old piece away is worth to the plan, so pieces that join
## already are kept.
const REPLACE_COST: int = 6
## How far a queue stroke may miss the entrance or the path, in tiles.
const REACH: int = 2
## How far along its line a ramp is looked for under the finger, in tiles.
const RAMP_REACH: int = 24

var queue: bool = false
var style: String = "paved"
var height_mode: Height = Height.FOLLOW_GROUND
## Start height offset from the stepper, in meters.
var start_offset: int = 0
## The ride this tool was opened to connect, or 0.
var ride_id: int = 0

## The tiles the finger crossed, in order.
var _stroke: Array[Vector2i] = []
## The stroke as it will be built: the same tiles, or a queue made whole.
var _line: Array[Vector2i] = []
## The whole ride's plan (ToolHost.plan_connect) for ride_id while it is on offer, else empty.
var _plan: Dictionary = {}
var _offer_text: String = ""
## The ride the last queue stroke was about, or 0.
var _stroke_ride: int = 0
## [x, y, z, slope] per tile to build, after heights.
var _pieces: Array = []
## Pieces that pass on their own, and the tiles that do not.
var _good: Array = []
var _bad: Array[Vector2i] = []
var _result: CommandResult
## True after release when only part of the stroke can be built: the player
## confirms "Build 12 of 14 tiles" or cancels.
var _waiting: bool = false
var _text: String = ""
## The path piece below the ground the stroke started on, or 0.
var _start_node: int = 0


func tool_name() -> String:
	return "queue" if queue else "path"


func paints() -> bool:
	return true


func begin() -> void:
	_clear()
	_text = _drag_words()
	if host != null and not host.connect_plan_ready.is_connected(_on_plan_ready):
		host.connect_plan_ready.connect(_on_plan_ready)
	_offer()
	changed.emit()


func end() -> void:
	if host != null and host.connect_plan_ready.is_connected(_on_plan_ready):
		host.connect_plan_ready.disconnect(_on_plan_ready)
	super.end()


## The plan was still looking (ToolHost.plan_connect): it is asked again now,
## and Connect is offered once it has a price. The ride waited for may be one
## a stroke was about (_offer_for, _offer_instead): Connect turns to it.
func _on_plan_ready(id: int) -> void:
	if id != _plan_wait:
		return
	_plan_wait = 0
	if not _stroke.is_empty():
		_said_later = []
		return
	var keep: int = ride_id
	ride_id = id
	_offer()
	var later: Array = _said_later
	_said_later = []
	if _plan.is_empty() and _plan_wait != id:
		ride_id = keep
		if _text == LOOKING_WORDS:
			_text = _drag_words()
		if not later.is_empty() and not _looking_said:
			say(str(later[1]))
	elif not _plan.is_empty() and not later.is_empty():
		_offer_text = str(later[0])
		say(_offer_text)
	_looking_said = false
	changed.emit()


## The ride whose plan is still looking (0: none), when the wait began (-1:
## from the next frame), and whether the strip says it looks.
var _plan_wait: int = 0
var _wait_since: int = -1
var _looking_said: bool = false


## A look of LOOK_QUIET_MS or less says nothing: the strip keeps its words.
## Past that it says it looks, until the plan comes.
func frame(now_ms: int) -> void:
	if _plan_wait == 0 or _looking_said:
		return
	if _wait_since < 0:
		_wait_since = now_ms
	elif now_ms - _wait_since >= ToolHost.LOOK_QUIET_MS and _stroke.is_empty() and _plan.is_empty():
		_looking_said = true
		_text = LOOKING_WORDS
		if not _said_later.is_empty():
			say(str(_said_later[1]))
		changed.emit()


const LOOKING_WORDS: String = "Looking for a way to the paths. Connect comes when it is found."


func _drag_words() -> String:
	return "Drag to lay a %s. Two fingers move the view." % ("queue" if queue else "path")


## Shows the ready made connection for ride_id, if something is missing.
func _offer() -> void:
	_plan = {}
	_offer_text = ""
	var p: Park = park()
	var ride: Ride = p.rides.ride(ride_id) if ride_id != 0 and p != null else null
	if ride == null or RideLink.problem(p, ride).is_empty():
		return
	var made: Dictionary = _whole_plan()
	if bool(made.get("looking", false)):
		# No price yet: the words stay as they are (frame() says it looks if
		# it takes long), and Connect comes with the plan (_on_plan_ready).
		if _plan_wait != ride_id:
			_plan_wait = ride_id
			_wait_since = -1
			_looking_said = false
		return
	if not bool(made["ok"]) or (made["commands"] as Array).is_empty():
		_text = str(made["text"]) if not str(made["text"]).is_empty() else _text
		return
	_plan = made
	_text = "Tap Connect to join %s to the path, or drag your own queue from the entrance." % ride.name
	if ride.entrance.x < 0 or ride.exit.x < 0:
		_text = "Tap Connect to place the entrance and exit of %s and join them to the path." % ride.name
	elif (made["queue"] as Array).is_empty():
		_text = "The queue is joined. Tap Connect to add a path from the exit."
	_offer_text = _text
	_show_plan()


## The one plan for the whole ride (ToolHost.plan_connect), the one Connect
## builds, with the first station's queue and exit tiles added for the ghost.
func _whole_plan() -> Dictionary:
	var p: Park = park()
	var made: Dictionary = host.plan_connect(ride_id) if host != null else RideLink.plan_ride(p, ride_id)
	if bool(made.get("looking", false)):
		return made
	return with_parts(made)


## The ghost's parts, from the whole ride's plan as kept (no plan of its own, so no
## second search): "queue" the queue pieces it lays, "queue_path" the path a far way
## goes on with from the piece the queue ends on (RideLink cuts a long queue
## there), "exit" every other path piece, each the pieces of all its ways in a row
## (for a tap on the plan). "ghost" holds each way on its own, [tiles, is queue],
## to draw. Ways already laid are not drawn. Pure.
static func with_parts(made: Dictionary) -> Dictionary:
	var queue: Array = []
	var queue_path: Array = []
	var exit: Array = []
	var ends: Dictionary[Vector3i, bool] = {}
	var paths: Array = []
	var ghost: Array = []
	for c: Dictionary in made.get("commands", []):
		if str(c.get("type", "")) != "path_place":
			continue
		var tiles: Array = c.get("tiles", [])
		if tiles.is_empty():
			continue
		var is_queue: bool = int(c.get("kind", PathNode.KIND_PATH)) == PathNode.KIND_QUEUE
		ghost.append([tiles, is_queue])
		if is_queue:
			queue.append_array(tiles)
			var end: Array = tiles.back()
			ends[Vector3i(int(end[0]), int(end[1]), int(end[2]))] = true
		else:
			paths.append(tiles)
	for tiles: Array in paths:
		var first: Array = tiles.front()
		if ends.has(Vector3i(int(first[0]), int(first[1]), int(first[2]))):
			queue_path.append_array(tiles)
		else:
			exit.append_array(tiles)
	made["queue"] = queue
	made["queue_path"] = queue_path
	made["exit"] = exit
	made["ghost"] = ghost
	return made


func _show_plan() -> void:
	if host == null or host.view == null:
		return
	host.view.clear_ghost()
	# Each way on its own: a queue as queue; the path a far queue goes on with, and
	# the exit path, as path.
	for part: Array in _plan.get("ghost", []):
		if not (part[0] as Array).is_empty():
			host.view.show_ghost_path(part[0], bool(part[1]), true)
	host.mark_tree_ids(_plan.get("clear", []))


func made_part(key: String) -> Array:
	return _plan.get(key, [])


## True while a ready made connection waits for a tap on Connect.
## True while a stroke that only partly fits waits for Build or Cancel.
func waiting() -> bool:
	return _waiting


func offering() -> bool:
	return not _plan.is_empty() and _stroke.is_empty()


func set_queue(on: bool) -> void:
	queue = on
	_recheck()


func set_style(new_style: String) -> void:
	style = new_style
	_recheck()


func set_height_mode(mode: Height) -> void:
	height_mode = mode
	_recheck()


func step_start_height(by: int) -> void:
	start_offset = clampi(start_offset + by, -MAX_Z, MAX_Z)
	_recheck()


func tap(at: Vector2) -> void:
	if _waiting:
		_clear()
	_start_node = 0
	var t: Vector2i = tile_at(at)
	if not park().world.in_map(t):
		return
	if queue and ride_id != 0 and offering() and _on_plan(t):
		confirm()
		return
	_stroke = [t]
	_recheck()
	_commit(false)


## A tap on the offered queue itself means yes.
func _on_plan(t: Vector2i) -> bool:
	for key: String in ["queue", "queue_path", "exit"]:
		for piece: Array in made_part(key):
			if Vector2i(int(piece[0]), int(piece[1])) == t:
				return true
	return false


## Picks up the style and kind of the path under the finger (UX 5.2).
func long_press(at: Vector2) -> void:
	var hit: Dictionary = pick(at)
	if str(hit.get("kind", "")) != "path":
		return
	var node: PathNode = park().world.paths.node(int(hit.get("id", 0)))
	if node == null:
		return
	style = node.style
	queue = node.kind == PathNode.KIND_QUEUE
	say("Picked %s %s." % [style, "queue" if queue else "path"], true)
	changed.emit()


func drag_start(at: Vector2) -> void:
	_clear()
	_start_node = 0
	var t: Vector2i = tile_at(at)
	# Through the Underground view a stroke may start on a tunnel's end.
	if host != null and host.underground_on():
		var hit: Dictionary = pick(at)
		var node: PathNode = park().world.paths.node(int(hit.get("id", 0))) if str(hit.get("kind", "")) == "path" else null
		if node != null and Underground.path_state(park().world, node) != Underground.SURFACE:
			_start_node = node.id
			t = node.tile
	if park().world.in_map(t):
		_stroke = [t]
	_recheck()


func drag_move(at: Vector2) -> void:
	var t: Vector2i = _finger_tile(at)
	if not park().world.in_map(t):
		return
	if _stroke.is_empty():
		_stroke = [t]
		_recheck()
		return
	if height_mode == Height.RAMP_UP or height_mode == Height.RAMP_DOWN:
		t = _on_ramp_line(t)
		if t == _stroke[0] and _stroke.size() == 1:
			return
	var last: Vector2i = _stroke[_stroke.size() - 1]
	if t == last:
		return
	# Dragging back over the stroke takes tiles off its end.
	var back: int = _stroke.rfind(t)
	if back >= 0:
		_stroke.resize(back + 1)
		_recheck()
		return
	# Walk four-connected from the last tile to this one, so a fast or
	# diagonal move fills the corner tiles. The stroke stays one line, each
	# tile beside the one before: a corner already in the stroke is passed by
	# the other corner, and when both are in it the stroke goes back to it.
	var cur: Vector2i = last
	while cur != t and _stroke.size() < MAX_STROKE:
		var diff: Vector2i = t - cur
		var step_x: Vector2i = Vector2i(signi(diff.x), 0)
		var step_y: Vector2i = Vector2i(0, signi(diff.y))
		var next: Vector2i = cur + (step_x if absi(diff.x) >= absi(diff.y) else step_y)
		var other: Vector2i = cur + (step_y if absi(diff.x) >= absi(diff.y) else step_x)
		if _stroke.has(next) and other != cur and not _stroke.has(other):
			next = other
		var seen: int = _stroke.find(next)
		if seen >= 0:
			_stroke.resize(seen + 1)
		else:
			_stroke.append(next)
		cur = next
	_recheck()


## The tile of a ramp under the finger: of the tiles along the ramp's line
## (or the four lines out of its first tile, before the first step), the one
## whose deck, drawn on the screen, is nearest the finger. A ramp's deck
## falls or climbs as fast as the view drops, so a single height would slide.
func _ramp_tile(at: Vector2) -> Vector2i:
	var cam: CameraRig = host.camera()
	var w: World = park().world
	var from: Vector2i = _stroke[0]
	var axes: Array[Vector2i] = []
	if _stroke.size() >= 2:
		axes.append(_stroke[1] - from)
	else:
		axes.assign(World.DIRS)
	var best: Vector2i = _stroke[_stroke.size() - 1]
	var best_d: float = INF
	for axis: Vector2i in axes:
		var line: Array[Vector2i] = [from]
		for k: int in RAMP_REACH:
			var next: Vector2i = from + axis * (k + 1)
			if not w.in_map(next):
				break
			line.append(next)
		if line.size() < 2:
			continue
		var decks: Dictionary[Vector2i, float] = {}
		for piece: Array in _heights(line):
			decks[Vector2i(int(piece[0]), int(piece[1]))] = int(piece[2]) + (1.0 if int(piece[3]) >= 0 else 0.0)
		for t: Vector2i in line:
			var y: float = decks[t] if decks.has(t) else float(_start_height([t] as Array[Vector2i]))
			var d: float = cam.to_screen(Vector3((t.x + 0.5) * World.TILE, y, (t.y + 0.5) * World.TILE)).distance_to(at)
			if d < best_d:
				best_d = d
				best = t
	return best


## A ramp runs straight (UX 5.2): the stroke keeps to the line of its first
## step, and the finger's tile is moved onto that line. Before the first step
## a move to a corner tile waits, so the line is not picked by chance.
func _on_ramp_line(t: Vector2i) -> Vector2i:
	var from: Vector2i = _stroke[0]
	var axis: Vector2i = Vector2i.ZERO
	if _stroke.size() >= 2:
		axis = _stroke[1] - from
	else:
		var d: Vector2i = t - from
		if absi(d.x) == absi(d.y):
			return from
		axis = Vector2i(signi(d.x), 0) if absi(d.x) > absi(d.y) else Vector2i(0, signi(d.y))
	var along: int = maxi(0, (t - from).x * axis.x + (t - from).y * axis.y)
	return from + axis * along


## The tile under the finger during a drag. Following the ground, it is the
## ground under the finger. Keeping level or ramping, it is the tile whose
## deck is under the finger, so the stroke stays under the finger on a
## bridge, on a ramp or down in a tunnel seen through the Underground view.
## A ramp's deck changes from tile to tile, so the tile is found again at the
## deck of the tile found, a few times.
func _finger_tile(at: Vector2) -> Vector2i:
	if height_mode == Height.FOLLOW_GROUND or host == null or host.camera() == null or _stroke.is_empty():
		return tile_at(at)
	if (height_mode == Height.RAMP_UP or height_mode == Height.RAMP_DOWN) and host.camera().camera() != null:
		return _ramp_tile(at)
	# Deck heights so far, by tile, at the middle of each piece.
	var decks: Dictionary[Vector2i, float] = {}
	var start: PathNode = park().world.paths.node(_start_node) if _start_node != 0 else null
	var nodes: Array[PathNode] = park().world.paths.nodes_at(_stroke[0])
	if (start == null or start.tile != _stroke[0]) and nodes.size() == 1:
		start = nodes[0]
	if start != null and start.tile == _stroke[0]:
		decks[_stroke[0]] = start.z + (1.0 if start.slope >= 0 else 0.0)
	for piece: Array in _pieces:
		decks[Vector2i(int(piece[0]), int(piece[1]))] = int(piece[2]) + (1.0 if int(piece[3]) >= 0 else 0.0)
	var last: Vector2i = _stroke[_stroke.size() - 1]
	if not decks.has(last):
		return tile_at(at)
	var rise: float = 0.0
	if height_mode == Height.RAMP_UP:
		rise = SLOPE_RISE
	elif height_mode == Height.RAMP_DOWN:
		rise = -SLOPE_RISE
	var t: Vector2i = tile_at_height(at, decks[last])
	for i: int in 3:
		var y: float = decks[t] if decks.has(t) else decks[last] + rise * RideLink.steps(last, t)
		var next: Vector2i = tile_at_height(at, maxf(0.0, y))
		if next == t:
			break
		t = next
	return t


func drag_end(_at: Vector2) -> void:
	_commit(true)


func drag_cancel() -> void:
	_clear()


func confirm() -> void:
	if _waiting:
		_build(_good)
	elif offering():
		_build_plan()


func _build_plan() -> void:
	var ride: Ride = park().rides.ride(ride_id)
	var shown: Dictionary = _plan
	_plan = {}
	if ride == null:
		_clear()
		return
	# Exactly the plan shown, all or nothing; a park that changed since says
	# the new price and builds nothing.
	var why: String = host.connect_ride(ride_id, shown)
	if why.is_empty():
		_after_build(ride_id)
	else:
		say(why)
		_offer()
	_clear()


## Says whether guests can get in now, and offers what is still missing.
func _after_build(id: int) -> void:
	var p: Park = park()
	var ride: Ride = p.rides.ride(id) if id != 0 else null
	if ride == null:
		return
	match RideLink.problem(p, ride):
		"":
			say("%s is connected. Guests can walk in and out." % ride.name, true)
			connected.emit(id)
		"entrance_not_connected":
			_say_offer(id, "The queue doesn't reach a path yet. Drag on from its end to a path, or tap Connect.", "The queue doesn't reach both the entrance and a path yet. Drag on from its end to a path.")
		"exit_not_connected":
			say("The queue is joined. The exit still needs a path.", true)
		"path_cut_off":
			var join: PathNode = p.world.paths.node(int(p.rides.find_links(p, ride)["join"]))
			var at_door: bool = join != null and join.tile == ride.entrance + World.DIRS[ride.entrance_dir]
			var words: String = "The path at the entrance leads nowhere and can't become queue, because it goes on to the side." if at_door else "Joined, but that path doesn't lead to the park gate."
			_say_offer(id, words + " Tap Connect for a way that works.", words + " Carry the path on to the gate.")


func cancel() -> bool:
	if _stroke.is_empty():
		return false
	_clear()
	return true


func refresh() -> void:
	if _stroke.is_empty() and ride_id != 0:
		_offer()
	_recheck()


## The pieces the stroke would build: [x, y, z, slope] each.
func pieces() -> Array:
	return _pieces


func info() -> Dictionary:
	var out: Dictionary = super.info()
	out["text"] = _text
	if offering():
		out["ok"] = true
		out["cost"] = int(_plan["cost"])
		out["can_confirm"] = true
		out["label"] = "Connect, %s" % ToolText.money(int(_plan["cost"])) if park().finance.enabled else "Connect"
		return out
	if _pieces.is_empty():
		return out
	var all_ok: bool = _result != null and _result.ok
	out["ok"] = all_ok
	out["cost"] = _result.cost if _result != null else 0
	out["can_confirm"] = _waiting and not _good.is_empty()
	if _waiting:
		out["label"] = "Build %d of %d tiles" % [_good.size(), _pieces.size()]
	else:
		out["label"] = ToolText.count(_new_count(_pieces), "tile", "tiles")
	var last: Array = _pieces[_pieces.size() - 1]
	out["height"] = int(last[2])
	return out


## Pieces that are not there yet. A queue stroke also names those it joins.
func _new_count(list: Array) -> int:
	if not queue:
		return list.size()
	var count: int = 0
	for piece: Array in list:
		var there: bool = false
		for n: PathNode in park().world.paths.nodes_at(Vector2i(int(piece[0]), int(piece[1]))):
			there = there or (n.z == int(piece[2]) and n.slope == int(piece[3]) and (n.kind == PathNode.KIND_QUEUE or _is_join(piece)))
		count += 0 if there else 1
	return count


## The last piece of a queue stroke when it is the path the queue joins.
func _is_join(piece: Array) -> bool:
	return not _pieces.is_empty() and piece == _pieces[_pieces.size() - 1]


func _clear() -> void:
	_replaced.clear()
	_stroke.clear()
	_line.clear()
	_pieces.clear()
	_good.clear()
	_bad.clear()
	_result = null
	_waiting = false
	if host != null and host.view != null:
		host.view.clear_ghost()
	if not _plan.is_empty():
		_text = _offer_text
		_show_plan()
	changed.emit()


## Turns the stroke into pieces with heights and checks them.
func _recheck() -> void:
	_stroke_ride = 0
	_line = _stroke
	if queue and not _stroke.is_empty() and height_mode == Height.FOLLOW_GROUND and start_offset == 0:
		_stroke_ride = RideLink.ride_for_stroke(park(), _stroke, ride_id, REACH)
		# A single tap builds just that tile unless it finishes a line.
		if _stroke.size() > 1:
			_line = RideLink.snap_queue(park(), _stroke, _stroke_ride, REACH)
	elif not queue and _stroke.size() > 1:
		_line = _off_gates(_stroke)
	_pieces = _heights(_line)
	_good.clear()
	_bad.clear()
	_result = null
	if _pieces.is_empty():
		if host != null and host.view != null and not offering():
			host.view.clear_ghost()
		changed.emit()
		return
	var p: Park = park()
	_result = p.check(WorldArea.path_place(_unreplaced(_pieces), _kind(), style)) if not _unreplaced(_pieces).is_empty() or _replaced.is_empty() else p.check(WorldArea.path_remove(_replaced_ids()))
	if _result.ok:
		_good = _pieces.duplicate()
		var deck: String = "Deck at %d m." % int(_pieces[_pieces.size() - 1][2])
		var label: String = ToolText.cost_line(p, _result)
		_text = "%s. %s" % [label, deck] if not label.is_empty() else deck
		if not ToolText.clears(_result).is_empty():
			_text += " " + ToolText.clears(_result)
		var dig: String = dig_text(_pieces)
		if not dig.is_empty():
			_text += " " + dig
		if not _replaced.is_empty():
			_text += " It takes the place of %s that did not join." % ToolText.count(_replaced.size(), "old piece", "old pieces")
	else:
		_split(p)
	if not _stop_note.is_empty():
		_text += " " + _stop_note
	_show()
	_follow_below()
	changed.emit()


## What a stroke digs (UX 5.2): "Tunnel, 6 tiles, 8 m below ground, $120
## more." Empty when nothing new goes into the ground. Pure.
func dig_text(list: Array) -> String:
	var p: Park = park()
	if not Underground.allowed(p):
		return ""
	var w: World = p.world
	var count: int = 0
	var deepest: int = 0
	for piece: Array in list:
		var t: Vector2i = Vector2i(int(piece[0]), int(piece[1]))
		var z: int = int(piece[2])
		var slope: int = int(piece[3])
		if _already_built(w, t, z, slope) or not Underground.is_tunnel(w, t, z, slope):
			continue
		count += 1
		deepest = maxi(deepest, Underground.depth(w, t, z))
	if count == 0:
		return ""
	var words: String = "Tunnel, %s" % ToolText.count(count, "tile", "tiles")
	if deepest > 0:
		words += ", %d m below ground" % deepest
	if p.finance.enabled:
		var extra: int = count * Underground.balance(p, "path_tunnel_extra", Underground.PATH_EXTRA)
		words += ", %s more" % ToolText.money(extra)
	return words + "."


## The view cuts the ground away while the stroke ends below it (UX 4.8). It
## stays on after the stroke is built, so the tunnel can be carried on, and
## goes back to the player's switch when a stroke ends on the surface or the
## tool closes.
func _follow_below() -> void:
	if host == null or _pieces.is_empty() or not Underground.allowed(park()):
		return
	var last: Array = _pieces[_pieces.size() - 1]
	var t: Vector2i = Vector2i(int(last[0]), int(last[1]))
	var w: World = park().world
	var below: bool = Underground.path_state_at(w, t, int(last[2]), int(last[3])) == Underground.BELOW
	host.show_below(below, Vector3((t.x + 0.5) * World.TILE, float(int(last[2])), (t.y + 0.5) * World.TILE))


## Sorts a refused stroke into the pieces that can be built and the tiles that
## cannot, so the rest can still be offered. The path check lists every
## refused piece by its index in data["tiles"]; without that list, each piece
## is checked on its own.
## The pieces that do not stand where an old piece is taken away.
func _unreplaced(pieces: Array) -> Array:
	var out: Array = []
	for piece: Array in pieces:
		var at: Vector2i = Vector2i(int(piece[0]), int(piece[1]))
		var swapped: bool = false
		for r: Dictionary in _replaced:
			swapped = swapped or r["tile"] == at
		if not swapped:
			out.append(piece)
	return out


func _replaced_ids() -> Array:
	var out: Array = []
	for r: Dictionary in _replaced:
		out.append(int(r["id"]))
	return out


func _split(p: Park) -> void:
	_text = ToolText.reason(p, _result)
	var listed: Variant = _result.data.get("tiles")
	var bad_index: Dictionary[int, bool] = {}
	if listed is Array and not (listed as Array).is_empty():
		for entry: Variant in listed:
			if entry is Dictionary and (entry as Dictionary).has("i"):
				bad_index[int((entry as Dictionary)["i"])] = true
	else:
		var fresh: Array = _unreplaced(_pieces)
		for i: int in _pieces.size():
			if fresh.has(_pieces[i]) and not p.check(WorldArea.path_place([_pieces[i]], _kind(), style)).ok:
				bad_index[i] = true
	for i: int in _pieces.size():
		var piece: Array = _pieces[i]
		if bad_index.has(i):
			_bad.append(Vector2i(int(piece[0]), int(piece[1])))
		else:
			_good.append(piece)
	if _bad.is_empty() or _good.is_empty():
		# All refused, or each passes alone but not together (cash, for example).
		_good.clear()
		return
	var part: CommandResult = p.check(WorldArea.path_place(_good, _kind(), style))
	if not part.ok:
		_text = ToolText.reason(p, part)
		_good.clear()


func _show() -> void:
	if host == null or host.view == null:
		return
	host.view.clear_ghost()
	if _result != null and _result.ok:
		host.view.show_ghost_path(_pieces, queue, true)
		host.mark_trees(_result)
		return
	# The view shows one ghost at a time, so a part refused stroke shows the
	# pieces that would be built; the strip names the reason.
	if not _good.is_empty():
		host.view.show_ghost_path(_good, queue, true)
	else:
		host.view.show_ghost_path(_pieces, queue, false)


func _commit(from_drag: bool) -> void:
	if _pieces.is_empty():
		if not _stroke.is_empty():
			say("There's already a path there.")
		_clear()
		return
	if _result != null and _result.ok:
		_build(_pieces)
		return
	# A queue for a ride that can't be built as drawn: part of it would be a
	# queue that leads nowhere. Offer the way that works instead.
	if from_drag and queue and _stroke_ride != 0 and _offer_instead():
		return
	if not _good.is_empty() and from_drag:
		# Keep the ghost and ask: "Build 12 of 14 tiles".
		_waiting = true
		changed.emit()
		return
	say(_text)
	_clear()


## After a queue stroke that left the ride without a way in: the tool turns
## to that ride and offers Connect. True when there is a way to offer.
func _offer_for(id: int) -> bool:
	if not queue:
		return false
	var keep: int = ride_id
	ride_id = id
	_offer()
	if _plan.is_empty():
		ride_id = keep
		return false
	return true


## Turns to the ready made connection for the ride the stroke was about,
## and says why the stroke itself can't be built. False when there is none.
func _offer_instead() -> bool:
	var p: Park = park()
	var ride: Ride = p.rides.ride(_stroke_ride)
	if ride == null or RideLink.problem(p, ride).is_empty():
		return false
	var why: String = _text.strip_edges()
	var keep: int = ride_id
	ride_id = _stroke_ride
	_offer()
	if why.length() > 1:
		why = why.substr(0, 1).to_lower() + why.substr(1)
	var instead: String = "That queue can't be built as drawn: %s Tap Connect for a way that works, or draw it again." % why
	if _plan.is_empty():
		ride_id = keep
		if _plan_wait == _stroke_ride:
			# The plan still looks: the stroke's own words now, these when
			# it comes with a way.
			_said_later = [instead, ""]
		return false
	_offer_text = instead
	say(_offer_text)
	_clear()
	return true


## After a build: with_connect when Connect is offered for the ride, else
## without. While its plan still looks, nothing more is said for
## LOOK_QUIET_MS (frame() then says without), and with_connect comes with
## the plan if it has a way (_on_plan_ready).
func _say_offer(id: int, with_connect: String, without: String) -> void:
	if _offer_for(id):
		say(with_connect)
	elif _plan_wait == id:
		_said_later = [with_connect, without]
	else:
		say(without)


## What _say_offer or _offer_instead holds back while the plan looks: the
## words with Connect, and those without ("" for none).
var _said_later: Array = []


func _build(list: Array) -> void:
	if list.is_empty():
		_clear()
		return
	var label: String = "%s, %s" % ["Queue" if queue else "Path", ToolText.count(maxi(1, _new_count(list)), "tile", "tiles")]
	if not _replaced.is_empty():
		_build_replacing(list, label)
		return
	var about: int = _stroke_ride if _stroke_ride != 0 else ride_id
	var result: CommandResult = host.run(WorldArea.path_place(list, _kind(), style), label)
	if result.ok:
		say(("Built %s. %s" % [label.to_lower(), _stop_note]).strip_edges(), true)
		if about == 0 and queue:
			about = _ride_of(list)
		_after_build(about)
		_plan = {}
		_stroke.clear()
		if ride_id != 0:
			_offer()
	_clear()


## A stroke over old pieces that did not join: they are taken away and the new
## ones put in, as one step. Surface, bins, benches and lamps go back where the
## new piece can hold them. All or nothing, and one undo.
func _build_replacing(list: Array, label: String) -> void:
	var p: Park = park()
	var old: Array[Dictionary] = _replaced.duplicate()
	var done: Array[CommandResult] = []
	var removed: CommandResult = p.execute(WorldArea.path_remove(_replaced_ids()))
	if not removed.ok:
		say(ToolText.reason(p, removed))
		_clear()
		return
	done.append(removed)
	var placed: CommandResult = p.execute(WorldArea.path_place(list, _kind(), style))
	if not placed.ok:
		host._roll_back(done)
		host.info_changed.emit()
		say(ToolText.reason(p, placed))
		_clear()
		return
	done.append(placed)
	var kept: int = 0
	var lost: PackedStringArray = PackedStringArray()
	for r: Dictionary in old:
		var at: Vector2i = r["tile"]
		var nodes: Array[PathNode] = p.world.paths.nodes_at(at)
		if nodes.is_empty():
			continue
		var node: PathNode = nodes[0]
		if str(r["style"]) != style:
			var again: CommandResult = p.execute(WorldArea.path_place([[at.x, at.y, node.z, node.slope]], _kind(), str(r["style"])))
			if again.ok:
				done.append(again)
		for dir: int in 4:
			var def: String = (r["items"] as PackedStringArray)[dir]
			if def.is_empty():
				continue
			var put: CommandResult = p.execute(WorldArea.item_place(node.id, dir, def))
			if put.ok:
				done.append(put)
				kept += 1
			else:
				lost.append(def)
	var inverse: Array[Dictionary] = []
	for i: int in range(done.size() - 1, -1, -1):
		inverse.append_array(done[i].inverse)
	if not inverse.is_empty():
		host._push_undo(label, 0, inverse, ToolHost._net(done))
	host.info_changed.emit()
	var words: String = "Built %s. It took the place of %s that did not join." % [label.to_lower(), ToolText.count(old.size(), "old piece", "old pieces")]
	if kept > 0:
		words += " %s put back." % ToolText.count(kept, "item", "items")
	if not lost.is_empty():
		words += " The new piece could not hold %s." % ToolText.count(lost.size(), "item", "items")
	say(words, true)
	_plan = {}
	_stroke.clear()
	_clear()


## The ride whose line holds one of these pieces, or 0.
func _ride_of(list: Array) -> int:
	var p: Park = park()
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		if r == null or r.entrance.x < 0:
			continue
		for node_id: int in p.rides.find_links(p, r)["queue"]:
			var n: PathNode = p.world.paths.node(node_id)
			for piece: Array in list:
				if n != null and n.tile == Vector2i(int(piece[0]), int(piece[1])):
					return id
	return 0


## A path stroke without the ride tiles at its two ends, so a drag from the
## exit itself works.
func _off_gates(stroke: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = stroke.duplicate()
	while out.size() > 1 and _on_ride(out[0]):
		out.remove_at(0)
	while out.size() > 1 and _on_ride(out[out.size() - 1]):
		out.remove_at(out.size() - 1)
	return out


func _on_ride(t: Vector2i) -> bool:
	var top: int = park().world.tile_top(t)
	return int(park().world.element_blocker(t, top, top + PathNode.CLEARANCE).get("kind", -1)) == World.EL_RIDE


func _kind() -> int:
	return PathNode.KIND_QUEUE if queue else PathNode.KIND_PATH


## [x, y, z, slope] for every tile of the stroke, by the height mode. Tiles
## that already hold the same piece are left out.
func _heights(stroke: Array[Vector2i]) -> Array:
	_stop_note = ""
	_door_planned = false
	_replaced.clear()
	var today: Array = _heights_today(stroke, false)
	if stroke.is_empty() or _door_planned or height_mode != Height.FOLLOW_GROUND or start_offset != 0:
		return today
	# On flat and evenly sloped ground the ground-following pieces join, and the
	# stroke is built as it always was. Only where they would not join (a hill
	# whose tiles are twisted, so its pieces stand in steps of 1 m) is the plan
	# below used: one stroke is one connected line, or its longest connected part.
	var full: Array = _heights_today(stroke, true)
	if _line_connects(stroke, full):
		return today
	return _connected_stroke(stroke, today)


## True when the pieces, one per tile of the stroke, meet edge to edge from the
## first to the last. A piece list that does not fit the stroke is left alone.
func _line_connects(line: Array[Vector2i], pieces: Array) -> bool:
	if pieces.size() != line.size():
		return true
	for i: int in range(1, line.size()):
		var step: Vector2i = line[i] - line[i - 1]
		if not World.DIRS.has(step):
			return true
		var d: int = World.DIRS.find(step)
		var a: Array = pieces[i - 1]
		var b: Array = pieces[i]
		var from_edge: int = RideLink._edge(int(a[2]), int(a[3]), d)
		if from_edge < 0 or from_edge != RideLink._edge(int(b[2]), int(b[3]), (d + 2) % 4):
			return false
	return true


## The door a plain stroke starts or ends at: the exit of a ride, whose front
## step must meet the path at the exit's height. {"z", "dir", "reverse"}, or {}.
func _exit_door(line: Array[Vector2i]) -> Dictionary:
	var p: Park = park()
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		if r == null or r.exit.x < 0:
			continue
		var front: Vector2i = r.exit + World.DIRS[r.exit_dir]
		if line[0] == front:
			return {"z": r.base_z, "dir": r.exit_dir, "reverse": false}
		if line[line.size() - 1] == front and line.size() > 1:
			return {"z": r.base_z, "dir": r.exit_dir, "reverse": true}
	return {}


## The stroke as one connected line: the whole of it when a way exists, else
## its longest connected part from the start, and the words for why it stops.
## When not even one piece fits, today's pieces are kept.
func _connected_stroke(stroke: Array[Vector2i], today: Array) -> Array:
	var line: Array[Vector2i] = stroke.duplicate()
	var door: Dictionary = _exit_door(line)
	var reverse: bool = bool(door.get("reverse", false))
	if reverse:
		line.reverse()
	var door_z: int = int(door.get("z", -1))
	var door_dir: int = int(door.get("dir", -1))
	var keep: int = line.size()
	var got: Array = _plan_line(line, door_z, door_dir, true)
	if got.is_empty():
		# The finger's line cannot climb: another route between its two ends.
		for route: Array[Vector2i] in _routes(line):
			var other: Array = _plan_line(route, door_z, door_dir, true)
			if not other.is_empty() and park().check(WorldArea.path_place(other, _kind(), style)).ok:
				got = other
				line = route
				break
	if got.is_empty():
		keep = line.size() - 1
		while keep >= 1:
			got = _plan_line(line.slice(0, keep), door_z, door_dir, true)
			if not got.is_empty():
				break
			keep -= 1
		if got.is_empty():
			return today
		var at: Vector2i = line[keep]
		_stop_note = "It stops before %d, %d: the ground rises there, and a path climbs only on a straight run, 2 m a tile. Draw the next part straight on." % [at.x, at.y]
	if reverse:
		got.reverse()
	var w: World = park().world
	var out: Array = []
	for piece: Array in got:
		var at: Vector2i = Vector2i(int(piece[0]), int(piece[1]))
		var there: Array[PathNode] = w.paths.nodes_at(at)
		if there.size() == 1 and (there[0].z != int(piece[2]) or there[0].slope != int(piece[3])) and _replaceable(there, line):
			var items: PackedStringArray = there[0].items.duplicate()
			_replaced.append({"id": there[0].id, "tile": at, "style": there[0].style, "items": items})
		if queue or not _already_built(w, at, int(piece[2]), int(piece[3])):
			out.append(piece)
	return out


## What the stroke built before the plan, piece by piece, as it always was.
## keep_built: also the pieces that are there already.
func _heights_today(stroke: Array[Vector2i], keep_built: bool) -> Array:
	var out: Array = []
	if stroke.is_empty():
		return out
	var w: World = park().world
	var ride: Ride = park().rides.ride(_stroke_ride) if _stroke_ride != 0 else null
	var door: Dictionary = RideLink.door_for_stroke(park(), ride, stroke) if queue and ride != null else {}
	if not door.is_empty() and height_mode == Height.FOLLOW_GROUND and stroke[0] == (door["entrance"] as Vector2i) + World.DIRS[int(door["entrance_dir"])]:
		_door_planned = true
		return _from_door(stroke, int(door["z"]), int(door["entrance_dir"]))
	var start_z: int = _start_height(stroke)
	# Keeping level or ramping from the end of a path that is there, the
	# stroke goes on from that piece's edge and leaves the piece as it is.
	var first: int = 0
	var from: PathNode = _start_piece(w, stroke)
	if from != null:
		start_z = RideLink._edge(from.z, from.slope, _travel_dir(stroke, 0))
		first = 1
	for i: int in stroke.size():
		var t: Vector2i = stroke[i]
		var z: int = 0
		var slope: int = -1
		var k: int = i - first
		match height_mode:
			Height.FOLLOW_GROUND:
				var ground: Vector2i = ground_piece(w, t)
				z = ground.x + start_offset
				slope = ground.y
			Height.KEEP_LEVEL:
				z = start_z
			Height.RAMP_UP, Height.RAMP_DOWN:
				var dir: int = _travel_dir(stroke, i)
				if height_mode == Height.RAMP_UP:
					z = start_z + SLOPE_RISE * k
					slope = dir
				else:
					z = start_z - SLOPE_RISE * (k + 1)
					slope = (dir + 2) % 4
		if i < first:
			z = from.z
			slope = from.slope
		z = clampi(z, 0, MAX_Z)
		if queue:
			# Name the piece that is there, so the stroke joins it.
			# A stroke may start on a raised deck, but passes under others.
			for node: PathNode in (w.paths.nodes_at(t) if i == 0 else RideLink.ground_nodes(w, t)):
				if height_mode == Height.FOLLOW_GROUND and start_offset == 0:
					z = node.z
					slope = node.slope
					break
		elif not keep_built and _already_built(w, t, z, slope):
			continue
		out.append([t.x, t.y, z, slope])
	return out


## Heights for a queue that starts at a ride's door. It starts level with the
## door and stays joined from tile to tile: it follows the ground where that
## meets the tile before, and goes level or ramps where it does not.
func _from_door(line: Array[Vector2i], door_z: int, door_dir: int) -> Array:
	var w: World = park().world
	# On a hill the greedy way below is one step late, so the plan looks at the
	# whole line first. It is tried again with the line cut at each path it
	# crosses, since a queue ends where it meets a path.
	var planned: Array = _plan_climb(line, door_z, door_dir)
	if not planned.is_empty():
		return planned
	var out: Array = []
	var h: int = door_z
	for i: int in line.size():
		var t: Vector2i = line[i]
		var d: int = _travel_dir(line, i - 1) if i > 0 else door_dir
		var leave: int = _travel_dir(line, i)
		var there: PathNode = w.paths.node_at_edge(t, (d + 2) % 4, h)
		var z: int = h
		var slope: int = -1
		if there != null:
			z = there.z
			slope = there.slope
		else:
			# Only ground a path can lie on: a steeper slope is crossed above it.
			var g: Vector2i = w.ground_piece(t)
			if g.x >= 0 and RideLink._edge(g.x, g.y, (d + 2) % 4) == h and RideLink._edge(g.x, g.y, leave) >= 0:
				z = g.x
				slope = g.y
			elif leave == d and _edge_ground(w, t, leave) > h:
				slope = d
			elif leave == d and _edge_ground(w, t, leave) <= h - SLOPE_RISE:
				# Go down as soon as the ground ahead lets it, even on the
				# slope by the door: the line may turn later, and a turn
				# can't be on a slope.
				z = h - SLOPE_RISE
				slope = (d + 2) % 4
		out.append([t.x, t.y, z, slope])
		h = maxi(0, RideLink._edge(z, slope, leave))
	return out


## Routes with the same two ends as the line and few long straight runs, a
## path climbs only on those: the two L shapes, one bend in the middle (at
## the middle, a quarter and three quarters), and a switchback inside the box
## of the stroke. Nearest the finger's line first. The line itself is left out.
func _routes(line: Array[Vector2i]) -> Array:
	var out: Array = []
	if line.size() < 3:
		return out
	var a: Vector2i = line[0]
	var b: Vector2i = line[line.size() - 1]
	if a.x == b.x or a.y == b.y:
		return out
	var corners: Array = []
	corners.append([a, Vector2i(b.x, a.y), b])
	corners.append([a, Vector2i(a.x, b.y), b])
	for third: Array in [[1, 2], [1, 4], [3, 4]]:
		var x1: int = a.x + (b.x - a.x) * int(third[0]) / int(third[1])
		var y1: int = a.y + (b.y - a.y) * int(third[0]) / int(third[1])
		corners.append([a, Vector2i(x1, a.y), Vector2i(x1, b.y), b])
		corners.append([a, Vector2i(a.x, y1), Vector2i(b.x, y1), b])
	var sx1: int = a.x + (b.x - a.x) / 3
	var sx2: int = a.x + (b.x - a.x) * 2 / 3
	var sy1: int = a.y + (b.y - a.y) / 3
	var sy2: int = a.y + (b.y - a.y) * 2 / 3
	corners.append([a, Vector2i(sx1, a.y), Vector2i(sx1, sy2), Vector2i(sx2, sy2), Vector2i(sx2, b.y), b])
	corners.append([a, Vector2i(a.x, sy1), Vector2i(sx2, sy1), Vector2i(sx2, b.y), Vector2i(b.x, b.y)])
	corners.append([a, Vector2i(a.x, sy1), Vector2i(sx1, sy1), Vector2i(sx1, sy2), Vector2i(b.x, sy2), b])
	var scored: Array = []
	var seen: Dictionary[String, bool] = {}
	for points: Array in corners:
		var route: Array[Vector2i] = _through(points)
		if route.is_empty() or route == line or seen.has(str(route)):
			continue
		seen[str(route)] = true
		var off: int = 0
		for t: Vector2i in route:
			var near: int = 1 << 20
			for f: Vector2i in line:
				near = mini(near, absi(f.x - t.x) + absi(f.y - t.y))
			off += near
		scored.append([off, route])
	scored.sort_custom(func(p: Array, q: Array) -> bool: return int(p[0]) < int(q[0]))
	for entry: Array in scored:
		out.append(entry[1])
	return out


## The tiles of straight runs from corner to corner, or none when they run off
## the map, cross themselves or are too long.
func _through(points: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var w: World = park().world
	for i: int in points.size() - 1:
		var from: Vector2i = points[i]
		var to: Vector2i = points[i + 1]
		if from.x != to.x and from.y != to.y:
			return []
		var step: Vector2i = Vector2i(signi(to.x - from.x), signi(to.y - from.y))
		var at: Vector2i = from
		while true:
			if not w.in_map(at):
				return []
			if out.is_empty() or out[out.size() - 1] != at:
				if out.has(at):
					return []
				out.append(at)
			if at == to:
				break
			at += step
			if out.size() > MAX_STROKE:
				return []
	return out


## A queue from the door to the end of the line, as pieces [x, y, z, slope],
## planned as a whole: every piece starts at the height the one before ends at,
## lies on or above the ground (on posts where it is above), and the last one
## meets a path that is already on the end tile. The climb is spread over the
## line where the ground allows it, hugging the ground, not stepping with the
## highest corner of each tile. Slopes go straight, as the pieces demand. An
## empty list when no way exists; then the greedy way is used.
func _plan_climb(line: Array[Vector2i], door_z: int, door_dir: int) -> Array:
	var w: World = park().world
	var n: int = line.size()
	# The whole line first, then each shorter part that ends on a path tile.
	var ends: Array[int] = [n]
	for i: int in range(n - 1, 0, -1):
		if not RideLink.ground_nodes(w, line[i]).is_empty() and not ends.has(i + 1):
			ends.append(i + 1)
	for want: int in ends:
		var part: Array[Vector2i] = line.slice(0, want)
		var got: Array = _plan_line(part, door_z, door_dir)
		if not got.is_empty():
			return got
		if want == n:
			# The finger's line cannot climb: another route between its ends.
			for route: Array[Vector2i] in _routes(line):
				var other: Array = _plan_line(route, door_z, door_dir)
				if not other.is_empty() and park().check(WorldArea.path_place(other, _kind(), style)).ok:
					return other
	return []


func _plan_line(line: Array[Vector2i], door_z: int, door_dir: int, replace: bool = false) -> Array:
	var w: World = park().world
	var n: int = line.size()
	var inf: int = 1 << 28
	# cost[i][h]: the least cost to have the tiles before i laid and be at
	# height h on the edge into tile i. how[i][h]: [height before, piece].
	var cost: Array[PackedInt32Array] = []
	var how: Array[Array] = []
	for i: int in n + 1:
		var row: PackedInt32Array = PackedInt32Array()
		row.resize(MAX_Z + 1)
		row.fill(inf)
		cost.append(row)
		var picks: Array = []
		picks.resize(MAX_Z + 1)
		how.append(picks)
	if door_z >= 0:
		cost[0][clampi(door_z, 0, MAX_Z)] = 0
	else:
		# Free start: any height, but the same odd or even height as the park's
		# gate if it has one. Ramps rise 2 m, so the two never meet otherwise.
		var gate: PathNode = w.paths.node(w.gate_node)
		var parity: int = (gate.z % 2) if gate != null else 0
		for h: int in MAX_Z + 1:
			cost[0][h] = 0 if h % 2 == parity else 40
	for i: int in n:
		var t: Vector2i = line[i]
		var d: int = _travel_dir(line, i - 1) if i > 0 else (door_dir if door_dir >= 0 else _travel_dir(line, 0))
		var leave: int = _travel_dir(line, i)
		var last: bool = i == n - 1
		var top: int = w.tile_top(t)
		var low: int = w.tile_low(t)
		# Any piece on the tile, high or low: a new piece beside it would clash.
		var here: Array[PathNode] = w.paths.nodes_at(t)
		# A lone old piece that leads nowhere outside the stroke may be taken
		# away, at a price, so a new piece can stand in its place.
		var swap: bool = replace and _replaceable(here, line)
		for h: int in MAX_Z + 1:
			var base: int = cost[i][h]
			if base >= inf:
				continue
			if i == 0 and door_z < 0 and not here.is_empty():
				# A free start on a piece that is there: it sets the height.
				if h == 0:
					for node: PathNode in here:
						var out_first: int = RideLink._edge(node.z, node.slope, leave)
						if out_first >= 0 or last:
							_relax(cost[1], how[1], out_first if out_first >= 0 else node.z, 0, h, [t.x, t.y, node.z, node.slope])
				if not swap:
					continue
			var there: PathNode = w.paths.node_at_edge(t, (d + 2) % 4, h)
			if there != null:
				var out_h: int = RideLink._edge(there.z, there.slope, leave)
				if out_h >= 0 or last:
					_relax(cost[i + 1], how[i + 1], out_h if out_h >= 0 else h, base, h, [t.x, t.y, there.z, there.slope])
				if not swap:
					continue
			elif not here.is_empty() and not swap:
				continue
			if not here.is_empty():
				base += REPLACE_COST
			# Level: on or above the ground.
			if top <= h and h - low <= MAX_FLOAT:
				_relax(cost[i + 1], how[i + 1], h, base + (h - top), h, [t.x, t.y, h, -1])
			# A slope goes straight on.
			if leave != d and not last:
				continue
			var entry_g: int = _edge_ground(w, t, (d + 2) % 4)
			var exit_g: int = _edge_ground(w, t, d)
			if h + SLOPE_RISE <= MAX_Z and entry_g <= h and exit_g <= h + SLOPE_RISE and h - low <= MAX_FLOAT:
				_relax(cost[i + 1], how[i + 1], h + SLOPE_RISE, base + 1 + (h - entry_g) + (h + SLOPE_RISE - exit_g), h, [t.x, t.y, h, d])
			if h - SLOPE_RISE >= 0 and entry_g <= h and exit_g <= h - SLOPE_RISE and h - SLOPE_RISE - low <= MAX_FLOAT:
				_relax(cost[i + 1], how[i + 1], h - SLOPE_RISE, base + 1 + (h - entry_g) + (h - SLOPE_RISE - exit_g), h, [t.x, t.y, h - SLOPE_RISE, (d + 2) % 4])
	# The cheapest end, then back along the choices.
	var best_h: int = -1
	var best: int = inf
	for h: int in MAX_Z + 1:
		if cost[n][h] < best:
			best = cost[n][h]
			best_h = h
	if best_h < 0:
		return []
	var out: Array = []
	var at: int = best_h
	for i: int in range(n, 0, -1):
		var step: Array = how[i][at]
		out.push_front(step[1])
		at = int(step[0])
	return out


## True when the tile holds one plain path piece that may be taken away: it is
## no gate and no road, joins nothing outside the stroke, and no ride or stall
## door opens onto it.
func _replaceable(here: Array[PathNode], line: Array[Vector2i]) -> bool:
	if here.size() != 1 or queue:
		return false
	var n: PathNode = here[0]
	var p: Park = park()
	if n.kind != PathNode.KIND_PATH or n.id == p.world.gate_node:
		return false
	for dir: int in 4:
		var other: PathNode = p.world.paths.node(n.links[dir])
		if other != null and not line.has(other.tile):
			return false
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		if r != null and ((r.exit.x >= 0 and r.exit + World.DIRS[r.exit_dir] == n.tile) or (r.entrance.x >= 0 and r.entrance + World.DIRS[r.entrance_dir] == n.tile)):
			return false
	for id: int in p.stalls.ids:
		var s: Stall = p.stalls.stall(id)
		if s != null and s.tile + World.DIRS[s.rot] == n.tile:
			return false
	return true


## Keeps the cheaper way to reach height h at the next tile.
func _relax(costs: PackedInt32Array, hows: Array, h: int, cost: int, from_h: int, piece: Array) -> void:
	if h < 0 or h >= costs.size() or cost >= costs[h]:
		return
	costs[h] = cost
	hows[h] = [from_h, piece]


## The ground's height under a tile's edge on side dir: the higher corner.
static func _edge_ground(w: World, t: Vector2i, dir: int) -> int:
	var a: Vector2i = t
	var b: Vector2i = t
	match dir:
		0:
			b = t + Vector2i(1, 0)
		1:
			a = t + Vector2i(1, 0)
			b = t + Vector2i(1, 1)
		2:
			a = t + Vector2i(0, 1)
			b = t + Vector2i(1, 1)
		_:
			b = t + Vector2i(0, 1)
	return maxi(w.corner(a.x, a.y), w.corner(b.x, b.y))


## Deck height where the stroke starts: an existing path's deck, else the
## ground, plus the stepper's offset.
func _start_height(stroke: Array[Vector2i]) -> int:
	var w: World = park().world
	var t: Vector2i = stroke[0]
	var nodes: Array[PathNode] = w.paths.nodes_at(t)
	var start: PathNode = w.paths.node(_start_node) if _start_node != 0 else null
	if start != null and start.tile == t:
		nodes = [start]
	if not nodes.is_empty():
		var node: PathNode = nodes[0]
		var z: int = node.z
		if node.slope >= 0 and stroke.size() > 1 and _travel_dir(stroke, 0) == node.slope:
			z += SLOPE_RISE
		return z + start_offset
	return ground_piece(w, t).x + start_offset


## The path piece a level or ramped stroke starts from: the piece below the
## ground picked through the Underground view, else the one piece on the
## first tile. Null when the stroke follows the ground, starts on an empty
## tile or a raised start, is one tile long, or cannot leave the piece that
## way (off the side of a slope).
func _start_piece(w: World, stroke: Array[Vector2i]) -> PathNode:
	if height_mode == Height.FOLLOW_GROUND or start_offset != 0 or stroke.size() < 2:
		return null
	var t: Vector2i = stroke[0]
	var n: PathNode = w.paths.node(_start_node) if _start_node != 0 else null
	if n == null or n.tile != t:
		var nodes: Array[PathNode] = w.paths.nodes_at(t)
		n = nodes[0] if nodes.size() == 1 else null
	if n == null or RideLink._edge(n.z, n.slope, _travel_dir(stroke, 0)) < 0:
		return null
	return n


func _already_built(w: World, t: Vector2i, z: int, slope: int) -> bool:
	for node: PathNode in w.paths.nodes_at(t):
		if node.z == z and node.slope == slope:
			return true
	return false


## Direction from tile i to the next, or from the one before for the last.
static func _travel_dir(stroke: Array[Vector2i], i: int) -> int:
	var d: Vector2i = Vector2i.ZERO
	if i + 1 < stroke.size():
		d = stroke[i + 1] - stroke[i]
	elif i > 0:
		d = stroke[i] - stroke[i - 1]
	else:
		return 1
	return World.DIRS.find(d) if World.DIRS.has(d) else 1


## The deck that sits on the ground of a tile: (z, slope). A tile whose ground
## rises 2 m from one edge to the opposite edge gets a slope piece toward the
## high edge. Uneven ground gets a flat piece at its highest corner.
static func ground_piece(w: World, t: Vector2i) -> Vector2i:
	var g: Vector2i = w.ground_piece(t)
	if g.x >= 0:
		return g
	return Vector2i(w.tile_top(t), -1)
