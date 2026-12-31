# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The chalkboard of today's special (FEATURES F22): every food and drink
## stall model can carry the board, asked for with "special_board", as an
## extra that stands on its own tile on the guest side, clear of the rest of
## the model and its second counter; plain models have none. The view builds
## it on a worker for the special's stall only, follows a new special, a
## demolished stall and a loaded save, puts a star in place of the balloon
## under a cover or with something over the tile in front, and never changes
## the park.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const SpecialBoard: GDScript = preload("res://src/models/stalls/special_board.gd")
const SpecialBoardView = preload("res://src/render/special_board_view.gd")

var style: ModelStyle = ModelStyle.new()


func _stall(p: Park, def_id: String, x: int, rot: int = 2) -> Stall:
	# The path in front of the stall, on the side it faces.
	var d: Vector2i = World.DIRS[posmod(rot, 4)]
	var front: Vector2i = Vector2i(x, 5) + d
	var side: Vector2i = Vector2i(-d.y, d.x)
	Fakes.lay(p, [front, front + side], PathNode.KIND_PATH)
	var result: CommandResult = p.execute(RideArea.stall_place(def_id, x, 5, rot))
	assert_true(result.ok, result.error)
	var s: Stall = p.stalls.stall(int(result.data["id"]))
	s.def.model = def_id
	return s


func _next_day(p: Park) -> void:
	p.clock.tick = (p.clock.day_count() + 1) * SimClock.TICKS_PER_DAY - 1
	p.tick()


func _view(p: Park) -> SpecialBoardView:
	var v: SpecialBoardView = SpecialBoardView.new()
	v.setup(p, style)
	return v


## Runs the view until the board is built (it builds on a worker).
func _settle(v: SpecialBoardView) -> void:
	for i: int in 3:
		v.update_view()
		v.finish_now()
	v.update_view()


func _center(s: Stall) -> Vector3:
	return Vector3(s.tile.x * World.TILE + 2.0, float(s.base_z), s.tile.y * World.TILE + 2.0)


func test_every_food_and_drink_stall_has_the_board_and_nothing_else_does() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var food: Array[String] = []
	for id: String in lib.stalls:
		var d: StallDef = lib.stalls[id]
		if d.kind == "food" or d.kind == "drink":
			food.append(d.model)
	food.sort()
	var listed: Array[String] = SpecialBoard.IDS.duplicate()
	listed.sort()
	assert_eq(listed, food, "the board list is the food and drink stalls")
	for id: String in ["restroom", "hat_shop", "balloon_shop", "info_kiosk", "first_aid"]:
		var res: ModelResult = ModelRegistry.build(id, {"special_board": "balloon"}, style)
		assert_false(res.extras.has("special_board"), id)
	var low: ModelResult = ModelRegistry.build("burger_stall", {"low": true, "special_board": "balloon"}, style)
	assert_false(low.extras.has("special_board"), "the low model has none")


func test_the_board_stands_on_the_guest_side_clear_of_the_stall() -> void:
	for id: String in SpecialBoard.IDS:
		var res: ModelResult = ModelRegistry.build(id, {"special_board": "balloon"}, style)
		assert_true(res.extras.has("special_board"), id)
		var e: Dictionary = res.extras["special_board"]
		var mesh: ArrayMesh = e["mesh"]
		assert_eq(mesh.get_surface_count(), 1, "one surface: " + id)
		var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		# The board on the tile; only the balloon and its string reach over the path.
		var lo: Vector3 = Vector3(INF, INF, INF)
		var hi: Vector3 = -lo
		var top: Vector3 = -lo
		for p: Vector3 in v:
			top = top.max(p)
			if p.y < 1.4:
				lo = lo.min(p)
				hi = hi.max(p)
		assert_true(lo.x >= -2.0 and hi.x <= 2.0 and lo.z >= -2.0 and hi.z <= 2.0, "on its own tile: %s %s %s" % [id, lo, hi])
		assert_true(lo.y >= -0.01, "on the ground: " + id)
		assert_true(lo.z > 1.4, "in front of the counter: %s %s" % [id, lo])
		assert_true(top.x <= 2.0 and top.z <= 3.3, "the balloon stays near: %s %s" % [id, top])
		assert_eq(str(e["look"]), "balloon", "every stall has room for the balloon: " + id)
		assert_true(absf((e["at"] as Transform3D).origin.x) >= 0.85, "beside the serving spot: " + id)
		# Clear of every part, the second counter included.
		var kit: MeshKit = MeshKit.new()
		SpecialBoard.board(kit, MeshKit.new(), str(e["look"]))
		assert_true(SpecialBoard._free(e["at"] as Transform3D, SpecialBoard._pieces(kit), SpecialBoard._boxes(res)), "nothing in the way: " + id)
		assert_true(res.extras.has("hatch2"), id)
		assert_true(v.size() / 3 < 4000, "a light board: %s %d" % [id, v.size() / 3])


func test_no_special_draws_nothing() -> void:
	var p: Park = Fakes.park()
	var _s: Stall = _stall(p, "burger_stall", 5)
	var v: SpecialBoardView = _view(p)
	_settle(v)
	assert_false(v.board().visible)
	assert_null(v.board().mesh)
	v.free()


