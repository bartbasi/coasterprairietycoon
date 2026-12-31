# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## "Heading for" in the track builder's strip (UX 4.10): where a coaster is
## heading from what is built, and that it does not promise what the test
## then denies.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")


## Stands in for the measuring, so the words can be checked on their own.
class FixedQueries extends TrackQueries:
	var fixed: Dictionary = {}

	func heading(_park: Park, _ride_id: int, _budget_us: int = HEAD_BUDGET_US) -> Dictionary:
		return fixed


static var _defs: DefLibrary
var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()
	park = Park.new(_defs, 11)
	park.scenario.start(park, _defs.scenarios.get("sandbox_meadow"))
	park.finance.cash = 900_000_000
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


func _design(file_id: String) -> int:
	for entry: Dictionary in DesignStore.list_designs(_defs):
		var design: TrackDesign = entry["design"]
		if str(entry.get("id", "")) == file_id or design.name == file_id:
			host.start_design(design)
			var r: CommandResult = park.execute(host.designing.command())
			host.close_tool()
			assert_true(r.ok, ToolText.reason(park, r))
			return int(r.data.get("id", 0))
	fail("no design %s" % file_id)
	return 0


func _test(id: int) -> void:
	var ride: Ride = park.rides.ride(id)
	park.execute(RideArea.ride_test(id, false))
	for i: int in 200 * 60:
		park.tick()
		if ride.state != Ride.State.TESTING:
			break


func test_the_heading_at_the_last_piece_agrees_with_the_test() -> void:
	for name: String in ["Meadow Hopper", "Clover Hop"]:
		# A fresh park each, so the second does not stand on the first.
		after_each()
		before_each()
		var id: int = _design(name)
		if id == 0:
			continue
		var h: Dictionary = TrackQueries.new().heading(park, id, 0)
		assert_false(h.is_empty(), "%s can be judged" % name)
		_test(id)
		var real: int = park.rides.suits_percent(park.rides.ride(id))
		assert_true(real >= 0, "%s passed its test" % name)
		assert_true(absi(int(h.get("suits", -1)) - real) <= 15, "%s: heading suits %d%%, the test %d%%" % [name, int(h.get("suits", -1)), real])


func test_a_long_track_is_judged_a_few_pieces_at_a_time_with_the_same_result() -> void:
	var id: int = _design("Clover Hop")
	if id == 0:
		return
	var whole: Dictionary = TrackQueries.new().heading(park, id, 0)
	var q: TrackQueries = TrackQueries.new()
	var calls: int = 0
	var h: Dictionary = q.heading(park, id, 1)
	while q.heading_pending() and calls < 500:
		assert_true(h.is_empty(), "nothing is said until every piece is in")
		h = q.heading(park, id, 1)
		calls += 1
	assert_true(calls > 1, "it took more than one call (%d)" % calls)
	assert_eq(h, whole)


func test_nothing_is_said_before_the_first_drop_then_the_quiet_line_comes() -> void:
	var at: Vector2i = Vector2i(40, 40)
	var st: CommandResult = park.execute(TrackArea.track_start("junior_coaster", at.x, at.y, park.world.tile_top(at), 0, 4))
	assert_true(st.ok, st.error)
	var id: int = int(st.data.get("id", 0))
	for item: String in ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift"]:
		var parts: PackedStringArray = item.split(":")
		assert_true(park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "")).ok, item)
	host.edit_track(id)
	var track: TrackTool = host.track
	track.refresh()
	assert_eq(track.heading_text(), "", "no drop yet: nothing to say")
	for item: String in ["slope_0_m1", "slope_m1_m1", "slope_m1_0"]:
		assert_true(park.execute(TrackArea.track_build(id, true, item)).ok, item)
	track.refresh()
	var words: String = track.heading_text()
	assert_true(words.begins_with("Heading for: "), words)
	assert_true(str(track.readout().get("line2", "")).begins_with(words), "it leads line 2, so a narrow strip keeps it")
	assert_true(str(track.readout().get("line2", "")).ends_with("Cash %s." % ToolText.money(park.finance.cash)), "cash comes last, so a narrow strip cuts it first")


