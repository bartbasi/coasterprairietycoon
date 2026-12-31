# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The staff panel, the path panel, the zone chips, the staff list and the graph
## page: every button asks for at least 48 dp each way on each device, at normal
## and largest text. Where things really land on screen is checked by the
## screenshot tool's audit.

const Probe = preload("res://tests/ui/layout_probe.gd")

var park: Park
var defs: DefLibrary
var nodes: Array[Node] = []


func before_each() -> void:
	defs = DefLoader.new().load_all()
	park = Park.new(defs, 51)
	park.scenario.start(park, defs.scenario("clover_meadow_slice"))
	park.execute(ParkArea.park_open(true))
	park.staff.vandalism = true


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	Probe.reset()
	UiScale.k = 1.0


func _check(node: Node, what: String, device: Array, text: float) -> int:
	var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
	var count: int = 0
	for button: UiButton in Probe.buttons(node):
		count += 1
		var need: Vector2 = button.custom_minimum_size
		var label: String = button.label if not button.label.is_empty() else str(button.icon)
		assert_true(need.x >= minimum and need.y >= minimum, "%s %s at %d%%: '%s' asks for %s px, wants %.0f" % [device[0], what, roundi(text * 100.0), label, str(need), minimum])
	return count


func test_staff_panel_every_tab() -> void:
	for device: Array in Probe.DEVICES:
		for text: float in [1.0, 2.0]:
			Probe.use(device)
			UiScale.text_scale = text
			var other: int = int(park.execute(StaffArea.staff_hire("handyman")).data["id"])
			var id: int = int(park.execute(StaffArea.staff_hire("handyman")).data["id"])
			park.execute(StaffArea.staff_zone(id, [[1, 1]]))
			var panel: UiStaffPanel = UiStaffPanel.new(id, park, null)
			nodes.append(panel)
			panel.copy_toggle.pressed.emit()
			var count: int = 0
			for tab: int in panel.pages.size():
				panel.select_tab(tab)
				count += _check(panel, "staff panel tab %d" % tab, device, text)
			assert_true(count > 8, "the panel has buttons")
			park.execute(StaffArea.staff_fire(id))
			park.execute(StaffArea.staff_fire(other))


func test_path_panel() -> void:
	for device: Array in Probe.DEVICES:
		Probe.use(device)
		var node_id: int = 0
		for pid: int in park.world.paths.ids:
			if park.world.paths.node(pid).kind == PathNode.KIND_PATH:
				node_id = pid
				break
		park.world.set_item(node_id, 0, "bench", false, 0, 0)
		var panel: UiPathPanel = UiPathPanel.new(node_id, park, null)
		nodes.append(panel)
		_check(panel, "path panel", device, 1.0)


func test_zone_bar() -> void:
	for device: Array in Probe.DEVICES:
		for text: float in [1.0, 2.0]:
			Probe.use(device)
			UiScale.text_scale = text
			var form: int = UiScale.form_of(Vector2(device[1]) / float(device[2]))
			for mirror: bool in [false, true]:
				var bar: UiZoneBar = UiZoneBar.new()
				nodes.append(bar)
				bar.rebuild(form, mirror)
				bar.visible = true
				assert_eq(_check(bar, "zone bar", device, text), 4, "four chips")


func test_manage_staff_and_graphs_pages() -> void:
	for device: Array in Probe.DEVICES:
		for text: float in [1.0, 2.0]:
			Probe.use(device)
			UiScale.text_scale = text
			park.execute(StaffArea.staff_hire("handyman"))
			park.rating.live = true
			for i: int in 3:
				park.clock.tick = (park.clock.month_count() + 1) * SimClock.TICKS_PER_MONTH - 1
				park.history.end_month(park)
				park.clock.tick += 1
			for tab: String in ["staff", "graphs"]:
				var manage: UiManageScreen = UiManageScreen.new(park, tab)
				nodes.append(manage)
				assert_true(_check(manage, "manage %s" % tab, device, text) > 3)
