# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## RideMove.check_as_closed: the check of a move as if the ride were closed
## and empty, for a tool that wants to know before it closes an open ride
## whether the move back can pass. The command keeps its state check.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"
const Z: int = 12
const AT: Vector2i = Vector2i(40, 40)


## A coaster moved 20 tiles west and opened: [park, ride, undo, old tile].
func _moved_and_open() -> Array:
	var p: Park = Fx.park(96, Z)
	var d: TrackDesign = p.defs.designs[HOPPER]
	var res: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 1))
	if not res.ok:
		fail("setup: %s %s" % [res.error, res.data])
		return []
	var r: Ride = p.rides.ride(int(res.data["id"]))
	var old: Vector2i = r.track.station_tile
	var moved: CommandResult = p.execute(RideMove.ride_move(r.id, AT.x - 20, AT.y, Z, 1))
	if not moved.ok or moved.inverse.is_empty():
		fail("moved: %s %s" % [moved.error, moved.data])
		return []
	r.state = Ride.State.OPEN
	return [p, r, moved.inverse[0], old]


func test_an_open_ride_whose_old_place_is_free_passes_as_closed() -> void:
	var made: Array = _moved_and_open()
	if made.is_empty():
		return
	var p: Park = made[0]
	var back: Dictionary = made[2]
	assert_eq(p.check(back).error, "not_closed", "the command keeps its state check")
	var res: CommandResult = RideMove.check_as_closed(p, back)
	assert_true(res.ok, "%s %s" % [res.error, res.data])


func test_something_built_on_the_old_place_blocks_it() -> void:
	var made: Array = _moved_and_open()
	if made.is_empty():
		return
	var p: Park = made[0]
	var back: Dictionary = made[2]
	var old: Vector2i = made[3]
	var built: CommandResult = p.execute(WorldArea.path_place([[old.x, old.y, p.world.tile_top(old), -1]], PathNode.KIND_PATH, "paved"))
	assert_true(built.ok, "a path on the old place: %s %s" % [built.error, built.data])
	var res: CommandResult = RideMove.check_as_closed(p, back)
	assert_false(res.ok, "the old place is taken")
	assert_ne(res.error, "not_closed", "and it says why, not the state: %s" % res.error)


func test_asking_changes_nothing() -> void:
	var made: Array = _moved_and_open()
	if made.is_empty():
		return
	var p: Park = made[0]
	var r: Ride = made[1]
	var back: Dictionary = made[2]
	var before: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true).sha256_text()
	var hash: String = SaveStore.state_hash(p)
	RideMove.check_as_closed(p, back)
	RideMove.check_as_closed(p, back)
	assert_eq(SaveStore.state_hash(p), hash)
	assert_eq(JSON.stringify(SaveStore.park_to_dict(p), "", true, true).sha256_text(), before)
	assert_eq(r.state, Ride.State.OPEN, "still open")
	assert_false(p.world.ghost_on, "no ghost left")
	assert_eq(p.world.ghost_ride, 0)
