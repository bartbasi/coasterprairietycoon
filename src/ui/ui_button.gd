# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiButton
extends Control
## The one button every screen uses. It draws its own face from the palette, an
## icon from UiIcons and a word (UX 1.3, 1.4). It gives a tap only when the
## finger went down and came up on it. A disabled button says why on a tap or
## a long press. A list above it still scrolls under a finger that starts here.

signal pressed
signal long_pressed

enum Look { NORMAL, PRIMARY, QUIET, DANGER, CHIP, DARK, TILE }

## A tap must move less than this many dp (UX 2.2).
const DEADZONE_DP: float = 8.0
const LONG_PRESS_S: float = 0.45
const REPEAT_FIRST_S: float = 0.4
const REPEAT_EVERY_S: float = 0.25

## Where a hint goes ("Undo", or the reason a button is off). The shell sets it
## to its toast line. Empty means nobody shows hints.
static var hint_sink: Callable = Callable()
## The shell sets this to the audio director's play_ui. Called with "tap" or "refuse".
static var sound_sink: Callable = Callable()

var label: String = "":
	set(value):
		label = value
		_changed()
var sub_label: String = "":
	set(value):
		sub_label = value
		_changed()
## Shorter words for the same label, longest first, tried in turn when the label
## does not fit the face (icon over word). Without one that fits, the icon stays alone.
var short_labels: PackedStringArray = PackedStringArray():
	set(value):
		short_labels = value
		_changed()
var icon: StringName = &"":
	set(value):
		icon = value
		_changed()
var key_hint: String = "":
	set(value):
		key_hint = value
		_changed()
var look: int = Look.NORMAL:
	set(value):
		look = value
		_changed()
var disabled: bool = false:
	set(value):
		disabled = value
		if disabled:
			_stop_press()
		_changed()
## Drawn like a button that is off (grey, hatched, with its badge) but still
## taps: a tap does what it does, and the words say why it is unlikely to work.
var barred: bool = false:
	set(value):
		barred = value
		_changed()
## Why the button is off, in words. Shown on a tap or a long press.
var reason: String = ""
## A toggle that is on.
var active: bool = false:
	set(value):
		active = value
		_changed()
## A chip that is on shows a check mark in its corner too, not only a dot.
var tick: bool = false
var hold_repeat: bool = false
## With hold_repeat: the first step does not come at the touch. A short tap gives
## one step when the finger lifts, a hold gives the first step when the delay ends
## and the rest as it goes on. A drag that a list takes gives no step at all. Steppers
## sit in lists, where a finger that lands on one may only want to scroll.
var first_on_lift: bool = false
## How many repeats came since the press. 0 on the first press itself.
var repeat_count: int = 0
## Hide the word and keep the icon. The name shows on a long press.
var icon_only: bool = false:
	set(value):
		icon_only = value
		_changed()
## Badge drawn over a disabled button: "lock" or "no". Empty for none.
var badge: StringName = &""
## How big the badge is, against the short side of the button. The tool bar tiles wear a smaller one.
var badge_scale: float = 0.4
## A small arrow at the right of the button: 1 for up, -1 for down, 0 for none.
## The shape says it, so color is not the only sign.
var trend: int = 0:
	set(value):
		if trend != value:
			trend = value
			queue_redraw()
var font_sp: float = 12.0
var align_left: bool = false
## The second line starts where the first one does, and is left aligned too.
var sub_left: bool = false
## A stacked button's title may take this many lines (the track strip, for a
## sentence that is too long for one line at the smallest size it may have).
var title_lines: int = 1
## A word only button grows to fit its word.
var fit_text: bool = true
## The text that did not fit the last time the button was drawn and was cut
## with "..." or ran out of its room. Empty when everything showed. The layout
## audit (tests/ui/shots.gd) reads it.
var cut_text: String = ""
## A card: the icon at the left, the title and the sub line under it, both left
## aligned. Needs a sub_label.
var stacked: bool = false:
	set(value):
		stacked = value
		queue_redraw()
		update_minimum_size()
