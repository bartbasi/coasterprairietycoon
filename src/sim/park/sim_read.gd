# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SimRead
extends RefCounted
## Checked reads from parsed JSON for the ride and park stores. Every JSON
## number arrives as a float, so an int field must be a finite whole number
## inside its range before it is cast (ARCHITECTURE 11).

## Far ceilings, never reached in real play.
const MAX_LIST: int = 100000
const MAX_TEXT: int = 200
const MAX_CENTS: int = 1000000000000000


## True when the value is a finite whole number from lo to hi.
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


## The int at key, or fallback when it is missing or bad.
static func int_at(data: Dictionary, key: String, lo: int, hi: int, fallback: int) -> int:
	var value: Variant = data.get(key)
	# is_int_in() written out for a float, the common case.
	if value is float:
		var number: float = value
		if number == floorf(number) and number >= float(lo) and number <= float(hi):
			return int(number)
		return fallback
	if is_int_in(value, lo, hi):
		return int(value)
	return fallback


static func bool_at(data: Dictionary, key: String, fallback: bool) -> bool:
	var value: Variant = data.get(key)
	if value is bool:
		return value
	return fallback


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


static func dict_at(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key)
	if value is Dictionary:
		return value
	return {}


## A list of whole numbers in range, or null when any entry is bad.
static func ints(value: Variant, lo: int, hi: int, max_size: int = MAX_LIST) -> Variant:
	if not (value is Array) or (value as Array).size() > max_size:
		return null
	var out: PackedInt32Array = PackedInt32Array()
	for item: Variant in value:
		if not is_int_in(item, lo, hi):
			return null
		out.append(int(item))
	return out


static func strings(value: Variant, max_size: int = MAX_LIST) -> Variant:
	if not (value is Array) or (value as Array).size() > max_size:
		return null
	var out: PackedStringArray = PackedStringArray()
	for item: Variant in value:
		if not (item is String) or (item as String).length() > MAX_TEXT:
			return null
		out.append(item)
	return out


## A tile written as [x, y], or null.
static func tile(value: Variant) -> Variant:
	var pair: Variant = ints(value, -1, 4096, 2)
	if pair == null or (pair as PackedInt32Array).size() != 2:
		return null
	return Vector2i(pair[0], pair[1])


static func tile_to(tile_value: Vector2i) -> Array:
	return [tile_value.x, tile_value.y]


## A list of whole numbers in range that skips bad entries and stops at
## max_size, so one damaged entry does not cost the whole list. Anything that
## is not a list gives an empty one.
static func ints_kept(value: Variant, lo: int, hi: int, max_size: int = MAX_LIST) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if not (value is Array):
		return out
	for item: Variant in value:
		if out.size() >= max_size:
			break
		if is_int_in(item, lo, hi):
			out.append(int(item))
	return out


## Like ints_kept, but a bad entry becomes fallback so places in the list
## (seats, for example) keep their meaning.
static func ints_filled(value: Variant, lo: int, hi: int, fallback: int, max_size: int = MAX_LIST) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if not (value is Array):
		return out
	for item: Variant in value:
		if out.size() >= max_size:
			break
		out.append(int(item) if is_int_in(item, lo, hi) else fallback)
	return out


## Text entries that skip bad ones and stop at max_size.
static func strings_kept(value: Variant, max_size: int = MAX_LIST) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not (value is Array):
		return out
	for item: Variant in value:
		if out.size() >= max_size:
			break
		if item is String and (item as String).length() <= MAX_TEXT:
			out.append(item)
	return out
