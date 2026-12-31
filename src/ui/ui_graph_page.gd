# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiGraphPage
extends UiLiveBox
## The Graphs page (DESIGN 13.8): one line chart at a time for cash, park
## value, guests, park rating and monthly profit, by month or by day. The chart
## is drawn in code (UiLineChart). Touch or drag along it to read a point.

## One entry per series: id, name, whether it is money, the monthly and daily
## series names in ParkHistory (an empty name means that range is not kept),
## the marker shape, whether the line is dashed, the color.
const SERIES: Array[Dictionary] = [
	{"id": "cash", "name": "Cash", "money": true, "month": "cash", "day": "cash", "marker": UiLineChart.Marker.CIRCLE, "dashed": false},
	{"id": "park_value", "name": "Park value", "money": true, "month": "park_value", "day": "", "marker": UiLineChart.Marker.SQUARE, "dashed": true},
	{"id": "guests", "name": "Guests", "money": false, "month": "guests", "day": "guests", "marker": UiLineChart.Marker.TRIANGLE, "dashed": false},
	{"id": "arrived", "name": "Arrivals", "money": false, "month": "arrived", "day": "", "marker": UiLineChart.Marker.HEXAGON, "dashed": true},
	{"id": "rating", "name": "Rating", "money": false, "month": "rating", "day": "rating", "marker": UiLineChart.Marker.DIAMOND, "dashed": true},
	{"id": "profit", "name": "Profit", "money": true, "month": "profit", "day": "", "marker": UiLineChart.Marker.CROSS, "dashed": false},
]
## Line colors on white, each at least 3 to 1 (tests/ui checks them).
const COLORS: Dictionary[String, Color] = {
	"cash": Color("1f7a47"), "park_value": Color("2b5be3"), "guests": Color("7a3fd6"), "arrived": Color("0f766e"),
	"rating": Color("c4222f"), "profit": Color("9a5b00"),
}
const RANGES: Array[Array] = [["month", "By month"], ["day", "Last 96 days"]]

var series_id: String = "cash"
var range_id: String = "month"
var chart: UiLineChart = null
var now_label: Label = null
var reading_label: Label = null
var _now_text: String = ""
var _chips: Dictionary[String, UiButton] = {}
var _scrolled: bool = false
var _one_row: bool = false


## The series this park shows: money ones need money on, rating needs it live.
func shown_series() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in SERIES:
		var id: String = str(entry["id"])
		if bool(entry["money"]) and not park.finance.enabled:
			continue
		if id == "rating" and not park.rating.live:
			continue
		out.append(entry)
	return out


func series_entry(id: String) -> Dictionary:
	for entry: Dictionary in shown_series():
		if str(entry["id"]) == id:
			return entry
	return {}


## The history key for the chosen series and range, or "" when it is not kept.
func history_key(entry: Dictionary, range_key: String) -> String:
	return str(entry.get(range_key, ""))


func points() -> PackedInt64Array:
	var entry: Dictionary = series_entry(series_id)
	var key: String = history_key(entry, range_id)
	if key.is_empty():
		return PackedInt64Array()
	return park.history.monthly(key) if range_id == "month" else park.history.daily(key)


func _ready() -> void:
	# The first build ran before the page was in the tree and did not know the screen. On a
	# short screen it is built again, with the chips in one row.
	if _short_screen() and not _one_row:
		refresh(true)
	_bring_chart_into_view()


func _short_screen() -> bool:
	return is_inside_tree() and UiScale.size_dp(get_viewport()).y < 480.0


func signature() -> String:
	return "%s|%s|%d|%d|%d|%s|%s" % [series_id, range_id, park.history.month_count(), park.history.monthly("arrived").size(), park.history.day_count(), str(park.finance.enabled), str(park.rating.live)]


func choose(series: String, range_key: String) -> void:
	# A range the chosen series is not kept for is not taken: the chip says why (greyed).
	if not range_key.is_empty() and series.is_empty() and history_key(series_entry(series_id), range_key).is_empty():
		return
	if not series.is_empty():
		series_id = series
	if not range_key.is_empty():
		range_id = range_key
	_fix_choice()
	refresh(true)


## A series that is not shown, or not kept for the range, falls back to one that is.
func _fix_choice() -> void:
	var entry: Dictionary = series_entry(series_id)
	if entry.is_empty() or history_key(entry, range_id).is_empty():
		for other: Dictionary in shown_series():
			if not history_key(other, range_id).is_empty():
				series_id = str(other["id"])
				return


func refresh(force: bool = false) -> void:
	if park == null:
		return
	_fix_choice()
	super.refresh(force)
	_update_now()


