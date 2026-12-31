# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## An edit redoes only what it touched: the light map round the lights that
## came or went (LightingView), the crowd's bin boxes round the changed
## chunks (CrowdView.world_changed()) and the tunnels only when something
## under the ground or a mouth changed (UndergroundView.world_changed()).
## After every step of a mixed run of edits (paths, lamps, undo, land, a new
## tunnel mouth) each partial result must equal a whole rebuild.

const Z: int = 12
const ROW: int = 30
const UndergroundView = preload("res://src/render/underground_view.gd")
const LightingView = preload("res://src/render/lighting_view.gd")

static var _lib: DefLibrary

var park: Park
var view: ParkView


func before_each() -> void:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	park = Park.new(_lib, 3)
	park.world.setup(64, 64, Z)
	park.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	park.finance.add(park, "L01", 100000000)
	park.world.underground = true
	# A hill from x 20 to 29 at 30 m, and a path through it at 12 m.
	assert_true(park.execute(LandArea.level(Rect2i(20, 24, 10, 14), 30)).ok, "the hill")
	var tiles: Array = []
	for x: int in range(14, 36):
		tiles.append([x, ROW, Z, -1])
	var r: CommandResult = park.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	# Every crowd bin made, so every box is compared.
	for i: int in view.crowd._bins.size():
		view.crowd._bin(i)
	_frame()


func after_each() -> void:
	view.queue_free()
	view.free()
	ModelStyle.set_underground(false)


func _frame() -> void:
	view.update_view(0.0, park.events.drain(), 0.016)


func _node(x: int, y: int) -> PathNode:
	return park.world.paths.nodes_at(Vector2i(x, y))[0]


## The partial results now, then a whole rebuild of each: equal.
func _same_as_whole(what: String) -> void:
	var u: UndergroundView = view.underground
	var parts: Array = u.snapshot()
	var boxes: Dictionary[int, AABB] = view.crowd.bin_boxes()
	var light: PackedFloat32Array = view.lighting._rgb.duplicate()
	var image: PackedByteArray = view.lighting.light_image.get_data()
	u._refresh()
	view.crowd._refit_bins()
	view.lighting._build_light_map()
	assert_true(parts == u.snapshot(), "%s: the tunnels are the same as made whole" % what)
	assert_true(boxes == view.crowd.bin_boxes(), "%s: the bin boxes are the same as fitted whole" % what)
	assert_true(light == view.lighting._rgb, "%s: the light map's values are the same as made whole" % what)
	assert_true(image == view.lighting.light_image.get_data(), "%s: the light map is the same as made whole" % what)


