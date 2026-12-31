# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiHud
extends Control
## The park screen HUD (UX 7): cash, guests, date, speed, the objective
## tracker, the news bell, a message line, and the tool buttons. It reads
## numbers it is given and sends one `action` signal. It is rebuilt when the
## layout changes, so it holds no state the park screen cannot give back.
##
## Layouts: Compact (phone, UX 7.2), Tall (Fold5 inner, 7.3), Wide (Windows,
## 7.4). The control groups sit in the corners and along the top, and the
## middle of the screen stays clear.

signal action(name: StringName)
signal speed_chosen(speed: int)
## The next step line (UX 7.7): its button, its close button, a tap on its text.
signal next_acted
signal next_closed
signal next_located

const TOOL_KEYS: Dictionary[StringName, String] = {
	&"build": "F2", &"paths": "F3", &"scenery": "F4", &"land": "F5", &"demolish": "F6",
}

## The purpose color of each tool button.
const TOOL_TONES: Dictionary[StringName, StringName] = {
	&"build": &"build", &"paths": &"path", &"scenery": &"scenery", &"land": &"mint", &"demolish": &"danger",
}

var buttons: Dictionary[StringName, UiButton] = {}
var cash_button: UiButton
var guests_button: UiButton
var date_label: Label
## The date and the light phase in one chip; a tap opens the date popover.
var date_card: PanelContainer
var phase_icon: UiIconView
## The park rating (UX 7.1): a star and the number. A tap opens the Rating page.
var rating_button: UiButton
var goal_button: UiButton
var toast_panel: PanelContainer
var toast_label: Label
var bell_button: UiButton
var speed_buttons: Dictionary[int, UiButton] = {}
## The groups that give way while a placement tool is active.
var tool_group: Control
var form: int = UiScale.Form.COMPACT
var mirror: bool = false
## The track designer's HUD (UX 11.1): Menu, speed, Undo, Build, Land and
## Views only. No money, guests, goal, news, paths, scenery or demolish.
var designer: bool = false
## The scenario editor's HUD: no money, guests, goal, news, weather or speed
## (time stands still), and no Park button, which the step rail replaces. The
## building tools stay.
var editor: bool = false
var toast_icon: UiIconView
## The next step line. Null in the track designer and the scenario editor.
var next_line: UiNextLine
## True while a card or sheet is up: the message line waits under it, unseen,
## and its time does not run, so it is read when the card goes.
var toast_covered: bool = false
## Controls the message line must not lie over (the tool bar's strip and buttons,
## the chip rows). While it would, the line waits, invisible, and keeps its time.
var avoid: Array[Control] = []
var _next_settle: int = 0
## Where the next step line was last put: its anchor and the free area. When its size
## changes later in the same frame (the layout flush), it is put again at once, so
## it never shows for a frame at the old place.
var _next_anchor: Rect2 = Rect2()
var _next_area: Rect2 = Rect2()
var _next_gap: float = 0.0
var _next_wide: bool = false
## The weather chip: icon, word and degrees, and tomorrow when it is shown.
var weather_card: PanelContainer
var weather_icon: UiIconView
var weather_label: Label
var weather_sub: Label
var _below: Container
var _toast_left_s: float = 0.0
## Counts the notices that started to show, for the flicker recorder and the tests.
var shown_serial: int = 0
## How long a notice fades in and out, in seconds (none with reduce motion).
const TOAST_FADE_S: float = 0.15
## The end of a notice fades over this long.
const TOAST_END_S: float = 0.4
## News waits until the notice on show was up this long.
const MIN_READ_S: float = 1.2
## A line that comes back after waiting stays at least this long.
const MIN_SHOWN_S: float = 2.5
## A line that a row hid stays hidden at least this long, so a row that comes
## and goes does not make the line fade out and in again inside a second.
const MIN_CLOSED_S: float = 1.3
## A line that would lie over a control must stay over it this long before it
## hides, and be clear this long before it comes back: no blinking at an edge.
const GATE_HOLD_S: float = 0.25
## A notice that waited this long under a card or a row is dropped (the bell has it).
const TOAST_WAIT_MAX_S: float = 10.0
var _toast_queue: Array[Dictionary] = []
var _toast_wait_s: float = 0.0
## True while the line on show answers something the player did: it is never
## dropped for waiting under a card ("Could not save." must be read).
var _toast_answer: bool = false
## The rows in avoid that were on show at the last tick.
var _rows_seen: Array[int] = []
var _toast_settle: int = 0
var _gate_open: bool = true
## Seconds the gate has been open, and closed. A row hides the line only after
## MIN_READ_S of being open, and lets it back only after MIN_CLOSED_S.
var _open_s: float = 0.0
var _closed_s: float = 0.0
var _closed_by_row: bool = false
## A row the player opened came to lie over the line (it closes at once).
var _row_opened: bool = false
var _gate_hold: float = 0.0
var _was_covered: bool = false
var _place_dirty: bool = true
var _place_key: Array = []
## The speed buttons when they ride at the lower right (the tall form), else null.
var speed_panel: PanelContainer
var _toast_tap: Callable = Callable()
var free_rect: Rect2 = Rect2()
## The cash shown counts up to the real cash, so a sale is seen.
var _cash_target: int = 0
var _cash_shown: float = 0.0
var _cash_known: bool = false
## Money and guests, compared with a few seconds ago, shown as a small arrow.
const TREND_EVERY_MS: int = 5000
const CASH_TREND_MIN: int = 500
const GUEST_TREND_MIN: int = 1
var _trend_at_ms: int = -1
var _trend_cash: int = 0
var _trend_guests: int = 0
var _last_goal: String = ""
## What show_numbers last put on screen, key by key (see _new).
var _shown: Dictionary = {}
var _pops: Dictionary[Control, Tween] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


