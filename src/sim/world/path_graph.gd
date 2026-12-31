# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name PathGraph
extends RefCounted
## Path nodes and the route fields guests and staff follow (ARCHITECTURE 8.3).
## A field is keyed by its destination node and holds the walking distance from
## every node. Queue nodes are walkable only as the destination's own queue.
##
## Queue rule. A guest never steps from an ordinary path onto a queue unless
## that queue node is its destination. A guest already on a queue may walk
## along it and step off it. So no route between two path nodes runs through a
## queue line, and a guest sent away from a line can still walk out.
##
## Fields. Each field is a packed array of distances indexed by slot. Every
## node gets a slot when it is made; slots are never reused while the park
## runs, and they are packed again in id order on load. Any change to the graph
## marks every built field dirty. A dirty field stays in use until its rebuild,
## which happens in rebuild_some(), a fixed number per tick in queue order.

const UNREACHABLE: int = -1
const UNKNOWN: int = -2
## Fields rebuilt per tick (ARCHITECTURE 5.3 step 8). A count, never a time.
## One field over a 4,096 node plaza takes about 5 ms on the dev machine, so
## one per tick keeps the worst tick bounded.
const REBUILDS_PER_TICK: int = 1
## Far ceilings for loading.
const MAX_NODES: int = 131072
const MAX_FIELDS: int = 4096

var nodes: Dictionary[int, PathNode] = {}
## Node ids, ascending. Loops walk this, never the dictionary.
var ids: PackedInt32Array = PackedInt32Array()
var next_id: int = 1
## Raised by one on every path edit. Others compare it to refresh their links.
var version: int = 0
## Raised when a node gets back a given id (undo, load). A node's tile, height
## and slope never change after add(), so a cache may judge only the ids from
## its last next_id on, unless this moved.
var reused_version: int = 0

var _by_tile: Dictionary[Vector2i, PackedInt32Array] = {}
var _slot_of: Dictionary[int, int] = {}
## Per slot: node id (0 once the node is gone), the four neighbor slots (-1
## for none), and 1 for a queue node.
var _slot_id: PackedInt32Array = PackedInt32Array()
var _adj: PackedInt32Array = PackedInt32Array()
var _is_queue: PackedByteArray = PackedByteArray()
## Destination node id to distances by slot. Clean or in use while dirty.
var _fields: Dictionary[int, PackedInt32Array] = {}
## Destinations waiting for a build or a rebuild, in order.
var _todo: PackedInt32Array = PackedInt32Array()
var _in_todo: Dictionary[int, bool] = {}
## Only while link_new() runs: queue pieces right in front of a ride's entrance.
var _doors: PackedInt32Array = PackedInt32Array()
## Per slot: the area of an ordinary path piece, or -1 for a queue piece or a
## slot whose node is gone. Two pieces share an area when a walker can go from
## one to the other over ordinary paths. Built when asked for after a change,
## never saved: it follows from the graph.
var _area: PackedInt32Array = PackedInt32Array()
var _area_version: int = -1


func node(id: int) -> PathNode:
	return nodes.get(id)


func has(id: int) -> bool:
	return nodes.has(id)


## All nodes on a tile, lowest deck first.
func nodes_at(tile: Vector2i) -> Array[PathNode]:
	var out: Array[PathNode] = []
	var list: PackedInt32Array = _by_tile.get(tile, PackedInt32Array())
	for id: int in list:
		out.append(nodes[id])
	return out


## Node ids on a tile, lowest deck first. Cheaper than nodes_at().
func ids_at(tile: Vector2i) -> PackedInt32Array:
	return _by_tile.get(tile, PackedInt32Array())


## The node on the tile next door in direction dir whose edge meets this
## node's edge at the same height, or null. It may or may not be linked.
func facing(n: PathNode, dir: int) -> PathNode:
	var h: int = n.edge_height(dir)
	if h < 0:
		return null
	var back: int = (dir + 2) % 4
	for id: int in ids_at(n.tile + World.DIRS[dir]):
		var m: PathNode = nodes[id]
		if m.edge_height(back) == h:
			return m
	return null


## The node whose edge at this tile side and height would meet a piece there,
## used by rides and stalls to find the path at their door. -1 height matches
## any deck that is flat at that edge.
func node_at_edge(tile: Vector2i, dir: int, height: int) -> PathNode:
	for id: int in ids_at(tile):
		var m: PathNode = nodes[id]
		var h: int = m.edge_height(dir)
		if h >= 0 and (height < 0 or h == height):
			return m
	return null


