# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Mister reach (FEATURES F10): a working queue mister covers the queue pieces
## of its ride's line within 4 pieces along it, like a queue screen.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## The fixture park with a carousel and a twelve piece line from its entrance
## east along y 7 and down x 20 to the cross path, with a mister on the first
## piece, (15, 7). Returns [park, ride id, mister node].
func _setup() -> Array:
	var park: Park = Fixture.make_park()
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 14, 3, 0))
	assert_true(placed.ok, "carousel: %s" % placed.error)
	var ride: int = int(placed.data.get("id", 0))
	assert_true(park.execute(RideArea.ride_gate(ride, "entrance", 15, 6, 2)).ok, "entrance")
	var tiles: Array = []
	for x: int in range(15, 21):
		tiles.append([x, 7, 0, -1])
	for y: int in range(8, 14):
		tiles.append([20, y, 0, -1])
	assert_true(park.execute(WorldArea.path_place(tiles, PathNode.KIND_QUEUE, "paved")).ok, "queue")
	var node: int = Fixture.node_at(park, Vector2i(15, 7))
	var item: CommandResult = park.execute(WorldArea.item_place(node, 1, "queue_mister"))
	assert_true(item.ok, "mister: %s" % item.error)
	park.rides.refresh_links(park, park.rides.ride(ride))
	park.services.mark_dirty()
	park.services.refresh(park)
	return [park, ride, node]


func test_a_mister_covers_four_pieces_along_its_line() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	var line: PackedInt32Array = park.rides.ride(s[1]).queue_nodes
	assert_eq(line.size(), 12, "the whole line")
	for x: int in range(15, 20):
		assert_true(park.services.mister_covers(Vector2i(x, 7)), "covered: %d" % x)
	assert_false(park.services.mister_covers(Vector2i(20, 7)), "five pieces away is not")
	assert_false(park.services.screen_covers(Vector2i(15, 7)), "a mister is not a screen")


func test_a_broken_mister_covers_nothing() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	assert_true(park.world.break_item(int(s[2]), 1))
	park.services.mark_dirty()
	park.services.refresh(park)
	assert_false(park.services.mister_covers(Vector2i(15, 7)))


func test_mister_reach_is_off_the_map_safe() -> void:
	var s: Array = _setup()
	var park: Park = s[0]
	assert_false(park.services.mister_covers(Vector2i(-1, 3)))
	assert_false(park.services.mister_covers(Vector2i(9999, 3)))
