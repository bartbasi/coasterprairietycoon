# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Sets up the staff, graph and notice screens for tests/ui/shots.gd, so its
## audit and screenshots cover them. prepare() changes the park and opens the
## screen; the caller waits for frames and takes the picture.

const SCREENS: PackedStringArray = [
	"graphs_empty", "graphs", "graphs_guests", "staffpage_guard", "staff_duties", "staff_zone",
	"staff_train", "staff_away", "zone_tool", "broken",
]


static func prepare(screen: UiParkScreen, which: String) -> void:
	var park: Park = screen.park
	match which:
		"graphs_empty":
			park.rating.live = true
			screen.open_manage("graphs")
		"graphs":
			park.rating.live = true
			_history(park)
			screen.open_manage("graphs")
			var page: UiGraphPage = _graph_page(screen)
			if page != null and page.chart != null:
				page.chart.read_at(page.chart.size.x * 0.55 if page.chart.size.x > 0.0 else 300.0)
		"graphs_guests":
			park.rating.live = true
			_history(park)
			_days(park)
			screen.open_manage("graphs")
			var day_page: UiGraphPage = _graph_page(screen)
			if day_page != null:
				day_page.choose("guests", "day")
		"staffpage_guard":
			_staff(park)
			screen.open_manage("staff")
		"staff_duties":
			var id: int = _staff(park)[0]
			park.execute(StaffArea.staff_duty(id, "sweep_litter", false))
			screen.open_panel("staff", id)
			_tab(screen, 1)
		"staff_zone":
			var ids: Array[int] = _staff(park)
			park.execute(StaffArea.staff_zone(ids[0], [[3, 3], [4, 3], [3, 4], [4, 4]]))
			screen.open_panel("staff", ids[0])
			_tab(screen, 2)
			var panel: UiStaffPanel = screen.panels[0] as UiStaffPanel
			panel.copy_toggle.pressed.emit()
		"staff_train":
			var train_id: int = _staff(park)[1]
			screen.open_panel("staff", train_id)
			_tab(screen, 3)
		"staff_away":
			var away_id: int = _staff(park)[2]
			park.execute(StaffArea.staff_train(away_id))
			var guard: int = 0
			while not StaffStore.is_away(park.staff.member(away_id)) and guard < 4000:
				for i: int in 20:
					park.tick()
				guard += 20
			screen.open_panel("staff", away_id)
			_tab(screen, 3)
		"zone_tool":
			var zone_id: int = _staff(park)[0]
			# Weather on, for the widest row under the cash chip.
			if not park.weather.is_on():
				park.weather.start(park, "temperate")
			screen.tools.start_zone(zone_id)
			var w: World = park.world
			var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * 6
			var cell: Vector2i = tile / StaffStore.ZONE_CELL
			for dx: int in range(-1, 3):
				for dy: int in range(-1, 2):
					screen.tools.zoner.cells[(cell.y + dy) * StaffStore.ZONE_ROW + cell.x + dx] = true
			screen.tools.zoner.set_adding(true)
		"broken":
			_staff(park)
			var node_id: int = 0
			for pid: int in park.world.paths.ids:
				if park.world.paths.node(pid).kind == PathNode.KIND_PATH:
					node_id = pid
					break
			park.world.set_item(node_id, 0, "bench", false, 0, 0)
			park.world.break_item(node_id, 0)
			screen._broken.add(node_id * 4, park.clock.tick - 1000)
			screen._tell_broken()
			screen.show_path_item(node_id)


## A handyman, a mechanic and a guard, with vandalism on. Returns their ids.
static func _staff(park: Park) -> Array[int]:
	park.staff.vandalism = true
	var out: Array[int] = []
	for kind: String in ["handyman", "mechanic", "security"]:
		var found: int = 0
		for id: int in park.staff.ids:
			if park.staff.member(id).kind == kind:
				found = id
				break
		if found == 0:
			var outcome: CommandResult = park.execute(StaffArea.staff_hire(kind))
			found = int(outcome.data.get("id", 0))
		out.append(found)
	return out


static func _tab(screen: UiParkScreen, index: int) -> void:
	if not screen.panels.is_empty():
		screen.panels[0].select_tab(index)


## Months of cash that dips below zero and climbs back, with park value, guests
## and a rating that moves.
static func _history(park: Park) -> void:
	var cash: Array[int] = [2000000, 1200000, 300000, -400000, -150000, 600000, 1500000, 2400000]
	for i: int in cash.size():
		park.clock.tick = (park.clock.month_count() + 1) * SimClock.TICKS_PER_MONTH - 1
		park.finance.cash = cash[i]
		park.rating.value = 480 + i * 40 + (i % 3) * 25
		park.guests.in_park = 80 + i * 55
		park.history.month_guest_sum = park.guests.in_park
		park.history.month_guest_days = 1
		park.history.end_month(park)
		park.clock.tick += 1


static func _days(park: Park) -> void:
	for i: int in 30:
		park.clock.tick = (park.clock.day_count() + 1) * SimClock.TICKS_PER_DAY - 1
		park.guests.in_park = 150 + (i * 13) % 90 + i * 4
		park.history.end_day(park)
		park.clock.tick += 1


static func _graph_page(screen: UiParkScreen) -> UiGraphPage:
	for layer: Control in screen.layers:
		var manage: UiManageScreen = layer as UiManageScreen
		if manage != null and manage._content.get_child_count() > 0:
			return manage._content.get_child(0) as UiGraphPage
	return null
