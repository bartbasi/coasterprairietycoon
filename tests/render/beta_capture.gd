# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of the real ParkView over a small park built with real commands.
## Needs a window (not --headless). From the repo root:
##     timeout 300 godot --path . --resolution 1600x1000 -s res://tests/render/beta_capture.gd
## Optional after "--": guests=N (extra guests to fake for load), shots=a,b,
## bench (print frame times), out=<folder> (default docs/art/beta/).

const OUT: String = "res://docs/art/beta/"

var view: ParkView
var park: Park
var args: Dictionary = {}
var out_dir: String = OUT


## A hand made circuit so the track view has something to draw before the
## track builder is in. Frames come from a sampled closed curve.
class DemoSegment:
	extends TrackSegment
	var pts: PackedVector3Array
	var ups: PackedVector3Array
	var start: float = 0.0
	var dists: PackedFloat32Array

	func frame_at(d: float) -> Transform3D:
		var target: float = clampf(d, 0.0, length)
		var i: int = 0
		while i < dists.size() - 2 and dists[i + 1] < target:
			i += 1
		var span: float = maxf(dists[i + 1] - dists[i], 0.0001)
		var f: float = clampf((target - dists[i]) / span, 0.0, 1.0)
		var p: Vector3 = pts[i].lerp(pts[i + 1], f)
		var fwd: Vector3 = (pts[i + 1] - pts[i]).normalized()
		var up: Vector3 = ups[i].lerp(ups[i + 1], f).normalized()
		var right: Vector3 = fwd.cross(up).normalized()
		up = right.cross(fwd).normalized()
		return Transform3D(Basis(right, up, -fwd), p)


class DemoTrack:
	extends TrackRide
	var clock: SimClock
	var total: float = 0.0

	func car_transform(train: int, car: int, fraction: float = 0.0) -> Transform3D:
		var t: float = (float(clock.tick) + fraction) / 20.0
		var s: float = fposmod(t * 9.0 - float(car) * 2.1 - float(train) * total * 0.5, total)
		for seg: TrackSegment in segments:
			if s <= seg.length:
				return seg.frame_at(s)
			s -= seg.length
		return segments[0].frame_at(0.0)

	func frame_at_distance(d: float) -> Transform3D:
		var s: float = fposmod(d, maxf(total, 0.001))
		for seg: TrackSegment in segments:
			if s <= seg.length:
				return seg.frame_at(s)
			s -= seg.length
		return segments[0].frame_at(0.0)

	func seats_per_train() -> int:
		return cars * 4

	func length() -> float:
		return total


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_build_park()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


