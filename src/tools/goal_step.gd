# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name GoalStep
extends RefCounted
## The next step line when nothing else is lit and the goal is not reached: it
## follows the goal. One line, for the first milestone that is not done and has
## something to do, else for the objective. Every kind of goal and milestone in
## data/scenarios has its own reader below, and each works out from the park
## what helps most now, never a fixed tip. A kind with nothing a button can do
## (an award, a VIP's praise, waiting out a month) says nothing.
##
## The answer is remembered: it is worked out again when the park's build changed
## (rides, stalls, staff, paths, land) or after a few game days, so a read costs
## a dictionary lookup and the words do not flicker. Quiet while a coaster is
## being tested. Pure for the park, apart from that memory.

## How long an answer is kept when nothing was built: two game days. Every answer
## also carries facts (what it claims about the park) that are checked at each read,
## so a line that stopped being true goes at once.
const BUCKET_TICKS: int = 2 * SimClock.TICKS_PER_DAY
## Cash a goal line leaves alone, in cents ($2,000).
const SPARE_CENTS: int = 200000
## A queue this long, with the ride well used, is worth a second train.
const LONG_QUEUE: int = 12
## Below this park rating more guests are held back (the arrival factor).
const RATING_LOW: int = 650
## Closing a goal line keeps it away this long, in game days.
const QUIET_DAYS: int = 30
## Cash a "build something" goal line wants over the reserve, in cents ($3,000).
const BUILD_SPARE: int = 300000

## The excitement a coaster needs to count for the park's coaster goal, in
## hundredths, or 0 when the park has no unfinished coaster goal (the
## objective, one of its parts, or a coaster excitement milestone). Shared by
## the ready made list, the ride page and the cards. Pure.
static func excitement_wanted(park: Park) -> int:
	if park == null or park.scenario == null or park.scenario.def == null:
		return 0
	var sc: ScenarioState = park.scenario
	var o: Dictionary = _coaster_goal_of(sc.def)
	if not o.is_empty() and int(sc.objective(park).get("progress", 0)) < 1000:
		return int(o.get("excitement", 0))
	for i: int in sc.def.milestones.size():
		var m: Dictionary = sc.def.milestones[i]
		if str(m.get("kind", "")) == "coaster_excitement" and not (i < sc.milestones_done.size() and sc.milestones_done[i]):
			return int(m.get("excitement", 0))
	return 0


## The coaster goal (kind "coasters") of a scenario, in its objective or one of its parts, or {}.
static func _coaster_goal_of(def: ScenarioDef) -> Dictionary:
	var list: Array = [def.objective]
	var parts: Variant = def.objective.get("parts", [])
	if parts is Array:
		list.append_array(parts as Array)
	for entry: Variant in list:
		if entry is Dictionary and str((entry as Dictionary).get("kind", "")) == "coasters":
			return entry as Dictionary
	return {}


## Whether a coaster rated this excitement (hundredths, -1 not known) counts for the
## goal that excitement_wanted gave. False when there is no such goal.
static func reaches(wanted: int, excitement: int) -> bool:
	return wanted > 0 and excitement >= wanted


## What a ready made coaster must also fit to count for the park's coaster goal, besides
## its excitement: {"length": meters or 0, "types": ride type ids that already count}.
## The types are only given when the goal wants each coaster of a different type. Empty
## values when the park has no unfinished coaster goal. Pure.
static func goal_fit(park: Park) -> Dictionary:
	var out: Dictionary = {"length": 0, "types": PackedStringArray()}
	if park == null or park.scenario == null or park.scenario.def == null:
		return out
	var goal: Dictionary = _coaster_goal_of(park.scenario.def)
	if goal.is_empty() or int(park.scenario.objective(park).get("progress", 0)) >= 1000:
		return out
	out["length"] = int(goal.get("length", 0))
	if bool(goal.get("different", false)):
		var types: PackedStringArray = PackedStringArray()
		for row: Dictionary in Objectives.coaster_rows(park, int(goal.get("excitement", 0)), int(goal.get("length", 0)), true):
			var ride: Ride = park.rides.ride(int(row["ride"]))
			if bool(row["counts"]) and ride != null and ride.def != null:
				types.append(ride.def.id)
		out["types"] = types
	return out


