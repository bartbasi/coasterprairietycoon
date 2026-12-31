# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Makes a measuring park with coasters for the phone: takes a saved park
## (the full sandbox park of about 2,000 guests), makes room in four places
## and builds four large coasters there from data/designs, joins each to
## the paths (RideLink, as the one tap join does), tests and opens them, and
## runs the park until trains run with riders. Then saves it with SaveStore
## and copies the save to out. Two of the coasters stand by the park gate,
## in the view the park opens with.
## From the repo root:
##     BATCH_OFF=1 bash scripts/cpu.sh 600 --path . --script res://tests/render/coaster_park.gd -- in=<sb_m4.json> out=<sb_coasters.json> [designs=<id,id,...>]
## designs= replaces the four below; the first two then stand in the start
## view. keep_all=1 never takes a ride or stall away.
## Each coaster goes where taking away what stands there (rides, stalls,
## scenery, path pieces) costs least: a path piece that would no longer reach
## the gate counts most, so the paths stay joined. The first two look for a
## place in the view the park opens with (at the park screen's start zoom on
## the folding phone's inner screen, about 30 by 22 tiles round the tile 5
## in from the gate), the others anywhere.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
## [design, true when it should stand in the start view].
const DESIGNS: Array = [
	["wooden_coaster_old_oak_rumbler", true],
	["mine_train_rusty_pick_run", true],
	["hyper_coaster_skyline_strider", false],
	["looping_coaster_hoop_parade", false],
]
## The start view (UiParkScreen.START_INLAND_TILES, START_ZOOM_DP 34 on a
## screen about 830 by 690 dp): tiles with |dx - dy| and |dx + dy| within
## these of the start tile are on screen.
const INLAND: int = 5
const VIEW_ACROSS: int = 13
const VIEW_DOWN: int = 21
## Ticks to run after opening: one game minute.
const RUN_TICKS: int = 1200
const SLOT: String = "sb_coasters"

var args: Dictionary = {}
var park: Park
## The coasters built so far: never taken away again.
var keep: Dictionary[int, bool] = {}
## The same ground with nothing on it, to try a design on: a place counts
## only when the design fits there with its station on the ground, so the
## gates stand on the ground too.
var bare: Park
## Guests in the park as it was loaded.
var loaded_guests: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	if not args.has("in") or not args.has("out"):
		print("PARK give in=<saved park> out=<where the new save goes>")
		quit(1)
		return
	var lib: DefLibrary = ParkSetup.library()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(args["in"])))
	park = SaveStore.park_from_dict(data as Dictionary, lib) if data is Dictionary else null
	if park == null:
		print("PARK could not load ", args["in"], ": ", SaveStore.last_error)
		quit(1)
		return
	var cash: int = park.finance.cash
	park.finance.cash = 2_000_000_000
	bare = Park.new(lib, 1)
	bare.world.setup(park.world.width, park.world.height, 0)
	bare.world.corners = park.world.corners.duplicate()
	bare.world.water = park.world.water.duplicate()
	bare.world.set_owned_rect(Rect2i(0, 0, park.world.width, park.world.height), true)
	bare.finance.cash = 2_000_000_000
	loaded_guests = park.guests.ids.size()
	# The coasters the park has already stay.
	for id: int in park.rides.ids:
		if park.rides.ride(id).track != null:
			keep[id] = true
	print("PARK loaded: %d guests, %d rides, gate %s" % [park.guests.ids.size(), park.rides.ids.size(), park.world.gate_tile])
	var built: Array[Ride] = []
	var list: Array = DESIGNS
	if args.has("designs"):
		list = []
		for id: String in str(args["designs"]).split(",", false):
			if lib.designs.has(id):
				list.append([id, list.size() < 2])
			else:
				print("PARK no design ", id)
	for item: Array in list:
		var r: Ride = _build(lib.designs[str(item[0])] as TrackDesign, bool(item[1]))
		if r != null:
			built.append(r)
			keep[r.id] = true
			# Joined at once, so the next place found leaves its paths be.
			_join(r)
	# A later place may have taken a way away: join again what lost its way.
	for r: Ride in built:
		if not RideLink.first_problem(park, r).is_empty():
			_join(r)
	for r: Ride in built:
		_open(r)
	# Guests sent home by the rides taken away come back through the gate,
	# one every other tick, up to the number the park had.
	var had: int = loaded_guests
	for t: int in RUN_TICKS:
		if t % 2 == 0 and park.guests.ids.size() < had:
			park.guests._spawn(park, park.clock.tick)
		park.tick()
	park.events.drain()
	park.finance.cash = cash
	var riding: int = 0
	for r: Ride in built:
		var aboard: int = r.riders.size()
		riding += aboard
		print("PARK %s: %s, %d trains, %d aboard, queue %d, %d rode so far" % [r.def.id, Ride.State.keys()[r.state], r.track.trains.size(), aboard, r.queue.size(), r.riders_total])
	print("PARK after: %d guests, %d rides, %d coasters built, %d riding them, %d path pieces not reaching the gate" % [park.guests.ids.size(), park.rides.ids.size(), built.size(), riding, _cut_off()])
	_save()
	quit(0)


