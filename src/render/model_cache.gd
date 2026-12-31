# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Builds each model once per id and parameters, and keeps the result. A
## missing model comes back as the labeled placeholder box, never null.

## Most models kept for the whole session, over every park opened. Past it
## the shared store starts again, so memory stays bounded.
const SHARED_MAX: int = 300

var style: ModelStyle
var _cache: Dictionary[String, ModelResult] = {}
## Models built in this session, by style detail and key, so a park opened
## again (or another park with the same rides) builds nothing twice.
static var _shared: Dictionary[String, ModelResult] = {}
## Mesh arrays per cache key, for merging into chunk meshes.
var _arrays: Dictionary[String, Array] = {}
## Keys that fell back to the placeholder, for labels and the report.
var missing: Dictionary[String, bool] = {}
## The labeled boxes for missing models, by key and size.
var _boxes: Dictionary[String, ModelResult] = {}


## A model building on a worker thread for request().
class _BuildJob:
	extends RefCounted
	var model_id: String
	var params: Dictionary
	var style: ModelStyle
	var build: Callable
	var result: ModelResult
	var task: int = -1

	func run() -> void:
		result = build.call(model_id, params, style) as ModelResult


## Models built by request() that still keep their triangle lists, oldest
## first. Past LISTS_KEPT the oldest lets go of them: a model that was only a
## ghost would keep them for the session (a placed ride lets go of them after
## its far merge, RideView.drop_lists()).
static var _listed: Array[ModelResult] = []
const LISTS_KEPT: int = 6


static func _listed_add(m: ModelResult) -> void:
	if m == null or _listed.has(m):
		return
	_listed.append(m)
	while _listed.size() > LISTS_KEPT:
		var old: ModelResult = _listed.pop_front()
		MeshKit.drop_lists(old.mesh)
		for part: Dictionary in old.parts:
			MeshKit.drop_lists(part.get("mesh") as Mesh)


## Models building on workers for request(), by style detail and key, so
## every cache (the park's, a panel's) waits for the same build.
static var _building: Dictionary[String, _BuildJob] = {}
## Models ModelWarm builds for a park being opened, by the same keys: they
## count as building, so request() waits for them instead of building them
## again. get_model() still builds one at once if asked.
static var _warming: Dictionary[String, bool] = {}


func _init(used_style: ModelStyle) -> void:
	style = used_style


func get_model(model_id: String, params: Dictionary, size: Vector3) -> ModelResult:
	var key: String = _key(model_id, params, size)
	if _cache.has(key):
		return _cache[key]
	var box_key: String = key + "|" + str(size)
	if _boxes.has(box_key):
		return _boxes[box_key]
	var shared_key: String = _shared_key(key)
	if _shared.has(shared_key):
		_cache[key] = _shared[shared_key]
		return _cache[key]
	if missing.has(model_id):
		var box: ModelResult = ModelRegistry.placeholder(size, style)
		_boxes[box_key] = box
		return box
	var result: ModelResult = null
	var job: _BuildJob = _building.get(shared_key)
	if job != null:
		# Building on a worker already (request()): wait for it here.
		wait_task(job.task)
		_building.erase(shared_key)
		result = job.result
		_listed_add(result)
	else:
		result = ModelRegistry.build(model_id, params, style)
	if result == null or result.mesh == null or result.mesh.get_surface_count() == 0:
		result = ModelRegistry.placeholder(size, style)
		missing[model_id] = true
		_boxes[box_key] = result
		return result
	put(key, result)
	return result


