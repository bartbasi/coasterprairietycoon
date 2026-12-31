# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Tunes
extends RefCounted
## Four original tunes written as note text, and a builder that turns one into
## a sample buffer in small steps. Note text: "E4:1" is a note and its length in
## beats, "-:1" is a rest. One chord per bar names the bass and the chord tones.

const RATE: int = 16000
const TAIL_S: float = 1.6

const DATA: Dictionary = {
	"gate_morning": {
		"voice": "box", "bpm": 96.0, "beats": 4, "repeat": 2, "rate": 12000,
		"chords": ["C", "C", "F", "C", "G", "C", "F", "G", "Am", "Em", "F", "C", "Dm", "G", "C", "C"],
		"melody": [
			"E4:1 G4:1 C5:2", "B4:1 G4:1 E4:2", "A4:1 C5:1 A4:1 F4:1", "G4:2 E4:1 C4:1",
			"D4:1 G4:1 B4:1 D5:1", "C5:2 G4:2", "A4:1 G4:1 F4:1 A4:1", "G4:3 -:1",
			"C5:1.5 B4:0.5 A4:1 E4:1", "G4:1 B4:1 E5:2", "A4:1 C5:1 F5:2", "E5:1 D5:1 C5:2",
			"D5:1 F5:1 A4:1 D5:1", "B4:1 D5:1 G5:2", "E5:1 C5:1 G4:1 E4:1", "C4:3 -:1",
		],
	},
	"ribbon_waltz": {
		"voice": "box", "bpm": 108.0, "beats": 3, "repeat": 2, "rate": 12000,
		"chords": ["G", "G", "D", "G", "C", "G", "D", "G", "Em", "Bm", "C", "G", "Am", "D", "G", "G"],
		"melody": [
			"B4:2 D5:1", "G5:1.5 F#5:0.5 D5:1", "A4:1 D5:1 F#5:1", "G5:3",
			"E5:2 G5:1", "D5:1 B4:1 G4:1", "A4:1 F#4:1 A4:1", "G4:3",
			"E5:1.5 D5:0.5 B4:1", "D5:2 F#5:1", "G5:1 E5:1 C5:1", "B4:2 D5:1",
			"C5:1 E5:1 A5:1", "F#5:1 A5:1 D5:1", "B4:1 D5:1 G5:1", "G4:3",
		],
	},
	"lantern_hour": {
		"voice": "box", "bpm": 78.0, "beats": 4, "repeat": 2, "rate": 12000,
		"chords": ["F", "Dm", "Bb", "C", "F", "Am", "Bb", "C", "Dm", "Bb", "C", "F"],
		"melody": [
			"A4:2 C5:2", "D5:3 C5:1", "Bb4:2 D5:1 F5:1", "E5:2 C5:2",
			"A4:1 C5:1 F5:2", "E5:2 C5:1 A4:1", "D5:1 F5:1 Bb4:2", "C5:3 -:1",
			"D5:2 F5:2", "D5:1 Bb4:1 G4:2", "G4:1 C5:1 E5:2", "A4:4",
		],
	},
	"harvest_road": {
		"voice": "box", "bpm": 112.0, "beats": 4, "repeat": 2, "rate": 12000,
		"chords": ["G", "G", "C", "D", "G", "Em", "C", "D", "Em", "D", "C", "G", "Am", "D", "G", "G"],
		"melody": [
			"D5:1 B4:0.5 D5:0.5 G5:2", "F#5:1 D5:1 B4:1 G4:1", "E5:1.5 G5:0.5 E5:1 C5:1", "D5:2 A4:1 F#4:1",
			"G4:1 B4:1 D5:1 G5:1", "E5:1 G5:1 B5:1 G5:1", "C5:1 E5:1 G5:1 E5:1", "F#5:2 D5:1 -:1",
			"B4:1 E5:1 G5:1 E5:1", "A4:1 D5:1 F#5:2", "G5:1 E5:1 C5:1 E5:1", "D5:1 B4:1 G4:2",
			"C5:1 E5:1 A5:2", "A5:1 F#5:1 D5:1 A4:1", "B4:1 D5:1 G5:1 B5:1", "G5:3 -:1",
		],
	},
	"dusk_lights": {
		"voice": "box", "bpm": 66.0, "beats": 4, "repeat": 2, "rate": 12000,
		"chords": ["Am", "F", "C", "G", "Am", "F", "Dm", "Am", "F", "C", "E", "Am"],
		"melody": [
			"E5:2 C5:1 D5:1", "C5:1.5 A4:0.5 F4:2", "G4:1 C5:1 E5:2", "D5:2 B4:1 G4:1",
			"A4:1 C5:1 E5:1 A5:1", "A5:2 F5:1 C5:1", "D5:1 F5:1 A5:1 F5:1", "E5:3 -:1",
			"F5:1.5 E5:0.5 C5:2", "E5:1 G5:1 E5:1 C5:1", "B4:1 E5:1 G#4:1 B4:1", "A4:4",
		],
	},
	"starlit_path": {
		"voice": "box", "bpm": 84.0, "beats": 3, "repeat": 2, "rate": 12000,
		"chords": ["Dm", "Dm", "Bb", "F", "Gm", "Dm", "A", "Dm", "Bb", "F", "C", "F", "Gm", "A", "Dm", "Dm"],
		"melody": [
			"A4:1 D5:1 F5:1", "E5:2 D5:1", "D5:1 F5:1 Bb5:1", "A5:2 F5:1",
			"G5:1 Bb4:1 D5:1", "F5:1 A4:1 D5:1", "C#5:1 E5:1 A5:1", "D5:3",
			"Bb4:1 D5:1 F5:1", "F5:1 C5:1 A4:1", "G4:1 C5:1 E5:1", "F5:2 A4:1",
			"Bb4:1 D5:1 G5:1", "E5:1 A4:1 C#5:1", "D5:1 F5:1 A5:1", "D5:2 -:1",
		],
	},
	"frost_garden": {
		"voice": "bell", "bpm": 100.0, "beats": 4, "repeat": 2, "rate": 12000,
		"chords": ["Em", "C", "G", "D", "Em", "C", "Am", "Em", "C", "G", "D", "Em"],
		"melody": [
			"B5:1 G5:1 E5:2", "E5:1 G5:1 C6:2", "B5:1.5 G5:0.5 D5:2", "F#5:1 A5:1 D6:2",
			"G5:1 B5:1 E6:2", "C6:1 G5:1 E5:1 G5:1", "A5:1 C6:1 E6:1 C6:1", "B5:3 -:1",
			"G5:1 E5:1 C5:1 E5:1", "D5:1 G5:1 B5:2", "A5:1 F#5:1 D5:1 F#5:1", "E5:3 -:1",
		],
	},
	"market_square": {
		"voice": "box", "bpm": 120.0, "beats": 4, "repeat": 2, "rate": 12000,
		"chords": ["D", "D", "A", "D", "G", "D", "A", "D", "Bm", "F#m", "G", "D", "Em", "A", "D", "D"],
		"melody": [
			"F#4:0.5 A4:0.5 D5:1 C#5:0.5 D5:0.5 F#5:1", "E5:1 D5:1 A4:2", "C#5:1 E5:1 A5:1 G#5:0.5 A5:0.5", "F#5:2 D5:1 -:1",
			"G4:0.5 B4:0.5 D5:1 B4:0.5 D5:0.5 G5:1", "F#5:1 E5:0.5 D5:0.5 A4:2", "E5:1 C#5:0.5 E5:0.5 A4:1 C#5:1", "D5:3 -:1",
			"D5:1 F#5:1 B5:1 A5:1", "C#5:1 F#5:1 A5:1 F#5:1", "B4:1 D5:1 G5:1.5 F#5:0.5", "E5:1 D5:1 F#5:2",
			"G5:1 E5:1 B4:1 E5:1", "E5:0.5 F#5:0.5 G#5:1 A5:2", "F#5:1 D5:1 A4:1 D5:1", "D5:3 -:1",
		],
	},
	"river_picnic": {
		"voice": "box", "bpm": 88.0, "beats": 4, "repeat": 2, "rate": 12000,
		"chords": ["A", "A", "D", "E", "A", "F#m", "D", "E", "F#m", "D", "A", "E", "D", "E", "A", "A"],
		"melody": [
			"E5:1 C#5:0.5 E5:0.5 A5:2", "G#5:1 E5:1 C#5:2", "D5:1 F#5:1 A5:1 F#5:1", "G#5:2 E5:1 B4:1",
			"C#5:1 E5:1 A5:0.5 G#5:0.5 F#5:1", "F#5:1.5 E5:0.5 C#5:2", "D5:1 A4:1 F#4:1 A4:1", "B4:3 -:1",
			"A4:1 C#5:1 F#5:2", "A5:1 F#5:1 D5:2", "E5:1 A5:1 C#6:2", "B5:1.5 G#5:0.5 E5:2",
			"F#5:1 A5:1 D6:1 A5:1", "G#5:1 B5:1 E6:2", "C#6:1 A5:1 E5:1 C#5:1", "A4:3 -:1",
		],
	},
	"moonlit_pier": {
		"voice": "box", "bpm": 72.0, "beats": 3, "repeat": 2, "rate": 12000,
		"chords": ["Em", "C", "G", "D", "Em", "C", "Am", "B", "Em", "C", "B", "Em"],
		"melody": [
			"B4:1 E5:1 G5:1", "E5:2 G5:1", "D5:1 G5:1 B5:1", "A5:2 F#5:1",
			"G5:1.5 F#5:0.5 E5:1", "C5:1 E5:1 G5:1", "A5:1 E5:1 C5:1", "D#5:1 F#5:1 B5:1",
			"B5:2 G5:1", "E5:1 C5:1 G4:1", "F#5:1 D#5:1 B4:1", "E5:3",
		],
	},
	"lamplight_walk": {
		"voice": "box", "bpm": 70.0, "beats": 4, "repeat": 2, "rate": 12000,
		"chords": ["Bm", "G", "D", "A", "Bm", "G", "Em", "F#", "Bm", "G", "F#", "Bm"],
		"melody": [
			"F#5:2 D5:1 B4:1", "B4:1 D5:1 G5:2", "F#5:1.5 E5:0.5 D5:2", "C#5:1 E5:1 A5:2",
			"B5:1 A5:1 F#5:1 D5:1", "G5:1 D5:1 B4:2", "E5:1 G5:1 B5:2", "A#5:1 F#5:1 C#5:2",
			"D5:1 F#5:1 B5:1 D6:1", "B5:1 G5:1 D5:2", "C#6:1 A#5:1 F#5:2", "B4:4",
		],
	},
	"carousel_organ": {
		"voice": "organ", "bpm": 132.0, "beats": 3, "repeat": 1,
		"chords": ["C", "C", "G", "C", "F", "C", "G", "C", "C", "F", "C", "G", "F", "G", "C", "C"],
		"melody": [
			"E5:1 G5:1 E5:1", "C5:1 E5:1 G5:1", "D5:1 B4:1 D5:1", "C5:2 -:1",
			"A4:1 C5:1 F5:1", "E5:1 C5:1 G4:1", "B4:1 D5:1 G5:1", "E5:2 -:1",
			"C6:1 G5:1 E5:1", "A5:1 F5:1 C5:1", "G5:1 E5:1 C5:1", "D5:1 F5:1 B4:1",
			"A4:1 C5:1 F5:1", "E5:1 D5:1 B4:1", "C5:1 E5:1 G5:1", "C5:2 -:1",
		],
	},
}

