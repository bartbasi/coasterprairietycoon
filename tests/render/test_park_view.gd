# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The park view over a real scenario park: it builds, updates, picks and
## shows ghosts without errors, never changes the park, and draws a missing
## model as a box.

var park: Park
var view: ParkView


func before_each() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 3)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	view = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(park)


func after_each() -> void:
	view.queue_free()
	view.free()


func test_builds_terrain_paths_and_scenery() -> void:
	assert_true(view.terrain.get_child_count() > 0, "terrain chunks")
	assert_true(view.paths.get_child_count() > 0, "path chunks")
	assert_true(view.scenery.placed.size() > 0, "trees from the scenario")


func test_showing_a_park_again_frees_the_old_views() -> void:
	var old: Array[Node] = [view.terrain, view.night_lights, view.fireworks, view.weather]
	view.show_park(park)
	for v: Node in old:
		assert_true(v.is_queued_for_deletion(), "%s is freed" % v.name)
	assert_true(view.night_lights != old[1] and view.fireworks != old[2], "new night lights and fireworks")


func test_update_does_not_change_the_park() -> void:
	for i: int in 200:
		park.tick()
	var before: String = JSON.stringify(_snapshot())
	for f: int in 5:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
	assert_eq(JSON.stringify(_snapshot()), before)


func test_dirty_path_chunk_rebuilds() -> void:
	var w: World = park.world
	var tile: Vector2i = Vector2i(20, 20)
	var r: CommandResult = park.execute(WorldArea.path_place([WorldArea.ground_tile(w, tile)], PathNode.KIND_PATH, "paved"))
	assert_true(r.ok, "path placed")
	view.update_view(0.0, [], 0.016)
	assert_true(view.paths.get_child_count() > 0)


func test_guests_get_instances_and_riders_hide() -> void:
	var g: Guest = Guest.new()
	g.id = park.guests.next_id
	park.guests.next_id += 1
	g.state = Guest.State.WALKING
	g.seg_a = Vector3(80, 12, 120)
	g.seg_b = Vector3(84, 12, 120)
	g.seg_t0 = park.clock.tick
	g.seg_t1 = park.clock.tick + 40
	park.guests.by_id[g.id] = g
	park.guests.ids.append(g.id)
	view.crowd.writes = 0
	view.update_view(0.0, [], 0.016)
	assert_true(view.crowd.writes >= 1, "a new guest is written")
	g.state = Guest.State.RIDING
	# The slow sweep reaches every guest within its split of frames.
	for f: int in 25:
		view.update_view(0.0, [], 0.016)
	assert_eq(view.crowd.pose_of(g.id), 2, "riding guests are hidden")


func test_missing_model_draws_a_labeled_box() -> void:
	var ride: Ride = Ride.new()
	ride.id = 777
	var def: RideDef = RideDef.new()
	def.id = "no_such_ride"
	def.name = "Nowhere ride"
	def.model = "no_such_model"
	def.footprint = Vector2i(2, 2)
	ride.def = def
	ride.tile = Vector2i(20, 20)
	ride.base_z = 12
	park.rides.by_id[ride.id] = ride
	park.rides.ids.append(ride.id)
	view.update_view(0.0, [], 0.016)
	var node: Node = view.rides.get_node_or_null("Ride_777")
	assert_not_null(node)
	var labels: int = 0
	for c: Node in node.get_children():
		if c is Label3D:
			labels += 1
	assert_eq(labels, 1)


func test_pick_returns_ground_and_tile() -> void:
	# The screen point under the camera's focus: the middle of the view, at
	# any window size.
	var hit: Dictionary = view.pick(view.camera().to_screen(view.camera().focus))
	assert_true(hit.has("ground") and hit.has("tile") and hit.has("kind"))
	var tile: Vector2i = hit["tile"]
	assert_true(park.world.in_map(tile), "the screen middle is on the map")


## A finger needs a 48 dp target at any screen density. A ride under the
## finger still wins over somebody who only stands near it.
func test_people_are_easy_to_tap_on_a_dense_screen() -> void:
	var m: StaffMember = StaffMember.new()
	m.id = 7
	m.seg_a = Vector3(60, 12, 60)
	m.seg_b = m.seg_a
	park.staff.by_id[7] = m
	park.staff.ids.append(7)
	view.camera().px_per_dp = 2.5
	view.camera().focus_on(m.seg_a, true)
	var at: Vector2 = view.camera().to_screen(m.seg_a + Vector3(0, 0.9, 0))
	assert_eq(view.pick(at + Vector2(50, 0))["kind"], "staff", "20 dp beside")
	assert_ne(view.pick(at + Vector2(75, 0))["kind"], "staff", "30 dp beside")
	var ride: Ride = Ride.new()
	ride.id = 778
	ride.def = park.defs.rides["carousel"]
	ride.name = "Carousel 1"
	ride.tile = Vector2i(14, 14)
	ride.base_z = 12
	park.rides.by_id[ride.id] = ride
	park.rides.ids.append(ride.id)
	view.update_view(0.0, [], 0.016)
	assert_eq(view.pick(at)["kind"], "staff", "right on the person")
	assert_eq(view.pick(at + Vector2(50, 0))["kind"], "ride", "the ride under the finger")


