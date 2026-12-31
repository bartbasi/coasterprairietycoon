# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Piece tables made away from the catalog (TrackCatalog.make_table) and put
## in use (use_table): the loading thread makes one while the main thread
## goes on, and only the main thread puts it in use.

const Hash: GDScript = preload("res://tests/track/catalog_hash.gd")

## The table in use when a test began. It is put back after, so the pieces
## other tests in the same run hold stay the ones every reader gives.
var _was: TrackTable = null


func before_each() -> void:
	TrackCatalog.ids()
	_was = TrackCatalog._table


func after_each() -> void:
	if not is_same(TrackCatalog._table, _was):
		TrackCatalog._forget()
		TrackCatalog.use_table(_was)


func _make() -> TrackTable:
	return TrackCatalog.make_table()


## Two threads and the main thread each make a table at the same time. All
## three are the table the old catalog built, and the table in use and every
## static of the catalog stay as they were.
func test_tables_made_on_two_threads_match_and_touch_nothing() -> void:
	assert_true(TrackCatalog.ids().size() > 100, "a table in use")
	var table_before: TrackTable = TrackCatalog._table
	var pieces_before: Dictionary = TrackCatalog._pieces
	var by_entry_before: Dictionary = TrackCatalog._by_entry
	var stations_before: Dictionary = TrackCatalog._stations
	var ids_before: PackedStringArray = TrackCatalog._ids
	var speed_before: float = TrackCatalog._overbank_speed
	var a: Thread = Thread.new()
	var b: Thread = Thread.new()
	var started: int = Time.get_ticks_usec()
	assert_eq(a.start(_make), OK, "thread a")
	assert_eq(b.start(_make), OK, "thread b")
	var here: TrackTable = TrackCatalog.make_table()
	var made_a: Variant = a.wait_to_finish()
	var made_b: Variant = b.wait_to_finish()
	print("three track tables made at once in %d ms" % ((Time.get_ticks_usec() - started) / 1000))
	assert_true(made_a is TrackTable and made_b is TrackTable, "both threads came back with a table")
	if not (made_a is TrackTable and made_b is TrackTable):
		return
	var want: String = Hash.table_hash(here)
	assert_eq(want, Hash.TABLE_HASH, "the main thread's table")
	assert_eq(Hash.table_hash(made_a as TrackTable), want, "thread a's table")
	assert_eq(Hash.table_hash(made_b as TrackTable), want, "thread b's table")
	assert_false(is_same(made_a, made_b) or is_same(made_a, here) or is_same(made_b, here), "three tables")
	assert_true(is_same(TrackCatalog._table, table_before), "the table in use stays")
	assert_true(is_same(TrackCatalog._pieces, pieces_before), "its pieces")
	assert_true(is_same(TrackCatalog._by_entry, by_entry_before), "its entries")
	assert_true(is_same(TrackCatalog._stations, stations_before), "its stations")
	assert_eq(TrackCatalog._ids, ids_before, "its ids")
	assert_eq(TrackCatalog._overbank_speed, speed_before, "its speed")
	assert_true(is_same(TrackCatalog.piece("straight"), pieces_before["straight"]), "readers still see it")


## A table made on a thread puts nothing in use. Once the main thread uses
## it, every reader gives its very objects.
func test_a_table_made_on_a_thread_is_what_every_reader_gives() -> void:
	TrackCatalog._forget()
	var maker: Thread = Thread.new()
	assert_eq(maker.start(_make), OK)
	var made: Variant = maker.wait_to_finish()
	assert_false(TrackCatalog.has_table(), "making one put nothing in use")
	assert_true(made is TrackTable, "the thread came back with a table")
	if not (made is TrackTable):
		return
	var t: TrackTable = made
	TrackCatalog.use_table(t)
	assert_true(TrackCatalog.has_table())
	assert_eq(TrackCatalog.ids(), t.ids)
	for id: String in t.ids:
		assert_true(is_same(TrackCatalog.piece(id), t.pieces[id]), id)
	for n: int in range(TrackCatalog.MIN_STATION, TrackCatalog.MAX_STATION + 1):
		assert_true(is_same(TrackCatalog.station(n), t.stations[n]), "station of %d" % n)
	for slope: int in range(-3, 4):
		for bank: int in range(-2, 3):
			var given: Array[TrackPiece] = TrackCatalog.entering(slope, bank)
			var listed: Array = t.by_entry.get("%d,%d" % [slope, bank], [])
			assert_eq(given.size(), listed.size(), "entering %d %d" % [slope, bank])
			for k: int in mini(given.size(), listed.size()):
				assert_true(is_same(given[k], listed[k]), "entering %d %d, %d" % [slope, bank, k])
	assert_eq(TrackCatalog.overbank_speed(), t.overbank_speed)
	assert_eq(Hash.catalog_hash(), Hash.TABLE_HASH, "the table the old catalog built")


## A second table never replaces the first, and an empty one or none is
## never used.
func test_use_table_twice_keeps_the_first() -> void:
	assert_true(TrackCatalog.ids().size() > 100, "a table in use")
	var older: TrackTable = TrackCatalog._table
	var first: TrackTable = TrackCatalog.make_table()
	TrackCatalog._forget()
	TrackCatalog.use_table(null)
	TrackCatalog.use_table(TrackTable.new())
	assert_false(TrackCatalog.has_table(), "nothing to use")
	TrackCatalog.use_table(first)
	TrackCatalog.use_table(older)
	assert_true(is_same(TrackCatalog._table, first), "the first stays")
	assert_true(is_same(TrackCatalog.piece("straight"), first.pieces["straight"]), "readers give the first")
	assert_false(is_same(TrackCatalog.piece("straight"), older.pieces["straight"]))


## Every station length comes with the table, and a length out of range gets
## the nearest one.
func test_stations_come_with_the_table() -> void:
	for n: int in range(TrackCatalog.MIN_STATION, TrackCatalog.MAX_STATION + 1):
		var p: TrackPiece = TrackCatalog.station(n)
		assert_not_null(p, "station of %d" % n)
		if p != null:
			assert_eq(p.next_tile, Vector2i(n, 0))
	assert_true(is_same(TrackCatalog.station(0), TrackCatalog.station(TrackCatalog.MIN_STATION)))
	assert_true(is_same(TrackCatalog.station(99), TrackCatalog.station(TrackCatalog.MAX_STATION)))
