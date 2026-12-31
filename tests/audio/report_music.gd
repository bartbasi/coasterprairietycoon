# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Plays three minutes of park music by the same rules the game uses (MusicPlan) and writes it
## as a wav, with a list of what plays when. Each tune is cut to an excerpt of about 30 seconds, and the
## pauses between tunes are 4 to 6 seconds, so a short file shows the variety. In the game a tune plays
## whole, with a 20 to 40 second pause. Run it with:
##   bash scripts/cpu.sh 600 --path . --script res://tests/audio/report_music.gd -- out=<folder>

const Lab = preload("res://tests/audio/audio_lab.gd")
const RATE: int = 22050
const TOTAL_S: float = 180.0
const EXCERPT_S: float = 32.0
const MUSIC_BUS: float = 0.5
const AMBIENT_BUS: float = 0.7

var _dir: String = ""
var _notes: PackedStringArray = PackedStringArray()
var _bank: SoundBank = SoundBank.new()


func _initialize() -> void:
	_dir = OS.get_environment("TEMP").path_join("coaster_audio")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(_dir)
	_bank.keep_samples = true
	for id: String in Tunes.MUSIC_IDS:
		_bank.queue_name(id)
	for name: String in ["crowd", "birds", "crickets", "wind"]:
		_bank._build_effect(name)
	_bank.build_queued()
	_bank.take_finished()
	_play()
	var f: FileAccess = FileAccess.open(_dir.path_join("music_report.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_notes) + "\n")
		f.close()
	quit(0)


func _say(line: String) -> void:
	_notes.append(line)
	print(line)


func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 0.00001)) / log(10.0)


## The scene at a time: night (0 to 1), zoom (dp per tile), busy (0 to 1) and what it is called.
func _scene(t: float) -> Dictionary:
	if t < 50.0:
		return {"night": 0.0, "zoom": 40.0, "busy": 0.1, "name": "morning, a quiet park, camera near"}
	if t < 100.0:
		return {"night": 0.0, "zoom": 40.0, "busy": 1.0, "name": "afternoon, a busy park, camera near"}
	if t < 140.0:
		return {"night": 0.0, "zoom": 15.0, "busy": 0.6, "name": "afternoon, camera far out"}
	return {"night": 1.0, "zoom": 40.0, "busy": 0.2, "name": "deep night, a quiet park"}


func _play() -> void:
	var out: PackedFloat32Array = Lab.silence(TOTAL_S, RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var recent: PackedStringArray = PackedStringArray()
	var last_var: Dictionary[String, int] = {}
	var t: float = 1.0
	var last_scene: String = ""
	var levels: Array[String] = []
	_say("MUSIC IN A PARK, three minutes (park_music.wav, mono 22050 Hz)")
	_say("Excerpts of %.0f s, pauses of 4 to 6 s. The game plays whole tunes with 20 to 40 s pauses." % EXCERPT_S)
	while t < TOTAL_S - 8.0:
		var sc: Dictionary = _scene(t)
		if String(sc["name"]) != last_scene:
			last_scene = String(sc["name"])
			_say("  %5.1f s  scene: %s" % [t, last_scene])
		var ctx: PackedStringArray = Tunes.tunes_for(float(sc["night"]), 2)
		var id: String = MusicPlan.next_tune(ctx, ctx.size(), recent, rng)
		recent.append(id)
		if recent.size() > 4:
			recent.remove_at(0)
		var how: Dictionary = MusicPlan.variation(id, last_var.get(id, -1), rng)
		last_var[id] = int(how["key"])
		var mood: Dictionary = MusicPlan.mood(float(sc["night"]), float(sc["zoom"]), float(sc["busy"]))
		var len_s: float = minf(EXCERPT_S, TOTAL_S - t - 1.0)
		var start_pass: String = "second pass" if float(how["start"]) > 0.0 else "from the start"
		_say("  %5.1f s  %s, %s, pitch %.3f, volume %.2f, cutoff %.0f Hz, echo %.2f" % [t, id, start_pass, float(how["pitch"]), float(mood["gain"]), float(mood["cutoff"]), float(mood["wet"])])
		_lay(out, id, how, mood, t, len_s)
		t += len_s + rng.randf_range(4.0, 6.0)
		# Between tunes only the park's own sounds play.
		_say("  %5.1f s  pause, only the park" % (t - 5.0))
	# The park's own sounds under all of it.
	_bed(out, "crowd", 0.0, 50.0, 0.12, 0.12)
	_bed(out, "crowd", 50.0, 100.0, 0.12, 0.5)
	_bed(out, "crowd", 100.0, 140.0, 0.4, 0.3)
	_bed(out, "crowd", 140.0, 180.0, 0.3, 0.12)
	_bed(out, "birds", 0.0, 140.0, 0.25, 0.25)
	_bed(out, "crickets", 140.0, 180.0, 0.0, 0.3)
	for k: int in 18:
		var seg: PackedFloat32Array = out.slice(int(float(k) * 10.0 * RATE), int(float(k + 1) * 10.0 * RATE))
		levels.append("%d s: %.1f" % [k * 10, _db(Synth.rms(seg))])
	_say("  whole file: peak %.1f dB, rms %.1f dB below full scale" % [_db(Synth.peak(out)), _db(Synth.rms(out))])
	_say("  rms by ten seconds (dB): " + ", ".join(levels))
	Synth.save_wav_file(out, RATE, _dir.path_join("park_music.wav"))


## One tune into the mix: started where the variation says, at its pitch, faded, with the mood's volume,
## filter and echo.
func _lay(out: PackedFloat32Array, id: String, how: Dictionary, mood: Dictionary, at_s: float, len_s: float) -> void:
	var key: String = "organ" if id == "carousel_organ" else id
	var wav: AudioStreamWAV = _bank.streams[key]
	var src: PackedFloat32Array = _bank.samples[key]
	var rate: float = float(wav.mix_rate)
	var step: float = float(how["pitch"]) * rate / float(RATE)
	var first: float = float(how["start"]) * rate
	var n: int = int(len_s * RATE)
	var piece: PackedFloat32Array = PackedFloat32Array()
	piece.resize(n)
	for i: int in n:
		var pos: float = first + float(i) * step
		var k: int = int(pos)
		if k + 1 >= src.size():
			break
		var frac: float = pos - float(k)
		piece[i] = src[k] * (1.0 - frac) + src[k + 1] * frac
	piece = Synth.lowpass(piece, float(mood["cutoff"]), RATE)
	var wet: float = float(mood["wet"])
	for tap: int in 3:
		var delay: int = int((0.061 + 0.043 * float(tap)) * float(RATE))
		for i: int in range(delay, n):
			piece[i] += piece[i - delay] * wet * 0.5 / float(tap + 1)
	var gain: float = float(mood["gain"]) * MUSIC_BUS
	var base: int = int(at_s * RATE)
	for i: int in n:
		if base + i >= out.size():
			break
		out[base + i] += piece[i] * gain * MusicPlan.fade(float(i) / float(RATE), len_s)


func _bed(out: PackedFloat32Array, name: String, a: float, b: float, g0: float, g1: float) -> void:
	var wav: AudioStreamWAV = _bank.streams[name]
	var ratio: float = float(wav.mix_rate) / float(RATE)
	Lab.add_voice(out, _bank.samples[name], true, int(a * RATE), int(b * RATE), g0, g1, ratio, ratio, AMBIENT_BUS)
