# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Wave 1 looks (docs/design/FEATURES.md): words on boards (F6, F12), a
## coaster's name sign, the mister's spray (F10), scenery that reacts to a
## tap (F11) and a maze layout per ride.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const RideViewScript = preload("res://src/render/ride_view.gd")
const SceneryViewScript = preload("res://src/render/scenery_view.gd")
const PathViewScript = preload("res://src/render/path_view.gd")

var park: Park
var view: ParkView


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


func _show() -> void:
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)


func test_words_are_cleaned_and_cut() -> void:
	assert_eq(WordBoard.clean("  Coasters\nthis\tway  "), "Coasters this way")
	assert_eq(WordBoard.clean("a\u200Bb"), "a b", "hidden characters go")
	assert_eq(WordBoard.clean("x".repeat(60)).length(), WordBoard.MAX_CHARS)
	assert_eq(WordBoard.clean("   "), "")


func test_forty_letters_fit_the_name_board() -> void:
	var name: String = "W".repeat(WordBoard.MAX_CHARS)
	var w: float = WordBoard.words_width(name, RideViewScript.SIGN_W, RideViewScript.SIGN_H)
	assert_true(w <= RideViewScript.SIGN_W - 2.0 * WordBoard.FRAME, "inside the frame: %.2f m" % w)
	var px: float = WordBoard.fit_pixel_size("Hi", RideViewScript.SIGN_W, RideViewScript.SIGN_H)
	var tall: float = px * WordBoard.font().get_height(WordBoard.FONT_PX)
	assert_true(tall <= RideViewScript.SIGN_H, "a short name is not taller than the board")


func test_a_board_changes_its_words_and_has_none_when_empty() -> void:
	var b: WordBoard = WordBoard.make("Night Owl", 3.0, 0.8, Color(0.2, 0.3, 0.8))
	assert_eq(b.letters().size(), 2, "front and back")
	assert_eq(b.letters()[0].text, "Night Owl")
	b.set_words("Night Owl II")
	assert_eq(b.letters()[1].text, "Night Owl II")
	b.set_words("")
	assert_eq(b.letters().size(), 0, "a blank board")
	b.free()


func test_a_coaster_shows_its_name_and_follows_a_rename() -> void:
	park = Fx.park(64)
	var r: Ride = Fx.layout(park, 6, 40, 0, Fx.times("straight", 16))
	_show()
	assert_null(view.rides.sign_of(r.id), "no entrance, no sign")
	r.name = "Night Owl"
	r.entrance = Vector2i(8, 39)
	r.entrance_dir = 0
	view.update_view(0.0, [], 1.0 / 60.0)
	var sign: WordBoard = view.rides.sign_of(r.id)
	assert_not_null(sign)
	assert_eq(sign.words, "Night Owl")
	r.name = "Night Owl Returns"
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_eq(view.rides.sign_of(r.id).words, "Night Owl Returns", "the next frame shows the new name")
	r.paint = PackedInt32Array([-1, -1, -1, 10])
	view.update_view(0.0, [], 1.0 / 60.0)
	var sky: Color = PaintPalette.color_of(10).srgb_to_linear()
	assert_near(view.rides.sign_of(r.id).board_color.b, sky.b, 0.001, "the board takes the train color")


func test_each_maze_gets_a_layout_from_its_id() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var a: Ride = Ride.new()
	a.def = lib.ride("hedge_maze")
	a.id = 3
	var b: Ride = Ride.new()
	b.def = a.def
	b.id = 4
	assert_ne(RideViewScript.ride_params(a).get("seed"), RideViewScript.ride_params(b).get("seed"), "two mazes differ")
	assert_eq(RideViewScript.ride_params(a), RideViewScript.ride_params(a), "the same ride keeps its layout")
	assert_false(a.def.model_params.has("seed"), "the definition is not changed")
	var c: Ride = Ride.new()
	c.def = lib.ride("carousel")
	c.id = 3
	assert_eq(RideViewScript.ride_params(c), c.def.model_params, "other rides keep their params")


