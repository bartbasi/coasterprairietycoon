# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideMusic
extends RefCounted
## The six ride tunes (FEATURES F3). Each is a short loop of 30 to 40 seconds made from written notes when it is
## asked for: a melody, a chord for each bar and a style that turns the chords into a bass and a beat. They are
## made at 6000 Hz, so a tune is about half a megabyte. The melodies are our own.
## Ride.music is -1 for none, else 0 to 5, the index here.

const RATE: int = 6000
const NAMES: PackedStringArray = ["Carnival March", "Sunny Waltz", "Mystery Shuffle", "Star Drift", "Sea Shanty Jig", "Sugar Polka"]
const MALL: float = 0.1
const PEAK: float = 0.8
const TAIL_S: float = 1.0

enum Voice { BRASS, CLAR, VIBE, BLIP, FIDDLE, MARIMBA, TUBA, PLUCK, PAD, SUB, SNARE, HAT }
enum Style { MARCH, WALTZ, SHUFFLE, DRIFT, JIG, POLKA }

## Each tune: bpm (beats a minute, a beat is the unit the bars are counted in), per_bar (beats in a bar),
## style, melody (one string for each bar of notes "Name:beats", "-" is a rest), chords (one for each bar), and
## form: [first bar, end bar, semitones up] for each part played in turn.
const DATA: Array[Dictionary] = [
	{
		"bpm": 112.0, "per_bar": 4, "style": Style.MARCH, "voice": Voice.BRASS,
		"chords": "Eb Eb Ab Bb Eb Cm Fm Bb Ab Ab Eb Eb Bb Bb Eb Eb",
		"melody": [
			"G4:.75 G4:.25 Bb4:1 G4:.75 G4:.25 Eb5:1", "D5:.5 C5:.5 Bb4:1 Ab4:2", "Ab4:.75 Ab4:.25 C5:1 Ab4:.75 Ab4:.25 F5:1", "Eb5:.5 D5:.5 Bb4:1 F4:2",
			"G4:.75 G4:.25 Bb4:1 Eb5:1 G5:1", "F5:1 Eb5:.5 C5:.5 Ab4:2", "Bb4:1 C5:.5 D5:.5 Eb5:1 D5:1", "Eb5:3 -:1",
			"Ab5:.5 G5:.5 F5:.5 G5:.5 Ab5:1 C6:1", "Bb5:2 G5:1 Eb5:1", "F5:.5 Eb5:.5 D5:.5 Eb5:.5 F5:1 Ab5:1", "G5:2 Eb5:1 -:1",
			"Ab5:.5 G5:.5 F5:.5 G5:.5 Ab5:1 C6:1", "D6:1 C6:1 Bb5:1 Ab5:1", "G5:.75 F5:.25 Eb5:1 D5:1 Bb4:1", "Eb5:2 Bb4:1 -:1",
		],
		"form": [[0, 16, 0]],
	},
	{
		"bpm": 120.0, "per_bar": 3, "style": Style.WALTZ, "voice": Voice.CLAR,
		"chords": "G G D D C G Am G Em Em Am D C D G D",
		"melody": [
			"D5:1.5 B4:.5 G4:1", "A4:1.5 F#4:.5 D4:1", "B4:1 D5:1 G5:1", "F#5:2 -:1",
			"E5:1.5 C5:.5 A4:1", "D5:1.5 B4:.5 G4:1", "C5:1 E5:1 A4:1", "G4:3",
			"B4:1 E5:1 G5:1", "F#5:1.5 E5:.5 D5:1", "C5:1 E5:1 A5:1", "G5:2 -:1",
			"B5:1.5 A5:.5 G5:1", "F#5:1 E5:1 D5:1", "E5:1.5 D5:.5 B4:1", "A4:2 D5:1",
		],
		"form": [[0, 8, 0], [8, 16, 0], [0, 8, 12]],
	},
	{
		"bpm": 104.0, "per_bar": 4, "style": Style.SHUFFLE, "voice": Voice.VIBE,
		"chords": "Dm A Dm A Bb Gm A Dm Bb Bb A A Gm Gm A Dm",
		"melody": [
			"D4:.5 F4:.5 A4:1 G4:.5 F4:.5 E4:1", "F4:1 E4:.5 D4:.5 C#4:1 -:1", "D4:.5 F4:.5 A4:1 C5:.5 Bb4:.5 A4:1", "G4:2 F4:1 E4:1",
			"Bb4:.5 A4:.5 G4:1 F4:.5 G4:.5 A4:1", "D5:1.5 C5:.5 Bb4:2", "A4:.5 G4:.5 F4:.5 E4:.5 D4:2", "D4:3 -:1",
			"F5:1 E5:.5 D5:.5 C5:1 Bb4:1", "A4:2 -:1 C5:1", "E5:.5 D5:.5 C#5:1 E5:1 A5:1", "G5:2 F5:1 E5:1",
			"D5:.5 Bb4:.5 G4:1 Bb4:.5 D5:.5 G5:1", "F5:1.5 D5:.5 Bb4:2", "A4:.5 C#5:.5 E5:1 G5:.5 E5:.5 C#5:1", "D5:3 -:1",
		],
		"form": [[0, 16, 0]],
	},
	{
		"bpm": 104.0, "per_bar": 4, "style": Style.DRIFT, "voice": Voice.BLIP,
		"chords": "Em Em C C D D Em Em Am Am C D Em Em D Em",
		"melody": [
			"B4:2 E5:1 G5:1", "F#5:3 -:1", "E5:1 G5:1 C6:2", "B5:2 G5:2",
			"A5:1 F#5:1 D5:2", "F#5:2 A5:1 D6:1", "B5:1.5 G5:.5 E5:2", "B4:4",
			"C5:1 E5:1 A5:2", "G5:3 E5:1", "E5:1 G5:1 C6:1 B5:1", "A5:2 F#5:2",
			"G5:1 B5:1 E6:2", "D6:2 A5:2", "B5:1 A5:1 G5:1 F#5:1", "E5:4",
		],
		"form": [[0, 16, 0]],
	},
	{
		"bpm": 330.0, "per_bar": 6, "style": Style.JIG, "voice": Voice.FIDDLE,
		"chords": "Am Dm C G Am F E Am Am Dm C G Am F E Am",
		"melody": [
			"A4:1 C5:1 E5:1 A5:2 E5:1", "D5:1 F5:1 A5:1 F5:2 D5:1", "C5:1 E5:1 G5:1 E5:2 C5:1", "B4:1 D5:1 G5:1 D5:3",
			"A4:1 C5:1 E5:1 A5:2 E5:1", "G5:1 F5:1 E5:1 D5:2 C5:1", "B4:1 C5:1 D5:1 E5:1 D5:1 B4:1", "A4:5 -:1",
			"E5:2 E5:1 A5:2 G5:1", "F5:2 F5:1 A5:2 F5:1", "E5:2 G5:1 C6:2 G5:1", "D5:1 B4:1 G4:1 D5:3",
			"E5:2 E5:1 A5:2 B5:1", "C6:2 B5:1 A5:2 F5:1", "E5:1 F5:1 E5:1 D5:1 C5:1 B4:1", "A4:5 -:1",
		],
		"form": [[0, 16, 0], [0, 16, 12]],
	},
	{
		"bpm": 126.0, "per_bar": 2, "style": Style.POLKA, "voice": Voice.MARIMBA,
		"chords": "Bb Bb F F Eb Bb F Bb Gm F Eb F Bb Gm F Bb",
		"melody": [
			"F5:.5 D5:.5 Bb4:.5 D5:.5", "F5:1 Bb5:1", "A5:.5 F5:.5 C5:.5 F5:.5", "A5:1 C6:1",
			"Bb5:.5 G5:.5 Eb5:.5 G5:.5", "Bb5:.5 C6:.5 D6:1", "C6:.5 A5:.5 F5:.5 A5:.5", "Bb5:1.5 -:.5",
			"D6:.5 D6:.5 C6:.5 Bb5:.5", "A5:1 F5:1", "G5:.5 G5:.5 A5:.5 Bb5:.5", "C6:1 -:1",
			"D6:.5 Eb6:.5 D6:.5 C6:.5", "Bb5:.5 A5:.5 G5:1", "F5:.5 G5:.5 A5:.5 C6:.5", "Bb5:1 Bb4:1",
		],
		"form": [[0, 16, 0], [0, 16, 12]],
	},
]


