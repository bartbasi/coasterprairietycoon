# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of guests, staff, and ride entrances and exits. Fills the slice
## map's paths with walking guests (some sitting, some kids with balloons)
## and staff of every job, places a carousel with its gates, and shoots close
## ups through a camera of its own plus game zoom levels. Needs a window.
##     bash scripts/gpu.sh 300 --path . --resolution 1280x800 -s res://tests/render/crowd_capture.gd
## PNGs go to docs/art/crowd/.

const OUT: String = "res://docs/art/crowd/"
const CrowdView = preload("res://src/render/crowd_view.gd")

var view: ParkView
var park: Park
var args: Dictionary = {}
var gate_ride: int = 0
var focus: Vector3 = Vector3.ZERO
var lineup: Vector3 = Vector3.ZERO


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new(defs, 11)
	park.scenario.start(park, defs.scenarios.get("clover_meadow_slice"))
	park.finance.cash = 900000000
	_gates()
	_people(int(args.get("guests", "500")))
	_lineup()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


## A carousel beside the main path with its entrance and exit.
func _gates() -> void:
	var w: World = park.world
	@warning_ignore("integer_division")
	var cx: int = w.width / 2
	@warning_ignore("integer_division")
	var cy: int = w.height / 2
	for y: int in range(cy, w.height - 6, 2):
		for x: int in range(cx, w.width - 6, 2):
			var r: CommandResult = park.execute(RideArea.ride_place("carousel", x, y, 0))
			if not r.ok:
				continue
			var id: int = int(r.data.get("id", 0))
			var ride: Ride = park.rides.ride(id)
			var placed: int = 0
			for which: String in ["entrance", "exit"]:
				for t: Vector2i in ride.body_tiles():
					var done: bool = false
					for dir: int in [2, 1, 0, 3]:
						var gt: Vector2i = t + World.DIRS[dir]
						if park.execute(RideArea.ride_gate(id, which, gt.x, gt.y, dir)).ok:
							done = true
							placed += 1
							break
					if done:
						break
			if placed == 2:
				gate_ride = id
				print("CAP carousel %d at %d,%d gates %s %s" % [id, x, y, str(ride.entrance), str(ride.exit)])
				return
			park.execute(RideArea.ride_demolish(id))


func _people(count: int) -> void:
	var nodes: Array[PathNode] = []
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		if n.kind != PathNode.KIND_ROAD:
			nodes.append(n)
	if nodes.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var tick: int = park.clock.tick
	for i: int in count:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.state = Guest.State.WALKING if i % 9 != 0 else Guest.State.SITTING
		g.look = rng.randi_range(0, 15)
		if i % 7 == 0:
			g.items.append("balloon_shop")
		if i % 5 == 0:
			g.holding = "burger_stall"
		_place(g, nodes, rng, tick)
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
	var kinds: Array[String] = ["handyman", "mechanic", "security", "entertainer"]
	for i: int in 24:
		var s: StaffMember = StaffMember.new()
		s.id = 90000 + i
		s.kind = kinds[i % 4]
		var a: PathNode = nodes[rng.randi_range(0, nodes.size() - 1)]
		var b: PathNode = _next(a)
		s.seg_a = a.center() + Vector3(0.6, 0, 0)
		s.seg_b = b.center() + Vector3(0.6, 0, 0)
		s.seg_t0 = tick
		s.seg_t1 = tick + 400
		park.staff.by_id[s.id] = s
		park.staff.ids.append(s.id)
		if i < 4:
			focus = s.seg_a


## Staff of each job and a row of guests standing on open grass.
func _lineup() -> void:
	var w: World = park.world
	@warning_ignore("integer_division")
	var base: Vector3 = Vector3(w.width * World.TILE * 0.5 - 30.0, 0.0, w.height * World.TILE * 0.5 + 30.0)
	base.y = w.ground_at(base.x, base.z)
	lineup = base + Vector3(3.0, 0.0, 0.0)
	var tick: int = park.clock.tick
	var kinds: Array[String] = ["handyman", "mechanic", "security", "entertainer"]
	for i: int in 4:
		var st: StaffMember = StaffMember.new()
		st.id = 95000 + i
		st.kind = kinds[i]
		st.seg_a = base + Vector3(float(i) * 1.6, 0.0, 0.0)
		st.seg_b = st.seg_a + Vector3(0.0, 0.0, 0.01)
		st.seg_t0 = tick
		st.seg_t1 = tick + 9000
		park.staff.by_id[st.id] = st
		park.staff.ids.append(st.id)
	for i: int in 12:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.state = Guest.State.WALKING
		g.look = i
		if i % 4 == 1:
			g.items.append("balloon_shop")
		if i % 3 == 2:
			g.holding = "burger_stall"
		g.seg_a = base + Vector3(float(i % 6) * 1.3 - 0.5, 0.0, 2.2 + float(i / 6) * 1.8)
		g.seg_b = g.seg_a + Vector3(0.0, 0.0, 0.01)
		g.seg_t0 = tick
		g.seg_t1 = tick + 9000
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)


