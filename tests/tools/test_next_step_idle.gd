# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The quiet stretch (NextStep.idle_steps): after the first rides something is
## always lit while the player has money, never the same kind of ride again, and
## it stops by itself for a player who builds on their own.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Base: GDScript = preload("res://tests/tools/test_next_step.gd")

var park: Park
var rig: Variant
var host: ToolHost
var _defs: DefLibrary
var _helper: Variant


func before_each() -> void:
	NextStep._fit_key = ""
	_defs = DefLoader.new().load_all()
	park = Park.new(_defs, 5)
	park.scenario.start(park, _defs.scenarios.get("clover_meadow_slice"))
	rig = Rig.new(park)
	host = rig.host
	_helper = Base.new()
	_helper.park = park
	_helper.host = host


func after_each() -> void:
	NextStep.fit_probe = Callable()
	NextStep._fit_key = ""
	rig.free_all()
	_helper = null


## A ride of this kind, joined and open, with a mechanic so nothing else is listed.
func _open_ride(def_id: String) -> Ride:
	var ride: Ride = _helper._place(def_id)
	assert_not_null(ride)
	host.connect_ride(ride.id)
	park.execute(RideArea.ride_open(ride.id))
	return ride


func _hire() -> void:
	park.execute(StaffArea.staff_hire("mechanic"))


## The room search is shared over reads: read until it has settled.
func _all() -> Array[Dictionary]:
	for i: int in 400:
		var before: int = NextStep.fit_checks
		NextStep.suggest_ride(park)
		if NextStep.fit_checks == before:
			break
	return NextStep.all(park)


func _ids(list: Array[Dictionary]) -> PackedStringArray:
	return _helper._ids(list)


func test_more_rides_names_a_kind_the_park_has_not_got() -> void:
	_open_ride("carousel")
	var step: Dictionary = {}
	for s: Dictionary in _all():
		if str(s["id"]) == "more_rides":
			step = s
	assert_false(step.is_empty(), "another ride is wanted")
	assert_eq(str(step["action"]), "place_ride")
	assert_ne(str(step["def"]), "carousel", "not the ride the park has")
	assert_eq(NextStep.act(step, host), "")
	assert_eq(host.tool_name(), "place_ride", "the ghost is in hand")
	assert_eq(host.placer.def_id, str(step["def"]))


func test_the_quiet_stretch_offers_a_different_ride_each_time() -> void:
	_open_ride("carousel")
	_open_ride("spinning_cups")
	_open_ride("swinging_ship")
	_hire()
	var list: Array[Dictionary] = _all()
	var first: Dictionary = list[0] if not list.is_empty() else {}
	assert_eq(str(first.get("id", "")), "different_ride", "three rides, a mechanic: something is still lit")
	var seen: Array[String] = ["carousel", "spinning_cups", "swinging_ship"]
	assert_false(seen.has(str(first.get("def", ""))), "never a kind the park already has")
	assert_true(str(first["text"]).contains("Try the"))


func test_the_ladder_goes_on_to_a_stall_then_a_coaster_then_speed() -> void:
	for def_id: String in ["carousel", "spinning_cups", "swinging_ship", "big_wheel"]:
		_open_ride(def_id)
	_hire()
	park.finance.cash = 50_000_000
	var list: PackedStringArray = _ids(_all())
	assert_eq(list[0], "different_ride", "four rides: a fifth kind comes first")
	var at: int = list.find("first_coaster")
	assert_true(at > 0, "money for a ready made coaster")
	assert_eq(str(_all()[at]["button"]), "Pick one")
	assert_eq(NextStep.act(_all()[at], host), "ready", "the screen opens the ready made list")
	assert_true(list.has("faster"), "then speed")
	assert_eq(NextStep.act(_all().back(), host), "faster")
	# No money for a coaster: speed alone.
	park.finance.cash = 1000
	var poor: PackedStringArray = _ids(_all())
	assert_false(poor.has("first_coaster"))
	assert_true(poor.has("faster"))


