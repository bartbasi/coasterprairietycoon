# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Smaller parts of the park's look: the Low setting draws a plainer ground
## and no night glow, rain clouds take the sun's shadows away, the water
## mesh reaches past its tiles so the shader can round its outline, the land
## masks carry paint and water so paint ends in a crisp line, rock paint on
## a wall is cliff stone, and the life by day hides at night. None of it
## changes the park. Mowing stripes only on flat lawn, and a stepped shore
## carries its surface onto the banks. The stone mask: test_stone_mask.gd.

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
	view.quality.set_level(0)
	view.lighting.set_weather(0.0, 0.0)
	view.set_night(0.0)
	view.queue_free()
	view.free()


func test_low_draws_a_plainer_ground_and_no_night_glow() -> void:
	view.quality.set_level(2)
	assert_near(float(ModelStyle.shared("ground").get_shader_parameter("lite")), 1.0, 0.001, "plainer ground on Low")
	view.set_night(1.0)
	assert_false(view.lighting.env.glow_enabled, "no glow pass on Low")
	# The headless test runner has no viewport for the view, so the render
	# scale is checked only where there is one (the captures cover it).
	if view.get_viewport() != null:
		assert_true(view.get_viewport().scaling_3d_scale < 1.0, "the 3D view draws fewer pixels on Low")
	view.quality.set_level(1)
	assert_near(float(ModelStyle.shared("ground").get_shader_parameter("lite")), 0.0, 0.001, "full ground on High")
	assert_true(view.lighting.env.glow_enabled, "the night glows on High")
	if view.get_viewport() != null:
		assert_near(view.get_viewport().scaling_3d_scale, 1.0, 0.001, "full pixels on High")


func test_rain_clouds_take_the_shadows_away() -> void:
	view.lighting.set_weather(0.0, 0.0)
	assert_true(view.lighting.sun.shadow_enabled, "shadows on a clear day")
	view.lighting.set_weather(0.45, 0.0)
	assert_false(view.lighting.sun.shadow_enabled, "no shadow pass under rain clouds")
	view.lighting.set_weather(0.0, 0.0)
	assert_true(view.lighting.sun.shadow_enabled, "and back when it clears")


func test_water_carries_on_over_a_low_bank() -> void:
	var w: World = park.world
	for y: int in range(0, 12):
		for x: int in range(0, 12):
			w.set_corner(x, y, 12)
	# A pond tile at (4, 4), its bed at 10, water at 12; the tile east of it
	# dips to 10 on its west side and rises to 14 on its east side.
	for c: Vector2i in [Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5)]:
		w.set_corner(c.x, c.y, 10)
	w.set_corner(6, 4, 14)
	w.set_corner(6, 5, 14)
	w.set_water(Vector2i(4, 4), 12)
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	var chunk: Node3D = view.terrain._chunks[Vector2i(0, 0)]
	var mi: MeshInstance3D = chunk.get_node("Water")
	var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var on_bank: bool = false
	for v: Vector3 in verts:
		if v.x > 5.0 * World.TILE + 0.5 and v.x <= 6.0 * World.TILE and v.z > 4.0 * World.TILE and v.z < 5.0 * World.TILE + 0.1:
			on_bank = true
	assert_true(on_bank, "the water surface runs on over the bank, for the rounded outline")
	assert_eq(w.water[4 * w.width + 5], 0, "the bank is still dry land in the park")
	assert_near(float(mi.get_instance_shader_parameter("shore_on")), 1.0, 0.001, "the map's water cuts its outline from the mask")
	var wimg: Image = view.terrain._water_img
	assert_true(wimg.get_pixel(4, 4).r > 0.9, "the pond tile is water in the mask")
	assert_true(wimg.get_pixel(5, 4).r < 0.1, "the bank is not")


