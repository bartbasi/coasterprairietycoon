# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## One SHA-256 digest of a whole piece table, to the last bit, for
## test_track_catalog_table.gd and test_track_table.gd.

## Taken from the table as the catalog built it before it was made faster
## (2026-12-25), so the faster build is proven to give the very same table.
## When a piece is changed on purpose, put the new hash from the failure
## message here. New pieces go at the end of the list, and the hash of the
## table without them must stay the one before (as BEFORE_LEAN below).
const TABLE_HASH: String = "e94eb7f096645893d1fd3af653295d092b3f30c400cbe01e63e383ce10cf340f"
## The table before the leaning curves came (2026-12-26): the hash of the
## table with every piece of the family "lean_curve" left out, so every
## older piece is proven to be as it was, to the last bit, in its place.
const BEFORE_LEAN: String = "3863fbb95e9ac67a5ea66dbf2e89cfe69c5f15ffd8b8efc37facf8d84d641966"
const LEAN_FAMILY: String = "lean_curve"

## Every field a TrackPiece has, in the order they are hashed. _forces is
## left out: it is a cache that forces() fills on use, not part of the table.
const FIELDS: PackedStringArray = [
	"id", "name", "family", "cost_mult", "element", "size", "hand",
	"slope_in", "slope_out", "bank_in", "bank_out", "turn", "next_tile", "rise",
	"length", "units", "tiles", "top", "bottom", "step", "pos", "rot", "curv",
]


## The table in use, through the catalog's readers: every field of every
## piece in ids() order, the station of every length, which pieces enter
## each slope and bank, and the overbanked turn's speed.
## skip: a family to leave out, as if its pieces were not there.
static func catalog_hash(skip: String = "") -> String:
	return _digest(
		TrackCatalog.ids(),
		func(id: String) -> TrackPiece: return TrackCatalog.piece(id),
		func(n: int) -> TrackPiece: return TrackCatalog.station(n),
		func(slope: int, bank: int) -> Array: return TrackCatalog.entering(slope, bank),
		TrackCatalog.overbank_speed(), skip)


## The same digest for a TrackTable that need not be in use
## (TrackCatalog.make_table). Read through get(), so this file also loads
## with the catalog as it was before tables. by_entry's keys are
## "slope,bank", as TrackCatalog makes them.
static func table_hash(t: RefCounted) -> String:
	var pieces: Dictionary = t.get("pieces")
	var stations: Dictionary = t.get("stations")
	var by_entry: Dictionary = t.get("by_entry")
	return _digest(
		t.get("ids"),
		func(id: String) -> TrackPiece: return pieces.get(id),
		func(n: int) -> TrackPiece: return stations.get(n),
		func(slope: int, bank: int) -> Array: return by_entry.get("%d,%d" % [slope, bank], []),
		float(t.get("overbank_speed")))


static func _digest(ids: PackedStringArray, piece_of: Callable, station_of: Callable, entering_of: Callable, speed: float, skip: String = "") -> String:
	var kept: PackedStringArray = PackedStringArray()
	for id: String in ids:
		var p: TrackPiece = piece_of.call(id)
		if skip.is_empty() or p == null or p.family != skip:
			kept.append(id)
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes_of(kept.size()))
	for id: String in kept:
		ctx.update(piece_bytes(piece_of.call(id)))
	for n: int in range(TrackCatalog.MIN_STATION, TrackCatalog.MAX_STATION + 1):
		ctx.update(piece_bytes(station_of.call(n)))
	for slope: int in range(-3, 4):
		for bank: int in range(-2, 3):
			var names: PackedStringArray = PackedStringArray()
			for p: Variant in entering_of.call(slope, bank):
				if skip.is_empty() or (p as TrackPiece).family != skip:
					names.append((p as TrackPiece).id)
			ctx.update(bytes_of("%d %d %s" % [slope, bank, ",".join(names)]))
	ctx.update(bytes_of(speed))
	return ctx.finish().hex_encode()


## Each field's name and value, in FIELDS order.
static func piece_bytes(p: TrackPiece) -> PackedByteArray:
	if p == null:
		return bytes_of("no piece")
	var out: PackedByteArray = PackedByteArray()
	for field: String in FIELDS:
		out.append_array(bytes_of(field))
		out.append_array(bytes_of(p.get(field)))
	return out


## A value as bytes, with its size first where it has one so no two values
## run together. Floats keep every bit, and vectors their 32 bit floats as
## they are stored. Never empty.
static func bytes_of(v: Variant) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	match typeof(v):
		TYPE_STRING:
			var text: String = v
			var raw: PackedByteArray = text.to_utf8_buffer()
			out.append_array(PackedInt64Array([raw.size()]).to_byte_array())
			out.append_array(raw)
		TYPE_INT:
			out.append_array(PackedInt64Array([v]).to_byte_array())
		TYPE_FLOAT:
			out.append_array(PackedFloat64Array([v]).to_byte_array())
		TYPE_VECTOR2I:
			var cell: Vector2i = v
			out.append_array(PackedInt64Array([cell.x, cell.y]).to_byte_array())
		TYPE_ARRAY:
			var list: Array = v
			out.append_array(PackedInt64Array([list.size()]).to_byte_array())
			for item: Variant in list:
				out.append_array(bytes_of(item))
		TYPE_PACKED_FLOAT64_ARRAY:
			var values: PackedFloat64Array = v
			out.append_array(PackedInt64Array([values.size()]).to_byte_array())
			out.append_array(values.to_byte_array())
		TYPE_PACKED_VECTOR3_ARRAY:
			var points: PackedVector3Array = v
			out.append_array(PackedInt64Array([points.size()]).to_byte_array())
			out.append_array(points.to_byte_array())
		TYPE_PACKED_VECTOR4_ARRAY:
			var quats: PackedVector4Array = v
			out.append_array(PackedInt64Array([quats.size()]).to_byte_array())
			out.append_array(quats.to_byte_array())
		_:
			out.append_array(("no way to hash type %d" % typeof(v)).to_utf8_buffer())
	return out
