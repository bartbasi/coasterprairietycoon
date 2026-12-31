# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiManageScreen
extends UiPage
## The management screens in one place (UX 9): Finance, Guests, Staff, Rides
## and Goal. A chip row picks the page. A page is built once. Once a second its
## numbers are updated in place. It is rebuilt only when its list changes (a
## ride, a staff member or a thought is added or goes), and never while a
## button on it is held, so a tap or a scroll is never cut short.

signal ride_requested(ride_id: int)
signal stall_requested(stall_id: int)
signal staff_requested(staff_id: int)
## The patrol zone tool for this staff member (the mechanic tip on the Staff page).
signal zone_requested(staff_id: int)
signal guest_hint(text: String)
## The fireworks page asked for the editor (slot 0 is a new show), or for a
## launch pad to be placed. The VIP page asked to find the guest.
signal fireworks_requested(slot: int)
signal launch_pad_requested
signal guest_requested(guest_id: int)

const TABS: Array[Array] = [
	["finance", "Finance"], ["graphs", "Graphs"], ["guests", "Guests"], ["staff", "Staff"], ["rides", "Rides"],
	["research", "Research"], ["marketing", "Marketing"], ["rating", "Rating"], ["goal", "Goal"],
	["fireworks", "Fireworks"], ["vip", "VIP"], ["records", "Records"],
]

const RIDE_VIEWS: Array[Array] = [["rides", "Rides"], ["stalls", "Stalls and shops"], ["facilities", "Facilities"]]
const RIDE_SORTS: Array[Array] = [
	["need", "Needs you"], ["name", "Name"], ["profit", "Profit"], ["excitement", "Excitement"], ["riders", "Riders"], ["age", "Age"],
]
const STALL_SORTS: Array[Array] = [["need", "Needs you"], ["name", "Name"], ["profit", "Profit"], ["riders", "Sold"]]

const TAB_ICONS: Dictionary[String, StringName] = {
	"finance": &"cash", "graphs": &"up2", "guests": &"guests", "staff": &"staff", "rides": &"coaster", "goal": &"flag",
	"research": &"flask", "marketing": &"megaphone", "rating": &"star", "fireworks": &"fireworks", "vip": &"vip", "records": &"star",
}

var park: Park
var tab: String = "finance"
var _chips: Dictionary[String, UiButton] = {}
var _content: VBoxContainer
var _sig: String = ""
var _chip_scroll: ScrollContainer
## Text that changes while the page stays: bound label by key, and what to show.
var _bound: Dictionary[String, Label] = {}
var _texts: Dictionary[String, String] = {}
## Other things to update in place (a button that turns on or off).
var _updaters: Array[Callable] = []
var _timer: float = 0.0
var _has_goal: bool = false
## Rides page: which list ("rides", "stalls" or "facilities") and how it is sorted.
var rides_view: String = "rides"
var rides_sort: String = "need"
## Guests page: the list's sort and the thought it is limited to.
var guests_sort: String = "happy"
var guests_thought: String = ""
var guests_thought_text: String = ""


func _init(shown_park: Park = null, first_tab: String = "finance") -> void:
	super("Manage the park")
	max_width_dp = 1000.0
	park = shown_park
	tab = first_tab
	_has_goal = park != null and park.scenario != null and park.scenario.has_objective()
	var row: HBoxContainer = UiKit.hbox(4.0)
	for entry: Array in TABS:
		var key: String = str(entry[0])
		if not _tab_shown(key):
			continue
		var chip: UiButton = UiKit.button(str(entry[1]), UiButton.Look.CHIP, TAB_ICONS.get(key, &""), 80.0, 48.0)
		chip.inline = true
		chip.pressed.connect(show_tab.bind(key))
		_chips[key] = chip
		row.add_child(chip)
	var chip_scroll: ScrollContainer = UiKit.scroll(true)
	chip_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chip_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_chip_scroll = chip_scroll
	chip_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	chip_scroll.add_child(row)
	column.add_child(chip_scroll)
	_content = UiKit.vbox(8.0)
	column.add_child(_content)
	show_tab(tab)


## On a short screen (a phone, the Fold's cover) the tabs move up beside the
## Back button, in place of the title, so the page gets the row they took and
## the tabs stay in reach while it scrolls.
func _fit() -> void:
	super()
	if not is_inside_tree() or _chip_scroll == null:
		return
	var short: bool = UiScale.safe_rect(get_viewport()).size.y < UiScale.dp(560.0)
	var in_bar: bool = _chip_scroll.get_parent() == _bar
	if short == in_bar:
		return
	_chip_scroll.get_parent().remove_child(_chip_scroll)
	title_label.visible = not short
	if short:
		_chip_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bar.add_child(_chip_scroll)
	else:
		_chip_scroll.size_flags_horizontal = Control.SIZE_FILL
		column.add_child(_chip_scroll)
		column.move_child(_chip_scroll, 0)


## A page shows only when the park has that system. A scenario that leaves
## research or a live rating off never sees its page.
func _tab_shown(key: String) -> bool:
	match key:
		"goal":
			return _has_goal
		"research":
			return not park.research.items(park).is_empty()
		"marketing", "rating":
			return park.rating.live
		"fireworks":
			return UiShowWords.usable(park)
		"vip":
			return UiShowWords.vip_relevant(park)
		"records":
			return not park.records.is_empty() or UiFeatureGate.shows(park, "records")
	return true


func show_tab(key: String) -> void:
	tab = key if _chips.has(key) else "finance"
	for k: String in _chips:
		_chips[k].active = k == tab
	_reveal_chip()
	_sig = ""
	refresh(true)


## Scrolls the tab row so the chosen tab shows whole. The row has no size until
## the screen has been laid out, so this waits a frame (and does it again once
## the screen enters the tree, for a tab chosen before that).
func _reveal_chip() -> void:
	if _chip_scroll == null or not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(self) or not is_inside_tree() or not _chips.has(tab):
		return
	_chip_scroll.ensure_control_visible(_chips[tab])


func _enter_tree() -> void:
	_reveal_chip()


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= 1.0:
		_timer = 0.0
		refresh(false)


func refresh(force: bool) -> void:
	if park == null:
		return
	var sig: String = "%s|%s" % [tab, _structure()]
	if force or sig != _sig:
		# A held button is never freed: wait for the next check.
		if not force and (_button_held(_content) or UiScrollList.touched(_content)):
			return
		_sig = sig
		_rebuild()
	_update()


