# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Elements tray stands inside the free view: it never reaches a button of the
## builder (the thumb columns included, UX 4.14), on the phone, the open Fold5, the
## cover and the window, at normal and large text. A button that stands in its way,
## on either side or in the middle, sends it under that button.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var rig: Variant
var panel: UiTrackPanel


func after_each() -> void:
	_close()
	UiScale.k = 1.0


func _close() -> void:
	if panel != null and is_instance_valid(panel):
		panel.free()
	panel = null
	if rig != null:
		rig.free_all()
	rig = null
	Probe.reset()


func _devices() -> Array[Array]:
	var devices: Array[Array] = Probe.DEVICES.duplicate()
	devices.append(["fold5", Vector2i(2176, 1812), 2.625, 1])
	devices.append(["cover5", Vector2i(2316, 904), 2.625, 1])
	return devices


func _open(device: Array, text: float) -> void:
	var park: Park = Fx.park(96)
	park.finance.add(park, "L01", 100000000)
	var ride_id: int = Fx.start(park, 20, 30, 0, 1, 3)
	for i: int in 5:
		assert_true(park.execute(TrackArea.track_build(ride_id, true, "straight")).ok)
	rig = Rig.new(park)
	rig.host.edit_track(ride_id)
	Probe.use(device)
	UiScale.text_scale = text
	panel = UiTrackPanel.new()
	panel.tools = rig.host
	panel.park = park
	panel.track = rig.host.track
	panel.rebuild(UiScale.form_of(Vector2(device[1]) / float(device[2])), false, Probe.safe(device))
	panel.refresh()


## What must hold for the open tray: inside the free view, over no button.
func _check(tag: String) -> void:
	assert_true(panel.has_tray(), "the tray is open: " + tag)
	var card: Rect2 = Rect2(panel._tray.position, panel._tray.size)
	var free: Rect2 = panel.free_view()
	assert_true(free.grow(0.5).encloses(card), "%s: the tray %s is inside the free view %s" % [tag, str(card), str(free)])
	for key: StringName in panel.controls:
		var other: UiButton = panel.controls[key] as UiButton
		if other == null or not other.visible or key == &"strip":
			continue
		var body: Rect2 = Rect2(other.position, other.size)
		assert_false(card.intersects(body), "%s: the tray %s is over %s %s" % [tag, str(card), str(key), str(body)])


func test_the_tray_stays_inside_the_free_view_and_clear_of_the_buttons() -> void:
	for device: Array in _devices():
		for text: float in [1.0, 1.3, 1.5, 2.0]:
			_open(device, text)
			panel.toggle_elements()
			_check("%s at %s" % [str(device[0]), str(text)])
			_close()


## A tray that was open before the fold is open after it, in the new shape, and the
## park screen's own "close the tray" of that frame does not shut it.
func test_a_tray_open_before_a_fold_is_open_after_it() -> void:
	var shapes: Array[Array] = [["fold5", Vector2i(2176, 1812), 2.625, 1], ["cover5", Vector2i(2316, 904), 2.625, 1]]
	for way: int in 2:
		for kind: String in ["elements", "extras", "sizes"]:
			var from: Array = shapes[way]
			var to: Array = shapes[1 - way]
			var tag: String = "%s, %s to %s" % [kind, str(from[0]), str(to[0])]
			_open(from, 1.0)
			match kind:
				"elements":
					panel.toggle_elements()
				"extras":
					panel.toggle_extras()
				_:
					panel.show_sizes(1)
			assert_true(panel.has_tray(), "open before: " + tag)
			Probe.use(to)
			panel.rebuild(UiScale.form_of(Vector2(to[1]) / float(to[2])), false, Probe.safe(to))
			panel.close_tray()
			assert_true(panel.has_tray(), "open after: " + tag)
			_check(tag)
			_close()


## A button of the top row at the left edge of the free view, at the right edge and
## in the middle: the tray is not pushed into a thumb column, it goes under the
## button.
func test_a_button_in_the_way_on_either_side_or_in_the_middle_sends_the_tray_under_it() -> void:
	for device: Array in _devices():
		for place: String in ["left", "right", "middle"]:
			_open(device, 1.0)
			var free: Rect2 = panel.free_view()
			var button: UiButton = panel.controls[&"pause"] as UiButton
			var y: float = free.position.y
			match place:
				"left":
					button.position = Vector2(free.position.x, y)
				"right":
					button.position = Vector2(free.end.x - button.size.x, y)
				_:
					button.position = Vector2(free.get_center().x - button.size.x * 0.5, y)
			button.visible = true
			panel.toggle_elements()
			var tag: String = "%s, button at the %s" % [str(device[0]), place]
			_check(tag)
			_close()
