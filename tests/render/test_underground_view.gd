# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Underground building on screen (src/render/underground_view.gd): nothing
## at all in a park without it, mouths and tunnels for a path and a track
## through a hill, the shader variants, the underground view's cut, the
## ground height the shaders use, and the ghost's depth line.

const UndergroundView = preload("res://src/render/underground_view.gd")
const Z: int = 12
const ROW: int = 30
const TROW: int = 34

static var _lib: DefLibrary

var park: Park
var view: UndergroundView


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func after_each() -> void:
	if view != null:
		view.free()
	ModelStyle.set_underground(false)


## A flat park at 12 m with a hill from x 20 to 29 at 30 m.
func _park(on: bool) -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, Z)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.add(p, "L01", 100000000)
	assert_true(p.execute(LandArea.level(Rect2i(20, 24, 10, 14), 30)).ok, "the hill")
	p.world.underground = on
	return p


func _path(p: Park) -> void:
	var tiles: Array = []
	for x: int in range(14, 36):
		tiles.append([x, ROW, Z, -1])
	var r: CommandResult = p.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, r.error)


func _track(p: Park) -> Ride:
	var start: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 8, TROW, Z, 1, 4))
	assert_true(start.ok, start.error)
	var r: Ride = p.rides.ride(int(start.data["id"]))
	for i: int in 40:
		if floori(r.track.end_position(true).x / World.TILE) >= 36:
			break
		var b: CommandResult = p.execute(TrackArea.track_build(r.id, true, "straight"))
		assert_true(b.ok, b.error)
	return r


func _show(p: Park) -> void:
	park = p
	view = UndergroundView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.setup(p, ModelStyle.new())


func test_a_park_without_underground_building_gets_nothing() -> void:
	_show(_park(false))
	assert_false(view.active)
	assert_eq(view.get_child_count(), 0, "no meshes at all")
	assert_eq(ModelStyle.shared("solid").shader, ModelStyle.SOLID_MODEL_SHADER, "the models' plain shader")
	assert_eq(ModelStyle.shared("ground").shader, ModelStyle.SOLID_SHADER)
	assert_false(view.update_view(Vector3(100, 20, 100), true, Vector3(100, 20, 100), false))
	view.set_view(true, Vector3(100, 20, 100))
	assert_false(view.view_on(), "the view stays off")


func test_a_path_through_a_hill_gets_two_mouths_and_a_tunnel() -> void:
	var p: Park = _park(true)
	_path(p)
	_show(p)
	assert_true(view.active)
	var mouths: Array[Vector2i] = view.mouth_tiles()
	var west: int = 0
	var east: int = 0
	for t: Vector2i in mouths:
		assert_eq(t.y, ROW)
		var n: PathNode = p.world.paths.nodes_at(t)[0]
		assert_eq(Underground.path_state(p.world, n), Underground.PORTAL, "every mouth tile is a PORTAL piece")
		if t.x < 25:
			west += 1
		else:
			east += 1
	assert_true(west > 0 and east > 0, "a mouth each side of the hill")
	assert_eq(view.arch_count(), 2, "one arch each side")
	assert_true(view.lamp_points.size() >= 6, "a lamp on every piece inside")
	assert_true(view.triangles() > 200, "walls, roof, cuttings and arches")
	assert_eq(ModelStyle.shared("ground").shader, ModelStyle.SOLID_UG_CUT_SHADER, "the ground opens at mouths")
	assert_eq(ModelStyle.shared("solid").shader, ModelStyle.SOLID_UG_SHADER)


func test_a_track_through_a_hill_gets_mouths_arches_and_a_lit_tunnel() -> void:
	var p: Park = _park(true)
	_track(p)
	_show(p)
	assert_true(view.mouth_tiles().size() >= 2)
	assert_true(view.arch_count() >= 2, "an arch where the track goes in and one where it comes out")
	assert_true(view.lamp_points.size() >= 4)
	var mid: Vector3 = Vector3(25 * World.TILE + 2.0, Z + 1.3, TROW * World.TILE + 2.0)
	assert_true(view.is_below_ground(mid), "inside the hill")
	assert_true(view.update_view(mid, true, mid, false), "the ride camera there is sheltered")
	assert_false(view.update_view(mid, false, Vector3.INF, false), "not riding")
	var open: Vector3 = Vector3(10 * World.TILE + 2.0, Z + 1.3, TROW * World.TILE + 2.0)
	assert_false(view.is_below_ground(open))


