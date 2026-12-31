# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The long versions of the determinism and continuation tests.
##
## Determinism: the bot plays a park for the given months and records its
## commands. A second park plays the same commands. The state hashes must match,
## and the hash of a third park with another seed must not.
## Continuation: the replayed park is saved at several ticks, loaded, and both
## copies play on with the same commands. The hashes must match at the end.
##
##   timeout 3000 godot --headless --path . --script res://tools/soak/long_checks.gd -- --months=12
##   --seed=N, --span=N (ticks each continuation runs, default 9600)
##
## Exit code 0: all equal. 1: a difference. 2: a part is missing.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const Replay: GDScript = preload("res://tools/bot/replay.gd")
const SLOT: String = "qa_long"


func _init() -> void:
	var months: int = 12
	var seed_value: int = 1
	var span: int = 9600
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--months="):
			months = clampi(int(arg.get_slice("=", 1)), 1, 240)
		elif arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=", 1))
		elif arg.begins_with("--span="):
			span = clampi(int(arg.get_slice("=", 1)), 100, 200000)
	var code: int = _run(months, seed_value, span)
	SaveStore.delete_park(SLOT)
	quit(code)


func _run(months: int, seed_value: int, span: int) -> int:
	var a: Park = ParkSetup.new_park(seed_value)
	var missing: PackedStringArray = ParkSetup.problems(a)
	if not missing.is_empty():
		print("Parts missing: " + "; ".join(missing))
		return 2
	var bot: RefCounted = Autopilot.new()
	var end_tick: int = months * SimClock.TICKS_PER_MONTH
	bot.run(a, end_tick)
	var hash_a: String = SaveStore.state_hash(a)
	print("bot park: %s" % ParkSetup.line(a))
	var failures: int = 0
	var b: Park = ParkSetup.new_park(seed_value)
	var mismatches: int = Replay.play(b, bot.log, end_tick)
	var hash_b: String = SaveStore.state_hash(b)
	if hash_a == hash_b and mismatches == 0:
		print("determinism: PASS, %d ticks, hash %s" % [end_tick, hash_a.left(12)])
	else:
		failures += 1
		print("determinism: FAIL, %d command results differ, hashes %s and %s" % [mismatches, hash_a.left(12), hash_b.left(12)])
		_first_difference(a, b)
	var other: Park = ParkSetup.new_park(seed_value + 1)
	Replay.play(other, bot.log, mini(end_tick, 4800))
	var short: Park = ParkSetup.new_park(seed_value)
	Replay.play(short, bot.log, mini(end_tick, 4800))
	if SaveStore.state_hash(other) == SaveStore.state_hash(short):
		failures += 1
		print("seed check: FAIL, two seeds gave one hash")
	else:
		print("seed check: PASS")
	# Continuation from five points spread over the run.
	for i: int in 5:
		var at: int = int(float(end_tick - span) * float(i + 1) / 6.0)
		var copy_a: Park = ParkSetup.new_park(seed_value)
		Replay.play(copy_a, bot.log, at)
		if SaveStore.save_park(copy_a, SLOT) != "":
			failures += 1
			print("continuation at %d: FAIL, save refused" % at)
			continue
		var copy_b: Park = SaveStore.load_park(SLOT, ParkSetup.library())
		if copy_b == null:
			failures += 1
			print("continuation at %d: FAIL, load refused: %s" % [at, SaveStore.last_error])
			continue
		if SaveStore.state_hash(copy_a) != SaveStore.state_hash(copy_b):
			failures += 1
			print("continuation at %d: FAIL, the hash right after load differs" % at)
			_first_difference(copy_a, copy_b)
			continue
		Replay.play(copy_a, bot.log, at + span)
		Replay.play(copy_b, bot.log, at + span)
		if SaveStore.state_hash(copy_a) == SaveStore.state_hash(copy_b):
			print("continuation at %d (%d guests): PASS after %d more ticks" % [at, copy_a.guests.in_park, span])
		else:
			failures += 1
			print("continuation at %d (%d guests): FAIL, the loaded park drifted within %d ticks" % [at, copy_a.guests.in_park, span])
			_first_difference(copy_a, copy_b)
	print("long checks: %s" % ("all equal" if failures == 0 else "%d failures" % failures))
	return 0 if failures == 0 else 1


## Names the top level sections of the save that differ.
func _first_difference(a: Park, b: Park) -> void:
	var da: Dictionary = SaveStore.park_to_dict(a)
	var db: Dictionary = SaveStore.park_to_dict(b)
	var keys: Array = da.keys()
	keys.sort()
	for key: String in keys:
		if JSON.stringify(da[key], "", true, true) != JSON.stringify(db.get(key), "", true, true):
			print("  differs in: " + key)
