# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The queue the second hour of testing could not draw. The land is the hill of
## the ready-made Wide Meadow, shifted by (-44, -36) into a small park: a 2 by
## 2 ride at (6, 3), its door front at (6, 6), and a path up the hill
## ending at (14, 8). On the flat 18 of 18 finger strokes joined, up this hill
## none did. One stroke to a test, so a failure names its stroke.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")


static var _defs: DefLibrary
var park: Park
var rig: Variant
var host: ToolHost
var ride: Ride
var front: Vector2i = Vector2i(6, 6)
var goal: Vector2i = Vector2i(13, 8)


func before_each() -> void:
	_fresh()


func _fresh() -> void:
	if rig != null:
		rig.free_all()
	if _defs == null:
		_defs = DefLoader.new().load_all()
	park = Park.new(_defs, 5)
	park.world.setup(24, 24, 4)
	park.world.set_owned_rect(Rect2i(0, 0, 24, 24), true)
	park.finance.cash = 900_000_000
	_land()
	rig = Rig.new(park)
	host = rig.host
	_build()


func after_each() -> void:
	rig.free_all()


## The corner heights of the real hill (x 44 to 63, y 36 to 52 on the Wide
## Meadow), moved by (-44, -36). The rest is level ground at 12.
const HILL: Array[String] = [
		"12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12",
		"12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12",
		"12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12",
		"12 12 12 12 12 12 12 12 12 12 12 12 12 12 13 12 12 12 12 12",
		"12 12 12 12 12 12 12 12 12 12 12 13 13 14 14 14 13 13 12 12",
		"12 12 12 12 12 12 12 12 12 12 13 14 14 15 15 15 14 14 13 12",
		"12 12 12 12 12 12 12 12 12 12 13 14 16 16 17 16 16 14 13 12",
		"12 12 12 12 12 12 12 12 12 12 14 15 16 17 18 17 16 15 14 12",
		"12 12 12 12 12 12 12 12 12 13 14 15 17 18 18 18 17 15 14 13",
		"12 12 12 12 12 12 12 12 12 12 14 15 16 17 18 17 16 15 14 12",
		"12 12 12 12 12 12 12 12 12 12 13 14 16 16 17 16 16 14 13 12",
		"12 12 12 12 12 12 12 12 12 12 13 14 14 15 15 15 14 14 13 12",
		"12 12 12 12 12 12 12 12 12 12 12 13 13 14 14 14 13 13 12 12",
		"12 12 12 12 12 12 12 12 12 12 12 12 12 12 13 12 12 12 12 12",
		"12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12",
		"12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12",
		"12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12 12",
]


func _land() -> void:
	for y: int in 25:
		for x: int in 25:
			var h: int = 12
			if y < HILL.size() and x < 20:
				h = int(HILL[y].split(" ")[x])
			park.world.set_corner(x, y, h)


func _heights() -> String:
	var out: PackedStringArray = PackedStringArray()
	for t: Vector2i in _straight(front, goal):
		out.append("%s:%d" % [str(t), park.world.tile_top(t)])
	return " ".join(out)


