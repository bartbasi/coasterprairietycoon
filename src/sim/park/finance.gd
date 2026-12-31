# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Finance
extends RefCounted
## Cash and the ledger (DESIGN 13). Cash only ever changes through add().
##
## The ledger keeps, for every month of the park's life, the sum and the count
## of entries per category and source (DESIGN 13.2). Single entries are kept
## only as a short recent list for the finance screen. The sum of every monthly
## total always equals cash, because the opening cash is entry L01.

@warning_ignore_start("integer_division")

## Ledger categories in display order: id, name, kind.
const CATEGORIES: PackedStringArray = [
	"L01", "L02", "L03", "L10", "L11", "L12", "L13", "L14", "L15", "L16",
	"L20", "L21", "L22", "L23", "L24", "L25", "L26", "L27", "L28", "L29",
	"L30", "L31", "L32", "L33", "L34",
]
const NAMES: PackedStringArray = [
	"Opening cash", "Loan drawn", "Loan repaid", "Park entrance", "Ride tickets",
	"Food sales", "Drink sales", "Shop sales", "Facility fees", "Demolition refunds",
	"Ride construction", "Stall and facility construction", "Paths and scenery",
	"Landscaping", "Land purchase", "Ride running costs", "Stall and facility running costs",
	"Stock", "Staff wages", "Staff hiring and training", "Marketing", "Research",
	"Loan interest", "Repairs", "Fireworks",
]
## "financing", "income" or "expense", per category.
const KINDS: PackedStringArray = [
	"financing", "financing", "financing", "income", "income",
	"income", "income", "income", "income", "income",
	"expense", "expense", "expense",
	"expense", "expense", "expense", "expense",
	"expense", "expense", "expense", "expense", "expense",
	"expense", "expense", "expense",
]
## Single entries kept for the recent transactions list.
const RECENT_KEPT: int = 200
## Far ceiling on the months a save may hold (over 800 game years).
const MAX_MONTHS: int = 10000

## Cents.
var cash: int = 0
## False in a sandbox with money off: nothing costs, nothing pays.
var enabled: bool = true
## "rides", "entrance" or "both" (DESIGN 13.1).
var admission: String = "rides"
var entrance_fee: int = 0
## The scenario's starting cash, also booked as L01.
var opening_cash: int = 0
## Loan balance in cents (DESIGN 13.5).
var loan: int = 0
## The most the park may owe, in cents. 0 means this park has no loans.
var max_loan: int = 0
## Annual interest rate in basis points (600 is 6%).
var loan_rate: int = 0
## Month index (months since the park began) of the running month.
var current_month: int = 0
## Month ends in a row with cash below zero (DESIGN 13.6).
var negative_month_ends: int = 0
## False after a month end found cash and the ledger apart. A bug if ever seen.
var ledger_ok: bool = true

## One record per month since the park began:
## {"cat": {category: cents}, "src": {"L11:5": cents}, "cnt": {"L11:5": count}}
var _months: Array[Dictionary] = []
## Cash at each closed month end, by month index.
var _month_end_cash: Array[int] = []
## Newest last: {"tick", "cat", "amount", "source"}.
var _recent: Array[Dictionary] = []
## The sum of the months before _sum_upto: add() books only into the running
## month, so those no longer change. Filled only by the month end (a tick
## step); ledger_sum() uses it when it is there and adds up every month when
## not. Not saved: a load starts it again.
var _sum_upto: int = 0
var _sum_before: int = 0


## True when the park can pay cents now. Money coming back (cents below
## zero) is always fine. Below zero cash even a free build is refused
## (DESIGN 13: no building while cash is below zero); an undo is not a build
## and checks its charge only when it has one (WorldArea, ToolHost.undo).
func can_pay(cents: int) -> bool:
	return not enabled or cents < 0 or cents <= cash


## The only way cash moves. amount is positive for income and negative for
## cost. category is a ledger id, "L01" to "L34" (DESIGN 13.2). source is the
## ride, stall or staff id it belongs to, 0 for none. An unknown category is
## refused, so cash never moves without an entry.
func add(park: Park, category: String, amount: int, source: int = 0) -> void:
	if not enabled:
		return
	if CATEGORIES.find(category) < 0:
		return
	var month: int = park.clock.month_count() if park != null else current_month
	current_month = maxi(current_month, month)
	if month < _sum_upto:
		_sum_upto = 0
		_sum_before = 0
	var record: Dictionary = _month(month)
	var cat: Dictionary = record["cat"]
	var src: Dictionary = record["src"]
	var cnt: Dictionary = record["cnt"]
	var key: String = "%s:%d" % [category, source]
	cat[category] = int(cat.get(category, 0)) + amount
	src[key] = int(src.get(key, 0)) + amount
	cnt[key] = int(cnt.get(key, 0)) + 1
	cash += amount
	_recent.append({"tick": park.clock.tick if park != null else 0, "cat": category, "amount": amount, "source": source})
	if _recent.size() > RECENT_KEPT:
		_recent.remove_at(0)


