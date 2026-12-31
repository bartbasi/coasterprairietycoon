# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A ride's tunnel from the seat (src/render/underground_view.gd): rough
## rock walls and stone rings on High, plain walls on Low, the rider's car
## carrying its own light in a tunnel only while riding, and the ridden
## ride's station thinning out near the eye (ModelStyle.near_fade()), and no
## rain, snow or wind streaks before the eye under its station's roof.

const UndergroundView = preload("res://src/render/underground_view.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Z: int = 12
const TROW: int = 34

static var _lib: DefLibrary

var view: UndergroundView


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func after_each() -> void:
	if view != null:
		view.free()
		view = null
	ModelStyle.set_underground(false)


## A flat park with a hill and a junior coaster's track straight through it.
func _park() -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, Z)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.add(p, "L01", 100000000)
	assert_true(p.execute(LandArea.level(Rect2i(20, 24, 10, 14), 30)).ok, "the hill")
	p.world.underground = true
	var start: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 8, TROW, Z, 1, 4))
	assert_true(start.ok, start.error)
	var r: Ride = p.rides.ride(int(start.data["id"]))
	for i: int in 40:
		if floori(r.track.end_position(true).x / World.TILE) >= 36:
			break
		assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	return p


func _show(p: Park, low: bool) -> int:
	if view != null:
		view.free()
	view = UndergroundView.new()
	view.low = low
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.setup(p, ModelStyle.new())
	return view.triangles()


func test_high_tunnels_have_rings_and_rough_rock_and_low_ones_stay_plain() -> void:
	var p: Park = _park()
	var high: int = _show(p, false)
	var low: int = _show(p, true)
	assert_true(high > low * 2, "rings, rows and rock on High: %d triangles against %d on Low" % [high, low])
	# The rock: corners pushed in or out on High, the same corner on both
	# faces that share it, the floor flat, nothing on Low.
	view.low = false
	var c: Vector3 = Vector3(100.0, 13.0, 136.0)
	var pushed: int = 0
	for k: int in 12:
		var s: Vector2 = Vector2(1.75, 0.3 + 0.2 * float(k))
		var at: Vector3 = view._wall_at(c + Vector3(float(k) * 0.9, 0.0, 0.0), Vector3(0, 0, 1), s, Vector2(-1.0, 0.0), 0.7)
		var plain: Vector3 = c + Vector3(float(k) * 0.9, 0.0, 0.0) + Vector3(0, 0, 1) * s.x + Vector3.UP * s.y
		assert_true(at.distance_to(plain) <= UndergroundView.ROUGH_M + 0.001, "a little, never more than ROUGH_M")
		if at.distance_to(plain) > 0.005:
			pushed += 1
		assert_eq(at, view._wall_at(c + Vector3(float(k) * 0.9, 0.0, 0.0), Vector3(0, 0, 1), s, Vector2(-1.0, 0.0), 0.7), "the same corner every time")
	assert_true(pushed >= 6, "most corners move: %d of 12" % pushed)
	var floor_at: Vector3 = view._wall_at(c, Vector3(0, 0, 1), Vector2(1.75, -0.7), Vector2(0.0, 1.0), 0.7)
	assert_eq(floor_at, c + Vector3(0.0, -0.7, 1.75), "the floor stays flat")
	view.low = true
	var flat: Vector3 = view._wall_at(c, Vector3(0, 0, 1), Vector2(1.75, 1.1), Vector2(-1.0, 0.0), 0.7)
	assert_eq(flat, c + Vector3(0.0, 1.1, 1.75), "Low keeps plain walls")


func test_the_riders_light_only_reaches_the_tunnel_while_riding_in_a_digging_park() -> void:
	ModelStyle.set_underground(false)
	ModelStyle.set_underground_eye(Vector3(1, 2, 3), 1.0)
	var m: ShaderMaterial = ModelStyle.shared("solid")
	var off: Variant = m.get_shader_parameter("ug_eye")
	assert_true(off == null or (off as Vector4).w == 0.0, "no light in a park without digging")
	ModelStyle.set_underground(true)
	ModelStyle.set_underground_eye(Vector3(1, 2, 3), 1.0)
	assert_eq(m.get_shader_parameter("ug_eye"), Vector4(1, 2, 3, 1), "the eye and its light")
	ModelStyle.set_underground_eye(Vector3.ZERO, 0.0)
	assert_eq((m.get_shader_parameter("ug_eye") as Vector4).w, 0.0, "off once off the ride")


