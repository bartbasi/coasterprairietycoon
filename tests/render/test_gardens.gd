# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The garden view: nothing at all with gardens off; grass length shows in
## the ground and as tall clumps, read only when it changes; bed looks change
## shape as well as color; the view never changes the park.

const GardenView = preload("res://src/render/garden_view.gd")

var lib: DefLibrary
var park: Park
var view: ParkView


func before_each() -> void:
	lib = DefLoader.new().load_all()


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
	view = null


func _show(id: String) -> void:
	park = Park.new(lib, 5)
	park.scenario.start(park, lib.scenarios.get(id))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


## A row with an owned lawn tile that grows, or -1.
func _lawn_row() -> int:
	var buf: PackedByteArray = PackedByteArray()
	for y: int in park.world.height:
		park.world.grass_row(y, buf)
		if buf.has(1):
			return y
	return -1


func test_gardens_off_draws_nothing() -> void:
	_show("clover_meadow_slice")
	assert_false(park.grounds.enabled)
	assert_eq(view.gardens.get_child_count(), 0, "no tools, no grass")
	assert_eq(ModelStyle.shared("ground").get_shader_parameter("grass_on"), 0.0)
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_true(view.gardens.take_changed_chunks().is_empty())


func test_grass_length_shows_and_tall_grass_grows() -> void:
	_show("s14_sunken_garden_works")
	assert_true(park.grounds.enabled)
	assert_eq(ModelStyle.shared("ground").get_shader_parameter("grass_on"), 1.0)
	var y: int = _lawn_row()
	assert_true(y >= 0, "the map has lawn that grows")
	var buf: PackedByteArray = PackedByteArray()
	park.world.grass_row(y, buf)
	var x: int = buf.find(1)
	var before: String = JSON.stringify(park.grounds.to_dict())
	for d: int in Grounds.MAX_GROW:
		park.grounds.grow_row(park, y)
	assert_eq(park.grounds.grass_length(Vector2i(x, y)), 3)
	# A new day: the view reads the rows the day grew.
	park.clock.tick += SimClock.TICKS_PER_DAY
	var sim_state: String = JSON.stringify(park.grounds.to_dict())
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_eq(JSON.stringify(park.grounds.to_dict()), sim_state, "the view never changes the grounds")
	assert_ne(sim_state, before)
	var gv: GardenView = view.gardens
	assert_near(gv._img.get_pixel(x, y).r, 1.0, 0.01, "long grass in the ground map")
	@warning_ignore("integer_division")
	var wc: Vector2i = Vector2i(x / GardenView.BLOCK, y / GardenView.BLOCK)
	assert_true(gv._clumps.has(wc), "tall grass in that chunk")
	assert_true(gv._clumps[wc].multimesh.instance_count >= 3)
	# Mown: a handyman's job ends, the tile is read again at once.
	park.grounds.mow(park, Vector2i(x, y))
	gv._workers[999999] = ["mow", Vector2i(x, y)]
	gv._check_workers()
	view.update_view(0.5, [], 1.0 / 60.0)
	assert_near(gv._img.get_pixel(x, y).r, 0.0, 0.01, "mown again")


func test_bed_looks_change_shape_and_color() -> void:
	var cache: Object = load("res://src/render/model_cache.gd").new(ModelStyle.new())
	var def: SceneryDef = lib.scenery_item("flower_bed")
	var mesh: ArrayMesh = cache.get_model(def.model, def.model_params, Vector3(3, 1, 3)).mesh
	var fresh: Vector2 = _plant_top_and_color(mesh)
	var made: Dictionary[String, ArrayMesh] = {}
	var thirsty: Vector2 = _plant_top_and_color(GardenView.vary(mesh, GardenView.THIRSTY, made))
	var dry: Vector2 = _plant_top_and_color(GardenView.vary(mesh, GardenView.WITHERED, made))
	assert_true(thirsty.x < fresh.x - 0.05 and dry.x < thirsty.x - 0.05, "flowers droop, then sink: %s %s %s" % [fresh, thirsty, dry])
	assert_true(thirsty.y < fresh.y - 0.03 and dry.y < thirsty.y, "paler, then straw: %s %s %s" % [fresh, thirsty, dry])
	assert_eq(GardenView.vary(mesh, GardenView.THIRSTY, made), GardenView.vary(mesh, GardenView.THIRSTY, made), "made once")
	assert_eq(GardenView.look_of_key(GardenView.keyed("k", park if park != null else Park.new(lib, 1), {})), GardenView.FRESH)


func test_a_bed_drying_out_is_told_to_the_scenery_view() -> void:
	_show("s14_sunken_garden_works")
	var y: int = _lawn_row()
	var buf: PackedByteArray = PackedByteArray()
	park.world.grass_row(y, buf)
	var t: Vector2i = Vector2i(buf.find(1), y)
	var def: SceneryDef = lib.scenery_item("flower_bed")
	var id: int = park.world.add_scenery("flower_bed", t, 1, 0, park.world.tile_low(t), park.world.tile_low(t) + 1, def.value, 0, 0, false)
	assert_true(id > 0, "a bed placed")
	view.update_view(0.5, [], 1.0 / 60.0)
	for d: int in 9:
		park.grounds.end_day(park)
	assert_eq(GardenView.stage(park, park.world.scenery_item(id)), GardenView.THIRSTY)
	park.clock.tick += SimClock.TICKS_PER_DAY
	view.gardens.take_changed_chunks()
	view.gardens._read_grass()
	@warning_ignore("integer_division")
	assert_true(view.gardens.take_changed_chunks().has(Vector2i(t.x / World.CHUNK, t.y / World.CHUNK)), "the bed's chunk is built again")
	for d: int in 4:
		park.grounds.end_day(park)
	assert_eq(GardenView.stage(park, park.world.scenery_item(id)), GardenView.WITHERED)
	park.grounds.water(park, t)
	assert_eq(GardenView.stage(park, park.world.scenery_item(id)), GardenView.FRESH, "springs back after watering")


## Highest matte vertex and mean luminance of the planting's top half.
func _plant_top_and_color(mesh: ArrayMesh) -> Vector2:
	var top: float = -INF
	var lum: float = 0.0
	var n: int = 0
	for s: int in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i: int in v.size():
			if c[i].a > 0.9:
				top = maxf(top, v[i].y)
				if v[i].y > 0.5:
					lum += c[i].s
					n += 1
	return Vector2(top, lum / maxf(float(n), 1.0))
