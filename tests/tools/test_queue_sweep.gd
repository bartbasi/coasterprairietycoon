# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Trying to break connecting a queue by finger (Bart, 2026-12-23: "I cannot
## connect the queues to the paths"). test_queue_connect.gd sweeps straight
## drags. This file sweeps what a real finger adds: wobbles, hooks where it
## lands and lifts, strokes that stop short or run past, sloped land, things
## in the way, a front step that is a path already, two strokes, and the
## plain path tool. Every stroke either joins, or leaves a message on screen
## that says what is missing and what to do.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
## What a player can't act on. A refusal must say more than these.
const VAGUE: Array[String] = ["That's already built.", "There's already a path there.", "Something is already there.", ""]

static var _defs: DefLibrary
var park: Park
var rig: Variant
var host: ToolHost
var ride: Ride
## Set by _ride_at: the entrance, its front step, the way out of it and the
## way along the path.
var gate: Vector2i
var front: Vector2i
var d: Vector2i
var side: Vector2i
var middle: Vector2i
## Per kind of stroke: [tried, joined, refused with a good message, wrong].
var tally: Dictionary[String, Array] = {}
var wrong: PackedStringArray = PackedStringArray()


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()
		var def: RideDef = RideDef.new()
		def.id = "sweep_spinner"
		def.name = "Spinner"
		def.kind = "flat"
		def.footprint = Vector2i(3, 3)
		def.clearance = 8
		def.build_cost = 300_000
		_defs.rides["sweep_spinner"] = def
	_fresh()


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


func _fresh() -> void:
	if rig != null:
		rig.free_all()
	park = Park.new(_defs, 5)
	park.world.setup(40, 40, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 40, 40), true)
	park.finance.cash = 50_000_000
	rig = Rig.new(park)
	host = rig.host


## Shapes the land, then places a 3 by 3 ride at (18, 18) with its entrance on
## side dir (along 0..2 picks the tile of that side), the exit opposite, and a
## path across the way out, gap tiles past the front step. land: "flat",
## "up" (the path's side one step higher, the front step a slope), "down"
## (one step lower), "ride1" or "ride2" (the ride one or two steps above the
## ground the path is on).
func _ride_at(dir: int, along: int, gap: int, land: String = "flat") -> void:
	d = World.DIRS[dir]
	side = Vector2i(absi(d.y), absi(d.x))
	middle = Vector2i(19, 19)
	gate = middle + d * 2 + side * (along - 1)
	front = gate + d
	_shape(land)
	assert_true(park.execute(RideArea.ride_place("sweep_spinner", 18, 18, 0)).ok, "ride")
	ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	var out_dir: int = (dir + 2) % 4
	var exit_at: Vector2i = middle + World.DIRS[out_dir] * 2
	var r1: CommandResult = park.execute(RideArea.ride_gate(ride.id, "entrance", gate.x, gate.y, dir))
	assert_true(r1.ok, "entrance %s" % r1.error)
	var r2: CommandResult = park.execute(RideArea.ride_gate(ride.id, "exit", exit_at.x, exit_at.y, out_dir))
	assert_true(r2.ok, "exit %s" % r2.error)
	var line: Array = []
	for i: int in range(-7, 8):
		var t: Vector2i = front + d * gap + side * i
		line.append([t.x, t.y, park.world.tile_top(t), -1])
	var r: CommandResult = park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, "main path %s" % ToolText.reason(park, r))
	# The main path's end is the park gate, so a path that leads nowhere
	# does not count as joined.
	var end: Vector2i = front + d * gap + side * 7
	park.world.gate_node = park.world.paths.nodes_at(end)[0].id


## Guests can get from the gate into the queue: the entrance side is done.
func _entrance_ok() -> bool:
	for pr: Dictionary in RideLink.problems(park, ride):
		if str(pr["problem"]) in ["entrance_not_connected", "path_cut_off"]:
			return false
	return true


func _shape(land: String) -> void:
	if land == "flat":
		return
	var neg: int = 1 if d.x < 0 or d.y < 0 else 0
	for y: int in 41:
		for x: int in 41:
			# 0 on the front step's edge by the ride, 1 on its far edge.
			var a: int = (x - front.x) * d.x + (y - front.y) * d.y + neg
			var h: int = 4
			match land:
				"up":
					h = 6 if a >= 1 else 4
				"down":
					h = 2 if a >= 1 else 4
				"ride1":
					h = 6 if a <= 0 else 4
				"ride2":
					h = 8 if a <= 0 else 4
			park.world.set_corner(x, y, h)


