# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSandboxPage
extends UiPage
## The sandbox setup page (UX 10.2a, DESIGN 4.2): the Sandbox card on the mode
## screen opens it. One screen of large choices (size, land, weather, money,
## research, admission), a small picture of the map from above that follows the
## choices, a dice for the map seed, and Start. Every choice has a default that
## makes a good park, so Start works at once. The ready-made Wide Meadow park is
## one card at the top. The page sends the checked choices up and builds
## nothing itself.

## Start was pressed. options are ScenarioDef.sandbox_choices() of the page.
signal start_pressed(options: Dictionary)
## The ready-made park was chosen.
signal meadow_pressed
## The player wants the list of saved sandbox parks.
signal saves_pressed
## A choice changed. The shell keeps them, so a rebuilt page shows the same ones.
signal choices_changed(options: Dictionary)

const SIDE_DP: float = 220.0
const WIDEST_DP: float = 1000.0
## The widest the picture column grows to.
const MAP_WIDEST_DP: float = 420.0

## The checked choices (ScenarioDef.sandbox_choices form).
var choices: Dictionary = {}
var picture: UiSandboxPicture
var caption_label: Label
var dice_button: UiButton
var start_button: UiButton
var meadow_button: UiButton
var saves_button: UiButton
## The chips of each choice, by key.
var chips: Dictionary[String, HFlowContainer] = {}
## The one line under each choice, by key.
var notes: Dictionary[String, Label] = {}
var cash_stepper: UiStepper
var loan_stepper: UiStepper
var _money_more: VBoxContainer
var _admission_card: Control
var _footer: HBoxContainer
var _left_scroll: ScrollContainer
var _left_box: VBoxContainer


## meadow: the ready-made park, or null for none. options: choices to start
## from (a missing seed is rolled). saved_count: sandbox saves on the device.
func _init(meadow: ScenarioDef = null, options: Dictionary = {}, saved_count: int = 0) -> void:
	super("Sandbox")
	max_width_dp = 100000.0
	var start: Dictionary = options.duplicate()
	if not start.has("seed"):
		start["seed"] = roll_seed()
	choices = ScenarioDef.sandbox_choices(start)
	_arrange()
	if saved_count > 0:
		_saved_card(saved_count)
	if meadow != null:
		_meadow_card(meadow)
	_blocks()
	picture.show_choices(choices, true)
	_refresh()


## A new map number: six digits, so it is easy to read and to say.
static func roll_seed() -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(100000, 999999)


