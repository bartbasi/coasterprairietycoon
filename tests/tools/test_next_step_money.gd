# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A player who taps every lit step must not be taken to the red by one: the hire
## lines wait for the new hire, stop at a sensible number and are never lit for a
## park that cannot carry the wage.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Base: GDScript = preload("res://tests/tools/test_next_step.gd")

var park: Park
var rig: Variant
var host: ToolHost
var _helper: Variant


func before_each() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("clover_meadow_slice"))
	rig = Rig.new(park)
	host = rig.host
	_helper = Base.new()
	_helper.park = park
	_helper.host = host


func after_each() -> void:
	rig.free_all()
	_helper = null


## Lays path tiles near the gate until the park has this many.
func _lay_paths(total: int) -> void:
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	for k: int in range(0, 1600):
		if park.world.paths.ids.size() >= total:
			return
		var t: Vector2i = gate.tile + Vector2i(k % 40 - 20, k / 40 - 20)
		if not park.world.in_map(t) or not park.world.in_map(t + Vector2i.RIGHT):
			continue
		var z: int = park.world.tile_low(t)
		park.execute(WorldArea.path_place([[t.x, t.y, z, 0], [t.x + 1, t.y, z, 0]], PathNode.KIND_PATH, "paved"))


func _tap(step: Dictionary) -> void:
	NextStep.act(step, host)
	if not host.tool_name().is_empty():
		host.close_tool()


## Taps every lit step once a game day for DAYS days in a park whose guests all
## mind the litter. Returns {"lowest": cash, "hires": [tick, ...], "taps": n}.
func _year(days: int) -> Dictionary:
	_helper._busy_park(_helper._rows("T36", 100000))
	var lowest: int = park.finance.cash
	var hires: Array[int] = []
	var taps: int = 0
	var staff: int = park.staff.ids.size()
	for day: int in days:
		for i: int in SimClock.TICKS_PER_DAY:
			park.tick()
		park.guests.set("_summary", _helper._rows("T36", 100000))
		for step: Dictionary in NextStep.all(park):
			if str(step["action"]) in ["hire", "place", "place_item", "set_price"]:
				_tap(step)
				taps += 1
		if park.staff.ids.size() > staff:
			hires.append(park.clock.tick)
			staff = park.staff.ids.size()
		lowest = mini(lowest, park.finance.cash)
	return {"lowest": lowest, "hires": hires, "taps": taps}


func test_a_dirty_park_with_every_step_tapped_for_a_year_never_goes_broke() -> void:
	_lay_paths(130)
	var t0: int = Time.get_ticks_msec()
	var got: Dictionary = _year(360)
	print("MONEY a year, dirty park: lowest cash %d, hires at %s, taps %d, %d s" % [int(got["lowest"]), str(got["hires"]), int(got["taps"]), (Time.get_ticks_msec() - t0) / 1000])
	assert_true(int(got["lowest"]) > 0, "cash stayed above zero: lowest %d" % int(got["lowest"]))
	assert_true(park.staff.count_of("handyman") <= NextStep.handymen_wanted(park), "no more handymen than the paths call for: %d" % park.staff.count_of("handyman"))
	var hires: Array = got["hires"]
	for i: int in range(1, hires.size()):
		assert_true(int(hires[i]) - int(hires[i - 1]) >= NextStep.HIRE_QUIET_DAYS * SimClock.TICKS_PER_DAY, "a week between hires")


func test_a_park_that_cannot_carry_the_wage_is_never_told_to_hire() -> void:
	_helper._busy_park(_helper._rows("T36", 100000))
	park.finance.cash = StaffStore.HIRE_FEE + NextStep.HIRE_MONTHS * park.staff.wage("handyman", 1) - 1
	_lay_paths(130)
	for s: Dictionary in NextStep.all(park):
		assert_ne(str(s["action"]), "hire", "no hire line with %d in the bank: %s" % [park.finance.cash, str(s["id"])])


func test_the_number_wanted_follows_the_length_of_the_paths() -> void:
	assert_eq(NextStep.handymen_wanted(park), 1)
	_lay_paths(130)
	assert_true(NextStep.handymen_wanted(park) >= 2, "a longer path calls for another: %d paths" % park.world.paths.ids.size())