func test_misters_spray_only_in_heat() -> void:
	var m: MistView = MistView.new()
	var two: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, Vector3(4, 0, 0))]
	var points: Callable = func() -> Array[Transform3D]: return two
	m.update_view(points, 1, 26)
	assert_eq(m.mister_count(), 2)
	assert_true(m.spraying(), "26 C sprays")
	m.update_view(points, 1, MistView.MIST_C - 1)
	assert_false(m.spraying(), "below 24 C nothing")
	var none: Callable = func() -> Array[Transform3D]: return [] as Array[Transform3D]
	m.update_view(none, 2, 30)
	assert_false(m.spraying(), "no misters, no mist")
	m.free()
	assert_true(PathViewScript.is_mister("queue_mister", null))
	assert_false(PathViewScript.is_mister("bench", null))


func test_reactions_by_kind() -> void:
	assert_eq(SceneryViewScript.reaction_of(null, {"piece": "fountain"}, false), "burst")
	assert_eq(SceneryViewScript.reaction_of(null, {"anim": "windmill"}, false), "spin")
	assert_eq(SceneryViewScript.reaction_of(null, {"anim": "lighthouse"}, false), "flash")
	assert_eq(SceneryViewScript.reaction_of(null, {"piece": "tree"}, false), "shake")
	assert_eq(SceneryViewScript.reaction_of(null, {"piece": "prop"}, false), "hop")
	assert_eq(SceneryViewScript.reaction_of(null, {"piece": "wall"}, true), "", "walls do not react")
	assert_eq(SceneryViewScript.reaction_of(null, {"piece": "roof"}, false), "", "roofs do not react")


