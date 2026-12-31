# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A park opened behind the opening card sets up over frames
## (ParkView.stage_next, settle_step()): hidden until whole, then the same
## park the straight way gives. A frame that comes first finishes it at once.

var park: Park
var views: Array[ParkView] = []


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 3)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	ParkView.stage_next = false
	ParkView.allow_stage = true


func after_each() -> void:
	ParkView.stage_next = false
	ParkView.allow_stage = true
	for v: ParkView in views:
		if is_instance_valid(v):
			v.free()
	views.clear()
	# The ride pack thread the views started ends with the test.
	Lazy.finish()


func _view(staged: bool) -> ParkView:
	var v: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	views.append(v)
	ParkView.stage_next = staged
	v.show_park(park)
	return v


func _settle(v: ParkView) -> int:
	for i: int in 500:
		if v.settle_step(ParkView.SETTLE_MS):
			return i + 1
	fail("never settled")
	return -1


func test_a_staged_park_waits_hidden_then_matches_the_straight_one() -> void:
	var straight: ParkView = _view(false)
	assert_false(straight.settling())
	var staged: ParkView = _view(true)
	assert_false(ParkView.stage_next, "used once")
	assert_true(staged.settling())
	assert_false(staged.visible, "not drawn half made")
	assert_eq(staged.terrain.get_child_count(), 0, "nothing set up yet")
	var calls: int = _settle(staged)
	assert_true(calls > 1, "spread over several calls (%d)" % calls)
	assert_false(staged.settling())
	assert_true(staged.visible)
	assert_eq(staged.terrain.get_child_count(), straight.terrain.get_child_count(), "terrain")
	assert_eq(staged.paths.get_child_count(), straight.paths.get_child_count(), "paths")
	assert_eq(staged.scenery.placed.size(), straight.scenery.placed.size(), "scenery")
	assert_eq(staged.rides._rides.size() + staged.rides._stalls.size(), park.stalls.by_id.size() + _flat_rides(), "every ride and stall made")


func test_a_frame_before_the_end_finishes_it_at_once() -> void:
	var staged: ParkView = _view(true)
	staged.update_view(0.0, [] as Array[Dictionary], 0.016)
	assert_false(staged.settling())
	assert_true(staged.visible)
	assert_true(staged.terrain.get_child_count() > 0)


func test_a_quality_asked_meanwhile_is_put_in_place_after() -> void:
	var staged: ParkView = _view(true)
	staged.set_quality(2)
	_settle(staged)
	assert_eq(staged.quality.level, 2)


func test_outside_the_opening_nothing_is_staged() -> void:
	ParkView.allow_stage = false
	var v: ParkView = _view(true)
	assert_false(v.settling())
	assert_true(v.settle_step(ParkView.SETTLE_MS), "nothing to do")
	assert_true(v.terrain.get_child_count() > 0)


func test_settling_never_changes_the_park() -> void:
	var before: String = SaveStore.state_hash(park)
	var staged: ParkView = _view(true)
	_settle(staged)
	assert_eq(SaveStore.state_hash(park), before)


func _flat_rides() -> int:
	var n: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.track == null:
			n += 1
	return n
