# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiLandBar
extends Control
## The chips of the Land tool (UX 5.4 to 5.6). One row of modes: Raise, Level,
## Smooth, Water, Buy. One row of options for the mode: the size a tap picks
## (cycles 1, 3, 5 tiles), the step for Raise (1 m or 2 m, so level areas end
## a path slope apart), and Down and Up, which move the selection one step
## for a player with one thumb. The primary button (the price) and Cancel are
## the tool bar's own, so the frame stays the same for every tool.
##
## Phone: options on the left half, modes on the right half, one row high,
## just above the tool bar. Fold and Windows: both rows on the left, where the
## speed buttons are not. Left handed play swaps the sides.

const MODE_ICONS: Array[StringName] = [&"land_raise", &"land_level", &"land_smooth", &"land_water", &"land_buy", &"land_paint"]
const MODE_KEYS: PackedStringArray = ["Raise", "Level", "Smooth", "Water", "Buy", "Paint"]

var mode_buttons: Array[UiButton] = []
var size_button: UiButton
var step_button: UiButton
var down_button: UiButton
var up_button: UiButton
## Paint: one chip for each ground surface, named, so color is not the only sign.
var surface_buttons: Array[UiButton] = []
var tool: LandTool = null
## The track designer owns all its land, so there is nothing to buy.
var designer: bool = false
var _modes: HFlowContainer
var _options: HFlowContainer
## The tool bar the rows sit above. Its strip grows with long text and big
## text sizes, so the rows follow its top edge.
var _bar: UiToolBar = null
var _compact: bool = false
var _mirror: bool = false
var _row_h: float = 0.0
var _chip_h: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	# The rows wrap by the width the screen gives them: lay out again when it changes.
	resized.connect(_lay_out)


func rebuild(form: int, mirror: bool) -> void:
	UiKit.clear(self)
	mode_buttons.clear()
	surface_buttons.clear()
	var compact: bool = form == UiScale.Form.COMPACT
	var side: float = 56.0 if compact else 64.0
	# Large text on a short screen: chips stay 48 dp tall so two rows fit under the top chips.
	var high: float = 48.0 if UiScale.text_scale > 1.3 else side
	_modes = _row()
	for i: int in MODE_KEYS.size():
		var b: UiButton = UiKit.button(MODE_KEYS[i], UiButton.Look.NORMAL, MODE_ICONS[i], side, high)
		b.font_sp = 12.0
		b.pressed.connect(_pick_mode.bind(i))
		b.visible = not (designer and MODE_KEYS[i] == "Buy")
		mode_buttons.append(b)
		_modes.add_child(b)
	_options = _row()
	size_button = UiKit.button("3 by 3", UiButton.Look.NORMAL, &"", side, high)
	size_button.font_sp = 12.0
	size_button.tooltip_text = "Size of a tap"
	size_button.pressed.connect(func() -> void:
		if tool != null:
			tool.set_size(tool.next_size()))
	step_button = UiKit.button("1 m", UiButton.Look.NORMAL, &"", side, high)
	step_button.font_sp = 12.0
	step_button.tooltip_text = "Meters per step"
	step_button.pressed.connect(func() -> void:
		if tool != null:
			tool.set_step(1 if tool.step_m == 2 else 2))
	down_button = UiKit.button("Down", UiButton.Look.NORMAL, &"down", side, high)
	down_button.font_sp = 12.0
	down_button.hold_repeat = true
	down_button.pressed.connect(func() -> void:
		if tool != null:
			tool.nudge(-1))
	up_button = UiKit.button("Up", UiButton.Look.NORMAL, &"up", side, high)
	up_button.font_sp = 12.0
	up_button.hold_repeat = true
	up_button.pressed.connect(func() -> void:
		if tool != null:
			tool.nudge(1))
	for i: int in LandTool.SURFACE_NAMES.size():
		var chip: UiButton = UiKit.button(LandTool.SURFACE_NAMES[i], UiButton.Look.NORMAL, &"", side, high)
		chip.font_sp = 12.0
		chip.name = StringName("Surface%d" % i)
		chip.tooltip_text = "Paint %s" % LandTool.SURFACE_NAMES[i].to_lower()
		chip.pressed.connect(_pick_surface.bind(i))
		surface_buttons.append(chip)
		_options.add_child(chip)
	for b: UiButton in [size_button, step_button, down_button, up_button]:
		_options.add_child(b)
	add_child(_modes)
	add_child(_options)
	_widen_chips()
	_compact = compact
	_mirror = mirror
	_chip_h = UiScale.dp(high)
	_row_h = UiScale.dp(side) * lerpf(1.0, 1.3, clampf(UiScale.text_scale - 1.0, 0.0, 1.0))
	if _bar != null:
		for c: Control in _bar.watched():
			if c != null and is_instance_valid(c) and not c.item_rect_changed.is_connected(_lay_out):
				c.item_rect_changed.connect(_lay_out)
	_lay_out()
	_show()


