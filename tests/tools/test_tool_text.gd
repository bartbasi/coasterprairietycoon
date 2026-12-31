# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## ToolText's refusals name what is in the way, never the thing being built.


func test_a_track_piece_blocked_by_a_path_names_the_path_not_the_piece() -> void:
	var park: Park = Park.new(DefLibrary.new(), 3)
	park.world.setup(16, 16, 4)
	var r: CommandResult = CommandResult.failure("blocked", {"name": "Flat to gentle up, long", "blocker": {"kind": World.EL_PATH, "id": 0, "from": 12}})
	assert_eq(ToolText.reason(park, r), "Blocked by a path at 12 m.")


func test_a_blocker_with_its_own_name_keeps_it() -> void:
	var park: Park = Park.new(DefLibrary.new(), 3)
	park.world.setup(16, 16, 4)
	var r: CommandResult = CommandResult.failure("blocked", {"name": "Straight", "blocker": {"kind": World.EL_SCENERY, "id": 1, "from": 4, "name": "an oak tree"}})
	assert_eq(ToolText.reason(park, r), "Blocked by an oak tree at 4 m.")


func test_a_check_that_clears_trees_says_how_many() -> void:
	var r: CommandResult = CommandResult.success(500, 0, {"trees": 3, "trees_refund": 0, "clear": [4, 9, 12]})
	assert_eq(ToolText.clears(r), "Clears 3 trees.")
	r.data["trees"] = 1
	assert_eq(ToolText.clears(r), "Clears 1 tree.")
	assert_eq(ToolText.clears(CommandResult.success(500, 0, {})), "")
	assert_eq(ToolText.clears(CommandResult.failure("blocked", {"trees": 3})), "")


## Walls on tile edges (DESIGN 18.1): each refusal says what to do, in the
## same words the panels use (UiText.PROBLEMS).
func test_wall_refusals_say_what_to_do() -> void:
	var park: Park = Park.new(DefLibrary.new(), 3)
	park.world.setup(16, 16, 4)
	var cases: Dictionary = {
		"full": "This edge is already built as high as it goes.",
		"no_support": "This piece needs another one under it. Build the lower piece first.",
		"holds_up": "Something is built on top of this. Take the top piece down first.",
	}
	for code: String in cases:
		assert_eq(ToolText.reason(park, CommandResult.failure(code, {"tile": Vector2i(2, 2), "edge": 1, "level": 3})), cases[code], code)
	assert_eq(ToolText.reason(park, CommandResult.failure("not_edge", {"def": "statue_plain"})), "Only walls and fences go on a tile's edge.")
	assert_eq(ToolText.reason(park, CommandResult.failure("not_edge", {"tile": [0, 3]})), "Put the arrival point on a road tile at the edge of the map.")


## Every refusal code the simulation sends has its own words, never only the
## catch all "Can't do that here.".
func test_every_simulation_code_has_its_own_words() -> void:
	var park: Park = Park.new(DefLibrary.new(), 3)
	park.world.setup(16, 16, 4)
	var codes: PackedStringArray = PackedStringArray()
	var found: RegEx = RegEx.create_from_string("failure\\(\"([a-z_]+)\"")
	var dirs: Array[String] = ["res://src/sim"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub: String in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(sub))
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			for m: RegExMatch in found.search_all(FileAccess.get_file_as_string(dir.path_join(file))):
				if not codes.has(m.get_string(1)):
					codes.append(m.get_string(1))
	assert_true(codes.size() > 30, "found the codes: %d" % codes.size())
	for code: String in codes:
		var words: String = ToolText.reason(park, CommandResult.failure(code))
		assert_ne(words, "Can't do that here.", code)
		assert_false(words.is_empty(), code)


