# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A broken ride with no mechanic on staff: its page has one button that hires a mechanic,
## with the monthly wage in it, and the next step line says the same.

var nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()


func test_the_ride_page_hires_a_mechanic_in_one_tap_with_the_wage_in_the_button() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenario("s02_brookside_commons"))
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var ride: Ride = null
	for r: int in range(3, 10):
		for dx: int in range(-r, r + 1):
			var at: Vector2i = gate.tile + Vector2i(dx, r)
			if ride == null and park.execute(RideArea.ride_place("carousel", at.x, at.y, 0)).ok:
				ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	assert_not_null(ride)
	ride.state = Ride.State.BROKEN
	var panel: UiRidePanel = UiRidePanel.new(ride.id, park, null)
	nodes.append(panel)
	panel.refresh()
	assert_true(panel._hire.visible)
	var fee: int = park.check(StaffArea.staff_hire("mechanic")).cost
	assert_eq(panel._hire.label, "Hire a mechanic, %s" % ToolText.money(fee))
	assert_eq(panel._hire_then.text, "Then %s a month." % ToolText.money(park.staff.wage("mechanic", 1)))
	assert_true(panel._hire_then.visible)
	var cash: int = park.finance.cash
	panel._hire.pressed.emit()
	assert_eq(park.staff.count_of("mechanic"), 1, "one tap hires")
	assert_eq(cash - park.finance.cash, fee, "the fee shown is the fee charged")
	assert_false(panel._hire.visible, "the button has done its work and leaves")


func test_without_money_there_is_no_fee_and_no_wage_line() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenario("s02_brookside_commons"))
	park.finance.enabled = false
	assert_eq(NextStep.hire_button(park, "mechanic"), "Hire a mechanic")
	assert_eq(NextStep.hire_then(park, "mechanic"), "")


func test_with_cash_below_zero_the_button_is_grey_with_the_reason() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenario("s02_brookside_commons"))
	var gate: PathNode = park.world.paths.node(park.world.gate_node)
	var ride: Ride = null
	for r: int in range(3, 10):
		for dx: int in range(-r, r + 1):
			var at: Vector2i = gate.tile + Vector2i(dx, r)
			if ride == null and park.execute(RideArea.ride_place("carousel", at.x, at.y, 0)).ok:
				ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	ride.state = Ride.State.BROKEN
	park.finance.cash = -100
	var panel: UiRidePanel = UiRidePanel.new(ride.id, park, null)
	nodes.append(panel)
	panel.refresh()
	assert_true(panel._hire.disabled)
	assert_false(panel._hire.reason.is_empty())
