# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A brand new ride does not break down in its first month open (DESIGN 9.9,
## balance breakdown_grace_days), and the breakdown draws are the same as
## with no such month (QA tenth round, finding 5).

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


## A carousel that breaks down on nearly every cycle, open, with riders.
func _park(grace_days: int) -> Array:
	var p: Park = Fakes.park()
	if grace_days >= 0:
		p.defs.balance["breakdown_grace_days"] = grace_days
	var r: Ride = Fakes.connected_carousel(p)
	r.def.reliability = 0
	r.def.breakdowns = PackedStringArray(["B2"])
	p.execute(RideArea.ride_open(r.id))
	return [p, r]


## One tick, with a guest joining whenever the line is empty.
func _tick(p: Park, r: Ride) -> void:
	if r.queue.is_empty() and r.state == Ride.State.OPEN:
		p.rides.join_queue(p, r, (p.guests.make(1) as PackedInt32Array)[0])
	p.tick()


func test_no_breakdown_in_the_first_month_then_as_before() -> void:
	var made: Array = _park(-1)
	var p: Park = made[0]
	var r: Ride = made[1]
	var opened: int = r.opened_tick
	assert_true(opened >= 0, "opened")
	assert_true(p.rides.in_grace(p, r), "new")
	while p.clock.tick - opened < SimClock.TICKS_PER_MONTH:
		_tick(p, r)
		assert_ne(r.state, Ride.State.BROKEN, "no breakdown at tick %d" % p.clock.tick)
		if r.state == Ride.State.BROKEN:
			return
	assert_true(r.cycles_total >= 5, "it ran: %d cycles" % r.cycles_total)
	assert_eq(r.breakdowns_this_year, 0)
	assert_false(p.rides.in_grace(p, r), "a month on")
	var n: int = 0
	while r.state != Ride.State.BROKEN and n < 6000:
		_tick(p, r)
		n += 1
	assert_true(n < 6000, "then it breaks down as before")


## Until the ride with no grace month first breaks, both parks draw the same
## numbers from the breakdown stream, and every other stream too.
func test_the_same_numbers_are_drawn() -> void:
	var a: Array = _park(-1)
	var b: Array = _park(0)
	var pa: Park = a[0]
	var pb: Park = b[0]
	var ra: Ride = a[1]
	var rb: Ride = b[1]
	assert_false(pb.rides.in_grace(pb, rb), "no grace month")
	var ticks: int = 0
	while rb.state != Ride.State.BROKEN and ticks < 6000:
		_tick(pa, ra)
		_tick(pb, rb)
		ticks += 1
		if rb.state != Ride.State.BROKEN:
			assert_eq(JSON.stringify(pa.rng.to_dict()), JSON.stringify(pb.rng.to_dict()), "tick %d" % ticks)
	assert_eq(rb.state, Ride.State.BROKEN, "the other one broke down")
	assert_eq(ra.state, Ride.State.OPEN, "this one did not")
	# The breakdown stream moved on by the same draws in both, the type too.
	assert_eq(str(pa.rng.stream(RngStreams.BREAKDOWNS).state), str(pb.rng.stream(RngStreams.BREAKDOWNS).state))


## A scenario's ride that starts with an age, or one after an overhaul, has
## no grace month; nor does a ride that was never opened.
func test_old_rides_have_no_grace() -> void:
	var made: Array = _park(-1)
	var p: Park = made[0]
	var r: Ride = made[1]
	assert_true(p.rides.in_grace(p, r))
	r.age_start = 6
	assert_false(p.rides.in_grace(p, r), "a starting age")
	r.age_start = 0
	r.overhaul_month = 0
	assert_false(p.rides.in_grace(p, r), "overhauled")
	r.overhaul_month = -1
	r.opened_tick = -1
	assert_false(p.rides.in_grace(p, r), "never opened")


## The grace month is kept through a save: it hangs on opened_tick alone.
func test_grace_survives_a_save() -> void:
	var made: Array = _park(-1)
	var p: Park = made[0]
	var r: Ride = made[1]
	for i: int in SimClock.TICKS_PER_DAY:
		_tick(p, r)
	var data: Dictionary = p.rides.to_dict()
	var copy: RideStore = RideStore.new()
	assert_true(copy.from_dict(p, JSON.parse_string(JSON.stringify(data))))
	var cr: Ride = copy.ride(r.id)
	assert_eq(cr.opened_tick, r.opened_tick)
	assert_true(copy.in_grace(p, cr))
