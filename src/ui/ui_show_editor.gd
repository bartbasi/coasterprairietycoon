# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiShowEditor
extends Control
## The fireworks show editor (DESIGN 19.3, UX 13). A sheet at the bottom with
## the transport, the brush strip and the timeline. Above it the park shows its
## launch pads with their numbers. The game is paused while it is open.
##
## The player taps a row to add a firework with the brush, taps a cue to pick
## it, drags a cue to move it, and long presses for Copy, Paste and Delete. The
## brush strip changes the brush, and the picked cues too. Add puts a firework
## at the playhead and moves the playhead on one beat. Play shows the show over
## the park at night. The editor only reads the park and sends the fireworks
## commands (FireworksArea). Nothing here changes the park any other way. Its
## own undo keeps the inverse commands the commands give back.
##
## Sound hooks in at sound_hook: "play" and "stop" with the track and the
## position, and "burst" with every cue as it fires (the launch dictionary of
## Fireworks.cue_launch). The music does not exist yet, so the preview plays in
## silence and a later change only has to connect that signal.

signal closed
## The player has no launch pad and asked to place one.
signal pad_requested
## A card or menu for the park screen to stack on top of everything, so the
## editor never has buttons under a card that cover them. With nobody
## listening, the editor holds the card itself.
signal layer_requested(layer: Control)
## The one place sound hooks in: kind "play" {track, slot, position_s},
## "stop" {track, slot}, "burst" {the launch of a cue}.
signal sound_hook(kind: String, data: Dictionary)

const UNDO_KEPT: int = 60
const MESSAGE_S: float = 4.0
const DARK_S: float = 0.8
## The sky keeps drawing this long after the last burst, so it can fade.
const SKY_TAIL_S: float = 4.5
## Leave this much of the screen for the park above the sheet on a phone.
const VIEW_MIN_DP: float = 112.0

var park: Park
var view: ParkView
var slot: int = 0
var timeline: UiShowTimeline
## The buttons by name, for tests and the touch script.
var controls: Dictionary[StringName, Control] = {}
## The brush: what a new firework looks like.
var brush: Dictionary = {"effect": "peony", "color": "gold", "height": "mid"}
var pad_ids: PackedInt32Array = PackedInt32Array()
var selected: Dictionary[int, bool] = {}
var playing: bool = false

var _top: HBoxContainer
var _sheet: PanelContainer
var _sheet_box: VBoxContainer
## The slim bar the sheet folds down to while a preview plays: Stop, the time,
## and a scrub line with the fireworks as dots.
var _bar: PanelContainer = null
var _bar_time: Label = null
var _scrub: UiShowOverview = null
## The thin overview of the whole show above the timeline.
var _overview: UiShowOverview = null
var _color_label: Label = null
var _zoom_pending: bool = true
var _brush_scroll: ScrollContainer
var _chip: UiButton
var _time_label: Label
var _message: PanelContainer
var _message_label: Label
var _message_left: float = 0.0
var _undo: Array[Dictionary] = []
var _group: Array = []
var _clip: Array[Dictionary] = []
var _brush_buttons: Dictionary[String, UiButton] = {}
var _old_sink: Callable = Callable()
var _restored: bool = false
# The view as it was, to put back.
var _cam_focus: Vector3 = Vector3.ZERO
var _cam_zoom: float = 24.0
var _real_dark: float = 0.0
var _dark: float = 0.0
var _dark_target: float = 0.0
var _dark_on: bool = false
# The sky clock: game seconds for the bursts of the preview and of a tap.
var _base_s: float = 0.0
var _sky_t: float = 0.0
var _sky_hold: float = 0.0
var _launched: bool = false
## How many bursts the preview has sent up since the editor opened.
var bursts_up: int = 0
var _play_ms: float = 0.0
var _play_from_ms: int = 0
var _play_start_tick: int = 0
var _fired_to: int = 0
var _settings: UiShowSettings = null
var _last_min_h: float = 0.0
## Tests lay the editor out in a viewport that is not in the scene tree.
var layout_viewport: Viewport = null


func _init(shown_park: Park = null, shown_view: ParkView = null, first_slot: int = 0) -> void:
	park = shown_park
	view = shown_view
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_priority = 100
	if park == null:
		return
	var fw: Fireworks = park.day_night.fireworks
	slot = first_slot if fw.show_at(first_slot) != null else (fw.slots()[0] if not fw.slots().is_empty() else 0)
	pad_ids = Fireworks.pad_ids(park)
	_base_s = float(park.clock.tick) / float(SimClock.TICKS_PER_SECOND)
	_build()


func _ready() -> void:
	if park == null:
		return
	_old_sink = UiButton.hint_sink
	UiButton.hint_sink = _say
	get_viewport().size_changed.connect(_relayout)
	if view != null:
		var rig: CameraRig = view.camera()
		_cam_focus = rig.focus
		_cam_zoom = rig.zoom_dp
		_real_dark = DayNight.darkness(park.clock.tick, 0.0, rig.reduce_motion)
		_dark = _real_dark
	_refresh()
	_layout()
	_frame_pads()
	if slot == 0 and not pad_ids.is_empty():
		_open_settings.call_deferred("new")
	elif _locked():
		_say.call_deferred("This show is going up in the park right now. You can look, and change it when it ends.")


func _exit_tree() -> void:
	_restore()
	if _settings != null and is_instance_valid(_settings) and _settings.get_parent() != self:
		_settings.queue_free()


func _add_layer(node: Control) -> void:
	if layer_requested.get_connections().is_empty():
		add_child(node)
	else:
		layer_requested.emit(node)


## Puts the park view back as it was: the camera, the light, an empty sky.
func _restore() -> void:
	if _restored:
		return
	_restored = true
	if UiButton.hint_sink == _say:
		UiButton.hint_sink = _old_sink
	if park == null or view == null or not is_instance_valid(view):
		return
	if playing:
		sound_hook.emit("stop", {"track": _show().track if _show() != null else "", "slot": slot})
		playing = false
	var rig: CameraRig = view.camera()
	if rig != null:
		rig.focus_on(_cam_focus, true)
		rig.set_zoom(_cam_zoom)
	if _dark_on or _dark != _real_dark:
		view.restore_night()
	view.hold_sky(false)
	_dark_on = false


# Reads --------------------------------------------------------------------------

func _fw() -> Fireworks:
	return park.day_night.fireworks


func _show() -> Fireworks.Show:
	return _fw().show_at(slot)


func _track() -> ShowTrackDef:
	var s: Fireworks.Show = _show()
	return park.defs.show_track(s.track) if s != null else null


func length_ms() -> int:
	var t: ShowTrackDef = _track()
	return t.length_s * 1000 if t != null else 60000


func half_beat_ms() -> float:
	var t: ShowTrackDef = _track()
	return t.half_beat_ms() if t != null else 250.0


## True while the show is going up in the park, which locks it.
func _locked() -> bool:
	return slot != 0 and _fw().run_slot == slot and _fw().is_running(park.clock.tick)


## Why nothing can be changed now, or "".
func blocked_reason() -> String:
	if slot == 0:
		return "Make a show first."
	if playing:
		return "Stop the preview first."
	if _locked():
		return "This show is going up in the park right now."
	return ""


func selected_ids() -> Array[int]:
	var out: Array[int] = []
	var s: Fireworks.Show = _show()
	if s == null:
		return out
	for c: Dictionary in s.cues:
		if selected.has(int(c["id"])):
			out.append(int(c["id"]))
	return out


