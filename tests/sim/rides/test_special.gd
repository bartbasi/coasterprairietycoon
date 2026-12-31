# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Today's special (FEATURES F22), the stall and command side.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


func _stall(p: Park, def_id: String, x: int) -> Stall:
	Fakes.lay(p, [Vector2i(x, 6), Vector2i(x + 1, 6)], PathNode.KIND_PATH)
	var result: CommandResult = p.execute(RideArea.stall_place(def_id, x, 5, 2))
	assert_true(result.ok, result.error)
	return p.stalls.stall(int(result.data["id"]))


func _next_day(p: Park) -> void:
	p.clock.tick = (p.clock.day_count() + 1) * SimClock.TICKS_PER_DAY - 1
	p.tick()


func test_the_special_sells_at_80_percent_of_the_fair_price() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	assert_eq(p.stalls.fair_price(p, s), 700)
	var result: CommandResult = p.execute(ParkArea.stall_special(s.id))
	assert_true(result.ok, result.error)
	assert_eq(p.stalls.special_stall, s.id)
	assert_eq(s.price, 560)
	assert_true(p.stalls.is_special(s))
	# Rounded down to 10 cents.
	s.def.base_price = 735
	assert_eq(p.stalls.special_price(p, s), 580)


func test_the_price_is_set_again_each_day() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	p.execute(ParkArea.stall_special(s.id))
	s.def.base_price = 1000
	_next_day(p)
	assert_eq(s.price, 800)


func test_once_a_day() -> void:
	var p: Park = Fakes.park()
	var a: Stall = _stall(p, "burger_stall", 5)
	var b: Stall = _stall(p, "soft_drink_stall", 10)
	assert_true(p.execute(ParkArea.stall_special(a.id)).ok)
	assert_eq(p.check(ParkArea.stall_special(b.id)).error, "changed_today")
	assert_eq(p.check(ParkArea.stall_special(0)).error, "changed_today")
	_next_day(p)
	assert_true(p.execute(ParkArea.stall_special(b.id)).ok, "a new day, a new special")
	assert_eq(p.stalls.special_stall, b.id, "one special at a time")
	assert_eq(a.price, 630, "the old special has its price back")


func test_ending_restores_the_players_price() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	assert_true(p.execute(RideArea.stall_price(s.id, 900)).ok)
	p.execute(ParkArea.stall_special(s.id))
	assert_eq(s.price, 560)
	# A price set meanwhile waits for the special to end.
	assert_true(p.execute(RideArea.stall_price(s.id, 950)).ok)
	assert_eq(s.price, 560)
	_next_day(p)
	assert_true(p.execute(ParkArea.stall_special(0)).ok)
	assert_eq(p.stalls.special_stall, 0)
	assert_eq(s.price, 950)
	assert_true(s.price_set_by_player)


func test_a_never_set_price_stays_the_games() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	p.execute(ParkArea.stall_special(s.id))
	_next_day(p)
	p.execute(ParkArea.stall_special(0))
	assert_eq(s.price, 630)
	assert_false(s.price_set_by_player)


func test_refusals() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	var loo: Stall = _stall(p, "restroom", 10)
	assert_eq(p.check(ParkArea.stall_special(loo.id)).error, "not_food_or_drink")
	assert_eq(p.check(ParkArea.stall_special(999)).error, "unknown_id")
	assert_eq(p.check(ParkArea.stall_special(0)).error, "no_special")
	for bad: Variant in [-1, 1.5, "1", null, [], {}, 1.0e30]:
		assert_eq(p.check({"type": "stall_special", "stall": bad}).error, "bad_value", str(bad))
	assert_eq(p.check({"type": "stall_special"}).error, "bad_value")
	p.execute(ParkArea.stall_special(s.id))
	_next_day(p)
	assert_eq(p.check(ParkArea.stall_special(s.id)).error, "already_special")


func test_demolishing_the_special_ends_it() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	p.execute(ParkArea.stall_special(s.id))
	assert_true(p.execute(RideArea.stall_demolish(s.id)).ok)
	assert_eq(p.stalls.special_stall, 0)


func test_save_round_trip_and_unused_saves_as_before() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	assert_false(p.stalls.to_dict().has("special"), "a park that never used it saves no field")
	p.execute(RideArea.stall_price(s.id, 900))
	p.execute(ParkArea.stall_special(s.id))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(p.stalls.to_dict()))
	var q: Park = Fakes.park()
	q.clock.tick = p.clock.tick
	assert_true(q.stalls.from_dict(q, saved))
	assert_eq(q.stalls.special_stall, s.id)
	assert_eq(q.stalls.special_day, p.clock.day_count())
	assert_eq(q.stalls.special_own_price, 900)
	assert_true(q.stalls.special_own_set)
	assert_eq(q.check(ParkArea.stall_special(0)).error, "changed_today")


func test_hostile_special_loads_safely() -> void:
	var p: Park = Fakes.park()
	var s: Stall = _stall(p, "burger_stall", 5)
	var loo: Stall = _stall(p, "restroom", 10)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(p.stalls.to_dict()))
	for bad: Variant in ["x", [], 5, {"stall": loo.id, "day": 1}, {"stall": 999, "day": 1}, {"stall": s.id, "day": -5},
			{"stall": s.id, "day": 1.5, "own_price": 1.0e30, "own_set": "yes"}]:
		saved["special"] = bad
		var q: Park = Fakes.park()
		assert_true(q.stalls.from_dict(q, saved), str(bad))
		assert_eq(q.stalls.special_stall, 0, str(bad))
		assert_true(q.stalls.special_own_price >= 0 and q.stalls.special_own_price <= 4000)
