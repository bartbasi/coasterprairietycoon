# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Synth
extends RefCounted
## Small helpers for building sample buffers in code. Buffers are float arrays
## in the range -1 to 1. Nothing here touches the simulation.


static func midi_to_hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


static func noise(count: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for i: int in count:
		out[i] = rng.randf_range(-1.0, 1.0)
	return out


## One pole low pass. cutoff in Hz.
static func lowpass(buf: PackedFloat32Array, cutoff: float, rate: int) -> PackedFloat32Array:
	var a: float = 1.0 - exp(-TAU * cutoff / float(rate))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(buf.size())
	var y: float = 0.0
	for i: int in buf.size():
		y += a * (buf[i] - y)
		out[i] = y
	return out


## buf minus its own low pass.
static func highpass(buf: PackedFloat32Array, cutoff: float, rate: int) -> PackedFloat32Array:
	var low: PackedFloat32Array = lowpass(buf, cutoff, rate)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(buf.size())
	for i: int in buf.size():
		out[i] = buf[i] - low[i]
	return out


static func peak(buf: PackedFloat32Array) -> float:
	var p: float = 0.0
	for i: int in buf.size():
		p = maxf(p, absf(buf[i]))
	return p


## Scales so the loudest sample is exactly target. Silent buffers stay silent.
static func normalize(buf: PackedFloat32Array, target: float) -> void:
	var p: float = peak(buf)
	if p < 0.000001:
		return
	var k: float = target / p
	for i: int in buf.size():
		buf[i] *= k


## Makes a buffer that loops without a click. The input must hold count plus
## fade samples. The head of the result is blended with the extra tail, so the
## last sample runs straight into the first.
static func crossfade_loop(buf: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var count: int = buf.size() - fade
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for i: int in count:
		out[i] = buf[i]
	for i: int in fade:
		var w: float = float(i) / float(fade)
		out[i] = buf[i] * w + buf[count + i] * (1.0 - w)
	return out


## Adds src into dst starting at start, times gain. Stops at the end of dst.
static func mix_into(dst: PackedFloat32Array, src: PackedFloat32Array, start: int, gain: float) -> void:
	var n: int = mini(src.size(), dst.size() - start)
	for i: int in n:
		dst[start + i] += src[i] * gain


static func to_wav(buf: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i: int in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false
	wav.mix_rate = rate
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = buf.size()
	return wav


## Reads the samples of a wav made by to_wav, as floats. For tests.
static func from_wav(wav: AudioStreamWAV) -> PackedFloat32Array:
	var data: PackedByteArray = wav.data
	var count: int = data.size() / 2
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for i: int in count:
		out[i] = float(data.decode_s16(i * 2)) / 32768.0
	return out


## Writes a 16 bit mono WAV file, so levels can be checked outside the game.
static func save_wav_file(buf: PackedFloat32Array, rate: int, path: String) -> bool:
	var data: PackedByteArray = PackedByteArray()
	data.resize(buf.size() * 2)
	for i: int in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var head: PackedByteArray = PackedByteArray()
	head.resize(44)
	head.encode_u32(0, 0x46464952)
	head.encode_u32(4, 36 + data.size())
	head.encode_u32(8, 0x45564157)
	head.encode_u32(12, 0x20746D66)
	head.encode_u32(16, 16)
	head.encode_u16(20, 1)
	head.encode_u16(22, 1)
	head.encode_u32(24, rate)
	head.encode_u32(28, rate * 2)
	head.encode_u16(32, 2)
	head.encode_u16(34, 16)
	head.encode_u32(36, 0x61746164)
	head.encode_u32(40, data.size())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(head)
	file.store_buffer(data)
	file.close()
	return true


## Root mean square of a buffer.
static func rms(buf: PackedFloat32Array) -> float:
	if buf.is_empty():
		return 0.0
	var sum: float = 0.0
	for i: int in buf.size():
		sum += buf[i] * buf[i]
	return sqrt(sum / float(buf.size()))


## Average of a buffer. Anything but near zero is a DC offset.
static func mean(buf: PackedFloat32Array) -> float:
	if buf.is_empty():
		return 0.0
	var sum: float = 0.0
	for i: int in buf.size():
		sum += buf[i]
	return sum / float(buf.size())


## Scales so the RMS is exactly target, unless that would push the peak past
## peak_cap. Then the peak wins.
static func match_rms(buf: PackedFloat32Array, target: float, peak_cap: float) -> void:
	# The rms and the peak in one pass: the same numbers as rms() and peak(), in a third less time.
	var sum: float = 0.0
	var p: float = 0.0
	for i: int in buf.size():
		var v: float = buf[i]
		sum += v * v
		p = maxf(p, absf(v))
	var r: float = sqrt(sum / float(maxi(buf.size(), 1)))
	if r < 0.000001 or p < 0.000001:
		return
	var k: float = minf(target / r, peak_cap / p)
	for i: int in buf.size():
		buf[i] *= k


## The loudness of the parts of a buffer that sound: the rms over the 0.4 s windows whose power is above a
## quarter of the whole buffer's, so rests and tails do not count. Tunes are matched by this, so a tune with
## long rests is as loud when it plays as one without.
static func gated_rms(buf: PackedFloat32Array, rate: int) -> float:
	var win: int = maxi(int(0.4 * float(rate)), 1)
	var powers: PackedFloat64Array = PackedFloat64Array()
	var total: float = 0.0
	var i: int = 0
	while i + win <= buf.size():
		var s: float = 0.0
		for k: int in win:
			var v: float = buf[i + k]
			s += v * v
		powers.append(s / float(win))
		total += s / float(win)
		i += win
	if powers.is_empty():
		return rms(buf)
	var mean_power: float = total / float(powers.size())
	var sum: float = 0.0
	var n: int = 0
	for p: float in powers:
		if p > 0.25 * mean_power:
			sum += p
			n += 1
	return sqrt(sum / float(maxi(n, 1)))


## Scales so gated_rms is target, but never past peak_cap.
static func match_gated(buf: PackedFloat32Array, rate: int, target: float, peak_cap: float) -> void:
	var r: float = gated_rms(buf, rate)
	var p: float = peak(buf)
	if r < 0.000001 or p < 0.000001:
		return
	var k: float = minf(target / r, peak_cap / p)
	for i: int in buf.size():
		buf[i] *= k


## Subtracts the average.
static func remove_dc(buf: PackedFloat32Array) -> void:
	var m: float = mean(buf)
	for i: int in buf.size():
		buf[i] -= m


## Like crossfade_loop, but the blend keeps the power level, so noise does not
## dip at the join. The input must hold count plus fade samples.
static func crossfade_loop_power(buf: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var count: int = buf.size() - fade
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for i: int in count:
		out[i] = buf[i]
	for i: int in fade:
		var a: float = 0.5 * PI * float(i) / float(fade)
		out[i] = buf[i] * sin(a) + buf[count + i] * cos(a)
	return out


## Two pole band pass (a resonator) at hz with quality q.
static func resonator(buf: PackedFloat32Array, hz: float, q: float, rate: int) -> PackedFloat32Array:
	var w0: float = TAU * hz / float(rate)
	var alpha: float = sin(w0) / (2.0 * q)
	var a0: float = 1.0 + alpha
	var b0: float = alpha / a0
	var a1: float = -2.0 * cos(w0) / a0
	var a2: float = (1.0 - alpha) / a0
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(buf.size())
	var y1: float = 0.0
	var y2: float = 0.0
	var x1: float = 0.0
	var x2: float = 0.0
	for i: int in buf.size():
		var x: float = buf[i]
		var y: float = b0 * (x - x2) - a1 * y1 - a2 * y2
		out[i] = y
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
	return out
