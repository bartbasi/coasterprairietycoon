# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Land, moving water and weather in the park view: cliffs turn to stone by
## corner, never as a lone triangle; fountains carry the moving water code;
## the weather view follows park.weather, fades over game time, stops while
## paused, costs nothing with weather off and never changes the park.

const WeatherView = preload("res://src/render/weather_view.gd")
const TerrainView = preload("res://src/render/terrain_view.gd")
const GardenView = preload("res://src/render/garden_view.gd")

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	ModelStyle.set_motion(1.0)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.queue_free()
	view.free()
	ModelStyle.set_motion(1.0)
	for kind: String in WeatherView.SURFACES:
		for key: String in ["w_wet", "w_rain", "w_snow", "w_clouds"]:
			ModelStyle.shared(kind).set_shader_parameter(key, 0.0)


func _flat(h: int) -> void:
	var w: World = park.world
	for y: int in w.height + 1:
		for x: int in w.width + 1:
			w.set_corner(x, y, h)


## Rock amount of one corner, as the terrain view sees it.
func _rock_at(cx: int, cy: int) -> float:
	var grid: PackedFloat32Array = view.terrain._rock_grid(cx, cy, cx, cy)
	return grid[0]


func test_flat_ground_a_gentle_hill_and_a_lone_spike_stay_grass() -> void:
	_flat(12)
	assert_near(_rock_at(20, 20), 0.0, 0.0001, "flat ground")
	var w: World = park.world
	for y: int in range(2, 19):
		for x: int in range(2, 19):
			w.set_corner(x, y, 12 + ScenarioState.hill_height(5, 8, (x - 10) * (x - 10) + (y - 10) * (y - 10)))
	var grid: PackedFloat32Array = view.terrain._rock_grid(0, 0, 20, 20)
	var top: float = 0.0
	for r: float in grid:
		top = maxf(top, r)
	assert_near(top, 0.0, 0.0001, "a gentle hill is all grass")
	# One corner raised 4 m: the four tiles round it are steep, but the
	# stone does not spread past them.
	w.set_corner(31, 31, 16)
	for c: Vector2i in [Vector2i(30, 30), Vector2i(32, 30), Vector2i(32, 32), Vector2i(30, 32)]:
		assert_true(_rock_at(c.x, c.y) < 0.45, "the spike's outer corner %s stays grass" % str(c))
	assert_near(_rock_at(33, 31), 0.0, 0.0001, "flat beyond the spike")


func test_a_wall_turns_to_stone_with_a_grassy_lip() -> void:
	_flat(12)
	var w: World = park.world
	# A 4 m step along a row of tiles: a wall one tile deep.
	for y: int in range(0, 21):
		for x: int in w.width + 1:
			w.set_corner(x, y, 16)
	var foot: float = _rock_at(30, 21)
	var lip: float = _rock_at(30, 20)
	assert_true(foot >= 0.75, "the foot of the wall is stone: %f" % foot)
	# Less rock at the top corner; the shader shows stone on the wall's face
	# right up to the crease, so the rim is a clean line.
	assert_true(lip > 0.1 and lip < 0.37, "the top corner carries less rock: %f" % lip)
	assert_near(_rock_at(30, 24), 0.0, 0.0001, "flat ground below")
	assert_near(_rock_at(30, 17), 0.0, 0.0001, "flat ground on top")


func test_flat_triangles_never_show_rock() -> void:
	_flat(12)
	var w: World = park.world
	for y: int in range(0, 21):
		for x: int in w.width + 1:
			w.set_corner(x, y, 16)
	view.terrain.rebuild(Vector2i(0, 0))
	var foot: PackedColorArray = _tile_colors(Vector2i(30, 21))
	assert_eq(foot.size(), 6, "two triangles")
	for c: Color in foot:
		assert_near(c.a, 1.0, 0.001, "the flat tile under the wall is all grass")
	var low: float = 1.0
	for c: Color in _tile_colors(Vector2i(30, 20)):
		low = minf(low, c.a)
	assert_true(low < 0.5, "the wall tile shows stone")


