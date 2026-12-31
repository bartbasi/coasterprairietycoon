# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Measures every sound (length, memory, time to make, level, spectrum) and writes a two minute
## mix that walks through the newer sounds, with the times in a text file. Run it with:
##   bash scripts/cpu.sh 600 --path . --script res://tests/audio/report_sounds.gd -- out=<folder>
## Without out= it writes to a coaster_audio folder in the temp directory.

const Lab = preload("res://tests/audio/audio_lab.gd")
const RATE: int = SoundBank.RATE
const RIDES_BUS: float = 0.8
const CROWD_BUS: float = 0.7
const UI_BUS: float = 0.8
const AMBIENT: PackedStringArray = ["birds", "crickets", "rain", "hush", "fountain", "waterfall"]

var _bank: SoundBank = SoundBank.new()
var _dir: String = ""
var _notes: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_dir = OS.get_environment("TEMP").path_join("coaster_audio")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(_dir)
	_measure_start_up()
	_bank.keep_samples = true
	_bank.build_all()
	_table()
	_voices()
	_walkthrough()
	var f: FileAccess = FileAccess.open(_dir.path_join("report.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_notes) + "\n")
		f.close()
	print("wrote ", _dir)
	quit(0)


func _say(line: String) -> void:
	_notes.append(line)
	print(line)


func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 0.00001)) / log(10.0)


## What starts the game, and what waits until it is needed.
func _measure_start_up() -> void:
	var lazy: SoundBank = SoundBank.new()
	lazy.lazy_rare = true
	var t0: int = Time.get_ticks_usec()
	lazy.build_all()
	var lazy_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var full: SoundBank = SoundBank.new()
	t0 = Time.get_ticks_usec()
	full.build_all()
	var full_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var rare_bytes: int = 0
	for name: String in FairSounds.names():
		rare_bytes += (full.streams[name] as AudioStreamWAV).data.size()
	_say("START-UP")
	_say("  made at start: %d sounds, %d KB, %.0f ms (all of it on the build thread)" % [lazy.streams.size(), lazy.memory_bytes() / 1024, lazy_ms])
	_say("  all sounds at once would be: %d sounds, %d KB, %.0f ms" % [full.streams.size(), full.memory_bytes() / 1024, full_ms])
	_say("  rare sounds made only when needed: %d sounds, %d KB, %.0f ms saved at start" % [FairSounds.names().size(), rare_bytes / 1024, full_ms - lazy_ms])
	var per: Array[String] = []
	for name: String in FairSounds.names():
		var one: SoundBank = SoundBank.new()
		one.queue_name(name)
		var t1: int = Time.get_ticks_usec()
		one.build_queued()
		per.append("%s %.0f ms" % [name, float(Time.get_ticks_usec() - t1) / 1000.0])
	_say("  time to make each rare sound when asked: " + ", ".join(per))
	# The cache: a first launch makes and saves, a later launch only reads.
	var cache: String = "user://dev/report_cache_%d" % OS.get_process_id()
	SoundCache.clear(cache)
	for pass_name: String in ["first launch (cold cache)", "later launch (warm cache)"]:
		var run: SoundBank = SoundBank.new()
		run.lazy_rare = true
		run.cache_dir = cache
		run.pause_ms = 0
		var t2: int = Time.get_ticks_usec()
		run.build_all()
		var wall: float = float(Time.get_ticks_usec() - t2) / 1000.0
		var times: Array = run.ready_ms.values()
		times.sort()
		_say("  %s: first ten sounds by %.0f ms, all %d by %.0f ms, made %d, read %d" % [pass_name, times[9], run.streams.size(), wall, run.made_count, run.cache_hits])
	var kb: int = 0
	for f: String in DirAccess.get_files_at(cache):
		kb += FileAccess.get_file_as_bytes(cache.path_join(f)).size() / 1024
	_say("  cache on disk: %d files, %d KB" % [DirAccess.get_files_at(cache).size(), kb])
	SoundCache.clear(cache)
	DirAccess.remove_absolute(cache)
	var shows: int = 0
	for id: String in ShowMusic.ids():
		shows = maxi(shows, ShowMusic.length_s(id) * ShowMusic.RATE * 2)
	_say("  a show track, only when a show needs it: up to %d KB, one at a time" % (shows / 1024))


func _table() -> void:
	_say("")
	_say("LEVELS AND SPECTRA (peak and rms in dB below full scale, centroid and the frequency below which 90 percent of the energy lies)")
	_say("%-16s %-5s %6s %7s %7s %7s %9s %9s" % ["sound", "kind", "secs", "KB", "peak", "rms", "centroid", "90% below"])
	var names: Array = _bank.samples.keys()
	names.sort()
	for name: String in names:
		var buf: PackedFloat32Array = _bank.samples[name]
		var wav: AudioStreamWAV = _bank.streams[name]
		var rate: int = wav.mix_rate
		var kind: String = "loop" if wav.loop_mode != AudioStreamWAV.LOOP_DISABLED else "shot"
		if Tunes.MUSIC_IDS.has(name):
			kind = "tune"
		_say("%-16s %-5s %6.2f %7d %7.1f %7.1f %9.0f %9.0f" % [
			name, kind, float(buf.size()) / float(rate), wav.data.size() / 1024, _db(Synth.peak(buf)), _db(Synth.rms(buf)),
			Lab.centroid(buf, rate), Lab.rolloff(buf, rate, 0.9)])


