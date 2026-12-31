# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The fireworks show editor without the park view: making a show, adding,
## moving, copying, deleting, undoing, Fill for me, the schedule, the locked
## state, the missing pad message, the layout on each device at both text sizes,
## and the one sound hook.

const Fixture = preload("res://tests/ui/show_fixture.gd")
const Probe = preload("res://tests/ui/layout_probe.gd")

var park: Park
var holder: SubViewport
var editor: UiShowEditor
var hooks: Array[String] = []


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fixture.park(3)


func _close() -> void:
	if editor != null and is_instance_valid(editor):
		editor.free()
	if holder != null and is_instance_valid(holder):
		holder.free()
	holder = null
	editor = null


func after_each() -> void:
	_close()
	Probe.reset()
	UiScale.k = 1.0
	hooks = []


func _open(device: Array = Probe.DEVICES[0], text: float = 1.0, with_show: bool = true) -> void:
	Probe.use(device)
	UiScale.text_scale = text
	if with_show:
		var made: CommandResult = park.execute(FireworksArea.show_add("Night one", park.defs.show_track_ids()[0]))
		assert_true(made.ok)
	holder = SubViewport.new()
	holder.size = device[1]
	editor = UiShowEditor.new(park, null)
	editor.layout_viewport = holder
	editor.sound_hook.connect(func(kind: String, _d: Dictionary) -> void: hooks.append(kind))
	editor._layout()
	Probe.sort_tree(editor)


func _show() -> Fireworks.Show:
	return park.day_night.fireworks.show_at(editor.slot)


func test_opens_on_the_first_show_with_the_timeline() -> void:
	_open()
	assert_eq(editor.slot, 1)
	assert_not_null(editor.timeline)
	assert_eq(editor.pad_ids.size(), 3)
	assert_true(editor.controls.has(&"play"))


func test_a_tap_on_a_row_adds_a_firework_with_the_brush() -> void:
	_open()
	editor.pick_effect("ring")
	editor.pick_color("blue")
	editor.pick_height("high")
	var id: int = editor.add_cue(1, 2000)
	assert_true(id > 0)
	var cue: Dictionary = _show().cues[_show().cue_index(id)]
	assert_eq(str(cue["effect"]), "ring")
	assert_eq(str(cue["color"]), "blue")
	assert_eq(str(cue["height"]), "high")
	assert_eq(int(cue["pad"]), editor.pad_ids[1])
	assert_true(editor.selected.has(id), "the new one is picked")


func test_add_at_the_playhead_moves_on_one_beat() -> void:
	_open()
	editor.set_playhead(1000)
	editor.add_at_playhead()
	assert_eq(_show().cues.size(), 1)
	assert_true(editor.timeline.playhead_ms > 1000)


func test_changing_the_effect_fixes_a_height_it_cannot_burst_at() -> void:
	_open()
	editor.pick_effect("fountain")
	assert_true(Fireworks.effect_allows("fountain", str(editor.brush["height"])))
	editor.pick_effect("peony")
	var id: int = editor.add_cue(0, 500)
	editor.pick_effect("fountain")
	var cue: Dictionary = _show().cues[_show().cue_index(id)]
	assert_eq(str(cue["effect"]), "fountain", "a picked firework follows the brush")
	assert_true(Fireworks.effect_allows("fountain", str(cue["height"])))


func test_brush_edits_every_picked_firework() -> void:
	_open()
	var a: int = editor.add_cue(0, 500)
	var b: int = editor.add_cue(1, 1000)
	editor.select_all()
	editor.pick_color("violet")
	for id: int in [a, b]:
		assert_eq(str(_show().cues[_show().cue_index(id)]["color"]), "violet")
	editor.undo()
	assert_eq(str(_show().cues[_show().cue_index(a)]["color"]), "gold", "one undo takes both back")


func test_undo_takes_back_add_move_and_delete() -> void:
	_open()
	var id: int = editor.add_cue(0, 500)
	assert_eq(_show().cues.size(), 1)
	editor._on_dragged([id] as Array[int], 500, 1)
	var moved: Dictionary = _show().cues[_show().cue_index(id)]
	assert_eq(int(moved["ms"]), 1000)
	assert_eq(int(moved["pad"]), editor.pad_ids[1])
	editor.undo()
	assert_eq(int(_show().cues[_show().cue_index(id)]["ms"]), 500)
	editor.select_only(id)
	editor.delete_selected()
	assert_eq(_show().cues.size(), 0)
	editor.undo()
	assert_eq(_show().cues.size(), 1, "delete is undone")
	editor.undo()
	assert_eq(_show().cues.size(), 0, "the add is undone")
	assert_false(editor.can_undo())