static func count() -> int:
	return DATA.size()


## The name of a sound in the bank for a tune index.
static func sound_name(index: int) -> String:
	return "ride_music_%d" % index


## The tune index for a sound name, or -1.
static func index_of(sound: String) -> int:
	if not sound.begins_with("ride_music_"):
		return -1
	var n: int = int(sound.substr(11))
	return n if n >= 0 and n < DATA.size() else -1


## Every tune's sound name.
static func sound_names() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for i: int in DATA.size():
		out.append(sound_name(i))
	return out


## How many beats one pass of a bar string takes.
static func bar_beats(bar: String) -> float:
	var total: float = 0.0
	for token: String in bar.split(" ", false):
		total += float(token.get_slice(":", 1))
	return total


## Length of a tune in seconds, without the tail.
static func length_s(index: int) -> float:
	var d: Dictionary = DATA[index]
	var bars: int = 0
	for part: Array in d["form"]:
		bars += int(part[1]) - int(part[0])
	return float(bars * int(d["per_bar"])) * 60.0 / float(d["bpm"])


static func midi(name: String) -> int:
	var letters: Dictionary[String, int] = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
	var pitch: int = letters[name.substr(0, 1)]
	var at: int = 1
	if name.substr(at, 1) == "#":
		pitch += 1
		at += 1
	elif name.substr(at, 1) == "b":
		pitch -= 1
		at += 1
	return 12 * (int(name.substr(at)) + 1) + pitch


