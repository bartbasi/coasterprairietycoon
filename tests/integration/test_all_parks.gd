# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The short soak: the all-parks bot (tools/bot/play_bot.gd) plays three
## different parks for three game months each, and the daily checks of the
## soak (tools/soak/soak_watch.gd) must find nothing: the money books balance,
## no guest or staff member stuck, no ride that never empties, no NaN, counts
## inside their limits. Then a park is saved, loaded and played on beside the
## original. The long runs are tools/soak/soak_run.gd.
##
## The three parks: a plain one (Brookside Commons), one that starts with rides
## and staff and a rescue goal (Old Gristmill Fair), and one with night,
## gardens, vandalism and a VIP visit (Sunken Garden Works). The whole file
## takes under a minute on the dev machine.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const PlayBot: GDScript = preload("res://tools/bot/play_bot.gd")
const SoakWatch: GDScript = preload("res://tools/soak/soak_watch.gd")

const MONTHS: int = 3
const SLOT: String = "qa_all_parks_test"


func before_each() -> void:
	SaveStore.use_dev_folder("qa_all_parks_test")


func after_each() -> void:
	SaveStore.delete_park(SLOT)


func _play(scenario: String, seed_value: int, months: int) -> Dictionary:
	var park: Park = ParkSetup.new_park(seed_value, scenario)
	var bot: RefCounted = PlayBot.new()
	bot.park_seed = seed_value
	var watch: RefCounted = SoakWatch.new()
	bot.day_hook = func(p: Park) -> void: watch.sample(p)
	bot.run(park, months * SimClock.TICKS_PER_MONTH)
	return {"park": park, "bot": bot, "watch": watch}


func _check(scenario: String, seed_value: int) -> Dictionary:
	var made: Dictionary = _play(scenario, seed_value, MONTHS)
	var park: Park = made["park"]
	var bot: RefCounted = made["bot"]
	var watch: RefCounted = made["watch"]
	assert_eq(park.scenario.start_errors, PackedStringArray(), scenario + ": the scenario loaded without complaints")
	var lines: PackedStringArray = PackedStringArray()
	for p: Dictionary in watch.problems:
		lines.append("[%s] tick %d %s: %s" % [p["kind"], int(p["tick"]), p["ids"], p["text"]])
	assert_true(lines.is_empty(), "%s seed %d: %d problems. Repeat: godot --headless --path . --script res://tools/soak/soak_run.gd -- --scenario=%s --seed=%d --months=%d. %s" % [
		scenario, seed_value, lines.size(), scenario, seed_value, MONTHS, " | ".join(lines)])
	assert_true(park.finance.ledger_matches(), scenario + ": cash equals the ledger")
	assert_true(park.rides.ids.size() >= 1, scenario + ": the bot has a ride")
	assert_true(park.stalls.ids.size() >= 2, scenario + ": the bot has stalls")
	assert_true(park.staff.ids.size() >= 1, scenario + ": the bot hired staff")
	assert_true(park.guests.in_park > 0 or watch.best_guests > 0, scenario + ": guests came")
	var worked: int = bot.ok_counts.size()
	assert_true(worked >= 8, "%s: the bot used %d kinds of command" % [scenario, worked])
	print("  %s: %d guests, %d rides, %d stalls, %d staff, %d kinds of command, cash %d" % [
		scenario, park.guests.in_park, park.rides.ids.size(), park.stalls.ids.size(), park.staff.ids.size(), worked, park.finance.cash])
	return made


func test_a_plain_park() -> void:
	_check("s02_brookside_commons", 1)


func test_a_park_that_starts_built() -> void:
	_check("s05_old_gristmill_fair", 2)


func test_a_night_park_with_gardens_and_vandals() -> void:
	_check("s14_sunken_garden_works", 3)


## The same seed and the same bot give the same park, and a different seed
## gives a different one.
func test_the_bot_is_deterministic() -> void:
	var a: Dictionary = _play("s02_brookside_commons", 4, 1)
	var b: Dictionary = _play("s02_brookside_commons", 4, 1)
	var c: Dictionary = _play("s02_brookside_commons", 5, 1)
	var hash_a: String = SaveStore.state_hash(a["park"])
	assert_eq(SaveStore.state_hash(b["park"]), hash_a, "same seed, same park")
	assert_ne(SaveStore.state_hash(c["park"]), hash_a, "another seed, another park")


## A bot that is handed a loaded park goes on like the one that never stopped.
func test_a_saved_park_goes_on_like_the_unbroken_one() -> void:
	var made: Dictionary = _play("s05_old_gristmill_fair", 6, 2)
	var park: Park = made["park"]
	assert_eq(SaveStore.save_park(park, SLOT), "", "saved")
	var loaded: Park = SaveStore.load_park(SLOT, ParkSetup.library())
	assert_not_null(loaded, "loaded: " + SaveStore.last_error)
	if loaded == null:
		return
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(park), "the same right after the load")
	var bot_a: RefCounted = PlayBot.new()
	bot_a.park_seed = 6
	var bot_b: RefCounted = PlayBot.new()
	bot_b.park_seed = 6
	bot_a.run(park, 3 * SimClock.TICKS_PER_DAY)
	bot_b.run(loaded, 3 * SimClock.TICKS_PER_DAY)
	assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(park), "the same three game days on")