func rebuild(new_form: int, new_mirror: bool) -> void:
	_shown.clear()
	# A notice on show goes through a fold or a turn: the panel is made again, the words stay.
	var keep: Dictionary = {}
	var keep_alpha: float = 0.0
	if toast_panel != null and is_instance_valid(toast_panel) and toast_panel.visible and _toast_left_s > 0.0:
		keep = {"text": toast_label.text, "seconds": _toast_left_s, "tap": _toast_tap, "icon": toast_icon.icon, "answer": _toast_answer}
		keep_alpha = toast_panel.modulate.a
	form = new_form
	mirror = new_mirror
	UiKit.clear(self)
	buttons.clear()
	speed_buttons.clear()
	var tall: bool = form == UiScale.Form.TALL
	var wide: bool = form == UiScale.Form.WIDE
	var unit: float = 56.0 if tall else 48.0
	var margin: int = roundi(UiScale.dp(6.0))

	# Top left: menu, cash, guests, date.
	var top: HBoxContainer = UiKit.hbox(4.0)
	top.add_child(_icon_button(&"menu", "Menu", unit, &"menu"))
	cash_button = UiKit.button("$0", UiButton.Look.NORMAL, &"cash", 140.0 if tall or wide else 120.0, unit)
	cash_button.tone = &"white"
	cash_button.font_sp = 16.0
	cash_button.inline = true
	# Wide enough for the biggest number a park shows, with a minus sign.
	cash_button.custom_minimum_size.x = maxf(UiScale.dp(120.0), UiFont.regular().get_string_size("-$9,999,999", HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(16.0)).x + UiScale.dp(58.0))
	cash_button.custom_minimum_size.x += UiScale.dp(20.0)
	cash_button.pressed.connect(func() -> void: action.emit(&"cash"))
	buttons[&"cash"] = cash_button
	top.add_child(cash_button)
	guests_button = UiKit.button("0", UiButton.Look.NORMAL, &"guests", 100.0 if tall or wide else 88.0, unit)
	guests_button.tone = &"white"
	guests_button.font_sp = 16.0
	guests_button.inline = true
	guests_button.custom_minimum_size.x += UiScale.dp(20.0)
	guests_button.pressed.connect(func() -> void: action.emit(&"guests"))
	buttons[&"guests"] = guests_button
	top.add_child(guests_button)
	# The park rating: shown once the rating is live.
	rating_button = UiKit.button("500", UiButton.Look.NORMAL, &"star", 88.0 if not tall else 100.0, unit)
	rating_button.tone = &"white"
	rating_button.font_sp = 16.0
	rating_button.inline = true
	rating_button.custom_minimum_size.x += UiScale.dp(12.0)
	rating_button.visible = false
	rating_button.tooltip_text = "Park rating"
	rating_button.pressed.connect(func() -> void: action.emit(&"rating"))
	buttons[&"rating"] = rating_button
	# At large text the top row is too full for the rating and the date: they go in the row below.
	var date_below: bool = (UiScale.text_scale > 1.3 and not wide) or not _top_row_fits(form, unit)
	if not date_below:
		top.add_child(rating_button)
	date_card = UiKit.card(UiPal.PAPER, 6.0, Color(0, 0, 0, 0), 24.0)
	date_card.custom_minimum_size = Vector2(UiScale.dp(112.0 if not tall else 156.0), UiScale.dp(unit))
	var date_row: HBoxContainer = UiKit.hbox(4.0)
	date_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	date_row.alignment = BoxContainer.ALIGNMENT_CENTER
	phase_icon = UiIconView.new(&"sun", 24.0)
	phase_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	phase_icon.visible = false
	date_row.add_child(phase_icon)
	date_label = UiKit.label("", 14.0, UiPal.INK, true, false)
	date_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	date_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	date_row.add_child(date_label)
	date_card.add_child(date_row)
	# A flat button over the chip takes the tap (a 48 dp touch target).
	var date_tap: Button = Button.new()
	date_tap.name = &"DateTap"
	date_tap.flat = true
	date_tap.focus_mode = Control.FOCUS_ALL
	date_tap.tooltip_text = "Date and weather"
	date_tap.pressed.connect(func() -> void: action.emit(&"date"))
	date_card.add_child(date_tap)
	date_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not date_below:
		top.add_child(date_card)
	if wide:
		top.add_child(_icon_button(&"rot_l", "Look left", 48.0, &"rot_l", ","))
		top.add_child(_icon_button(&"rot_r", "Look right", 48.0, &"rot_r", "."))

	# The tracker and the message line.
	# On the Fold's inner screen a flow that is as wide as the screen: when the chips
	# together are wider than it (large text), the last one drops to a second line instead
	# of running off the screen. Every other form keeps one row.
	var below: Container = UiKit.hbox(6.0)
	if tall and is_inside_tree():
		below = HFlowContainer.new()
		below.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
		below.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
		below.mouse_filter = Control.MOUSE_FILTER_IGNORE
		below.custom_minimum_size.x = UiScale.safe_rect(get_viewport()).size.x - float(margin) * 2.0
	goal_button = UiKit.button("", UiButton.Look.NORMAL, &"flag", 232.0, 48.0)
	goal_button.tone = &"white"
	goal_button.align_left = true
	goal_button.fit_text = false
	goal_button.custom_minimum_size = Vector2(UiScale.dp(300.0 if tall or wide else 232.0), UiScale.dp(60.0 if tall else 56.0))
	goal_button.pressed.connect(func() -> void: action.emit(&"objective"))
	buttons[&"objective"] = goal_button
	below.add_child(goal_button)
	_below = below
	# When the row lays out again (a wider tracker, a new chip), the news line moves with it.
	below.sort_children.connect(place_toast)
	if date_below:
		below.add_child(rating_button)
		below.add_child(date_card)
	below.add_child(_weather_chip())
	toast_panel = UiKit.card(UiPal.PAPER, 8.0, UiPal.EDGE, 20.0)
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.gui_input.connect(_on_toast_input)
	toast_panel.custom_minimum_size.x = UiScale.dp(200.0)
	var toast_row: HBoxContainer = UiKit.hbox(8.0)
	toast_icon = UiIconView.new(&"info", 24.0)
	toast_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toast_row.add_child(toast_icon)
	toast_label = UiKit.label("", 14.0, UiPal.INK, true)
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toast_row.add_child(toast_label)
	toast_panel.add_child(toast_row)
	toast_panel.visible = false
	add_child(toast_panel)
	if not keep.is_empty():
		_start_toast(keep)
		# The rows lay out at the end of this frame: the line is placed then, at
		# the fade it had, so a fold shows no gap and no flash.
		_restore_toast.call_deferred(keep_alpha)
	next_line = null
	if not designer and not editor:
		next_line = UiNextLine.new()
		next_line.acted.connect(next_acted.emit)
		next_line.closed.connect(next_closed.emit)
		next_line.located.connect(next_located.emit)
		next_line.resized.connect(_on_next_resized)
		add_child(next_line)
	# A little more air between the rows at large text, where the speed bar on the
	# right is taller than the left row and the second row runs under it.
	# On a phone the bell is a little taller than the cells beside it, and the
	# weather chip in the second row runs under it: 8 dp keeps them apart.
	var top_left: VBoxContainer = UiKit.vbox(10.0 if UiScale.text_scale > 1.3 else (8.0 if form == UiScale.Form.COMPACT else 4.0))
	top_left.add_child(top)
	if not wide:
		top_left.add_child(below)
	_put(top_left, Control.PRESET_TOP_LEFT, margin)

	# Top right: bell, and speed on Compact and Wide.
	var right: HBoxContainer = UiKit.hbox(4.0)
	bell_button = _icon_button(&"bell", "News", unit, &"bell")
	bell_button.inline = true
	right.add_child(bell_button)
	if not tall:
		right.add_child(_speed_group(unit))
	if wide:
		var top_bar: HBoxContainer = UiKit.hbox(6.0)
		top_bar.add_child(below)
		top_left.add_child(top_bar)
	_put(right, Control.PRESET_TOP_RIGHT, margin)
	if tall:
		var speed: PanelContainer = _speed_group(unit)
		speed_panel = speed
		_put(speed, Control.PRESET_BOTTOM_RIGHT, margin)
		# The bottom row grows with the text size, so the speed buttons ride above it.
		# At large text the tool bar's strip takes a row of its own over its buttons
		# (UiToolBar, stacked), so the speed buttons ride one more row higher.
		var lift: float = UiScale.dp(76.0 + 20.0 * maxf(0.0, UiScale.text_scale - 1.0) + (72.0 if UiScale.text_scale > 1.3 else 0.0))
		speed.offset_top -= lift
		speed.offset_bottom -= lift
		_speed_top = speed.offset_top
		_speed_bottom = speed.offset_bottom

	# Bottom: undo, park, views on one side; the tools on the other.
	var side: float = 64.0 if (tall or wide) else 56.0
	var left_group: HBoxContainer = UiKit.hbox(4.0)
	left_group.add_child(_tool_button(&"undo", "Undo", &"undo", side, "Ctrl+Z"))
	left_group.add_child(_tool_button(&"park", "Park", &"park", side, ""))
	left_group.add_child(_tool_button(&"views", "Views", &"views", side, "F7"))
	tool_group = UiKit.hbox(4.0)
	tool_group.add_child(_tool_button(&"build", "Build", &"build", side, "F2"))
	tool_group.add_child(_tool_button(&"paths", "Paths", &"path", side, "F3"))
	tool_group.add_child(_tool_button(&"scenery", "Scenery", &"scenery", side, "F4"))
	tool_group.add_child(_tool_button(&"land", "Land", &"land", side, "F5"))
	tool_group.add_child(_tool_button(&"demolish", "Demolish", &"demolish", side, "F6"))
	if wide:
		var bar: HBoxContainer = UiKit.hbox(12.0)
		bar.add_child(tool_group)
		bar.add_child(left_group)
		_put(bar, Control.PRESET_CENTER_BOTTOM, margin)
	else:
		_put(left_group, Control.PRESET_BOTTOM_RIGHT if mirror else Control.PRESET_BOTTOM_LEFT, margin)
		_put(tool_group, Control.PRESET_BOTTOM_LEFT if mirror else Control.PRESET_BOTTOM_RIGHT, margin)
	_apply_designer()