static func hz(note: int) -> float:
	return 440.0 * pow(2.0, float(note - 69) / 12.0)


## The loop of a tune: mono samples at RATE, loudness set as the park tunes are, joined without a click.
static func make(index: int) -> PackedFloat32Array:
	var d: Dictionary = DATA[index]
	var style: int = d["style"]
	var per_bar: int = d["per_bar"]
	var beat_s: float = 60.0 / float(d["bpm"])
	var chords: PackedStringArray = String(d["chords"]).split(" ", false)
	var melody: Array = d["melody"]
	var total_s: float = length_s(index)
	var size: int = int((total_s + TAIL_S) * RATE)
	var mel: PackedFloat32Array = PackedFloat32Array()
	mel.resize(size)
	var bass: PackedFloat32Array = PackedFloat32Array()
	bass.resize(size)
	var pad: PackedFloat32Array = PackedFloat32Array()
	pad.resize(size)
	var beat_at: float = 0.0
	for part: Array in d["form"]:
		var shift: int = int(part[2])
		for bar: int in range(int(part[0]), int(part[1])):
			var start: float = beat_at * beat_s
			_melody_bar(mel, String(melody[bar]), start, beat_s, int(d["voice"]), shift, style == Style.SHUFFLE)
			_backing(bass, pad, String(chords[bar]), start, beat_s, per_bar, style, shift)
			beat_at += float(per_bar)
	if style == Style.DRIFT:
		mel = _echo(mel, 0.375 * 1.0, 0.45)
		pad = Synth.lowpass(pad, 650.0, RATE)
	elif style == Style.JIG:
		var body: PackedFloat32Array = Synth.resonator(mel, 1250.0, 2.2, RATE)
		for i: int in size:
			mel[i] = mel[i] * 0.7 + body[i] * 0.9
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(size)
	var m_gain: float = 0.9 if style != Style.DRIFT else 0.7
	for i: int in size:
		out[i] = mel[i] * m_gain + bass[i] + pad[i] * 0.6
	# What rings past the end is laid over the start, so the loop joins without a gap or a click.
	var loop_n: int = int(total_s * RATE)
	for i: int in range(loop_n, size):
		out[i - loop_n] += out[i]
	out.resize(loop_n)
	out = Synth.lowpass(out, 2600.0, RATE)
	Synth.remove_dc(out)
	Synth.match_gated(out, RATE, MALL, PEAK)
	return out