## Borrow and repay in steps of $1,000 (DESIGN 13.5).
const LOAN_STEP: int = 100000
## Far ceiling on the rate: 50% a year.
const MAX_RATE: int = 5000


## Interest for one month on the balance, in cents (DESIGN 13.5).
static func monthly_interest(balance: int, rate_bp: int) -> int:
	if balance <= 0 or rate_bp <= 0:
		return 0
	return (balance * rate_bp + 60000) / 120000


## Pure. Would borrowing this much work: "" or an error code.
func loan_problem(amount: int) -> String:
	if not enabled:
		return "money_off"
	if max_loan <= 0:
		return "no_loans"
	if amount <= 0 or amount % LOAN_STEP != 0:
		return "bad_value"
	if loan + amount > max_loan:
		return "loan_limit"
	return ""


## Pure. Would repaying this much work: "" or an error code.
func repay_problem(amount: int) -> String:
	if not enabled:
		return "money_off"
	if amount <= 0 or (amount % LOAN_STEP != 0 and amount != loan):
		return "bad_value"
	if amount > loan:
		return "over_loan"
	if amount > cash:
		return "no_cash"
	return ""


func borrow(park: Park, amount: int) -> void:
	loan += amount
	add(park, "L02", amount)
	park.events.push("park.loan_taken", {"amount": amount, "loan": loan})


func repay(park: Park, amount: int) -> void:
	loan -= amount
	add(park, "L03", -amount)
	park.events.push("park.loan_repaid", {"amount": amount, "loan": loan})


## Month end, first step (DESIGN 6.4): interest on the balance, ledger L32.
func charge_interest(park: Park) -> void:
	var interest: int = monthly_interest(loan, loan_rate)
	if interest > 0:
		add(park, "L32", -interest)


## Daily charges are booked by their own stores: rides (L25), stalls (L26) and
## staff wages (L28, the staff store's end_day), each through add().
func end_day(_park: Park) -> void:
	pass


## Closes the month: cash sample, the ledger check, the cash streak, a notice.
func end_month(park: Park) -> void:
	var month: int = park.clock.month_count()
	_month(month)
	while _month_end_cash.size() <= month:
		_month_end_cash.append(cash)
	_month_end_cash[month] = cash
	_fill_closed_sum()
	var total: int = ledger_sum()
	if total != cash:
		ledger_ok = false
		park.events.push("finance.ledger_mismatch", {"cash": cash, "ledger": total})
	if enabled and cash < 0:
		negative_month_ends += 1
		# Said at every negative month end (DESIGN 13.6), with how many more
		# would lose the park: "left" is -1 where the rule does not apply
		# (sandbox, no loss) and 0 at the month end that loses it.
		var left: int = -1
		if park.scenario.cash_rule_applies():
			left = maxi(0, ScenarioState.BANKRUPT_MONTHS - negative_month_ends)
		park.events.push("finance.cash_negative", {"cash": cash, "count": negative_month_ends, "left": left})
	else:
		negative_month_ends = 0
	park.events.push("finance.month_closed", {"month": park.clock.month(), "year": park.clock.year(), "profit": profit_of(month)})
	current_month = month + 1


## The share of a monthly amount charged on one day: floor(monthly / 8) on days
## 1 to 7 and the rest on day 8 (DESIGN 13.3).
static func daily_part(monthly: int, day: int) -> int:
	var part: int = monthly / SimClock.DAYS_PER_MONTH
	if day >= SimClock.DAYS_PER_MONTH:
		return monthly - part * (SimClock.DAYS_PER_MONTH - 1)
	return part


## Totals by category for a month. months_ago 0 is the running month.
## {"L01": cents, ...}, only categories that have entries.
func month_totals(months_ago: int) -> Dictionary:
	var out: Dictionary = {}
	var month: int = current_month - months_ago
	if month < 0 or month >= _months.size():
		return out
	var cat: Dictionary = _months[month]["cat"]
	for category: String in CATEGORIES:
		if cat.has(category):
			out[category] = cat[category]
	return out


## Totals for a month by its index since the park began.
func totals_of(month: int) -> Dictionary:
	return month_totals(current_month - month)


## Total for one category and source in a month.
func source_total(category: String, source: int, months_ago: int) -> int:
	var month: int = current_month - months_ago
	if month < 0 or month >= _months.size():
		return 0
	return int((_months[month]["src"] as Dictionary).get("%s:%d" % [category, source], 0))


