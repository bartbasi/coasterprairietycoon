# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiKit
extends RefCounted
## Small builders for the controls every screen needs. Sizes are in dp and
## sp; the kit turns them into logical pixels with UiScale.

const PAD_DP: float = 12.0


static func label(text: String, size_sp: float = 14.0, color: Color = UiPal.INK, bold: bool = false, wrap: bool = true) -> Label:
	var node: Label = Label.new()
	node.text = text
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_override(&"font", UiFont.bold() if bold else UiFont.regular())
	node.add_theme_font_size_override(&"font_size", UiScale.sp(size_sp))
	node.add_theme_color_override(&"font_color", color)
	if wrap:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		node.custom_minimum_size.x = UiScale.dp(40.0)
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node


static func title(text: String, color: Color = UiPal.INK) -> Label:
	return label(text, 18.0, color, true)


static func heading(text: String, color: Color = UiPal.INK) -> Label:
	return label(text, 16.0, color, true)


static func hint(text: String, color: Color = UiPal.SOFT) -> Label:
	return label(text, 12.0, color)


static func button(text: String, look: int = UiButton.Look.NORMAL, icon: StringName = &"", min_w_dp: float = 88.0, min_h_dp: float = 48.0) -> UiButton:
	var node: UiButton = UiButton.new(text, icon, min_w_dp, min_h_dp)
	node.look = look
	node.font_sp = 14.0
	return node


## Lets a word button with a long label wrap it. The button keeps the width
## its row gives it and grows tall enough for every line, at any text size.
## room_px is the width the label has, the button's own width when it has one.
static func fit_wrapped(button: UiButton, room_px: float) -> void:
	button.fit_text = false
	var font: Font = UiFont.bold()
	var fsize: int = UiScale.sp(button.font_sp)
	var room: float = maxf(UiScale.dp(96.0), room_px - UiScale.dp(28.0))
	var lines: int = 1
	var line: String = ""
	for word: String in button.label.split(" "):
		var trial: String = word if line.is_empty() else line + " " + word
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > room and not line.is_empty():
			lines += 1
			line = word
		else:
			line = trial
	var wanted: float = maxf(UiScale.dp(56.0), font.get_height(fsize) * lines + UiScale.dp(26.0))
	if not is_equal_approx(button.custom_minimum_size.y, wanted):
		button.custom_minimum_size.y = wanted


