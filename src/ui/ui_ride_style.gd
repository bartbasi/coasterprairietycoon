# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRideStyle
extends VBoxContainer
## The Program (power) and Music choices on a ride's Operation page (FEATURES F2, F3).
## Each choice is a card that says in plain words what it changes, so the
## player reads it before tapping. The chosen card has a gold face and a
## check mark. A section shows only when the ride has the field, so the page
## stays as it was for a ride that cannot take it. The choice is sent as a
## ride_set command through the callable the panel gives.

## What a program sets: ride_set "power" takes 2, 3 or 4 (FEATURES F2: Mild,
## Normal, Wild). There is no key "program"; the program is the power value.
const PROGRAMS: Array[Dictionary] = [
	{"value": 2, "name": "Mild", "words": "A little less thrill. Easier on the stomach. The ride wears slower."},
	{"value": 3, "name": "Normal", "words": "The ride as it was built."},
	{"value": 4, "name": "Wild", "words": "A little more thrill. More guests feel queasy. The ride wears faster."},
]
const PROGRAM_WORDS: String = "A wilder program thrills more and scares more guests off."

## The tunes (FEATURES F3). The ride and the stall keep -1 for none, or 0 to 5
## (RideStore.MUSIC_NAMES). The words say what each sounds like.
const TUNES: Array[Dictionary] = [
	{"value": -1, "name": "None", "words": "No tune. It costs nothing."},
	{"value": 0, "name": "Carnival March", "words": "Brass, bright."},
	{"value": 1, "name": "Sunny Waltz", "words": "Gentle. Good for carousels and wheels."},
	{"value": 2, "name": "Mystery Shuffle", "words": "Spooky but friendly."},
	{"value": 3, "name": "Star Drift", "words": "Space, with humming sounds."},
	{"value": 4, "name": "Sea Shanty Jig", "words": "Pirate fiddles."},
	{"value": 5, "name": "Sugar Polka", "words": "Candy, bouncy."},
]
## Recipes (FEATURES F9), by StallRecipes id.
const RECIPES: Dictionary[String, Dictionary] = {
	"standard": {"name": "House recipe", "words": "As it always was."},
	"salty": {"name": "Extra salty", "words": "Guests get thirsty sooner. A little less happy when they finish."},
	"big": {"name": "Big portion", "words": "Fills them up, costs more to make, and the price can be higher. More litter."},
	"iced": {"name": "Over ice", "words": "Best on hot days. A little worse on cold ones."},
	"sweet": {"name": "Extra sweet", "words": "A happier treat, and a little queasy."},
}
const RECIPE_WORDS: String = "Each recipe gives something and takes something. It applies to everything sold from now on."
const MUSIC_WORDS: String = "Guests in the line wait about 10 percent longer before they give up. Any tune costs $5 a month."
const STALL_MUSIC_WORDS: String = "A tune for the look and the sound. It costs nothing and changes nothing for guests."

## The Music section is one row with the chosen tune, Listen and Change. The
## seven tunes are in a list that Change opens, each with its own Listen.

## One section for each choice: {"key", "options": [{"value", "button", "title", "words"}]}.
var sections: Array[Dictionary] = []
var _ride: Object
var _send: Callable
var _wait: float = 0.0
## The list of tunes under the compact row, hidden until Change.
var _music_list: VBoxContainer
var _music_title: Label
var _music_words: Label
var _music_listen: UiButton
var _music_change: UiButton


## Adds the choices at the end of an Operation page, in this order: how it
## runs (the program, a stall's recipe), the ride extras, then the music. What
## decides how the ride runs comes first, so the page is called last.
## Returns null when the ride has nothing to choose here.
static func add_to(page: VBoxContainer, panel: UiInfoPanel, ride: Object) -> UiRideStyle:
	if page == null or panel == null or ride == null:
		return null
	var sender: Callable = func(key: String, value: int) -> bool:
		return panel.run(RideArea.ride_set(panel.object_id, key, value))
	var def: RideDef = ride.get("def") as RideDef
	var how: UiRideStyle = UiRideStyle.new(ride, def, sender, panel.park, "how")
	if how.sections.is_empty():
		how.free()
		how = null
	else:
		page.add_child(how)
	# The extras (F4) go on the same page, under the program.
	UiRideExtras.add_to(page, panel, ride as Ride)
	var music: UiRideStyle = UiRideStyle.new(ride, def, sender, panel.park, "music")
	if music.sections.is_empty():
		music.free()
		music = null
	else:
		page.add_child(music)
	return music if music != null else how


