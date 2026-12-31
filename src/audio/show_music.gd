# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name ShowMusic
extends RefCounted
## Builds one fireworks show track (ShowScores) into a single mono stream.
## The sample rate is 16800 Hz because a beat is then a whole number of
## samples at all five tempos (120, 96, 128, 84 and 140 bpm). Every beat sits
## on its exact sample from 0.0 s, and the stream is exactly the length of the
## show. Build one track only when a show or the editor needs it, on a worker
## thread: step() does a small share of the work, build_until_done() loops it.
## The result is one stream of 16 bit samples. Playing from any position is a
## seek in that stream. Nothing here touches the simulation.

const RATE: int = 16800
## Loudness of the whole track, and the peak that may not be passed.
const TARGET_RMS: float = 0.12
const PEAK_CAP: float = 0.88
## The echo of the melody repeats after this many beats, and how loud it is.
const ECHO_BEATS: float = 0.75
const ECHO_GAIN: float = 0.2
## Peaks above this share of the full scale are bent, never cut.
const KNEE: float = 0.6
const FADE_IN_S: float = 0.004
const FADE_OUT_S: float = 0.08

const I_LEAD: int = 0
const I_REED: int = 1
const I_BELL: int = 2
const I_BASS: int = 3
const I_PAD: int = 4
const I_ARP: int = 5
const I_KICK: int = 6
const I_SNARE: int = 7
const I_HAT: int = 8
const I_CRASH: int = 9
const I_TOM: int = 10
const I_RISER: int = 11
const I_STAB: int = 12

## Instruments whose notes are the drum kit. The tests check their grid.
const DRUMS: PackedInt32Array = [6, 7, 8, 9, 10]

const SEMI: Dictionary = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
const QUALITIES: PackedStringArray = ["", "m", "7", "m7", "maj7", "sus", "dim", "add9"]
const QUALITY_TONES: Array = [[0, 4, 7], [0, 3, 7], [0, 4, 7, 10], [0, 3, 7, 10], [0, 4, 7, 11], [0, 5, 7], [0, 3, 6], [0, 4, 7, 14]]

var _id: String = ""
var _score: Dictionary = {}
var _length: int = 0
var _spb: int = 0
var _beats: int = 4
var _bar_len: int = 0
var _bars: int = 0
var _lead: int = I_LEAD
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Each event: [start sample, instrument, pitch or variant, length in samples, gain].
var _events: Array[Array] = []
var _cursor: int = 0
var _buf: PackedFloat32Array = PackedFloat32Array()
var _cache: Dictionary[int, PackedFloat32Array] = {}
var _stage: int = 0
var _wav: AudioStreamWAV
var _lock: Mutex = Mutex.new()
var _cancel: bool = false
var _done: bool = false
var build_ms: float = 0.0
## When set, a finished track is kept there, and a kept one is read instead of made.
var cache_dir: String = ""

# Set per section while planning.
var _sec_parts: PackedStringArray = PackedStringArray()
var _sec_tr: int = 0
var _sec_g: float = 1.0
var _sec_bars: int = 1
var _bar_at: int = 0


static func ids() -> PackedStringArray:
	return PackedStringArray(ShowScores.SCORES.keys())


static func has_track(id: String) -> bool:
	return ShowScores.SCORES.has(id)


static func length_s(id: String) -> int:
	return int((ShowScores.SCORES[id] as Dictionary)["length_s"])


static func bpm(id: String) -> int:
	return int((ShowScores.SCORES[id] as Dictionary)["bpm"])


## Samples in one beat. A whole number for every track.
static func beat_samples(id: String) -> int:
	return RATE * 60 / bpm(id)


## Name of a chord as [pitch class, quality index]. tr moves the root.
static func parse_chord(chord: String, tr: int) -> Vector2i:
	var pc: int = int(SEMI.get(chord[0], 0))
	var i: int = 1
	if chord.length() > 1 and chord[1] == "#":
		pc += 1
		i = 2
	elif chord.length() > 1 and chord[1] == "b":
		pc -= 1
		i = 2
	var q: int = maxi(0, QUALITIES.find(chord.substr(i)))
	return Vector2i(posmod(pc + tr, 12), q)


## Midi note of a bass root for a pitch class: E1 to G2.
static func bass_root(pc: int) -> int:
	return 36 + pc - (12 if pc > 7 else 0)