## Finds the cheapest place for the design (see the top), clears it and
## builds it there at the lowest height that fits.
func _build(d: TrackDesign, in_view: bool) -> Ride:
	var w: World = park.world
	var start: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * INLAND
	var home: Dictionary[int, bool] = _reach(Rect2i())
	var options: Array = []
	for rot: int in 4:
		var f0: Rect2i = d.footprint(Vector2i.ZERO, rot)
		for y: int in range(1, w.height - f0.size.y - 1):
			for x: int in range(1, w.width - f0.size.x - 1):
				var at: Vector2i = Vector2i(x, y) - f0.position
				var f: Rect2i = d.footprint(at, rot)
				if in_view and not _seen(f, start):
					continue
				var cost: int = _cost(f.grow(1), home)
				if cost < (1 << 30):
					options.append([cost, at, rot, f])
	options.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var best: Array = []
	var area: CommandArea = bare.area_of("design_place")
	for o: Array in options:
		var spot: Vector2i = o[1]
		var cmd: Dictionary = DesignArea.design_place(d.to_dict(), spot.x, spot.y, w.corner(spot.x, spot.y), int(o[2]))
		var tried: CommandResult = area.check(bare, cmd)
		if tried.ok and (tried.data.get("skipped", []) as Array).is_empty():
			best = o
			break
	if best.is_empty():
		if in_view:
			print("PARK %s has no place in the start view, trying anywhere" % d.id)
			return _build(d, false)
		print("PARK %s has no place with its station on the ground" % d.id)
		return null
	var best_cost: int = best[0]
	best = best.slice(1)
	var place: Rect2i = (best[2] as Rect2i).grow(1)
	_clear(place)
	var at: Vector2i = best[0]
	var rot: int = best[1]
	var ground: int = w.corner(at.x, at.y)
	for up: int in 16:
		var res: CommandResult = park.execute(DesignArea.design_place(d.to_dict(), at.x, at.y, ground + up, rot))
		if res.ok:
			print("PARK placed %s at %s turn %d height %d over ground %d, footprint %s, cost %d" % [d.id, at, rot, ground + up, ground, best[2], best_cost])
			return park.rides.ride(int(res.data["id"]))
		if up == 0:
			var tile: Variant = res.data.get("tile", null)
			print("PARK %s at height %d: %s %s %s" % [d.id, ground, res.error, res.data, w.elements_at(tile as Vector2i) if tile is Vector2i else []])
	print("PARK %s does not fit at %s" % [d.id, at])
	return null


## True when an eighth of the rectangle or more is on the start screen.
func _seen(f: Rect2i, start: Vector2i) -> bool:
	var n: int = 0
	for y: int in range(f.position.y, f.end.y):
		for x: int in range(f.position.x, f.end.x):
			var dx: int = x - start.x
			var dy: int = y - start.y
			if absi(dx - dy) <= VIEW_ACROSS and absi(dx + dy) <= VIEW_DOWN:
				n += 1
	return n * 8 >= f.get_area()


## What clearing a rectangle costs: each path piece outside it that would no
## longer reach the gate 200, each ride or stall in it 20, each path piece in
## it 1. Not owned land or the gate's own path: never.
func _cost(r: Rect2i, home: Dictionary[int, bool]) -> int:
	var w: World = park.world
	var cost: int = 0
	var seen: Dictionary[int, bool] = {}
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var t: Vector2i = Vector2i(x, y)
			if not w.is_owned(t):
				return 1 << 30
			for e: Dictionary in w.elements_at(t):
				var k: int = int(e["kind"])
				var id: int = int(e["id"])
				if k == World.EL_GATE or (k == World.EL_PATH and id == w.gate_node) or ((k == World.EL_RIDE or k == World.EL_TRACK) and keep.has(id)):
					return 1 << 30
				if args.has("keep_all") and (k == World.EL_RIDE or k == World.EL_TRACK or k == World.EL_STALL):
					return 1 << 30
				if k == World.EL_PATH:
					cost += 1
				elif (k == World.EL_RIDE or k == World.EL_TRACK or k == World.EL_STALL) and not seen.has(k * 100000 + id):
					seen[k * 100000 + id] = true
					cost += 20
	if cost == 0:
		return 0
	var left: Dictionary[int, bool] = _reach(r)
	for id: int in home:
		var n: PathNode = w.paths.node(id)
		if not left.has(id) and not r.has_point(n.tile):
			cost += 200
	return cost


## The path pieces that reach the gate's piece over links, leaving out those
## inside cut.
func _reach(cut: Rect2i) -> Dictionary[int, bool]:
	var g: PathGraph = park.world.paths
	var out: Dictionary[int, bool] = {}
	var first: int = park.world.gate_node
	if g.node(first) == null:
		return out
	var todo: PackedInt32Array = PackedInt32Array([first])
	out[first] = true
	while not todo.is_empty():
		var id: int = todo[todo.size() - 1]
		todo.remove_at(todo.size() - 1)
		for next: int in g.node(id).links:
			if next == 0 or out.has(next):
				continue
			var n: PathNode = g.node(next)
			if n == null or cut.has_point(n.tile):
				continue
			out[next] = true
			todo.append(next)
	return out


