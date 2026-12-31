# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiAppShell
extends Control
## The whole app above the main scene: front door, the mode screen, the
## campaign, Info, About, the license pages, Settings, and the park screen. One
## audio director lives here for the whole run, so its sounds are built while
## the player reads the front door.
##
## Back (Esc or the Android Back button) closes what is on top. On the front
## door it leaves the app.

const SANDBOX_ID: String = "sandbox_meadow"

enum Screen { FRONT, START, INFO, ABOUT, LICENSE, PARK, CAMPAIGN, DESIGNER, EDITOR, SANDBOX }

var audio: AudioDirector
## Tests and the screenshot tool turn this off before adding the shell.
var make_audio: bool = true
var defs: DefLibrary
var screen_id: Screen = Screen.FRONT
var current: Control
var park_screen: UiParkScreen
var modal: UiModal
## The park whose details sheet is open, "" when none.
var sheet_id: String = ""

var _stage: Control
var _toast: UiButton
var _toast_left: float = 0.0
var _license_kind: StringName = UiLicenseText.GAME
var _resize_queued: bool = false
var _ready_done: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	# The track panel draws once a frame however often a tap changes the track.
	UiTrackPanel.coalesce = true
	_setup(true)


## Builds the shell. Tests call it with false: the engine's tree is not up
## while they run, so there is no viewport to measure and no front door.
func _setup(in_tree: bool) -> void:
	theme = UiTheme.make()
	UiSettings.load_all()
	if UiSettings.persist:
		UiSettings.apply_test_build()
	if in_tree:
		UiScale.measure(get_viewport())
	if make_audio:
		audio = AudioDirector.new()
		add_child(audio)
		UiSettings.apply_audio(audio)
		UiButton.sound_sink = func(sound_name: String) -> void: audio.play_ui(sound_name)
	UiButton.hint_sink = toast
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	_toast = UiKit.button("", UiButton.Look.DARK, &"", 200.0, 48.0)
	_toast.fit_text = false
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)
	_ready_done = true
	if in_tree:
		get_viewport().size_changed.connect(_resize_soon)
		get_tree().set_auto_accept_quit(true)
		show_screen(Screen.FRONT)


func _exit_tree() -> void:
	UiTrackPanel.coalesce = false
	UiButton.sound_sink = Callable()
	UiButton.hint_sink = Callable()


func _process(delta: float) -> void:
	if _toast.visible:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.visible = false


## A short line over the screen. The park screen has its own message line.
func toast(text: String, seconds: float = 3.0) -> void:
	if screen_id == Screen.PARK and park_screen != null and is_instance_valid(park_screen):
		park_screen.toast(text, seconds)
		return
	_toast.label = text
	_toast.visible = true
	_toast.custom_minimum_size = Vector2(minf(UiScale.dp(480.0), size.x - UiScale.dp(24.0)), UiScale.dp(48.0))
	_toast.reset_size()
	_toast.position = Vector2((size.x - _toast.size.x) * 0.5, size.y - _toast.size.y - UiScale.dp(24.0))
	_toast_left = seconds


# Screens ----------------------------------------------------------------------

