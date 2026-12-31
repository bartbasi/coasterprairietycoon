# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiTrackPanel
extends Control
## The track build window (UX 4). Every control sits where UX 4.5 puts it, at
## the size it gives, for the phone, the Fold5 inner screen and Windows. The
## panel only shows what TrackTool says and calls TrackTool. It reads a ride
## for the test card and sends one command from it (open the ride).
##
## Positions are reference dp. A control on the left stays that far from the
## left safe edge, a control on the right that far from the right safe edge.
## On the Fold5 the rows by the hinge are placed from the screen middle (UX
## 2.6). The left primary side is the mirror image.

signal action(name: StringName)
signal ride_panel_requested(ride_id: int)
signal hint(text: String)
## The test card's repair button was tapped.
signal fix_requested(ride_id: int)
## The test card's Connect button was tapped.
signal connect_requested(ride_id: int)
## The test card's park engineer button was tapped.
signal engineer_requested(ride_id: int)
signal undo_fix_requested(ride_id: int)

## Hints told once for the whole run, so a player is not nagged.
static var _vertical_hint_shown: bool = false
static var _launch_hint_shown: bool = false
static var _story_hint_shown: bool = false

## Reference screens: width, height, left inset, bottom inset (UX 4.5).
## The story ride's scenes stand on straight, level pieces.
## The context button's type size, in sp.
const CONTEXT_SP: float = 14.0
const STORY_RIDE: String = "story_ride"
const STORY_HINT: String = "Straight pieces hold story scenes. Keep some track straight and level."
const REF_PHONE: Vector4 = Vector4(780.0, 360.0, 32.0, 16.0)
const REF_FOLD: Vector4 = Vector4(900.0, 750.0, 0.0, 16.0)

## [x, y, w, h, side, row]. side: L or R. row: T top, B bottom, M by the hinge.
const PHONE: Dictionary[StringName, Array] = {
	&"close": [40, 0, 48, 48, "L", "T"], &"pause": [568, 0, 48, 48, "R", "T"],
	&"rot_l": [620, 0, 48, 48, "R", "T"], &"rot_r": [672, 0, 48, 48, "R", "T"], &"follow": [724, 0, 48, 48, "R", "T"],
	&"s2": [40, 56, 64, 52, "L", "T"], &"s1": [40, 112, 64, 52, "L", "T"], &"s0": [40, 168, 64, 52, "L", "T"],
	&"s-1": [40, 224, 64, 52, "L", "T"], &"s-2": [40, 280, 64, 52, "L", "T"],
	&"switch": [112, 56, 56, 52, "L", "T"], &"elements": [112, 112, 56, 52, "L", "T"], &"lift": [112, 168, 56, 52, "L", "T"],
	&"extras": [112, 224, 56, 52, "L", "T"], &"demolish_last": [112, 280, 56, 52, "L", "T"],
	&"context": [572, 56, 200, 48, "R", "T"],
	&"b-1": [572, 112, 64, 48, "R", "T"], &"b0": [640, 112, 64, 48, "R", "T"], &"b1": [708, 112, 64, 48, "R", "T"],
	&"t-1": [572, 168, 64, 64, "R", "T"], &"t0": [640, 168, 64, 64, "R", "T"], &"t1": [708, 168, 64, 64, "R", "T"],
	&"undo": [604, 268, 64, 64, "R", "B"], &"build": [676, 240, 96, 96, "R", "B"],
}
const FOLD: Dictionary[StringName, Array] = {
	&"close": [16, 290, 56, 56, "L", "M"], &"pause": [648, 290, 56, 56, "R", "M"],
	&"rot_l": [708, 290, 56, 56, "R", "M"], &"rot_r": [768, 290, 56, 56, "R", "M"], &"follow": [828, 290, 56, 56, "R", "M"],
	&"s2": [16, 414, 72, 60, "L", "B"], &"s1": [16, 478, 72, 60, "L", "B"], &"s0": [16, 542, 72, 60, "L", "B"],
	&"s-1": [16, 606, 72, 60, "L", "B"], &"s-2": [16, 670, 72, 60, "L", "B"],
	&"switch": [96, 414, 64, 60, "L", "B"], &"elements": [96, 478, 64, 60, "L", "B"], &"lift": [96, 542, 64, 60, "L", "B"],
	&"extras": [96, 606, 64, 60, "L", "B"], &"demolish_last": [96, 670, 64, 60, "L", "B"],
	&"context": [660, 414, 224, 56, "R", "B"],
	&"b-1": [660, 478, 72, 56, "R", "B"], &"b0": [736, 478, 72, 56, "R", "B"], &"b1": [812, 478, 72, 56, "R", "B"],
	&"t-1": [660, 542, 72, 72, "R", "B"], &"t0": [736, 542, 72, 72, "R", "B"], &"t1": [812, 542, 72, 72, "R", "B"],
	&"undo": [692, 658, 72, 72, "R", "B"], &"build": [772, 618, 112, 112, "R", "B"],
}
## Windows: relative to the dock, 360 by 384 dp (UX 4.5).
const DOCK_SIZE: Vector2 = Vector2(360.0, 384.0)
const WIDE: Dictionary[StringName, Array] = {
	&"close": [8, 8, 48, 48], &"follow": [140, 8, 48, 48], &"pause": [192, 8, 48, 48], &"rot_l": [244, 8, 48, 48], &"rot_r": [296, 8, 48, 48],
	&"s2": [8, 64, 64, 52], &"s1": [8, 120, 64, 52], &"s0": [8, 176, 64, 52], &"s-1": [8, 232, 64, 52], &"s-2": [8, 288, 64, 52],
	&"switch": [76, 64, 56, 52], &"elements": [76, 120, 56, 52], &"lift": [76, 176, 56, 52], &"extras": [76, 232, 56, 52], &"demolish_last": [76, 288, 56, 52],
	&"context": [148, 64, 204, 48],
	&"b-1": [148, 120, 64, 48], &"b0": [216, 120, 64, 48], &"b1": [284, 120, 68, 48],
	&"t-1": [148, 176, 64, 64], &"t0": [216, 176, 64, 64], &"t1": [284, 176, 68, 64],
	&"undo": [148, 280, 64, 64], &"build": [240, 248, 112, 96],
}

var tools: ToolHost
var park: Park
var track: TrackTool:
	set(value):
		track = value
		# A piece already selected when the builder is bound is not a new tap.
		_fx_seen = value.selected_segment if value != null else -1
## The piece last seen selected: a change to another piece that the panel did
## not make itself is a tap on a piece, and opens the effects card.
var _fx_seen: int = -1
var _own_select: bool = false
## The rough spots button (UX 4.20), over the context button's place.
var rough_button: UiButton
## True while the last test's rough spots were still being worked out.
var _rough_was_pending: bool = false
var form: int = UiScale.Form.COMPACT
var mirror: bool = false
var speed_running: bool = false

var controls: Dictionary[StringName, UiButton] = {}
var strip: UiButton
## Station mode only: the length in tiles, a plain readout where the Length
## button would be.
var length_readout: PanelContainer
var _length_label: Label
var _backing: Array[Control] = []
## Finish it for me: the three style chips and Another one, on a backing,
## at the bottom of the free view while a finish is looked for or shown.
var finish_back: Panel
var finish_chips: Array[UiButton] = []
var finish_another: UiButton
## What the style on the chips is, in a few words, under the chips.
var finish_words: Label
var _finish_shown: String = ""
## The width the words under the finish chips have (set by _place_finish).
var _finish_row_w: float = 0.0
## True when the chips have room for the small line of their price (_place_finish).
var _sub_room: bool = true
## Where the view ends above the chips: the room is kept for Another one too, so
## the view does not move when that row comes and goes.
var _finish_view_end: float = 0.0
const FINISH_NAMES: PackedStringArray = ["Simple", "Gentle", "Wild"]
const FINISH_ICONS: Array[StringName] = [&"fin_simple", &"fin_gentle", &"fin_wild"]
var _tray: Control
## How to open the tray again after a change of shape (see rebuild), and the
## frame it was opened again in: the park screen's own "close the tray" of that
## frame must not shut it.
var _tray_reopen: Callable = Callable()
var _tray_reopened_in: int = -1
## -1 until the first look, so a ride that was tested before this window
## opened does not show its card again.
var _last_test_state: int = -1
## True while the strip says it waits for the riders to get off.
var _waiting: bool = false
var _wait_kind: int = 0
var _safe: Rect2 = Rect2()
var _station_mode: bool = false
## True while Build and Undo stand wider for the words of Cut out.
var _cut_placed: bool = false
## The ride camera layer while the player rides the new coaster (see ride_it).
var _ride_view: UiRideView
var _ride_wait_id: int = 0
var _ride_wait_frames: int = 0
## The curve size hint is told once for the whole run.
static var _size_hint_shown: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## The frame the builder was last built again in (a change of shape).
var _rebuilt_in: int = -1


## Builds every control for a layout. Cheap, so a fold or a text size change
## just calls it again.
func rebuild(new_form: int, new_mirror: bool, safe: Rect2) -> void:
	form = new_form
	mirror = new_mirror
	_safe = safe
	# The ride camera stays open through a change of shape.
	var riding: UiRideView = _ride_view if _ride_view != null and is_instance_valid(_ride_view) else null
	if riding != null:
		remove_child(riding)
	# Cards open over the builder live through the change (UX 2.6): the result card
	# is kept and fits the new screen itself, the others are asked again as they were
	# (each says how in its "reopen" meta), so no choice on a card is lost.
	_rebuilt_in = Engine.get_process_frames()
	var tray_again: Callable = _tray_reopen if _tray != null and is_instance_valid(_tray) else Callable()
	var kept: Array[UiModal] = []
	var again: Array[Callable] = []
	for old: UiModal in open_cards():
		if old is UiTestCard:
			remove_child(old)
			kept.append(old)
		elif old.has_meta(&"reopen"):
			again.append(old.get_meta(&"reopen") as Callable)
		else:
			remove_child(old)
			kept.append(old)
	UiKit.clear(self)
	controls.clear()
	_backing.clear()
	_tray = null
	# Backings first, so the controls draw over them.
	for group: Array in [[&"s2", &"s-2"], [&"switch", &"demolish_last"], [&"context", &"t1"]]:
		var back: Panel = Panel.new()
		back.add_theme_stylebox_override(&"panel", UiKit.panel_box(Color(1, 1, 1, 0.5), 0.0, Color(0, 0, 0, 0), 18.0, false))
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.set_meta(&"group", group)
		_backing.append(back)
		add_child(back)
	var table: Dictionary[StringName, Array] = _table()
	for id: StringName in table:
		var button: UiButton = _make(id)
		button.fit_text = false
		button.set_meta(&"spec", table[id])
		controls[id] = button
		add_child(button)
	# The rough spots button takes the context button's place while that one has
	# nothing to say. It is not one of the layout controls, so the two never
	# count as overlapping.
	rough_button = _make("rough")
	rough_button.fit_text = false
	add_child(rough_button)
	length_readout = UiKit.card(UiPal.NIGHT, 4.0, Color(0, 0, 0, 0), 14.0, false)
	length_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	length_readout.visible = false
	_length_label = UiKit.label("", 14.0, UiPal.PAPER, true, false)
	_length_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_length_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_length_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	length_readout.add_child(_length_label)
	add_child(length_readout)
	_make_finish()
	strip = UiKit.button("", UiButton.Look.NORMAL, &"check", 200.0, 48.0)
	strip.fit_text = false
	strip.align_left = true
	strip.sub_left = true
	strip.font_sp = 14.0
	strip.pressed.connect(_strip_tapped)
	controls[&"strip"] = strip
	add_child(strip)
	place()
	refresh()
	if riding != null:
		add_child(riding)
		riding.relayout()
	for card: UiModal in kept:
		add_child(card)
		# Each kept card fits the new screen: the result card and a question build
		# their content again at the new scale, any other card is refitted.
		if card.has_method(&"relayout"):
			card.call(&"relayout")
	for reopen: Callable in again:
		if reopen.is_valid():
			reopen.call()
	# A tray that was open stays open: the choice in it is still on the player's mind.
	if tray_again.is_valid():
		tray_again.call()
		if _tray != null and is_instance_valid(_tray):
			_tray_reopened_in = _rebuilt_in