func test_a_stepped_shore_carries_the_surface_onto_its_banks() -> void:
	var w: World = park.world
	for y: int in range(0, 14):
		for x: int in range(0, 14):
			w.set_corner(x, y, 16)
	# A sea tile at (4, 4), bed at 10, water at 12. The dry tile north east
	# of it, touching it only at a corner, stands on a bank 4 m over the
	# water (all its corners at 16): the rounded outline bulges onto it at a
	# step, so it carries the surface too, just over its ground.
	for c: Vector2i in [Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5)]:
		w.set_corner(c.x, c.y, 10)
	w.set_water(Vector2i(4, 4), 12)
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	var chunk: Node3D = view.terrain._chunks[Vector2i(0, 0)]
	var verts: PackedVector3Array = (chunk.get_node("Water") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var on_bank: int = 0
	var lowest: float = 99.0
	for v: Vector3 in verts:
		if v.x >= 5.0 * World.TILE + 0.5 and v.z <= 4.0 * World.TILE - 0.5 and v.z >= 3.0 * World.TILE - 0.1:
			on_bank += 1
			lowest = minf(lowest, v.y)
	assert_true(on_bank > 0, "the bank at a step carries the surface")
	assert_true(lowest > 16.0 and lowest < 16.5, "just over the bank's ground: %f" % lowest)
	# Far over the water (more than BANK_RISE) it does not.
	assert_near(TerrainView._water_y(12, 12 + TerrainView.BANK_RISE + 1), 11.85, 0.001, "a cliff top stays dry")


func test_water_over_a_bank_splits_like_the_ground() -> void:
	var w: World = park.world
	for y: int in range(0, 14):
		for x: int in range(0, 14):
			w.set_corner(x, y, 14)
	for c: Vector2i in [Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5)]:
		w.set_corner(c.x, c.y, 10)
	# Corners 10, 12, 14, 10 round the bank tile: the ground splits it along
	# the diagonal from its north east to its south west corner.
	w.set_corner(6, 4, 12)
	w.set_water(Vector2i(4, 4), 12)
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	var chunk: Node3D = view.terrain._chunks[Vector2i(0, 0)]
	# The bank tile east of the pond: its water triangles lie on the same
	# diagonal as its ground triangles, so the thin sheet over the bank never
	# dips under the ground in a notch.
	var t: Vector2i = Vector2i(5, 4)
	var water: Array[Vector2] = _tri_mids(chunk.get_node("Water") as MeshInstance3D, t)
	var ground: Array[Vector2] = _tri_mids(chunk.get_node("Ground") as MeshInstance3D, t)
	assert_eq(water.size(), 2, "two water triangles on the bank")
	for m: Vector2 in water:
		var found: bool = false
		for g: Vector2 in ground:
			found = found or m.distance_to(g) < 0.01
		assert_true(found, "a water triangle on the ground's diagonal: %s" % str(m))


