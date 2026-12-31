# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A stall with something built over it draws without its hero, and with it
## again when that is gone. And the low models of every stall that has a hero
## stay under the 4 m clearance (a little more for the roof).

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.world.setup(40, 40, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 40, 40), true)
	park.finance.add(park, "L01", 100000000)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.queue_free()
	view.free()


func _top_of(v: Variant) -> float:
	return (v.bounds as AABB).end.y


func test_the_hero_hides_while_a_path_is_built_over_the_stall() -> void:
	var res: CommandResult = park.execute(RideArea.stall_place("balloon_shop", 10, 10, 0))
	assert_true(res.ok, res.error)
	var id: int = park.stalls.by_id.keys()[0]
	var stall: Stall = park.stalls.by_id[id]
	view.update_view(0.0, [], 0.016)
	var tall: float = _top_of(view.rides._stalls[id])
	assert_true(tall > 8.0, "the balloon hero is tall: %s" % tall)
	var tile: Vector2i = stall.tile
	park.world.add_element(tile, World.EL_PATH, 9999, stall.base_z + 5, stall.base_z + 6)
	view.update_view(0.0, [], 0.016)
	var low: float = _top_of(view.rides._stalls[id])
	assert_true(low < 4.8, "the stall is low under the path: %s" % low)
	park.world.remove_elements(World.EL_PATH, 9999)
	view.update_view(0.0, [], 0.016)
	assert_near(_top_of(view.rides._stalls[id]), tall, 0.01)


func test_the_view_does_not_look_again_when_the_world_is_unchanged() -> void:
	park.execute(RideArea.stall_place("burger_stall", 10, 10, 0))
	view.update_view(0.0, [], 0.016)
	var id: int = park.stalls.by_id.keys()[0]
	var node: Node = view.rides._stalls[id].node
	for i: int in 5:
		view.update_view(0.0, [], 0.016)
	assert_true(view.rides._stalls[id].node == node, "same view, nothing rebuilt")


func test_low_models_stay_near_the_clearance() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var style: ModelStyle = ModelStyle.new()
	for id: String in StallModels.SIGNS.keys():
		var r: ModelResult = StallModels.build(id, {"low": true}, style)
		var full: ModelResult = StallModels.build(id, {}, style)
		assert_true(r.mesh.get_aabb().end.y <= full.mesh.get_aabb().end.y, id)
		if full.mesh.get_aabb().end.y > 5.5:
			assert_true(r.mesh.get_aabb().end.y < 4.8 or ["restroom", "first_aid"].has(id), "%s low top %s" % [id, r.mesh.get_aabb().end.y])
