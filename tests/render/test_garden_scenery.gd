# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Garden beds through the scenery view: a dry bed in a gardens park is drawn
## with its own mesh, a park with gardens off keeps one model per item, and a
## handyman puts his broom away while he mows or waters.

const GardenView = preload("res://src/render/garden_view.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")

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


## A lawn tile that grows, for the bed.
func _lawn_tile() -> Vector2i:
	var buf: PackedByteArray = PackedByteArray()
	for y: int in park.world.height:
		park.world.grass_row(y, buf)
		if buf.has(1):
			return Vector2i(buf.find(1), y)
	return Vector2i(-1, -1)


## Scenery view keys with drawn instances of a key starting with prefix.
func _drawn_keys(prefix: String) -> Array[String]:
	var out: Array[String] = []
	for cell: Vector2i in view.scenery._cells:
		var per_key: Dictionary = view.scenery._cells[cell]
		for key: String in per_key:
			if key.begins_with(prefix) and not out.has(key):
				out.append(key)
	return out


func test_a_dry_bed_gets_its_own_mesh() -> void:
	_show("s14_sunken_garden_works")
	assert_true(park.grounds.enabled)
	var t: Vector2i = _lawn_tile()
	assert_true(t.x >= 0, "a lawn tile")
	var def: SceneryDef = lib.scenery_item("flower_bed")
	var id: int = park.world.add_scenery("flower_bed", t, 1, 0, park.world.tile_low(t), park.world.tile_low(t) + 1, def.value, 0, 0, false)
	assert_true(id > 0, "a bed placed")
	@warning_ignore("integer_division")
	var wc: Vector2i = Vector2i(t.x / World.CHUNK, t.y / World.CHUNK)
	var chunks: Array[Vector2i] = [wc]
	view.scenery.rebuild_world_chunks(chunks)
	var plain: String = def.model + "|"
	var fresh_keys: Array[String] = _drawn_keys(plain)
	assert_false(fresh_keys.is_empty(), "the fresh bed is drawn")
	for key: String in fresh_keys:
		assert_false(key.contains("|garden"), "a fresh bed uses the plain key")
	var fresh_mesh: ArrayMesh = view.scenery._groups[fresh_keys[0]].near
	for d: int in 9:
		park.grounds.end_day(park)
	assert_eq(GardenView.stage(park, park.world.scenery_item(id)), GardenView.THIRSTY)
	view.scenery.rebuild_world_chunks(chunks)
	var dry: Array[String] = []
	for key: String in _drawn_keys(plain):
		if key.ends_with("|garden1"):
			dry.append(key)
	assert_eq(dry.size(), 1, "the thirsty bed is drawn under its own key")
	if dry.is_empty():
		return
	var g: Object = view.scenery._groups[dry[0]]
	assert_ne(g.near, fresh_mesh, "with another mesh")
	assert_eq(g.near, GardenView.vary(fresh_mesh, GardenView.THIRSTY, view.scenery._garden_made), "the garden view's thirsty mesh")
	assert_ne(g.mid, fresh_mesh, "its lighter copies come from the thirsty mesh too")


func test_gardens_off_keeps_one_key_per_item() -> void:
	_show("clover_meadow_slice")
	assert_false(park.grounds.enabled)
	for key: String in view.scenery._groups:
		assert_false(key.contains("|garden"), "no garden keys with gardens off: " + key)
	var item: Dictionary = {"def": "flower_bed", "id": 1, "tile": Vector2i(1, 1)}
	assert_eq(GardenView.keyed("k", park, item), "k")


func test_the_broom_goes_away_while_gardening() -> void:
	var s: StaffMember = StaffMember.new()
	s.kind = "handyman"
	s.job = ""
	assert_eq(CrowdView.staff_bits(s) & CrowdView.BIT_GARDEN, 0, "sweeping: broom out")
	s.job = "mow"
	assert_ne(CrowdView.staff_bits(s) & CrowdView.BIT_GARDEN, 0, "mowing: broom away")
	s.job = "water"
	assert_ne(CrowdView.staff_bits(s) & CrowdView.BIT_GARDEN, 0, "watering: broom away")
	# The broom parts carry their own condition in the staff mesh.
	var found: bool = false
	var mesh: ArrayMesh = CrowdView.make_guest_mesh(true)
	var c: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for col: Color in c:
		if int(col.b * 31.0 + 0.5) == CrowdView.C_BROOM:
			found = true
			break
	assert_true(found, "broom vertices use C_BROOM")


func test_tall_grass_shows_near_only() -> void:
	_show("s14_sunken_garden_works")
	var gv: GardenView = view.gardens
	assert_not_null(gv._clump_parent)
	view.camera().set_zoom(64.0)
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_true(gv._clump_parent.visible, "near: tall grass")
	view.camera().set_zoom(24.0)
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_false(gv._clump_parent.visible, "the start zoom and out: none")


## Opening a park never waits for the far copies: items start with the plain
## far copy, the worker makes the real ones one at a time (the near and far
## shadow copies follow over the frames), and a second park reuses them.
func test_far_copies_are_made_after_opening_and_kept() -> void:
	var SceneryView: GDScript = load("res://src/render/scenery_view.gd")
	(SceneryView.get("_far_made") as Dictionary).clear()
	(SceneryView.get("_shadows_made") as Dictionary).clear()
	_show("s14_sunken_garden_works")
	var sv: Node = view.scenery
	assert_true(sv.has_pending(), "far copies wait for after the opening")
	var waiting: Array = []
	for key: String in sv._groups:
		waiting.append(key)
	var guard: int = 0
	while sv.has_pending() and guard < 20000:
		sv._process(0.016)
		OS.delay_msec(1)
		guard += 1
	assert_false(sv.has_pending(), "all made in the end")
	var made: Dictionary = SceneryView.get("_far_made")
	for key: String in waiting:
		assert_true(made.has(key), "kept: " + key)
		assert_eq(sv._groups[key].tiny, made[key], "in use: " + key)
		assert_true((SceneryView.get("_shadows_made") as Dictionary).has(key), "shadow copies made: " + key)
	# A second opening takes them from the session's store.
	view.queue_free()
	view.free()
	_show("s14_sunken_garden_works")
	assert_false(view.scenery.has_pending(), "nothing left to make")