## A score of your own may be passed, for tests. It has the same shape as one of ShowScores.SCORES.
func _init(id: String, score: Dictionary = {}) -> void:
	_id = id
	_score = score if not score.is_empty() else ShowScores.SCORES[id]
	_length = int(_score["length_s"])
	_beats = int(_score["beats"])
	_spb = RATE * 60 / int(_score["bpm"])
	_bar_len = _beats * _spb
	_lead = I_REED if String(_score["voice"]) == "reed" else I_LEAD
	_rng.seed = 90210 + int(abs(id.hash())) % 100000
	_plan()
	_buf.resize(_length * RATE)


## Planned events, for tests.
func events() -> Array[Array]:
	return _events


## Bars the score fills. The length must equal bars times the bar length.
func bar_count() -> int:
	return _bars


func bar_length() -> int:
	return _bar_len


func cancel() -> void:
	_lock.lock()
	_cancel = true
	_lock.unlock()


func is_finished() -> bool:
	_lock.lock()
	var d: bool = _done
	_lock.unlock()
	return d


func _is_cancelled() -> bool:
	_lock.lock()
	var c: bool = _cancel
	_lock.unlock()
	return c


## The worker thread body: steps until done or cancelled.
func build_until_done() -> void:
	var t0: int = Time.get_ticks_usec()
	if _take_cached():
		build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		return
	var finished: bool = false
	while not _is_cancelled():
		if step(40):
			finished = true
			break
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	if finished and not cache_dir.is_empty():
		SoundCache.save_sound(cache_dir, "show_" + _id, _wav)
		SoundCache.trim(cache_dir)


## Uses the kept copy of this track, if there is one of the right length.
func _take_cached() -> bool:
	if cache_dir.is_empty():
		return false
	var wav: AudioStreamWAV = SoundCache.load_sound(cache_dir, "show_" + _id)
	if wav == null or wav.mix_rate != RATE or wav.data.size() != _buf.size() * 2:
		return false
	_wav = wav
	_buf = PackedFloat32Array()
	_stage = 3
	_lock.lock()
	_done = true
	_lock.unlock()
	return true


func build_all() -> void:
	var t0: int = Time.get_ticks_usec()
	while not step(400):
		pass
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0


func result() -> AudioStreamWAV:
	return _wav


func samples() -> PackedFloat32Array:
	return Synth.from_wav(_wav)


## Does a share of the work. Returns true when the stream is ready.
func step(max_events: int) -> bool:
	if _stage == 0:
		var stop: int = mini(_cursor + max_events, _events.size())
		while _cursor < stop:
			_mix_event(_events[_cursor])
			_cursor += 1
		if _cursor >= _events.size():
			_stage = 2
	elif _stage == 2:
		_finish()
		_stage = 3
		_lock.lock()
		_done = true
		_lock.unlock()
	return _stage >= 3


func _finish() -> void:
	var n: int = _buf.size()
	var fin: int = int(FADE_IN_S * RATE)
	for i: int in fin:
		_buf[i] *= float(i) / float(fin)
	var fout: int = int(FADE_OUT_S * RATE)
	for i: int in fout:
		_buf[n - 1 - i] *= float(i) / float(fout)
	var r: float = Synth.rms(_buf)
	var k: float = TARGET_RMS / r if r > 0.000001 else 1.0
	var room: float = PEAK_CAP - KNEE
	for i: int in n:
		var x: float = _buf[i] * k
		var a: float = absf(x)
		if a > KNEE:
			x = signf(x) * (KNEE + room * tanh((a - KNEE) / room))
		_buf[i] = x
	_wav = Synth.to_wav(_buf, RATE, false)
	_buf = PackedFloat32Array()
	_cache.clear()


# Planning --------------------------------------------------------------------

func _ev(at: int, inst: int, p: int, n: int, gain: float) -> void:
	if at < 0 or at >= _length * RATE or gain <= 0.0005:
		return
	_events.append([at, inst, p, n, gain])


func _at(beat: float) -> int:
	return _bar_at + int(round(beat * float(_spb)))


func _has(part: String) -> bool:
	return _sec_parts.has(part)


func _plan() -> void:
	var phrases: Dictionary = _score["phrases"]
	var sections: Array = _score["sections"]
	var bar: int = 0
	for si: int in sections.size():
		var sec: Array = sections[si]
		var ph: Dictionary = phrases[String(sec[0])]
		var melody: Array = ph["m"]
		_sec_parts = PackedStringArray(String(sec[1]).split(" ", false))
		_sec_tr = int(sec[2])
		_sec_g = float(sec[3])
		var first: int = int(sec[4]) if sec.size() > 4 else 0
		var count: int = int(sec[5]) if sec.size() > 5 else melody.size() - first
		_sec_bars = count
		var last_section: bool = si == sections.size() - 1
		for k: int in count:
			_bar_at = bar * _bar_len
			var final_bar: bool = last_section and k == count - 1
			var fill_bar: bool = k == (count - 2 if last_section else count - 1)
			_plan_bar(ph, first + k, k, final_bar, fill_bar)
			bar += 1
	_bars = bar


