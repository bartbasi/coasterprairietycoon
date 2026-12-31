# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The campaign bot (tools/bot/goal_bot.gd) plays for the goal on the goal
## page: a guest count it wins early, a loan park whose books stay straight, and
## one run twice for the hash.
## The long runs over all 20 parks are tools/soak/campaign_run.gd.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const GoalBot: GDScript = preload("res://tools/bot/goal_bot.gd")


func _play(scenario: String, seed_value: int, months: int) -> Park:
	var park: Park = ParkSetup.new_park(seed_value, scenario)
	var bot: RefCounted = GoalBot.new()
	bot.park_seed = seed_value
	bot.run(park, months * SimClock.TICKS_PER_MONTH)
	return park


func test_a_loan_park_keeps_the_books_straight() -> void:
	# The goals of the loan parks are being reshaped, so this checks the books, not the win.
	var park: Park = _play("s06_saltmarsh_flats", 1, 3)
	assert_true(park.finance.ledger_matches(), "cash equals the ledger")
	assert_true(park.finance.cash >= 0, "the bot does not run out of cash: %d" % park.finance.cash)
	assert_true(park.rides.ids.size() >= 3, "the bot built rides: %d" % park.rides.ids.size())


func test_the_first_park_is_won_in_a_few_months() -> void:
	var park: Park = _play("clover_meadow_slice", 1, 5)
	assert_eq(int(park.scenario.outcome), int(ScenarioState.Outcome.WON), "Clover Meadow is won: %d guests, %d rides" % [park.guests.in_park, park.rides.ids.size()])


func test_the_campaign_bot_is_deterministic() -> void:
	var a: Park = _play("s03_pinecone_hollow", 2, 2)
	var b: Park = _play("s03_pinecone_hollow", 2, 2)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b), "two runs of one seed hash the same")
