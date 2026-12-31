# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SoundBank
extends RefCounted
## Builds every sound once and holds the streams. Call step() a little at a
## time (a frame budget) or build_all() at once. All noise comes from a local
## seeded generator, so the sounds are the same every run.

const RATE: int = 22050
const UI_PEAK: float = 0.5
const LOOP_PEAK: float = 0.7

## The sounds the front door and a new park need first, in this order: the interface, the day tune, the crowd,
## the wind and the birds. The rest follow in the order of EFFECTS, then the other tunes.
const FIRST: PackedStringArray = [
	"tap", "build", "refuse", "cash", "clunk", "win", "rise", "demolish",
	"tune:gate_morning", "crowd", "wind", "birds",
]

## What a new park shows first after that: the flat rides and the first steel coaster, then the rest.
const SEEN_NEXT: PackedStringArray = [
	"cups", "ship", "chain", "rumble_steel", "wheels", "scream", "cheer", "belt", "whine", "brake",
]

## Names of the effect sounds. Their order is the order of need after FIRST.
const EFFECTS: PackedStringArray = [
	"tap", "build", "refuse", "demolish", "cash", "win", "clunk", "rise",
	"chain", "wheels", "cheer", "cups", "ship", "crowd", "organ",
	# The recipes in SoundRecipes follow, in its order.
	"wind", "rumble_steel", "rumble_wood", "rumble_mine", "rumble_flume", "rumble_bobsled",
	"whine", "brake", "belt", "chain_wood", "scream", "rain", "thunder", "hush", "birds", "crickets",
	"fountain", "waterfall", "award", "research", "broken", "trained", "lose", "connect",
	# The recipes in FairSounds follow, in its order.
	"rumble_kart", "rumble_vintage", "rumble_story", "rumble_rail", "rumble_mono", "rumble_cable", "rumble_rapids",
	"chuff", "cable", "crowd2", "kids", "wheel_tune",
	"rumble_mouse", "rumble_spin", "paddles", "boat_bump", "tower_climb", "swoosh", "sweep", "tower_drop",
	"opened", "goal", "repaired", "hired", "vip", "foghorn", "clock_chime",
	"story_dragon", "story_moon", "story_tea", "story_boat", "story_lanterns",
	"rooster", "moo", "fountain_burst", "leaf_fall", "sail_whirl", "mister_hiss",
	"fx_jets", "fx_fog", "fx_confetti", "fx_rings", "fx_horn", "fx_whoosh", "fx_roar", "fx_chimes",
	"fanfare_big", "fanfare_small", "piece", "roof_set", "door_knock", "paint_pop", "swap_click", "undo_back", "soft_no", "owl", "night_air",
	"scream_group", "scream_high", "scream_short", "giggle",
	"haunt_moan", "fun_boing", "cinema_reel", "golf_putt", "hedge_rustle", "circus_fanfare", "slide_whoosh",
	"whistle", "splash", "splash_big", "photo", "crash",
	"fw_whistle", "fw_thump", "fw_thump_far", "fw_crackle", "fw_comet", "fw_fountain", "fw_shimmer", "fw_ticks",
	"ride_music_0", "ride_music_1", "ride_music_2", "ride_music_3", "ride_music_4", "ride_music_5",
	"fam_frogs", "fam_clockwork", "fam_drums", "fam_water", "fam_volcano", "fam_arcs", "fam_storm", "fam_ice", "fam_beasts",
	"fam_creak", "fam_bells",
	"fam_ice_hiss", "fam_pedals", "fam_hoofs", "fam_planks",
]

## Low, soft loops kept at half the rate to save memory. Nothing in them is above 5 kHz that a listener would miss.
const HALF_RATE: PackedStringArray = [
	"crowd", "crowd2", "wind", "hush", "night_air", "belt", "cups", "ship", "tower_climb",
	"thunder", "foghorn", "paddles", "cable", "boat_bump", "waterfall", "fountain", "wheel_tune", "kids", "tower_drop",
	"haunt_moan", "mister_hiss", "birds",
]

static func _is_half_rate(name: String) -> bool:
	return HALF_RATE.has(name) or name.begins_with("rumble_")


