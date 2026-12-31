# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The 3D pictures of track designs (UiThumbs.design_texture()): a card that
## left the screen is dropped from the queue, the worker's build has the
## track, one train and a camera, and memory goes back after 60 pictures.
## That only cards in view ask is checked by design_pictures_view.gd, which
## needs a running tree.

const Looks = preload("res://src/models/trains/registry.gd")

static var _lib: DefLibrary

var holder: Node


func before_each() -> void:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	UiThumbs.last_asked.clear()
	holder = Node.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)


func after_each() -> void:
	holder.free()
	UiThumbs.cache.clear()
	UiThumbs.failed.clear()
	UiThumbs.last_asked.clear()


## The built-in designs, smallest first.
func _designs() -> Array[TrackDesign]:
	var out: Array[TrackDesign] = []
	var ids: Array = _lib.designs.keys()
	ids.sort()
	for id: Variant in ids:
		out.append(_lib.designs[id])
	out.sort_custom(func(a: TrackDesign, b: TrackDesign) -> bool: return a.piece_count() < b.piece_count())
	return out


func test_a_card_that_left_the_screen_is_dropped_from_the_queue() -> void:
	var svc: UiThumbs = UiThumbs.new()
	holder.add_child(svc)
	var designs: Array[TrackDesign] = _designs()
	var key: String = UiThumbs.design_key(designs[0])
	svc.enqueue_design(key, designs[0])
	UiThumbs.last_asked[key] = Engine.get_process_frames() - UiThumbs.STALE_FRAMES - 5
	svc._busy = true
	svc._start_next()
	assert_eq(svc._task, -1, "nothing is built for it")
	assert_false(svc._busy, "the next may start")
	assert_true(svc._queue.is_empty(), "it left the queue")
	# One still in view is built on a worker.
	svc.enqueue_design(key, designs[0])
	UiThumbs.last_asked[key] = Engine.get_process_frames()
	svc._busy = true
	svc._start_next()
	assert_ne(svc._task, -1, "built on a worker")
	while not WorkerThreadPool.is_task_completed(svc._task):
		RenderingServer.force_sync()
		OS.delay_usec(200)
	svc._poll_build()
	assert_true(svc._design_due, "drawn when no finger is down")
	assert_false(svc._built_design.is_empty(), "something to draw")
	svc._built_design = {}


func test_the_build_has_track_a_train_and_a_camera() -> void:
	var designs: Array[TrackDesign] = _designs()
	for d: TrackDesign in [designs[0], designs[designs.size() - 1]]:
		var made: Dictionary = UiThumbs.build_design_picture(d, Looks.resolve_ride(d.ride_def, d.train_look))
		assert_false(made.is_empty(), "%s: built" % d.id)
		assert_true((made["mesh"] as ArrayMesh).get_surface_count() > 0, "%s: track" % d.id)
		assert_eq((made["cars"] as Array).size(), clampi(d.cars, 1, 12), "%s: one train" % d.id)
		assert_true(float(made["size"]) > 1.0, "%s: the view fits" % d.id)
		assert_true(int(made["tris"]) < 40000, "%s: light enough: %d triangles" % [d.id, int(made["tris"])])
		for car: Array in made["cars"]:
			assert_false(MeshKit.kept_lists(car[0] as ArrayMesh).size() == 3, "%s: no lists left on the cars" % d.id)


func test_memory_goes_back_after_60_pictures() -> void:
	var svc: UiThumbs = UiThumbs.new()
	holder.add_child(svc)
	var d: TrackDesign = _designs()[0]
	var look: Dictionary = Looks.resolve_ride(d.ride_def, d.train_look)
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	# One first, so the caches every picture shares are made.
	UiThumbs.build_design_picture(d, look)
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	var resources: float = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	for k: int in 60:
		var made: Dictionary = UiThumbs.build_design_picture(d, look)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = made["mesh"] as ArrayMesh
		holder.add_child(mi)
		mi.free()
		svc._design_started_us = Time.get_ticks_usec()
		svc._design_done("picture %d" % k, image, 0)
	assert_eq(UiThumbs.cache.size(), UiThumbs.MAX_CACHE, "the cache keeps its limit")
	UiThumbs.cache.clear()
	assert_near(Performance.get_monitor(Performance.OBJECT_COUNT), objects, 2.0, "objects back")
	assert_near(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), resources, 2.0, "resources back")
