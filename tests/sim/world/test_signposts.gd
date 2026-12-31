# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Signposts (FEATURES F24): the count of working signposts covering each
## tile, a broken sign covers nothing, it comes back from a save, and the
## arrows name the three nearest ride entrances.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")
## A piece of the cross path on the guest fixture's map (y = 14).
const SIGN_AT: Vector2i = Vector2i(8, 14)


func _sign(park: Park, tile: Vector2i, edge: int = 0) -> int:
	var node: int = Fixture.node_at(park, tile)
	var r: CommandResult = park.execute(WorldArea.item_place(node, edge, "signpost"))
	assert_true(r.ok, r.error)
	park.services.refresh(park)
	return node


func test_a_signpost_covers_the_tiles_within_two() -> void:
	var park: Park = Fixture.make_park()
	park.services.refresh(park)
	assert_eq(park.services.signposts_near(SIGN_AT), 0, "none before")
	_sign(park, SIGN_AT)
	assert_eq(park.services.signposts_near(SIGN_AT), 1)
	assert_eq(park.services.signposts_near(SIGN_AT + Vector2i(2, 2)), 1, "a square of 2 tiles")
	assert_eq(park.services.signposts_near(SIGN_AT + Vector2i(3, 0)), 0, "3 tiles off is out")
	assert_eq(park.services.signposts_near(Vector2i(-1, 3)), 0, "off the map is safe")
	assert_eq(park.services.signposts_near(Vector2i(999, 3)), 0)
	# A second one 2 tiles east: the tiles between count both.
	_sign(park, SIGN_AT + Vector2i(2, 0))
	assert_eq(park.services.signposts_near(SIGN_AT + Vector2i(1, 0)), 2)
	assert_eq(park.services.signposts_near(SIGN_AT + Vector2i(4, 0)), 1)
	assert_eq(park.services.signposts_near(SIGN_AT + Vector2i(-2, 0)), 1)


func test_a_broken_signpost_does_nothing_until_it_is_mended() -> void:
	var park: Park = Fixture.make_park()
	var node: int = _sign(park, SIGN_AT)
	assert_true(park.world.break_item(node, 0))
	park.services.refresh(park)
	assert_eq(park.services.signposts_near(SIGN_AT), 0, "broken covers nothing")
	assert_true(park.world.repair_item(node, 0, false))
	park.services.refresh(park)
	assert_eq(park.services.signposts_near(SIGN_AT), 1, "mended covers again")
	# Taken away, and its undo.
	var gone: CommandResult = park.execute(WorldArea.item_remove(node, 0))
	assert_true(gone.ok, gone.error)
	park.services.refresh(park)
	assert_eq(park.services.signposts_near(SIGN_AT), 0)
	for c: Dictionary in gone.inverse:
		assert_true(park.execute(c).ok)
	park.services.refresh(park)
	assert_eq(park.services.signposts_near(SIGN_AT), 1, "undo puts it back")


func test_the_count_comes_back_from_a_save() -> void:
	var park: Park = Fixture.make_park()
	_sign(park, SIGN_AT)
	var copy: Park = SaveStore.park_from_dict(SaveStore.park_to_dict(park), park.defs)
	assert_not_null(copy)
	copy.services.refresh(copy)
	assert_eq(copy.services.signposts_near(SIGN_AT), 1)
	assert_eq(SaveStore.state_hash(copy), SaveStore.state_hash(park))


func _ride_with_entrance(park: Park, x: int, y: int, entrance: Vector2i) -> Ride:
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", x, y, 0))
	assert_true(placed.ok, placed.error)
	var ride: Ride = park.rides.ride(int(placed.data.get("id", 0)))
	ride.entrance = entrance
	return ride


func test_the_arrows_name_the_three_nearest_ride_entrances() -> void:
	var park: Park = Fixture.make_park()
	var far: Ride = _ride_with_entrance(park, 1, 1, Vector2i(2, 4))
	var near: Ride = _ride_with_entrance(park, 16, 16, Vector2i(10, 16))
	var mid: Ride = _ride_with_entrance(park, 16, 4, Vector2i(14, 10))
	var tie: Ride = _ride_with_entrance(park, 1, 16, Vector2i(6, 18))
	var none: Ride = _ride_with_entrance(park, 16, 9, Vector2i(-1, -1))
	assert_not_null(none)
	var arrows: Array[Dictionary] = Signposts.nearest_rides(park, SIGN_AT)
	assert_eq(arrows.size(), 3)
	# near: (2, 2) away; tie: (-2, 4); mid: (6, -4); far: (-6, -10).
	assert_eq(int(arrows[0]["ride"]), near.id)
	assert_eq(int(arrows[1]["ride"]), tie.id)
	assert_eq(int(arrows[2]["ride"]), mid.id)
	assert_eq(str(arrows[0]["name"]), near.name)
	assert_eq(arrows[0]["entrance"], Vector2i(10, 16))
	assert_near((arrows[0]["to"] as Vector2).x, 0.7071, 0.001, "pointing toward the entrance")
	assert_near((arrows[0]["to"] as Vector2).y, 0.7071, 0.001)
	# The same in a second run, and a tie goes to the lower ride id.
	assert_eq(JSON.stringify(Signposts.nearest_rides(park, SIGN_AT)), JSON.stringify(arrows))
	var twin: Ride = _ride_with_entrance(park, 18, 1, Vector2i(10, 12))
	var again: Array[Dictionary] = Signposts.nearest_rides(park, SIGN_AT)
	assert_true(twin.id > near.id)
	assert_eq(int(again[0]["ride"]), near.id, "the same distance: the lower id first")
	assert_eq(int(again[1]["ride"]), twin.id)
	assert_true(far.id > 0)


func test_reading_the_arrows_changes_nothing() -> void:
	var park: Park = Fixture.make_park()
	_ride_with_entrance(park, 16, 16, Vector2i(10, 16))
	var before: String = SaveStore.state_hash(park)
	Signposts.nearest_rides(park, SIGN_AT)
	assert_eq(SaveStore.state_hash(park), before)
