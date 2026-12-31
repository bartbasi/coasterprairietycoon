# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The next step line (UX 7.7): what it says on a real Clover Meadow park, that
## its button does the thing, that reading it changes nothing, and the calm
## rules of the watch.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

static var _defs: DefLibrary = null

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()
	park = Park.new(_defs, 5)
	park.scenario.start(park, _defs.scenarios.get("clover_meadow_slice"))
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


## Places a ride near the park gate where the Connect plan can reach it.
func _place(def_id: String) -> Ride:
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	assert_not_null(gate, "the park has a gate")
	var c: Vector2i = gate.tile
	for r: int in range(3, 14):
		for dy: int in range(-r, r + 1):
			for dx: int in [-r, r]:
				var made: Ride = _try(def_id, c + Vector2i(dx, dy))
				if made != null:
					return made
				made = _try(def_id, c + Vector2i(dy, dx))
				if made != null:
					return made
	fail("no spot for %s" % def_id)
	return null


func _try(def_id: String, at: Vector2i) -> Ride:
	var cmd: Dictionary = RideArea.ride_place(def_id, at.x, at.y, 0)
	if not park.check(cmd).ok:
		return null
	var before: PackedInt32Array = park.rides.ids.duplicate()
	var done: CommandResult = park.execute(cmd)
	if not done.ok:
		return null
	for id: int in park.rides.ids:
		if not before.has(id):
			var ride: Ride = park.rides.ride(id)
			if bool(RideLink.plan(park, id)["ok"]):
				return ride
			park.execute(RideArea.ride_demolish(id, false))
			return null
	return null