func test_ghosts_show_and_clear() -> void:
	view.ghosts.set("wait_for_models", true)
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(80, 12, 80))
	view.show_ghost_model("carousel", {}, xf, true)
	assert_true(view.ghosts.get_child_count() > 0)
	view.show_ghost_model("no_such_model", {}, xf, false)
	assert_true(view.ghosts.get_child_count() > 0)
	view.show_ghost_path([[20, 20, 12, -1], [21, 20, 12, -1]], true, false)
	assert_true(view.ghosts.get_child_count() > 0)
	view.show_tiles([Vector2i(1, 1)], false)
	view.clear_ghost()
	assert_eq(_visible_layers(), 0, "clear hides every layer")


func test_camera_zoom_keeps_the_anchor_point() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.focus_on(Vector3(96, 12, 96), true)
	var anchor: Vector2 = Vector2(300, 200)
	var before: Vector3 = rig.ground_point(anchor, 12.0)
	rig.zoom_by(1.6, anchor)
	var after: Vector3 = rig.ground_point(anchor, 12.0)
	assert_near(before.distance_to(after), 0.0, 0.05)
	assert_true(rig.zoom_dp <= CameraRig.ZOOM_MAX and rig.zoom_dp >= CameraRig.ZOOM_MIN)


func test_camera_quarter_turn_keeps_the_focus() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.focus_on(Vector3(96, 12, 96), true)
	rig.rotate_quarter(1)
	assert_eq(rig.quarter, 1)
	assert_near(rig.focus.distance_to(Vector3(96, 12, 96)), 0.0, 0.001)
	rig.rotate_quarter(-2)
	assert_eq(rig.quarter, 3)


func _snapshot() -> Dictionary:
	var g: Array = []
	for id: int in park.guests.ids:
		var x: Guest = park.guests.by_id[id]
		g.append([x.id, int(x.state), x.seg_t0, x.seg_t1, x.node])
	return {"tick": park.clock.tick, "guests": g, "cash": park.finance.cash, "nodes": park.world.paths.nodes.size(), "rides": park.rides.ids.size()}


func test_broken_ride_shows_a_sign() -> void:
	var r: CommandResult = park.execute(RideArea.ride_place("carousel", 18, 18, 0))
	assert_true(r.ok, "ride placed")
	view.update_view(0.0, [], 0.016)
	var ride: Ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	ride.state = Ride.State.BROKEN
	view.update_view(0.0, [], 0.016)
	assert_eq(view.broken_signs.multimesh.visible_instance_count, 1, "one sign")


func test_plus_one_turns_the_scene_clockwise_on_screen() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.focus_on(Vector3(96, 12, 96), true)
	var mid: Vector2 = rig.to_screen(rig.focus)
	var p: Vector3 = Vector3(106, 12, 96)
	var a: Vector2 = rig.to_screen(p) - mid
	rig.rotate_quarter(1)
	var b: Vector2 = rig.to_screen(p) - mid
	# Screen y points down, so a positive cross product is a clockwise turn.
	assert_true(a.x * b.y - a.y * b.x > 0.0, "clockwise")


func test_ghost_layers_add_and_reuse() -> void:
	view.ghosts.set("wait_for_models", true)
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(80, 12, 80))
	view.clear_ghost()
	view.show_ghost_model("carousel", {}, xf, true)
	view.show_tiles([Vector2i(20, 20)], true)
	view.show_build_ring(Vector3(80, 12, 80), false)
	view.show_ghost_gate(Vector3(90, 12, 90), 2, false, true)
	var shown: int = _visible_layers()
	assert_eq(shown, 4, "four layers at once")
	var children: int = view.ghosts.get_child_count()
	view.clear_ghost()
	assert_eq(_visible_layers(), 0)
	view.show_ghost_model("carousel", {}, xf, true)
	view.show_tiles([Vector2i(20, 20)], true)
	assert_eq(view.ghosts.get_child_count(), children, "same calls reuse their layers")
	assert_eq(_visible_layers(), 2)


