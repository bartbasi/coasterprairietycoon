# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiInfoPanel
extends PanelContainer
## The frame every info panel shares (UX 8.1): a title bar with the icon, the
## name, Locate and Close, tabs under it, and a scrolling page. A panel is
## built once. `refresh()` only sets text and values, so a button being held
## is never freed under the finger.

signal close_requested
signal locate_requested
## A line for the message area.
signal message(text: String, good: bool)
## Ask the park screen to do something: "gates", "edit_track", "demolish_ride".
signal request(what: String, id: int)
## A dialog the panel wants shown above everything. The park screen adds it.
signal layer_requested(layer: Control)

## Space between a page's right edge and the scroll bar, in dp.
const PAGE_GAP_DP: float = 12.0

var kind: String = ""
var object_id: int = 0
var park: Park
var tools: ToolHost

## The Follow switch of a guest or staff panel (UX 3.2): the camera keeps the
## person in the middle half of the view until the player pans, the panel
## closes or the person is gone.
var follow_button: UiButton
var _following: bool = false

var title_label: Label
var title_icon: UiIconView
## Cash, shown under the title while the HUD's cash is covered by the panel.
var cash_label: Label
var _cash_text: String = ""
var pages: Array[VBoxContainer] = []
var tab_buttons: Array[UiButton] = []
var _tab_row: HBoxContainer
var _locate: UiButton
## The tab row scrolls sideways when the words do not fit (five tabs, or big text).
var _tab_scroll: ScrollContainer
## The scrolling page.
var _scroller: ScrollContainer
var _page_box: VBoxContainer
var _current: int = 0
var _body: VBoxContainer
## A row pinned under the scrolling page (pin_footer).
var _footer: VBoxContainer


func _init(panel_kind: String = "", id: int = 0, shown_park: Park = null, tool_host: ToolHost = null, icon_name: StringName = &"") -> void:
	kind = panel_kind
	object_id = id
	park = shown_park
	tools = tool_host
	add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.PAPER, 6.0, Color(0, 0, 0, 0), 20.0))
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body = UiKit.vbox(4.0)
	add_child(_body)
	var bar: HBoxContainer = UiKit.hbox(4.0)
	bar.custom_minimum_size.y = UiScale.dp(56.0)
	title_icon = UiIconView.new(icon_name, 32.0)
	bar.add_child(title_icon)
	var title_box: VBoxContainer = UiKit.vbox(0.0)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_label = UiKit.label("", 18.0, UiPal.INK, true, false)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Two lines at large text. A very long name still ends in "..." after them.
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.custom_minimum_size.x = UiScale.dp(40.0)
	title_label.max_lines_visible = 2
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_box.add_child(title_label)
	cash_label = UiKit.label("", 13.0, UiPal.INK, false, false)
	cash_label.visible = false
	title_box.add_child(cash_label)
	bar.add_child(title_box)
	_locate = UiKit.button("", UiButton.Look.NORMAL, &"locate", 48.0, 48.0)
	_locate.tooltip_text = "Locate"
	_locate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_locate.pressed.connect(func() -> void: locate_requested.emit())
	bar.add_child(_locate)
	var close: UiButton = UiKit.button("", UiButton.Look.NORMAL, &"close", 48.0, 48.0)
	close.tooltip_text = "Close"
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: close_requested.emit())
	bar.add_child(close)
	_body.add_child(bar)
	_tab_scroll = UiKit.scroll(true)
	_tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_tab_scroll.visible = false
	_body.add_child(_tab_scroll)
	_tab_row = UiKit.hbox(2.0)
	_tab_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_scroll.add_child(_tab_row)
	var scroller: ScrollContainer = UiKit.scroll()
	_scroller = scroller
	_body.add_child(scroller)
	_page_box = UiKit.vbox(0.0)
	_page_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A gap on the right keeps the numbers off the panel edge and the scroll bar.
	var gap: MarginContainer = MarginContainer.new()
	gap.name = &"PageGap"
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.add_theme_constant_override(&"margin_right", roundi(UiScale.dp(PAGE_GAP_DP)))
	gap.add_child(_page_box)
	scroller.add_child(gap)
	_footer = UiKit.vbox(0.0)
	_footer.visible = false
	_body.add_child(_footer)


## Shows the cash line under the title, or hides it with an empty text.
func set_cash(text: String) -> void:
	if cash_label == null:
		return
	_cash_text = text
	cash_label.text = "Park cash %s" % text if not text.is_empty() else ""
	cash_label.visible = not text.is_empty() and not footer_pinned()


## Adds a tab and returns its page. A panel with one tab shows no tab row.
func add_tab(title_text: String) -> VBoxContainer:
	var page: VBoxContainer = UiKit.vbox(8.0)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.visible = pages.is_empty()
	_page_box.add_child(page)
	var index: int = pages.size()
	pages.append(page)
	var tab: UiButton = UiKit.button(title_text, UiButton.Look.CHIP, &"", 72.0, 48.0)
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.active = index == 0
	tab.pressed.connect(select_tab.bind(index))
	tab_buttons.append(tab)
	_tab_row.add_child(tab)
	_tab_scroll.visible = pages.size() > 1 and not footer_pinned()
	# Large text wraps the title, so the header gives the Locate button's room to
	# the words and the button sits at the start of the tab row.
	if pages.size() > 1 and UiScale.text_scale > 1.3 and _locate.get_parent() != _tab_row:
		_locate.reparent(_tab_row, false)
		_tab_row.move_child(_locate, 0)
		_locate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return page


func select_tab(index: int) -> void:
	_current = clampi(index, 0, pages.size() - 1)
	for i: int in pages.size():
		pages[i].visible = i == _current
		tab_buttons[i].active = i == _current
	refresh()
	_reveal_tab(_current)