## The left side (picture, seed) and the footer (New map, Start). The right side is the
## page's own scrolling column.
func _arrange() -> void:
	var rows: VBoxContainer = scroller.get_parent() as VBoxContainer
	rows.remove_child(scroller)
	var content: HBoxContainer = UiKit.hbox(12.0)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(content)
	var left_scroll: ScrollContainer = UiKit.scroll()
	left_scroll.size_flags_horizontal = Control.SIZE_FILL
	left_scroll.custom_minimum_size.x = UiScale.dp(SIDE_DP)
	_left_scroll = left_scroll
	content.add_child(left_scroll)
	var left: VBoxContainer = UiKit.vbox(8.0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.add_child(left)
	picture = UiSandboxPicture.new(96.0)
	# The map is square, so the picture is as tall as it is wide (_fit).
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	picture.resized.connect(_size_picture)
	left.add_child(picture)
	caption_label = UiKit.label("", 13.0, UiPal.INK, true)
	left.add_child(caption_label)
	_left_box = left
	dice_button = UiKit.button("New map", UiButton.Look.NORMAL, &"dice", 120.0, 56.0)
	dice_button.tone = &"white"
	dice_button.inline = true
	dice_button.center_content = true
	dice_button.tooltip_text = "Roll a new map number. The land changes, your choices stay."
	dice_button.pressed.connect(func() -> void: pick("seed", roll_seed()))
	content.add_child(scroller)
	_footer = UiKit.hbox(8.0)
	rows.add_child(_footer)
	# The dice sit beside Start, so they stay in view on a short screen.
	_footer.add_child(dice_button)
	start_button = UiKit.primary("Start", &"play")
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.pressed.connect(func() -> void: start_pressed.emit(choices.duplicate()))
	_footer.add_child(start_button)


func _fit() -> void:
	super._fit()
	if not is_inside_tree():
		return
	# Wide windows keep the page in the middle at a readable width.
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	var extra: float = maxf(0.0, (safe.size.x - UiScale.dp(WIDEST_DP)) * 0.5)
	var pad: float = UiScale.dp(8.0)
	_margin.add_theme_constant_override(&"margin_left", roundi(safe.position.x + pad + extra))
	_margin.add_theme_constant_override(&"margin_right", roundi(size.x - safe.end.x + pad + extra))
	# On a wide screen the picture column grows with the screen, so the map is
	# a good size and not a small thing in a tall box.
	if _left_scroll != null:
		# A phone keeps the narrow column: the choices need the room.
		var grows: bool = UiScale.form(get_viewport()) != UiScale.Form.COMPACT and UiScale.text_scale <= 1.3
		var want: float = clampf(safe.size.x * 0.4, UiScale.dp(SIDE_DP), UiScale.dp(MAP_WIDEST_DP)) if grows else UiScale.dp(SIDE_DP)
		_left_scroll.custom_minimum_size.x = want
		_place_dice(grows)
	_size_picture()


## On a roomy screen the dice sit under the map, with its caption. On a phone
## they stay beside Start, so both stay in view on a short screen.
func _place_dice(roomy: bool) -> void:
	if dice_button == null or _left_box == null or _footer == null:
		return
	var want: Node = _left_box if roomy else _footer
	if dice_button.get_parent() == want:
		return
	dice_button.reparent(want, false)
	if roomy:
		_left_box.move_child(dice_button, caption_label.get_index() + 1)
		dice_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		_footer.move_child(dice_button, 0)
		dice_button.size_flags_horizontal = Control.SIZE_FILL


## The picture is as tall as it is wide, but never more than about half of
## the screen's height, so a short screen still shows the caption and the dice.
func _size_picture() -> void:
	if picture == null or not is_inside_tree():
		return
	var room: float = maxf(UiScale.dp(96.0), UiScale.safe_rect(get_viewport()).size.y * 0.55)
	var wanted: float = clampf(picture.size.x, UiScale.dp(96.0), room)
	if not is_equal_approx(picture.custom_minimum_size.y, wanted):
		picture.custom_minimum_size.y = wanted


func _saved_card(count: int) -> void:
	saves_button = UiKit.button("Your sandbox parks", UiButton.Look.NORMAL, &"park", 200.0, 72.0)
	saves_button.tone = &"white"
	saves_button.stacked = true
	saves_button.font_sp = 16.0
	saves_button.sub_label = "%d saved. Open one to go on." % count
	saves_button.custom_minimum_size.y = UiScale.dp(72.0)
	saves_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saves_button.pressed.connect(func() -> void: saves_pressed.emit())
	column.add_child(saves_button)


func _meadow_card(meadow: ScenarioDef) -> void:
	meadow_button = UiKit.button("Ready-made: %s" % meadow.name, UiButton.Look.NORMAL, &"scenery", 200.0, 72.0)
	meadow_button.tone = &"white"
	meadow_button.stacked = true
	meadow_button.font_sp = 16.0
	meadow_button.sub_label = "Lake and low hills. Every ride open. Start in one tap."
	meadow_button.custom_minimum_size.y = UiScale.dp(72.0)
	meadow_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meadow_button.pressed.connect(func() -> void: meadow_pressed.emit())
	column.add_child(meadow_button)


func _blocks() -> void:
	_choice("Size", "size", UiSandboxWords.size_options())
	_choice("Land", "terrain", UiSandboxWords.options_of(ScenarioDef.SANDBOX_TERRAINS, UiSandboxWords.LAND_WORDS))
	_choice("Weather", "climate", UiSandboxWords.options_of(ScenarioDef.SANDBOX_CLIMATES, UiSandboxWords.CLIMATE_WORDS))
	var money: VBoxContainer = section("Money")
	chips["money"] = UiEditorPage.chips([{"id": true, "name": "Money on"}, {"id": false, "name": "Money off"}], choices["money"], func(id: Variant) -> void: _picked("money", id))
	money.add_child(chips["money"])
	notes["money"] = UiKit.label("", 13.0, UiPal.SOFT)
	money.add_child(notes["money"])
	_money_more = UiKit.vbox(6.0)
	money.add_child(_money_more)
	cash_stepper = UiEditorPage.ladder(UiSandboxWords.CASH_STEPS, int(choices["cash"]), func(v: int) -> String: return UiKit.money_whole(v), func(v: int) -> void: _picked("cash", v))
	UiEditorPage.labelled(_money_more, "Starting cash", "", cash_stepper)
	loan_stepper = UiEditorPage.ladder(UiSandboxWords.LOAN_STEPS, int(choices["max_loan"]), UiSandboxWords.loan_words, func(v: int) -> void: _picked("max_loan", v))
	UiEditorPage.labelled(_money_more, "Most the bank will lend", "", loan_stepper)
	_choice("Guests pay", "admission", UiSandboxWords.options_of(ScenarioDef.SANDBOX_ADMISSIONS, UiSandboxWords.ADMISSION_WORDS))
	_admission_card = column.get_child(column.get_child_count() - 1)
	_choice("Research", "research", UiSandboxWords.options_of(ScenarioDef.SANDBOX_RESEARCH, UiSandboxWords.RESEARCH_WORDS))


## A card of chips for one choice, with a line under them about the chosen one.
func _choice(heading_text: String, key: String, options: Array) -> void:
	var box: VBoxContainer = section(heading_text)
	chips[key] = UiEditorPage.chips(options, choices[key], func(id: Variant) -> void: _picked(key, id))
	box.add_child(chips[key])
	notes[key] = UiKit.label("", 13.0, UiPal.SOFT)
	box.add_child(notes[key])


func _picked(key: String, value: Variant) -> void:
	pick(key, value)


## Sets one choice (a chip, a stepper, the dice, or a test). The value is
## checked the way ScenarioDef checks it.
func pick(key: String, value: Variant) -> void:
	var next: Dictionary = choices.duplicate()
	next[key] = value
	choices = ScenarioDef.sandbox_choices(next)
	_refresh()
	choices_changed.emit(choices.duplicate())


## Makes every control show `choices`.
func _refresh() -> void:
	_sync_chips()
	notes["size"].text = UiSandboxWords.size_line(int(choices["size"]))
	notes["terrain"].text = UiSandboxWords.line_of(UiSandboxWords.LAND_WORDS, str(choices["terrain"]))
	notes["climate"].text = UiSandboxWords.line_of(UiSandboxWords.CLIMATE_WORDS, str(choices["climate"]))
	notes["admission"].text = UiSandboxWords.line_of(UiSandboxWords.ADMISSION_WORDS, str(choices["admission"]))
	notes["research"].text = UiSandboxWords.line_of(UiSandboxWords.RESEARCH_WORDS, str(choices["research"]))
	notes["money"].text = UiSandboxWords.money_line(bool(choices["money"]))
	var on: bool = bool(choices["money"])
	_money_more.visible = on
	# With money off nobody pays, so the admission choice has nothing to do.
	_admission_card.visible = on
	caption_label.text = UiSandboxWords.caption(choices)
	picture.show_choices(choices)


## The chip that matches each choice is the lit one.
func _sync_chips() -> void:
	for key: String in chips:
		var row: HFlowContainer = chips[key]
		var current: Variant = choices[key]
		var ids: Array = _ids_of(key)
		for i: int in row.get_child_count():
			var chip: UiButton = row.get_child(i) as UiButton
			chip.active = i < ids.size() and ids[i] == current


func _ids_of(key: String) -> Array:
	match key:
		"size":
			return Array(ScenarioDef.SANDBOX_SIZES)
		"terrain":
			return Array(ScenarioDef.SANDBOX_TERRAINS)
		"climate":
			return Array(ScenarioDef.SANDBOX_CLIMATES)
		"admission":
			return Array(ScenarioDef.SANDBOX_ADMISSIONS)
		"research":
			return Array(ScenarioDef.SANDBOX_RESEARCH)
		"money":
			return [true, false]
	return []
