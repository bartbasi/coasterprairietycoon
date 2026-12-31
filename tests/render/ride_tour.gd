# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Rides from the front seat and saves what the rider sees: one design of
## every coaster type, the two drop towers, the big wheel, the log flume and
## the story ride, by day, at sunset and at night. Each ride stands in a
## dressed field: trees, a path ring with lamps and benches, stalls and
## guests walking. Per ride, one contact sheet of every shot, and a strip of
## six frames in a row at top speed (for pop in and flicker).
## Needs a window. From the repo root:
##     bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/render/ride_tour.gd -- out=<folder>
## Optional after "--": only=a,b (coaster types such as looping_coaster, or
## towers, big_wheel, log_flume, story_ride), quality=low, reduce=1,
## lights=day,sunset,night, strip=0, bench=1 (frame times while riding).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const RideCamera = preload("res://src/render/ride_camera.gd")
const ViewQuality = preload("res://src/render/view_quality.gd")
const RideView = preload("res://src/render/ride_view.gd")
const StoryScenes = preload("res://src/models/trains/story_scenes.gd")
const MAP: int = 128
const BASE: int = 2
## The station's first tile for a design (designs keep east of it).
const AT: Vector2i = Vector2i(44, 84)
const CELL: Vector2i = Vector2i(426, 266)
## Times in the light cycle: midday, the golden hour at dusk, deep night.
const LIGHT_AT: Dictionary = {"day": 2500, "sunset": 6760, "night": 9000}
## Which spots each light shoots, in track order.
const LIGHT_SPOTS: Dictionary = {
	"day": ["station", "lift", "lift_top", "drop", "fast", "low", "turn", "tunnel", "brake", "return"],
	"sunset": ["lift_top", "drop", "fast", "low"],
	"night": ["lift_top", "fast", "low", "tunnel", "return"],
}
## The flume of tests/track/test_track_rides.gd: a 15 m lift, a drop into a
## pool, turns home. The story ride: a jog, a bump, two turns.
const FLUME: Array = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight",
	"curve_medium_r", "slope_0_m2", "slope_m2_m1_short", "slope_m1_0", "splash_pool", "straight", "curve_medium_r", "straight", "straight"]
const CARS: Array = ["straight", "straight", "curve_tight_r", "curve_tight_l", "straight", "slope_0_1", "slope_1_0", "straight", "slope_0_m1",
	"slope_m1_0", "straight", "curve_small_r", "straight", "straight", "curve_small_r", "straight", "straight", "straight"]
const TREES: PackedStringArray = ["tree_oak", "tree_pine", "tree_birch", "tree_maple", "tree_blossom", "fair_tree_ball", "fair_tree_cone", "bush_round", "flower_bed"]
const STALLS: PackedStringArray = ["burger_stall", "ice_cream_stall", "balloon_shop", "lemonade_stall", "popcorn_stall"]

var view: ParkView
var park: Park
var ride: Ride
var args: Dictionary = {}
var out_dir: String = "user://ride_tour/"
var tag: String = ""
var shots: PackedStringArray = PackedStringArray()
var frame_ms: PackedFloat32Array = PackedFloat32Array()
var _last_us: int = 0
## Per lap sample: distance of the front car's middle, speed, height of the
## eye over the ground (negative under it), roll in degrees.
var _lap: Array[Vector4] = []
## The sine of the pitch at each lap sample (negative going down).
var _pitch: PackedFloat32Array = PackedFloat32Array()


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	out_dir = str(args.get("out", out_dir)).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(_abs(out_dir))
	_run.call_deferred()


func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p) if p.begins_with("res://") or p.begins_with("user://") else p


func _wanted(name: String) -> bool:
	var only: PackedStringArray = str(args.get("only", "")).split(",", false)
	return only.is_empty() or only.has(name)