## True when a button under node has a finger or mouse button down on it.
func _button_held(node: Node) -> bool:
	for child: Node in node.get_children():
		var button: UiButton = child as UiButton
		if button != null and button.is_held():
			return true
		if _button_held(child):
			return true
	return false


func _rebuild() -> void:
	UiKit.clear(_content)
	_bound.clear()
	_updaters.clear()
	_texts = _texts_now()
	match tab:
		"finance":
			_show_finance()
		"graphs":
			_show_page(UiGraphPage.new(park))
		"guests":
			_show_guests()
		"staff":
			_show_staff()
		"rides":
			_show_rides()
		"research":
			_show_page(UiResearchPage.new(park))
		"marketing":
			_show_page(UiMarketingPage.new(park))
		"rating":
			_show_page(UiRatingPage.new(park))
		"goal":
			_show_goal()
		"fireworks":
			var shows: UiShowPage = UiShowPage.new(park)
			shows.edit_requested.connect(fireworks_requested.emit)
			shows.pad_requested.connect(launch_pad_requested.emit)
			_show_page(shows)
		"records":
			_show_page(UiRecordsPage.new(park))
		"vip":
			var vip: UiVipPage = UiVipPage.new(park)
			vip.find_requested.connect(guest_requested.emit)
			_show_page(vip)


## Sets every bound label and runs every updater with the park as it is now.
func _update() -> void:
	_texts = _texts_now()
	for key: String in _bound:
		var label_node: Label = _bound[key]
		if is_instance_valid(label_node) and label_node.text != _texts.get(key, ""):
			label_node.text = _texts.get(key, "")
	for updater: Callable in _updaters:
		updater.call()


## What the page is made of. When this changes the page is rebuilt.
func _structure() -> String:
	match tab:
		"finance":
			var parts: PackedStringArray = PackedStringArray()
			parts.append("on" if park.finance.enabled else "off")
			parts.append("neg" if park.finance.cash < 0 else "pos")
			parts.append("warn" if UiCashWatch.warning_on(park) else "")
			parts.append("wages" if not UiCashWatch.wages_line(park).is_empty() else "")
			var now: Dictionary = park.finance.month_totals(0)
			var last: Dictionary = park.finance.month_totals(1)
			for id: String in Finance.CATEGORIES:
				if int(now.get(id, 0)) != 0 or int(last.get(id, 0)) != 0:
					parts.append(id)
			return ",".join(parts)
		"guests":
			var parts2: PackedStringArray = PackedStringArray()
			parts2.append("lost" if int(park.guests.stats(park)["lost"]) > 0 else "")
			for entry: Variant in park.guests.thought_summary(park):
				var t: Dictionary = entry
				parts2.append("%s:%d" % [str(t["text"]), UiThoughtMood.of(str(t["id"]))])
			return "|".join(parts2)
		"staff":
			var ids: PackedStringArray = PackedStringArray()
			for id: int in park.staff.ids:
				ids.append(str(id))
			# The tip comes and goes with the mechanics' zones and the rides.
			return ",".join(ids) + ("|zone_tip:%d" % first_mechanic() if StaffStore.mechanic_zone_tip(park) else "")
		"rides":
			var parts3: PackedStringArray = PackedStringArray()
			parts3.append("%s:%s" % [rides_view, rides_sort])
			if rides_view == "rides":
				for id: int in rides_order():
					parts3.append("r%d:%s" % [id, park.rides.ride(id).name])
				parts3.append("busiest:%d" % busiest_ride())
			else:
				for id: int in stalls_order(rides_view == "facilities"):
					parts3.append("s%d:%s" % [id, park.stalls.stall(id).name])
			parts3.append("n%d,%d" % [park.rides.ids.size(), park.stalls.ids.size()])
			return "|".join(parts3)
		"goal":
			var parts4: PackedStringArray = PackedStringArray()
			var o: Dictionary = park.scenario.objective(park)
			parts4.append(str(o.get("text", "")))
			for entry: Variant in park.scenario.milestones(park):
				var m: Dictionary = entry
				parts4.append("%s:%s:%d" % [str(m["text"]), str(m["done"]), int(m["target"])])
			return "|".join(parts4)
	return ""


## The numbers and words that change while the page stays.
func _texts_now() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	match tab:
		"finance":
			if not park.finance.enabled:
				return out
			out["cash"] = UiKit.money_exact(park.finance.cash)
			var now: Dictionary = park.finance.month_totals(0)
			var last: Dictionary = park.finance.month_totals(1)
			var profit_now: int = 0
			var profit_last: int = 0
			for kind: String in ["income", "expense"]:
				var sum_now: int = 0
				var sum_last: int = 0
				for i: int in Finance.CATEGORIES.size():
					if Finance.KINDS[i] != kind:
						continue
					var id: String = Finance.CATEGORIES[i]
					var a: int = int(now.get(id, 0))
					var b: int = int(last.get(id, 0))
					out["n:" + id] = UiKit.money_exact(a)
					out["l:" + id] = UiKit.money_exact(b)
					sum_now += a
					sum_last += b
				out["n:total_" + kind] = UiKit.money_exact(sum_now)
				out["l:total_" + kind] = UiKit.money_exact(sum_last)
			for i: int in Finance.CATEGORIES.size():
				if Finance.KINDS[i] != "financing":
					profit_now += int(now.get(Finance.CATEGORIES[i], 0))
					profit_last += int(last.get(Finance.CATEGORIES[i], 0))
			out["n:profit"] = UiKit.money_exact(profit_now)
			out["l:profit"] = UiKit.money_exact(profit_last)
			out["trend"] = trend_words(profit_now, profit_last)
			out["cash_warn"] = UiCashWatch.warning_line(park)
			out["wages"] = UiCashWatch.wages_line(park)
		"guests":
			var stats: Dictionary = park.guests.stats(park)
			out["in_park"] = UiKit.number(int(stats["in_park"]))
			out["arrivals"] = UiKit.number(int(stats["arrivals_today"]))
			out["turned"] = UiKit.number(int(stats["turned_away_today"]))
			out["mood"] = _mood_word(int(stats["avg_happiness"]))
			out["mood_pct"] = "%d%%" % (clampi(int(stats["avg_happiness"]), 0, 1000) / 10)
			out["cash"] = UiKit.money_exact(int(stats["avg_cash"]))
			out["time"] = UiKit.duration(int(stats["avg_time_s"]))
			out["lost"] = str(stats["lost"])
			var index: int = 0
			for entry: Variant in park.guests.thought_summary(park):
				out["t%d" % index] = "x%d" % int((entry as Dictionary)["count"])
				index += 1
		"staff":
			out["title"] = "Your staff (%d)" % park.staff.ids.size()
			for id: int in park.staff.ids:
				var m: StaffMember = park.staff.member(id)
				out["s%d" % id] = "Level %d. %s" % [m.level, UiStaffPanel.job_text(m)]
		"rides":
			for id: int in park.rides.ids:
				var r: Ride = park.rides.ride(id)
				out["r%d" % id] = ride_line(r)
			for id: int in park.stalls.ids:
				var st: Stall = park.stalls.stall(id)
				out["s%d" % id] = "%s Profit %s." % [month_words(st.sold_this_month, st.sold_last_month, "sold"), UiKit.money_exact(stall_profit(st))]
		"goal":
			var o: Dictionary = park.scenario.objective(park)
			out["now"] = "%s now." % UiText.goal_line(o)
			out["months_left"] = str(o.get("months_left", ""))
			out["pct"] = "%d%%" % (clampi(int(o.get("progress", 0)), 0, 1000) / 10)
			var index2: int = 0
			for entry: Variant in park.scenario.milestones(park):
				var m2: Dictionary = entry
				out["m%d" % index2] = UiText.goal_part(m2)
				index2 += 1
	return out


