# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The rename box: the name filled in, the limit shown, the keyboard kept
## clear, Done and Cancel, and suggested names for coasters picked by ride id.
## A tap on a ride panel's title opens it and sends ride_rename.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Probe = preload("res://tests/ui/layout_probe.gd")

var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	park = Fx.park(64)


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiDesignNameSheet.keyboard_override = -1
	Probe.reset()
	UiScale.k = 1.0


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func test_the_suggested_names_are_forty_short_plain_words() -> void:
	assert_eq(UiRenameSheet.COASTER_NAMES.size(), 40)
	var seen: Dictionary[String, bool] = {}
	for name_text: String in UiRenameSheet.COASTER_NAMES:
		assert_false(seen.has(name_text), "%s is there once" % name_text)
		seen[name_text] = true
		assert_true(name_text.length() <= RideArea.NAME_MAX)
		assert_false(name_text.contains("—") or name_text.contains("--"))
		assert_eq(CommandInput.clean_text(name_text, RideArea.NAME_MAX), name_text, "the game accepts it as it stands")


func test_the_name_is_filled_in_with_its_limit_shown() -> void:
	var sheet: UiRenameSheet = _keep(UiRenameSheet.new("Rename", "Wooden Coaster 2", 40)) as UiRenameSheet
	assert_eq(sheet.field.text, "Wooden Coaster 2")
	assert_eq(sheet.field.max_length, 40)
	assert_eq(sheet.count_label.text, "16 of 40 letters")
	sheet.field.text = "Hello"
	sheet.field.text_changed.emit("Hello")
	assert_eq(sheet.count_label.text, "5 of 40 letters")
	assert_eq(sheet.accept_button.label, "Done")
	assert_null(sheet.suggest_button, "no Suggest button unless asked")


func test_done_needs_a_name_and_says_what_was_typed_cleaned() -> void:
	var sheet: UiRenameSheet = _keep(UiRenameSheet.new("Rename", "A", 40)) as UiRenameSheet
	var got: Array[String] = []
	sheet.chosen.connect(func(text: String) -> void: got.append(text))
	sheet.field.text = "   Big   Loop\t"
	sheet.field.text_changed.emit(sheet.field.text)
	sheet.accept_button.pressed.emit()
	assert_eq(got, ["Big Loop"] as Array[String])
	sheet.field.text = "   "
	sheet.field.text_changed.emit(sheet.field.text)
	assert_true(sheet.accept_button.disabled)


func test_suggestions_start_at_the_ride_id_and_go_on_with_each_tap() -> void:
	var sheet: UiRenameSheet = _keep(UiRenameSheet.new("Rename", "x", 40, 7)) as UiRenameSheet
	assert_not_null(sheet.suggest_button)
	assert_eq(sheet.suggest(), UiRenameSheet.COASTER_NAMES[7])
	assert_eq(sheet.field.text, UiRenameSheet.COASTER_NAMES[7])
	assert_eq(sheet.suggest(), UiRenameSheet.COASTER_NAMES[8], "the next one on each tap")
	sheet.suggest_button.pressed.emit()
	assert_eq(sheet.field.text, UiRenameSheet.COASTER_NAMES[9])
	var wrap: UiRenameSheet = _keep(UiRenameSheet.new("Rename", "x", 40, 47)) as UiRenameSheet
	assert_eq(wrap.suggest(), UiRenameSheet.COASTER_NAMES[7], "the id counts round the list")


func test_a_name_the_park_already_uses_is_skipped() -> void:
	var taken: PackedStringArray = PackedStringArray([UiRenameSheet.COASTER_NAMES[3]])
	var sheet: UiRenameSheet = _keep(UiRenameSheet.new("Rename", "x", 40, 3, taken)) as UiRenameSheet
	assert_eq(sheet.suggest(), UiRenameSheet.COASTER_NAMES[4])


func test_the_field_and_the_buttons_stay_while_the_keyboard_is_up() -> void:
	var sheet: UiRenameSheet = _keep(UiRenameSheet.new("Rename", "x", 40, 1)) as UiRenameSheet
	sheet.apply_keyboard(500.0)
	assert_true(sheet.field.visible)
	assert_true(sheet.count_label.visible, "the limit stays in sight")
	assert_true(sheet.accept_button.visible)
	assert_true(sheet.cancel_button.visible)
	assert_true(sheet.suggest_button.visible)
	var safe: Rect2 = Rect2(0, 0, 780, 360)
	var top: float = UiDesignNameSheet.top_above_keyboard(safe, 360.0, 150.0, 140.0, 8.0)
	assert_true(top + 140.0 <= 360.0 - 150.0, "the card ends above the keyboard")


