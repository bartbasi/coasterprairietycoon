# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SoundRecipes
extends RefCounted
## Recipes for the ride, weather, water and event sounds. Each one returns a
## sample buffer at RATE. Loops are seamless: noise is cross faded with equal
## power, and tones and pulses repeat a whole number of times in the loop.
## All noise comes from the generator the caller passes in, so every run
## makes the same sound.

const RATE: int = 22050
const LOOP_PEAK: float = 0.7
const UI_PEAK: float = 0.5
## Loudness of every track rumble.
const RUMBLE_RMS: float = 0.16
## The two big coasters, steel and wood, are louder at the source.
const STRONG_RUMBLE_RMS: float = 0.22

## Sounds made here that loop.
const LOOPS: PackedStringArray = [
	"wind", "rumble_steel", "rumble_wood", "rumble_mine", "rumble_flume", "rumble_bobsled",
	"whine", "brake", "belt", "chain_wood", "rain", "hush", "birds", "crickets", "fountain", "waterfall",
]
## Sounds made here that play once.
const SHOTS: PackedStringArray = ["scream", "thunder", "award", "research", "broken", "trained", "lose", "connect"]


static func names() -> PackedStringArray:
	var out: PackedStringArray = LOOPS.duplicate()
	out.append_array(SHOTS)
	return out


static func make(name: String, rng: RandomNumberGenerator) -> PackedFloat32Array:
	match name:
		"wind": return _wind(rng)
		"rumble_steel": return _rumble_steel(rng)
		"rumble_wood": return _rumble_wood(rng)
		"rumble_mine": return _rumble_mine(rng)
		"rumble_flume": return _rumble_flume(rng)
		"rumble_bobsled": return _rumble_bobsled(rng)
		"whine": return _whine()
		"brake": return _brake(rng)
		"belt": return _belt(rng)
		"chain_wood": return _chain_wood(rng)
		"rain": return _rain(rng)
		"hush": return _hush(rng)
		"birds": return _birds()
		"crickets": return _crickets()
		"fountain": return _fountain(rng)
		"waterfall": return _waterfall(rng)
		"scream": return _scream(rng)
		"thunder": return _thunder(rng)
		"award": return _award()
		"research": return _research()
		"broken": return _broken(rng)
		"trained": return _trained()
		"lose": return _lose()
		"connect": return _connect()
	return PackedFloat32Array()


# Helpers -------------------------------------------------------------------