func _table() -> Dictionary[StringName, Array]:
	match form:
		UiScale.Form.TALL:
			return FOLD
		UiScale.Form.WIDE:
			return WIDE
	return PHONE


## Puts every control at its place for the safe area.
func place() -> void:
	if controls.is_empty():
		return
	var wide: bool = form == UiScale.Form.WIDE
	var dock: Vector2 = Vector2.ZERO
	if wide:
		var margin: float = UiScale.dp(16.0)
		var dw: float = UiScale.dp(DOCK_SIZE.x)
		var dh: float = UiScale.dp(DOCK_SIZE.y)
		dock = Vector2(_safe.position.x + margin if mirror else _safe.end.x - dw - margin, _safe.end.y - dh - margin)
	var ref: Vector4 = REF_FOLD if form == UiScale.Form.TALL else REF_PHONE
	for id: StringName in controls:
		if id == &"strip":
			continue
		var button: UiButton = controls[id]
		var spec: Array = button.get_meta(&"spec")
		var w: float = UiScale.dp(float(spec[2]))
		var h: float = UiScale.dp(float(spec[3]))
		var pos: Vector2
		if wide:
			var x: float = float(spec[0])
			if mirror:
				x = DOCK_SIZE.x - x - float(spec[2])
			pos = dock + Vector2(UiScale.dp(x), UiScale.dp(float(spec[1])))
		else:
			pos = _place_ref(spec, ref, w, h)
		button.position = pos.round()
		button.size = Vector2(w, h).round()
	var context_place: UiButton = controls[&"context"]
	if rough_button != null and is_instance_valid(rough_button):
		rough_button.position = context_place.position
		rough_button.size = context_place.size
	_place_strip()
	_place_backing()
	_place_finish()
	var mid: UiButton = controls[&"b0"]
	length_readout.position = mid.position
	length_readout.size = mid.size
	_fit_length_label()
	# The positions above are the plain ones: Cut out stretches them again.
	_cut_placed = false
	if track != null:
		_apply_cutting()
		_fit_context()


## "6 long" stays on one line in its cell, in a smaller type when the text size
## would not let it fit, so the card never grows over the button below it.
func _fit_length_label() -> void:
	var avail: float = length_readout.size.x - UiScale.dp(12.0)
	var size_px: int = UiScale.sp(14.0)
	var font: Font = UiFont.bold()
	while size_px > 9 and font.get_string_size(_length_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > avail:
		size_px -= 1
	_length_label.add_theme_font_size_override(&"font_size", size_px)


func _place_ref(spec: Array, ref: Vector4, w: float, h: float) -> Vector2:
	var left_side: bool = str(spec[4]) == "L"
	var x_ref: float = float(spec[0])
	var w_ref: float = float(spec[2])
	# Distance from its own edge, in dp.
	var from_edge: float = x_ref - ref.z if left_side else ref.x - x_ref - w_ref
	if mirror:
		left_side = not left_side
	var sx: float = _safe.position.x + UiScale.dp(from_edge) if left_side else _safe.end.x - UiScale.dp(from_edge) - w
	var y_ref: float = float(spec[1])
	var h_ref: float = float(spec[3])
	var sy: float
	match str(spec[5]):
		"B":
			sy = _safe.end.y - UiScale.dp(ref.y - ref.w - (y_ref + h_ref)) - h
		"M":
			sy = _safe.get_center().y + UiScale.dp(y_ref - ref.y * 0.5)
		_:
			sy = _safe.position.y + UiScale.dp(y_ref)
	return Vector2(sx, sy)


## The strip grows with the text, so its two lines are never cut: 48 dp (56 on
## a tall screen) at normal text, up to 86 dp when the text is twice as big.
## Text for one line of the strip: whole sentences, as many as fit, so a line
## ends at a full stop and not in "...". The first sentence stays even when it
## alone is too long.
## The context button's words, whole at large text: the type shrinks a little
## (never under 70%), and if that is still not enough the button shows the
## first words that fit. The strip and the tooltip say the rest.
func _fit_context() -> void:
	var context: UiButton = controls.get(&"context") as UiButton
	if context == null or track == null or not context.visible:
		return
	var text: String = context_text()
	context.label = text
	context.sub_label = ""
	context.font_sp = CONTEXT_SP
	if text.is_empty() or context.size.x <= 0.0:
		return
	var room: float = context.size.x - UiScale.dp(24.0)
	var font: Font = UiFont.bold()
	for percent: int in [100, 90, 80, 70]:
		context.font_sp = CONTEXT_SP * float(percent) / 100.0
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(context.font_sp)).x <= room:
			return
	var words: PackedStringArray = text.split(" ")
	while words.size() > 1:
		words.resize(words.size() - 1)
		var part: String = " ".join(words)
		if font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(context.font_sp)).x <= room:
			context.label = part
			return


## What the orange button beside the pieces says: the leaning curve when the
## ghost is a curve too sharp for the train and one takes it, else what the
## track tool offers. The leaning curve comes before the stall repairs and the
## lift, which would hide it. It never takes the place of a test, a repair after
## a failed test or the finish of a shuttle.
func context_text() -> String:
	if track == null:
		return ""
	var cure: Dictionary = lean_cure()
	if not cure.is_empty():
		return lean_words(cure)
	return track.context_label()


## The leaning curve that cures the ghost curve, or {}. Pure.
func lean_cure() -> Dictionary:
	if track == null or not ["", "close", "lift_climb", "stall_repair"].has(track.context_action()):
		return {}
	var hint: Dictionary = track.lean_hint()
	return hint if bool(hint.get("cures", false)) else {}


## "Use a leaning curve, $17 more", with no price when money is off or it is free.
func lean_words(cure: Dictionary) -> String:
	var more: int = int(cure.get("more", 0))
	if park != null and park.finance.enabled and more > 0:
		return "Use a leaning curve, %s more" % UiKit.money(more)
	return "Use a leaning curve"


