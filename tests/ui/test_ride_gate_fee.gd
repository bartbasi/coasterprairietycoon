# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A park where guests pay at the gate: the ride page keeps its price section and
## says so in words, with a button to the entrance fee. A park that charges on both
## says what the gate takes under the price. The fee card has Suggest and the fair
## value like a ride. The news line comes once.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")
const HOPPER: String = "junior_coaster_meadow_hopper"

var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	park = Fx.park(96, 12)
	park.finance.entrance_fee = 900


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	Probe.reset()
	UiScale.text_scale = 1.0


func _ride() -> Ride:
	var d: TrackDesign = park.defs.designs[HOPPER]
	var res: CommandResult = park.execute(DesignArea.design_place(d.to_dict(), 40, 40, 12, 1))
	assert_true(res.ok, "placed")
	return park.rides.ride(int(res.data["id"])) if res.ok else null


func _panel(r: Ride) -> UiRidePanel:
	var panel: UiRidePanel = UiRidePanel.new(r.id, park, null)
	nodes.append(panel)
	panel.refresh()
	return panel


func test_the_three_admission_modes_on_the_ride_page() -> void:
	var r: Ride = _ride()
	if r == null:
		return
	park.finance.admission = "rides"
	var panel: UiRidePanel = _panel(r)
	assert_true(panel._price_box.visible and not panel._gate_box.visible, "rides: the price, nothing about the gate")
	assert_false(panel._also_gate.visible)
	park.finance.admission = "entrance"
	panel.refresh()
	assert_false(panel._price_box.visible)
	assert_true(panel._gate_box.visible, "gate only: the page says why there is no price")
	assert_eq(panel._gate_words.text, "Rides are free here. Guests pay once at the gate: $9.00.")
	park.finance.admission = "both"
	panel.refresh()
	assert_true(panel._price_box.visible and not panel._gate_box.visible, "both: the price stays")
	assert_true(panel._also_gate.visible)
	assert_eq(panel._also_gate.text, "Guests also pay $9.00 at the gate.")
	park.finance.entrance_fee = 450
	panel.refresh()
	assert_eq(panel._also_gate.text, "Guests also pay $4.50 at the gate.", "it follows the fee")


func test_the_button_is_48_dp_and_reaches_the_fee() -> void:
	var r: Ride = _ride()
	if r == null:
		return
	park.finance.admission = "entrance"
	var panel: UiRidePanel = _panel(r)
	assert_true(panel._gate_button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "48 dp tall")
	assert_eq(panel._gate_button.label, "Change entrance fee")
	var asked: Array = []
	panel.request.connect(func(what: String, id: int) -> void: asked.append([what, id]))
	panel._gate_button.pressed.emit()
	assert_eq(asked, [["entrance_fee", 0]])


func test_the_words_and_the_button_fit_at_150_percent_on_the_cover() -> void:
	var r: Ride = _ride()
	if r == null:
		return
	Probe.use(["cover5", Vector2i(2316, 904), 2.625, 1])
	UiScale.text_scale = 1.5
	park.finance.admission = "entrance"
	var panel: UiRidePanel = _panel(r)
	panel.size = Vector2(UiScale.dp(360.0), UiScale.dp(600.0))
	panel.refresh()
	assert_true(panel._gate_words.autowrap_mode != TextServer.AUTOWRAP_OFF, "the words wrap, none is cut")
	var font: Font = panel._gate_words.get_theme_font(&"font")
	var fsize: int = panel._gate_words.get_theme_font_size(&"font_size")
	var wide: float = font.get_string_size(panel._gate_words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	assert_true(wide > 0.0)
	assert_true(panel._gate_button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "the button stays 48 dp at large text")


func test_the_fee_card_has_suggest_and_the_fair_value() -> void:
	park.finance.admission = "entrance"
	var body: VBoxContainer = VBoxContainer.new()
	nodes.append(body)
	UiEntranceFee.add_to(body, park)
	var stepper: UiStepper = body.find_child("FeeStepper", true, false) as UiStepper
	var suggest: UiButton = body.find_child("FeeSuggest", true, false) as UiButton
	var hint: Label = body.find_child("FeeHint", true, false) as Label
	assert_not_null(stepper)
	assert_not_null(suggest)
	assert_not_null(hint)
	if stepper == null or suggest == null or hint == null:
		return
	var want: int = ParkArea.suggested_fee(park)
	assert_true(want > 0, "the sim has a suggested fee")
	assert_eq(suggest.label, "Suggest %s" % UiKit.price(want))
	assert_true(hint.text.contains(UiKit.price(park.rides.fair_entry(park))), "the fair value: " + hint.text)
	assert_true(suggest.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, "48 dp")
	suggest.pressed.emit()
	assert_eq(park.finance.entrance_fee, want, "Suggest sets the fee")
	assert_eq(stepper.value, want, "and the stepper shows it")
	stepper.changed.emit(want + ParkArea.FEE_STEP)
	assert_eq(park.finance.entrance_fee, want + ParkArea.FEE_STEP, "the stepper sets it too")


func test_the_news_line_is_due_once_and_only_in_a_gate_park() -> void:
	park.finance.admission = "rides"
	assert_false(UiEntranceFee.news_due(park), "no gate fee, no news")
	park.finance.admission = "entrance"
	assert_true(UiEntranceFee.news_due(park))
	assert_eq(UiEntranceFee.news_words(park), "Rides are free. Tap to set the gate price.")
	park.finance.admission = "both"
	assert_true(UiEntranceFee.news_due(park))
	assert_eq(UiEntranceFee.news_words(park), "Guests pay at the gate too. Tap to set it.")
	park.hints_told.append(UiEntranceFee.HINT_ID)
	assert_false(UiEntranceFee.news_due(park), "told once")