## Whether a design is long enough and of a type that does not count yet, for the fit
## goal_fit gave. Pure.
static func design_fits(fit: Dictionary, design: TrackDesign) -> bool:
	if design == null:
		return false
	var length: int = int(fit.get("length", 0))
	# A design keeps its length in hundredths of a meter.
	if length > 0 and int(design.stats.get("length", 0)) < length * 100:
		return false
	return not (fit.get("types", PackedStringArray()) as PackedStringArray).has(design.ride)


## Whether a ready made design counts for the park's coaster goal and the park can
## use it: it reaches the excitement, is long enough and of a type that does not
## count yet, and its ride is open to the park (not locked by research, not left
## out of the scenario). This is the mark on the ready made list. Pass the fit
## when asking about many designs. Cheap: it never builds the families table.
static func design_counts(park: Park, design: TrackDesign, fit: Dictionary = {}) -> bool:
	if design == null or not design.problem.is_empty() or design.ride_def == null:
		return false
	if not reaches(excitement_wanted(park), design.excitement):
		return false
	if park.research.is_locked(park, design.ride) or not RideArea.is_available(park, design.ride):
		return false
	return design_fits(fit if not fit.is_empty() else goal_fit(park), design)


static var _key: String = ""
static var _out: Dictionary = {}
## Worked out since the program began, for tests that count.
static var computed: int = 0


## The goal line for this park now, or {}. Remembered.
static func step(park: Park) -> Dictionary:
	if park == null or park.scenario == null or park.scenario.def == null or NextStep.is_sandbox(park) or not park.scenario.has_objective():
		return {}
	if park.scenario.outcome != ScenarioState.Outcome.PLAYING:
		return {}
	var open: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		if r.state == Ride.State.TESTING:
			return {}
		if r.state == Ride.State.OPEN:
			open += 1
	var w: World = park.world
	# What the lines' own buttons change belongs to the key: prices, campaigns, cash
	# (coarsely), the ratings of the rides, the month.
	var prices: int = 0
	var rated: int = 0
	for id2: int in park.rides.ids:
		var r2: Ride = park.rides.ride(id2)
		if r2 != null:
			prices += r2.price
			rated += r2.excitement + 7 * r2.intensity + (1000 if r2.goal_counted else 0) + (r2.track.train_count if r2.track != null else 0)
	var key: String = "%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d" % [park.get_instance_id(), park.clock.tick / BUCKET_TICKS, park.rides.ids.size(), open, park.stalls.ids.size(), park.staff.ids.size(), w.paths.ids.size(), w.land_version, park.finance.loan, park.scenario.milestones_done.count(true), prices, park.marketing.campaigns.size(), park.finance.cash / Finance.LOAN_STEP, rated, park.finance.current_month]
	if key == _key and holds(park, _out).is_empty():
		return _out
	computed += 1
	_out = NextStep.priced(park, _compute(park))
	# A room search still under way gave this answer a gap: do not keep it.
	_key = "" if NextStep.fit_pending(park) else key
	return _out


## "" when everything the line claims is true of the park now, else the name of the
## claim that is not. The facts of a line are [name, values...]. Pure.
static func holds(park: Park, step: Dictionary) -> String:
	var f: Finance = park.finance
	for fact: Variant in step.get("facts", []):
		var a: Array = fact as Array
		var r: Ride = null
		match str(a[0]):
			"price":
				r = park.rides.ride(int(a[1]))
				if r == null or r.state != Ride.State.OPEN or r.price != int(a[2]) or park.rides.suggested_price(park, r) != int(a[3]):
					return "price"
			"queue":
				r = park.rides.ride(int(a[1]))
				if r == null or r.state != Ride.State.OPEN or r.queue.size() < LONG_QUEUE or r.track == null or r.track.train_count >= _max_trains(r):
					return "queue"
			"can_pay":
				var rd: RideDef = park.defs.rides.get(str(a[1]))
				if rd == null or (_money(park) and rd.build_cost > _spare(park)):
					return "can_pay"
			"cash_below":
				if f.cash >= int(a[1]):
					return "cash_below"
			"cash_over":
				if f.cash < int(a[1]):
					return "cash_over"
			"full":
				if park.guests.in_park * 100 < park.guests.park_capacity(park) * 80:
					return "full"
			"ads":
				if park.marketing.running("park_ads") != 0 or Marketing.month_cost(park, "park_ads") > _spare(park):
					return "ads"
			"rating_below":
				if park.rating.goal_value(park) >= int(a[1]):
					return "rating_below"
			"turned":
				var g: GuestStore = park.guests
				var turned: int = g.turned_away_this_month + g.turned_away_last_month
				var came: int = g.arrivals_this_month + g.arrivals_last_month
				if turned < 5 or turned * 10 < came:
					return "turned"
			"owes":
				if f.loan != int(a[1]):
					return "owes"
			"best":
				r = park.rides.ride(int(a[1]))
				if r == null or r.excitement != int(a[2]):
					return "best"
			"loan":
				# [need, interest on need, earned, month, cost of the ride]
				if f.current_month != int(a[4]) or f.profit_of(f.current_month - 1) != int(a[3]) or f.cash >= int(a[5]) + SPARE_CENTS or not f.loan_problem(int(a[1])).is_empty():
					return "loan"
	return ""


