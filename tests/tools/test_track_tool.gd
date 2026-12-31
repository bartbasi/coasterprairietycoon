# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The track builder's actions (UX 4.2 to 4.20), against a stand-in builder.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const FakeQueries: GDScript = preload("res://tests/tools/fakes/fake_queries.gd")

var rig: Variant
var host: ToolHost
var queries: Variant
var track: TrackTool


func before_each() -> void:
	rig = Rig.new()
	host = rig.host
	var def: RideDef = rig.park.add_ride_def("steel_coaster", Vector2i(1, 1), "tracked")
	def.name = "Steel coaster"
	queries = FakeQueries.new()
	host.track_queries = queries
	host.start_track("steel_coaster")
	track = host.track
	# Most tests run the closing search inside the tap; the deferral has its own tests.
	track.search_at_once = true


func after_each() -> void:
	rig.free_all()


## Places the station where it starts and returns the ride id.
func _station() -> int:
	assert_true(track.build(), "station built")
	return track.ride_id


func _last(type: String) -> Dictionary:
	var list: Array[Dictionary] = rig.park.commands_of(type)
	return list[list.size() - 1] if not list.is_empty() else {}


func test_station_ghost_is_6_tiles_toward_the_lower_right() -> void:
	assert_true(track.placing_station)
	var tiles: Array[Vector2i] = track.station_tiles()
	assert_eq(tiles.size(), 6)
	# The fake camera has screen x as east, so lower right runs east (dir 1).
	assert_eq(tiles[1] - tiles[0], Vector2i(1, 0))
	assert_true(tiles.has(Vector2i(8, 8)), "around the middle of the free view")
	assert_eq(track.build_label(), "Build station", "short enough for the big button; the cost is on the strip")


func test_station_controls_turn_raise_and_lengthen() -> void:
	track.select("turn", 1)
	assert_eq(track.station_tiles()[1] - track.station_tiles()[0], Vector2i(0, 1), "Right turns it 90 degrees")
	track.select("bank", 1)
	assert_eq(track.station_tiles().size(), 7, "Longer")
	track.select("bank", 0)
	assert_eq(track.station_tiles().size(), 6, "Default length")
	track.select("slope", 1)
	_station()
	var start: Dictionary = _last("track_start")
	assert_eq(start["z"], 5, "1 m above the 4 m ground")
	assert_eq(start["dir"], 2)
	assert_eq(start["length"], 6)


func test_tap_moves_the_station() -> void:
	rig.tap(Vector2i(12, 12))
	assert_true(track.station_tiles().has(Vector2i(12, 12)))


func test_station_build_starts_the_ride_and_tags_its_undo() -> void:
	var id: int = _station()
	assert_ne(id, 0)
	assert_false(track.placing_station)
	assert_eq(track.selection["turn"], 0)
	assert_true(host.can_undo())
	assert_true(rig.cam.focused.size() > 0, "the camera follows the build point")


func test_build_follows_the_selection_and_keeps_it() -> void:
	_station()
	track.select("slope", 1)
	assert_true(track.build())
	assert_true(track.build())
	var built: Array[Dictionary] = rig.park.commands_of("track_build")
	assert_eq(built.size(), 2)
	assert_eq(built[0]["piece"], "t0_s1_b0_medium")
	assert_eq(built[1]["piece"], "t0_s1_b0_medium", "the selection stays after Build")
	var last_focus: Vector3 = rig.cam.focused[rig.cam.focused.size() - 1]
	assert_true(last_focus.x > 0.0, "the camera moved on with the build point")


func test_the_third_tap_on_build_tells_about_the_hold_once() -> void:
	TrackTool.hold_told = false
	_station()
	track.select("slope", 1)
	for i: int in 3:
		rig.advance(800)
		assert_true(track.build())
	assert_true(rig.notices.has(TrackTool.HOLD_TIP), "told on the third tap: %s" % str(rig.notices))
	var told: int = rig.notices.count(TrackTool.HOLD_TIP)
	for i: int in 3:
		rig.advance(800)
		track.build()
	assert_eq(rig.notices.count(TrackTool.HOLD_TIP), told, "once a run")
	TrackTool.hold_told = true