func _straight(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = [a]
	for i: int in 16:
		var at: Vector2 = (Vector2(a) + Vector2(0.5, 0.5)).lerp(Vector2(b) + Vector2(0.5, 0.5), float(i + 1) / 16.0)
		var tile: Vector2i = Vector2i(floori(at.x), floori(at.y))
		if tile != out[out.size() - 1]:
			out.append(tile)
	return out


func _build() -> void:
	assert_true(park.execute(RideArea.ride_place("frog_hoppers", 6, 3, 0)).ok, "ride")
	ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	var r1: CommandResult = park.execute(RideArea.ride_gate(ride.id, "entrance", 6, 5, 2))
	assert_true(r1.ok, "entrance %s" % ToolText.reason(park, r1))
	var r2: CommandResult = park.execute(RideArea.ride_gate(ride.id, "exit", 7, 5, 2))
	assert_true(r2.ok, "exit %s" % ToolText.reason(park, r2))
	# The hill path, as the path tool lays it on the ground.
	# The hill path, drawn up the hill with the path tool.
	host.start_path(false, "")
	rig.drag(_straight(Vector2i(7, 11), Vector2i(13, 8)))
	if bool(host.info().get("can_confirm", false)):
		host.confirm()
	host.close_tool()
	var tops: PackedStringArray = PackedStringArray()
	for id: int in park.world.paths.ids:
		var pn: PathNode = park.world.paths.node(id)
		tops.append("%s z%d s%d" % [str(pn.tile), pn.z, pn.slope])
	print("HILL| hill path: ", " ; ".join(tops))
	var ends: Array[PathNode] = park.world.paths.nodes_at(Vector2i(13, 8))
	assert_false(ends.is_empty(), "the hill path reaches (13, 8)")
	if not ends.is_empty():
		park.world.gate_node = ends[0].id


## What the second-hour bot calls joined: the ride's first problem is none, or
## only the exit.
func _joined() -> bool:
	return RideLink.problem(park, ride) in ["", "exit_not_connected"]


## One stroke with the queue tool. "" when the stroke itself joined the ride:
## a queue that needs a tap on Connect is not what was drawn, so it is named.
func _stroke(tiles: Array, by_card: bool, name: String) -> String:
	var t0: int = Time.get_ticks_msec()
	rig.notices.clear()
	if by_card:
		host.start_queue(ride.id)
	else:
		host.start_path(true, "")
	rig.drag(tiles)
	var waiting: String = ""
	var info: Dictionary = host.info()
	if bool(info.get("can_confirm", false)):
		waiting = " / waiting: %s, %s" % [str(info.get("label", "")), str(info.get("text", ""))]
	var said: String = " / ".join(rig.notices) + waiting
	var out: String = ""
	if not _joined():
		if host.path != null and host.path.offering():
			var cash: int = park.finance.cash
			host.confirm()
			if not _joined():
				out = "Connect built for %d and did not join (%s)" % [cash - park.finance.cash, said]
			else:
				out = "needed Connect (%s)" % said
		else:
			out = "no join, no offer (%s)" % said
	print("HILL| %s: %s, %d ms | %s" % [name, "joined" if out.is_empty() else out, Time.get_ticks_msec() - t0, _heights()])
	return out


func test_straight_from_the_door_by_the_ride_card() -> void:
	assert_eq(_stroke(_straight(front, goal), true, "straight card"), "")


func test_straight_from_the_door_by_the_paths_menu() -> void:
	assert_eq(_stroke(_straight(front, goal), false, "straight menu"), "")


func test_straight_from_the_path() -> void:
	var line: Array = _straight(front, goal)
	line.reverse()
	assert_eq(_stroke(line, true, "from the path"), "")


func test_a_shaky_stroke() -> void:
	var line: Array = _straight(front, goal)
	line[line.size() / 2] = Vector2i(line[line.size() / 2]) + Vector2i(0, 1)
	assert_eq(_stroke(line, true, "shaky"), "")


## The tiles of the hill path as the place the queue is drawn to, the door and
## the path in the same state each time.
func test_every_tile_of_the_hill_path_as_the_goal() -> void:
	var bad: PackedStringArray = PackedStringArray()
	# The tiles of the hill path that a 2 m climb can meet. The path tool lays this
	# path in single steps of 1 m, so some of its tiles lie at odd heights.
	var goals: Array = [Vector2i(7, 11), Vector2i(8, 11), Vector2i(8, 10), Vector2i(12, 8), Vector2i(13, 8)]
	for tile: Vector2i in goals:
		var line: Array = _straight(front, tile)
		for card: bool in [true, false]:
			_fresh()
			# The path is whole where the queue meets it: the gate is there.
			park.world.gate_node = park.world.paths.nodes_at(tile)[0].id
			var why: String = _stroke(line, card, "goal %s" % str(tile))
			if not why.is_empty():
				bad.append("%s %s" % [str(tile), why])
	assert_true(goals.size() > 3, "goals %d" % goals.size())
	assert_true(bad.is_empty(), "%d of %d strokes did not join: %s" % [bad.size(), goals.size() * 2, " ;; ".join(bad)])


## The tiles under a finger that moves straight on the screen from tile a to
## tile b of this land, seen by the game's camera (pitch 33 degrees, turned by
## yaw). On a hill the straight screen line is not a straight line of tiles.
func _screen_line(a: Vector2i, b: Vector2i, yaw: float) -> Array:
	var w: World = park.world
	var pitch: float = deg_to_rad(33.0)
	var right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	var up: Vector3 = Vector3(-sin(pitch) * sin(yaw), cos(pitch), -sin(pitch) * cos(yaw))
	var pa: Vector3 = Vector3((a.x + 0.5) * World.TILE, 0.0, (a.y + 0.5) * World.TILE)
	var pb: Vector3 = Vector3((b.x + 0.5) * World.TILE, 0.0, (b.y + 0.5) * World.TILE)
	pa.y = w.ground_at(pa.x, pa.z)
	pb.y = w.ground_at(pb.x, pb.z)
	var sa: Vector2 = Vector2(pa.dot(right), pa.dot(up))
	var sb: Vector2 = Vector2(pb.dot(right), pb.dot(up))
	var out: Array = []
	for i: int in 61:
		var s: Vector2 = sa.lerp(sb, float(i) / 60.0)
		var base: Vector3 = right * s.x + up * s.y
		var t: float = 300.0
		var hit: Vector3 = base + back * t
		while t > -300.0:
			hit = base + back * t
			if hit.y <= w.ground_at(hit.x, hit.z):
				break
			t -= 0.25
		var tile: Vector2i = Vector2i(clampi(floori(hit.x / World.TILE), 0, 23), clampi(floori(hit.z / World.TILE), 0, 23))
		if out.is_empty() or out[out.size() - 1] != tile:
			out.append(tile)
	return out


func test_strokes_straight_on_the_screen_from_every_side() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var tried: int = 0
	for step: int in 8:
		var yaw: float = deg_to_rad(45.0 * step)
		for back: bool in [false, true]:
			var line: Array = _screen_line(front, goal, yaw)
			if back:
				line.reverse()
			for card: bool in [true, false]:
				_fresh()
				tried += 1
				var why: String = _stroke(line, card, "screen yaw %d %s %s" % [45 * step, "back" if back else "out", "card" if card else "menu"])
				if not why.is_empty():
					bad.append("yaw %d %s: %s | %s" % [45 * step, "back" if back else "out", why, str(line)])
	assert_true(bad.is_empty(), "%d of %d did not join: %s" % [bad.size(), tried, " ;; ".join(bad)])


## The strokes the window harness (finger_hill.gd) drew with its fingers, in
## this park's tiles (the real ones moved by (-44, -36)). Each one is what the
## tool really received, four-connected.
const FINGER_STROKES: Array[Array] = [
	[[50, 42], [51, 42], [52, 42], [53, 42], [54, 42], [54, 43], [55, 43], [55, 44], [56, 44], [57, 44]],
	[[57, 44], [56, 44], [55, 44], [55, 43], [54, 43], [53, 43], [53, 42], [52, 42], [51, 42], [50, 42]],
	[[50, 42], [51, 42], [52, 42], [53, 42], [54, 42], [55, 42], [56, 42], [56, 43], [57, 43], [57, 44]],
	[[50, 42], [51, 42], [51, 43], [52, 43], [53, 43], [54, 43], [54, 44], [55, 44], [55, 43], [56, 43], [56, 44], [57, 44]],
	[[57, 44], [56, 44], [55, 44], [54, 44], [54, 43], [53, 43], [52, 43], [51, 43], [51, 42], [50, 42]],
]


func _moved(stroke: Array) -> Array:
	var out: Array = []
	for pair: Array in stroke:
		out.append(Vector2i(int(pair[0]) - 44, int(pair[1]) - 36))
	return out


func test_the_strokes_the_window_harness_drew() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var n: int = 0
	for stroke: Array in FINGER_STROKES:
		for card: bool in [true, false]:
			_fresh()
			n += 1
			var why: String = _stroke(_moved(stroke), card, "finger stroke %d" % n)
			if not why.is_empty():
				bad.append("stroke %d: %s" % [n, why.substr(0, 120)])
	assert_true(bad.is_empty(), "%d of %d did not join: %s" % [bad.size(), n, " ;; ".join(bad.slice(0, 4))])

