# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every built-in design in a park with guests: placed on flat land with
## room for its entrance, its exit and a line, tested, opened and run for a
## week. It must carry guests the whole week without a fault (a crash, a
## stall, a rollback, a train too fast into the station) and without a
## warning: no line in its ratings a player would find odd, no guest who
## finds it far too wild, and no closing.

const Designs: GDScript = preload("res://tests/track/test_track_designs.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## The station's first tile and its height (the map's ground). The designs
## keep inside 24 rows north and 23 south. Most keep east of the station's
## column; the storm launch's loops back west of its gates. A design that
## reaches further runs in a bigger park (_park_for).
const AT: Vector2i = Vector2i(24, 30)
const BASE: int = 12
## The park's main path runs north from the gate along this column, from
## row WALK_END to the gate; the line and the exit path run to it from the
## ride's gates.
const WALK_X: int = 8
const WALK_END: int = 20
## The meadow's room for track around AT: rows north and south of the
## station's first tile, and the last column east.
const ROOM_NORTH: int = 24
const ROOM_SOUTH: int = 23
const ROOM_EAST: int = 62
const DAYS: int = 7
const TEST_LIMIT: int = 20000
## Guests already in the park when the ride opens, so its trains run all
## week; more come in by the gate each day.
const GUESTS: int = 100

static var _lib: DefLibrary
## Where the station goes and where the main path ends in the park the
## design at hand runs in: AT and WALK_END, or moved by _park_for.
var _at: Vector2i = AT
var _walk_end: int = WALK_END


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fx.library()
	return _lib


## A flat 64 by 64 meadow, all owned, with the gate at the bottom of the
## main path and a few hundred guests at most. Underground building is off,
## as in most campaign parks, so a design whose riders would hang into the
## ground is refused here. tools/capture/showpiece opens its designs in this
## park too.
func _park() -> Park:
	_at = AT
	_walk_end = WALK_END
	return _make_park(Vector2i(64, 64))


## The meadow when the design fits it. A design whose track reaches further
## north, south or east (the cloud coaster's long run) gets a bigger square
## park made to its box instead, the same margins kept round the track, and
## the station, the main path and the gate moved with it. Chosen by size,
## never by name.
func _park_for(d: TrackDesign) -> Park:
	var north: int = maxi(0, -d.box.position.y)
	var south: int = maxi(0, d.box.end.y - 1)
	var east: int = maxi(0, d.box.end.x - 1)
	if north <= ROOM_NORTH and south <= ROOM_SOUTH and AT.x + east <= ROOM_EAST:
		return _park()
	var top: int = AT.y - ROOM_NORTH
	var bottom: int = 64 - (AT.y + ROOM_SOUTH)
	var side: int = maxi(maxi(64, top + north + south + bottom), AT.x + east + 64 - ROOM_EAST)
	_at = Vector2i(AT.x, top + north)
	_walk_end = _at.y - (AT.y - WALK_END)
	return _make_park(Vector2i(side, side))


## A flat meadow of the given size, all owned but the bottom rows, the gate
## and the road at the bottom of the main path.
func _make_park(size: Vector2i) -> Park:
	var def: ScenarioDef = (_defs().scenarios.get("sandbox_meadow") as ScenarioDef).copy()
	def.underground = false
	def.map_size = size
	var walk: Array = []
	for y: int in range(size.y - 3, _walk_end - 1, -1):
		walk.append([WALK_X, y])
	def.map = {"base": BASE, "owned": [0, 0, size.x - 1, size.y - 3], "gate": {"x": WALK_X, "y": size.y - 2, "dir": 2}, "road_from": [WALK_X, size.y - 1], "start_path": walk}
	def.guest_limit = 300
	var p: Park = Park.new(_defs(), 5)
	p.scenario.start(p, def)
	return p


## Places a design, lays its line and exit path, tests it and opens it.
## Returns the ride, or null.
func _open(p: Park, id: String) -> Ride:
	var d: TrackDesign = _defs().designs.get(id)
	assert_not_null(d, id)
	if d == null:
		return null
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), _at.x, _at.y, BASE, 0))
	assert_true(placed.ok, "%s places: %s %s" % [id, placed.error, placed.data])
	if not placed.ok:
		return null
	assert_eq((placed.data["skipped"] as Array).size(), 0, "%s: every gate fits: %s" % [id, placed.data["skipped"]])
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	# The line from the entrance to the main path, then the exit path. The
	# line keeps off the tile in front of the exit: where both gates face a
	# narrow way out between the station and the track, the shortest line
	# would take it and leave the exit no room.
	var exit_front: Vector2i = r.exit + World.DIRS[r.exit_dir]
	for gate: Array in [[r.entrance, r.entrance_dir, PathNode.KIND_QUEUE, "the line"], [r.exit, r.exit_dir, PathNode.KIND_PATH, "the exit path"]]:
		var avoid: Vector2i = exit_front if int(gate[2]) == PathNode.KIND_QUEUE else Vector2i(-1, -1)
		var way: Array = _way(p, (gate[0] as Vector2i) + World.DIRS[int(gate[1])], int(gate[2]), avoid)
		assert_false(way.is_empty(), "%s: room for %s from the gate at %s" % [id, gate[3], gate[0]])
		if way.is_empty():
			return null
		var laid: CommandResult = p.execute(WorldArea.path_place(way, int(gate[2]), "paved"))
		assert_true(laid.ok, "%s: %s goes down: %s" % [id, gate[3], laid.error])
	var test: CommandResult = p.execute(RideArea.ride_test(r.id, true))
	assert_true(test.ok, "%s: the test starts: %s" % [id, test.error])
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	assert_eq(r.test_fail, "", id + " passes its test")
	assert_eq(int(r.state), int(Ride.State.OPEN), id + " opens")
	for why: String in r.why:
		for warning: String in Designs.WARNINGS:
			assert_false(why.begins_with(warning), "%s: %s" % [id, why])
	return r