func test_entrance_and_exit_are_drawn() -> void:
	var r: CommandResult = park.execute(RideArea.ride_place("carousel", 18, 18, 0))
	assert_true(r.ok)
	var ride: Ride = park.rides.ride(park.rides.ids[park.rides.ids.size() - 1])
	ride.entrance = Vector2i(18, 17)
	ride.entrance_dir = 0
	ride.exit = Vector2i(19, 17)
	ride.exit_dir = 0
	view.update_view(0.0, [], 0.016)
	var gates: Node = view.rides.get_node_or_null("Gates_%d" % ride.id)
	assert_not_null(gates)
	assert_eq(gates.get_child_count(), 2)
	assert_true((gates as Node3D).visible, "near: each ride draws its own gates")
	var a: MeshInstance3D = gates.get_child(0) as MeshInstance3D
	var b: MeshInstance3D = gates.get_child(1) as MeshInstance3D
	assert_true(a.mesh != b.mesh, "entrance and exit have different shapes")
	# Far out all gates draw as two MultiMeshes instead.
	view.rides.set_level(2)
	assert_false((gates as Node3D).visible, "far: the ride's own gates hide")
	var far: Array[MultiMeshInstance3D] = view.rides._gate_far
	assert_eq(far.size(), 2)
	assert_true(far[0].visible and far[1].visible)
	assert_eq(far[0].multimesh.instance_count, 1, "one entrance")
	assert_eq(far[1].multimesh.instance_count, 1, "one exit")
	view.rides.set_level(0)
	assert_true((gates as Node3D).visible, "near again")
	assert_false(far[0].visible)



## Far out every stall and every ride base are one mesh, and their own meshes
## hide; nearer they come back.
func test_far_out_stalls_are_one_mesh_and_rides_their_own() -> void:
	assert_true(park.execute(RideArea.ride_place("carousel", 18, 18, 0)).ok)
	assert_true(park.execute(RideArea.stall_place("burger_stall", 25, 18, 0)).ok)
	view.update_view(0.0, [], 0.016)
	var rv: Node = view.rides
	view.camera().set_zoom(8.0)
	view.update_view(0.0, [], 0.016)
	assert_eq(rv._level, 2, "far out")
	var far: MeshInstance3D = rv._far_static
	assert_true(far.visible and far.mesh != null, "one far mesh")
	for v: Object in rv._stalls.values():
		assert_false((v.get("base_mi") as MeshInstance3D).visible, "a stall's own base hidden far out")
	for v: Object in rv._rides.values():
		assert_true((v.get("base_mi") as MeshInstance3D).visible, "a ride keeps its own far base")
	var tris: int = far.mesh.surface_get_array_len(0)
	# A second stall rebuilds it.
	assert_true(park.execute(RideArea.stall_place("burger_stall", 28, 18, 0)).ok)
	view.update_view(0.0, [], 0.016)
	assert_true(far.mesh.surface_get_array_len(0) > tris, "grows with the new stall")
	view.camera().set_zoom(40.0)
	view.update_view(0.0, [], 0.016)
	assert_false(far.visible, "near: hidden")
	for v: Object in rv._stalls.values():
		assert_true((v.get("base_mi") as MeshInstance3D).visible, "own base back")

func _visible_layers() -> int:
	var n: int = 0
	for c: Node in view.ghosts.get_children():
		if (c as Node3D).visible:
			n += 1
	return n


func test_litter_updates_only_changed_pieces() -> void:
	var ids: Array[int] = []
	for id: int in park.world.paths.nodes:
		ids.append(id)
	assert_true(ids.size() >= 2, "the start path has pieces")
	park.world.add_litter(ids[0], 3)
	park.world.add_litter(ids[1], 2)
	view.paths._litter_tick = -100000
	view.paths.update_litter()
	assert_eq(_litter_shown(), 5)
	var held_before: PackedInt32Array = view.paths._litter_held[ids[1]]
	park.world.add_litter(ids[0], -3)
	view.paths._litter_tick = -100000
	view.paths.update_litter()
	assert_eq(_litter_shown(), 2, "swept litter disappears")
	assert_eq(view.paths._litter_held[ids[1]][0], held_before[0], "the untouched piece keeps its slots")
	assert_false(view.paths._litter_held.has(ids[0]))


func _litter_shown() -> int:
	return view.paths.litter_shown()


func test_a_stalls_moving_parts_move() -> void:
	var def: StallDef = park.defs.stall("donut_stall")
	var stall: Stall = Stall.new()
	stall.id = 901
	stall.def = def
	stall.tile = Vector2i(20, 20)
	stall.base_z = 12
	park.stalls.by_id[stall.id] = stall
	view.update_view(0.0, [], 0.016)
	var parts: Array = view.rides._stalls[stall.id].parts
	assert_true(parts.size() > 0, "the donut has a moving part")
	if parts.is_empty():
		return
	var before: Transform3D = (parts[0] as Node3D).transform
	view.update_view(0.0, [], 0.016)
	assert_eq((parts[0] as Node3D).transform, before, "still while no game time passes")
	for i: int in 10:
		park.clock.tick += 1
	view.update_view(0.0, [], 0.016)
	assert_ne((parts[0] as Node3D).transform, before, "it turns as time passes")


