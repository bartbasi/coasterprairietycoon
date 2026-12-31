# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The preview of a show: the sheet folds down to one slim bar, and the camera
## frames the launch pads low in the free view with every burst of the show
## above them. Checked on a phone, a fold, the cover screen and a window, at
## both text sizes, by projecting the pads and burst centers with a camera rig
## the size of each screen.

const Fixture = preload("res://tests/ui/show_fixture.gd")
const Probe = preload("res://tests/ui/layout_probe.gd")

const DEVICES: Array[Array] = [
	["phone", Vector2i(2340, 1080), 3.0, 1],
	["fold", Vector2i(2176, 1812), 2.4, 1],
	["cover", Vector2i(2316, 904), 2.6, 1],
	["window", Vector2i(1280, 720), 1.0, 0],
]


## A camera rig that thinks it is on a screen of any size, outside the tree.
class FakeRig extends CameraRig:
	var fake: Vector2 = Vector2(1280.0, 720.0)

	func _viewport_size() -> Vector2:
		return fake


var park: Park
var holder: SubViewport
var editor: UiShowEditor


func after_each() -> void:
	if editor != null and is_instance_valid(editor):
		editor.free()
	if holder != null and is_instance_valid(holder):
		holder.free()
	editor = null
	holder = null
	Probe.reset()
	UiScale.k = 1.0


func _open(device: Array, text: float) -> void:
	if editor != null:
		after_each()
	Probe.use(device)
	UiScale.text_scale = text
	park = Fixture.park(3)
	assert_true(park.execute(FireworksArea.show_add("Night one", park.defs.show_track_ids()[0])).ok)
	holder = SubViewport.new()
	holder.size = device[1]
	editor = UiShowEditor.new(park, null)
	editor.layout_viewport = holder
	editor._layout()
	assert_true(editor.do_fill(), "Fill for me made a show")
	editor.play()
	assert_true(editor.playing)
	editor._layout()
	Probe.sort_tree(editor)


func _rig(device: Array) -> FakeRig:
	var rig: FakeRig = FakeRig.new()
	rig.px_per_dp = float(device[2])
	rig.fake = Vector2(device[1])
	rig._apply()
	return rig


func test_pads_and_bursts_of_a_filled_show_are_inside_the_free_view() -> void:
	for device: Array in DEVICES:
		for text: float in [1.0, 2.0]:
			_open(device, text)
			var tag: String = "%s at %d%%" % [device[0], roundi(text * 100.0)]
			var area: Rect2 = editor.view_rect()
			assert_true(area.size.y >= UiScale.dp(80.0), "%s: the free view has room: %s" % [tag, str(area)])
			var rig: FakeRig = _rig(device)
			var pads: Array[Vector3] = editor.pad_points()
			var bursts: Array[Dictionary] = editor.frame_bursts()
			assert_true(bursts.size() >= 3, "%s: the show has bursts" % tag)
			var ok: bool = UiShowFrame.fit(rig, area, pads, bursts, UiScale.dp(10.0), UiScale.dp(40.0))
			assert_true(ok, "%s: everything fits the free view" % tag)
			var ppm: float = rig.px_per_meter()
			for p: Vector3 in pads:
				assert_true(area.has_point(rig.to_screen(p)), "%s: the pad at %s is in the view %s" % [tag, str(rig.to_screen(p)), str(area)])
			var top_most: float = INF
			for b: Dictionary in bursts:
				var c: Vector2 = rig.to_screen(b["pos"] as Vector3)
				assert_true(area.has_point(c), "%s: a burst center %s is in the view %s" % [tag, str(c), str(area)])
				top_most = minf(top_most, c.y - float(b["radius"]) * ppm)
			assert_true(top_most >= area.position.y - 0.5, "%s: the highest burst with its radius is under the top edge" % tag)
			# The pads sit in the lower part of the view.
			for p: Vector3 in pads:
				assert_true(rig.to_screen(p).y > area.position.y + area.size.y * 0.5, "%s: the pads are low in the view" % tag)
			rig.free()