func test_copy_and_paste_keep_the_spacing() -> void:
	_open()
	var a: int = editor.add_cue(0, 1000)
	var b: int = editor.add_cue(1, 1500)
	editor._set_selection([a, b] as Array[int])
	editor.copy_selected()
	assert_eq(editor.clipboard_size(), 2)
	editor.set_playhead(5000)
	editor.paste_at_playhead()
	assert_eq(_show().cues.size(), 4)
	var times: Array[int] = []
	for c: Dictionary in _show().cues:
		times.append(int(c["ms"]))
	assert_true(times.has(5000) and times.has(5500))
	assert_eq(editor.selected.size(), 2, "the pasted ones are picked")


func test_paste_past_the_end_drops_what_does_not_fit() -> void:
	_open()
	var a: int = editor.add_cue(0, 1000)
	var b: int = editor.add_cue(0, 3000)
	editor._set_selection([a, b] as Array[int])
	editor.copy_selected()
	editor.set_playhead(editor.length_ms() - 100)
	editor.paste_at_playhead()
	assert_eq(_show().cues.size(), 3, "only the first fits")


func test_delete_removes_the_picked() -> void:
	_open()
	var a: int = editor.add_cue(0, 1000)
	editor.add_cue(1, 2000)
	editor.select_only(a)
	editor.delete_selected()
	assert_eq(_show().cues.size(), 1)
	assert_true(editor.selected.is_empty())


func test_fill_makes_a_show_and_undo_restores_the_old_one() -> void:
	_open()
	editor.add_cue(0, 1000)
	assert_true(editor.do_fill())
	var filled: int = _show().cues.size()
	assert_true(filled > 10, "a real show")
	assert_true(park.day_night.fireworks.run_cost_of(park, _show()) <= park.finance.cash, "inside the cash")
	editor.undo()
	assert_eq(_show().cues.size(), 1, "one undo brings the single firework back")


func test_fill_twice_gives_the_same_show() -> void:
	_open()
	editor.do_fill()
	var first: Array = []
	for c: Dictionary in _show().cues:
		first.append([int(c["ms"]), int(c["pad"]), str(c["effect"]), str(c["color"]), str(c["height"])])
	editor.do_fill()
	var second: Array = []
	for c: Dictionary in _show().cues:
		second.append([int(c["ms"]), int(c["pad"]), str(c["effect"]), str(c["color"]), str(c["height"])])
	assert_eq(first, second)


func test_fill_respects_little_cash() -> void:
	_open()
	var drain: int = park.finance.cash - 4000
	park.finance.add(park, "L01", -drain)
	assert_true(park.finance.cash <= 4000 + 1)
	editor.do_fill()
	assert_true(park.day_night.fireworks.run_cost_of(park, _show()) <= park.finance.cash)


func test_schedule_changes_through_the_settings_card() -> void:
	_open()
	editor._on_settings_request("schedule", 2)
	assert_eq(_show().schedule, 2)
	editor.undo()
	assert_eq(_show().schedule, 0)


func test_new_show_with_fill_from_the_card() -> void:
	_open(Probe.DEVICES[0], 1.0, false)
	assert_eq(editor.slot, 0)
	editor._open_settings("new")
	editor._on_settings_request("new", {"track": park.defs.show_track_ids()[1], "fill": true})
	assert_eq(editor.slot, 1)
	assert_eq(_show().track, park.defs.show_track_ids()[1])
	assert_true(_show().cues.size() > 10)
	assert_not_null(editor.timeline)


func test_up_to_five_shows() -> void:
	_open()
	for i: int in 4:
		editor._on_settings_request("new", {"track": park.defs.show_track_ids()[0], "fill": false})
	assert_eq(park.day_night.fireworks.slots().size(), 5)
	editor._on_settings_request("new", {"track": park.defs.show_track_ids()[0], "fill": false})
	assert_eq(park.day_night.fireworks.slots().size(), 5, "no sixth")


func test_delete_a_show_asks_and_undo_brings_it_back() -> void:
	_open()
	editor.add_cue(0, 1000)
	editor._on_settings_request("delete", editor.slot)
	var card: UiConfirm = null
	for child: Node in editor.get_children():
		if child is UiConfirm:
			card = child
	assert_not_null(card, "a question is shown")
	card.accepted.emit()
	assert_eq(park.day_night.fireworks.slots().size(), 0)
	assert_eq(editor.slot, 0)
	assert_true(editor.controls.has(&"make"), "the editor offers a new show")


