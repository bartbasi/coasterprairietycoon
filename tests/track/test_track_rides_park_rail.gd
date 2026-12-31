# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/track/rides_park_base.gd"
## The railway, the monorail and the chairlift in a park with guests (see rides_park_base.gd).

const Rides: GDScript = preload("res://tests/track/test_track_rides.gd")


func test_each_rail_ride_carries_guests_and_saves_mid_ride() -> void:
	for pair: Array in [["mini_railway", Rides.RAILWAY], ["monorail", Rides.MONORAIL]]:
		_in_park(str(pair[0]), pair[1])


## The chairlift in the park, as above. Its cable never stops while it is
## open (DESIGN 9.5): chairs slow to 1 m/s through the stations and riders
## get on and off on the move, so no chair ever stands, in a station or on
## the line. When the ride closes, the cable runs on until the last rider
## is off at the station they got on at, then it stops and every chair
## stands still where it is, so the ride can be changed again.
func test_a_chairlift_carries_riders_on_a_cable_that_never_stops() -> void:
	var r: Ride = _in_park("chairlift", Rides.CHAIRLIFT)
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.cable(), "a running cable")
	assert_true(r.rider_count() == 0 and not t.cable_running, "home and stopped after closing")
	for tr: TrackTrain in t.trains:
		assert_true(absf(tr.speed) <= 0.01, "every chair stands still")
	assert_null(TrackArea._editable(r), "and the chairlift can be changed again")
