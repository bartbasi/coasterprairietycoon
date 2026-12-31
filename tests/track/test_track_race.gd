# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The go-kart race (DESIGN 9.5, ROSTER 4): karts line up on a grid past the
## station, start together, run their laps through the station and stop
## there after the last one, each with its place.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const KARTS: Array = ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_small_r", "curve_small_l", "straight",
	"curve_tight_r", "straight", "straight", "curve_medium_l", "curve_small_r", "straight", "straight", "straight", "straight"]


## Four karts. The ride store's part is done by hand here: each kart that
## stands in the station drives on to the grid, and when three wait there the
## fourth starts the race from the station.
##
## The grid: each kart is 2.5 m long and keeps an 8 m gap, so the first waits
## 3 x (2.5 + 8) = 31.5 m past the stop point (the station's 24 m less 1 m)
## and 1 m more, at 23 + 31.5 + 1 = 55.5 m; the others at 45 and 34.5, and
## the last in the station at the stop, 23 m.
## They start together: the gap ahead of each opens as soon as the kart in
## front moves. With no room to pass, they finish in grid order, 1 to 4,
## after 3 laps: two runs through the station and a stop on the third.
func test_karts_line_up_start_together_and_finish_in_places() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 20, 40, 0, KARTS, true, true, "go_karts")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	assert_true(p.execute(TrackArea.track_trains(r.id, 4, r.track.cars)).ok, "four karts")
	var t: TrackRide = r.track
	assert_true(t.race, "karts race")
	assert_eq(t.trains.size(), 4)
	assert_near(t.grid_point(), 55.5, 0.001, "the head of the grid")
	var order: PackedInt32Array = _line_up(t)
	assert_eq(order.size(), 4, "three on the grid and one in the station")
	if order.size() != 4:
		return
	for i: int in 3:
		assert_near(t.trains[order[i]].front, 55.5 - 10.5 * i, 0.05, "grid place %d" % (i + 1))
	assert_near(t.trains[order[3]].front, t.stop_point(), 0.001, "the last in the station")
	var moving: int = _race(t, 3, order[3])
	assert_true(moving >= 0 and moving <= 60, "all four rolling within 3 s of the start (%d ticks)" % moving)
	for i: int in order.size():
		assert_eq(t.place(order[i]), i + 1, "grid place %d finishes place %d" % [i + 1, i + 1])


## A short loop holds fewer karts in a race than it would without one: the
## grid must fit between the station and the end of the loop. Here the loop
## is L m long. Without a race, floor(L / 10.5) karts fit with their gaps.
## For the race the head of the grid, 23 + (n - 1) x 10.5 + 1 m along,
## must stay a meter short of L, so n is at most
## floor((L - 1 - 23 - 1) / 10.5) + 1. With that many the karts line up,
## start and finish, each in its place. The loop is closed by the shortest
## way home (Close's plain search), so it stays short: a longer way, as a
## gentle way home may be, would hold more karts than the type allows (12),
## and the type, not the grid, would be the limit.
func test_a_short_loop_holds_only_the_karts_its_grid_fits() -> void:
	var p: Park = Fx.park(96)
	var r: Ride = Fx.layout(p, 20, 40, 0, ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_medium_r",
		"straight", "straight", "straight"], true, false, "go_karts")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	var t: TrackRide = r.track
	var span: float = t.train_length() + t.spacing
	var fits: int = mini(floori(t.length() / span), floori((t.length() - 25.0) / span) + 1)
	assert_true(fits < floori(t.length() / span), "the grid is the limit on this loop (L %.1f m)" % t.length())
	assert_eq(t.max_trains(), fits, "as many karts as the grid holds")
	assert_false(p.execute(TrackArea.track_trains(r.id, fits + 1, t.cars)).ok, "no more")
	assert_true(p.execute(TrackArea.track_trains(r.id, fits, t.cars)).ok, "that many")
	var order: PackedInt32Array = _line_up(t)
	assert_eq(order.size(), fits, "all on the grid and one in the station")
	if order.size() != fits:
		return
	assert_true(_race(t, 2, order[fits - 1]) >= 0, "they start")
	for i: int in order.size():
		assert_eq(t.place(order[i]), i + 1, "place %d" % (i + 1))


