# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## One stroke of the path tool is one connected line (Bart, 2026-12-23: the
## queues did not join). Where the ground is flat or rises evenly, the pieces
## are what they always were. On a hill whose tiles are twisted, the plan
## changes them so that they meet, or builds the longest part that does and
## says why it stops.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const Hill: GDScript = preload("res://tests/tools/test_queue_hill.gd")

static var _defs: DefLibrary
var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


## A park of 24 by 24 tiles whose corners are given by a function of x and y.
func _park(shape: Callable) -> void:
	if rig != null:
		rig.free_all()
	park = Park.new(_defs, 5)
	park.world.setup(24, 24, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 24, 24), true)
	park.finance.cash = 900_000_000
	for y: int in 25:
		for x: int in 25:
			park.world.set_corner(x, y, int(shape.call(x, y)))
	rig = Rig.new(park)
	host = rig.host
	host.start_path(false, "")


func _tool() -> PathTool:
	return host.path


## A random four-connected stroke of the given length from a tile.
static func _walk(rng: RandomNumberGenerator, from: Vector2i, length: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = [from]
	var dir: int = rng.randi_range(0, 3)
	while out.size() < length:
		if rng.randi_range(0, 3) == 0:
			dir = rng.randi_range(0, 3)
		var next: Vector2i = out[out.size() - 1] + World.DIRS[dir]
		if next.x < 1 or next.y < 1 or next.x > 22 or next.y > 22 or out.has(next):
			dir = rng.randi_range(0, 3)
			next = out[out.size() - 1] + World.DIRS[dir]
			if next.x < 1 or next.y < 1 or next.x > 22 or next.y > 22 or out.has(next):
				break
		out.append(next)
	return out


## What the stroke built before the plan, and what it builds now, are the same
## on ground that is flat or rises evenly.
func _same_as_before(shape: Callable, name: String) -> void:
	_park(shape)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	var differ: PackedStringArray = PackedStringArray()
	var changed: int = 0
	for n: int in 60:
		var line: Array[Vector2i] = _walk(rng, Vector2i(rng.randi_range(2, 21), rng.randi_range(2, 21)), rng.randi_range(2, 14))
		var now: Array = _tool()._heights(line)
		var before: Array = _tool()._heights_today(line, false)
		var whole: Array = _tool()._heights_today(line, true)
		# Only where the old pieces would not meet may the plan change them.
		if _tool()._line_connects(line, whole):
			if str(now) != str(before):
				differ.append("%s: %s" % [str(line), str(now)])
		else:
			changed += 1
			var stops: bool = not _tool()._stop_note.is_empty()
			if not stops and not (now.size() == line.size() and _tool()._line_connects(line, now)):
				differ.append("not joined and silent: %s" % str(line))
	print("PATHSWEEP| %s: 60 strokes, %d needed the plan" % [name, changed])
	assert_true(differ.is_empty(), "%s: %d of 60 differ: %s" % [name, differ.size(), " ;; ".join(differ.slice(0, 2))])


func test_flat_ground_is_built_as_before() -> void:
	_same_as_before(func(_x: int, _y: int) -> int: return 8, "flat")


func test_ground_that_rises_evenly_is_built_as_before() -> void:
	_same_as_before(func(x: int, _y: int) -> int: return 2 * mini(x, 10), "rising along x")
	_same_as_before(func(x: int, y: int) -> int: return 2 * mini(x + y, 12) / 1, "rising along both")


## The hill of the Wide Meadow in a 24 by 24 park, as test_queue_hill makes it.
func _hill() -> void:
	_park(func(x: int, y: int) -> int:
		if y < Hill.HILL.size() and x < 20:
			return int(Hill.HILL[y].split(" ")[x])
		return 12)


## The pieces of a stroke are linked tile to tile in the park.
func _linked(line: Array) -> String:
	var w: World = park.world
	for i: int in range(1, line.size()):
		var d: int = World.DIRS.find(Vector2i(line[i]) - Vector2i(line[i - 1]))
		var joined: bool = false
		for a: PathNode in w.paths.nodes_at(line[i - 1]):
			var b: PathNode = w.paths.node(a.links[d])
			if b != null and b.tile == line[i]:
				joined = true
		if not joined:
			return "tiles %s and %s are not joined" % [str(line[i - 1]), str(line[i])]
	return ""


var _drawn: String = ""


func _draw(line: Array) -> void:
	host.start_path(false, "")
	rig.drag(line)
	_drawn = "%s | %s" % [str(host.info().get("text", "")), " / ".join(rig.notices)]
	if bool(host.info().get("can_confirm", false)):
		host.confirm()
	host.close_tool()


func test_a_path_drawn_up_the_hill_is_one_connected_line() -> void:
	_hill()
	var line: Array = _straight(Vector2i(7, 11), Vector2i(13, 8))
	_draw(line)
	assert_eq(_linked(line), "", "the hill path is whole")


func test_a_guest_walks_the_hill_path_from_the_bottom_to_the_top() -> void:
	_hill()
	var line: Array = _straight(Vector2i(7, 11), Vector2i(13, 8))
	_draw(line)
	var w: World = park.world
	w.arrival_node = w.paths.nodes_at(line[0])[0].id
	var top: float = 0.0
	var g: Guest = Fixture.guest_on(park, line[0])
	park.guests._ensure_moving(g, park.clock.tick)
	for i: int in 4000:
		park.tick()
		if g.inside:
			top = maxf(top, g.position_at(park.clock.tick).y)
	assert_true(top >= 17.0, "the guest got to the top of the hill path: %.1f m" % top)


## Strokes over the hill and what they build, counted: every stroke must be
## linked tile to tile, or stop short with words.
func test_strokes_over_the_hill_are_connected_or_say_where_they_stop() -> void:
	_hill()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var tried: int = 0
	var whole_before: int = 0
	var whole_now: int = 0
	var silent: PackedStringArray = PackedStringArray()
	for n: int in 120:
		var line: Array[Vector2i] = _walk(rng, Vector2i(rng.randi_range(5, 17), rng.randi_range(3, 14)), rng.randi_range(3, 12))
		var path: PathTool = _tool()
		var before: Array = path._heights_today(line, true)
		var now: Array = path._heights(line)
		tried += 1
		if path._line_connects(line, before):
			whole_before += 1
		# The pieces that are built: the whole line, or the part before the stop.
		var made: Array[Vector2i] = []
		for piece: Array in now:
			made.append(Vector2i(int(piece[0]), int(piece[1])))
		var stops: bool = not path._stop_note.is_empty()
		if made.size() == line.size() and path._line_connects(line, now):
			whole_now += 1
		elif not stops and not made.is_empty():
			silent.append(str(line))
	print("PATHSWEEP| hill: tried %d, connected before %d, connected whole now %d, stopped with words %d" % [tried, whole_before, whole_now, tried - whole_now - silent.size()])
	assert_true(whole_now >= whole_before, "no stroke got worse")
	assert_true(silent.is_empty(), "%d strokes are broken and say nothing: %s" % [silent.size(), " ;; ".join(silent.slice(0, 2))])


static func _straight(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = [a]
	for i: int in 16:
		var at: Vector2 = (Vector2(a) + Vector2(0.5, 0.5)).lerp(Vector2(b) + Vector2(0.5, 0.5), float(i + 1) / 16.0)
		var tile: Vector2i = Vector2i(floori(at.x), floori(at.y))
		if tile != out[out.size() - 1]:
			out.append(tile)
	return out


## The hill turned upside down: a pit with the hill path laid down into it, the
## ride on the high ground at its brim. Returns the park tool ready to draw.
func _pit() -> void:
	_park(func(x: int, y: int) -> int:
		if y < Hill.HILL.size() and x < 20:
			return 30 - int(Hill.HILL[y].split(" ")[x])
		return 18)


func _ride_with_doors() -> Ride:
	assert_true(park.execute(RideArea.ride_place("frog_hoppers", 6, 3, 0)).ok, "ride")
	var ride: Ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	assert_true(park.execute(RideArea.ride_gate(ride.id, "entrance", 6, 5, 2)).ok, "entrance")
	var out: CommandResult = park.execute(RideArea.ride_gate(ride.id, "exit", 8, 4, 1))
	assert_true(out.ok, "exit %s" % ToolText.reason(park, out))
	return ride


## A queue to the path at the end of the hill, drawn from the door.
func _queue_run(land: String) -> String:
	if land == "pit":
		_pit()
	else:
		_hill()
	var ride: Ride = _ride_with_doors()
	var line: Array = _straight(Vector2i(7, 11), Vector2i(13, 8))
	_draw(line)
	var ends: Array[PathNode] = park.world.paths.nodes_at(Vector2i(13, 8))
	if ends.is_empty():
		return "no path at the end of the hill (%s)" % _drawn
	park.world.gate_node = ends[0].id
	host.start_queue(ride.id)
	rig.drag(_straight(Vector2i(6, 6), Vector2i(13, 8)))
	var said: String = str(host.info().get("text", ""))
	if bool(host.info().get("can_confirm", false)) and not host.path.offering():
		host.confirm()
	var left: String = RideLink.problem(park, ride)
	return "" if left in ["", "exit_not_connected"] else "%s | %s | path: %s" % [left, said, _drawn]


func test_a_queue_up_the_drawn_hill_joins() -> void:
	assert_eq(_queue_run("hill"), "")


func test_a_queue_down_into_the_pit_joins() -> void:
	assert_eq(_queue_run("pit"), "")


## The path from the exit of a ride to the end of the hill path.
func _exit_run(land: String) -> String:
	if land == "pit":
		_pit()
	else:
		_hill()
	var ride: Ride = _ride_with_doors()
	_draw(_straight(Vector2i(7, 11), Vector2i(13, 8)))
	var ends: Array[PathNode] = park.world.paths.nodes_at(Vector2i(13, 8))
	park.world.gate_node = ends[0].id
	host.start_queue(ride.id)
	rig.drag(_straight(Vector2i(6, 6), Vector2i(13, 8)))
	if host.path != null and not host.path.offering() and bool(host.info().get("can_confirm", false)):
		host.confirm()
	var front: Vector2i = ride.exit + World.DIRS[ride.exit_dir]
	host.start_path(false, "")
	# Along the top of the hill and then down its side, in two straight runs.
	var way: Array = []
	for x: int in range(front.x, 14):
		way.append(Vector2i(x, front.y))
	for y: int in range(front.y + 1, 9):
		way.append(Vector2i(13, y))
	rig.drag(way)
	var said: String = str(host.info().get("text", ""))
	if bool(host.info().get("can_confirm", false)):
		host.confirm()
	var left: String = RideLink.problem(park, ride)
	var tops: PackedStringArray = PackedStringArray()
	for t: Vector2i in way:
		for nn: PathNode in park.world.paths.nodes_at(t):
			tops.append("%s z%d s%d" % [str(t), nn.z, nn.slope])
	return "" if left == "" else "%s | %s | %s | %s" % [left, said, host.path._stop_note if host.path != null else "", ", ".join(tops)]


func test_the_exit_path_up_the_hill_joins() -> void:
	assert_eq(_exit_run("hill"), "")


func test_the_exit_path_down_into_the_pit_joins() -> void:
	assert_eq(_exit_run("pit"), "")


## A hill path as the old tool laid it: a flat piece at the highest corner of
## each tile, in steps of 1 m that do not join. A bench on one tile, and one
## tile with another surface.
func _old_hill_path() -> Array:
	var line: Array = _straight(Vector2i(7, 11), Vector2i(13, 8))
	var pieces: Array = []
	for t: Vector2i in line:
		var g: Vector2i = PathTool.ground_piece(park.world, t)
		pieces.append([t.x, t.y, g.x, g.y])
	assert_true(park.execute(WorldArea.path_place(pieces, PathNode.KIND_PATH, "paved")).ok, "the old path")
	return line


func test_drawing_over_an_old_broken_hill_path_makes_it_whole_in_one_step() -> void:
	_hill()
	var line: Array = _old_hill_path()
	assert_ne(_linked(line), "", "the old path is broken")
	var bench_tile: Vector2i = line[2]
	var bench_node: PathNode = park.world.paths.nodes_at(bench_tile)[0]
	var put: CommandResult = park.execute(WorldArea.item_place(bench_node.id, 0, "bench"))
	var had_bench: bool = put.ok
	assert_true(had_bench, "the bench is placed: %s" % ToolText.reason(park, put))
	var cash: int = park.finance.cash
	var steps: int = (host.get("_undo") as Array).size()
	_draw(line)
	assert_eq(_linked(line), "", "drawing over it makes it whole: %s" % _drawn)
	assert_eq((host.get("_undo") as Array).size(), steps + 1, "one undo step")
	if had_bench:
		var kept: int = 0
		for n: PathNode in park.world.paths.nodes_at(bench_tile):
			kept += 1 if n.items[0] == "bench" else 0
		assert_eq(kept, 1, "the bench is back where the new piece can hold it")
	# One undo puts the old broken path back.
	host.undo()
	assert_ne(_linked(line), "", "undone: the old path is back")
	assert_eq(park.finance.cash, cash, "undone: the money is back")


func test_a_path_that_joins_already_is_not_touched() -> void:
	_park(func(_x: int, _y: int) -> int: return 8)
	var line: Array = [Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4)]
	_draw(line)
	var before: Array = []
	for t: Vector2i in line:
		before.append(park.world.paths.nodes_at(t)[0].id)
	_draw(line)
	for i: int in line.size():
		assert_eq(park.world.paths.nodes_at(line[i])[0].id, before[i], "the same piece")
