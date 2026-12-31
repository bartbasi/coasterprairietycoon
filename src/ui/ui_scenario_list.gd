# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiScenarioList
extends UiPage
## The scenario editor's start screen (DESIGN 4.3, UX 11.2): a new scenario in
## three sizes, then "My scenarios" with a picture of each map and Play, Edit,
## Copy, Rename and Delete. Delete asks first. A damaged file is listed with
## the reason and can only be deleted. Nothing here imports or exports.

signal new_requested(side: int)
signal play_requested(slot: String)
signal edit_requested(slot: String)
## Go on with the scenario that was kept when the app stopped.
signal resume_requested
## A card to show above everything. Without a listener the page holds it.
signal sheet_requested(card: UiModal)

var defs: DefLibrary
## The new scenario buttons by tiles per side.
var new_buttons: Dictionary[int, UiButton] = {}
## The rows by slot: {"play", "edit", "copy", "rename", "delete", "picture"}.
var rows: Dictionary[String, Dictionary] = {}
var message: Label
## The Go on card, or null when nothing was kept.
var resume_button: UiButton
## The first-scenario invitation, or null when there is a saved scenario.
var empty_card: UiEmptyCard
var _list: VBoxContainer
var _entries: Array[Dictionary] = []


func _init(library: DefLibrary = null) -> void:
	super("Scenario editor")
	max_width_dp = 640.0
	defs = library
	column.add_child(UiKit.label("Make a park of your own. Shape the land, build what it starts with, choose what can be built and set the goal. It comes ready to play, so change only what you like.", 14.0, UiPal.SOFT))
	var kept: Dictionary = UiEditorWork.pending(defs) if defs != null else {}
	if not kept.is_empty():
		resume_button = UiKit.button("Go on with %s" % str(kept.get("name", "your scenario")), UiButton.Look.PRIMARY, &"build", 200.0, 72.0)
		resume_button.stacked = true
		resume_button.sub_label = "It was not saved. This brings it back as you left it."
		resume_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		resume_button.custom_minimum_size.y = UiScale.dp(76.0)
		resume_button.pressed.connect(func() -> void: resume_requested.emit())
		column.add_child(resume_button)
	var fresh: VBoxContainer = UiKit.vbox(8.0)
	var head: Label = UiKit.heading("New scenario")
	fresh.add_child(head)
	var sizes: HBoxContainer = UiKit.hbox(8.0)
	for entry: Array in UiEditorStart.SIZES:
		var side: int = int(entry[1])
		var button: UiButton = UiKit.button(str(entry[0]), UiButton.Look.PRIMARY if side == UiEditorStart.DEFAULT_SIZE else UiButton.Look.NORMAL, &"plus", 120.0, 96.0)
		button.stacked = true
		button.font_sp = 17.0
		button.sub_label = "%d by %d tiles" % [side, side]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = UiScale.dp(88.0)
		button.pressed.connect(func() -> void: new_requested.emit(side))
		new_buttons[side] = button
		sizes.add_child(button)
	fresh.add_child(sizes)
	column.add_child(fresh)
	message = UiKit.label("", 14.0, UiPal.RED)
	message.visible = false
	column.add_child(message)
	column.add_child(UiKit.heading("My scenarios"))
	_list = UiKit.vbox(8.0)
	column.add_child(_list)
	fill()


## Reads the store again and draws every row.
func fill() -> void:
	UiKit.clear(_list)
	rows.clear()
	empty_card = null
	_entries = []
	if defs != null:
		_entries = ScenarioStore.list_scenarios(defs)
	if _entries.is_empty():
		empty_card = UiEmptyCard.new(UiEmptyArt.PARK, "Make your first park",
			"Pick a size above. The park comes ready to play. Change the land, the rides and the goal, then save it. It waits here, and you can play it.")
		_list.add_child(empty_card)
		return
	for entry: Dictionary in _entries:
		_list.add_child(_row(entry))


