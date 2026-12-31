# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A measuring run, not a test. For each park: the starting cash, the coaster
## types open on day one and those research brings later, the cheapest ready
## made coaster that two taps place and join there, the cheapest of those that
## suits half the guests or more, and the most exciting one that costs half the
## cash or less. The ghost starts from the park's opening view (the gate and
## the start path, as UiParkScreen.frame_start frames it), and the joining is
## the one the game does after the second tap (UiReadyRide). A price is what
## the park really pays: the track with its station, supports, cars and gates
## where the ghost lands, then the queue and the paths Connect lays, read as the
## cash before less the cash after. Each one found is tested until it opens.
## All parks:
##     `BATCH_OFF=1 bash scripts/cpu.sh 2900 --path . --script res://tests/track/reach_table.gd`
## `-- --parks=s05_old_gristmill_fair,s10_lantern_bay_boardwalk` measures only
## those. `--notest` leaves the tests out. `--all` prices every design the park
## can build. `--lively` looks only for the cheapest lively one: intensity
## 5.00 or more, suiting half the guests or more, for half the cash or less.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const MAX_TICKS: int = 12000
## Lively: intensity 5.00 or more, in hundredths.
const LIVELY: int = 500
const PARKS: PackedStringArray = ["clover_meadow_slice", "s02_brookside_commons", "s03_pinecone_hollow",
	"s04_harbor_lights_pier", "s05_old_gristmill_fair", "s06_saltmarsh_flats", "s07_copperbluff_quarry",
	"s08_twin_ponds_estate", "s09_windmill_ridge", "s10_lantern_bay_boardwalk", "s11_redrock_canyon",
	"s12_frostline_lodge", "s13_marigold_isles", "s14_sunken_garden_works", "s15_thistledown_downs",
	"s16_cinderpeak_caldera", "s17_halfmoon_lagoon", "s18_glassridge_heights", "s19_driftwood_delta",
	"s20_starlight_exposition", "s00_first_gates", "sandbox_meadow"]

var _defs: DefLibrary
var _test: bool = true
var _all: bool = false
var _lively_only: bool = false


func _initialize() -> void:
	var parks: PackedStringArray = PARKS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--parks="):
			parks = arg.trim_prefix("--parks=").split(",", false)
		elif arg == "--notest":
			_test = false
		elif arg == "--all":
			_all = true
		elif arg == "--lively":
			_lively_only = true
	_defs = DefLoader.new().load_all()
	for park_id: String in parks:
		_park(park_id)
	quit(0)


func _start(park_id: String) -> Park:
	var park: Park = Park.new(_defs, 1)
	park.scenario.start(park, _defs.scenario(park_id))
	return park


func _park(park_id: String) -> void:
	var began: int = Time.get_ticks_msec()
	var park: Park = _start(park_id)
	var cash: int = park.finance.cash
	var open: PackedStringArray = PackedStringArray()
	var later: PackedStringArray = PackedStringArray()
	var ids: PackedStringArray = PackedStringArray(_defs.rides.keys())
	ids.sort()
	for id: String in ids:
		if _defs.rides[id].category != "coaster":
			continue
		if RideArea.is_available(park, id):
			open.append(id)
		elif park.scenario.def.research.has(id):
			later.append(id)
	var rows: Array[Dictionary] = UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(park, _defs)))
	print("PARK %s cash $%d loan $%d of $%d. Open: %s. Later: %s. Buildable designs: %d" % [park_id, cash / 100,
		park.finance.loan / 100, park.finance.max_loan / 100, ", ".join(open), ", ".join(later), rows.size()])
	if rows.is_empty():
		print("  none")
		return
	var tried: Dictionary[String, Dictionary] = {}
	if not _lively_only:
		_picks(park_id, rows, cash, tried)
	_lively(park_id, rows, cash, tried)
	print("  (%d s)" % ((Time.get_ticks_msec() - began) / 1000))


