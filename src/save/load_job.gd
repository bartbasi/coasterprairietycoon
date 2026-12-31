# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name LoadJob
extends RefCounted
## One park load on a worker thread (SaveStore.load_park_background and
## open_save_background). The worker reads the file, parses it, checks every
## field and builds the park, as load_park() does, but touches nothing shared:
## no static of SaveStore, no live park. The main thread asks is_done() once a
## frame and then takes park(); the last steps (SaveStore.last_error, the
## key of an opened park) happen then, on the main thread.

## The slot being read.
var slot: String = ""
## "" when the park loaded, else a plain reason. Read once is_done() is true.
var problem: String = ""
## True when the file read last came from a newer game.
var newer: bool = false
## True for open_save_background: the park gets its own key when done.
var open: bool = false

var _thread: Thread = null
var _main_path: String = ""
var _defs: DefLibrary = null
var _park: Park = null
var _finished: bool = false
## Set by the worker as its very last step. A Mutex guards it and the
## results above.
var _worker_done: bool = false
var _lock: Mutex = Mutex.new()
## What the park needs built, as SaveStore.early_ids() gives it, reported
## by the worker right after the parse and taken by take_early(). A box of
## its own, so the worker holds it even while a dropped job goes.
var _early: _Early = _Early.new()


class _Early:
	extends RefCounted
	var lock: Mutex = Mutex.new()
	var ids: Array = []

	## Worker: keeps what the parse found.
	func add(found: Array) -> void:
		lock.lock()
		ids.append_array(found)
		lock.unlock()

	func take() -> Array:
		lock.lock()
		var out: Array = ids
		ids = []
		lock.unlock()
		return out
## Tests only: the worker waits this long first, so a test can act while
## the job runs.
static var test_delay_ms: int = 0


## A job that is already over, for a load refused before it started.
static func failed(slot_name: String, why: String) -> LoadJob:
	var job: LoadJob = LoadJob.new()
	job.slot = slot_name
	job.problem = why
	job._finished = true
	return job


## Starts the worker. When no thread can be had the load runs here and now.
func start(slot_name: String, main_path: String, defs: DefLibrary, open_it: bool) -> void:
	slot = slot_name
	open = open_it
	_main_path = main_path
	_defs = defs
	_thread = Thread.new()
	if _thread.start(_run) != OK:
		_thread = null
		_run()
		_finish()


## True once the park is loaded or the load failed. Never blocks. Main thread.
func is_done() -> bool:
	if _finished:
		return true
	_lock.lock()
	var over: bool = _worker_done
	_lock.unlock()
	if over:
		_finish()
	return _finished


## Waits for the worker, then gives the park, or null (problem says why).
## Main thread.
func wait() -> Park:
	if not _finished:
		_finish()
	return _park


## The models the park needs ([kind, def id, id] entries), once the worker
## has parsed the save, so they can build while the park is checked and
## built: each entry comes once, then [] until the next report. Never
## blocks. Main thread.
func take_early() -> Array:
	return _early.take()


## The loaded park once is_done() is true, else null.
func park() -> Park:
	return _park if _finished else null


## A job dropped before it was asked for its park still ends cleanly: the
## worker is waited for and its slot can be saved again.
## (Not through _finish: nothing may take a new reference to a job that is
## being freed.)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not _finished:
		_finished = true
		if _thread != null:
			_thread.wait_to_finish()
			_thread = null
		SaveStore._load_dropped(slot)


func _finish() -> void:
	if _finished:
		return
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	_defs = null
	_finished = true
	SaveStore._load_finished(self, _park)


## The worker's part: the file and objects of its own.
func _run() -> void:
	if test_delay_ms > 0:
		OS.delay_msec(test_delay_ms)
	var box: _Early = _early
	var out: Dictionary = {"early": box.add}
	var loaded: Park = SaveStore._read_slot(_main_path, _defs, out)
	_lock.lock()
	_park = loaded
	problem = "" if loaded != null else str(out.get("error", ""))
	newer = bool(out.get("newer", false))
	_worker_done = true
	_lock.unlock()

