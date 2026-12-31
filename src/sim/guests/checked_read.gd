# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name CheckedRead
extends RefCounted
## Checked reads from parsed save JSON for the guest and staff stores. Every
## JSON number comes back as a float, so an int must be a finite whole number
## in range before it is cast (ARCHITECTURE 11).

## Far ceilings that no real park reaches.
const MAX_ID: int = 1000000000
const MAX_TICK: int = 4000000000000
const MAX_CENTS: int = 1000000000000
const MAX_TEXT: int = 64
const MAX_LIST: int = 200000


static func is_int_in(value: Variant, lo: int, hi: int) -> bool:
	# A JSON number is a float. Not a number fails the whole number test and
	# an infinity fails the range, so neither needs a test of its own.
	if value is float:
		var number: float = value
		return number == floorf(number) and number >= float(lo) and number <= float(hi)
	if not (value is int):
		return false
	var whole: float = float(value)
	return whole >= float(lo) and whole <= float(hi)


static func int_at(data: Dictionary, key: String, lo: int, hi: int, fallback: int) -> int:
	var value: Variant = data.get(key)
	# is_int_in() written out for a float, the common case: a load reads
	# about sixty of these per guest.
	if value is float:
		var number: float = value
		if number == floorf(number) and number >= float(lo) and number <= float(hi):
			return int(number)
		return fallback
	return int(value) if is_int_in(value, lo, hi) else fallback


static func bool_at(data: Dictionary, key: String, fallback: bool) -> bool:
	var value: Variant = data.get(key)
	return bool(value) if value is bool else fallback


static func text_at(data: Dictionary, key: String, fallback: String, max_length: int = MAX_TEXT) -> String:
	var value: Variant = data.get(key)
	if value is String and (value as String).length() <= max_length:
		return value
	return fallback


static func array_at(data: Dictionary, key: String, max_size: int = MAX_LIST) -> Array:
	var value: Variant = data.get(key)
	if value is Array and (value as Array).size() <= max_size:
		return value
	return []


## [x, y, z] of finite numbers inside a far box, or fallback.
static func vec3_at(data: Dictionary, key: String, fallback: Vector3) -> Vector3:
	var value: Variant = data.get(key)
	if not (value is Array) or (value as Array).size() != 3:
		return fallback
	var out: Vector3 = Vector3.ZERO
	for i: int in 3:
		var part: Variant = (value as Array)[i]
		if not (part is float or part is int):
			return fallback
		var number: float = float(part)
		if is_nan(number) or is_inf(number) or absf(number) > 100000.0:
			return fallback
		out[i] = number
	return out


static func vec3_out(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


## A list of whole numbers in range, or an empty array when any is bad.
static func ints_at(data: Dictionary, key: String, lo: int, hi: int, max_size: int = MAX_LIST) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for value: Variant in array_at(data, key, max_size):
		if not is_int_in(value, lo, hi):
			return PackedInt32Array()
		out.append(int(value))
	return out