## Does the ride store's part by hand: each kart that stands in the station
## drives on to the grid until all but one wait there. The grid order, then
## the kart in the station; empty when they never line up.
func _line_up(t: TrackRide) -> PackedInt32Array:
	var order: PackedInt32Array = PackedInt32Array()
	for tick: int in 20 * 600:
		t.step()
		var k: int = t.train_in_station()
		if k < 0:
			continue
		var waiting: int = 0
		for j: int in t.trains.size():
			if t.on_grid(j):
				waiting += 1
		if waiting == t.trains.size() - 1:
			order.append(k)
			return order
		if t.can_dispatch(k):
			t.dispatch_to_grid(k)
			order.append(k)
	return PackedInt32Array()


## Starts the race from home and runs it until every kart has its place,
## checking each runs the laps. A kart home after the finish goes back to
## the grid, as the ride store does, so the ones behind get into the station.
## Returns the tick by which all were rolling, or -1.
func _race(t: TrackRide, laps: int, home: int) -> int:
	var at_start: PackedFloat64Array = PackedFloat64Array()
	var wraps: PackedInt32Array = PackedInt32Array()
	for tr: TrackTrain in t.trains:
		at_start.append(tr.front)
		wraps.append(0)
	t.start_race(laps, home)
	var moving: int = -1
	var done: bool = false
	for n: int in range(1, 20 * 900):
		var before: PackedFloat64Array = PackedFloat64Array()
		for tr: TrackTrain in t.trains:
			before.append(tr.front)
		t.step()
		var back: int = t.train_in_station()
		if back >= 0 and t.place(back) > 0 and t.can_dispatch(back):
			t.dispatch_to_grid(back)
		var all_moved: bool = true
		done = true
		for j: int in t.trains.size():
			if t.trains[j].front < before[j] - 1.0:
				wraps[j] += 1
			all_moved = all_moved and (wraps[j] > 0 or t.trains[j].front - at_start[j] > 0.5)
			done = done and t.place(j) > 0
		if moving < 0 and all_moved:
			moving = n
		if done:
			break
	assert_true(done, "every kart finished")
	assert_eq(t.hazard, TrackRide.Hazard.NONE, "no fault")
	for j: int in t.trains.size():
		assert_eq(wraps[j], laps, "kart %d ran %d laps" % [j, laps])
	return moving


## A new go-kart track races 3 laps (ROSTER 4), and the setting goes 1 to 8.
func test_a_new_kart_track_races_three_laps() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 10, 30, 0, 1, 6, "go_karts")
	assert_eq(p.rides.ride(id).laps, 3, "3 laps to start with")
	var coaster: int = Fx.start(p, 10, 40, 0, 1, 6, "looping_coaster")
	assert_eq(p.rides.ride(coaster).laps, 1, "a coaster still runs 1")


## The race fields of a kart save and load; old saves without them load
## with none.
func test_race_fields_save_and_load() -> void:
	var tr: TrackTrain = TrackTrain.new()
	tr.grid = true
	tr.laps_left = 2
	tr.place = 3
	var d: Dictionary = JSON.parse_string(JSON.stringify(tr.to_dict()))
	var back: TrackTrain = TrackTrain.new()
	assert_true(back.from_dict(d, 100.0), "loads")
	assert_true(back.grid)
	assert_eq(back.laps_left, 2)
	assert_eq(back.place, 3)
	var plain: Dictionary = TrackTrain.new().to_dict()
	assert_false(plain.has("grid") or plain.has("laps_left") or plain.has("place"), "other rides save as before")
	d["laps_left"] = 99
	var bad: TrackTrain = TrackTrain.new()
	assert_true(bad.from_dict(d, 100.0), "the rest loads")
	assert_eq(bad.laps_left, 0, "a tampered lap count is refused")
