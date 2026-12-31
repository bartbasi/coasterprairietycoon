# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of the tracked rides that are not coasters, each built from
## its own def on a layout like tests/track/test_track_rides.gd uses, running
## with riders: the station, an overview, a vehicle up close and, for boats,
## a boat in the middle of its splash. Needs a window. From the repo root:
##     bash scripts/gpu.sh 900 --path . --resolution 1280x800 -s res://tests/render/rides_capture.gd
## Optional after "--": only=a,b (def ids), shots=station,platform,overview,close,splash.
## PNGs go to docs/art/trains/rides/.

const OUT: String = "res://docs/art/trains/rides/"
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const TrackView = preload("res://src/render/track_view.gd")
const MAP: int = 96

const FLUME: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight",
	"curve_medium_r", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "splash_pool", "straight", "straight", "straight"]
const SPLASH: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift",
	"slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "curve_medium_r", "curve_medium_r", "slope_0_m1", "slope_m1_m1",
	"slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "splash_pool", "straight", "straight"]
const RAPIDS: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "curve_medium_r",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight", "straight", "straight", "straight", "curve_small_l", "straight"]
const CARS: Array = ["straight", "straight", "curve_small_r", "straight", "straight", "curve_tight_r", "curve_tight_l", "straight", "straight",
	"slope_0_1", "slope_1_0", "straight", "slope_0_m1", "slope_m1_0", "curve_small_r", "straight", "straight", "straight", "straight", "straight"]
const STORY: Array = ["straight", "curve_small_r", "curve_tight_l", "curve_tight_r", "straight", "curve_small_r", "straight"]
const KARTS: Array = ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_small_r", "curve_small_l", "straight",
	"curve_tight_r", "straight", "straight", "curve_medium_l", "curve_small_r", "straight", "straight", "straight", "straight"]
const RAILWAY: Array = ["straight", "straight", "straight", "curve_large_r", "straight", "straight", "slope_0_1", "slope_1_0", "straight",
	"slope_0_m1", "slope_m1_0", "straight", "curve_large_r", "straight", "straight", "straight"]
