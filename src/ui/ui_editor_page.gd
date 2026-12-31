# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEditorPage
extends Control
## A step's page in the scenario editor (UX 11.2): a title, a Done button and a
## scrolling column of at most 640 dp. It sits under the step rail, so the rail
## stays in reach and a step can be changed without closing the page. It reads
## the editing session and sends editor commands, nothing else.

signal closed

const MAX_WIDTH_DP: float = 640.0

var park: Park
var host: ToolHost
var column: VBoxContainer
var done_button: UiButton
var title_label: Label
var _scroller: ScrollContainer
var _side: MarginContainer


func _init(title_text: String = "", session: Park = null, tool_host: ToolHost = null) -> void:
	park = session
	host = tool_host
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back: ColorRect = ColorRect.new()
	back.color = UiPal.PAPER_DIM
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var holder: MarginContainer = MarginContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right"]:
		holder.add_theme_constant_override("margin_" + edge, roundi(UiScale.dp(12.0)))
	holder.add_theme_constant_override(&"margin_top", roundi(UiScale.dp(4.0)))
	add_child(holder)
	_scroller = UiKit.scroll()
	holder.add_child(_scroller)
	_side = MarginContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroller.add_child(_side)
	column = UiKit.vbox(12.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_child(column)
	# The title and Done are the first row of the list, so they scroll away and
	# leave the height to the list. Done is at the end of the list too.
	var bar: HBoxContainer = UiKit.hbox(8.0)
	bar.custom_minimum_size.y = UiScale.dp(52.0)
	column.add_child(bar)
	title_label = UiKit.title(title_text)
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title_label)
	done_button = UiKit.button("Done", UiButton.Look.PRIMARY, &"check", 96.0, 48.0)
	done_button.inline = true
	done_button.pressed.connect(close)
	bar.add_child(done_button)


func _ready() -> void:
	var last: UiButton = UiKit.button("Done", UiButton.Look.PRIMARY, &"check", 160.0, 56.0)
	last.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	last.pressed.connect(close)
	column.add_child(last)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_ENTER_TREE:
		_fit()


func _fit() -> void:
	var pad: float = UiScale.dp(8.0)
	var side_pad: float = maxf(pad, (size.x - UiScale.dp(MAX_WIDTH_DP)) * 0.5)
	for edge: String in ["left", "right"]:
		_side.add_theme_constant_override("margin_" + edge, roundi(side_pad))
	_side.add_theme_constant_override(&"margin_bottom", roundi(UiScale.dp(24.0)))


## Puts the page in rect (the safe area under the rail).
func place(rect: Rect2) -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = rect.position
	size = rect.size


func close() -> void:
	closed.emit()
	queue_free()


## Runs an editor command and says why when it is refused. True when it worked.
func send(command: Dictionary) -> bool:
	if park == null:
		return false
	var made: CommandResult = park.execute(command)
	if not made.ok and host != null:
		host.notice.emit(UiText.result(park, made), false)
	return made.ok


## A card for one block of settings.
func block(heading_text: String) -> VBoxContainer:
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 12.0)
	var box: VBoxContainer = UiKit.vbox(8.0)
	card.add_child(box)
	if not heading_text.is_empty():
		box.add_child(UiKit.heading(heading_text))
	column.add_child(card)
	return box


## A row of chips for a choice. Each is {"id", "name"}; the one equal to
## current is active. pick is called with the id.
static func chips(options: Array, current: Variant, pick: Callable) -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	for item: Variant in options:
		var option: Dictionary = item
		var chip: UiButton = UiKit.button(str(option["name"]), UiButton.Look.CHIP, &"", 88.0, 48.0)
		chip.active = option["id"] == current
		var id: Variant = option["id"]
		chip.pressed.connect(func() -> void:
			for other: Node in row.get_children():
				(other as UiButton).active = other == chip
			pick.call(id))
		row.add_child(chip)
	return row


## A labelled stepper over a list of values: the value shown nearest to current.
static func ladder(values: PackedInt32Array, current: int, format: Callable, change: Callable) -> UiStepper:
	var stepper: UiStepper = UiStepper.new()
	var at: int = 0
	var best: int = 1 << 40
	for i: int in values.size():
		var gap: int = absi(values[i] - current)
		if gap < best:
			best = gap
			at = i
	stepper.setup(0, values.size() - 1, 1, at, func(i: int) -> String: return str(format.call(values[i])))
	stepper.changed.connect(func(i: int) -> void: change.call(values[i]))
	return stepper


## A name and what it does, with the control on the next line.
static func labelled(box: VBoxContainer, name_text: String, help: String, control: Control) -> void:
	box.add_child(UiKit.label(name_text, 15.0, UiPal.INK, true))
	if not help.is_empty():
		box.add_child(UiKit.label(help, 13.0, UiPal.SOFT))
	box.add_child(control)
