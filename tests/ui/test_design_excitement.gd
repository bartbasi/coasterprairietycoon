# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The excitement stored with each built-in design (data/designs) is what a
## player gets when it is placed on open flat ground and tested: the cards show
## the stored number and never measure it. This places every one of them on the
## designer's field, runs the test, and fails when a stored number is off by more
## than 0.1 (ten hundredths).

const AT: Vector2i = Vector2i(22, 24)
const Z: int = 12
const TEST_LIMIT: int = 20000
const MOST_OFF: int = 10

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func test_every_built_in_design_rides_as_stored() -> void:
	var ids: Array = _defs().designs.keys()
	ids.sort()
	var measured: int = 0
	var worst: int = 0
	for id: Variant in ids:
		var d: TrackDesign = _defs().designs[id]
		if not d.built_in:
			continue
		# The usual field first; a long design on the larger field the designer
		# makes for it, from the middle.
		var field: ScenarioDef = _defs().designer_for(maxi(d.box.size.x, d.box.size.y))
		var p: Park = Park.new(_defs(), 3)
		p.scenario.start(p, field)
		var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), AT.x, AT.y, Z, 0))
		if not placed.ok:
			placed = p.execute(DesignArea.design_place(d.to_dict(), field.map_size.x / 2, field.map_size.y / 2, Z, 0))
		assert_true(placed.ok, "%s places: %s" % [str(id), placed.error])
		if not placed.ok:
			continue
		var r: Ride = p.rides.ride(int(placed.data["id"]))
		p.rides.start_test(p, r, false)
		var n: int = 0
		while n < TEST_LIMIT and r.state == Ride.State.TESTING:
			p.tick()
			n += 1
		assert_eq(r.test_fail, "", "%s passes its test" % str(id))
		var off: int = absi(r.excitement - d.excitement)
		worst = maxi(worst, off)
		assert_true(off <= MOST_OFF, "%s: stored %d, measured %d" % [str(id), d.excitement, r.excitement])
		measured += 1
	print("DESIGN EXCITEMENT measured %d designs, worst difference %d hundredths" % [measured, worst])
	assert_true(measured >= 78, "all the built-in designs were measured: %d" % measured)
