# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Ends no way home can reach, found at once, and what stands in the way, for
## the words (TrackCloser.walled, walled_by, station_walled). From hand
## started coasters on the hills of real parks (tests/track/hill_starts_eval.gd):
## a station dug into a slope, a station backed into a corner of trees and a
## path, and a climb at the type's height limit.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## A hill right behind a station: the tile behind its first tile is 3 m high,
## the station stands at 0, so no last piece fits there. The search is not
## even started, and the words can name the hill. The station ghost says it
## before anything is built.
func test_a_station_dug_into_a_hill_is_walled_at_once() -> void:
	var p: Park = Fx.park()
	# The station runs east from (30, 30); the tile behind is (29, 30). Its
	# west corners go up to 3 m: its top is 3, the station's tiles stay at 0.
	p.world.set_corner(29, 30, 3)
	p.world.set_corner(29, 31, 3)
	var cmd: Dictionary = TrackArea.track_start("looping_coaster", 30, 30, 0, 1, 6)
	assert_true(p.check(cmd).ok, "the station itself fits")
	assert_eq(TrackCloser.station_walled(p, cmd), {"end": "station", "by": "hill"}, "the ghost says so first")
	var id: int = Fx.start(p, 30, 30, 0, 1)
	var r: Ride = p.rides.ride(id)
	assert_eq(TrackCloser.walled(p, r), "station")
	assert_eq(TrackCloser.walled_by(p, r), "hill")
	var c: TrackCloser = TrackCloser.new(p, id)
	assert_true(c.step(), "done in one step")
	assert_eq(c.why, "station")
	assert_eq(c.nodes, 0, "no search")
	# Open ground: nothing to say.
	var q: Park = Fx.park()
	assert_eq(TrackCloser.station_walled(q, cmd), {}, "room at both ends")


## The back of a station boxed in: the tile behind it is clear, so a last
## piece fits there, but trees stand on every tile around that one, so no
## piece fits before it. Found at once, where the search used to run out of
## nodes from every end (Cinderpeak Caldera, 258000 nodes and 12 s for a no).
func test_a_station_backed_into_a_corner_is_walled_at_once() -> void:
	var p: Park = Fx.park()
	# The station runs west from (30, 30) to (25, 30): its back is (31, 30).
	for t: Vector2i in [Vector2i(31, 29), Vector2i(31, 31), Vector2i(32, 29), Vector2i(32, 30), Vector2i(32, 31)]:
		p.world.add_scenery("tree_maple", t, 1, 0, 0, 8, 0, 0, 0, true)
	var id: int = Fx.start(p, 30, 30, 0, 3)
	assert_true(id > 0, "the station fits")
	var r: Ride = p.rides.ride(id)
	assert_eq(Fx.build(p, id, 0, 0, 0), "straight")
	assert_eq(Fx.build(p, id, 0, 0, 0), "straight")
	assert_eq(TrackCloser.walled(p, r), "station", "nothing fits before the last piece")
	assert_eq(TrackCloser.walled_by(p, r), "scenery", "trees")
	var c: TrackCloser = TrackCloser.new(p, id)
	assert_true(c.step(), "done in one step")
	assert_eq(c.why, "station")
	assert_eq(c.nodes, 0, "no search")
	# One tree less and there is a way in: the search goes on, and finds it.
	var q: Park = Fx.park()
	for t: Vector2i in [Vector2i(31, 29), Vector2i(31, 31), Vector2i(32, 29), Vector2i(32, 31)]:
		q.world.add_scenery("tree_maple", t, 1, 0, 0, 8, 0, 0, 0, true)
	var id2: int = Fx.start(q, 30, 30, 0, 3)
	Fx.build(q, id2, 0, 0, 0)
	Fx.build(q, id2, 0, 0, 0)
	assert_eq(TrackCloser.walled(q, q.rides.ride(id2)), "", "a straight fits behind the last piece")
	var c2: TrackCloser = TrackCloser.new(q, id2)
	assert_false(c2.run_all().is_empty(), "a way home through the gap: " + c2.why)


## When both ends are walled the station's end is said: taking pieces off the
## open end makes no room behind the station when something else than the
## ride's own track stands there.
func test_the_station_end_is_said_before_the_open_end() -> void:
	var p: Park = Fx.park()
	# Facing the map's edge (north from (20, 5)), with a tree right behind.
	p.world.add_scenery("tree_maple", Vector2i(20, 6), 1, 0, 0, 8, 0, 0, 0, true)
	var id: int = Fx.start(p, 20, 5, 0, 0)
	assert_true(id > 0, "the station fits")
	var r: Ride = p.rides.ride(id)
	assert_eq(TrackCloser.walled(p, r), "station")
	assert_eq(TrackCloser.walled_by(p, r), "scenery")
	# With the tree gone, the open end is the one.
	var q: Park = Fx.park()
	var id2: int = Fx.start(q, 20, 5, 0, 0)
	assert_eq(TrackCloser.walled(q, q.rides.ride(id2)), "front")
	assert_eq(TrackCloser.walled_by(q, q.rides.ride(id2)), "edge")


