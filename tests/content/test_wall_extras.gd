# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The signpost and the wall face pieces (FEATURES F24, F26): every id builds,
## stays inside the scenery triangle budget, has no letters (shapes only), and
## the signpost turns its arrows with the angles given.

const BUDGET: int = 1200


func test_every_piece_builds_in_budget() -> void:
	var style: ModelStyle = ModelStyle.new()
	for id: String in WallExtras.ids():
		var m: ModelResult = WallExtras.build(id, style, {})
		assert_not_null(m, id)
		if m == null:
			continue
		assert_not_null(m.mesh, id + " has a mesh")
		assert_true(m.triangles > 0 and m.triangles <= BUDGET, "%s has %d triangles" % [id, m.triangles])
	assert_null(WallExtras.build("nothing_here", style, {}))


func test_neon_is_one_mesh_with_a_light() -> void:
	var m: ModelResult = WallExtras.build("neon_star", ModelStyle.new(), {})
	assert_true(m.extras.is_empty())
	assert_false(m.lights.is_empty())


func test_signpost_angles_turn_arrows() -> void:
	var style: ModelStyle = ModelStyle.new()
	var a: ModelResult = WallExtras.build("signpost", style, {"angles": [0.0, 2.0, 4.0]})
	var b: ModelResult = WallExtras.build("signpost", style, {"angles": [1.0, 3.0, 5.0]})
	assert_ne(a.mesh.get_aabb().size, b.mesh.get_aabb().size)


func test_signpost_params_point_at_rides() -> void:
	# A ride due east (to = x), item not turned: arrow 0 points along +X.
	var p: Dictionary = WallExtras.signpost_params([{"to": Vector2(1.0, 0.0)}], 0.0)
	assert_near(float(p["angles"][0]), 0.0, 0.001)
	# A ride due south (to = +y) is +Z in the world: a quarter turn.
	var q: Dictionary = WallExtras.signpost_params([{"to": Vector2(0.0, 1.0)}], 0.0)
	assert_near(float(q["angles"][0]), PI * 0.5, 0.001)
	# Turning the item by yaw turns the arrow back by the same.
	var r: Dictionary = WallExtras.signpost_params([{"to": Vector2(0.0, 1.0)}], PI * 0.5)
	assert_near(float(r["angles"][0]), PI, 0.001)
	assert_eq((WallExtras.signpost_params([], 0.0)["angles"] as Array).size(), 3)
