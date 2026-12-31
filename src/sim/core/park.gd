# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Park
extends RefCounted
## The root of all state for one park. No statics anywhere in src/sim/, so two
## parks can run side by side (ARCHITECTURE 5.1). Stores never keep a
## reference to the park: they take it as an argument.

## Far ceilings: commands waiting for the next tick, and entries in the log.
const MAX_PENDING: int = 10000
const MAX_LOG: int = 200000

var park_name: String = "My Park"
var park_seed: int = 1
## The save slot of this park's own main save and autosaves (SaveStore).
## Empty means its scenario id, as for every park saved before there could
## be more than one park of a scenario. Saved only when set.
var save_key: String = ""
## The one-time hints this park has shown, ids from HINTS, each once, in the
## order they were told. Changed only by the hint_told command (ParkArea).
## Saved only when not empty, so older saves stay as they were.
var hints_told: PackedStringArray = PackedStringArray()
## The hint ids hints_told may hold, and how many it keeps at most.
const HINTS: PackedStringArray = ["busy_park", "gate_fee"]
const MAX_HINTS: int = 32
var defs: DefLibrary
var clock: SimClock = SimClock.new()
var rng: RngStreams
var world: World = World.new()
var rides: RideStore = RideStore.new()
var stalls: StallStore = StallStore.new()
var guests: GuestStore = GuestStore.new()
var staff: StaffStore = StaffStore.new()
var finance: Finance = Finance.new()
var weather: Weather = Weather.new()
var research: Research = Research.new()
var marketing: Marketing = Marketing.new()
var rating: ParkRating = ParkRating.new()
var scenario: ScenarioState = ScenarioState.new()
## The light cycle, the night switch and the lit path count (DESIGN 16.6).
var day_night: DayNight = DayNight.new()
## Graph points and park value (DESIGN 13.7, 13.8). Read only by the UI.
var history: ParkHistory = ParkHistory.new()
## The park records (FEATURES F7).
var records: ParkRecords = ParkRecords.new()
## VIP visits (DESIGN 7.19).
var vip: VipVisit = VipVisit.new()
## Queue screen reach and photo booth links, rebuilt when dirty (7.22).
var services: ServiceCache = ServiceCache.new()
## Garden beds that dry out and grass that grows (DESIGN 11.8, 12.2).
var grounds: Grounds = Grounds.new()
var events: EventBuffer = EventBuffer.new()
## Every applied command with the tick it was applied on:
## {"tick": int, "command": Dictionary}. With the seed and the scenario it
## replays the park (ARCHITECTURE 5.4). It changes no future tick, so it is not
## in the save. It stops growing at MAX_LOG and sets log_full.
var command_log: Array[Dictionary] = []
var log_full: bool = false
## For the bench and the soak only: when set, tick() calls it with the index
## of each part in PROBE_PARTS right after that part ran, so a tool can time
## the parts. The simulation never reads a clock itself, and nothing in the
## game sets this.
var probe: Callable = Callable()
## The parts of a tick in order, as probe() names them.
const PROBE_PARTS: PackedStringArray = ["commands", "day_night", "rides", "stalls", "services", "grounds", "guests",
	"staff", "vip", "arrivals", "day_and_month_ends", "routes"]

var _areas: Array[CommandArea] = []
var _area_of: Dictionary[String, CommandArea] = {}
var _pending: Array[Dictionary] = []


func _init(library: DefLibrary = null, seed_value: int = 1) -> void:
	defs = library if library != null else DefLibrary.new()
	park_seed = seed_value
	rng = RngStreams.new(seed_value)
	_areas = [WorldArea.new(), LandArea.new(), RideArea.new(), TrackArea.new(), StaffArea.new(), ParkArea.new(), FireworksArea.new(), DesignArea.new(), ScenarioEditArea.new(), RideMove.new()]
	for area: CommandArea in _areas:
		for type: String in area.types():
			_area_of[type] = area


