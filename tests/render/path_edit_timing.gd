# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The frame a path edit costs in a saved park: placing and removing a lamp,
## a bench, a path tile and a queue tile, an item breaking and being
## repaired, and drags (eight tiles in one stroke, eight lamps in one
## frame), in the busiest path render chunk and in a quieter one. Each line
## gives the slowest of the frames the edit touches (the command and the
## view's update, then two more frames) and the path view's own steps
## (OpenProfile "paths edit: ..."), and 50 bins filling and emptied at once.
## Needs a window for real mesh costs:
##     bash scripts/gpu.sh 300 --path . --resolution 960x600 -s res://tests/render/path_edit_timing.gd -- park=<save.json> [rounds=3] [only=bins]

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const OpenProfile = preload("res://src/render/open_profile.gd")
const TerrainView = preload("res://src/render/terrain_view.gd")
const PathView = preload("res://src/render/path_view.gd")

var park: Park
var view: ParkView
var rounds: int = 3
## Only the bins (only=bins).
var only_bins: bool = false
## Op name -> the slowest frame of each round, and the steps of that frame.
var worst: Dictionary[String, float] = {}
var steps: Dictionary[String, Dictionary] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var file: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("park="):
			file = a.substr(5)
		if a.begins_with("rounds="):
			rounds = int(a.substr(7))
		if a == "only=bins":
			only_bins = true
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	park = SaveStore.park_from_dict(data as Dictionary, ParkSetup.library()) if data is Dictionary else null
	if park == null:
		print("EDIT could not load ", file)
		quit(1)
		return
	park.finance.cash = 2_000_000_000
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().set_zoom(34.0)
	await _frames(90)
	# The overlays make their nodes in idle frames after the park opens (one
	# frame of about 15 ms): let that pass, it is not an edit.
	for f: int in 900:
		if view.overlays._idle_frames == 0 and not view.overlays._idle_making:
			break
		await _frames(1)
	# Render chunks by path pieces and items.
	var count: Dictionary[Vector2i, Vector2i] = {}
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		var rc: Vector2i = TerrainView.render_chunk_of(Vector2i(n.tile.x / World.CHUNK, n.tile.y / World.CHUNK))
		var items: int = 0
		for e: int in 4:
			if not n.items[e].is_empty():
				items += 1
		count[rc] = count.get(rc, Vector2i.ZERO) + Vector2i(1, items)
	var order: Array[Vector2i] = []
	order.assign(count.keys())
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return count[a].y > count[b].y or (count[a].y == count[b].y and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	for rc: Vector2i in order:
		print("EDIT chunk %s: %d path pieces, %d items" % [rc, count[rc].x, count[rc].y])
	var picks: Array[Vector2i] = [order[0]]
	if order.size() > 1:
		picks.append(order[order.size() / 2])
	OpenProfile.on = true
	for rc: Vector2i in picks:
		var which: String = "busiest" if rc == order[0] else "typical"
		var lo: Vector2i = rc * TerrainView.RENDER_CHUNK
		var area: Rect2i = Rect2i(lo, Vector2i(TerrainView.RENDER_CHUNK, TerrainView.RENDER_CHUNK)).intersection(Rect2i(0, 0, park.world.width, park.world.height))
		view.camera().focus_on(Vector3((area.get_center().x) * World.TILE, 4.0, area.get_center().y * World.TILE), true)
		await _frames(30)
		for r: int in 0 if only_bins else rounds:
			await _items(which, area, "lamp")
			await _items(which, area, "bench")
			await _tiles(which, area, PathNode.KIND_PATH, 1)
			await _tiles(which, area, PathNode.KIND_QUEUE, 1)
			await _tiles(which, area, PathNode.KIND_PATH, 8)
			await _breaks(which, area)
			await _lamp_drag(which, area)
		if not only_bins:
			await _merge_back(which, area, rc)
		await _bins(which, area)
	var keys: Array[String] = []
	keys.assign(worst.keys())
	for key: String in keys:
		var st: Dictionary = steps[key]
		var parts: String = ""
		var names: Array = st.keys()
		names.sort()
		for s: String in names:
			parts += " | %s %.1f" % [s.trim_prefix("paths edit: "), float(st[s])]
		print("EDIT %-40s slowest %.1f ms%s" % [key, worst[key], parts])
	quit(0)


## Runs one edit and its next two frames; keeps the slowest frame.
func _measure(key: String, edit: Callable) -> void:
	var slowest: float = 0.0
	var slow_steps: Dictionary = {}
	for f: int in 3:
		OpenProfile.clear()
		var t0: int = Time.get_ticks_usec()
		if f == 0:
			edit.call()
		var t1: int = Time.get_ticks_usec()
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		var t2: int = Time.get_ticks_usec()
		var ms: float = (t2 - t0) / 1000.0
		if ms > slowest:
			slowest = ms
			slow_steps = {"command": (t1 - t0) / 1000.0}
			var inside: float = 0.0
			for s: String in OpenProfile.ms:
				if s.begins_with("item looks") or s.begins_with("lamps:") or s.begins_with("edit:"):
					slow_steps[s] = OpenProfile.ms[s]
				if s.begins_with("paths edit"):
					slow_steps[s] = OpenProfile.ms[s]
					inside += OpenProfile.ms[s]
			# The view's other steps over a millisecond.
			var world_step: float = float(OpenProfile.ms.get("frame: world changes and gardens", 0.0)) - inside
			slow_steps["view: other world changes"] = world_step
			var rest: float = (t2 - t1) / 1000.0 - inside - world_step
			for s: String in OpenProfile.ms:
				if s.begins_with("frame:") and s != "frame: world changes and gardens" and float(OpenProfile.ms[s]) >= 1.0:
					slow_steps["view: " + s.trim_prefix("frame: ")] = OpenProfile.ms[s]
					rest -= float(OpenProfile.ms[s])
			slow_steps["view: z rest"] = rest
		await process_frame
	if not worst.has(key) or slowest > worst[key]:
		worst[key] = slowest
		steps[key] = slow_steps


## A lamp placed, then the frames until its chunk is joined again on a
## worker: the slowest of them, the frame that swaps the joined chunk in, and
## the draw calls at rest, while patched and after (the rendering server's
## count of the last drawn frame, shadows included).
func _merge_back(which: String, area: Rect2i, rc: Vector2i) -> void:
	if not view.paths.has_method("merge_now"):
		return
	await _frames(120)
	await process_frame
	var rest: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var placed: Array = []
	for id: int in _nodes(area):
		var n: PathNode = park.world.paths.node(id)
		for e: int in 4:
			if n.items[e].is_empty() and n.links[e] == 0 and park.area_of("item_place").check(park, WorldArea.item_place(id, e, "lamp")).ok:
				placed = [id, e]
				break
		if not placed.is_empty():
			break
	if placed.is_empty():
		return
	park.execute(WorldArea.item_place(placed[0], placed[1], "lamp"))
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	await process_frame
	await process_frame
	var patched: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var slowest: float = 0.0
	var swap: float = -1.0
	var frames: int = 0
	for f: int in 400:
		var m: Variant = view.paths._merged.get(rc)
		var was: bool = m != null and m.patch != null
		var t0: int = Time.get_ticks_usec()
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		slowest = maxf(slowest, ms)
		m = view.paths._merged.get(rc)
		await process_frame
		frames += 1
		if was and (m == null or m.patch == null):
			swap = ms
			break
	await process_frame
	await process_frame
	var after: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("EDIT %s merge back: joined after %d frames, swap frame %.1f ms, slowest frame while waiting %.1f ms, draws at rest %d, patched %d, joined %d" % [which, frames, swap, slowest, rest, patched, after])
	park.execute(WorldArea.item_remove(placed[0], placed[1]))
	await _frames(2)


func _frames(n: int) -> void:
	for f: int in n:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame


## Places an item on the first free side in the area that takes it, then
## removes it.
func _items(which: String, area: Rect2i, def_id: String) -> void:
	for id: int in _nodes(area):
		var n: PathNode = park.world.paths.node(id)
		for e: int in 4:
			if not n.items[e].is_empty() or n.links[e] != 0:
				continue
			if not park.area_of("item_place").check(park, WorldArea.item_place(id, e, def_id)).ok:
				continue
			await _measure("%s place %s" % [which, def_id], func() -> void: park.execute(WorldArea.item_place(id, e, def_id)))
			await _measure("%s remove %s" % [which, def_id], func() -> void: park.execute(WorldArea.item_remove(id, e)))
			return
	print("EDIT %s: no free side for a %s" % [which, def_id])


## Places count tiles in a row (one stroke) beside a path in the area, then
## removes them.
func _tiles(which: String, area: Rect2i, kind: int, count: int) -> void:
	var w: World = park.world
	var what: String = ("queue tile" if kind == PathNode.KIND_QUEUE else "path tile") if count == 1 else "%d path tiles in one stroke" % count
	for id: int in _nodes(area):
		var n: PathNode = w.paths.node(id)
		for d: int in 4:
			var list: Array = []
			for k: int in range(1, count + 1):
				var t: Vector2i = n.tile + World.DIRS[d] * k
				if not area.has_point(t) or w.has_elements(t):
					break
				list.append(WorldArea.ground_tile(w, t))
			if list.size() < count:
				continue
			var cmd: Dictionary = WorldArea.path_place(list, kind, "paved")
			if not park.area_of("path_place").check(park, cmd).ok:
				continue
			await _measure("%s place %s" % [which, what], func() -> void: park.execute(cmd))
			var ids: Array = []
			for k: int in range(1, count + 1):
				for m: PathNode in w.paths.nodes_at(n.tile + World.DIRS[d] * k):
					ids.append(m.id)
			await _measure("%s remove %s" % [which, what], func() -> void: park.execute(WorldArea.path_remove(ids)))
			return
	print("EDIT %s: no room for %s" % [which, what])


## An item breaks and is repaired, as the sim does it.
func _breaks(which: String, area: Rect2i) -> void:
	for id: int in _nodes(area):
		var n: PathNode = park.world.paths.node(id)
		for e: int in 4:
			if n.items[e].is_empty() or n.item_broken[e] != 0:
				continue
			await _measure("%s an item breaks" % which, func() -> void: park.world.break_item(id, e))
			await _measure("%s an item is repaired" % which, func() -> void: park.world.repair_item(id, e, false))
			return


## Fifty bins in the area (placed first where there are not that many) go
## full in one frame, then are all emptied in one frame: the slowest frame
## until every one is drawn again, and how many frames that took.
func _bins(which: String, area: Rect2i) -> void:
	var keys: Array[Vector2i] = []
	for id: int in _nodes(area):
		var n: PathNode = park.world.paths.node(id)
		for e: int in 4:
			if keys.size() < 50 and n.items[e] == "litter_bin" and n.item_broken[e] == 0:
				keys.append(Vector2i(id, e))
	for id: int in _nodes(area):
		var n: PathNode = park.world.paths.node(id)
		for e: int in 4:
			if keys.size() < 50 and n.items[e].is_empty() and n.links[e] == 0 and park.area_of("item_place").check(park, WorldArea.item_place(id, e, "litter_bin")).ok:
				park.execute(WorldArea.item_place(id, e, "litter_bin"))
				keys.append(Vector2i(id, e))
				break
	await _frames(200)
	# The same frames with nothing changing, for comparison.
	var idle: float = 0.0
	for f: int in 120:
		var t0: int = Time.get_ticks_usec()
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		idle = maxf(idle, (Time.get_ticks_usec() - t0) / 1000.0)
		await process_frame
	for full: bool in [true, false]:
		var want: int = 2 if full else 0
		var slowest: float = 0.0
		var slowest_redraw: float = 0.0
		var redraw_most: float = 0.0
		var parts: String = ""
		var frames: int = 0
		var done: int = -1
		for f: int in 400:
			OpenProfile.clear()
			var t0: int = Time.get_ticks_usec()
			if f == 0:
				for k: Vector2i in keys:
					park.world.paths.node(k.x).item_fill[k.y] = PathNode.BIN_SIZE if full else 0
			view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
			var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
			slowest = maxf(slowest, ms)
			if OpenProfile.ms.has("bins: redraw"):
				slowest_redraw = maxf(slowest_redraw, ms)
				if float(OpenProfile.ms["bins: redraw"]) > redraw_most:
					redraw_most = float(OpenProfile.ms["bins: redraw"])
					parts = ""
					for k: String in OpenProfile.ms:
						if k.begins_with("bins:") or k.begins_with("patch:") or float(OpenProfile.ms[k]) >= 1.0:
							parts += " | %s %.1f" % [k, float(OpenProfile.ms[k])]
			frames += 1
			await process_frame
			if done < 0 and _bins_drawn(keys, want):
				done = frames
			# On until the patched chunks are joined again too.
			if done >= 0 and frames >= done + PathView.MERGE_QUIET + 10:
				break
		print("EDIT %s %d bins %s at once: drawn after %d frames, slowest frame %.1f ms (redrawing %.1f, of it the bins %.1f; idle %.1f)" % [which, keys.size(), "fill" if full else "emptied", done, slowest, slowest_redraw, redraw_most, idle])
		print("EDIT   its steps:", parts)
		await _frames(120)


func _bins_drawn(keys: Array[Vector2i], want: int) -> bool:
	for k: Vector2i in keys:
		var held: Array = view.paths._piece_cache.get(k.x, [])
		if held.is_empty() or int(((held[0] as Array)[11] as PackedByteArray)[k.y]) != want:
			return false
	return true


## Eight lamps placed in one frame, then removed in one frame.
func _lamp_drag(which: String, area: Rect2i) -> void:
	var placed: Array[Vector2i] = []
	for id: int in _nodes(area):
		var n: PathNode = park.world.paths.node(id)
		for e: int in 4:
			if placed.size() < 8 and n.items[e].is_empty() and n.links[e] == 0 and park.area_of("item_place").check(park, WorldArea.item_place(id, e, "lamp")).ok:
				placed.append(Vector2i(id, e))
				break
	await _measure("%s place 8 lamps in a frame" % which, func() -> void:
		for p: Vector2i in placed:
			park.execute(WorldArea.item_place(p.x, p.y, "lamp")))
	await _measure("%s remove 8 lamps in a frame" % which, func() -> void:
		for p: Vector2i in placed:
			park.execute(WorldArea.item_remove(p.x, p.y)))


## Path piece ids in the area, in a fixed order.
func _nodes(area: Rect2i) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var keys: Array = park.world.paths.nodes.keys()
	keys.sort()
	for id: int in keys:
		var n: PathNode = park.world.paths.nodes[id]
		if area.has_point(n.tile) and n.kind != PathNode.KIND_ROAD:
			out.append(id)
	return out
