# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SaveJob
extends RefCounted
## One park save that finishes on a worker thread (ARCHITECTURE 11). The
## main thread built the save and handed over a finished deep copy, so the
## worker never touches live state. It checks the copy, turns it into text
## and writes the main file and the meta file, each through a temp file and
## a rename. SaveStore starts these; the caller only asks is_done() and
## problem, or wait().

## The slot being written.
var slot: String = ""
## "" when the save worked, else a plain reason (the old file stays). Read it
## once is_done() is true.
var problem: String = ""

var _thread: Thread = null
## The guests, copied over several frames; the worker turns them into the
## "guests" part of the save. null when data holds the guests already.
var _guests: GuestSnapshot = null
## True from save_park_background() until every guest is copied: the worker
## has not started yet.
var taking: bool = false
## Copies of the world and the history (SaveStore.packs_of); the worker turns
## them into their parts of the save. Empty when data holds them already.
var _packs: Dictionary = {}
var _data: Dictionary = {}
var _meta: Dictionary = {}
var _main_path: String = ""
var _meta_path: String = ""
var _finished: bool = false
## Set by the worker as its very last step. A Mutex guards it.
var _worker_done: bool = false
var _lock: Mutex = Mutex.new()
## Tests only: the worker waits this long before it writes, so a test can
## look at the files while a save is still running. Always 0 in the game.
static var test_delay_ms: int = 0


## A job that is already over, for a save refused before it started.
static func failed(slot_name: String, why: String) -> SaveJob:
	var job: SaveJob = SaveJob.new()
	job.slot = slot_name
	job.problem = why
	job._finished = true
	return job


## Starts the worker. data and meta are deep copies nobody else holds.
func start(slot_name: String, data: Dictionary, meta: Dictionary, main_path: String, meta_path: String, guests: GuestSnapshot = null, packs: Dictionary = {}) -> void:
	slot = slot_name
	taking = false
	_guests = guests
	_packs = packs
	_data = data
	_meta = meta
	_main_path = main_path
	_meta_path = meta_path
	_thread = Thread.new()
	if _thread.start(_run) != OK:
		# No thread to be had: do the same work here and now.
		_thread = null
		_run()
		_finish()


## True once the file is written or the save failed. Never blocks.
func is_done() -> bool:
	if _finished:
		return true
	if taking:
		return false
	_lock.lock()
	var over: bool = _worker_done
	_lock.unlock()
	if over:
		_finish()
	return _finished


## Waits for the worker, then gives problem ("" when the save worked).
func wait() -> String:
	if taking:
		SaveStore.finish_taking()
	if not _finished:
		_finish()
	return problem


func _finish() -> void:
	if _finished:
		return
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	_data = {}
	_meta = {}
	_guests = null
	_packs = {}
	_finished = true


## The worker's part. Only this job's own copies and the file system.
func _run() -> void:
	if test_delay_ms > 0:
		OS.delay_msec(test_delay_ms)
	var why: String = ""
	if not _packs.is_empty():
		_data["world"] = World.dict_from_pack(_packs["world"])
		_data["history"] = ParkHistory.dict_from_pack(_packs["history"])
	if _guests != null:
		var guests: Dictionary = _guests.to_dict()
		if guests.is_empty():
			why = "The park could not be saved because of a bug (the guests changed while they were copied)."
			printerr(why)
		else:
			_data["guests"] = guests
	if why == "":
		why = SaveStore.write_prepared(_data, _meta, _main_path, _meta_path)
	_lock.lock()
	problem = why
	_worker_done = true
	_lock.unlock()