func test_the_sheet_folds_to_one_slim_bar_while_the_preview_plays() -> void:
	for device: Array in DEVICES:
		for text: float in [1.0, 2.0]:
			_open(device, text)
			var tag: String = "%s at %d%%" % [device[0], roundi(text * 100.0)]
			assert_false(editor._sheet.visible, "%s: the sheet is folded away" % tag)
			assert_true(editor._bar.visible, "%s: the bar shows" % tag)
			assert_true(editor._bar.size.y >= UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5, "%s: the bar is at least 48 dp tall: %.1f" % [tag, editor._bar.size.y])
			var safe: Rect2 = Probe.safe(device)
			assert_true(safe.grow(1.0).encloses(Rect2(editor._bar.position, editor._bar.size)), "%s: the bar is in the safe area" % tag)
			var stop: UiButton = editor.controls[&"stop"] as UiButton
			assert_true(stop.custom_minimum_size.y >= UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5)
			var vp_dp: Vector2 = UiScale.size_dp(holder)
			if UiScale.has_hinge_band(vp_dp):
				assert_true(editor._bar.position.y >= UiScale.dp(UiScale.hinge_band(vp_dp.y).y), "%s: the bar is below the hinge band" % tag)
			editor.stop_play()
			assert_true(editor._sheet.visible, "%s: Stop brings the sheet back" % tag)
			assert_false(editor._bar.visible, "%s: and folds the bar away" % tag)


func test_a_phone_keeps_its_top_bar_out_of_the_preview() -> void:
	_open(DEVICES[0], 1.0)
	assert_false(editor._top.visible)
	editor.stop_play()
	assert_true(editor._top.visible)


func test_the_scrub_line_jumps_the_preview() -> void:
	_open(DEVICES[1], 1.0)
	var scrub: UiShowOverview = editor.controls[&"scrub"] as UiShowOverview
	assert_true(scrub.single_row)
	editor.seek(30000)
	assert_true(editor.timeline.playhead_ms >= 29900)
	editor.seek(-5)
	assert_eq(editor.timeline.playhead_ms, 0)


func test_the_timeline_opens_at_about_eight_bars_on_a_phone_and_twelve_on_a_fold() -> void:
	for device: Array in DEVICES:
		_open(device, 1.0)
		editor.stop_play()
		editor._layout()
		Probe.sort_tree(editor)
		var line: UiShowTimeline = editor.timeline
		# The sheet is not in a tree here, so give the timeline the width its box would.
		line.size = Vector2(editor._sheet.size.x - UiScale.dp(12.0), UiScale.dp(200.0))
		var bar_s: float = editor.half_beat_ms() * 8.0 / 1000.0
		var span: Vector2 = line.visible_range_ms()
		var bars: float = (span.y - span.x) / 1000.0 / bar_s
		var want: float = 8.0 if UiScale.form_of(UiScale.size_dp(holder)) == UiScale.Form.COMPACT else 12.0
		assert_true(absf(bars - want) < 2.0, "%s shows %.1f bars, wanted about %.0f" % [device[0], bars, want])


func test_the_overview_moves_the_timeline_and_keeps_the_view_in_the_show() -> void:
	_open(DEVICES[1], 1.0)
	editor.stop_play()
	editor._layout()
	Probe.sort_tree(editor)
	var overview: UiShowOverview = editor.controls[&"overview"] as UiShowOverview
	assert_true(overview.custom_minimum_size.y >= UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5, "the overview is a full touch target on a fold")
	editor.timeline.size = Vector2(editor._sheet.size.x - UiScale.dp(12.0), UiScale.dp(200.0))
	overview.size = Vector2(editor.timeline.size.x, overview.custom_minimum_size.y)
	editor._on_overview_moved(editor.length_ms())
	var span: Vector2 = editor.timeline.visible_range_ms()
	assert_true(span.y <= float(editor.length_ms()) + 1.0 and span.x > 0.0, "the view stays inside the show: %s" % str(span))
	editor._on_overview_moved(0)
	assert_true(editor.timeline.visible_range_ms().x <= 1.0)
	assert_true(overview.window_to_ms > overview.window_from_ms)


func test_color_chips_say_the_color_in_full_and_wear_a_mark() -> void:
	_open(DEVICES[0], 1.0)
	editor.stop_play()
	for color: String in Fireworks.COLORS:
		var chip: UiButton = editor.controls[StringName("color_" + color)] as UiButton
		assert_eq(chip.label, UiShowWords.color_name(color))
		assert_true(chip.label.length() > 2, "%s is not a code" % chip.label)
		assert_eq(chip.icon, StringName("sw_" + color))
	editor.select_all()
	editor._refresh()
	assert_true(editor._color_label.text.begins_with("Color: "), "a picked firework names its color: %s" % editor._color_label.text)
