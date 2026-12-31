# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name FairSounds
extends RefCounted
## Recipes for the newer parts of the game: the gentle rides on guide rails and
## water, a small steam whistle, a splash, the photo click, a cartoon crash and
## the firework sounds. Same rules as SoundRecipes: each returns a buffer at
## RATE, loops are seamless, and all noise comes from the generator passed in.

const RATE: int = 22050
const LOOPS: PackedStringArray = [
	"rumble_kart", "rumble_vintage", "rumble_story", "rumble_rail", "rumble_mono", "rumble_cable", "rumble_rapids",
	"chuff", "cable", "crowd2", "kids", "wheel_tune",
	"rumble_mouse", "rumble_spin", "paddles", "boat_bump", "tower_climb", "swoosh", "sweep", "night_air", "mister_hiss",
]
const SHOTS: PackedStringArray = [
	"tower_drop", "opened", "goal", "repaired", "hired", "vip", "foghorn", "clock_chime",
	"story_dragon", "story_moon", "story_tea", "story_boat", "story_lanterns",
	"rooster", "moo", "fountain_burst", "leaf_fall", "sail_whirl",
	"fx_jets", "fx_fog", "fx_confetti", "fx_rings", "fx_horn", "fx_whoosh", "fx_roar", "fx_chimes",
	"fanfare_big", "fanfare_small", "piece", "roof_set", "door_knock", "paint_pop", "swap_click", "undo_back", "soft_no", "owl",
	"scream_group", "scream_high", "scream_short", "giggle",
	"haunt_moan", "fun_boing", "cinema_reel", "golf_putt", "hedge_rustle", "circus_fanfare", "slide_whoosh", "whistle", "splash", "splash_big", "photo", "crash",
	"fw_whistle", "fw_thump", "fw_thump_far", "fw_crackle", "fw_comet", "fw_fountain", "fw_shimmer", "fw_ticks",
]


static func names() -> PackedStringArray:
	var out: PackedStringArray = LOOPS.duplicate()
	out.append_array(SHOTS)
	return out


static func make(name: String, rng: RandomNumberGenerator) -> PackedFloat32Array:
	match name:
		"rumble_kart": return _rumble_kart(rng)
		"rumble_vintage": return _rumble_vintage(rng)
		"rumble_story": return _rumble_story(rng)
		"rumble_rail": return _rumble_rail(rng)
		"rumble_mono": return _rumble_mono(rng)
		"rumble_cable": return _rumble_cable(rng)
		"rumble_rapids": return _rumble_rapids(rng)
		"chuff": return _chuff(rng)
		"cable": return _cable(rng)
		"crowd2": return _crowd2(rng)
		"kids": return _kids(rng)
		"wheel_tune": return _wheel_tune(rng)
		"rumble_mouse": return _rumble_mouse(rng)
		"rumble_spin": return _rumble_spin(rng)
		"paddles": return _paddles(rng)
		"boat_bump": return _boat_bump(rng)
		"tower_climb": return _tower_climb(rng)
		"tower_drop": return _tower_drop(rng)
		"swoosh": return _swoosh(rng)
		"sweep": return _sweep(rng)
		"opened": return _opened()
		"goal": return _goal()
		"repaired": return _repaired(rng)
		"hired": return _hired()
		"vip": return _vip()
		"foghorn": return _foghorn(rng)
		"clock_chime": return _clock_chime()
		"story_dragon": return _story_dragon(rng)
		"story_moon": return _story_moon()
		"story_tea": return _story_tea(rng)
		"story_boat": return _story_boat(rng)
		"story_lanterns": return _story_lanterns()
		"rooster": return _rooster(rng)
		"fx_jets": return _fx_jets(rng)
		"fx_fog": return _fx_fog(rng)
		"fx_confetti": return _fx_confetti(rng)
		"fx_rings": return _fx_rings(rng)
		"fx_horn": return _fx_horn(rng)
		"fx_whoosh": return _fx_whoosh(rng)
		"fx_roar": return _fx_roar(rng)
		"fx_chimes": return _fx_chimes(rng)
		"moo": return _moo(rng)
		"fountain_burst": return _fountain_burst(rng)
		"leaf_fall": return _leaf_fall(rng)
		"sail_whirl": return _sail_whirl(rng)
		"mister_hiss": return _mister_hiss(rng)
		"fanfare_big": return _fanfare_big(rng)
		"fanfare_small": return _fanfare_small(rng)
		"piece": return _piece(rng)
		"roof_set": return _roof_set(rng)
		"door_knock": return _door_knock(rng)
		"paint_pop": return _paint_pop(rng)
		"swap_click": return _swap_click(rng)
		"undo_back": return _undo_back(rng)
		"soft_no": return _soft_no(rng)
		"night_air": return _night_air(rng)
		"owl": return _owl(rng)
		"scream_group": return _scream_group(rng)
		"scream_high": return _scream_high(rng)
		"scream_short": return _scream_short(rng)
		"giggle": return _giggle(rng)
		"haunt_moan": return _haunt_moan(rng)
		"fun_boing": return _fun_boing(rng)
		"cinema_reel": return _cinema_reel(rng)
		"golf_putt": return _golf_putt(rng)
		"hedge_rustle": return _hedge_rustle(rng)
		"circus_fanfare": return _circus_fanfare(rng)
		"slide_whoosh": return _slide_whoosh(rng)
		"splash_big": return _splash_big(rng)
		"whistle": return _whistle(rng)
		"splash": return _splash(rng)
		"photo": return _photo(rng)
		"crash": return _crash(rng)
		"fw_whistle": return _fw_whistle(rng)
		"fw_thump": return _fw_thump(rng)
		"fw_thump_far": return _fw_thump_far(rng)
		"fw_crackle": return _fw_crackle(rng)
		"fw_comet": return _fw_comet(rng)
		"fw_fountain": return _fw_fountain(rng)
		"fw_shimmer": return _fw_shimmer(rng)
		"fw_ticks": return _fw_ticks(rng)
	return PackedFloat32Array()


# Helpers -------------------------------------------------------------------

static func _blank(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## A burst of noise that dies away, added into buf. lo and hi are the band in Hz.
static func _puff(buf: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, len_s: float, lo: float, hi: float, tau: float, gain: float) -> void:
	var s0: int = int(at_s * RATE)
	var n: int = mini(int(len_s * RATE), buf.size() - s0)
	if n <= 2:
		return
	var raw: PackedFloat32Array = Synth.lowpass(Synth.noise(n, rng), hi, RATE)
	if lo > 0.0:
		raw = Synth.highpass(raw, lo, RATE)
	for i: int in n:
		var t: float = float(i) / RATE
		var left: float = float(n - i) / RATE
		buf[s0 + i] += raw[i] * exp(-t / tau) * minf(1.0, t / 0.002) * minf(1.0, left / 0.01) * gain


## A small sine blip that fades, added into buf.
static func _blip(buf: PackedFloat32Array, at_s: float, hz: float, len_s: float, tau: float, gain: float) -> void:
	var s0: int = int(at_s * RATE)
	var n: int = mini(int(len_s * RATE), buf.size() - s0)
	for i: int in n:
		var t: float = float(i) / RATE
		var left: float = float(n - i) / RATE
		buf[s0 + i] += sin(TAU * hz * t) * exp(-t / tau) * minf(1.0, t / 0.002) * minf(1.0, left / 0.005) * gain


static func _finish(buf: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	Synth.remove_dc(buf)
	Synth.normalize(buf, peak)
	return buf


## Softens a one shot: a low pass over the buffer, so nothing is harsh.
static func _soft(buf: PackedFloat32Array, cutoff: float) -> PackedFloat32Array:
	return Synth.lowpass(buf, cutoff, RATE)


# Rides ---------------------------------------------------------------------

## Go-karts: a small engine buzz. 118 Hz and its harmonics, a quick chop on top. Every
## part is a whole number of cycles in two seconds.
static func _rumble_kart(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 100.0, 900.0)
	Synth.match_rms(out, 0.05, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var buzz: float = 0.0
		for h: int in range(1, 7):
			buzz += sin(TAU * 118.0 * float(h) * t) / float(h)
		out[i] += buzz * 0.14 * (0.78 + 0.22 * sin(TAU * 7.0 * t)) * (0.85 + 0.15 * sin(TAU * 59.0 * t))
	return SoundRecipes._finish_rms(out, 0.14, 0.8)


## Vintage cars: a slow putt-putt with a soft rumble under it.
static func _rumble_vintage(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 40.0, 260.0)
	Synth.match_rms(out, 0.06, 1.0)
	for k: int in 20:
		var gain: float = 0.5 if k % 2 == 0 else 0.34
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 78.0, 0.022, 0.01, 260.0), int(float(k) / 20.0 * float(out.size())), gain)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] += sin(TAU * 52.0 * t) * 0.04
	return SoundRecipes._finish_rms(out, 0.13, 0.8)


