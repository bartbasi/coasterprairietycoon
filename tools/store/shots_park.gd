# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The showpiece park for the store pictures (tools/store/shots.gd), built
## through the game's own commands in the sandbox meadow: an avenue from the
## gate to a plaza, a ring of streets, a looping coaster over the hill, a big
## wheel by the lake, flat rides, stalls on the avenue, lamps and benches,
## flower beds along the paths and trees on the free land. Every ride is
## joined by the game's Connect for me plan (RideLink), tested and opened,
## then the park runs until it is busy. Nothing is read from outside the repo.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")

const SCENARIO: String = "sandbox_meadow"
## The ground height of the meadow (its map base).
const BASE: int = 12
## The cash the park shows in the pictures, in cents.
const CASH_SHOWN: int = 8642000

## Notes on what failed, one line each, for the run's log.
var notes: PackedStringArray = PackedStringArray()
var park: Park
## Ride ids by role: "coaster", "wheel", "flume" and so on.
var ids: Dictionary[String, int] = {}
var _partial: bool = false
## The land the half built coaster has to itself: no trees on it.
const HALF_LAND: Rect2i = Rect2i(0, 43, 32, 21)


## Flat rides packed round the middle after the named ones, nearest first.
const FILL: Array[String] = ["circus_tent", "lantern_wheel", "comet_swings", "haunted_house", "umbrella_whirl", "twin_hammers", "airship_swing", "rocket_tower", "flying_carpet", "windmill_wheel"]
## The middle of the park, where the pictures look.
const MIDDLE: Vector2i = Vector2i(30, 37)
## Where the launch pads go: the middle of the pictures.
const PADS_AROUND: Vector2i = Vector2i(32, 36)


## With partial, the north west keeps no coaster and gets a half built one
## instead, for the picture of the builder.
func build(park_seed: int = 7, partial: bool = false) -> Park:
	park = ParkSetup.new_park(park_seed, SCENARIO)
	for def_id: String in park.defs.rides.keys():
		(park.defs.rides[def_id] as RideDef).breakdowns = PackedStringArray()
	park.world.set_owned_rect(Rect2i(0, 0, park.world.width, park.world.height), true)
	# Building money, taken back at the end so the park shows a sensible sum.
	park.finance.add(park, "L01", 50000000)
	_partial = partial
	_streets()
	if partial:
		_half_built()
	else:
		_coaster("coaster", "looping_coaster_ribbon_loops", Rect2i(0, 43, 31, 19))
	_coaster("water", "water_coaster_puddle_jumper", Rect2i(35, 47, 29, 17))
	_coaster("wooden", "wooden_coaster_old_oak_rumbler", Rect2i(0, 0, 37, 20))
	_flat("wheel", "big_wheel", Vector2i(22, 36))
	_flat("carousel", "grand_carousel", Vector2i(26, 28))
	_flat("cups", "spinning_cups", Vector2i(38, 30))
	_flat("swings", "swing_tower", Vector2i(10, 36))
	_flat("ship", "swinging_ship", Vector2i(44, 38))
	_flat("bumper", "bumper_cars", Vector2i(52, 40))
	_flat("tower", "observation_tower", Vector2i(38, 24))
	_flat("drop", "freefall_tower", Vector2i(50, 28))
	_flat("nova", "nova_wheel", Vector2i(58, 26))
	_open_all()
	_buildings()
	_fill_rides()
	_street_stalls()
	_staff()
	_props()
	_show()
	_items()
	_gardens()
	_trees()
	park.guests.place_at_start(park, 1500, 0, 31)
	for i: int in 4000:
		park.tick()
	park.events.drain()
	park.finance.add(park, "L01", CASH_SHOWN - park.finance.cash)
	return park


## More flat rides on the free spots nearest the middle, each kept only where
## the game's own plan joins it, then opened.
func _fill_rides() -> void:
	var spots: Array[Vector2i] = []
	for y: int in range(22, 46):
		for x: int in range(2, 62):
			spots.append(Vector2i(x, y))
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: int = (a - MIDDLE).length_squared()
		var db: int = (b - MIDDLE).length_squared()
		return da < db if da != db else (a.y * 100 + a.x) < (b.y * 100 + b.x))
	for def_id: String in FILL:
		var done: bool = false
		for at: Vector2i in spots:
			if done:
				break
			if park.world.has_elements(at) or not park.world.paths.nodes_at(at).is_empty():
				continue
			for rot: int in 4:
				var r: CommandResult = park.execute(RideArea.ride_place(def_id, at.x, at.y, rot))
				if not r.ok:
					continue
				var id: int = int(r.data.get("id", 0))
				var plan: Dictionary = RideLink.plan_ride(park, id)
				if not bool(plan.get("ok", false)):
					park.execute(RideArea.ride_demolish(id, true))
					continue
				for c: Dictionary in plan.get("commands", []):
					_do(c, "join " + def_id)
				_do(RideArea.ride_open(id), "open " + def_id)
				ids[def_id] = id
				done = true
				break
		if not done:
			notes.append("fill %s: no room" % def_id)


