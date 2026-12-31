# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiToolBar
extends Control
## The frame every tool but the track builder shares (UX 5.1). A strip with
## the tool's own words and the cost, and at the lower corner a primary
## button, Rotate and Cancel. The tool decides the words and whether Place is
## allowed; this only shows what ToolHost.info() says.

signal confirm_pressed
signal rotate_pressed
signal cancel_pressed
signal paint_toggled(on: bool)
## The quiet second button over the primary one ("Place and edit" for a ready made coaster).
signal extra_pressed

var strip: PanelContainer
## Set while a ready made coaster is placed (it has a second button, Place and
## edit, that leaves the words a column of short lines): the strip then has a row
## of its own over the buttons at every text size. Every other tool stacks from 1.3.
var placing: bool = false
var strip_text: Label
## A flag before the words when the coaster being placed counts for the park's goal.
var goal_icon: UiIconView
var cost_label: Label
var confirm_button: UiButton
var rotate_button: UiButton
var cancel_button: UiButton
## The Paint switch for trees, flowers and fences: a drag paints a line of them.
var paint_button: UiButton
## A quiet second button for the tools that have a second way to finish, shown
## when ToolHost.info() has an "extra_label". Floats just over the buttons.
var extra_button: UiButton
var _group: HBoxContainer
var _right: VBoxContainer
# The one bottom row of a phone or a fold, its first offsets, and the room made
# for the cash chip that stands after Views.
var _bar: BoxContainer
var _bar_left: float = 0.0
var _bar_right: float = 0.0
var _extra_room: float = 0.0
var _mirrored: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## The strip and every button of the bar, for what must not lie under them.
func solid_parts() -> Array[Control]:
	var out: Array[Control] = []
	for part: Control in [strip, rotate_button, cancel_button, confirm_button, extra_button, paint_button]:
		if part != null and is_instance_valid(part):
			out.append(part)
	return out


## The text scale above which the strip takes a row of its own.
func stack_from() -> float:
	return 0.0 if placing else 1.3


func rebuild(form: int, mirror: bool) -> void:
	UiKit.clear(self)
	var margin: int = roundi(UiScale.dp(6.0))
	var compact: bool = form == UiScale.Form.COMPACT
	var wide: bool = form == UiScale.Form.WIDE
	strip = UiKit.card(UiPal.PAPER, 8.0)
	var inner: HBoxContainer = UiKit.hbox(12.0)
	strip.add_child(inner)
	goal_icon = UiIconView.new(&"flag", 20.0)
	goal_icon.name = &"GoalMark"
	goal_icon.visible = false
	goal_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(goal_icon)
	strip_text = UiKit.label("", 13.0 if compact else 14.0)
	strip_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(strip_text)
	paint_button = UiKit.button("Paint: off", UiButton.Look.CHIP, &"land_paint", 96.0, 48.0)
	paint_button.name = &"PaintSwitch"
	paint_button.inline = true
	paint_button.visible = false
	paint_button.pressed.connect(func() -> void: paint_toggled.emit(not paint_button.active))
	inner.add_child(paint_button)
	cost_label = UiKit.label("", 16.0, UiPal.INK, true, false)
	inner.add_child(cost_label)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_group = UiKit.hbox(8.0)
	rotate_button = UiKit.button("Turn", UiButton.Look.NORMAL, &"rot_r", 64.0, 64.0)
	rotate_button.key_hint = "R"
	rotate_button.pressed.connect(func() -> void: rotate_pressed.emit())
	cancel_button = UiKit.button("Cancel", UiButton.Look.NORMAL, &"close", 64.0, 64.0)
	cancel_button.key_hint = "Esc"
	cancel_button.pressed.connect(func() -> void: cancel_pressed.emit())
	confirm_button = UiKit.button("Place", UiButton.Look.PRIMARY, &"", 120.0, 64.0)
	confirm_button.font_sp = 16.0
	confirm_button.key_hint = "Enter"
	confirm_button.pressed.connect(func() -> void: confirm_pressed.emit())
	_group.add_child(rotate_button)
	_group.add_child(cancel_button)
	_group.add_child(confirm_button)
	# The quiet second button: over the three on a wide screen, in the strip
	# on a phone or a fold.
	extra_button = UiKit.button("", UiButton.Look.QUIET, &"build", 140.0, 48.0)
	extra_button.name = &"ExtraButton"
	extra_button.inline = true
	extra_button.visible = false
	extra_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if (mirror and wide) else Control.SIZE_SHRINK_END
	extra_button.pressed.connect(func() -> void: extra_pressed.emit())
	# Large text on a phone: the strip and the buttons do not fit side by side
	# (the strip would shrink until its words broke letter by letter), so the
	# strip takes a row of its own over the buttons.
	var stacked: bool = not wide and UiScale.text_scale > stack_from()
	var bar: BoxContainer = UiKit.vbox(4.0) if stacked else UiKit.hbox(8.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wide:
		_right = UiKit.vbox(4.0)
		_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_right.alignment = BoxContainer.ALIGNMENT_END
		_right.add_child(extra_button)
		_right.add_child(_group)
		# Windows: the strip sits under the top row, the buttons at the bottom right.
		add_child(strip)
		strip.custom_minimum_size = Vector2(UiScale.dp(520.0), UiScale.dp(48.0))
		strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, margin)
		strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
		strip.position.y += UiScale.dp(60.0)
		add_child(_right)
		_right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT if mirror else Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, margin)
		_right.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_right.grow_horizontal = Control.GROW_DIRECTION_END if mirror else Control.GROW_DIRECTION_BEGIN
		return
	# Phone and Fold: one bottom row. The strip fills the gap between the
	# Undo, Park and Views group and the tool buttons, so it never sits over
	# the middle of the park.
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.size_flags_vertical = Control.SIZE_SHRINK_END
	# The quiet second button lives in the strip, at its end: that part of the
	# screen is the bar's own, so it lies over no speed button and no chip.
	if stacked and placing:
		# A ready made coaster: the strip is a row of its own, and Place and edit
		# stands with the other buttons, so the words have the whole row.
		extra_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_group.add_child(extra_button)
		_group.move_child(extra_button, 0)
	else:
		inner.add_child(extra_button)
		# At large text the strip is a row of its own that can reach the speed
		# buttons at the right of a tall screen: the button then leads the row.
		inner.move_child(extra_button, 0 if stacked else strip_text.get_index() + 2)
	if stacked:
		_group.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if mirror else Control.SIZE_SHRINK_END
		bar.add_child(strip)
		bar.add_child(_group)
	elif mirror:
		bar.add_child(_group)
		bar.add_child(strip)
	else:
		bar.add_child(strip)
		bar.add_child(_group)
	add_child(bar)
	var side: float = 64.0 if not compact else 56.0
	var side_pad: float = UiScale.dp(side * 3.0 + 8.0 + 12.0)
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = margin + (0.0 if mirror else side_pad)
	bar.offset_right = -margin - (side_pad if mirror else 0.0)
	bar.offset_bottom = -margin
	bar.offset_top = -margin - UiScale.dp(64.0)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.alignment = BoxContainer.ALIGNMENT_END
	_bar = bar
	_bar_left = bar.offset_left
	_bar_right = bar.offset_right
	_mirrored = mirror
	_extra_room = 0.0


