# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The finance graphs (DESIGN 13.8): round axis steps, reading a point, the
## empty state, negative cash, and what is hidden when money or the rating is
## off.

var park: Park
var defs: DefLibrary
var nodes: Array[Node] = []


func before_each() -> void:
	defs = DefLoader.new().load_all()
	park = Park.new(defs, 81)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiScale.text_scale = 1.0


## Closes n month ends, each with cash that moves by step.
func _history(count: int, start_cash: int, step: int) -> void:
	park.finance.cash = start_cash
	for i: int in count:
		# The sim samples on the last tick of the month, before the month count moves on.
		park.clock.tick = (park.clock.month_count() + 1) * SimClock.TICKS_PER_MONTH - 1
		park.finance.cash += step
		park.history.end_month(park)
		park.clock.tick += 1


func _page() -> UiGraphPage:
	var page: UiGraphPage = UiGraphPage.new(park)
	nodes.append(page)
	page.refresh(true)
	return page


func _all_buttons(node: Node, out: Array[UiButton]) -> void:
	for child: Node in node.get_children():
		if child is UiButton:
			out.append(child)
		_all_buttons(child, out)


# The axis -------------------------------------------------------------------

func test_axis_steps_are_one_two_or_five_times_a_power_of_ten() -> void:
	var ranges: Array = [[0, 9], [0, 10], [0, 37], [0, 480], [0, 1000], [0, 12345], [-800, 400], [-5, 5], [0, 1], [0, 3], [0, 99999], [-120000, 80000], [0, 7777777]]
	for pair: Array in ranges:
		for ticks: int in [3, 4, 5, 6, 7]:
			var ax: Dictionary = UiLineChart.nice_axis(float(pair[0]), float(pair[1]), ticks)
			var step: float = float(ax["step"])
			var power: float = pow(10.0, floorf(log(step) / log(10.0) + 1e-9))
			var lead: float = step / power
			assert_true(is_equal_approx(lead, 1.0) or is_equal_approx(lead, 2.0) or is_equal_approx(lead, 5.0), "step %s for %s is round" % [str(step), str(pair)])
			assert_true(float(ax["lo"]) <= float(pair[0]) and float(ax["hi"]) >= float(pair[1]), "%s covers %s" % [str(ax), str(pair)])
			var count: int = roundi((float(ax["hi"]) - float(ax["lo"])) / step) + 1
			assert_true(count <= ticks, "%d ticks at most for %s, got %d" % [ticks, str(pair), count])
			assert_true(count >= 2, "at least two ticks")
			assert_true(is_equal_approx(fmod(absf(float(ax["lo"])), step), 0.0) or is_equal_approx(fmod(absf(float(ax["lo"])), step), step), "ticks sit on multiples of the step")


func test_a_flat_series_still_gets_an_axis() -> void:
	var ax: Dictionary = UiLineChart.nice_axis(0.0, 0.0, 5)
	assert_true(float(ax["hi"]) > float(ax["lo"]))


func test_money_axis_labels_are_short() -> void:
	var chart: UiLineChart = UiLineChart.new()
	nodes.append(chart)
	chart.money = true
	assert_eq(chart.axis_text(2500.0, {"lo": 0.0, "hi": 10000.0}), "$2,500")
	assert_eq(chart.axis_text(-2500.0, {"lo": -5000.0, "hi": 10000.0}), "-$2,500")
	assert_eq(chart.axis_text(250000.0, {"lo": 0.0, "hi": 500000.0}), "$250k")
	assert_eq(chart.axis_text(1500000.0, {"lo": 0.0, "hi": 2000000.0}), "$1.5M")
	chart.money = false
	assert_eq(chart.axis_text(1200.0, {"lo": 0.0, "hi": 2000.0}), "1,200")


# Reading a point ------------------------------------------------------------

