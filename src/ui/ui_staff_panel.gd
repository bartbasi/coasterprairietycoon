# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiStaffPanel
extends UiInfoPanel
## The panel for one staff member (UX 8.4). Overview: what they do now, level,
## wage, fire. Duties: a switch per handyman duty. Zone: where they patrol, edit
## it on the map, copy it to others. Training: what the next level gives and
## its fee. Every command goes through the park; the panel only reads.

## The handyman duties, with their words. A panel shows the ones that have work
## in its park (StaffStore.duties_for).
const DUTY_NAMES: Dictionary[String, String] = {
	"empty_bins": "Empty bins",
	"sweep_litter": "Sweep litter",
	"sweep_vomit": "Sweep vomit",
	"water_gardens": "Water gardens",
	"mow_grass": "Mow grass",
	"repair_items": "Fix broken things",
}

const Costumes: GDScript = preload("res://src/models/staff/costumes.gd")

var duty_buttons: Dictionary[String, UiButton] = {}
## An entertainer's costume chips, by costume id. Empty for other staff.
var costume_buttons: Dictionary[String, UiButton] = {}
var train_button: UiButton
var edit_zone_button: UiButton
var whole_button: UiButton
var copy_toggle: UiButton
var copy_button: UiButton
var zone_label: Label
var level_label: Label
var gives_label: Label
var why_label: Label
## The banner shown on the Overview and Training tabs while away.
var away_labels: Array[Label] = []

var _member: StaffMember
var _job: Label
var _wage: Label
var _done: Label
var _since: Label
var _copy_box: VBoxContainer
var _copy_rows: VBoxContainer
var _copy_sig: String = ""
var _copy_open: bool = false
var _copy_pick: Dictionary[int, bool] = {}


func _init(staff_id: int = 0, shown_park: Park = null, tool_host: ToolHost = null) -> void:
	super("staff", staff_id, shown_park, tool_host, &"staff")
	_member = park.staff.member(staff_id) if park != null else null
	if _member == null:
		return
	_build_overview()
	_build_duties()
	_build_zone()
	_build_training()
	refresh()


func gone() -> bool:
	return park == null or park.staff.member(object_id) == null


func position_in_world() -> Vector3:
	return _member.seg_b if _member != null else Vector3.ZERO


static func kind_name(kind: String) -> String:
	return kind.capitalize()


static func job_text(m: StaffMember) -> String:
	if m.state == StaffMember.State.WORKING:
		match m.job:
			"sweep":
				return "Sweeping"
			"empty_bin":
				return "Emptying a bin"
			"inspect":
				return "Inspecting a ride"
			"repair":
				return "Repairing a ride"
			"repair_item":
				return "Fixing something broken"
			"train":
				return "Away for training"
		return "Working"
	if m.job == "train":
		return "Leaving for training"
	if m.state == StaffMember.State.WALKING:
		return "Walking to a job"
	if m.kind == "entertainer":
		return "Entertaining guests"
	return "Walking the paths"


## The words for why training is refused (StaffStore.train_problem).
static func train_words(code: String) -> String:
	match code:
		"no_cash":
			return "Cash is below zero. Training waits until it is above zero."
		"no_entrance":
			return "The park has no entrance to walk to."
	return UiText.problem(code)


## What the next level gives a member of this kind. level is the level reached.
static func level_gives(store: StaffStore, kind: String, level: int) -> String:
	var at: int = clampi(level, 1, 3) - 1
	var parts: PackedStringArray = PackedStringArray()
	match kind:
		"mechanic":
			parts.append("Jobs take %d%% of the time." % StaffStore.WORK_PERCENT[at])
			parts.append("Repairs bring a ride back to condition %d." % RideStore.REPAIR_CONDITION[at])
		"security":
			parts.append("Watches up to %d tiles around them." % StaffStore.GUARD_RADIUS[at])
		"entertainer":
			parts.append("Cheers up guests within %d tiles. That is %d%% of the cheer a level 1 gives." % [StaffStore.CHEER_RADIUS[at], StaffStore.CHEER_FACTOR[at] / 10])
		_:
			parts.append("Jobs take %d%% of the time." % StaffStore.WORK_PERCENT[at])
	parts.append("Walks faster.")
	parts.append("Wage %s a month." % UiKit.money(store.wage(kind, level)))
	return " ".join(parts)