func _build_park() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 7)
	var scen: ScenarioDef = lib.scenarios.get("clover_meadow_slice")
	park.scenario.start(park, scen)
	var w: World = park.world
	# A loop of paths off the start path.
	var stroke: Array = []
	for x: int in range(14, 35):
		stroke.append(WorldArea.ground_tile(w, Vector2i(x, 22)))
	for y: int in range(23, 30):
		stroke.append(WorldArea.ground_tile(w, Vector2i(14, y)))
	for y: int in range(23, 30):
		stroke.append(WorldArea.ground_tile(w, Vector2i(34, y)))
	_do(WorldArea.path_place(stroke, PathNode.KIND_PATH, "paved"), "paths")
	_do(WorldArea.path_place([WorldArea.ground_tile(w, Vector2i(17, 30)), WorldArea.ground_tile(w, Vector2i(31, 30)), WorldArea.ground_tile(w, Vector2i(32, 30)), WorldArea.ground_tile(w, Vector2i(33, 30))], PathNode.KIND_PATH, "paved"), "joins")
	# A queue line.
	var q: Array = []
	for x: int in range(26, 30):
		q.append(WorldArea.ground_tile(w, Vector2i(x, 31)))
	_do(WorldArea.path_place(q, PathNode.KIND_QUEUE, "paved"), "queue")
	# A second queue that joins the end of a path, so both looks show.
	var q2: Array = []
	for p: Vector2i in [Vector2i(14, 30), Vector2i(14, 31), Vector2i(15, 31), Vector2i(16, 31)]:
		q2.append(WorldArea.ground_tile(w, p))
	_do(WorldArea.path_place(q2, PathNode.KIND_QUEUE, "paved"), "queue2")
	_pond(w, Rect2i(36, 30, 5, 4))
	_hill(w, Vector2i(48, 24))
	# A raised path with a ramp up.
	var base: int = w.corner(20, 34)
	_do(WorldArea.path_place([[20, 33, base, 2], [20, 34, base + 2, -1], [21, 34, base + 2, -1], [22, 34, base + 2, -1]], PathNode.KIND_PATH, "paved"), "raised")
	# Rides and stalls.
	_do(RideArea.ride_place("carousel", 17, 24, 0), "carousel")
	_do(RideArea.ride_place("spinning_cups", 27, 24, 0), "cups")
	_do(RideArea.ride_place("swinging_ship", 21, 24, 0), "ship")
	_do(RideArea.stall_place("burger_stall", 25, 29, 2), "burger")
	_do(RideArea.stall_place("soft_drink_stall", 23, 29, 2), "drink")
	_do(RideArea.stall_place("fries_stall", 16, 21, 2), "fries")
	_do(RideArea.stall_place("restroom", 33, 21, 2), "restroom")
	# Items and scenery.
	for n: PathNode in w.paths.nodes_at(Vector2i(24, 33)):
		_do(WorldArea.item_place(n.id, 1, "bench"), "bench")
		_do(WorldArea.item_place(n.id, 3, "litter_bin"), "bin")
	for n: PathNode in w.paths.nodes_at(Vector2i(20, 22)):
		_do(WorldArea.item_place(n.id, 0, "bench"), "bench2")
	for p: Vector2i in [Vector2i(13, 25), Vector2i(13, 27), Vector2i(35, 25), Vector2i(36, 27), Vector2i(30, 33), Vector2i(31, 35), Vector2i(26, 35), Vector2i(18, 36)]:
		_do(WorldArea.scenery_place("tree_maple", p.x, p.y, 0), "tree")
	for p: Vector2i in [Vector2i(22, 31), Vector2i(21, 31), Vector2i(27, 33), Vector2i(23, 33)]:
		_do(WorldArea.scenery_place("flower_bed", p.x, p.y, 0), "flowers")
	for p: Vector2i in [Vector2i(15, 33), Vector2i(16, 34)]:
		_do(WorldArea.scenery_place("bush_round", p.x, p.y, 0), "bush")
	_demo_coaster()
	# Open what can open, then let guests come.
	for id: int in park.rides.ids:
		park.execute(RideArea.ride_open(id))
	var ticks: int = int(args.get("ticks", "2400"))
	for i: int in ticks:
		park.tick()
	_fake_guests(int(args.get("guests", "0")))
	# Some litter so it shows.
	for id: int in park.world.paths.nodes:
		if id % 5 == 0:
			park.world.paths.nodes[id].litter = 2
	# Put riders on the flat rides and make them run, for the shot.
	var gids: PackedInt32Array = park.guests.ids
	var gi: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		r.phase = Ride.Phase.RUNNING
		r.phase_start = park.clock.tick - 200
		r.phase_end = park.clock.tick + 2000
		var seats: int = maxi(r.riders.size(), 24)
		r.riders.resize(seats)
		for s: int in seats:
			r.riders[s] = gids[gi % gids.size()] if gids.size() > 0 and s % 3 != 2 else 0
			gi += 1
	print("BETA park: guests=%d rides=%d stalls=%d nodes=%d tick=%d" % [park.guests.ids.size(), park.rides.ids.size(), park.stalls.ids.size() if "ids" in park.stalls else -1, park.world.paths.nodes.size(), park.clock.tick])