func test_the_words_and_the_tip() -> void:
	var at: Vector2i = Vector2i(40, 40)
	var st: CommandResult = park.execute(TrackArea.track_start("junior_coaster", at.x, at.y, park.world.tile_top(at), 0, 4))
	host.edit_track(int(st.data.get("id", 0)))
	var track: TrackTool = host.track
	var fake: FixedQueries = FixedQueries.new()
	track.queries = fake
	fake.fixed = {"intensity": 720, "suits": 52, "drop": 12.0, "g_lat": 1.3, "g_vert": 3.0, "g_vert_min": 0.0}
	assert_eq(track.heading_text(), "Heading for: a bit wild. Suits about half.", "no tip at half or more")
	fake.fixed["suits"] = 30
	assert_eq(track.heading_text(), "Heading for: a bit wild. Suits some. Wider, leaning turns help.")
	fake.fixed = {"intensity": 250, "suits": 98, "drop": 8.0, "g_lat": 0.4, "g_vert": 2.0, "g_vert_min": 0.5}
	assert_eq(track.heading_text(), "Heading for: gentle. Suits nearly all.")
	fake.fixed["drop"] = 2.0
	assert_eq(track.heading_text(), "", "a ride with no drop says nothing")
	fake.fixed = {"intensity": 1200, "suits": 5, "drop": 30.0, "g_lat": 0.6, "g_vert": 4.4, "g_vert_min": 0.2}
	assert_eq(track.heading_text(), "Heading for: too wild. Suits few. Gentler dips help.")
	for words: String in ["Heading for: a bit wild. Suits some. Wider, leaning turns help.", "Heading for: too wild. Suits few. Rounder hilltops help."]:
		assert_true(words.length() <= 64, "short enough for the strip: %s" % words)


## Review M1: a change in place (lift, brakes, trains, lift speed) keeps every
## piece's object, and the heading must still be judged again: the same as a
## fresh judge, and not the old answer.
func _changed_in_place(command: Callable, what: String, must_differ: bool = true) -> void:
	var id: int = _design("Clover Hop")
	if id == 0:
		return
	var q: TrackQueries = TrackQueries.new()
	var before: Dictionary = q.heading(park, id, 0)
	assert_false(before.is_empty(), "judged before")
	var r: CommandResult = park.execute(command.call(id, park.rides.ride(id).track))
	assert_true(r.ok, "%s: %s" % [what, ToolText.reason(park, r)])
	var after: Dictionary = q.heading(park, id, 0)
	assert_eq(after, TrackQueries.new().heading(park, id, 0), "%s: the kept answer is a fresh one" % what)
	if must_differ:
		assert_ne(after, before, "%s changes the heading" % what)


func _first(t: TrackRide, flag: int) -> int:
	for i: int in t.segments.size():
		if t.segments[i].flags & flag != 0:
			return i
	return -1


func _after_lift(t: TrackRide) -> int:
	var last: int = -1
	for i: int in t.segments.size():
		if t.segments[i].flags & TrackSegment.FLAG_LIFT != 0:
			last = i
	return last + 1


## The first piece after the lift that may take brakes.
func _brake_spot(id: int, t: TrackRide) -> int:
	for i: int in range(_after_lift(t), t.segments.size()):
		if park.check(TrackArea.track_modify(id, i, "brake", 20)).ok:
			return i
	return -1


func test_brakes_put_on_a_piece_change_the_heading() -> void:
	var spot: Array[int] = [-1]
	_changed_in_place(func(id: int, t: TrackRide) -> Dictionary:
		spot[0] = _brake_spot(id, t)
		return TrackArea.track_modify(id, spot[0], "brake", 20), "brakes", false)
	# The piece was guessed again: the train leaves the brakes at 2 m/s.
	var q: TrackQueries = TrackQueries.new()
	var id: int = park.rides.ids[park.rides.ids.size() - 1]
	q.heading(park, id, 0)
	var kept: TrackQueries = TrackQueries.new()
	park.execute(TrackArea.track_modify(id, spot[0], "", 0))
	kept.heading(park, id, 0)
	park.execute(TrackArea.track_modify(id, spot[0], "brake", 20))
	kept.heading(park, id, 0)
	assert_near(float(kept._head_rows[spot[0]]["v"]), 2.0, 0.001)
	assert_eq(kept._head_rows, q._head_rows, "the kept guesses are fresh ones")


func test_a_lift_taken_off_changes_the_heading() -> void:
	_changed_in_place(func(id: int, t: TrackRide) -> Dictionary: return TrackArea.track_modify(id, _first(t, TrackSegment.FLAG_LIFT), "", 0), "lift off")


func test_more_cars_change_the_heading() -> void:
	_changed_in_place(func(id: int, t: TrackRide) -> Dictionary: return TrackArea.track_trains(id, t.train_count, maxi(1, t.cars - 2)), "fewer cars", false)


func test_another_lift_speed_changes_the_heading() -> void:
	_changed_in_place(func(id: int, t: TrackRide) -> Dictionary:
		var limits: Vector2i = TrackArea.speed_limits(park.rides.ride(id).def, "lift")
		return TrackArea.track_speed(id, "lift", limits.y if roundi(t.lift_speed * 10.0) != limits.y else limits.x), "another lift speed", false)