## Story ride: a quiet electric hum and a few soft ticks. It sits behind the music.
static func _rumble_story(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 180.0, 1100.0)
	Synth.match_rms(out, 0.03, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var hum: float = sin(TAU * 60.0 * t) * 0.07 + sin(TAU * 120.0 * t) * 0.04 + sin(TAU * 180.0 * t) * 0.02
		out[i] = out[i] * (0.8 + 0.2 * sin(TAU * 1.0 * t)) + hum
	for k: int in 4:
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 150.0, 0.012, 0.006, 700.0), int((float(k) / 4.0 + 0.06) * float(out.size())), 0.12)
	return SoundRecipes._finish_rms(out, 0.09, 0.7)


## Steam railway: clickety clack over a soft rumble, and a chuff of steam on every beat.
static func _rumble_rail(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 50.0, 300.0)
	Synth.match_rms(out, 0.07, 1.0)
	for k: int in 8:
		var at: int = int((float(k) / 8.0 + rng.randf_range(-0.004, 0.004) + 2.0) * float(RATE)) % out.size()
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 190.0, 0.014, 0.006, 1200.0), at, 0.5)
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 230.0, 0.012, 0.005, 1400.0), at + int(0.045 * RATE), 0.38)
	for k: int in 4:
		var puff: PackedFloat32Array = SoundRecipes._blank(0.16)
		var raw: PackedFloat32Array = Synth.highpass(Synth.lowpass(Synth.noise(puff.size(), rng), 1800.0, RATE), 250.0, RATE)
		for i: int in puff.size():
			var t: float = float(i) / RATE
			puff[i] = raw[i] * smoothstep(0.0, 0.02, t) * exp(-t / 0.05)
		SoundRecipes._wrap_add(out, puff, int((float(k) / 4.0 + 0.03) * float(out.size())), 0.3)
	return SoundRecipes._finish_rms(out, 0.13, 0.8)


## Monorail: a smooth electric whirr, with a little air.
static func _rumble_mono(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 700.0, 3600.0)
	Synth.match_rms(out, 0.03, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var w: float = sin(TAU * 140.0 * t + 0.4 * sin(TAU * 3.0 * t)) * 0.1 + sin(TAU * 280.0 * t) * 0.05 + sin(TAU * 420.0 * t + 0.3 * sin(TAU * 2.0 * t)) * 0.03
		out[i] = out[i] * (0.85 + 0.15 * sin(TAU * 2.0 * t)) + w
	return SoundRecipes._finish_rms(out, 0.1, 0.7)


## Chairlift: a soft wind in the cable, and a clack where each chair crosses a pylon.
static func _rumble_cable(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 120.0, 800.0)
	Synth.match_rms(out, 0.05, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] = out[i] * (0.8 + 0.2 * sin(TAU * 1.0 * t)) + sin(TAU * 310.0 * t) * 0.012 * (0.5 + 0.5 * sin(TAU * 1.0 * t))
	for k: int in 2:
		var at: int = int((float(k) / 2.0 + 0.1) * float(out.size()))
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 180.0, 0.012, 0.006, 900.0), at, 0.5)
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 210.0, 0.01, 0.005, 1000.0), at + int(0.07 * RATE), 0.3)
	return SoundRecipes._finish_rms(out, 0.1, 0.75)


## River rapids: broad turbulent water, wetter and louder than the log flume.
static func _rumble_rapids(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var wide: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 150.0, 5200.0)
	var body: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 50.0, 400.0)
	Synth.match_rms(wide, 0.14, 1.0)
	Synth.match_rms(body, 0.08, 1.0)
	for i: int in wide.size():
		var t: float = float(i) / RATE
		var swirl: float = 0.78 + 0.12 * sin(TAU * 1.0 * t + 0.5) + 0.1 * sin(TAU * 3.0 * t + 1.7)
		wide[i] = (wide[i] + body[i]) * swirl
	return SoundRecipes._finish_rms(wide, 0.17, 0.85)


# One shots on rides ----------------------------------------------------------------

## A small steam whistle: a short toot, then a longer one a little higher.
static func _whistle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.0)
	var parts: Array[Array] = [[0.0, 0.16, 740.0], [0.24, 0.6, 880.0]]
	for p: Array in parts:
		var s0: int = int(float(p[0]) * RATE)
		var n: int = int(float(p[1]) * RATE)
		var hz: float = float(p[2])
		for i: int in n:
			var t: float = float(i) / RATE
			var u: float = float(i) / float(n)
			var env: float = smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(0.75, 1.0, u))
			var vib: float = 1.0 + 0.012 * sin(TAU * 6.0 * t) * smoothstep(0.1, 0.3, t)
			var tone: float = sin(TAU * hz * vib * t) + 0.3 * sin(TAU * hz * 2.0 * vib * t)
			b[s0 + i] += (tone * 0.5 + rng.randf_range(-0.05, 0.05)) * env
	return _finish(_soft(b, 4500.0), 0.4)


## A splash at the foot of a drop: a wet burst, a low plop and falling droplets.
static func _splash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.5)
	_puff(b, rng, 0.0, 0.9, 350.0, 4200.0, 0.2, 1.0)
	_puff(b, rng, 0.05, 1.0, 1500.0, 5200.0, 0.35, 0.3)
	for i: int in int(0.3 * RATE):
		var t: float = float(i) / RATE
		b[i] += sin(TAU * (190.0 - 90.0 * t / 0.3) * t) * exp(-t / 0.09) * minf(1.0, t / 0.004) * 0.6
	for k: int in 14:
		_blip(b, 0.15 + rng.randf_range(0.0, 1.0), rng.randf_range(1400.0, 3200.0), 0.05, 0.015, rng.randf_range(0.05, 0.14))
	return _finish(_soft(b, 5200.0), 0.5)


## The camera on a ride: a soft shutter, then a tick.
static func _photo(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.3)
	_puff(b, rng, 0.0, 0.04, 2200.0, 7000.0, 0.006, 0.9)
	_blip(b, 0.0, 1500.0, 0.05, 0.012, 0.35)
	_puff(b, rng, 0.07, 0.05, 1200.0, 6000.0, 0.008, 0.7)
	_blip(b, 0.07, 980.0, 0.06, 0.014, 0.3)
	_blip(b, 0.16, 2900.0, 0.1, 0.03, 0.12)
	return _finish(_soft(b, 6000.0), 0.45)


## A cartoon bump: a slide whistle that falls, a wooden bonk, a rattle and a tinkle. Never scary.
static func _crash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.7)
	var slide: int = int(0.55 * RATE)
	var phase: float = 0.0
	for i: int in slide:
		var u: float = float(i) / float(slide)
		phase += TAU * (1000.0 - 760.0 * u * u) / float(RATE)
		b[i] += sin(phase) * smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.85, 1.0, u)) * 0.5
	_blip(b, 0.55, 190.0, 0.3, 0.07, 0.9)
	_puff(b, rng, 0.55, 0.12, 200.0, 1500.0, 0.025, 0.8)
	for k: int in 6:
		_blip(b, 0.72 + float(k) * 0.075, 520.0 - 40.0 * float(k), 0.08, 0.02, 0.4 * pow(0.78, float(k)))
	for k: int in 4:
		_blip(b, 1.2 + float(k) * 0.09, 1568.0 * pow(1.122, float(k)), 0.3, 0.08, 0.12)
	return _finish(_soft(b, 5000.0), 0.5)


# Fireworks -----------------------------------------------------------------------

