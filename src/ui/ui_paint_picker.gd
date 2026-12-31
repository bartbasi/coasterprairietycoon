# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPaintPicker
extends VBoxContainer
## The look picker: a chip for each slot with its name and its present color,
## a grid of the 24 palette colors (48 dp each) with the chosen one ticked and
## its name written out, Own color, a row of ready sets and Surprise me. It
## knows nothing of the park: it holds four ints and says when they change.
## The owner shows each change in the park at once and keeps or drops the lot
## when Done or Cancel is tapped (UiPaintSession).

## The colors changed: all four ints.
signal changed(paint: PackedInt32Array)
## Done (keep true) or Cancel (keep false) was tapped.
signal finished(keep: bool)
## "Use for all" was tapped. The owner paints every thing of the kind.
signal all_requested

var slot_names: PackedStringArray = PackedStringArray()
var paint: PackedInt32Array = PaintPalette.default_paint()
var slot: int = 0
var done_button: UiButton
var cancel_button: UiButton
var own_button: UiButton
var surprise_button: UiButton
var all_button: UiButton
## Cancel and Done. In a panel they sit apart: the owner pins this row to the
## bottom so it never scrolls away (footer_apart). Else it is the picker's top row.
var footer: BoxContainer
var footer_apart: bool = false
var slot_chips: Array[UiPaintChip] = []
var _chip_scroll: ScrollContainer
var swatches: Array[UiColorSwatch] = []
var set_chips: Array[UiPaintChip] = []
var theme_chips: Array[UiButton] = []
var theme_key: String = UiPaintSets.DEFAULT_THEME
var _sets_flow: HFlowContainer
var chosen_label: Label
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## all_text is the words of the Use for all button, empty to leave it out.
func _init(names: PackedStringArray = PackedStringArray(), start: PackedInt32Array = PackedInt32Array(), all_text: String = "", theme_id: String = "", apart: bool = false) -> void:
	footer_apart = apart
	if UiPaintSets.theme_ids().has(theme_id):
		theme_key = theme_id
	add_theme_constant_override(&"separation", roundi(UiScale.dp(8.0)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Five swatches in a row at least, so a tray with no width of its own is not one column.
	custom_minimum_size.x = UiScale.dp(268.0)
	_rng.randomize()
	slot_names = names.slice(0, PaintPalette.SLOTS)
	if slot_names.is_empty():
		slot_names = PackedStringArray(["Color"])
	for i: int in mini(start.size(), PaintPalette.SLOTS):
		paint[i] = start[i] if PaintPalette.valid(start[i]) else PaintPalette.NONE
	for i: int in PaintPalette.SLOTS:
		if i >= slot_names.size():
			paint[i] = PaintPalette.NONE
	_build(all_text)
	_show_choice()


func _build(all_text: String) -> void:
	# Side by side at every text size: the row is pinned and the colors need the height.
	var top: BoxContainer = UiKit.hbox(8.0)
	cancel_button = UiKit.button("Cancel", UiButton.Look.NORMAL, &"", 96.0, 56.0)
	cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_button.pressed.connect(func() -> void: finished.emit(false))
	top.add_child(cancel_button)
	done_button = UiKit.primary("Done")
	done_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_button.pressed.connect(func() -> void: finished.emit(true))
	top.add_child(done_button)
	footer = top
	if not footer_apart:
		add_child(top)
	# One chip for each slot, in one row that scrolls sideways.
	_chip_scroll = UiKit.scroll(true)
	_chip_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chip_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var chips: HBoxContainer = UiKit.hbox(6.0)
	for i: int in slot_names.size():
		var none: Array[Color] = [Color(0, 0, 0, 0)]
		var chip: UiPaintChip = UiPaintChip.new(slot_names[i], "", none)
		chip.slim = true
		chip.pressed.connect(select_slot.bind(i))
		slot_chips.append(chip)
		chips.add_child(chip)
	_chip_scroll.add_child(chips)
	add_child(_chip_scroll)
	chosen_label = UiKit.label("", 14.0 if footer_apart else 15.0, UiPal.INK, true)
	add_child(chosen_label)
	var grid: HFlowContainer = _flow(4.0)
	for i: int in PaintPalette.count():
		var swatch: UiColorSwatch = UiColorSwatch.new(i)
		swatch.pressed.connect(pick.bind(i))
		swatches.append(swatch)
		grid.add_child(swatch)
	add_child(grid)
	own_button = UiKit.button("Own color", UiButton.Look.NORMAL, &"", 120.0, 48.0)
	own_button.pressed.connect(pick.bind(PaintPalette.NONE))
	var row: HFlowContainer = _flow(6.0)
	row.add_child(own_button)
	add_child(row)
	add_child(UiKit.label("Ready sets", 14.0, UiPal.SOFT))
	var themes: ScrollContainer = UiKit.scroll(true)
	themes.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	themes.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var theme_row: HBoxContainer = UiKit.hbox(6.0)
	for id: String in UiPaintSets.theme_ids():
		var theme_chip: UiButton = UiKit.button(UiPaintSets.theme_name(id), UiButton.Look.CHIP, &"", 72.0, 48.0)
		theme_chip.pressed.connect(show_theme.bind(id))
		theme_chips.append(theme_chip)
		theme_row.add_child(theme_chip)
	themes.add_child(theme_row)
	add_child(themes)
	_sets_flow = _flow(6.0)
	add_child(_sets_flow)
	show_theme(theme_key)
	var more: BoxContainer = UiKit.button_row(8.0)
	surprise_button = UiKit.button("Surprise me", UiButton.Look.NORMAL, &"star", 140.0, 56.0)
	surprise_button.pressed.connect(surprise)
	more.add_child(surprise_button)
	add_child(more)
	all_button = UiKit.button(all_text, UiButton.Look.NORMAL, &"land_paint", 160.0, 56.0)
	all_button.visible = not all_text.is_empty()
	UiKit.fit_wrapped(all_button, UiScale.dp(260.0))
	all_button.pressed.connect(func() -> void: all_requested.emit())
	add_child(all_button)


func _flow(sep_dp: float) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(sep_dp)))
	flow.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(sep_dp)))
	return flow


