# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The format 5 park as an earlier build wrote it has the fixed rating (500).
## Loaded now, it switches to the live one at its first end of day
## (DESIGN 17.1), gently, and saves and loads in the middle of it.

const SLOT: String = "test_rating_switch_fixture"
const DAY: int = SimClock.TICKS_PER_DAY


func after_each() -> void:
	SaveStore.delete_park(SLOT)


func _load(lib: DefLibrary) -> Park:
	var text: String = FileAccess.get_file_as_string("res://tests/save/fixtures/format_5_busy.json")
	SaveStore.make_dirs()
	var f: FileAccess = FileAccess.open(SaveStore.parks_dir().path_join(SLOT + ".json"), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	return SaveStore.load_park(SLOT, lib)


func test_the_phone_park_switches_gently() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var p: Park = _load(lib)
	assert_not_null(p, SaveStore.last_error)
	if p == null:
		return
	assert_false(p.rating.live, "saved with the fixed rating")
	assert_eq(p.rating.value, 500)
	assert_true(p.rating.switch_due)
	var news: int = 0
	var awards: int = 0
	var first_day: int = -1
	var lowest: int = 1000
	for i: int in SimClock.TICKS_PER_MONTH:
		p.tick()
		for e: Dictionary in p.events.drain():
			match str(e["kind"]):
				"park.rating_live":
					news += 1
				"park.award":
					awards += 1
		if p.clock.tick % DAY == 0:
			if first_day < 0:
				first_day = p.rating.value
			lowest = mini(lowest, p.rating.value)
	assert_true(p.rating.live, "live after the first end of day")
	assert_eq(news, 1, "one line of news")
	assert_eq(awards, 0)
	assert_true(absi(first_day - 500) <= 125, "a quarter of the way at most on the first day: %d" % first_day)
	assert_true(lowest >= 440, "never more than 60 down in the first month: %d" % lowest)
	assert_true(p.rating.quiet_year)


func test_the_phone_park_saved_in_the_middle_plays_the_same() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var a: Park = _load(lib)
	var b: Park = _load(lib)
	if a == null or b == null:
		return
	for i: int in DAY * 2:
		b.tick()
		b.events.drain()
	assert_eq(SaveStore.save_park(b, SLOT), "")
	b = SaveStore.load_park(SLOT, lib)
	assert_not_null(b, SaveStore.last_error)
	if b == null:
		return
	for i: int in DAY * 4:
		b.tick()
		b.events.drain()
	for i: int in DAY * 6:
		a.tick()
		a.events.drain()
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))
