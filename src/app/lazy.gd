# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Lazy
extends RefCounted
## The one place that loads a game script by its path while the game runs.
## Why it exists: a script that names another class in a typed variable or a
## call makes Godot load and check that class too, and so on down the chain.
## The front door used to name the whole park that way, which cost seconds
## before the first frame. Code that must not drag a big part of the game into
## its own load asks for it here instead, by a key, and calls it by name.
##
## Every path is written once, below, in a constant table. No path is ever built
## or read from outside, so the rule against loading from file data still holds.
## Only scripts of the game under res://src/ are listed. tests/project allows
## this file and no other to call ResourceLoader.

const PATHS: Dictionary[StringName, String] = {
	&"shell": "res://src/ui/ui_app_shell.gd",
	&"phone_bench": "res://src/app/phone_bench.gd",
	&"render_probe": "res://src/render/render_probe.gd",
	&"show_icons": "res://src/ui/ui_show_icons.gd",
	&"save_store": "res://src/save/save_store.gd",
	&"def_loader": "res://src/defs/loaders/def_loader.gd",
	&"track_catalog": "res://src/sim/track/track_catalog.gd",
	&"ride_carousel": "res://src/models/rides/carousel.gd",
	&"ride_cups": "res://src/models/rides/spinning_cups.gd",
	&"ride_ship": "res://src/models/rides/swinging_ship.gd",
	&"ride_thrill": "res://src/models/rides/thrill_rides.gd",
	&"ride_gentle": "res://src/models/rides/gentle_rides.gd",
	&"pack_a": "res://src/models/rides/pack_a.gd",
	&"pack_b": "res://src/models/rides/pack_b.gd",
	&"pack_c": "res://src/models/rides/pack_c.gd",
	&"pack_d": "res://src/models/rides/pack_d.gd",
	&"pack_e": "res://src/models/rides/pack_e.gd",
	&"pack_f": "res://src/models/rides/pack_f.gd",
	&"pack_g": "res://src/models/rides/pack_g.gd",
	&"pack_h": "res://src/models/rides/pack_h.gd",
	&"pack_i": "res://src/models/rides/pack_i.gd",
	&"pack_j": "res://src/models/rides/pack_j.gd",
}


## Scripts already handed out, so asking again costs a lookup.
static var _loaded: Dictionary[StringName, GDScript] = {}
## Keys asked for with request(), in the order asked.
static var _asked: Array[StringName] = []
## Ride packs (keys that start with "pack_"), loaded: key to script. Read and
## written only while holding _guard, because worker threads ask for packs.
static var _packs: Dictionary[StringName, GDScript] = {}
## The ride packs asked for so far, and the ones that failed to load. The packs load, one
## at a time, on a thread of our own (_pack_loop), never on a pool thread and never on the
## thread that asks: a load that waits inside the engine on a pool thread can run another
## task of the pool on top of itself and then wait for itself for ever. Callers wait by
## sleeping a millisecond at a time, which takes no lock and runs no other task.
static var _pack_asked: Array[StringName] = []
static var _pack_failed: Dictionary[StringName, bool] = {}
static var _pack_queue: Array[StringName] = []
## Packs the park behind Continue needs (put_first()): they load before any
## other the warm up would ask for, and jump the queue.
static var _first: Array[StringName] = []
static var _pack_thread: Thread = null
static var _pack_stop: bool = false
static var _pack_signal: Semaphore = Semaphore.new()
static var _guard: Mutex = Mutex.new()
## The definition library, loaded on a thread of its own (see start_library).
static var _library_thread: Thread = null
static var _library_done: bool = false
static var _library_result: RefCounted = null
static var _library_ms: int = 0
## The table of track pieces the same thread makes (TrackCatalog.make_table), so the
## first coaster does not stop the game while it is worked out.
static var _library_pieces: RefCounted = null
## Tests set this to act as a system that refuses a new thread.
static var test_refuse_thread: bool = false


## Starts loading a listed script on worker threads and returns at once.
## Asking twice is fine.
static func request(key: StringName) -> void:
	if PATHS.has(key):
		_guard.lock()
		if not _asked.has(key):
			_asked.append(key)
		_guard.unlock()
		ResourceLoader.load_threaded_request(PATHS[key], "GDScript")


## True once a requested script is loaded and ready for script().
static func is_loaded(key: StringName) -> bool:
	if not PATHS.has(key):
		return false
	return ResourceLoader.load_threaded_get_status(PATHS[key]) == ResourceLoader.THREAD_LOAD_LOADED


## True when a requested script failed to load.
static func has_failed(key: StringName) -> bool:
	if not PATHS.has(key):
		return true
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(PATHS[key])
	return status == ResourceLoader.THREAD_LOAD_FAILED


