# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiScenarioSheet
extends UiModal
## The details of one park (UX 10.3): the picture, the blurb, the goal, the
## deadline, the starting cash, the milestones, and Start. A park with a saved
## game offers Continue and Start over. A locked park says what opens it and
## its Start is off. The buttons stay at the bottom while the rest scrolls.

signal start_pressed(scenario_id: String)
signal continue_pressed(slot: String)
signal start_over_pressed(scenario_id: String)

var scenario_id: String = ""
var start_button: UiButton
var continue_button: UiButton
var over_button: UiButton
var scroller: ScrollContainer
## Every line of text on the sheet, for tests.
var lines: PackedStringArray = PackedStringArray()


## book: the campaign. saved: the newest saved park of this scenario (a
## SaveStore.list_parks() entry), or {}.
func _init(campaign: UiCampaignBook = null, def: ScenarioDef = null, saved: Dictionary = {}) -> void:
	super(700.0)
	if campaign == null or def == null:
		return
	scenario_id = def.id
	fill_height_dp = 560.0
	var item: Dictionary = campaign.entry(def.id)
	var in_campaign: bool = not item.is_empty()
	var open: bool = campaign.is_open(def.id) if in_campaign else true
	var record: Dictionary = campaign.progress.entry(def.id)
	var won: bool = bool(record.get("won", false))
	add_title(def.name)
	lines.append(def.name)
	# The picture stays on the left. The words scroll on the right, so a short
	# phone screen still shows the Start button and the goal.
	var split: HBoxContainer = UiKit.hbox(12.0)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)
	var side: VBoxContainer = UiKit.vbox(6.0)
	side.custom_minimum_size.x = UiScale.dp(190.0)
	split.add_child(side)
	var picture: UiMapPicture = UiMapPicture.new(def, 130.0)
	picture.locked = not open
	side.add_child(picture)
	scroller = UiKit.scroll()
	split.add_child(scroller)
	var content: VBoxContainer = UiKit.vbox(10.0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.add_child(content)
	# State in words, with an icon.
	var pills: HFlowContainer = HFlowContainer.new()
	pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pills.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	pills.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(4.0)))
	content.add_child(pills)
	if in_campaign:
		var state_words: String = "Not won yet"
		var state_icon: StringName = &"flag"
		if not open:
			state_words = "Locked"
			state_icon = &"lock"
		elif won:
			state_words = UiCampaignBook.won_text(record)
			state_icon = &"check"
		pills.add_child(UiScenarioCard.pill(state_icon, state_words, UiPal.PAPER_DIM))
		lines.append(state_words)
		if won and int(record.get("value", 0)) > 0:
			var best: String = "Best park value %s" % UiKit.money_whole(int(record["value"]))
			pills.add_child(UiScenarioCard.pill(&"coin", best, UiPal.PAPER_DIM))
			lines.append(best)
	if not saved.is_empty():
		var saved_words: String = "Park saved"
		if not str(saved.get("date_text", "")).is_empty():
			saved_words += ": %s" % str(saved["date_text"])
		pills.add_child(UiScenarioCard.pill(&"park", saved_words, UiPal.PAPER_DIM))
		lines.append(saved_words)
	if not open:
		var why: String = "%s %s" % [campaign.unlock_text(int(item["group"])), campaign.unlock_progress(int(item["group"]))]
		content.add_child(UiKit.label(why, 14.0, UiPal.INK, true))
		lines.append(why)
	if not def.blurb.is_empty():
		content.add_child(UiKit.label(def.blurb, 14.0))
		lines.append(def.blurb)
	# The facts.
	content.add_child(UiKit.divider())
	var level: HBoxContainer = UiKit.hbox(8.0)
	level.add_child(UiKit.label("Difficulty", 14.0, UiPal.SOFT, false, false))
	level.add_child(UiPips.new(def.difficulty))
	level.add_child(UiKit.label("%d of 5" % def.difficulty, 14.0, UiPal.INK, true, false))
	content.add_child(level)
	lines.append("Difficulty %d of 5" % def.difficulty)
	content.add_child(_fact("Goal", UiCampaignBook.goal_long(def)))
	var tiles: HFlowContainer = HFlowContainer.new()
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tiles.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	tiles.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	content.add_child(tiles)
	var deadline: String = UiCampaignBook.deadline_text(def)
	if not deadline.is_empty():
		tiles.add_child(_tile(&"sun", "Deadline", deadline))
	tiles.add_child(_tile(&"cash", "Starting cash", UiKit.money_whole(def.cash)))
	if def.loan > 0:
		tiles.add_child(_tile(&"money", "Starting loan", UiKit.money_whole(def.loan)))
	tiles.add_child(_tile(&"land", "Map", UiCampaignBook.map_text(def)))
	if in_campaign:
		var fresh: String = campaign.new_text(def.id)
		content.add_child(_fact("What is new", fresh))
		var rides: PackedStringArray = campaign.new_rides(def.id)
		if not rides.is_empty():
			content.add_child(_fact("New rides", ", ".join(rides)))
	if not def.milestones.is_empty():
		content.add_child(UiKit.divider())
		var done: int = mini(int(record.get("milestones", 0)), def.milestones.size())
		var heading: String = "Milestones"
		if done > 0:
			heading += ": best so far %d of %d" % [done, def.milestones.size()]
		content.add_child(UiKit.heading(heading))
		lines.append(heading)
		for i: int in def.milestones.size():
			var text: String = "%d. %s" % [i + 1, str(def.milestones[i].get("text", ""))]
			content.add_child(UiKit.label(text, 14.0))
			lines.append(text)
	# The buttons, under the scrolling part.
	# Large text stacks the two buttons, so neither word is cut short.
	var footer: BoxContainer = UiKit.hbox(8.0)
	if not saved.is_empty() and open and UiScale.text_scale > 1.2:
		footer = UiKit.vbox(8.0)
	body.add_child(footer)
	if not saved.is_empty() and open:
		continue_button = UiKit.primary("Continue", &"play")
		continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var slot: String = str(saved.get("slot", ""))
		continue_button.pressed.connect(func() -> void: continue_pressed.emit(slot))
		footer.add_child(continue_button)
		over_button = UiKit.button("Start over", UiButton.Look.NORMAL, &"undo", 120.0, 56.0)
		over_button.pressed.connect(func() -> void: start_over_pressed.emit(scenario_id))
		footer.add_child(over_button)
	else:
		start_button = UiKit.primary("Start", &"play")
		start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not open:
			start_button.disabled = true
			start_button.badge = &"lock"
			start_button.reason = campaign.unlock_text(int(item["group"]))
		start_button.pressed.connect(func() -> void: start_pressed.emit(scenario_id))
		footer.add_child(start_button)


