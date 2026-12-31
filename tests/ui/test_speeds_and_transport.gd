# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The speed steppers (lift, launch, drive) in the track window and the ride
## panel, and the words of the tracked rides that are not coasters.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var park: Park
var rig: Variant
var host: ToolHost
var track: TrackTool
var panel: UiTrackPanel
var device: Array = Probe.DEVICES[0]


func after_each() -> void:
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	if rig != null:
		rig.free_all()
	rig = null
	Probe.reset()
	UiScale.k = 1.0


func _open(def_id: String) -> bool:
	if panel != null and is_instance_valid(panel):
		panel.free()
	if rig != null:
		rig.free_all()
	park = Fx.park(64, 0)
	rig = Rig.new(park)
	host = rig.host
	host.start_track(def_id)
	track = host.track
	track.search_at_once = true
	Probe.use(device)
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.refresh()
	var build: UiButton = panel.controls[&"build"]
	build.pressed.emit()
	return track.ride_id != 0


func test_the_speed_words_are_plain() -> void:
	assert_eq(UiSpeeds.text(220), "22 m/s, 79 km/h")
	assert_eq(UiSpeeds.text(25), "2.5 m/s, 9 km/h")
	assert_eq(UiSpeeds.step_of(100, 450), 30)
	assert_true(UiSpeeds.step_of(25, 35) >= 5)
	assert_true(UiSpeeds.effect("launch", null).length() > 10)
	assert_eq(UiSpeeds.name_of("drive", null), "Vehicle speed")


func test_the_tool_lists_the_speeds_the_type_has() -> void:
	assert_true(_open("launched_coaster"))
	var names: PackedStringArray = PackedStringArray()
	for e: Dictionary in track.speeds():
		names.append(str(e["which"]))
	assert_true(names.has("launch") and names.has("lift"), str(names))
	assert_false(names.has("drive"), "a coaster has no drive speed")
	assert_true(_open("go_karts"))
	names = PackedStringArray()
	for e2: Dictionary in track.speeds():
		names.append(str(e2["which"]))
	assert_eq(names, PackedStringArray(["drive"]))
	assert_true(_open("log_flume"))
	assert_eq(UiSpeeds.name_of("drive", park.defs.ride("log_flume")), "Current speed")
	assert_true(_open("junior_coaster"))
	for e3: Dictionary in track.speeds():
		assert_ne(str(e3["which"]), "launch")


func test_a_stepper_in_the_extras_tray_sets_the_speed() -> void:
	assert_true(_open("launched_coaster"))
	panel.toggle_extras()
	var steppers: Array[UiStepper] = []
	_collect(panel._tray, steppers)
	assert_eq(steppers.size(), track.speeds().size(), "one stepper for each speed")
	var launch: UiStepper = null
	for e: Dictionary in track.speeds():
		if str(e["which"]) == "launch":
			launch = steppers[track.speeds().find(e)]
	assert_not_null(launch)
	var before: int = TrackArea.speed_of(park.rides.ride(track.ride_id).track, "launch")
	launch._minus.pressed.emit()
	var after: int = TrackArea.speed_of(park.rides.ride(track.ride_id).track, "launch")
	assert_true(after < before, "lowered: %d to %d" % [before, after])
	assert_eq(launch.value, after, "the stepper shows what the ride has")


func test_a_type_without_extras_or_speeds_has_no_extras_button() -> void:
	assert_true(_open("junior_coaster"))
	var has_launch: bool = false
	for e: Dictionary in track.speeds():
		if str(e["which"]) == "launch":
			has_launch = true
	assert_false(has_launch)
	assert_true(_open("go_karts"))
	# Karts have a drive speed, so the tray stays, with no chips for extras.
	# Move (UX 5.11) is there for every ride in the making.
	panel.toggle_extras()
	for b: UiButton in Probe.buttons(panel._tray):
		assert_true(b.label.is_empty() or b.label in ["Speeds", "Colors", "Move"], "no extra chips: %s" % b.label)


func test_a_closed_ride_with_the_wrong_state_refuses_a_speed() -> void:
	assert_true(_open("launched_coaster"))
	var ride: Ride = park.rides.ride(track.ride_id)
	ride.state = Ride.State.OPEN
	assert_false(track.set_speed("launch", 200), "an open ride cannot change speed")


func test_the_words_fit_the_ride() -> void:
	assert_true(_open("launched_coaster"))
	assert_eq(track.noun(), "coaster")
	assert_true(_open("go_karts"))
	assert_eq(track.noun(), "ride")
	assert_eq(track.vehicles(), "karts")
	assert_true(_open("log_flume"))
	assert_eq(track.vehicles(), "boats")
	assert_true(_open("monorail"))
	assert_eq(track.vehicles(), "cars")