## A small pond for the water shots: corners lowered by two meters and the
## water level set to the old ground height.
func _pond(w: World, r: Rect2i) -> void:
	var level: int = w.corner(r.position.x, r.position.y)
	for y: int in range(r.position.y + 1, r.end.y):
		for x: int in range(r.position.x + 1, r.end.x):
			w.set_corner(x, y, level - 2)
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			w.water[y * w.width + x] = level


## A round hill with a flat top and a cliff on its west side, for the
## terrain shots.
func _hill(w: World, c: Vector2i) -> void:
	var base: int = w.corner(c.x, c.y)
	for y: int in range(c.y - 7, c.y + 8):
		for x: int in range(c.x - 7, c.x + 8):
			var d: float = Vector2(x - c.x, y - c.y).length()
			var h: int = base + 6
			if d >= 2.5:
				h = base + maxi(0, int(round(6.0 - (d - 2.5) * 1.3)))
				if x < c.x - 1:
					h = base
			w.set_corner(x, y, h)


func _do(cmd: Dictionary, label: String) -> void:
	var r: CommandResult = park.execute(cmd)
	if not r.ok:
		print("BETA command %s refused: %s %s" % [label, r.error, str(r.data).left(200)])


func _demo_coaster() -> void:
	var w: World = park.world
	var g: float = float(w.corner(10, 12))
	var center: Vector3 = Vector3(25 * 4.0, g, 12 * 4.0)
	var pts: PackedVector3Array = PackedVector3Array()
	var ups: PackedVector3Array = PackedVector3Array()
	var n: int = 220
	for i: int in n + 1:
		var t: float = TAU * float(i) / float(n)
		var x: float = cos(t) * 44.0
		var z: float = sin(t) * 16.0
		# Station along the bottom, a lift up the left, a drop and a hill.
		var h: float = 1.5
		var u: float = fposmod(t / TAU, 1.0)
		if u > 0.12 and u < 0.35:
			h = lerpf(1.5, 22.0, (u - 0.12) / 0.23)
		elif u >= 0.35 and u < 0.5:
			h = lerpf(22.0, 2.5, smoothstep(0.35, 0.5, u))
		elif u >= 0.5 and u < 0.8:
			h = 2.5 + sin((u - 0.5) / 0.3 * PI) * 9.0
		elif u >= 0.8:
			h = lerpf(2.5, 1.5, (u - 0.8) / 0.2)
		pts.append(center + Vector3(x, h, z))
		var bank: float = 0.0
		ups.append(Vector3(0, 1, 0).rotated(Vector3(cos(t), 0, sin(t)), bank))
	var ride: Ride = Ride.new()
	ride.id = 900
	ride.def = park.defs.ride("looping_coaster")
	ride.name = "Demo coaster"
	var track: DemoTrack = DemoTrack.new()
	track.clock = park.clock
	track.cars = 5
	track.train_count = 2
	var per: int = 20
	var k: int = 0
	var total: float = 0.0
	while k < n:
		var seg: DemoSegment = DemoSegment.new()
		var end: int = mini(k + per, n)
		seg.pts = pts.slice(k, end + 1)
		seg.ups = ups.slice(k, end + 1)
		seg.dists = PackedFloat32Array([0.0])
		for i: int in range(1, seg.pts.size()):
			seg.dists.append(seg.dists[i - 1] + seg.pts[i].distance_to(seg.pts[i - 1]))
		seg.length = seg.dists[seg.dists.size() - 1]
		var u: float = float(k) / float(n)
		if u >= 0.12 and u < 0.34:
			seg.flags |= TrackSegment.FLAG_LIFT
		if u < 0.02 or u > 0.92:
			seg.flags |= TrackSegment.FLAG_STATION
		if u > 0.82 and u <= 0.92:
			seg.flags |= TrackSegment.FLAG_BRAKE
		seg.piece = "demo"
		track.segments.append(seg)
		total += seg.length
		k = end
	track.total = total
	track.version = 1
	ride.track = track
	ride.riders.resize(track.seats_per_train() * track.train_count)
	park.rides.by_id[ride.id] = ride
	park.rides.ids.append(ride.id)
	# Riders on the coaster too.
	for s: int in ride.riders.size():
		ride.riders[s] = 0


