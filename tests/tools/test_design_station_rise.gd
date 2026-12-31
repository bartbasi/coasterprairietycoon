# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ghost's look for a way knows every station of a design: a second station's
## platform has its own height (review 2026-12-29, R19-L2).

const Walls: GDScript = preload("res://tests/sim/designs/test_design_gate_walls.gd")


func test_each_station_of_a_design_has_a_height_for_the_look() -> void:
	var maker: Variant = Walls.new()
	var d: TrackDesign = maker._two_station_design()
	assert_not_null(d, "the two station monorail")
	if d == null:
		return
	var stations: int = 1
	for g: Dictionary in d.gates:
		stations = maxi(stations, int(g.get("station", 0)) + 1)
	assert_eq(stations, 2, "the design has gates at its second station")
	var tool: DesignTool = DesignTool.new()
	tool.design = d
	for turn: int in 4:
		tool._relative_boxes(turn)
		assert_eq(tool._station_rises.size(), 2, "turn %d: both stations have a height" % turn)
		assert_eq(tool._station_rises[0], 0, "the first station is the base")