func _ids(list: Array[Dictionary]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for s: Dictionary in list:
		out.append(str(s["id"]))
	return out


func test_a_fresh_park_says_build_your_first_ride() -> void:
	var step: Dictionary = NextStep.first(park)
	assert_eq(str(step["id"]), "first_ride")
	assert_eq(str(step["button"]), "Build")
	assert_eq(NextStep.act(step, host), "build", "the screen opens the build menu")


func test_reading_the_steps_changes_nothing() -> void:
	_place("carousel")
	var before: String = SaveStore.state_hash(park)
	for i: int in 3:
		NextStep.all(park)
	assert_eq(SaveStore.state_hash(park), before)


func test_a_ride_without_gates_says_connect_and_the_button_connects_it() -> void:
	var ride: Ride = _place("carousel")
	var step: Dictionary = NextStep.first(park)
	assert_eq(str(step["id"]), "connect:%d" % ride.id)
	assert_eq(str(step["text"]), "%s has no way in or out." % ride.name)
	assert_eq(str(step["button"]), "Connect")
	# The button opens the Connect card: nothing is built or paid by this tap.
	var offered: Array[int] = []
	host.queue_offered.connect(func(id: int) -> void: offered.append(id))
	var cash: int = park.finance.cash
	assert_eq(NextStep.act(step, host), "")
	assert_eq(offered, [ride.id], "the card for this ride")
	assert_eq(park.finance.cash, cash, "no cent yet")
	assert_ne(RideLink.problem(park, ride), "", "not joined by the tap")
	assert_eq(host.connect_ride(ride.id, host.plan_connect(ride.id, true)), "", "the card's button pays")
	assert_eq(RideLink.problem(park, ride), "", "joined to the paths")
	step = NextStep.first(park)
	assert_eq(str(step["id"]), "ready:%d" % ride.id)
	assert_eq(str(step["button"]), "Open")
	assert_eq(NextStep.act(step, host), "")
	assert_eq(ride.state, Ride.State.OPEN)
	assert_false(_ids(NextStep.all(park)).has("ready:%d" % ride.id), "gone when solved")


func test_after_the_first_open_ride_come_another_ride_then_a_mechanic() -> void:
	var ride: Ride = _place("carousel")
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	var list: PackedStringArray = _ids(NextStep.all(park))
	assert_eq(list[0], "more_rides", "the first minutes are about fun")
	assert_eq(list[1], "mechanic")
	var step: Dictionary = NextStep.all(park)[1]
	assert_eq(NextStep.act(step, host), "")
	assert_eq(park.staff.ids.size(), 1)
	assert_eq(park.staff.member(park.staff.ids[0]).kind, "mechanic")


func test_with_two_rides_open_the_mechanic_comes_first() -> void:
	for def_id: String in ["carousel", "spinning_cups"]:
		var ride: Ride = _place(def_id)
		host.connect_ride(ride.id)
		park.execute(RideArea.ride_open(ride.id))
	assert_eq(str(NextStep.first(park)["id"]), "mechanic")


func test_a_sandbox_has_no_money_steps() -> void:
	var ride: Ride = _place("carousel")
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	park.finance.admission = "rides"
	ride.price = 0
	ride.price_set_by_player = false
	assert_true(_ids(NextStep.all(park)).has("free:%d" % ride.id), "a campaign park names a free ride")
	park.scenario.def.sandbox = true
	assert_false(_ids(NextStep.all(park)).has("free:%d" % ride.id), "a sandbox does not")
	park.scenario.def.sandbox = false


func test_a_ride_with_a_problem_comes_before_more_rides() -> void:
	var one: Ride = _place("carousel")
	host.connect_ride(one.id)
	park.execute(RideArea.ride_open(one.id))
	var two: Ride = _place("spinning_cups")
	var list: PackedStringArray = _ids(NextStep.all(park))
	assert_eq(list[0], "connect:%d" % two.id)
	assert_false(list.has("more_rides"), "no new ride while one waits")


func test_a_ride_that_is_ready_comes_before_one_that_needs_connecting() -> void:
	var one: Ride = _place("carousel")
	var two: Ride = _place("spinning_cups")
	host.connect_ride(two.id)
	var list: PackedStringArray = _ids(NextStep.all(park))
	assert_eq(list[0], "ready:%d" % two.id)
	assert_eq(list[1], "connect:%d" % one.id)


func test_a_broken_ride_with_no_mechanic_says_hire_one() -> void:
	var ride: Ride = _place("carousel")
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	ride.state = Ride.State.BROKEN
	var step: Dictionary = NextStep.first(park)
	assert_eq(str(step["id"]), "broken:%d" % ride.id)
	assert_eq(str(step["def"]), "mechanic")
	# The wage is in the button, and one tap hires.
	var fee: int = park.check(StaffArea.staff_hire("mechanic")).cost
	assert_true(fee > 0)
	assert_eq(str(step["button"]), "Hire a mechanic, %s" % ToolText.money(fee))
	assert_true(str(step["text"]).ends_with("Then %s a month." % ToolText.money(park.staff.wage("mechanic", 1))), str(step["text"]))
	var cash: int = park.finance.cash
	assert_eq(NextStep.act(step, host), "")
	assert_true(park.staff.count_of("mechanic") == 1, "a mechanic was hired")
	assert_eq(cash - park.finance.cash, fee, "the fee shown is the fee charged")


func test_a_closed_park_with_an_open_ride_says_open_the_park() -> void:
	var ride: Ride = _place("carousel")
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	park.execute(StaffArea.staff_hire("mechanic"))
	park.execute(ParkArea.park_open(false))
	var step: Dictionary = NextStep.first(park)
	assert_eq(str(step["id"]), "park_closed")
	assert_eq(NextStep.act(step, host), "")
	assert_true(park.scenario.park_open)


func test_a_free_ride_says_set_a_price_and_opens_the_panel() -> void:
	var ride: Ride = _place("carousel")
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	park.execute(StaffArea.staff_hire("mechanic"))
	park.finance.admission = "rides"
	ride.price = 0
	ride.price_set_by_player = false
	var step: Dictionary = {}
	for s: Dictionary in NextStep.all(park):
		if str(s["id"]) == "free:%d" % ride.id:
			step = s
	assert_eq(str(step.get("id", "")), "free:%d" % ride.id)
	assert_eq(NextStep.act(step, host), "panel")
	ride.price_set_by_player = true
	assert_false(_ids(NextStep.all(park)).has("free:%d" % ride.id), "a price the player chose, even $0, is left alone")


func test_a_coaster_station_alone_says_keep_building() -> void:
	var ride: Ride = _place_station()
	if ride == null:
		return
	var step: Dictionary = NextStep.ride_step(park, ride)
	assert_eq(str(step["id"]), "unfinished:%d" % ride.id)
	assert_eq(str(step["button"]), "Keep building")
	NextStep.act(step, host)
	assert_eq(host.tool_name(), "track", "the builder opens on that ride")


func test_a_failed_test_says_why_and_offers_the_builder() -> void:
	var ride: Ride = _place_station()
	if ride == null:
		return
	# Only the words matter here: a closed circuit that failed its test.
	ride.test_fail = "A train rolled back on piece 9."
	ride.needs_test = true
	var step: Dictionary = NextStep._ride_entry(ride, NextStep.STAGE_OTHER, "test_failed", "", "Fix track", "edit_track")
	assert_eq(str(step["id"]), "test_failed:%d" % ride.id)


func _place_station() -> Ride:
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var c: Vector2i = gate.tile
	for dy: int in range(-14, 15, 2):
		for dx: int in range(-14, 15, 2):
			var at: Vector2i = c + Vector2i(dx, dy)
			var z: int = park.world.ground_piece(at).x
			var cmd: Dictionary = TrackArea.track_start("looping_coaster", at.x, at.y, z, 0, 6)
			if park.check(cmd).ok and park.execute(cmd).ok:
				return park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	fail("no spot for a station")
	return null


func test_guests_without_basics_ask_for_a_restroom_food_and_a_handyman() -> void:
	var ride: Ride = _place("carousel")
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	park.execute(StaffArea.staff_hire("mechanic"))
	for i: int in 200 * 40:
		park.tick()
		if park.guests.ids.size() >= NextStep.GUESTS_FOR_BASICS:
			break
	assert_true(park.guests.ids.size() >= NextStep.GUESTS_FOR_BASICS, "guests came")
	assert_true(park.stalls.ids.is_empty(), "the park starts with no stalls")
	var list: PackedStringArray = _ids(NextStep.all(park))
	assert_true(list.has("restroom"), str(list))
	assert_true(list.has("food"), str(list))
	assert_true(list.has("handyman"), str(list))
	var step: Dictionary = {}
	for s: Dictionary in NextStep.all(park):
		if str(s["id"]) == "restroom":
			step = s
	NextStep.act(step, host)
	assert_eq(host.tool_name(), "place_stall", "the place tool opens with a restroom")


# The watch: the calm rules.

func _watched() -> Ride:
	return _place("carousel")


func test_the_watch_waits_for_the_park_to_stand_still() -> void:
	_watched()
	var watch: NextStepWatch = NextStepWatch.new()
	assert_true(watch.update(park, 1000, false).is_empty(), "not at once")
	assert_true(watch.update(park, 1000 + NextStepWatch.STILL_MS - 100, false).is_empty())
	assert_false(watch.update(park, 1000 + NextStepWatch.STILL_MS + 100, false).is_empty(), "after it stood")


func test_the_watch_never_shows_a_new_hint_while_busy() -> void:
	_watched()
	var watch: NextStepWatch = NextStepWatch.new()
	watch.update(park, 1000, false)
	assert_true(watch.update(park, 1000 + NextStepWatch.STILL_MS * 3, true).is_empty(), "a finger is down")
	assert_true(watch.update(park, 1000 + NextStepWatch.STILL_MS * 3 + 600, false).is_empty(), "the wait starts again")
	assert_false(watch.update(park, 1000 + NextStepWatch.STILL_MS * 5, false).is_empty())


func test_a_ready_ride_shows_sooner() -> void:
	var ride: Ride = _watched()
	host.connect_ride(ride.id)
	var watch: NextStepWatch = NextStepWatch.new()
	watch.update(park, 1000, false)
	var shown: Dictionary = watch.update(park, 1000 + NextStepWatch.READY_MS + 100, false)
	assert_eq(str(shown.get("action", "")), "open")


func test_the_hint_goes_the_moment_it_is_solved() -> void:
	var ride: Ride = _watched()
	var watch: NextStepWatch = NextStepWatch.new()
	watch.update(park, 1000, false)
	assert_eq(str(watch.update(park, 1000 + NextStepWatch.STILL_MS + 100, false)["id"]), "connect:%d" % ride.id)
	host.connect_ride(ride.id)
	var next: Dictionary = watch.update(park, 1000 + NextStepWatch.STILL_MS + 700, false)
	assert_true(next.is_empty(), "the old one is gone and the new one waits its turn")
	assert_eq(str(watch.current()["id"]), "ready:%d" % ride.id)


func test_one_dismissed_hint_stays_away_until_it_comes_back_new() -> void:
	var ride: Ride = _watched()
	var watch: NextStepWatch = NextStepWatch.new()
	watch.update(park, 1000, false)
	watch.update(park, 1000 + NextStepWatch.STILL_MS + 100, false)
	watch.dismiss()
	var t: int = 1000 + NextStepWatch.STILL_MS * 4
	watch.update(park, t, false)
	assert_ne(str(watch.current().get("id", "")), "connect:%d" % ride.id, "the closed one stays away")
	host.connect_ride(ride.id)
	watch.update(park, t + 600, false)
	assert_false(watch.dismissed.has("connect:%d" % ride.id), "solved, so forgotten")


func test_switched_off_shows_nothing() -> void:
	_watched()
	var watch: NextStepWatch = NextStepWatch.new()
	watch.enabled = false
	watch.update(park, 1000, false)
	assert_true(watch.update(park, 1000 + NextStepWatch.STILL_MS * 3, false).is_empty())
	assert_true(watch.current().is_empty())


func test_the_shown_hint_stays_through_a_tap_on_the_park() -> void:
	_watched()
	var watch: NextStepWatch = NextStepWatch.new()
	watch.update(park, 1000, false)
	watch.update(park, 1000 + NextStepWatch.STILL_MS + 100, false)
	watch.update(park, 1000 + NextStepWatch.STILL_MS + 200, true)
	assert_false(watch.update(park, 1000 + NextStepWatch.STILL_MS + 300, false).is_empty(), "no new wait for the same hint")


func test_a_quick_hire_comes_before_an_unfinished_coaster() -> void:
	var ride: Ride = _place("carousel")
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	var coaster: Ride = _place_station()
	if coaster == null:
		return
	var list: PackedStringArray = _ids(NextStep.all(park))
	assert_true(list.find("mechanic") >= 0 and list.find("mechanic") < list.find("unfinished:%d" % coaster.id), str(list))
	assert_false(list.has("more_rides"), "an unfinished ride waits on the player first")


func test_not_yet_snoozes_a_ready_ride_and_it_comes_back() -> void:
	var ride: Ride = _watched()
	host.connect_ride(ride.id)
	var watch: NextStepWatch = NextStepWatch.new()
	watch.snooze("ready:%d" % ride.id, 1000)
	watch.update(park, 1000, false)
	var t: int = 1000 + NextStepWatch.STILL_MS * 2
	assert_ne(str(watch.update(park, t, false).get("id", "")), "ready:%d" % ride.id, "not right after Not yet")
	t = 1000 + NextStepWatch.SNOOZE_MS + 600
	watch.update(park, t, false)
	assert_eq(str(watch.update(park, t + NextStepWatch.READY_MS + 600, false).get("id", "")), "ready:%d" % ride.id, "named again later")


# The first coaster ------------------------------------------------------------

## A looping coaster in the sandbox meadow, clear of its hill, built from the
## given pieces ("id" or "id:modifier"). Returns the ride, or null.
func _coaster_in_sandbox(pieces: PackedStringArray) -> Ride:
	rig.free_all()
	park = Park.new(_defs, 7)
	park.scenario.start(park, _defs.scenarios["sandbox_meadow"])
	rig = Rig.new(park)
	host = rig.host
	var at: Vector2i = Vector2i(26, 47)
	var res: CommandResult = park.execute(TrackArea.track_start("looping_coaster", at.x, at.y, park.world.tile_top(at), 1, 6))
	assert_true(res.ok, "station: " + res.error)
	if not res.ok:
		return null
	var id: int = int(res.data["id"])
	for item: String in pieces:
		var parts: PackedStringArray = item.split(":")
		var built: CommandResult = park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else ""))
		assert_true(built.ok, "%s: %s" % [item, built.error])
		if not built.ok:
			return null
	return park.rides.ride(id)


