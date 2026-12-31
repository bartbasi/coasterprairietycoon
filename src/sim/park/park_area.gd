# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ParkArea
extends CommandArea
## Park wide commands: open or close the gate, rename, the entrance fee
## (DESIGN 5.6, 13.1), loans (13.5), research (15), marketing (14). None of
## them is undoable (DESIGN 21.2).

const NAME_MAX: int = 40
## Entrance fee range and step in cents (ECONOMY 4.1).
const FEE_MAX: int = 10000
const FEE_STEP: int = 50


static func park_open(open: bool) -> Dictionary:
	return {"type": "park_open", "open": open}


static func park_rename(new_name: String) -> Dictionary:
	return {"type": "park_rename", "name": new_name}


static func entrance_fee(cents: int) -> Dictionary:
	return {"type": "entrance_fee", "price": cents}


## Borrow cents, a multiple of $1,000 (Finance.LOAN_STEP).
static func take_loan(cents: int) -> Dictionary:
	return {"type": "take_loan", "amount": cents}


## Repay cents: a multiple of $1,000, or the whole balance.
static func repay_loan(cents: int) -> Dictionary:
	return {"type": "repay_loan", "amount": cents}


## Research funding, Research.Funding: 0 None, 1 Low, 2 Normal, 3 High.
static func set_research(level: int) -> Dictionary:
	return {"type": "set_research", "level": level}


## One category's priority switch, category from Research.CATEGORIES.
static func set_research_priority(category: String, on: bool) -> Dictionary:
	return {"type": "set_research_priority", "category": category, "on": on}


## A campaign: type from Marketing.TYPES, length in months, the ride id for
## "ride_ads" and "free_ride" (else 0), the stall def id for
## "food_vouchers" (else "").
static func start_campaign(type: String, months: int, ride_id: int = 0, item: String = "") -> Dictionary:
	return {"type": "start_campaign", "campaign": type, "months": months, "ride": ride_id, "item": item}


## Ends a running campaign early, with no refund.
static func stop_campaign(campaign_id: int) -> Dictionary:
	return {"type": "stop_campaign", "id": campaign_id}


## Marks a one-time hint as shown, so the park never shows it again. The id
## is one of Park.HINTS. No money, no undo. Errors: bad_value. Telling a hint
## twice is fine and changes nothing.
static func hint_told(hint_id: String) -> Dictionary:
	return {"type": "hint_told", "id": hint_id}


## Makes a food or drink stall today's special, or ends the special with 0
## (FEATURES F22). Errors: bad_value, unknown_id, not_food_or_drink,
## already_special, no_special, changed_today (once a game day). No undo:
## it can change only once a day.
static func stall_special(stall_id: int) -> Dictionary:
	return {"type": "stall_special", "stall": stall_id}


func types() -> PackedStringArray:
	return PackedStringArray(["park_open", "park_rename", "entrance_fee", "take_loan", "repay_loan",
		"set_research", "set_research_priority", "start_campaign", "stop_campaign", "stall_special", "hint_told"])


