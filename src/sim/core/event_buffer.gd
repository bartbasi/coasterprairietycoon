# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name EventBuffer
extends RefCounted
## What happened in the simulation since the shell last drained it
## (ARCHITECTURE 5.5). Not part of the save.

## Far ceiling, so a headless run that never drains cannot grow without end.
const MAX_HELD: int = 4096

var _events: Array[Dictionary] = []


func push(kind: String, data: Dictionary = {}) -> void:
	if _events.size() >= MAX_HELD:
		return
	_events.append({"kind": kind, "data": data})


func drain() -> Array[Dictionary]:
	var out: Array[Dictionary] = _events
	_events = []
	return out
