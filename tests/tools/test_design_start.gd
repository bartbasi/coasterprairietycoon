# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A built-in design picked in a fresh Clover Meadow starts where it fits, so a
## new player's first coaster can be placed with one tap on Place.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")


func test_each_looping_design_starts_on_a_spot_that_fits_in_clover_meadow() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("clover_meadow_slice"))
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var tried: int = 0
	for entry: Dictionary in DesignStore.list_designs(defs):
		var design: TrackDesign = entry["design"]
		if design.ride != "looping_coaster":
			continue
		tried += 1
		host.start_design(design)
		var tool: DesignTool = host.designing
		assert_not_null(tool)
		if tool == null:
			continue
		var s: Vector2i = tool.station_tile()
		var r: CommandResult = DesignArea.check_design(park, design, s.x, s.y, tool.platform_z(), tool.rot)
		assert_true(r.ok, "%s fits where it starts: %s" % [design.name, ToolText.reason(park, r)])
		host.close_tool()
	assert_true(tried >= 1, "the park offers a looping coaster design")
	rig.free_all()


func test_a_placed_design_can_be_connected_with_one_tap() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("clover_meadow_slice"))
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var placed: int = 0
	for entry: Dictionary in DesignStore.list_designs(defs):
		var design: TrackDesign = entry["design"]
		if design.ride != "looping_coaster":
			continue
		host.start_design(design)
		var r: CommandResult = park.execute(host.designing.command())
		host.close_tool()
		assert_true(r.ok, ToolText.reason(park, r))
		if not r.ok:
			continue
		placed = int(r.data.get("id", 0))
		break
	assert_ne(placed, 0)
	if placed != 0:
		var why: String = host.connect_ride(placed)
		assert_eq(why, "", "Connect for me joins the design where it started")
		assert_eq(RideLink.problem(park, park.rides.ride(placed)), "")
	rig.free_all()


func test_a_placed_design_that_touches_no_path_offers_connect_at_once() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("clover_meadow_slice"))
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var tool: DesignTool = null
	var placed: int = 0
	for entry: Dictionary in DesignStore.list_designs(defs):
		var design: TrackDesign = entry["design"]
		if design.ride != "looping_coaster":
			continue
		host.start_design(design)
		tool = host.designing
		var r: CommandResult = park.execute(tool.command())
		assert_true(r.ok, ToolText.reason(park, r))
		placed = int(r.data.get("id", 0))
		break
	assert_ne(placed, 0, "the design went down")
	if placed != 0:
		var ride: Ride = park.rides.ride(placed)
		var cut_off: bool = RideLink.problem(park, ride) != ""
		assert_eq(tool.after_place(placed, []), "offer" if cut_off else "close", "gates that touch no path bring the Connect card")
		assert_eq(tool.after_place(placed, [{"which": "entrance"}]), "offer", "skipped gates that one tap can place bring it too")
	rig.free_all()


func _first_design(defs: DefLibrary, park: Park) -> TrackDesign:
	for entry: Dictionary in DesignStore.list_designs(defs):
		var design: TrackDesign = entry["design"]
		if bool(entry["built_in"]) and UiDesignWords.why_not(park, design).is_empty():
			return design
	return null


func test_a_park_with_no_free_room_says_what_to_do_and_places_nothing() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("sandbox_meadow"))
	var design: TrackDesign = _first_design(defs, park)
	assert_not_null(design)
	# All the land is taken back but a patch smaller than any coaster.
	park.world.set_owned_rect(Rect2i(0, 0, park.world.width, park.world.height), false)
	park.world.set_owned_rect(Rect2i(10, 10, 3, 3), true)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(design)
	var tool: DesignTool = host.designing
	assert_true(tool.no_room, "the search found no spot")
	var info: Dictionary = host.info()
	assert_false(info["can_confirm"], "nothing to place")
	var text: String = str(info["text"])
	assert_true(text.contains(design.name) and text.to_lower().contains("buy land"), text)
	assert_false(text.contains("\u2014") or text.contains("--"), text)
	var before: int = park.rides.ids.size()
	tool.confirm()
	assert_eq(park.rides.ids.size(), before, "Place does nothing when it does not fit")
	rig.free_all()


func test_placing_the_easy_way_hands_over_and_leaves_the_rest_to_the_screen() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("sandbox_meadow"))
	var design: TrackDesign = _first_design(defs, park)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(design)
	var tool: DesignTool = host.designing
	assert_false(host.info().has("extra_label"), "no second button for the plain way")
	tool.auto = true
	assert_eq(str(host.info()["extra_label"]), "Place and edit")
	var told: Array[int] = []
	tool.placed.connect(func(id: int) -> void: told.append(id))
	var notes: Array[String] = []
	host.notice.connect(func(text: String, _good: bool) -> void: notes.append(text))
	tool.confirm_and_edit()
	assert_eq(told.size(), 1, "the screen is told once")
	assert_true(tool.edit_after, "and that the player wants the builder")
	assert_eq(tool.placed_id, told[0])
	assert_true(notes.is_empty(), "the tool says nothing: the screen speaks from here")
	assert_eq(park.rides.ids.size(), 1)
	rig.free_all()