func check(park: Park, command: Dictionary) -> CommandResult:
	match str(command.get("type", "")):
		"park_open":
			return CommandResult.success() if command.get("open") is bool else CommandResult.failure("bad_value")
		"park_rename":
			return CommandResult.success() if _clean_name(command) != "" else CommandResult.failure("bad_name")
		"entrance_fee":
			if park.finance.admission == "rides":
				return CommandResult.failure("price_fixed")
			var value: Variant = command.get("price")
			if not SimRead.is_int_in(value, 0, FEE_MAX) or int(value) % FEE_STEP != 0:
				return CommandResult.failure("bad_value")
			return CommandResult.success()
		"take_loan":
			return _check_loan(park, command, true)
		"repay_loan":
			return _check_loan(park, command, false)
		"set_research":
			if not SimRead.is_int_in(command.get("level"), 0, Research.Funding.HIGH):
				return CommandResult.failure("bad_value")
			var level: int = int(command["level"])
			var problem: String = park.research.check_funding(park, level)
			if problem != "":
				return CommandResult.failure(problem)
			return CommandResult.success(0, 0, {"month_cost": Research.MONTH_COST[level]})
		"set_research_priority":
			if not (command.get("on") is bool) or not (command.get("category") is String) or not Research.CATEGORIES.has(str(command["category"])):
				return CommandResult.failure("bad_value")
			return CommandResult.success()
		"start_campaign":
			if not (command.get("campaign") is String) or not SimRead.is_int_in(command.get("months"), 1, 12) \
					or not SimRead.is_int_in(command.get("ride", 0), 0, 1 << 40) or not (command.get("item", "") is String):
				return CommandResult.failure("bad_value")
			var data: Dictionary = {}
			var why: String = park.marketing.check_start(park, str(command["campaign"]), int(command["months"]),
				int(command.get("ride", 0)), str(command.get("item", "")), data)
			if why != "":
				return CommandResult.failure(why, data, int(data.get("cost", 0)))
			return CommandResult.success(int(data["cost"]), 0, data)
		"stop_campaign":
			if not SimRead.is_int_in(command.get("id"), 1, 1 << 40):
				return CommandResult.failure("bad_value")
			var stop_why: String = park.marketing.check_stop(int(command["id"]))
			return CommandResult.failure(stop_why) if stop_why != "" else CommandResult.success()
		"stall_special":
			if not SimRead.is_int_in(command.get("stall"), 0, 2147483647):
				return CommandResult.failure("bad_value")
			var special_why: String = park.stalls.special_problem(park, int(command["stall"]))
			return CommandResult.failure(special_why) if special_why != "" else CommandResult.success()
		"hint_told":
			var hint: Variant = command.get("id")
			if not (hint is String) or not Park.HINTS.has(hint):
				return CommandResult.failure("bad_value")
			return CommandResult.success()
	return CommandResult.failure("unknown_command")


func apply(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = check(park, command)
	if not result.ok:
		return result
	match str(command["type"]):
		"park_open":
			var open: bool = command["open"]
			if open != park.scenario.park_open:
				park.scenario.park_open = open
				park.events.push("park.opened" if open else "park.closed", {})
		"park_rename":
			park.park_name = _clean_name(command)
		"entrance_fee":
			park.finance.entrance_fee = int(command["price"])
		"take_loan":
			park.finance.borrow(park, int(command["amount"]))
		"repay_loan":
			park.finance.repay(park, int(command["amount"]))
		"set_research":
			park.research.set_funding(park, int(command["level"]))
		"set_research_priority":
			park.research.set_priority(str(command["category"]), bool(command["on"]))
		"start_campaign":
			result.data["id"] = park.marketing.start(park, str(command["campaign"]), int(command["months"]),
				int(command.get("ride", 0)), str(command.get("item", "")))
		"stop_campaign":
			park.marketing.stop(park, int(command["id"]))
		"stall_special":
			park.stalls.set_special(park, int(command["stall"]))
		"hint_told":
			var told: String = command["id"]
			if not park.hints_told.has(told) and park.hints_told.size() < Park.MAX_HINTS:
				park.hints_told.append(told)
	return result


## Errors: "bad_value", "money_off", "no_loans", "loan_limit" (data
## "max", "loan"), "over_loan" (data "loan"), "no_cash" (data "cost").
static func _check_loan(park: Park, command: Dictionary, borrow: bool) -> CommandResult:
	var value: Variant = command.get("amount")
	if not SimRead.is_int_in(value, 1, SimRead.MAX_CENTS):
		return CommandResult.failure("bad_value")
	var amount: int = int(value)
	var f: Finance = park.finance
	var problem: String = f.loan_problem(amount) if borrow else f.repay_problem(amount)
	if problem != "":
		return CommandResult.failure(problem, {"max": f.max_loan, "loan": f.loan, "cost": amount})
	if borrow:
		return CommandResult.success(0, amount, {"loan": f.loan + amount})
	return CommandResult.success(amount, 0, {"loan": f.loan - amount})


## Suggested entrance fee: 90% of F_entry, rounded down to the fee step
## (ECONOMY 4.5). 0 in a "Rides only" park.
static func suggested_fee(park: Park) -> int:
	if park.finance.admission == "rides":
		return 0
	return RideMath.suggested(park.rides.fair_entry(park), FEE_STEP)


static func _clean_name(command: Dictionary) -> String:
	var value: Variant = command.get("name")
	if not (value is String):
		return ""
	if (value as String).strip_edges().length() > NAME_MAX:
		return ""
	return CommandInput.clean_text(value, NAME_MAX)
