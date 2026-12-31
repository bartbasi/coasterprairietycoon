# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The pinch stops at ZOOM_MIN. A tool that frames a whole finish may go lower,
## down to ZOOM_FLOOR, and a pinch from there never jumps.

var rig: CameraRig


func before_each() -> void:
	rig = CameraRig.new()
	rig.reduce_motion = true


func after_each() -> void:
	rig.free()


func test_the_pinch_stops_at_the_minimum() -> void:
	rig.set_zoom(10.0)
	rig.zoom_by(0.1, Vector2(300, 200))
	assert_eq(rig.zoom_dp, CameraRig.ZOOM_MIN)


func test_set_zoom_stops_at_the_minimum_unless_a_floor_is_given() -> void:
	rig.set_zoom(2.0)
	assert_eq(rig.zoom_dp, CameraRig.ZOOM_MIN)
	rig.set_zoom(10.0)
	rig.set_zoom(2.0, CameraRig.ZOOM_FLOOR)
	assert_eq(rig.zoom_dp, CameraRig.ZOOM_FLOOR, "a framing may go to the floor")
	rig.set_zoom(10.0)
	rig.set_zoom(4.0, CameraRig.ZOOM_FLOOR)
	assert_eq(rig.zoom_dp, 4.0)
	rig.set_zoom(10.0)
	rig.set_zoom(1.0, 0.5)
	assert_eq(rig.zoom_dp, CameraRig.ZOOM_FLOOR, "no floor goes below ZOOM_FLOOR")


func test_a_pinch_from_below_the_minimum_does_not_jump() -> void:
	rig.set_zoom(4.0, CameraRig.ZOOM_FLOOR)
	rig.zoom_by(0.8, Vector2(300, 200))
	assert_eq(rig.zoom_dp, 4.0, "pinching out stays where it is")
	rig.zoom_by(1.1, Vector2(300, 200))
	assert_near(rig.zoom_dp, 4.4, 0.001, "pinching in goes up from where it is")
	rig.zoom_by(3.0, Vector2(300, 200))
	assert_near(rig.zoom_dp, 13.2, 0.001)
	rig.zoom_by(0.01, Vector2(300, 200))
	assert_eq(rig.zoom_dp, CameraRig.ZOOM_MIN, "once above, the minimum holds again")


func test_a_plain_set_zoom_never_lifts_a_low_zoom() -> void:
	rig.set_zoom(4.0, CameraRig.ZOOM_FLOOR)
	rig.set_zoom(3.8)
	assert_eq(rig.zoom_dp, 4.0, "a tool that zooms out a little (bring_span_into_view) stays low and does not jump to 6")
	rig.set_zoom(9.0)
	assert_eq(rig.zoom_dp, 9.0)


func test_the_planes_follow_the_low_zoom() -> void:
	rig.set_zoom(10.0)
	var far_near: float = rig.camera().far
	rig.set_zoom(CameraRig.ZOOM_FLOOR, CameraRig.ZOOM_FLOOR)
	assert_true(rig.camera().far > far_near, "a wider view reaches further")
	assert_true(rig.camera().near >= 1.0 and rig.camera().near < rig.camera().far)
	assert_true(rig.shadow_reach > CameraRig.DISTANCE)
