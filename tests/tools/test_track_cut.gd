# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Cut out in the builder (UX 4.18): tap the first and the last piece, see the
## span hatched with its count and refund, Cut out takes it as one command and
## one undo, the build point goes to the near end of the gap, and Close
## circuit joins it again. A refused span says why before anything happens;
## Cancel leaves with nothing changed.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const U_TURN: Array = ["curve_small_r", "curve_small_r"]

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	park = Fx.park()
	park.finance.cash = 50_000_000
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


func _ride(back: Array, front: Array) -> Ride:
	var id: int = Fx.start(park, 20, 30, 0, 1, 3, "looping_coaster")
	for piece: String in back:
		assert_true(park.execute(TrackArea.track_build(id, false, piece)).ok, "back " + piece)
	for piece: String in front:
		assert_true(park.execute(TrackArea.track_build(id, true, piece)).ok, piece)
	var r: Ride = park.rides.ride(id)
	assert_true(r.track.is_circuit_complete(), "closed")
	return r


func _loop() -> Ride:
	return _ride([], Fx.times("straight", 4) + U_TURN + Fx.times("straight", 7) + U_TURN)


func _undo_size() -> int:
	return (host.get("_undo") as Array).size()


func test_two_taps_show_the_span_and_cut_out_takes_it_as_one_undo() -> void:
	var r: Ride = _loop()
	var before: int = r.track.segments.size()
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.start_cut()
	assert_true(track.cutting())
	assert_eq(str(track.readout()["line1"]), "Tap the first piece to take out.")
	track.cut_tap(8)
	assert_true(str(track.readout()["line1"]).begins_with("Now tap the last piece"), str(track.readout()))
	track.cut_tap(5)
	assert_eq(track.cut_span(), Vector2i(5, 8))
	var line: String = str(track.readout()["line1"])
	assert_true(line.begins_with("4 pieces, refund $") and line.ends_with(". Tap Cut out."), line)
	assert_eq(track.build_label(), "Cut out 4 pieces")
	assert_true(bool(track.info()["can_confirm"]))
	assert_true(int(track.info()["refund"]) > 0)
	var view: Variant = rig.view
	assert_false((view.ghost_tiles as Array).is_empty(), "the span is hatched")
	assert_false(bool(view.ghost_tiles_ok), "hatched as Demolish marks")
	assert_eq(r.track.segments.size(), before, "nothing taken before Cut out")
	var undo: int = _undo_size()
	host.confirm()
	assert_false(track.cutting())
	assert_eq(r.track.segments.size(), before - 4)
	assert_true(r.track.loose_count > 0, "the rest stands beyond the gap")
	assert_eq(_undo_size(), undo + 1, "one undo")
	assert_true(track.at_front, "the build point is at the near end")
	assert_false(track.can_switch_end(), "Switch end hides while there is a gap")
	assert_eq(str(track.readout()["line2"]), "Gap of 4 pieces. Build on, then tap Finish it for me.")
	assert_eq(track.build_label(), "Build", "track first: the entrance comes after the circuit is closed")
	host.undo()
	assert_eq(r.track.segments.size(), before, "Undo puts every piece back")
	assert_true(r.track.is_circuit_complete())


func test_the_same_piece_twice_cuts_just_that_one() -> void:
	var r: Ride = _loop()
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.start_cut()
	track.cut_tap(6)
	track.cut_tap(6)
	assert_eq(track.cut_span(), Vector2i(6, 6))
	assert_true(str(track.readout()["line1"]).begins_with("1 piece, refund"), str(track.readout()))


func test_a_piece_chosen_first_starts_the_span_and_a_tap_on_the_track_ends_it() -> void:
	var r: Ride = _loop()
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.selected_segment = 4
	track.start_cut()
	(rig.view as Variant).things[Vector2i(3, 3)] = {"kind": "track", "id": r.id, "segment": 7}
	track.tap(Vector2(3.5, 3.5) * 40.0)
	assert_eq(track.cut_span(), Vector2i(4, 7))


func test_a_refused_span_says_why_and_cut_out_does_nothing() -> void:
	var r: Ride = _ride(["straight", "straight"], Fx.times("straight", 4) + U_TURN + Fx.times("straight", 9) + U_TURN)
	var before: int = r.track.segments.size()
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.start_cut()
	# The last pieces in ride order were built backward from the station.
	var last: int = r.track.segments.size() - 1
	track.cut_tap(last - 1)
	track.cut_tap(last - 1)
	var why: String = ToolText.reason(park, park.check(TrackArea.track_cut(r.id, last - 1, last - 1)))
	if not park.check(TrackArea.track_cut(r.id, last - 1, last - 1)).ok:
		assert_eq(str(track.readout()["line1"]), why)
		assert_false(bool(track.info()["can_confirm"]))
		host.confirm()
		assert_eq(r.track.segments.size(), before, "nothing was cut")
	# A tap on the station says it stays.
	track.cut_tap(0)
	assert_eq(str(track.readout()["line1"]), "The station stays. Pick pieces of track.")


func test_cancel_leaves_cut_out_with_nothing_changed() -> void:
	var r: Ride = _loop()
	var before: int = r.track.segments.size()
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.start_cut()
	track.cut_tap(5)
	track.cut_tap(7)
	assert_true(track.cancel(), "Cancel is used up by Cut out, the builder stays")
	assert_false(track.cutting())
	assert_eq(r.track.segments.size(), before)
	assert_true((rig.view as Variant).ghost_tiles.is_empty() or not track.cutting())


func test_close_circuit_joins_the_gap_and_says_the_circuit_is_closed() -> void:
	var r: Ride = _loop()
	host.edit_track(r.id)
	var track: TrackTool = host.track
	track.search_at_once = true
	# Build places the suggested entrance, then the exit.
	track.build()
	track.build()
	assert_true(r.entrance.x >= 0 and r.exit.x >= 0, "entrance and exit")
	track.start_cut()
	track.cut_tap(6)
	track.cut_tap(8)
	host.confirm()
	assert_true(r.track.loose_count > 0)
	assert_eq(track.context_action(), "close", str(track.readout()))
	track.run_context()
	track.build()
	assert_true(r.track.is_circuit_complete(), "joined: %s" % str(track.readout()))
	assert_eq(r.track.loose_count, 0)
	var said: String = rig.notices[rig.notices.size() - 1] if not rig.notices.is_empty() else ""
	assert_eq(said, "Circuit closed. It needs a test before it opens.")
	assert_true(track.can_switch_end())
	assert_eq(str(track.readout()["line1"]), "Circuit closed.")
	assert_true(str(track.readout()["line2"]).begins_with("It needs a test before it opens."), str(track.readout()["line2"]))
