# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A failed test offers the repair of TrackArea.repair as a suggestion, with
## its price, on the test card and in the ride panel. One tap runs it as one
## undo step and starts a new test at once.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const FIRST: Array = ["straight", "straight", "bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0",
	"slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0",
	"straight", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "curve_small_r", "curve_large_l", "curve_medium_r",
	"curve_large_r", "straight", "curve_small_l"]

var park: Park
var ride: Ride
var nodes: Array[Node] = []


func before_each() -> void:
	park = Fx.park(64)
	ride = Fx.layout(park, 30, 30, 0, FIRST.duplicate(), false)
	assert_not_null(ride, "the first coaster builds")
	if ride != null:
		Fx.run_test(park, ride.id)


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()


func test_the_test_card_offers_the_repair_with_its_price() -> void:
	if ride == null:
		return
	var fix: Dictionary = TrackArea.repair(park, ride.id)
	assert_false(fix.is_empty())
	var card: UiTestCard = UiTestCard.new(park, ride, false)
	nodes.append(card)
	var button: UiButton = card.find_child("FixButton", true, false) as UiButton
	assert_not_null(button, "a main button for the repair")
	var price: int = park.check(fix["command"]).cost
	assert_true(price > 0)
	assert_eq(button.label, "Make this climb a lift, %s" % UiKit.money(price))
	# With the engineer's two choices above it, the repair is a smaller third button.
	assert_eq(button.look, UiButton.Look.NORMAL)
	var asked: Array[int] = []
	card.fix_requested.connect(func(id: int) -> void: asked.append(id))
	button.pressed.emit()
	assert_eq(asked, [ride.id])


func test_the_ride_panel_shows_the_same_button_and_asks_the_screen() -> void:
	if ride == null:
		return
	var panel: UiRidePanel = UiRidePanel.new(ride.id, park, null)
	nodes.append(panel)
	panel.refresh()
	var button: UiButton = panel._fix
	if panel.engineer_offer != null:
		assert_false(button.visible, "not while the engineer works out his price")
		# He asks more than the repair costs, so the repair is the cheaper choice.
		UiEngineerDesk.work(park, ride.id, true)
		var job: UiEngineerDesk.Job = UiEngineerDesk._jobs.get(ride.id) as UiEngineerDesk.Job
		job.engineer.plan["cost"] = int(park.check(TrackArea.repair(park, ride.id)["command"]).cost) + 5000
		var steps: Array = ((job.engineer.plan["command"] as Dictionary).get("steps", []) as Array).duplicate()
		steps.append({"type": "track_modify", "ride": ride.id, "segment": 1, "modifier": "brake", "brake_speed": 20})
		(job.engineer.plan["command"] as Dictionary)["steps"] = steps
		panel.refresh()
	assert_true(button.visible)
	assert_eq(button.label, UiTestCard.fix_label(park, TrackArea.repair(park, ride.id)))
	var asked: Array = []
	panel.request.connect(func(what: String, id: int) -> void: asked.append([what, id]))
	button.pressed.emit()
	assert_eq(asked, [["fix", ride.id]])


func test_no_repair_no_button_and_show_piece_stays() -> void:
	if ride == null:
		return
	# After the chain and the brakes the lap passes: nothing to repair.
	assert_true(park.execute(TrackArea.repair(park, ride.id)["command"]).ok)
	Fx.run_test(park, ride.id)
	var brakes: Dictionary = TrackArea.repair(park, ride.id)
	if not brakes.is_empty():
		assert_true(park.execute(brakes["command"]).ok)
		Fx.run_test(park, ride.id)
	var panel: UiRidePanel = UiRidePanel.new(ride.id, park, null)
	nodes.append(panel)
	panel.refresh()
	assert_false(panel._fix.visible, "nothing to repair")


func test_one_tap_fixes_and_tests_again_at_once() -> void:
	if ride == null:
		return
	var screen: UiParkScreen = UiParkScreen.new()
	nodes.append(screen)
	assert_eq(screen.start_test(park.defs, null, park), "")
	screen.set_speed(0)
	var fix: Dictionary = TrackArea.repair(park, ride.id)
	var cash: int = park.finance.cash
	screen.fix_and_test(ride.id)
	for k: int in 12:
		assert_true(ride.track.segments[k].flags & TrackSegment.FLAG_LIFT != 0 or k < 7, "the climb has its chain")
	assert_true(park.finance.cash < cash, "it was paid for")
	assert_eq(ride.state, Ride.State.TESTING, "a new test started at once")
	assert_true(screen.runner.speed > 0, "and the game runs, so it can finish")
	assert_true(screen.tools.can_undo(), "one undo step")
	assert_false(fix.is_empty())


func test_the_why_line_does_not_say_the_button_again() -> void:
	assert_eq(UiTestCard.without_repair("The train came in too fast. Add brakes before the station.", "Add brakes before the station"), "The train came in too fast.")
	assert_eq(UiTestCard.without_repair("A train rolled back on piece 19. Make this climb a lift.", "Make this climb a lift"), "A train rolled back on piece 19.")
	assert_eq(UiTestCard.without_repair("The test did not finish.", "Fix track"), "The test did not finish.")
	assert_eq(UiTestCard.without_repair("Only sentence.", "Only sentence"), "Only sentence.")
