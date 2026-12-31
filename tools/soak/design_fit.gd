# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Tries every ready-made design (data/designs/) at positions spread over the
## land a scenario starts with, in all four turns, with the same check the
## game uses, and counts the answers by code. Places nothing. Two passes: the
## land as it is, then with every tree and other scenery on owned land taken
## away (what a patient player does).
##
##   bash scripts/cpu.sh 120 --path . --script res://tools/soak/design_fit.gd -- --scenario=s09_windmill_ridge [--positions=120] [--only=name] [--no-clear] [--load=SLOT --load-dir=NAME] [--lift=metres above the highest corner of the start tile]
##
## One line a design: positions that pass of positions tried, then the most
## common refusals. Designs of a ride the park does not have, or has not
## researched, are counted on one line.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const PlayBot: GDScript = preload("res://tools/bot/play_bot.gd")
var _lift: int = 0
const ELEMENTS: Dictionary = {0: "path", 1: "ride", 2: "track", 3: "stall", 4: "scenery", 5: "gate"}


func _init() -> void:
	var scenario: String = "s09_windmill_ridge"
	var positions: int = 120
	var only: String = ""
	var clear: bool = true
	var lift: int = 0
	var load_slot: String = ""
	var load_dir: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--positions="):
			positions = maxi(10, int(arg.get_slice("=", 1)))
		elif arg.begins_with("--lift="):
			lift = int(arg.get_slice("=", 1))
		elif arg.begins_with("--load="):
			load_slot = arg.get_slice("=", 1)
		elif arg.begins_with("--load-dir="):
			load_dir = arg.get_slice("=", 1)
		elif arg == "--no-clear":
			clear = false
		elif arg.begins_with("--only="):
			only = arg.get_slice("=", 1)
	var park: Park = ParkSetup.new_park(1, scenario)
	if load_slot != "":
		# A park a bot has played (campaign_run.gd --save=SLOT): the land as it stands.
		SaveStore.use_dev_folder(load_dir)
		park = SaveStore.load_park(load_slot, ParkSetup.library())
		if park == null:
			print("could not load: " + SaveStore.last_error)
			quit(2)
			return
	var w: World = park.world
	var all_owned: Array[Vector2i] = []
	for y: int in w.height:
		for x: int in w.width:
			if w.is_owned(Vector2i(x, y)):
				all_owned.append(Vector2i(x, y))
	var box: Rect2i = Rect2i(all_owned[0], Vector2i.ONE)
	for t: Vector2i in all_owned:
		box = box.expand(t)
	box.size += Vector2i.ONE
	print("%s: owned land fills a box %dx%d at %d,%d; largest all-owned square %d tiles on a side" % [scenario, box.size.x, box.size.y, box.position.x, box.position.y, _biggest_square(w)])
	var step: int = maxi(1, all_owned.size() / positions)
	var spots: Array[Vector2i] = []
	for i: int in range(0, all_owned.size(), step):
		spots.append(all_owned[i])
	var ids: Array[String] = []
	var unavailable: Dictionary = {}
	for id: String in park.defs.design_ids():
		if only != "" and not id.contains(only):
			continue
		var why: Dictionary = park.defs.designs.get(id).availability(park)
		if why.is_empty():
			ids.append(id)
		else:
			var code: String = str(why.get("error", "?"))
			unavailable[code] = int(unavailable.get(code, 0)) + 1
	print("%s: %d owned tiles, %d positions x 4 turns, %d designs available (not available: %s), start cash $%d, loan $%d of $%d" % [
		scenario, all_owned.size(), spots.size(), ids.size(), unavailable, park.finance.cash / 100, park.finance.loan / 100, park.finance.max_loan / 100])
	_lift = lift
	var as_is: int = _pass(park, ids, spots, "as is")
	if not clear:
		print("%s: designs that fit somewhere: %d of %d as is (scenery not cleared on this big map)" % [scenario, as_is, ids.size()])
		quit(0)
		return
	var bot: RefCounted = PlayBot.new()
	bot._clear_tiles(park, all_owned, 14)
	var cleared: int = _pass(park, ids, spots, "scenery cleared")
	var cost: int = 0
	var count: int = 0
	var bought: Array[Vector2i] = []
	for y: int in w.height:
		for x: int in w.width:
			var t: Vector2i = Vector2i(x, y)
			if w.is_for_sale(t):
				cost += w.sale_price(t)
				count += 1
				w.owned[y * w.width + x] = 1
				bought.append(t)
	print("  land for sale: %d tiles, $%d in all" % [count, cost / 100])
	var spots2: Array[Vector2i] = []
	for i: int in range(0, bought.size(), maxi(1, bought.size() / positions)):
		spots2.append(bought[i])
	spots2.append_array(spots)
	bot._clear_tiles(park, bought, 14)
	var with_land: int = _pass(park, ids, spots2, "land bought and cleared")
	print("%s: designs that fit somewhere: %d of %d as is, %d with scenery cleared, %d if all land for sale were bought and cleared (cost $%d)" % [scenario, as_is, ids.size(), cleared, with_land, cost / 100])
	quit(0)