## True once a burst has gone up in the park view in this editor.
func launched() -> bool:
	return _launched


func can_undo() -> bool:
	return not _undo.is_empty()


func clipboard_size() -> int:
	return _clip.size()


# Building the screen -------------------------------------------------------------

## A width in dp for a chip with a word. A chip that grows past 1.85 times its
## height puts the icon beside the word, so that icon needs room too.
static func _fit_w(text: String, sp: float = 12.0, extra_dp: float = 18.0, min_dp: float = 64.0, with_icon: bool = true) -> float:
	return UiShowWords.fit_width(text, sp, extra_dp, min_dp, with_icon)


func _build() -> void:
	for child: Node in get_children():
		if child != _settings:
			remove_child(child)
			child.queue_free()
	controls.clear()
	_brush_buttons.clear()
	timeline = null
	_brush_scroll = null
	_top = UiKit.hbox(8.0)
	add_child(_top)
	_chip = UiKit.button("", UiButton.Look.NORMAL, &"fireworks", 160.0, 56.0)
	_chip.stacked = true
	_chip.font_sp = 15.0
	_chip.fit_text = false
	_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chip.pressed.connect(func() -> void: _open_settings("edit" if slot != 0 else "new"))
	_top.add_child(_chip)
	controls[&"chip"] = _chip
	var done: UiButton = UiKit.primary("Done", &"check")
	done.inline = true
	done.pressed.connect(close)
	_top.add_child(done)
	controls[&"done"] = done
	_sheet = UiKit.card(UiPal.PAPER, 6.0, Color(0, 0, 0, 0), 18.0)
	add_child(_sheet)
	_sheet_box = UiKit.vbox(4.0)
	_sheet.add_child(_sheet_box)
	if pad_ids.is_empty():
		_build_no_pad()
	elif slot == 0:
		_build_no_show()
	else:
		_build_editor()
	_message = UiKit.card(UiPal.NIGHT, 8.0, Color(0, 0, 0, 0), 14.0)
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.visible = false
	_message_label = UiKit.label("", 14.0, UiPal.PAPER)
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_child(_message_label)
	add_child(_message)
	_refresh()


func _build_no_pad() -> void:
	var words: String = "A show needs a launch pad to fire from. Your park has none yet."
	if park.day_night.fireworks.slots().size() > 0:
		words += " Your shows are saved. They fire again once a pad is placed."
	_sheet_box.add_child(UiKit.heading("No launch pad"))
	_sheet_box.add_child(UiKit.label(words, 14.0))
	if UiShowWords.can_place_pad(park):
		var go: UiButton = UiKit.primary("Go and place one", &"fireworks")
		go.pressed.connect(func() -> void: pad_requested.emit())
		_sheet_box.add_child(go)
		controls[&"place"] = go
	else:
		_sheet_box.add_child(UiKit.label("Launch pads are not open to you in this park yet.", 14.0, UiPal.SOFT))


func _build_no_show() -> void:
	_sheet_box.add_child(UiKit.heading("No show yet"))
	_sheet_box.add_child(UiKit.label("A show is music and a list of fireworks. Make one, then tap the rows to add fireworks, or let the game fill it for you.", 14.0))
	var make: UiButton = UiKit.primary("Make a show", &"plus")
	make.pressed.connect(func() -> void: _open_settings("new"))
	_sheet_box.add_child(make)
	controls[&"make"] = make


func _build_editor() -> void:
	# The transport strip. Play and Add here stay put on the left; the rest scrolls.
	var pinned: HBoxContainer = UiKit.hbox(6.0)
	var strip: HBoxContainer = UiKit.hbox(6.0)
	var play: UiButton = UiKit.button("Play", UiButton.Look.PRIMARY, &"play", 120.0, 56.0)
	play.font_sp = 16.0
	play.pressed.connect(toggle_play)
	pinned.add_child(play)
	controls[&"play"] = play
	var add: UiButton = _tool("Add here", &"plus", add_at_playhead, maxf(84.0, _fit_w("Add here")), 56.0)
	add.tone = &"mint"
	pinned.add_child(add)
	controls[&"add"] = add
	_time_label = UiKit.label("0:00", 16.0, UiPal.INK, true, false)
	_time_label.custom_minimum_size.x = UiFont.bold().get_string_size("0:00.0 of 3:00", HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(16.0)).x + UiScale.dp(8.0)
	_time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	strip.add_child(_time_label)
	strip.add_child(_tool_into(&"fill", "Fill for me", &"star", fill_for_me, _fit_w("Fill for me")))
	strip.add_child(_tool_into(&"undo", "Undo", &"undo", undo))
	strip.add_child(_tool_into(&"select", "Select", &"select_box", toggle_select, maxf(_fit_w("Select"), _fit_w("200 picked"))))
	strip.add_child(_tool_into(&"copy", "Copy", &"copy", copy_selected))
	strip.add_child(_tool_into(&"paste", "Paste", &"paste", paste_at_playhead))
	strip.add_child(_tool_into(&"delete", "Delete", &"trash", delete_selected))
	strip.add_child(_tool_into(&"snap", "Half beat", &"", toggle_snap, maxf(_fit_w("Half beat", 12.0, 18.0, 64.0, false), _fit_w("0.1 second", 12.0, 18.0, 64.0, false))))
	strip.add_child(_tool_into(&"start", "Start", &"to_start", func() -> void: set_playhead(0)))
	strip.add_child(_tool_into(&"zoom_out", "Zoom out", &"zoom_out", func() -> void: timeline.zoom_centered(1.0 / 1.4)))
	strip.add_child(_tool_into(&"zoom_in", "Zoom in", &"zoom_in", func() -> void: timeline.zoom_centered(1.4)))
	var transport: ScrollContainer = _strip(strip, 56.0)
	transport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var transport_row: HBoxContainer = UiKit.hbox(6.0)
	transport_row.add_child(pinned)
	transport_row.add_child(transport)
	_sheet_box.add_child(transport_row)
	controls[&"transport_row"] = transport_row
	controls[&"transport"] = transport
	# The brush strip.
	var bar: HBoxContainer = UiKit.hbox(6.0)
	bar.add_child(_group_label("Effect"))
	for effect: String in Fireworks.EFFECTS:
		var name: String = UiShowWords.effect_name(effect)
		var chip: UiButton = UiKit.button(name, UiButton.Look.CHIP, UiShowIcons.of_effect(effect), _fit_w(name), 48.0)
		chip.font_sp = 12.0
		chip.pressed.connect(pick_effect.bind(effect))
		bar.add_child(chip)
		_brush_buttons["e:" + effect] = chip
		controls[StringName("effect_" + effect)] = chip
	_color_label = _group_label("Color")
	_color_label.custom_minimum_size.x = UiFont.bold().get_string_size("Color: Violet", HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(12.0)).x + UiScale.dp(6.0)
	bar.add_child(_color_label)
	for color: String in Fireworks.COLORS:
		var swatch: UiSwatchButton = UiSwatchButton.new(color)
		swatch.pressed.connect(pick_color.bind(color))
		bar.add_child(swatch)
		_brush_buttons["c:" + color] = swatch
		controls[StringName("color_" + color)] = swatch
	bar.add_child(_group_label("Height"))
	for height: String in Fireworks.HEIGHTS:
		var hname: String = UiShowWords.height_name(height)
		var hchip: UiButton = UiKit.button(hname, UiButton.Look.CHIP, &"", _fit_w(hname, 14.0, 22.0, 64.0, false), 48.0)
		hchip.pressed.connect(pick_height.bind(height))
		bar.add_child(hchip)
		_brush_buttons["h:" + height] = hchip
		controls[StringName("height_" + height)] = hchip
	_brush_scroll = _strip(bar, 48.0)
	_sheet_box.add_child(_brush_scroll)
	# The thin overview of the whole show, and the timeline under it.
	_overview = UiShowOverview.new()
	_overview.moved.connect(_on_overview_moved)
	_sheet_box.add_child(_overview)
	controls[&"overview"] = _overview
	timeline = UiShowTimeline.new()
	timeline.empty_tapped.connect(_on_empty_tapped)
	timeline.cue_tapped.connect(_on_cue_tapped)
	timeline.cluster_tapped.connect(_on_cluster_tapped)
	timeline.cue_long_pressed.connect(_on_cue_long)
	timeline.empty_long_pressed.connect(_on_empty_long)
	timeline.cues_dragged.connect(_on_dragged)
	timeline.playhead_moved.connect(_on_playhead_moved)
	timeline.pad_picked.connect(_on_pad_picked)
	timeline.marquee_picked.connect(_on_marquee)
	timeline.view_changed.connect(_sync_overview)
	_sheet_box.add_child(timeline)
	controls[&"timeline"] = timeline
	_build_bar()
	_sync(true)


