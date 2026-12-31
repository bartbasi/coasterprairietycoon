# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiBuildSheet
extends Control
## The build menu and the scenery menu (UX 4.2, 5.3): tabs with icons across
## the top and a card for each item below. A card shows a picture of the thing
## (drawn from its model, see UiThumbs), its name, one line of facts, and one
## button with the price that starts placing it. A coaster card says New track
## and opens the track builder. On a short screen the cards sit in one row you
## swipe sideways. On a tall screen they wrap in a bottom sheet.

signal picked(kind: String, id: String, tracked: bool)
## A saved design was chosen (UX 5.10): its slot.
signal design_picked(slot: String)
signal closed

## The chip of the ready made coasters, every one of them (UX 4.2).
const READY: String = "Ready made"
## The chip of the player's own saved designs, grouped by ride type.
const DESIGNS: String = "My designs"

var _entries: Array[Dictionary] = []
var _groups: PackedStringArray = PackedStringArray()
var _group: String = ""
var _card: PanelContainer
var _flow: Container
## The tallest the sheet was while cards were still coming: it never shrinks
## when the last one is in.
var _loading_height: float = 0.0
## The Coasters list builds its cards a few a frame through this plan.
var _plan: UiCoasterCards.Plan = UiCoasterCards.Plan.new()
var _chips: HBoxContainer
var _title: String
var _scroller: ScrollContainer
var _shade: ColorRect
var _sheet_mode: bool = false
var _fit_queued: bool = false
var _filled_mode: int = -1
## Gives the design rows (UiDesignWords.rows) when a chip that needs them is opened.
var _designs: Callable = Callable()
var _design_rows_made: bool = false
var _design_rows_kept: Array[Dictionary] = []
## The ready made list shows one ride type only (a coaster card's Ready made
## button), and one heat only (the chips on the list). Empty for all.
var _ready_type: String = ""
var _ready_heat: String = ""
## Cards of the ready made list still to come, a few a frame: {"grid", "row", "wide"}.
var _ready_pending: Array[Dictionary] = []
## Columns taken off the screen, freed a few nodes a frame.
var _graveyard: Array[Node] = []
## The process frame of the last change of the shown column.
var _made_frame: int = -1

## Microseconds the sheets spent building cards in _process since the bench
## last set this to 0 (tests/ui/bench_build.gd reads it).
static var building_us: int = 0

## The chip the player used last, per menu title, so the sheet remembers it.
static var _last: Dictionary[String, String] = {}


## How much of the safe height the bottom sheet may take.
const SHEET_SHARE: float = 0.82

## The ride menu with many rides: a search box, the Calm, Medium and Wild
## filter, and a sort. They show once the menu has more than TOOLS_ABOVE
## entries. Cards are built a few a frame when there are many, and their
## pictures are asked for only when they scroll into view.
const TOOLS_ABOVE: int = 24
const RIDE_GROUPS: PackedStringArray = ["Thrill", "Gentle", "Transport", "Water"]
## "New" puts the rides the player has not seen yet first, so a late ride is not far down a long list.
const SORTS: PackedStringArray = ["Default", "New", "Price", "Thrill", "Size"]
## How many cards come at once when the list is long, and in each frame after.
const CARDS_FIRST: int = 3
const CARDS_NEXT: int = 4
## Ready made cards a frame: each one is heavy.
const READY_NEXT: int = 1
## Time a frame may spend freeing the old column, and the size of a part freed whole.
const SWEEP_BUDGET_US: int = 3000
const NIBBLE_SIZE: int = 12
## The time a frame gives to building cards, in microseconds. The cards then
## need a layout and a draw too, so this is about a third of what a frame may take.
const CARDS_BUDGET_US: int = 3000
const SEARCH_DELAY_S: float = 0.25

var _tools: bool = false
var _tools_scroll: ScrollContainer
var _search: LineEdit
var _heat_row: HBoxContainer
var _heat_chips: Array[UiButton] = []
var _sort_chip: UiButton
var _query: String = ""
var _heat: String = ""
var _sort: String = "Default"
var _query_timer: Timer
## Cards still to build, and how many are in.
var _pending: Array[Dictionary] = []

## The scenery sheet (UX 5.3): kind chips on top, theme chips under them, the
## items picked lately first. The chip and the theme the player used last are
## kept for the session.
var _scenery: bool = false
var _theme: String = ""
var _theme_scroll: ScrollContainer
var _theme_chips: HBoxContainer

var _title_label: Label
var _head: HBoxContainer
var _body: VBoxContainer
var _chip_scroll: ScrollContainer


## Makes a sheet open on this chip when the player has not picked one yet.
static func prefer_group(title: String, group: String) -> void:
	if not _last.has(title):
		_last[title] = group


## Makes the next sheet of this title open on this chip, whatever was open last.
static func open_on(title: String, group: String) -> void:
	_last[title] = group


func title_text() -> String:
	return _title


## Shows one chip of this open sheet.
func show_group(group: String) -> void:
	if _groups.has(group):
		_pick_group(group)