## An entry with the facts its words claim.
static func _with(entry: Dictionary, facts: Array) -> Dictionary:
	if not entry.is_empty():
		entry["facts"] = facts
	return entry


## Forgets the answer (a test, or a new park).
static func reset() -> void:
	_key = ""
	_out = {}


static func _compute(park: Park) -> Dictionary:
	# What the last read did not ask of the room searches is let go.
	NextStep.begin_asking()
	var def: ScenarioDef = park.scenario.def
	var sc: ScenarioState = park.scenario
	for i: int in def.milestones.size():
		if i < sc.milestones_done.size() and sc.milestones_done[i]:
			continue
		var m: Dictionary = def.milestones[i]
		var made: Dictionary = _milestone(park, m)
		if not made.is_empty():
			return made
	var o: Dictionary = sc.objective(park)
	if o.is_empty() or int(o.get("progress", 0)) >= 1000:
		return {}
	return _objective(park, def.objective, o)


# Milestones ----------------------------------------------------------------------

static func _milestone(park: Park, m: Dictionary) -> Dictionary:
	var kind: String = str(m.get("kind", ""))
	# The kinds that only look at the park's make are cheap to ask first; the rest
	# read the part (the park value walks everything, so only its own kind asks).
	var part: Dictionary = Objectives.milestone_part(park, park.scenario.def, m)
	if Objectives.is_met(part):
		return {}
	var target: int = int(part["target"])
	var now: int = int(part["now"])
	match kind:
		"open_rides":
			return _more_rides(park, "goal:open_rides", "Open %d rides. You have %d." % [target, now])
		"open_food_and_drink":
			return _food_and_drink(park)
		"open_ride_type":
			return _ride_type(park, str(m.get("def", "")))
		"open_ride_category":
			return _ride_category(park, str(m.get("category", "")))
		"open_stall_type":
			return _stall_type(park, str(m.get("def", "")))
		"guests":
			return _guests(park, target, now)
		"staff":
			return _staff(park, str(m.get("role", "")))
		"ride_income":
			return _income(park, target, now, "goal:ride_income")
		"monthly_profit":
			return _income(park, target, now, "goal:monthly_profit", true)
		"land_bought":
			return _entry("goal:land_bought", "Buy %d tiles of land. You have bought %d." % [target, now], "Land", "land")
		"rating":
			return _rating(park, target, now)
		"coaster_excitement":
			return _coasters(park, int(m.get("excitement", 0)), target, 0, false)
		"path_over_water":
			return _entry("goal:path_over_water", "Build a path over the water.", "Paths", "paths")
		"park_value":
			return _value(park, target, now)
		"repair_ride":
			return _repair(park)
		"dirt_per_tile":
			return _dirt(park)
		"loan_repaid":
			return _loan(park, target)
		"coaster_trains":
			return _trains(park, target)
		"max_intensity":
			return _intensity(park, target)
		"lost_guests":
			return _entry("goal:lost_guests", "Fewer lost guests: clear paths to the rides help.", "Paths", "paths")
		"cash_streak":
			return _cash_streak(park)
		"paths_join":
			return _entry("goal:paths_join", "Join the two places with a path.", "Paths", "paths")
	# award and vip_praise come with time: nothing a button can do.
	return {}


# Objectives ----------------------------------------------------------------------