## Rebuilds, right after a load, the state the tick keeps but the save
## leaves out, so that the loaded park reads the same as the saved one
## before its first tick: ride and stall links and the service caches. Each
## step is what the tick itself does when the paths change. The lit tile
## count is built here too, as the first tick would build it.
func after_load() -> void:
	rides.relink(self)
	stalls.relink(self)
	services.refresh(self)
	day_night.build_count(self)
	guests.after_load(self)


## Called before the park changes (a tick, or a command applied), then
## left as it is: a save copying the guests over several frames finishes its
## copy here, so the save stays one moment. Never saved; it changes nothing
## in the park.
var before_change: Callable = Callable()


## Advances exactly one tick. The order is ARCHITECTURE 5.3.
func tick() -> void:
	world.clear_ghosts()
	world.end_ghost_ground()
	if before_change.is_valid():
		before_change.call()
	if probe.is_valid():
		_probed_tick()
		return
	apply_pending()
	if scenario.def != null and scenario.def.editor:
		_editor_tick()
		return
	day_night.refresh(self)
	rides.tick(self)
	stalls.tick(self)
	services.refresh(self)
	grounds.tick(self)
	guests.tick(self)
	staff.tick(self)
	vip.tick(self)
	guests.tick_arrivals(self)
	_end_periods()
	world.paths.rebuild_some()
	clock.tick += 1


## tick() with probe() called after each part. The same steps in the same
## order: keep the two in step.
func _probed_tick() -> void:
	apply_pending()
	probe.call(0)
	if scenario.def != null and scenario.def.editor:
		_editor_tick()
		return
	day_night.refresh(self)
	probe.call(1)
	rides.tick(self)
	probe.call(2)
	stalls.tick(self)
	probe.call(3)
	services.refresh(self)
	probe.call(4)
	grounds.tick(self)
	probe.call(5)
	guests.tick(self)
	probe.call(6)
	staff.tick(self)
	probe.call(7)
	vip.tick(self)
	probe.call(8)
	guests.tick_arrivals(self)
	probe.call(9)
	_end_periods()
	probe.call(10)
	world.paths.rebuild_some()
	probe.call(11)
	clock.tick += 1


## The day, month and year ends, when this tick ends one.
func _end_periods() -> void:
	if not clock.ends_day():
		return
	history.begin_ends()
	weather.end_day(self)
	grounds.end_day(self)
	rating.end_day(self)
	vip.end_day(self)
	rides.end_day(self)
	stalls.end_day(self)
	staff.end_day(self)
	guests.end_day(self)
	finance.end_day(self)
	research.end_day(self)
	marketing.end_day(self)
	scenario.end_day(self)
	history.end_day(self)
	if clock.ends_month():
		rides.end_month(self)
		records.end_month(self)
		finance.charge_interest(self)
		research.end_month(self)
		marketing.end_month(self)
		finance.end_month(self)
		rating.end_month(self)
		vip.end_month(self)
		scenario.end_month(self)
		history.end_month(self)
		if clock.ends_year():
			rating.end_year(self)
	history.end_ends()


## A tick in the scenario editor (DESIGN 4.3, UX 11.2): time stands still.
## Commands apply, and a coaster test that was started runs its whole lap at
## once, as for a scenario's starting park.
func _editor_tick() -> void:
	for id: int in rides.ids:
		var r: Ride = rides.ride(id)
		if r != null and r.track != null and r.track.test_state == TrackRide.TestState.RUNNING:
			rides.test_now(self, r, StartingPark.TEST_TICKS)
	world.paths.rebuild_some()


## Would this command succeed, and what would it cost. Changes nothing.
## A batch {"type": "batch", "commands": [...]} is checked by the track area.
## Commands are untrusted: anything that is not plain data with a known type
## gets "bad_command" or "unknown_command", never a script error.
func check(command: Dictionary) -> CommandResult:
	# No ghost of an earlier check that stopped half way (World.clear_ghosts).
	world.clear_ghosts()
	var type: Variant = command.get("type")
	# A command that was not plain data is queued as {"type": ""}, so an empty
	# type is "bad_command" too, the same answer check() gave it.
	if not (type is String) or (type as String).is_empty() or not CommandInput.is_plain(command):
		return CommandResult.failure("bad_command")
	var area: CommandArea = _area_of.get(type)
	if area == null:
		return CommandResult.failure("unknown_command")
	if TreeClearing.TYPES.has(type):
		return TreeClearing.check(self, area, command)
	return area.check(self, command)