## Every chip is as wide as its word needs, so no word is dropped or cut at
## large text ("Smooth", "Short grass").
func _widen_chips() -> void:
	var font: Font = UiFont.bold()
	for row: HFlowContainer in [_modes, _options]:
		for c: Node in row.get_children():
			var b: UiButton = c as UiButton
			if b == null or b.label.is_empty():
				continue
			b.fit_text = false
			var whole: float = font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(b.font_sp)).x
			b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, whole + UiScale.dp(16.0))


## The two rows of chips, for what must not lie over them.
func rows() -> Array[Control]:
	var out: Array[Control] = []
	for row: Control in [_modes, _options]:
		if row != null and is_instance_valid(row):
			out.append(row)
	return out


## The speed buttons of the open Fold stand at the right above the tool bar: the
## rows may run up to their left edge, so the six modes can share one line.
var _speed: Control = null


func avoid(speed: Control) -> void:
	_speed = speed


## Sits the rows on top of this tool bar from now on.
func follow(bar: UiToolBar) -> void:
	_bar = bar


func _lay_out() -> void:
	if _modes == null or not is_instance_valid(_modes):
		return
	var margin: float = UiScale.dp(6.0)
	# Above the tool bar's row, which grows with the text size.
	var lift: float = UiScale.dp(8.0 + 64.0 * lerpf(1.0, 1.35, clampf(UiScale.text_scale - 1.0, 0.0, 1.0)))
	var top: float = _bar_top()
	# Large text on a short screen has no room to spare: the rows sit close.
	var tight: bool = UiScale.text_scale > 1.3
	if top >= 0.0:
		lift = maxf(0.0, get_global_rect().end.y - top - margin + UiScale.dp(1.0 if tight else 4.0))
	var gap: float = UiScale.dp(6.0)
	if UiScale.text_scale > 1.3:
		# Large text: the chips need the whole width, and each row is as tall as
		# its chips. Modes low, options right above them.
		# On a short screen the two rows share one line when both fit side by side.
		var modes_w: float = natural_width(_modes)
		var options_w: float = natural_width(_options)
		if size.y < UiScale.dp(480.0) and options_w > 0.0 and modes_w + options_w + margin * 3.0 <= size.x:
			_place_full(_modes, margin, lift, _chip_h)
			_place_full(_options, margin, lift, _chip_h)
			if _mirror:
				# Options on the left, modes on the right.
				_modes.offset_left = margin * 2.0 + options_w
				_options.offset_right = -(size.x - margin - options_w)
				_options.alignment = FlowContainer.ALIGNMENT_BEGIN
			else:
				_modes.offset_right = -margin * 2.0 - options_w
				_options.offset_left = -margin - options_w
				_options.alignment = FlowContainer.ALIGNMENT_END
		else:
			_place_full(_modes, margin, lift, _chip_h)
			_place_full(_options, margin, lift + _chip_h, _chip_h)
	elif _compact:
		# One row: options under the left thumb, modes under the right.
		_place(_options, not _mirror, margin, lift, _row_h)
		_place(_modes, _mirror, margin, lift, _row_h)
	elif not _mirror and _fold_room() > 0.0 and natural_width(_modes) <= _fold_room() - margin:
		# The open Fold: the modes on one line left of the speed buttons, the
		# options on one line (or wrapped) right above them. Two rows in all.
		var room: float = _fold_room()
		_place_full(_modes, margin, lift, _row_h)
		_modes.offset_right = room - size.x
		var options_h: float = maxf(_row_h, wrapped_height(_options, room - margin))
		_place_full(_options, margin, lift + _row_h + gap, options_h)
		_options.offset_right = room - size.x
	else:
		var on_left: bool = not _mirror
		_place(_modes, on_left, margin, lift, _row_h)
		# The modes may wrap to two lines in half the width (the open Fold is 829 dp
		# wide): the options sit above the whole of them.
		var modes_h: float = maxf(_row_h, wrapped_height(_modes, size.x * 0.5 - margin * 1.5))
		_place(_options, on_left, margin, lift + modes_h + gap, _row_h)


## The width the rows may have on the open Fold, from the left edge to the speed
## buttons, or 0 when there are none (another shape, or not built yet).
func _fold_room() -> float:
	if _speed == null or not is_instance_valid(_speed) or not _speed.is_visible_in_tree() or size.x <= 1.0:
		return 0.0
	var edge: float = _speed.get_global_rect().position.x - get_global_rect().position.x - UiScale.dp(6.0)
	return maxf(0.0, edge)


