# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. One listening file of about two minutes: the newest ride and track sounds in a row with a second of
## silence between, then a minute of a busy park with music where the win fanfare steps in and the music steps
## back by half for four seconds. Mixed offline at the gains the director uses. Writes tour.wav and tour.txt.
##   bash scripts/cpu.sh 300 --path . --script res://tests/audio/make_tour.gd -- out=<folder>

const RATE: int = 22050

var _mix: PackedFloat32Array = PackedFloat32Array()
var _notes: PackedStringArray = PackedStringArray()
var _bank: SoundBank = SoundBank.new()
var _cache: Dictionary[String, PackedFloat32Array] = {}
var _rates: Dictionary[String, int] = {}


func _initialize() -> void:
	var dir: String = OS.get_environment("TEMP").path_join("coaster_tour")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(dir)
	_mix.resize(RATE * 135)
	var at: float = 0.5
	# Each ride sound: loops are played for a few seconds, one shots once.
	var plan: Array[Array] = [
		["fam_creak", 5.0, "A slow wooden creak (windmill_wheel)"],
		["fam_bells", 5.0, "Sleigh bells (snow_sleds)"],
		["fx_whoosh", 0.0, "The launch whoosh (lava_launcher, launch families, the sound box)"],
		["fam_ice_hiss", 5.0, "Ice hiss (toboggan_run)"],
		["fam_pedals", 5.0, "Pedal clatter (treetop_cycles)"],
		["fam_hoofs", 5.0, "Hoofs (steeple_chase)"],
		["fam_planks", 5.0, "Wooden wheels on planks (soapbox_derby)"],
		["rumble_cable", 6.0, "The hollow pipe rumble (pipeline_coaster)"],
	]
	for item: Array in plan:
		var name: String = item[0]
		_notes.append("%6.1f s  %s" % [at, item[2]])
		var span: float = item[1]
		if span <= 0.0:
			_put(name, at, 0.8, 1.0)
			at += float(_samples_of(name).size()) / float(_rates[name]) + 1.0
		else:
			_loop(name, at, span, 0.8)
			at += span + 1.0
	at += 1.0
	var park_start: float = at
	_notes.append("%6.1f s  A BUSY PARK, one minute. Crowd, wind, birds and the day tune." % at)
	_loop("crowd", at, 60.0, 0.5)
	_loop("wind", at, 60.0, 0.12)
	_loop("birds", at, 60.0, 0.15)
	# The tune, with a step back to half for four seconds under the fanfare at 30 seconds.
	var fan_at: float = park_start + 30.0
	_notes.append("%6.1f s  THE WIN. The fanfare, two cheers. The tune drops to half and climbs back over 4 s." % fan_at)
	_loop_ducked("ribbon_waltz", park_start, 60.0, 0.6, fan_at, 4.0)
	_put("fanfare_big", fan_at, 0.8, 1.0)
	_put("cheer", fan_at + 0.9, 0.55, 1.0)
	_put("cheer", fan_at + 1.9, 0.4, 1.12)
	_notes.append("%6.1f s  A rider scream on a drop." % (park_start + 15.0))
	_put("scream", park_start + 15.0, 0.45, 1.0)
	_put("scream_group", park_start + 45.0, 0.45, 1.0)
	_notes.append("%6.1f s  A group scream." % (park_start + 45.0))
	var used: PackedFloat32Array = _mix.slice(0, mini(int((park_start + 61.0) * RATE), _mix.size()))
	var peak: float = Synth.peak(used)
	if peak > 0.001:
		var k: float = 0.85 / peak
		for i: int in used.size():
			used[i] *= k
	Synth.save_wav_file(used, RATE, dir.path_join("tour.wav"))
	_notes.append("file length %.1f s" % (float(used.size()) / RATE))
	var f: FileAccess = FileAccess.open(dir.path_join("tour.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_notes) + "\n")
		f.close()
	print("\n".join(_notes))
	quit(0)


## The raw samples of a sound as the park plays it, at its own rate.
func _samples_of(name: String) -> PackedFloat32Array:
	if _cache.has(name):
		return _cache[name]
	var buf: PackedFloat32Array
	var rate: int = SoundBank.RATE
	if FamilySounds.NAMES.has(name):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 24601 + int(abs(name.hash())) % 100000
		buf = SoundBank._halve(FamilySounds.make(name, rng))
		rate = SoundBank.RATE / 2
	else:
		_bank.retain = true
		_bank._build_effect(name)
		var wav: AudioStreamWAV = _bank.streams.get(name)
		if wav == null:
			push_error("tour: no sound " + name)
			buf = PackedFloat32Array([0.0])
		else:
			buf = Synth.from_wav(wav)
			rate = wav.mix_rate
	_cache[name] = buf
	_rates[name] = rate
	return buf


func _put(name: String, at_s: float, gain: float, pitch: float) -> void:
	_add(name, at_s, gain, pitch, 0.0, 1.0, 0.0)


## A loop repeated to fill a span.
func _loop(name: String, at_s: float, span: float, gain: float) -> void:
	_add(name, at_s, gain, 1.0, span, 1.0, 0.0)


func _loop_ducked(name: String, at_s: float, span: float, gain: float, duck_at: float, duck_s: float) -> void:
	_add(name, at_s, gain, 1.0, span, 0.5, duck_at, duck_s)


func _add(name: String, at_s: float, gain: float, pitch: float, span: float, duck_to: float, duck_at: float, duck_s: float = 4.0) -> void:
	var src: PackedFloat32Array = _samples_of(name)
	var rate: int = _rates[name]
	var step: float = pitch * float(rate) / float(RATE)
	var total: int = int(span * RATE) if span > 0.0 else int(float(src.size()) / step)
	var start: int = int(at_s * RATE)
	for i: int in total:
		if start + i >= _mix.size():
			break
		var pos: float = float(i) * step
		var j: int = int(pos) % src.size()
		var fr: float = pos - floorf(pos)
		var v: float = lerpf(src[j], src[(j + 1) % src.size()], fr) * gain
		if span > 0.0 and duck_at > 0.0:
			var t: float = float(i) / RATE + at_s - duck_at
			if t >= 0.0:
				var duck: float = clampf(1.0 - t / duck_s, 0.0, 1.0)
				v *= 1.0 - (1.0 - duck_to) * duck
		if span > 0.0:
			v *= minf(1.0, float(i) / float(RATE) * 2.0)
		_mix[start + i] += v