## Extra guests for load tests: real Guest objects walking on path nodes.
func _fake_guests(count: int) -> void:
	if count <= 0:
		return
	var nodes: Array[PathNode] = []
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		if n.kind != PathNode.KIND_ROAD:
			nodes.append(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var tick: int = park.clock.tick
	for i: int in count:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.state = Guest.State.WALKING
		g.look = rng.randi_range(0, 511)
		var a: PathNode = nodes[rng.randi_range(0, nodes.size() - 1)]
		var d: int = rng.randi_range(0, 3)
		var b: PathNode = park.world.paths.node(a.links[d]) if a.links[d] != 0 else a
		var off: Vector3 = Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
		g.seg_a = a.center() + off
		g.seg_b = b.center() + off
		g.seg_t0 = tick - rng.randi_range(0, 40)
		g.seg_t1 = g.seg_t0 + 60
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)


func _run() -> void:
	var rig: CameraRig = view.camera()
	var w: World = park.world
	var mid: Vector3 = Vector3(24 * 4.0, float(w.corner(24, 26)), 26 * 4.0)
	var shots: Array[Dictionary] = [
		{"name": "day_mid", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.0},
		{"name": "day_close", "focus": mid + Vector3(-14, 0, -6), "zoom": 64.0, "q": 0, "night": 0.0},
		{"name": "day_far", "focus": mid + Vector3(0, 0, -6), "zoom": 9.0, "q": 0, "night": 0.0},
		{"name": "day_turned", "focus": mid, "zoom": 30.0, "q": 1, "night": 0.0},
		{"name": "coaster", "focus": Vector3(100, 14, 44), "zoom": 30.0, "q": 0, "night": 0.0},
		{"name": "coaster_close", "focus": Vector3(136, 14, 54), "zoom": 80.0, "q": 0, "night": 0.0},
		{"name": "dusk", "focus": mid, "zoom": 28.0, "q": 2, "night": 1.0},
		{"name": "night_mid", "focus": mid, "zoom": 24.0, "q": 0, "night": 1.0},
		{"name": "night_park", "focus": mid + Vector3(-14, 0, -6), "zoom": 48.0, "q": 0, "night": 1.0},
		{"name": "night_coaster", "focus": Vector3(100, 14, 44), "zoom": 30.0, "q": 0, "night": 1.0},
		{"name": "sunset", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.3},
		{"name": "twilight", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.6},
		{"name": "hill_dusk", "focus": Vector3(184, 14, 104), "zoom": 48.0, "q": 0, "night": 0.5, "dawn": 0},
		{"name": "hill_day", "focus": Vector3(184, 14, 104), "zoom": 48.0, "q": 0, "night": 0.0},
		{"name": "dusk_25", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.25, "dawn": 0},
		{"name": "dusk_50", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.5, "dawn": 0},
		{"name": "dusk_75", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.75, "dawn": 0},
		{"name": "dawn_25", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.25, "dawn": 1},
		{"name": "dawn_50", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.5, "dawn": 1},
		{"name": "dawn_75", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.75, "dawn": 1},
		{"name": "ghost_ok", "focus": mid + Vector3(-10, 0, 14), "zoom": 64.0, "q": 0, "night": 0.0},
		{"name": "ghost_bad", "focus": mid + Vector3(10, 0, 14), "zoom": 64.0, "q": 0, "night": 0.0},
		{"name": "crowd_close", "focus": mid + Vector3(0, 0, 14), "zoom": 96.0, "q": 0, "night": 0.0},
		{"name": "hill", "focus": Vector3(28, 16, 28), "zoom": 40.0, "q": 3, "night": 0.0},
		{"name": "broken", "focus": Vector3(76, 13, 104), "zoom": 96.0, "q": 0, "night": 0.0},
		{"name": "queue", "focus": Vector3(62, 13, 122), "zoom": 96.0, "q": 0, "night": 0.0},
		{"name": "pond", "focus": Vector3(154, 13, 128), "zoom": 64.0, "q": 0, "night": 0.0},
		{"name": "gate", "focus": Vector3(0, 0, 0), "zoom": 96.0, "q": 0, "night": 0.0},
		{"name": "night_close", "focus": mid + Vector3(0, 0, 14), "zoom": 64.0, "q": 0, "night": 1.0},
		{"name": "cliff", "focus": Vector3(190, 16, 96), "zoom": 64.0, "q": 1, "night": 0.0},
		{"name": "ramp", "focus": Vector3(84, 13, 136), "zoom": 96.0, "q": 0, "night": 0.0},
		{"name": "broken_items", "focus": mid, "zoom": 64.0, "q": 0, "night": 0.0},
		{"name": "broken_items_q1", "focus": mid, "zoom": 40.0, "q": 1, "night": 0.0},
		{"name": "broken_items_start", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.0},
		{"name": "broken_items_close", "focus": mid, "zoom": 96.0, "q": 0, "night": 0.0},
		{"name": "broken_items_close_q2", "focus": mid, "zoom": 96.0, "q": 2, "night": 0.0},
		{"name": "broken_items_night", "focus": mid, "zoom": 64.0, "q": 0, "night": 1.0},
		{"name": "snow_mid", "focus": mid, "zoom": 24.0, "q": 0, "night": 0.0, "snow": true},
		{"name": "snow_close", "focus": mid + Vector3(-14, 0, -6), "zoom": 64.0, "q": 0, "night": 0.0, "snow": true},
		{"name": "snow_far", "focus": mid + Vector3(0, 0, -6), "zoom": 9.0, "q": 0, "night": 0.0, "snow": true},
	]
	var only: String = str(args.get("shots", ""))
	var delta: float = 1.0 / 60.0
	for shot: Dictionary in shots:
		if only != "" and not only.split(",").has(str(shot["name"])):
			continue
		rig.reduce_motion = true
		while rig.quarter != int(shot["q"]):
			rig.rotate_quarter(1)
		rig.set_zoom(float(shot["zoom"]))
		var focus: Vector3 = shot["focus"]
		if str(shot["name"]).begins_with("broken_items"):
			focus = _break_items(focus)
		if str(shot["name"]) == "gate":
			focus = Vector3(w.gate_tile.x * World.TILE + 2.0, float(w.corner(w.gate_tile.x, w.gate_tile.y)), w.gate_tile.y * World.TILE + 2.0)
		rig.focus_on(focus, true)
		view.set_night(float(shot["night"]), int(shot.get("dawn", 0)))
		view.clear_ghost()
		var first: Ride = park.rides.ride(park.rides.ids[0])
		first.state = Ride.State.BROKEN if str(shot["name"]) == "broken" else Ride.State.OPEN
		if str(shot["name"]) == "ghost_ok":
			var gp: Vector3 = shot["focus"]
			var gy: float = w.ground_at(gp.x, gp.z)
			view.show_ghost_model("carousel", {}, Transform3D(Basis.IDENTITY, Vector3(gp.x, gy, gp.z)), true)
			view.show_ghost_gate(Vector3(gp.x + 2.0, gy, gp.z + 10.0), 2, false, true)
			view.show_ghost_gate(Vector3(gp.x - 6.0, gy, gp.z + 10.0), 2, true, true)
			view.show_build_ring(Vector3(gp.x - 12.0, gy, gp.z), false)
		if str(shot["name"]) == "ghost_bad":
			var bp: Vector3 = shot["focus"]
			view.show_ghost_model("spinning_cups", {}, Transform3D(Basis.IDENTITY, Vector3(bp.x, w.ground_at(bp.x, bp.z), bp.z)), false)
			view.show_ghost_gate(Vector3(bp.x + 2.0, w.ground_at(bp.x, bp.z), bp.z + 10.0), 2, false, false)
			view.show_build_ring(Vector3(bp.x + 12.0, w.ground_at(bp.x, bp.z), bp.z), true)
		var snow: bool = bool(shot.get("snow", false))
		park.weather.climate = "temperate" if snow else ""
		park.weather.kind = Weather.Kind.HEAVY_RAIN
		park.weather.temperature = -4 if snow else 18
		for f: int in 70 if snow else 8:
			park.tick()
			first.state = Ride.State.BROKEN if str(shot["name"]) == "broken" else Ride.State.OPEN
			view.update_view(0.5, park.events.drain(), delta)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		var path: String = out_dir + "beta_" + str(shot["name"]) + ".png"
		img.save_png(ProjectSettings.globalize_path(path))
		print("BETA saved ", path)
	if args.has("finale"):
		await _finale(mid)
	if args.has("bench"):
		await _bench()
		await _bench_parts()
	if args.has("layers"):
		await _bench_layers()
	quit(0)


