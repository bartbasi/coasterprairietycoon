# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The Land tool (UX 5.4 to 5.6) against the real simulation, through fake
## touches: pick land, drag it up or down, level, smooth, water, buy, the
## primary button, Cancel and Undo.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Ev: GDScript = preload("res://tests/tools/fakes/events.gd")
const F: GDScript = preload("res://tests/sim/world/world_fixture.gd")
const G: int = F.GROUND

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	park = F.park(23)
	rig = Rig.new(park)
	host = rig.host
	host.start_land()


func after_each() -> void:
	rig.free_all()


## Presses on a tile and moves the finger straight up by dy pixels, then lifts.
func _lift(tile: Vector2i, dy: float, lift: bool = true) -> void:
	var from: Vector2 = rig.at(tile)
	host.handle_input(Ev.touch(0, from, true))
	rig.advance(30)
	var moved: float = 0.0
	var step: float = signf(dy) * 10.0
	while absf(moved) < absf(dy):
		moved = clampf(moved + step, -absf(dy), absf(dy))
		host.handle_input(Ev.drag(0, from - Vector2(0, moved)))
		rig.advance(16)
	if lift:
		host.handle_input(Ev.touch(0, from - Vector2(0, dy), false))


func test_the_tool_is_a_paint_tool_named_land_and_starts_with_done() -> void:
	assert_eq(host.tool_name(), "land")
	assert_not_null(host.lander)
	assert_true(host.lander.paints())
	assert_eq(host.info()["label"], "Done")
	assert_true(host.info()["can_confirm"])
	assert_true(str(host.info()["text"]).contains("Tap or drag"))


func test_a_tap_picks_a_square_around_the_tile() -> void:
	rig.tap(Vector2i(8, 8))
	assert_eq(host.lander.selection, Rect2i(7, 7, 3, 3))
	host.lander.set_size(1)
	rig.tap(Vector2i(2, 2))
	assert_eq(host.lander.selection, Rect2i(2, 2, 1, 1))
	host.lander.set_size(5)
	rig.tap(Vector2i(0, 0))
	assert_eq(host.lander.selection, Rect2i(0, 0, 3, 3), "clipped at the map edge")


func test_dragging_up_on_the_selection_previews_and_the_button_commits() -> void:
	rig.tap(Vector2i(8, 8))
	var cash: int = park.finance.cash
	_lift(Vector2i(8, 8), 80.0)
	assert_eq(host.lander.steps, 3, "24 dp a step: 80 dp is 3 steps")
	assert_eq(park.world.corner(8, 8), G, "nothing changes before the button")
	assert_eq(host.info()["label"], "Raise 3 m, $144", "UX 5.4: 16 corners, 3 m, $3 each")
	assert_eq(host.lander.label_text(), "raise 3 m, $144")
	host.confirm()
	assert_eq(park.world.corner(8, 8), G + 3)
	assert_eq(park.finance.cash, cash - 14400)
	assert_eq(host.lander.steps, 0)
	assert_eq(host.info()["label"], "Done")
	assert_true(host.can_undo())
	host.undo()
	assert_eq(park.world.corner(8, 8), G)
	assert_eq(park.finance.cash, cash)


func test_dragging_down_lowers_and_two_metre_steps() -> void:
	rig.tap(Vector2i(8, 8))
	host.lander.set_step(2)
	_lift(Vector2i(8, 8), -50.0)
	assert_eq(host.lander.steps, -4, "two steps of 2 m")
	assert_true(str(host.info()["label"]).begins_with("Lower 4 m"))
	host.confirm()
	assert_eq(park.world.corner(8, 8), G - 4)


func test_a_drag_off_the_selection_draws_a_new_rectangle() -> void:
	rig.tap(Vector2i(3, 3))
	rig.drag([Vector2i(10, 10), Vector2i(11, 10), Vector2i(12, 12)])
	assert_eq(host.lander.selection, Rect2i(10, 10, 3, 3))
	assert_eq(host.lander.steps, 0)


func test_a_refused_step_stops_at_the_last_good_one_and_says_why() -> void:
	park.world.set_owned_rect(Rect2i(0, 0, 4, 20), false)
	host.lander.set_size(1)
	rig.tap(Vector2i(6, 8))
	_lift(Vector2i(6, 8), 24.0 * 9 + 4.0)
	assert_true(host.lander.steps > 0 and host.lander.steps < 9, "stopped at %d" % host.lander.steps)
	assert_not_null(host.lander.refusal)
	assert_true(str(host.info()["text"]).contains("Can't go further"), str(host.info()["text"]))
	assert_true(str(host.info()["text"]).contains("doesn't own"), str(host.info()["text"]))
	assert_true(host.info()["can_confirm"], "the last good step can still be built")