## The model when it is built, else null while it builds on a worker thread
## (started by the first call), so asking for a model never stops a frame.
## Ask again on later frames. A model no builder knows comes back as the
## labeled box, as from get_model().
func request(model_id: String, params: Dictionary, size: Vector3) -> ModelResult:
	var key: String = _key(model_id, params, size)
	if _cache.has(key):
		return _cache[key]
	var shared_key: String = _shared_key(key)
	if _shared.has(shared_key) or missing.has(model_id) or _boxes.has(key + "|" + str(size)):
		return get_model(model_id, params, size)
	if _warming.has(shared_key):
		return null
	var job: _BuildJob = _building.get(shared_key)
	if job == null:
		job = _BuildJob.new()
		job.model_id = model_id
		job.params = params.duplicate(true)
		job.style = style
		job.build = build_off_thread
		job.task = WorkerThreadPool.add_task(job.run, false, "Model")
		_building[shared_key] = job
		return null
	if not WorkerThreadPool.is_task_completed(job.task):
		return null
	return get_model(model_id, params, size)


## True while request() has a model building on a worker.
func is_building(model_id: String, params: Dictionary) -> bool:
	var shared_key: String = _shared_key(_key(model_id, params, Vector3.ZERO))
	return _building.has(shared_key) or _warming.has(shared_key)


## The cache key of a model (get_model() uses the same). A builder never
## sees the size, so one model serves every size: the ghost, the panel's
## picture and the placed ride share it. Only the box for a missing model
## is made to the size asked.
func key_of(model_id: String, params: Dictionary, _size: Vector3) -> String:
	return _key(model_id, params, Vector3.ZERO)


## True when the model is built already, here or earlier in the session.
func has_model(key: String) -> bool:
	return _cache.has(key) or _shared.has(_shared_key(key))


## Keeps a model built elsewhere (a worker thread) under its key.
func put(key: String, result: ModelResult) -> void:
	result.gather_paint()
	_cache[key] = result
	if _shared.size() >= SHARED_MAX:
		_shared.clear()
	_shared[_shared_key(key)] = result


## Builds a model off the main thread: pure, it reads only the style. null
## when no builder knows the id (get_model() then makes the box). The meshes
## keep their triangle lists (MeshKit.keep_lists()), so the view merges and
## copies them without reading them back.
static func build_off_thread(model_id: String, params: Dictionary, used_style: ModelStyle) -> ModelResult:
	MeshKit.keep_lists(true)
	var result: ModelResult = ModelRegistry.build(model_id, params, used_style)
	MeshKit.keep_lists(false)
	if result == null or result.mesh == null or result.mesh.get_surface_count() == 0:
		return null
	return result