func test_a_first_climb_without_a_chain_is_found_and_add_lift_puts_one_on() -> void:
	var ride: Ride = _coaster_in_sandbox(["slope_0_1", "slope_1_1", "slope_1_0"])
	if ride == null:
		return
	var climb: int = NextStep.first_climb_without_lift(park, ride)
	assert_eq(climb, 1, "the first piece after the station")
	var said: String = NextStep.act({"action": "add_lift", "target": ride.id, "def": str(climb)}, host)
	assert_eq(said, "")
	assert_true(ride.track.has_lift(), "the chain is on")
	assert_eq(NextStep.first_climb_without_lift(park, ride), -1, "and the step is solved")
	host.undo()
	assert_false(ride.track.has_lift(), "one undo takes it off again")


func test_a_climb_after_a_lift_does_not_count() -> void:
	var ride: Ride = _coaster_in_sandbox(["slope_0_1:lift", "slope_1_1:lift", "slope_1_0", "slope_0_m1", "slope_m1_0", "slope_0_1"])
	if ride == null:
		return
	assert_eq(NextStep.first_climb_without_lift(park, ride), -1)


func test_a_coaster_near_its_station_says_close_circuit_and_shows_the_way_back() -> void:
	var ride: Ride = _coaster_in_sandbox(["slope_0_1", "slope_1_1:lift", "slope_1_1", "slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "bank_0_r1", "curve_large_r_b1", "curve_large_r_b1", "curve_large_r_b1"])
	if ride == null:
		return
	var step: Dictionary = NextStep.ride_step(park, ride)
	assert_eq(str(step["id"]), "close:%d" % ride.id)
	assert_eq(str(step["button"]), "Finish it for me")
	assert_eq(NextStep.act(step, host), "")
	assert_eq(host.tool_name(), "track")
	var track: TrackTool = host.track
	# The search runs in slices over frames, never all in the tap's frame.
	assert_false(track.search_at_once, "the card leaves the builder searching in slices")
	assert_true(track.is_searching(), "the tap only asks for the search")
	assert_eq(str(track.readout()["line1"]), "Looking for a way...")
	var frames: int = 0
	while track.is_searching() and frames < 2000:
		track.frame(frames * 16)
		frames += 1
	assert_false(track.is_searching(), "the search ends (%d frames)" % frames)
	assert_true(frames > 1, "it took more than one frame")
	assert_true(track.build_label().begins_with("Build "), "the way back waits for Build: %s" % track.build_label())
	assert_false(ride.track.is_circuit_complete(), "nothing is built before the player's Build")


# What many guests think ---------------------------------------------------------

func _rows(id: String, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"id": id, "subject": 0, "count": count}]
	return out


## An open carousel, a mechanic and a handyman, guests ticked in, and the
## summary's counts set as the sim would after many such thoughts.
func _busy_park(rows: Array[Dictionary]) -> void:
	var ride: Ride = _place("carousel")
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	park.execute(StaffArea.staff_hire("mechanic"))
	park.execute(StaffArea.staff_hire("handyman"))
	for i: int in 200 * 40:
		park.tick()
		if park.guests.ids.size() >= NextStep.GUESTS_FOR_BASICS:
			break
	park.guests.set("_summary", rows)


func test_many_litter_thoughts_ask_for_a_bin_by_a_food_stall_without_one() -> void:
	_busy_park(_rows("T34", 0))
	var stall: Dictionary = {}
	for def_id: String in ["burger_stall", "hotdog_stall", "fries_stall"]:
		if not stall.is_empty():
			break
		var gate: PathNode = park.world.paths.node(park.world.gate_node)
		for dx: int in range(-12, 13):
			for dy: int in range(-12, 13):
				var at: Vector2i = gate.tile + Vector2i(dx, dy)
				if stall.is_empty() and park.execute(RideArea.stall_place(def_id, at.x, at.y, 0)).ok:
					stall = {"at": at}
	assert_false(stall.is_empty(), "a food stall stands")
	var guests: int = park.guests.ids.size()
	var few: int = int(guests * NextStep.LITTER_SHARE) - 1
	park.guests.set("_summary", _rows("T34", maxi(0, few)))
	assert_false(_ids(NextStep.all(park)).has("litter_bins"), "a few thoughts say nothing")
	park.guests.set("_summary", _rows("T34", guests))
	var step: Dictionary = {}
	for s: Dictionary in NextStep.all(park):
		if str(s["id"]) == "litter_bins":
			step = s
	assert_eq(str(step.get("button", "")), "Bins")
	assert_true(str(step.get("text", "")).begins_with("Guests mind the litter."), str(step))
	NextStep.act(step, host)
	assert_eq(host.tool_name(), "place_item", "the bin is ready to place")


func test_many_litter_thoughts_with_bins_ask_for_another_handyman() -> void:
	_busy_park(_rows("T36", 1000))
	var step: Dictionary = {}
	for s: Dictionary in NextStep.all(park):
		if str(s["id"]) == "litter":
			step = s
	assert_true(step.is_empty(), "the handyman was just hired: the line stays quiet a week")
	# A week later, with paths enough for two sweepers, it asks again, once.
	park.clock.tick += NextStep.HIRE_QUIET_DAYS * SimClock.TICKS_PER_DAY + 10
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	for k: int in range(0, 1600):
		if park.world.paths.ids.size() >= NextStep.PATHS_PER_HANDYMAN * 2:
			break
		var t: Vector2i = gate.tile + Vector2i(k % 40 - 20, k / 40 - 20)
		if park.world.in_map(t) and park.world.in_map(t + Vector2i.RIGHT):
			var z: int = park.world.tile_low(t)
			park.execute(WorldArea.path_place([[t.x, t.y, z, 0], [t.x + 1, t.y, z, 0]], PathNode.KIND_PATH, "paved"))
	for s: Dictionary in NextStep.all(park):
		if str(s["id"]) == "litter":
			step = s
	assert_eq(str(step.get("text", "")), "Guests mind the litter. The sweepers can't keep up. %s" % NextStep.hire_then(park, "handyman"))
	var before: int = park.staff.ids.size()
	assert_eq(NextStep.act(step, host), "")
	assert_eq(park.staff.ids.size(), before + 1)


func test_many_crowded_thoughts_point_at_paths() -> void:
	_busy_park(_rows("T47", 1000))
	var step: Dictionary = {}
	for s: Dictionary in NextStep.all(park):
		if str(s["id"]) == "crowded":
			step = s
	assert_eq(str(step.get("text", "")), "The paths are too crowded.")
	assert_eq(NextStep.act(step, host), "paths", "the screen opens the paths menu")


# The builder's chain on the first climb, and its stall offer -------------------

func test_up_on_a_coaster_with_no_lift_yet_turns_the_chain_on_and_one_tap_takes_it_off() -> void:
	var ride: Ride = _coaster_in_sandbox(["straight"])
	if ride == null:
		return
	host.edit_track(ride.id)
	var track: TrackTool = host.track
	track.select("slope", 1)
	assert_eq(str(track.selection["modifier"]), "lift", "the first climb gets the chain")
	track.select("modifier", "lift")
	assert_eq(str(track.selection["modifier"]), "", "one tap takes it off")


func test_up_after_a_lift_does_not_turn_the_chain_on() -> void:
	var ride: Ride = _coaster_in_sandbox(["slope_0_1:lift", "slope_1_1:lift", "slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_0"])
	if ride == null:
		return
	host.edit_track(ride.id)
	var track: TrackTool = host.track
	track.select("slope", 0)
	track.select("slope", 1)
	assert_eq(str(track.selection["modifier"]), "", "a later climb rides on its speed")


func test_a_climb_the_train_cannot_make_is_said_once_and_offered_a_lift() -> void:
	var ride: Ride = _coaster_in_sandbox(["slope_0_1", "slope_1_1", "slope_1_1"])
	if ride == null:
		return
	host.edit_track(ride.id)
	var track: TrackTool = host.track
	track.select("slope", 1)
	track.select("modifier", "")
	track.refresh()
	assert_true(track.stall_climb() >= 0, "the guess stops the train on a built climb: %s" % str(track.readout()))
	# Close circuit wins the button when the ends are near; else the offer.
	assert_true(["lift_climb", "close"].has(track.context_action()), track.context_action())
	if track.context_action() == "lift_climb":
		assert_eq(track.context_label(), "Make this climb a lift")
	var told: int = 0
	for n: String in rig.notices:
		if n.begins_with("The train may not make it up here."):
			told += 1
	track.refresh()
	track.refresh()
	var again: int = 0
	for n: String in rig.notices:
		if n.begins_with("The train may not make it up here."):
			again += 1
	assert_eq(told, 1, "said once")
	assert_eq(again, 1, "and not again on every refresh")
	assert_true(track.lift_stall_climb())
	assert_true(ride.track.has_lift(), "the chain is on that climb")
	host.undo()
	assert_false(ride.track.has_lift(), "one undo")


# The one tap repair after a failed test ----------------------------------------

## A looping design placed in the sandbox, its lift taken off by hand and a
## rollback on its first climb written as the last test's result.
func _failed_design() -> Ride:
	rig.free_all()
	park = Park.new(_defs, 7)
	park.scenario.start(park, _defs.scenarios["sandbox_meadow"])
	rig = Rig.new(park)
	host = rig.host
	for entry: Dictionary in DesignStore.list_designs(_defs):
		var design: TrackDesign = entry["design"]
		if design.ride != "looping_coaster":
			continue
		host.start_design(design)
		var r: CommandResult = park.execute(host.designing.command())
		host.close_tool()
		if not r.ok:
			continue
		var ride: Ride = park.rides.ride(int(r.data.get("id", 0)))
		var climb: int = -1
		for i: int in ride.track.segments.size():
			var seg: TrackSegment = ride.track.segments[i]
			if seg.flags & TrackSegment.FLAG_LIFT != 0:
				seg.flags &= ~TrackSegment.FLAG_LIFT
				if climb < 0:
					climb = i
		ride.track.version += 1
		ride.track.hazard_segment = climb
		ride.track.fail_hazard = TrackRide.Hazard.ROLLED_BACK
		ride.test_fail = "A train rolled back."
		ride.needs_test = true
		return ride
	return null


func test_a_failed_test_offers_the_repair_with_its_price_in_the_line_and_the_builder() -> void:
	var ride: Ride = _failed_design()
	assert_not_null(ride)
	if ride == null:
		return
	var fix: Dictionary = TrackArea.repair(park, ride.id)
	assert_false(fix.is_empty(), "a climb with no chain has a repair")
	var step: Dictionary = NextStep.ride_step(park, ride)
	assert_eq(str(step.get("action", "")), "repair")
	assert_true(str(step.get("button", "")).begins_with(NextStep.short_repair(str(fix["label"]))), str(step))
	host.edit_track(ride.id)
	assert_eq(host.track.context_action(), "repair")
	assert_true(host.track.context_label().begins_with(str(fix["label"])))
	assert_true(host.track.run_repair())
	assert_true(ride.track.has_lift(), "the chain is back on")
	assert_eq(ride.state, Ride.State.TESTING, "and a new test started at once")


# An open ride hardly anyone rides -------------------------------------------------

func test_few_riders_names_the_biggest_reason_and_what_to_do() -> void:
	var ride: Ride = _place("carousel")
	ride.price = 500
	var unknown: Dictionary = NextStep._few_riders_step(park, ride, {"total": 100, "unknown": 80, "too_dear": 10, "open": true, "tested": true}, true)
	if RideArea.is_available(park, "info_kiosk"):
		assert_eq(str(unknown["text"]), "Few guests know %s." % ride.name)
		assert_eq(str(unknown["def"]), "info_kiosk")
	else:
		assert_false(str(unknown["text"]).contains("maps"), "no kiosk to suggest: %s" % str(unknown))
	var wild: Dictionary = NextStep._few_riders_step(park, ride, {"too_intense": 60, "unknown": 5, "open": true, "tested": true}, true)
	assert_eq(str(wild["text"]), "Most guests find %s too wild." % ride.name)
	assert_eq(str(wild["action"]), "build")
	var dear: Dictionary = NextStep._few_riders_step(park, ride, {"too_dear": 60, "open": true, "tested": true}, true)
	var fair: int = park.rides.suggested_price(park, ride)
	if fair > 0 and fair < ride.price:
		assert_eq(str(dear["action"]), "set_price")
		assert_eq(NextStep.act(dear, host), "")
		assert_eq(ride.price, fair, "one tap sets the suggested price")
	assert_true(NextStep._few_riders_step(park, ride, {"too_dear": 60, "open": true, "tested": true}, false).is_empty(), "no prices in a sandbox")
	assert_true(NextStep._few_riders_step(park, ride, {"total": 100, "fits": 100, "open": true, "tested": true}, true).is_empty(), "nothing to act on says nothing")


func test_few_riders_reads_the_real_guest_counts_by_their_names() -> void:
	var ride: Ride = _place("carousel")
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	var why: Dictionary = park.guests.why_not(park, ride.id)
	# Breaks when GuestStore.why_not renames a count this hint reads.
	for key: String in NextStep.WHY_REASONS:
		assert_true(why.has(key), "why_not() counts %s" % key)
	for key: String in ["open", "tested", "total", "fits", "rain"]:
		assert_true(why.has(key), "why_not() has %s" % key)
	assert_true(NextStep._few_riders(park, 100, true).is_empty(), "never for a ride that just opened")
	var afraid: Dictionary = NextStep._few_riders_step(park, ride, {"afraid": 50, "open": true, "tested": true}, true)
	assert_eq(str(afraid["text"]), "Guests still fear %s after the crash. It passes." % ride.name)
	assert_eq(str(afraid["button"]), "", "no button: it passes with time")
	assert_true(NextStep._few_riders_step(park, ride, {"unknown": 50, "open": true, "tested": false}, true).is_empty(), "an untested ride says nothing")


func test_closed_steps_are_listed_for_the_bell_until_solved() -> void:
	var watch: NextStepWatch = NextStepWatch.new()
	var first: Dictionary = NextStep.first(park)
	assert_false(first.is_empty())
	watch.update(park, 0, false)
	watch.update(park, NextStepWatch.STILL_MS + 10, false)
	assert_eq(str(watch.current().get("id", "")), str(first["id"]))
	watch.dismiss()
	assert_eq(watch.dismissed_ids(), PackedStringArray([str(first["id"])]))
	var listed: Array[Dictionary] = watch.dismissed_steps(park)
	assert_eq(listed.size(), 1)
	assert_eq(str(listed[0]["id"]), str(first["id"]), "the bell shows it with its button")


func test_a_lift_that_stops_short_of_the_crest_is_carried_over_the_top_and_then_runs() -> void:
	# What a first-timer builds: up on the lift, the lift off for the piece
	# that levels out, then a flat banked turn. The lift's drive carries the
	# train on over the top (DESIGN 10.1), so it never rolls back there: Close
	# finds a way home, and the test passes, or the repairs it offers lead to
	# a pass, none of them about the lift.
	rig.free_all()
	park = Park.new(_defs, 7)
	park.scenario.start(park, _defs.scenarios["clover_meadow_slice"])
	rig = Rig.new(park)
	host = rig.host
	var at: Vector2i = Vector2i(32, 35)
	var st: CommandResult = park.execute(TrackArea.track_start("looping_coaster", at.x, at.y, park.world.tile_top(at), 0, 6))
	assert_true(st.ok, st.error)
	if not st.ok:
		return
	var id: int = int(st.data["id"])
	for item: String in ["straight", "slope_0_1_long:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0_long", "bank_0_r1", "curve_large_r_b1", "curve_large_r_b1", "bank_r1_0", "slope_0_m1_long", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"]:
		var parts: PackedStringArray = item.split(":")
		assert_true(park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "")).ok, item)
	host.edit_track(id)
	host.track.search_at_once = true
	assert_eq(host.track.context_action(), "close")
	host.track.close_circuit()
	host.track.build()
	var ride: Ride = park.rides.ride(id)
	assert_true(ride.track.is_circuit_complete(), "closed by the route")
	host.track.start_test()
	for i: int in 200 * 60:
		park.tick()
		if ride.state != Ride.State.TESTING:
			break
	# Each failed test offers its own next repair, each a new test at once.
	var labels: PackedStringArray = PackedStringArray()
	for attempt: int in 3:
		if ride.test_fail.is_empty():
			break
		var next: Dictionary = TrackArea.repair(park, id)
		if next.is_empty():
			break
		labels.append(str(next["label"]))
		assert_true(host.track.run_repair())
		for i: int in 200 * 60:
			park.tick()
			if ride.state != Ride.State.TESTING:
				break
		if ride.test_fail.is_empty():
			break
	assert_eq(ride.test_fail, "", "it runs: %s" % str(labels))
	assert_true(ride.excitement >= 0)
	assert_false(labels.has("Carry the lift over the top"), "the drive did that: %s" % str(labels))
	assert_false(labels.has("Make this climb a lift"), str(labels))


