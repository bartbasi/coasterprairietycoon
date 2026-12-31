# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name CommandInput
extends RefCounted
## Checks for command fields. Commands are untrusted input: they can come from
## a replay or a save, where every number is a float and any field can hold any
## type (ARCHITECTURE 5.4). Every area reads its fields through these, so a
## wrong type gives a clean "bad_value" error and never a script error.

## Far ceilings for one command, so a hostile file cannot make one huge.
const MAX_DEPTH: int = 8
const MAX_ITEMS: int = 20000
const MAX_TEXT: int = 2000
## Largest whole number a JSON float holds exactly.
const MAX_EXACT: float = 9007199254740992.0


## True when v is a whole number from lo to hi. Accepts an int, or a float that
## holds a whole number (what the JSON parser gives back).
## Text a player typed or a file holds, made safe to keep and show: tabs
## and line breaks become spaces, control, direction and invisible
## characters are dropped, spaces are joined, the ends trimmed, at most
## max_length characters. Empty when nothing is left. Pure.
static func clean_text(text: String, max_length: int) -> String:
	var out: String = ""
	var space: bool = false
	for i: int in mini(text.length(), 1024):
		var c: int = text.unicode_at(i)
		if c == 9 or c == 10 or c == 13:
			c = 32
		if c < 32 or c == 127 or (c >= 0x80 and c < 0xA0) or (c >= 0xD800 and c <= 0xDFFF) or c == 0xFEFF or (c >= 0x200B and c <= 0x200F) or (c >= 0x202A and c <= 0x202E) or (c >= 0x2066 and c <= 0x2069) or (c >= 0xFFF9 and c <= 0xFFFF):
			continue
		if c == 32:
			space = out.length() > 0
			continue
		if space:
			out += " "
			space = false
		out += String.chr(c)
	return out.left(max_length).strip_edges()


static func is_int(v: Variant, lo: int, hi: int) -> bool:
	if v is int:
		return v >= lo and v <= hi
	if v is float:
		var f: float = v
		# Not a number fails the whole number test and an infinity the
		# ceiling, so neither needs a test of its own.
		if f != floorf(f) or absf(f) > MAX_EXACT:
			return false
		return f >= float(lo) and f <= float(hi)
	return false


## The field as an int, or fallback when it is missing, the wrong type or out
## of range. Use has_int() first when a missing field is an error.
static func get_int(command: Dictionary, key: String, lo: int, hi: int, fallback: int = 0) -> int:
	var v: Variant = command.get(key)
	if not is_int(v, lo, hi):
		return fallback
	return int(v)


static func has_int(command: Dictionary, key: String, lo: int, hi: int) -> bool:
	return is_int(command.get(key), lo, hi)


static func has_string(command: Dictionary, key: String, max_length: int = 64) -> bool:
	var v: Variant = command.get(key)
	return v is String and (v as String).length() <= max_length


static func get_string(command: Dictionary, key: String, fallback: String = "") -> String:
	var v: Variant = command.get(key)
	return v if v is String else fallback


static func get_bool(command: Dictionary, key: String, fallback: bool = false) -> bool:
	var v: Variant = command.get(key)
	return v if v is bool else fallback


## The field as an Array, or an empty one.
static func get_array(command: Dictionary, key: String, max_size: int = MAX_ITEMS) -> Array:
	var v: Variant = command.get(key)
	if v is Array and (v as Array).size() <= max_size:
		return v
	return []


## A deep copy of plain data with every whole number float turned into an int,
## so a command reads the same whether it came from code or from JSON. Park
## stores commands this way, which keeps the save and its hash canonical.
static func normalized(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			if f == floorf(f) and absf(f) <= MAX_EXACT:
				return int(f)
			return f
		TYPE_ARRAY:
			var out: Array = []
			for item: Variant in v:
				out.append(normalized(item))
			return out
		TYPE_DICTIONARY:
			var d: Dictionary = v
			var out_d: Dictionary = {}
			for key: Variant in d.keys():
				out_d[key] = normalized(d[key])
			return out_d
	return v


## True when v holds only plain data: null, bool, int, finite float, String,
## Array and Dictionary with String keys, within the depth and size ceilings.
## Commands must be plain so they save and replay as JSON.
static func is_plain(v: Variant, depth: int = 0) -> bool:
	if depth > MAX_DEPTH:
		return false
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT:
			return true
		TYPE_FLOAT:
			return not (is_nan(v) or is_inf(v))
		TYPE_STRING:
			return (v as String).length() <= MAX_TEXT
		TYPE_ARRAY:
			var a: Array = v
			if a.size() > MAX_ITEMS:
				return false
			for item: Variant in a:
				if not is_plain(item, depth + 1):
					return false
			return true
		TYPE_DICTIONARY:
			var d: Dictionary = v
			if d.size() > MAX_ITEMS:
				return false
			for key: Variant in d.keys():
				if not (key is String) or not is_plain(d[key], depth + 1):
					return false
			return true
	return false