func test_a_stall_guests_will_need_soon_comes_before_the_coaster() -> void:
	for def_id: String in ["carousel", "spinning_cups", "swinging_ship", "big_wheel"]:
		_open_ride(def_id)
	_hire()
	park.finance.cash = 50_000_000
	for i: int in 7:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.inside = true
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
	var list: PackedStringArray = _ids(_all())
	assert_true(list.has("food_soon"), "seven guests will want food")
	assert_true(list.find("different_ride") < list.find("food_soon"), "rides first, then what guests need")
	assert_true(list.find("food_soon") < list.find("first_coaster"), "then the coaster")
	var step: Dictionary = _all()[list.find("food_soon")]
	assert_eq(str(step["action"]), "place")
	NextStep.act(step, host)
	assert_true(host.placer.from_step, "one stall was asked for")


func test_a_player_who_builds_on_their_own_is_left_alone() -> void:
	# Six rides or four kinds, a coaster of their own: no variety, no coaster, no speed.
	for def_id: String in ["carousel", "spinning_cups", "swinging_ship", "big_wheel", "mini_golf", "hedge_maze"]:
		_open_ride(def_id)
	_hire()
	park.finance.cash = 50_000_000
	var list: PackedStringArray = _ids(_all())
	assert_false(list.has("different_ride"))
	assert_true(list.has("faster"), "a young park: speed is still named")
	park.clock.tick = 31 * SimClock.TICKS_PER_DAY
	var older: PackedStringArray = _ids(_all())
	assert_false(older.has("faster"), "an older park: speed is not named")
	assert_false(older.has("different_ride"), "six rides: no more are asked for")


func test_no_suggestion_the_cash_cannot_pay() -> void:
	_open_ride("carousel")
	park.finance.cash = 1000
	assert_eq(NextStep.suggest_ride(park), "")


func test_the_ladder_costs_little_to_read() -> void:
	for def_id: String in ["carousel", "spinning_cups", "swinging_ship", "big_wheel"]:
		_open_ride(def_id)
	_hire()
	park.finance.cash = 50_000_000
	_all()
	# The best of ten rounds: other programs on the machine only ever add time.
	var each: float = INF
	for round_no: int in 10:
		var t0: int = Time.get_ticks_usec()
		for i: int in 10:
			NextStep.idle_steps(park, 4, 5)
		each = minf(each, float(Time.get_ticks_usec() - t0) / 10000.0)
	print("next step read, the quiet stretch: %.2f ms" % each)
	# About 1 ms on the dev PC, twice a second. The limit leaves room for a busy machine.
	assert_true(each < 3.0, "a read costs %.2f ms" % each)


func test_the_scenarios_goal_names_the_stall_and_the_ride_it_still_wants() -> void:
	for def_id: String in ["carousel", "spinning_cups", "swinging_ship", "big_wheel", "mini_golf", "hedge_maze"]:
		_open_ride(def_id)
	_hire()
	park.finance.cash = 50_000_000
	var list: Array[Dictionary] = _all()
	var ids: PackedStringArray = _ids(list)
	assert_true(ids.has("goal_stall"), "Open a food stall and a drink stall is a milestone here: %s" % str(ids))
	assert_false(ids.has("goal_ride"), "one goal line at a time: the ride comes after the stall")
	var stall: Dictionary = list[ids.find("goal_stall")]
	assert_true(str(stall["text"]).begins_with("Goal: open a "))
	assert_eq(NextStep.act(stall, host), "")
	assert_true(host.placer.from_step)
	host.cancel()
	var ride: Dictionary = GoalStep._ride_type(park, "looping_coaster")
	assert_eq(str(ride["text"]), "Goal: open the Looping Coaster.")
	assert_eq(NextStep.act(ride, host), "ready", "a coaster with a ready made design goes to the ready made list")