# Building the graph ------------------------------------------------------


## Makes a node with no links. id 0 takes the next id; a given id is used only
## by undo and load, and only if it is free.
func add(tile: Vector2i, z: int, slope: int, kind: int, style: String, id: int = 0) -> PathNode:
	var n: PathNode = PathNode.new()
	if id <= 0 or nodes.has(id):
		id = next_id
	elif id < next_id:
		reused_version += 1
	next_id = maxi(next_id, id + 1)
	n.id = id
	n.tile = tile
	n.z = z
	n.slope = slope
	n.kind = kind
	n.style = style
	nodes[id] = n
	ids.insert(ids.bsearch(id), id)
	var list: PackedInt32Array = _by_tile.get(tile, PackedInt32Array())
	var at: int = 0
	while at < list.size() and nodes[list[at]].z <= z:
		at += 1
	list.insert(at, id)
	_by_tile[tile] = list
	_add_slot(n)
	_changed()
	return n


## Links new nodes to each other and to what is already there (DESIGN 5.7).
## order is the stroke order. Paths link to every piece they meet. A queue
## links to at most two pieces and at most one ordinary path: first its stroke
## neighbors, then queues, then paths. What the player drew wins: a stroke
## neighbor takes the place of a path the queue only happened to touch.
## The order may name pieces that were there before, so a stroke over them joins
## them. doors: queue pieces in front of a ride's entrance. The line starts
## there, so such a piece takes one link only and two rides' lines never merge.
func link_new(order: PackedInt32Array, doors: PackedInt32Array = PackedInt32Array()) -> void:
	_doors = doors
	for i: int in order.size():
		var n: PathNode = nodes.get(order[i])
		if n == null:
			continue
		for j: int in [i - 1, i + 1]:
			if j < 0 or j >= order.size():
				continue
			var m: PathNode = nodes.get(order[j])
			if m == null:
				continue
			var dir: int = World.DIRS.find(m.tile - n.tile)
			if dir >= 0 and n.links[dir] != m.id and facing(n, dir) == m:
				_make_room(n, m, order)
				_make_room(m, n, order)
				_try_link(n, dir, m)
	for id: int in order:
		var n: PathNode = nodes.get(id)
		if n == null:
			continue
		for want_queue: bool in [true, false]:
			for dir: int in 4:
				if n.links[dir] != 0:
					continue
				var m: PathNode = facing(n, dir)
				if m != null and (m.kind == PathNode.KIND_QUEUE) == want_queue:
					_try_link(n, dir, m)
	_doors = PackedInt32Array()


## True when a stroke from one piece to the next would join two that are not
## joined yet. Pure.
func would_join(a: PathNode, b: PathNode) -> bool:
	var dir: int = World.DIRS.find(b.tile - a.tile)
	if dir < 0 or a.links[dir] == b.id or facing(a, dir) != b:
		return false
	return _room_after(a, b) and _room_after(b, a)


## Turns a path into a queue or back, in place, so guests on it keep their
## footing. Drops its links: call link_new() after.
func set_kind(id: int, kind: int, style: String) -> void:
	var n: PathNode = nodes.get(id)
	if n == null:
		return
	for dir: int in 4:
		_unlink(n, dir)
	n.kind = kind
	n.style = style
	var slot: int = _slot_of.get(id, -1)
	if slot >= 0:
		_is_queue[slot] = 1 if kind == PathNode.KIND_QUEUE else 0
	_changed()


func _unlink(n: PathNode, dir: int) -> void:
	var other: int = n.links[dir]
	if other == 0:
		return
	if nodes.has(other):
		_set_link(nodes[other], (dir + 2) % 4, 0)
	_set_link(n, dir, 0)


## Whether n could link to other once a path it only touches is let go.
func _room_after(n: PathNode, other: PathNode) -> bool:
	if _can_take(n, other):
		return true
	return _spare_path_link(n, PackedInt32Array([other.id])) >= 0


## Lets go of a path that a full queue piece only happened to touch.
func _make_room(n: PathNode, other: PathNode, order: PackedInt32Array) -> void:
	if _can_take(n, other):
		return
	var dir: int = _spare_path_link(n, order)
	if dir >= 0:
		_unlink(n, dir)
		_changed()