func test_a_touch_reads_the_nearest_point() -> void:
	var chart: UiLineChart = UiLineChart.new()
	nodes.append(chart)
	chart.size = Vector2(640.0, 260.0)
	chart.money = true
	chart.divisor = 100
	chart.series_name = "Cash"
	chart.set_data(PackedInt64Array([100000, 250000, -40000, 900000, 500000]), PackedStringArray(["Mar Y1", "Apr Y1", "May Y1", "Jun Y1", "Jul Y1"]))
	var read: Array[int] = []
	chart.point_read.connect(func(i: int) -> void: read.append(i))
	assert_eq(chart.read_at(-50.0), 0, "left of the plot reads the first point")
	assert_eq(chart.read_at(5000.0), 4, "right of the plot reads the last")
	var plot: Rect2 = chart._plot()
	assert_eq(chart.read_at(plot.position.x + plot.size.x * 0.5), 2)
	assert_eq(chart.reading(2), "May Y1: -$400")
	assert_eq(chart.reading(3), "Jun Y1: $9,000")
	assert_eq(read, [0, 4, 2], "each new point is announced once")
	chart.read_at(plot.position.x + plot.size.x * 0.5)
	assert_eq(read.size(), 3, "the same point is not announced twice")


func test_negative_cash_has_a_zero_line_and_room_below_it() -> void:
	var chart: UiLineChart = UiLineChart.new()
	nodes.append(chart)
	chart.size = Vector2(640.0, 260.0)
	chart.money = true
	chart.divisor = 100
	chart.set_data(PackedInt64Array([500000, 100000, -300000, -800000]), PackedStringArray(["a", "b", "c", "d"]))
	var ax: Dictionary = chart.axis()
	assert_true(float(ax["lo"]) <= -8000.0, "the axis reaches the lowest point: %s" % str(ax))
	assert_true(float(ax["hi"]) >= 5000.0)
	var plot: Rect2 = chart._plot()
	var zero_y: float = chart._y_of(0.0, plot, ax)
	assert_true(zero_y > plot.position.y and zero_y < plot.end.y, "zero sits inside the plot")
	assert_true(chart._y_of(-8000.0, plot, ax) > zero_y, "below zero draws below the zero line")


# The page -------------------------------------------------------------------

func test_less_than_two_points_gives_a_clear_empty_state() -> void:
	var page: UiGraphPage = _page()
	assert_null(page.chart, "no chart to draw")
	assert_true(page.now_label.text.begins_with("Cash now"), page.now_label.text)
	var found: bool = false
	for child: Node in page.get_children():
		found = found or _text_in(child, "Not enough history yet")
	assert_true(found, "the empty state says so in words")
	_history(1, 1000000, 50000)
	page.refresh(false)
	assert_null(page.chart, "one month end is still not a line")
	_history(1, park.finance.cash, 50000)
	page.refresh(false)
	assert_not_null(page.chart, "two points draw")


func _text_in(node: Node, needle: String) -> bool:
	var label: Label = node as Label
	if label != null and label.text.contains(needle):
		return true
	for child: Node in node.get_children():
		if _text_in(child, needle):
			return true
	return false


func test_the_chart_shows_the_kept_points_and_the_latest_in_words() -> void:
	_history(4, 1000000, 100000)
	var page: UiGraphPage = _page()
	assert_not_null(page.chart)
	assert_eq(page.chart.raw, park.history.monthly("cash"))
	assert_eq(page.chart.raw.size(), 4)
	assert_eq(page.chart.point_labels.size(), 4)
	assert_true(page.reading_label.text.begins_with("Latest: "), page.reading_label.text)
	assert_true(page.now_label.text.contains("Last month: up $1,000 on the month before"), page.now_label.text)
	page.chart.read_at(0.0)
	assert_eq(page.reading_label.text, page.chart.reading(0), "a touch reads the point in words")


func test_month_labels_use_the_park_calendar() -> void:
	_history(3, 0, 10000)
	var page: UiGraphPage = _page()
	var first: String = page.labels()[0]
	var start: int = park.clock.start_month
	assert_eq(first, "%s Y%d" % [UiKit.MONTHS[start % 12], start / 12 + 1])
	assert_eq(page.labels().size(), 3)