## The slim preview bar, hidden until a preview plays.
func _build_bar() -> void:
	_bar = UiKit.card(UiPal.PAPER, 6.0, Color(0, 0, 0, 0), 18.0)
	_bar.visible = false
	var row: HBoxContainer = UiKit.hbox(8.0)
	var stop: UiButton = UiKit.button("Stop", UiButton.Look.PRIMARY, &"stop", 96.0, 48.0)
	stop.font_sp = 16.0
	stop.inline = true
	stop.pressed.connect(stop_play)
	row.add_child(stop)
	controls[&"stop"] = stop
	_bar_time = UiKit.label("0:00", 16.0, UiPal.INK, true, false)
	_bar_time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bar_time.custom_minimum_size.x = UiFont.bold().get_string_size("0:00.0 of 3:00", HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(16.0)).x + UiScale.dp(8.0)
	row.add_child(_bar_time)
	_scrub = UiShowOverview.new()
	_scrub.show_window = false
	_scrub.single_row = true
	_scrub.line_dp = 16.0
	_scrub.height_dp = 48.0
	_scrub.moved.connect(_on_scrub_moved)
	_scrub.released.connect(_on_scrub_released)
	row.add_child(_scrub)
	controls[&"scrub"] = _scrub
	_bar.add_child(row)
	add_child(_bar)


func _group_label(text: String) -> Label:
	var label: Label = UiKit.label(text, 12.0, UiPal.SOFT, true, false)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(0.0, UiScale.dp(48.0))
	return label


func _strip(row: HBoxContainer, height_dp: float) -> ScrollContainer:
	var scroll: ScrollContainer = UiKit.scroll(true)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.custom_minimum_size.y = UiScale.dp(height_dp + 2.0)
	scroll.add_child(row)
	return scroll


## An icon over a word, 48 dp tall.
func _tool(text: String, icon: StringName, call: Callable, width_dp: float = 0.0, height_dp: float = 48.0) -> UiButton:
	var button: UiButton = UiKit.button(text, UiButton.Look.CHIP, icon, width_dp if width_dp > 0.0 else _fit_w(text), height_dp)
	button.font_sp = 12.0
	button.pressed.connect(call)
	return button


func _tool_into(key: StringName, text: String, icon: StringName, call: Callable, width_dp: float = 0.0) -> UiButton:
	var button: UiButton = _tool(text, icon, call, width_dp)
	controls[key] = button
	return button


# Layout --------------------------------------------------------------------------

func _relayout() -> void:
	if not is_inside_tree():
		return
	_refresh()
	_layout()
	_frame_pads()


func _vp() -> Viewport:
	return layout_viewport if layout_viewport != null else (get_viewport() if is_inside_tree() else null)


func _layout() -> void:
	var vp: Viewport = _vp()
	if _top == null or vp == null:
		return
	var safe: Rect2 = UiScale.safe_rect(vp)
	var vp_dp: Vector2 = UiScale.size_dp(vp)
	var margin: float = UiScale.dp(8.0)
	_top.position = safe.position + Vector2(margin, margin)
	_top.size = Vector2(safe.size.x - margin * 2.0, _top.get_combined_minimum_size().y)
	var width: float = safe.size.x - margin * 2.0
	_sheet.size.x = width
	var min_h: float = _sheet.get_combined_minimum_size().y
	var rows: int = 1
	var compact: bool = UiScale.form_of(vp_dp) == UiScale.Form.COMPACT
	if timeline != null:
		rows = clampi(timeline.rows_total(), 1, 5)
		if timeline.rows_total() > rows:
			rows = rows - 1
	if _overview != null:
		# A thin line on a phone, where the height is dear; full touch height elsewhere.
		_overview.height_dp = 24.0 if compact else 48.0
	if _sheet_box != null:
		# The phone has no height to spare: the rows of the sheet sit close.
		_sheet_box.add_theme_constant_override(&"separation", roundi(UiScale.dp(1.0 if compact else 4.0)))
	_apply_default_zoom()
	if _bar != null:
		# While the preview plays the whole sheet folds down to this one bar.
		_sheet.visible = not playing
		_bar.visible = playing
		_bar.size = Vector2(width, _bar.get_combined_minimum_size().y)
		_bar.position = Vector2(safe.position.x + margin, safe.end.y - margin - _bar.size.y)
	var chrome: float = min_h - (timeline.get_combined_minimum_size().y if timeline != null else 0.0)
	var want: float = chrome + UiScale.dp(UiShowTimeline.RULER_DP + UiShowTimeline.ROW_DP * (float(rows) + 0.4) + 4.0) if timeline != null else min_h
	var room: float
	if UiScale.has_hinge_band(vp_dp):
		# No control in the hinge band: the sheet starts below it.
		room = safe.end.y - margin - UiScale.dp(UiScale.hinge_band(vp_dp.y).y + 2.0)
	elif UiScale.form_of(vp_dp) == UiScale.Form.COMPACT:
		room = safe.size.y - margin * 2.0 - UiScale.dp(VIEW_MIN_DP)
	else:
		room = safe.size.y * 0.6
	var height: float = clampf(want, min_h, maxf(min_h, room))
	_sheet.size = Vector2(width, height)
	_sheet.position = Vector2(safe.position.x + margin, safe.end.y - margin - height)
	_place_message()
	_sync_overview()


## The first zoom of a new timeline: about 8 bars across a phone, 12 on the
## bigger forms. Waits for the first layout, when the width is known.
func _apply_default_zoom() -> void:
	var vp: Viewport = _vp()
	if not _zoom_pending or timeline == null or vp == null:
		return
	_zoom_pending = false
	var vp_dp: Vector2 = UiScale.size_dp(vp)
	var safe_dp: float = UiScale.safe_rect(vp).size.x / maxf(UiScale.k, 0.01) - 16.0 - 16.0
	var bars: float = 8.0 if UiScale.form_of(vp_dp) == UiScale.Form.COMPACT else 12.0
	timeline.px_per_s = timeline.default_zoom(bars, UiShowTimeline.time_width_dp(safe_dp))


## What sits at the bottom now: the sheet, or the slim bar while a preview plays.
func _bottom_item() -> Control:
	return _bar if playing and _bar != null else _sheet