static func _objective(park: Park, o: Dictionary, shown: Dictionary) -> Dictionary:
	var parts: Array = shown.get("parts", [])
	match str(o.get("kind", "")):
		"coasters":
			return _coasters(park, int(o.get("excitement", 0)), int(o.get("target", 1)), int(o.get("length", 0)), bool(o.get("different", false)))
		"ride_income":
			var p0: Dictionary = parts[0] if not parts.is_empty() else {}
			return _income(park, int(p0.get("target", 0)), int(p0.get("now", 0)), "goal:ride_income")
		"park_value":
			var pv: Dictionary = parts[0] if not parts.is_empty() else {}
			return _value(park, int(pv.get("target", 0)), int(pv.get("now", 0)))
		"repay_loan":
			return _loan(park, park.scenario.def.loan, true)
		"guests", "rescue":
			# The part furthest from done speaks.
			var worst: Dictionary = {}
			for p: Variant in parts:
				var part: Dictionary = p as Dictionary
				if Objectives.is_met(part):
					continue
				if worst.is_empty() or Objectives.part_progress(part) < Objectives.part_progress(worst):
					worst = part
			match str(worst.get("unit", "")):
				"guests":
					return _guests(park, int(worst["target"]), int(worst["now"]))
				"rating":
					return _rating(park, int(worst["target"]), int(worst["now"]))
				"months":
					return {}
	return {}


# Shared pieces -------------------------------------------------------------------

static func _entry(id: String, text: String, button: String, action: String, target: int = 0, def: String = "") -> Dictionary:
	return {"id": id, "text": text, "button": button, "action": action, "target": target, "def": def, "stage": NextStep.STAGE_OTHER}


