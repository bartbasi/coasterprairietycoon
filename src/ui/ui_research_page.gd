# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiResearchPage
extends UiLiveBox
## The Research page: the item being worked on, the funding level and the
## seven category switches. Shown only when the scenario lists research.

const LEVEL_ICONS: Array[StringName] = [&"pause", &"flask", &"flask", &"flask"]


func signature() -> String:
	var r: Research = park.research
	var progress: Dictionary = r.progress(park)
	var parts: PackedStringArray = PackedStringArray()
	parts.append(str(r.funding))
	parts.append(str(progress.get("id", "")))
	parts.append(str(progress.get("percent", 0)))
	parts.append(str(progress.get("days_left", 0)))
	for on: bool in r.priorities:
		parts.append("1" if on else "0")
	parts.append(str(r.remaining(park).size()))
	for level: int in 4:
		parts.append(r.check_funding(park, level))
	return "|".join(parts)


func build() -> void:
	var r: Research = park.research
	var now: VBoxContainer = card_box()
	now.add_child(UiKit.label("Researching now", 16.0, UiPal.INK, true))
	var progress: Dictionary = r.progress(park)
	if progress.is_empty():
		var left: int = r.remaining(park).size()
		if left == 0:
			now.add_child(UiKit.label("Everything is researched.", 14.0))
		else:
			now.add_child(UiKit.label("Nothing is being researched. Turn a category on below.", 14.0, UiPal.SOFT))
	else:
		var hero: HBoxContainer = UiKit.hbox(12.0)
		now.add_child(hero)
		var entry: Dictionary = UiCatalog.entry_for_id(park.defs, str(progress["id"]))
		if not entry.is_empty():
			hero.add_child(_picture(entry, 96.0, 128.0))
		var hero_words: VBoxContainer = UiKit.vbox(2.0)
		hero_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hero_words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hero_words.add_child(UiKit.label(str(progress["name"]), 18.0, UiPal.INK, true))
		hero_words.add_child(UiKit.label(str(progress["category_name"]), 13.0, UiPal.SOFT))
		hero.add_child(hero_words)
		var bar_row: HBoxContainer = UiKit.hbox(8.0)
		var bar: UiBar = UiBar.new(16.0)
		bar.value = float(int(progress["percent"])) / 100.0
		bar.fill = UiPal.SKY
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_row.add_child(bar)
		var percent: Label = UiKit.label("%d%%" % int(progress["percent"]), 14.0, UiPal.INK, true, false)
		percent.custom_minimum_size.x = UiScale.dp(48.0)
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bar_row.add_child(percent)
		hero_words.add_child(bar_row)
		var days: int = int(progress["days_left"])
		hero_words.add_child(UiKit.label("About %d days left." % days if days >= 0 else "Funding is off, so nothing moves.", 13.0, UiPal.SOFT))
	var funding: VBoxContainer = card_box()
	funding.add_child(UiKit.label("Funding", 16.0, UiPal.INK, true))
	var levels: HBoxContainer = UiKit.hbox(6.0)
	for level: int in Research.FUNDING_NAMES.size():
		var chip: UiButton = UiKit.button(Research.FUNDING_NAMES[level], UiButton.Look.NORMAL, &"", 72.0, 56.0)
		chip.stacked = true
		chip.sub_label = "Free" if level == 0 else "%s a month" % UiKit.money_whole(Research.MONTH_COST[level])
		chip.font_sp = 14.0
		chip.fit_text = false
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.active = level == r.funding
		var problem: String = r.check_funding(park, level)
		if not problem.is_empty() and level != r.funding:
			chip.disabled = true
			chip.reason = "Cash is below zero. Research waits until it is above zero." if problem == "no_cash" else words(problem)
		chip.pressed.connect(_fund.bind(level))
		levels.add_child(chip)
	funding.add_child(levels)
	var switches: VBoxContainer = card_box()
	switches.add_child(UiKit.label("What to research", 16.0, UiPal.INK, true))
	switches.add_child(UiKit.label("Research works on the first locked item in a category that is on.", 13.0, UiPal.SOFT))
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	flow.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i: int in Research.CATEGORIES.size():
		var on: bool = r.priorities[i]
		var toggle: UiButton = UiKit.button(Research.CATEGORY_NAMES[i], UiButton.Look.NORMAL, &"", 176.0, 56.0)
		toggle.stacked = true
		toggle.sub_label = "On" if on else "Off"
		toggle.font_sp = 14.0
		toggle.active = on
		toggle.pressed.connect(_switch.bind(Research.CATEGORIES[i], not on))
		flow.add_child(toggle)
	switches.add_child(flow)
	var rest: Array[Dictionary] = r.remaining(park)
	if not rest.is_empty():
		var list: VBoxContainer = card_box()
		list.add_child(UiKit.label("Still to research (%d)" % rest.size(), 16.0, UiPal.INK, true))
		var shown: int = 0
		for entry: Dictionary in rest:
			if shown >= 10:
				break
			var row: HBoxContainer = UiKit.hbox(8.0)
			var small: Dictionary = UiCatalog.entry_for_id(park.defs, str(entry["id"]))
			if not small.is_empty():
				row.add_child(_picture(small, 44.0, 60.0))
			row.add_child(UiIconView.new(&"lock", 20.0))
			var name_label: Label = UiKit.label(str(entry["name"]), 14.0)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_label)
			row.add_child(UiKit.label(Research.category_name(str(entry["category"])), 12.0, UiPal.SOFT, false, false))
			list.add_child(row)
			shown += 1
		if rest.size() > shown:
			list.add_child(UiKit.label("and %d more." % (rest.size() - shown), 13.0, UiPal.SOFT))


## A small picture of the thing being researched, in its colored frame.
func _picture(entry: Dictionary, height_dp: float, width_dp: float) -> UiThumbView:
	var view: UiThumbView = UiThumbView.new(entry, height_dp)
	view.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view.custom_minimum_size.x = UiScale.dp(width_dp)
	return view


func _fund(level: int) -> void:
	var outcome: CommandResult = park.execute(ParkArea.set_research(level))
	if not outcome.ok:
		said.emit(words(outcome.error))
	refresh(true)


func _switch(category: String, on: bool) -> void:
	park.execute(ParkArea.set_research_priority(category, on))
	refresh(true)
