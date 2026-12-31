# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Builds painted rides and stalls on workers, several hundred times, while
## the main thread builds models of its own, makes and frees meshes, and
## runs the frames. Every build must come back with its paint slots marked.
## Prints the builds, the ones that came back without paint, and the time.
## Headless or windowed:
##     bash scripts/cpu.sh 120 --path . --script res://tests/render/paint_stress.gd -- [builds=400] [keep=0]

const RidePaint = preload("res://src/models/rides/paint.gd")
const StallPaint = preload("res://src/models/stalls/paint.gd")
const ModelCache = preload("res://src/render/model_cache.gd")
const AT_ONCE: int = 4

var builds: int = 400
## keep=0 builds on the workers without kept lists, so the paint reads the
## meshes back from the server there (the old way), for comparison.
var keep: bool = true
var ids: Array[String] = []
var _results: Array = []
var _guard: Mutex = Mutex.new()


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("builds="):
			builds = int(a.substr(7))
		if a == "keep=0":
			keep = false
	for k: Variant in RidePaint.TABLE.keys():
		ids.append(str(k))
	for k: Variant in StallPaint.TABLE.keys():
		ids.append(str(k))
	ids.sort()
	_run.call_deferred()


func _run() -> void:
	var style: ModelStyle = ModelStyle.new()
	var start: int = Time.get_ticks_msec()
	var tasks: Array[int] = []
	var started: int = 0
	var unpainted: PackedStringArray = PackedStringArray()
	var main_builds: int = 0
	var done: int = 0
	while done < builds:
		while tasks.size() < AT_ONCE and started < builds:
			var id: String = ids[started % ids.size()]
			tasks.append(WorkerThreadPool.add_task(_build.bind(id, style)))
			started += 1
		# Main thread work beside the workers: a painted build of its own,
		# meshes made and dropped, and a frame.
		var own: ModelResult = ModelRegistry.build(ids[(main_builds * 7) % ids.size()], {}, style)
		if own == null or not _painted(own):
			unpainted.append("main " + ids[(main_builds * 7) % ids.size()])
		main_builds += 1
		var kit: MeshKit = MeshKit.new()
		kit.box(Transform3D.IDENTITY, Vector3.ONE, Color.WHITE)
		var junk: ArrayMesh = kit.build()
		junk = null
		await process_frame
		for i: int in range(tasks.size() - 1, -1, -1):
			if WorkerThreadPool.is_task_completed(tasks[i]):
				WorkerThreadPool.wait_for_task_completion(tasks[i])
				tasks.remove_at(i)
				done += 1
				if done % 20 == 0:
					print("STRESS progress %d at %.1f s" % [done, (Time.get_ticks_msec() - start) / 1000.0])
	_guard.lock()
	for r: Array in _results:
		if not bool(r[1]):
			unpainted.append(str(r[0]))
	var n: int = _results.size()
	_guard.unlock()
	print("STRESS %d worker builds, %d main builds, %d without paint, %.1f s" % [n, main_builds, unpainted.size(), (Time.get_ticks_msec() - start) / 1000.0])
	if not unpainted.is_empty():
		print("STRESS without paint: ", unpainted.slice(0, 12))
	quit(0 if unpainted.is_empty() else 1)


func _build(id: String, style: ModelStyle) -> void:
	var res: ModelResult = ModelCache.build_off_thread(id, {}, style) if keep else ModelRegistry.build(id, {}, style)
	var ok: bool = res != null and _painted(res)
	_guard.lock()
	_results.append([id, ok])
	_guard.unlock()


## True when the base mesh has painted vertices, read from its kept lists
## when it has them.
static func _painted(res: ModelResult) -> bool:
	if res.mesh == null:
		return false
	var cols: PackedColorArray = PackedColorArray()
	var kept: Array = MeshKit.kept_lists(res.mesh)
	if kept.size() == 3:
		cols = kept[2]
	else:
		var arr: Array = res.mesh.surface_get_arrays(0)
		if arr.size() > Mesh.ARRAY_COLOR and arr[Mesh.ARRAY_COLOR] != null:
			cols = arr[Mesh.ARRAY_COLOR]
	for c: Color in cols:
		if MeshKit.slot_of(c.a) >= 0:
			return true
	return false