func _plan_bar(ph: Dictionary, b: int, k: int, final_bar: bool, fill_bar: bool) -> void:
	var g: float = _sec_g
	var chord_text: PackedStringArray = PackedStringArray(String((ph["c"] as Array)[b]).split(" ", false))
	var slots: int = chord_text.size()
	if final_bar:
		_plan_ending(parse_chord(chord_text[0], _sec_tr))
		return
	for j: int in slots:
		_plan_chord(parse_chord(chord_text[j], _sec_tr), j, slots, g)
	_plan_melody(String((ph["m"] as Array)[b]), g)
	_plan_drums(k, fill_bar, g)
	if k == 0 and _has("crash"):
		_ev(_at(0.0), I_CRASH, 0, 0, 0.3 * g)
	if k == 0 and _has("roll"):
		_ev(_at(0.0), I_RISER, 0, _sec_bars * _bar_len, 0.3 * g)
	if _has("sparkle"):
		_plan_sparkle(parse_chord(chord_text[0], _sec_tr))


func _plan_chord(ch: Vector2i, slot: int, slots: int, g: float) -> void:
	var beats_in: float = float(_beats) / float(slots)
	var start: float = beats_in * float(slot)
	var slot_len: int = int(beats_in * float(_spb))
	var tones: Array = QUALITY_TONES[ch.y]
	if _has("pad"):
		_ev(_at(start), I_PAD, ch.x + 12 * ch.y, slot_len, 0.2 * g)
	var root: int = bass_root(ch.x)
	if _has("bass8"):
		var steps: int = int(beats_in * 2.0)
		for s: int in steps:
			_ev(_at(start + float(s) * 0.5), I_BASS, root + (12 if s % 2 == 1 else 0), 0, (0.34 if s % 2 == 1 else 0.5) * g)
	elif _has("bass"):
		_ev(_at(start), I_BASS, root, 0, 0.55 * g)
		if beats_in >= 3.0:
			_ev(_at(start + 2.0), I_BASS, root + 7, 0, 0.4 * g)
		elif beats_in >= 2.0:
			_ev(_at(start + 1.0), I_BASS, root + 7, 0, 0.4 * g)
	if _has("arp") or _has("arp16"):
		var fine: bool = _has("arp16")
		var step_b: float = 0.25 if fine else 0.5
		var steps2: int = int(beats_in / step_b)
		var base: int = 60 + ch.x + (12 if ch.x < 5 else 0)
		var seq: PackedInt32Array = PackedInt32Array()
		for t: Variant in tones:
			seq.append(int(t))
		seq.append(12)
		for t: int in range(tones.size() - 1, 0, -1):
			seq.append(int(tones[t]))
		for s: int in steps2:
			_ev(_at(start + float(s) * step_b), I_ARP, base + seq[s % seq.size()], 0, (0.13 if fine else 0.17) * g)


func _plan_melody(text: String, g: float) -> void:
	var beat_pos: float = 0.0
	for token: String in text.split(" ", false):
		var midi: int = Tunes.note_midi(token.get_slice(":", 0))
		var len_b: float = float(token.get_slice(":", 1))
		if midi >= 0:
			midi += _sec_tr
			var at: int = _at(beat_pos)
			var n: int = int(len_b * float(_spb) * 0.96)
			var echo: int = at + int(round(ECHO_BEATS * float(_spb)))
			if _has("lead"):
				var lg: float = (0.5 if _lead == I_LEAD else 0.36) * g
				_ev(at, _lead, midi, n, lg)
				_ev(echo, _lead, midi, mini(n, _spb), lg * ECHO_GAIN)
			if _has("oct"):
				_ev(at, I_LEAD, midi - 12, n, 0.22 * g)
			if _has("bells"):
				var bm: int = midi + 12 if midi + 12 <= 96 else midi
				_ev(at, I_BELL, bm, 0, 0.2 * g)
				_ev(echo, I_BELL, bm, 0, 0.2 * g * ECHO_GAIN)
		beat_pos += len_b


