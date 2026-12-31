# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The integration tests need the whole slice alive. When a part is still a
## stub, this test fails and names it, and the other integration tests print
## SKIP and stop at once. A green run therefore means the checks really ran.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")


func test_the_slice_is_alive() -> void:
	var park: Park = ParkSetup.new_park(1)
	var missing: PackedStringArray = ParkSetup.problems(park)
	for line: String in missing:
		fail("not built yet: " + line)
	for line: String in ParkSetup.loader_errors():
		fail("definition loader: " + line)


func test_the_coaster_commands_are_alive() -> void:
	var park: Park = ParkSetup.new_park(1)
	if not ParkSetup.track_alive(park):
		fail("not built yet: TrackArea has no check and apply, so no coaster can be built")