const MUSIC_IDS: PackedStringArray = [
	"gate_morning", "ribbon_waltz", "lantern_hour", "harvest_road", "dusk_lights", "starlit_path", "frost_garden",
	"market_square", "river_picnic", "moonlit_pier", "lamplight_walk",
]

## When each tune is played: [day, night, seasons]. Seasons are 0 winter, 1 spring,
## 2 summer, 3 autumn, as in Weather.season_of. The organ is a ride sound, not here.
const CONTEXT: Dictionary = {
	"gate_morning": [true, false, [0, 1, 2, 3]],
	"ribbon_waltz": [true, true, [0, 1, 2, 3]],
	"lantern_hour": [true, true, [0, 1, 2, 3]],
	"harvest_road": [true, false, [1, 2, 3]],
	"dusk_lights": [false, true, [0, 1, 2, 3]],
	"starlit_path": [false, true, [0, 1, 2, 3]],
	"frost_garden": [true, true, [0]],
	"market_square": [true, false, [1, 2, 3]],
	"river_picnic": [true, false, [0, 1, 2, 3]],
	"moonlit_pier": [false, true, [0, 1, 2, 3]],
	"lamplight_walk": [false, true, [0, 1, 2, 3]],
}

## Sample rate of tunes that do not name one.
const DEFAULT_RATE: int = 16000