func test_a_path_preview_shows_the_first_time() -> void:
	# It used to hide itself while it was being built, so a queue drawn with a
	# finger was often invisible.
	var top: int = park.world.tile_top(Vector2i(20, 20))
	view.clear_ghost()
	view.show_ghost_path([[20, 20, top, -1], [20, 21, top, -1]], true, true)
	assert_eq(_visible_layers(), 1, "the queue")
	view.show_ghost_path([[24, 20, top, -1]], false, true)
	assert_eq(_visible_layers(), 2, "and the exit path with it")
	view.clear_ghost()
	assert_eq(_visible_layers(), 0)


func test_queue_sides_never_look_open_unless_joined() -> void:
	var w: World = park.world
	var row: Array = []
	for x: int in range(20, 26):
		row.append(WorldArea.ground_tile(w, Vector2i(x, 22)))
	assert_true(park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved")).ok, "path placed")
	var q: Array = []
	for x: int in range(20, 24):
		q.append(WorldArea.ground_tile(w, Vector2i(x, 23)))
	assert_true(park.execute(WorldArea.path_place(q, PathNode.KIND_QUEUE, "paved")).ok, "queue placed")
	view.update_view(0.0, [], 0.016)
	var barriers: int = 0
	for x: int in range(20, 24):
		for n: PathNode in w.paths.nodes_at(Vector2i(x, 23)):
			if n.kind != PathNode.KIND_QUEUE:
				continue
			for d: int in 4:
				var look: String = view.paths.queue_side_look(n, d)
				if n.links[d] == 0:
					assert_true(look == "rail" or look == "barrier" or look == "door", "an unjoined side is closed")
					if w.paths.facing(n, d) != null:
						assert_eq(look, "barrier", "a path right there but not joined gets a barrier")
						barriers += 1
				else:
					var m: PathNode = w.paths.node(n.links[d])
					assert_eq(look, "open_path" if m.kind != PathNode.KIND_QUEUE else "open_queue")
	assert_true(barriers > 0, "the queue beside the path shows barriers")


func test_staff_away_for_training_are_not_drawn() -> void:
	assert_true(park.execute(StaffArea.staff_hire("handyman")).ok)
	var m: StaffMember = park.staff.member(park.staff.ids[park.staff.ids.size() - 1])
	view.update_view(0.0, [], 0.016)
	var slot: int = view.crowd._staff.slot_of[m.id]
	assert_ne(view.crowd._staff.pose[slot], int(view.crowd.POSE_HIDDEN))
	m.job = "train"
	m.state = StaffMember.State.WORKING
	view.update_view(0.0, [], 0.016)
	assert_eq(view.crowd._staff.pose[slot], int(view.crowd.POSE_HIDDEN))


## Without groups (the first parks) one guest in five looks like a child, as
## before. With groups only the sim's children are small, and teens are a
## little shorter than adults, walking and riding.
func test_children_follow_groups() -> void:
	const CV: GDScript = preload("res://src/render/crowd_view.gd")
	var guests: Array[Guest] = []
	for i: int in 200:
		var g: Guest = Guest.new()
		g.id = i + 1
		g.look = i * 7
		g.age_band = [0, 1, 2, 2][i % 4]
		guests.append(g)
	var def: ScenarioDef = park.scenario.def
	var was: bool = def.groups
	def.groups = false
	view.crowd.setup(park, view.style)
	var small: int = 0
	for g: Guest in guests:
		if CV.guest_bits(g) & CV.BIT_KID:
			small += 1
		assert_false(CV.is_teen(g), "no teens without groups")
	assert_true(small > 20 and small < 60, "about one in five looks like a child: %d" % small)
	def.groups = true
	view.crowd.setup(park, view.style)
	for g: Guest in guests:
		assert_eq(CV.guest_bits(g) & CV.BIT_KID != 0, g.age_band == 0, "only real children are small")
		assert_eq(CV.is_teen(g), g.age_band == 1, "teens")
		assert_eq(CV.rider_code(g, -1.0) & CV.RIDER_TEEN != 0, g.age_band == 1, "riding teens")
	assert_near(CV.TEEN_SIZE, 0.93, 0.001)
	def.groups = was
	view.crowd.setup(park, view.style)