## Hides what the designer's field has no use for.
func _apply_designer() -> void:
	if not (designer or editor) or cash_button == null:
		return
	if editor:
		var capsule: Node = speed_buttons[0].get_parent().get_parent() if speed_buttons.has(0) else null
		if capsule is Control:
			(capsule as Control).visible = false
		# The step rail takes the top row. Views still turns the camera.
		for id: StringName in [&"park", &"rot_l", &"rot_r"]:
			var gone: UiButton = buttons.get(id)
			if gone != null:
				gone.visible = false
	for button: UiButton in [cash_button, guests_button, goal_button, bell_button]:
		button.visible = false
	if weather_card != null:
		weather_card.visible = false
	if date_card != null:
		date_card.visible = false
	if rating_button != null:
		rating_button.visible = false
	if editor:
		return
	for id: StringName in [&"paths", &"scenery", &"demolish", &"park"]:
		var hidden: UiButton = buttons.get(id)
		if hidden != null:
			hidden.visible = false


var _speed_top: float = 0.0
var _speed_bottom: float = 0.0


## The speed buttons ride above a tool bar taller than one row (a strip of three
## lines makes Cancel and Done tall). bar_top is the top of the bar on screen, or
## -1 when no bar shows: the buttons then stand where they were built.
func clear_of(bar_top: float) -> void:
	if speed_panel == null or not is_instance_valid(speed_panel):
		return
	var extra: float = 0.0
	if bar_top >= 0.0:
		var resting_bottom: float = get_global_rect().end.y + _speed_bottom
		extra = maxf(0.0, resting_bottom - (bar_top - UiScale.dp(6.0)))
	speed_panel.offset_top = _speed_top - extra
	speed_panel.offset_bottom = _speed_bottom - extra


func _put(node: Control, preset: int, margin: int) -> void:
	add_child(node)
	node.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	# Grow away from the screen edge it is anchored to, so a number that gets
	# longer never pushes a button off the screen.
	var on_right: bool = preset == Control.PRESET_TOP_RIGHT or preset == Control.PRESET_BOTTOM_RIGHT
	var on_bottom: bool = preset == Control.PRESET_BOTTOM_LEFT or preset == Control.PRESET_BOTTOM_RIGHT or preset == Control.PRESET_CENTER_BOTTOM
	if on_right:
		node.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if on_bottom:
		node.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _icon_button(id: StringName, name_text: String, size_dp: float, icon_name: StringName, key: String = "") -> UiButton:
	var button: UiButton = UiKit.button("", UiButton.Look.NORMAL, icon_name, size_dp, size_dp)
	button.tone = &"white"
	button.tooltip_text = name_text
	button.label = ""
	button.key_hint = key
	button.pressed.connect(func() -> void: action.emit(id))
	buttons[id] = button
	return button


func _tool_button(id: StringName, name_text: String, icon_name: StringName, size_dp: float, key: String) -> UiButton:
	var button: UiButton = UiKit.button(name_text, UiButton.Look.NORMAL, icon_name, size_dp, size_dp)
	button.tone = TOOL_TONES.get(id, &"white")
	button.key_hint = key
	button.badge_scale = 0.28
	button.font_sp = 12.0
	button.pressed.connect(func() -> void: action.emit(id))
	buttons[id] = button
	return button


func _speed_group(unit: float) -> PanelContainer:
	var capsule: PanelContainer = UiKit.card(UiPal.PAPER, 3.0, Color(0, 0, 0, 0), 20.0)
	var group: HBoxContainer = UiKit.hbox(2.0)
	capsule.add_child(group)
	var pause: UiButton = UiKit.button("", UiButton.Look.QUIET, &"pause", unit, unit)
	pause.tooltip_text = "Pause (P)"
	pause.pressed.connect(func() -> void: speed_chosen.emit(0))
	group.add_child(pause)
	speed_buttons[0] = pause
	for speed: int in [1, 2, 4]:
		var chip: UiButton = UiKit.button("%dx" % speed, UiButton.Look.QUIET, &"", unit, unit)
		chip.font_sp = 16.0
		chip.pressed.connect(speed_chosen.emit.bind(speed))
		group.add_child(chip)
		speed_buttons[speed] = chip
	return capsule


func _weather_chip() -> PanelContainer:
	weather_card = UiKit.card(UiPal.PAPER, 6.0, Color(0, 0, 0, 0), 22.0)
	weather_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_card.custom_minimum_size.y = UiScale.dp(56.0)
	var row: HBoxContainer = UiKit.hbox(6.0)
	weather_icon = UiIconView.new(&"sun", 30.0)
	weather_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(weather_icon)
	var words: VBoxContainer = UiKit.vbox(0.0)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	weather_label = UiKit.label("", 14.0, UiPal.INK, true, false)
	weather_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if UiScale.text_scale > 1.3:
		# Two short lines at large text, so the chip stays narrow.
		weather_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		weather_label.custom_minimum_size.x = UiScale.dp(170.0)
	words.add_child(weather_label)
	weather_sub = UiKit.label("", 11.0, UiPal.SOFT, false, false)
	weather_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_sub.visible = false
	words.add_child(weather_sub)
	row.add_child(words)
	weather_card.add_child(row)
	weather_card.visible = false
	return weather_card


## What the weather chip shows, from the park. An empty dictionary means this
## park has no weather, so the chip stays hidden.
static func weather_data(park: Park) -> Dictionary:
	if park == null or not park.weather.is_on():
		return {}
	var now: Dictionary = park.weather.state()
	var out: Dictionary = {
		"icon": weather_icon_for(str(now["kind"]), int(now["temperature"])),
		"text": "%s %s" % [str(now["name"]), degrees(int(now["temperature"]))],
		"next": "",
	}
	var next: Dictionary = park.weather.forecast(park)
	if bool(next.get("shown", false)):
		out["next"] = "Tomorrow: %s %s" % [str(next["name"]), degrees(int(next["temperature"]))]
	return out


