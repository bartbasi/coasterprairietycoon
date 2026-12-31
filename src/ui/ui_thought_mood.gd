# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiThoughtMood
extends RefCounted
## The face a guest thought gets: 1 happy, 0 flat, -1 unhappy. The simulation
## says a thought is bad (the "bad" mark) or moves happiness up or down, and
## that is kept. But some thoughts change nothing and are plainly glad ones
## ("I enjoyed Spinning Cups 1.") or sour ones ("I expected much better."), so
## the table below gives those a face. It only ever fills in a flat result: it
## never turns a good thought bad or a bad one good. A test goes over every
## thought in the table.

## Thoughts with no effect on happiness that read as glad.
const GLAD: PackedStringArray = ["T01", "T02", "T33", "T54", "T56", "T63", "T64"]
## Thoughts with no effect on happiness that read as sour.
const SOUR: PackedStringArray = ["T03", "T06", "T65"]


## The face for a thought id from Thoughts.TABLE.
static func of(id: String) -> int:
	if not Thoughts.exists(id):
		return 0
	var sim: int = Thoughts.mood(id)
	if sim != 0:
		return sim
	if GLAD.has(id):
		return 1
	if SOUR.has(id):
		return -1
	return 0


## The icon that goes with a face.
static func icon(mood: int) -> StringName:
	return &"smile" if mood > 0 else (&"frown" if mood < 0 else &"flat_face")