## A label that shows _texts[key] and is kept up to date.
func _bind(key: String, label_node: Label) -> void:
	label_node.text = _texts.get(key, "")
	_bound[key] = label_node


## A name and value row whose value is kept up to date.
func _pair(name_text: String, key: String, color: Color = UiPal.INK) -> HBoxContainer:
	var row: HBoxContainer = UiKit.pair(name_text, "", color)
	_bind(key, row.get_child(1) as Label)
	return row


## Puts a self refreshing page in the content and keeps it current.
func _show_page(page: UiLiveBox) -> void:
	page.said.connect(guest_hint.emit)
	page.confirm_requested.connect(func(card: Control) -> void: add_child(card))
	_content.add_child(page)
	page.refresh(true)
	_updaters.append(func() -> void: page.refresh(false))


## Puts the loan card at the top of the page, or, when it is taller than the
## page (large text), far enough that the Borrow buttons are whole. Waits for the layout.
func _scroll_to_loan(loan: Control) -> void:
	for i: int in 3:
		if not is_inside_tree():
			return
		await get_tree().process_frame
	if not is_instance_valid(loan) or scroller == null:
		return
	var origin: float = float(scroller.scroll_vertical) - scroller.global_position.y
	var at: float = loan.global_position.y + origin - UiScale.dp(8.0)
	var borrow: Control = loan.find_child("Borrow", true, false) as Control
	if borrow != null:
		var buttons_end: float = borrow.global_position.y + borrow.size.y + origin + UiScale.dp(12.0)
		at = maxf(at, buttons_end - scroller.size.y)
	scroller.scroll_vertical = maxi(0, roundi(at))


## Scrolls the page so a card is on screen (after a thought was tapped).
func _show_in_view(node: Control) -> void:
	if is_instance_valid(node) and scroller != null and node.is_inside_tree():
		scroller.ensure_control_visible(node)


## The coaster goal (kind "coasters") of the scenario, in its objective or one
## of its parts, or an empty dictionary.
func _coaster_goal() -> Dictionary:
	return UiText.coaster_goal_of(park.scenario.def)


## One row per coaster for a coaster goal: a tick when it counts, the reason in
## plain words when it does not, and a small note that a closed coaster stops
## counting at a month's end.
func _add_coaster_rows() -> void:
	var goal: Dictionary = _coaster_goal()
	if goal.is_empty():
		return
	var wanted: int = int(goal.get("excitement", 0))
	var length: int = int(goal.get("length", 0))
	var different: bool = bool(goal.get("different", false))
	var card: VBoxContainer = _card()
	card.add_child(UiKit.label("Your coasters", 16.0, UiPal.INK, true))
	var summary: Label = UiKit.label("", 14.0, UiPal.INK)
	summary.name = &"CoasterSummary"
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(summary)
	var rows: VBoxContainer = UiKit.vbox(4.0)
	rows.name = &"CoasterRows"
	card.add_child(rows)
	card.add_child(UiKit.label("A coaster that is closed at the end of a month stops counting.", 12.0, UiPal.SOFT))
	var last: Array = [null]
	_updaters.append(func() -> void:
		var list: Array[Dictionary] = Objectives.coaster_rows(park, wanted, length, different)
		var key: String = str(list)
		if last[0] == key:
			return
		last[0] = key
		summary.text = UiText.coaster_goal_line(park, goal)
		UiKit.clear(rows)
		if list.is_empty():
			rows.add_child(UiKit.label("You have no coaster yet.", 14.0, UiPal.SOFT))
		for row: Dictionary in list:
			var ride: Ride = park.rides.ride(int(row["ride"]))
			var counts: bool = bool(row["counts"])
			var line: HBoxContainer = UiKit.hbox(8.0)
			var mark: UiIconView = UiIconView.new(&"check" if counts else &"no", 24.0)
			mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(mark)
			# The name, and the reason under it where there is room for the numbers.
			var words: VBoxContainer = UiKit.vbox(0.0)
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(words)
			words.add_child(UiKit.label(str(row["name"]), 14.0, UiPal.INK, true))
			var why: Label = UiKit.label(UiText.coaster_row_words(park, row, list, goal), 13.0, UiPal.SOFT if counts else UiPal.RED)
			why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.add_child(why)
			rows.add_child(line))
	_updaters.back().call()


## The guest count of the goal (the objective dictionary or one of its parts), or 0.
func _goal_guests(o: Dictionary) -> int:
	var parts: Array = o.get("parts", [])
	if parts.is_empty():
		parts = [o]
	for entry: Variant in parts:
		var p: Dictionary = entry
		if str(p.get("unit", "")) == "guests":
			return int(p.get("target", 0))
	return 0


func _card() -> VBoxContainer:
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 10.0)
	_content.add_child(card)
	var box: VBoxContainer = UiKit.vbox(6.0)
	card.add_child(box)
	return box


# Finance ----------------------------------------------------------------------