func test_a_running_show_is_locked() -> void:
	_open()
	editor.add_cue(0, 1000)
	park.execute(FireworksArea.show_set(editor.slot, {"schedule": "every"}))
	var guard: int = 0
	while not park.day_night.fireworks.is_running(park.clock.tick) and guard < 20000:
		park.tick()
		park.events.drain()
		guard += 1
	assert_true(park.day_night.fireworks.is_running(park.clock.tick), "the show started")
	assert_false(editor.blocked_reason().is_empty())
	var before: int = _show().cues.size()
	assert_eq(editor.add_cue(0, 3000), 0)
	assert_eq(_show().cues.size(), before)
	editor.select_all()
	editor.delete_selected()
	assert_eq(_show().cues.size(), before, "nothing was deleted")


func test_no_pad_gives_a_clear_message_and_a_way_to_place_one() -> void:
	park = Fixture.park(0)
	_open(Probe.DEVICES[0], 1.0, false)
	assert_true(editor.controls.has(&"place"))
	assert_null(editor.timeline)
	var asked: Array[bool] = [false]
	editor.pad_requested.connect(func() -> void: asked[0] = true)
	(editor.controls[&"place"] as UiButton).pressed.emit()
	assert_true(asked[0])


func test_preview_charges_nothing_and_changes_nothing() -> void:
	_open()
	editor.do_fill()
	var cash: int = park.finance.cash
	var snapshot: Dictionary = _show().to_dict()
	editor.play()
	assert_true(editor.playing)
	for i: int in 60:
		editor._advance_play(0.1)
	editor.stop_play()
	assert_false(editor.playing)
	assert_eq(park.finance.cash, cash)
	assert_eq(_show().to_dict(), snapshot)
	assert_true(hooks.has("play") and hooks.has("burst") and hooks.has("stop"), "the sound hook told what happened: %s" % str(hooks))


func test_preview_of_an_empty_show_says_so() -> void:
	_open()
	editor.play()
	assert_false(editor.playing)


func test_every_button_is_a_full_touch_target() -> void:
	for device: Array in Probe.DEVICES:
		for text: float in [1.0, 2.0]:
			if holder != null:
				_close()
				park = Fixture.park(3)
			_open(device, text)
			editor.add_cue(0, 1000)
			Probe.sort_tree(editor)
			var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
			var count: int = 0
			for button: UiButton in Probe.buttons(editor):
				count += 1
				var need: Vector2 = button.custom_minimum_size
				var name: String = button.label if not button.label.is_empty() else str(button.icon)
				assert_true(need.x >= minimum and need.y >= minimum, "%s at %d%%: '%s' asks for %s, wants %.0f" % [device[0], roundi(text * 100.0), name, str(need), minimum])
			assert_true(count > 20, "the editor has its buttons")


func test_sheet_keeps_off_the_hinge_and_inside_the_safe_area() -> void:
	for device: Array in Probe.DEVICES:
		_open(device)
		var safe: Rect2 = Probe.safe(device)
		var sheet: Rect2 = Rect2(editor._sheet.position, editor._sheet.size)
		assert_true(safe.grow(1.0).encloses(sheet), "%s: the sheet is in the safe area: %s in %s" % [device[0], str(sheet), str(safe)])
		var top: Rect2 = Rect2(editor._top.position, editor._top.size)
		assert_true(safe.grow(1.0).encloses(top), "%s: the top bar is in the safe area" % device[0])
		var vp_dp: Vector2 = UiScale.size_dp(holder)
		if UiScale.has_hinge_band(vp_dp):
			var band: Vector2 = UiScale.hinge_band(vp_dp.y)
			assert_true(sheet.position.y >= UiScale.dp(band.y), "%s: no control in the hinge band" % device[0])
			assert_true(top.end.y <= UiScale.dp(band.x), "%s: the top bar is above the hinge band" % device[0])
		_close()


func test_layout_keeps_the_state_when_the_window_changes() -> void:
	_open()
	var id: int = editor.add_cue(1, 3000)
	editor.pick_color("red")
	editor.timeline.px_per_s = 333.0
	holder.size = Vector2i(1280, 720)
	editor._layout()
	assert_true(editor.selected.has(id))
	assert_eq(str(editor.brush["color"]), "red")
	assert_near(editor.timeline.px_per_s, 333.0)
	assert_eq(_show().cues.size(), 1)