## A wall in the way, by what it is in the way of, and roofs on walls
## (DESIGN 18.1a, 18.1b).
func test_wall_and_roof_refusals_say_what_is_in_the_way() -> void:
	var park: Park = Park.new(DefLibrary.new(), 3)
	park.world.setup(16, 16, 4)
	var wall: Dictionary = {"kind": World.EL_SCENERY, "id": 1, "name": "a brick wall"}
	var r: CommandResult = CommandResult.failure("wall", {"tile": Vector2i(2, 2), "edge": 1, "level": 0, "blocker": wall, "bad": [Vector2i(2, 2)]})
	assert_eq(ToolText.reason(park, r), "A wall stands on this ground. Take the wall down before you change the ground.")
	r = CommandResult.failure("wall", {"tile": Vector2i(2, 2), "edge": 1, "level": 0, "blocker": wall})
	assert_eq(ToolText.reason(park, r), "Water can't rise onto a tile with a wall. Take the wall down first.")
	r = CommandResult.failure("wall", {"tile": Vector2i(2, 2), "blocker": wall})
	assert_eq(ToolText.reason(park, r), "A brick wall is in the way. Take the wall down first.")
	r = CommandResult.failure("wall", {"tile": Vector2i(2, 2), "blocker": wall, "why": "counter"})
	assert_eq(ToolText.reason(park, r), "The stall's counter faces a brick wall. Take it down, or turn the stall.")
	r = CommandResult.failure("no_support", {"tile": Vector2i(2, 2), "level": 2})
	assert_eq(ToolText.reason(park, r), "No walls carry a roof here at level 2. A roof needs a wall on both sides of it, along its row or its column, at most 12 tiles apart.")
	r = CommandResult.failure("on_cap", {"tile": Vector2i(2, 2), "edge": 0, "level": 1, "blocker": {"kind": World.EL_SCENERY, "id": 1, "name": "a stone trim"}})
	assert_eq(ToolText.reason(park, r), "Nothing can stand on a stone trim. Take it down first.")
	r = CommandResult.failure("path_link", {"tile": Vector2i(2, 2), "edge": 0, "level": 0, "node": 3})
	assert_eq(ToolText.reason(park, r), "A path goes through here. Use a door.")


func test_a_rollback_inside_a_loop_says_higher_hill_or_smaller_loop() -> void:
	var Fx: GDScript = load("res://tests/track/track_fixtures.gd")
	var park: Park = Fx.park(64, 24)
	var id: int = Fx.start(park, 30, 50, park.world.tile_top(Vector2i(30, 50)), 0)
	assert_true(id > 0)
	var r: Ride = park.rides.ride(id)
	for item: String in ["straight", "straight", "loop_large_r"]:
		var done: CommandResult = park.execute(TrackArea.track_build(id, true, item, ""))
		assert_true(done.ok, "%s: %s" % [item, done.error])
	r.test_fail = "A train rolled back on piece %d." % r.track.segments.size()
	r.track.hazard_segment = r.track.segments.size() - 1
	assert_eq(ToolText.element_fail_advice(r), "Make the hill before the loop higher, or pick a smaller loop.")
	r.track.hazard_segment = 1
	assert_eq(ToolText.element_fail_advice(r), "", "not inside an element: the card keeps its own advice")
	r.test_fail = "The train came in too fast. Add brakes before the station."
	r.track.hazard_segment = r.track.segments.size() - 1
	assert_eq(ToolText.element_fail_advice(r), "")


func test_the_words_for_a_train_too_slow_for_an_element() -> void:
	assert_eq(ToolText.too_slow_words("vertical_loop", 15.0), "The train does not get through the loop. Start about 15 m higher before it.")
	assert_eq(ToolText.too_slow_words("inline_roll", 4.5), "The train does not get through the roll. Start about 4.5 m higher before it.")
	assert_eq(ToolText.too_slow_words("corkscrew", 0.0), "The train does not get through the corkscrew. Start the hill before it higher.")


func test_no_cure_words_for_a_ride_with_no_failed_test() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 3)
	assert_eq(ToolText.cure_words(park, 999), "")
