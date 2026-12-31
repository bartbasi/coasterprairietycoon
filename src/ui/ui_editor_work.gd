# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEditorWork
extends RefCounted
## The scenario being made survives a phone call and a killed app: it is kept
## in a slot of its own, apart from the saved scenarios and the parks, and the
## editor's start page offers "Go on with <name>". The files are written and
## read by ScenarioStore. These calls only pass on to it, and do nothing while
## the store does not have them yet:
##   autosave_session(park: Park) -> bool
##   work_summary(defs: DefLibrary) -> Dictionary   {} or {"name": String}
##   load_work(defs: DefLibrary) -> Dictionary      {"park": the session or null,
##       "slot": its saved scenario or "", "name", "problem"}, plus "def": null
##   discard_work() -> void

const KEEP: StringName = &"autosave_session"
const SUMMARY: StringName = &"work_summary"
const LOAD: StringName = &"load_work"
const DISCARD: StringName = &"discard_work"


static func supported() -> bool:
	var store: GDScript = ScenarioStore
	return store.has_method(KEEP) and store.has_method(SUMMARY) and store.has_method(LOAD) and store.has_method(DISCARD)


## Keeps the session. True when it was written.
static func keep(park: Park) -> bool:
	if not supported() or park == null or not ScenarioEditor.is_session(park):
		return false
	var store: GDScript = ScenarioStore
	_stamp = -1
	return bool(store.call(KEEP, park))


## The last answer of pending(), and when the file was written, so the start
## pages do not rebuild a big session each time they open.
static var _stamp: int = -1
static var _summary: Dictionary = {}


## What is kept: {} or {"name": String}. The store rebuilds the session to
## check it, so the answer is remembered until the file changes.
static func pending(defs: DefLibrary) -> Dictionary:
	if not supported():
		return {}
	var path: String = ScenarioStore.work_path()
	if not FileAccess.file_exists(path):
		_stamp = -1
		_summary = {}
		return {}
	var stamp: int = int(FileAccess.get_modified_time(path))
	if stamp == _stamp and not _summary.is_empty():
		return _summary
	var store: GDScript = ScenarioStore
	var got: Variant = store.call(SUMMARY, defs)
	_summary = got if got is Dictionary else {}
	_stamp = stamp if not _summary.is_empty() else -1
	return _summary


## The kept session itself in "park" (null with "problem" when nothing can
## be read), and "slot", the saved scenario it belongs to or "".
static func load_kept(defs: DefLibrary) -> Dictionary:
	if not supported():
		return {"park": null, "slot": "", "def": null, "data": {}, "problem": "Nothing was kept."}
	var store: GDScript = ScenarioStore
	var got: Variant = store.call(LOAD, defs)
	return got if got is Dictionary else {"park": null, "slot": "", "def": null, "data": {}, "problem": "Nothing was kept."}


static func discard() -> void:
	_stamp = -1
	_summary = {}
	if supported():
		var store: GDScript = ScenarioStore
		store.call(DISCARD)
