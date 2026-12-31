# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A bin shows how full it is: nearly full, full, and plain again once a
## handyman empties it (PathView._bins_step(), props.gd "fill"). The park
## raises no event for it, so the view checks a few bins a frame and redraws
## a few changed ones a frame. Only the near look changes.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const PathView = preload("res://src/render/path_view.gd")
const ModelCache = preload("res://src/render/model_cache.gd")

var park: Park
var view: ParkView
var bins: Array[PathNode] = []


func before_each() -> void:
	park = Fx.park(64, 4)
	bins = []
	for y: int in [10, 12, 14, 40]:
		var list: Array = []
		for x: int in range(6, 44):
			list.append(WorldArea.ground_tile(park.world, Vector2i(x, y)))
		assert_true(park.execute(WorldArea.path_place(list, PathNode.KIND_PATH, "paved")).ok, "a path row")
		for x: int in range(6, 44, 3):
			var n: PathNode = park.world.paths.nodes_at(Vector2i(x, y))[0]
			assert_true(park.execute(WorldArea.item_place(n.id, 0, "litter_bin")).ok, "a bin")
			bins.append(n)
		var lamp: PathNode = park.world.paths.nodes_at(Vector2i(7, y))[0]
		park.execute(WorldArea.item_place(lamp.id, 0, "bench"))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	_frames(2)


func after_each() -> void:
	view.queue_free()
	view.free()


func _frames(n: int) -> void:
	for f: int in n:
		view.update_view(0.0, park.events.drain(), 0.016)


## Enough frames for every bin to be looked at and every change redrawn.
func _settle() -> void:
	_frames(ceili(float(bins.size()) / PathView.BIN_CHECKS) + ceili(float(bins.size()) / PathView.BIN_REDRAWS) + 2)


## The fill step the drawn piece of n shows on edge 0, and its kits.
func _drawn(n: PathNode) -> Array:
	var held: Array = view.paths._piece_cache.get(n.id, [])
	assert_false(held.is_empty(), "the piece is drawn")
	return [int(((held[0] as Array)[11] as PackedByteArray)[0]), held[1]]


func _verts(kits: Array, k: int) -> int:
	return (kits[k] as MeshKit).verts.size()


func test_a_filling_and_an_emptied_bin_are_drawn_as_they_are() -> void:
	var n: PathNode = bins[5]
	var plain: Array = _drawn(n)
	assert_eq(plain[0], 0, "an empty bin")
	var counts: Array[int] = [_verts(plain[1], 4)]
	var fills: Array[int] = [PathView.BIN_NEARLY, PathNode.BIN_SIZE]
	for step: int in [1, 2]:
		n.item_fill[0] = fills[step - 1]
		_settle()
		var now: Array = _drawn(n)
		assert_eq(now[0], step, "step %d drawn" % step)
		counts.append(_verts(now[1], 4))
		# The middle, far and shadow copies stay those of the plain bin.
		for k: int in [5, 6, 9]:
			assert_eq(_verts(now[1], k), _verts(plain[1], k), "step %d keeps copy %d" % [step, k])
		assert_true(view.paths.drawn_current(), "step %d: every piece drawn as it is now" % step)
	assert_true(counts[1] > counts[0] and counts[2] > counts[0] and counts[1] != counts[2], "each step its own rubbish: %s" % [counts])
	# A handyman empties it.
	n.item_fill[0] = 0
	_settle()
	var emptied: Array = _drawn(n)
	assert_eq(emptied[0], 0, "emptied")
	assert_eq(_verts(emptied[1], 4), counts[0], "plain again")
	# A full bin that breaks shows the broken look, not the rubbish.
	n.item_fill[0] = PathNode.BIN_SIZE
	_settle()
	assert_true(park.world.break_item(n.id, 0), "it breaks")
	_frames(1)
	assert_eq(_drawn(n)[0], 0, "a broken bin shows no fill")
	assert_true(view.paths.drawn_current(), "broken: every piece drawn as it is now")


func test_many_bins_filling_at_once_are_spread_over_frames() -> void:
	for n: PathNode in bins:
		n.item_fill[0] = PathNode.BIN_SIZE
	var before: int = view.paths.bins_redrawn
	var frames: int = 0
	var most_layers: int = 0
	while view.paths.bins_redrawn - before < bins.size() and frames < 1000:
		var at: int = view.paths.bins_redrawn
		_frames(1)
		frames += 1
		assert_true(view.paths.bins_redrawn - at <= PathView.BIN_REDRAWS, "a few each frame")
		if view.paths._merge_job != null:
			view.paths._merge_job_wait()
		for m: Variant in view.paths._merged.values():
			most_layers = maxi(most_layers, (m.layers as Array).size())
	assert_true(most_layers <= PathView.BIN_LAYERS, "bins leave room for edits: %d layers" % most_layers)
	assert_eq(view.paths.bins_redrawn - before, bins.size(), "every bin redrawn once")
	for n: PathNode in bins:
		assert_eq(_drawn(n)[0], 2, "full")
	assert_true(view.paths.drawn_current(), "every piece drawn as it is now")
	# Joined again once the chunks are quiet: still full.
	view.paths.merge_now()
	for n: PathNode in bins:
		assert_eq(_drawn(n)[0], 2, "full after the join")


func test_the_full_bin_model_is_bigger_by_shape() -> void:
	var cache: ModelCache = view.paths.models
	var heights: Array[float] = []
	var widths: Array[float] = []
	for f: int in 3:
		var params: Dictionary = park.defs.scenery_item("litter_bin").model_params.duplicate()
		if f > 0:
			params["fill"] = f
		var m: ModelResult = cache.get_model("litter_bin", params, Vector3.ONE)
		assert_true(m != null and m.mesh != null, "fill %d builds" % f)
		var box: AABB = m.mesh.get_aabb()
		heights.append(box.end.y)
		widths.append(box.size.x)
	assert_true(heights[1] > heights[0] + 0.2, "nearly full stands taller: %s" % [heights])
	assert_true(heights[2] > heights[0] + 0.4, "full stands taller still: %s" % [heights])
	assert_true(widths[2] > widths[0] + 0.5 and widths[2] > widths[1] + 0.3, "a bag beside a full bin: %s" % [widths])