## A name and its value, the value wrapping under the name when it is long.
func _fact(name_text: String, value_text: String) -> VBoxContainer:
	var box: VBoxContainer = UiKit.vbox(0.0)
	box.add_child(UiKit.label(name_text, 12.0, UiPal.SOFT))
	box.add_child(UiKit.label(value_text, 14.0, UiPal.INK, true))
	lines.append("%s %s" % [name_text, value_text])
	return box


## A fact as a small tile: a picture, the name in small type and the value in
## bold. The words are the same as for _fact.
func _tile(icon_name: StringName, name_text: String, value_text: String) -> PanelContainer:
	var holder: PanelContainer = PanelContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_stylebox_override(&"panel", UiKit.panel_box(UiPal.PAPER_DIM, 8.0, Color(0, 0, 0, 0), 12.0, false))
	var row: HBoxContainer = UiKit.hbox(8.0)
	holder.add_child(row)
	var glyph: UiIconView = UiIconView.new(icon_name, 30.0)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)
	var words: VBoxContainer = UiKit.vbox(0.0)
	words.add_child(UiKit.label(name_text, 12.0, UiPal.SOFT, false, false))
	words.add_child(UiKit.label(value_text, 14.0, UiPal.INK, true, false))
	row.add_child(words)
	lines.append("%s %s" % [name_text, value_text])
	return holder
