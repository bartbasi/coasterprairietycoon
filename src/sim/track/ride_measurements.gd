# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideMeasurements
extends RefCounted
## What the test lap recorded (RATINGS 2). SI units.

var top_speed: float = 0.0
var average_speed: float = 0.0
var g_vertical_max: float = 1.0
var g_vertical_min: float = 1.0
var g_lateral: float = 0.0
var airtime: float = 0.0
var drops: int = 0
var biggest_drop: float = 0.0
var inversions: int = 0
var length: float = 0.0
var lap_time: float = 0.0
var max_height: float = 0.0
## The fastest the middle of the train ran on a splash pool piece, m/s: how
## hard the boat hit the pool. 0 on a ride without one.
var splash_speed: float = 0.0
## Full head over heels turns the seats made on their own in the lap, for a
## type with the field "seat_spin" (TrackRide.seat_angle). A flip counts
## like an inversion in the ratings. 0 for every other type.
var flips: int = 0


func copy() -> RideMeasurements:
	var m: RideMeasurements = RideMeasurements.new()
	m.top_speed = top_speed
	m.average_speed = average_speed
	m.g_vertical_max = g_vertical_max
	m.g_vertical_min = g_vertical_min
	m.g_lateral = g_lateral
	m.airtime = airtime
	m.drops = drops
	m.biggest_drop = biggest_drop
	m.inversions = inversions
	m.length = length
	m.lap_time = lap_time
	m.max_height = max_height
	m.splash_speed = splash_speed
	m.flips = flips
	return m
