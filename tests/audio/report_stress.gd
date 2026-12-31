# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Measures what nobody can hear on this machine:
##   1. peak and loudness of every sound the bank makes, and the memory they hold
##   2. thirty sounds at full volume at once through the real buses and the limiter
##   3. the processor time of the director in a full park (about 450 guests, rides running)
##   bash scripts/cpu.sh 600 --path . --script res://tests/audio/report_stress.gd -- out=<folder>

const BusyPark: GDScript = preload("res://tests/sim/busy_park.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var _lines: PackedStringArray = PackedStringArray()
var _dir: String = ""
var _only: String = ""


func _initialize() -> void:
	_dir = OS.get_environment("TEMP").path_join("coaster_stress")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_dir = arg.substr(4)
		if arg.begins_with("only="):
			_only = arg.substr(5)
	DirAccess.make_dir_recursive_absolute(_dir)
	_run()


func _say(line: String) -> void:
	_lines.append(line)
	print(line)


func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 0.000001)) / log(10.0)


func _run() -> void:
	var mem0: int = OS.get_static_memory_usage()
	var b: SoundBank = SoundBank.new()
	b.keep_samples = true
	var t0: int = Time.get_ticks_usec()
	b.build_all()
	var build_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	_say("1. EVERY SOUND (%d sounds, built in %.0f ms on this machine)" % [b.streams.size(), build_ms])
	var names: Array = b.streams.keys()
	names.sort()
	var loud_over: PackedStringArray = PackedStringArray()
	var total_bytes: int = 0
	for name: String in names:
		var buf: PackedFloat32Array = b.samples[name]
		var wav: AudioStreamWAV = b.streams[name]
		var peak: float = Synth.peak(buf)
		var rms: float = Synth.rms(buf)
		total_bytes += wav.data.size()
		var join: String = ""
		if wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			var sum: float = 0.0
			for i: int in range(1, buf.size()):
				var d: float = buf[i] - buf[i - 1]
				sum += d * d
			var typical: float = sqrt(sum / float(buf.size() - 1))
			join = "loop join %.1fx" % (absf(buf[0] - buf[buf.size() - 1]) / maxf(typical, 0.000001))
		_say("  %-16s %6.1f s  peak %6.1f dB  rms %6.1f dB  %s" % [name, float(buf.size()) / float(wav.mix_rate), _db(peak), _db(rms), join])
		if peak > 0.9:
			loud_over.append(name)
	_say("  held in memory: %.1f MB of sound data, process memory grew %.1f MB, over 0.9 peak: %s" % [float(total_bytes) / 1048576.0, float(OS.get_static_memory_usage() - mem0) / 1048576.0, str(loud_over)])
	_say("")
	if _only != "3":
		await _stress(b)
	await _cpu(b)
	var f: FileAccess = FileAccess.open(_dir.path_join("stress_report.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_lines) + "\n")
		f.close()
	quit(0)


func _stress(b: SoundBank) -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.sounds = b.streams
	root.add_child(d)
	var cap: AudioEffectCapture = AudioEffectCapture.new()
	cap.buffer_length = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), cap)
	# A second capture in front of the limiter shows how much the limiter has to hold back.
	var pre: AudioEffectCapture = AudioEffectCapture.new()
	pre.buffer_length = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Master"), pre, 0)
	var plan: Array = [
		["Rides", ["rumble_steel", "rumble_wood", "chain", "chain_wood", "brake", "scream", "wheels", "cups", "ship", "belt", "fw_thump", "fw_crackle", "fw_comet", "tower_drop"]],
		["Crowd", ["crowd", "crowd2", "kids", "cheer", "rain", "wind"]],
		["UI", ["win", "goal", "vip", "award", "opened", "build", "connect", "cash"]],
		["Music", ["gate_morning", "dusk_lights"]],
	]
	var players: Array[AudioStreamPlayer] = []
	for group: Array in plan:
		for name: String in group[1]:
			var p: AudioStreamPlayer = AudioStreamPlayer.new()
			p.bus = group[0]
			p.stream = b.streams[name]
			p.volume_db = 0.0
			root.add_child(p)
			players.append(p)
	_say("2. THIRTY SOUNDS AT ONCE (%d players through the real buses at the game's levels and the limiter)" % players.size())
	for level_db: float in [0.0, -8.0]:
		for p: AudioStreamPlayer in players:
			p.volume_db = level_db
			p.play()
		var peak: float = 0.0
		var pre_peak: float = 0.0
		var sum: float = 0.0
		var pre_sum: float = 0.0
		var count: int = 0
		var t_start: int = Time.get_ticks_usec()
		var t_end: int = t_start + 6000000
		while Time.get_ticks_usec() < t_end:
			await process_frame
			# The first second is the mixer starting up. It is left out.
			var settled: bool = Time.get_ticks_usec() > t_start + 1000000
			var n: int = cap.get_frames_available()
			if n > 0:
				for fr: Vector2 in cap.get_buffer(n):
					if not settled:
						break
					peak = maxf(peak, maxf(absf(fr.x), absf(fr.y)))
					sum += (fr.x * fr.x + fr.y * fr.y) * 0.5
					count += 1
			var m: int = pre.get_frames_available()
			if m > 0:
				for fr2: Vector2 in pre.get_buffer(m):
					if not settled:
						break
					pre_peak = maxf(pre_peak, maxf(absf(fr2.x), absf(fr2.y)))
					pre_sum += (fr2.x * fr2.x + fr2.y * fr2.y) * 0.5
		var rms_after: float = sqrt(sum / float(maxi(count, 1)))
		_say("  every player at %+.0f dB: before the limiter peak %.1f dB, after it peak %.1f dB (ceiling -1.0), rms %.1f dB after against %.1f dB before" % [level_db, _db(pre_peak), _db(peak), _db(rms_after), _db(sqrt(pre_sum / float(maxi(count, 1))))])
		for p: AudioStreamPlayer in players:
			p.stop()
		await process_frame
	for p: AudioStreamPlayer in players:
		p.queue_free()
	d.queue_free()
	await process_frame
	_say("")


