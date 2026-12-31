# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Sets up the scenario editor screens for tests/ui/shots.gd, so its audit and
## screenshots cover them. They are not in the default list: use
## --screens=editor_list,editor_map,...

const PAGES: PackedStringArray = ["editor_list", "editor_list_empty", "editor_copy", "editor_delete"]
const PARKS: PackedStringArray = ["editor_map", "editor_sale", "editor_park", "editor_content", "editor_content_open", "editor_rules", "editor_rules_more", "editor_name", "editor_name_bad", "editor_menu", "editor_test", "editor_ride_start"]
const SLOT: String = "my_zz_shot"


## The My scenarios page with one saved scenario in it.
static func page(shell: UiAppShell, which: String, tree: SceneTree) -> void:
	var library: DefLibrary = shell._library()
	var slot: String = ""
	if which != "editor_list_empty":
		var session: Park = UiEditorStart.new_session(library, 32, 4)
		session.execute(ScenarioEditArea.info("Lantern Hill", "A small park on a hill.", 3))
		slot = ScenarioStore.save_session(session)
	# The empty page is made with no library, so it shows no saved scenario.
	var list: UiScenarioList = UiScenarioList.new(null if which == "editor_list_empty" else library)
	list.sheet_requested.connect(shell._open_modal)
	UiKit.clear(shell._stage)
	shell.current = list
	shell._stage.add_child(list)
	await tree.process_frame
	await tree.process_frame
	match which:
		"editor_copy":
			list.ask_copy(slot, "Lantern Hill")
		"editor_delete":
			list.ask_delete(slot, "Lantern Hill")
	for i: int in 3:
		await tree.process_frame
	list.set_meta(&"shot_slot", slot)


static func cleanup() -> void:
	for entry: Dictionary in ScenarioStore.list_scenarios(DefLoader.new().load_all()):
		if str(entry["name"]) == "Lantern Hill":
			ScenarioStore.delete_scenario(str(entry["slot"]))


## An editor screen set up for the shot. Returns it.
static func park(shell: UiAppShell, which: String, tree: SceneTree) -> UiParkScreen:
	if shell.park_screen != null and is_instance_valid(shell.park_screen):
		shell._free_park()
		await tree.process_frame
		await tree.process_frame
	shell.new_scenario(48)
	for i: int in 5:
		await tree.process_frame
	var screen: UiParkScreen = shell.park_screen
	var editor: UiEditor = screen.editor
	match which:
		"editor_map":
			editor.open_step(1)
		"editor_sale":
			editor._use_land("sale")
			screen.park.execute(ScenarioEditArea.land(Rect2i(3, 3, 12, 6), "sale", 6000))
			screen.park.execute(ScenarioEditArea.land(Rect2i(30, 10, 10, 10), "none", 0))
			var mid: Vector2 = Vector2(12.0, 8.0) * World.TILE
			screen.view.camera().focus_on(Vector3(mid.x, screen.park.world.ground_at(mid.x, mid.y), mid.y))
			editor.refresh(true)
			for i: int in 30:
				await tree.process_frame
		"editor_park":
			editor.open_step(2)
		"editor_content", "editor_content_open":
			editor.open_step(3)
			if which == "editor_content_open":
				await tree.process_frame
				var page: UiEditorContentPage = editor.page as UiEditorContentPage
				page._toggle("Coasters")
				var first: String = str((page.groups[0]["ids"] as PackedStringArray)[0])
				page._set_state(first, "research")
				page._set_state(str((page.groups[0]["ids"] as PackedStringArray)[1]), "research")
		"editor_rules", "editor_rules_more":
			editor.open_step(4)
			if which == "editor_rules_more":
				await tree.process_frame
				var rules: UiEditorRulesPage = editor.page as UiEditorRulesPage
				rules._toggle_more()
				rules._add_milestone(UiEditorWords.MILESTONES[0])
		"editor_name", "editor_name_bad":
			if which == "editor_name_bad":
				screen.park.execute(ScenarioEditArea.gate_clear())
				screen.park.execute(ScenarioEditArea.info("", "", 3))
			editor.open_step(5)
		"editor_ride_start":
			editor.open_step(2)
			screen.park.execute(RideArea.ride_place("carousel", 10, 10, 0))
			screen.open_panel("ride", screen.park.rides.ids[0])
			await tree.process_frame
			var panel: UiInfoPanel = screen.panels.back()
			panel.select_tab(panel.tab_buttons.size() - 1)
		"editor_menu":
			editor.open_menu()
		"editor_test":
			editor.test_play()
			for i: int in 4:
				await tree.process_frame
			screen = shell.park_screen
	for i: int in 5:
		await tree.process_frame
	return screen
