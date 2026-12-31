# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Helpers for the track tests: a flat owned park with the real coaster
## definitions, and a way to build through TrackBuilder like the window does.

static var _library: DefLibrary


## The real definitions, loaded once.
static func library() -> DefLibrary:
	if _library == null:
		_library = DefLoader.new().load_all()
	return _library


## A flat 64 by 64 park at height 0, all owned, with plenty of cash.
static func park(size: int = 64, base: int = 0) -> Park:
	var p: Park = Park.new(library(), 11)
	p.world.setup(size, size, base)
	p.world.set_owned_rect(Rect2i(0, 0, size, size), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	return p


## Builds the station and returns the ride id, 0 on failure.
static func start(p: Park, x: int, y: int, z: int, dir: int, length: int = 6, def_id: String = "looping_coaster") -> int:
	var result: CommandResult = p.execute(TrackArea.track_start(def_id, x, y, z, dir, length))
	if not result.ok:
		return 0
	return int(result.data["id"])


## Builds the next piece toward a target, like pressing Build in the window.
## Returns the piece id built, or "" with the reason in the error.
static func build(p: Park, ride_id: int, turn: int, slope: int, bank: int, size: String = "medium", element: String = "", modifier: String = "", front: bool = true) -> String:
	var cmd: Dictionary = TrackBuilder.next_piece(p, ride_id, front, TrackBuilder.target(turn, slope, bank, size, element, modifier))
	if cmd.is_empty():
		return ""
	var result: CommandResult = p.execute(cmd)
	if not result.ok:
		return "!" + result.error
	return str(cmd["piece"])


## Builds the same target n times. Returns the ids joined by spaces.
static func repeat(p: Park, ride_id: int, n: int, turn: int, slope: int, bank: int, size: String = "medium", modifier: String = "") -> String:
	var out: PackedStringArray = PackedStringArray()
	for i: int in n:
		out.append(build(p, ride_id, turn, slope, bank, size, "", modifier))
	return " ".join(out)


## Builds until the end reaches a slope and bank, at most limit pieces.
static func until_level(p: Park, ride_id: int, slope: int, bank: int, limit: int = 8, modifier: String = "") -> String:
	var out: PackedStringArray = PackedStringArray()
	for i: int in limit:
		var t: TrackRide = p.rides.ride(ride_id).track
		var e: Dictionary = t.end_state(true)
		if int(e["slope"]) == slope and int(e["bank"]) == bank:
			break
		out.append(build(p, ride_id, 0, slope, bank, "medium", "", modifier))
	return " ".join(out)


## Runs the ride's test to the end. Returns the ticks it took.
static func run_test(p: Park, ride_id: int, limit: int = 20 * 900) -> int:
	var r: Ride = p.rides.ride(ride_id)
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < limit and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	return n


static func describe(m: RideMeasurements) -> String:
	if m == null:
		return "no measurements"
	return "L %.1f m, T %.1f s, v_max %.2f m/s, v_avg %.2f m/s, g_v %.2f to %.2f, g_lat %.2f, air %.2f s, drops %d (biggest %.1f m), inversions %d, height %.1f m" % [
		m.length, m.lap_time, m.top_speed, m.average_speed, m.g_vertical_max, m.g_vertical_min,
		m.g_lateral, m.airtime, m.drops, m.biggest_drop, m.inversions, m.max_height]


## Builds the station at (x, y) heading east at height z, then each piece id
## in order at the front. "id:lift", "id:brake" and so on add a modifier.
## With close, finishes with TrackBuilder.close_circuit; with gentle false,
## with the plain closing route that never adds a brake. def_id is the
## coaster type. Returns the ride, or null with the reason printed.
static func layout(p: Park, x: int, y: int, z: int, ids: Array, close: bool = true, gentle: bool = true, def_id: String = "looping_coaster") -> Ride:
	var id: int = start(p, x, y, z, 1, 6, def_id)
	if id == 0:
		print("    layout: station refused")
		return null
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		var modifier: String = parts[1] if parts.size() > 1 else ""
		var res: CommandResult = p.execute(TrackArea.track_build(id, true, parts[0], modifier, 80 if modifier == "brake" else 0))
		if not res.ok:
			print("    layout: %s refused: %s %s" % [item, res.error, res.data])
			return null
	var r: Ride = p.rides.ride(id)
	if close and not gentle and not r.track.is_circuit_complete():
		var plain: Array = []
		for piece: String in TrackBuilder.find_route(p, r, id, false):
			plain.append(piece)
		return layout_more(p, r, plain)
	if close and not r.track.is_circuit_complete():
		var route: Dictionary = TrackBuilder.close_circuit(p, id)
		if route.is_empty():
			print("    layout: no closing route from ", r.track.end_state(true))
			return null
		var res: CommandResult = p.execute(route)
		if not res.ok:
			print("    layout: route refused: %s %s" % [res.error, res.data])
			return null
	return r


## Builds more pieces at the front of a ride, as layout() does.
static func layout_more(p: Park, r: Ride, ids: Array) -> Ride:
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		var modifier: String = parts[1] if parts.size() > 1 else ""
		var res: CommandResult = p.execute(TrackArea.track_build(r.id, true, parts[0], modifier, 80 if modifier == "brake" else 0))
		if not res.ok:
			print("    layout: %s refused: %s %s" % [item, res.error, res.data])
			return null
	return r


## n copies of an id, for layout().
static func times(id: String, n: int) -> Array:
	var out: Array = []
	for i: int in n:
		out.append(id)
	return out


## The test lift and drop: up to 5 + 2 n meters with the chain, and back down
## to the ground.
static func hill(n: int, lift: bool = true) -> Array:
	var mod: String = ":lift" if lift else ""
	var out: Array = ["slope_0_1" + mod]
	out.append_array(times("slope_1_1" + mod, n))
	out.append("slope_1_0" + mod)
	out.append("slope_0_m1")
	out.append_array(times("slope_m1_m1", n))
	out.append("slope_m1_0")
	return out
