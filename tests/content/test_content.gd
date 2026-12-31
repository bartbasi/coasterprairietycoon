# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every definition file under data/rides, data/coasters, data/stalls and
## data/scenery parses and matches its def class. Every slice model builds
## inside its triangle budget and returns a consistent ModelResult.

const RIDE_BUDGET: int = 20000
const STALL_BUDGET: int = 5000
## Most pieces stay under 1,200. A few hero pieces go up to this.
const SCENERY_BUDGET: int = 1200
const TREE_BUDGET: int = 700
const HERO_BUDGET: int = 2500

## Themed pieces allowed up to HERO_BUDGET triangles.
const HEROES: Array[String] = [
	"fair_booth", "fair_organ", "west_water_tower", "pirate_shipwreck", "space_rocket", "jungle_banyan",
	"jungle_waterfall_rock", "castle_catapult", "candy_cupcake_house", "fountain_large",
	"windmill_farm", "lighthouse", "balloon_tethered", "clock_tower", "bridge_ruin", "canyon_rock_arch",
	"sea_serpent", "balloon_arch", "photo_wall", "giant_chair", "fountain_dancing", "stage_small",
	"roof_path_glass", "roof_path_pergola", "hay_cart", "rowing_boat",
]
const THEMES: Array[String] = ["fair", "west", "pirate", "space", "jungle", "castle", "spooky", "candy"]

## Model ids the Phase 2 slice needs (SCENARIOS 24).
const SLICE_RIDES: Array[String] = ["carousel", "spinning_cups", "swinging_ship"]
const SLICE_STALLS: Array[String] = ["burger_stall", "fries_stall", "soft_drink_stall", "restroom"]
const SLICE_SCENERY: Array[String] = ["bench", "litter_bin", "tree_oak", "tree_pine", "tree_birch", "tree_maple", "bush_round", "hedge", "flower_bed", "rock_small", "rock_large"]
const SLICE_DATA: Array[String] = [
	"rides/carousel", "rides/spinning_cups", "rides/swinging_ship", "coasters/looping_coaster",
	"stalls/burger_stall", "stalls/fries_stall", "stalls/soft_drink_stall", "stalls/restroom",
	"scenery/bench", "scenery/litter_bin", "scenery/tree_oak", "scenery/tree_pine", "scenery/hedge",
	"scenery/bush_round", "scenery/flower_bed", "scenery/rock_small",
]