func _run() -> void:
	var lib: DefLibrary = Fx.library()
	# No breakdowns on the tour: a stopped train shows nothing.
	for def_id: String in lib.rides.keys():
		(lib.rides[def_id] as RideDef).breakdowns = PackedStringArray()
	var types: PackedStringArray = PackedStringArray()
	var first: Dictionary[String, String] = {}
	for id: String in lib.design_ids():
		var d: TrackDesign = lib.designs[id]
		if not first.has(d.ride):
			first[d.ride] = id
			types.append(d.ride)
	types.sort()
	for type: String in types:
		if not _wanted(type):
			continue
		var d: TrackDesign = lib.designs[first[type]]
		park = Fx.park(MAP, BASE)
		ride = _place_design(d)
		if ride == null:
			continue
		await _tour_tracked(type)
	for def_id: String in ["log_flume", "story_ride"]:
		if not _wanted(def_id):
			continue
		park = Fx.park(MAP, BASE)
		ride = _place_layout(def_id, FLUME if def_id == "log_flume" else CARS)
		if ride == null:
			continue
		await _tour_tracked(def_id)
	for def_id: String in ["freefall_tower", "rocket_tower", "big_wheel"]:
		if not _wanted(def_id) and not (_wanted("towers") and def_id != "big_wheel"):
			continue
		park = Fx.park(MAP, BASE)
		ride = _place_flat(def_id)
		if ride == null:
			continue
		await _tour_flat(def_id)
	quit(0)


# Building ---------------------------------------------------------------------

func _place_design(d: TrackDesign) -> Ride:
	var placed: CommandResult = park.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, BASE, 0))
	if not placed.ok:
		print("TOUR %s does not place: %s %s" % [d.id, placed.error, placed.data])
		return null
	var r: Ride = park.rides.ride(int(placed.data["id"]))
	var queue: Array = []
	for x: int in range(AT.x - 9, AT.x - 1):
		queue.append([x, AT.y - 1, BASE, -1])
	var exit_path: Array = []
	for x: int in range(AT.x - 2, AT.x - 10, -1):
		exit_path.append([x, AT.y - 4, BASE, -1])
	var walk: Array = []
	for y: int in range(AT.y - 8, AT.y + 4):
		walk.append([AT.x - 10, y, BASE, -1])
	for stroke: Array in [[walk, PathNode.KIND_PATH], [exit_path, PathNode.KIND_PATH], [queue, PathNode.KIND_QUEUE]]:
		park.execute(WorldArea.path_place(stroke[0], stroke[1], "paved"))
	_dress(_track_box(r.track))
	_open(r, d.id)
	return r


func _place_layout(def_id: String, ids: Array) -> Ride:
	var at: Vector2i = Vector2i(56, 60)
	var r: Ride = Fx.layout(park, at.x, at.y, BASE, ids, true, true, def_id)
	if r == null:
		print("TOUR %s does not build" % def_id)
		return null
	# Gates beside the station, which runs east from the start tile: north
	# of it, or south where the layout comes back past the north side (the
	# story ride's does, and a path there is blocked, so it never opens).
	var dy: int = 1 if def_id == "story_ride" else -1
	var side: int = World.DIRS.find(Vector2i(0, dy))
	for g: CommandResult in [park.execute(RideArea.ride_gate(r.id, "entrance", at.x + 1, at.y + dy, side)), park.execute(RideArea.ride_gate(r.id, "exit", at.x + 4, at.y + dy, side))]:
		if not g.ok:
			print("TOUR %s gate: %s" % [def_id, g.error])
	park.execute(WorldArea.path_place([[at.x + 1, at.y + 2 * dy, BASE, -1]], PathNode.KIND_QUEUE, "paved"))
	var row: Array = [[at.x + 4, at.y + 2 * dy, BASE, -1]]
	for x: int in range(at.x + 4, at.x - 3, -1):
		row.append([x, at.y + 3 * dy, BASE, -1])
	var laid: CommandResult = park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved"))
	if not laid.ok:
		print("TOUR %s path: %s" % [def_id, laid.error])
	_dress(_track_box(r.track))
	_open(r, def_id)
	return r


func _place_flat(def_id: String) -> Ride:
	var res: CommandResult = park.execute(RideArea.ride_place(def_id, 60, 60, 0))
	if not res.ok:
		print("TOUR %s does not place: %s" % [def_id, res.error])
		return null
	var r: Ride = park.rides.ride(int(res.data.get("id", park.rides.ids[park.rides.ids.size() - 1])))
	var lo: Vector2i = r.tiles[0]
	var hi: Vector2i = r.tiles[0]
	for t: Vector2i in r.tiles:
		lo = lo.min(t)
		hi = hi.max(t)
	var south: int = World.DIRS.find(Vector2i(0, 1))
	park.execute(RideArea.ride_gate(r.id, "entrance", lo.x, hi.y + 1, south))
	park.execute(RideArea.ride_gate(r.id, "exit", hi.x, hi.y + 1, south))
	park.execute(WorldArea.path_place([[lo.x, hi.y + 2, BASE, -1]], PathNode.KIND_QUEUE, "paved"))
	var row: Array = [[hi.x, hi.y + 2, BASE, -1]]
	for x: int in range(hi.x, lo.x - 3, -1):
		row.append([x, hi.y + 3, BASE, -1])
	park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved"))
	_dress(Rect2i(lo, hi - lo + Vector2i.ONE))
	var opened: CommandResult = park.execute(RideArea.ride_open(r.id))
	print("TOUR %s open: %s %s" % [def_id, opened.ok, opened.error])
	return r