func _init(title_text: String = "Build", entries: Array[Dictionary] = [], order: PackedStringArray = PackedStringArray(), designs: Callable = Callable()) -> void:
	_title = title_text
	_entries = entries
	_tools = title_text == "Build" and entries.size() > TOOLS_ABOVE
	_scenery = title_text == "Scenery" and not entries.is_empty() and entries[0].has("kind_label")
	if _scenery:
		_theme = _last.get(title_text + ":theme", "")
		if not _themes().has(_theme):
			_theme = ""
		_groups = _scenery_groups()
	else:
		_groups = UiCatalog.groups_of(entries, order)
	_designs = designs
	if designs.is_valid():
		# Next to Coasters, where the designs come from, so it is in reach.
		var at: int = 1 if not _groups.is_empty() and _groups[0] == "Coasters" else _groups.size()
		_groups.insert(at, READY)
		_groups.insert(at + 1, DESIGNS)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade = ColorRect.new()
	_shade.color = UiPal.SHADE
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_card = UiKit.card(UiPal.PAPER, 10.0, Color(0, 0, 0, 0), 22.0)
	add_child(_card)
	var body: VBoxContainer = UiKit.vbox(8.0)
	_card.add_child(body)
	var head: HBoxContainer = UiKit.hbox(8.0)
	_title_label = UiKit.label(title_text, 20.0, UiPal.INK, true)
	var title_label: Label = _title_label
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	var close_button: UiButton = UiKit.button("", UiButton.Look.NORMAL, &"close", 48.0, 48.0)
	close_button.tooltip_text = "Close"
	close_button.pressed.connect(close)
	head.add_child(close_button)
	body.add_child(head)
	_head = head
	_body = body
	var chip_scroll: ScrollContainer = UiKit.scroll(true)
	_chip_scroll = chip_scroll
	chip_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chip_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_chips = UiKit.hbox(6.0)
	chip_scroll.add_child(_chips)
	body.add_child(chip_scroll)
	if _tools:
		_make_tools()
		body.add_child(_tools_scroll)
	_theme_scroll = UiKit.scroll(true)
	_theme_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_theme_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_theme_scroll.visible = false
	_theme_chips = UiKit.hbox(6.0)
	_theme_scroll.add_child(_theme_chips)
	body.add_child(_theme_scroll)
	_scroller = UiKit.scroll()
	body.add_child(_scroller)
	_plan.wake = set_process.bind(true)
	_heat = _last.get(_title + ":heat", "")
	_sort = _last.get(_title + ":sort", "Default")
	if not SORTS.has(_sort):
		_sort = "Default"
	_group = _last.get(_title, "")
	if not _groups.has(_group):
		_group = _groups[0] if not _groups.is_empty() else ""
	_fill_chips()
	_tools_state()
	set_process(false)


func _ready() -> void:
	UiRescale.stamp(self)
	_fit()
	_fill_cards()


## The window changed shape while the menu was up: its lengths are scaled to the
## new scale and it is fitted again. The open tab and the scroll place stay.
func relayout() -> void:
	if UiRescale.again(self):
		_fit()


## What the sheet made and never put on the screen is freed with it: the columns
## waiting in the graveyard (off the screen already, so freed at once) and the
## parts made for cards that never came. A sheet freed outside the tree has no
## exit, so this is on the deletion, not on leaving the tree.
func _free_leftovers() -> void:
	_plan.drop()
	for column: Node in _graveyard:
		if is_instance_valid(column):
			column.free()
	_graveyard.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_free_leftovers()
	elif what == NOTIFICATION_RESIZED:
		_fit()


## Small screens: the card fills the safe area. Big screens (taller than
## 560 dp): a bottom sheet as wide as the content wants (up to 880 dp) and as
## tall as its cards need (up to 82% of the height): one full row of cards with
## their price and button, and the top of the next row to show the list goes on.
## The title and the group tabs share one row when the screen is wide enough.
func _fit() -> void:
	if _card == null or not is_inside_tree():
		return
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	var pad: float = UiScale.dp(8.0)
	var was: bool = _sheet_mode
	_sheet_mode = safe.size.y >= UiScale.dp(560.0)
	if was != _sheet_mode and _filled_mode != -1:
		_fill_cards()
	_shade.color = Color(UiPal.SHADE.r, UiPal.SHADE.g, UiPal.SHADE.b, 0.0) if _sheet_mode else UiPal.SHADE
	_chips_up(not _sheet_mode or safe.size.x >= UiScale.dp(700.0))
	if not _sheet_mode:
		_card.modulate.a = 1.0
		_card.position = safe.position + Vector2(pad, pad)
		_card.size = safe.size - Vector2(pad, pad) * 2.0
		if safe.size.x > UiScale.dp(900.0):
			_card.size.x = UiScale.dp(880.0)
			_card.position.x = safe.position.x + (safe.size.x - _card.size.x) * 0.5
		return
	var width: float = minf(safe.size.x - pad * 2.0, UiScale.dp(880.0))
	_card.size.x = width
	_card.position.x = safe.position.x + (safe.size.x - width) * 0.5
	_card.modulate.a = 0.0
	_fit_later()


## On a short screen the chips share the first row with the title and the close
## button, and the cards get the row the chips took.
func _chips_up(up: bool) -> void:
	if _chip_scroll == null or (_chip_scroll.get_parent() == _head) == up:
		return
	_chip_scroll.get_parent().remove_child(_chip_scroll)
	_title_label.size_flags_horizontal = Control.SIZE_FILL if up else Control.SIZE_EXPAND_FILL
	# The title keeps its own width. The chips scroll in what is left, so a
	# big text size never squeezes the title into a column of single letters.
	_title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title_label.custom_minimum_size.x = UiFont.bold().get_string_size(_title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(20.0)).x + UiScale.dp(8.0) if up else 0.0
	if up:
		_chip_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_head.add_child(_chip_scroll)
		_head.move_child(_chip_scroll, 1)
	else:
		_chip_scroll.size_flags_horizontal = Control.SIZE_FILL
		_body.add_child(_chip_scroll)
		_body.move_child(_chip_scroll, 1)