func _row(entry: Dictionary) -> PanelContainer:
	var slot: String = str(entry["slot"])
	var problem: String = str(entry["problem"])
	var damaged: bool = not problem.is_empty()
	var name_text: String = str(entry["name"])
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 8.0, UiPal.EDGE, 16.0, false)
	var box: VBoxContainer = UiKit.vbox(6.0)
	card.add_child(box)
	var top: HBoxContainer = UiKit.hbox(10.0)
	box.add_child(top)
	var made: Dictionary = {}
	if not damaged:
		var got: Dictionary = ScenarioStore.load_scenario(slot, defs)
		var def: ScenarioDef = got["def"]
		if def != null:
			UiMapArt.cache.erase(def.id)
			var picture: UiMapPicture = UiMapPicture.new(def, 72.0, 112.0)
			top.add_child(picture)
			made["picture"] = picture
	var words: VBoxContainer = UiKit.vbox(2.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	words.add_child(UiKit.label(name_text, 16.0, UiPal.INK, true))
	if damaged:
		words.add_child(UiKit.label("This file is damaged. %s" % problem, 13.0, UiPal.RED))
	else:
		var level: int = int(entry["difficulty"])
		words.add_child(UiKit.label("Difficulty %d of 5" % clampi(level, 1, 5), 13.0, UiPal.SOFT))
		var blurb: String = str(entry["blurb"])
		if not blurb.is_empty():
			words.add_child(UiKit.label(blurb.left(120), 13.0))
	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	buttons.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	box.add_child(buttons)
	if not damaged:
		made["play"] = _add_button(buttons, "Play", UiButton.Look.PRIMARY, &"play", func() -> void: play_requested.emit(slot))
		made["edit"] = _add_button(buttons, "Edit", UiButton.Look.NORMAL, &"build", func() -> void: edit_requested.emit(slot))
		made["copy"] = _add_button(buttons, "Copy", UiButton.Look.NORMAL, &"copy", func() -> void: ask_copy(slot, name_text))
		made["rename"] = _add_button(buttons, "Rename", UiButton.Look.NORMAL, &"", func() -> void: ask_rename(slot, name_text))
	made["delete"] = _add_button(buttons, "Delete", UiButton.Look.DANGER, &"trash", func() -> void: ask_delete(slot, name_text))
	rows[slot] = made
	return card


func _add_button(into: Control, text: String, look: int, icon: StringName, pressed: Callable) -> UiButton:
	var button: UiButton = UiKit.button(text, look, icon, 96.0, 48.0)
	button.inline = true
	button.pressed.connect(pressed)
	into.add_child(button)
	return button


func ask_delete(slot: String, name_text: String) -> void:
	var card: UiConfirm = UiConfirm.new("Delete this scenario?", "%s is deleted for good. Parks you started from it keep their own copy." % name_text, "Delete", "Keep it", true)
	card.accepted.connect(func() -> void:
		_say(ScenarioStore.delete_scenario(slot))
		fill())
	_ask(card)


func ask_rename(slot: String, old_name: String) -> void:
	var sheet: UiDesignNameSheet = _sheet("Rename scenario", old_name, "Rename")
	sheet.chosen.connect(func(text: String) -> void:
		var why: String = ScenarioStore.rename_scenario(slot, text, defs)
		if not why.is_empty():
			sheet.show_problem(why)
			return
		sheet.close()
		_say("")
		fill())
	_ask(sheet)


func ask_copy(slot: String, old_name: String) -> void:
	var sheet: UiDesignNameSheet = _sheet("Copy scenario", "%s copy" % old_name, "Copy")
	sheet.chosen.connect(func(text: String) -> void:
		var made: String = ScenarioStore.copy_scenario(slot, text, defs)
		if made.is_empty():
			sheet.show_problem(ScenarioStore.last_error)
			return
		sheet.close()
		_say("")
		fill())
	_ask(sheet)


func _ask(card: UiModal) -> void:
	if sheet_requested.get_connections().is_empty():
		add_child(card)
	else:
		sheet_requested.emit(card)


func _sheet(title_text: String, start_name: String, accept_text: String) -> UiDesignNameSheet:
	var sheet: UiDesignNameSheet = UiDesignNameSheet.new(title_text, start_name, accept_text)
	sheet.field.placeholder_text = "Name this scenario"
	sheet.field.max_length = ScenarioDraft.MAX_NAME
	return sheet


func _say(why: String) -> void:
	message.text = why
	message.visible = not why.is_empty()