## A card with a picture laid over its left side: the words start this far in.
var lead_dp: float = 0.0:
	set(value):
		lead_dp = value
		queue_redraw()
## Icon at the left and the word beside it, and the button grows to fit the word.
var inline: bool = false
## With inline: the icon and the word sit together in the middle.
var center_content: bool = false
## The purpose color of the face: build, path, scenery, money, danger, violet,
## mint. Empty keeps the look's own face.
var tone: StringName = &"":
	set(value):
		tone = value
		_changed()

var _down: bool = false
var _down_at: Vector2 = Vector2.ZERO
var _travel: float = 0.0
var _held_s: float = 0.0
var _next_repeat_s: float = 0.0
var _long_fired: bool = false
var _hover: bool = false
## The button a finger or the mouse is down on. A list that takes the drag lets it go.
static var _held: UiButton = null


func _init(text: String = "", icon_name: StringName = &"", min_w_dp: float = 48.0, min_h_dp: float = 48.0) -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label = text
	icon = icon_name
	custom_minimum_size = Vector2(UiScale.dp(maxf(min_w_dp, UiScale.MIN_TOUCH_DP)), UiScale.dp(maxf(min_h_dp, UiScale.MIN_TOUCH_DP)))
	set_process(false)


## The name a long press or a hover shows.
func display_name() -> String:
	var name_text: String = label if not label.is_empty() else str(icon).capitalize()
	if not key_hint.is_empty():
		name_text += " (%s)" % key_hint
	return name_text


func _changed() -> void:
	update_minimum_size()
	tooltip_text = ("%s. %s" % [display_name(), reason]) if disabled and not reason.is_empty() else display_name()
	queue_redraw()


## True while a finger or the mouse button is down on this button.
func is_held() -> bool:
	return _down


func _stop_press() -> void:
	_down = false
	if _held == self:
		_held = null
	set_process(false)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_EXIT_TREE:
		_stop_press()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		# A held button lets go when the app loses focus: the release may never come.
		_stop_press()
	elif what == NOTIFICATION_MOUSE_ENTER:
		_hover = not UiScale.is_touch()
		queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT:
		_hover = false
		queue_redraw()
	elif what == NOTIFICATION_RESIZED:
		queue_redraw()


func _process(delta: float) -> void:
	if not _down:
		set_process(false)
		return
	_held_s += delta
	if hold_repeat:
		if first_on_lift and _travel >= UiScale.dp(DEADZONE_DP):
			return
		if _held_s >= _next_repeat_s:
			_next_repeat_s += REPEAT_EVERY_S
			repeat_count += 1
			if first_on_lift and repeat_count == 1:
				_sound("tap")
			pressed.emit()
	elif not _long_fired and _held_s >= LONG_PRESS_S and _travel < UiScale.dp(DEADZONE_DP):
		_long_fired = true
		long_pressed.emit()
		_say(reason if disabled and not reason.is_empty() else display_name())
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		# The mouse twin of the touch does the work. Stop the list above from
		# seeing it twice.
		accept_event()
		return
	var button_event: InputEventMouseButton = event as InputEventMouseButton
	if button_event != null:
		if button_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if button_event.pressed:
			_press(button_event.position)
		else:
			_release(button_event.position)
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _down:
		_travel = maxf(_travel, motion.position.distance_to(_down_at))


func _press(at: Vector2) -> void:
	# A touch that only stopped a gliding list is no press.
	if UiScrollList.glide_stopped_frame == Engine.get_process_frames():
		return
	_held = self
	_down = true
	_down_at = at
	_travel = 0.0
	_held_s = 0.0
	_next_repeat_s = REPEAT_FIRST_S
	repeat_count = 0
	_long_fired = false
	set_process(true)
	queue_redraw()
	if hold_repeat and not first_on_lift and not disabled:
		_sound("tap")
		pressed.emit()
	elif hold_repeat and not first_on_lift and disabled and not reason.is_empty():
		_say(reason)


