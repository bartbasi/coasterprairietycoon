# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Prints a saved park as text: one character a tile. # not owned, . free, P path,
## R ride, T track, S stall, G gate, t scenery. A park a bot has played is saved with
## campaign_run.gd --save=SLOT, and read here with --load=SLOT --load-dir=NAME.
##
##   bash scripts/cpu.sh 115 --path . --script res://tools/soak/park_map.gd -- --load=SLOT --load-dir=NAME

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const LETTERS: Dictionary = {0: "P", 1: "R", 2: "T", 3: "S", 4: "t", 5: "G"}


func _init() -> void:
	var slot: String = ""
	var dir: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--load="):
			slot = arg.get_slice("=", 1)
		elif arg.begins_with("--load-dir="):
			dir = arg.get_slice("=", 1)
	SaveStore.use_dev_folder(dir)
	var park: Park = SaveStore.load_park(slot, ParkSetup.library())
	if park == null:
		print("could not load: " + SaveStore.last_error)
		quit(2)
		return
	var w: World = park.world
	for y: int in w.height:
		var row: String = ""
		for x: int in w.width:
			var t: Vector2i = Vector2i(x, y)
			var c: String = "." if w.is_owned(t) else "#"
			var best: int = -1
			for e: Dictionary in w.elements_at(t):
				var k: int = int(e["kind"])
				# A path or a gate shows over a ride, a ride over scenery.
				if k == 0 or k == 5 or best < 0 or (best == 4 and k != 4):
					best = k
			if best >= 0:
				c = str(LETTERS.get(best, "?"))
			row += c
		print(row)
	print("rides: %d, stalls: %d, paths: %d" % [park.rides.ids.size(), park.stalls.ids.size(), park.world.paths.ids.size()])
	quit(0)