func test_negative_cash_reads_below_zero_in_words() -> void:
	_history(3, 100000, -200000)
	assert_true(park.finance.cash < 0)
	var page: UiGraphPage = _page()
	assert_true(page.now_label.text.contains("Below zero"), page.now_label.text)
	assert_true(page.now_label.text.contains("-$"), page.now_label.text)
	assert_true(float(page.chart.axis()["lo"]) < 0.0)


func test_rating_is_hidden_when_the_rating_is_off() -> void:
	park.rating.live = false
	var page: UiGraphPage = _page()
	var ids: PackedStringArray = PackedStringArray()
	for entry: Dictionary in page.shown_series():
		ids.append(str(entry["id"]))
	assert_false(ids.has("rating"))
	assert_true(ids.has("cash") and ids.has("guests"))
	park.rating.live = true
	ids.clear()
	for entry: Dictionary in page.shown_series():
		ids.append(str(entry["id"]))
	assert_true(ids.has("rating"))


func test_money_series_are_hidden_when_money_is_off() -> void:
	park.finance.enabled = false
	var page: UiGraphPage = _page()
	var ids: PackedStringArray = PackedStringArray()
	for entry: Dictionary in page.shown_series():
		ids.append(str(entry["id"]))
	assert_false(ids.has("cash") or ids.has("profit") or ids.has("park_value"))
	assert_true(ids.has("guests"))
	assert_eq(page.series_id, "guests", "the chosen series moved to one that is shown")


func test_the_day_range_keeps_only_what_the_simulation_keeps_by_day() -> void:
	_history(3, 1000000, 10000)
	for i: int in 4:
		park.clock.tick = (park.clock.day_count() + 1) * SimClock.TICKS_PER_DAY - 1
		park.history.end_day(park)
		park.clock.tick += 1
	var page: UiGraphPage = _page()
	page.choose("park_value", "day")
	assert_eq(page.series_id, "cash", "park value is not kept by day, so it falls back")
	assert_eq(page.chart.raw, park.history.daily("cash"))
	var all: Array[UiButton] = []
	_all_buttons(page, all)
	var value_chip: UiButton = null
	for button: UiButton in all:
		if button.label == "Park value":
			value_chip = button
	assert_not_null(value_chip)
	assert_true(value_chip.disabled)
	assert_true(value_chip.reason.contains("month only"), value_chip.reason)
	page.choose("guests", "")
	assert_eq(page.chart.raw, park.history.daily("guests"))


func test_the_page_does_not_rebuild_for_a_number() -> void:
	_history(3, 1000000, 10000)
	var page: UiGraphPage = _page()
	var chart: UiLineChart = page.chart
	park.finance.cash += 12345
	park.clock.tick += 100
	page.refresh(false)
	assert_true(page.chart == chart, "same chart")
	assert_true(page.now_label.text.contains(UiKit.money(park.finance.cash)), page.now_label.text)


func test_the_graphs_tab_is_on_the_manage_screen() -> void:
	_history(3, 1000000, 10000)
	var manage: UiManageScreen = UiManageScreen.new(park, "graphs")
	nodes.append(manage)
	assert_eq(manage.tab, "graphs")
	assert_true(manage._chips.has("graphs"))
	assert_true(manage._content.get_child_count() > 0)


# Color is never the only signal ---------------------------------------------

func test_each_line_has_its_own_marker_and_a_readable_color() -> void:
	var markers: Dictionary[int, bool] = {}
	for entry: Dictionary in UiGraphPage.SERIES:
		markers[int(entry["marker"])] = true
		var color: Color = UiGraphPage.COLORS[str(entry["id"])]
		assert_true(UiPal.contrast(color, UiPal.PAPER) >= 3.0, "%s line is at least 3 to 1 on white (%.2f)" % [str(entry["id"]), UiPal.contrast(color, UiPal.PAPER)])
	assert_eq(markers.size(), UiGraphPage.SERIES.size(), "no two series share a marker")
	var dashes: int = 0
	for entry: Dictionary in UiGraphPage.SERIES:
		dashes += 1 if bool(entry["dashed"]) else 0
	assert_true(dashes > 0 and dashes < UiGraphPage.SERIES.size(), "some lines are dashed, some solid")


