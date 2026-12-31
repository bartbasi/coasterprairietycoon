# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Writes every sound, and a few mixed scenes, as WAV files so a person can
## listen. Not a test. Run it with:
##   godot --headless --path . --script res://tests/audio/dump_wavs.gd -- out=<folder>
## Without out= it writes to a coaster_audio folder in the temp directory.
## The scenes follow the gains the director plans, at its default volumes.

const Lab = preload("res://tests/audio/audio_lab.gd")
const RATE: int = SoundBank.RATE
## Default bus levels, as in AudioDirector.
const MUSIC_BUS: float = 0.25
const RIDES_BUS: float = 0.8
const CROWD_BUS: float = 0.7
const UI_BUS: float = 0.8
## The music slider at 60 percent for the finale scene, so the music is heard over the bursts.
const SHOW_MUSIC_BUS: float = 0.6

var _bank: SoundBank = SoundBank.new()
var _dir: String = ""


func _initialize() -> void:
	_dir = OS.get_environment("TEMP").path_join("coaster_audio")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(_dir)
	_bank.keep_samples = true
	var t0: int = Time.get_ticks_usec()
	_bank.build_all()
	print("built %d sounds in %.0f ms, %d KB" % [_bank.streams.size(), float(Time.get_ticks_usec() - t0) / 1000.0, _bank.memory_bytes() / 1024])
	for name: String in _bank.samples:
		var s: PackedFloat32Array = _bank.samples[name]
		Synth.save_wav_file(s, (_bank.streams[name] as AudioStreamWAV).mix_rate, _dir.path_join(name + ".wav"))
	_scene("scene_cab_steel", 30.0, _cab_steel)
	_scene("scene_cab_wood", 30.0, _cab_wood)
	_scene("scene_cab_flume", 26.0, _cab_flume)
	_scene("scene_storm", 40.0, _storm)
	_scene("scene_snow", 20.0, _snow)
	_scene("scene_park_day", 24.0, _park_day)
	_scene("scene_park_night", 24.0, _park_night)
	_dump_shows()
	print("wrote files to ", _dir)
	quit(0)


func _scene(name: String, seconds: float, fill: Callable) -> void:
	var out: PackedFloat32Array = Lab.silence(seconds, RATE)
	fill.call(out)
	var peak: float = Synth.peak(out)
	print("%s: %.0f s, peak %.3f, rms %.3f" % [name, seconds, peak, Synth.rms(out)])
	Synth.save_wav_file(out, RATE, _dir.path_join(name + ".wav"))


func _s(name: String) -> PackedFloat32Array:
	return _bank.samples[name]


func _at(sec: float) -> int:
	return int(sec * RATE)


