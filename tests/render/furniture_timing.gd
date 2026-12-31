# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Times the path view with and without the furniture's shadow copies
## (PathView.lean_things): opening a park with a big path grid full of
## lamps, benches and bins, and placing then removing one lamp (the frame
## that redraws its chunk). Rounds alternate off and on.
##     BATCH_OFF=1 bash scripts/cpu.sh 300 --path . --script res://tests/render/furniture_timing.gd -- rounds=4

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const PathView = preload("res://src/render/path_view.gd")
const ITEMS: PackedStringArray = ["lamp", "bench", "litter_bin"]

var park: Park


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rounds: int = 4
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("rounds="):
			rounds = int(a.substr(7))
	park = Fx.park(64, 4)
	var items: int = _lay_out()
	print("TIMING %d path pieces, %d items" % [park.world.paths.nodes.size(), items])
	var sums: Dictionary[String, float] = {}
	for r: int in rounds * 2:
		var lean: bool = r % 2 == 1
		PathView.lean_things = lean
		var tag: String = "on" if lean else "off"
		var t0: int = Time.get_ticks_usec()
		var view: ParkView = ParkView.new()
		root.add_child(view)
		view.show_park(park)
		var open_ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		view.update_view(0.0, park.events.drain(), 0.016)
		await process_frame
		var place_ms: float = 0.0
		var remove_ms: float = 0.0
		for k: int in 5:
			var n: PathNode = park.world.paths.nodes_at(Vector2i(10 + k * 7, 13))[0]
			var edge: int = 0 if n.items[0].is_empty() else 2
			park.execute(WorldArea.item_remove(n.id, edge))
			view.update_view(0.0, park.events.drain(), 0.016)
			var t1: int = Time.get_ticks_usec()
			park.execute(WorldArea.item_place(n.id, edge, "lamp"))
			view.update_view(0.0, park.events.drain(), 0.016)
			place_ms += (Time.get_ticks_usec() - t1) / 1000.0
			var t2: int = Time.get_ticks_usec()
			park.execute(WorldArea.item_remove(n.id, edge))
			view.update_view(0.0, park.events.drain(), 0.016)
			remove_ms += (Time.get_ticks_usec() - t2) / 1000.0
			park.execute(WorldArea.item_place(n.id, edge, "lamp"))
			view.update_view(0.0, park.events.drain(), 0.016)
		print("TIMING copies %s: open %.1f ms, place a lamp %.2f ms, remove it %.2f ms" % [tag, open_ms, place_ms / 5.0, remove_ms / 5.0])
		if r >= 2:
			sums[tag + " open"] = sums.get(tag + " open", 0.0) + open_ms
			sums[tag + " place"] = sums.get(tag + " place", 0.0) + place_ms / 5.0
			sums[tag + " remove"] = sums.get(tag + " remove", 0.0) + remove_ms / 5.0
		view.queue_free()
		await process_frame
		await process_frame
	var keys: Array[String] = []
	keys.assign(sums.keys())
	keys.sort()
	for key: String in keys:
		print("TIMING mean after the first pair, copies %s: %.2f ms" % [key, sums[key] / float(rounds - 1)])
	quit(0)


## Rows of path one tile apart over most of the map, a thing on every open
## side. Returns how many things.
func _lay_out() -> int:
	var count: int = 0
	var k: int = 0
	for y: int in range(5, 59, 2):
		var list: Array = []
		for x: int in range(5, 59):
			list.append(WorldArea.ground_tile(park.world, Vector2i(x, y)))
		park.execute(WorldArea.path_place(list, PathNode.KIND_PATH, "paved"))
		for x: int in range(5, 59):
			var n: PathNode = park.world.paths.nodes_at(Vector2i(x, y))[0]
			for e: int in [0, 2]:
				if park.execute(WorldArea.item_place(n.id, e, ITEMS[k % ITEMS.size()])).ok:
					count += 1
				k += 1
	return count
