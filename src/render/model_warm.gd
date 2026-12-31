# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Builds the models of a saved park while its save is still being read
## (LoadJob reports the rides, stalls and scenery right after the parse). The
## builds run on worker threads, a few at a time, and each finished model goes
## into the session's shared model store (ModelCache), where the park view's
## own cache finds it. Until then the model counts as building there
## (ModelCache._warming), so the park view neither builds it again nor waits
## for it: the ride shows when it is ready. Ride and stall models also get
## their near merge made on the worker; it rides on the model as the meta
## "warm_merged" and the ride view takes it over (RideView._take_warm()).
##
## The opening (src/ui/ui_app_shell.gd) calls start() with each report and
## pump() once a frame behind its card, and drop() when the load failed. The
## park view steps it on its own frames too (ParkView.update_view()), so a
## build is never left waiting. Main thread only.

const ModelCache = preload("res://src/render/model_cache.gd")
const RideView = preload("res://src/render/ride_view.gd")
const SceneryView = preload("res://src/render/scenery_view.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")

## False: nothing builds early (to measure against, and for tests).
static var on: bool = true
## Most entries of a report looked at, so a tampered save cannot make the
## list long. Far over any real park: it only says what to build early.
const EARLY_MAX: int = 4000


## One model building on a worker.
class _Job:
	extends RefCounted
	var shared_key: String
	var model_id: String
	var params: Dictionary
	var style: ModelStyle
	## Ride and stall models keep their triangle lists and get their near
	## merge; scenery is built as the scenery view builds it.
	var ride: bool = false
	var result: ModelResult
	var merged: Array = []
	var task: int = -1

	func run() -> void:
		if ride:
			result = ModelCache.build_off_thread(model_id, params, style)
			if result != null:
				merged = RideView._merge(result, false)
		else:
			result = ModelRegistry.build(model_id, params, style)
			if result != null and (result.mesh == null or result.mesh.get_surface_count() == 0):
				result = null
			# The scenery view's smaller copies too, kept on the mesh.
			if result != null and result.mesh is ArrayMesh:
				for kind: String in ["mid", "rough", "tiny"]:
					SceneryView.copy_of(result.mesh as ArrayMesh, kind, params)


## The crowd's figure meshes, made on a worker while the save is read.
class _CrowdJob:
	extends RefCounted
	var lean: bool = true
	var made: Dictionary = {}
	var task: int = -1

	func run() -> void:
		made = CrowdView.make_mesh_set(lean)


static var _crowd: _CrowdJob = null


## Waiting to start: [shared key, model id, params, ride].
static var _pending: Array[Array] = []
static var _running: Array[_Job] = []
## Shared keys this warm put into the store, for drop(), until the park
## opens with them (handed_over()).
static var _added: Array[String] = []
static var _handed: bool = false
## Models built so far (the bench reads it).
static var built: int = 0
## The style every model here is built in: the park view's own (a plain
## ModelStyle), so the shared keys match.
static var _style: ModelStyle = null


## Queues the models of one report: [kind, def id, id] entries from
## SaveStore.early_ids(). Models already in the store, building or queued
## are left out. Ride packs start loading at once.
static func start(early: Array, defs: DefLibrary) -> void:
	if not on or defs == null or early.is_empty():
		return
	if _style == null:
		_style = ModelStyle.new()
	var cache: ModelCache = ModelCache.new(_style)
	var ids: Array = []
	if not busy():
		_handed = false
		_added.clear()
	if _crowd == null and not CrowdView.has_mesh_set(CrowdView.lean):
		_crowd = _CrowdJob.new()
		_crowd.lean = CrowdView.lean
		_crowd.task = WorkerThreadPool.add_task(_crowd.run, true, "Crowd figures")
	# Scenery first: the scenery view builds what is missing when the park
	# opens, where a ride or stall just shows when its model is ready. Rides
	# last: they wait for their ride packs, which load one after the other.
	var by_kind: Dictionary[String, Array] = {"scenery": [], "stall": [], "ride": []}
	for i: int in mini(early.size(), EARLY_MAX):
		var e: Variant = early[i]
		if not (e is Array) or (e as Array).size() < 3:
			continue
		var kind: String = str(e[0])
		var def_id: String = str(e[1])
		var model_id: String = ""
		var params: Dictionary = {}
		var ride: bool = true
		match kind:
			"ride":
				var rd: RideDef = defs.ride(def_id)
				if rd == null or not rd.track.is_empty() or rd.model == "":
					continue
				model_id = rd.model
				params = RideView.params_of(rd, int(e[2]) if (e[2] is int or e[2] is float) else 0)
			"stall":
				var sd: StallDef = defs.stall(def_id)
				if sd == null or sd.model == "":
					continue
				model_id = sd.model
				params = sd.model_params
			"scenery":
				var cd: SceneryDef = defs.scenery_item(def_id)
				if cd == null or cd.kind == "path_item" or cd.model == "":
					continue
				model_id = cd.model
				params = cd.model_params
				ride = false
			_:
				continue
		var key: String = cache.key_of(model_id, params, Vector3.ZERO)
		var shared_key: String = ModelCache._style_key(_style, key)
		if ModelCache._warming.has(shared_key) or cache.has_model(key) or ModelCache._building.has(shared_key):
			continue
		ModelCache._warming[shared_key] = true
		by_kind[kind].append([shared_key, model_id, params.duplicate(true), ride])
		if ride:
			ids.append(model_id)
	for kind: String in ["scenery", "stall", "ride"]:
		for p: Array in by_kind[kind]:
			_pending.append(p)
	RideModels.warm(ids)