func _show_finance() -> void:
	if not park.finance.enabled:
		var off: VBoxContainer = _card()
		off.add_child(UiKit.label("Money is switched off in this park. Nothing costs and nothing pays.", 14.0))
		return
	var negative: bool = park.finance.cash < 0
	var head: VBoxContainer = _card()
	head.add_child(_pair("Cash", "cash", UiPal.RED if negative else UiPal.INK))
	if UiCashWatch.warning_on(park):
		# The same words as the chip's card, with the sign: never color alone.
		var warn_row: HBoxContainer = UiKit.hbox(8.0)
		var sign_icon: UiIconView = UiIconView.new(&"warn", 24.0, UiPal.RED)
		sign_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		warn_row.add_child(sign_icon)
		var warn: Label = UiKit.label("", 13.0, UiPal.RED if negative else UiPal.INK)
		warn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bind("cash_warn", warn)
		warn_row.add_child(warn)
		head.add_child(warn_row)
	if not UiCashWatch.wages_line(park).is_empty():
		var wages: Label = UiKit.label("", 13.0, UiPal.SOFT)
		_bind("wages", wages)
		head.add_child(wages)
	_finance_hero()
	if park.finance.max_loan > 0:
		var loan: UiLoanCard = UiLoanCard.new(park)
		loan.name = &"LoanCard"
		_show_page(loan)
		if loan.short():
			# Short of cash: the page opens on the loan, not above it.
			_scroll_to_loan.call_deferred(loan)
	var now: Dictionary = park.finance.month_totals(0)
	var last: Dictionary = park.finance.month_totals(1)
	var table: VBoxContainer = _card()
	table.add_child(_finance_row("", "", "", true))
	_set_row_text(table.get_child(0), "This month", "Last month")
	for kind: String in ["income", "expense"]:
		var first: bool = true
		for i: int in Finance.CATEGORIES.size():
			if Finance.KINDS[i] != kind:
				continue
			var id: String = Finance.CATEGORIES[i]
			if int(now.get(id, 0)) == 0 and int(last.get(id, 0)) == 0:
				continue
			if first:
				table.add_child(UiKit.divider())
				table.add_child(UiKit.label("Income" if kind == "income" else "Costs", 14.0, UiPal.SOFT, true))
				first = false
			table.add_child(_finance_row(Finance.NAMES[i], "n:" + id, "l:" + id, false))
		if not first:
			table.add_child(_finance_row("Total", "n:total_" + kind, "l:total_" + kind, true))
	table.add_child(UiKit.divider())
	table.add_child(_finance_row("Profit", "n:profit", "l:profit", true))


## What came in less what went out in one month. Loans and repayments are not
## profit, so the financing lines are left out.
func _profit_of(totals: Dictionary) -> int:
	var sum: int = 0
	for i: int in Finance.CATEGORIES.size():
		if Finance.KINDS[i] != "financing":
			sum += int(totals.get(Finance.CATEGORIES[i], 0))
	return sum


## One sentence on how this month compares with the last.
static func trend_words(now_cents: int, last_cents: int) -> String:
	var diff: int = now_cents - last_cents
	if diff == 0:
		return "The same as last month."
	if diff > 0:
		return "%s better than last month." % UiKit.money_exact(diff)
	return "%s lower than last month." % UiKit.money_exact(-diff)


## The profit of up to the last six months, oldest first, and their names.
func profit_months() -> Dictionary:
	var values: PackedInt64Array = PackedInt64Array()
	var names: PackedStringArray = PackedStringArray()
	var first: int = mini(5, park.finance.current_month)
	for ago: int in range(first, -1, -1):
		values.append(_profit_of(park.finance.month_totals(ago)))
		names.append(UiKit.MONTHS[(park.clock.start_month + park.finance.current_month - ago) % 12])
	return {"values": values, "names": names}