func test_a_player_who_holds_build_is_never_told() -> void:
	TrackTool.hold_told = false
	_station()
	for i: int in 4:
		rig.advance(250)
		track.build()
	assert_false(rig.notices.has(TrackTool.HOLD_TIP))
	assert_true(TrackTool.hold_told)


func test_bank_follows_turn_and_the_active_curve_cycles_size() -> void:
	_station()
	track.select("turn", -1)
	assert_eq(track.selection["bank"], -1, "leans into a left curve")
	track.select("turn", -1)
	assert_eq(track.selection["size"], "large", "tap again: the next size")
	track.select("turn", 0)
	assert_eq(track.selection["bank"], 0)
	track.bank_follows_turn = false
	track.select("turn", 1)
	assert_eq(track.selection["bank"], 0)


func test_sizes_cycle_only_through_allowed_ones() -> void:
	queries.opts = {"sizes": {"small": "ok", "medium": "ok"}, "banks": {0: "ok", 1: "ok"}}
	_station()
	track.select("turn", 1)
	track.select("turn", 1)
	assert_eq(track.selection["size"], "small")
	track.select("turn", 1)
	assert_eq(track.selection["size"], "medium")


func test_steep_twice_gives_vertical_only_where_allowed() -> void:
	queries.opts = {"slopes": [-2, -1, 0, 1, 2, 3]}
	_station()
	track.select("slope", 2)
	track.select("slope", 2)
	assert_eq(track.selection["slope"], 3)
	track.select("slope", -2)
	track.select("slope", -2)
	assert_eq(track.selection["slope"], -2, "no vertical down on this type")


func test_lean_twice_gives_level_2_where_allowed() -> void:
	queries.opts = {"banks": [-2, -1, 0, 1, 2]}
	_station()
	track.select("bank", 1)
	track.select("bank", 1)
	assert_eq(track.selection["bank"], 2)


func test_no_piece_disables_build_and_says_why() -> void:
	_station()
	track.select("slope", 2)
	track.select("turn", 1)
	assert_false(track.readout()["ok"])
	assert_eq(track.readout()["line1"], "This coaster can't turn while climbing steeply. Pick Up or Flat to turn.")
	assert_false(track.build())
	assert_false(track.can_repeat())


func test_refused_ghost_cannot_be_built() -> void:
	_station()
	rig.park.refused_types.append("track_build")
	track.refresh()
	assert_false(rig.view.ghost_track_ok)
	assert_eq(track.readout()["line1"], "Blocked by scenery at 4 m.")
	assert_false(track.build())


func test_lift_drops_on_a_downward_piece() -> void:
	_station()
	track.select("slope", 1)
	track.select("modifier", "lift")
	assert_eq(track.selection["modifier"], "lift")
	track.select("slope", -1)
	assert_eq(track.selection["modifier"], "", "lift turned off by itself")
	assert_true(str(track.readout()["line1"]).begins_with("Lift off: the track goes down here."))


func test_element_is_one_shot_and_stops_a_held_build() -> void:
	_station()
	track.select("slope", 1)
	track.select("element", "loop")
	assert_eq(_piece_of_ghost(), "loop")
	assert_true(track.build())
	assert_eq(_last("track_build")["piece"], "loop")
	assert_eq(track.selection["element"], "")
	assert_eq(track.selection["slope"], 1, "the selection from before the element is back")
	assert_false(track.can_repeat(), "a held Build stops after an element")


func _piece_of_ghost() -> String:
	return str(track._ghost_cmd.get("piece", ""))


func test_held_build_through_the_keyboard_repeats() -> void:
	_station()
	rig.key(KEY_SPACE)
	assert_eq(rig.park.commands_of("track_build").size(), 1, "one at once")
	rig.advance(399)
	assert_eq(rig.park.commands_of("track_build").size(), 1)
	rig.advance(2)
	assert_eq(rig.park.commands_of("track_build").size(), 2, "first repeat at 400 ms")
	rig.advance(250)
	rig.advance(250)
	assert_eq(rig.park.commands_of("track_build").size(), 4, "then every 250 ms")
	rig.key(KEY_SPACE, false)
	rig.advance(500)
	assert_eq(rig.park.commands_of("track_build").size(), 4)