## The plan of a command whose area plans, as check() would check it, or
## {} for every other command (then check() checks it). Pure.
func _plan_of(command: Dictionary) -> Dictionary:
	var type: Variant = command.get("type")
	if not (type is String) or not CommandInput.is_plain(command):
		return {}
	var area: CommandArea = _area_of.get(type)
	if area == null:
		return {}
	world.clear_ghosts()
	world.end_ghost_ground()
	if TreeClearing.TYPES.has(type):
		return TreeClearing.plan(self, area, command)
	return area.plan_of(self, command)


## Queues a command for the start of the next tick. The queue keeps its own
## copy, so the caller may change its dictionary afterwards. A command that is
## not plain data is kept as {"type": ""}, which fails cleanly when applied.
func submit(command: Dictionary) -> void:
	if _pending.size() >= MAX_PENDING:
		events.push("core.command_dropped", {"reason": "queue_full"})
		return
	if command.get("type") is String and CommandInput.is_plain(command):
		_pending.append(CommandInput.normalized(command))
	else:
		_pending.append({"type": ""})


## Applies everything queued, in order. tick() calls it; the shell calls it
## while paused so building works (DESIGN 6.8). Returns one result per command.
func apply_pending() -> Array[CommandResult]:
	var results: Array[CommandResult] = []
	if _pending.is_empty():
		return results
	if before_change.is_valid():
		before_change.call()
	# Nothing is built on ground that is not there (World.ghost_ground).
	world.end_ghost_ground()
	var queue: Array[Dictionary] = _pending
	_pending = []
	for command: Dictionary in queue:
		# An area that plans (DesignArea) is checked once: its apply takes the
		# plan made here, for this command, with nothing changed in between,
		# and the plan is dropped with this turn of the loop.
		var plan: Dictionary = _plan_of(command)
		var result: CommandResult = plan["result"] if not plan.is_empty() else check(command)
		if result.ok:
			var type: String = str(command["type"])
			if TreeClearing.TYPES.has(type):
				# The map's own trees in the way go in the same action.
				result = TreeClearing.apply(self, _area_of[type], command, result, plan)
			elif not plan.is_empty():
				result = _area_of[type].apply_plan(self, command, plan)
			else:
				result = _area_of[type].apply(self, command)
		if result.ok:
			day_night.mark_dirty()
			services.mark_dirty()
			_log(command)
		results.append(result)
	return results


## submit() and apply in one step: what tools use, so they get the new id and
## the undo commands at once.
func execute(command: Dictionary) -> CommandResult:
	apply_pending()
	submit(command)
	var results: Array[CommandResult] = apply_pending()
	if results.is_empty():
		return CommandResult.failure("bad_command")
	return results[0]


## The area that handles a command type, or null. For an area whose command
## runs other areas' commands inside its own apply, so they are not logged
## or queued on their own (DesignArea).
func area_of(type: String) -> CommandArea:
	return _area_of.get(type)


## Every command type the park knows, in area order and then each area's
## order. For tests that cover every command.
func command_types() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for area: CommandArea in _areas:
		out.append_array(area.types())
	return out


## Commands queued for the next tick, as copies. For the save.
func pending() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for command: Dictionary in _pending:
		out.append(command.duplicate(true))
	return out


## Replaces the queue. For the loader only, with commands already checked as
## plain data.
func set_pending(commands: Array[Dictionary]) -> void:
	_pending = []
	for command: Dictionary in commands:
		if _pending.size() >= MAX_PENDING:
			break
		_pending.append(CommandInput.normalized(command))


func _log(command: Dictionary) -> void:
	if command_log.size() >= MAX_LOG:
		log_full = true
		return
	command_log.append({"tick": clock.tick, "command": command})
