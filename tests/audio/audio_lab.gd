# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Measuring tools for the sound tests, and a small mixer that renders what the
## director would play. Nothing here runs in the game.


## Power of one frequency in a window, by the Goertzel method.
static func power_at(buf: PackedFloat32Array, start: int, count: int, hz: float, rate: int) -> float:
	var coeff: float = 2.0 * cos(TAU * hz / float(rate))
	var s1: float = 0.0
	var s2: float = 0.0
	for i: int in count:
		var w: float = 0.5 - 0.5 * cos(TAU * float(i) / float(count - 1))
		var s0: float = buf[start + i] * w + coeff * s1 - s2
		s2 = s1
		s1 = s0
	return (s1 * s1 + s2 * s2 - coeff * s1 * s2) / float(count * count)


## Energy by band: 48 log spaced bands from 50 Hz to 10 kHz. Returns
## {"centers": PackedFloat32Array, "energy": PackedFloat32Array}, energy being
## power times band width, so that equal energy per octave reads as pink noise.
static func spectrum(buf: PackedFloat32Array, rate: int) -> Dictionary:
	var count: int = mini(4096, buf.size())
	var windows: int = 6
	var centers: PackedFloat32Array = PackedFloat32Array()
	var energy: PackedFloat32Array = PackedFloat32Array()
	var bands: int = 48
	var ratio: float = pow(10000.0 / 50.0, 1.0 / float(bands))
	for b: int in bands:
		var f: float = 50.0 * pow(ratio, float(b) + 0.5)
		if f > float(rate) * 0.5:
			break
		centers.append(f)
		var sum: float = 0.0
		for w: int in windows:
			var start: int = (buf.size() - count) * w / (windows - 1)
			sum += power_at(buf, start, count, f, rate)
		energy.append(sum * f * (ratio - 1.0))
	return {"centers": centers, "energy": energy}


## Average frequency, weighted by energy.
static func centroid(buf: PackedFloat32Array, rate: int) -> float:
	var sp: Dictionary = spectrum(buf, rate)
	var c: PackedFloat32Array = sp["centers"]
	var e: PackedFloat32Array = sp["energy"]
	var num: float = 0.0
	var den: float = 0.0
	for i: int in c.size():
		num += c[i] * e[i]
		den += e[i]
	return num / maxf(den, 0.000000001)


## The frequency below which frac of the energy lies. 0.5 is the median.
static func rolloff(buf: PackedFloat32Array, rate: int, frac: float) -> float:
	var sp: Dictionary = spectrum(buf, rate)
	var c: PackedFloat32Array = sp["centers"]
	var e: PackedFloat32Array = sp["energy"]
	var total: float = 0.0
	for v: float in e:
		total += v
	var run: float = 0.0
	for i: int in c.size():
		run += e[i]
		if run >= total * frac:
			return c[i]
	return c[c.size() - 1]


## Share of the energy between lo and hi Hz, 0 to 1.
static func band_share(buf: PackedFloat32Array, rate: int, lo: float, hi: float) -> float:
	var sp: Dictionary = spectrum(buf, rate)
	var c: PackedFloat32Array = sp["centers"]
	var e: PackedFloat32Array = sp["energy"]
	var inside: float = 0.0
	var total: float = 0.0
	for i: int in c.size():
		total += e[i]
		if c[i] >= lo and c[i] <= hi:
			inside += e[i]
	return inside / maxf(total, 0.000000001)


## The octaves, from 100 Hz up, that hold at least min_share of the energy.
static func busy_octaves(buf: PackedFloat32Array, rate: int, min_share: float) -> int:
	var n: int = 0
	var lo: float = 100.0
	while lo < float(rate) * 0.5 and lo < 12800.0:
		if band_share(buf, rate, lo, lo * 2.0) >= min_share:
			n += 1
		lo *= 2.0
	return n