func show_screen(which: Screen, keep_modal: bool = false) -> void:
	screen_id = which
	if not keep_modal:
		_close_modal()
	if which != Screen.PARK:
		_free_park()
	UiKit.clear(_stage)
	current = null
	var safe: Rect2 = UiScale.safe_rect(get_viewport()) if is_inside_tree() else Rect2()
	match which:
		Screen.FRONT:
			var door: UiFrontDoor = UiFrontDoor.new(UiScale.size_dp(get_viewport()).y < 560.0)
			door.play_pressed.connect(show_screen.bind(Screen.START))
			door.info_pressed.connect(show_screen.bind(Screen.INFO))
			door.about_pressed.connect(show_screen.bind(Screen.ABOUT))
			door.settings_pressed.connect(open_settings)
			current = door
			_continue_packs_first()
		Screen.START:
			var book: UiCampaignBook = _book()
			var line: String = "%d of %d parks won" % [book.won_total(), book.entries.size()]
			var parks: Array[Dictionary] = playable_parks()
			var next_park: Dictionary = {}
			if not parks.is_empty():
				var next_id: String = book.next_park(str(parks[0].get("scenario", "")))
				if not next_id.is_empty():
					next_park = {"id": next_id, "name": str(book.entry(next_id).get("name", ""))}
			var start: UiStartScreen = UiStartScreen.new(parks, scenario_names(), line, {}, next_park, {"designs": DesignStore.saved_count(), "sandbox": sandbox_saved_count()})
			start.next_pressed.connect(open_sheet)
			start.back_requested.connect(show_screen.bind(Screen.FRONT))
			start.continue_pressed.connect(continue_park)
			if not parks.is_empty():
				ParkView.packs_first(parks[0].get("models", []))
			start.campaign_pressed.connect(show_screen.bind(Screen.CAMPAIGN))
			start.sandbox_pressed.connect(show_screen.bind(Screen.SANDBOX))
			start.saves_pressed.connect(open_saves)
			start.designer_pressed.connect(show_screen.bind(Screen.DESIGNER))
			start.editor_pressed.connect(show_screen.bind(Screen.EDITOR))
			var kept: Dictionary = UiEditorWork.pending(_library())
			if not kept.is_empty():
				start.add_resume_card(str(kept.get("name", "your scenario")))
				start.resume_pressed.connect(resume_scenario)
			# A fresh install offers the tutorial once, as the first choice.
			var tutorial_record: TutorialRecord = TutorialRecord.load_file()
			if not tutorial_record.offered and playable_parks().is_empty() and _library().scenario(Tutorial.SCENARIO_ID) != null:
				start.add_tutorial_offer()
				start.tutorial_pressed.connect(func() -> void:
					_mark_tutorial_offered()
					new_park(Tutorial.SCENARIO_ID))
				start.campaign_pressed.connect(_mark_tutorial_offered)
				start.sandbox_pressed.connect(_mark_tutorial_offered)
			current = start
		Screen.DESIGNER:
			var work: Array[Dictionary] = saves_of(ScenarioDef.DESIGNER_ID)
			var designer: UiDesignerPage = UiDesignerPage.new(_library(), work[0] if not work.is_empty() else {})
			designer.back_requested.connect(show_screen.bind(Screen.START))
			designer.new_requested.connect(new_design.bind(""))
			designer.edit_requested.connect(new_design)
			designer.continue_requested.connect(continue_park)
			designer.sheet_requested.connect(_open_modal)
			current = designer
		Screen.EDITOR:
			var list: UiScenarioList = UiScenarioList.new(_library())
			list.back_requested.connect(show_screen.bind(Screen.START))
			list.sheet_requested.connect(_open_modal)
			list.new_requested.connect(new_scenario)
			list.edit_requested.connect(edit_scenario)
			list.resume_requested.connect(resume_scenario)
			list.play_requested.connect(play_scenario)
			current = list
		Screen.SANDBOX:
			var sandbox: UiSandboxPage = UiSandboxPage.new(_library().scenario(SANDBOX_ID), _sandbox_choices, sandbox_saved_count())
			sandbox.choices_changed.connect(func(options: Dictionary) -> void: _sandbox_choices = options)
			_sandbox_choices = sandbox.choices.duplicate()
			sandbox.back_requested.connect(show_screen.bind(Screen.START))
			sandbox.start_pressed.connect(new_sandbox)
			sandbox.meadow_pressed.connect(new_meadow)
			sandbox.saves_pressed.connect(open_saves.bind(true))
			current = sandbox
		Screen.CAMPAIGN:
			var campaign: UiCampaignPage = UiCampaignPage.new(_book(), listed_parks())
			campaign.back_requested.connect(show_screen.bind(Screen.START))
			campaign.scenario_chosen.connect(open_sheet)
			if _library().scenario(Tutorial.SCENARIO_ID) != null:
				campaign.add_tutorial_card(TutorialRecord.load_file().completed)
				campaign.tutorial_chosen.connect(open_sheet.bind(Tutorial.SCENARIO_ID))
			current = campaign
		Screen.INFO:
			var info: UiInfoPage = UiInfoPage.new()
			info.back_requested.connect(go_back)
			current = info
		Screen.ABOUT:
			var about: UiAboutPage = UiAboutPage.new()
			about.back_requested.connect(show_screen.bind(Screen.FRONT))
			about.license_requested.connect(show_license)
			current = about
		Screen.LICENSE:
			var title_text: String = "Game license"
			if _license_kind == UiLicenseText.ENGINE:
				title_text = "Engine licenses"
			elif _license_kind == UiLicenseText.FONT:
				title_text = "Font license"
			var page: UiLicensePage = UiLicensePage.new(title_text, UiLicenseText.build(_license_kind))
			page.back_requested.connect(show_screen.bind(Screen.ABOUT))
			current = page
	if current != null:
		_stage.add_child(current)
	_safe_hint = safe


var _safe_hint: Rect2 = Rect2()
## Where Info was opened from, so Back returns there.
var _info_from_park: bool = false


func go_back() -> void:
	if _info_from_park and park_screen != null and is_instance_valid(park_screen):
		_info_from_park = false
		if current != null:
			current.queue_free()
			current = null
		park_screen.visible = true
		screen_id = Screen.PARK
		return
	show_screen(Screen.FRONT)


func show_license(kind: StringName) -> void:
	_license_kind = kind
	show_screen(Screen.LICENSE)


## Scenario id to its name, for the Continue card.
func scenario_names() -> Dictionary:
	var out: Dictionary = {}
	for id: String in _library().scenarios.keys():
		out[id] = _library().scenarios[id].name
	return out


## The campaign with the progress now on disk.
func _book() -> UiCampaignBook:
	return UiCampaignBook.new(_library(), CampaignProgress.load_file())


## The details sheet of a park: the campaign's or the sandbox.
func open_sheet(scenario_id: String) -> void:
	var def: ScenarioDef = _library().scenario(scenario_id)
	if def == null:
		toast("That park is not available.")
		return
	var saved: Array[Dictionary] = saves_of(scenario_id)
	var sheet: UiScenarioSheet = UiScenarioSheet.new(_book(), def, saved[0] if not saved.is_empty() else {})
	sheet.start_pressed.connect(new_park)
	sheet.start_over_pressed.connect(new_park)
	sheet.continue_pressed.connect(continue_park)
	_open_modal(sheet)
	sheet_id = scenario_id
	sheet.closed.connect(func() -> void:
		if modal == null or modal == sheet:
			sheet_id = "")


func _library() -> DefLibrary:
	if defs == null:
		defs = DefLoader.new().load_all()
	UiMapArt.defs = defs
	return defs


## The first run offer of the tutorial was answered. It is not shown again.
func _mark_tutorial_offered() -> void:
	var tutorial_record: TutorialRecord = TutorialRecord.load_file()
	if tutorial_record.offered:
		return
	tutorial_record.offered = true
	tutorial_record.save_file()


# Starting a park --------------------------------------------------------------

