# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Blossom trees, flowering bushes and gold maples through the seasons
## (SceneryView.set_bloom()): out of flower a bush is one look, and through a
## change of season and back the same item types are on show as before.

const SceneryView = preload("res://src/render/scenery_view.gd")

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


## Plants n items of a kind in a row from tile at, and draws their chunks.
func _plant(def_id: String, at: Vector2i, n: int) -> void:
	var def: SceneryDef = lib.scenery_item(def_id)
	var chunks: Array[Vector2i] = []
	for i: int in n:
		var t: Vector2i = at + Vector2i(i * 2, 0)
		park.world.add_scenery(def_id, t, 1, 0, park.world.tile_low(t), park.world.tile_low(t) + def.clearance, def.value, 0, 0, false)
		@warning_ignore("integer_division")
		var wc: Vector2i = Vector2i(t.x / World.CHUNK, t.y / World.CHUNK)
		if not chunks.has(wc):
			chunks.append(wc)
	view.scenery.rebuild_world_chunks(chunks)


## Scenery item types with instances in a cell, sorted.
func _shown_keys() -> Array[String]:
	var out: Array[String] = []
	for cell: Vector2i in view.scenery._cells:
		var per_key: Dictionary = view.scenery._cells[cell]
		for key: String in per_key:
			if not out.has(key):
				out.append(key)
	out.sort()
	return out


func _count(keys: Array[String], prefix: String, part: String) -> int:
	var n: int = 0
	for k: String in keys:
		if k.begins_with(prefix) and (part.is_empty() or k.contains(part)):
			n += 1
	return n


@warning_ignore("integer_division")
func test_through_a_season_and_back_the_same_types_show() -> void:
	_show("s02_brookside_commons")
	var c: Vector2i = Vector2i(park.world.width / 2 - 12, park.world.height / 2)
	_plant("bush_round", c, 12)
	_plant("tree_maple", c + Vector2i(0, 3), 12)
	_plant("tree_blossom", c + Vector2i(0, 6), 3)
	var sv: SceneryView = view.scenery
	var bloom: bool = sv.bloom
	var flowers: bool = sv.flowers
	var before: Array[String] = _shown_keys()
	assert_true(_count(before, "bush_round", "") > 0, "the map has bushes")
	assert_true(_count(before, "tree_maple", "") > 0, "the map has maples")
	# Autumn: no blossom, no flowers, gold maples turn amber.
	sv.set_bloom(false, false)
	var autumn: Array[String] = _shown_keys()
	assert_eq(_count(autumn, "bush_round", "\"fc\""), 0, "a bush out of flower carries no flower color")
	assert_eq(_count(autumn, "bush_round", ""), 1, "out of flower every bush is one type")
	assert_eq(_count(autumn, "tree_maple", "\"gold\""), 0, "no lime gold after the summer")
	assert_eq(_count(autumn, "tree_blossom", "\"bloom\":true"), 0, "no blossom in autumn")
	assert_eq(_count(autumn, "tree_maple", "\"tone\":\"blossom\""), 0, "copper maples are copper again after the spring")
	assert_true(_count(autumn, "tree_maple", "\"copper\"") > 0, "copper in autumn")
	# Spring: copper maples wear blossom, instead of copper, not as well.
	sv.set_bloom(true, true)
	var spring: Array[String] = _shown_keys()
	assert_true(_count(spring, "tree_maple", "\"tone\":\"blossom\"") > 0, "copper maples blossom in spring")
	assert_eq(_count(spring, "tree_maple", "\"copper\""), 0, "no copper in spring")
	# Summer: bushes flower, gold maples are lime gold.
	sv.set_bloom(false, true)
	var summer: Array[String] = _shown_keys()
	assert_true(_count(summer, "bush_round", "\"fc\"") > 0, "bushes flower in summer")
	assert_eq(_count(summer, "tree_maple", "\"amber\""), 0, "no amber in summer")
	# Back to where it started: the same types, the same number.
	sv.set_bloom(bloom, flowers)
	var after: Array[String] = _shown_keys()
	assert_eq(after.size(), before.size(), "as many types on show as before")
	assert_eq(after, before, "the same types on show as before")
