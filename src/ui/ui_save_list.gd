# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSaveList
extends UiModal
## The list of saves (UX 10.4a, DESIGN 21.1). Two uses.
##
## LOAD (the pause menu's Load, and the mode screen's Saved parks): the parks
## in progress, one row each, then the saves the player named, with Open and
## Delete. A park is opened after a check that it can be read. When another park
## is open and has changes, a card asks first (UiSaveOpenCard).
##
## SAVE (the pause menu's Save as): the park's kind (campaign or sandbox) has
## ten named save places. New save takes the first free one. A used one is
## replaced only after a question that names it. A name sheet asks for the
## name. A refused or failed write is said in words in the sheet, which stays
## open, and nothing is changed.
##
## The rule above all others: nothing is deleted or written over without a
## question that names the save (its name, its park and its date). The list
## sends up what was chosen. It never opens a park itself.

enum Kind { LOAD, SAVE }

## A save was chosen and confirmed. save_first: the open park is to be saved
## before the other opens. The owner does it, and calls show_problem() when it
## cannot (then nothing opens).
signal open_requested(slot: String, save_first: bool)
## A named save was written.
signal saved(slot: String, name_text: String)
## A save or a park was deleted.
signal changed

var kind: Kind = Kind.LOAD
## SAVE: the park to save. LOAD: the park that is open now, or null.
var park: Park = null
var defs: DefLibrary = null
## LOAD with a park open: it has changes since its last save.
var dirty: bool = true
## LOAD with a park open: it can be saved (a test play cannot).
var can_save_first: bool = true
## Where nested cards go. The park screen sets add_layer, so Back closes the top
## one. Empty adds them beside this list.
var layer_opener: Callable = Callable()
## Gives the saves, newest first. Empty reads SaveStore.list_parks().
var entries_source: Callable = Callable()
## SAVE: the mode whose ten places are shown.
var mode: String = "campaign"
## Every row built, for tests: {"entry", "open", "delete", "replace"}.
var rows: Array[Dictionary] = []
var new_button: UiButton
var problem_label: Label
var empty_label: Label
var list_box: VBoxContainer
var _scroll: ScrollContainer
var _sub: UiModal = null


## source: gives the saves to list (empty reads them all from the device).
func _init(kind_in: Kind = Kind.LOAD, park_in: Park = null, library: DefLibrary = null, dirty_in: bool = true, source: Callable = Callable()) -> void:
	super(560.0)
	kind = kind_in
	park = park_in
	defs = library
	dirty = dirty_in
	entries_source = source
	fill_height_dp = 520.0
	if kind == Kind.SAVE and park != null:
		mode = SaveStore.mode_of(park)
		add_title("Save as")
	else:
		add_title("Open a saved park" if park == null else "Open another park")
	problem_label = UiKit.label("", 14.0, UiPal.RED, true)
	problem_label.visible = false
	body.add_child(problem_label)
	_scroll = UiKit.scroll()
	body.add_child(_scroll)
	list_box = UiKit.vbox(8.0)
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list_box)
	rebuild()


## The list scrolls by itself inside the card. The card must not wrap its body
## in a second scroll list, which would leave this one with no height.
func _scroll_if_tall(_room: float) -> void:
	pass


## Closes the card on top first, so one Back is one step.
func close() -> void:
	if _sub != null and is_instance_valid(_sub) and not _sub.is_queued_for_deletion():
		_sub.close()
		return
	super.close()


# Content ----------------------------------------------------------------------

func _entries() -> Array[Dictionary]:
	if entries_source.is_valid():
		var got: Variant = entries_source.call()
		var out: Array[Dictionary] = []
		for item: Variant in got:
			if item is Dictionary:
				out.append(item)
		return out
	return SaveStore.list_parks()


## Builds the rows again from what is on the device now.
func rebuild() -> void:
	UiKit.clear(list_box)
	rows.clear()
	new_button = null
	empty_label = null
	if kind == Kind.SAVE:
		_build_save()
	else:
		_build_load()


