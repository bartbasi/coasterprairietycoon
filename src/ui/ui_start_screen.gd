# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiStartScreen
extends UiPage
## Play opens this: the mode screen (UX 10.2). A Continue card on top when a
## park is saved, then Campaign, Sandbox and Track designer, and under them
## the Scenario editor.

signal continue_pressed(slot: String)
## The big "Next park" card after the newest park was won: that park's id.
signal next_pressed(scenario_id: String)
## The list of every saved park and every save the player named.
signal saves_pressed
signal campaign_pressed
signal sandbox_pressed
signal designer_pressed
signal editor_pressed
## Go on with the scenario that was being made when the app stopped.
signal resume_pressed

var continue_button: UiButton
var saves_button: UiButton
var campaign_button: UiButton
var sandbox_button: UiButton
var designer_button: UiButton
var editor_button: UiButton
var resume_button: UiButton
## The picture cards: the button under each is the member above.
var campaign_card: UiModeCard
var sandbox_card: UiModeCard
var designer_card: UiModeCard
var editor_card: UiModeCard
## The big "Next park" button, when the newest park was won.
var next_button: UiButton
## The grid the four picture cards sit in.
var modes: GridContainer
## Small pictures of the parks on the Continue card and the Saved parks card.
var continue_picture: UiMapPicture
var saves_pictures: Array[UiMapPicture] = []


## saved: SaveStore.list_parks() entries, newest first. names: scenario id to
## its name. campaign_line: how the campaign is going, for its card.
## scenarios: scenario id to its ScenarioDef, for the park pictures. Without it
## the pictures come from the library the map pictures use, when it is loaded.
## counts: {"designs": saved designs, "sandbox": sandbox parks and named saves}
## for a short "2 designs of yours" on those two cards, so a player sees that saving worked.
## next_park: {"id", "name"} of the park that follows a won newest park (UiCampaignBook.next_park), or {}.
func _init(saved: Array[Dictionary] = [], names: Dictionary = {}, campaign_line: String = "", scenarios: Dictionary = {}, next_park: Dictionary = {}, counts: Dictionary = {}) -> void:
	super("Play")
	max_width_dp = 720.0
	if not saved.is_empty():
		var newest: Dictionary = saved[0]
		var park_name: String = str(newest.get("park_name", ""))
		var scenario_id: String = str(newest.get("scenario", ""))
		var scenario_name: String = str(names.get(scenario_id, ""))
		continue_button = UiKit.button("Continue", UiButton.Look.PRIMARY, &"play", 240.0, 96.0)
		continue_button.font_sp = 18.0
		continue_button.stacked = true
		var title_text: String = park_name if not park_name.is_empty() else scenario_name
		continue_button.label = "Continue: %s" % title_text if not title_text.is_empty() else "Continue"
		var bits: PackedStringArray = PackedStringArray()
		if not scenario_name.is_empty() and scenario_name != park_name:
			bits.append(scenario_name)
		if not str(newest.get("date_text", "")).is_empty():
			bits.append(str(newest["date_text"]))
		if newest.has("guests"):
			bits.append("%s guests" % UiKit.number(int(newest["guests"])))
		continue_button.sub_label = ". ".join(bits)
		continue_button.custom_minimum_size.y = UiScale.dp(96.0)
		continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var slot: String = str(newest.get("slot", ""))
		continue_button.pressed.connect(func() -> void: continue_pressed.emit(slot))
		if not next_park.is_empty():
			# The won park is not the thing to play now: the next one is the big card.
			next_button = UiKit.button("Next park: %s" % str(next_park.get("name", "")), UiButton.Look.PRIMARY, &"flag", 240.0, 96.0)
			next_button.font_sp = 18.0
			next_button.stacked = true
			next_button.sub_label = "You won %s." % (scenario_name if not scenario_name.is_empty() else "the last park")
			next_button.custom_minimum_size.y = UiScale.dp(96.0)
			next_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var next_id: String = str(next_park.get("id", ""))
			next_button.pressed.connect(func() -> void: next_pressed.emit(next_id))
			column.add_child(next_button)
			continue_button.look = UiButton.Look.NORMAL
			continue_button.custom_minimum_size.y = UiScale.dp(72.0)
		var newest_def: ScenarioDef = _def_of(scenario_id, scenarios)
		if newest_def != null:
			continue_picture = UiMapPicture.new(newest_def, 80.0, 112.0)
			continue_button.lead_dp = 112.0 + 12.0
			continue_button.icon = &""
			column.add_child(_over_picture(continue_button, [continue_picture]))
		else:
			column.add_child(continue_button)
		_add_saves_card(saved, scenarios)
	# Four picture cards in two columns, or one under the other when the text is large.
	modes = GridContainer.new()
	modes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modes.columns = 1 if UiScale.text_scale > 1.3 else 2
	modes.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(12.0)))
	modes.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(12.0)))
	column.add_child(modes)
	var campaign_text: String = campaign_line if not campaign_line.is_empty() else "20 parks to win, easy ones first."
	campaign_card = _mode_card(modes, "campaign", "Campaign", campaign_text, campaign_pressed)
	campaign_button = campaign_card.button
	sandbox_card = _mode_card(modes, "sandbox", "Sandbox", count_line(int(counts.get("sandbox", 0)), "park", "Build anything. No goal."), sandbox_pressed)
	sandbox_button = sandbox_card.button
	designer_card = _mode_card(modes, "designer", "Track designer", count_line(int(counts.get("designs", 0)), "design", "Design a coaster. Save it, then place it in any park."), designer_pressed)
	designer_button = designer_card.button
	editor_card = _mode_card(modes, "editor", "Scenario editor", "Make a park of your own. Play it, change it, keep it.", editor_pressed)
	editor_button = editor_card.button


