# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name MusicPlan
extends RefCounted
## The rules for park music over a long play session. No state and no nodes, so every rule can be tested.
##
## A park plays for hours with a handful of tunes, so the same tune is played in different ways:
## where it starts (the beginning, or the second pass), a step up or down in key, and a mood that
## follows the camera, the hour and the crowd (quieter and duller when far out or deep in the night,
## fuller with more room when the park is busy). Loudness stays steady: the mood only ever turns
## a tune down, never up.

## Zoom (dp per tile) at or below which the camera counts as far out.
const FAR_ZOOM: float = 22.0
## How dark it must be (0 day, 1 night) to count as deep night.
const DEEP_NIGHT: float = 0.9
const FADE_IN_S: float = 2.0
const FADE_OUT_S: float = 3.0
## Pitch steps: one semitone down, as written, one up. The tempo moves with the pitch.
const PITCHES: Array[float] = [0.94387, 1.0, 1.05946]
const OPEN_HZ: float = 20000.0
const MIN_GAIN: float = 0.5


## The next tune, or "" to wait for one that is not made yet. Never the tune that just played, unless
## the whole season and hour has only that one tune. pool holds the tunes that are made, context_size how
## many the hour and season allow. recent has the newest last.
static func next_tune(pool: PackedStringArray, context_size: int, recent: PackedStringArray, rng: RandomNumberGenerator) -> String:
	if pool.is_empty():
		return ""
	var last: String = "" if recent.is_empty() else recent[recent.size() - 1]
	var others: PackedStringArray = PackedStringArray()
	for id: String in pool:
		if id != last:
			others.append(id)
	if others.is_empty():
		# Only the tune that just played is made. Wait for another, unless there is no other.
		return "" if context_size > pool.size() else pool[0]
	return Tunes.choose(others, recent, rng)


## How many ways there are to play a tune: where it starts times the pitch steps.
static func variant_count(id: String) -> int:
	return PITCHES.size() * _passes(id)


static func _passes(id: String) -> int:
	if not Tunes.DATA.has(id) or String((Tunes.DATA[id] as Dictionary)["voice"]) == "organ":
		return 1
	return maxi(1, int((Tunes.DATA[id] as Dictionary)["repeat"]))


## A way to play a tune that differs from last_key, the way it was played the time before (-1 for none).
## Returns {"key": int, "start": seconds into the stream, "pitch": pitch scale}.
static func variation(id: String, last_key: int, rng: RandomNumberGenerator) -> Dictionary:
	var count: int = variant_count(id)
	var key: int = rng.randi_range(0, count - 1)
	if count > 1 and key == last_key:
		key = (key + 1 + rng.randi_range(0, count - 2)) % count
	var pass_index: int = key / PITCHES.size()
	var start: float = 0.0
	if pass_index > 0:
		start = Tunes.pass_seconds(id) * float(pass_index)
	return {"key": key, "start": start, "pitch": PITCHES[key % PITCHES.size()]}


## The mood of the music: {"gain": 0.5 to 1, "cutoff": Hz, "wet": echo share}. busy is 0 to 1, from the guests near
## the camera.
static func mood(night: float, zoom: float, busy: float) -> Dictionary:
	var gain: float = 1.0
	var cutoff: float = OPEN_HZ
	if zoom <= FAR_ZOOM:
		gain *= 0.72
		cutoff = minf(cutoff, 4500.0)
	if night >= DEEP_NIGHT:
		gain *= 0.78
		cutoff = minf(cutoff, 6000.0)
	# A busy park keeps the music behind it: up to about 2 dB down.
	gain *= lerpf(1.0, 0.8, clampf(busy, 0.0, 1.0))
	var wet: float = lerpf(0.06, 0.3, clampf(busy, 0.0, 1.0))
	return {"gain": maxf(gain, MIN_GAIN), "cutoff": cutoff, "wet": wet}


## The fade of a tune that has played t seconds of dur: 0 to 1, rising over FADE_IN_S and falling over FADE_OUT_S,
## smooth at both ends.
static func fade(t: float, dur: float) -> float:
	if dur <= 0.0:
		return 1.0
	var up: float = clampf(t / FADE_IN_S, 0.0, 1.0)
	var down: float = clampf((dur - t) / FADE_OUT_S, 0.0, 1.0)
	var x: float = minf(up, down)
	return x * x * (3.0 - 2.0 * x)