func _release(at: Vector2) -> void:
	var was_down: bool = _down
	var tap: bool = was_down and not _long_fired and _travel < UiScale.dp(DEADZONE_DP) and Rect2(Vector2.ZERO, size).has_point(at)
	_stop_press()
	var stepped: bool = hold_repeat and (not first_on_lift or repeat_count > 0)
	if not tap or stepped:
		return
	if disabled:
		_sound("refuse")
		if not reason.is_empty():
			_say(reason)
		return
	_sound("tap")
	pressed.emit()


func _sound(sound_name: String) -> void:
	if sound_sink.is_valid():
		sound_sink.call(sound_name)


func _say(text: String) -> void:
	if hint_sink.is_valid() and not text.is_empty():
		hint_sink.call(text)


## Lets go of the button that is held, with no press. A list that follows a
## finger calls this once the finger has left the dead zone.
static func drop_held() -> void:
	if _held != null and is_instance_valid(_held):
		_held._stop_press()
	_held = null


## The face, lip (the darker edge under it) and text colors for the state.
func _look_colors() -> Array[Color]:
	var face: Color = UiPal.BUTTON
	var lip: Color = UiPal.LIP_PALE
	var text: Color = UiPal.INK
	var picked: Array[Color] = []
	if tone != &"":
		picked = UiPal.tone(tone)
	match look:
		Look.PRIMARY:
			if picked.is_empty():
				picked = UiPal.tone(&"build")
		Look.DANGER:
			picked = UiPal.tone(&"danger")
		Look.QUIET:
			face = Color(1, 1, 1, 0.9)
			lip = Color(0, 0, 0, 0)
		Look.CHIP:
			face = UiPal.PAPER_DIM
			lip = Color("a9c5e3")
		Look.TILE:
			face = UiPal.PAPER
		Look.DARK:
			face = UiPal.NIGHT_UP
			lip = Color("1a2650")
			text = UiPal.PAPER
	if not picked.is_empty():
		face = picked[0]
		lip = picked[1]
		text = picked[2]
	if active:
		if look == Look.CHIP:
			face = UiPal.SKY
			lip = Color("1d8fd1")
		else:
			face = UiPal.GOLD
			lip = Color("d9a512")
		text = UiPal.INK
	if disabled or barred:
		if look == Look.DARK:
			face = UiPal.NIGHT
			lip = Color("1a2650")
			text = UiPal.PAPER_DIM
		else:
			face = UiPal.PAPER_DEEP
			lip = Color("b3c8e0")
			text = UiPal.SOFT
		if look == Look.QUIET:
			lip = Color(0, 0, 0, 0)
	elif _down:
		face = face.darkened(0.1)
	elif _hover and look != Look.QUIET:
		face = face.lerp(Color.WHITE, 0.22)
	return [face, lip, text]


## True when the icon wears its own colors: a light face that is on.
func _native_icons(face: Color) -> bool:
	return not disabled and face.get_luminance() > 0.7 and not active


func _icon(rect: Rect2, face: Color, text: Color, icon_name: StringName = &"") -> void:
	var which: StringName = icon if icon_name == &"" else icon_name
	if _native_icons(face):
		var pair: Array[Color] = UiIcons.native(which)
		UiIcons.draw(self, which, rect, pair[0], 0.0, pair[1])
	elif face.get_luminance() < 0.6 and not disabled:
		# A white glyph on a saturated face, with a soft navy shadow under it.
		UiIcons.draw(self, which, Rect2(rect.position + Vector2(0.0, UiScale.dp(1.2)), rect.size), Color(UiPal.INK, 0.3), 0.0, Color(UiPal.INK, 0.3))
		UiIcons.draw(self, which, rect, Color.WHITE, 0.0, _lip_now.lightened(0.15))
	else:
		UiIcons.draw(self, which, rect, text, 0.0, UiIcons.accent_of(text).lerp(face, 0.15))


var _lip_now: Color = UiPal.LIP_PALE


