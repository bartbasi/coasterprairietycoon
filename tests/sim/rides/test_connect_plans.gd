# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## One tap joins a ride to the paths whenever a way exists (RideLink.plan).
## 200 small random parks, seeds fixed: hills, water, trees, loose pieces of
## path, a carousel with its gates placed, moved or missing. Wherever a slow
## full search finds a way out for both gates, the plan must find one too,
## and building it must join the ride. A plan stays under 50 ms.
##
## The full search here is written on its own: a max flow over the tiles,
## each tile used once, flat at the gates' height, with no limit on length.
## It tries every pair of gate spots when a gate may be placed or moved.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

const PARKS: int = 200
const SIZE: int = 20
const BASE: int = 4
const MS_LIMIT: float = 50.0

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fixture.library()
	return _lib


## A random park: the gate at the bottom, a main path north, a branch or two,
## hills, a pond, trees and some loose pieces. Returns [park, ride] or [].
func _random_park(seed_value: int) -> Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var p: Park = Park.new(_defs(), seed_value)
	var w: World = p.world
	w.setup(SIZE, SIZE, BASE)
	w.set_owned_rect(Rect2i(0, 0, SIZE, SIZE), true)
	p.finance.add(p, "L01", 5000000)
	# Hills: a few raised blocks of corners.
	for h: int in rng.randi_range(0, 3):
		var c: Vector2i = Vector2i(rng.randi_range(1, SIZE - 2), rng.randi_range(1, SIZE - 6))
		var r: int = rng.randi_range(1, 2)
		var up: int = rng.randi_range(1, 4)
		for y: int in range(c.y - r, c.y + r + 1):
			for x: int in range(c.x - r, c.x + r + 1):
				w.set_corner(x, y, BASE + up)
	# A pond.
	if rng.randi_range(0, 2) == 0:
		var c: Vector2i = Vector2i(rng.randi_range(2, SIZE - 3), rng.randi_range(2, SIZE - 6))
		for y: int in range(c.y - 1, c.y + 2):
			for x: int in range(c.x - rng.randi_range(0, 2), c.x + 2):
				var t: Vector2i = Vector2i(x, y)
				if w.in_map(t) and w.tile_low(t) == BASE and w.tile_top(t) == BASE:
					w.set_water(t, BASE + 1)
	# The gate and the main path.
	var gx: int = rng.randi_range(4, SIZE - 5)
	var order: PackedInt32Array = PackedInt32Array()
	var gate: PathNode = w.add_path(Vector2i(gx, SIZE - 1), BASE, -1, PathNode.KIND_PATH, "paved")
	w.gate_node = gate.id
	w.gate_tile = gate.tile
	w.gate_dir = 2
	order.append(gate.id)
	var top: int = rng.randi_range(4, SIZE - 4)
	for y: int in range(SIZE - 2, top, -1):
		var t: Vector2i = Vector2i(gx, y)
		if not _free_flat(w, t):
			break
		order.append(w.add_path(t, BASE, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(order)
	# A branch.
	for b: int in rng.randi_range(0, 2):
		var y: int = rng.randi_range(top + 1, SIZE - 3)
		var dir: int = 1 if rng.randi_range(0, 1) == 0 else -1
		var line: PackedInt32Array = PackedInt32Array([Fixture.node_at(p, Vector2i(gx, y))])
		if line[0] == 0:
			continue
		for k: int in range(1, rng.randi_range(2, 8)):
			var t: Vector2i = Vector2i(gx + dir * k, y)
			if not w.in_map(t) or not _free_flat(w, t):
				break
			line.append(w.add_path(t, BASE, -1, PathNode.KIND_PATH, "paved").id)
		w.link_paths(line)
	# The ride.
	var ride: Ride = null
	for attempt: int in 30:
		var at: Vector2i = Vector2i(rng.randi_range(1, SIZE - 4), rng.randi_range(1, SIZE - 6))
		var placed: CommandResult = p.execute(RideArea.ride_place("carousel", at.x, at.y, 0))
		if placed.ok:
			ride = p.rides.ride(int(placed.data["id"]))
			break
	if ride == null:
		return []
	# Trees and loose pieces of path or queue.
	for k: int in rng.randi_range(0, 14):
		var t: Vector2i = Vector2i(rng.randi_range(0, SIZE - 1), rng.randi_range(0, SIZE - 2))
		if _free_flat(w, t) and w.element_blocker(t, w.tile_low(t), w.tile_top(t) + 8).is_empty():
			w.add_scenery("tree_test", t, 1, 0, w.tile_low(t), w.tile_low(t) + 12, 0, 0, 0, false)
	for k: int in rng.randi_range(0, 4):
		var t: Vector2i = Vector2i(rng.randi_range(0, SIZE - 1), rng.randi_range(0, SIZE - 2))
		if _free_flat(w, t) and w.element_blocker(t, w.tile_low(t), w.tile_top(t) + 8).is_empty():
			var kind: int = PathNode.KIND_QUEUE if rng.randi_range(0, 2) == 0 else PathNode.KIND_PATH
			# Linked to what it touches, as a piece the player laid would be.
			w.link_paths(PackedInt32Array([w.add_path(t, w.tile_low(t), -1, kind, "paved").id]))
	# Gates: both, one or none placed, on random free sides.
	var want: int = rng.randi_range(0, 3)
	var spots: Array = _gate_spots(p, ride)
	var used: Array[Vector2i] = []
	for which: String in ["entrance", "exit"]:
		if want == 0 or (want == 1 and which == "exit"):
			continue
		for tries: int in 12:
			if spots.is_empty():
				break
			var s: Array = spots[rng.randi_range(0, spots.size() - 1)]
			var tile: Vector2i = s[0]
			if used.has(tile) or used.has(tile + World.DIRS[int(s[1])]):
				continue
			if p.execute(RideArea.ride_gate(ride.id, which, tile.x, tile.y, int(s[1]))).ok:
				used.append(tile)
				used.append(tile + World.DIRS[int(s[1])])
				break
	return [p, ride]


func _free_flat(w: World, t: Vector2i) -> bool:
	return w.in_map(t) and w.tile_low(t) == BASE and w.tile_top(t) == BASE and not w.is_water(t) and not w.has_elements(t)


## Every [tile, dir] beside the ride's body.
func _gate_spots(p: Park, ride: Ride) -> Array:
	var out: Array = []
	var body: Array[Vector2i] = ride.body_tiles()
	for b: Vector2i in body:
		for d: int in 4:
			var t: Vector2i = b + World.DIRS[d]
			if not body.has(t) and p.world.in_map(t):
				out.append([t, d])
	return out


## The slow full search: can both gates get out at once, flat at height z,
## each tile used once? A plain augmenting path max flow on split tiles.
func _both_get_out(p: Park, starts: Array[Vector2i], gates: Array[Vector2i], z: int, loose: Dictionary[int, bool], home: Dictionary[int, bool]) -> bool:
	var w: World = p.world
	var n: int = SIZE * SIZE
	var cap: Dictionary[Vector2i, int] = {}
	var adj: Dictionary[int, PackedInt32Array] = {}
	var add: Callable = func(a: int, b: int) -> void:
		cap[Vector2i(a, b)] = cap.get(Vector2i(a, b), 0) + 1
		if not cap.has(Vector2i(b, a)):
			cap[Vector2i(b, a)] = 0
		var la: PackedInt32Array = adj.get(a, PackedInt32Array())
		la.append(b)
		adj[a] = la
		var lb: PackedInt32Array = adj.get(b, PackedInt32Array())
		lb.append(a)
		adj[b] = lb
	var source: int = 2 * n
	var sink: int = 2 * n + 1
	var ok: PackedByteArray = PackedByteArray()
	ok.resize(n)
	for i: int in n:
		var t: Vector2i = Vector2i(i % SIZE, i / SIZE)
		if not starts.has(t) and (_gate_tile(p, t) or gates.has(t)):
			continue
		if WorldArea.ground_error(w, t, z, -1) != "" or w.deck_elevation(t, z, -1) > RideLink.MAX_LIFT:
			continue
		var b: Dictionary = w.element_blocker(t, z, z + PathNode.CLEARANCE)
		if not b.is_empty():
			if int(b.get("kind", -1)) != World.EL_PATH or not loose.has(int(b["id"])):
				continue
			if not w.element_blocker(t, z, z + PathNode.CLEARANCE, World.EL_PATH, int(b["id"])).is_empty():
				continue
		ok[i] = 1
	for s: Vector2i in starts:
		if ok[s.y * SIZE + s.x] == 0:
			return false
		add.call(source, 2 * (s.y * SIZE + s.x))
	for i: int in n:
		if ok[i] == 0:
			continue
		add.call(2 * i, 2 * i + 1)
		var t: Vector2i = Vector2i(i % SIZE, i / SIZE)
		for d: int in 4:
			var m: Vector2i = t + World.DIRS[d]
			var node: PathNode = w.paths.node_at_edge(m, (d + 2) % 4, z)
			if node != null and node.kind == PathNode.KIND_PATH and home.has(node.id):
				add.call(2 * i + 1, sink)
				break
		for d: int in 4:
			var m: Vector2i = t + World.DIRS[d]
			if w.in_map(m) and ok[m.y * SIZE + m.x] == 1:
				add.call(2 * i + 1, 2 * (m.y * SIZE + m.x))
	var flow: int = 0
	while flow < starts.size():
		var prev: Dictionary[int, int] = {source: source}
		var todo: Array[int] = [source]
		while not todo.is_empty() and not prev.has(sink):
			var u: int = todo.pop_front()
			for v: int in adj.get(u, PackedInt32Array()):
				if not prev.has(v) and cap[Vector2i(u, v)] > 0:
					prev[v] = u
					todo.append(v)
		if not prev.has(sink):
			return false
		var v: int = sink
		while v != source:
			var u: int = prev[v]
			cap[Vector2i(u, v)] -= 1
			cap[Vector2i(v, u)] += 1
			v = u
		flow += 1
	return true


func _gate_tile(p: Park, t: Vector2i) -> bool:
	for e: Dictionary in p.world.elements_at(t):
		if int(e.get("kind", -1)) == World.EL_GATE or int(e.get("kind", -1)) == World.EL_RIDE:
			return true
	return false


## The full search over the gates a tap may use: as they stand when both are
## placed, else (or when they have no way) every free pair of spots.
func _any_way(p: Park, ride: Ride) -> bool:
	var home: Dictionary[int, bool] = _home(p)
	var loose: Dictionary[int, bool] = _loose(p, home)
	var z: int = ride.base_z
	if ride.entrance.x >= 0 and ride.exit.x >= 0:
		if _both_get_out(p, [ride.entrance + World.DIRS[ride.entrance_dir], ride.exit + World.DIRS[ride.exit_dir]] as Array[Vector2i], [ride.entrance, ride.exit] as Array[Vector2i], z, loose, home):
			return true
	var e_spots: Array = _free_spots(p, ride, "entrance")
	var x_spots: Array = _free_spots(p, ride, "exit")
	for a: Array in e_spots:
		for b: Array in x_spots:
			var af: Vector2i = (a[0] as Vector2i) + World.DIRS[int(a[1])]
			var bf: Vector2i = (b[0] as Vector2i) + World.DIRS[int(b[1])]
			if a[0] == b[0] or af == bf or af == b[0] or bf == a[0]:
				continue
			if _both_get_out(p, [af, bf] as Array[Vector2i], [a[0], b[0]] as Array[Vector2i], z, loose, home):
				return true
	return false


## Path pieces that lead to the park gate, worked out here on their own: the
## gate's piece and every path piece linked to it through path pieces.
func _home(p: Park) -> Dictionary[int, bool]:
	var g: PathGraph = p.world.paths
	var out: Dictionary[int, bool] = {p.world.gate_node: true}
	var todo: Array[int] = [p.world.gate_node]
	while not todo.is_empty():
		var n: PathNode = g.node(todo.pop_back())
		for dir: int in 4:
			var m: PathNode = g.node(n.links[dir])
			if m != null and m.kind == PathNode.KIND_PATH and not out.has(m.id):
				out[m.id] = true
				todo.append(m.id)
	return out


## Every other piece may be taken up, but for a queue piece joined to a path
## that leads home (a line someone started): these parks hold one ride, no
## stalls and no path items.
func _loose(p: Park, home: Dictionary[int, bool]) -> Dictionary[int, bool]:
	var out: Dictionary[int, bool] = {}
	var g: PathGraph = p.world.paths
	for id: int in g.ids:
		if home.has(id):
			continue
		var n: PathNode = g.node(id)
		var started: bool = false
		if n.kind == PathNode.KIND_QUEUE:
			for dir: int in 4:
				if home.has(n.links[dir]):
					started = true
		if not started:
			out[id] = true
	return out


func _free_spots(p: Park, ride: Ride, which: String) -> Array:
	var out: Array = []
	for s: Array in _gate_spots(p, ride):
		var t: Vector2i = s[0]
		if p.check(RideArea.ride_gate(ride.id, which, t.x, t.y, int(s[1]))).ok:
			out.append(s)
	var now: Vector2i = ride.entrance if which == "entrance" else ride.exit
	if now.x >= 0:
		out.append([now, ride.entrance_dir if which == "entrance" else ride.exit_dir])
	return out


func test_one_tap_joins_every_ride_that_has_a_way() -> void:
	var tested: int = 0
	var with_way: int = 0
	var joined: int = 0
	var slowest: float = 0.0
	var total_ms: float = 0.0
	var misses: PackedStringArray = PackedStringArray()
	var slow: Array = []
	for i: int in PARKS:
		var made_park: Array = _random_park(9000 + i)
		if made_park.is_empty():
			continue
		var p: Park = made_park[0]
		var ride: Ride = made_park[1]
		tested += 1
		var exists: bool = _any_way(p, ride)
		var t0: int = Time.get_ticks_usec()
		var made: Dictionary = RideLink.plan(p, ride.id)
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		slowest = maxf(slowest, ms)
		slow.append([ms, 9000 + i])
		total_ms += ms
		if not exists:
			continue
		with_way += 1
		if not bool(made["ok"]):
			misses.append("park %d: %s" % [9000 + i, made["text"]])
			continue
		var refused: String = ""
		for c: Dictionary in made["commands"]:
			var r: CommandResult = p.execute(c)
			if not r.ok:
				refused += "%s %s; " % [c.get("type", ""), r.error]
		var left: String = RideLink.problem(p, ride)
		if refused.is_empty() and left.is_empty() and p.execute(RideArea.ride_open(ride.id)).ok:
			joined += 1
		else:
			misses.append("park %d: built but '%s' refused '%s' (%s)" % [9000 + i, left, refused, made["note"]])
	print("    %d parks, %d with a way, %d joined with one tap; plans %.1f ms on average, %.1f ms at most" % [tested, with_way, joined, total_ms / maxf(1.0, tested), slowest])
	slow.sort()
	slow.reverse()
	print("    slowest: %s" % str(slow.slice(0, 6)))
	assert_true(tested >= 150, "enough parks: %d" % tested)
	assert_true(with_way >= 100, "enough parks with a way: %d" % with_way)
	assert_eq(misses.size(), 0, " | ".join(misses))
	assert_true(total_ms / maxf(1.0, tested) < MS_LIMIT, "under %.0f ms a plan on average" % MS_LIMIT)


## What a park holds, for telling whether an undo put it back: every path
## piece with its links as directions, the ride's gates and state, the
## scenery and the cash. Ids and news are left out.
func _content(p: Park) -> String:
	var g: PathGraph = p.world.paths
	var lines: PackedStringArray = PackedStringArray()
	for id: int in g.ids:
		var n: PathNode = g.node(id)
		var links: String = ""
		for dir: int in 4:
			links += "1" if g.node(n.links[dir]) != null else "0"
		lines.append("path %s %d %d %d %s %s %s" % [n.tile, n.z, n.slope, n.kind, n.style, links, ",".join(n.items)])
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		lines.append("ride %s %d %s %d %s %d %d" % [r.tile, r.state, r.entrance, r.entrance_dir, r.exit, r.exit_dir, r.def.build_cost])
	for id: int in p.world.scenery_ids:
		var e: Dictionary = p.world.scenery[id]
		lines.append("scenery %s %s" % [e.get("def", ""), e.get("tile", Vector2i(-1, -1))])
	lines.append("cash %d" % p.finance.cash)
	lines.sort()
	return "\n".join(lines)


## The lines of two contents that differ, both ways.
func _diff(a: String, b: String) -> String:
	var la: PackedStringArray = a.split("\n")
	var lb: PackedStringArray = b.split("\n")
	var out: PackedStringArray = PackedStringArray()
	for line: String in la:
		if not lb.has(line):
			out.append("- " + line)
	for line: String in lb:
		if not la.has(line):
			out.append("+ " + line)
	return ", ".join(out)


## Review M1 and H1, over the same 200 parks: the tap pays exactly the price
## shown, exactly that much cash is enough and a cent less changes nothing,
## and Undo puts the park and the cash back as they were, after which the
## tap joins the ride again. The Undo runs with the park at minus $898
## (fix check H-a): it still works whole and brings back the price.
func test_the_price_is_paid_to_the_cent_and_undo_puts_it_all_back() -> void:
	var checked: int = 0
	var priced: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for i: int in PARKS:
		var made_park: Array = _random_park(9000 + i)
		if made_park.is_empty():
			continue
		var p: Park = made_park[0]
		var ride: Ride = made_park[1]
		var made: Dictionary = RideLink.plan(p, ride.id)
		if not bool(made["ok"]) or (made["commands"] as Array).is_empty():
			continue
		checked += 1
		var cost: int = int(made["cost"])
		var rig: Variant = Rig.new(p)
		var host: ToolHost = rig.host
		var before: String = _content(p)
		if cost > 0:
			priced += 1
			var extra: int = p.finance.cash - cost
			# One cent short: nothing happens.
			p.finance.add(p, "L01", -extra - 1)
			var short: String = _content(p)
			if host.connect_ride(ride.id).is_empty() or _content(p) != short:
				problems.append("park %d: a cent short still built" % (9000 + i))
			# Exactly the price: it all happens, and the cash is gone.
			p.finance.add(p, "L01", 1)
			before = _content(p)
		var cash: int = p.finance.cash
		var why: String = host.connect_ride(ride.id)
		if not why.is_empty():
			problems.append("park %d: the tap said '%s'" % [9000 + i, why])
		elif cash - p.finance.cash != cost:
			problems.append("park %d: shown %d, paid %d" % [9000 + i, cost, cash - p.finance.cash])
		elif not RideLink.problem(p, ride).is_empty():
			problems.append("park %d: not joined" % (9000 + i))
		# Undo with the park in the red (review 2026-12-24 fix check, H-a):
		# an undo that brings money back is not a purchase.
		var red: int = -89800 - p.finance.cash
		p.finance.add(p, "L01", red)
		var tip: String = host.undo_text()
		if cost > 0 and not tip.ends_with("(refund %s)" % ToolText.money(cost)):
			problems.append("park %d: the tooltip said '%s', the undo gives %s" % [9000 + i, tip, ToolText.money(cost)])
		host.undo()
		if p.finance.cash != -89800 + cost:
			problems.append("park %d: undo in the red gave back %d, not %d (%s)" % [9000 + i, p.finance.cash + 89800, cost, rig.notices[rig.notices.size() - 1]])
		p.finance.add(p, "L01", -red)
		if _content(p) != before:
			problems.append("park %d: undo did not put it back: %s" % [9000 + i, _diff(before, _content(p))])
		elif host.can_undo():
			problems.append("park %d: the undo entry is still there" % (9000 + i))
		elif p.finance.cash >= cost and not host.connect_ride(ride.id).is_empty():
			problems.append("park %d: no second tap after the undo" % (9000 + i))
		rig.free_all()
	print("    %d parks checked, %d with a price" % [checked, priced])
	assert_true(checked >= 150, "enough parks: %d" % checked)
	assert_eq(problems.size(), 0, " | ".join(problems))
