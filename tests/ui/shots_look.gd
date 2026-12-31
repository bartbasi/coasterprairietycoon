# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Sets up the look screens (colors of rides, stalls and coasters, program and
## music) for tests/ui/shots.gd, so its audit and screenshots cover them. They
## are not in the default list: use --screens=look_ride,look_picker,...

const TrackFx: GDScript = preload("res://tests/track/track_fixtures.gd")
const SCREENS: PackedStringArray = ["look_ride", "look_ride_painted", "look_picker", "look_picker_all", "look_picker_set", "look_stall", "look_style", "look_tray", "look_tray_picker", "look_extras", "look_overhaul", "look_stall_menu", "look_records", "look_badge", "look_status", "look_night", "look_sign", "look_sign_box", "look_cars"]

## A ride that can take a program and a tune, standing in for the real one.
class FakeRide:
	extends RefCounted
	var def: RideDef = null
	var power: int = 3
	var music: int = 2


## A sandbox park with a carousel (or two) and a burger stall, their slots
## named in case the shipped definitions do not name them yet. Returns the
## park screen with its first panel open on the Look tab.
static func park(shell: UiAppShell, which: String, tree: SceneTree) -> UiParkScreen:
	if shell.park_screen != null and is_instance_valid(shell.park_screen):
		shell._free_park()
		await tree.process_frame
		await tree.process_frame
	shell._begin_new("sandbox_meadow")
	for i: int in 4:
		await tree.process_frame
	var screen: UiParkScreen = shell.park_screen
	screen.set_speed(0)
	var park_now: Park = screen.park
	_name_slots(park_now)
	var w: World = park_now.world
	var spot: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * 14
	var site: Vector3 = Vector3(spot.x * World.TILE + 2.0, 0.0, spot.y * World.TILE + 2.0)
	site.y = w.ground_at(site.x, site.z)
	screen.view.camera().focus_on(site, true)
	match which:
		"look_tray", "look_tray_picker":
			await _tray(screen, which, tree)
		"look_style":
			_style_card(screen)
		"look_stall_menu":
			var shop: CommandResult = park_now.execute(RideArea.stall_place("burger_stall", spot.x, spot.y, 0))
			screen.open_panel("stall", int(shop.data.get("id", 0)))
			await tree.process_frame
			_open_tab(screen, "Extras")
		"look_cars":
			# A coaster that lists more than one train look: the Cars row shows.
			var coaster_id: int = TrackFx.start(park_now, spot.x, spot.y, 0, 0, 6, "wooden_coaster")
			screen.open_panel("ride", coaster_id)
			await tree.process_frame
			_open_look(screen)
			await tree.process_frame
			await tree.process_frame
			for row: Node in screen.panels.back().find_children("*", "UiCarsRow", true, false):
				var holder: Node = row.get_parent()
				while holder != null and not (holder is ScrollContainer):
					holder = holder.get_parent()
				if holder != null:
					(holder as ScrollContainer).ensure_control_visible(row as Control)
		"look_sign", "look_sign_box":
			var sign_made: CommandResult = park_now.execute(WorldArea.scenery_place("text_sign", spot.x, spot.y, 0))
			var sign_id: int = int(sign_made.data.get("id", 0))
			park_now.execute(WorldArea.scenery_text(sign_id, "Rides this way"))
			screen.open_panel("scenery", sign_id)
			await tree.process_frame
			for panel: UiInfoPanel in screen.panels:
				if panel is UiSceneryPanel and which == "look_sign_box":
					(panel as UiSceneryPanel).write_words()
			await tree.process_frame
		"look_records", "look_badge", "look_status":
			var holder: CommandResult = park_now.execute(RideArea.ride_place("carousel", spot.x, spot.y, 0))
			var holder_id: int = int(holder.data.get("id", 0))
			if which != "look_status":
				park_now.records.entries.append({"kind": "fastest", "value": 2750, "ride": holder_id, "name": "Comet Run", "month": 1, "news": 1})
				park_now.records.entries.append({"kind": "tallest", "value": 4200, "ride": 9999, "name": "Old Tower", "month": 0, "news": 0})
			if which != "look_records":
				screen.open_panel("ride", holder_id)
			else:
				screen.open_manage("records")
			await tree.process_frame
		"look_extras", "look_overhaul":
			var one: CommandResult = park_now.execute(RideArea.ride_place("carousel", spot.x, spot.y, 0))
			screen.open_panel("ride", int(one.data.get("id", 0)))
			await tree.process_frame
			_open_tab(screen, "Operation" if which == "look_extras" else "Upkeep")
		"look_stall":
			var made: CommandResult = park_now.execute(RideArea.stall_place("burger_stall", spot.x, spot.y, 0))
			screen.open_panel("stall", int(made.data.get("id", 0)))
			await tree.process_frame
			_open_look(screen)
		_:
			if which == "look_night":
				# Late evening, as in the finger test: the picture must still be lit like day.
				park_now.clock.tick = 8 * DayNight.CYCLE_TICKS + 8400
				for i: int in 60:
					park_now.tick()
			var first: CommandResult = park_now.execute(RideArea.ride_place("carousel", spot.x, spot.y, 0))
			var id: int = int(first.data.get("id", 0))
			if which == "look_picker_all":
				park_now.execute(RideArea.ride_place("carousel", spot.x + 6, spot.y, 0))
			if which == "look_ride_painted" or which == "look_picker_set" or which == "look_night":
				park_now.execute(RideArea.ride_paint(id, [0, 10, 3, -1]))
			screen.open_panel("ride", id)
			await tree.process_frame
			_open_look(screen)
			if which.begins_with("look_picker"):
				var page: UiLookPage = _page(screen)
				page.open_picker()
				page.picker.select_slot(1)
				page.picker.pick(14)
				if which == "look_picker_set":
					page.picker.use_set(UiPaintSets.ready(3)[3]["paint"])
	for i: int in 6:
		await tree.process_frame
	return screen