static func _melody_bar(buf: PackedFloat32Array, bar: String, start: float, beat_s: float, voice: int, shift: int, swing: bool) -> void:
	var at: float = 0.0
	for token: String in bar.split(" ", false):
		var name: String = token.get_slice(":", 0)
		var beats: float = float(token.get_slice(":", 1))
		if name != "-":
			var onset: float = at
			if swing and absf((at - floorf(at)) - 0.5) < 0.01:
				onset += 0.1667
			var note: int = midi(name) + shift
			var len_s: float = beats * beat_s
			_note(buf, start + onset * beat_s, hz(note), len_s, voice, 0.5)
		at += beats


## Bass, chords and drums for one bar, by style.
static func _backing(bass: PackedFloat32Array, pad: PackedFloat32Array, chord: String, start: float, beat_s: float, per_bar: int, style: int, _shift: int) -> void:
	var minor: bool = chord.ends_with("m")
	var root_name: String = chord.substr(0, chord.length() - 1) if minor else chord
	var root: int = midi(root_name + "2")
	while root < 36:
		root += 12
	var third: int = 3 if minor else 4
	var tri: Array[int] = [root + 12, root + 12 + third, root + 19]
	match style:
		Style.MARCH:
			for b: int in per_bar:
				if b % 2 == 0:
					_note(bass, start + float(b) * beat_s, hz(root), beat_s * 0.55, Voice.TUBA, 0.9)
				else:
					for n: int in tri:
						_note(bass, start + float(b) * beat_s, hz(n + 12), beat_s * 0.3, Voice.BRASS, 0.2)
					_note(bass, start + float(b) * beat_s, 0.0, 0.05, Voice.SNARE, 0.45)
		Style.WALTZ:
			_note(bass, start, hz(root), beat_s * 0.9, Voice.PLUCK, 0.9)
			for b: int in range(1, per_bar):
				for n: int in tri:
					_note(bass, start + float(b) * beat_s, hz(n + 12), beat_s * 0.35, Voice.PLUCK, 0.22)
		Style.SHUFFLE:
			var walk: Array[int] = [root, root + 7, root + 12, root + 7]
			for b: int in per_bar:
				_note(bass, start + float(b) * beat_s, hz(walk[b % 4]), beat_s * 0.8, Voice.PLUCK, 0.8)
				_note(bass, start + (float(b) + 0.667) * beat_s, 0.0, 0.03, Voice.HAT, 0.25)
		Style.DRIFT:
			for n: int in tri:
				_note(pad, start, hz(n), beat_s * float(per_bar), Voice.PAD, 0.35)
			_note(bass, start, hz(root - 12), beat_s * float(per_bar), Voice.SUB, 0.6)
		Style.JIG:
			_note(bass, start, hz(root), beat_s * 2.0, Voice.PLUCK, 0.8)
			for b: int in [3, 5]:
				for n: int in tri:
					_note(bass, start + float(b) * beat_s, hz(n), beat_s * 0.8, Voice.PLUCK, 0.2)
		Style.POLKA:
			_note(bass, start, hz(root), beat_s * 0.45, Voice.PLUCK, 0.9)
			for n: int in tri:
				_note(bass, start + beat_s, hz(n), beat_s * 0.3, Voice.PLUCK, 0.22)
			_note(bass, start + beat_s * 0.5, 0.0, 0.03, Voice.HAT, 0.2)
			_note(bass, start + beat_s * 1.5, 0.0, 0.03, Voice.HAT, 0.2)


