# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The ride camera's extras (src/render/ride_fx.gd): wind at speed, light
## trails at night, the rider's hands on the drops, and what reduce motion
## turns off.

const RideFx = preload("res://src/render/ride_fx.gd")

var fx: RideFx


func before_each() -> void:
	fx = RideFx.new()
	var lamps: PackedVector3Array = PackedVector3Array([Vector3(2, 1, -5), Vector3(-2, 1, -9)])
	fx.start(lamps, PackedColorArray(), 5, true)


func after_each() -> void:
	fx.free()


func _node(n: String) -> GeometryInstance3D:
	return fx.get_node(n) as GeometryInstance3D


## Riding level along -z at a speed, for some frames of 1/20 s.
func _ride(speed: float, frames: int, night: float = 0.0, reduce: bool = false, pitch: float = 0.0) -> void:
	for f: int in frames:
		var eye: Transform3D = Transform3D(Basis(Vector3.RIGHT, pitch), Vector3(0, 5, -float(f) * speed / 20.0))
		fx.update(eye, speed, night, 1.0 / 20.0, 1.0 / 60.0, reduce)


func test_wind_only_at_speed() -> void:
	_ride(2.0, 3)
	assert_false(_node("Wind").visible, "no wind standing still or slow")
	_ride(25.0, 3)
	assert_true(_node("Wind").visible, "wind at 25 m/s")
	_ride(25.0, 3, 0.0, true)
	assert_false(_node("Wind").visible, "reduce motion: no wind")


func test_light_trails_at_night_and_speed() -> void:
	_ride(20.0, 3)
	assert_false(_node("LightTrails").visible, "not by day")
	_ride(20.0, 3, 1.0)
	assert_true(_node("LightTrails").visible, "at night, at speed")
	_ride(1.0, 3, 1.0)
	assert_false(_node("LightTrails").visible, "not standing still")


func test_hands_go_up_on_a_drop_and_come_down() -> void:
	_ride(4.0, 10, 0.0, false, -0.6)
	assert_false(_node("Hands").visible, "slow: hands on the bar")
	_ride(15.0, 10, 0.0, false, -0.6)
	assert_true(_node("Hands").visible, "down the drop: hands up")
	_ride(15.0, 60)
	assert_false(_node("Hands").visible, "level again for a while: hands down")


func test_no_hands_where_they_would_not_show() -> void:
	fx.start(PackedVector3Array(), PackedColorArray(), 0, false)
	_ride(15.0, 10, 0.0, false, -0.6)
	assert_false(_node("Hands").visible)


func test_lights_add_the_track_bulbs() -> void:
	var Fx: GDScript = load("res://tests/track/track_fixtures.gd")
	var p: Park = Fx.park(96)
	# The story ride of tests/track/test_track_rides.gd.
	var r: Ride = Fx.layout(p, 20, 40, 0, ["straight", "straight", "curve_tight_r", "curve_tight_l", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1",
		"slope_m1_0", "straight", "curve_small_r", "straight", "straight", "curve_small_r", "straight", "straight", "straight"], true, true, "story_ride")
	assert_not_null(r)
	var lamps: PackedVector3Array = PackedVector3Array([Vector3(1, 1, 1)])
	var both: Array = RideFx.lights(p, lamps)
	var pts: PackedVector3Array = both[0]
	var cols: PackedColorArray = both[1]
	assert_eq(pts[0], Vector3(1, 1, 1), "the lamps first")
	if r != null:
		assert_true(r.track.is_circuit_complete(), "closed")
		# The story ride runs inside its show building: no light trails.
		assert_eq(pts.size(), 1, "no bulbs on track inside a show building")
	assert_eq(cols.size(), pts.size(), "a color each")
	assert_true(RideFx.lights(null, lamps)[0].size() == 1, "no park, only the lamps")
	# A kart track out in the open has its bulbs.
	var q: Park = Fx.park(96)
	var karts: Ride = Fx.layout(q, 20, 40, 0, ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_small_r", "curve_small_l", "straight",
		"curve_tight_r", "straight", "straight", "curve_medium_l", "curve_small_r", "straight", "straight", "straight", "straight"], true, true, "go_karts")
	assert_not_null(karts)
	if karts != null:
		assert_true(karts.track.is_circuit_complete(), "karts closed")
		var open: Array = RideFx.lights(q, lamps)
		assert_true((open[0] as PackedVector3Array).size() > 10, "and the bulbs along the kart track: %d" % (open[0] as PackedVector3Array).size())
		assert_eq((open[1] as PackedColorArray).size(), (open[0] as PackedVector3Array).size(), "a color each")