func test_builder_keys_change_the_selection() -> void:
	_station()
	rig.key(KEY_Q)
	assert_eq(track.selection["turn"], -1)
	rig.key(KEY_R)
	rig.key(KEY_R)
	assert_eq(track.selection["slope"], 2)
	rig.key(KEY_S)
	assert_eq(track.selection["bank"], 0)
	rig.key(KEY_TAB)
	assert_false(track.at_front)


func test_demolish_last_and_undo_are_per_ride() -> void:
	var id: int = _station()
	track.build()
	track.demolish_last()
	var removed: Dictionary = _last("track_remove_last")
	assert_eq(removed["ride"], id)
	assert_true(host.can_undo())
	# A change somewhere else in the park blocks this ride's Undo.
	host.run(WorldArea.path_place([[1, 1, 4, -1]], PathNode.KIND_PATH, "paved"), "Path, 1 tile")
	assert_false(host.can_undo())
	assert_eq(host.undo_text(), "The last change was not on this ride.")


func test_opened_ride_asks_before_demolish_last() -> void:
	_station()
	track.build()
	rig.park.rides.ride(track.ride_id).opened_tick = 10
	assert_ne(track.demolish_warning(), "")
	track.demolish_last()
	assert_eq(rig.park.commands_of("track_remove_last").size(), 0)
	track.demolish_confirmed = true
	track.demolish_last()
	assert_eq(rig.park.commands_of("track_remove_last").size(), 1)


func test_switch_end_builds_backward() -> void:
	_station()
	track.switch_end()
	track.build()
	assert_false(_last("track_build")["front"])
	assert_true(str(track.readout()["line1"]).begins_with("Building backward: "))


func test_close_circuit_shows_the_route_and_builds_one_batch() -> void:
	var id: int = _station()
	queries.route = TrackArea.track_batch(id, [TrackArea.track_build(id, true, "a"), TrackArea.track_build(id, true, "b"), TrackArea.track_build(id, true, "c")])
	track.refresh()
	assert_true(track.can_close())
	assert_eq(track.context_action(), "close")
	assert_eq(track.context_label(), "Finish it for me")
	assert_eq(queries.searches, 0, "offering it does not search")
	track.run_context()
	assert_eq(track.build_label(), "Build 3 pieces")
	assert_eq(rig.view.ghost_track_count, 3, "the whole route is one ghost")
	assert_true(track.build())
	assert_eq(rig.park.commands_of("track_batch").size(), 1)
	assert_true(track.readout()["closed"])
	assert_eq(track.context_action(), "test")
	assert_not_null(track.gates, "entrance and exit marks are up")
	assert_true(track.gates.spots.size() > 0)


func test_close_circuit_with_no_way_back_says_so() -> void:
	_station()
	queries.near = true
	track.refresh()
	assert_eq(track.context_action(), "close")
	track.run_context()
	assert_eq(queries.searches, 1)
	assert_eq(track.context_action(), "close", "still piece by piece")


func test_test_runs_the_test_command() -> void:
	var id: int = _station()
	rig.park.rides.ride(id).track.closed = true
	track.refresh()
	track.run_context()
	assert_eq(_last("ride_test")["ride"], id)
	assert_eq(track.context_action(), "stop_test")
	assert_false(host.can_undo() and host.undo_text().contains("test"), "a test is not on the undo stack")


func test_undoing_the_station_goes_back_to_placing_it() -> void:
	_station()
	# The fake leaves the ride in place on undo, so remove it as the real undo would.
	var id: int = track.ride_id
	host.undo()
	rig.park.rides.by_id.erase(id)
	track.refresh()
	assert_true(track.placing_station)
	assert_eq(track.ride_id, 0)


func test_leaving_keeps_the_ride_and_says_so() -> void:
	var id: int = _station()
	host.cancel()
	assert_eq(host.tool_name(), "")
	assert_eq(rig.notices[rig.notices.size() - 1], "Big Loop isn't finished. Tap it to keep building.")
	host.edit_track(id)
	assert_eq(host.track.ride_id, id)
	assert_false(host.track.placing_station)


func test_readout_has_every_key() -> void:
	_station()
	var r: Dictionary = track.readout()
	for key: String in ["line1", "line2", "ok", "cost", "spent", "length", "height", "pieces", "closed", "testing"]:
		assert_true(r.has(key), key)
	assert_eq(r["line2"], "Ride $0. Cash $10,000.")