## The climb of a shell: a thin rising whistle with a breath of air. Quiet.
static func _fw_whistle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.1)
	var phase: float = 0.0
	for i: int in b.size():
		var u: float = float(i) / float(b.size())
		phase += TAU * (650.0 * pow(3.4, u)) / float(RATE)
		b[i] = sin(phase) * smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.7, 1.0, u)) + rng.randf_range(-0.03, 0.03) * u
	return _finish(_soft(b, 4200.0), 0.28)


## The burst: a round low thump with a short soft crack on top.
static func _fw_thump(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.1)
	var phase: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		phase += TAU * (40.0 + 50.0 * exp(-t / 0.08)) / float(RATE)
		b[i] = sin(phase) * exp(-t / 0.22) * minf(1.0, t / 0.004)
	_puff(b, rng, 0.0, 0.5, 60.0, 900.0, 0.1, 0.9)
	_puff(b, rng, 0.0, 0.05, 1500.0, 4500.0, 0.01, 0.2)
	return _finish(_soft(b, 3000.0), 0.7)


## The same burst from far away: lower, rounder, and it rolls for longer.
static func _fw_thump_far(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.8)
	var phase: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		phase += TAU * (34.0 + 30.0 * exp(-t / 0.12)) / float(RATE)
		b[i] = sin(phase) * exp(-t / 0.35) * smoothstep(0.0, 0.03, t)
	_puff(b, rng, 0.0, 1.0, 40.0, 400.0, 0.25, 0.8)
	return _finish(_soft(b, 900.0), 0.55)


## Many tiny pops that thin out, as sparks go off one by one.
static func _fw_crackle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.8)
	for k: int in 90:
		var at: float = 1.5 * pow(rng.randf(), 1.7)
		_puff(b, rng, at, 0.012, 1800.0, 7000.0, 0.003, rng.randf_range(0.2, 1.0))
	return _finish(_soft(b, 6000.0), 0.4)


## A comet: a soft sizzling rise that fades into a small pop.
static func _fw_comet(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.4)
	var low: PackedFloat32Array = Synth.lowpass(Synth.noise(b.size(), rng), 1400.0, RATE)
	var high: PackedFloat32Array = Synth.highpass(Synth.lowpass(Synth.noise(b.size(), rng), 5500.0, RATE), 2200.0, RATE)
	for i: int in b.size():
		var u: float = float(i) / float(b.size())
		var env: float = smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.55, 1.0, u))
		b[i] = (low[i] * (1.0 - u) + high[i] * u * 0.7) * env
	for k: int in 30:
		_puff(b, rng, rng.randf_range(0.2, 1.0), 0.008, 2500.0, 7000.0, 0.002, 0.25)
	return _finish(_soft(b, 5500.0), 0.32)


## A ground fountain of sparks for four seconds: a hiss with crackles.
static func _fw_fountain(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(4.4)
	var hiss: PackedFloat32Array = Synth.highpass(Synth.lowpass(Synth.noise(b.size(), rng), 6500.0, RATE), 1800.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var env: float = smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(3.6, 4.4, t))
		b[i] = hiss[i] * env * (0.8 + 0.2 * sin(TAU * 9.0 * t))
	for k: int in 70:
		_puff(b, rng, rng.randf_range(0.3, 3.8), 0.01, 1800.0, 6500.0, 0.003, rng.randf_range(0.2, 0.7))
	return _finish(_soft(b, 6000.0), 0.3)


## A willow's falling embers: soft little chimes that thin out.
static func _fw_shimmer(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(2.4)
	for k: int in 34:
		var at: float = 1.9 * pow(rng.randf(), 1.5)
		_blip(b, at, rng.randf_range(2000.0, 5200.0), 0.18, 0.05, rng.randf_range(0.2, 0.8))
	return _finish(_soft(b, 6500.0), 0.28)


## A strobe: soft ticks that come a little uneven.
static func _fw_ticks(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.7)
	var at: float = 0.0
	while at < 1.5:
		_puff(b, rng, at, 0.03, 1200.0, 5000.0, 0.006, 0.8)
		_blip(b, at, 1300.0, 0.03, 0.007, 0.25)
		at += 0.09 + rng.randf_range(0.0, 0.05)
	return _finish(_soft(b, 5000.0), 0.3)


# Steam, cable, crowd ---------------------------------------------------------------

## Soft steam chuffs of a small engine, six in two seconds. Pitch scale makes them quicker with speed.
static func _chuff(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 40.0, 200.0)
	Synth.match_rms(out, 0.02, 1.0)
	for k: int in 6:
		var puff: PackedFloat32Array = SoundRecipes._blank(0.2)
		var raw: PackedFloat32Array = Synth.highpass(Synth.lowpass(Synth.noise(puff.size(), rng), 2200.0, RATE), 300.0, RATE)
		var heavy: float = 1.0 if k % 2 == 0 else 0.7
		for i: int in puff.size():
			var t: float = float(i) / RATE
			puff[i] = (raw[i] * 0.9 + sin(TAU * 85.0 * t) * 0.35) * smoothstep(0.0, 0.02, t) * exp(-t / 0.055) * heavy
		SoundRecipes._wrap_add(out, puff, int(float(k) / 6.0 * float(out.size())), 0.5)
	return SoundRecipes._finish_rms(out, 0.1, 0.7)


## The chairlift's cable: a soft hum and a slow clack where a chair passes a tower. Four seconds, two clacks.
static func _cable(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(4.0, rng, 100.0, 700.0)
	Synth.match_rms(out, 0.05, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] += sin(TAU * 235.0 * t) * 0.01 * (0.6 + 0.4 * sin(TAU * 0.5 * t))
	for k: int in 2:
		var at: int = int((float(k) / 2.0 + 0.12 + rng.randf_range(-0.03, 0.03)) * float(out.size()))
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 170.0, 0.014, 0.007, 800.0), at, 0.3)
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 200.0, 0.01, 0.005, 900.0), at + int(0.09 * RATE), 0.18)
	return SoundRecipes._finish_rms(out, 0.07, 0.7)


