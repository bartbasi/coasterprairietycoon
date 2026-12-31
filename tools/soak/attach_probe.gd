# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Why does a ready-made coaster not get an entrance and a queue? Takes the
## positions where a design fits (the game's own check_design), places it in
## a fresh park, and for each:
##  - lists the spots along the station where an entrance could go and asks
##    the game's own check (ride_gate) for each, counting the reasons;
##  - asks the old bot's way (a spot with a free tile and a route of free
##    tiles to a path);
##  - asks the player's one tap (RideLink.plan_ride), runs its commands and
##    asks RideLink.problem whether the ride is joined.
## Then takes the park back to where it was. Prints a table.
##
##   bash scripts/cpu.sh 115 --path . --script res://tools/soak/attach_probe.gd -- --scenario=s03_pinecone_hollow --design=wild_mouse_cheese_chase,junior_coaster_meadow_hopper [--samples=10] [--positions=60] [--near=14]

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const PlayBot: GDScript = preload("res://tools/bot/play_bot.gd")
## Only positions at most this many tiles from the nearest path (-1: all owned land).
var near: int = -1
const ELEMENTS: Dictionary = {0: "path", 1: "ride", 2: "track", 3: "stall", 4: "scenery", 5: "gate"}


func _init() -> void:
	var scenario: String = "s03_pinecone_hollow"
	var design_id: String = "wild_mouse_cheese_chase"
	var samples: int = 10
	var positions: int = 60
	near = -1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--design="):
			design_id = arg.get_slice("=", 1)
		elif arg.begins_with("--samples="):
			samples = int(arg.get_slice("=", 1))
		elif arg.begins_with("--near="):
			near = int(arg.get_slice("=", 1))
		elif arg.begins_with("--positions="):
			positions = maxi(10, int(arg.get_slice("=", 1)))
	for one: String in design_id.split(",", false):
		_probe(scenario, one, samples, positions)
	quit(0)


func _probe(scenario: String, design_id: String, samples: int, positions: int) -> void:
	var park: Park = ParkSetup.new_park(1, scenario)
	var bot: RefCounted = PlayBot.new()
	bot.park_seed = 1
	var design: TrackDesign = park.defs.designs.get(design_id)
	if design == null:
		print("no such design ", design_id)
		return
	var w: World = park.world
	var owned: Array[Vector2i] = []
	for y: int in w.height:
		for x: int in w.width:
			if w.is_owned(Vector2i(x, y)) and (near < 0 or _path_distance(park, Vector2i(x, y)) <= near):
				owned.append(Vector2i(x, y))
	var step: int = maxi(1, owned.size() / positions)
	var found: Array = []
	var tried: int = 0
	for i: int in range(0, owned.size(), step):
		var at: Vector2i = owned[i]
		for rot: int in 4:
			tried += 1
			var z: int = w.tile_low(at)
			var r: CommandResult = DesignArea.check_design(park, design, at.x, at.y, z, rot)
			if r.ok:
				found.append([at, rot, z])
	print("%s %s: cost $%d, %d of %d positions x turns fit (start cash $%d)" % [scenario, design_id, design.flat_cost / 100, found.size(), tried, park.finance.cash / 100])
	var take: Array = []
	var stride: int = maxi(1, found.size() / maxi(1, samples))
	for i: int in range(0, found.size(), stride):
		if take.size() < samples:
			take.append(found[i])
	var drawn_ok: int = 0
	var bot_spot: int = 0
	var game_plan: int = 0
	var joined: int = 0
	var edge_reasons: Dictionary = {}
	var plan_reasons: Dictionary = {}
	for f: Array in take:
		var at: Vector2i = f[0]
		var rot: int = f[1]
		var z: int = f[2]
		bot._begin_tx()
		var placed: CommandResult = bot._do(park, DesignArea.design_place(design.to_dict(), at.x, at.y, z, rot))
		if not placed.ok:
			bot._rollback(park)
			_count(plan_reasons, "place refused: " + placed.error)
			continue
		var rid: int = int(placed.data.get("id", 0))
		bot._tx_ride = rid
		var ride: Ride = park.rides.ride(rid)
		var skipped: Array = placed.data.get("skipped", [])
		if skipped.is_empty():
			drawn_ok += 1
		# The old way: every spot along the station.
		var body: Array[Vector2i] = ride.body_tiles()
		var in_body: Dictionary[Vector2i, bool] = {}
		for t: Vector2i in body:
			in_body[t] = true
		var any_spot: bool = false
		for t: Vector2i in body:
			for dir: int in 4:
				var e: Vector2i = t + World.DIRS[dir]
				if in_body.has(e):
					continue
				var why: String = _spot_reason(park, bot, rid, e, dir, in_body)
				if why == "ok":
					any_spot = true
				_count(edge_reasons, why)
		if skipped.is_empty() or any_spot:
			bot_spot += 1
		var dist: int = _path_distance(park, ride.track.station_tile if ride.track != null else at)
		var joined_before: int = joined
		var plan_note: String = ""
		# The player's one tap.
		var made: Dictionary = RideLink.plan_ride(park, rid)
		if bool(made["ok"]) and not (made["commands"] as Array).is_empty():
			game_plan += 1
			var all_ok: bool = true
			for c: Dictionary in made["commands"]:
				var res: CommandResult = bot._do(park, c)
				if not res.ok:
					all_ok = false
					_count(plan_reasons, "command refused: %s %s" % [str(c.get("type", "?")), res.error])
					break
			if all_ok and RideLink.problem(park, ride).is_empty():
				joined += 1
			elif all_ok:
				_count(plan_reasons, "ran, still not joined: " + RideLink.problem(park, ride))
		elif bool(made["ok"]):
			game_plan += 1
			if RideLink.problem(park, ride).is_empty():
				joined += 1
		else:
			_count(plan_reasons, "plan: " + str(made["text"]).left(70))
			plan_note = " why: " + str(made["text"]).left(60)
		print("    at %d,%d turn %d: %d tiles from the nearest path, gates fit as drawn %s, old way spot %s, joined %s%s" % [at.x, at.y, rot, dist, str(skipped.is_empty()), str(skipped.is_empty() or any_spot), str(joined > joined_before), plan_note])
		bot._rollback(park)
	print("  sampled %d fitting positions: gates fit as drawn %d, old way finds an entrance spot %d, one tap plans a join %d, joined after running it %d" % [take.size(), drawn_ok, bot_spot, game_plan, joined])
	print("  spots along the station, reasons: ", _top(edge_reasons))
	print("  one tap, why not: ", _top(plan_reasons))