func test_up_and_down_buttons_step_one_at_a_time() -> void:
	host.lander.nudge(1)
	assert_true(rig.notices[rig.notices.size() - 1].contains("Pick some land first"))
	rig.tap(Vector2i(8, 8))
	host.lander.nudge(1)
	host.lander.nudge(1)
	host.lander.nudge(-1)
	assert_eq(host.lander.steps, 1)
	host.confirm()
	assert_eq(park.world.corner(8, 8), G + 1)


func test_cancel_drops_the_steps_then_the_selection_then_closes() -> void:
	rig.tap(Vector2i(8, 8))
	host.lander.nudge(1)
	host.cancel()
	assert_eq(host.lander.steps, 0)
	assert_eq(host.lander.selection, Rect2i(7, 7, 3, 3))
	host.cancel()
	assert_eq(host.lander.selection.size.x, 0)
	host.cancel()
	assert_eq(host.tool_name(), "", "closed")
	assert_eq(park.world.corner(8, 8), G, "nothing changed")


func test_done_closes_the_tool() -> void:
	host.confirm()
	assert_eq(host.tool_name(), "")


func test_level_and_smooth_show_the_price_on_the_button() -> void:
	park.execute(LandArea.raise(Rect2i(8, 8, 1, 1), 2))
	host.lander.set_mode(LandTool.Mode.LEVEL)
	rig.tap(Vector2i(5, 5))
	assert_eq(host.lander.level_height, G)
	rig.drag([Vector2i(6, 6), Vector2i(9, 9)])
	assert_eq(host.lander.selection, Rect2i(6, 6, 4, 4))
	assert_true(str(host.info()["label"]).begins_with("Level, $"), str(host.info()["label"]))
	host.confirm()
	assert_eq(park.world.corner(8, 8), G)
	assert_eq(host.info()["label"], "Done", "already level")
	assert_true(str(host.info()["text"]).contains("already level"))
	park.execute(LandArea.raise(Rect2i(8, 8, 1, 1), 3))
	host.lander.set_mode(LandTool.Mode.SMOOTH)
	assert_true(str(host.info()["label"]).begins_with("Smooth, $"))
	host.confirm()
	assert_true(park.world.corner(8, 8) < G + 3, "one step toward the neighbors")


func test_water_fills_a_dug_hole() -> void:
	rig.tap(Vector2i(8, 8))
	_lift(Vector2i(8, 8), -60.0)
	host.confirm()
	host.lander.set_mode(LandTool.Mode.WATER)
	_lift(Vector2i(8, 8), 30.0)
	assert_eq(host.lander.steps, 1)
	assert_true(str(host.info()["label"]).begins_with("Water up 1 m, $"), str(host.info()["label"]))
	host.confirm()
	assert_true(park.world.is_water(Vector2i(8, 8)))
	assert_true(str(host.info()["text"]).contains("Water level"))


func test_the_first_water_step_on_dry_uneven_land_shows_water() -> void:
	# The middle tile of the picked square is 3 m higher: counting from the lowest
	# corner put the first meter of water under most of the ground.
	for corner_xy: Vector2i in [Vector2i(8, 8), Vector2i(9, 8), Vector2i(8, 9), Vector2i(9, 9)]:
		park.world.set_corner(corner_xy.x, corner_xy.y, G + 3)
	rig.tap(Vector2i(8, 8))
	host.lander.set_mode(LandTool.Mode.WATER)
	_lift(Vector2i(8, 8), 30.0)
	assert_eq(host.lander.steps, 1)
	host.confirm()
	var wet: int = 0
	for y: int in range(7, 10):
		for x: int in range(7, 10):
			if park.world.is_water(Vector2i(x, y)):
				wet += 1
	assert_eq(wet, 9, "every tile of the square holds water after the first step")


func test_a_drag_down_on_dry_land_does_nothing_in_water_mode() -> void:
	for corner_xy: Vector2i in [Vector2i(8, 8), Vector2i(9, 8), Vector2i(8, 9), Vector2i(9, 9)]:
		park.world.set_corner(corner_xy.x, corner_xy.y, G + 3)
	var cash: int = park.finance.cash
	rig.tap(Vector2i(8, 8))
	host.lander.set_mode(LandTool.Mode.WATER)
	_lift(Vector2i(8, 8), -30.0)
	assert_eq(host.lander.steps, 0, "no step below one on dry land")
	assert_true(host.lander.pending_command().is_empty(), "no command waits")
	host.confirm()
	assert_eq(park.finance.cash, cash, "nothing was charged")
	for y: int in range(7, 10):
		for x: int in range(7, 10):
			assert_false(park.world.is_water(Vector2i(x, y)), "no tile was flooded")


