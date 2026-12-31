# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Track effects in saved designs (FEATURES F20): the "fx" notation after a
## piece, the price, placing builds them, B counts them, and bad ones are
## dropped without refusing the design.

const HOPPER: String = "junior_coaster_meadow_hopper"
const AT: Vector2i = Vector2i(20, 30)
const Z: int = 12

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


## The hopper with fog on the first plain front piece and a sound on the
## second, or {} when it has no two plain pieces.
func _with_effects() -> Dictionary:
	var data: Dictionary = (_defs().designs[HOPPER] as TrackDesign).to_dict()
	var front: Array = data["front"]
	var put: int = 0
	for i: int in front.size():
		var text: String = str(front[i])
		if text.contains(":") or not text.begins_with("straight"):
			continue
		front[i] = text + (" fx 2" if put == 0 else " fx 5 3")
		put += 1
		if put == 2:
			return data
	return {}


func test_the_notation_reads_and_writes() -> void:
	assert_eq(TrackDesign.with_fx("straight", 1, 0), "straight fx 1")
	assert_eq(TrackDesign.with_fx("straight", 5, 2), "straight fx 5 2")
	assert_eq(TrackDesign.with_fx("straight", 0, 0), "straight", "none writes nothing")
	assert_eq(TrackDesign.read_piece("straight fx 1"), ["straight", "", 0, 1, 0])
	assert_eq(TrackDesign.read_piece("straight fx 5 2"), ["straight", "", 0, 5, 2])
	assert_eq(TrackDesign.read_piece("straight"), ["straight", "", 0, 0, 0], "an old piece")
	for bad: String in ["straight fx 9", "straight fx 5", "straight fx 1 1", "straight fx x", "straight fx 5 7", "straight fx "]:
		var p: Array = TrackDesign.read_piece(bad)
		assert_eq(p.size(), 5, bad)
		if p.size() == 5:
			assert_eq(p[3], 0, "a bad effect is dropped: %s" % bad)


func test_a_design_keeps_its_effects_and_its_price_counts_them() -> void:
	var data: Dictionary = _with_effects()
	assert_false(data.is_empty(), "the hopper has plain straight pieces")
	var plain: TrackDesign = _defs().designs[HOPPER]
	var d: TrackDesign = TrackDesign.from_dict(data, _defs())
	assert_eq(d.problem, "")
	assert_eq(d.flat_cost - plain.flat_cost, TrackRide.FX_COST[2] + TrackRide.FX_COST[5])
	var again: TrackDesign = TrackDesign.from_dict(JSON.parse_string(JSON.stringify(d.to_dict())), _defs())
	assert_eq(DesignArea.effects(again).size(), 2, "through JSON")
	assert_eq(again.flat_cost, d.flat_cost)
	assert_false(JSON.stringify(plain.to_dict()).contains(" fx "), "a design without effects is written as before")


func test_placing_builds_the_effects_and_b_counts_them() -> void:
	var data: Dictionary = _with_effects()
	var p: Park = _money_park()
	var res: CommandResult = p.execute(DesignArea.design_place(data, AT.x, AT.y, Z, 0))
	assert_true(res.ok, res.error)
	var r: Ride = p.rides.ride(int(res.data["id"]))
	assert_eq(r.track.fx_count(), 2)
	assert_true(r.track.has_fx(TrackSegment.FX_SOUND))
	var q: Park = _money_park()
	var plain: CommandResult = q.execute(DesignArea.design_place((_defs().designs[HOPPER] as TrackDesign).to_dict(), AT.x, AT.y, Z, 0))
	assert_true(plain.ok, plain.error)
	var r2: Ride = q.rides.ride(int(plain.data["id"]))
	assert_eq(r.paid - r2.paid, TrackRide.FX_COST[2] + TrackRide.FX_COST[5], "paid for")
	var with_fx: int = int(RideBonus.compute(p, r)["total"])
	var without: int = int(RideBonus.compute(q, r2)["total"])
	assert_eq(with_fx - without, mini(9, RideBonus.CAP_TRACKED - without), "fog 0.06 and a sound 0.03")
	assert_eq(p.rides.monthly_cost(r) - q.rides.monthly_cost(r2), TrackRide.FX_RUN[2] + TrackRide.FX_RUN[5])
	var written: int = 0
	for seg: TrackSegment in r.track.segments:
		if TrackDesign._piece_text(seg).contains(" fx "):
			written += 1
	assert_eq(written, 2, "a design taken from the ride writes them")
	for inv: Dictionary in res.inverse:
		assert_true(p.execute(inv).ok)
	assert_eq(p.rides.ids.size(), 0)
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_effects_on_a_station_or_past_four_are_dropped() -> void:
	var data: Dictionary = (_defs().designs[HOPPER] as TrackDesign).to_dict()
	var front: Array = data["front"]
	for i: int in front.size():
		if not str(front[i]).contains(" fx "):
			front[i] = str(front[i]) + " fx 2"
	var d: TrackDesign = TrackDesign.from_dict(data, _defs())
	assert_eq(d.problem, "", "never refused for its effects")
	assert_true(DesignArea.effects(d).size() <= TrackRide.FX_MAX)