## A fireworks finale over the built park at night: 28 shells in about six
## seconds, at the show heights and sizes (Fireworks.HEIGHT_M, BURST_SIZE),
## in the show colors. Shots at the far and the start zoom, and close over
## the pond for the light on the water.
func _finale(mid: Vector3) -> void:
	var rig: CameraRig = view.camera()
	var w: World = park.world
	rig.reduce_motion = true
	while rig.quarter != 0:
		rig.rotate_quarter(1)
	park.weather.climate = ""
	view.set_night(1.0, 0)
	var fw: Node = view.fireworks
	var kinds: Array[String] = ["peony", "willow", "palm", "ring", "peony", "crackle", "willow", "palm", "strobe", "comet"]
	var colors: Array[String] = ["red", "gold", "green", "blue", "violet", "white"]
	var t0: float = 50.0
	var n: int = 28
	for i: int in n:
		var kind: String = kinds[i % kinds.size()]
		var a: float = float(i) * 2.39996
		var rad: float = 18.0 + 46.0 * fmod(float(i) * 0.618, 1.0)
		var at: Vector3 = mid + Vector3(cos(a) * rad * 1.3, 0.0, sin(a) * rad)
		var h: int = 1 + (i % 3)
		if kind == "strobe" or kind == "palm" and h == 3:
			h = 2
		at.y = w.ground_at(at.x, at.z) + float(Fireworks.HEIGHT_M[h])
		var c: Color = ParkView.FIREWORK_COLORS[colors[(i * 5 + i / 6) % colors.size()]]
		if kind == "willow":
			c = ParkView.FIREWORK_COLORS["gold"]
		var launch_t: float = t0 + 6.0 * float(i) / float(n) - float(Fireworks.HEIGHT_M[h]) / 10.0 * 0.32 - 0.4
		fw.launch(kind, c, c, at, Fireworks.BURST_SIZE[h], 300 + i, roundi(launch_t * float(SimClock.TICKS_PER_SECOND)))
	# Two ground fountains by the pond.
	for j: int in 2:
		var fp: Vector3 = Vector3(146.0 + 16.0 * float(j), 0.0, 116.0)
		fp.y = w.ground_at(fp.x, fp.z)
		fw.launch("fountain", ParkView.FIREWORK_COLORS["gold"], ParkView.FIREWORK_COLORS["gold"], fp, Fireworks.BURST_SIZE[0], 400 + j, roundi((t0 + 2.5) * float(SimClock.TICKS_PER_SECOND)))
	var shots: Array = [
		["finale_far", mid, 12.0, t0 + 6.4],
		["finale_mid", mid + Vector3(0, 20, 0), 20.0, t0 + 6.4],
		["finale_start", mid + Vector3(0, 20, 0), 20.0, t0 + 1.2],
		["finale_pond", Vector3(154, 13, 128), 40.0, t0 + 4.6],
	]
	for shot: Array in shots:
		rig.set_zoom(float(shot[2]))
		rig.focus_on(shot[1], true)
		for f: int in 10:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			fw.set_time(float(shot[3]), 1.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		var path: String = out_dir + "beta_" + str(shot[0]) + ".png"
		img.save_png(ProjectSettings.globalize_path(path))
		print("BETA saved ", path)


## Puts benches, bins, lamps and queue screens on the free sides of plain
## path pieces near a point, broken and working side by side, once. Returns
## where to look.
var _broken_at: Vector3 = Vector3(-1, -1, -1)


func _break_items(near: Vector3) -> Vector3:
	if _broken_at.x >= 0.0:
		return _broken_at
	var w: World = park.world
	var picks: Array[PathNode] = []
	var ids: Array[int] = []
	for id: int in w.paths.ids:
		ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var na: PathNode = w.paths.node(a)
		var nb: PathNode = w.paths.node(b)
		return Vector2(na.tile).distance_squared_to(Vector2(near.x, near.z) / World.TILE) < Vector2(nb.tile).distance_squared_to(Vector2(near.x, near.z) / World.TILE))
	for id: int in ids:
		var n: PathNode = w.paths.node(id)
		if n.kind == PathNode.KIND_PATH and n.slope < 0:
			picks.append(n)
		if picks.size() >= 8:
			break
	var defs: Array[String] = ["bench", "litter_bin", "lamp", "queue_screen", "bench", "litter_bin", "lamp", "queue_screen"]
	var k: int = 0
	for n: PathNode in picks:
		for d: int in 4:
			if n.links[d] == 0 and n.items[d] == "" and k < defs.size():
				w.set_item(n.id, d, defs[k], defs[k] == "litter_bin", 0, 0, 0, k < 4)
				k += 1
				break
	var t: Vector2i = picks[0].tile if not picks.is_empty() else Vector2i(int(near.x / World.TILE), int(near.z / World.TILE))
	_broken_at = Vector3(t.x * World.TILE + 2.0, w.ground_at(t.x * World.TILE + 2.0, t.y * World.TILE + 2.0), t.y * World.TILE + 2.0)
	return _broken_at