## A second murmur, of a different length and colour, played with the first so the crowd never repeats at once.
static func _crowd2(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var fade: int = int(0.4 * RATE)
	var n: int = int(7.3 * RATE)
	var raw: PackedFloat32Array = Synth.noise(n + fade, rng)
	var band: PackedFloat32Array = Synth.highpass(Synth.lowpass(raw, 1500.0, RATE), 240.0, RATE)
	var out: PackedFloat32Array = Synth.crossfade_loop_power(band, fade)
	Synth.remove_dc(out)
	var sway: PackedFloat32Array = SoundRecipes._wobble(out.size(), rng, 1.8, 0.35)
	for i: int in out.size():
		out[i] *= 0.8 * sway[i]
	Synth.normalize(out, SoundRecipes.LOOP_PEAK)
	return out


## Children laughing: short, airy bursts of rising "ha" with voices that come and go, six seconds. They are
## never evenly spaced. All of it ends well before the loop does.
static func _kids(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(6.0)
	var starts: Array[float] = [0.3, 1.1, 1.65, 2.9, 3.4, 3.85, 4.3, 5.0]
	var voice_pitch: Array[float] = [520.0, 640.0, 580.0, 700.0]
	for gi: int in starts.size():
		var base: float = voice_pitch[(gi * 3) % 4] * rng.randf_range(0.93, 1.07)
		var reps: int = 3 if gi % 3 == 0 else 2
		for r: int in reps:
			var at: float = starts[gi] + float(r) * rng.randf_range(0.12, 0.17)
			var n: int = int(0.1 * RATE)
			var s0: int = int(at * RATE)
			var src: PackedFloat32Array = PackedFloat32Array()
			src.resize(n)
			var phase: float = 0.0
			for i: int in n:
				var u: float = float(i) / float(n)
				phase += (base * (1.0 + 0.25 * u)) / float(RATE)
				src[i] = (fposmod(phase, 1.0) * 2.0 - 1.0) + rng.randf_range(-0.2, 0.2)
			var a: PackedFloat32Array = Synth.resonator(src, 900.0, 4.0, RATE)
			var c: PackedFloat32Array = Synth.resonator(src, 2400.0, 6.0, RATE)
			for i: int in n:
				var env: float = sin(PI * float(i) / float(n))
				if s0 + i < b.size():
					b[s0 + i] += (a[i] + 0.5 * c[i]) * env * env * (0.8 - 0.12 * float(r))
	return _finish(_soft(b, 5000.0), 0.4)


## The big wheel's own music: a small music box phrase of sixteen half seconds, eight seconds in all, in
## a pentatonic mode, with a soft low note under every second bar. It ends in a rest, so the join is silent.
static func _wheel_tune(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(8.0)
	var notes: Array[int] = [79, 83, 86, 83, 81, 84, 88, 84, 83, 86, 91, 86, 84, 81, 79, -1]
	for k: int in notes.size():
		if notes[k] < 0:
			continue
		var hz: float = Synth.midi_to_hz(float(notes[k]))
		var s0: int = int(float(k) * 0.5 * RATE)
		var n: int = mini(int(1.1 * RATE), b.size() - s0)
		for i: int in n:
			var t: float = float(i) / RATE
			var env: float = minf(1.0, t / 0.003) * exp(-t / 0.28)
			b[s0 + i] += (sin(TAU * hz * t) + 0.3 * sin(TAU * hz * 2.0 * t) * exp(-t / 0.1) + 0.12 * sin(TAU * hz * 4.07 * t) * exp(-t / 0.05)) * env * 0.5
	for k: int in 4:
		var hz: float = Synth.midi_to_hz(float([55, 59, 55, 52][k]))
		var s0: int = int(float(k) * 2.0 * RATE)
		var n: int = mini(int(1.6 * RATE), b.size() - s0)
		for i: int in n:
			var t: float = float(i) / RATE
			b[s0 + i] += sin(TAU * hz * t) * minf(1.0, t / 0.01) * exp(-t / 0.5) * 0.35
	var tail: int = int(0.15 * RATE)
	for i: int in tail:
		b[b.size() - 1 - i] *= float(i) / float(tail)
	return SoundRecipes._finish_rms(b, 0.06, 0.7)


## The big splash at the foot of a drop into a pool: heavier and longer than the plain splash.
static func _splash_big(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(2.4)
	_puff(b, rng, 0.0, 1.4, 250.0, 3800.0, 0.34, 1.0)
	_puff(b, rng, 0.04, 1.6, 1200.0, 5200.0, 0.5, 0.3)
	_puff(b, rng, 0.0, 0.6, 60.0, 500.0, 0.2, 0.9)
	for i: int in int(0.45 * RATE):
		var t: float = float(i) / RATE
		b[i] += sin(TAU * (150.0 - 70.0 * t / 0.45) * t) * exp(-t / 0.14) * minf(1.0, t / 0.005) * 0.7
	for k: int in 26:
		_blip(b, 0.2 + rng.randf_range(0.0, 1.6), rng.randf_range(1200.0, 3400.0), 0.05, 0.015, rng.randf_range(0.04, 0.12))
	return _finish(_soft(b, 4800.0), 0.55)


# Rides that stand out from each other ---------------------------------------------

## The wild mouse: small light cars on a tight track. A quick, thin rattle and now and then a squeak.
static func _rumble_mouse(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 400.0, 3200.0)
	Synth.match_rms(out, 0.1, 1.0)
	for k: int in 46:
		var at: int = int((float(k) / 46.0 * 2.0 + rng.randf_range(-0.01, 0.01) + 2.0) * RATE) % out.size()
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 260.0, 0.006, 0.004, 1500.0), at, rng.randf_range(0.3, 0.8) * 0.3)
	for s: int in 2:
		var at_s: float = 0.35 + 1.0 * float(s)
		for i: int in int(0.2 * RATE):
			var t: float = float(i) / RATE
			var env: float = sin(PI * t / 0.2)
			out[(int(at_s * RATE) + i) % out.size()] += sin(TAU * (1900.0 + 500.0 * t / 0.2) * t) * env * env * 0.05
	return SoundRecipes._finish_rms(out, 0.17, 0.85)


## The spinning coaster: cars that turn as they go. A hollow whirr that swells and fades three times a second.
static func _rumble_spin(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 150.0, 1500.0)
	Synth.match_rms(out, 0.1, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var swirl: float = 0.5 + 0.5 * sin(TAU * 3.0 * t)
		var hum: float = sin(TAU * 330.0 * t + 1.5 * sin(TAU * 3.0 * t)) * 0.07
		out[i] = out[i] * (0.4 + 0.9 * swirl) + hum * (0.5 + 0.5 * swirl)
	for k: int in 6:
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 100.0, 0.02, 0.01, 400.0), int((float(k) / 6.0 + 0.1) * float(out.size())), 0.18)
	return SoundRecipes._finish_rms(out, 0.16, 0.85)


## Paddle boats: water lapping, and an oar dipping every half second, left and right.
static func _paddles(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(4.0, rng, 250.0, 2200.0)
	Synth.match_rms(out, 0.04, 1.0)
	var swell: PackedFloat32Array = SoundRecipes._wobble(out.size(), rng, 1.2, 0.5)
	for i: int in out.size():
		out[i] *= swell[i]
	for k: int in 8:
		var at_s: float = float(k) * 0.5 + 0.08
		var side: float = 1.0 if k % 2 == 0 else 0.8
		_puff(out, rng, at_s, 0.3, 500.0, 3200.0, 0.07, 0.34 * side)
		_blip(out, at_s + 0.1, rng.randf_range(900.0, 1500.0), 0.06, 0.02, 0.05)
		_blip(out, at_s + 0.2, rng.randf_range(1400.0, 2100.0), 0.05, 0.015, 0.035)
	return SoundRecipes._finish_rms(out, 0.1, 0.8)


## Bumper boats: a small motor burble, water slapping, and a rubber thud when two boats meet.
static func _boat_bump(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(4.0, rng, 200.0, 1800.0)
	Synth.match_rms(out, 0.04, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] += sin(TAU * 62.0 * t) * 0.03 * (0.6 + 0.4 * sin(TAU * 5.0 * t)) + sin(TAU * 124.0 * t) * 0.012
	var thud_at: Array[float] = [0.55, 1.6, 1.75, 2.6, 3.3]
	for at_s: float in thud_at:
		_puff(out, rng, at_s, 0.25, 40.0, 420.0, 0.07, 0.8)
		_blip(out, at_s, 95.0, 0.2, 0.05, 0.6)
		_puff(out, rng, at_s + 0.02, 0.12, 700.0, 2200.0, 0.02, 0.12)
	return SoundRecipes._finish_rms(out, 0.13, 0.85)


## A tower lift: a low motor and a slow ratchet, three ticks a second.
static func _tower_climb(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 40.0, 260.0)
	Synth.match_rms(out, 0.06, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] += sin(TAU * 74.0 * t) * 0.07 + sin(TAU * 148.0 * t) * 0.04
	for k: int in 6:
		SoundRecipes._wrap_add(out, SoundRecipes._knock(rng, 210.0, 0.01, 0.006, 1400.0), int((float(k) / 6.0 + 0.02) * float(out.size())), 0.5)
	return SoundRecipes._finish_rms(out, 0.14, 0.85)


## A swoosh of air that the director swells and pitches with the swing.
static func _swoosh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 400.0, 2800.0)
	Synth.match_rms(out, 0.1, 1.0)
	var swell: PackedFloat32Array = SoundRecipes._wobble(out.size(), rng, 2.0, 0.25)
	for i: int in out.size():
		out[i] *= swell[i]
	return SoundRecipes._finish_rms(out, 0.14, 0.8)


## The drop of a tower, 3.4 s: a short silence, a rush of air that grows, then the brakes and a soft thump.
static func _tower_drop(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(3.4)
	var air: PackedFloat32Array = Synth.highpass(Synth.lowpass(Synth.noise(b.size(), rng), 5200.0, RATE), 250.0, RATE)
	var low: PackedFloat32Array = Synth.lowpass(Synth.noise(b.size(), rng), 380.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var up: float = smoothstep(0.4, 1.7, t)
		var rush: float = up * up * (1.0 - smoothstep(1.75, 1.95, t))
		b[i] = (air[i] * 0.9 + low[i] * 1.2) * rush
	_puff(b, rng, 1.7, 1.5, 2200.0, 7500.0, 0.5, 1.1)
	for i: int in int(1.2 * RATE):
		var t: float = float(i) / RATE
		b[int(1.72 * RATE) + i] += sin(TAU * (1500.0 + 300.0 * sin(TAU * 5.0 * t)) * t) * 0.07 * exp(-t / 0.5)
	_blip(b, 1.78, 62.0, 0.5, 0.12, 0.8)
	_puff(b, rng, 1.78, 0.4, 40.0, 300.0, 0.1, 0.8)
	return _finish(_soft(b, 6500.0), 0.7)


# Events and things in the park ----------------------------------------------------

## A bell like tone: a sine with a quiet, inharmonic upper partial, added into buf.
static func _bell(buf: PackedFloat32Array, at_s: float, hz: float, len_s: float, tau: float, gain: float) -> void:
	_blip(buf, at_s, hz, len_s, tau, gain)
	_blip(buf, at_s, hz * 2.76, len_s * 0.6, tau * 0.35, gain * 0.28)
	_blip(buf, at_s, hz * 5.4, len_s * 0.3, tau * 0.15, gain * 0.1)


## A ride or the park opens: four notes climbing, bright and short.
static func _opened() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.1)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	for i: int in notes.size():
		SoundRecipes._tone(b, float(i) * 0.09, notes[i], 0.7, 0.18, 0.7, 0.25)
	_blip(b, 0.28, 2093.0, 0.5, 0.12, 0.25)
	return _finish(b, 0.45)


## A goal reached: a warm climb into a held chord. Fuller than a coin, softer than the award.
static func _goal() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.5)
	var notes: Array[float] = [392.0, 523.25, 659.25, 783.99]
	for i: int in notes.size():
		SoundRecipes._tone(b, float(i) * 0.1, notes[i], 0.5, 0.15, 0.6, 0.3)
	for hz: float in [523.25, 659.25, 783.99, 1046.5]:
		SoundRecipes._tone(b, 0.42, hz, 1.0, 0.4, 0.38, 0.2)
	_blip(b, 0.45, 2637.0, 0.6, 0.15, 0.15)
	return _finish(b, 0.5)


## A repair: two soft taps of a wrench and a low settle.
static func _repaired(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.55)
	var tap: PackedFloat32Array = SoundRecipes._knock(rng, 520.0, 0.012, 0.006, 2200.0)
	for i: int in tap.size():
		b[i] += tap[i] * 0.6
		b[int(0.15 * RATE) + i] += tap[i] * 0.45
	SoundRecipes._tone(b, 0.3, 196.0, 0.22, 0.08, 0.5)
	return _finish(_soft(b, 5000.0), 0.4)


## A new member of staff: two friendly notes.
static func _hired() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.5)
	SoundRecipes._tone(b, 0.0, 659.25, 0.3, 0.08, 0.7, 0.2)
	SoundRecipes._tone(b, 0.1, 880.0, 0.4, 0.12, 0.8, 0.2)
	return _finish(b, 0.4)


## A VIP arrives: a small fanfare of three notes and a chord.
static func _vip() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.9)
	var notes: Array[float] = [523.25, 523.25, 659.25, 783.99]
	var at: Array[float] = [0.0, 0.2, 0.4, 0.6]
	for i: int in notes.size():
		SoundRecipes._tone(b, at[i], notes[i], 0.5, 0.2, 0.7, 0.6)
	for hz: float in [523.25, 659.25, 783.99, 1046.5]:
		SoundRecipes._tone(b, 0.6, hz, 1.2, 0.5, 0.35, 0.5)
	return _finish(_soft(b, 4500.0), 0.5)