func test_the_room_search_is_shared_over_reads_and_a_failure_is_remembered() -> void:
	for def_id: String in ["carousel", "spinning_cups"]:
		_open_ride(def_id)
	park.finance.cash = 50_000_000
	NextStep.fit_probe = func(_p: Park, _id: String, _t: Vector2i) -> bool: return false
	NextStep.fit_checks = 0
	NextStep._fit_key = ""
	var first: int = 0
	var reads: int = 0
	# Nothing fits: each read makes at most the budget, until the whole area is searched.
	while reads < 600:
		var before: int = NextStep.fit_checks
		assert_eq(NextStep.suggest_ride(park), "", "nothing fits, nothing is suggested")
		assert_true(NextStep.fit_checks - before <= NextStep.FIT_BUDGET_SMALL, "a read makes %d checks" % (NextStep.fit_checks - before))
		reads += 1
		if NextStep.fit_checks == before:
			break
		first += NextStep.fit_checks - before
	assert_true(reads < 600, "the search ends")
	assert_true(first > 0 and first <= NextStep.FIT_TRIES * 225 and first <= NextStep.FIT_TRIES * NextStep._fit_order().size())
	# The failure is remembered: further reads make no checks at all.
	var settled: int = NextStep.fit_checks
	for i: int in 20:
		NextStep.suggest_ride(park)
		_all()
	assert_eq(NextStep.fit_checks, settled, "no further checks while nothing changed")
	# A change near the gate starts the search again, once.
	park.world.land_version += 1
	NextStep.suggest_ride(park)
	assert_true(NextStep.fit_checks > settled, "a changed land is searched again")


func test_the_ride_stays_on_the_line_while_the_room_is_searched_again() -> void:
	for def_id: String in ["carousel", "spinning_cups"]:
		_open_ride(def_id)
	park.finance.cash = 50_000_000
	var offered: String = ""
	for i: int in 600:
		offered = NextStep.suggest_ride(park)
		if not offered.is_empty():
			break
	assert_false(offered.is_empty(), "the park has room for a ride")
	# A guest breaks a bench, a handyman mends it: no new search.
	var before: int = NextStep.fit_checks
	park.world.items_version += 1
	assert_eq(NextStep.suggest_ride(park), offered)
	assert_eq(NextStep.fit_checks, before, "a broken bench is no reason to search")
	# The land changes and nothing fits any more: the line keeps the ride until the
	# search has ended, then it goes.
	NextStep.fit_probe = func(_p: Park, _id: String, _t: Vector2i) -> bool: return false
	park.world.land_version += 1
	assert_eq(NextStep.suggest_ride(park), offered, "it stays while the search runs")
	var reads: int = 1
	while reads < 600 and not NextStep.suggest_ride(park).is_empty():
		reads += 1
	assert_true(reads > 1 and reads < 600, "and goes when the search has found nothing: %d reads" % reads)
	# Another park starts with nothing of this one.
	NextStep._fit_done = true
	NextStep._fit_def = offered
	var other: Park = Park.new(_defs, 6)
	other.scenario.start(other, _defs.scenarios.get("clover_meadow_slice"))
	assert_eq(NextStep.suggest_ride(other), "", "the answer of one park is not shown in another")



func test_a_price_over_what_guests_pay_gets_its_own_row_that_sets_the_liked_price() -> void:
	var ride: Ride = _open_ride("carousel")
	_hire()
	park.finance.cash = 5_000_000
	var liked: int = park.rides.suggested_price(park, ride)
	assert_true(liked > 0, "the ride has a liked price")
	park.execute(RideArea.ride_set(ride.id, "price", (park.rides.fair_price(park, ride) / 10 + 1) * 10))
	var step: Dictionary = {}
	for s: Dictionary in NextStep.all(park):
		if str(s["id"]).begins_with("dear"):
			step = s
	assert_false(step.is_empty(), "a price over the line is listed")
	assert_true(str(step["text"]).contains("costs more than guests will pay"), str(step))
	assert_eq(str(step["button"]), "Set %s" % ToolText.money(liked))
	assert_eq(NextStep.act(step, host), "")
	assert_eq(park.rides.ride(ride.id).price, liked)
	for s2: Dictionary in NextStep.all(park):
		assert_false(str(s2["id"]).begins_with("dear"), "the row ends once the price is set")