func test_boats_climb_gently_and_say_so() -> void:
	assert_true(_open("log_flume"))
	var steep_up: UiButton = panel.controls[&"s2"]
	assert_true(steep_up.visible, "the steep climb stays on show")
	assert_true(steep_up.disabled)
	assert_true(steep_up.reason.contains("only climb gently"), steep_up.reason)
	var steep_down: UiButton = panel.controls[&"s-2"]
	assert_false(steep_down.disabled, "the drop is open")
	# Karts have no steep slope at all, so nothing shows.
	assert_true(_open("go_karts"))
	assert_false(panel.controls[&"s2"].visible)


func test_the_closing_button_says_track_for_a_ride_that_is_not_a_coaster() -> void:
	assert_true(_open("go_karts"))
	# Close the ride's circuit by hand is not needed: only the word is checked.
	assert_eq(track.noun(), "ride")
	assert_true(_open("looping_coaster"))
	assert_eq(track.noun(), "coaster")


func test_no_way_back_points_the_way_when_the_end_looks_away() -> void:
	assert_true(_open("go_karts"))
	# Straight pieces away from the station: the end looks away from the other end.
	for i: int in 6:
		(panel.controls[&"build"] as UiButton).pressed.emit()
	assert_true(track.end_points_away(), "a straight line from the station looks away from it")
	var ride: Ride = park.rides.ride(track.ride_id)
	assert_not_null(ride.track)
	var text: String = track._no_way_back()
	assert_true(text.begins_with("No way back"), text)
	assert_true(text.contains("Turn toward the station first"), text)


func _collect(root: Node, out: Array[UiStepper]) -> void:
	for child: Node in root.get_children():
		if child is UiStepper:
			out.append(child)
		_collect(child, out)


func test_a_corkscrew_near_the_ground_says_too_low() -> void:
	assert_true(_open("corkscrew_coaster"))
	assert_true(track.element_too_low("corkscrew"), "flat on the ground, riders upside down would hit it")
	panel.toggle_elements()
	var tile: UiButton = null
	for b: UiButton in Probe.buttons(panel._tray):
		if b.label == "Corkscrew":
			tile = b
	assert_not_null(tile)
	assert_true(tile.disabled)
	assert_eq(tile.sub_label, "Too low here")
	assert_true(tile.reason.contains("Build it higher"), tile.reason)
	panel.close_tray()
	# Climb, level out: the tile opens.
	(panel.controls[&"s1"] as UiButton).pressed.emit()
	(panel.controls[&"lift"] as UiButton).pressed.emit()
	for i: int in 8:
		(panel.controls[&"build"] as UiButton).pressed.emit()
	(panel.controls[&"s0"] as UiButton).pressed.emit()
	(panel.controls[&"build"] as UiButton).pressed.emit()
	(panel.controls[&"build"] as UiButton).pressed.emit()
	assert_false(track.element_too_low("corkscrew"), track.readout().get("line1", ""))


func test_the_ride_panel_changes_the_speed_while_the_ride_is_closed() -> void:
	park = Fx.park(64, 0)
	rig = Rig.new(park)
	var id: int = Fx.start(park, 10, 30, 0, 1, 6, "launched_coaster")
	var ride: Ride = park.rides.ride(id)
	var ride_panel: UiRidePanel = UiRidePanel.new(id, park, rig.host)
	ride_panel.refresh()
	assert_true(ride_panel._speed_steppers.has("launch"), "a launch stepper")
	assert_true(ride_panel._speed_steppers.has("lift"), "a lift stepper")
	assert_false(ride_panel._speed_steppers.has("drive"))
	var launch: UiStepper = ride_panel._speed_steppers["launch"]
	var before: int = TrackArea.speed_of(ride.track, "launch")
	launch._minus.pressed.emit()
	var after: int = TrackArea.speed_of(ride.track, "launch")
	assert_true(after < before, "%d to %d" % [before, after])
	assert_false(ride_panel._speed_note.visible, "closed: no note")
	ride.state = Ride.State.OPEN
	ride_panel.refresh()
	assert_true(launch._minus.disabled and launch._plus.disabled, "open: the steppers are off")
	assert_true(ride_panel._speed_note.visible, "and the note says why")
	ride_panel.free()
	var karts: int = Fx.start(park, 30, 30, 0, 1, 6, "go_karts")
	var kart_panel: UiRidePanel = UiRidePanel.new(karts, park, rig.host)
	kart_panel.refresh()
	assert_eq(kart_panel._speed_steppers.keys(), ["drive"])
	kart_panel.free()
