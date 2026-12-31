# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiLoanCard
extends UiLiveBox
## The loan card on the Finance page: what you owe, the limit, the interest,
## and borrow and repay in steps of $1,000, with a bigger borrow step beside it.
## Shown only when the park has loans. When cash is short it has an orange edge
## and a line that says so, and the Finance page scrolls to it.

## The bigger borrow step, in steps of the loan unit.
const BIG_STEPS: int = 10


func signature() -> String:
	var f: Finance = park.finance
	return "%d|%d|%d|%s|%s|%s|%s|%d" % [f.loan, f.max_loan, f.loan_rate, f.loan_problem(Finance.LOAN_STEP),
		f.repay_problem(Finance.LOAN_STEP), f.repay_problem(f.loan) if f.loan > 0 else "none", short(), big_amount()]


## True when cash is short and the bank would still lend (the cash card's own test).
func short() -> bool:
	return UiCashWatch.is_low(park)


## The bigger borrow: ten steps, or what the limit leaves when that is less.
## 0 when it would be no bigger than one step.
func big_amount() -> int:
	var room: int = UiCashWatch.borrowable(park)
	var amount: int = mini(Finance.LOAN_STEP * BIG_STEPS, room)
	return amount if amount > Finance.LOAN_STEP else 0


func build() -> void:
	var f: Finance = park.finance
	var is_short: bool = short()
	var box: VBoxContainer = card_box(10.0, UiPal.ORANGE if is_short else Color(0, 0, 0, 0))
	box.add_child(UiKit.label("Loan", 16.0, UiPal.INK, true))
	if is_short:
		var alert: HBoxContainer = UiKit.hbox(8.0)
		var mark: UiIconView = UiIconView.new(&"warn", 24.0, UiPal.RED)
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		alert.add_child(mark)
		var said_words: Label = UiKit.label("Cash is short. The bank will lend up to %s." % UiKit.money_whole(UiCashWatch.borrowable(park)), 14.0, UiPal.INK, true)
		said_words.name = &"ShortWords"
		said_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		alert.add_child(said_words)
		box.add_child(alert)
	box.add_child(UiKit.pair("You owe", UiKit.money_whole(f.loan)))
	box.add_child(UiKit.pair("You may owe up to", UiKit.money_whole(f.max_loan)))
	box.add_child(UiKit.pair("Interest", "%s a year, %s a month" % [_percent(f.loan_rate), UiKit.money(Finance.monthly_interest(f.loan, f.loan_rate))]))
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	row.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var borrow: UiButton = UiKit.button("Borrow %s" % UiKit.money_whole(Finance.LOAN_STEP), UiButton.Look.PRIMARY, &"plus", 150.0, 48.0)
	borrow.inline = true
	var borrow_problem: String = f.loan_problem(Finance.LOAN_STEP)
	if not borrow_problem.is_empty():
		borrow.disabled = true
		borrow.reason = words(borrow_problem)
	borrow.pressed.connect(_take.bind(Finance.LOAN_STEP))
	borrow.name = &"Borrow"
	row.add_child(borrow)
	var big: int = big_amount()
	if big > 0:
		var more: UiButton = UiKit.button("Borrow %s" % UiKit.money_whole(big), UiButton.Look.PRIMARY, &"plus", 150.0, 48.0)
		more.inline = true
		more.name = &"BorrowMore"
		more.pressed.connect(_take.bind(big))
		row.add_child(more)
	var repay: UiButton = UiKit.button("Repay %s" % UiKit.money_whole(Finance.LOAN_STEP), UiButton.Look.NORMAL, &"minus", 150.0, 48.0)
	repay.inline = true
	var repay_problem: String = f.repay_problem(Finance.LOAN_STEP)
	if f.loan <= 0:
		repay_problem = "over_loan"
	if not repay_problem.is_empty():
		repay.disabled = true
		repay.reason = "You owe nothing." if f.loan <= 0 else words(repay_problem)
	repay.pressed.connect(_pay.bind(Finance.LOAN_STEP))
	row.add_child(repay)
	if f.loan > Finance.LOAN_STEP or (f.loan > 0 and f.loan % Finance.LOAN_STEP != 0):
		var all: UiButton = UiKit.button("Repay all", UiButton.Look.NORMAL, &"check", 130.0, 48.0)
		all.inline = true
		var all_problem: String = f.repay_problem(f.loan)
		if not all_problem.is_empty():
			all.disabled = true
			all.reason = words(all_problem)
		all.pressed.connect(_pay.bind(f.loan))
		row.add_child(all)


func _take(cents: int) -> void:
	var outcome: CommandResult = park.execute(ParkArea.take_loan(cents))
	said.emit("You borrowed %s." % UiKit.money_whole(cents) if outcome.ok else words(outcome.error))
	refresh(true)


func _pay(cents: int) -> void:
	var outcome: CommandResult = park.execute(ParkArea.repay_loan(cents))
	said.emit("You repaid %s." % UiKit.money_whole(cents) if outcome.ok else words(outcome.error))
	refresh(true)


## Basis points as a percent: 600 is "6%", 550 is "5.5%".
static func _percent(basis_points: int) -> String:
	if basis_points % 100 == 0:
		return "%d%%" % (basis_points / 100)
	return "%.1f%%" % (float(basis_points) / 100.0)
