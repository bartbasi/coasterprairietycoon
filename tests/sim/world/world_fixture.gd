# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Small parks for the world, core and save tests. Not a test file.

const SIZE: int = 20
const GROUND: int = 10


static func library() -> DefLibrary:
	var lib: DefLibrary = DefLibrary.new()
	lib.scenery["bench"] = _item("bench", "Bench", "path_item", "bench", 6000, 1, 1)
	lib.scenery["litter_bin"] = _item("litter_bin", "Litter Bin", "path_item", "bin", 5000, 0, 1)
	lib.scenery["queue_screen"] = _item("queue_screen", "Queue Screen", "path_item", "screen", 30000, 0, 3)
	lib.scenery["tree_oak"] = _item("tree_oak", "Oak", "scenery", "", 4000, 4, 8)
	lib.scenery["fountain_large"] = _item("fountain_large", "Large Fountain", "scenery", "", 150000, 12, 4)
	lib.scenery["fountain_large"].model_params = {"size": "2x2"}
	lib.scenery["lily_pads"] = _item("lily_pads", "Lily Pads", "scenery", "", 1500, 2, 1)
	lib.scenery["lily_pads"].model_params = {"piece": "water", "size": "Q"}
	return lib


static func _item(id: String, name: String, kind: String, role: String, cost: int, value: int, clearance: int) -> SceneryDef:
	var d: SceneryDef = SceneryDef.new()
	d.id = id
	d.name = name
	d.kind = kind
	d.role = role
	d.build_cost = cost
	d.value = value
	d.clearance = clearance
	return d


## A flat 20 by 20 map at 10 m, all owned, with $100,000.
static func park(seed_value: int = 7) -> Park:
	var p: Park = Park.new(library(), seed_value)
	p.world.setup(SIZE, SIZE, GROUND)
	p.world.set_owned_rect(Rect2i(0, 0, SIZE, SIZE), true)
	p.finance.add(p, "L01", 10000000)
	return p


## A path stroke along tiles at one height, flat.
static func stroke(tiles: Array, z: int = GROUND) -> Array:
	var out: Array = []
	for t: Vector2i in tiles:
		out.append([t.x, t.y, z, -1])
	return out


static func row(y: int, x0: int, x1: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in range(x0, x1 + 1):
		out.append(Vector2i(x, y))
	return out


static func node_at(p: Park, tile: Vector2i) -> PathNode:
	var list: Array[PathNode] = p.world.paths.nodes_at(tile)
	return list[0] if not list.is_empty() else null


## Runs the rebuild step until no field is waiting.
static func settle(p: Park) -> void:
	for i: int in 1000:
		p.world.paths.rebuild_some()


## Adds a gate at (10, 18) facing south like the scenario does: the gate
## element on 3 tiles, a road below it, the gate path piece, and a park path
## going north from it. Returns the gate node id.
static func add_gate(p: Park) -> int:
	var w: World = p.world
	var gate: Vector2i = Vector2i(10, 18)
	w.gate_tile = gate
	w.gate_dir = 2
	for x: int in [9, 10, 11]:
		w.add_element(Vector2i(x, 18), World.EL_GATE, 1, GROUND, GROUND + 6)
	var order: PackedInt32Array = PackedInt32Array()
	order.append(w.add_path(Vector2i(10, 19), GROUND, -1, PathNode.KIND_ROAD, "road").id)
	w.arrival_node = order[0]
	var gate_node: PathNode = w.add_path(gate, GROUND, -1, PathNode.KIND_PATH, "paved")
	gate_node.by_scenario = true
	gate_node.paid = 1200
	w.gate_node = gate_node.id
	order.append(gate_node.id)
	order.append(w.add_path(Vector2i(10, 17), GROUND, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(order)
	return gate_node.id