## Height of the sheet: what sits above the cards plus the cards themselves.
## Runs one frame after the layout, when the real widths are known.
func _size_sheet() -> void:
	_fit_queued = false
	if _card == null or not is_inside_tree() or not _sheet_mode:
		return
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	var pad: float = UiScale.dp(8.0)
	var above: float = _scroller.global_position.y - _card.global_position.y
	var chrome: float = above + UiScale.dp(16.0)
	var content: float = _flow.get_combined_minimum_size().y
	var height: float = clampf(chrome + content, UiScale.dp(200.0), safe.size.y * SHEET_SHARE)
	# Cards still coming: a list of many fills the sheet from the start, so it
	# does not grow under the finger. Once they are all in it keeps that height.
	if _has_work():
		height = safe.size.y * SHEET_SHARE if _work_size() > 0 else height
		_loading_height = maxf(_loading_height, height)
	else:
		height = maxf(height, _loading_height)
	# On the open Fold the head row (the title, the chips and Close) stays out of
	# the crease: the sheet reaches up until the whole row is above it.
	var screen_dp: Vector2 = UiScale.size_dp(get_viewport())
	if UiScale.has_hinge_band(screen_dp) and _head != null:
		var band: Vector2 = UiScale.hinge_band(screen_dp.y)
		var top: float = safe.end.y - pad - height
		var head_top: float = top + (_head.global_position.y - _card.global_position.y)
		var head_end: float = head_top + _head.size.y
		if head_end > UiScale.dp(band.x) and head_top < UiScale.dp(band.y):
			var lift: float = head_end - UiScale.dp(band.x) + UiScale.dp(6.0)
			height = minf(height + lift, safe.size.y - pad * 2.0)
	_card.modulate.a = 1.0
	_card.size.y = height
	_card.position.y = safe.end.y - pad - height


## A tap on the park behind a bottom sheet closes it.
func _gui_input(event: InputEvent) -> void:
	if not _sheet_mode:
		return
	var at: Vector2 = Vector2.ZERO
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		at = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		at = (event as InputEventMouseButton).position
	else:
		return
	if not _card.get_rect().has_point(at):
		accept_event()
		close()


func _fill_chips() -> void:
	UiKit.clear(_chips)
	if _scenery:
		_fill_theme_chips()
	for group: String in _groups:
		var icon: StringName = &"book" if group == DESIGNS else (&"coaster" if group == READY else UiCatalog.group_icon(group))
		if _scenery:
			icon = &"undo" if group == UiCatalog.RECENT else &""
		var chip: UiButton = UiKit.button(group, UiButton.Look.CHIP, icon, 64.0, 48.0)
		chip.inline = true
		chip.active = group == _group
		chip.pressed.connect(_pick_group.bind(group))
		_chips.add_child(chip)
	_show_active_chip()


## The chip that is picked scrolls into view whole: the last chips of a long row
## (On walls) stood cut off at the edge.
func _show_active_chip() -> void:
	if _chip_scroll == null or not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(_chip_scroll) or not is_instance_valid(_chips):
		return
	for chip: Node in _chips.get_children():
		if chip is UiButton and (chip as UiButton).active:
			_chip_scroll.ensure_control_visible(chip as Control)
			return


## The themes that have at least one item, General first.
func _themes() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for theme: String in UiCatalog.SCENERY_THEMES:
		for entry: Dictionary in _entries:
			if str(entry.get("theme", "")) == theme:
				out.append(theme)
				break
	return out


## The kind chips this theme has, the items picked lately in front.
func _scenery_groups() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not _recent_entries().is_empty():
		out.append(UiCatalog.RECENT)
	for kind: String in UiCatalog.SCENERY_KINDS:
		for entry: Dictionary in _entries:
			if str(entry.get("kind_label", "")) == kind and str(entry.get("theme", "")) == _theme:
				out.append(kind)
				break
	# The wall items of every theme are one list, whatever theme is picked.
	for entry: Dictionary in _entries:
		if bool(entry.get("face", false)):
			out.append(UiCatalog.ON_WALLS)
			break
	return out


## The items placed lately that the park offers, newest first.
func _recent_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in UiCatalog.recent:
		for entry: Dictionary in _entries:
			if str(entry["id"]) == id:
				out.append(entry)
				break
	return out


## The cards under the chosen chip.
func _cards_for_group() -> Array[Dictionary]:
	if not _scenery:
		var plain: Array[Dictionary] = []
		var words: String = _query.strip_edges().to_lower()
		for entry: Dictionary in _entries:
			if not words.is_empty():
				if str(entry["name"]).to_lower().contains(words) or str(entry.get("blurb", "")).to_lower().contains(words):
					plain.append(entry)
				continue
			if str(entry["group"]) != _group:
				continue
			if not _heat.is_empty() and entry.has("heat") and str(entry["heat"]) != _heat:
				continue
			plain.append(entry)
		return _sorted(plain)
	if _group == UiCatalog.RECENT:
		return _recent_entries()
	var out: Array[Dictionary] = []
	if _group == UiCatalog.ON_WALLS:
		return _on_walls_entries()
	for entry: Dictionary in _entries:
		if str(entry.get("theme", "")) != _theme:
			continue
		if str(entry.get("kind_label", "")) == _group:
			out.append(entry)
	return out