## The shortest way of path tiles from a gate's front tile to a tile beside
## the main path, over ground where a path piece goes down (under raised
## track too), and never on the tile avoid, as path_place tiles; empty when
## there is none. The neighbours are tried in a fixed order, so the way is
## always the same.
func _way(p: Park, from: Vector2i, kind: int, avoid: Vector2i) -> Array:
	var way: Array = []
	if not _free(p, from, kind):
		return way
	var came: Dictionary = {from: from}
	var todo: Array[Vector2i] = [from]
	var head: int = 0
	while head < todo.size():
		var t: Vector2i = todo[head]
		head += 1
		if t.x == WALK_X + 1 and t.y >= _walk_end:
			var k: Vector2i = t
			while k != from:
				way.push_front([k.x, k.y, BASE, -1])
				k = came[k]
			way.push_front([from.x, from.y, BASE, -1])
			return way
		for d: Vector2i in World.DIRS:
			var n: Vector2i = t + d
			if not came.has(n) and n != avoid and p.world.in_map(n) and n.x > WALK_X and _free(p, n, kind):
				came[n] = t
				todo.append(n)
	return way


func _free(p: Park, t: Vector2i, kind: int) -> bool:
	return p.check(WorldArea.path_place([[t.x, t.y, BASE, -1]], kind, "paved")).ok


## One design for a week. Returns a line for the output.
func _week(id: String) -> String:
	var d: TrackDesign = _defs().designs.get(id)
	var p: Park = _park() if d == null else _park_for(d)
	var r: Ride = _open(p, id)
	if r == null:
		return id + ": not opened"
	p.guests.place_at_start(p, GUESTS, 0, 7)
	var bad: PackedStringArray = PackedStringArray()
	var broke: int = 0
	p.events.drain()
	for k: int in DAYS * SimClock.TICKS_PER_DAY / 100:
		for t: int in 100:
			p.tick()
		if r.track.hazard != TrackRide.Hazard.NONE and bad.size() < 4:
			bad.append("fault %d on piece %d" % [int(r.track.hazard), r.track.hazard_segment])
		for e: Dictionary in p.events.drain():
			var kind: String = str(e["kind"])
			var data: Dictionary = e["data"]
			if kind == "ride.broke":
				broke += 1
			elif kind in ["ride.crashed", "ride.cut_off", "ride.closed", "ride.test_failed"]:
				bad.append(kind)
			elif kind == "guest.thought" and str(data.get("id", "")) in ["T05", "T14", "T15", "T16"]:
				bad.append("thought " + str(data["id"]))
	for line: String in bad:
		fail("%s: %s" % [id, line])
	assert_true(r.riders_total > 0, "%s carries guests (%d in the park)" % [id, p.guests.in_park])
	return "%s: %d laps, %d riders, %d guests, %d breakdowns" % [id, r.cycles_total, r.riders_total, p.guests.in_park, broke]


## Every built-in design, the sim engineer's example among them.
func test_every_design_runs_a_week_with_guests() -> void:
	for id: String in _defs().design_ids():
		var t0: int = Time.get_ticks_msec()
		var line: String = _week(id)
		print("    %s (%d ms)" % [line, Time.get_ticks_msec() - t0])
