# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Writes one listening file of the party, building and night sounds, mixed offline at the gains the
## director uses, and a text file that says what comes at which second. No audio device is used.
##   bash scripts/cpu.sh 300 --path . --script res://tests/audio/make_party.gd -- out=<folder>

const RATE: int = 22050

var _mix: PackedFloat32Array = PackedFloat32Array()
var _notes: PackedStringArray = PackedStringArray()
var _bank: SoundBank = SoundBank.new()


func _initialize() -> void:
	var dir: String = OS.get_environment("TEMP").path_join("coaster_party")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(dir)
	_mix.resize(RATE * 62)
	_bank.keep_samples = true
	var cursor: float = 0.5
	_say(cursor, "THE WIN. Fanfare, then the crowd cheers twice. The park music would step back for four seconds.")
	_put("fanfare_big", cursor, 0.8, 1.0)
	_put("cheer", cursor + 0.9, 0.55, 1.0)
	_put("cheer", cursor + 1.9, 0.4, 1.12)
	cursor += 6.0
	_say(cursor, "A SMALL FIRST. First ride open, first test passed, first queue joined.")
	_put("fanfare_small", cursor, 0.8, 1.0)
	cursor += 3.0
	_say(cursor, "LOSING. Two gentle notes.")
	_put("lose", cursor, 0.8, 1.0)
	cursor += 3.5
	_say(cursor, "A ROW OF EIGHT WALLS. One tone per piece, rising, quick.")
	_row(cursor, 8)
	cursor += 3.0
	_say(cursor, "A SHORTER ROW OF FIVE, WITH A PAUSE BEFORE IT SO IT STARTS LOW AGAIN.")
	_row(cursor, 5)
	cursor += 3.0
	_say(cursor, "A ROOF.")
	_put("roof_set", cursor, 0.7, 1.0)
	cursor += 2.0
	_say(cursor, "A DOOR.")
	_put("door_knock", cursor, 0.8, 1.0)
	cursor += 2.0
	_say(cursor, "PAINTING TREES. Five in a drag.")
	for i: int in 5:
		_put("paint_pop", cursor + 0.12 * float(i), 0.8, [1.0, 1.08, 0.97, 1.04, 0.95][i])
	cursor += 2.5
	_say(cursor, "SWAPPING A PATH LOOK.")
	_put("swap_click", cursor, 0.8, 1.0)
	cursor += 2.0
	_say(cursor, "PAINTING GROUND.")
	_put("paint_pop", cursor, 0.7, 0.8)
	cursor += 2.0
	_say(cursor, "UNDO.")
	_put("undo_back", cursor, 0.8, 1.0)
	cursor += 2.0
	_say(cursor, "A SOFT REFUSAL.")
	_put("soft_no", cursor, 0.8, 1.0)
	cursor += 2.5
	_say(cursor, "THE NIGHT BED. Very low air that breathes. An owl calls at 5 seconds in.")
	var bed: PackedFloat32Array = _make("night_air")
	var bed_end: int = mini(int((cursor + 12.0) * RATE), _mix.size())
	var bi: int = 0
	for i: int in range(int(cursor * RATE), bed_end):
		_mix[i] += bed[bi % bed.size()] * 0.22 * minf(1.0, float(i - int(cursor * RATE)) / float(RATE))
		bi += 1
	_put("owl", cursor + 5.0, 0.25, 1.0)
	cursor += 12.0
	var used: PackedFloat32Array = _mix.slice(0, mini(int((cursor + 0.5) * RATE), _mix.size()))
	var peak: float = Synth.peak(used)
	if peak > 0.001:
		var k: float = 0.7 / peak
		for i: int in used.size():
			used[i] *= k
	Synth.save_wav_file(used, RATE, dir.path_join("new_sounds.wav"))
	var f: FileAccess = FileAccess.open(dir.path_join("new_sounds.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_notes) + "\n")
		f.close()
	print("\n".join(_notes))
	quit(0)


func _say(at: float, line: String) -> void:
	_notes.append("%5.1f s  %s" % [at, line])


func _make(name: String) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 24601 + int(abs(name.hash())) % 100000
	if FairSounds.names().has(name):
		return FairSounds.make(name, rng)
	if SoundRecipes.names().has(name):
		return SoundRecipes.make(name, rng)
	_bank._build_effect(name)
	return _bank.samples[name]


## Puts a sound into the mix at a time, a gain and a pitch (a plain resample, as the player does).
func _put(name: String, at_s: float, gain: float, pitch: float) -> void:
	var src: PackedFloat32Array = _make(name)
	var start: int = int(at_s * RATE)
	var n: int = int(float(src.size()) / pitch)
	for i: int in n:
		if start + i >= _mix.size():
			break
		var pos: float = float(i) * pitch
		var j: int = int(pos)
		var fr: float = pos - float(j)
		var a: float = src[j]
		var b: float = src[mini(j + 1, src.size() - 1)]
		_mix[start + i] += lerpf(a, b, fr) * gain


func _row(at_s: float, count: int) -> void:
	var ratios: Array[float] = AudioDirector.PIECE_RATIOS
	for i: int in count:
		_put("piece", at_s + float(i) * AudioDirector.PIECE_GAP_S, 0.8, ratios[mini(i, ratios.size() - 1)])
