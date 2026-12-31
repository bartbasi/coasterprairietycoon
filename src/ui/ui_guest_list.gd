# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiGuestList
extends VBoxContainer
## Every guest in the park as a list (UX 9.6), sorted by happiness, cash or
## time in the park, or only the guests who have one thought on their mind.
## A park can hold thousands of guests, so only the rows in view exist: a few
## buttons are moved down the list as it scrolls and given the next guest.

## A row was tapped. The owner opens the guest and moves the view there.
signal guest_chosen(guest_id: int)
## The sort or the thought changed, so the owner can keep them when it
## builds the page again.
signal view_changed(sort: String, thought: String, text: String)

const SORTS: Array[Array] = [["happy", "Happiness"], ["cash", "Cash"], ["time", "Time in park"]]
## Rows in view at once. The list is this tall, whatever the park holds.
const ROWS_IN_VIEW: int = 5
## Extra rows above and below, so a fast scroll never shows a gap.
const SPARE_ROWS: int = 2
## A sort value is packed over the guest id in one whole number.
const ID_BITS: int = 30
const ID_MASK: int = (1 << ID_BITS) - 1
const KEY_MAX: int = (1 << 31) - 1

var park: Park
var sort_key: String = "happy"
## The thought the list is limited to, "" for every guest.
var thought_id: String = ""
var thought_text: String = ""
## The guest ids shown, in order.
var shown: Array[int] = []
var row_height: float = 56.0

var _title: Label
var _note: Label
var _clear: UiButton
var _sort_chips: Dictionary[String, UiButton] = {}
var _scroll: ScrollContainer
var _holder: Control
var _pool: Array[UiButton] = []
var _first: int = -1


func _init(shown_park: Park = null, sort: String = "happy", thought: String = "", text: String = "") -> void:
	park = shown_park
	sort_key = sort
	thought_id = thought
	thought_text = text
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", roundi(UiScale.dp(6.0)))
	var head: HBoxContainer = UiKit.hbox(8.0)
	_title = UiKit.label("", 16.0, UiPal.INK, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_title)
	_clear = UiKit.button("All guests", UiButton.Look.QUIET, &"guests", 96.0, 48.0)
	_clear.inline = true
	_clear.visible = false
	_clear.pressed.connect(show_all)
	head.add_child(_clear)
	add_child(head)
	_note = UiKit.label("", 13.0, UiPal.SOFT)
	add_child(_note)
	var chips: HBoxContainer = UiKit.hbox(6.0)
	for entry: Array in SORTS:
		var chip: UiButton = UiKit.button(str(entry[1]), UiButton.Look.CHIP, &"", 72.0, 48.0)
		chip.inline = true
		chip.pressed.connect(set_sort.bind(str(entry[0])))
		_sort_chips[str(entry[0])] = chip
		chips.add_child(chip)
	var chip_scroll: ScrollContainer = UiKit.scroll(true)
	chip_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chip_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	chip_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	chip_scroll.add_child(chips)
	add_child(chip_scroll)
	# Two lines of text, at the text size the player chose, and the padding.
	row_height = maxf(UiScale.dp(60.0), (UiScale.sp(16.0) + UiScale.sp(13.0)) * 1.3 + UiScale.dp(18.0))
	_scroll = UiKit.scroll()
	_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_scroll.custom_minimum_size.y = row_height * ROWS_IN_VIEW
	add_child(_scroll)
	_holder = Control.new()
	_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_holder.resized.connect(_place_rows)
	_scroll.add_child(_holder)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _place_rows())
	for i: int in ROWS_IN_VIEW + SPARE_ROWS * 2:
		var row: UiButton = UiKit.button("", UiButton.Look.NORMAL, &"flat_face", 96.0, row_height / UiScale.k - 6.0)
		row.stacked = true
		row.align_left = true
		row.tone = &"white"
		row.visible = false
		row.pressed.connect(func() -> void:
			if row.has_meta(&"guest"):
				guest_chosen.emit(int(row.get_meta(&"guest"))))
		_holder.add_child(row)
		_pool.append(row)
	# A row never asks for more than its slot: the slot grows to what the two
	# lines of words need at this text size, so rows do not overlap.
	_pool[0].label = "Wg"
	_pool[0].sub_label = "Wg"
	var need: float = _pool[0].get_combined_minimum_size().y + UiScale.dp(6.0)
	_pool[0].label = ""
	_pool[0].sub_label = ""
	if need > row_height:
		row_height = need
		_scroll.custom_minimum_size.y = row_height * ROWS_IN_VIEW
	refresh()


func show_thought(id: String, text: String) -> void:
	thought_id = id
	thought_text = text
	_scroll.scroll_vertical = 0
	refresh()
	view_changed.emit(sort_key, thought_id, thought_text)


func show_all() -> void:
	show_thought("", "")


