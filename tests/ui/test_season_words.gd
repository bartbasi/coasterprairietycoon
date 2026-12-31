# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The words that say why fewer guests come: the season factor worked out for any month
## equals the simulation's own, the percent in the words is what the sim's factors give,
## and a month that is not quiet says nothing.

var _defs: DefLibrary


func before_each() -> void:
	if _defs == null:
		_defs = DefLoader.new().load_all()


func _park(climate: String, start_month: int) -> Park:
	var park: Park = Park.new(_defs, 5)
	park.scenario.start(park, _defs.scenarios.get("s02_brookside_commons"))
	park.weather.climate = climate
	park.clock.start_month = start_month
	return park


func test_the_sims_season_factor_for_a_month_is_the_one_the_words_use_for_every_climate() -> void:
	for climate: String in Weather.CLIMATES:
		for month: int in 12:
			var park: Park = _park(climate, month)
			assert_eq(Weather.season_factor(climate, month), park.weather.f_season(park), "%s month %d" % [climate, month])
	assert_eq(Weather.season_factor("", 3), 1000)


func test_a_quiet_month_says_how_many_fewer_come_from_the_factors() -> void:
	for climate: String in Weather.CLIMATES:
		for month: int in 12:
			var park: Park = _park(climate, month)
			var avg: int = UiSeasonWords.usual(climate)
			var share: int = park.weather.f_season(park) * 1000 / avg
			var line: String = UiSeasonWords.season_line(park)
			if share <= UiSeasonWords.QUIET_BELOW:
				var pct: int = int(round(float(1000 - share) / 50.0)) * 5
				assert_true(line.contains("about %d%% fewer" % pct), "%s %d: %s" % [climate, month, line])
				assert_true(line.contains(UiSeasonWords.SEASON_NAMES[Weather.season_of(month)]), line)
				# The month named as the way back really is back to usual.
				if line.contains("back by"):
					var named: String = line.get_slice("back by ", 1).trim_suffix(".")
					var index: int = UiKit.MONTHS_LONG.find(named)
					assert_true(index >= 0, line)
					assert_true(Weather.season_factor(climate, index) * 1000 / avg >= UiSeasonWords.BACK_FROM, line)
			elif share >= UiSeasonWords.BUSY_ABOVE:
				assert_true(line.contains("more guests come"), line)
			else:
				assert_eq(line, "", "%s %d is about usual" % [climate, month])


func test_a_park_without_weather_says_nothing() -> void:
	var park: Park = _park("", 0)
	assert_eq(UiSeasonWords.season_line(park), "")
	assert_eq(UiSeasonWords.weather_line(park), "")


func test_the_weather_line_names_its_causes_and_the_percent_of_the_sim() -> void:
	var park: Park = _park("temperate", 0)
	park.weather.kind = Weather.Kind.HEAVY_RAIN
	park.weather.temperature = 10
	var line: String = UiSeasonWords.weather_line(park)
	assert_true(line.contains("Heavy rain"), line)
	assert_true(line.contains("about 65% fewer"), line)
	park.weather.kind = Weather.Kind.SUNNY
	park.weather.temperature = 3
	line = UiSeasonWords.weather_line(park)
	assert_true(line.begins_with("Cold") and line.contains("about 20% fewer") and not line.contains("Sunny"), line)
	park.weather.temperature = 18
	assert_eq(UiSeasonWords.weather_line(park), "")


func test_the_arrivals_line_names_last_month_first_and_the_count_so_far_after() -> void:
	var park: Park = _park("temperate", 0)
	var page: UiGraphPage = UiGraphPage.new(park)
	park.guests.arrivals_this_month = 12
	var words: String = page.now_words()
	assert_false(words.contains("so far"), "the guests series no longer carries the gate numbers: " + words)
	page.series_id = "arrived"
	words = page._so_far_words(PackedInt64Array([170, 130]), 12, false)
	assert_eq(words, "Last month 130 guests came, 40 fewer than the month before. This month so far: 12.")
	words = page._so_far_words(PackedInt64Array([130]), 0, false)
	assert_eq(words, "Last month 130 guests came. This month so far: 0.")
	words = page._so_far_words(PackedInt64Array(), 5, false)
	assert_eq(words, "This month so far: 5 guests.")
	page.free()


func test_a_held_warning_says_what_it_costs_and_how_it_ends_from_the_sims_numbers() -> void:
	var park: Park = _park("temperate", 5)
	park.rating.live = true
	park.rating.awards = [{"id": "litter_warning", "year": 1}]
	assert_eq(park.rating.f_awards(), 900)
	var words: String = UiSeasonWords.award_effect(park, "litter_warning")
	assert_true(words.contains("about 10% fewer"), words)
	assert_true(words.contains("0.10"), words)
	# The year so far: 200 days at 0.18 dirt for each path piece.
	park.rating.year_days = 200
	park.rating.year_dirt = 200 * 180
	words = UiSeasonWords.award_effect(park, "litter_warning")
	assert_true(words.contains("So far this year: 0.18"), words)
	# And the rule the words name is the sim's: over 100 thousandths earns the warning.
	assert_true(park.rating.judge(park).has("litter_warning"), "0.18 earns the warning")
	park.rating.year_dirt = 200 * 100
	assert_false(park.rating.judge(park).has("litter_warning"), "0.10 does not")
	park.rating.awards = [{"id": "sparkling_paths", "year": 1}]
	assert_eq(park.rating.f_awards(), 1100)
	assert_true(UiSeasonWords.award_effect(park, "sparkling_paths").contains("about 10% more"))


func test_the_rating_page_names_dirt_only_when_it_costs_points() -> void:
	var park: Park = _park("temperate", 5)
	var index: int = ParkRating.PARTS.find("cleanliness")
	park.rating.parts[index] = 150
	assert_eq(UiSeasonWords.dirt_line(park), "")
	park.rating.parts[index] = 140
	assert_eq(UiSeasonWords.dirt_line(park), "")
	park.rating.parts[index] = 60
	var line: String = UiSeasonWords.dirt_line(park)
	assert_true(line.contains("90 points") and line.contains("0.60"), line)


func test_the_quiet_line_is_the_short_sentence_and_only_for_a_quiet_month() -> void:
	for climate: String in Weather.CLIMATES:
		for month: int in 12:
			var park: Park = _park(climate, month)
			var share: int = Weather.season_factor(climate, month) * 1000 / UiSeasonWords.usual(climate)
			var line: String = UiSeasonWords.quiet_line(park, month)
			if share <= UiSeasonWords.QUIET_BELOW:
				assert_true(line.begins_with(UiSeasonWords.SEASON_NAMES[Weather.season_of(month)] + ": about "), line)
				assert_true(line.ends_with("guests come than in a usual month."), line)
				assert_false(line.contains("back by"), "no second sentence: " + line)
			else:
				assert_eq(line, "", "%s %d is not quiet" % [climate, month])
	assert_eq(UiSeasonWords.quiet_line(_park("", 0), 0), "")