static func degrees(celsius: int) -> String:
	return "%d°C" % celsius


## The icon for a kind id from Weather.KIND_IDS. Rain at or under freezing is snow.
static func weather_icon_for(kind_id: String, temperature: int) -> StringName:
	match kind_id:
		"sunny":
			return &"sun"
		"partly_cloudy":
			return &"cloud_sun"
		"overcast":
			return &"cloud"
		"light_rain", "heavy_rain":
			return &"snow" if temperature <= 0 else &"rain"
		"storm":
			return &"snow" if temperature <= 0 else &"storm"
	return &"cloud"


## The icon for a light phase id from DayNight.phase_id: sun, half sun with rays
## sinking, moon, half sun with an arrow up. The shapes differ, so the phase
## never depends on color.
static func phase_icon_name(phase: String) -> StringName:
	match phase:
		"dusk":
			return &"dusk"
		"night":
			return &"moon"
		"dawn":
			return &"dawn"
	return &"sun"


## The phase in words: morning, day, evening, night.
static func phase_word(phase: String) -> String:
	match phase:
		"dusk":
			return "Evening"
		"night":
			return "Night"
		"dawn":
			return "Morning"
	return "Day"


## True when this value differs from the one last shown under the key, and
## remembers it. Setting a label or a button state costs a layout, so a value
## that did not change is not set again.
func _new(key: String, value: Variant) -> bool:
	if _shown.has(key) and typeof(_shown[key]) == typeof(value) and _shown[key] == value:
		return false
	_shown[key] = value
	return true


## Puts the numbers on screen. Called a few times a second. Only what changed
## is set. The goal card is measured again when its words or the screen's
## width changed.
func show_numbers(data: Dictionary) -> void:
	if cash_button == null:
		return
	var money_on: bool = bool(data.get("money_on", true))
	if _new("money_on", money_on):
		cash_button.visible = money_on
	_set_cash(int(data.get("cash", 0)))
	var guests_text: String = UiKit.number(int(data.get("guests", 0)))
	if _new("guests", guests_text):
		guests_button.label = guests_text
	sample_trend(int(data.get("cash", 0)), int(data.get("guests", 0)), Time.get_ticks_msec())
	var date_text: String = str(data.get("date", ""))
	if _new("date", date_text):
		date_label.text = date_text
	# The light phase beside the date: four shapes, only in a park with a night.
	var phase: String = str(data.get("phase", ""))
	if _new("phase", phase):
		phase_icon.visible = not phase.is_empty()
		if not phase.is_empty():
			phase_icon.icon = phase_icon_name(phase)
			date_card.get_node("DateTap").set(&"tooltip_text", "%s. Date and weather" % phase_word(phase))
	var rating: int = int(data.get("rating", -1))
	if _new("rating", rating) and not (designer or editor):
		rating_button.visible = rating >= 0
		rating_button.label = str(maxi(0, rating))
		rating_button.tooltip_text = "Park rating %s of 1,000" % UiKit.number(maxi(0, rating))
	var goal_text: String = str(data.get("goal", ""))
	var goal_sub: String = str(data.get("goal_sub", ""))
	var screen_w: float = UiScale.safe_rect(get_viewport()).size.x if is_inside_tree() else 0.0
	var goal_moved: bool = _new("goal", goal_text + "|" + goal_sub + "|%d" % roundi(screen_w))
	if goal_moved:
		if _last_goal != goal_text and not _last_goal.is_empty() and not goal_text.is_empty():
			flash(goal_button)
		_last_goal = goal_text
		goal_button.label = goal_text
		goal_button.sub_label = goal_sub
		goal_button.visible = not goal_text.is_empty()
		_fit_goal()
	var weather: Dictionary = data.get("weather", {}) as Dictionary
	if _new("weather", str(weather)):
		_show_weather(weather)
	_apply_designer()
	var speed: int = int(data.get("speed", 0))
	if _new("speed", speed):
		for key: int in speed_buttons:
			speed_buttons[key].active = key == speed
	var undo: UiButton = buttons.get(&"undo")
	var can_undo: bool = bool(data.get("can_undo", false))
	var undo_reason: String = str(data.get("undo_reason", ""))
	if undo != null and _new("undo", "%s|%s" % [can_undo, undo_reason]):
		undo.disabled = not can_undo
		undo.reason = undo_reason if not undo_reason.is_empty() else UiUndoState.NOTHING
	var unread: int = int(data.get("unread", 0))
	if _new("unread", unread):
		bell_button.label = "" if unread <= 0 else ("9+" if unread > 9 else str(unread))
		bell_button.sub_label = ""
		bell_button.badge = &""
		bell_button.tooltip_text = "News, %d unread" % unread if unread > 0 else "News"


func _show_weather(info: Dictionary) -> void:
	if weather_card == null:
		return
	weather_card.visible = not info.is_empty()
	if info.is_empty():
		return
	weather_icon.icon = StringName(info["icon"])
	weather_label.text = str(info["text"])
	var next_text: String = str(info.get("next", ""))
	weather_sub.text = next_text
	# At large text today's words take two lines already. A third would push the
	# row into the tools below it, so tomorrow stands in the date card only.
	weather_sub.visible = not next_text.is_empty() and UiScale.text_scale <= 1.3
	# A long goal at large text on a narrow phone leaves no room for the words: the
	# icon and the degrees stay, the whole line is in the date card.
	var two_lines: bool = weather_label.autowrap_mode != TextServer.AUTOWRAP_OFF
	weather_label.custom_minimum_size.x = UiScale.dp(170.0) if two_lines else 0.0
	if _below is HBoxContainer and _below.is_inside_tree():
		var safe: Rect2 = UiScale.safe_rect(get_viewport())
		if _below.global_position.x + _below.get_combined_minimum_size().x > safe.end.x:
			weather_label.text = str(info["text"]).get_slice(" ", str(info["text"]).get_slice_count(" ") - 1)
			weather_sub.visible = false
			if two_lines:
				weather_label.custom_minimum_size.x = UiScale.dp(60.0)


## Hides the tool buttons while a placement tool uses their place (UX 5.1).
func set_tools_hidden(hidden: bool) -> void:
	if tool_group != null:
		tool_group.visible = not hidden


## The row under the cash chip (goal, date, weather) gives its place to a
## ghost that needs the room: at large text it is half the screen's height.
func set_below_hidden(hidden: bool) -> void:
	if _below != null:
		_below.visible = not hidden


## True while the message line would lie over a control in avoid.
func toast_blocked() -> bool:
	if toast_panel == null or not toast_panel.visible:
		return false
	var line: Rect2 = toast_panel.get_global_rect()
	for item: Control in avoid:
		if item == null or not is_instance_valid(item) or not item.is_visible_in_tree():
			continue
		var cut: Rect2 = line.intersection(item.get_global_rect())
		if cut.size.x > 1.0 and cut.size.y > 1.0:
			return true
	return false




## The rectangle of a button in viewport coordinates, for popovers.
func rect_of(id: StringName) -> Rect2:
	if id == &"date" and date_card != null:
		return date_card.get_global_rect()
	var button: UiButton = buttons.get(id)
	if button == null:
		return Rect2(size * 0.5, Vector2.ZERO)
	return button.get_global_rect()


