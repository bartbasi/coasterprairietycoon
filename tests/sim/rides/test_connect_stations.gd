# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## One plan for a whole railway (RideLink.plan_ride, ToolHost.plan_connect):
## every station's gates, queue and exit path worked out at once, without
## building anything. The tap pays exactly the price shown, one Undo takes it
## all back, and a station that can't be joined is said before paying.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
## Out from the first station, a U turn, a platform: two stations.
const TWO: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]
## The same with a second platform run after a straight: three stations.
const THREE: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform",
	"straight", "platform", "platform", "platform"]

var rig: Variant


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


## A railway with no gates, ringed by a path margin tiles out. A margin of 0
## lays a short line of path west of it instead, nine pieces, which every
## station has to reach. [park, ride] or [] after a fail.
func _railway(pieces: Array, stations: int, margin: int = 4) -> Array:
	var park: Park = Fx.park(96)
	var ride: Ride = Fx.layout(park, 30, 40, 0, pieces, true, true, "mini_railway")
	if ride == null or ride.track.station_count() != stations:
		fail("the railway was not built with %d stations" % stations)
		return []
	var lo: Vector2i = Vector2i(999, 999)
	var hi: Vector2i = Vector2i(-1, -1)
	for y: int in 96:
		for x: int in 96:
			for e: Dictionary in park.world.elements_at(Vector2i(x, y)):
				if int(e.get("id", 0)) == ride.id and int(e.get("kind", -1)) in [World.EL_TRACK, World.EL_RIDE]:
					lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
					hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	var ring: Array[Vector2i] = []
	if margin <= 0:
		var mid: int = (lo.y + hi.y) / 2
		var stub: PackedInt32Array = PackedInt32Array()
		for y: int in range(mid - 4, mid + 5):
			stub.append(park.world.add_path(Vector2i(lo.x - 5, y), 0, -1, PathNode.KIND_PATH, "paved").id)
		park.world.link_paths(stub)
		rig = Rig.new(park)
		return [park, ride]
	lo -= Vector2i(margin, margin)
	hi += Vector2i(margin, margin)
	for x: int in range(lo.x, hi.x + 1):
		ring.append(Vector2i(x, lo.y))
	for y: int in range(lo.y + 1, hi.y + 1):
		ring.append(Vector2i(hi.x, y))
	for x: int in range(hi.x - 1, lo.x - 1, -1):
		ring.append(Vector2i(x, hi.y))
	for y: int in range(hi.y - 1, lo.y, -1):
		ring.append(Vector2i(lo.x, y))
	var ids: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in ring:
		ids.append(park.world.add_path(t, 0, -1, PathNode.KIND_PATH, "paved").id)
	park.world.link_paths(ids)
	rig = Rig.new(park)
	return [park, ride]


## What the park holds, ids and news left out.
func _content(p: Park) -> String:
	var g: PathGraph = p.world.paths
	var lines: PackedStringArray = PackedStringArray()
	for id: int in g.ids:
		var n: PathNode = g.node(id)
		var links: String = ""
		for dir: int in 4:
			links += "1" if g.node(n.links[dir]) != null else "0"
		lines.append("path %s %d %d %d %s" % [n.tile, n.z, n.slope, n.kind, links])
	for id: int in p.rides.ids:
		var r: Ride = p.rides.ride(id)
		lines.append("ride %s %d %s %d %s %d" % [r.tile, r.state, r.entrance, r.entrance_dir, r.exit, r.exit_dir])
		# A platform record with no gates is the same as none: placing a gate
		# makes one for every station (RideStore.sync_platforms).
		for i: int in r.platforms.size():
			var pl: TrackStation = r.platforms[i]
			if pl.entrance.x >= 0 or pl.exit.x >= 0:
				lines.append("platform %d %s %d %s %d" % [i, pl.entrance, pl.entrance_dir, pl.exit, pl.exit_dir])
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
	return " | ".join(out)


