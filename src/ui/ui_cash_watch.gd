# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiCashWatch
extends RefCounted
## When cash runs low and the bank would still lend, the player hears about it
## once. Below zero, a warning stays with up to three ways out. These are pure
## reads of the park: the park screen decides when to ask and what to show.

## The ledger lines that are running costs (Finance.CATEGORIES): ride and stall
## running costs, stock, wages, interest and repairs.
const RUNNING: PackedStringArray = ["L25", "L26", "L27", "L28", "L32", "L33"]


## What the bank would still lend, in cents, in whole steps. 0 when this park has
## no loans, money is off, or the limit is reached.
static func borrowable(park: Park) -> int:
	if park == null:
		return 0
	var f: Finance = park.finance
	if not f.enabled or f.max_loan <= 0:
		return 0
	var room: int = f.max_loan - f.loan
	return maxi(0, room / Finance.LOAN_STEP * Finance.LOAN_STEP)


## About two weeks of running costs, in cents (half a month). It uses the larger
## of last month and this month so far.
static func safe_line(park: Park) -> int:
	var f: Finance = park.finance
	var month: int = maxi(_running(f.month_totals(1)), _running(f.month_totals(0)))
	return month / 2


static func _running(totals: Dictionary) -> int:
	var sum: int = 0
	for id: String in RUNNING:
		sum += -mini(0, int(totals.get(id, 0)))
	return sum


## True when the bank would lend and cash is under the safe line or below zero.
static func is_low(park: Park) -> bool:
	if park == null or borrowable(park) <= 0:
		return false
	return park.finance.cash < maxi(0, safe_line(park)) or park.finance.cash < 0


## True when cash is above zero but under the safe line and the loan is at
## its limit: the bank lends no more.
static func is_low_at_limit(park: Park) -> bool:
	if park == null or not park.finance.enabled or park.finance.max_loan <= 0 or borrowable(park) > 0:
		return false
	return park.finance.cash >= 0 and park.finance.cash < safe_line(park)


## The line to say, or "" when there is nothing to say. Below zero the cash
## chip and its card say it, so this stays quiet.
static func words(park: Park) -> String:
	if park == null or park.finance.cash < 0:
		return ""
	if is_low_at_limit(park):
		return "Cash is low and the bank lends no more. See where the money goes."
	if not is_low(park):
		return ""
	return "Cash is low. You can borrow up to %s." % UiKit.money_whole(borrowable(park))


# Below zero ------------------------------------------------------------------
# Cash below zero at ScenarioState.BANKRUPT_MONTHS month ends in a row loses a
# scenario (DESIGN 13.6, 20.5). While cash is below zero, or a month end below
# zero still counts, a warning stays on screen with the way out.

## The sales lines a stall's price is paid into.
const SALES: PackedStringArray = ["L12", "L13", "L14", "L15"]
## At most this many steps on the card.
const MOST_STEPS: int = 3


## True while the lasting warning shows: money is on and cash is below zero,
## or a month end below zero still counts. Pure.
static func warning_on(park: Park) -> bool:
	if park == null or not park.finance.enabled:
		return false
	return park.finance.negative_month_ends > 0 or park.finance.cash < 0


## Month ends below zero in a row that would still lose the park, the coming
## one counted, 1 to BANKRUPT_MONTHS. -1 where the park cannot be lost
## (a sandbox, a park that cannot be lost). Pure.
static func month_ends_left(park: Park) -> int:
	if park == null or not park.scenario.cash_rule_applies():
		return -1
	return clampi(ScenarioState.BANKRUPT_MONTHS - park.finance.negative_month_ends, 1, ScenarioState.BANKRUPT_MONTHS)


## The month that has to end above zero, by name ("September").
static func this_month(park: Park) -> String:
	return UiKit.MONTHS_LONG[park.clock.month()]


## The warning in one or two short sentences, or "" when there is none. Pure.
static func warning_line(park: Park) -> String:
	if not warning_on(park):
		return ""
	var left: int = month_ends_left(park)
	if park.finance.cash >= 0:
		if left < 0:
			return "Cash is above zero again."
		return "Cash is above zero again. Keep it there at the end of %s." % this_month(park)
	if left < 0:
		return "Cash below zero. Building and hiring wait until it is above zero."
	if left == 1:
		return "Last month: get above zero by the end of %s or the park closes." % this_month(park)
	if park.finance.negative_month_ends == 0:
		return "Cash below zero. %d month ends like this in a row and the park closes." % left
	return "Cash below zero. %d more month ends like this and the park closes." % left


## The few words on the chip that stays on screen. Pure.
static func chip_words(park: Park) -> String:
	if park.finance.cash >= 0:
		return "Cash is back"
	if month_ends_left(park) == 1:
		return "Last month"
	return "Below zero"


## The totals of the last whole month, or of this month so far in the first.
static func _recent(park: Park) -> Dictionary:
	var f: Finance = park.finance
	return f.month_totals(1) if f.current_month > 0 else f.month_totals(0)