func test_the_chart_draws_at_the_largest_text_size() -> void:
	UiScale.text_scale = 2.0
	var chart: UiLineChart = UiLineChart.new()
	nodes.append(chart)
	chart.size = Vector2(500.0, 320.0)
	chart.set_data(PackedInt64Array([5, 900, 400, 1000]), PackedStringArray(["Mar Y1", "Apr Y1", "May Y1", "Jun Y1"]))
	var plot: Rect2 = chart._plot()
	assert_true(plot.size.x > 100.0 and plot.size.y > 60.0, "the plot keeps room at 200%%: %s" % str(plot))
	assert_true(plot.end.x <= chart.size.x and plot.end.y <= chart.size.y)


# Guests through the gate -------------------------------------------------------

func _gate_history(months: int) -> void:
	for i: int in months:
		park.guests.arrivals_last_month = 100 + 10 * i
		_history(1, 1000000, 1000)


func test_the_gate_series_lines_up_from_the_end_in_an_older_save() -> void:
	_gate_history(12)
	assert_eq(park.history.monthly("arrived").size(), 12)
	# An older save: only the last five months have the new series.
	park.history._months["arrived"] = park.history.monthly("arrived").slice(7)
	var page: UiGraphPage = _page()
	page.choose("arrived", "month")
	assert_not_null(page.chart)
	assert_eq(page.chart.raw.size(), 5)
	assert_eq(page.labels().size(), 5, "a label for each point and no more")
	var months: PackedInt64Array = park.history.monthly("month")
	var last_label: String = "%s Y%d" % [UiKit.MONTHS[(park.clock.start_month + int(months[11])) % 12], (park.clock.start_month + int(months[11])) / 12 + 1]
	assert_eq(page.labels()[4], last_label, "the last point is the last month")
	var first_month: int = int(months[7])
	assert_eq(page.labels()[0], "%s Y%d" % [UiKit.MONTHS[(park.clock.start_month + first_month) % 12], (park.clock.start_month + first_month) / 12 + 1])
	for value: int in page.chart.raw:
		assert_true(value > 0, "never a zero for a month that was not kept")


func test_the_gate_series_with_no_point_says_it_starts_this_month() -> void:
	_history(3, 1000000, 1000)
	park.history._months["arrived"] = PackedInt64Array()
	var page: UiGraphPage = _page()
	page.choose("arrived", "month")
	assert_null(page.chart)
	assert_true(_text_in(page, "starts with this month"), "the empty state says so")
	assert_true(page.now_label.text.begins_with("This month so far: 0 guests"), page.now_label.text)


func test_a_quiet_winter_month_gives_its_reason_in_the_reading() -> void:
	park.weather.climate = "temperate"
	park.clock.start_month = 0
	_gate_history(3)
	var page: UiGraphPage = _page()
	page.choose("arrived", "month")
	page.chart.read_at(0.0)
	assert_true(page.reading_label.text.contains("Winter: about"), page.reading_label.text)
	assert_true(page.reading_label.text.contains("fewer guests come than in a usual month"), page.reading_label.text)
	# A park with no weather gives only the number.
	park.weather.climate = ""
	page.refresh(true)
	page.chart.read_at(0.0)
	assert_false(page.reading_label.text.contains("fewer"), page.reading_label.text)


func test_a_range_the_series_is_not_kept_for_stays_greyed_and_is_never_taken() -> void:
	_gate_history(4)
	var page: UiGraphPage = _page()
	page.choose("arrived", "month")
	var day_chip: UiButton = page._chips["range_day"]
	assert_true(day_chip.disabled, "Last 96 days is greyed on Arrivals")
	assert_eq(day_chip.reason, "Arrivals is kept by month only.")
	page.choose("", "day")
	assert_eq(page.series_id, "arrived", "the series is not swapped for Cash")
	assert_eq(page.range_id, "month")
	# A series kept by day leaves both ranges open.
	page.choose("cash", "")
	assert_false(page._chips["range_day"].disabled)