## The cheapest, the cheapest that suits half the guests, and the most
## exciting for half the cash.
func _picks(park_id: String, rows: Array[Dictionary], cash: int, tried: Dictionary[String, Dictionary]) -> void:
	var by_cost: Array[Dictionary] = rows.duplicate()
	by_cost.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = (a["design"] as TrackDesign).flat_cost
		var cb: int = (b["design"] as TrackDesign).flat_cost
		return ca < cb if ca != cb else str(a["slot"]) < str(b["slot"]))
	var cheapest: String = ""
	var suited: String = ""
	for row: Dictionary in by_cost:
		var d: TrackDesign = row["design"]
		var slot: String = str(row["slot"])
		# Where the ghost lands can make it a little cheaper than on flat ground:
		# stop once the flat price is a tenth over the best found.
		if not _all and not cheapest.is_empty() and not suited.is_empty() \
				and d.flat_cost * 10 > int(tried[cheapest]["total"]) * 11 and d.flat_cost * 10 > int(tried[suited]["total"]) * 11:
			break
		var got: Dictionary = _place(park_id, d, false)
		tried[slot] = got
		_say(d, got, cash)
		if bool(got["joined"]):
			if cheapest.is_empty() or int(got["total"]) < int(tried[cheapest]["total"]):
				cheapest = slot
			if _suits(d) >= 50 and (suited.is_empty() or int(got["total"]) < int(tried[suited]["total"])):
				suited = slot
	var by_fun: Array[Dictionary] = []
	for row: Dictionary in rows:
		if (row["design"] as TrackDesign).flat_cost * 2 <= cash:
			by_fun.append(row)
	by_fun.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ea: int = (a["design"] as TrackDesign).excitement
		var eb: int = (b["design"] as TrackDesign).excitement
		return ea > eb if ea != eb else str(a["slot"]) < str(b["slot"]))
	var fun: String = ""
	for row: Dictionary in by_fun:
		var slot: String = str(row["slot"])
		if not tried.has(slot):
			tried[slot] = _place(park_id, row["design"], false)
			_say(row["design"], tried[slot], cash)
		if bool(tried[slot]["joined"]) and int(tried[slot]["total"]) * 2 <= cash:
			fun = slot
			break
	for pick: Array in [["CHEAPEST", cheapest], ["CHEAPEST SUITING HALF", suited], ["MOST EXCITING UNDER HALF", fun]]:
		var slot: String = str(pick[1])
		if slot.is_empty():
			print("  %s: none" % pick[0])
			continue
		var d: TrackDesign = _design(rows, slot)
		var got: Dictionary = tried[slot]
		if _test and not got.has("opened"):
			got["opened"] = str(_place(park_id, d, true).get("opened", "not placed"))
		print("  %s: %s (%s), $%d = %d%% of cash. E %.2f I %.2f N %.2f, suits %d%%. Test: %s" % [pick[0], d.name,
			d.ride, int(got["total"]) / 100, roundi(100.0 * float(got["total"]) / float(cash)), d.excitement / 100.0,
			d.intensity / 100.0, d.nausea / 100.0, _suits(d), str(got.get("opened", "not run"))])


## The cheapest lively design that suits half the guests or more and costs
## half the cash or less all in, tested. When there is none, the liveliest
## that suits half and costs half the cash or less on flat ground.
func _lively(park_id: String, rows: Array[Dictionary], cash: int, tried: Dictionary[String, Dictionary]) -> void:
	var lively: Array[Dictionary] = []
	for row: Dictionary in rows:
		var d: TrackDesign = row["design"]
		if d.intensity >= LIVELY and _suits(d) >= 50 and d.flat_cost * 20 <= cash * 11:
			lively.append(row)
	lively.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = (a["design"] as TrackDesign).flat_cost
		var cb: int = (b["design"] as TrackDesign).flat_cost
		return ca < cb if ca != cb else str(a["slot"]) < str(b["slot"]))
	for row: Dictionary in lively:
		var slot: String = str(row["slot"])
		var d: TrackDesign = row["design"]
		if not tried.has(slot):
			tried[slot] = _place(park_id, d, false)
			_say(d, tried[slot], cash)
		var got: Dictionary = tried[slot]
		if bool(got["joined"]) and int(got["total"]) * 2 <= cash:
			if _test and not got.has("opened"):
				got["opened"] = str(_place(park_id, d, true).get("opened", "not placed"))
			print("  LIVELY UNDER HALF: %s (%s), $%d = %d%% of cash. E %.2f I %.2f N %.2f, suits %d%%. Test: %s" % [d.name, d.ride,
				int(got["total"]) / 100, roundi(100.0 * float(got["total"]) / float(cash)), d.excitement / 100.0, d.intensity / 100.0,
				d.nausea / 100.0, _suits(d), str(got.get("opened", "not run"))])
			return
	var best: TrackDesign = null
	for row: Dictionary in rows:
		var d: TrackDesign = row["design"]
		if _suits(d) >= 50 and d.flat_cost * 2 <= cash and (best == null or d.intensity > best.intensity):
			best = d
	var instead: String = "none" if best == null else "%s (%s) I %.2f N %.2f, suits %d%%, flat $%d" % [best.name, best.ride,
		best.intensity / 100.0, best.nausea / 100.0, _suits(best), best.flat_cost / 100]
	print("  LIVELY UNDER HALF: none. The liveliest that suits half for half the cash: %s" % instead)


