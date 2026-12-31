# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The face of every guest thought. The simulation's own good or bad is kept
## for every thought that changes happiness or carries the bad mark. A
## thought that changes nothing gets its face from UiThoughtMood, and a
## glad one never shows a flat or sad face.


func test_every_thought_has_a_face_that_agrees_with_the_simulation() -> void:
	var ids: Array = Thoughts.TABLE.keys()
	ids.sort()
	assert_true(ids.size() >= 60, "the table was read")
	for id: String in ids:
		var face: int = UiThoughtMood.of(id)
		assert_true(face >= -1 and face <= 1, "%s has a face" % id)
		var row: Array = Thoughts.TABLE[id]
		if bool(row[2]):
			assert_eq(face, -1, "%s carries the bad mark" % id)
		elif int(row[1]) > 0:
			assert_eq(face, 1, "%s lifts happiness" % id)
		elif int(row[1]) < 0:
			assert_eq(face, -1, "%s lowers happiness" % id)
		if Thoughts.mood(id) != 0:
			assert_eq(face, Thoughts.mood(id), "%s keeps the simulation's mood" % id)


func test_the_glad_and_sour_lists_name_real_thoughts_with_no_effect() -> void:
	for id: String in UiThoughtMood.GLAD:
		assert_true(Thoughts.exists(id), "%s is in the table" % id)
		assert_eq(Thoughts.mood(id), 0, "%s changes nothing, so it needs the list" % id)
		assert_eq(UiThoughtMood.of(id), 1)
	for id: String in UiThoughtMood.SOUR:
		assert_true(Thoughts.exists(id), "%s is in the table" % id)
		assert_eq(Thoughts.mood(id), 0, "%s changes nothing, so it needs the list" % id)
		assert_eq(UiThoughtMood.of(id), -1)
		assert_false(UiThoughtMood.GLAD.has(id), "%s is not on both lists" % id)


func test_enjoyed_and_amazing_are_happy_thoughts() -> void:
	assert_eq(UiThoughtMood.of("T01"), 1, "was amazing")
	assert_eq(UiThoughtMood.of("T02"), 1, "I enjoyed")
	assert_eq(UiThoughtMood.icon(UiThoughtMood.of("T02")), &"smile")


func test_plain_needs_stay_flat_and_unknown_ids_are_flat() -> void:
	assert_eq(UiThoughtMood.of("T17"), 0, "I'm hungry")
	assert_eq(UiThoughtMood.of("T19"), 0, "I'm thirsty")
	assert_eq(UiThoughtMood.of("nope"), 0)
	assert_eq(UiThoughtMood.icon(0), &"flat_face")
	assert_eq(UiThoughtMood.icon(-1), &"frown")
