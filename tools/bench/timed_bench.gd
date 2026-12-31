# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/bench/bench_sim.gd"
## Loads the park saved by warm_bench.gd, times --ticks ticks (each part by
## Park.probe) and prints one line: mean, p50, p95 and worst in ms, the parts,
## the state hash and the guests. Equal hashes prove two trees ran the same.
## Use: run it in tree A, then tree B, then A again, a few pairs, same file:
##   timeout 900 godot --headless --path . --script res://tools/bench/timed_bench.gd -- --groups --save=C:/somewhere/warm_park.json --ticks=1500 --name=A
##   Compare medians over the pairs, not single runs.

var _now: PackedInt64Array = PackedInt64Array()
var _last: int = 0


func _part(i: int) -> void:
	var t: int = Time.get_ticks_usec()
	_now[i] += t - _last
	_last = t


func _run() -> int:
	var library: DefLibrary = DefLoader.new().load_all()
	# The bench scenario is made in code: the load finds it in the library.
	library.scenarios["bench_park"] = _scenario()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_arg("save")))
	var park: Park = SaveStore.park_from_dict(data, library) if data is Dictionary else null
	if park == null:
		print("TIMED could not load: %s" % SaveStore.last_error)
		return 2
	var n: int = _ticks
	_now.resize(Park.PROBE_PARTS.size())
	_now.fill(0)
	park.probe = _part
	var total: int = 0
	var times: PackedInt64Array = PackedInt64Array()
	for i: int in n:
		_top_up(park)
		var t0: int = Time.get_ticks_usec()
		_last = t0
		park.tick()
		var dt: int = Time.get_ticks_usec() - t0
		total += dt
		times.append(dt)
		park.events.drain()
	times.sort()
	var parts: PackedStringArray = PackedStringArray()
	for i: int in Park.PROBE_PARTS.size():
		parts.append("%s=%.3f" % [Park.PROBE_PARTS[i], float(_now[i]) / 1000.0 / n])
	print("TIMED %s mean %.3f p50 %.3f p95 %.3f worst %.2f | %s | hash %s guests %d" % [_arg("name"), float(total) / 1000.0 / n,
		times[n / 2] / 1000.0, times[n * 95 / 100] / 1000.0, times[n - 1] / 1000.0, " ".join(parts),
		SaveStore.state_hash(park).substr(0, 16), park.guests.in_park])
	return 0


## The value of --name=value, or "".
func _arg(name: String) -> String:
	for s: String in OS.get_cmdline_user_args():
		if s.begins_with("--" + name + "="):
			return s.trim_prefix("--" + name + "=")
	return ""
