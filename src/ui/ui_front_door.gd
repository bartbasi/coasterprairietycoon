# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiFrontDoor
extends Control
## The front door (playbook 6.1): the name in big letters over a bright, moving
## picture of the fair, Play, Info, About, a Settings gear at the top right and
## Buy me a coffee at the bottom. It changes nothing. Every button works from
## the first frame.

signal play_pressed
signal info_pressed
signal about_pressed
signal settings_pressed

var play_button: UiButton
var info_button: UiButton
var about_button: UiButton
var settings_button: UiButton
var coffee_button: UiButton
var title: UiFrontTitle
## The moving picture behind it all.
var art: UiFrontArt

var _layers: Control
var _column: BoxContainer
var _side: bool = false
## On a tall, nearly square screen the hinge band crosses the middle (UX 2.6):
## the name is above it and the buttons start under it.
var _hinge: bool = false


func _init(side_by_side: bool = false) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	art = UiFrontArt.new()
	add_child(art)
	var frame: MarginContainer = MarginContainer.new()
	frame.name = "Frame"
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	_layers = Control.new()
	_layers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_layers)
	title = UiFrontTitle.new(AppInfo.name(), 72.0)
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play_button = _wide("Play", UiButton.Look.PRIMARY, 240.0, 64.0)
	play_button.font_sp = 22.0
	play_button.icon = &"play"
	play_button.inline = true
	play_button.center_content = true
	play_button.pressed.connect(func() -> void: play_pressed.emit())
	info_button = _wide("Info", UiButton.Look.NORMAL, 240.0, 56.0)
	info_button.tone = &"white"
	info_button.icon = &"info"
	info_button.inline = true
	info_button.center_content = true
	info_button.pressed.connect(func() -> void: info_pressed.emit())
	about_button = _wide("About", UiButton.Look.NORMAL, 240.0, 56.0)
	about_button.tone = &"white"
	about_button.icon = &"star"
	about_button.inline = true
	about_button.center_content = true
	about_button.pressed.connect(func() -> void: about_pressed.emit())
	# The picture keeps its big rides out from behind the buttons, and the sky
	# behind the name calm.
	for c: Control in [play_button, info_button, about_button, title]:
		c.item_rect_changed.connect(_send_keep_clear)
	_arrange(side_by_side)
	var bottom: VBoxContainer = UiKit.vbox(0.0)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layers.add_child(bottom)
	coffee_button = UiKit.button("Buy me a coffee", UiButton.Look.QUIET, &"cup", 168.0, 48.0)
	coffee_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coffee_button.inline = true
	coffee_button.pressed.connect(Links.open_coffee)
	bottom.add_child(coffee_button)
	settings_button = UiKit.button("", UiButton.Look.NORMAL, &"gear", 48.0, 48.0)
	settings_button.tone = &"white"
	settings_button.tooltip_text = "Settings"
	settings_button.pressed.connect(func() -> void: settings_pressed.emit())
	_layers.add_child(settings_button)
	settings_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	settings_button.offset_left = -UiScale.dp(48.0)
	settings_button.offset_right = 0.0
	settings_button.offset_top = 0.0
	settings_button.offset_bottom = UiScale.dp(48.0)


## Lays the name and buttons side by side when the screen is short (under
## 560 dp), stacked otherwise. Called when the size changes.
func fit_height(height_dp: float, hinge: bool = false) -> void:
	var short: bool = height_dp < 560.0
	if short != _side or (hinge and not short) != _hinge:
		_arrange(short, hinge)
	title.max_width_dp = _title_limit()


## True when the name and the buttons sit side by side (a short screen).
func is_side_by_side() -> bool:
	return _side