## Target loudness of every tune, so none stands out. The peak limit wins if it must.
const TUNE_RMS: float = 0.105
## The loudness of the parts that sound (Synth.gated_rms), the same for every tune.
const TUNE_GATED: float = 0.119
const TUNE_PEAK: float = 0.8

## The order the build thread makes the tunes in: one for the day first, one for the night,
## then the rest. The organ is a ride sound.
const BUILD_ORDER: PackedStringArray = [
	"gate_morning", "carousel_organ", "dusk_lights", "lantern_hour", "ribbon_waltz", "harvest_road", "starlit_path", "frost_garden",
	"market_square", "river_picnic", "moonlit_pier", "lamplight_walk",
]

const _SEMI: Dictionary = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

var _id: String = ""
var _events: Array[Array] = []
var _cursor: int = 0
var _buf: PackedFloat32Array = PackedFloat32Array()
var _cache: Dictionary = {}
var _stage: int = 0
var _echo_at: int = 0
var _wav: AudioStreamWAV
var _organ: bool = false
var _bell: bool = false
var _rate: int = DEFAULT_RATE


## Name of a note like "C#5" or "Bb4" as a midi number, or -1 for a rest.
static func note_midi(text: String) -> int:
	if text == "-" or text.length() < 2:
		return -1
	var semi: int = int(_SEMI.get(text[0], 0))
	var i: int = 1
	if text[i] == "#":
		semi += 1
		i += 1
	elif text[i] == "b":
		semi -= 1
		i += 1
	var octave: int = int(text.substr(i))
	return 12 * (octave + 1) + semi