func test_near_grass_grows_on_lawn_and_not_up_high() -> void:
	var Fx: GDScript = load("res://tests/track/track_fixtures.gd")
	var p: Park = Fx.park(64)
	var kit: MeshKit = MeshKit.new()
	kit.box(Transform3D.IDENTITY, Vector3(0.05, 0.2, 0.05), Color.GREEN)
	fx.set_ground(p.world, kit.build())
	var grass: MultiMeshInstance3D = fx.get_node("NearGrass") as MultiMeshInstance3D
	fx.update(Transform3D(Basis.IDENTITY, Vector3(100, 2, 100)), 10.0, 0.0, 0.05, 0.016, false)
	assert_true(grass.visible, "low over the lawn")
	var full: int = grass.multimesh.instance_count
	var tiles: int = (RideFx.GRASS_TILES * 2 + 1) * (RideFx.GRASS_TILES * 2 + 1)
	assert_eq(full, tiles * RideFx.GRASS_PER_TILE, "every tile round the eye grows tufts")
	# A path across the patch: no grass on it.
	var row: Array = []
	for x: int in range(18, 32):
		row.append([x, 25, 0, -1])
	assert_true(p.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved")).ok, "path laid")
	fx.set_ground(p.world, kit.build())
	fx.update(Transform3D(Basis.IDENTITY, Vector3(100, 2, 100)), 10.0, 0.0, 0.05, 0.016, false)
	assert_eq(grass.multimesh.instance_count, full - 13 * RideFx.GRASS_PER_TILE, "none on the 13 path tiles in reach")
	fx.update(Transform3D(Basis.IDENTITY, Vector3(100, 60, 100)), 10.0, 0.0, 0.05, 0.016, false)
	assert_false(grass.visible, "high up: no near grass")


## The hands take the skin and shirt of the guest in the seat: a new look
## builds them anew in its colors.
func test_hands_wear_the_riders_skin_and_sleeve() -> void:
	var before: PackedColorArray = ((fx.get_node("Hands") as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	fx.set_hand_look(2 | (6 << 2))
	var now: PackedColorArray = ((fx.get_node("Hands") as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var want: PackedColorArray = RideFx._hand_mesh(2 | (6 << 2)).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert_eq(now, want, "the rider's colors")
	assert_ne(now, before, "not the old colors")


func test_lights_fill_in_chunks() -> void:
	var lamps: PackedVector3Array = PackedVector3Array()
	for i: int in 1000:
		lamps.append(Vector3(float(i), 1.0, -5.0))
	fx.clear_glows()
	assert_eq(fx.fill_glows(lamps, PackedColorArray(), 0, 400), 400, "first chunk")
	var mm: MultiMesh = (_node("LightTrails") as MultiMeshInstance3D).multimesh
	assert_eq(mm.instance_count, 1000, "room for all at once")
	assert_eq(mm.visible_instance_count, 400, "only the filled ones drawn")
	assert_eq(fx.fill_glows(lamps, PackedColorArray(), 400, 400), 800, "second chunk")
	assert_eq(fx.fill_glows(lamps, PackedColorArray(), 800, 400), 1000, "the rest")
	assert_true((_node("LightTrails") as MultiMeshInstance3D).multimesh == mm, "the same MultiMesh all along")


func test_grass_warms_ahead() -> void:
	var w: World = World.new()
	w.setup(16, 16, 0)
	fx.set_ground(w, BoxMesh.new())
	assert_false(fx.warm_grass(Vector3(32, 0, 32), 3), "a few tiles a frame")
	var left: int = 0
	while not fx.warm_grass(Vector3(32, 0, 32), 3) and left < 200:
		left += 1
	assert_true(left < 200, "all in after some frames")
