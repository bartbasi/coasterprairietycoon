# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiScenarioCard
extends PanelContainer
## One campaign park on the list: the picture of its land, the name, the
## difficulty as a number and five pips, the goal in one line, what is new, and
## its state in words and an icon: "Won in March, Year 2", "Not won yet" or
## "Locked". The whole card is one button underneath. A locked card is a
## disabled button, so a tap tells why in words.
##
## info: {"id", "number", "name", "difficulty", "goal", "new_text", "state"
## ("won", "open" or "locked"), "won_text", "goals", "saved", "lock_text"}

signal chosen

var info: Dictionary = {}
var button: UiButton
var picture: UiMapPicture
## The words of the state pill, for tests.
var state_text: String = ""


func _init(item: Dictionary = {}, scenario: ScenarioDef = null) -> void:
	info = item
	var state: String = str(item.get("state", "open"))
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	button = UiKit.button("", UiButton.Look.TILE, &"", 48.0, 48.0)
	if state == "won":
		button.tone = &"mint"
	elif state == "locked":
		button.disabled = true
		button.reason = str(item.get("lock_text", "Locked."))
	button.pressed.connect(func() -> void: chosen.emit())
	add_child(button)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, roundi(UiScale.dp(10.0)))
	add_child(margin)
	var row: HBoxContainer = UiKit.hbox(10.0)
	margin.add_child(row)
	picture = UiMapPicture.new(scenario, 84.0, 112.0)
	picture.locked = state == "locked"
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(picture)
	var ink: Color = UiPal.INK
	var soft: Color = UiPal.INK if state == "won" else UiPal.SOFT
	var column: VBoxContainer = UiKit.vbox(4.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var number: int = int(item.get("number", 0))
	var title_text: String = str(item.get("name", ""))
	if number > 0:
		title_text = "%d. %s" % [number, title_text]
	column.add_child(UiKit.label(title_text, 16.0, ink, true))
	var level: HBoxContainer = UiKit.hbox(6.0)
	level.add_child(UiPips.new(int(item.get("difficulty", 1)), ink))
	var level_label: Label = UiKit.label("Difficulty %d of 5" % int(item.get("difficulty", 1)), 12.0, soft)
	level.add_child(level_label)
	column.add_child(level)
	column.add_child(UiKit.label("Goal: %s" % str(item.get("goal", "")), 12.0, ink))
	var new_text: String = str(item.get("new_text", ""))
	if not new_text.is_empty():
		column.add_child(UiKit.label(new_text, 12.0, soft))
	var pills: HFlowContainer = HFlowContainer.new()
	pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pills.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	pills.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(4.0)))
	column.add_child(pills)
	# A white pill on the white card of an open park would not show.
	var fill: Color = UiPal.PAPER_DIM if state == "open" else UiPal.WHITE
	match state:
		"won":
			state_text = str(item.get("won_text", "Won"))
			pills.add_child(pill(&"check", state_text, fill))
		"locked":
			state_text = "Locked"
			pills.add_child(pill(&"lock", state_text, fill))
		_:
			state_text = "Not won yet"
			pills.add_child(pill(&"flag", state_text, fill))
	if bool(item.get("saved", false)) and state != "locked":
		pills.add_child(pill(&"park", "Park saved", fill))
	var goals: String = str(item.get("goals", ""))
	if not goals.is_empty() and state != "locked":
		pills.add_child(pill(&"star", goals, fill))


## A small white label with an icon: the state of a park in words.
static func pill(icon_name: StringName, text: String, fill: Color = UiPal.WHITE) -> PanelContainer:
	var holder: PanelContainer = PanelContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = UiKit.panel_box(fill, 3.0, Color(0, 0, 0, 0), 14.0, false)
	box.content_margin_left = UiScale.dp(8.0)
	box.content_margin_right = UiScale.dp(8.0)
	holder.add_theme_stylebox_override(&"panel", box)
	var inner: HBoxContainer = UiKit.hbox(5.0)
	holder.add_child(inner)
	var glyph: UiIconView = UiIconView.new(icon_name, 16.0)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(glyph)
	inner.add_child(UiKit.label(text, 12.0, UiPal.INK, true, false))
	return holder