## The open end at the land's edge, for sale or not, and a climb at the
## type's height limit: walled_by names each.
func test_the_open_end_names_the_land_the_fence_and_the_height() -> void:
	var p: Park = Fx.park()
	# Not owned from y = 0 to 20, and for sale: a station running north from
	# (30, 26) ends at y = 21, so the next tile north is not the park's yet.
	p.world.set_owned_rect(Rect2i(0, 0, 64, 21), false)
	p.world.set_sale_rect(Rect2i(0, 0, 64, 21), 5000)
	var id: int = Fx.start(p, 30, 26, 0, 0)
	assert_true(id > 0, "the station fits")
	var r: Ride = p.rides.ride(id)
	assert_eq(TrackCloser.walled(p, r), "front")
	assert_eq(TrackCloser.walled_by(p, r), "land")
	assert_eq(TrackCloser.station_walled(p, TrackArea.track_start("looping_coaster", 30, 26, 0, 0, 6)), {"end": "front", "by": "land"})
	# The same land never for sale: the park's fence.
	p.world.set_sale_rect(Rect2i(0, 0, 64, 21), 0)
	assert_eq(TrackCloser.walled_by(p, r), "fence")
	assert_eq(TrackCloser.station_walled(p, TrackArea.track_start("looping_coaster", 30, 26, 0, 0, 6)), {"end": "front", "by": "fence"})
	# The junior coaster's 16 m: after six gentle climbs the end is at 15 m
	# and every piece on from a climb goes 2 m higher or more
	# (test_track_closer, test_an_end_at_the_height_limit_still_climbing_is_walled).
	var q: Park = Fx.park()
	var ids: Array = ["slope_0_1:lift"]
	for i: int in 6:
		ids.append("slope_1_1:lift")
	var at: Ride = Fx.layout(q, 10, 40, 0, ids, false, true, "junior_coaster")
	assert_not_null(at, "seven gentle climbs")
	if at == null:
		return
	assert_eq(TrackCloser.walled(q, at), "front")
	assert_eq(TrackCloser.walled_by(q, at), "height")


## A shuttle never closes, so its station ghost has nothing to say; nor has
## a command that names no tracked type.
func test_the_ghost_check_leaves_shuttles_lines_and_bad_commands_alone() -> void:
	var p: Park = Fx.park()
	p.world.set_corner(29, 30, 3)
	p.world.set_corner(29, 31, 3)
	# The twin spike runs only as a shuttle (track "modes").
	assert_eq(Fx.library().ride("twin_spike").track.get("modes", []), ["shuttle"], "a shuttle type")
	assert_eq(TrackCloser.station_walled(p, TrackArea.track_start("twin_spike", 30, 30, 0, 1, 6)), {}, "a shuttle")
	# The chairlift is a line, a station at each end: it never closes either.
	assert_eq(Fx.library().ride("chairlift").track.get("line", false), true, "a line type")
	assert_eq(TrackCloser.station_walled(p, TrackArea.track_start("chairlift", 30, 30, 0, 1, 6)), {}, "a line")
	assert_eq(TrackCloser.station_walled(p, TrackArea.track_start("looping_coaster", 30, 30, 0, 1, 6)).get("end", ""), "station", "where a coaster is walled in")
	assert_eq(TrackCloser.station_walled(p, TrackArea.track_start("carousel", 30, 30, 0, 1, 6)), {})
	assert_eq(TrackCloser.station_walled(p, {"def": "looping_coaster", "x": 30}), {})
	assert_eq(TrackCloser.station_walled(p, TrackArea.track_start("looping_coaster", 30, 30, 0, 7, 6)), {})


## The finger tester's start in Pinecone Hollow (QA seventh round, finding 6):
## the junior coaster's station on the rim of the pit at (20, 30) facing
## east, and Up with the chain five times. The station stands at 14 m and the
## ground behind it at 15 m, so no way can come in: walled at the station by
## the hill, and the ghost says so before anything is built.
func test_the_finger_testers_start_names_the_hill() -> void:
	var lib: DefLibrary = Fx.library()
	var p: Park = Park.new(lib, 1)
	p.scenario.start(p, lib.scenario("s03_pinecone_hollow"))
	var cmd: Dictionary = TrackArea.track_start("junior_coaster", 18, 30, 14, 1, 6)
	assert_true(p.check(cmd).ok, "the station fits: " + p.check(cmd).error)
	assert_eq(TrackCloser.station_walled(p, cmd), {"end": "station", "by": "hill"})
	var res: CommandResult = p.execute(cmd)
	var r: Ride = p.rides.ride(int(res.data.get("id", 0)))
	assert_not_null(r, "built")
	if r == null:
		return
	var sel: Dictionary = TrackBuilder.target(0, 1, 0, "medium", "", "lift")
	for k: int in 5:
		assert_true(p.execute(TrackBuilder.next_piece(p, r.id, true, sel)).ok, "climb %d" % k)
	assert_eq(TrackCloser.walled(p, r), "station")
	assert_eq(TrackCloser.walled_by(p, r), "hill")