func _cpu(b: SoundBank) -> void:
	var made: Dictionary = BusyPark.make(7, 1200 * 2, true)
	var park: Park = made["park"]
	for i: int in 400:
		park.guests._spawn(park, park.clock.tick)
	for i: int in 800:
		park.tick()
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.sounds = b.streams
	root.add_child(d)
	d.show_park(park)
	_say("3. PROCESSOR TIME OF THE DIRECTOR (%d guests, %d rides, one frame at a time)" % [park.guests.ids.size(), park.rides.ids.size()])
	# The one-time scans, timed on their own.
	var tm: int = Time.get_ticks_usec()
	d._items_seen = -1
	d._scan_misters()
	_say("  first mister scan %.2f ms (%d path nodes)" % [float(Time.get_ticks_usec() - tm) / 1000.0, park.world.paths.ids.size()])
	tm = Time.get_ticks_usec()
	d._plan_ride_music()
	_say("  ride music plan %.2f ms" % [float(Time.get_ticks_usec() - tm) / 1000.0])
	var times: PackedFloat64Array = PackedFloat64Array()
	var by_frame: Array = []
	var plan_times: PackedFloat64Array = PackedFloat64Array()
	var focus: Vector3 = Vector3(40.0, 0.0, 60.0)
	for frame: int in 900:
		await process_frame
		for k: int in 2:
			park.tick()
		var ev: Array[Dictionary] = park.events.drain()
		var t0: int = Time.get_ticks_usec()
		d.update_audio(ev, focus, 30.0, 0.016)
		times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		by_frame.append([times[times.size() - 1], frame])
	by_frame.sort_custom(func(a: Array, c: Array) -> bool: return a[0] > c[0])
	var worst: PackedStringArray = PackedStringArray()
	for w: Array in by_frame.slice(0, 6):
		worst.append("frame %d %.2f ms" % [w[1], w[0]])
	_say("  slowest frames: " + ", ".join(worst))
	times.sort()
	var n: int = times.size()
	var total: float = 0.0
	for t: float in times:
		total += t
	_say("  update_audio per frame: average %.3f ms, median %.3f ms, 99th %.3f ms, worst %.3f ms" % [total / float(n), times[n / 2], times[int(float(n) * 0.99)], times[n - 1]])
	_say("  voices playing now %d of at most %d" % [d.active_voices(), AudioDirector.voice_cap()])
	d.queue_free()
	await process_frame