## The tunes that wait until the game asks for them when lazy_rare is on. The first one, the day tune, is made at
## start. The key of the carousel organ is "organ".
const LAZY_TUNES: PackedStringArray = [
	"ribbon_waltz", "lantern_hour", "harvest_road", "dusk_lights", "starlit_path", "frost_garden", "organ",
	"market_square", "river_picnic", "moonlit_pier", "lamplight_walk",
]

## With lazy_rare on, the sounds of FairSounds (rides, fireworks, children) are not made at start. They are
## made when asked for, by queue_name and build_queued, so the game opens quickly.
var lazy_rare: bool = false
var _queue: PackedStringArray = PackedStringArray()
var _asked: PackedStringArray = PackedStringArray()

var streams: Dictionary[String, AudioStreamWAV] = {}
## False when the owner keeps the sounds itself (the director). Then the bank holds no stream of its own,
## so a sound the owner lets go of is freed.
var retain: bool = true
## Raw samples of the effects, kept only when keep_samples is true (tests).
var samples: Dictionary[String, PackedFloat32Array] = {}
var keep_samples: bool = false
var generation_ms: float = 0.0
## Milliseconds from the first step to the moment each sound was done. For reports.
var ready_ms: Dictionary[String, float] = {}

## The folder of the sound cache. Empty means no cache (the default, so a test never writes one).
var cache_dir: String = ""
## A short rest after each piece of making, so a background thread leaves the frames alone.
var pause_ms: int = 0
## How many times as long as each piece of work the thread rests afterwards. 0 means only pause_ms.
var rest_ratio: float = 0.0
## How many sounds came from the cache and how many were made, for reports.
var cache_hits: int = 0
var made_count: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _plan: PackedStringArray = PackedStringArray()
var _plan_i: int = 0
var _worked: bool = false
var _paused: bool = false
var _builder: Tunes
var _tune_names: PackedStringArray = PackedStringArray()

var _lock: Mutex = Mutex.new()
var _finished: Dictionary[String, AudioStreamWAV] = {}
var _cancel: bool = false
var _start_us: int = -1


## Called from the build thread when a sound is complete.
func _publish(name: String, wav: AudioStreamWAV) -> void:
	_lock.lock()
	_finished[name] = wav
	ready_ms[name] = float(Time.get_ticks_usec() - _start_us) / 1000.0
	_lock.unlock()


## Sounds finished since the last call. Safe to call from the main thread
## while a build thread runs.
func take_finished() -> Dictionary[String, AudioStreamWAV]:
	_lock.lock()
	var out: Dictionary[String, AudioStreamWAV] = _finished
	_finished = {}
	_lock.unlock()
	return out


func cancel() -> void:
	_lock.lock()
	_cancel = true
	_lock.unlock()


func _is_cancelled() -> bool:
	_lock.lock()
	var c: bool = _cancel
	_lock.unlock()
	return c


## The body of the build thread: all sounds in order, stopping early when
## cancelled.
func build_until_done() -> void:
	while not _is_cancelled():
		_wait_if_paused()
		var t0: int = Time.get_ticks_usec()
		if step():
			return
		if _worked:
			_rest(Time.get_ticks_usec() - t0)


## Holds the making while the app is in the background. The thread sleeps until it is let go or cancelled.
func set_paused(paused: bool) -> void:
	_lock.lock()
	_paused = paused
	_lock.unlock()


## Rests after a piece of work: at least pause_ms, and rest_ratio times as long as the work took. A ratio of 3
## keeps the thread busy a quarter of the time, so the frames of the game are not squeezed.
func _rest(work_us: int) -> void:
	var ms: int = maxi(pause_ms, int(float(work_us) / 1000.0 * rest_ratio))
	if ms > 0:
		OS.delay_msec(mini(ms, 600))


func _wait_if_paused() -> void:
	while not _is_cancelled():
		_lock.lock()
		var held: bool = _paused
		_lock.unlock()
		if not held:
			return
		OS.delay_msec(50)


func _init() -> void:
	_rng.seed = 24601
	_tune_names.append_array(Tunes.BUILD_ORDER)


func is_done() -> bool:
	if _plan.is_empty():
		_make_plan()
	return _plan_i >= _plan.size()


