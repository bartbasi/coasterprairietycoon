# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The photo studio. One start serves many requests. Not run by hand: use
## tools/capture/studio.sh (see tools/capture/STUDIO.md). It starts this
## script windowed with `-- dir=<studio folder> limit=240 max=12 lease=<name>`.
##
## Requests are files in <dir>/req (written by studio.sh). Answers go to
## <dir>/ans/<request>/<item>.res, one file per item, and a file called done
## last. Pictures go to the folder the request names. The studio takes the
## oldest request first, goes on with new ones until limit seconds have
## passed or max items are done, and leaves at once when nothing waits.

const ModelCache = preload("res://src/render/model_cache.gd")
const RideView = preload("res://src/render/ride_view.gd")

## Pixels per dp: about what a phone shows. Zoom 48 then is 96 px per tile edge.
const PXDP: float = 2.0
const PLAY_ZOOM: float = 48.0
const NEAR_ZOOM_MAX: float = 96.0
## The ride fills 1 / FILL of the picture's width or height.
const FILL: float = 1.5
const MAP: int = 64
const COASTER_MAP: int = 128
const COASTER_AT: Vector2i = Vector2i(44, 84)
const BASE_Z: int = 10
const COASTER_BASE_Z: int = 2
## Day and night as ticks of the clock, both clear of dusk, dawn and the
## golden hour.
const DAY_TICK: int = 2000
const NIGHT_TICK: int = 8000
const MIN_SIZE: Vector2i = Vector2i(640, 480)
const MAX_SIZE: Vector2i = Vector2i(2000, 1600)
const FAR_SIZE: Vector2i = Vector2i(800, 600)
const CELL: Vector2i = Vector2i(600, 450)
const SHEET_COLS: int = 4
const DEAD_S: float = 30.0
## Static plus video memory (MB) at which the stores of built models are
## emptied, and the one at which this start ends for a new process.
const MEM_TRIM_MB: float = 800.0
const MEM_END_MB: float = 1100.0
## A contact or gallery item costs this much of the 12 item limit: it is one quick
## picture pair.
const QUICK_WEIGHT: float = 0.25
const GALLERY_PER_SHEET: int = 12
const BG: Color = Color(0.13, 0.15, 0.17)
const SNAP_DIRS: PackedStringArray = ["res://src/models", "res://src/render", "res://data/rides", "res://data/designs", "res://data/coasters"]
## Files that every ride picture depends on: a change after the start is
## noted in the answer.
const SHARED_DIRS: PackedStringArray = ["res://src/models/kit/", "res://src/models/trains/", "res://src/render/"]
const SHARED_FILES: PackedStringArray = ["pack_", "registry.gd", "dress.gd", "paint.gd", "extras.gd", "content_util.gd"]


## Collects the errors the engine and the scripts print, from any thread, so
## an error is told to the request that caused it.
class Watch:
	extends Logger
	var _mutex: Mutex = Mutex.new()
	var _errors: PackedStringArray = PackedStringArray()
	var _notes: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		var text: String = rationale if not rationale.is_empty() else code
		var where: String = "%s:%d (%s)" % [file.get_file(), line, function]
		_mutex.lock()
		if error_type == 1:
			pass
		elif error_type == 2 or error_type == 3 or file.ends_with(".gd"):
			if _errors.size() < 40:
				_errors.append("%s %s" % [where, text])
		elif _notes.size() < 40:
			_notes.append("engine message: %s %s" % [where, text])
		_mutex.unlock()

	## [errors, notes] since the last call.
	func take() -> Array[PackedStringArray]:
		_mutex.lock()
		var out: Array[PackedStringArray] = [_errors, _notes]
		_errors = PackedStringArray()
		_notes = PackedStringArray()
		_mutex.unlock()
		return out


## One ride in a park, ready to be photographed.
class Stage:
	extends RefCounted
	var park: Park
	var ride: Ride
	var view: ParkView
	var rig: CameraRig
	var model: RideView._ModelView
	## What the ride reaches over its run, at rest and moving, in world space.
	## Points all over the ride (world space), kept while the bounds are worked
	## out, and mesh points by mesh.
	var cloud: PackedVector3Array = PackedVector3Array()
	var points: Dictionary[int, PackedVector3Array] = {}
	var center: Vector3
	## The focus that puts the ride in the middle of each of the four views.
	var focus: Array[Vector3] = []
	var run_len: int = 1200
	var wild_p: float = 0.75
	var play_zoom: float = PLAY_ZOOM
	var size: Vector2i = MIN_SIZE
	var rest_tick: int = DAY_TICK
	var is_design: bool = false
	var guests: PackedInt32Array = PackedInt32Array()
	var standers: PackedInt32Array = PackedInt32Array()
	var seats: int = 0
	var price: int = 0
	var hill_at: float = 0.0
	var curve_at: float = 0.0


var root_dir: String = ""
var limit_s: float = 240.0
var max_items: int = 12
var lease: String = ""
var lib: DefLibrary
var watch: Watch = Watch.new()
var snap: Dictionary[String, int] = {}
var vp: SubViewport
var sheet_vp: SubViewport
var served: float = 0.0
var mem_high: bool = false
## Size of the 3D viewport now (see _grow_frame).
var frame: Vector2i = MIN_SIZE
## What the data loader refused, e.g. a design file with a mistake. Shown in the gallery.
var load_errors: PackedStringArray = PackedStringArray()
var first_pic_ms: int = -1
var started_ms: int = 0
var ready_s: float = 0.0
## Items passed over because a file of theirs changed after the start.
var passed: Dictionary[String, bool] = {}
var stale_seen: bool = false


func _initialize() -> void:
	started_ms = Time.get_ticks_msec()
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"dir":
				root_dir = kv[1]
			"limit":
				limit_s = float(kv[1])
			"max":
				max_items = int(kv[1])
			"lease":
				lease = kv[1]
	_run.call_deferred()


func _run() -> void:
	if root_dir.is_empty() or not DirAccess.dir_exists_absolute(root_dir.path_join("req")):
		print("STUDIO no studio folder given")
		quit(2)
		return
	# Before anything is loaded, so a file saved from now on counts as newer.
	for d: String in SNAP_DIRS:
		_walk(d)
	snap[_probe()] = FileAccess.get_modified_time(_probe())
	var loader: DefLoader = DefLoader.new()
	lib = loader.load_all()
	load_errors = loader.errors
	OS.add_logger(watch)
	vp = SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.size = MIN_SIZE
	root.add_child(vp)
	sheet_vp = SubViewport.new()
	sheet_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sheet_vp.disable_3d = true
	sheet_vp.size = Vector2i(64, 64)
	root.add_child(sheet_vp)
	_recover()
	ready_s = float(Time.get_ticks_msec() - started_ms) / 1000.0
	print("STUDIO ready after %.1f s, limit %.0f s, max %d items" % [float(Time.get_ticks_msec() - started_ms) / 1000.0, limit_s, max_items])
	while true:
		if float(Time.get_ticks_msec() - started_ms) / 1000.0 >= limit_s or served >= max_items:
			break
		if mem_high:
			print("STUDIO memory stays high, leaving for a new start")
			break
		if not _alive(lease):
			print("STUDIO the caller that started this run is gone, leaving")
			break
		var item: Dictionary = _next_item()
		if item.is_empty():
			break
		if item.has("complete"):
			await _complete(str(item["name"]), item["req"])
			continue
		await _serve(item)
		served += 1.0 if str(item["req"]["mode"]) == "sheet" else QUICK_WEIGHT
		await _rescue(item)
	print("STUDIO done, %.1f items in %.1f s, first picture after %s s" % [served, float(Time.get_ticks_msec() - started_ms) / 1000.0, "%.1f" % (float(first_pic_ms - started_ms) / 1000.0) if first_pic_ms >= 0 else "none"])
	quit(0)