func test_the_underground_view_cuts_and_switches_shaders() -> void:
	var p: Park = _park(true)
	_path(p)
	_show(p)
	var c: Vector3 = Vector3(25 * World.TILE, 30.0, ROW * World.TILE)
	view.set_view(true, c)
	view.update_view(c, false, Vector3.INF, false)
	assert_true(view.view_on())
	assert_eq(ModelStyle.shared("solid").shader, ModelStyle.SOLID_UG_CUT_SHADER, "surface things fade")
	assert_eq(ModelStyle.shared("water").shader, ModelStyle.WATER_UG_CUT_SHADER)
	var cut: Vector4 = ModelStyle.shared("solid").get_shader_parameter("ug_cut")
	assert_near(cut.x, c.x, 0.01)
	assert_near(cut.z, UndergroundView.RADIUS, 0.01)
	assert_near(cut.w, 1.0, 0.01)
	# It follows a new center.
	var c2: Vector3 = c + Vector3(6.0, 0.0, 0.0)
	view.set_view(true, c2)
	view.update_view(c, false, Vector3.INF, false)
	cut = ModelStyle.shared("solid").get_shader_parameter("ug_cut")
	assert_near(cut.x, c2.x, 0.01)
	view.set_view(false)
	assert_false(view.view_on())
	assert_eq(ModelStyle.shared("solid").shader, ModelStyle.SOLID_UG_SHADER)
	assert_eq(ModelStyle.shared("water").shader, ModelStyle.WATER_SHADER)


## A Build tap and its Undo move the cut on and back: the second time at a
## place it takes the meshes made already (QA ninth round, finding 15). Land
## that moves makes it again.
func test_the_cut_is_made_once_for_a_place() -> void:
	var p: Park = _park(true)
	_path(p)
	_show(p)
	var c: Vector3 = Vector3(25 * World.TILE, 30.0, ROW * World.TILE)
	var c2: Vector3 = c + Vector3(World.TILE, 0.0, 0.0)
	view.set_view(true, c)
	view.update_view(c, false, Vector3.INF, false)
	var wall: Mesh = (view.get_node("CutWall") as MeshInstance3D).mesh
	var fl: Mesh = (view.get_node("CutFloor") as MeshInstance3D).mesh
	assert_not_null(wall)
	view.set_view(true, c2)
	view.update_view(c2, false, Vector3.INF, false)
	assert_ne((view.get_node("CutWall") as MeshInstance3D).mesh, wall, "a new place, a new cut")
	view.set_view(true, c)
	view.update_view(c, false, Vector3.INF, false)
	assert_eq((view.get_node("CutWall") as MeshInstance3D).mesh, wall, "back where it was: the same wall")
	assert_eq((view.get_node("CutFloor") as MeshInstance3D).mesh, fl, "and the same floor")
	var cut: Vector4 = ModelStyle.shared("solid").get_shader_parameter("ug_cut")
	assert_near(cut.x, c.x, 0.01)
	assert_true(p.execute(LandArea.level(Rect2i(22, 26, 3, 3), 34)).ok, "the land moves")
	view.update_view(c, false, Vector3.INF, false)
	assert_ne((view.get_node("CutWall") as MeshInstance3D).mesh, wall, "new land, a new cut")


func test_the_view_follows_the_middle_of_the_screen() -> void:
	var p: Park = _park(true)
	_path(p)
	_show(p)
	view.set_view(true)
	view.update_view(Vector3(80, 12, 90), false, Vector3.INF, false)
	var cut: Vector4 = ModelStyle.shared("ground").get_shader_parameter("ug_cut")
	assert_near(cut.x, 80.0, 0.01)
	assert_near(cut.y, 90.0, 0.01)


func test_a_change_to_the_tunnel_rebuilds() -> void:
	var p: Park = _park(true)
	_show(p)
	assert_eq(view.mouth_tiles().size(), 0)
	_path(p)
	view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	assert_true(view.mouth_tiles().size() >= 2, "built on the next frame")
	assert_eq(view.arch_count(), 2)


