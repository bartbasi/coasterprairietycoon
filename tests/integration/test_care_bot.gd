# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The careful bot (tools/bot/care_bot.gd) plays the sandbox for four game
## months with the soak's daily checks, and a park it built is saved, loaded
## and hashed. A second run of the same seed gives the same hash. The long
## versions are tools/soak/soak_run.gd with --care.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const CareBot: GDScript = preload("res://tools/bot/care_bot.gd")
const SoakWatch: GDScript = preload("res://tools/soak/soak_watch.gd")

const SLOT: String = "qa_care_test"


func before_each() -> void:
	SaveStore.use_dev_folder("qa_care_test")


func after_each() -> void:
	SaveStore.delete_park(SLOT)


func _play(seed_value: int, months: int) -> Dictionary:
	var park: Park = ParkSetup.new_park(seed_value, "sandbox_meadow")
	var bot: RefCounted = CareBot.new()
	bot.park_seed = seed_value
	var watch: RefCounted = SoakWatch.new()
	bot.day_hook = func(p: Park) -> void: watch.sample(p)
	bot.run(park, months * SimClock.TICKS_PER_MONTH)
	return {"park": park, "bot": bot, "watch": watch}


func test_the_careful_bot_keeps_a_clean_park() -> void:
	var made: Dictionary = _play(5, 4)
	var park: Park = made["park"]
	var watch: RefCounted = made["watch"]
	var lines: PackedStringArray = PackedStringArray()
	for p: Dictionary in watch.problems:
		lines.append("[%s] tick %d %s: %s" % [p["kind"], int(p["tick"]), p["ids"], p["text"]])
	assert_true(lines.is_empty(), "%d problems: %s" % [lines.size(), " | ".join(lines)])
	assert_true(park.finance.ledger_matches(), "cash equals the ledger")
	assert_true(park.rides.ids.size() >= 4, "the bot has built rides: %d" % park.rides.ids.size())
	assert_true(park.staff.count_of("handyman") >= 1 and park.staff.count_of("mechanic") >= 1, "a handyman and a mechanic")
	assert_true(park.stalls.ids.size() >= 3, "stalls: %d" % park.stalls.ids.size())
	var beside: int = 0
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				for n: PathNode in park.world.paths.nodes_at(s.tile + Vector2i(dx, dy)):
					if n.items.has("bench") or n.items.has("litter_bin"):
						beside += 1
	assert_true(beside >= 1, "a bench or a bin stands beside a stall")
	# Save, load, same hash.
	assert_eq(SaveStore.save_park(park, SLOT), "", "the park saves")
	var loaded: Park = SaveStore.load_park(SLOT, ParkSetup.library())
	assert_not_null(loaded, "the park loads")
	if loaded != null:
		assert_eq(SaveStore.state_hash(loaded), SaveStore.state_hash(park), "the loaded park hashes like the one in play")


func test_the_careful_bot_is_deterministic() -> void:
	var a: Dictionary = _play(6, 2)
	var b: Dictionary = _play(6, 2)
	assert_eq(SaveStore.state_hash(a["park"]), SaveStore.state_hash(b["park"]), "two runs of one seed hash the same")