## The shorter words of the big button for a narrow face: "Build 20" for
## "Build 20 pieces", "Entrance" for "Place entrance". It always has words.
static func _short_build_words(full: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if full.begins_with("Place "):
		out.append(full.trim_prefix("Place ").capitalize())
		if full == "Place entrance":
			out.append("Entry")
	elif full == "Build station":
		out.append("Station")
		out.append("Build")
	elif full == "Build and close":
		out.append("Close")
	elif full.begins_with("Build ") and full.ends_with(" pieces"):
		out.append(full.trim_suffix(" pieces"))
		out.append("Build")
	elif full.begins_with("Build ") and full.ends_with(" piece"):
		out.append(full.trim_suffix(" piece"))
		out.append("Build")
	return out


## What is rough stays on the strip (UX 4.10): where the second line was cut before
## the sentence about it, the shorter words of it take the place of the later
## sentences (the test words come first, then it, and it alone if even that does not
## fit). The sentence about how many guests it suits goes first.
func _keep_rough(fitted: String, r: Dictionary) -> String:
	if strip == null or strip.size.x <= 0.0 or track == null or fitted.is_empty() or not bool(track.finish_state().get("found", false)):
		return fitted
	var guess: Dictionary = track.finish_state().get("guess", {}) as Dictionary
	var forms: Array[String] = [ToolText.finish_rough_words(guess), ToolText.finish_rough_words(guess, true), ToolText.finish_rough_words(guess, true, true)]
	if forms[0].is_empty():
		return fitted
	for form: String in forms:
		if fitted.contains(form):
			return fitted
	var room: float = strip.size.x - UiScale.dp(70.0)
	var font: Font = UiFont.regular()
	var fsize: int = UiScale.sp(12.0)
	var first: String = fitted.split(". ")[0].strip_edges()
	if not first.ends_with("."):
		first += "."
	for form: String in forms:
		for trial: String in ["%s %s" % [first, form], form]:
			if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= room:
				return trial
	return fitted


func _strip_fit(text: String, bold: bool, short: String = "", keep: int = 1, least: String = "") -> String:
	if strip == null or strip.size.x <= 0.0 or text.is_empty():
		return text
	var font: Font = UiFont.bold() if bold else UiFont.regular()
	var fsize: int = UiScale.sp(14.0 if bold else 12.0)
	var room: float = strip.size.x - UiScale.dp(70.0)
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= room:
		return text
	var parts: PackedStringArray = text.split(". ")
	var out: String = ""
	for i: int in parts.size():
		var piece: String = parts[i] + (". " if i < parts.size() - 1 else "")
		var trial: String = (out + piece).strip_edges()
		if i >= keep and font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > room:
			break
		out += piece
	out = out.strip_edges()
	if font.get_string_size(out, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > room and not short.is_empty():
		# The first sentence alone is too long: the same words, shorter.
		return _strip_fit(short, bold, least, keep if not least.is_empty() else 1)
	if font.get_string_size(out, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > room:
		# One long sentence: stop at the last clause that fits, and end it whole.
		var cut: String = out
		while true:
			var at: int = maxi(cut.rfind(": "), cut.rfind(", "))
			if at <= 0:
				break
			cut = cut.substr(0, at)
			if font.get_string_size(cut + ".", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= room:
				return cut + "."
	return out


## One sentence that is too long for the strip even whole is shown a little
## smaller, never below the size of 100% text, and on two lines when that is
## still too long.
func _fit_strip_title() -> void:
	var lines_before: int = strip.title_lines
	strip.font_sp = 14.0
	strip.title_lines = 1
	if strip.size.x > 0.0 and not strip.label.is_empty():
		var room: float = strip.size.x - UiScale.dp(70.0)
		var wide: float = UiFont.bold().get_string_size(strip.label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(14.0)).x
		if wide > room and room > 0.0:
			# 14 sp at 100% text is 14 / text_scale in the scale the player chose.
			var smallest: float = minf(14.0, 14.0 / maxf(UiScale.text_scale, 0.1))
			strip.font_sp = maxf(smallest, 14.0 * room / wide)
			var now_wide: float = UiFont.bold().get_string_size(strip.label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(strip.font_sp)).x
			# Two lines only when the words really do not fit the strip's own text
			# room: the icon, the lead and the paddings are what UiButton leaves out.
			var text_room: float = strip.size.x - UiScale.dp(6.0 + 4.0 + 8.0 + strip.lead_dp) - (UiScale.dp(46.0) if strip.icon != &"" else 0.0)
			if now_wide > text_room:
				strip.title_lines = 2
	if strip.title_lines != lines_before and controls.has(&"pause"):
		_place_strip()


func strip_height() -> float:
	var lines: float = UiFont.bold().get_height(UiScale.sp(14.0)) + UiFont.regular().get_height(UiScale.sp(12.0)) + UiScale.dp(22.0)
	var cap: float = 86.0
	if strip != null and strip.title_lines > 1:
		# A second line of the title: room for it.
		lines += UiFont.bold().get_height(UiScale.sp(strip.font_sp))
		cap = 120.0
	return clampf(lines, UiScale.dp(56.0 if form == UiScale.Form.TALL else 48.0), UiScale.dp(cap))


func _place_strip() -> void:
	var h: float = strip_height()
	var w: float
	var x: float
	var y: float
	match form:
		UiScale.Form.TALL:
			w = UiScale.dp(480.0)
			x = _safe.position.x + (_safe.size.x - w) * 0.5
			y = _safe.position.y + UiScale.dp(12.0)
		UiScale.Form.WIDE:
			w = UiScale.dp(600.0)
			x = _safe.position.x + (_safe.size.x - w) * 0.5
			y = _safe.position.y + UiScale.dp(8.0)
		_:
			# Between the left controls and Pause at the right (UX 4.5: x 176 to 564).
			var inset: float = UiScale.dp(176.0 - REF_PHONE.z)
			var pause: UiButton = controls[&"pause"]
			var x0: float = _safe.position.x + inset
			var x1: float = pause.position.x - UiScale.dp(4.0)
			if mirror:
				x0 = pause.position.x + pause.size.x + UiScale.dp(4.0)
				x1 = _safe.end.x - inset
			x = x0
			w = maxf(UiScale.dp(120.0), x1 - x0)
			y = _safe.position.y
	strip.position = Vector2(x, y).round()
	strip.size = Vector2(w, h).round()


func _place_backing() -> void:
	for back: Control in _backing:
		var group: Array = back.get_meta(&"group")
		var keys: Array = group.duplicate()
		if group[0] == &"context":
			keys = [&"context", &"b-1", &"b1", &"t-1", &"t1", &"undo", &"build"]
		elif group[0] == &"s2":
			keys = [&"s2", &"s1", &"s0", &"s-1", &"s-2"]
		elif group[0] == &"switch":
			keys = [&"switch", &"elements", &"lift", &"extras", &"demolish_last"]
		var rect: Rect2 = Rect2()
		var first: bool = true
		for key: StringName in keys:
			var button: UiButton = controls[key]
			if not button.visible:
				continue
			var r: Rect2 = Rect2(button.position, button.size).grow(UiScale.dp(4.0))
			rect = r if first else rect.merge(r)
			first = false
		# No backing in station mode (most of it would be empty) or with one button.
		back.visible = not first and not _station_mode
		back.position = rect.position
		back.size = rect.size


## The part of the screen no control covers, in viewport coordinates.
func free_view() -> Rect2:
	var shown: bool = finish_back != null and is_instance_valid(finish_back) and finish_back.visible
	# With the finish chips up they stand at the bottom between the two button
	# columns, and the view gets everything above them (on a tall screen too).
	var rect: Rect2 = _free_base(not shown)
	if shown:
		rect.size.y = maxf(0.0, _finish_view_end - rect.position.y)
	return rect


func _free_base(limit_tall: bool = true) -> Rect2:
	if controls.is_empty():
		return _safe
	var left: float = _safe.position.x
	var right: float = _safe.end.x
	var middle: float = _safe.get_center().x
	for key: StringName in [&"s2", &"switch", &"context", &"build", &"b1", &"t1"]:
		var button: UiButton = controls.get(key)
		if button == null:
			continue
		if button.position.x + button.size.x * 0.5 < middle:
			left = maxf(left, button.position.x + button.size.x)
		else:
			right = minf(right, button.position.x)
	var top: float = maxf(_safe.position.y, strip.position.y + strip.size.y)
	var bottom: float = _safe.end.y
	if form == UiScale.Form.TALL and limit_tall:
		bottom = minf(bottom, controls[&"s2"].position.y)
	return Rect2(left, top, maxf(0.0, right - left), maxf(0.0, bottom - top))


## The chips of Finish it for me: a picture and a word each, Simple first.
func _make_finish() -> void:
	finish_chips.clear()
	# New chips and card are hidden: the next refresh must show them again. A key
	# kept from the old ones would return early and leave them hidden (a fold, an
	# unfold or a turn in the middle of the choice).
	_finish_shown = ""
	finish_back = Panel.new()
	finish_back.add_theme_stylebox_override(&"panel", UiKit.panel_box(Color(1, 1, 1, 0.82), 0.0, Color(0, 0, 0, 0), 18.0, false))
	finish_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finish_back.visible = false
	add_child(finish_back)
	for style: int in 3:
		var chip: UiButton = UiButton.new(FINISH_NAMES[style], FINISH_ICONS[style], 72.0, 64.0)
		chip.name = StringName("Finish" + FINISH_NAMES[style])
		chip.font_sp = 13.0
		chip.fit_text = false
		chip.tick = true
		chip.visible = false
		chip.pressed.connect(func() -> void:
			if track != null:
				track.choose_finish(style)
			request_refresh())
		finish_chips.append(chip)
		add_child(chip)
	finish_words = UiKit.label("", 12.0, UiPal.INK, false, true)
	finish_words.name = &"FinishWords"
	finish_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	finish_words.visible = false
	add_child(finish_words)
	finish_another = UiButton.new("Another one", &"switch", 120.0, 48.0)
	finish_another.name = &"FinishAnother"
	finish_another.font_sp = 13.0
	finish_another.fit_text = false
	finish_another.inline = true
	finish_another.visible = false
	finish_another.pressed.connect(func() -> void:
		if track != null:
			track.another_finish()
		request_refresh())
	add_child(finish_another)


## Puts the finish chips at the bottom of the free view, in the middle. The
## chips grow with the text so no word is cut, and the row is never wider than
## the room: past that the chips share it.
func _place_finish() -> void:
	if finish_back == null or finish_chips.is_empty():
		return
	var base: Rect2 = _free_base(false)
	var gap: float = UiScale.dp(6.0)
	var pad: float = UiScale.dp(6.0)
	var font: Font = UiFont.bold()
	var fsize: int = UiScale.sp(13.0)
	var sub_h: float = UiFont.regular().get_height(UiScale.sp(12.0))
	var chip_h: float = maxf(UiScale.dp(64.0), UiScale.dp(40.0) + font.get_height(fsize))
	# Only the styles the game has get a chip, and the room is shared among
	# those.
	var styles: Array[int] = ToolText.finish_styles()
	var count: int = maxi(1, styles.size())
	var widths: Array[float] = _finish_chip_widths()
	var total: float = 0.0
	for w: float in widths:
		total += w
	var another_on: bool = finish_another.visible
	var another_h: float = maxf(UiScale.dp(48.0), font.get_height(fsize) + UiScale.dp(22.0))
	var row_w: float = total + gap * float(count - 1)
	# The card is as high as what it shows: the words under the chips take the room
	# of their own lines. The card stands on its bottom edge, so longer words (the
	# barred lines) grow it upward, and Another one stays where it is.
	var words_font: Font = UiFont.regular()
	var words_size: int = UiScale.sp(12.0)
	var words_h: float = 0.0
	_finish_row_w = row_w
	if track != null:
		var now_text: String = _finish_text(track.finish_state())
		words_h = words_font.get_multiline_string_size(now_text, HORIZONTAL_ALIGNMENT_LEFT, row_w, words_size).y
	words_h += UiScale.dp(4.0)
	# A chip has a small line for its price under its word. The room stays whether
	# the price is known or not, so the chips do not change size. Where the card
	# would then reach the strip (the largest text on a small screen) there is no line.
	_sub_room = base.end.y - (chip_h + sub_h + pad * 2.0 + words_h + another_h + gap) - UiScale.dp(4.0) >= base.position.y
	if _sub_room:
		chip_h += sub_h
	else:
		for chip: UiButton in finish_chips:
			chip.sub_label = ""
	var card_w: float = row_w + pad * 2.0
	var card_h: float = chip_h + pad * 2.0 + words_h + ((another_h + gap) if another_on else 0.0)
	var x: float = base.position.x + (base.size.x - card_w) * 0.5
	var y: float = base.end.y - card_h - UiScale.dp(4.0)
	_finish_view_end = base.end.y - (chip_h + pad * 2.0 + words_h + another_h + gap) - UiScale.dp(4.0)
	finish_back.position = Vector2(x, y).round()
	finish_back.size = Vector2(card_w, card_h).round()
	var cx: float = x + pad
	for k: int in styles.size():
		var chip: UiButton = finish_chips[styles[k]]
		chip.position = Vector2(cx, y + pad).round()
		chip.size = Vector2(widths[k], chip_h).round()
		cx += widths[k] + gap
	finish_words.position = Vector2(x + pad, y + pad + chip_h + UiScale.dp(2.0)).round()
	finish_words.size = Vector2(row_w, words_h).round()
	finish_another.position = Vector2(x + pad, y + card_h - pad - another_h).round()
	finish_another.size = Vector2(row_w, another_h).round()


## The width of each finish chip (one for each style the game has), shared out
## when the room is short. It does not depend on any words, so the width of the
## row is known before the words are made (_finish_row_width).
func _finish_chip_widths() -> Array[float]:
	var base: Rect2 = _free_base(false)
	var gap: float = UiScale.dp(6.0)
	var pad: float = UiScale.dp(6.0)
	var font: Font = UiFont.bold()
	var fsize: int = UiScale.sp(13.0)
	var styles: Array[int] = ToolText.finish_styles()
	var count: int = maxi(1, styles.size())
	var widths: Array[float] = []
	var total: float = 0.0
	for style: int in styles:
		var w: float = maxf(UiScale.dp(72.0), font.get_string_size(FINISH_NAMES[style], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + UiScale.dp(22.0))
		widths.append(w)
		total += w
	var room: float = maxf(UiScale.dp(200.0), base.size.x - pad * 2.0 - gap * float(count - 1))
	if total > room:
		for i: int in widths.size():
			widths[i] = widths[i] * room / total
	return widths


## The width the words under the chips have: the row of chips.
func _finish_row_width() -> float:
	var widths: Array[float] = _finish_chip_widths()
	var total: float = 0.0
	for w: float in widths:
		total += w
	return total + UiScale.dp(6.0) * float(maxi(1, widths.size()) - 1)


## Shows the chips while a finish is looked for or shown, with the style asked
## for marked on. Moves the free view when the card comes or goes.
func _refresh_finish() -> void:
	if finish_back == null or finish_chips.is_empty():
		return
	var state: Dictionary = track.finish_state() if track != null else {}
	# With only Simple there is nothing to choose: no card, Finish it for me
	# goes straight to the Simple way, and the view keeps the room.
	var styles: Array[int] = []
	for v: Variant in state.get("styles", [] as Array[int]):
		styles.append(int(v))
	var open: bool = bool(state.get("open", false)) and bool(state.get("choice", false)) and not _station_mode and not track.cutting()
	var style: int = int(state.get("style", 0))
	var another: bool = open and bool(state.get("another", false))
	var no_more: bool = bool(state.get("no_more", false))
	var looking: bool = bool(state.get("searching", false))
	# The chip marked is the one the player tapped, also when that style found no
	# room and the finish on screen is the Simple one: the words under the chips
	# say so, and the next Build lays what shows.
	var marked: int = style
	var plain: bool = int(state.get("shown_style", style)) != style
	# A style that can not be done here is greyed with a sign before the tap, and
	# its words stand under the chips. The chip still taps: it searches again.
	var barred: Dictionary = state.get("barred", {}) as Dictionary
	var facts: Dictionary = state.get("facts", {}) as Dictionary
	# The width of the row first: the words choose their length by it.
	_finish_row_w = _finish_row_width()
	var text_now: String = _finish_text(state)
	if open:
		for i: int in 3:
			finish_chips[i].active = i == marked
			finish_chips[i].barred = barred.has(i)
			finish_chips[i].badge = &"no" if barred.has(i) else &""
			finish_chips[i].sub_label = _chip_price(facts.get(i, {}) as Dictionary) if _sub_room and not barred.has(i) else ""
		finish_words.text = text_now
		# Off while a finish is looked for (a tap would only start it again) and
		# when there is no other one.
		finish_another.disabled = no_more or looking
		finish_another.reason = "No other one found." if no_more else ("Wait: it is looking for one now." if looking else "")
	var key: String = "%s|%d|%s|%s|%s|%s|%s|%s" % [str(open), marked, str(another), str(styles), str(no_more), str(looking), str(plain), text_now + "|" + _chips_price_key(facts, barred)]
	if key == _finish_shown:
		return
	_finish_shown = key
	finish_back.visible = open
	finish_words.visible = open
	for i: int in 3:
		finish_chips[i].visible = open and styles.has(i)
	finish_another.visible = another
	_place_finish()
	if tools != null:
		tools.set_free_view(free_view())


## The words under the chips, for a state of the finish (TrackTool.finish_state).
## The chosen style's description, and under it a line for each other style that
## can not be done here. When the chosen style is barred its description goes: only
## the reason stays, and what the player gets when that is the simple finish, if it
## fits on one line. The card is measured (_place_finish) with the same text.
func _finish_text(state: Dictionary) -> String:
	var style: int = int(state.get("style", 0))
	var plain: bool = int(state.get("shown_style", style)) != style
	var barred: Dictionary = state.get("barred", {}) as Dictionary
	var facts: Dictionary = state.get("facts", {}) as Dictionary
	var words: String = str(state.get("words", ""))
	# What the finish on show is worth, in place of the sentence about the style:
	# that stays only for the first look, before the finish is known.
	if facts.has(style) and not bool(state.get("searching", false)) and not plain and not barred.has(style):
		var line: String = _facts_line(facts[style] as Dictionary, facts.get(TrackFinisher.Style.SIMPLE, {}) as Dictionary if style != TrackFinisher.Style.SIMPLE else {})
		if not line.is_empty():
			words = line
	var skip: int = -1
	if barred.has(style) and style != TrackFinisher.Style.SIMPLE:
		skip = style
		words = "%s: %s" % [FINISH_NAMES[style], str(barred[style])]
		if plain:
			var longer: String = words + " You get the simple one."
			var width: float = UiFont.regular().get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(12.0)).x
			if _finish_row_w <= 0.0 or width <= _finish_row_w:
				words = longer
	elif plain:
		words = ToolText.finish_plain_words(style, false, false, str(state.get("plain_why", "")))
	var rest: String = _barred_lines(barred, skip)
	return words if rest.is_empty() else "%s\n%s" % [words, rest]


## What the finish on show says that stands nowhere else (the strip has the pieces
## and the price, the chip has the price): how exciting it will be, set against
## Simple's when that is known and not the same: "Excitement 2.3. Simple has 1.9."
## "" when no guess was made. Both numbers are cut the same way.
func _facts_line(fact: Dictionary, simple: Dictionary = {}) -> String:
	var heat: int = int(fact.get("excitement", -1))
	if heat < 0:
		return ""
	var line: String = "%s." % UiDesignWords.excitement_of(heat)
	var other: int = int(simple.get("excitement", -1))
	if other >= 0 and other / 10 != heat / 10:
		var full: String = "%s Simple has %s." % [line, UiDesignWords.excitement_number(other)]
		# One line: where the whole does not fit the row, Simple's number goes.
		if _finish_row_w <= 0.0 or _line_width(full) <= _finish_row_w:
			return full
	return line


func _line_width(text: String) -> float:
	return UiFont.regular().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(12.0)).x


## The small line of a chip whose finish is known: its price, "Free" when it costs
## nothing, "$X back" when it pays, and the pieces where there is no money.
func _chip_price(fact: Dictionary) -> String:
	if fact.is_empty():
		return ""
	if not bool(fact.get("money", true)):
		return ToolText.count(int(fact.get("pieces", 0)), "piece", "pieces")
	var price: int = int(fact.get("price", 0))
	if price > 0:
		return ToolText.money(price)
	if price < 0:
		return "%s back" % ToolText.money(-price)
	return "Free"


func _chips_price_key(facts: Dictionary, barred: Dictionary) -> String:
	var out: PackedStringArray = PackedStringArray()
	for i: int in 3:
		out.append(_chip_price(facts.get(i, {}) as Dictionary) if _sub_room and not barred.has(i) else "")
	return ",".join(out)


## One line a style that can not be done here: "Gentle: No gentle finish here."
## The style given in skip is left out (its words are already shown).
func _barred_lines(barred: Dictionary, skip: int) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for style: int in [TrackFinisher.Style.GENTLE, TrackFinisher.Style.WILD]:
		if barred.has(style) and style != skip:
			lines.append("%s: %s" % [FINISH_NAMES[style], str(barred[style])])
	return "\n".join(lines)


func _make(id: StringName) -> UiButton:
	var button: UiButton = UiButton.new()
	button.font_sp = 12.0
	match str(id):
		"close":
			_face(button, "Close", &"close", "Esc")
			button.pressed.connect(func() -> void: action.emit(&"close"))
		"pause":
			_face(button, "Pause", &"pause", "P")
			button.pressed.connect(func() -> void: action.emit(&"pause_toggle"))
		"rot_l":
			_face(button, "Look left", &"rot_l", ",")
			button.pressed.connect(func() -> void: action.emit(&"rot_l"))
		"rot_r":
			_face(button, "Look right", &"rot_r", ".")
			button.pressed.connect(func() -> void: action.emit(&"rot_r"))
		"follow":
			_face(button, "Follow", &"follow", "Home")
			button.pressed.connect(func() -> void:
				if tools != null:
					tools.recenter()
				request_refresh())
		"switch":
			_face(button, "Switch end", &"switch", "Tab")
			button.pressed.connect(func() -> void:
				if track != null:
					track.switch_end()
				request_refresh())
		"elements":
			_face(button, "Elements", &"elements", "V")
			button.pressed.connect(toggle_elements)
		"lift":
			_face(button, "Lift", &"lift", "L")
			button.pressed.connect(func() -> void: _select("modifier", "lift"))
		"extras":
			_face(button, "Extras", &"extras", "X")
			button.pressed.connect(toggle_extras)
		"demolish_last":
			_face(button, "Demolish", &"trash", "Bksp")
			button.tone = &"danger"
			button.tooltip_text = "Demolish the last piece"
			button.hold_repeat = true
			button.pressed.connect(_demolish_last.bind(button))
		"context":
			_face(button, "", &"", "T")
			button.look = UiButton.Look.PRIMARY
			button.font_sp = 14.0
			button.pressed.connect(func() -> void:
				if track != null:
					if not lean_cure().is_empty():
						track.use_lean_curve()
					elif track.cancel_waits():
						# The finger that started the finish: the small refused sound.
						button._sound("refuse")
					else:
						track.run_context()
				request_refresh())
		"rough":
			_face(button, "Rough spots", &"warn", "")
			button.font_sp = 14.0
			button.visible = false
			button.pressed.connect(next_rough.bind(1))
			button.long_pressed.connect(next_rough.bind(-1))
		"undo":
			_face(button, "Undo", &"undo", "Ctrl+Z")
			button.pressed.connect(func() -> void:
				if track != null and track.cutting():
					# Cancel: nothing is changed, the builder stays open.
					if tools != null:
						tools.cancel()
					else:
						track.cancel()
					request_refresh()
				elif tools != null:
					tools.undo())
		"build":
			_face(button, "Build", &"build", "Space")
			button.look = UiButton.Look.PRIMARY
			button.hold_repeat = true
			button.font_sp = 16.0
			button.pressed.connect(_build.bind(button))
		_:
			_set_shape(button, str(id))
	return button


func _face(button: UiButton, text: String, icon_name: StringName, key: String) -> void:
	button.label = text
	button.icon = icon_name
	button.key_hint = key


## One quiet line, once for each type that starts on long slopes, and not again
## after it was said (the settings keep the mark). True when it was said now.
func _long_slope_tip() -> bool:
	if track == null or track.placing_station or not track.has_family("long_slope") or str(track.selection.get("size", "")) != "large":
		return false
	var id: String = "long_slopes_%s" % track.def_id
	if UiSettings.tip_seen(id):
		return false
	UiSettings.mark_tip(id)
	hint.emit("Slope changes are long on this %s. Hold Steep for short ones." % track.noun())
	return true


## Slope, bank and turn buttons: s2 s1 s0 s-1 s-2, b-1 b0 b1, t-1 t0 t1.
func _set_shape(button: UiButton, sid: String) -> void:
	var kind: String = sid.substr(0, 1)
	var value: int = int(sid.substr(1))
	match kind:
		"s":
			button.pressed.connect(func() -> void: _select("slope", value))
			if absi(value) == 2:
				button.long_pressed.connect(show_slope_list.bind(signi(value)))
		"b":
			button.pressed.connect(func() -> void: _select("bank", value))
		"t":
			button.pressed.connect(func() -> void: _select("turn", value))
			if value != 0:
				button.long_pressed.connect(show_sizes.bind(value))
	_label_shape(button, kind, value, false)


func _label_shape(button: UiButton, kind: String, value: int, station: bool) -> void:
	var keys: Dictionary = {"s2": "R", "s1": "R", "s-1": "F", "s-2": "F", "t-1": "Q", "t0": "W", "t1": "E", "b-1": "A", "b0": "S", "b1": "D"}
	button.key_hint = str(keys.get("%s%d" % [kind, value], ""))
	var names: Dictionary = {}
	match kind:
		"s":
			names = {2: ["Steep up", &"up2"], 1: ["Up", &"up"], 0: ["Flat", &"flat"], -1: ["Down", &"down"], -2: ["Steep down", &"down2"]}
			if station:
				names = {2: ["", &""], 1: ["Raise", &"up"], 0: ["", &""], -1: ["Lower", &"down"], -2: ["", &""]}
		"b":
			names = {-1: ["Lean left", &"lean_l"], 0: ["Level", &"level"], 1: ["Lean right", &"lean_r"]}
			if station:
				names = {-1: ["Shorter", &"minus"], 0: ["", &""], 1: ["Longer", &"plus"]}
		"t":
			names = {-1: ["Left", &"curve_l"], 0: ["Straight", &"straight"], 1: ["Right", &"curve_r"]}
			if station:
				names = {-1: ["Turn left", &"curve_l"], 0: ["Flip", &"switch"], 1: ["Turn right", &"curve_r"]}
	var pair: Array = names[value]
	button.label = str(pair[0])
	button.icon = StringName(pair[1])


# What the buttons do.

func _select(key: String, value: Variant) -> void:
	var was: int = int(track.selection.get("turn", 0)) if track != null else 0
	if track != null:
		track.select(key, value)
	# The first time a curve is picked, say how to change its size.
	if key == "turn" and int(value) != 0 and int(value) != was and not _size_hint_shown:
		_size_hint_shown = true
		hint.emit("Tap the curve again to change its size. Long press for the list.")
	elif key == "slope" and int(value) != 0 and track != null and _long_slope_tip():
		pass
	elif key == "slope" and absi(int(value)) == 2 and track != null and track.has_family("vertical_slope") and not _vertical_hint_shown:
		_vertical_hint_shown = true
		hint.emit("Tap Steep again for vertical. Long press for the list.")
	request_refresh()


func _build(button: UiButton) -> void:
	if track == null:
		return
	if track.cutting():
		# One press is one cut, whatever the hold.
		button.release_hold()
		if tools != null:
			tools.confirm()
		else:
			track.confirm()
		request_refresh()
		return
	if button.repeat_count > 0 and not track.can_repeat():
		button.release_hold()
		# A held Build that stops before a rough piece says why at once, in the
		# hint line as well as on the strip.
		if track.rough_piece():
			var lean_hint: Dictionary = track.lean_hint()
			hint.emit(str(lean_hint["text"]) if not lean_hint.is_empty() else track.rough_text())
		return
	if button.repeat_count > 0:
		track.note_held()
	var trains_before: int = _train_count()
	if not track.build():
		button.release_hold()
	elif bool(track.readout().get("closed", false)):
		button.release_hold()
	_say_trains_paid_back(trains_before - _train_count())
	request_refresh()


func _train_count() -> int:
	var ride: Ride = park.rides.ride(track.ride_id) if park != null and track != null and track.ride_id != 0 else null
	return ride.track.train_count if ride != null and ride.track != null else 0


## A closing piece cuts the trains to what fits and pays the rest back.
func _say_trains_paid_back(cut: int) -> void:
	if cut > 0:
		hint.emit("%d train%s did not fit and %s paid back." % [cut, "" if cut == 1 else "s", "was" if cut == 1 else "were"])


func _demolish_last(button: UiButton) -> void:
	if track == null:
		return
	# Riders aboard: no question first, the tool only says it waits.
	if not track.waiting_words().is_empty():
		button.release_hold()
		track.demolish_last()
		return
	var warning: String = track.demolish_warning()
	if not warning.is_empty():
		button.release_hold()
		add_child(_demolish_card(warning))
		return
	track.demolish_last()
	request_refresh()


## The question before a demolish that costs something. It asks about the tool
## open now. If the tool has changed when it is answered, it does nothing.
func _demolish_card(warning: String) -> UiConfirm:
	var card: UiConfirm = UiConfirm.new("Demolish the last piece?", warning, "Demolish", "Cancel", true)
	card.set_meta(&"reopen", func() -> void:
		if track != null:
			add_child(_demolish_card(warning)))
	var asked: TrackTool = track
	card.accepted.connect(func() -> void:
		if track == null or track != asked:
			return
		track.demolish_confirmed = true
		track.demolish_last()
		request_refresh())
	return card


# Reading the tool.

## State of one option: ["ok" | "hidden" | "research" | "not_in_park" | "too_tall", text].
## An option the type never offers is hidden, so its place stays empty (UX 4.21).
func option_state(group: String, key: Variant) -> Array:
	if track == null:
		return ["ok", ""]
	var entry: Variant = track.options().get(group)
	if entry == null:
		return ["ok", ""]
	if entry is Array or entry is PackedStringArray:
		var list: Array = Array(entry)
		return ["ok", ""] if list.has(key) or list.has(str(key)) else ["hidden", ""]
	if entry is Dictionary:
		var d: Dictionary = entry
		if d.is_empty():
			# A type with no extras at all (karts, a monorail) offers none.
			return ["hidden", ""] if group == "modifiers" else ["ok", ""]
		var v: Variant = d.get(key, d.get(str(key)))
		if v == null:
			return ["hidden", ""]
		if v is bool:
			return ["ok" if v else "hidden", ""]
		if v is Dictionary:
			return [str((v as Dictionary).get("state", "ok")), str((v as Dictionary).get("text", ""))]
		return [str(v), ""]
	return ["ok", ""]


func _reason_for(state: String, text: String) -> String:
	if not text.is_empty():
		return text
	match state:
		"research":
			return "Needs research."
		"not_in_park":
			return "Not available in this park."
		"too_tall":
			return "Too tall here."
	return ""


func _apply_state(button: UiButton, state: Array) -> void:
	var s: String = str(state[0])
	button.disabled = false
	button.reason = ""
	button.badge = &""
	if s == "hidden":
		button.visible = false
		return
	button.visible = true
	if s == "ok":
		return
	button.disabled = true
	button.reason = _reason_for(s, str(state[1]))
	button.badge = &"lock" if s == "research" else &"no"


## Brings every control up to date with the tool. Called when the tool says it
## changed, and a few times a second.
## Whether a press on Undo would work, and if not what to do (UiUndoState).
var _undo_state: UiUndoState = UiUndoState.new()


## How many refreshes ran and what they cost together, for tests/ui/bench_track_tap.gd.
static var stat_refreshes: int = 0
static var stat_us: int = 0


## True in the running game (UiAppShell sets it): a refresh that a tap or a signal
## asks for with request_refresh() is made once, at the end of the frame, however
## many asked in it. False in tests, where request_refresh() is refresh().
static var coalesce: bool = false
var _dirty: bool = false


## Asks for a refresh: at once when not coalescing, else once at the end of this
## frame, so a tap that makes the track change five times draws the panel once.
## Nothing stays old longer than that frame. refresh() itself is always at once,
## for a caller that needs the answer in the same call.
func request_refresh() -> void:
	if not coalesce:
		refresh()
		return
	if _dirty:
		return
	_dirty = true
	_flush_refresh.call_deferred()


func _flush_refresh() -> void:
	if _dirty:
		refresh()


func refresh() -> void:
	_dirty = false
	var began: int = Time.get_ticks_usec()
	_refresh_now()
	stat_refreshes += 1
	stat_us += Time.get_ticks_usec() - began


func _refresh_now() -> void:
	# Riding the new coaster: the controls stay hidden under the ride camera.
	if controls.is_empty() or track == null or (_ride_view != null and is_instance_valid(_ride_view)):
		return
	var sel: Dictionary = track.selection
	var station: bool = track.placing_station
	var r: Dictionary = track.readout()
	var closed: bool = bool(r.get("closed", false))
	_station_mode = station
	for kind: String in ["s", "b", "t"]:
		var values: Array = [2, 1, 0, -1, -2] if kind == "s" else [-1, 0, 1]
		for value: int in values:
			var button: UiButton = controls.get(StringName("%s%d" % [kind, value]))
			if button == null:
				continue
			_label_shape(button, kind, value, station)
			button.active = false
			if station:
				button.disabled = false
				button.reason = ""
				button.badge = &""
				button.visible = not (kind == "s" and (value == 2 or value == 0 or value == -2))
				continue
			var group: String = {"s": "slopes", "b": "banks", "t": "turns"}[kind]
			_apply_state(button, option_state(group, value))
			if kind == "s" and not button.visible:
				# A climb this type cannot make stays on show, off, with the words.
				var why: String = track.climb_reason(value)
				if not why.is_empty():
					button.visible = true
					button.disabled = true
					button.reason = why
					button.badge = &"no"
			if kind == "s":
				var slope: int = int(sel.get("slope", 0))
				button.active = slope == value or (absi(value) == 2 and slope == value + signi(value))
				if absi(value) == 2 and slope == value + signi(value):
					button.label = "Vertical up" if value > 0 else "Vertical down"
			elif kind == "b":
				var bank: int = int(sel.get("bank", 0))
				button.active = bank == value or (absi(value) == 1 and bank == value * 2)
				if absi(value) == 1 and bank == value * 2:
					button.label = "Lean 2"
			else:
				button.active = int(sel.get("turn", 0)) == value
				_show_curve_size(button, value, sel)
	var lift: UiButton = controls[&"lift"]
	_apply_state(lift, option_state("modifiers", "lift"))
	lift.visible = lift.visible and not station
	lift.active = str(sel.get("modifier", "")) == "lift"
	var extras: UiButton = controls[&"extras"]
	_apply_state(extras, _extras_state())
	extras.visible = extras.visible and not station
	var mod: String = str(sel.get("modifier", ""))
	extras.active = not mod.is_empty() and mod != "lift"
	extras.label = _modifier_name(mod) if extras.active else "Extras"
	var elements: UiButton = controls[&"elements"]
	elements.visible = not station and _elements_visible()
	elements.active = not str(sel.get("element", "")).is_empty()
	controls[&"switch"].visible = not station and (track == null or track.can_switch_end())
	var demolish: UiButton = controls[&"demolish_last"]
	demolish.visible = not station
	# Riders aboard: every button that would be refused is off and says why.
	track.touch_words = UiScale.is_touch()
	var waiting: String = track.waiting_words()
	_waiting = not waiting.is_empty()
	_wait_kind = track.waiting_kind()
	demolish.disabled = int(r.get("pieces", 0)) <= 1 or _waiting
	demolish.reason = waiting if _waiting else "Nothing to demolish."
	var undo: UiButton = controls[&"undo"]
	if tools != null and park != null:
		var undo_now: Dictionary = _undo_state.state(tools, park)
		undo.disabled = not bool(undo_now["ok"])
		undo.reason = str(undo_now["reason"])
	undo.label = "Undo"
	undo.icon = &"undo"
	var build: UiButton = controls[&"build"]
	build.label = track.build_label()
	build.short_labels = _short_build_words(build.label)
	build.sub_label = ""
	build.icon = &"build"
	var ok: bool = bool(r.get("ok", true))
	# Once the circuit is closed, Build places the entrance and then the exit.
	# The gates come after the circuit is closed: with a gap open Build builds.
	var gates_pending: bool = track.gates != null and track.gates.pending() and closed
	build.disabled = (not gates_pending and (not ok or (closed and not station))) or _waiting
	build.reason = waiting if _waiting else (str(r.get("line1", "")) if not closed else "The circuit is closed.")
	build.badge = &"no"
	var context: UiButton = controls[&"context"]
	var label: String = context_text()
	context.visible = not label.is_empty()
	context.label = label
	# Only Build is orange while a finish is shown: Cancel is a quiet button.
	context.look = UiButton.Look.NORMAL if track.context_action() == "cancel_route" or track.context_quiet() else UiButton.Look.PRIMARY
	# Test stays on when a train stopped after a fault: a test run brings it home.
	var edits_context: bool = not ["stop_test", "cancel_route", "hire"].has(track.context_action()) and not (track.context_action() == "test" and _wait_kind == TrackTool.Wait.STOPPED)
	context.disabled = _waiting and edits_context
	context.reason = waiting if context.disabled else ""
	_refresh_rough(context.visible)
	# A tap on a built piece (not one the panel selected itself) opens its effects.
	if track.selected_segment != _fx_seen:
		_fx_seen = track.selected_segment
		if _fx_seen >= 0 and not _own_select:
			open_effects(_fx_seen)
	var pause: UiButton = controls[&"pause"]
	pause.icon = &"pause" if speed_running else &"play"
	pause.label = "Pause" if speed_running else "Play"
	# The game stands still and riders are aboard: Play is the way on, so it is
	# the one orange button.
	pause.look = UiButton.Look.PRIMARY if _wait_kind == TrackTool.Wait.PAUSED else UiButton.Look.NORMAL
	var follow: UiButton = controls[&"follow"]
	var following: bool = tools != null and tools.follow
	follow.icon = &"follow" if following else &"follow_off"
	follow.label = "Following" if following else "Follow"
	# The strip: two lines and a mark for good, warning or refused (UX 4.10).
	var warning: String = str(r.get("warning", ""))
	# A flat curve too sharp for the train: the strip says so, with the leaning
	# curve that takes it. This goes above the stall words, which would hide it.
	var lean: Dictionary = track.lean_hint()
	if ok and not lean.is_empty():
		warning = str(lean["text"])
	strip.label = _strip_fit(str(r.get("line1", "")) if warning.is_empty() or not ok else warning, true, str(r.get("line1_short", "")) if warning.is_empty() or not ok else "")
	strip.sub_label = _strip_fit(str(r.get("line2", "")), false, str(r.get("line2_short", "")), int(r.get("line2_keep", 1)), str(r.get("line2_least", "")))
	strip.sub_label = _keep_rough(strip.sub_label, r)
	_fit_strip_title()
	# A test that failed, with the card closed: the strip says the engineer can still
	# fix it, and a tap on it brings the card back (_strip_tapped).
	if strip_action() == &"engineer":
		strip.sub_label = _strip_fit(ENGINEER_WAITS, false)
	# Good news is read from the values, never from the words: a closed circuit
	# (or finished track) that is not waiting on a gate spot, and a shuttle
	# that is ready to finish.
	var shuttle_ready: bool = track.context_action() == "finish" and track.shuttle_next_step().is_empty()
	if _waiting:
		strip.icon = &"info"
	elif not track.failed_words().is_empty():
		# The strip says why the last test failed: a warning, never the check
		# mark. The check comes back with "Circuit closed." after a change.
		strip.icon = &"warn"
	elif bool(r.get("searching", false)):
		strip.icon = &"info"
	elif not ok and ((bool(r.get("closed", false)) and not gates_pending) or shuttle_ready):
		strip.icon = &"check"
	elif not ok:
		strip.icon = &"no"
	elif not warning.is_empty():
		strip.icon = &"warn"
	else:
		strip.icon = &"check"
	# A launched coaster starts with a launch: say where it is, once.
	if not station and not _launch_hint_shown and int(r.get("pieces", 0)) <= 1 and track.has_family("launch"):
		_launch_hint_shown = true
		hint.emit("This coaster starts with a launch. Tap Extras, then Launch, and build it on flat track.")
	# A story ride puts its scenes on straight pieces: say so, once.
	if not station and not _story_hint_shown and track.def_id == STORY_RIDE:
		_story_hint_shown = true
		hint.emit(STORY_HINT)
	_apply_cutting()
	_fit_context()
	_refresh_finish()
	# Ready again by itself: look each frame while the riders get off.
	if _waiting and is_inside_tree():
		set_process(true)
	length_readout.visible = station
	if station:
		_length_label.text = "%d long" % track.station_tiles().size()
		_fit_length_label()
	_place_backing()
	_watch_test()


## The curve size is printed on the active Left or Right button, so the player
## sees what a tap on it again will change. The other curve button says
## "Left" or "Right" only. Size names are tight, small, medium and large.
func _show_curve_size(button: UiButton, value: int, sel: Dictionary) -> void:
	if value == 0 or not button.active:
		button.tooltip_text = ""
		return
	var size_name: String = str(sel.get("size", ""))
	if size_name.is_empty():
		return
	var side: String = "Left" if value < 0 else "Right"
	button.label = size_name.capitalize()
	button.tooltip_text = "%s, %s. Tap again for the next size. Long press for the list." % [side, size_name]


## While the player picks pieces to cut out (UX 4.18), the strip has the words,
## Build is the Cut out button and Undo is Cancel. The rest steps away.
func _apply_cutting() -> void:
	var cutting: bool = track != null and track.cutting()
	if not cutting and _cut_placed:
		# Back to the plain places of Build and Undo.
		place()
		return
	if cutting:
		for key: StringName in controls:
			if key == &"close" or key == &"pause" or key == &"rot_l" or key == &"rot_r" or key == &"follow" or key == &"undo" or key == &"build" or key == &"strip":
				continue
			controls[key].visible = false
		var build: UiButton = controls[&"build"]
		build.visible = true
		# "Cut out 9 pieces" is too wide for the round button, which would then drop
		# its word and show the icon alone: the words are Cut out, and the count
		# under them. The icon goes so the words have the whole face.
		var full: String = track.cut_label()
		build.label = "Cut out"
		build.sub_label = full.trim_prefix("Cut out").strip_edges()
		build.icon = &""
		build.disabled = not bool(track.info().get("can_confirm", false))
		build.reason = "Tap the first and the last piece first."
		build.badge = &"no"
		var cancel: UiButton = controls[&"undo"]
		cancel.visible = true
		cancel.disabled = false
		cancel.label = "Cancel"
		cancel.icon = &"close"
		cancel.reason = ""
	if rough_button != null and is_instance_valid(rough_button) and cutting:
		rough_button.visible = false
	if cutting:
		_stretch_cut_buttons()
		_place_backing()


## At large text the words Cut out and Cancel need more room than the round
## buttons have: both grow toward the middle of the screen, side by side.
func _stretch_cut_buttons() -> void:
	if _cut_placed or UiScale.text_scale <= 1.3:
		return
	_cut_placed = true
	var build: UiButton = controls[&"build"]
	var cancel: UiButton = controls[&"undo"]
	var more_build: float = UiScale.dp(72.0)
	var more_cancel: float = UiScale.dp(44.0)
	var toward_left: bool = build.position.x + build.size.x * 0.5 > _safe.get_center().x
	if toward_left:
		build.position.x -= more_build
		build.size.x += more_build
		cancel.position.x -= more_build + more_cancel
		cancel.size.x += more_cancel
	else:
		build.size.x += more_build
		cancel.position.x += more_build
		cancel.size.x += more_cancel


## True when the ride has a piece beyond its station to take out.
func _can_cut() -> bool:
	var ride: Ride = park.rides.ride(track.ride_id) if park != null and track != null else null
	return ride != null and ride.track != null and ride.track.segments.size() >= 2 and not track.placing_station


func _extras_state() -> Array:
	if track != null and not track.speeds().is_empty():
		return ["ok", ""]
	if _can_cut():
		return ["ok", ""]
	for key: String in EXTRAS:
		if str(option_state("modifiers", key)[0]) != "hidden":
			return ["ok", ""]
	return ["hidden", ""]


func _elements_visible() -> bool:
	var opts: Dictionary = track.options()
	if not opts.has("elements"):
		return opts.is_empty()
	var list: Variant = opts["elements"]
	return list is Array and not (list as Array).is_empty()


func _modifier_name(mod: String) -> String:
	match mod:
		"brake":
			return "Brakes"
		"block":
			return "Block brake"
		"launch":
			return "Launch"
		"photo":
			return "Photo"
		"lift":
			return "Lift"
	return mod.capitalize()


# The element picker, the extras tray and the lists.

## The cards open over the builder: the result card, the demolish question and
## the stats card. Back closes them one at a time before anything else.
func open_cards() -> Array[UiModal]:
	var out: Array[UiModal] = []
	for child: Node in get_children():
		if child is UiModal and is_instance_valid(child) and not child.is_queued_for_deletion():
			out.append(child)
	return out


## Frees every card at once. The park screen calls it when the track tool
## starts or ends, so no card outlives the ride it was about.
func free_cards() -> void:
	for card: UiModal in open_cards():
		card.queue_free()


func close_tray() -> void:
	if _rebuilt_in == Engine.get_process_frames():
		if _tray_reopened_in == _rebuilt_in:
			return
		# The park screen runs its tool change again after a change of shape, and
		# asks for the tray to close as if the player had pressed Back: the cards and
		# the ride camera are not what it meant (they live through the change).
		if _tray != null and is_instance_valid(_tray):
			_tray.queue_free()
		_tray = null
		return
	var cards: Array[UiModal] = open_cards()
	if not cards.is_empty():
		cards[cards.size() - 1].close()
		return
	if _ride_view != null and is_instance_valid(_ride_view):
		# Back leaves the ride camera first (the park screen asks has_tray).
		_ride_view.close()
		return
	if _tray != null and is_instance_valid(_tray):
		_tray.queue_free()
	_tray = null


## True when a picker, tray or the ride camera was open, so Back closes it first.
func has_tray() -> bool:
	if not open_cards().is_empty():
		return true
	if _ride_view != null and is_instance_valid(_ride_view):
		return true
	return _tray != null and is_instance_valid(_tray)


## The short words under a tile or chip that is off: "Needs research".
func short_reason(state: String, text: String) -> String:
	match state:
		"research":
			return "Needs research"
		"not_in_park":
			return "Not in this park"
		"too_low":
			return "Too low here"
		"too_tall":
			var found: RegExMatch = RegEx.create_from_string("(\\d+) m left").search(text)
			return "Too tall: %s m left" % found.get_string(1) if found != null else "Too tall here"
	return ""


## Icon name for an element or modifier.
static func icon_for(id: String) -> StringName:
	match id:
		"vertical_loop":
			return &"loop"
		"s_bend":
			return &"sbend"
		"brake", "block":
			return &"brakes"
		"overbank", "outward_bank":
			return StringName(id)
	return StringName(id)


## A tile for the picker and the lists: icon, name, and the reason in words
## under it when it is off. Disabled tiles also say it on a tap.
func _tile(id: String, name_text: String, state: String, text: String, w_dp: float, h_dp: float) -> UiButton:
	var tile: UiButton = UiKit.button(name_text, UiButton.Look.TILE, icon_for(id), w_dp, h_dp)
	tile.fit_text = false
	tile.font_sp = 13.0
	tile.custom_minimum_size = Vector2(UiScale.dp(w_dp), UiScale.dp(h_dp))
	if state != "ok":
		tile.disabled = true
		tile.sub_label = short_reason(state, text)
		tile.reason = _reason_for(state, text)
		tile.badge = &"lock" if state == "research" else &"no"
	return tile


## Tile size for the text size: bigger text needs wider tiles.
func _tile_size() -> Vector2:
	var grow: float = 1.0 + (UiScale.text_scale - 1.0) * 0.7
	if form == UiScale.Form.TALL:
		return Vector2(128.0, 100.0) * grow
	return Vector2(112.0, 92.0) * grow


func toggle_elements() -> void:
	if track == null:
		return
	if not str(track.selection.get("element", "")).is_empty():
		track.select("element", "")
		request_refresh()
		return
	if has_tray():
		close_tray()
		return
	var list: Array = []
	var opts: Dictionary = track.options()
	if opts.get("elements") is Array:
		list = opts["elements"]
	var size: Vector2 = _tile_size()
	var free: Rect2 = free_view()
	var cols: int = clampi(int(floorf((free.size.x / UiScale.k - 28.0 + 4.0) / (size.x + 4.0))), 1, 3)
	var grid: GridContainer = GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(4.0)))
	grid.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(4.0)))
	if list.is_empty():
		grid.columns = 1
		var none: Label = UiKit.label("This ride has no elements.", 14.0)
		none.custom_minimum_size.x = UiScale.dp(200.0)
		grid.add_child(none)
	for entry: Variant in list:
		var item: Dictionary = entry as Dictionary
		var element_id: String = str(item.get("id", ""))
		var tile_state: String = str(item.get("state", "ok"))
		var tile_text: String = str(item.get("text", ""))
		if tile_state == "ok" and track.element_too_low(element_id):
			tile_state = "too_low"
			tile_text = "Too low here: riders upside down would hit the ground. Build it higher."
		var tile: UiButton = _tile(element_id, str(item.get("name", element_id)), tile_state, tile_text, size.x, size.y)
		tile.pressed.connect(func() -> void:
			close_tray()
			_select("element", element_id))
		grid.add_child(tile)
	_show_tray(grid, toggle_elements)


