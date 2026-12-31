# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSetRow
extends ScrollContainer
## The row over the tool strip while a scenery tool is open (UX 5.3): a chip
## that opens the scenery sheet again without closing the tool, the Look
## inside switch, and the pieces of the open item's set as chips (the walls,
## the door, the trim, the roofs) so changing a piece is one tap. It scrolls
## sideways when the room is short, so it takes one row of the map and no more.

signal sheet_requested
signal look_toggled(on: bool)
signal piece_picked(id: String)

var sheet_chip: UiButton
var look_button: UiButton
var piece_chips: Array[UiPieceChip] = []
var _row: HBoxContainer
## What the row shows now, so a refresh that changes nothing does nothing.
var _key: String = ""
var _looking: bool = false
## True when the screen is too short for the pieces: only the two buttons show.
var compact: bool = false


func _init() -> void:
	name = &"SetRow"
	mouse_filter = Control.MOUSE_FILTER_PASS
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	custom_minimum_size = Vector2(UiScale.dp(160.0), UiScale.dp(48.0))
	get_h_scroll_bar().custom_minimum_size.y = UiScale.dp(6.0)
	_row = UiKit.hbox(4.0)
	_row.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_row)


## Fills the row. item_name is the open item; pieces is ToolHost.set_pieces().
## Nothing is rebuilt when nothing changed.
func fill(item_name: String, can_look: bool, looking: bool, pieces: Array[Dictionary], defs: DefLibrary) -> void:
	var parts: PackedStringArray = PackedStringArray([item_name, str(can_look)])
	for piece: Dictionary in pieces:
		parts.append("%s:%s" % [str(piece["id"]), str(piece["current"])])
	var key: String = "|".join(parts)
	if key != _key:
		_key = key
		_build(item_name, can_look, pieces, defs)
	set_looking(looking)


func _build(item_name: String, can_look: bool, pieces: Array[Dictionary], defs: DefLibrary) -> void:
	UiKit.clear(_row)
	piece_chips.clear()
	sheet_chip = UiKit.button("All scenery", UiButton.Look.CHIP, &"scenery", 96.0, 48.0)
	sheet_chip.name = &"SheetChip"
	sheet_chip.inline = true
	sheet_chip.tooltip_text = "Choose other scenery. Now: %s" % item_name
	sheet_chip.pressed.connect(func() -> void: sheet_requested.emit())
	_row.add_child(sheet_chip)
	look_button = UiKit.button("Look inside: off", UiButton.Look.CHIP, &"views", 96.0, 48.0)
	look_button.name = &"LookInside"
	look_button.inline = true
	look_button.tick = true
	look_button.visible = can_look
	look_button.pressed.connect(func() -> void: look_toggled.emit(not _looking))
	_row.add_child(look_button)
	for piece: Dictionary in pieces:
		var chip: UiPieceChip = UiPieceChip.new(piece, defs)
		var id: String = str(piece["id"])
		chip.pressed.connect(func() -> void: piece_picked.emit(id))
		chip.visible = not compact
		_row.add_child(chip)
		piece_chips.append(chip)
		if bool(piece["current"]):
			_show.call_deferred(chip)


## Hides the piece chips on a short screen with large text; the sheet chip still
## opens the whole set. The row takes one row of buttons and no more.
func set_compact(on: bool) -> void:
	compact = on
	for chip: UiPieceChip in piece_chips:
		chip.visible = not on
	reset_size()


## The switch's words and fill say the state: filled, a check mark and "on".
func set_looking(on: bool) -> void:
	_looking = on
	if look_button == null:
		return
	look_button.active = on
	look_button.label = "Look inside: on" if on else "Look inside: off"
	look_button.tooltip_text = "Look inside, on" if on else "Look inside, off"


func _show(chip: Control) -> void:
	if is_instance_valid(chip) and is_inside_tree():
		ensure_control_visible(chip)
