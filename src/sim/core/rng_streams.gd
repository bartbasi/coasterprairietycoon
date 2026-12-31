# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RngStreams
extends RefCounted
## One seeded generator per system, so a new draw in one system never shifts
## another (ARCHITECTURE 5.6).

const GUESTS: int = 0
const ARRIVALS: int = 1
const WEATHER: int = 2
const BREAKDOWNS: int = 3
const RESEARCH: int = 4
const STAFF: int = 5
const SCENERY: int = 6
const MISC: int = 7
const COUNT: int = 8

var _streams: Array[RandomNumberGenerator] = []


func _init(park_seed: int = 1) -> void:
	for i: int in COUNT:
		var stream: RandomNumberGenerator = RandomNumberGenerator.new()
		stream.seed = hash([park_seed, i])
		_streams.append(stream)


func stream(index: int) -> RandomNumberGenerator:
	return _streams[index]


## States are 64-bit, which a JSON number cannot hold, so they are text.
func to_dict() -> Dictionary:
	var seeds: Array[String] = []
	var states: Array[String] = []
	for s: RandomNumberGenerator in _streams:
		seeds.append(str(s.seed))
		states.append(str(s.state))
	return {"seeds": seeds, "states": states}


func from_dict(data: Dictionary) -> bool:
	var seeds: Variant = data.get("seeds")
	var states: Variant = data.get("states")
	if not (seeds is Array and states is Array) or (seeds as Array).size() != COUNT or (states as Array).size() != COUNT:
		return false
	var ok: Array = [true]
	var seed_values: PackedInt64Array = PackedInt64Array()
	var state_values: PackedInt64Array = PackedInt64Array()
	for i: int in COUNT:
		seed_values.append(SaveCodec.text_int(seeds[i], ok))
		state_values.append(SaveCodec.text_int(states[i], ok))
	if not ok[0]:
		return false
	for i: int in COUNT:
		_streams[i].seed = seed_values[i]
		_streams[i].state = state_values[i]
	return true