## One sound from a to b seconds, gain and pitch easing from the first value to the second.
func _v(out: PackedFloat32Array, name: String, a: float, b: float, g0: float, g1: float, p0: float = 1.0, p1: float = 1.0, bus: float = RIDES_BUS) -> void:
	var looped: bool = (_bank.streams[name] as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	var ratio: float = float((_bank.streams[name] as AudioStreamWAV).mix_rate) / float(RATE)
	var trim: float = AudioDirector.LOOP_TRIM if looped and bus == RIDES_BUS and not ["birds", "crickets", "rain", "hush", "fountain", "waterfall"].has(name) else 1.0
	Lab.add_voice(out, _s(name), looped, _at(a), _at(b), g0 * trim, g1 * trim, p0 * ratio, p1 * ratio, bus)


## A ride seen from the seat: lift, drop, run, brakes, station.
func _cab(out: PackedFloat32Array, rumble: String, lift: String, lift_gain: float) -> void:
	_v(out, "gate_morning", 0.0, 30.0, 0.45, 0.45, 1.0, 1.0, MUSIC_BUS)
	# Lift: slow, chain on.
	_v(out, lift, 2.0, 11.5, lift_gain, lift_gain)
	_v(out, rumble, 2.0, 11.5, 0.25, 0.3, 0.75, 0.8)
	_v(out, "wind", 2.0, 11.5, 0.03, 0.06, 0.8, 0.85)
	# The drop.
	_v(out, rumble, 11.5, 14.0, 0.3, 0.75, 0.8, 1.5)
	_v(out, "wind", 11.5, 14.0, 0.06, 0.75, 0.85, 1.45)
	_v(out, "scream", 11.9, 13.6, 0.7, 0.7, 1.0, 1.0)
	# At speed.
	_v(out, rumble, 14.0, 21.0, 0.75, 0.7, 1.5, 1.4)
	_v(out, "wind", 14.0, 21.0, 0.75, 0.6, 1.45, 1.3)
	_v(out, "scream", 17.0, 18.7, 0.5, 0.5, 1.0, 1.0)
	# Brakes and the station.
	_v(out, rumble, 21.0, 26.0, 0.7, 0.2, 1.4, 0.8)
	_v(out, "wind", 21.0, 26.0, 0.6, 0.05, 1.3, 0.85)
	_v(out, "brake", 21.5, 25.0, 0.7, 0.3)
	_v(out, "crowd", 0.0, 30.0, 0.3, 0.3, 1.0, 1.0, CROWD_BUS)


func _cab_steel(out: PackedFloat32Array) -> void:
	_cab(out, "rumble_steel", "chain", 0.9)


func _cab_wood(out: PackedFloat32Array) -> void:
	_cab(out, "rumble_wood", "chain_wood", 0.9)


func _cab_flume(out: PackedFloat32Array) -> void:
	_v(out, "belt", 1.0, 9.0, 0.8, 0.8)
	_v(out, "rumble_flume", 1.0, 9.0, 0.2, 0.3, 0.75, 0.8)
	_v(out, "rumble_flume", 9.0, 20.0, 0.3, 0.75, 0.8, 1.4)
	_v(out, "wind", 9.0, 20.0, 0.05, 0.5, 0.85, 1.3)
	_v(out, "scream", 9.4, 11.1, 0.7, 0.7)
	_v(out, "rumble_flume", 20.0, 25.0, 0.75, 0.2, 1.4, 0.8)
	_v(out, "wind", 20.0, 25.0, 0.5, 0.05, 1.3, 0.85)


## Weather fades in over twelve seconds of the game, then thunder rolls.
func _storm(out: PackedFloat32Array) -> void:
	_v(out, "lantern_hour", 0.0, 40.0, 0.5, 0.5, 1.0, 1.0, MUSIC_BUS)
	Lab.add_voice(out, _s("rain"), true, _at(0.0), _at(12.0), 0.0, 0.5 * 0.7, 1.0, 1.0, RIDES_BUS)
	Lab.add_voice(out, _s("wind"), true, _at(0.0), _at(12.0), 0.0, 0.5 * 0.6, 0.6, 0.6, RIDES_BUS)
	Lab.add_voice(out, _s("wind"), true, _at(12.0), _at(40.0), 0.5 * 0.6, 0.5 * 0.6, 0.6, 0.6, RIDES_BUS)
	Lab.add_voice(out, _s("thunder"), false, _at(14.0), _at(21.0), 0.3, 0.3, 1.0, 1.0, RIDES_BUS)
	Lab.add_voice(out, _s("thunder"), false, _at(30.0), _at(37.0), 0.22, 0.22, 1.0, 1.0, RIDES_BUS)
	_v(out, "crowd", 0.0, 40.0, 0.4, 0.4, 1.0, 1.0, CROWD_BUS)


func _snow(out: PackedFloat32Array) -> void:
	_v(out, "frost_garden", 0.0, 20.0, 0.5, 0.5, 1.0, 1.0, MUSIC_BUS)
	_v(out, "hush", 0.0, 20.0, 0.55 * 0.35, 0.55 * 0.35)
	_v(out, "wind", 0.0, 20.0, 0.3 * 0.5, 0.3 * 0.5, 0.6, 0.6)
	_v(out, "crowd", 0.0, 20.0, 0.4 * 0.7, 0.4 * 0.7, 1.0, 1.0, CROWD_BUS)


func _park_day(out: PackedFloat32Array) -> void:
	_v(out, "harvest_road", 0.0, 24.0, 0.5, 0.5, 1.0, 1.0, MUSIC_BUS)
	_v(out, "birds", 0.0, 24.0, 0.3, 0.3)
	_v(out, "crowd", 0.0, 24.0, 0.6, 0.6, 1.0, 1.0, CROWD_BUS)
	_v(out, "rumble_steel", 4.0, 20.0, 0.3, 0.5, 1.0, 1.2)
	_v(out, "chain", 4.0, 12.0, 0.5, 0.5)
	_v(out, "cheer", 10.0, 12.0, 0.4, 0.4)
	_v(out, "fountain", 12.0, 24.0, 0.0, 0.45)
	_v(out, "organ", 0.0, 24.0, 0.3, 0.3)


func _park_night(out: PackedFloat32Array) -> void:
	_v(out, "dusk_lights", 0.0, 24.0, 0.5, 0.5, 1.0, 1.0, MUSIC_BUS)
	_v(out, "crickets", 0.0, 24.0, 0.25, 0.25)
	_v(out, "crowd", 0.0, 24.0, 0.35, 0.35, 1.0, 1.0, CROWD_BUS)
	_v(out, "waterfall", 8.0, 24.0, 0.0, 0.55)


# Fireworks ---------------------------------------------------------------------

var _show_samples: Dictionary[String, PackedFloat32Array] = {}


## Every show track as a WAV, and a 20 second mix of a park during the last of the grand finale.
func _dump_shows() -> void:
	for id: String in ShowMusic.ids():
		var m: ShowMusic = ShowMusic.new(id)
		m.build_all()
		var buf: PackedFloat32Array = m.samples()
		_show_samples[id] = buf
		Synth.save_wav_file(buf, ShowMusic.RATE, _dir.path_join(id + ".wav"))
		print("%s: %.0f s, built in %.0f ms, %d KB, peak %.3f, rms %.3f" % [id, float(buf.size()) / float(ShowMusic.RATE), m.build_ms, m.result().data.size() / 1024, Synth.peak(buf), Synth.rms(buf)])
	_scene("scene_park_finale", 20.0, _park_finale)


## The last 20 seconds of the grand finale at 1x, a cue on every beat, crowd and crickets under it.
## The park music is away, as it is during a show.
func _park_finale(out: PackedFloat32Array) -> void:
	var id: String = "show_grand_finale"
	var from_s: float = 160.0
	var ratio: float = float(ShowMusic.RATE) / float(RATE)
	var music: PackedFloat32Array = _show_samples[id].slice(int(from_s * ShowMusic.RATE))
	Lab.add_voice(out, music, false, 0, out.size(), 1.0, 1.0, ratio, ratio, SHOW_MUSIC_BUS)
	_v(out, "crickets", 0.0, 20.0, 0.25, 0.25)
	_v(out, "crowd", 0.0, 20.0, 0.45, 0.45, 1.0, 1.0, CROWD_BUS)
	_v(out, "cheer", 14.0, 16.0, 0.4, 0.4)
	_v(out, "cheer", 18.0, 20.0, 0.5, 0.5)
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.sounds = _bank.streams
	var beat: float = 60.0 / 140.0
	var ends: Array[float] = []
	var k: int = 0
	while float(k) * beat < 19.0:
		var at: float = float(k) * beat
		var effect: String = Fireworks.EFFECTS[(k * 3) % Fireworks.EFFECTS.size()]
		var h: int = [40, 60, 20][k % 3]
		if effect == "fountain":
			h = 0
		var spot: Vector3 = Vector3(25.0 + float((k * 7) % 40), 0.0, float((k * 11) % 30) - 15.0)
		d._fw_cue({"effect": effect, "height_m": h, "pos": spot, "size": 13.0})
		for sh: AudioDirector.Shot in d._shots:
			if not sh.live:
				continue
			sh.live = false
			var stream: AudioStreamWAV = d.sounds[sh.stream]
			var start: float = at + sh.wait
			# The same cap of eight voices as the director.
			var busy: int = 0
			for e: float in ends:
				if e > start:
					busy += 1
			if busy >= AudioDirector.MAX_FW_VOICES:
				continue
			ends.append(start + stream.get_length() / sh.pitch)
			var r2: float = float(stream.mix_rate) / float(RATE)
			Lab.add_voice(out, _s(sh.stream), false, _at(start), _at(start + stream.get_length() / sh.pitch), sh.gain, sh.gain, sh.pitch * r2, sh.pitch * r2, RIDES_BUS)
		k += 1
	d.free()
	print("scene_park_finale: %d cues, music from %.0f s" % [k, from_s])