## A whole number with its thousands marked: 1,000.
static func _n(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func _money(park: Park) -> bool:
	return park.finance != null and park.finance.enabled and not NextStep.is_sandbox(park)


static func _spare(park: Park) -> int:
	return park.finance.cash - SPARE_CENTS if _money(park) else 1000000000


## Open rides, by id.
static func _open_rides(park: Park) -> Array[Ride]:
	var out: Array[Ride] = []
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.state == Ride.State.OPEN and not r.demolish_pending:
			out.append(r)
	return out


## A new ride in the player's hand: one of a kind the park has not got, else the Build sheet.
static func _more_rides(park: Park, id: String, text: String, facts: Array = []) -> Dictionary:
	var fresh: String = NextStep.suggest_ride(park)
	if not fresh.is_empty():
		return _with(_entry(id, text, "Build", "place_ride", 0, fresh), facts + [["can_pay", fresh]])
	# Nothing flat fits or the cash is short: the Build sheet only when a ride can be paid for.
	if NextStep.fit_pending(park) or _spare(park) < BUILD_SPARE:
		return {}
	return _with(_entry(id, text, "Build", "build"), facts + [["cash_over", SPARE_CENTS + BUILD_SPARE]])


static func _food_and_drink(park: Park) -> Dictionary:
	for kind: String in ["food", "drink"]:
		if NextStep._has_open_stall(park, kind) or NextStep._has_stall(park, kind):
			continue
		var def_id: String = NextStep._affordable_stall(park, kind)
		if not def_id.is_empty():
			return _entry("goal_stall", NextStep.text("goal_stall") % kind, NextStep.button("goal_stall"), "place", 0, def_id)
	return {}


static func _ride_type(park: Park, wanted: String) -> Dictionary:
	if not park.defs.rides.has(wanted) or NextStep._built_kinds(park).has(wanted) or not RideArea.is_available(park, wanted):
		return {}
	var def: RideDef = park.defs.rides[wanted]
	if _money(park) and def.build_cost > park.finance.cash:
		return {}
	var text: String = NextStep.text("goal_ride") % def.name
	if def.kind == "flat":
		return _entry("goal_ride", text, NextStep.button("goal_ride"), "place_ride", 0, wanted)
	return _entry("goal_ride", text, "Pick one" if _has_design_of(park, wanted) else "Build", "ready_coasters" if _has_design_of(park, wanted) else "build")


static func _has_design_of(park: Park, ride_id: String) -> bool:
	for id: String in park.defs.design_ids():
		var d: TrackDesign = park.defs.designs[id]
		if d != null and d.ride == ride_id and d.problem.is_empty():
			return true
	return false


## A ride of the category the goal names: a coaster through the ready made ones, the
## rest the cheapest of the category the park may build.
static func _ride_category(park: Park, category: String) -> Dictionary:
	if category == "coaster":
		return _entry("goal:open_ride_category", "Open a coaster. Pick a ready made one.", "Pick one", "ready_coasters")
	var ids: Array = park.defs.rides.keys()
	ids.sort()
	var best: RideDef = null
	for id: Variant in ids:
		var def: RideDef = park.defs.rides[id]
		if def == null or def.category != category or def.kind != "flat" or not RideArea.is_available(park, def.id):
			continue
		if _money(park) and def.build_cost > _spare(park):
			continue
		if best == null or def.build_cost < best.build_cost:
			best = def
	if best == null:
		return {}
	return _entry("goal:open_ride_category", "Open a %s ride. The %s is one." % [category, best.name], "Build", "place_ride", 0, best.id)


static func _stall_type(park: Park, wanted: String) -> Dictionary:
	if not park.defs.stalls.has(wanted) or not RideArea.is_available(park, wanted):
		return {}
	var def: StallDef = park.defs.stalls[wanted]
	if _money(park) and def.build_cost > park.finance.cash:
		return {}
	return _entry("goal:open_stall_type", "Open the %s." % def.name, "Build one", "place", 0, wanted)


static func _staff(park: Park, role: String) -> Dictionary:
	if role.is_empty() or not NextStep._can_carry(park, role):
		return {}
	return _entry("goal:staff", "Hire a %s." % role, "Hire a %s" % role, "hire", 0, role)


# Guests and the rating ----------------------------------------------------------

## What brings more guests now: guests turned back at the gate, a park full for its
## rides, a rating that holds arrivals back, then advertising, then another ride.
static func _guests(park: Park, target: int, now: int) -> Dictionary:
	var id: String = "goal:guests"
	var head: String = "Goal: %s guests." % _n(target)
	var g: GuestStore = park.guests
	var turned: int = g.turned_away_this_month + g.turned_away_last_month
	var came: int = g.arrivals_this_month + g.arrivals_last_month
	if _money(park) and turned >= 5 and turned * 10 >= came:
		return _with(_entry(id, "%s They turn back at the gate: entry costs too much." % head, "Finance", "manage", 0, "finance"), [["turned"]])
	var cap: int = g.park_capacity(park)
	if now * 100 >= cap * 85 and g.in_park * 100 >= cap * 80:
		return _more_rides(park, id, "%s The rides are full. Add one." % head, [["full"]])
	if park.rating.goal_value(park) < RATING_LOW:
		var fix: Dictionary = _rating_fix(park)
		if not fix.is_empty():
			fix["id"] = id
			fix["text"] = "A low rating holds guests back. %s" % str(fix["text"])
			fix["facts"] = (fix.get("facts", []) as Array) + [["rating_below", RATING_LOW]]
			return fix
	if _money(park) and park.marketing.running("park_ads") == 0 and park.marketing.check_start(park, "park_ads", 1, 0, "", {}).is_empty() and Marketing.month_cost(park, "park_ads") <= _spare(park):
		return _with(_entry(id, "%s Advertising brings them faster." % head, "Advertise", "manage", 0, "marketing"), [["ads"]])
	return _more_rides(park, id, "%s More rides draw more." % head)


## The part of the rating furthest from its top that something can be done about.
static func _rating(park: Park, target: int, now: int) -> Dictionary:
	var fix: Dictionary = _rating_fix(park)
	if not fix.is_empty():
		fix["text"] = "Goal: rating %d. %s" % [target, str(fix["text"])]
	return fix


## The part of the rating furthest from its top that something can be done about,
## as {"text": the reason, ...} for a line, or {}.
static func _rating_fix(park: Park) -> Dictionary:
	var rows: Array[Dictionary] = park.rating.breakdown()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["max"]) - int(a["points"]) > int(b["max"]) - int(b["points"]))
	for row: Dictionary in rows:
		var lost: int = int(row["max"]) - int(row["points"])
		if lost <= 0:
			continue
		var made: Dictionary = {}
		match str(row["id"]):
			"cleanliness":
				if NextStep._wants_handyman(park):
					made = _entry("goal:rating", "Dirty paths cost rating points. Another handyman helps.", "Hire a handyman", "hire", 0, "handyman")
				else:
					var bare: Stall = NextStep._stall_without_bin(park)
					var bin: String = NextStep._cheapest_bin(park)
					if bare != null and not bin.is_empty():
						made = _entry("goal:rating", "Dirty paths cost rating points. %s has no bin." % bare.name, "Bins", "place_item", bare.id, bin)
			"variety":
				var fresh: String = NextStep.suggest_ride(park)
				if not fresh.is_empty():
					made = _entry("goal:rating", "Each new kind of ride adds 10 points of variety.", "Build", "place_ride", 0, fresh)
			"reliability":
				if not NextStep._has_staff(park, "mechanic") and NextStep._can_carry(park, "mechanic"):
					made = _entry("goal:rating", "Breakdowns cost rating points. A mechanic fixes them.", "Hire a mechanic", "hire", 0, "mechanic")
			"guest_flow":
				made = _entry("goal:rating", "Lost guests cost rating points. Clear paths help.", "Paths", "paths")
			"ride_quality":
				made = _entry("goal:rating", "Better rides score higher.", "Build", "build")
			"happiness":
				made = _entry("goal:rating", "Guests are unhappy. See why.", "Rating", "manage", 0, "rating")
		if not made.is_empty():
			return made
	return {}