func test_the_board_comes_and_goes_with_the_special() -> void:
	var p: Park = Fakes.park()
	var a: Stall = _stall(p, "burger_stall", 5)
	var b: Stall = _stall(p, "soft_drink_stall", 10)
	var v: SpecialBoardView = _view(p)
	assert_true(p.execute(ParkArea.stall_special(a.id)).ok)
	_settle(v)
	assert_true(v.board().visible, "the special shows its board")
	assert_not_null(v.board().mesh)
	assert_eq((v.board().mesh as ArrayMesh).get_surface_count(), 1, "one draw")
	assert_eq(v.board().material_override, style.material(), "the shared material")
	assert_true(v.board().position.distance_to(_center(a)) < 0.01)
	_next_day(p)
	assert_true(p.execute(ParkArea.stall_special(b.id)).ok)
	_settle(v)
	assert_true(v.board().visible)
	assert_true(v.board().position.distance_to(_center(b)) < 0.01, "it moves to the new special")
	assert_true(p.execute(RideArea.stall_demolish(b.id)).ok)
	v.update_view()
	assert_false(v.board().visible, "gone with the stall")
	v.free()


func test_a_loaded_save_shows_the_board() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	p.execute(ParkArea.stall_special(s.id))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(p.stalls.to_dict()))
	var q: Park = Fakes.park()
	q.clock.tick = p.clock.tick
	assert_true(q.stalls.from_dict(q, saved))
	q.stalls.by_id[s.id].def.model = "burger_stall"
	var v: SpecialBoardView = _view(q)
	_settle(v)
	assert_true(v.board().visible)
	v.free()


func test_the_board_faces_the_guests_in_all_four_directions() -> void:
	for rot: int in 4:
		var p: Park = Fakes.park()
		var s: Stall = _stall(p, "burger_stall", 5, rot)
		p.execute(ParkArea.stall_special(s.id))
		var v: SpecialBoardView = _view(p)
		_settle(v)
		var mesh: ArrayMesh = v.board().mesh
		var pts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var d: Vector2i = World.DIRS[rot]
		var front: Vector3 = Vector3(d.x, 0.0, d.y)
		var c: Vector3 = _center(s)
		for k: int in range(0, pts.size(), 97):
			var w: Vector3 = v.board().transform * pts[k]
			assert_true((w - c).dot(front) > 1.4, "guest side, rot %d" % rot)
			if w.y < c.y + 1.4:
				assert_true(absf(w.x - c.x) <= 2.0 and absf(w.z - c.z) <= 2.0, "own tile, rot %d" % rot)
		v.free()


func test_far_out_it_is_left_out() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	p.execute(ParkArea.stall_special(s.id))
	var v: SpecialBoardView = _view(p)
	_settle(v)
	v.set_level(2)
	assert_false(v.board().visible)
	v.set_level(1)
	assert_true(v.board().visible)
	v.free()


func test_the_view_never_changes_the_park() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	p.execute(ParkArea.stall_special(s.id))
	var before: String = JSON.stringify(p.stalls.to_dict())
	var v: SpecialBoardView = _view(p)
	_settle(v)
	assert_eq(JSON.stringify(p.stalls.to_dict()), before)
	v.free()


func test_plain_stall_models_build_no_board() -> void:
	for id: String in SpecialBoard.IDS:
		var res: ModelResult = ModelRegistry.build(id, {}, style)
		assert_false(res.extras.has("special_board"), id)
		assert_false(res.has_meta("special_hero"), id)


func test_star_is_the_first_look_asked_for() -> void:
	var res: ModelResult = ModelRegistry.build("burger_stall", {"special_board": "star"}, style)
	assert_eq(str((res.extras["special_board"] as Dictionary)["look"]), "star")


func test_a_covered_stall_gets_the_star() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	# A path 4 m over the stall, as the ride view's low model sees it.
	p.world.add_element(s.tile, World.EL_PATH, 900, s.base_z + 4, s.base_z + 5)
	p.execute(ParkArea.stall_special(s.id))
	var v: SpecialBoardView = _view(p)
	_settle(v)
	assert_true(v.board().visible)
	assert_eq(v.shown_look(), "star")
	v.free()


func test_a_track_built_later_over_the_path_in_front_changes_the_look() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	p.execute(ParkArea.stall_special(s.id))
	var v: SpecialBoardView = _view(p)
	_settle(v)
	assert_eq(v.shown_look(), "balloon")
	var balloon: ArrayMesh = v.board().mesh
	var front: Vector2i = s.tile + World.DIRS[s.rot]
	p.world.add_element(front, World.EL_TRACK, 901, s.base_z + 2, s.base_z + 3)
	_settle(v)
	assert_eq(v.shown_look(), "star")
	assert_true(v.board().visible)
	assert_ne(v.board().mesh, balloon, "a new board without the balloon")
	# Taken away again, the balloon comes back (the path on the ground in
	# front leaves it alone). A raised path in front gives the star.
	p.world.remove_elements(World.EL_TRACK, 901)
	_settle(v)
	assert_eq(v.shown_look(), "balloon")
	p.world.add_element(front, World.EL_PATH, 902, s.base_z + 3, s.base_z + 6)
	_settle(v)
	assert_eq(v.shown_look(), "star")
	v.free()


func test_no_special_builds_nothing_and_a_new_special_lets_the_old_board_go() -> void:
	var p: Park = Fakes.park()
	var a: Stall = _stall(p, "burger_stall", 5)
	var b: Stall = _stall(p, "soft_drink_stall", 10)
	var v: SpecialBoardView = _view(p)
	v.update_view()
	assert_null(v._job, "no special, no build")
	p.execute(ParkArea.stall_special(a.id))
	_settle(v)
	var old: ArrayMesh = v.board().mesh
	assert_not_null(old)
	_next_day(p)
	p.execute(ParkArea.stall_special(b.id))
	v.update_view()
	assert_ne(v.board().mesh, old, "the old board is let go at once")
	_settle(v)
	assert_ne(v.board().mesh, old)
	assert_not_null(v.board().mesh)
	v.free()
