# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A train that stalls or rolls back on a ride that was just closed, its
## trains still running home (DESIGN 9.13; review 2026-12-29, R22-M1). With
## riders aboard it is breakdown B3 as on an open ride (10.5): the riders are
## helped off and the mechanic's repair leaves the ride Closed (9.11). With
## nobody aboard the trains go back to the station, so a frozen train never
## stands on a closed ride. A park saved stuck by an older build comes right
## by itself after loading.

const HOPPER: String = "junior_coaster_meadow_hopper"
const PARK: String = "s02_brookside_commons"
const LIMIT: int = 40000

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


## Brookside Commons with the design placed near the gate, joined, tested
## and open, run until a train is out on its run with riders aboard.
## Returns [park, ride, train index], or [] when that never happened.
func _riding() -> Array:
	var p: Park = Park.new(_defs(), 1)
	p.scenario.start(p, _defs().scenarios[PARK])
	var d: TrackDesign = _defs().designs[HOPPER]
	var gate: PathNode = p.world.paths.node(p.world.gate_node)
	var best: Dictionary = {}
	for y: int in range(4, p.world.height - 4, 2):
		for x: int in range(4, p.world.width - 4, 2):
			var dist: int = absi(x - gate.tile.x) + absi(y - gate.tile.y)
			if dist > 24 or (not best.is_empty() and dist >= int(best["dist"])):
				continue
			for rot: int in 4:
				var z: int = p.world.tile_low(Vector2i(x, y))
				if p.check(DesignArea.design_place(d.to_dict(), x, y, z, rot)).ok:
					best = {"x": x, "y": y, "z": z, "rot": rot, "dist": dist}
					break
	assert_false(best.is_empty(), "a spot near the gate")
	if best.is_empty():
		return []
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), int(best["x"]), int(best["y"]), int(best["z"]), int(best["rot"])))
	assert_true(placed.ok, "placed: %s" % placed.error)
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	var plan: Dictionary = RideLink.plan_ride(p, r.id)
	assert_true(bool(plan["ok"]), "joined: %s" % str(plan["text"]))
	for c: Dictionary in plan["commands"]:
		assert_true(p.execute(c).ok, "a path of the join")
	p.rides.start_test(p, r, true)
	var n: int = 0
	while n < LIMIT and r.state != Ride.State.OPEN:
		p.tick()
		n += 1
	assert_eq(r.state, Ride.State.OPEN, "open after its test: '%s'" % r.test_fail)
	while n < LIMIT * 3:
		var k: int = _out_with_riders(r)
		if k >= 0:
			return [p, r, k]
		p.tick()
		n += 1
	fail("no train went out with riders")
	return []


## A train out on its run, away from the station, with riders, or -1.
func _out_with_riders(r: Ride) -> int:
	var seats: int = r.seats_per_dispatch()
	for k: int in r.track.trains.size():
		if k >= r.train_phase.size() or r.train_phase[k] != Ride.Phase.RUNNING:
			continue
		if (r.track.trains[k] as TrackTrain).phase != TrackTrain.Phase.RUN:
			continue
		for s: int in range(k * seats, mini((k + 1) * seats, r.riders.size())):
			if r.riders[s] != 0:
				return k
	return -1


func _frozen(r: Ride) -> bool:
	for tr: TrackTrain in r.track.trains:
		if tr.frozen:
			return true
	return false


## The park through a save and a load, as a player's would go.
func _reloaded(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p))
	var data: Variant = JSON.parse_string(text)
	var back: Park = SaveStore.park_from_dict(data as Dictionary, _defs())
	assert_not_null(back, "it loads: %s" % SaveStore.last_error)
	return back


