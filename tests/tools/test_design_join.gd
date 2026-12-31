# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Where a ready made coaster's ghost starts: on a spot that joins when the park
## has one near, cheap to join, and when it may not join the card says so before
## the player pays.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _park(park_id: String) -> Park:
	var park: Park = Park.new(_defs(), 1)
	park.scenario.start(park, _defs().scenario(park_id))
	return park


func _design(park: Park, name: String) -> TrackDesign:
	for row: Dictionary in UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(park, _defs()))):
		if (row["design"] as TrackDesign).name == name:
			return row["design"]
	return null


## Frames until the look for a way has ended.
func _settle(rig: Variant, tool: DesignTool) -> void:
	var frames: int = 0
	while (tool._look_due_ms >= 0 or tool._lk_active) and frames < 60:
		rig.advance(16)
		frames += 1
	assert_true(frames < 60, "the look ends")


## A park, a ghost whose search is sliced (nothing searched yet) and its rig.
func _sliced(park_id: String, name: String) -> Dictionary:
	var park: Park = _park(park_id)
	var d: TrackDesign = _design(park, name)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var w: World = park.world
	var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * UiParkScreen.START_INLAND_TILES
	tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
	host.set_free_view(Rect2(rig.at(tile) - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
	host.start_design(d, true)
	return {"park": park, "design": d, "rig": rig, "host": host, "tool": host.designing}


## Runs the sliced search to its end, a frame at a time, and the look after it.
func _finish_sliced(tool: DesignTool) -> int:
	var frames: int = 0
	while tool.searching and frames < 2000:
		tool.frame(0)
		frames += 1
	tool.finish_look()
	return frames


## The two taps as the opening view gives them: the ghost, then the placing and
## Connect for me. Returns {"tool", "host", "rig", "joined", "total", "place", "dist"}.
func _two_taps(park_id: String, name: String, near_cost: int = DesignTool.NEAR_COST) -> Dictionary:
	var park: Park = _park(park_id)
	var d: TrackDesign = _design(park, name)
	assert_not_null(d, "%s is buildable in %s" % [name, park_id])
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var w: World = park.world
	var tile: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * UiParkScreen.START_INLAND_TILES
	tile = Vector2i(clampi(tile.x, 0, w.width - 1), clampi(tile.y, 0, w.height - 1))
	host.set_free_view(Rect2(rig.at(tile) - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
	var tool: DesignTool = DesignTool.new()
	tool.design = d
	tool.near_cost = near_cost
	host.designing = tool
	host._set_tool(tool)
	tool.finish_look()
	var got: Dictionary = {"cash": park.finance.cash, "park": park, "tool": tool, "host": host, "rig": rig, "joined": false, "total": 0, "place": 0, "info": host.info()}
	var s: Vector2i = tool.station_tile()
	got["dist"] = maxi(absi(s.x - tile.x), absi(s.y - tile.y))
	var cash0: int = park.finance.cash
	var made: CommandResult = park.execute(tool.command())
	host.close_tool()
	if made.ok:
		got["place"] = cash0 - park.finance.cash
		var id: int = int(made.data.get("id", 0))
		var ride: Ride = park.rides.ride(id)
		if not RideLink.problem(park, ride).is_empty():
			host.connect_ride(id)
		got["joined"] = RideLink.problem(park, ride).is_empty()
		got["total"] = cash0 - park.finance.cash
	return got


## Halfmoon Lagoon: Rain Barrel Run first fitted on ground where it does not
## join. A spot that joins is 20 tiles from the view's middle, and the search
## now keeps looking for it when the first fit leaves a gate out.
func test_the_ghost_starts_where_rain_barrel_run_joins_in_halfmoon_lagoon() -> void:
	var got: Dictionary = _two_taps("s17_halfmoon_lagoon", "Rain Barrel Run")
	assert_true(bool(got["joined"]), "one tap on Connect joins it")
	assert_false(bool((got["info"] as Dictionary)["join_unsure"]), "and the card has nothing to warn about")
	(got["rig"] as RefCounted).free_all()


## Lantern Bay: the join of the cheapest coaster costs little when its gates
## face the path (it was $368 on $2,328, 27% of the cash, with the gates facing away).
func test_the_cheapest_coaster_in_lantern_bay_costs_under_a_quarter_of_the_cash() -> void:
	var got: Dictionary = _two_taps("s10_lantern_bay_boardwalk", "Penny Hill")
	assert_true(bool(got["joined"]))
	assert_true(int(got["total"]) * 4 < int(got["cash"]), "all in $%d of $%d" % [int(got["total"]) / 100, int(got["cash"]) / 100])
	assert_true(int(got["total"]) - int(got["place"]) < 20000, "joining costs under $200, not $368")
	assert_true(int(got["dist"]) <= 12, "and the ghost starts near the middle of the opening view: %d tiles" % int(got["dist"]))
	(got["rig"] as RefCounted).free_all()


## A step inside EASY_REACH costs something now, so the ghost starts with its
## gates nearer the path than with the cost at zero.
func test_a_step_to_the_path_costs_something_even_when_it_is_near() -> void:
	assert_true(DesignTool.NEAR_COST > 0)
	var with_cost: Dictionary = _two_taps("s10_lantern_bay_boardwalk", "Penny Hill", DesignTool.NEAR_COST)
	var without: Dictionary = _two_taps("s10_lantern_bay_boardwalk", "Penny Hill", 0)
	assert_true(int(with_cost["total"]) <= int(without["total"]), "never dearer: $%d against $%d" % [int(with_cost["total"]) / 100, int(without["total"]) / 100])
	assert_true((with_cost["tool"] as DesignTool).reach_now() <= (without["tool"] as DesignTool).reach_now(), "the gates are no farther from the path")
	(with_cost["rig"] as RefCounted).free_all()
	(without["rig"] as RefCounted).free_all()


## Twin Ponds: no spot on the ground lets Old Oak Rumbler join (the ground
## beside every spot that fits is too steep for an entrance). The card says so
## before Place, in words, and a coaster that joins has no such sentence.
func test_a_ghost_that_may_not_join_says_so_before_the_player_pays() -> void:
	var got: Dictionary = _two_taps("s08_twin_ponds_estate", "Old Oak Rumbler")
	var info: Dictionary = got["info"]
	assert_true(bool(info["can_confirm"]), "it fits: %s" % str(info["text"]))
	assert_true(bool(info["join_unsure"]))
	assert_true(str(info["text"]).contains("it may not join a path.") or str(info["text"]).contains(DesignTool.NOTE_NO_WAY), str(info["text"]))
	assert_false(str(info["text"]).contains("\u2014") or str(info["text"]).contains("--"))
	(got["rig"] as RefCounted).free_all()
	var fine: Dictionary = _two_taps("s08_twin_ponds_estate", "Penny Hill")
	assert_true(bool(fine["joined"]))
	assert_false(bool((fine["info"] as Dictionary)["join_unsure"]))
	assert_false(str((fine["info"] as Dictionary)["text"]).contains("may not join"))
	assert_true(str((fine["info"] as Dictionary)["text"]).contains("Drag to move it"), "the hint stays where there is no warning")
	(fine["rig"] as RefCounted).free_all()


## A drag to a spot that fits but has no way to a path says so; a drag back to
## the spot the search chose takes the words off.
func test_the_warning_follows_the_ghost_when_it_is_moved() -> void:
	var park: Park = _park("s17_halfmoon_lagoon")
	var d: TrackDesign = _design(park, "Rain Barrel Run")
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(d)
	var tool: DesignTool = host.designing
	var home: Vector2i = tool._tile
	var home_rot: int = tool.rot
	tool.finish_look()
	assert_false(tool.join_unsure, "it starts on a spot that joins")
	# A spot an exhaustive search found that fits and that Connect for me can not join.
	tool.rot = 3
	tool._tile = Vector2i(94, 46) + TrackDesign.turn(d.box.position + d.box.size / 2, 3)
	tool.refresh()
	tool.finish_look()
	assert_true(bool(host.info()["can_confirm"]), str(host.info()["text"]))
	assert_true(tool.join_unsure, "it fits there but may not join")
	assert_true(bool(host.info()["join_unsure"]))
	var text: String = str(host.info()["text"])
	assert_true(text.contains("it may not join a path.") or text.contains(DesignTool.NOTE_NO_WAY), text)
	tool._tile = home
	tool.rot = home_rot
	tool.refresh()
	tool.finish_look()
	assert_false(tool.join_unsure, "back on the first spot the words are gone")
	rig.free_all()


## Raised with Higher, the gate tiles are no longer level with the platform, so the
## game leaves the gates out and the card says so; back on the ground it does not.
## (The look for a way starts from the platform height, platform_z(). Only a gate on
## ground that high would show the difference, and no test builds that ground.)
func test_a_raised_ghost_says_its_gates_are_not_level() -> void:
	var park: Park = _park("s17_halfmoon_lagoon")
	var d: TrackDesign = _design(park, "Rain Barrel Run")
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(d)
	var tool: DesignTool = host.designing
	tool.finish_look()
	assert_false(tool.join_unsure, "on the ground it joins")
	var ground: int = park.world.tile_low(tool.station_tile())
	for i: int in 14:
		tool.move_height(1)
	assert_eq(tool.lift, 14)
	assert_eq(tool.platform_z(), ground + 14)
	tool.finish_look()
	var info: Dictionary = host.info()
	assert_true(bool(info["can_confirm"]), "it still fits up there: %s" % str(info["text"]))
	assert_false((tool._result.data.get("skipped", []) as Array).is_empty(), "gates were left out")
	assert_true(tool.join_unsure, "its gates are not level with a platform 14 m up: %s" % str(info["text"]))
	tool.move_height(-14)
	tool.finish_look()
	assert_false(tool.join_unsure, "back on the ground the words go")
	rig.free_all()


## The paths change while the ghost is open (an undo, a path the game lays): the
## ghost looks again by itself, so the words are for the paths that are there.
func test_the_card_follows_the_paths_when_they_change_under_an_open_ghost() -> void:
	var park: Park = _park("s17_halfmoon_lagoon")
	var d: TrackDesign = _design(park, "Rain Barrel Run")
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(d)
	var tool: DesignTool = host.designing
	var before: int = tool.reach_now()
	assert_true(before >= 0, "there are paths to measure by")
	var taken: int = 0
	var ids: Array = []
	for id: int in park.world.paths.ids:
		ids.append(id)
	for id: int in ids:
		# The public road can't be taken up: the rest goes, one piece at a time.
		if park.execute(WorldArea.path_remove([id])).ok:
			taken += 1
	assert_true(taken > 0, "some paths are taken up")
	assert_eq(tool.reach_now(), before, "until the ghost looks again it still has the old paths")
	tool.frame(0)
	tool.finish_look()
	assert_ne(tool.reach_now(), before, "the paths changed, so the steps to them did")
	# And the card says what the paths now give: the same words as a fresh look.
	var info: Dictionary = host.info()
	var joinable: bool = tool._looks_joinable(park)
	assert_eq(tool.join_unsure, not joinable, "the warning follows the paths")
	assert_eq(bool(info["join_unsure"]), tool.join_unsure)
	assert_eq(str(info["text"]).contains(DesignTool.NOTE_NO_WAY), not joinable, str(info["text"]))
	rig.free_all()


## A drag moves the ghost tile after tile and each tile costs a full check, so the
## look for a way waits: the old hint stays while the finger moves, the words
## come once the ghost rests 150 ms or the finger lifts, and no tile ever carries
## the words of another.
func test_a_drag_looks_for_a_way_only_when_the_ghost_rests() -> void:
	var park: Park = _park("s17_halfmoon_lagoon")
	var d: TrackDesign = _design(park, "Rain Barrel Run")
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(d)
	var tool: DesignTool = host.designing
	var home: Vector2i = tool._tile
	var home_rot: int = tool.rot
	# A spot that fits and may not join (see the test above).
	tool.rot = 3
	var spot: Vector2i = Vector2i(94, 46) + TrackDesign.turn(d.box.position + d.box.size / 2, 3)
	tool.drag_start(rig.at(spot))
	assert_eq(tool._tile, spot)
	var info: Dictionary = host.info()
	assert_true(bool(info["can_confirm"]), str(info["text"]))
	assert_false(tool.join_unsure, "the look waits while the finger moves")
	# The hint on moving it is only for a ghost that was not touched yet.
	assert_false(str(info["text"]).contains("Drag to move it"), "the hint goes with the first drag: %s" % str(info["text"]))
	assert_false(str(info["text"]).contains("  "), "no double space: %s" % str(info["text"]))
	rig.advance(100)
	assert_false(tool.join_unsure, "100 ms is not rest yet")
	rig.advance(60)
	_settle(rig, tool)
	assert_true(tool.join_unsure, "rested 160 ms: the look ran")
	assert_true(str(host.info()["text"]).contains("may not join") or str(host.info()["text"]).contains("No way"), str(host.info()["text"]))
	# Moving on takes the words off at once; they never belong to the next tile.
	tool.rot = home_rot
	tool.drag_move(rig.at(home))
	assert_eq(tool._tile, home)
	assert_false(tool.join_unsure, "the next tile has no words of the last one")
	assert_false(str(host.info()["text"]).contains("may not join"))
	# Lifting the finger looks at once.
	tool.rot = 3
	tool.drag_move(rig.at(spot))
	assert_false(tool.join_unsure)
	tool.drag_end(rig.at(spot))
	assert_false(tool.join_unsure, "finger up: the look starts in the next frame, not in this one")
	_settle(rig, tool)
	assert_true(tool.join_unsure, "finger up: the look ran")
	rig.free_all()


## The words follow the gate and the reason it is left out: steep ground, or
## something in the way, by the entrance, the exit or both.
func test_the_words_for_gates_left_out_name_the_gate_and_the_reason() -> void:
	var steep_in: Dictionary = {"which": "entrance", "station": 0, "tile": [1, 1], "error": "not_level"}
	var steep_out: Dictionary = {"which": "exit", "station": 0, "tile": [2, 1], "error": "not_level"}
	var blocked_out: Dictionary = {"which": "exit", "station": 0, "tile": [2, 1], "error": "blocked"}
	assert_eq(DesignTool.left_out_words([steep_in]), "Steep ground by its entrance: it may not join a path.")
	assert_eq(DesignTool.left_out_words([steep_out]), "Steep ground by its exit: it may not join a path.")
	assert_eq(DesignTool.left_out_words([blocked_out]), "Something blocks its exit: it may not join a path.")
	assert_eq(DesignTool.left_out_words([steep_in, steep_out]), "Steep ground by its gates: it may not join a path.")
	assert_eq(DesignTool.left_out_words([steep_in, blocked_out]), "Something blocks its gates: it may not join a path.")
	# The sim's own reasons: a wall on the front edge, another ride's queue in front.
	var wall_in: Dictionary = {"which": "entrance", "station": 0, "tile": [1, 1], "error": "wall"}
	var wall_out: Dictionary = {"which": "exit", "station": 0, "tile": [2, 1], "error": "wall"}
	var queue_in: Dictionary = {"which": "entrance", "station": 0, "tile": [1, 1], "error": "other_queue"}
	assert_eq(DesignTool.left_out_words([wall_in]), "A wall blocks its entrance: it may not join a path.")
	assert_eq(DesignTool.left_out_words([wall_in, wall_out]), "A wall blocks its gates: it may not join a path.")
	assert_eq(DesignTool.left_out_words([queue_in]), "Another queue blocks its entrance: it may not join a path.")
	assert_eq(DesignTool.left_out_words([wall_in, steep_out]), "Something blocks its gates: it may not join a path.")
	for words: String in [DesignTool.left_out_words([wall_in, wall_out]), DesignTool.left_out_words([queue_in])]:
		assert_true(words.length() <= 60, "with the price sentence it must stay three lines on the Fold: %s" % words)
	for words: String in [DesignTool.left_out_words([steep_in]), DesignTool.left_out_words([blocked_out])]:
		assert_true(words.length() <= 56, "short enough for three lines on the Fold: %s" % words)
		assert_false(words.contains("\u2014") or words.contains("--"))


## Place with a look still waiting (the finger just left a drag with no frame
## since): the look runs first and a warning stops the placing, so the player
## sees it before paying. A second tap places.
func test_place_with_a_look_waiting_shows_the_warning_before_it_pays() -> void:
	var park: Park = _park("s17_halfmoon_lagoon")
	var d: TrackDesign = _design(park, "Rain Barrel Run")
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(d)
	var tool: DesignTool = host.designing
	tool.rot = 3
	var spot: Vector2i = Vector2i(94, 46) + TrackDesign.turn(d.box.position + d.box.size / 2, 3)
	tool.drag_start(rig.at(spot))
	assert_false(tool.join_unsure, "the look is waiting")
	var cash: int = park.finance.cash
	tool.confirm()
	assert_true(tool.join_unsure, "the look ran first")
	assert_eq(tool.placed_id, 0, "and nothing was placed")
	assert_eq(park.finance.cash, cash, "nothing was paid")
	tool.confirm()
	assert_true(tool.placed_id != 0, "the second tap places it")
	rig.free_all()


## A tap on the map while the search runs says where the ghost goes: the search is
## dropped at once, with no more checks, and the ghost stands on the tapped tile
## at the turn and height it began with, whatever the search had got to.
func test_a_tap_during_the_search_drops_it_and_puts_the_ghost_there() -> void:
	var spot: Vector2i = Vector2i(60, 40)
	var landed: Array[Vector3i] = []
	for frames: int in [1, 5]:
		var got: Dictionary = _sliced("s17_halfmoon_lagoon", "Rain Barrel Run")
		var tool: DesignTool = got["tool"]
		var rig: Variant = got["rig"]
		var base_rot: int = tool.rot
		for i: int in frames:
			tool.frame(0)
		assert_true(tool.searching, "still searching")
		var checks: int = int(tool.search_stats["checks"])
		# The look for the nearest spot after a refused tap has its own test.
		tool.near_search = false
		tool.tap(rig.at(spot))
		assert_false(tool.searching, "the tap dropped it")
		assert_eq(int(tool.search_stats["checks"]), checks, "and no check ran for the tap but its own")
		assert_eq(tool._tile, spot)
		assert_eq(tool.rot, base_rot, "at the turn it began with")
		assert_eq(tool.lift, 0)
		assert_true(tool._result != null, "the spot was checked")
		landed.append(Vector3i(tool._tile.x, tool._tile.y, tool.rot))
		(rig as RefCounted).free_all()
	assert_eq(landed[0], landed[1], "the same tile and turn at any progress of the search")


## A tap off the map changes nothing: the search goes on.
func test_a_tap_off_the_map_leaves_the_search_running() -> void:
	var got: Dictionary = _sliced("s17_halfmoon_lagoon", "Rain Barrel Run")
	var tool: DesignTool = got["tool"]
	var rig: Variant = got["rig"]
	tool.frame(0)
	tool.tap(rig.at(Vector2i(-5, -5)))
	assert_true(tool.searching)
	(rig as RefCounted).free_all()


## Turn and Higher during the search are held and applied once it ends: the spot the
## search chooses does not depend on when they were asked.
func test_turn_and_higher_during_the_search_wait_for_its_end() -> void:
	var base: Dictionary = _sliced("s17_halfmoon_lagoon", "Rain Barrel Run")
	var base_tool: DesignTool = base["tool"]
	_finish_sliced(base_tool)
	var base_rot: int = base_tool.rot
	var base_lift: int = base_tool.lift
	(base["rig"] as RefCounted).free_all()
	var ends: Array[Vector3i] = []
	for frames: int in [1, 4]:
		var got: Dictionary = _sliced("s17_halfmoon_lagoon", "Rain Barrel Run")
		var tool: DesignTool = got["tool"]
		for i: int in frames:
			tool.frame(0)
		tool.rotate()
		tool.move_height(1)
		assert_true(tool.searching, "the search goes on")
		assert_eq(str((got["host"] as ToolHost).info()["text"]), DesignTool.LOOKING_HELD)
		_finish_sliced(tool)
		assert_eq(tool.lift, base_lift + 1, "one meter up after the search")
		assert_eq(tool.rot, (base_rot + 1) % 4, "one turn after the search")
		ends.append(Vector3i(tool._tile.x, tool._tile.y, tool.rot))
		(got["rig"] as RefCounted).free_all()
	assert_eq(ends[0], ends[1], "the same ghost whenever they were asked")


## Cancel and Place during the search: Cancel closes the tool at once, Place has
## no spot yet and places nothing.
func test_cancel_and_place_during_the_search() -> void:
	var got: Dictionary = _sliced("s17_halfmoon_lagoon", "Rain Barrel Run")
	var tool: DesignTool = got["tool"]
	var host: ToolHost = got["host"]
	var park: Park = got["park"]
	tool.frame(0)
	var cash: int = park.finance.cash
	assert_false(bool(host.info()["can_confirm"]))
	tool.confirm()
	assert_eq(tool.placed_id, 0)
	assert_eq(park.finance.cash, cash)
	var checks: int = int(tool.search_stats["checks"])
	host.cancel()
	assert_null(host.designing, "the tool is closed")
	assert_eq(int(tool.search_stats["checks"]), checks, "and nothing was searched for it")
	(got["rig"] as RefCounted).free_all()


## The look for a way takes a slice a frame, and a gate's way search is stepped too. A tile, turn or height change in the
## middle of it drops it: the words are never those of the other tile.
func test_the_look_takes_a_gate_a_frame_and_a_new_tile_drops_it() -> void:
	var park: Park = _park("s17_halfmoon_lagoon")
	var d: TrackDesign = _design(park, "Rain Barrel Run")
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(d)
	var tool: DesignTool = host.designing
	tool.finish_look()
	tool.look_slice_us = 0
	assert_true(d.gates.size() >= 2, "the design has two gates or more")
	var home: Vector2i = tool._tile
	var home_rot: int = tool.rot
	tool._recheck()
	var frames: int = 0
	while (tool._look_due_ms >= 0 or tool._lk_active) and frames < 20:
		tool.frame(0)
		frames += 1
	assert_true(frames >= d.gates.size(), "a piece of a way search a frame at the least: %d frames" % frames)
	assert_false(tool.join_unsure, "it joins at home")
	# In the middle of the look at the home spot the ghost moves to one that may not join.
	tool._recheck()
	tool.frame(0)
	assert_true(tool._lk_active, "the look is under way")
	tool.rot = 3
	tool.tap(rig.at(Vector2i(94, 46) + TrackDesign.turn(d.box.position + d.box.size / 2, 3)))
	assert_false(tool._lk_active, "the move dropped it")
	assert_false(tool.join_unsure)
	assert_false(str(host.info()["text"]).contains("may not join"))
	_settle(rig, tool)
	assert_true(tool.join_unsure, "the words of the new tile")
	# And back: the old warning does not stay while the next look runs.
	tool.rot = home_rot
	tool.tap(rig.at(home))
	assert_false(tool.join_unsure, "nothing of the other tile")
	assert_false(str(host.info()["text"]).contains("may not join"))
	_settle(rig, tool)
	assert_false(tool.join_unsure)
	rig.free_all()


## Turn and Higher asked during the search, then a tap on the map: the ghost stands
## on the tapped tile with them applied (the card said "Your change follows it").
func test_a_tap_keeps_the_turn_and_height_asked_during_the_search() -> void:
	var spot: Vector2i = Vector2i(60, 40)
	var got: Dictionary = _sliced("s17_halfmoon_lagoon", "Rain Barrel Run")
	var tool: DesignTool = got["tool"]
	var rig: Variant = got["rig"]
	tool.frame(0)
	var base_rot: int = tool.rot
	tool.rotate()
	tool.move_height(1)
	tool.tap(rig.at(spot))
	assert_false(tool.searching)
	assert_eq(tool.rot, (base_rot + 1) % 4, "turned once")
	assert_eq(tool.lift, 1, "one meter up")
	assert_eq(tool._start, tool._tile)
	(rig as RefCounted).free_all()
	# And a tap with nothing asked leaves the turn and height it began with.
	var plain: Dictionary = _sliced("s17_halfmoon_lagoon", "Rain Barrel Run")
	var tool2: DesignTool = plain["tool"]
	plain["tool"].frame(0)
	tool2.tap((plain["rig"] as Variant).at(spot))
	assert_eq(tool2.rot, base_rot)
	assert_eq(tool2.lift, 0)
	(plain["rig"] as RefCounted).free_all()
