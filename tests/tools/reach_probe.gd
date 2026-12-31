# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A measuring run, not a test (tests/track/reach_table.gd, with the numbers
## the start search needs): for each park, the designs the park can build in
## order of flat price, each placed from the opening view by DesignTool's sliced
## search and joined as the game does after the second tap. Per design it
## prints what the park pays all in, how far the station is from the middle of
## the opening view, the turn, whether it joined, the worst slice and the total
## search time. The last line of a park is the cheapest design that joined.
##     `BATCH_OFF=1 bash scripts/cpu.sh 900 --path . --script res://tests/tools/reach_probe.gd`
## `-- --parks=s08_twin_ponds_estate,s10_lantern_bay_boardwalk` picks parks.
## `--old` is the search before NEAR_COST and the extra checks, `--near=N` sets NEAR_COST.
## `--drag` times DesignTool._recheck() on drags instead (see _drag): per park, the
## cheapest design (`--designs=Name,Name` picks others) moved over 64 spots: a drag
## step (look waiting), then the look at rest, its worst frame and its total, in ms.
## `--finish` times what a tap, Turn or Higher costs in the first frame of the search
## and the worst frame after it, for every design of every park (see _finish_park).
## `--all` prices every design of a park (else it stops once the flat price is
## a tenth over the best found).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const PARKS: PackedStringArray = ["clover_meadow_slice", "s02_brookside_commons", "s03_pinecone_hollow",
	"s04_harbor_lights_pier", "s05_old_gristmill_fair", "s06_saltmarsh_flats", "s07_copperbluff_quarry",
	"s08_twin_ponds_estate", "s09_windmill_ridge", "s10_lantern_bay_boardwalk", "s11_redrock_canyon",
	"s12_frostline_lodge", "s13_marigold_isles", "s14_sunken_garden_works", "s15_thistledown_downs",
	"s16_cinderpeak_caldera", "s17_halfmoon_lagoon", "s18_glassridge_heights", "s19_driftwood_delta",
	"s20_starlight_exposition", "s00_first_gates", "sandbox_meadow"]

var _defs: DefLibrary
var _all: bool = false
var _worst_us: int = 0
var _worst_where: String = ""
var _total_us: int = 0
var _count: int = 0
var _connect_us: int = 0
var _connect_worst_us: int = 0
var _connect_n: int = 0
var _near: int = DesignTool.NEAR_COST
var _extra: bool = true
var _drag_on: bool = false
var _finish_on: bool = false
var _finish_us: PackedInt64Array = PackedInt64Array()
var _finish_where: Array[String] = []


func _initialize() -> void:
	var parks: PackedStringArray = PARKS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--parks="):
			parks = arg.trim_prefix("--parks=").split(",", false)
		elif arg == "--all":
			_all = true
		elif arg == "--finish":
			_finish_on = true
		elif arg == "--drag":
			_drag_on = true
		elif arg == "--old":
			_near = 0
			_extra = false
		elif arg.begins_with("--near="):
			_near = int(arg.trim_prefix("--near="))
	_defs = DefLoader.new().load_all()
	for park_id: String in parks:
		if _finish_on:
			_finish_park(park_id)
		elif _drag_on:
			_drag_park(park_id)
		else:
			_park(park_id)
	if _finish_on:
		_finish_report()
	if _drag_on or _finish_on:
		quit(0)
		return
	print("ALL: %d searches, worst slice %d us (%s), mean total %d us. Connect for me: %d joins, total %d ms, mean %d us, worst %d us" % [_count, _worst_us, _worst_where, _total_us / maxi(1, _count), _connect_n, _connect_us / 1000, _connect_us / maxi(1, _connect_n), _connect_worst_us])
	quit(0)


## The drag test: the ghost is started and then put on 64 spots of a grid around
## where it began (three tiles apart), as a finger would move it, and each
## _recheck() is timed with the look for a way to a path off and on. Parks:
## --parks=, designs: --designs=Name,Name (default: the cheapest the park builds).
func _drag_park(park_id: String) -> void:
	var names: PackedStringArray = PackedStringArray()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--designs="):
			names = arg.trim_prefix("--designs=").split(",", false)
	var park: Park = _start(park_id)
	var rows: Array[Dictionary] = UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(park, _defs)))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["design"] as TrackDesign).flat_cost < (b["design"] as TrackDesign).flat_cost)
	var picked: Array[TrackDesign] = []
	for row: Dictionary in rows:
		var d: TrackDesign = row["design"]
		if (names.is_empty() and picked.is_empty()) or names.has(d.name):
			picked.append(d)
	for d: TrackDesign in picked:
		_drag(park_id, d)