## Time in seconds between repeats of the loudness shape, found by auto
## correlation of the envelope between min_s and max_s. 0 when nothing repeats.
static func pulse_period(buf: PackedFloat32Array, rate: int, min_s: float, max_s: float) -> float:
	var hop: int = rate / 1000
	var env: PackedFloat32Array = PackedFloat32Array()
	var width: int = int(rate * 0.004)
	var i: int = 0
	while i + width < buf.size():
		var peak: float = 0.0
		for k: int in width:
			peak = maxf(peak, absf(buf[i + k]))
		env.append(peak)
		i += hop
	var mean: float = 0.0
	for v: float in env:
		mean += v
	mean /= float(maxi(env.size(), 1))
	var best_lag: int = 0
	var best: float = 0.0
	var zero: float = 0.0
	for k: int in env.size():
		zero += (env[k] - mean) * (env[k] - mean)
	for lag: int in range(int(min_s * 1000.0), mini(int(max_s * 1000.0), env.size() / 2)):
		var sum: float = 0.0
		for k: int in env.size():
			sum += (env[k] - mean) * (env[(k + lag) % env.size()] - mean)
		if sum > best:
			best = sum
			best_lag = lag
	if zero <= 0.0 or best < zero * 0.3:
		return 0.0
	return float(best_lag) / 1000.0


## Largest step between neighbours, in units of the typical step. A click is far above 10.
static func click_ratio(buf: PackedFloat32Array) -> float:
	var sum: float = 0.0
	for i: int in range(1, buf.size()):
		var d: float = buf[i] - buf[i - 1]
		sum += d * d
	var typical: float = sqrt(sum / float(maxi(buf.size() - 1, 1)))
	return max_step(buf) / maxf(typical, 0.000001)


## Largest jump between two neighbouring samples, anywhere in the buffer.
static func max_step(buf: PackedFloat32Array) -> float:
	var m: float = 0.0
	for i: int in range(1, buf.size()):
		m = maxf(m, absf(buf[i] - buf[i - 1]))
	return m


# Mixing ---------------------------------------------------------------------

## Adds a sound into dst from sample start. A looping sound repeats to the end of
## dst. gain goes from g0 at the start to g1 at the end of the mix, and pitch
## from p0 to p1, as a voice would ease them. Linear interpolation resamples.
static func add_voice(dst: PackedFloat32Array, src: PackedFloat32Array, loop: bool, start: int, stop: int, g0: float, g1: float, p0: float = 1.0, p1: float = 1.0, bus: float = 1.0) -> void:
	var pos: float = 0.0
	var n: int = src.size()
	var span: float = float(maxi(stop - start, 1))
	for i: int in range(start, mini(stop, dst.size())):
		var u: float = float(i - start) / span
		var p: float = lerpf(p0, p1, u)
		if not loop and int(pos) >= n - 1:
			break
		var a: int = int(pos) % n
		var b: int = (a + 1) % n
		var fr: float = pos - floorf(pos)
		dst[i] += lerpf(src[a], src[b], fr) * lerpf(g0, g1, u) * bus
		pos += p


## A buffer of silence.
static func silence(seconds: float, rate: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * rate))
	return out


## How strongly the loudness of a buffer repeats at its best lag between min_s and max_s, 0 to 1. A steady pulse
## (chain clacks, a ratchet) is near 1, steady noise near 0.
static func pulse_strength(buf: PackedFloat32Array, rate: int, min_s: float, max_s: float) -> float:
	var hop: int = rate / 1000
	var env: PackedFloat32Array = PackedFloat32Array()
	var width: int = int(rate * 0.004)
	var i: int = 0
	while i + width < buf.size():
		var peak: float = 0.0
		for k: int in width:
			peak = maxf(peak, absf(buf[i + k]))
		env.append(peak)
		i += hop
	var mean: float = 0.0
	for v: float in env:
		mean += v
	mean /= float(maxi(env.size(), 1))
	var zero: float = 0.0
	for k: int in env.size():
		zero += (env[k] - mean) * (env[k] - mean)
	var best: float = 0.0
	for lag: int in range(int(min_s * 1000.0), mini(int(max_s * 1000.0), env.size() / 2)):
		var sum: float = 0.0
		for k: int in env.size():
			sum += (env[k] - mean) * (env[(k + lag) % env.size()] - mean)
		best = maxf(best, sum)
	return best / maxf(zero, 0.000001)