## A lighthouse horn, far off: two low notes that swell and fade.
static func _foghorn(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(4.6)
	var raw: PackedFloat32Array = _blank(4.6)
	for note: int in 2:
		var hz: float = 110.0 if note == 0 else 98.0
		var start: float = 0.0 if note == 0 else 2.2
		var ph: float = 0.0
		for i: int in int(2.0 * RATE):
			var t: float = float(i) / RATE
			ph = fposmod(ph + hz * (1.0 + 0.01 * sin(TAU * 5.0 * t)) / float(RATE), 1.0)
			var env: float = smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(1.2, 2.0, t))
			raw[int((start + t) * RATE)] += (2.0 * ph - 1.0) * env
	var low: PackedFloat32Array = Synth.lowpass(raw, 420.0, RATE)
	var air: PackedFloat32Array = Synth.lowpass(Synth.noise(b.size(), rng), 900.0, RATE)
	for i: int in b.size():
		b[i] = low[i] + air[i] * 0.05 * absf(low[i])
	return _finish(b, 0.5)


## A clock tower strikes: three round bongs.
static func _clock_chime() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(3.6)
	for k: int in 3:
		_bell(b, float(k) * 0.95, 392.0, 1.3, 0.55, 0.7)
		_blip(b, float(k) * 0.95, 196.0, 1.0, 0.4, 0.4)
	return _finish(b, 0.5)