## What this process holds, in MB: engine memory, video memory, objects and
## nodes without a parent. Checked after every item.
func _mem() -> String:
	var mb: float = 1048576.0
	var commit: String = ""
	if OS.get_environment("STUDIO_MEMDIAG") == "1":
		# Slow (a second): only for finding what grows. What Windows counts as private.
		var got: Array = []
		OS.execute("powershell.exe", ["-NoProfile", "-Command", "[math]::Round((Get-Process -Id %d).PrivateMemorySize64/1MB)" % OS.get_process_id()], got)
		commit = ", commit %s MB" % str(got[0]).strip_edges() if not got.is_empty() else ""
	return "static %.0f MB, video %.0f MB, textures %.0f MB, objects %d, orphan nodes %d%s" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) / mb,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / mb,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / mb,
		int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), commit]


## The game keeps every model it built, for the whole session (ModelCache and
## RideView keep static stores). A start that draws many rides would carry them
## all. Past MEM_TRIM_MB the stores are emptied (the views of this item are
## freed by now). If memory is still high, this start ends and a new one takes
## over (the caller starts it).
func _trim() -> void:
	var mb: float = 1048576.0
	var used: float = (Performance.get_monitor(Performance.MEMORY_STATIC) + Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / mb
	if used < MEM_TRIM_MB:
		return
	ModelCache.clear_shared()
	RideView.clear_merged()
	print("STUDIO memory was %.0f MB, model stores emptied" % used)
	if used > MEM_END_MB:
		mem_high = true


# Files -------------------------------------------------------------------------

func _walk(path: String) -> void:
	for f: String in DirAccess.get_files_at(path):
		if f.ends_with(".gd") or f.ends_with(".json"):
			var p: String = path.path_join(f)
			snap[p] = FileAccess.get_modified_time(p)
	for sub: String in DirAccess.get_directories_at(path):
		_walk(path.path_join(sub))


func _changed(path: String) -> bool:
	return int(snap.get(path, 0)) != FileAccess.get_modified_time(path)


func _write_text(path: String, text: String) -> void:
	var tmp: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(text)
	f.close()
	DirAccess.rename_absolute(tmp, path)


func _save_png(img: Image, path: String) -> bool:
	var tmp: String = path + ".tmp"
	if img.save_png(tmp) != OK:
		return false
	return DirAccess.rename_absolute(tmp, path) == OK


func _rm_tree(path: String) -> void:
	for f: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d: String in DirAccess.get_directories_at(path):
		_rm_tree(path.path_join(d))
	DirAccess.remove_absolute(path)


func _stats(line: String) -> void:
	var path: String = root_dir.path_join("stats.log")
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)
	f.close()


## True while a request file's heartbeat (its modified time) is fresh.
func _alive(name: String) -> bool:
	if name.is_empty():
		return true
	var p: String = root_dir.path_join("req").path_join(name + ".req")
	if not FileAccess.file_exists(p):
		return false
	return Time.get_unix_time_from_system() - float(FileAccess.get_modified_time(p)) <= DEAD_S


## A run that died while drawing an item left its mark: that item is the one
## that crashed it, so it is answered as failed and not tried again.
func _recover() -> void:
	var mark: String = root_dir.path_join("busy.txt")
	if not FileAccess.file_exists(mark):
		return
	var parts: PackedStringArray = FileAccess.get_file_as_string(mark).strip_edges().split(" ")
	DirAccess.remove_absolute(mark)
	if parts.size() < 2:
		return
	var dir: String = root_dir.path_join("ans").path_join(parts[0])
	if DirAccess.dir_exists_absolute(dir) and not FileAccess.file_exists(dir.path_join("%s.res" % parts[1])):
		_answer(parts[0], int(parts[1]), false, PackedStringArray(["The studio crashed or hung while drawing this one (an engine crash, an endless loop or a stack overflow in the model). It was not tried again. Run the model's own test or a smaller capture to find the cause."]))


# Requests ----------------------------------------------------------------------

func _valid_id(id: String) -> bool:
	var rx: RegEx = RegEx.create_from_string("^(design:|track:|lift:)?[a-z0-9_]{1,64}$")
	return rx.search(id) != null