## The main path's tiles: kind path still, never turned into queue.
func _main_whole(gap: int) -> bool:
	for i: int in range(-7, 8):
		for n: PathNode in park.world.paths.nodes_at(front + d * gap + side * i):
			if n.kind != PathNode.KIND_PATH:
				return false
	return true


## Draws one stroke with the queue tool (from the ride's card when asked,
## else from the Paths menu) and says how it went: "joined", "refused" with a
## message a player can act on, or a reason it is wrong. Undoes it after.
func _attempt(tiles: Array, asked: bool, gap: int, tool: String = "queue") -> String:
	rig.notices.clear()
	if tool == "queue":
		if asked:
			host.start_queue(ride.id)
		else:
			host.start_path(true, "")
	else:
		host.start_path(false, "")
	rig.drag(tiles)
	# The plan of Connect may take a few frames (ToolHost.plan_connect).
	var frames: int = 0
	while RideLink.looking(park, ride.id) and frames < 2000:
		rig.advance(1)
		frames += 1
	rig.advance(1)
	var info: Dictionary = host.info()
	var waiting: bool = bool(info.get("can_confirm", false)) and str(info.get("label", "")).begins_with("Build ")
	var joined: bool = _entrance_ok()
	var whole: bool = _main_whole(gap)
	var said: String = " / ".join(rig.notices)
	if waiting:
		said += " / waiting: %s, %s" % [str(info.get("label", "")), str(info.get("text", ""))]
	var out: String = ""
	if whole and not joined and host.path != null and host.path.offering():
		# The player taps Connect, as the message says.
		host.confirm()
		joined = _entrance_ok()
		whole = _main_whole(gap)
		if joined and whole:
			out = "joined by Connect"
	if not out.is_empty():
		pass
	elif not whole:
		out = "the main path became queue (%s)" % said
	elif joined:
		out = "joined"
	else:
		var good: bool = false
		for line: String in rig.notices:
			if not VAGUE.has(line) and not line.begins_with("Built "):
				good = true
		if waiting and not VAGUE.has(str(info.get("text", ""))):
			good = true
		out = "refused: %s" % said if good else "silent or vague (%s)" % said
	host.cancel()
	host.close_tool()
	while host.can_undo():
		host.undo()
	return out


## Counts a result for its kind. should_join: the player meant to join and
## the game could have joined, so anything else is wrong.
func _count(kind: String, result: String, should_join: bool, where: String) -> void:
	if not tally.has(kind):
		tally[kind] = [0, 0, 0, 0, 0]
	var row: Array = tally[kind]
	row[0] += 1
	if result == "joined":
		row[1] += 1
	elif result == "joined by Connect":
		row[2] += 1
	elif result.begins_with("refused") and not should_join:
		row[3] += 1
	else:
		row[4] += 1
		wrong.append("%s %s: %s" % [kind, where, result])


func _report(name: String) -> void:
	var keys: Array[String] = tally.keys()
	keys.sort()
	for k: String in keys:
		var row: Array = tally[k]
		print("queue sweep %s | %s | tried %d | joined %d | joined by Connect %d | refused well %d | wrong %d" % [name, k, row[0], row[1], row[2], row[3], row[4]])
	if OS.get_environment("QUEUE_SWEEP_ALL") == "1":
		for line: String in wrong:
			print("queue sweep wrong | %s" % line)
	assert_true(wrong.is_empty(), "%d wrong: %s" % [wrong.size(), "; ".join(wrong.slice(0, 10))])


