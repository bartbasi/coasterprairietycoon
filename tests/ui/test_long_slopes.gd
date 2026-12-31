# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Long and extra long slope changes in the track window: the piece says so in
## words in the strip, and the list behind a long press on Steep says what
## "Long" gives on each type.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

## Types with long slope changes, and the ones that also have extra long ones.
const LONG_TYPES: Array[String] = [
	"corkscrew_coaster", "flying_coaster", "hybrid_coaster", "hyper_coaster", "inverted_coaster",
	"launched_coaster", "looping_coaster", "outrider_coaster", "standup_coaster", "suspended_coaster",
	"vertical_drop_coaster", "wooden_coaster",
]
const XLONG_TYPES: Array[String] = ["hybrid_coaster", "hyper_coaster", "launched_coaster", "outrider_coaster", "vertical_drop_coaster"]

var park: Park
var rig: Variant
var panel: UiTrackPanel


func after_each() -> void:
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	if rig != null:
		rig.free_all()
	rig = null
	Probe.reset()
	UiScale.k = 1.0


func _open(def_id: String) -> TrackTool:
	if panel != null and is_instance_valid(panel):
		panel.free()
	if rig != null:
		rig.free_all()
	park = Fx.park(64, 0)
	rig = Rig.new(park)
	rig.host.start_track(def_id)
	var track: TrackTool = rig.host.track
	track.search_at_once = true
	var device: Array = Probe.DEVICES[0]
	Probe.use(device)
	panel = UiTrackPanel.new()
	panel.tools = rig.host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.refresh()
	(panel.controls[&"build"] as UiButton).pressed.emit()
	return track


func test_the_strip_says_long_and_extra_long() -> void:
	for def_id: String in LONG_TYPES:
		var track: TrackTool = _open(def_id)
		assert_true(track.ride_id != 0, "%s: station" % def_id)
		assert_eq(str(track.selection["size"]), "large", "%s starts on large, which picks the long ones" % def_id)
		track.select("slope", 1)
		var line: String = str(track.readout().get("line1", ""))
		assert_true(line.contains("long"), "%s: the strip says long: %s" % [def_id, line])
		assert_eq(line.contains("extra long"), XLONG_TYPES.has(def_id), "%s: extra long only where the type has it: %s" % [def_id, line])
		track.select("size", "medium")
		line = str(track.readout().get("line1", ""))
		assert_false(line.contains("long"), "%s: short slope changes after Short: %s" % [def_id, line])


func test_the_slope_list_names_long_and_extra_long() -> void:
	for def_id: String in ["looping_coaster", "hyper_coaster"]:
		_open(def_id)
		panel.show_slope_list(1)
		var words: PackedStringArray = PackedStringArray()
		for chip: UiButton in Probe.buttons(panel._tray):
			words.append(chip.label)
			if not chip.sub_label.is_empty():
				words.append(chip.sub_label)
		var all: String = " | ".join(words)
		assert_true(all.contains("Long slope changes"), "%s: a Long choice: %s" % [def_id, all])
		assert_true(all.contains("Short slope changes"), "%s: a Short choice: %s" % [def_id, all])
		assert_eq(all.contains("Extra long"), def_id == "hyper_coaster", "%s: Extra long where the type has it: %s" % [def_id, all])


func _first_slope(def_id: String) -> PackedStringArray:
	var track: TrackTool = _open(def_id)
	assert_true(track.ride_id != 0)
	var said: PackedStringArray = PackedStringArray()
	panel.hint.connect(func(text: String) -> void: said.append(text))
	(panel.controls[&"s1"] as UiButton).pressed.emit()
	return said


func test_the_long_slope_tip_is_said_once_for_each_type() -> void:
	var persist: bool = UiSettings.persist
	var before: PackedStringArray = UiSettings.tips_seen
	UiSettings.persist = false
	UiSettings.tips_seen = PackedStringArray()
	var first: PackedStringArray = _first_slope("hyper_coaster")
	assert_eq(first.size(), 1, "said on the first slope")
	assert_eq(first[0], "Slope changes are long on this coaster. Hold Steep for short ones.")
	assert_true(UiSettings.tip_seen("long_slopes_hyper_coaster"))
	assert_eq(_first_slope("hyper_coaster").size(), 0, "not again for the same type")
	assert_eq(_first_slope("looping_coaster").size(), 1, "once for the next type")
	assert_eq(_first_slope("junior_coaster").size(), 0, "a type with short slope changes says nothing")
	UiSettings.tips_seen = before
	UiSettings.persist = persist


func test_tip_marks_are_read_with_care() -> void:
	var before: PackedStringArray = UiSettings.tips_seen
	UiSettings.apply({"tips_seen": ["a", 3, "a", "", "b"]})
	assert_eq(UiSettings.tips_seen, PackedStringArray(["a", "b"]))
	UiSettings.apply({"tips_seen": "nope"})
	assert_eq(UiSettings.tips_seen, PackedStringArray(["a", "b"]), "a bad value is ignored")
	UiSettings.tips_seen = before