func _voices() -> void:
	_say("")
	_say("VOICES")
	_say("  at most %d voices at once (rides %d, ambient %d, crowd 3, interface %d, cheers %d, thunder 1, music 1, show music 1, fireworks %d)" % [
		AudioDirector.voice_cap(), AudioDirector.MAX_LOOP_VOICES, AudioDirector.AMB_STREAMS.size(), AudioDirector.MAX_UI_VOICES,
		AudioDirector.MAX_CHEER_VOICES, AudioDirector.MAX_FW_VOICES])


# The walk-through ---------------------------------------------------------------

func _s(name: String) -> PackedFloat32Array:
	return _bank.samples[name]


func _at(sec: float) -> int:
	return int(sec * RATE)


func _v(out: PackedFloat32Array, name: String, a: float, b: float, g0: float, g1: float, p0: float = 1.0, p1: float = 1.0, bus: float = RIDES_BUS) -> void:
	var wav: AudioStreamWAV = _bank.streams[name]
	var looped: bool = wav.loop_mode != AudioStreamWAV.LOOP_DISABLED
	var ratio: float = float(wav.mix_rate) / float(RATE)
	var trim: float = AudioDirector.LOOP_TRIM if looped and bus == RIDES_BUS and not AMBIENT.has(name) else 1.0
	Lab.add_voice(out, _s(name), looped, _at(a), _at(b), g0 * trim, g1 * trim, p0 * ratio, p1 * ratio, bus)


## A one shot at a time with its own length.
func _shot(out: PackedFloat32Array, name: String, at: float, gain: float, pitch: float = 1.0, bus: float = RIDES_BUS) -> void:
	var wav: AudioStreamWAV = _bank.streams[name]
	var len_s: float = wav.get_length() / pitch
	_v(out, name, at, at + len_s, gain, gain, pitch, pitch, bus)


func _mark(t: float, text: String) -> void:
	_say("  %5.1f s  %s" % [t, text])