## park is asked when each section shows (UiFeatureGate). With none, both show.
## only: "how" for the program and recipe, "music" for the tune, "" for both.
func _init(shown_ride: Object = null, def: RideDef = null, sender: Callable = Callable(), gate_park: Park = null, only: String = "") -> void:
	_ride = shown_ride
	_send = sender
	add_theme_constant_override(&"separation", roundi(UiScale.dp(6.0)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _ride == null:
		return
	var flat_timed: bool = def != null and def.kind == "flat" and (def.mode == "timed" or def.mode == "power")
	var how: bool = only != "music"
	if how and flat_timed and _ride.get("power") != null and UiFeatureGate.shows(gate_park, "program"):
		_section("power", "Program", PROGRAM_WORDS, PROGRAMS)
	if _ride is Stall:
		var options: Array[Dictionary] = recipe_options(_ride.def)
		if how and options.size() > 1 and UiFeatureGate.shows(gate_park, "recipes"):
			_section("recipe", "Recipe", RECIPE_WORDS, options)
	if only != "how" and _ride.get("music") != null and UiFeatureGate.shows(gate_park, "music"):
		_section("music", "Music", STALL_MUSIC_WORDS if _ride is Stall else MUSIC_WORDS, TUNES)
	if not sections.is_empty():
		var rule: Control = UiKit.divider()
		add_child(rule)
		if only == "music":
			move_child(rule, 0)
		set_process(true)
	refresh()


## The recipes a stall definition offers, house recipe first, in the order of
## StallRecipes.IDS. One entry only means it has no choice.
static func recipe_options(def: StallDef) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if def == null:
		return out
	for id: String in StallRecipes.IDS:
		if StallRecipes.offers(def, id) and RECIPES.has(id):
			out.append({"value": id, "name": RECIPES[id]["name"], "words": RECIPES[id]["words"]})
	return out


func _section(key: String, heading_text: String, intro: String, options: Array[Dictionary]) -> void:
	add_child(UiKit.label(heading_text, 14.0, UiPal.SOFT))
	add_child(UiKit.label(intro, 13.0, UiPal.SOFT))
	var rows: Array[Dictionary] = []
	var target: VBoxContainer = self
	if key == "music":
		_music_row()
		_music_list = UiKit.vbox(6.0)
		_music_list.visible = false
		add_child(_music_list)
		target = _music_list
	for option: Dictionary in options:
		var button: UiButton = UiButton.new("", &"", 120.0, 56.0)
		button.look = UiButton.Look.TILE
		button.tick = true
		button.fit_text = false
		var title_text: String = str(option["name"])
		var value: Variant = option["value"]
		button.tooltip_text = "%s. %s" % [title_text, str(option["words"])]
		button.pressed.connect(choose.bind(key, value))
		var title: Label = UiKit.label(title_text, 15.0, UiPal.INK, true)
		var words: Label = UiKit.label(str(option["words"]), 13.0, UiPal.SOFT)
		var holder: PanelContainer = card(button, title, words)
		var row: Dictionary = {"value": value, "button": button, "title": title, "words": words}
		if key == "music" and value >= 0:
			var line: HBoxContainer = UiKit.hbox(6.0)
			line.add_child(holder)
			var listen: UiButton = UiKit.button("Listen", UiButton.Look.CHIP, &"", 84.0, 56.0)
			listen.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			listen.tooltip_text = "Hear %s for a few seconds. It does not pick it." % title_text
			listen.pressed.connect(listen_to.bind(value))
			line.add_child(listen)
			row["listen"] = listen
			target.add_child(line)
		else:
			target.add_child(holder)
		rows.append(row)
	sections.append({"key": key, "options": rows})


## The chosen tune on one row: its name and words, Listen, and Change.
func _music_row() -> void:
	# The buttons drop under the words when the page is too narrow for both.
	var line: HFlowContainer = HFlowContainer.new()
	line.name = &"MusicRow"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	line.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	var column: VBoxContainer = UiKit.vbox(2.0)
	column.custom_minimum_size.x = UiScale.dp(200.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_music_title = UiKit.label("", 15.0, UiPal.INK, true)
	_music_words = UiKit.label("", 13.0, UiPal.SOFT)
	column.add_child(_music_title)
	column.add_child(_music_words)
	line.add_child(column)
	_music_listen = UiKit.button("Listen", UiButton.Look.CHIP, &"", 84.0, 56.0)
	_music_listen.name = &"MusicListen"
	_music_listen.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Plays the chosen tune, or stops it while it plays (listen_to does both).
	_music_listen.pressed.connect(func() -> void: listen_to(int(value_of("music"))))
	line.add_child(_music_listen)
	_music_change = UiKit.button("Change", UiButton.Look.CHIP, &"", 84.0, 56.0)
	_music_change.name = &"MusicChange"
	_music_change.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_music_change.pressed.connect(toggle_tunes)
	line.add_child(_music_change)
	add_child(line)


## Opens or closes the list of tunes.
func toggle_tunes() -> void:
	if _music_list == null:
		return
	_music_list.visible = not _music_list.visible
	refresh()


## A button with two lines of wrapping words laid over it. The button is the
## touch target and the words ignore the mouse.
static func card(button: UiButton, title: Label, words: Label) -> PanelContainer:
	var holder: PanelContainer = PanelContainer.new()
	holder.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(button)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", roundi(UiScale.dp(12.0)))
	margin.add_theme_constant_override(&"margin_right", roundi(UiScale.dp(34.0)))
	margin.add_theme_constant_override(&"margin_top", roundi(UiScale.dp(8.0)))
	margin.add_theme_constant_override(&"margin_bottom", roundi(UiScale.dp(8.0)))
	holder.add_child(margin)
	var column: VBoxContainer = UiKit.vbox(2.0)
	column.add_child(title)
	column.add_child(words)
	margin.add_child(column)
	return holder


## Plays tune value (0 to 5) for a listen, or stops it when it is playing.
func listen_to(value: int) -> void:
	var audio: AudioDirector = _audio()
	if audio == null or value < 0:
		return
	audio.audition_tune(-1 if audio.auditioning() == value else value)
	refresh()


## Stops a listen that this page started.
func stop_listening() -> void:
	var audio: AudioDirector = _audio()
	if audio != null and audio.auditioning() >= 0:
		audio.audition_tune(-1)


## The audio director of the park screen this page sits in, or null.
func _audio() -> AudioDirector:
	var node: Node = get_parent()
	while node != null:
		var found: Variant = node.get("audio")
		if found is AudioDirector:
			return found
		node = node.get_parent()
	return null


func _exit_tree() -> void:
	stop_listening()


## Sends a choice. The panel says in words when the ride refuses it.
func choose(key: String, value: Variant) -> void:
	if _send.is_valid():
		_send.call(key, value)
	if key == "music" and _music_list != null:
		_music_list.visible = false
	refresh()


## What the ride has now for a key, or -1.
func value_of(key: String) -> Variant:
	if _ride == null:
		return -1
	var now: Variant = _ride.get(key)
	return now if now is int or now is String else -1


## Marks the chosen card of each section.
func refresh() -> void:
	var audio: AudioDirector = _audio()
	_refresh_music_row(audio)
	for section: Dictionary in sections:
		var now: Variant = value_of(str(section["key"]))
		for row: Dictionary in section["options"]:
			var on: bool = row["value"] == now
			var button: UiButton = row["button"]
			button.active = on
			(row["words"] as Label).add_theme_color_override(&"font_color", UiPal.INK if on else UiPal.SOFT)
			var listen: UiButton = row.get("listen")
			if listen != null:
				var playing: bool = audio != null and audio.auditioning() == int(row["value"])
				listen.label = "Stop" if playing else "Listen"


## The compact row follows the tune the ride has now.
func _refresh_music_row(audio: AudioDirector) -> void:
	if _music_title == null:
		return
	var now: Variant = value_of("music")
	for tune: Dictionary in TUNES:
		if tune["value"] == now:
			_music_title.text = str(tune["name"])
			_music_words.text = str(tune["words"])
	var has_tune: bool = int(now) >= 0
	_music_listen.visible = has_tune
	if has_tune:
		var playing: bool = audio != null and audio.auditioning() == int(now)
		_music_listen.label = "Stop" if playing else "Listen"
	_music_change.label = "Close list" if _music_list != null and _music_list.visible else "Change"


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_wait += delta
	if _wait >= 0.5:
		_wait = 0.0
		refresh()