## The big card at the top of Finance: this month's profit, whether it beats
## last month, and the last few months as bars.
func _finance_hero() -> void:
	var box: VBoxContainer = _card()
	var top: HBoxContainer = UiKit.hbox(10.0)
	var arrow: UiIconView = UiIconView.new(&"flat", 40.0)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(arrow)
	var words: VBoxContainer = UiKit.vbox(2.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(UiKit.label("Profit this month", 13.0, UiPal.SOFT))
	var big: Label = UiKit.label("", 26.0, UiPal.INK, true, false)
	words.add_child(big)
	var trend: Label = UiKit.label("", 13.0, UiPal.INK)
	_bind("trend", trend)
	words.add_child(trend)
	top.add_child(words)
	box.add_child(top)
	var bars: UiTrendBars = UiTrendBars.new(120.0)
	bars.amount_text = func(cents: int) -> String: return UiKit.money_exact(cents)
	box.add_child(bars)
	box.add_child(UiKit.label("Profit by month. Loans and repayments are not counted.", 12.0, UiPal.SOFT))
	_updaters.append(func() -> void:
		var now_p: int = _profit_of(park.finance.month_totals(0))
		var last_p: int = _profit_of(park.finance.month_totals(1))
		big.text = UiKit.money_exact(now_p)
		arrow.icon = &"up2" if now_p > last_p else (&"down2" if now_p < last_p else &"flat")
		var data: Dictionary = profit_months()
		bars.set_data(data["values"], data["names"]))


## Sets the two column words of a heading row made by _finance_row.
func _set_row_text(row: Node, a: String, b: String) -> void:
	(row.get_child(1) as Label).text = a
	(row.get_child(2) as Label).text = b


## A row with a name and two numbers. The numbers are bound to the keys.
func _finance_row(name_text: String, key_now: String, key_last: String, bold: bool) -> HBoxContainer:
	var row: HBoxContainer = UiKit.hbox(8.0)
	var left: Label = UiKit.label(name_text, 14.0, UiPal.INK, bold)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.clip_text = true
	left.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(left)
	for key: String in [key_now, key_last]:
		var cell: Label = UiKit.label("", 14.0, UiPal.INK, bold, false)
		cell.custom_minimum_size.x = UiScale.dp(96.0)
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(cell)
		if not key.is_empty():
			_bind(key, cell)
	return row


# Guests -----------------------------------------------------------------------

func _show_guests() -> void:
	var stats: Dictionary = park.guests.stats(park)
	_guest_hero()
	var box: VBoxContainer = _card()
	box.add_child(_pair("Came in today", "arrivals"))
	box.add_child(_pair("Turned away today", "turned"))
	box.add_child(_pair("Average cash", "cash"))
	box.add_child(_pair("Average time in the park", "time"))
	if int(stats["lost"]) > 0:
		box.add_child(_pair("Lost guests", "lost"))
	var thoughts: Array = park.guests.thought_summary(park)
	var list: VBoxContainer = _card()
	list.add_child(UiKit.label("What guests are saying", 16.0, UiPal.INK, true))
	if thoughts.is_empty():
		list.add_child(UiKit.label("Nothing yet. Guests speak up once they have been here a while.", 13.0, UiPal.SOFT))
	var index: int = 0
	var most: int = 1
	for entry: Variant in thoughts:
		most = maxi(most, int((entry as Dictionary)["count"]))
	if not thoughts.is_empty():
		list.add_child(UiKit.label("Tap one to see the guests who think it.", 13.0, UiPal.SOFT))
	var guest_list: UiGuestList = UiGuestList.new(park, guests_sort, guests_thought, guests_thought_text)
	guest_list.guest_chosen.connect(guest_requested.emit)
	guest_list.view_changed.connect(func(sort: String, thought: String, text: String) -> void:
		guests_sort = sort
		guests_thought = thought
		guests_thought_text = text)
	var guests_card: PanelContainer = UiKit.card(UiPal.PAPER, 10.0)
	var share_bars: Array[UiBar] = []
	for entry: Variant in thoughts:
		var t: Dictionary = entry
		var mood: int = UiThoughtMood.of(str(t["id"]))
		var tap: PanelContainer = PanelContainer.new()
		tap.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
		var tap_button: UiButton = UiKit.button("", UiButton.Look.NORMAL, &"", 48.0, 48.0)
		tap_button.tone = &"white"
		var thought_id: String = str(t["id"])
		var thought_text: String = str(t["text"])
		tap_button.pressed.connect(func() -> void:
			guest_list.show_thought(thought_id, thought_text)
			_show_in_view.call_deferred(guests_card))
		tap.add_child(tap_button)
		var margin: MarginContainer = MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for edge: String in ["left", "top", "right", "bottom"]:
			margin.add_theme_constant_override("margin_" + edge, roundi(UiScale.dp(6.0)))
		tap.add_child(margin)
		var row: HBoxContainer = UiKit.hbox(6.0)
		margin.add_child(row)
		row.add_child(UiIconView.new(UiThoughtMood.icon(mood), 22.0))
		var middle: VBoxContainer = UiKit.vbox(2.0)
		middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		middle.add_child(UiKit.label(str(t["text"]), 14.0))
		var share: UiBar = UiBar.new(8.0)
		share.fill = UiPal.TEAL if mood > 0 else (UiPal.ORANGE if mood < 0 else UiPal.BLUE)
		share.value = float(int(t["count"])) / float(most)
		share_bars.append(share)
		middle.add_child(share)
		row.add_child(middle)
		var count: Label = UiKit.label("", 14.0, UiPal.INK, true, false)
		_bind("t%d" % index, count)
		row.add_child(count)
		list.add_child(tap)
		index += 1
	_content.add_child(guests_card)
	var guests_box: VBoxContainer = UiKit.vbox(6.0)
	guests_card.add_child(guests_box)
	guests_box.add_child(guest_list)
	_updaters.append(guest_list.refresh)
	_updaters.append(func() -> void:
		var now_thoughts: Array = park.guests.thought_summary(park)
		var now_most: int = 1
		for entry: Variant in now_thoughts:
			now_most = maxi(now_most, int((entry as Dictionary)["count"]))
		for i: int in mini(share_bars.size(), now_thoughts.size()):
			share_bars[i].value = float(int((now_thoughts[i] as Dictionary)["count"])) / float(now_most))


## The big card at the top of Guests: a face for the mood, the mood in words
## and as a bar, and how many guests are in the park.
func _guest_hero() -> void:
	var box: VBoxContainer = _card()
	var top: HBoxContainer = UiKit.hbox(12.0)
	var face: UiIconView = UiIconView.new(&"smile", 56.0)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(face)
	var words: VBoxContainer = UiKit.vbox(2.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label("Average mood", 13.0, UiPal.SOFT))
	var mood_label: Label = UiKit.label("", 24.0, UiPal.INK, true, false)
	_bind("mood", mood_label)
	words.add_child(mood_label)
	var bar: UiBar = UiBar.new(14.0)
	words.add_child(bar)
	top.add_child(words)
	var crowd: VBoxContainer = UiKit.vbox(0.0)
	crowd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var count_label: Label = UiKit.label("", 28.0, UiPal.INK, true, false)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bind("in_park", count_label)
	crowd.add_child(count_label)
	var caption: Label = UiKit.label("in the park", 12.0, UiPal.SOFT, false, false)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	crowd.add_child(caption)
	top.add_child(crowd)
	box.add_child(top)
	_updaters.append(func() -> void:
		var happy: int = int(park.guests.stats(park)["avg_happiness"])
		bar.value = clampf(float(happy) / 1000.0, 0.0, 1.0)
		bar.fill = UiPal.TEAL if happy >= 400 else UiPal.ORANGE
		face.icon = &"smile" if happy >= 600 else (&"flat_face" if happy >= 400 else &"frown"))


func _mood_word(thousandths: int) -> String:
	# stats() gives whole points of 1000 per guest, so 700 means 70 percent.
	if thousandths >= 800:
		return "Delighted"
	if thousandths >= 600:
		return "Happy"
	if thousandths >= 400:
		return "Fine"
	if thousandths >= 200:
		return "Unhappy"
	return "Miserable"


# Staff ------------------------------------------------------------------------

## One pill for each kind of staff the park has: the role icon and how many.
func _staff_counts() -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	flow.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	for kind: String in ["handyman", "mechanic", "entertainer", "security"]:
		var count: int = 0
		for id: int in park.staff.ids:
			if park.staff.member(id).kind == kind:
				count += 1
		if count > 0:
			flow.add_child(UiScenarioCard.pill(staff_icon(kind), "%s: %d" % [kind.capitalize(), count], UiPal.PAPER_DIM))
	return flow


func _show_staff() -> void:
	if StaffStore.mechanic_zone_tip(park):
		_content.add_child(zone_tip_card())
	var hire: VBoxContainer = _card()
	hire.add_child(UiKit.label("Hire", 16.0, UiPal.INK, true))
	hire.add_child(UiKit.label(hire_blurb(), 13.0, UiPal.SOFT))
	var row: HFlowContainer = HFlowContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	for kind: String in hire_kinds():
		var problem: String = park.staff.hire_problem(park, kind)
		# The same words and numbers as the hire lines of the goal line and the ride page.
		var b: UiButton = UiKit.button(NextStep.hire_button(park, kind), UiButton.Look.NORMAL, staff_icon(kind), 170.0, 64.0)
		b.stacked = true
		b.sub_label = NextStep.hire_then(park, kind)
		b.font_sp = 15.0
		if not problem.is_empty():
			b.disabled = true
			b.reason = UiText.problem(problem)
			b.badge = &"no"
		b.pressed.connect(func() -> void:
			var outcome: CommandResult = park.execute(StaffArea.staff_hire(kind))
			if not outcome.ok:
				guest_hint.emit(UiText.result(park, outcome))
			refresh(false))
		# Whether hiring is possible changes with cash: update the button in place.
		_updaters.append(func() -> void:
			var now_problem: String = park.staff.hire_problem(park, kind)
			b.disabled = not now_problem.is_empty()
			b.reason = UiText.problem(now_problem) if not now_problem.is_empty() else ""
			b.badge = &"no" if not now_problem.is_empty() else &"")
		row.add_child(b)
	hire.add_child(row)
	var list: VBoxContainer = _card()
	var staff_title: Label = UiKit.label("", 16.0, UiPal.INK, true)
	_bind("title", staff_title)
	list.add_child(staff_title)
	if park.staff.ids.is_empty():
		list.add_child(UiKit.label("No staff yet. Litter piles up and rides need care.", 13.0, UiPal.SOFT))
	else:
		list.add_child(_staff_counts())
		list.add_child(UiKit.label("Tap a name for duties, patrol zone and training.", 13.0, UiPal.SOFT))
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.member(id)
		var line: HBoxContainer = UiKit.hbox(6.0)
		var open: UiButton = UiKit.button("%s, %s" % [m.name, m.kind.capitalize()], UiButton.Look.NORMAL, staff_icon(m.kind), 160.0, 56.0)
		open.sub_label = _texts.get("s%d" % id, "")
		open.stacked = true
		open.font_sp = 15.0
		open.fit_text = false
		open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		open.custom_minimum_size.y = UiScale.dp(72.0)
		open.pressed.connect(func() -> void: staff_requested.emit(id))
		_updaters.append(func() -> void:
			open.sub_label = _texts.get("s%d" % id, "")
			open.icon = &"flask" if StaffStore.is_training(m) else staff_icon(m.kind))
		line.add_child(open)
		var fire: UiButton = UiKit.button("Fire", UiButton.Look.DANGER, &"", 72.0, 48.0)
		fire.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fire.pressed.connect(func() -> void:
			var card: UiConfirm = UiConfirm.new("Fire %s?" % m.name, "They leave the park. Firing costs nothing.", "Fire", "Cancel", true)
			card.accepted.connect(func() -> void:
				park.execute(StaffArea.staff_fire(id))
				refresh(false))
			add_child(card))
		line.add_child(fire)
		list.add_child(line)


## The first mechanic's id, or 0.
func first_mechanic() -> int:
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.member(id)
		if m != null and m.kind == "mechanic":
			return id
	return 0


## The line about mechanics that walk a long way, with a button that opens the
## patrol zone tool for the first mechanic.
func zone_tip_card() -> PanelContainer:
	var tip: PanelContainer = UiKit.card(UiPal.PAPER_DIM, 8.0, UiPal.EDGE, 18.0)
	tip.name = &"ZoneTip"
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: VBoxContainer = UiKit.vbox(6.0)
	tip.add_child(box)
	box.add_child(UiKit.label("Your mechanics walk a long way. Give each one an area near some rides.", 14.0, UiPal.INK))
	var go: UiButton = UiKit.button("Set an area", UiButton.Look.PRIMARY, &"locate", 160.0, 48.0)
	go.name = &"ZoneTipButton"
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.pressed.connect(func() -> void:
		var first: int = first_mechanic()
		if first > 0:
			zone_requested.emit(first))
	box.add_child(go)
	return tip


## A picture for each kind of worker: a bin for the handyman, a hammer for the
## mechanic, a smile for the entertainer.
static func staff_icon(kind: String) -> StringName:
	match kind:
		"handyman":
			return &"bin"
		"mechanic":
			return &"hammer"
		"entertainer":
			return &"smile"
		"security":
			return &"lock"
	return &"staff"


## The kinds the hire card offers. Guards only where the scenario has vandalism.
func hire_kinds() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for kind: String in StaffStore.KINDS:
		if kind == "security" and not park.staff.vandalism:
			continue
		out.append(kind)
	return out


func hire_blurb() -> String:
	var fee: int = NextStep.hire_fee(park, "handyman")
	var text: String = "Hiring costs %s. " % ToolText.money(fee) if fee > 0 else ""
	text += "Handymen sweep and empty bins. Mechanics inspect and repair rides."
	if park.staff.vandalism:
		text += " Guards put off vandals."
	text += " Entertainers cheer up guests nearby and make lines feel shorter."
	return text


# Rides and stalls -------------------------------------------------------------

## Last month's riders first, then this month "so far", so the first days of a
## month do not read as a fault. With no last month it says how many the ride
## has room for (capacity 0 means that is not known yet).
static func rider_words(this_month: int, last_month: int, capacity: int) -> String:
	if last_month > 0:
		return "%d riders last month. This month: %d so far." % [last_month, this_month]
	if capacity > 0:
		return "This month: %d so far. Room for %d riders." % [this_month, capacity]
	return "This month: %d so far." % this_month


## The number this month, with last month beside it once there was one, so the
## first days of a month do not read as a failure. noun: "riders" or "sold".
static func month_words(this_month: int, last_month: int, noun: String) -> String:
	if last_month <= 0:
		return "%d %s this month." % [this_month, noun]
	return "%d %s this month, %d last month." % [this_month, noun, last_month]


## How much a ride needs the player: 0 broken or crashed, 1 closed or not
## finished, 2 open and nobody comes, 3 fine.
static func ride_need(r: Ride) -> int:
	match r.state:
		Ride.State.BROKEN, Ride.State.CRASHED:
			return 0
		Ride.State.OPEN:
			if r.queue.is_empty() and r.riders_total == 0 and r.riders_this_month + r.riders_last_month == 0:
				return 2
			return 3
	return 1


## The ids of the rides in the order the sort chips ask for. The default puts
## the ones that need the player first, then the busiest.
func rides_order(sort: String = "") -> Array[int]:
	var key: String = sort if sort != "" else rides_sort
	var ids: Array[int] = []
	for id: int in park.rides.ids:
		ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var ra: Ride = park.rides.ride(a)
		var rb: Ride = park.rides.ride(b)
		match key:
			"name":
				var an: String = ra.name.to_lower()
				var bn: String = rb.name.to_lower()
				if an != bn:
					return an < bn
			"profit":
				var pa: int = ride_profit(ra)
				var pb: int = ride_profit(rb)
				if pa != pb:
					return pa > pb
			"excitement":
				# A ride that was never tested has no excitement and goes last.
				if ra.excitement != rb.excitement:
					return ra.excitement > rb.excitement
			"riders":
				var xa: int = ra.riders_this_month * 1000 + ra.riders_last_month
				var xb: int = rb.riders_this_month * 1000 + rb.riders_last_month
				if xa != xb:
					return xa > xb
			"age":
				var ga: int = ra.age_months(park.clock.tick)
				var gb: int = rb.age_months(park.clock.tick)
				if ga != gb:
					return ga > gb
			_:
				var na: int = ride_need(ra)
				var nb: int = ride_need(rb)
				if na != nb:
					return na < nb
				var ba: int = ra.riders_this_month + ra.riders_last_month
				var bb: int = rb.riders_this_month + rb.riders_last_month
				if ba != bb:
					return ba > bb
		return a < b)
	return ids


