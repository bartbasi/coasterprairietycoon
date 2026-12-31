# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of every track look and train look. Builds small coasters on
## the slice map, gives each a copy of the looping coaster def with a
## different look, runs their tests so the trains move, and seats walking
## guests in them. Needs a window (not --headless). From the repo root:
##     bash scripts/gpu.sh 400 --path . --resolution 1280x800 -s res://tests/render/train_capture.gd
## Optional after "--": only=a,b (look names), shots=overview,trains,
## zoom=N (train close up zoom). PNGs go to docs/art/trains/.

const OUT: String = "res://docs/art/trains/"
const Looks = preload("res://src/models/trains/registry.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")

## track look, train look, colors, seats per car, cars.
const SETS: Array = [
	["steel_tube", "sleek", ["red", "white", "blue"], 4, 4],
	["wood", "classic_wood", ["timber", "white", "red"], 4, 4],
	["mine", "mine_cart", ["rust", "timber_dark", "orange"], 4, 4],
	["mouse", "mouse_car", ["yellow", "sky", "magenta"], 4, 1],
	["mouse", "spinning", ["mint", "white", "violet"], 4, 1],
	["inverted", "inverted", ["teal", "yellow", "magenta"], 4, 4],
	["inverted", "suspended", ["orange", "white", "sky"], 4, 4],
	["inverted", "flying", ["violet", "mint", "yellow"], 4, 4],
	["steel_tube", "stand_up", ["sky", "white", "red"], 4, 4],
	["steel_tube", "hyper", ["magenta", "white", "teal"], 4, 4],
	["launch", "launch_rocket", ["blue", "white", "orange"], 4, 4],
	["steel_tube", "vertical_drop", ["navy", "white", "yellow"], 8, 3],
	["bobsled", "bobsled", ["sky", "white", "red"], 2, 4],
	["steel_tube", "wing", ["coral", "white", "blue"], 4, 4],
	["flume", "water_boat", ["white", "mint", "orange"], 6, 2],
	["steel_tube", "junior_animal", ["sky", "white", "lime"], 2, 4],
	["hybrid", "sleek", ["magenta", "timber", "violet"], 4, 4],
	["kart_track", "kart", ["red", "white", "yellow"], 1, 1],
	["guide_rail", "vintage_car", ["leaf", "white", "red"], 2, 1],
	["show_tunnel", "story_car", ["violet", "gold", "teal"], 4, 1],
	["railway", "steam_train", ["steel_dark", "timber", "red"], 6, 4],
	["monorail_beam", "monorail", ["white", "white", "sky"], 8, 4],
	["monorail_beam", "monorail_hung", ["white", "white", "coral"], 8, 4],
	["cable", "chair", ["steel_dark", "orange", "yellow"], 2, 1],
	["log_channel", "log", ["timber", "timber_dark", "timber"], 4, 1],
	["rapids_channel", "raft", ["concrete", "timber_dark", "orange"], 8, 1],
	["splash_channel", "splash_boat", ["white", "teal", "red"], 16, 1],
]

var view: ParkView
var park: Park
var args: Dictionary = {}
var made: Array[Dictionary] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	var lib: DefLoader = DefLoader.new()
	var defs: DefLibrary = lib.load_all()
	park = Park.new(defs, 11)
	park.scenario.start(park, defs.scenarios.get("clover_meadow_slice"))
	park.finance.cash = 900000000
	# Hanging looks are tried on the inverted coaster, which this park
	# would otherwise not offer.
	var sdef: ScenarioDef = park.scenario.def
	if sdef != null and not sdef.available.is_empty() and not sdef.available.has("inverted_coaster"):
		sdef.available.append("inverted_coaster")
	var only: PackedStringArray = str(args.get("only", "")).split(",", false)
	var sites: Array[Vector3i] = _sites()
	var k: int = 0
	for s: Array in SETS:
		if not only.is_empty() and not only.has(str(s[1])) and not only.has(str(s[0])):
			continue
		while k < sites.size():
			var site: Vector3i = sites[k]
			k += 1
			var base_id: String = "inverted_coaster" if Looks.HANGING.has(str(s[1])) else "looping_coaster"
			var id: int = _small_coaster(site.x, site.y, site.z, base_id)
			if id == 0:
				continue
			var def: RideDef = _copy(defs.ride(base_id), s)
			var ride: Ride = park.rides.ride(id)
			ride.def = def
			ride.track.def = def
			ride.track.cars = int(s[4])
			var t: CommandResult = park.execute(RideArea.ride_test(id, false))
			made.append({"id": id, "set": s})
			print("CAP %s/%s at %d,%d id %d test %s %s" % [s[0], s[1], site.x, site.y, id, str(t.ok), t.error])
			break
	_fake_guests(600)
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


