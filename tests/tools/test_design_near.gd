# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Placing a ready made coaster by hand: a tap on a spot where it does not fit
## looks for the nearest spot that does, and moves the ghost there with a few
## words. A drag never does, and when nothing fits near the ghost stays where it
## was tapped with its reason.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fx.library()
	return _lib


## [tool, rig, park]: a design started in a scenario park, the first search done.
func _started(park_id: String, design_id: String) -> Array:
	var park: Park = Park.new(_defs(), 1)
	park.scenario.start(park, _defs().scenarios.get(park_id))
	var d: TrackDesign = _defs().designs.get(design_id)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var gate: Vector2 = (Vector2(park.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
	host.set_free_view(Rect2(gate - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
	host.start_design(d)
	var tool: DesignTool = host.designing
	if tool != null:
		tool.finish_search()
		tool.finish_look()
	return [tool, rig, park]


func _taps(tool: DesignTool, rig: Variant, park: Park) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var here: Vector2i = tool._tile
	for d: Vector2i in [Vector2i(3, 0), Vector2i(0, 4), Vector2i(-4, 0), Vector2i(0, -5), Vector2i(6, 3), Vector2i(-6, -3), Vector2i(2, 7), Vector2i(-3, 9), Vector2i(8, -4)]:
		if park.world.in_map(here + d):
			out.append(here + d)
	return out


func test_a_refused_tap_moves_the_ghost_to_the_nearest_spot_that_fits() -> void:
	var made: Array = _started("clover_meadow_slice", "looping_coaster_paper_clip")
	var tool: DesignTool = made[0]
	var rig: Variant = made[1]
	var park: Park = made[2]
	assert_not_null(tool)
	if tool == null:
		return
	assert_true(bool(tool.info()["can_confirm"]), "the first spot fits")
	var searched: int = 0
	var landed: int = 0
	for tile: Vector2i in _taps(tool, rig, park):
		tool.tap(rig.at(tile))
		if not tool.searching:
			continue
		searched += 1
		assert_eq(str(tool.info()["text"]), DesignTool.NEAR_LOOKING, "the card says it looks")
		tool.finish_search()
		assert_false(tool.searching)
		if bool(tool.info()["can_confirm"]):
			landed += 1
			var text: String = str(tool.info()["text"])
			assert_true(text.begins_with(DesignTool.NEAR_MOVED) or text.begins_with(DesignTool.NEAR_TURNED), text)
			var far: int = maxi(absi(tool._tile.x - tile.x), absi(tool._tile.y - tile.y))
			assert_true(far <= DesignTool.NEAR_LIMIT, "within the limit of the tap: %d" % far)
			assert_true(DesignArea.check_design(park, tool.design, tool.station_tile().x, tool.station_tile().y, tool.platform_z(), tool.rot).ok, "it really fits")
		else:
			assert_eq(tool._tile, tile, "no spot near: the ghost stays where it was tapped")
	rig.free_all()
	assert_true(searched >= 1, "a tap was refused and looked")
	assert_true(landed >= 1, "and the search moved the ghost at least once")


func test_a_new_move_by_hand_puts_the_words_away() -> void:
	var made: Array = _started("clover_meadow_slice", "looping_coaster_paper_clip")
	var tool: DesignTool = made[0]
	var rig: Variant = made[1]
	var park: Park = made[2]
	if tool == null:
		return
	for tile: Vector2i in _taps(tool, rig, park):
		tool.tap(rig.at(tile))
		if not tool.searching:
			continue
		tool.finish_search()
		if str(tool.info()["text"]).begins_with("Moved"):
			tool.rotate()
			assert_false(str(tool.info()["text"]).begins_with("Moved"), "a turn is the player's own move")
			break
	rig.free_all()


func test_a_drag_never_looks() -> void:
	var made: Array = _started("clover_meadow_slice", "looping_coaster_paper_clip")
	var tool: DesignTool = made[0]
	var rig: Variant = made[1]
	var park: Park = made[2]
	if tool == null:
		return
	var refused: int = 0
	for tile: Vector2i in _taps(tool, rig, park):
		tool.drag_start(rig.at(tile))
		tool.drag_move(rig.at(tile + Vector2i(1, 0)))
		assert_false(tool.searching, "no search while a finger drags")
		if not bool(tool.info()["can_confirm"]):
			refused += 1
		tool.drag_end(rig.at(tile))
		assert_false(tool.searching, "nor when it lifts")
	rig.free_all()
	assert_true(refused >= 1, "the drag met a spot that does not fit")


func test_with_nothing_near_the_ghost_stays_with_its_reason() -> void:
	var made: Array = _started("clover_meadow_slice", "looping_coaster_paper_clip")
	var tool: DesignTool = made[0]
	var rig: Variant = made[1]
	var park: Park = made[2]
	if tool == null:
		return
	# No land at all is owned now: nothing can fit anywhere.
	park.world.set_owned_rect(Rect2i(0, 0, park.world.width, park.world.height), false)
	var rot_before: int = tool.rot
	var lift_before: int = tool.lift
	var tile: Vector2i = tool._tile + Vector2i(5, 5)
	tool.tap(rig.at(tile))
	assert_true(tool.searching, "it looked")
	tool.finish_search()
	assert_false(tool.searching)
	assert_eq(tool._tile, tile, "the ghost is where it was tapped")
	assert_eq(tool.rot, rot_before)
	assert_eq(tool.lift, lift_before)
	assert_false(bool(tool.info()["can_confirm"]))
	assert_false(str(tool.info()["text"]).begins_with("Moved"), str(tool.info()["text"]))
	assert_false(str(tool.info()["text"]).is_empty(), "the reason is there")
	assert_true(str(tool.info()["text"]).begins_with(DesignTool.NEAR_NONE % DesignTool.NEAR_LIMIT), "it says nothing near fits: %s" % str(tool.info()["text"]))
	assert_true(str(tool.info()["text"]).length() > (DesignTool.NEAR_NONE % DesignTool.NEAR_LIMIT).length() + 4, "and the reason follows")
	rig.free_all()


func test_a_tap_that_fits_looks_for_nothing() -> void:
	var made: Array = _started("clover_meadow_slice", "looping_coaster_paper_clip")
	var tool: DesignTool = made[0]
	var rig: Variant = made[1]
	if tool == null:
		return
	var here: Vector2i = tool._tile
	tool.tap(rig.at(here))
	assert_false(tool.searching)
	tool.near_search = false
	var park: Park = made[2]
	park.world.set_owned_rect(Rect2i(0, 0, park.world.width, park.world.height), false)
	tool.tap(rig.at(here + Vector2i(4, 4)))
	assert_false(tool.searching, "the switch turns the look off")
	rig.free_all()


## Turn pressed while the search after a tap runs: it is applied where the
## search ends, and the card then says the spot fits or why it does not, as after
## the first search. Higher the same.
func test_turn_and_higher_during_the_near_search_leave_a_fit_or_a_reason() -> void:
	var made: Array = _started("clover_meadow_slice", "looping_coaster_paper_clip")
	var tool: DesignTool = made[0]
	var rig: Variant = made[1]
	var park: Park = made[2]
	if tool == null:
		return
	var checked: int = 0
	for tile: Vector2i in _taps(tool, rig, park):
		for which: String in ["turn", "higher"]:
			tool.tap(rig.at(tile))
			if not tool.searching:
				continue
			var rot_before: int = tool.rot
			if which == "turn":
				tool.rotate()
			else:
				tool.move_height(1)
			assert_eq(str(tool.info()["text"]), DesignTool.LOOKING_HELD, "the card says the change follows")
			tool.finish_search()
			assert_false(tool.searching)
			var text: String = str(tool.info()["text"])
			assert_false(text.is_empty(), "the card says something")
			assert_ne(text, DesignTool.LOOKING_HELD)
			assert_ne(text, DesignTool.NEAR_LOOKING)
			var ok: bool = bool(tool.info()["can_confirm"])
			var really: bool = DesignArea.check_design(park, tool.design, tool.station_tile().x, tool.station_tile().y, tool.platform_z(), tool.rot).ok
			assert_eq(ok, really, "the card agrees with the check")
			if not ok:
				assert_true(tool.info().has("text"), "a reason: %s" % text)
			checked += 1
	rig.free_all()
	assert_true(checked >= 2, "searches with a held change ran: %d" % checked)