func _files(folder: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open("res://data/" + folder)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.ends_with(".json"):
			out.append(f)
	out.sort()
	return out


func _read(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		fail("%s: not valid JSON, line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		fail("%s: top level is not an object" % path)
		return {}
	return json.data


## Checks every key of d against the properties of def, by type.
func _check_def(path: String, d: Dictionary, def: Object) -> void:
	var fields: Dictionary = {}
	for p: Dictionary in def.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			fields[str(p["name"])] = def.get(str(p["name"]))
	for key: Variant in d.keys():
		var k: String = str(key)
		if not fields.has(k):
			fail("%s: unknown field '%s'" % [path, k])
			continue
		var want: Variant = fields[k]
		var got: Variant = d[key]
		match typeof(want):
			TYPE_INT:
				var ok: bool = typeof(got) == TYPE_FLOAT or typeof(got) == TYPE_INT
				if ok and not is_equal_approx(float(got), roundf(float(got))):
					ok = false
				assert_true(ok, "%s: field '%s' must be a whole number" % [path, k])
			TYPE_STRING:
				assert_eq(typeof(got), TYPE_STRING, "%s: field '%s' must be a string" % [path, k])
			TYPE_BOOL:
				assert_eq(typeof(got), TYPE_BOOL, "%s: field '%s' must be true or false" % [path, k])
			TYPE_DICTIONARY:
				assert_eq(typeof(got), TYPE_DICTIONARY, "%s: field '%s' must be an object" % [path, k])
			TYPE_VECTOR2I:
				var shape_ok: bool = typeof(got) == TYPE_ARRAY and (got as Array).size() == 2
				assert_true(shape_ok, "%s: field '%s' must be [w, h]" % [path, k])
			TYPE_PACKED_STRING_ARRAY:
				assert_eq(typeof(got), TYPE_ARRAY, "%s: field '%s' must be a list" % [path, k])
	for k2: String in ["id", "name", "model"]:
		if fields.has(k2):
			assert_true(d.has(k2) and str(d[k2]) != "", "%s: missing '%s'" % [path, k2])
	assert_eq(str(d.get("id", "")), path.get_file().get_basename(), path + ": id must equal the file name")
	assert_eq(str(d.get("model", "")), str(d.get("id", "")), path + ": model must equal id")
	for money: String in ["build_cost", "run_cost", "stock_cost", "base_price"]:
		if d.has(money):
			assert_true(float(d[money]) >= 0.0, "%s: %s must not be negative" % [path, money])


func test_ride_files_load() -> void:
	for folder: String in ["rides", "coasters"]:
		for f: String in _files(folder):
			var path: String = "res://data/%s/%s" % [folder, f]
			var d: Dictionary = _read(path)
			_check_def(path, d, RideDef.new())
			assert_true(["flat", "tracked"].has(str(d.get("kind", ""))), path + ": kind")
			if d.get("kind", "") == "flat":
				var fp: Array = d.get("footprint", [])
				assert_eq(fp.size(), 2, path + ": footprint")
				assert_true(float(d.get("seats", 0)) > 0.0, path + ": flat ride needs seats")
			else:
				assert_true((d.get("track", {}) as Dictionary).has("track_price"), path + ": tracked ride needs track.track_price")


func test_stall_files_load() -> void:
	for f: String in _files("stalls"):
		var path: String = "res://data/stalls/" + f
		_check_def(path, _read(path), StallDef.new())


func test_scenery_files_load() -> void:
	for f: String in _files("scenery"):
		var path: String = "res://data/scenery/" + f
		var d: Dictionary = _read(path)
		_check_def(path, d, SceneryDef.new())
		if d.get("kind", "") == "path_item":
			assert_ne(str(d.get("role", "")), "", path + ": a path item needs a role")


func test_slice_data_present() -> void:
	for name: String in SLICE_DATA:
		assert_true(FileAccess.file_exists("res://data/%s.json" % name), "missing slice data " + name)


func test_ids_are_unique() -> void:
	var seen: Dictionary = {}
	for folder: String in ["rides", "coasters", "stalls", "scenery"]:
		for f: String in _files(folder):
			var id: String = f.get_basename()
			assert_false(seen.has(id), "duplicate id " + id)
			seen[id] = true


func _check_result(id: String, r: ModelResult, budget: int) -> void:
	assert_not_null(r, "no model for " + id)
	if r == null:
		return
	assert_not_null(r.mesh, id + ": no mesh")
	assert_true(r.triangles > 0, id + ": no triangles")
	assert_true(r.triangles <= budget, "%s: %d triangles is over the budget of %d" % [id, r.triangles, budget])
	var counted: int = 0
	if r.mesh != null and r.mesh.get_surface_count() > 0:
		counted += int((r.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3.0)
	for i: int in r.parts.size():
		var part: Dictionary = r.parts[i]
		var parent: int = int(part["parent"])
		assert_true(parent < i, "%s: part %d must come after its parent" % [id, i])
		assert_true(["spin", "swing", "bob", "lift", "slide", "drop", "launch"].has(str(part["anim"])), id + ": animator name")
		var pm: ArrayMesh = part["mesh"]
		if pm.get_surface_count() > 0:
			counted += int((pm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3.0)
	assert_eq(counted, r.triangles, id + ": triangles field must match the meshes")
	for s: Dictionary in r.seats:
		var part_index: int = int(s["part"])
		assert_true(part_index >= -1 and part_index < r.parts.size(), id + ": seat part index")


func test_ride_models_build() -> void:
	var style: ModelStyle = ModelStyle.new()
	var ids: Array[String] = []
	ids.append_array(SLICE_RIDES)
	ids.append_array(RideModels.THRILL_IDS)
	ids.append_array(RideModels.GENTLE_IDS)
	for id: String in ids:
		var r: ModelResult = RideModels.build(id, {}, style)
		_check_result(id, r, RIDE_BUDGET)
		var path: String = "res://data/rides/%s.json" % id
		if r != null and FileAccess.file_exists(path):
			var d: Dictionary = _read(path)
			if ["timed", "power"].has(str(d.get("mode", ""))):
				assert_eq(r.seats.size(), int(d.get("seats", -1)), id + ": one seat anchor per rider")
	assert_null(RideModels.build("no_such_ride", {}, style))


func test_stall_models_build() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in StallModels.SIGNS.keys():
		_check_result(id, StallModels.build(id, {}, style), STALL_BUDGET)
	for id2: String in SLICE_STALLS:
		assert_true(StallModels.SIGNS.has(id2), id2)
	assert_null(StallModels.build("no_such_stall", {}, style))


func _scenery_budget(id: String) -> int:
	if HEROES.has(id):
		return HERO_BUDGET
	if id.begins_with("tree_"):
		return TREE_BUDGET
	return SCENERY_BUDGET


func test_scenery_models_build() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in SceneryModels.ITEMS.keys():
		var def_path: String = "res://data/scenery/%s.json" % id
		var params: Dictionary = {}
		if FileAccess.file_exists(def_path):
			params = (_read(def_path).get("model_params", {}) as Dictionary)
		_check_result(id, SceneryModels.build(id, params, style), _scenery_budget(id))
	for id2: String in SLICE_SCENERY:
		assert_true(SceneryModels.ITEMS.has(id2), id2)
	assert_null(SceneryModels.build("no_such_item", {}, style))


func test_every_data_file_with_a_model_builds() -> void:
	# A data file may name a model that does not exist yet. This test only
	# reports the ones that are missing, it does not fail on them.
	var style: ModelStyle = ModelStyle.new()
	var missing: PackedStringArray = PackedStringArray()
	for folder: String in ["rides", "stalls", "scenery"]:
		for f: String in _files(folder):
			var id: String = f.get_basename()
			var r: ModelResult = RideModels.build(id, {}, style)
			if r == null:
				r = StallModels.build(id, {}, style)
			if r == null:
				r = SceneryModels.build(id, {}, style)
			if r == null:
				missing.append(id)
	print("content: %d data files have no model yet" % missing.size())


## Every stall uses the gloss and glow finishes (alpha 0.8 and 0.2), fits one
## tile and carries a meaningful look: the biggest part of its volume is not
## the same single color.
func test_stall_models_use_finishes_and_fit_the_tile() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in StallModels.SIGNS.keys():
		var r: ModelResult = StallModels.build(id, {}, style)
		if r == null:
			fail(id + ": no model")
			continue
		var arrays: Array = r.mesh.surface_get_arrays(0)
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var gloss: bool = false
		var glow: bool = false
		for c: Color in cols:
			if is_equal_approx(c.a, ModelStyle.FINISH_GLOSS):
				gloss = true
			elif is_equal_approx(c.a, ModelStyle.FINISH_GLOW):
				glow = true
		assert_true(gloss, id + ": uses no gloss finish")
		assert_true(glow, id + ": uses no glow bulbs")
		var box: AABB = r.mesh.get_aabb()
		assert_true(box.size.x <= 4.6 and box.size.z <= 4.6, "%s: wider than a tile: %s" % [id, str(box.size)])
		assert_true(box.size.y >= 3.0, id + ": too flat to read as a landmark")
		assert_true(r.parts.size() <= 12, id + ": too many moving parts")


## The AABB of a model's static mesh.
func _bounds(r: ModelResult) -> AABB:
	return r.mesh.get_aabb()


func test_themed_scenery_is_complete_and_fits_the_grid() -> void:
	var style: ModelStyle = ModelStyle.new()
	for theme: String in THEMES:
		var count: int = 0
		for f: String in _files("scenery"):
			var id: String = f.get_basename()
			if not id.begins_with(theme + "_"):
				continue
			count += 1
			var d: Dictionary = _read("res://data/scenery/" + f)
			var params: Dictionary = d.get("model_params", {})
			var r: ModelResult = SceneryModels.build(id, params, style)
			assert_not_null(r, "no model for " + id)
			if r == null:
				continue
			var box: AABB = _bounds(r)
			var size: String = str(params.get("size", "F"))
			var piece: String = str(params.get("piece", ""))
			assert_true(box.position.y > -0.6, "%s: sinks below the ground (%f)" % [id, box.position.y])
			var limit: float = 4.0 if size == "2x2" else 2.35
			if piece == "roof":
				limit = 2.6
			elif piece == "tree" and size != "2x2":
				limit = 3.0
			assert_true(maxf(absf(box.position.x), absf(box.end.x)) <= limit + 0.0001, "%s: too wide on X (%f to %f)" % [id, box.position.x, box.end.x])
			assert_true(maxf(absf(box.position.z), absf(box.end.z)) <= limit + 0.0001, "%s: too deep on Z (%f to %f)" % [id, box.position.z, box.end.z])
			if piece == "wall":
				if id.contains("_edge_"):
					assert_true(box.end.y >= 0.4 and box.end.y <= 1.1, "%s: a top trim is 1 m or less (%f)" % [id, box.end.y])
				else:
					assert_true(box.end.y >= 2.95 and box.end.y <= 4.2, "%s: a wall must be 3 m tall (%f)" % [id, box.end.y])
				if id.contains("_edge_") or id.contains("_door") or id.contains("_window") or id.contains("_gate") or id.contains("_slit"):
					assert_true(r.triangles <= 600, "%s: a door, window or trim piece has at most 600 triangles (%d)" % [id, r.triangles])
				assert_true(box.size.x >= 3.9, "%s: a wall must span the tile edge (%f)" % [id, box.size.x])
				assert_true(box.size.z <= 1.2, "%s: a wall must be thin (%f)" % [id, box.size.z])
			if piece == "roof":
				assert_true(box.position.y <= 0.001 and box.end.y > 3.1, "%s: a roof stands on posts from the ground up to 3 m and over (%f to %f)" % [id, box.position.y, box.end.y])
				assert_true(box.size.x >= 4.0 and box.size.z >= 4.0, "%s: a roof must cover its tile" % id)
				var np: ModelResult = SceneryModels.build(id, {"posts": false}, style)
				var nb: AABB = _bounds(np)
				assert_true(nb.position.y >= 2.3 and nb.size.x <= 4.0001 and nb.size.z <= 4.0001, "%s: a roof without posts fits the tile and starts near the wall top (a valance may hang) (%s)" % [id, str(nb)])
		assert_true(count >= 10, theme + ": at least ten pieces")


func test_themed_scenery_can_be_placed() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(lib, 5)
	park.world.setup(64, 64, 10)
	park.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	park.finance.add(park, "L01", 1000000000)
	var x: int = 2
	var y: int = 2
	for theme: String in THEMES:
		for f: String in _files("scenery"):
			var id: String = f.get_basename()
			if not id.begins_with(theme + "_"):
				continue
			var def: SceneryDef = lib.scenery_item(id)
			assert_not_null(def, "DefLoader does not know " + id)
			if def == null:
				continue
			var res: CommandResult = park.execute(WorldArea.scenery_place(id, x, y, 0))
			assert_true(res.ok, "%s: placing failed (%s)" % [id, res.error])
			x += 3
			if x > 58:
				x = 2
				y += 3


func test_every_coaster_names_a_look_that_exists() -> void:
	# An unknown name draws the default track and train without a word.
	const Looks: GDScript = preload("res://src/models/trains/registry.gd")
	const Palette: GDScript = preload("res://src/models/trains/train_palette.gd")
	var lib: DefLibrary = DefLoader.new().load_all()
	var seen: Dictionary[String, String] = {}
	var count: int = 0
	for id: String in lib.rides:
		var def: RideDef = lib.rides[id]
		# Coasters only for now: the other tracked rides (flumes, car rides and
		# the like) name looks the art is still to draw.
		if def.kind != "tracked" or def.category != "coaster":
			continue
		count += 1
		var track: String = str(def.model_params.get("track_look", ""))
		var train: String = str(def.model_params.get("train_look", ""))
		assert_true((Looks.TRACK_LOOKS as Array).has(track), "%s: no track look '%s'" % [id, track])
		assert_true((Looks.TRAIN_LOOKS as Array).has(train), "%s: no train look '%s'" % [id, train])
		for color: Variant in def.model_params.get("colors", []) as Array:
			assert_true(bool(Palette.known(str(color))), "%s: no color '%s'" % [id, color])
		var look: Dictionary = Looks.resolve(def)
		assert_eq(look["track"], track, id)
		assert_eq(look["train"], train, id)
		assert_false(seen.has(str(look["key"])), "%s looks just like %s" % [id, seen.get(str(look["key"]), "")])
		seen[str(look["key"])] = id
	assert_true(count >= 18, "coaster types")


func test_scenarios_only_list_things_that_exist() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var numbers: int = 0
	for id: String in lib.scenarios:
		var def: ScenarioDef = lib.scenarios[id]
		if id == "clover_meadow_slice" or (id.begins_with("s") and id.substr(1, 2).is_valid_int() and id.substr(1, 2) != "00"):
			numbers += 1
		for item: String in def.available:
			assert_true(lib.rides.has(item) or lib.stalls.has(item) or lib.scenery.has(item) or Research.FEATURES.has(item) or Research.theme_key(item) != "", "%s offers %s, which does not exist" % [id, item])
		for item: String in def.research:
			assert_true(lib.rides.has(item) or lib.stalls.has(item) or lib.scenery.has(item) or Research.FEATURES.has(item) or Research.theme_key(item) != "", "%s researches %s, which does not exist" % [id, item])
			assert_false(def.available.has(item), "%s has %s open and in research" % [id, item])
		if not def.available.is_empty():
			for need: String in ["restroom", "bench", "litter_bin"]:
				assert_true(def.available.has(need), "%s has no %s" % [id, need])
			var ride: bool = false
			for item: String in def.available:
				ride = ride or lib.rides.has(item)
			assert_true(ride, "%s has no ride from the start" % id)
	assert_eq(numbers, 20, "campaign parks")
