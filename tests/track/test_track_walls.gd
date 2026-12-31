# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Walls and track (DESIGN 18.1a, review M1). A wall stands on a tile edge;
## level L takes 3 m, from the edge's lower corner + 3 L up to its higher
## corner + 3 (L + 1). Track may not run across a wall where the wall's band
## meets the track's boxes on both tiles, the same rule a wall going up
## across track meets (WorldArea.edge_problem). Track over a wall's top is
## fine, and so is a wall beside the track that the track does not cross.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const WALL: String = "castle_wall_battlement"


## A station of 4 tiles facing north at (20, 30), z meters up, and the edge
## the next piece crosses: [tile it starts on, the side facing back].
func _station(p: Park, z: int) -> Array:
	var id: int = Fx.start(p, 20, 30, z, 0, 4)
	assert_true(id != 0, "station")
	if id == 0:
		return []
	var t: TrackRide = p.rides.ride(id).track
	var end: TrackSegment = t.segments[0]
	return [id, end.tile_out, posmod(end.dir_out + 2, 4)]


func _straight(p: Park, id: int) -> CommandResult:
	return p.execute(TrackArea.track_build(id, true, "straight", "", 0))


## On the ground a wall of one level across the way stops the next piece,
## naming the wall; on the side of the track it does not.
func test_a_wall_across_the_way_refuses_the_piece() -> void:
	var p: Park = Fx.park(48, 0)
	var s: Array = _station(p, 0)
	if s.is_empty():
		return
	var tile: Vector2i = s[1]
	var wall: int = p.world.add_edge_scenery(WALL, tile, int(s[2]), 0, 0, 0, 0, false)
	var res: CommandResult = _straight(p, int(s[0]))
	assert_false(res.ok, "refused")
	assert_eq(res.error, "blocked")
	var b: Dictionary = res.data.get("blocker", {})
	assert_eq(int(b.get("kind", -1)), World.EL_SCENERY, "a scenery item")
	assert_eq(int(b.get("id", 0)), wall, "the wall")
	assert_eq(int(b.get("to", 0)), 3, "one level of 3 m on flat ground at 0")
	# The same wall on the next tile's east side, beside the way: no edge the
	# straight crosses.
	p.world.remove_scenery(wall)
	p.world.add_edge_scenery(WALL, tile, posmod(int(s[2]) + 1, 4), 0, 0, 0, 0, false)
	assert_true(_straight(p, int(s[0])).ok, "a wall beside the track is fine")


## Track 12 m up runs over walls of up to the levels below its boxes, and is
## stopped by the level its boxes reach into.
func test_track_over_a_wall_is_fine_up_to_its_height() -> void:
	var p: Park = Fx.park(48, 0)
	var s: Array = _station(p, 12)
	if s.is_empty():
		return
	var id: int = s[0]
	var tile: Vector2i = s[1]
	var side: int = s[2]
	# Where the boxes are, from the piece built once with nothing in the way.
	assert_true(_straight(p, id).ok, "built")
	var t: TrackRide = p.rides.ride(id).track
	var low: int = 1000
	for box: Array in t.segments[t.front_count].boxes:
		low = mini(low, int(box[2]))
	assert_true(p.execute(TrackArea.track_remove_last(id, true)).ok, "taken off again")
	assert_true(low >= 6, "the boxes start well up: %d" % low)
	# Levels wholly under the boxes: fine. Level L takes 3 L to 3 L + 3.
	var under: int = low / World.EDGE_LEVEL_M - 1
	var hit: int = low / World.EDGE_LEVEL_M
	assert_true(under >= 0 and hit < World.EDGE_LEVELS, "a level under, one that meets: %d %d" % [under, hit])
	var below: int = p.world.add_edge_scenery(WALL, tile, side, under, 0, 0, 0, false)
	assert_true(_straight(p, id).ok, "over a wall of level %d (to %d m)" % [under, 3 * under + 3])
	assert_true(TrackArea.walls_across_track(p, t).is_empty(), "the whole track agrees")
	assert_true(p.execute(TrackArea.track_remove_last(id, true)).ok)
	p.world.remove_scenery(below)
	var reach: int = p.world.add_edge_scenery(WALL, tile, side, hit, 0, 0, 0, false)
	var res: CommandResult = _straight(p, id)
	assert_false(res.ok, "a wall at level %d (from %d m) meets boxes from %d m" % [hit, 3 * hit, low])
	assert_eq(int((res.data.get("blocker", {}) as Dictionary).get("id", 0)), reach)