## Puts the lineup staff back in place: the staff simulation walks them off.
func _pin_lineup() -> void:
	for i: int in 4:
		var st: StaffMember = park.staff.by_id.get(95000 + i)
		if st == null:
			continue
		st.seg_a = lineup + Vector3(float(i) * 1.6 - 3.0, 0.0, 0.0)
		st.seg_b = st.seg_a + Vector3(0.0, 0.0, 0.01)
		st.seg_t0 = park.clock.tick
		st.seg_t1 = park.clock.tick + 9000


func _next(a: PathNode) -> PathNode:
	for l: int in a.links:
		if l != 0:
			return park.world.paths.node(l)
	return a


func _place(g: Guest, nodes: Array[PathNode], rng: RandomNumberGenerator, tick: int) -> void:
	var a: PathNode = nodes[rng.randi_range(0, nodes.size() - 1)]
	var b: PathNode = _next(a) if g.state == Guest.State.WALKING else a
	var off: Vector3 = Vector3(rng.randf_range(-1.3, 1.3), 0, rng.randf_range(-1.3, 1.3))
	g.seg_a = a.center() + off
	g.seg_b = b.center() + off
	g.seg_t0 = tick - rng.randi_range(0, 40)
	g.seg_t1 = g.seg_t0 + 400


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("CAP saved ", name)


func _frames(n: int, at: Vector3, tick: bool = true) -> void:
	for f: int in n:
		if tick:
			park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		view.camera().focus_on(at, true)
		await process_frame


func _run() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	for z: float in [12.0, 40.0, 96.0]:
		rig.set_zoom(z)
		await _frames(8, focus)
		await _shoot("crowd_z%d" % int(z))
	var game_cam: Camera3D = root.get_viewport().get_camera_3d()
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 400.0
	root.add_child(cam)
	var b: Basis = game_cam.global_transform.basis
	cam.size = 7.0
	cam.global_transform = Transform3D(b, focus + Vector3(0, 1, 0) + b.z * 120.0)
	cam.make_current()
	await _frames(4, focus)
	await _shoot("crowd_close")
	cam.size = 9.0
	cam.global_transform = Transform3D(b, lineup + Vector3(0, 1, 1.5) + b.z * 120.0)
	_pin_lineup()
	await _frames(4, focus, false)
	await _shoot("lineup")
	var b2: Basis = Basis(Vector3.UP, PI) * b
	cam.global_transform = Transform3D(b2, lineup + Vector3(0, 1, 1.5) + b2.z * 120.0)
	await _frames(2, focus, false)
	await _shoot("lineup_back")
	if gate_ride != 0:
		var r: Ride = park.rides.ride(gate_ride)
		for k: int in 2:
			var t: Vector2i = r.entrance if k == 0 else r.exit
			var c: Vector3 = Vector3(t.x * World.TILE + 2.0, float(r.base_z), t.y * World.TILE + 2.0)
			cam.size = 10.0
			for q: int in 2:
				var bq: Basis = Basis(Vector3.UP, PI * float(q)) * b
				cam.global_transform = Transform3D(bq, c + Vector3(0, 1.5, 0) + bq.z * 120.0)
				await _frames(2, focus)
				await _shoot("gate_%s_q%d" % ["entrance" if k == 0 else "exit", q * 2])
		game_cam.make_current()
		rig.set_zoom(40.0)
		await _frames(4, Vector3(r.entrance.x * World.TILE + 2.0, float(r.base_z), r.entrance.y * World.TILE + 2.0))
		await _shoot("gates_game_z40")
	quit(0)