## The "New" tag on a card of something just researched: a star and the word
## on mustard, so color is not the only sign.
static func new_tag() -> PanelContainer:
	var tag: PanelContainer = PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.name = &"NewTag"
	tag.add_theme_stylebox_override(&"panel", panel_box(UiPal.MUSTARD, 8.0, Color(0, 0, 0, 0), 6.0))
	var row: HBoxContainer = hbox(3.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var star: UiIconView = UiIconView.new(&"star", 14.0)
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(star)
	var word: Label = label("New", 12.0, UiPal.INK, true, false)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	tag.add_child(row)
	return tag


## The mark on a ready made card that counts for the park's goal: a flag and
## words, a small pill at the lower left of the card's picture, as wide as its
## words and one line, so the coaster stays in view. It is an overlay: it never
## makes the card taller. At a large text size the words are shorter.
## With overlay false it is a plain pill that stands where it is put (the line of
## a design in My designs), not over a picture.
static func goal_tag(overlay: bool = true) -> PanelContainer:
	var tag: PanelContainer = PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.name = &"GoalTag"
	tag.add_theme_stylebox_override(&"panel", panel_box(UiPal.MUSTARD, 3.0, Color(0, 0, 0, 0), 6.0, false))
	var row: HBoxContainer = hbox(3.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flag: UiIconView = UiIconView.new(&"flag", 12.0)
	flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(flag)
	var words: String = "For your goal" if UiScale.text_scale > 1.3 else "Counts for your goal"
	var word: Label = label(words, 11.0, UiPal.INK, true, false)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	tag.add_child(row)
	if not overlay:
		tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return tag
	# At the lower left of its parent, as wide as its words, growing up and right.
	tag.anchor_left = 0.0
	tag.anchor_right = 0.0
	tag.anchor_top = 1.0
	tag.anchor_bottom = 1.0
	tag.offset_left = UiScale.dp(6.0)
	tag.offset_right = UiScale.dp(6.0)
	tag.offset_bottom = -UiScale.dp(6.0)
	tag.offset_top = -UiScale.dp(6.0)
	tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tag.grow_horizontal = Control.GROW_DIRECTION_END
	return tag


## Primary button: 56 tall, at least 120 wide (UX 1.3).
static func primary(text: String, icon: StringName = &"") -> UiButton:
	var node: UiButton = button(text, UiButton.Look.PRIMARY, icon, 120.0, 56.0)
	node.font_sp = 16.0
	return node


static func hbox(sep_dp: float = 8.0) -> HBoxContainer:
	var node: HBoxContainer = HBoxContainer.new()
	node.add_theme_constant_override(&"separation", roundi(UiScale.dp(sep_dp)))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func vbox(sep_dp: float = 8.0) -> VBoxContainer:
	var node: VBoxContainer = VBoxContainer.new()
	node.add_theme_constant_override(&"separation", roundi(UiScale.dp(sep_dp)))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Buttons side by side, or one under the other when the text is large, so a
## word is never cut.
static func button_row(sep_dp: float = 8.0) -> BoxContainer:
	return vbox(sep_dp) if UiScale.text_scale > 1.3 else hbox(sep_dp)


static func gap(height_dp: float) -> Control:
	var node: Control = Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.custom_minimum_size = Vector2(0.0, UiScale.dp(height_dp))
	return node


static func grow() -> Control:
	var node: Control = Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return node


## A panel with round corners, a soft shadow and padding. A border color with
## some alpha adds a thin edge. It takes mouse input so a tap on it never
## reaches the world.
## A card button with pictures laid over its left side. The button stays the
## touch target and the pictures ignore the mouse. Give the button lead_dp, the
## width the pictures take, so its words start after them.
static func picture_card(button: UiButton, pictures: Array) -> PanelContainer:
	var holder: PanelContainer = PanelContainer.new()
	holder.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(button)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, roundi(UiScale.dp(8.0)))
	holder.add_child(margin)
	var row: HBoxContainer = hbox(4.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	for picture: Variant in pictures:
		(picture as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(picture as Control)
	return holder


static func card(fill: Color = UiPal.PAPER, pad_dp: float = PAD_DP, border: Color = Color(0, 0, 0, 0), radius_dp: float = 16.0, shadow: bool = true) -> PanelContainer:
	var node: PanelContainer = PanelContainer.new()
	node.add_theme_stylebox_override(&"panel", panel_box(fill, pad_dp, border, radius_dp, shadow))
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	return node


## The stylebox of a card, for panels that build their own.
## Every call makes a new StyleBoxFlat, and it must stay that way. UiRescale
## scales the box a control holds in place when the window changes shape, so a
## box cached and given to two controls (or two layers) would be scaled twice, or
## keep the scale of the first. Never cache an override box.
static func panel_box(fill: Color = UiPal.PAPER, pad_dp: float = PAD_DP, border: Color = Color(0, 0, 0, 0), radius_dp: float = 16.0, shadow: bool = true) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	if border.a > 0.0:
		box.border_color = border
		box.set_border_width_all(maxi(1, roundi(UiScale.dp(1.5))))
	box.set_corner_radius_all(roundi(UiScale.dp(radius_dp)))
	box.set_content_margin_all(UiScale.dp(pad_dp))
	box.anti_aliasing = true
	if shadow:
		box.shadow_color = Color(UiPal.INK, 0.2)
		box.shadow_size = maxi(2, roundi(UiScale.dp(7.0)))
		box.shadow_offset = Vector2(0.0, UiScale.dp(2.5))
	return box


static func scroll(horizontal: bool = false) -> ScrollContainer:
	var node: UiScrollList = UiScrollList.new()
	node.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	node.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return node


static func divider(color: Color = UiPal.EDGE) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.color = color
	node.custom_minimum_size = Vector2(0.0, maxf(1.0, UiScale.dp(1.0)))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## A row of a label on the left and a value on the right.
static func pair(name_text: String, value_text: String, value_color: Color = UiPal.INK) -> HBoxContainer:
	var row: HBoxContainer = hbox(8.0)
	var left: Label = label(name_text, 14.0, UiPal.SOFT)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var right: Label = label(value_text, 14.0, value_color, true, false)
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(right)
	return row


## Removes and frees every child.
static func clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Puts a control in the middle of its parent, at its minimum size.
static func center_in(parent: Control, child: Control) -> void:
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	child.grow_horizontal = Control.GROW_DIRECTION_BOTH
	child.grow_vertical = Control.GROW_DIRECTION_BOTH


## Whole dollars only, for the HUD: "$43,388". The cents show on the statement.
static func money_whole(cents: int) -> String:
	var value: int = absi(cents) / 100
	return ("-$" if cents <= -100 else "$") + _thousands(value)


## The one rule for money in words: whole dollars from $100 up ("$17,840"),
## cents only below that ("$12.50", "$99.05"). Cents in, text out. The finance
## tables use money_exact.
static func money(cents: int) -> String:
	if absi(cents) >= 10000:
		return money_whole(cents)
	return money_exact(cents)


## "$1,234" for whole dollars, "$12.50" with cents, at any size. For the
## finance tables. Cents in, text out.
static func money_exact(cents: int) -> String:
	var negative: bool = cents < 0
	var value: int = absi(cents)
	var dollars: int = value / 100
	var text: String = _thousands(dollars)
	if value % 100 != 0:
		text += ".%02d" % (value % 100)
	return ("-$" if negative else "$") + text


## Always two decimals: "$9.06". For prices.
static func price(cents: int) -> String:
	var negative: bool = cents < 0
	var value: int = absi(cents)
	return ("-$" if negative else "$") + "%s.%02d" % [_thousands(value / 100), value % 100]


static func _thousands(n: int) -> String:
	var digits: String = str(n)
	var out: String = ""
	var count: int = 0
	for i: int in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out


static func number(n: int) -> String:
	return _thousands(n) if n >= 0 else "-" + _thousands(-n)


## Hundredths as "5.90".
static func rating(hundredths: int) -> String:
	if hundredths < 0:
		return "-"
	return "%d.%02d" % [hundredths / 100, hundredths % 100]


## The word for a rating (RATINGS 1).
static func rating_word(hundredths: int) -> String:
	if hundredths < 0:
		return "Not known yet"
	if hundredths < 200:
		return "Low"
	if hundredths < 400:
		return "Mild"
	if hundredths < 600:
		return "Medium"
	if hundredths < 800:
		return "High"
	if hundredths < 1000:
		return "Very high"
	return "Extreme"


const MONTHS: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const MONTHS_LONG: PackedStringArray = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]


## "Apr 3 Y2".
static func short_date(clock: SimClock) -> String:
	return "%s %d Y%d" % [MONTHS[clock.month()], clock.day(), clock.year()]


## "Day 3 of April, Year 2".
static func long_date(clock: SimClock) -> String:
	return "Day %d of %s, Year %d" % [clock.day(), MONTHS_LONG[clock.month()], clock.year()]


## Game seconds as "2 min 10 s".
static func duration(seconds: int) -> String:
	if seconds < 60:
		return "%d s" % seconds
	var minutes: int = seconds / 60
	var rest: int = seconds % 60
	return "%d min" % minutes if rest == 0 else "%d min %d s" % [minutes, rest]
