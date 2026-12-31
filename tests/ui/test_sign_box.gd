# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The words on a sign (FEATURES F12): the box, its count, the panel button and
## the command it sends.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var nodes: Array[Node] = []


func before_each() -> void:
	park = Fx.park(64)
	UiSignSheet.offered = false


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	UiSignSheet.offered = false


func _keep(node: Node) -> Node:
	nodes.append(node)
	return node


func _place(def_id: String) -> int:
	for x: int in range(10, 40, 3):
		var made: CommandResult = park.execute(WorldArea.scenery_place(def_id, x, 20, 0))
		if made.ok:
			return int(made.data.get("id", 0))
	return 0


func _panel(id: int) -> UiSceneryPanel:
	var host: ToolHost = _keep(ToolHost.new()) as ToolHost
	host.park = park
	return _keep(UiSceneryPanel.new(id, park, host)) as UiSceneryPanel


func test_the_box_counts_the_characters_left() -> void:
	var sheet: UiSignSheet = _keep(UiSignSheet.new("")) as UiSignSheet
	assert_eq(sheet.field.max_length, WorldArea.SIGN_TEXT_MAX)
	assert_eq(sheet.left(), WorldArea.SIGN_TEXT_MAX)
	assert_true(sheet.count_label.text.begins_with("24 characters left"), sheet.count_label.text)
	sheet.field.text = "Rides this way"
	sheet.field.text_changed.emit(sheet.field.text)
	assert_eq(sheet.left(), 10)
	assert_true(sheet.count_label.text.begins_with("10 characters left"), sheet.count_label.text)


func test_an_empty_box_can_be_confirmed_to_clear_the_sign() -> void:
	var sheet: UiSignSheet = _keep(UiSignSheet.new("Old words")) as UiSignSheet
	var seen: Array[String] = []
	sheet.chosen.connect(func(text: String) -> void: seen.append(text))
	sheet.field.text = ""
	sheet.field.text_changed.emit("")
	assert_false(sheet.accept_button.disabled, "Done stays open when the box is empty")
	sheet.accept_button.pressed.emit()
	assert_eq(seen, [""] as Array[String])


func test_long_or_odd_text_is_cleaned_before_it_is_sent() -> void:
	var sheet: UiSignSheet = _keep(UiSignSheet.new("")) as UiSignSheet
	sheet.field.text = "  Hello\t\tthere   friend  "
	assert_eq(sheet.clean(), "Hello there friend")


func test_a_sign_panel_offers_the_words_and_sends_them() -> void:
	var id: int = _place("text_sign")
	assert_true(id > 0, "a sign was placed")
	var panel: UiSceneryPanel = _panel(id)
	assert_not_null(panel.words_button, "a sign shows the button")
	assert_eq(panel.words_button.label, "Write on it")
	var layers: Array[Node] = []
	panel.layer_requested.connect(func(layer: Node) -> void: layers.append(_keep(layer)))
	panel.words_button.pressed.emit()
	assert_eq(layers.size(), 1)
	var sheet: UiSignSheet = layers[0] as UiSignSheet
	assert_not_null(sheet)
	sheet.chosen.emit("Rides this way")
	assert_eq(park.world.scenery_item(id).get("text", ""), "Rides this way")
	assert_eq(panel.words_button.label, "Change the words")
	assert_true(panel.words_line.text.contains("Rides this way"))
	# An empty text clears the sign and the key goes.
	panel.words_button.pressed.emit()
	(layers[1] as UiSignSheet).chosen.emit("")
	assert_false(park.world.scenery_item(id).has("text"))
	assert_eq(panel.words_button.label, "Write on it")


func test_the_sign_box_starts_with_the_present_words() -> void:
	var id: int = _place("text_sign")
	park.execute(WorldArea.scenery_text(id, "Back soon"))
	var panel: UiSceneryPanel = _panel(id)
	var layers: Array[Node] = []
	panel.layer_requested.connect(func(layer: Node) -> void: layers.append(_keep(layer)))
	panel.write_words()
	assert_eq((layers[0] as UiSignSheet).field.text, "Back soon")


func test_an_item_without_words_has_no_button() -> void:
	var id: int = _place("bush_round")
	assert_true(id > 0, "a bush was placed")
	var panel: UiSceneryPanel = _panel(id)
	assert_null(panel.words_button)


func test_a_refusal_is_said_in_plain_words_and_the_box_stays() -> void:
	var id: int = _place("bush_round")
	var made: CommandResult = park.execute(WorldArea.scenery_text(id, "Hi"))
	assert_false(made.ok)
	assert_eq(made.error, "not_a_sign")
	assert_false(UiText.result(park, made).is_empty())
