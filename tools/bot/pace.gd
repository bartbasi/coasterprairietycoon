# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Guests, cash and coaster riders at fixed minutes of 1x play (20 ticks a
## second). By default the bot plays like a person: one action every 10 to 15
## seconds, in the order of SCENARIOS 24.2, the coaster as soon as it is
## affordable. Pass --fast for the all-at-once bot.
##   timeout 900 godot --headless --path . --script res://tools/bot/pace.gd -- --seed=1

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const ParkWatch: GDScript = preload("res://tools/bot/park_watch.gd")


func _init() -> void:
	var seed_value: int = 1
	var fast: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=", 1))
		elif arg == "--fast":
			fast = true
	var park: Park = ParkSetup.new_park(seed_value)
	var missing: PackedStringArray = ParkSetup.problems(park)
	if not missing.is_empty():
		print("Parts missing: " + "; ".join(missing))
		quit(2)
		return
	var bot: RefCounted = Autopilot.new()
	bot.human = not fast
	var watch: RefCounted = ParkWatch.new()
	bot.day_hook = func(p: Park) -> void: watch.sample(p)
	var minutes: Array[int] = [1, 2, 3, 5, 8, 10, 15, 20, 25, 30]
	print("| Minute (1x) | Guests in park | Cash | Rides taken | Coaster riders | Coaster | Actions so far | Arrivals this month |")
	print("|---|---|---|---|---|---|---|---|")
	for m: int in minutes:
		bot.run(park, m * 60 * SimClock.TICKS_PER_SECOND - park.clock.tick)
		var taken: int = 0
		for id: int in park.rides.ids:
			taken += park.rides.ride(id).riders_total
		var coaster_riders: int = 0
		var coaster_text: String = bot.coaster_state
		var c: Ride = park.rides.ride(bot.coaster_id) if bot.coaster_id > 0 else null
		if c != null:
			coaster_riders = c.riders_total
			if c.excitement >= 0:
				coaster_text += " E%.2f I%.2f N%.2f" % [c.excitement / 100.0, c.intensity / 100.0, c.nausea / 100.0]
		print("| %d | %d | $%d | %d | %d | %s | %d | %d |" % [m, park.guests.in_park, park.finance.cash / 100, taken, coaster_riders, coaster_text, bot.actions_taken, park.guests.arrivals_this_month])
	for line: String in bot.notes:
		print("note: " + line)
	for key: String in bot.failure_counts:
		print("failed x%d: %s" % [bot.failure_counts[key], key])
	for line: String in watch.problems:
		print("watch: " + line)
	quit(0)
