# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Night, dusk and fireworks in the park view: the light map lights what is
## near lamps, dusk is warm and night is a moonlit blue, coaster and string
## lights show only at night, and fireworks stay inside their spark pool,
## draw every kind differently, flash the park and soften with reduce motion.
## None of it changes the park.

const FireworksView = preload("res://src/render/fireworks_view.gd")
const NightLights = preload("res://src/render/night_lights.gd")

var park: Park
var view: ParkView


## A round track 100 m long, 15 m up, for the coaster lights.
class LoopTrack extends TrackRide:
	func length() -> float:
		return 100.0

	func frame_at_distance(d: float) -> Transform3D:
		var a: float = d / 100.0 * TAU
		var p: Vector3 = Vector3(40.0 + cos(a) * 16.0, 15.0, 40.0 + sin(a) * 16.0)
		return Transform3D(Basis(Vector3.UP, -a), p)


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	ModelStyle.set_motion(1.0)
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.set_night(0.0)
	view.queue_free()
	view.free()
	ModelStyle.set_motion(1.0)


func test_dusk_is_warm_and_night_is_a_moonlit_blue() -> void:
	# The view's golden hour (set from the clock) lays the dusk colors over
	# the day before the sim's dusk begins; without it the curve is plain.
	ModelStyle.set_golden(1.0)
	assert_true(ModelStyle.dusk(0.0) > 0.9, "the golden hour warms a full day")
	ModelStyle.set_golden(0.0)
	assert_near(ModelStyle.dusk(0.0), 0.0, 0.001)
	assert_near(ModelStyle.dusk(1.0), 0.0, 0.001)
	assert_true(ModelStyle.dusk(0.35) > 0.9, "dusk shows most a third of the way in")
	var horizon: Color = ModelStyle.sky_bottom_at(0.35)
	assert_true(horizon.r > horizon.b, "a warm horizon at dusk")
	var sky: Color = ModelStyle.sky_top_at(1.0)
	assert_true(sky.b > sky.r and sky.b > sky.g, "a blue sky at night")
	assert_true(ModelStyle.sun_elevation_at(0.35) < 25.0, "a low sun and long shadows at dusk")
	assert_true(ModelStyle.sun_energy_at(1.0) >= 0.35, "the moon still lights the land")
	var moon: Color = ModelStyle.sun_color_at(1.0)
	assert_true(moon.b > moon.r, "moonlight is cool")


func test_dusk_and_dawn_have_their_own_colors() -> void:
	ModelStyle.set_golden(0.0)
	for n: float in [0.25, 0.5]:
		assert_true(ModelStyle.night_grade(n, false).w < 0.05, "the land keeps its own color at dusk %s" % n)
		assert_true(ModelStyle.night_grade(n, true).w < 0.05, "and at dawn %s" % n)
		var gold: Color = ModelStyle.sun_color_at(n, 0)
		assert_true(gold.r > gold.g and gold.g > gold.b, "a golden sun at dusk %s" % n)
		assert_true(ModelStyle.sun_energy_at(n, 0) >= 0.9, "dusk stays bright at %s" % n)
		var dawn_sun: Color = ModelStyle.sun_color_at(n, 1)
		assert_true(dawn_sun.b > gold.b, "the dawn sun is paler and cooler at %s" % n)
	var dusk: Vector4 = ModelStyle.night_grade(0.75, false)
	var dawn: Vector4 = ModelStyle.night_grade(0.75, true)
	assert_true(dusk.x > dawn.x, "late dusk leans violet, late dawn blue")
	assert_true(ModelStyle.sky_bottom_at(0.5, 0).r > ModelStyle.sky_bottom_at(0.5, 1).r * 0.98, "the dusk horizon is the warmer one")
	assert_eq(ModelStyle.night_grade(0.0, false).w, 0.0, "day is not graded")
	assert_true(ModelStyle.night_grade(1.0, false).z > 1.0, "night is moonlit blue")