# Money ---------------------------------------------------------------------------

## What sells more tickets now, the one with the most to gain: a price under what
## guests like, a long queue at a busy ride, a park full for its rides.
static func _income(park: Park, target: int, now: int, id: String, profit: bool = false) -> Dictionary:
	var head: String = ("Goal: %s profit a month." if profit else "Goal: %s of tickets a month.") % ToolText.money(target)
	if park.finance.admission == "entrance":
		return _entry(id, head, "Finance", "manage", 0, "finance")
	var best_gain: int = 0
	var best: Dictionary = {}
	for r: Ride in _open_rides(park):
		var riders: int = maxi(r.riders_this_month, r.riders_last_month)
		var liked: int = park.rides.suggested_price(park, r)
		# Priced under what guests like.
		if liked > 0 and r.price > 0 and r.price * 10 < liked * 8 and riders * (liked - r.price) > best_gain:
			best_gain = riders * (liked - r.price)
			best = _with(_entry(id, "%s %s is %s. Guests like %s." % [head, r.name, ToolText.money(r.price), ToolText.money(liked)], "Set %s" % ToolText.money(liked), "set_price", r.id, str(liked)), [["price", r.id, r.price, liked]])
		# A long line at a ride that is used: another train sells to more of them.
		if r.queue.size() >= LONG_QUEUE and r.is_tracked() and r.track != null and r.track.train_count < _max_trains(r) and riders * r.price / 4 > best_gain:
			best_gain = riders * r.price / 4
			best = _with(_entry(id, "%s %s has a long line. Add a train." % [head, r.name], "Open", "panel", r.id), [["queue", r.id]])
	if not best.is_empty():
		return best
	var cap: int = park.guests.park_capacity(park)
	if park.guests.in_park * 100 >= cap * 80:
		return _more_rides(park, id, "%s The rides are nearly full. Add one." % head, [["full"]])
	# Cash that sits idle is better in another ride than in the bank.
	var fresh: String = NextStep.suggest_ride(park)
	if not fresh.is_empty():
		return _with(_entry(id, "%s Cash sits idle. Add a ride." % head, "Build", "place_ride", 0, fresh), [["can_pay", fresh]])
	if NextStep.fit_pending(park):
		return {}
	var loan: Dictionary = _loan_for_ride(park, id, head)
	if not loan.is_empty():
		return loan
	if park.marketing.running("park_ads") == 0 and park.marketing.check_start(park, "park_ads", 1, 0, "", {}).is_empty() and Marketing.month_cost(park, "park_ads") <= _spare(park):
		return _with(_entry(id, "%s Advertising brings more riders." % head, "Advertise", "manage", 0, "marketing"), [["ads"]])
	return _more_rides(park, id, "%s More rides sell more." % head)