## Waits on the main thread for a worker task that may make meshes. A task
## that asks the rendering server for something (mesh arrays) waits for the
## main thread to run the server's queue, so a plain wait would hang: this
## one keeps the queue running until the task is done.
static func wait_task(task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		RenderingServer.force_sync()
		OS.delay_usec(100)
	WorkerThreadPool.wait_for_task_completion(task)


## Waits for every model request() started on a worker and forgets them,
## so no build runs on when the park closes or the app quits. A model built
## by then is kept as usual. Main thread only.
static func finish_all() -> void:
	for key: String in _building:
		var job: _BuildJob = _building[key]
		wait_task(job.task)
		if job.result != null and not _shared.has(key):
			_listed_add(job.result)
			job.result.gather_paint()
			if _shared.size() >= SHARED_MAX:
				_shared.clear()
			_shared[key] = job.result
	_building.clear()


## Empties the store of models kept for the whole session. Views that hold a
## model keep it; the next one built is made again. For tools that draw many
## rides in one process.
static func clear_shared() -> void:
	_shared.clear()


func _shared_key(key: String) -> String:
	return _style_key(style, key)


static func _style_key(used_style: ModelStyle, key: String) -> String:
	return "%d,%d,%d,%.3f|%s" % [used_style.tube_sides, used_style.sphere_sides, used_style.sphere_rings, used_style.bevel, key]


## Keeps a model built somewhere else (the build menu's pictures build theirs
## on a worker of their own) for every cache of the same style, so the ghost
## and the placed ride do not build it again. Main thread only.
static func share(model_id: String, params: Dictionary, used_style: ModelStyle, result: ModelResult) -> void:
	if result == null or result.mesh == null or result.mesh.get_surface_count() == 0:
		return
	var key: String = _style_key(used_style, "%s|%s" % [model_id, JSON.stringify(params, "", true)])
	if _shared.has(key):
		return
	result.gather_paint()
	if _shared.size() >= SHARED_MAX:
		_shared.clear()
	_shared[key] = result


## Keeps a model built on a worker (ModelWarm) under its shared key, for
## every cache of the session. False when the key was there already. Main
## thread only.
static func adopt(shared_key: String, result: ModelResult) -> bool:
	_warming.erase(shared_key)
	if _shared.has(shared_key) or result == null:
		return false
	result.gather_paint()
	if _shared.size() >= SHARED_MAX:
		_shared.clear()
	_shared[shared_key] = result
	return true


## Lets go of one model of the shared store (a park that failed to load).
## Caches that took it keep it.
static func forget(shared_key: String) -> void:
	_shared.erase(shared_key)
	_warming.erase(shared_key)


func is_missing(model_id: String) -> bool:
	return missing.has(model_id)


## The static mesh's first surface arrays (vertex, normal, color, custom0).
func arrays_of(model_id: String, params: Dictionary, size: Vector3) -> Array:
	var key: String = _key(model_id, params, size)
	if _arrays.has(key):
		return _arrays[key]
	var m: ModelResult = get_model(model_id, params, size)
	var out: Array = []
	var kept: Array = MeshKit.kept_lists(m.mesh)
	if kept.size() == 3 and m.mesh.get_surface_count() == 1:
		# Built on a worker with its triangle lists kept: no reading back
		# from the graphics card, which stops the frame.
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = kept[0]
		out[Mesh.ARRAY_NORMAL] = kept[1]
		out[Mesh.ARRAY_COLOR] = kept[2]
	elif m.mesh != null and m.mesh.get_surface_count() > 0:
		out = m.mesh.surface_get_arrays(0)
		# The server can give nothing usable back (MeshKit.lists_of()).
		if out.size() != Mesh.ARRAY_MAX or not (out[Mesh.ARRAY_VERTEX] is PackedVector3Array) or not (out[Mesh.ARRAY_NORMAL] is PackedVector3Array):
			out = []
	_arrays[key] = out
	return out


## Copies a model's static mesh into a kit, moved by xf.
func append_to(kit: MeshKit, model_id: String, params: Dictionary, size: Vector3, xf: Transform3D) -> void:
	var arrays: Array = arrays_of(model_id, params, size)
	if arrays.is_empty():
		return
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = PackedColorArray()
	if arrays[Mesh.ARRAY_COLOR] != null:
		c = arrays[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		idx = arrays[Mesh.ARRAY_INDEX]
	var start: int = kit.size()
	var nb: Basis = xf.basis.inverse().transposed()
	var count: int = idx.size() if idx.size() > 0 else v.size()
	for i: int in count:
		var j: int = idx[i] if idx.size() > 0 else i
		kit.verts.append(xf * v[j])
		kit.norms.append((nb * n[j]).normalized() if j < n.size() else Vector3.UP)
		kit.cols.append(c[j] if j < c.size() else Color.WHITE)
	# Keep the winding: a mirrored transform would flip it.
	if xf.basis.determinant() < 0.0:
		var i: int = start
		while i + 2 < kit.verts.size():
			var tv: Vector3 = kit.verts[i + 1]
			kit.verts[i + 1] = kit.verts[i + 2]
			kit.verts[i + 2] = tv
			var tn: Vector3 = kit.norms[i + 1]
			kit.norms[i + 1] = kit.norms[i + 2]
			kit.norms[i + 2] = tn
			var tc: Color = kit.cols[i + 1]
			kit.cols[i + 1] = kit.cols[i + 2]
			kit.cols[i + 2] = tc
			i += 3


func _key(model_id: String, params: Dictionary, _size: Vector3) -> String:
	return "%s|%s" % [model_id, JSON.stringify(params, "", true)]
