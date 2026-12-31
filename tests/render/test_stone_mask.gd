# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The stone mask (alpha of the water map): the tiles the ground mesh draws as
## cliff stone, so the shader can draw stone with a rounded edge instead of
## along the mesh's triangles. A lone patch of one or two tiles is left out.
## The lava mask (blue): rock paint on flat ground on volcanic land, away
## from water. The view only reads the park.

const TerrainView = preload("res://src/render/terrain_view.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.queue_free()
	view.free()


## Flat land at 12 over the first world chunk's corners, water cleared.
func _flat() -> void:
	var w: World = park.world
	for y: int in range(0, 40):
		for x: int in range(0, 40):
			w.set_corner(x, y, 12)
	for y: int in range(0, 39):
		for x: int in range(0, 39):
			w.water[y * w.width + x] = 0
			w.paint[y * w.width + x] = 0


func _alpha(t: Vector2i) -> float:
	return view.terrain._water_img.get_pixel(t.x, t.y).a


func test_a_cliff_is_in_the_stone_mask_and_flat_ground_is_not() -> void:
	_flat()
	var w: World = park.world
	for y: int in range(10, 19):
		for x: int in range(20, 29):
			w.set_corner(x, y, 16)
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	assert_true(_alpha(Vector2i(19, 14)) > 0.9, "the 4 m wall's tile is stone")
	assert_true(_alpha(Vector2i(24, 9)) > 0.9, "on every side")
	assert_true(_alpha(Vector2i(24, 14)) < 0.1, "the flat top is not")
	assert_true(_alpha(Vector2i(10, 30)) < 0.1, "nor flat ground away from it")
	assert_eq(w.corner(20, 10), 16, "the world keeps its heights")
	var first: PackedByteArray = view.terrain._wb.duplicate()
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	assert_eq(view.terrain._wb, first, "the same map gives the same mask")
	# Lowered again: the stone goes with the next build of the chunk.
	_flat()
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	assert_true(_alpha(Vector2i(19, 14)) < 0.1, "flat again, no stone")


func test_a_lone_patch_of_stone_is_left_out() -> void:
	var tv: TerrainView = view.terrain
	var n: int = park.world.width * park.world.height
	tv._stone_raw.fill(0)
	var w: int = park.world.width
	# One tile, a pair, a row of three, an L of three.
	for t: Vector2i in [Vector2i(5, 5), Vector2i(10, 5), Vector2i(11, 5), Vector2i(20, 5), Vector2i(21, 5), Vector2i(22, 5), Vector2i(30, 5), Vector2i(31, 6), Vector2i(30, 7)]:
		tv._stone_raw[t.y * w + t.x] = 255
	tv._fill_stone(Rect2i(0, 0, w, park.world.height))
	assert_eq(tv._wb.size(), n * 4, "four bytes a tile")
	assert_eq(tv._wb[(5 * w + 5) * 4 + 3], 0, "a lone tile is left out")
	assert_eq(tv._wb[(5 * w + 10) * 4 + 3], 0, "a lone pair too")
	assert_eq(tv._wb[(5 * w + 11) * 4 + 3], 0, "both of it")
	for x: int in [20, 21, 22]:
		assert_eq(tv._wb[(5 * w + x) * 4 + 3], 255, "a row of three stays: %d" % x)
	assert_eq(tv._wb[(6 * w + 31) * 4 + 3], 255, "three touching at the corners stay")


func test_lava_is_flat_rock_paint_on_volcanic_land_away_from_water() -> void:
	_flat()
	var w: World = park.world
	for y: int in range(10, 24):
		for x: int in range(10, 20):
			w.paint[y * w.width + x] = 4
	# A slope across the painted patch's east end and a pond by its south.
	for y: int in range(10, 21):
		w.set_corner(19, y, 14)
		w.set_corner(20, y, 16)
	w.water[25 * w.width + 12] = 13
	view.terrain.set_rock_set("basalt")
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	var img: Image = view.terrain._water_img
	assert_true(img.get_pixel(12, 12).b > 0.9, "flat rock paint is lava")
	assert_true(img.get_pixel(19, 12).b < 0.1, "rock paint on a slope is not")
	assert_true(img.get_pixel(12, 23).b < 0.1, "nor rock paint by water")
	assert_true(img.get_pixel(5, 5).b < 0.1, "nor grass")
	view.terrain.set_rock_set("granite")
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	assert_true(view.terrain._water_img.get_pixel(12, 12).b < 0.1, "on other land rock paint is plain rock")


## A tile counts as stone when the mesh's rock would draw stone over a good
## part of it: one full rock corner is enough, a faint one is not.
func test_stone_share_of_a_tile() -> void:
	assert_eq(TerrainView._stone_share(true, 0.0, 0.0, 0.0, 0.0), 0)
	assert_eq(TerrainView._stone_share(true, 1.0, 1.0, 1.0, 1.0), 9)
	assert_true(TerrainView._stone_share(true, 1.0, 0.0, 0.0, 0.0) >= 4, "one rock corner")
	assert_true(TerrainView._stone_share(false, 0.0, 1.0, 0.0, 0.0) >= 4, "one rock corner, other split")
	assert_true(TerrainView._stone_share(true, 0.2, 0.2, 0.2, 0.2) < 4, "faint rock")


## Snow only on land that rises well above its average, three quarters of
## the way up; flat land has none.
func test_snow_line() -> void:
	var w: World = World.new()
	w.setup(8, 8, 0)
	assert_eq(TerrainView.snow_line(w), TerrainView.SNOW_NONE)
	for y: int in range(0, 3):
		for x: int in range(0, 3):
			w.set_corner(x, y, 40)
	var line: float = TerrainView.snow_line(w)
	assert_true(line < 40.0 and line > 20.0, "line %s" % line)
	assert_eq(TerrainView.snow_line(null), TerrainView.SNOW_NONE)
