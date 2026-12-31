# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEditorRulesPage
extends UiEditorPage
## Step 4 (DESIGN 4.3, UX 11.2): money, how guests pay, and the goal. The
## usual choices are on top. Everything else is behind "More settings".

const CASH: PackedInt32Array = [100000, 200000, 300000, 500000, 750000, 1000000, 1500000, 2000000, 3000000, 5000000, 10000000, 20000000, 50000000, 100000000]
const LOANS: PackedInt32Array = [0, 500000, 1000000, 2000000, 3000000, 5000000, 7500000, 10000000, 20000000, 50000000, 100000000]
const GUEST_CASH: PackedInt32Array = [1000, 2000, 3000, 4000, 5000, 6000, 8000, 10000, 12000, 14000, 20000, 30000, 50000]
const GUESTS: PackedInt32Array = [10, 25, 50, 100, 200, 300, 500, 750, 1000, 1500, 2000]
const VALUES: PackedInt32Array = [100000, 250000, 500000, 1000000, 2500000, 5000000, 10000000, 25000000, 50000000, 100000000]
const INCOME: PackedInt32Array = [20000, 50000, 100000, 200000, 500000, 1000000, 2000000, 5000000]
const RATES: PackedInt32Array = [0, 100, 200, 300, 400, 500, 600, 800, 1000, 1500, 2000]
const RATINGS: PackedInt32Array = [100, 200, 300, 400, 500, 600, 700, 800, 900, 1000]

var goal_box: VBoxContainer
var more_box: VBoxContainer
var more_button: UiButton
var milestone_box: VBoxContainer
var _goal_note: Label


func _init(session: Park = null, tool_host: ToolHost = null) -> void:
	super("Rules", session, tool_host)
	var d: ScenarioDraft = park.scenario.draft
	var money: VBoxContainer = block("Money")
	labelled(money, "Starting cash", "What the player has on the first day.", ladder(CASH, d.rule("cash"), _money, _set_rule.bind("cash")))
	labelled(money, "Most the bank will lend", "Zero means no loans. The player may borrow up to this.", ladder(LOANS, d.rule("max_loan"), _money, _set_rule.bind("max_loan")))
	var pay: VBoxContainer = block("How guests pay")
	var options: Array = []
	for id: String in UiEditorWords.ADMISSION_NAMES:
		options.append({"id": id, "name": UiEditorWords.ADMISSION_NAMES[id]})
	pay.add_child(chips(options, d.admission, func(id: String) -> void:
		send(ScenarioEditArea.rule("admission", id))
		_rebuild_pay_note()))
	goal_box = block("Goal")
	_build_goal()
	more_button = UiKit.button("More settings", UiButton.Look.NORMAL, &"gear", 200.0, 48.0)
	more_button.pressed.connect(_toggle_more)
	column.add_child(more_button)
	more_box = UiKit.vbox(12.0)
	more_box.visible = false
	column.add_child(more_box)


func _money(cents: int) -> String:
	return UiKit.money_whole(cents)


func _set_rule(value: int, key: String) -> void:
	send(ScenarioEditArea.rule(key, value))


func _rebuild_pay_note() -> void:
	pass


# The goal -----------------------------------------------------------------------

func _objective() -> Dictionary:
	return park.scenario.draft.objective