## A short line near the top, gone after a few seconds. It takes touches only
## when on_tap is given (UX 7.5): a tap calls it and ends the line.
## A notice stays where it appears, fades in and fades out once, and never
## blinks. answer is true for the reply to something the player just did: it
## replaces the line on show at once. News (answer false) waits until the line
## on show was readable (MIN_READ_S); at most two wait, a tappable one first,
## and the bell keeps every one. The same words again only keep the line longer.
func show_toast(text: String, seconds: float = 4.0, on_tap: Callable = Callable(), answer: bool = true, icon: StringName = &"") -> void:
	if toast_panel == null:
		return
	var entry: Dictionary = {"text": text, "seconds": seconds, "tap": on_tap, "icon": icon, "answer": answer}
	var showing: bool = toast_panel.visible and _toast_left_s > 0.0
	if showing and toast_label.text == text:
		_toast_left_s = maxf(_toast_left_s, seconds)
		_toast_answer = _toast_answer or answer
		if on_tap.is_valid():
			_toast_tap = on_tap
		return
	for waiting: Dictionary in _toast_queue:
		if str(waiting["text"]) == text:
			waiting["seconds"] = maxf(float(waiting["seconds"]), seconds)
			waiting["answer"] = bool(waiting.get("answer", false)) or answer
			return
	if showing and not answer:
		_toast_queue.append(entry)
		if _toast_queue.size() > 2:
			# The least important goes: a plain line before a tappable one, the oldest first.
			var drop: int = 0
			for i: int in _toast_queue.size():
				if not (_toast_queue[i]["tap"] as Callable).is_valid():
					drop = i
					break
			_toast_queue.remove_at(drop)
		return
	_start_toast(entry)


## Puts a notice on show. A line that is already up keeps its fade and its
## place: only the words change.
func _start_toast(entry: Dictionary) -> void:
	var text: String = str(entry["text"])
	var on_tap: Callable = entry["tap"]
	var was_up: bool = toast_panel.visible and _toast_left_s > 0.0
	shown_serial += 1
	toast_label.text = text
	var icon: StringName = entry["icon"]
	toast_icon.icon = icon if icon != &"" else (&"locate" if on_tap.is_valid() else (&"check" if text.begins_with("Done") else &"info"))
	_toast_tap = on_tap
	toast_panel.mouse_filter = Control.MOUSE_FILTER_STOP if on_tap.is_valid() else Control.MOUSE_FILTER_IGNORE
	toast_panel.custom_minimum_size.y = UiScale.dp(48.0) if on_tap.is_valid() else 0.0
	toast_panel.visible = true
	# Never a line that ends within a second of coming in.
	_toast_left_s = maxf(float(entry["seconds"]), MIN_SHOWN_S)
	_open_s = 0.0
	_toast_wait_s = 0.0
	_toast_answer = bool(entry.get("answer", false))
	_toast_settle = 3
	_fit_toast()
	if not was_up:
		_gate_hold = 0.0
		_closed_s = 0.0
		_closed_by_row = false
		_was_covered = toast_covered
		_place_dirty = true
		place_toast()
		_gate_open = not toast_covered and not toast_blocked()
		toast_panel.modulate.a = 0.0
	if text.begins_with("Done"):
		flash(goal_button)


func _restore_toast(alpha: float) -> void:
	if toast_panel == null or not is_instance_valid(toast_panel) or not toast_panel.visible or not is_inside_tree():
		return
	_place_dirty = true
	place_toast()
	if _place_dirty:
		return
	_fit_toast()
	_gate_open = not toast_covered and not toast_blocked()
	toast_panel.modulate.a = alpha


## The next notice that waits goes on show: a tappable one first.
func _toast_from_queue() -> void:
	if _toast_queue.is_empty():
		toast_panel.visible = false
		return
	var pick: int = 0
	for i: int in _toast_queue.size():
		if (_toast_queue[i]["tap"] as Callable).is_valid():
			pick = i
			break
	var entry: Dictionary = _toast_queue[pick]
	_toast_queue.remove_at(pick)
	_start_toast(entry)


## A happy message: the message line with a star, and a short burst of stars
## at its corner (settled stars at once with reduce motion on). The stars go
## after a few seconds. The words carry the meaning.
## A second happy moment while one is on show waits its turn (at most two
## wait), so the stars and the words never run over each other.
const CELEBRATE_S: float = 4.5
var _celebrating: bool = false
var _celebrate_waiting: Array[String] = []


func celebrate(text: String) -> void:
	if toast_panel == null:
		return
	if _celebrating:
		if _celebrate_waiting.size() < 2 and not _celebrate_waiting.has(text):
			_celebrate_waiting.append(text)
		return
	show_toast(text, CELEBRATE_S, Callable(), true, &"star")
	var burst: UiSparkle = UiSparkle.new(110.0, 44.0)
	burst.name = &"Celebration"
	add_child(burst)
	# Outside the tree no timer can end it, so it is not counted as running.
	if not is_inside_tree():
		return
	_celebrating = true
	_place_celebration.call_deferred(burst)
	get_tree().create_timer(2.8).timeout.connect(func() -> void:
		if is_instance_valid(burst):
			burst.queue_free())
	get_tree().create_timer(CELEBRATE_S).timeout.connect(_celebration_over)


func _celebration_over() -> void:
	_celebrating = false
	if _celebrate_waiting.is_empty():
		return
	celebrate(_celebrate_waiting.pop_front())


func _place_celebration(burst: Control) -> void:
	if not is_instance_valid(burst) or toast_panel == null:
		return
	var rect: Rect2 = toast_panel.get_global_rect()
	burst.global_position = Vector2(rect.end.x - burst.size.x - UiScale.dp(8.0), rect.position.y - burst.size.y * 0.7)


## True when the top row, with the rating and the date, leaves room for the bell
## and the speed buttons on the right. A narrow phone says no, and the rating
## and the date go to the row below, as they do at large text.
func _top_row_fits(form: int, unit: float) -> bool:
	if form != UiScale.Form.COMPACT or not is_inside_tree():
		return true
	var cash: float = maxf(UiScale.dp(120.0), UiFont.regular().get_string_size("-$9,999,999", HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(16.0)).x + UiScale.dp(58.0)) + UiScale.dp(20.0)
	var left: float = UiScale.dp(unit) + cash + UiScale.dp(108.0) + UiScale.dp(100.0) + UiScale.dp(112.0) + UiScale.dp(16.0)
	# The bell and the four speed buttons, with the gaps between them and the margins.
	var right: float = UiScale.dp(unit) * 5.0 + UiScale.dp(24.0)
	return left + right <= UiScale.safe_rect(get_viewport()).size.x


## The lowest edge of the top rows (numbers, goal, rating, date), in screen
## coordinates: what a row that sits over the park must stay under.
func top_end() -> float:
	var end: float = 0.0
	for item: Control in [cash_button, _below]:
		if item != null and is_instance_valid(item) and item.is_visible_in_tree():
			end = maxf(end, item.get_global_rect().end.y)
	return end


## The part of the screen no panel covers. The message line sits inside it.
func set_free_rect(rect: Rect2) -> void:
	free_rect = rect
	place_toast()


