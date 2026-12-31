# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## One tap in the track builder asks the panel to draw itself five or six times.
## In the running game (UiTrackPanel.coalesce, set by UiAppShell) those asks are
## made once, at the end of the frame. refresh() itself stays at once. In tests
## the flag is off, so every other test sees the panel drawn in the same call.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var rig: Variant
var host: ToolHost
var track: TrackTool
var panel: UiTrackPanel
var park: Park
var ride_id: int = 0


func after_each() -> void:
	UiTrackPanel.coalesce = false
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	if rig != null:
		rig.free_all()
	rig = null
	Probe.reset()
	UiScale.k = 1.0


func _open() -> void:
	park = Fx.park(96)
	park.finance.add(park, "L01", 100000000)
	ride_id = Fx.start(park, 20, 30, 0, 1, 3)
	for i: int in 5:
		assert_true(park.execute(TrackArea.track_build(ride_id, true, "straight")).ok)
	rig = Rig.new(park)
	host = rig.host
	host.edit_track(ride_id)
	track = host.track
	Probe.use(Probe.DEVICES[1])
	UiScale.text_scale = 1.0
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(Probe.DEVICES[1][1]) / float(Probe.DEVICES[1][2])), false, Probe.safe(Probe.DEVICES[1]))
	track.changed.connect(panel.request_refresh)
	panel.refresh()


func test_without_the_flag_a_request_draws_at_once() -> void:
	_open()
	assert_false(UiTrackPanel.coalesce, "tests run with the flag off")
	var before: int = UiTrackPanel.stat_refreshes
	panel.request_refresh()
	assert_eq(UiTrackPanel.stat_refreshes, before + 1, "drawn in the same call")


func test_with_the_flag_five_requests_make_one_refresh_at_the_end_of_the_frame() -> void:
	_open()
	UiTrackPanel.coalesce = true
	var before: int = UiTrackPanel.stat_refreshes
	for i: int in 5:
		panel.request_refresh()
	assert_eq(UiTrackPanel.stat_refreshes, before, "nothing is drawn while the frame runs")
	panel._flush_refresh()
	assert_eq(UiTrackPanel.stat_refreshes, before + 1, "one refresh for the five asks")
	panel._flush_refresh()
	assert_eq(UiTrackPanel.stat_refreshes, before + 1, "and the flush does nothing when nothing is asked")
	# An answer needed at once is still one call away.
	panel.request_refresh()
	panel.refresh()
	assert_eq(UiTrackPanel.stat_refreshes, before + 2, "refresh() is at once")
	panel._flush_refresh()
	assert_eq(UiTrackPanel.stat_refreshes, before + 2, "and it clears the ask that was waiting")


func test_a_tap_shows_its_new_state_by_the_end_of_the_frame_and_a_double_tap_builds_two() -> void:
	_open()
	UiTrackPanel.coalesce = true
	var ride: Ride = park.rides.ride(ride_id)
	var pieces: int = ride.track.segments.size()
	var build: UiButton = panel.controls[&"build"]
	assert_false(build.disabled)
	var undo: UiButton = panel.controls[&"undo"]
	var before: int = UiTrackPanel.stat_refreshes
	build.pressed.emit()
	build.pressed.emit()
	assert_eq(ride.track.segments.size(), pieces + 2, "two taps in one frame build two pieces")
	assert_true(UiTrackPanel.stat_refreshes - before <= 0, "none of the asks drew yet: %d" % (UiTrackPanel.stat_refreshes - before))
	panel._flush_refresh()
	assert_eq(UiTrackPanel.stat_refreshes - before, 1, "one refresh for the two taps")
	assert_false(undo.disabled, "Undo shows the new pieces after the flush")
	assert_eq(build.label, track.build_label(), "Build says what is now so")
	var demolish: UiButton = panel.controls[&"demolish_last"]
	assert_false(demolish.disabled, "and Demolish too")


## A flush that comes late: the track is gone, or the panel is. This suite runs
## without frames, so the real call_deferred is only proven by the windowed bench
## (tests/ui/bench_track_tap.gd). Here the flush is called by hand, and a freed
## panel is checked to be gone (the engine drops a deferred call on a freed object).
func test_a_late_flush_after_the_track_is_gone_or_the_panel_is_freed_does_nothing() -> void:
	_open()
	UiTrackPanel.coalesce = true
	panel.request_refresh()
	panel.track = null
	panel._flush_refresh()
	assert_false(panel._dirty, "the ask is cleared and nothing was read from a missing track")
	panel.request_refresh()
	var gone: UiTrackPanel = panel
	panel = null
	gone.free()
	assert_false(is_instance_valid(gone), "a freed panel is not called again")