func _drag(park_id: String, d: TrackDesign) -> void:
	var park: Park = _start(park_id)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var w: World = park.world
	var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * UiParkScreen.START_INLAND_TILES
	tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
	host.set_free_view(Rect2(rig.at(tile) - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
	var tool: DesignTool = DesignTool.new()
	tool.design = d
	host.designing = tool
	host._set_tool(tool)
	tool.finish_search()
	var home: Vector2i = tool._tile
	var step: PackedInt64Array = PackedInt64Array()
	var worst: PackedInt64Array = PackedInt64Array()
	var total: PackedInt64Array = PackedInt64Array()
	var frames: PackedInt64Array = PackedInt64Array()
	var unsure: int = 0
	var fits: int = 0
	for i: int in 64:
		var at: Vector2i = home + Vector2i((i % 8 - 4) * 3, (i / 8 - 4) * 3)
		if not w.in_map(at):
			continue
		tool._tile = at
		var t0: int = Time.get_ticks_usec()
		tool._recheck(false)
		step.append(Time.get_ticks_usec() - t0)
		if tool._result == null or not tool._result.ok:
			continue
		fits += 1
		# The ghost rests: the look runs a slice a frame.
		tool._look_due_ms = 0
		var worst_us: int = 0
		var sum_us: int = 0
		var n: int = 0
		while (tool._look_due_ms >= 0 or tool._lk_active) and n < 200:
			t0 = Time.get_ticks_usec()
			tool.frame(0)
			var us: int = Time.get_ticks_usec() - t0
			worst_us = maxi(worst_us, us)
			sum_us += us
			n += 1
		worst.append(worst_us)
		total.append(sum_us)
		frames.append(n)
		if tool.join_unsure:
			unsure += 1
	print("DRAG %s / %s: %d path pieces, %d fit, %d say may not join. ms, median / p95 / max. Drag step %s / %s / %s. At rest: worst frame %s / %s / %s, whole look %s / %s / %s, frames %s / %s / %s" % [
		park_id, d.name, w.paths.ids.size(), fits, unsure,
		_ms(step, 50), _ms(step, 95), _ms(step, 100), _ms(worst, 50), _ms(worst, 95), _ms(worst, 100),
		_ms(total, 50), _ms(total, 95), _ms(total, 100), _n(frames, 50), _n(frames, 95), _n(frames, 100)])
	rig.free_all()


func _n(list: PackedInt64Array, pct: int) -> String:
	if list.is_empty():
		return "-"
	var sorted: PackedInt64Array = list.duplicate()
	sorted.sort()
	return str(sorted[clampi(ceili(float(sorted.size()) * float(pct) / 100.0) - 1, 0, sorted.size() - 1)])


func _ms(list: PackedInt64Array, pct: int) -> String:
	if list.is_empty():
		return "-"
	var sorted: PackedInt64Array = list.duplicate()
	sorted.sort()
	var i: int = clampi(ceili(float(sorted.size()) * float(pct) / 100.0) - 1, 0, sorted.size() - 1)
	return "%.2f" % (float(sorted[i]) / 1000.0)


## For every design of the park, each of a tap on the map, Turn and Higher as the
## first thing after the ghost is asked for: the call itself and then every frame
## until the search and the look have ended. The number kept is the worst single
## frame of the whole run, in ms.
func _finish_park(park_id: String) -> void:
	var park: Park = _start(park_id)
	var rows: Array[Dictionary] = UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(park, _defs)))
	for row: Dictionary in rows:
		var d: TrackDesign = row["design"]
		for action: String in ["tap", "turn", "higher"]:
			var made: Park = _start(park_id)
			var rig: Variant = Rig.new(made)
			var host: ToolHost = rig.host
			var w: World = made.world
			var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * UiParkScreen.START_INLAND_TILES
			tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
			host.set_free_view(Rect2(rig.at(tile) - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
			var tool: DesignTool = DesignTool.new()
			tool.design = d
			tool.sliced = true
			tool.near_cost = _near
			tool.extra_checks = _extra
			host.designing = tool
			host._set_tool(tool)
			var t0: int = Time.get_ticks_usec()
			if action == "tap":
				tool.tap(rig.at(tile))
			elif action == "turn":
				tool.rotate()
			else:
				tool.move_height(1)
			var worst_us: int = Time.get_ticks_usec() - t0
			var n: int = 0
			while (tool.searching or tool._look_due_ms >= 0 or tool._lk_active) and n < 6000:
				t0 = Time.get_ticks_usec()
				rig.advance(16)
				worst_us = maxi(worst_us, Time.get_ticks_usec() - t0)
				n += 1
			_finish_us.append(worst_us)
			_finish_where.append("%s / %s / %s: worst frame %.1f ms over %d frames" % [park_id, d.name, action, worst_us / 1000.0, n])
			rig.free_all()


func _finish_report() -> void:
	var order: Array[int] = []
	for i: int in _finish_us.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return _finish_us[a] > _finish_us[b])
	var sorted: PackedInt64Array = _finish_us.duplicate()
	sorted.sort()
	print("FINISH %d runs (a tap, Turn or Higher in the first frame, every design), worst single frame, ms: median %.1f, p95 %.1f, worst %.1f" % [sorted.size(),
		sorted[sorted.size() / 2] / 1000.0, sorted[clampi(ceili(sorted.size() * 0.95) - 1, 0, sorted.size() - 1)] / 1000.0, sorted[sorted.size() - 1] / 1000.0])
	for k: int in mini(8, order.size()):
		print("FINISH worst %d: %s" % [k + 1, _finish_where[order[k]]])


func _start(park_id: String) -> Park:
	var park: Park = Park.new(_defs, 1)
	park.scenario.start(park, _defs.scenario(park_id))
	return park


func _park(park_id: String) -> void:
	var park: Park = _start(park_id)
	var cash: int = park.finance.cash
	var rows: Array[Dictionary] = UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(park, _defs)))
	var by_cost: Array[Dictionary] = rows.duplicate()
	by_cost.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = (a["design"] as TrackDesign).flat_cost
		var cb: int = (b["design"] as TrackDesign).flat_cost
		return ca < cb if ca != cb else str(a["slot"]) < str(b["slot"]))
	var best: Dictionary = {}
	for row: Dictionary in by_cost:
		var d: TrackDesign = row["design"]
		if not _all and not best.is_empty() and d.flat_cost * 10 > int(best["total"]) * 11:
			break
		var got: Dictionary = _place(park_id, d)
		var line: String = "  %s: %s flat $%d" % [park_id, d.name, d.flat_cost / 100]
		if not bool(got["fits"]):
			line += ", DOES NOT FIT: %s" % got["why"]
		else:
			line += ", placed $%d at %s turn %d dist %d, all in $%d (%d%%), %s%s. search: worst slice %d us, total %d us, %d slices" % [
				int(got["place"]) / 100, str(got["at"]), int(got["rot"]), int(got["dist"]), int(got["total"]) / 100,
				roundi(100.0 * float(got["total"]) / float(cash)), "joined" if bool(got["joined"]) else "NOT JOINED",
				(": " + str(got["why"])) if not bool(got["joined"]) else "", int(got["worst"]), int(got["time"]), int(got["slices"])]
			if bool(got["joined"]) and (best.is_empty() or int(got["total"]) < int(best["total"])):
				best = got.duplicate()
				best["name"] = d.name
		print(line)
	if best.is_empty():
		print("BEST %s: none joined" % park_id)
	else:
		print("BEST %s: %s all in $%d (%d%%) dist %d at %s turn %d" % [park_id, best["name"], int(best["total"]) / 100,
			roundi(100.0 * float(best["total"]) / float(cash)), int(best["dist"]), str(best["at"]), int(best["rot"])])