func _build_goal() -> void:
	UiKit.clear(goal_box)
	goal_box.add_child(UiKit.heading("Goal"))
	var o: Dictionary = _objective()
	var options: Array = []
	for g: Array in UiEditorWords.GOALS:
		options.append({"id": g[0], "name": g[1]})
	goal_box.add_child(chips(options, str(o.get("kind", "")), _pick_goal))
	_goal_note = UiKit.label(UiEditorWords.goal_sentence(o), 14.0, UiPal.INK, true)
	goal_box.add_child(_goal_note)
	var kind: String = str(o.get("kind", ""))
	match kind:
		"guests":
			labelled(goal_box, "Guests", "", ladder(GUESTS, int(o.get("target", 300)), UiKit.number, _set_goal_key.bind("target")))
		"park_value":
			labelled(goal_box, "Park value", "", ladder(VALUES, int(o.get("target", 5000000)), _money, _set_goal_key.bind("target")))
		"ride_income":
			labelled(goal_box, "A month's ride income", "", ladder(INCOME, int(o.get("target", 200000)), _money, _set_goal_key.bind("target")))
			var months: UiStepper = UiStepper.new()
			months.setup(1, 3, 1, int(o.get("months", 2)), func(v: int) -> String: return "%d month%s" % [v, "" if v == 1 else "s"])
			months.changed.connect(_set_goal_key.bind("months"))
			labelled(goal_box, "For how many months in a row", "", months)
		"coasters":
			var count: UiStepper = UiStepper.new()
			count.setup(1, 10, 1, int(o.get("target", 2)), func(v: int) -> String: return "%d coasters" % v)
			count.changed.connect(_set_goal_key.bind("target"))
			labelled(goal_box, "Coasters", "", count)
		"rescue":
			labelled(goal_box, "Rating to reach", "", ladder(RATINGS, int(o.get("rating", 500)), UiKit.rating, _set_goal_key.bind("rating")))
			labelled(goal_box, "Guests to have", "", ladder(GUESTS, int(o.get("guests", 300)), UiKit.number, _set_goal_key.bind("guests")))
			var hold: UiStepper = UiStepper.new()
			hold.setup(1, 24, 1, int(o.get("months", 3)), func(v: int) -> String: return "%d months" % v)
			hold.changed.connect(_set_goal_key.bind("months"))
			labelled(goal_box, "Keep it for", "", hold)
	if kind != "":
		var deadline: UiStepper = UiStepper.new()
		var at: int = maxi(0, UiEditorWords.DEADLINES.find(int(o.get("deadline_months", 0))))
		deadline.setup(0, UiEditorWords.DEADLINES.size() - 1, 1, at, func(i: int) -> String:
			var months_left: int = UiEditorWords.DEADLINES[i]
			return "No deadline" if months_left == 0 else "%d months" % months_left)
		deadline.changed.connect(_set_deadline)
		labelled(goal_box, "Deadline", "Miss it and the park is lost, unless it can't be lost.", deadline)


func _pick_goal(kind: String) -> void:
	var made: Dictionary = UiEditorWords.starter_goal(kind)
	if send(ScenarioEditArea.goal(made, _milestones())):
		_build_goal()


func _milestones() -> Array:
	var out: Array = []
	for m: Dictionary in park.scenario.draft.milestones:
		out.append(m.duplicate(true))
	return out


func _set_goal_key(value: int, key: String) -> void:
	var o: Dictionary = _objective().duplicate(true)
	o[key] = value
	if send(ScenarioEditArea.goal(o, _milestones())):
		_goal_note.text = UiEditorWords.goal_sentence(_objective())


func _set_deadline(index: int) -> void:
	var o: Dictionary = _objective().duplicate(true)
	var months: int = UiEditorWords.DEADLINES[index]
	if months == 0:
		o.erase("deadline_months")
	else:
		o["deadline_months"] = months
	if send(ScenarioEditArea.goal(o, _milestones())):
		_goal_note.text = UiEditorWords.goal_sentence(_objective())


# More settings ----------------------------------------------------------------------

func _toggle_more() -> void:
	more_box.visible = not more_box.visible
	more_button.label = "Fewer settings" if more_box.visible else "More settings"
	if more_box.visible and more_box.get_child_count() == 0:
		_build_more()