func _design(rows: Array[Dictionary], slot: String) -> TrackDesign:
	for row: Dictionary in rows:
		if str(row["slot"]) == slot:
			return row["design"]
	return null


func _suits(d: TrackDesign) -> int:
	return RideMath.suits_percent(d.intensity, d.nausea)


func _say(d: TrackDesign, got: Dictionary, cash: int) -> void:
	var line: String = "  %s (%s): flat $%d" % [d.name, d.ride, d.flat_cost / 100]
	if not bool(got["fits"]):
		line += ", DOES NOT FIT: " + str(got["why"])
	else:
		line += ", placed $%d at %s turn %d, with joining $%d (%d%%)" % [int(got["place"]) / 100, str(got["at"]), int(got["rot"]),
			int(got["total"]) / 100, roundi(100.0 * float(got["total"]) / float(cash))]
		line += ", joined" if bool(got["joined"]) else ", NOT JOINED: " + str(got["why"])
	print(line)


## A fresh park, the two taps on the design from the opening view, and the
## joining the game does after the second tap (UiReadyRide.finish). With test,
## the test runs too, and "opened" says how it ended.
func _place(park_id: String, d: TrackDesign, test: bool) -> Dictionary:
	var park: Park = _start(park_id)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var w: World = park.world
	var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * UiParkScreen.START_INLAND_TILES
	tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
	var middle: Vector2 = rig.at(tile)
	host.set_free_view(Rect2(middle - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
	var got: Dictionary = {"fits": false, "joined": false, "why": ""}
	var cash0: int = park.finance.cash
	host.start_design(d)
	var tool: DesignTool = host.designing
	if tool == null:
		got["why"] = "no tool"
		rig.free_all()
		return got
	got["fits"] = bool(host.info().get("can_confirm", false))
	got["why"] = str(host.info().get("text", ""))
	got["at"] = tool.station_tile()
	got["rot"] = tool.rot
	if not bool(got["fits"]):
		rig.free_all()
		return got
	var made: CommandResult = park.execute(tool.command())
	host.close_tool()
	if not made.ok:
		got["fits"] = false
		got["why"] = ToolText.reason(park, made)
		rig.free_all()
		return got
	var id: int = int(made.data.get("id", 0))
	got["place"] = cash0 - park.finance.cash
	var ride: Ride = park.rides.ride(id)
	if not RideLink.problem(park, ride).is_empty():
		var plan: Dictionary = host.plan_connect(id)
		var commands: Array[Dictionary] = plan["commands"]
		if commands.is_empty():
			got["why"] = str(plan["text"]) if not str(plan["text"]).is_empty() else "No path leads to it yet."
		elif not park.finance.can_pay(int(plan["cost"])):
			got["why"] = "joining costs $%d" % (int(plan["cost"]) / 100)
		else:
			got["why"] = host.connect_ride(id, plan)
	got["total"] = cash0 - park.finance.cash
	got["joined"] = RideLink.problem(park, ride).is_empty()
	if test and bool(got["joined"]):
		var started: CommandResult = park.execute(RideArea.ride_test(id, true))
		var ticks: int = 0
		while started.ok and ride.state != Ride.State.OPEN and ticks < MAX_TICKS and ride.track.test_state != TrackRide.TestState.FAILED:
			park.tick()
			ticks += 1
		got["opened"] = ("opened after %d ticks" % ticks) if ride.state == Ride.State.OPEN else ("NOT OPEN after %d ticks: %s %s" % [ticks, ride.test_fail, started.error])
	rig.free_all()
	return got