## Long press on Left or Right: the curve sizes as a short list (UX 4.4). Only
## the sizes this ride allows are offered. The turn is set first, without
## cycling the size, then the size is picked directly.
func show_sizes(turn: int) -> void:
	if track == null or track.placing_station:
		return
	close_tray()
	if int(track.selection.get("turn", 0)) != turn:
		track.select("turn", turn)
	var entry: Variant = track.options().get("sizes")
	var column: VBoxContainer = UiKit.vbox(4.0)
	column.add_child(UiKit.label("Curve size", 13.0, UiPal.SOFT))
	var shown: int = 0
	if entry is Dictionary:
		for size_name: String in ["tight", "small", "medium", "large"]:
			var v: Variant = (entry as Dictionary).get(size_name)
			if v == null:
				continue
			var state: String = str((v as Dictionary).get("state", "ok")) if v is Dictionary else "ok"
			var chip: UiButton = UiKit.button(size_name.capitalize(), UiButton.Look.CHIP, &"", 160.0, 48.0)
			chip.fit_text = false
			chip.custom_minimum_size = Vector2(UiScale.dp(160.0), UiScale.dp(48.0))
			chip.active = str(track.selection.get("size", "")) == size_name
			if size_name == "large" and track.has_family("long_slope"):
				chip.sub_label = "Also long slopes"
			if state != "ok":
				chip.disabled = true
				chip.sub_label = short_reason(state, str((v as Dictionary).get("text", "")))
				chip.reason = _reason_for(state, str((v as Dictionary).get("text", "")))
				chip.badge = &"lock" if state == "research" else &"no"
			_fit_chip(chip)
			chip.pressed.connect(func() -> void:
				close_tray()
				_select("size", size_name))
			column.add_child(chip)
			shown += 1
	if shown == 0:
		var one: Label = UiKit.label("This ride has one curve size.", 14.0)
		one.custom_minimum_size.x = UiScale.dp(200.0)
		column.add_child(one)
	_show_tray(column, show_sizes.bind(turn))


