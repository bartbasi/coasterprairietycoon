# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A measuring run, not a test: what the card of a ready made coaster says about
## joining a path (nothing, "no way found", or a note about its gates), against
## what Connect for me then does. Two sets:
##   --pairs: every park and every design it builds, from the opening view, by
##            the sliced start search (295 pairs).
##   --spots: tapped spots on a grid round the opening view in the open parks.
## Four rows each: says fine and joins, says fine and fails, warns and joins,
## warns and fails. `-- --parks=a,b` picks parks, `--count=N` spots a park.
##     BATCH_OFF=1 bash scripts/cpu.sh 900 --headless --path . --script res://tests/tools/warn_table.gd -- --pairs

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const PARKS: PackedStringArray = ["clover_meadow_slice", "s02_brookside_commons", "s03_pinecone_hollow",
	"s04_harbor_lights_pier", "s05_old_gristmill_fair", "s06_saltmarsh_flats", "s07_copperbluff_quarry",
	"s08_twin_ponds_estate", "s09_windmill_ridge", "s10_lantern_bay_boardwalk", "s11_redrock_canyon",
	"s12_frostline_lodge", "s13_marigold_isles", "s14_sunken_garden_works", "s15_thistledown_downs",
	"s16_cinderpeak_caldera", "s17_halfmoon_lagoon", "s18_glassridge_heights", "s19_driftwood_delta",
	"s20_starlight_exposition", "s00_first_gates", "sandbox_meadow"]
const OPEN: PackedStringArray = ["sandbox_meadow", "clover_meadow_slice", "s03_pinecone_hollow"]

var _defs: DefLibrary
## [card class][joined] counts. Classes: fine, noway, gate.
var _table: Dictionary = {"fine": [0, 0], "noway": [0, 0], "gate": [0, 0]}
var _lines: PackedStringArray = PackedStringArray()
## The price: what Connect for me really took over the card's "about" number, the
## most it ever was, and by how much the card was over, with the count compared.
var _low_max: int = 0
var _high_max: int = 0
var _priced: int = 0
var _extra: int = 0


func _initialize() -> void:
	var parks: PackedStringArray = PARKS
	var spots: int = 80
	var pairs: bool = false
	var spot_mode: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--parks="):
			parks = arg.trim_prefix("--parks=").split(",", false)
		elif arg.begins_with("--count="):
			spots = int(arg.trim_prefix("--count="))
		elif arg == "--pairs":
			pairs = true
		elif arg == "--spots":
			spot_mode = true
	_defs = DefLoader.new().load_all()
	if pairs:
		for park_id: String in parks:
			_pairs(park_id)
		_report("PAIRS")
	if spot_mode:
		_table = {"fine": [0, 0], "noway": [0, 0], "gate": [0, 0]}
		for park_id: String in (OPEN if parks == PARKS else parks):
			_spots(park_id, spots)
		_report("SPOTS")
	quit(0)


func _report(title: String) -> void:
	for line: String in _lines:
		print(line)
	_lines = PackedStringArray()
	var f: Array = _table["fine"]
	var n: Array = _table["noway"]
	var g: Array = _table["gate"]
	print("%s TABLE (rows: the card; columns: Connect for me joins / does not join)" % title)
	print("%s says fine:        joins %d, fails %d" % [title, f[1], f[0] - f[1]])
	print("%s price: %d compared, Connect for me took at most %d cents over the card, the card was over by at most %d cents" % [title, _priced, _low_max, _high_max])
	print("%s warns no way:     joins %d, fails %d" % [title, n[1], n[0] - n[1]])
	print("%s warns gate note:  joins %d, fails %d" % [title, g[1], g[0] - g[1]])


func _start(park_id: String) -> Park:
	var park: Park = Park.new(_defs, 1)
	park.scenario.start(park, _defs.scenario(park_id))
	return park


func _rows(park_id: String) -> Array[Dictionary]:
	var park: Park = _start(park_id)
	return UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(park, _defs)))


func _class_of(tool: DesignTool) -> String:
	if not tool.join_unsure:
		return "fine"
	return "noway" if tool._look_note == DesignTool.NOTE_NO_WAY else "gate"