func test_pan_turns_follow_off_and_build_turns_it_back_on() -> void:
	_station()
	rig.drag([Vector2i(1, 1), Vector2i(2, 1)])
	assert_false(host.follow)
	host.recenter()
	assert_true(host.follow)


func test_build_places_the_suggested_gates_after_closing() -> void:
	var id: int = _station()
	queries.route = TrackArea.track_batch(id, [TrackArea.track_build(id, true, "a")])
	track.refresh()
	track.close_circuit()
	track.build()
	assert_eq(track.build_label(), "Place entrance")
	assert_true(track.readout()["ok"])
	assert_true(track.build())
	assert_eq(track.build_label(), "Place exit")
	assert_true(track.build())
	assert_eq(rig.park.commands_of("ride_gate").size(), 2)
	assert_eq(track.build_label(), "Build")


## UX 4.10: the train's speed where the next piece starts, in line 2.
func test_the_strip_says_how_fast_the_train_is_here() -> void:
	queries.speed = 14.2
	_station()
	var r: Dictionary = track.readout()
	# No drop yet, so no "Heading for": the speed leads, cost and cash follow.
	assert_true(str(r["line2"]).begins_with("About 14 m/s here. Ride "), str(r["line2"]))
	assert_near(float(r["speed"]), 14.2, 0.001)
	# Short enough for the phone strip (388 dp at 14 sp), even with a big park.
	# With a heading in front, the strip cuts from the end: cash goes first.
	rig.park.finance.cash = 4_100_000_00
	assert_true(str(track.readout()["line2"]).length() <= 52, str(track.readout()["line2"]))


func test_no_estimate_means_no_speed_and_no_warning() -> void:
	_station()
	var r: Dictionary = track.readout()
	assert_false(str(r["line2"]).contains("m/s"))
	assert_eq(r["warning"], "")


func test_a_sharp_curve_warns_but_still_builds() -> void:
	queries.speed = 18.0
	_station()
	track.select("turn", 1)
	track.select("size", "medium")
	track.select("bank", 0)
	var r: Dictionary = track.readout()
	assert_eq(r["warning"], "Too sharp at this speed. Lean it, or use a larger curve.")
	assert_true(r["ok"], "a warning, not a refusal")
	assert_true(track.build())


func test_a_train_that_may_stall_is_warned() -> void:
	queries.speed = 3.0
	queries.stalls = true
	_station()
	track.select("slope", 1)
	assert_eq(track.readout()["warning"], "The train may not make it up here.")


func test_a_hard_dip_is_warned() -> void:
	queries.speed = 20.0
	queries.g_vert = 5.2
	_station()
	assert_eq(track.readout()["warning"], "Too hard a dip at this speed. Change slope more gently.")


func test_a_new_curve_starts_at_a_size_and_lean_that_suit_the_speed() -> void:
	queries.speed = 10.0
	_station()
	track.select("turn", 1)
	assert_eq(track.selection["size"], "medium", "slow: the usual curve")
	assert_eq(track.selection["bank"], 1)
	track.select("turn", 0)
	queries.speed = 18.0
	track.select("turn", -1)
	# Medium leaned once or twice is too sharp at 18 m/s; large leaned once is fine.
	assert_eq(track.selection["size"], "large")
	assert_eq(track.selection["bank"], -1)
	assert_eq(track.readout()["warning"], "")
	# The player can still pick another size.
	track.select("size", "small")
	assert_eq(track.selection["size"], "small")


func test_when_nothing_fits_the_gentlest_allowed_curve_is_picked() -> void:
	queries.opts = {"sizes": {"small": "ok", "medium": "ok"}, "banks": {0: "ok", 1: "ok"}}
	queries.speed = 18.0
	_station()
	track.select("turn", 1)
	assert_eq(track.selection["size"], "medium")
	assert_eq(track.selection["bank"], 1)
	assert_eq(track.readout()["warning"], "Too sharp at this speed. Slow the train first.")


