# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiDesignerPage
extends UiPage
## The track designer's start screen (UX 11.1): New design, a Continue card
## when a design is half built, then one row for each saved design with its
## picture, name, type, ratings, and Edit, Copy, Rename and Delete. A built-in
## design says "Built-in" and has no Rename or Delete. Delete asks first.

signal new_requested
signal continue_requested(slot: String)
signal edit_requested(slot: String)
## A sheet or a question to show over the whole screen: the shell opens it
## as its modal. With nobody listening it is added to the page.
signal sheet_requested(card: UiModal)

var defs: DefLibrary
var new_button: UiButton
var continue_button: UiButton
## The rows by slot, for tests: {"edit", "copy", "rename", "delete", "picture"} buttons.
var rows: Dictionary[String, Dictionary] = {}
var message: Label
## The invitation to make a first design, or null when the player has a design of their own.
var empty_card: UiEmptyCard
## The sort chips (UiDesignWords.SORTS). The choice is kept while the app runs.
var sort: UiDesignSort
var sort_mode: String = "type"
var _list: VBoxContainer
var _work: Dictionary
var _entries: Array[Dictionary] = []


## work: the saved designer park from SaveStore.list_parks(), or {}.
func _init(library: DefLibrary = null, work_entry: Dictionary = {}) -> void:
	super("Track designer")
	max_width_dp = 640.0
	defs = library
	_work = work_entry
	column.add_child(UiKit.label("Build a coaster on a flat field with no money and no guests. Test it, save it, and place it in any park.", 14.0, UiPal.SOFT))
	if not _work.is_empty():
		continue_button = UiKit.button("Continue your design", UiButton.Look.NORMAL, &"hammer", 240.0, 72.0)
		continue_button.stacked = true
		continue_button.font_sp = 16.0
		continue_button.sub_label = str(_work.get("date_text", "Where you left it"))
		continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		continue_button.custom_minimum_size.y = UiScale.dp(72.0)
		var slot: String = str(_work.get("slot", ""))
		continue_button.pressed.connect(func() -> void: continue_requested.emit(slot))
		column.add_child(continue_button)
	new_button = UiKit.button("New design", UiButton.Look.PRIMARY, &"plus", 240.0, 72.0)
	new_button.stacked = true
	new_button.font_sp = 18.0
	new_button.sub_label = "An empty field. Every coaster and every track piece is open."
	new_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_button.custom_minimum_size.y = UiScale.dp(72.0)
	new_button.pressed.connect(func() -> void: new_requested.emit())
	column.add_child(new_button)
	message = UiKit.label("", 14.0, UiPal.RED)
	message.visible = false
	column.add_child(message)
	sort = UiDesignSort.new()
	sort_mode = sort.mode
	sort.picked.connect(set_sort)
	column.add_child(sort)
	_list = UiKit.vbox(8.0)
	column.add_child(_list)
	fill()


func set_sort(id: String) -> void:
	sort_mode = id
	fill()


## Reads the store again and draws every row.
func fill() -> void:
	UiKit.clear(_list)
	rows.clear()
	empty_card = null
	var found: Array[Dictionary] = DesignStore.list_designs(defs) if defs != null else []
	for entry: Dictionary in found:
		entry["type"] = UiDesignWords.type_name(entry["design"])
	_entries = []
	# The player's own designs come first, then the ones that come with the game.
	for built_in: bool in [false, true]:
		var part: Array[Dictionary] = []
		for entry2: Dictionary in found:
			if bool(entry2["built_in"]) == built_in:
				part.append(entry2)
		_list.add_child(UiKit.heading("Built-in designs" if built_in else "Your designs"))
		if part.is_empty():
			if not built_in:
				empty_card = UiEmptyCard.new(UiEmptyArt.COASTER, "Draw your first coaster",
					"Tap New design above. Build on the open field, test it, and save it. It shows up here, and in the Build menu of every park.")
				_list.add_child(empty_card)
			continue
		_add_rows(part)


## One section of rows: grouped under a heading for each ride type, or in one
## list in the order of the chosen sort.
func _add_rows(part: Array[Dictionary]) -> void:
	if sort_mode == "type":
		var heading: String = ""
		for entry: Dictionary in UiDesignWords.grouped(part):
			if str(entry["type"]) != heading:
				heading = str(entry["type"])
				var sub: Label = UiKit.label(heading, 15.0, UiPal.SOFT, true)
				_list.add_child(sub)
			_entries.append(entry)
			_list.add_child(_row(entry))
		return
	for entry2: Dictionary in UiDesignWords.sorted(part, sort_mode):
		_entries.append(entry2)
		_list.add_child(_row(entry2))


