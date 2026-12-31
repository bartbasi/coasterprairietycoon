# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Finish it for me in the builder: offered however far or high the end is
## (the finisher deals with that), the words for "low" and "dead_end", the way home judged as
## if a climb the train stops on had the chain, and the plain search after a
## "stall" no chain mends, which runs a share of each frame like the main one.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	park = Fx.park()
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


func _straights(id: int, n: int) -> void:
	for i: int in n:
		assert_true(park.execute(TrackArea.track_build(id, true, "straight")).ok, "straight %d" % i)


func test_finish_shows_after_a_few_pieces_and_stays_however_far() -> void:
	var id: int = Fx.start(park, 2, 30, 0, 1, 3)
	_straights(id, TrackQueries.FINISH_MIN - 1)
	host.edit_track(id)
	var track: TrackTool = host.track
	assert_false(track.can_close(), "too few pieces past the station")
	assert_eq(track.context_action(), "")
	_straights(id, 1)
	track.refresh()
	assert_true(track.can_close(), "a few pieces are enough")
	assert_eq(track.context_label(), "Finish it for me")
	# Far from the station: still offered, no hint on the strip.
	_straights(id, 49)
	track.refresh()
	assert_true(track.can_close(), "too far is not a reason to hide it")
	assert_eq(track.context_label(), "Finish it for me")
	assert_false(str(track.readout()["line2"]).contains("Come closer"), str(track.readout()["line2"]))


func test_finish_stays_when_the_end_is_high() -> void:
	var id: int = Fx.start(park, 10, 30, 0, 1, 3)
	var ids: Array = ["slope_0_1:lift"]
	ids.append_array(Fx.times("slope_1_1:lift", 20))
	for item: String in ids:
		var parts: PackedStringArray = item.split(":")
		assert_true(park.execute(TrackArea.track_build(id, true, parts[0], parts[1])).ok, item)
	host.edit_track(id)
	var track: TrackTool = host.track
	var t: TrackRide = park.rides.ride(id).track
	assert_true(float(t.end_state(true)["z"]) > TrackQueries.CLOSE_RISE, "high enough: %s" % str(t.end_state(true)))
	assert_true(track.can_close())
	assert_eq(track.context_action(), "close")


func test_low_and_dead_end_have_words() -> void:
	var id: int = Fx.start(park, 20, 30, 0, 1, 3)
	_straights(id, 3)
	host.edit_track(id)
	var track: TrackTool = host.track
	track._search_why = "low"
	assert_eq(track._no_way_back(), "Too low to level out here. Take a piece off.")
	track._search_why = "dead_end"
	assert_eq(track._no_way_back(), "No way fits from here. Take a piece or two off and turn.")


func _finish_by_frames(track: TrackTool) -> int:
	track.close_circuit()
	var frames: int = 0
	while track.is_searching() and frames < 4000:
		track.frame(0)
		frames += 1
	return frames


func test_after_a_stall_the_finish_puts_the_chain_on_the_climb_by_itself() -> void:
	# A climb with no chain: the train stops on it. The finisher puts the chain
	# on that climb as part of the finish, over frames, and the test passes.
	var id: int = Fx.start(park, 20, 30, 0, 1, 3)
	_straights(id, 2)
	for piece: String in ["slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "curve_small_r", "curve_small_r"]:
		assert_true(park.execute(TrackArea.track_build(id, true, piece)).ok, piece)
	host.edit_track(id)
	var track: TrackTool = host.track
	if TrackCloser.walled(park, park.rides.ride(id)) != "stall":
		fail("the layout should stall first: %s" % TrackCloser.walled(park, park.rides.ride(id)))
		return
	assert_true(track.can_close())
	var frames: int = _finish_by_frames(track)
	assert_false(track.is_searching(), "done in %d frames" % frames)
	assert_eq(track.context_action(), "cancel_route", "the way home is shown")
	assert_true(bool(track.finish_state()["found"]))
	assert_eq(str(track.readout().get("warning", "")), "", "nothing to warn of: the chain comes with it")
	assert_true(track.build(), "the finish builds")
	var ride: Ride = park.rides.ride(id)
	assert_true(ride.track.is_circuit_complete())
	Fx.run_test(park, id)
	assert_eq(ride.track.test_state, TrackRide.TestState.PASSED, ride.test_fail)


func test_a_stall_no_chain_can_mend_takes_the_last_pieces_off_first() -> void:
	# A type with no chain lift, a climb with no launch before it: the train
	# stops on it and no chain can carry it. The finisher takes the pieces from
	# the climb off first, says so, and the finish passes its test.
	var id: int = Fx.start(park, 20, 30, 0, 1, 3, "storm_launch")
	assert_true(id != 0, "the station")
	_straights(id, 2)
	for piece: String in ["slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "curve_small_r", "curve_small_r"]:
		assert_true(park.execute(TrackArea.track_build(id, true, piece)).ok, piece)
	host.edit_track(id)
	var track: TrackTool = host.track
	if TrackCloser.walled(park, park.rides.ride(id)) != "stall":
		fail("the layout should stall first: %s" % TrackCloser.walled(park, park.rides.ride(id)))
		return
	assert_true(track.can_close())
	track.close_circuit()
	track.frame(0)
	track.frame(0)
	assert_true(track.is_searching(), "still searching: it works a share of each frame")
	var frames: int = _finish_by_frames(track)
	assert_false(track.is_searching(), "done in %d frames" % frames)
	var state: Dictionary = track.finish_state()
	assert_true(bool(state["found"]))
	assert_true(int(state["take_off"]) > 0, "the climb comes off")
	# Said first: all of line one when it is more than a third of the player's
	# pieces (ToolText.finish_takes_most), else the start of line two.
	var said: Dictionary = track.readout()
	var own: int = park.rides.ride(id).track.front_count + park.rides.ride(id).track.back_count
	if ToolText.finish_takes_most(int(state["take_off"]), own):
		assert_true(str(said["line1"]).begins_with(ToolText.finish_take_words(int(state["take_off"]), own)), str(said["line1"]))
	else:
		assert_true(str(said["line2"]).begins_with("Takes off your last"), str(said["line2"]))
	assert_true(track.build())
	var ride: Ride = park.rides.ride(id)
	assert_true(ride.track.is_circuit_complete())
	Fx.run_test(park, id)
	assert_eq(ride.track.test_state, TrackRide.TestState.PASSED, ride.test_fail)