## Labels for the points of the chosen range, "Apr 3 Y2".
func labels() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var entry: Dictionary = series_entry(series_id)
	var key: String = "month" if range_id == "month" else "day"
	var marks: PackedInt64Array = park.history.monthly("month") if range_id == "month" else park.history.daily("day")
	if entry.is_empty():
		return out
	var start: int = park.clock.start_month
	# A series that is shorter than the months (arrived, in an older save) belongs to the
	# latest months: its points line up from the end.
	var own: int = points().size()
	if key == "month" and own < marks.size():
		marks = marks.slice(marks.size() - own)
	for mark: int in marks:
		if key == "month":
			out.append("%s Y%d" % [UiKit.MONTHS[(start + mark) % 12], (start + mark) / 12 + 1])
		else:
			var month_index: int = mark / SimClock.DAYS_PER_MONTH
			out.append("%s %d Y%d" % [UiKit.MONTHS[(start + month_index) % 12], mark % SimClock.DAYS_PER_MONTH + 1, (start + month_index) / 12 + 1])
	return out


func build() -> void:
	var entry: Dictionary = series_entry(series_id)
	_chips.clear()
	chart = null
	now_label = null
	reading_label = null
	# One card: the chips, what it is now, the point being read, the chart. On a
	# landscape phone every row counts, so there is no title above the chips.
	var box: VBoxContainer = card_box()
	box.add_child(_flow(_series_chips() + _range_chips()))
	if entry.is_empty():
		box.add_child(UiKit.label("Nothing to draw in this park.", 14.0, UiPal.SOFT))
		return
	var data: PackedInt64Array = points()
	now_label = UiKit.label("", 15.0, UiPal.INK, true)
	box.add_child(now_label)
	if data.size() < 2:
		var need: String = "the end of the second month" if range_id == "month" else "the end of the second day"
		var empty_words: String = "Not enough history yet. A graph needs two points, so it starts at %s. Until then the number above is all there is." % need
		if series_id == "arrived":
			empty_words = "This graph starts with this month. It needs two months to draw a line. Until then the number above is all there is."
		box.add_child(UiKit.label(empty_words, 14.0, UiPal.SOFT))
		_update_now()
		return
	reading_label = UiKit.label("", 14.0, UiPal.INK)
	box.add_child(reading_label)
	chart = UiLineChart.new()
	chart.series_name = str(entry["name"])
	chart.color = COLORS.get(series_id, UiPal.BLUE)
	chart.marker = int(entry["marker"])
	chart.dashed = bool(entry["dashed"])
	chart.money = bool(entry["money"])
	chart.divisor = 100 if chart.money else 1
	chart.set_data(data, labels())
	chart.point_read.connect(_on_read)
	box.add_child(chart)
	_on_read(-1)
	_update_now()
	_bring_chart_into_view()


func _flow(chips: Array[UiButton]) -> Control:
	# On a short screen (a phone, the Fold's cover) one row that scrolls sideways, so the
	# chart is on screen at once instead of below three rows of chips.
	if _short_screen():
		var row: HBoxContainer = UiKit.hbox(6.0)
		for chip: UiButton in chips:
			row.add_child(chip)
		var scroll: ScrollContainer = UiKit.scroll(true)
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		scroll.add_child(row)
		# The chips take one row, so the page needs no scrolling to show the chart.
		_scrolled = true
		_one_row = true
		return scroll
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	flow.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for chip: UiButton in chips:
		flow.add_child(chip)
	return flow


func _range_chips() -> Array[UiButton]:
	var out: Array[UiButton] = []
	for entry: Array in RANGES:
		var id: String = str(entry[0])
		var chip: UiButton = UiKit.button(str(entry[1]), UiButton.Look.CHIP, &"", 96.0, 48.0)
		chip.active = id == range_id
		chip.pressed.connect(choose.bind("", id))
		# The series on show is kept by month only: the other range is greyed and says so.
		var shown: Dictionary = series_entry(series_id)
		if not shown.is_empty() and history_key(shown, id).is_empty():
			chip.disabled = true
			chip.badge = &"no"
			chip.reason = "%s is kept by month only." % str(shown["name"])
		_chips["range_" + id] = chip
		out.append(chip)
	return out


func _series_chips() -> Array[UiButton]:
	var out: Array[UiButton] = []
	for entry: Dictionary in shown_series():
		var id: String = str(entry["id"])
		var chip: UiButton = UiKit.button(str(entry["name"]), UiButton.Look.CHIP, &"", 80.0, 48.0)
		chip.active = id == series_id
		if history_key(entry, range_id).is_empty():
			chip.disabled = true
			chip.badge = &"no"
			chip.reason = "%s is kept by month only." % str(entry["name"])
		chip.pressed.connect(choose.bind(id, ""))
		_chips["series_" + id] = chip
		out.append(chip)
	return out


