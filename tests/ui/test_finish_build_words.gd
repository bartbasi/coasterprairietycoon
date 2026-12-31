# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The big Build button always has words: the long form when it fits ("Build 20
## pieces", "Place entrance"), then the short one ("Build 20", "Entrance"), on the
## cover screen, the phone and the open Fold5, at normal and at double text.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

const COVER: Array = ["cover", Vector2i(2316, 904), 2.6, 1]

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


func _open(device: Array, text: float) -> void:
	var park: Park = Fx.park(96)
	park.finance.add(park, "L01", 100000000)
	var ride_id: int = Fx.start(park, 20, 30, 0, 1, 3)
	for i: int in 5:
		assert_true(park.execute(TrackArea.track_build(ride_id, true, "straight")).ok)
	rig = Rig.new(park)
	var host: ToolHost = rig.host
	host.edit_track(ride_id)
	var track: TrackTool = host.track
	track.search_at_once = true
	Probe.use(device)
	UiScale.text_scale = text
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.refresh()


## The word the face shows, "" when only the icon shows.
func _word(button: UiButton) -> String:
	var font: Font = UiFont.bold() if button._bold() else UiFont.regular()
	var inner: float = button.size.x - UiScale.dp(4.0) * 2.0
	return str(button.fit_word(font, UiScale.sp(button.font_sp), inner)[0])


func test_the_short_words_are_made_from_the_long_ones() -> void:
	assert_eq(UiTrackPanel._short_build_words("Build 20 pieces"), PackedStringArray(["Build 20", "Build"]))
	assert_eq(UiTrackPanel._short_build_words("Build 1 piece"), PackedStringArray(["Build 1", "Build"]))
	assert_eq(UiTrackPanel._short_build_words("Place entrance"), PackedStringArray(["Entrance", "Entry"]))
	assert_eq(UiTrackPanel._short_build_words("Place exit"), PackedStringArray(["Exit"]))
	assert_eq(UiTrackPanel._short_build_words("Build and close"), PackedStringArray(["Close"]))
	assert_eq(UiTrackPanel._short_build_words("Build"), PackedStringArray())


func test_the_big_button_never_loses_its_words() -> void:
	for device: Array in [COVER, Probe.DEVICES[0], Probe.DEVICES[1]]:
		for text: float in [1.0, 2.0]:
			_open(device, text)
			var build: UiButton = panel.controls[&"build"] as UiButton
			var found: String = "%s at %d%%" % [device[0], roundi(text * 100.0)]
			for words: String in ["Build 20 pieces", "Build 9 pieces", "Place entrance", "Place exit", "Build station", "Build and close"]:
				build.label = words
				build.short_labels = UiTrackPanel._short_build_words(words)
				var shown: String = _word(build)
				print("    %s: '%s' shows '%s'" % [found, words, shown])
				assert_ne(shown, "", "%s: %s keeps words" % [found, words])
			after_each()


## After the finished route is built, "Circuit closed." has the good mark while
## the entrance has a spot, and the refused mark only when it has none.
func test_the_closed_circuit_has_the_good_mark_unless_the_entrance_has_no_room() -> void:
	_open(Probe.DEVICES[1], 1.0)
	(panel.controls[&"context"] as UiButton).pressed.emit()
	var guard: int = 0
	while panel.track.is_searching() and guard < 100:
		panel.track.frame(0)
		guard += 1
	panel.refresh()
	assert_true(panel.track.build(), "the finish builds")
	panel.refresh()
	assert_true(panel.track.gates != null and panel.track.gates.pending(), "the entrance is next")
	if not panel.track.gates.spots.is_empty():
		assert_eq(panel.strip.icon, &"check", "a spot for the entrance: the good mark")
	panel.track.gates.spots.clear()
	panel.track.gates._chosen = -1
	panel.track.gates._text = "No room for the entrance beside this ride."
	panel.refresh()
	assert_eq(panel.strip.icon, &"no", "no spot: a real refusal keeps its mark")
	assert_true(panel.strip.label.contains("No room for the entrance"), panel.strip.label)