## Puts the message toast in a free place. On a phone the sheet has all the
## room, so the toast takes the place of the thin overview line for as long as
## it shows, in one line. Elsewhere it sits above the sheet, or above the slim
## bar while a preview plays. It never covers the show chip.
func _place_message() -> void:
	var bottom: Control = _bottom_item()
	if _message == null or bottom == null:
		return
	var vp: Viewport = _vp()
	var margin: float = UiScale.dp(8.0)
	var over_line: bool = vp != null and not playing and _overview != null and _overview.size.x > 1.0 and _sheet.visible \
		and UiScale.form_of(UiScale.size_dp(vp)) == UiScale.Form.COMPACT
	_message_label.add_theme_font_size_override(&"font_size", UiScale.sp(12.0 if over_line else 14.0))
	_message_label.autowrap_mode = TextServer.AUTOWRAP_OFF if over_line else TextServer.AUTOWRAP_WORD_SMART
	_message_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if over_line else TextServer.OVERRUN_NO_TRIMMING
	_message.add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.NIGHT, 3.0 if over_line else 8.0, Color(0, 0, 0, 0), 8.0 if over_line else 14.0, not over_line))
	if over_line:
		var spot: Vector2 = _sheet.position + _sheet_box.position + _overview.position
		_message.custom_minimum_size = Vector2(_overview.size.x, _overview.size.y)
		_message_label.custom_minimum_size = Vector2(maxf(0.0, _overview.size.x - UiScale.dp(16.0)), 0.0)
		_message.size = _overview.size
		_message.position = spot
		return
	var width: float = minf(UiScale.dp(520.0), bottom.size.x)
	_message.custom_minimum_size = Vector2(width, 0.0)
	_message_label.custom_minimum_size = Vector2(width - UiScale.dp(32.0), 0.0)
	_message.size = Vector2(width, 0.0)
	_message.reset_size()
	var top_edge: float = _top.position.y + _top.size.y + UiScale.dp(4.0) if _top != null and _top_in_layout() else UiScale.safe_rect(vp).position.y + margin
	var low_y: float = maxf(top_edge, bottom.position.y - _message.size.y - margin)
	var pins: Array[Rect2] = pin_rects()
	var spots: Array[Vector2] = []
	for x: float in [bottom.position.x, bottom.position.x + bottom.size.x - width, bottom.position.x + (bottom.size.x - width) * 0.5]:
		spots.append(Vector2(x, low_y))
		spots.append(Vector2(x, top_edge))
	_message.position = spots[0]
	for spot: Vector2 in spots:
		var box: Rect2 = Rect2(spot, _message.size).grow(UiScale.dp(4.0))
		var clear: bool = true
		for pin: Rect2 in pins:
			if box.intersects(pin):
				clear = false
				break
		if clear:
			_message.position = spot
			break


## Where each launch pad's pin is drawn, as screen rectangles.
func pin_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if view == null or not is_instance_valid(view):
		return out
	var rig: CameraRig = view.camera()
	if rig == null or rig.camera() == null or not rig.camera().is_inside_tree():
		return out
	var r: float = UiScale.dp(15.0)
	var area: Rect2 = view_rect()
	for id: int in pad_ids:
		var p: Vector2 = rig.to_screen(pad_position(id) + Vector3(0.0, 4.0, 0.0))
		if area.grow(r).has_point(p):
			out.append(Rect2(p + Vector2(-r - 2.0, -r * 2.1 - 4.0), Vector2(r * 2.0 + 4.0, r * 2.8 + 4.0)))
	return out


## True when the top bar has a place in the layout: always, except on a phone
## while a preview plays, when the park gets its room.
func _top_in_layout() -> bool:
	var vp: Viewport = _vp()
	return not (playing and vp != null and UiScale.form_of(UiScale.size_dp(vp)) == UiScale.Form.COMPACT)


## Shows the top bar when it has a place.
func _apply_top_visibility() -> void:
	if _top != null:
		_top.visible = _top_in_layout()


## The part of the screen the park shows in, above the sheet (or the slim bar)
## and under the top bar.
func view_rect() -> Rect2:
	var safe: Rect2 = UiScale.safe_rect(_vp())
	var top: float = _top.position.y + _top.size.y + UiScale.dp(4.0) if _top != null and _top_in_layout() else safe.position.y
	var bottom_item: Control = _bottom_item()
	var bottom: float = bottom_item.position.y - UiScale.dp(4.0) if bottom_item != null else safe.end.y
	return Rect2(safe.position.x, top, safe.size.x, maxf(0.0, bottom - top))


func pad_position(pad_id: int) -> Vector3:
	var item: Dictionary = Fireworks.pad_item(park, pad_id)
	if item.is_empty():
		return Vector3.ZERO
	var tile: Vector2i = item["tile"]
	return Vector3(tile.x * World.TILE + World.TILE * 0.5, float(int(item["z"])), tile.y * World.TILE + World.TILE * 0.5)


## Every launch pad, as a point on its ground.
func pad_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for id: int in pad_ids:
		out.append(pad_position(id))
	return out


## The bursts the camera frames: every burst of the show while it previews,
## else a mid burst over each pad.
func frame_bursts() -> Array[Dictionary]:
	var pts: Array[Vector3] = pad_points()
	if playing:
		var real: Array[Dictionary] = UiShowFrame.bursts_of(park, slot)
		if not real.is_empty():
			return real
	return UiShowFrame.sample_bursts(pts)


## Moves the park view so every pad sits low in the free part of the screen
## and the bursts above them (the highest one with its radius) fit under the
## top edge.
func _frame_pads() -> void:
	if view == null or pad_ids.is_empty() or not is_inside_tree():
		return
	var rig: CameraRig = view.camera()
	if rig == null or rig.camera() == null or not rig.camera().is_inside_tree():
		return
	var area: Rect2 = view_rect()
	if area.size.y < UiScale.dp(30.0):
		return
	UiShowFrame.fit(rig, area, pad_points(), frame_bursts(), UiScale.dp(10.0), UiScale.dp(40.0))


# Refreshing ----------------------------------------------------------------------

## Gives the timeline its show and updates every button. reset sets the time
## scale and scroll for the track.
func _sync(reset: bool = false) -> void:
	if timeline == null:
		_refresh()
		return
	var s: Fireworks.Show = _show()
	timeline.set_data(s, pad_ids, length_ms(), half_beat_ms())
	if reset:
		timeline.px_per_s = timeline.default_zoom()
		_zoom_pending = true
		_apply_default_zoom()
		timeline.scroll_s = 0.0
		timeline.scroll_px = 0.0
		timeline.playhead_ms = 0
	timeline.selected = selected
	timeline.locked = _locked()
	timeline.playing = playing
	_refresh()