## Every wall item of every theme, a heading row before each theme's items.
func _on_walls_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for theme: String in UiCatalog.SCENERY_THEMES:
		var mine: Array[Dictionary] = []
		for entry: Dictionary in _entries:
			if bool(entry.get("face", false)) and str(entry.get("theme", "")) == theme:
				mine.append(entry)
		if mine.is_empty():
			continue
		out.append({"heading": UiCatalog.theme_words(theme)})
		out.append_array(mine)
	return out


## A card, or the heading that stands over a theme's cards.
func _add_entry(entry: Dictionary) -> void:
	if entry.has("heading"):
		var head: Label = UiKit.label(str(entry["heading"]), 16.0, UiPal.INK, true, false)
		head.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.set_meta(&"theme_heading", true)
		if _sheet_mode:
			# A row of its own in the flow of cards.
			head.custom_minimum_size.x = maxf(UiScale.dp(240.0), _scroller.size.x - UiScale.dp(24.0))
		_flow.add_child(head)
		return
	_flow.add_child(_make_card(entry))


## The entries in the chosen order. Price: cheapest first. Thrill and Size:
## biggest first. Default keeps the menu's own order.
func _sorted(list: Array[Dictionary]) -> Array[Dictionary]:
	if _sort == "Default":
		return list
	var out: Array[Dictionary] = list.duplicate()
	match _sort:
		"New":
			# New first, the order inside each part kept.
			var fresh: Array[Dictionary] = []
			var seen: Array[Dictionary] = []
			for entry: Dictionary in list:
				if bool(entry.get("new", false)):
					fresh.append(entry)
				else:
					seen.append(entry)
			fresh.append_array(seen)
			return fresh
		"Price":
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["cost"]) < int(b["cost"]))
		"Thrill":
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("thrill", 0)) > int(b.get("thrill", 0)))
		"Size":
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("area", 0)) > int(b.get("area", 0)))
	return out


## The search box, the heat filter and the sort chip, in one row that scrolls.
func _make_tools() -> void:
	_tools_scroll = UiKit.scroll(true)
	_tools_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tools_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row: HBoxContainer = UiKit.hbox(6.0)
	_tools_scroll.add_child(row)
	_search = LineEdit.new()
	_search.name = &"Search"
	_search.placeholder_text = "Search rides and stalls"
	_search.clear_button_enabled = true
	_search.max_length = 40
	_search.custom_minimum_size = Vector2(UiScale.dp(200.0), UiScale.dp(48.0))
	_search.add_theme_font_size_override(&"font_size", UiScale.sp(15.0))
	_search.add_theme_font_override(&"font", UiFont.regular())
	_search.add_theme_color_override(&"font_color", UiPal.INK)
	_search.add_theme_color_override(&"font_placeholder_color", UiPal.SOFT)
	_search.add_theme_color_override(&"caret_color", UiPal.INK)
	_search.add_theme_stylebox_override(&"normal", UiKit.panel_box(Color.WHITE, 8.0, UiPal.EDGE, 12.0, false))
	_search.add_theme_stylebox_override(&"focus", UiKit.panel_box(Color.WHITE, 8.0, UiPal.INK, 12.0, false))
	_search.text_changed.connect(_on_query)
	row.add_child(_search)
	_query_timer = Timer.new()
	_query_timer.one_shot = true
	_query_timer.wait_time = SEARCH_DELAY_S
	_query_timer.timeout.connect(_query_done)
	add_child(_query_timer)
	_heat_row = UiKit.hbox(4.0)
	row.add_child(_heat_row)
	for words: String in ["All", "Calm", "Medium", "Wild"]:
		var chip: UiButton = UiKit.button(words, UiButton.Look.CHIP, &"", 64.0, 48.0)
		chip.inline = true
		chip.tooltip_text = "Show all rides" if words == "All" else "Show %s rides" % words.to_lower()
		chip.pressed.connect(_pick_heat.bind("" if words == "All" else words))
		_heat_row.add_child(chip)
		_heat_chips.append(chip)
	_sort_chip = UiKit.button("Sort: Default", UiButton.Look.CHIP, &"", 120.0, 48.0)
	_sort_chip.name = &"SortChip"
	_sort_chip.inline = true
	_sort_chip.pressed.connect(_next_sort)
	row.add_child(_sort_chip)


func _tools_state() -> void:
	if not _tools:
		return
	var searching: bool = not _query.strip_edges().is_empty()
	var rides: bool = RIDE_GROUPS.has(_group) and not searching
	_heat_row.visible = rides
	for chip: UiButton in _heat_chips:
		var words: String = chip.label
		chip.active = (words == "All" and _heat.is_empty()) or words == _heat
	_sort_chip.label = "Sort: %s" % _sort
	_sort_chip.tooltip_text = "Sort the cards. Now: %s" % _sort
	# The coasters and the saved designs have their own lists.
	_tools_scroll.visible = _group != DESIGNS and _group != READY and (_group != "Coasters" or searching)


func _on_query(text: String) -> void:
	_query = text
	if is_inside_tree():
		_query_timer.start()
	else:
		_query_done()


func _query_done() -> void:
	_tools_state()
	_fill_cards()
	_fit_later()


