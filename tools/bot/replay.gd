# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Plays a command log (what the Autopilot recorded) into another park. The log
## is the "input script" of the determinism and continuation tests: a list of
## {"tick": int, "command": Dictionary, "ok": bool} sorted by tick.


## Runs the park from its current tick to to_tick. Commands logged for a tick
## are executed just before that tick runs, the same way the Autopilot did it.
## Returns how many commands gave a different ok result than when recorded.
static func play(park: Park, log: Array[Dictionary], to_tick: int) -> int:
	var mismatches: int = 0
	var at: int = 0
	while at < log.size() and int(log[at]["tick"]) < park.clock.tick:
		at += 1
	while park.clock.tick < to_tick:
		while at < log.size() and int(log[at]["tick"]) == park.clock.tick:
			var entry: Dictionary = log[at]
			var command: Dictionary = entry["command"]
			var result: CommandResult = park.execute(command.duplicate(true))
			if result.ok != bool(entry["ok"]):
				mismatches += 1
			at += 1
		park.tick()
	return mismatches


## A deep copy of the log, so a test can change one copy safely.
static func copy_log(log: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in log:
		out.append(entry.duplicate(true))
	return out