static func _name_slots(park_now: Park) -> void:
	var ride: RideDef = park_now.defs.ride("carousel")
	if ride != null and ride.paint_slots.is_empty():
		ride.paint_slots = PackedStringArray(["Roof", "Horses", "Lights"])
	var stall: StallDef = park_now.defs.stall("burger_stall")
	if stall != null and stall.paint_slots.is_empty():
		stall.paint_slots = PackedStringArray(["Body", "Awning", "Sign"])


## Opens the tab with this name on the first panel.
static func _open_tab(screen: UiParkScreen, tab_name: String) -> void:
	if screen.panels.is_empty():
		return
	var panel: UiInfoPanel = screen.panels[0]
	for i: int in panel.tab_buttons.size():
		if panel.tab_buttons[i].label == tab_name:
			panel.select_tab(i)


static func _open_look(screen: UiParkScreen) -> void:
	if screen.panels.is_empty():
		return
	var panel: UiInfoPanel = screen.panels.back()
	panel.select_tab(panel.pages.size() - 1)


static func _page(screen: UiParkScreen) -> UiLookPage:
	for node: Node in screen.panels.back().find_children("*", "UiLookPage", true, false):
		return node as UiLookPage
	return null


## The Program and Music cards on a card of their own, with a stand in ride.
static func _style_card(screen: UiParkScreen) -> void:
	var def: RideDef = RideDef.new()
	def.kind = "flat"
	def.mode = "power"
	var fake: FakeRide = FakeRide.new()
	fake.def = def
	var modal: UiModal = UiModal.new(420.0)
	modal.fill_height_dp = 0.0
	modal.add_title("Operation")
	var scroller: ScrollContainer = UiKit.scroll()
	var column: VBoxContainer = UiKit.vbox(8.0)
	scroller.custom_minimum_size.y = UiScale.dp(140.0)
	scroller.add_child(column)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(UiRideStyle.new(fake, def, Callable()))
	modal.body.add_child(scroller)
	screen.add_layer(modal)


## The builder with the Extras tray open, and the picker inside it.
static func _tray(screen: UiParkScreen, which: String, tree: SceneTree) -> void:
	screen.tools.start_track("corkscrew_coaster")
	for i: int in 3:
		await tree.process_frame
	var panel: UiTrackPanel = screen.track_panel
	var build: UiButton = panel.controls.get(&"build")
	if build != null:
		build.pressed.emit()
	for i: int in 3:
		await tree.process_frame
	panel.toggle_extras()
	for i: int in 3:
		await tree.process_frame
	if which == "look_tray_picker":
		for button: UiButton in Probe.buttons(panel):
			if button.label == "Colors":
				button.pressed.emit()
				break
		for i: int in 4:
			await tree.process_frame


const Probe = preload("res://tests/ui/layout_probe.gd")


## Closes what the shot opened.
static func cleanup(screen: UiParkScreen) -> void:
	if screen == null or not is_instance_valid(screen):
		return
	if screen.tools != null and screen.tools.track != null:
		screen.track_panel.close_tray()
		screen.tools.close_tool()