func _copy(base: RideDef, s: Array) -> RideDef:
	var d: RideDef = RideDef.new()
	for p: Dictionary in base.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v: Variant = base.get(str(p["name"]))
			if v is Dictionary:
				v = (v as Dictionary).duplicate(true)
			d.set(str(p["name"]), v)
	d.model_params = {"track_look": s[0], "train_look": s[1], "colors": s[2]}
	d.track["seats_per_car"] = s[3]
	d.track["cars_min"] = 1
	return d


func _sites() -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var w: World = park.world
	for y: int in range(4, w.height - 4, 3):
		for x: int in range(4, w.width - 4, 3):
			for dir: int in 4:
				out.append(Vector3i(x, y, dir))
	return out


func _small_coaster(x: int, y: int, dir: int, def_id: String) -> int:
	var w: World = park.world
	var r: CommandResult = park.execute(TrackArea.track_start(def_id, x, y, w.tile_low(Vector2i(x, y)), dir, 3))
	if not r.ok:
		return 0
	var id: int = int(r.data.get("id", 0))
	var steps: Array[Dictionary] = [
		TrackBuilder.target(0, 1, 0, "medium", "", "lift"),
		TrackBuilder.target(0, 1, 0, "medium", "", "lift"),
		TrackBuilder.target(0, 0, 0, "medium", "", "lift"),
		TrackBuilder.target(0, -1, 0),
		TrackBuilder.target(0, 0, 0),
		TrackBuilder.target(1, 0, 1),
		TrackBuilder.target(1, 0, 1),
		TrackBuilder.target(0, 0, 0, "", "", "brakes"),
	]
	for want: Dictionary in steps:
		var piece: Dictionary = TrackBuilder.next_piece(park, id, true, want)
		if piece.is_empty() or not park.execute(piece).ok:
			break
	var close: Dictionary = TrackBuilder.close_circuit(park, id)
	if close.is_empty() or not park.execute(close).ok:
		park.execute(RideArea.ride_demolish(id))
		return 0
	return id


func _fake_guests(count: int) -> void:
	var nodes: Array[PathNode] = []
	for id: int in park.world.paths.nodes:
		var n: PathNode = park.world.paths.nodes[id]
		if n.kind != PathNode.KIND_ROAD:
			nodes.append(n)
	if nodes.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var tick: int = park.clock.tick
	for i: int in count:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.state = Guest.State.WALKING
		g.look = rng.randi_range(0, 15)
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


## Fills every seat with guests, for the pictures only.
func _seat_all() -> void:
	var k: int = 0
	for m: Dictionary in made:
		var r: Ride = park.rides.ride(int(m["id"]))
		if r == null or r.track == null:
			continue
		var seats: int = r.track.seats_per_train() * r.track.train_count
		if r.riders.size() < seats:
			r.riders.resize(seats)
		for i: int in seats:
			r.riders[i] = park.guests.ids[k % park.guests.ids.size()]
			k += 1


func _center(track: TrackRide) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for seg: TrackSegment in track.segments:
		sum += seg.frame_at(seg.length * 0.5).origin
	return sum / float(maxi(1, track.segments.size()))


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = OUT + name + ".png"
	img.save_png(ProjectSettings.globalize_path(path))
	print("CAP saved ", path)


func _frames(n: int, focus: Variant) -> void:
	var rig: CameraRig = view.camera()
	for f: int in n:
		park.tick()
		_seat_all()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		if focus is Callable:
			rig.focus_on((focus as Callable).call() as Vector3, true)
		elif focus is Vector3:
			rig.focus_on(focus as Vector3, true)
		await process_frame