## Tests the ride and opens it after; seats riders.
func _open(r: Ride, name: String) -> void:
	park.execute(RideArea.ride_test(r.id, true))
	var n: int = 0
	while n < 30000 and r.state == Ride.State.TESTING:
		park.tick()
		n += 1
	print("TOUR %s: %s after %d ticks, E %.2f I %.2f fail '%s'" % [name, Ride.State.keys()[r.state], n, r.excitement / 100.0, r.intensity / 100.0, r.test_fail])
	if r.state != Ride.State.OPEN:
		print("TOUR %s does not open: %s" % [name, park.rides.open_problem(park, r)])
		park.execute(RideArea.ride_test(r.id, false))
	park.events.drain()


## The tiles under a track, as a rectangle.
func _track_box(t: TrackRide) -> Rect2i:
	var lo: Vector2i = Vector2i(MAP, MAP)
	var hi: Vector2i = Vector2i(-1, -1)
	var d: float = 0.0
	var total: float = t.length()
	while d < total:
		var p: Vector3 = t.frame_at_distance(d).origin
		var tile: Vector2i = Vector2i(floori(p.x / World.TILE), floori(p.z / World.TILE))
		lo = lo.min(tile)
		hi = hi.max(tile)
		d += 2.0
	return Rect2i(lo, hi - lo + Vector2i.ONE)


## A park round the ride: a path ring with lamps and benches, stalls on it,
## trees and flowers beyond, guests walking.
func _dress(box: Rect2i) -> void:
	var ring: Rect2i = box.grow(3).intersection(Rect2i(1, 1, MAP - 2, MAP - 2))
	var tiles: Array = []
	var x0: int = ring.position.x
	var y0: int = ring.position.y
	var x1: int = ring.end.x - 1
	var y1: int = ring.end.y - 1
	for x: int in range(x0, x1 + 1):
		tiles.append(Vector2i(x, y0))
	for y: int in range(y0 + 1, y1 + 1):
		tiles.append(Vector2i(x1, y))
	for x: int in range(x1 - 1, x0 - 1, -1):
		tiles.append(Vector2i(x, y1))
	for y: int in range(y1 - 1, y0, -1):
		tiles.append(Vector2i(x0, y))
	var stroke: Array = []
	for t: Vector2i in tiles:
		stroke.append([t.x, t.y, BASE, -1])
	park.execute(WorldArea.path_place(stroke, PathNode.KIND_PATH, "paved"))
	var k: int = 0
	for t: Vector2i in tiles:
		k += 1
		var item: String = "lamp" if k % 3 == 0 else ("bench" if k % 7 == 0 else "")
		if item == "":
			continue
		for n: PathNode in park.world.paths.nodes_at(t):
			for edge: int in 4:
				if park.execute(WorldArea.item_place(n.id, edge, item)).ok:
					break
	# Stalls just outside the ring, facing it.
	var s: int = 0
	for i: int in range(5, tiles.size(), maxi(9, tiles.size() / 8)):
		var t: Vector2i = tiles[i]
		var out: Vector2i = Vector2i(signi(t.x * 2 - x0 - x1) if t.x == x0 or t.x == x1 else 0, signi(t.y * 2 - y0 - y1) if t.y == y0 or t.y == y1 else 0)
		if out == Vector2i.ZERO or (out.x != 0 and out.y != 0):
			continue
		var spot: Vector2i = t + out
		var rot: int = World.DIRS.find(-out)
		park.execute(RideArea.stall_place(STALLS[s % STALLS.size()], spot.x, spot.y, rot))
		s += 1
	# Trees and flowers: thick beyond the ring, a few inside it.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 404
	var field: Rect2i = box.grow(26).intersection(Rect2i(0, 0, MAP, MAP))
	for i: int in 900:
		var t: Vector2i = Vector2i(rng.randi_range(field.position.x, field.end.x - 1), rng.randi_range(field.position.y, field.end.y - 1))
		var inside: bool = ring.has_point(t)
		if inside and rng.randf() > 0.15:
			continue
		var def_id: String = TREES[rng.randi_range(0, TREES.size() - 1)]
		park.execute(WorldArea.scenery_place(def_id, t.x, t.y, rng.randi_range(0, 3)))
	print("TOUR guests placed %d" % park.guests.place_at_start(park, 220, 0, 77))
	for i: int in 200:
		park.tick()
	park.events.drain()