## Beats in one bar of melody text.
static func bar_beats(bar: String) -> float:
	var total: float = 0.0
	for token: String in bar.split(" ", false):
		total += float(token.get_slice(":", 1))
	return total


## Length of one pass of the tune in seconds.
static func pass_seconds(id: String) -> float:
	var d: Dictionary = DATA[id]
	var bars: int = (d["melody"] as Array).size()
	return float(bars * int(d["beats"])) * 60.0 / float(d["bpm"])


static func total_seconds(id: String) -> float:
	return pass_seconds(id) * float(int((DATA[id] as Dictionary)["repeat"])) + TAIL_S


func _init(id: String) -> void:
	_id = id
	_organ = String((DATA[id] as Dictionary)["voice"]) == "organ"
	_bell = String((DATA[id] as Dictionary)["voice"]) == "bell"
	_rate = int((DATA[id] as Dictionary).get("rate", DEFAULT_RATE))
	_plan()
	_buf.resize(int(total_seconds(id) * _rate))


## Does a share of the work. Returns true when the stream is ready.
func step(max_events: int) -> bool:
	if _stage == 0:
		var stop: int = mini(_cursor + max_events, _events.size())
		while _cursor < stop:
			_mix_event(_events[_cursor])
			_cursor += 1
		if _cursor >= _events.size():
			_stage = 1
	elif _stage == 1:
		if not _organ:
			var end: int = mini(_echo_at + 24000, _buf.size())
			var delay: int = int(0.32 * _rate)
			if _echo_at < delay:
				_echo_at = delay
			for i: int in range(_echo_at, end):
				_buf[i] += _buf[i - delay] * 0.22
			_echo_at = end
			if _echo_at < _buf.size():
				return false
		_stage = 2
	elif _stage == 2:
		if _organ:
			_buf = _loop_ready(_buf)
		if _organ:
			Synth.normalize(_buf, 0.6)
		else:
			Synth.match_gated(_buf, _rate, TUNE_GATED, TUNE_PEAK)
		_wav = Synth.to_wav(_buf, _rate, _organ)
		_stage = 3
	return _stage >= 3