## Vertex colors of the ground triangles over one tile, from the built chunk.
func _tile_colors(t: Vector2i) -> PackedColorArray:
	var out: PackedColorArray = PackedColorArray()
	var rc: Vector2i = Vector2i(floori(t.x / 32.0), floori(t.y / 32.0))
	var chunk: Node3D = view.terrain._chunks[rc]
	var mi: MeshInstance3D = chunk.get_node("Ground")
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var lo: Vector2 = Vector2(t) * World.TILE
	for i: int in range(0, verts.size(), 3):
		var mid: Vector3 = (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
		if mid.x > lo.x and mid.x < lo.x + World.TILE and mid.z > lo.y and mid.z < lo.y + World.TILE:
			out.append_array(PackedColorArray([cols[i], cols[i + 1], cols[i + 2]]))
	return out


func test_fountains_and_the_waterfall_have_moving_water() -> void:
	var cache: Variant = view._models
	for id: String in ["fountain_small", "fountain_large", "fountain_jets", "jungle_waterfall_rock"]:
		var def: SceneryDef = park.defs.scenery_item(id)
		assert_not_null(def, id)
		var m: ModelResult = cache.get_model(def.model, def.model_params, Vector3(3, 3, 3))
		var flow: int = 0
		for s: int in m.mesh.get_surface_count():
			for c: Color in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]:
				if c.a < 0.05:
					flow += 1
		assert_true(flow > 0, id + " has moving water")


func _set_weather(kind: int, temperature: int = 18) -> void:
	park.weather.climate = "temperate"
	park.weather.kind = kind
	park.weather.temperature = temperature


## Runs the weather view for some game seconds at 60 frames a second.
func _run(seconds: float, from_s: float = 0.0) -> float:
	var t: float = from_s
	var frames: int = int(seconds * 60.0)
	for f: int in frames:
		t += 1.0 / 60.0
		view.weather.update_view(1.0 / 60.0, t, Vector3(100, 12, 100), 40.0, 25.0)
	return t


func test_weather_off_draws_nothing_and_touches_nothing() -> void:
	assert_false(park.weather.is_on(), "the slice has no weather")
	_run(1.0)
	var wv: WeatherView = view.weather
	assert_false(wv._active, "idle with weather off")
	assert_false(wv._rain_mi.visible, "no rain")
	assert_false(wv._snow_mi.visible, "no snow")
	assert_near(float(ModelStyle.shared("ground").get_shader_parameter("w_wet")), 0.0, 0.0001)
	assert_near(view.lighting.gloom(), 0.0, 0.0001)


func test_rain_fades_in_over_game_time() -> void:
	_set_weather(Weather.Kind.HEAVY_RAIN)
	var t: float = _run(0.5)
	var wv: WeatherView = view.weather
	assert_true(wv.rain > 0.1 and wv.rain < 0.9, "half way after half a second: %f" % wv.rain)
	_run(2.0, t)
	assert_near(wv.rain, 1.0, 0.001)
	assert_true(wv.wet > 0.9, "the ground is wet")
	assert_true(wv._rain_mi.visible, "drops fall")
	assert_false(wv._snow_mi.visible, "no snow in rain")
	assert_true(view.lighting.gloom() > 0.5, "the light dims")
	assert_true(float(ModelStyle.shared("solid").get_shader_parameter("w_wet")) > 0.9, "paths look wet")


func test_cold_rain_is_snow_with_a_dusting() -> void:
	_set_weather(Weather.Kind.LIGHT_RAIN, -3)
	_run(3.0)
	var wv: WeatherView = view.weather
	assert_near(wv.rain, 0.0, 0.0001, "no rain")
	assert_true(wv.snowfall > 0.4, "snow falls")
	assert_true(wv.snow_cover > 0.5, "a white dusting")
	assert_true(wv._snow_mi.visible)


func test_cloudy_days_only_get_cloud_shadows() -> void:
	_set_weather(Weather.Kind.PARTLY_CLOUDY)
	_run(3.0)
	var wv: WeatherView = view.weather
	assert_true(wv.clouds > 0.5, "clouds drift")
	assert_near(wv.rain + wv.snowfall + wv.wet, 0.0, 0.0001)
	assert_false(wv._rain_mi.visible)


