# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Painting the ground (LandArea.paint, the event "land.painted") redraws
## exactly the chunks it touched, built on worker threads so a stroke never
## stops the game, and its undo redraws them again.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TerrainView = preload("res://src/render/terrain_view.gd")
const SAND: int = 2

var park: Park
var view: ParkView


func before_each() -> void:
	park = Fx.park(96)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.queue_free()
	view.free()


## Instance ids of the ground chunk nodes, by render chunk.
func _chunk_ids() -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	var chunks: Dictionary[Vector2i, Node3D] = view.terrain.get("_chunks")
	for rc: Vector2i in chunks:
		out[rc] = chunks[rc].get_instance_id()
	return out


## Runs a command, hands its events to the view, then puts up what the
## workers built. Returns the chunks that were redrawn.
func _paint(command: Dictionary) -> Array[Vector2i]:
	var before: Dictionary[Vector2i, int] = _chunk_ids()
	var r: CommandResult = park.execute(command)
	assert_true(r.ok, "command ran: %s" % r.error)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	view.terrain.finish_chunks()
	var after: Dictionary[Vector2i, int] = _chunk_ids()
	var changed: Array[Vector2i] = []
	for rc: Vector2i in after:
		if before.get(rc, 0) != after[rc]:
			changed.append(rc)
	changed.sort()
	return changed


func test_paint_redraws_only_its_chunk() -> void:
	var redrawn: Array[Vector2i] = _paint(LandArea.paint(Rect2i(5, 5, 3, 1), SAND))
	assert_eq(redrawn, [Vector2i(0, 0)] as Array[Vector2i], "only the chunk painted")
	assert_eq(park.world.paint[5 * 96 + 6], SAND, "the paint is in the world")


func test_paint_on_a_chunk_edge_redraws_both_sides() -> void:
	var edge: int = TerrainView.RENDER_CHUNK - 1
	var redrawn: Array[Vector2i] = _paint(LandArea.paint(Rect2i(edge, 10, 1, 1), SAND))
	assert_eq(redrawn, [Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i], "the chunk and its neighbor, for the blend")


func test_painting_builds_on_workers_and_the_old_ground_stays_meanwhile() -> void:
	var before: Dictionary[Vector2i, int] = _chunk_ids()
	park.execute(LandArea.paint(Rect2i(40, 40, 2, 2), SAND))
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var jobs: Dictionary = view.terrain.get("_chunk_jobs")
	assert_eq(jobs.keys(), [Vector2i(1, 1)], "one chunk building")
	assert_eq(_chunk_ids(), before, "nothing swapped before it is built")
	view.terrain.finish_chunks()
	assert_ne(_chunk_ids()[Vector2i(1, 1)], before[Vector2i(1, 1)], "then it goes up")


func test_undo_redraws_too() -> void:
	var done: CommandResult = park.execute(LandArea.paint(Rect2i(70, 70, 1, 1), SAND))
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	view.terrain.finish_chunks()
	assert_eq(done.inverse.size(), 1, "an undo step")
	var r: CommandResult = park.execute(done.inverse[0] as Dictionary)
	assert_true(r.ok, "undo ran")
	assert_eq(park.world.paint[70 * 96 + 70], 0, "the paint is back")
	var before: Dictionary[Vector2i, int] = _chunk_ids()
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	view.terrain.finish_chunks()
	assert_ne(_chunk_ids()[Vector2i(2, 2)], before[Vector2i(2, 2)], "redrawn after the undo")


func test_no_paint_change_redraws_nothing() -> void:
	park.execute(LandArea.paint(Rect2i(5, 5, 1, 1), SAND))
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	view.terrain.finish_chunks()
	assert_eq(view.terrain.repaint_changed(), [] as Array[Vector2i], "nothing left to redraw")