func _pick_heat(heat: String) -> void:
	_heat = heat
	_last[_title + ":heat"] = heat
	_tools_state()
	_fill_cards()
	_fit_later()


func _next_sort() -> void:
	_sort = SORTS[(SORTS.find(_sort) + 1) % SORTS.size()]
	_last[_title + ":sort"] = _sort
	_tools_state()
	_fill_cards()
	_fit_later()


func _fill_theme_chips() -> void:
	UiKit.clear(_theme_chips)
	var themes: PackedStringArray = _themes()
	_theme_scroll.visible = themes.size() > 1 and _group != UiCatalog.RECENT and _group != UiCatalog.ON_WALLS
	for theme: String in themes:
		var chip: UiButton = UiKit.button(UiCatalog.theme_words(theme), UiButton.Look.CHIP, &"", 64.0, 48.0)
		chip.inline = true
		chip.active = theme == _theme
		chip.pressed.connect(_pick_theme.bind(theme))
		_theme_chips.add_child(chip)


func _pick_theme(theme: String) -> void:
	_theme = theme
	_last[_title + ":theme"] = theme
	_groups = _scenery_groups()
	if not _groups.has(_group):
		_group = _groups[0] if not _groups.is_empty() else ""
		_last[_title] = _group
	_fill_chips()
	_fill_cards()
	_fit_later()


func _pick_group(group: String, keep_type: bool = false) -> void:
	_group = group
	_last[_title] = group
	if not keep_type:
		_ready_type = ""
	_query = ""
	if _search != null:
		_search.text = ""
	_tools_state()
	_fill_chips()
	_fill_cards()
	_fit_later()


## Takes the old column off the screen and frees it.
func _retire() -> void:
	_made_frame = Engine.get_process_frames()
	if _flow != null and is_instance_valid(_flow):
		_scroller.remove_child(_flow)
		_graveyard.append(_flow)
		set_process(true)
	_flow = null


## Puts a new column in the scroller.
func _attach(column: Container) -> void:
	_scroller.add_child(column)
	_flow = column


## True while cards of the shown column are still to come.
func _has_work() -> bool:
	return not _pending.is_empty() or not _ready_pending.is_empty() or _plan.waiting()


## How many cards are still to come.
func _work_size() -> int:
	var count: int = _pending.size() + _ready_pending.size()
	for job: Dictionary in _plan.jobs:
		if bool(job["card"]):
			count += 1
	return count


## Builds the waiting cards up to the one of this id, so a guide can point at
## it. True when it had to build any (the card shows laid out a frame later).
func ensure_card(id: String) -> bool:
	if _plan.run_until(id):
		return true
	for i: int in _pending.size():
		if str(_pending[i].get("id", "")) == id:
			for k: int in i + 1:
				_add_entry(_pending.pop_front())
			return true
	return false


func _fit_later() -> void:
	if not _sheet_mode or _fit_queued or not is_inside_tree():
		return
	_fit_queued = true
	await get_tree().process_frame
	await get_tree().process_frame
	_size_sheet()


## Builds the card container for the current mode and fills it.
func _fill_cards() -> void:
	_pending.clear()
	_ready_pending.clear()
	_plan.drop()
	_loading_height = 0.0
	_retire()
	_filled_mode = 1 if _sheet_mode else 0
	var plain: bool = _query.strip_edges().is_empty()
	if plain and _group == DESIGNS:
		_fill_designs()
		return
	if plain and _group == READY:
		_fill_ready()
		return
	if plain and _group == "Coasters" and _fill_coasters():
		return
	if _sheet_mode:
		var wrap: HFlowContainer = HFlowContainer.new()
		wrap.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(10.0)))
		wrap.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(10.0)))
		_flow = wrap
		_scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	else:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", roundi(UiScale.dp(10.0)))
		_flow = row
		_scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		# With big text the cards can be taller than the room: they scroll up and down too.
		_scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _sheet_mode else Control.SIZE_SHRINK_BEGIN
	_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attach(_flow)
	var list: Array[Dictionary] = _cards_for_group()
	if list.is_empty():
		var none: String = "Nothing matches that." if not _query.strip_edges().is_empty() or not _heat.is_empty() else "Nothing to build here yet."
		# In a flow a wrapping label shrinks to its smallest width: give it a room.
		var none_label: Label = UiKit.label(none, 14.0, UiPal.SOFT)
		none_label.custom_minimum_size.x = UiScale.dp(220.0)
		_flow.add_child(none_label)
		return
	# A long list comes a few cards a frame, the first ones at once.
	var first: int = list.size() if list.size() <= CARDS_FIRST else CARDS_FIRST
	for i: int in first:
		_add_entry(list[i])
	if first < list.size():
		_pending = list.slice(first)
		set_process(true)


## Builds the cards that are still waiting, a few a frame.
func _process(_delta: float) -> void:
	# The frame a column was made in has its layout to do: the rest waits a frame.
	if Engine.get_process_frames() <= _made_frame:
		return
	var begin: int = Time.get_ticks_usec()
	_build_waiting(begin)
	_sweep(begin)
	if not _has_work() and _graveyard.is_empty():
		set_process(false)
	building_us += Time.get_ticks_usec() - begin


## Frees a few of the nodes of the columns taken off the screen. Freeing a
## whole long column in one frame took 14 ms, and it is not worth a hitch.
func _sweep(begin: int) -> void:
	while not _graveyard.is_empty() and Time.get_ticks_usec() - begin < SWEEP_BUDGET_US:
		var column: Node = _graveyard[0]
		if not is_instance_valid(column):
			_graveyard.pop_front()
			continue
		if not _nibble(column, begin):
			return
		column.free()
		_graveyard.pop_front()