func _on_read(index: int) -> void:
	if reading_label == null or chart == null:
		return
	if index < 0:
		var last: int = chart.raw.size() - 1
		reading_label.text = "Latest: %s. Touch or drag the graph to read a point." % chart.reading(last)
	else:
		reading_label.text = chart.reading(index) + _why_low(index)


## For a month of guests through the gate in a quiet season: the reason the date says too.
func _why_low(index: int) -> String:
	if series_id != "arrived" or range_id != "month":
		return ""
	var marks: PackedInt64Array = park.history.monthly("month")
	var own: int = points().size()
	var at: int = marks.size() - own + index
	if at < 0 or at >= marks.size():
		return ""
	var month: int = (park.clock.start_month + int(marks[at])) % 12
	var why: String = UiSeasonWords.quiet_line(park, month)
	return ". " + why if not why.is_empty() else ""


## The value now in words, and how it moved since the last point.
func now_words() -> String:
	var entry: Dictionary = series_entry(series_id)
	if entry.is_empty():
		return ""
	var data: PackedInt64Array = points()
	var money_on: bool = bool(entry["money"])
	var now_value: int = 0
	var lead: String = ""
	match series_id:
		"cash":
			now_value = park.finance.cash
			lead = "Cash now"
		"park_value":
			now_value = ParkHistory.park_value(park)
			lead = "Park value now"
		"guests":
			now_value = park.guests.in_park
			lead = "Guests in the park now"
		"arrived":
			now_value = park.guests.arrivals_this_month
			lead = "Came through the gate this month so far"
		"rating":
			now_value = park.rating.value
			lead = "Park rating now"
		"profit":
			now_value = park.finance.profit_of(park.clock.month_count())
			lead = "Profit this month so far"
	if (series_id == "arrived" or series_id == "profit") and range_id == "month":
		return _so_far_words(data, now_value, money_on)
	var text: String = "%s %s" % [lead, UiKit.money(now_value) if money_on else UiKit.number(now_value)]
	if series_id == "rating":
		text += " of 1,000"
	if now_value < 0 and money_on:
		text += ". Below zero"
	if data.size() >= 2:
		var change: int = int(data[data.size() - 1]) - int(data[data.size() - 2])
		var amount: String = UiKit.money(absi(change)) if money_on else UiKit.number(absi(change))
		var unit: String = "month" if range_id == "month" else "day"
		if change > 0:
			text += ". Last %s: up %s on the %s before" % [unit, amount, unit]
		elif change < 0:
			text += ". Last %s: down %s on the %s before" % [unit, amount, unit]
		else:
			text += ". Last %s: same as the %s before" % [unit, unit]
	return text + "."


## A number that is still counting up this month (guests through the gate, profit): the
## month that ended first, with its move on the month before, then the count so far, so
## the move is never read as the move of the count so far.
func _so_far_words(data: PackedInt64Array, now_value: int, money_on: bool) -> String:
	var arrived: bool = series_id == "arrived"
	var so_far: String = UiKit.money(now_value) if money_on else UiKit.number(now_value)
	if data.is_empty():
		return ("This month so far: %s guests." if arrived else "This month so far: %s.") % so_far
	var last: int = int(data[data.size() - 1])
	var last_text: String = UiKit.money(last) if money_on else UiKit.number(last)
	var text: String = "Last month %s guests came" % last_text if arrived else "Last month's profit was %s" % last_text
	if data.size() >= 2:
		var change: int = last - int(data[data.size() - 2])
		var amount: String = UiKit.money(absi(change)) if money_on else UiKit.number(absi(change))
		if change > 0:
			text += ", %s more than the month before" % amount
		elif change < 0:
			text += ", %s %s the month before" % [amount, "fewer than" if arrived else "less than"]
		else:
			text += ", the same as the month before"
	return "%s. This month so far: %s." % [text, so_far]


func _update_now() -> void:
	if now_label == null or not is_instance_valid(now_label):
		return
	var words_now: String = now_words()
	if words_now != _now_text:
		_now_text = words_now
		now_label.text = words_now
	elif now_label.text.is_empty():
		now_label.text = words_now


## On a landscape phone the chips and the words above fill the screen, so the
## first time the page opens it scrolls until the chart is on screen. The chips
## are one swipe up.
func _bring_chart_into_view() -> void:
	if _scrolled or chart == null or not is_inside_tree():
		return
	if UiScale.size_dp(get_viewport()).y >= 480.0:
		return
	_scrolled = true
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(now_label) or not now_label.is_inside_tree():
		return
	var node: Node = get_parent()
	while node != null and not (node is ScrollContainer):
		node = node.get_parent()
	var scroller: ScrollContainer = node as ScrollContainer
	if scroller != null:
		scroller.scroll_vertical += roundi(now_label.global_position.y - scroller.global_position.y - UiScale.dp(4.0))
