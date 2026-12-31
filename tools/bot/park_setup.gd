# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Makes a park for the tests and tools: loads the definitions once, starts a
## scenario on a new Park, and says which parts of the game are alive yet.
## Everything here goes through the public classes in src/. Nothing is faked.

const SLICE: String = "clover_meadow_slice"
const SANDBOX: String = "sandbox_meadow"

static var _library: DefLibrary
static var _loader_errors: PackedStringArray = PackedStringArray()


## The shared definitions. Read only: no park changes them.
static func library() -> DefLibrary:
	if _library == null:
		var loader: DefLoader = DefLoader.new()
		_library = loader.load_all()
		_loader_errors = loader.errors
	return _library


static func loader_errors() -> PackedStringArray:
	library()
	return _loader_errors


## A new park with the scenario started. The park exists even when a part is
## missing, so callers read problems() and decide.
static func new_park(park_seed: int = 1, scenario_id: String = SLICE) -> Park:
	var lib: DefLibrary = library()
	var park: Park = Park.new(lib, park_seed)
	var def: ScenarioDef = lib.scenarios.get(scenario_id)
	if def != null:
		park.scenario.start(park, def)
	return park


## What is missing, one plain line each. Empty means the slice can be played
## from here. A probe never changes the park it is given.
static func problems(park: Park) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var lib: DefLibrary = library()
	if lib.rides.is_empty() or lib.stalls.is_empty():
		out.append("DefLoader.load_all() returns no definitions (rides %d, stalls %d)" % [lib.rides.size(), lib.stalls.size()])
	for id: String in ["carousel", "spinning_cups", "swinging_ship", "looping_coaster"]:
		if lib.ride(id) == null:
			out.append("ride definition %s is missing" % id)
	for id: String in ["burger_stall", "soft_drink_stall", "restroom"]:
		if lib.stall(id) == null:
			out.append("stall definition %s is missing" % id)
	if not lib.scenarios.has(SLICE):
		out.append("scenario %s is not loaded" % SLICE)
	if park.world.width == 0:
		out.append("ScenarioState.start() builds no map (world width is 0)")
	elif park.world.paths.ids.is_empty():
		out.append("ScenarioState.start() builds no start path")
	if park.finance.cash <= 0:
		out.append("ScenarioState.start() sets no starting cash")
	var probe: CommandResult = park.check(WorldArea.path_place([[24, 40, 12, -1]], PathNode.KIND_PATH, "paved"))
	if probe.error == "unknown_command" or probe.error == "not_built":
		out.append("path_place is not handled yet (WorldArea has no check and apply)")
	probe = park.check(ParkArea.park_open(true))
	if probe.error == "unknown_command" or probe.error == "not_built":
		out.append("park_open is not handled yet (ParkArea has no check and apply)")
	probe = park.check(StaffArea.staff_hire("handyman"))
	if probe.error == "unknown_command" or probe.error == "not_built":
		out.append("staff_hire is not handled yet (StaffArea has no check and apply)")
	if SaveStore.park_to_dict(park).is_empty():
		out.append("SaveStore.park_to_dict() returns an empty dictionary")
	return out


## True when coaster building is handled: the track commands. The slice can
## run without it, so problems() does not list it.
static func track_alive(park: Park) -> bool:
	var probe: CommandResult = park.check(TrackArea.track_start("looping_coaster", 12, 10, 12, 1, 6))
	return probe.error != "unknown_command" and probe.error != "not_built"


## True when the save and load part exists. Tests that need only that part
## check this instead of the whole list.
static func save_alive(park: Park) -> bool:
	return not SaveStore.park_to_dict(park).is_empty()


## True when paths, rides, stalls, staff and the open command all work.
static func commands_alive(park: Park) -> bool:
	for command: Dictionary in [
		WorldArea.path_place([[24, 40, 12, -1]], PathNode.KIND_PATH, "paved"),
		ParkArea.park_open(true),
		StaffArea.staff_hire("handyman"),
	]:
		var probe: CommandResult = park.check(command)
		if probe.error == "unknown_command" or probe.error == "not_built":
			return false
	return true


## Runs ticks. The only loop that advances a park in the bot and the tests.
static func run_ticks(park: Park, count: int) -> void:
	for i: int in count:
		park.tick()


## One line of numbers for logs.
static func line(park: Park) -> String:
	return "tick %d, y%d m%d d%d, cash %d, guests %d, rides %d, stalls %d, staff %d" % [
		park.clock.tick, park.clock.year(), park.clock.month() + 1, park.clock.day(),
		park.finance.cash, park.guests.in_park, park.rides.ids.size(), park.stalls.ids.size(), park.staff.ids.size()]
