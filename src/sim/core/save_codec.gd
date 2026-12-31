# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SaveCodec
extends RefCounted
## Small helpers every store can use in its to_dict() and from_dict():
## run length coding for big int arrays (ARCHITECTURE 11) and 64-bit ints as
## text. Pure.


## [value, count, value, count, ...] for a packed int or byte array.
static func rle(values: Variant) -> Array:
	var out: Array = []
	var size: int = 0
	if values is PackedInt32Array:
		size = (values as PackedInt32Array).size()
	elif values is PackedByteArray:
		size = (values as PackedByteArray).size()
	else:
		return out
	var i: int = 0
	while i < size:
		var v: int = values[i]
		var run: int = 1
		while i + run < size and values[i + run] == v:
			run += 1
		out.append(v)
		out.append(run)
		i += run
	return out


## Reads rle() output back. Returns an empty array when the data is not a run
## list of exactly expected values, each from lo to hi.
static func unrle_ints(data: Variant, expected: int, lo: int, hi: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if not (data is Array) or expected <= 0:
		return out
	var runs: Array = data
	if runs.size() % 2 != 0 or runs.size() > expected * 2:
		return out
	out.resize(expected)
	var at: int = 0
	var i: int = 0
	while i < runs.size():
		if not (CommandInput.is_int(runs[i], lo, hi) and CommandInput.is_int(runs[i + 1], 1, expected - at)):
			return PackedInt32Array()
		var v: int = int(runs[i])
		var run: int = int(runs[i + 1])
		for k: int in run:
			out[at + k] = v
		at += run
		i += 2
	if at != expected:
		return PackedInt32Array()
	return out


## A 64-bit int as decimal text, because a JSON number holds only 53 bits.
static func int_text(v: int) -> String:
	return str(v)


## Reads int_text() back. ok[0] is set false when the text is not an int.
static func text_int(v: Variant, ok: Array) -> int:
	if v is String and (v as String).is_valid_int() and (v as String).length() <= 20:
		var text: String = v
		var parsed: int = text.to_int()
		# to_int() clamps on overflow; a text that does not round trip is bad.
		if str(parsed) == text.lstrip("+") or (text.begins_with("-") and str(parsed) == text):
			return parsed
	if not ok.is_empty():
		ok[0] = false
	return 0


## A deep copy of parsed JSON with every whole number float turned back into
## an int, so data that went through JSON once hashes and saves the same as
## data that never did (a player's scenario carried in a save). Floats with
## a fraction, and numbers too big to be exact, stay floats. Pure.
static func whole_numbers(value: Variant) -> Variant:
	if value is float:
		var f: float = value
		if is_finite(f) and floorf(f) == f and absf(f) < 4.0e15:
			return int(f)
		return f
	if value is Dictionary:
		var out: Dictionary = {}
		var source: Dictionary = value
		for key: Variant in source.keys():
			out[key] = whole_numbers(source[key])
		return out
	if value is Array:
		var list: Array = []
		for item: Variant in value:
			list.append(whole_numbers(item))
		return list
	return value