func _place(park_id: String, d: TrackDesign) -> Dictionary:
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
	var tool: DesignTool = DesignTool.new()
	tool.design = d
	tool.sliced = true
	tool.near_cost = _near
	tool.extra_checks = _extra
	host.designing = tool
	host._set_tool(tool)
	var guard: int = 0
	var time_us: int = 0
	while tool.searching and guard < 100000:
		var t0: int = Time.get_ticks_usec()
		tool.frame(0)
		time_us += Time.get_ticks_usec() - t0
		guard += 1
	got["worst"] = int(tool.search_stats.get("worst_us", 0))
	got["slices"] = int(tool.search_stats.get("slices", 0))
	got["time"] = time_us
	_count += 1
	_total_us += time_us
	if int(got["worst"]) > _worst_us:
		_worst_us = int(got["worst"])
		_worst_where = "%s in %s" % [d.name, park_id]
	got["fits"] = bool(host.info().get("can_confirm", false))
	got["why"] = str(host.info().get("text", ""))
	got["at"] = tool.station_tile()
	got["rot"] = tool.rot
	got["dist"] = maxi(absi(tool.station_tile().x - tile.x), absi(tool.station_tile().y - tile.y))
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
		var tc: int = Time.get_ticks_usec()
		var plan: Dictionary = host.plan_connect(id)
		var commands: Array[Dictionary] = plan["commands"]
		if commands.is_empty():
			got["why"] = str(plan["text"]) if not str(plan["text"]).is_empty() else "No path leads to it yet."
		elif not park.finance.can_pay(int(plan["cost"])):
			got["why"] = "joining costs $%d" % (int(plan["cost"]) / 100)
		else:
			got["why"] = host.connect_ride(id, plan)
		tc = Time.get_ticks_usec() - tc
		_connect_us += tc
		_connect_worst_us = maxi(_connect_worst_us, tc)
		_connect_n += 1
	got["total"] = cash0 - park.finance.cash
	got["joined"] = RideLink.problem(park, ride).is_empty()
	rig.free_all()
	return got