func _build_more() -> void:
	var d: ScenarioDraft = park.scenario.draft
	var loan: VBoxContainer = _more_block("Loan")
	labelled(loan, "Starting loan", "Already part of the starting cash.", ladder(LOANS, d.rule("loan"), _money, _set_rule.bind("loan")))
	labelled(loan, "Yearly interest", "", ladder(RATES, d.rule("loan_rate"), func(bp: int) -> String: return "%s%%" % (str(bp / 100) if bp % 100 == 0 else "%.1f" % (bp / 100.0)), _set_rule.bind("loan_rate")))
	var guests: VBoxContainer = _more_block("Guests")
	var fee: UiStepper = UiStepper.new()
	fee.setup(0, 10000, 50, d.rule("entrance_fee"), func(v: int) -> String: return UiKit.money(v))
	fee.changed.connect(_set_rule.bind("entrance_fee"))
	labelled(guests, "Entrance fee", "Used when guests pay at the gate or both.", fee)
	labelled(guests, "Lowest cash a guest brings", "", ladder(GUEST_CASH, d.rule("guest_cash_min"), _money, _set_rule.bind("guest_cash_min")))
	labelled(guests, "Highest cash a guest brings", "", ladder(GUEST_CASH, d.rule("guest_cash_max"), _money, _set_rule.bind("guest_cash_max")))
	labelled(guests, "Most guests in the park", "", ladder(GUESTS, d.rule("guest_limit"), UiKit.number, _set_rule.bind("guest_limit")))
	labelled(guests, "Park rating at the start", "", ladder(RATINGS, d.rule("park_rating"), UiKit.rating, _set_rule.bind("park_rating")))
	var world: VBoxContainer = _more_block("Weather and time")
	var climates: Array = []
	for id: String in UiEditorWords.CLIMATE_NAMES:
		climates.append({"id": id, "name": UiEditorWords.CLIMATE_NAMES[id]})
	world.add_child(chips(climates, d.climate, func(id: String) -> void: send(ScenarioEditArea.rule("climate", id))))
	var month: UiStepper = UiStepper.new()
	month.setup(0, 11, 1, d.rule("start_month"), func(v: int) -> String: return UiKit.MONTHS_LONG[clampi(v, 0, 11)])
	month.changed.connect(_set_rule.bind("start_month"))
	labelled(world, "Month it starts", "", month)
	var rules: VBoxContainer = _more_block("Rules")
	for t: Array in UiEditorWords.TOGGLES:
		var key: String = str(t[0])
		var toggle: UiButton = UiKit.button(str(t[1]), UiButton.Look.CHIP, &"", 200.0, 48.0)
		toggle.active = d.rule(key) == 1
		toggle.badge = &"check" if toggle.active else &""
		toggle.pressed.connect(func() -> void:
			var on: bool = park.scenario.draft.rule(key) == 0
			if send(ScenarioEditArea.rule(key, 1 if on else 0)):
				toggle.active = on
				toggle.badge = &"check" if on else &"")
		rules.add_child(toggle)
		rules.add_child(UiKit.label(str(t[2]), 13.0, UiPal.SOFT))
	milestone_box = _more_block("Milestones")
	_build_milestones()


func _more_block(heading_text: String) -> VBoxContainer:
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 12.0)
	var box: VBoxContainer = UiKit.vbox(8.0)
	card.add_child(box)
	box.add_child(UiKit.heading(heading_text))
	more_box.add_child(card)
	return box


## Up to five small goals on the way (DESIGN 20).
func _build_milestones() -> void:
	UiKit.clear(milestone_box)
	milestone_box.add_child(UiKit.heading("Milestones"))
	milestone_box.add_child(UiKit.label("Small goals on the way. They show in the goal list and give the player a pat on the back.", 13.0, UiPal.SOFT))
	var list: Array[Dictionary] = park.scenario.draft.milestones
	for i: int in list.size():
		var row: HBoxContainer = UiKit.hbox(8.0)
		var text: Label = UiKit.label(UiEditorWords.milestone_sentence(list[i]), 14.0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var remove: UiButton = UiKit.button("Remove", UiButton.Look.NORMAL, &"trash", 96.0, 48.0)
		remove.inline = true
		remove.pressed.connect(_remove_milestone.bind(i))
		row.add_child(remove)
		milestone_box.add_child(row)
	if list.size() < ScenarioDraft.MAX_MILESTONES:
		var add_row: HFlowContainer = HFlowContainer.new()
		add_row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
		add_row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
		for kind: Array in UiEditorWords.MILESTONES:
			var add: UiButton = UiKit.button("Add: %s" % kind[1], UiButton.Look.NORMAL, &"plus", 120.0, 48.0)
			add.inline = true
			add.pressed.connect(_add_milestone.bind(kind))
			add_row.add_child(add)
		milestone_box.add_child(add_row)


## A new milestone of this kind, with a target in the middle of its range.
func _add_milestone(kind: Array) -> void:
	var list: Array = _milestones()
	var target: int = int(kind[2]) * 4
	list.append({"kind": str(kind[0]), "target": clampi(target, int(kind[2]), int(kind[3]))})
	if send(ScenarioEditArea.goal(_objective().duplicate(true), list)):
		_build_milestones()


func _remove_milestone(index: int) -> void:
	var list: Array = _milestones()
	list.remove_at(index)
	if send(ScenarioEditArea.goal(_objective().duplicate(true), list)):
		_build_milestones()
