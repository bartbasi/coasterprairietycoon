# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Why does a land purchase of 14 by 14 tiles beside the park fail? Counts the
## tiles for sale, those that touch owned land, and asks the game's own check
## for blocks. Places nothing.
##
##   bash scripts/cpu.sh 115 --path . --script res://tools/soak/land_probe.gd -- --scenario=s03_pinecone_hollow

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const GoalBot: GDScript = preload("res://tools/bot/goal_bot.gd")


func _init() -> void:
	var scenario: String = "s03_pinecone_hollow"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
	var park: Park = ParkSetup.new_park(1, scenario)
	var w: World = park.world
	var sale: int = 0
	var touching: int = 0
	var reasons: Dictionary[String, int] = {}
	var shown: int = 0
	for y: int in w.height:
		for x: int in w.width:
			var t: Vector2i = Vector2i(x, y)
			if not w.is_for_sale(t) or w.is_owned(t):
				continue
			sale += 1
			var touches: bool = false
			for dir: int in 4:
				var m: Vector2i = t + World.DIRS[dir]
				touches = touches or (w.in_map(m) and w.is_owned(m))
			if not touches:
				continue
			touching += 1
			var list: Array[Vector2i] = []
			var cost: int = 0
			for dy: int in 14:
				for dx: int in 14:
					var u: Vector2i = t + Vector2i(dx, dy)
					if w.in_map(u) and w.is_for_sale(u) and not w.is_owned(u):
						list.append(u)
						cost += w.sale_price(u)
			if list.size() < 60:
				reasons["under 60 tiles"] = reasons.get("under 60 tiles", 0) + 1
				continue
			var r: CommandResult = park.check(LandArea.buy(list))
			var key: String = "ok" if r.ok else str(r.code)
			reasons[key] = reasons.get(key, 0) + 1
			if shown < 3:
				shown += 1
				print("  block at %s: %d tiles, $%d, check %s" % [t, list.size(), cost / 100, key])
	print("%s: %d tiles for sale, %d touch owned land, blocks: %s, cash $%d" % [scenario, sale, touching, str(reasons), park.finance.cash / 100])
	# The bot itself, on the days it looks for land (the 15th of each 30).
	var bot: RefCounted = GoalBot.new()
	bot.park_seed = 1
	var bought: int = 0
	for d: int in range(15, 300, 30):
		if bot._try_land(park, d):
			bought += 1
	print("the bot bought %d blocks on 10 tries, cash $%d, owned tiles now %d" % [bought, park.finance.cash / 100, _owned(w)])
	quit(0)


func _owned(w: World) -> int:
	var n: int = 0
	for y: int in w.height:
		for x: int in w.width:
			if w.is_owned(Vector2i(x, y)):
				n += 1
	return n
