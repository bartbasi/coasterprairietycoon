# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Builds a fireworks show the way a player does, from nothing to a preview, at
## the size of a phone and of the open Fold5: the real screens and the real
## camera, with mouse and touch events pushed into the viewport. Nothing here
## sends a fireworks command itself. Needs a window:
##     bash scripts/gpu.sh 240 --path . --script res://tests/ui/finger_show.gd
## Options after "--": --device=fold,phone --out=user://finger_show/ --text=200
## Exit code 0 means every step worked on every device.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
const TRIES: int = 3

var _devices: PackedStringArray = PackedStringArray(["fold", "phone"])
var _out: String = "user://finger_show/"
var _text: float = 1.0
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
## Counts the steps and fails a run that did nothing or had no park screen.
var _guard: FingerGuard = FingerGuard.new("finger_show")
var _lost_focus: bool = false
var _device: String = ""
var _step: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--text="):
			_text = float(arg.trim_prefix("--text=")) / 100.0
	root.focus_exited.connect(func() -> void: _lost_focus = true)
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		var spec: Dictionary = DEVICES[device]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = roundi(_text * 100.0)
		UiSettings.apply_scale()
		for i: int in TRIES:
			var before: int = _failed
			_lost_focus = false
			await _try(device, spec["size"])
			if _failed == before or not _lost_focus or i == TRIES - 1:
				break
			print("finger_show: the window lost focus, trying again")
			_failed = before
	print("finger_show: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * 34))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _check(ok: bool, text: String) -> void:
	_guard.step()
	print("finger_show: %s %s: %s" % ["ok  " if ok else "FAIL", _device, text])
	if not ok:
		_failed += 1


func _try(device: String, size: Vector2i) -> void:
	_device = device
	_step = 0
	_sub = SubViewport.new()
	_sub.size = size
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	await _frames(1)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(4)
	var screen: UiParkScreen = _shell.park_screen
	if not _guard.loaded(_shell, "the park"):
		return
	var park: Park = screen.park
	var fw: Fireworks = park.day_night.fireworks
	# Three launch pads, placed with the park's own command (the pad tool is not under test here).
	var placed: int = 0
	var mid: Vector2i = Vector2i(park.world.width / 2, park.world.height / 2)
	for i: int in 30:
		if placed >= 3:
			break
		if park.execute(WorldArea.scenery_place(Fireworks.LAUNCH_PAD, mid.x - 6 + placed * 5 + (i % 2), mid.y + 4 + (i % 3), 0)).ok:
			placed += 1
	_check(placed == 3, "three launch pads are in the park")
	var pad_ids: PackedInt32Array = Fireworks.pad_ids(park)
	var cash: int = park.finance.cash
	# Open from the Park screen, as a player does.
	screen.open_manage("fireworks")
	await _frames(6)
	await _snap("1_page")
	var make: UiButton = _find(screen, "New show")
	_check(make != null and not make.disabled, "the Fireworks page offers New show")
	await _tap_button(make)
	await _frames(8)
	var editor: UiShowEditor = _editor(screen)
	_check(editor != null, "the editor opened")
	if editor == null:
		await _close()
		return
	_check(runner_paused(screen), "the game is paused while editing")
	await _snap("2_new_show_card")
	var first_track: ShowTrackDef = park.defs.show_track(park.defs.show_track_ids()[0])
	await _tap_button(_find(screen, first_track.name))
	await _tap_button(_find(screen, "Start empty"))
	await _frames(8)
	_check(fw.slots().size() == 1, "a show was made")
	var slot: int = fw.slots()[0]
	var timeline: UiShowTimeline = editor.timeline
	_check(timeline != null, "the timeline shows")
	await _snap("3_empty_timeline")
	# The timeline opens wide (about 8 bars on a phone, 12 on a fold). A player
	# who wants to place single fireworks zooms in.
	var bar_s: float = editor.half_beat_ms() * 8.0 / 1000.0
	var span: Vector2 = timeline.visible_range_ms()
	var bars_shown: float = (span.y - span.x) / 1000.0 / bar_s
	_check(absf(bars_shown - (8.0 if device == "phone" else 12.0)) < 2.0, "the timeline opens at about %d bars (%.1f)" % [8 if device == "phone" else 12, bars_shown])
	for zoom_tap: int in 3:
		await _tap_button(editor.controls[&"zoom_in"])
	# 1. Tap a row: a firework is added with the brush.
	await _tap_at(await _at_row(timeline, 0, 500))
	_check(fw.show_at(slot).cues.size() == 1, "a tap on a row adds a firework")
	# 2. Change effect and color with the strip, then add on another pad.
	await _tap_button(editor.controls[&"effect_ring"])
	await _tap_button(editor.controls[&"color_blue"])
	_check(str(fw.show_at(slot).cues[0]["effect"]) == "ring" and str(fw.show_at(slot).cues[0]["color"]) == "blue", "the strip changes the picked firework")
	await _tap_at(await _at_row(timeline, 1, 1000))
	await _tap_at(await _at_row(timeline, 2, 1500))
	_check(fw.show_at(slot).cues.size() == 3, "three fireworks")
	await _snap("4_three_cues")
	# 3. The Add button puts one at the playhead.
	await _tap_at(await _at_ruler(timeline, 2500))
	await _tap_button(editor.controls[&"add"])
	_check(fw.show_at(slot).cues.size() == 4, "Add here adds at the playhead")
	# 4. Drag a firework to a new time and pad.
	var moving: int = int(fw.show_at(slot).cues[2]["id"])
	var moving_ms: int = int(fw.show_at(slot).cues[2]["ms"])
	var moving_row: int = pad_ids.find(int(fw.show_at(slot).cues[2]["pad"]))
	editor.clear_selection()
	await _frames(2)
	await _tap_at(await _at_row(timeline, moving_row, moving_ms))
	var from: Vector2 = _tl(timeline, timeline.cue_center(moving))
	var to: Vector2 = from + Vector2(timeline.ppx() * 0.5, 0.0)
	await _drag_mouse(from, to)
	var moved: Dictionary = fw.show_at(slot).cues[fw.show_at(slot).cue_index(moving)]
	_check(int(moved["ms"]) > moving_ms, "a drag moves a firework in time")
	timeline.ensure_row_visible(0)
	await _frames(2)
	await _tap_at(_tl(timeline, timeline.gutter_point(0)))
	moved = fw.show_at(slot).cues[fw.show_at(slot).cue_index(moving)]
	_check(int(moved["pad"]) == pad_ids[0], "a tap on a pad number moves the picked firework there")
	# 5. Select two, copy and paste at a new playhead.
	await _tap_button(editor.controls[&"select"])
	await _tap_at(await _at_row(timeline, 1, 100))
	var ids: Array[int] = [int(fw.show_at(slot).cues[0]["id"]), int(fw.show_at(slot).cues[1]["id"])]
	for id: int in ids:
		var one: Dictionary = fw.show_at(slot).cues[fw.show_at(slot).cue_index(id)]
		await _tap_at(await _at_row(timeline, pad_ids.find(int(one["pad"])), int(one["ms"])))
	_check(editor.selected.size() == 2, "Select picks several")
	await _tap_button(editor.controls[&"copy"])
	await _tap_at(await _at_ruler(timeline, 3000))
	await _tap_button(editor.controls[&"paste"])
	_check(fw.show_at(slot).cues.size() == 6, "Paste adds the two copies")
	await _snap("5_pasted")
	# 6. Delete the pasted ones, then undo.
	print("finger_show: before delete: %d cues, %d picked, delete disabled %s, why '%s'" % [fw.show_at(slot).cues.size(), editor.selected.size(), str((editor.controls[&"delete"] as UiButton).disabled), editor.blocked_reason()])
	await _tap_button(editor.controls[&"delete"])
	_check(fw.show_at(slot).cues.size() == 4, "Delete takes out the picked")
	await _tap_button(editor.controls[&"undo"])
	_check(fw.show_at(slot).cues.size() == 6, "Undo brings them back")
	# 7. Pinch the time scale with two fingers.
	var before: float = timeline.px_per_s
	var c: Vector2 = _tl(timeline, Vector2(timeline.size.x * 0.5, timeline.size.y * 0.6))
	await _pinch(c, UiScale.dp(60.0), UiScale.dp(200.0))
	_check(timeline.px_per_s > before * 1.3, "a pinch zooms the timeline (%.0f to %.0f)" % [before, timeline.px_per_s])
	_check(fw.show_at(slot).cues.size() == 6, "a pinch changes no firework")
	# 8. Choose a schedule in the show card.
	await _tap_button(editor.controls[&"chip"])
	await _frames(4)
	await _snap("6_show_card")
	await _tap_button(_find(screen, "Every night"))
	_check(fw.show_at(slot).schedule == 1, "the schedule is set")
	await _tap_button(_find(editor._settings, "Fill for me"))
	await _frames(4)
	# With fireworks in the show, Fill asks first.
	var ask: UiConfirm = _confirm(screen)
	_check(ask != null, "Fill for me asks before it replaces a show")
	if ask != null:
		await _snap("7_fill_asks")
		await _tap_button(ask.accept_button)
	await _frames(6)
	var filled: int = fw.show_at(slot).cues.size()
	_check(filled > 20, "Fill for me made a show (%d fireworks)" % filled)
	_check(fw.run_cost_of(park, fw.show_at(slot)) <= park.finance.cash, "the filled show is inside the cash")
	await _snap("8_filled")
	# 9. Preview: dark sky, bursts in the park, nothing charged.
	timeline.playhead_ms = 0
	var cash_before_preview: int = park.finance.cash
	print("finger_show: cash %d, filled show %d fireworks" % [cash_before_preview, filled])
	await _tap_button(editor.controls[&"play"])
	_check(editor.playing, "Play starts the preview")
	await _frames(40)
	await _snap("9_preview_start")
	await _wait_s(3.0)
	await _snap("9_preview_bursts")
	_check(editor.launched() and editor.bursts_up >= 3, "bursts went up in the park view (%d)" % editor.bursts_up)
	_check(not editor._sheet.visible and editor._bar.visible, "the sheet folded to the slim bar")
	_check(editor.controls[&"stop"].size.y >= UiScale.dp(48.0) - 0.5, "Stop is a full touch target")
	await _tap_button(editor.controls[&"stop"])
	_check(not editor.playing, "Stop ends the preview")
	_check(editor._sheet.visible and not editor._bar.visible, "Stop brings the sheet back")
	await _frames(60)
	await _snap("10_after_stop")
	# A second look at a busy part of the show (the playhead is put there by the ruler's own setter).
	# The busiest 2.5 seconds of the show: a picture there has several full bursts.
	var busiest: int = 0
	var most: int = 0
	var cue_list: Array[Dictionary] = fw.show_at(slot).cues
	for start_cue: Dictionary in cue_list:
		var count: int = 0
		for other: Dictionary in cue_list:
			# Comets and fountains are not round bursts, so they do not count.
			if str(other["effect"]) in ["comet", "fountain"]:
				continue
			if int(other["ms"]) >= int(start_cue["ms"]) and int(other["ms"]) < int(start_cue["ms"]) + 2500:
				count += 1
		if count > most:
			most = count
			busiest = int(start_cue["ms"])
	editor.set_playhead(maxi(0, busiest - 600))
	var up_before: int = editor.bursts_up
	await _tap_button(editor.controls[&"play"])
	# The shells climb for a second or two, then bloom: look once they have.
	await _wait_s(3.4)
	await _snap("10_preview_busy")
	await _wait_s(0.9)
	await _snap("10_preview_busy_b")
	_check(editor.bursts_up - up_before >= 3, "at least three bursts went up in the busiest part (%d)" % (editor.bursts_up - up_before))
	await _tap_button(editor.controls[&"stop"])
	await _frames(30)
	_check(park.finance.cash == cash_before_preview, "the preview cost nothing")
	# 10. Done: the park is as it was.
	await _tap_button(editor.controls[&"done"])
	await _frames(10)
	_check(_editor(screen) == null, "Done closes the editor")
	_check(screen.frame.visible, "the HUD is back")
	_check(screen.runner.speed > 0, "the game runs again")
	await _snap("11_back_in_the_park")
	await _close()


func _pad_costs(park: Park, count: int) -> int:
	return park.defs.scenery_item(Fireworks.LAUNCH_PAD).build_cost * count


func runner_paused(screen: UiParkScreen) -> bool:
	return screen.runner.speed == 0


func _wait_s(seconds: float) -> void:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _editor(screen: UiParkScreen) -> UiShowEditor:
	for layer: Control in screen.layers:
		if is_instance_valid(layer) and layer is UiShowEditor:
			return layer
	return null


func _confirm(screen: UiParkScreen) -> UiConfirm:
	for layer: Control in screen.layers:
		if is_instance_valid(layer) and layer is UiConfirm:
			return layer
	return null


func _close() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


## The first visible button under the node with this label.
func _find(node: Node, text: String) -> UiButton:
	for button: UiButton in _buttons(node):
		if button.label == text and button.is_visible_in_tree():
			return button
	return null


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	if node is UiButton:
		out.append(node as UiButton)
	for child: Node in node.get_children():
		out.append_array(_buttons(child))
	return out


## A point in a pad row, scrolled into view first (a phone shows one or two
## rows), in viewport coordinates.
func _at_row(timeline: UiShowTimeline, row: int, ms: int) -> Vector2:
	timeline.ensure_row_visible(row)
	timeline.ensure_visible(ms)
	await _frames(2)
	return _tl(timeline, timeline.point_at(row, ms))


## A point on the ruler at a time, scrolled into view first.
func _at_ruler(timeline: UiShowTimeline, ms: int) -> Vector2:
	timeline.ensure_visible(ms)
	await _frames(2)
	return _tl(timeline, timeline.ruler_point(ms))


## A point of the timeline in viewport coordinates.
func _tl(timeline: UiShowTimeline, local: Vector2) -> Vector2:
	return timeline.get_global_transform() * local


func _mouse(at: Vector2, pressed: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = pressed
	_sub.push_input(e, true)


func _tap_at(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		_mouse(at, pressed)
		await _frames(2)
	await _frames(3)


func _tap_button(button: UiButton) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		_check(false, "a button was not there to tap")
		return
	# A strip that scrolls is scrolled to the button first, as a player would.
	var up: Node = button.get_parent()
	while up != null and not (up is ScrollContainer):
		up = up.get_parent()
	if up != null:
		(up as ScrollContainer).ensure_control_visible(button)
		await _frames(3)
	await _tap_at(button.get_global_rect().get_center())


## A drag with the mouse (what a finger becomes on a control).
func _drag_mouse(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	await _frames(2)
	for i: int in 14:
		var e: InputEventMouseMotion = InputEventMouseMotion.new()
		var p: Vector2 = from.lerp(to, float(i + 1) / 14.0)
		e.position = p
		e.global_position = p
		e.relative = (to - from) / 14.0
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		_sub.push_input(e, true)
		await _frames(1)
	_mouse(to, false)
	await _frames(6)


func _pinch(center: Vector2, from_half: float, to_half: float) -> void:
	for i: int in 2:
		var t: InputEventScreenTouch = InputEventScreenTouch.new()
		t.index = i
		t.pressed = true
		t.position = center + Vector2(from_half * (1.0 if i == 1 else -1.0), 0.0)
		_sub.push_input(t, true)
	await _frames(2)
	for step: int in 10:
		var half: float = lerpf(from_half, to_half, float(step + 1) / 10.0)
		for i: int in 2:
			var d: InputEventScreenDrag = InputEventScreenDrag.new()
			d.index = i
			d.position = center + Vector2(half * (1.0 if i == 1 else -1.0), 0.0)
			_sub.push_input(d, true)
		await _frames(1)
	for i: int in 2:
		var up: InputEventScreenTouch = InputEventScreenTouch.new()
		up.index = i
		up.pressed = false
		up.position = center
		_sub.push_input(up, true)
	await _frames(4)


func _snap(name_text: String) -> void:
	await _frames(3)
	_step += 1
	var suffix: String = "" if is_equal_approx(_text, 1.0) else "_t%d" % roundi(_text * 100.0)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s%s.png" % [_out, _device, name_text, suffix]))
