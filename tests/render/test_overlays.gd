# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The views overlays and ride heights (src/render/overlay_view.gd): they
## only read the park, cost nothing while off, and draw their marks.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const OverlayView = preload("res://src/render/overlay_view.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	park = Park.new(Fx.library(), 11)
	park.scenario.start(park, Fx.library().scenarios.get("clover_meadow_slice"))
	# Guests in, some litter and vomit, and a patrol zone.
	for i: int in 240:
		if i < 120:
			park.guests._spawn(park, park.clock.tick)
		park.tick()
	park.events.drain()
	var count: int = 0
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		if n.kind == PathNode.KIND_PATH and count < 6:
			park.world.add_litter(id, 2 + count)
			if count == 2:
				park.world.add_vomit(id, 1)
			count += 1
	var hired: CommandResult = park.execute(StaffArea.staff_hire("handyman"))
	if hired.ok:
		park.execute(StaffArea.staff_zone(int(hired.data.get("id", 0)), [[2, 2], [3, 2]]))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.queue_free()
	view.free()


func _frames(n: int) -> void:
	var none: Array[Dictionary] = []
	for i: int in n:
		view.update_view(0.5, none, 1.0 / 60.0)


func test_off_by_default_and_costs_nothing() -> void:
	assert_eq(view.overlay(), &"", "no overlay at first")
	assert_false(view.heights_view_on(), "no heights at first")
	_frames(30)
	assert_eq(view.overlays.passes_done, 0, "no pass while off")
	assert_eq(view.overlays.get_child_count(), 0, "nothing made while off")


func test_unknown_kind_means_none() -> void:
	view.set_overlay(&"happiness")
	assert_eq(view.overlay(), &"happiness", "set")
	view.set_overlay(&"sparkles")
	assert_eq(view.overlay(), &"", "unknown is none")


func test_each_overlay_leaves_the_park_unchanged() -> void:
	var before: String = SaveStore.state_hash(park)
	for kind: StringName in OverlayView.KINDS:
		for hc: bool in [false, true]:
			view.set_high_contrast(hc)
			view.set_overlay(kind)
			_frames(40)
			view.overlays.finish_now()
			assert_true(view.overlays.passes_done > 0, "%s made a pass" % kind)
			view.set_overlay(&"")
			_frames(2)
			assert_eq(SaveStore.state_hash(park), before, "%s left the park as it was" % kind)
	view.set_heights_view(true)
	_frames(40)
	view.overlays.finish_now()
	view.set_heights_view(false)
	assert_eq(SaveStore.state_hash(park), before, "heights left the park as it was")


func test_turning_off_frees_the_marks() -> void:
	view.set_overlay(&"litter")
	view.overlays.finish_now()
	var shown: Vector2i = view.overlays.shown_counts()
	assert_true(shown.x >= 6, "a tile for each dirty path piece (%d)" % shown.x)
	assert_true(shown.y >= 6, "a badge and number for each (%d)" % shown.y)
	view.set_overlay(&"")
	assert_eq(view.overlays.shown_counts(), Vector2i.ZERO, "nothing held while off")
	assert_false(view.overlays.visible, "hidden while off")


func test_happiness_faces_near_and_numbers_far() -> void:
	var on_path: int = 0
	for id: int in park.guests.ids:
		if park.guests.by_id[id].is_on_path():
			on_path += 1
	assert_true(on_path > 0, "guests in the park")
	view.camera().set_zoom(48.0)
	view.set_overlay(&"happiness")
	view.overlays.finish_now()
	assert_eq(view.overlays.shown_counts().y, on_path, "a face over each guest")
	view.camera().set_zoom(8.0)
	view.overlays.finish_now()
	var far: int = view.overlays.shown_counts().y
	assert_true(far > 0 and far < on_path * 2, "far out, a number per cell (%d marks)" % far)


func test_zones_hatch_and_initials() -> void:
	view.set_overlay(&"zones")
	view.overlays.finish_now()
	var shown: Vector2i = view.overlays.shown_counts()
	assert_eq(shown.x, 2 * StaffStore.ZONE_CELL * StaffStore.ZONE_CELL, "every tile of the two cells")
	assert_true(shown.y >= 2, "initials in the cells (%d marks)" % shown.y)


func test_land_covers_the_view() -> void:
	view.set_overlay(&"land")
	view.overlays.finish_now()
	assert_true(view.overlays.shown_counts().x > 100, "a tile for each tile seen")


func test_riding_hides_the_overlay() -> void:
	view.set_overlay(&"queues")
	view.overlays.update_view(0.0, 1.0 / 60.0, 0.0, true)
	assert_false(view.overlays.visible, "hidden from the seat")
	view.overlays.update_view(0.0, 1.0 / 60.0, 0.0, false)
	assert_true(view.overlays.visible, "back in the park view")


func test_lit_count_matches_the_game_where_night_rules_are_off() -> void:
	assert_false(park.day_night.enabled, "the slice has no night rules")
	# A lamp on a path piece, on whichever edge takes it.
	var placed: bool = false
	for id: int in park.world.paths.ids:
		if placed or park.world.paths.node(id).kind != PathNode.KIND_PATH:
			continue
		for edge: int in 4:
			if park.execute(WorldArea.item_place(id, edge, "lamp")).ok:
				placed = true
				break
	assert_true(placed, "a lamp placed")
	var mask: PackedByteArray = view.overlays.call("_lit_mask")
	# Turn the rules on: the game counts the light, and the two must agree.
	park.day_night.enabled = true
	park.day_night.mark_dirty()
	park.tick()
	var w: World = park.world
	var lit: int = 0
	var differ: int = 0
	for y: int in w.height:
		for x: int in w.width:
			var game: bool = park.day_night.light_count(Vector2i(x, y)) > 0
			if game:
				lit += 1
			if game != (mask[y * w.width + x] != 0):
				differ += 1
	assert_true(lit > 0, "something is lit (%d tiles)" % lit)
	assert_eq(differ, 0, "the overlay counts light as the game does")