## Starts loading the definition library (data/ into a DefLibrary) on a thread of
## its own, so the front door keeps drawing and answering while it runs. A
## thread of its own, not a worker pool task, because the script loads it asks
## for would otherwise wait on pool tasks that wait for a free thread.
## It is safe because while it runs nothing else on the main thread touches the
## definition classes or the track catalog they fill on first use: the app is
## on the front door. Take the result with take_library() on the main thread.
static func start_library() -> void:
	if _library_thread != null:
		return
	_library_thread = Thread.new()
	var started: int = ERR_CANT_CREATE if test_refuse_thread else _library_thread.start(_library_job)
	if started != OK:
		# No thread: nothing waits for one, and the shell loads the definitions itself.
		_library_thread = null


static func _library_job() -> void:
	var started: int = Time.get_ticks_msec()
	var key: StringName = &"def_loader"
	var path: String = PATHS[key]
	var script: GDScript = ResourceLoader.load(path, "GDScript") as GDScript
	var made: RefCounted = null
	if script != null:
		var loader: RefCounted = script.new() as RefCounted
		if loader != null:
			made = loader.call("load_all") as RefCounted
	var catalog: GDScript = _catalog()
	var pieces: RefCounted = null
	# Always made, never asked first: the main thread may be setting the table
	# in use at this moment. A spare one is dropped by use_table().
	if catalog != null:
		pieces = catalog.call("make_table") as RefCounted
	_guard.lock()
	_library_result = made
	_library_pieces = pieces
	_library_ms = Time.get_ticks_msec() - started
	_library_done = true
	_guard.unlock()


## The catalog of track pieces. Null when it did not load.
static func _catalog() -> GDScript:
	var key: StringName = &"track_catalog"
	var path: String = PATHS[key]
	return ResourceLoader.load(path, "GDScript") as GDScript


## True when the library thread has ended, or was never started.
static func library_ready() -> bool:
	if _library_thread == null:
		return true
	_guard.lock()
	var done: bool = _library_done
	_guard.unlock()
	return done


## How long the library load took, in ms (0 before it ends).
static func library_ms() -> int:
	_guard.lock()
	var ms: int = _library_ms
	_guard.unlock()
	return ms


## The loaded DefLibrary, or null when it did not load (the shell then loads it
## itself). Waits for the thread if it is still running. Call it on the main thread.
static func take_library() -> RefCounted:
	if _library_thread == null:
		return null
	if _library_thread.is_started():
		_library_thread.wait_to_finish()
	var made: RefCounted = _library_result
	_library_result = null
	if _library_pieces != null:
		_catalog().call("use_table", _library_pieces)
		_library_pieces = null
	_library_thread = null
	_library_done = false
	return made


## True for the keys of ride model scripts that load on first use: the ride packs
## ("pack_...") and the older builders ("ride_...") of src/models/rides/.
static func _is_pack(key: StringName) -> bool:
	return PATHS.has(key) and (String(key).begins_with("pack_") or String(key).begins_with("ride_"))


## Starts loading a ride pack in the background and returns at once. Safe from
## any thread. Asking twice, or for a pack already loaded, does nothing.
static func request_pack(key: StringName) -> void:
	if not _is_pack(key):
		return
	_guard.lock()
	var fresh: bool = not _packs.has(key) and not _pack_asked.has(key)
	if fresh:
		_pack_asked.append(key)
		if _first.has(key):
			var at: int = 0
			while at < _pack_queue.size() and _first.has(_pack_queue[at]):
				at += 1
			_pack_queue.insert(at, key)
		else:
			_pack_queue.append(key)
		if _pack_thread == null:
			_pack_stop = false
			_pack_thread = Thread.new()
			if _pack_thread.start(_pack_loop) != OK:
				# No thread: the caller of pack() loads it itself.
				_pack_thread = null
				_pack_queue.erase(key)
				_pack_asked.erase(key)
	_guard.unlock()
	if fresh:
		_pack_signal.post()


## The thread that loads ride packs, one after the other, until finish() stops it.
static func _pack_loop() -> void:
	while true:
		_pack_signal.wait()
		_guard.lock()
		var stop: bool = _pack_stop
		var key: StringName = &"" if (stop or _pack_queue.is_empty()) else _pack_queue.pop_front()
		_guard.unlock()
		if stop:
			return
		if key == &"":
			continue
		var path: String = PATHS[key]
		var found: GDScript = ResourceLoader.load(path, "GDScript") as GDScript
		_guard.lock()
		if found != null:
			_packs[key] = found
		else:
			_pack_failed[key] = true
		_guard.unlock()