## One note of a voice, added into buf. Noise voices (a snare, a hat) ignore the pitch.
static func _note(buf: PackedFloat32Array, at_s: float, pitch: float, len_s: float, voice: int, gain: float) -> void:
	var s0: int = int(at_s * RATE)
	var tail: float = 0.0
	if voice == Voice.VIBE or voice == Voice.MARIMBA or voice == Voice.PLUCK or voice == Voice.BLIP:
		tail = 0.6
	elif voice == Voice.SNARE or voice == Voice.HAT:
		tail = 0.0
	var n: int = mini(int((len_s + tail) * RATE), buf.size() - s0)
	if n <= 2 or s0 < 0:
		return
	var noise_state: int = s0 * 7 + voice
	var phase: float = 0.0
	var phase2: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var left: float = len_s + tail - t
		var s: float = 0.0
		var env: float = 1.0
		match voice:
			Voice.BRASS, Voice.TUBA:
				var p: float = TAU * pitch * t
				s = sin(p) + 0.5 * sin(2.0 * p) + 0.3 * sin(3.0 * p) + 0.12 * sin(4.0 * p)
				env = minf(1.0, t / 0.03) * minf(1.0, maxf(len_s - t, 0.0) / 0.05 + 0.0) * exp(-t * 1.2)
			Voice.CLAR:
				var p2: float = TAU * pitch * t + 0.01 * sin(TAU * 5.0 * t)
				s = sin(p2) + 0.33 * sin(3.0 * p2) + 0.14 * sin(5.0 * p2)
				env = minf(1.0, t / 0.06) * minf(1.0, maxf(len_s - t, 0.0) / 0.09)
			Voice.VIBE:
				s = sin(TAU * pitch * t) + 0.4 * sin(TAU * pitch * 4.0 * t) * exp(-t / 0.12)
				env = minf(1.0, t / 0.004) * exp(-t / 0.55)
			Voice.BLIP:
				s = sin(TAU * pitch * t) + 0.2 * sin(TAU * pitch * 2.0 * t)
				env = minf(1.0, t / 0.01) * exp(-t / 0.45)
			Voice.FIDDLE:
				phase = fposmod(phase + pitch * (1.0 + 0.006 * sin(TAU * 5.5 * t) * minf(1.0, t / 0.15)) / float(RATE), 1.0)
				s = phase * 2.0 - 1.0
				env = minf(1.0, t / 0.04) * minf(1.0, maxf(len_s - t, 0.0) / 0.05)
			Voice.MARIMBA:
				s = sin(TAU * pitch * t) + 0.45 * sin(TAU * pitch * 4.0 * t) * exp(-t / 0.04)
				env = minf(1.0, t / 0.003) * exp(-t / 0.16)
			Voice.PLUCK:
				var p3: float = TAU * pitch * t
				s = sin(p3) + 0.3 * sin(3.0 * p3) * exp(-t / 0.05)
				env = minf(1.0, t / 0.004) * exp(-t / 0.2)
			Voice.PAD:
				phase = fposmod(phase + pitch / float(RATE), 1.0)
				phase2 = fposmod(phase2 + pitch * 1.006 / float(RATE), 1.0)
				s = (phase + phase2) - 1.0
				env = sin(PI * clampf(t / len_s, 0.0, 1.0))
			Voice.SUB:
				s = sin(TAU * pitch * t)
				env = sqrt(sin(PI * clampf(t / len_s, 0.0, 1.0)))
			Voice.SNARE:
				noise_state = (noise_state * 1103515245 + 12345) & 0x7fffffff
				s = float(noise_state % 2000) / 1000.0 - 1.0
				env = exp(-t / 0.02)
			Voice.HAT:
				noise_state = (noise_state * 1103515245 + 12345) & 0x7fffffff
				s = float(noise_state % 2000) / 1000.0 - 1.0
				env = exp(-t / 0.008)
		env *= minf(1.0, left / 0.01)
		buf[s0 + i] += s * env * gain


## Adds a repeat of the buffer a little later and quieter, twice.
static func _echo(buf: PackedFloat32Array, delay_s: float, level: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = buf.duplicate()
	var d1: int = int(delay_s * RATE)
	for i: int in range(d1, out.size()):
		out[i] += buf[i - d1] * level
	for i: int in range(2 * d1, out.size()):
		out[i] += buf[i - 2 * d1] * level * level
	return out
