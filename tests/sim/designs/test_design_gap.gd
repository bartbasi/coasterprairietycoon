# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A track with a gap (UX 4.18) is not saved as a design: a design keeps front
## and back pieces only, and the stretch beyond the gap would come back
## mirrored. The reason says what to do.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const U_TURN: Array = ["curve_small_r", "curve_small_r"]


## The plain loop of tests/track/test_track_gap.gd. Returns the ride id, 0
## when a piece is refused.
func _loop(p: Park) -> int:
	var id: int = Fx.start(p, 20, 30, 0, 1, 3, "looping_coaster")
	assert_ne(id, 0, "station")
	var pieces: Array = Fx.times("straight", 4) + U_TURN + Fx.times("straight", 7) + U_TURN
	for piece: String in pieces:
		var built: CommandResult = p.execute(TrackArea.track_build(id, true, piece))
		assert_true(built.ok, "%s: %s" % [piece, built.error])
		if not built.ok:
			return 0
	assert_true(p.rides.ride(id).track.is_circuit_complete(), "closed")
	return id


func test_a_track_with_a_gap_is_refused_with_a_plain_reason() -> void:
	var p: Park = Fx.park()
	var id: int = _loop(p)
	if id == 0:
		return
	var cut: CommandResult = p.execute(TrackArea.track_cut(id, 6, 10))
	assert_true(cut.ok, cut.error)
	assert_eq(p.rides.ride(id).track.loose_count, 5)
	var before: String = SaveStore.state_hash(p)
	var d: TrackDesign = TrackDesign.from_ride(p, id)
	assert_eq(d.problem, "Join the gap in the track first.")
	assert_eq(SaveStore.state_hash(p), before, "a read")


func test_the_gap_joined_again_is_no_longer_the_reason() -> void:
	var p: Park = Fx.park()
	var id: int = _loop(p)
	if id == 0:
		return
	var cut: CommandResult = p.execute(TrackArea.track_cut(id, 6, 10))
	assert_true(cut.ok, cut.error)
	for inverse: Dictionary in cut.inverse:
		var back: CommandResult = p.execute(inverse)
		assert_true(back.ok, back.error)
	assert_true(p.rides.ride(id).track.is_circuit_complete(), "closed again")
	assert_ne(TrackDesign.from_ride(p, id).problem, "Join the gap in the track first.")
