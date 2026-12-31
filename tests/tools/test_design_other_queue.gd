# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A ready made coaster whose entrance would open onto another ride's line is
## placed without that entrance (the sim's check says "other_queue"). The card
## says so in words, the price leaves the entrance out, and the place builds
## just that (review 2026-12-28, R18-L3).

const HOPPER: String = "junior_coaster_meadow_hopper"
const AT: Vector2i = Vector2i(20, 30)
const Z: int = 12

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _gate(check: CommandResult, which: String) -> Dictionary:
	for g: Dictionary in check.data["gates"]:
		if str(g["which"]) == which and int(g["station"]) == 0:
			return g
	return {}


func test_an_entrance_facing_another_rides_line_is_left_out_with_words_price_and_build() -> void:
	var p: Park = Park.new(_defs(), 3)
	p.world.setup(64, 64, 12)
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), true)
	p.finance.opening_cash = 100000000
	p.finance.add(p, "L01", 100000000)
	var d: TrackDesign = _defs().designs[HOPPER]
	# The first coaster stands with both gates, and a queue piece in front of its entrance.
	var first: CommandResult = DesignArea.check_design(p, d, AT.x, AT.y, Z, 0)
	assert_true(first.ok, first.error)
	assert_true(p.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 0)).ok)
	var gate: Dictionary = _gate(first, "entrance")
	var front: Vector2i = Vector2i(int(gate["x"]), int(gate["y"])) + World.DIRS[int(gate["dir"])]
	var laid: CommandResult = p.execute(WorldArea.path_place([[front.x, front.y, p.world.tile_low(front), -1]], PathNode.KIND_QUEUE, "paved"))
	assert_true(laid.ok, "the queue piece: %s" % laid.error)
	# A second one turned the other way, its entrance on the tile before that piece's far side.
	var probe: CommandResult = DesignArea.check_design(p, d, 40, 10, Z, 2)
	assert_true(probe.ok, probe.error)
	var mine: Dictionary = _gate(probe, "entrance")
	var want: Vector2i = front - World.DIRS[int(mine["dir"])]
	var offset: Vector2i = want - Vector2i(int(mine["x"]), int(mine["y"]))
	var at: Vector2i = Vector2i(40, 10) + offset
	var check: CommandResult = DesignArea.check_design(p, d, at.x, at.y, Z, 2)
	assert_true(check.ok, "the second coaster fits: %s %s" % [check.error, check.data])
	if not check.ok:
		return
	var skipped: Array = check.data["skipped"]
	assert_eq(skipped.size(), 1, "one gate is left out: %s" % str(skipped))
	if skipped.size() != 1:
		return
	assert_eq(str((skipped[0] as Dictionary)["error"]), "other_queue")
	assert_eq(str((skipped[0] as Dictionary)["which"]), "entrance")
	# The words.
	assert_eq(DesignTool.left_out_words(skipped), "Another queue blocks its entrance: it may not join a path.")
	# The price has no entrance in it, and the place builds the coaster without one.
	var open: CommandResult = DesignArea.check_design(p, d, 40, 10, Z, 2)
	assert_eq(open.cost - check.cost, RideStore.ENTRANCE_COST + 0, "the entrance is not priced")
	var cash: int = p.finance.cash
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), at.x, at.y, Z, 2))
	assert_true(placed.ok, "%s %s" % [placed.error, placed.data])
	assert_eq(cash - p.finance.cash, check.cost, "the price is what is paid")
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	assert_eq(r.entrance, Vector2i(-1, -1), "no entrance is built onto the other line")
	assert_ne(r.exit, Vector2i(-1, -1), "its exit is built")