func _refresh() -> void:
	if park == null:
		return
	var s: Fireworks.Show = _show()
	_chip.label = s.name if s != null else "No show yet"
	# A phone at large text keeps the bar to one line. The card has the rest.
	var tight: bool = UiScale.text_scale > 1.4 and _vp() != null and UiScale.form_of(UiScale.size_dp(_vp())) == UiScale.Form.COMPACT
	_chip.sub_label = "" if tight else _chip_line(s)
	_chip.stacked = not tight
	_chip.icon = &"warn" if _short_of_cash(s) else &"fireworks"
	if timeline == null:
		return
	timeline.selected = selected
	timeline.locked = _locked()
	timeline.playing = playing
	timeline.queue_redraw()
	var why: String = blocked_reason()
	var count: int = selected.size()
	_set_state(&"play", false, "")
	(controls[&"play"] as UiButton).label = "Stop" if playing else "Play"
	(controls[&"play"] as UiButton).icon = &"stop" if playing else &"play"
	_set_state(&"add", not why.is_empty(), why)
	_set_state(&"undo", _undo.is_empty() or playing, "Nothing to undo." if _undo.is_empty() else "Stop the preview first.")
	var snap: UiButton = controls[&"snap"] as UiButton
	snap.label = "0.1 second" if timeline.snap_fine else "Half beat"
	snap.icon = &""
	snap.active = timeline.snap_fine
	var pick: UiButton = controls[&"select"] as UiButton
	pick.label = "%d picked" % count if count > 0 else "Select"
	pick.active = timeline.select_mode
	_set_state(&"copy", count == 0, "Pick a firework first.")
	_set_state(&"paste", _clip.is_empty() or not why.is_empty(), "Nothing copied yet." if _clip.is_empty() else why)
	_set_state(&"delete", count == 0 or not why.is_empty(), "Pick a firework first." if count == 0 else why)
	_set_state(&"fill", not why.is_empty(), why)
	_refresh_brush()
	_refresh_time()


func _set_state(key: StringName, off: bool, why: String) -> void:
	var button: UiButton = controls.get(key) as UiButton
	if button == null:
		return
	button.disabled = off
	button.reason = why if off else ""


func _chip_line(s: Fireworks.Show) -> String:
	if s == null:
		return "Tap to make a show."
	var fw: Fireworks = _fw()
	var cost: int = fw.run_cost_of(park, s)
	var line: String = "%d of %d fireworks." % [s.cues.size(), Fireworks.MAX_CUES]
	if park.finance.enabled:
		line += " Each run %s." % UiKit.money(cost)
	line += " %s" % Fireworks.SCHEDULE_NAMES[s.schedule]
	if _short_of_cash(s):
		line += ". The park has %s." % UiKit.money(park.finance.cash)
	return line


func _short_of_cash(s: Fireworks.Show) -> bool:
	return s != null and s.schedule != 0 and park.finance.enabled and _fw().run_cost_of(park, s) > park.finance.cash


func _refresh_time() -> void:
	if _time_label == null or timeline == null:
		return
	var text: String = "%s of %s" % [UiShowWords.clock_text(timeline.playhead_ms), UiShowWords.clock_text(length_ms())]
	_time_label.text = text
	if _bar_time != null:
		_bar_time.text = text
	_sync_overview()


## Hands the overview and the scrub line the show, the view and the playhead.
func _sync_overview() -> void:
	if timeline == null:
		return
	var s: Fireworks.Show = _show()
	if _overview != null:
		_overview.set_data(s, pad_ids, length_ms())
		var range_ms: Vector2 = timeline.visible_range_ms()
		_overview.set_window(range_ms.x, range_ms.y)
		_overview.set_playhead(timeline.playhead_ms)
	if _scrub != null:
		_scrub.set_data(s, pad_ids, length_ms())
		_scrub.set_playhead(timeline.playhead_ms)


## A drag on the overview scrolls the timeline so its frame sits there.
func _on_overview_moved(center_ms: int) -> void:
	if timeline != null:
		timeline.center_on(center_ms)
		_sync_overview()


## The scrub line of the slim bar: the playhead follows the finger, and the
## preview jumps there when it lifts.
func _on_scrub_moved(ms: int) -> void:
	if timeline != null and playing:
		timeline.playhead_ms = clampi(ms, 0, length_ms())
		_refresh_time()


func _on_scrub_released(ms: int) -> void:
	if playing:
		seek(ms)


## Jumps the playing preview to a time. Fireworks already in the sky stay.
func seek(ms: int) -> void:
	if not playing or timeline == null:
		return
	_start_play(clampi(ms, 0, length_ms()))
	_refresh_time()


## What the brush strip shows as picked: the first picked cue, else the brush.
func shown_brush() -> Dictionary:
	var s: Fireworks.Show = _show()
	if s != null:
		for c: Dictionary in s.cues:
			if selected.has(int(c["id"])):
				return {"effect": str(c["effect"]), "color": str(c["color"]), "height": str(c["height"])}
	return brush


func _refresh_brush() -> void:
	if _brush_buttons.is_empty():
		return
	var shown: Dictionary = shown_brush()
	var edit_why: String = ""
	if not selected.is_empty():
		edit_why = blocked_reason()
	for effect: String in Fireworks.EFFECTS:
		_brush_buttons["e:" + effect].active = str(shown["effect"]) == effect
	for color: String in Fireworks.COLORS:
		_brush_buttons["c:" + color].active = str(shown["color"]) == color
	if _color_label != null:
		# A picked firework tells its color in full words, not only by its mark.
		_color_label.text = "Color: %s" % UiShowWords.color_name(str(shown["color"])) if not selected.is_empty() else "Color"
	for height: String in Fireworks.HEIGHTS:
		var button: UiButton = _brush_buttons["h:" + height]
		button.active = str(shown["height"]) == height
		var allowed: bool = Fireworks.effect_allows(str(shown["effect"]), height)
		button.disabled = not allowed
		button.reason = "%s bursts at %s." % [UiShowWords.effect_name(str(shown["effect"])), UiShowWords.heights_of(str(shown["effect"]))] if not allowed else ""
		button.badge = &"no" if not allowed else &""


# Messages ------------------------------------------------------------------------

func _say(text: String) -> void:
	if _message == null or text.is_empty():
		return
	_message_label.text = text
	_message.visible = true
	_message_left = MESSAGE_S
	_place_message()


# Commands ------------------------------------------------------------------------

## Sends one command. Its inverse goes on the editor's undo stack, as one entry
## (or into the group that is open).
func _run(command: Dictionary, text: String) -> CommandResult:
	var result: CommandResult = park.execute(command)
	if not result.ok:
		_say(UiShowWords.problem(park, result))
		return result
	if not result.inverse.is_empty():
		if _group_open:
			_group.append(result.inverse.duplicate(true))
		else:
			_push_undo(result.inverse, text)
	return result


var _group_open: bool = false


func _begin_group() -> void:
	_group_open = true
	_group = []


## Closes the group as one undo entry: the inverses run in the opposite order.
func _end_group(text: String) -> void:
	_group_open = false
	var cmds: Array[Dictionary] = []
	for i: int in range(_group.size() - 1, -1, -1):
		for cmd: Variant in _group[i]:
			cmds.append(cmd as Dictionary)
	_group = []
	if not cmds.is_empty():
		_push_undo(cmds, text)


func _push_undo(cmds: Array[Dictionary], text: String) -> void:
	_undo.append({"cmds": cmds.duplicate(true), "text": text})
	if _undo.size() > UNDO_KEPT:
		_undo.pop_front()


func undo() -> void:
	if playing or _undo.is_empty():
		return
	var entry: Dictionary = _undo.pop_back()
	for cmd: Variant in entry["cmds"]:
		var result: CommandResult = park.execute(cmd as Dictionary)
		if not result.ok:
			_say(UiShowWords.problem(park, result))
			break
	_after_change()
	_say("Undone: %s." % str(entry["text"]))


## After any change to the shows: keep only picks that still exist, redraw.
func _after_change() -> void:
	var s: Fireworks.Show = _show()
	if s == null:
		var fw: Fireworks = _fw()
		slot = fw.slots()[0] if not fw.slots().is_empty() else 0
		selected.clear()
		_build()
		_layout()
		_frame_pads()
		return
	for id: int in selected.keys():
		if s.cue_index(id) < 0:
			selected.erase(id)
	_sync()
	_layout()