## Stalls on every seventh free tile beside the streets, counters to the path.
func _street_stalls() -> void:
	var kinds: Array[String] = ["burger_stall", "ice_cream_stall", "balloon_shop", "soft_drink_stall", "popcorn_stall", "cotton_candy_stall", "pizza_stall", "hat_shop", "restroom", "info_kiosk"]
	var k: int = 0
	var placed: int = 0
	for n_id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(n_id)
		if n == null or n.kind != PathNode.KIND_PATH:
			continue
		for d: int in 4:
			var t: Vector2i = n.tile + World.DIRS[d]
			if park.world.has_elements(t) or not park.world.paths.nodes_at(t).is_empty() or park.world.is_water(t):
				continue
			k += 1
			if k % 7 != 0:
				continue
			if park.execute(RideArea.stall_place(kinds[placed % kinds.size()], t.x, t.y, posmod(d + 2, 4))).ok:
				placed += 1
	notes.append("street stalls: %d" % placed)


func _do(command: Dictionary, what: String) -> CommandResult:
	var r: CommandResult = park.execute(command)
	if not r.ok:
		notes.append("%s: %s %s" % [what, r.error, str(r.data)])
	return r


func _stroke(tiles: Array[Vector2i], kind: int = PathNode.KIND_PATH, style: String = "brick") -> void:
	var stroke: Array = []
	for t: Vector2i in tiles:
		stroke.append([t.x, t.y, BASE, -1])
	_do(WorldArea.path_place(stroke, kind, style), "path from %s" % str(tiles[0]))


static func _line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var step: Vector2i = Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	var t: Vector2i = a
	out.append(t)
	while t != b:
		t += step
		out.append(t)
	return out


## The avenue north from the gate to the lake, a cross street, a promenade
## along the lake shore and a street through the east blocks.
func _streets() -> void:
	_stroke(_line(Vector2i(32, 60), Vector2i(32, 21)))
	_stroke(_line(Vector2i(4, 34), Vector2i(31, 34)))
	_stroke(_line(Vector2i(33, 34), Vector2i(60, 34)))
	_stroke(_line(Vector2i(2, 21), Vector2i(31, 21)))
	_stroke(_line(Vector2i(33, 21), Vector2i(60, 21)))
	_stroke(_line(Vector2i(33, 46), Vector2i(60, 46)))
	_stroke(_line(Vector2i(2, 42), Vector2i(31, 42)))
	_stroke(_line(Vector2i(20, 22), Vector2i(20, 33)))
	_stroke(_line(Vector2i(44, 22), Vector2i(44, 33)))
	_stroke(_line(Vector2i(20, 35), Vector2i(20, 41)))
	_stroke(_line(Vector2i(44, 35), Vector2i(44, 45)))


## A ready made coaster: the first station tile and turn whose whole track
## lies inside area.
func _coaster(role: String, design_id: String, area: Rect2i) -> void:
	var d: TrackDesign = park.defs.designs.get(design_id)
	if d == null:
		notes.append("no design " + design_id)
		return
	var last: String = ""
	for rot: int in 4:
		for y: int in range(area.position.y, area.end.y):
			for x: int in range(area.position.x, area.end.x):
				if not area.encloses(d.footprint(Vector2i(x, y), rot)):
					continue
				var r: CommandResult = park.execute(DesignArea.design_place(d.to_dict(), x, y, BASE, rot))
				if not r.ok:
					last = r.error
					continue
				# Kept only where the game's own plan can join it to the paths.
				var id: int = int(r.data["id"])
				var plan: Dictionary = RideLink.plan_ride(park, id)
				if bool(plan.get("ok", false)):
					ids[role] = id
					notes.append("placed %s at %d, %d turn %d over %s" % [design_id, x, y, rot, str(d.footprint(Vector2i(x, y), rot))])
					return
				last = str(plan.get("text", ""))
				park.execute(RideArea.ride_demolish(id, true))
	notes.append("design %s fits nowhere in %s (%s)" % [design_id, str(area), last])


