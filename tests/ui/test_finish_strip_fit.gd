# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The strip of Finish it for me with the longest words it can have (a price in
## the thousands, lifts on several climbs, brakes, a launch change, 20 pieces
## taken off) on the cover screen, the phone and the open Fold5, at normal and
## at double text: each line fits whole, nothing is cut with dots, and what is
## left out is left out from the end, the launch sentence first.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

const COVER: Array = ["cover", Vector2i(2316, 904), 2.6, 1]


## A finisher that has the longest answer ready at once.
class Longest extends TrackFinisher:
	static var steps: PackedStringArray = PackedStringArray()

	func step(_budget: int = STEP) -> bool:
		route = steps
		take_off = 20
		guess = {"passes": true, "suits": 100, "excitement": 540, "intensity": 410, "nausea": 220, "pieces": steps.size()}
		adds = {"chain": PackedInt32Array([4, 9, 13, 17]), "brakes": 1, "launch": 3.0, "off": 20, "trims": PackedInt32Array()}
		done = true
		return true

	func command() -> Dictionary:
		return TrackBuilder.route_command(_park, _ride_id, route)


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
	Longest.steps = TrackCloser.new(park, ride_id, false).run_all()
	track.finisher_factory = func(p: Park, id: int, style: int, variant: int) -> TrackFinisher: return Longest.new(p, id, style, variant)
	Probe.use(device)
	UiScale.text_scale = text
	panel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	track.changed.connect(panel.refresh)
	panel.refresh()


func _width(text: String, bold: bool) -> float:
	var font: Font = UiFont.bold() if bold else UiFont.regular()
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(14.0 if bold else 12.0)).x


func test_the_longest_finish_words_fit_whole_on_every_screen() -> void:
	for device: Array in [COVER, Probe.DEVICES[0], Probe.DEVICES[1]]:
		for text: float in [1.0, 2.0]:
			_open(device, text)
			(panel.controls[&"context"] as UiButton).pressed.emit()
			var guard: int = 0
			while panel.track.is_searching() and guard < 100:
				panel.track.frame(0)
				guard += 1
			for k: int in 3:
				panel.track.frame(0)
			panel.refresh()
			var found: String = "%s at %d%%" % [device[0], roundi(text * 100.0)]
			assert_true(panel.track.finish_state()["found"], found)
			var line1: String = panel.strip.label
			var line2: String = panel.strip.sub_label
			print("    %s: [%s] [%s]" % [found, line1, line2])
			var room: float = panel.strip.size.x - UiScale.dp(70.0)
			assert_false(line1.contains("...") or line2.contains("..."), "%s: no dots" % found)
			assert_true(_width(line1, true) <= room + 0.5, "%s: line 1 fits: %s" % [found, line1])
			assert_true(_width(line2, false) <= room + 0.5, "%s: line 2 fits: %s" % [found, line2])
			assert_true(line1.begins_with("Takes off all 5"), "%s: what is lost is said first: %s" % [found, line1])
			assert_true(line2.contains(" new pieces, $"), "%s: the pieces and the price stay: %s" % [found, line2])
			# Left out from the end: the launch sentence goes before the brakes,
			# and the brakes before the lifts.
			if line1.contains("launch"):
				assert_true(line1.contains("Adds brakes."), found)
			if line1.contains("Adds brakes."):
				assert_true(line1.contains("lifts on"), found)
			after_each()