## The order of work: FIRST, the other effects, the other tunes, then the rare sounds (unless lazy).
func _make_plan() -> void:
	var plan: PackedStringArray = PackedStringArray()
	var late_at: int = EFFECTS.find("rumble_kart")
	for item: String in FIRST:
		plan.append(item)
	for name: String in SEEN_NEXT:
		if not plan.has(name):
			plan.append(name)
	for i: int in late_at:
		var name: String = EFFECTS[i]
		if name != "organ" and not plan.has(name):
			plan.append(name)
	for id: String in _tune_names:
		if not lazy_rare and not plan.has("tune:" + id):
			plan.append("tune:" + id)
	if not lazy_rare:
		for i: int in range(late_at, EFFECTS.size()):
			plan.append(EFFECTS[i])
	_plan = plan


## Does the next piece of work. Returns true when everything is built.
func step() -> bool:
	var t0: int = Time.get_ticks_usec()
	if _start_us < 0:
		_start_us = t0
	if _plan.is_empty():
		_make_plan()
	_worked = false
	if _plan_i < _plan.size():
		var item: String = _plan[_plan_i]
		if item.begins_with("tune:"):
			if _step_tune(item.substr(5)):
				_plan_i += 1
		else:
			_build_effect(item)
			_plan_i += 1
	generation_ms += float(Time.get_ticks_usec() - t0) / 1000.0
	return _plan_i >= _plan.size()


## One slice of a tune, or all of it from the cache. True when the tune is done.
func _step_tune(id: String) -> bool:
	var key: String = "organ" if id == "carousel_organ" else id
	if _builder == null:
		if _take_cached(key):
			return true
		_builder = Tunes.new(id)
	_worked = true
	if not _builder.step(16):
		return false
	if retain:
		streams[key] = _builder.result()
	_publish(key, _builder.result())
	if keep_samples:
		samples[key] = _builder.samples()
	made_count += 1
	SoundCache.save_sound(cache_dir, key, _builder.result())
	_builder = null
	return true


## Takes a sound from the cache when the cache has it. False means it must be made.
func _take_cached(name: String) -> bool:
	if cache_dir.is_empty():
		return false
	var wav: AudioStreamWAV = SoundCache.load_sound(cache_dir, name)
	if wav == null:
		return false
	if retain:
		streams[name] = wav
	_publish(name, wav)
	if keep_samples:
		samples[name] = Synth.from_wav(wav)
	cache_hits += 1
	return true


func build_all() -> void:
	while not step():
		pass


## Total bytes of sample data held.
func memory_bytes() -> int:
	var total: int = 0
	for key: String in streams:
		total += streams[key].data.size()
	return total


func _store(name: String, buf: PackedFloat32Array, loop: bool, rate: int = RATE) -> void:
	if rate == RATE and _is_half_rate(name):
		buf = _halve(buf)
		rate = RATE / 2
	var wav: AudioStreamWAV = Synth.to_wav(buf, rate, loop)
	if retain:
		streams[name] = wav
	_publish(name, wav)
	if keep_samples:
		samples[name] = Synth.from_wav(wav)
	made_count += 1
	_worked = true
	SoundCache.save_sound(cache_dir, name, wav)


## Makes one effect, or takes it from the cache. Each sound has its own seed, so it is the same
## whenever and in whatever order it is made.
func _build_effect(name: String) -> void:
	if LAZY_TUNES.has(name) or name == "gate_morning":
		# A tune asked for by name: made in slices, with the same rests and holds as the rest.
		var id: String = "carousel_organ" if name == "organ" else name
		while true:
			var t0: int = Time.get_ticks_usec()
			if _step_tune(id) or _is_cancelled():
				break
			_wait_if_paused()
			_rest(Time.get_ticks_usec() - t0)
		return
	if _take_cached(name):
		return
	_rng.seed = 24601 + int(abs(name.hash())) % 100000
	_make_effect(name)


