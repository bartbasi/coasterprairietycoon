# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The track window puts every control where UX 4.5 says, at the size it gives,
## inside the safe area and with no two controls overlapping, for the phone,
## the Fold5 inner screen and a Windows window, with the build hand on either side.

const Probe = preload("res://tests/ui/layout_probe.gd")


func after_each() -> void:
	Probe.reset()
	UiScale.k = 1.0


func _panel(device: Array, mirror: bool) -> UiTrackPanel:
	Probe.use(device)
	var form: int = UiScale.form_of(Vector2(device[1]) / float(device[2]))
	var panel: UiTrackPanel = UiTrackPanel.new()
	panel.rebuild(form, mirror, Probe.safe(device))
	return panel


func _rect(button: Control) -> Rect2:
	return Rect2(button.position, button.size)


func test_every_control_is_inside_the_safe_area() -> void:
	for device: Array in Probe.DEVICES:
		for mirror: bool in [false, true]:
			var panel: UiTrackPanel = _panel(device, mirror)
			var safe: Rect2 = Probe.safe(device)
			for id: StringName in panel.controls:
				var rect: Rect2 = _rect(panel.controls[id])
				assert_true(safe.encloses(rect.grow(-0.5)), "%s mirror=%s: %s %s is outside %s" % [device[0], str(mirror), str(id), str(rect), str(safe)])
			panel.free()


func test_no_two_controls_overlap() -> void:
	for device: Array in Probe.DEVICES:
		for mirror: bool in [false, true]:
			var panel: UiTrackPanel = _panel(device, mirror)
			var ids: Array = panel.controls.keys()
			for i: int in ids.size():
				for j: int in range(i + 1, ids.size()):
					var a: Rect2 = _rect(panel.controls[ids[i]])
					var b: Rect2 = _rect(panel.controls[ids[j]])
					var overlap: Rect2 = a.intersection(b)
					assert_false(overlap.size.x > 1.0 and overlap.size.y > 1.0, "%s mirror=%s: %s overlaps %s" % [device[0], str(mirror), str(ids[i]), str(ids[j])])
			panel.free()


func test_sizes_match_the_spec() -> void:
	var sizes: Dictionary = {
		"phone": {&"build": Vector2(96, 96), &"undo": Vector2(64, 64), &"t0": Vector2(64, 64), &"context": Vector2(200, 48), &"close": Vector2(48, 48), &"s1": Vector2(64, 52)},
		"fold": {&"build": Vector2(112, 112), &"undo": Vector2(72, 72), &"t0": Vector2(72, 72), &"context": Vector2(224, 56), &"close": Vector2(56, 56), &"s1": Vector2(72, 60)},
		"window": {&"build": Vector2(112, 96), &"undo": Vector2(64, 64), &"t0": Vector2(64, 64), &"context": Vector2(204, 48), &"close": Vector2(48, 48), &"s1": Vector2(64, 52)},
	}
	for device: Array in Probe.DEVICES:
		var panel: UiTrackPanel = _panel(device, false)
		var want: Dictionary = sizes[device[0]]
		for id: StringName in want:
			var got: Vector2 = panel.controls[id].size / UiScale.k
			assert_near(got.x, (want[id] as Vector2).x, 1.0, "%s %s width" % [device[0], str(id)])
			assert_near(got.y, (want[id] as Vector2).y, 1.0, "%s %s height" % [device[0], str(id)])
		panel.free()


func test_build_sits_at_the_bottom_corner_of_the_thumb_side() -> void:
	for device: Array in Probe.DEVICES:
		var safe: Rect2 = Probe.safe(device)
		var right: UiTrackPanel = _panel(device, false)
		var left: UiTrackPanel = _panel(device, true)
		var margin: float = UiScale.dp(20.0 if device[0] != "window" else 40.0)
		var build_right: Rect2 = _rect(right.controls[&"build"])
		var build_left: Rect2 = _rect(left.controls[&"build"])
		assert_true(build_right.get_center().x > safe.get_center().x, "%s build on the right" % device[0])
		assert_true(build_left.get_center().x < safe.get_center().x, "%s build on the left when mirrored" % device[0])
		assert_true(safe.end.y - build_right.end.y < margin * 2.0, "%s build near the bottom" % device[0])
		right.free()
		left.free()


func test_free_view_is_a_real_rectangle_between_the_groups() -> void:
	for device: Array in Probe.DEVICES:
		var panel: UiTrackPanel = _panel(device, false)
		var free: Rect2 = panel.free_view()
		var safe: Rect2 = Probe.safe(device)
		assert_true(safe.encloses(free), "%s free view is inside the safe area" % device[0])
		assert_true(free.size.x > safe.size.x * 0.3, "%s free view is wide enough" % device[0])
		assert_true(free.size.y > safe.size.y * 0.3, "%s free view is tall enough" % device[0])
		panel.free()