## A flat ride on the free spot nearest at, up to 4 tiles away.
func _flat(role: String, def_id: String, at: Vector2i) -> void:
	var last: String = ""
	for reach: int in 5:
		for dy: int in range(-reach, reach + 1):
			for dx: int in range(-reach, reach + 1):
				if maxi(absi(dx), absi(dy)) != reach:
					continue
				for rot: int in 4:
					var r: CommandResult = park.execute(RideArea.ride_place(def_id, at.x + dx, at.y + dy, rot))
					if r.ok:
						ids[role] = int(r.data.get("id", park.rides.ids[park.rides.ids.size() - 1]))
						return
					last = r.error
	notes.append("%s fits nowhere near %s (%s)" % [def_id, str(at), last])


func _items() -> void:
	var node_ids: Array = park.world.paths.nodes.keys()
	node_ids.sort()
	for k: int in node_ids.size():
		var n: PathNode = park.world.paths.nodes[node_ids[k]]
		if n.kind != PathNode.KIND_PATH:
			continue
		var want: String = "lamp" if k % 2 == 0 else ("bench" if k % 4 == 1 else "litter_bin")
		for e: int in 4:
			if n.links[e] == 0 and park.execute(WorldArea.item_place(n.id, e, want)).ok:
				break


## Flower beds, hedges and bushes on two of every three free tiles beside
## the paths.
func _gardens() -> void:
	var beds: Array[String] = ["flower_bed", "rose_bed", "bush_round", "flower_bed", "hedge", "planter"]
	var k: int = 0
	for n_id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(n_id)
		if n == null or n.kind != PathNode.KIND_PATH:
			continue
		for dir: Vector2i in World.DIRS:
			var t: Vector2i = n.tile + dir
			if park.world.has_elements(t) or not park.world.paths.nodes_at(t).is_empty():
				continue
			k += 1
			if k % 3 == 0:
				continue
			park.execute(WorldArea.scenery_place(beds[k % beds.size()], t.x, t.y, k % 4))


## Groves of trees where a seeded noise is high, lone trees and bushes
## between, none on the path side tiles.
func _trees() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.09
	var groves: Array[String] = ["tree_oak", "tree_maple", "tree_pine", "tree_birch", "tree_oak", "tree_pine"]
	var lone: Array[String] = ["tree_blossom", "tree_maple", "bush_round", "tree_birch", "fair_tree_ball", "tree_blossom"]
	for y: int in park.world.height:
		for x: int in park.world.width:
			var t: Vector2i = Vector2i(x, y)
			if park.world.has_elements(t) or park.world.is_water(t) or _near_path(t, 2):
				continue
			if _partial and HALF_LAND.has_point(t):
				continue
			var n: float = noise.get_noise_2d(float(x), float(y))
			var roll: float = rng.randf()
			if n > 0.2 and roll < 0.7:
				park.execute(WorldArea.scenery_place(groves[rng.randi_range(0, groves.size() - 1)], x, y, rng.randi_range(0, 3)))
			elif roll < 0.22:
				park.execute(WorldArea.scenery_place(lone[rng.randi_range(0, lone.size() - 1)], x, y, rng.randi_range(0, 3)))


func _near_path(t: Vector2i, reach: int) -> bool:
	for dy: int in range(-reach, reach + 1):
		for dx: int in range(-reach, reach + 1):
			if not park.world.paths.nodes_at(t + Vector2i(dx, dy)).is_empty():
				return true
	return false


func _by_path(t: Vector2i) -> bool:
	for dir: Vector2i in World.DIRS:
		if not park.world.paths.nodes_at(t + dir).is_empty():
			return true
	return false


## Enough staff that no ride waits for a mechanic and the paths stay clean.
func _staff() -> void:
	for kind: String in ["handyman", "handyman", "handyman", "handyman", "mechanic", "mechanic", "mechanic", "security", "entertainer", "entertainer", "entertainer"]:
		_do(StaffArea.staff_hire(kind), "hire " + kind)


## Wall, door, window, plain wall, trim and roof of each theme.
const SETS: Dictionary = {
	"pirate": ["pirate_wall_door", "pirate_wall_window", "pirate_wall_hull", "pirate_edge_rail", "pirate_roof_thatch"],
	"castle": ["castle_wall_gate", "castle_wall_slit", "castle_wall_battlement", "castle_edge_eave", "castle_roof_cone"],
	"fair": ["fair_wall_door", "fair_wall_window", "fair_wall_canvas", "fair_edge_valance", "fair_roof_canopy"],
}