func _build_load() -> void:
	var all: Array[Dictionary] = UiSaveWords.playable(_entries())
	var parks: Array[Dictionary] = UiSaveWords.parks_in_progress(all)
	var named: Array[Dictionary] = []
	for entry: Dictionary in all:
		if UiSaveWords.is_manual(entry):
			named.append(entry)
	if parks.is_empty() and named.is_empty():
		empty_label = UiKit.label("Nothing is saved yet. Start a park and it will be saved as you play.", 14.0, UiPal.SOFT)
		list_box.add_child(empty_label)
		return
	if not parks.is_empty():
		list_box.add_child(UiKit.heading("Parks in progress"))
		for group: Dictionary in parks:
			_load_row(group, true)
	if not named.is_empty():
		list_box.add_child(UiKit.heading("Saves you named"))
		for entry: Dictionary in named:
			_load_row(entry, false)


func _load_row(entry: Dictionary, is_park: bool) -> void:
	var is_open_one: bool = park != null and is_park and UiSaveWords.park_key(entry) == SaveStore.key_of(park)
	var open: UiButton = UiKit.button("Open", UiButton.Look.PRIMARY, &"", 88.0, 48.0)
	open.pressed.connect(_on_open.bind(entry))
	var buttons: Array[UiButton] = [open]
	var delete: UiButton = null
	if not is_open_one:
		delete = UiKit.button("Delete", UiButton.Look.NORMAL, &"", 88.0, 48.0)
		delete.pressed.connect(_on_delete.bind(entry, is_park))
		buttons.append(delete)
	var tag: String = "Open now. Going back to its last save." if is_open_one else ""
	list_box.add_child(_row(entry, buttons, tag))
	rows.append({"entry": entry, "open": open, "delete": delete})


func _build_save() -> void:
	var places: Array[Dictionary] = SaveStore.list_manual(mode)
	var used: int = 0
	var free_number: int = 0
	for place: Dictionary in places:
		if bool(place["used"]):
			used += 1
		elif free_number == 0:
			free_number = int(place["number"])
	list_box.add_child(UiKit.label("%s %s" % [UiSaveWords.mode_word(mode), UiSaveWords.slots_line(used, places.size())], 14.0, UiPal.SOFT))
	if free_number > 0:
		new_button = UiKit.primary("New save", &"check")
		new_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		new_button.pressed.connect(_ask_name.bind(free_number, {}))
		list_box.add_child(new_button)
	else:
		list_box.add_child(UiKit.label("All %d places are used. Replace one of them." % places.size(), 14.0, UiPal.INK, true))
	for place: Dictionary in places:
		if not bool(place["used"]):
			continue
		var replace: UiButton = UiKit.button("Replace", UiButton.Look.NORMAL, &"", 88.0, 48.0)
		replace.pressed.connect(_on_replace.bind(place))
		list_box.add_child(_row(place, [replace] as Array[UiButton], ""))
		rows.append({"entry": place, "replace": replace})


