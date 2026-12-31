# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The busy park hint (DESIGN 17.2a): when it is due, and its words.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park


func before_each() -> void:
	park = Fx.park(64)
	park.rating.live = true
	park.rating.parts[3] = 100
	_history([620, 560], [200, 210])


func _history(rating: Array, guests: Array) -> void:
	park.history._months["rating"] = PackedInt64Array(rating)
	park.history._months["guests"] = PackedInt64Array(guests)


func test_the_words_are_exactly_the_design() -> void:
	assert_eq(UiFeatureGate.BUSY_PARK_HINT, "Your park is busy, but the rating fell because the paths are dirty. Open Staff and hire another handyman, and put bins along the busy paths.")


func test_it_is_due_when_every_part_holds() -> void:
	assert_true(UiFeatureGate.busy_park_hint_due(park))


func test_a_fall_under_forty_is_not_enough() -> void:
	_history([620, 581], [200, 210])
	assert_false(UiFeatureGate.busy_park_hint_due(park))
	_history([620, 580], [200, 210])
	assert_true(UiFeatureGate.busy_park_hint_due(park), "exactly 40 is enough")


func test_it_needs_a_busy_month_at_least_as_busy_as_the_last() -> void:
	_history([620, 560], [120, 149])
	assert_false(UiFeatureGate.busy_park_hint_due(park), "under 150 guests")
	_history([620, 560], [220, 210])
	assert_false(UiFeatureGate.busy_park_hint_due(park), "fewer guests than last month")
	_history([620, 560], [150, 150])
	assert_true(UiFeatureGate.busy_park_hint_due(park))


func test_clean_paths_do_not_trigger_it() -> void:
	park.rating.parts[3] = 110
	assert_false(UiFeatureGate.busy_park_hint_due(park))
	park.rating.parts[3] = 109
	assert_true(UiFeatureGate.busy_park_hint_due(park))


func test_not_without_a_live_rating_or_enough_months() -> void:
	park.rating.live = false
	assert_false(UiFeatureGate.busy_park_hint_due(park))
	park.rating.live = true
	_history([560], [210])
	assert_false(UiFeatureGate.busy_park_hint_due(park), "one month has nothing to compare")


func test_once_told_a_later_month_does_not_show_it_again() -> void:
	assert_true(UiFeatureGate.busy_park_hint_due(park))
	park.submit(ParkArea.hint_told(UiFeatureGate.BUSY_HINT_ID))
	park.apply_pending()
	assert_true(park.hints_told.has("busy_park"))
	_history([620, 560, 500], [200, 210, 230])
	assert_false(UiFeatureGate.busy_park_hint_due(park), "a later month that meets every condition")