func _make_effect(name: String) -> void:
	match name:
		"tap": _store(name, _tap(), false)
		"build": _store(name, _build(), false)
		"refuse": _store(name, _refuse(), false)
		"demolish": _store(name, _demolish(), false)
		"cash": _store(name, _cash(), false)
		"win": _store(name, _win(), false)
		"clunk": _store(name, _clunk(), false)
		"rise": _store(name, _rise(), false)
		"chain": _store(name, _chain(), true)
		"wheels": _store(name, _wheels(), true)
		"cheer": _store(name, _cheer(), false)
		"cups": _store(name, _cups(), true)
		"ship": _store(name, _ship(), true)
		"crowd": _store(name, _crowd(), true)
		_:
			if FamilySounds.NAMES.has(name):
				_store(name, _halve(FamilySounds.make(name, _rng)), true, FamilySounds.RATE / 2)
			elif RideMusic.index_of(name) >= 0:
				_store(name, RideMusic.make(RideMusic.index_of(name)), true, RideMusic.RATE)
			elif SoundRecipes.names().has(name):
				_store(name, SoundRecipes.make(name, _rng), SoundRecipes.LOOPS.has(name))
			elif FairSounds.names().has(name):
				_store(name, FairSounds.make(name, _rng), FairSounds.LOOPS.has(name))


func _blank(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## A soft tone with a quick attack and an exponential fade, added into buf.
func _tone(buf: PackedFloat32Array, start_s: float, hz: float, len_s: float, tau: float, gain: float, harm2: float = 0.0) -> void:
	var s0: int = int(start_s * RATE)
	var n: int = mini(int(len_s * RATE), buf.size() - s0)
	for i: int in n:
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 0.004) * exp(-t / tau)
		# Short release so the tone ends at zero.
		var left: float = float(n - i) / RATE
		env *= minf(1.0, left / 0.008)
		var v: float = sin(TAU * hz * t)
		if harm2 > 0.0:
			v += harm2 * sin(TAU * 2.0 * hz * t)
		buf[s0 + i] += v * env * gain


func _tap() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.07)
	_tone(b, 0.0, 740.0, 0.07, 0.02, 1.0, 0.2)
	Synth.normalize(b, UI_PEAK * 0.7)
	return b


func _build() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.28)
	_tone(b, 0.0, 392.0, 0.14, 0.05, 0.8, 0.3)
	_tone(b, 0.07, 587.0, 0.21, 0.07, 1.0, 0.3)
	Synth.normalize(b, UI_PEAK)
	return b


func _refuse() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.3)
	_tone(b, 0.0, 247.0, 0.14, 0.08, 1.0, 0.15)
	_tone(b, 0.1, 196.0, 0.2, 0.1, 1.0, 0.15)
	Synth.normalize(b, UI_PEAK * 0.8)
	return b


func _demolish() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.3)
	var n: PackedFloat32Array = Synth.lowpass(Synth.noise(b.size(), _rng), 1400.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var left: float = float(b.size() - i) / RATE
		b[i] = n[i] * exp(-t / 0.07) * minf(1.0, t / 0.002) * minf(1.0, left / 0.01)
	_tone(b, 0.0, 110.0, 0.25, 0.07, 0.9)
	Synth.normalize(b, UI_PEAK)
	return b


func _cash() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.5)
	_tone(b, 0.0, 1319.0, 0.4, 0.09, 0.7, 0.0)
	_tone(b, 0.0, 2637.0, 0.3, 0.05, 0.25, 0.0)
	_tone(b, 0.09, 1760.0, 0.4, 0.1, 0.8, 0.0)
	_tone(b, 0.09, 3520.0, 0.3, 0.05, 0.2, 0.0)
	Synth.normalize(b, UI_PEAK * 0.8)
	return b


func _win() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.4)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	for i: int in notes.size():
		_tone(b, float(i) * 0.14, notes[i], 0.9, 0.22, 0.7, 0.25)
	for hz: float in [523.25, 659.25, 783.99, 1046.5]:
		_tone(b, 0.56, hz, 0.8, 0.35, 0.3, 0.1)
	Synth.normalize(b, UI_PEAK)
	return b