## The side where a queue piece links to an ordinary path that is not in the
## stroke, or -1.
func _spare_path_link(n: PathNode, order: PackedInt32Array) -> int:
	if n.kind != PathNode.KIND_QUEUE:
		return -1
	for dir: int in 4:
		var l: int = n.links[dir]
		if l != 0 and nodes.has(l) and nodes[l].kind != PathNode.KIND_QUEUE and not order.has(l):
			return dir
	return -1


## Removes a node and its links. Returns the node, or null.
func remove(id: int) -> PathNode:
	var n: PathNode = nodes.get(id)
	if n == null:
		return null
	for dir: int in 4:
		var other: int = n.links[dir]
		if other != 0 and nodes.has(other):
			_set_link(nodes[other], (dir + 2) % 4, 0)
		n.links[dir] = 0
	nodes.erase(id)
	ids.remove_at(ids.bsearch(id))
	var list: PackedInt32Array = _by_tile.get(n.tile, PackedInt32Array())
	var at: int = list.find(id)
	if at >= 0:
		list.remove_at(at)
	if list.is_empty():
		_by_tile.erase(n.tile)
	else:
		_by_tile[n.tile] = list
	var slot: int = _slot_of.get(id, -1)
	if slot >= 0:
		_slot_id[slot] = 0
		for k: int in 4:
			_adj[slot * 4 + k] = -1
		_slot_of.erase(id)
	_changed()
	return n


## Links two pieces that touch on one side, both ways, when both sides are
## free and a queue piece keeps at most two links: for an undo that puts back
## the links a demolish took away. False when it can't.
func relink(a_id: int, dir: int, b_id: int) -> bool:
	var a: PathNode = nodes.get(a_id)
	var b: PathNode = nodes.get(b_id)
	if a == null or b == null or dir < 0 or dir > 3:
		return false
	if a.links[dir] == b_id:
		return true
	if a.links[dir] != 0 or b.links[(dir + 2) % 4] != 0 or facing(a, dir) != b:
		return false
	if (a.kind == PathNode.KIND_QUEUE and a.link_count() >= 2) or (b.kind == PathNode.KIND_QUEUE and b.link_count() >= 2):
		return false
	_set_link(a, dir, b_id)
	_set_link(b, (dir + 2) % 4, a_id)
	_changed()
	return true


func _can_take(n: PathNode, other: PathNode) -> bool:
	if n.kind != PathNode.KIND_QUEUE:
		return true
	if n.link_count() >= (1 if _doors.has(n.id) else 2):
		return false
	if other.kind != PathNode.KIND_QUEUE:
		for dir: int in 4:
			var l: int = n.links[dir]
			if l != 0 and nodes.has(l) and nodes[l].kind != PathNode.KIND_QUEUE:
				return false
	return true


func _try_link(n: PathNode, dir: int, m: PathNode) -> void:
	if n.links[dir] == m.id:
		return
	if n.links[dir] != 0 or m.links[(dir + 2) % 4] != 0:
		return
	if not (_can_take(n, m) and _can_take(m, n)):
		return
	_set_link(n, dir, m.id)
	_set_link(m, (dir + 2) % 4, n.id)
	_changed()


func _set_link(n: PathNode, dir: int, other_id: int) -> void:
	n.links[dir] = other_id
	var slot: int = _slot_of.get(n.id, -1)
	if slot >= 0:
		_adj[slot * 4 + dir] = _slot_of.get(other_id, -1) if other_id != 0 else -1


func _add_slot(n: PathNode) -> void:
	var slot: int = _slot_id.size()
	_slot_of[n.id] = slot
	_slot_id.append(n.id)
	for k: int in 4:
		_adj.append(-1)
	_is_queue.append(1 if n.kind == PathNode.KIND_QUEUE else 0)


func _changed() -> void:
	version += 1
	var keys: Array = _fields.keys()
	keys.sort()
	for dest: int in keys:
		_queue_field(dest)


func _queue_field(dest: int) -> void:
	if _in_todo.has(dest):
		return
	_in_todo[dest] = true
	_todo.append(dest)


# Route fields ------------------------------------------------------------


## Asks for a field to the destination. Called only from a tick step.
func request(destination: int) -> void:
	if not nodes.has(destination) or _fields.has(destination):
		return
	_queue_field(destination)