# Tabs ---------------------------------------------------------------------------

func _build_overview() -> void:
	var page: VBoxContainer = add_tab("Overview")
	away_labels.append(_away_banner(page))
	_job = UiKit.heading("")
	page.add_child(_job)
	add_follow(page)
	level_label = value_row(page, "Level")
	_wage = value_row(page, "Monthly wage")
	_done = value_row(page, "Jobs done")
	_since = value_row(page, "Hired")
	var fire: UiButton = UiKit.button("Fire", UiButton.Look.DANGER, &"trash", 120.0, 48.0)
	fire.pressed.connect(func() -> void:
		var card: UiConfirm = UiConfirm.new("Fire %s?" % _member.name, "They leave the park. Firing costs nothing.", "Fire", "Cancel", true)
		card.accepted.connect(func() -> void:
			if run(StaffArea.staff_fire(object_id)):
				close_requested.emit())
		layer_requested.emit(card))
	page.add_child(fire)


## A label that says the member is off for training, in words and not color.
func _away_banner(page: VBoxContainer) -> Label:
	var card: PanelContainer = UiKit.card(UiPal.PAPER_DIM, 8.0, UiPal.EDGE, 12.0, false)
	var row: HBoxContainer = UiKit.hbox(8.0)
	row.add_child(UiIconView.new(&"flask", 24.0))
	var text: Label = UiKit.label("", 14.0, UiPal.INK, true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	card.add_child(row)
	card.visible = false
	text.set_meta(&"card", card)
	page.add_child(card)
	return text


func _build_duties() -> void:
	var page: VBoxContainer = add_tab("Duties")
	match _member.kind:
		"handyman":
			page.add_child(UiKit.label("Switch off a job to stop this handyman doing it. Jobs outside the zone are never taken.", 13.0, UiPal.SOFT))
			for duty: String in StaffStore.duties_for(park):
				if not DUTY_NAMES.has(duty):
					continue
				var button: UiButton = UiKit.button(DUTY_NAMES[duty], UiButton.Look.CHIP, &"check", 176.0, 48.0)
				button.align_left = true
				button.fit_text = false
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				button.pressed.connect(_toggle_duty.bind(duty))
				duty_buttons[duty] = button
				page.add_child(button)
		"mechanic":
			page.add_child(UiKit.label("Mechanics inspect rides when they are due and repair them when they break. They have no duties to switch.", 14.0))
		"security":
			page.add_child(UiKit.label("Guards walk their zone and put off vandals within sight. They have no duties to switch.", 14.0))
		"entertainer":
			page.add_child(UiKit.label("Entertainers walk their zone and cheer up the guests around them. Guests in line wait longer before they give up. They slow down beside lines. They have no duties to switch.", 14.0))
			_build_costumes(page)
		_:
			page.add_child(UiKit.label("No duties to switch.", 14.0, UiPal.SOFT))


## The costume chooser: one chip per costume, free, any time.
func _build_costumes(page: VBoxContainer) -> void:
	page.add_child(UiKit.heading("Costume"))
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	flow.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	page.add_child(flow)
	for id: String in StaffStore.COSTUMES:
		var info: Array = Costumes.INFO.get(id, [id.trim_prefix("costume_").capitalize(), ""])
		var button: UiButton = UiKit.button(str(info[0]), UiButton.Look.CHIP, &"", 96.0, 48.0)
		button.inline = true
		button.pressed.connect(_wear.bind(id))
		costume_buttons[id] = button
		flow.add_child(button)


func _wear(costume: String) -> void:
	if _member == null:
		return
	if run(StaffArea.staff_costume(object_id, costume)):
		say("%s now wears the %s costume." % [_member.name, str(Costumes.INFO.get(costume, [costume])[0]).to_lower()], true)
	refresh()


func _toggle_duty(duty: String) -> void:
	if _member == null:
		return
	run(StaffArea.staff_duty(object_id, duty, not StaffStore.has_duty(_member, duty)))
	refresh()


func _build_zone() -> void:
	var page: VBoxContainer = add_tab("Zone")
	page.add_child(UiKit.label("A zone is a set of squares, each 4 by 4 tiles. This member works only inside it. No squares means the whole park.", 13.0, UiPal.SOFT))
	zone_label = UiKit.heading("")
	page.add_child(zone_label)
	edit_zone_button = UiKit.primary("Edit zone", &"locate")
	edit_zone_button.pressed.connect(func() -> void: request.emit("zone", object_id))
	page.add_child(edit_zone_button)
	whole_button = UiKit.button("Whole park", UiButton.Look.NORMAL, &"", 120.0, 48.0)
	whole_button.pressed.connect(func() -> void:
		if run(StaffArea.staff_zone(object_id, [])):
			say("%s now works the whole park." % _member.name, true)
		refresh())
	page.add_child(whole_button)
	copy_toggle = UiKit.button("Copy zone to others", UiButton.Look.NORMAL, &"", 120.0, 48.0)
	copy_toggle.pressed.connect(func() -> void:
		_copy_open = not _copy_open
		refresh())
	page.add_child(copy_toggle)
	_copy_box = UiKit.vbox(6.0)
	_copy_rows = UiKit.vbox(4.0)
	_copy_box.add_child(_copy_rows)
	copy_button = UiKit.primary("Copy")
	copy_button.pressed.connect(_copy_zone)
	_copy_box.add_child(copy_button)
	_copy_box.visible = false
	page.add_child(_copy_box)


func _copy_zone() -> void:
	var to: Array = []
	for id: int in park.staff.ids:
		if _copy_pick.get(id, false) and park.staff.member(id) != null:
			to.append(id)
	if to.is_empty():
		return
	if run(StaffArea.staff_zone_copy(object_id, to)):
		say("Zone copied to %d %s." % [to.size(), "other" if to.size() == 1 else "others"], true)
		_copy_pick.clear()
		_copy_open = false
	refresh()


func _build_training() -> void:
	var page: VBoxContainer = add_tab("Training")
	away_labels.append(_away_banner(page))
	var level_row: Label = UiKit.heading("")
	page.add_child(level_row)
	gives_label = UiKit.label("", 14.0)
	page.add_child(gives_label)
	train_button = UiKit.primary("Train")
	train_button.stacked = true
	train_button.custom_minimum_size.y = UiScale.dp(64.0)
	train_button.pressed.connect(_train)
	page.add_child(train_button)
	why_label = UiKit.label("", 13.0, UiPal.INK)
	page.add_child(why_label)
	page.set_meta(&"level_row", level_row)


func _train() -> void:
	if _member == null:
		return
	if run(StaffArea.staff_train(object_id)):
		say("%s is off for a day of training." % _member.name, true)
	refresh()


# Refresh ------------------------------------------------------------------------

func refresh() -> void:
	if _member == null or gone():
		return
	var m: StaffMember = _member
	title_label.text = "%s, %s" % [m.name, kind_name(m.kind)]
	_job.text = job_text(m)
	level_label.text = "%d of 3" % m.level
	_wage.text = UiKit.money(park.staff.wage(m.kind, m.level))
	_done.text = str(m.jobs_done)
	_since.text = UiText.ago(park.clock, m.hired_tick)
	_refresh_away(m)
	_refresh_duties(m)
	_refresh_zone(m)
	_refresh_training(m)


func away_words(m: StaffMember) -> String:
	if not StaffStore.is_training(m):
		return ""
	if StaffStore.is_away(m):
		var seconds: int = maxi(0, m.work_end - park.clock.tick) / SimClock.TICKS_PER_SECOND
		return "Away for training. Back in about %s at level %d." % [UiKit.duration(seconds), mini(3, m.level + 1)]
	return "Leaving for training. Walking to the entrance."


func _refresh_away(m: StaffMember) -> void:
	var words: String = away_words(m)
	for text: Label in away_labels:
		if text.text != words:
			text.text = words
		(text.get_meta(&"card") as Control).visible = not words.is_empty()


func _refresh_duties(m: StaffMember) -> void:
	for id: String in costume_buttons:
		var worn: bool = m.costume == id
		costume_buttons[id].active = worn
	for duty: String in duty_buttons:
		var on: bool = StaffStore.has_duty(m, duty)
		var button: UiButton = duty_buttons[duty]
		button.active = on
		button.label = "%s: %s" % [DUTY_NAMES[duty], "On" if on else "Off"]
		button.icon = &"check" if on else &"no"


## "Whole park" or "12 squares, about 192 tiles".
func zone_words(m: StaffMember) -> String:
	if m.zone.is_empty():
		return "Zone: the whole park"
	var cells: int = m.zone.size()
	return "Zone: %d %s, about %d tiles" % [cells, "square" if cells == 1 else "squares", cells * StaffStore.ZONE_CELL * StaffStore.ZONE_CELL]


func _refresh_zone(m: StaffMember) -> void:
	zone_label.text = zone_words(m)
	whole_button.disabled = m.zone.is_empty()
	whole_button.reason = "It already works the whole park."
	whole_button.badge = &"no" if m.zone.is_empty() else &""
	var others: Array[StaffMember] = _others_of_kind(m)
	copy_toggle.disabled = others.is_empty()
	copy_toggle.reason = "There is no other member of staff of this kind."
	copy_toggle.badge = &"no" if others.is_empty() else &""
	copy_toggle.active = _copy_open and not others.is_empty()
	_copy_box.visible = _copy_open and not others.is_empty()
	var sig: String = ""
	for other: StaffMember in others:
		sig += "%d," % other.id
	if sig != _copy_sig and not _held(_copy_rows) and not UiScrollList.touched(_copy_rows):
		_copy_sig = sig
		_build_copy_rows(others)
	var picked: int = 0
	for other: StaffMember in others:
		if _copy_pick.get(other.id, false):
			picked += 1
	copy_button.disabled = picked == 0
	copy_button.reason = "Tick the staff to copy to."
	copy_button.badge = &"no" if picked == 0 else &""
	copy_button.label = "Copy to %d" % picked if picked > 0 else "Copy"
	for row: Node in _copy_rows.get_children():
		var chip: UiButton = row as UiButton
		if chip != null:
			var on: bool = _copy_pick.get(int(chip.get_meta(&"staff_id")), false)
			chip.active = on
			chip.icon = &"check" if on else &""


func _others_of_kind(m: StaffMember) -> Array[StaffMember]:
	var out: Array[StaffMember] = []
	for id: int in park.staff.ids:
		var other: StaffMember = park.staff.member(id)
		if other != null and other.kind == m.kind and other.id != m.id:
			out.append(other)
	return out


func _build_copy_rows(others: Array[StaffMember]) -> void:
	UiKit.clear(_copy_rows)
	var keep: Dictionary[int, bool] = {}
	for other: StaffMember in others:
		keep[other.id] = _copy_pick.get(other.id, false)
		var chip: UiButton = UiKit.button("%s, level %d" % [other.name, other.level], UiButton.Look.CHIP, &"", 160.0, 48.0)
		chip.align_left = true
		chip.fit_text = false
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.set_meta(&"staff_id", other.id)
		chip.pressed.connect(func() -> void:
			_copy_pick[other.id] = not _copy_pick.get(other.id, false)
			refresh())
		_copy_rows.add_child(chip)
	_copy_pick = keep


func _held(node: Node) -> bool:
	for child: Node in node.get_children():
		var button: UiButton = child as UiButton
		if button != null and button.is_held():
			return true
	return false


func _refresh_training(m: StaffMember) -> void:
	var level_row: Label = pages[3].get_meta(&"level_row") as Label
	level_row.text = "Level %d of 3" % m.level
	var next: int = m.level + 1
	if m.level >= 3:
		gives_label.text = "Fully trained. There is no higher level."
	else:
		gives_label.text = "Level %d: %s" % [next, level_gives(park.staff, m.kind, next)]
	var problem: String = park.staff.train_problem(park, m.id)
	var outcome: CommandResult = park.check(StaffArea.staff_train(m.id))
	var fee: int = outcome.cost if outcome.cost > 0 else StaffStore.train_fee(m.level)
	if m.level >= 3:
		train_button.label = "Fully trained"
		train_button.sub_label = ""
	else:
		train_button.label = "Train to level %d" % next
		train_button.sub_label = "%s and a day away" % UiKit.money(fee) if park.finance.enabled else "A day away"
	train_button.disabled = not problem.is_empty()
	train_button.reason = train_words(problem) if not problem.is_empty() else ""
	train_button.badge = &"no" if not problem.is_empty() else &""
	# While the member is already away the banner says it; the reason line is for refusals.
	why_label.text = train_words(problem) if not problem.is_empty() and not StaffStore.is_training(m) else ""
	why_label.visible = not why_label.text.is_empty()