const MONORAIL: Array = ["straight", "straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "curve_large_r", "straight",
	"straight", "straight", "curve_large_r", "straight", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight"]
## A transport loop with a second station (five platform pieces) on the
## way back, as tests/track/test_track_transport.gd builds it.
const TRANSPORT: Array = ["straight", "straight", "straight", "curve_large_r", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1",
	"slope_m1_0", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]
## The chairlift: an open line up a rise, closed by its far station.
const CHAIRLIFT: Array = ["straight", "straight", "slope_0_1", "slope_1_2", "slope_2_1", "slope_1_0", "straight", "straight"]

var view: ParkView
var park: Park
var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _rides() -> Array:
	return [
		["log_flume", FLUME], ["splash_boats", SPLASH], ["river_rapids", RAPIDS], ["car_ride", CARS],
		["story_ride", STORY], ["go_karts", KARTS], ["mini_railway", TRANSPORT], ["monorail", TRANSPORT],
		["chairlift", CHAIRLIFT],
	]


func _run() -> void:
	var only: PackedStringArray = str(args.get("only", "")).split(",", false)
	var shots: PackedStringArray = str(args.get("shots", "station,platform,overview,close,splash")).split(",", false)
	for t: Array in _rides():
		var def_id: String = t[0]
		if not only.is_empty() and not only.has(def_id):
			continue
		park = Fx.park(MAP)
		if park.defs.ride(def_id) == null:
			print("CAP %s has no def yet" % def_id)
			continue
		var r: Ride = Fx.layout(park, 20, 40, 0, t[1], true, true, def_id)
		if r == null:
			print("CAP %s did not build" % def_id)
			continue
		if r.track.trains.size() < 3 and not r.track.line:
			park.execute(TrackArea.track_trains(r.id, 3 if not r.track.race else 6, r.track.cars))
		_gates(r)
		var res: CommandResult = park.execute(RideArea.ride_test(r.id, false))
		print("CAP %s built %d pieces, %d trains, test %s %s" % [def_id, r.track.segments.size(), r.track.trains.size(), str(res.ok), res.error])
		_riders(r)
		if view != null:
			view.queue_free()
			await process_frame
		view = ParkView.new()
		root.add_child(view)
		view.show_park(park)
		view.set_night(0.0, 0)
		var rig: CameraRig = view.camera()
		rig.reduce_motion = true
		var b: Basis = rig.camera().global_transform.basis
		var cam: Camera3D = Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.far = 600.0
		root.add_child(cam)
		for f: int in 200:
			park.tick()
		park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 3000
		if r.track.race:
			# Places as if a race had just finished, so the numbers show.
			for k: int in r.track.trains.size():
				r.track.trains[k].place = k + 1
		if shots.has("station"):
			var st: TrackSegment = r.track.segments[0]
			await _look(cam, b, st.frame_at(st.length * 0.5).origin, 18.0)
			await _shoot("%s_station" % def_id)
		if shots.has("platform") and r.track.station_count() > 1:
			var tiles: Array[Vector2i] = r.track.station_tiles(1)
			var mid_t: Vector2 = (Vector2(tiles[0]) + Vector2(tiles[tiles.size() - 1])) * 0.5 + Vector2(0.5, 0.5)
			await _look(cam, b, Vector3(mid_t.x * World.TILE, float(r.track.station_ground(1)), mid_t.y * World.TILE), 20.0)
			await _shoot("%s_platform" % def_id)
		if shots.has("overview"):
			await _look(cam, b, _center(r.track), float(args.get("over", "70")))
			await _shoot("%s_overview" % def_id)
		if shots.has("close"):
			for f: int in int(args.get("skip", "90")):
				park.tick()
			await _frames(1)
			await _look(cam, b, r.track.car_transform(0, 0, 0.5).origin, float(args.get("size", "12")))
			await _shoot("%s_close" % def_id)
		if shots.has("splash"):
			var look: Dictionary = view.tracks._rides[r.id].look
			var points: PackedFloat32Array = TrackView._splash_points(r.track, look)
			if not points.is_empty():
				# Run until a boat is a few meters past the foot of the drop.
				var lap: float = r.track.length()
				for f: int in 6000:
					var hit: bool = false
					for tr: TrackTrain in r.track.trains:
						var e: float = fposmod(tr.front - points[0], lap)
						if e > 2.0 and e < 4.0 and tr.speed > 2.0:
							hit = true
					if hit:
						break
					park.tick()
				var at: Vector3 = r.track.frame_at_distance(points[0]).origin
				await _look(cam, b, at, 14.0)
				await _shoot("%s_splash" % def_id)
		cam.queue_free()
	quit(0)


func _look(cam: Camera3D, b: Basis, at: Vector3, size: float) -> void:
	cam.size = size
	cam.global_transform = Transform3D(b, at + b.z * 300.0)
	cam.make_current()
	await _frames(3, false)


## Guests to sit in the seats. They are riding, so the crowd hides them.
func _riders(r: Ride) -> void:
	var seats: int = r.track.seats_per_train() * r.track.train_count
	if r.riders.size() < seats:
		r.riders.resize(seats)
	for i: int in seats:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.state = Guest.State.RIDING
		g.look = (i * 7 + 3) % 16
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
		r.riders[i] = g.id


## An entrance and an exit beside every station, on the side away from the
## ride's middle, so the gates and their signs show.
func _gates(r: Ride) -> void:
	var middle: Vector2 = Vector2.ZERO
	for seg: TrackSegment in r.track.segments:
		middle += Vector2(seg.tile_in)
	middle /= float(maxi(1, r.track.segments.size()))
	for s: int in r.track.station_count():
		var tiles: Array[Vector2i] = r.track.station_tiles(s)
		if tiles.size() < 2:
			continue
		var along: Vector2i = tiles[tiles.size() - 1] - tiles[0]
		along = Vector2i(signi(along.x), signi(along.y))
		var side: Vector2i = Vector2i(along.y, -along.x)
		if Vector2(side).dot(middle - Vector2(tiles[0])) > 0.0:
			side = -side
		var dir: int = World.DIRS.find(side)
		var a: Vector2i = tiles[0] + side
		var e: Vector2i = tiles[tiles.size() - 1] + side
		var g1: CommandResult = park.execute(RideArea.ride_gate(r.id, "entrance", a.x, a.y, dir, s))
		var g2: CommandResult = park.execute(RideArea.ride_gate(r.id, "exit", e.x, e.y, dir, s))
		print("CAP gates for station %d: %s %s %s %s" % [s, g1.ok, g1.error, g2.ok, g2.error])


func _center(track: TrackRide) -> Vector3:
	var lo: Vector3 = Vector3.INF
	var hi: Vector3 = -Vector3.INF
	for seg: TrackSegment in track.segments:
		for k: int in 3:
			var o: Vector3 = seg.frame_at(seg.length * float(k) * 0.5).origin
			lo = lo.min(o)
			hi = hi.max(o)
	return (lo + hi) * 0.5


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("CAP saved ", name)


func _frames(n: int, tick: bool = true) -> void:
	for f: int in n:
		if tick:
			park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