func test_a_tap_plays_and_changes_nothing_in_the_park() -> void:
	park = Park.new(DefLoader.new().load_all(), 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	park.finance.cash = 10000000
	var placed: CommandResult = park.execute(WorldArea.scenery_place("fountain_small", 10, 10, 0))
	assert_true(placed.ok, "a fountain")
	_show()
	var before: String = SaveStore.state_hash(park)
	var id: int = -1
	for k: int in park.world.scenery:
		id = k
	assert_eq(view.poke_scenery(id), "burst")
	assert_eq(view.scenery.pokes().get(id, ""), "burst", "it is reacting")
	assert_eq(view.poke_scenery(id), "", "a second tap waits for the first")
	for f: int in 200:
		view.scenery.call("_step_pokes", 1.0 / 60.0)
	assert_true(view.scenery.pokes().is_empty(), "and it ends")
	assert_eq(SaveStore.state_hash(park), before, "the park is the same")
	assert_eq(view.poke_scenery(987654), "", "an unknown id does nothing")


func test_the_lamp_front_reaches_every_lamp_material() -> void:
	ModelStyle.set_lamp_front(Vector2(10.0, 20.0), 30.0)
	for kind: String in ["solid", "ground", "foliage", "halo", "bulb"]:
		assert_eq(ModelStyle.shared(kind).get_shader_parameter("lamp_front"), Vector3(10.0, 20.0, 30.0), kind)
	var own: ShaderMaterial = ShaderMaterial.new()
	ModelStyle.add_lamp_material(own)
	assert_eq(own.get_shader_parameter("lamp_front"), Vector3(10.0, 20.0, 30.0), "a view's own material follows")
	ModelStyle.set_lamp_front(Vector2.ZERO, 1.0e6)
	assert_eq(own.get_shader_parameter("lamp_front"), Vector3(0.0, 0.0, 1.0e6), "all on again")


func test_lamps_come_on_from_the_gate_at_dusk() -> void:
	park = Park.new(DefLoader.new().load_all(), 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	_show()
	var to: Callable = func(pos: int) -> void:
		park.clock.tick += posmod(pos - DayNight.position_at(park.clock.tick), DayNight.CYCLE_TICKS)
		view.update_view(0.0, [], 1.0 / 60.0)
	to.call(2000)
	assert_eq(ModelStyle.lamp_front().z, 1.0e6, "by day nothing holds them back")
	to.call(DayNight.DUSK_START + 10)
	assert_eq(ModelStyle.lamp_front().z, 0.0, "early dusk: none yet")
	to.call(DayNight.DUSK_START + int(ParkView.LAMP_FRONT_DELAY + ParkView.LAMP_FRONT_TICKS * 0.5))
	var half: float = ModelStyle.lamp_front().z
	assert_true(half > 10.0 and half < 1000.0, "half way: %.1f m from the gate" % half)
	var gate: Vector2 = (Vector2(park.world.gate_tile) + Vector2(0.5, 0.5)) * World.TILE
	assert_eq(Vector2(ModelStyle.lamp_front().x, ModelStyle.lamp_front().y), gate, "it starts at the gate")
	to.call(DayNight.NIGHT_START + 100)
	assert_eq(ModelStyle.lamp_front().z, 1.0e6, "at night all are on")
	ModelStyle.set_lamp_front(Vector2.ZERO, 1.0e6)


func test_extras_show_only_when_fitted_and_take_the_paint() -> void:
	park = Park.new(DefLoader.new().load_all(), 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 32, "terrain": "flat", "seed": 3}))
	park.finance.cash = 100000000
	assert_true(park.execute(RideArea.ride_place("carousel", 10, 10, 0)).ok, "placed")
	assert_true(park.execute(RideArea.stall_place("burger_stall", 18, 10, 0)).ok, "placed")
	var rid: int = park.rides.ids[0]
	var sid: int = park.stalls.by_id.keys()[0]
	_show()
	var rm: ModelResult = view.rides.model_of("ride", rid)
	var sm: ModelResult = view.rides.model_of("stall", sid)
	assert_not_null(rm, "ride model")
	var kit: MeshKit = MeshKit.new()
	kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, 0.0)), Vector3(1.0, 0.2, 1.0), Color.WHITE)
	var piece: ArrayMesh = kit.build()
	var spun: int = maxi(rm.parts.size() - 1, -1)
	# Shared models: put the extras on for this test only.
	var keep_r: Dictionary[String, Dictionary] = rm.extras
	var keep_s: Dictionary[String, Dictionary] = sm.extras
	rm.extras = {"bulbs": {"mesh": piece, "parts": [{"mesh": piece, "parent": spun, "pivot": Transform3D.IDENTITY}]}, "show_smoke": {"mesh": piece}, "jets": {"mesh": piece}}
	sm.extras = {"hatch2": {"mesh": piece, "server_xf": Transform3D(Basis.IDENTITY, Vector3(1.0, 0.0, 0.5))}}
	assert_eq(RideViewScript.ride_extras(rm, 0), PackedStringArray(), "nothing fitted")
	assert_eq(RideViewScript.ride_extras(rm, 1 | 2), PackedStringArray(["bulbs", "show_smoke"]), "lights and effects")
	assert_eq(RideViewScript.ride_extras(rm, 4), PackedStringArray(), "padded seats the model lacks")
	var r: Ride = park.rides.ride(rid)
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_null(view.rides.extra_of("ride", rid, "bulbs"), "not fitted, not drawn")
	r.extras = 1
	r.paint = PackedInt32Array([2, 1, 0, 0])
	view.update_view(0.0, [], 1.0 / 60.0)
	var bulbs: Node3D = view.rides.extra_of("ride", rid, "bulbs")
	assert_not_null(bulbs, "lights fitted, bulbs drawn")
	assert_null(view.rides.extra_of("ride", rid, "show_smoke"), "effects not fitted")
	var mi: MeshInstance3D = bulbs as MeshInstance3D
	assert_eq(mi.get_instance_shader_parameter("paint_code"), ModelStyle.paint_code(r.paint), "paint reaches the extra")
	var s: Stall = park.stalls.by_id[sid]
	var lamps: int = view.rides.lamp_points.size()
	s.counters = 2
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_not_null(view.rides.extra_of("stall", sid, "hatch2"), "second counter drawn")
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_eq(view.rides.lamp_points.size(), lamps + 1, "and lit")
	r.extras = 0
	view.update_view(0.0, [], 1.0 / 60.0)
	assert_null(view.rides.extra_of("ride", rid, "bulbs"), "taken off again")
	rm.extras = keep_r
	sm.extras = keep_s