## Gives the tracker the room its words need. At large text the tracker grows
## wider first (up to about half the screen), then taller, so "0 of 300 guests"
## and the deadline are never cut with "...".
func _fit_goal() -> void:
	if goal_button == null or not goal_button.visible:
		return
	var tall: bool = form == UiScale.Form.TALL
	var wide: bool = form == UiScale.Form.WIDE
	var base_w: float = UiScale.dp(300.0 if tall or wide else 232.0)
	var base_h: float = UiScale.dp(60.0 if tall else 56.0)
	var bold: Font = UiFont.bold()
	var plain: Font = UiFont.regular()
	var size_px: int = UiScale.sp(goal_button.font_sp)
	var sub_px: int = UiScale.sp(12.0)
	var icon_room: float = UiScale.dp(60.0)
	var edge: float = UiScale.dp(16.0)
	var main_w: float = bold.get_string_size(goal_button.label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + icon_room
	var sub_w: float = plain.get_string_size(goal_button.sub_label, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px).x + edge
	var screen_w: float = 0.0
	if is_inside_tree():
		screen_w = UiScale.safe_rect(get_viewport()).size.x
	var cap: float = maxf(base_w, minf(screen_w * 0.5, UiScale.dp(520.0))) if screen_w > 0.0 else base_w
	var width: float = clampf(maxf(main_w, sub_w), base_w, cap)
	var main_lines: int = 1 if main_w <= width else 2
	var sub_lines: int = 0 if goal_button.sub_label.is_empty() else (1 if sub_w <= width else 2)
	var need: float = UiScale.dp(10.0) + bold.get_height(size_px) * main_lines + plain.get_height(sub_px) * sub_lines
	if sub_lines == 2:
		need = maxf(need, UiScale.dp(92.0))
	var wanted: Vector2 = Vector2(width, maxf(base_h, need))
	if goal_button.custom_minimum_size != wanted:
		goal_button.custom_minimum_size = wanted
		# The row moved: the news line finds its place again after the layout.
		if toast_panel != null and toast_panel.visible:
			place_toast.call_deferred()


## Puts the message line in the top of the free area, beside the goal tracker
## when it fits, else under it. The place is worked out when a notice starts and
## again only when the layout really changes (the screen or the free area
## changes, or a row now lies over the line), then the line moves once.
func place_toast() -> void:
	if toast_panel == null or not toast_panel.visible or not is_inside_tree():
		return
	var key: Array = [get_viewport_rect().size, free_rect, UiScale.text_scale, form, UiScale.k]
	var width: float = _toast_width()
	if not _place_dirty and key == _place_key and not _line_over_rows(width):
		return
	var spot: Vector3 = _toast_spot(width)
	if spot.z < 0.0:
		return
	_place_dirty = false
	_place_key = key
	var wide: float = spot.z
	if absf(toast_panel.custom_minimum_size.x - wide) > 0.5:
		toast_panel.custom_minimum_size.x = wide
		_fit_toast()
	# Every number is in screen coordinates, and the HUD itself sits inside
	# the safe area, so the position is set globally.
	toast_panel.global_position = Vector2(spot.x, spot.y)


## Gives the panel the height its wrapped words need now, not a frame later:
## the row is laid out at the panel's width first, then the panel shrinks to fit.
func _fit_toast() -> void:
	toast_panel.reset_size()
	var row: Container = toast_panel.get_child(0) as Container
	if row != null:
		row.notification(Container.NOTIFICATION_SORT_CHILDREN)
	toast_panel.reset_size()


func _toast_width() -> float:
	return minf(UiScale.dp(400.0) * clampf(UiScale.text_scale, 1.0, 1.6), maxf(UiScale.dp(160.0), get_viewport_rect().size.x))


## The rows the line must not lie over: the top row, the tracker row, the time
## controls, the bell. The top row counts because a line that starts with the
## park finds its place before that row is laid out.
func _line_over_rows(width: float) -> bool:
	var line: Rect2 = Rect2(toast_panel.global_position, Vector2(maxf(width, toast_panel.size.x), toast_panel.size.y))
	var gap: float = 1.0
	if cash_button != null and cash_button.is_visible_in_tree() and cash_button.get_parent() != null:
		for child: Node in cash_button.get_parent().get_children():
			var chip: Control = child as Control
			if chip != null and chip.visible and line.intersection(chip.get_global_rect().grow(-gap)).get_area() > 1.0:
				return true
	if _below != null and _below.is_visible_in_tree():
		for child: Node in _below.get_children():
			var item: Control = child as Control
			if item != null and item.visible and line.intersection(item.get_global_rect().grow(-gap)).get_area() > 1.0:
				return true
	if bell_button != null and bell_button.is_visible_in_tree() and bell_button.get_global_rect().position.y < UiScale.dp(200.0) and line.intersection(bell_button.get_global_rect().grow(-gap)).get_area() > 1.0:
		return true
	var pause: UiButton = speed_buttons.get(0)
	if pause != null and pause.is_visible_in_tree() and pause.get_parent() != null:
		var group: Control = (pause.get_parent() as Control).get_parent() as Control
		if group != null and group.position.y < UiScale.dp(200.0) and line.intersection(group.get_global_rect().grow(-gap)).get_area() > 1.0:
			return true
	return false


## Where the line goes: x, y and the width it takes (in z); z is -1 while the
## rows are not laid out yet.
func _toast_spot(width_wanted: float) -> Vector3:
	var gap: float = UiScale.dp(6.0)
	var area: Rect2 = free_rect if free_rect.size.x > 0.0 else get_viewport_rect()
	area = area.intersection(UiScale.safe_rect(get_viewport()))
	var x: float = area.position.x + gap
	var y: float = UiScale.dp(6.0)
	var under_y: float = -1.0
	if cash_button != null:
		y = cash_button.get_global_rect().end.y + UiScale.dp(4.0)
	if _below != null and _below.is_visible_in_tree():
		var tracker: Rect2 = Rect2()
		for child: Node in _below.get_children():
			var item: Control = child as Control
			if item != null and item.visible:
				tracker = item.get_global_rect() if tracker.size.x <= 0.0 else tracker.merge(item.get_global_rect())
		# A row that is not laid out yet (it starts left of the screen safe area): keep
		# the old place, the next call finds the right one.
		if tracker.size.x > 0.0 and tracker.position.x < UiScale.safe_rect(get_viewport()).position.x - 1.0:
			return Vector3(0.0, 0.0, -1.0)
		if tracker.size.x > 0.0:
			y = tracker.position.y
			under_y = tracker.end.y + gap
			if tracker.position.x >= area.position.x - 1.0 and tracker.end.x < area.end.x:
				x = tracker.end.x + gap
			elif tracker.end.x > area.position.x and tracker.position.x < area.end.x:
				# The row is wider than the free part of the screen (a panel is
				# open): the line goes under it, not over it.
				y = under_y
	# A column beside the tracker that is too narrow for a few words at the
	# size of the text: the line goes under the tracker, from the left.
	var wanted_room: float = UiScale.dp(220.0) * clampf(UiScale.text_scale, 1.0, 2.0)
	if under_y >= 0.0 and area.end.x - x - gap < wanted_room:
		x = area.position.x + gap
		y = under_y
	var room: float = maxf(UiScale.dp(160.0), area.end.x - x - gap)
	var width: float = minf(width_wanted, room)
	# Never closer to the right edge than the usual margin: when the line does
	# not fit beside the tracker, it goes under it, from the left.
	if under_y >= 0.0 and x + width > area.end.x - gap:
		x = area.position.x + gap
		y = under_y
		width = minf(UiScale.dp(400.0), area.size.x - gap * 2.0)
	# Keep a gap under the bell and the time controls when the line runs below them.
	var pause: UiButton = speed_buttons.get(0)
	if pause != null and pause.is_visible_in_tree() and pause.get_parent() != null:
		var group: Control = (pause.get_parent() as Control).get_parent() as Control
		if group != null and group.position.y < UiScale.dp(200.0):
			var speed_rect: Rect2 = group.get_global_rect()
			if bell_button != null and bell_button.is_visible_in_tree():
				speed_rect = speed_rect.merge(bell_button.get_global_rect())
			if x + width > speed_rect.position.x - gap and y < speed_rect.end.y + gap:
				y = speed_rect.end.y + gap
	elif bell_button != null and bell_button.is_visible_in_tree() and bell_button.get_global_rect().position.y < UiScale.dp(200.0):
		var bell_rect: Rect2 = bell_button.get_global_rect()
		if x + width > bell_rect.position.x - gap and y < bell_rect.end.y + gap:
			y = bell_rect.end.y + gap
	return Vector3(x, y, width)


## Shows the next step, or hides the line for an empty one, and puts it above
## the tool group (UX 7.7): right aligned above the right tools on a phone and
## the Fold's cover, above the speed buttons on the open Fold, and centered
## above the tool bar on Windows. It stays inside the free view.
func show_next(step: Dictionary) -> void:
	if next_line == null:
		return
	var changed: bool = not next_line.shows(step)
	var was_visible: bool = next_line.visible
	next_line.show_step(step)
	if not next_line.visible or not is_inside_tree():
		return
	var gap: float = UiScale.dp(8.0)
	var area: Rect2 = free_rect if free_rect.size.x > 0.0 else get_viewport_rect()
	area = area.intersection(UiScale.safe_rect(get_viewport()))
	# Larger text gets a wider line, so it never grows tall enough to reach the top row.
	var width: float = minf(UiScale.dp(520.0) * maxf(1.0, UiScale.text_scale), area.size.x - gap * 2.0)
	if next_line.custom_minimum_size.x != width:
		next_line.custom_minimum_size.x = width
		changed = true
	# A changed line gets the size its words need in this very call (a wrapped
	# label only knows its height once it has its width), so it never moves for
	# a frame or two after its text changes.
	if changed:
		next_line.fit_now()
		_next_settle = 0 if was_visible else 1
	# A line that has just come in is not drawn for its first frame.
	if _next_settle > 0:
		_next_settle -= 1
		next_line.modulate.a = 0.0
	else:
		next_line.modulate.a = 1.0
	var wide: bool = form == UiScale.Form.WIDE
	var base: Control = tool_group
	if wide and tool_group != null and tool_group.get_parent() is HBoxContainer:
		base = tool_group.get_parent()
	elif form == UiScale.Form.TALL and speed_buttons.has(0):
		base = speed_buttons[0].get_parent().get_parent()
	if base == null:
		return
	var anchor: Rect2 = base.get_global_rect()
	_put_next(anchor, area, gap, wide)
	# Under the goal and date cards there is only so much room. A line that
	# reaches into them puts its button beside the text, which is shorter.
	if form == UiScale.Form.COMPACT and _below != null and _below.visible and not next_line.squeezed and next_line.global_position.y < _below.get_global_rect().end.y + gap * 0.5:
		next_line.squeeze()
		next_line.fit_now()
		_put_next(anchor, area, gap, wide)
	_clear_hinge(area, gap)
	# A fresh message line is the newer news: the next step waits until it is gone.
	# It goes by whether the line is on show (its gate), not by its fade, so the
	# next step does not come and go with the fade.
	if toast_panel != null and toast_panel.visible and _gate_open and toast_panel.get_global_rect().intersects(next_line.get_global_rect()):
		next_line.visible = false


## Puts the next step line above its anchor, right aligned (centered on
## Windows, left on a mirrored phone), inside the free area.
func _put_next(anchor: Rect2, area: Rect2, gap: float, wide: bool) -> void:
	_next_anchor = anchor
	_next_area = area
	_next_gap = gap
	_next_wide = wide
	var x: float = anchor.end.x - next_line.size.x
	if wide:
		x = anchor.get_center().x - next_line.size.x * 0.5
	elif mirror and form == UiScale.Form.COMPACT:
		x = anchor.position.x
	x = clampf(x, area.position.x + gap, maxf(area.position.x + gap, area.end.x - gap - next_line.size.x))
	next_line.global_position = Vector2(x, anchor.position.y - gap - next_line.size.y)


func _on_next_resized() -> void:
	if next_line == null or not next_line.visible or _next_anchor.size == Vector2.ZERO:
		return
	_put_next(_next_anchor, _next_area, _next_gap, _next_wide)
	_clear_hinge(_next_area, _next_gap)


## On the open Fold no button of the next step line lies in the crease (the
## hinge band). The line moves up until its buttons are above it, when the rows
## at the top leave the room. The line is placed afresh on every call, so this
## never adds up.
func _clear_hinge(area: Rect2, gap: float) -> void:
	var screen_dp: Vector2 = UiScale.size_dp(get_viewport())
	if not UiScale.has_hinge_band(screen_dp):
		return
	var band: Vector2 = UiScale.hinge_band(screen_dp.y)
	var band_top: float = UiScale.dp(band.x)
	var band_end: float = UiScale.dp(band.y)
	var hit: bool = false
	for control: UiButton in [next_line.button, next_line.close_button]:
		if control != null and control.is_visible_in_tree():
			var rect: Rect2 = control.get_global_rect()
			if rect.end.y > band_top and rect.position.y < band_end:
				hit = true
	if not hit:
		return
	var rows_end: float = area.position.y
	if _below != null and _below.visible:
		rows_end = maxf(rows_end, _below.get_global_rect().end.y)
	elif cash_button != null:
		rows_end = maxf(rows_end, cash_button.get_global_rect().end.y)
	var top: float = next_line.global_position.y - (next_line.get_global_rect().end.y - (band_top - gap * 0.5))
	if top >= rows_end + gap * 0.5:
		next_line.global_position.y = roundf(top)


## A tap on a toast that has an action runs it and clears the line.
func _on_toast_input(event: InputEvent) -> void:
	var press: InputEventMouseButton = event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT or not _toast_tap.is_valid():
		return
	var action: Callable = _toast_tap
	_toast_tap = Callable()
	_toast_left_s = 0.0
	toast_panel.accept_event()
	_toast_from_queue()
	action.call()


func tick_toast(delta: float) -> void:
	if toast_panel == null or not toast_panel.visible:
		return
	place_toast()
	if _toast_settle > 0:
		_toast_settle -= 1
		_fit_toast()
	_update_gate(delta)
	var target: float = 0.0
	if _gate_open:
		_toast_left_s -= delta
		_open_s += delta
		_toast_wait_s = 0.0
		target = clampf(_toast_left_s / TOAST_END_S, 0.0, 1.0)
		# News that waits starts the end of the line on show once it was readable.
		# (counted from when it last came up, so one that comes back after a card is read again).
		if not _toast_queue.is_empty() and _open_s >= MIN_READ_S:
			_toast_left_s = minf(_toast_left_s, TOAST_END_S)
	else:
		_closed_s += delta
		_toast_wait_s += delta
		if _toast_wait_s > TOAST_WAIT_MAX_S and not _toast_answer:
			_toast_left_s = 0.0
	var alpha: float = toast_panel.modulate.a
	if UiScale.reduce_motion:
		alpha = 1.0 if target > 0.0 else 0.0
	else:
		var step: float = minf(1.0, delta / TOAST_FADE_S)
		alpha = minf(target, alpha + step) if target > alpha else maxf(target, alpha - step)
	toast_panel.modulate.a = alpha
	# A line that waits is clear, so it takes no tap meant for what lies under it.
	# Nor while a row came to lie under it.
	var takes: bool = _toast_tap.is_valid() and _gate_open and not toast_blocked()
	toast_panel.mouse_filter = Control.MOUSE_FILTER_STOP if takes else Control.MOUSE_FILTER_IGNORE
	if _toast_left_s <= 0.0 and (alpha <= 0.0 or not _gate_open):
		_toast_from_queue()


## Decides whether the line may show. A card over the park closes it at once
## and opens it at once. Lying over a control (the bar, a row) closes it only
## after GATE_HOLD_S and opens it only after as long clear, so a place that
## alternates by a pixel does not blink.
func _update_gate(delta: float) -> void:
	var raw: bool = not toast_covered and not toast_blocked()
	if toast_covered != _was_covered:
		_was_covered = toast_covered
		_gate_hold = 0.0
		# A card closes the line at once. When the card goes, the rows under it
		# lay out again, so the line waits GATE_HOLD_S to be sure it has room.
		if toast_covered:
			_closed_by_row = false
			_set_gate(false)
		return
	# A row the player just opened (chips, a bar) gets its place at once, as a card
	# does. The wait below is only for rows that were there before.
	var rows: Array[int] = _visible_rows()
	var new_rows: bool = false
	for id: int in rows:
		new_rows = new_rows or not _rows_seen.has(id)
	_rows_seen = rows
	if raw == _gate_open:
		_gate_hold = 0.0
		_row_opened = false
		return
	# A row the player opened closes the line at once, as a card does, even when
	# the line has only just come up. The reading time below is for rows that
	# change by themselves.
	_row_opened = _row_opened or (new_rows and not raw)
	_gate_hold += GATE_HOLD_S if new_rows and not raw else delta
	if _gate_hold < GATE_HOLD_S:
		return
	if _gate_open:
		# A row came to lie over the line: the line moves below it, once, and stays up.
		if _dodge_toast():
			_gate_hold = 0.0
			return
		# A line that has only just come in is read first, then it gives way.
		if _open_s < MIN_READ_S and not _row_opened:
			return
		_closed_by_row = true
		_set_gate(false)
		return
	# Back after a row hid it: only once the row has stayed away a while.
	if _closed_by_row and _closed_s < MIN_CLOSED_S:
		return
	_set_gate(true)


## Moves the line down under the rows (avoid) that lie over it, when it still
## fits in the free area there. True when that cleared it; else the line stays.
func _dodge_toast() -> bool:
	if not is_inside_tree():
		return false
	var line: Rect2 = toast_panel.get_global_rect()
	var gap: float = UiScale.dp(6.0)
	var y: float = line.position.y
	for item: Control in avoid:
		if item == null or not is_instance_valid(item) or not item.is_visible_in_tree():
			continue
		var rect: Rect2 = item.get_global_rect()
		var cut: Rect2 = line.intersection(rect)
		if cut.size.x > 1.0 and cut.size.y > 1.0:
			y = maxf(y, rect.end.y + gap)
	var area: Rect2 = free_rect if free_rect.size.x > 0.0 else get_viewport_rect()
	area = area.intersection(UiScale.safe_rect(get_viewport()))
	if y <= line.position.y or y + line.size.y > area.end.y:
		return false
	var old: Vector2 = toast_panel.global_position
	toast_panel.global_position.y = y
	if toast_blocked():
		toast_panel.global_position = old
		return false
	return true


## The rows in avoid that are on show now, by instance id.
func _visible_rows() -> Array[int]:
	var rows: Array[int] = []
	for item: Control in avoid:
		if item != null and is_instance_valid(item) and item.is_visible_in_tree():
			rows.append(item.get_instance_id())
	return rows


func _set_gate(open: bool) -> void:
	# A line that comes back after waiting is read for at least MIN_SHOWN_S: it never
	# pops up with a blink of time left.
	if open and not _gate_open:
		_toast_left_s = maxf(_toast_left_s, MIN_SHOWN_S)
		_open_s = 0.0
	if not open and _gate_open:
		_closed_s = 0.0
	_gate_open = open
	_gate_hold = 0.0
	_row_opened = false


## Looks at money and guests every few seconds and sets the little arrows by
## them: up when they grew, down when they fell, none when they hold. now_ms
## is the clock of the screen (a test passes its own).
func sample_trend(cash: int, guests: int, now_ms: int) -> void:
	if cash_button == null:
		return
	if _trend_at_ms < 0:
		_trend_at_ms = now_ms
		_trend_cash = cash
		_trend_guests = guests
		return
	if now_ms - _trend_at_ms < TREND_EVERY_MS:
		return
	var d_cash: int = cash - _trend_cash
	var d_guests: int = guests - _trend_guests
	cash_button.trend = 0 if absi(d_cash) < CASH_TREND_MIN else (1 if d_cash > 0 else -1)
	guests_button.trend = 0 if absi(d_guests) < GUEST_TREND_MIN else (1 if d_guests > 0 else -1)
	_trend_at_ms = now_ms
	_trend_cash = cash
	_trend_guests = guests


## Sets the cash. It counts up to a new number so a sale is seen, unless reduce
## motion is on.
func _set_cash(cash: int) -> void:
	var gain: int = cash - _cash_target
	_cash_target = cash
	if not _cash_known or UiScale.reduce_motion:
		_cash_known = true
		_cash_shown = float(cash)
		if _new("cash_label", cash):
			cash_button.label = UiKit.money_whole(cash)
		return
	if gain >= 10000:
		pop(cash_button, 1.06)
	set_process(true)


func _process(delta: float) -> void:
	var diff: float = float(_cash_target) - _cash_shown
	if absf(diff) < 100.0 or UiScale.reduce_motion:
		_cash_shown = float(_cash_target)
		set_process(false)
	else:
		_cash_shown += diff * minf(1.0, delta * 7.0)
	if cash_button != null:
		cash_button.label = UiKit.money_whole(roundi(_cash_shown))


## A small bounce on a control. Does nothing when reduce motion is on.
## A brief glow for a card at the edge of the screen, where growing it would leave the safe area.
func flash(node: Control) -> void:
	if node == null or UiScale.reduce_motion or not is_inside_tree() or not node.visible:
		return
	var old: Tween = _pops.get(node)
	if old != null and old.is_valid():
		old.kill()
	node.modulate = Color(1.0, 0.93, 0.55)
	var tween: Tween = create_tween()
	tween.tween_property(node, "modulate", Color.WHITE, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pops[node] = tween


func pop(node: Control, amount: float = 1.1) -> void:
	if node == null or UiScale.reduce_motion or not is_inside_tree() or not node.visible:
		return
	var old: Tween = _pops.get(node)
	if old != null and old.is_valid():
		old.kill()
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE
	var tween: Tween = create_tween()
	tween.tween_property(node, "scale", Vector2.ONE * amount, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pops[node] = tween