## The tiles under a finger that moves straight from a to b, seen 16 times.
static func _straight(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = [a]
	for i: int in 16:
		var at: Vector2 = (Vector2(a) + Vector2(0.5, 0.5)).lerp(Vector2(b) + Vector2(0.5, 0.5), float(i + 1) / 16.0)
		var t: Vector2i = Vector2i(floori(at.x), floori(at.y))
		if t != out[out.size() - 1]:
			out.append(t)
	return out


## The strokes a real finger makes between the ride and the path tile p,
## by kind, all drawn from the ride towards the path.
func _strokes(p: Vector2i, gap: int) -> Dictionary:
	var base: Array = _straight(front, p)
	var out: Dictionary = {}
	out["straight"] = base
	var mid: int = base.size() / 2
	if base.size() >= 3:
		var w: Array = base.duplicate()
		w[mid] = Vector2i(w[mid]) + side
		out["wobble in the middle"] = w
	out["hook where it lands"] = [front + side] + base
	out["hook where it lifts"] = base + [p + side - d]
	out["from the entrance"] = _straight(gate, p)
	out["from the ride's body"] = _straight(middle, p)
	out["starts one short"] = _straight(front + d, p)
	if gap >= 3:
		out["starts two short"] = _straight(front + d * 2, p)
	out["stops one short"] = _straight(front, p - d)
	if gap >= 3:
		out["stops two short"] = _straight(front, p - d * 2)
	out["runs one past"] = _straight(front, p + d)
	out["runs two past"] = _straight(front, p + d * 2)
	return out


func _sweep(name: String, lands: Array, gaps: Array, alongs: Array, offs: Array) -> void:
	for land: String in lands:
		for dir: int in 4:
			for along: int in alongs:
				for gap: int in gaps:
					_fresh()
					_ride_at(dir, along, gap, land)
					for off: int in offs:
						var p: Vector2i = front + d * gap + side * off
						var strokes: Dictionary = _strokes(p, gap)
						for kind: String in strokes:
							var tiles: Array = strokes[kind]
							for back: bool in [false, true]:
								var way: Array = tiles.duplicate()
								if back:
									way.reverse()
								var asked: bool = (dir + along + gap + off) % 2 == 0
								var where: String = "%s dir %d along %d gap %d off %d %s %s" % [land, dir, along, gap, off, "path to ride" if back else "ride to path", "card" if asked else "menu"]
								_count(kind + (", back" if back else ""), _attempt(way, asked, gap), true, where)
	_report(name)


func test_wobbly_short_and_long_strokes_on_flat_land_join() -> void:
	_sweep("flat", ["flat"], [2, 4], [0, 2], [-2, 0, 2])


func test_strokes_on_sloped_land_and_to_a_raised_ride_join() -> void:
	_sweep("land", ["up", "down", "ride1", "ride2"], [3], [1], [-1, 1])


## A tree, a stall or another ride on the finger's way from the door to the
## path. A tree the player placed stays, like a stall or a ride: the stroke
## goes past it when it can, else the strip names it and Connect finds a way.
func test_strokes_past_trees_stalls_and_other_rides() -> void:
	for what: String in ["tree", "stall", "ride"]:
		for dir: int in 4:
			for along: int in [0, 2]:
				_fresh()
				var gap: int = 6
				_ride_at(dir, along, gap)
				var at: Vector2i = front + d * 2
				var placed: CommandResult
				match what:
					"tree":
						placed = park.execute(WorldArea.scenery_place("tree_oak", at.x, at.y, 0))
					"stall":
						placed = park.execute(RideArea.stall_place("burger_stall", at.x, at.y, (dir + 2) % 4))
					"ride":
						var a: Vector2i = at - side
						var b: Vector2i = at + side + d * 2
						var corner: Vector2i = Vector2i(mini(a.x, b.x), mini(a.y, b.y))
						placed = park.execute(RideArea.ride_place("sweep_spinner", corner.x, corner.y, 0))
				assert_true(placed.ok, "%s placed: %s" % [what, ToolText.reason(park, placed)])
				for off: int in [0, 2]:
					var p: Vector2i = front + d * gap + side * off
					for back: bool in [false, true]:
						var way: Array = _straight(front, p)
						if back:
							way.reverse()
						var where: String = "dir %d along %d off %d %s" % [dir, along, off, "back" if back else ""]
						_count("through a " + what + (", back" if back else ""), _attempt(way, back, gap), false, where)
	_report("in the way")


## The tile in front of the entrance holds a path already: a lone piece, a
## path the player drew all the way to the main path, or a path that runs
## past the door. The queue stroke takes it over and joins.
func test_a_front_step_that_is_a_path_already() -> void:
	for kind: String in ["lone piece", "path to the main path", "path past the door"]:
		for dir: int in 4:
			_fresh()
			var gap: int = 3
			_ride_at(dir, 1, gap)
			var tiles: Array = []
			match kind:
				"lone piece":
					tiles = [front]
				"path to the main path":
					for i: int in gap:
						tiles.append(front + d * i)
				"path past the door":
					for i: int in range(-3, 4):
						tiles.append(front + side * i)
			var line: Array = []
			for t: Vector2i in tiles:
				line.append([t.x, t.y, park.world.tile_top(t), -1])
			assert_true(park.execute(WorldArea.path_place(line, PathNode.KIND_PATH, "paved")).ok, kind)
			for off: int in [-2, 0, 2]:
				var p: Vector2i = front + d * gap + side * off
				for back: bool in [false, true]:
					var way: Array = _straight(front, p)
					if back:
						way.reverse()
					_count(kind + (", back" if back else ""), _attempt(way, not back, gap), true, "dir %d off %d" % [dir, off])
	_report("front path")


## A queue begun in one stroke and finished in a second, from its end or
## from the path back to its end.
func test_a_queue_in_two_strokes() -> void:
	for dir: int in 4:
		for second_back: bool in [false, true]:
			for asked: bool in [false, true]:
				_fresh()
				var gap: int = 5
				_ride_at(dir, 1, gap)
				var half: Vector2i = front + d * 2
				rig.notices.clear()
				if asked:
					host.start_queue(ride.id)
				else:
					host.start_path(true, "")
				rig.drag(_straight(front, half))
				var first: String = " / ".join(rig.notices)
				var p: Vector2i = front + d * gap + side
				var way: Array = _straight(half, p)
				if second_back:
					way.reverse()
				rig.notices.clear()
				rig.drag(way)
				var joined: bool = _entrance_ok()
				var result: String = "joined" if joined else "wrong: first %s, then %s" % [first, " / ".join(rig.notices)]
				_count("second stroke " + ("from the path" if second_back else "from the end"), result, true, "dir %d %s" % [dir, "card" if asked else "menu"])
				host.close_tool()
	_report("two strokes")


## The plain path tool from the entrance to the path, or back: guests need a
## queue, so the stroke is laid as one and the strip says so.
func test_the_plain_path_tool_to_an_entrance() -> void:
	for dir: int in 4:
		for along: int in [0, 1, 2]:
			_fresh()
			var gap: int = 3
			_ride_at(dir, along, gap)
			for off: int in [-1, 0, 2]:
				var p: Vector2i = front + d * gap + side * off
				for start: Vector2i in [gate, front]:
					for back: bool in [false, true]:
						var way: Array = _straight(start, p)
						if back:
							way.reverse()
						_count("path tool from the %s%s" % ["entrance" if start == gate else "front step", ", back" if back else ""], _attempt(way, false, gap, "path"), true, "dir %d along %d off %d" % [dir, along, off])
	_report("path tool")


## A railway with two stations. Connect joins both, then one station's queue
## is taken up again, and the finger draws it anew: from the door to the path
## the queue joined, the other way, and from the entrance itself.
func test_a_ride_with_two_stations() -> void:
	const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
	const TWO: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]
	for station: int in 2:
		for way: String in ["door to path", "path to door", "from the entrance"]:
			for asked: bool in [(station + way.length()) % 2 == 0]:
				if rig != null:
					rig.free_all()
				park = Fx.park(96)
				ride = Fx.layout(park, 30, 40, 0, TWO, true, true, "mini_railway")
				assert_true(ride != null and ride.track.station_count() == 2, "two stations")
				var ring: Array = []
				for x: int in range(22, 62):
					ring.append([x, 30, 0, -1])
					ring.append([x, 58, 0, -1])
				for y: int in range(31, 58):
					ring.append([22, y, 0, -1])
					ring.append([61, y, 0, -1])
				assert_true(park.execute(WorldArea.path_place(ring, PathNode.KIND_PATH, "paved")).ok, "ring path")
				park.world.gate_node = park.world.paths.nodes_at(Vector2i(22, 30))[0].id
				rig = Rig.new(park)
				host = rig.host
				assert_eq(host.connect_ride(ride.id), "", "Connect joins both")
				var links: Dictionary = park.rides.find_links(park, ride, station)
				var line: PackedInt32Array = links["queue"]
				var join: PathNode = park.world.paths.node(int(links["join"]))
				assert_true(line.size() > 0 and join != null, "station %d has a queue" % station)
				var gates: Dictionary = RideLink.gates_of(ride, station)
				var door: Vector2i = gates["entrance"]
				var step: Vector2i = door + World.DIRS[int(gates["entrance_dir"])]
				var ids: Array = []
				for id: int in line:
					if id != join.id:
						ids.append(id)
				assert_true(park.execute(WorldArea.path_remove(ids)).ok, "queue taken up")
				var tiles: Array = _straight(door if way == "from the entrance" else step, join.tile)
				if way == "path to door":
					tiles.reverse()
				rig.notices.clear()
				if asked:
					host.start_queue(ride.id)
				else:
					host.start_path(true, "")
				rig.drag(tiles)
				var ok: bool = RideLink.problem(park, ride, station) in ["", "exit_not_connected"]
				var result: String = "joined" if ok else "wrong: %s / %s" % [" / ".join(rig.notices), str(host.info().get("text", ""))]
				if not ok and host.path != null and host.path.offering():
					host.confirm()
					if RideLink.problem(park, ride, station) in ["", "exit_not_connected"]:
						result = "joined by Connect"
				_count("station %d, %s" % [station + 1, way], result, true, "%s" % ["card" if asked else "menu"])
				host.close_tool()
	_report("two stations")