## Putting a ride back uses the same rule: walls_across_track finds a wall
## that went up across the track (here put straight into the world, as the
## world's own check would refuse it), and only that.
func test_the_whole_track_check_finds_a_wall_across_it() -> void:
	var p: Park = Fx.park(48, 0)
	var s: Array = _station(p, 0)
	if s.is_empty():
		return
	var id: int = s[0]
	for k: int in 3:
		assert_true(_straight(p, id).ok, "straight %d" % k)
	var t: TrackRide = p.rides.ride(id).track
	assert_true(TrackArea.walls_across_track(p, t).is_empty(), "no walls")
	# Beside the second straight: not across.
	var second: TrackSegment = t.segments[2]
	p.world.add_edge_scenery(WALL, second.tile_in, 1, 0, 0, 0, 0, false)
	assert_true(TrackArea.walls_across_track(p, t).is_empty(), "beside is fine")
	# Between the first and the second straight: across.
	var wall: int = p.world.add_edge_scenery(WALL, second.tile_in, posmod(second.dir_in + 2, 4), 0, 0, 0, 0, false)
	var found: Dictionary = TrackArea.walls_across_track(p, t)
	assert_eq(int(found.get("id", 0)), wall, "the wall between two pieces")
	# Inside the station, between two of its tiles.
	p.world.remove_scenery(wall)
	var mid: Vector2i = t.segments[0].tile_out + World.DIRS[posmod(t.segments[0].dir_out + 2, 4)] * 2
	var inside: int = p.world.add_edge_scenery(WALL, mid, t.segments[0].dir_out, 0, 0, 0, 0, false)
	assert_eq(int(TrackArea.walls_across_track(p, t).get("id", 0)), inside, "the wall inside the station")


## Close never offers a way across a wall: with a wall on an edge its first
## way crossed, near the ground, it finds another way that builds, and the
## built track crosses no wall.
func test_close_goes_round_a_wall() -> void:
	var p: Park = Fx.park(64, 0)
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(2) + ["curve_large_r", "curve_large_r"], false)
	assert_not_null(r, "the open ride")
	if r == null:
		return
	var t: TrackRide = r.track
	var first: PackedStringArray = TrackBuilder.find_route(p, r, r.id)
	assert_false(first.is_empty(), "a way with no walls")
	var built: int = t.front_count
	assert_true(p.execute(TrackBuilder.route_command(p, r.id, first)).ok, "it builds")
	# An edge between two of its own pieces, both low there (not where it
	# leaves the old front end: a wall there walls the track in).
	var edge: Array = []
	for i: int in range(built + 1, t.front_count):
		var a: TrackSegment = t.segments[i]
		var b: TrackSegment = t.segments[i + 1]
		for ba: Array in a.boxes:
			for bb: Array in b.boxes:
				var side: int = World.DIRS.find(Vector2i(int(bb[0]), int(bb[1])) - Vector2i(int(ba[0]), int(ba[1])))
				if edge.is_empty() and side >= 0 and int(ba[2]) < 3 and int(bb[2]) < 3:
					edge = [Vector2i(int(ba[0]), int(ba[1])), side]
	assert_false(edge.is_empty(), "the way crosses an edge near the ground")
	if edge.is_empty():
		return
	while t.front_count > built:
		assert_true(p.execute(TrackArea.track_remove_last(r.id, true)).ok)
	var wall: int = p.world.add_edge_scenery(WALL, edge[0], int(edge[1]), 0, 0, 0, 0, false)
	assert_true(wall != 0, "the wall")
	var second: PackedStringArray = TrackBuilder.find_route(p, r, r.id)
	assert_false(second.is_empty(), "another way")
	assert_ne(second, first)
	var res: CommandResult = p.execute(TrackBuilder.route_command(p, r.id, second))
	assert_true(res.ok, "it builds: %s %s" % [res.error, res.data])
	assert_true(t.is_circuit_complete())
	assert_true(TrackArea.walls_across_track(p, t).is_empty(), "no wall across the track")