func _set_selection(ids: Array[int]) -> void:
	selected.clear()
	for id: int in ids:
		selected[id] = true
	_refresh()


func select_only(id: int) -> void:
	_set_selection([id])


func clear_selection() -> void:
	_set_selection([])


func select_all() -> void:
	var s: Fireworks.Show = _show()
	var ids: Array[int] = []
	if s != null:
		for c: Dictionary in s.cues:
			ids.append(int(c["id"]))
	_set_selection(ids)


## Adds a firework with the brush on a pad row at a time. Returns its id, or 0.
func add_cue(row: int, ms: int) -> int:
	var why: String = blocked_reason()
	if not why.is_empty():
		_say(why)
		return 0
	if row < 0 or row >= pad_ids.size():
		return 0
	var effect: String = str(brush["effect"])
	var height: String = UiShowWords.fit_height(effect, str(brush["height"]))
	var cue: Dictionary = FireworksArea.cue(clampi(ms, 0, length_ms() - 1), pad_ids[row], effect, str(brush["color"]), height)
	var arr: Array[Dictionary] = [cue]
	var result: CommandResult = _run(FireworksArea.cue_add(slot, arr), "Add a firework")
	if not result.ok:
		return 0
	var ids: Array = result.data.get("ids", [])
	var id: int = int(ids[0]) if not ids.is_empty() else 0
	timeline.picked_row = row
	timeline.playhead_ms = ms
	selected.clear()
	if id != 0:
		selected[id] = true
		var at: int = _show().cue_index(id)
		if at >= 0:
			_audition(_show().cues[at])
	_sync()
	timeline.ensure_row_visible(row)
	return id


## The Add button: a firework at the playhead on the picked pad, then the
## playhead steps on one beat.
func add_at_playhead() -> void:
	var at: int = timeline.playhead_ms
	if add_cue(timeline.picked_row, at) == 0:
		return
	var step: int = roundi(half_beat_ms() * 2.0)
	timeline.playhead_ms = mini(length_ms() - 1, at + step)
	timeline.ensure_visible(timeline.playhead_ms)
	_refresh_time()


func pick_effect(effect: String) -> void:
	brush["effect"] = effect
	brush["height"] = UiShowWords.fit_height(effect, str(brush["height"]))
	_say("%s: %s Heights: %s." % [UiShowWords.effect_name(effect), str(UiShowWords.EFFECT_BLURBS.get(effect, "")), UiShowWords.heights_of(effect)])
	_edit_picked({"effect": effect}, "Change the effect")
	_refresh_brush()


func pick_color(color: String) -> void:
	brush["color"] = color
	_edit_picked({"color": color}, "Change the color")
	_refresh_brush()


func pick_height(height: String) -> void:
	if not Fireworks.effect_allows(str(shown_brush()["effect"]), height):
		return
	brush["height"] = height
	_edit_picked({"height": height}, "Change the height")
	_refresh_brush()


## Applies brush fields to every picked firework, as one command. A new effect
## moves a height it cannot burst at to the nearest it can.
func _edit_picked(fields: Dictionary, text: String) -> void:
	if selected.is_empty() or not blocked_reason().is_empty():
		return
	var s: Fireworks.Show = _show()
	var list: Array[Dictionary] = []
	for c: Dictionary in s.cues:
		if not selected.has(int(c["id"])):
			continue
		var made: Dictionary = c.duplicate()
		for key: String in fields:
			made[key] = fields[key]
		if fields.has("effect") and not fields.has("height"):
			made["height"] = UiShowWords.fit_height(str(made["effect"]), str(made["height"]))
		if not Fireworks.effect_allows(str(made["effect"]), str(made["height"])):
			continue
		if made != c:
			list.append(made)
	if list.is_empty():
		return
	if _run(FireworksArea.cue_set(slot, list), text).ok:
		if list.size() == 1:
			_audition(list[0])
		_sync()


func copy_selected() -> void:
	var s: Fireworks.Show = _show()
	if s == null or selected.is_empty():
		return
	_clip = []
	var first: int = -1
	for c: Dictionary in s.cues:
		if selected.has(int(c["id"])):
			if first < 0:
				first = int(c["ms"])
			_clip.append({"dt": int(c["ms"]) - first, "pad": int(c["pad"]), "effect": str(c["effect"]), "color": str(c["color"]), "height": str(c["height"])})
	_say("Copied %d. Paste puts them at the playhead." % _clip.size())
	_refresh()


## Puts the copied fireworks at the playhead, with the same spacing.
func paste_at_playhead() -> void:
	var why: String = blocked_reason()
	if not why.is_empty():
		_say(why)
		return
	if _clip.is_empty():
		return
	var at: int = timeline.playhead_ms
	var list: Array[Dictionary] = []
	var dropped: int = 0
	for c: Dictionary in _clip:
		var ms: int = at + int(c["dt"])
		if ms >= length_ms() or not pad_ids.has(int(c["pad"])):
			dropped += 1
			continue
		list.append(FireworksArea.cue(ms, int(c["pad"]), str(c["effect"]), str(c["color"]), str(c["height"])))
	if list.is_empty():
		_say("Nothing fits there. Move the playhead earlier.")
		return
	var result: CommandResult = _run(FireworksArea.cue_add(slot, list), "Paste")
	if not result.ok:
		return
	var ids: Array[int] = []
	for v: Variant in result.data.get("ids", []):
		ids.append(int(v))
	_set_selection(ids)
	_sync()
	if dropped > 0:
		_say("Pasted %d. %d did not fit." % [list.size(), dropped])


func delete_selected() -> void:
	var why: String = blocked_reason()
	if not why.is_empty():
		_say(why)
		return
	var ids: Array[int] = selected_ids()
	if ids.is_empty():
		return
	if _run(FireworksArea.cue_delete(slot, ids), "Delete").ok:
		selected.clear()
		_sync()


func toggle_snap() -> void:
	if timeline == null:
		return
	timeline.snap_fine = not timeline.snap_fine
	_say("Fireworks snap to every 0.1 second." if timeline.snap_fine else "Fireworks snap to every half beat.")
	_refresh()


func toggle_select() -> void:
	if timeline == null:
		return
	timeline.select_mode = not timeline.select_mode
	if timeline.select_mode:
		_say("Tap fireworks to pick more. Drag on empty space to pick a group.")
	_refresh()


func set_playhead(ms: int) -> void:
	if timeline == null:
		return
	timeline.playhead_ms = clampi(ms, 0, length_ms() - 1)
	if playing:
		_start_play(timeline.playhead_ms)
	timeline.ensure_visible(timeline.playhead_ms)
	_refresh_time()
	timeline.queue_redraw()


# Fill for me ---------------------------------------------------------------------

## Fills the show with a pleasant one on the beats of its music (UiShowFill).
## With fireworks in it already, it asks before it replaces them.
func fill_for_me() -> void:
	var why: String = blocked_reason()
	if not why.is_empty():
		_say(why)
		return
	var s: Fireworks.Show = _show()
	if s != null and not s.cues.is_empty():
		var card: UiConfirm = UiConfirm.new("Replace your fireworks?", "Fill for me makes a new show and takes out the %d fireworks in this one. Undo brings them back." % s.cues.size(), "Fill for me", "Keep mine")
		card.accepted.connect(do_fill)
		_add_layer(card)
		return
	do_fill()