func set_sort(key: String) -> void:
	sort_key = key
	_scroll.scroll_vertical = 0
	refresh()
	view_changed.emit(sort_key, thought_id, thought_text)


## The guest ids for the list as asked: inside the park, limited to a thought
## when one is picked, in the order of the sort chip. Ties go to the lower id.
func guests_for(sort: String, thought: String) -> Array[int]:
	# Each guest becomes one whole number, the sort value over the id, so the
	# engine sorts them in one native call. That keeps 2,000 guests fast.
	var keyed: PackedInt64Array = PackedInt64Array()
	for g: Guest in park.guests.in_order():
		if not g.inside:
			continue
		if thought != "" and not _has_thought(g, thought):
			continue
		var value: int = g.happiness
		match sort:
			"cash":
				value = KEY_MAX - g.cash
			"time":
				value = g.arrived_tick
		keyed.append((clampi(value, 0, KEY_MAX) << ID_BITS) | (g.id & ID_MASK))
	keyed.sort()
	var out: Array[int] = []
	out.resize(keyed.size())
	for i: int in keyed.size():
		out[i] = int(keyed[i] & ID_MASK)
	return out


static func _has_thought(g: Guest, id: String) -> bool:
	for t: Dictionary in g.thoughts:
		if str(t.get("id", "")) == id:
			return true
	return false


## Builds the list again from the park. Cheap enough to run once a second.
func refresh() -> void:
	if park == null:
		return
	shown = guests_for(sort_key, thought_id)
	for k: String in _sort_chips:
		_sort_chips[k].active = k == sort_key
	_clear.visible = thought_id != ""
	if thought_id == "":
		_title.text = "Guests in the park (%s)" % UiKit.number(shown.size())
		_note.text = "Sorted by %s. Tap a guest to find them." % _sort_words()
		if shown.is_empty():
			_note.text = "Nobody is in the park right now."
	else:
		_title.text = "Thinking: %s" % thought_text
		_note.text = "%s on their mind now. Tap a guest to find them." % _count_words(shown.size())
		if shown.is_empty():
			_note.text = "Nobody has this on their mind now. Guests forget a thought after a while."
	_holder.custom_minimum_size.y = row_height * shown.size()
	_scroll.visible = not shown.is_empty()
	_first = -1
	_place_rows()


func _sort_words() -> String:
	match sort_key:
		"cash":
			return "cash, most first"
		"time":
			return "time in the park, longest first"
	return "happiness, least happy first"


static func _count_words(count: int) -> String:
	return "1 guest has this" if count == 1 else "%s guests have this" % UiKit.number(count)


## Gives each pooled row the guest whose place in the list it now covers.
func _place_rows() -> void:
	if _holder == null or shown.is_empty():
		for row: UiButton in _pool:
			row.visible = false
		return
	var first: int = clampi(floori(float(_scroll.scroll_vertical) / row_height) - SPARE_ROWS, 0, maxi(0, shown.size() - 1))
	var width: float = _holder.size.x
	var now: int = park.clock.tick
	for i: int in _pool.size():
		var row: UiButton = _pool[i]
		var at: int = first + i
		if at >= shown.size():
			row.visible = false
			continue
		var g: Guest = park.guests.guest(shown[at])
		if g == null:
			row.visible = false
			continue
		row.visible = true
		row.position = Vector2(0.0, at * row_height)
		# A gap under each row, so the button's lower edge shows whole.
		row.size = Vector2(width, row_height - UiScale.dp(6.0))
		row.set_meta(&"guest", g.id)
		row.label = g.name + (" (VIP)" if g.vip != 0 else "")
		row.sub_label = row_words(g, now)
		row.icon = mood_icon(g.happiness)
	_first = first


## "Happy 82%. Cash $12.50. 14 min in the park."
static func row_words(g: Guest, now: int) -> String:
	return "%s %d%%. Cash %s. %s in the park." % [
		mood_word(g.happiness), clampi(g.happiness, 0, 1000000) / 10000, UiKit.money(g.cash),
		UiKit.duration(maxi(0, now - g.arrived_tick) / SimClock.TICKS_PER_SECOND)]


## Happiness is in millionths.
static func mood_word(happiness: int) -> String:
	if happiness >= 800000:
		return "Delighted"
	if happiness >= 600000:
		return "Happy"
	if happiness >= 400000:
		return "Fine"
	if happiness >= 200000:
		return "Unhappy"
	return "Miserable"


static func mood_icon(happiness: int) -> StringName:
	return &"smile" if happiness >= 600000 else (&"flat_face" if happiness >= 400000 else &"frown")


## The row buttons that exist, shown or not.
func row_count() -> int:
	return _pool.size()


## How many rows are drawn right now.
func rows_shown() -> int:
	var n: int = 0
	for row: UiButton in _pool:
		if row.visible:
			n += 1
	return n


func scroll_box() -> ScrollContainer:
	return _scroll