## Frees the last small parts of the node, deepest first, until the time is up.
## True when it has no children left.
func _nibble(node: Node, begin: int) -> bool:
	while node.get_child_count() > 0:
		var last: Node = node.get_child(node.get_child_count() - 1)
		if last.get_child_count() > NIBBLE_SIZE:
			if not _nibble(last, begin):
				return false
		last.free()
		if Time.get_ticks_usec() - begin >= SWEEP_BUDGET_US:
			return node.get_child_count() == 0
	return true


func _build_waiting(begin: int) -> void:
	# The ready made cards come first: they are above the others.
	if not _ready_pending.is_empty():
		var made: int = 0
		while made < READY_NEXT and not _ready_pending.is_empty():
			_add_ready_card(_ready_pending.pop_front())
			made += 1
			if Time.get_ticks_usec() - begin >= CARDS_BUDGET_US:
				break
		if _ready_pending.is_empty() and _pending.is_empty() and not _plan.waiting():
			_fit_later()
		return
	if _plan.waiting():
		_plan.run_timed(CARDS_BUDGET_US, CARDS_NEXT)
		if not _plan.waiting():
			_fit_later()
		return
	if _pending.is_empty() or _flow == null or not is_instance_valid(_flow):
		_pending.clear()
		return
	var built: int = 0
	while built < CARDS_NEXT and not _pending.is_empty():
		_add_entry(_pending.pop_front())
		built += 1
		if Time.get_ticks_usec() - begin >= CARDS_BUDGET_US:
			break
	if _pending.is_empty():
		_fit_later()


## Builds every waiting card now (tests and pictures use it).
func build_all() -> void:
	_plan.run_all()
	while not _ready_pending.is_empty():
		_add_ready_card(_ready_pending.pop_front())
	while not _pending.is_empty() and _flow != null and is_instance_valid(_flow):
		_add_entry(_pending.pop_front())
	set_process(false)


## The Coasters chip shows the pick a coaster list: grouped cards that scroll
## up and down (UiCoasterCards). False when no entry has the coaster facts.
func _fill_coasters() -> bool:
	var list: Array[Dictionary] = []
	for entry: Dictionary in _entries:
		if str(entry["group"]) == _group and entry.has("cgroup"):
			list.append(entry)
	if list.is_empty():
		return false
	_scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var avail: float = _card.size.x - UiScale.dp(60.0)
	# The ready made coasters come first, and each type's card says how many it has.
	var top: Control = null
	var counts: Dictionary[String, int] = {}
	if _designs.is_valid():
		var ready: Array[Dictionary] = UiReadyCards.ready_rows(_design_rows())
		counts = UiReadyCards.counts(ready)
		top = UiReadyCards.strip(ready, ready.size(), avail, not _sheet_mode, _place_design, _show_ready.bind(""), _ready_pending, true)
	var column: VBoxContainer = UiCoasterCards.build(list, avail, func(entry: Dictionary) -> void:
		picked.emit(str(entry["kind"]), str(entry["id"]), true)
		queue_free(), null, top, counts, _show_ready, _plan)
	_attach(column)
	if not _ready_pending.is_empty():
		set_process(true)
	return true