# Riding -------------------------------------------------------------------------

func _open_view() -> void:
	if view != null:
		view.queue_free()
		await process_frame
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().reduce_motion = false
	if str(args.get("quality", "")) == "low":
		view.set_quality(ViewQuality.Level.LOW)
	else:
		view.set_quality(ViewQuality.Level.HIGH)
	view.ride_camera().reduce_motion = args.has("reduce")
	view.ride_view_ended.connect(func(why: String) -> void: print("TOUR %s ride view ended: %s, state %s" % [tag, why, Ride.State.keys()[ride.state]]))
	for f: int in 4:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame


## Fills the first train's seats with guests, so the shots show riders.
func _seat_riders() -> void:
	if ride.track == null:
		return
	# Not while unloading: the game lets a few off a tick, and seating them
	# again each tick would hold the train there for ever. An empty train
	# does not leave, so they board while it loads.
	if ride.train_phase.is_empty() or ride.train_phase[0] == Ride.Phase.UNLOADING:
		return
	var seats: int = ride.track.seats_per_train()
	if ride.riders.size() < seats:
		ride.riders.resize(seats)
	var k: int = 0
	for gid: int in park.guests.ids:
		if k >= seats:
			break
		if ride.riders[k] == 0:
			ride.riders[k] = gid
		k += 1


func _front(t: TrackRide) -> float:
	return fposmod(t.trains[0].front - TrackRide.CAR_LENGTH * 0.5, t.length())


## Lets the first train go round once without drawing and keeps samples.
func _sample_lap() -> void:
	var t: TrackRide = ride.track
	_lap.clear()
	_pitch.clear()
	for i: int in 6000:
		if t.trains[0].phase != TrackTrain.Phase.STATION:
			break
		park.tick()
		_seat_riders()
	var left: bool = false
	for i: int in 12000:
		park.tick()
		_seat_riders()
		var ph: int = t.trains[0].phase
		if ph == TrackTrain.Phase.STATION:
			if left:
				break
			continue
		left = true
		var xf: Transform3D = t.car_transform(0, 0, 0.0)
		var ground: float = park.world.ground_at(xf.origin.x, xf.origin.z)
		_lap.append(Vector4(_front(t), absf(t.speed(0)), xf.origin.y - ground, rad_to_deg(RideCamera.roll_of(xf.basis))))
		_pitch.append((-xf.basis.z).normalized().y)
	park.events.drain()


## Raises the land over the track round a distance along it (from 8 m
## before to 20 m after), so it runs through a tunnel there. Turns on
## underground building, so the tunnel is drawn.
func _dig(at: float) -> void:
	var t: TrackRide = ride.track
	park.world.underground = true
	var d: float = at - 8.0
	while d < at + 20.0:
		var o: Vector3 = t.frame_at_distance(fposmod(d, t.length())).origin
		var tile: Vector2i = Vector2i(floori(o.x / World.TILE), floori(o.z / World.TILE))
		var top: int = ceili(o.y) + 7
		for dy: int in range(-1, 3):
			for dx: int in range(-1, 3):
				var c: Vector2i = tile + Vector2i(dx, dy)
				park.world.set_corner(c.x, c.y, maxi(park.world.corner(c.x, c.y), top))
		d += 2.0
	print("TOUR %s tunnel dug round %.0f m" % [tag, at])