func _draw() -> void:
	cut_text = ""
	var colors: Array[Color] = _look_colors()
	var face: Color = colors[0]
	var lip: Color = colors[1]
	var text: Color = colors[2]
	_lip_now = lip
	var lip_h: float = 0.0 if lip.a <= 0.0 else minf(UiScale.dp(3.5), size.y * 0.1)
	var pressed_in: bool = _down and not disabled
	var drop: float = lip_h if pressed_in else 0.0
	var face_h: float = size.y - lip_h
	var capsule: bool = look == Look.CHIP or look == Look.QUIET or inline
	var radius: int = roundi(minf(face_h * 0.5, UiScale.dp(14.0))) if not capsule else roundi(face_h * 0.5)
	if lip_h > 0.0 and not pressed_in and not disabled:
		var lip_box: StyleBoxFlat = StyleBoxFlat.new()
		lip_box.bg_color = lip
		lip_box.set_corner_radius_all(radius)
		lip_box.anti_aliasing = true
		draw_style_box(lip_box, Rect2(0.0, lip_h, size.x, face_h))
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = face
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	if not disabled and face.a > 0.5:
		# A light top edge.
		box.border_width_top = maxi(1, roundi(UiScale.dp(1.6)))
		box.border_color = Color(1, 1, 1, 0.55)
	draw_style_box(box, Rect2(0.0, drop, size.x, face_h))
	if disabled or barred:
		_hatch(lip)
	var pad: float = UiScale.dp(4.0)
	var inner: Rect2 = Rect2(Vector2(pad, pad + drop), Vector2(size.x, face_h) - Vector2(pad, pad) * 2.0)
	var sub_size: int = UiScale.sp(12.0)
	if stacked and not sub_label.is_empty():
		_draw_stacked(inner, face, text, sub_size)
		_draw_marks(text, face)
		return
	var sub_area: Rect2 = Rect2()
	if not sub_label.is_empty():
		var lines: float = 2.0 if inner.size.y > UiScale.dp(80.0) else 1.0
		var sub_h: float = UiFont.regular().get_height(sub_size) * lines
		sub_area = Rect2(inner.position.x, inner.end.y - sub_h, inner.size.x, sub_h)
		inner.size.y -= sub_h
	var font: Font = UiFont.bold() if _bold() else UiFont.regular()
	var fsize: int = UiScale.sp(font_sp)
	var word: String = "" if icon_only else label
	var has_icon: bool = icon != &""
	var label_x: float = inner.position.x
	var wide: bool = (inline or size.x >= size.y * 1.9) and has_icon and not word.is_empty()
	if not word.is_empty() and has_icon and not wide:
		# Icon over word. When the word is too wide for the face, the icon stays alone.
		# Try a slightly smaller size first (down to 82%), then give up the word.
		var fitted: Array = fit_word(font, fsize, inner.size.x)
		word = str(fitted[0])
		fsize = int(fitted[1])
	if word.is_empty() and has_icon:
		_icon(inner.grow(-inner.size.y * 0.08), face, text)
	elif has_icon and wide:
		var side: float = minf(inner.size.y * 0.66, UiScale.dp(30.0))
		var icon_rect: Rect2 = Rect2(inner.position + Vector2(UiScale.dp(4.0) + (UiScale.dp(4.0) if capsule else 0.0), (inner.size.y - side) * 0.5), Vector2(side, side))
		if center_content:
			var span: float = side + UiScale.dp(10.0) + font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			icon_rect.position.x = inner.position.x + maxf(UiScale.dp(4.0), (inner.size.x - span) * 0.5)
		_icon(icon_rect, face, text)
		label_x = icon_rect.end.x + UiScale.dp(10.0 if center_content else 6.0)
		var room: Array = badge_room(Rect2(label_x, inner.position.y, inner.end.x - icon_rect.end.x - UiScale.dp(6.0), inner.size.y), font, fsize, word)
		_text_in(font, int(room[1]), text, room[0], word, true)
	elif has_icon:
		var line_h: float = font.get_height(fsize)
		var side2: float = clampf(inner.size.y - line_h - UiScale.dp(2.0), UiScale.dp(14.0), inner.size.x)
		var icon_rect2: Rect2 = Rect2(inner.position + Vector2((inner.size.x - side2) * 0.5, 0.0), Vector2(side2, side2))
		_icon(icon_rect2, face, text)
		_text_in(font, fsize, text, Rect2(inner.position.x, inner.end.y - line_h, inner.size.x, line_h), word, false)
	else:
		var room2: Array = badge_room(inner, font, fsize, word)
		_text_in(font, int(room2[1]), text, room2[0], word, align_left)
	if not sub_label.is_empty():
		if sub_left:
			sub_area = Rect2(label_x, sub_area.position.y, maxf(1.0, sub_area.end.x - label_x), sub_area.size.y)
		_text_in(UiFont.regular(), sub_size, text, sub_area, sub_label, sub_left)
	_draw_marks(text, face)