## Long press on Steep up or Steep down: Steep or Vertical, and on types with
## long slope changes, short or long changes. Vertical shows a lock and
## "Needs research" in words where it waits on research.
func show_slope_list(sign: int) -> void:
	if track == null or track.placing_station:
		return
	var has_vertical: bool = track.has_family("vertical_slope")
	var has_long: bool = track.has_family("long_slope")
	if not has_vertical and not has_long:
		return
	close_tray()
	var way: String = "up" if sign > 0 else "down"
	var column: VBoxContainer = UiKit.vbox(4.0)
	column.add_child(UiKit.label("Steep slopes", 13.0, UiPal.SOFT))
	var current: int = int(track.selection.get("slope", 0))
	var rows: Array = [["Steep %s" % way, 2 * sign, "ok", ""]]
	if has_vertical:
		var vertical: Array = option_state("slopes", 3 * sign)
		rows.append(["Vertical %s" % way, 3 * sign, str(vertical[0]), str(vertical[1])])
	for row: Array in rows:
		var vert: bool = absi(int(row[1])) == 3
		var icon_name: StringName = (&"up3" if sign > 0 else &"down3") if vert else (&"up2" if sign > 0 else &"down2")
		var chip: UiButton = UiKit.button(str(row[0]), UiButton.Look.CHIP, icon_name, 200.0, 48.0)
		chip.inline = true
		chip.fit_text = false
		chip.custom_minimum_size = Vector2(UiScale.dp(200.0), UiScale.dp(48.0))
		chip.active = current == int(row[1])
		var state: String = str(row[2])
		if state == "hidden":
			continue
		if state != "ok":
			chip.disabled = true
			chip.sub_label = short_reason(state, str(row[3]))
			chip.reason = _reason_for(state, str(row[3]))
			chip.badge = &"lock" if state == "research" else &"no"
		_fit_chip(chip, 40.0)
		var target: int = int(row[1])
		chip.pressed.connect(func() -> void:
			close_tray()
			track.set_slope(target)
			request_refresh())
		column.add_child(chip)
	if has_long:
		column.add_child(UiKit.label("Slope changes", 13.0, UiPal.SOFT))
		var long_now: bool = str(track.selection.get("size", "")) == "large"
		var short_size: String = "medium" if str(option_state("sizes", "medium")[0]) == "ok" else "small"
		var long_words: String = "Extra long pull-outs, large curves" if track.has_family("xlong_slope") else "Large curves"
		for pair: Array in [["Long slope changes", "large", long_words], ["Short slope changes", short_size, "Smaller curves"]]:
			var chip2: UiButton = UiKit.button(str(pair[0]), UiButton.Look.CHIP, &"", 200.0, 48.0)
			chip2.fit_text = false
			var large_text: bool = UiScale.text_scale > 1.3
			if not large_text:
				chip2.stacked = true
				chip2.sub_label = str(pair[2])
			chip2.custom_minimum_size = Vector2(UiScale.dp(200.0), UiScale.dp(56.0))
			if large_text:
				# Two lines would not fit in the chip: the words go under it.
				_fit_chip(chip2)
			var size_name2: String = str(pair[1])
			chip2.active = long_now == (size_name2 == "large")
			chip2.pressed.connect(func() -> void:
				close_tray()
				_select("size", size_name2))
			column.add_child(chip2)
			if UiScale.text_scale > 1.3:
				var words2: Label = UiKit.label(str(pair[2]), 12.0, UiPal.SOFT)
				words2.custom_minimum_size.x = UiScale.dp(200.0)
				column.add_child(words2)
	_show_tray(column, show_slope_list.bind(sign))