## A short path beside the track a little ahead of a distance along it, and
## a dozen guests on it, so the train passes close to people (they look up
## and wave: guest_common.gdshaderinc).
func _crowd_beside(at: float) -> void:
	var t: TrackRide = ride.track
	var tiles: Array = []
	for k: int in 4:
		var f: Transform3D = t.frame_at_distance(fposmod(at + 5.0 + 3.0 * k, t.length()))
		var side: Vector3 = (-f.basis.z).cross(Vector3.UP).normalized()
		var o: Vector3 = f.origin + side * 6.0
		var tile: Vector2i = Vector2i(floori(o.x / World.TILE), floori(o.z / World.TILE))
		if tiles.is_empty() or tiles[tiles.size() - 1][0] != tile.x or tiles[tiles.size() - 1][1] != tile.y:
			tiles.append([tile.x, tile.y, BASE, -1])
	var laid: CommandResult = park.execute(WorldArea.path_place(tiles, PathNode.KIND_PATH, "paved"))
	if not laid.ok:
		print("TOUR %s no crowd path: %s" % [tag, laid.error])
		return
	var nodes: Array[int] = []
	for tt: Array in tiles:
		for n: PathNode in park.world.paths.nodes_at(Vector2i(int(tt[0]), int(tt[1]))):
			nodes.append(n.id)
	var ids: PackedInt32Array = park.guests.ids
	for k: int in mini(12, ids.size() - 40):
		var g: Guest = park.guests.by_id[ids[ids.size() - 1 - k]]
		if g == null or not g.inside or g.state != Guest.State.WANDERING:
			continue
		g.node = nodes[k % nodes.size()]
		g.from_node = g.node
		g.seg_a = park.world.paths.node(g.node).center()
		g.seg_b = g.seg_a
	print("TOUR %s crowd beside %.0f m on %d tiles" % [tag, at, tiles.size()])


## Where each spot is, in meters along the track, from the lap samples and
## the pieces.
func _spots() -> Dictionary:
	var t: TrackRide = ride.track
	var out: Dictionary = {}
	var last_lift: int = -1
	for i: int in t.segments.size():
		var seg: TrackSegment = t.segments[i]
		var at: float = t.segment_start(i)
		if seg.flags & TrackSegment.FLAG_LIFT and not out.has("lift"):
			out["lift"] = at + seg.length * 0.5
		if seg.flags & TrackSegment.FLAG_LIFT:
			last_lift = i
		if seg.flags & TrackSegment.FLAG_BRAKE and not out.has("brake") and not seg.flags & TrackSegment.FLAG_STATION:
			out["brake"] = at + seg.length * 0.5
	if last_lift >= 0:
		out["lift_top"] = t.segment_start(last_lift) + t.segments[last_lift].length * 0.92
	var top: float = 0.0
	for s: Vector4 in _lap:
		top = maxf(top, s.y)
	var low_h: float = INF
	var roll: float = 0.0
	for s: Vector4 in _lap:
		if s.y >= top - 0.01 and not out.has("fast"):
			out["fast"] = s.x
		if s.y > top * 0.6 and s.z > 0.0 and s.z < low_h:
			low_h = s.z
			out["low"] = s.x
		if s.z < -1.5 and not out.has("tunnel"):
			out["tunnel"] = fposmod(s.x + 6.0, t.length())
		if s.y > top * 0.4 and absf(s.w) > roll and absf(s.w) < 89.0:
			roll = absf(s.w)
			out["turn"] = s.x
	if roll < 15.0:
		out.erase("turn")
	# The drop: the steepest point in the first 80 m after the lift's top
	# (or after the start, with no lift).
	var from: float = float(out.get("lift_top", 0.0))
	var steep: float = -0.25
	for k: int in _lap.size():
		var ahead: float = _lap[k].x - from
		if ahead > 0.0 and ahead < 80.0 and _pitch[k] < steep:
			steep = _pitch[k]
			out["drop"] = _lap[k].x
	# The story ride: a little before each scene, looking at it.
	if ride.def != null and ride.def.id == "story_ride":
		var k: int = 0
		for p: Array in StoryScenes.places(t, 0.0):
			var c: Vector3 = (p[1] as Transform3D).origin
			var best: float = 0.0
			var near: float = INF
			var d: float = 0.0
			while d < t.length():
				var gap: float = t.frame_at_distance(d).origin.distance_to(c)
				if gap < near:
					near = gap
					best = d
				d += 0.25
			out["scene%d_%s" % [k, p[0]]] = fposmod(best - 3.4, t.length())
			k += 1
	print("TOUR %s spots %s (top %.1f m/s, lap %d ticks)" % [tag, str(out), top, _lap.size()])
	return out