## How wide a row of chips is on one line: each visible chip as wide as it needs,
## and the gaps. 0 when none shows.
func natural_width(row: HFlowContainer) -> float:
	var h_sep: float = float(row.get_theme_constant(&"h_separation"))
	var total: float = 0.0
	var count: int = 0
	for c: Node in row.get_children():
		var chip: Control = c as Control
		if chip == null or not chip.visible:
			continue
		total += chip.get_combined_minimum_size().x
		count += 1
	return total + h_sep * maxi(0, count - 1) if count > 0 else 0.0


## How tall a row of chips is when it wraps in this much width: each visible
## chip as wide and tall as it needs, a line full when the next one does not fit.
func wrapped_height(row: HFlowContainer, width: float) -> float:
	var h_sep: float = float(row.get_theme_constant(&"h_separation"))
	var v_sep: float = float(row.get_theme_constant(&"v_separation"))
	var x: float = 0.0
	var line_h: float = 0.0
	var total: float = 0.0
	var any: bool = false
	for c: Node in row.get_children():
		var chip: Control = c as Control
		if chip == null or not chip.visible:
			continue
		var need: Vector2 = chip.get_combined_minimum_size()
		if any and x + h_sep + need.x > width:
			total += line_h + v_sep
			x = 0.0
			line_h = 0.0
			any = false
		x += (h_sep if any else 0.0) + need.x
		line_h = maxf(line_h, need.y)
		any = true
	return total + line_h


## The top of the tool bar on screen, or -1 before it has a size.
func _bar_top() -> float:
	if _bar == null or not is_instance_valid(_bar):
		return -1.0
	return _bar.low_top(get_global_rect())


func _row() -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	return row


## Anchors a row to the whole width of the screen's bottom, lift above the bottom.
func _place_full(row: HFlowContainer, margin: float, lift: float, row_h: float) -> void:
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.offset_left = margin
	row.offset_right = -margin
	row.alignment = FlowContainer.ALIGNMENT_BEGIN if not _mirror else FlowContainer.ALIGNMENT_END
	row.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_INHERIT
	row.offset_bottom = -margin - lift
	row.offset_top = -margin - lift - row_h
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN


## Anchors a row to one half of the screen's bottom, lift above the bottom.
func _place(row: HFlowContainer, left: bool, margin: float, lift: float, row_h: float) -> void:
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	if left:
		row.anchor_left = 0.0
		row.anchor_right = 0.5
		row.offset_left = margin
		row.offset_right = -margin * 0.5
		row.alignment = FlowContainer.ALIGNMENT_BEGIN
	else:
		row.anchor_left = 0.5
		row.anchor_right = 1.0
		row.offset_left = margin * 0.5
		row.offset_right = -margin
		row.alignment = FlowContainer.ALIGNMENT_END
	row.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_INHERIT
	row.offset_bottom = -margin - lift
	row.offset_top = -margin - lift - row_h
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN


## Starts showing a Land tool, or stops with null.
func bind(land_tool: LandTool) -> void:
	if tool != null and tool.changed.is_connected(_show):
		tool.changed.disconnect(_show)
	tool = land_tool
	visible = tool != null
	if tool != null:
		tool.changed.connect(_show)
	_show()


func _pick_mode(i: int) -> void:
	if tool != null:
		tool.set_mode(i as LandTool.Mode)


func _pick_surface(i: int) -> void:
	if tool != null:
		tool.set_surface(i)


func _show() -> void:
	if size_button == null:
		return
	var m: int = tool.mode if tool != null else LandTool.Mode.RAISE
	for i: int in mode_buttons.size():
		mode_buttons[i].active = i == m
	var lifts: bool = m == LandTool.Mode.RAISE or m == LandTool.Mode.WATER
	var picks: bool = m != LandTool.Mode.BUY
	var paints: bool = m == LandTool.Mode.PAINT
	for i: int in surface_buttons.size():
		surface_buttons[i].visible = paints
		surface_buttons[i].active = tool != null and tool.surface == i
	size_button.visible = picks
	var n: int = tool.size if tool != null else 3
	size_button.label = "%d by %d" % [n, n]
	step_button.visible = m == LandTool.Mode.RAISE
	step_button.label = "%d m" % (tool.step_m if tool != null else 1)
	step_button.active = tool != null and tool.step_m == 2
	down_button.visible = lifts
	up_button.visible = lifts
	var none: bool = tool == null or tool.selection.size.x <= 0
	for b: UiButton in [down_button, up_button]:
		b.disabled = none
		b.reason = "Pick some land first: tap it or drag across it."
		b.badge = &"no" if none else &""
	_options.visible = picks
	# The chips that show changed the rows' widths.
	_lay_out()