func _run() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	var shots: PackedStringArray = str(args.get("shots", "overview,trains")).split(",", false)
	if made.is_empty():
		print("CAP no coasters")
		quit(1)
		return
	# Let the trains leave the station.
	for f: int in 200:
		park.tick()
	if shots.has("overview"):
		var sum: Vector3 = Vector3.ZERO
		for m: Dictionary in made:
			sum += _center(park.rides.ride(int(m["id"])).track)
		var mid: Vector3 = sum / float(made.size())
		for z: float in [8.0, 12.0, 22.0]:
			rig.set_zoom(z)
			await _frames(6, mid)
			await _shoot("overview_z%d" % int(z))
	var zoom: float = float(args.get("zoom", "70"))
	if shots.has("trains") or shots.has("tracks"):
		for m: Dictionary in made:
			var s: Array = m["set"]
			var r: Ride = park.rides.ride(int(m["id"]))
			var t: TrackRide = r.track
			if shots.has("tracks"):
				rig.set_zoom(34.0)
				await _frames(4, _center(t))
				await _shoot("track_%s_%s" % [s[0], s[1]])
			if shots.has("trains"):
				rig.set_zoom(zoom)
				# Run until the train is out on the track, then follow it.
				for f: int in int(args.get("skip", "60")):
					park.tick()
				var follow: Callable = func() -> Vector3: return t.car_transform(0, 0, 0.5).origin
				await _frames(6, follow)
				await _shoot("train_%s" % s[1])
	if shots.has("close"):
		var game_cam: Camera3D = root.get_viewport().get_camera_3d()
		var cam: Camera3D = Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = float(args.get("size", "9"))
		cam.far = 400.0
		root.add_child(cam)
		var turn: float = float(args.get("turn", "0"))
		for m: Dictionary in made:
			var s: Array = m["set"]
			var t: TrackRide = park.rides.ride(int(m["id"])).track
			for f: int in int(args.get("skip", "60")):
				park.tick()
			await _frames(3, null)
			var b: Basis = Basis(Vector3.UP, deg_to_rad(turn)) * game_cam.global_transform.basis
			var target: Vector3 = t.car_transform(0, 0, 0.5).origin
			if args.has("station_close"):
				target = t.segments[0].frame_at(t.segments[0].length * 0.5).origin
			cam.global_transform = Transform3D(b, target + b.z * 120.0)
			cam.make_current()
			await _frames(2, null)
			if not args.has("station_close"):
				target = t.car_transform(0, 0, 0.5).origin
				cam.global_transform = Transform3D(b, target + b.z * 120.0)
				view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
				await process_frame
			await _shoot("close_%s" % s[1])
			game_cam.make_current()
	if shots.has("stats"):
		# Triangles per segment for each look, stations apart from the rest.
		for m: Dictionary in made:
			var s: Array = m["set"]
			var r: Ride = park.rides.ride(int(m["id"]))
			var st: Array[int] = [0, 0]
			var other: Array[int] = [0, 0]
			for seg: TrackSegment in r.track.segments:
				var one: Array[TrackSegment] = [seg]
				var tris: int = 0
				for k: MeshKit in view.tracks.build_segments_kits(one, r.def):
					tris += k.verts.size() / 3
				var acc: Array[int] = st if seg.flags & TrackSegment.FLAG_STATION else other
				acc[0] += tris
				acc[1] += 1
			print("CAP stats %s/%s station %d per seg, track %d per seg (%d segs)" % [s[0], s[1], st[0] / maxi(st[1], 1), other[0] / maxi(other[1], 1), other[1]])
	if shots.has("station"):
		for m: Dictionary in made:
			var s: Array = m["set"]
			var t: TrackRide = park.rides.ride(int(m["id"])).track
			rig.set_zoom(60.0)
			await _frames(4, t.segments[0].frame_at(t.segments[0].length * 0.5).origin)
			await _shoot("station_%s" % s[1])
	quit(0)