## Makes a tray chip as wide as its words need (up to the room the tray has), and
## tall enough for a second line, so no word is cut at large text. icon_dp is
## what the icon beside the word takes.
func _fit_chip(chip: UiButton, icon_dp: float = 0.0) -> void:
	chip.fit_text = false
	var room: float = maxf(UiScale.dp(160.0), free_view().size.x - UiScale.dp(56.0))
	var bold: Font = UiFont.bold()
	var plain: Font = UiFont.regular()
	var label_w: float = bold.get_string_size(chip.label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(chip.font_sp)).x + UiScale.dp(icon_dp + 28.0)
	var sub_w: float = plain.get_string_size(chip.sub_label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(12.0)).x + UiScale.dp(28.0) if not chip.sub_label.is_empty() else 0.0
	var width: float = clampf(maxf(label_w, sub_w), chip.custom_minimum_size.x, room)
	chip.custom_minimum_size.x = width
	if label_w > width:
		UiKit.fit_wrapped(chip, width - UiScale.dp(icon_dp))
	if not chip.sub_label.is_empty():
		var wanted: float = bold.get_height(UiScale.sp(chip.font_sp)) + plain.get_height(UiScale.sp(12.0)) + UiScale.dp(22.0)
		chip.custom_minimum_size.y = maxf(chip.custom_minimum_size.y, wanted)


