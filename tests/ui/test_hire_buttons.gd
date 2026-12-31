# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every button and line that hires says the fee the hire takes, and the wage after it,
## and the fee shown is the fee charged. Staff page, next step line, goal line, ride page.

var nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()


func _park() -> Park:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenario("s02_brookside_commons"))
	park.staff.vandalism = true
	return park


func _buttons(node: Node, out: Array[UiButton]) -> void:
	for child: Node in node.get_children():
		if child is UiButton:
			out.append(child)
		_buttons(child, out)


func test_every_hire_button_shows_the_fee_that_is_charged() -> void:
	for kind: String in ["handyman", "mechanic", "entertainer", "security"]:
		var park: Park = _park()
		var wage: String = "Then %s a month." % ToolText.money(park.staff.wage(kind, 1))
		var want: String = ""
		# The Staff page button.
		var manage: UiManageScreen = UiManageScreen.new(park, "staff")
		nodes.append(manage)
		var found: Array[UiButton] = []
		_buttons(manage, found)
		var staff_button: UiButton = null
		for b: UiButton in found:
			if b.label.begins_with("Hire %s" % NextStep.hire_name(kind)):
				staff_button = b
		assert_not_null(staff_button, "%s: a Staff page button" % kind)
		if staff_button == null:
			continue
		assert_eq(staff_button.sub_label, wage, kind)
		# A line of the next step and of the goal: built the way both build them, then priced.
		var line: Dictionary = NextStep.priced(park, NextStep._entry("x", "Text.", "Hire", "hire", 0, kind))
		var goal: Dictionary = NextStep.priced(park, NextStep._entry("goal:staff", "Hire %s." % NextStep.hire_name(kind), "Hire", "hire", 0, kind))
		assert_eq(str(line["button"]), staff_button.label, "%s: the line says what the page says" % kind)
		assert_eq(str(goal["button"]), staff_button.label, kind)
		assert_true(str(line["text"]).ends_with(wage), str(line["text"]))
		assert_eq(NextStep.priced(park, line), line, "priced once")
		# The charge.
		var cash: int = park.finance.cash
		staff_button.pressed.emit()
		var charged: int = cash - park.finance.cash
		assert_true(charged > 0, "%s: the fee was taken" % kind)
		want = "Hire %s, %s" % [NextStep.hire_name(kind), ToolText.money(charged)]
		assert_eq(staff_button.label, want, "%s: the fee shown is the fee charged" % kind)
		assert_eq(charged, StaffStore.HIRE_FEE)
	# The ride page shows the mechanic's fee the same way.
	var park2: Park = _park()
	var gate: PathNode = park2.world.paths.node(park2.world.gate_node)
	var ride: Ride = null
	for r: int in range(3, 10):
		for dx: int in range(-r, r + 1):
			var at: Vector2i = gate.tile + Vector2i(dx, r)
			if ride == null and park2.execute(RideArea.ride_place("carousel", at.x, at.y, 0)).ok:
				ride = park2.rides.ride(park2.rides.ids[park2.rides.ids.size() - 1])
	assert_not_null(ride)
	ride.state = Ride.State.BROKEN
	var panel: UiRidePanel = UiRidePanel.new(ride.id, park2, null)
	nodes.append(panel)
	panel.refresh()
	assert_eq(panel._hire.label, NextStep.hire_button(park2, "mechanic"))
	var before: int = park2.finance.cash
	panel._hire.pressed.emit()
	assert_eq(panel._hire.label.ends_with(ToolText.money(before - park2.finance.cash)), true)


func test_without_money_no_hire_line_has_a_fee() -> void:
	var park: Park = _park()
	park.finance.enabled = false
	for kind: String in ["handyman", "mechanic", "entertainer", "security"]:
		var line: Dictionary = NextStep.priced(park, NextStep._entry("x", "Text.", "Hire", "hire", 0, kind))
		assert_eq(str(line["button"]), "Hire %s" % NextStep.hire_name(kind))
		assert_eq(str(line["text"]), "Text.")
	var manage: UiManageScreen = UiManageScreen.new(park, "staff")
	nodes.append(manage)
	assert_false(manage.hire_blurb().contains("costs"))