## "2 parks of yours. Build anything. No goal." when there are some, else the plain line.
## The first words are short, so a card keeps its two lines at large text.
static func count_line(count: int, noun: String, plain: String) -> String:
	if count <= 0:
		return plain
	return "%d %s%s of yours." % [count, noun, "" if count == 1 else "s"]


## The scenario for a park picture: from the given ones, or from the library the
## map pictures already use. Null when neither knows it.
static func _def_of(id: String, scenarios: Dictionary) -> ScenarioDef:
	if scenarios.has(id):
		return scenarios[id] as ScenarioDef
	if UiMapArt.defs != null and not id.is_empty():
		return UiMapArt.defs.scenario(id)
	return null


## A card button with small pictures laid over its left side. The button stays the
## touch target: the pictures ignore the mouse.
func _over_picture(button: UiButton, pictures: Array) -> PanelContainer:
	return UiKit.picture_card(button, pictures)


## Grows the four cards so they fill the page on a big screen, like the open
## Fold. The cards never get smaller than their normal size.
func _fit_cards() -> void:
	if not is_inside_tree() or modes == null:
		return
	var view_h: float = UiScale.size_dp(get_viewport()).y
	var rows: int = ceili(4.0 / float(modes.columns))
	var other: float = 0.0
	for child: Node in column.get_children():
		if child != modes and child is Control and (child as Control).visible:
			other += (child as Control).get_combined_minimum_size().y / UiScale.k + 12.0
	var room: float = view_h - 56.0 - 16.0 - 24.0 - 12.0 - other - 12.0 * float(rows - 1)
	var h: float = clampf(room / float(rows), 116.0, 230.0)
	for card: UiModeCard in [campaign_card, sandbox_card, designer_card, editor_card]:
		card.set_height(h)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_ENTER_TREE:
		_fit_cards.call_deferred()


func _mode_card(parent: Control, art_kind: String, title_text: String, line_text: String, pressed_signal: Signal) -> UiModeCard:
	var card: UiModeCard = UiModeCard.new(art_kind, title_text, line_text)
	card.chosen.connect(func() -> void: pressed_signal.emit())
	parent.add_child(card)
	return card


## Pressed on the first run offer of the tutorial.
signal tutorial_pressed

var tutorial_button: UiButton


## On a fresh install the tutorial is the first and biggest choice. The other
## choices stay below it, so nobody is made to take it.
## The Go on card for a scenario that was being made and not saved. It sits
## under Continue.
func add_resume_card(scenario_name: String) -> void:
	resume_button = UiKit.button("Go on with %s" % scenario_name, UiButton.Look.NORMAL, &"build", 240.0, 80.0)
	resume_button.tone = &"white"
	resume_button.font_sp = 17.0
	resume_button.stacked = true
	resume_button.sub_label = "The scenario you were making. It was not saved."
	resume_button.custom_minimum_size.y = UiScale.dp(80.0)
	resume_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resume_button.pressed.connect(func() -> void: resume_pressed.emit())
	column.add_child(resume_button)
	column.move_child(resume_button, 1 if continue_button != null else 0)


func add_tutorial_offer() -> void:
	tutorial_button = UiKit.button("New here? Start with First Gates", UiButton.Look.PRIMARY, &"book", 240.0, 96.0)
	tutorial_button.font_sp = 18.0
	tutorial_button.stacked = true
	tutorial_button.sub_label = "A short guided park: your first ride, your first guests and your first coaster."
	tutorial_button.custom_minimum_size.y = UiScale.dp(96.0)
	tutorial_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutorial_button.pressed.connect(func() -> void: tutorial_pressed.emit())
	column.add_child(tutorial_button)
	column.move_child(tutorial_button, 0)


## The card under Continue that opens the list of every saved park and every
## save the player named (UiSaveList). saved: the saves, newest first.
func _add_saves_card(saved: Array[Dictionary], scenarios: Dictionary = {}) -> void:
	var parks: int = UiSaveWords.parks_in_progress(saved).size()
	var named: int = 0
	for entry: Dictionary in saved:
		if UiSaveWords.is_manual(entry):
			named += 1
	saves_button = UiKit.button("Saved parks", UiButton.Look.NORMAL, &"park", 240.0, 72.0)
	saves_button.tone = &"white"
	saves_button.stacked = true
	saves_button.font_sp = 17.0
	var bits: PackedStringArray = PackedStringArray()
	bits.append("%d park%s in progress" % [parks, "" if parks == 1 else "s"])
	if named > 0:
		bits.append("%d you named" % named)
	saves_button.sub_label = ". ".join(bits) + ". Open one, or delete one."
	saves_button.custom_minimum_size.y = UiScale.dp(72.0)
	saves_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saves_button.pressed.connect(func() -> void: saves_pressed.emit())
	# Up to three pictures, one for each different park, fewer with large text.
	var most: int = 3 if UiScale.text_scale <= 1.0 else (2 if UiScale.text_scale <= 1.3 else 1)
	var seen: PackedStringArray = PackedStringArray()
	for entry: Dictionary in UiSaveWords.parks_in_progress(saved):
		var id: String = str(entry.get("scenario", ""))
		var def: ScenarioDef = _def_of(id, scenarios)
		if def == null or seen.has(id) or saves_pictures.size() >= most:
			continue
		seen.append(id)
		saves_pictures.append(UiMapPicture.new(def, 56.0, 64.0))
	if saves_pictures.is_empty():
		column.add_child(saves_button)
		return
	saves_button.icon = &""
	saves_button.lead_dp = 68.0 * float(saves_pictures.size()) + 8.0
	column.add_child(_over_picture(saves_button, saves_pictures))