func toggle_extras() -> void:
	if track == null:
		return
	var mod: String = str(track.selection.get("modifier", ""))
	if not mod.is_empty() and mod != "lift":
		track.select("modifier", mod)
		request_refresh()
		return
	if has_tray():
		close_tray()
		return
	var column: VBoxContainer = UiKit.vbox(4.0)
	if _can_cut():
		var cut: UiButton = UiKit.button("Cut out", UiButton.Look.NORMAL, &"trash", 150.0, 48.0)
		cut.name = &"CutOut"
		cut.inline = true
		cut.pressed.connect(func() -> void:
			close_tray()
			track.start_cut()
			request_refresh())
		column.add_child(cut)
	if track.ride_id != 0 and not track.placing_station and tools != null:
		# The whole coaster, track and all, to another place (UX 5.11).
		var move: UiButton = UiKit.button("Move", UiButton.Look.NORMAL, &"move", 150.0, 48.0)
		move.name = &"MoveRide"
		move.inline = true
		var moving: int = track.ride_id
		move.pressed.connect(func() -> void:
			close_tray()
			tools.start_move(moving, true))
		column.add_child(move)
	# Two chips to a row, so the speeds below them stay in sight.
	var chips: GridContainer = GridContainer.new()
	chips.columns = 2 if UiScale.text_scale <= 1.3 else 1
	chips.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(4.0)))
	chips.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(4.0)))
	column.add_child(chips)
	for key: String in EXTRAS:
		var state: Array = option_state("modifiers", key)
		if str(state[0]) == "hidden":
			continue
		var chip: UiButton = UiKit.button(_modifier_name(key), UiButton.Look.TILE, icon_for(key), 150.0, 56.0)
		chip.inline = true
		chip.fit_text = false
		chip.font_sp = 14.0
		chip.custom_minimum_size = Vector2(UiScale.dp(150.0), UiScale.dp(56.0))
		var why: String = ""
		var state_name: String = str(state[0])
		if state_name != "ok":
			chip.sub_label = short_reason(state_name, str(state[1]))
			why = _reason_for(state_name, str(state[1]))
			chip.badge = &"lock" if state_name == "research" else &"no"
		else:
			why = track.modifier_reason(key)
			if not why.is_empty():
				state_name = "fit"
				chip.sub_label = "Not here yet"
				chip.badge = &"no"
		_fit_chip(chip, 34.0)
		if not why.is_empty():
			chip.disabled = true
			chip.reason = why
		chip.pressed.connect(func() -> void:
			close_tray()
			_select("modifier", key))
		chips.add_child(chip)
	if chips.get_child_count() == 0:
		chips.queue_free()
	_add_speeds(column)
	UiLookPage.add_to_tray(column, park, tools, track.ride_id, _show_tray, close_tray)
	_show_tray(column, toggle_extras)


## The speed steppers at the end of the Extras tray: one for each speed the
## type has, with the speed in plain units and a line on what it does.
func _add_speeds(column: VBoxContainer) -> void:
	var list: Array[Dictionary] = track.speeds()
	if list.is_empty():
		return
	column.add_child(UiKit.label("Speeds", 13.0, UiPal.SOFT))
	var def: RideDef = park.defs.ride(track.def_id) if park != null else null
	for entry: Dictionary in list:
		var which: String = str(entry["which"])
		column.add_child(UiKit.label(UiSpeeds.name_of(which, def), 14.0, UiPal.INK, true))
		var stepper: UiStepper = UiStepper.new()
		stepper.setup(int(entry["min"]), int(entry["max"]), UiSpeeds.step_of(int(entry["min"]), int(entry["max"])), int(entry["now"]), UiSpeeds.text)
		stepper.changed.connect(func(v: int) -> void:
			if not track.set_speed(which, v):
				stepper.set_value(int(track.speeds().filter(func(e: Dictionary) -> bool: return e["which"] == which)[0]["now"])))
		column.add_child(stepper)
		var words: Label = UiKit.label(UiSpeeds.effect(which, def), 12.0, UiPal.SOFT)
		words.custom_minimum_size.x = UiScale.dp(296.0)
		column.add_child(words)


## The extras in the order the tray lists them.
const EXTRAS: PackedStringArray = ["launch", "brake", "block", "photo"]


## A tray sits over the free view, never over the thumb groups (UX 4.14). A
## tray taller or wider than the free view scrolls.
func _show_tray(content: Control, reopen: Callable = Callable()) -> void:
	_tray_reopen = reopen
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 6.0)
	var scroller: ScrollContainer = UiKit.scroll()
	scroller.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	scroller.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroller.add_child(content)
	card.add_child(scroller)
	_tray = card
	add_child(card)
	var free: Rect2 = free_view()
	var need: Vector2 = content.get_combined_minimum_size()
	var room: Vector2 = free.size - Vector2(UiScale.dp(28.0), UiScale.dp(20.0))
	scroller.custom_minimum_size = Vector2(minf(need.x, room.x), minf(need.y, room.y))
	card.reset_size()
	card.position = free.position + (free.size - card.size) * 0.5
	card.position.y = maxf(card.position.y, free.position.y)
	_keep_tray_clear(card, scroller, free)