## What a ride made this month after its running cost, in cents.
func ride_profit(r: Ride) -> int:
	return int(park.rides.money_of(park, r)["profit_month"])


## What a stall or shop made this month after its costs, in cents.
func stall_profit(s: Stall) -> int:
	var income: int = 0
	for category: String in ["L12", "L13", "L14", "L15"]:
		income += park.finance.source_total(category, s.id, 0)
	return income + park.finance.source_total("L26", s.id, 0) + park.finance.source_total("L27", s.id, 0)


## The line under a ride's name: the queue, the riders against what it could
## carry (a dash while it has never passed a test), excitement and profit.
func ride_line(r: Ride) -> String:
	var line: String = "%d in line. " % r.queue.size()
	var capacity: int = park.rides.capacity_per_month(park, r) if r.excitement >= 0 else 0
	line += rider_words(r.riders_this_month, r.riders_last_month, capacity)
	if r.excitement >= 0:
		line += " Excitement %s." % UiKit.rating(r.excitement)
	return "%s Profit %s." % [line, UiKit.money_exact(ride_profit(r))]


## The ride most guests ride, or 0 when there is no clear one: it needs two
## rides and at least one rider.
func busiest_ride() -> int:
	if park.rides.ids.size() < 2:
		return 0
	var best: int = 0
	var best_riders: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		var riders: int = r.riders_this_month + r.riders_last_month
		if r.state == Ride.State.OPEN and riders > best_riders:
			best = id
			best_riders = riders
	return best