## Riders aboard: the closed ride breaks down (B3), they are helped off, and
## the repair leaves it Closed.
func _comes_right_with_riders(p: Park, r: Ride) -> void:
	var n: int = 0
	while n < 10 and r.state == Ride.State.CLOSED:
		p.tick()
		n += 1
	assert_eq(r.state, Ride.State.BROKEN, "a breakdown, as on an open ride")
	assert_eq(r.breakdown, "B3", "a vehicle fault")
	assert_true(r.close_after_repair, "it stays closed after the repair")
	while n < LIMIT and r.rider_count() > 0:
		p.tick()
		n += 1
	assert_eq(r.rider_count(), 0, "the riders are helped off")
	assert_true(p.execute(StaffArea.staff_hire("mechanic")).ok, "a mechanic")
	while n < LIMIT * 2 and r.state == Ride.State.BROKEN:
		p.tick()
		n += 1
	assert_eq(r.state, Ride.State.CLOSED, "repaired, and closed as the player left it")
	assert_false(_frozen(r), "no frozen train")
	assert_eq(r.track.hazard, TrackRide.Hazard.NONE, "no fault left")


func test_a_stall_with_riders_on_a_closed_ride_is_a_breakdown() -> void:
	var got: Array = _riding()
	if got.is_empty():
		fail("setup: no ride with a train out and riders aboard")
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	assert_true(p.execute(RideArea.ride_close(r.id)).ok, "closed with a train out")
	# What the track does when a train stops on a climb (TrackRide._fault).
	r.track._fault(int(got[2]), TrackRide.Hazard.STALLED)
	_comes_right_with_riders(p, r)


func test_a_rollback_with_nobody_aboard_brings_the_trains_home() -> void:
	var got: Array = _riding()
	if got.is_empty():
		fail("setup: no ride with a train out and riders aboard")
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var k: int = int(got[2])
	assert_true(p.execute(RideArea.ride_close(r.id)).ok, "closed with a train out")
	# The riders already off (a closing race), the train still on its run.
	var seats: int = r.seats_per_dispatch()
	for s: int in range(k * seats, mini((k + 1) * seats, r.riders.size())):
		if r.riders[s] != 0:
			p.guests.help_off(p, r.riders[s], r, "T68", 0)
			r.riders[s] = 0
	assert_eq(r.rider_count(), 0, "nobody aboard")
	r.track._fault(k, TrackRide.Hazard.ROLLED_BACK)
	p.tick()
	assert_eq(r.state, Ride.State.CLOSED, "still closed, no breakdown")
	assert_eq(r.track.hazard, TrackRide.Hazard.NONE, "no fault left")
	assert_false(_frozen(r), "no frozen train")
	assert_true(p.check(TrackArea.track_remove_last(r.id, true)).ok, "the builder can edit it")


## Saved stuck by an older build, riders aboard: loading and ticking puts it right.
func test_a_park_saved_stuck_with_riders_comes_right_after_loading() -> void:
	var got: Array = _riding()
	if got.is_empty():
		fail("setup: no ride with a train out and riders aboard")
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	assert_true(p.execute(RideArea.ride_close(r.id)).ok, "closed with a train out")
	r.track._fault(int(got[2]), TrackRide.Hazard.STALLED)
	var back: Park = _reloaded(p)
	if back == null:
		fail("setup: the saved park did not load")
		return
	var b: Ride = back.rides.ride(r.id)
	assert_eq(b.state, Ride.State.CLOSED, "loaded stuck")
	assert_true(b.rider_count() > 0 and _frozen(b), "riders aboard a frozen train")
	_comes_right_with_riders(back, b)


## Saved stuck with nobody aboard: the first tick after loading brings the trains home.
func test_a_park_saved_stuck_empty_comes_right_after_loading() -> void:
	var got: Array = _riding()
	if got.is_empty():
		fail("setup: no ride with a train out and riders aboard")
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var k: int = int(got[2])
	assert_true(p.execute(RideArea.ride_close(r.id)).ok, "closed with a train out")
	var seats: int = r.seats_per_dispatch()
	for s: int in range(k * seats, mini((k + 1) * seats, r.riders.size())):
		if r.riders[s] != 0:
			p.guests.help_off(p, r.riders[s], r, "T68", 0)
			r.riders[s] = 0
	r.track._fault(k, TrackRide.Hazard.STALLED)
	var back: Park = _reloaded(p)
	if back == null:
		fail("setup: the saved park did not load")
		return
	var b: Ride = back.rides.ride(r.id)
	assert_true(_frozen(b), "loaded with a frozen train")
	back.tick()
	assert_eq(b.state, Ride.State.CLOSED, "still closed")
	assert_false(_frozen(b), "no frozen train")
	assert_eq(b.track.hazard, TrackRide.Hazard.NONE, "no fault left")