## Places the ghost as it stands, joins it as the game does, true when it joined.
func _join(park: Park, host: ToolHost, tool: DesignTool) -> bool:
	var made: CommandResult = park.execute(tool.command())
	host.close_tool()
	if not made.ok:
		return false
	var id: int = int(made.data.get("id", 0))
	var ride: Ride = park.rides.ride(id)
	if RideLink.problem(park, ride).is_empty():
		_extra = 0
		return true
	var plan: Dictionary = host.plan_connect(id)
	var commands: Array[Dictionary] = plan["commands"]
	var cash: int = park.finance.cash
	if not commands.is_empty() and park.finance.can_pay(int(plan["cost"])):
		host.connect_ride(id, plan)
	_extra = cash - park.finance.cash
	return RideLink.problem(park, ride).is_empty()


func _price(tool: DesignTool, joined: bool) -> void:
	if not joined or tool.join_unsure or tool.join_cost < 0:
		return
	_priced += 1
	_low_max = maxi(_low_max, _extra - tool.join_cost)
	_high_max = maxi(_high_max, tool.join_cost - _extra)


func _count(klass: String, joined: bool) -> void:
	var row: Array = _table[klass]
	row[0] += 1
	if joined:
		row[1] += 1


func _pairs(park_id: String) -> void:
	for row: Dictionary in _rows(park_id):
		var d: TrackDesign = row["design"]
		var park: Park = _start(park_id)
		var rig: Variant = Rig.new(park)
		var host: ToolHost = rig.host
		var w: World = park.world
		var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * UiParkScreen.START_INLAND_TILES
		tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
		host.set_free_view(Rect2(rig.at(tile) - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
		var tool: DesignTool = DesignTool.new()
		tool.design = d
		tool.sliced = true
		host.designing = tool
		host._set_tool(tool)
		tool.finish_search()
		tool.finish_look()
		if not bool(host.info().get("can_confirm", false)):
			_lines.append("  %s / %s: does not fit" % [park_id, d.name])
			rig.free_all()
			continue
		var klass: String = _class_of(tool)
		var joined: bool = _join(park, host, tool)
		_price(tool, joined)
		_count(klass, joined)
		if (klass == "fine") != joined or klass == "gate":
			_lines.append("  %s / %s: card %s, %s. %s" % [park_id, d.name, klass, "joined" if joined else "NOT joined", str(host.info().get("text", "")) if false else tool._look_note])
		rig.free_all()


func _spots(park_id: String, count: int) -> void:
	var rows: Array[Dictionary] = _rows(park_id)
	if rows.is_empty():
		return
	var done: int = 0
	var i: int = 0
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 20261229
	while done < count and i < count * 8:
		var row: Dictionary = rows[dice.randi() % rows.size()]
		var d: TrackDesign = row["design"]
		var park: Park = _start(park_id)
		var rig: Variant = Rig.new(park)
		var host: ToolHost = rig.host
		var w: World = park.world
		var home: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * UiParkScreen.START_INLAND_TILES
		var at: Vector2i = home + Vector2i(dice.randi_range(-30, 30), dice.randi_range(-30, 30))
		var turn: int = dice.randi() % 4
		i += 1
		if not w.in_map(at):
			rig.free_all()
			continue
		host.set_free_view(Rect2(rig.at(home) - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
		var tool: DesignTool = DesignTool.new()
		tool.design = d
		host.designing = tool
		host._set_tool(tool)
		tool.finish_search()
		tool.rot = turn
		tool._tile = at
		tool._recheck(false)
		if tool._result == null or not tool._result.ok:
			rig.free_all()
			continue
		tool.finish_look()
		var klass: String = _class_of(tool)
		var joined: bool = _join(park, host, tool)
		_price(tool, joined)
		_count(klass, joined)
		done += 1
		if (klass == "fine") != joined:
			_lines.append("  %s / %s at %s turn %d: card %s, %s. %s" % [park_id, d.name, str(at), turn, klass, "joined" if joined else "NOT joined", tool._look_note])
		rig.free_all()
	print("spots %s: %d measured from %d tries" % [park_id, done, i])
