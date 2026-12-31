# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ShowTrackDef
extends RefCounted
## A synthesized music track for fireworks shows (DESIGN 19.3). JSON in
## data/shows/. The audio code composes the music; the simulation only needs
## the length, and the editor the tempo for its beat grid.

var id: String = ""
var name: String = ""
## Whole seconds, 60 to 180. A show lasts exactly this long.
var length_s: int = 60
## Beats per minute, fixed for the whole track.
var tempo_bpm: int = 120


## The show's length in ticks (20 per second).
func length_ticks() -> int:
	return length_s * SimClock.TICKS_PER_SECOND


## Milliseconds per half beat, for snapping cue times. Not a whole number in
## general, so the editor rounds each snapped time to the millisecond.
func half_beat_ms() -> float:
	return 30000.0 / float(maxi(1, tempo_bpm))
