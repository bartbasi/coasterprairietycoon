# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## A busy park for the save soak and the hostile command tests: Clover Meadow
## with every item open, played by the autopilot (rides, stalls, the reference
## coaster, staff), plus a lake with a boat dock on the bot's paths, lamps,
## garden beds, two launch pads and a fireworks show every night. Night,
## gardens and a VIP visit in month 1 are switched on in the scenario.
## Everything is built through commands.

const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")

## The lake: tiles x 44 to 53, y 30 to 36, in the free land east of the gate
## road and south of the bot's coaster.
const LAKE: Rect2i = Rect2i(44, 30, 10, 7)
const DOCK: Vector2i = Vector2i(46, 37)
const PADS: Array[Vector2i] = [Vector2i(56, 31), Vector2i(56, 35)]
const BEDS: Array[Vector2i] = [Vector2i(25, 33), Vector2i(25, 34), Vector2i(25, 35), Vector2i(22, 34), Vector2i(22, 35)]


## Builds the park and plays it to tick `ticks` (at least one day, so the bot
## has built its park). Returns {"park", "boats" (ride id), "problems"
## (PackedStringArray of what could not be built)}. groups true: guests come
## in groups (DESIGN 7.18), as in most campaign parks.
static func make(seed_value: int, ticks: int, groups: bool = false) -> Dictionary:
	var lib: DefLibrary = DefLoader.new().load_all()
	var def: ScenarioDef = lib.scenarios["clover_meadow_slice"]
	def.available = PackedStringArray()
	def.night = true
	def.gardens = true
	def.groups = groups
	def.vip = {"months": [1]}
	var p: Park = Park.new(lib, seed_value)
	p.scenario.start(p, def)
	var problems: PackedStringArray = PackedStringArray()
	var bot: RefCounted = Autopilot.new()
	bot.run(p, SimClock.TICKS_PER_DAY)
	var boats: int = _lake_and_dock(p, problems)
	_paths(p, problems)
	if boats != 0:
		_gates(p, boats, problems)
	_lamps(p, problems)
	_beds(p, problems)
	_fireworks(p, problems)
	if boats != 0:
		_ok(p, RideArea.ride_open(boats), "open the boats", problems)
	bot.run(p, maxi(0, ticks - p.clock.tick))
	return {"park": p, "boats": boats, "problems": problems}


static func _ok(p: Park, command: Dictionary, what: String, problems: PackedStringArray) -> CommandResult:
	var r: CommandResult = p.execute(command)
	if not r.ok:
		problems.append("%s: %s" % [what, r.error])
	return r


## Carves the lake at ground level (the bed 2 below) and places the dock on
## its south shore, facing north. Returns the dock's ride id or 0.
static func _lake_and_dock(p: Park, problems: PackedStringArray) -> int:
	var ground: int = p.world.tile_low(LAKE.position)
	for y: int in range(LAKE.position.y + 1, LAKE.end.y):
		for x: int in range(LAKE.position.x + 1, LAKE.end.x):
			p.world.set_corner(x, y, ground - 2)
	for y: int in range(LAKE.position.y, LAKE.end.y):
		for x: int in range(LAKE.position.x, LAKE.end.x):
			p.world.set_water(Vector2i(x, y), ground)
	var r: CommandResult = _ok(p, RideArea.ride_place("rowing_boats", DOCK.x, DOCK.y, 0), "the dock", problems)
	return int(r.data.get("id", 0)) if r.ok else 0


## The dock's queue and a path loop from the gate road round to its exit.
static func _paths(p: Park, problems: PackedStringArray) -> void:
	var stroke: Array = [Vector2i(25, 40), Vector2i(26, 40)]
	for x: int in range(26, 51):
		stroke.append(Vector2i(x, 41))
	for y: int in [40, 39, 38, 37]:
		stroke.append(Vector2i(50, y))
	stroke.append(Vector2i(49, 37))
	_ok(p, WorldArea.path_place(_pieces(p, stroke), PathNode.KIND_PATH, "paved"), "the boat path", problems)
	_ok(p, WorldArea.path_place(_pieces(p, [Vector2i(46, 39), Vector2i(46, 40)]), PathNode.KIND_QUEUE, "paved"),
		"the boat queue", problems)


static func _pieces(p: Park, tiles: Array) -> Array:
	var out: Array = []
	for t: Vector2i in tiles:
		out.append([t.x, t.y, p.world.tile_low(t), -1])
	return out


static func _gates(p: Park, boats: int, problems: PackedStringArray) -> void:
	_ok(p, RideArea.ride_gate(boats, "entrance", DOCK.x, DOCK.y + 1, 2), "the dock entrance", problems)
	_ok(p, RideArea.ride_gate(boats, "exit", DOCK.x + 2, DOCK.y, 1), "the dock exit", problems)


## A lamp on every second piece of the gate road.
static func _lamps(p: Park, problems: PackedStringArray) -> void:
	var placed: int = 0
	for y: int in range(31, 41, 2):
		var nodes: Array[PathNode] = p.world.paths.nodes_at(Vector2i(24, y))
		if nodes.is_empty():
			continue
		for edge: int in [1, 3]:
			if p.execute(WorldArea.item_place(nodes[0].id, edge, "lamp")).ok:
				placed += 1
				break
	if placed == 0:
		problems.append("no lamp")


static func _beds(p: Park, problems: PackedStringArray) -> void:
	for t: Vector2i in BEDS:
		_ok(p, WorldArea.scenery_place("flower_bed", t.x, t.y, 0), "a bed at %s" % str(t), problems)


## Two pads and a show every night that uses both.
static func _fireworks(p: Park, problems: PackedStringArray) -> void:
	var pads: Array[int] = []
	for t: Vector2i in PADS:
		var r: CommandResult = _ok(p, WorldArea.scenery_place("launch_pad", t.x, t.y, 0), "a pad", problems)
		if r.ok:
			pads.append(int(r.data.get("id", 0)))
	var tracks: PackedStringArray = p.defs.show_track_ids()
	if pads.is_empty() or tracks.is_empty():
		problems.append("no show")
		return
	var add: CommandResult = _ok(p, FireworksArea.show_add("Night Sky", tracks[0]), "the show", problems)
	if not add.ok:
		return
	var slot: int = int(add.data["slot"])
	var cues: Array[Dictionary] = []
	for i: int in 12:
		cues.append(FireworksArea.cue(i * 4000, pads[i % pads.size()], Fireworks.EFFECTS[i % Fireworks.EFFECTS.size()],
			Fireworks.COLORS[i % Fireworks.COLORS.size()], "mid" if i % 8 != 7 else "ground"))
	_ok(p, FireworksArea.cue_add(slot, cues), "the cues", problems)
	_ok(p, FireworksArea.show_set(slot, {"schedule": "every"}), "the schedule", problems)