static func _blank(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## Noise between lo and hi Hz as a seamless loop. lo of 0 means no high pass.
static func _bed(seconds: float, rng: RandomNumberGenerator, lo: float, hi: float) -> PackedFloat32Array:
	var fade: int = int(0.2 * RATE)
	var raw: PackedFloat32Array = Synth.noise(int(seconds * RATE) + fade, rng)
	var band: PackedFloat32Array = Synth.lowpass(raw, hi, RATE)
	if lo > 0.0:
		band = Synth.highpass(band, lo, RATE)
	var out: PackedFloat32Array = Synth.crossfade_loop_power(band, fade)
	Synth.remove_dc(out)
	return out


## A slow, uneven swell for a loop: 1 plus a little low-passed noise, so the level wanders without ever
## repeating a beat. Seamless over count samples.
static func _wobble(count: int, rng: RandomNumberGenerator, cutoff: float, depth: float) -> PackedFloat32Array:
	# Its own generator, so the sounds made after it come out as they always did.
	var own: RandomNumberGenerator = RandomNumberGenerator.new()
	own.seed = rng.seed + 7001 + count + int(cutoff * 100.0)
	var fade: int = int(0.2 * RATE)
	var raw: PackedFloat32Array = Synth.lowpass(Synth.noise(count + fade, own), cutoff, RATE)
	var loop: PackedFloat32Array = Synth.crossfade_loop_power(raw, fade)
	Synth.remove_dc(loop)
	var p: float = maxf(Synth.peak(loop), 0.000001)
	for i: int in loop.size():
		loop[i] = 1.0 + loop[i] * depth / p
	return loop


## A soft tone with a quick attack and an exponential fade, added into buf.
static func _tone(buf: PackedFloat32Array, start_s: float, hz: float, len_s: float, tau: float, gain: float, harm2: float = 0.0) -> void:
	var s0: int = int(start_s * RATE)
	var n: int = mini(int(len_s * RATE), buf.size() - s0)
	for i: int in n:
		var t: float = float(i) / RATE
		var env: float = minf(1.0, t / 0.004) * exp(-t / tau)
		var left: float = float(n - i) / RATE
		env *= minf(1.0, left / 0.01)
		var v: float = sin(TAU * hz * t)
		if harm2 > 0.0:
			v += harm2 * sin(TAU * 2.0 * hz * t)
		buf[s0 + i] += v * env * gain


## Adds snip into buf at sample at, wrapping round the end so loops stay seamless.
static func _wrap_add(buf: PackedFloat32Array, snip: PackedFloat32Array, at: int, gain: float) -> void:
	var n: int = buf.size()
	for i: int in snip.size():
		buf[(at + i) % n] += snip[i] * gain


## One knock: a low tone and a burst of noise. hz is the tone, grit the high pass in Hz.
static func _knock(rng: RandomNumberGenerator, hz: float, tone_tau: float, noise_tau: float, grit: float) -> PackedFloat32Array:
	var n: int = int(0.06 * RATE)
	var burst: PackedFloat32Array = Synth.highpass(Synth.noise(n, rng), grit, RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var left: float = float(n - i) / RATE
		out[i] = (sin(TAU * hz * t) * exp(-t / tone_tau) * 0.8 + burst[i] * exp(-t / noise_tau) * 1.1) * minf(1.0, t / 0.0008) * minf(1.0, left / 0.006)
	return out


## Sets the loudness (RMS) so every track rumble sits at the same level, unless the peak limit comes first.
static func _finish_rms(buf: PackedFloat32Array, rms: float, peak_cap: float) -> PackedFloat32Array:
	Synth.remove_dc(buf)
	Synth.match_rms(buf, rms, peak_cap)
	return buf


static func _finish(buf: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	Synth.remove_dc(buf)
	Synth.normalize(buf, peak)
	return buf


# Ride sounds ---------------------------------------------------------------

## Broad moving air. Pitch scale brightens it as the train speeds up.
static func _wind(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _bed(4.0, rng, 120.0, 2600.0)
	var top: PackedFloat32Array = _bed(4.0, rng, 1500.0, 6000.0)
	Synth.match_rms(out, 0.16, 1.0)
	Synth.match_rms(top, 0.05, 1.0)
	var gusts: PackedFloat32Array = _wobble(out.size(), rng, 0.6, 0.22)
	for i: int in out.size():
		out[i] = (out[i] + top[i]) * 0.8 * gusts[i]
	return _finish(out, 0.6)


## Steel track: a smooth hum and a clear hiss over it, with a thin singing note in the rail. No knocks at all.
static func _rumble_steel(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var low: PackedFloat32Array = _bed(2.0, rng, 40.0, 320.0)
	var hiss: PackedFloat32Array = _bed(2.0, rng, 1800.0, 6500.0)
	Synth.match_rms(low, 0.12, 1.0)
	Synth.match_rms(hiss, 0.08, 1.0)
	for i: int in low.size():
		var t: float = float(i) / RATE
		var sing: float = sin(TAU * 1320.0 * t + 0.4 * sin(TAU * 3.0 * t)) * 0.012 * (0.6 + 0.4 * sin(TAU * 1.0 * t))
		low[i] = low[i] * (0.92 + 0.08 * sin(TAU * 4.0 * t)) + hiss[i] + 0.07 * sin(TAU * 96.0 * t) + 0.04 * sin(TAU * 192.0 * t) + sing
	return _finish_rms(low, STRONG_RUMBLE_RMS, 0.9)


## Wooden track: a dull bed, a hard rattle of every board joint, and the long creak of the timbers.
static func _rumble_wood(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _bed(2.0, rng, 50.0, 260.0)
	Synth.match_rms(out, 0.08, 1.0)
	var count: int = 34
	for k: int in count:
		var jitter: float = rng.randf_range(-0.012, 0.012)
		var at: int = int((float(k) / float(count) * 2.0 + jitter + 2.0) * RATE) % out.size()
		_wrap_add(out, _knock(rng, 130.0, 0.014, 0.006, 900.0), at, rng.randf_range(0.5, 1.0) * 0.55)
	# Three creaks: a rough note that slides a little, like a loaded beam.
	var creak_at: Array[float] = [0.1, 0.8, 1.45]
	var creak_hz: Array[float] = [190.0, 240.0, 215.0]
	for c: int in 3:
		var len_n: int = int(0.42 * RATE)
		var snip: PackedFloat32Array = PackedFloat32Array()
		snip.resize(len_n)
		var ph: float = 0.0
		for i: int in len_n:
			var t: float = float(i) / RATE
			var f: float = creak_hz[c] * (1.0 + 0.18 * t / 0.42) * (1.0 + 0.04 * sin(TAU * 31.0 * t))
			ph = fposmod(ph + f / float(RATE), 1.0)
			var saw: float = 2.0 * ph - 1.0
			var env: float = sin(PI * t / 0.42)
			snip[i] = saw * env * env * (0.6 + 0.4 * sin(TAU * 47.0 * t))
		snip = Synth.lowpass(snip, 1500.0, RATE)
		_wrap_add(out, snip, int(creak_at[c] * RATE), 0.2)
	# The knocks are sharp. Round them off, so the loop is as loud as the steel one without clipping.
	for i: int in out.size():
		out[i] = tanh(out[i] * 2.2) / 2.2
	return _finish_rms(out, STRONG_RUMBLE_RMS, 0.9)


## Mine and mouse cars: a rough, rattling grind.
static func _rumble_mine(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _bed(2.0, rng, 60.0, 750.0)
	Synth.match_rms(out, 0.15, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] *= 0.7 + 0.3 * sin(TAU * 13.0 * t) * sin(TAU * 7.0 * t + 0.6)
	for k: int in 12:
		var at: int = int((float(k) / 12.0 * 2.0 + rng.randf_range(-0.02, 0.02) + 2.0) * RATE) % out.size()
		_wrap_add(out, _knock(rng, 90.0, 0.02, 0.01, 500.0), at, rng.randf_range(0.4, 0.9) * 0.25)
	return _finish_rms(out, RUMBLE_RMS, 0.85)


## Water trough: a broad, steady rush that swells slowly.
static func _rumble_flume(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _bed(2.0, rng, 140.0, 3200.0)
	var top: PackedFloat32Array = _bed(2.0, rng, 1800.0, 6500.0)
	Synth.match_rms(out, 0.15, 1.0)
	Synth.match_rms(top, 0.05, 1.0)
	var swell: PackedFloat32Array = _wobble(out.size(), rng, 3.0, 0.2)
	for i: int in out.size():
		out[i] = (out[i] + top[i]) * 0.85 * swell[i]
	return _finish_rms(out, RUMBLE_RMS, 0.85)


## Bobsled: runners hissing on a channel, over a low drone.
static func _rumble_bobsled(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var hiss: PackedFloat32Array = _bed(2.0, rng, 900.0, 5200.0)
	var low: PackedFloat32Array = _bed(2.0, rng, 40.0, 220.0)
	Synth.match_rms(hiss, 0.1, 1.0)
	Synth.match_rms(low, 0.1, 1.0)
	for i: int in hiss.size():
		var t: float = float(i) / RATE
		hiss[i] = hiss[i] * (0.75 + 0.25 * sin(TAU * 17.0 * t)) + low[i]
	return _finish_rms(hiss, RUMBLE_RMS, 0.85)


## Launch motors: a clean rising whine. Pitch scale follows the speed.
static func _whine() -> PackedFloat32Array:
	var out: PackedFloat32Array = _blank(1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] = sin(TAU * 600.0 * t + 0.5 * sin(TAU * 6.0 * t)) * 0.5 + sin(TAU * 1200.0 * t) * 0.18 + sin(TAU * 300.0 * t) * 0.12
	return _finish(out, 0.4)


## Brakes: air hiss with a faint squeal.
static func _brake(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _bed(2.0, rng, 2200.0, 7000.0)
	Synth.match_rms(out, 0.12, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var squeal: float = sin(TAU * 1760.0 * t + 2.0 * sin(TAU * 7.0 * t)) * 0.06 * (0.6 + 0.4 * sin(TAU * 3.0 * t))
		out[i] = out[i] * (0.85 + 0.15 * sin(TAU * 2.0 * t)) + squeal
	return _finish(out, 0.8)


## A water ride lift: a conveyor, a low hum and soft ticks.
static func _belt(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _bed(2.0, rng, 40.0, 220.0)
	Synth.match_rms(out, 0.12, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] += sin(TAU * 60.0 * t) * 0.05
	for k: int in 12:
		_wrap_add(out, _knock(rng, 200.0, 0.01, 0.006, 600.0), int(float(k) / 12.0 * float(out.size())), 0.25)
	return _finish(out, 0.5)


## A heavier lift chain for wood and mine lifts. Three slow, heavy clacks in a second, so they can be counted.
static func _chain_wood(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _blank(1.0)
	for k: int in 3:
		var sway: float = 0.85 + 0.15 * float((k * 2) % 3) / 2.0
		_wrap_add(out, _knock(rng, 120.0, 0.035, 0.016, 450.0), int((float(k) / 3.0 + 0.02) * RATE), sway)
		_wrap_add(out, _knock(rng, 260.0, 0.012, 0.006, 1200.0), int((float(k) / 3.0 + 0.022) * RATE), 0.45)
	return _finish(out, 0.8)


## Screams: two voices, a saw wave run through three vowel resonances.
static func _scream(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n: int = int(1.7 * RATE)
	var mix: PackedFloat32Array = _blank(1.7)
	for voice: int in 2:
		var scale: float = 1.0 if voice == 0 else 1.34
		var delay: float = 0.0 if voice == 0 else 0.14
		var src: PackedFloat32Array = _blank(1.7)
		var p1: float = 0.0
		var p2: float = 0.0
		for i: int in n:
			var t: float = float(i) / RATE - delay
			if t < 0.0:
				continue
			var f: float = 560.0 + 420.0 * smoothstep(0.0, 0.25, t) - 220.0 * smoothstep(0.5, 1.7, t)
			f *= scale * (1.0 + 0.025 * sin(TAU * 6.0 * t) * smoothstep(0.1, 0.5, t))
			p1 = fposmod(p1 + f / float(RATE), 1.0)
			p2 = fposmod(p2 + f * 1.007 / float(RATE), 1.0)
			src[i] = (p1 + p2 - 1.0) + rng.randf_range(-0.06, 0.06)
		var a: PackedFloat32Array = Synth.resonator(src, 900.0, 5.0, RATE)
		var b: PackedFloat32Array = Synth.resonator(src, 1700.0, 6.0, RATE)
		var c: PackedFloat32Array = Synth.resonator(src, 2800.0, 8.0, RATE)
		for i: int in n:
			var t: float = float(i) / RATE - delay
			if t < 0.0:
				continue
			var env: float = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(1.1, 1.7 - delay, t)) * (0.85 + 0.15 * sin(TAU * 3.0 * t))
			mix[i] += (a[i] + 0.7 * b[i] + 0.3 * c[i]) * env * (1.0 if voice == 0 else 0.7)
	# Last 30 ms fade to a clean end.
	var f_n: int = int(0.03 * RATE)
	for i: int in f_n:
		mix[n - 1 - i] *= float(i) / float(f_n)
	return _finish(mix, 0.5)


# Weather -------------------------------------------------------------------

## Steady rain: a hiss with a patter of drops over it.
static func _rain(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var hiss: PackedFloat32Array = _bed(3.0, rng, 1200.0, 7500.0)
	Synth.match_rms(hiss, 0.12, 1.0)
	var fade: int = int(0.2 * RATE)
	var raw: PackedFloat32Array = Synth.noise(int(3.0 * RATE) + fade, rng)
	for i: int in raw.size():
		var x: float = raw[i]
		raw[i] = signf(x) * pow(absf(x), 10.0)
	var patter: PackedFloat32Array = Synth.crossfade_loop_power(Synth.lowpass(raw, 3500.0, RATE), fade)
	Synth.match_rms(patter, 0.05, 1.0)
	for i: int in hiss.size():
		hiss[i] += patter[i]
	return _finish(hiss, 0.65)


## One roll of far thunder. It swells for about a second, so it never startles.
static func _thunder(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n: int = int(6.0 * RATE)
	var raw: PackedFloat32Array = Synth.noise(n, rng)
	var low: PackedFloat32Array = Synth.lowpass(Synth.lowpass(raw, 240.0, RATE), 240.0, RATE)
	for i: int in n:
		var t: float = float(i) / RATE
		var attack: float = smoothstep(0.0, 0.9, t)
		var decay: float = exp(-maxf(0.0, t - 0.9) / 1.7)
		var roll: float = 0.65 + 0.35 * sin(TAU * 1.3 * t + 1.0)
		var left: float = float(n - i) / RATE
		low[i] *= attack * decay * roll * smoothstep(0.0, 0.4, left)
	return _finish(low, 0.5)


## A quiet air bed for snow.
static func _hush(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _bed(4.0, rng, 50.0, 260.0)
	Synth.match_rms(out, 0.1, 1.0)
	for i: int in out.size():
		out[i] *= 0.75 + 0.25 * sin(TAU * 0.25 * float(i) / RATE)
	return _finish(out, 0.5)


# Birds, crickets, water ------------------------------------------------------

## A bird note that glides from f0 to f1.
static func _chirp(buf: PackedFloat32Array, at_s: float, f0: float, f1: float, len_s: float, gain: float, vibrato: float = 0.0) -> void:
	var s0: int = int(at_s * RATE)
	var n: int = mini(int(len_s * RATE), buf.size() - s0)
	var phase: float = 0.0
	for i: int in n:
		var u: float = float(i) / float(maxi(n - 1, 1))
		var f: float = lerpf(f0, f1, u) * (1.0 + vibrato * sin(TAU * 38.0 * u * len_s))
		phase += TAU * f / float(RATE)
		var env: float = sin(PI * u)
		buf[s0 + i] += sin(phase) * env * env * gain


## Eight seconds, a few calls from three birds, then quiet. Every call ends well before the loop does.
static func _birds() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(8.0)
	_chirp(b, 0.4, 2600.0, 3500.0, 0.09, 0.8)
	_chirp(b, 0.56, 2700.0, 3700.0, 0.09, 0.7)
	_chirp(b, 1.5, 3900.0, 2900.0, 0.3, 0.6, 0.03)
	for k: int in 5:
		_chirp(b, 2.3 + float(k) * 0.065, 3000.0, 3400.0, 0.045, 0.55)
	_chirp(b, 3.6, 1300.0, 1000.0, 0.16, 0.7)
	_chirp(b, 3.85, 1300.0, 900.0, 0.22, 0.7)
	_chirp(b, 4.6, 2500.0, 3400.0, 0.09, 0.8)
	_chirp(b, 4.75, 2600.0, 3600.0, 0.09, 0.7)
	for k: int in 4:
		_chirp(b, 5.5 + float(k) * 0.07, 3200.0, 3700.0, 0.05, 0.5)
	_chirp(b, 6.3, 3800.0, 3000.0, 0.28, 0.6, 0.03)
	_chirp(b, 7.0, 2700.0, 3600.0, 0.09, 0.7)
	return _finish(b, 0.4)


## Three crickets with different pitch and rhythm. Each pattern repeats a whole number of times in three seconds.
static func _crickets() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(3.0)
	var voices: Array[Array] = [[4300.0, 0.5, 0.0, 3], [3700.0, 0.5, 0.19, 4], [4800.0, 0.75, 0.31, 3]]
	for v: Array in voices:
		var hz: float = v[0]
		var period: float = v[1]
		var offset: float = v[2]
		var pulses: int = v[3]
		var cycles: int = int(round(3.0 / period))
		for c: int in cycles:
			for p: int in pulses:
				var s0: int = int((float(c) * period + offset + float(p) * 0.045) * RATE)
				var n: int = int(0.03 * RATE)
				for i: int in n:
					if s0 + i >= b.size():
						break
					var u: float = float(i) / float(n)
					b[s0 + i] += sin(TAU * hz * float(i) / RATE) * sin(PI * u) * 0.45
	return _finish(b, 0.4)


## A fountain: a light plash and small bubbles.
static func _fountain(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = _bed(3.0, rng, 300.0, 2400.0)
	Synth.match_rms(out, 0.1, 1.0)
	var plash: PackedFloat32Array = _wobble(out.size(), rng, 4.0, 0.15)
	for i: int in out.size():
		out[i] *= plash[i]
	for k: int in 40:
		var hz: float = rng.randf_range(500.0, 1500.0)
		var n: int = int(0.025 * RATE)
		var blip: PackedFloat32Array = PackedFloat32Array()
		blip.resize(n)
		for i: int in n:
			var u: float = float(i) / float(n)
			blip[i] = sin(TAU * hz * (1.0 + 0.5 * u) * float(i) / RATE) * sin(PI * u) * exp(-u * 2.0)
		_wrap_add(out, blip, rng.randi_range(0, out.size() - 1), rng.randf_range(0.06, 0.16))
	return _finish(out, 0.6)


## A waterfall: a wide roar with more body than the fountain.
static func _waterfall(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var wide: PackedFloat32Array = _bed(4.0, rng, 100.0, 4200.0)
	var body: PackedFloat32Array = _bed(4.0, rng, 0.0, 500.0)
	Synth.match_rms(wide, 0.14, 1.0)
	Synth.match_rms(body, 0.1, 1.0)
	for i: int in wide.size():
		var t: float = float(i) / RATE
		wide[i] = (wide[i] + body[i]) * (0.88 + 0.08 * sin(TAU * 0.5 * t) + 0.04 * sin(TAU * 1.5 * t + 2.0))
	return _finish(wide, LOOP_PEAK)


# Events --------------------------------------------------------------------

## A yearly award: a quick climb and a held chord.
static func _award() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.4)
	var climb: Array[float] = [783.99, 1046.5, 1318.5, 1568.0]
	for i: int in climb.size():
		_tone(b, float(i) * 0.09, climb[i], 0.7, 0.2, 0.7, 0.3)
	for hz: float in [1046.5, 1318.5, 1568.0]:
		_tone(b, 0.4, hz, 0.95, 0.3, 0.4, 0.15)
	return _finish(b, UI_PEAK * 0.9)


## Research done: a little sparkle over a low note.
static func _research() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.9)
	_tone(b, 0.0, 783.99, 0.6, 0.2, 0.5, 0.2)
	_tone(b, 0.0, 1318.5, 0.4, 0.1, 0.7)
	_tone(b, 0.08, 1975.5, 0.4, 0.1, 0.6)
	_tone(b, 0.16, 2637.0, 0.5, 0.12, 0.5)
	return _finish(b, UI_PEAK * 0.8)


## Something broke: a small, dry crack.
static func _broken(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.25)
	var burst: PackedFloat32Array = Synth.highpass(Synth.noise(b.size(), rng), 1200.0, RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var left: float = float(b.size() - i) / RATE
		b[i] = burst[i] * exp(-t / 0.018) * minf(1.0, t / 0.001) * minf(1.0, left / 0.01)
	_tone(b, 0.0, 330.0, 0.2, 0.04, 0.6)
	_tone(b, 0.0, 165.0, 0.2, 0.05, 0.5)
	return _finish(b, UI_PEAK * 0.6)


## A staff member finished training: two warm notes, the second higher.
static func _trained() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.8)
	_tone(b, 0.0, 698.46, 0.5, 0.12, 0.8, 0.35)
	_tone(b, 0.14, 1046.5, 0.6, 0.16, 0.8, 0.35)
	return _finish(b, UI_PEAK * 0.75)


## A scenario lost: three soft falling notes. Gentle, not harsh.
static func _lose() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(1.5)
	var notes: Array[float] = [523.25, 392.0]
	for i: int in notes.size():
		_tone(b, float(i) * 0.4, notes[i], 0.95, 0.35, 0.7, 0.2)
	return _finish(b, UI_PEAK * 0.7)


## A queue joined to a ride: three quick notes climbing, a small happy flourish.
static func _connect() -> PackedFloat32Array:
	var b: PackedFloat32Array = _blank(0.55)
	_tone(b, 0.0, 1046.5, 0.25, 0.06, 0.7, 0.2)
	_tone(b, 0.07, 1318.5, 0.3, 0.08, 0.8, 0.2)
	_tone(b, 0.14, 1568.0, 0.45, 0.14, 0.9, 0.2)
	_tone(b, 0.2, 2093.0, 0.35, 0.1, 0.3)
	return _finish(b, UI_PEAK * 0.85)