# Eight chain clacks in one second. The loop ends in silence between clacks.
func _chain() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.0)
	var click: PackedFloat32Array = Synth.highpass(Synth.noise(int(0.03 * RATE), _rng), 900.0, RATE)
	# Four sharp clacks a second, each with a ring of the chain link, so a rider can count them.
	for k: int in 4:
		var at: int = int((float(k) / 4.0 + 0.02) * RATE)
		var sway: float = 0.85 + 0.15 * float((k * 5) % 3) / 2.0
		for i: int in click.size():
			var t: float = float(i) / RATE
			var tone: float = sin(TAU * 310.0 * t) * 0.6 + sin(TAU * 2300.0 * t) * 0.25
			b[at + i] += (click[i] * 1.4 + tone) * exp(-t / 0.011) * sway
	Synth.normalize(b, LOOP_PEAK * 0.95)
	return b


# Dark rumble with some grit. Made seamless with a crossfade.
func _wheels() -> PackedFloat32Array:
	var fade: int = int(0.25 * RATE)
	var n: int = int(2.0 * RATE)
	var raw: PackedFloat32Array = Synth.noise(n + fade, _rng)
	var low: PackedFloat32Array = Synth.lowpass(raw, 420.0, RATE)
	var mid: PackedFloat32Array = Synth.lowpass(raw, 2200.0, RATE)
	var mixed: PackedFloat32Array = PackedFloat32Array()
	mixed.resize(n + fade)
	for i: int in mixed.size():
		mixed[i] = low[i] * 1.0 + (mid[i] - low[i]) * 0.55
	var out: PackedFloat32Array = Synth.crossfade_loop(mixed, fade)
	Synth.normalize(out, LOOP_PEAK)
	return out


# A far away crowd: a swell of voice-like noise, a bit of rising pitch.
func _cheer() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.8)
	var raw: PackedFloat32Array = Synth.noise(b.size(), _rng)
	var band: PackedFloat32Array = Synth.highpass(Synth.lowpass(raw, 1800.0, RATE), 450.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var left: float = float(b.size() - i) / RATE
		var env: float = pow(sin(PI * clampf(t / 1.8, 0.0, 1.0)), 1.5) * minf(1.0, left / 0.02)
		var wob: float = 0.75 + 0.25 * sin(TAU * 7.0 * t)
		var voice: float = sin(TAU * (330.0 + 90.0 * t) * t) * 0.25 + sin(TAU * (520.0 + 140.0 * t) * t) * 0.15
		b[i] = (band[i] * 1.5 * wob + voice) * env
	Synth.normalize(b, 0.6)
	return b


# Soft motor hum plus a light ratchet tick. Every part repeats an exact whole
# number of times in two seconds, so the loop is seamless.
func _cups() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(2.0)
	for i: int in b.size():
		var t: float = float(i) / RATE
		b[i] = sin(TAU * 90.0 * t) * 0.5 + sin(TAU * 180.0 * t) * 0.2 + sin(TAU * 6.0 * t) * 0.1 * sin(TAU * 135.0 * t)
	var tick: PackedFloat32Array = Synth.highpass(Synth.noise(int(0.012 * RATE), _rng), 1500.0, RATE)
	for k: int in 12:
		var at: int = int(float(k) / 12.0 * b.size())
		for i: int in tick.size():
			var t: float = float(i) / RATE
			b[at + i] += tick[i] * exp(-t / 0.004) * minf(1.0, t / 0.0015) * 0.5
	Synth.normalize(b, LOOP_PEAK * 0.6)
	return b


# One swing in four seconds: a breathing whoosh and a low creak.
func _ship() -> PackedFloat32Array:
	var n: int = int(4.0 * RATE)
	var b: PackedFloat32Array = _blank(4.0)
	var raw: PackedFloat32Array = Synth.lowpass(Synth.noise(n + 2000, _rng), 700.0, RATE)
	var fade: int = 2000
	var src: PackedFloat32Array = Synth.crossfade_loop(raw, fade)
	for i: int in n:
		var t: float = float(i) / RATE
		var swing: float = absf(sin(TAU * t / 4.0 * 1.0 + 0.0))
		swing = swing * swing
		var creak: float = sin(TAU * 62.0 * t) * 0.25 + sin(TAU * 124.0 * t + sin(TAU * 0.5 * t)) * 0.12
		b[i] = src[i] * swing * 1.6 + creak * (0.4 + 0.6 * swing)
	Synth.normalize(b, LOOP_PEAK * 0.6)
	return b


# Murmur: band limited noise with slow, uneven swells.
func _crowd() -> PackedFloat32Array:
	var fade: int = int(0.4 * RATE)
	var n: int = int(5.0 * RATE)
	var raw: PackedFloat32Array = Synth.noise(n + fade, _rng)
	var band: PackedFloat32Array = Synth.highpass(Synth.lowpass(raw, 1100.0, RATE), 160.0, RATE)
	var out: PackedFloat32Array = Synth.crossfade_loop(band, fade)
	var sway: PackedFloat32Array = SoundRecipes._wobble(out.size(), _rng, 2.5, 0.3)
	for i: int in out.size():
		out[i] *= 0.8 * sway[i]
	Synth.normalize(out, LOOP_PEAK)
	return out


# Soft dull clunk for a breakdown: a low thud with a muffled knock.
func _clunk() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.35)
	_tone(b, 0.0, 98.0, 0.3, 0.09, 1.0, 0.3)
	_tone(b, 0.0, 147.0, 0.2, 0.05, 0.4)
	var n: PackedFloat32Array = Synth.lowpass(Synth.noise(b.size(), _rng), 500.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var left: float = float(b.size() - i) / RATE
		b[i] += n[i] * exp(-t / 0.03) * minf(1.0, t / 0.002) * minf(1.0, left / 0.01) * 0.8
	Synth.normalize(b, UI_PEAK * 0.7)
	return b


# A small rising figure for a passed test.
func _rise() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.55)
	var notes: Array[float] = [523.25, 659.25, 783.99]
	for i: int in notes.size():
		_tone(b, float(i) * 0.09, notes[i], 0.3, 0.1, 0.8, 0.2)
	Synth.normalize(b, UI_PEAK * 0.8)
	return b


