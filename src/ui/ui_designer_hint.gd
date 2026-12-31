# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiDesignerHint
extends Control
## The empty field of the track designer says what to do (UX 11.1): a small
## card with a picture, "Draw your first coaster" and the first steps. It shows
## only while the field has no ride, no tool is open and no window is up, and
## it never takes a tap.

const WIDTH_DP: float = 360.0

var tools: ToolHost
var card: PanelContainer
var title_label: Label
var _words: Label
var _art: UiEmptyArt


func _init(tools_in: ToolHost = null) -> void:
	tools = tools_in
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.PAPER, 12.0, UiPal.EDGE, 16.0, true))
	add_child(card)
	var row: HBoxContainer = UiKit.hbox(12.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	# At the largest text the picture goes, so the words have the room.
	_art = UiEmptyArt.new(UiEmptyArt.COASTER, 96.0, 72.0)
	_art.visible = UiScale.text_scale <= 1.5
	row.add_child(_art)
	var words: VBoxContainer = UiKit.vbox(4.0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	title_label = UiKit.label("Draw your first coaster", 16.0, UiPal.INK, true)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(title_label)
	var text: String = "Tap Build and pick a coaster. Place its station, add track piece by piece, close the circuit and test it."
	if UiScale.text_scale > 1.5:
		text = "Tap Build and pick a coaster."
	_words = UiKit.label(text, 13.0, UiPal.SOFT)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(_words)
	visible = false
	set_process(true)


## True while the field is empty and nothing else is open.
func wanted() -> bool:
	if tools == null or tools.park == null:
		return false
	if not tools.tool_name().is_empty() or not tools.park.rides.ids.is_empty():
		return false
	var screen: UiParkScreen = UiDesignSave.screen_of(self)
	return screen == null or not screen.has_layer()


func _process(_delta: float) -> void:
	var show: bool = wanted()
	if show != visible:
		visible = show
	if show:
		_place()


## Centre of the free view, clear of the HUD's top row and bottom buttons.
func _place() -> void:
	var safe: Rect2 = UiScale.safe_rect(get_viewport()) if is_inside_tree() else Rect2(Vector2.ZERO, size)
	var wide: float = minf(UiScale.dp(WIDTH_DP), safe.size.x - UiScale.dp(120.0))
	card.custom_minimum_size.x = wide
	card.size = Vector2(wide, card.get_combined_minimum_size().y)
	var top: float = safe.position.y + UiScale.dp(76.0)
	var bottom: float = safe.end.y - UiScale.dp(90.0)
	var y: float = top + maxf(0.0, (bottom - top - card.size.y) * 0.5)
	card.position = Vector2(safe.position.x + (safe.size.x - wide) * 0.5, y)