## A themed house on the first free rect of its size near at.
func _buildings() -> void:
	_house("pirate", Vector2i(46, 42), Vector2i(3, 2))
	_house("castle", Vector2i(20, 24), Vector2i(2, 2))
	_house("fair", Vector2i(36, 40), Vector2i(3, 2))


func _house(set_id: String, near: Vector2i, size: Vector2i) -> void:
	for reach: int in 6:
		for dy: int in range(-reach, reach + 1):
			for dx: int in range(-reach, reach + 1):
				if maxi(absi(dx), absi(dy)) != reach:
					continue
				var r: Rect2i = Rect2i(near + Vector2i(dx, dy), size)
				if _free(r.grow(1)):
					_walls(set_id, r)
					return
	notes.append("house %s: no room near %s" % [set_id, str(near)])


func _free(r: Rect2i) -> bool:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			var t: Vector2i = Vector2i(x, y)
			if not park.world.in_map(t) or park.world.has_elements(t) or park.world.is_water(t) or not park.world.paths.nodes_at(t).is_empty():
				return false
			if park.world.tile_low(t) != park.world.tile_low(r.position):
				return false
	return true


## Two levels of walls round the rect, a door at the middle of the south
## side, trim on top and a roof on every tile. Each wall stands on the edge of
## the tile outside it, facing out.
func _walls(set_id: String, r: Rect2i) -> void:
	var s: Array = SETS[set_id]
	var door_x: int = r.position.x + r.size.x / 2
	for x: int in range(r.position.x, r.end.x):
		_do(WorldArea.scenery_place_edge(s[0] if x == door_x else s[1], x, r.end.y, 0, 0), set_id + " front")
		_do(WorldArea.scenery_place_edge(s[1], x, r.end.y, 0, 1), set_id + " front up")
		_do(WorldArea.scenery_place_edge(s[2], x, r.position.y - 1, 2, 0), set_id + " back")
		_do(WorldArea.scenery_place_edge(s[1] if x == door_x else s[2], x, r.position.y - 1, 2, 1), set_id + " back up")
		_do(WorldArea.scenery_place_edge(s[3], x, r.end.y, 0, 2), set_id + " trim")
		_do(WorldArea.scenery_place_edge(s[3], x, r.position.y - 1, 2, 2), set_id + " trim")
	for y: int in range(r.position.y, r.end.y):
		_do(WorldArea.scenery_place_edge(s[1], r.end.x, y, 3, 0), set_id + " east")
		_do(WorldArea.scenery_place_edge(s[2], r.end.x, y, 3, 1), set_id + " east up")
		_do(WorldArea.scenery_place_edge(s[2], r.position.x - 1, y, 1, 0), set_id + " west")
		_do(WorldArea.scenery_place_edge(s[1], r.position.x - 1, y, 1, 1), set_id + " west up")
		_do(WorldArea.scenery_place_edge(s[3], r.end.x, y, 3, 2), set_id + " trim")
		_do(WorldArea.scenery_place_edge(s[3], r.position.x - 1, y, 1, 2), set_id + " trim")
	for y2: int in range(r.position.y, r.end.y):
		for x2: int in range(r.position.x, r.end.x):
			_do(WorldArea.scenery_place(s[4], x2, y2, 0), set_id + " roof")
	ids["house_" + set_id] = r.position.x * 1000 + r.position.y


## Themed props near their houses and rides, a fountain where the avenue
## meets the lake and arches over the avenue.
func _props() -> void:
	var spots: Array = [
		["pirate_palm", Vector2i(45, 44)], ["pirate_cannon", Vector2i(50, 44)], ["pirate_chest", Vector2i(51, 38)],
		["pirate_anchor", Vector2i(43, 42)], ["pirate_palm_lean", Vector2i(52, 43)], ["pirate_shipwreck", Vector2i(55, 43)],
		["castle_banner", Vector2i(19, 23)], ["castle_knight", Vector2i(23, 23)], ["castle_well", Vector2i(18, 26)],
		["fair_organ", Vector2i(35, 43)], ["fountain_large", Vector2i(30, 18)], ["clock_tower", Vector2i(34, 18)],
		["statue_plain", Vector2i(30, 25)], ["fountain_jets", Vector2i(34, 26)],
	]
	for spot: Array in spots:
		var at: Vector2i = spot[1]
		var placed: bool = false
		for k: int in 9:
			var t: Vector2i = at + Vector2i(k % 3 - 1, k / 3 - 1)
			if park.execute(WorldArea.scenery_place(str(spot[0]), t.x, t.y, 0)).ok:
				placed = true
				break
		if not placed:
			notes.append("prop %s: no room near %s" % [spot[0], str(at)])


