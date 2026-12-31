# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/track/rides_park_base.gd"
## The boat rides in a park with guests (see rides_park_base.gd).

const Rides: GDScript = preload("res://tests/track/test_track_rides.gd")


func test_each_boat_ride_carries_guests_and_saves_mid_ride() -> void:
	for pair: Array in [["log_flume", Rides.FLUME], ["splash_boats", Rides.SPLASH], ["river_rapids", Rides.RAPIDS]]:
		_in_park(str(pair[0]), pair[1])
