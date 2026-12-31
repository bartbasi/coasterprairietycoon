# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The long fuzzer run, started by hand (the short one is test_fuzz.gd). From
## the repo root:
##   bash scripts/cpu.sh 3000 --path . --script res://tests/sim/fuzz/fuzz_long.gd -- --steps=2000 --seeds=1,2,3
## Optional: --parks=flat,hills,lake, --save_every=N (0 for none), --budget=N
## (replays allowed while shrinking). Each failure is shrunk to the fewest
## steps and printed as a test to paste into test_fuzz.gd.
## Exit code 0: nothing found. 1: something found.


func _init() -> void:
	var steps: int = 500
	var seeds: PackedStringArray = ["1"]
	var parks: PackedStringArray = SimFuzzer.PARKS
	var every: int = 40
	var budget: int = 150
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--steps="):
			steps = clampi(int(value), 1, 1000000)
		elif arg.begins_with("--seeds="):
			seeds = value.split(",", false)
		elif arg.begins_with("--parks="):
			parks = value.split(",", false)
		elif arg.begins_with("--save_every="):
			every = clampi(int(value), 0, 100000)
		elif arg.begins_with("--budget="):
			budget = clampi(int(value), 0, 100000)
	SaveStore.use_dev_folder("fuzz_%d" % OS.get_process_id())
	var lib: DefLibrary = DefLoader.new().load_all()
	var found: int = 0
	var total: int = 0
	for s: String in seeds:
		for kind: String in parks:
			var started: int = Time.get_ticks_msec()
			var f: SimFuzzer = SimFuzzer.new(lib, kind, int(s))
			f.save_every = every
			f.run(steps)
			total += int(f.stats["commands"])
			print("fuzz %s seed %s: %s in %d s" % [kind, s, JSON.stringify(f.stats), (Time.get_ticks_msec() - started) / 1000])
			if f.failure.is_empty():
				continue
			found += 1
			print("  FOUND %s at step %d: %s" % [f.failure["check"], int(f.failure["step"]), f.failure["text"]])
			var small: Array = SimFuzzer.shrink(lib, kind, int(s), f.ops, str(f.failure["check"]), budget, every)
			var again: Dictionary = SimFuzzer.replay(lib, kind, int(s), small, every)
			print("  shrunk from %d to %d steps: %s" % [f.ops.size(), small.size(), str(again.get("text", "no longer fails"))])
			print(SimFuzzer.as_test(kind, int(s), small, again if not again.is_empty() else f.failure, every))
	print("fuzz: %d commands, %d runs with a finding" % [total, found])
	quit(1 if found > 0 else 0)
