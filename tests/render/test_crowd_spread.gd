# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Guests on the same segment at the same ticks are drawn a little apart,
## so their faces never fight for the same depth (torn stripes up close).

const CrowdView = preload("res://src/render/crowd_view.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 3)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.queue_free()
	view.free()


func _add(state: int) -> Guest:
	var g: Guest = Guest.new()
	g.id = park.guests.next_id
	park.guests.next_id += 1
	g.state = state
	g.seg_a = Vector3(80, 12, 120)
	g.seg_b = Vector3(84, 12, 120) if state == Guest.State.WALKING else g.seg_a
	g.seg_t0 = park.clock.tick
	g.seg_t1 = park.clock.tick + 40
	park.guests.by_id[g.id] = g
	park.guests.ids.append(g.id)
	return g


func test_two_guests_on_one_segment_are_drawn_apart() -> void:
	var a: Guest = _add(Guest.State.WALKING)
	var b: Guest = _add(Guest.State.WALKING)
	view.update_view(0.0, [], 0.016)
	var pa: Vector3 = view.crowd.guest_position(a.id, 0.0)
	var pb: Vector3 = view.crowd.guest_position(b.id, 0.0)
	assert_true(pa.distance_to(pb) > 0.05, "drawn apart: %s %s" % [pa, pb])
	var most: float = CrowdView.SPREAD_M * sqrt(2.0) + 0.001
	assert_true(pa.distance_to(a.seg_a) <= most and pb.distance_to(b.seg_a) <= most, "close to where the simulation has them")
	assert_eq(pa.y, a.seg_a.y, "on the same ground height")
	assert_eq(a.seg_a, Vector3(80, 12, 120), "the simulation is not changed")
	# The instances use the same step (crowd_view.gd _check_slot()).
	assert_true(CrowdView.aside_of(a.id, true, int(CrowdView.POSE_WALK)).is_equal_approx(pa - a.seg_a), "same step as the instances")


func test_the_step_aside_is_the_same_on_every_segment() -> void:
	for id: int in [1, 2, 77, 4096, 123457]:
		assert_eq(CrowdView.spread(id), CrowdView.spread(id))
		var s: Vector3 = CrowdView.spread(id)
		assert_true(absf(s.x) <= CrowdView.SPREAD_M and absf(s.z) <= CrowdView.SPREAD_M and s.y == 0.0, "small and flat")


func test_a_seated_guest_stays_on_the_bench() -> void:
	var g: Guest = _add(Guest.State.SITTING)
	view.update_view(0.0, [], 0.016)
	assert_eq(view.crowd.guest_position(g.id, 0.0), g.seg_a)
	assert_eq(CrowdView.aside_of(g.id, true, int(CrowdView.POSE_SIT)), Vector3.ZERO)