## Middles (x, z) of a mesh's triangles over one tile.
func _tri_mids(mi: MeshInstance3D, t: Vector2i) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var lo: Vector2 = Vector2(t) * World.TILE
	for i: int in range(0, verts.size(), 3):
		var mid: Vector3 = (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
		if mid.x > lo.x and mid.x < lo.x + World.TILE and mid.z > lo.y and mid.z < lo.y + World.TILE:
			out.append(Vector2(mid.x, mid.z))
	return out


func test_a_pond_with_a_lower_rim_level_has_one_surface() -> void:
	var w: World = park.world
	for y: int in range(0, 14):
		for x: int in range(0, 14):
			w.set_corner(x, y, 14)
	# Three pond tiles in a row, bed at 9; the middle one holds 12, the two
	# beside it 11 (as a rim drawn in the editor might).
	for x: int in range(4, 8):
		for y: int in range(4, 6):
			w.set_corner(x, y, 9)
	w.set_water(Vector2i(4, 4), 11)
	w.set_water(Vector2i(5, 4), 12)
	w.set_water(Vector2i(6, 4), 11)
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	var chunk: Node3D = view.terrain._chunks[Vector2i(0, 0)]
	var verts: PackedVector3Array = (chunk.get_node("Water") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var levels: Dictionary[int, bool] = {}
	for v: Vector3 in verts:
		# The corners inside the row (x 5 and 6), on the pond's floor.
		if v.x > 4.0 * World.TILE + 1.0 and v.x < 7.0 * World.TILE - 1.0 and v.z > 4.0 * World.TILE - 0.1 and v.z < 5.0 * World.TILE + 0.1 and v.y < 13.0:
			levels[roundi(v.y * 100.0)] = true
	assert_eq(levels.keys(), [1185], "the surface over the pond is the highest level")


func test_mowing_stripes_only_on_flat_lawn() -> void:
	var w: World = park.world
	for y: int in range(0, 40):
		for x: int in range(0, 40):
			w.set_corner(x, y, 12)
			w.owned[mini(y, w.height - 1) * w.width + mini(x, w.width - 1)] = 1
	# A hill: one corner 2 m up.
	w.set_corner(20, 20, 14)
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	var img: Image = view.terrain._water_img
	assert_true(img.get_pixel(10, 10).g > 0.9, "flat owned lawn is mown")
	assert_true(img.get_pixel(19, 19).g < 0.1 and img.get_pixel(20, 20).g < 0.1, "the hill's tiles are not")
	w.owned[10 * w.width + 10] = 0
	w.paint[10 * w.width + 11] = 3
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	img = view.terrain._water_img
	assert_true(img.get_pixel(10, 10).g < 0.1, "land the park does not own is not mown")
	assert_true(img.get_pixel(11, 10).g < 0.1, "nor painted land")


func test_paint_is_drawn_from_the_mask_with_grass_under_it() -> void:
	var w: World = park.world
	for y: int in range(0, 40):
		for x: int in range(0, 40):
			w.set_corner(x, y, 12)
	w.paint[10 * w.width + 10] = 2
	w.paint[10 * w.width + 11] = 3
	view.terrain.rebuild_world_chunks([Vector2i(0, 0)] as Array[Vector2i])
	view.terrain.finish_chunks()
	var img: Image = view.terrain._paint_img
	assert_true(img.get_pixel(10, 10).g > 0.9, "sand in the mask")
	assert_true(img.get_pixel(11, 10).b > 0.9, "dirt in the mask")
	assert_true(img.get_pixel(12, 10).g < 0.1 and img.get_pixel(12, 10).b < 0.1, "grass next to it")
	var cols: PackedColorArray = _tile_colors(Vector2i(10, 10))
	assert_eq(cols.size(), 6, "two triangles")
	for c: Color in cols:
		assert_true(c.g > c.r, "the vertex colors under the paint are grass: %s" % str(c))


## Vertex colors of the ground triangles over one tile.
func _tile_colors(t: Vector2i) -> PackedColorArray:
	var out: PackedColorArray = PackedColorArray()
	var chunk: Node3D = view.terrain._chunks[Vector2i(floori(t.x / 32.0), floori(t.y / 32.0))]
	var arrays: Array = (chunk.get_node("Ground") as MeshInstance3D).mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var lo: Vector2 = Vector2(t) * World.TILE
	for i: int in range(0, verts.size(), 3):
		var mid: Vector3 = (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
		if mid.x > lo.x and mid.x < lo.x + World.TILE and mid.z > lo.y and mid.z < lo.y + World.TILE:
			out.append_array(PackedColorArray([cols[i], cols[i + 1], cols[i + 2]]))
	return out


func test_rock_paint_on_a_wall_is_cliff_stone() -> void:
	var w: World = park.world
	for y: int in w.height + 1:
		for x: int in w.width + 1:
			w.set_corner(x, y, 12 if y > 20 else 16)
	for x: int in range(28, 33):
		w.paint[20 * w.width + x] = 4
	var grid: PackedFloat32Array = view.terrain._rock_grid(30, 21, 30, 21)
	assert_true(grid[0] >= 0.75, "the foot of a rock painted wall is stone: %f" % grid[0])


func test_life_by_day_hides_at_night_and_in_rain() -> void:
	view.life.update_view(0.016, Vector3(40, 0, 40), 0.0, 0.0, 1.0)
	assert_true(view.life.visible, "birds and butterflies by day")
	view.life.update_view(0.016, Vector3(40, 0, 40), 1.0, 0.0, 1.0)
	assert_false(view.life.visible, "gone at night")
	view.life.update_view(0.016, Vector3(40, 0, 40), 0.0, 0.6, 1.0)
	assert_false(view.life.visible, "gone in the rain")
