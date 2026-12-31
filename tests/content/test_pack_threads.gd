# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Worker threads that ask Lazy for the same ride pack get one script, a model built on
## a worker waits for its pack, and an unknown id or key fails safely.
## (test_pack_warm.gd: the warm up.)


func after_each() -> void:
	Lazy.finish()


func _pack_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	for key: StringName in Lazy.PATHS:
		if String(key).begins_with("pack_"):
			keys.append(key)
	return keys


func test_an_unknown_id_or_key_fails_safely() -> void:
	var style: ModelStyle = ModelStyle.new()
	assert_null(RideModels.build("no_such_ride", {}, style))
	assert_null(Lazy.pack(&"no_such_pack"))
	assert_null(Lazy.pack(&"shell"), "only ride packs come through pack()")
	assert_null(Lazy.pack(&""))
	Lazy.request_pack(&"shell")
	Lazy.request_pack(&"no_such_pack")
	RideModels.warm(["no_such_ride", "carousel", 7])


## Waits for a worker task the way the game does (ModelCache.wait_task): a worker that
## builds a mesh asks the rendering server, and the main thread must run its queue.
func _wait_pumping(task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		RenderingServer.force_sync()
		OS.delay_msec(1)
	WorkerThreadPool.wait_for_task_completion(task)


func _ask(key: StringName, out: Array[GDScript], at: int) -> void:
	out[at] = Lazy.pack(key)


func test_threads_that_ask_for_the_same_pack_get_one_script() -> void:
	var results: Array[GDScript] = []
	results.resize(8)
	var tasks: Array[int] = []
	for i: int in 6:
		tasks.append(WorkerThreadPool.add_task(_ask.bind(&"pack_j", results, i)))
	# The main thread asks too, for the same pack and for another one.
	results[6] = Lazy.pack(&"pack_j")
	results[7] = Lazy.pack(&"pack_i")
	for t: int in tasks:
		_wait_pumping(t)
	for i: int in 7:
		assert_not_null(results[i], "thread %d got the pack" % i)
		assert_true(results[i] == results[0], "thread %d got the same script" % i)
	assert_not_null(results[7], "another pack came too")
	assert_true(results[7] != results[0], "and it is another script")
	var again: GDScript = Lazy.pack(&"pack_j")
	assert_true(again == results[0], "a later ask gets the same script")


func _build_on_worker(id: String, out: Array[ModelResult], at: int) -> void:
	out[at] = RideModels.build(id, {}, ModelStyle.new())


func test_models_build_on_worker_threads_while_their_pack_loads() -> void:
	var ids: Array[String] = ["frog_hoppers", "busy_bees", "snap_jaws", "gyro_rings"]
	var out: Array[ModelResult] = []
	out.resize(ids.size())
	var tasks: Array[int] = []
	for i: int in ids.size():
		tasks.append(WorkerThreadPool.add_task(_build_on_worker.bind(ids[i], out, i)))
	for t: int in tasks:
		_wait_pumping(t)
	for i: int in ids.size():
		assert_not_null(out[i], "%s built on a worker" % ids[i])
		if out[i] != null:
			assert_true(out[i].mesh != null and out[i].triangles > 0, "%s has a mesh" % ids[i])
