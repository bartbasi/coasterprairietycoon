# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## What the coaster extras look like (FEATURES F27, src/render/coaster_extras.gd):
## the track lights are bulbs along both rails, one mesh a ride, they appear
## and go with the extra, burn steady with Reduce motion, and the chase runs
## behind a train by night.

const Looks = preload("res://src/models/trains/registry.gd")
const CoasterExtras = preload("res://src/render/coaster_extras.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")



## A hill and the way home (the layout the brake fault tests use), with an
## on-ride photo piece when photo is set.
func _ride(p: Park, photo: bool = false) -> Ride:
	var ids: Array = Fx.hill(2)
	if photo:
		ids.append("straight:photo")
	return Fx.layout(p, 10, 10, 0, ids, true, false)


func after_each() -> void:
	ModelStyle.set_motion(1.0)
	ModelStyle.set_night(0.0)


func _bulbs(node: Node3D) -> MultiMeshInstance3D:
	for c: Node in node.get_children():
		if c.name == "TrackBulbs":
			return c as MultiMeshInstance3D
	return null


func test_track_lights_come_and_go_with_the_extra() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _ride(p)
	assert_not_null(r, "a layout")
	if r == null:
		return
	var look: Dictionary = Looks.resolve(r.def)
	var ext: CoasterExtras = CoasterExtras.new()
	var node: Node3D = Node3D.new()
	ext.update_ride(r.id, r, look, false, 0.0, 0.0, node)
	assert_null(_bulbs(node), "no extra, no bulbs")
	r.extras |= RideStore.extra_bit("track_lights")
	ext.update_ride(r.id, r, look, false, 0.0, 0.0, node)
	var b: MultiMeshInstance3D = _bulbs(node)
	assert_not_null(b, "bulbs with the extra")
	if b == null:
		return
	var count: int = b.multimesh.instance_count
	var most: int = ceili(r.track.length() / CoasterExtras.BULB_STEP) * 2 + 2 * r.track.segments.size()
	assert_true(count > 20 and count <= most, "bulbs along both rails: %d of at most %d" % [count, most])
	@warning_ignore("integer_division")
	var tris: int = b.multimesh.mesh.get_faces().size() / 3
	assert_eq(tris, 8, "eight triangles a bulb")
	assert_true(b.visible)
	ext.update_ride(r.id, r, look, true, 0.0, 0.0, node)
	assert_false(b.visible, "nothing drawn far out")
	r.extras = 0
	ext.update_ride(r.id, r, look, false, 0.0, 0.0, node)
	assert_true(b.is_queued_for_deletion(), "the extra is gone, so are the bulbs")
	ext.drop(r.id)




## By day every bulb burns low; by night with Reduce motion on every bulb
## burns steady; by night otherwise a train lights the bulbs behind it.
func test_the_chase_runs_behind_the_train() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _ride(p)
	if r == null:
		fail("layout")
		return
	r.extras |= RideStore.extra_bit("track_lights")
	var look: Dictionary = Looks.resolve(r.def)
	var ext: CoasterExtras = CoasterExtras.new()
	var node: Node3D = Node3D.new()
	ModelStyle.set_night(0.0)
	ext.end_frame(0.0)
	ext.update_ride(r.id, r, look, false, 0.0, 0.0, node)
	var b: MultiMeshInstance3D = _bulbs(node)
	assert_not_null(b)
	if b == null:
		return
	for a: float in ext.lit(r.id):
		assert_near(a, CoasterExtras.DAY_LIT, 0.01, "low by day")
	ModelStyle.set_night(1.0)
	ModelStyle.set_motion(0.0)
	ext.end_frame(0.0)
	ext.update_ride(r.id, r, look, false, 0.0, 0.0, node)
	for a2: float in ext.lit(r.id):
		assert_near(a2, CoasterExtras.STEADY_LIT, 0.01, "steady with Reduce motion")
	ModelStyle.set_motion(1.0)
	ext.end_frame(0.0)
	var train: TrackTrain = r.track.trains[0]
	train.front = 60.0
	train.phase = TrackTrain.Phase.RUN
	ext.update_ride(r.id, r, look, false, 0.0, 0.0, node)
	var lit: PackedFloat32Array = ext.lit(r.id)
	var bright: int = 0
	var base: int = 0
	for a3: float in lit:
		if a3 > 0.95:
			bright += 1
		if absf(a3 - CoasterExtras.NIGHT_BASE) < 0.01:
			base += 1
	@warning_ignore("integer_division")
	var half: int = lit.size() / 2
	assert_true(bright > 0 and bright < half, "the train lights some of the bulbs: %d of %d" % [bright, lit.size()])
	assert_true(base > 0, "the rest burn at the night base")
	ext.drop(r.id)


## The better ride camera: a flash by the photo piece when a train's nose
## passes it, only with the extra and a photo piece.
func test_the_photo_flash_fires_as_a_train_passes() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _ride(p, true)
	if r == null:
		fail("layout with a photo piece")
		return
	var look: Dictionary = Looks.resolve(r.def)
	var ext: CoasterExtras = CoasterExtras.new()
	var node: Node3D = Node3D.new()
	ext.update_ride(r.id, r, look, false, 0.0, 0.0, node)
	assert_null(node.get_node_or_null("PhotoFlash"), "no flash without the extra")
	assert_true(RideStore.has_photo_piece(r))
	r.extras |= RideStore.extra_bit("photo_plus")
	ext.update_ride(r.id, r, look, false, 0.0, 0.0, node)
	var flash: MeshInstance3D = node.get_node_or_null("PhotoFlash") as MeshInstance3D
	assert_not_null(flash, "a flash with the extra")
	if flash == null:
		return
	assert_false(flash.visible, "dark until a train passes")
	var at: float = 0.0
	for i: int in r.track.segments.size():
		if r.track.segments[i].flags & TrackSegment.FLAG_PHOTO != 0:
			at = r.track.segment_start(i) + r.track.segments[i].length * 0.5
	var train: TrackTrain = r.track.trains[0]
	train.phase = TrackTrain.Phase.RUN
	train.front = at - 3.0
	ext.update_ride(r.id, r, look, false, 1.0, 0.0, node)
	assert_false(flash.visible, "not yet")
	train.front = at + 1.0
	ext.update_ride(r.id, r, look, false, 1.1, 0.0, node)
	assert_true(flash.visible, "flash as the nose passes")
	ext.update_ride(r.id, r, look, false, 2.0, 0.0, node)
	assert_false(flash.visible, "and gone a moment later")
	ext.drop(r.id)