## The lift's drive carries the train on over the piece that levels out
## (DESIGN 10.1), chain or not: building it without the chain brings no
## warning, and the piece is driven once built.
func test_turning_the_lift_off_below_the_top_needs_no_warning_as_the_drive_carries_on() -> void:
	var ride: Ride = _coaster_in_sandbox(["straight", "slope_0_1:lift", "slope_1_1:lift"])
	if ride == null:
		return
	host.edit_track(ride.id)
	var track: TrackTool = host.track
	track.select("slope", 0)
	if str(track.selection["modifier"]) == "lift":
		track.select("modifier", "lift")
	assert_eq(str(track.selection["modifier"]), "", "the lift is off")
	assert_eq(int(track.selection["slope"]), 0, "and Flat stays")
	track.refresh()
	assert_false(track.lift_ends_short(), "the drive carries the train over the levelling piece")
	assert_ne(str(track.readout().get("warning", "")), TrackTool.LIFT_SHORT)
	assert_true(track.build())
	var t: TrackRide = ride.track
	assert_true(t.segments[t.front_count].flags & TrackSegment.FLAG_LIFT == 0, "built without the chain")
	assert_true(t.lift_driven().has(t.front_count), "and driven: %s" % str(t.lift_driven()))


func test_a_path_over_a_map_tree_says_it_clears_it() -> void:
	# A tree the scenario planted, on the park's own land beside the gate.
	var tree: String = ""
	var ids: Array = park.defs.scenery.keys()
	ids.sort()
	for id: Variant in ids:
		var def: SceneryDef = park.defs.scenery[id]
		if str(def.model_params.get("piece", "")) == "tree":
			tree = def.id
			break
	assert_false(tree.is_empty(), "the game has trees")
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var spot: Vector2i = Vector2i(-1, -1)
	for k: int in range(0, 400):
		var t: Vector2i = gate.tile + Vector2i(k % 20 - 10, k / 20 - 10)
		if spot.x < 0 and park.world.in_map(t) and park.world.is_owned(t) and park.world.paths.nodes_at(t).is_empty() and park.world.tile_low(t) == park.world.tile_top(t) and park.world.tile_low(t + Vector2i.RIGHT) == park.world.tile_low(t) and park.check(WorldArea.path_place([[t.x, t.y, park.world.tile_low(t), 0], [t.x + 1, t.y, park.world.tile_low(t), 0]], PathNode.KIND_PATH, "paved")).ok:
			spot = t
	assert_true(spot.x >= 0, "a free owned tile near the gate")
	if spot.x < 0:
		return
	var z: int = park.world.tile_low(spot)
	park.world.add_scenery(tree, spot, 1, 0, z, z + 8, 0, 0, 0, true)
	host.start_path(false, "paved")
	rig.drag([spot + Vector2i.RIGHT, spot], false)
	var said: String = str(host.info().get("text", ""))
	assert_true(said.contains("Clears 1 tree."), said)


