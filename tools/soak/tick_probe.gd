# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Loads a park a soak run saved and plays it on without the bot. Every tick
## slower than --over milliseconds is printed with the time of each part
## (Park.probe) and the kinds of event that tick raised. For finding what a
## slow tick was doing.
##
##   bash scripts/cpu.sh 120 --path . --script res://tools/soak/tick_probe.gd -- --folder=qa_soak_clover_meadow_slice_12p --slot=a --ticks=2000 --over=10
##
## The soak run that made the save used --save=SLOT and --tag= (the tag is the
## end of the folder name).

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")

var _parts: PackedInt64Array = PackedInt64Array()
var _sums: PackedInt64Array = PackedInt64Array()
var _last: int = 0


func _init() -> void:
	var folder: String = ""
	var slot: String = ""
	var ticks: int = 2000
	var over: float = 10.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):
			folder = arg.get_slice("=", 1)
		elif arg.begins_with("--slot="):
			slot = arg.get_slice("=", 1)
		elif arg.begins_with("--ticks="):
			ticks = int(arg.get_slice("=", 1))
		elif arg.begins_with("--over="):
			over = float(arg.get_slice("=", 1))
	SaveStore.use_dev_folder(folder)
	var park: Park = SaveStore.load_park(slot, ParkSetup.library())
	if park == null:
		print("could not load: ", SaveStore.last_error)
		quit(2)
		return
	_parts.resize(Park.PROBE_PARTS.size())
	_sums.resize(Park.PROBE_PARTS.size())
	park.probe = _lap
	print("loaded at tick %d, %d guests" % [park.clock.tick, park.guests.in_park])
	var total: float = 0.0
	var slow: int = 0
	for i: int in ticks:
		var at: int = park.clock.tick
		var started: int = Time.get_ticks_usec()
		_last = started
		park.tick()
		var ms: float = float(Time.get_ticks_usec() - started) / 1000.0
		total += ms
		for p: int in _parts.size():
			_sums[p] += _parts[p]
		var kinds: Dictionary = {}
		for e: Dictionary in park.events.drain():
			var k: String = str(e.get("kind", "?"))
			kinds[k] = int(kinds.get(k, 0)) + 1
		if ms > over:
			slow += 1
			var parts: PackedStringArray = PackedStringArray()
			for p: int in _parts.size():
				if _parts[p] > 500:
					parts.append("%s %.1f" % [Park.PROBE_PARTS[p], float(_parts[p]) / 1000.0])
			print("tick %d: %.1f ms (%s); events %s" % [at, ms, ", ".join(parts), kinds])
	var mean: PackedStringArray = PackedStringArray()
	for p: int in _sums.size():
		mean.append("%s %.2f" % [Park.PROBE_PARTS[p], float(_sums[p]) / 1000.0 / float(ticks)])
	print("%d ticks, mean %.2f ms, %d over %.0f ms" % [ticks, total / float(ticks), slow, over])
	print("mean of each part, ms: ", ", ".join(mean))
	quit(0)


func _lap(i: int) -> void:
	var t: int = Time.get_ticks_usec()
	_parts[i] = t - _last
	_last = t