func _plan_drums(k: int, fill_bar: bool, g: float) -> void:
	var waltz: bool = _beats == 3
	if _has("kick") or _has("kick4"):
		if waltz:
			_ev(_at(0.0), I_KICK, 0, 0, 0.55 * g)
		elif _has("kick4"):
			for b: int in 4:
				_ev(_at(float(b)), I_KICK, 0, 0, 0.7 * g)
		else:
			_ev(_at(0.0), I_KICK, 0, 0, 0.75 * g)
			_ev(_at(2.0), I_KICK, 0, 0, 0.65 * g)
	if _has("snare") and not waltz:
		_ev(_at(1.0), I_SNARE, 0, 0, 0.42 * g)
		_ev(_at(3.0), I_SNARE, 0, 0, 0.42 * g)
	if _has("hat") or _has("hat16"):
		var step_b: float = 0.25 if _has("hat16") else 0.5
		var steps: int = int(float(_beats) / step_b)
		var sixteen: PackedFloat32Array = [0.1, 0.05, 0.08, 0.05]
		for s: int in steps:
			var accent: float = sixteen[s % 4] if step_b == 0.25 else (0.13 if s % 2 == 1 else 0.07)
			_ev(_at(float(s) * step_b), I_HAT, 0, 0, accent * g * (0.8 if waltz else 1.0))
	if fill_bar and _has("fill"):
		var first_beat: int = _beats - 1
		for s: int in 4:
			var ramp: float = 0.28 + 0.1 * float(s)
			var inst: int = I_SNARE if s < 2 else I_TOM
			_ev(_at(float(first_beat) + float(s) * 0.25), inst, s - 2 if s >= 2 else 0, 0, ramp * g)
	if _has("roll"):
		var per: int = _beats * 4
		for s: int in per:
			var prog: float = (float(k * per + s)) / float(_sec_bars * per)
			_ev(_at(float(s) * 0.25), I_SNARE, 0, 0, (0.06 + 0.5 * pow(prog, 1.6)) * g)


func _plan_sparkle(ch: Vector2i) -> void:
	var tones: Array = QUALITY_TONES[ch.y]
	for s: int in 3:
		var slot: int = _rng.randi_range(0, _beats * 2 - 1)
		var tone: int = int(tones[_rng.randi_range(0, tones.size() - 1)])
		var gain: float = _rng.randf_range(0.1, 0.18)
		_ev(_at(float(slot) * 0.5), I_BELL, 84 + (ch.x + tone) % 12, 0, gain * _sec_g)


## The last bar: one big chord, a cymbal and a kick on the downbeat.
func _plan_ending(ch: Vector2i) -> void:
	var g: float = _sec_g
	var tones: Array = QUALITY_TONES[ch.y]
	var root: int = bass_root(ch.x)
	var n: int = _bar_len
	_ev(_at(0.0), I_CRASH, 0, 0, 0.5 * g)
	_ev(_at(0.0), I_KICK, 0, 0, 0.9 * g)
	_ev(_at(0.0), I_STAB, root, n, 0.22 * g)
	_ev(_at(0.0), I_STAB, root + 12, n, 0.16 * g)
	var pad_root: int = 48 + ch.x - (12 if ch.x > 6 else 0)
	for t: Variant in tones:
		var semis: int = int(t)
		if semis > 11:
			continue
		_ev(_at(0.0), I_STAB, pad_root + semis, n, 0.13 * g)
		_ev(_at(0.0), I_STAB, pad_root + 12 + semis, n, 0.11 * g)
		_ev(_at(0.0), I_STAB, pad_root + 24 + semis, n, 0.06 * g)
	_ev(_at(0.0), I_BELL, pad_root + 36, 0, 0.3 * g)
	_ev(_at(0.0), I_BELL, pad_root + 24, 0, 0.25 * g)


# Mixing and instruments ------------------------------------------------------------

func _mix_event(e: Array) -> void:
	var inst: int = int(e[1])
	var p: int = int(e[2])
	var n: int = int(e[3])
	var key: int = (inst * 256 + p + 40) * 2097152 + n
	var note: PackedFloat32Array
	if _cache.has(key):
		note = _cache[key]
	else:
		note = _render(inst, p, n)
		_cache[key] = note
	Synth.mix_into(_buf, note, int(e[0]), float(e[4]))