## Tiles (straight line, rounded) from a tile to the nearest path piece of the park.
func _path_distance(park: Park, from: Vector2i) -> int:
	var best: float = 100000.0
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n != null:
			best = minf(best, Vector2(from).distance_to(Vector2(n.tile)))
	return int(best)


## Why the old way would not use this spot for an entrance: "ok" if it would.
func _spot_reason(park: Park, bot: RefCounted, rid: int, e: Vector2i, dir: int, in_body: Dictionary[Vector2i, bool]) -> String:
	var w: World = park.world
	if not w.in_map(e):
		return "off the map"
	if not w.is_owned(e):
		return "not owned"
	if w.is_water(e):
		return "water"
	if not w.paths.ids_at(e).is_empty():
		return "a path is there"
	if WorldArea.ground_tile(w, e).is_empty():
		return "ground not usable (slope)"
	var z: int = w.tile_low(e)
	var b: Dictionary = w.element_blocker(e, z, z + 5)
	if not b.is_empty() and int(b.get("kind", -1)) != World.EL_SCENERY:
		return "blocked by " + str(ELEMENTS.get(int(b.get("kind", -1)), "?"))
	var check: CommandResult = park.check(RideArea.ride_gate(rid, "entrance", e.x, e.y, dir, 0))
	if not check.ok:
		return "game check: " + check.error
	var blocked: Dictionary = {}
	for t: Vector2i in in_body:
		blocked[t] = true
	blocked[e] = true
	if bot._route_from(park, e + World.DIRS[dir], blocked) == null:
		return "no free route to a path"
	return "ok"


func _count(into: Dictionary, key: String) -> void:
	into[key] = int(into.get(key, 0)) + 1


func _top(counts: Dictionary) -> String:
	var keys: Array = counts.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(counts[a]) > int(counts[b]) or (int(counts[a]) == int(counts[b]) and a < b))
	var out: PackedStringArray = PackedStringArray()
	for k: String in keys.slice(0, 4):
		out.append("%s %d" % [k, int(counts[k])])
	return "; ".join(out) if not out.is_empty() else "none"
