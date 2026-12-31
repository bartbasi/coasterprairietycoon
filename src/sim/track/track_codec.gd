# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackCodec
extends RefCounted
## Exact floats in track saves. The JSON reader does not give back every
## double it wrote (about one in eight in a quick check, and one in three of
## the tiny ones), and a train saved halfway round a lap must run on exactly
## the same. So a float is saved as the 16 hex digits of its 64 bits. A plain
## JSON number still loads, so a hand written save works too.

const HEX: String = "0123456789abcdef"


static func text(x: float) -> String:
	var b: PackedByteArray = PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	return b.hex_encode()


## The float that text() wrote, or a plain number. NAN when it is neither,
## is not finite, or lies outside lo to hi.
static func read(v: Variant, lo: float, hi: float) -> float:
	var x: float = NAN
	if v is String:
		var s: String = (v as String).to_lower()
		if s.length() != 16:
			return NAN
		for c: String in s:
			if not HEX.contains(c):
				return NAN
		x = s.hex_decode().decode_double(0)
	elif v is float or v is int:
		x = float(v)
	if not is_finite(x) or x < lo or x > hi:
		return NAN
	return x


static func texts(values: PackedFloat64Array) -> Array:
	var out: Array = []
	for x: float in values:
		out.append(text(x))
	return out


## The list that texts() wrote, when it has exactly size good entries.
## Otherwise an empty list.
static func read_list(v: Variant, size: int, lo: float, hi: float) -> PackedFloat64Array:
	var out: PackedFloat64Array = PackedFloat64Array()
	if not (v is Array) or (v as Array).size() != size:
		return out
	for item: Variant in v:
		var x: float = read(item, lo, hi)
		if is_nan(x):
			return PackedFloat64Array()
		out.append(x)
	return out
