# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Runs the real director over a busy park for a minute and reports how loud each bus is, and how far
## the music steps back for a fanfare. Levels are the average of the bus peaks of every frame, in dB.
##   bash scripts/cpu.sh 900 --path . --script res://tests/audio/report_mix.gd -- out=<folder>

const BusyPark: GDScript = preload("res://tests/sim/busy_park.gd")
const BUSES: PackedStringArray = ["Music", "Rides", "Crowd", "UI", "Master"]
var _focus: Vector3 = Vector3(40.0, 0.0, 60.0)

var _lines: PackedStringArray = PackedStringArray()
var _park: Park
var _d: AudioDirector
var _last_us: int = 0
var _debt: float = 0.0


func _initialize() -> void:
	_run()


func _say(line: String) -> void:
	_lines.append(line)
	print(line)


func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 0.000001)) / log(10.0)


func _frame() -> float:
	var now: int = Time.get_ticks_usec()
	var dt: float = minf(float(now - _last_us) / 1000000.0, 0.1)
	_last_us = now
	_debt += dt * 20.0
	while _debt >= 1.0:
		_park.tick()
		_debt -= 1.0
	_d.update_audio(_park.events.drain(), _focus, 40.0, dt)
	return dt


## Averages the peak of each bus over some seconds. Returns a Dictionary of bus name to linear level.
func _measure(seconds: float) -> Dictionary:
	var sums: Dictionary = {}
	var frames: int = 0
	var t: float = 0.0
	for b: String in BUSES:
		sums[b] = 0.0
	while t < seconds:
		await process_frame
		t += _frame()
		frames += 1
		for b: String in BUSES:
			var idx: int = AudioServer.get_bus_index(b)
			if idx >= 0:
				var db: float = maxf(AudioServer.get_bus_peak_volume_left_db(idx, 0), AudioServer.get_bus_peak_volume_right_db(idx, 0))
				sums[b] = float(sums[b]) + db_to_linear(db)
	for b: String in BUSES:
		sums[b] = float(sums[b]) / float(maxi(frames, 1))
	return sums


func _show(title: String, m: Dictionary) -> void:
	var parts: PackedStringArray = PackedStringArray()
	for b: String in BUSES:
		parts.append("%s %.1f dB" % [b, _db(float(m[b]))])
	_say("  %-34s %s" % [title, ", ".join(parts)])


func _run() -> void:
	SoundCache.dir_override = OS.get_environment("TEMP").path_join("coaster_record_cache")
	var made: Dictionary = BusyPark.make(7, 1200 * 2, true)
	_park = made["park"]
	for i: int in 300:
		_park.guests._spawn(_park, _park.clock.tick)
	for i: int in 800:
		_park.tick()
	_d = AudioDirector.new()
	_d.rest_rare = 0.0
	root.add_child(_d)
	_d.show_park(_park)
	_last_us = Time.get_ticks_usec()
	var waited: float = 0.0
	while waited < 120.0 and not (_d.ready_to_play and _d.sounds.has("night_air") and _d.sounds.has("fanfare_big") and _d.sounds.has("cheer")):
		await process_frame
		waited += _frame()
	_say("MIX of the real director, busy park (%d guests, %d rides). Sounds ready after %.0f s." % [_park.guests.ids.size(), _park.rides.ids.size(), waited])
	_focus = _densest()
	var settle: float = 0.0
	while settle < 8.0 or (not _d._music.playing and settle < 120.0):
		await process_frame
		settle += _frame()
	_d.night_override = 0.0
	var day: Dictionary = await _measure(15.0)
	_show("day, music and crowd", day)
	_park.weather.kind = Weather.Kind.HEAVY_RAIN
	var rain: Dictionary = await _measure(15.0)
	_show("rain", rain)
	_park.weather.kind = Weather.Kind.SUNNY
	_d.night_override = 1.0
	var night: Dictionary = await _measure(15.0)
	_show("night", night)
	_d.night_override = 0.0
	var before: Dictionary = await _measure(3.0)
	_d._fanfare(true)
	await process_frame
	var during: Dictionary = await _measure(3.0)
	_say("  music bus before the fanfare %.1f dB, during it %.1f dB (a step back of %.1f dB), UI bus during it %.1f dB" % [_db(float(before["Music"])), _db(float(during["Music"])), _db(float(before["Music"])) - _db(float(during["Music"])), _db(float(during["UI"]))])
	var f: FileAccess = FileAccess.open(OS.get_environment("TEMP").path_join("coaster_mix_report.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines) + "\n")
		f.close()
	_d.queue_free()
	await process_frame
	quit(0)


## The spot with the most guests around it, where a player would look.
func _densest() -> Vector3:
	var best: Vector3 = Vector3(40.0, 0.0, 60.0)
	var best_n: int = -1
	var pts: Array[Vector3] = []
	for id: int in _park.guests.ids:
		var g: Guest = _park.guests.guest(id)
		if g != null:
			pts.append(g.seg_b)
	for a: Vector3 in pts:
		var n: int = 0
		for b: Vector3 in pts:
			if absf(a.x - b.x) < 12.0 and absf(a.z - b.z) < 12.0:
				n += 1
		if n > best_n:
			best_n = n
			best = a
	return best
