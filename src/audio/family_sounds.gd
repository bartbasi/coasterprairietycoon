# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name FamilySounds
extends RefCounted
## Motor loops for the ride families that no older loop fits: frogs, clockwork, drums, water, volcano, electric
## arcs, storm, ice, beasts, a wooden creak and sleigh bells. Each is two seconds, mono, seamless (every tone is a whole number of cycles in
## two seconds and every click wraps round the end). They are quiet, they sit under the crowd, and they are
## built only when a ride of the family is near, then let go again.

const RATE: int = 22050
const SECONDS: float = 2.0
const NAMES: PackedStringArray = [
	"fam_frogs", "fam_clockwork", "fam_drums", "fam_water", "fam_volcano", "fam_arcs", "fam_storm", "fam_ice", "fam_beasts",
	"fam_creak", "fam_bells",
	"fam_ice_hiss", "fam_pedals", "fam_hoofs", "fam_planks",
]


static func names() -> PackedStringArray:
	return NAMES


static func make(name: String, rng: RandomNumberGenerator) -> PackedFloat32Array:
	match name:
		"fam_frogs": return _frogs(rng)
		"fam_clockwork": return _clockwork(rng)
		"fam_drums": return _drums(rng)
		"fam_water": return _water(rng)
		"fam_volcano": return _volcano(rng)
		"fam_arcs": return _arcs(rng)
		"fam_storm": return _storm(rng)
		"fam_ice": return _ice(rng)
		"fam_beasts": return _beasts(rng)
		"fam_creak": return _creak(rng)
		"fam_bells": return _bells(rng)
		"fam_ice_hiss": return _ice_hiss(rng)
		"fam_pedals": return _pedals(rng)
		"fam_hoofs": return _hoofs(rng)
		"fam_planks": return _planks(rng)
	return PackedFloat32Array()


static func _size() -> int:
	return int(SECONDS * RATE)


## Adds a snippet at a time in seconds, wrapping round the end so the loop has no seam.
static func _put(out: PackedFloat32Array, snip: PackedFloat32Array, at_s: float, gain: float) -> void:
	SoundRecipes._wrap_add(out, snip, int(at_s * RATE), gain)