## Ticks until the front car's middle reaches a distance, drawing the last
## stretch, with the light set to the time asked for.
func _ride_to(distance: float, light: String) -> void:
	var t: TrackRide = ride.track
	var total: float = t.length()
	var drawing: bool = false
	var before: float = INF
	for i: int in 14000:
		var at: float = _front(t)
		var ahead: float = fposmod(distance - at, total)
		var moving: bool = t.trains[0].phase != TrackTrain.Phase.STATION
		# A fast train passes the spot between two ticks: ahead jumps up.
		if moving and (ahead < 0.6 or (before < 6.0 and ahead > before + 1.0)):
			break
		before = ahead if moving else INF
		park.tick()
		_seat_riders()
		var speed: float = maxf(absf(t.speed(0)), 1.0)
		if ahead < speed * 2.0 + 3.0 and t.trains[0].phase != TrackTrain.Phase.STATION:
			if not drawing:
				drawing = true
				_set_time(light)
			await _draw(0.0)
		else:
			park.events.drain()
		if not view.is_riding() and not view.start_ride_view(ride.id):
			return
		if i == 13999:
			print("TOUR %s never reached %.0f m: phase %s, state %s, trains %d" % [tag, distance, TrackTrain.Phase.keys()[t.trains[0].phase], Ride.State.keys()[ride.state], t.trains.size()])
	for f: int in 3:
		await _draw(float(f) / 3.0)


func _draw(fraction: float) -> void:
	view.update_view(fraction, park.events.drain(), 1.0 / 60.0)
	await process_frame
	var now: int = Time.get_ticks_usec()
	if _last_us > 0:
		frame_ms.append(float(now - _last_us) / 1000.0)
	_last_us = now


## Moves the clock forward to the time of day asked for (never back).
func _set_time(light: String) -> void:
	var want: int = int(LIGHT_AT[light])
	var pos: int = DayNight.position_at(park.clock.tick)
	var step: int = posmod(want - pos, DayNight.CYCLE_TICKS)
	if step > 400:
		park.clock.tick += step
	_last_us = 0


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var file: String = "%s_%s.png" % [tag, name]
	img.save_png(_abs(out_dir + file))
	shots.append(file)
	var rc: RideCamera = view.ride_camera()
	# Guests close enough across to wave (see guest_common.gdshaderinc).
	var near: int = 0
	var eye: Vector3 = rc.eye().origin
	for gid: int in park.guests.ids:
		var g: Guest = park.guests.by_id[gid]
		if g.inside and Vector2(g.seg_a.x - eye.x, g.seg_a.z - eye.z).length() < 18.0:
			near += 1
	print("TOUR saved %s speed %.1f fov %.1f roll %.1f guests near %d" % [file, rc.speed_mps, rc.camera.fov, rad_to_deg(RideCamera.roll_of(rc.eye().basis)), near])


## Six frames in a row, one tick apart, tiled in a strip.
func _strip(distance: float) -> void:
	var t: TrackRide = ride.track
	await _ride_to(distance - absf(t.speed(0)) * 0.2, "day")
	var strip: Image = Image.create_empty(CELL.x * 3, CELL.y * 2, false, Image.FORMAT_RGB8)
	for f: int in 6:
		park.tick()
		_seat_riders()
		await _draw(0.0)
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(CELL.x - 2, CELL.y - 2, Image.INTERPOLATE_BILINEAR)
		strip.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((f % 3) * CELL.x + 1, (f / 3) * CELL.y + 1))
	strip.save_png(_abs(out_dir + tag + "_strip.png"))


func _wait_station() -> void:
	var t: TrackRide = ride.track
	for i: int in 8000:
		var ph: int = t.trains[0].phase
		if ph == TrackTrain.Phase.STATION:
			break
		park.tick()
		_seat_riders()
	park.events.drain()


func _tour_tracked(name: String) -> void:
	tag = name
	shots.clear()
	await _open_view()
	if not view.start_ride_view(ride.id):
		print("TOUR %s cannot ride (state %s)" % [name, Ride.State.keys()[ride.state]])
		return
	_sample_lap()
	var spots: Dictionary = _spots()
	if args.has("tunnel") and spots.has("low") and not spots.has("tunnel"):
		_dig(float(spots["low"]))
		await _open_view()
		view.start_ride_view(ride.id)
		_sample_lap()
		spots = _spots()
	if spots.has("low"):
		_crowd_beside(float(spots["low"]))
	var lights: PackedStringArray = str(args.get("lights", "day,sunset,night")).split(",", false)
	# bench_only=1 skips the pictures, so the bench is the first ride through.
	if args.has("bench_only"):
		lights = PackedStringArray()
	for light: String in lights:
		var order: Array[String] = []
		for s: String in LIGHT_SPOTS[light]:
			if spots.has(s):
				order.append(s)
		for s: String in spots.keys():
			if s.begins_with("scene") and light != "sunset":
				order.append(s)
		order.sort_custom(func(a: String, b: String) -> bool: return float(spots[a]) < float(spots[b]))
		_wait_station()
		if (LIGHT_SPOTS[light] as Array).has("station"):
			_set_time(light)
			for f: int in 8:
				park.tick()
				_seat_riders()
				await _draw(0.0)
			await _shot("%s_station" % light)
		for s: String in order:
			await _ride_to(float(spots[s]), light)
			await _shot("%s_%s" % [light, s])
		if (LIGHT_SPOTS[light] as Array).has("return"):
			_wait_station()
			for f: int in 40:
				park.tick()
				_seat_riders()
				await _draw(0.0)
			await _shot("%s_return" % light)
	if args.has("bench"):
		await _bench_tracked(spots)
	if args.get("strip", "1") != "0" and spots.has("fast"):
		_wait_station()
		await _strip(float(spots["fast"]))
	view.stop_ride_view()
	_sheet()