func result() -> AudioStreamWAV:
	return _wav


func samples() -> PackedFloat32Array:
	return Synth.from_wav(_wav)


# The organ loop is one pass with no tail: it ends in a rest, so the join is
# silent. Cut the buffer to exactly one pass.
func _loop_ready(buf: PackedFloat32Array) -> PackedFloat32Array:
	var n: int = int(pass_seconds(_id) * _rate)
	var out: PackedFloat32Array = buf.slice(0, n)
	# Fade the last 20 ms to be sure the join has no step.
	var f: int = int(0.02 * _rate)
	for i: int in f:
		out[n - 1 - i] *= float(i) / float(f)
	return out


# Each event: [start sample, kind, midi, length in samples, gain].
func _plan() -> void:
	var d: Dictionary = DATA[_id]
	var beats: int = int(d["beats"])
	var beat_s: float = 60.0 / float(d["bpm"])
	var chords: Array = d["chords"]
	var melody: Array = d["melody"]
	var repeats: int = int(d["repeat"])
	var pass_s: float = pass_seconds(_id)
	for rep: int in repeats:
		var base: float = pass_s * float(rep)
		for bar: int in melody.size():
			var bar_start: float = base + float(bar * beats) * beat_s
			var beat_pos: float = 0.0
			for token: String in (melody[bar] as String).split(" ", false):
				var midi: int = note_midi(token.get_slice(":", 0))
				var len_b: float = float(token.get_slice(":", 1))
				if midi >= 0:
					var at: int = int((bar_start + beat_pos * beat_s) * _rate)
					var n: int = int(len_b * beat_s * _rate)
					_events.append([at, 0, midi, n, 1.0])
					if rep == 1 and not _organ:
						_events.append([at + int(0.5 * beat_s * _rate), 0, midi + 12, n, 0.3])
				beat_pos += len_b
			_plan_chord(String(chords[bar]), bar_start, beats, beat_s)
	_events.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))


func _plan_chord(chord: String, bar_start: float, beats: int, beat_s: float) -> void:
	var minor: bool = chord.ends_with("m")
	var name: String = chord.trim_suffix("m")
	var root: int = note_midi(name + "2")
	var tones: Array[int] = [root + 12, root + 12 + (3 if minor else 4), root + 12 + 7]
	var at0: int = int(bar_start * _rate)
	_events.append([at0, 1, root, int(beat_s * _rate), 1.0])
	if beats == 3:
		# Oom pah pah.
		for b: int in [1, 2]:
			var at: int = int((bar_start + float(b) * beat_s) * _rate)
			for t: int in tones:
				_events.append([at, 2, t + 12, int(beat_s * 0.9 * _rate), 0.5])
	else:
		_events.append([int((bar_start + 2.0 * beat_s) * _rate), 1, root + 7, int(beat_s * _rate), 0.8])
		for b: int in [0, 2]:
			var at: int = int((bar_start + float(b) * beat_s) * _rate)
			for t: int in tones:
				_events.append([at, 2, t + 12, int(beat_s * 1.8 * _rate), 0.22])


func _mix_event(e: Array) -> void:
	var kind: int = int(e[1])
	var midi: int = int(e[2])
	var n: int = int(e[3])
	var key: int = kind * 100000 + midi * 100 + (n / 400 if (_organ or kind == 2) else 0)
	var note: PackedFloat32Array
	if _cache.has(key):
		note = _cache[key]
	else:
		note = _render(kind, midi, n)
		_cache[key] = note
	var gain: float = float(e[4]) * (0.5 if kind == 0 and not _organ else 0.4)
	if _organ:
		gain = float(e[4]) * 0.3
	Synth.mix_into(_buf, note, int(e[0]), gain)