## The Designs chip: saved designs in a column, a heading for each ride type.
func _fill_designs() -> void:
	_scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var column: VBoxContainer = UiKit.vbox(8.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rows: Array[Dictionary] = UiReadyCards.own_rows(_design_rows())
	if rows.is_empty():
		column.add_child(UiKit.label("You have no designs of your own yet. Build one in the Track designer, or tap Save design on a tested coaster's panel.", 14.0, UiPal.SOFT))
	elif rows.size() > 1:
		var sort: UiDesignSort = UiDesignSort.new()
		sort.picked.connect(func(_id: String) -> void: _pick_group(DESIGNS))
		column.add_child(sort)
	# What this park can build comes first. The rest follow under their own
	# heading, each with the reason in words.
	var can: Array[Dictionary] = []
	var cannot: Array[Dictionary] = []
	for row: Dictionary in rows:
		if str(row["why"]).is_empty():
			can.append(row)
		else:
			cannot.append(row)
	if can.is_empty() and not cannot.is_empty():
		column.add_child(UiKit.label("This park can't build any of your designs yet.", 14.0, UiPal.SOFT))
	_add_design_rows(column, can)
	if not cannot.is_empty():
		var later: Label = UiKit.heading("Not buildable in this park yet")
		later.name = &"DesignsLaterHeading"
		column.add_child(later)
		_add_design_rows(column, cannot)
	_attach(column)


## The rows of the designs, from the provider, asked once for this sheet.
func _design_rows() -> Array[Dictionary]:
	if not _design_rows_made:
		_design_rows_made = true
		if _designs.is_valid():
			_design_rows_kept.assign(_designs.call())
	return _design_rows_kept


## A ready made coaster or a design was picked: the whole layout becomes the ghost.
func _place_design(slot: String) -> void:
	design_picked.emit(slot)
	queue_free()


## The ready made list, for every ride type or for one (a coaster card's Ready
## made button).
func _show_ready(ride_id: String) -> void:
	_ready_type = ride_id
	_pick_group(READY, true)


## The Ready made chip: every ready made coaster in a column of big cards, the
## mildest and cheapest first, what this park can't build yet last with the reason.
func _fill_ready() -> void:
	_scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var column: VBoxContainer = UiKit.vbox(8.0)
	column.name = &"ReadyList"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var all: Array[Dictionary] = UiReadyCards.ready_rows(_design_rows())
	var rows: Array[Dictionary] = []
	for row: Dictionary in all:
		if not _ready_type.is_empty() and (row["design"] as TrackDesign).ride != _ready_type:
			continue
		if not _ready_heat.is_empty() and str(row["heat"]) != _ready_heat:
			continue
		rows.append(row)
	var head: VBoxContainer = UiKit.vbox(0.0)
	var title: String = "Ready made coasters"
	if not _ready_type.is_empty():
		for row2: Dictionary in all:
			if (row2["design"] as TrackDesign).ride == _ready_type:
				title = "Ready made: %s" % str(row2["type"])
				break
	head.add_child(UiKit.label(title, 16.0, UiPal.INK, true))
	head.add_child(UiKit.label(UiReadyCards.HOW, 12.0, UiPal.SOFT))
	column.add_child(head)
	column.add_child(_ready_chips())
	if rows.is_empty():
		column.add_child(UiKit.label("No ready made coasters match that." if not _ready_heat.is_empty() or not _ready_type.is_empty() else "No ready made coasters yet.", 14.0, UiPal.SOFT))
	var avail: float = _card.size.x - UiScale.dp(60.0)
	var wide: bool = not _sheet_mode
	var count: int = UiReadyCards.columns(avail, wide)
	var can: Array[Dictionary] = UiReadyCards.buildable(rows)
	var cannot: Array[Dictionary] = []
	for row3: Dictionary in rows:
		if not str(row3["why"]).is_empty():
			cannot.append(row3)
	_ready_pending.clear()
	var grid: GridContainer = UiReadyCards.grid_of(count)
	grid.name = &"ReadyGrid"
	column.add_child(grid)
	for row4: Dictionary in can:
		_ready_pending.append({"grid": grid, "row": row4, "wide": wide})
	if not cannot.is_empty():
		var later: Label = UiKit.heading("Not buildable in this park yet")
		later.name = &"ReadyLaterHeading"
		column.add_child(later)
		var grid_later: GridContainer = UiReadyCards.grid_of(count)
		grid_later.name = &"ReadyLaterGrid"
		column.add_child(grid_later)
		for row5: Dictionary in cannot:
			_ready_pending.append({"grid": grid_later, "row": row5, "wide": wide})
	_attach(column)
	# The first few at once, the rest a few a frame.
	# A ready made card is a heavy one: a row of them, then the rest by the frame.
	for i: int in mini(1, _ready_pending.size()):
		_add_ready_card(_ready_pending.pop_front())
	if not _ready_pending.is_empty():
		set_process(true)


func _add_ready_card(item: Dictionary) -> void:
	var grid: GridContainer = item["grid"]
	if not is_instance_valid(grid):
		return
	grid.add_child(UiReadyCards.card(item["row"], _place_design, bool(item["wide"])))


## The heat filter of the ready made list, and a way back to every type.
func _ready_chips() -> Control:
	var scroll: ScrollContainer = UiKit.scroll(true)
	scroll.name = &"ReadyChips"
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row: HBoxContainer = UiKit.hbox(6.0)
	scroll.add_child(row)
	for words: String in ["All", "Calm", "Medium", "Wild"]:
		var chip: UiButton = UiKit.button(words, UiButton.Look.CHIP, &"", 64.0, 48.0)
		chip.inline = true
		chip.active = (words == "All" and _ready_heat.is_empty()) or words == _ready_heat
		chip.tooltip_text = "Show all ready made coasters" if words == "All" else "Show %s coasters" % words.to_lower()
		chip.pressed.connect(func() -> void:
			_ready_heat = "" if words == "All" else words
			_fill_cards()
			_fit_later())
		row.add_child(chip)
	if not _ready_type.is_empty():
		var every: UiButton = UiKit.button("All coaster types", UiButton.Look.NORMAL, &"", 120.0, 48.0)
		every.name = &"ReadyAllTypes"
		every.pressed.connect(func() -> void: _show_ready(""))
		row.add_child(every)
	return scroll


## Rows in the order given, with a heading each time the ride type changes.
func _add_design_rows(column: VBoxContainer, rows: Array[Dictionary]) -> void:
	if UiDesignSort.remembered != "type":
		for row2: Dictionary in UiDesignWords.sorted(rows, UiDesignSort.remembered):
			column.add_child(design_row(row2))
		return
	var last_type: String = ""
	for row: Dictionary in rows:
		if str(row["type"]) != last_type:
			last_type = str(row["type"])
			column.add_child(UiKit.heading(last_type))
		column.add_child(design_row(row))


## One saved design: picture, name, ratings, size and cost, and Place. A design
## this park can't build has its Place button off and says why in words.
func design_row(row: Dictionary) -> PanelContainer:
	var design: TrackDesign = row["design"]
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 8.0, UiPal.EDGE, 16.0, false)
	card.set_meta(&"slot", str(row["slot"]))
	var line: HBoxContainer = UiKit.hbox(10.0)
	card.add_child(line)
	line.add_child(UiDesignPicture.new(design, 88.0, 64.0))
	var words: VBoxContainer = UiKit.vbox(1.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	var title: String = design.name if not bool(row["built_in"]) else "%s (built-in)" % design.name
	words.add_child(UiKit.label(title, 15.0, UiPal.INK, true))
	if UiDesignSort.remembered != "type":
		words.add_child(UiKit.label(str(row["type"]), 12.0, UiPal.SOFT))
	words.add_child(UiDesignWords.ratings_row(design, 12.0))
	words.add_child(UiKit.label("%s. %s." % [UiDesignWords.size(design), UiDesignWords.cost(design)], 12.0, UiPal.SOFT))
	if bool(row.get("goal", false)):
		words.add_child(UiKit.goal_tag(false))
	var why: String = str(row["why"])
	if not why.is_empty():
		words.add_child(UiKit.label(why, 12.0, UiPal.RED, true))
	var go: UiButton = UiKit.button("Place", UiButton.Look.PRIMARY, &"", 96.0, 56.0)
	go.font_sp = 14.0
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not why.is_empty():
		go.disabled = true
		go.look = UiButton.Look.NORMAL
		go.icon = &"lock"
		go.inline = true
		go.reason = why
	var slot: String = str(row["slot"])
	go.pressed.connect(func() -> void:
		design_picked.emit(slot)
		queue_free())
	line.add_child(go)
	return card


func _make_card(entry: Dictionary) -> PanelContainer:
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 8.0, UiPal.EDGE, 18.0)
	# At large text the words need a wider card, and the picture a little less height.
	var large: bool = UiScale.text_scale > 1.3
	card.custom_minimum_size.x = UiScale.dp(176.0) * (1.0 if not large else 1.5)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.tooltip_text = str(entry["blurb"])
	# The tutorial finds a card by this to point at it.
	card.set_meta(&"def_id", str(entry["id"]))
	var box: VBoxContainer = UiKit.vbox(5.0)
	card.add_child(box)
	var thumb: UiThumbView = UiThumbView.new(entry, (100.0 if _sheet_mode else 92.0) if not large else (96.0 if _sheet_mode else 72.0))
	thumb.lazy = true
	box.add_child(thumb)
	if bool(entry.get("new", false)):
		var tag: PanelContainer = UiKit.new_tag()
		tag.position = Vector2(UiScale.dp(6.0), UiScale.dp(6.0))
		thumb.add_child(tag)
	var name_label: Label = UiKit.label(str(entry["name"]), 15.0, UiPal.INK, true)
	box.add_child(name_label)
	var sign_word: String = str(entry.get("sign", ""))
	if not sign_word.is_empty():
		box.add_child(_who_sign(sign_word, StringName(entry.get("sign_icon", &"guests"))))
	var stat_text: String = str(entry.get("stat", entry["blurb"]))
	# The ride's own sentence, with the facts under it. Scenery has one line only.
	var blurb_text: String = str(entry["blurb"])
	if blurb_text != stat_text and not blurb_text.is_empty():
		var said: Label = UiKit.label(blurb_text, 13.0, UiPal.INK)
		said.name = &"Blurb"
		# A long sentence stops at the fourth line; the card's tip has all of it.
		if not large:
			said.max_lines_visible = 4
			said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(said)
	var stat: Label = UiKit.label(stat_text, 12.0, UiPal.SOFT)
	stat.name = &"Facts"
	stat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(stat)
	var cost: int = int(entry["cost"])
	var tracked: bool = bool(entry["tracked"])
	var label_text: String = "New track"
	if not tracked:
		label_text = "Place, %s" % UiKit.money(cost) if cost > 0 else "Place"
	var go: UiButton = UiKit.button(label_text, UiButton.Look.PRIMARY, &"", 120.0, 48.0)
	go.font_sp = 14.0
	if bool(entry.get("locked", false)):
		go.label = "Research"
		go.icon = &"lock"
		go.inline = true
		go.look = UiButton.Look.NORMAL
		go.disabled = true
		go.reason = "Not researched yet. Fund research in the Research page to unlock it."
		name_label.text = "%s (locked)" % name_label.text
	go.pressed.connect(func() -> void:
		UiCatalog.mark_seen(str(entry["id"]))
		picked.emit(str(entry["kind"]), str(entry["id"]), tracked)
		queue_free())
	box.add_child(go)
	# At large text the card is taller than the sheet: the main button goes up
	# under the name and the sign, so it is on screen without scrolling.
	# On a short screen the sheet fills the screen and a card is taller than it:
	# the same, so the price and the button are in the first row of cards.
	if large or not _sheet_mode:
		box.move_child(go, 3 if not sign_word.is_empty() else 2)
	if tracked:
		var per: int = int(entry["cost"])
		if bool(entry["per_tile"]) and per > 0:
			stat.text = "%s a tile. %s" % [UiKit.money(per), stat.text]
	return card


## The small sign under a card's name: a picture and a word for who it is for.
func _who_sign(word: String, icon: StringName) -> PanelContainer:
	var sign_box: PanelContainer = PanelContainer.new()
	sign_box.name = &"WhoSign"
	sign_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sign_box.add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.PAPER_DIM, 4.0, UiPal.EDGE, 10.0, false))
	var row: HBoxContainer = UiKit.hbox(4.0)
	var picture: UiIconView = UiIconView.new(icon, 14.0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	row.add_child(UiKit.label(word, 12.0, UiPal.INK, true, false))
	sign_box.add_child(row)
	return sign_box


func close() -> void:
	closed.emit()
	queue_free()