func _render(inst: int, p: int, n: int) -> PackedFloat32Array:
	match inst:
		I_LEAD: return _r_lead(p, n)
		I_REED: return _r_reed(p, n)
		I_BELL: return _r_bell(p)
		I_BASS: return _r_bass(p)
		I_PAD: return _r_pad(p, n)
		I_ARP: return _r_arp(p)
		I_KICK: return _r_kick()
		I_SNARE: return _r_snare()
		I_HAT: return _r_hat()
		I_CRASH: return _r_crash()
		I_TOM: return _r_tom(p)
		I_RISER: return _r_riser(n)
		I_STAB: return _r_stab(p, n)
	return PackedFloat32Array()


func _buffer(count: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	return out


func _hz(midi: int) -> float:
	return Synth.midi_to_hz(float(midi))


## Soft lead: a warm tone with a little chorus and a late vibrato.
func _r_lead(midi: int, n: int) -> PackedFloat32Array:
	var f: float = _hz(midi)
	var rel: int = int(0.06 * RATE)
	var out: PackedFloat32Array = _buffer(n + rel)
	var third: bool = f * 3.0 < 7000.0
	for i: int in out.size():
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 0.008) * (0.62 + 0.38 * exp(-t / 0.22))
		if i > n:
			env *= maxf(0.0, 1.0 - float(i - n) / float(rel))
		var vib: float = 1.0 + 0.0035 * sin(TAU * 5.2 * t) * smoothstep(0.12, 0.4, t)
		var a: float = TAU * f * vib * t
		var s: float = sin(a) + 0.28 * sin(2.0 * a) + 0.5 * sin(TAU * f * 1.004 * t)
		if third:
			s += 0.1 * sin(3.0 * a)
		out[i] = s * env * 0.6
	return out


## Brighter lead with all the low harmonics, like a small reed organ.
func _r_reed(midi: int, n: int) -> PackedFloat32Array:
	var f: float = _hz(midi)
	var rel: int = int(0.05 * RATE)
	var out: PackedFloat32Array = _buffer(n + rel)
	var top: int = clampi(int(7000.0 / f), 1, 5)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 0.01) * (0.7 + 0.3 * exp(-t / 0.15))
		if i > n:
			env *= maxf(0.0, 1.0 - float(i - n) / float(rel))
		var vib: float = 1.0 + 0.003 * sin(TAU * 5.6 * t) * smoothstep(0.1, 0.35, t)
		var a: float = TAU * f * vib * t
		var s: float = 0.0
		for h: int in range(1, top + 1):
			s += sin(a * float(h)) / pow(float(h), 0.9)
		out[i] = s * env * 0.5
	return out


func _r_bell(midi: int) -> PackedFloat32Array:
	var f: float = _hz(midi)
	var out: PackedFloat32Array = _buffer(int(0.85 * RATE))
	for i: int in out.size():
		var t: float = float(i) / RATE
		var s: float = sin(TAU * f * t) * exp(-t / 0.32)
		s += 0.4 * sin(TAU * f * 2.76 * t) * exp(-t / 0.12)
		if f * 5.4 < 7500.0:
			s += 0.15 * sin(TAU * f * 5.4 * t) * exp(-t / 0.05)
		out[i] = s * minf(1.0, t / 0.003)
	return out


func _r_bass(midi: int) -> PackedFloat32Array:
	var f: float = _hz(midi)
	var out: PackedFloat32Array = _buffer(int(0.5 * RATE))
	for i: int in out.size():
		var t: float = float(i) / RATE
		var s: float = sin(TAU * f * t) + 0.35 * sin(TAU * 2.0 * f * t) + 0.1 * sin(TAU * 3.0 * f * t)
		out[i] = s * exp(-t / 0.26) * minf(1.0, t / 0.005) * minf(1.0, (0.5 - t) / 0.03)
	return out


## A chord of soft tones. p is the pitch class plus 12 times the quality.
func _r_pad(p: int, n: int) -> PackedFloat32Array:
	var pc: int = p % 12
	var q: int = p / 12
	var tail: int = int(0.25 * RATE)
	var out: PackedFloat32Array = _buffer(n + tail)
	var root: int = 48 + pc - (12 if pc > 6 else 0)
	var tones: Array = QUALITY_TONES[q]
	for tone: Variant in tones:
		var f: float = _hz(root + int(tone))
		for i: int in out.size():
			var t: float = float(i) / RATE
			out[i] += sin(TAU * f * t) + 0.25 * sin(TAU * 2.0 * f * t) + 0.6 * sin(TAU * f * 1.003 * t)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 0.16)
		if i > n:
			env *= maxf(0.0, 1.0 - float(i - n) / float(tail))
		out[i] *= env
	Synth.normalize(out, 1.0)
	return out


