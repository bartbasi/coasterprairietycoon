# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Views popover rows, the overlay legend chip, the new settings and the
## news that can be muted (UX 7.6, DESIGN 21.3 and 21.5).

const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var _keep: Array[Node] = []


func before_each() -> void:
	UiSettings.persist = false
	UiSettings.high_contrast = false
	UiSettings.pause_on_breakdown = false
	UiSettings.edge_scroll = false
	UiSettings.muted_news = PackedStringArray()


func after_each() -> void:
	for node: Node in _keep:
		if is_instance_valid(node):
			node.free()
	_keep.clear()
	UiSettings.high_contrast = false
	UiSettings.pause_on_breakdown = false
	UiSettings.edge_scroll = false
	UiSettings.muted_news = PackedStringArray()
	UiSettings.persist = true
	Probe.reset()
	UiScale.k = 1.0
	UiSettings.text_percent = 100
	UiSettings.apply_scale()


func test_the_popover_lists_heights_then_every_overlay_once() -> void:
	var extras: UiViewExtras = UiViewExtras.new()
	_keep.append(extras)
	var rows: Array[Dictionary] = extras.rows()
	assert_eq(rows.size(), 9, "Ride heights and eight overlay rows")
	assert_eq(str(rows[0]["label"]), "Ride heights")
	var labels: PackedStringArray = PackedStringArray()
	for row: Dictionary in rows:
		labels.append(str(row["label"]))
	for word: String in ["No overlay", "Guest happiness", "Litter and vomit", "Queue waits", "Patrol zones", "Scenery value", "Land ownership", "Lit paths"]:
		assert_true(labels.has(word), word)
	var active: int = 0
	for row: Dictionary in rows:
		active += 1 if bool(row["active"]) else 0
	assert_eq(active, 1, "one overlay is active: none at the start")
	assert_true(bool(rows[1]["active"]))


func test_picking_an_overlay_makes_it_the_active_row_and_shows_the_legend() -> void:
	var extras: UiViewExtras = UiViewExtras.new()
	_keep.append(extras)
	(extras.rows()[2]["call"] as Callable).call()
	assert_eq(extras.overlay, &"happiness")
	var rows: Array[Dictionary] = extras.rows()
	assert_true(bool(rows[2]["active"]))
	assert_false(bool(rows[1]["active"]))
	assert_not_null(extras.legend, "the legend chip is there")
	assert_eq(extras.legend.label, "Guest happiness")
	assert_eq(extras.legend.sub_label, "Faces show mood")
	extras.legend.pressed.emit()
	assert_eq(extras.overlay, &"", "a tap on the chip turns the overlay off")
	assert_true(extras.legend == null or not is_instance_valid(extras.legend) or extras.legend.is_queued_for_deletion())


func test_every_overlay_has_a_second_signal_in_words() -> void:
	for item: Dictionary in UiViewExtras.OVERLAYS:
		if item["kind"] == &"":
			continue
		assert_false(str(item["second"]).is_empty(), str(item["label"]))


func test_heights_toggle_and_an_unknown_overlay() -> void:
	var extras: UiViewExtras = UiViewExtras.new()
	_keep.append(extras)
	(extras.rows()[0]["call"] as Callable).call()
	assert_true(extras.heights_on)
	assert_true(bool(extras.rows()[0]["active"]))
	extras.set_overlay(&"nonsense")
	assert_eq(extras.overlay, &"", "an unknown kind falls back to none")


func test_muting_never_touches_objective_or_crash_news() -> void:
	var muted: PackedStringArray = UiNewsKinds.ids()
	for event: String in ["scenario.won", "scenario.lost", "ride.crashed"]:
		assert_false(UiNewsKinds.is_muted(event, muted), event)
	for event: String in ["ride.broke", "vip.arrived", "finance.month_closed", "park.award"]:
		assert_true(UiNewsKinds.is_muted(event, muted), event)
	assert_false(UiNewsKinds.is_muted("ride.broke", PackedStringArray()))
	assert_false(UiNewsKinds.is_muted("ride.broke", PackedStringArray(["months"])))


func test_new_settings_fall_back_and_unknown_news_kinds_are_dropped() -> void:
	UiSettings.apply({"high_contrast": "yes", "pause_on_breakdown": 1, "edge_scroll": [], "muted_news": "all"})
	assert_false(UiSettings.high_contrast)
	assert_false(UiSettings.pause_on_breakdown)
	assert_false(UiSettings.edge_scroll)
	assert_eq(UiSettings.muted_news.size(), 0)
	UiSettings.apply({"high_contrast": true, "pause_on_breakdown": true, "edge_scroll": true, "muted_news": ["breakdowns", "nonsense", 3, "breakdowns", "months"]})
	assert_true(UiSettings.high_contrast)
	assert_true(UiSettings.pause_on_breakdown)
	assert_true(UiSettings.edge_scroll)
	assert_eq(UiSettings.muted_news, PackedStringArray(["breakdowns", "months"]))
	assert_eq(UiSettings.edge_scroll_active(), OS.get_name() == "Windows")


func test_the_settings_panel_has_the_new_rows() -> void:
	var panel: UiSettingsPanel = UiSettingsPanel.new()
	_keep.append(panel)
	var words: PackedStringArray = PackedStringArray()
	for button: UiButton in Probe.buttons(panel):
		words.append(button.label)
	assert_true(words.has("Default") and words.has("High contrast"), "the overlay palette")
	assert_true(words.has("Pause on breakdown: Off"))
	assert_eq(words.has("Edge scrolling: Off"), OS.get_name() == "Windows", "edge scrolling on Windows only")
	assert_true(words.has("Breakdowns: On"), "every news kind can be switched")
	assert_true(words.has("Month ends: On"))
	for button: UiButton in Probe.buttons(panel):
		if button.label == "Breakdowns: On":
			button.pressed.emit()
	assert_true(UiSettings.muted_news.has("breakdowns"))
	for button: UiButton in Probe.buttons(panel):
		if button.label == "High contrast":
			button.pressed.emit()
	assert_true(UiSettings.high_contrast)


func test_a_long_popover_scrolls_inside_the_safe_area() -> void:
	for device: Array in Probe.DEVICES:
		for percent: int in [100, 200]:
			Probe.use(device)
			UiSettings.text_percent = percent
			UiSettings.apply_scale()
			var extras: UiViewExtras = UiViewExtras.new()
			var rows: Array[Dictionary] = extras.rows()
			extras.free()
			rows.append({"label": "Underground", "icon": "land"})
			rows.append({"label": "Look left", "icon": "rot_l"})
			rows.append({"label": "Look right", "icon": "rot_r"})
			var popover: UiPopover = UiPopover.new(Rect2(), rows)
			_keep.append(popover)
			var safe: Rect2 = Probe.safe(device)
			var wanted: float = popover.rows_box.get_combined_minimum_size().y
			var shown: float = UiPopover.list_height(wanted, safe)
			assert_true(shown + UiScale.dp(12.0) <= safe.size.y, "%s %d%%: the list %f and its card fit in %f" % [device[0], percent, shown, safe.size.y])
			if wanted > safe.size.y - UiScale.dp(36.0):
				assert_true(shown < wanted, "%s %d%%: a list that is too tall scrolls" % [device[0], percent])
			for button: UiButton in Probe.buttons(popover):
				assert_true(button.get_combined_minimum_size().y >= UiScale.dp(48.0) - 0.5, "rows are touch targets")
