# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Drop and launch towers (ride_view.gd drop_height(), launch_height()):
## heights start and end at the bottom, reach the top, never jump, and the
## drop falls fast enough to feel like falling.

const RideView: GDScript = preload("res://src/render/ride_view.gd")
const STEP: float = 1.0 / 60.0


func _curve(drop: bool, run_s: float, amount_m: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var s: float = 0.0
	while s <= run_s:
		out.append(RideView.drop_height(s, run_s, amount_m) if drop else RideView.launch_height(s, run_s, amount_m))
		s += STEP
	return out


func test_the_drop_climbs_waits_falls_and_brakes() -> void:
	var amount: float = 50.0
	var h: PackedFloat32Array = _curve(true, 80.0, amount)
	assert_near(h[0], 0.0, 0.001, "starts at the bottom")
	assert_near(h[h.size() - 1], 0.0, 0.001, "ends at the bottom")
	var top: float = 0.0
	var fastest: float = 0.0
	for i: int in range(1, h.size()):
		top = maxf(top, h[i])
		var v: float = (h[i - 1] - h[i]) * amount / STEP
		fastest = maxf(fastest, v)
		assert_true(absf(h[i] - h[i - 1]) * amount < 0.6, "no jump at %d" % i)
	assert_near(top, 1.0, 0.001, "reaches the top")
	assert_true(fastest > 20.0, "falls fast (%.1f m/s)" % fastest)
	# The climb is slow.
	var climb: float = 0.0
	for i: int in range(1, int(30.0 / STEP)):
		climb = maxf(climb, (h[i] - h[i - 1]) * amount / STEP)
	assert_true(climb < 3.0, "climbs slowly (%.1f m/s)" % climb)


func test_the_launch_fires_bounces_and_settles() -> void:
	var amount: float = 50.0
	var h: PackedFloat32Array = _curve(false, 30.0, amount)
	assert_near(h[0], 0.0, 0.001, "starts at the bottom")
	assert_near(h[h.size() - 1], 0.0, 0.001, "ends at the bottom")
	var top_at: int = 0
	for i: int in range(1, h.size()):
		if h[i] > h[top_at]:
			top_at = i
		assert_true(absf(h[i] - h[i - 1]) * amount < 1.0, "no jump at %d" % i)
	assert_near(h[top_at], 1.0, 0.01, "reaches the top")
	assert_true(float(top_at) * STEP < 4.5, "fired up quickly")
	# It bounces: goes down and up again after the top.
	var low: float = 1.0
	var rise: bool = false
	for i: int in range(top_at + 1, int(20.0 / STEP)):
		low = minf(low, h[i])
		if h[i] > low + 0.1:
			rise = true
	assert_true(rise, "bounces")


## The drop keeps time with the sounds (audio_director.gd): the climb is
## done when the motor stops, the car waits in the quiet, and it falls the
## moment the drop sound plays.
func test_both_towers_fall_with_the_drop_sound() -> void:
	var run: float = 80.0
	var top: float = run * RideView.TOWER_TOP_AT
	var drop: float = run * RideView.TOWER_DROP_AT
	assert_near(RideView.drop_height(top, run, 50.0), 1.0, 0.001, "at the top when the motor stops")
	assert_near(RideView.drop_height(drop - 0.05, run, 50.0), 1.0, 0.001, "waits in the quiet")
	assert_true(RideView.drop_height(drop + 1.0, run, 50.0) < 0.93, "falling a second after the sound")
	var still: float = RideView.launch_height(drop - 0.05, run, 50.0)
	assert_near(RideView.launch_height(drop - 1.0, run, 50.0), still, 0.01, "the launch tower holds still in the quiet")
	assert_true(RideView.launch_height(drop + 1.0, run, 50.0) < still - 0.05, "and drops with the sound")


func test_a_phase_lets_two_towers_take_turns() -> void:
	var run: float = 60.0
	var amount: float = 40.0
	var both_up: int = 0
	var lone_top: float = 0.0
	var s: float = 0.0
	while s <= run + STEP * 0.5:
		for launch: bool in [false, true]:
			var a: float = RideView.phased_launch(s, run, amount, 0.0) if launch else RideView.phased_drop(s, run, amount, 0.0)
			var plain: float = RideView.launch_height(s, run, amount) if launch else RideView.drop_height(s, run, amount)
			assert_eq(a, plain, "phase 0 is the picture of today")
			var b: float = RideView.phased_launch(s, run, amount, 0.5) if launch else RideView.phased_drop(s, run, amount, 0.5)
			if not launch:
				if a > 0.999 and b > 0.999:
					both_up += 1
				lone_top = maxf(lone_top, b)
		s += STEP
	assert_eq(both_up, 0, "never both at the top")
	assert_near(lone_top, 1.0, 0.001, "the later tower still climbs all the way")
	for launch: bool in [false, true]:
		var end: float = RideView.phased_launch(run, run, amount, 0.5) if launch else RideView.phased_drop(run, run, amount, 0.5)
		assert_near(end, 0.0, 0.001, "down at the platform when the run ends")
		var first: float = RideView.phased_launch(1.0, run, amount, 0.5) if launch else RideView.phased_drop(1.0, run, amount, 0.5)
		assert_eq(first, 0.0, "waits at the bottom first")
