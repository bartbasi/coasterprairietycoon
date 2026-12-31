# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"

const TrackDrawing: GDScript = preload("res://src/render/track_view.gd")

## The station pieces of a track, in runs (TrackView._station_runs). A track
## that ends in a station with another station before it used to raise an
## error on a list of the wrong type, on every flume and splash boats ride.


func test_a_line_with_a_station_at_each_end_has_two_runs() -> void:
	var track: TrackRide = _track([true, true, false, false, true], true)
	var runs: Array[Array] = TrackDrawing._station_runs(track)
	assert_eq(runs.size(), 2)
	assert_eq(runs[0].size(), 2)
	assert_eq(runs[1].size(), 1)


func test_one_station_is_one_run() -> void:
	var runs: Array[Array] = TrackDrawing._station_runs(_track([true, true, false], false))
	assert_eq(runs.size(), 1)
	assert_eq(runs[0].size(), 2)


func test_no_station_is_no_run() -> void:
	assert_eq(TrackDrawing._station_runs(_track([false, false], false)).size(), 0)


func _track(stations: Array[bool], line: bool) -> TrackRide:
	var track: TrackRide = TrackRide.new()
	track.line = line
	for on: bool in stations:
		var seg: TrackSegment = TrackSegment.new()
		if on:
			seg.flags |= TrackSegment.FLAG_STATION
		track.segments.append(seg)
	return track