## Flat rides: the cycle from the seat, at points through it.
func _tour_flat(name: String) -> void:
	tag = name
	shots.clear()
	await _open_view()
	var cycle: int = int(ride.def.cycle_s) * SimClock.TICKS_PER_SECOND if ride.def != null else 2000
	var seats: int = view.rides.seat_transforms(ride.id).size()
	if ride.riders.size() < seats:
		ride.riders.resize(seats)
	for i: int in mini(seats, park.guests.ids.size()):
		ride.riders[i] = park.guests.ids[i]
	var lights: PackedStringArray = str(args.get("lights", "day,sunset,night")).split(",", false)
	# Towers: the climb, the wait, and the fall second by second from the
	# moment of the drop sound (ride_view.gd TOWER_DROP_AT).
	var tower: bool = name == "freefall_tower" or name == "rocket_tower"
	var cs: float = float(cycle) / float(SimClock.TICKS_PER_SECOND)
	var drop: float = RideView.TOWER_DROP_AT
	var tower_day: Array = [0.25, 0.48, 0.55, drop + 0.7 / cs, drop + 1.4 / cs, drop + 2.2 / cs, drop + 4.0 / cs, 0.9]
	var tower_dark: Array = [0.55, drop + 1.4 / cs]
	for light: String in lights:
		var points: Array = [0.05, 0.3, 0.5, 0.7, 0.95] if light == "day" else [0.5]
		if tower:
			points = tower_day if light == "day" else tower_dark
		for p: float in points:
			if not view.is_riding() and not view.start_ride_view(ride.id):
				print("TOUR %s cannot ride (state %s)" % [name, Ride.State.keys()[ride.state]])
				return
			await _flat_at(p, light, cycle, "")
	view.stop_ride_view()
	if tower:
		# The same from the park camera, close enough to see the car.
		var lo: Vector2i = ride.tiles[0]
		var hi: Vector2i = ride.tiles[0]
		for t: Vector2i in ride.tiles:
			lo = lo.min(t)
			hi = hi.max(t)
		var mid: Vector3 = Vector3(float(lo.x + hi.x + 1) * World.TILE * 0.5, float(BASE) + 20.0, float(lo.y + hi.y + 1) * World.TILE * 0.5)
		view.camera().set_zoom(40.0)
		view.camera().focus_on(mid, true)
		for light: String in lights:
			for p: float in ([0.25, 0.55, drop + 0.7 / cs, drop + 1.4 / cs, drop + 2.2 / cs] if light == "day" else [0.55, drop + 1.4 / cs]):
				await _flat_at(p, light, cycle, "park_")
	_sheet()


## Sets a flat ride to a point of its run (0 to 1), draws it a moment and
## takes a shot named for the light and the point.
func _flat_at(p: float, light: String, cycle: int, prefix: String) -> void:
	_set_time(light)
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = park.clock.tick - int(p * cycle) + 40
	ride.phase_end = ride.phase_start + cycle
	for f: int in 40:
		park.tick()
		ride.phase = Ride.Phase.RUNNING
		await _draw(0.0)
	await _shot("%s%s_%03d" % [prefix, light, roundi(p * 1000.0)])


func _sheet() -> void:
	if shots.is_empty():
		return
	var across: int = 4
	var rows: int = ceili(float(shots.size()) / float(across))
	var sheet: Image = Image.create_empty(CELL.x * across, CELL.y * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in shots.size():
		var img: Image = Image.load_from_file(_abs(out_dir + shots[i]))
		if img == null:
			continue
		img.convert(Image.FORMAT_RGB8)
		img.resize(CELL.x - 4, CELL.y - 4, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % across) * CELL.x + 2, (i / across) * CELL.y + 2))
	sheet.save_png(_abs(out_dir + tag + "_sheet.png"))
	print("TOUR sheet %s (%d shots)" % [tag, shots.size()])


