# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## One bot run that several tests share, so the slow part happens once per
## process. The run plays the slice from the start until the bot wins or the
## tick limit is reached, hashing the park at fixed ticks on the way.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const ParkWatch: GDScript = preload("res://tools/bot/park_watch.gd")

const SEED: int = 1
## The longest the shared run goes: 8 game months.
const MAX_TICKS: int = 8 * SimClock.TICKS_PER_MONTH
## The tick where the determinism hash is taken: one game month.
const HASH_TICK: int = SimClock.TICKS_PER_MONTH

static var _run: Run


class Run:
	extends RefCounted
	var park: Park
	var bot: RefCounted
	var watch: RefCounted
	## State hash of the park at HASH_TICK, "" if the run ended earlier.
	var hash_at: String = ""
	var seconds: float = 0.0
	## Per game day: guests inside, cash. For the report.
	var guests_by_day: PackedInt32Array = PackedInt32Array()
	var cash_by_day: PackedInt64Array = PackedInt64Array()
	var problems: PackedStringArray = PackedStringArray()


## The shared run, made on first use. Tests must not change its park.
static func get_run() -> Run:
	if _run != null:
		return _run
	var run: Run = Run.new()
	run.park = ParkSetup.new_park(SEED)
	run.problems = ParkSetup.problems(run.park)
	_run = run
	if not run.problems.is_empty():
		return run
	run.bot = Autopilot.new()
	run.watch = ParkWatch.new()
	run.bot.day_hook = func(p: Park) -> void:
		run.watch.sample(p)
		run.guests_by_day.append(p.guests.in_park)
		run.cash_by_day.append(p.finance.cash)
		if p.clock.tick == HASH_TICK:
			run.hash_at = SaveStore.state_hash(p)
	var started: int = Time.get_ticks_msec()
	while run.park.clock.tick < MAX_TICKS and run.park.scenario.outcome == ScenarioState.Outcome.PLAYING:
		run.bot.run(run.park, SimClock.TICKS_PER_DAY)
	run.seconds = float(Time.get_ticks_msec() - started) / 1000.0
	return run