func _row(entry: Dictionary) -> PanelContainer:
	var slot: String = str(entry["slot"])
	var built_in: bool = bool(entry["built_in"])
	var design: TrackDesign = entry["design"]
	var damaged: bool = not design.problem.is_empty()
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 8.0, UiPal.EDGE, 16.0, false)
	var box: VBoxContainer = UiKit.vbox(6.0)
	card.add_child(box)
	var top: HBoxContainer = UiKit.hbox(10.0)
	box.add_child(top)
	var picture: UiDesignPicture = UiDesignPicture.new(design if not damaged else null, 96.0, 72.0)
	top.add_child(picture)
	var words: VBoxContainer = UiKit.vbox(2.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	var name_text: String = design.name if not design.name.is_empty() else "Damaged design"
	words.add_child(UiKit.label(name_text, 16.0, UiPal.INK, true))
	if damaged:
		words.add_child(UiKit.label("This file is damaged. %s" % design.problem, 13.0, UiPal.RED))
	else:
		# Under its type's heading the type is not said again.
		var kind_text: String = UiDesignWords.kind_line(design, built_in) if sort_mode != "type" else ("Built-in" if built_in else "")
		if not kind_text.is_empty():
			words.add_child(UiKit.label(kind_text, 13.0, UiPal.SOFT))
		words.add_child(UiDesignWords.ratings_row(design, 13.0))
		words.add_child(UiKit.label("%s. %s." % [UiDesignWords.size(design), UiDesignWords.cost(design)], 13.0, UiPal.SOFT))
	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	buttons.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	box.add_child(buttons)
	var made: Dictionary = {"picture": picture}
	if not damaged:
		var edit: UiButton = UiKit.button("Edit", UiButton.Look.PRIMARY, &"build", 96.0, 48.0)
		edit.inline = true
		edit.pressed.connect(func() -> void: edit_requested.emit(slot))
		buttons.add_child(edit)
		made["edit"] = edit
		var copy: UiButton = UiKit.button("Copy", UiButton.Look.NORMAL, &"copy", 96.0, 48.0)
		copy.inline = true
		copy.pressed.connect(func() -> void: ask_copy(slot, design.name))
		buttons.add_child(copy)
		made["copy"] = copy
	if not built_in:
		if not damaged:
			var rename: UiButton = UiKit.button("Rename", UiButton.Look.NORMAL, &"", 96.0, 48.0)
			rename.pressed.connect(func() -> void: ask_rename(slot, design.name))
			buttons.add_child(rename)
			made["rename"] = rename
		var delete: UiButton = UiKit.button("Delete", UiButton.Look.DANGER, &"trash", 96.0, 48.0)
		delete.inline = true
		delete.pressed.connect(func() -> void: ask_delete(slot, name_text))
		buttons.add_child(delete)
		made["delete"] = delete
	rows[slot] = made
	return card


func ask_delete(slot: String, name_text: String) -> void:
	var card: UiConfirm = UiConfirm.new("Delete this design?", "%s is deleted for good. Rides already built from it stay in your parks." % name_text, "Delete", "Keep it", true)
	card.accepted.connect(func() -> void:
		var why: String = DesignStore.delete_design(slot)
		UiDesignWords.forget_listing()
		_say(why)
		fill())
	_ask(card)


func ask_rename(slot: String, old_name: String) -> void:
	var sheet: UiDesignNameSheet = UiDesignNameSheet.new("Rename design", old_name, "Rename")
	sheet.chosen.connect(func(text: String) -> void:
		var why: String = DesignStore.rename_design(slot, text, defs)
		UiDesignWords.forget_listing()
		if not why.is_empty():
			sheet.show_problem(why)
			return
		sheet.close()
		_say("")
		fill())
	_ask(sheet)


func ask_copy(slot: String, old_name: String) -> void:
	var sheet: UiDesignNameSheet = UiDesignNameSheet.new("Copy design", "%s copy" % old_name, "Copy")
	sheet.chosen.connect(func(text: String) -> void:
		var made: String = DesignStore.copy_design(slot, text, defs)
		UiDesignWords.forget_listing()
		if made.is_empty():
			sheet.show_problem(DesignStore.last_error)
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


func _say(why: String) -> void:
	message.text = why
	message.visible = not why.is_empty()
