# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Groups boarding vehicles that arrive part full (DESIGN 7.18, review
## 2026-12-23 third, M1): a group lets one vehicle go and keeps its place,
## the guests behind it who fit board, and at the next vehicle the group
## boards as seats allow. A group too big for any vehicle boards at once.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

var park: Park
var ride: Ride


func before_each() -> void:
	park = Fixture.make_park()
	ride = null


## A ride of count vehicles with seats each, open, free to ride, and with
## another station's rider already in the first seat of each vehicle when
## part_full is true.
func _ride(count: int, seats: int, part_full: bool) -> Ride:
	var r: Ride = Ride.new()
	r.id = 77
	r.name = "Test chairs"
	r.state = Ride.State.OPEN
	r.price = 0
	r.riders.resize(count * seats)
	r.rider_station.resize(count * seats)
	r.train_since.resize(count)
	for k: int in count:
		r.train_since[k] = 100 + k
		if part_full:
			r.riders[k * seats] = 900000 + k
	return r


## Guests in line for the ride, in order. Each entry of sizes is a group of
## that size (1 is a guest alone).
func _line(r: Ride, sizes: Array) -> Array[Array]:
	var out: Array[Array] = []
	for size: int in sizes:
		var unit: Array[Guest] = []
		var ids: PackedInt32Array = PackedInt32Array()
		for i: int in size:
			var g: Guest = Fixture.guest_on(park, Vector2i(12, 14))
			g.state = Guest.State.QUEUING
			g.goal = Guest.Goal.RIDE
			g.goal_id = r.id
			unit.append(g)
			ids.append(g.id)
			r.queue.append(g.id)
		if size > 1:
			for g: Guest in unit:
				g.group_id = ids[0]
				g.group_wait = GuestGroups.APART
			park.guests.groups.members[ids[0]] = ids
		out.append(unit)
	return out


func _vehicle_of(r: Ride, g: Guest, seats: int) -> int:
	var seat: int = r.riders.find(g.id)
	return seat / seats if seat >= 0 else -1


func test_part_full_chairs_never_block_the_line() -> void:
	# The reviewer's case: two adults at the front, a guest alone behind,
	# ten two-seat chairs with one rider each from the other station.
	var r: Ride = _ride(10, 2, true)
	var units: Array[Array] = _line(r, [2, 1])
	var pair: Array = units[0]
	var lone: Guest = units[1][0]
	var rs: RideStore = park.rides
	assert_eq(rs._board(park, r, 0, 2), 1, "the first chair takes the guest behind")
	assert_eq(_vehicle_of(r, lone, 2), 0)
	assert_eq(r.queue.size(), 2, "the pair keeps its place in front")
	assert_eq(r.queue[0], (pair[0] as Guest).id)
	assert_eq(rs._board(park, r, 0, 2), 0, "the same chair still waiting counts once")
	for k: int in range(1, 10):
		rs._board(park, r, k * 2, 2)
	assert_eq(r.queue.size(), 0, "everyone boarded")
	assert_eq(_vehicle_of(r, pair[0], 2), 1, "the pair let one chair go, then boarded as seats allowed")
	assert_eq(_vehicle_of(r, pair[1], 2), 2)


func test_a_mixed_line_behind_a_waiting_group() -> void:
	var r: Ride = _ride(3, 4, false)
	r.riders[0] = 900001
	var units: Array[Array] = _line(r, [4, 1, 2, 3])
	var rs: RideStore = park.rides
	assert_eq(rs._board(park, r, 0, 4), 3, "the guest alone and the pair fit the three seats")
	assert_eq(_vehicle_of(r, units[1][0], 4), 0)
	assert_eq(_vehicle_of(r, units[2][0], 4), 0)
	assert_eq(_vehicle_of(r, units[2][1], 4), 0)
	var expect: PackedInt32Array = PackedInt32Array()
	for g: Guest in units[0] + units[3]:
		expect.append(g.id)
	assert_eq(r.queue, expect, "the four keep their place in front, the three wait behind them")
	assert_eq(rs._board(park, r, 4, 4), 4, "the next car is empty: the four board together")
	for g: Guest in units[0]:
		assert_eq(_vehicle_of(r, g, 4), 1)
	assert_eq(rs._board(park, r, 8, 4), 3, "then the three")
	assert_eq(r.queue.size(), 0)


func test_a_family_of_five_on_two_seat_chairs_boards_at_once() -> void:
	var r: Ride = _ride(4, 2, false)
	var units: Array[Array] = _line(r, [5])
	var rs: RideStore = park.rides
	assert_eq(rs._board(park, r, 0, 2), 2, "no chair holds five: two get on the first")
	assert_eq(rs._board(park, r, 2, 2), 2)
	assert_eq(rs._board(park, r, 4, 2), 1)
	var family: Array = units[0]
	for i: int in 5:
		assert_eq(_vehicle_of(r, family[i], 2), i / 2, "side by side chairs")
	# Part full chairs do not hold up a group that never fits either.
	var r2: Ride = _ride(5, 2, true)
	_line(r2, [5])
	assert_eq(rs._board(park, r2, 0, 2), 1, "boards into the free seat at once")


func test_a_family_of_five_on_a_ride_of_four_seats() -> void:
	# A flat ride is one vehicle; four seats can never hold five.
	var r: Ride = Ride.new()
	r.id = 78
	r.state = Ride.State.OPEN
	r.price = 0
	r.riders.resize(4)
	r.rider_station.resize(4)
	var units: Array[Array] = _line(r, [5])
	assert_eq(park.rides._board(park, r, 0, 4), 4, "four board now")
	assert_eq(r.queue.size(), 1, "one waits for the next ride")
	assert_eq(r.queue[0], (units[0][4] as Guest).id)


func test_a_passed_group_saves_and_runs_on_the_same() -> void:
	var a: Park = park
	var b: Park = Fixture.make_park()
	var ra: Ride = _ride(10, 2, true)
	_line(ra, [2, 1, 3])
	park = b
	var rb: Ride = _ride(10, 2, true)
	_line(rb, [2, 1, 3])
	a.rides._board(a, ra, 0, 2)
	b.rides._board(b, rb, 0, 2)
	var front: Guest = b.guests.guest(rb.queue[0])
	assert_ne(front.passed_over, 0, "marked as passed over")
	var text: String = JSON.stringify(b.guests.to_dict(), "", true, true)
	var copy: GuestStore = GuestStore.new()
	assert_true(copy.from_dict(b, JSON.parse_string(text)))
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), text, "the same after loading")
	b.guests = copy
	for k: int in range(1, 10):
		a.rides._board(a, ra, k * 2, 2)
		b.rides._board(b, rb, k * 2, 2)
	assert_eq(rb.riders, ra.riders, "the same seats after running on")
	assert_eq(JSON.stringify(b.guests.to_dict(), "", true, true), JSON.stringify(a.guests.to_dict(), "", true, true))