## A save with more trains than the track has room for now (an older build's
## count, cut as the track loads, review 2026-12-30 R24-L1), loaded while a
## train is out with riders: the ride is closed with its trains home, the
## riders walk out, and it needs a test.
func test_trains_cut_at_load_with_riders_aboard_close_the_ride() -> void:
	var got: Array = _riding()
	if got.is_empty():
		fail("setup: no ride with a train out and riders aboard")
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var aboard: PackedInt32Array = PackedInt32Array()
	for guest_id: int in r.riders:
		if guest_id != 0:
			aboard.append(guest_id)
	assert_true(aboard.size() > 0, "riders aboard")
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))) as Dictionary
	var most: int = r.track.type_trains_max()
	assert_true(most > r.track.max_trains(), "the type allows more trains than fit: %d, %d" % [most, r.track.max_trains()])
	for d: Dictionary in data["rides"]["rides"]:
		if int(d["id"]) == r.id:
			d["track"]["trains"] = most
	var back: Park = SaveStore.park_from_dict(data, _defs())
	assert_not_null(back, "it loads: %s" % SaveStore.last_error)
	if back == null:
		fail("setup: the saved park did not load")
		return
	var b: Ride = back.rides.ride(r.id)
	assert_eq(b.track.train_count, r.track.max_trains(), "cut to what fits")
	assert_eq(b.track.trains_cut, 0, "paid back once")
	assert_eq(b.state, Ride.State.CLOSED, "closed")
	assert_true(b.needs_test, "it needs a test")
	assert_eq(b.rider_count(), 0, "nobody left in the seats")
	assert_true(b.train_phase.is_empty(), "the trains start their cycles over")
	for i: int in 20:
		back.tick()
	for guest_id: int in aboard:
		var g: Guest = back.guests.guest(guest_id)
		if g != null:
			assert_ne(g.state, Guest.State.RIDING, "guest %d walked out" % guest_id)
	assert_true(back.finance.ledger_matches(), "cash equals the ledger")


## A park saved again before its first tick after loading goes on the same
## (review 2026-12-30, R25-L1): the riders settle took out of the seats are
## found from the saved state alone, so the extra save changes nothing.
func test_a_save_before_the_first_tick_goes_on_the_same() -> void:
	var got: Array = _riding()
	if got.is_empty():
		fail("setup: no ride with a train out and riders aboard")
		return
	var p: Park = got[0]
	var r: Ride = got[1]
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p))) as Dictionary
	for d: Dictionary in data["rides"]["rides"]:
		if int(d["id"]) == r.id:
			d["track"]["trains"] = r.track.type_trains_max()
	var text: String = JSON.stringify(data)
	var a: Park = SaveStore.park_from_dict(JSON.parse_string(text) as Dictionary, _defs())
	var b: Park = SaveStore.park_from_dict(JSON.parse_string(text) as Dictionary, _defs())
	assert_true(a != null and b != null, "both load: %s" % SaveStore.last_error)
	if a == null or b == null:
		fail("setup: the saved park did not load")
		return
	var again: Park = SaveStore.park_from_dict(JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(b))) as Dictionary, _defs())
	assert_not_null(again, "saved before its first tick, it loads")
	if again == null:
		fail("setup: the park saved before its first tick did not load")
		return
	var riding: int = 0
	for guest_id: int in again.guests.ids:
		if again.guests.guest(guest_id).state == Guest.State.RIDING:
			riding += 1
	assert_true(riding > 0, "riders with no seat came through the save")
	for i: int in 200:
		a.tick()
		again.tick()
	for guest_id: int in again.guests.ids:
		var g: Guest = again.guests.guest(guest_id)
		if g.state == Guest.State.RIDING:
			assert_true(again.rides.ride(g.goal_id).riders.has(guest_id), "guest %d riding is seated" % guest_id)
	assert_eq(SaveStore.state_hash(again), SaveStore.state_hash(a), "the same park as without the extra save")
