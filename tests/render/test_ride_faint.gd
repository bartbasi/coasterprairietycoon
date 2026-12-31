# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A ride being moved is drawn faint where it stands (ParkView.set_ride_faint):
## every part of that ride and its gates on the model material, nothing of
## another ride, and whole again once it is let go. A coaster's track stays
## faint while its pieces are drawn again. The faint material follows the
## model material's light.

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, ScenarioDef.make_sandbox({"size": 48, "terrain": "flat", "seed": 3}))
	park.finance.cash += 100000000
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	if view != null:
		view.queue_free()
		view.free()
		view = null


func _flat(def_id: String, x: int, y: int) -> int:
	var r: CommandResult = park.execute(RideArea.ride_place(def_id, x, y, 0))
	assert_true(r.ok, r.error)
	return int(r.data.get("id", 0))


func _coaster(x: int, y: int) -> int:
	var w: World = park.world
	var st: CommandResult = park.execute(TrackArea.track_start("junior_coaster", x, y, w.tile_low(Vector2i(x, y)), 1, 4))
	assert_true(st.ok, st.error)
	var id: int = int(st.data["id"])
	for i: int in 6:
		assert_true(park.execute(TrackArea.track_build(id, true, "straight")).ok)
	return id


func _frames(n: int) -> void:
	for i: int in n:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		view.tracks.finish_now()


## Every drawn thing under n: [faint ones, ones on the model material].
func _count(n: Node) -> Vector2i:
	var out: Vector2i = Vector2i.ZERO
	if n is GeometryInstance3D:
		var m: Material = (n as GeometryInstance3D).material_override
		if m == ModelStyle.faint() or m == ModelStyle.faint(true):
			out.x += 1
		elif m == ModelStyle.shared("solid"):
			out.y += 1
	for c: Node in n.get_children():
		out += _count(c)
	return out


func _ride_node(id: int) -> Node3D:
	return view.rides._rides[id].node if view.rides._rides.has(id) else null


func _track_node(id: int) -> Node3D:
	return view.tracks._rides[id].node if view.tracks._rides.has(id) else null


func test_a_moved_flat_ride_is_faint_and_others_are_not() -> void:
	var a: int = _flat("carousel", 10, 10)
	var b: int = _flat("carousel", 22, 10)
	_frames(3)
	assert_not_null(_ride_node(a), "the ride is drawn")
	view.set_ride_faint(a)
	var got: Vector2i = _count(_ride_node(a))
	assert_true(got.x > 0, "its parts are faint")
	assert_eq(got.y, 0, "all of them")
	assert_eq(_count(_ride_node(b)).x, 0, "the other ride stays whole")
	assert_eq(view.faint_ride(), a)
	view.set_ride_faint(0)
	assert_eq(_count(_ride_node(a)).x, 0, "whole again once let go")
	assert_eq(view.faint_ride(), 0)


func test_a_moved_coaster_keeps_its_track_faint_while_drawn_again() -> void:
	var id: int = _coaster(8, 20)
	var other: int = _coaster(8, 30)
	_frames(3)
	assert_not_null(_track_node(id), "the coaster is drawn")
	view.set_ride_faint(id)
	assert_true(_count(_track_node(id)).x > 0, "its track is faint")
	var mi: MeshInstance3D = _first_faint(_track_node(id))
	assert_eq(mi.material_override if mi != null else null, ModelStyle.faint(true), "with the stronger track material")
	# A piece more: the track is drawn again, and stays faint.
	assert_true(park.execute(TrackArea.track_build(id, true, "straight")).ok)
	_frames(3)
	var got: Vector2i = _count(_track_node(id))
	assert_true(got.x > 0, "still faint after it is drawn again")
	assert_eq(got.y, 0, "every part of it")
	assert_eq(_count(_track_node(other)).x, 0, "the other coaster stays whole")
	view.set_ride_faint(0)
	assert_eq(_count(_track_node(id)).x, 0, "whole again")


func test_the_faint_material_follows_the_light() -> void:
	var a: int = _flat("carousel", 10, 10)
	_frames(2)
	view.set_ride_faint(a)
	ModelStyle.set_night(0.8)
	_frames(1)
	assert_near(float(ModelStyle.faint().get_shader_parameter("night")), 0.8, 0.001, "night came over")
	ModelStyle.set_night(0.0)
	_frames(1)
	assert_near(float(ModelStyle.faint().get_shader_parameter("night")), 0.0, 0.001, "and day")


## The first drawn thing under n on a faint material, or null.
func _first_faint(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		var m: Material = (n as MeshInstance3D).material_override
		if m == ModelStyle.faint() or m == ModelStyle.faint(true):
			return n as MeshInstance3D
	for c: Node in n.get_children():
		var got: MeshInstance3D = _first_faint(c)
		if got != null:
			return got
	return null


func test_track_is_stronger_than_a_ride_and_both_follow_the_light() -> void:
	ModelStyle.sync_faint()
	assert_true(float(ModelStyle.faint(true).get_shader_parameter("faint_alpha")) > 0.5, "track about half")
	assert_eq(ModelStyle.faint().get_shader_parameter("faint_alpha"), null, "a ride keeps the shader's 0.38")
	ModelStyle.set_night(0.6)
	ModelStyle.sync_faint()
	assert_near(float(ModelStyle.faint(true).get_shader_parameter("night")), 0.6, 0.001)
	ModelStyle.set_night(0.0)
	ModelStyle.sync_faint()