## SaveStore.list_parks(), with the entries whose .meta.json is missing filled
## in from the save itself. A park without its meta file must still be found by
## Continue and by Play, or Play would replace it without a question.
func listed_parks() -> Array[Dictionary]:
	var out: Array[Dictionary] = SaveStore.list_parks()
	for entry: Dictionary in out:
		if str(entry.get("scenario", "")).is_empty():
			_fill_from_save(entry)
	return out


## What can be read from the save itself: the scenario, the park's name, the
## date, the cash and the guests. A save that will not load keeps what its slot
## name says: the scenario id, without the _auto1 to _auto3 ending.
func _fill_from_save(entry: Dictionary) -> void:
	var slot: String = str(entry.get("slot", ""))
	var park: Park = SaveStore.load_park(slot, _library())
	if park != null:
		if park.scenario != null and park.scenario.def != null:
			entry["scenario"] = park.scenario.def.id
		entry["park_name"] = park.park_name.left(64)
		entry["date_text"] = "Day %d of %s, Year %d" % [park.clock.day(), SaveStore.MONTHS[park.clock.month()], park.clock.year()]
		entry["cash"] = park.finance.cash
		entry["guests"] = park.guests.in_park
	if str(entry.get("scenario", "")).is_empty():
		entry["scenario"] = slot_scenario(slot)


## The scenario a save slot belongs to by its name: the slot, or the slot
## without its _auto1 to _auto3 ending.
static func slot_scenario(slot: String) -> String:
	for i: int in SaveStore.AUTOSAVE_SLOTS:
		var ending: String = "_auto%d" % (i + 1)
		if slot.ends_with(ending):
			return slot.trim_suffix(ending)
	return slot


## Every saved park but the designer's field, which has its own card.
func playable_parks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in listed_parks():
		if str(entry.get("scenario", "")) != ScenarioDef.DESIGNER_ID:
			out.append(entry)
	return out