## Number of entries for one category and source in a month.
func source_count(category: String, source: int, months_ago: int) -> int:
	var month: int = current_month - months_ago
	if month < 0 or month >= _months.size():
		return 0
	return int((_months[month]["cnt"] as Dictionary).get("%s:%d" % [category, source], 0))


## Sum of a category and source over the months of the running calendar year.
func source_this_year(park: Park, category: String, source: int) -> int:
	var total: int = 0
	var first: int = current_month - park.clock.month()
	for month: int in range(maxi(0, first), current_month + 1):
		total += source_total(category, source, current_month - month)
	return total


func category_name(category: String) -> String:
	var index: int = CATEGORIES.find(category)
	return NAMES[index] if index >= 0 else ""


func category_kind(category: String) -> String:
	var index: int = CATEGORIES.find(category)
	return KINDS[index] if index >= 0 else ""


## Income plus expenses for a month index. Financing does not count.
func profit_of(month: int) -> int:
	var totals: Dictionary = totals_of(month)
	var profit: int = 0
	for i: int in CATEGORIES.size():
		if KINDS[i] != "financing":
			profit += int(totals.get(CATEGORIES[i], 0))
	return profit


## The sum of every monthly total in every category. Equals cash.
func ledger_sum() -> int:
	var from: int = 0
	var total: int = 0
	if _sum_upto <= _months.size():
		from = _sum_upto
		total = _sum_before
	for month: int in range(from, _months.size()):
		total += _month_sum(month)
	return total


## Month end only: adds the closed months (all but the newest) to the kept
## sum, starting again if it no longer fits the months there are.
func _fill_closed_sum() -> void:
	var last: int = _months.size() - 1
	if _sum_upto > last:
		_sum_upto = 0
		_sum_before = 0
	while _sum_upto < last:
		_sum_before += _month_sum(_sum_upto)
		_sum_upto += 1


func _month_sum(month: int) -> int:
	var total: int = 0
	var cat: Dictionary = _months[month]["cat"]
	for category: String in CATEGORIES:
		total += int(cat.get(category, 0))
	return total


## The sum of one category over the whole life of the park. Pure.
func life_total(category: String) -> int:
	var total: int = 0
	for record: Dictionary in _months:
		total += int((record["cat"] as Dictionary).get(category, 0))
	return total


## Closed month ends in a row, the last one included, with cash at or over 0.
## Pure.
func nonnegative_month_ends() -> int:
	var count: int = 0
	var month: int = _month_end_cash.size() - 1
	while month >= 0 and _month_end_cash[month] >= 0:
		count += 1
		month -= 1
	return count


## True while cash equals the ledger. The soak test calls it every day.
func ledger_matches() -> bool:
	return ledger_sum() == cash


## The statement for a calendar year (DESIGN 13.4). years_ago 0 is this year.
## {"year": int, "months": [{"month": 0 to 11, "index": int, "totals": {...},
## "income": int, "expense": int, "profit": int, "cash": int or -1 while open}],
## "totals": {...}, "income": int, "expense": int, "profit": int}
func statement(park: Park, years_ago: int) -> Dictionary:
	var year: int = park.clock.year() - years_ago
	var start: int = park.clock.start_month
	var months: Array[Dictionary] = []
	var year_totals: Dictionary = {}
	var income: int = 0
	var expense: int = 0
	for index: int in range(0, current_month + 1):
		if (start + index) / SimClock.MONTHS_PER_YEAR + 1 != year:
			continue
		var totals: Dictionary = totals_of(index)
		var month_income: int = 0
		var month_expense: int = 0
		for i: int in CATEGORIES.size():
			var value: int = int(totals.get(CATEGORIES[i], 0))
			if value != 0:
				year_totals[CATEGORIES[i]] = int(year_totals.get(CATEGORIES[i], 0)) + value
			if KINDS[i] == "income":
				month_income += value
			elif KINDS[i] == "expense":
				month_expense += value
		income += month_income
		expense += month_expense
		var end_cash: int = _month_end_cash[index] if index < _month_end_cash.size() else -1
		months.append({"month": (start + index) % SimClock.MONTHS_PER_YEAR, "index": index, "totals": totals,
			"income": month_income, "expense": month_expense, "profit": month_income + month_expense, "cash": end_cash})
	return {"year": year, "months": months, "totals": year_totals, "income": income, "expense": expense, "profit": income + expense}