static func _months_ago(park: Park) -> int:
	return 1 if park.finance.current_month > 0 else 0


static func _sum_kind(totals: Dictionary, kind: String) -> int:
	var sum: int = 0
	for i: int in Finance.CATEGORIES.size():
		if Finance.KINDS[i] == kind:
			sum += int(totals.get(Finance.CATEGORIES[i], 0))
	return sum


## Up to three ways out, from the park's own numbers, biggest first. Each is
## {"text", "open": "finance", "staff", "ride" or "stall", "id", "size"
## (cents a month at stake)}. Pure.
static func steps(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if park == null or not park.finance.enabled:
		return out
	var f: Finance = park.finance
	var ago: int = _months_ago(park)
	var totals: Dictionary = _recent(park)
	var income: int = _sum_kind(totals, "income")
	# Running costs only: building is paid once, wages every month.
	var costs: int = _running(totals)
	var lend: int = borrowable(park)
	if lend > 0:
		out.append({"text": "Borrow up to %s." % UiKit.money_whole(lend), "open": "finance", "id": 0, "size": lend})
	var wages: int = -int(totals.get("L28", 0))
	if wages > 0 and wages * 2 > income:
		out.append({"text": "Wages are %s of %s costs. See your staff." % [UiKit.money_whole(wages), UiKit.money_whole(costs)],
			"open": "staff", "id": 0, "size": wages - income / 2})
	# The ride that lost the most.
	var worst_id: int = 0
	var worst: int = 0
	for id: int in park.rides.ids:
		var profit: int = f.source_total("L11", id, ago) + f.source_total("L25", id, ago)
		if profit < worst:
			worst = profit
			worst_id = id
	if worst_id != 0:
		out.append({"text": "%s cost %s more than it earned." % [park.rides.ride(worst_id).name, UiKit.money_whole(-worst)],
			"open": "ride", "id": worst_id, "size": -worst})
	# The price furthest below what guests would pay, by what it lost.
	var price_step: Dictionary = {}
	var best: int = 0
	if park.finance.admission != "entrance":
		for id: int in park.rides.ids:
			var r: Ride = park.rides.ride(id)
			var fair: int = park.rides.suggested_price(park, r)
			var lost: int = (fair - r.price) * f.source_count("L11", id, ago)
			if r.price < fair and lost > best:
				best = lost
				price_step = {"text": "%s: guests would pay %s, the price is %s." % [r.name, UiKit.money(fair), UiKit.money(r.price)],
					"open": "ride", "id": id, "size": lost}
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		if s.def == null or s.def.kind == "restroom":
			continue
		var want: int = park.stalls.suggested_price(park, s)
		var sold: int = 0
		for category: String in SALES:
			sold += f.source_count(category, id, ago)
		var lost2: int = (want - s.price) * sold
		if s.price < want and lost2 > best:
			best = lost2
			price_step = {"text": "%s: guests would pay %s, the price is %s." % [s.name, UiKit.money(want), UiKit.money(s.price)],
				"open": "stall", "id": id, "size": lost2}
	if not price_step.is_empty():
		out.append(price_step)
	# Biggest first; a tie keeps the order above.
	var sorted: Array[Dictionary] = []
	for step: Dictionary in out:
		var at: int = sorted.size()
		for i: int in sorted.size():
			if int(step["size"]) > int(sorted[i]["size"]):
				at = i
				break
		sorted.insert(at, step)
	if sorted.size() > MOST_STEPS:
		sorted.resize(MOST_STEPS)
	return sorted


## A calm line at a month end that lost money when cash covers less than two
## more months like it, or "". Not while cash is below zero: the warning says
## more then. Pure.
static func early_hint(park: Park) -> String:
	if park == null or not park.finance.enabled or park.finance.cash < 0 or park.finance.current_month == 0:
		return ""
	var lost: int = -_sum_profit(park.finance.month_totals(1))
	if lost <= 0 or park.finance.cash >= 2 * lost:
		return ""
	if park.finance.cash < lost:
		return "Last month lost %s. Cash would not cover another month like it." % UiKit.money_whole(lost)
	return "Last month lost %s. Cash covers about one more month like it." % UiKit.money_whole(lost)


## Income less costs, loans and repayments left out.
static func _sum_profit(totals: Dictionary) -> int:
	return _sum_kind(totals, "income") + _sum_kind(totals, "expense")


## Wages as a share of income, one line for the finance page, or "". Pure.
static func wages_line(park: Park) -> String:
	if park == null or not park.finance.enabled:
		return ""
	var totals: Dictionary = _recent(park)
	var wages: int = -int(totals.get("L28", 0))
	if wages <= 0:
		return ""
	var when: String = "last month" if _months_ago(park) == 1 else "so far this month"
	var income: int = _sum_kind(totals, "income")
	if income <= 0:
		return "Wages were %s %s, with no income." % [UiKit.money_whole(wages), when]
	return "Wages were %d%% of income %s (%s of %s)." % [wages * 100 / income, when, UiKit.money_whole(wages), UiKit.money_whole(income)]