## The highest ground corner under a rectangle.
func _ground(rect: Rect2i) -> int:
	var w: World = park.world
	var top: int = 0
	for y: int in range(rect.position.y, rect.end.y + 1):
		for x: int in range(rect.position.x, rect.end.x + 1):
			if x >= 0 and y >= 0 and x <= w.width and y <= w.height:
				top = maxi(top, w.corner(x, y))
	return top


## Takes away every ride, stall, scenery item and path piece in a rectangle,
## but not the gate's own path.
func _clear(place: Rect2i) -> void:
	var w: World = park.world
	var rides: Array[int] = []
	var stalls: Array[int] = []
	var scenery: Array[int] = []
	var paths: Array[int] = []
	for y: int in range(place.position.y, place.end.y):
		for x: int in range(place.position.x, place.end.x):
			for e: Dictionary in w.elements_at(Vector2i(x, y)):
				var id: int = int(e["id"])
				match int(e["kind"]):
					World.EL_RIDE, World.EL_TRACK:
						if not rides.has(id) and not keep.has(id):
							rides.append(id)
					World.EL_STALL:
						if not stalls.has(id):
							stalls.append(id)
					World.EL_SCENERY:
						if not scenery.has(id):
							scenery.append(id)
					World.EL_PATH:
						if not paths.has(id) and id != w.gate_node:
							paths.append(id)
	for id: int in rides:
		park.execute(RideArea.ride_demolish(id))
	for id: int in stalls:
		park.execute(RideArea.stall_demolish(id))
	for id: int in scenery:
		park.execute(WorldArea.scenery_remove(id))
	# Riders get off first: a ride goes when it is empty. A flat ride's
	# cycle is cut short (a bench park, not a game: the riders get off now).
	for t: int in 1200:
		var left: bool = false
		for id: int in rides:
			var r: Ride = park.rides.ride(id)
			if r != null:
				left = true
				if r.track == null and r.phase_end > park.clock.tick + 1:
					r.phase_end = park.clock.tick + 1
		if not left:
			break
		park.tick()
	for id: int in rides:
		var r: Ride = park.rides.ride(id)
		if r != null:
			print("PARK %s (%d) is still there: %s, phase %d, %d riders" % [r.def.id, id, Ride.State.keys()[r.state], r.phase, r.riders.size()])
	if not paths.is_empty():
		var res: CommandResult = park.execute(WorldArea.path_remove(paths))
		if not res.ok:
			print("PARK paths in %s stay: %s" % [place, res.error])
	print("PARK cleared %s: %d rides, %d stalls, %d scenery, %d path pieces" % [place, rides.size(), stalls.size(), scenery.size(), paths.size()])


## Joins the ride to the paths as the one tap join does.
func _join(r: Ride) -> void:
	RideLink.forget()
	var plan: Dictionary = RideLink.plan_ride(park, r.id)
	var done: int = 0
	for cmd: Dictionary in plan["commands"] as Array:
		if park.execute(cmd).ok:
			done += 1
	print("PARK join %s: %s, %d of %d commands, %s" % [r.def.id, "ok" if bool(plan["ok"]) else "not ok", done, (plan["commands"] as Array).size(), plan.get("text", "")])


func _open(r: Ride) -> void:
	park.execute(RideArea.ride_test(r.id, true))
	var n: int = 0
	while n < 30000 and r.state == Ride.State.TESTING:
		park.tick()
		n += 1
	if r.state != Ride.State.OPEN:
		print("PARK %s did not open: %s, %s" % [r.def.id, r.test_fail, park.rides.open_problem(park, r)])
	# Trains leave after 20 seconds with whoever is aboard.
	park.execute(RideArea.ride_set(r.id, "max_wait_s", 20))
	park.events.drain()


## Path pieces that do not lead to the gate.
func _cut_off() -> int:
	var home: Dictionary[int, bool] = RideLink.reachable(park)
	var n: int = 0
	for id: int in park.world.paths.ids:
		var node: PathNode = park.world.paths.node(id)
		if node != null and node.kind == PathNode.KIND_PATH and not home.has(id):
			n += 1
	return n


## Saves through SaveStore in a folder of its own, reads it back the same way,
## and copies the file to out.
func _save() -> void:
	SaveStore.use_dev_folder("coaster_park")
	var problem: String = SaveStore.save_park(park, SLOT)
	if problem != "":
		print("PARK save failed: ", problem)
		return
	var back: Park = SaveStore.load_park(SLOT, ParkSetup.library())
	if back == null:
		print("PARK the save does not load: ", SaveStore.last_error)
		return
	var coasters: int = 0
	for id: int in back.rides.ids:
		if back.rides.ride(id).track != null:
			coasters += 1
	var from: String = SaveStore.parks_dir().path_join(SLOT + ".json")
	var out: String = str(args["out"])
	var err: Error = DirAccess.copy_absolute(ProjectSettings.globalize_path(from), out)
	print("PARK saved and loaded back: %d guests, %d coasters; copied to %s (%s)" % [back.guests.ids.size(), coasters, out, error_string(err)])