## The free view leaves out the two columns of the builder but not the row at the
## top (Play, Look, Follow). The tray is held inside the free view first, so it
## never reaches a thumb column (UX 4.14). If it still lies over a button it goes
## under that button, and the scroll shrinks to what is left below.
func _keep_tray_clear(card: Control, scroller: Control, free: Rect2) -> void:
	var gap: float = UiScale.dp(4.0)
	card.position.x = clampf(card.position.x, free.position.x, maxf(free.position.x, free.end.x - card.size.x))
	card.position.y = clampf(card.position.y, free.position.y, maxf(free.position.y, free.end.y - card.size.y))
	for pass_count: int in 4:
		var moved: bool = false
		for key: StringName in controls:
			var button: UiButton = controls[key] as UiButton
			if button == null or not button.visible or key == &"strip":
				continue
			var body: Rect2 = Rect2(button.position, button.size).grow(gap)
			if body.intersects(Rect2(card.position, card.size)):
				card.position.y = body.end.y
				moved = true
		if not moved:
			break
	var over: float = card.position.y + card.size.y - free.end.y
	if over > 0.0:
		scroller.custom_minimum_size.y = maxf(UiScale.dp(96.0), scroller.custom_minimum_size.y - over)
		var at: Vector2 = card.position
		card.reset_size()
		card.position = at


# The test and its card.

func _watch_test() -> void:
	if track == null or park == null:
		return
	var ride: Ride = park.rides.ride(track.ride_id)
	if ride == null or ride.track == null:
		return
	var state: int = ride.track.test_state
	if state == _last_test_state:
		return
	var before: int = _last_test_state
	_last_test_state = state
	# A short lap can start and end between two looks, so any earlier state counts.
	if before >= 0 and before != TrackRide.TestState.PASSED and before != TrackRide.TestState.FAILED and (state == TrackRide.TestState.PASSED or state == TrackRide.TestState.FAILED):
		show_result(ride)


## The rough spots button of the context row (UX 4.20): the count, or
## "Rough spots..." and off while the list is still being worked out. It shares
## the context button's place and shows when that one has nothing to say.
func _refresh_rough(context_shown: bool) -> void:
	var rough: UiButton = rough_button
	if rough == null or not is_instance_valid(rough) or track == null:
		return
	var state: Dictionary = rough_state()
	var pending: bool = bool(state["pending"])
	var count: int = int(state["count"])
	rough.visible = (pending or count > 0) and not context_shown
	rough.disabled = pending
	rough.reason = "Looking at the test..."
	rough.label = "Rough spots..." if pending else "Rough spots: %d" % count
	_rough_was_pending = pending
	if pending and is_inside_tree():
		set_process(true)


## {"count", "pending"} of the rough spots the last test found.
func rough_state() -> Dictionary:
	if track == null:
		return {"count": 0, "pending": false}
	var pending: bool = track.rough_pending()
	return {"count": track.rough_spots().size() if not pending else 0, "pending": pending}


## Goes to the next rough spot (step 1) or the one before (step -1). The piece
## it selects is shown, not tapped: the effects card stays shut.
func next_rough(step: int) -> void:
	if track == null:
		return
	_own_select = true
	track.next_rough(step)
	_own_select = false
	_fx_seen = track.selected_segment


## Opens the effects card for a built piece, when the ride has effects.
func open_effects(piece: int) -> void:
	if track == null or park == null or tools == null:
		return
	if TrackFx.options(park, track.ride_id, piece).is_empty():
		return
	for old: UiModal in open_cards():
		if old is UiFxCard:
			old.queue_free()
	var fx: UiFxCard = UiFxCard.new(park, tools, track.ride_id, piece, form == UiScale.Form.TALL)
	fx.set_meta(&"reopen", func() -> void: open_effects(piece))
	add_child(fx)


func show_result(ride: Ride) -> void:
	var card: UiTestCard = UiTestCard.new(park, ride, form == UiScale.Form.TALL)
	var ride_id: int = ride.id
	card.ride_it_requested.connect(ride_it)
	card.open_requested.connect(func(id: int) -> void:
		if park == null:
			return
		var result: CommandResult = park.execute(RideArea.ride_open(id))
		if not result.ok:
			hint.emit(ToolText.reason(park, result)))
	card.panel_requested.connect(func(id: int) -> void: ride_panel_requested.emit(id))
	card.show_piece_requested.connect(show_piece)
	# The words the strip would say about a short block brake stand on the card, which
	# the strip's line 2 and tap hand over to the engineer's way back.
	if track != null and ride.track != null and ride.track.test_state == TrackRide.TestState.FAILED:
		var block: Dictionary = track.short_block()
		if not block.is_empty():
			card.set_note(TrackTool.short_block_words(block))
	card.add_rough(rough_state)
	card.rough_requested.connect(next_rough)
	card.fix_requested.connect(func(id: int) -> void: fix_requested.emit(id))
	card.engineer_requested.connect(func(id: int) -> void: engineer_requested.emit(id))
	card.undo_fix_requested.connect(func(id: int) -> void: undo_fix_requested.emit(id))
	# Fix it myself: the piece where it went wrong in view and marked, and the
	# reason in one line.
	card.myself_requested.connect(func(id: int, segment: int) -> void:
		show_piece(id, segment)
		# The strip's main line says the reason until the track changes.
		hint.emit(UiEngineerWords.myself_line(park.rides.ride(id))))
	card.connect_requested.connect(func(id: int) -> void: connect_requested.emit(id))
	# The strip tells where the way back to the card is, while it is closed.
	card.closed.connect(func() -> void: refresh.call_deferred())
	add_child(card)
	refresh.call_deferred()
	if ride_id == 0:
		card.close()


## Shows a built piece: the camera goes to it and it is outlined (UX 4.20).
func show_piece(ride_id: int, segment: int) -> void:
	if track == null or park == null:
		return
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null or ride.track == null or segment < 0 or segment >= ride.track.segments.size():
		return
	_own_select = true
	track.selected_segment = segment
	_own_select = false
	_fx_seen = segment
	if tools != null and tools.view != null and not track.failed_words().is_empty():
		# Where the test went wrong: the piece gets the warning look.
		tools.view.set_piece_trouble(ride_id, segment)
	if tools != null and tools.camera() != null:
		tools.follow = false
		tools.camera().focus_on(ride.track.segments[segment].frame_at(0.0).origin)
		# A piece under the ground turns the Underground view on while it is
		# marked, cut round the piece. The builder turns it off again when its
		# build point moves, and closing the tool does too.
		var middle: Vector3 = ride.track.segments[segment].frame_at(ride.track.segments[segment].length * 0.5).origin
		var tile: Vector2i = Vector2i(floori(middle.x / World.TILE), floori(middle.z / World.TILE))
		tools.show_below(Underground.depth(park.world, tile, floori(middle.y + 0.01)) > 0, middle)
	track.changed.emit()


## Ride it: opens the ride when it is closed, then switches to the ride camera
## in the front seat (the same as the ride panel's Ride it, UiRidePanel). The
## camera layer lives inside this panel, so it hides the builder while it
## runs and the builder is back when the player leaves. A ride just opened may
## need a moment before its train stands in the station.
func ride_it(ride_id: int) -> void:
	if park == null or tools == null or tools.view == null:
		return
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null:
		return
	if ride.state != Ride.State.OPEN and ride.state != Ride.State.TESTING:
		var result: CommandResult = park.execute(RideArea.ride_open(ride_id))
		if not result.ok:
			hint.emit(ToolText.reason(park, result))
			return
	_ride_wait_id = ride_id
	_ride_wait_frames = 180
	set_process(true)
	_try_ride_view()


func _try_ride_view() -> void:
	var v: ParkView = tools.view if tools != null else null
	if v == null or _ride_wait_id == 0:
		return
	if v.can_ride(_ride_wait_id):
		v.ride_camera().reduce_motion = UiSettings.reduce_motion
		if v.start_ride_view(_ride_wait_id):
			_ride_view = UiRideView.new(v)
			_ride_view.closed.connect(_on_ride_view_closed)
			add_child(_ride_view)
		_ride_wait_id = 0
		set_process(false)
		return
	_ride_wait_frames -= 1
	if _ride_wait_frames <= 0:
		_ride_wait_id = 0
		set_process(false)
		hint.emit("The train is not ready. Press play, then tap Ride it.")


func _process(_delta: float) -> void:
	if _ride_wait_id != 0:
		_try_ride_view()
		return
	if _waiting and (track == null or track.waiting_kind() != _wait_kind):
		# The wait changed (Play was pressed, or the train is empty now). When it
		# is over the tool looks at the ghost again, so Build is ready.
		if track == null or track.waiting_kind() == TrackTool.Wait.NONE:
			_waiting = false
			if track != null:
				track.refresh()
		refresh()
	elif _rough_was_pending:
		# The list is worked out a share a frame: look again until it is done.
		refresh()
	if not _waiting and not _rough_was_pending:
		set_process(false)


func _on_ride_view_closed() -> void:
	_ride_view = null
	request_refresh()


const ENGINEER_WAITS: String = "The park engineer can fix it. Tap here."


## True when the last test failed, the park engineer can help, and the result card
## is not up: the way back to the card is the strip.
func _engineer_waiting() -> bool:
	if track == null or park == null or not TrackEngineer.can_help(park, track.ride_id):
		return false
	for old: UiModal in open_cards():
		if old is UiTestCard:
			return false
	return true


## A tap on the strip: when it says a block brake is too short, the camera goes
## to that block (the tool selects it and says the words). Else the ride stats.
func _strip_tapped() -> void:
	match strip_action():
		&"engineer":
			show_result(park.rides.ride(track.ride_id))
		&"block":
			track.show_short_block()
		&"none":
			pass
		_:
			_show_stats()


## What a tap on the strip does, and so what its second line may say: the one
## place that decides both. The way back to the engineer comes first. A short block
## the strip would have named then stands on the result card instead (show_result).
func strip_action() -> StringName:
	if _engineer_waiting():
		return &"engineer"
	if track != null and track.readout().has("short_block") and not track.short_block().is_empty():
		return &"block"
	return &"stats" if _has_stats() else &"none"


## True when there is a track to count: no stats before a piece is built, they would
## all read zero (a tap on the station warning must not open them).
func _has_stats() -> bool:
	return track != null and int(track.readout().get("pieces", 0)) > 0


func _show_stats() -> void:
	if track == null:
		return
	var r: Dictionary = track.readout()
	var card: UiModal = UiModal.new(380.0)
	card.add_title("Ride stats")
	card.body.add_child(UiKit.pair("Length", "%d m" % roundi(float(r.get("length", 0.0)))))
	card.body.add_child(UiKit.pair("Highest point", "%d m" % roundi(float(r.get("height", 0.0)))))
	card.body.add_child(UiKit.pair("Pieces", "%d of 600" % int(r.get("pieces", 0))))
	if bool(r.get("closed", false)):
		card.body.add_child(UiKit.pair("Circuit", "Closed"))
	if park != null and park.finance.enabled:
		card.body.add_child(UiKit.pair("Spent on this ride", UiKit.money(int(r.get("spent", 0)))))
	card.body.add_child(UiKit.label("Ratings are not known until a test passes.", 12.0, UiPal.SOFT))
	card.set_meta(&"reopen", func() -> void: _show_stats())
	add_child(card)
