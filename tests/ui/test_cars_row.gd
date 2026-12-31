# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Cars row of the Look page, the names of the train looks, and the words
## for an exit path that only touches a queue.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func test_every_train_look_in_the_data_has_a_name() -> void:
	var dir: DirAccess = DirAccess.open("res://data/coasters")
	assert_not_null(dir)
	var seen: int = 0
	for file: String in dir.get_files():
		if not file.ends_with(".json"):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/coasters/%s" % file))
		if not (parsed is Dictionary):
			continue
		for id: Variant in (parsed as Dictionary).get("train_styles", []):
			seen += 1
			assert_true(UiCarNames.NAMES.has(str(id)), "%s in %s has a name" % [id, file])
	assert_true(seen > 0, "some coaster lists train looks")


func test_names_are_short_and_plain() -> void:
	for id: String in UiCarNames.NAMES:
		var words: String = UiCarNames.NAMES[id]
		assert_true(words.length() >= 3 and words.length() <= 14, "%s: %s" % [id, words])
		assert_false(words.contains("—"), words)
	assert_eq(UiCarNames.name_of("something_new"), "Something New")


func test_a_flat_ride_has_no_cars_row() -> void:
	var park: Park = Fx.park(64)
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 20, 20, 0))
	var row: UiCarsRow = UiCarsRow.new(park, int(made.data.get("id", 0)))
	assert_false(row.shown(), "no choice, no row")
	row.free()


func test_the_queue_only_warning_says_what_to_do() -> void:
	assert_eq(UiText.QUEUE_ONLY, "This path only touches the queue. Guests can't walk through a line.")
