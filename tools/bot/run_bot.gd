# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Runs the autopilot on the slice and prints what it did.
##
##   timeout 600 godot --headless --path . --script res://tools/bot/run_bot.gd -- --months=10 --seed=1
##
## Exit code 0: it ran to the end. 2: a part of the game is missing, the
## missing parts are printed. 1: the checks found a problem.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const ParkWatch: GDScript = preload("res://tools/bot/park_watch.gd")


func _init() -> void:
	var months: int = 10
	var seed_value: int = 1
	var scenario: String = ParkSetup.SLICE
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--months="):
			months = clampi(int(arg.get_slice("=", 1)), 1, 1200)
		elif arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=", 1))
		elif arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
	quit(_run(months, seed_value, scenario))


func _run(months: int, seed_value: int, scenario: String) -> int:
	var park: Park = ParkSetup.new_park(seed_value, scenario)
	var missing: PackedStringArray = ParkSetup.problems(park)
	if not missing.is_empty():
		print("Parts missing, the bot cannot play yet:")
		for line: String in missing:
			print("  - " + line)
		return 2
	var bot: RefCounted = Autopilot.new()
	var watch: RefCounted = ParkWatch.new()
	bot.day_hook = func(p: Park) -> void: watch.sample(p)
	var started: int = Time.get_ticks_msec()
	bot.run(park, months * SimClock.TICKS_PER_MONTH)
	print("Ran %d months in %.1f s. %s" % [months, float(Time.get_ticks_msec() - started) / 1000.0, ParkSetup.line(park)])
	for line: String in bot.notes:
		print("note: " + line)
	for line: String in bot.report_lines():
		print(line)
	var failure_keys: Array = bot.failure_counts.keys()
	failure_keys.sort()
	for key: String in failure_keys:
		print("failed command %s x%d" % [key, bot.failure_counts[key]])
	for failure: Dictionary in bot.failures.slice(0, 12):
		print("first failures: tick %d %s %s %s" % [failure["tick"], failure["type"], failure["error"], str(failure["data"])])
	for line: String in watch.problems:
		print("PROBLEM " + line)
	print("scenario outcome: %d (0 playing, 1 won, 2 lost)" % int(park.scenario.outcome))
	return 0 if watch.ok() else 1
