# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Rides along on every ride that is placed whole (not built from track),
## set up the way a player does it: placed, an entrance and an exit with a
## queue and a path joined to the park's paths, opened with the open command.
## Each is ridden for 300 ticks; it passes when the view stays in a seat the
## whole time. From the repo root:
##     bash scripts/cpu.sh 300 --path . -s res://tests/render/ride_along_check.gd
## Prints one RIDE line per ride and exits with 1 when any fails.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
## Map size and the spacing of the ride slots on it.
const SIZE: int = 128
const SLOT: int = 13

var park: Park
var view: ParkView


func _initialize() -> void:
	park = Fx.park(SIZE)
	var lib: DefLibrary = park.defs
	var ids: Array = lib.rides.keys()
	ids.sort()
	var placed: Array[Ride] = []
	var slot: int = 0
	var problems: int = 0
	for id: String in ids:
		var def: RideDef = lib.rides[id]
		@warning_ignore("integer_division")
		var per: int = SIZE / SLOT
		var x: int = 4 + (slot % per) * SLOT
		@warning_ignore("integer_division")
		var y: int = 4 + (slot / per) * SLOT
		var r: CommandResult = park.execute(RideArea.ride_place(id, x, y, 0))
		if not r.ok:
			if def.kind == "flat" and r.error == "no_shore":
				# Boats on a lake: this flat test map has no water.
				print("RIDE %s skipped (needs a shore)" % id)
			elif def.kind == "flat":
				print("RIDE %s FAIL cannot place: %s" % [id, r.error])
				problems += 1
			# Else built from track: not a ride to place whole.
			continue
		slot += 1
		var ride: Ride = park.rides.ride(int(r.data.get("id", 0)))
		var why: String = _open(ride)
		if not why.is_empty():
			print("RIDE %s FAIL cannot open: %s" % [id, why])
			problems += 1
			continue
		placed.append(ride)
	for i: int in 2:
		park.tick()
	park.events.drain()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.update_view(0.0, [], 1.0 / 60.0)
	for ride: Ride in placed:
		var result: String = _ride_along(ride)
		if not result.begins_with("ok") and not result.begins_with("skipped"):
			problems += 1
		print("RIDE %s %s" % [ride.def.id, result])
	print("RIDE done: %d rides, %d problems" % [placed.size(), problems])
	view.free()
	quit(1 if problems > 0 else 0)


## Gates on the south side, a queue and a path out, a row joining them, then
## the open command. Returns "" when open, else why not.
func _open(r: Ride) -> String:
	var lo: Vector2i = r.tiles[0]
	var hi: Vector2i = r.tiles[0]
	for t: Vector2i in r.tiles:
		lo = lo.min(t)
		hi = hi.max(t)
	var south: int = World.DIRS.find(Vector2i(0, 1))
	var ent: Vector2i = Vector2i(lo.x, hi.y + 1)
	var ex: Vector2i = Vector2i(hi.x, hi.y + 1)
	var w: World = park.world
	var g1: CommandResult = park.execute(RideArea.ride_gate(r.id, "entrance", ent.x, ent.y, south))
	if not g1.ok:
		return "entrance: " + g1.error
	var g2: CommandResult = park.execute(RideArea.ride_gate(r.id, "exit", ex.x, ex.y, south))
	if not g2.ok:
		return "exit: " + g2.error
	park.execute(WorldArea.path_place([WorldArea.ground_tile(w, ent + Vector2i(0, 1))], PathNode.KIND_QUEUE, "paved"))
	var row: Array = [WorldArea.ground_tile(w, ex + Vector2i(0, 1))]
	for x: int in range(lo.x, hi.x + 1):
		row.append(WorldArea.ground_tile(w, Vector2i(x, hi.y + 3)))
	park.execute(WorldArea.path_place(row, PathNode.KIND_PATH, "paved"))
	var opened: CommandResult = park.execute(RideArea.ride_open(r.id))
	if not opened.ok:
		return "open: " + opened.error
	return ""


## Rides along for 300 ticks. "ok ..." when the eye stayed in a seat.
func _ride_along(r: Ride) -> String:
	if r.state != Ride.State.OPEN:
		return "FAIL not open before riding (state %d)" % r.state
	if view.rides.seat_transforms(r.id).is_empty():
		# A walk in attraction: no seat to ride along in (DESIGN 22.6).
		return "skipped (no seats)"
	if not view.can_ride(r.id):
		return "FAIL cannot ride (seats %d)" % view.rides.seat_transforms(r.id).size()
	var ended: Array[String] = []
	var on_end: Callable = func(why: String) -> void: ended.append(why)
	view.ride_view_ended.connect(on_end)
	# Running, so the ride along sees it move (no guests come in this park).
	r.phase = Ride.Phase.RUNNING
	r.phase_start = park.clock.tick
	r.phase_end = park.clock.tick + 4000
	if not view.start_ride_view(r.id):
		view.ride_view_ended.disconnect(on_end)
		return "FAIL start_ride_view returned false"
	var far: float = 0.0
	var phases: Dictionary[int, bool] = {}
	var none: Array[Dictionary] = []
	for i: int in 300:
		park.tick()
		var events: Array[Dictionary] = park.events.drain()
		phases[r.phase] = true
		for f: int in 3:
			view.update_view(float(f) / 3.0, events if f == 0 else none, 1.0 / 60.0)
			if not view.is_riding():
				break
			var best: float = INF
			for s: Transform3D in view.rides.seat_transforms(r.id):
				best = minf(best, s.origin.distance_to(view.ride_camera().eye().origin))
			far = maxf(far, best)
		if not view.is_riding():
			break
	var riding: bool = view.is_riding()
	view.stop_ride_view()
	view.ride_view_ended.disconnect(on_end)
	if not riding:
		return "FAIL the view ended: %s (state %d)" % [", ".join(ended), r.state]
	if far > 1.5:
		return "FAIL the eye left the seats (%.2f m)" % far
	return "ok (eye within %.2f m of a seat, phases seen %d)" % [far, phases.size()]