func test_the_ground_height_follows_the_terrain_triangles() -> void:
	var p: Park = _park(true)
	var w: World = p.world
	for c: Vector2i in [Vector2i(19, 24), Vector2i(20, 24), Vector2i(30, 38), Vector2i(5, 5)]:
		assert_near(UndergroundView.ground_on(w, c.x * World.TILE, c.y * World.TILE), float(w.corner(c.x, c.y)), 0.001, "corner %s" % c)
	# Inside a sloped tile the height lies on one of its two triangles.
	var x: float = 19.5 * World.TILE
	var z: float = 25.5 * World.TILE
	var h: float = UndergroundView.ground_on(w, x, z)
	assert_true(h >= float(w.tile_low(Vector2i(19, 25))) and h <= float(w.tile_top(Vector2i(19, 25))))


func test_the_view_never_changes_the_park() -> void:
	var p: Park = _park(true)
	_path(p)
	_track(p)
	var before: String = SaveStore.state_hash(p)
	_show(p)
	view.set_view(true, Vector3(100, 20, 120))
	view.update_view(Vector3(100, 20, 120), true, Vector3(100, 13, 136), true)
	var after: String = SaveStore.state_hash(p)
	assert_eq(after, before)


func test_a_ghost_under_the_ground_says_how_deep() -> void:
	var p: Park = _park(true)
	var pv: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(pv)
	pv.show_park(p)
	pv.show_ghost_path([[24, ROW, Z, -1], [25, ROW, Z, -1]], false, true)
	var found: String = ""
	for l: Node in pv.ghosts.find_children("*", "Label3D", true, false):
		if (l as Label3D).visible and (l as Label3D).text.ends_with("below ground"):
			found = (l as Label3D).text
	assert_eq(found, "18 m below ground", "UX 4.8")
	assert_true(pv.underground_allowed())
	assert_true(pv.is_below_ground(Vector3(25 * World.TILE + 2.0, Z + 1.0, ROW * World.TILE + 2.0)))
	pv.free()


## Guests deep in a tunnel stay inside their bin's box, so the cut-away view
## never culls them at the edge of the screen. Without tunnels the box keeps
## to the land.
func test_guest_bins_reach_down_to_the_tunnels() -> void:
	const CrowdView = preload("res://src/render/crowd_view.gd")
	for on: bool in [true, false]:
		var p: Park = _park(on)
		if on:
			_path(p)
		# Bury the whole bin from tile row 24 under 40 m of land.
		for y: int in range(24, 49):
			for x: int in range(0, 25):
				p.world.set_corner(x, y, 40)
		var crowd: CrowdView = CrowdView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(crowd)
		crowd.setup(p, ModelStyle.new())
		var box: AABB = crowd._bin_box(0, 1)
		if on:
			assert_true(box.position.y <= float(Z) - 2.0, "reaches the tunnel path, bottom %.1f" % box.position.y)
		else:
			assert_near(box.position.y, 36.0, 0.01)
		assert_true(box.end.y > 40.0, "still covers the land")
		crowd.free()


## A stall dug in beside a tunnel path: the tunnel leaves its wall open
## towards the stall's counter, and rebuilds when the stall is placed.
func test_a_stall_beside_a_tunnel_opens_the_wall() -> void:
	var p: Park = _park(true)
	_path(p)
	_show(p)
	var before: int = view.triangles()
	var south: int = World.DIRS.find(Vector2i(0, 1))
	var placed: CommandResult = p.execute(RideArea.stall_place("burger_stall", 24, ROW - 1, south, Z))
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	assert_true(Underground.stall_below(p.world, p.stalls.stall(int(placed.data["id"]))), "dug in")
	view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	assert_true(view.triangles() < before, "one wall fewer: %d then %d" % [before, view.triangles()])