func _bold() -> bool:
	return look == Look.PRIMARY or active or tone != &"" or look == Look.DANGER


## Where the words go on a button that wears its badge (the no-entry sign in the top
## right corner): [area, font size]. The words keep clear of the sign within the same
## width, so the button never changes size when it turns grey: they move left into the
## room beside them, or, when there is not room enough, get a little smaller (down to
## 82%). Only when even that is too wide do they stay where they were. Without a badge,
## [area, fsize] as given.
func badge_room(area: Rect2, font: Font, fsize: int, word: String) -> Array:
	if word.is_empty() or not (disabled or barred) or shown_badge() == &"":
		return [area, fsize]
	var b: float = minf(size.x, size.y) * badge_scale
	var mark: Rect2 = Rect2(size.x - b - UiScale.dp(3.0), UiScale.dp(3.0), b, b)
	var text_top: float = area.position.y + (area.size.y - font.get_height(fsize)) * 0.5
	if text_top >= mark.end.y or area.end.x <= mark.position.x:
		return [area, fsize]
	var clear: Rect2 = Rect2(area.position, Vector2(maxf(1.0, mark.position.x - UiScale.dp(2.0) - area.position.x), area.size.y))
	if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= clear.size.x:
		return [clear, fsize]
	var smaller: int = maxi(1, roundi(fsize * 0.82))
	if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, smaller).x <= clear.size.x:
		return [clear, smaller]
	return [area, fsize]


## The badge a grey button wears. A button that is off and has a reason to tell on tap
## always carries the no-entry sign, so a grey button never looks dead without one.
func shown_badge() -> StringName:
	if badge == &"" and (disabled or barred) and not reason.is_empty():
		return &"no"
	return badge


## The key hint, the badge, the check and the dot under an active chip.
func _draw_marks(text: Color, _face: Color) -> void:
	if trend != 0:
		var t: float = UiScale.dp(11.0)
		var cx: float = size.x - UiScale.dp(18.0)
		var cy: float = size.y * 0.5 - UiScale.dp(1.0)
		var tip: float = -1.0 if trend > 0 else 1.0
		var pts: PackedVector2Array = PackedVector2Array([Vector2(cx, cy + tip * t * 0.55), Vector2(cx - t * 0.6, cy - tip * t * 0.45), Vector2(cx + t * 0.6, cy - tip * t * 0.45)])
		draw_colored_polygon(pts, UiPal.GREEN if trend > 0 else UiPal.RED)
	if not key_hint.is_empty() and not UiScale.is_touch():
		var key_size: int = UiScale.sp(11.0)
		draw_string(UiFont.regular(), Vector2(UiScale.dp(7.0), UiScale.dp(5.0) + UiFont.regular().get_ascent(key_size)), key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, key_size, text)
	var mark: StringName = shown_badge()
	if (disabled or barred) and mark != &"":
		var b: float = minf(size.x, size.y) * badge_scale
		UiIcons.draw(self, mark, Rect2(size.x - b - UiScale.dp(3.0), UiScale.dp(3.0), b, b), text)
	elif active and tick:
		var t: float = minf(size.x, size.y) * 0.3
		UiIcons.draw(self, &"check", Rect2(size.x - t - UiScale.dp(3.0), UiScale.dp(3.0), t, t), text)
	elif active and (look == Look.CHIP or look == Look.QUIET):
		draw_circle(Vector2(size.x * 0.5, size.y - UiScale.dp(8.0)), UiScale.dp(2.2), text)
	elif active:
		var c: float = minf(size.x, size.y) * 0.26
		UiIcons.draw(self, &"check", Rect2(size.x - c - UiScale.dp(3.0), UiScale.dp(3.0), c, c), text)