func test_the_view_reads_dawn_from_the_clock() -> void:
	park.clock.tick = DayNight.DAWN_START + 100
	view.set_night(0.5)
	assert_true(ModelStyle.dawn(), "dawn phase gives dawn colors")
	park.clock.tick = DayNight.DUSK_START + 100
	view.set_night(0.5)
	assert_false(ModelStyle.dawn(), "dusk phase gives dusk colors")
	view.set_night(0.5, 1)
	assert_true(ModelStyle.dawn(), "a capture can ask for dawn by hand")
	view.set_night(0.0, 0)


func test_lamps_light_the_map_near_them_and_rides_add_color() -> void:
	var lv: Node = view.lighting
	var p: Vector3 = Vector3(40.0, 3.0, 40.0)
	var q: Vector3 = Vector3(100.0, 3.0, 100.0)
	lv.map_size = Vector2(park.world.width, park.world.height) * World.TILE
	lv.set_lamps(PackedVector3Array([p, q]), Callable(), 1)
	var tex: Texture2D = ModelStyle.shared("ground").get_shader_parameter("night_light")
	assert_not_null(tex, "the ground reads the light map")
	assert_eq(ModelStyle.shared("water").get_shader_parameter("night_light"), tex, "and so does the water")
	var img: Image = lv.light_image
	var at: Color = img.get_pixel(int(p.x * 0.5), int(p.z * 0.5))
	var far: Color = img.get_pixel(int(70.0 * 0.5), int(70.0 * 0.5))
	assert_true(at.r > 0.3 and at.r > at.b, "warm light at a lamp")
	assert_near(far.r + far.g + far.b, 0.0, 0.01, "dark between lights")
	assert_near(at.a * 64.0, 3.0, 0.5, "the light map knows the lamp height")
	var warm: Color = lv.light_color(0)
	var ride: Color = lv.light_color(1)
	assert_false(warm.is_equal_approx(ride), "ride lights take their own color")


func test_coaster_and_string_lights_show_only_at_night() -> void:
	var nl: NightLights = view.night_lights
	nl.set_path_lamps(PackedVector3Array([Vector3(10, 3, 10), Vector3(18, 3, 10), Vector3(26, 3, 10), Vector3(90, 3, 90)]))
	var strings: int = nl.bulb_count()
	assert_true(strings > 10, "strings of bulbs between lamps in a row")
	var track: LoopTrack = LoopTrack.new()
	var bulbs: MultiMeshInstance3D = nl._track_bulbs(1, track)
	var count: int = bulbs.multimesh.instance_count
	assert_eq(count, int(100.0 / NightLights.TRACK_STEP) * 2, "bulbs on both rails all the way round")
	var bp: Array = NightLights.track_bulb_points(track)
	var pts: PackedVector3Array = bp[0]
	var ds: PackedFloat32Array = bp[1]
	assert_true(ds[18] > ds[0], "each bulb knows how far along the track it is, for the running lights")
	assert_near(pts[0].distance_to(pts[1]), NightLights.TrackLooks.GAUGE + 0.28, 0.01, "one bulb on each rail")
	assert_near(pts[0].y, 15.0 + NightLights.TrackLooks.LIFT + 0.08, 0.01, "on the drawn rail")
	view.set_night(0.0)
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_false(nl.visible, "hidden by day")
	view.set_night(1.0)
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_true(nl.visible, "shown at night")


func test_every_firework_kind_has_its_own_shape() -> void:
	var fw: FireworksView = view.fireworks
	var at: Vector3 = Vector3(60.0, 40.0, 60.0)
	var shapes: Dictionary[String, String] = {}
	for kind: String in FireworksView.KINDS:
		fw.setup()
		fw.launch(kind, Color("#FF4D5E"), Color("#FFD24A"), at, 10.0, 7, 0)
		var n: int = 0
		var up: float = 0.0
		var flat: float = 0.0
		var life: float = 0.0
		for i: int in FireworksView.SPARK_CAP:
			if fw.spark_life[i] <= 0.0:
				continue
			var v: Vector3 = fw.spark_velocity[i]
			n += 1
			up += v.y
			flat += absf(v.normalized().y)
			life += fw.spark_life[i]
		assert_true(n > 0, kind + " makes sparks")
		shapes[kind] = "%d|%.0f|%.1f|%.1f" % [n, up / n, flat / n * 10.0, life / n * 10.0]
	var seen: Dictionary[String, bool] = {}
	for kind: String in shapes:
		assert_false(seen.has(shapes[kind]), kind + " differs from the others")
		seen[shapes[kind]] = true