## Side of the largest square of owned tiles (dynamic programming).
func _biggest_square(w: World) -> int:
	var best: int = 0
	var prev: PackedInt32Array = PackedInt32Array()
	prev.resize(w.width + 1)
	for y: int in w.height:
		var row: PackedInt32Array = PackedInt32Array()
		row.resize(w.width + 1)
		for x: int in w.width:
			if w.is_owned(Vector2i(x, y)):
				row[x + 1] = mini(mini(prev[x + 1], row[x]), prev[x]) + 1
				best = maxi(best, row[x + 1])
		prev = row
	return best


func _pass(park: Park, ids: Array[String], spots: Array[Vector2i], label: String) -> int:
	var fitting: int = 0
	var all_codes: Dictionary = {}
	for id: String in ids:
		var design: TrackDesign = park.defs.designs.get(id)
		var codes: Dictionary = {}
		var ok: int = 0
		var tried: int = 0
		var far: int = 0
		for at: Vector2i in spots:
			var z: int = park.world.tile_top(at) + _lift
			for rot: int in 4:
				tried += 1
				var r: CommandResult = DesignArea.check_design(park, design, at.x, at.y, z, rot)
				# A player may also start on the low side of a slope, which often fits.
				if not r.ok and park.world.tile_low(at) + _lift != z:
					var low: CommandResult = DesignArea.check_design(park, design, at.x, at.y, park.world.tile_low(at) + _lift, rot)
					if low.ok:
						r = low
				if r.ok:
					ok += 1
				else:
					far = maxi(far, int(r.data.get("index", 0)))
					var key: String = r.error
					if r.data.has("blocker"):
						key += ":" + str(ELEMENTS.get(int(r.data["blocker"].get("kind", -1)), "?"))
					codes[key] = int(codes.get(key, 0)) + 1
					all_codes[key] = int(all_codes.get(key, 0)) + 1
		if ok > 0:
			fitting += 1
		var foot: Rect2i = design.footprint(Vector2i.ZERO, 0)
		print("  [%s] %-38s cost $%d, E %.2f, %d m, %dx%d tiles, fits %3d of %4d, furthest piece reached %d | %s" % [label, id, design.flat_cost / 100, design.excitement / 100.0, int(design.stats.get("length", 0)) / 100, foot.size.x, foot.size.y, ok, tried, far, _top(codes, tried)])
	print("  [%s] all refusals: %s" % [label, _top(all_codes, maxi(1, ids.size() * spots.size() * 4))])
	return fitting


func _top(codes: Dictionary, tried: int) -> String:
	var keys: Array = codes.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(codes[a]) > int(codes[b]))
	var out: PackedStringArray = PackedStringArray()
	for k: String in keys.slice(0, 4):
		out.append("%s %d%%" % [k, 100 * int(codes[k]) / maxi(1, tried)])
	return ", ".join(out)
