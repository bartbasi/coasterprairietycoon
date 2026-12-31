# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bench/bench_sim.gd"
## Builds the bench park of bench_sim.gd, lets the guests in until it holds
## the target, and saves it, so timed_bench.gd can time two trees on the
## very same park, one run after the other, and the machine's load cancels.
## Use (once, from either tree):
##   timeout 900 godot --headless --path . --script res://tools/bench/warm_bench.gd -- --groups --save=C:/somewhere/warm_park.json
##   then timed_bench.gd with the same --save, alternating between the trees.


func _run() -> int:
	var path: String = _arg("save")
	if path == "":
		print("WARM needs --save=<file>")
		return 2
	var library: DefLibrary = DefLoader.new().load_all()
	var park: Park = Park.new(library, _seed)
	park.scenario.start(park, _scenario())
	var built: Dictionary = _build(park)
	if int(built["coasters"]) < 6:
		print("WARM could not build the park")
		return 2
	var warm_ticks: int = 0
	while warm_ticks < 6000 and (park.guests.in_park < _target_guests or warm_ticks < _target_guests / 2 + SimClock.TICKS_PER_DAY):
		_top_up(park)
		park.tick()
		park.events.drain()
		warm_ticks += 1
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("WARM could not write %s (error %d)" % [path, FileAccess.get_open_error()])
		return 2
	f.store_string(JSON.stringify(SaveStore.park_to_dict(park)))
	f.close()
	print("WARM saved after %d ticks, %d guests, hash %s" % [warm_ticks, park.guests.in_park, SaveStore.state_hash(park).substr(0, 16)])
	return 0


## The value of --name=value, or "".
func _arg(name: String) -> String:
	for s: String in OS.get_cmdline_user_args():
		if s.begins_with("--" + name + "="):
			return s.trim_prefix("--" + name + "=")
	return ""
