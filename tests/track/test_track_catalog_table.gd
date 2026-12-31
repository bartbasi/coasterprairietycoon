# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The piece table (TrackCatalog) to the last bit. The hash in
## catalog_hash.gd was taken from the table as the catalog built it before
## it was made faster, so the faster build is proven to give the same table,
## and any later change to a piece's shape, boxes or numbers shows up here.

const Hash: GDScript = preload("res://tests/track/catalog_hash.gd")
## The value types catalog_hash.gd knows how to hash.
const HASHED_TYPES: Array[int] = [TYPE_STRING, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR2I, TYPE_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_VECTOR4_ARRAY]


func test_every_field_of_every_piece_is_as_it_was() -> void:
	assert_true(TrackCatalog.ids().size() > 100, "the whole table")
	var got: String = Hash.catalog_hash()
	print("track catalog table hash: ", got)
	assert_eq(got, Hash.TABLE_HASH, "the piece table changed")


## A field added to TrackPiece must be hashed too, or this fails.
func test_the_hash_covers_every_field() -> void:
	var p: TrackPiece = TrackCatalog.piece("loop_medium_r")
	assert_not_null(p)
	if p == null:
		return
	for prop: Dictionary in p.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var field: String = str(prop["name"])
		if field.begins_with("_"):
			continue
		assert_true(Hash.FIELDS.has(field), "%s is hashed" % field)
	for field: String in Hash.FIELDS:
		assert_true(field in p, "%s is a field" % field)
		assert_true(HASHED_TYPES.has(typeof(p.get(field))), "%s has a type the hash knows" % field)


## The leaning curves came last (2026-12-26). Without them the table is the
## one before, to the last bit, every older piece in its place: saves and
## designs that name those pieces load and run as they did.
func test_without_the_leaning_curves_the_table_is_the_one_before() -> void:
	var got: String = Hash.catalog_hash(Hash.LEAN_FAMILY)
	print("track catalog table hash without the leaning curves: ", got)
	assert_eq(got, Hash.BEFORE_LEAN, "every piece before the leaning curves")
	var ids: PackedStringArray = TrackCatalog.ids()
	var first: int = ids.size()
	for i: int in ids.size():
		if TrackCatalog.piece(ids[i]).family == Hash.LEAN_FAMILY:
			first = mini(first, i)
	assert_eq(first, ids.size() - 12, "the 12 leaning curves are the last pieces")
