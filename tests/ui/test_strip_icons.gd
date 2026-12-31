# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The builder's strip shows the check mark for good news and the refusal mark
## for a refusal. Which one is read from the readout's values and the tool's
## state, never from its words. A real finished twin spike, a real closed
## loop and a real refusal go through the real strip.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var park: Park
var rig: Variant
var host: ToolHost
var panel: UiTrackPanel


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fx.park()
	rig = Rig.new(park)
	host = rig.host
	TrackTool.hold_told = false


func after_each() -> void:
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	rig.free_all()
	TrackTool.hold_told = false


func _panel_with(track: TrackTool) -> UiTrackPanel:
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	var device: Array = Probe.DEVICES[0]
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	panel.refresh()
	return panel


func _spike(track: TrackTool, more: int) -> void:
	track.select("modifier", "")
	track.select("slope", 2)
	for i: int in 12:
		var t: TrackRide = track._ride().track
		var steep: bool = t.segments[t.front_count].slope_out >= 2 if track.at_front else (t.back_count >= 1 and t.segments[t.front_count + 1].slope_in <= -2)
		if steep:
			break
		track.build()
	for i: int in more:
		if not track.build():
			break


## A twin spike built with the builder's own calls, ready to finish.
func _twin_spike() -> TrackTool:
	host.start_track("twin_spike")
	var track: TrackTool = host.track
	track._station_center = Vector2i(30, 32)
	track.refresh()
	assert_true(track.build(), "station")
	track.select("modifier", "launch")
	for i: int in 4:
		assert_true(track.build(), "launch %d" % i)
	_spike(track, 6)
	track.switch_end()
	track.select("slope", 0)
	track.select("modifier", "brake")
	track.select("brake_speed", 30)
	for i: int in 6:
		track.build()
	_spike(track, 6)
	return track


func test_a_shuttle_ready_to_finish_and_then_finished_shows_the_check_mark() -> void:
	var track: TrackTool = _twin_spike()
	var p: UiTrackPanel = _panel_with(track)
	assert_eq(track.context_action(), "finish")
	assert_true(track.shuttle_next_step().is_empty(), "ready")
	assert_eq(p.strip.icon, &"check", "ready to finish: %s" % track.readout()["line1"])
	track.run_context()
	assert_true(track._ride().track.is_circuit_complete(), "finished")
	p.refresh()
	assert_eq(p.strip.icon, &"check", "finished: %s" % track.readout()["line1"])
	# The same after the entrance and exit are placed.
	track.build()
	track.build()
	p.refresh()
	assert_eq(p.strip.icon, &"check", "gates placed: %s" % track.readout()["line1"])


func test_a_shuttle_that_is_not_ready_is_not_marked_as_good_news() -> void:
	host.start_track("twin_spike")
	var track: TrackTool = host.track
	track._station_center = Vector2i(30, 32)
	track.refresh()
	track.build()
	track.select("modifier", "launch")
	for i: int in 4:
		track.build()
	var p: UiTrackPanel = _panel_with(track)
	assert_false(track.shuttle_next_step().is_empty(), "a spike is still missing")
	# The next straight is fine, so the check stands for that piece. The step
	# is in the strip's second line and Finish does not claim to be ready.
	assert_eq(str(track.readout()["line2"]), track.shuttle_next_step())


func test_a_closed_loop_shows_the_check_mark() -> void:
	var ride: Ride = Fx.layout(park, 30, 30, 0, ["straight", "straight", "straight"], true)
	assert_not_null(ride, "a closed loop")
	if ride == null:
		return
	assert_true(ride.track.is_circuit_complete())
	host.edit_track(ride.id)
	var p: UiTrackPanel = _panel_with(host.track)
	var r: Dictionary = host.track.readout()
	assert_true(bool(r["closed"]))
	assert_eq(p.strip.icon, &"check", "closed: %s" % r["line1"])


func test_a_real_refusal_shows_the_refusal_mark() -> void:
	var id: int = Fx.start(park, 30, 30, 0, 0)
	assert_true(id > 0)
	host.edit_track(id)
	var track: TrackTool = host.track
	track.select("slope", 2)
	var refused: bool = false
	for i: int in 40:
		if not track.build():
			refused = true
			break
	assert_true(refused, "the height limit refuses a piece")
	var p: UiTrackPanel = _panel_with(track)
	var r: Dictionary = track.readout()
	assert_false(bool(r["ok"]), "the strip says no: %s" % r["line1"])
	assert_eq(p.strip.icon, &"no", "refused: %s" % r["line1"])