## One save: its name, what it holds, and its buttons. The buttons sit beside the
## words, or under them when the text is large.
func _row(entry: Dictionary, buttons: Array[UiButton], tag: String) -> PanelContainer:
	var card: PanelContainer = UiKit.card(UiPal.WHITE, 10.0, UiPal.EDGE, 12.0, false)
	var wide: bool = UiScale.text_scale <= 1.3
	var holder: BoxContainer = UiKit.hbox(8.0) if wide else UiKit.vbox(6.0)
	card.add_child(holder)
	var scenario: ScenarioDef = null
	var scenario_id: String = str(entry.get("scenario", ""))
	if defs != null:
		scenario = defs.scenario(scenario_id)
	elif UiMapArt.defs != null and not scenario_id.is_empty():
		scenario = UiMapArt.defs.scenario(scenario_id)
	if scenario != null:
		var picture: UiMapPicture = UiMapPicture.new(scenario, 64.0, 88.0 if wide else 0.0)
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		holder.add_child(picture)
	var words: VBoxContainer = UiKit.vbox(2.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(UiKit.label(UiSaveWords.title(entry), 15.0, UiPal.INK, true))
	var line: String = UiSaveWords.detail(entry)
	if not line.is_empty():
		words.add_child(UiKit.label(line, 13.0, UiPal.SOFT))
	if not tag.is_empty():
		words.add_child(UiKit.label(tag, 13.0, UiPal.INK))
	holder.add_child(words)
	var strip: BoxContainer = UiKit.hbox(8.0)
	strip.alignment = BoxContainer.ALIGNMENT_END
	for button: UiButton in buttons:
		strip.add_child(button)
	holder.add_child(strip)
	return card


# Problems and cards -----------------------------------------------------------

## Says why something did not happen, in the red line at the top.
func show_problem(text: String) -> void:
	problem_label.text = text
	problem_label.visible = not text.is_empty()


func _layer(card: UiModal) -> void:
	_sub = card
	if layer_opener.is_valid():
		layer_opener.call(card)
	elif get_parent() != null:
		get_parent().add_child(card)
	else:
		add_child(card)


# Opening ----------------------------------------------------------------------

## Why the save cannot be opened, in words, or "". It is read once to find out,
## so a damaged save is said here and the open park is never touched.
func check_open(slot: String) -> String:
	if defs == null:
		return ""
	var loaded: Park = SaveStore.load_park(slot, defs)
	if loaded != null:
		return ""
	var why: String = SaveStore.last_error if not SaveStore.last_error.is_empty() else "That save could not be opened."
	return "%s Your other saves are fine." % (why if why.ends_with(".") else why + ".")


func _on_open(entry: Dictionary) -> void:
	show_problem("")
	var slot: String = str(entry.get("slot", ""))
	var why: String = check_open(slot)
	if not why.is_empty():
		show_problem(why)
		return
	if park == null or not dirty:
		# Nothing is lost: no park is open, or it has not changed since its save.
		open_requested.emit(slot, false)
		return
	var card: UiSaveOpenCard = UiSaveOpenCard.new(UiSaveWords.open_question(park.park_name, entry), can_save_first)
	card.save_then_open.connect(func() -> void: open_requested.emit(slot, true))
	card.open_anyway.connect(func() -> void: open_requested.emit(slot, false))
	_layer(card)


# Deleting ---------------------------------------------------------------------

func _on_delete(entry: Dictionary, is_park: bool) -> void:
	show_problem("")
	var question: String = UiSaveWords.delete_park_question(entry) if is_park else UiSaveWords.delete_save_question(entry)
	var card: UiConfirm = UiConfirm.new("Delete this park?" if is_park else "Delete this save?", question, "Delete", "Keep it", true)
	var slots: Array[String] = []
	if is_park:
		for slot: Variant in entry.get("slots", []):
			slots.append(str(slot))
	else:
		slots.append(str(entry.get("slot", "")))
	card.accepted.connect(_delete_now.bind(slots))
	_layer(card)


## Deletes these saves, and says so when one is still there afterwards.
func _delete_now(slots: Array[String]) -> void:
	var left: int = 0
	for slot: String in slots:
		SaveStore.delete_park(slot)
		if SaveStore.has_park(slot):
			left += 1
	rebuild()
	changed.emit()
	if left > 0:
		show_problem("%d of the saves could not be deleted." % left)


# Saving -----------------------------------------------------------------------

func _on_replace(place: Dictionary) -> void:
	show_problem("")
	var card: UiConfirm = UiConfirm.new("Replace this save?", UiSaveWords.replace_question(place), "Replace", "Keep it", true)
	card.accepted.connect(_ask_name.bind(int(place["number"]), place))
	_layer(card)


## Asks for a name. old: the save being replaced, or {} for a free place.
func _ask_name(number: int, old: Dictionary) -> void:
	if park == null:
		return
	show_problem("")
	var start_name: String = str(old.get("name", "")) if not old.is_empty() else park.park_name
	var sheet: UiSaveNameSheet = UiSaveNameSheet.new(start_name)
	sheet.chosen.connect(func(text: String) -> void: _write(sheet, number, text))
	_layer(sheet)


## Writes the save. A failure stays in the sheet, in words, and changes nothing.
func _write(sheet: UiSaveNameSheet, number: int, text: String) -> void:
	var why: String = SaveStore.save_manual(park, mode, number, text)
	if not why.is_empty():
		sheet.show_problem(UiSaveWords.save_failed(why))
		return
	var slot: String = SaveStore.manual_slot(mode, number)
	sheet._close_now()
	saved.emit(slot, SaveStore.clean_save_name(text))
	changed.emit()
	close()