func _draw_stacked(inner: Rect2, face: Color, text: Color, sub_size: int) -> void:
	var font: Font = UiFont.bold() if _bold() else UiFont.regular()
	var fsize: int = UiScale.sp(font_sp)
	var x: float = inner.position.x + UiScale.dp(6.0) + UiScale.dp(lead_dp)
	if icon != &"":
		var side: float = minf(inner.size.y * 0.5, UiScale.dp(36.0))
		_icon(Rect2(Vector2(x, inner.position.y + (inner.size.y - side) * 0.5), Vector2(side, side)), face, text)
		x += side + UiScale.dp(10.0)
	var width: float = inner.end.x - x - UiScale.dp(4.0)
	var sub_font: Font = UiFont.regular()
	var lines: PackedStringArray = _wrap(sub_font, sub_size, sub_label, width)
	if lines.size() > 2:
		lines = PackedStringArray([lines[0], _trim(sub_font, sub_size, " ".join(lines.slice(1)), width)])
	var title_h: float = font.get_height(fsize)
	var line_h: float = sub_font.get_height(sub_size)
	var title_rows: PackedStringArray = PackedStringArray([_trim(font, fsize, label, width)])
	if title_lines > 1 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > width:
		var wrapped: PackedStringArray = _wrap(font, fsize, label, width)
		title_rows = PackedStringArray()
		for k: int in mini(wrapped.size(), title_lines):
			title_rows.append(wrapped[k] if k < title_lines - 1 or wrapped.size() <= title_lines else _trim(font, fsize, " ".join(wrapped.slice(k)), width))
	var total: float = title_h * title_rows.size() + line_h * lines.size() + UiScale.dp(2.0)
	var y: float = inner.position.y + (inner.size.y - total) * 0.5
	for row_text: String in title_rows:
		draw_string(font, Vector2(x, y + font.get_ascent(fsize)), row_text, HORIZONTAL_ALIGNMENT_LEFT, width, fsize, text)
		y += title_h
	y += UiScale.dp(2.0)
	for line: String in lines:
		draw_string(sub_font, Vector2(x, y + sub_font.get_ascent(sub_size)), line, HORIZONTAL_ALIGNMENT_LEFT, width, sub_size, text)
		y += line_h


## A second signal for "off": diagonal hatching.
func _hatch(color: Color) -> void:
	var step: float = UiScale.dp(10.0)
	var faint: Color = Color(color.r, color.g, color.b, 0.22)
	var x: float = -size.y
	while x < size.x:
		var a: Vector2 = Vector2(x, size.y)
		var b: Vector2 = Vector2(x + size.y, 0.0)
		var clipped: Array[Vector2] = _clip_line(a, b)
		if clipped.size() == 2:
			draw_line(clipped[0], clipped[1], faint, 1.0)
		x += step


func _clip_line(a: Vector2, b: Vector2) -> Array[Vector2]:
	var inset: float = UiScale.dp(3.0)
	var out: Array[Vector2] = []
	var left: float = inset
	var right: float = size.x - inset
	var top: float = inset
	var bottom: float = size.y - inset
	var d: Vector2 = b - a
	var t0: float = 0.0
	var t1: float = 1.0
	var p: Array[float] = [-d.x, d.x, -d.y, d.y]
	var q: Array[float] = [a.x - left, right - a.x, a.y - top, bottom - a.y]
	for i: int in 4:
		if is_zero_approx(p[i]):
			if q[i] < 0.0:
				return out
		else:
			var r: float = q[i] / p[i]
			if p[i] < 0.0:
				t0 = maxf(t0, r)
			else:
				t1 = minf(t1, r)
	if t0 >= t1:
		return out
	out.append(a + d * t0)
	out.append(a + d * t1)
	return out


