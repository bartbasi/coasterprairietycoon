# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The line under a ride's price says why the Suggest price and the fair price
## differ, in one sentence.


func test_the_line_names_both_numbers_and_why() -> void:
	assert_eq(UiRidePanel.price_words(460, 521), "Guests like $4.60. Above $5.21 they may refuse.")


func test_a_suggestion_that_is_not_below_the_fair_price_keeps_the_old_line() -> void:
	assert_eq(UiRidePanel.price_words(0, 80), "Fair price $0.80. Guests may refuse above that.")
	assert_eq(UiRidePanel.price_words(500, 500), "Fair price $5.00. Guests may refuse above that.")


func test_the_real_suggestion_is_always_below_the_fair_price() -> void:
	# 90% rounded down to a step: below the fair price whenever it is not zero.
	for fair: int in [30, 99, 100, 250, 521, 1999]:
		var suggested: int = RideMath.suggested(fair, 10)
		var words: String = UiRidePanel.price_words(suggested, fair)
		assert_true(words.contains(UiKit.price(fair)), words)
		assert_true(suggested == 0 or words.begins_with("Guests like "), words)


func test_a_stall_says_the_same_line_when_its_numbers_mean_the_same() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 3)
	park.world.setup(64, 64, 0)
	park.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	park.finance.opening_cash = 100000000
	park.finance.add(park, "L01", 100000000)
	var made: CommandResult = park.execute(RideArea.stall_place("burger_stall", 30, 30, 0))
	assert_true(made.ok, made.error)
	var stall: Stall = park.stalls.stall(int(made.data.get("id", 0)))
	var host: ToolHost = ToolHost.new()
	host.park = park
	var panel: UiStallPanel = UiStallPanel.new(stall.id, park, host)
	var suggested: int = park.stalls.suggested_price(park, stall)
	var fair: int = park.stalls.fair_price(park, stall)
	assert_true(suggested > 0 and suggested < fair, "the stall has a suggestion below the fair price")
	assert_eq(panel._hint.text, "Guests like %s. Above %s they may refuse." % [UiKit.price(suggested), UiKit.price(fair)])
	panel.free()
	host.free()