func test_a_track_on_the_surface_leaves_the_tunnels_alone() -> void:
	var p: Park = _park(true)
	_path(p)
	var start: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 4, 50, Z, 1, 4))
	assert_true(start.ok, start.error)
	var r: Ride = p.rides.ride(int(start.data["id"]))
	_show(p)
	view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	var before: int = view.refreshes
	assert_true(p.execute(TrackArea.track_build(r.id, true, "straight")).ok)
	view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	assert_eq(view.refreshes, before, "a piece laid on the surface makes no tunnels")
	# A track that goes into the hill makes them again.
	var t: Ride = _track(p)
	view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	assert_true(view.refreshes > before, "a track in the ground does")
	before = view.refreshes
	assert_true(p.execute(TrackArea.track_remove_last(t.id, true)).ok)
	view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	assert_true(view.refreshes > before, "and so does a change to it")


## A change in a digging park finishes its tunnels on a worker: the frame of
## the change keeps the old tunnels, a later frame shows the new ones, and
## they are the same as made at once.
func test_changed_tunnels_are_finished_on_a_worker() -> void:
	var p: Park = _park(true)
	_track(p)
	_show(p)
	var tun: MeshInstance3D = view.get_node("Tunnels") as MeshInstance3D
	var old: Mesh = tun.mesh
	assert_true(old != null and old.get_surface_count() > 0, "the park opens with its tunnels")
	_path(p)
	view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	assert_eq(tun.mesh, old, "the old tunnels stay in the frame of the change")
	assert_eq(ModelStyle.shared("ground").shader, ModelStyle.SOLID_UG_CUT_SHADER, "the shaders switch in the frame of the change")
	var t0: int = Time.get_ticks_msec()
	while tun.mesh == old and Time.get_ticks_msec() - t0 < 10000:
		OS.delay_usec(2000)
		view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	assert_ne(tun.mesh, old, "a later frame shows the new tunnels")
	var got: Array = tun.mesh.surface_get_arrays(0)
	var whole: UndergroundView = UndergroundView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(whole)
	whole.setup(p, ModelStyle.new())
	var made: Array = (whole.get_node("Tunnels") as MeshInstance3D).mesh.surface_get_arrays(0)
	whole.queue_free()
	whole.free()
	assert_true(got == made, "the same tunnels as made at once")


## Changes in a row while a tunnel job runs (a land drag): no frame waits for
## it, one job runs at a time, and what shows at the end is the last state.
func test_changes_in_a_row_never_wait_and_end_on_the_last_state() -> void:
	var p: Park = _park(true)
	_track(p)
	_show(p)
	view.tunnel_delay_ms = 300
	var tun: MeshInstance3D = view.get_node("Tunnels") as MeshInstance3D
	var waits: int = view.tunnel_waits
	for h: int in range(31, 36):
		assert_true(p.execute(LandArea.level(Rect2i(22, 26, 3, 3), h)).ok, "the land moves")
		view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	assert_eq(view.tunnel_waits, waits, "no change waited for the slow job")
	assert_not_null(view._tun_next, "a later change waits as the next job")
	var t1: int = Time.get_ticks_msec()
	while (view._tun_job != null or view._tun_next != null) and Time.get_ticks_msec() - t1 < 10000:
		OS.delay_usec(5000)
		view.update_view(Vector3.ZERO, false, Vector3.INF, false)
	assert_true(view.tunnel_answers < 5, "fewer answers than changes: %d" % view.tunnel_answers)
	var got: Array = tun.mesh.surface_get_arrays(0)
	var whole: UndergroundView = UndergroundView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(whole)
	whole.setup(p, ModelStyle.new())
	var made: Array = (whole.get_node("Tunnels") as MeshInstance3D).mesh.surface_get_arrays(0)
	whole.queue_free()
	whole.free()
	assert_true(got == made, "the tunnels of the last state")


## A tunnel job that ends with no mesh leaves the tunnels on show.
func test_a_job_without_a_mesh_keeps_the_tunnels() -> void:
	var p: Park = _park(true)
	_track(p)
	_show(p)
	var tun: MeshInstance3D = view.get_node("Tunnels") as MeshInstance3D
	var old: Mesh = tun.mesh
	assert_true(old != null and old.get_surface_count() > 0, "tunnels on show")
	var job: UndergroundView._TunnelJob = UndergroundView._TunnelJob.new()
	job.task = WorkerThreadPool.add_task(func() -> void: pass, false, "Empty tunnel job")
	view._tun_job = job
	view.finish_tunnels()
	assert_eq(tun.mesh, old, "the old tunnels stay")