## How many sounds a full build makes.
func expected_count() -> int:
	if _plan.is_empty():
		_make_plan()
	return _plan.size()


## True for a sound that is only made when needed (see lazy_rare).
static func is_rare(name: String) -> bool:
	return FairSounds.names().has(name) or LAZY_TUNES.has(name) or RideMusic.index_of(name) >= 0 or FamilySounds.NAMES.has(name)


## Asks for a rare sound. Safe from the main thread while build_queued runs on another.
func queue_name(name: String) -> void:
	_lock.lock()
	if not _asked.has(name):
		_asked.append(name)
		_queue.append(name)
	_lock.unlock()


## Lets a sound be asked for again after its owner has dropped it.
func forget(name: String) -> void:
	_lock.lock()
	var at: int = _asked.find(name)
	if at >= 0:
		_asked.remove_at(at)
	_lock.unlock()


## True when something is waiting to be built.
func has_queued() -> bool:
	_lock.lock()
	var n: int = _queue.size()
	_lock.unlock()
	return n > 0


## The body of the worker task for rare sounds: builds what was asked for, then returns. Each sound has its
## own seed, so it is the same whenever it is made.
func build_queued() -> void:
	while not _is_cancelled():
		_lock.lock()
		var name: String = ""
		if not _queue.is_empty():
			name = _queue[0]
			_queue.remove_at(0)
		_lock.unlock()
		if name == "":
			return
		_wait_if_paused()
		if _start_us < 0:
			_start_us = Time.get_ticks_usec()
		var t0: int = Time.get_ticks_usec()
		_build_effect(name)
		if _worked:
			_rest(Time.get_ticks_usec() - t0)
		generation_ms += float(Time.get_ticks_usec() - t0) / 1000.0


## Half the sample rate: each pair of samples becomes their average, which also takes the top off the sound.
static func _halve(buf: PackedFloat32Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(buf.size() / 2)
	for i: int in out.size():
		out[i] = 0.5 * (buf[2 * i] + buf[2 * i + 1])
	# Losing the top end loses a little energy. Put it back, so every sound keeps its place in the mix.
	var before: float = Synth.rms(buf)
	var after: float = Synth.rms(out)
	if after > 0.0001 and before > 0.0001:
		var gain: float = minf(before / after, Synth.peak(buf) / maxf(Synth.peak(out), 0.0001))
		for i: int in out.size():
			out[i] *= gain
	return out