## Saves that belong to one scenario (its main save and its rotating autosaves).
func saves_of(scenario_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in listed_parks():
		if str(entry.get("scenario", "")) == scenario_id:
			out.append(entry)
	return out


## A new park for a scenario. When the scenario has a saved park, ask first:
## starting over deletes that park's saves. Other scenarios are never touched.
func new_park(scenario_id: String, own_key: String = "") -> void:
	if UiCampaignBook.number_of(scenario_id) > 0 and not _book().is_open(scenario_id):
		toast("That park is locked. Win more parks in the group before it.")
		return
	var saved: Array[Dictionary] = saves_of(scenario_id)
	# Several parks of one scenario can live side by side, and manual saves too.
	# Start over replaces one park (own_key, else the newest) and deletes only its
	# saves, never another park and never a manual save.
	var replaced: Array[Dictionary] = park_group(saved, own_key)
	if not replaced.is_empty():
		var card: UiConfirm = UiConfirm.new("Start over?", start_over_text(scenario_id, replaced, saved), "Start over", "Cancel", true)
		# Nothing is deleted here. The old saves go only after the new park
		# stands and is saved (_drop_replaced).
		card.accepted.connect(func() -> void: _open_new(scenario_id, replaced))
		_open_modal(card)
		return
	_open_new(scenario_id)


## The saves of the one park a start over replaces: its main save and its
## autosaves. key names the park, or is empty for the newest one. Manual saves
## are never in it. Empty when no park of the scenario has its own saves.
static func park_group(saved: Array[Dictionary], key: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var chosen: String = key
	if chosen.is_empty():
		for entry: Dictionary in saved:
			if not is_manual(entry):
				chosen = key_of_entry(entry)
				break
	if chosen.is_empty():
		return out
	for entry: Dictionary in saved:
		if not is_manual(entry) and key_of_entry(entry) == chosen:
			out.append(entry)
	return out


## True for a manual save. The list says so ("kind"); the name is the same
## answer for an entry from an older list.
static func is_manual(entry: Dictionary) -> bool:
	return str(entry.get("kind", "")) == "manual" or str(entry.get("slot", "")).begins_with("manual_")


## The key of the park a save belongs to (SaveStore.list_parks gives it as
## "park_key"; the slot name without _auto1 to _auto3 is the same for an older
## entry).
static func key_of_entry(entry: Dictionary) -> String:
	var own: String = str(entry.get("park_key", ""))
	return own if not own.is_empty() else slot_scenario(str(entry.get("slot", "")))


## Starting a park takes a moment: "Opening..." first. replaced: the saves of
## the park this one takes the place of. They are deleted after the new park
## is saved, never before.
func _open_new(scenario_id: String, replaced: Array[Dictionary] = []) -> void:
	await UiOpening.run(self, _begin_new.bind(scenario_id, replaced))


## What Start over says it will delete: the newest save and every older one,
## and how many of them could not be read when Continue tried them.
func start_over_text(scenario_id: String, saved: Array[Dictionary], all_saves: Array[Dictionary] = []) -> String:
	var text: String = "This deletes your saved %s park" % _scenario_name(scenario_id, saved)
	if saved.size() > 1:
		text += ", with its %d older saves," % (saved.size() - 1)
	text += " and starts a new one."
	for entry: Dictionary in all_saves:
		if is_manual(entry):
			text += " Your manual saves stay."
			break
	var unreadable: int = 0
	for entry: Dictionary in saved:
		# Only a file that is still the one that failed. A save written since
		# has a newer seq and is not counted.
		if _unreadable.get(str(entry.get("slot", "")), -1) == int(entry.get("seq", 0)):
			unreadable += 1
	if unreadable > 0:
		text += " %d of the saved files could not be read." % unreadable
	return text


func _scenario_name(scenario_id: String, saved: Array[Dictionary] = []) -> String:
	var def: ScenarioDef = _scenario_for(scenario_id, saved)["def"]
	if def != null:
		return def.name
	# Not the scenario, but the park's own name says which one it is.
	for entry: Dictionary in saved:
		if not str(entry.get("park_name", "")).is_empty():
			return str(entry["park_name"])
	return "this"


## The scenario for an id, and why not: {"def": ScenarioDef or null, "problem":
## text}. A player's scenario comes from its file, or from the copy its newest
## readable saved park carries when the file is gone (deleted, or damaged).
func _scenario_for(scenario_id: String, saved: Array[Dictionary] = []) -> Dictionary:
	var library: DefLibrary = _library()
	if not scenario_id.begins_with(ScenarioDef.PLAYER_PREFIX):
		var own: ScenarioDef = library.scenario(scenario_id)
		return {"def": own, "problem": "" if own != null else "That park is not available."}
	var got: Dictionary = ScenarioStore.load_scenario(ScenarioStore.slot_of(scenario_id), library)
	if got["def"] != null:
		return got
	for entry: Dictionary in saved:
		var old: Park = SaveStore.load_park(str(entry.get("slot", "")), library)
		if old != null and old.scenario != null and old.scenario.def != null and old.scenario.def.id == scenario_id:
			return {"def": old.scenario.def, "problem": ""}
	return got


## The track designer's field, empty, or with a saved design opened in it.
## A half built design is only replaced after the player says so.
func new_design(design_slot: String = "") -> void:
	var saved: Array[Dictionary] = saves_of(ScenarioDef.DESIGNER_ID)
	if saved.is_empty():
		_begin_designer(design_slot)
		return
	var card: UiConfirm = UiConfirm.new("Start a new design?", "This deletes the design you were working on and opens an empty field.", "Start new", "Keep it", true)
	# The old design goes only after the new field stands and is saved.
	card.accepted.connect(func() -> void:
		var started: UiParkScreen = _begin_designer(design_slot)
		if started != null and started.save_now():
			_drop_replaced(started, saved))
	_open_modal(card)


## A new scenario of side by side tiles, ready to play, in the editor.
func new_scenario(side: int) -> void:
	if _kept_first(new_scenario.bind(side)):
		return
	await UiOpening.run(self, _new_scenario_now.bind(side))


func _new_scenario_now(side: int) -> void:
	var library: DefLibrary = _library()
	_begin_editor(UiEditorStart.new_session(library, side, int(Time.get_unix_time_from_system()) & 0x7fffffff))


## A saved scenario of the player's, opened in the editor.
func edit_scenario(slot: String) -> void:
	if _kept_first(edit_scenario.bind(slot)):
		return
	await UiOpening.run(self, _edit_scenario_now.bind(slot))


func _edit_scenario_now(slot: String) -> void:
	var library: DefLibrary = _library()
	var got: Dictionary = ScenarioStore.load_scenario(slot, library)
	if got["def"] == null:
		toast(str(got["problem"]), 5.0)
		return
	_begin_editor(ScenarioEditor.open(library, got["def"], int(Time.get_unix_time_from_system()) & 0x7fffffff))


## True when a scenario kept from an earlier editing session exists. It is
## never lost without a question: the card offers to go on with it, to save it
## and then do proceed, or to throw it away and then do proceed.
func _kept_first(proceed: Callable) -> bool:
	var kept: Dictionary = UiEditorWork.pending(_library())
	if kept.is_empty():
		return false
	var card: UiKeptCard = UiKeptCard.new(_library(), str(kept.get("name", "your scenario")))
	card.go_on.connect(resume_scenario)
	card.proceed.connect(proceed)
	_open_modal(card)
	return true


## The scenario that was being made when the app stopped.
func resume_scenario() -> void:
	await UiOpening.run(self, _resume_scenario_now)


func _resume_scenario_now() -> void:
	var library: DefLibrary = _library()
	var got: Dictionary = UiEditorWork.load_kept(library)
	if got["park"] == null:
		toast(str(got["problem"]), 5.0)
		return
	_begin_editor(got["park"], true)


## A saved scenario of the player's, played like any park.
## When parks of it are saved, they come first (UiSavedCard): go on with the
## newest, or start over after the same question the campaign asks. Playing
## never saves over a park in progress.
func play_scenario(slot: String) -> void:
	if _kept_first(play_scenario.bind(slot)):
		return
	var scenario_id: String = ScenarioStore.id_of(slot)
	var saved: Array[Dictionary] = saves_of(scenario_id)
	if saved.is_empty():
		await UiOpening.run(self, _begin_new.bind(scenario_id, [] as Array[Dictionary], Screen.EDITOR))
		return
	var found: Dictionary = _scenario_for(scenario_id, saved)
	var def: ScenarioDef = found["def"]
	var card: UiSavedCard = UiSavedCard.new(def.name if def != null else _scenario_name(scenario_id, saved), saved[0])
	card.go_on.connect(continue_park.bind(str(saved[0].get("slot", ""))))
	card.start_over.connect(func() -> void: new_park(scenario_id))
	_open_modal(card)


func _begin_editor(session: Park, resumed: bool = false) -> void:
	var screen: UiParkScreen = UiParkScreen.new()
	_enter_park(screen)
	screen.editor_test_requested.connect(_begin_test_play)
	var problem: String = screen.start_editor(_library(), audio, session)
	if problem.is_empty() and resumed and screen.editor != null:
		# Brought back, not saved: leaving still asks.
		screen.editor.saved_commands = -1
	if not problem.is_empty():
		screen.queue_free()
		park_screen = null
		toast(problem)
		show_screen(Screen.EDITOR)


## The editor screen waits outside the tree while the scenario is played, so
## only one park view, one sun and one environment are alive. It is kept first
## (UiEditorWork), since a screen outside the tree gets no pause signal.
var _editor_screen: UiParkScreen = null


func _begin_test_play(test_park: Park) -> void:
	if park_screen == null or not is_instance_valid(park_screen):
		return
	_editor_screen = park_screen
	if _editor_screen.editor != null:
		_editor_screen.editor.keep_work(true)
	_stage.remove_child(_editor_screen)
	var screen: UiParkScreen = UiParkScreen.new()
	park_screen = screen
	screen.leave_requested.connect(_end_test_play)
	screen.test_back_requested.connect(_end_test_play)
	screen.settings_changed.connect(func() -> void: UiSettings.save_all())
	_stage.add_child(screen)
	var problem: String = screen.start_test(_library(), audio, test_park)
	if not problem.is_empty():
		screen.queue_free()
		park_screen = _editor_screen
		_stage.add_child(_editor_screen)
		_editor_screen = null
		toast(problem)


func _end_test_play() -> void:
	if park_screen != null and is_instance_valid(park_screen):
		# Out of the tree at once, so the test's view is gone before the editor's
		# comes back, not a frame later.
		if park_screen.get_parent() != null:
			park_screen.get_parent().remove_child(park_screen)
		park_screen.queue_free()
	park_screen = _editor_screen
	_editor_screen = null
	if park_screen != null and is_instance_valid(park_screen):
		_stage.add_child(park_screen)
		park_screen._closing = false
		park_screen.rebuild_ui()
		screen_id = Screen.PARK
		if audio != null:
			audio.show_park(park_screen.park)
			audio.set_paused(true)


## Returns the screen, or null when it did not start.
func _begin_designer(design_slot: String) -> UiParkScreen:
	var library: DefLibrary = _library()
	var design: TrackDesign = null
	if not design_slot.is_empty():
		design = DesignStore.load_design(design_slot, library)
		if not design.problem.is_empty():
			toast(design.problem)
			return null
	var screen: UiParkScreen = UiParkScreen.new()
	_enter_park(screen)
	var problem: String = screen.start_designer(library, audio, design, design_slot)
	if not problem.is_empty():
		screen.queue_free()
		park_screen = null
		toast(problem)
		show_screen(Screen.DESIGNER)
		return null
	return screen


## replaced: saves of the park this one takes the place of. They are deleted
## only once the new park stands and its own save worked. fail_screen: where to
## go when it does not start.
func _begin_new(scenario_id: String, replaced: Array[Dictionary] = [], fail_screen: Screen = Screen.START) -> void:
	var library: DefLibrary = _library()
	var found: Dictionary = _scenario_for(scenario_id, replaced)
	var scenario: ScenarioDef = found["def"]
	if scenario == null:
		toast(str(found["problem"]), 5.0)
		return
	var screen: UiParkScreen = UiParkScreen.new()
	_enter_park(screen)
	var problem: String = screen.start_new(library, scenario, audio, _key_for_new(scenario_id, replaced))
	if not problem.is_empty():
		screen.queue_free()
		park_screen = null
		toast(problem)
		show_screen(fail_screen)
		return
	_drop_replaced(screen, replaced)


## The save key of a new park: the key of the park it replaces, so a start
## over writes in the same place, else the first key no save uses.
func _key_for_new(scenario_id: String, replaced: Array[Dictionary]) -> String:
	if not replaced.is_empty():
		return key_of_entry(replaced[0])
	var key: String = SaveStore.new_park_key(scenario_id)
	return key if not key.is_empty() else scenario_id


## Deletes the saves a new park replaces, after it stands and its save worked.
## When its save did not work they all stay. The new park's own save name is
## never deleted.
func _drop_replaced(screen: UiParkScreen, old: Array[Dictionary]) -> void:
	if old.is_empty() or screen == null or not is_instance_valid(screen) or screen.park == null:
		return
	if not screen.save_problem.is_empty() or not SaveStore.has_park(screen.save_key()):
		return
	for entry: Dictionary in old:
		var slot: String = str(entry.get("slot", ""))
		if slot != screen.save_key():
			SaveStore.delete_park(slot)


## Saves that Continue found it could not read, by slot name.
## Slots that would not open, with the seq of the file that failed.
var _unreadable: Dictionary[String, int] = {}


## Opens a saved park. When it will not load, the next older save of the same
## scenario is tried, and the player is told which one opened.
func continue_park(slot: String) -> void:
	if not _card_up():
		return
	await _card_drawn()
	await continue_from(continue_order(slot, listed_parks()))
	await _park_drawn()
	_card_down()


## The entry for slot, then the older entries of the same scenario. entries are
## newest first, as SaveStore.list_parks() gives them.
static func continue_order(slot: String, entries: Array[Dictionary]) -> Array[Dictionary]:
	var scenario_id: String = ""
	for entry: Dictionary in entries:
		if str(entry.get("slot", "")) == slot:
			scenario_id = str(entry.get("scenario", ""))
	var out: Array[Dictionary] = []
	var found: bool = false
	for entry: Dictionary in entries:
		if str(entry.get("slot", "")) == slot:
			found = true
		if found and str(entry.get("scenario", "")) == scenario_id:
			out.append(entry)
	if out.is_empty():
		out.append({"slot": slot})
	return out


func continue_from(entries: Array[Dictionary]) -> void:
	var first_problem: String = ""
	for i: int in entries.size():
		var slot: String = str(entries[i].get("slot", ""))
		var loaded: Park = await _read_save(slot)
		var problem: String = ""
		if loaded == null:
			problem = SaveStore.last_error if not SaveStore.last_error.is_empty() else "That park could not be loaded."
		else:
			var screen: UiParkScreen = UiParkScreen.new()
			_enter_park(screen)
			# The park view sets up behind the card, over frames (_park_drawn).
			ParkView.stage_next = is_inside_tree()
			problem = screen.start_loaded_park(_library(), loaded, audio)
			ParkView.stage_next = false
			if problem.is_empty():
				# The speed the park had when it was saved. A save without one (every
				# older save) continues at speed 1.
				screen.set_speed(clampi(int(entries[i].get("speed", 1)), 0, 4))
				if i > 0:
					var date_text: String = str(entries[i].get("date_text", ""))
					toast("Your newest save could not be opened. This is your save from %s." % (date_text if not date_text.is_empty() else "an earlier month"), 9.0)
				return
			screen.queue_free()
			park_screen = null
		_unreadable[slot] = int(entries[i].get("seq", 0))
		if i == 0:
			first_problem = problem
		# A save from a newer game is never passed over for an older one.
		if problem.contains("newer version"):
			break
	show_screen(Screen.START)
	toast(first_problem, 6.0)


# Sandbox parks and the saves list (UX 10.2a, 10.4a) ----------------------------

## Saves that belong to a sandbox park: its own, its autosaves and the ones the
## player named.
func sandbox_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in playable_parks():
		if str(entry.get("scenario", "")).begins_with("sandbox"):
			out.append(entry)
	return out


## How many sandbox parks and named saves the sandbox page offers to open.
func sandbox_saved_count() -> int:
	var entries: Array[Dictionary] = sandbox_entries()
	var named: int = 0
	for entry: Dictionary in entries:
		if UiSaveWords.is_manual(entry):
			named += 1
	return UiSaveWords.parks_in_progress(entries).size() + named


## A new sandbox park from the setup page's choices. It gets a save name of its
## own, so it never replaces another sandbox park.
## The choices on the sandbox page, kept while the page is built again (a text
## size or window change). The map seed is rolled anew after a park starts.
var _sandbox_choices: Dictionary = {}


func new_sandbox(options: Dictionary) -> void:
	_sandbox_choices.erase("seed")
	await UiOpening.run(self, _begin_sandbox.bind(options))


func _begin_sandbox(options: Dictionary) -> void:
	var scenario: ScenarioDef = ScenarioDef.make_sandbox(options)
	scenario.name = UiSandboxWords.park_name(scenario.sandbox_options)
	var screen: UiParkScreen = UiParkScreen.new()
	_enter_park(screen)
	var key: String = SaveStore.new_park_key(ScenarioDef.SANDBOX_ID)
	var problem: String = screen.start_new(_library(), scenario, audio, key if not key.is_empty() else ScenarioDef.SANDBOX_ID)
	if not problem.is_empty():
		screen.queue_free()
		park_screen = null
		toast(problem)
		show_screen(Screen.SANDBOX)


## The ready-made Wide Meadow. A second one is a park of its own, never a start over.
func new_meadow() -> void:
	await _open_new(SANDBOX_ID)


## The list of saved parks and saves. sandbox_only: just the sandbox ones.
func open_saves(sandbox_only: bool = false) -> void:
	var list: UiSaveList = UiSaveList.new(UiSaveList.Kind.LOAD, null, _library(), false, sandbox_entries if sandbox_only else listed_parks)
	list.open_requested.connect(func(slot: String, _save_first: bool) -> void: open_slot(slot))
	list.changed.connect(func() -> void:
		if screen_id == Screen.START or screen_id == Screen.SANDBOX:
			show_screen(screen_id, true))
	_open_modal(list)


## Opens one save, exactly that one. It was checked before it was offered. A
## named save never writes over another park: see _open_named.
func open_slot(slot: String) -> void:
	if not _card_up():
		return
	await _card_drawn()
	await _open_slot_now(slot)
	await _park_drawn()
	_card_down()


func _open_slot_now(slot: String) -> void:
	if not slot.begins_with("manual_"):
		await continue_from([{"slot": slot}] as Array[Dictionary])
		return
	var from: String = ""
	for entry: Dictionary in SaveStore.list_parks():
		if str(entry.get("slot", "")) == slot:
			from = str(entry.get("park_key", ""))
	# open_save gives the park a key of its own when the park it came from is still there.
	var loaded: Park = await _read_save(slot)
	if loaded == null:
		toast(SaveStore.last_error if not SaveStore.last_error.is_empty() else "That save could not be opened.", 6.0)
		return
	_open_named(loaded, not from.is_empty() and SaveStore.key_of(loaded) != from)


## A named save opened as a park. When the park it came from still exists, it
## becomes a park of its own with a fresh key (SaveStore.open_save does that),
## so playing it never writes over the other one. When that park is gone, it
## keeps its key. own: the key is a new one.
func _open_named(loaded: Park, own: bool) -> void:
	var screen: UiParkScreen = UiParkScreen.new()
	_enter_park(screen)
	# The park view sets up behind the card, over frames (_park_drawn).
	ParkView.stage_next = is_inside_tree()
	var problem: String = screen.start_loaded_park(_library(), loaded, audio)
	ParkView.stage_next = false
	if not problem.is_empty():
		screen.queue_free()
		park_screen = null
		show_screen(Screen.START)
		toast(problem, 6.0)
		return
	if own:
		# It stands as a park in progress at once, under its own key.
		screen.save_now()
		toast("Loaded as its own park. Your other park stays as it is.", 8.0)


# Opening a saved park --------------------------------------------------------

## The ride scripts of the park Continue opens load first while the menus
## show (main.gd loads one pack after the other there), so the tap finds
## them ready. The list is in the save's meta file; nothing is parsed here.
func _continue_packs_first() -> void:
	for entry: Dictionary in SaveStore.list_parks():
		if str(entry.get("scenario", "")) != ScenarioDef.DESIGNER_ID:
			ParkView.packs_first(entry.get("models", []))
			return


## The card over the screen while a saved park opens, and the bar that moves
## on it so the player sees the game is busy. Null when none is up.
var _load_card: Control = null
var _load_bar: ColorRect = null
## Times of the opening in progress, for the line debug builds log when the
## park is drawn (_log_opening). _open_us is 0 when none is timed.
var _open_us: int = 0
var _open_last_us: int = 0
var _open_worst_ms: float = 0.0
var _open_read_ms: float = 0.0
var _open_packs_ms: float = 0.0
var _open_models_ms: float = 0.0


## Reads a saved park as SaveStore.open_save() does. In the tree the reading
## runs on a worker thread (LoadJob) and the frames go on: the card moves and
## ride models warm meanwhile. Outside the tree (tests) it reads at once.
## Null when it fails, with SaveStore.last_error saying why.
func _read_save(slot: String) -> Park:
	var library: DefLibrary = _library()
	if not is_inside_tree():
		return SaveStore.open_save(slot, library)
	var job: LoadJob = SaveStore.open_save_background(slot, library)
	while not job.is_done():
		# The park's models build on workers as soon as the save is parsed
		# (ParkView.warm_models), a few at a time beside the reading.
		ParkView.warm_models(job.take_early(), library)
		ParkView.warm_step(true)
		# One ride pack at a time loads on the pack thread meanwhile.
		Lazy.warm_next_pack()
		_move_card()
		await get_tree().process_frame
		if not is_inside_tree():
			ParkView.warm_drop()
			return job.wait()
	ParkView.warm_models(job.take_early(), library)
	if _open_us != 0:
		_open_read_ms = float(Time.get_ticks_usec() - _open_us) / 1000.0
	var loaded: Park = job.park()
	if loaded == null:
		ParkView.warm_drop()
	return loaded


## Puts the opening card up. False when a park is already opening, so a
## second tap does nothing. A park on screen goes first: it neither ticks nor
## saves while another park loads (it was not saved before either).
func _card_up() -> bool:
	if _load_card != null:
		return false
	if not is_inside_tree():
		return true
	_close_modal()
	if park_screen != null and is_instance_valid(park_screen):
		_free_park()
	_load_card = UiOpening.make()
	_load_bar = ColorRect.new()
	_load_bar.color = UiPal.INK
	_load_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_bar.size = Vector2(UiScale.dp(72.0), UiScale.dp(6.0))
	_load_card.add_child(_load_bar)
	add_child(_load_card)
	_open_us = Time.get_ticks_usec()
	_open_last_us = _open_us
	_open_worst_ms = 0.0
	_open_read_ms = 0.0
	_open_packs_ms = 0.0
	_open_models_ms = 0.0
	_move_card()
	# Back and Esc wait while it is up (handle_back).
	UiOpening.busy = true
	return true


## Lets the card draw before work that holds the main thread.
func _card_drawn() -> void:
	if not is_inside_tree():
		return
	for i: int in UiOpening.FRAMES:
		_move_card()
		await get_tree().process_frame


## Keeps the card up until the park that just opened has been drawn once
## under it, so nobody sees a half made park standing still. The park held
## still underneath (it neither ticks nor takes input) while, a slice of each
## frame and with the card moving, the models still building from the read
## (ParkView.warm_models) finish and the park view does the setups and first
## frames it left for the card (ParkView.settle_step).
func _park_drawn() -> void:
	if not is_inside_tree() or park_screen == null or not is_instance_valid(park_screen):
		return
	var screen: UiParkScreen = park_screen
	var mode: Node.ProcessMode = screen.process_mode
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	while true:
		# A frame first: the one that made the park screen was long enough.
		_move_card()
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(screen):
			break
		var view: ParkView = screen.view
		var busy_view: bool = view != null and is_instance_valid(view) and view.has_setups()
		var warm_done: bool = ParkView.warm_step(false, busy_view)
		var view_done: bool = view == null or not is_instance_valid(view) or view.settle_step(ParkView.SETTLE_MS)
		if warm_done and view_done:
			break
	if is_instance_valid(screen):
		screen.process_mode = mode
	if not is_inside_tree():
		return
	_move_card()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_log_opening()


## One line in the log of a debug build when an opened park is drawn, so a
## phone tells how long its openings take in normal play.
func _log_opening() -> void:
	if _open_us == 0:
		return
	_move_card()
	if OS.is_debug_build():
		print("coaster: park opened in %d ms, longest frame %d ms, read done at %d ms, packs waited %d ms, models waited %d ms" % [roundi(float(Time.get_ticks_usec() - _open_us) / 1000.0), roundi(_open_worst_ms), roundi(_open_read_ms), roundi(_open_packs_ms), roundi(_open_models_ms)])
	_open_us = 0


## The bar slides to and fro under the words, a little each frame.
func _move_card() -> void:
	if _open_us != 0:
		var now: int = Time.get_ticks_usec()
		var ms: float = float(now - _open_last_us) / 1000.0
		_open_last_us = now
		_open_worst_ms = maxf(_open_worst_ms, ms)
		var waits: int = ParkView.warm_waits()
		if waits == 1:
			_open_packs_ms += ms
		elif waits == 2:
			_open_models_ms += ms
	if _load_bar == null or not is_instance_valid(_load_bar) or _load_card == null:
		return
	var span: float = UiScale.dp(120.0)
	var phase: float = sin(float(Time.get_ticks_msec()) * 0.004)
	var card_size: Vector2 = _load_card.size if _load_card.size != Vector2.ZERO else size
	_load_bar.position = Vector2(card_size.x * 0.5 + phase * span - _load_bar.size.x * 0.5, card_size.y * 0.5 + UiScale.dp(44.0))


func _card_down() -> void:
	UiOpening.busy = false
	_open_us = 0
	if _load_card != null and is_instance_valid(_load_card):
		_load_card.queue_free()
	_load_card = null
	_load_bar = null


func _enter_park(screen: UiParkScreen) -> void:
	_close_modal()
	UiKit.clear(_stage)
	current = null
	screen_id = Screen.PARK
	park_screen = screen
	screen.leave_requested.connect(_leave_park)
	screen.campaign_requested.connect(_to_campaign)
	screen.retry_requested.connect(func(id: String) -> void: new_park(id, screen.save_key()))
	screen.load_requested.connect(open_slot)
	screen.info_requested.connect(_info_from_park_screen)
	screen.settings_changed.connect(func() -> void: UiSettings.save_all())
	_stage.add_child(screen)


func _info_from_park_screen() -> void:
	if park_screen == null:
		return
	_info_from_park = true
	park_screen.visible = false
	var info: UiInfoPage = UiInfoPage.new()
	info.back_requested.connect(go_back)
	current = info
	screen_id = Screen.INFO
	_stage.add_child(info)


func _leave_park() -> void:
	SaveStore.finish_saves()
	var from_designer: bool = park_screen != null and is_instance_valid(park_screen) and park_screen.designer_mode
	var from_editor: bool = park_screen != null and is_instance_valid(park_screen) and (park_screen.editor_mode or (park_screen.park != null and park_screen.park.scenario.def != null and park_screen.park.scenario.def.custom))
	show_screen(Screen.DESIGNER if from_designer else (Screen.EDITOR if from_editor else Screen.FRONT))


## Back to the campaign list, with the details of next_id open when it is given.
func _to_campaign(next_id: String) -> void:
	show_screen(Screen.CAMPAIGN)
	if not next_id.is_empty():
		open_sheet(next_id)


func _free_park() -> void:
	SaveStore.finish_saves()
	if park_screen != null and is_instance_valid(park_screen):
		park_screen.queue_free()
	if _editor_screen != null and is_instance_valid(_editor_screen):
		_editor_screen.queue_free()
	_editor_screen = null
	park_screen = null
	_info_from_park = false


# Settings and modals ----------------------------------------------------------

func open_settings() -> void:
	var panel: UiSettingsPanel = UiSettingsPanel.new(audio)
	panel.changed.connect(func() -> void:
		UiSettings.apply_scale()
		UiSettings.apply_audio(audio)
		UiSettings.save_all()
		_rebuild())
	_open_modal(panel)


func _open_modal(card: UiModal) -> void:
	_close_modal()
	modal = card
	card.closed.connect(func() -> void:
		if modal == card:
			modal = null)
	add_child(card)
	move_child(_toast, get_child_count() - 1)


func _close_modal() -> void:
	if modal != null and is_instance_valid(modal):
		modal.close()
	modal = null


# Back, resize and saving ------------------------------------------------------

func handle_back() -> void:
	# "Opening..." is up: the work runs in a moment, so Back waits.
	if UiOpening.busy:
		return
	if modal != null and is_instance_valid(modal):
		modal.close()
		return
	match screen_id:
		Screen.PARK:
			if park_screen != null and is_instance_valid(park_screen):
				park_screen.handle_back()
		Screen.START:
			show_screen(Screen.FRONT)
		Screen.CAMPAIGN, Screen.DESIGNER, Screen.EDITOR, Screen.SANDBOX:
			show_screen(Screen.START)
		Screen.INFO:
			go_back()
		Screen.ABOUT:
			show_screen(Screen.FRONT)
		Screen.LICENSE:
			show_screen(Screen.ABOUT)
		_:
			# A park that is still being written finishes first.
			Lazy.finish_saves()
			get_tree().quit()


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		# The park screen handles Esc itself when a tool or panel is open.
		if screen_id == Screen.PARK and park_screen != null and is_instance_valid(park_screen):
			if modal == null:
				return
		if UiOpening.busy:
			get_viewport().set_input_as_handled()
			return
		handle_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		UiSettings.save_all()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		# The phone may have been folded or turned while the game was away.
		UiScale.forget_safe_area()


func _resize_soon() -> void:
	if not _ready_done:
		return
	# The size of a dp is known at once: a card or a button made in the moment
	# before the screens are built again must not be sized by the old window (the
	# pause menu opened just after a turn came out at 41 dp instead of 56).
	if is_inside_tree():
		UiScale.measure(get_viewport())
	if _resize_queued:
		return
	_resize_queued = true
	await get_tree().create_timer(0.15).timeout
	_resize_queued = false
	if is_inside_tree():
		_rebuild()


## Builds the current screen again for the new window or text size.
func _rebuild() -> void:
	UiScale.measure(get_viewport())
	if screen_id == Screen.PARK:
		if park_screen != null and is_instance_valid(park_screen):
			park_screen.rebuild_ui()
		return
	if screen_id == Screen.INFO and _info_from_park:
		return
	var reopen: bool = modal is UiSettingsPanel
	var reopen_sheet: String = sheet_id if modal is UiScenarioSheet else ""
	show_screen(screen_id)
	if reopen:
		open_settings()
	elif not reopen_sheet.is_empty():
		open_sheet(reopen_sheet)