## Scrolls the tab row so the chosen tab shows whole, once the row has its size.
func _reveal_tab(index: int) -> void:
	if not is_inside_tree() or index < 0 or index >= tab_buttons.size():
		return
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_inside_tree() or index >= tab_buttons.size():
		return
	_tab_scroll.ensure_control_visible(tab_buttons[index])


## Pins a row (Cancel and Done of a picker) under the page, outside the
## scrolling, and takes the tab row away while it is there so the page gets
## the room. The panel keeps one pinned row at a time.
func pin_footer(row: Control) -> void:
	unpin_footer()
	_footer.add_child(row)
	_footer.visible = true
	_tab_scroll.visible = false
	# The cash line is not needed while Cancel and Done are up. The room goes to the colors.
	if cash_label != null:
		cash_label.visible = false


## Takes the pinned row away (the owner frees it) and brings the tabs back.
func unpin_footer() -> void:
	for old: Node in _footer.get_children():
		_footer.remove_child(old)
	_footer.visible = false
	_tab_scroll.visible = pages.size() > 1
	if cash_label != null:
		cash_label.visible = not _cash_text.is_empty()


func footer_pinned() -> bool:
	return _footer != null and _footer.visible


func current_tab() -> int:
	return _current


## How far the page is scrolled, in pixels.
func scroll_place() -> int:
	return _scroller.scroll_vertical if _scroller != null else 0


## Scrolls the page back to where an earlier panel for the same thing was. A
## page has its size only after a frame or two, so this tries again until it
## has reached the place or the page is too short for it.
func restore_scroll(place: int) -> void:
	if place <= 0 or _scroller == null:
		return
	if not is_inside_tree():
		_scroller.scroll_vertical = place
		return
	for i: int in 4:
		await get_tree().process_frame
		if not is_instance_valid(self) or not is_inside_tree():
			return
		_scroller.scroll_vertical = place
		if _scroller.scroll_vertical == place:
			return


## A row with a name on the left and a value on the right. Returns the value label.
func value_row(page: Control, name_text: String) -> Label:
	var row: HBoxContainer = UiKit.hbox(8.0)
	var left: Label = UiKit.label(name_text, 14.0, UiPal.SOFT)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var right: Label = UiKit.label("", 14.0, UiPal.INK, true)
	right.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.autowrap_mode = TextServer.AUTOWRAP_OFF
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.custom_minimum_size.x = UiScale.dp(90.0)
	row.add_child(right)
	page.add_child(row)
	return right


## A bar with a number and a word. Returns {"bar": UiBar, "text": Label}.
func bar_row(page: Control, name_text: String) -> Dictionary:
	var row: HBoxContainer = UiKit.hbox(8.0)
	var left: Label = UiKit.label(name_text, 14.0, UiPal.SOFT)
	# The label is as wide as its longest word at this text size, so a word never breaks
	# in the middle; the bar takes what is left.
	var longest: float = 0.0
	for word: String in name_text.split(" ", false):
		longest = maxf(longest, UiFont.regular().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(14.0)).x)
	left.custom_minimum_size.x = maxf(UiScale.dp(78.0), ceilf(longest) + UiScale.dp(2.0))
	left.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(left)
	var bar: UiBar = UiBar.new(14.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var text: Label = UiKit.label("", 14.0, UiPal.INK, true, false)
	text.custom_minimum_size.x = UiScale.dp(88.0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(text)
	page.add_child(row)
	return {"bar": bar, "text": text}


func say(text: String, good: bool = false) -> void:
	message.emit(text, good)


## Sends a command and tells the player in words when it is refused.
func run(command: Dictionary) -> bool:
	if park == null:
		return false
	var outcome: CommandResult = park.execute(command)
	if not outcome.ok:
		say(UiText.result(park, outcome))
	return outcome.ok


## Adds the Follow switch to a page. Only panels of a person use it.
func add_follow(page: Control) -> void:
	follow_button = UiKit.button("Follow: off", UiButton.Look.CHIP, &"locate", 120.0, 48.0)
	follow_button.name = &"Follow"
	follow_button.inline = true
	follow_button.tick = true
	follow_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	follow_button.pressed.connect(toggle_follow)
	page.add_child(follow_button)


func is_following() -> bool:
	return _following


func toggle_follow() -> void:
	if tools == null:
		return
	if _following:
		stop_follow()
		return
	_following = true
	tools.follow_to(position_in_world(), true)
	_show_follow()


## A panel made again while the camera follows the person: it says so and the
## camera goes on following.
func resume_follow() -> void:
	if follow_button == null or tools == null or not is_instance_valid(tools):
		return
	_following = true
	tools.follow = true
	_show_follow()


func stop_follow() -> void:
	if not _following:
		return
	_following = false
	if tools != null and is_instance_valid(tools):
		tools.follow = false
	_show_follow()


func _show_follow() -> void:
	if follow_button == null:
		return
	follow_button.active = _following
	follow_button.label = "Follow: on" if _following else "Follow: off"
	follow_button.tooltip_text = "Follow, on. Drag the map to stop." if _following else "Follow, off"


## While following, the camera keeps the person near the middle of the view.
## A pan turns the tool host's follow off, and then the switch goes off too.
func _process(_delta: float) -> void:
	if not _following:
		return
	if tools == null or not tools.follow or gone():
		_following = false
		_show_follow()
		return
	tools.keep_in_view(position_in_world())


func _exit_tree() -> void:
	if _following and tools != null and is_instance_valid(tools):
		tools.follow = false


## True when what the panel shows no longer exists.
func gone() -> bool:
	return true


## World position for Locate, or Vector3.ZERO.
func position_in_world() -> Vector3:
	return Vector3.ZERO


func refresh() -> void:
	pass