## Launch pads on free tiles in the middle of the fair, apart from each
## other, and a show that goes up every night.
func _show() -> void:
	var placed: Array[Vector2i] = []
	for reach: int in range(2, 12):
		for dy: int in range(-reach, reach + 1):
			for dx: int in range(-reach, reach + 1):
				if maxi(absi(dx), absi(dy)) != reach or placed.size() >= 6:
					continue
				var t: Vector2i = PADS_AROUND + Vector2i(dx, dy)
				var apart: bool = true
				for p: Vector2i in placed:
					if maxi(absi(p.x - t.x), absi(p.y - t.y)) < 4:
						apart = false
				if apart and park.execute(WorldArea.scenery_place(Fireworks.LAUNCH_PAD, t.x, t.y, 0)).ok:
					placed.append(t)
	notes.append("launch pads at %s" % str(placed))
	var track: ShowTrackDef = park.defs.show_track(park.defs.show_track_ids()[0])
	var added: CommandResult = _do(FireworksArea.show_add("Lakeside Lights", track.id), "show")
	if not added.ok:
		return
	var slot: int = int(added.data["slot"])
	var cues: Array[Dictionary] = UiShowFill.make(park, track, Fireworks.pad_ids(park), UiShowFill.budget_for(park))
	# Bright colors in turn and bursts at middle height, so they show in the
	# night picture over the fair.
	var colors: Array[String] = ["red", "gold", "green", "blue", "violet"]
	for k: int in cues.size():
		cues[k]["color"] = colors[k % colors.size()]
		if Fireworks.effect_allows(str(cues[k]["effect"]), "mid"):
			cues[k]["height"] = "mid"
	_do(FireworksArea.cue_add(slot, cues), "show cues")
	_do(FireworksArea.show_set(slot, {"schedule": "every"}), "show schedule")


## A coaster begun on the open land in the south west: a station, a lift up,
## a first drop and a turn, waiting for the builder to finish it.
func _half_built() -> void:
	var at: Vector2i = Vector2i(3, 56)
	var z: int = park.world.tile_low(at)
	var made: CommandResult = park.execute(TrackArea.track_start("looping_coaster", at.x, at.y, z, 1, 6))
	if not made.ok:
		notes.append("half built: station refused %s %s" % [made.error, str(made.data)])
		return
	var id: int = int(made.data["id"])
	ids["half"] = id
	var pieces: Array[String] = ["straight", "slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "slope_0_m1", "slope_m1_m1", "slope_m1_0", "straight", "curve_large_l"]
	for item: String in pieces:
		var parts: PackedStringArray = item.split(":")
		var res: CommandResult = park.execute(TrackArea.track_build(id, true, parts[0], parts[1] if parts.size() > 1 else ""))
		if not res.ok:
			notes.append("half built: %s refused %s %s" % [item, res.error, str(res.data)])
			return


## Joins every ride with the game's own plan, tests it and opens it, then
## lets the guests come.
func _open_all() -> void:
	for role: String in ids:
		if role == "half":
			continue
		var id: int = ids[role]
		var plan: Dictionary = RideLink.plan_ride(park, id)
		if not bool(plan.get("ok", false)):
			notes.append("join %s: %s" % [role, str(plan.get("text", ""))])
		for c: Dictionary in plan.get("commands", []):
			_do(c, "join " + role)
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		if r.track == null:
			_do(RideArea.ride_open(id), "open " + role)
			continue
		_do(RideArea.ride_test(id, true), "test " + role)
		var n: int = 0
		while n < 30000 and r.state == Ride.State.TESTING:
			park.tick()
			n += 1
		if r.state != Ride.State.OPEN:
			notes.append("%s does not open: %s %s %s" % [role, Ride.State.keys()[r.state], r.test_fail, str(park.rides.open_problem(park, r))])



## A map of the park in letters, for checking the layout by eye.
func ascii() -> String:
	var lines: PackedStringArray = PackedStringArray()
	var ride_at: Dictionary[Vector2i, String] = {}
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		for t: Vector2i in r.tiles:
			ride_at[t] = r.def.id.left(1).to_upper()
	for y: int in park.world.height:
		var row: String = ""
		for x: int in park.world.width:
			var t: Vector2i = Vector2i(x, y)
			var ch: String = "."
			if park.world.is_water(t):
				ch = "~"
			if not park.world.paths.nodes_at(t).is_empty():
				ch = "#"
			elif ride_at.has(t):
				ch = ride_at[t]
			elif park.world.has_elements(t):
				ch = "o"
			row += ch
		lines.append(row)
	return "\n".join(lines)