## Shows the four ready sets of a theme.
func show_theme(id: String) -> void:
	if not UiPaintSets.theme_ids().has(id):
		return
	theme_key = id
	var ids: PackedStringArray = UiPaintSets.theme_ids()
	for i: int in theme_chips.size():
		theme_chips[i].active = ids[i] == theme_key
	for old: Node in _sets_flow.get_children():
		_sets_flow.remove_child(old)
		old.queue_free()
	set_chips.clear()
	for row: Dictionary in UiPaintSets.ready(slot_names.size(), theme_key):
		var set_paint: PackedInt32Array = row["paint"]
		var colors: Array[Color] = []
		for s: int in slot_names.size():
			colors.append(PaintPalette.color_of(set_paint[s]))
		var chip: UiPaintChip = UiPaintChip.new(str(row["name"]), "", colors, true)
		chip.pressed.connect(use_set.bind(set_paint))
		set_chips.append(chip)
		_sets_flow.add_child(chip)


## Makes this slot the one the grid paints.
func select_slot(index: int) -> void:
	slot = clampi(index, 0, slot_names.size() - 1)
	_show_choice()
	if _chip_scroll != null and slot < slot_chips.size() and slot_chips[slot].is_inside_tree():
		_chip_scroll.ensure_control_visible.call_deferred(slot_chips[slot])


## Paints the chosen slot with a palette color, or -1 for the thing's own.
func pick(index: int) -> void:
	if not PaintPalette.valid(index):
		return
	paint[slot] = index
	_show_choice()
	changed.emit(paint.duplicate())


## Paints every slot from a set. A slot the set does not name stays as it is.
func use_set(set_paint: PackedInt32Array) -> void:
	for i: int in slot_names.size():
		paint[i] = set_paint[i]
	_show_choice()
	changed.emit(paint.duplicate())


## A fresh set that goes well together, not the one on screen.
func surprise() -> void:
	use_set(UiPaintSets.surprise(slot_names.size(), paint, _rng))


## Sets what the picker shows without sending a change (an undo from outside).
func show_paint(now: PackedInt32Array) -> void:
	for i: int in slot_names.size():
		paint[i] = now[i] if i < now.size() and PaintPalette.valid(now[i]) else PaintPalette.NONE
	_show_choice()


func color_name(index: int) -> String:
	return PaintPalette.name_of(index) if index != PaintPalette.NONE else "Own color"


## Redraws the chips, ticks and the written name from the four ints.
func _show_choice() -> void:
	for i: int in slot_chips.size():
		var chip: UiPaintChip = slot_chips[i]
		var now: Array[Color] = [PaintPalette.color_of(paint[i])]
		chip.dots = now
		chip.set_words(slot_names[i], "")
		chip.detail = color_name(paint[i])
		chip.selected = i == slot
	for i: int in swatches.size():
		swatches[i].chosen = paint[slot] == i
	own_button.active = paint[slot] == PaintPalette.NONE
	own_button.tick = true
	var mark: String = ""
	if paint[slot] != PaintPalette.NONE:
		mark = ". Brightness %d of 5" % PaintPalette.brightness_of(paint[slot])
	chosen_label.text = "%s: %s%s" % [slot_names[slot], color_name(paint[slot]), mark]
