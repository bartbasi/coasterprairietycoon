# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Stall model variants: a whole number 0 to 7 from the tile, passed only to
## the models that use it, so other stalls keep one cached mesh.

const RideViewScript = preload("res://src/render/ride_view.gd")

var lib: DefLibrary


func before_each() -> void:
	lib = DefLoader.new().load_all()


func _stall(def_id: String, tile: Vector2i) -> Stall:
	var s: Stall = Stall.new()
	s.def = lib.stall(def_id)
	s.tile = tile
	return s


func test_a_restroom_gets_a_variant_from_its_tile() -> void:
	var seen: Dictionary = {}
	for y: int in 12:
		for x: int in 12:
			var p: Dictionary = RideViewScript.stall_params(_stall("restroom", Vector2i(x, y)))
			assert_true(p.has("variant"), "a restroom has a variant")
			var v: int = int(p["variant"])
			assert_true(v >= 0 and v <= 7, "0 to 7: %d" % v)
			seen[v] = true
	assert_true(seen.size() >= 6, "the variants spread over the map: %d" % seen.size())


func test_the_same_tile_always_gives_the_same_variant() -> void:
	var a: Dictionary = RideViewScript.stall_params(_stall("restroom", Vector2i(37, 81)))
	var b: Dictionary = RideViewScript.stall_params(_stall("restroom", Vector2i(37, 81)))
	assert_eq(int(a["variant"]), int(b["variant"]))
	assert_eq(RideViewScript.stall_variant(Vector2i(37, 81)), int(a["variant"]))


func test_other_stalls_keep_their_def_params() -> void:
	var s: Stall = _stall("burger_stall", Vector2i(5, 9))
	var p: Dictionary = RideViewScript.stall_params(s)
	assert_false(p.has("variant"), "no variant for a model that does not use it")
	assert_true(is_same(p, s.def.model_params), "the def's own params, so one cache key")


func test_the_def_params_are_never_changed() -> void:
	var s: Stall = _stall("restroom", Vector2i(3, 4))
	RideViewScript.stall_params(s)
	assert_false(s.def.model_params.has("variant"), "the def stays as loaded")