## True for a restroom, a first aid post, a cash machine or a photo booth.
static func is_facility(s: Stall) -> bool:
	return s.def != null and (s.def.service_kind() != "" or s.def.kind == "restroom")


## The ids of the stalls and shops, or of the facilities, in the order the sort
## chips ask for. The default puts closed ones first, then the best sellers.
func stalls_order(facilities: bool = false, sort: String = "") -> Array[int]:
	var key: String = sort if sort != "" else rides_sort
	var ids: Array[int] = []
	for id: int in park.stalls.ids:
		if is_facility(park.stalls.stall(id)) == facilities:
			ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var sa: Stall = park.stalls.stall(a)
		var sb: Stall = park.stalls.stall(b)
		match key:
			"name":
				var an: String = sa.name.to_lower()
				var bn: String = sb.name.to_lower()
				if an != bn:
					return an < bn
			"profit":
				var pa: int = stall_profit(sa)
				var pb: int = stall_profit(sb)
				if pa != pb:
					return pa > pb
			"riders":
				var xa: int = sa.sold_this_month * 1000 + sa.sold_last_month
				var xb: int = sb.sold_this_month * 1000 + sb.sold_last_month
				if xa != xb:
					return xa > xb
			_:
				if sa.open != sb.open:
					return not sa.open
				var ta: int = sa.sold_this_month + sa.sold_last_month
				var tb: int = sb.sold_this_month + sb.sold_last_month
				if ta != tb:
					return ta > tb
		return a < b)
	return ids


## The second pill of a ride card: why it stands out, if it does.
func _ride_tag(r: Ride, id: int) -> Array:
	if ride_need(r) == 2:
		return [&"flag", "Nobody has ridden yet"]
	if id == busiest_ride():
		return [&"star", "Busiest"]
	return [&"", ""]


func _show_rides() -> void:
	var top: VBoxContainer = _card()
	var views: HBoxContainer = UiKit.hbox(6.0)
	var facility_count: int = 0
	for id: int in park.stalls.ids:
		if is_facility(park.stalls.stall(id)):
			facility_count += 1
	var counts: Dictionary[String, int] = {
		"rides": park.rides.ids.size(), "stalls": park.stalls.ids.size() - facility_count, "facilities": facility_count,
	}
	for entry: Array in RIDE_VIEWS:
		var key: String = str(entry[0])
		var chip: UiButton = UiKit.button("%s (%d)" % [str(entry[1]), counts[key]], UiButton.Look.CHIP, &"", 80.0, 48.0)
		chip.inline = true
		chip.active = key == rides_view
		chip.pressed.connect(_pick_rides_view.bind(key))
		views.add_child(chip)
	var view_scroll: ScrollContainer = UiKit.scroll(true)
	view_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	view_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	view_scroll.add_child(views)
	top.add_child(view_scroll)
	var sorts: HBoxContainer = UiKit.hbox(6.0)
	var sort_label: Label = UiKit.label("Sort by", 13.0, UiPal.SOFT)
	sort_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sort_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	sorts.add_child(sort_label)
	for entry: Array in (RIDE_SORTS if rides_view == "rides" else STALL_SORTS):
		var chip2: UiButton = UiKit.button(str(entry[1]), UiButton.Look.CHIP, &"", 72.0, 48.0)
		chip2.inline = true
		chip2.active = str(entry[0]) == rides_sort
		chip2.pressed.connect(_pick_rides_sort.bind(str(entry[0])))
		sorts.add_child(chip2)
	var sort_scroll: ScrollContainer = UiKit.scroll(true)
	sort_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sort_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sort_scroll.add_child(sorts)
	top.add_child(sort_scroll)
	var box: VBoxContainer = _card()
	if rides_view == "rides":
		if park.rides.ids.is_empty():
			box.add_child(UiKit.label("No rides yet.", 13.0, UiPal.SOFT))
		elif rides_sort == "need":
			box.add_child(UiKit.label("The ones that need you come first.", 13.0, UiPal.SOFT))
		var rides_grid: GridContainer = _card_grid()
		box.add_child(rides_grid)
		for id: int in rides_order():
			var r: Ride = park.rides.ride(id)
			var card: UiRideCard = UiRideCard.new(UiCatalog.ride_entry(r.def), r.name)
			var show_it: Callable = func() -> void:
				var tag: Array = _ride_tag(r, id)
				card.show_state(UiText.state_icon(r.state), UiText.state_word(r.state), _texts.get("r%d" % id, ""), tag[0], str(tag[1]))
			show_it.call()
			_updaters.append(show_it)
			card.chosen.connect(func() -> void: ride_requested.emit(id))
			rides_grid.add_child(card)
		return
	var facilities: bool = rides_view == "facilities"
	var stall_ids: Array[int] = stalls_order(facilities)
	if stall_ids.is_empty():
		box.add_child(UiKit.label("No facilities yet." if facilities else "No stalls or shops yet.", 13.0, UiPal.SOFT))
	var stalls_grid: GridContainer = _card_grid()
	box.add_child(stalls_grid)
	for id: int in stall_ids:
		var s: Stall = park.stalls.stall(id)
		var card2: UiRideCard = UiRideCard.new(UiCatalog.stall_entry(s.def), s.name)
		card2.show_state(&"check" if s.open else &"no", "Open" if s.open else "Closed", _texts.get("s%d" % id, ""))
		_updaters.append(func() -> void: card2.show_state(&"check" if s.open else &"no", "Open" if s.open else "Closed", _texts.get("s%d" % id, "")))
		card2.chosen.connect(func() -> void: stall_requested.emit(id))
		stalls_grid.add_child(card2)


