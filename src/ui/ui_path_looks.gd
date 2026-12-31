# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPathLooks
extends ScrollContainer
## The row of path looks in the path strip: the chosen look's name and price,
## then a swatch for each look. It scrolls sideways when the room is short, so
## it never takes more of the map than the one row it sits in.

signal picked(id: String)

var swatches: Array[UiLookSwatch] = []
var name_label: Label
var _name_plate: PanelContainer
var _styles: Array[Dictionary] = []
var _row: HBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	custom_minimum_size = Vector2(UiScale.dp(160.0), UiScale.dp(48.0))
	# A thin bar: it shows there is more to the right and adds little height.
	get_h_scroll_bar().custom_minimum_size.y = UiScale.dp(6.0)
	_row = UiKit.hbox(4.0)
	_row.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_row)


## Fills the row from ToolHost.path_styles(). current is the chosen id.
func fill(styles: Array[Dictionary], current: String) -> void:
	_styles = styles
	UiKit.clear(_row)
	swatches.clear()
	# The name sits on a plate, so it reads over any ground by day or night.
	_name_plate = PanelContainer.new()
	_name_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_name_plate.add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.PAPER, 6.0, Color(0, 0, 0, 0), 12.0, false))
	name_label = UiKit.label("", 13.0, UiPal.INK, true, false)
	_name_plate.add_child(name_label)
	_row.add_child(_name_plate)
	for style: Dictionary in styles:
		var id: String = str(style["id"])
		var swatch: UiLookSwatch = UiLookSwatch.new(id, _words(style, true))
		swatch.pressed.connect(func() -> void: picked.emit(id))
		_row.add_child(swatch)
		swatches.append(swatch)
	select(current)


## Marks the chosen look and shows its name.
func select(current: String) -> void:
	for i: int in swatches.size():
		swatches[i].chosen = swatches[i].style_id == current
		if swatches[i].chosen:
			name_label.text = "%s " % _words(_styles[i])
			# Keep the chosen one in view.
			_show.call_deferred(swatches[i])


func _show(swatch: Control) -> void:
	if is_instance_valid(swatch) and is_inside_tree():
		ensure_control_visible(swatch)


static func _words(style: Dictionary, long: bool = false) -> String:
	var price: int = int(style.get("price", -1))
	if price < 0:
		return str(style["name"])
	return "%s, %s%s" % [str(style["name"]), UiKit.money(price), " a tile" if long else ""]
