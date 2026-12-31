# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Boats climb only on the chain, so asking for a climb on a flume, a rapids or a
## splash ride puts the lift on the first climbing piece. Asking for a lift on
## flat track picks Up too. A chairlift's cable never stops, so its panel has no
## waiting settings.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

var park: Park
var rig: Variant


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


func _track(def_id: String) -> TrackTool:
	if rig != null:
		rig.free_all()
	park = Fx.park(64, 0)
	rig = Rig.new(park)
	rig.host.start_track(def_id)
	var track: TrackTool = rig.host.track
	track.search_at_once = true
	# The station first: its tool places it at the middle of the view.
	track.build()
	return track


func test_up_on_a_boat_ride_turns_the_lift_on() -> void:
	for def_id: String in ["log_flume", "river_rapids", "splash_boats"]:
		var track: TrackTool = _track(def_id)
		assert_true(track.ride_id != 0, "%s: the station is built" % def_id)
		track.select("slope", 1)
		assert_eq(str(track.selection["modifier"]), "lift", "%s: Up turns the lift on" % def_id)
		track.build()
		var ride: Ride = park.rides.ride(track.ride_id)
		var first: TrackSegment = ride.track.segments[ride.track.segments.size() - 1]
		assert_true(first.slope_out > 0 or first.slope_in > 0, "%s: the first piece climbs" % def_id)
		assert_true(first.flags & TrackSegment.FLAG_LIFT != 0, "%s: the first climbing piece has the lift" % def_id)
		assert_false(ride.track.climbs_without_chain(ride.track.segments.size() - 1))


func test_the_lift_button_on_flat_track_picks_up_too() -> void:
	var track: TrackTool = _track("log_flume")
	assert_eq(int(track.selection["slope"]), 0)
	track.select("modifier", "lift")
	assert_eq(str(track.selection["modifier"]), "lift")
	assert_eq(int(track.selection["slope"]), 1, "a lift needs a climb")
	track.build()
	var ride: Ride = park.rides.ride(track.ride_id)
	assert_true(ride.track.segments[ride.track.segments.size() - 1].flags & TrackSegment.FLAG_LIFT != 0)


func test_a_coaster_keeps_its_lift_for_the_player_to_choose() -> void:
	var track: TrackTool = _track("looping_coaster")
	track.select("slope", 1)
	# The first climb comes with the chain on, one tap takes it off.
	assert_eq(str(track.selection["modifier"]), "lift", "the first climb has the chain on")
	track.select("modifier", "lift")
	assert_eq(str(track.selection["modifier"]), "", "a coaster can climb without a chain")


func test_a_chairlift_panel_has_no_waiting_settings() -> void:
	park = Fx.park(64, 0)
	rig = Rig.new(park)
	var id: int = Fx.start(park, 10, 30, 0, 1, 6, "go_karts")
	var ride: Ride = park.rides.ride(id)
	var karts: UiRidePanel = UiRidePanel.new(id, park, rig.host)
	karts.refresh()
	assert_true(karts._op_min.visible, "karts have a shortest wait")
	karts.free()
	ride.def = park.defs.ride("chairlift")
	var cable: UiRidePanel = UiRidePanel.new(id, park, rig.host)
	cable.refresh()
	assert_false(cable._op_min.visible, "the cable never stops: no shortest wait")
	assert_false(cable._op_max.visible)
	assert_false(cable._op_load.visible)
	assert_false(cable._min_label.visible)
	var said: bool = false
	for label: Label in _labels(cable):
		if label.text.begins_with("The chairs keep moving"):
			said = true
	assert_true(said, "the Operation page says the chairs keep moving")
	cable.free()


func _labels(node: Node) -> Array[Label]:
	var out: Array[Label] = []
	if node is Label:
		out.append(node as Label)
	for child: Node in node.get_children():
		out.append_array(_labels(child))
	return out