func test_every_button_is_48_dp() -> void:
	var sheet: UiRenameSheet = _keep(UiRenameSheet.new("Rename", "x", 40, 1)) as UiRenameSheet
	for button: UiButton in Probe.buttons(sheet):
		assert_true(button.custom_minimum_size.x >= UiScale.dp(48.0) - 0.5 and button.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5, button.label)


func _ride_panel() -> UiRidePanel:
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 20, 20, 0))
	var panel: UiRidePanel = _keep(UiRidePanel.new(int(made.data.get("id", 0)), park, null)) as UiRidePanel
	panel.refresh()
	return panel


func test_a_tap_on_the_title_opens_the_box_and_sends_the_new_name() -> void:
	var panel: UiRidePanel = _ride_panel()
	var opened: Array[Control] = []
	panel.layer_requested.connect(func(layer: Control) -> void: opened.append(layer))
	var tap: InputEventMouseButton = InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = false
	panel.title_label.gui_input.emit(tap)
	assert_eq(opened.size(), 1)
	var sheet: UiRenameSheet = opened[0] as UiRenameSheet
	assert_not_null(sheet)
	nodes.append(sheet)
	assert_eq(sheet.field.text, park.rides.ride(panel.object_id).name, "the old name is there to change")
	sheet.field.text = "Round Robin"
	sheet.accept_button.pressed.emit()
	assert_eq(park.rides.ride(panel.object_id).name, "Round Robin")
	assert_eq(panel.title_label.text, "Round Robin", "the title follows")


func test_the_pencil_opens_the_same_box_and_is_48_dp() -> void:
	var panel: UiRidePanel = _ride_panel()
	var pencils: Array[Node] = panel.find_children("*", "UiButton", true, false).filter(func(n: Node) -> bool: return (n as UiButton).label == "Rename")
	assert_eq(pencils.size(), 1)
	var pencil: UiButton = pencils[0] as UiButton
	assert_true(pencil.custom_minimum_size.x >= UiScale.dp(48.0) - 0.5 and pencil.custom_minimum_size.y >= UiScale.dp(48.0) - 0.5)
	var opened: Array[Control] = []
	panel.layer_requested.connect(func(layer: Control) -> void: opened.append(layer))
	pencil.pressed.emit()
	assert_eq(opened.size(), 1)
	nodes.append(opened[0])
	assert_null((opened[0] as UiRenameSheet).suggest_button, "a carousel gets no coaster names")


## The four screens: phone, fold, the cover screen and a window.
const FORMS: Array[Array] = [
	["phone", Vector2i(2340, 1080), 3.0, 1],
	["fold", Vector2i(2176, 1812), 2.4, 1],
	["cover", Vector2i(2316, 904), 2.6, 1],
	["window", Vector2i(1280, 720), 1.0, 0],
]


func test_the_box_stays_above_the_keyboard_on_every_screen_and_text_size() -> void:
	for device: Array in FORMS:
		for text: float in [1.0, 2.0]:
			Probe.use(device)
			UiScale.text_scale = text
			var sheet: UiRenameSheet = UiRenameSheet.new("Rename", "Copper Comet", 40, 5)
			var holder: Control = _keep(Control.new()) as Control
			var tall: float = float(device[1].y)
			UiDesignNameSheet.keyboard_override = int(tall / 2.0)
			sheet.apply_keyboard(sheet.keyboard_px())
			Probe.lay_out(sheet, holder, Vector2(device[1]))
			sheet.card.size = sheet.card.get_combined_minimum_size()
			Probe.sort_tree(sheet.card)
			var top: float = UiDesignNameSheet.top_above_keyboard(Probe.safe(device), tall, sheet.keyboard_px(), sheet.card.size.y, UiScale.dp(8.0))
			var at: String = "%s at %d%%" % [device[0], roundi(text * 100.0)]
			var card_top: float = sheet.card.get_global_rect().position.y
			for part: Control in [sheet.field, sheet.count_label, sheet.accept_button, sheet.cancel_button, sheet.suggest_button]:
				var rect: Rect2 = part.get_global_rect()
				assert_true(rect.end.y - card_top + top <= tall / 2.0 + 0.5, "%s: %s ends at %.0f, the keyboard starts at %.0f" % [at, part.name, rect.end.y - card_top + top, tall / 2.0])
				assert_true(rect.position.y - card_top + top >= 0.0, "%s: %s starts on the screen" % [at, part.name])
			UiDesignNameSheet.keyboard_override = -1
	UiDesignNameSheet.keyboard_override = -1