func _r_arp(midi: int) -> PackedFloat32Array:
	var f: float = _hz(midi)
	var out: PackedFloat32Array = _buffer(int(0.3 * RATE))
	for i: int in out.size():
		var t: float = float(i) / RATE
		var s: float = sin(TAU * f * t) + 0.3 * sin(TAU * 2.0 * f * t) * exp(-t / 0.05)
		out[i] = s * exp(-t / 0.09) * minf(1.0, t / 0.003) * minf(1.0, (0.3 - t) / 0.02)
	return out


func _r_kick() -> PackedFloat32Array:
	var out: PackedFloat32Array = _buffer(int(0.28 * RATE))
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / RATE
		phase += TAU * (46.0 + 95.0 * exp(-t / 0.03)) / float(RATE)
		out[i] = cos(phase) * exp(-t / 0.1) * minf(1.0, t / 0.0006) * minf(1.0, (0.28 - t) / 0.02)
	return out


func _r_snare() -> PackedFloat32Array:
	var n: int = int(0.2 * RATE)
	var noise: PackedFloat32Array = Synth.highpass(Synth.noise(n, _rng), 900.0, RATE)
	var out: PackedFloat32Array = _buffer(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var s: float = noise[i] * 0.9 * exp(-t / 0.055) + sin(TAU * 190.0 * t) * 0.5 * exp(-t / 0.04)
		out[i] = s * minf(1.0, t / 0.0008) * minf(1.0, (0.2 - t) / 0.02)
	return out


func _r_hat() -> PackedFloat32Array:
	var n: int = int(0.07 * RATE)
	var noise: PackedFloat32Array = Synth.highpass(Synth.noise(n, _rng), 4500.0, RATE)
	var out: PackedFloat32Array = _buffer(n)
	for i: int in n:
		var t: float = float(i) / RATE
		out[i] = noise[i] * exp(-t / 0.014) * minf(1.0, t / 0.0005) * minf(1.0, (0.07 - t) / 0.01)
	return out


func _r_crash() -> PackedFloat32Array:
	var n: int = int(1.6 * RATE)
	var noise: PackedFloat32Array = Synth.highpass(Synth.noise(n, _rng), 2500.0, RATE)
	var out: PackedFloat32Array = _buffer(n)
	for i: int in n:
		var t: float = float(i) / RATE
		out[i] = noise[i] * exp(-t / 0.5) * minf(1.0, t / 0.004) * minf(1.0, (1.6 - t) / 0.1)
	Synth.normalize(out, 1.0)
	return out


## p is -2, -1 or 0: the lower the pitch, the later in the fill.
func _r_tom(p: int) -> PackedFloat32Array:
	var base: float = 150.0 + 30.0 * float(p)
	var out: PackedFloat32Array = _buffer(int(0.3 * RATE))
	var phase: float = 0.0
	for i: int in out.size():
		var t: float = float(i) / RATE
		phase += TAU * (base * 0.6 + base * 0.4 * exp(-t / 0.05)) / float(RATE)
		out[i] = sin(phase) * exp(-t / 0.12) * minf(1.0, t / 0.001) * minf(1.0, (0.3 - t) / 0.02)
	return out


## A swell of bright noise over n samples, loudest at the end.
func _r_riser(n: int) -> PackedFloat32Array:
	var noise: PackedFloat32Array = Synth.highpass(Synth.noise(n, _rng), 1400.0, RATE)
	for i: int in n:
		var u: float = float(i) / float(n)
		noise[i] *= u * u
	Synth.normalize(noise, 1.0)
	return noise


## One tone of the big last chord. It rings for the whole bar and fades to nothing.
func _r_stab(midi: int, n: int) -> PackedFloat32Array:
	var f: float = _hz(midi)
	var out: PackedFloat32Array = _buffer(n)
	var h4: bool = f * 4.0 < 7000.0
	var fade: int = int(0.2 * RATE)
	for i: int in n:
		var t: float = float(i) / RATE
		var s: float = sin(TAU * f * t) + 0.5 * sin(TAU * 2.0 * f * t) + 0.3 * sin(TAU * 3.0 * f * t)
		if h4:
			s += 0.2 * sin(TAU * 4.0 * f * t)
		var env: float = minf(1.0, t / 0.004) * (0.25 + 0.75 * exp(-t / 0.45))
		if i > n - fade:
			env *= float(n - i) / float(fade)
		out[i] = s * env
	return out