func test_the_ridden_rides_station_thins_out_near_the_eye_and_comes_back() -> void:
	var park: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	var coaster: Ride = Fx.layout(park, 6, 40, 0, ids)
	assert_not_null(coaster, "coaster built")
	var pv: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(pv)
	pv.show_park(park)
	park.rides.start_test(park, coaster, false)
	pv.ride_camera().reduce_motion = true
	pv.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	var rides: Dictionary = pv.tracks.get("_rides")
	var station: MeshInstance3D = (rides[coaster.id] as RefCounted).get("station")
	assert_not_null(station, "the coaster has a station")
	var plain: Material = station.material_override
	assert_true(pv.start_ride_view(coaster.id), "ride view starts")
	for i: int in 40:
		park.tick()
		pv.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	assert_eq(station.material_override, ModelStyle.near_fade(), "thins out near the eye while riding")
	var eye: Vector4 = ModelStyle.near_fade().get_shader_parameter("near_fade_eye")
	assert_true(Vector3(eye.x, eye.y, eye.z).distance_to(pv.ride_camera().eye().origin) < 0.01, "around the eye")
	pv.stop_ride_view(false)
	pv.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	assert_eq(station.material_override, plain, "whole again off the ride")
	pv.queue_free()
	pv.free()


func test_no_rain_or_wind_streaks_in_front_of_the_eye_under_the_station_roof() -> void:
	var park: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	var coaster: Ride = Fx.layout(park, 6, 40, 0, ids)
	assert_not_null(coaster, "coaster built")
	var pv: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(pv)
	pv.show_park(park)
	park.rides.start_test(park, coaster, false)
	pv.ride_camera().reduce_motion = true
	pv.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	assert_false(pv.weather.sheltered, "out in the open from the map")
	assert_true(pv.start_ride_view(coaster.id), "ride view starts")
	# No ticks: the train waits in its station while the eye comes down.
	for i: int in 12:
		pv.update_view(0.0, park.events.drain(), 0.5)
	assert_true(pv.ride_camera().seated(), "in the seat")
	assert_true(pv.weather.sheltered, "under the station's roof: no rain or snow")
	assert_true(pv.ride_camera().fx.sheltered, "and no wind streaks")
	pv.stop_ride_view(false)
	pv.update_view(0.0, park.events.drain(), 0.5)
	assert_false(pv.weather.sheltered, "open again off the ride")
	pv.queue_free()
	pv.free()


func _defines(path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		var t: String = line.strip_edges()
		if t.begins_with("#define "):
			out.append(t.substr(8).strip_edges())
	return out


## The station's dots are only drawn in a perspective picture: the sun's
## shadow pass is orthographic, so the station's shadow stays whole. And the
## station shader and the ride camera's near grass share no define of their
## own (both once used NEAR_FADE, which put each one's code into the other).
func test_the_station_fade_keeps_its_shadow_and_its_own_define() -> void:
	var inc: String = FileAccess.get_file_as_string("res://shaders/solid.gdshaderinc")
	var blocks: PackedStringArray = inc.split("#ifdef STATION_FADE")
	assert_eq(blocks.size(), 3, "two STATION_FADE blocks: the uniform and the dots")
	assert_true(blocks[1].substr(0, blocks[1].find("#endif")).contains("uniform vec4 near_fade_eye"), "the uniform block")
	var dots: String = blocks[2].substr(0, blocks[2].find("#endif"))
	assert_true(dots.contains("discard"), "the dots block")
	var cond: String = dots.substr(dots.find("if ("), dots.find("discard") - dots.find("if ("))
	assert_true(cond.contains("PROJECTION_MATRIX[3][3] < 0.5"), "the discard waits on a perspective picture: %s" % cond)
	var station: PackedStringArray = _defines("res://shaders/solid_near.gdshader")
	var grass: PackedStringArray = _defines("res://shaders/ride_grass.gdshader")
	assert_true(station.has("STATION_FADE"), "the station shader turns on its block")
	for d: String in station:
		if d != "NO_GROUND":
			assert_false(grass.has(d), "the near grass does not define %s" % d)
	for d: String in grass:
		if d != "NO_GROUND":
			assert_false(station.has(d), "the station shader does not define %s" % d)
