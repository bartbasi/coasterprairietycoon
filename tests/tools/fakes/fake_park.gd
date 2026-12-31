# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Park
## A park whose commands are scripted, so the tools can be tested before and
## apart from the simulation's own command handlers. It keeps just enough state
## for the tools to read: rides, gates, path nodes and track pieces.

const FakePaths: GDScript = preload("res://tests/tools/fakes/fake_paths.gd")
const FakeTrack: GDScript = preload("res://tests/tools/fakes/fake_track.gd")

## Every command that was applied, in order.
var applied: Array[Dictionary] = []
var check_count: int = 0
## Path and scenery tiles that are refused with "blocked".
var refused_tiles: Array[Vector2i] = []
## Command types refused with "blocked".
var refused_types: PackedStringArray = PackedStringArray()
## Undo commands are refused while true.
var block_undo: bool = false
## Undo commands for these ids fail their check with unknown_id: the thing is gone.
var gone_ids: Array[int] = []
## Undo commands for these ids pass the check but fail when run.
var fail_run_ids: Array[int] = []
var cost_each: int = 100
var next_id: int = 100


func _init() -> void:
	super._init(null, 7)
	world.setup(32, 32, 4)
	world.set_owned_rect(Rect2i(0, 0, 32, 32), true)
	world.paths = FakePaths.new()
	finance.cash = 1_000_000


func check(command: Dictionary) -> CommandResult:
	check_count += 1
	var type: String = str(command.get("type", ""))
	if refused_types.has(type):
		return CommandResult.failure("blocked", {"kind": World.EL_SCENERY, "id": 1, "from": 4})
	if type == "undo" and block_undo:
		return CommandResult.failure("in_use")
	if type == "undo" and gone_ids.has(int(command.get("id", 0))):
		return CommandResult.failure("unknown_id")
	if type == "ride_demolish":
		var open: Ride = rides.ride(int(command["ride"]))
		if open != null and open.state == Ride.State.OPEN:
			return CommandResult.failure("not_closed")
	match type:
		"path_place":
			for piece: Array in command["tiles"]:
				if refused_tiles.has(Vector2i(int(piece[0]), int(piece[1]))):
					return CommandResult.failure("blocked", {"kind": World.EL_SCENERY, "id": 1, "from": 4})
			return CommandResult.success(cost_each * (command["tiles"] as Array).size())
		"scenery_place", "stall_place", "ride_place":
			if refused_tiles.has(Vector2i(int(command["x"]), int(command["y"]))):
				return CommandResult.failure("blocked", {"kind": World.EL_SCENERY, "id": 1, "from": 4})
		"ride_gate":
			var ride: Ride = rides.ride(int(command["ride"]))
			if ride == null:
				return CommandResult.failure("unknown_id")
			var t: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
			if refused_tiles.has(t) or not world.in_map(t):
				return CommandResult.failure("blocked")
		"undo":
			return CommandResult.success(0, cost_each)
		"path_remove", "scenery_remove", "ride_demolish", "stall_demolish":
			return CommandResult.success(0, 50)
	return CommandResult.success(cost_each)


func execute(command: Dictionary) -> CommandResult:
	var result: CommandResult = check(command)
	if not result.ok:
		return result
	if str(command.get("type", "")) == "undo" and fail_run_ids.has(int(command.get("id", 0))):
		return CommandResult.failure("blocked")
	applied.append(command)
	var type: String = str(command.get("type", ""))
	var id: int = next_id
	next_id += 1
	match type:
		"path_place":
			for piece: Array in command["tiles"]:
				var node: PathNode = PathNode.new()
				node.id = next_id
				next_id += 1
				node.tile = Vector2i(int(piece[0]), int(piece[1]))
				node.z = int(piece[2])
				node.slope = int(piece[3])
				node.kind = int(command["kind"])
				node.style = str(command["style"])
				world.paths.nodes[node.id] = node
		"ride_place":
			var ride: Ride = Ride.new()
			ride.id = id
			ride.name = "Spinner"
			ride.def = defs.ride(str(command["def"]))
			ride.tile = Vector2i(int(command["x"]), int(command["y"]))
			ride.rot = int(command["rot"])
			rides.by_id[id] = ride
		"ride_gate":
			var gated: Ride = rides.ride(int(command["ride"]))
			var t: Vector2i = Vector2i(int(command["x"]), int(command["y"]))
			if command["which"] == "entrance":
				gated.entrance = t
				gated.entrance_dir = int(command["dir"])
			else:
				gated.exit = t
				gated.exit_dir = int(command["dir"])
		"track_start":
			var coaster: Ride = Ride.new()
			coaster.id = id
			coaster.name = "Big Loop"
			coaster.state = Ride.State.BUILDING
			var track: TrackRide = FakeTrack.new()
			track.station_tile = Vector2i(int(command["x"]), int(command["y"]))
			track.station_dir = int(command["dir"])
			track.station_length = int(command["length"])
			coaster.track = track
			rides.by_id[id] = coaster
		"track_build":
			var built: Ride = rides.ride(int(command["ride"]))
			var seg: TrackSegment = TrackSegment.new()
			seg.piece = str(command["piece"])
			built.track.segments.append(seg)
			built.track.version += 1
		"track_batch":
			var closed: Ride = rides.ride(int(command["ride"]))
			for c: Dictionary in command["commands"]:
				var s: TrackSegment = TrackSegment.new()
				s.piece = str(c.get("piece", ""))
				closed.track.segments.append(s)
			closed.track.version += 1
			closed.track.set("closed", true)
		"track_remove_last":
			var cut: Ride = rides.ride(int(command["ride"]))
			if not cut.track.segments.is_empty():
				cut.track.segments.pop_back()
			cut.track.version += 1
		"ride_test":
			rides.ride(int(command["ride"])).state = Ride.State.TESTING
		"ride_demolish":
			rides.by_id.erase(int(command["ride"]))
	result.data = {"id": id}
	if type == "undo":
		result.inverse = [{"type": "redo", "id": int(command.get("id", 0))}]
	elif type not in ["redo", "ride_test", "ride_close"]:
		result.inverse = [{"type": "undo", "of": type, "id": id}]
	return result


## Adds a path node on a tile, as if built earlier.
func add_path(tile: Vector2i, z: int = 4) -> PathNode:
	var node: PathNode = PathNode.new()
	node.id = next_id
	next_id += 1
	node.tile = tile
	node.z = z
	world.paths.nodes[node.id] = node
	return node


## Adds a flat ride def to the library.
func add_ride_def(id: String, size: Vector2i, kind: String = "flat") -> RideDef:
	var def: RideDef = RideDef.new()
	def.id = id
	def.name = id.capitalize()
	def.kind = kind
	def.footprint = size
	defs.rides[id] = def
	return def


func commands_of(type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in applied:
		if c["type"] == type:
			out.append(c)
	return out