func test_fireworks_stay_inside_the_pool_and_follow_game_time() -> void:
	var fw: FireworksView = view.fireworks
	var cap: int = fw._sparks.multimesh.instance_count
	assert_eq(cap, FireworksView.SPARK_CAP)
	for i: int in 120:
		fw.launch("peony", Color.RED, Color.WHITE, Vector3(50, 40, 50), 10.0, i, 0)
	assert_eq(fw._sparks.multimesh.instance_count, cap, "a busy sky never grows the pool")
	view.update_view(0.0, [], 1.0 / 60.0)
	var mat: ShaderMaterial = fw._spark_mat
	assert_near(float(mat.get_shader_parameter("now")), FireworksView.game_seconds(park.clock.tick, 0.0), 0.0001, "the sky runs on game time")


func test_a_burst_flashes_the_park_softly_with_reduce_motion() -> void:
	var fw: FireworksView = view.fireworks
	fw.launch("peony", Color("#FFFFFF"), Color("#FFFFFF"), Vector3(60, 40, 60), 10.0, 3, 0)
	var burst_t: float = (40.0 - park.world.ground_at(60, 60)) / 10.0 * FireworksView.RISE_PER_10M + 0.4
	fw.set_time(burst_t + 0.1, 1.0)
	var bright: Vector4 = ModelStyle.shared("ground").get_shader_parameter("burst_light")
	assert_true(bright.w > 0.3, "the burst lights the park")
	assert_eq(ModelStyle.shared("water").get_shader_parameter("burst_light"), bright, "and the water")
	fw.set_time(burst_t + 0.1, 0.0)
	var soft: Vector4 = ModelStyle.shared("ground").get_shader_parameter("burst_light")
	assert_true(soft.w < bright.w * 0.6, "softer with reduce motion")
	fw.set_time(burst_t + 5.0, 1.0)
	var after: Vector4 = ModelStyle.shared("ground").get_shader_parameter("burst_light")
	assert_near(after.w, 0.0, 0.0001, "the flash is gone")


func test_night_and_fireworks_never_change_the_park() -> void:
	var before: Dictionary = park.world.to_dict()
	var tick: int = park.clock.tick
	view.set_night(1.0)
	view.fireworks.launch("palm", Color.RED, Color.GOLD, Vector3(50, 40, 50), 10.0, 1, 0)
	for f: int in 10:
		view.update_view(0.0, [], 1.0 / 60.0)
	assert_eq(park.clock.tick, tick)
	assert_eq(park.world.to_dict(), before)


func test_the_golden_hour_comes_before_dusk_and_lingers_after_dawn() -> void:
	var day: int = DayNight.CYCLE_TICKS
	assert_near(ParkView.golden_at(day + 3000), 0.0, 0.001, "midday is plain")
	assert_true(ParkView.golden_at(day + DayNight.DUSK_START - 300) > 0.5, "gold before the dusk")
	assert_near(ParkView.golden_at(day + DayNight.DUSK_START + 100), 1.0, 0.001, "and all through it")
	assert_true(ParkView.golden_at(day + 100) > 0.5, "a pink morning just after dawn")
	assert_near(ParkView.golden_at(100), 0.0, 0.001, "a new park opens in clear bright day")
	assert_near(ParkView.golden_at(day + 1200), 0.0, 0.001, "gone by mid morning")
	# Only the view changes: the sim's phases stay where they are.
	assert_eq(DayNight.phase_at(day + DayNight.DUSK_START - 300), DayNight.Phase.DAY)
