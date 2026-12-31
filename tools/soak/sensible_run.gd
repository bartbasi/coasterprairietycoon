# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Plays a park with the sensible first-time player (tools/bot/sensible_bot.gd)
## and prints one line a month: guests, money in and out, rides, rating, what
## guests thought most, and why they left. For the question "can a sensible
## player earn money here".
##
##   bash scripts/cpu.sh 120 --path . --script res://tools/soak/sensible_run.gd -- --scenario=s09_windmill_ridge --seed=1 --months=6 [--save=SLOT] [--load=SLOT] [--no-groups]
##
## Pieces of at most a few months each fit the short waiting line: save at the
## end with --save and pick up with --load.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Sensible: GDScript = preload("res://tools/bot/sensible_bot.gd")
const INCOME: PackedStringArray = ["L10", "L11", "L12", "L13", "L14"]
const COSTS: PackedStringArray = ["L25", "L26", "L27", "L28", "L29", "L30", "L31", "L32", "L33", "L34"]


func _init() -> void:
	var scenario: String = "clover_meadow_slice"
	var seed_value: int = 1
	var months: int = 6
	var save_slot: String = ""
	var load_slot: String = ""
	var no_groups: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=", 1))
		elif arg.begins_with("--months="):
			months = int(arg.get_slice("=", 1))
		elif arg == "--no-groups":
			no_groups = true
		elif arg.begins_with("--save="):
			save_slot = arg.get_slice("=", 1)
		elif arg.begins_with("--load="):
			load_slot = arg.get_slice("=", 1)
	SaveStore.use_dev_folder("qa_sensible_%s_%d" % [scenario, seed_value])
	var park: Park
	if load_slot != "":
		park = SaveStore.load_park(load_slot, ParkSetup.library())
	else:
		park = ParkSetup.new_park(seed_value, scenario)
	if park == null:
		print("could not start: ", SaveStore.last_error)
		quit(2)
		return
	if no_groups and park.scenario.def != null:
		park.scenario.def.groups = false
	var bot: RefCounted = Sensible.new()
	bot.park_seed = seed_value
	var thoughts: Dictionary = {}
	var left: Dictionary = {}
	var seen_reason: Dictionary = {}
	var end: int = park.clock.tick + months * SimClock.TICKS_PER_MONTH
	print("%s seed %d, start cash $%d, loan room $%d" % [scenario, seed_value, park.finance.cash / 100, park.finance.max_loan / 100])
	while park.clock.tick < end:
		bot.act(park)
		park.tick()
		if park.clock.tick % SimClock.TICKS_PER_DAY == 0:
			for e: Dictionary in park.events.drain():
				if str(e.get("kind", "")) == "guest.thought":
					var id: String = str(e["data"].get("id", ""))
					thoughts[id] = int(thoughts.get(id, 0)) + 1
			for gid: int in park.guests.ids:
				var g: Guest = park.guests.guest(gid)
				if g != null and g.leave_reason != "" and not seen_reason.has(gid):
					seen_reason[gid] = true
					left[g.leave_reason] = int(left.get(g.leave_reason, 0)) + 1
		if park.clock.tick % SimClock.TICKS_PER_MONTH == 0:
			_month(park, bot, thoughts, left)
			thoughts = {}
			left = {}
	_census(park)
	print("built: ", bot.built)
	print("gave up: ", bot.gave_up_why)
	if save_slot != "":
		print("save: ", SaveStore.save_park(park, save_slot))
	quit(0)


func _month(park: Park, bot: RefCounted, thoughts: Dictionary, left: Dictionary) -> void:
	var t: Dictionary = park.finance.month_totals(1)
	var income: int = 0
	for k: String in INCOME:
		income += int(t.get(k, 0))
	var costs: int = 0
	for k: String in COSTS:
		costs += -int(t.get(k, 0))
	var open_rides: int = 0
	for id: int in park.rides.ids:
		if park.rides.ride(id).state == Ride.State.OPEN:
			open_rides += 1
	var happy: int = 0
	var n: int = 0
	for gid: int in park.guests.ids:
		var g: Guest = park.guests.guest(gid)
		if g != null and g.inside:
			happy += g.happiness
			n += 1
	var top: Array = thoughts.keys()
	top.sort_custom(func(a: String, b: String) -> bool: return int(thoughts[a]) > int(thoughts[b]))
	var said: PackedStringArray = PackedStringArray()
	for id: String in top.slice(0, 5):
		said.append("%s x%d \"%s\"" % [id, int(thoughts[id]), Thoughts.text(park, id, 0)])
	print("m%d: guests %d (came %d, turned away %d), income $%d, costs $%d, profit $%d, cash $%d, rides %d open of %d, stalls %d, staff %d, rating %d, happiness %d of 1000" % [
		park.clock.month_count(), park.guests.in_park, park.guests.arrivals_last_month, park.guests.turned_away_last_month,
		income / 100, costs / 100, (income - costs) / 100, park.finance.cash / 100, open_rides, park.rides.ids.size(),
		park.stalls.ids.size(), park.staff.ids.size(), park.rating.value, (happy / maxi(1, n)) / 1000])
	print("    said: ", "; ".join(said))
	print("    left: ", left, ", income by line: ", _lines(t, INCOME, 1), ", costs by line: ", _lines(t, COSTS, -1))
	var prices: PackedStringArray = PackedStringArray()
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		prices.append("%s $%.2f (fair $%.2f, %d riders)" % [r.def.id, r.price / 100.0, park.rides.fair_price(park, r) / 100.0, r.riders_last_month])
	print("    entrance $%.2f (admission %s, suggested $%.2f); rides: %s" % [park.finance.entrance_fee / 100.0, park.finance.admission, ParkArea.suggested_fee(park) / 100.0, "; ".join(prices)])


## What the guests in the park are doing at the end, and how the rides rate.
func _census(park: Park) -> void:
	var states: Dictionary = {}
	var inside: int = 0
	var in_group: int = 0
	var low: int = 0
	var high: int = 0
	for gid: int in park.guests.ids:
		var g: Guest = park.guests.guest(gid)
		if g == null or not g.inside:
			continue
		inside += 1
		var name: String = Guest.State.keys()[g.state]
		states[name] = int(states.get(name, 0)) + 1
		if g.group_id != 0:
			in_group += 1
		low += g.intensity_low
		high += g.intensity_high
	print("census: %d guests inside, %d in groups, states %s, average intensity wish %d to %d (of 1000)" % [inside, in_group, states, low / maxi(1, inside), high / maxi(1, inside)])
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		print("  ride %s: excitement %d, intensity %d, nausea %d, queue %d, riders last month %d, wait limit %ds" % [r.def.id, r.excitement, r.intensity, r.nausea, r.queue.size(), r.riders_last_month, r.max_wait_s])


func _lines(t: Dictionary, keys: PackedStringArray, sign: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for k: String in keys:
		if int(t.get(k, 0)) != 0:
			parts.append("%s %d" % [k, sign * int(t[k]) / 100])
	return ", ".join(parts)