func _render(kind: int, midi: int, n: int) -> PackedFloat32Array:
	var f: float = Synth.midi_to_hz(float(midi))
	var out: PackedFloat32Array = PackedFloat32Array()
	if _organ:
		return _render_organ(f, n)
	if _bell and kind == 0:
		return _render_bell(f)
	if kind == 0:
		out.resize(int(0.9 * _rate))
		for i: int in out.size():
			var t: float = float(i) / _rate
			var env: float = exp(-t / 0.26) * minf(1.0, t / 0.004)
			var s: float = sin(TAU * f * t) + 0.32 * sin(TAU * 2.0 * f * t) * exp(-t / 0.12)
			if f * 3.0 < _rate * 0.45:
				s += 0.1 * sin(TAU * 3.0 * f * t) * exp(-t / 0.08)
			out[i] = s * env
	elif kind == 1:
		out.resize(int(0.7 * _rate))
		for i: int in out.size():
			var t: float = float(i) / _rate
			var env: float = exp(-t / 0.3) * minf(1.0, t / 0.008)
			out[i] = (sin(TAU * f * t) + 0.25 * sin(TAU * 2.0 * f * t)) * env
	else:
		var len_s: float = float(n) / _rate
		out.resize(int(len_s * _rate) + 400)
		for i: int in out.size():
			var t: float = float(i) / _rate
			var env: float = minf(1.0, t / 0.03) * exp(-t / maxf(len_s * 0.7, 0.1))
			out[i] = sin(TAU * f * t) * env
	return out


func _render_organ(f: float, n: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var hold: int = int(float(n) * 0.9)
	out.resize(hold + 200)
	var rel: int = 200
	for i: int in out.size():
		var t: float = float(i) / _rate
		var env: float = minf(1.0, t / 0.008)
		if i > hold:
			env *= maxf(0.0, 1.0 - float(i - hold) / float(rel))
		var vib: float = 1.0 + 0.004 * sin(TAU * 5.5 * t)
		var s: float = sin(TAU * f * vib * t) + 0.5 * sin(TAU * 2.0 * f * vib * t)
		if f * 4.0 < _rate * 0.45:
			s += 0.3 * sin(TAU * 3.0 * f * vib * t) + 0.2 * sin(TAU * 4.0 * f * vib * t)
		out[i] = s * env
	return out


# A struck bell: a pure tone, a bright partial that dies fast, and a long ring.
func _render_bell(f: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(1.6 * _rate))
	for i: int in out.size():
		var t: float = float(i) / _rate
		var env: float = minf(1.0, t / 0.003)
		var s: float = sin(TAU * f * t) * exp(-t / 0.55)
		s += 0.45 * sin(TAU * f * 2.76 * t) * exp(-t / 0.18)
		s += 0.2 * sin(TAU * f * 5.4 * t) * exp(-t / 0.06) if f * 5.4 < _rate * 0.45 else 0.0
		out[i] = s * env
	return out


## Tunes that fit the time of day and season. night is 0 to 1, season 0 to 3.
static func tunes_for(night: float, season: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var is_night: bool = night >= 0.5
	for id: String in MUSIC_IDS:
		var c: Array = CONTEXT[id]
		if bool(c[1] if is_night else c[0]) and (c[2] as Array).has(season):
			out.append(id)
	return out


## Picks a tune from the list. It skips the last few that played, as many as the
## list allows while keeping at least one choice. recent has the newest last.
static func choose(candidates: PackedStringArray, recent: PackedStringArray, rng: RandomNumberGenerator) -> String:
	if candidates.is_empty():
		return ""
	var skip: int = mini(recent.size(), candidates.size() - 1)
	var fresh: PackedStringArray = PackedStringArray()
	for id: String in candidates:
		var seen: bool = false
		for k: int in skip:
			if recent[recent.size() - 1 - k] == id:
				seen = true
		if not seen:
			fresh.append(id)
	return fresh[rng.randi_range(0, fresh.size() - 1)]
