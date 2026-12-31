# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A guest near a working signpost sees rides 16 tiles further (FEATURES
## F24, DESIGN 7.8): a guest with no map beside a sign knows a ride 45 tiles
## away, one away from the sign does not, and a broken sign does nothing.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
const SIZE: int = 64
## The path the guests stand on runs along y = 10 from x = 4 to x = 12.
const ROW: int = 10


## [park, ride, sign node]: a long path, a carousel whose entrance is 45
## tiles east of (5, ROW), and a signpost on the path at (5, ROW).
func _park() -> Array:
	var park: Park = Park.new(Fixture.library(), 3)
	var w: World = park.world
	w.setup(SIZE, SIZE, 0)
	w.set_owned_rect(Rect2i(0, 0, SIZE, SIZE), true)
	park.finance.add(park, "L01", 5000000)
	var line: PackedInt32Array = PackedInt32Array()
	for x: int in range(4, 13):
		line.append(w.add_path(Vector2i(x, ROW), 0, -1, PathNode.KIND_PATH, "paved").id)
	w.link_paths(line)
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 52, ROW, 0))
	assert_true(placed.ok, placed.error)
	var ride: Ride = park.rides.ride(int(placed.data.get("id", 0)))
	ride.entrance = Vector2i(50, ROW)
	var sign_node: int = Fixture.node_at(park, Vector2i(5, ROW))
	var r: CommandResult = park.execute(WorldArea.item_place(sign_node, 0, "signpost"))
	assert_true(r.ok, r.error)
	park.services.refresh(park)
	return [park, ride, sign_node]


func test_a_guest_beside_a_signpost_knows_a_ride_further_off() -> void:
	var made: Array = _park()
	var park: Park = made[0]
	var ride: Ride = made[1]
	var sight: int = GuestStore.sight_tiles(park, ride)
	assert_true(sight < 45 and sight + Signposts.SIGHT_BONUS >= 45, "45 tiles is past plain sight only: %d" % sight)
	# A lone piece of path 45 tiles south of the entrance, far from the sign.
	park.world.add_path(Vector2i(50, ROW + 45), 0, -1, PathNode.KIND_PATH, "paved")
	park.services.refresh(park)
	var away: Guest = Fixture.guest_on(park, Vector2i(50, ROW + 45))
	assert_eq(park.services.signposts_near(Vector2i(50, ROW + 45)), 0)
	assert_eq(int(park.guests.why_not(park, ride.id).get("unknown", -1)), 1, "away from the sign it does not know the ride")
	away.node = Fixture.node_at(park, Vector2i(5, ROW))
	away.from_node = away.node
	assert_eq(int(park.guests.why_not(park, ride.id).get("unknown", -1)), 0, "beside the sign, 45 tiles off, it knows it")


func test_a_guest_far_from_any_signpost_does_not_know_it() -> void:
	var made: Array = _park()
	var park: Park = made[0]
	var ride: Ride = made[1]
	var sign_node: int = made[2]
	var g: Guest = Fixture.guest_on(park, Vector2i(5, ROW))
	assert_true(park.world.break_item(sign_node, 0))
	park.services.refresh(park)
	assert_eq(int(park.guests.why_not(park, ride.id).get("unknown", -1)), 1, "a broken sign does nothing")
	assert_true(park.world.repair_item(sign_node, 0, false))
	park.services.refresh(park)
	assert_eq(int(park.guests.why_not(park, ride.id).get("unknown", -1)), 0)
	assert_true(g.id >= 0)


func test_a_guest_with_a_map_knows_it_anyway() -> void:
	var made: Array = _park()
	var park: Park = made[0]
	var ride: Ride = made[1]
	assert_true(park.world.break_item(int(made[2]), 0))
	park.services.refresh(park)
	var g: Guest = Fixture.guest_on(park, Vector2i(5, ROW))
	g.items.append(GuestStore.ITEM_MAP)
	assert_eq(int(park.guests.why_not(park, ride.id).get("unknown", -1)), 0)