## True when a field exists for the destination, clean or still in use.
func has_field(destination: int) -> bool:
	return _fields.has(destination)


## True when the field is waiting for a build or a rebuild.
func is_pending(destination: int) -> bool:
	return _in_todo.has(destination)


## The slot of a node in the field arrays, or -1. With field_of() this
## lets a loop over many destinations look the start up once.
func slot_of(id: int) -> int:
	return _slot_of.get(id, -1)


## The built field for a destination, or an empty array while there is none.
## Read only: entry [slot] is the walking distance from that slot.
func field_of(destination: int) -> PackedInt32Array:
	return _fields.get(destination, PackedInt32Array())


## Walking distance in path tiles, UNREACHABLE, or UNKNOWN while not built.
func distance(from: int, destination: int) -> int:
	if not nodes.has(destination):
		return UNREACHABLE
	if not _fields.has(destination):
		return UNKNOWN
	var slot: int = _slot_of.get(from, -1)
	if slot < 0:
		return UNREACHABLE
	var field: PackedInt32Array = _fields[destination]
	if slot >= field.size():
		return UNREACHABLE
	return field[slot]


## The neighbor to step to next, or 0. Ties go to the lower node id.
func next_step(from: int, destination: int) -> int:
	if from == destination or not _fields.has(destination):
		return 0
	var slot: int = _slot_of.get(from, -1)
	if slot < 0:
		return 0
	var field: PackedInt32Array = _fields[destination]
	if slot >= field.size():
		return 0
	var here: int = field[slot]
	if here <= 0:
		return 0
	var on_queue: bool = _is_queue[slot] == 1
	var best: int = 0
	var best_d: int = here
	for k: int in 4:
		var v: int = _adj[slot * 4 + k]
		if v < 0 or v >= field.size():
			continue
		var d: int = field[v]
		if d < 0 or d >= here:
			continue
		var vid: int = _slot_id[v]
		if not on_queue and _is_queue[v] == 1 and vid != destination:
			continue
		if best == 0 or d < best_d or (d == best_d and vid < best):
			best = vid
			best_d = d
	return best


## The area of an ordinary path piece (see _area), or -1 for a queue piece or
## a node that does not exist. A read: the lookup it builds follows from the
## graph alone and changes nothing a walker sees.
func area_of(id: int) -> int:
	var slot: int = _slot_of.get(id, -1)
	if slot < 0:
		return -1
	_build_areas()
	return _area[slot]


## True when both are ordinary path pieces a walker can go between over
## ordinary paths.
func same_area(a: int, b: int) -> bool:
	var area: int = area_of(a)
	return area >= 0 and area == area_of(b)


## True when id is an ordinary path piece whose island (the ordinary paths a
## walker reaches from it) meets a queue piece side by side at a matching
## height, linked or not. A walker never passes through a line, so an exit
## path drawn up to a queue can look joined to the paths past it and still be
## cut off. The gate's own paths meet their queues too, so read it only for a
## piece that does not lead to the gate (RideStore.leads_to_gate), for the
## hint. A read like area_of: it looks at every piece, so not for a tick.
func island_touches_queue_only(id: int) -> bool:
	var area: int = area_of(id)
	if area < 0:
		return false
	for slot: int in _area.size():
		if _area[slot] != area:
			continue
		var n: PathNode = nodes.get(_slot_id[slot])
		if n == null:
			continue
		for dir: int in 4:
			var m: PathNode = facing(n, dir)
			if m != null and m.kind == PathNode.KIND_QUEUE:
				return true
	return false


func _build_areas() -> void:
	if _area_version == version and _area.size() == _slot_id.size():
		return
	_area_version = version
	var n: int = _slot_id.size()
	_area.resize(n)
	_area.fill(-1)
	var todo: PackedInt32Array = PackedInt32Array()
	todo.resize(n)
	var next_area: int = 0
	for start: int in n:
		if _area[start] >= 0 or _slot_id[start] == 0 or _is_queue[start] == 1:
			continue
		_area[start] = next_area
		todo[0] = start
		var head: int = 0
		var tail: int = 1
		while head < tail:
			var u: int = todo[head]
			head += 1
			for k: int in 4:
				var v: int = _adj[u * 4 + k]
				if v < 0 or _area[v] >= 0 or _slot_id[v] == 0 or _is_queue[v] == 1:
					continue
				_area[v] = next_area
				todo[tail] = v
				tail += 1
		next_area += 1