func test_with_lean_off_only_the_size_changes() -> void:
	track.bank_follows_turn = false
	queries.speed = 18.0
	_station()
	track.select("turn", 1)
	assert_eq(track.selection["bank"], 0)
	assert_eq(track.selection["size"], "large")


## Review M2: the tap shows a message, one frame draws, then the search runs.
func test_close_circuit_says_it_is_looking_and_searches_a_frame_later() -> void:
	var id: int = _station()
	track.search_at_once = false
	queries.route = TrackArea.track_batch(id, [TrackArea.track_build(id, true, "a"), TrackArea.track_build(id, true, "b"), TrackArea.track_build(id, true, "c")])
	track.refresh()
	track.run_context()
	assert_eq(queries.searches, 0, "not inside the tap")
	assert_true(track.is_searching())
	var r: Dictionary = track.readout()
	assert_eq(r["line1"], "Looking for a way...")
	assert_false(r["ok"], "Build waits")
	assert_false(track.build())
	assert_eq(track.context_action(), "cancel_route", "while it looks, the button is Cancel")
	track.close_circuit()
	assert_eq(queries.searches, 0, "a second ask is ignored")
	rig.advance(16)
	assert_eq(queries.searches, 0, "the first frame draws the message")
	rig.advance(16)
	assert_eq(queries.searches, 1)
	assert_false(track.is_searching())
	assert_eq(track.build_label(), "Build 3 pieces")


func test_a_waiting_search_is_dropped_when_the_tool_closes() -> void:
	_station()
	track.search_at_once = false
	queries.near = true
	track.refresh()
	track.run_context()
	host.close_tool()
	rig.advance(16)
	rig.advance(16)
	assert_eq(queries.searches, 0)


func test_a_waiting_search_is_dropped_when_the_track_changes() -> void:
	var id: int = _station()
	track.search_at_once = false
	queries.near = true
	track.refresh()
	track.run_context()
	rig.park.rides.ride(id).track.version += 1
	track.refresh()
	rig.advance(16)
	rig.advance(16)
	assert_eq(queries.searches, 0)
	assert_false(track.is_searching())
	assert_false(str(track.readout()["line1"]).contains("Looking"), "the message is gone")


## Review M2: an undo while the route shows leaves route mode, with no new search.
func test_an_undo_under_the_route_ghost_leaves_route_mode() -> void:
	var id: int = _station()
	_build_one()
	queries.route = TrackArea.track_batch(id, [TrackArea.track_build(id, true, "a"), TrackArea.track_build(id, true, "b")])
	track.refresh()
	track.run_context()
	assert_eq(track.build_label(), "Build 2 pieces")
	assert_eq(queries.searches, 1)
	# The fake's undo changes nothing, so change the track as the real one would.
	rig.park.rides.ride(id).track.version += 1
	host.undo()
	assert_eq(queries.searches, 1, "no search without a tap")
	assert_eq(track.build_label(), "Build")
	assert_eq(track.context_action(), "close")


func _build_one() -> void:
	assert_true(track.build(), "a piece")


## Review L6: one curve tap estimates the speed once, then judges each curve
## by its own forces.
func test_a_curve_tap_estimates_once() -> void:
	queries.speed = 18.0
	_station()
	var before: int = queries.estimated.size()
	track.select("turn", 1)
	assert_eq(track.selection["size"], "large")
	assert_true(queries.estimated.size() - before <= 2, "one for the pick, one for the ghost: %d" % (queries.estimated.size() - before))


func test_switch_end_is_hidden_while_the_track_has_a_gap() -> void:
	assert_false(track.can_switch_end(), "no ride yet")
	var id: int = _station()
	assert_true(track.can_switch_end())
	var ride: Ride = rig.park.rides.ride(id)
	ride.track.loose_count = 1
	assert_false(track.can_switch_end(), "a gap: build on from the near end only (UX 4.18)")
	var front: bool = track.at_front
	track.switch_end()
	assert_eq(track.at_front, front, "Switch end does nothing")
	ride.track.loose_count = 0


func test_the_gap_and_cut_codes_have_words() -> void:
	for code: String in ["track_gap", "gap_far_end", "built_backward", "open_end", "station"]:
		var text: String = ToolText.reason(rig.park, CommandResult.failure(code, {}))
		assert_ne(text, "Can't do that here.", code)