## A short falling or rising tone with a decay.
static func _chirp(hz_from: float, hz_to: float, len_s: float, tau: float, wobble_hz: float) -> PackedFloat32Array:
	var n: int = int(len_s * RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in n:
		var u: float = float(i) / float(n)
		var hz: float = lerpf(hz_from, hz_to, u)
		phase += TAU * hz / float(RATE)
		var t: float = float(i) / float(RATE)
		var am: float = 1.0 if wobble_hz <= 0.0 else 0.65 + 0.35 * sin(TAU * wobble_hz * t)
		out[i] = sin(phase) * exp(-t / tau) * am * minf(1.0, t / 0.004)
	return out


static func _click(rng: RandomNumberGenerator, grit: float, len_s: float, tau: float) -> PackedFloat32Array:
	var n: int = int(len_s * RATE)
	var burst: PackedFloat32Array = Synth.highpass(Synth.noise(n, rng), grit, RATE)
	for i: int in n:
		burst[i] *= exp(-float(i) / float(RATE) / tau)
	return burst


static func _done(out: PackedFloat32Array, rms: float) -> PackedFloat32Array:
	return SoundRecipes._finish_rms(out, rms, 0.8)


## Frogs: a soft pond bed and a few low croaks that drop in pitch.
static func _frogs(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(SECONDS, rng, 80.0, 700.0)
	Synth.match_rms(out, 0.03, 1.0)
	for at: float in [0.1, 0.34, 0.8, 1.2, 1.42]:
		_put(out, _chirp(230.0, 130.0, 0.13, 0.07, 38.0), at, 0.5)
	_put(out, _chirp(620.0, 380.0, 0.06, 0.03, 0.0), 1.62, 0.18)
	return _done(out, 0.12)


## Clockwork: ticks and tocks and a small whirr of gears.
static func _clockwork(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_size())
	for k: int in 8:
		var up: bool = k % 2 == 0
		_put(out, _click(rng, 2400.0 if up else 1500.0, 0.03, 0.006), 0.02 + float(k) * 0.25, 0.3 if up else 0.2)
		_put(out, _chirp(1100.0 if up else 820.0, 900.0 if up else 700.0, 0.05, 0.012, 0.0), 0.02 + float(k) * 0.25, 0.7)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] += sin(TAU * 186.0 * t) * 0.03 * (0.7 + 0.3 * sin(TAU * 8.0 * t))
	return _done(out, 0.1)


## Drums: kick and snare on the beat, a little muted.
static func _drums(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_size())
	for k: int in 4:
		_put(out, _chirp(120.0, 52.0, 0.2, 0.07, 0.0), float(k) * 0.5, 1.0)
		_put(out, _click(rng, 900.0, 0.12, 0.04), float(k) * 0.5 + 0.25, 0.55)
	_put(out, _click(rng, 3000.0, 0.08, 0.02), 0.875, 0.25)
	_put(out, _click(rng, 3000.0, 0.08, 0.02), 1.875, 0.25)
	return _done(out, 0.11)


## Water: lapping that swells once a second, and bubbles.
static func _water(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(SECONDS, rng, 120.0, 1200.0)
	Synth.match_rms(out, 0.07, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] *= 0.55 + 0.45 * sin(TAU * 1.0 * t)
	for at: float in [0.2, 0.55, 0.95, 1.3, 1.7]:
		var hz: float = rng.randf_range(380.0, 700.0)
		_put(out, _chirp(hz, hz * 1.9, 0.07, 0.03, 0.0), at, 0.22)
	return _done(out, 0.1)


## Volcano: a deep rumble that pulses, with crackles and pops.
static func _volcano(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(SECONDS, rng, 25.0, 220.0)
	Synth.match_rms(out, 0.1, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] = out[i] * (0.6 + 0.4 * sin(TAU * 2.0 * t)) + sin(TAU * 41.0 * t) * 0.05
	for k: int in 14:
		_put(out, _click(rng, 1800.0, 0.025, 0.006), rng.randf_range(0.0, 1.95), rng.randf_range(0.12, 0.4))
	return _done(out, 0.12)


## Electric arcs: a mains buzz and sparse crackles.
static func _arcs(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_size())
	for i: int in out.size():
		var t: float = float(i) / RATE
		var buzz: float = 0.0
		for h: int in range(1, 6):
			buzz += sin(TAU * 100.0 * float(h) * t) / float(h)
		out[i] = buzz * 0.1 * (0.75 + 0.25 * sin(TAU * 3.0 * t))
	for k: int in 18:
		_put(out, _click(rng, 3500.0, 0.03, 0.007), rng.randf_range(0.0, 1.95), rng.randf_range(0.15, 0.6))
	return _done(out, 0.1)


## Storm: a long wind that swells and falls, with a low rumble under it.
static func _storm(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(SECONDS, rng, 200.0, 1500.0)
	Synth.match_rms(out, 0.08, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] = out[i] * (0.5 + 0.5 * sin(TAU * 0.5 * t + 1.0)) + sin(TAU * 38.0 * t) * 0.05
	return _done(out, 0.11)


## Ice: glassy pings over a thin cold air.
static func _ice(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(SECONDS, rng, 700.0, 3000.0)
	Synth.match_rms(out, 0.03, 1.0)
	var pings: Array[float] = [2093.0, 2637.0, 3136.0, 2349.0, 3520.0, 2794.0]
	for k: int in pings.size():
		_put(out, _chirp(pings[k], pings[k], 0.35, 0.09, 0.0), 0.05 + float(k) * 0.33, 0.35)
	return _done(out, 0.09)


## Beasts: a low growl that swells, with a rough edge.
static func _beasts(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_size())
	for i: int in out.size():
		var t: float = float(i) / RATE
		var swell: float = 0.5 + 0.5 * sin(TAU * 1.0 * t - 1.2)
		var saw: float = 0.0
		for h: int in range(1, 9):
			saw += sin(TAU * 62.0 * float(h) * t) / float(h)
		out[i] = saw * 0.2 * swell * (0.8 + 0.2 * sin(TAU * 27.0 * t))
	var rough: PackedFloat32Array = Synth.resonator(Synth.noise(out.size(), rng), 260.0, 3.0, RATE)
	for i: int in out.size():
		out[i] += rough[i] * 0.06 * (0.5 + 0.5 * sin(TAU * 1.0 * float(i) / RATE - 1.2))
	return _done(out, 0.11)


## A slow wooden creak, as a big wheel turns on old timber: a groan that swells and fades once a second.
static func _creak(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_size())
	var wood: PackedFloat32Array = Synth.resonator(Synth.noise(out.size(), rng), 310.0, 6.0, RATE)
	for i: int in out.size():
		var t: float = float(i) / RATE
		var swell: float = pow(maxf(0.0, sin(TAU * 1.0 * t)), 3.0)
		var groan: float = sin(TAU * 95.0 * t + 3.0 * sin(TAU * 2.0 * t))
		out[i] = (wood[i] * 0.25 + groan * 0.35) * swell * (0.65 + 0.35 * sin(TAU * 9.0 * t))
	return _done(out, 0.09)


## Sleigh bells: bright little jingles on a lilting beat.
static func _bells(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_size())
	for at: float in [0.0, 0.25, 0.5, 1.0, 1.25, 1.5]:
		for k: int in 5:
			var hz: float = rng.randf_range(2600.0, 4800.0)
			_put(out, _chirp(hz, hz, 0.3, 0.07, 0.0), at + float(k) * 0.012, 0.3)
	return _done(out, 0.09)


# Track rumbles for the gentle coaster types. They are loops like the families and are built when heard.

## A sled on an ice trough: a thin hiss that swells and fades.
static func _ice_hiss(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(SECONDS, rng, 1400.0, 7000.0)
	Synth.match_rms(out, 0.08, 1.0)
	for i: int in out.size():
		var t: float = float(i) / RATE
		out[i] *= 0.6 + 0.4 * sin(TAU * 2.0 * t)
	return _done(out, 0.1)


## Pedal machines on a rail: a light, quick clatter of a chain.
static func _pedals(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(SECONDS, rng, 60.0, 500.0)
	Synth.match_rms(out, 0.025, 1.0)
	for k: int in 28:
		_put(out, _click(rng, 2200.0, 0.02, 0.005), 0.01 + float(k) * (SECONDS / 28.0), 0.25 if k % 2 == 0 else 0.18)
	return _done(out, 0.09)


## Horses on a race rail: a gallop, da da dum, twice a second.
static func _hoofs(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(_size())
	for k: int in 4:
		var base: float = 0.02 + float(k) * 0.5
		_put(out, _chirp(190.0, 120.0, 0.08, 0.025, 0.0), base, 0.9)
		_put(out, _chirp(170.0, 110.0, 0.08, 0.025, 0.0), base + 0.11, 0.7)
		_put(out, _chirp(150.0, 100.0, 0.1, 0.035, 0.0), base + 0.24, 1.0)
		_put(out, _click(rng, 1200.0, 0.03, 0.01), base + 0.24, 0.3)
	return _done(out, 0.1)


## Wooden wheels on planks: a low rumble and a knock at each board.
static func _planks(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out: PackedFloat32Array = SoundRecipes._bed(SECONDS, rng, 50.0, 380.0)
	Synth.match_rms(out, 0.05, 1.0)
	for k: int in 16:
		_put(out, _chirp(260.0, 150.0, 0.05, 0.015, 0.0), 0.01 + float(k) * 0.125, 0.55 if k % 2 == 0 else 0.4)
		_put(out, _click(rng, 900.0, 0.02, 0.005), 0.01 + float(k) * 0.125, 0.12)
	return _done(out, 0.11)