## Every neighbor a walker may step to from this node toward nowhere in
## particular (wandering): linked, and not onto a queue from a path. Ascending
## id order.
func walk_options(from: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var n: PathNode = nodes.get(from)
	if n == null:
		return out
	for dir: int in 4:
		var m: PathNode = nodes.get(n.links[dir])
		if m == null:
			continue
		if n.kind != PathNode.KIND_QUEUE and m.kind == PathNode.KIND_QUEUE:
			continue
		out.insert(out.bsearch(m.id), m.id)
	return out


## Rebuilds a fixed number of requested or dirty fields. Park calls it each tick.
func rebuild_some() -> void:
	var count: int = mini(REBUILDS_PER_TICK, _todo.size())
	if count == 0:
		return
	var batch: PackedInt32Array = _todo.slice(0, count)
	_todo = _todo.slice(count)
	for dest: int in batch:
		_in_todo.erase(dest)
		if nodes.has(dest):
			_fields[dest] = _build(dest)
		else:
			_fields.erase(dest)


## Breadth first search out from the destination over the links.
func _build(dest: int) -> PackedInt32Array:
	var n: int = _slot_id.size()
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(n)
	dist.fill(UNREACHABLE)
	var start: int = _slot_of.get(dest, -1)
	if start < 0:
		return dist
	dist[start] = 0
	# Local copies share the data (packed arrays copy on write) and are
	# faster to read than members in this loop.
	var adj: PackedInt32Array = _adj
	var is_queue: PackedByteArray = _is_queue
	var frontier: PackedInt32Array = PackedInt32Array()
	frontier.resize(n)
	frontier[0] = start
	var head: int = 0
	var tail: int = 1
	while head < tail:
		var u: int = frontier[head]
		head += 1
		var next_d: int = dist[u] + 1
		# A walker on a path may step onto u only if u is not a queue or is
		# the destination itself.
		var u_closed: bool = is_queue[u] == 1 and u != start
		var base: int = u * 4
		for k: int in 4:
			var v: int = adj[base + k]
			if v < 0 or dist[v] != -1:
				continue
			if u_closed and is_queue[v] == 0:
				continue
			dist[v] = next_d
			frontier[tail] = v
			tail += 1
	return dist


# Saving -------------------------------------------------------------------


## Whole numbers kept per node in pack(): id, x, y, z, slope, kind, litter,
## vomit, paid, day, scen.
const PACK_INTS: int = 11


## The graph as copies a save thread can read while the park goes on:
## dict_from_pack() turns them into what to_dict() writes. Main thread.
func pack() -> Dictionary:
	var count: int = ids.size()
	var ints: PackedInt64Array = PackedInt64Array()
	ints.resize(count * PACK_INTS)
	var styles: PackedStringArray = PackedStringArray()
	styles.resize(count)
	var links: PackedInt32Array = PackedInt32Array()
	var items: PackedStringArray = PackedStringArray()
	var item_paid: PackedInt32Array = PackedInt32Array()
	var item_day: PackedInt32Array = PackedInt32Array()
	var item_fill: PackedInt32Array = PackedInt32Array()
	var item_broken: PackedByteArray = PackedByteArray()
	for i: int in count:
		var n: PathNode = nodes[ids[i]]
		var at: int = i * PACK_INTS
		ints[at] = n.id
		ints[at + 1] = n.tile.x
		ints[at + 2] = n.tile.y
		ints[at + 3] = n.z
		ints[at + 4] = n.slope
		ints[at + 5] = n.kind
		ints[at + 6] = n.litter
		ints[at + 7] = n.vomit
		ints[at + 8] = n.paid
		ints[at + 9] = n.built_day
		ints[at + 10] = 1 if n.by_scenario else 0
		styles[i] = n.style
		links.append_array(n.links)
		items.append_array(n.items)
		item_paid.append_array(n.item_paid)
		item_day.append_array(n.item_day)
		item_fill.append_array(n.item_fill)
		item_broken.append_array(n.item_broken)
	# Clean fields are rebuilt on load from the graph, which gives the same
	# values. A dirty field still in use cannot be rebuilt, so it is saved as
	# id and distance pairs for the nodes it reaches.
	var built: Array = _fields.keys()
	built.sort()
	var stale: Array = []
	for dest: int in built:
		if not _in_todo.has(dest):
			continue
		var pairs: Array = []
		var field: PackedInt32Array = _fields[dest]
		for id: int in ids:
			var slot: int = _slot_of[id]
			if slot < field.size() and field[slot] >= 0:
				pairs.append(id)
				pairs.append(field[slot])
		stale.append([dest, pairs])
	return {
		"next_id": next_id, "version": version, "ints": ints, "styles": styles,
		"links": links, "items": items, "item_paid": item_paid, "item_day": item_day,
		"item_fill": item_fill, "item_broken": item_broken,
		"fields": built, "todo": Array(_todo), "stale": stale,
	}


## What to_dict() writes, made from pack(). It reads nothing else, so a save
## thread may call it. Every per-edge list has 4 entries per node.
static func dict_from_pack(p: Dictionary) -> Dictionary:
	var ints: PackedInt64Array = p["ints"]
	var styles: PackedStringArray = p["styles"]
	var links: PackedInt32Array = p["links"]
	var items: PackedStringArray = p["items"]
	var item_paid: PackedInt32Array = p["item_paid"]
	var item_day: PackedInt32Array = p["item_day"]
	var item_fill: PackedInt32Array = p["item_fill"]
	var item_broken: PackedByteArray = p["item_broken"]
	var out_nodes: Array = []
	for i: int in styles.size():
		var at: int = i * PACK_INTS
		var a: int = i * 4
		out_nodes.append({
			"id": ints[at], "x": ints[at + 1], "y": ints[at + 2], "z": ints[at + 3], "slope": ints[at + 4],
			"kind": ints[at + 5], "style": styles[i], "links": Array(links.slice(a, a + 4)),
			"items": Array(items.slice(a, a + 4)), "item_paid": Array(item_paid.slice(a, a + 4)),
			"item_day": Array(item_day.slice(a, a + 4)), "item_fill": Array(item_fill.slice(a, a + 4)),
			"item_broken": Array(item_broken.slice(a, a + 4)),
			"litter": ints[at + 6], "vomit": ints[at + 7], "paid": ints[at + 8],
			"day": ints[at + 9], "scen": ints[at + 10] == 1,
		})
	return {
		"next_id": p["next_id"], "version": p["version"], "nodes": out_nodes,
		"fields": p["fields"], "todo": p["todo"], "stale": p["stale"],
	}


func to_dict() -> Dictionary:
	return dict_from_pack(pack())


## Reads what to_dict() wrote. Bad nodes and links are dropped. False when the
## shape is wrong. width and height bound the tiles.
func from_dict(data: Dictionary, width: int, height: int) -> bool:
	nodes.clear()
	ids = PackedInt32Array()
	_by_tile.clear()
	_slot_of.clear()
	_slot_id = PackedInt32Array()
	_adj = PackedInt32Array()
	_is_queue = PackedByteArray()
	_fields.clear()
	_todo = PackedInt32Array()
	_in_todo.clear()
	_area_version = -1
	next_id = 1
	var list: Array = data.get("nodes") if data.get("nodes") is Array else []
	if list.size() > MAX_NODES:
		return false
	var wanted_links: Dictionary[int, PackedInt32Array] = {}
	for entry: Variant in list:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry
		if not (CommandInput.has_int(d, "id", 1, 2147483647)
				and CommandInput.has_int(d, "x", 0, width - 1)
				and CommandInput.has_int(d, "y", 0, height - 1)
				and CommandInput.has_int(d, "z", 0, World.MAX_HEIGHT)
				and CommandInput.has_int(d, "slope", -1, 3)
				and CommandInput.has_int(d, "kind", 0, 2)):
			continue
		var id: int = int(d["id"])
		if nodes.has(id):
			continue
		var n: PathNode = PathNode.new()
		n.id = id
		n.tile = Vector2i(int(d["x"]), int(d["y"]))
		n.z = int(d["z"])
		n.slope = int(d["slope"])
		n.kind = int(d["kind"])
		n.style = CommandInput.get_string(d, "style", "paved").left(32)
		n.litter = CommandInput.get_int(d, "litter", 0, PathNode.MAX_LITTER)
		n.vomit = CommandInput.get_int(d, "vomit", 0, PathNode.MAX_VOMIT)
		n.paid = CommandInput.get_int(d, "paid", 0, 1000000000)
		n.built_day = CommandInput.get_int(d, "day", -1000000, 100000000)
		n.by_scenario = CommandInput.get_bool(d, "scen")
		var items: Array = CommandInput.get_array(d, "items", 4)
		var item_paid: Array = CommandInput.get_array(d, "item_paid", 4)
		var item_day: Array = CommandInput.get_array(d, "item_day", 4)
		var item_fill: Array = CommandInput.get_array(d, "item_fill", 4)
		# Format 2 and older saves have no broken flags: every item works.
		var item_broken: Array = CommandInput.get_array(d, "item_broken", 4)
		for k: int in 4:
			if k < items.size() and items[k] is String:
				n.items[k] = (items[k] as String).left(64)
			if k < item_paid.size() and CommandInput.is_int(item_paid[k], 0, 1000000000):
				n.item_paid[k] = int(item_paid[k])
			if k < item_day.size() and CommandInput.is_int(item_day[k], -1000000, 100000000):
				n.item_day[k] = int(item_day[k])
			if k < item_fill.size() and CommandInput.is_int(item_fill[k], 0, 1000):
				n.item_fill[k] = int(item_fill[k])
			if k < item_broken.size() and CommandInput.is_int(item_broken[k], 0, 1) and n.items[k] != "":
				n.item_broken[k] = int(item_broken[k])
		var links: Array = CommandInput.get_array(d, "links", 4)
		var want: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
		for k: int in mini(4, links.size()):
			if CommandInput.is_int(links[k], 0, 2147483647):
				want[k] = int(links[k])
		wanted_links[id] = want
		nodes[id] = n
	# Slots packed in id order.
	var sorted_ids: Array = nodes.keys()
	sorted_ids.sort()
	for id: int in sorted_ids:
		var n: PathNode = nodes[id]
		ids.append(id)
		var tile_list: PackedInt32Array = _by_tile.get(n.tile, PackedInt32Array())
		var at: int = 0
		while at < tile_list.size() and nodes[tile_list[at]].z <= n.z:
			at += 1
		tile_list.insert(at, id)
		_by_tile[n.tile] = tile_list
		_add_slot(n)
		next_id = maxi(next_id, id + 1)
	# A link stays only if both ends name each other across a matching edge.
	for id: int in ids:
		var n: PathNode = nodes[id]
		var want: PackedInt32Array = wanted_links[id]
		for dir: int in 4:
			var other: int = want[dir]
			if other == 0 or not nodes.has(other):
				continue
			var m: PathNode = nodes[other]
			if wanted_links[other][(dir + 2) % 4] != id or facing(n, dir) != m:
				continue
			_set_link(n, dir, other)
	if CommandInput.has_int(data, "next_id", 1, 2147483647):
		next_id = maxi(next_id, int(data["next_id"]))
	version = CommandInput.get_int(data, "version", 0, 2147483647)
	# Fields: clean ones are rebuilt here, stale ones read back.
	var stale_of: Dictionary[int, Array] = {}
	for entry: Variant in CommandInput.get_array(data, "stale", MAX_FIELDS):
		if entry is Array and (entry as Array).size() == 2 and CommandInput.is_int(entry[0], 1, 2147483647) and entry[1] is Array:
			stale_of[int(entry[0])] = entry[1]
	var todo: Array = CommandInput.get_array(data, "todo", MAX_FIELDS)
	for v: Variant in todo:
		if CommandInput.is_int(v, 1, 2147483647):
			_queue_field(int(v))
	for v: Variant in CommandInput.get_array(data, "fields", MAX_FIELDS):
		if not CommandInput.is_int(v, 1, 2147483647):
			continue
		var dest: int = int(v)
		if not nodes.has(dest) or _fields.has(dest):
			continue
		if _in_todo.has(dest):
			var field: PackedInt32Array = PackedInt32Array()
			field.resize(_slot_id.size())
			field.fill(UNREACHABLE)
			var pairs: Array = stale_of.get(dest, [])
			var i: int = 0
			while i + 1 < pairs.size():
				if CommandInput.is_int(pairs[i], 1, 2147483647) and CommandInput.is_int(pairs[i + 1], 0, MAX_NODES):
					var slot: int = _slot_of.get(int(pairs[i]), -1)
					if slot >= 0:
						field[slot] = int(pairs[i + 1])
				i += 2
			_fields[dest] = field
		else:
			_fields[dest] = _build(dest)
	return true