func _walkthrough() -> void:
	_say("")
	_say("TWO MINUTE WALK-THROUGH (walkthrough.wav, mono 22050 Hz, default levels)")
	var out: PackedFloat32Array = Lab.silence(120.0, RATE)
	# 1. Steam railway.
	_mark(0.0, "steam railway: soft rumble and chuffs, slow, a small whistle as it leaves the station")
	_shot(out, "whistle", 0.6, 0.7)
	_v(out, "rumble_rail", 1.0, 9.0, 0.1, 0.5, 0.75, 1.3)
	_v(out, "chuff", 1.0, 9.0, 0.2, 0.7, 0.55, 1.5)
	_mark(5.0, "the chuffs come quicker as the engine gets up speed")
	# 2. Monorail.
	_mark(10.0, "monorail: a quiet hum that rises with speed")
	_v(out, "rumble_mono", 10.0, 16.0, 0.12, 0.35, 0.75, 1.3)
	# 3. Chairlift.
	_mark(17.0, "chairlift: the cable never stops, a slow clack at the towers")
	_v(out, "cable", 17.0, 25.0, 0.5, 0.5)
	_v(out, "rumble_cable", 19.0, 25.0, 0.1, 0.25, 0.9, 1.0)
	# 4. Karts.
	_mark(26.0, "go-karts: engines that rise and fall with speed")
	_v(out, "rumble_kart", 26.0, 29.0, 0.3, 0.7, 0.8, 1.45)
	_v(out, "rumble_kart", 29.0, 32.0, 0.7, 0.3, 1.45, 0.85)
	_v(out, "rumble_kart", 32.0, 35.0, 0.3, 0.7, 0.85, 1.4)
	_mark(35.0, "the winner crosses the line: a short cheer (only the first kart home gets it)")
	_shot(out, "cheer", 35.0, 0.45, 1.25)
	_v(out, "rumble_kart", 35.0, 38.0, 0.7, 0.1, 1.4, 0.7)
	# 5. Water.
	_mark(39.0, "log flume: the flow of the channel close by, the lift belt")
	_v(out, "rumble_flume", 39.0, 49.0, 0.25, 0.7, 0.8, 1.35)
	_v(out, "belt", 39.0, 43.0, 0.4, 0.4)
	_mark(44.0, "a splash at the foot of a drop")
	_shot(out, "splash", 44.0, 0.7, 0.95)
	_mark(48.0, "splash boats: the bigger splash into the pool")
	_shot(out, "splash_big", 48.0, 0.8, 0.95)
	_mark(52.0, "river rapids: white water")
	_v(out, "rumble_rapids", 52.0, 58.0, 0.25, 0.7, 0.8, 1.2)
	# 6. Tunnel.
	_mark(60.0, "ride camera in the open, steel coaster")
	var cab: PackedFloat32Array = Lab.silence(14.0, RATE)
	var shift: int = 0
	_cab_into(cab)
	_mark(66.0, "into a tunnel: dull and echoing, for about 5 seconds")
	var tunnel: PackedFloat32Array = Synth.lowpass(cab.slice(_at(6.0), _at(11.0)), 1100.0, RATE)
	var wet: PackedFloat32Array = tunnel.duplicate()
	for tap: int in 3:
		var delay: int = int(0.07 * float(tap + 1) * float(RATE))
		for i: int in range(delay, wet.size()):
			wet[i] += tunnel[i - delay] * 0.45 / float(tap + 1)
	for i: int in wet.size():
		cab[_at(6.0) + i] = wet[i] * 0.9
	_mark(71.0, "out of the tunnel: the sound opens up again")
	for i: int in cab.size():
		out[_at(60.0) + shift + i] += cab[i]
	# 7. Crowd.
	_mark(76.0, "crowd: two murmurs, drifting")
	_v(out, "crowd", 76.0, 92.0, 0.3, 0.6, 1.0, 1.0, CROWD_BUS)
	_v(out, "crowd2", 76.0, 92.0, 0.18, 0.4, 0.94, 0.94, CROWD_BUS)
	_mark(82.0, "children laughing near a ride for small ones")
	_v(out, "kids", 82.0, 92.0, 0.0, 0.6, 1.0, 1.0, CROWD_BUS)
	_mark(86.0, "the big wheel's own music box tune, far off")
	_v(out, "wheel_tune", 86.0, 92.0, 0.0, 0.5, 1.0, 1.0, CROWD_BUS)
	# 8. Small ones.
	_mark(93.0, "photo click on the ride")
	_shot(out, "photo", 93.0, 0.6)
	_mark(95.0, "a gentle cartoon crash")
	_shot(out, "crash", 95.0, 0.7)
	_mark(98.0, "win fanfare")
	_shot(out, "win", 98.0, 0.8, 1.0, UI_BUS)
	# 9. Fireworks, one effect after another.
	var order: Array[Array] = [
		["peony", "fw_whistle", "fw_thump"], ["ring", "fw_whistle", "fw_thump"], ["willow", "fw_whistle", "fw_thump", "fw_shimmer"],
		["crackle", "fw_whistle", "fw_thump", "fw_crackle"], ["comet", "fw_comet", "fw_thump"], ["fountain", "fw_fountain"],
	]
	var t: float = 101.0
	for e: Array in order:
		_mark(t, "firework %s" % e[0])
		_shot(out, String(e[1]), t, 0.5)
		if e.size() > 2:
			_shot(out, "fw_thump", t + 1.6, 0.6, 0.95)
		if e.size() > 3:
			_shot(out, String(e[3]), t + 1.75, 0.5)
		t += 3.2 if e[0] != "fountain" else 4.4
	_mark(112.0, "evening crickets, softly, under the fireworks")
	_v(out, "crickets", 112.0, 120.0, 0.0, 0.25)
	var peak: float = Synth.peak(out)
	_say("  whole mix: peak %.1f dB, rms %.1f dB below full scale" % [_db(peak), _db(Synth.rms(out))])
	# Level per ten seconds so a sound that jumps out shows.
	var row: Array[String] = []
	for k: int in 12:
		var seg: PackedFloat32Array = out.slice(_at(float(k) * 10.0), _at(float(k + 1) * 10.0))
		row.append("%d-%d s: %.1f dB" % [k * 10, k * 10 + 10, _db(Synth.rms(seg))])
	_say("  rms by ten seconds: " + ", ".join(row))
	Synth.save_wav_file(out, RATE, _dir.path_join("walkthrough.wav"))


func _cab_into(cab: PackedFloat32Array) -> void:
	var wav: AudioStreamWAV = _bank.streams["rumble_steel"]
	var ratio: float = float(wav.mix_rate) / float(RATE)
	Lab.add_voice(cab, _s("rumble_steel"), true, 0, cab.size(), 0.45 * AudioDirector.LOOP_TRIM, 0.45 * AudioDirector.LOOP_TRIM, 1.2 * ratio, 1.2 * ratio, RIDES_BUS)
	Lab.add_voice(cab, _s("wind"), true, 0, cab.size(), 0.4 * AudioDirector.LOOP_TRIM, 0.4 * AudioDirector.LOOP_TRIM, 1.2, 1.2, RIDES_BUS)