## A handyman sweeping: a soft brush across the ground, four strokes in two seconds. Seamless.
static func _sweep(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(2.0, rng, 1400.0, 5200.0)
	Synth.match_rms(out, 0.1, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var stroke: float = 0.5 + 0.5 * sin(TAU * 2.0 * t - 1.2)
		out[i] *= 0.15 + 0.85 * stroke * stroke
	return SoundRecipes._finish_rms(out, 0.07, 0.7)


# The five scenes of the story ride, one shot each, as the car passes -------------------

## The dragon breathes: a slow breath in, then a longer warm breath out with a deep rumble under it.
static func _story_dragon(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(4.2)
	var warm: PackedFloat32Array = Synth.lowpass(Synth.noise(b.size(), rng), 420.0, RATE)
	var hiss: PackedFloat32Array = Synth.highpass(Synth.lowpass(Synth.noise(b.size(), rng), 3200.0, RATE), 900.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var inhale: float = smoothstep(0.0, 1.1, t) * (1.0 - smoothstep(1.1, 1.5, t)) * 0.45
		var exhale: float = smoothstep(1.6, 2.2, t) * (1.0 - smoothstep(2.8, 4.1, t))
		var rumble: float = sin(TAU * 52.0 * t) * 0.25 * exhale * (0.7 + 0.3 * sin(TAU * 6.0 * t))
		b[i] = warm[i] * (inhale + exhale * 1.2) + hiss[i] * (inhale * 0.1 + exhale * 0.07) + rumble
	return _finish(b, 0.6)


## The moon scene: chimes in a falling and rising pattern, with long glassy tails.
static func _story_moon() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(4.4)
	var notes: Array[float] = [1318.5, 1568.0, 1760.0, 1318.5, 2093.0, 1760.0, 1568.0]
	var at: Array[float] = [0.0, 0.3, 0.7, 1.2, 1.6, 2.3, 2.9]
	for i: int in notes.size():
		_bell(b, at[i], notes[i], 1.4, 0.5, 0.5)
	return _finish(b, 0.45)


## The tea party: cups clinking, a pour, and a small music box phrase.
static func _story_tea(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(4.0)
	for t: float in [0.1, 0.45, 0.62, 1.9, 2.1, 3.0]:
		_blip(b, t, rng.randf_range(2900.0, 4300.0), 0.25, 0.04, rng.randf_range(0.25, 0.4))
		_blip(b, t, rng.randf_range(5200.0, 6400.0), 0.15, 0.02, 0.1)
	_puff(b, rng, 1.0, 0.7, 1800.0, 5000.0, 0.3, 0.16)
	var tune: Array[float] = [1046.5, 1318.5, 1568.0, 1318.5, 1174.7, 1046.5]
	for i: int in tune.size():
		_blip(b, 1.0 + float(i) * 0.22, tune[i], 0.5, 0.18, 0.3)
	return _finish(_soft(b, 6500.0), 0.45)


## The boat scene: water lapping in long waves, and two strokes of a ship's bell.
static func _story_boat(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(4.4)
	var wave: PackedFloat32Array = Synth.lowpass(Synth.noise(b.size(), rng), 1100.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var swell: float = 0.5 + 0.5 * sin(TAU * 0.45 * t - 1.0)
		b[i] = wave[i] * (0.15 + 0.85 * swell * swell) * smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(3.6, 4.4, t))
	_bell(b, 0.8, 660.0, 1.6, 0.8, 0.5)
	_bell(b, 2.4, 660.0, 1.6, 0.8, 0.4)
	return _finish(b, 0.5)


## The lantern finale: a warm, slow chord that opens like a lamp being lit.
static func _story_lanterns() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(5.0)
	var notes: Array[float] = [130.8, 196.0, 261.6, 329.6, 392.0, 493.9, 587.3]
	for k: int in notes.size():
		var hz: float = notes[k]
		var gain: float = 0.5 / (1.0 + 0.25 * float(k))
		for i: int in b.size():
			var t: float = float(i) / RATE
			var env: float = smoothstep(0.1 + 0.12 * float(k), 1.3 + 0.12 * float(k), t) * (1.0 - smoothstep(3.4, 5.0, t))
			b[i] += (sin(TAU * hz * t) + 0.3 * sin(TAU * hz * 2.003 * t) + sin(TAU * hz * 0.997 * t)) * 0.5 * env * gain
	_blip(b, 1.4, 1975.5, 1.2, 0.5, 0.06)
	_blip(b, 2.0, 2349.3, 1.2, 0.5, 0.05)
	return _finish(b, 0.45)


# The quiet attractions -------------------------------------------------------------

## A sine that glides from one pitch to another, added into buf. fm adds a wobble in Hz at wob_hz.
static func _glide(buf: PackedFloat32Array, at_s: float, len_s: float, from_hz: float, to_hz: float, wob_hz: float, fm: float, gain: float) -> void:
	var s0: int = int(at_s * RATE)
	var n: int = mini(int(len_s * RATE), buf.size() - s0)
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var u: float = float(i) / float(maxi(n, 1))
		var hz: float = lerpf(from_hz, to_hz, u) + fm * sin(TAU * wob_hz * t)
		phase += TAU * hz / float(RATE)
		buf[s0 + i] += sin(phase) * sin(PI * u) * gain


## A short brassy note: a few harmonics with a quick attack, added into buf.
static func _horn(buf: PackedFloat32Array, at_s: float, hz: float, len_s: float, gain: float) -> void:
	var s0: int = int(at_s * RATE)
	var n: int = mini(int(len_s * RATE), buf.size() - s0)
	for i: int in n:
		var t: float = float(i) / RATE
		var left: float = float(n - i) / RATE
		var env: float = minf(1.0, t / 0.03) * minf(1.0, left / 0.06)
		var tone: float = 0.0
		for h: int in range(1, 7):
			tone += sin(TAU * hz * float(h) * t) / float(h)
		buf[s0 + i] += tone * env * gain


## Haunted house: a low moan that rises and sinks, with the creak of a door under it. A little bigger than the rest.
static func _haunt_moan(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(3.2)
	var moan: PackedFloat32Array = _blank(3.2)
	_glide(moan, 0.2, 2.6, 150.0, 98.0, 4.5, 6.0, 0.6)
	_glide(moan, 0.2, 2.6, 300.0, 196.0, 4.5, 12.0, 0.25)
	var voiced: PackedFloat32Array = Synth.resonator(moan, 520.0, 5.0, RATE)
	for i: int in b.size():
		b[i] = moan[i] * 0.5 + voiced[i] * 0.35
	var creak: PackedFloat32Array = _blank(3.2)
	var s0: int = int(1.3 * RATE)
	var n: int = int(1.5 * RATE)
	var src: PackedFloat32Array = PackedFloat32Array()
	src.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var pulse: float = fposmod(t * (22.0 + 10.0 * sin(TAU * 0.7 * t)), 1.0)
		src[i] = (1.0 if pulse < 0.18 else 0.0) * (0.5 + 0.5 * rng.randf())
	var wood: PackedFloat32Array = Synth.resonator(src, 900.0, 9.0, RATE)
	for i: int in n:
		var u: float = float(i) / float(n)
		creak[s0 + i] = wood[i] * sin(PI * u) * 0.5
	for i: int in b.size():
		b[i] += creak[i]
	return _finish(_soft(b, 2600.0), 0.6)


## Fun house: a rubber boing that wobbles down, then a squeaky toy.
static func _fun_boing(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.5)
	_glide(b, 0.0, 0.7, 520.0, 130.0, 22.0, 90.0, 0.7)
	_glide(b, 0.0, 0.7, 1040.0, 260.0, 22.0, 180.0, 0.2)
	_glide(b, 0.85, 0.09, 1500.0, 2100.0, 0.0, 0.0, 0.2)
	_glide(b, 1.0, 0.1, 1900.0, 2500.0, 0.0, 0.0, 0.16)
	return _finish(_soft(b, 4200.0), 0.4)


## The 3D cinema: a projector flutter that slows, and a soft low sting.
static func _cinema_reel(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(2.2)
	var at: float = 0.05
	var gap: float = 0.04
	while at < 1.3:
		_puff(b, rng, at, 0.02, 600.0, 3200.0, 0.006, 0.5)
		at += gap
		gap *= 1.07
	for i: int in b.size():
		var t: float = float(i) / RATE
		b[i] += sin(TAU * 96.0 * t) * 0.12 * (1.0 - smoothstep(0.9, 1.5, t))
	_blip(b, 1.35, 110.0, 0.8, 0.22, 0.5)
	_blip(b, 1.35, 165.0, 0.8, 0.2, 0.3)
	_blip(b, 1.35, 55.0, 0.8, 0.3, 0.3)
	return _finish(_soft(b, 3000.0), 0.35)


## Mini golf: a tap on a ball, a soft roll, a drop into the cup.
static func _golf_putt(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.8)
	_blip(b, 0.05, 1250.0, 0.05, 0.012, 0.9)
	_blip(b, 0.05, 640.0, 0.06, 0.02, 0.6)
	_puff(b, rng, 0.05, 0.03, 800.0, 5000.0, 0.006, 0.6)
	_puff(b, rng, 0.15, 0.9, 300.0, 1400.0, 0.5, 0.12)
	_blip(b, 1.1, 330.0, 0.18, 0.04, 0.5)
	_blip(b, 1.18, 495.0, 0.22, 0.05, 0.3)
	_puff(b, rng, 1.1, 0.04, 400.0, 3000.0, 0.008, 0.3)
	return _finish(_soft(b, 4500.0), 0.35)


## The hedge maze: a gust through leaves and a small bird.
static func _hedge_rustle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(2.4)
	var leaves: PackedFloat32Array = Synth.highpass(Synth.lowpass(Synth.noise(b.size(), rng), 6500.0, RATE), 1800.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var gust: float = sin(PI * clampf(t / 1.5, 0.0, 1.0))
		var flutter: float = 0.55 + 0.45 * sin(TAU * 9.0 * t + 1.7 * sin(TAU * 1.3 * t))
		b[i] = leaves[i] * gust * gust * flutter * 0.7
	_glide(b, 1.45, 0.08, 2600.0, 3400.0, 0.0, 0.0, 0.22)
	_glide(b, 1.58, 0.1, 3100.0, 2500.0, 0.0, 0.0, 0.2)
	_glide(b, 1.75, 0.07, 2700.0, 3500.0, 0.0, 0.0, 0.18)
	return _finish(_soft(b, 5200.0), 0.3)


## The circus tent: a drum roll, a little horn call, a cymbal. A little bigger than the rest.
static func _circus_fanfare(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(3.4)
	var at: float = 0.0
	var gap: float = 0.07
	while at < 0.9:
		_puff(b, rng, at, 0.05, 700.0, 4500.0, 0.012, 0.4 + 0.5 * at)
		at += gap
		gap = maxf(gap * 0.97, 0.04)
	var notes: Array[Array] = [[1.0, 293.66, 0.16], [1.2, 369.99, 0.16], [1.4, 440.0, 0.16], [1.65, 587.33, 0.7], [2.45, 440.0, 0.14], [2.62, 587.33, 0.7]]
	for nt: Array in notes:
		_horn(b, float(nt[0]), float(nt[1]), float(nt[2]), 0.3)
	_puff(b, rng, 1.65, 0.12, 400.0, 3000.0, 0.03, 0.5)
	_puff(b, rng, 2.62, 0.7, 2500.0, 9000.0, 0.35, 0.35)
	_blip(b, 2.62, 73.0, 0.5, 0.15, 0.5)
	return _finish(_soft(b, 4000.0), 0.55)


## The spiral slide: a whoosh that falls in pitch as the rider spins down, a squeak and a soft landing.
static func _slide_whoosh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.8)
	var n: int = int(1.2 * RATE)
	var src: PackedFloat32Array = Synth.noise(n, rng)
	var low: PackedFloat32Array = Synth.resonator(src, 1000.0, 3.0, RATE)
	var high: PackedFloat32Array = Synth.resonator(src, 2600.0, 3.0, RATE)
	for i: int in n:
		var u: float = float(i) / float(n)
		var mix: float = u
		b[i] += (high[i] * (1.0 - mix) + low[i] * mix) * sin(PI * u) * 0.6
	_glide(b, 0.2, 0.9, 2300.0, 1500.0, 7.0, 200.0, 0.06)
	_puff(b, rng, 1.2, 0.2, 60.0, 500.0, 0.06, 0.4)
	return _finish(_soft(b, 4200.0), 0.35)


# Riders -----------------------------------------------------------------------------

## One voice: a saw wave that jumps up, then falls, run through two vowel resonances. Added into buf.
static func _shout(buf: PackedFloat32Array, rng: RandomNumberGenerator, at_s: float, len_s: float, hz: float, fall: float, f1: float, f2: float, gain: float) -> void:
	var s0: int = int(at_s * RATE)
	var n: int = mini(int(len_s * RATE), buf.size() - s0)
	if n <= 8:
		return
	var src: PackedFloat32Array = PackedFloat32Array()
	src.resize(n)
	var p1: float = 0.0
	var p2: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var u: float = float(i) / float(n)
		var f: float = hz * (0.8 + 0.2 * smoothstep(0.0, 0.2, t)) * (1.0 - fall * smoothstep(0.45, 1.0, u))
		f *= 1.0 + 0.025 * sin(TAU * 6.0 * t) * smoothstep(0.1, 0.4, t)
		p1 = fposmod(p1 + f / float(RATE), 1.0)
		p2 = fposmod(p2 + f * 1.007 / float(RATE), 1.0)
		src[i] = (p1 + p2 - 1.0) + rng.randf_range(-0.08, 0.08)
	var a: PackedFloat32Array = Synth.resonator(src, f1, 5.0, RATE)
	var b: PackedFloat32Array = Synth.resonator(src, f2, 6.0, RATE)
	for i: int in n:
		var u: float = float(i) / float(n)
		var env: float = smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.7, 1.0, u)) * (0.85 + 0.15 * sin(TAU * 3.0 * float(i) / RATE))
		buf[s0 + i] += (a[i] + 0.7 * b[i]) * env * gain


## A full train screaming, three voices: a man, a woman and a child, a little apart, long.
static func _scream_group(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(2.6)
	_shout(b, rng, 0.0, 2.1, 480.0, 0.45, 850.0, 1500.0, 1.0)
	_shout(b, rng, 0.12, 2.2, 690.0, 0.5, 950.0, 1900.0, 0.9)
	_shout(b, rng, 0.27, 1.9, 900.0, 0.4, 1100.0, 2400.0, 0.7)
	_shout(b, rng, 0.5, 1.7, 600.0, 0.55, 900.0, 1700.0, 0.5)
	return _finish(_soft(b, 5500.0), 0.5)


## A higher, thinner scream of two voices for a smaller drop or a rider or two.
static func _scream_high(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.5)
	_shout(b, rng, 0.0, 1.2, 820.0, 0.35, 1100.0, 2200.0, 1.0)
	_shout(b, rng, 0.09, 1.1, 1020.0, 0.4, 1200.0, 2500.0, 0.7)
	return _finish(_soft(b, 5500.0), 0.5)


## A yelp: two short cries, for a little lift of air.
static func _scream_short(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.9)
	_shout(b, rng, 0.0, 0.55, 700.0, 0.5, 950.0, 1900.0, 1.0)
	_shout(b, rng, 0.1, 0.5, 880.0, 0.45, 1050.0, 2200.0, 0.7)
	return _finish(_soft(b, 5500.0), 0.45)


## Laughter for gentle rides: a run of "ha" from two voices, softer and softer.
static func _giggle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.7)
	for voice: int in 2:
		var hz: float = 300.0 if voice == 0 else 470.0
		for k: int in 6:
			var at: float = 0.05 + float(k) * 0.19 + float(voice) * 0.07 + rng.randf_range(-0.012, 0.012)
			var hit: PackedFloat32Array = _blank(0.14)
			_shout(hit, rng, 0.0, 0.14, hz * (1.0 - 0.03 * float(k)), 0.12, 780.0, 1250.0, 1.0)
			var s0: int = int(at * RATE)
			for i: int in hit.size():
				if s0 + i < b.size():
					b[s0 + i] += hit[i] * pow(0.82, float(k)) * (1.0 if voice == 0 else 0.7)
	return _finish(_soft(b, 4800.0), 0.3)


# Party, building and night ---------------------------------------------------------

## The win fanfare, about three seconds: a rising horn call, a long held chord, a drum, a cymbal and bells.
static func _fanfare_big(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(3.4)
	var call: Array[Array] = [[0.0, 261.63, 0.2], [0.22, 392.0, 0.2], [0.44, 523.25, 0.2], [0.7, 659.25, 0.3], [1.05, 587.33, 0.18], [1.25, 783.99, 0.2]]
	for nt: Array in call:
		_horn(b, float(nt[0]), float(nt[1]), float(nt[2]), 0.3)
	for hz: float in [261.63, 329.63, 392.0, 523.25, 659.25]:
		_horn(b, 1.5, hz, 1.5, 0.16)
	_blip(b, 0.0, 98.0, 0.5, 0.12, 0.8)
	_blip(b, 1.5, 98.0, 0.9, 0.2, 0.8)
	_puff(b, rng, 1.5, 1.6, 2500.0, 9000.0, 0.5, 0.3)
	for k: int in 5:
		_bell(b, 1.9 + float(k) * 0.12, 1046.5 * pow(1.2599, float(k)), 0.7, 0.2, 0.12)
	return _finish(_soft(b, 4500.0), 0.6)


## A small celebration: three soft bells climbing and a light shimmer. Kind when heard often.
static func _fanfare_small(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.3)
	var notes: Array[float] = [392.0, 523.25, 659.25]
	for i: int in notes.size():
		_bell(b, float(i) * 0.14, notes[i], 0.7, 0.2, 0.45)
		_horn(b, float(i) * 0.14, notes[i], 0.16, 0.08)
	_bell(b, 0.46, 1046.5, 0.8, 0.25, 0.2)
	_bell(b, 0.46, 783.99, 0.8, 0.25, 0.2)
	return _finish(_soft(b, 5000.0), 0.35)


## One piece of a wall row. It is played at rising pitches, one per piece: a small wooden marimba tap.
static func _piece(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.22)
	_blip(b, 0.0, 523.25, 0.2, 0.07, 0.8)
	_blip(b, 0.0, 1568.0, 0.08, 0.02, 0.25)
	_puff(b, rng, 0.0, 0.015, 1500.0, 5000.0, 0.004, 0.2)
	return _finish(_soft(b, 4500.0), 0.3)


## A roof set on its walls: a soft thump and three falling sparkles.
static func _roof_set(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.7)
	_blip(b, 0.0, 150.0, 0.3, 0.09, 0.9)
	_puff(b, rng, 0.0, 0.1, 100.0, 900.0, 0.03, 0.4)
	_bell(b, 0.08, 1318.5, 0.5, 0.12, 0.25)
	_bell(b, 0.18, 1046.5, 0.5, 0.12, 0.22)
	_bell(b, 0.28, 783.99, 0.5, 0.14, 0.2)
	return _finish(_soft(b, 4500.0), 0.3)


## A door: two knocks on wood and a small latch.
static func _door_knock(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.6)
	for at: float in [0.0, 0.14]:
		_blip(b, at, 330.0, 0.1, 0.03, 0.9)
		_blip(b, at, 760.0, 0.06, 0.015, 0.4)
		_puff(b, rng, at, 0.02, 400.0, 3000.0, 0.006, 0.4)
	_puff(b, rng, 0.36, 0.02, 2500.0, 7000.0, 0.005, 0.35)
	_blip(b, 0.36, 1900.0, 0.05, 0.01, 0.2)
	return _finish(_soft(b, 4500.0), 0.3)


## A tree or a brush of paint: a leafy rustle and a small pop that rises.
static func _paint_pop(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.3)
	_puff(b, rng, 0.0, 0.2, 1800.0, 6000.0, 0.05, 0.5)
	_glide(b, 0.02, 0.08, 500.0, 900.0, 0.0, 0.0, 0.6)
	return _finish(_soft(b, 5000.0), 0.28)


## Swapping a path look: two light ticks.
static func _swap_click(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.2)
	_blip(b, 0.0, 880.0, 0.08, 0.02, 0.8)
	_blip(b, 0.07, 1174.7, 0.1, 0.03, 0.8)
	return _finish(_soft(b, 4500.0), 0.3)


## Undo: two notes that step back down, soft.
static func _undo_back(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.4)
	_blip(b, 0.0, 784.0, 0.18, 0.06, 0.8)
	_blip(b, 0.09, 587.33, 0.25, 0.09, 0.8)
	return _finish(_soft(b, 3500.0), 0.28)


## A refusal that is soft: two low rounded notes, no buzz.
static func _soft_no(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.45)
	_glide(b, 0.0, 0.2, 262.0, 255.0, 0.0, 0.0, 0.7)
	_glide(b, 0.14, 0.28, 220.0, 205.0, 0.0, 0.0, 0.7)
	return _finish(_soft(b, 1500.0), 0.3)


## The night under the park: a very low, airy bed that breathes slowly. Loops.
static func _night_air(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = SoundRecipes._bed(4.0, rng, 90.0, 700.0)
	var sway: PackedFloat32Array = SoundRecipes._wobble(b.size(), rng, 0.8, 0.5)
	for i: int in b.size():
		b[i] *= sway[i]
	Synth.match_rms(b, 0.06, 1.0)
	return _finish(b, 0.4)


## An owl, far off: a long hoot, then two short ones.
static func _owl(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.9)
	_glide(b, 0.0, 0.45, 430.0, 380.0, 0.0, 0.0, 0.7)
	_glide(b, 0.9, 0.22, 430.0, 390.0, 0.0, 0.0, 0.6)
	_glide(b, 1.25, 0.4, 430.0, 360.0, 0.0, 0.0, 0.6)
	return _finish(_soft(b, 1200.0), 0.3)


# Scenery that comes alive, and the mister ---------------------------------------------

## A rooster at dawn: five calls, the last long and wavering. Far away and thin.
static func _rooster(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(2.2)
	_shout(b, rng, 0.0, 0.2, 560.0, 0.1, 1100.0, 2300.0, 0.8)
	_shout(b, rng, 0.26, 0.14, 720.0, 0.0, 1100.0, 2300.0, 0.7)
	_shout(b, rng, 0.46, 0.34, 900.0, 0.0, 1200.0, 2600.0, 0.9)
	_shout(b, rng, 0.9, 0.18, 800.0, 0.2, 1100.0, 2400.0, 0.7)
	_shout(b, rng, 1.14, 0.8, 760.0, 0.45, 1000.0, 2300.0, 0.9)
	return _finish(_soft(b, 4200.0), 0.4)


## A cow: one long low moo that swells and sinks.
static func _moo(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.6)
	_shout(b, rng, 0.05, 1.4, 150.0, 0.4, 450.0, 950.0, 1.0)
	return _finish(_soft(b, 1800.0), 0.4)


## A fountain tapped: a big burst of water and drops coming down.
static func _fountain_burst(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.6)
	_puff(b, rng, 0.0, 1.1, 600.0, 7000.0, 0.3, 0.9)
	_blip(b, 0.0, 120.0, 0.3, 0.08, 0.5)
	for k: int in 9:
		_blip(b, 0.3 + float(k) * 0.1 + rng.randf_range(0.0, 0.04), rng.randf_range(1400.0, 2600.0), 0.05, 0.012, 0.18)
	return _finish(_soft(b, 6000.0), 0.4)


## A few leaves coming down from a tapped tree.
static func _leaf_fall(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.0)
	for k: int in 4:
		_puff(b, rng, 0.05 + float(k) * 0.17, 0.2, 1800.0, 6000.0, 0.05, 0.5 - 0.08 * float(k))
	return _finish(_soft(b, 5000.0), 0.3)


## The sails of a windmill spinning fast: a soft whoosh that beats.
static func _sail_whirl(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.8)
	var air: PackedFloat32Array = Synth.lowpass(Synth.noise(b.size(), rng), 900.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		b[i] = air[i] * sin(PI * t / 1.8) * (0.55 + 0.45 * sin(TAU * 7.0 * t))
	return _finish(_soft(b, 1500.0), 0.3)


## A fine mist on a hot day: a very soft high hiss. Loops.
static func _mister_hiss(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = SoundRecipes._bed(3.0, rng, 2500.0, 9000.0)
	Synth.match_rms(b, 0.05, 1.0)
	return _finish(b, 0.35)


# Track effects (FEATURES F20) -----------------------------------------------------------

## Water jets: six nozzles fire one after another in a bright burst, then the water falls back in drops and a
## splash. Bright and sharp, where the fountain burst is a low swell.
static func _fx_jets(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.6)
	for k: int in 6:
		var at: float = float(k) * 0.045
		_puff(b, rng, at, 0.22, 2500.0, 9000.0, 0.07, 0.75)
		_blip(b, at, 900.0 + float(k) * 140.0, 0.12, 0.04, 0.22)
	for k: int in 14:
		_blip(b, 0.35 + rng.randf_range(0.0, 0.7), rng.randf_range(2200.0, 4600.0), 0.03, 0.007, 0.16)
	_puff(b, rng, 0.55, 0.5, 600.0, 5000.0, 0.15, 0.45)
	return _finish(_soft(b, 9000.0), 0.55)


## Fog: a long soft hiss that swells and fades.
static func _fx_fog(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.8)
	_puff(b, rng, 0.0, 1.7, 900.0, 6000.0, 0.7, 1.0)
	for i: int in b.size():
		b[i] *= sin(PI * float(i) / float(b.size()))
	return _finish(_soft(b, 5000.0), 0.4)


## Confetti: a pop and a shower of tiny ticks.
static func _fx_confetti(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.2)
	_blip(b, 0.0, 180.0, 0.12, 0.03, 0.8)
	_puff(b, rng, 0.0, 0.08, 400.0, 6000.0, 0.02, 0.8)
	for k: int in 16:
		_blip(b, 0.1 + rng.randf_range(0.0, 0.9), rng.randf_range(2200.0, 4200.0), 0.02, 0.005, 0.15)
	return _finish(_soft(b, 6000.0), 0.5)


## Light rings: a bright rising shimmer.
static func _fx_rings(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.2)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5, 1318.5]
	for k: int in notes.size():
		_blip(b, float(k) * 0.08, notes[k], 0.7, 0.18, 0.5)
	return _finish(_soft(b, 5000.0), 0.45)


## Sound box, horn: a train horn, two notes together.
static func _fx_horn(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.3)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 0.05) * exp(-maxf(0.0, t - 0.6) / 0.15)
		var v: float = 0.0
		for h: int in range(1, 6):
			v += (sin(TAU * 311.0 * float(h) * t) + sin(TAU * 392.0 * float(h) * t)) / float(h)
		b[i] = v * env
	return _finish(_soft(b, 2600.0), 0.5)


## Sound box, whoosh: air going by.
static func _fx_whoosh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.0)
	_puff(b, rng, 0.0, 0.9, 300.0, 3500.0, 0.3, 1.0)
	for i: int in b.size():
		b[i] *= sin(PI * pow(float(i) / float(b.size()), 0.7))
	return _finish(_soft(b, 3500.0), 0.5)


## Sound box, roar: a friendly low beast.
static func _fx_roar(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.6)
	_shout(b, rng, 0.05, 1.3, 95.0, 0.3, 380.0, 900.0, 1.0)
	_puff(b, rng, 0.05, 1.2, 200.0, 1200.0, 0.8, 0.25)
	return _finish(_soft(b, 2200.0), 0.55)


## Sound box, chimes: bells falling in a row.
static func _fx_chimes(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(2.0)
	var notes: Array[float] = [1318.5, 1046.5, 880.0, 783.99, 659.25]
	for k: int in notes.size():
		_blip(b, float(k) * 0.16, notes[k], 1.0, 0.3, 0.5)
		_blip(b, float(k) * 0.16, notes[k] * 2.0, 0.5, 0.1, 0.12)
	return _finish(_soft(b, 6000.0), 0.45)
