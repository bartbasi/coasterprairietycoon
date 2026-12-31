# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Graphics setting and the fitted shadow range (src/render/view_quality.gd):
## High and Low hold, Auto steps down once when frames stay slow and never
## flips back, long frames do not count, and the camera keeps room for the sky
## while fireworks are up.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const ViewQuality = preload("res://src/render/view_quality.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	park = Fx.park(64)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.set_quality(ViewQuality.Level.AUTO)
	view.queue_free()
	view.free()


## Feeds the quality node frames of the same length for some seconds.
func _frames(ms: float, seconds: float) -> void:
	var n: int = int(seconds * 1000.0 / ms)
	for i: int in n:
		view.quality.update(ms / 1000.0, false)


func test_high_and_low_hold() -> void:
	view.set_quality(ViewQuality.Level.LOW)
	assert_true(view.quality.low, "low is low")
	_frames(16.0, 12.0)
	assert_true(view.quality.low, "fast frames do not raise Low")
	view.set_quality(ViewQuality.Level.HIGH)
	assert_false(view.quality.low, "high is high")
	_frames(40.0, 12.0)
	assert_false(view.quality.low, "slow frames do not lower High")
	assert_false(view.quality.stepped_down)


func test_auto_steps_down_once() -> void:
	view.set_quality(ViewQuality.Level.AUTO)
	# This test machine is a desktop, so Auto starts high.
	assert_false(view.quality.low, "auto starts high on a desktop")
	_frames(16.0, 12.0)
	assert_false(view.quality.low, "fast frames keep it high")
	_frames(40.0, ViewQuality.SETTLE_S + ViewQuality.SLOW_S + 2.0)
	assert_true(view.quality.low, "slow frames step down")
	assert_true(view.quality.stepped_down)
	_frames(8.0, 30.0)
	assert_true(view.quality.low, "it never steps back up by itself")
	view.set_quality(ViewQuality.Level.AUTO)
	assert_false(view.quality.low, "picking Auto again starts over")


func test_short_slow_spells_and_long_frames_do_not_count() -> void:
	view.set_quality(ViewQuality.Level.AUTO)
	_frames(16.0, 5.0)
	_frames(40.0, ViewQuality.SLOW_S - 2.0)
	_frames(16.0, 3.0)
	_frames(40.0, ViewQuality.SLOW_S - 2.0)
	assert_false(view.quality.low, "two short slow spells")
	# A load or a pause: one long frame starts the count over.
	view.quality.update(0.8, false)
	_frames(40.0, ViewQuality.SETTLE_S - 0.5)
	assert_false(view.quality.low, "settling after a long frame")


func test_low_halves_the_sparks() -> void:
	view.fireworks.setup()
	view.set_quality(ViewQuality.Level.LOW)
	for i: int in 4:
		view.fireworks.launch("peony", Color.RED, Color.GOLD, Vector3(40, 30, 40), 9.0, 11 + i, 0)
	view.fireworks.set_time(3.0, 1.0)
	var low_live: int = view.fireworks.live_sparks()
	view.set_quality(ViewQuality.Level.HIGH)
	view.fireworks.setup()
	for i: int in 4:
		view.fireworks.launch("peony", Color.RED, Color.GOLD, Vector3(40, 30, 40), 9.0, 11 + i, 0)
	view.fireworks.set_time(3.0, 1.0)
	var high_live: int = view.fireworks.live_sparks()
	assert_true(high_live > 0, "sparks fly")
	assert_true(low_live < high_live * 0.6, "Low draws about half (%d of %d)" % [low_live, high_live])


func test_shadow_range_fits_the_view_and_the_sky() -> void:
	var rig: CameraRig = view.camera()
	rig.set_zoom(24.0)
	view.update_view(0.0, [], 1.0 / 60.0)
	var sun: DirectionalLight3D = view.lighting.sun
	assert_near(sun.directional_shadow_max_distance, rig.shadow_reach, 0.01, "the sun reaches as far as the rig says")
	assert_true(rig.shadow_reach < CameraRig.DISTANCE + 300.0, "the reach hugs the ground on screen (%.0f)" % rig.shadow_reach)
	var near_ground: float = rig.camera().near
	var high: float = rig.top_y
	view.fireworks.setup()
	view.fireworks.launch("peony", Color.RED, Color.GOLD, Vector3(40, 60, 40), 17.0, 5, 0)
	view.fireworks.set_time(1.0, 1.0)
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_true(rig.top_y >= ViewQuality.SKY_ROOM, "room for the shells (%.0f m)" % rig.top_y)
	assert_true(rig.camera().near < near_ground, "the near plane moves back for the sky")
	# A minute later (update_view would set the clock from the park's tick).
	view.fireworks.set_time(60.0, 1.0)
	view.quality.update(1.0 / 60.0, false)
	assert_eq(rig.top_y, high, "and comes back when the sky is clear")
	assert_near(rig.camera().near, near_ground, 0.01)


## Grass tufts (lawn and wild) in the ground cover, all blocks.
func _tufts() -> int:
	var n: int = 0
	for block: Node in view.terrain.cover_root().get_children():
		if not block.name.begins_with("Cover_") or block.is_queued_for_deletion():
			continue
		for mmi: Node in block.get_children():
			var mm: MultiMesh = (mmi as MultiMeshInstance3D).multimesh
			if mm.mesh == view.terrain._cover_meshes[0] or mm.mesh == view.terrain._cover_meshes[1]:
				n += mm.instance_count
	return n


func test_low_halves_the_tufts_and_cover_draws_in_blocks() -> void:
	view.terrain.finish_pending()
	view.set_quality(ViewQuality.Level.HIGH)
	var high: int = _tufts()
	assert_true(high > 100, "tufts grow (%d)" % high)
	# A 64 tile map is 4 by 4 world chunks, in blocks of COVER_BLOCK.
	var per: int = ceili(4.0 / float(view.terrain.COVER_BLOCK))
	assert_eq(view.terrain._cover.size(), per * per, "one node per cover block")
	view.set_quality(ViewQuality.Level.LOW)
	var low: int = _tufts()
	assert_true(absi(low * 2 - high) <= 8, "Low keeps half (%d of %d)" % [low, high])
	view.set_quality(ViewQuality.Level.HIGH)
	assert_eq(_tufts(), high, "and all come back")