func test_paused_game_freezes_the_weather() -> void:
	_set_weather(Weather.Kind.LIGHT_RAIN)
	var t: float = _run(0.3)
	var wv: WeatherView = view.weather
	var rain: float = wv.rain
	var clock: float = wv._clock
	for f: int in 30:
		wv.update_view(1.0 / 60.0, t, Vector3(100, 12, 100), 40.0, 25.0)
	assert_near(wv.rain, rain, 0.00001, "the fade stops")
	assert_near(wv._clock, clock, 0.00001, "the drops stop")


## Late in a park's life the clock is large. One frame at 1x still moves it,
## so rain must still come and go (a tolerance that grew with the clock took
## every frame for a pause once the park was a month old).
func test_rain_comes_and_goes_in_year_three() -> void:
	var year_three: float = float(2 * SimClock.MONTHS_PER_YEAR * SimClock.TICKS_PER_MONTH) / float(SimClock.TICKS_PER_SECOND)
	var t: float = _run(0.5, year_three)
	var wv: WeatherView = view.weather
	assert_near(wv.rain, 0.0, 0.0001, "a dry start")
	_set_weather(Weather.Kind.HEAVY_RAIN)
	t = _run(3.0, t)
	assert_near(wv.rain, 1.0, 0.001, "the rain comes in")
	assert_true(wv._rain_mi.visible, "drops fall")
	assert_true(view.lighting.gloom() > 0.5, "the light dims")
	var clock: float = wv._clock
	t = _run(0.5, t)
	assert_true(wv._clock > clock, "the drops keep falling")
	_set_weather(Weather.Kind.SUNNY)
	_run(3.0, t)
	assert_near(wv.rain, 0.0, 0.0001, "the rain stops")
	assert_false(wv._rain_mi.visible)
	assert_near(view.lighting.gloom(), 0.0, 0.0001, "the light comes back")


func test_clearing_weather_fades_out_and_goes_idle() -> void:
	_set_weather(Weather.Kind.HEAVY_RAIN)
	var t: float = _run(3.0)
	park.weather.climate = ""
	_run(3.0, t)
	var wv: WeatherView = view.weather
	assert_false(wv._active, "idle again")
	assert_false(wv._rain_mi.visible)
	assert_near(float(ModelStyle.shared("ground").get_shader_parameter("w_wet")), 0.0, 0.0001)


func test_no_lightning_with_reduced_motion() -> void:
	_set_weather(Weather.Kind.STORM)
	ModelStyle.set_motion(0.0)
	var wv: WeatherView = view.weather
	var t: float = 0.0
	var top: float = 0.0
	for f: int in 2400:
		t += 1.0 / 60.0
		wv.update_view(1.0 / 60.0, t, Vector3(100, 12, 100), 40.0, 25.0)
		top = maxf(top, wv.flash)
	assert_near(top, 0.0, 0.0001, "no flash")
	ModelStyle.set_motion(1.0)
	for f: int in 2400:
		t += 1.0 / 60.0
		wv.update_view(1.0 / 60.0, t, Vector3(100, 12, 100), 40.0, 25.0)
		top = maxf(top, wv.flash)
	assert_true(top > 0.0, "storms flash with full motion")
	assert_true(top <= 1.0, "never more than the soft glow")


func test_weather_view_never_changes_the_park() -> void:
	_set_weather(Weather.Kind.STORM)
	var before: String = JSON.stringify([park.weather.to_dict(), park.clock.tick, park.finance.cash, park.world.corners])
	_run(5.0)
	for f: int in 5:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	assert_eq(JSON.stringify([park.weather.to_dict(), park.clock.tick, park.finance.cash, park.world.corners]), before)


func test_rock_colors_follow_the_map() -> void:
	assert_eq(TerrainView.rock_set("dry_heat", "s11_redrock_canyon"), "redrock")
	assert_eq(TerrainView.rock_set("highland", "s07_copperbluff_quarry"), "granite")
	assert_eq(TerrainView.rock_set("highland", "s12_frostline_lodge"), "granite")
	assert_eq(TerrainView.rock_set("warm_coast", "s16_cinderpeak_caldera"), "basalt")
	assert_eq(TerrainView.rock_set("warm_coast", "s13_marigold_isles"), "coast")
	assert_eq(TerrainView.rock_set("temperate", "s02_brookside_commons"), "sandstone")
	assert_eq(TerrainView.rock_set("", ""), "sandstone")
	assert_eq(view.terrain.rock_set_name(), "sandstone", "the slice has plain sandstone")
	view.terrain.set_rock_set("basalt")
	var dark: Vector3 = ModelStyle.shared("ground").get_shader_parameter("strata_warm")
	view.terrain.set_rock_set("sandstone")
	var warm: Vector3 = ModelStyle.shared("ground").get_shader_parameter("strata_warm")
	assert_true(dark.length() < warm.length(), "basalt is darker than sandstone")


