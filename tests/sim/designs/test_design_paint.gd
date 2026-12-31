# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Colors in saved track designs: a design carries its ride's colors, older
## designs and bad values give the model's colors, and placing a design
## paints the new ride, or uses the colors the player chose.

const HOPPER: String = "junior_coaster_meadow_hopper"
const AT: Vector2i = Vector2i(20, 30)
const Z: int = 12
const TEST_LIMIT: int = 20000

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _money_park() -> Park:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, 12)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	return p


func _hopper_dict() -> Dictionary:
	return (_defs().designs[HOPPER] as TrackDesign).to_dict()


func test_coaster_types_get_the_four_standard_slots() -> void:
	var def: RideDef = _defs().ride(str(_hopper_dict()["ride"]))
	assert_eq(def.paint_slots, PaintPalette.TRACK_SLOTS)


func test_a_design_keeps_its_colors() -> void:
	var data: Dictionary = _hopper_dict()
	assert_false(data.has("paint"), "a design in its own colors writes no paint")
	data["paint"] = [1, 2, 3, 4]
	var d: TrackDesign = TrackDesign.from_dict(data, _defs())
	assert_eq(d.problem, "")
	assert_eq(Array(d.paint), [1, 2, 3, 4])
	assert_eq(d.to_dict()["paint"], [1, 2, 3, 4])
	var again: TrackDesign = TrackDesign.from_dict(JSON.parse_string(JSON.stringify(d.to_dict())), _defs())
	assert_eq(Array(again.paint), [1, 2, 3, 4], "through JSON")


func test_old_and_bad_design_colors_fall_back() -> void:
	var data: Dictionary = _hopper_dict()
	assert_eq(Array(TrackDesign.from_dict(data, _defs()).paint), [-1, -1, -1, -1], "an older design")
	for bad: Variant in ["red", 5, null, {}, [99, -3, 1.5, "x"]]:
		data["paint"] = bad
		var d: TrackDesign = TrackDesign.from_dict(data, _defs())
		assert_eq(d.problem, "", "bad colors never refuse a design")
		assert_eq(Array(d.paint), [-1, -1, -1, -1], "fallback for %s" % str(bad))
	data["paint"] = [7, 99, -1, 0]
	assert_eq(Array(TrackDesign.from_dict(data, _defs()).paint), [7, -1, -1, 0], "one bad slot alone")


func test_placing_a_design_paints_the_ride() -> void:
	var p: Park = _money_park()
	var data: Dictionary = _hopper_dict()
	data["paint"] = [5, 6, 7, 8]
	var res: CommandResult = p.execute(DesignArea.design_place(data, AT.x, AT.y, Z, 0))
	assert_true(res.ok, res.error)
	var r: Ride = p.rides.ride(int(res.data["id"]))
	assert_eq(Array(r.paint), [5, 6, 7, 8])
	# The player's choice when placing wins over the design's.
	var q: Park = _money_park()
	res = q.execute(DesignArea.design_place(data, AT.x, AT.y, Z, 0, [0, -1, -1, 1]))
	assert_true(res.ok, res.error)
	assert_eq(Array(q.rides.ride(int(res.data["id"])).paint), [0, -1, -1, 1])
	assert_eq(q.check(DesignArea.design_place(data, AT.x + 20, AT.y, Z, 0, [0, 1])).error, "bad_value")
	assert_eq(q.check(DesignArea.design_place(data, AT.x + 20, AT.y, Z, 0, [24, 1, 1, 1])).error, "bad_value")
	# One undo takes the whole ride away, colors and all.
	for inv: Dictionary in res.inverse:
		assert_true(q.execute(inv).ok)
	assert_eq(q.rides.ids.size(), 0)
	assert_eq(q.finance.ledger_sum(), q.finance.cash)


func test_a_design_taken_from_a_painted_ride_carries_its_colors() -> void:
	var p: Park = _money_park()
	var res: CommandResult = p.execute(DesignArea.design_place(_hopper_dict(), AT.x, AT.y, Z, 0))
	assert_true(res.ok, res.error)
	var r: Ride = p.rides.ride(int(res.data["id"]))
	assert_true(p.execute(RideArea.ride_paint(r.id, [10, 11, 12, 13])).ok)
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	assert_eq(r.test_fail, "", "the test passed")
	var d: TrackDesign = TrackDesign.from_ride(p, r.id)
	assert_eq(d.problem, "")
	assert_eq(Array(d.paint), [10, 11, 12, 13])
