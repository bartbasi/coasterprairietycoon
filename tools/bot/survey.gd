# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Starts every scenario in data/scenarios/ and prints what the bot will find:
## map size, owned land, level owned tiles, path pieces, rides and stalls
## already there, land for sale, and anything the scenario loader complained
## about. Needs no ticks.
##
##   timeout 300 godot --headless --path . --script res://tools/bot/survey.gd

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")


func _init() -> void:
	var lib: DefLibrary = ParkSetup.library()
	var ids: Array = lib.scenarios.keys()
	ids.sort()
	for id: String in ids:
		var park: Park = ParkSetup.new_park(1, id)
		var w: World = park.world
		var owned: int = 0
		var level: int = 0
		var sale: int = 0
		for y: int in w.height:
			for x: int in w.width:
				var t: Vector2i = Vector2i(x, y)
				if w.is_owned(t):
					owned += 1
					if w.tile_low(t) == w.tile_top(t) and not w.is_water(t):
						level += 1
				elif w.is_for_sale(t):
					sale += 1
		print("%s: %dx%d, owned %d (level and dry %d), for sale %d, path pieces %d, rides %d, stalls %d, staff %d, cash %d, loader errors %s" % [
			id, w.width, w.height, owned, level, sale, w.paths.ids.size(), park.rides.ids.size(), park.stalls.ids.size(),
			park.staff.ids.size(), park.finance.cash, str(park.scenario.start_errors)])
	quit(0)