## The ride packs these model ids need go first in the warm up (the park
## behind Continue, from its meta file), so they are loaded before the tap.
static func packs_first(model_ids: Array) -> void:
	var keys: Array[StringName] = []
	for id: Variant in model_ids:
		var key: StringName = RideModels.script_key(str(id))
		if key != &"" and not keys.has(key):
			keys.append(key)
	Lazy.put_first(keys)


## Takes in the models finished since the last call and starts more, at
## most `most` at once. True when nothing is left to build or take in.
static func step(most: int) -> bool:
	var still: Array[_Job] = []
	for j: _Job in _running:
		if not WorkerThreadPool.is_task_completed(j.task):
			still.append(j)
			continue
		WorkerThreadPool.wait_for_task_completion(j.task)
		_take(j)
	_running = still
	if _crowd != null and WorkerThreadPool.is_task_completed(_crowd.task):
		WorkerThreadPool.wait_for_task_completion(_crowd.task)
		CrowdView.keep_mesh_set(_crowd.lean, _crowd.made)
		_crowd = null
	while not _pending.is_empty() and _running.size() < maxi(most, 1):
		var p: Array = _pending.pop_at(_next_ready())
		var job: _Job = _Job.new()
		job.shared_key = str(p[0])
		job.model_id = str(p[1])
		job.params = p[2] as Dictionary
		job.ride = bool(p[3])
		job.style = _style
		# High priority: the pool gives low priority tasks only a few of its
		# threads. The number in flight is what keeps the pace (most).
		job.task = WorkerThreadPool.add_task(job.run, true, "Warm model")
		_running.append(job)
	return _pending.is_empty() and _running.is_empty()


## A finished build goes into the shared store. One that made nothing is
## left to the park view (which shows the labeled box).
static func _take(j: _Job) -> void:
	built += 1
	if j.result == null:
		ModelCache._warming.erase(j.shared_key)
		return
	if j.ride:
		j.result.set_meta("warm_merged", j.merged)
	if ModelCache.adopt(j.shared_key, j.result) and not _handed:
		_added.append(j.shared_key)


## The first waiting model whose ride pack has loaded, or that needs none,
## so no worker sits waiting for a pack while another model could build. 0
## when all wait: that one waits in Lazy.pack() as any build does.
static func _next_ready() -> int:
	for i: int in _pending.size():
		var key: StringName = RideModels.script_key(str(_pending[i][1]))
		if key == &"" or Lazy.pack_ready(key):
			return i
	return 0


## True while a model waits for its ride pack to load (Lazy).
static func waiting_for_packs() -> bool:
	for p: Array in _pending:
		var key: StringName = RideModels.script_key(str(p[1]))
		if key != &"" and not Lazy.pack_ready(key):
			return true
	return false


## step() for slice_ms of this frame. A build that makes meshes waits for
## the rendering server's queue, which runs once a frame on its own: kept
## running here meanwhile, so a build takes milliseconds, not frames. True
## when all are built.
static func pump(most: int, slice_ms: float) -> bool:
	var until: int = Time.get_ticks_usec() + int(slice_ms * 1000.0)
	var done: bool = step(most)
	while not done and Time.get_ticks_usec() < until:
		RenderingServer.force_sync()
		OS.delay_usec(100)
		done = step(most)
	return done


## How many builds may run while the save is read: a quarter of the cores,
## so the read, the ride pack thread and the main thread keep theirs.
static func most_while_reading() -> int:
	return clampi(int(OS.get_processor_count() / 4.0), 1, 3)


## How many once the save is read: all cores but the main thread's and the
## ride pack thread's.
static func most_after() -> int:
	return clampi(OS.get_processor_count() - 2, 1, 10)


## The load failed: nothing more starts, the builds still running are
## waited for and thrown away, and the models this warm put into the store
## go.
static func drop() -> void:
	_stop()
	for key: String in _added:
		ModelCache.forget(key)
	_added.clear()


## The park opened: the models are its own now, so a later drop() leaves
## them be. Builds still running go on.
static func handed_over() -> void:
	_added.clear()
	_handed = true


## True once the park opened with this warm's models.
static func handed() -> bool:
	return _handed


## True while anything is queued or building.
static func busy() -> bool:
	return not _pending.is_empty() or not _running.is_empty() or _crowd != null


## Waits for the builds still running and throws away what has not started,
## keeping what is in the store (the park view as it goes, tests, the app as
## it quits). Models it did not build are no longer counted as building, so
## a view builds them as before.
static func finish() -> void:
	_stop()
	_added.clear()


static func _stop() -> void:
	if _crowd != null:
		ModelCache.wait_task(_crowd.task)
		CrowdView.keep_mesh_set(_crowd.lean, _crowd.made)
		_crowd = null
	for p: Array in _pending:
		ModelCache._warming.erase(str(p[0]))
	_pending.clear()
	for j: _Job in _running:
		ModelCache.wait_task(j.task)
		ModelCache._warming.erase(j.shared_key)
	_running.clear()