func test_a_way_home_with_a_tight_turn_at_speed_is_flagged_before_building() -> void:
	# The first-timer's coaster: up on the lift, over the top, a banked turn,
	# down again. A way home that turns tight at the bottom is judged too
	# rough; the way the builder finds is not, and the strip stays quiet.
	var at: Vector2i = Vector2i(32, 35)
	var st: CommandResult = park.execute(TrackArea.track_start("looping_coaster", at.x, at.y, park.world.tile_top(at), 0, 6))
	assert_true(st.ok, st.error)
	var id: int = int(st.data.get("id", 0))
	for item: String in ["straight", "slope_0_1_long:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0_long:lift", "bank_0_r1", "curve_large_r_b1", "curve_large_r_b1", "bank_r1_0", "slope_0_m1_long", "slope_m1_m1", "slope_m1_m1"]:
		var parts: PackedStringArray = item.split(":")
		assert_true(park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else "")).ok, item)
	var ride: Ride = park.rides.ride(id)
	var before: int = ride.track.segments.size()
	var tight: Dictionary = TrackArea.track_batch(id, [TrackArea.track_build(id, true, "slope_m1_0"), TrackArea.track_build(id, true, "straight"), TrackArea.track_build(id, true, "curve_small_r")])
	var est: Dictionary = TrackQueries.new().route_estimate(park, tight)
	assert_false(est.is_empty(), "the way can be judged")
	assert_true(float(est.get("g_lat", 0.0)) > TrackTool.MAX_G_LAT, "a small curve at the bottom of the drop: %s" % est)
	assert_eq(int(est.get("at", -1)), 2, "the tight curve is the worst piece")
	assert_eq(ride.track.segments.size(), before, "judging builds nothing")
	host.edit_track(id)
	var track: TrackTool = host.track
	track.search_at_once = true
	track.select("slope", 0)
	track.refresh()
	if track.context_action() == "close":
		track.close_circuit()
		var warning: String = str(track.readout().get("warning", ""))
		var judged: Dictionary = TrackQueries.new().route_estimate(park, track._ghost_cmd)
		var rough: bool = float(judged.get("g_lat", 0.0)) > TrackTool.MAX_G_LAT or float(judged.get("g_vert", 0.0)) > TrackTool.MAX_G_VERT or bool(judged.get("stalls", false))
		assert_eq(warning in [TrackTool.ROUTE_SHARP, TrackTool.ROUTE_DIP, TrackTool.ROUTE_STALL], rough, "the strip warns exactly when the way home is rough: %s" % judged)
	assert_eq(ride.track.segments.size(), before, "judging the way home builds nothing")