func _read_request(name: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(root_dir.path_join("req").path_join(name + ".req"))
	var lines: PackedStringArray = text.split("\n", false)
	if lines.is_empty() or lines[0].strip_edges() != "v1":
		return {}
	var req: Dictionary = {"mode": "sheet", "out": "", "single": false, "idle": false, "items": PackedStringArray(), "notes": PackedStringArray()}
	var items: PackedStringArray = PackedStringArray()
	for line: String in lines.slice(1):
		var kv: PackedStringArray = line.strip_edges().split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"mode":
				req["mode"] = kv[1]
			"out":
				req["out"] = kv[1]
			"single":
				req["single"] = kv[1] == "1"
			"idle":
				req["idle"] = kv[1] == "1"
			"item":
				if _valid_id(kv[1]):
					items.append(kv[1])
	if str(req["mode"]) == "gallery":
		_expand_gallery(name)
		var notes: PackedStringArray = PackedStringArray()
		for line: String in FileAccess.get_file_as_string(root_dir.path_join("ans").path_join(name).path_join("items.txt")).split("\n", false):
			if line.begins_with("#"):
				notes.append(line.substr(1))
			elif _valid_id(line.strip_edges()):
				items.append(line.strip_edges())
		req["notes"] = notes
	req["items"] = items
	if items.is_empty() or str(req["out"]).is_empty() or not ["sheet", "contact", "gallery"].has(str(req["mode"])):
		return {}
	return req


## A gallery request names no rides: the studio lists them itself, once, in
## items.txt of the answer folder. Flat rides by id, coaster types by their
## first ready-made design, and a line starting with # for what has no design.
func _expand_gallery(name: String) -> void:
	var path: String = root_dir.path_join("ans").path_join(name).path_join("items.txt")
	if FileAccess.file_exists(path):
		return
	var first: Dictionary[String, String] = {}
	for did: String in lib.design_ids():
		var d: TrackDesign = lib.designs[did]
		if not first.has(d.ride):
			first[d.ride] = did
	var ids: PackedStringArray = PackedStringArray(lib.rides.keys())
	ids.sort()
	var lines: PackedStringArray = PackedStringArray()
	for id: String in ids:
		var def: RideDef = lib.rides[id]
		if def.kind == "flat":
			lines.append(id)
		elif first.has(id):
			lines.append("design:" + first[id])
			first.erase(id)
		else:
			lines.append("#%s (%s) is a coaster or track type with no ready-made design, so there is nothing to draw" % [def.name, id])
	# Designs of a ride type nobody defined: they show up as rides that do not build.
	var rest: PackedStringArray = PackedStringArray(first.keys())
	rest.sort()
	for type: String in rest:
		lines.append("design:" + first[type])
	_write_text(path, "\n".join(lines) + "\n")


## The oldest item nobody has answered, or {}.
func _next_item() -> Dictionary:
	var names: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(root_dir.path_join("req")):
		if f.ends_with(".req"):
			names.append(f.trim_suffix(".req"))
	names.sort()
	# Quick looks (a gallery) wait until nobody has a ride sheet waiting.
	for round: int in 2:
		for name: String in names:
			var ans: String = root_dir.path_join("ans").path_join(name)
			if not _alive(name):
				# Its caller is gone: throw the request away.
				DirAccess.remove_absolute(root_dir.path_join("req").path_join(name + ".req"))
				if DirAccess.dir_exists_absolute(ans):
					_rm_tree(ans)
				continue
			if not DirAccess.dir_exists_absolute(ans) or FileAccess.file_exists(ans.path_join("done")):
				continue
			var req: Dictionary = _read_request(name)
			if req.is_empty():
				_write_text(ans.path_join("done"), "bad request")
				continue
			var gallery: bool = str(req["mode"]) == "gallery"
			if gallery != (round == 1):
				continue
			var items: PackedStringArray = req["items"]
			for k: int in items.size():
				if FileAccess.file_exists(ans.path_join("%d.res" % k)) or passed.has("%s/%d" % [name, k]):
					continue
				# A gallery draws what the studio has loaded and does not wait for the next start.
				if not gallery and _stale(items[k]):
					passed["%s/%d" % [name, k]] = true
					stale_seen = true
					print("STUDIO %s changed after the start, left for the next start" % items[k])
					continue
				return {"name": name, "k": k, "id": items[k], "req": req}
			if _all_answered(name, req):
				return {"complete": true, "name": name, "req": req}
	return {}


## A file of the item's own changed since the start: this run would draw the
## old version, so the next start does it.
func _stale(id: String) -> bool:
	for p: String in _own_files(id):
		if _changed(p):
			return true
	return false


## A line ride built from one station with a short hill and closed by its far
## station, read back as a design (a chairlift takes no curves).
func _line_design(type_def: RideDef, lift: bool) -> TrackDesign:
	var p: Park = Park.new(lib, 5)
	p.world.setup(COASTER_MAP, COASTER_MAP, COASTER_BASE_Z)
	p.world.set_owned_rect(Rect2i(0, 0, COASTER_MAP, COASTER_MAP), true)
	p.finance.add(p, "L01", 1000000000)
	var res: CommandResult = p.execute(TrackArea.track_start(type_def.id, 20, 20, COASTER_BASE_Z, 1, 6))
	if not res.ok:
		return TrackDesign.from_dict({}, lib)
	var id: int = int(res.data["id"])
	var mod: String = "lift" if lift else ""
	var pieces: Array[String] = ["straight", "straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "straight", "straight", "straight"]
	for piece: String in pieces:
		p.execute(TrackArea.track_build(id, true, piece, mod if piece.begins_with("slope") else "", 0))
	var route: Dictionary = TrackBuilder.close_circuit(p, id)
	if not route.is_empty():
		p.execute(route)
	var r: Ride = p.rides.ride(id)
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < 20000 and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	return TrackDesign.from_ride(p, id)


## A file for the studio's own test of the changed-file rule.
func _probe() -> String:
	return root_dir.path_join("probe.txt")


func _own_files(id: String) -> PackedStringArray:
	if id == "selftest_stale":
		return PackedStringArray([_probe()])
	if id.begins_with("lift:"):
		return PackedStringArray(["res://data/rides/%s.json" % id.substr(5), "res://data/coasters/%s.json" % id.substr(5)])
	if id.begins_with("track:"):
		return PackedStringArray(["res://data/rides/%s.json" % id.substr(6), "res://data/coasters/%s.json" % id.substr(6)])
	if id.begins_with("design:"):
		var did: String = id.substr(7)
		var out: PackedStringArray = PackedStringArray(["res://data/designs/%s.json" % did])
		var d: TrackDesign = lib.designs.get(did)
		if d != null:
			out.append("res://data/coasters/%s.json" % d.ride)
		return out
	return PackedStringArray(["res://data/rides/%s.json" % id, "res://src/models/rides/new_%s.gd" % id])


## Files everyone's pictures depend on that changed since the start.
func _shared_changes() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for p: String in snap.keys():
		if not _changed(p):
			continue
		var shared: bool = false
		for d: String in SHARED_DIRS:
			shared = shared or p.begins_with(d)
		if p.begins_with("res://src/models/rides/") and not p.get_file().begins_with("new_"):
			for s: String in SHARED_FILES:
				shared = shared or p.get_file().begins_with(s) or p.get_file() == s
		if shared:
			out.append(p.trim_prefix("res://"))
	return out


func _answer(name: String, k: int, ok: bool, lines: PackedStringArray) -> void:
	var dir: String = root_dir.path_join("ans").path_join(name)
	if not DirAccess.dir_exists_absolute(dir):
		return
	_write_text(dir.path_join("%d.res" % k), ("OK" if ok else "ERROR") + "\n" + "\n".join(lines) + "\n")


func _all_answered(name: String, req: Dictionary) -> bool:
	var dir: String = root_dir.path_join("ans").path_join(name)
	var items: PackedStringArray = req["items"]
	for k: int in items.size():
		if not FileAccess.file_exists(dir.path_join("%d.res" % k)):
			return false
	return true


## The request is complete when every item has an answer: then the contact
## sheet is made, and the done file is written, last.
func _complete(name: String, req: Dictionary) -> void:
	var dir: String = root_dir.path_join("ans").path_join(name)
	if not _all_answered(name, req):
		return
	if str(req["mode"]) == "contact" and not FileAccess.file_exists(dir.path_join("contact.res")):
		await _contact(name, req)
	if str(req["mode"]) == "gallery" and not FileAccess.file_exists(dir.path_join("gallery.res")):
		await _gallery(name, req)
	_write_text(dir.path_join("done"), "done")


# Serving -----------------------------------------------------------------------

func _serve(item: Dictionary) -> void:
	var name: String = item["name"]
	var k: int = item["k"]
	var id: String = item["id"]
	var req: Dictionary = item["req"]
	var t0: int = Time.get_ticks_msec()
	_write_text(root_dir.path_join("busy.txt"), "%s %d" % [name, k])
	watch.take()
	var lines: PackedStringArray = PackedStringArray()
	var ok: bool = true
	var contact: bool = str(req["mode"]) != "sheet"
	var ans_dir: String = root_dir.path_join("ans").path_join(name)
	var written: PackedStringArray = PackedStringArray()
	var st: Stage = Stage.new()
	var problem: String = "" if id == "selftest_stale" else _stage(st, id)
	if contact:
		_write_text(ans_dir.path_join("%d.price" % k), str(st.price))
	if id == "selftest_stale":
		# Test of the changed-file rule: the first run changes the probe file
		# while it draws, so the item is left for the next start, which draws it.
		if FileAccess.get_file_as_string(_probe()).strip_edges() == "fresh":
			OS.delay_msec(1100)
			_write_text(_probe(), "changed")
		lines.append("selftest_stale: drawn nothing, on purpose")
	elif not problem.is_empty():
		ok = false
		lines.append(problem)
	else:
		var pics: Array = await _shots(st, id, contact)
		var fid: String = id.replace(":", "_")
		if contact:
			for p: Array in pics:
				_save_png(p[2] as Image, ans_dir.path_join("%d.%s.png" % [k, str(p[0])]))
			lines.append("contact pictures made, zoom %.0f, picture %dx%d" % [st.play_zoom, st.size.x, st.size.y])
		else:
			var out: String = str(req["out"])
			DirAccess.make_dir_recursive_absolute(out)
			var title: String = _title(st, id)
			var sheet: Image = await _sheet(title, pics)
			var path: String = out.path_join(fid + ".png")
			if _save_png(sheet, path):
				written.append(path)
				lines.append("sheet: " + path)
			else:
				ok = false
				lines.append("could not write " + path)
			if bool(req["single"]):
				lines.append("singles: %s_<tag>.png (%d pictures)" % [out.path_join(fid), pics.size()])
				for p: Array in pics:
					var sp: String = out.path_join("%s_%s.png" % [fid, str(p[0])])
					if _save_png(p[2] as Image, sp):
						written.append(sp)
			lines.append("play zoom %.0f, picture %dx%d, %d pictures" % [st.play_zoom, st.size.x, st.size.y, pics.size()])
			if bool(req["idle"]):
				var idle: String = await _idle(st, fid, out)
				if idle.contains(":/"):
					written.append(idle)
					lines.append("idle: " + idle)
				else:
					lines.append(idle)
	await _clear(st)
	# A file of the item's own changed while it was drawn: this is the old
	# version, so it is thrown away and the next start does it.
	if str(req["mode"]) != "gallery" and _stale(id):
		for w: String in written:
			DirAccess.remove_absolute(w)
		passed["%s/%d" % [name, k]] = true
		stale_seen = true
		watch.take()
		print("STUDIO %s changed while it was drawn, left for the next start" % id)
		DirAccess.remove_absolute(root_dir.path_join("busy.txt"))
		return
	# What went wrong while this item was drawn.
	var got: Array[PackedStringArray] = watch.take()
	if not got[0].is_empty():
		ok = false
		lines.append("script errors while this was drawn (the pictures may be incomplete):")
		var seen: Dictionary[String, bool] = {}
		for e: String in got[0]:
			if not seen.has(e) and seen.size() < 8:
				seen[e] = true
				lines.append("  " + e)
	for n: String in got[1].slice(0, 3):
		lines.append("note: " + n)
	var shared: PackedStringArray = _shared_changes()
	if not shared.is_empty():
		lines.append("note: these shared files changed after the studio started, the pictures may not show them: " + ", ".join(shared.slice(0, 6)))
	var secs: float = float(Time.get_ticks_msec() - t0) / 1000.0
	var mem: String = _mem()
	print("STUDIO mem after %s: %s" % [id, mem])
	_trim()
	lines.append("timing: %.1f s for this item; this start: ready after %.1f s, first picture after %.1f s" % [secs, ready_s, float(first_pic_ms - started_ms) / 1000.0 if first_pic_ms >= 0 else 0.0])
	_answer(name, k, ok, lines)
	_stats("%d %s %s %.1f %.1f %s" % [int(Time.get_unix_time_from_system()), id, "ok" if ok else "error", secs, float(first_pic_ms - started_ms) / 1000.0 if first_pic_ms >= 0 else -1.0, mem.replace(" ", "_")])
	DirAccess.remove_absolute(root_dir.path_join("busy.txt"))
	await _complete(name, req)


## A script error in the studio itself can stop _serve half way: the item is
## then answered as failed, so it is not tried again and again.
func _rescue(item: Dictionary) -> void:
	var name: String = item["name"]
	var k: int = item["k"]
	if passed.has("%s/%d" % [name, k]) or FileAccess.file_exists(root_dir.path_join("ans").path_join(name).path_join("%d.res" % k)):
		return
	var lines: PackedStringArray = PackedStringArray(["The studio itself failed on this item. Script errors:"])
	var got: Array[PackedStringArray] = watch.take()
	for e: String in got[0].slice(0, 8):
		lines.append("  " + e)
	_answer(name, k, false, lines)
	DirAccess.remove_absolute(root_dir.path_join("busy.txt"))
	await _complete(name, item["req"])


func _title(st: Stage, id: String) -> String:
	var d: RideDef = st.ride.def if st.ride != null else null
	if d == null:
		return id
	if st.is_design:
		return "%s  (%s, %s)" % [id, d.name, d.id]
	return "%s  (%s)  %dx%d tiles, %d m, %d seats" % [id, d.name, d.footprint.x, d.footprint.y, d.clearance, d.seats]


func _clear(st: Stage) -> void:
	if st.view != null:
		st.view.queue_free()
		st.view = null
	st.park = null
	await process_frame


# Staging -----------------------------------------------------------------------

## Builds the park, the ride and the view. Returns "" or what went wrong.
func _stage(st: Stage, id: String) -> String:
	if id == "selftest_crash":
		# The process dies at once, like an engine crash: nothing is cleaned up.
		OS.kill(OS.get_process_id())
		return "selftest_crash: still alive"
	if id == "selftest_error":
		# A model that fails with a script error, for tests of the studio.
		_selftest_boom()
		return "selftest_error: the studio failed on purpose, see the script error"
	# facade_<theme>, facade_<theme>_tight or facade_<theme>_gate: a small oval
	# railway whose station has the themed front (FEATURES F27).
	var facade: PackedStringArray = PackedStringArray()
	if id.begins_with("facade_"):
		facade = id.substr(7).split("_")
		id = "track:mini_railway"
	var lift_only: bool = id.begins_with("lift:")
	if lift_only:
		id = "track:" + id.substr(5)
	var design: TrackDesign = null
	var def: RideDef
	if id.begins_with("track:"):
		# A small oval for a track type that has no ready-made design: the
		# station, straights and four curves, enough for station pictures.
		var type_def: RideDef = lib.rides.get(id.substr(6))
		if type_def == null or type_def.kind != "tracked":
			return "no track type '%s' (data/rides/ or data/coasters/)" % id.substr(6)
		design = TrackDesign.from_dict({"format": 1, "name": "Studio oval", "ride": type_def.id, "station_length": 6, "front": ["straight", "straight", "curve_small_r", "curve_small_r", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "curve_small_r", "curve_small_r"], "back": []}, lib)
		if lift_only:
			design = _line_design(type_def, true)
		elif design.problem != "":
			# A line ride (a chairlift) takes no curves: a line built in a scratch park.
			design = _line_design(type_def, false)
		if design.problem != "":
			# A big coaster with a lift hill and a closing route.
			design = _line_design(type_def, true)
		if design.problem != "":
			return "the studio oval does not fit this type: %s" % design.problem
		def = type_def
		st.is_design = true
	elif id.begins_with("design:"):
		design = lib.designs.get(id.substr(7))
		if design == null:
			return "no track design '%s' (data/designs/). The studio read the designs when it started; if you just added it, ask again." % id.substr(7)
		def = design.ride_def
		if def == null:
			return "the design names a ride type that does not exist"
		st.is_design = true
	else:
		def = lib.rides.get(id)
		if def == null:
			return "no ride '%s' (data/rides/<id>.json). The studio read the data when it started; if you just added it, ask again." % id
		if def.kind != "flat":
			return "'%s' is a coaster type, not a flat ride. Ask for design:<design id> instead." % id
	var park: Park = Park.new(lib, 5)
	var map: int = COASTER_MAP if st.is_design else MAP
	var base: int = COASTER_BASE_Z if st.is_design else BASE_Z
	park.world.setup(map, map, base)
	park.world.set_owned_rect(Rect2i(0, 0, map, map), true)
	park.finance.add(park, "L01", 1000000000)
	st.park = park
	var spot: Vector2i = COASTER_AT
	st.price = def.build_cost
	var cash_before: int = park.finance.cash
	if st.is_design:
		var placed: CommandResult = park.execute(DesignArea.design_place(design.to_dict(), spot.x, spot.y, base, 0))
		if not placed.ok:
			return "the game refuses to place this design at the studio's spot: %s %s" % [placed.error, str(placed.data)]
		st.ride = park.rides.ride(int(placed.data["id"]))
		st.price = cash_before - park.finance.cash
	else:
		spot = Vector2i((map - def.footprint.x) / 2, (map - def.footprint.y) / 2)
		if def.boats_max > 0:
			_dig_lake(park, spot)
		var res: CommandResult = park.execute(RideArea.ride_place(id, spot.x, spot.y, 0))
		if not res.ok:
			return "the game refuses to place this ride on flat open ground: %s %s" % [res.error, str(res.data)]
		st.ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
		st.ride.state = Ride.State.OPEN
	if st.ride == null:
		return "the ride was not found after placing it"
	if not facade.is_empty():
		st.ride.extras |= RideStore.extra_bit("station_front")
		st.ride.front_theme = facade[0]
		var trk: TrackRide = st.ride.track
		var mid: Vector2i = RideStore.station_front_tile(st.ride)
		var side: int = (trk.station_dir + 1) % 4
		var beside: Vector2i = mid + World.DIRS[side]
		if facade.size() > 1 and facade[1] == "gate":
			st.ride.entrance = beside
			st.ride.entrance_dir = side
		elif facade.size() > 1 and facade[1] == "tight":
			st.ride.entrance = beside + World.DIRS[side] * 3
			st.ride.entrance_dir = side
			park.execute(WorldArea.path_place([[beside.x, beside.y, park.world.tile_low(beside), -1]], PathNode.KIND_PATH, "paved"))
		else:
			st.ride.entrance = beside + World.DIRS[side] * 3
			st.ride.entrance_dir = side
	st.run_len = maxi(40, def.duration_default * SimClock.TICKS_PER_SECOND)
	# A short path with a few guests beside the ride, for scale.
	var below: int = spot.y + (def.footprint.y if not st.is_design else 3) + 1
	var path: Array = []
	var nodes: PackedInt32Array = PackedInt32Array()
	var left: int = spot.x - 1 if not st.is_design else spot.x - 8
	for tx: int in range(left, left + 7):
		path.append([tx, below, park.world.tile_low(Vector2i(tx, below)), -1])
	park.execute(WorldArea.path_place(path, PathNode.KIND_PATH, "paved"))
	for tx: int in range(left, left + 7):
		for n: PathNode in park.world.paths.nodes_at(Vector2i(tx, below)):
			nodes.append(n.id)
			break
	st.view = ParkView.new()
	vp.add_child(st.view)
	st.view.show_park(park)
	var views: RideView = st.view.rides
	st.rig = st.view.camera()
	st.rig.reduce_motion = true
	st.rig.px_per_dp = PXDP
	# No birds, butterflies or balloon: the life view draws nothing without a park.
	if st.view.life != null:
		st.view.life.park = null
	# The ride view makes its model on the first update.
	_update(st, 3.5)
	var missing: bool = not st.is_design and views.models.is_missing(def.model)
	if missing:
		return "the model '%s' is not built: the game shows a placeholder box (no builder knows the id, or its script has an error, see below)." % def.model
	if not st.is_design:
		st.model = views._rides.get(st.ride.id)
		if st.model == null:
			return "the ride has no view"
		st.seats = views.seat_transforms(st.ride.id).size()
	else:
		st.seats = st.ride.track.seats_per_train() if st.ride.track != null else 0
	# Riders in the seats, a few guests standing on the path.
	var want: int = st.seats + 6
	var made: int = park.guests.place_at_start(park, want, 0, 77)
	var ids: PackedInt32Array = park.guests.ids
	if made > 0 and ids.size() >= made:
		var first: int = ids.size() - made
		for i: int in made:
			var gid: int = ids[first + i]
			var g: Guest = park.guests.by_id[gid]
			if i < st.seats:
				g.state = Guest.State.RIDING
				st.guests.append(gid)
			else:
				st.standers.append(gid)
				if not nodes.is_empty():
					g.node = nodes[(i - st.seats) % nodes.size()]
					g.from_node = g.node
					g.seg_a = park.world.paths.node(g.node).center()
					g.seg_b = g.seg_a
	if st.seats > 0:
		st.ride.riders.resize(st.seats)
		for i: int in st.seats:
			st.ride.riders[i] = st.guests[i] if i < st.guests.size() else 0
	if st.is_design:
		_bounds_design(st)
	else:
		_bounds_flat(st)
	return ""


func _selftest_boom() -> void:
	var a: Array = []
	var x: Variant = a[7]
	print(x)


## A boat hire ride needs a lake in front of its dock: ten tiles wide, eight
## deep, two meters below the ground, with the water at ground level.
func _dig_lake(park: Park, spot: Vector2i) -> void:
	var w: World = park.world
	var lake: Rect2i = Rect2i(spot.x - 4, spot.y - 8, 10, 8)
	var level: int = w.corner(lake.position.x, lake.position.y)
	for y: int in range(lake.position.y + 1, lake.end.y):
		for x: int in range(lake.position.x + 1, lake.end.x):
			w.set_corner(x, y, level - 2)
	for y: int in range(lake.position.y, lake.end.y):
		for x: int in range(lake.position.x, lake.end.x):
			w.set_water(Vector2i(x, y), level)


## The first update fits the camera planes to the ride (every 3 s of delta).
func _update(st: Stage, delta: float = 1.0 / 60.0) -> void:
	# The events are thrown away: no money text, no pop ups.
	st.park.events.drain()
	var none: Array[Dictionary] = []
	st.view.update_view(0.0, none, delta)
	# A track changed after its first frame is built on a worker over the
	# next frames; a picture needs it whole now.
	st.view.tracks.finish_now()


func _set_rest(st: Stage, tick: int) -> void:
	st.ride.phase = Ride.Phase.IDLE
	st.park.clock.tick = tick


## The ride is at p (0 to 1) of its run while the clock shows tick base, a day
## and night cycle later. The start of the run moves, not the clock, so a long
## show pictured at night is not in the morning.
func _set_run(st: Stage, base: int, p: float) -> void:
	st.ride.phase = Ride.Phase.RUNNING
	st.park.clock.tick = base + DayNight.CYCLE_TICKS
	st.ride.phase_start = st.park.clock.tick - int(p * float(st.run_len))
	st.ride.phase_end = st.ride.phase_start + st.run_len


func _ppm(zoom: float) -> float:
	var s: float = sin(deg_to_rad(CameraRig.PITCH_DEG))
	return zoom * PXDP / (World.TILE * sqrt(0.5 + 0.5 * s * s))


func _cam_basis(quarter: int) -> Basis:
	var yaw: float = deg_to_rad(CameraRig.YAW_DEG + 90.0 * float(quarter))
	var pitch: float = deg_to_rad(CameraRig.PITCH_DEG)
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	return Transform3D(Basis.IDENTITY, back * 900.0).looking_at(Vector3.ZERO, Vector3.UP).basis


## Works out the picture size and zoom from the cloud of points the ride
## covers: at the play zoom the ride fills two thirds of the picture, or the
## zoom drops until it fits the biggest picture. Each of the four views gets
## its own focus, so the ride sits in the middle of every picture.
func _fit(st: Stage) -> void:
	var lo3: Vector3 = Vector3(INF, INF, INF)
	var hi3: Vector3 = Vector3(-INF, -INF, -INF)
	for p: Vector3 in st.cloud:
		lo3 = lo3.min(p)
		hi3 = hi3.max(p)
	st.center = (lo3 + hi3) * 0.5
	var ex: float = 1.0
	var ey: float = 1.0
	st.focus.clear()
	for q: int in 4:
		var b: Basis = _cam_basis(q)
		var lo: Vector2 = Vector2(INF, INF)
		var hi: Vector2 = Vector2(-INF, -INF)
		for p: Vector3 in st.cloud:
			var c: Vector3 = p - st.center
			var s: Vector2 = Vector2(c.dot(b.x), c.dot(b.y))
			lo = lo.min(s)
			hi = hi.max(s)
		var mid: Vector2 = (lo + hi) * 0.5
		st.focus.append(st.center + b.x * mid.x + b.y * mid.y)
		ex = maxf(ex, hi.x - lo.x)
		ey = maxf(ey, hi.y - lo.y)
	var need: Vector2 = Vector2(ex, ey) * _ppm(PLAY_ZOOM) * FILL
	var shrink: float = minf(1.0, minf(float(MAX_SIZE.x) / need.x, float(MAX_SIZE.y) / need.y))
	st.play_zoom = maxf(CameraRig.ZOOM_MIN, PLAY_ZOOM * shrink)
	need *= shrink
	st.size = Vector2i(clampi(roundi(need.x), MIN_SIZE.x, MAX_SIZE.x), clampi(roundi(need.y), MIN_SIZE.y, MAX_SIZE.y))
	st.cloud = PackedVector3Array()


## A flat ride: where it reaches over a run, and the wildest moment of it.
func _bounds_flat(st: Stage) -> void:
	var v: RideView._ModelView = st.model
	var base_y: float = st.park.world.ground_at(st.ride.tile.x * World.TILE, st.ride.tile.y * World.TILE)
	var at: Vector3 = st.view.rides.boxes()[0][2].get_center() as Vector3
	st.cloud.append(Vector3(at.x, base_y, at.z))
	st.cloud.append(Vector3(at.x, base_y + float(st.ride.def.clearance), at.z))
	_look_wide(st, at)
	var best: float = 0.0
	st.wild_p = 0.75
	var wild_found: bool = false
	var samples: int = 19
	var scores: PackedFloat32Array = PackedFloat32Array()
	for i: int in samples:
		var p: float = float(i + 1) / float(samples + 1)
		_set_run(st, DAY_TICK, p)
		_update(st)
		if i == 4 or i == 9 or i == 14:
			_add_cloud(st, v)
		scores.append(_score(v))
	for i: int in samples:
		var p: float = float(i + 1) / float(samples + 1)
		if absf(p - 0.25) < 0.08 or absf(p - 0.5) < 0.08:
			continue
		if scores[i] > best:
			best = scores[i]
			st.wild_p = p
			wild_found = best > 0.05
	if not wild_found:
		st.wild_p = 0.75
	_set_run(st, DAY_TICK, st.wild_p)
	_update(st)
	_add_cloud(st, v)
	_set_rest(st, DAY_TICK)
	_update(st)
	_add_cloud(st, v)
	_fit(st)


## A wide first look, so every part is inside the frustum and gets posed.
func _look_wide(st: Stage, at: Vector3) -> void:
	_grow_frame(Vector2i(1280, 960))
	# The same stretch of land as a 2000 pixel wide look at zoom 20.
	st.rig.set_zoom(maxf(6.0, 20.0 * float(frame.x) / 2000.0))
	st.rig.focus_on(at, true)
	_update(st, 3.5)


## Adds the model's meshes at this moment (every few vertices of each) to
## the cloud, in world space.
func _add_cloud(st: Stage, v: RideView._ModelView) -> void:
	var all: Array[MeshInstance3D] = [v.base_mi]
	all.append_array(v.part_mis)
	all.append_array(v.extra_mis)
	for mi: MeshInstance3D in all:
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var key: int = mi.mesh.get_instance_id()
		if not st.points.has(key):
			var faces: PackedVector3Array = mi.mesh.get_faces()
			var step: int = maxi(1, faces.size() / 1200)
			var some: PackedVector3Array = PackedVector3Array()
			for i: int in range(0, faces.size(), step):
				some.append(faces[i])
			st.points[key] = some
		st.cloud.append_array(mi.global_transform * st.points[key])


## How far the moving parts are from rest, a rough measure of how wild a
## moment of the run looks.
func _score(v: RideView._ModelView) -> float:
	var s: float = 0.0
	for i: int in v.parts.size():
		match v.kinds[i]:
			RideView.ANIM_SWING, RideView.ANIM_MOVE, RideView.ANIM_LIFT, RideView.ANIM_DROP, RideView.ANIM_LAUNCH, RideView.ANIM_TILT, RideView.ANIM_LOOP:
				var anim: Transform3D = v.pivots[i].affine_inverse() * v.parts[i].transform
				s += anim.origin.length() + Quaternion(anim.basis.orthonormalized()).get_angle() * 4.0
	return s


# A coaster: the track's bounds, and the places to photograph.
func _bounds_design(st: Stage) -> void:
	var t: TrackRide = st.ride.track
	var total: float = t.length()
	var d: float = 0.0
	var top: float = -INF
	var turn: float = 0.0
	st.hill_at = 0.0
	st.curve_at = 0.0
	while d < total:
		var f: Transform3D = t.frame_at_distance(d)
		var ground: float = st.park.world.ground_at(f.origin.x, f.origin.z)
		for corner: int in 8:
			var off: Vector3 = Vector3(3.0 if corner & 1 else -3.0, 3.0 if corner & 2 else -2.0, 3.0 if corner & 4 else -3.0)
			st.cloud.append(f.origin + off)
		st.cloud.append(Vector3(f.origin.x, ground, f.origin.z))
		if f.origin.y > top:
			top = f.origin.y
			st.hill_at = d
		var ahead: Transform3D = t.frame_at_distance(fposmod(d + 8.0, total))
		var h0: Vector2 = Vector2(-f.basis.z.x, -f.basis.z.z).normalized()
		var h1: Vector2 = Vector2(-ahead.basis.z.x, -ahead.basis.z.z).normalized()
		var sharp: float = absf(h0.angle_to(h1))
		if sharp > turn:
			turn = sharp
			st.curve_at = d
		d += 2.0
	_set_rest(st, DAY_TICK)
	_fit(st)


# Pictures ----------------------------------------------------------------------

## The 3D viewport only ever grows, and in big steps: every new size made the
## graphics driver keep a new set of buffers, and the process grew by 250 MB a
## few times per start. A picture is the middle of this frame. The camera looks
## at the middle with the same pixels per meter, so it is the same picture.
func _grow_frame(need: Vector2i) -> void:
	var want: Vector2i = Vector2i(maxi(frame.x, ceili(float(need.x) / 320.0) * 320), maxi(frame.y, ceili(float(need.y) / 240.0) * 240))
	if want != frame:
		frame = want
		vp.size = frame


func _grab(size: Vector2i) -> Image:
	_grow_frame(size)
	await process_frame
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	if frame != size:
		img = img.get_region(Rect2i((frame - size) / 2, size))
	if first_pic_ms < 0:
		first_pic_ms = Time.get_ticks_msec()
	img.convert(Image.FORMAT_RGB8)
	return img


## One picture: the camera, then the view twice (the second applies the zoom's
## level of detail), then a draw.
func _shoot(st: Stage, size: Vector2i, zoom: float, quarter: int, focus: Vector3) -> Image:
	_grow_frame(size)
	st.rig.set_zoom(zoom)
	st.rig.rotate_quarter(posmod(quarter - st.rig.quarter, 4))
	st.rig.focus_on(focus, true)
	_update(st, 3.5)
	_update(st)
	return await _grab(size)


## Each picture is [tag, label, image]. A flat ride gives twelve.
func _shots(st: Stage, id: String, contact: bool) -> Array:
	var pics: Array = []
	var z: float = st.play_zoom
	var near: float = minf(NEAR_ZOOM_MAX, z * 2.0)
	var far_size: Vector2i = Vector2i(mini(st.size.x, FAR_SIZE.x), mini(st.size.y, FAR_SIZE.y))
	var c: Vector3 = st.focus[0]
	if st.is_design:
		return await _shots_design(st, contact)
	if contact:
		_set_run(st, DAY_TICK, 0.5)
		pics.append(["day", "day", await _shoot(st, st.size, z, 0, c)])
		_set_run(st, NIGHT_TICK, 0.5)
		pics.append(["night", "night", await _shoot(st, st.size, z, 0, c)])
		return pics
	_set_rest(st, DAY_TICK)
	for q: int in 4:
		pics.append(["day_turn%d" % q, "day, turn %d, zoom %.0f" % [q, z], await _shoot(st, st.size, z, q, st.focus[q])])
	pics.append(["near", "day, near, zoom %.0f" % near, await _shoot(st, st.size, near, 0, c)])
	pics.append(["far", "day, far, zoom %.0f" % CameraRig.ZOOM_MIN, await _shoot(st, far_size, CameraRig.ZOOM_MIN, 0, c)])
	for m: Array in [["run25", 0.25], ["run50", 0.5], ["wild", st.wild_p]]:
		# Swings and hops follow the clock, not the run: each picture gets a moment
		# of its own, or a swing would hang in the same pose in all three.
		_set_run(st, DAY_TICK + int(float(m[1]) * 210.0), float(m[1]))
		pics.append([str(m[0]), "day, run at %d%%, zoom %.0f" % [roundi(float(m[1]) * 100.0), z], await _shoot(st, st.size, z, 0, c)])
	_set_run(st, NIGHT_TICK, st.wild_p)
	pics.append(["night_turn0", "night, turn 0, zoom %.0f" % z, await _shoot(st, st.size, z, 0, c)])
	pics.append(["night_turn2", "night, turn 2, zoom %.0f" % z, await _shoot(st, st.size, z, 2, st.focus[2])])
	pics.append(["night_near", "night, near, zoom %.0f" % near, await _shoot(st, st.size, near, 0, c)])
	return pics


func _shots_design(st: Stage, contact: bool) -> Array:
	var pics: Array = []
	var t: TrackRide = st.ride.track
	var total: float = t.length()
	var z: float = st.play_zoom
	var c: Vector3 = st.focus[0]
	var detail: Vector2i = Vector2i(1000, 750)
	_set_rest(st, DAY_TICK)
	pics.append(["day", "whole ride, day, zoom %.0f" % z, await _shoot(st, st.size, z, 0, c)])
	if contact:
		_set_rest(st, NIGHT_TICK)
		pics.append(["night", "night", await _shoot(st, st.size, z, 0, c)])
		return pics
	pics.append(["day_turn2", "whole ride, day, turn 2, zoom %.0f" % z, await _shoot(st, st.size, z, 2, st.focus[2])])
	var hill: Vector3 = t.frame_at_distance(st.hill_at).origin
	pics.append(["hill", "a hill, zoom 36", await _shoot(st, detail, 36.0, 0, hill)])
	var curve: Vector3 = t.frame_at_distance(st.curve_at).origin
	pics.append(["curve", "a curve, zoom 36", await _shoot(st, detail, 36.0, 0, curve)])
	# The train on the curve, from the middle car.
	var train: TrackTrain = t.trains[0]
	var was_front: float = train.front
	var was_phase: TrackTrain.Phase = train.phase
	train.front = fposmod(st.curve_at + TrackRide.CAR_LENGTH * float(t.cars) * 0.5, total)
	train.phase = TrackTrain.Phase.RUN
	var mid: Vector3 = t.car_transform(0, t.cars / 2, 0.0).origin
	pics.append(["train", "the train, zoom 96", await _shoot(st, detail, 96.0, 0, mid)])
	train.front = was_front
	train.phase = was_phase
	var station: Vector3 = t.frame_at_distance(minf(total * 0.5, float(t.station_length) * 2.0)).origin
	pics.append(["station", "the station, zoom 64", await _shoot(st, detail, 64.0, 0, station)])
	# The station on its own: turns 0 and 2 at play zoom, far, and at night.
	pics.append(["station_turn0", "the station, turn 0, zoom 48", await _shoot(st, detail, 48.0, 0, station)])
	pics.append(["station_turn2", "the station, turn 2, zoom 48", await _shoot(st, detail, 48.0, 2, station)])
	pics.append(["station_far", "the station, far, zoom %.0f" % CameraRig.ZOOM_MIN, await _shoot(st, Vector2i(800, 600), CameraRig.ZOOM_MIN, 0, station)])
	_set_rest(st, NIGHT_TICK)
	pics.append(["station_night0", "the station, night, turn 0, zoom 48", await _shoot(st, detail, 48.0, 0, station)])
	pics.append(["station_night2", "the station, night, turn 2, zoom 48", await _shoot(st, detail, 48.0, 2, station)])
	pics.append(["night", "whole ride, night, zoom %.0f" % z, await _shoot(st, st.size, z, 0, c)])
	train.front = fposmod(st.curve_at + TrackRide.CAR_LENGTH * float(t.cars) * 0.5, total)
	train.phase = TrackTrain.Phase.RUN
	pics.append(["night_train", "the train, night, zoom 96", await _shoot(st, detail, 96.0, 0, t.car_transform(0, t.cars / 2, 0.0).origin)])
	return pics


## The ride open and waiting, two moments a second apart, side by side. Parts
## that idle ease in over 1.5 s of game time, so the clock runs three seconds
## first. Returns the file written, or a line saying why not.
func _idle(st: Stage, fid: String, out: String) -> String:
	if st.is_design:
		return "idle: only for flat rides"
	_set_rest(st, DAY_TICK)
	for i: int in 4:
		st.park.clock.tick = DAY_TICK + i * SimClock.TICKS_PER_SECOND
		_update(st)
	var z: float = st.play_zoom
	var pics: Array = []
	pics.append(["idle_a", "open and waiting, zoom %.0f" % z, await _shoot(st, st.size, z, 0, st.focus[0])])
	st.park.clock.tick += SimClock.TICKS_PER_SECOND
	pics.append(["idle_b", "one second later", await _shoot(st, st.size, z, 0, st.focus[0])])
	var sheet: Image = await _sheet(_title(st, fid) + "  idle", pics, 2, Vector2i(900, 700))
	var path: String = out.path_join(fid + "_idle.png")
	if not _save_png(sheet, path):
		return "could not write " + path
	if st.model != null and st.model.idles.is_empty():
		return path + "\nidle: no part of this ride idles, the two pictures are the same"
	return path


# Sheets ------------------------------------------------------------------------

## Pictures [tag, label, image] on one sheet, four to a row, with a title.
func _sheet(title: String, pics: Array, cols: int = SHEET_COLS, cell: Vector2i = CELL) -> Image:
	var rows: int = ceili(float(pics.size()) / float(cols))
	var head: int = 44
	var lab: int = 34
	var sheet: Image = Image.create(cols * cell.x, head + rows * (cell.y + lab), false, Image.FORMAT_RGB8)
	sheet.fill(BG)
	var texts: Array = [[Vector2(12, 6), title, 26]]
	for i: int in pics.size():
		var col: int = i % cols
		var row: int = i / cols
		var origin: Vector2i = Vector2i(col * cell.x, head + row * (cell.y + lab))
		var img: Image = (pics[i][2] as Image).duplicate()
		var s: float = minf(float(cell.x - 8) / float(img.get_width()), float(cell.y - 8) / float(img.get_height()))
		if s < 1.0:
			img.resize(maxi(1, roundi(float(img.get_width()) * s)), maxi(1, roundi(float(img.get_height()) * s)), Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), origin + (cell - img.get_size()) / 2)
		texts.append([Vector2(origin.x + 8, origin.y + cell.y + 4), str(pics[i][1]), 20])
	return await _stamp(sheet, texts)


## Draws text onto an image. texts: [position, text, font size].
func _stamp(sheet: Image, texts: Array) -> Image:
	for c: Node in sheet_vp.get_children():
		sheet_vp.remove_child(c)
		c.free()
	sheet_vp.size = sheet.get_size()
	var tr: TextureRect = TextureRect.new()
	tr.texture = ImageTexture.create_from_image(sheet)
	tr.position = Vector2.ZERO
	sheet_vp.add_child(tr)
	for t: Array in texts:
		var l: Label = Label.new()
		l.text = str(t[1])
		l.position = t[0]
		l.add_theme_font_size_override("font_size", int(t[2]))
		l.add_theme_color_override("font_color", Color(0.96, 0.95, 0.9))
		sheet_vp.add_child(l)
	await process_frame
	sheet_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var out: Image = sheet_vp.get_texture().get_image()
	out.convert(Image.FORMAT_RGB8)
	return out


## The player's name for an item: the ride's name, or for a ready-made design
## the ride type and the design.
func _label(id: String) -> String:
	if id.begins_with("design:"):
		var d: TrackDesign = lib.designs.get(id.substr(7))
		if d == null:
			return id
		var type_name: String = d.ride_def.name if d.ride_def != null else d.ride
		return "%s: %s" % [type_name, d.name]
	var def: RideDef = lib.rides.get(id)
	return def.name if def != null else id


## 1234500 cents as $12,345.
static func _money(cents: int) -> String:
	var digits: String = str(cents / 100)
	var out: String = ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return "$" + digits + out


## The gallery: every ride on contact sheets of twelve, cheapest first (the
## price of a coaster is its ready-made design), one series by day and one by
## night, with the player's names. What does not draw gets a red cell, and the
## report lists it.
func _gallery(name: String, req: Dictionary) -> void:
	var dir: String = root_dir.path_join("ans").path_join(name)
	var out: String = str(req["out"])
	DirAccess.make_dir_recursive_absolute(out)
	var items: PackedStringArray = req["items"]
	var rows: Array[Dictionary] = []
	for k: int in items.size():
		var res: PackedStringArray = FileAccess.get_file_as_string(dir.path_join("%d.res" % k)).split("\n", false)
		var price_text: String = FileAccess.get_file_as_string(dir.path_join("%d.price" % k)).strip_edges()
		rows.append({
			"k": k, "id": items[k], "label": _label(items[k]), "price": int(price_text) if price_text.is_valid_int() else 0,
			"drawn": FileAccess.file_exists(dir.path_join("%d.day.png" % k)),
			"ok": res.size() > 0 and res[0] == "OK",
			"why": res[1] if res.size() > 1 else "",
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["drawn"] != b["drawn"]:
			return a["drawn"]
		if a["drawn"] and a["price"] != b["price"]:
			return int(a["price"]) < int(b["price"])
		return str(a["label"]) < str(b["label"]))
	var files: PackedStringArray = PackedStringArray()
	var sheets: int = ceili(float(rows.size()) / float(GALLERY_PER_SHEET))
	for series: String in ["day", "night"]:
		for sheet_no: int in sheets:
			var from: int = sheet_no * GALLERY_PER_SHEET
			var count: int = mini(GALLERY_PER_SHEET, rows.size() - from)
			var head: int = 44
			var lab: int = 34
			var img: Image = Image.create(SHEET_COLS * CELL.x, head + ceili(float(count) / float(SHEET_COLS)) * (CELL.y + lab), false, Image.FORMAT_RGB8)
			img.fill(BG)
			var texts: Array = [[Vector2(12, 6), "%s, rides %d to %d of %d, cheapest first" % [series.capitalize(), from + 1, from + count, rows.size()], 26]]
			for i: int in count:
				var r: Dictionary = rows[from + i]
				var origin: Vector2i = Vector2i((i % SHEET_COLS) * CELL.x, head + (i / SHEET_COLS) * (CELL.y + lab))
				var caption: String = "#%d %s  %s" % [from + i + 1, str(r["label"]), _money(int(r["price"])) if int(r["price"]) > 0 else ""]
				var path: String = dir.path_join("%d.%s.png" % [int(r["k"]), series])
				if bool(r["drawn"]) and FileAccess.file_exists(path):
					var pic: Image = Image.load_from_file(path)
					pic.convert(Image.FORMAT_RGB8)
					var s: float = minf(float(CELL.x - 8) / float(pic.get_width()), float(CELL.y - 8) / float(pic.get_height()))
					pic.resize(maxi(1, roundi(float(pic.get_width()) * s)), maxi(1, roundi(float(pic.get_height()) * s)), Image.INTERPOLATE_LANCZOS)
					img.blit_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), origin + (CELL - pic.get_size()) / 2)
					if not bool(r["ok"]):
						caption += "  (script errors)"
				else:
					img.fill_rect(Rect2i(origin + Vector2i(4, 4), CELL - Vector2i(8, 8)), Color(0.36, 0.12, 0.12))
					texts.append([Vector2(origin.x + 20, origin.y + 20), "does not build", 28])
					var words: PackedStringArray = str(r["why"]).replace("\n", " ").split(" ", false)
					var row: String = ""
					var row_no: int = 0
					for word: String in words:
						if row.length() + word.length() > 52 and not row.is_empty():
							texts.append([Vector2(origin.x + 20, origin.y + 70 + row_no * 26), row, 18])
							row_no += 1
							row = ""
							if row_no >= 12:
								break
						row += ("" if row.is_empty() else " ") + word
					if row_no < 12 and not row.is_empty():
						texts.append([Vector2(origin.x + 20, origin.y + 70 + row_no * 26), row, 18])
				texts.append([Vector2(origin.x + 8, origin.y + CELL.y + 4), caption, 20])
			var shot: Image = await _stamp(img, texts)
			var file: String = out.path_join("gallery_%s_%02d.png" % [series, sheet_no + 1])
			if _save_png(shot, file):
				files.append(file)
	var report: PackedStringArray = PackedStringArray()
	var bad: PackedStringArray = PackedStringArray()
	for i: int in rows.size():
		var r: Dictionary = rows[i]
		var status: String = "ok" if bool(r["ok"]) and bool(r["drawn"]) else ("drawn, with script errors" if bool(r["drawn"]) else "DOES NOT BUILD")
		report.append("#%d %s (%s) %s: %s %s" % [i + 1, str(r["label"]), str(r["id"]), _money(int(r["price"])), status, str(r["why"]) if status != "ok" else ""])
		if status != "ok":
			bad.append("%s (%s): %s %s" % [str(r["label"]), str(r["id"]), status, str(r["why"]).left(200)])
	var notes: PackedStringArray = req["notes"]
	report.append("")
	for e: String in load_errors:
		report.append("data refused: " + e)
	for n: String in notes:
		report.append("not shown: " + n)
	_write_text(out.path_join("gallery_report.txt"), "\n".join(report) + "\n")
	var res_lines: PackedStringArray = PackedStringArray(["gallery: %d rides listed, %d with trouble, %d not shown (no design), %d data files refused" % [rows.size(), bad.size(), notes.size(), load_errors.size()]])
	res_lines.append("files: %d sheets in %s (gallery_day_NN.png, gallery_night_NN.png) and gallery_report.txt" % [files.size(), out])
	for b: String in bad:
		res_lines.append("trouble: " + b)
	for n: String in notes:
		res_lines.append("not shown: " + n)
	for e: String in load_errors:
		res_lines.append("data refused: " + e)
	_write_text(dir.path_join("gallery.res"), "OK\n" + "\n".join(res_lines) + "\n")