## Frame times riding one lap at night, one tick every three frames: the
## ride camera with its extras, the same without them, and the park camera
## at middle zoom over the ride, each on High and Low. GPU and CPU render
## times from the viewport.
func _bench_tracked(spots: Dictionary) -> void:
	var vp: RID = root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var frames: int = int(str(args.get("frames", "360")))
	# bench_modes picks the modes (ride, ride_plain, park); bench_from a
	# distance in meters to start from instead of just before the drop.
	var modes: PackedStringArray = str(args.get("bench_modes", "ride,ride_plain,park")).split(",", false)
	var from: float = float(str(args.get("bench_from", "-1")))
	# bench_seat=3: ride in that seat (1 is the front seat).
	var seat: int = maxi(0, int(str(args.get("bench_seat", "1"))) - 1)
	# bench_from=tunnel: from 8 m before the dug tunnel's middle spot.
	if str(args.get("bench_from", "")) == "tunnel" and spots.has("tunnel"):
		from = fposmod(float(spots["tunnel"]) - 8.0, ride.track.length())
	elif from < 0.0:
		# From just before the drop: the busiest stretch.
		from = float(spots.get("drop", spots.get("fast", 0.0))) - 4.0
	for low: bool in [false, true]:
		view.set_quality(ViewQuality.Level.LOW if low else ViewQuality.Level.HIGH)
		for mode: String in modes:
			if view.is_riding() and view.ride_camera().seat != seat:
				view.stop_ride_view(false)
			if not view.is_riding():
				view.start_ride_view(ride.id, seat)
			await _ride_to(from, "night")
			if mode == "park":
				view.stop_ride_view()
				view.camera().set_zoom(32.0)
				view.camera().focus_on(ride.track.frame_at_distance(float(spots.get("fast", 0.0))).origin, true)
			elif not view.is_riding():
				view.start_ride_view(ride.id, seat)
			view.ride_camera().fx.visible = mode != "ride_plain"
			var gpu: PackedFloat32Array = PackedFloat32Array()
			var cpu: PackedFloat32Array = PackedFloat32Array()
			var wall: PackedFloat32Array = PackedFloat32Array()
			var last: int = Time.get_ticks_usec()
			for f: int in frames:
				var t0: int = Time.get_ticks_usec()
				if f % 3 == 0:
					park.tick()
					_seat_riders()
				var t1: int = Time.get_ticks_usec()
				view.update_view(float(f % 3) / 3.0, park.events.drain(), 1.0 / 60.0)
				var t2: int = Time.get_ticks_usec()
				await process_frame
				var now: int = Time.get_ticks_usec()
				var ms: float = float(now - last) / 1000.0
				var g: float = RenderingServer.viewport_get_measured_render_time_gpu(vp)
				var c: float = RenderingServer.viewport_get_measured_render_time_cpu(vp)
				# Timing marks for a slow frame: where the train is, and how long
				# the tick, the view update and the render took.
				if ms > 25.0:
					print("TOUR spike %s %s f=%d at=%.1f m frame %.1f ms: tick %.2f view %.2f wait %.2f gpu %.2f cpu %.2f" % [
						"low" if low else "high", mode, f, _front(ride.track), ms, float(t1 - t0) / 1000.0,
						float(t2 - t1) / 1000.0, float(now - t2) / 1000.0, g, c])
				if f > 20:
					gpu.append(g)
					cpu.append(c)
					wall.append(ms)
				last = now
			print("TOUR bench seat %d of %d" % [view.ride_camera().seat + 1, view.seat_count()] if view.is_riding() else "TOUR bench park camera")
			print("TOUR bench %s %s %s: gpu %s | cpu %s | frame %s" % [tag, "low" if low else "high", mode, _stats(gpu), _stats(cpu), _stats(wall)])
	view.ride_camera().fx.visible = true
	view.set_quality(ViewQuality.Level.LOW if str(args.get("quality", "")) == "low" else ViewQuality.Level.HIGH)
	if not view.is_riding():
		view.start_ride_view(ride.id)


func _stats(v: PackedFloat32Array) -> String:
	if v.is_empty():
		return "-"
	var sorted: PackedFloat32Array = v.duplicate()
	sorted.sort()
	var total: float = 0.0
	for x: float in sorted:
		total += x
	return "mean %.2f p95 %.2f worst %.2f" % [total / sorted.size(), sorted[int(sorted.size() * 0.95)], sorted[sorted.size() - 1]]