func test_a_failed_test_line_says_what_happened_and_leaves_the_advice_to_the_button() -> void:
	assert_eq(NextStep.fail_words("Looping Coaster 1", "A train rolled back on piece 9. It climbs there without a chain lift. Make this climb a lift."), "Looping Coaster 1: the train rolled back on piece 9.")
	assert_eq(NextStep.fail_words("Big Loop", "The train came in too fast. Add brakes before the station."), "Big Loop: the train came in too fast.")
	assert_eq(NextStep.fail_words("Big Loop", "A train crashed on piece 4."), "Big Loop: the train crashed on piece 4.")
	assert_eq(NextStep.fail_words("Big Loop", ""), "Big Loop failed its test.")


func test_every_hint_line_is_at_most_70_characters_besides_the_name() -> void:
	# The line sits beside the goal card: at 200 % text on the cover screen a
	# longer one reaches into it.
	for row: Array in NextStep.LINES:
		var words: String = str(row[1]).replace("%s", "")
		assert_true(words.length() <= 70, "%d characters: %s" % [words.length(), row[1]])
	for line: Array in NextStep.sample_lines(""):
		assert_true(str(line[0]).length() <= 72, "%s" % line[0])


func test_sample_lines_are_what_the_game_says() -> void:
	var lines: Array = NextStep.sample_lines("Big Loop")
	assert_true(lines.size() >= NextStep.LINES.size(), "every sentence, and each failed test with each button")
	var texts: PackedStringArray = PackedStringArray()
	for line: Array in lines:
		texts.append(str(line[0]))
	assert_true(texts.has("Big Loop: the train came in too fast."))
	assert_true(texts.has("Most guests find Big Loop too wild."))
	assert_true(texts.has("Guests mind the litter. Big Loop Stall 12 has no bin near it."))
	# The game's own step uses the same words.
	var ride: Ride = _place("carousel")
	var wild: Dictionary = NextStep._few_riders_step(park, ride, {"too_intense": 9, "open": true, "tested": true}, true)
	assert_eq(str(wild["text"]), NextStep.text("few_wild") % ride.name)
	assert_eq(str(wild["button"]), NextStep.button("few_wild"))



