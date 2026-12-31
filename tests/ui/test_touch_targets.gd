# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every button asks for at least 48 dp in both directions, at each density the
## beta runs at. (Where a button really lies on screen is checked by the
## screenshot tool's --audit run, which needs a real window.)

const Probe = preload("res://tests/ui/layout_probe.gd")


func after_each() -> void:
	Probe.reset()
	UiScale.k = 1.0


func _check(node: Node, what: String, device: Array) -> void:
	var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
	var count: int = 0
	for button: UiButton in Probe.buttons(node):
		count += 1
		var need: Vector2 = button.custom_minimum_size
		var label: String = button.label if not button.label.is_empty() else str(button.icon)
		assert_true(need.x >= minimum and need.y >= minimum, "%s %s: '%s' asks for %s px, wants %.0f" % [device[0], what, label, str(need), minimum])
	assert_true(count > 0, "%s has buttons" % what)


func test_front_door_start_info_about() -> void:
	for device: Array in Probe.DEVICES:
		Probe.use(device)
		var door: UiFrontDoor = UiFrontDoor.new(false)
		_check(door, "front door", device)
		door.free()
		var door2: UiFrontDoor = UiFrontDoor.new(true)
		_check(door2, "front door side by side", device)
		door2.free()
		var start: UiStartScreen = UiStartScreen.new([{"slot": "park", "park_name": "A", "scenario": "x"}] as Array[Dictionary], {"x": "X"}, "1 of 20 parks won")
		_check(start, "start screen", device)
		start.free()
		var about: UiAboutPage = UiAboutPage.new()
		_check(about, "about", device)
		about.free()
		var info: UiInfoPage = UiInfoPage.new()
		_check(info, "info", device)
		info.free()


func test_hud_and_tool_bar_in_every_form() -> void:
	for device: Array in Probe.DEVICES:
		Probe.use(device)
		var form: int = UiScale.form_of(Vector2(device[1]) / float(device[2]))
		for mirror: bool in [false, true]:
			var hud: UiHud = UiHud.new()
			hud.rebuild(form, mirror)
			_check(hud, "hud mirror=%s" % str(mirror), device)
			hud.free()
			var bar: UiToolBar = UiToolBar.new()
			bar.rebuild(form, mirror)
			_check(bar, "tool bar mirror=%s" % str(mirror), device)
			bar.free()


func test_track_panel() -> void:
	for device: Array in Probe.DEVICES:
		Probe.use(device)
		var form: int = UiScale.form_of(Vector2(device[1]) / float(device[2]))
		var panel: UiTrackPanel = UiTrackPanel.new()
		panel.rebuild(form, false, Probe.safe(device))
		_check(panel, "track panel", device)
		panel.free()


func test_steppers_and_sliders() -> void:
	Probe.use(Probe.DEVICES[0])
	var stepper: UiStepper = UiStepper.new()
	stepper.setup(0, 10, 1, 5)
	_check(stepper, "stepper", Probe.DEVICES[0])
	stepper.free()


func test_campaign_screens() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	CampaignProgress.path_override = SaveStore.settings_path().get_base_dir().path_join("campaign_touch_test.json")
	for device: Array in Probe.DEVICES:
		Probe.use(device)
		var book: UiCampaignBook = UiCampaignBook.new(defs, CampaignProgress.new())
		var page: UiCampaignPage = UiCampaignPage.new(book, [] as Array[Dictionary])
		_check(page, "campaign", device)
		page.free()
		var saved: Dictionary = {"slot": "x", "scenario": "clover_meadow_slice", "date_text": "Day 1 of May, Year 1"}
		for entry: Array in [["clover_meadow_slice", {}], ["clover_meadow_slice", saved], ["s08_twin_ponds_estate", {}], ["sandbox_meadow", {}]]:
			var sheet: UiScenarioSheet = UiScenarioSheet.new(book, defs.scenario(str(entry[0])), entry[1])
			_check(sheet, "scenario sheet %s" % str(entry[0]), device)
			sheet.free()
	CampaignProgress.path_override = ""