## The contact sheet: for every ride a day and a night picture side by side,
## with its name, three pairs to a row, at most 2400 pixels wide.
func _contact(name: String, req: Dictionary) -> void:
	var dir: String = root_dir.path_join("ans").path_join(name)
	var items: PackedStringArray = req["items"]
	var per_row: int = mini(3, items.size())
	var pic: Vector2i = Vector2i(2400 / (per_row * 2), 0)
	pic.y = pic.x * 3 / 4
	var lab: int = 30
	var rows: int = ceili(float(items.size()) / float(per_row))
	var sheet: Image = Image.create(per_row * pic.x * 2, rows * (pic.y + lab), false, Image.FORMAT_RGB8)
	sheet.fill(BG)
	var texts: Array = []
	for k: int in items.size():
		var origin: Vector2i = Vector2i((k % per_row) * pic.x * 2, (k / per_row) * (pic.y + lab))
		var note: String = ""
		for half: int in 2:
			var path: String = dir.path_join("%d.%s.png" % [k, "day" if half == 0 else "night"])
			if not FileAccess.file_exists(path):
				note = "not drawn"
				continue
			var img: Image = Image.load_from_file(path)
			if img == null:
				note = "not drawn"
				continue
			img.convert(Image.FORMAT_RGB8)
			var s: float = minf(float(pic.x - 6) / float(img.get_width()), float(pic.y - 6) / float(img.get_height()))
			img.resize(maxi(1, roundi(float(img.get_width()) * s)), maxi(1, roundi(float(img.get_height()) * s)), Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), origin + Vector2i(half * pic.x, 0) + (pic - img.get_size()) / 2)
		texts.append([Vector2(origin.x + 6, origin.y + pic.y + 2), "%s%s" % [items[k], "  (" + note + ")" if not note.is_empty() else ""], 20])
	var out: Image = await _stamp(sheet, texts)
	var target: String = str(req["out"])
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	if _save_png(out, target):
		_write_text(dir.path_join("contact.res"), "OK\ncontact sheet: %s\n" % target)
	else:
		_write_text(dir.path_join("contact.res"), "ERROR\ncould not write %s\n" % target)
