# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Measures the look for the nearest spot after a refused tap on the biggest
## maps (128 by 128): the frames it takes and the work in each, in ms. Prints one
## line a tap. Run:
##     bash scripts/cpu.sh 300 --path . --script res://tests/tools/measure_near.gd

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const PARKS: Array[String] = ["s16_cinderpeak_caldera", "s17_halfmoon_lagoon", "s18_glassridge_heights"]
const DESIGNS: Array[String] = ["looping_coaster_paper_clip", "junior_coaster_meadow_hopper"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = Fx.library()
	for park_id: String in PARKS:
		for design_id: String in DESIGNS:
			if not lib.designs.has(design_id):
				continue
			var park: Park = Park.new(lib, 1)
			park.scenario.start(park, lib.scenarios.get(park_id))
			var rig: Variant = Rig.new(park)
			var host: ToolHost = rig.host
			var gate: Vector2 = (Vector2(park.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
			host.set_free_view(Rect2(gate - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
			host.start_design(lib.designs.get(design_id))
			var tool: DesignTool = host.designing
			if tool == null:
				continue
			tool.finish_search()
			tool.finish_look()
			var offsets: Array[Vector2i] = [Vector2i(3, 0), Vector2i(0, 4), Vector2i(-4, 0), Vector2i(0, -5), Vector2i(6, 3), Vector2i(-6, -3)]
			var here: Vector2i = tool._tile
			for d: Vector2i in offsets:
				var tile: Vector2i = here + d
				tool.tap(rig.at(tile))
				if not tool.searching:
					continue
				var frames: int = 0
				var total_us: int = 0
				var worst_us: int = 0
				while tool.searching and frames < 2000:
					var t0: int = Time.get_ticks_usec()
					tool.frame(0)
					var took: int = Time.get_ticks_usec() - t0
					total_us += took
					worst_us = maxi(worst_us, took)
					frames += 1
				print("measure near: %s %s tap %s: %d frames, work %.1f ms in all, longest frame %.1f ms, moved %s, checks %s" % [park_id, design_id, str(tile), frames, total_us / 1000.0, worst_us / 1000.0, str(bool(tool.info()["can_confirm"])), str(tool.search_stats.get("checks", 0))])
			rig.free_all()
	quit(0)