## The controls whose place says where the bar is: the strip, its box and the
## bar itself. A row that sits over the bar lays out again when one of them moves
## (the box moves as a whole when the strip grows, and its children do not hear it).
func watched() -> Array[Control]:
	var out: Array[Control] = [self, strip, confirm_button, cancel_button]
	if strip != null and is_instance_valid(strip) and strip.get_parent() is Control:
		out.append(strip.get_parent() as Control)
	return out


## The top edge, on screen, of the lowest part of the bar (strip, Done, Cancel),
## or -1 when none shows. On a wide screen the strip sits at the top: only what
## is low in area counts.
func low_top(area: Rect2) -> float:
	var top: float = -1.0
	for c: Control in [strip, confirm_button, cancel_button]:
		if c == null or not is_instance_valid(c) or not c.is_visible_in_tree() or c.size.y <= 0.0:
			continue
		var r: Rect2 = c.get_global_rect()
		if r.get_center().y < area.get_center().y:
			continue
		top = r.position.y if top < 0.0 else minf(top, r.position.y)
	return top


## Room for the chip that stands after Undo, Park and Views, so the strip does
## not lie over it. 0 gives the room back. Only the one bottom row of a phone or
## a fold needs it: a wide screen keeps its strip at the top.
func make_room(width: float) -> void:
	if _bar == null or not is_instance_valid(_bar) or is_equal_approx(width, _extra_room):
		return
	_extra_room = width
	if _mirrored:
		_bar.offset_right = _bar_right - width
	else:
		_bar.offset_left = _bar_left + width


## Shows ToolHost.info(). verb is the primary button's first word.
func show_info(info: Dictionary, verb: String) -> void:
	if strip == null:
		return
	var text: String = str(info.get("text", ""))
	strip_text.text = text
	goal_icon.visible = bool(info.get("goal_mark", false)) and not text.is_empty()
	strip.visible = not text.is_empty() or bool(info.get("can_paint", false)) or not str(info.get("extra_label", "")).is_empty()
	var cost: int = int(info.get("cost", 0))
	var refund: int = int(info.get("refund", 0))
	var cost_text: String = ""
	if cost > 0:
		cost_text = UiKit.money(cost)
	elif refund > 0:
		cost_text = "Refund %s" % UiKit.money(refund)
	# The cost is on the primary button, so the strip does not repeat it.
	cost_label.text = ""
	cost_label.visible = false
	var words: String = str(info.get("label", ""))
	if words.is_empty():
		words = verb if cost_text.is_empty() else "%s, %s" % [verb, cost_text]
	confirm_button.label = words
	# After a placement the tool stays for more: Cancel is Done then.
	cancel_button.label = str(info.get("cancel_label", "Cancel"))
	var can: bool = bool(info.get("can_confirm", false))
	confirm_button.disabled = not can
	confirm_button.reason = text if not text.is_empty() else "Nothing to place yet."
	# While painting, the Drag to paint words are the state, not a refusal.
	confirm_button.badge = &"" if bool(info.get("painting", false)) else &"no"
	rotate_button.visible = bool(info.get("can_rotate", false))
	var extra: String = str(info.get("extra_label", ""))
	if extra_button != null:
		extra_button.visible = not extra.is_empty()
		extra_button.label = extra
		extra_button.disabled = not can
		extra_button.reason = str(info.get("extra_reason", ""))
		extra_button.badge = &"no"
	# The Paint switch shows only for what can be painted. Its words say the state.
	paint_button.visible = bool(info.get("can_paint", false))
	paint_button.active = bool(info.get("painting", false))
	paint_button.label = "Paint: on" if paint_button.active else "Paint: off"