## Puts the name and the buttons in a column, or side by side on a short
## screen. Called again when the screen changes shape (a Fold opened or
## closed), keeping the same buttons.
func _arrange(side_by_side: bool, hinge: bool = false) -> void:
	_side = side_by_side
	_hinge = hinge and not side_by_side
	for c: Control in [title, play_button, info_button, about_button]:
		if c.get_parent() != null:
			c.get_parent().remove_child(c)
	if _column != null:
		_column.queue_free()
		_layers.remove_child(_column)
	var column: BoxContainer = HBoxContainer.new() if side_by_side else VBoxContainer.new()
	column.add_theme_constant_override(&"separation", roundi(UiScale.dp(10.0)))
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layers.add_child(column)
	_layers.move_child(column, 0)
	_column = column
	# Stacked, both halves are the column itself. Boxes made and then not used
	# would stay in memory for good.
	var left: BoxContainer = column
	var right: BoxContainer = column
	if side_by_side:
		left = UiKit.vbox(10.0)
		right = UiKit.vbox(10.0)
		right.alignment = BoxContainer.ALIGNMENT_CENTER
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(left)
		column.add_child(right)
		# The name sits up in the sky, clear of the wheel.
		left.alignment = BoxContainer.ALIGNMENT_BEGIN
		left.add_child(UiKit.gap(28.0))
		left.add_child(title)
		title.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		title.font_sp = 64.0
	elif _hinge:
		# The name in the sky above the band, Play from under it.
		var band: Vector2 = UiScale.hinge_band(UiScale.size_dp(get_viewport()).y if is_inside_tree() else 690.0)
		column.alignment = BoxContainer.ALIGNMENT_BEGIN
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title.font_sp = 72.0
		var sky: CenterContainer = CenterContainer.new()
		sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky.custom_minimum_size.y = UiScale.dp(band.x - 8.0)
		sky.add_child(title)
		left.add_child(sky)
		left.add_child(UiKit.gap(band.y - band.x + 12.0))
	else:
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title.font_sp = 72.0
		left.add_child(title)
		left.add_child(UiKit.gap(6.0))
	right.add_child(play_button)
	right.add_child(info_button)
	right.add_child(about_button)
	title.max_width_dp = _title_limit()
	title.update_minimum_size()
	title.queue_redraw()


func _wide(text: String, look: int, w_dp: float, h_dp: float) -> UiButton:
	var button: UiButton = UiKit.button(text, look, &"", w_dp, h_dp)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.font_sp = 16.0
	return button


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_ENTER_TREE:
		_fit()
		# A Fold opened or closed: lay the name and buttons out again.
		if is_inside_tree() and size.y > 0.0:
			var screen_dp: Vector2 = UiScale.size_dp(get_viewport())
			fit_height(screen_dp.y, UiScale.has_hinge_band(screen_dp))


## Tells the picture where the three big buttons and the name are, in its own
## space.
func _send_keep_clear() -> void:
	if art == null or not is_inside_tree():
		return
	var origin: Vector2 = art.get_global_rect().position
	var area: Rect2 = Rect2()
	for b: UiButton in [play_button, info_button, about_button]:
		if not b.is_inside_tree():
			return
		var r: Rect2 = b.get_global_rect()
		r.position -= origin
		area = r if area.size == Vector2.ZERO else area.merge(r)
	if area.size != Vector2.ZERO:
		art.keep_clear = [area] as Array[Rect2]
	if title.is_inside_tree():
		var t: Rect2 = title.get_global_rect()
		t.position -= origin
		art.calm = t


func _fit() -> void:
	if not is_inside_tree():
		return
	var frame: MarginContainer = get_node_or_null("Frame") as MarginContainer
	if frame == null:
		return
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	var pad: float = UiScale.dp(8.0)
	frame.add_theme_constant_override(&"margin_left", roundi(safe.position.x + pad))
	frame.add_theme_constant_override(&"margin_top", roundi(safe.position.y + pad))
	frame.add_theme_constant_override(&"margin_right", roundi(size.x - safe.end.x + pad))
	frame.add_theme_constant_override(&"margin_bottom", roundi(size.y - safe.end.y + pad))


## The widest the name may be, in dp: half the screen when the buttons stand beside it, else the
## screen less its sides. A long name breaks into two lines and shrinks to fit (UiFrontTitle).
func _title_limit() -> float:
	var width: float = UiScale.size_dp(get_viewport()).x if is_inside_tree() else 780.0
	return width * 0.5 - 16.0 if _side else width - 48.0