func test_buying_marks_only_land_for_sale() -> void:
	park.world.set_owned_rect(Rect2i(15, 0, 5, 20), false)
	park.world.set_sale_rect(Rect2i(15, 0, 3, 20), 5000)
	host.lander.set_mode(LandTool.Mode.BUY)
	assert_true(str(host.info()["text"]).contains("dashed"))
	rig.drag([Vector2i(13, 4), Vector2i(19, 4)])
	assert_eq(host.lander.marked.size(), 3, "owned and not available tiles are skipped")
	assert_eq(host.info()["label"], "Buy 3 tiles, $150")
	rig.tap(Vector2i(16, 4))
	assert_eq(host.lander.marked.size(), 2, "a tap on a marked tile unmarks it")
	rig.tap(Vector2i(18, 4))
	assert_true(rig.notices[rig.notices.size() - 1].contains("isn't for sale"))
	host.confirm()
	assert_true(park.world.is_owned(Vector2i(15, 4)))
	assert_false(park.world.is_owned(Vector2i(16, 4)))
	assert_eq(host.lander.marked.size(), 0)
	host.undo()
	assert_false(park.world.is_owned(Vector2i(15, 4)))


func test_two_fingers_move_the_camera_and_paint_nothing() -> void:
	rig.tap(Vector2i(8, 8))
	host.handle_input(Ev.touch(0, rig.at(Vector2i(8, 8)), true))
	host.handle_input(Ev.touch(1, rig.at(Vector2i(12, 8)), true))
	rig.advance(20)
	for i: int in 6:
		host.handle_input(Ev.drag(0, rig.at(Vector2i(8, 8)) - Vector2(0, 20.0 * i)))
		host.handle_input(Ev.drag(1, rig.at(Vector2i(12, 8)) - Vector2(0, 20.0 * i)))
		rig.advance(16)
	host.handle_input(Ev.touch(0, rig.at(Vector2i(8, 8)), false))
	host.handle_input(Ev.touch(1, rig.at(Vector2i(12, 8)), false))
	assert_eq(host.lander.steps, 0, "a two finger drag is the camera's")


# Paint (DESIGN 5.2) ----------------------------------------------------------


func test_paint_is_a_mode_with_five_surfaces() -> void:
	host.lander.set_mode(LandTool.Mode.PAINT)
	assert_eq(str(host.info()["mode"]), "Paint")
	assert_eq(LandTool.SURFACE_NAMES.size(), 5)
	host.lander.set_surface(2)
	assert_eq(host.lander.surface, 2)
	host.lander.set_surface(9)
	assert_eq(host.lander.surface, 4, "kept in range")


func test_a_paint_stroke_covers_the_tiles_under_the_finger_on_owned_land_only() -> void:
	park.world.set_owned_rect(Rect2i(12, 0, 8, 20), false)
	host.lander.set_mode(LandTool.Mode.PAINT)
	host.lander.set_size(1)
	rig.drag([Vector2i(8, 5), Vector2i(10, 5), Vector2i(14, 5)], false)
	var tiles: Array[Vector2i] = host.lander.stroke
	assert_true(tiles.has(Vector2i(9, 5)), "the tile between two finger points")
	assert_true(tiles.has(Vector2i(11, 5)))
	assert_false(tiles.has(Vector2i(13, 5)), "not the park's land")
	assert_eq(tiles.size(), 4, "8 to 11 on row 5")


func test_a_paint_stroke_is_one_undo() -> void:
	host.lander.set_mode(LandTool.Mode.PAINT)
	host.lander.set_size(3)
	host.lander.set_surface(2)
	var before: PackedByteArray = park.world.paint.duplicate()
	var cash: int = park.finance.cash
	rig.drag([Vector2i(5, 5), Vector2i(6, 5), Vector2i(9, 5)])
	assert_true(host.lander.stroke.is_empty(), "lifting the finger paints and forgets the stroke")
	assert_eq(park.world.paint[5 * park.world.width + 7], 2, "sand under the stroke")
	assert_true(park.finance.cash < cash, "paid for")
	host.undo()
	assert_eq(park.world.paint, before, "one undo takes the whole stroke back")


func test_paint_rows_never_pay_a_tile_twice() -> void:
	host.lander.set_mode(LandTool.Mode.PAINT)
	host.lander.set_size(3)
	rig.drag([Vector2i(5, 5), Vector2i(6, 5)], false)
	assert_eq(host.lander.stroke.size(), 12, "two overlapping 3 by 3 squares are 12 tiles")
	assert_eq(host.lander.paint_commands().size(), 3, "one command per row")


func test_painting_ground_that_already_has_the_surface_costs_nothing_and_says_so() -> void:
	host.lander.set_mode(LandTool.Mode.PAINT)
	host.lander.set_size(1)
	host.lander.set_surface(int(park.world.paint[5 * park.world.width + 5]))
	var cash: int = park.finance.cash
	rig.drag([Vector2i(5, 5), Vector2i(5, 5)])
	assert_eq(park.finance.cash, cash)
	assert_eq(rig.notices[rig.notices.size() - 1], LandTool.ALREADY % LandTool.SURFACE_NAMES[host.lander.surface].to_lower())
