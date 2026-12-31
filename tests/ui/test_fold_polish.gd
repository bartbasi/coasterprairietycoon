# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Small faults from the fourth finger round: the greyed "End the special" says
## why under the button, the inner screen's hinge band (UX 2.6) holds no Play
## button and no button of the connect card, and the numbers of a panel page
## keep a gap to the scroll bar.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	UiScale.k = 2.316
	park = Fx.park(64)
	park.scenario.def = ScenarioDef.new()
	park.scenario.def.id = "test_park"
	park.scenario.def.climate = "temperate"


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	Probe.reset()
	UiScale.k = 1.0


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _stall_panel(id: int) -> UiStallPanel:
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	return _keep(UiStallPanel.new(id, park, host)) as UiStallPanel


func test_a_grey_end_the_special_says_why_under_the_button() -> void:
	park.clock.tick = 2 * SimClock.TICKS_PER_MONTH
	var made: CommandResult = park.execute(RideArea.stall_place("burger_stall", 30, 30, 0))
	var stall: Stall = park.stalls.stall(int(made.data.get("id", 0)))
	var menu: UiStallMenu = _keep(UiStallMenu.new(_stall_panel(stall.id), stall)) as UiStallMenu
	assert_not_null(menu.special_why)
	assert_false(menu.special_why.visible, "nothing to say while the button works")
	menu.special_button.pressed.emit()
	assert_true(menu.special_button.disabled)
	assert_true(menu.special_why.visible, "the reason shows under the button")
	assert_true(menu.special_why.text.contains("once a day"), menu.special_why.text)
	assert_eq(menu.special_why.text, menu.special_button.reason, "the same words as the tap hint")
	var order: Array[Node] = menu.get_children()
	assert_eq(order.find(menu.special_why), order.find(menu.special_button) + 1, "right under the button")
	park.clock.tick += SimClock.TICKS_PER_DAY
	menu.refresh()
	assert_false(menu.special_why.visible, "tomorrow it can end, and the line goes")


func test_a_page_keeps_a_gap_between_its_numbers_and_the_scroll_bar() -> void:
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 20, 20, 0))
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	var panel: UiRidePanel = _keep(UiRidePanel.new(int(made.data.get("id", 0)), park, host)) as UiRidePanel
	var gaps: Array[Node] = panel.find_children("PageGap", "MarginContainer", true, false)
	assert_eq(gaps.size(), 1)
	if gaps.size() == 1:
		var gap: MarginContainer = gaps[0] as MarginContainer
		assert_true(gap.get_theme_constant(&"margin_right") >= roundi(UiScale.dp(10.0)), "a gap of %d px" % gap.get_theme_constant(&"margin_right"))
		assert_true(gap.get_parent() is ScrollContainer, "inside the scroll list")


func test_a_card_with_buttons_steps_out_of_the_hinge_band() -> void:
	var screen_dp: Vector2 = Vector2(829.0, 690.0)
	assert_true(UiScale.has_hinge_band(screen_dp))
	var band: Vector2 = UiScale.hinge_band(screen_dp.y)
	var safe: Rect2 = Rect2(Vector2.ZERO, screen_dp * UiScale.k)
	for tall: float in [180.0, 240.0, 300.0]:
		var modal: UiModal = _keep(UiModal.new()) as UiModal
		modal.avoid_hinge = true
		modal.card.size = Vector2(UiScale.dp(440.0), UiScale.dp(tall))
		modal.card.position = safe.position + (safe.size - modal.card.size) * 0.5
		modal._clear_of_hinge(safe, screen_dp)
		var top: float = modal.card.position.y
		var bottom: float = top + modal.card.size.y
		assert_true(top >= UiScale.dp(band.y) or bottom <= UiScale.dp(band.x), "a %.0f dp card is out of the band: %.0f to %.0f dp" % [tall, top / UiScale.k, bottom / UiScale.k])
		assert_true(safe.encloses(Rect2(modal.card.position, modal.card.size)), "and inside the screen")
	# A screen with no hinge band leaves the card where it is.
	var wide: Vector2 = Vector2(1280.0, 720.0)
	var plain: UiModal = _keep(UiModal.new()) as UiModal
	plain.avoid_hinge = true
	plain.card.size = Vector2(UiScale.dp(440.0), UiScale.dp(200.0))
	plain.card.position = Vector2(100.0, 200.0)
	plain._clear_of_hinge(Rect2(Vector2.ZERO, wide * UiScale.k), Vector2(2000.0, 600.0))
	assert_eq(plain.card.position, Vector2(100.0, 200.0), "no band, no move")


func test_the_front_door_buttons_start_under_the_hinge_band() -> void:
	var door: UiFrontDoor = _keep(UiFrontDoor.new(false)) as UiFrontDoor
	door._arrange(false, true)
	var band: Vector2 = UiScale.hinge_band(690.0)
	var column: BoxContainer = door.play_button.get_parent() as BoxContainer
	assert_not_null(column)
	var y: float = UiScale.dp(8.0)
	var separation: float = float(column.get_theme_constant(&"separation"))
	for child: Node in column.get_children():
		if child == door.play_button:
			break
		var item: Control = child as Control
		if item != null and item.visible:
			y += item.get_combined_minimum_size().y + separation
	assert_true(y >= UiScale.dp(band.y), "Play starts at %.0f dp, the band ends at %.0f" % [y / UiScale.k, band.y])
	# The name stays above the band.
	var sky: Control = door.title.get_parent() as Control
	assert_true(UiScale.dp(8.0) + sky.get_combined_minimum_size().y <= UiScale.dp(band.x) + 1.0, "the name is above the band")
	# Back to the plain stack when the screen has no band.
	door._arrange(false, false)
	assert_false(door.title.get_parent() is CenterContainer)


func test_a_card_too_tall_for_either_side_stays_where_it_was() -> void:
	var screen_dp: Vector2 = Vector2(829.0, 690.0)
	var safe: Rect2 = Rect2(Vector2.ZERO, screen_dp * UiScale.k)
	var modal: UiModal = _keep(UiModal.new()) as UiModal
	modal.card.size = Vector2(UiScale.dp(440.0), UiScale.dp(330.0))
	modal.card.position = safe.position + (safe.size - modal.card.size) * 0.5
	var before: Vector2 = modal.card.position
	modal._clear_of_hinge(safe, screen_dp)
	assert_eq(modal.card.position, before)


func test_a_short_screen_with_a_band_does_not_arrange_again_at_every_resize() -> void:
	var door: UiFrontDoor = _keep(UiFrontDoor.new(false)) as UiFrontDoor
	# 500 dp tall: short, and a band applies. Side by side has no band shift.
	door.fit_height(500.0, true)
	var column: Node = door.play_button.get_parent()
	for i: int in 4:
		door.fit_height(500.0 + float(i), true)
	assert_eq(door.play_button.get_parent(), column, "the same column, not a new one each time")
	# A tall screen with a band, too.
	door.fit_height(690.0, true)
	var tall: Node = door.play_button.get_parent()
	door.fit_height(691.0, true)
	assert_eq(door.play_button.get_parent(), tall)
