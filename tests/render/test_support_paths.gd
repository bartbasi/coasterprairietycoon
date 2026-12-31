# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Track supports keep out of a path's walking space: a post's pad does not
## lap over a path's edge, splayed feet do not land on a path, and a lattice
## stringer does not cross one.

const TrackLooks = preload("res://src/models/trains/track_looks.gd")

var park: Park
var g: float = 0.0


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 3)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	var w: World = park.world
	for y: int in range(19, 23):
		for x: int in range(19, 24):
			w.set_corner(x, y, 12)
	w.add_path(Vector2i(20, 20), 12, -1, PathNode.KIND_PATH, "paved")
	g = 12.0


func test_a_post_beside_a_path_keeps_its_pad_off_it() -> void:
	# Tile (21, 20) is beside the path on (20, 20); its west edge is x = 84.
	assert_true(TrackLooks._spot_clear(park.world, Vector3(86.0, g + 10.0, 82.0)), "mid tile: clear")
	assert_false(TrackLooks._spot_clear(park.world, Vector3(84.3, g + 10.0, 82.0)), "0.3 m from the path: the pad would lap over")
	assert_false(TrackLooks._spot_clear(park.world, Vector3(82.0, g + 10.0, 82.0)), "over the path")


func test_splayed_feet_stay_off_a_path() -> void:
	var top: Vector3 = Vector3(86.0, g + 20.0, 82.0)
	assert_true(TrackLooks._feet_clear(park.world, top, Vector3(1, 0, 0), 1.0, g), "narrow feet on the track's tile")
	assert_false(TrackLooks._feet_clear(park.world, top, Vector3(1, 0, 0), 2.8, g), "wide feet land on the path")


func test_no_stringer_through_a_path() -> void:
	assert_false(TrackLooks._clear_of_paths(park.world, Vector3(78.0, g + 1.5, 82.0), Vector3(86.0, g + 1.5, 82.0)), "head height over the path")
	assert_true(TrackLooks._clear_of_paths(park.world, Vector3(78.0, g + 3.5, 82.0), Vector3(86.0, g + 3.5, 82.0)), "above its clearance")
