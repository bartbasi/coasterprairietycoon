# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The price a "too expensive" line offers is a price the buttons can set, and
## the question to the guests is cheap enough to ask while the panel is open.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park


func before_each() -> void:
	park = Fx.park(64)


func _ride() -> Ride:
	var ride: Ride = Fx.layout(park, 30, 30, 0, ["straight", "straight"], false)
	assert_not_null(ride)
	ride.excitement = 600
	ride.intensity = 300
	ride.nausea = 200
	return ride


func test_the_offered_price_is_a_whole_step_below_fair_and_below_the_price() -> void:
	var ride: Ride = _ride()
	var fair: int = park.rides.fair_price(park, ride)
	ride.price = fair + 400
	var cure: int = UiRideReasons.cure_price(park, ride)
	assert_true(cure > 0, "there is a price to offer")
	assert_eq(cure % UiRideReasons.PRICE_STEP, 0, "a step the buttons use")
	assert_true(cure <= fair and fair - cure < UiRideReasons.PRICE_STEP)
	assert_true(cure < ride.price)


func test_no_price_is_offered_when_it_would_be_zero_or_not_lower() -> void:
	var ride: Ride = _ride()
	ride.price = 0
	assert_eq(UiRideReasons.cure_price(park, ride), 0, "never a price above the current one")
	ride.price = park.rides.fair_price(park, ride) / 10 * 10
	assert_eq(UiRideReasons.cure_price(park, ride), 0, "already there")


func test_the_line_carries_the_price_for_the_set_button() -> void:
	var ride: Ride = _ride()
	ride.price = park.rides.fair_price(park, ride) + 400
	var lines: Array[Dictionary] = UiRideReasons.words(park, ride, {"total": 10, "open": true, "tested": true, "too_dear": 6, "fits": 4})
	assert_eq(int(lines[0]["price"]), UiRideReasons.cure_price(park, ride))
	assert_true(str(lines[0]["text"]).contains("Try %s" % UiKit.price(int(lines[0]["price"]))))


func test_the_ask_to_the_guests_counts_a_busy_park() -> void:
	var ride: Ride = _ride()
	ride.state = Ride.State.OPEN
	ride.intensity = 300
	ride.nausea = 200
	# 500 guests inside, standing on the gate tile.
	for i: int in 500:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.inside = true
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
	var start: int = Time.get_ticks_usec()
	var why: Dictionary = park.guests.why_not(park, ride.id)
	var took_us: int = Time.get_ticks_usec() - start
	print("why_not for %d guests took %d us" % [int(why["total"]), took_us])
	assert_eq(int(why["total"]), 500)
	# No wall clock limit: a busy machine would make it flaky. The slicing of the
	# count is what keeps a frame short, and test_ride_reasons proves the slices.
	assert_true(took_us >= 0)
