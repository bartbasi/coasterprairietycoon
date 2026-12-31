# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPieceChip
extends BaseButton
## One piece of a set in the scenery set row (UX 5.3, "The set row"): a small
## picture, the piece's name and under it its price. The chosen piece has a
## thick frame and says "Chosen" in place of the price, so the choice is a
## shape and a word, never color alone. At least 48 dp tall, and taller when
## the text is large.

const PICTURE_DP: float = 40.0
const NAME_MAX_DP: float = 150.0

var piece_id: String = ""
var chosen: bool = false
var name_label: Label
var line_label: Label


## entry is {"id", "name", "price", "current"} from ToolHost.set_pieces(); defs
## draws the small picture from the item's model.
func _init(entry: Dictionary = {}, defs: DefLibrary = null) -> void:
	piece_id = str(entry.get("id", ""))
	chosen = bool(entry.get("current", false))
	var name_text: String = str(entry.get("name", ""))
	var line_text: String = "Chosen" if chosen else UiKit.money(int(entry.get("price", 0)))
	tooltip_text = "%s, chosen" % name_text if chosen else "%s, %s" % [name_text, UiKit.money(int(entry.get("price", 0)))]
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var pad: float = UiScale.dp(6.0)
	var row: HBoxContainer = UiKit.hbox(6.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(pad))
	add_child(row)
	var item: SceneryDef = defs.scenery_item(piece_id) if defs != null else null
	var picture: UiThumbView = UiThumbView.new({"model": item.model if item != null else "", "params": item.model_params if item != null else {},
		"size": Vector3(3.0, 3.0, 3.0), "group": "Scenery", "icon": &"scenery"}, PICTURE_DP)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.custom_minimum_size = Vector2(UiScale.dp(PICTURE_DP), UiScale.dp(PICTURE_DP))
	row.add_child(picture)
	var words: VBoxContainer = UiKit.vbox(0.0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	name_label = UiKit.label(name_text, 12.0, UiPal.INK, true, false)
	# A long name wraps to a second line rather than being cut.
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_label = UiKit.label(line_text, 12.0, UiPal.INK if chosen else UiPal.SOFT, chosen, false)
	words.add_child(name_label)
	words.add_child(line_label)
	row.add_child(words)
	# Size: the picture and the longer of the two lines, and two lines tall.
	var font: Font = UiFont.bold()
	var px: int = UiScale.sp(12.0)
	var text_w: float = maxf(font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, font.get_string_size(line_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var text_room: float = minf(text_w + UiScale.dp(4.0), UiScale.dp(NAME_MAX_DP))
	var width: float = pad * 2.0 + UiScale.dp(PICTURE_DP) + UiScale.dp(6.0) + text_room
	var name_w: float = font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	# Words wrap at spaces, so allow one more line than the plain division says.
	var name_lines: int = 1 if name_w <= text_room else mini(3, ceili(name_w / maxf(1.0, text_room - UiScale.dp(4.0))) + 1)
	name_label.custom_minimum_size.x = text_room
	var height: float = maxf(UiScale.dp(48.0), pad * 2.0 + font.get_height(px) * (name_lines + 1))
	custom_minimum_size = Vector2(maxf(width, UiScale.dp(96.0)), height)


func _draw() -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UiPal.PAPER if not is_pressed() and not is_hovered() else UiPal.PAPER_DIM
	box.border_color = UiPal.INK if chosen else UiPal.EDGE
	box.set_border_width_all(maxi(1, roundi(UiScale.dp(3.0 if chosen else 1.5))))
	box.set_corner_radius_all(roundi(UiScale.dp(12.0)))
	box.anti_aliasing = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), UiPal.INK, false, maxf(1.0, UiScale.dp(1.5)))
