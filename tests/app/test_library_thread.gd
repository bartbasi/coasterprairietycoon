# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The definition library loads on a thread of its own (src/app/lazy.gd). When the system
## refuses the thread, the front door must not wait for one for ever: the library counts as
## ready, there is nothing to take, and the shell loads the definitions itself
## (review 2026-12-24, Z3).


func after_each() -> void:
	Lazy.test_refuse_thread = false
	Lazy.finish()


func test_a_thread_that_cannot_start_leaves_the_door_free() -> void:
	Lazy.test_refuse_thread = true
	Lazy.start_library()
	assert_true(Lazy.library_ready(), "nothing is waited for")
	assert_null(Lazy.take_library(), "there is no library to take, the shell loads its own")
	# A second call is fine too.
	Lazy.start_library()
	assert_true(Lazy.library_ready(), "still ready")


func test_without_a_start_the_library_counts_as_ready_and_empty() -> void:
	assert_true(Lazy.library_ready(), "never started")
	assert_null(Lazy.take_library(), "nothing taken")


## The same thread works out the table of track pieces, so the first coaster does
## not stop the game. Until take_library() puts it in use, nothing changed.
func test_the_library_thread_brings_the_track_piece_table() -> void:
	TrackCatalog.ids()
	var was: TrackTable = TrackCatalog._table
	TrackCatalog._forget()
	Lazy.start_library()
	while not Lazy.library_ready():
		OS.delay_msec(5)
	assert_false(TrackCatalog.has_table(), "the thread itself puts nothing in use")
	assert_not_null(Lazy.take_library(), "the definitions are there")
	assert_true(TrackCatalog.has_table(), "the table is in use once the library is taken")
	assert_eq(TrackCatalog.ids(), was.ids, "with every piece")
	TrackCatalog._forget()
	TrackCatalog.use_table(was)