func _pick_rides_view(key: String) -> void:
	rides_view = key
	if not _sort_fits(rides_sort):
		rides_sort = "need"
	_sig = ""
	refresh(true)


func _pick_rides_sort(key: String) -> void:
	rides_sort = key
	_sig = ""
	refresh(true)


## Excitement and age only mean something for rides.
func _sort_fits(key: String) -> bool:
	return rides_view == "rides" or key in ["need", "name", "profit", "riders"]


## Two columns of cards, or one when the text is large.
func _card_grid() -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = 1 if UiScale.text_scale > 1.3 else 2
	grid.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	grid.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	return grid


# Goal -------------------------------------------------------------------------

func _show_goal() -> void:
	var o: Dictionary = park.scenario.objective(park)
	var box: VBoxContainer = _card()
	var top: HBoxContainer = UiKit.hbox(10.0)
	var flag: UiIconView = UiIconView.new(&"flag", 44.0)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(flag)
	var words: VBoxContainer = UiKit.vbox(2.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(UiKit.label("Goal", 13.0, UiPal.SOFT))
	words.add_child(UiKit.label(UiCampaignBook.goal_long(park.scenario.def), 15.0, UiPal.INK, true))
	top.add_child(words)
	var percent: Label = UiKit.label("", 28.0, UiPal.INK, true, false)
	percent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bind("pct", percent)
	top.add_child(percent)
	box.add_child(top)
	var bar: UiBar = UiBar.new(18.0)
	box.add_child(bar)
	var reached: HBoxContainer = UiKit.hbox(8.0)
	reached.visible = false
	reached.add_child(UiIconView.new(&"star", 28.0))
	var reached_text: Label = UiKit.label("Goal reached.", 16.0, UiPal.INK, true, false)
	reached_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reached.add_child(reached_text)
	var sparkle: UiSparkle = UiSparkle.new(140.0, 44.0)
	reached.add_child(sparkle)
	box.add_child(reached)
	_updaters.append(func() -> void:
		var now_o: Dictionary = park.scenario.objective(park)
		var done: bool = int(now_o.get("progress", 0)) >= 1000
		bar.value = clampf(float(int(now_o.get("progress", 0))) / 1000.0, 0.0, 1.0)
		bar.fill = UiPal.GREEN if done else UiTheme.TEAL
		reached.visible = done)
	var progress: Label = UiKit.label("", 13.0, UiPal.SOFT)
	_bind("now", progress)
	# A coaster goal alone has its own card below, with what counts.
	progress.visible = not UiText.coaster_goal_alone(park.scenario.def)
	box.add_child(progress)
	if str(o.get("deadline", "")) != "":
		box.add_child(UiKit.pair("Deadline", str(o["deadline"])))
		box.add_child(_pair("Months left", "months_left"))
	_add_coaster_rows()
	var ms: VBoxContainer = _card()
	ms.add_child(UiKit.label("Steps along the way", 16.0, UiPal.INK, true))
	var index: int = 0
	var step_bars: Array[UiBar] = []
	var goal_guests: int = _goal_guests(park.scenario.objective(park))
	for entry: Variant in park.scenario.milestones(park):
		var m: Dictionary = entry
		var done_step: bool = bool(m["done"])
		var row: HBoxContainer = UiKit.hbox(8.0)
		var mark: UiIconView = UiIconView.new(&"check" if done_step else &"flag", 28.0)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
		var middle: VBoxContainer = UiKit.vbox(2.0)
		middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		middle.add_child(UiKit.label(UiCampaignBook.stage_words(park.scenario.def, index, UiCampaignBook.milestone_words(park.scenario.def, index, str(m["text"])), goal_guests), 14.0, UiPal.INK, done_step))
		if int(m["target"]) > 1:
			var step_bar: UiBar = UiBar.new(8.0)
			step_bar.fill = UiPal.GREEN if done_step else UiTheme.TEAL
			step_bar.value = 1.0 if done_step else clampf(float(int(m.get("now", 0))) / float(int(m["target"])), 0.0, 1.0)
			step_bars.append(step_bar)
			middle.add_child(step_bar)
		else:
			step_bars.append(null)
		row.add_child(middle)
		if not done_step and int(m["target"]) > 1:
			var count: Label = UiKit.label("", 13.0, UiPal.SOFT, false, false)
			_bind("m%d" % index, count)
			row.add_child(count)
		ms.add_child(row)
		index += 1
	_updaters.append(func() -> void:
		var steps: Array = park.scenario.milestones(park)
		for i: int in mini(step_bars.size(), steps.size()):
			var sb: UiBar = step_bars[i]
			var st: Dictionary = steps[i]
			if sb != null and int(st["target"]) > 0:
				sb.value = 1.0 if bool(st["done"]) else clampf(float(int(st.get("now", 0))) / float(int(st["target"])), 0.0, 1.0))