func _joins_whole(pieces: Array, stations: int, margin: int = 4) -> void:
	var made_park: Array = _railway(pieces, stations, margin)
	if made_park.is_empty():
		return
	var park: Park = made_park[0]
	var ride: Ride = made_park[1]
	var host: ToolHost = rig.host
	var before: String = _content(park)
	var plan: Dictionary = host.plan_connect(ride.id, true)
	var where: String = "%d stations, margin %d: " % [stations, margin]
	assert_true(bool(plan["ok"]), where + "plan: %s" % plan["text"])
	assert_eq(int(plan["count"]), stations)
	assert_eq((plan["stations"] as Array).size(), stations, "every station planned: %s" % str(plan["stations"]))
	assert_eq((plan["missing"] as Array).size(), 0)
	assert_eq(_content(park), before, "planning builds nothing")
	var cash: int = park.finance.cash
	assert_eq(host.connect_ride(ride.id, plan), "", where + "one tap joins it")
	assert_eq(cash - park.finance.cash, int(plan["cost"]), "the price shown is the price paid")
	for s: int in stations:
		assert_eq(RideLink.problem(park, ride, s), "", "station %d is joined" % (s + 1))
	host.undo()
	assert_eq(_diff(before, _content(park)), "", "one Undo takes it all back, the cash too: %s" % (rig.notices as PackedStringArray))
	assert_false(host.can_undo(), "it was one step")


func test_a_two_station_railway_in_one_tap() -> void:
	_joins_whole(TWO, 2)


func test_a_three_station_railway_in_one_tap() -> void:
	_joins_whole(THREE, 3)


## Close paths, and one short line every station must reach: the later
## stations are planned round what the earlier ones will build. (A ring one
## tile out leaves no room for a gate on the outside, so it starts at two.)
func test_each_station_is_planned_round_the_ones_before() -> void:
	for margin: int in [0, 2, 3]:
		for pieces: Array in [TWO, THREE]:
			if rig != null:
				rig.free_all()
			rig = null
			_joins_whole(pieces, 2 if pieces == TWO else 3, margin)


## A station boxed in by trees can't be joined: the plan says so before
## anything is paid, and the tap joins the others for their price alone.
func test_a_station_that_cant_be_joined_is_said_before_paying() -> void:
	var made_park: Array = _railway(TWO, 2)
	if made_park.is_empty():
		return
	var park: Park = made_park[0]
	var ride: Ride = made_park[1]
	var host: ToolHost = rig.host
	var first: Array[Vector2i] = ride.track.station_tiles(0)
	var second: Array[Vector2i] = ride.track.station_tiles(1)
	for t: Vector2i in second:
		for d: int in 4:
			var m: Vector2i = t + World.DIRS[d]
			var near_first: bool = false
			for f: Vector2i in first:
				if absi(f.x - m.x) + absi(f.y - m.y) <= 1:
					near_first = true
			if not near_first and park.world.element_blocker(m, 0, 12).is_empty():
				park.world.add_scenery("tree_test", m, 1, 0, 0, 12, 0, 0, 0, false)
	var plan: Dictionary = host.plan_connect(ride.id, true)
	assert_false(bool(plan["ok"]), "not the whole ride")
	assert_eq(plan["missing"], [1], "the second station can't be joined")
	assert_eq(plan["stations"], [0], "the first can")
	assert_true(str(plan["text"]).begins_with("Station 2: "), str(plan["text"]))
	assert_false((plan["commands"] as Array).is_empty(), "the first station's part is offered")
	var cash: int = park.finance.cash
	var why: String = host.connect_ride(ride.id, plan)
	assert_true(why.begins_with("Station 2: "), why)
	assert_eq(cash - park.finance.cash, int(plan["cost"]), "the first station for its price alone")
	assert_eq(RideLink.problem(park, ride, 0), "", "station 1 is joined")
	assert_ne(RideLink.problem(park, ride, 1), "", "station 2 is not")
