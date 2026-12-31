# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SimRunner
extends RefCounted
## Turns real time into whole simulation ticks. The only place real time meets
## the simulation (ARCHITECTURE 4, DESIGN 6.7).

## Ticks are never skipped or merged. A slow frame makes the game run slower.
const MAX_TICKS_PER_FRAME: int = 8
const SPEEDS: PackedInt32Array = [0, 1, 2, 4]

var park: Park
## 0 paused, 1, 2 or 4.
var speed: int = 0
var _owed: float = 0.0


## Runs the ticks this frame owes. Returns the events they caused.
func advance(delta: float) -> Array[Dictionary]:
	if park == null:
		return []
	# A save copying its guests holds the ticks for a few frames, about 6 ms
	# of copying each, so the save is one moment and no frame stutters.
	if SaveStore.is_taking():
		SaveStore.step_save()
		if SaveStore.is_taking():
			return park.events.drain()
	if speed <= 0:
		park.apply_pending()
		return park.events.drain()
	_owed = minf(_owed + delta * speed * SimClock.TICKS_PER_SECOND, MAX_TICKS_PER_FRAME)
	while _owed >= 1.0:
		park.tick()
		_owed -= 1.0
	return park.events.drain()


## How far the view is into the next tick, 0 to 1.
func fraction() -> float:
	return clampf(_owed, 0.0, 1.0)