## Fills now, without asking. One undo entry. Returns true when it made a show.
func do_fill() -> bool:
	var s: Fireworks.Show = _show()
	var track: ShowTrackDef = _track()
	if s == null or track == null:
		return false
	var made: Array[Dictionary] = UiShowFill.make(park, track, pad_ids, UiShowFill.budget_for(park))
	if made.is_empty():
		_say("The park does not have the cash for a firework. Fill for me needs at least one.")
		return false
	_begin_group()
	var ok: bool = true
	if not s.cues.is_empty():
		var old: Array[int] = []
		for c: Dictionary in s.cues:
			old.append(int(c["id"]))
		ok = _run(FireworksArea.cue_delete(slot, old), "Fill for me").ok
	if ok:
		ok = _run(FireworksArea.cue_add(slot, made), "Fill for me").ok
	_end_group("Fill for me")
	if not ok:
		return false
	selected.clear()
	_sync(true)
	var total: int = _fw().run_cost_of(park, _show())
	_say("Made %d fireworks on the beats. %sChange anything you like." % [made.size(), ("Each run %s. " % UiKit.money(total)) if park.finance.enabled else ""])
	return true


# Timeline events -----------------------------------------------------------------

func _on_empty_tapped(row: int, ms: int) -> void:
	if timeline.select_mode:
		clear_selection()
		return
	if row >= pad_ids.size():
		return
	add_cue(row, ms)


func _on_cue_tapped(id: int) -> void:
	var s: Fireworks.Show = _show()
	var at: int = s.cue_index(id) if s != null else -1
	if at < 0:
		return
	if timeline.select_mode:
		if selected.has(id):
			selected.erase(id)
		else:
			selected[id] = true
		_refresh()
	else:
		select_only(id)
	var c: Dictionary = s.cues[at]
	timeline.picked_row = timeline.cue_row(c) if timeline.cue_row(c) < pad_ids.size() else timeline.picked_row
	_audition(c)
	timeline.queue_redraw()


func _on_cluster_tapped(ids: Array[int], at: Vector2) -> void:
	var s: Fireworks.Show = _show()
	if s == null:
		return
	var rows: Array[Dictionary] = []
	for id: int in ids:
		var i: int = s.cue_index(id)
		if i < 0:
			continue
		var c: Dictionary = s.cues[i]
		rows.append({
			"label": "%s at %s" % [UiShowWords.cue_words(str(c["effect"]), str(c["color"]), str(c["height"])), UiShowWords.clock_text(int(c["ms"]))],
			"icon": UiShowIcons.of_effect(str(c["effect"])),
			"call": func() -> void: select_only(id),
		})
	var pop: UiPopover = UiPopover.new(Rect2(at - Vector2(1, 1), Vector2(2, 2)), rows, 300.0)
	_add_layer(pop)


func _on_cue_long(id: int, at: Vector2) -> void:
	if not selected.has(id):
		select_only(id)
	_open_menu(at)


func _on_empty_long(_row: int, ms: int, at: Vector2) -> void:
	set_playhead(ms)
	_open_menu(at)


func _open_menu(at: Vector2) -> void:
	var why: String = blocked_reason()
	var rows: Array[Dictionary] = [
		{"label": "Copy", "icon": &"copy", "call": copy_selected, "disabled": selected.is_empty(), "reason": "Pick a firework first."},
		{"label": "Paste at the playhead", "icon": &"paste", "call": paste_at_playhead, "disabled": _clip.is_empty() or not why.is_empty(), "reason": "Nothing copied yet." if _clip.is_empty() else why},
		{"label": "Delete", "icon": &"trash", "call": delete_selected, "disabled": selected.is_empty() or not why.is_empty(), "reason": "Pick a firework first." if selected.is_empty() else why},
		{"label": "Pick all", "icon": &"select_box", "call": select_all},
	]
	var pop: UiPopover = UiPopover.new(Rect2(at - Vector2(1, 1), Vector2(2, 2)), rows, 280.0)
	_add_layer(pop)


## The picked fireworks were dragged: new times, maybe new pads.
func _on_dragged(ids: Array[int], delta_ms: int, row_delta: int) -> void:
	var why: String = blocked_reason()
	if not why.is_empty():
		_say(why)
		return
	var s: Fireworks.Show = _show()
	var list: Array[Dictionary] = []
	for id: int in ids:
		var i: int = s.cue_index(id)
		if i < 0:
			continue
		var made: Dictionary = (s.cues[i] as Dictionary).duplicate()
		made["ms"] = clampi(int(made["ms"]) + delta_ms, 0, length_ms() - 1)
		var row: int = UiShowTimeline.moved_row(timeline.cue_row(made), row_delta, pad_ids.size())
		if row < pad_ids.size():
			made["pad"] = pad_ids[row]
		if made != s.cues[i]:
			list.append(made)
	if list.is_empty():
		return
	if _run(FireworksArea.cue_set(slot, list), "Move").ok:
		_sync()
		if list.size() == 1:
			timeline.playhead_ms = int(list[0]["ms"])
			_refresh_time()


func _on_playhead_moved(ms: int) -> void:
	if playing:
		_start_play(ms)
	_refresh_time()


## A tap on a pad number: new fireworks go to that pad, and so do the picked
## ones. This also works when the rows are too many to drag between.
func _on_pad_picked(row: int) -> void:
	timeline.picked_row = row
	timeline.queue_redraw()
	if row >= pad_ids.size():
		return
	var moved: int = 0
	if not selected.is_empty() and blocked_reason().is_empty():
		var list: Array[Dictionary] = []
		for c: Dictionary in _show().cues:
			if selected.has(int(c["id"])) and int(c["pad"]) != pad_ids[row]:
				var made: Dictionary = c.duplicate()
				made["pad"] = pad_ids[row]
				list.append(made)
		if not list.is_empty() and _run(FireworksArea.cue_set(slot, list), "Move to a pad").ok:
			moved = list.size()
			_sync()
	if moved > 0:
		_say("Pad %d. %d moved there. New fireworks go there too." % [row + 1, moved])
	else:
		_say("Pad %d. New fireworks go there." % (row + 1))


func _on_marquee(ids: Array[int]) -> void:
	for id: int in ids:
		selected[id] = true
	_refresh()


# The settings card ----------------------------------------------------------------

func _open_settings(mode: String) -> void:
	if _settings != null and is_instance_valid(_settings):
		_settings.mode = mode
		_settings.slot = slot
		_settings.rebuild()
		return
	_settings = UiShowSettings.new(park, slot, mode)
	_settings.request.connect(_on_settings_request)
	_settings.closed.connect(func() -> void:
		_settings = null
		if timeline != null:
			_refresh())
	_add_layer(_settings)


func _on_settings_request(what: String, value: Variant) -> void:
	match what:
		"switch":
			_switch_to(int(value))
		"track":
			var result: CommandResult = _run(FireworksArea.show_set(slot, {"track": str(value)}), "Change the music")
			if result.ok:
				_sync(true)
		"schedule":
			if _run(FireworksArea.show_set(slot, {"schedule": Fireworks.SCHEDULES[clampi(int(value), 0, Fireworks.SCHEDULES.size() - 1)]}), "Change when it runs").ok:
				_refresh()
		"new":
			var info: Dictionary = value
			var made: CommandResult = _run(FireworksArea.show_add("", str(info.get("track", ""))), "New show")
			if made.ok:
				slot = int(made.data["slot"])
				selected.clear()
				_build()
				_layout()
				_frame_pads()
				if bool(info.get("fill", false)):
					do_fill()
				if _settings != null:
					_settings.close()
		"fill":
			if _settings != null:
				_settings.close()
			fill_for_me()
		"delete":
			_confirm_delete(int(value))
	if _settings != null and is_instance_valid(_settings):
		_settings.slot = slot
		_settings.rebuild()