func test_loading_leaves_cover_and_trees_for_later_frames() -> void:
	var tv: TerrainView = view.terrain
	assert_true(tv.has_pending(), "cover, the meadow outside and its trees wait for the first frames")
	assert_false(tv._chunks.is_empty(), "the land of the map is there at once")
	tv.finish_pending()
	assert_false(tv.has_pending())
	assert_not_null(tv.get_node_or_null("Meadow/Ground"), "the meadow outside after finishing")
	var cover: int = tv.get_node("Cover").get_child_count()
	assert_true(cover > 0, "cover chunks after finishing")
	var trees: int = 0
	for c: Node in tv.get_node("Meadow").get_children():
		if c is MultiMeshInstance3D:
			trees += 1
	assert_true(trees > 0, "meadow trees after finishing")


## A view taken out of the tree while the meadow still builds (the editor
## during a test play) keeps the work and puts it up when it is back.
func test_a_view_out_of_the_tree_keeps_its_land() -> void:
	var tv: TerrainView = view.terrain
	assert_false(tv._meadow_job.is_empty(), "the meadow builds on a worker thread")
	# The test runner's nodes are not inside a running tree, so leaving it is
	# called by hand.
	tv._exit_tree()
	assert_true(bool(tv._meadow_job[2]), "out of the tree, its thread is done")
	assert_false(tv._meadow_job.is_empty(), "and its work is kept")
	tv.finish_pending()
	assert_not_null(tv.get_node_or_null("Meadow/Ground"), "the meadow is there after all")


## Opening and closing a park fast, while the ground still builds on worker
## threads, leaves nothing behind: every task is waited for and every
## builder freed.
func test_quick_opens_and_closes_leave_nothing_behind() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	# Every other round a gardens park with a thirsty bed, so the bed looks the
	# view makes go with it too.
	var lib: DefLibrary = DefLoader.new().load_all()
	var garden: Park = Park.new(lib, 5)
	garden.scenario.start(garden, lib.scenarios.get("s14_sunken_garden_works"))
	var buf: PackedByteArray = PackedByteArray()
	var lawn: Vector2i = Vector2i(-1, -1)
	for y: int in garden.world.height:
		garden.world.grass_row(y, buf)
		if lawn.x < 0 and buf.has(1):
			lawn = Vector2i(buf.find(1), y)
	var bed: SceneryDef = lib.scenery_item("flower_bed")
	var bed_id: int = garden.world.add_scenery("flower_bed", lawn, 1, 0, garden.world.tile_low(lawn), garden.world.tile_low(lawn) + 1, bed.value, 0, 0, false)
	for d: int in 9:
		garden.grounds.end_day(garden)
	assert_eq(GardenView.stage(garden, garden.world.scenery_item(bed_id)), GardenView.THIRSTY, "a thirsty bed")
	var counts: Array[int] = []
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i: int in 10:
		var v: ParkView = ParkView.new()
		tree.root.add_child(v)
		v.show_park(park if i % 2 == 0 else garden)
		# Closed at once: the meadow builder may still be at work.
		v.queue_free()
		v.free()
		counts.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	print("quick opens, objects after each: ", counts)
	assert_true(counts[8] - counts[2] <= 2 and counts[9] - counts[3] <= 2, "objects stay flat: %s" % str(counts))
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), orphans, "no builder left over")