func test_the_ghost_starts_where_one_tap_can_join_it_to_a_path() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("sandbox_meadow"))
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var tried: int = 0
	for entry: Dictionary in DesignStore.list_designs(defs):
		var design: TrackDesign = entry["design"]
		if not bool(entry["built_in"]) or not UiDesignWords.why_not(park, design).is_empty() or tried >= 12:
			continue
		tried += 1
		host.start_design(design)
		var tool: DesignTool = host.designing
		assert_true(bool(host.info()["can_confirm"]), "%s fits where it starts: %s" % [design.name, str(host.info()["text"])])
		var made: CommandResult = park.execute(tool.command())
		assert_true(made.ok, design.name)
		var id: int = int(made.data.get("id", 0))
		var ride: Ride = park.rides.ride(id)
		if ride != null and not RideLink.problem(park, ride).is_empty():
			assert_true(bool(host.plan_connect(id, true)["ok"]), "%s can be joined to a path with one tap" % design.name)
		host.close_tool()
		park.execute(RideArea.ride_demolish(id))
	assert_true(tried >= 6)
	rig.free_all()


func test_a_sliced_search_says_so_at_once_and_ends_where_the_plain_one_ends() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("sandbox_meadow"))
	var design: TrackDesign = _first_design(defs, park)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(design, true)
	var tool: DesignTool = host.designing
	assert_true(tool.searching, "nothing is searched before the first frame")
	var info: Dictionary = host.info()
	assert_eq(str(info["text"]), DesignTool.LOOKING)
	assert_false(info["can_confirm"], "nothing to place while it looks")
	var frames: int = 0
	while tool.searching and frames < 500:
		tool.frame(0)
		frames += 1
	assert_false(tool.searching, "the search ends")
	assert_true(int(tool.search_stats["slices"]) > 1 and frames > 1, "it took more than one frame: %d" % frames)
	assert_true(bool(host.info()["can_confirm"]), str(host.info()["text"]))
	var sliced_at: Vector2i = tool._tile
	var sliced_rot: int = tool.rot
	host.start_design(design)
	assert_false(host.designing.searching, "the plain way is done at once")
	assert_eq(host.designing._tile, sliced_at, "the same spot")
	assert_eq(host.designing.rot, sliced_rot, "the same turn")
	rig.free_all()


func test_a_player_who_acts_before_the_search_ends_never_waits_for_it() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("sandbox_meadow"))
	var design: TrackDesign = _first_design(defs, park)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_design(design, true)
	var tool: DesignTool = host.designing
	assert_false(tool.wants_drag(Vector2(100, 100)), "no drag while it looks")
	# Turn is held: the search goes on, and the turn comes after it.
	tool.rotate()
	assert_true(tool.searching, "Turn does not run the search to its end")
	var frames: int = 0
	while tool.searching and frames < 2000:
		tool.frame(0)
		frames += 1
	assert_ne(tool._tile.x, -1)
	rig.free_all()


func test_the_card_and_the_ghost_give_the_same_tile_numbers_however_it_is_turned() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var checked: int = 0
	for design: TrackDesign in defs.designs.values():
		var card: String = DesignTool.tiles_words(design.box.size.x, design.box.size.y)
		for turn: int in 4:
			var foot: Rect2i = design.footprint(Vector2i(30, 30), turn)
			assert_eq(DesignTool.tiles_words(foot.size.x, foot.size.y), card, "%s turned %d" % [design.name, turn])
			checked += 1
	assert_true(checked >= 40)


func test_the_start_search_changes_nothing_in_the_park() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("s05_old_gristmill_fair"))
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var before: String = SaveStore.state_hash(park)
	var rides_before: int = park.rides.ids.size()
	var tried: int = 0
	for entry: Dictionary in DesignStore.list_designs(defs):
		var design: TrackDesign = entry["design"]
		if tried >= 6:
			break
		tried += 1
		host.start_design(design, tried % 2 == 0)
		if host.designing != null:
			host.designing.finish_search()
		host.close_tool()
	assert_eq(SaveStore.state_hash(park), before, "the park is as it was")
	assert_eq(park.rides.ids.size(), rides_before)
	rig.free_all()


## Nothing fits anywhere and Turn was asked during the search: the turn can push the
## ghost in from the map's edge, and the card still gives the no room words.
func test_no_room_and_a_held_turn_still_say_there_is_no_room() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(defs, 5)
	park.scenario.start(park, defs.scenarios.get("sandbox_meadow"))
	var design: TrackDesign = _first_design(defs, park)
	park.world.set_owned_rect(Rect2i(0, 0, park.world.width, park.world.height), false)
	park.world.set_owned_rect(Rect2i(10, 10, 3, 3), true)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	# The view's middle is at the map's corner, so a turn has to pull the ghost in.
	host.set_free_view(Rect2(rig.at(Vector2i(1, 1)) - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
	host.start_design(design, true)
	var tool: DesignTool = host.designing
	assert_true(tool.searching, "nothing is searched before the first frame")
	tool.rotate()
	var frames: int = 0
	while tool.searching and frames < 2000:
		tool.frame(0)
		frames += 1
	tool.finish_look()
	assert_true(tool.no_room)
	assert_eq(tool._tile, tool._start, "the start is where the ghost stands after the turn")
	var text: String = str(host.info()["text"])
	assert_true(text.contains(design.name) and text.to_lower().contains("buy land"), text)
	rig.free_all()