## The cheapest flat ride the park may build and has not built, in cents, 0 if none.
static func _cheapest_new_ride(park: Park) -> int:
	var kinds: Dictionary[String, int] = NextStep._built_kinds(park)
	var best: int = 0
	var ids: Array = park.defs.rides.keys()
	ids.sort()
	for id: Variant in ids:
		var def: RideDef = park.defs.rides[id]
		if def == null or def.kind != "flat" or kinds.has(def.id) or not RideArea.is_available(park, def.id):
			continue
		if best == 0 or def.build_cost < best:
			best = def.build_cost
	return best


## Cash is short for the next ride: a loan, said plainly with what it costs and what
## the park earned last month, and only when last month's profit carries the interest
## three times over. Nothing in a park with no loans or with no month closed yet.
static func _loan_for_ride(park: Park, id: String, head: String) -> Dictionary:
	var f: Finance = park.finance
	var cost: int = _cheapest_new_ride(park)
	if cost <= 0 or f.max_loan <= 0 or f.current_month < 1 or f.cash >= cost + SPARE_CENTS or NextStep.fit_pending(park):
		return {}
	var need: int = maxi(Finance.LOAN_STEP, ((cost + SPARE_CENTS - f.cash + Finance.LOAN_STEP - 1) / Finance.LOAN_STEP) * Finance.LOAN_STEP)
	if not f.loan_problem(need).is_empty():
		return {}
	# The new loan alone is what the line names; the park must carry the whole debt.
	var interest: int = Finance.monthly_interest(need, f.loan_rate)
	var all_interest: int = Finance.monthly_interest(f.loan + need, f.loan_rate)
	var earned: int = f.profit_of(f.current_month - 1)
	if earned < 3 * all_interest or earned <= 0:
		return {}
	return _with(_entry(id, "Cash is short for a ride. A %s loan costs %s a month. The park earned %s last month." % [ToolText.money(need), ToolText.money(interest), ToolText.money(earned)], "Finance", "manage", 0, "finance"), [["loan", need, interest, earned, f.current_month, cost]])


static func _max_trains(r: Ride) -> int:
	return maxi(1, int(r.def.track.get("max_trains", 4))) if r.def != null else 1


## A new ride that adds to the value: the dearest the cash allows, up to what is missing.
static func _value(park: Park, target: int, now: int) -> Dictionary:
	var gap: int = maxi(0, target - now)
	var text: String = "Goal: park value %s." % ToolText.money(target)
	var dear: String = NextStep.suggest_ride(park, mini(gap, maxi(0, _spare(park))))
	if not dear.is_empty():
		var def: RideDef = park.defs.rides[dear]
		return _with(_entry("goal:park_value", "%s A %s adds about %s." % [text, def.name, ToolText.money(def.build_cost)], "Build", "place_ride", 0, dear), [["can_pay", dear]])
	if NextStep.fit_pending(park) or _spare(park) < BUILD_SPARE:
		return {}
	return _with(_entry("goal:park_value", text, "Build", "build"), [["cash_over", SPARE_CENTS + BUILD_SPARE]])


static func _loan(park: Park, amount: int, whole: bool = false) -> Dictionary:
	if park.finance.loan <= 0:
		return {}
	var owed: int = park.finance.loan
	var text: String = ("Repay the loan: you owe %s." if whole else "Repay %s of the loan (you owe %s).") % ([ToolText.money(owed)] if whole else [ToolText.money(amount), ToolText.money(owed)])
	var need: int = owed if whole else amount
	if park.finance.cash >= need + SPARE_CENTS:
		return _with(_entry("goal:loan", "%s You have the cash." % text, "Repay", "manage", 0, "finance"), [["owes", owed], ["cash_over", need + SPARE_CENTS]])
	return _with(_entry("goal:loan", "%s Cash is short." % text, "Finance", "manage", 0, "finance"), [["owes", owed], ["cash_below", need + SPARE_CENTS]])


static func _cash_streak(park: Park) -> Dictionary:
	if park.finance.cash >= 0:
		return {}
	return _with(_entry("goal:cash_streak", "Cash must stay above zero at month end. It is below zero now.", "Finance", "manage", 0, "finance"), [["cash_below", 0]])


# Rides and staff ---------------------------------------------------------------