func _text_in(font: Font, fsize: int, color: Color, area: Rect2, text: String, left: bool) -> void:
	if text.is_empty():
		return
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	if width <= area.size.x or area.size.y < font.get_height(fsize) * 1.8:
		text = _trim(font, fsize, text, area.size.x)
		var y: float = area.position.y + (area.size.y - font.get_height(fsize)) * 0.5 + font.get_ascent(fsize)
		draw_string(font, Vector2(area.position.x, y), text, align, area.size.x, fsize, color)
		return
	# Two lines.
	var lines: PackedStringArray = _wrap(font, fsize, text, area.size.x)
	var total: float = font.get_height(fsize) * lines.size()
	if total > area.size.y + 1.0:
		cut_text = text
	for wrapped: String in lines:
		if font.get_string_size(wrapped, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > area.size.x + 1.0:
			cut_text = text
	var y2: float = area.position.y + (area.size.y - total) * 0.5 + font.get_ascent(fsize)
	for line: String in lines:
		draw_string(font, Vector2(area.position.x, y2), line, align, area.size.x, fsize, color)
		y2 += font.get_height(fsize)


## The word an icon over word face shows in a width, and its size: the label, the
## label a little smaller, a shorter one (short_labels), or "" for the icon alone.
func fit_word(font: Font, fsize: int, width: float) -> Array:
	if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= width:
		return [label, fsize]
	var smaller: int = maxi(1, roundi(fsize * 0.82))
	if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, smaller).x <= width:
		return [label, smaller]
	for alt: String in short_labels:
		if font.get_string_size(alt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= width:
			return [alt, fsize]
		if font.get_string_size(alt, HORIZONTAL_ALIGNMENT_LEFT, -1, smaller).x <= width:
			return [alt, smaller]
	return ["", fsize]


func _wrap(font: Font, fsize: int, text: String, width: float) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var line: String = ""
	for word: String in text.split(" "):
		var trial: String = word if line.is_empty() else line + " " + word
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > width and not line.is_empty():
			out.append(line)
			line = word
		else:
			line = trial
	if not line.is_empty():
		out.append(line)
	return out


## A button with only a word grows to fit the word, so text at 200% is never cut.
func _get_minimum_size() -> Vector2:
	if stacked and not sub_label.is_empty():
		var title_font: Font = UiFont.bold() if _bold() else UiFont.regular()
		var h: float = title_font.get_height(UiScale.sp(font_sp)) + UiFont.regular().get_height(UiScale.sp(12.0)) * 2.0
		var min_w: float = 0.0
		if fit_text:
			# The title never gets cut when the row can give the room. A very long
			# title (a name the player typed) asks for no more than 360 dp.
			var title_w: float = title_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(font_sp)).x
			var lead: float = UiScale.dp(32.0) if icon == &"" else UiScale.dp(66.0)
			min_w = minf(title_w + lead, UiScale.dp(360.0))
		return Vector2(min_w, h + UiScale.dp(16.0))
	if label.is_empty() or icon_only or not fit_text or (icon != &"" and not inline):
		return Vector2.ZERO
	var font: Font = UiFont.bold() if _bold() else UiFont.regular()
	var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(font_sp)).x
	if inline:
		width += UiScale.dp(34.0)
	return Vector2(width + UiScale.dp(24.0), 0.0)


## Cuts a word that cannot fit and ends it with "...".
func _trim(font: Font, fsize: int, text: String, width: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= width:
		return text
	var out: String = text
	while out.length() > 1 and font.get_string_size(out + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > width:
		out = out.substr(0, out.length() - 1)
	cut_text = text
	return out + "..."


## Lets go of a hold, so a repeating button stops (a build that was refused).
func release_hold() -> void:
	_stop_press()