## GPU time and triangles with one layer hidden at a time, at the far and
## mid zoom, to see where the frame goes.
func _bench_layers() -> void:
	var rig: CameraRig = view.camera()
	var w: World = park.world
	var mid: Vector3 = Vector3(24 * 4.0, float(w.corner(24, 26)), 26 * 4.0)
	var vp: RID = root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var layers: Array[String] = ["", "Terrain/Meadow", "Terrain/Cover", "Terrain", "Paths", "Scenery", "Rides", "Tracks", "Crowd"]
	for zoom: float in [9.0, 24.0, 64.0]:
		rig.set_zoom(zoom)
		rig.focus_on(mid, true)
		for label: String in layers:
			var node: Node3D = view.get_node_or_null(label) as Node3D if label != "" else null
			if node != null:
				node.visible = false
			var gpu: float = 0.0
			for f: int in 90:
				view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
				await process_frame
				if f >= 30:
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 60.0
			var prims: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			var sprims: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			print("LAYERS zoom=%.0f hidden=%s gpu_ms=%.2f primitives=%d shadow_primitives=%d" % [zoom, label if label != "" else "none", gpu, prims, sprims])
			if node != null:
				node.visible = true


## Frame times over a few hundred frames at the far and mid zoom.
func _bench() -> void:
	var rig: CameraRig = view.camera()
	var w: World = park.world
	var mid: Vector3 = Vector3(24 * 4.0, float(w.corner(24, 26)), 26 * 4.0)
	# bench_night measures the same frames at full night.
	view.set_night(1.0 if args.has("bench_night") else 0.0)
	view.clear_ghost()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport().get_viewport_rid(), true)
	for zoom: float in [9.0, 24.0]:
		rig.set_zoom(zoom)
		rig.focus_on(mid, true)
		var view_ms: float = 0.0
		var sim_ms: float = 0.0
		var frames: int = 240
		var t_start: int = Time.get_ticks_usec()
		for f: int in frames:
			var t0: int = Time.get_ticks_usec()
			if f % 3 == 0:
				park.tick()
				_churn(30)
			var t1: int = Time.get_ticks_usec()
			view.update_view(float(f % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
			var t2: int = Time.get_ticks_usec()
			sim_ms += float(t1 - t0) / 1000.0
			view_ms += float(t2 - t1) / 1000.0
			await process_frame
		var wall: float = float(Time.get_ticks_usec() - t_start) / 1000.0 / float(frames)
		var vp: RID = root.get_viewport().get_viewport_rid()
		var draws: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var prims: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var sdraws: int = RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(vp)
		var cpu: float = RenderingServer.viewport_get_measured_render_time_cpu(vp)
		print("BENCH night=%s zoom=%.0f guests=%d frame_ms=%.2f view_update_ms=%.3f sim_tick_ms_per_frame=%.3f gpu_ms=%.2f render_cpu_ms=%.2f draw_calls=%d shadow_draw_calls=%d primitives=%d" % [str(args.has("bench_night")), zoom, park.guests.ids.size(), wall, view_ms / frames, sim_ms / frames, gpu, cpu, draws, sdraws, prims])


## Time each sub view's update separately.
func _bench_parts() -> void:
	var xfs: Array[Transform3D] = []
	var looks: PackedInt32Array = PackedInt32Array()
	var parts: Dictionary = {"tracks": 0.0, "rides": 0.0, "crowd": 0.0, "riders": 0.0, "litter": 0.0}
	view.crowd.writes = 0
	for f: int in 120:
		xfs.clear()
		looks.resize(0)
		var t0: int = Time.get_ticks_usec()
		view.tracks.update_view(0.5, xfs, looks)
		var t1: int = Time.get_ticks_usec()
		view.rides.update_view(0.5, xfs, looks)
		var t2: int = Time.get_ticks_usec()
		view.crowd.update_view(0.5, 24.0)
		var t3: int = Time.get_ticks_usec()
		view.crowd.set_riders(xfs, looks)
		var t4: int = Time.get_ticks_usec()
		view.paths.update_litter()
		var t5: int = Time.get_ticks_usec()
		parts["tracks"] += float(t1 - t0) / 1000.0 / 120.0
		parts["rides"] += float(t2 - t1) / 1000.0 / 120.0
		parts["crowd"] += float(t3 - t2) / 1000.0 / 120.0
		parts["riders"] += float(t4 - t3) / 1000.0 / 120.0
		parts["litter"] += float(t5 - t4) / 1000.0 / 120.0
		await process_frame
	print("BENCH parts ms: ", parts, " riders=", xfs.size(), " writes_per_frame=", view.crowd.writes / 120.0)


## About 30 guests get a new segment per tick, as the architecture expects at
## 2,000 guests, so the bench measures real instance writes.
func _churn(count: int) -> void:
	var ids: PackedInt32Array = park.guests.ids
	if ids.is_empty():
		return
	var tick: int = park.clock.tick
	for k: int in count:
		var g: Guest = park.guests.by_id.get(ids[(tick * 37 + k * 101) % ids.size()])
		if g == null:
			continue
		var d: Vector3 = g.seg_b - g.seg_a
		g.seg_a = g.seg_b
		g.seg_b = g.seg_b + (d if d.length() > 0.1 else Vector3(4, 0, 0))
		g.seg_t0 = tick
		g.seg_t1 = tick + 60