## Coaster goals: the best coaster that does not count, with what it would take, or
## the ready made ones when the type cannot reach it.
static func _coasters(park: Park, excitement: int, target: int, length: int, different: bool) -> Dictionary:
	var rows: Array[Dictionary] = Objectives.coaster_rows(park, excitement, length, different)
	var wanted: String = "%.1f" % (float(excitement) / 100.0)
	if rows.is_empty():
		return _entry("goal:coasters", "Coasters at %s or more. Start with a ready made one." % wanted, "Pick one", "ready_coasters")
	var counting: int = 0
	var best: Ride = null
	var same: bool = false
	for row: Dictionary in rows:
		if bool(row["counts"]):
			counting += 1
			continue
		var reason: String = str(row["reason"])
		if reason == "same_type":
			same = true
			continue
		var r: Ride = park.rides.ride(int(row["ride"]))
		if r != null and (reason == "too_dull" or reason == "too_short") and (best == null or r.excitement > best.excitement):
			best = r
	var of: String = "%d of %d count" % [counting, target]
	if best != null and best.excitement < excitement:
		if (CoasterRaise.cannot_reach(park, best, excitement) or CoasterRaise.hard_to_reach(park, best, excitement)) and CoasterRaise.any_design_counts(park, excitement):
			var hard: String = "cannot reach" if CoasterRaise.cannot_reach(park, best, excitement) else "has a hard time with"
			return _with(_entry("goal:coasters", "Best coaster %s. This type %s %s. Ready made ones do." % ["%.1f" % (float(best.excitement) / 100.0), hard, wanted], "Pick one", "ready_coasters"), [["best", best.id, best.excitement]])
		return _with(_entry("goal:coasters", "Your best coaster is %s. The goal needs %s." % ["%.1f" % (float(best.excitement) / 100.0), wanted], "See why", "panel", best.id), [["best", best.id, best.excitement]])
	if best != null:
		return _with(_entry("goal:coasters", "%s is too short for the goal." % best.name, "See why", "panel", best.id), [["best", best.id, best.excitement]])
	if same:
		return _entry("goal:coasters", "%s. Each needs a different type." % of.capitalize(), "Pick one", "ready_coasters")
	if counting < target:
		return _entry("goal:coasters", "%s. Add one at %s or more." % [of.capitalize(), wanted], "Pick one", "ready_coasters")
	return {}


static func _repair(park: Park) -> Dictionary:
	if not NextStep._has_staff(park, "mechanic") and NextStep._can_carry(park, "mechanic"):
		return _entry("goal:repair_ride", "A ride must be repaired. A mechanic does that.", "Hire a mechanic", "hire", 0, "mechanic")
	return {}


## Dirt on the paths: another handyman while the paths call for one, else a bin by a stall without one.
static func _dirt(park: Park) -> Dictionary:
	if NextStep._wants_handyman(park):
		return _entry("goal:dirt_per_tile", "Paths must be cleaner. Another handyman helps.", "Hire a handyman", "hire", 0, "handyman")
	var bare: Stall = NextStep._stall_without_bin(park)
	var bin: String = NextStep._cheapest_bin(park)
	if bare != null and not bin.is_empty():
		return _entry("goal:dirt_per_tile", "Paths must be cleaner. %s has no bin." % bare.name, "Bins", "place_item", bare.id, bin)
	if not NextStep._has_staff(park, "handyman") and NextStep._can_carry(park, "handyman"):
		return _entry("goal:dirt_per_tile", "Paths must be cleaner. A handyman sweeps them.", "Hire a handyman", "hire", 0, "handyman")
	return {}


static func _trains(park: Park, target: int) -> Dictionary:
	var best: Ride = null
	for r: Ride in _open_rides(park):
		if r.is_tracked() and r.track != null and (best == null or r.track.train_count > best.track.train_count):
			best = r
	if best == null:
		return {}
	return _entry("goal:coaster_trains", "A coaster needs %d trains. %s has %d." % [target, best.name, best.track.train_count], "Open", "panel", best.id)


static func _intensity(park: Park, limit: int) -> Dictionary:
	var worst: Ride = null
	for r: Ride in _open_rides(park):
		if r.intensity > limit and (worst == null or r.intensity > worst.intensity):
			worst = r
	if worst == null:
		return {}
	return _entry("goal:max_intensity", "No ride may pass intensity %.1f. %s is %.1f." % [float(limit) / 100.0, worst.name, float(worst.intensity) / 100.0], "Open", "panel", worst.id)
