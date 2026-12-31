# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Small hand-built parks for the guest and staff tests.
##
## The map is 24 by 24, flat at 0, all owned. A road runs north from (12, 23)
## to (12, 21), the gate node is (12, 20), and a path runs on north to
## (12, 8). A cross path runs along y = 14 from x = 4 to x = 20.

const ROAD: Array[Vector2i] = [Vector2i(12, 23), Vector2i(12, 22), Vector2i(12, 21)]
const GATE: Vector2i = Vector2i(12, 20)



static func library() -> DefLibrary:
	return DefLoader.new().load_all()


static func make_park(seed_value: int = 7) -> Park:
	var park: Park = Park.new(library(), seed_value)
	var w: World = park.world
	w.setup(24, 24, 0)
	w.set_owned_rect(Rect2i(0, 0, 24, 24), true)
	var order: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in ROAD:
		order.append(w.add_path(t, 0, -1, PathNode.KIND_ROAD, "road").id)
	w.arrival_node = order[0]
	var gate: PathNode = w.add_path(GATE, 0, -1, PathNode.KIND_PATH, "paved")
	w.gate_node = gate.id
	w.gate_tile = GATE
	w.gate_dir = 2
	order.append(gate.id)
	for y: int in range(19, 7, -1):
		order.append(w.add_path(Vector2i(12, y), 0, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(order)
	var cross: PackedInt32Array = PackedInt32Array()
	for x: int in range(4, 21):
		if x == 12:
			continue
		cross.append(w.add_path(Vector2i(x, 14), 0, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(cross)
	park.finance.add(park, "L01", 5000000)
	park.scenario.park_open = true
	return park


## The path node on a tile, or 0.
static func node_at(park: Park, tile: Vector2i) -> int:
	var list: Array[PathNode] = park.world.paths.nodes_at(tile)
	return list[0].id if not list.is_empty() else 0


## Builds the route fields a test needs before it starts.
static func build_fields(park: Park, destinations: Array) -> void:
	for d: int in destinations:
		park.world.paths.request(d)
	for i: int in 200:
		park.world.paths.rebuild_some()


## A guest standing inside the park on a node, wandering, with no wake.
static func guest_on(park: Park, tile: Vector2i) -> Guest:
	var store: GuestStore = park.guests
	var g: Guest = Guest.new()
	g.id = store.next_id
	store.next_id += 1
	g.name = "Test G."
	g.cash = 10000
	g.happiness = 700000
	g.inside = true
	g.state = Guest.State.WANDERING
	g.node = node_at(park, tile)
	g.from_node = g.node
	var pos: Vector3 = park.world.paths.node(g.node).center()
	g.seg_a = pos
	g.seg_b = pos
	g.arrived_tick = park.clock.tick
	g.decide_tick = park.clock.tick + 100000
	store._add(g)
	store.in_park += 1
	store._refresh_caches(park)
	store._crowd_set(park, g)
	return g


static func run(park: Park, ticks: int) -> void:
	for i: int in ticks:
		park.tick()