func test_snow_mask_marks_paths_and_follows_new_ones() -> void:
	var wv: WeatherView = view.weather
	# The mask is made when the park opens: the ground shades the grass along
	# path edges with it, the rain keeps its puddles on paths, the snow thins.
	assert_not_null(wv._mask, "the park view makes the mask")
	var on_ground: ShaderMaterial = ModelStyle.shared("ground")
	assert_true((on_ground.get_shader_parameter("w_mask_rect") as Vector4).z > 0.0, "the ground has it")
	_set_weather(Weather.Kind.LIGHT_RAIN, -3)
	_run(1.0, 1.0)
	var w: World = park.world
	var path_tile: Vector2i = w.paths.node(w.paths.ids[0]).tile
	assert_near(wv._mask.get_pixel(path_tile.x, path_tile.y).r, 1.0, 0.01, "a path is marked")
	var free_tile: Vector2i = Vector2i(-1, -1)
	for y: int in range(4, w.height - 4):
		for x: int in range(4, w.width - 4):
			if free_tile.x < 0 and not w.has_elements(Vector2i(x, y)) and w.is_owned(Vector2i(x, y)):
				free_tile = Vector2i(x, y)
	assert_true(free_tile.x >= 0)
	assert_near(wv._mask.get_pixel(free_tile.x, free_tile.y).r, 0.0, 0.01, "bare ground is not")
	var r: CommandResult = park.execute(WorldArea.path_place([WorldArea.ground_tile(w, free_tile)], PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, "path placed")
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_near(wv._mask.get_pixel(free_tile.x, free_tile.y).r, 1.0, 0.01, "a new path is marked")


func test_broken_items_look_broken_and_lamps_go_dark() -> void:
	var cache: Variant = view._models
	for id: String in ["bench", "litter_bin", "lamp", "queue_screen"]:
		var def: SceneryDef = park.defs.scenery_item(id)
		var whole: ModelResult = cache.get_model(def.model, def.model_params, Vector3(1, 1, 1))
		var bp: Dictionary = def.model_params.duplicate()
		bp["broken"] = true
		var broke: ModelResult = cache.get_model(def.model, bp, Vector3(1, 1, 1))
		assert_ne(broke, whole, id + " has its own broken model")
		var top: float = 0.0
		var warn: bool = false
		for c: Color in broke.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			if absf(c.a - ModelStyle.FINISH_GLOW) < 0.01 and c.r > 0.8 and c.g > 0.5 and c.b < 0.2:
				warn = true
		for v: Vector3 in broke.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			top = maxf(top, v.y)
		assert_true(warn, id + " shows the yellow warning sign")
		assert_true(top > 1.8, id + " sign floats above it")
	# A broken lamp on a path gives no light.
	var w: World = park.world
	var n: PathNode = null
	var edge: int = -1
	for id: int in w.paths.ids:
		var m: PathNode = w.paths.node(id)
		for d: int in 4:
			if edge < 0 and m.kind == PathNode.KIND_PATH and m.links[d] == 0 and m.items[d] == "":
				n = m
				edge = d
	assert_not_null(n)
	w.set_item(n.id, edge, "lamp", false, 0, 0)
	view.update_view(0.0, [], 1.0 / 60.0)
	var lit: int = view.paths.lamp_points.size()
	assert_true(w.break_item(n.id, edge))
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_eq(view.paths.lamp_points.size(), lit - 1, "the broken lamp is out")


func test_ground_follows_the_climate() -> void:
	assert_eq(TerrainView.ground_set("dry_heat", "s11_redrock_canyon"), "dry")
	assert_eq(TerrainView.ground_set("highland", "s07_copperbluff_quarry"), "alpine")
	assert_eq(TerrainView.ground_set("warm_coast", "s13_marigold_isles"), "coast")
	assert_eq(TerrainView.ground_set("warm_coast", "s16_cinderpeak_caldera"), "volcanic")
	assert_eq(TerrainView.ground_set("temperate", "s02_brookside_commons"), "meadow")
	assert_eq(TerrainView.ground_set("", "s20_mesa_market"), "dry", "an id can pick it without a climate")
	assert_eq(TerrainView.ground_set("", ""), "meadow")
	assert_eq(view.terrain.ground_set_name(), "meadow", "the slice keeps its green")


func test_only_temperate_land_has_seasons_and_they_drift() -> void:
	for climate: String in ["dry_heat", "highland", "warm_coast"]:
		var g: Dictionary = TerrainView.season_grade(climate, 9.5)
		assert_eq(float(g["grass_amt"]) + float(g["leaf_amt"]), 0.0, climate + " has no seasons")
	var slice: Dictionary = TerrainView.season_grade("", 9.5)
	assert_true(float(slice["leaf_amt"]) > 0.5, "a map with no climate (the slice) gets the temperate seasons")
	var autumn: Dictionary = TerrainView.season_grade("temperate", 9.5)
	var summer: Dictionary = TerrainView.season_grade("temperate", 6.5)
	var leaf: Color = autumn["leaf"]
	assert_true(leaf.r > leaf.g, "autumn leaves turn warm")
	assert_true(float(autumn["spread"]) > 0.9)
	assert_near(float(summer["spread"]), 0.0, 0.001)
	# Blossom trees flower in spring, and always where there are no seasons.
	assert_near(float(TerrainView.season_grade("temperate", 3.5)["bloom"]), 1.0, 0.01, "in flower in April")
	assert_near(float(summer["bloom"]), 0.0, 0.01, "in leaf in July")
	assert_near(float(autumn["bloom"]), 0.0, 0.01, "in leaf in October")
	assert_near(float(TerrainView.season_grade("dry_heat", 7.0)["bloom"]), 1.0, 0.01, "no seasons: in flower")
	# Bushes flower in spring and summer.
	assert_near(float(summer["flower"]), 1.0, 0.01, "bushes in flower in July")
	assert_near(float(TerrainView.season_grade("temperate", 11.0)["flower"]), 0.0, 0.01, "not in November")
	# A new park opens on March 1: blossom out, already in flower, lime
	# gold, not amber. Blossom ends with May.
	assert_true(float(TerrainView.season_grade("temperate", 2.0)["bloom"]) >= 0.5, "blossom on March 1")
	assert_true(float(TerrainView.season_grade("temperate", 5.1)["bloom"]) < 0.5, "no blossom in June")
	assert_true(float(TerrainView.season_grade("temperate", 2.0)["flower"]) >= 0.5, "in flower on March 1")
	assert_true(float(TerrainView.season_grade("temperate", 1.7)["flower"]) < 0.5, "not in February")
	assert_true(float(TerrainView.season_grade("temperate", 8.4)["flower"]) >= 0.5, "still on in early September")
	assert_true(float(TerrainView.season_grade("temperate", 8.6)["flower"]) < 0.5, "off from mid September")
	# A day apart, the look moves only a little.
	for m: int in 12:
		var a: Dictionary = TerrainView.season_grade("temperate", float(m))
		var b: Dictionary = TerrainView.season_grade("temperate", float(m) + 1.0 / 8.0)
		assert_true(absf(float(a["leaf_amt"]) - float(b["leaf_amt"])) < 0.1, "gentle drift in month %d" % m)
		assert_true((a["grass"] as Color).is_equal_approx(b["grass"]) or (a["grass"] as Color).r - (b["grass"] as Color).r < 0.05)


func test_paths_and_queues_stand_out_on_every_ground_in_every_month() -> void:
	# Today's summer lawn is the bar: paths there are about 1.44 in light and
	# 0.19 apart in OKLab color; queues stand out by hue (raspberry carpet on green).
	var paving: Color = ModelStyle.lin("paving")
	var queue: Color = ModelStyle.lin("queue")
	for set_name: String in TerrainView.GROUND_SETS:
		var climate: String = "temperate" if set_name == "meadow" else ""
		for m: int in 12:
			var g: Dictionary = TerrainView.season_grade(climate, float(m) + 0.5)
			for c: Color in TerrainView.lawn_colors(set_name):
				var lawn: Color = TerrainView.graded(c, g, false)
				var tag: String = "%s month %d" % [set_name, m]
				assert_true(_contrast(paving, lawn) >= 1.35, "paths are lighter than the ground on " + tag)
				assert_true(_ok_distance(paving, lawn) >= 0.14, "paths differ in color on " + tag)
				assert_true(_ok_distance(queue, lawn) >= 0.13, "queues differ in color on " + tag)


static func _contrast(a: Color, b: Color) -> float:
	var la: float = a.r * 0.2126 + a.g * 0.7152 + a.b * 0.0722
	var lb: float = b.r * 0.2126 + b.g * 0.7152 + b.b * 0.0722
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Distance in OKLab, from linear colors.
static func _ok_distance(a: Color, b: Color) -> float:
	return _oklab(a).distance_to(_oklab(b))


static func _oklab(c: Color) -> Vector3:
	var l: float = pow(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b, 1.0 / 3.0)
	var m: float = pow(0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b, 1.0 / 3.0)
	var s: float = pow(0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s)


func test_relief_lights_slopes_toward_the_sun_and_darkens_hollows() -> void:
	var flat: float = TerrainView.relief(Vector3.UP, 0.0)
	assert_near(flat, 1.0, 0.0001, "flat ground keeps its color")
	var az: float = deg_to_rad(ModelStyle.SUN_AZIMUTH)
	var toward: Vector3 = Vector3(sin(az), 0.0, cos(az))
	# A gentle 1 m rise over a tile and a steep 3 m one.
	for rise: float in [1.0, 3.0]:
		var lit: Vector3 = (Vector3.UP * 8.0 + toward * rise).normalized()
		var away: Vector3 = (Vector3.UP * 8.0 - toward * rise).normalized()
		assert_true(TerrainView.relief(lit, 0.0) > 1.04, "a %s m slope facing the sun is lighter" % rise)
		assert_true(TerrainView.relief(away, 0.0) < 0.98, "a %s m slope facing away is darker" % rise)
	assert_true(TerrainView.relief(Vector3.UP, -0.5) > 1.0, "a crest is lighter")
	assert_true(TerrainView.relief(Vector3.UP, 0.5) < 1.0, "the foot of a slope is darker")
	assert_true(TerrainView.relief((Vector3.UP - toward * 4.0).normalized(), 3.0) > 0.65, "never dirty dark")


func test_the_land_past_the_edge_carries_on_the_edge() -> void:
	_flat(12)
	var w: World = park.world
	# A sea along the whole north edge, and a narrow river out the west edge.
	for y: int in 4:
		for x: int in w.width + 1:
			w.set_corner(x, y, 9)
	for y: int in range(40, 44):
		for x: int in 10:
			w.set_corner(x, y, 9)
	for x: int in w.width:
		for y: int in 3:
			w.set_water(Vector2i(x, y), 13)
	for y: int in range(40, 43):
		for x: int in 9:
			w.set_water(Vector2i(x, y), 13)
	var tv: TerrainView = view.terrain
	tv._build_meadow()
	var sx: float = w.width * World.TILE
	var sz: float = w.height * World.TILE
	var sea: Vector4 = tv._outside(sx * 0.5, -400.0)
	assert_true(sea.y > 0.9 and sea.x < sea.z, "the sea runs on past a water edge")
	var land: Vector4 = tv._outside(sx + 60.0, sz * 0.5)
	assert_near(land.y, 0.0, 0.001, "land runs on past a land edge")
	assert_true(land.x > land.z, "and stays above the water")
	var river_z: float = 41.5 * World.TILE
	assert_true(tv._outside(-8.0, river_z).y > 0.5, "the river runs on")
	# Far out it bends and widens as it goes into the haze, so it never runs
	# on as a straight canal, but it stays a river, not a sea.
	var before: int = 0
	for out: float in [120.0, 240.0]:
		var wet_tiles: int = 0
		for k: int in range(-30, 31):
			if tv._outside(-out, river_z + float(k) * World.TILE * 0.5).y > 0.5:
				wet_tiles += 1
		assert_true(wet_tiles >= 2 and wet_tiles <= 30, "the river stays a river %.0f m out: %d half tiles" % [out, wet_tiles])
		assert_true(wet_tiles >= before, "and widens as it goes: %d after %d" % [wet_tiles, before])
		before = wet_tiles
	# Past the corner where the sea meets land, the water fades smoothly.
	var last: float = -1.0
	for i: int in 13:
		var a: float = PI * 0.5 * float(i) / 12.0
		var p: Vector2 = Vector2(sx, 0.0) + Vector2(sin(a), -cos(a)) * 80.0
		var o: Vector4 = tv._outside(p.x, p.y)
		if last >= 0.0:
			assert_true(absf(o.y - last) < 0.35, "no hard step at the corner (%d)" % i)
		last = o.y
	assert_not_null(tv.get_node_or_null("Meadow/Sea"), "water past the edge")
	assert_not_null(tv.get_node_or_null("Meadow/Buoys"), "buoys mark a water edge")


## A stream along the edge stays a stream past it, and a spur of land out
## into a sea ends within a few tiles.
func test_water_along_the_edge_and_spurs_into_the_sea() -> void:
	_flat(12)
	var w: World = park.world
	# Without the slice's own stream.
	for y: int in w.height:
		for x: int in w.width:
			w.set_water(Vector2i(x, y), 0)
	# A stream three tiles wide along the west edge, rows 14 to 29, like
	# Clover Meadow's. (Along 24 tiles or more it would count as a coast.)
	for y: int in range(14, 31):
		for x: int in 4:
			w.set_corner(x, y, 9)
	for y: int in range(14, 30):
		for x: int in 3:
			w.set_water(Vector2i(x, y), 13)
	# A sea along the north edge, with a two tile spur of land through it.
	for y: int in 6:
		for x: int in w.width + 1:
			if x < 30 or x > 32:
				w.set_corner(x, y, 9)
	for x: int in w.width:
		if x < 30 or x > 31:
			for y: int in 5:
				w.set_water(Vector2i(x, y), 13)
	var tv: TerrainView = view.terrain
	tv._build_meadow()
	var mid_z: float = 22.0 * World.TILE
	assert_true(tv._outside(-4.0, mid_z).y > 0.5, "the stream shows just past the edge")
	assert_true(tv._outside(-12.0 * World.TILE, mid_z).y < 0.05, "but does not run out as a canal")
	assert_true(tv._outside(-60.0 * World.TILE, mid_z).y < 0.05, "nor far out")
	var spur_x: float = 31.0 * World.TILE
	assert_true(tv._outside(spur_x, -40.0).y > 0.5, "the spur of land ends in the sea")


## Each stretch of wet edge tiles is judged as a whole.
func test_edge_water_reach() -> void:
	var cap: int = TerrainView.DEEP_CAP
	# A stream along the edge (long and shallow), a river crossing (short and
	# deep for its length) and one tile of sea running the full depth.
	var runs: PackedInt32Array = PackedInt32Array([0, 3, 2, 3, 3, 2, 3, 3, 0, 0, 5, 6, 5, 0, cap, 0])
	var sums: PackedFloat32Array = TerrainView._reach_sums(runs)
	var n: int = runs.size()
	var reach: Array[int] = []
	for t: int in n:
		var r: int = 0
		for k: int in range(1, cap + 1):
			if sums[k * (n + 1) + t + 1] - sums[k * (n + 1) + t] > 0.5:
				r = k
		reach.append(r)
	assert_eq(reach[0], 0, "dry")
	assert_eq(reach[1], 3, "the stream goes out as far as it runs in on average")
	assert_eq(reach[4], reach[1], "the same all along the stretch")
	assert_eq(reach[11], cap, "a crossing river goes on")
	assert_eq(reach[14], cap, "so does a sea")


func test_no_lone_grass_triangle_between_stone_on_a_real_map() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = Park.new(lib, 5)
	p.scenario.start(p, lib.scenarios.get("s16_cinderpeak_caldera"))
	var v: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	v.show_park(p)
	var lone: int = 0
	var stony: int = 0
	for rc: Vector2i in v.terrain._chunks.keys():
		var mi: MeshInstance3D = v.terrain._chunks[rc].get_node("Ground")
		var cols: PackedColorArray = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		# Each tile is two triangles, six corners in a row.
		for i: int in range(0, cols.size() - 5, 6):
			var a: float = minf(cols[i].a, minf(cols[i + 1].a, cols[i + 2].a))
			var b: float = minf(cols[i + 3].a, minf(cols[i + 4].a, cols[i + 5].a))
			if a < 0.95 or b < 0.95:
				stony += 1
			if (a < 0.95 and b > 0.999) or (b < 0.95 and a > 0.999):
				lone += 1
	v.free()
	assert_true(stony > 100, "the caldera has stone (%d tiles)" % stony)
	assert_eq(lone, 0, "no tile is half stone and half grass")