func test_a_mixed_run_of_edits_matches_whole_rebuilds() -> void:
	var u: UndergroundView = view.underground
	_same_as_whole("opened")
	# A path on the surface, away from the hill: no tunnel is made again.
	var made: int = u.refreshes
	var row: Array = []
	for x: int in range(40, 46):
		row.append(WorldArea.ground_tile(park.world, Vector2i(x, 10)))
	var placed: CommandResult = park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved"))
	assert_true(placed.ok, placed.error)
	_frame()
	assert_eq(u.refreshes, made, "a surface path leaves the tunnels alone")
	_same_as_whole("a surface path")
	# Lamps on the surface and in the tunnel: the light map in part.
	var parts_before: int = view.lighting.light_builds.y
	assert_true(park.execute(WorldArea.item_place(_node(42, 10).id, 0, "lamp")).ok, "a lamp")
	assert_true(park.execute(WorldArea.item_place(_node(15, ROW).id, 0, "lamp")).ok, "a lamp by the mouth")
	_frame()
	assert_true(view.lighting.light_builds.y > parts_before, "the light map was made in part")
	_same_as_whole("two lamps")
	# Undo the lamp by the mouth.
	var lamp2: CommandResult = park.execute(WorldArea.item_place(_node(44, 10).id, 2, "lamp"))
	assert_true(lamp2.ok, lamp2.error)
	_frame()
	for cmd: Dictionary in lamp2.inverse:
		assert_true(park.execute(cmd).ok, "undo the lamp")
	_frame()
	_same_as_whole("a lamp undone")
	# Remove a surface tile, then undo the whole surface row.
	assert_true(park.execute(WorldArea.path_remove([_node(45, 10).id])).ok, "a tile removed")
	_frame()
	_same_as_whole("a surface tile removed")
	for cmd: Dictionary in placed.inverse:
		park.execute(cmd)
	_frame()
	_same_as_whole("the surface row undone")
	# A new tunnel mouth: the path goes on into the hill's other side.
	made = u.refreshes
	var mouth: Array = []
	for y: int in range(ROW + 1, ROW + 4):
		mouth.append([24, y, Z, -1])
	var dug: CommandResult = park.execute(WorldArea.path_place(mouth, PathNode.KIND_PATH, "paved"))
	assert_true(dug.ok, dug.error)
	_frame()
	assert_true(u.refreshes > made, "a tunnel path makes the tunnels again")
	_same_as_whole("a new tunnel branch")
	# The land: raised far away (tunnels alone), then at the mouth.
	made = u.refreshes
	assert_true(park.execute(LandArea.raise(Rect2i(50, 50, 3, 3), 2)).ok, "land raised far away")
	_frame()
	assert_eq(u.refreshes, made, "land far from any tunnel leaves them alone")
	_same_as_whole("land raised far away")
	var dig: CommandResult = park.execute(LandArea.raise(Rect2i(24, ROW - 4, 2, 2), 1))
	assert_true(dig.ok, "land by the mouth: %s %s" % [dig.error, dig.data])
	_frame()
	_same_as_whole("land by the mouth")
	# Undo the tunnel branch.
	for cmd: Dictionary in dug.inverse:
		park.execute(cmd)
	_frame()
	_same_as_whole("the tunnel branch undone")
	# A tile removed in the tunnel.
	assert_true(park.execute(WorldArea.path_remove([_node(25, ROW).id])).ok, "a tunnel tile removed")
	_frame()
	_same_as_whole("a tunnel tile removed")


func test_an_edit_the_views_were_not_told_about_still_shows() -> void:
	var u: UndergroundView = view.underground
	var made: int = u.refreshes
	var tiles: Array = []
	for y: int in range(ROW + 1, ROW + 3):
		tiles.append([22, y, Z, -1])
	assert_true(park.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved")).ok, "a tunnel branch")
	# The dirty chunks are taken elsewhere: the views only see the versions.
	park.world.take_dirty_chunks(World.LAYER_PATHS)
	_frame()
	assert_true(u.refreshes > made, "the tunnels are made again anyway")
	_same_as_whole("an edit nobody passed on")


## The same lights in another order (a path chunk drawn whole lists its lamps
## anew) and one more: the partial light map still equals a whole build to
## the bit, since lights are splatted by place, not by index.
func test_lights_in_a_new_order_splat_the_same() -> void:
	var lv: LightingView = view.lighting
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var points: PackedVector3Array = PackedVector3Array()
	for i: int in 40:
		points.append(Vector3(rng.randf_range(16.0, 24.0), rng.randf_range(12.0, 14.0), rng.randf_range(16.0, 24.0)))
	lv.set_lamps(points, Callable(), 30)
	var order: Array = range(30)
	for i: int in range(29, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: int = order[i]
		order[i] = order[j]
		order[j] = swap
	var again: PackedVector3Array = PackedVector3Array()
	for i: int in order:
		again.append(points[int(i)])
	again.append(Vector3(20.0, 13.0, 20.0))
	for i: int in range(30, 40):
		again.append(points[i])
	var before: Vector2i = lv.light_builds
	lv.set_lamps(again, Callable(), 31)
	assert_eq(lv.light_builds - before, Vector2i(0, 1), "a partial build")
	var light: PackedFloat32Array = lv._rgb.duplicate()
	var image: PackedByteArray = lv.light_image.get_data()
	lv._build_light_map()
	assert_true(light == lv._rgb, "the light values equal a whole build")
	assert_true(image == lv.light_image.get_data(), "the light map equals a whole build")
