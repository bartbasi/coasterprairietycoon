# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Checks the karts' place numbers after a real race in a real park: builds a
## kart track with gates and a queue joined to the park's paths, tests and
## opens it, runs the park with its guests until a race has finished, then
## shows the park and checks each kart's number against the sim's place.
## From the repo root:
##     timeout 900 godot --headless --path . -s res://tests/render/kart_race_check.gd -- park=sandbox_meadow
## Prints KART lines and exits 0 when the numbers match, 1 otherwise.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const KARTS: Array = ["straight", "straight", "straight", "curve_medium_r", "straight", "straight", "curve_small_r", "curve_small_l", "straight",
	"curve_tight_r", "straight", "straight", "curve_medium_l", "curve_small_r", "straight", "straight", "straight", "straight"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var park: Park = ParkSetup.new_park(1, str(args.get("park", "sandbox_meadow")))
	park.finance.cash = 10000000
	var bot: RefCounted = Autopilot.new()
	print("KART available: ", RideArea.is_available(park, "go_karts"), " map ", park.world.width, "x", park.world.height, " groups ", park.scenario.def.groups)
	var r: Ride = null
	for y: int in range(6, park.world.height - 30, 4):
		for x: int in range(4, park.world.width - 30, 4):
			var area: Array = []
			for dy: int in range(-3, 24):
				for dx: int in range(-2, 26):
					area.append(Vector2i(x + dx, y + dy))
			if not _free_enough(park, area) or not _level(park, x, y):
				continue
			bot._clear_tiles(park, area, 8)
			r = Fx.layout(park, x, y, park.world.tile_low(Vector2i(x, y)), KARTS, true, true, "go_karts")
			if r != null and r.track.is_circuit_complete():
				print("KART track at ", x, ",", y)
				break
			if r != null:
				park.execute(RideArea.ride_demolish(r.id))
			r = null
		if r != null:
			break
	if r == null:
		print("KART no room for the track")
		quit(1)
		return
	var tiles: Array[Vector2i] = r.track.station_tiles(0)
	var y0: int = tiles[0].y
	# The gates on the north side, entrance at the west end, exit at the east,
	# on the first tiles where the ground lets them stand.
	var ent: Vector2i = Vector2i(-1, -1)
	var ex: Vector2i = Vector2i(-1, -1)
	for side: int in [-1, 1]:
		for t: Vector2i in tiles:
			var g: Vector2i = Vector2i(t.x, t.y + side)
			var dir: int = 0 if side < 0 else 2
			if ent.x < 0:
				bot._clear_tiles(park, [g], 8)
				if park.execute(RideArea.ride_gate(r.id, "entrance", g.x, g.y, dir)).ok:
					ent = g
					continue
			if ex.x < 0 and g != ent:
				bot._clear_tiles(park, [g], 8)
				var res: CommandResult = park.execute(RideArea.ride_gate(r.id, "exit", g.x, g.y, dir))
				if res.ok:
					ex = g
				else:
					print("KART exit at ", g, ": ", res.error, " ", park.world.tile_low(g), " station z ", r.track.station_z)
	print("KART entrance ", ent, " exit ", ex)
	var out_e: Vector2i = Vector2i(0, -1) if ent.y < y0 else Vector2i(0, 1)
	var out_x: Vector2i = Vector2i(0, -1) if ex.y < y0 else Vector2i(0, 1)
	var exit_tiles: Array = [ex + out_x, ex + out_x * 2]
	var queue_tiles: Array = [ent + out_e * 3, ent + out_e * 2, ent + out_e]
	bot._lay_path(park, exit_tiles, PathNode.KIND_PATH)
	bot._lay_path(park, queue_tiles, PathNode.KIND_QUEUE)
	var avoid: Array = exit_tiles + queue_tiles
	bot._lay_path(park, bot._route(park, exit_tiles[1], avoid), PathNode.KIND_PATH)
	bot._lay_path(park, bot._route(park, queue_tiles[0], avoid), PathNode.KIND_PATH)
	ParkSetup.run_ticks(park, 1)
	print("KART test ", park.execute(RideArea.ride_test(r.id, true)).error)
	var ticks: int = 0
	while r.state == Ride.State.TESTING and ticks < 20000:
		ParkSetup.run_ticks(park, 20)
		ticks += 20
	print("KART state after test ", int(r.state), " '", r.test_fail, "' karts ", r.track.trains.size())
	var placed: bool = false
	var days: int = 0
	while not placed and days < 40 * 20:
		ParkSetup.run_ticks(park, SimClock.TICKS_PER_DAY / 20)
		days += 1
		for k: int in r.track.trains.size():
			if r.track.place(k) > 0:
				placed = true
	print("KART guests ", park.guests.in_park, " riders total ", r.riders_total, " placed ", placed, " after ", days / 20.0, " days")
	if not placed:
		quit(1)
		return
	# Wait for the rest of the race to finish, a little.
	for i: int in 40:
		park.tick()
	var view: ParkView = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().set_zoom(16.0)
	# Look at the karts, so none is off screen.
	var mid: Vector3 = Vector3.ZERO
	for k: int in r.track.trains.size():
		mid += r.track.car_transform(k, 0).origin / float(r.track.trains.size())
	view.camera().focus_on(mid, true)
	view.update_view(0.0, [], 0.016)
	view.camera().set_zoom(40.0)
	view.update_view(0.0, [], 0.016)
	var v: Object = view.tracks._rides[r.id]
	print("KART level ", view.tracks._level, " cars ", (v.get("cars") as Array).size(), " cars per kart ", r.track.cars)
	var labels: Array = v.get("places")
	var ok: bool = labels.size() == r.track.trains.size()
	for k: int in r.track.trains.size():
		var p: int = r.track.place(k)
		var label: Label3D = labels[k] if k < labels.size() else null
		var shown: String = label.text if label != null and label.visible else ""
		print("KART kart %d place %d label '%s'" % [k, p, shown])
		ok = ok and shown == (str(p) if p > 0 else "")
	print("KART result ", "ok" if ok else "MISMATCH")
	view.queue_free()
	quit(0 if ok else 1)


## Level ground along the station, its gates and the queue.
func _level(park: Park, x: int, y: int) -> bool:
	var z: int = park.world.tile_low(Vector2i(x, y))
	for dy: int in range(-4, 5):
		for dx: int in range(-1, 8):
			var t: Vector2i = Vector2i(x + dx, y + dy)
			if not park.world.in_map(t) or park.world.tile_low(t) != z or park.world.tile_top(t) != z:
				return false
	return true


func _free_enough(park: Park, area: Array) -> bool:
	for t: Vector2i in area:
		if not park.world.in_map(t) or not park.world.is_owned(t):
			return false
		if not park.world.paths.nodes_at(t).is_empty():
			return false
	return true