func _switch_to(new_slot: int) -> void:
	if _fw().show_at(new_slot) == null:
		return
	slot = new_slot
	selected.clear()
	_sync(true)
	_layout()
	if _settings != null:
		_settings.close()


func _confirm_delete(target: int) -> void:
	var s: Fireworks.Show = _fw().show_at(target)
	if s == null:
		return
	var card: UiConfirm = UiConfirm.new("Delete %s?" % s.name, "The show and its %d fireworks are taken out. Undo brings it back until you leave the editor." % s.cues.size(), "Delete", "Keep it", true)
	card.accepted.connect(func() -> void:
		if _run(FireworksArea.show_delete(target), "Delete the show").ok:
			if _settings != null:
				_settings.close()
			if slot == target:
				_after_change()
			else:
				_refresh())
	_add_layer(card)


# The preview -----------------------------------------------------------------------

func toggle_play() -> void:
	if playing:
		stop_play()
	else:
		play()


## Plays the show from the playhead over the park at night, in silence. It
## changes nothing in the park and charges nothing.
func play() -> void:
	var s: Fireworks.Show = _show()
	if s == null or timeline == null:
		return
	if s.cues.is_empty():
		_say("Add a firework first, or let Fill for me make some.")
		return
	if timeline.playhead_ms >= length_ms() - 1:
		timeline.playhead_ms = 0
	playing = true
	_play_from_ms = timeline.playhead_ms
	_start_play(_play_from_ms)
	_set_dark(1.0)
	_apply_top_visibility()
	_layout()
	_frame_pads()
	_sync()


func _start_play(from_ms: int) -> void:
	_play_ms = float(from_ms)
	timeline.playhead_ms = from_ms
	var now_tick: int = int(floor((_base_s + _sky_t) * float(SimClock.TICKS_PER_SECOND)))
	# A cue at the playhead fires now.
	_play_start_tick = now_tick - from_ms / Fireworks.MS_PER_TICK
	_fired_to = now_tick
	sound_hook.emit("play", {"track": _show().track, "slot": slot, "position_s": float(from_ms) / 1000.0})


func stop_play() -> void:
	if not playing:
		return
	playing = false
	timeline.playhead_ms = _play_from_ms
	sound_hook.emit("stop", {"track": _show().track if _show() != null else "", "slot": slot})
	_set_dark(_real_dark)
	_apply_top_visibility()
	_layout()
	_frame_pads()
	_sync()
	timeline.ensure_visible(timeline.playhead_ms)


func _advance_play(delta: float) -> void:
	_play_ms += delta * 1000.0
	var now_tick: int = _play_start_tick + int(_play_ms) / Fireworks.MS_PER_TICK
	var to_tick: int = now_tick + 1
	for launch: Dictionary in _fw().launches(park, slot, _play_start_tick, _fired_to, to_tick):
		_launch(launch)
		sound_hook.emit("burst", launch)
	_fired_to = maxi(_fired_to, to_tick)
	if _scrub == null or not _scrub.dragging():
		timeline.playhead_ms = mini(int(_play_ms), length_ms())
	timeline.ensure_visible(timeline.playhead_ms)
	_refresh_time()
	timeline.queue_redraw()
	if _play_ms >= float(length_ms()) + 1500.0:
		stop_play()


## One cue as a burst in the park view.
func _launch(launch: Dictionary) -> void:
	if view == null or not is_instance_valid(view) or not (launch.get("pos") is Vector3):
		return
	view.preview_launch(launch)
	_launched = true
	bursts_up += 1
	_sky_hold = SKY_TAIL_S


## A quick look at one cue: it goes up in the park view now, day or night.
func _audition(cue: Dictionary) -> void:
	if playing or view == null:
		return
	var now_tick: int = int(floor((_base_s + _sky_t) * float(SimClock.TICKS_PER_SECOND)))
	var launch: Dictionary = Fireworks.cue_launch(park, slot, cue, now_tick - Fireworks.cue_tick(cue))
	if not launch.is_empty():
		_launch(launch)


func _set_dark(target: float) -> void:
	if view == null:
		return
	_dark_target = target
	_dark_on = true


func _ease_dark(delta: float) -> void:
	if not _dark_on or view == null:
		return
	var reduce: bool = view.camera().reduce_motion
	_dark = _dark_target if reduce else move_toward(_dark, _dark_target, delta / DARK_S)
	if is_equal_approx(_dark, _dark_target) and _dark_target == _real_dark:
		view.restore_night()
	else:
		view.set_night(_dark)
	if is_equal_approx(_dark, _dark_target):
		_dark = _dark_target
		_dark_on = _dark_target != _real_dark


# The frame -----------------------------------------------------------------------

func _process(delta: float) -> void:
	if park == null:
		return
	_sky_t += delta
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0 and _message != null:
			_message.visible = false
	if playing:
		_advance_play(delta)
	if view != null and is_instance_valid(view) and (playing or _sky_hold > 0.0):
		view.hold_sky(true, _base_s + _sky_t)
		_sky_hold = maxf(0.0, _sky_hold - delta)
		if not playing and _sky_hold <= 0.0:
			view.hold_sky(false)
	_ease_dark(delta)
	if _sheet != null:
		var min_now: float = _sheet.get_combined_minimum_size().y
		if absf(min_now - _last_min_h) > 1.0:
			_last_min_h = min_now
			_layout()
	queue_redraw()


## The launch pad numbers over the park.
func _draw() -> void:
	if view == null or pad_ids.is_empty() or _top == null:
		return
	var rig: CameraRig = view.camera()
	if rig == null or rig.camera() == null or not rig.camera().is_inside_tree():
		return
	var font: Font = UiFont.bold()
	var fs: int = UiScale.sp(16.0)
	var r: float = UiScale.dp(15.0)
	var area: Rect2 = view_rect()
	for i: int in pad_ids.size():
		var p: Vector2 = rig.to_screen(pad_position(pad_ids[i]) + Vector3(0.0, 4.0, 0.0))
		if not area.grow(r).has_point(p):
			continue
		var on: bool = timeline != null and timeline.picked_row == i
		draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.45, -r * 0.2), p + Vector2(r * 0.45, -r * 0.2), p + Vector2(0.0, r * 0.7)]), UiPal.INK)
		var c: Vector2 = p + Vector2(0.0, -r * 1.1)
		draw_circle(c, r + UiScale.dp(2.0), UiPal.INK)
		draw_circle(c, r, UiPal.GOLD if on else UiPal.PAPER)
		var label: String = str(i + 1)
		var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w * 0.5, (font.get_ascent(fs) - font.get_descent(fs)) * 0.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiPal.INK)


## Pans and zooms the park view with a drag or the wheel, like the park does.
func _gui_input(event: InputEvent) -> void:
	if view != null and is_instance_valid(view):
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var button: InputEventMouseButton = event as InputEventMouseButton
		if motion != null and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			view.camera().pan_pixels(motion.relative)
		elif button != null and button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			view.camera().zoom_by(1.15, button.position)
		elif button != null and button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.camera().zoom_by(1.0 / 1.15, button.position)
	accept_event()


## Back closes a card or a menu first, then the editor.
func close() -> void:
	for i: int in range(get_child_count() - 1, -1, -1):
		var child: Node = get_child(i)
		if child is UiModal or child is UiPopover:
			child.call(&"close")
			return
	if playing:
		stop_play()
		return
	_restore()
	closed.emit()
	queue_free()