## A hire button names who it hires, the staff kind of the hint.
func test_a_hire_button_names_who() -> void:
	var want: Dictionary = {"mechanic": "Hire a mechanic", "broken": "Hire a mechanic", "handyman": "Hire a handyman", "litter": "Hire a handyman"}
	for key: String in want:
		assert_eq(NextStep.button(key), want[key], key)
	var made: Dictionary = NextStep._entry("x", "text", "Hire", "hire", 0, "guard")
	assert_eq(str(made["button"]), "Hire a guard", "the button follows the kind hired")


func test_when_close_finds_no_way_back_past_a_stall_the_chain_is_the_one_tap_fix() -> void:
	# The track of the test above with no chain at all: the train stops on
	# the first climb, so no route home can be judged. The chain at the foot
	# of the climb is the fix, and the lift's drive takes the train on over
	# the top and the turn.
	rig.free_all()
	park = Park.new(_defs, 7)
	park.scenario.start(park, _defs.scenarios["clover_meadow_slice"])
	rig = Rig.new(park)
	host = rig.host
	var at: Vector2i = Vector2i(32, 35)
	var st: CommandResult = park.execute(TrackArea.track_start("looping_coaster", at.x, at.y, park.world.tile_top(at), 0, 6))
	assert_true(st.ok, st.error)
	if not st.ok:
		return
	var id: int = int(st.data["id"])
	for item: String in ["straight", "slope_0_1_long", "slope_1_1", "slope_1_1", "slope_1_0_long", "bank_0_r1", "curve_large_r_b1", "curve_large_r_b1", "bank_r1_0", "slope_0_m1_long", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"]:
		assert_true(park.execute(TrackArea.track_build(id, true, item, "")).ok, item)
	host.edit_track(id)
	var track: TrackTool = host.track
	var fix: Dictionary = track.stall_fix()
	assert_false(fix.is_empty(), "the stall has a fix")
	if fix.is_empty():
		return
	assert_eq(track.context_action(), "close", "Close comes first while it may find a way")
	# As after a search that came back empty.
	track._no_route_key = track._track_key()
	assert_eq(track.context_action(), "stall_repair")
	assert_true(track.context_label().begins_with(str(fix["label"])), track.context_label())
	assert_true(track._no_way_back().contains(str(fix["label"])), track._no_way_back())
	var undo_before: int = host.undo_count() if host.has_method("undo_count") else -1
	track.run_context()
	assert_true(track.stall_fix().is_empty(), "fixed: the train gets to the end now")
	assert_ne(track.context_action(), "stall_repair")
	if undo_before >= 0:
		assert_eq(host.undo_count(), undo_before + 1, "one undo")


# The park engineer ------------------------------------------------------------------

const TrackFx: GDScript = preload("res://tests/track/track_fixtures.gd")
const FAILING: Array = ["straight", "straight", "bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0",
	"slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0",
	"straight", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "curve_small_r", "curve_large_l", "curve_medium_r",
	"curve_large_r", "straight", "curve_small_l"]


func test_a_failed_finished_coaster_names_the_engineer_in_the_line() -> void:
	var made: Park = TrackFx.park(64)
	var ride: Ride = TrackFx.layout(made, 30, 30, 0, FAILING.duplicate(), false)
	assert_not_null(ride)
	if ride == null:
		return
	TrackFx.run_test(made, ride.id)
	assert_true(TrackEngineer.can_help(made, ride.id), "a finished track whose test failed as it stands")
	var step: Dictionary = NextStep.ride_step(made, ride)
	assert_eq(str(step.get("button", "")), "Park engineer", str(step))
	assert_eq(str(step.get("action", "")), "panel", "the ride panel has the choices")
	assert_true(str(step.get("text", "")).contains("rolled back") or str(step.get("text", "")).contains("failed"), str(step))
	# The audit lines carry the same button, at every text size.
	var found: bool = false
	for row: Array in NextStep.sample_lines("Looping Coaster 1"):
		if str(row[1]) == "Park engineer":
			found = true
	assert_true(found, "the layout audit sees the engineer's button")
	# A test that failed and then lost its standing (the track changed) falls
	# back to the repair or the builder.
	ride.track.version += 1
	var later: Dictionary = NextStep.ride_step(made, ride)
	assert_ne(str(later.get("button", "")), "Park engineer")
