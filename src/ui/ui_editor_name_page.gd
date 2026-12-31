# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEditorNamePage
extends UiEditorPage
## Step 5 (DESIGN 4.3, UX 11.2): the name, a short description and a difficulty
## from 1 to 5, then Test play and Save. What still stops the scenario from
## being saved is listed, each with a button to the step that fixes it.

signal test_requested
signal save_requested
signal step_requested(step: int, tile: Vector2i)

const LEVEL_WORDS: PackedStringArray = ["Very easy", "Easy", "Medium", "Hard", "Very hard"]

var name_field: LineEdit
var blurb_field: TextEdit
var test_button: UiButton
var save_button: UiButton
var problem_box: VBoxContainer
var level_note: Label
var _level_chips: Array[UiButton] = []


func _init(session: Park = null, tool_host: ToolHost = null) -> void:
	super("Name and test", session, tool_host)
	var d: ScenarioDraft = park.scenario.draft
	var words: VBoxContainer = block("Name")
	name_field = LineEdit.new()
	name_field.text = d.name
	name_field.max_length = ScenarioDraft.MAX_NAME
	name_field.placeholder_text = "Name your scenario"
	_style(name_field, 56.0)
	name_field.text_changed.connect(func(_t: String) -> void: _send_info())
	words.add_child(name_field)
	words.add_child(UiKit.label("A few words about it", 14.0, UiPal.SOFT))
	blurb_field = TextEdit.new()
	blurb_field.text = d.blurb
	blurb_field.placeholder_text = "What is this park about? (optional)"
	blurb_field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	blurb_field.custom_minimum_size = Vector2(0.0, UiScale.dp(96.0))
	blurb_field.add_theme_font_size_override(&"font_size", UiScale.sp(16.0))
	blurb_field.add_theme_font_override(&"font", UiFont.regular())
	blurb_field.add_theme_color_override(&"font_color", UiPal.INK)
	blurb_field.add_theme_color_override(&"font_placeholder_color", UiPal.SOFT)
	blurb_field.add_theme_stylebox_override(&"normal", UiKit.panel_box(Color.WHITE, 10.0, UiPal.EDGE, 12.0, false))
	blurb_field.add_theme_stylebox_override(&"focus", UiKit.panel_box(Color.WHITE, 10.0, UiPal.INK, 12.0, false))
	blurb_field.text_changed.connect(func() -> void:
		if blurb_field.text.length() > ScenarioDraft.MAX_BLURB:
			blurb_field.text = blurb_field.text.left(ScenarioDraft.MAX_BLURB)
		_send_info())
	words.add_child(blurb_field)
	var level: VBoxContainer = block("Difficulty")
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	for n: int in range(1, 6):
		var chip: UiButton = UiKit.button(str(n), UiButton.Look.CHIP, &"", 56.0, 48.0)
		chip.active = d.rule("difficulty") == n
		chip.pressed.connect(_pick_level.bind(n))
		_level_chips.append(chip)
		row.add_child(chip)
	level.add_child(row)
	level_note = UiKit.label(LEVEL_WORDS[clampi(d.rule("difficulty") - 1, 0, 4)], 14.0, UiPal.SOFT)
	level.add_child(level_note)
	problem_box = block("")
	var go: VBoxContainer = block("")
	test_button = UiKit.button("Test play", UiButton.Look.NORMAL, &"play", 160.0, 56.0)
	test_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test_button.pressed.connect(func() -> void:
		_send_info()
		test_requested.emit())
	go.add_child(test_button)
	go.add_child(UiKit.label("Test play opens the scenario as a player gets it. Back returns here.", 13.0, UiPal.SOFT))
	save_button = UiKit.button("Save scenario", UiButton.Look.PRIMARY, &"check", 160.0, 56.0)
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(func() -> void:
		_send_info()
		save_requested.emit())
	go.add_child(save_button)
	refresh()


func _style(field: LineEdit, height_dp: float) -> void:
	field.custom_minimum_size = Vector2(0.0, UiScale.dp(height_dp))
	field.add_theme_font_size_override(&"font_size", UiScale.sp(18.0))
	field.add_theme_font_override(&"font", UiFont.regular())
	field.add_theme_color_override(&"font_color", UiPal.INK)
	field.add_theme_color_override(&"font_placeholder_color", UiPal.SOFT)
	field.add_theme_color_override(&"caret_color", UiPal.INK)
	field.add_theme_stylebox_override(&"normal", UiKit.panel_box(Color.WHITE, 10.0, UiPal.EDGE, 12.0, false))
	field.add_theme_stylebox_override(&"focus", UiKit.panel_box(Color.WHITE, 10.0, UiPal.INK, 12.0, false))


func _send_info() -> void:
	var d: ScenarioDraft = park.scenario.draft
	send(ScenarioEditArea.info(name_field.text, blurb_field.text, d.rule("difficulty")))
	refresh()


func _pick_level(n: int) -> void:
	var d: ScenarioDraft = park.scenario.draft
	if send(ScenarioEditArea.info(d.name, d.blurb, n)):
		for i: int in _level_chips.size():
			_level_chips[i].active = i + 1 == n
		level_note.text = LEVEL_WORDS[n - 1]


## What still stops the scenario from being saved.
func refresh() -> void:
	UiKit.clear(problem_box)
	var problems: Array[Dictionary] = ScenarioEditor.problems(park)
	if problems.is_empty():
		problem_box.add_child(UiKit.label("Nothing is missing. It can be saved.", 15.0, UiPal.INK, true))
		save_button.disabled = false
		return
	problem_box.add_child(UiKit.heading("Needs work"))
	save_button.disabled = false
	for p: Dictionary in problems:
		var row: HBoxContainer = UiKit.hbox(8.0)
		row.add_child(UiIconView.new(&"warn", 24.0, UiPal.RED))
		var text: Label = UiKit.label(str(p["text"]), 14.0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var step: int = int(p["step"])
		var fix: UiButton = UiKit.button("Go to %s" % UiEditorWords.step_name(step), UiButton.Look.NORMAL, &"", 120.0, 48.0)
		fix.inline = true
		var tile: Vector2i = Vector2i(-1, -1)
		if p.has("tile"):
			tile = Vector2i(int(p["tile"][0]), int(p["tile"][1]))
		fix.pressed.connect(func() -> void: step_requested.emit(step, tile))
		row.add_child(fix)
		problem_box.add_child(row)
