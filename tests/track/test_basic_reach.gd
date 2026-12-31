# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every park opens with a coaster it can afford. Two taps place a ready made
## one from the park's opening view (the gate and the start path, as the park
## screen frames it), the game joins it to the paths the way it does after the
## second tap, and the ride passes its test and opens. It suits half of the
## guests or more, and all in it costs a quarter of the starting cash or less:
## the track where the ghost lands with its station, supports, cars and gates,
## then the queue and the paths Connect for me lays. REACH names the parks
## where no coaster is that cheap, and why. Every campaign park and the
## sandbox also open a lively one, of intensity 5 or more, for half the cash.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Basic: GDScript = preload("res://tests/track/test_basic_designs.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const TEST_LIMIT: int = 12000
## The share of guests the coaster must suit, in percent.
const SUITS: int = 50
## How many of the cheapest designs that might do are tried in a park.
const TRIES: int = 4
## The tutorial park plays like the others: its last steps build a coaster.
const TUTORIAL: String = "s00_first_gates"
## The parks where a quarter of the starting cash buys no coaster, and the percent
## that does.
##   s05 Old Gristmill Fair: wooden coasters only, and $12,000. A wooden
##     station, three cars and the gates cost $2,560 before any track, and a
##     track under 180 m draws a warning, so the cheapest (Plank Lane, $4,794)
##     is 40% before it is joined.
const REACH: Array = [["s05_old_gristmill_fair", 45]]
## A lively coaster: intensity 5.00 or more, in hundredths, for this percent
## of the starting cash or less. The tutorial is left out: it has the junior
## coaster alone, gentle on purpose.
const LIVELY: int = 500
const LIVELY_SHARE: int = 50

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fx.library()
	return _lib


func _reach(park_id: String) -> int:
	for row: Array in REACH:
		if str(row[0]) == park_id:
			return int(row[1])
	return 25


func _start(park_id: String) -> Park:
	var park: Park = Park.new(_defs(), 1)
	park.scenario.start(park, _defs().scenarios.get(park_id))
	return park


func test_every_park_opens_a_coaster_it_can_afford() -> void:
	var parks: PackedStringArray = Basic.PARKS.duplicate()
	parks.append(TUTORIAL)
	for park_id: String in parks:
		var share: int = _reach(park_id)
		var found: String = _opens(park_id, share, 0)
		assert_false(found.begins_with("none"), "%s opens a coaster that suits %d%% of guests for %d%% of its cash: %s" % [park_id, SUITS, share, found])
		print("    %s: %s" % [park_id, found])


func test_every_park_opens_a_lively_coaster_for_half_its_cash() -> void:
	for park_id: String in Basic.PARKS:
		var found: String = _opens(park_id, LIVELY_SHARE, LIVELY)
		assert_false(found.begins_with("none"), "%s opens a coaster of intensity %.2f or more that suits %d%% of guests for %d%% of its cash: %s" \
				% [park_id, LIVELY / 100.0, SUITS, LIVELY_SHARE, found])
		print("    %s: %s" % [park_id, found])


## Tries the ready made coasters this park can build that suit enough guests,
## rate at least least_i for intensity and, on flat ground, cost no more than
## share percent of the cash: cheapest first, TRIES of them at most. Returns
## the first that opens with all it took inside the share and its ratings as
## asked, or "none: " and what each try said.
func _opens(park_id: String, share: int, least_i: int) -> String:
	var park: Park = _start(park_id)
	var cash: int = park.finance.cash
	var picks: Array[TrackDesign] = []
	for id: String in _defs().design_ids():
		var d: TrackDesign = _defs().designs[id]
		if d.built_in and d.availability(park).is_empty() and d.flat_cost * 100 <= cash * share \
				and d.intensity >= least_i and RideMath.suits_percent(d.intensity, d.nausea) >= SUITS:
			picks.append(d)
	picks.sort_custom(func(a: TrackDesign, b: TrackDesign) -> bool:
		return a.flat_cost < b.flat_cost if a.flat_cost != b.flat_cost else a.id < b.id)
	var said: PackedStringArray = PackedStringArray()
	for d: TrackDesign in picks.slice(0, TRIES):
		var got: Dictionary = _two_taps(park_id, d)
		said.append("%s: %s" % [d.name, got["said"]])
		var rated: bool = int(got["intensity"]) >= least_i and RideMath.suits_percent(int(got["intensity"]), int(got["nausea"])) >= SUITS
		if bool(got["opened"]) and rated and int(got["total"]) * 100 <= cash * share:
			return "%s, $%d of $%d (%d%%), I %.2f" % [d.name, int(got["total"]) / 100, cash / 100, roundi(100.0 * float(got["total"]) / float(cash)),
				int(got["intensity"]) / 100.0]
	return "none: " + "; ".join(said)


## A fresh park, the two taps on the design from the opening view, the joining
## the game does next (UiReadyRide.finish), and the test. Returns {"opened",
## "total" (cents paid), "intensity", "nausea" (as the test rated it),
## "said"}.
func _two_taps(park_id: String, d: TrackDesign) -> Dictionary:
	var park: Park = _start(park_id)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var w: World = park.world
	var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * UiParkScreen.START_INLAND_TILES
	tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
	host.set_free_view(Rect2(rig.at(tile) - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
	var got: Dictionary = {"opened": false, "total": 0, "intensity": 0, "nausea": 0, "said": ""}
	var cash0: int = park.finance.cash
	host.start_design(d)
	var tool: DesignTool = host.designing
	if tool == null:
		got["said"] = "no tool"
		rig.free_all()
		return got
	var made: CommandResult = park.execute(tool.command())
	host.close_tool()
	if not made.ok:
		got["said"] = "does not place: " + ToolText.reason(park, made)
		rig.free_all()
		return got
	var id: int = int(made.data.get("id", 0))
	var ride: Ride = park.rides.ride(id)
	if not RideLink.problem(park, ride).is_empty():
		var plan: Dictionary = host.plan_connect(id, true)
		if not (plan["commands"] as Array).is_empty() and park.finance.can_pay(int(plan["cost"])):
			host.connect_ride(id, plan)
	got["total"] = cash0 - park.finance.cash
	if not RideLink.problem(park, ride).is_empty():
		got["said"] = "not joined: " + RideLink.problem(park, ride)
		rig.free_all()
		return got
	var started: CommandResult = park.execute(RideArea.ride_test(id, true))
	var n: int = 0
	while started.ok and ride.state != Ride.State.OPEN and n < TEST_LIMIT and ride.track.test_state != TrackRide.TestState.FAILED:
		park.tick()
		n += 1
	got["opened"] = ride.state == Ride.State.OPEN
	got["intensity"] = ride.intensity
	got["nausea"] = ride.nausea
	got["said"] = "opens for $%d" % (int(got["total"]) / 100) if bool(got["opened"]) else "does not open: %s %s" % [ride.test_fail, started.error]
	rig.free_all()
	return got