## Asks for the next ride pack nobody has asked for yet, but only when every pack asked
## for before has finished, so the packs load one at a time. Call it on quiet frames.
## Returns false when every pack has been asked for and has finished.
static func warm_next_pack() -> bool:
	var next: StringName = &""
	var busy: bool = false
	_guard.lock()
	for key: StringName in _first + PATHS.keys():
		if not _is_pack(key) or _packs.has(key) or _pack_failed.has(key):
			continue
		if _pack_asked.has(key):
			busy = true
		elif next == &"":
			next = key
	_guard.unlock()
	if busy:
		return true
	if next == &"":
		return false
	request_pack(next)
	return true


## Puts these ride packs first: the warm up asks for them before any other,
## and a request for one goes ahead of the packs waiting in the queue. A pack
## already loading still finishes first (a load cannot be stopped). Keys that
## are not packs are ignored. Main thread.
static func put_first(keys: Array[StringName]) -> void:
	_guard.lock()
	_first.clear()
	for key: StringName in keys:
		if _is_pack(key) and not _first.has(key):
			_first.append(key)
	_guard.unlock()


## True when a ride pack has loaded (or failed to), so pack() would not wait.
## Never waits. Safe from any thread.
static func pack_ready(key: StringName) -> bool:
	_guard.lock()
	var out: bool = _packs.has(key) or _pack_failed.has(key)
	_guard.unlock()
	return out


## The script of a ride pack. Waits if it is still loading (it asks for it first when nobody
## has), so a ride built before its pack is there waits once and never shows an empty
## place. Safe from any thread, and two threads that want the same pack get the same
## script, loaded once. Null for a key that is not a listed pack, or that failed to load.
static func pack(key: StringName) -> GDScript:
	if not _is_pack(key):
		return null
	request_pack(key)
	while true:
		_guard.lock()
		var have: GDScript = _packs.get(key)
		var failed: bool = _pack_failed.has(key)
		var no_thread: bool = _pack_thread == null
		_guard.unlock()
		if have != null or failed:
			return have
		if no_thread:
			# The loader thread could not start: load here, in front of the caller.
			var path: String = PATHS[key]
			have = ResourceLoader.load(path, "GDScript") as GDScript
			_guard.lock()
			if have != null:
				_packs[key] = have
			else:
				_pack_failed[key] = true
			_guard.unlock()
			return have
		_wait_a_moment()
	return null


## Waits until every requested load has ended. A load cannot be called back, and
## the engine must not shut down while one still runs (it would print script
## errors for files that are fine), so the app calls this before it quits.
static func finish() -> void:
	if _library_thread != null and _library_thread.is_started():
		_library_thread.wait_to_finish()
		_library_thread = null
	_stop_pack_thread()
	_guard.lock()
	var asked: Array[StringName] = _asked.duplicate()
	_guard.unlock()
	for key: StringName in asked:
		var path: String = PATHS[key]
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


## One short sleep inside a wait for another thread. The main thread also runs the
## rendering server's queue: a script that is being loaded can create meshes or
## materials in its static setup, and the rendering server hands such a call to the
## main thread (ModelCache.wait_task does the same), so a main thread that only slept
## would hang the thread it waits for.
static func _wait_a_moment() -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		RenderingServer.force_sync()
	OS.delay_msec(1)


## Lets the pack thread end its load in hand and stops it. Packs still queued are
## forgotten, so a later request starts again.
static func _stop_pack_thread() -> void:
	_guard.lock()
	var thread: Thread = _pack_thread
	if thread != null:
		_pack_stop = true
	_guard.unlock()
	if thread == null:
		return
	_pack_signal.post()
	while thread.is_alive():
		_wait_a_moment()
	thread.wait_to_finish()
	_guard.lock()
	_pack_thread = null
	_pack_stop = false
	for key: StringName in _pack_queue:
		_pack_asked.erase(key)
	_pack_queue.clear()
	_guard.unlock()


## Waits for a background save that is still writing, so the app does not quit
## in the middle of one. The save store is only asked when it is already in
## memory (a shell that was handed over loaded it), so the front door never
## pulls the park chain in just to say goodbye.
static func finish_saves() -> void:
	var key: StringName = &"save_store"
	var path: String = PATHS[key]
	if not ResourceLoader.has_cached(path):
		return
	var store: GDScript = ResourceLoader.load(path, "GDScript") as GDScript
	if store != null:
		store.call("finish_saves")


## The script for a key. Waits if it is still loading, and loads it now if it
## was never requested. Returns null for a key that is not listed.
static func script(key: StringName) -> GDScript:
	if not PATHS.has(key):
		return null
	if _loaded.has(key):
		return _loaded[key]
	var path: String = PATHS[key]
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
	var found: GDScript = null
	if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE or status == ResourceLoader.THREAD_LOAD_FAILED:
		# Never requested, or the background load failed: load it here, in front.
		found = ResourceLoader.load(path, "GDScript") as GDScript
	else:
		found = ResourceLoader.load_threaded_get(path) as GDScript
	if found != null:
		_loaded[key] = found
	return found