## Newest first, at most count.
func recent(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var i: int = _recent.size() - 1
	while i >= 0 and out.size() < count:
		out.append(_recent[i].duplicate())
		i -= 1
	return out


func _month(month: int) -> Dictionary:
	while _months.size() <= month:
		_months.append({"cat": {}, "src": {}, "cnt": {}})
	return _months[month]


func to_dict() -> Dictionary:
	var months: Array = []
	for record: Dictionary in _months:
		months.append({"cat": _sorted_copy(record["cat"]), "src": _sorted_copy(record["src"]), "cnt": _sorted_copy(record["cnt"])})
	var recent_list: Array = []
	for entry: Dictionary in _recent:
		recent_list.append(entry.duplicate())
	return {
		"cash": cash, "enabled": enabled, "admission": admission, "entrance_fee": entrance_fee,
		"opening_cash": opening_cash, "loan": loan, "max_loan": max_loan, "loan_rate": loan_rate,
		"current_month": current_month,
		"negative_month_ends": negative_month_ends, "ledger_ok": ledger_ok,
		"months": months, "month_end_cash": _month_end_cash.duplicate(), "recent": recent_list,
	}


func from_dict(_park: Park, data: Dictionary) -> bool:
	var months_data: Array = SimRead.array_at(data, "months", MAX_MONTHS)
	var months: Array[Dictionary] = []
	# The same source keys come back month after month: each is checked once.
	var good_keys: Dictionary = {}
	for item: Variant in months_data:
		if not (item is Dictionary):
			return false
		var record: Dictionary = {"cat": {}, "src": {}, "cnt": {}}
		for part: String in ["cat", "src", "cnt"]:
			var source: Dictionary = SimRead.dict_at(item, part)
			var keys: Array = source.keys()
			if keys.size() > 100000:
				return false
			keys.sort()
			var category_only: bool = part == "cat"
			var lo: int = 0 if part == "cnt" else -SimRead.MAX_CENTS
			var out: Dictionary = record[part]
			for key: Variant in keys:
				if not (key is String):
					return false
				if category_only:
					if not CATEGORIES.has(key):
						return false
				elif not good_keys.has(key):
					if not _valid_key(key, false):
						return false
					good_keys[key] = true
				var value: Variant = source[key]
				if not SimRead.is_int_in(value, lo, SimRead.MAX_CENTS):
					return false
				out[key] = int(value)
		months.append(record)
	var end_cash: Variant = data.get("month_end_cash")
	var end_list: Array[int] = []
	if end_cash is Array and (end_cash as Array).size() <= MAX_MONTHS:
		for value: Variant in end_cash:
			if not SimRead.is_int_in(value, -SimRead.MAX_CENTS, SimRead.MAX_CENTS):
				return false
			end_list.append(int(value))
	var recent_list: Array[Dictionary] = []
	for item: Variant in SimRead.array_at(data, "recent", RECENT_KEPT):
		if item is Dictionary and CATEGORIES.has(SimRead.text_at(item, "cat", "")):
			recent_list.append({"tick": SimRead.int_at(item, "tick", 0, 2147483647, 0), "cat": item["cat"],
				"amount": SimRead.int_at(item, "amount", -SimRead.MAX_CENTS, SimRead.MAX_CENTS, 0),
				"source": SimRead.int_at(item, "source", 0, 2147483647, 0)})
	var mode: String = SimRead.text_at(data, "admission", "rides")
	if not ["rides", "entrance", "both"].has(mode):
		return false
	cash = SimRead.int_at(data, "cash", -SimRead.MAX_CENTS, SimRead.MAX_CENTS, 0)
	enabled = SimRead.bool_at(data, "enabled", true)
	admission = mode
	entrance_fee = SimRead.int_at(data, "entrance_fee", 0, 10000, 0)
	opening_cash = SimRead.int_at(data, "opening_cash", -SimRead.MAX_CENTS, SimRead.MAX_CENTS, 0)
	loan = SimRead.int_at(data, "loan", 0, SimRead.MAX_CENTS, 0)
	max_loan = SimRead.int_at(data, "max_loan", 0, SimRead.MAX_CENTS, 0)
	loan_rate = SimRead.int_at(data, "loan_rate", 0, MAX_RATE, 0)
	current_month = SimRead.int_at(data, "current_month", 0, MAX_MONTHS, 0)
	negative_month_ends = SimRead.int_at(data, "negative_month_ends", 0, MAX_MONTHS, 0)
	ledger_ok = SimRead.bool_at(data, "ledger_ok", true)
	_months = months
	_sum_upto = 0
	_sum_before = 0
	_month_end_cash = end_list
	_recent = recent_list
	return true


static func _valid_key(key: String, category_only: bool) -> bool:
	if category_only:
		return CATEGORIES.has(key)
	var parts: PackedStringArray = key.split(":")
	return parts.size() == 2 and CATEGORIES.has(parts[0]) and parts[1].is_valid_int() and parts[1].to_int() >= 0


static func _sorted_copy(source: Dictionary) -> Dictionary:
	var keys: Array = source.keys()
	keys.sort()
	var out: Dictionary = {}
	for key: Variant in keys:
		out[key] = source[key]
	return out
